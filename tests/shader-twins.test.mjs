// The two shader sets against each other, function by function and statement by
// statement. The engine writes its lighting twice — GLSL for WebGL2 and WGSL for
// WebGPU — and a reading of both (recorded in §20.1 of docs/design/engine-design.md) found
// six places where they had drifted apart without anyone noticing:
// an outline decoded twice on one side, a lamp's shadow taken into a highlight's
// bound differently, a tangent guard on one side only, a ramp sampled two ways, an
// empty volume fragment dropped on one side, a constant off by a step — and a
// roughness threshold the two backends declared apart. This test reads both sets as
// text (the `#|` lines of the two MoonBit sources; nothing is built), takes every
// function that exists under the same name on both sides, and holds their token
// streams equal after a lexical normalisation — types, declarations, the names of
// uniforms and varyings, texture reads, pixel coordinates and constants are spelled
// the same on both sides first. The bodies of the two main fragment shaders are
// compared the same way, statement by statement, grouped by what a statement
// assigns. What is allowed to differ is listed below, with how many statements on
// either side may differ and the reason, so a new difference is a decision and
// never an accident.
//
// The post module (volume, space-time, temporal, lens) is not held yet: there the
// two backends are not two spellings of one text but two programs.
//
// The lighting core is not written twice any more (GM-8): its functions are one tree
// in packages/runtime/renderer/shader_core.mbt, emitted for each language by
// shader_ir.mbt, and no source writes them by hand. For them this file reads what the
// emitters wrote — from the built runtime — and holds three things: that the two
// emissions are one function after the normalisation below, which is the identity the
// emitters make and is checked so that a language's special case cannot slip into
// them unnoticed; that no `#|` line of the renderer defines one of them; and that
// every program which calls one carries the text the core emits for it, so a program
// cannot be joined without a function it calls.
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { analytic_statements, shader_core, wgsl_shaders } from "../_build/js/release/build/packages/runtime/runtime.js";
import { glslShaderConstants } from "./helpers.mjs";

const RENDERER = new URL("../packages/runtime/renderer/", import.meta.url);
const GLSL_FILE = "webgl2_shaders.mbt";
const WGSL_FILE = "webgpu_shaders.mbt";

// ---------------------------------------------------------------- reading the sets

// the shader text a MoonBit source holds: every `#|` line is one
function shaderText(file) {
  return readFileSync(new URL(file, RENDERER), "utf8")
    .split("\n")
    .filter((line) => /^\s*#\|/.test(line))
    .map((line) => line.replace(/^\s*#\|/, ""))
    .join("\n");
}

const TOKEN = /[A-Za-z_][A-Za-z_0-9]*|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+|->|<=|>=|==|!=|&&|\|\||\+\+|--|[^\sA-Za-z_0-9]/g;

function tokens(source) {
  return source.replace(/\/\/[^\n]*/g, " ").match(TOKEN) ?? [];
}

// the body of every definition of `name`, from its parameter list to its closing
// bracket; a declaration (`float f(vec3);`) has no body and is skipped
function definitions(text, name, wgsl) {
  const header = wgsl
    ? new RegExp(`\\bfn ${name}\\(`, "g")
    : new RegExp(`\\b[a-z][a-z0-9]* ${name}\\(`, "g");
  const found = [];
  for (const match of text.matchAll(header)) {
    const open = text.indexOf("{", match.index);
    const semi = text.indexOf(";", match.index);
    if (open < 0 || (semi >= 0 && semi < open)) continue;
    let depth = 0;
    let end = -1;
    for (let index = open; index < text.length; index += 1) {
      if (text[index] === "{") depth += 1;
      if (text[index] === "}" && depth > 0) {
        depth -= 1;
        if (depth === 0) {
          end = index;
          break;
        }
      }
    }
    if (end < 0) continue;
    found.push(text.slice(text.indexOf("(", match.index), end + 1));
  }
  return found;
}

// every function name a set defines
function functionNames(text, wgsl) {
  const found = new Set();
  const header = wgsl ? /\bfn ([A-Za-z_][A-Za-z_0-9]*)\(/g : /\b[a-z][a-z0-9]* ([A-Za-z_][A-Za-z_0-9]*)\(/g;
  for (const match of text.matchAll(header)) found.add(match[1]);
  return found;
}

// ---------------------------------------------------------- the normalisation

const TYPE = /^(?:vec[234][fiu]?|ivec[234]|uvec[234]|bvec[234]|mat[234](?:x[234])?[fiu]?|float|f32|int|i32|uint|u32|bool|void)$/;
const TYPE_ALIAS = { vec2: "vec2f", vec3: "vec3f", vec4: "vec4f", float: "f32", int: "i32", uint: "u32", mat2: "mat2x2f", mat3: "mat3x3f", mat4: "mat4x4f" };

// a number as one spelling: 1.0, 1 and 0.500 are their value, and every number is
// the Float32 the shader reads it as: 3.14159265359 and 3.1415927 are one
function number(token) {
  if (!/^(\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?$/.test(token)) return null;
  return String(Math.fround(Number(token)));
}

// `2 * 3.14159265` is `6.2831854820251465`: a product, quotient, sum or difference
// of two numbers is folded, from the left, as the shader's single precision would,
// where the number on the left is not already taken by a tighter operator:
// `a / 6.28 + 0.5` keeps its sum
const PRECEDENCE = { "*": 2, "/": 2, "+": 1, "-": 1 };
const OPERATOR = /^[+\-*/<>=!&|?:;,\[\]{}]$/;

function fold(stream) {
  const out = [];
  for (const token of stream) {
    const operator = out[out.length - 1];
    const left = number(out[out.length - 2]);
    const right = number(token);
    const before = out[out.length - 3] ?? "";
    const tight = OPERATOR.test(before) && !(before in PRECEDENCE && PRECEDENCE[before] <= PRECEDENCE[operator]);
    if (left !== null && right !== null && operator in PRECEDENCE && !tight) {
      const value = { "*": () => Number(left) * Number(right), "/": () => Number(left) / Number(right), "+": () => Number(left) + Number(right), "-": () => Number(left) - Number(right) }[operator]();
      out.splice(out.length - 2, 2);
      out.push(String(Math.fround(value)));
      continue;
    }
    out.push(token);
  }
  return out;
}

function plainName(token, wgsl) {
  // `uFocal`, `vWorldPosition` and `aWeights` are the same names without their prefix
  return !wgsl && /^[uva][A-Z]/.test(token) ? token[1].toLowerCase() + token.slice(2) : token;
}

// a function both sets have under two names
const FUNCTIONS = { transmission_depth: "transmissionDepth", linear_depth: "linearDepth" };

// What one uniform is called on both sides. The WGSL block packs what GLSL gives a
// uniform of its own: the ambient colour and its strength are one vec4, a lamp's
// position and strength another, the anisotropy and the toon switches share `toon`.
// A value is the tokens WGSL writes in its place; `X` stands for the index GLSL
// puts in brackets. Two builtins are spelled apart as well
const UNIFORMS = {
  sceneColor: "sceneTexture",
  ambientColor: "ambient",
  ambientIntensity: "ambient . w",
  viewport: "viewport . xy",
  texture: "baseTexture",
  fillColor: "fillColor [ X ] . xyz",
  fillPosition: "fill [ X ] . xyz",
  fillIntensity: "fill [ X ] . w",
  anisotropy: "toon",
  baseColor: "color",
  colour: "vertexColour",
  haze: "fog",
  shading: "toon . x",
  toonSoftness: "toon . y",
  lightRampFlag: "shell . w",
  dFdx: "dpdx",
  dFdy: "dpdy",
};

// how WGSL spells a GLSL uniform at `index` of the stream, and how many tokens of
// the stream it takes; null when the token is not one of the table
function uniformAt(stream, index, wgsl) {
  const name = plainName(stream[index], wgsl);
  if (wgsl || !(name in UNIFORMS)) return null;
  // `texture(` reads a texture; the sampler called `texture` is the base colour's
  if (name === "texture" && stream[index + 1] === "(") return null;
  const spelled = UNIFORMS[name];
  // a component of a two-component uniform: `anisotropy.x` is the third of `toon`
  if (spelled === "toon") {
    if (stream[index + 1] !== "." || !["x", "y"].includes(stream[index + 2])) return null;
    return { put: ["toon", ".", stream[index + 2] === "x" ? "z" : "w"], skip: 3 };
  }
  // an element of an array: `fillPosition[i]` is `fill[i].xyz`
  if (spelled.includes("X")) {
    if (stream[index + 1] !== "[") return null;
    let depth = 0;
    let end = -1;
    for (let at = index + 1; at < stream.length; at += 1) {
      if (stream[at] === "[") depth += 1;
      if (stream[at] === "]" && depth > 0) {
        depth -= 1;
        if (depth === 0) {
          end = at;
          break;
        }
      }
    }
    if (end < 0) return null;
    const [array, swizzle] = spelled.split(" [ X ] ");
    // `fillPosition[i].y` is already one component: `fill[i].y`
    if (stream[end + 1] === "." && /^[xyzw]{1,3}$/.test(stream[end + 2] ?? "")) return { put: [array, ...stream.slice(index + 1, end + 3)], skip: end - index + 3 };
    // `.xyz` after a value is dropped on both sides, so it is not spelled here either
    const tail = swizzle === ". xyz" ? [] : swizzle.split(" ");
    return { put: [array, ...stream.slice(index + 1, end + 1), ...tail], skip: end - index + 1 };
  }
  // `uViewport.y`: the component is taken from the two, not from a swizzle of it
  if (spelled.endsWith(" . xy") && stream[index + 1] === "." && /^[xyzw]$/.test(stream[index + 2] ?? "")) return { put: [spelled.split(" ")[0], ".", stream[index + 2]], skip: 3 };
  return { put: spelled.split(" "), skip: 1 };
}

// the constants a set names by identifier, where the value is a number or a vector
// of numbers written out: `const float PI = 3.14`, `const PROBE_A = vec3f(...)`
function constants(stream) {
  const found = {};
  const plain = (token) => number(token) !== null || TYPE.test(TYPE_ALIAS[token] ?? token) || ["(", ")", ",", "-", "+", "*", "/"].includes(token);
  for (let index = 0; index < stream.length; index += 1) {
    if (stream[index] !== "const") continue;
    const at = stream.indexOf("=", index);
    const end = stream.indexOf(";", at);
    if (at < 0 || end < 0) continue;
    const value = stream.slice(at + 1, end);
    if (value.length > 0 && value.every(plain)) found[plainName(stream[at - 1], false)] = value;
  }
  return found;
}

// the arguments of every call of `name`, each split at the commas that are its own
function calls(stream, name) {
  const found = [];
  for (let index = 0; index + 1 < stream.length; index += 1) {
    if (stream[index] !== name || stream[index + 1] !== "(") continue;
    const args = [];
    let depth = 0;
    let start = index + 2;
    let end = -1;
    for (let at = index + 2; at < stream.length; at += 1) {
      const token = stream[at];
      if (token === "(") {
        depth += 1;
      } else if (token === ")") {
        if (depth === 0) {
          args.push(stream.slice(start, at));
          end = at;
          break;
        }
        depth -= 1;
      } else if (token === "," && depth === 0) {
        args.push(stream.slice(start, at));
        start = at + 1;
      }
    }
    // a comma before the closing bracket is a style of layout, not an empty argument
    if (args.length > 0 && args[args.length - 1].length === 0) args.pop();
    if (end >= 0) found.push({ index, end, args });
  }
  return found;
}

// every call of `name` is rewritten, the last first; a call that lies inside another
// one has changed the length of the stream when the other comes to be rewritten, so
// its own end is found again where it is then
function rewrite(stream, name, replace) {
  const found = calls(stream, name);
  for (let at = found.length - 1; at >= 0; at -= 1) {
    const call = found[at];
    const put = replace(call.args);
    if (!put) continue;
    const end = closeOf(stream, call.index + 1);
    assert.ok(end >= 0, `the call of ${name} that never closes: ${stream.slice(call.index, call.index + 10).join(" ")}`);
    stream.splice(call.index, end - call.index + 1, ...put);
  }
  return stream;
}

// the bracket that closes the one at `index`
function closeOf(stream, index) {
  let depth = 0;
  for (let at = index; at < stream.length; at += 1) {
    if (stream[at] === "(") depth += 1;
    if (stream[at] === ")" && depth > 0) {
      depth -= 1;
      if (depth === 0) return at;
    }
  }
  return -1;
}

const TEXTURE_READS = ["texture", "textureLod", "texelFetch", "textureSample", "textureSampleLevel", "textureSampleCompareLevel", "textureLoad"];

// a read of a texture is one word on both sides, with WGSL's sampler argument left
// out: `textureLod(heightMap, uv, 0.0)` and `textureSampleLevel(heightMap,
// heightSampler, uv, 0.0)` are `SAMPLE(heightMap, uv, 0.0)`. The rest of the
// arguments are kept as they are written
function textureReads(stream, wgsl) {
  const out = [];
  for (let index = 0; index < stream.length; index += 1) {
    const token = stream[index];
    if (!TEXTURE_READS.includes(token) || stream[index + 1] !== "(") {
      out.push(token);
      continue;
    }
    const [call] = calls(stream.slice(index), token);
    assert.ok(call, `a texture read that never closes: ${stream.slice(index, index + 12).join(" ")}`);
    const args = call.args.map((arg) => textureReads(arg, wgsl));
    if (wgsl && args.length > 1 && args[1].length === 1 && /Sampler$/.test(args[1][0])) args.splice(1, 1);
    out.push("SAMPLE", "(", ...args.flatMap((arg, at) => (at ? [","] : []).concat(arg)), ")");
    index += call.end;
  }
  return out;
}

// the comparison of two vectors that GLSL spells as a function
const VECTOR_COMPARISON = { lessThan: "<", lessThanEqual: "<=", greaterThan: ">", greaterThanEqual: ">=", equal: "==" };

// a ternary as it is written, `c ? a : b`, rewritten innermost first through the
// same polarity rule the choices made by select and mix go through
function ternaries(stream) {
  for (let question = stream.length - 1; question >= 0; question -= 1) {
    if (stream[question] !== "?") continue;
    let start = question - 1;
    let depth = 0;
    while (start > 0) {
      const token = stream[start];
      if (token === ")" || token === "]") depth += 1;
      if (token === "(" || token === "[") {
        if (depth === 0) break;
        depth -= 1;
      }
      if (depth === 0 && ["=", ",", ";", ":", "?", "&&", "||", "return"].includes(token)) break;
      start -= 1;
    }
    // the condition begins after the bracket or the mark the walk stopped at
    if ([",", ";", ":", "?", "&&", "||", "return", "(", "["].includes(stream[start])) start += 1;
    let colon = question + 1;
    let inner = 0;
    while (colon < stream.length) {
      if (stream[colon] === "?") inner += 1;
      if (stream[colon] === ":" && inner === 0) break;
      if (stream[colon] === ":" && inner > 0) inner -= 1;
      colon += 1;
    }
    let end = colon + 1;
    let nest = 0;
    while (end < stream.length) {
      const token = stream[end];
      if (token === "(" || token === "[") nest += 1;
      if (token === ")" || token === "]") {
        if (nest === 0) break;
        nest -= 1;
      }
      if (nest === 0 && [",", ";", ":", "?"].includes(token)) break;
      end += 1;
    }
    const condition = stream.slice(start, question);
    const yes = stream.slice(question + 1, colon);
    const no = stream.slice(colon + 1, end);
    stream.splice(start, end - start, ...choice(condition, no, yes));
  }
  return stream;
}

// A choice between two values is `c ? a : b` on both sides: WGSL's `select(a, b, c)`
// takes the second value when the condition holds, and GLSL's
// `mix(a, b, lessThanEqual(x, y))` is a choice as well. Every call is rewritten
// after its own arguments were
function choices(stream) {
  // after the folding, brackets round one number that are not a call's arguments go
  for (let index = stream.length - 2; index >= 1; index -= 1) {
    if (stream[index] === "(" && number(stream[index + 1]) !== null && stream[index + 2] === ")" && !/[A-Za-z_0-9\])]/.test(stream[index - 1])) stream.splice(index, 3, stream[index + 1]);
  }
  ternaries(stream);
  for (let index = stream.length - 1; index >= 1; index -= 1) {
    if (stream[index] !== "(" || /[A-Za-z_0-9\])]/.test(stream[index - 1])) continue;
    const close = closeOf(stream, index);
    let depth = 0;
    const choice = stream.slice(index + 1, close).some((token) => {
      if (token === "(" || token === "[") depth += 1;
      const own = depth === 0;
      if (token === ")" || token === "]") depth -= 1;
      return own && token === "?";
    });
    if (choice) {
      stream.splice(close, 1);
      stream.splice(index, 1);
    }
  }
  // the size of a texture: GLSL gives the level, WGSL has none to give
  rewrite(stream, "textureSize", (args) => (args.length === 2 ? ["textureDimensions", "(", ...args[0], ")"] : null));
  looseProducts(stream);
  rewrite(stream, "select", (args) => {
    assert.equal(args.length, 3, `select takes a value for false, a value for true and a condition: ${args.flat().join(" ")}`);
    const [no, yes, condition] = args.map(choices);
    return choice(condition, no, yes);
  });
  rewrite(stream, "mix", (args) => {
    if (args.length !== 3) return null;
    const [no, yes, condition] = args.map(choices);
    const compared = condition.some((token) => ["<", "<=", ">", ">=", "=="].includes(token));
    return compared ? choice(condition, no, yes) : null;
  });
  for (const [name, operator] of Object.entries(VECTOR_COMPARISON)) {
    rewrite(stream, name, (args) => {
      if (args.length !== 2) return null;
      const [left, right] = args.map(choices);
      return [...left, operator, ...right];
    });
  }
  ternaries(stream);
  return stream;
}

// a product in brackets that is the left side of a division or a product is the
// product: `(hT * hT) / (aa * aa)` is `hT * hT / (aa * aa)`
function looseProducts(stream) {
  for (let index = 0; index < stream.length; index += 1) {
    if (stream[index] !== "(" || !/^[A-Za-z_][A-Za-z_0-9]*$|^.\d+$|^\d/.test(stream[index + 1] ?? "") || stream[index + 2] !== "*" || !/^[A-Za-z_][A-Za-z_0-9]*$/.test(stream[index + 3] ?? "") || stream[index + 4] !== ")" || !["/", "*"].includes(stream[index + 5])) continue;
    stream.splice(index, 1);
    stream.splice(index + 3, 1);
  }
  return stream;
}

// a choice with its condition the other way round is the same choice:
// `a <= b ? x : y` is `a > b ? y : x`; the second spelling is the one kept when the
// condition is one comparison at its own level, or a negation of one
const TURNED = { "<": ">=", "<=": ">", ">": "<=", ">=": "<", "==": "!=", "!=": "==" };
function choice(condition, no, yes) {
  let depth = 0;
  const own = condition.map((token) => {
    if (token === "(" || token === "[") {
      depth += 1;
      return depth;
    }
    const at = depth;
    if (token === ")" || token === "]") depth -= 1;
    return at;
  });
  const at = condition.findIndex((token, index) => own[index] === 0 && ["<", "<=", ">", ">=", "==", "!="].includes(token));
  const joined = condition.some((token, index) => own[index] === 0 && ["&&", "||"].includes(token));
  if (at >= 0 && !joined && ["<", "<=", "!="].includes(condition[at])) {
    return [...condition.slice(0, at), TURNED[condition[at]], ...condition.slice(at + 1), "?", ...no, ":", ...yes];
  }
  if (at < 0 && !joined && condition[0] === "!" && condition[1] === "(") {
    return [...condition.slice(2, -1), "?", ...no, ":", ...yes];
  }
  return [...condition, "?", ...yes, ":", ...no];
}

function normaliseTokens(stream, macros) {
  const typed = stream.filter((token) => !(TYPE.test(TYPE_ALIAS[token] ?? token))).map((token) => TYPE_ALIAS[token] ?? token);
  return typed.flatMap((token) => {
    const numeral = number(token);
    if (numeral !== null) return [numeral];
    if (token in macros) return macros[token];
    return [token];
  });
}

// the body of one function as a stream of tokens that spells the same thing the
// same way on both sides. The semicolons stay: a statement is cut at them
function normalise(source, wgsl, macros) {
  const stream = textureReads(tokens(source.split("\n").filter((line) => !line.trim().startsWith("#")).join("\n")), wgsl);
  // a field of the uniform block or of the stage input: `uniforms.focal` and
  // `input.position` are GLSL's `uFocal` and `vPosition`
  const stripped = [];
  for (let index = 0; index < stream.length; index += 1) {
    if (wgsl && (stream[index] === "uniforms" || stream[index] === "input") && stream[index + 1] === ".") {
      index += 1;
      continue;
    }
    stripped.push(stream[index]);
  }
  const body = stripped.slice(stripped.indexOf("{") + 1, stripped.length - 1);
  const named = [];
  for (let index = 0; index < body.length; index += 1) {
    const token = body[index];
    const next = body[index + 1];
    // a named constant is used by its value; its own declaration is not a statement
    if (token === "const") {
      while (body[index] !== ";") index += 1;
      continue;
    }
    // type annotations: `x: vec3f` and `-> vec3f` lose their type, and with it the mark
    if (wgsl && (token === ":" || token === "->") && next && TYPE.test(TYPE_ALIAS[next] ?? next)) {
      index += 1;
      continue;
    }
    // the focal length: its own uniform in GLSL, the third component of the viewport in WGSL
    if (wgsl && token === "viewport" && next === "." && body[index + 2] === "z") {
      named.push("focal");
      index += 2;
      continue;
    }
    // the exposure: its own uniform in GLSL, the fourth component of the viewport in WGSL
    if (wgsl && token === "viewport" && next === "." && body[index + 2] === "w") {
      named.push("exposure");
      index += 2;
      continue;
    }
    // the pixel a fragment is drawn at, in the rows GLSL counts from: `gl_FragCoord.xy`
    if (!wgsl && token === "gl_FragCoord" && next === "." && body[index + 2] === "xy") {
      named.push("PIXEL");
      index += 2;
      continue;
    }
    if (wgsl && token === "(" && next === "position" && body[index + 2] === "." && body[index + 3] === "x" && body[index + 4] === ",") {
      let at = index + 5;
      while (at < body.length && !(body[at] === "-" && body[at + 1] === "position" && body[at + 2] === "." && body[at + 3] === "y" && body[at + 4] === ")")) at += 1;
      assert.ok(at < body.length, `the pixel of a WGSL fragment is position.x and viewport.y - position.y: ${body.slice(index, index + 16).join(" ")}`);
      named.push("PIXEL");
      index = at + 4;
      continue;
    }
    // the depth of the fragment: WGSL's `position.z` is GLSL's `gl_FragCoord.z`
    if (wgsl && token === "position" && next === "." && body[index + 2] === "z") {
      named.push("gl_FragCoord", ".", "z");
      index += 2;
      continue;
    }
    // the pixel in the rows of the backend's own frame, for a texture it rendered:
    // WGSL's bare `position.xy`, which is GLSL's `gl_FragCoord.xy` in the same use
    if (wgsl && token === "position" && next === "." && body[index + 2] === "xy") {
      named.push("PIXEL");
      index += 2;
      continue;
    }
    // a column of the light's matrix: `m[0][1]` in GLSL is the row of a column in WGSL, `m[0].y`
    if (!wgsl && next === "[" && /^\d$/.test(body[index + 2] ?? "") && body[index + 3] === "]" && body[index + 4] === "[" && /^\d$/.test(body[index + 5] ?? "") && body[index + 6] === "]") {
      named.push(plainName(token, false), "[", body[index + 2], "]", ".", "xyzw"[Number(body[index + 5])]);
      index += 6;
      continue;
    }
    // the three components of a four-component uniform: `cameraTarget.xyz` is GLSL's vec3 `uCameraTarget`
    if (token === "." && next === "xyz" && (/^[A-Za-z_][A-Za-z_0-9]*$/.test(body[index - 1] ?? "") || body[index - 1] === "]")) {
      index += 1;
      continue;
    }
    // a function called by another name
    if (!wgsl && token in FUNCTIONS) {
      named.push(FUNCTIONS[token]);
      continue;
    }
    // what one uniform is called on both sides
    const uniform = uniformAt(body, index, wgsl);
    if (uniform) {
      named.push(...uniform.put);
      index += uniform.skip - 1;
      continue;
    }
    named.push(plainName(token, wgsl));
  }
  const typed = named
    .filter((token) => !(TYPE.test(TYPE_ALIAS[token] ?? token)))
    .map((token) => TYPE_ALIAS[token] ?? token);
  const value = [];
  const assigned = compound(typed);
  for (let index = 0; index < assigned.length; index += 1) {
    const token = assigned[index];
    if (["fn", "in", "out", "let", "var", "inout"].includes(token)) continue;
    // the braces of a block carry no order the tokens do not
    if (token === "{" || token === "}") continue;
    // `x++` is `x = x + 1`
    if (token === "++") {
      value.push("=", assigned[index - 1], "+", "1");
      continue;
    }
    // a constructor without arguments is zero: `mat4x4f()` is `0`
    if (token === "(" && assigned[index + 1] === ")") {
      value.push("0");
      continue;
    }
    // brackets round one value, or one member of one, that are not a call's
    // arguments: `i32(fillCount)` is `fillCount`, `(envAB.y)` is `envAB.y`, and
    // `vec3f(1.0) - f0` is `1.0 - f0`
    const one = token === "(" && assigned[index + 2] === ")";
    const member = token === "(" && assigned[index + 2] === "." && assigned[index + 4] === ")";
    if ((one || member) && !/[A-Za-z_0-9\])]/.test(assigned[index - 1] ?? "")) {
      value.push(...assigned.slice(index + 1, index + (member ? 4 : 2)).map((inner) => number(inner) ?? inner));
      index += member ? 4 : 2;
      continue;
    }
    const numeral = number(token);
    if (numeral !== null) {
      value.push(numeral);
      continue;
    }
    if (token in macros) {
      // a lone number is that number; a vector keeps the brackets that make it one value
      const expanded = normaliseTokens(macros[token], macros);
      value.push(...(expanded.length === 1 ? expanded : expanded[0] === "(" && expanded[expanded.length - 1] === ")" ? expanded : ["(", ...expanded, ")"]));
      continue;
    }
    value.push(token === "atan2" ? "atan" : token);
  }
  return choices(fold(value));
}

// `x *= e` is `x = x * (e)`, and so are `+=` and `/=`: the right side keeps to
// itself in brackets, unless a pair of brackets already wraps it whole — its own,
// or the call it is
function compound(stream) {
  const out = [];
  for (let index = 0; index < stream.length; index += 1) {
    const token = stream[index];
    const name = stream[index - 1] ?? "";
    if (!["+", "*", "/"].includes(token) || stream[index + 1] !== "=" || !/^[A-Za-z_][A-Za-z_0-9]*$/.test(name)) {
      out.push(token);
      continue;
    }
    let end = index + 2;
    let depth = 0;
    while (end < stream.length && !(depth === 0 && stream[end] === ";")) {
      if (stream[end] === "(") depth += 1;
      if (stream[end] === ")") depth -= 1;
      end += 1;
    }
    if (end >= stream.length) {
      out.push(token);
      continue;
    }
    const opening = stream[end - 1] === ")" ? openingOf(stream, end - 1) : -1;
    // …or is a chain of products and quotients: `x * a * b` needs no brackets either
    let inner = 0;
    const chain = stream.slice(index + 2, end).every((token) => {
      if (token === "(") inner += 1;
      const own = inner === 0;
      if (token === ")") inner -= 1;
      return !(own && ["+", "-", "<", ">", "<=", ">=", "==", "!=", "&&", "||", "?", ":"].includes(token));
    });
    const whole = chain || opening === index + 2 || (opening === index + 3 && /^[A-Za-z_][A-Za-z_0-9]*$/.test(stream[index + 2] ?? ""));
    out.push("=", name, token);
    if (!whole) out.push("(");
    out.push(...stream.slice(index + 2, end));
    if (!whole) out.push(")");
    index = end - 1;
  }
  return out;
}

// the index of the bracket that opens the one closed at `index`
function openingOf(stream, index) {
  let depth = 0;
  for (let at = index; at >= 0; at -= 1) {
    if (stream[at] === ")") depth += 1;
    if (stream[at] === "(") {
      depth -= 1;
      if (depth === 0) return at;
    }
  }
  return -1;
}

// the statements of a normalised body: the tokens up to each semicolon that is its own
function statements(stream) {
  const found = [];
  let depth = 0;
  let start = 0;
  for (let index = 0; index < stream.length; index += 1) {
    if (stream[index] === "(") depth += 1;
    if (stream[index] === ")") depth -= 1;
    if (stream[index] === ";" && depth === 0) {
      found.push(stream.slice(start, index));
      start = index + 1;
    }
  }
  if (start < stream.length) found.push(stream.slice(start));
  return found.filter((statement) => statement.length > 0);
}

// ---------------------------------------------------------------- the sets

const GLSL = shaderText(GLSL_FILE);
const WGSL = shaderText(WGSL_FILE);
const MACROS = { glsl: constants(tokens(GLSL)), wgsl: constants(tokens(WGSL)) };
const normalisedGlsl = (source) => normalise(source, false, MACROS.glsl).join(" ");
const normalisedWgsl = (source) => normalise(source, true, MACROS.wgsl).join(" ");

// one function written twice: held equal, token for token. The lighting core's
// functions are not among them: they are written once (the last test of this file)
const TWINS = [
  "heightShadow", "shadowMeasures", "ssrCone", "ssrDepth", "ssrEdge", "ssrProject",
];

// same name, and allowed to differ: each with the reason, read by whoever adds one
const DIFFERENT = {
  boneAt: "the palette is a uniform array in GLSL and a storage buffer in WGSL",
  skinMatrix: "the weights and the bone indices are attributes in GLSL and fields of the stage input in WGSL",
  farDepth: "WGSL fetches one texel at a rounded pixel, GLSL samples",
  heightLookup: "one WGSL module compiles the parallax search out behind `!parallaxSearch`",
  patternFactor: "GLSL chooses with a ternary where WGSL branches with if and else: the same values",
  splitSum: "a WebGL2 program that gave the table's unit up reads Karis's approximation behind the SKY_TABLE gate; WGSL always has the table",
  perturbNormal: "the same statements in another order: WGSL reads the normal map before it builds the frame",
  probeSample: "GLSL writes the atlas coordinate in one expression and WGSL names its three parts; the face order, the row flip and the texel clamp are the same (sceneIndirectFaces in physics reads them equal)",
  refractThrough: "WGSL folds the viewport step into ssrUv; GLSL writes it after ssrProject at every use",
  sceneHit: "WGSL folds the viewport step into ssrUv; GLSL writes it after ssrProject at every use",
  ssrGap: "WGSL folds the viewport step into ssrUv and reads the depth through its own call",
  ssrSample: "WGSL folds the viewport step into ssrUv; GLSL writes it after ssrProject at every use",
  ssrTrace: "WGSL folds the viewport step into ssrUv; GLSL writes it after ssrProject at every use",
  shadowFactor: "WGSL hands the geometric normal and the pixel on to shadowInBox and softShadow; GLSL reads the varying and gl_FragCoord there",
  shadowInBox: "WGSL takes the geometric normal and the pixel as parameters and turns the row of its lookup round",
  softShadow: "WGSL takes the pixel as a parameter and fetches the depth map's texel through its own call",
  viewRay: "WGSL builds the direction from a three-component ndc, GLSL from two",
};

// a name whose copies differ within one set, with the reason
const COPIES = {
  heightLookup: "the parameter module of WGSL compiles the parallax search out",
};

test("the lighting functions the two shader sets share are one function written twice", () => {
  for (const name of TWINS) {
    const left = [...new Set(definitions(GLSL, name, false).map(normalisedGlsl))];
    const right = [...new Set(definitions(WGSL, name, true).map(normalisedWgsl))];
    assert.ok(left.length > 0 && right.length > 0, `${name} is defined on both sides`);
    assert.equal(left.length, 1, `${name}: ${left.length} definitions of it differ within the GLSL set`);
    assert.equal(right.length, 1, `${name}: ${right.length} definitions of it differ within the WGSL set`);
    assert.equal(right[0], left[0], name);
  }
});

test("every function both shader sets define is either held equal or listed as allowed to differ", () => {
  const both = [...functionNames(GLSL, false)].filter((name) => functionNames(WGSL, true).has(name)).sort();
  for (const name of both) {
    assert.ok(TWINS.includes(name) || name in DIFFERENT, `${name} exists on both sides: hold it equal in TWINS, or list it in DIFFERENT with the reason`);
  }
  for (const name of [...TWINS, ...Object.keys(DIFFERENT)]) {
    assert.ok(both.includes(name), `${name} is listed, but is not defined on both sides any more`);
  }
  for (const name of Object.keys(DIFFERENT)) {
    const left = [...new Set(definitions(GLSL, name, false).map(normalisedGlsl))];
    const right = [...new Set(definitions(WGSL, name, true).map(normalisedWgsl))];
    assert.notEqual(right.join("\n"), left.join("\n"), `${name} is listed as allowed to differ and now reads the same on both sides: move it to TWINS`);
    assert.ok(left.length === 1 || name in COPIES, `${name}: ${left.length} definitions of it differ within the GLSL set`);
    assert.ok(right.length === 1 || name in COPIES, `${name}: ${right.length} definitions of it differ within the WGSL set`);
  }
});

// the body of the main fragment shader of a set: the `main` of GLSL and the
// `fragmentMain` of WGSL that shade a surface, found by what they call
function mainBody(text, wgsl, header) {
  for (const match of text.matchAll(header)) {
    const open = text.indexOf("{", match.index);
    let depth = 0;
    for (let index = open; index >= 0 && index < text.length; index += 1) {
      if (text[index] === "{") depth += 1;
      if (text[index] !== "}") continue;
      depth -= 1;
      if (depth > 0) continue;
      const body = text.slice(text.indexOf("(", match.index), index + 1);
      if (body.includes("boundedHighlight(")) return normalise(body, wgsl, MACROS[wgsl ? "wgsl" : "glsl"]);
      break;
    }
  }
  return assert.fail(`no main fragment shader that calls boundedHighlight in the ${wgsl ? "WGSL" : "GLSL"} set`);
}

// the statements of the main shaders by what they assign, guarded or not: `if (c) x = 1`
// and `x = 2` are both statements about `x`. A statement that assigns nothing (a
// discard, a break) is grouped by its first words
function statementGroups(stream) {
  const groups = {};
  for (const statement of statements(stream)) {
    let name = statement.slice(0, 2).join(" ");
    for (let index = 0; index + 1 < statement.length; index += 1) {
      if (statement[index + 1] === "=" && /^[A-Za-z_][A-Za-z_0-9]*$/.test(statement[index]) && !["if", "for", "while"].includes(statement[index])) {
        name = statement[index];
        break;
      }
    }
    (groups[name] ??= new Set()).add(statement.join(" "));
  }
  return groups;
}

// statements of the main shaders, by what they assign, that are allowed to differ:
// each with how many statements on either side may differ and the reason. A group
// can hold statements that are the same on both sides next to one that is not
// (`direct` has eight and one), so the count is what is allowed and not the group:
// one more differing statement fails. The lamp loop's own statements (the radiance,
// the two highlights and the sum) are not among them: they were the drift of the
// lamp's shadow, and are held equal now
const INLINE_DIFFERENT = {
  n: { mayDiffer: [2, 1], reason: "WGSL names the bumped normal and chooses with one select; GLSL branches and assigns the same two values" },
  bumped: { mayDiffer: [0, 1], reason: "WGSL names the bumped normal and chooses with one select; GLSL branches and assigns the same two values" },
  hasBump: { mayDiffer: [0, 2], reason: "WGSL names the bumped normal and chooses with one select; GLSL branches and assigns the same two values" },
  geometry: { mayDiffer: [0, 1], reason: "WGSL names the geometric normal it takes the foam from; GLSL writes normalize(normal) in place" },
  foam: { mayDiffer: [1, 1], reason: "WGSL names the geometric normal it takes the foam from; GLSL writes normalize(normal) in place" },
  heightVisibility: { mayDiffer: [1, 1], reason: "the parameter module of WGSL stands behind `parallaxSearch` and reads the light's position inside heightShadow; GLSL has neither and passes the position" },
  "if (": { mayDiffer: [1, 2], reason: "the cutout pipeline of WGSL carries `cutoutPass`, its shadow factor takes the stage's shadow coordinate, the geometric normal and the pixel, and it returns where GLSL writes outColor under an else" },
  dndu: { mayDiffer: [1, 1], reason: "behind a pipeline constant of WGSL (`specularAA`) that GLSL spells as a preprocessor variant" },
  indirectLevel: { mayDiffer: [1, 1], reason: "behind a pipeline constant of WGSL (`sceneIndirect`) that GLSL spells as a preprocessor variant" },
  through: { mayDiffer: [1, 1], reason: "behind a pipeline constant of WGSL (`refractive`) that GLSL spells as a preprocessor variant" },
  tinted: { mayDiffer: [1, 1], reason: "behind a pipeline constant of WGSL (`refractive`) that GLSL spells as a preprocessor variant" },
  mu: { mayDiffer: [1, 1], reason: "behind a pipeline constant of WGSL (`shellPass`) that GLSL spells as a preprocessor variant" },
  at: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  threshold: { mayDiffer: [1, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  rampWidth: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  rampHeight: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  here: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  corner: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  blend: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  sum: { mayDiffer: [0, 2], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  tap: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  packed: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  across: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  rise: { mayDiffer: [0, 1], reason: "the light ramp is a filtered texture in GLSL and a storage buffer that WGSL filters by hand" },
  direct: { mayDiffer: [1, 1], reason: "the shadow factor of the key light takes the shadow coordinate, the geometric normal and the pixel in WGSL; every other statement about direct is the same" },
  lampClip: { mayDiffer: [1, 1], reason: "WGSL builds the lamp's matrix from its four columns; GLSL indexes the matrix array" },
  view: { mayDiffer: [0, 1], reason: "WGSL builds the lamp's matrix from its four columns; GLSL indexes the matrix array" },
  lampUv: { mayDiffer: [0, 1], reason: "WGSL compares through a comparison sampler at the row it turns round; GLSL reads the depth and compares it" },
  lampVisibility: { mayDiffer: [2, 1], reason: "WGSL compares through a comparison sampler at the row it turns round; GLSL reads the depth and compares it" },
  sx: { mayDiffer: [1, 1], reason: "WGSL compares through a comparison sampler at the row it turns round; GLSL reads the depth and compares it" },
  specularLight: { mayDiffer: [1, 0], reason: "GLSL names the specular light and replaces it with the reflection in a statement of its own; WGSL writes the reflection into the ambient it chooses" },
  ambient: { mayDiffer: [1, 3], reason: "GLSL names the specular light and replaces it with the reflection in a statement of its own; WGSL writes the reflection into the ambient it chooses" },
  screenOcclusion: { mayDiffer: [1, 0], reason: "GLSL has a variant of its preprocessor without the map, in which the occlusion is 1" },
  offset: { mayDiffer: [1, 1], reason: "the offset on screen turns its row round in WGSL, whose rows run down" },
  behindDepth: { mayDiffer: [1, 1], reason: "WGSL fetches the scene depth at a texel, GLSL samples it" },
  depthTexel: { mayDiffer: [0, 1], reason: "WGSL fetches the scene depth at a texel, GLSL samples it" },
  outColor: { mayDiffer: [2, 0], reason: "WGSL returns the additive result where GLSL assigns outColor under an if and an else" },
  "return (": { mayDiffer: [0, 1], reason: "WGSL returns the additive result where GLSL assigns outColor under an if and an else" },
};

// the lighting core as the emitters wrote it, and every program of each set as it will be handed over
const CORE = shader_core();
const CORE_NAMES = Object.keys(CORE.glsl).sort();
const RENDERER_SOURCES = readdirSync(RENDERER).filter((file) => file.endsWith(".mbt")).map((file) => [file, readFileSync(new URL(file, RENDERER), "utf8")]);

test("the lighting core is one function written once: its GLSL and its WGSL are one text after the normalisation", () => {
  assert.ok(CORE_NAMES.length >= 16, `${CORE_NAMES.length} functions in the core`);
  for (const name of CORE_NAMES) {
    const left = normalisedGlsl(CORE.glsl[name]);
    const right = normalisedWgsl(CORE.wgsl[name]);
    assert.equal(right, left, name);
    // and each emission is a whole definition of the function, nothing more
    for (const [side, text] of [["glsl", CORE.glsl[name]], ["wgsl", CORE.wgsl[name]]]) {
      const found = definitions(text, name, side === "wgsl");
      assert.equal(found.length, 1, `${name} ${side}: one definition`);
      assert.ok(text.trimEnd().endsWith("}"), `${name} ${side}: ends with its closing bracket`);
    }
  }
});

test("no shader source writes a function of the lighting core by hand", () => {
  for (const [file, source] of RENDERER_SOURCES) {
    if (file === "shader_core.mbt") continue;
    for (const line of source.split("\n")) {
      if (!/^\s*#\|/.test(line)) continue;
      const header = /^\s*#\|\s*(?:vec[234]|float|fn)\s+([A-Za-z_0-9]+)\s*\(/.exec(line);
      if (header && CORE_NAMES.includes(header[1])) assert.fail(`${file} writes ${header[1]} by hand: it is the lighting core's, in shader_core.mbt`);
    }
  }
});

test("every program that calls a function of the lighting core carries the text the core emits for it, on both backends", async () => {
  const called = (text, name) => new RegExp(`\\b${name}\\s*\\(`).test(text);
  const programs = [];
  for (const [name, text] of Object.entries(wgsl_shaders())) programs.push([`WGSL ${name}`, text, CORE.wgsl]);
  // a GLSL program is a whole one, which begins with its version line: its pieces call
  // the core too, and the program carries it
  for (const [name, text] of Object.entries(await glslShaderConstants())) {
    if (text.startsWith("#version")) programs.push([`GLSL ${name}`, text, CORE.glsl]);
  }
  let carried = 0;
  for (const [program, text, emitted] of programs) {
    for (const name of CORE_NAMES) {
      if (!called(text, name)) continue;
      assert.ok(text.includes(emitted[name].trimEnd()), `${program} calls ${name} and does not carry what the core emits for it`);
      carried += 1;
    }
  }
  assert.ok(carried >= 30, `${carried} programs carry a function of the core`);
});

test("the statements of the two main fragment shaders are the same statements, grouped by what they assign", () => {
  const left = statementGroups(mainBody(GLSL, false, /\bvoid main\(\) \{/g));
  const right = statementGroups(mainBody(WGSL, true, /\bfn fragmentMain\(/g));
  const written = (onlyHere, onlyThere) => `\n    GLSL: ${onlyHere.join("\n    GLSL: ")}\n    WGSL: ${onlyThere.join("\n    WGSL: ")}`;
  for (const name of new Set([...Object.keys(left), ...Object.keys(right)])) {
    const here = left[name] ?? new Set();
    const there = right[name] ?? new Set();
    const onlyHere = [...here].filter((statement) => !there.has(statement));
    const onlyThere = [...there].filter((statement) => !here.has(statement));
    const listed = INLINE_DIFFERENT[name];
    if (!listed) {
      assert.ok(onlyHere.length === 0 && onlyThere.length === 0, `${name} is written differently in the two main shaders, and is not listed in INLINE_DIFFERENT:${written(onlyHere, onlyThere)}`);
      continue;
    }
    const [glsl, wgsl] = listed.mayDiffer;
    assert.ok(onlyHere.length === glsl && onlyThere.length === wgsl, `${name} is listed for ${glsl} GLSL and ${wgsl} WGSL statements that differ, and now ${onlyHere.length} and ${onlyThere.length} do: a statement drifted since (${listed.reason}), bring it back or change the entry${written(onlyHere, onlyThere)}`);
  }
  for (const [name, listed] of Object.entries(INLINE_DIFFERENT)) {
    assert.ok(name in left || name in right, `${name} is listed, but no statement of either main shader assigns it any more`);
    assert.ok(listed.mayDiffer[0] + listed.mayDiffer[1] > 0, `${name} is listed as allowed to differ and reads the same on both sides now: take it out of INLINE_DIFFERENT`);
  }
});

// ------------------------------------------------------------ the analytic path
//
// The default path of the two main shaders is written once more, as a tree the engine
// evaluates in double precision without a frame (packages/runtime/renderer/
// shader_analytic.mbt): the radiance metric of rsi reads a surface by it. A third copy is
// a third place to drift, so it is held to the shaders' own text here, on both sides:
// every statement of the tree is a statement the default path takes — the same name and
// the same right side, in the shader's order — and every assignment the default path
// takes is either the tree's or is listed in SKIPPED with the reason it is left out. What
// the default path is, is declared here too: the program with none of the macros of
// VARIANTS on, and every branch it meets is in BRANCHES, so a new `if` fails the test until
// the tree states it or the table says why the reading need not carry it.

const ANALYTIC = analytic_statements();

// the macros the GLSL main asks about; the default program has none of them on
const VARIANTS = {
  HEIGHT_MAP: "the parallax lookup of a height map",
  CUTOUT: "the discard of the cutout mode",
  SPECULAR_AA: "the roughness widened by the normal's variance",
  LAMP_SHADOWS: "a lamp's shadow",
  LIGHT_RAMP: "the toon ramp",
  SCREEN_SCENE: "the reflection and the transmission read off the screen",
  REFRACTION: "the refracting volume",
  SKY_TABLE: "the sky's irradiance table",
  SCENE_INDIRECT: "the scene's own indirect light",
  SCREEN_OCCLUSION: "the occlusion off the screen",
  AO_MAP: "the occlusion map",
  SHELL: "the shell's opacity",
};

// a branch the default path meets, by its condition as `canonical` below spells it:
// `off` is left and its else taken, `on` is taken whenever there is direct light to
// shade, `guard` is the lamp loop's own bound, and `texel` is a texture's decode, which
// the reading is given instead of reading. A number is the Float32 the shader reads
const BRANCH = {
  glsl: {
    "srgb > 0.5": ["texel", "the decode of a texel under the sRGB colour space"],
    "pattern . x > 2.5": ["off", "the foam of a pattern"],
    "toon . z > 0.0001": ["off", "the anisotropic highlight"],
    "brdf > 0.5": ["off", "the energy-conserving model"],
    "toon . x > 0.5": ["off", "the toon shade"],
    "scatter > 0.0001 && toon . x < 0.5": ["off", "material scatter"],
    "shadeDiffuse > 0.0 || shadeSpecular > 0.0 || scatter > 0.0001 && toon . x < 0.5": ["on", "the shadow of what direct light there is"],
    "i >= fillCount": ["guard", "the lamps there are"],
    "skyModel > 1.5": ["off", "a constant ambient light"],
    "sky > 0.0001": ["off", "the sky dome"],
    "fog . x > 0.0001": ["off", "haze; its else is the fog"],
    "opacityMode == 3": ["off", "the additive blend"],
  },
  wgsl: {
    "heightScale > 0.0": ["off", "the parallax lookup of a height map"],
    "srgb > 0.5": ["texel", "the decode of a texel under the sRGB colour space"],
    "cutoutPass && opacityMode > 1.5 && opacityMode < 2.5 && opacity * texel . a < 0.5": ["off", "the discard of the cutout mode"],
    "specularAA": ["off", "the roughness widened by the normal's variance"],
    "pattern . x > 2.5": ["off", "the foam of a pattern"],
    "toon . z > 0.0001": ["off", "the anisotropic highlight"],
    "brdf > 0.5": ["off", "the energy-conserving model"],
    "toon . x > 0.5": ["off", "the toon shade"],
    "scatter > 0.0001 && toon . x < 0.5": ["off", "material scatter"],
    "shadeDiffuse > 0.0 || shadeSpecular > 0.0 || scatter > 0.0001 && toon . x < 0.5": ["on", "the shadow of what direct light there is"],
    "i >= fillCount": ["guard", "the lamps there are"],
    "fillNDotL > 0.0 && lampShadows > 0.0001": ["off", "a lamp's shadow"],
    "skyModel > 1.5": ["off", "a constant ambient light"],
    "sky > 0.0001": ["off", "the sky dome"],
    "skyModel > 0.5 && skyModel < 1.5": ["off", "the sky's irradiance table"],
    "skyModel > 0.5": ["off", "the ambient by the sky's table"],
    sceneIndirect: ["off", "the scene's own indirect light"],
    "aoMapFlag > 0.5": ["off", "the occlusion map"],
    "ssr > 0.0001 && roughness <= 0.6": ["off", "the reflection off the screen"],
    "fog . x > 0.0001": ["off", "haze; its else is the fog"],
    "transmission > 0.0001": ["off", "the transmission through the surface"],
    "shellPass && ( shell . x > 0.0001 || shell . y > 0.0001 )": ["off", "the shell's opacity"],
    "opacityMode > 2.5": ["off", "the additive blend"],
  },
};

const BRANCHES = Object.fromEntries(
  ["glsl", "wgsl"].map((side) => [side, Object.fromEntries(Object.entries(BRANCH[side]).map(([condition, branch]) => [condition.split(" ").map((token) => number(token) ?? token).join(" "), branch]))]),
);

// an assignment the default path takes that the tree does not state, by what it
// assigns, with the reason: what it computes is given to the reading instead, or is
// another path's own
const SKIPPED = {
  glsl: {
    uv: "the texture coordinate: a texture's business",
    n: "the surface's normal, given to the reading",
    heightVisibility: "the parallax's own shadow: 1 without a height map",
    v: "the direction to the camera, given to the reading with the camera",
    patternBase: "the base colour under a pattern: the base colour is given, and a pattern is another path",
    texel: "a texel of the base colour's texture",
    texelColour: "a texel of the base colour's texture",
    base: "the base colour, given to the reading",
    metallic: "the material, given to the reading",
    roughness: "the material, given to the reading",
    emissive: "the material, given to the reading",
    clearcoat: "the material, given to the reading",
    foam: "the foam of a pattern: 0 without one",
    split: "the energy model's split sum: 0 under the legacy model",
    shadeDiffuse: "the toon shade of the diffuse: nDotL under the PBR shade",
    diffuseLight: "the light the sky's table replaces: the environment on the default path",
    specularLight: "the light the reflection replaces: the environment on the default path",
    screenOcclusion: "the occlusion off the screen, given to the reading",
    occlusion: "the occlusion, given to the reading",
    emissiveTexel: "a texel of the emissive texture",
    emission: "the colour that emits: the base colour without an emissive texture, given to the reading",
    outColor: "the frame's blending and cutout, not the surface's colour",
    outOpacity: "the frame's blending and cutout, not the surface's colour",
  },
  wgsl: {
    uv: "the texture coordinate: a texture's business",
    bumped: "the normal as a height map bumps it: the input normal without one",
    hasBump: "whether a height map bumped the normal: false without one",
    n: "the surface's normal, given to the reading",
    heightVisibility: "the parallax's own shadow: 1 without a height map",
    v: "the direction to the camera, given to the reading with the camera",
    patternBase: "the base colour under a pattern: the base colour is given, and a pattern is another path",
    texel: "a texel of the base colour's texture",
    texelColour: "a texel of the base colour's texture",
    base: "the base colour, given to the reading",
    metallic: "the material, given to the reading",
    roughness: "the material, given to the reading",
    emissive: "the material, given to the reading",
    clearcoat: "the material, given to the reading",
    foam: "the foam of a pattern: 0 without one",
    split: "the energy model's split sum: 0 under the legacy model",
    shadeDiffuse: "the toon shade of the diffuse: nDotL under the PBR shade",
    diffuseLight: "the light the sky's table or the scene's indirect light replaces: the environment on the default path",
    screenOcclusion: "the occlusion off the screen, given to the reading",
    occlusion: "the occlusion, given to the reading",
    emissiveTexel: "a texel of the emissive texture",
    emission: "the colour that emits: the base colour without an emissive texture, given to the reading",
    outOpacity: "the frame's blending and cutout, not the surface's colour",
  },
};

// what the default path does that assigns nothing, in order, their types left out: the lamp
// loop's bound and the frame's own output
const CONTROL = { glsl: ["break"], wgsl: ["break", "return ( surface , outOpacity )"] };

// the one thing each set writes where the tree writes `shadow`: the shadow map read the
// caller answers with a ray; and the lamp the tree leaves unnamed, `[i]` in the loop
const REWRITES = {
  glsl: [[/\bshadowFactor\s*\(\s*n\s*,\s*l\s*\)/g, "shadow"]],
  wgsl: [[/\bshadowFactor\s*\(\s*input\s*\.\s*shadowCoord\s*,\s*n\s*,\s*input\s*\.\s*normal\s*,\s*l\s*,\s*input\s*\.\s*position\s*\.\s*xyz\s*\)/g, "shadow"]],
  tree: { glsl: [[/\buFill(Position|Color|Intensity)\b/g, "uFill$1[i]"]], wgsl: [] },
};

// the raw body of the main fragment shader that shades a surface, its comments cut
function rawMain(text, wgsl) {
  text = text.replace(/\/\/[^\n]*/g, "");
  const header = wgsl ? /\bfn fragmentMain\(/g : /\bvoid main\(\) \{/g;
  for (const match of text.matchAll(header)) {
    const open = text.indexOf("{", match.index);
    let depth = 0;
    for (let index = open; index < text.length; index += 1) {
      if (text[index] === "{") depth += 1;
      if (text[index] === "}") depth -= 1;
      if (depth === 0) {
        const body = text.slice(open + 1, index);
        if (body.includes("boundedHighlight(")) return body;
        break;
      }
    }
  }
  return assert.fail(`no main fragment shader that calls boundedHighlight in the ${wgsl ? "WGSL" : "GLSL"} set`);
}

const RANK = { "?": 1, "||": 2, "&&": 3, "==": 4, "!=": 4, "<": 5, "<=": 5, ">": 5, ">=": 5, "+": 6, "-": 6, "*": 7, "/": 7 };

// the bracket that closes the one at `index`
function bracketOf(stream, index, open, close) {
  let depth = 0;
  for (let at = index; at < stream.length; at += 1) {
    if (stream[at] === open) depth += 1;
    if (stream[at] === close) {
      depth -= 1;
      if (depth === 0) return at;
    }
  }
  return -1;
}

// an expression read as a tree of its operators, from `at` up to an operator looser
// than `floor`
function readValue(stream, at, floor) {
  let node;
  if (stream[at] === "-" || stream[at] === "!") {
    const inner = readValue(stream, at + 1, 9);
    node = { op: stream[at], args: [inner.node] };
    at = inner.at;
  } else if (stream[at] === "(") {
    const close = closeOf(stream, at);
    assert.ok(close >= 0, `a bracket that never closes: ${stream.slice(at, at + 8).join(" ")}`);
    const inner = readValue(stream, at + 1, 1);
    assert.equal(inner.at, close, `one expression in the brackets: ${stream.slice(at, close + 1).join(" ")}`);
    node = inner.node;
    at = close + 1;
  } else {
    assert.equal(typeof stream[at], "string", `an expression ends early: ${stream.join(" ")}`);
    node = stream[at];
    at += 1;
  }
  for (;;) {
    if (stream[at] === "(") {
      const close = closeOf(stream, at);
      assert.ok(close >= 0, `a call that never closes: ${stream.slice(at, at + 8).join(" ")}`);
      const arguments_ = [];
      let from = at + 1;
      let depth = 0;
      for (let inner = at + 1; inner <= close; inner += 1) {
        if (stream[inner] === "(" || stream[inner] === "[") depth += 1;
        if (stream[inner] === ")" || stream[inner] === "]") depth -= 1;
        if (inner === close || (stream[inner] === "," && depth === 0)) {
          arguments_.push(lean(stream.slice(from, inner)));
          from = inner + 1;
        }
      }
      if (arguments_.length === 1 && arguments_[0].length === 0) arguments_.length = 0;
      node = { op: "call", args: [node, ...arguments_] };
      at = close + 1;
    } else if (stream[at] === "[") {
      const close = bracketOf(stream, at, "[", "]");
      assert.ok(close >= 0, `an index that never closes: ${stream.slice(at, at + 8).join(" ")}`);
      node = { op: "index", args: [node, lean(stream.slice(at + 1, close))] };
      at = close + 1;
    } else if (stream[at] === "." && /^[A-Za-z_0-9]+$/.test(stream[at + 1] ?? "")) {
      node = { op: "member", args: [node, stream[at + 1]] };
      at += 2;
    } else break;
  }
  for (;;) {
    if (stream[at] === "?") {
      const yes = readValue(stream, at + 1, 2);
      assert.equal(stream[yes.at], ":", `a choice without its other value: ${stream.join(" ")}`);
      const no = readValue(stream, yes.at + 1, 2);
      node = { op: "?", args: [node, yes.node, no.node] };
      at = no.at;
      continue;
    }
    const precedence = RANK[stream[at]];
    if (precedence === undefined || precedence < floor) break;
    const right = readValue(stream, at + 1, precedence + 1);
    node = { op: stream[at], args: [node, right.node] };
    at = right.at;
  }
  return { node, at };
}

// the tree back as tokens, with brackets only where an operator needs them to keep
// the order the tokens had: `(a + b) * c` keeps its brackets, `(d * g * f) / max(...)`
// loses them, and `a + (b + c)` keeps its own
function writeValue(node, need) {
  if (typeof node === "string") return [node];
  const tight = node.op === "call" || node.op === "index" || node.op === "member";
  const unary = node.op === "-" || node.op === "!";
  const precedence = tight ? 11 : unary ? 9 : RANK[node.op];
  const out = [];
  if (precedence < need) out.push("(");
  if (tight) {
    out.push(...writeValue(node.args[0], 11));
    if (node.op === "call") out.push("(", ...node.args.slice(1).flatMap((argument, at) => (at ? [","] : []).concat(argument)), ")");
    else if (node.op === "index") out.push("[", ...node.args[1], "]");
    else out.push(".", node.args[1]);
  } else if (node.op === "?") out.push(...writeValue(node.args[0], 2), "?", ...writeValue(node.args[1], 2), ":", ...writeValue(node.args[2], 2));
  else if (unary) out.push(node.op, ...writeValue(node.args[0], 9));
  else out.push(...writeValue(node.args[0], precedence), node.op, ...writeValue(node.args[1], precedence + 1));
  if (precedence < need) out.push(")");
  return out;
}

function lean(stream) {
  if (stream[0] === "return") return ["return", ...lean(stream.slice(1))];
  // an assignment's two sides are expressions of their own
  let depth = 0;
  const at = stream.findIndex((token, index) => {
    const own = depth === 0;
    if (token === "(" || token === "[") depth += 1;
    if (token === ")" || token === "]") depth -= 1;
    return token === "=" && own && index > 0;
  });
  if (at >= 0) return [...lean(stream.slice(0, at)), "=", ...lean(stream.slice(at + 1))];
  const read = readValue(stream, 0, 1);
  assert.equal(read.at, stream.length, `one expression: ${stream.join(" ")}`);
  return writeValue(read.node, 0);
}

// one statement, a condition or a whole tree statement as one spelling: the declared
// rewrites, the normalisation both sets go through, and brackets only where an
// operator needs them
function canonical(text, side, tree = false) {
  const wgsl = side === "wgsl";
  for (const [from, to] of (tree ? REWRITES.tree : REWRITES)[side]) text = text.replace(from, to);
  assert.equal(/\bshadowFactor\b/.test(text), false, `${side}: \`${text}\` reads the shadow map as the tree cannot: declare how it is rewritten to \`shadow\` in REWRITES`);
  // a statement ends with its semicolon, which the compound assignments are read by
  if (!/;\s*$/.test(text)) text = `${text};`;
  const stream = normalise(`{ ${text} }`, wgsl, MACROS[wgsl ? "wgsl" : "glsl"]);
  return lean(stream.at(-1) === ";" ? stream.slice(0, -1) : stream);
}

// whether `part` lies in `whole` as a continuous run of tokens
function contains(whole, part) {
  return whole.length >= part.length && whole.some((_, at) => at + part.length <= whole.length && whole.slice(at, at + part.length).every((token, inner) => token === part[inner]));
}

// the statements of a main shader with whether the default path takes them
function pathStatements(side) {
  const kept = [];
  const takes = [];
  for (const line of rawMain(side === "wgsl" ? WGSL : GLSL, side === "wgsl").split("\n")) {
    const directive = /^\s*#(ifdef|ifndef|else|endif)\b\s*(\S*)/.exec(line);
    if (!directive) {
      if (takes.every((take) => take)) kept.push(line);
      continue;
    }
    const [ , kind, name] = directive;
    if (kind === "ifdef" || kind === "ifndef") {
      assert.ok(name in VARIANTS, `${side}: the main shader asks about ${name}, and VARIANTS does not list it`);
      takes.push(kind === "ifdef" ? false : true);
    } else if (kind === "else") {
      takes[takes.length - 1] = !takes.at(-1);
    } else {
      takes.pop();
    }
  }
  assert.equal(takes.length, 0, `${side}: a branch of the preprocessor is left open`);
  const stream = tokens(kept.join("\n"));
  const out = [];
  const frames = [];
  const seen = [];
  const unknown = [];
  const active = () => frames.every((frame) => frame.active);
  let waiting = null;
  let index = 0;
  let start = 0;
  let depth = 0;
  const flush = (end) => {
    if (end > start) out.push({ tokens: stream.slice(start, end), active: active() });
    start = end;
  };
  // the branch an `else` opens after the `if` frame `frame` closed: a block, or one
  // statement; `else if` hands the chain on to the `if` that follows
  const elseAfter = (frame) => {
    index += 1;
    if (stream[index] === "if") {
      waiting = { parent: frame.parent, taken: frame.taken };
      return;
    }
    const braced = stream[index] === "{";
    if (braced) index += 1;
    frames.push({ kind: "else", active: frame.parent && !frame.taken, braced });
    start = index;
  };
  while (index < stream.length) {
    const token = stream[index];
    if (["if", "for", "while"].includes(token) && stream[index + 1] === "(") {
      flush(index);
      const close = closeOf(stream, index + 1);
      assert.ok(close >= 0, `${side}: a branch condition that never closes: ${stream.slice(index, index + 8).join(" ")}`);
      const parent = waiting?.parent ?? active();
      const taken = waiting?.taken ?? false;
      waiting = null;
      if (token === "if") {
        const condition = canonical(stream.slice(index + 2, close).join(" "), side).join(" ");
        const branch = parent ? BRANCHES[side][condition] : undefined;
        if (parent && branch) seen.push(condition);
        if (parent && !branch) unknown.push(`${stream.slice(index, close + 1).join(" ")}   as \`${condition}\``);
        const on = branch !== undefined && (branch[0] === "on" || branch[0] === "guard");
        frames.push({ kind: "if", active: on, braced: stream[close + 1] === "{", parent, taken: taken || on });
      } else {
        frames.push({ kind: "loop", active: true, braced: stream[close + 1] === "{" });
      }
      // a branch in brackets holds its own opening bracket: it closes with its frame
      index = frames.at(-1).braced ? close + 2 : close + 1;
      start = index;
      continue;
    }
    if (token === "{") {
      flush(index);
      frames.push({ kind: "block", active: true, braced: true });
      index += 1;
      start = index;
      continue;
    }
    if (token === "}") {
      flush(index);
      const frame = frames.pop();
      assert.ok(frame && frame.braced, `${side}: a block closes that never opened`);
      index += 1;
      start = index;
      if (frame.kind === "if" && stream[index] === "else") elseAfter(frame);
      continue;
    }
    if (token === ";" && depth === 0) {
      flush(index);
      index += 1;
      start = index;
      // a branch without brackets holds one statement
      while (frames.length > 0 && !frames.at(-1).braced) {
        const frame = frames.pop();
        if (frame.kind === "if" && stream[index] === "else") {
          elseAfter(frame);
          break;
        }
      }
      continue;
    }
    if (token === "(" || token === "[") depth += 1;
    if (token === ")" || token === "]") depth -= 1;
    index += 1;
  }
  flush(stream.length);
  assert.equal(frames.length, 0, `${side}: a block of the main shader is left open`);
  assert.deepEqual(unknown, [], `${side}: the main shader branches on these, and BRANCHES does not say whether the default path takes them (state it in BRANCH, or change the tree)`);
  for (const statement of out) {
    if (["return", "discard", "break", "continue"].includes(statement.tokens[0])) statement.control = true;
    else {
      let inner = 0;
      statement.tokens.forEach((token, at) => {
        if (token === "(" || token === "[") inner += 1;
        if (token === ")" || token === "]") inner -= 1;
        // `x += e` is read as `x + = e`
        if (token === "=" && inner === 0 && statement.lhs === undefined) statement.lhs = "+-*/".includes(statement.tokens[at - 1]) ? statement.tokens[at - 2] : statement.tokens[at - 1];
      });
    }
    statement.canonical = memo(() => {
      try {
        return canonical(statement.tokens.join(" "), side);
      } catch (error) {
        return assert.fail(`${side}: the statement \`${statement.tokens.join(" ")}\` does not read as one: ${error.message.split("\n")[0]}`);
      }
    });
  }
  return { statements: out, seen };
}

// a value read once
function memo(read) {
  let read_ = null;
  return () => read_ ?? (read_ = read());
}

test("the analytic path is the default path of both main shaders: every statement of the tree is one the path takes, and every assignment the path takes is the tree's or is listed", () => {
  for (const side of ["glsl", "wgsl"]) {
    const { statements, seen } = pathStatements(side);
    const taken = statements.filter((statement) => statement.active);
    // nothing on the path returns, discards or jumps but what is declared
    assert.deepEqual(taken.filter((statement) => statement.control).map((statement) => statement.tokens.filter((token) => !TYPE.test(TYPE_ALIAS[token] ?? token)).join(" ")), CONTROL[side], `${side}: the statements of the default path that assign nothing`);
    const assigned = taken.filter((statement) => statement.lhs !== undefined);
    const matched = new Set();
    const skipped = new Set();
    for (const [function_, lines] of Object.entries(ANALYTIC[side])) {
      let last = -1;
      for (const line of lines) {
        const tokens_ = canonical(line, side, true);
        const returned = tokens_[0] === "return";
        const lhs = returned ? undefined : tokens_[0];
        const value = returned ? tokens_.slice(1) : tokens_.slice(2);
        // a bare name returned is the local the path assigned last
        const at = returned && value.length === 1
          ? assigned.findLastIndex((statement) => statement.lhs === value[0])
          : assigned.findIndex((statement) => (returned || statement.lhs === lhs) && contains(returned ? statement.canonical() : statement.canonical().slice(2), value));
        assert.ok(at >= 0, `${side} ${function_}: the tree writes \`${line}\` and the default path has no statement that says the same:
    ${taken.filter((statement) => returned ? !statement.control : statement.lhs === lhs).map((statement) => statement.tokens.join(" ")).join("\n    ")}`);
        assert.ok(at >= last, `${side} ${function_}: the tree writes \`${line}\` after one that matches a later statement of the shader (${last}, then ${at}): the tree's order is the shader's`);
        last = at;
        matched.add(at);
      }
    }
    assigned.forEach((statement, at) => {
      if (matched.has(at)) return;
      if (!(statement.lhs in SKIPPED[side])) assert.fail(`${side}: the default path takes \`${statement.tokens.join(" ")}\` and no statement of the tree says the same: state it in shader_analytic.mbt, or list ${statement.lhs} in SKIPPED with the reason`);
      skipped.add(statement.lhs);
    });
    for (const name of Object.keys(SKIPPED[side])) assert.ok(skipped.has(name), `${side}: ${name} is listed in SKIPPED, and the default path no longer assigns it: take it out`);
    for (const condition of Object.keys(BRANCHES[side])) assert.ok(seen.includes(condition), `${side}: the branch \`${condition}\` is listed in BRANCHES, and the main shader no longer takes it: take it out`);
  }
});
