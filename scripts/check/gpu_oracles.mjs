// Analytic physics and rendering oracles (111 checks x 2 backends = 222),
// split from scripts/check/gpu.mjs (V2 work package 5.5 / E7).
import { writeFile } from "node:fs/promises";

async function pageOracles(config) {
  config = config ?? {};
  const dump = config.dump;
  const dumps = {};
  const scopes = [];
  const runtime = await import(`./runtime.js?oracles=${Date.now()}`);
  // the build the page would load on this device, or the one ENGINE_TARGET names
  const plain = `./engine.wasm?oracles=${Date.now()}`;
  const engineBytes = new Uint8Array(await runtime.engine_bytes(config.engine === "wasm" ? plain : `./engine-gc.wasm?oracles=${Date.now()}`, plain));
  const gpuErrors = [];
  const standin = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
  let configuration = null;
  let current = null;
  const context = {
    configure(descriptor) { configuration = descriptor; },
    getCurrentTexture() {
      if (!current) {
        current = configuration.device.createTexture({
          size: [standin.width, standin.height],
          format: configuration.format,
          usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC,
        });
      }
      return current;
    },
    getCanvas() { return standin; },
  };
  standin.getContext = (kind) => (kind === "webgpu" ? context : null);
  const gpu = await runtime.create_webgpu_renderer(standin);
  if (!gpu) return { fatal: "requestAdapter() returned null, so WebGPU cannot be exercised" };
  gpu.device.addEventListener("uncapturederror", (event) => gpuErrors.push(String(event.error?.message ?? event.error)));
  let deviceState = "alive";
  gpu.device.lost.then((info) => { deviceState = `${info.reason}: ${info.message}`; });
  const readGpu = async () => {
    await gpu.device.queue.onSubmittedWorkDone();
    const width = standin.width;
    const height = standin.height;
    const rowBytes = 256 * Math.ceil(width * 4 / 256);
    const buffer = gpu.device.createBuffer({ size: rowBytes * height, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ });
    const encoder = gpu.device.createCommandEncoder();
    encoder.copyTextureToBuffer({ texture: current }, { buffer, bytesPerRow: rowBytes }, [width, height]);
    gpu.device.queue.submit([encoder.finish()]);
    await gpu.device.queue.onSubmittedWorkDone();
    await buffer.mapAsync(GPUMapMode.READ);
    const raw = new Uint8Array(buffer.getMappedRange());
    const swapRedBlue = String(configuration.format).startsWith("bgra");
    const pixels = new Uint8Array(width * height * 4);
    for (let pixel = 0; pixel < width * height; pixel += 1) {
      const source = Math.floor(pixel / width) * rowBytes + (pixel % width) * 4;
      pixels[pixel * 4] = raw[source + (swapRedBlue ? 2 : 0)];
      pixels[pixel * 4 + 1] = raw[source + 1];
      pixels[pixel * 4 + 2] = raw[source + (swapRedBlue ? 0 : 2)];
      pixels[pixel * 4 + 3] = 255;
    }
    return pixels;
  };
  current = null;
  const glRenderer = runtime.create_webgl2_renderer(document.createElement("canvas"));
  const glEngine = runtime.create_agent_field(engineBytes);
  glEngine.setRenderer(glRenderer);
  const gpuEngine = runtime.create_agent_field(engineBytes);
  gpuEngine.setRenderer(gpu);
  const gl = glRenderer.gl;
  let width = 0;
  let height = 0;
  const render = async (engine, backend, probe, still) => {
    current = null;
    const plan = engine.renderPlan();
    const graph = runtime.build_render_graph(plan);
    const draw = (renderer) => {
      if (still) renderer.renderStill(plan, graph, still[0], still[1], still[2]);
      else renderer.render(plan, graph);
    };
    if (backend === "webgl2") draw(glRenderer);
    else {
      if (probe) gpu.device.pushErrorScope("validation");
      draw(gpu);
      if (probe) {
        await gpu.device.queue.onSubmittedWorkDone();
        const error = await gpu.device.popErrorScope();
        scopes.push(`${probe}: ${error ? error.message : "clean"}`);
      }
    }
    return plan;
  };
  const readGl = () => {
    // the renderer sizes its canvas on the first frame, so ask for it here
    width = gl.drawingBufferWidth;
    height = gl.drawingBufferHeight;
    const raw = new Uint8Array(width * height * 4);
    gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, raw);
    const flipped = new Uint8Array(width * height * 4);
    for (let row = 0; row < height; row += 1) flipped.set(raw.subarray((height - 1 - row) * width * 4, (height - row) * width * 4), row * width * 4);
    return flipped;
  };
  const capture = async (engine, backend, label, still) => {
    await render(engine, backend, dump && label, still);
    const pixels = await (backend === "webgl2" ? readGl() : readGpu());
    if (dump && label && backend === dump && (!config.dumpLabels || config.dumpLabels.split(",").includes(label))) {
      const bytes = new Uint8Array(width * height * 4);
      for (let y = 0; y < height; y += 1) for (let x = 0; x < width; x += 1) for (let c = 0; c < 4; c += 1) bytes[(y * width + x) * 4 + c] = pixels[(y * width + x) * 4 + c];
      dumps[label] = { width, height, chunks: [] };
      for (let offset = 0; offset < bytes.length; offset += 65536) {
        let text = "";
        for (let index = offset; index < Math.min(offset + 65536, bytes.length); index += 1) text += String.fromCharCode(bytes[index]);
        dumps[label].chunks.push(btoa(text));
      }
    }
    return pixels;
  };
  const toLinear = (value) => {
    const s = value / 255;
    return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  };
  // the engine's own tone curve, as written in both shaders
  const aces = (x) => {
    const n = x * (2.51 * x + 0.03);
    return Math.min(Math.max(n / (n + 2.43 * (0.14 * x + 0.59) + 0.0001), 0), 1);
  };
  const unaces = (y) => {
    let low = 0;
    let high = 8;
    for (let iteration = 0; iteration < 48; iteration += 1) {
      const middle = (low + high) / 2;
      if (aces(middle) < y) low = middle;
      else high = middle;
    }
    return (low + high) / 2;
  };
  const toDisplayBytes = (value) => {
    const s = value <= 0.0031308 ? value * 12.92 : 1.055 * value ** (1 / 2.4) - 0.055;
    return s * 255;
  };
  // display bytes -> linear radiance (what the scene buffer holds) and back
  const toRadiance = (byte) => unaces(toLinear(byte));
  const toTonedBytes = (value) => toDisplayBytes(aces(value));
  const patchRadiance = (pixels, at) => {
    let sum = 0;
    let count = 0;
    for (let y = at[1] - 2; y < at[1] + 2; y += 1) {
      for (let x = at[0] - 2; x < at[0] + 2; x += 1) {
        const base = (y * width + x) * 4;
        sum += (toLinear(pixels[base]) + toLinear(pixels[base + 1]) + toLinear(pixels[base + 2])) / 3;
        count += 1;
      }
    }
    return unaces(sum / count);
  };
  const centreRadiance = (pixels) => {
    let sum = 0;
    let count = 0;
    for (let y = height / 2 - 4; y < height / 2 + 4; y += 1) {
      for (let x = width / 2 - 4; x < width / 2 + 4; x += 1) {
        const base = (y * width + x) * 4;
        sum += (toLinear(pixels[base]) + toLinear(pixels[base + 1]) + toLinear(pixels[base + 2])) / 3;
        count += 1;
      }
    }
    return unaces(sum / count);
  };
  // the brightest pixel within the card the highlight scene puts at the centre of the frame,
  // as radiance (the frame's corner is the renderer's own background)
  const peakRadiance = (pixels) => {
    let best = 0;
    for (let y = height / 2 - 56; y < height / 2 + 56; y += 1) {
      for (let x = width / 2 - 56; x < width / 2 + 56; x += 1) {
        best = Math.max(best, pixels[(y * width + x) * 4]);
      }
    }
    return toRadiance(best);
  };
  const planeScene = (engine, lightDistance, tilt) => {
    engine.reset(77);
    const plane = engine.buildMesh({ kind: "plane", width: 6, depth: 6 });
    // 90 degrees about x turns the plane's upward normal towards +z, where
    // the camera and the light both sit; the yaw then reduces the cosine.
    // This orientation also guards the normal matrix: with a transposed one
    // the yaw leaves the shading unchanged and the plane stays fully lit.
    const spawned = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], rotation: [Math.PI / 2, tilt, 0], scale: [1, 1, 1], color: 0x808080 });
    engine.material(spawned.lastSpawned, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0, 5], [0, 0, 0]);
    engine.light([0, 0, lightDistance], 0xffffff);
    engine.environment({ exposure: 0.25, ambientColor: 0xffffff, ambientIntensity: 0 });
  };
  // Closed-form diffuse radiance of the grey plane: albedo * attenuation * cos / pi
  // times the light's radiance (180) and the exposure.
  const albedo = (128 / 255) ** 2.2;
  const expected = (distance, cos) => albedo * (1 / (1 + 0.12 * distance * distance)) * cos / Math.PI * 180 * 0.25;
  const attenuation = (distance) => 1 / (1 + 0.12 * distance * distance);
  const specToDiffuse = (cos) => {
    // GGX specular at roughness 1 relative to the diffuse term, for the oracle's geometry
    const k = 0.5;
    const g = (x) => x / (x * (1 - k) + k);
    const half = Math.sqrt((1 + cos) / 2);
    const fresnel = 0.04 + 0.96 * (1 - half) ** 5;
    const specular = (1 / Math.PI) * g(cos) * g(cos) * fresnel / (4 * cos);
    return specular / ((1 - fresnel) * cos / Math.PI);
  };
  const radiance = (distance, cos) => expected(distance, cos) * (1 + specToDiffuse(cos));
  // A lamp is an entity component, so its holder is part of the scene: it
  // sits above the axis at (0, 1.5, height), clear of the sampled patch and
  // of the shadow its key light would throw there. A black key light leaves
  // the lamp alone; a cleared lamp leaves the key alone; together their
  // radiance adds in the linear domain, before the tone curve.
  const lampGeometry = (height) => {
    const distance = Math.hypot(1.5, height);
    return { distance, cos: height / distance };
  };
  // environment() replaces the whole set, so every scene passes all of it.
  const lampScene = (engine, height, keyColor, exposure) => {
    planeScene(engine, 8, 0);
    const holder = engine.spawn({ shape: "orb", position: [0, 1.5, height], scale: [0.01, 0.01, 0.01], color: 0x000000 });
    engine.light([0, 0, 8], keyColor);
    engine.lamp({ target: holder.lastSpawned, color: 0xffffff, intensity: 1 });
    engine.environment({ exposure, ambientColor: 0xffffff, ambientIntensity: 0 });
  };
  const lampRadiance = (height, exposure) => {
    const { distance, cos } = lampGeometry(height);
    return albedo * attenuation(distance) * cos / Math.PI * 30 * exposure * (1 + specToDiffuse(cos));
  };
  // A camera-facing plane at the origin with the colour, the material, the key light, the
  // ambient, the exposure and the lamps a case names, with a slab over the centre when it
  // names one. What the radiance metric of rsi reads of the plane's centre is held to the
  // frame's own pixel there. Every case stays on the default path of the main shaders (no
  // map, no screen effect), which is what the reading covers, and is exposed so the
  // reading lands near a radiance of 1, where a level of the frame costs about 1.5% of it
  // (17% at 0.02, 10% at 4).
  const analyticPlane = (engine, color, material, key, ambient, exposure, light, slab, lampHeight) => {
    engine.reset(93);
    const plane = engine.buildMesh({ kind: "plane", width: 6, depth: 6 });
    const target = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color });
    engine.material(target.lastSpawned, { metallic: material[0], roughness: material[1], emissive: 0, pattern: 0, patternScale: 1, clearcoat: material[2] });
    engine.camera([0, 0, 5], [0, 0, 0]);
    engine.light(light, key);
    if (slab) engine.spawn({ shape: "cube", position: slab, scale: [0.3, 1, 0.3], color: 0x808080 });
    if (lampHeight) {
      const holder = engine.spawn({ shape: "orb", position: [0, 1.5, lampHeight], scale: [0.01, 0.01, 0.01], color: 0x000000 });
      engine.lamp({ target: holder.lastSpawned, color: 0xffffff, intensity: 1 });
    }
    engine.environment({ exposure, ambientColor: 0xffffff, ambientIntensity: ambient });
    return target.lastSpawned;
  };
  // the three lanes of the plane's centre in the linear frame, by the metric itself; the
  // one candidate is the scene as it stands, so the run commits nothing
  const analyticReading = (engine, target) => {
    const reading = engine.rsi({ target, metrics: ["r", "g", "b"].map((lane) => ({ kind: "radiance", name: lane, as: lane, space: "linear", to: 0 })), mutations: [{ op: "set", ops: [] }], budget: { candidates: 1 } });
    return { lanes: reading.code === 0 ? reading.baseline.metrics.map((metric) => metric.read) : [NaN, NaN, NaN], code: reading.code, findings: (reading.diagnostics ?? []).map((finding) => finding.code) };
  };
  const sphereScene = (engine, distance) => {
    engine.reset(78);
    engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.5, 0.5, 0.5], color: 0xffffff });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0, distance], [0, 0, 0]);
    engine.light([0, 4, distance], 0xffffff);
    engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
  };
  const sphereWidth = (pixels) => {
    const row = Math.floor(height / 2);
    let count = 0;
    for (let x = 0; x < width; x += 1) if (pixels[(row * width + x) * 4] > 100) count += 1;
    return count;
  };
  // A thin slab floating `height` above the floor, lit from (11, 11, 0), seen
  // from above at x = -2: the slab's shadow falls to its left, in view. The
  // penumbra of an area light is tan(angle) * (caster-receiver distance), so
  // its measured width must scale with the height; the edge of a point light
  // does not. Both heights sit well inside the blocker search radius, where
  // the measured 10%-90% width is proportional to the height. Built-in shapes
  // are two units wide: half-extent equals the scale.
  const slabHeight = 0.05;
  const traces = [];
  const shadowScene = (engine, height, halfWidth, softness) => {
    engine.reset(79);
    engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [12, 1, 12], color: 0x808080 });
    if (height > 0) engine.spawn({ shape: "cube", position: [0, height, 0], scale: [halfWidth, slabHeight, 2], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.material(2, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([-2, 4.2, 0.3], [-2, 0, 0]);
    engine.light([11, 11, 0], 0xffffff);
    engine.environment({ exposure: 2, ambientColor: 0xffffff, ambientIntensity: 0, shadowSoftness: softness });
  };
  // A two-unit column on the floor under a light eight degrees above the
  // horizon: its shadow runs fourteen units along z. The soft path has to keep
  // most of what the hard path keeps (a bias that grew with the slope used to
  // exceed the caster's whole depth extent at that elevation, and the shadow
  // washed out), and the floor beside the shadow has to stay lit (the
  // receiver-plane extrapolation must not turn into acne). Each quotient
  // divides the frame by the same floor without the caster.
  const lowSunScene = (engine, softness, bare) => {
    engine.reset(89);
    engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [12, 1, 12], color: 0x808080 });
    if (!bare) engine.spawn({ shape: "cube", position: [0, 1, 0], scale: [0.25, 1, 0.25], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.material(2, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 9, 7], [0, 0, 4]);
    const elevation = (8 * Math.PI) / 180;
    engine.light([0, 6 * Math.sin(elevation), -6 * Math.cos(elevation)], 0xffffff);
    engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0, shadowSoftness: softness });
  };
  const columnRadiance = (pixels, x) => {
    let sum = 0;
    let count = 0;
    for (let y = Math.floor(height / 2) - 8; y < Math.floor(height / 2) + 8; y += 1) {
      const base = (y * width + x) * 4;
      sum += (toLinear(pixels[base]) + toLinear(pixels[base + 1]) + toLinear(pixels[base + 2])) / 3;
      count += 1;
    }
    return unaces(sum / count);
  };
  // Width, in pixels, of the 10%-90% transition at the shadow's outer (left)
  // edge. The shadowed frame is divided column by column by the same floor
  // rendered without the caster, which cancels the light's distance falloff:
  // the quotient runs from 1 (lit) to mix(0.25, 1, 0) (umbra).
  const penumbraWidth = async (engine, backend, height, halfWidth, softness, trace) => {
    shadowScene(engine, height, halfWidth, softness);
    const shadowed = await capture(engine, backend);
    shadowScene(engine, 0, halfWidth, softness);
    const lit = await capture(engine, backend);
    let ten = -1;
    let ninety = -1;
    const quotients = [];
    for (let x = 60; x < width && ninety < 0; x += 1) {
      const quotient = columnRadiance(shadowed, x) / columnRadiance(lit, x);
      quotients.push(quotient.toFixed(2));
      if (ten < 0 && quotient < 0.925) ten = x;
      else if (ten >= 0 && quotient < 0.325) ninety = x;
    }
    if (trace) traces.push(`quotients from x=60: ${quotients.join(" ")}`);
    return ninety - ten;
  };
  // The indirect diffuse light. With ambientModel "sky" a surface takes the
  // sky integrated over its own normal's hemisphere, so a wall reads the same
  // from wherever the camera looks; the hemisphere model follows the reflected
  // view ray, and the same wall seen from above drops to the ground tier. The
  // key light is off, so the ambient term is all that is left.
  const ambientWall = (engine, model, eye) => {
    engine.reset(86);
    engine.spawn({ shape: "cube", position: [0, 0, -0.5], scale: [6, 6, 1], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera(eye, [0, 0, 0]);
    engine.light([-4, 8, 5], 0x000000);
    engine.environment({ ambientColor: 0xffffff, ambientIntensity: 1, ambientModel: model });
  };
  const ambientBlock = (engine) => {
    engine.reset(87);
    engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 1], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([3, 2.5, 3], [0, 0.2, 0]);
    engine.light([-4, 8, 5], 0x000000);
    engine.environment({ ambientColor: 0xffffff, ambientIntensity: 1, ambientModel: "sky" });
  };
  // A glossy floor mirrors an emissive orb: the image sits where the line
  // from the camera to the orb's mirror image crosses the floor. The trace
  // replaces the specular share of the environment light, so the floor shows
  // the orb's radiance times fenv, the engine's split-sum approximation at
  // the floor's roughness and view angle (the sky itself is off here, and a
  // roughness of 0.05 spreads the cone over about one pixel: one ray, full
  // coverage). A floor point whose mirror ray misses everything must not
  // move.
  // The emitters are the only light: with the key light on, the orb's centre
  // (which the camera sees) and its underside (which the mirror sees) are lit
  // differently, and the expectation below reads the emitter's radiance from
  // the colour it shows.
  const mirrorCamera = [0, 0.9, 6];
  // floor.transmission makes the mirror a surface that shows the scene behind it;
  // floor.exposure scales the whole scene
  const mirrorScene = (engine, strength, roughness = 0.05, floor = {}) => {
    engine.reset(80);
    engine.spawn({ shape: "cube", position: [0, -0.05, 0], scale: [12, 0.05, 12], color: 0x404040 });
    engine.material(1, { metallic: 0, roughness, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    if (floor.transmission !== undefined) engine.transmission(1, floor.transmission);
    engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.4, 0.4, 0.4], color: 0xFF0000 });
    engine.material(2, { metallic: 0, roughness: 0.9, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
    // a single-layer quad: closed meshes blend their front and back faces
    // when they do not write depth, so what they show is not one blend
    const card = engine.buildMesh({ kind: "plane", width: 0.8, depth: 0.8 });
    const pane = engine.spawnMesh({ meshId: card.id, position: [2.4, 1, 0], rotation: [Math.PI / 2, 0, 0], color: 0x20FF40 }).lastSpawned;
    engine.material(pane, { metallic: 0, roughness: 0.9, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.opacity(pane, 0.6);
    engine.camera(mirrorCamera, [0, 0.3, 0]);
    engine.light([-4, 8, 5], 0x000000);
    engine.environment({ ssrStrength: strength, ambientIntensity: 0, exposure: floor.exposure ?? 1 });
  };
  // A single-layer glossy sheet at half opacity lying where the mirror point is,
  // over a floor that is not glossy. It is blended, so the main shader still
  // traces its reflection inline, and the reflection reaches the frame in the
  // sheet's own proportion.
  const sheetScene = (engine, strength) => {
    engine.reset(82);
    engine.spawn({ shape: "cube", position: [0, -0.05, 0], scale: [12, 0.05, 12], color: 0x404040 });
    engine.material(1, { metallic: 0, roughness: 0.9, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.4, 0.4, 0.4], color: 0xFF0000 });
    engine.material(2, { metallic: 0, roughness: 0.9, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
    const sheet = engine.buildMesh({ kind: "plane", width: 2, depth: 2 });
    const pane = engine.spawnMesh({ meshId: sheet.id, position: [mirrorPoint[0], 0.01, mirrorPoint[2]], color: 0x404040 }).lastSpawned;
    engine.material(pane, { metallic: 0, roughness: 0.05, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.opacity(pane, 0.5);
    engine.camera(mirrorCamera, [0, 0.3, 0]);
    engine.light([-4, 8, 5], 0x000000);
    engine.environment({ ssrStrength: strength, ambientIntensity: 0, exposure: 0.5 });
  };
  // A lamp over a plane with an opaque card right under it. With lamp shadows
  // on, the point beneath the card loses the lamp's light and falls to the
  // level it has with no lamp at all; a point well outside the card's shadow
  // keeps it. The key light is off and the ambient stays on, so "no lamp" is a
  // level to compare against rather than black.
  // The occlusion contract: ambient occlusion darkens indirect diffuse light and nothing else.
  // Two walls make a corner. Under the key light alone the corner must not move at all when the
  // effect is switched on; under the ambient alone it must darken, while the open floor away
  // from the corner stays as it was.
  const cornerCamera = [3.2, 2.4, 3.6];
  const cornerPoint = [-1.2, 0, -1.2];
  const cornerOpen = [1.4, 0, 1.4];
  const cornerScene = (engine, strength, light, ambient) => {
    engine.reset(88);
    const matte = { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
    engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [4, 0.5, 4], color: 0x808080 });
    engine.material(1, matte);
    engine.spawn({ shape: "cube", position: [-2, 1.5, 0], scale: [0.1, 2, 4], color: 0x808080 });
    engine.material(2, matte);
    engine.spawn({ shape: "cube", position: [0, 1.5, -2], scale: [4, 2, 0.1], color: 0x808080 });
    engine.material(3, matte);
    engine.camera(cornerCamera, [-0.4, 0.6, -0.4]);
    engine.light([-3, 6, 4], light);
    engine.environment({ aoStrength: strength, aoRadius: 1.0, ambientColor: 0xffffff, ambientIntensity: ambient });
  };
  // The specular level scales the dielectric lobe and nothing else. A grey orb with the light behind
  // the camera shows its highlight at the centre pixel; its radiance must rise strictly with the
  // level, from the diffuse floor alone at 0 to the full lobe at 1.
  const glossScene = (engine, specular) => {
    engine.reset(89);
    engine.spawn({ shape: "orb", scale: [1, 1, 1], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 0.3, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.specular(1, specular);
    engine.camera([0, 0, 4], [0, 0, 0]);
    engine.light([0, 0, 8], 0xfff1d6);
    engine.environment({ ambientIntensity: 0 });
  };
  // The key light's highlight on a metal plane follows the GGX peak 1 / (pi r^4): from one
  // roughness to a smoother one the peak rises by (r / r')^4. A grey light of `level` (its
  // colour is linearised as (level / 255)^2.2, so it dims much faster than the level) keeps
  // each peak on the readable part of the tone curve.
  const highlightScene = (engine, roughness, level) => {
    engine.reset(92);
    const mesh = engine.buildMesh({ kind: "plane", width: 2.0, depth: 2.0 });
    const card = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], rotation: [Math.PI / 2 - 0.03, 0, 0], color: 0xffffff }).lastSpawned;
    engine.material(card, { metallic: 1, roughness, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0, 5], [0, 0, 0]);
    engine.light([0, 0.3, 5], (level << 16) | (level << 8) | level);
    engine.environment({ exposure: 0.25, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0 });
  };
  // The opacity mode: a card with opacity 0.4 in front of an emissive wall. Cutout discards it
  // (the wall is untouched), cutout at 0.6 keeps it whole (depth written, nothing of the wall),
  // and the automatic mode blends it over the wall.
  const cardScene = (engine, mode, opacity) => {
    engine.reset(90);
    const matte = { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
    engine.spawn({ shape: "cube", position: [0, 0, -2], scale: [4, 4, 0.1], color: 0xffffff });
    engine.material(1, { ...matte, emissive: 1 });
    if (mode) {
      const card = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const pane = engine.spawnMesh({ meshId: card.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: 0x101010 }).lastSpawned;
      engine.material(pane, matte);
      engine.opacity(pane, opacity);
      engine.opacityMode(pane, mode);
    }
    engine.camera([0, 0, 5], [0, 0, 0]);
    engine.light([-3, 6, 4], 0x000000);
    engine.environment({ ambientIntensity: 0 });
  };
  // Anisotropic filtering: a checkerboard floor seen at a grazing angle. Without it the far half
  // blurs into grey because one mip level follows the whole stretched footprint; with it the
  // checks stay distinct, so the mean horizontal gradient across the far rows rises while the
  // near rows, already sharp, barely move.
  const checks = new Uint8Array(256 * 256 * 4);
  for (let y = 0; y < 256; y += 1) {
    for (let x = 0; x < 256; x += 1) {
      const value = ((x >> 4) + (y >> 4)) % 2 ? 255 : 0;
      const at = (y * 256 + x) * 4;
      checks[at] = value;
      checks[at + 1] = value;
      checks[at + 2] = value;
      checks[at + 3] = 255;
    }
  }
  const grazingScene = (engine, anisotropy) => {
    engine.reset(91);
    const floor = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [6, 0.05, 6], color: 0xffffff }).lastSpawned;
    engine.material(floor, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
    const texture = engine.uploadTexture({ width: 256, height: 256, pixels: checks, wrap: 0, filter: 1 });
    engine.texture(floor, texture.id);
    engine.uvTransform(floor, { scale: [6, 6], offset: [0, 0] });
    engine.camera([0, 0.9, 5.5], [0, 0, -2]);
    engine.light([-3, 6, 4], 0x000000);
    engine.environment({ ambientIntensity: 0, exposure: 0.5 });
    return anisotropy;
  };
  // a camera-facing quad wearing a normal map that is one constant slope, its key light to the
  // right and above: a slope that rises toward the light turns its normal away from it and must
  // read darker than the flat quad by Lambert's law alone. The tangent frame comes from screen
  // derivatives, whose y runs upward in a GL window and downward in a frame buffer, so a frame
  // that does not follow the determinant's sign lights the relief inside out (the WebGL2 one
  // did, on both axes, until 2026-12-14, which every strong normal map then showed between the
  // backends). Returns the normal as the shader decodes the map.
  const normalLight = (() => { const at = [3, 1.5, 8]; const length = Math.hypot(...at); return at.map((value) => value / length); })();
  // the quad's u runs to the right of the screen and its v runs down it (a map's first row is
  // its top), so a tangent-space normal (nx, ny, nz) is the world vector (nx, -ny, nz) here
  const cosine = (normal) => normal[0] * normalLight[0] - normal[1] * normalLight[1] + normal[2] * normalLight[2];
  const normalFrameScene = (engine, slope) => {
    engine.reset(93);
    const plane = engine.buildMesh({ kind: "plane", width: 6, depth: 6 });
    const spawned = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color: 0x808080 });
    engine.material(spawned.lastSpawned, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.specular(spawned.lastSpawned, 0);
    const length = Math.hypot(slope[0], slope[1], 1);
    const bytes = [slope[0] / length, slope[1] / length, 1 / length].map((value) => Math.round((value * 0.5 + 0.5) * 255));
    const pixels = new Uint8Array(64);
    for (let at = 0; at < 16; at += 1) pixels.set([...bytes, 255], at * 4);
    const texture = engine.uploadTexture({ width: 4, height: 4, pixels, wrap: 1, filter: 1 });
    engine.normalTexture(spawned.lastSpawned, texture.id);
    engine.camera([0, 0, 5], [0, 0, 0]);
    engine.light([3, 1.5, 8], 0xffffff);
    engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
    return bytes.map((value) => value / 127.5 - 1);
  };
  // a ratio that stays a finite number when the 1x rows are uniformly grey (zero gradient)
  const sharpnessRatio = (sharp, plain) => plain > 0.5 ? sharp / plain : sharp > 0.5 ? 99 : 1;
  // the mean absolute horizontal gradient of the display bytes across a band of rows
  const bandSharpness = (pixels, rows, frameWidth) => {
    let sum = 0;
    let count = 0;
    for (const y of rows) {
      for (let x = Math.floor(frameWidth * 0.3); x < Math.floor(frameWidth * 0.7); x += 1) {
        const at = (y * frameWidth + x) * 4;
        sum += Math.abs(pixels[at] - pixels[at + 4]);
        count += 1;
      }
    }
    return sum / count;
  };
  const lampCard = [3, 0, 0];
  const lampCardScene = (engine, lampShadows, withLamp) => {
    engine.reset(85);
    engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [8, 0.5, 8], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.spawn({ shape: "cube", position: [0, 1.2, 0], scale: [0.5, 0.02, 0.5], color: 0x202020 });
    engine.material(2, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    // small enough to sit inside the map's near plane: a holder never shadows its own lamp
    const holder = engine.spawn({ shape: "orb", position: [0, 1.6, 0], scale: [0.05, 0.05, 0.05], color: 0xffffff }).lastSpawned;
    if (withLamp) engine.lamp({ target: holder, color: 0xffffff, intensity: 1 });
    engine.camera([0, 5, 7], [0, 0, 0]);
    engine.light([-3, 6, 4], 0x000000);
    engine.environment({ lampShadows, ambientColor: 0xffffff, ambientIntensity: 1 });
  };
  const darkCamera = [0, 0.9, 6];
  const darkPoint = [0, 0, 1.5];
  const darkWall = [0, 0.795, -2.375];
  const darkScene = (engine, strength, exposure = 1) => {
    engine.reset(84);
    engine.spawn({ shape: "cube", position: [0, -0.05, 0], scale: [12, 0.05, 12], color: 0x404040 });
    engine.material(1, { metallic: 0, roughness: 0.05, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.spawn({ shape: "cube", position: [0, 1.2, -2.4], scale: [5, 5, 0.05], color: 0x000000 });
    engine.material(2, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera(darkCamera, [0, 0.3, 0]);
    engine.light([-4, 8, 5], 0xfff1d6);
    engine.environment({ ssrStrength: strength, ambientColor: 0xffffff, ambientIntensity: 1, exposure });
  };
  const reach = mirrorCamera[1] / (mirrorCamera[1] + 1);
  // where the line from the camera to the orb's mirror image crosses the floor
  const mirrorOf = (orb) => [mirrorCamera[0] + (orb[0] - mirrorCamera[0]) * reach, 0, mirrorCamera[2] + (0 - mirrorCamera[2]) * reach];
  const mirrorPoint = mirrorOf([0, 1, 0]);
  const alphaOrb = [2.4, 1, 0];
  const alphaPoint = mirrorOf(alphaOrb);
  const controlPoint = [-2.4, 0, mirrorPoint[2]];
  const project = (plan, point) => {
    const c = plan.camera.position;
    const t = plan.camera.target;
    const forward = [t.x - c.x, t.y - c.y, t.z - c.z];
    const norm = (v) => { const n = Math.hypot(...v); return v.map((x) => x / n); };
    const forwardN = norm(forward);
    const rightN = norm([-forwardN[2], 0, forwardN[0]]);
    const upN = [rightN[1] * forwardN[2] - rightN[2] * forwardN[1], rightN[2] * forwardN[0] - rightN[0] * forwardN[2], rightN[0] * forwardN[1] - rightN[1] * forwardN[0]];
    const rel = [point[0] - c.x, point[1] - c.y, point[2] - c.z];
    const cz = rel[0] * forwardN[0] + rel[1] * forwardN[1] + rel[2] * forwardN[2];
    const ndcX = (rel[0] * rightN[0] + rel[1] * rightN[1] + rel[2] * rightN[2]) * plan.camera.focal / (width / height) / cz;
    const ndcY = (rel[0] * upN[0] + rel[1] * upN[1] + rel[2] * upN[2]) * plan.camera.focal / cz;
    return [Math.round((ndcX * 0.5 + 0.5) * width), Math.round((0.5 - ndcY * 0.5) * height)];
  };
  const patchMean = (pixels, at) => {
    const mean = [0, 0, 0];
    let count = 0;
    for (let y = at[1] - 3; y < at[1] + 3; y += 1) {
      for (let x = at[0] - 3; x < at[0] + 3; x += 1) {
        const base = (y * width + x) * 4;
        mean[0] += pixels[base]; mean[1] += pixels[base + 1]; mean[2] += pixels[base + 2];
        count += 1;
      }
    }
    return mean.map((value) => value / count);
  };
  const distance = (a, b) => (Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2])) / 3;
  // Static accumulation: the still path averages jittered frames of one tick
  // into a float target. A thin slab 6 units away, yawed so its top silhouette
  // crosses the rows at a shallow slope, gives every sub-pixel phase along the
  // edge, and each pixel's coverage by the slab is known in closed form: the
  // area of the pixel square below the projected edge. The coverage measured
  // from the frame against that area is the aliasing that remains.
  const stillDepth = 5.9;
  const stillScene = (engine, yaw) => {
    engine.reset(86);
    // purely emissive: no light gradient and no shadow along the edge, so the
    // coverage read from a pixel is not confused with its shading
    engine.spawn({ shape: "cube", position: [0, 0, 6], rotation: [0, yaw, 0], scale: [1.5, 1, 0.1], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0.7, 0], [0, 0.7, 6]);
    engine.light([0, 3, 0], 0x000000);
    engine.environment({ exposure: 0.5, ambientColor: 0xffffff, ambientIntensity: 0 });
  };
  const projectExact = (plan, point) => {
    const c = plan.camera.position;
    const t = plan.camera.target;
    const forward = [t.x - c.x, t.y - c.y, t.z - c.z];
    const n = Math.hypot(...forward);
    const f = forward.map((v) => v / n);
    const r0 = [-f[2], 0, f[0]];
    const rn = Math.hypot(...r0);
    const r = r0.map((v) => v / rn);
    const u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]];
    const rel = [point[0] - c.x, point[1] - c.y, point[2] - c.z];
    const cz = rel[0] * f[0] + rel[1] * f[1] + rel[2] * f[2];
    const cx = rel[0] * r[0] + rel[1] * r[1] + rel[2] * r[2];
    const cy = rel[0] * u[0] + rel[1] * u[1] + rel[2] * u[2];
    return [(cx * plan.camera.focal / (width / height) / cz * 0.5 + 0.5) * width, (0.5 - cy * plan.camera.focal / cz * 0.5) * height];
  };
  const pixelRadiance = (pixels, x, y) => (toRadiance(pixels[(y * width + x) * 4]) + toRadiance(pixels[(y * width + x) * 4 + 1]) + toRadiance(pixels[(y * width + x) * 4 + 2])) / 3;
  const rowRadiance = (pixels, x, rows) => { let sum = 0; for (const y of rows) sum += pixelRadiance(pixels, x, y); return sum / rows.length; };
  const squareCoverage = (square, a, b, inside) => {
    const nx = -(b[1] - a[1]);
    const ny = b[0] - a[0];
    const raw = (p) => (p[0] - a[0]) * nx + (p[1] - a[1]) * ny;
    const sign = raw(inside) >= 0 ? 1 : -1;
    const out = [];
    for (let i = 0; i < square.length; i += 1) {
      const p = square[i];
      const q = square[(i + 1) % square.length];
      const dp = raw(p) * sign;
      const dq = raw(q) * sign;
      if (dp >= 0) out.push(p);
      if ((dp >= 0) !== (dq >= 0)) {
        const k = dp / (dp - dq);
        out.push([p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k]);
      }
    }
    let area = 0;
    for (let i = 0; i < out.length; i += 1) {
      const p = out[i];
      const q = out[(i + 1) % out.length];
      area += p[0] * q[1] - q[0] * p[1];
    }
    return Math.min(1, Math.max(0, Math.abs(area) / 2));
  };
  const edgeError = (pixels, plan, yaw) => {
    const cos = Math.cos(yaw);
    const sin = Math.sin(yaw);
    // the front top edge of the slab, seen from the camera's side
    const edge = (local) => projectExact(plan, [local * cos - 0.1 * sin, 1, 6 - local * sin - 0.1 * cos]);
    const a = edge(-1.5);
    const b = edge(1.5);
    const below = projectExact(plan, [0, 0, 6]);
    const line = (x) => a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]);
    const xs = Math.ceil(Math.min(a[0], b[0]) + 3);
    const xe = Math.floor(Math.max(a[0], b[0]) - 3);
    let absolute = 0;
    let signed = 0;
    const profile = [];
    for (let x = xs; x <= xe; x += 1) {
      const sky = rowRadiance(pixels, x, [Math.round(line(x + 0.5) - 7), Math.round(line(x + 0.5) - 6), Math.round(line(x + 0.5) - 5)]);
      const face = rowRadiance(pixels, x, [Math.round(line(x + 0.5) + 5), Math.round(line(x + 0.5) + 6), Math.round(line(x + 0.5) + 7)]);
      let column = 0;
      for (let y = Math.floor(Math.min(line(x), line(x + 1)) - 1); y <= Math.ceil(Math.max(line(x), line(x + 1)) + 1); y += 1) {
        const expected = squareCoverage([[x, y], [x + 1, y], [x + 1, y + 1], [x, y + 1]], a, b, below);
        const measured = Math.min(1.2, Math.max(-0.2, (sky - pixelRadiance(pixels, x, y)) / (sky - face)));
        absolute += Math.abs(measured - expected);
        column += measured - expected;
      }
      signed += Math.abs(column);
      profile.push(column);
    }
    const columns = xe - xs + 1;
    return { absolute: absolute / columns, signed: signed / columns, columns, from: a, to: b, profile };
  };
  // Depth of field: the same slab face on, its horizontal top edge blurred by
  // a disc of radius aperture * focal / focus * |1 - focus / depth| * height / 2
  // pixels. The variance of the edge's line-spread function is the disc's
  // (R^2 / 4) plus the pixel footprint's (1 / 12), so R follows from it.
  const edgeProfile = (pixels, plan, rows, radius) => {
    const plan2 = plan;
    const edge = projectExact(plan2, [0, 1, 6 - 0.1])[1];
    // well inside the slab's vertical sides (about x 302 to 466)
    const xs = 320;
    const xe = 450;
    const span = Math.ceil(3 * radius + 3);
    const skyRows = [];
    const faceRows = [];
    for (let y = Math.round(edge - span - 10); y < Math.round(edge - span - 4); y += 1) skyRows.push(y);
    for (let y = Math.round(edge + span + 4); y < Math.round(edge + span + 10); y += 1) faceRows.push(y);
    const values = [];
    for (let y = Math.floor(edge - span); y <= Math.ceil(edge + span); y += 1) {
      let sum = 0;
      for (let x = xs; x <= xe; x += 1) {
        const sky = rowRadiance(pixels, x, skyRows);
        const face = rowRadiance(pixels, x, faceRows);
        sum += Math.min(1.2, Math.max(-0.2, (sky - pixelRadiance(pixels, x, y)) / (sky - face)));
      }
      values.push({ y, coverage: sum / (xe - xs + 1) });
    }
    let weight = 0;
    let mean = 0;
    const weights = [];
    for (let i = 0; i < values.length - 1; i += 1) {
      const w = values[i + 1].coverage - values[i].coverage;
      weights.push({ y: values[i].y + 0.5, w });
      weight += w;
      mean += w * (values[i].y + 0.5);
    }
    mean /= Math.max(weight, 1e-9);
    let variance = 0;
    for (const entry of weights) variance += entry.w * (entry.y - mean) ** 2;
    return { edge, variance: variance / Math.max(weight, 1e-9), mean, weight };
  };
  const smooth = (low, high, value) => {
    const t = clamp((value - low) / (high - low), 0, 1);
    return t * t * (3 - 2 * t);
  };
  // the environment BRDF approximation: specular = F0 * first + second
  const envBRDF = (roughness, nDotV) => {
    const along = 1 - roughness;
    const low = 0.0425 - 0.0275 * roughness;
    const a004 = Math.min(along * along, 2 ** (-9.28 * nDotV)) * along + low;
    return [-1.04 * a004 + (1.04 - 0.572 * roughness), 1.04 * a004 + (-0.04 + 0.022 * roughness)];
  };
  // the hemisphere model's radiance towards one direction, for white ambient at intensity 1
  const hemisphereSky = (direction) => {
    const sky = 0.6 + 0.8 * smooth(-0.15, 0.65, direction[1]);
    return 0.32 + (sky - 0.32) * smooth(-0.35, 0.05, direction[1]);
  };
  // A scatter field drawn as a volume. The opacity along the centre ray is
  // measured against a second render over an emissive wall: the volume blends
  // in the linear scene buffer, so radiance = alpha * volume + (1 - alpha) *
  // background once the display bytes are un-tone-mapped, and the wall cancels
  // everything but alpha. The expectation is a reference
  // marcher over the very texture the renderer was handed: same ray, same 48
  // steps, same quantised density, so the oracle pins the lowering, not the
  // field (which the Node tests already pin against closed forms).
  const volumeScene = (engine, withWall, withBox, withField, shading) => {
    engine.reset(83);
    const nozzle = engine.spawn({ shape: "orb", position: [0, 2.2, 0], scale: [0.04, 0.04, 0.04], color: 0xffa040 }).lastSpawned;
    engine.emitter({ target: nozzle, count: 128, speed: 2, spread: 0, tilt: Math.PI, gravity: 0, life: 40, period: 40, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
    // the particles themselves sit on the centre ray: hide the geometry so the
    // oracle sees the volume alone
    engine.opacity(nozzle, 0);
    engine.scatter({ target: nozzle, resolution: 16, iterations: 4, diffusivity: 1, centre: [0, 1.2, 0], halfExtent: [1.5, 1.5, 1.5], extinction: 3, emission: 1, ...(shading ? { anisotropy: shading.anisotropy, lightSteps: shading.lightSteps, normalShading: shading.normalShading, rim: shading.rim } : {}) });
    if (!withField) engine.clearScatter(nozzle);
    if (withWall) {
      const wall = engine.spawn({ shape: "cube", position: [0, 1.2, -2.4], scale: [5, 5, 0.05], color: 0xffffff }).lastSpawned;
      engine.material(wall, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
    }
    if (withBox) engine.spawn({ shape: "cube", position: [0, 1.2, 2.5], scale: [0.6, 0.6, 0.6], color: 0x202020 });
    engine.camera([0, 1.2, 6], [0, 1.2, 0]);
    engine.light(shading ? shading.light : [-3, 6, 4], 0xfff1d6);
    engine.renderAt(20);
    return nozzle;
  };
  // A round blob for the normal terms: every particle stands still at the
  // nozzle, so the splat is one point on the centre of the box — a cell face on
  // all three axes — and the field is the same on every side of it. (The plume
  // above is not: it grows denser towards its nozzle, so a sample on the axis
  // has a normal that tilts off the view.)
  const blobScene = (engine, withField, shading) => {
    engine.reset(84);
    const source = engine.spawn({ shape: "orb", position: [0, 1.2, 0], scale: [0.02, 0.02, 0.02], color: 0xffa040 }).lastSpawned;
    engine.emitter({ target: source, count: 128, speed: 0, spread: 0, tilt: Math.PI, gravity: 0, life: 40, period: 40, seed: 5, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
    engine.opacity(source, 0);
    // an opaque slab on the light's way to the centre of the blob: it stands for
    // any geometry between a field and the key light
    if (shading.caster) {
      engine.spawn({ shape: "cube", position: [1.41, 3.6, 0], scale: [0.2, 0.05, 0.9], color: 0x808080 });
    }
    engine.scatter({ target: source, resolution: 16, iterations: 4, diffusivity: 1, centre: [0, 1.2, 0], halfExtent: [1.5, 1.5, 1.5], extinction: 3, emission: 1, normalShading: shading.normalShading, rim: shading.rim, lightSteps: shading.lightSteps, receiveShadow: shading.receiveShadow });
    if (!withField) engine.clearScatter(source);
    engine.camera([0, 1.2, 6], [0, 1.2, 0]);
    engine.light(shading.light, 0xfff1d6);
    engine.renderAt(20);
    return source;
  };
  // Two round blobs over a diffuse floor, each with the key light's shadow to
  // throw on it. The floor is lit by the key light alone and nothing is spread
  // over the frame after it (bloom lifts a dark spot from the floor around it),
  // so a point of it reads the map of what the fields keep of that light. The
  // holders are hidden: no geometry stands on the light's way, and the field
  // is the caster
  const castSpots = [[-0.8, 1.2, 0], [0.9, 1.2, 0.4]];
  const castScene = (engine, knob, drawn) => {
    engine.reset(112);
    engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [4, 1, 4], color: 0x808080 });
    engine.material(1, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    castSpots.forEach((at, index) => {
      const source = engine.spawn({ shape: "orb", position: at, scale: [0.02, 0.02, 0.02], color: 0xffa040 }).lastSpawned;
      engine.emitter({ target: source, count: 128, speed: 0, spread: 0, tilt: Math.PI, gravity: 0, life: 40, period: 40, seed: 5 + index, floor: -16, trail: 0, burst: 0, stretch: 0, phase: 0 });
      engine.opacityMode(source, "hidden");
      if (drawn.includes(index)) {
        engine.scatter({ target: source, resolution: 16, iterations: 4, diffusivity: 1, centre: at, halfExtent: [1.5, 1.5, 1.5], extinction: 0.6, emission: 1, castShadow: knob });
      }
    });
    engine.camera([0, 2.6, 5.5], [0, 0.5, 0]);
    engine.light([4, 8, 0], 0xfff1d6);
    engine.environment({ exposure: 2, ambientColor: 0xffffff, ambientIntensity: 0, bloomStrength: 0, shadowSoftness: 0, aoStrength: 0, ssrStrength: 0 });
    engine.renderAt(20);
  };
  // A noise cloud eight units deep for the camera to walk into: nothing is
  // clipped at the box's faces, because the march starts at the eye
  const insideScene = (engine, withField) => {
    engine.reset(114);
    engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [10, 1, 10], color: 0x808080 });
    const holder = engine.spawn({ shape: "orb", position: [0, 2, 0], scale: [0.02, 0.02, 0.02], color: 0xffffff }).lastSpawned;
    engine.opacityMode(holder, "hidden");
    if (withField) {
      engine.scatter({ target: holder, source: "noise", octaves: 4, frequency: 0.5, seed: 17, coverage: 0.8, detail: 0.2, warp: 0.15, baseFeather: 0.15, density: 1.0, centre: [0, 2, 0], halfExtent: [4, 1.5, 4], extinction: 1.2, emission: 1, edgeFade: 0.1 });
    }
    engine.light([4, 8, 4], 0xfff1d6);
    engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.6, bloomStrength: 0 });
  };
  const vector = {
    sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
    add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]],
    scale: (a, s) => [a[0] * s, a[1] * s, a[2] * s],
    cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
    norm: (a) => { const length = Math.hypot(...a); return [a[0] / length, a[1] / length, a[2] / length]; },
  };
  const clamp = (value, low, high) => Math.min(Math.max(value, low), high);
  const volumeAlpha = (plan, pixelX, pixelY, frameWidth, frameHeight) => {
    const field = plan.scatters[0];
    const density = plan.frameTextures.find((texture) => texture.key.endsWith("-density"));
    const n = field.resolution;
    const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
    const ndc = [(pixelX + 0.5) / frameWidth * 2 - 1, 1 - (pixelY + 0.5) / frameHeight * 2];
    const forward = vector.norm(vector.sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
    const right = vector.norm(vector.cross(forward, [0, 1, 0]));
    const up = vector.cross(right, forward);
    const focal = plan.camera.focal;
    const direction = vector.norm(vector.add(vector.add(forward, vector.scale(right, ndc[0] * frameWidth / frameHeight / focal)), vector.scale(up, ndc[1] / focal)));
    const corner = [field.centre.x - field.halfExtent.x, field.centre.y - field.halfExtent.y, field.centre.z - field.halfExtent.z];
    const size = [2 * field.halfExtent.x, 2 * field.halfExtent.y, 2 * field.halfExtent.z];
    let entry = -Infinity;
    let exit = Infinity;
    for (let axis = 0; axis < 3; axis += 1) {
      const safe = Math.abs(direction[axis]) < 1e-5 ? (direction[axis] < 0 ? -1e-5 : 1e-5) : direction[axis];
      const near = (corner[axis] - eye[axis]) / safe;
      const far = (corner[axis] + size[axis] - eye[axis]) / safe;
      entry = Math.max(entry, Math.min(near, far));
      exit = Math.min(exit, Math.max(near, far));
    }
    const start = Math.max(entry, 0);
    if (exit <= start) return 0;
    const stepLength = (exit - start) / 48;
    // trilinear with clamp-to-edge; texel centres sit at (i + 0.5) / n
    const sample = (uvw) => {
      const axes = uvw.map((value) => value * n - 0.5);
      const lower = axes.map((value) => clamp(Math.floor(value), 0, n - 1));
      const upper = axes.map((value) => clamp(Math.floor(value) + 1, 0, n - 1));
      const fraction = axes.map((value) => clamp(value - Math.floor(value), 0, 1));
      let sum = 0;
      for (let dz = 0; dz < 2; dz += 1) {
        for (let dy = 0; dy < 2; dy += 1) {
          for (let dx = 0; dx < 2; dx += 1) {
            const weight = (dx ? fraction[0] : 1 - fraction[0]) * (dy ? fraction[1] : 1 - fraction[1]) * (dz ? fraction[2] : 1 - fraction[2]);
            const x = dx ? upper[0] : lower[0];
            const y = dy ? upper[1] : lower[1];
            const z = dz ? upper[2] : lower[2];
            sum += weight * density.pixels[(z * n + y) * n + x] / 255;
          }
        }
      }
      return sum * field.maxDensity;
    };
    let transmit = 1;
    for (let step = 0; step < 48; step += 1) {
      const position = vector.add(eye, vector.scale(direction, start + (step + 0.5) * stepLength));
      const rho = sample([(position[0] - corner[0]) / size[0], (position[1] - corner[1]) / size[1], (position[2] - corner[2]) / size[2]]);
      transmit *= Math.exp(-rho * field.extinction * stepLength);
      if (transmit < 0.01) break;
    }
    return 1 - transmit;
  };
  // The same march, accumulating the colour the volume shader adds along the
  // centre ray: its light is ambient * intensity * 0.6 plus the key light *
  // 0.5, and with anisotropy or lightSteps set the key light is attenuated
  // along its own march through the field (Beer-Lambert) and weighted by the
  // Henyey-Greenstein phase, scaled so isotropic reads 1.
  const volumeRadiance = (plan, pixelX, pixelY, frameWidth, frameHeight, overrides) => {
    const field = plan.scatters[0];
    const density = plan.frameTextures.find((texture) => texture.key.endsWith("-density"));
    const colour = plan.frameTextures.find((texture) => texture.key.endsWith("-colour"));
    const n = field.resolution;
    const normalShading = overrides?.normalShading ?? field.normalShading ?? 0;
    const rim = overrides?.rim ?? field.rim ?? 0;
    const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
    const ndc = [(pixelX + 0.5) / frameWidth * 2 - 1, 1 - (pixelY + 0.5) / frameHeight * 2];
    const forward = vector.norm(vector.sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
    const right = vector.norm(vector.cross(forward, [0, 1, 0]));
    const up = vector.cross(right, forward);
    const focal = plan.camera.focal;
    const direction = vector.norm(vector.add(vector.add(forward, vector.scale(right, ndc[0] * frameWidth / frameHeight / focal)), vector.scale(up, ndc[1] / focal)));
    const corner = [field.centre.x - field.halfExtent.x, field.centre.y - field.halfExtent.y, field.centre.z - field.halfExtent.z];
    const size = [2 * field.halfExtent.x, 2 * field.halfExtent.y, 2 * field.halfExtent.z];
    let entry = -Infinity;
    let exit = Infinity;
    for (let axis = 0; axis < 3; axis += 1) {
      const safe = Math.abs(direction[axis]) < 1e-5 ? (direction[axis] < 0 ? -1e-5 : 1e-5) : direction[axis];
      const near = (corner[axis] - eye[axis]) / safe;
      const far = (corner[axis] + size[axis] - eye[axis]) / safe;
      entry = Math.max(entry, Math.min(near, far));
      exit = Math.min(exit, Math.max(near, far));
    }
    const start = Math.max(entry, 0);
    if (exit <= start) return [0, 0, 0];
    const stepLength = (exit - start) / 48;
    const trilinear = (texture, channels, uvw) => {
      const axes = uvw.map((value) => value * n - 0.5);
      const lower = axes.map((value) => clamp(Math.floor(value), 0, n - 1));
      const upper = axes.map((value) => clamp(Math.floor(value) + 1, 0, n - 1));
      const fraction = axes.map((value) => clamp(value - Math.floor(value), 0, 1));
      const sum = new Array(channels).fill(0);
      for (let dz = 0; dz < 2; dz += 1) {
        for (let dy = 0; dy < 2; dy += 1) {
          for (let dx = 0; dx < 2; dx += 1) {
            const weight = (dx ? fraction[0] : 1 - fraction[0]) * (dy ? fraction[1] : 1 - fraction[1]) * (dz ? fraction[2] : 1 - fraction[2]);
            const x = dx ? upper[0] : lower[0];
            const y = dy ? upper[1] : lower[1];
            const z = dz ? upper[2] : lower[2];
            for (let channel = 0; channel < channels; channel += 1) sum[channel] += weight * texture.pixels[((z * n + y) * n + x) * channels + channel] / 255;
          }
        }
      }
      return sum;
    };
    const lightPosition = [plan.light.position.x, plan.light.position.y, plan.light.position.z];
    // the shaders take both colours to linear with a 2.2 curve; the scene's ambient is white
    const linearHex = (hex) => [16, 8, 0].map((shift) => Math.pow(((hex >> shift) & 255) / 255, 2.2));
    const keyLinear = linearHex(0xfff1d6);
    const ambientTerm = linearHex(Number.parseInt(plan.environment.ambientColor.replace("#", ""), 16)).map((value) => value * plan.environment.ambientIntensity * 0.6);
    const steps = field.lightSteps;
    const g = field.anisotropy;
    // the key light's shadow camera looks from the light towards the origin, so
    // towards the light is along the light's own position; a sample is shadowed
    // when a caster stands on that ray before the light
    const receiveShadow = overrides?.receiveShadow ?? field.receiveShadow ?? 0;
    const caster = overrides?.caster ?? null;
    const towardsLight = vector.norm(lightPosition);
    const shadowed = (point) => {
      let entry = -Infinity;
      let exit = Infinity;
      for (let axis = 0; axis < 3; axis += 1) {
        const safe = Math.abs(towardsLight[axis]) < 1e-9 ? (towardsLight[axis] < 0 ? -1e-9 : 1e-9) : towardsLight[axis];
        const near = (caster.centre[axis] - caster.half[axis] - point[axis]) / safe;
        const far = (caster.centre[axis] + caster.half[axis] - point[axis]) / safe;
        entry = Math.max(entry, Math.min(near, far));
        exit = Math.min(exit, Math.max(near, far));
      }
      return exit > Math.max(entry, 0);
    };
    // the normal terms read the density one cell to each side, as the shaders do
    const cell = size.map((value) => value / n);
    const densityAt = (point) => trilinear(density, 1, [(point[0] - corner[0]) / size[0], (point[1] - corner[1]) / size[1], (point[2] - corner[2]) / size[2]])[0] * field.maxDensity;
    const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let transmit = 1;
    const accumulated = [0, 0, 0];
    for (let step = 0; step < 48; step += 1) {
      const position = vector.add(eye, vector.scale(direction, start + (step + 0.5) * stepLength));
      const uvw = [(position[0] - corner[0]) / size[0], (position[1] - corner[1]) / size[1], (position[2] - corner[2]) / size[2]];
      const rho = densityAt(position);
      if (rho > 0) {
        const alpha = 1 - Math.exp(-rho * field.extinction * stepLength);
        const tint = trilinear(colour, 4, uvw).slice(0, 3);
        let shadow = 1;
        let phase = 1;
        const toLight = vector.sub(lightPosition, position);
        const lightDistance = Math.hypot(...toLight);
        const lightDirection = vector.scale(toLight, 1 / Math.max(lightDistance, 1e-4));
        if (steps > 0 || g > 0) {
          let lightExit = Infinity;
          for (let axis = 0; axis < 3; axis += 1) {
            const safe = Math.abs(lightDirection[axis]) < 1e-5 ? (lightDirection[axis] < 0 ? -1e-5 : 1e-5) : lightDirection[axis];
            lightExit = Math.min(lightExit, Math.max((corner[axis] - position[axis]) / safe, (corner[axis] + size[axis] - position[axis]) / safe));
          }
          const march = Math.min(lightExit, lightDistance);
          const lightStep = march / steps;
          let opticalDepth = 0;
          for (let j = 0; j < steps; j += 1) {
            const point = vector.add(position, vector.scale(lightDirection, (j + 0.5) * lightStep));
            opticalDepth += trilinear(density, 1, [(point[0] - corner[0]) / size[0], (point[1] - corner[1]) / size[1], (point[2] - corner[2]) / size[2]])[0] * field.maxDensity * lightStep;
          }
          shadow = Math.exp(-opticalDepth * field.extinction);
          const cosTheta = dot(direction, lightDirection);
          phase = (1 - g * g) / Math.pow(Math.max(1 + g * g - 2 * g * cosTheta, 1e-4), 1.5);
        }
        let key = 0.5 * shadow * phase;
        if (normalShading > 0 || rim > 0) {
          // the normal stands against the density's gradient; a sample is a
          // surface in the share of its density the gradient takes across one
          // cell, a quarter counting as one
          const gradient = [0, 1, 2].map((axis) => {
            const plus = [...position];
            const minus = [...position];
            plus[axis] += cell[axis];
            minus[axis] -= cell[axis];
            return (densityAt(plus) - densityAt(minus)) * 0.5 / cell[axis];
          });
          const length = Math.hypot(...gradient);
          const surface = clamp(length * Math.min(...cell) * 4 / Math.max(rho, 1e-5), 0, 1);
          const normal = length > 1e-6 ? gradient.map((value) => -value / length) : [0, 0, 0];
          const wrap = clamp((dot(normal, lightDirection) + 0.5) / 1.5, 0, 1);
          const grazing = 1 - Math.abs(dot(normal, direction));
          const facing = Math.max(dot(direction, lightDirection), 0);
          // the normal keeps the light off a sample only where the field between them is opaque: what the march knows, and without it every surface-like sample
          const gate = normalShading * surface * (steps > 0 ? clamp(1 - shadow, 0, 1) : 1);
          key = key * (1 + (wrap - 1) * gate) + 0.5 * rim * surface * grazing * grazing * facing * shadow;
        }
        // the key light's shadow map at the sample: with the knob on, a sample
        // behind the caster keeps its ambient term and loses the key light's share
        if (receiveShadow > 0 && caster && shadowed(position)) key *= 1 - receiveShadow;
        if (overrides?.noKey) key = 0;
        for (let channel = 0; channel < 3; channel += 1) {
          accumulated[channel] += transmit * alpha * tint[channel] * (ambientTerm[channel] + keyLinear[channel] * key) * field.emission * plan.environment.exposure;
        }
        transmit *= 1 - alpha;
        if (transmit < 0.01) break;
      }
    }
    return accumulated;
  };
  const noiseFieldScene = (engine, withWall, withField, offset) => {
    engine.reset(97);
    const holder = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.02, 0.02, 0.02], color: 0xffffff }).lastSpawned;
    engine.opacity(holder, 0);
    if (offset) engine.uvTransform(holder, { scale: [1, 1], offset });
    if (withField) {
      engine.scatter({
        target: holder,
        source: "noise",
        octaves: 4,
        frequency: 0.22,
        seed: 17,
        coverage: 0.8,
        detail: 0.2,
        warp: 0.15,
        baseFeather: 0.15,
        density: 0.45,
        centre: [0, 0, 0],
        halfExtent: [2, 1.5, 2],
        extinction: 1.0,
        emission: 1,
        edgeFade: 0.1,
      });
    }
    if (withWall) {
      const wall = engine.spawn({ shape: "cube", position: [0, -0.3, -3], scale: [6, 6, 0.05], color: 0xffffff }).lastSpawned;
      engine.material(wall, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
    }
    engine.camera([0, -0.3, 5], [0, -0.3, 0]);
    engine.light([-3, 6, 4], 0xfff1d6);
    engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.6 });
    return holder;
  };
  // a shot's centre ray marched with the engine's own density at every step: its alpha, the
  // reference's on the same ray, and the widest gap between the two densities on the same steps
  const engineMarch = (engine, taken) => {
    const { plan, frameWidth, frameHeight } = taken;
    const pixelX = Math.floor(frameWidth / 2);
    const pixelY = Math.floor(frameHeight / 2);
    const reference = fieldAlpha(plan, pixelX, pixelY, frameWidth, frameHeight);
    const planField = plan.scatters[0];
    const worldCentre = engine.sampleScatter(plan.tick)[0].centre;
    const toWorld = (position) => vector.add(position, [worldCentre.x - planField.centre.x, worldCentre.y - planField.centre.y, worldCentre.z - planField.centre.z]);
    const steps = { max: 0, at: 0 };
    const alpha = fieldAlpha.march(
      (position, uvw) => {
        // the edge fade is the shader's and the reference's own factor on the density
        const inner = Math.min(Math.min(uvw[0], 1 - uvw[0]), Math.min(uvw[1], 1 - uvw[1]), Math.min(uvw[2], 1 - uvw[2]));
        const t = planField.edgeFade <= 0.0001 ? 1 : clamp(inner / Math.max(planField.edgeFade, 1e-6), 0, 1);
        const world = toWorld(position);
        return engine.exports.scatter_density(plan.tick, 0, world[0], world[1], world[2]) * (t * t * (3 - 2 * t));
      },
      (step, rho, density) => {
        if (Math.abs(rho - density) > steps.max) {
          steps.max = Math.abs(rho - density);
          steps.at = step;
        }
      },
    );
    return { alpha, reference, steps };
  };
  const fieldAlpha = (plan, pixelX, pixelY, frameWidth, frameHeight) => {
    const field = plan.scatters[0];
    const noise = plan.frameTextures.find((texture) => texture.key === `noise-${field.noiseKey}`);
    const side = noise.width;
    const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
    const ndc = [(pixelX + 0.5) / frameWidth * 2 - 1, 1 - (pixelY + 0.5) / frameHeight * 2];
    const forward = vector.norm(vector.sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
    const right = vector.norm(vector.cross(forward, [0, 1, 0]));
    const up = vector.cross(right, forward);
    const focal = plan.camera.focal;
    const direction = vector.norm(vector.add(vector.add(forward, vector.scale(right, ndc[0] * frameWidth / frameHeight / focal)), vector.scale(up, ndc[1] / focal)));
    const corner = [field.centre.x - field.halfExtent.x, field.centre.y - field.halfExtent.y, field.centre.z - field.halfExtent.z];
    const size = [2 * field.halfExtent.x, 2 * field.halfExtent.y, 2 * field.halfExtent.z];
    let entry = -Infinity;
    let exit = Infinity;
    for (let axis = 0; axis < 3; axis += 1) {
      const safe = Math.abs(direction[axis]) < 1e-5 ? (direction[axis] < 0 ? -1e-5 : 1e-5) : direction[axis];
      const near = (corner[axis] - eye[axis]) / safe;
      const far = (corner[axis] + size[axis] - eye[axis]) / safe;
      entry = Math.max(entry, Math.min(near, far));
      exit = Math.min(exit, Math.max(near, far));
    }
    const start = Math.max(entry, 0);
    if (exit <= start) return 0;
    const stepLength = (exit - start) / 48;
    const wrap = (index) => ((index % side) + side) % side;
    const sampleNoise = (u, v, w) => {
      const coords = [u * side - 0.5, v * side - 0.5, w * side - 0.5];
      const lower = coords.map((value) => Math.floor(value));
      const frac = coords.map((value, axis) => value - lower[axis]);
      const out = [0, 0, 0, 0];
      for (let dz = 0; dz < 2; dz += 1) {
        const iz = wrap(lower[2] + dz);
        const wz = dz ? frac[2] : 1 - frac[2];
        for (let dy = 0; dy < 2; dy += 1) {
          const iy = wrap(lower[1] + dy);
          const wy = dy ? frac[1] : 1 - frac[1];
          for (let dx = 0; dx < 2; dx += 1) {
            const ix = wrap(lower[0] + dx);
            const weight = (dx ? frac[0] : 1 - frac[0]) * wy * wz;
            const base = ((iz * side + iy) * side + ix) * 4;
            for (let c = 0; c < 4; c += 1) out[c] += weight * noise.pixels[base + c] / 255;
          }
        }
      }
      return out;
    };
    const smooth = (edge0, edge1, x) => {
      const t = clamp((x - edge0) / Math.max(edge1 - edge0, 1e-6), 0, 1);
      return t * t * (3 - 2 * t);
    };
    const edgeFactor = (uvw) => {
      if (field.edgeFade <= 0.0001) return 1;
      const m = Math.min(Math.min(uvw[0], 1 - uvw[0]), Math.min(uvw[1], 1 - uvw[1]), Math.min(uvw[2], 1 - uvw[2]));
      return smooth(0, field.edgeFade, m);
    };
    const densityAt = (position, uvw) => {
      let qx = position[0] * field.frequency + field.offset[0];
      let qy = position[1] * field.frequency + field.offset[1];
      let qz = position[2] * field.frequency;
      if (field.warp > 0) {
        const w = sampleNoise(qx * 0.5 + 13.1, qy * 0.5 + 7.7, qz * 0.5 + 3.3);
        const wx = w[2] * 2 - 1;
        const wy = w[3] * 2 - 1;
        qx += wx * field.warp * 1.5;
        qy += wy * field.warp * 1.5;
        qz += (wx + wy) * 0.5 * field.warp * 1.5;
      }
      let sum = 0;
      let weightSum = 0;
      let weight = 1;
      let scale = 1;
      for (let octave = 0; octave < field.octaves; octave += 1) {
        const c = sampleNoise(qx * scale + octave * 0.37, qy * scale + octave * 0.61, qz * scale + octave * 0.23);
        const odd = (octave & 1) === 1;
        const val = (odd ? c[2] : c[0]) * 2 - 1;
        const cell = odd ? c[3] : c[1];
        sum += ((1 - Math.abs(val)) * 0.35 + cell * 0.65) * weight;
        weightSum += weight;
        weight *= 0.5;
        if (odd) scale *= 2;
      }
      const shape = sum / weightSum;
      const h = clamp((position[1] - corner[1]) / size[1], 0, 1);
      const rise = Math.max(0, h - 0.3) * 1.2;
      let d = clamp((shape - (1 - field.coverage) - rise) / 0.2, 0, 1);
      d *= smooth(0.15, 0.15 + field.baseFeather, h);
      if (field.detail > 0) {
        const e = sampleNoise(qx * scale + 5.2, qy * scale + 1.3, qz * scale + 9.7);
        const erosion = (field.octaves & 1) === 1 ? e[3] : e[1];
        d = clamp(d - erosion * field.detail * (0.3 + 0.7 * h), 0, 1);
      }
      return d * field.densityScale * edgeFactor(uvw);
    };
    // the ray marched with a density of one's choosing; `onStep` hears every step with
    // the density read there and the reference's at the same place. fieldAlpha.march is
    // the march of the ray fieldAlpha last read, for a second density on the same steps
    const march = (read, onStep) => {
      let transmit = 1;
      for (let step = 0; step < 48; step += 1) {
        const position = vector.add(eye, vector.scale(direction, start + (step + 0.5) * stepLength));
        const uvw = [(position[0] - corner[0]) / size[0], (position[1] - corner[1]) / size[1], (position[2] - corner[2]) / size[2]];
        const rho = read(position, uvw);
        if (onStep) onStep(step, rho, densityAt(position, uvw));
        transmit *= Math.exp(-rho * field.extinction * stepLength);
        if (transmit < 0.01) break;
      }
      return 1 - transmit;
    };
    fieldAlpha.march = march;
    return march(densityAt, null);
  };
  const fieldRadiance = (plan, pixelX, pixelY, frameWidth, frameHeight) => {
    const field = plan.scatters[0];
    const noise = plan.frameTextures.find((texture) => texture.key === `noise-${field.noiseKey}`);
    const side = noise.width;
    const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
    const ndc = [(pixelX + 0.5) / frameWidth * 2 - 1, 1 - (pixelY + 0.5) / frameHeight * 2];
    const forward = vector.norm(vector.sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
    const right = vector.norm(vector.cross(forward, [0, 1, 0]));
    const up = vector.cross(right, forward);
    const focal = plan.camera.focal;
    const direction = vector.norm(vector.add(vector.add(forward, vector.scale(right, ndc[0] * frameWidth / frameHeight / focal)), vector.scale(up, ndc[1] / focal)));
    const corner = [field.centre.x - field.halfExtent.x, field.centre.y - field.halfExtent.y, field.centre.z - field.halfExtent.z];
    const size = [2 * field.halfExtent.x, 2 * field.halfExtent.y, 2 * field.halfExtent.z];
    let entry = -Infinity;
    let exit = Infinity;
    for (let axis = 0; axis < 3; axis += 1) {
      const safe = Math.abs(direction[axis]) < 1e-5 ? (direction[axis] < 0 ? -1e-5 : 1e-5) : direction[axis];
      const near = (corner[axis] - eye[axis]) / safe;
      const far = (corner[axis] + size[axis] - eye[axis]) / safe;
      entry = Math.max(entry, Math.min(near, far));
      exit = Math.min(exit, Math.max(near, far));
    }
    const start = Math.max(entry, 0);
    if (exit <= start) return [0, 0, 0];
    const stepLength = (exit - start) / 48;
    const wrap = (index) => ((index % side) + side) % side;
    const sampleNoise = (u, v, w) => {
      const coords = [u * side - 0.5, v * side - 0.5, w * side - 0.5];
      const lower = coords.map((value) => Math.floor(value));
      const frac = coords.map((value, axis) => value - lower[axis]);
      const out = [0, 0, 0, 0];
      for (let dz = 0; dz < 2; dz += 1) {
        const iz = wrap(lower[2] + dz);
        const wz = dz ? frac[2] : 1 - frac[2];
        for (let dy = 0; dy < 2; dy += 1) {
          const iy = wrap(lower[1] + dy);
          const wy = dy ? frac[1] : 1 - frac[1];
          for (let dx = 0; dx < 2; dx += 1) {
            const ix = wrap(lower[0] + dx);
            const weight = (dx ? frac[0] : 1 - frac[0]) * wy * wz;
            const base = ((iz * side + iy) * side + ix) * 4;
            for (let c = 0; c < 4; c += 1) out[c] += weight * noise.pixels[base + c] / 255;
          }
        }
      }
      return out;
    };
    const smooth = (edge0, edge1, x) => {
      const t = clamp((x - edge0) / Math.max(edge1 - edge0, 1e-6), 0, 1);
      return t * t * (3 - 2 * t);
    };
    const edgeFactor = (uvw) => {
      if (field.edgeFade <= 0.0001) return 1;
      const m = Math.min(Math.min(uvw[0], 1 - uvw[0]), Math.min(uvw[1], 1 - uvw[1]), Math.min(uvw[2], 1 - uvw[2]));
      return smooth(0, field.edgeFade, m);
    };
    const densityAt = (position, uvw, lightPass) => {
      let qx = position[0] * field.frequency + field.offset[0];
      let qy = position[1] * field.frequency + field.offset[1];
      let qz = position[2] * field.frequency;
      if (field.warp > 0) {
        const w = sampleNoise(qx * 0.5 + 13.1, qy * 0.5 + 7.7, qz * 0.5 + 3.3);
        const wx = w[2] * 2 - 1;
        const wy = w[3] * 2 - 1;
        qx += wx * field.warp * 1.5;
        qy += wy * field.warp * 1.5;
        qz += (wx + wy) * 0.5 * field.warp * 1.5;
      }
      const octs = lightPass ? Math.min(field.octaves, 2) : field.octaves;
      let sum = 0;
      let weightSum = 0;
      let weight = 1;
      let scale = 1;
      for (let octave = 0; octave < octs; octave += 1) {
        const c = sampleNoise(qx * scale + octave * 0.37, qy * scale + octave * 0.61, qz * scale + octave * 0.23);
        const odd = (octave & 1) === 1;
        const val = (odd ? c[2] : c[0]) * 2 - 1;
        const cell = odd ? c[3] : c[1];
        sum += ((1 - Math.abs(val)) * 0.35 + cell * 0.65) * weight;
        weightSum += weight;
        weight *= 0.5;
        if (odd) scale *= 2;
      }
      const shape = sum / weightSum;
      const h = clamp((position[1] - corner[1]) / size[1], 0, 1);
      const rise = Math.max(0, h - 0.3) * 1.2;
      let d = clamp((shape - (1 - field.coverage) - rise) / 0.2, 0, 1);
      d *= smooth(0.15, 0.15 + field.baseFeather, h);
      if (field.detail > 0 && !lightPass) {
        const e = sampleNoise(qx * scale + 5.2, qy * scale + 1.3, qz * scale + 9.7);
        const erosion = (field.octaves & 1) === 1 ? e[3] : e[1];
        d = clamp(d - erosion * field.detail * (0.3 + 0.7 * h), 0, 1);
      }
      return d * field.densityScale * edgeFactor(uvw);
    };
    const linearHex = (hexStr) => {
      const hex = Number.parseInt(hexStr.replace("#", ""), 16);
      return [16, 8, 0].map((shift) => Math.pow(((hex >> shift) & 255) / 255, 2.2));
    };
    const colour = linearHex(field.color);
    const keyLinear = linearHex(plan.light.color);
    const ambientBase = linearHex(plan.environment.ambientColor).map((value) => value * plan.environment.ambientIntensity * 0.6);
    const lightPosition = [plan.light.position.x, plan.light.position.y, plan.light.position.z];
    const steps = field.lightSteps;
    const g = field.anisotropy;
    const octaves = Math.max(field.scatterOctaves ?? 1, 1);
    const powder = field.powder ?? 0;
    const ambientGrad = field.ambientGradient ?? 0;
    const normalShading = field.normalShading ?? 0;
    const rim = field.rim ?? 0;
    const cell = size.map((value) => value / field.resolution);
    const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let transmit = 1;
    const accumulated = [0, 0, 0];
    for (let step = 0; step < 48; step += 1) {
      const t = start + (step + 0.5) * stepLength;
      const position = vector.add(eye, vector.scale(direction, t));
      const uvw = [(position[0] - corner[0]) / size[0], (position[1] - corner[1]) / size[1], (position[2] - corner[2]) / size[2]];
      const rho = densityAt(position, uvw, false);
      if (rho > 0) {
        const alpha = 1 - Math.exp(-rho * field.extinction * stepLength);
        const ambFactor = ambientGrad > 0.0001 ? 1 + (0.45 + 0.55 * clamp(uvw[1], 0, 1) - 1) * ambientGrad : 1;
        const toLight = vector.sub(lightPosition, position);
        const lightDistance = Math.hypot(...toLight);
        const lightDirection = vector.scale(toLight, 1 / Math.max(lightDistance, 1e-4));
        let opticalDepth = 0;
        if (steps > 0) {
          let lightExit = Infinity;
          for (let axis = 0; axis < 3; axis += 1) {
            const safe = Math.abs(lightDirection[axis]) < 1e-5 ? (lightDirection[axis] < 0 ? -1e-5 : 1e-5) : lightDirection[axis];
            lightExit = Math.min(lightExit, Math.max((corner[axis] - position[axis]) / safe, (corner[axis] + size[axis] - position[axis]) / safe));
          }
          const march = Math.min(lightExit, lightDistance);
          const lightStep = march / steps;
          for (let j = 0; j < steps; j += 1) {
            const point = vector.add(position, vector.scale(lightDirection, (j + 0.5) * lightStep));
            opticalDepth += densityAt(point, [(point[0] - corner[0]) / size[0], (point[1] - corner[1]) / size[1], (point[2] - corner[2]) / size[2]], true) * lightStep;
          }
        }
        const cosTheta = direction[0] * lightDirection[0] + direction[1] * lightDirection[1] + direction[2] * lightDirection[2];
        let scatter = 0;
        let energy = 1;
        let atten = 1;
        let gOct = g;
        for (let o = 0; o < octaves; o += 1) {
          const shadowO = Math.exp(-opticalDepth * field.extinction * atten);
          const phaseO = (1 - gOct * gOct) / Math.pow(Math.max(1 + gOct * gOct - 2 * gOct * cosTheta, 1e-4), 1.5);
          scatter += energy * shadowO * phaseO;
          energy *= 0.6;
          atten *= 0.6;
          gOct *= g;
        }
        if (powder > 0.0001) {
          scatter *= 1 - powder * (1 - Math.exp(-2 * rho * field.extinction)) * (1 - Math.max(cosTheta, 0));
        }
        let key = 0.5 * scatter;
        if (normalShading > 0 || rim > 0) {
          // as in the shaders: the density of a noise field is a function, so
          // the gradient is three forward differences from the sample
          const gradient = [0, 1, 2].map((axis) => {
            const plus = [...position];
            plus[axis] += cell[axis];
            return (densityAt(plus, [(plus[0] - corner[0]) / size[0], (plus[1] - corner[1]) / size[1], (plus[2] - corner[2]) / size[2]], false) - rho) / cell[axis];
          });
          const length = Math.hypot(...gradient);
          const surface = clamp(length * Math.min(...cell) * 4 / Math.max(rho, 1e-5), 0, 1);
          const normal = length > 1e-6 ? gradient.map((value) => -value / length) : [0, 0, 0];
          const wrap = clamp((dot(normal, lightDirection) + 0.5) / 1.5, 0, 1);
          const grazing = 1 - Math.abs(dot(normal, direction));
          const facing = Math.max(dot(direction, lightDirection), 0);
          const gate = normalShading * surface * (steps > 0 ? clamp(1 - Math.exp(-opticalDepth * field.extinction), 0, 1) : 1);
          key = key * (1 + (wrap - 1) * gate) + 0.5 * rim * surface * grazing * grazing * facing * Math.exp(-opticalDepth * field.extinction);
        }
        for (let channel = 0; channel < 3; channel += 1) {
          const sampleLight = ambientBase[channel] * ambFactor + keyLinear[channel] * key;
          accumulated[channel] += transmit * alpha * colour[channel] * sampleLight * field.emission * plan.environment.exposure;
        }
        transmit *= 1 - alpha;
        if (transmit < 0.01) break;
      }
    }
    return accumulated;
  };
  const backends = [["webgl2", glEngine], ["webgpu", gpuEngine]];
  const results = {};
  for (const [backend, engine] of backends) {
    const near = [];
    const far = [];
    const tilted = [];
    const nearSphere = [];
    const farSphere = [];
    const shadows = {};
    const lamp = {};
    for (const [label, build] of [["far", () => planeScene(engine, 16, 0)], ["near", () => planeScene(engine, 8, 0)], ["tilted", () => planeScene(engine, 8, Math.PI / 3)], ["sphereNear", () => sphereScene(engine, 6)], ["sphereFar", () => sphereScene(engine, 12)]]) {
      build();
      const pixels = await capture(engine, backend);
      if (label === "far") far.push(centreRadiance(pixels));
      else if (label === "near") near.push(centreRadiance(pixels));
      else if (label === "tilted") tilted.push(centreRadiance(pixels));
      else if (label === "sphereNear") nearSphere.push(sphereWidth(pixels));
      else farSphere.push(sphereWidth(pixels));
    }
    for (const [label, height, keyColor, exposure] of [["near", 3, 0x000000, 1], ["far", 4, 0x000000, 1], ["both", 3, 0xffffff, 0.25]]) {
      lampScene(engine, height, keyColor, exposure);
      lamp[label] = centreRadiance(await capture(engine, backend));
    }
    // the analytic reading against the frame: under the key light alone, under the
    // hemisphere alone, by a lamp, under a slab's shadow, and in a metal with a coat. The
    // expected value is read the way the pixel is: each lane through the tone curve, then
    // the mean undone, so a coloured surface compares with its own
    const analytic = {};
    for (const [label, color, material, key, ambient, exposure, light, slab, lampHeight] of [
      ["key", 0x808080, [0, 1, 0], 0xffffff, 0, 0.7, [0, 0, 8], null, 0],
      ["ambient", 0xffffff, [0, 1, 0], 0x000000, 2, 1.2, [0, 0, 8], null, 0],
      ["lamp", 0x808080, [0, 1, 0], 0x000000, 0, 1.25, [0, 0, 8], null, 3],
      ["shadow", 0x808080, [0, 1, 0], 0xffffff, 0.2, 2.3, [6, 0, 6], [3, 0, 3], 0],
      ["coat", 0xc08040, [0.8, 0.7, 0.5], 0xffffff, 0.3, 0.25, [1, 0, 8], null, 0],
    ]) {
      const target = analyticPlane(engine, color, material, key, ambient, exposure, light, slab, lampHeight);
      const reading = analyticReading(engine, target);
      const expected = reading.lanes.reduce((sum, lane) => sum + aces(lane) / 3, 0);
      analytic[label] = { measured: centreRadiance(await capture(engine, backend)), expected: unaces(expected), lanes: reading.lanes, code: reading.code, findings: reading.findings };
    }
    const corner = {};
    for (const [label, strength, light, ambient] of [["lit", 0, 0xfff1d6, 0], ["litAo", 1, 0xfff1d6, 0], ["shade", 0, 0x000000, 1], ["shadeAo", 1, 0x000000, 1]]) {
      cornerScene(engine, strength, light, ambient);
      const shot = await capture(engine, backend, `corner-${label}`);
      const plan = engine.renderPlan();
      corner[label] = { at: patchRadiance(shot, project(plan, cornerPoint)), open: patchRadiance(shot, project(plan, cornerOpen)) };
    }
    const anisotropy = {};
    for (const level of [1, 16]) {
      (backend === "webgl2" ? glRenderer : gpu).setQuality({ anisotropy: level });
      grazingScene(engine, level);
      const shot = await capture(engine, backend);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const rows = (from, to) => { const list = []; for (let y = Math.round(from * height); y < Math.round(to * height); y += 1) list.push(y); return list; };
      // the floor's far edge (z = -6 from a camera 0.9 up at z = 5.5) sits at about 0.43 of the height
      anisotropy[level] = { far: bandSharpness(shot, rows(0.445, 0.49), frameWidth), near: bandSharpness(shot, rows(0.75, 0.9), frameWidth) };
      anisotropy.maximum = (backend === "webgl2" ? glRenderer : gpu).features.anisotropy;
    }
    (backend === "webgl2" ? glRenderer : gpu).setQuality({ anisotropy: 1 });
    const normalFrame = {};
    for (const [label, slope] of [["flat", [0, 0]], ["up", [-0.5, 0]], ["um", [0.5, 0]], ["vp", [0, -0.5]], ["vm", [0, 0.5]]]) {
      const decoded = normalFrameScene(engine, slope);
      normalFrame[label] = { radiance: centreRadiance(await capture(engine, backend)), cosine: cosine(decoded) };
    }
    const gloss = {};
    for (const level of [0, 0.5, 1]) {
      glossScene(engine, level);
      gloss[level] = centreRadiance(await capture(engine, backend));
    }
    // Each pair is read under one light: the peak of the smoother plane over the peak of
    // the rougher one has to be (r / r')^4. The light is dimmed from pair to pair so that
    // every peak stays between a sixth and a third of the tone curve's range.
    // Since 2026-12-14 the highlight's share of the light is bounded (`boundedHighlight`, both
    // shaders) by what a roughness of a quarter gives at grazing incidence, 104 times the
    // light's radiance: a smoother surface keeps its lobe only up to that. The share is the
    // distribution times a quarter at normal incidence, so the peak of the plane there is the
    // lesser of 1 / (pi r^4) and 416.
    const peakOf = (roughness) => Math.min(1 / (Math.PI * roughness ** 4), 416);
    const highlightPair = async (level, from, to) => {
      highlightScene(engine, from, level);
      const rougher = peakRadiance(await capture(engine, backend));
      highlightScene(engine, to, level);
      const smoother = peakRadiance(await capture(engine, backend));
      return { level, from, to, rougher, smoother, ratio: smoother / Math.max(rougher, 1e-9), expected: peakOf(to) / peakOf(from) };
    };
    const ggxHighlight = [
      await highlightPair(16, 0.4, 0.3),
      await highlightPair(8, 0.3, 0.2),
      await highlightPair(4, 0.2, 0.15),
      await highlightPair(3, 0.15, 0.12),
      // the bound itself: a quarter against a near-mirror
      await highlightPair(3, 0.25, 0.12),
    ];
    // a white light on a mirror: the radiance would run past what a half-float target holds,
    // so the shader clamps it and the peak has to come out white, not undefined
    highlightScene(engine, 0.05, 255);
    const mirrorPeak = peakRadiance(await capture(engine, backend));
    const card = {};
    for (const [label, mode, opacity] of [["bare", null, 0], ["below", "cutout", 0.4], ["above", "cutout", 0.6], ["blended", "auto", 0.4]]) {
      cardScene(engine, mode, opacity);
      card[label] = centreRadiance(await capture(engine, backend));
    }
    const lampShadow = {};
    for (const [label, lampShadows, withLamp] of [["off", 0, true], ["on", 1, true], ["none", 1, false]]) {
      lampCardScene(engine, lampShadows, withLamp);
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      lampShadow[label] = { centre: centreRadiance(shot), side: patchRadiance(shot, project(plan, lampCard)), passes: runtime.build_render_graph(plan).passes.map((entry) => entry.name).join("+"), shadowLights: backend === "webgl2" ? glRenderer.features.shadowLights : gpu.features.shadowLights };
    }
    const ambient = {};
    for (const [label, model, eye] of [["skyLevel", "sky", [0, 0, 4]], ["skyAbove", "sky", [0, 3, 4]], ["hemiLevel", "hemisphere", [0, 0, 4]], ["hemiAbove", "hemisphere", [0, 3, 4]]]) {
      ambientWall(engine, model, eye);
      ambient[label] = centreRadiance(await capture(engine, backend));
    }
    ambientBlock(engine);
    const blockShot = await capture(engine, backend);
    const blockPlan = engine.renderPlan();
    const blockTop = patchRadiance(blockShot, project(blockPlan, [0.2, 1, 0.2]));
    const blockSideX = patchRadiance(blockShot, project(blockPlan, [1, 0.2, 0.2]));
    const blockSideZ = patchRadiance(blockShot, project(blockPlan, [0.2, 0.2, 1]));
    mirrorScene(engine, 0);
    const mirrorOff = await capture(engine, backend);
    mirrorScene(engine, 1);
    const mirrorOn = await capture(engine, backend, "mirror-on");
    const mirrorPlan = engine.renderPlan();
    const atMirror = project(mirrorPlan, mirrorPoint);
    const atControl = project(mirrorPlan, controlPoint);
    const atOrb = project(mirrorPlan, [0, 1, 0]);
    const floor = patchMean(mirrorOff, atMirror);
    const orb = patchMean(mirrorOff, atOrb);
    const specularShare = (point) => {
      const view = [mirrorCamera[0] - point[0], mirrorCamera[1] - point[1], mirrorCamera[2] - point[2]];
      const nDotV = view[1] / Math.hypot(...view);
      const env = envBRDF(0.05, nDotV);
      return clamp(0.04 * env[0] + env[1], 0, 1);
    };
    // the scene buffer is linear: an emitter is reflected with its radiance, which is recovered from the colour it shows only while that colour does not clip (hence the low emissive)
    const expected = orb.map((value) => toTonedBytes(toRadiance(value) * specularShare(mirrorPoint)));
    const atAlpha = project(mirrorPlan, alphaPoint);
    const floorAlpha = patchMean(mirrorOff, atAlpha);
    const alpha = patchMean(mirrorOff, project(mirrorPlan, alphaOrb));
    const expectedAlpha = alpha.map((value) => toTonedBytes(toRadiance(value) * specularShare(alphaPoint)));
    const mirror = {
      reflection: { measured: distance(patchMean(mirrorOn, atMirror), floor), expected: distance(expected, floor), nearPx: atMirror.join(","), farPx: atControl.join(",") },
      reflectionAlpha: { measured: distance(patchMean(mirrorOn, atAlpha), floorAlpha), expected: distance(expectedAlpha, floorAlpha) },
      mirrorControl: { measured: distance(patchMean(mirrorOn, atControl), patchMean(mirrorOff, atControl)), limit: 0.25 * distance(patchMean(mirrorOn, atMirror), floor) },
      mirrorDebug: { floor, orb, on: patchMean(mirrorOn, atMirror), share: specularShare(mirrorPoint), floorAlpha, alpha, onAlpha: patchMean(mirrorOn, atAlpha), shareAlpha: specularShare(alphaPoint), hdr: backend === "webgl2" ? glRenderer.features.hdrScene : gpu.features.hdrScene },
    };
    // Sharpness against roughness: the same mirror with the floor's roughness
    // raised. The reflection is a cone of GGX width averaged over its hits, so
    // the share of the orb's radiance that reaches past the edge of its image
    // grows with roughness. The ratio is taken within one frame, so the
    // coverage fading with roughness cancels.
    const blur = [];
    for (const roughness of [0.05, 0.2, 0.35, 0.5]) {
      mirrorScene(engine, 1, roughness);
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      const centre = patchRadiance(shot, project(plan, mirrorPoint));
      const beyond = patchRadiance(shot, project(plan, [0.32, 0, mirrorPoint[2]]));
      blur.push({ roughness, centre, beyond, leak: centre > 0.002 ? beyond / centre : 1 });
    }
    // A lit glossy floor reflecting a dark wall: the trace replaces the
    // specular share of the environment light and nothing else, so the floor
    // point loses (analytic sky - wall) * fenv. Its own radiance is read with
    // the reflection off and the wall's at the very point the mirror ray lands
    // on, both from the frames themselves; a blend of the whole surface would
    // move the point by a different amount.
    darkScene(engine, 0);
    const darkOff = await capture(engine, backend);
    darkScene(engine, 1);
    const darkOn = await capture(engine, backend);
    const darkPlan = engine.renderPlan();
    const atDark = project(darkPlan, darkPoint);
    const floorOff = patchMean(darkOff, atDark);
    const floorOn = patchMean(darkOn, atDark);
    const wall = patchRadiance(darkOn, project(darkPlan, darkWall));
    const view = vector.norm(vector.sub(darkCamera, darkPoint));
    const mirrored = [view[0], view[1], -view[2]];
    const env = envBRDF(0.05, view[1]);
    const fenv = clamp(0.04 * env[0] + env[1], 0, 1);
    const expectedDark = floorOff.map((value) => toTonedBytes(toRadiance(value) + (wall - hemisphereSky(mirrored)) * fenv));
    mirror.ssrBlur = { leaks: blur.map((entry) => entry.leak), margin: blur[blur.length - 1].leak - blur[0].leak, raw: blur };
    mirror.ssrSpecular = { measured: distance(floorOn, floorOff), expected: distance(expectedDark, floorOff), raw: { floorOff, floorOn, wall, sky: hemisphereSky(mirrored), fenv } };
    // The same floor and wall at half the exposure. The scene buffer carries the
    // exposure and so must the analytic sky the replacement subtracts: the floor
    // point loses (analytic sky * exposure - wall) * fenv, and the wall is read at
    // that exposure. Before the fix the sky came out unscaled and the point lost
    // twice as much as it should.
    darkScene(engine, 0, 0.5);
    const dimOff = await capture(engine, backend);
    darkScene(engine, 1, 0.5);
    const dimOn = await capture(engine, backend);
    const dimPlan = engine.renderPlan();
    const atDim = project(dimPlan, darkPoint);
    const floorDimOff = patchMean(dimOff, atDim);
    const wallDim = patchRadiance(dimOn, project(dimPlan, darkWall));
    const expectedDim = floorDimOff.map((value) => toTonedBytes(toRadiance(value) + (wallDim - 0.5 * hemisphereSky(mirrored)) * fenv));
    mirror.ssrExposure = { measured: distance(patchMean(dimOn, atDim), floorDimOff), expected: distance(expectedDim, floorDimOff), raw: { floorDimOff, floorDimOn: patchMean(dimOn, atDim), wallDim, sky: hemisphereSky(mirrored), fenv } };
    // The sheet: its reflection reaches the frame through its own opacity, and
    // the hit it reads from the scene already carries the exposure. Before the
    // fix the hit was scaled by the exposure a second time inside the main shader.
    sheetScene(engine, 0);
    const sheetOff = await capture(engine, backend);
    sheetScene(engine, 1);
    const sheetOn = await capture(engine, backend);
    const sheetPlan = engine.renderPlan();
    const atSheet = project(sheetPlan, mirrorPoint);
    const floorSheet = patchMean(sheetOff, atSheet);
    const orbSheet = patchMean(sheetOff, project(sheetPlan, [0, 1, 0]));
    const share = specularShare(mirrorPoint);
    const expectedSheet = floorSheet.map((value, channel) => toTonedBytes(toRadiance(value) + 0.5 * toRadiance(orbSheet[channel]) * share));
    mirror.ssrExposureBlend = { measured: distance(patchMean(sheetOn, atSheet), floorSheet), expected: distance(expectedSheet, floorSheet), raw: { floorSheet, floorOn: patchMean(sheetOn, atSheet), orbSheet, share } };
    // A floor that shows the scene behind it reflects through the buffer as well,
    // in proportion to the share of its own shading it keeps: with transmission
    // 0.5, no sky and no foam that share is 1 - 0.5 * 0.85.
    mirrorScene(engine, 0, 0.05, { transmission: 0.5 });
    const throughOff = await capture(engine, backend);
    mirrorScene(engine, 1, 0.05, { transmission: 0.5 });
    const throughOn = await capture(engine, backend);
    const throughPlan = engine.renderPlan();
    const atThrough = project(throughPlan, mirrorPoint);
    const floorThrough = patchMean(throughOff, atThrough);
    const orbThrough = patchMean(throughOff, project(throughPlan, [0, 1, 0]));
    const kept = 1 - 0.5 * 0.85;
    const expectedThrough = floorThrough.map((value, channel) => toTonedBytes(toRadiance(value) + kept * toRadiance(orbThrough[channel]) * specularShare(mirrorPoint)));
    mirror.reflectionThrough = { measured: distance(patchMean(throughOn, atThrough), floorThrough), expected: distance(expectedThrough, floorThrough), raw: { floorThrough, floorOn: patchMean(throughOn, atThrough), orbThrough, kept } };
    for (const [softness, prefix] of [[1, "soft"], [0, "hard"]]) {
      for (const [name, height, halfWidth] of [["Near", 1, 2], ["Far", 1.6, 2]]) {
        shadows[prefix + name] = await penumbraWidth(engine, backend, height, halfWidth, softness, config.trace && prefix === "soft");
      }
    }
    const grazing = {};
    for (const [softness, bare, prefix] of [[0, true, "bare"], [0.5, false, "soft"], [0, false, "hard"]]) {
      lowSunScene(engine, softness, bare);
      const frame = await capture(engine, backend);
      const plan = engine.renderPlan();
      const line = [];
      const beside = [];
      for (let z = 0.5; z <= 7.5; z += 0.5) {
        line.push(patchRadiance(frame, project(plan, [0, 0, z])));
        for (const x of [-0.9, 0.9]) beside.push(patchRadiance(frame, project(plan, [x, 0, z])));
      }
      grazing[prefix] = { line, beside };
    }
    const grazingQuotients = (prefix, key) => grazing[prefix][key].map((value, index) => value / grazing.bare[key][index]);
    const grazingLine = { soft: grazingQuotients("soft", "line"), hard: grazingQuotients("hard", "line") };
    const grazingBeside = { soft: grazingQuotients("soft", "beside"), hard: grazingQuotients("hard", "beside") };
    const grazingShadow = {
      kept: grazingLine.soft.filter((value) => value < 0.6).length / Math.max(grazingLine.hard.filter((value) => value < 0.6).length, 1),
      hardDark: grazingLine.hard.filter((value) => value < 0.6).length,
      softDark: grazingLine.soft.filter((value) => value < 0.6).length,
      nearDark: grazingLine.soft.slice(0, 6).filter((value) => value < 0.6).length,
      softLeak: grazingBeside.soft.filter((value) => value < 0.9).length,
      hardLeak: grazingBeside.hard.filter((value) => value < 0.9).length,
      raw: { line: { soft: grazingLine.soft.map((value) => +value.toFixed(2)), hard: grazingLine.hard.map((value) => +value.toFixed(2)) }, beside: { soft: grazingBeside.soft.map((value) => +value.toFixed(2)), hard: grazingBeside.hard.map((value) => +value.toFixed(2)) } },
    };
    const centrePixel = (pixels, frameWidth, frameHeight) => Array.from(pixels.subarray(Math.floor(frameHeight / 2) * frameWidth * 4 + Math.floor(frameWidth / 2) * 4, Math.floor(frameHeight / 2) * frameWidth * 4 + Math.floor(frameWidth / 2) * 4 + 3));
    const volumeShot = async (withWall, withBox, withField, shading) => {
      volumeScene(engine, withWall, withBox, withField, shading);
      const currentPlan = engine.renderPlan();
      const shot = await capture(engine, backend, `volume-${withWall ? "wall" : "dark"}-${withField ? "field" : "bare"}`);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      return { plan: currentPlan, centre: centrePixel(shot, frameWidth, frameHeight), shot, frameWidth, frameHeight };
    };
    const volumeDark = await volumeShot(false, false, true);
    const volumeWall = await volumeShot(true, false, true);
    const bareDark = await volumeShot(false, false, false);
    const bareWall = await volumeShot(true, false, false);
    let alphaSum = 0;
    let alphaCount = 0;
    for (let channel = 0; channel < 3; channel += 1) {
      const wall = toRadiance(bareWall.centre[channel]);
      const dark = toRadiance(bareDark.centre[channel]);
      if (wall - dark > 0.05) {
        alphaSum += 1 - (toRadiance(volumeWall.centre[channel]) - toRadiance(volumeDark.centre[channel])) / (wall - dark);
        alphaCount += 1;
      }
    }
    const volumeBox = await volumeShot(false, true, true);
    const bareBox = await volumeShot(false, true, false);
    // A field that carries a share of itself from one tick to the next is state
    // time: the plan of a tick holds the field the simulation stepped to, and a
    // renderer has to draw that one, not the texture it was handed the tick
    // before. The scene is a burst whose particles are all gone by tick 22: on
    // the closed form the field is empty from then, and carrying 0.75 of itself
    // a tick holds 0.75 of the tick before, run through its two isotropic steps
    // (which keep the mass), so the mass the plan carries falls by exactly the
    // share each tick. Ticks 22 to 25 are drawn in a row on the backend's
    // renderer without the wall, then in a row over it (which seeks back
    // first), and each tick's opacity along the centre ray is read against the
    // reference marcher over the texture that tick's plan carried. The field is
    // diffused because a splat with no operator steps is spiky at the texel
    // scale, where the marcher and a multisampled pixel part ways (a tenth).
    //   carryDecay: the first tick's opacity at least 0.2, every tick within a
    //   tenth of its marcher, and the plan's mass within 1% of the share^k.
    const carryDecay = {};
    {
      const keep = 0.75;
      const ticks = [22, 23, 24, 25];
      const carryScene = (withField, withWall) => {
        engine.reset(87);
        const nozzle = engine.spawn({ shape: "orb", position: [0, 1.2, 0], scale: [0.04, 0.04, 0.04], color: 0xffa040 }).lastSpawned;
        engine.emitter({ target: nozzle, count: 128, speed: 1, spread: 1, tilt: 0, gravity: 0, life: 20, period: 600, seed: 5, floor: -16, trail: 0, burst: 1, stretch: 0, phase: 0 });
        // the particles themselves sit on the centre ray: hide the geometry so
        // the oracle sees the volume alone
        engine.opacity(nozzle, 0);
        if (withField) {
          engine.scatter({ target: nozzle, resolution: 16, iterations: 2, diffusivity: 0.5, carry: keep, centre: [0, 1.2, 0], halfExtent: [1.5, 1.5, 1.5], extinction: 8, emission: 1 });
        }
        if (withWall) {
          // a wall that reads in the middle of the tone curve: up in the shoulder
          // a level of display is a few percent of radiance, too coarse to read
          const wall = engine.spawn({ shape: "cube", position: [0, 1.2, -2.4], scale: [5, 5, 0.05], color: 0x404040 }).lastSpawned;
          engine.material(wall, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
        }
        engine.camera([0, 1.2, 6], [0, 1.2, 0]);
        engine.light([-3, 6, 4], 0xfff1d6);
      };
      const carryShot = async (label) => {
        const currentPlan = engine.renderPlan();
        const frame = await capture(engine, backend, label);
        const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
        const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
        return { plan: currentPlan, centre: centrePixel(frame, frameWidth, frameHeight), frameWidth, frameHeight };
      };
      const rows = {};
      for (const [name, withWall] of [["dark", false], ["wall", true]]) {
        carryScene(true, withWall);
        rows[name] = [];
        for (const tick of ticks) {
          // one call's budget affords 36 ticks of this field, so 25 fit without warming
          engine.renderAt(tick);
          rows[name].push(await carryShot(`carry-${name}-${tick}`));
        }
      }
      carryScene(false, false);
      const bareDark = await carryShot("carry-bare-dark");
      carryScene(false, true);
      const bareWall = await carryShot("carry-bare-wall");
      const opacityAt = (index) => {
        let sum = 0;
        let count = 0;
        for (let channel = 0; channel < 3; channel += 1) {
          const base = toRadiance(bareWall.centre[channel]) - toRadiance(bareDark.centre[channel]);
          if (base > 0.05) {
            sum += 1 - (toRadiance(rows.wall[index].centre[channel]) - toRadiance(rows.dark[index].centre[channel])) / base;
            count += 1;
          }
        }
        return sum / Math.max(count, 1);
      };
      carryDecay[backend] = ticks.map((tick, index) => {
        const shot = rows.dark[index];
        const field = shot.plan.scatters[0];
        const texture = shot.plan.frameTextures.find((entry) => entry.key.endsWith("-density"));
        let sum = 0;
        for (const value of texture.pixels) sum += value;
        return {
          tick,
          measured: opacityAt(index),
          reference: volumeAlpha(shot.plan, Math.floor(shot.frameWidth / 2), Math.floor(shot.frameHeight / 2), shot.frameWidth, shot.frameHeight),
          // what the renderer was handed: the density texture's sum times the peak it is normalised by
          mass: (sum / 255) * field.maxDensity,
          peak: field.maxDensity,
          timeMode: shot.plan.timeMode,
        };
      });
    }
    // Volume shading. The volume's own radiance at the centre pixel is what the
    // dark render holds over the bare dark render: V = dark - (1 - alpha) * bare.
    const volumeLight = async (shading) => {
      const lit = await volumeShot(false, false, true, shading);
      const bare = await volumeShot(false, false, false, shading);
      const cx = Math.floor(lit.frameWidth / 2);
      const cy = Math.floor(lit.frameHeight / 2);
      const alpha = volumeAlpha(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const measured = [0, 1, 2].map((channel) => toRadiance(lit.centre[channel]) - (1 - alpha) * toRadiance(bare.centre[channel]));
      const expected = volumeRadiance(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const mean = (values) => (values[0] + values[1] + values[2]) / 3;
      return { measured, expected, luminance: mean(measured), reference: mean(expected), alpha };
    };
    const behind = [0, 1.2, -6];
    const front = [-3, 6, 4];
    const shadowBack = await volumeLight({ lightSteps: 8, light: behind });
    const plainBack = await volumeLight({ lightSteps: 0, light: behind });
    const phaseBack = await volumeLight({ anisotropy: 0.6, light: behind });
    const phaseFront = await volumeLight({ anisotropy: 0.6, light: front });
    const isoBack = await volumeLight({ anisotropy: 0, light: behind });
    const isoFront = await volumeLight({ anisotropy: 0, light: front });
    // Volume normal shading and its rim, on a round blob. A sample's normal
    // stands against the density's gradient, so the side of the blob that faces
    // a light keeps its key light while the far side loses it; the rim adds
    // light only where the view grazes the surface, and only from behind the
    // blob. The readings are pairs of pixels symmetric about the blob's axis
    // on the centre row (the axis falls between two columns), placed where the
    // reference marcher says the effect is largest
    const axisFront = [0, 1.2, 6];
    const axisBack = [0, 1.2, -6];
    const side = [-6, 1.2, 0];
    const blobShot = async (withField, shading) => {
      blobScene(engine, withField, shading);
      const currentPlan = engine.renderPlan();
      const shot = await capture(engine, backend, `blob-${withField ? "field" : "bare"}-${shading.label ?? "plain"}`);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      return { plan: currentPlan, shot, frameWidth, frameHeight };
    };
    const volumeAt = (lit, bare, pixel) => {
      const base = (pixel[1] * lit.frameWidth + pixel[0]) * 4;
      const alpha = volumeAlpha(lit.plan, pixel[0], pixel[1], lit.frameWidth, lit.frameHeight);
      const measured = [0, 1, 2].map((channel) => toRadiance(lit.shot[base + channel]) - (1 - alpha) * toRadiance(bare.shot[base + channel]));
      const expected = volumeRadiance(lit.plan, pixel[0], pixel[1], lit.frameWidth, lit.frameHeight);
      const mean = (values) => (values[0] + values[1] + values[2]) / 3;
      return { measured: mean(measured), reference: mean(expected), alpha };
    };
    const bareFront = await blobShot(false, { light: axisFront });
    const bareBack = await blobShot(false, { light: axisBack });
    const bareSide = await blobShot(false, { light: side });
    const shapedShots = {};
    for (const [name, shading] of [
      ["plainFront", { light: axisFront, label: "front" }],
      ["plainBack", { light: axisBack, label: "back" }],
      ["plainSide", { light: side, label: "side" }],
      ["normalSide", { light: side, normalShading: 1, label: "normal" }],
      ["plainSideMarch", { light: side, lightSteps: 8, label: "sideMarch" }],
      ["normalSideMarch", { light: side, lightSteps: 8, normalShading: 1, label: "normalMarch" }],
      ["rimBack", { light: axisBack, rim: 1, label: "rim" }],
      ["plainBackMarch", { light: axisBack, lightSteps: 8, label: "backMarch" }],
      ["rimBackMarch", { light: axisBack, lightSteps: 8, rim: 1, label: "rimMarch" }],
      ["rimFront", { light: axisFront, rim: 1, label: "rimFront" }],
    ]) {
      shapedShots[name] = await blobShot(true, shading);
    }
    const centre = [Math.floor(shapedShots.plainBack.frameWidth / 2), Math.floor(shapedShots.plainBack.frameHeight / 2)];
    const march = (shot, pixel, overrides) => volumeRadiance(shot.plan, pixel[0], pixel[1], shot.frameWidth, shot.frameHeight, overrides);
    let reach = 1;
    let reachReference = 0;
    for (let offset = 1; offset < centre[0]; offset += 1) {
      const lit = march(shapedShots.plainSide, [centre[0] - offset, centre[1]], { normalShading: 1 });
      const dark = march(shapedShots.plainSide, [centre[0] - 1 + offset, centre[1]], { normalShading: 1 });
      const difference = lit[0] + lit[1] + lit[2] - dark[0] - dark[1] - dark[2];
      if (difference > reachReference) {
        reachReference = difference;
        reach = offset;
      }
    }
    let flank = centre;
    let flankReference = 0;
    for (let x = 0; x < shapedShots.plainBack.frameWidth; x += 1) {
      const plain = march(shapedShots.plainBack, [x, centre[1]]);
      const rimmed = march(shapedShots.plainBack, [x, centre[1]], { rim: 1 });
      const gain = rimmed[0] + rimmed[1] + rimmed[2] - plain[0] - plain[1] - plain[2];
      if (gain > flankReference) {
        flankReference = gain;
        flank = [x, centre[1]];
      }
    }
    const farPixel = [centre[0] - 1 + reach, centre[1]];
    const nearPixel = [centre[0] - reach, centre[1]];
    const shapedRead = (name, bare, pixel) => volumeAt(shapedShots[name], bare, pixel);
    const normalReadings = {
      lit: shapedRead("normalSide", bareSide, nearPixel),
      dark: shapedRead("normalSide", bareSide, farPixel),
      plainLit: shapedRead("plainSide", bareSide, nearPixel),
      plainDark: shapedRead("plainSide", bareSide, farPixel),
    };
    const marchedReadings = {
      lit: shapedRead("normalSideMarch", bareSide, nearPixel),
      dark: shapedRead("normalSideMarch", bareSide, farPixel),
    };
    const rimReadings = {
      back: shapedRead("rimBack", bareBack, flank),
      plainBack: shapedRead("plainBack", bareBack, flank),
      front: shapedRead("rimFront", bareFront, flank),
      plainFront: shapedRead("plainFront", bareFront, flank),
      centre: shapedRead("rimBack", bareBack, centre),
      centrePlain: shapedRead("plainBack", bareBack, centre),
      march: shapedRead("rimBackMarch", bareBack, flank),
      marchPlain: shapedRead("plainBackMarch", bareBack, flank),
    };
    // the floor of the dark flank's share: a sample keeps at least its ambient
    // term, so the flank reads no less than it would with no key light at all
    const darkAmbient = march(shapedShots.plainSide, farPixel, { noKey: true });
    const volumeNormals = {
      symmetry: normalReadings.plainDark.measured / normalReadings.plainLit.measured,
      ratio: normalReadings.dark.measured / normalReadings.lit.measured,
      expected: normalReadings.dark.reference / normalReadings.lit.reference,
      errorLit: Math.abs(normalReadings.lit.measured / normalReadings.lit.reference - 1),
      errorDark: Math.abs(normalReadings.dark.measured / normalReadings.dark.reference - 1),
      reach,
      marched: marchedReadings.dark.measured / marchedReadings.lit.measured,
      expectedMarched: marchedReadings.dark.reference / marchedReadings.lit.reference,
      errorMarched: Math.max(Math.abs(marchedReadings.dark.measured / marchedReadings.dark.reference - 1), Math.abs(marchedReadings.lit.measured / marchedReadings.lit.reference - 1)),
      floor: (darkAmbient[0] + darkAmbient[1] + darkAmbient[2]) / 3 / normalReadings.lit.reference - 0.02,
      raw: normalReadings,
    };
    // Geometry's shadow inside a volume (volumeReceive). The shadow camera
    // looks from the light towards the origin; an opaque slab stands on its way
    // to the blob's centre, so the samples behind it lose the key light and
    // keep the ambient term. The reference decides per sample with a ray from
    // the sample towards the light. The readings are taken where the reference
    // says the slab costs the most (deep in its shadow) and where it costs
    // nothing (clear of it), both on the centre row
    const caster = { centre: [1.41, 3.6, 0], half: [0.2, 0.05, 0.9] };
    const oblique = [4, 8, 0];
    const receiveShots = {};
    for (const [name, shading] of [
      ["plain", { light: oblique, caster: true, label: "caster" }],
      ["receiving", { light: oblique, caster: true, receiveShadow: 1, label: "receiving" }],
      ["plainMarch", { light: oblique, caster: true, lightSteps: 8, label: "casterMarch" }],
      ["receivingMarch", { light: oblique, caster: true, lightSteps: 8, receiveShadow: 1, label: "receivingMarch" }],
    ]) {
      receiveShots[name] = await blobShot(true, shading);
    }
    const bareCaster = await blobShot(false, { light: oblique, caster: true });
    const receiveMarch = (pixel, overrides) => volumeRadiance(receiveShots.plain.plan, pixel[0], pixel[1], receiveShots.plain.frameWidth, receiveShots.plain.frameHeight, { caster, ...overrides });
    let darkPixel = centre;
    let darkDrop = 0;
    let litPixel = null;
    let litGain = 0;
    for (let x = 0; x < receiveShots.plain.frameWidth; x += 1) {
      const plain = receiveMarch([x, centre[1]]);
      const shaded = receiveMarch([x, centre[1]], { receiveShadow: 1 });
      const drop = plain.reduce((sum, value, channel) => sum + value - shaded[channel], 0);
      if (drop > darkDrop) {
        darkDrop = drop;
        darkPixel = [x, centre[1]];
      }
      const gain = plain[0] + plain[1] + plain[2];
      if (Math.abs(drop) < gain * 0.001 && gain > litGain) {
        litGain = gain;
        litPixel = [x, centre[1]];
      }
    }
    // each shot against the marcher with the caster: for the plain shots the
    // field's own knob is 0, so their parity says the slab moves nothing there
    const receiveRead = (name, pixel) => {
      const shot = receiveShots[name];
      const point = volumeAt(shot, bareCaster, pixel);
      const reference = volumeRadiance(shot.plan, pixel[0], pixel[1], shot.frameWidth, shot.frameHeight, { caster });
      return { ...point, reference: (reference[0] + reference[1] + reference[2]) / 3 };
    };
    const volumeReceive = {
      shadowed: receiveRead("receiving", darkPixel),
      plainDark: receiveRead("plain", darkPixel),
      ambient: receiveMarch(darkPixel, { receiveShadow: 1, noKey: true }),
      lit: receiveRead("receiving", litPixel),
      plainLit: receiveRead("plain", litPixel),
      marched: receiveRead("receivingMarch", darkPixel),
      darkPixel,
      litPixel,
    };
    // A field's own shadow on the geometry under it (volumeCast). Two round
    // blobs over a diffuse floor lit by the key light alone: with the knob on
    // the floor under a blob reads what the field keeps of the light along the
    // light's axis through it, which is the density texture integrated from
    // where the axis enters its box to where it leaves it. A shadowed point
    // keeps a quarter of the key light in both main shaders, so it reads
    // 0.25 + 0.75 times that. A point clear of both reads the same with the
    // knob on and off, and with the knob off the floor reads what it reads
    // with no field at all. Two fields are in the frame at once, so each is
    // also read at its own centre against a frame that holds it alone: a
    // field drawn from another's uniforms lands elsewhere. The matrices are
    // the renderer's, rebuilt here
    const castMatrix = {
      lookAt: (eye) => {
        const z = vector.norm(eye);
        const x = vector.norm(vector.cross([0, 1, 0], z));
        const y = vector.cross(z, x);
        const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
        return [x[0], y[0], z[0], 0, x[1], y[1], z[1], 0, x[2], y[2], z[2], 0, -dot(x, eye), -dot(y, eye), -dot(z, eye), 1];
      },
      ortho: (left, right, bottom, top, near, far) => [2 / (right - left), 0, 0, 0, 0, 2 / (top - bottom), 0, 0, 0, 0, -2 / (far - near), 0, -(right + left) / (right - left), -(top + bottom) / (top - bottom), -(far + near) / (far - near), 1],
      multiply: (a, b) => Array.from({ length: 16 }, (_, at) => {
        const column = Math.floor(at / 4);
        const row = at % 4;
        let value = 0;
        for (let index = 0; index < 4; index += 1) value += a[index * 4 + row] * b[column * 4 + index];
        return value;
      }),
      apply: (m, point) => [0, 1, 2, 3].map((row) => m[row] * point[0] + m[4 + row] * point[1] + m[8 + row] * point[2] + m[12 + row] * point[3]),
      invert: (m) => {
        const rows = [0, 1, 2, 3].map((row) => [...[0, 1, 2, 3].map((column) => m[column * 4 + row]), ...[0, 1, 2, 3].map((column) => (column === row ? 1 : 0))]);
        for (let column = 0; column < 4; column += 1) {
          let pivot = column;
          for (let row = column + 1; row < 4; row += 1) if (Math.abs(rows[row][column]) > Math.abs(rows[pivot][column])) pivot = row;
          [rows[column], rows[pivot]] = [rows[pivot], rows[column]];
          const scale = rows[column][column];
          for (let index = 0; index < 8; index += 1) rows[column][index] /= scale;
          for (let row = 0; row < 4; row += 1) {
            if (row === column) continue;
            const factor = rows[row][column];
            for (let index = 0; index < 8; index += 1) rows[row][index] -= factor * rows[column][index];
          }
        }
        const inverse = [];
        for (let column = 0; column < 4; column += 1) for (let row = 0; row < 4; row += 1) inverse.push(rows[row][column + 4]);
        return inverse;
      },
    };
    // the twin of the frame the renderer marches a casting field in: the
    // shadow map's own sides, and as deep as the casting fields' boxes plus
    // two texels
    const castLightWords = (plan) => {
      const eye = [plan.light.position.x, plan.light.position.y, plan.light.position.z];
      const view = castMatrix.lookAt(eye);
      const box = plan.shadowBox;
      const toward = [-view[2], -view[6], -view[10]];
      let near = 40;
      let far = 0.1;
      for (const field of plan.scatters) {
        if (!(field.castShadow > 0.0001)) continue;
        const depth = (field.centre.x - eye[0]) * toward[0] + (field.centre.y - eye[1]) * toward[1] + (field.centre.z - eye[2]) * toward[2];
        const reach = field.halfExtent.x * Math.abs(toward[0]) + field.halfExtent.y * Math.abs(toward[1]) + field.halfExtent.z * Math.abs(toward[2]);
        near = Math.min(near, depth - reach);
        far = Math.max(far, depth + reach);
      }
      near = Math.max(near - box.texel * 2, 0.1);
      far = Math.min(far + box.texel * 2, 40);
      if (far < near + box.texel * 4) far = near + box.texel * 4;
      return castMatrix.multiply(castMatrix.ortho(box.centre.x - box.half, box.centre.x + box.half, box.centre.y - box.half, box.centre.y + box.half, near, far), view);
    };
    // a field's density texture, read as the shader reads it: trilinear from
    // the texel centres, clamped at the edges, times its peak
    const castDensity = (plan, field) => {
      const density = plan.frameTextures.find((texture) => texture.key === `scatter-${field.id}-density`);
      const n = field.resolution;
      const corner = [field.centre.x - field.halfExtent.x, field.centre.y - field.halfExtent.y, field.centre.z - field.halfExtent.z];
      const size = [2 * field.halfExtent.x, 2 * field.halfExtent.y, 2 * field.halfExtent.z];
      const inside = (point) => point.every((value, axis) => value >= corner[axis] && value <= corner[axis] + size[axis]);
      const at = (point) => {
        const axes = [0, 1, 2].map((axis) => ((point[axis] - corner[axis]) / size[axis]) * n - 0.5);
        const lower = axes.map((value) => clamp(Math.floor(value), 0, n - 1));
        const upper = axes.map((value) => clamp(Math.floor(value) + 1, 0, n - 1));
        const fraction = axes.map((value) => clamp(value - Math.floor(value), 0, 1));
        let sum = 0;
        for (let dz = 0; dz < 2; dz += 1) {
          for (let dy = 0; dy < 2; dy += 1) {
            for (let dx = 0; dx < 2; dx += 1) {
              const weight = (dx ? fraction[0] : 1 - fraction[0]) * (dy ? fraction[1] : 1 - fraction[1]) * (dz ? fraction[2] : 1 - fraction[2]);
              sum += weight * density.pixels[((dz ? upper[2] : lower[2]) * n + (dy ? upper[1] : lower[1])) * n + (dx ? upper[0] : lower[0])] / 255;
            }
          }
        }
        return sum * field.maxDensity;
      };
      return { corner, size, inside, at };
    };
    // what the field takes out of the light along its axis through a point,
    // from the box's entry to its exit in four hundred steps
    const castDepth = (plan, field, point) => {
      const toLight = vector.norm([plan.light.position.x, plan.light.position.y, plan.light.position.z]);
      const density = castDensity(plan, field);
      let entry = 0;
      let exit = Infinity;
      for (let axis = 0; axis < 3; axis += 1) {
        const safe = Math.abs(toLight[axis]) < 1e-9 ? (toLight[axis] < 0 ? -1e-9 : 1e-9) : toLight[axis];
        const near = (density.corner[axis] - point[axis]) / safe;
        const far = (density.corner[axis] + density.size[axis] - point[axis]) / safe;
        entry = Math.max(entry, Math.min(near, far));
        exit = Math.min(exit, Math.max(near, far));
      }
      if (exit <= entry) return 0;
      const steps = 400;
      const step = (exit - entry) / steps;
      let depth = 0;
      for (let index = 0; index < steps; index += 1) depth += density.at(vector.add(point, vector.scale(toLight, entry + (index + 0.5) * step))) * step;
      return depth;
    };
    // the shader's own march, for the four texels a receiver's lookup blends:
    // thirty-two steps from the frame's near face to its far one, a step
    // counted only where it falls inside the field's box
    const castSteps = (plan, field, point) => {
      const words = castLightWords(plan);
      const inverse = castMatrix.invert(words);
      const density = castDensity(plan, field);
      const texel = (i, j) => {
        const ndc = [((i + 0.5) / 256) * 2 - 1, ((j + 0.5) / 256) * 2 - 1];
        const unproject = (depth) => {
          const clip = castMatrix.apply(inverse, [ndc[0], ndc[1], depth, 1]);
          return [clip[0] / clip[3], clip[1] / clip[3], clip[2] / clip[3]];
        };
        const start = unproject(-1);
        const end = unproject(1);
        const length = Math.hypot(...vector.sub(end, start));
        const step = length / 32;
        let optical = 0;
        for (let index = 0; index < 32; index += 1) {
          const at = vector.add(start, vector.scale(vector.sub(end, start), ((index + 0.5) * step) / length));
          if (density.inside(at)) optical += density.at(at) * step;
        }
        return optical;
      };
      const clip = castMatrix.apply(words, [...point, 1]);
      const x = (clip[0] / clip[3] * 0.5 + 0.5) * 256 - 0.5;
      const y = (clip[1] / clip[3] * 0.5 + 0.5) * 256 - 0.5;
      const column = clamp(Math.floor(x), 0, 255);
      const row = clamp(Math.floor(y), 0, 255);
      const alongX = clamp(x - Math.floor(x), 0, 1);
      const alongY = clamp(y - Math.floor(y), 0, 1);
      const nextColumn = Math.min(column + 1, 255);
      const nextRow = Math.min(row + 1, 255);
      return texel(column, row) * (1 - alongX) * (1 - alongY) + texel(nextColumn, row) * alongX * (1 - alongY) + texel(column, nextRow) * (1 - alongX) * alongY + texel(nextColumn, nextRow) * alongX * alongY;
    };
    const castShot = async (label, knob, drawn) => {
      castScene(engine, knob, drawn);
      const currentPlan = engine.renderPlan();
      const shot = await capture(engine, backend, label);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      return { plan: currentPlan, shot, frameWidth, frameHeight };
    };
    const castOn = await castShot("castOn", 1, [0, 1]);
    const castOff = await castShot("castOff", 0, [0, 1]);
    const castBare = await castShot("castBare", 0, []);
    const castAlone = [await castShot("castAloneA", 0, [0]), await castShot("castAloneB", 0, [1])];
    const floorAt = (shot, point) => patchRadiance(shot.shot, project(shot.plan, point));
    // what the floor is expected to read over the same four pixels the reading
    // averages: each pixel centre back to the floor, its transmittance, and
    // the quarter a shadow keeps
    const castExpected = (plan, point, keep) => {
      const eye = [plan.camera.position.x, plan.camera.position.y, plan.camera.position.z];
      const forward = vector.norm(vector.sub([plan.camera.target.x, plan.camera.target.y, plan.camera.target.z], eye));
      const right = vector.norm(vector.cross(forward, [0, 1, 0]));
      const up = vector.cross(right, forward);
      const frameWidth = plan.width;
      const frameHeight = plan.height;
      const at = project(plan, point);
      let sum = 0;
      for (let y = at[1] - 2; y < at[1] + 2; y += 1) {
        for (let x = at[0] - 2; x < at[0] + 2; x += 1) {
          const ndc = [(x + 0.5) / frameWidth * 2 - 1, 1 - (y + 0.5) / frameHeight * 2];
          const direction = vector.norm(vector.add(vector.add(forward, vector.scale(right, ndc[0] * frameWidth / frameHeight / plan.camera.focal)), vector.scale(up, ndc[1] / plan.camera.focal)));
          const reach = -eye[1] / direction[1];
          sum += keep(vector.add(eye, vector.scale(direction, reach)));
        }
      }
      return sum / 16;
    };
    // what the frame holds at a world point's pixel
    const frameAt = (shot, point) => patchRadiance(shot.shot, project(shot.plan, point));
    const castToLight = vector.norm([4, 8, 0]);
    // what the floor reads at a point, in fractions of its unshaded radiance:
    // a quarter kept and three quarters of what every casting field transmits,
    // by the fine integral or by the shader's own steps
    const castKept = (plan, point, steps) => castExpected(plan, point, (pixelPoint) => {
      let transmittance = 1;
      for (const field of plan.scatters) transmittance *= 1 + (Math.exp(-steps(plan, field, pixelPoint) * field.extinction) - 1) * field.castShadow;
      return 0.25 + 0.75 * transmittance;
    });
    const castShadows = [0, 1].map((index) => {
      const at = castSpots[index];
      // the shadow lies away from the light, on the floor under that line
      const reach = at[1] / castToLight[1];
      const point = [at[0] - castToLight[0] * reach, 0, at[2] - castToLight[2] * reach];
      return { point, pixel: project(castOn.plan, point), measured: floorAt(castOn, point) / floorAt(castOff, point), reference: castKept(castOn.plan, point, castDepth), coarse: castKept(castOn.plan, point, castSteps), rest: floorAt(castOff, point) / floorAt(castBare, point), pair: frameAt(castOff, at) / frameAt(castAlone[index], at) };
    });
    const castClear = [-0.3, 0, 1.2];
    const volumeCast = { shadows: castShadows, clear: floorAt(castOn, castClear) / floorAt(castOff, castClear), clearPixel: project(castOn.plan, castClear), box: castOn.plan.shadowBox };
    // The camera inside a field (volumeInside). It walks along its own view
    // axis into a noise cloud and out of its far side. The march starts at the
    // eye, so the cloud ahead depends on where the eye is — from the middle of
    // the box the centre reads well under what it reads from far outside — and
    // on both sides of each face the frame reads as the marcher does, which
    // integrates from the eye too. Past the far face the frame is the one
    // without the field
    const insideShot = async (name, z, withField) => {
      insideScene(engine, withField);
      engine.camera([0, 2, z], [0, 2, -8]);
      engine.renderAt(20);
      const currentPlan = engine.renderPlan();
      const shot = await capture(engine, backend, name);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      return { plan: currentPlan, shot, frameWidth, frameHeight };
    };
    const insideRead = (lit, bare) => {
      const cx = Math.floor(lit.frameWidth / 2);
      const cy = Math.floor(lit.frameHeight / 2);
      const alpha = fieldAlpha(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const measured = [0, 1, 2].map((channel) => toRadiance(lit.shot[(cy * lit.frameWidth + cx) * 4 + channel]) - (1 - alpha) * toRadiance(bare.shot[(cy * bare.frameWidth + cx) * 4 + channel]));
      const reference = fieldRadiance(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const mean = (values) => (values[0] + values[1] + values[2]) / 3;
      return { measured: mean(measured), reference: mean(reference), alpha, frame: toRadiance(lit.shot[(cy * lit.frameWidth + cx) * 4]), bare: toRadiance(bare.shot[(cy * bare.frameWidth + cx) * 4]) };
    };
    const insidePlaces = [["far", 12], ["nearFace", 4.25], ["justIn", 3.75], ["deep", 3], ["middle", 0], ["late", -2], ["almostOut", -3], ["past", -4.25]];
    const volumeInside = {};
    for (const [name, z] of insidePlaces) {
      volumeInside[name] = insideRead(await insideShot(`inside-${name}`, z, true), await insideShot(`inside-bare-${name}`, z, false));
    }
    const volumeRim = {
      back: rimReadings.back.measured / rimReadings.plainBack.measured,
      front: rimReadings.front.measured / rimReadings.plainFront.measured,
      centre: rimReadings.centre.measured / rimReadings.centrePlain.measured,
      expectedBack: rimReadings.back.reference / rimReadings.plainBack.reference,
      expectedFront: rimReadings.front.reference / rimReadings.plainFront.reference,
      expectedCentre: rimReadings.centre.reference / rimReadings.centrePlain.reference,
      errorBack: Math.abs(rimReadings.back.measured / rimReadings.back.reference - 1),
      march: rimReadings.march.measured / rimReadings.marchPlain.measured,
      expectedMarch: rimReadings.march.reference / rimReadings.marchPlain.reference,
      errorMarch: Math.abs(rimReadings.march.measured / rimReadings.march.reference - 1),
      flank,
      raw: rimReadings,
    };
    // The occlusion map caps the screen-space occlusion and touches nothing else.
    // A floor carrying a constant map of 128 halves the indirect diffuse light
    // at an open point, leaves its direct light alone, and at the occluded corner
    // it combines with the screen occlusion by min, not by product.
    // (a reset drops the uploaded textures from the bridge's list, so each scene uploads its own)
    const aoMapShot = async (strength, light, ambient, withMap) => {
      cornerScene(engine, strength, light, ambient);
      if (withMap) {
        const halfMap = engine.uploadTexture({ width: 2, height: 2, pixels: [128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255, 128, 128, 128, 255], wrap: 0, filter: 1 });
        engine.aoTexture(1, halfMap.id);
      }
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return { at: patchRadiance(shot, project(plan, cornerPoint)), open: patchRadiance(shot, project(plan, cornerOpen)) };
    };
    const shadePlain = await aoMapShot(0, 0x000000, 1, false);
    const shadeMap = await aoMapShot(0, 0x000000, 1, true);
    const litPlain = await aoMapShot(0, 0xfff1d6, 0, false);
    const litMap = await aoMapShot(0, 0xfff1d6, 0, true);
    const cornerPlain = await aoMapShot(1, 0x000000, 1, false);
    const cornerMap = await aoMapShot(1, 0x000000, 1, true);
    const aoMapLevel = 128 / 255;
    // the map darkens the diffuse albedo alone; the specular environment share fenv stays, so
    // the ratio at a point is (D * occlusion + fenv) / (D + fenv) with D the diffuse albedo
    const ambientShares = (point) => {
      const view = [cornerCamera[0] - point[0], cornerCamera[1] - point[1], cornerCamera[2] - point[2]];
      const nDotV = view[1] / Math.hypot(...view);
      const env = envBRDF(1, nDotV);
      const fenv = clamp(0.04 * env[0] + env[1], 0, 1);
      return { diffuse: albedo * 0.65 * (1 - fenv), fenv };
    };
    const withMap = (shares, occlusion, level) => (shares.diffuse * Math.min(occlusion, level) + shares.fenv) / (shares.diffuse * occlusion + shares.fenv);
    const openShares = ambientShares(cornerOpen);
    const cornerShares = ambientShares(cornerPoint);
    const openRatio = shadePlain.open / (openShares.diffuse + openShares.fenv);
    const screenOcclusion = (cornerPlain.at / shadePlain.at * (cornerShares.diffuse + cornerShares.fenv) - cornerShares.fenv) / cornerShares.diffuse;
    const aoMap = {
      indirect: shadeMap.open / shadePlain.open,
      direct: litMap.open / litPlain.open,
      combine: cornerMap.at / cornerPlain.at,
      expected: withMap(cornerShares, screenOcclusion, aoMapLevel),
      openExpected: withMap(openShares, 1, aoMapLevel),
      screen: screenOcclusion,
    };
    // The sRGB colour space (environment({ colourSpace: "srgb" })). An emissive
    // quad wearing a grey ramp of eight levels, one texel each, read at the
    // pixel of each texel's centre: the byte the shader reads is the standard's
    // curve of the texel, and the pixel is its closed form through the emission
    // (twice the decoded colour), ACES and sRGB. Under the default gamma of 2.2
    // the darkest level is a fifth of the light it should be. And a 64 by 64
    // checkerboard of black and white texels shown eight pixels wide: its centre
    // is a mip level, uniform from the first on, half the light of white when the
    // levels are averaged in linear light and 22% of it when the bytes are
    // averaged and read through either curve. An emissive map and a vertex
    // colour are an author's colour the same way, and read the same two.
    const greyRamp = [8, 16, 24, 32, 48, 64, 96, 128];
    const decodeSrgb = (byte) => { const value = byte / 255; return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4; };
    const decodeGamma = (byte) => (byte / 255) ** 2.2;
    const rampPixels = [].concat(...greyRamp.map((level) => [level, level, level, 255]));
    const checkerPixels = [];
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 64; x += 1) { const white = (x + y) % 2; checkerPixels.push(255 * white, 255 * white, 255 * white, 255); }
    const colourScene = async (colourSpace, makeTexture, scale, name, bind = (quad, texture) => engine.texture(quad, texture.id)) => {
      engine.reset(93);
      const texture = makeTexture();
      // a quad of two units facing the camera, its u along x and its v along y
      const quadMesh = engine.uploadMesh([
        -1, -1, 0, 0, 0, 1, 0, 0,
        1, -1, 0, 0, 0, 1, 1, 0,
        1, 1, 0, 0, 0, 1, 1, 1,
        -1, 1, 0, 0, 0, 1, 0, 1,
      ], [0, 1, 2, 0, 2, 3]);
      const quad = engine.spawnMesh({ meshId: quadMesh.id, position: [0, 0, 0], scale: [scale, scale, 1], color: 0xffffff }).lastSpawned;
      bind(quad, texture);
      engine.material(quad, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(quad, 0);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 0, 6], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0, colourSpace });
      const shot = await capture(engine, backend, `${name}-${colourSpace}`);
      const plan = engine.renderPlan();
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      return { shot, plan, frameWidth, frameHeight };
    };
    const greyAt = (frame, at) => {
      const x = Math.min(frame.frameWidth - 1, Math.max(0, Math.round(at[0])));
      const y = Math.min(frame.frameHeight - 1, Math.max(0, Math.round(at[1])));
      const base = (y * frame.frameWidth + x) * 4;
      return (frame.shot[base] + frame.shot[base + 1] + frame.shot[base + 2]) / 3;
    };
    // nearest: a pixel a fraction of a texel off the texel's centre must not take a
    // share of the level beside it, which the shader would decode as another byte
    const rampTexture = () => engine.uploadTexture({ width: 8, height: 1, pixels: rampPixels, wrap: 1, filter: 0 });
    const checkerTexture = () => engine.uploadTexture({ width: 64, height: 64, pixels: checkerPixels, wrap: 0, filter: 1 });
    const rampOf = async (colourSpace) => {
      const frame = await colourScene(colourSpace, rampTexture, 1, "ramp");
      // the quad is two units wide and its u runs along x: texel i sits at x = (i + 0.5) / 4 - 1
      return greyRamp.map((level, index) => greyAt(frame, project(frame.plan, [(index + 0.5) / 4 - 1, 0, 0])));
    };
    const rampSrgb = await rampOf("srgb");
    const rampGamma = await rampOf("gamma22");
    // eight pixels wide: the centre is three levels up the checkerboard's chain
    const widthProbe = await colourScene("srgb", checkerTexture, 1, "checker-probe");
    const pixelsPerUnit = Math.abs(project(widthProbe.plan, [1, 0, 0])[0] - project(widthProbe.plan, [-1, 0, 0])[0]) / 2;
    const checkerScale = 8 / (2 * pixelsPerUnit);
    const checkerOf = async (colourSpace) => {
      const frame = await colourScene(colourSpace, checkerTexture, checkerScale, "checker");
      // the centre and the pixels round it, as display bytes
      return patchMean(frame.shot, project(frame.plan, [0, 0, 0]));
    };
    const checkerSrgb = await checkerOf("srgb");
    const checkerGamma = await checkerOf("gamma22");
    // the ramp and the checkerboard bound to the emissive slot of a quad with no colour map
    const asEmissive = (quad, texture) => engine.emissiveTexture(quad, texture.id);
    const emissiveOf = async (makeTexture, scale, name, colourSpace) => {
      const frame = await colourScene(colourSpace, makeTexture, scale, name, asEmissive);
      const at = makeTexture === checkerTexture ? [0, 0, 0] : null;
      if (at) return patchMean(frame.shot, project(frame.plan, at)).reduce((sum, value) => sum + value, 0) / 3;
      return greyRamp.map((level, index) => greyAt(frame, project(frame.plan, [(index + 0.5) / 4 - 1, 0, 0])));
    };
    // eight strips of the quad side by side, each the vertex colour of its level
    const vertexRamp = async (colourSpace) => {
      engine.reset(93);
      const vertices = [];
      const indices = [];
      const colours = [];
      greyRamp.forEach((level, index) => {
        const x0 = -1 + index / 4;
        const x1 = x0 + 0.25;
        const base = index * 4;
        vertices.push(x0, -1, 0, 0, 0, 1, 0, 0, x1, -1, 0, 0, 0, 1, 0, 0, x1, 1, 0, 0, 0, 1, 0, 0, x0, 1, 0, 0, 0, 1, 0, 0);
        indices.push(base, base + 1, base + 2, base, base + 2, base + 3);
        for (let corner = 0; corner < 4; corner += 1) colours.push(level / 255, level / 255, level / 255);
      });
      const mesh = engine.uploadMesh(vertices, indices);
      engine.vertexColours(mesh.id, colours);
      const quad = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
      engine.material(quad, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(quad, 0);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 0, 6], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0, colourSpace });
      const shot = await capture(engine, backend, `vertex-${colourSpace}`);
      const plan = engine.renderPlan();
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      const frame = { shot, plan, frameWidth, frameHeight };
      return greyRamp.map((level, index) => greyAt(frame, project(plan, [(index + 0.5) / 4 - 1, 0, 0])));
    };
    const colourSpaces = {
      levels: greyRamp,
      closed: greyRamp.map((level) => toTonedBytes(2 * decodeSrgb(level))),
      srgb: rampSrgb,
      gamma: rampGamma,
      checker: {
        srgb: checkerSrgb.reduce((sum, value) => sum + value, 0) / checkerSrgb.length,
        gamma: checkerGamma.reduce((sum, value) => sum + value, 0) / checkerGamma.length,
        expected: toTonedBytes(2 * decodeSrgb(188)),
        legacy: toTonedBytes(2 * decodeGamma(128)),
        pixels: 2 * pixelsPerUnit * checkerScale,
      },
      emissive: {
        srgb: await emissiveOf(rampTexture, 1, "emissive-ramp", "srgb"),
        gamma: await emissiveOf(rampTexture, 1, "emissive-ramp", "gamma22"),
        checker: {
          srgb: await emissiveOf(checkerTexture, checkerScale, "emissive-checker", "srgb"),
          expected: toTonedBytes(2 * decodeSrgb(188)),
          pixels: 2 * pixelsPerUnit * checkerScale,
        },
      },
      vertex: {
        srgb: await vertexRamp("srgb"),
        gamma: await vertexRamp("gamma22"),
        closed: greyRamp.map((level) => toTonedBytes(2 * level / 255)),
      },
    };
    // The energy-conserving BRDF (environment({ brdfModel: "energy" })). The readings sit on
    // nodes of the frozen split-sum table, where the shader's lookup lands on a texel's
    // centre and the bytes are the table's own: they are read from the atlas the renderer
    // was given, the frame texture that carries the sky's table in its first columns and
    // the BRDF's in its last thirty-two, a row per view cosine and a column per sqrt(alpha).
    //  furnace — under a constant ambient light, against an emissive quad of the same
    //  radiance: a white metal returns all of it at every roughness and view, a grey metal
    //  (F0 = 0.5) returns (F0·A + B)(1 + F0(1 − E)/E) of it with E = A + B, and a white
    //  dielectric returns all of it too: its diffuse yields what its specular takes with the
    //  scattering given back, F = (0.04·A + B)(1 + 0.04(1 − E)/E), and the two are the furnace;
    //  energyDirect — a white dielectric under the key light alone, against the Lambertian the
    //  light's radiance gives: kd + π·D·V·F(1 + 0.04(1 − E)/E), with Smith's height-correlated V
    //  and F at the half vector;
    //  coatSplit — a clearcoat over a white Lambertian: (1 − Fc) + π·Dc·Fc / 4, the layer
    //  taking its Fresnel share from what is under it and giving its own lobe back.
    const BRDF_ROWS = [31, 22, 8];
    const BRDF_COLUMNS = [8, 16, 24, 31];
    const FURNACE = 0xbababa;   // 0.4994 of white under the gamma of 2.2: F0 for the grey metal
    const KEY = 0x4e4e4e;       // the key light at six units: radiance 2.49
    const keyRadiance = Math.pow(0x4e / 255, 2.2) * 180 / (1 + 0.12 * 36);
    const brdfScene = async (brdfModel, colour, metallic, roughness, row, light, lightColour, ambientModel, name, { specular = 1, clearcoat = 0, emissive = 0 } = {}) => {
      engine.reset(94);
      const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const s = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: colour }).lastSpawned;
      engine.material(s, { metallic, roughness, emissive, pattern: 0, patternScale: 1, clearcoat });
      engine.specular(s, specular);
      const theta = Math.acos(row / 31);
      engine.camera([6 * Math.sin(theta), 0, 6 * Math.cos(theta)], [0, 0, 0]);
      engine.light(light, lightColour);
      const ambient = ambientModel === "constant";
      engine.environment({ exposure: 1, ambientColor: FURNACE, ambientIntensity: ambient ? 1 : 0, ambientModel, brdfModel, ssrStrength: 0, aoStrength: 0 });
      const shot = await capture(engine, backend, `${name}-${brdfModel}-${row}-${roughness.toFixed(3)}`);
      const plan = engine.renderPlan();
      return { radiance: patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]), plan };
    };
    const atlasSplit = (plan, row, column) => {
      const atlas = plan.skyTable;
      const at = (row * atlas.width + 32 + column) * 4;
      const A = (atlas.pixels[at] * 256 + atlas.pixels[at + 1]) / 65535;
      const B = (atlas.pixels[at + 2] * 256 + atlas.pixels[at + 3]) / 65535;
      return { A, B, E: A + B };
    };
    const furnaceLight = Math.pow(0xba / 255, 2.2);
    // the emissive reference: emission is twice the emissive share of the base colour
    const furnaceReference = [];
    for (const row of BRDF_ROWS) furnaceReference.push((await brdfScene("energy", FURNACE, 0, 1, row, [0, 0, 6], 0x000000, "hemisphere", "furnace-reference", { specular: 0, emissive: 0.5 })).radiance);
    const furnace = { rows: BRDF_ROWS, columns: BRDF_COLUMNS, light: furnaceLight, reference: furnaceReference, white: [], grey: [], greyExpected: [], whiteLegacy: [], dielectric: [], dielectricExpected: [], dielectricLegacy: [], atlas: null };
    for (const row of BRDF_ROWS) {
      for (const column of BRDF_COLUMNS) {
        const roughness = column / 31;
        const white = await brdfScene("energy", 0xffffff, 1, roughness, row, [0, 0, 6], 0x000000, "constant", "furnace-white");
        furnace.white.push(white.radiance);
        const { A, B, E } = atlasSplit(white.plan, row, column);
        furnace.atlas = white.plan.skyTable;
        furnace.greyExpected.push(furnaceLight * (0.5 * A + B) * (1 + 0.5 * (1 - E) / E));
        furnace.grey.push((await brdfScene("energy", FURNACE, 1, roughness, row, [0, 0, 6], 0x000000, "constant", "furnace-grey")).radiance);
        furnace.dielectricExpected.push(furnaceLight);
        furnace.dielectric.push((await brdfScene("energy", 0xffffff, 0, roughness, row, [0, 0, 6], 0x000000, "constant", "furnace-dielectric")).radiance);
      }
    }
    // the legacy model's own readings, for the contrast: the white metal and the white dielectric at full roughness, head on and at 75 degrees
    for (const row of [31, 8]) {
      furnace.whiteLegacy.push((await brdfScene("legacy", 0xffffff, 1, 1, row, [0, 0, 6], 0x000000, "constant", "furnace-legacy")).radiance);
      furnace.dielectricLegacy.push((await brdfScene("legacy", 0xffffff, 0, 1, row, [0, 0, 6], 0x000000, "constant", "furnace-legacy")).radiance);
    }
    furnace.whiteLegacy.push((await brdfScene("legacy", 0xffffff, 1, 8 / 31, 8, [0, 0, 6], 0x000000, "constant", "furnace-legacy")).radiance);
    furnace.dielectricLegacy.push((await brdfScene("legacy", 0xffffff, 0, 8 / 31, 8, [0, 0, 6], 0x000000, "constant", "furnace-legacy")).radiance);
    // the direct answer: GGX's D, the height-correlated V, Schlick's F and the compensation, as the shader writes them
    const PI = Math.PI;
    const ggxD = (nh, alpha) => { const a2 = alpha * alpha; const d = nh * nh * (a2 - 1) + 1; return a2 / (PI * d * d); };
    const heightV = (nv, nl, alpha) => { const a2 = alpha * alpha; return 0.5 / (nl * Math.sqrt(nv * nv * (1 - a2) + a2) + nv * Math.sqrt(nl * nl * (1 - a2) + a2)); };
    const energyDirect = { readings: [] };
    for (const [row, column, light] of [[8, 31, [-0.259, 0, 0.966]], [8, 31, [-0.707, 0, 0.707]], [31, 31, [-0.707, 0, 0.707]], [8, 8, [-0.259, 0, 0.966]], [22, 16, [-0.707, 0, 0.707]]]) {
      const roughness = column / 31;
      const theta = Math.acos(row / 31);
      const v = [Math.sin(theta), 0, Math.cos(theta)];
      const l = light;
      const unit = (w) => { const length = Math.hypot(...w); return w.map((value) => value / length); };
      const h = unit([v[0] + l[0], v[1] + l[1], v[2] + l[2]]);
      const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
      const shot = await brdfScene("energy", 0xffffff, 0, roughness, row, l.map((value) => value * 6), KEY, "hemisphere", "energy-direct");
      const { A, B, E } = atlasSplit(shot.plan, row, column);
      const alpha = roughness * roughness;
      const kd = 1 - (0.04 * A + B) * (1 + 0.04 * (1 - E) / E);
      const fresnel = 0.04 + 0.96 * Math.pow(1 - dot(h, v), 5);
      const compensation = 1 + 0.04 * (1 - E) / E;
      // the Lambertian the light gives: its radiance over pi, times the cosine. A surface with no
      // specular is not one, under either model: Schlick's F90 of 1 outlives an F0 of 0
      const lambert = keyRadiance * l[2] / PI;
      const lobe = PI * ggxD(dot([0, 0, 1], h), alpha) * heightV(v[2], l[2], alpha) * fresnel;
      const ratio = shot.radiance / lambert;
      const expected = kd + lobe * compensation;
      // the legacy model against the same Lambertian: kd = 1 − F(h·v), and Smith's separated term with the analytic light's k
      const legacyShot = await brdfScene("legacy", 0xffffff, 0, roughness, row, l.map((value) => value * 6), KEY, "hemisphere", "energy-direct-legacy");
      const k = (roughness + 1) * (roughness + 1) / 8;
      const schlick = (c) => c / (c * (1 - k) + k);
      const legacy = legacyShot.radiance / lambert;
      const legacyExpected = (1 - fresnel) + PI * ggxD(dot([0, 0, 1], h), alpha) * schlick(v[2]) * schlick(l[2]) * fresnel / (4 * v[2] * l[2]);
      energyDirect.readings.push({ row, column, ratio, expected, legacy, legacyExpected, radiance: shot.radiance, lambert });
    }
    // the coat over a white Lambertian: the key light on the view axis, so the half vector is the view
    const COAT_ROUGHNESS = 1 * 0.35 + 0.04;
    const coatSplit = { readings: [] };
    for (const row of [31, 22, 8]) {
      const theta = Math.acos(row / 31);
      const eye = [6 * Math.sin(theta), 0, 6 * Math.cos(theta)];
      const withCoat = await brdfScene("energy", 0xffffff, 0, 1, row, eye, KEY, "hemisphere", "coat-on", { specular: 0, clearcoat: 1 });
      const without = await brdfScene("energy", 0xffffff, 0, 1, row, eye, KEY, "hemisphere", "coat-off", { specular: 0, clearcoat: 0 });
      const mu = Math.cos(theta);
      const fresnel = 0.04;
      const ratio = withCoat.radiance / without.radiance;
      // the Lambertian under the coat is a dielectric with no F0: Schlick's F90 of 1 still takes
      // its share, B of the table at full roughness, and the coat's lobe is read against what is left
      const kd = 1 - atlasSplit(withCoat.plan, row, 31).B;
      const lobe = PI * ggxD(mu, COAT_ROUGHNESS * COAT_ROUGHNESS) * fresnel / 4;
      const expected = (1 - fresnel) + lobe / kd;
      const legacyCoat = await brdfScene("legacy", 0xffffff, 0, 1, row, eye, KEY, "hemisphere", "coat-legacy", { specular: 0, clearcoat: 1 });
      const legacyBare = await brdfScene("legacy", 0xffffff, 0, 1, row, eye, KEY, "hemisphere", "coat-legacy-bare", { specular: 0, clearcoat: 0 });
      coatSplit.readings.push({ row, ratio, expected, legacyRatio: legacyCoat.radiance / legacyBare.radiance, bare: without.radiance });
    }
    const brdfEnergy = { furnace, energyDirect, coatSplit };
    // Parallax offset mapping: a flat emissive plane whose texture is a ramp in
    // u and v, under a constant height map. With one step and a constant height the
    // lookup moves by the tangential part of the view vector times height / facing,
    // in texture units: exact, so the measured shift must meet the closed form.
    const ramp = [];
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 64; x += 1) ramp.push(Math.round(255 * (x + 0.5) / 64), Math.round(255 * (y + 0.5) / 64), 128, 255);
    const heightScene = (scale) => {
      engine.reset(90);
      const rampId = engine.uploadTexture({ width: 64, height: 64, pixels: ramp, wrap: 0, filter: 1 }).id;
      const whiteId = engine.uploadTexture({ width: 2, height: 2, pixels: [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255], wrap: 0, filter: 1 }).id;
      const plane = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const spawned = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff });
      engine.material(spawned.lastSpawned, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.texture(spawned.lastSpawned, rampId);
      engine.heightTexture(spawned.lastSpawned, whiteId);
      engine.heightScale(spawned.lastSpawned, scale);
      engine.camera([0, 2, 3], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
    };
    const centreUv = async (scale) => {
      heightScene(scale);
      const shot = await capture(engine, backend);
      // the emissive plane shows the ramp's value to the power 2.2 (the texture decode) times 1
      return patchMean(shot, [Math.floor(width / 2), Math.floor(height / 2)]).map((channel) => toRadiance(channel) ** (1 / 2.2));
    };
    const heightFlat = await centreUv(0);
    const heightScaleValue = 0.2;
    const heightShifted = await centreUv(heightScaleValue);
    const heightView = [0, 2, 3];
    const heightSlide = [0, 0, heightView[2] * heightScaleValue / heightView[1]];
    const heightExpected = [-heightSlide[0] * 4 / 16, -heightSlide[2] * 4 / 16];
    const heightParallax = { flat: heightFlat.slice(0, 2), shifted: heightShifted.slice(0, 2), measured: [heightShifted[0] - heightFlat[0], heightShifted[1] - heightFlat[1]], expected: heightExpected };
    // Height-map normal perturbation: the same linear u-ramp as the height map
    // (dh/du = 1 on a 4x4 plane, so the surface tilts toward -x by slope
    // dh/du * heightScale / |d(world)/du| = 1 * 1 / 4 = 0.25), with the
    // camera at 45 degrees along -z so the parallax slide moves only v and
    // leaves dh/du untouched. Light from [-3, 3, 0] then beats light from
    // [3, 3, 0] by the exact Lambert ratio of the tilted normal. The ramp is
    // quantised to 8 bits, and the central difference at the centre pixel
    // (texels 31 and 32, a short step of 3 instead of 4) reads 0.878 rather
    // than 1, so the expected slope comes from the quantised ramp itself.
    const bumpRadiance = async (scale, lightX) => {
      engine.reset(90);
      const rampId = engine.uploadTexture({ width: 64, height: 64, pixels: ramp, wrap: 0, filter: 1 }).id;
      const plane = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const spawned = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xcccccc });
      engine.material(spawned.lastSpawned, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(spawned.lastSpawned, 0);
      engine.heightTexture(spawned.lastSpawned, rampId);
      engine.heightScale(spawned.lastSpawned, scale);
      engine.camera([0, 3, 3], [0, 0, 0]);
      engine.light([lightX, 3, 0], 0x606060);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const plan = engine.renderPlan();
      const shot = await capture(engine, backend);
      const centre = project(plan, [0, 0, 0]);
      return patchRadiance(shot, centre);
    };
    const bumpRampAt = (u) => {
      const position = u * 64 - 0.5;
      const index = Math.floor(position);
      const blend = position - index;
      const level = (x) => Math.round(255 * (x + 0.5) / 64) / 255;
      const low = level(Math.max(0, Math.min(63, index)));
      const high = level(Math.max(0, Math.min(63, index + 1)));
      return low * (1 - blend) + high * blend;
    };
    const bumpDhdu = (bumpRampAt(0.5 + 1 / 64) - bumpRampAt(0.5 - 1 / 64)) / (2 / 64);
    const bumpSlope = bumpDhdu / 4;
    const bumpNormal = [-bumpSlope, 1, 0];
    const bumpUnit = (v) => { const length = Math.hypot(...v); return v.map((value) => value / length); };
    const bumpDot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    const bumpN = bumpUnit(bumpNormal);
    const bumpExpected = Math.max(bumpDot(bumpN, bumpUnit([-3, 3, 0])), 0) / Math.max(bumpDot(bumpN, bumpUnit([3, 3, 0])), 0);
    const bumpFlatLeft = await bumpRadiance(0, -3);
    const bumpFlatRight = await bumpRadiance(0, 3);
    const bumpTiltLeft = await bumpRadiance(1, -3);
    const bumpTiltRight = await bumpRadiance(1, 3);
    const heightBump = {
      ratio: bumpTiltLeft / Math.max(bumpTiltRight, 1e-6),
      expected: bumpExpected,
      dhdu: bumpDhdu,
      slope: bumpSlope,
      flatRatio: bumpFlatLeft / Math.max(bumpFlatRight, 1e-6),
    };
    // Parallax occlusion mapping, a quality lever that is off by default (the two
    // readings above are taken with it off). The height map is a volume under the
    // macro surface and the ray that reads it meets the field's own surface, not
    // the map's height at the macro point.
    //   heightSearch: the same emissive ramp-textured plane seen from [0, 2, 3]
    //   under a ridge, height 1 - |v - 0.5| * 2, scale 0.8. From the macro lookup
    //   the ray runs toward -v (a quarter of its z per world unit) and sinks by
    //   its slope per world unit while the surface rises, so the hit is the root
    //   of depth(t) = height(v(t)) * scale; the reference solves it on the
    //   quantised, bilinearly filtered map, from the macro lookup the flat frame
    //   measured. One step reads the ridge's height at the macro lookup instead
    //   and has to land measurably elsewhere. A constant map reads the same with
    //   the lever on as the closed form of heightParallax.
    //   heightSelfShadow: a pit in the map (texels 6..44 at height 1, so 0.4 deep
    //   at scale 0.4) lit from [-12, 12, 0]. The floor is in its wall's shadow for
    //   depth / tan(elevation) behind the wall, as a real wall's would be. The
    //   march takes eight samples from the floor up to the macro surface's plane
    //   and the eighth sits on that plane, where nothing can occlude it, so the
    //   edge lands an eighth of the length short of the geometric one, measured
    //   from the foot of the wall (where the filtered map starts to rise).
    const parallaxUnit = (v) => { const n = Math.hypot(...v); return v.map((x) => x / n); };
    const parallaxRidgeLevel = (y) => Math.round(255 * (1 - Math.abs(y + 0.5 - 32) / 32)) / 255;
    const parallaxRidge = [];
    const parallaxConstant = [];
    const parallaxPit = [];
    for (let y = 0; y < 64; y += 1) for (let x = 0; x < 64; x += 1) {
      parallaxRidge.push(Math.round(255 * parallaxRidgeLevel(y)), 0, 0, 255);
      parallaxConstant.push(255, 0, 0, 255);
      parallaxPit.push(x >= 6 && x <= 44 ? 255 : 0, 0, 0, 255);
    }
    const parallaxLever = (on) => (backend === "webgl2" ? glRenderer : gpu).setQuality({ parallaxOcclusion: on });
    const parallaxScene = async (map, on, emissive) => {
      engine.reset(90);
      const uploaded = engine.uploadTexture({ width: 64, height: 64, pixels: map, wrap: 0, filter: 1 });
      if (uploaded.code !== 0) throw new Error(`the height map was rejected: ${uploaded.code}`);
      const plane = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const spawned = engine.spawnMesh({ meshId: plane.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff });
      engine.material(spawned.lastSpawned, { metallic: 0, roughness: 1, emissive, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.heightTexture(spawned.lastSpawned, uploaded.id);
      parallaxLever(on);
      return spawned.lastSpawned;
    };
    const parallaxLookupScene = async (map, scale, on) => {
      const id = await parallaxScene(map, on, 0.5);
      engine.texture(id, engine.uploadTexture({ width: 64, height: 64, pixels: ramp, wrap: 0, filter: 1 }).id);
      engine.heightScale(id, scale);
      engine.camera([0, 2, 3], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      return patchMean(shot, [Math.floor(width / 2), Math.floor(height / 2)]).map((channel) => toRadiance(channel) ** (1 / 2.2));
    };
    const parallaxRidgeAt = (v) => {
      const position = v * 64 - 0.5;
      const index = Math.floor(position);
      const blend = position - index;
      const at = (y) => parallaxRidgeLevel(Math.max(0, Math.min(63, y)));
      return at(index) * (1 - blend) + at(index + 1) * blend;
    };
    // the eye ray through a macro lookup: its depth grows by its slope per world unit, its v drops by a quarter of its z
    const parallaxRay = (map, flat, scale) => {
      const eye = parallaxUnit([-((flat[0] - 0.5) * 4), 2, 3 - ((flat[1] - 0.5) * 4)]);
      const travel = (height) => (scale * height) / eye[1];
      let low = 0;
      let high = travel(1);
      for (let iteration = 0; iteration < 60; iteration += 1) {
        const middle = (low + high) / 2;
        if (middle * eye[1] - map(flat[1] - (eye[2] / 4) * middle) * scale < 0) low = middle;
        else high = middle;
      }
      return { v: flat[1] - (eye[2] / 4) * (low + high) / 2, oneStep: flat[1] - (eye[2] / 4) * travel(map(flat[1])) };
    };
    const parallaxFlat = await parallaxLookupScene(parallaxConstant, 0, false);
    const parallaxScale = 0.8;
    const parallaxOff = await parallaxLookupScene(parallaxRidge, parallaxScale, false);
    const parallaxOn = await parallaxLookupScene(parallaxRidge, parallaxScale, true);
    const parallaxRayHit = parallaxRay(parallaxRidgeAt, parallaxFlat, parallaxScale);
    const parallaxConstantOff = await parallaxLookupScene(parallaxConstant, 0.2, false);
    const parallaxConstantOn = await parallaxLookupScene(parallaxConstant, 0.2, true);
    const heightSearch = {
      flat: heightFlat.slice(0, 2),
      off: parallaxOff.slice(0, 2),
      on: parallaxOn.slice(0, 2),
      expected: parallaxRayHit.v,
      oneStep: parallaxRayHit.oneStep,
      constantOff: parallaxConstantOff.slice(0, 2),
      constantOn: parallaxConstantOn.slice(0, 2),
      constantExpected: heightExpected,
    };
    const parallaxPitScale = 0.4;
    const parallaxWallFoot = 5.5 / 64;
    const parallaxPitLight = [-12, 12, 0];
    // the macro point on the plane's centre line whose lookup, at the floor's depth, lands at u
    const parallaxMacroForHit = (u) => {
      let x = (u - 0.5) * 4;
      for (let iteration = 0; iteration < 6; iteration += 1) {
        const eye = parallaxUnit([-x, 2, 3]);
        x = (u + (eye[0] / 4) * (parallaxPitScale / eye[1]) - 0.5) * 4;
      }
      return [x, 0, 0];
    };
    // the shadow's length behind the wall, in u
    const parallaxShadowLength = (point) => {
      const light = parallaxUnit([parallaxPitLight[0] - point[0], parallaxPitLight[1] - point[1], parallaxPitLight[2] - point[2]]);
      return (parallaxPitScale * Math.hypot(light[0], light[2]) / light[1]) / 4;
    };
    const parallaxPitScene = async (on) => {
      const id = await parallaxScene(parallaxPit, on, 0);
      engine.specular(id, 0);
      engine.heightScale(id, parallaxPitScale);
      engine.camera([0, 2, 3], [0, 0, 0]);
      engine.light(parallaxPitLight, 0x404040);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const plan = engine.renderPlan();
      return { plan, shot: await capture(engine, backend) };
    };
    const parallaxPitOff = await parallaxPitScene(false);
    const parallaxPitOn = await parallaxPitScene(true);
    parallaxLever(false);
    const parallaxPitRead = (frame, u) => patchRadiance(frame.shot, project(frame.plan, parallaxMacroForHit(u)));
    const parallaxShadowLengthU = parallaxShadowLength(parallaxMacroForHit(parallaxWallFoot + 0.1));
    const parallaxShadowed = parallaxWallFoot + 0.5 * parallaxShadowLengthU;
    const parallaxLit = parallaxWallFoot + 1.7 * parallaxShadowLengthU;
    const parallaxLitLevel = parallaxPitRead(parallaxPitOn, parallaxLit);
    let parallaxEdgeLow = parallaxShadowed;
    let parallaxEdgeHigh = parallaxLit;
    for (let iteration = 0; iteration < 9; iteration += 1) {
      const middle = (parallaxEdgeLow + parallaxEdgeHigh) / 2;
      if (parallaxPitRead(parallaxPitOn, middle) < 0.5 * parallaxLitLevel) parallaxEdgeLow = middle;
      else parallaxEdgeHigh = middle;
    }
    const heightSelfShadow = {
      inside: parallaxPitRead(parallaxPitOn, parallaxShadowed) / parallaxLitLevel,
      insideOff: parallaxPitRead(parallaxPitOff, parallaxShadowed) / parallaxPitRead(parallaxPitOff, parallaxLit),
      outside: parallaxLitLevel / parallaxPitRead(parallaxPitOff, parallaxLit),
      // the edge as a share of the shadow's length from the foot of the wall
      edge: ((parallaxEdgeLow + parallaxEdgeHigh) / 2 - parallaxWallFoot) / parallaxShadowLengthU,
      expected: 7 / 8,
      length: parallaxShadowLengthU * 4,
    };
    // Two-interface refraction with internal scattering, a quality lever that is off by
    // default (no earlier oracle reads a transmissive surface). Light bends into a closed
    // transmissive volume at its front surface, meets its far surface (the depth the
    // transmissive groups leave with the greater compare), bends out again, and is read
    // where the leaving ray meets the scene, marched against the scene's depth.
    //   refractionSlab: a slab two units wide and 0.5 thick (a cube scaled to a quarter
    //   in z; magenta, transmission 1, absorption 1) over a backdrop that codes its own
    //   x in red and carries a level of one half in green and blue. The slab lets 0.85 of
    //   the backdrop through and tints green by mix(1, base, 0.35) = 0.65, so green over
    //   blue is 0.65 * exp(-absorption * path). Straight on the path is the slab's own
    //   0.5 and nothing moves; one step reads the distance to the backdrop (1.5) there
    //   instead, the scene behind being what it measures. At 45 degrees the ray bends
    //   to asin(sin 45 / 1.5) inside, the path is 0.5 / cos of that, and the backdrop is
    //   seen 0.5 * (tan 45 - tan of that) = 0.2327 units nearer the camera's own side
    //   of the slab's face (toward -x, where the camera stands). Red is the backdrop's
    //   own address: the slab-less frame, read at the face
    //   and half a unit aside, calibrates it to world x.
    //   refractionScatter: the same slab grey (0xbfbfbf; the shader's base is that to
    //   the power 2.2), white ambient and the key light off. What the medium stops,
    //   1 - T, leaves as in-scattered light in proportion to the material's scatter: the
    //   slope of the radiance against scatter is 0.85 * (1 - T) * base * the hemisphere
    //   term the shader gives a normal that faces the camera, and zero with the lever off.
    //   A saturated base absorbs what it would scatter (1 - T is nonzero only where the
    //   base is small), which is why this one is grey.
    const glassCode = [];
    for (let y = 0; y < 4; y += 1) for (let x = 0; x < 256; x += 1) glassCode.push(x, 128, 128, 255);
    const glassChannels = (pixels, at) => {
      const sum = [0, 0, 0];
      let count = 0;
      for (let y = at[1] - 2; y < at[1] + 2; y += 1) {
        for (let x = at[0] - 2; x < at[0] + 2; x += 1) {
          const base = (y * width + x) * 4;
          for (let channel = 0; channel < 3; channel += 1) sum[channel] += toRadiance(pixels[base + channel]);
          count += 1;
        }
      }
      return sum.map((value) => value / count);
    };
    const glassSmooth = (low, high, value) => { const t = Math.min(Math.max((value - low) / (high - low), 0), 1); return t * t * (3 - 2 * t); };
    // the hemisphere term the shader gives a normal that faces the camera, white ambient of one
    const glassHemisphere = () => { const sky = 0.6 + 0.8 * glassSmooth(-0.15, 0.65, 0); return 0.32 + (sky - 0.32) * glassSmooth(-0.35, 0.05, 0); };
    const glassLever = (on) => (backend === "webgl2" ? glRenderer : gpu).setQuality({ refraction: on });
    const glassScene = async ({ camera, target, slab, on, ambient = 0, scatter = 0, colour = 0xff00ff, eta = 1.5 }) => {
      engine.reset(90);
      const uploaded = engine.uploadTexture({ width: 256, height: 4, pixels: glassCode, wrap: 0, filter: 1 });
      if (uploaded.code !== 0) throw new Error(`the backdrop was rejected: ${uploaded.code}`);
      const backdrop = engine.spawnMesh({ meshId: engine.buildMesh({ kind: "plane", width: 6, depth: 6 }).id, position: [0.5, 0, -1.25], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color: 0 }).lastSpawned;
      engine.material(backdrop, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.emissiveTexture(backdrop, uploaded.id);
      if (slab) {
        const glass = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 0.25], color: colour }).lastSpawned;
        engine.material(glass, { metallic: 0, roughness: 0.2, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0, scatter });
        engine.transmission(glass, 1);
        if (eta !== 1.5) engine.ior(glass, eta);
        engine.absorption(glass, 1);
        engine.specular(glass, 0);
      }
      engine.camera(camera, target);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: ambient });
      glassLever(on);
      const plan = engine.renderPlan();
      return { plan, shot: await capture(engine, backend) };
    };
    const glassFace = [0, 0, 0.25];
    const glassBend = Math.asin(Math.SQRT1_2 / 1.5);
    const refractionSlab = {};
    for (const [name, camera, length, shift] of [
      ["straight", [0, 0, 4.25], 0.5, 0],
      ["oblique", [-4 * Math.SQRT1_2, 0, 0.25 + 4 * Math.SQRT1_2], 0.5 / Math.cos(glassBend), -0.5 * (1 - Math.tan(glassBend))],
    ]) {
      const bare = await glassScene({ camera, target: glassFace, slab: false, on: false });
      const here = glassChannels(bare.shot, project(bare.plan, glassFace));
      const aside = glassChannels(bare.shot, project(bare.plan, [1, 0, -1.25]));
      const slope = -0.5 / (aside[0] - here[0]);
      const read = async (on) => {
        const frame = await glassScene({ camera, target: glassFace, slab: true, on });
        const rgb = glassChannels(frame.shot, project(frame.plan, glassFace));
        // the slab lets 0.85 of the backdrop through
        return { shift: (rgb[0] / 0.85 - here[0]) * slope, green: rgb[1] / Math.max(rgb[2], 1e-6) };
      };
      refractionSlab[name] = { off: await read(false), on: await read(true), shiftExpected: shift, greenExpected: 0.65 * Math.exp(-length) };
    }
    // the same oblique slab at two other refractive indices: the bend, the path
    // and the backdrop's apparent shift all follow asin(sin 45 / eta)
    const refractionIor = {};
    for (const eta of [1.25, 2.5]) {
      const bend = Math.asin(Math.SQRT1_2 / eta);
      const length = 0.5 / Math.cos(bend);
      const camera = [-4 * Math.SQRT1_2, 0, 0.25 + 4 * Math.SQRT1_2];
      const bare = await glassScene({ camera, target: glassFace, slab: false, on: false, eta });
      const here = glassChannels(bare.shot, project(bare.plan, glassFace));
      const aside = glassChannels(bare.shot, project(bare.plan, [1, 0, -1.25]));
      const slope = -0.5 / (aside[0] - here[0]);
      const frame = await glassScene({ camera, target: glassFace, slab: true, on: true, eta });
      const rgb = glassChannels(frame.shot, project(frame.plan, glassFace));
      refractionIor[eta] = {
        shift: (rgb[0] / 0.85 - here[0]) * slope,
        shiftExpected: -0.5 * (1 - Math.tan(bend)),
        green: rgb[1] / Math.max(rgb[2], 1e-6),
        greenExpected: 0.65 * Math.exp(-length),
      };
    }
    const glassRead = async (on, scatter) => {
      const frame = await glassScene({ camera: [0, 0, 4.25], target: glassFace, slab: true, on, ambient: 1, scatter, colour: 0xbfbfbf });
      return glassChannels(frame.shot, project(frame.plan, glassFace));
    };
    const glassPlain = await glassRead(true, 0);
    const glassMilk = await glassRead(true, 1);
    const glassLegacyPlain = await glassRead(false, 0);
    const glassLegacyMilk = await glassRead(false, 1);
    glassLever(false);
    const glassBase = (191 / 255) ** 2.2;
    const refractionScatter = {
      slopeOn: [glassMilk[0] - glassPlain[0], glassMilk[1] - glassPlain[1], glassMilk[2] - glassPlain[2]],
      slopeOff: glassLegacyMilk[1] - glassLegacyPlain[1],
      expected: 0.85 * (1 - Math.exp(-0.5 * (1 - glassBase))) * glassBase * glassHemisphere(),
    };
    // A frame may take nothing from the frame before it, and a renderer's first frame of a
    // scene is where everything that is made once shows: the scene probe, the far depth of
    // a transmissive body, the reflection's targets and their filters. Until 5.6d WebGL2
    // drew the far depth after the reflection passes while the overlay's copy of a
    // refractive draw read it before that, so it had the scene's depth on a renderer's
    // first frame and the frame before's far surface afterwards: lens, gallery and atrium
    // opened on a picture that differed from every later one.
    //   firstFrame: three scenes, each built afresh and drawn twice on a renderer that
    //   never drew before (a second device on WebGPU). The straight-on slab of
    //   refractionSlab without reflections reads the slab's own path on its first frame
    //   as the closed form has it (refractionSlab reads the steady frame of a renderer
    //   with a past; this reads a renderer's first). Then the slab stands on a mirror
    //   floor, seen from above so that the floor shows it: the floor's reflection is
    //   traced in the overlay, which holds the overlay's own copy of the slab, so a copy
    //   refracted against the wrong far surface shows in the floor and that frame differs
    //   from the next (a slab nothing reflects hides it: this oracle passed on a build
    //   with the far depth drawn last until the floor was added). The floor scene has no
    //   closed form, so its two frames only have to be one picture; and the same with the
    //   scene probe on, which is drawn on a scene's first frame only.
    const firstFrame = {};
    for (const side of ["webgl2", "webgpu"]) {
      const field = runtime.create_agent_field(engineBytes);
      let fresh;
      let target = null;
      let read;
      if (side === "webgl2") {
        fresh = runtime.create_webgl2_renderer(document.createElement("canvas"));
        field.setRenderer(fresh);
        const context = fresh.gl;
        read = async () => {
          const freshWidth = context.drawingBufferWidth;
          const freshHeight = context.drawingBufferHeight;
          const raw = new Uint8Array(freshWidth * freshHeight * 4);
          context.readPixels(0, 0, freshWidth, freshHeight, context.RGBA, context.UNSIGNED_BYTE, raw);
          const pixels = new Uint8Array(freshWidth * freshHeight * 4);
          for (let row = 0; row < freshHeight; row += 1) pixels.set(raw.subarray((freshHeight - 1 - row) * freshWidth * 4, (freshHeight - row) * freshWidth * 4), row * freshWidth * 4);
          return pixels;
        };
      } else {
        const canvas = { width: 0, height: 0, clientWidth: 768, clientHeight: 480, addEventListener() {} };
        let configuration = null;
        const context = {
          configure(descriptor) { configuration = descriptor; },
          getCurrentTexture() {
            if (!target) {
              target = configuration.device.createTexture({
                size: [canvas.width, canvas.height],
                format: configuration.format,
                usage: (configuration.usage ?? 0) | GPUTextureUsage.COPY_SRC,
              });
            }
            return target;
          },
          getCanvas() { return canvas; },
        };
        canvas.getContext = (kind) => (kind === "webgpu" ? context : null);
        fresh = await runtime.create_webgpu_renderer(canvas);
        if (!fresh) throw new Error("requestAdapter() returned null for the first frame's own device");
        field.setRenderer(fresh);
        read = async () => {
          await fresh.device.queue.onSubmittedWorkDone();
          const freshWidth = canvas.width;
          const freshHeight = canvas.height;
          const rowBytes = 256 * Math.ceil(freshWidth * 4 / 256);
          const buffer = fresh.device.createBuffer({ size: rowBytes * freshHeight, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ });
          const encoder = fresh.device.createCommandEncoder();
          encoder.copyTextureToBuffer({ texture: target }, { buffer, bytesPerRow: rowBytes }, [freshWidth, freshHeight]);
          fresh.device.queue.submit([encoder.finish()]);
          await fresh.device.queue.onSubmittedWorkDone();
          await buffer.mapAsync(GPUMapMode.READ);
          const raw = new Uint8Array(buffer.getMappedRange());
          const swapRedBlue = String(configuration.format).startsWith("bgra");
          const pixels = new Uint8Array(freshWidth * freshHeight * 4);
          for (let pixel = 0; pixel * 4 < pixels.length; pixel += 1) {
            const source = Math.floor(pixel / freshWidth) * rowBytes + (pixel % freshWidth) * 4;
            pixels[pixel * 4] = raw[source + (swapRedBlue ? 2 : 0)];
            pixels[pixel * 4 + 1] = raw[source + 1];
            pixels[pixel * 4 + 2] = raw[source + (swapRedBlue ? 0 : 2)];
            pixels[pixel * 4 + 3] = 255;
          }
          return pixels;
        };
      }
      const drawPair = async ({ floor, indirect }) => {
        field.reset(90);
        const uploaded = field.uploadTexture({ width: 256, height: 4, pixels: glassCode, wrap: 0, filter: 1 });
        if (uploaded.code !== 0) throw new Error(`the backdrop was rejected: ${uploaded.code}`);
        const backdrop = field.spawnMesh({ meshId: field.buildMesh({ kind: "plane", width: 6, depth: 6 }).id, position: [0.5, 0, -1.25], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color: 0 }).lastSpawned;
        field.material(backdrop, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
        field.emissiveTexture(backdrop, uploaded.id);
        const slab = field.spawn({ shape: "cube", position: [0, 0, 0], scale: [1, 1, 0.25], color: 0xff00ff }).lastSpawned;
        field.material(slab, { metallic: 0, roughness: 0.2, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
        field.transmission(slab, 1);
        field.absorption(slab, 1);
        field.specular(slab, 0);
        let camera;
        let aim;
        let environment;
        if (floor) {
          // a mirror under the slab (its bottom face is at y = -1), lit and seen from above
          const mirror = field.spawnMesh({ meshId: field.buildMesh({ kind: "plane", width: 6, depth: 6 }).id, position: [0, -1, 1], rotation: [0, 0, 0], scale: [1, 1, 1], color: 0x808080 }).lastSpawned;
          field.material(mirror, { metallic: 0.3, roughness: 0.05, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
          camera = [0.9, 1.4, 4.25];
          aim = [0, -0.35, 0];
          field.light([2, 6, 4], 0xffffff);
          environment = { exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.6, ssrStrength: 1 };
        } else {
          camera = [0, 0, 4.25];
          aim = glassFace;
          field.light([0, 4, 0], 0x000000);
          environment = { exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0, ssrStrength: 0 };
        }
        field.camera(camera, aim);
        field.environment(environment);
        fresh.setQuality({ refraction: true, ssr: floor, sceneIndirect: indirect, parallaxOcclusion: true, antialias: true, ssrDenoise: true, aoBilateral: true });
        const frames = [];
        let plan = null;
        for (let index = 0; index < 2; index += 1) {
          plan = field.renderPlan();
          target = null;
          fresh.render(plan, runtime.build_render_graph(plan));
          frames.push(await read());
        }
        let apart = 0;
        let level = 0;
        for (let pixel = 0; pixel * 4 < frames[0].length; pixel += 1) {
          let worst = 0;
          for (let channel = 0; channel < 3; channel += 1) worst = Math.max(worst, Math.abs(frames[0][pixel * 4 + channel] - frames[1][pixel * 4 + channel]));
          if (worst > 0) apart += 1;
          level = Math.max(level, worst);
        }
        const rgb = glassChannels(frames[0], project(plan, aim));
        return { apart, level, green: rgb[1] / Math.max(rgb[2], 1e-6) };
      };
      const plain = await drawPair({ floor: false, indirect: false });
      const reflected = await drawPair({ floor: true, indirect: false });
      const probed = await drawPair({ floor: true, indirect: true });
      firstFrame[side] = { green: plain.green, apart: plain.apart, reflectedApart: reflected.apart, probedApart: probed.apart, level: Math.max(plain.level, reflected.level, probed.level) };
      if (side === "webgpu") fresh.device.destroy();
    }
    // Indirect light from the scene itself, a quality lever that is off by default: a
    // six-face probe integrated into a 17x32 direction table (16 cosine-weighted taps per
    // cell, indexed by world azimuth and height) replaces the diffuse ambient where geometry
    // is seen. The closed form uses the table's own cell frames and an analytic ray test,
    // knowing nothing of how the probe is drawn.
    //   sceneIndirectRoom: a closed cube of six equally glowing slabs (level 0.5) with no
    //   other light and ambient 0. Every direction sees the room, so a white matte card
    //   (specular 0, roughness 1 -> fenv 0) reads 0.5 * 0.65 = 0.325 (minus the tiny solid
    //   angle the card itself blacks out, zero here), and 0 with the lever off.
    //   sceneIndirectFaces: red ceiling, blue floor, dark walls. A card facing up reads
    //   only the red share from its table cells; facing down, only the blue share.
    //   sceneIndirectCentre: a red glowing cube centred in the frame over a dark floor,
    //   with a reader card facing -z. The visible union box's centre lies inside the cube,
    //   so the probe moves back to the camera and sees only the cube's small solid angle
    //   from there (~0.0406) rather than its interior walls (~0.325).
    const indirectLever = (on) => (backend === "webgl2" ? glRenderer : gpu).setQuality({ sceneIndirect: on });
    const indirectUnit = (vector) => {
      const length = Math.hypot(vector[0], vector[1], vector[2]);
      return [vector[0] / length, vector[1] / length, vector[2] / length];
    };
    const indirectLookup = (normal) => {
      const twoPi = 2 * Math.PI;
      const phi = Math.hypot(normal[0], normal[2]) > 1e-4 ? Math.atan2(normal[2], normal[0]) : 0;
      const u = (16 * (phi + Math.PI) / twoPi + 0.5) / 17;
      const v = normal[1] * 0.5 + 0.5;
      const su = u * 17 - 0.5;
      const sv = v * 32 - 0.5;
      const cells = [];
      for (const [j, wv] of [[Math.floor(sv), 1 - (sv - Math.floor(sv))], [Math.floor(sv) + 1, sv - Math.floor(sv)]]) {
        for (const [i, wu] of [[Math.floor(su), 1 - (su - Math.floor(su))], [Math.floor(su) + 1, su - Math.floor(su)]]) {
          if (wv <= 0 || wu <= 0) continue;
          cells.push({ column: Math.min(Math.max(i, 0), 16), row: Math.min(Math.max(j, 0), 31), weight: wv * wu });
        }
      }
      return cells;
    };
    const indirectReading = (normal, seen) => {
      const twoPi = 2 * Math.PI;
      const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
      const sum = [0, 0, 0];
      for (const cell of indirectLookup(normal)) {
        const y = 2 * (cell.row + 0.5) / 32 - 1;
        const around = Math.sqrt(Math.max(1 - y * y, 0));
        const azimuth = cell.column * twoPi / 16 - Math.PI;
        const n = [around * Math.cos(azimuth), y, around * Math.sin(azimuth)];
        const reference = Math.abs(n[1]) > 0.9 ? [1, 0, 0] : [0, 1, 0];
        const tangent = indirectUnit(cross(reference, n));
        const bitangent = cross(n, tangent);
        const cellSum = [0, 0, 0];
        for (let tap = 0; tap < 16; tap += 1) {
          const cosine = Math.sqrt((tap + 0.5) / 16);
          const sine = Math.sqrt(1 - cosine * cosine);
          const angle = tap * 2.39996323;
          const direction = [
            tangent[0] * sine * Math.cos(angle) + bitangent[0] * sine * Math.sin(angle) + n[0] * cosine,
            tangent[1] * sine * Math.cos(angle) + bitangent[1] * sine * Math.sin(angle) + n[1] * cosine,
            tangent[2] * sine * Math.cos(angle) + bitangent[2] * sine * Math.sin(angle) + n[2] * cosine,
          ];
          const radiance = seen(direction);
          if (radiance) for (let channel = 0; channel < 3; channel += 1) cellSum[channel] += radiance[channel];
        }
        for (let channel = 0; channel < 3; channel += 1) sum[channel] += cell.weight * cellSum[channel] / 16;
      }
      return sum.map((value) => value * 0.65);
    };
    const indirectRayBox = (origin, direction, low, high) => {
      let near = 0;
      let far = Infinity;
      for (let axis = 0; axis < 3; axis += 1) {
        if (Math.abs(direction[axis]) < 1e-9) {
          if (origin[axis] < low[axis] || origin[axis] > high[axis]) return null;
          continue;
        }
        let a = (low[axis] - origin[axis]) / direction[axis];
        let b = (high[axis] - origin[axis]) / direction[axis];
        if (a > b) [a, b] = [b, a];
        near = Math.max(near, a);
        far = Math.min(far, b);
        if (near > far) return null;
      }
      return near;
    };
    const indirectLevel = 0.5;
    const indirectPlaneId = engine.buildMesh({ kind: "plane", width: 1, depth: 1 }).id;
    const indirectReader = (position, rotation, scale) => {
      const id = engine.spawnMesh({ meshId: indirectPlaneId, position, rotation, scale: [scale, scale, scale], color: 0xffffff }).lastSpawned;
      engine.material(id, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(id, 0);
      return id;
    };
    const indirectRoomScene = async ({ faces, card, camera, target, on, halfHeight = 1 }) => {
      engine.reset(90);
      const slab = (position, scale, face) => {
        const id = engine.spawn({ shape: "cube", position, scale, color: face.colour }).lastSpawned;
        engine.material(id, { metallic: 0, roughness: 1, emissive: face.level / 2, pattern: 0, patternScale: 1, clearcoat: 0 });
        engine.specular(id, 0);
      };
      slab([0, halfHeight + 0.025, 0], [1.05, 0.025, 1.05], faces.top);
      slab([0, -(halfHeight + 0.025), 0], [1.05, 0.025, 1.05], faces.bottom);
      slab([1.025, 0, 0], [0.025, halfHeight + 0.05, 1.05], faces.side);
      slab([-1.025, 0, 0], [0.025, halfHeight + 0.05, 1.05], faces.side);
      slab([0, 0, 1.025], [1.05, halfHeight + 0.05, 0.025], faces.side);
      slab([0, 0, -1.025], [1.05, halfHeight + 0.05, 0.025], faces.side);
      indirectReader(card.position, card.rotation, card.scale);
      engine.camera(camera, target);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      indirectLever(on);
      const plan = engine.renderPlan();
      return { plan, shot: await capture(engine, backend) };
    };
    const indirectRoomSeen = (radianceOfFace, extra, halfHeight = 1) => (direction) => {
      if (extra) { const hit = extra(direction); if (hit) return hit; }
      const ax = Math.abs(direction[0]);
      const ay = Math.abs(direction[1]) / halfHeight;
      const az = Math.abs(direction[2]);
      const axis = ax > ay ? (ax > az ? 0 : 2) : (ay > az ? 1 : 2);
      return radianceOfFace(axis, direction[axis] > 0 ? 1 : -1);
    };
    const roomCard = { position: [0, 0, 0.9], rotation: [Math.PI / 2, 0, 0], scale: 0.12 };
    const roomCamera = [0, 0, 0.97];
    const roomLit = { level: indirectLevel, colour: 0xffffff };
    const roomOff = await indirectRoomScene({ faces: { top: roomLit, bottom: roomLit, side: roomLit }, card: roomCard, camera: roomCamera, target: roomCard.position, on: false });
    const roomOn = await indirectRoomScene({ faces: { top: roomLit, bottom: roomLit, side: roomLit }, card: roomCard, camera: roomCamera, target: roomCard.position, on: true });
    const sceneIndirectRoom = {
      off: glassChannels(roomOff.shot, project(roomOff.plan, roomCard.position)),
      on: glassChannels(roomOn.shot, project(roomOn.plan, roomCard.position)),
      expected: indirectReading([0, 0, 1], indirectRoomSeen(() => [indirectLevel, indirectLevel, indirectLevel], (direction) => {
        if (direction[2] <= 1e-6) return null;
        const t = 0.9 / direction[2];
        return Math.abs(t * direction[0]) < 0.12 && Math.abs(t * direction[1]) < 0.12 ? [0, 0, 0] : null;
      })),
    };
    // half-height 1.5 puts the ceiling/wall seam at |y|/max(|x|,|z|) = 1.5, well clear of every
    // one of the pole cell's sixteen taps (nearest are 1.16 and 1.80, >14 probe texels away)
    const facesConfig = { top: { level: indirectLevel, colour: 0xff0000 }, bottom: { level: indirectLevel, colour: 0x0000ff }, side: { level: 0, colour: 0xffffff } };
    const facesRadiance = (axis, sign) => (axis === 1 && sign > 0 ? [indirectLevel, 0, 0] : axis === 1 ? [0, 0, indirectLevel] : [0, 0, 0]);
    const sceneIndirectFaces = {};
    for (const [name, rotation, normal, camera] of [
      ["up", [0, 0, 0], [0, 1, 0], [0, 0.8, 0.92]],
      ["down", [Math.PI, 0, 0], [0, -1, 0], [0, -0.8, 0.92]],
    ]) {
      const card = { position: [0, 0, 0.7], rotation, scale: 0.25 };
      const frame = await indirectRoomScene({ faces: facesConfig, card, camera, target: card.position, on: true, halfHeight: 1.5 });
      sceneIndirectFaces[name] = {
        on: glassChannels(frame.shot, project(frame.plan, card.position)),
        expected: indirectReading(normal, indirectRoomSeen(facesRadiance, null, 1.5)),
      };
    }
    const centreScene = async (on) => {
      engine.reset(90);
      const cube = engine.spawn({ shape: "cube", position: [0, 0, 0], scale: [0.5, 0.5, 0.5], color: 0xff0000 }).lastSpawned;
      engine.material(cube, { metallic: 0, roughness: 1, emissive: indirectLevel / 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(cube, 0);
      const floor = engine.spawn({ shape: "cube", position: [0, -0.65, 0], scale: [2, 0.05, 2], color: 0xffffff }).lastSpawned;
      engine.material(floor, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(floor, 0);
      indirectReader([0.3, 0, 1.0], [-Math.PI / 2, 0, 0], 0.1);
      engine.camera([0, 0, 2], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      indirectLever(on);
      const plan = engine.renderPlan();
      return { plan, shot: await capture(engine, backend) };
    };
    const centreOff = await centreScene(false);
    const centreOn = await centreScene(true);
    indirectLever(false);
    const sceneIndirectCentre = {
      off: glassChannels(centreOff.shot, project(centreOff.plan, [0.3, 0, 1.0])),
      on: glassChannels(centreOn.shot, project(centreOn.plan, [0.3, 0, 1.0])),
      expected: indirectReading([0, 0, -1], (direction) => {
        const hit = indirectRayBox([0, 0, 2], direction, [-0.5, -0.5, -0.5], [0.5, 0.5, 0.5]);
        return hit !== null && hit > 1e-6 ? [indirectLevel, 0, 0] : null;
      }),
    };
    //   sceneIndirectRound: the closed room again, its six slabs taken dark from tick 18 of
    //   every twelve by tracks, on a round of six. The slabs shimmer by a thousandth on the
    //   way, so the scene is new every tick: a scene nothing moves in draws no face at all,
    //   and when it changes the faces whose turns passed are drawn by that one frame. A jump
    //   to a tick draws the six faces from that tick, as a stride of one does; by playback the
    //   light leaves one face a tick, so the card reads the lit level through tick 17 and the
    //   dark one from tick 23, in six falling steps, and climbs back in six from tick 24. The
    //   stride of one reads the dark level at tick 18 already
    const roundSlabs = () => {
      engine.reset(90);
      const ids = [];
      const slab = (position, scale) => {
        const id = engine.spawn({ shape: "cube", position, scale, color: 0xffffff }).lastSpawned;
        engine.material(id, { metallic: 0, roughness: 1, emissive: indirectLevel / 2, pattern: 0, patternScale: 1, clearcoat: 0 });
        engine.specular(id, 0);
        ids.push(id);
      };
      slab([0, 1.025, 0], [1.05, 0.025, 1.05]);
      slab([0, -1.025, 0], [1.05, 0.025, 1.05]);
      slab([1.025, 0, 0], [0.025, 1.05, 1.05]);
      slab([-1.025, 0, 0], [0.025, 1.05, 1.05]);
      slab([0, 0, 1.025], [1.05, 1.05, 0.025]);
      slab([0, 0, -1.025], [1.05, 1.05, 0.025]);
      const lit = indirectLevel / 2;
      const shimmer = [lit, lit - 0.001, lit, lit - 0.001, lit, lit - 0.001, 0.001, 0, 0.001, 0, 0.001, 0];
      ids.forEach((id, index) => engine.track({ id: index + 1, target: id, property: "emissive", kind: "keys", mode: "loop", length: 12, keys: shimmer.map((level, tick) => [tick, level, 0, 0]) }));
      indirectReader(roomCard.position, roomCard.rotation, roomCard.scale);
      engine.camera(roomCamera, roomCard.position);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
    };
    const roundRead = async (stride, ticks) => {
      (backend === "webgl2" ? glRenderer : gpu).setQuality({ sceneIndirect: true, sceneIndirectStride: stride });
      const readings = [];
      for (const tick of ticks) {
        engine.renderAt(tick);
        const shot = await capture(engine, backend);
        readings.push(glassChannels(shot, project(engine.renderPlan(), roomCard.position))[0]);
      }
      return readings;
    };
    roundSlabs();
    const [roundOff, roundOn] = await roundRead(1, [6, 12]);
    // the stride moved, so every face is due: all six are drawn from tick 12, then one a tick
    const [roundJump] = await roundRead(6, [12]);
    const roundPlay = await roundRead(6, [13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]);
    roundSlabs();
    const [roundControl] = await roundRead(1, [18]);
    indirectLever(false);
    const sceneIndirectRound = { off: roundOff, on: roundOn, jump: roundJump, hold: roundPlay[4], fall: roundPlay.slice(5, 11), rise: roundPlay.slice(11, 17), control: roundControl };
    // Built-in orb silhouette roundness: a unit orb at the origin viewed from z = 3 projects
    // to an exact circle of pixel radius (height / 2) * focal / sqrt(3^2 - 1). A 20-face
    // icosahedron deviates by >12% across angles; a level-2 subdivided icosphere stays within 2%.
    engine.reset(91);
    const roundOrb = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
    engine.material(roundOrb, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0, 3], [0, 0, 0]);
    engine.light([0, 4, 0], 0x000000);
    engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
    const roundPlan = engine.renderPlan();
    const roundShot = await capture(engine, backend);
    const roundExpected = (height / 2) * roundPlan.camera.focal / Math.sqrt(8);
    const roundRadii = [];
    for (let step = 0; step < 24; step += 1) {
      const angle = step * Math.PI / 12;
      const dx = Math.cos(angle);
      const dy = Math.sin(angle);
      let lastLit = 0;
      for (let r = 10; r <= 180; r += 0.5) {
        const px = Math.floor(width / 2 + dx * r);
        const py = Math.floor(height / 2 + dy * r);
        const lum = roundShot[(py * width + px) * 4];
        if (lum > 128) lastLit = r;
        else if (r > lastLit + 4) break;
      }
      roundRadii.push(lastLit + 0.25);
    }
    const orbRoundness = {
      expected: roundExpected,
      min: Math.min(...roundRadii),
      max: Math.max(...roundRadii),
      maxRelError: Math.max(...roundRadii.map((r) => Math.abs(r - roundExpected) / roundExpected)),
      ratio: Math.max(...roundRadii) / Math.min(...roundRadii),
    };
    // A subdivided ball: the 32x16 sphere cage subdivided once (2882 places, the
    // copies its uv seam splits stored beside them) is convex, so its outline is
    // the convex hull of its projected places. The 24 azimuths are read the way
    // the orb's are, each against the hull's crossing on its ray. The normals
    // come out of the subdivision summed outward, so the patch above the centre
    // takes about twice the radiance from a light above the camera as from one
    // below (n.l 0.906 against 0.423 for a normal 20 degrees up); the same
    // places with their normals negated, which is how the subdivision wrote
    // them until 2026-12-13, take neither.
    engine.reset(93);
    const ballCage = engine.buildMesh({ kind: "sphere", radius: 1, segments: 32, rings: 16 });
    const ballMesh = engine.subdivide({ meshId: ballCage.id, levels: 1 });
    const ballBody = engine.spawnMesh({ meshId: ballMesh.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
    engine.material(ballBody, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
    engine.camera([0, 0, 3], [0, 0, 0]);
    engine.light([0, 4, 0], 0x000000);
    engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
    const ballPlan = engine.renderPlan();
    const ballShot = await capture(engine, backend);
    const ballView = new DataView(engine.exports.memory.buffer, engine.exports.mesh_address(), engine.exports.mesh_read(ballMesh.id));
    const projected = [];
    for (let vertex = 0; vertex < ballView.getUint32(0, true); vertex += 1) {
      const base = 32 + vertex * 32;
      projected.push(project(ballPlan, [ballView.getFloat32(base, true), ballView.getFloat32(base + 4, true), ballView.getFloat32(base + 8, true)]));
    }
    // the monotone chain over the distinct projected places
    const distinct = [...new Map(projected.map((at) => [at.join(","), at])).values()].sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const turn = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
    const chain = (points) => {
      const side = [];
      for (const p of points) {
        while (side.length >= 2 && turn(side[side.length - 2], side[side.length - 1], p) <= 0) side.pop();
        side.push(p);
      }
      side.pop();
      return side;
    };
    const outline = chain(distinct).concat(chain(distinct.slice().reverse()));
    const middle = [width / 2, height / 2];
    const hullRadius = (dx, dy) => {
      let best = 0;
      for (let i = 0; i < outline.length; i += 1) {
        const a = outline[i];
        const b = outline[(i + 1) % outline.length];
        const ex = b[0] - a[0];
        const ey = b[1] - a[1];
        const den = dx * ey - dy * ex;
        if (Math.abs(den) < 1e-9) continue;
        const t = ((a[0] - middle[0]) * ey - (a[1] - middle[1]) * ex) / den;
        const s = ((a[0] - middle[0]) * dy - (a[1] - middle[1]) * dx) / den;
        if (t > 0 && s >= 0 && s <= 1 && t > best) best = t;
      }
      return best;
    };
    const ballRadii = [];
    const ballExpected = [];
    for (let step = 0; step < 24; step += 1) {
      const angle = step * Math.PI / 12;
      const dx = Math.cos(angle);
      const dy = Math.sin(angle);
      let lastLit = 0;
      for (let r = 10; r <= 180; r += 0.25) {
        const px = Math.floor(middle[0] + dx * r);
        const py = Math.floor(middle[1] + dy * r);
        if (ballShot[(py * width + px) * 4] > 128) lastLit = r;
        else if (r > lastLit + 4) break;
      }
      ballRadii.push(lastLit + 0.125);
      ballExpected.push(hullRadius(dx, dy));
    }
    engine.material(ballBody, { emissive: 0 });
    const ballLit = async (y) => {
      // a quarter-bright light keeps the lit patch off the readback's ceiling
      engine.light([0, y, 4], 0x404040);
      const lit = await capture(engine, backend);
      return [patchRadiance(lit, [Math.floor(middle[0]), Math.floor(middle[1]) - 40]), patchRadiance(lit, [Math.floor(middle[0]), Math.floor(middle[1]) + 40])];
    };
    const litAbove = await ballLit(4);
    const litBelow = await ballLit(-4);
    const toward = litAbove[0] + litBelow[1];
    const away = litAbove[1] + litBelow[0];
    // the control: the same places and triangles with the normals negated, the
    // way the subdivision used to write them, light neither patch from either side
    engine.delete(ballBody);
    const stored = ballView.getUint32(0, true);
    const inwardVertices = new Float32Array(stored * 8);
    for (let vertex = 0; vertex < stored; vertex += 1) {
      for (let component = 0; component < 8; component += 1) {
        const value = ballView.getFloat32(32 + (vertex * 8 + component) * 4, true);
        inwardVertices[vertex * 8 + component] = component >= 3 && component <= 5 ? -value : value;
      }
    }
    const inwardIndices = new Uint32Array(ballView.getUint32(4, true));
    for (let index = 0; index < inwardIndices.length; index += 1) inwardIndices[index] = ballView.getUint32(32 + stored * 32 + index * 4, true);
    const inwardMesh = engine.uploadMesh(inwardVertices, inwardIndices);
    const inwardBody = engine.spawnMesh({ meshId: inwardMesh.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
    engine.material(inwardBody, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
    const inwardAbove = await ballLit(4);
    const inwardBelow = await ballLit(-4);
    const inward = [inwardAbove[0] + inwardBelow[1], inwardAbove[1] + inwardBelow[0]];
    const subdivBall = {
      code: ballMesh.code,
      stored: ballMesh.vertexCount,
      places: outline.length > 0 ? new Set(projected.map((at) => at.join(","))).size : 0,
      min: Math.min(...ballRadii),
      max: Math.max(...ballRadii),
      expected: ballExpected.reduce((sum, value) => sum + value, 0) / ballExpected.length,
      maxError: Math.max(...ballRadii.map((radius, i) => Math.abs(radius - ballExpected[i]))),
      toward,
      away,
      inward: Math.max(...inward),
    };
    subdivBall.lightRatio = Math.max(toward, away) / Math.max(Math.min(toward, away), 1e-9);
    // Grazing-angle shell attenuation with outward-normal front-hemisphere culling:
    // a unit white glowing orb (emissive 0.5 -> radiance 1.0, opacity 0.5, additive) viewed
    // from z = 3 over the default background (subtracted using a corner pixel). For each
    // sampled integer pixel centre, exact mu = sqrt(1 - (3 * sin alpha)^2) gives the closed form:
    //   plain (0,0): no back-hemisphere cull -> front + back layers add to 2 * 0.5 = 1.0 at centre
    //   edge (2,0): front-hemisphere only -> centre 0.500 (1x), falls as 0.5 * mu^2 toward the limb
    //   rim (0,2): centre 0.000, rises as 0.5 * (1 - mu)^2 toward the limb
    //   limb (1,1): peak-normalised 0.5 * 4 * mu * (1 - mu) -> centre 0, peak 0.500 at mu=0.5, falls near limb
    // A transparent surface writes no depth, so the outline shell would show
    // through it; the mask pass draws the object's own depth into a texture the
    // outline fragment tests, which keeps the shell outside the silhouette only.
    const transparentOutlineProbe = async (mode, opacity = 0.5, withOpacity = true) => {
      engine.reset(103);
      const target = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], color: 0x000000 }).lastSpawned;
      engine.material(target, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      if (withOpacity) {
        engine.opacity(target, opacity);
        engine.opacityMode(target, mode);
      }
      engine.outline(target, { width: 6, color: 0xffffff });
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 10, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, skyBackground: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      const centre = [Math.floor(plan.width / 2), Math.floor(plan.height / 2)];
      const radius = plan.camera.focal * plan.height / 2 / Math.sqrt(6 * 6 - 1);
      const lit = [];
      for (let x = Math.floor(centre[0] - radius - 20); x < Math.ceil(centre[0] + radius + 20); x += 1) {
        const base = (centre[1] * plan.width + x) * 4;
        if (Math.max(shot[base], shot[base + 1], shot[base + 2]) > 128) lit.push(x);
      }
      return {
        background: patchRadiance(shot, [8, centre[1]]),
        centre: patchRadiance(shot, centre),
        ring: patchRadiance(shot, [centre[0] + Math.floor(radius + 3), centre[1]]),
        outside: patchRadiance(shot, [centre[0] + Math.floor(radius + 12), centre[1]]),
        lit,
      };
    };
    const transparentOutlineFull = await transparentOutlineProbe("auto", 1, false);
    const transparentOutlineAuto = await transparentOutlineProbe("auto");
    const transparentOutlineAdditive = await transparentOutlineProbe("additive");
    const transparentOutlineOpaque = await transparentOutlineProbe("opaque");
    const transparentOutline = {
      background: transparentOutlineAuto.background,
      centre: transparentOutlineAuto.centre,
      ring: transparentOutlineAuto.ring,
      outside: transparentOutlineAuto.outside,
      additiveBackground: transparentOutlineAdditive.background,
      additiveCentre: transparentOutlineAdditive.centre,
      additiveRing: transparentOutlineAdditive.ring,
      opaqueRing: transparentOutlineOpaque.ring,
      fullRing: transparentOutlineFull.ring,
      fullLit: transparentOutlineFull.lit,
    };
    const shellProbe = async (edge, rim) => {
      engine.reset(92);
      const id = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
      engine.material(id, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.opacity(id, 0.5);
      engine.opacityMode(id, "additive");
      engine.shell(id, { edge, rim });
      engine.camera([0, 0, 3], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
      const plan = engine.renderPlan();
      const shot = await capture(engine, backend);
      const bg = toRadiance(shot[(4 * width + 4) * 4]);
      const scale = (height / 2) * plan.camera.focal;
      const sampleAt = (targetMu) => {
        const b0 = Math.sqrt(Math.max(1 - targetMu * targetMu, 0));
        const rho0 = scale * b0 / Math.sqrt(9 - b0 * b0);
        const px = Math.floor(width / 2 + rho0);
        const py = Math.floor(height / 2);
        const rho = (px + 0.5) - width / 2;
        const tanA = rho / scale;
        const sinA = tanA / Math.sqrt(1 + tanA * tanA);
        const b = 3 * sinA;
        const mu = Math.sqrt(Math.max(1 - b * b, 0));
        return { value: toRadiance(shot[(py * width + px) * 4]) - bg, mu };
      };
      return { c100: sampleAt(1.0), c50: sampleAt(0.5), c28: sampleAt(0.28) };
    };
    const shellFade = {
      plain: await shellProbe(0, 0),
      edge: await shellProbe(2, 0),
      rim: await shellProbe(0, 2),
      limb: await shellProbe(1, 1),
    };
    // Single-frame deterministic auto-exposure: a uniform white glowing plane fills the
    // entire frame at linear radiance L (emissive = L / 2) times exposure. The 16x16 -> 1x1
    // GPU log-average reduction measures avgLuma = L * exposure and scales the linear frame
    // by mix(1, clamp(0.18 * exposure / avgLuma, 0.125, 8.0), autoExposure) before ACES.
    const aePlaneId = engine.buildMesh({ kind: "plane", width: 12, depth: 12 }).id;
    const aeProbe = async (level, autoExp, exposure = 1) => {
      engine.reset(93);
      const id = engine.spawnMesh({ meshId: aePlaneId, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], scale: [1, 1, 1], color: 0xffffff }).lastSpawned;
      engine.material(id, { metallic: 0, roughness: 1, emissive: level / 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.camera([0, 0, 2], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure, autoExposure: autoExp, ambientColor: 0x000000, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const cx = Math.floor(width / 2);
      const cy = Math.floor(height / 2);
      return toRadiance(shot[(cy * width + cx) * 4]);
    };
    const autoExposure = {
      darkOff: await aeProbe(0.05, 0, 1),
      brightOff: await aeProbe(1.0, 0, 1),
      darkOn: await aeProbe(0.05, 1, 1),
      brightOn: await aeProbe(1.0, 1, 1),
      compOn: await aeProbe(1.0, 1, 2),
      halfOn: await aeProbe(1.0, 0.5, 1),
      clampedOn: await aeProbe(2.0, 1, 1),
    };
    // Screen-space wide-line primitives (MOD-1): constant pixel width independent of
    // camera distance, vertex colour interpolation, and depth testing against triangles.
    const lineMeasureSpan = (shot, col) => {
      const cy = Math.floor(height / 2);
      const bg = shot[0];
      let lit = 0;
      for (let y = Math.max(0, cy - 30); y <= Math.min(height - 1, cy + 30); y += 1) {
        if (shot[(y * width + col) * 4] > bg + 40) lit += 1;
      }
      return lit;
    };
    const lineWidthProbe = async (lw, camZ) => {
      engine.reset(94);
      const mesh = engine.buildMesh({ kind: "polyline", points: [[-2, 0, 0], [2, 0, 0]] });
      const id = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(id, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.lineWidth(id, lw);
      engine.camera([0, 0, camZ], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      return lineMeasureSpan(shot, Math.floor(width / 2));
    };
    const lineGradProbe = async () => {
      engine.reset(94);
      const mesh = engine.buildMesh({ kind: "polyline", points: [[-1.5, 0, 0], [1.5, 0, 0]] });
      engine.vertexColours(mesh.id, [1, 0, 0, 0, 0, 1]);
      const id = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(id, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.lineWidth(id, 10);
      engine.camera([0, 0, 5], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const cx = Math.floor(width / 2);
      const cy = Math.floor(height / 2);
      const readAt = (x) => {
        const i = (cy * width + x) * 4;
        return [shot[i] / 255, shot[i + 1] / 255, shot[i + 2] / 255];
      };
      return { left: readAt(cx - 80), mid: readAt(cx), right: readAt(cx + 80) };
    };
    const lineOccProbe = async () => {
      engine.reset(94);
      const seg = engine.buildMesh({ kind: "lines", points: [[-2.5, 0, 0], [2.5, 0, 0]] });
      const lid = engine.spawnMesh({ meshId: seg.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(lid, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.lineWidth(lid, 10);
      const wall = engine.buildMesh({ kind: "plane", width: 1.2, depth: 1.2 });
      const wid = engine.spawnMesh({ meshId: wall.id, position: [0, 0, 1], rotation: [Math.PI / 2, 0, 0], color: 0x00ff00 }).lastSpawned;
      engine.material(wid, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.camera([0, 0, 5], [0, 0, 0]);
      engine.light([0, 4, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const cx = Math.floor(width / 2);
      const cy = Math.floor(height / 2);
      const cIdx = (cy * width + cx) * 4;
      const oIdx = (cy * width + (cx + 100)) * 4;
      return {
        occluded: [shot[cIdx] / 255, shot[cIdx + 1] / 255, shot[cIdx + 2] / 255],
        exposed: [shot[oIdx] / 255, shot[oIdx + 1] / 255, shot[oIdx + 2] / 255],
      };
    };
    const linePrimitive = {
      w6: await lineWidthProbe(6, 5),
      w12: await lineWidthProbe(12, 5),
      w8Near: await lineWidthProbe(8, 5),
      w8Far: await lineWidthProbe(8, 10),
      grad: await lineGradProbe(),
      occ: await lineOccProbe(),
    };
    // Single-frame post-process directional AA + normal-variance specular AA (E6 / 5.6a):
    // 1) postAA: a cutout quad rolled 0.08 rad in the screen plane gives a shallow edge
    //    that the 4x MSAA resolve still leaves stepped (about 0.25 px of coverage error per
    //    column). With antialias on, the post filter cuts that error by at least 40%,
    //    while flat interior and background pixels stay bit-identical (0 level shift).
    // 2) specularAA: sinusoidal normal-map ridges on a metal plane give every pixel a large
    //    screen-space normal derivative; antialias on raises the effective GGX roughness
    //    there and takes the specular peak and variance down. The same plane with no normal
    //    map has a zero derivative and stays unchanged (< 1.5% shift).
    const aaRenderer = backend === "webgl2" ? glRenderer : gpu;
    const postAA = await (async () => {
      engine.reset(95);
      const mask = [];
      for (let y = 0; y < 64; y += 1) {
        const a = y >= 32 ? 255 : 0;
        for (let x = 0; x < 4; x += 1) mask.push(255, 255, 255, a);
      }
      const tex = engine.uploadTexture({ width: 4, height: 64, pixels: mask, wrap: 0, filter: 0 });
      const theta = 0.08;
      const cosT = Math.cos(theta);
      const sinT = Math.sin(theta);
      const rot = (x, y) => [x * cosT - y * sinT, x * sinT + y * cosT, 0];
      const p0 = rot(-2, -1);
      const p1 = rot(2, -1);
      const p2 = rot(2, 1);
      const p3 = rot(-2, 1);
      const quad = engine.uploadMesh(
        new Float32Array([
          ...p0, 0, 0, 1, 0, 0,
          ...p1, 0, 0, 1, 1, 0,
          ...p2, 0, 0, 1, 1, 1,
          ...p3, 0, 0, 1, 0, 1,
        ]),
        new Uint32Array([0, 1, 2, 0, 2, 3]),
      );
      const card = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(card, { metallic: 0, roughness: 1, emissive: 0.7, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.texture(card, tex.id);
      engine.opacityMode(card, "cutout");
      engine.camera([0, 0, 5], [0, 0, 0]);
      engine.light([0, 4, 5], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0 });
      aaRenderer.setQuality({ antialias: false });
      const offShot = await capture(engine, backend, "post-aa-off");
      aaRenderer.setQuality({ antialias: true });
      const featureOn = aaRenderer.features.antialias;
      const onShot = await capture(engine, backend, "post-aa-on");
      aaRenderer.setQuality({ antialias: false });
      const featureOff = aaRenderer.features.antialias;
      engine.reset(95);
      engine.releaseMesh(quad.id);
      engine.releaseTexture(tex.id);
      const cx = Math.floor(width / 2);
      const cy = Math.floor(height / 2);
      const lumaAt = (shot, x, y) => {
        const i = (y * width + x) * 4;
        return (0.299 * shot[i] + 0.587 * shot[i + 1] + 0.114 * shot[i + 2]) / 255;
      };
      const pxDiff = (a, b, x, y) => {
        const i = (y * width + x) * 4;
        return Math.max(Math.abs(a[i] - b[i]), Math.abs(a[i + 1] - b[i + 1]), Math.abs(a[i + 2] - b[i + 2]));
      };
      const topLuma = lumaAt(offShot, cx, cy - 55);
      const botLuma = lumaAt(offShot, cx, cy + 55);
      const fgLuma = Math.max(topLuma, botLuma);
      const bgLuma = Math.min(topLuma, botLuma);
      const span = Math.max(fgLuma - bgLuma, 1e-4);
      const flatDiff = Math.max(pxDiff(onShot, offShot, cx, cy - 55), pxDiff(onShot, offShot, cx, cy + 55));
      const xs = [];
      const covOff = [];
      const covOn = [];
      for (let x = cx - 80; x <= cx + 80; x += 1) {
        let sOff = 0;
        let sOn = 0;
        for (let y = cy - 28; y <= cy + 28; y += 1) {
          sOff += Math.min(Math.max((lumaAt(offShot, x, y) - bgLuma) / span, 0), 1);
          sOn += Math.min(Math.max((lumaAt(onShot, x, y) - bgLuma) / span, 0), 1);
        }
        xs.push(x - cx);
        covOff.push(sOff);
        covOn.push(sOn);
      }
      const n = xs.length;
      const meanYOff = covOff.reduce((a, b) => a + b, 0) / n;
      const meanYOn = covOn.reduce((a, b) => a + b, 0) / n;
      let sxx = 0;
      let sxy = 0;
      for (let i = 0; i < n; i += 1) {
        sxx += xs[i] * xs[i];
        sxy += xs[i] * (covOff[i] - meanYOff);
      }
      const slope = sxy / Math.max(sxx, 1e-6);
      let errOff = 0;
      let errOn = 0;
      for (let i = 0; i < n; i += 1) {
        errOff += Math.abs(covOff[i] - (meanYOff + slope * xs[i]));
        errOn += Math.abs(covOn[i] - (meanYOn + slope * xs[i]));
      }
      errOff /= n;
      errOn /= n;
      // 3) the sub-pixel trim (5.6d): small emissive blobs one to three pixels wide, each on
      //    its own, on a dark sky. A post filter that blends a peak, or a pixel of an edge a
      //    few pixels long, with its neighbours only dims it (solar's star points lost 5% of
      //    their lit pixels), so with antialias on the blobs keep their count and their light.
      //    The lever-off frame on the offscreen path stands for the unfiltered blobs: an
      //    occlusion of 0.001 switches that path on without a visible change (emission does not
      //    read it), while the lever-off frame itself is the direct path, which resolves after
      //    the tone curve.
      const stars = await (async () => {
        engine.reset(95);
        engine.camera([0, 0, 5], [0, 0, 0]);
        engine.light([0, 4, 5], 0x000000);
        engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0, aoStrength: 0.001 });
        const plan = engine.renderPlan();
        const units = (height / 2) * plan.camera.focal / 5;
        const hash = (n) => {
          let x = (n * 2654435761) >>> 0;
          x = ((x ^ (x >>> 15)) * 2246822519) >>> 0;
          return ((x ^ (x >>> 13)) >>> 0) / 4294967296;
        };
        const vertices = [];
        const indices = [];
        let seed = 0;
        let placed = 0;
        // a blob in 45 of every 100 cells of an 8 pixel grid, at most 1 px off the cell's
        // centre and at most 2.8 px wide: more than 3 px between blobs, so none has a lit
        // neighbour outside its own 3 by 3, and the mesh stays under the vertex limit
        for (let gy = 0; gy < Math.floor((height - 96) / 8); gy += 1) {
          for (let gx = 0; gx < Math.floor((width - 96) / 8); gx += 1) {
            seed += 1;
            if (hash(seed) < 0.55) continue;
            const size = [1.0, 1.4, 2.0, 2.8][Math.floor(hash(seed * 7 + 1) * 4)];
            const cx = 48 + gx * 8 + 4 + (hash(seed * 13 + 2) - 0.5) * 2;
            const cy = 48 + gy * 8 + 4 + (hash(seed * 17 + 3) - 0.5) * 2;
            const half = 0.5 * size / units;
            const x = (cx - width / 2) / units;
            const y = -(cy - height / 2) / units;
            const base = vertices.length / 8;
            vertices.push(
              x - half, y - half, 0, 0, 0, 1, 0, 0,
              x + half, y - half, 0, 0, 0, 1, 1, 0,
              x + half, y + half, 0, 0, 0, 1, 1, 1,
              x - half, y + half, 0, 0, 0, 1, 0, 1,
            );
            indices.push(base, base + 1, base + 2, base, base + 2, base + 3);
            placed += 1;
          }
        }
        const mesh = engine.uploadMesh(new Float32Array(vertices), new Uint32Array(indices));
        if (mesh.code !== 0) throw new Error(`the star blobs' mesh was refused: ${mesh.code} (${placed} blobs, ${vertices.length / 8} vertices)`);
        const sky = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
        engine.material(sky, { metallic: 0, roughness: 1, emissive: 0.8, pattern: 0, patternScale: 1, clearcoat: 0 });
        aaRenderer.setQuality({ antialias: false });
        const reference = await capture(engine, backend, "post-aa-stars-offscreen");
        aaRenderer.setQuality({ antialias: true });
        const filtered = await capture(engine, backend, "post-aa-stars-on");
        aaRenderer.setQuality({ antialias: false });
        engine.reset(95);
        engine.releaseMesh(mesh.id);
        const luma = (shot, x, y) => {
          const i = (y * width + x) * 4;
          return 0.299 * shot[i] + 0.587 * shot[i + 1] + 0.114 * shot[i + 2];
        };
        let brightest = 0;
        for (let i = 0; i < reference.length; i += 4) {
          brightest = Math.max(brightest, 0.299 * reference[i] + 0.587 * reference[i + 1] + 0.114 * reference[i + 2]);
        }
        const litAt = 0.375 * brightest;
        const read = (shot) => {
          let count = 0;
          let light = 0;
          let peaks = 0;
          let paired = 0;
          for (let y = 1; y < height - 1; y += 1) {
            for (let x = 1; x < width - 1; x += 1) {
              const value = luma(shot, x, y);
              if (value <= litAt) continue;
              count += 1;
              light += value;
              const around = [luma(shot, x - 1, y), luma(shot, x + 1, y), luma(shot, x, y - 1), luma(shot, x, y + 1)];
              // a peak: above all four of its neighbours
              if (around.every((other) => value > other)) peaks += 1;
              if (around.some((other) => other > litAt)) paired += 1;
            }
          }
          return { count, light, peaks, paired };
        };
        const before = read(reference);
        const after = read(filtered);
        return {
          placed,
          brightest,
          before,
          after,
          countRatio: after.count / Math.max(before.count, 1),
          lightRatio: after.light / Math.max(before.light, 1),
        };
      })();
      return {
        errOff,
        errOn,
        stars,
        ratio: errOn / Math.max(errOff, 1e-6),
        slope: Math.abs(slope),
        flatDiff,
        contrast: span,
        featureOn,
        featureOff,
      };
    })();
    // The reflection's spatial filter (E6 / 5.6b, the grain of REN-7): a rough metal floor
    // under a bright wall. Each texel of the half resolution trace sends one to eight rays
    // over a disc turned by a per-texel hash, so the floor is speckle wherever the cone
    // partly hits the wall. 1) grain: with ssrDenoise on, the variance of the floor (the
    // squared difference between horizontal neighbours: the true reflection is constant
    // along a row) falls to at most 40% of what it is off, and the floor keeps its mean
    // level. 2) edge: a glossy box stands on the floor with its front face turned to the
    // camera; that face reflects the void behind the camera and is black. With the filter
    // on, none of the bright floor beside it may cross into the face, and the floor beside
    // it keeps its mean.
    const denoiseRenderer = backend === "webgl2" ? glRenderer : gpu;
    const ssrDenoise = await (async () => {
      const grainScene = (withBox) => {
        engine.reset(94);
        const metal = { metallic: 1, roughness: 0.45, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
        engine.spawn({ shape: "cube", position: [0, -0.05, 0], scale: [12, 0.05, 12], color: 0xc8c8c8 });
        engine.material(1, metal);
        engine.spawn({ shape: "cube", position: [0, 1.2, -2.4], scale: [5, 5, 0.05], color: 0xffffff });
        engine.material(2, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
        if (withBox) {
          engine.spawn({ shape: "cube", position: [0, 0.5, 3], scale: [0.6, 0.5, 0.6], color: 0xc8c8c8 });
          engine.material(3, metal);
        }
        engine.camera([0, 0.9, 6], [0, 0.3, 0]);
        engine.light([-4, 8, 5], 0x000000);
        engine.environment({ ssrStrength: 1, ambientColor: 0xffffff, ambientIntensity: 0, exposure: 1 });
      };
      const level = (shot, x, y) => {
        const i = (y * width + x) * 4;
        return 0.299 * shot[i] + 0.587 * shot[i + 1] + 0.114 * shot[i + 2];
      };
      // the mean squared difference between a pixel and its right-hand neighbour, and the
      // mean level, over a window
      const grain = (shot, x0, y0, x1, y1) => {
        let squared = 0;
        let sum = 0;
        let count = 0;
        for (let y = y0; y < y1; y += 1) {
          for (let x = x0; x < x1 - 1; x += 1) {
            const a = level(shot, x, y);
            squared += (a - level(shot, x + 1, y)) ** 2;
            sum += a;
            count += 1;
          }
        }
        return { variance: squared / count, mean: sum / count };
      };
      const window = [Math.round(width * 0.2), Math.round(height * 0.52), Math.round(width * 0.8), Math.round(height * 0.9)];
      const mean = (shot, x0, y0, x1, y1) => {
        let sum = 0;
        let peak = 0;
        for (let y = y0; y < y1; y += 1) {
          for (let x = x0; x < x1; x += 1) {
            const a = level(shot, x, y);
            sum += a;
            peak = Math.max(peak, a);
          }
        }
        return { mean: sum / Math.max((x1 - x0) * (y1 - y0), 1), peak };
      };
      const shotOf = async (withBox, on, tag) => {
        if (!withBox) grainScene(false);
        denoiseRenderer.setQuality({ ssrDenoise: on });
        const shot = await capture(engine, backend, `ssr-denoise-${tag}`);
        return { shot, feature: denoiseRenderer.features.ssrDenoise };
      };
      const grainOff = await shotOf(false, false, "grain-off");
      const grainOn = await shotOf(false, true, "grain-on");
      grainScene(true);
      const edgeOff = await shotOf(true, false, "edge-off");
      const edgeOn = await shotOf(true, true, "edge-on");
      denoiseRenderer.setQuality({ ssrDenoise: false });
      const featureOff = denoiseRenderer.features.ssrDenoise;
      // The box's front face is the black run around the frame's centre on the row through
      // its middle: with the filter off it reflects nothing, and the bright floor stands on
      // both sides of it. Its left and right edge are read off that frame, because a
      // projected corner lands a pixel or two off the edge the rasteriser drew (the first
      // version of this reading took one column of floor for the face that way); the rows
      // come from the projection, clear of the top and bottom edges, which border on the
      // wall and on floor that reflects nothing: nothing there could leak into the face.
      // The face is read from two pixels inside its edge, clear of the silhouette's own
      // MSAA pixel: the filter reaches three half resolution texels in, so a filter without
      // its edge-stopping weights leaves a bright fringe there.
      const plan = engine.renderPlan();
      const [, faceBottom] = project(plan, [-0.6, 0, 3.6]);
      const [, faceTop] = project(plan, [0.6, 1, 3.6]);
      const faceRow = Math.round((faceTop + faceBottom) / 2);
      const centre = Math.round(width / 2);
      let faceLeft = centre;
      while (faceLeft > 0 && level(edgeOff.shot, faceLeft - 1, faceRow) < 1) faceLeft -= 1;
      let faceRight = centre;
      while (faceRight < width - 1 && level(edgeOff.shot, faceRight + 1, faceRow) < 1) faceRight += 1;
      const faceWidth = faceRight - faceLeft;
      const inset = 2;
      const rows = [faceTop + 8, faceBottom - 8];
      const face = mean(edgeOn.shot, faceLeft + inset, rows[0], faceRight - inset, rows[1]);
      const faceBefore = mean(edgeOff.shot, faceLeft + inset, rows[0], faceRight - inset, rows[1]);
      // the floor left and right of the face, over the face's rows
      const beside = (shot) => {
        const left = mean(shot, faceLeft - 110, rows[0], faceLeft - inset, rows[1]).mean;
        const right = mean(shot, faceRight + inset, rows[0], faceRight + 110, rows[1]).mean;
        return (left + right) / 2;
      };
      const floorOff = grain(grainOff.shot, ...window);
      const floorOn = grain(grainOn.shot, ...window);
      return {
        varianceOff: floorOff.variance,
        varianceOn: floorOn.variance,
        levelOff: floorOff.mean,
        levelOn: floorOn.mean,
        facePeak: face.peak,
        faceMean: face.mean,
        faceBefore: faceBefore.mean,
        faceWidth,
        besideOff: beside(edgeOff.shot),
        besideOn: beside(edgeOn.shot),
        featureOn: grainOn.feature,
        featureOff,
      };
    })();
    // The occlusion's halo (C2 / 5.6c): a white slab on a grey table in front of
    // a grey wall, under the ambient alone, which is the light the occlusion
    // darkens. The default occlusion pass rebuilds a texel's normal from the
    // pixels on its diagonals; next to the slab's silhouette the normal turns
    // sideways, away from the slab, and the texel takes its own surface on that
    // side for an occluder while it misses what really occludes it. What that
    // does depends on which half resolution texel the slab's edge pixel is the
    // depth pixel of, so the scene is read twice with the camera a tenth of a
    // pixel apart.
    // Even: the slab's edge pixel is the depth pixel of a wall texel, which
    // comes out dark, and the blur and the linear upsampling spread it: with
    // aoBilateral on the wall keeps its unoccluded level from its first pixel
    // beside the slab.
    // Odd: the edge pixel is the slab's own texel, which in the default pass
    // misses the table and comes out bright, and the blur and the linear
    // upsampling carry the two wrong edges across: with the lever on the
    // slab's last columns read as its interior and the first wall column,
    // which straddles a texel of each, keeps its level.
    // Top: the slab's top edge falls in an even row with its centre on the
    // wall's side, so the slab's first whole row is odd and lies between two
    // texel rows. The two backends read a texel's depth from different rows
    // (both read the second column of the texel and its first row, counting
    // rows from the top): the texel above that first row was worked out for
    // the wall's depth pixel and holds the wall's occlusion, so a filter that
    // read the wrong row would take it for the slab's and leave the slab's
    // first row about a tenth brighter than the rows below it. With the lever
    // on that row reads like the rows below it on both backends.
    // Also checked: nothing new darkens the wall over the slab's top, and the
    // occlusion at the slab's foot and in a concave corner stays. The
    // unoccluded frame locates the edges and gives the levels; its own edge
    // pixels differ from the occluded frames' (only the offscreen path
    // resolves the frame before the tone curve), so no reading touches one.
    const aoRenderer = backend === "webgl2" ? glRenderer : gpu;
    const aoBilateral = await (async () => {
      const pixel = (shot, x, y) => toRadiance(shot[(y * width + x) * 4]);
      const centre = Math.round(width / 2);
      // three bands of five rows on the slab's front, the last one above where
      // the table's far edge hides the wall beside it
      const rows = [0.5, 0.5167, 0.5333].map((share) => Math.round(height * share));
      const level = (shot, x0, y0, x1, y1) => {
        let sum = 0;
        let count = 0;
        for (let y = y0; y < y1; y += 1) {
          for (let x = x0; x < x1; x += 1) {
            sum += pixel(shot, x, y);
            count += 1;
          }
        }
        return sum / count;
      };
      const probe = async (shift, tag) => {
        const haloScene = (engine, strength) => {
          engine.reset(106);
          const matte = { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 };
          engine.spawn({ shape: "cube", position: [0, 2, -6], scale: [6, 2, 0.1], color: 0x808080 });
          engine.material(1, matte);
          engine.spawn({ shape: "cube", position: [0, 0.6, 4], scale: [0.8, 0.6, 0.8], color: 0x808080 });
          engine.material(2, matte);
          // half a unit tall, so the table's top occludes its whole front, with
          // its top edge a quarter into an even row
          engine.spawn({ shape: "cube", position: [0, 1.42825, 4], scale: [0.15, 0.22825, 0.15], color: 0xffffff });
          engine.material(3, matte);
          engine.camera([shift, 1.9, 8], [shift, 1.6, 4]);
          engine.light([-3, 6, 9], 0x000000);
          engine.environment({ aoStrength: strength, aoRadius: 2.0, ambientColor: 0xffffff, ambientIntensity: 2, exposure: 1 });
        };
        const shotOf = async (strength, on, name) => {
          aoRenderer.setQuality({ aoBilateral: on });
          haloScene(engine, strength);
          const shot = await capture(engine, backend, `ao-halo-${tag}-${name}`);
          return { shot, feature: aoRenderer.features.aoFilter };
        };
        const bare = await shotOf(0, false, "bare");
        const plain = await shotOf(1, false, "plain");
        const joint = await shotOf(1, true, "joint");
        const slabLevel = pixel(bare.shot, centre - 6, rows[0]);
        const wallLevel = pixel(bare.shot, centre + 40, rows[0]);
        // how much of a pixel the slab covers: its level between the wall's and the
        // slab's, in bytes, which is the share the rasteriser resolved (radiance
        // would not be: this frame is resolved after the tone curve)
        const byte = (shot, x, y) => (shot[(y * width + x) * 4] + shot[(y * width + x) * 4 + 1] + shot[(y * width + x) * 4 + 2]) / 3;
        const share = (x, y) => (byte(bare.shot, x, y) - byte(bare.shot, centre + 40, y)) / (byte(bare.shot, centre - 6, y) - byte(bare.shot, centre + 40, y));
        // the slab's right edge: the last column from its middle out that the slab
        // covers by more than half, which is to say whose centre is the slab's
        let edge = centre;
        while (edge < width - 1 && share(edge + 1, rows[0]) > 0.5) edge += 1;
        const edgeShare = share(edge, rows[0]);
        // a frame against the unoccluded one, pixel by pixel, over the bands
        const against = (shot, x0, x1) => {
          let sum = 0;
          let count = 0;
          for (const y of rows) {
            for (let yy = y - 2; yy < y + 3; yy += 1) {
              for (let x = x0; x < x1; x += 1) {
                sum += pixel(shot, x, yy) / pixel(bare.shot, x, yy);
                count += 1;
              }
            }
          }
          return sum / count;
        };
        // the first wall column alone
        const first = (shot) => against(shot, edge + 1, edge + 2);
        const band = (shot, x0, x1) => rows.reduce((sum, y) => sum + level(shot, x0, y - 2, x1, y + 3), 0) / rows.length;
        // the slab's top on its axis: its first whole row, and how much of the
        // row above, the edge pixel, it covers (the slab's level there is taken
        // from that first row: it rises towards the top)
        let top = rows[0];
        while (top > 1 && (byte(bare.shot, centre, top - 1) - byte(bare.shot, centre + 40, top - 1)) / (byte(bare.shot, centre - 6, rows[0]) - byte(bare.shot, centre + 40, top - 1)) > 0.9) top -= 1;
        const topShare = (byte(bare.shot, centre, top - 1) - byte(bare.shot, centre + 40, top - 1)) / (byte(bare.shot, centre, top) - byte(bare.shot, centre + 40, top - 1));
        // twelve columns round the axis: a row of the frame against the unoccluded one
        const rowAgainst = (shot, y) => {
          let sum = 0;
          let count = 0;
          for (let x = centre - 6; x < centre + 6; x += 1) {
            sum += pixel(shot, x, y) / pixel(bare.shot, x, y);
            count += 1;
          }
          return sum / count;
        };
        const rowsAgainst = (shot, from, to) => {
          let sum = 0;
          for (let y = from; y < to; y += 1) sum += rowAgainst(shot, y);
          return sum / (to - from);
        };
        // the slab's foot: the last row of its front, where the table's top takes over below
        let foot = rows[2];
        while (foot < height - 1 && pixel(bare.shot, centre, foot + 1) > (pixel(bare.shot, centre, foot) + pixel(bare.shot, centre, foot + 6)) / 2) foot += 1;
        const atFoot = (shot) => level(shot, centre - 3, foot - 4, centre + 3, foot) / level(bare.shot, centre - 3, foot - 4, centre + 3, foot);
        return {
          edge,
          edgeShare,
          wallLevel,
          slabLevel,
          besidePlain: against(plain.shot, edge + 1, edge + 5),
          besideJoint: against(joint.shot, edge + 1, edge + 5),
          firstPlain: first(plain.shot),
          firstJoint: first(joint.shot),
          facePlain: band(plain.shot, edge - 3, edge) / band(plain.shot, edge - 12, edge - 4),
          faceJoint: band(joint.shot, edge - 3, edge) / band(joint.shot, edge - 12, edge - 4),
          insideJoint: band(joint.shot, edge - 12, edge - 4) / band(bare.shot, edge - 12, edge - 4),
          top,
          topShare,
          abovePlain: rowsAgainst(plain.shot, top - 6, top - 1),
          aboveJoint: rowsAgainst(joint.shot, top - 6, top - 1),
          // the slab's first whole row against its fourth to eighth, each against the unoccluded frame
          topFirstPlain: rowAgainst(plain.shot, top) / rowsAgainst(plain.shot, top + 3, top + 8),
          topFirstJoint: rowAgainst(joint.shot, top) / rowsAgainst(joint.shot, top + 3, top + 8),
          footPlain: atFoot(plain.shot),
          footJoint: atFoot(joint.shot),
          featureOn: joint.feature,
        };
      };
      // with the camera at these two places the slab's edge covers about seven
      // tenths of its pixel, in an even column first and in the odd one next to
      // it, whose depth pixel is the slab's own texel: the first wall column
      // there straddles one of the slab's texels and one of the wall's
      const even = await probe(-0.0018, "even");
      const odd = await probe(0.0096, "odd");
      aoRenderer.setQuality({ aoBilateral: false });
      const featureOff = aoRenderer.features.aoFilter;
      // the concave corner under the ambient, as the occlusion oracle reads it
      aoRenderer.setQuality({ aoBilateral: true });
      cornerScene(engine, 1, 0x000000, 1);
      const cornerShot = await capture(engine, backend, "corner-shadeAo-joint");
      const cornerPlan = engine.renderPlan();
      aoRenderer.setQuality({ aoBilateral: false });
      return {
        wallLevel: even.wallLevel,
        slabLevel: even.slabLevel,
        evenEdge: even.edge,
        evenShare: even.edgeShare,
        oddEdge: odd.edge,
        oddShare: odd.edgeShare,
        besidePlain: even.besidePlain,
        besideJoint: even.besideJoint,
        evenFirstPlain: even.firstPlain,
        evenFirstJoint: even.firstJoint,
        evenFacePlain: even.facePlain,
        evenFaceJoint: even.faceJoint,
        oddFirstPlain: odd.firstPlain,
        oddFirstJoint: odd.firstJoint,
        oddFacePlain: odd.facePlain,
        oddFaceJoint: odd.faceJoint,
        oddInsideJoint: odd.insideJoint,
        top: even.top,
        topShare: even.topShare,
        abovePlain: even.abovePlain,
        aboveJoint: even.aboveJoint,
        topFirstPlain: even.topFirstPlain,
        topFirstJoint: even.topFirstJoint,
        footPlain: even.footPlain,
        footJoint: even.footJoint,
        cornerPlainAt: corner.shadeAo.at / corner.shade.at,
        cornerAt: patchRadiance(cornerShot, project(cornerPlan, cornerPoint)) / corner.shade.at,
        cornerOpen: patchRadiance(cornerShot, project(cornerPlan, cornerOpen)) / corner.shade.open,
        featureOn: even.featureOn,
        featureOff,
      };
    })();
    const specularAA = await (async () => {
      // Smooth sinusoidal normal-map ridges (period 8 texels on 64x64) on a metallic plane at
      // roughness 0.30 (above distributionGGX's 0.0001 denom clamp so D(n=h,r) = 1/(pi*r^4)):
      // high dFdx(n) raises effective roughness under Specular AA, cutting specular peak and
      // variance by > 40%, while the same plane without normal variation (dFdx(n)=dFdy(n)=0)
      // stays invariant (< 1.5% shift).
      const nmap = [];
      for (let y = 0; y < 64; y += 1) {
        for (let x = 0; x < 64; x += 1) {
          const phi = (x / 8) * Math.PI * 2;
          const tx = 0.75 * Math.sin(phi);
          const tz = Math.sqrt(Math.max(1 - tx * tx, 0.01));
          nmap.push(Math.round((tx * 0.5 + 0.5) * 255), 128, Math.round((tz * 0.5 + 0.5) * 255), 255);
        }
      }
      const probeCard = async (withNormal, tag) => {
        engine.reset(96);
        const ntex = withNormal ? engine.uploadTexture({ width: 64, height: 64, pixels: nmap, wrap: 1, filter: 1 }) : null;
        const mesh = engine.buildMesh({ kind: "plane", width: 2.0, depth: 2.0 });
        const card = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], rotation: [Math.PI / 2 - 0.03, 0, 0], color: 0xffffff }).lastSpawned;
        engine.material(card, { metallic: 1, roughness: 0.30, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
        if (ntex) engine.normalTexture(card, ntex.id);
        engine.camera([0, 0, 5], [0, 0, 0]);
        engine.light([0, 0.3, 5], 0x242424);
        engine.environment({ exposure: 0.25, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0, gradeGain: 1.0001 });
        aaRenderer.setQuality({ antialias: false });
        const offShot = await capture(engine, backend, `spec-aa-${tag}-off`);
        aaRenderer.setQuality({ antialias: true });
        const onShot = await capture(engine, backend, `spec-aa-${tag}-on`);
        aaRenderer.setQuality({ antialias: false });
        engine.reset(96);
        if (ntex) engine.releaseTexture(ntex.id);
        const cx = Math.floor(width / 2);
        const cy = Math.floor(height / 2);
        const stats = (shot) => {
          const vals = [];
          let peak = 0;
          let sum = 0;
          for (let dy = -20; dy <= 20; dy += 1) {
            for (let dx = -40; dx <= 40; dx += 1) {
              const i = ((cy + dy) * width + (cx + dx)) * 4;
              const r = (toRadiance(shot[i]) + toRadiance(shot[i + 1]) + toRadiance(shot[i + 2])) / 3;
              vals.push(r);
              sum += r;
              if (r > peak) peak = r;
            }
          }
          const mean = sum / vals.length;
          let variance = 0;
          for (const v of vals) variance += (v - mean) * (v - mean);
          variance /= vals.length;
          return { peak, variance, mean };
        };
        return { off: stats(offShot), on: stats(onShot) };
      };
      const bumpy = await probeCard(true, "bumpy");
      const flat = await probeCard(false, "flat");
      return {
        peakOff: bumpy.off.peak,
        peakOn: bumpy.on.peak,
        peakRatio: bumpy.on.peak / Math.max(bumpy.off.peak, 1e-6),
        varOff: bumpy.off.variance,
        varOn: bumpy.on.variance,
        varRatio: bumpy.on.variance / Math.max(bumpy.off.variance, 1e-9),
        flatOff: flat.off.mean,
        flatOn: flat.on.mean,
        flatShift: Math.abs(flat.on.mean - flat.off.mean) / Math.max(flat.off.mean, 1e-6),
      };
    })();
    // Stateful colliding particles: a drop emitter above a static box floor collider
    // settles on the floor at tick 200 when collide is on, and vanishes below floor when off.
    const collideProbe = async (collide) => {
      engine.reset(93);
      const floor = engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [4, 0.5, 4], color: 0x050505 }).lastSpawned;
      engine.material(floor, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.collider({ target: floor, kind: "box", isStatic: true });
      const drop = engine.spawn({ shape: "orb", position: [0, 1.5, 0], scale: [0.35, 0.35, 0.35], color: 0xffffff }).lastSpawned;
      engine.material(drop, { metallic: 0, roughness: 1, emissive: 2, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.emitter({
        target: drop, count: 1, speed: 0, spread: 0, tilt: 0, gravity: 10,
        life: 300, period: 300, seed: 7, floor: -16, burst: 1, phase: 0,
        collide, restitution: 0.25, friction: 0.25, settleSpeed: 0.125,
      });
      engine.camera([0, 0.5, 5], [0, 0, 0]);
      engine.light([0, 6, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      engine.renderAt(200);
      const shot = await capture(engine, backend);
      const above = project(engine.renderPlan(), [0, 0.05, 0]);
      const below = project(engine.renderPlan(), [0, -1.5, 0]);
      return { above: patchRadiance(shot, above), below: patchRadiance(shot, below) };
    };
    const collideOn = await collideProbe(true);
    const collideOff = await collideProbe(false);
    const particleCollide = { onAbove: collideOn.above, onBelow: collideOn.below, offAbove: collideOff.above };
    // Additive blending adds light: with the HDR path both backends sum linear
    // radiance and tone-map once, so one additive quad at opacity 0.5 adds half the
    // radiance of the same quad drawn opaque, and two stacked add the whole of it.
    // A third quad at opacity 0.25 adds a quarter: below one half an additive
    // surface is not a cutout one, and nothing may be discarded there (the WebGPU
    // shaders dropped every additive fragment under one half until 2026-12-09).
    // The plane is built horizontal, so the quads are turned to face the camera
    // (edge-on they only ever showed the background at the centre pixel), and the
    // emission is large enough that 8-bit rounding stays small. The background is
    // read where no quad covers it and taken off the additive pixels.
    const additiveProbe = async (count, additive, opacity = 0.5) => {
      engine.reset(94);
      const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      for (let i = 0; i < count; i += 1) {
        const s = engine.spawnMesh({ meshId: quad.id, position: [0, 0, -i * 0.05], rotation: [Math.PI / 2, 0, 0], color: 0xffffff }).lastSpawned;
        engine.material(s, { metallic: 0, roughness: 1, emissive: 0.5, pattern: 0, patternScale: 1, clearcoat: 0 });
        if (additive) { engine.opacity(s, opacity); engine.opacityMode(s, "additive"); }
      }
      engine.camera([0, 0, 4], [0, 0, 0]);
      engine.light([0, 6, 4], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return {
        centre: patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]),
        background: patchRadiance(shot, [8, 8]),
        corner: Array.from(shot.slice(0, 4)),
      };
    };
    const addOpaque = await additiveProbe(1, false);
    const addOne = await additiveProbe(1, true);
    const addTwo = await additiveProbe(2, true);
    const addQuarter = await additiveProbe(1, true, 0.25);
    const additiveBlend = {
      reference: addOpaque.centre,
      background: addOne.background,
      corner: addOne.corner,
      one: addOne.centre - addOne.background,
      two: addTwo.centre - addTwo.background,
      quarter: addQuarter.centre - addQuarter.background,
    };
    additiveBlend.ratioOne = additiveBlend.one / Math.max(additiveBlend.reference, 1e-9);
    additiveBlend.ratioTwo = additiveBlend.two / Math.max(additiveBlend.reference, 1e-9);
    additiveBlend.ratioQuarter = additiveBlend.quarter / Math.max(additiveBlend.reference, 1e-9);
    // Physical sky background: with skyBackground=1, looking toward the sun is
    // strictly brighter than looking away, and skyBackground=0 leaves clear dark.
    const skyProbe = async (strength, target) => {
      engine.reset(95);
      engine.spawn({ shape: "orb", position: [0, -10, 0], scale: [0.1, 0.1, 0.1] });
      engine.camera([0, 0, 0], target);
      engine.light([0, 2, -10], 0xffd090);
      engine.environment({ exposure: 1, ambientColor: 0x4070c0, ambientIntensity: 0.8, skyBackground: strength });
      return centreRadiance(await capture(engine, backend));
    };
    const skySun = await skyProbe(1, [0, 2, -10]);
    const skyAway = await skyProbe(1, [0, 2, 10]);
    const skyOff = await skyProbe(0, [0, 2, -10]);
    const skyBackground = { towardSun: skySun, away: skyAway, off: skyOff };
    // Aerial perspective haze: a quad's linear radiance moves toward the sky colour
    // seen past it, by haze × (1 − exp(−viewDepth / hazeDistance)), in linear light.
    // The sky model's horizon colour is its closed form: with the key light straight
    // above the camera and black, its warm mix and halo vanish and the colour is
    // linear(ambientColor) × ambientIntensity × 1.45 + (0.18, 0.24, 0.34). The un-hazed
    // radiance is measured (it carries the ambient and environment terms). Two
    // depths, half strength, and the un-hazed radiance must not depend on depth
    // below 24. The patch sits below the horizon line, where the sky colour is the
    // horizon colour exactly.
    const hazeProbe = async (haze, distance, depth) => {
      engine.reset(97);
      const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const s = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: 0x404040 }).lastSpawned;
      engine.material(s, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.camera([0, 0, depth], [0, 0, 0]);
      engine.light([0, 12, depth], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x808080, ambientIntensity: 1, haze, hazeDistance: distance });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2) + 6]);
    };
    const hazePlainNear = await hazeProbe(0, 10, 4);
    const hazePlainFar = await hazeProbe(0, 10, 14);
    const hazeOnNear = await hazeProbe(1, 4, 4);
    const hazeOnFar = await hazeProbe(1, 4, 14);
    const hazeOnHalf = await hazeProbe(0.5, 4, 14);
    const hazeAmount = (strength, depth) => strength * (1 - Math.exp(-depth / 4));
    const hazeAmbient = Math.pow(128 / 255, 2.2) * 1.45;
    const hazeChannels = [hazeAmbient + 0.18, hazeAmbient + 0.24, hazeAmbient + 0.34];
    // the same averaging the pixel read does: tone-map each channel, mean, invert
    const hazeMix = (plain, amount) => unaces(hazeChannels.reduce((sum, channel) => sum + aces((1 - amount) * plain + amount * channel), 0) / 3);
    const haze = {
      plainNear: hazePlainNear,
      plainFar: hazePlainFar,
      near: hazeOnNear,
      far: hazeOnFar,
      half: hazeOnHalf,
      nearExpected: hazeMix(hazePlainNear, hazeAmount(1, 4)),
      farExpected: hazeMix(hazePlainFar, hazeAmount(1, 14)),
      halfExpected: hazeMix(hazePlainFar, hazeAmount(0.5, 14)),
      colour: hazeChannels.reduce((sum, channel) => sum + channel, 0) / 3,
    };
    // Material scatter: the diffuse terminator wraps past 90 degrees and light from
    // behind the surface passes through to the viewer. A camera-facing quad with the
    // key light at a fixed distance: 80 degrees off the normal the diffuse radiance is
    // cos(80) of the head-on one without scatter, and mix(cos80, (cos80 + w)/(1 + w), s)
    // with w = s/2; the light straight behind the sheet adds the head-on diffuse
    // radiance through it. Specular is 0 so the unit is the diffuse radiance alone.
    const scatterProbe = async (light, scatter, colour = 0x404040) => {
      engine.reset(98);
      const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const s = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(s, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0, scatter });
      engine.specular(s, 0);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light(light, colour);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]);
    };
    const c80 = Math.cos(80 * Math.PI / 180);
    const light80 = [6 * Math.sin(80 * Math.PI / 180), 0, 6 * c80];
    const scatterDark = await scatterProbe([0, 0, 6], 0, 0x000000);
    const scatterUnit = (await scatterProbe([0, 0, 6], 0)) - scatterDark;
    const scatterWrap = (strength) => (c80 + 0.5 * strength) / (1 + 0.5 * strength);
    const r80 = [];
    for (const strength of [0, 0.5, 1]) r80.push((await scatterProbe(light80, strength) - scatterDark) / scatterUnit);
    const scatterBehindOff = await scatterProbe([0, 0, -6], 0);
    const scatterBehindOn = await scatterProbe([0, 0, -6], 1);
    const scatterLight = {
      unit: scatterUnit,
      lambert: r80[0],
      wrapHalf: r80[1],
      wrapFull: r80[2],
      expectedHalf: c80 + 0.5 * (scatterWrap(0.5) - c80),
      expectedFull: scatterWrap(1),
      transmit: (scatterBehindOn - scatterBehindOff) / scatterUnit,
      behindOff: (scatterBehindOff - scatterDark) / scatterUnit,
    };
    // Toon shading: the diffuse term is banded at n·l = 0.5 and the specular
    // term at n·h = 0.9, each with a softness-widened edge. A camera-facing
    // quad, ambient 0, specular 0 isolates the diffuse term; a black albedo
    // isolates the specular one. Ratios to the pbr reading at the same angle
    // cancel the GGX and the light's falloff.
    const toonSmoothstep = (low, high, x) => {
      const t = Math.min(Math.max((x - low) / (high - low), 0), 1);
      return t * t * (3 - 2 * t);
    };
    const toonProbe = async (cameraAngle, lightAngle, shading, softness, roughness, colour, specular) => {
      engine.reset(99);
      const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
      const s = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: colour }).lastSpawned;
      engine.material(s, { metallic: 0, roughness, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0, shading, toonSoftness: softness });
      engine.specular(s, specular);
      engine.camera([6 * Math.sin(cameraAngle), 0, 6 * Math.cos(cameraAngle)], [0, 0, 0]);
      engine.light([6 * Math.sin(lightAngle), 0, 6 * Math.cos(lightAngle)], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]);
    };
    const radians = (degrees) => degrees * Math.PI / 180;
    const toonUnit = await toonProbe(0, 0, "pbr", 0, 1, 0xffffff, 0);
    const toonHead = (await toonProbe(0, 0, "toon", 0, 1, 0xffffff, 0)) / toonUnit;
    const toonWide = (await toonProbe(0, radians(40), "toon", 0, 1, 0xffffff, 0)) / toonUnit;
    const toonDark = (await toonProbe(0, radians(70), "toon", 0, 1, 0xffffff, 0)) / toonUnit;
    const toonSoft = (await toonProbe(0, radians(70), "toon", 0.4, 1, 0xffffff, 0)) / toonUnit;
    // the half vector lies between the camera and the light: 30 and 30 is a
    // highlight, 60 and 0 is a half vector of 30 degrees, past the 0.9 cutoff
    const specNearPbr = await toonProbe(radians(15), radians(15), "pbr", 0, 0.5, 0x000000, 1);
    const specNear = await toonProbe(radians(15), radians(15), "toon", 0, 0.5, 0x000000, 1);
    const specFarPbr = await toonProbe(radians(60), 0, "pbr", 0, 0.5, 0x000000, 1);
    const specFar = await toonProbe(radians(60), 0, "toon", 0, 0.5, 0x000000, 1);
    const specSoftPbr = await toonProbe(radians(60), 0, "pbr", 0.4, 0.5, 0x000000, 1);
    const specSoft = await toonProbe(radians(60), 0, "toon", 0.4, 0.5, 0x000000, 1);
    const toonSteps = {
      unit: toonUnit,
      headOn: toonHead,
      wide: toonWide,
      dark: toonDark,
      soft: toonSoft,
      softExpected: toonSmoothstep(0.3, 0.7, Math.cos(radians(70))),
      specNear: specNear / specNearPbr,
      specNearExpected: 1 / Math.cos(radians(15)),
      specFar: specFar / specFarPbr,
      specSoft: specSoft / specSoftPbr,
      specSoftExpected: toonSmoothstep(0.7, 1.1, Math.cos(radians(30))),
      raw: { specNear, specNearPbr, specFar, specFarPbr, specSoft, specSoftPbr },
    };
    // Outline: the back of a shell expanded along the projected normal by a
    // screen-pixel width. A black orb wearing a white outline over a black
    // background leaves two white runs on the centre row; each run's length is
    // the outline width, and the gap between them is the orb's silhouette. The
    // width is the same at twice the distance; the open plane has no back face
    // to draw.
    const outlineProbe = async (distance, width, shape) => {
      engine.reset(100);
      let target;
      if (shape === "plane") {
        const quad = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
        target = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: 0x000000 }).lastSpawned;
      } else {
        target = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [1, 1, 1], color: 0x000000 }).lastSpawned;
      }
      engine.material(target, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.outline(target, { width, color: 0xffffff });
      engine.camera([0, 0, distance], [0, 0, 0]);
      engine.light([0, 10, 0], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, skyBackground: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return { shot, plan };
    };
    const outlineScan = ({ shot, plan }) => {
      const y = Math.floor(plan.height / 2);
      const runs = [];
      let start = -1;
      for (let x = 0; x < plan.width; x += 1) {
        const base = (y * plan.width + x) * 4;
        const lit = Math.max(shot[base], shot[base + 1], shot[base + 2]) > 128;
        if (lit && start < 0) start = x;
        if (!lit && start >= 0) {
          runs.push({ start, end: x - 1, length: x - start });
          start = -1;
        }
      }
      if (start >= 0) runs.push({ start, end: plan.width - 1, length: plan.width - start });
      if (runs.length < 2) return { width: 0, radius: 0, runs, lit: runs.reduce((sum, run) => sum + run.length, 0) };
      const left = runs[0];
      const right = runs[runs.length - 1];
      return {
        width: (left.length + right.length) / 2,
        radius: (right.start - left.end - 1) / 2,
        runs,
        lit: runs.reduce((sum, run) => sum + run.length, 0),
      };
    };
    const outlineNear = outlineScan(await outlineProbe(6, 6, "orb"));
    const outlineFar = outlineScan(await outlineProbe(12, 6, "orb"));
    const outlineWide = outlineScan(await outlineProbe(6, 12, "orb"));
    const outlineOpen = outlineScan(await outlineProbe(6, 6, "plane"));
    const outlineRadius = (distance, plan) => plan.camera.focal * plan.height / 2 / Math.sqrt(distance * distance - 1);
    const outlineNearPlan = (await outlineProbe(6, 6, "orb")).plan;
    const outlineFarPlan = (await outlineProbe(12, 6, "orb")).plan;
    const outlineSteps = {
      near: outlineNear.width,
      far: outlineFar.width,
      wide: outlineWide.width,
      nearRadius: outlineNear.radius,
      farRadius: outlineFar.radius,
      nearExpectedRadius: outlineRadius(6, outlineNearPlan),
      farExpectedRadius: outlineRadius(12, outlineFarPlan),
      openLit: outlineOpen.lit,
      nearRuns: outlineNear.runs,
    };
    // Anisotropic GGX: a black camera-facing quad, light 60 degrees off the
    // normal, roughness 0.5. The half vector is 30 degrees off the normal; the
    // anisotropic D stretches the highlight along the surface tangent. Turning
    // the tangent by 90 degrees swaps h·T and h·B; their ratio against the
    // isotropic D is the closed form (the same G and F cancel).
    const anisotropicProbe = async (strength, rotation, colour = 0xffffff) => {
      engine.reset(101);
      // an explicit quad in XY facing +z, u along x and v along y: the tangent
      // the shader derives from the derivatives is exactly +x
      const quad = engine.uploadMesh([
        -1, -1, 0, 0, 0, 1, 0, 0,
        1, -1, 0, 0, 0, 1, 1, 0,
        1, 1, 0, 0, 0, 1, 1, 1,
        -1, 1, 0, 0, 0, 1, 0, 1,
      ], [0, 1, 2, 0, 2, 3]);
      const target = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], color: 0x000000 }).lastSpawned;
      engine.material(target, { metallic: 0, roughness: 0.5, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0, anisotropic: strength, anisotropicRotation: rotation });
      engine.specular(target, 1);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([6 * Math.sin(Math.PI / 3), 0, 6 * Math.cos(Math.PI / 3)], colour);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]);
    };
    const anisotropicD = (strength, hT, hB, hN) => {
      const aa = Math.max(0.25 * (1 + strength), 0.001);
      const ab = Math.max(0.25 * (1 - strength), 0.001);
      const denom = hT * hT / (aa * aa) + hB * hB / (ab * ab) + hN * hN;
      return 1 / (Math.PI * aa * ab * denom * denom);
    };
    const anisotropicDark = await anisotropicProbe(0.5, 0, 0x000000);
    const anisotropicAlong = (await anisotropicProbe(0.5, 0)) - anisotropicDark;
    const anisotropicAcross = (await anisotropicProbe(0.5, Math.PI / 2)) - anisotropicDark;
    const anisotropicIsotropic = (await anisotropicProbe(0, 0)) - anisotropicDark;
    const anisotropicIsotropicTurned = (await anisotropicProbe(0, Math.PI / 2)) - anisotropicDark;
    const anisotropicHigh = Math.max(anisotropicAlong, anisotropicAcross);
    const anisotropicLow = Math.min(anisotropicAlong, anisotropicAcross);
    const anisotropicExpected = Math.max(
      anisotropicD(0.5, Math.sin(Math.PI / 6), 0, Math.cos(Math.PI / 6)),
      anisotropicD(0.5, 0, Math.sin(Math.PI / 6), Math.cos(Math.PI / 6)),
    ) / Math.min(
      anisotropicD(0.5, Math.sin(Math.PI / 6), 0, Math.cos(Math.PI / 6)),
      anisotropicD(0.5, 0, Math.sin(Math.PI / 6), Math.cos(Math.PI / 6)),
    );
    const anisotropicHighlight = {
      along: anisotropicAlong,
      across: anisotropicAcross,
      ratio: anisotropicHigh / Math.max(anisotropicLow, 1e-6),
      expected: anisotropicExpected,
      isotropic: anisotropicIsotropic,
      isotropicTurned: anisotropicIsotropicTurned,
      isotropicRatio: Math.max(anisotropicIsotropic, anisotropicIsotropicTurned) / Math.max(Math.min(anisotropicIsotropic, anisotropicIsotropicTurned), 1e-6),
    };
    // Light ramp: a two-by-two map whose left half is a low threshold (0.2)
    // and right half a high one (0.8), read by the direction to the key light
    // in the entity's local frame. A quad with the light 60 degrees left of its
    // normal samples the low half and lights; the same light on the right
    // samples the high half and darkens, though n·l is the same. Without the
    // map both sides read the same.
    const lightRampProbe = async (side, withRamp) => {
      engine.reset(102);
      const quad = engine.uploadMesh([
        -1, -1, 0, 0, 0, 1, 0, 0,
        1, -1, 0, 0, 0, 1, 1, 0,
        1, 1, 0, 0, 0, 1, 1, 1,
        -1, 1, 0, 0, 0, 1, 0, 1,
      ], [0, 1, 2, 0, 2, 3]);
      const target = engine.spawnMesh({ meshId: quad.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      engine.material(target, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0, shading: "toon", toonSoftness: 0 });
      engine.specular(target, 0);
      if (withRamp) {
        const pixels = new Uint8Array(16);
        for (let row = 0; row < 2; row += 1) {
          pixels[row * 8] = 51;
          pixels[row * 8 + 1] = 51;
          pixels[row * 8 + 2] = 51;
          pixels[row * 8 + 3] = 255;
          pixels[row * 8 + 4] = 204;
          pixels[row * 8 + 5] = 204;
          pixels[row * 8 + 6] = 204;
          pixels[row * 8 + 7] = 255;
        }
        const ramp = engine.uploadTexture({ width: 2, height: 2, pixels });
        engine.lightRamp(target, ramp.id);
      }
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([side * 6 * Math.sin(Math.PI / 3), 0, 6 * Math.cos(Math.PI / 3)], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, skyBackground: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]);
    };
    const lightRampLeft = await lightRampProbe(-1, true);
    const lightRampRight = await lightRampProbe(1, true);
    const lightRampOffLeft = await lightRampProbe(-1, false);
    const lightRampOffRight = await lightRampProbe(1, false);
    const lightRamp = {
      lit: lightRampLeft,
      dark: lightRampRight,
      ratio: lightRampLeft / Math.max(lightRampRight, 1e-6),
      offLeft: lightRampOffLeft,
      offRight: lightRampOffRight,
      offRatio: Math.max(lightRampOffLeft, lightRampOffRight) / Math.max(Math.min(lightRampOffLeft, lightRampOffRight), 1e-6),
    };
    // Volume edgeFade: fading the outer 40% of the AABB reduces radiance near
    // the corner while keeping the centre bright.
    const edgeProbe = async (fade) => {
      engine.reset(96);
      const emitter = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.04, 0.04, 0.04], color: 0xffffff }).lastSpawned;
      engine.opacity(emitter, 0);
      engine.emitter({ target: emitter, count: 128, speed: 1.5, spread: 3.1, tilt: 0, gravity: 0, life: 60, period: 60, seed: 5, floor: -16 });
      engine.scatter({ target: emitter, resolution: 8, iterations: 12, diffusivity: 1.0, centre: [0, 0, 0], halfExtent: [1.5, 1.5, 1.5], extinction: 3.0, emission: 2.0, edgeFade: fade });
      engine.camera([0, 0, 5], [0, 0, 0]);
      engine.light([0, 6, 4], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.8 });
      engine.renderAt(30);
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return { centre: centreRadiance(shot), corner: patchRadiance(shot, project(plan, [1.35, 1.35, 0])) };
    };
    const edgeNone = await edgeProbe(0);
    const edgeSoft = await edgeProbe(0.4);
    const volumeEdgeFade = { cornerNone: edgeNone.corner, cornerSoft: edgeSoft.corner, centreSoft: edgeSoft.centre, centreNone: edgeNone.centre };
    // Skinning. An emissive square sits a unit along +x of a mesh skinned to
    // bones authored at the origin: a bone turned a quarter about z by tick 60
    // carries it to +y (through the bisector at 30), two bones weighted half and
    // half with one turned leave it at half way (linear blend skinning), and an
    // unskinned twin square stays where it was built. A bar hung on a bone
    // casts its shadow along x and, once the bone has turned it, along z. Vertex
    // colours multiply the albedo of the half of a flag they cover.
    const markerMesh = (centre, size) => {
      const h = size / 2;
      const at = (x, y) => [x, y, 0, 0, 0, 1, 0, 0];
      return engine.uploadMesh(
        new Float32Array([].concat(at(centre[0] - h, centre[1] - h), at(centre[0] + h, centre[1] - h), at(centre[0] + h, centre[1] + h), at(centre[0] - h, centre[1] + h))),
        new Uint32Array([0, 1, 2, 0, 2, 3]),
      );
    };
    const brightCentre = (pixels, frameWidth, frameHeight, at, reach = 48) => {
      let sumX = 0;
      let sumY = 0;
      let count = 0;
      for (let y = Math.max(0, at[1] - reach); y < Math.min(frameHeight, at[1] + reach); y += 1) {
        for (let x = Math.max(0, at[0] - reach); x < Math.min(frameWidth, at[0] + reach); x += 1) {
          const base = (y * frameWidth + x) * 4;
          if (Math.max(pixels[base], pixels[base + 1], pixels[base + 2]) >= 96) {
            sumX += x;
            sumY += y;
            count += 1;
          }
        }
      }
      return count > 0 ? [sumX / count, sumY / count, count] : null;
    };
    const skinScene = (boneCount, weights, skinned, indices = [0, 0, 0, 0]) => {
      engine.reset(94);
      const moving = markerMesh([1, 0], 0.2);
      const fixed = markerMesh([-1, 0], 0.2);
      const named = Array.from({ length: boneCount }, () => engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned);
      for (const bone of named) engine.opacityMode(bone, "hidden");
      if (skinned) {
        const perVertex = (fill) => [].concat(...Array.from({ length: 4 }, () => fill));
        engine.skin(moving.id, { bones: named, indices: perVertex(indices), weights: perVertex(weights) });
      }
      for (const mesh of [moving, fixed]) {
        const body = engine.spawnMesh({ meshId: mesh.id, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
        engine.material(body, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
        engine.specular(body, 0);
      }
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 0, 6], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
      return named;
    };
    const markerAt = async (tick) => {
      engine.renderAt(tick);
      const shot = await capture(engine, backend, `skin-marker-${tick}`);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      const plan = engine.renderPlan();
      const distance = (centre, point) => (centre ? Math.hypot(centre[0] - point[0], centre[1] - point[1]) : null);
      return {
        moving: distance(brightCentre(shot, frameWidth, frameHeight, project(plan, [1, 0, 0])), project(plan, [1, 0, 0])),
        quarter: distance(brightCentre(shot, frameWidth, frameHeight, project(plan, [0, 1, 0])), project(plan, [0, 1, 0])),
        bisector: distance(brightCentre(shot, frameWidth, frameHeight, project(plan, [Math.SQRT1_2, Math.SQRT1_2, 0])), project(plan, [Math.SQRT1_2, Math.SQRT1_2, 0])),
        half: distance(brightCentre(shot, frameWidth, frameHeight, project(plan, [0.5, 0.5, 0])), project(plan, [0.5, 0.5, 0])),
        twin: distance(brightCentre(shot, frameWidth, frameHeight, project(plan, [-1, 0, 0])), project(plan, [-1, 0, 0])),
      };
    };
    const quarterTurn = (bone) => engine.track({ id: 1, target: bone, property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, 0, Math.PI / 2]], length: 60 });
    const [turned] = skinScene(1, [1, 0, 0, 0], true);
    quarterTurn(turned);
    const turn0 = await markerAt(0);
    const turn30 = await markerAt(30);
    const turn60 = await markerAt(60);
    // the second weight belongs to the second bone: a half-and-half vertex is
    // the midpoint of the chord between where either bone alone would put it
    const [first, second] = skinScene(2, [0.5, 0.5, 0, 0], true, [0, 1, 0, 0]);
    quarterTurn(first);
    const blend60 = await markerAt(60);
    const [idle] = skinScene(1, [1, 0, 0, 0], false);
    quarterTurn(idle);
    const rigid60 = await markerAt(60);
    const skinTurn = {
      rest: turn0.moving, quarter: turn60.quarter, bisector: turn30.bisector,
      restError: turn60.moving, quarterError: turn0.quarter, bisectorLate: turn60.bisector,
      blend: blend60.half, blendQuarter: blend60.quarter, rigid: rigid60.moving, twin: Math.max(turn0.twin, turn30.twin, turn60.twin, blend60.twin, rigid60.twin),
    };
    // The bar's shadow, seen from above under a light off to the side: a strip
    // along x before the bone turns it a quarter about y, along z after. The
    // umbra keeps a quarter of the lit radiance and the floor falls off around
    // the light, so each pixel is read against the same floor rendered
    // without the bar. `buildMesh` hands back the mesh it built before and a
    // skin outlives `reset`, so the rigid twin clears it.
    const shadowScene = (skinned, drawn = true) => {
      engine.reset(93);
      engine.spawn({ shape: "cube", position: [0, -1, 0], scale: [12, 1, 12], color: 0x808080 });
      const bone = engine.spawn({ shape: "orb", position: [0, 1, 0], scale: [0.05, 0.05, 0.05], color: 0 }).lastSpawned;
      engine.opacityMode(bone, "hidden");
      const bar = engine.buildMesh({ kind: "box", width: 2, height: 0.2, depth: 0.2 });
      if (skinned) {
        const vertices = bar.vertexCount;
        engine.skin(bar.id, { bones: [bone], indices: new Array(vertices * 4).fill(0), weights: Array.from({ length: vertices * 4 }, (_, index) => (index % 4 === 0 ? 1 : 0)) });
      } else {
        engine.clearSkin(bar.id);
      }
      if (drawn) engine.spawnMesh({ meshId: bar.id, position: [0, 1, 0], color: 0xffcc66 });
      engine.track({ id: 1, target: bone, property: "rotation", kind: "keys", keys: [[0, 0, 0, 0], [60, 0, Math.PI / 2, 0]], length: 60 });
      engine.camera([0, 12, 0.5], [0, 0, 0]);
      engine.light([6, 8, 6], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0, shadowSoftness: 0, ssrStrength: 0, aoStrength: 0, bloomStrength: 0 });
    };
    const shadowSpan = async (tick, along, bare) => {
      engine.renderAt(tick);
      const shot = await capture(engine, backend, `skin-shadow-${tick}`);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      const plan = engine.renderPlan();
      // the lit floor well away from the bar and its shadow
      const lit = Math.max(...patchMean(shot, project(plan, [4, 0, 4])));
      // the bar's own footprint: its corners projected, two pixels wider every way
      const reach = along === "x" ? [1, 0.1] : [0.1, 1];
      const corners = [];
      for (const sx of [-1, 1]) for (const sy of [0.9, 1.1]) for (const sz of [-1, 1]) corners.push(project(plan, [sx * reach[0], sy, sz * reach[1]]));
      const barBox = [Math.min(...corners.map((c) => c[0])) - 2, Math.max(...corners.map((c) => c[0])) + 2, Math.min(...corners.map((c) => c[1])) - 2, Math.max(...corners.map((c) => c[1])) + 2];
      let minX = Infinity;
      let maxX = -Infinity;
      let minY = Infinity;
      let maxY = -Infinity;
      let count = 0;
      let darkest = 1;
      // grey floor under three quarters of what it is without the bar: neither
      // the bar's orange nor its shaded sides
      for (let y = Math.round(frameHeight * 0.25); y < Math.round(frameHeight * 0.75); y += 1) {
        for (let x = Math.round(frameWidth * 0.25); x < Math.round(frameWidth * 0.75); x += 1) {
          if (x >= barBox[0] && x <= barBox[1] && y >= barBox[2] && y <= barBox[3]) continue;
          const base = (y * frameWidth + x) * 4;
          const high = Math.max(shot[base], shot[base + 1], shot[base + 2]);
          const low = Math.min(shot[base], shot[base + 1], shot[base + 2]);
          const reference = Math.max(bare[base], bare[base + 1], bare[base + 2]);
          if (high - low <= 8 && reference >= 100 && high < 0.75 * reference) {
            minX = Math.min(minX, x);
            maxX = Math.max(maxX, x);
            minY = Math.min(minY, y);
            maxY = Math.max(maxY, y);
            count += 1;
            darkest = Math.min(darkest, high / reference);
          }
        }
      }
      return { width: maxX - minX + 1, height: maxY - minY + 1, count, lit, darkest };
    };
    shadowScene(false, false);
    engine.renderAt(0);
    const bareFloor = await capture(engine, backend, "skin-shadow-bare");
    shadowScene(true);
    const shadowRest = await shadowSpan(0, "x", bareFloor);
    const shadowTurned = await shadowSpan(60, "z", bareFloor);
    shadowScene(false);
    const shadowRigid = await shadowSpan(60, "x", bareFloor);
    const span = (span) => (span.count > 0 ? [span.width, span.height] : null);
    const skinShadow = {
      along: shadowRest.count > 0 ? shadowRest.width / shadowRest.height : 0, alongSpan: span(shadowRest), alongPixels: shadowRest.count,
      turned: shadowTurned.count > 0 ? shadowTurned.width / shadowTurned.height : 99, turnedSpan: span(shadowTurned), turnedPixels: shadowTurned.count,
      rigid: shadowRigid.count > 0 ? shadowRigid.width / shadowRigid.height : 0,
      lit: shadowRest.lit, restDarkest: shadowRest.darkest, turnedDarkest: shadowTurned.darkest,
    };
    // vertex colours: the left half of a flag red, the right half left white
    const flagScene = (colours, base) => {
      engine.reset(92);
      const at = (x, y) => [x, y, 0, 0, 0, 1, 0, 0];
      const flag = engine.uploadMesh(
        new Float32Array([].concat(at(-2, -2), at(0, -2), at(0, 2), at(-2, 2), at(0, -2), at(2, -2), at(2, 2), at(0, 2))),
        new Uint32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]),
      );
      if (colours) engine.vertexColours(flag.id, colours);
      const sheet = engine.spawnMesh({ meshId: flag.id, position: [0, 0, 0], color: base }).lastSpawned;
      engine.material(sheet, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(sheet, 0);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 0, 6], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
    };
    const halves = async () => {
      const shot = await capture(engine, backend, "skin-colours");
      const plan = engine.renderPlan();
      return { left: patchMean(shot, project(plan, [-1, 0, 0])), right: patchMean(shot, project(plan, [1, 0, 0])) };
    };
    const crimson = [1, 0, 0];
    const ivory = [1, 1, 1];
    flagScene([].concat(crimson, crimson, crimson, crimson, ivory, ivory, ivory, ivory), 0xffffff);
    const coloured = await halves();
    flagScene(null, 0xffffff);
    const plain = await halves();
    flagScene([].concat(crimson, crimson, crimson, crimson, ivory, ivory, ivory, ivory), 0x000000);
    const black = await halves();
    const vertexColour = { left: coloured.left, right: coloured.right, plainLeft: plain.left, blackLeft: black.left, blackRight: black.right };
    // Resource release: the id a release frees is the lowest free one for the next upload, and
    // the renderer has to take the new content for it. The two sheets have equal vertex and
    // index counts and differ in their index lists: the left one is a fan about the diagonal
    // 1-2, the right one about the diagonal 0-2, so with the left one's indices left in the
    // index buffer the right sheet loses the wedge at its left edge, where it is read.
    const reuseScene = () => {
      engine.reset(93);
      engine.camera([0, 0, 6], [0, 0, 0]);
      engine.light([0, 0, 6], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
    };
    const unlit = (id) => {
      engine.material(id, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(id, 0);
    };
    const sheetOf = (meshId) => {
      const id = engine.spawnMesh({ meshId, position: [0, 0, 0], color: 0xffffff }).lastSpawned;
      unlit(id);
      return id;
    };
    const at = (x, y) => [x, y, 0, 0, 0, 1, 0, 0];
    const leftSheet = { vertices: new Float32Array([].concat(at(-2, -1), at(-2, 1), at(-0.5, -1), at(-0.5, 1))), indices: new Uint32Array([0, 1, 2, 1, 2, 3]) };
    const rightSheet = { vertices: new Float32Array([].concat(at(0.5, -1), at(2, -1), at(2, 1), at(0.5, 1))), indices: new Uint32Array([0, 1, 2, 0, 2, 3]) };
    const solid = (r, g, b) => {
      const pixels = new Uint8Array(16);
      for (let index = 0; index < 4; index += 1) pixels.set([r, g, b, 255], index * 4);
      return { width: 2, height: 2, pixels, wrap: 1, filter: 0 };
    };
    reuseScene();
    const reuseLeft = engine.uploadMesh(leftSheet.vertices, leftSheet.indices);
    const reuseHolder = sheetOf(reuseLeft.id);
    let reuseShot = await capture(engine, backend, "reuse-left");
    let reusePlan = engine.renderPlan();
    const leftFirst = patchMean(reuseShot, project(reusePlan, [-1, 0, 0]));
    const rightFirst = patchMean(reuseShot, project(reusePlan, [0.7, 0, 0]));
    const busyWhileDrawn = engine.releaseMesh(reuseLeft.id).code;
    engine.delete(reuseHolder);
    const meshReleased = engine.releaseMesh(reuseLeft.id).code;
    const reuseRight = engine.uploadMesh(rightSheet.vertices, rightSheet.indices);
    sheetOf(reuseRight.id);
    reuseShot = await capture(engine, backend, "reuse-right");
    reusePlan = engine.renderPlan();
    const leftSecond = patchMean(reuseShot, project(reusePlan, [-1, 0, 0]));
    const rightSecond = patchMean(reuseShot, project(reusePlan, [0.7, 0, 0]));
    // the same for a texture whose id held another texture the frame before
    reuseScene();
    const reuseWall = engine.buildMesh({ kind: "plane", width: 4, depth: 4 });
    const reuseCard = engine.spawnMesh({ meshId: reuseWall.id, position: [0, 0, 0], rotation: [Math.PI / 2, 0, 0], color: 0xffffff }).lastSpawned;
    unlit(reuseCard);
    const reuseRed = engine.uploadTexture(solid(255, 0, 0));
    engine.emissiveTexture(reuseCard, reuseRed.id);
    reuseShot = await capture(engine, backend, "reuse-red");
    reusePlan = engine.renderPlan();
    const redRead = patchMean(reuseShot, project(reusePlan, [0, 0, 0]));
    const busyWhileUsed = engine.releaseTexture(reuseRed.id).code;
    engine.emissiveTexture(reuseCard, 0);
    const textureReleased = engine.releaseTexture(reuseRed.id).code;
    const reuseBlue = engine.uploadTexture(solid(0, 0, 255));
    engine.emissiveTexture(reuseCard, reuseBlue.id);
    reuseShot = await capture(engine, backend, "reuse-blue");
    reusePlan = engine.renderPlan();
    const blueRead = patchMean(reuseShot, project(reusePlan, [0, 0, 0]));
    const releaseReuse = { busyWhileDrawn, meshReleased, sameMeshId: reuseRight.id === reuseLeft.id, leftFirst, rightFirst, leftSecond, rightSecond, busyWhileUsed, textureReleased, sameTextureId: reuseBlue.id === reuseRed.id, red: redRead, blue: blueRead };
    // Procedural noise-source scatter field: solve alpha at the centre pixel
    // and compare with the reference marcher sampling the exact same noise
    // texture bytes with the density recipe.
    const fieldShot = async (withWall, withField, offset) => {
      noiseFieldScene(engine, withWall, withField, offset);
      const currentPlan = engine.renderPlan();
      const shot = await capture(engine, backend, `field-${withWall ? "wall" : "dark"}-${withField ? "on" : "off"}`);
      const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
      const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
      const taken = { plan: currentPlan, centre: centrePixel(shot, frameWidth, frameHeight), frameWidth, frameHeight };
      // while the field's scene still stands, the same centre ray marched with the engine's
      // own density: what sampleScatter computes for a point, asked through the scatter_density
      // export in the world frame sampleScatter speaks of (the plan's frame moved by the
      // render origin). The shader is later held to it as to the reference, and the engine to
      // the reference step by step
      if (withField && !withWall) taken.engine = engineMarch(engine, taken);
      return taken;
    };
    const fieldOffset = [0.25, -0.15];
    const fieldDark = await fieldShot(false, true, fieldOffset);
    const fieldWall = await fieldShot(true, true, fieldOffset);
    const fieldBareDark = await fieldShot(false, false, fieldOffset);
    const fieldBareWall = await fieldShot(true, false, fieldOffset);
    let fieldAlphaSum = 0;
    let fieldAlphaCount = 0;
    for (let channel = 0; channel < 3; channel += 1) {
      const wall = toRadiance(fieldBareWall.centre[channel]);
      const dark = toRadiance(fieldBareDark.centre[channel]);
      if (wall - dark > 0.05) {
        fieldAlphaSum += 1 - (toRadiance(fieldWall.centre[channel]) - toRadiance(fieldDark.centre[channel])) / (wall - dark);
        fieldAlphaCount += 1;
      }
    }
    const fieldDensity = {
      measured: fieldAlphaSum / Math.max(fieldAlphaCount, 1),
      expected: fieldAlpha(fieldDark.plan, Math.floor(fieldDark.frameWidth / 2), Math.floor(fieldDark.frameHeight / 2), fieldDark.frameWidth, fieldDark.frameHeight),
    };
    // the shader against the engine's own density on the same ray and steps, and the engine
    // against the reference step by step (the march was taken with the dark shot)
    const fieldDensityEngine = { measured: fieldDensity.measured, expected: fieldDark.engine.alpha };
    const fieldDensitySteps = { max: fieldDark.engine.steps.max, at: fieldDark.engine.steps.at };
    // Multiple scattering & powder on a procedural noise field (fieldLight):
    // compare centre-pixel volume radiance against the independent JS marcher
    // with scatterOctaves 4 vs 1 (back-lit shadow lifted) and powder 0.7 vs 0
    // (front-lit dense edge darkened).
    const fieldLightProbe = async (cfg) => {
      const renderOne = async (withField) => {
        engine.reset(98);
        const holder = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.02, 0.02, 0.02], color: 0xffffff }).lastSpawned;
        engine.opacity(holder, 0);
        if (withField) {
          engine.scatter({
            target: holder,
            source: "noise",
            octaves: 3,
            frequency: 0.45,
            seed: 17,
            coverage: 0.85,
            detail: 0.2,
            warp: 0.2,
            baseFeather: 0.1,
            density: 2.0,
            centre: [0, 0, 0],
            halfExtent: [2, 1.5, 2],
            extinction: 2.0,
            emission: 1,
            anisotropy: 0.45,
            lightSteps: 6,
            edgeFade: 0.05,
            scatterOctaves: cfg.scatterOctaves,
            powder: cfg.powder,
            ambientGradient: 0,
            normalShading: cfg.normalShading,
            rim: cfg.rim,
          });
        }
        engine.camera([0, 0.2, 5], [0, 0.2, 0]);
        engine.light(cfg.light, 0xfff1d6);
        engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0 });
        const plan = engine.renderPlan();
        const shot = await capture(engine, backend);
        const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
        const frameHeight = backend === "webgl2" ? gl.drawingBufferHeight : standin.height;
        return { plan, centre: centrePixel(shot, frameWidth, frameHeight), frameWidth, frameHeight };
      };
      const lit = await renderOne(true);
      const bare = await renderOne(false);
      const cx = Math.floor(lit.frameWidth / 2);
      const cy = Math.floor(lit.frameHeight / 2);
      const alpha = fieldAlpha(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const measured = [0, 1, 2].map((channel) => toRadiance(lit.centre[channel]) - (1 - alpha) * toRadiance(bare.centre[channel]));
      const expected = fieldRadiance(lit.plan, cx, cy, lit.frameWidth, lit.frameHeight);
      const mean = (values) => (values[0] + values[1] + values[2]) / 3;
      return { measured: mean(measured), expected: mean(expected) };
    };
    const flSingle = await fieldLightProbe({ scatterOctaves: 1, powder: 0, light: [0, 0.2, -6] });
    const flMulti = await fieldLightProbe({ scatterOctaves: 4, powder: 0, light: [0, 0.2, -6] });
    const flNoPowder = await fieldLightProbe({ scatterOctaves: 2, powder: 0, light: [0, 0.2, 10] });
    const flPowder = await fieldLightProbe({ scatterOctaves: 2, powder: 0.7, light: [0, 0.2, 10] });
    const fieldLight = {
      single: flSingle,
      multi: flMulti,
      noPowder: flNoPowder,
      powder: flPowder,
    };
    // The normal terms on a noise field (fieldNormals): its density is a
    // function, so the gradient is three forward differences. Lit from behind,
    // the shaped field reads as its marcher does and differs from the plain
    // one; with the light at the camera nothing faces it from behind, so the
    // rim changes nothing there
    const fnBack = await fieldLightProbe({ scatterOctaves: 1, powder: 0, light: [0, 0.2, -6], normalShading: 1, rim: 1 });
    const fnFrontPlain = await fieldLightProbe({ scatterOctaves: 1, powder: 0, light: [0, 0.2, 5] });
    const fnFrontRim = await fieldLightProbe({ scatterOctaves: 1, powder: 0, light: [0, 0.2, 5], rim: 1 });
    const fieldNormals = {
      back: fnBack,
      plain: flSingle,
      front: fnFrontRim,
      frontPlain: fnFrontPlain,
    };
    // In-volume aerial perspective (fieldHaze): a black, optically opaque thin
    // noise slab at depths 4 and 14 reads the exact surface-haze closed form
    // toward the horizon sky colour (tolerance 5%), and 0 with haze off.
    const fieldHazeProbe = async (slabZ, hazeStrength) => {
      engine.reset(99);
      const holder = engine.spawn({ shape: "orb", position: [0, 0, slabZ], scale: [0.02, 0.02, 0.02], color: 0x000000 }).lastSpawned;
      engine.opacity(holder, 0);
      engine.scatter({
        target: holder,
        source: "noise",
        octaves: 2,
        frequency: 0.25,
        seed: 7,
        coverage: 1.0,
        detail: 0,
        warp: 0,
        baseFeather: 0.01,
        density: 8.0,
        centre: [0, 0, slabZ],
        halfExtent: [3, 2, 0.1],
        extinction: 8.0,
        emission: 1,
        edgeFade: 0,
      });
      engine.camera([0, 0, 12], [0, -0.35, 0]);
      engine.light([0, 12, 12], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x4060a0, ambientIntensity: 0.8, haze: hazeStrength, hazeDistance: 8 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return patchRadiance(shot, [Math.floor(plan.width / 2), Math.floor(plan.height / 2)]);
    };
    const fhChannels = [0x40 / 255, 0x60 / 255, 0xa0 / 255].map((c, index) => Math.pow(c, 2.2) * 0.8 * 1.45 + [0.18, 0.24, 0.34][index]);
    const fhSky = fhChannels.reduce((sum, channel) => sum + channel, 0) / 3;
    const fhExpected = (depth) => {
      const amt = 0.8 * (1 - Math.exp(-depth / 8));
      return unaces(fhChannels.reduce((sum, channel) => sum + aces(amt * channel), 0) / 3);
    };
    const fhNear = await fieldHazeProbe(8, 0.8);
    const fhFar = await fieldHazeProbe(-2, 0.8);
    const fhOff = await fieldHazeProbe(-2, 0);
    const fieldHaze = {
      near: fhNear,
      far: fhFar,
      off: fhOff,
      expectedNear: fhExpected(3.92),
      expectedFar: fhExpected(13.92),
      sky: fhSky,
    };
    // Half-resolution noise volume with depth-aware bilateral upsample
    // (volumeHalfRes): compare 0.5x against 1.0x reference with a foreground
    // occluder box in front of the field to check both mean fidelity and
    // absence of bleeding onto the occluder edge.
    const halfResScene = () => {
      engine.reset(100);
      const holder = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.02, 0.02, 0.02], color: 0xf4f7fc }).lastSpawned;
      engine.opacity(holder, 0);
      engine.scatter({
        target: holder,
        source: "noise",
        octaves: 4,
        frequency: 0.35,
        seed: 23,
        coverage: 0.68,
        detail: 0.3,
        warp: 0.15,
        baseFeather: 0.15,
        density: 2.0,
        centre: [0, 0, 0],
        halfExtent: [3, 1.8, 3],
        extinction: 1.8,
        emission: 1,
        anisotropy: 0.5,
        lightSteps: 6,
        edgeFade: 0.1,
        scatterOctaves: 3,
        powder: 0.3,
        ambientGradient: 0.5,
      });
      const occluder = engine.spawn({ shape: "cube", position: [-1.1, 0, 3.2], scale: [0.55, 0.55, 0.2], color: 0x10141c }).lastSpawned;
      engine.material(occluder, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.camera([0, 0.4, 6.5], [0, 0, 0]);
      engine.light([-4, 5, -5], 0xffe4b8);
      engine.environment({ exposure: 0.9, ambientColor: 0x6080c0, ambientIntensity: 0.8, haze: 0.35, hazeDistance: 12 });
    };
    const activeRenderer = backend === "webgl2" ? glRenderer : gpu;
    halfResScene();
    activeRenderer.setQuality({ volumeResolution: 1.0, volumeSteps: 64 });
    const fullVol = await capture(engine, backend);
    activeRenderer.setQuality({ volumeResolution: 0.5, volumeSteps: 64 });
    const halfResApplied = [activeRenderer.features.volumeResolution, activeRenderer.features.volumeSteps];
    const halfVol = await capture(engine, backend);
    const halfPlan = engine.renderPlan();
    activeRenderer.setQuality({ volumeResolution: 1.0, volumeSteps: 48 });
    let halfDiffSum = 0;
    const totalPixels = fullVol.length / 4;
    for (let p = 0; p < totalPixels; p += 1) {
      for (let c = 0; c < 3; c += 1) halfDiffSum += Math.abs(fullVol[p * 4 + c] - halfVol[p * 4 + c]);
    }
    const occPt = project(halfPlan, [-1.1, 0, 3.4]);
    let edgeDiffSum = 0;
    let edgeCount = 0;
    for (let dy = -3; dy <= 3; dy += 1) {
      for (let dx = -3; dx <= 3; dx += 1) {
        const px = Math.min(Math.max(occPt[0] + dx, 0), width - 1);
        const py = Math.min(Math.max(occPt[1] + dy, 0), height - 1);
        const idx = (py * width + px) * 4;
        for (let c = 0; c < 3; c += 1) edgeDiffSum += Math.abs(fullVol[idx + c] - halfVol[idx + c]);
        edgeCount += 3;
      }
    }
    const volumeHalfRes = {
      meanDiff: halfDiffSum / (totalPixels * 3),
      edgeBleed: edgeDiffSum / Math.max(edgeCount, 1),
      applied: halfResApplied,
    };
    // The grain of a half resolution noise volume (C2 / VOL-2, V2 work package
    // 5.6c): the stepping's jitter leaves a woven pattern in the half resolution
    // target that the upsampling carries into the frame. With volumeDenoise on
    // the target goes through a joint bilateral filter first. The full
    // resolution frame under a gaussian of two pixels stands in for the volume
    // without its noise (its own grain, about 3 levels a pixel, falls under half
    // a level, and a 9x9 mean would have blurred what the filter is accused of
    // blurring). 1) grain: the laplacian's rms in the cloud's body falls to
    // half. 2) truth: the body's error against that reference falls to 35% of
    // the unfiltered frame's. 3) structure: what the frame still changes over
    // six pixels keeps 96% of the reference's own, so it was not real detail
    // that was filtered. The last two are what tells the joint filter from the
    // kernel alone (38% and 95%): at the box's own hard edge the two differ by a
    // few levels on one texel either way, and the half resolution grid limits
    // both. 4) place: the body's level, the cloud's top edge and the occluder
    // stay.
    const volumeDenoise = await (async () => {
      halfResScene();
      const shotAt = async (quality, tag) => {
        activeRenderer.setQuality(quality);
        const shot = await capture(engine, backend, `vol-denoise-${tag}`);
        return { shot, feature: activeRenderer.features.volumeDenoise };
      };
      const full = await shotAt({ volumeResolution: 1.0, volumeSteps: 64 }, "full");
      const plain = await shotAt({ volumeResolution: 0.5, volumeSteps: 64 }, "plain");
      const lever = await shotAt({ volumeResolution: 0.5, volumeSteps: 64, volumeDenoise: true }, "lever");
      activeRenderer.setQuality({ volumeResolution: 1.0, volumeSteps: 48 });
      const luma = (shot, x, y) => {
        const at = (y * width + x) * 4;
        return 0.299 * shot[at] + 0.587 * shot[at + 1] + 0.114 * shot[at + 2];
      };
      const smooth = new Float32Array(width * height);
      let weights = 0;
      for (let dy = -4; dy <= 4; dy += 1) {
        for (let dx = -4; dx <= 4; dx += 1) weights += Math.exp(-(dx * dx + dy * dy) / 8);
      }
      for (let y = 4; y < height - 4; y += 1) {
        for (let x = 4; x < width - 4; x += 1) {
          let sum = 0;
          for (let dy = -4; dy <= 4; dy += 1) {
            for (let dx = -4; dx <= 4; dx += 1) {
              sum += Math.exp(-(dx * dx + dy * dy) / 8) * luma(full.shot, x + dx, y + dy);
            }
          }
          smooth[y * width + x] = sum / weights;
        }
      }
      const read = (frame, x, y) => (frame === null ? smooth[y * width + x] : luma(frame, x, y));
      // the cloud's body right of the occluder
      const body = [350, 285, 580, 320];
      const reading = (frame) => {
        let sum = 0;
        let count = 0;
        let laplace = 0;
        let error = 0;
        let contrast = 0;
        let contrasts = 0;
        for (let y = body[1]; y < body[3]; y += 1) {
          for (let x = body[0]; x < body[2]; x += 1) {
            const a = read(frame, x, y);
            sum += a;
            count += 1;
            laplace += (read(frame, x - 1, y) + read(frame, x + 1, y) - 2 * a) ** 2 +
              (read(frame, x, y - 1) + read(frame, x, y + 1) - 2 * a) ** 2;
            const difference = a - smooth[y * width + x];
            error += difference * difference;
            if (x + 6 < body[2] && y + 6 < body[3]) {
              contrast += Math.abs(a - read(frame, x + 6, y)) + Math.abs(a - read(frame, x, y + 6));
              contrasts += 2;
            }
          }
        }
        // the top edge: per column, the first row from above where the frame passes half the body's level
        const half = sum / count / 2;
        let place = 0;
        let rough = 0;
        let previous = null;
        for (let x = 350; x < 600; x += 1) {
          let y = 200;
          while (y < 300 && read(frame, x, y) < half) y += 1;
          place += y;
          if (previous !== null) rough += (y - previous) ** 2;
          previous = y;
        }
        return { mean: sum / count, laplace: Math.sqrt(laplace / (2 * count)), error: Math.sqrt(error / count), contrast: contrast / contrasts, edge: place / 250, roughness: Math.sqrt(rough / 249) };
      };
      const fullReading = reading(full.shot);
      const plainReading = reading(plain.shot);
      const leverReading = reading(lever.shot);
      const reference = reading(null);
      // the cloud in the three half resolution texels right of the occluder's edge
      const beside = (shot) => {
        let sum = 0;
        let count = 0;
        for (let y = 276; y < 312; y += 1) {
          for (let x = 336; x < 342; x += 1) {
            sum += luma(shot, x, y);
            count += 1;
          }
        }
        return sum / count;
      };
      // the occluder's face, where no volume is drawn
      let boxShift = 0;
      for (let y = 276; y < 312; y += 1) {
        for (let x = 224; x < 324; x += 1) boxShift += Math.abs(luma(lever.shot, x, y) - luma(plain.shot, x, y));
      }
      return {
        fullLaplace: fullReading.laplace,
        plainLaplace: plainReading.laplace,
        leverLaplace: leverReading.laplace,
        referenceLaplace: reference.laplace,
        plainError: plainReading.error,
        leverError: leverReading.error,
        fullError: fullReading.error,
        plainContrast: plainReading.contrast,
        leverContrast: leverReading.contrast,
        referenceContrast: reference.contrast,
        plainMean: plainReading.mean,
        leverMean: leverReading.mean,
        plainEdge: plainReading.edge,
        leverEdge: leverReading.edge,
        plainRoughness: plainReading.roughness,
        leverRoughness: leverReading.roughness,
        referenceRoughness: reference.roughness,
        besidePlain: beside(plain.shot),
        besideLever: beside(lever.shot),
        boxShift: boxShift / (36 * 100),
        featureOn: lever.feature,
        featureOff: plain.feature,
      };
    })();
    // A baked occlusion map reaches the surface: the floor of a corner mesh
    // (a wall in the z = 0 plane, a floor from z = 0.1 to 2.1, split uv
    // layout) carries the map painted from its own bake. Under ambient light
    // alone a point near the wall is darker than one far from it, in the ratio
    // of the two texels; under the key light alone the map changes nothing.
    const cornerVertex = (p, n, uv) => [...p, ...n, ...uv];
    const cornerVertices = [
      cornerVertex([0, 0, 0.1], [0, 1, 0], [0, 0]), cornerVertex([2, 0, 0.1], [0, 1, 0], [1, 0]), cornerVertex([2, 0, 2.1], [0, 1, 0], [1, 0.5]), cornerVertex([0, 0, 2.1], [0, 1, 0], [0, 0.5]),
      cornerVertex([-1, 0, 0], [0, 0, 1], [0, 0.5]), cornerVertex([3, 0, 0], [0, 0, 1], [1, 0.5]), cornerVertex([3, 2.1, 0], [0, 0, 1], [1, 1]), cornerVertex([-1, 2.1, 0], [0, 0, 1], [0, 1]),
    ].flat();
    const bakeMap = {};
    {
      engine.reset(91);
      const cornerMesh = engine.uploadMesh(cornerVertices, [0, 1, 2, 0, 2, 3, 4, 7, 6, 4, 6, 5]);
      const baked = engine.bakeMesh(cornerMesh.id, { ao: true, rays: 32, seed: 3 });
      const painted = engine.paint({ meshId: cornerMesh.id, channel: "ao", resolution: 32 });
      const floor = engine.spawnMesh({ meshId: cornerMesh.id, position: [0, 0, 0], scale: [1, 1, 1], color: 0x808080 }).lastSpawned;
      engine.material(floor, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.camera([1, 2.6, 4.2], [1, 0, 0.9]);
      const near = [1, 0, 0.3];
      const far = [1, 0, 1.9];
      const shot = async (light, ambient, withMap) => {
        engine.environment({ aoStrength: 0, ambientColor: 0xffffff, ambientIntensity: ambient, ssrStrength: 0 });
        engine.light([1, 4, 3], light);
        if (withMap) engine.aoTexture(floor, painted.id);
        else engine.aoTexture(floor, 0);
        const frame = await capture(engine, backend);
        const plan = engine.renderPlan();
        return { near: patchRadiance(frame, project(plan, near)), far: patchRadiance(frame, project(plan, far)) };
      };
      const shadeMap = await shot(0x000000, 1, true);
      const shadeBare = await shot(0x000000, 1, false);
      const litMap = await shot(0xfff1d6, 0, true);
      const litBare = await shot(0xfff1d6, 0, false);
      // the texels the two points sample: v runs from the wall (0) outwards
      // the manifest lists the textures an entity draws
      engine.aoTexture(floor, painted.id);
      const manifestTexture = engine.installManifest().textures.find((texture) => texture.id === painted.id);
      const mapTexel = (z) => manifestTexture.pixels[(Math.floor(((z - 0.1) / 2) * 32) * 32 + 16) * 4] / 255;
      // the map darkens the diffuse albedo alone; the specular environment share stays
      const bakeCamera = [1, 2.6, 4.2];
      const shares = (point) => {
        const view = [bakeCamera[0] - point[0], bakeCamera[1] - point[1], bakeCamera[2] - point[2]];
        const env = envBRDF(1, view[1] / Math.hypot(...view));
        const fenv = clamp(0.04 * env[0] + env[1], 0, 1);
        return { diffuse: albedo * 0.65 * (1 - fenv), fenv };
      };
      const nearShares = shares(near);
      const farShares = shares(far);
      // patchRadiance is one luminance per point
      bakeMap.ambient = shadeMap.near / shadeMap.far;
      bakeMap.expected = ((nearShares.diffuse * mapTexel(0.3) + nearShares.fenv) / (nearShares.diffuse + nearShares.fenv)) / ((farShares.diffuse * mapTexel(1.9) + farShares.fenv) / (farShares.diffuse + farShares.fenv));
      bakeMap.bare = shadeBare.near / shadeBare.far;
      bakeMap.direct = Math.abs(litMap.near - litBare.near) / litBare.near;
      bakeMap.texels = [mapTexel(0.3), mapTexel(1.9)];
      bakeMap.raw = { shadeMap, shadeBare, litMap, litBare, baked: baked.lastError, painted: painted.code };
    }
    // Static accumulation. The plain frame of this scene is a direct render
    // with the canvas's own 4x multisampling and nothing else.
    stillScene(engine, Math.PI * 50 / 180);
    const stillPlain = await capture(engine, backend, "still-plain");
    const stillPlan = engine.renderPlan();
    const stillAa = await capture(engine, backend, "still-aa", [16, 0, 1]);
    // with the antialias lever on, the still's last present skips the edge filter: the
    // accumulated samples already carry the coverage, and a directional blur over them
    // would only move it (5.6d)
    const stillRenderer = backend === "webgl2" ? glRenderer : gpu;
    stillRenderer.setQuality({ antialias: true });
    const stillFiltered = await capture(engine, backend, "still-aa-lever", [16, 0, 1]);
    stillRenderer.setQuality({ antialias: false });
    const filteredEdge = edgeError(stillFiltered, stillPlan, Math.PI * 50 / 180);
    const stillAgain = await capture(engine, backend, null, [16, 0, 1]);
    const stillRestored = await capture(engine, backend, null);
    const plainEdge = edgeError(stillPlain, stillPlan, Math.PI * 50 / 180);
    const aaEdge = edgeError(stillAa, stillPlan, Math.PI * 50 / 180);
    const faceLevel = (pixels) => centreRadiance(pixels);
    const maxDiff = (p, q) => { let worst = 0; for (let i = 0; i < p.length; i += 1) worst = Math.max(worst, Math.abs(p[i] - q[i])); return worst; };
    stillScene(engine, 0);
    const dofPlan = engine.renderPlan();
    const aperture = 0.035;
    const focus = 3;
    const dofSharp = edgeProfile(await capture(engine, backend, "still-dof-sharp", [32, 0, 1]), dofPlan, null, 0);
    const dofNear = edgeProfile(await capture(engine, backend, "still-dof-near", [32, aperture, focus]), dofPlan, null, aperture * dofPlan.camera.focal / focus * Math.abs(1 - focus / stillDepth) * height / 2);
    const dofWide = edgeProfile(await capture(engine, backend, "still-dof-wide", [32, 2 * aperture, focus]), dofPlan, null, 2 * aperture * dofPlan.camera.focal / focus * Math.abs(1 - focus / stillDepth) * height / 2);
    const dofFocus = edgeProfile(await capture(engine, backend, "still-dof-focus", [32, aperture, stillDepth]), dofPlan, null, aperture);
    const discRadius = (value) => 2 * Math.sqrt(Math.max(value.variance - dofSharp.variance, 0));
    const expectedRadius = aperture * dofPlan.camera.focal / focus * Math.abs(1 - focus / stillDepth) * height / 2;
    // Depth of field in playback: the same slab and the same closed form, through
    // the post chain's half-resolution gather instead of 32 accumulated samples
    const lensAperture = 0.12;
    const lensClosedForm = (open) => open * dofPlan.camera.focal / focus * Math.abs(1 - focus / stillDepth) * height / 2;
    const lensEnvironment = { ...dofPlan.environment };
    for (const key of Object.keys(lensEnvironment)) if (typeof lensEnvironment[key] === "string" && lensEnvironment[key].startsWith("#")) lensEnvironment[key] = Number.parseInt(lensEnvironment[key].slice(1), 16);
    // the sharp reference goes through the same offscreen path: with every effect off the
    // frame is presented straight from the multisampled target, and a resolve averages
    // linear radiance where the direct path averages tone-mapped samples. The aperture is
    // a twentieth of the measured one, so the path is taken and the disc is a twentieth of
    // a pixel: under what the gather and the composite respond to
    engine.environment({ ...lensEnvironment, aperture: lensAperture / 20, focus });
    const lensSharp = edgeProfile(await capture(engine, backend, "lens-sharp"), dofPlan, null, 0);
    engine.environment({ ...lensEnvironment, aperture: lensAperture, focus });
    const lensNear = edgeProfile(await capture(engine, backend, "lens-near"), dofPlan, null, lensClosedForm(lensAperture));
    engine.environment({ ...lensEnvironment, aperture: 2 * lensAperture, focus });
    const lensWide = edgeProfile(await capture(engine, backend, "lens-wide"), dofPlan, null, lensClosedForm(2 * lensAperture));
    engine.environment({ ...lensEnvironment, aperture: lensAperture, focus: stillDepth });
    const lensFocus = edgeProfile(await capture(engine, backend, "lens-focus"), dofPlan, null, lensAperture);
    engine.environment(lensEnvironment);
    const lensDisc = (value) => 2 * Math.sqrt(Math.max(value.variance - lensSharp.variance, 0));
    // Space-time structure. The lensing is each backend's own integration of null
    // geodesics, so it is checked against two references that share no code with it:
    // the shadow of a static observer, sin(a) = b_crit * sqrt(1 - 1/D) / D with
    // b_crit = 3*sqrt(3)/2 horizon radii, and a per-pixel image of a smooth
    // accretion disk built from the orbit equation in the orbital plane (Binet)
    // with the Doppler and gravitational shift of a circular Keplerian orbit.
    const smoothstep = (low, high, value) => {
      const t = Math.min(1, Math.max(0, (value - low) / (high - low)));
      return t * t * (3 - 2 * t);
    };
    const B_CRIT = (3 * Math.sqrt(3)) / 2;
    // the carrier is hidden: a structure sits on a pose, and matter sits on the structure's carrier
    const structureScene = (engine, distance, lift, disk) => {
      engine.reset(31);
      const body = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
      engine.opacityMode(body, "hidden");
      engine.spaceTime({ target: body, radius: 0.5 });
      if (disk) engine.celestial({ target: body, inner: 3, outer: 9, brightness: 0.08, turbulence: 0 });
      engine.cameraFocal([0, lift, distance * 0.5], [0, 0, 0], 2.2);
      engine.light([0, 12, 0.001], 0x000000);
      // environment() replaces the whole set, so the scene passes all of it
      engine.environment({ bloomStrength: 0, exposure: 1, skyBackground: disk ? 0 : 1, ambientColor: 0xffffff, ambientIntensity: 1 });
    };
    const vsub = (a, b) => a.map((value, index) => value - b[index]);
    const vadd = (a, b) => a.map((value, index) => value + b[index]);
    const vscale = (a, factor) => a.map((value) => value * factor);
    const vdot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    const vcross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
    const vnorm = (a) => vscale(a, 1 / Math.sqrt(vdot(a, a)));
    const planckColour = (t) => {
      const tt = t * t;
      const u = (0.860117757 + 1.54118254e-4 * t + 1.28641212e-7 * tt) / (1 + 8.42420235e-4 * t + 7.08145163e-7 * tt);
      const v = (0.317398726 + 4.22806245e-5 * t + 4.20481691e-8 * tt) / (1 - 2.89741816e-5 * t + 1.61456053e-7 * tt);
      const d = 2 * u - 8 * v + 4;
      const x = 3 * u / d;
      const y = 2 * v / d;
      const bigX = x / y;
      const bigZ = (1 - x - y) / y;
      const colour = [3.2406 * bigX - 1.5372 - 0.4986 * bigZ, -0.9689 * bigX + 1.8758 + 0.0415 * bigZ, 0.0557 * bigX - 0.2040 + 1.0570 * bigZ].map((value) => Math.max(value, 0));
      const peak = Math.max(...colour, 1e-4);
      return colour.map((value) => value / peak);
    };
    // One camera ray in horizon radii: the impact parameter of a static observer,
    // then the orbit equation from the camera inward until it crosses the disk plane.
    const orbitReference = (o, dir, diskInner, diskOuter, temperature) => {
      const dist = Math.sqrt(vdot(o, o));
      const radial = vscale(o, 1 / dist);
      const along = vdot(dir, radial);
      const tangent = vsub(dir, vscale(radial, along));
      const sinA = Math.sqrt(vdot(tangent, tangent));
      if (sinA < 1e-9) return { captured: true };
      const b = (dist * sinA) / Math.sqrt(1 - 1 / dist);
      const side = vscale(tangent, 1 / sinA);
      const axis = vnorm(vcross(radial, side));
      // the physical photon runs the other way along the same orbit
      const momentum = -b * vdot(axis, [0, 1, 0]);
      const node = vnorm(vcross(axis, [0, 1, 0]));
      const first = Math.atan2(vdot(side, node), vdot(radial, node));
      const nodes = [first, first + Math.PI, first + 2 * Math.PI].filter((angle) => angle > 1e-6);
      let u = 1 / dist;
      let slope = Math.sqrt(Math.max(1 / (b * b) - u * u * (1 - u), 0));
      let phi = 0;
      const slopeAt = (value, rate) => [rate, -value + 1.5 * value * value];
      for (let step = 0; step < 20000; step += 1) {
        const next = nodes.find((angle) => angle > phi + 1e-9);
        const stride = next !== undefined && next - phi < 0.01 ? next - phi : 0.01;
        const [k1u, k1s] = slopeAt(u, slope);
        const [k2u, k2s] = slopeAt(u + 0.5 * stride * k1u, slope + 0.5 * stride * k1s);
        const [k3u, k3s] = slopeAt(u + 0.5 * stride * k2u, slope + 0.5 * stride * k2s);
        const [k4u, k4s] = slopeAt(u + stride * k3u, slope + stride * k3s);
        u += (stride / 6) * (k1u + 2 * k2u + 2 * k3u + k4u);
        slope += (stride / 6) * (k1s + 2 * k2s + 2 * k3s + k4s);
        phi += stride;
        if (u > 1) return { captured: true };
        if (slope < 0 && u * dist < 0.02 && phi > Math.PI) return { captured: false };
        if (next !== undefined && Math.abs(phi - next) < 1e-9) {
          const r = 1 / u;
          if (r < diskInner || r > diskOuter) continue;
          const omega = 1 / Math.sqrt(2 * r * r * r);
          const timeDilation = 1 / Math.sqrt(Math.max(1 - 1.5 / r, 0.05));
          const shift = Math.min(1 / (timeDilation * Math.sqrt(1 - 1 / dist) * Math.max(1 - omega * momentum, 0.05)), 8);
          const tau = Math.pow(r / diskInner, -0.75) * Math.pow(Math.max(1 - Math.sqrt(diskInner / r), 0), 0.25) / 0.488;
          const fade = 1 - smoothstep(0.9 * diskOuter, diskOuter, r);
          const energy = Math.min((tau * shift) ** 4 * 1.1 * fade, 4096);
          return { captured: false, far: phi > Math.PI / 2, shift, energy, colour: planckColour(temperature * tau * shift) };
        }
      }
      return { captured: false };
    };
    const frameWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
    // the pixels in a 3 px band around the shadow's expected edge: every black one lies
    // within it, and so does the nearest lit one
    const shadowBand = (shot, expected) => {
      let farthestBlack = 0;
      let nearestLit = Infinity;
      let litInBand = 0;
      let blackInBand = 0;
      for (let y = 0; y < height; y += 1) {
        for (let x = 0; x < frameWidth; x += 1) {
          const d = Math.hypot(x + 0.5 - frameWidth / 2, y + 0.5 - height / 2);
          if (d > expected + 3 || d < expected - 3) continue;
          const base = (y * frameWidth + x) * 4;
          if (shot[base] === 0 && shot[base + 1] === 0 && shot[base + 2] === 0) {
            farthestBlack = Math.max(farthestBlack, d);
            blackInBand += 1;
          } else {
            nearestLit = Math.min(nearestLit, d);
            litInBand += 1;
          }
        }
      }
      // JSON turns Infinity into null on the way out of the page, so an empty band is reported, never thrown
      return { expected, low: Number.isFinite(nearestLit) ? nearestLit : null, high: farthestBlack, lit: litInBand, black: blackInBand };
    };
    const shadowRadius = (distance) => {
      const sin = (B_CRIT * Math.sqrt(1 - 1 / distance)) / distance;
      return 2.2 * (height / 2) * Math.tan(Math.asin(sin));
    };
    const spaceTime = {};
    for (const [label, distance] of [["near", 6], ["mid", 13], ["far", 30]]) {
      structureScene(engine, distance, 0, false);
      const shot = await capture(engine, backend, `structure-shadow-${label}`);
      spaceTime[label] = shadowBand(shot, shadowRadius(distance));
    }
    structureScene(engine, 13, 1.5, true);
    const diskShot = await capture(engine, backend, "structure-disk");
    const diskPlan = engine.renderPlan();
    const diskWidth = backend === "webgl2" ? gl.drawingBufferWidth : standin.width;
    const vec = (value) => [value.x, value.y, value.z];
    const diskForward = vnorm(vsub(vec(diskPlan.camera.target), vec(diskPlan.camera.position)));
    const diskRight = vnorm(vcross(diskForward, [0, 1, 0]));
    const diskUp = vcross(diskRight, diskForward);
    const diskEye = vscale(vec(diskPlan.camera.position), 2);
    const celestialDisk = { pixels: 0, far: 0, captured: 0, litCaptured: 0, meanError: 0, maxError: 0, off: 0, left: 0, right: 0, leftReference: 0, rightReference: 0, shiftMin: Infinity, shiftMax: 0 };
    for (let y = 0; y < height; y += 1) {
      for (let x = 0; x < diskWidth; x += 1) {
        const ndcX = ((x + 0.5) / diskWidth) * 2 - 1;
        const ndcY = 1 - ((y + 0.5) / height) * 2;
        const dir = vnorm(vadd(diskForward, vadd(vscale(diskRight, (ndcX * diskWidth / height) / diskPlan.camera.focal), vscale(diskUp, ndcY / diskPlan.camera.focal))));
        const reference = orbitReference(diskEye, dir, 3, 9, 5500);
        const base = (y * diskWidth + x) * 4;
        const black = diskShot[base] === 0 && diskShot[base + 1] === 0 && diskShot[base + 2] === 0;
        if (reference.captured) {
          celestialDisk.captured += 1;
          if (!black) celestialDisk.litCaptured += 1;
          continue;
        }
        if (!reference.energy) continue;
        celestialDisk.pixels += 1;
        if (reference.far) celestialDisk.far += 1;
        celestialDisk.shiftMin = Math.min(celestialDisk.shiftMin, reference.shift);
        celestialDisk.shiftMax = Math.max(celestialDisk.shiftMax, reference.shift);
        const expected = reference.colour.map((value) => toTonedBytes(value * reference.energy * 0.08));
        const error = (Math.abs(diskShot[base] - expected[0]) + Math.abs(diskShot[base + 1] - expected[1]) + Math.abs(diskShot[base + 2] - expected[2])) / 3;
        celestialDisk.meanError += error;
        celestialDisk.maxError = Math.max(celestialDisk.maxError, error);
        if (error > 8) celestialDisk.off += 1;
        if (y > height * 0.6) {
          const measured = (toRadiance(diskShot[base]) + toRadiance(diskShot[base + 1]) + toRadiance(diskShot[base + 2])) / 3;
          // the receding side averages under one display level, where a single level of rounding moves the
          // radiance read back out of an 8-bit frame by about a quarter, so the reference is read back
          // through the same rounding: unquantised, this ratio read 5.7% high on both backends alike
          const predicted = (toRadiance(Math.min(255, Math.round(expected[0]))) + toRadiance(Math.min(255, Math.round(expected[1]))) + toRadiance(Math.min(255, Math.round(expected[2])))) / 3;
          if (x < diskWidth / 2) { celestialDisk.left += measured; celestialDisk.leftReference += predicted; }
          else { celestialDisk.right += measured; celestialDisk.rightReference += predicted; }
        }
      }
    }
    if (!Number.isFinite(celestialDisk.shiftMin)) celestialDisk.shiftMin = null;
    celestialDisk.meanError /= Math.max(celestialDisk.pixels, 1);
    celestialDisk.left /= Math.max(celestialDisk.pixels, 1);
    celestialDisk.right /= Math.max(celestialDisk.pixels, 1);
    celestialDisk.leftReference /= Math.max(celestialDisk.pixels, 1);
    // What is seen through the structure is the scene's own sky, and the stars are the
    // sky's: the ambient colour of the environment reaches the lensed background, a star
    // field lights pixels outside the shadow and none inside it, and the extent of the
    // structure moves the far field without moving the shadow, which belongs to the rays
    // that never come back.
    const skyThrough = async (ambient, stars, extent, plain) => {
      structureScene(engine, 13, 0, false);
      const body = engine.observe().lastSpawned;
      if (extent) engine.spaceTime({ target: body, radius: 0.5, extent });
      if (plain) engine.clearSpaceTime(body);
      engine.environment({ bloomStrength: 0, exposure: 1, skyBackground: stars ? 0 : 1, starField: stars ? 1 : 0, ambientColor: ambient, ambientIntensity: 1 });
      return capture(engine, backend, `structure-sky-${ambient}-${stars}-${extent ?? "default"}-${plain ? "plain" : "lensed"}`);
    };
    const midRadius = shadowRadius(13);
    const overFrame = (shot, visit) => {
      for (let y = 0; y < height; y += 1) {
        for (let x = 0; x < frameWidth; x += 1) {
          const d = Math.hypot(x + 0.5 - frameWidth / 2, y + 0.5 - height / 2);
          const base = (y * frameWidth + x) * 4;
          visit(d, shot[base], shot[base + 1], shot[base + 2], base);
        }
      }
    };
    // an annulus well outside the shadow: 6 to 40 px beyond its edge
    const annulusMean = (shot, channel) => {
      let sum = 0;
      let count = 0;
      overFrame(shot, (d, r, g, b) => {
        if (d < midRadius + 6 || d > midRadius + 40) return;
        sum += [r, g, b][channel];
        count += 1;
      });
      return sum / Math.max(count, 1);
    };
    const red = await skyThrough(0xff0000, false);
    const green = await skyThrough(0x00ff00, false);
    const white = await skyThrough(0xffffff, false);
    const whitePlain = await skyThrough(0xffffff, false, null, true);
    const stars = await skyThrough(0x000000, true);
    const tight = await skyThrough(0xffffff, false, 2);
    let lensedShift = 0;
    let moved = 0;
    overFrame(white, (d, r, g, b, base) => {
      if (d < midRadius + 3) return;
      lensedShift = Math.max(lensedShift, Math.abs(r - whitePlain[base]), Math.abs(g - whitePlain[base + 1]), Math.abs(b - whitePlain[base + 2]));
      if (Math.max(Math.abs(r - tight[base]), Math.abs(g - tight[base + 1]), Math.abs(b - tight[base + 2])) > 2) moved += 1;
    });
    let litInside = 0;
    let litOutside = 0;
    overFrame(stars, (d, r, g, b) => {
      const lit = Math.max(r, g, b) > 6;
      if (d < midRadius - 3) {
        if (lit) litInside += 1;
      } else if (d > midRadius + 3 && lit) {
        litOutside += 1;
      }
    });
    const structureSky = {
      redExcess: annulusMean(red, 0) - annulusMean(red, 1),
      greenExcess: annulusMean(green, 1) - annulusMean(green, 0),
      lensedShift,
      moved,
      litInside,
      litOutside,
      tight: shadowBand(tight, midRadius),
      wide: shadowBand(white, midRadius),
    };
    // Scene geometry through the structure. What stands behind the lens is seen
    // along the direction the bent ray leaves by, read from a probe of the
    // opaque scene drawn from the structure's centre; what stands in front of
    // it is drawn straight over it, and nothing behind it is drawn straight.
    // The reference shares no code with the shader: the orbit equation turned
    // from far past the hole and out again gives each pixel's deflection, the
    // pixel's direction turned by it is tested against the cone the sphere
    // fills seen from the centre, and that image's place is compared with the
    // renderer's. A sphere straight behind forms a ring; moved to the side it
    // breaks into a primary image farther from the axis on its own side and a
    // secondary one on the opposite side.
    const GEOMETRY_DISTANCE = 20;
    const geometryScene = (place, foreground) => {
      engine.reset(31);
      const body = engine.spawn({ shape: "orb", position: [0, 0, 0], scale: [0.1, 0.1, 0.1], color: 0 }).lastSpawned;
      engine.opacityMode(body, "hidden");
      engine.spaceTime({ target: body, radius: 0.5 });
      // a small sphere that only emits, half a horizon radius across, `place` in horizon radii
      const orb = engine.spawn({ shape: "orb", position: vscale(place, 0.5), scale: [0.25, 0.25, 0.25], color: 0xff0000 }).lastSpawned;
      engine.material(orb, { emissive: 2 });
      let slab = null;
      if (foreground) {
        // 5.4 units from the camera: the outline of its image, corners and all, stays within 80 px of where its centre projects
        slab = [-2.2, 0.9, 4.6];
        const front = engine.spawn({ shape: "cube", position: slab, scale: [0.5, 0.5, 0.5], color: 0x00ff00 }).lastSpawned;
        engine.material(front, { emissive: 1 });
      }
      engine.cameraFocal([0, 0, GEOMETRY_DISTANCE * 0.5], [0, 0, 0], 2.2);
      engine.light([0, 12, 0.001], 0x000000);
      engine.environment({ bloomStrength: 0, exposure: 1, skyBackground: 0, starField: 0, ambientColor: 0x000000, ambientIntensity: 0 });
      return slab;
    };
    // the deflection of a ray of impact parameter b in horizon radii: the orbit
    // equation turned from far out past the hole and out again, less the pi of
    // a straight line; null for a ray that never leaves
    const orbitDeflection = (b) => {
      let u = 1e-4;
      let slope = Math.sqrt(Math.max(1 / (b * b) - u * u * (1 - u), 0));
      let phi = 0;
      const rate = (value, flow) => [flow, -value + 1.5 * value * value];
      for (let step = 0; step < 20000; step += 1) {
        const stride = 0.002;
        const [k1u, k1s] = rate(u, slope);
        const [k2u, k2s] = rate(u + 0.5 * stride * k1u, slope + 0.5 * stride * k1s);
        const [k3u, k3s] = rate(u + 0.5 * stride * k2u, slope + 0.5 * stride * k2s);
        const [k4u, k4s] = rate(u + stride * k3u, slope + stride * k3s);
        u += (stride / 6) * (k1u + 2 * k2u + 2 * k3u + k4u);
        slope += (stride / 6) * (k1s + 2 * k2s + 2 * k3s + k4s);
        phi += stride;
        if (u > 1) return null;
        // the straight line through the same start and end points sweeps less than pi by the angle it makes there
        if (slope < 0 && u < 1e-4) return phi + Math.asin(Math.min(u * b, 1)) + Math.asin(Math.min(1e-4 * b, 1)) - Math.PI;
      }
      return null;
    };
    // the angle a ray of impact parameter b sweeps from the camera's radius, coming in, to far out again, leaving: null for a ray that never leaves. It is what turns the ray after it has left the camera; the angle a straight line from the same place sweeps is taken off it below
    const orbitSweep = (b) => {
      let u = 1e-4;
      let slope = Math.sqrt(Math.max(1 / (b * b) - u * u * (1 - u), 0));
      let phi = 0;
      let toCamera = null;
      const rate = (value, flow) => [flow, -value + 1.5 * value * value];
      for (let step = 0; step < 40000; step += 1) {
        const stride = 0.001;
        const [k1u, k1s] = rate(u, slope);
        const [k2u, k2s] = rate(u + 0.5 * stride * k1u, slope + 0.5 * stride * k1s);
        const [k3u, k3s] = rate(u + 0.5 * stride * k2u, slope + 0.5 * stride * k2s);
        const [k4u, k4s] = rate(u + stride * k3u, slope + stride * k3s);
        const nextU = u + (stride / 6) * (k1u + 2 * k2u + 2 * k3u + k4u);
        const nextSlope = slope + (stride / 6) * (k1s + 2 * k2s + 2 * k3s + k4s);
        if (toCamera === null && nextU >= 1 / GEOMETRY_DISTANCE && slope > 0) toCamera = phi + (stride * (1 / GEOMETRY_DISTANCE - u)) / Math.max(nextU - u, 1e-12);
        u = nextU;
        slope = nextSlope;
        phi += stride;
        if (u > 1) return null;
        if (slope < 0 && u < 1e-4) return phi + Math.asin(Math.min(u * b, 1)) - toCamera;
      }
      return null;
    };
    // a table over impact parameters, from the edge of the shadow out to the camera's radius, the most any direction from it has
    const sweeps = [];
    for (let index = 0; index < 1500; index += 1) {
      const b = B_CRIT * 1.0004 * Math.exp((index / 1499) * Math.log(GEOMETRY_DISTANCE / (B_CRIT * 1.0004)));
      sweeps.push([b, orbitSweep(b)]);
    }
    const sweepOf = (b) => {
      if (b <= sweeps[0][0]) return null;
      const slot = Math.log(b / sweeps[0][0]) / Math.log(sweeps[1][0] / sweeps[0][0]);
      const low = Math.min(Math.floor(slot), sweeps.length - 2);
      if (sweeps[low][1] === null || sweeps[low + 1][1] === null) return null;
      const share = slot - low;
      return sweeps[low][1] * (1 - share) + sweeps[low + 1][1] * share;
    };
    // a table over impact parameters, from the edge of the shadow out to 400 radii
    const deflections = [];
    for (let index = 0; index < 1500; index += 1) {
      const b = B_CRIT * 1.0004 * Math.exp((index / 1499) * Math.log(400 / (B_CRIT * 1.0004)));
      deflections.push([b, orbitDeflection(b)]);
    }
    const deflectionOf = (b) => {
      if (b <= deflections[0][0]) return null;
      const slot = Math.log(b / deflections[0][0]) / Math.log(deflections[1][0] / deflections[0][0]);
      const low = Math.min(Math.floor(slot), deflections.length - 2);
      if (deflections[low][1] === null || deflections[low + 1][1] === null) return null;
      const share = slot - low;
      return deflections[low][1] * (1 - share) + deflections[low + 1][1] * share;
    };
    // the weak field is a check on the deflection table itself (the report holds the closed form)
    const weakDeflection = deflectionOf(300);
    // the coordinate direction a pixel's ray leaves by, as the renderer looks the sky and the scene up by it; null when captured. The pixel's local direction is first the coordinate direction a static observer's ray of that impact parameter has, then the turning left after the camera turns it toward the mass
    const geometryEye = [0, 0, GEOMETRY_DISTANCE];
    const geometryExit = (dir) => {
      const along = vdot(dir, [0, 0, 1]);
      const sinA = Math.sqrt(Math.max(1 - along * along, 0));
      if (sinA < 1e-9) return null;
      // a static observer at D sees a ray of impact parameter b at the local angle sinA = b sqrt(1 - 1 / D + sinA^2 / D) / D
      const b = (GEOMETRY_DISTANCE * sinA) / Math.sqrt(1 - 1 / GEOMETRY_DISTANCE + (sinA * sinA) / GEOMETRY_DISTANCE);
      const swept = sweepOf(b);
      if (swept === null) return null;
      const sinP = Math.min(b / GEOMETRY_DISTANCE, 1);
      const coordinate = Math.asin(sinP);
      const cosCoordinate = Math.sign(along) * Math.sqrt(Math.max(1 - coordinate * coordinate, 0));
      const start = vnorm(vadd(vscale(vnorm(vsub(dir, [0, 0, along])), sinP), vscale([0, 0, 1], cosCoordinate)));
      const turned = swept - (Math.PI - coordinate);
      const outward = vnorm(vsub(geometryEye, vscale(start, vdot(geometryEye, start))));
      return vnorm(vadd(vscale(start, Math.cos(turned)), vscale(outward, -Math.sin(turned))));
    };
    const geometryDir = (x, y) => {
      const ndcX = ((x + 0.5) / frameWidth) * 2 - 1;
      const ndcY = 1 - ((y + 0.5) / height) * 2;
      return vnorm([ndcX * frameWidth / height / 2.2, ndcY / 2.2, -1]);
    };
    const geometryShadow = shadowRadius(GEOMETRY_DISTANCE);
    const redAt = (shot, x, y) => {
      const base = (y * frameWidth + x) * 4;
      return shot[base] > 64 && shot[base + 1] < 24 && shot[base + 2] < 24;
    };
    // from just outside the shadow outward along an azimuth: the run of pixels
    // that pass `test`, as the first and the last step of it
    const ringWalk = (test, azimuth) => {
      let first = null;
      let last = null;
      for (let d = geometryShadow + 1.5; d < frameWidth; d += 0.5) {
        const x = Math.floor(frameWidth / 2 + d * Math.cos(azimuth));
        const y = Math.floor(height / 2 - d * Math.sin(azimuth));
        if (x < 1 || x > frameWidth - 2 || y < 1 || y > height - 2) break;
        if (test(x, y)) {
          if (first === null) first = d;
          last = d;
        } else if (first !== null) break;
      }
      return first === null ? null : { inner: first, outer: last, centre: (first + last) / 2 };
    };
    const inCone = (place) => {
      const direction = vnorm(place);
      const limit = Math.cos(Math.asin(0.5 / Math.hypot(...place)));
      return (x, y) => {
        const exit = geometryExit(geometryDir(x, y));
        return exit !== null && vdot(exit, direction) >= limit;
      };
    };
    const ringOf = (shot, place) => {
      const predicted = inCone(place);
      const centres = [];
      const widths = [];
      let error = 0;
      let errorAt = null;
      let missing = 0;
      for (let spoke = 0; spoke < 16; spoke += 1) {
        const azimuth = (spoke / 16) * Math.PI * 2;
        const measured = ringWalk((x, y) => redAt(shot, x, y), azimuth);
        const reference = ringWalk(predicted, azimuth);
        if (measured === null || reference === null) {
          missing += 1;
          continue;
        }
        centres.push(measured.centre);
        widths.push([measured.outer - measured.inner, reference.outer - reference.inner]);
        if (Math.abs(measured.centre - reference.centre) > error) {
          error = Math.abs(measured.centre - reference.centre);
          errorAt = spoke;
        }
      }
      // red where neither the ring's band nor the shadow holds it: the image drawn straight, or smeared
      let inside = 0;
      let stray = 0;
      const high = (centres.length ? Math.max(...centres) : geometryShadow) + (widths.length ? Math.max(...widths.map((pair) => pair[1])) : 0) / 2 + 6;
      overFrame(shot, (d, r, g, b) => {
        if (!(r > 64 && g < 24 && b < 24)) return;
        if (d < geometryShadow - 2) inside += 1;
        else if (d > high) stray += 1;
      });
      return { found: centres.length, missing, error, errorAt, round: centres.length ? Math.max(...centres) - Math.min(...centres) : null, inside, stray, mean: centres.length ? centres.reduce((sum, value) => sum + value, 0) / centres.length : null, width: widths.length ? widths.reduce((sum, pair) => sum + pair[0], 0) / widths.length : null, referenceWidth: widths.length ? widths.reduce((sum, pair) => sum + pair[1], 0) / widths.length : null };
    };
    geometryScene([0, 0, -20], false);
    const ringShot = await capture(engine, backend, "structure-geometry-ring");
    const ringBehind = ringOf(ringShot, [0, 0, -20]);
    geometryScene([3, 0, -20], false);
    const sideShot = await capture(engine, backend, "structure-geometry-side");
    const sidePredicted = inCone([3, 0, -20]);
    const ringPrimary = ringWalk((x, y) => redAt(sideShot, x, y), 0);
    const ringSecondary = ringWalk((x, y) => redAt(sideShot, x, y), Math.PI);
    const primaryReference = ringWalk(sidePredicted, 0);
    const secondaryReference = ringWalk(sidePredicted, Math.PI);
    // off the axis the ring is open: nothing along the two spokes at right angles to the sphere's
    const openSpokes = [Math.PI / 2, (3 * Math.PI) / 2].map((azimuth) => ringWalk((x, y) => redAt(sideShot, x, y), azimuth));
    geometryScene([0, 0, -20], true);
    const frontShot = await capture(engine, backend, "structure-geometry-front");
    const frontPlan = engine.renderPlan();
    const slabAt = project(frontPlan, [-2.2, 0.9, 4.6]);
    // nothing of the cube's own image this far beyond the outline: what bends back to it from round the shadow is another image, and not the one drawn straight
    const greenAt = (x, y) => {
      if (x < 1 || x > frameWidth - 2 || y < 1 || y > height - 2) return false;
      const base = (y * frameWidth + x) * 4;
      return frontShot[base] < 64 && frontShot[base + 1] > 100 && frontShot[base + 2] < 64;
    };
    let greenBeyond = 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [0.7, 0.7], [-0.7, 0.7], [0.7, -0.7], [-0.7, -0.7]]) {
      if (greenAt(slabAt[0] + Math.round(dx * 115), slabAt[1] + Math.round(dy * 115))) greenBeyond += 1;
    }
    const structureGeometry = {
      weakDeflection,
      behind: ringBehind,
      primary: ringPrimary,
      secondary: ringSecondary,
      primaryReference,
      secondaryReference,
      open: openSpokes.filter((run) => run !== null).length,
      front: { at: greenAt(slabAt[0], slabAt[1]), beyond: greenBeyond, ring: ringOf(frontShot, [0, 0, -20]) },
    };
    celestialDisk.rightReference /= Math.max(celestialDisk.pixels, 1);
    // The render origin. The same scene with a jet and a turning slab, placed
    // twice with both cameras outside the box of +-16 the world origin covers,
    // a whole number of units apart. A plan is written relative to the
    // camera's position snapped to the unit grid, so the plan words, the
    // particles, the frame and the picks are the same at both places.
    // The scene reads the sky irradiance table, and the table is compared as
    // bytes. Built from the light as the camera sees it, it is the same at both
    // places; the same again for a third placement half a unit over, which
    // snaps the camera into the next unit cell (built from the light relative
    // to that origin, it would follow the origin instead); and another one for
    // the light alone half a unit from the camera. `eye` is where the camera
    // sits in its unit cell and `lightX` the light's offset from the same
    // origin, both exactly representable.
    const farOriginProbe = async (lift, eye, lightX) => {
      engine.reset(101);
      // the particles fly in the anchor's frame, so the anchor stands where the scene does
      engine.anchor(lift([0, 0, 0]));
      const focus = engine.spawn({ shape: "orb", position: lift([0, 0, 0]), scale: [0.6, 0.6, 0.6], color: 0xffffff }).lastSpawned;
      const slab = engine.spawn({ shape: "cube", position: lift([1.4, -0.3, -1.2]), scale: [0.8, 0.25, 0.8], color: 0x808080 }).lastSpawned;
      engine.track({ id: 1, target: slab, property: "rotation", kind: "keys", mode: "loop", length: 120, keys: [[0, 0, 0, 0], [60, 0, 1.2, 0.3], [120, 0, 0, 0]] });
      const nozzle = engine.spawn({ shape: "orb", position: lift([0, 1.2, 0]), scale: [0.04, 0.04, 0.04], color: 0xffffff }).lastSpawned;
      engine.opacity(nozzle, 0);
      engine.emitter({ target: nozzle, count: 64, speed: 1.5, spread: 0.4, tilt: 0, gravity: 2, life: 40, period: 60, seed: 9, floor: -16 });
      engine.camera(lift([eye, 0.4, 6]), lift([0, 0, 0]));
      engine.light(lift([lightX, 8, 5]), 0xfff1d6);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.5, ambientModel: "sky", skyStrength: 1 });
      engine.renderAt(37);
      const memory = engine.exports.memory;
      const exports = engine.exports;
      // past the header: the records of what the frame draws and the four words of what it leaves out
      const words = new Uint8Array(memory.buffer, exports.plan_address() + 110 * 4, exports.plan_length() - 110 * 4).slice();
      const particles = new Uint8Array(memory.buffer, exports.particles_address(), exports.particles_length()).slice();
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      const sky = new Uint8Array(plan.frameTextures.find((entry) => entry.key === "sky-irradiance").pixels).slice();
      return { shot, words, particles, sky, picked: [engine.query(384, 240).id, engine.query(300, 262).id, engine.query(60, 60).id], origin: [plan.origin.x, plan.origin.y, plan.origin.z] };
    };
    const sameBytes = (a, b) => a.length === b.length && a.every((value, index) => value === b[index]);
    const liftedBy = (x, y, z) => (place) => place.map((value, axis) => value + [x, y, z][axis]);
    const originNear = await farOriginProbe(liftedBy(20, -20, 40), 0.3, -4);
    const originFar = await farOriginProbe(liftedBy(20 + 1000000, -20 - 2000000, 40 + 3000000), 0.3, -4);
    const cellNear = await farOriginProbe(liftedBy(20, -20, 40), 0.25, -3.75);
    const cellFar = await farOriginProbe(liftedBy(20.5, -20, 40), 0.25, -3.75);
    const shifted = await farOriginProbe(liftedBy(20, -20, 40), 0.25, -3.25);
    const farOrigin = {
      frameBytes: originNear.shot.length,
      differingBytes: originNear.shot.reduce((count, value, index) => count + (value !== originFar.shot[index] ? 1 : 0), 0),
      planWords: originNear.words.length,
      sameWords: sameBytes(originNear.words, originFar.words),
      particleBytes: originNear.particles.length,
      sameParticles: originNear.particles.length > 0 && sameBytes(originNear.particles, originFar.particles),
      picked: [originNear.picked, originFar.picked],
      nearOrigin: originNear.origin,
      farOrigin: originFar.origin,
      skyBytes: originNear.sky.length,
      sameSky: originNear.sky.length > 0 && sameBytes(originNear.sky, originFar.sky),
      cellDifferingBytes: cellNear.shot.reduce((count, value, index) => count + (value !== cellFar.shot[index] ? 1 : 0), 0),
      cellSameSky: cellNear.sky.length > 0 && sameBytes(cellNear.sky, cellFar.sky),
      cellOrigins: [cellNear.origin, cellFar.origin],
      shiftedSameSky: cellNear.sky.length > 0 && sameBytes(cellNear.sky, shifted.sky),
    };
    // The sky table is read by the light's azimuth as the camera sees it. A
    // A white matte orb lit from its left, low, from far enough that no pixel
    // of it saturates. Just past its terminator, where the direct light is
    // nothing, a surface facing within twenty degrees of the light still takes
    // the sun's glow from the table, and under a dark ambient sky that glow is
    // most of what it shows. The same scene eight units over, the camera and
    // the light along with it. Both cameras are inside the box, so the render
    // origin is the world origin and the light's azimuth in that frame has
    // turned by thirty degrees, while the table is the same bytes; read by the
    // render frame's azimuth instead, the glow in that band moves with it.
    // The band is told by geometry, the orb's normal at each pixel read off
    // the disc: elsewhere the self-shadowing of the lit side samples the
    // shadow map at another phase in the two placements.
    const skyAzimuthProbe = async (shift) => {
      engine.reset(102);
      const orb = engine.spawn({ shape: "orb", position: [shift, 0, 0], scale: [0.6, 0.6, 0.6], color: 0xffffff }).lastSpawned;
      engine.material(orb, { metallic: 0, roughness: 1, emissive: 0, pattern: 0, patternScale: 1, clearcoat: 0 });
      engine.specular(orb, 0);
      engine.camera([shift + 0.25, 0.4, 6], [shift, 0, 0]);
      engine.light([shift - 12, 6, 8], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0x202020, ambientIntensity: 2, ambientModel: "sky", skyStrength: 1 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      const seen = engine.observe();
      const sky = new Uint8Array(plan.frameTextures.find((entry) => entry.key === "sky-irradiance").pixels).slice();
      return { shot, sky, width: seen.frameWidth, height: seen.frameHeight };
    };
    const azimuthHome = await skyAzimuthProbe(0);
    const azimuthAway = await skyAzimuthProbe(8);
    // the orb fills the middle of the frame and the camera looks at its centre;
    // its radius is read from the lit area, its normals off the disc, and the
    // light stands at (-12, 6, 8) from it
    const bandLevel = (frame, x, y) => frame.shot[(y * frame.width + x) * 4];
    let litPixels = 0;
    for (let index = 0; index < azimuthHome.shot.length; index += 4) {
      if (azimuthHome.shot[index] > 12) litPixels += 1;
    }
    const radius = Math.sqrt(litPixels / Math.PI);
    const centreX = azimuthHome.width / 2;
    const centreY = azimuthHome.height / 2;
    const toLight = [-12, 6, 8].map((value) => value / Math.sqrt(12 * 12 + 6 * 6 + 8 * 8));
    let bandPixels = 0;
    let bandDiffering = 0;
    let bandOverTwelve = 0;
    let bandLargest = 0;
    for (let y = 0; y < azimuthHome.height; y += 1) {
      for (let x = 0; x < azimuthHome.width; x += 1) {
        const nx = (x + 0.5 - centreX) / radius;
        const ny = (centreY - y - 0.5) / radius;
        const flat = nx * nx + ny * ny;
        if (flat >= 0.8) continue;
        const facing = toLight[0] * nx + toLight[1] * ny + toLight[2] * Math.sqrt(1 - flat);
        if (facing > -0.06 || facing < -0.34) continue;
        bandPixels += 1;
        const difference = Math.abs(bandLevel(azimuthHome, x, y) - bandLevel(azimuthAway, x, y));
        if (difference > 0) bandDiffering += 1;
        if (difference > 12) bandOverTwelve += 1;
        bandLargest = Math.max(bandLargest, difference);
      }
    }
    const skyAzimuth = {
      frameBytes: azimuthHome.shot.length,
      differingBytes: azimuthHome.shot.reduce((count, value, index) => count + (value !== azimuthAway.shot[index] ? 1 : 0), 0),
      radius,
      bandPixels,
      bandDiffering,
      bandOverTwelve,
      bandLargest,
      skyBytes: azimuthHome.sky.length,
      sameSky: azimuthHome.sky.length > 0 && sameBytes(azimuthHome.sky, azimuthAway.sky),
    };

    // The frame draws what it needs and nothing else. A lit floor and an
    // emissive orb; then the same with a big box far outside the frame and the
    // shadow box: the frame must not move by a byte, and the plan must say it
    // left the box out. Then a small caster out of the frame but on the light's
    // way to the floor: the plan keeps it, and the only change to the frame is
    // the shadow it throws.
    const cullingProbe = async (extra) => {
      engine.reset(104);
      engine.spawn({ shape: "cube", position: [0, -0.5, 0], scale: [6, 0.5, 6], color: 0x808080 });
      const orb = engine.spawn({ shape: "orb", position: [0, 0.6, 0], scale: [0.6, 0.6, 0.6], color: 0xffffff }).lastSpawned;
      engine.material(orb, { metallic: 0, roughness: 1, emissive: 0.6, pattern: 0, patternScale: 1, clearcoat: 0 });
      const added = extra ? engine.spawn(extra).lastSpawned : 0;
      engine.camera([0, 1.5, 8], [0, 0, 0]);
      engine.light([-4, 8, 5], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.35, bloomStrength: 0 });
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      return { shot, added, drawn: plan.draws.map((draw) => draw.id), culled: plan.culled.map((draw) => draw.id) };
    };
    const cullingBase = await cullingProbe(null);
    const cullingFar = await cullingProbe({ shape: "cube", position: [30, 0, 20], scale: [3, 3, 3], color: 0xff0000 });
    const cullingCaster = await cullingProbe({ shape: "cube", position: [-2.75, 6, 3.5], scale: [0.25, 0.25, 0.25], color: 0x404040 });
    let cullingDiffering = 0;
    let cullingDarkened = 0;
    let cullingBrightened = 0;
    for (let index = 0; index < cullingBase.shot.length; index += 1) {
      if (cullingBase.shot[index] !== cullingFar.shot[index]) cullingDiffering += 1;
      if (cullingCaster.shot[index] < cullingBase.shot[index]) cullingDarkened += 1;
      if (cullingCaster.shot[index] > cullingBase.shot[index]) cullingBrightened += 1;
    }
    const culling = {
      frameBytes: cullingBase.shot.length,
      differingBytes: cullingDiffering,
      farCulled: cullingFar.culled.includes(cullingFar.added),
      farDrawn: cullingFar.drawn.includes(cullingFar.added),
      casterDrawn: cullingCaster.drawn.includes(cullingCaster.added),
      casterCulled: cullingCaster.culled.includes(cullingCaster.added),
      darkened: cullingDarkened,
      brightened: cullingBrightened,
      baseDraws: cullingBase.drawn.length,
      baseCulled: cullingBase.culled.length,
    };
    // The blocks of a mesh's index buffer that a pass draws (GM-15). A floor of
    // 144 merged tiles of 512 triangles, a block each, the camera looking along
    // it from a corner so that half of it is past the frame's sides; a cube on
    // it in the frame; and a caster over the origin, high enough to be out of
    // the frame, whose shadow falls where the frame looks. Read with the blocks
    // on and switched off (`cluster_culling`), the frame is the same byte for
    // byte; and the words say what is left out: the floor's in runs for the
    // camera, and for the light too (the shadow box is fitted to what the frame
    // shows, so the tiles past it cast nothing); the caster's none for the
    // camera and whole for the light; the cube's whole for both. Without the
    // caster the same frame is lighter where its shadow fell, and nowhere darker.
    const clusterProbe = async (on, withCaster = true) => {
      engine.reset(105);
      const tile = engine.buildMesh({ kind: "plane", width: 1, depth: 1, segmentsX: 16, segmentsZ: 16 });
      const parts = [];
      for (let row = 0; row < 12; row += 1) for (let column = 0; column < 12; column += 1) parts.push({ meshId: tile.id, position: [column - 5.5, 0, row - 5.5] });
      const grid = engine.buildMesh({ kind: "merge", parts });
      const floor = engine.spawnMesh({ meshId: grid.id, position: [0, -0.5, 0], scale: [1, 1, 1], color: 0x808080 }).lastSpawned;
      const cube = engine.spawn({ shape: "cube", position: [0.4, 0, 0.2], scale: [0.5, 0.5, 0.5], color: 0xff8844 }).lastSpawned;
      const caster = withCaster ? engine.spawn({ shape: "cube", position: [-1.8, 3.6, 2.25], scale: [0.3, 0.3, 0.3], color: 0x404040 }).lastSpawned : 0;
      engine.cameraFocal([-2, 2.2, 3.4], [0.8, -0.2, -0.6], 2.4);
      engine.light([-4, 8, 5], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.35, bloomStrength: 0 });
      // a frame that meets a mesh's geometry for the first time only notes it, so that a
      // mesh updated every frame never pays for blocks: one frame to note the floor's
      engine.renderPlan();
      engine.label(cube, "noted");
      engine.exports.cluster_culling(on);
      const shot = await capture(engine, backend);
      const plan = engine.renderPlan();
      const words = plan.clusters;
      const cover = (id, lane) => {
        const at = plan.draws.findIndex((draw) => draw.id === id);
        return at < 0 || !words ? null : words[9 + at * 4 + lane * 2 + 1];
      };
      return {
        shot,
        leftView: engine.exports.cluster_left_view(),
        leftCast: engine.exports.cluster_left_cast(),
        floorView: cover(floor, 0),
        floorCast: cover(floor, 1),
        casterView: cover(caster, 0),
        casterCast: cover(caster, 1),
        cubeView: cover(cube, 0),
      };
    };
    // what the backend draws with the blocks on and off: the indices its indexed draws ask
    // for in one frame. The words are honoured only if fewer are asked for with them on
    const countIndices = async (on) => {
      let indices = 0;
      let calls = 0;
      let restore = () => {};
      if (backend === "webgl2") {
        const prototype = Object.getPrototypeOf(gl);
        const original = prototype.drawElementsInstanced;
        prototype.drawElementsInstanced = function (mode, count, type, offset, instances) {
          indices += count * instances;
          calls += 1;
          return original.call(this, mode, count, type, offset, instances);
        };
        restore = () => { prototype.drawElementsInstanced = original; };
      } else {
        const prototype = GPURenderPassEncoder.prototype;
        const original = prototype.drawIndexed;
        prototype.drawIndexed = function (indexCount, instanceCount, firstIndex, baseVertex, firstInstance) {
          indices += indexCount * (instanceCount ?? 1);
          calls += 1;
          return original.call(this, indexCount, instanceCount, firstIndex, baseVertex, firstInstance);
        };
        restore = () => { prototype.drawIndexed = original; };
      }
      try {
        await clusterProbe(on);
      } finally {
        restore();
      }
      return { indices, calls };
    };
    const clustersOn = await clusterProbe(1);
    const clustersOff = await clusterProbe(0);
    const clustersBare = await clusterProbe(1, false);
    const drawnOn = await countIndices(1);
    const drawnOff = await countIndices(0);
    let clustersDarkened = 0;
    let clustersBrightened = 0;
    for (let index = 0; index < clustersOn.shot.length; index += 1) {
      if (clustersOn.shot[index] < clustersBare.shot[index]) clustersDarkened += 1;
      if (clustersOn.shot[index] > clustersBare.shot[index]) clustersBrightened += 1;
    }
    const clusters = {
      frameBytes: clustersOn.shot.length,
      differingBytes: clustersOn.shot.reduce((count, value, index) => count + (value !== clustersOff.shot[index] ? 1 : 0), 0),
      onView: clustersOn.leftView,
      onCast: clustersOn.leftCast,
      offView: clustersOff.leftView,
      offCast: clustersOff.leftCast,
      floorView: clustersOn.floorView,
      floorCast: clustersOn.floorCast,
      casterView: clustersOn.casterView,
      casterCast: clustersOn.casterCast,
      cubeView: clustersOn.cubeView,
      darkened: clustersDarkened,
      brightened: clustersBrightened,
      indicesOn: drawnOn.indices,
      indicesOff: drawnOff.indices,
      callsOn: drawnOn.calls,
      callsOff: drawnOff.calls,
    };
    engine.exports.cluster_culling(1);
    // The shadow box is the frame's own, fitted to what the frame shows. Three
    // floor patches with a caster over each, in a row across the light and
    // together wider than the box ever gets, seen from far enough that nothing
    // stands near the camera and from beside the light, so no caster covers
    // its own shadow: the box is the widest it gets (half 12) and lies over
    // the middle patch, so the middle caster is inside it and the outer two
    // are out. A shaded point keeps a quarter of the key light (the shaders'
    // own floor), so the middle patch falls to that and the outer two keep
    // all of theirs. The box that never fitted anything lay over the render
    // origin and would have shaded the left one alone.
    const fitStage = (engine, casters) => {
      engine.reset(110);
      // the light at (0, 8, 4) looks down its axis onto the origin: x runs
      // across its box, and a caster four up that axis from a patch lands
      // on the patch
      for (const x of [0, 15, 30]) {
        engine.spawn({ shape: "cube", position: [x, -0.25, 0], scale: [2, 0.5, 2], color: 0x808080 });
        if (casters) engine.spawn({ shape: "cube", position: [x, 4, 2], scale: [0.5, 0.5, 0.5], color: 0x808080 });
      }
      engine.camera([15, 16, -12], [15, 0, 0]);
      engine.light([0, 8, 4], 0xffffff);
      engine.environment({ exposure: 4, ambientColor: 0xffffff, ambientIntensity: 0, bloomStrength: 0, shadowSoftness: 0 });
    };
    const fitShot = async (casters) => {
      fitStage(engine, casters);
      const shot = await capture(engine, backend, `shadow-fit-${casters ? "with" : "bare"}`);
      const plan = engine.renderPlan();
      return { shot, at: [0, 15, 30].map((x) => project(plan, [x, 0, 0])), box: plan.shadowBox };
    };
    const fitBare = await fitShot(false);
    const fitWith = await fitShot(true);
    const fitLit = (index) => Math.max(patchRadiance(fitBare.shot, fitBare.at[index]), 1e-6);
    // The same up close: a four-unit floor that fills the frame gets a box of
    // its own, a texel finer than the widest box's by more than half, and the
    // caster's shadow takes its point down to the same quarter
    const closeStage = (caster) => {
      engine.reset(111);
      engine.spawn({ shape: "cube", position: [0, -0.25, 0], scale: [2, 0.5, 2], color: 0x808080 });
      if (caster) engine.spawn({ shape: "cube", position: [0, 1, 0.5], scale: [0.25, 0.25, 0.25], color: 0x808080 });
      engine.camera([0, 1.4, 2.2], [0, 0.2, 0]);
      engine.light([0, 8, 4], 0xffffff);
      engine.environment({ exposure: 2, ambientColor: 0xffffff, ambientIntensity: 0, bloomStrength: 0, shadowSoftness: 0 });
    };
    const closeShot = async (caster) => {
      closeStage(caster);
      const shot = await capture(engine, backend, `shadow-fit-close-${caster ? "with" : "bare"}`);
      return { shot, at: project(engine.renderPlan(), [0, 0, 0]) };
    };
    const closeBare = await closeShot(false);
    const closeWith = await closeShot(true);
    closeStage(true);
    const closePlan = engine.renderPlan();
    const closeLit = Math.max(patchRadiance(closeBare.shot, closeBare.at), 1e-6);
    const shadowFit = {
      left: patchRadiance(fitWith.shot, fitWith.at[0]) / fitLit(0),
      centre: patchRadiance(fitWith.shot, fitWith.at[1]) / fitLit(1),
      right: patchRadiance(fitWith.shot, fitWith.at[2]) / fitLit(2),
      wideHalf: fitWith.box.half,
      wideCentre: fitWith.box.centre.x,
      wideTexel: fitWith.box.texel,
      closeHalf: closePlan.shadowBox.half,
      closeTexel: closePlan.shadowBox.texel,
      close: patchRadiance(closeWith.shot, closeWith.at) / closeLit,
      fitted: fitWith.box.fitted && closePlan.shadowBox.fitted,
    };
    // The entity budget is the author's to raise: a world starts at sixty-four
    // entities and holds more once it is given a bigger budget. Raised to 256 it
    // holds 196 draws, and every one of them reaches the frame on both backends,
    // the last past the sixty-four a renderer had slots for at start. 196 small
    // emissive cubes of one colour on a 14 x 14 grid in front of the camera, a
    // black light and no ambient: the centre of every cube reads one level;
    // with the last cube hidden, only its own centre changes.
    const manyProbe = async (hidden) => {
      engine.reset(105);
      engine.worldBudget({ entities: 256 });
      const centres = [];
      let last = 0;
      for (let index = 0; index < 196; index += 1) {
        const x = ((index % 14) - 6.5) * 0.4;
        const y = (6.5 - Math.floor(index / 14)) * 0.4;
        last = engine.spawn({ shape: "cube", position: [x, y, 0], scale: [0.08, 0.08, 0.08], color: 0xff0000 }).lastSpawned;
        engine.material(last, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
        centres.push([x, y]);
      }
      if (hidden) engine.opacityMode(last, "hidden");
      engine.camera([0, 0, 8], [0, 0, 0]);
      engine.light([0, 8, 8], 0x000000);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0 });
      const shot = await capture(engine, backend);
      // a focal of 1.35 at a depth of eight: the frame is 11.85 high and 18.96 wide
      const focal = 88474 / 65536;
      const reds = centres.map(([x, y]) => {
        const px = Math.round((x / (2 * 8 / focal * (width / height)) + 0.5) * width);
        const py = Math.round((0.5 - y / (2 * 8 / focal)) * height);
        return shot[(py * width + px) * 4];
      });
      return { reds, last, draws: engine.renderPlan().draws.length, capacity: engine.observe().capacity };
    };
    const manyLit = await manyProbe(false);
    const manyHidden = await manyProbe(true);
    const manyDraws = {
      capacity: manyLit.capacity,
      draws: manyLit.draws,
      hiddenDraws: manyHidden.draws,
      level: manyLit.reds[0],
      last: manyLit.reds[195],
      hiddenLast: manyHidden.reds[195],
      // how many of the lit centres read another level than the first
      uneven: manyLit.reds.filter((value) => value !== manyLit.reds[0]).length,
      // how many of the other centres moved when the last cube was hidden
      moved: manyLit.reds.filter((value, index) => index < 195 && value !== manyHidden.reds[index]).length,
    };
    // The declared history (next-version design §17.49): the scene shaded at half the
    // size it is shown at and rebuilt from the frames before it. Three slabs turned off
    // the axes on a floor, so every edge crosses pixels at a slope and what separates the
    // rebuilt frame from the full one is the coverage of those edges alone. A still scene:
    // the plan is the same at every tick, so a frame differs from another only by what
    // the history holds
    const temporalStage = () => {
      engine.reset(119);
      engine.spawn({ shape: "cube", position: [0, -0.05, 0], scale: [6, 0.05, 6], color: 0x808080 });
      engine.spawn({ shape: "cube", position: [-1.2, 0.65, 0], rotation: [0, 0.5, 0], scale: [0.7, 0.7, 0.7], color: 0xc04030 });
      engine.spawn({ shape: "cube", position: [0.9, 0.4, -0.6], rotation: [0, -0.35, 0], scale: [0.45, 0.45, 0.9], color: 0x3060c0 });
      engine.spawn({ shape: "orb", position: [0.1, 0.4, 1.1], scale: [0.4, 0.4, 0.4], color: 0xd8d0c0 });
      engine.camera([0, 1.6, 4.2], [0, 0.4, 0]);
      engine.light([3, 6, 4], 0xffffff);
      engine.environment({ exposure: 1, ambientColor: 0xffffff, ambientIntensity: 0.35, bloomStrength: 0, shadowSoftness: 0 });
    };
    const temporalRenderer = backend === "webgl2" ? glRenderer : gpu;
    const temporalLever = (on) => {
      temporalRenderer.setOutputSize(on ? 768 : 0, on ? 480 : 0);
      temporalRenderer.setQuality({ temporalUp: on });
    };
    const temporalDraw = async (tick) => {
      engine.renderAt(tick);
      return capture(engine, backend);
    };
    // the mean distance of two frames over their pixels, and the most a channel's mean stands from the other frame's
    const temporalGap = (p, q) => {
      let sum = 0;
      for (let i = 0; i < p.length; i += 4) sum += (Math.abs(p[i] - q[i]) + Math.abs(p[i + 1] - q[i + 1]) + Math.abs(p[i + 2] - q[i + 2])) / 3;
      return sum / (p.length / 4);
    };
    const temporalShift = (p, q) => {
      let worst = 0;
      for (let c = 0; c < 3; c += 1) {
        let sum = 0;
        for (let i = c; i < p.length; i += 4) sum += p[i] - q[i];
        worst = Math.max(worst, Math.abs(sum / (p.length / 4)));
      }
      return worst;
    };
    temporalStage();
    // the history off: the frame is shaded and shown at the full size
    temporalLever(false);
    engine.frameSize(768, 480);
    const temporalFull = await temporalDraw(10);
    // on: shaded at half the size, shown at the full one. The first frame has nothing behind it
    temporalLever(true);
    engine.frameSize(384, 240);
    const temporalFirst = await temporalDraw(10);
    const temporalFeature = temporalRenderer.features.temporalUp;
    const temporalCountFirst = temporalRenderer.historyFrames();
    let temporalSettled = temporalFirst;
    for (let frame = 0; frame < 16; frame += 1) temporalSettled = await temporalDraw(10);
    const temporalCountSettled = temporalRenderer.historyFrames();
    // a jump is a new film: the frame after it is a first frame again, whatever stood before
    const temporalAfterSeek = await temporalDraw(900);
    const temporalCountSeek = temporalRenderer.historyFrames();
    // and the first film again from its first frame to its seventeenth: the same film
    const temporalAgain = await temporalDraw(10);
    for (let frame = 0; frame < 15; frame += 1) await temporalDraw(10);
    const temporalReplay = await temporalDraw(10);
    // off again, at the full size: the plain frame, as it was before the history came on
    temporalLever(false);
    engine.frameSize(768, 480);
    const temporalOff = await temporalDraw(10);
    const temporal = {
      feature: temporalFeature,
      depth: temporalRenderer.features.temporalDepth,
      first: temporalGap(temporalFull, temporalFirst),
      settled: temporalGap(temporalFull, temporalSettled),
      firstShift: temporalShift(temporalFull, temporalFirst),
      settledShift: temporalShift(temporalFull, temporalSettled),
      // the first frame of a film is always the same frame, and depends on nothing that stood before it
      rest: Math.max(maxDiff(temporalFirst, temporalAfterSeek), maxDiff(temporalFirst, temporalAgain)),
      replay: maxDiff(temporalSettled, temporalReplay),
      off: maxDiff(temporalFull, temporalOff),
      // the frames the history holds after the first frame of a film, its seventeenth, and a jump
      counts: [temporalCountFirst, temporalCountSettled, temporalCountSeek],
    };
    // What the history does to what moves (graphics-math research, GM-19): a bright slab
    // crossing a dark frame from three units left of its centre, the scene shaded at half and
    // at three quarters of the size it is shown at, every tick of the crossing drawn. Read
    // along the slab's row against the frame drawn without the history: the
    // trail it leaves behind it, the ramp ahead of its leading edge, and whether a dark seam
    // between two slabs keeps its depth. The history holds at most fifteen frames, so a slab
    // whose past simply stayed would trail fifteen times its speed; but the shaded samples
    // round a pixel may not let the frame before it out of their range, which bounds a trail
    // by one shaded texel and a tick's travel, whatever the speed. A slab's motion is a
    // relative track: so two slabs travel side by side. Each film follows a frame at the full
    // size, and that frame takes the direct path (nothing here asks for the offscreen one):
    // it makes no post target again and clears no cached bind group, while the scene's
    // textures are made again all the same. So the first two films, at the size the films
    // before them had, found the history's groups still cached and bound to views of
    // textures that were gone — WebGPU refused every draw of theirs (80 errors) and showed
    // them black — until the third film's other size made the post targets again
    const motionRow = (pixels) => {
      const row = Math.floor(480 / 2);
      const line = [];
      for (let x = 0; x < 768; x += 1) {
        const at = (row * 768 + x) * 4;
        line.push((pixels[at] + pixels[at + 1] + pixels[at + 2]) / 3);
      }
      return line;
    };
    const motionStage = (thick, seam, speed) => {
      engine.reset(13);
      engine.environment({ exposure: 1, ambientColor: 0x000000, ambientIntensity: 0, bloomStrength: 0 });
      engine.camera([0, 0, 4], [0, 0, 0]);
      engine.light([0, 5, 5], 0x000000);
      const count = seam > 0 ? 2 : 1;
      for (let index = 0; index < count; index += 1) {
        const offset = count === 1 ? 0 : (index === 0 ? -(thick + seam) / 2 : (thick + seam) / 2);
        const slab = engine.spawn({ shape: "cube", position: [-3 + offset, 0, 0], scale: [thick / 2, 0.4, 0.01], color: 0xffffff }).lastSpawned;
        engine.material(slab, { metallic: 0, roughness: 1, emissive: 1, pattern: 0, patternScale: 1, clearcoat: 0 });
        engine.track({ id: index + 1, target: slab, property: "position", kind: "keys", interp: "linear", mode: "clamp", length: 100, relative: true, keys: [[0, 0, 0, 0], [100, 100 * speed, 0, 0]] });
      }
    };
    const motionSpan = (line, share, level) => {
      const inside = [];
      for (let x = 0; x < line.length; x += 1) if (line[x] > level * share) inside.push(x);
      return inside.length ? [inside[0], inside[inside.length - 1]] : null;
    };
    const motionRead = (reference, sample, seam) => {
      const level = Math.max(...reference);
      const whole = motionSpan(reference, 0.5, level);
      const body = motionSpan(sample, 0.5, level);
      const read = { trail: null, lead: null, centre: null, seam: null };
      if (!whole || !body) return read;
      let trail = 0;
      for (let x = body[0] - 1; x >= 0 && sample[x] > level * 0.1; x -= 1) trail += 1;
      let lead = 0;
      for (let x = body[1] + 1; x < sample.length && sample[x] > level * 0.1; x += 1) lead += 1;
      read.trail = trail;
      read.lead = lead;
      read.centre = Math.abs((body[0] + body[1]) / 2 - (whole[0] + whole[1]) / 2);
      if (seam > 0) {
        // the seam is the run inside the two slabs where the frame without the history is dark
        let low = Infinity;
        let any = false;
        for (let x = whole[0]; x <= whole[1]; x += 1) {
          if (reference[x] < level * 0.25) {
            any = true;
            low = Math.min(low, sample[x]);
          }
        }
        // the least of the frame with the history over that run, as a share of the level: the seam keeps its depth
        read.seam = any ? low / level : null;
      }
      return read;
    };
    const motionCases = [
      { name: "half, a slab three pixels a tick", thick: 0.12, seam: 0, speed: 0.04, scale: 0.5 },
      { name: "half, a slab nine pixels a tick", thick: 0.12, seam: 0, speed: 0.11, scale: 0.5 },
      { name: "three quarters, a slab nine pixels a tick", thick: 0.12, seam: 0, speed: 0.11, scale: 0.75 },
      { name: "half, two slabs with a seam, three pixels a tick", thick: 0.12, seam: 0.12, speed: 0.04, scale: 0.5 },
    ];
    const temporalMotion = [];
    for (const item of motionCases) {
      const shaded = Math.round(768 * item.scale);
      // the frame without the history, at the size it is shown at, read at the last of the
      // forty ticks of travel
      temporalLever(false);
      engine.frameSize(768, 480);
      motionStage(item.thick, item.seam, item.speed);
      for (let tick = 20; tick < 60; tick += 1) engine.renderAt(tick);
      const plain = await capture(engine, backend);
      // with it: the same forty ticks of travel, so the weight is at its cap
      temporalLever(true);
      engine.frameSize(shaded, Math.round(shaded * 480 / 768));
      motionStage(item.thick, item.seam, item.speed);
      // every tick of the forty is drawn, as a film is, so the frame read is the work of a
      // history at its cap
      for (let tick = 20; tick < 59; tick += 1) {
        engine.renderAt(tick);
        await render(engine, backend);
        // WebGPU paces its frames in flight: a frame submitted behind many others is not
        // drawn, so each is waited for as a page's own loop waits for it
        if (backend !== "webgl2") await gpu.device.queue.onSubmittedWorkDone();
      }
      engine.renderAt(59);
      const rebuilt = await capture(engine, backend);
      const plainRow = motionRow(plain);
      const rebuiltRow = motionRow(rebuilt);
      // for the trace: where each frame is brightest along the row, and how bright
      const peak = (line) => { let at = 0; for (let x = 1; x < line.length; x += 1) if (line[x] > line[at]) at = x; return [Math.round(line[at]), at]; };
      temporalMotion.push({ name: item.name, ...motionRead(plainRow, rebuiltRow, item.seam), plain: peak(plainRow), rebuilt: peak(rebuiltRow) });
    }
    temporalLever(false);
    engine.frameSize(768, 480);
    results[backend] = {
      farOrigin,
      skyAzimuth,
      culling,
      clusters,
      shadowFit,
      manyDraws,
      temporal,
      temporalMotion,
      stillAA: { plain: plainEdge.absolute, still: aaEdge.absolute, ratio: aaEdge.absolute / Math.max(plainEdge.absolute, 1e-9), drift: aaEdge.signed, plainDrift: plainEdge.signed, columns: aaEdge.columns, from: aaEdge.from, to: aaEdge.to, level: faceLevel(stillAa), plainLevel: faceLevel(stillPlain), filtered: filteredEdge.absolute, filteredShift: maxDiff(stillFiltered, stillAa) },
      stillRepeat: { measured: Math.max(maxDiff(stillAa, stillAgain), maxDiff(stillPlain, stillRestored)), limit: 0 },
      stillDoF: { measured: discRadius(dofNear), expected: expectedRadius, near: dofNear, wide: dofWide, focus: dofFocus, sharp: dofSharp },
      lensDoF: { measured: lensDisc(lensNear), expected: lensClosedForm(lensAperture), near: lensNear, wide: lensWide, focus: lensFocus, sharp: lensSharp },
      stillLevel: { measured: faceLevel(stillAa), expected: faceLevel(stillPlain) },
      bakeMap,
      aoMap,
      colourSpaces,
      brdfEnergy,
      heightParallax,
      heightBump,
      heightSearch,
      heightSelfShadow,
      refractionSlab,
      refractionIor,
      refractionScatter,
      firstFrame,
      carryDecay: carryDecay[backend],
      sceneIndirectRoom,
      sceneIndirectFaces,
      sceneIndirectCentre,
      sceneIndirectRound,
      orbRoundness,
      subdivBall,
      shellFade,
      autoExposure,
      linePrimitive,
      postAA,
      specularAA,
      ssrDenoise,
      aoBilateral,
      particleCollide,
      additiveBlend,
      skyBackground,
      haze,
      scatterLight,
      toonSteps,
      outlineSteps,
      anisotropicHighlight,
      lightRamp,
      transparentOutline,
      volumeEdgeFade,
      fieldDensity,
      fieldDensityEngine,
      fieldDensitySteps,
      fieldLight,
      fieldNormals,
      fieldHaze,
      volumeHalfRes,
      volumeDenoise,
      anisotropy: { far: sharpnessRatio(anisotropy[16].far, anisotropy[1].far), near: sharpnessRatio(anisotropy[16].near, anisotropy[1].near), applied: anisotropy.maximum, raw: anisotropy },
      specularLevel: { levels: [gloss[0], gloss[0.5], gloss[1]] },
      ggxHighlight,
      mirrorPeak,
      cutoutBelow: { measured: card.below / card.bare, expected: 1 },
      cutoutBlend: { measured: card.blended / card.bare, expected: 0.6 },
      cutoutAbove: { measured: card.above / card.bare, limit: 0.05 },
      aoDirect: { measured: corner.litAo.at / corner.lit.at, expected: 1 },
      aoOpen: { measured: corner.shadeAo.open / corner.shade.open, expected: 1 },
      aoIndirect: { measured: corner.shadeAo.at / corner.shade.at, limit: 0.9 },
      aoDebug: corner,
      lampShadow: { measured: Math.abs(lampShadow.on.centre - lampShadow.none.centre) / (lampShadow.off.centre - lampShadow.none.centre), limit: 0.05 },
      lampLit: { measured: Math.abs(lampShadow.on.side - lampShadow.off.side) / lampShadow.off.side, limit: 0.03 },
      lampShadowDebug: lampShadow,
      ambientDebug: { ...ambient, blockTop, blockSideX, blockSideZ, scale: blockPlan.skyScale, table: blockPlan.frameTextures.map((f) => [f.key, f.width, f.height, f.depth, f.format, f.pixels.length]), rows: blockPlan.skyTable ? [0, 16, 31].map((row) => [0, 1, 2].map((c) => blockPlan.skyTable.pixels[(row * 17 + 4) * 4 + c])) : null },
      ambientView: { measured: ambient.skyAbove / ambient.skyLevel, expected: 1 },
      ambientHemisphere: { measured: ambient.hemiAbove / ambient.hemiLevel, limit: 0.8 },
      ambientMonotonic: { measured: blockTop / ((blockSideX + blockSideZ) / 2), limit: 1.2, sideGap: Math.abs(blockSideX - blockSideZ) / blockSideX },
      spaceTime,
      celestialDisk,
      structureSky,
      structureGeometry,
      skinTurn,
      skinShadow,
      vertexColour,
      releaseReuse,
      volumeAlpha: { measured: alphaSum / Math.max(alphaCount, 1), expected: volumeAlpha(volumeDark.plan, Math.floor(volumeDark.frameWidth / 2), Math.floor(volumeDark.frameHeight / 2), volumeDark.frameWidth, volumeDark.frameHeight) },
      volumeOcclusion: { measured: Math.max(...volumeBox.centre.map((value, channel) => Math.abs(value - bareBox.centre[channel]))), limit: 2 },
      volumeLight: { measured: shadowBack.luminance, expected: shadowBack.reference, unshadowed: plainBack.luminance, unshadowedReference: plainBack.reference, raw: shadowBack, plainRaw: plainBack },
      volumePhase: {
        back: phaseBack.luminance / isoBack.luminance,
        front: phaseFront.luminance / isoFront.luminance,
        expectedBack: phaseBack.reference / isoBack.reference,
        expectedFront: phaseFront.reference / isoFront.reference,
        raw: { phaseBack, phaseFront, isoBack, isoFront },
      },
      volumeNormals,
      volumeRim,
      volumeReceive,
      volumeCast,
      volumeInside,
      falloff: { measured: near[0] / far[0], expected: attenuation(8) / attenuation(16) },
      lambert: { measured: near[0] / tilted[0], expected: radiance(8, 1) / radiance(8, 0.5) },
      level: { measured: near[0], expected: radiance(8, 1) },
      projection: { measured: nearSphere[0] / farSphere[0], expected: 2, nearPx: nearSphere[0], farPx: farSphere[0] },
      penumbra: { measured: shadows.softFar / shadows.softNear, expected: (1.6 + slabHeight / 2) / (1 + slabHeight / 2), nearPx: shadows.softNear, farPx: shadows.softFar },
      hardEdge: { measured: Math.max(shadows.hardNear, shadows.hardFar), limit: 6, nearPx: shadows.hardNear, farPx: shadows.hardFar },
      grazingShadow,
      ...Object.fromEntries(Object.entries(analytic).map(([label, value]) => [`analytic${label[0].toUpperCase()}${label.slice(1)}`, { measured: value.measured, expected: value.expected, lanes: value.lanes, code: value.code, findings: value.findings }])),
      lampLevel: { measured: lamp.near, expected: lampRadiance(3, 1) },
      lampFalloff: { measured: lamp.near / lamp.far, expected: lampRadiance(3, 1) / lampRadiance(4, 1) },
      superposition: { measured: lamp.both / (near[0] + lamp.near * 0.25), expected: 1 },
      ...Object.fromEntries(["up", "um", "vp", "vm"].map((label) => [`normal${label[0].toUpperCase()}${label.slice(1)}`, { measured: normalFrame[label].radiance / normalFrame.flat.radiance, expected: normalFrame[label].cosine / normalFrame.flat.cosine }])),
      ...mirror,
    };
  }
  return { results, glError: glRenderer.getError(), gpuErrors, deviceState, traces: [...traces, ...scopes], dumps, frameWidth: width, frameHeight: height };
}

// Runs inside the page next to pageCompare: only this small summary crosses
// the protocol, not the megabytes of pixels.

export async function runPhysics(connect, DEMO_URL) {
  const browser = await connect();
  try {
    await browser.send("Page.enable");
    await browser.send("Page.addScriptToEvaluateOnNewDocument", {
      source: 'window.__gpuDescriptor = Object.getOwnPropertyDescriptor(Navigator.prototype, "gpu"); Object.defineProperty(Navigator.prototype, "gpu", { configurable: true, get() { return undefined; } });',
    });
    await browser.send("Page.navigate", { url: DEMO_URL });
    // wait for the demo rather than a fixed delay: evaluating in the previous
    // document finds no saved gpu descriptor
    let started = false;
    for (let attempt = 0; attempt < 60 && !started; attempt += 1) {
      await new Promise((resolve) => setTimeout(resolve, 250));
      started = await browser.evaluate(() => typeof window.__gpuDescriptor === "object" && typeof agentfield === "object");
    }
    if (!started) {
      console.error(`environment: the demo at ${DEMO_URL} did not start`);
      return 2;
    }
    await browser.evaluate(() => { Object.defineProperty(Navigator.prototype, "gpu", window.__gpuDescriptor); });
    const outcome = await browser.evaluate(async ({ source, trace, dump, dumpLabels, engine }) => (0, eval)(`(${source})`)({ trace, dump, dumpLabels, engine }), { engine: process.env.ENGINE_TARGET ?? null, source: pageOracles.toString(), trace: Boolean(process.env.TRACE), dump: process.env.DUMP ? (process.env.DUMP_BACKEND ?? "webgpu") : "", dumpLabels: process.env.DUMP_LABELS ?? "" });
    if (outcome.fatal) {
      console.error(`environment: ${outcome.fatal}`);
      return 2;
    }
    let failed = false;
    for (const trace of outcome.traces) console.log(`  ${trace}`);
    if (process.env.DUMP && outcome.dumps) {
      for (const [label, encoded] of Object.entries(outcome.dumps)) {
        const path = `${process.env.DUMP}-${label}.rgba`;
        await writeFile(path, Buffer.concat(encoded.chunks.map((chunk) => Buffer.from(chunk, "base64"))));
        console.log(`  dumped ${path} (${outcome.frameWidth}x${outcome.frameHeight}) `);
      }
    }
    // what the normal terms have to show beyond parity with the marcher: the
    // two flanks agree without the knob, the far flank is clearly darker with
    // it and never darker than with no key light at all, the flank gains at
    // least LIMITS.rimGain from a rim behind it, and no rim appears in front
    // or at the centre
    const LIMITS = { normalSymmetry: 0.03, normalRatio: 0.85, rimGain: 0.15, rimNone: 0.02, noiseChange: 0.03, receiveKept: 0.7, castError: 0.025, castStill: 0.02, castPair: 0.06, castDepth: 0.2, insideEye: 0.8 };
    for (const backend of ["webgl2", "webgpu"]) {
      const entry = outcome.results[backend];
      console.log(`${backend}: GL error ${outcome.glError}, WebGPU errors ${outcome.gpuErrors.length}, WebGPU device ${outcome.deviceState}`);
      if (process.env.TRACE) for (const message of outcome.gpuErrors.slice(0, 4)) console.log(`    gpu error: ${message.slice(0, 400)}`);
      for (const [name, tolerance] of [["falloff", 0.06], ["lambert", 0.06], ["level", 0.08], ["projection", 0.06], ["penumbra", 0.25], ["lampLevel", 0.08], ["lampFalloff", 0.08], ["superposition", 0.06], ["analyticKey", 0.02], ["analyticAmbient", 0.02], ["analyticLamp", 0.02], ["analyticShadow", 0.02], ["analyticCoat", 0.03], ["reflection", 0.06], ["reflectionAlpha", 0.06], ["reflectionThrough", 0.06], ["volumeAlpha", 0.1], ["fieldDensity", 0.1], ["fieldDensityEngine", 0.1], ["ambientView", 0.06], ["ssrSpecular", 0.06], ["ssrExposure", 0.06], ["ssrExposureBlend", 0.06], ["aoDirect", 0.02], ["aoOpen", 0.06], ["cutoutBelow", 0.02], ["cutoutBlend", 0.06], ["normalUp", 0.04], ["normalUm", 0.04], ["normalVp", 0.04], ["normalVm", 0.04]]) {
        const oracle = entry[name];
        const error = Math.abs(oracle.measured / oracle.expected - 1);
        const ok = error <= tolerance;
        failed ||= !ok;
        const detail = oracle.nearPx ? ` (${oracle.nearPx} px vs ${oracle.farPx} px)` : "";
        console.log(`  ${name.padEnd(10)} ${ok ? "pass" : "FAIL"}  measured ${oracle.measured.toFixed(3)} expected ${oracle.expected.toFixed(3)} error ${(100 * error).toFixed(1)}% (tolerance ${100 * tolerance}%)${detail}`);
      }
      {
        const steps = entry.fieldDensitySteps;
        const ok = steps.max <= 0.02;
        failed ||= !ok;
        console.log(`  ${"fieldDensitySteps".padEnd(17)} ${ok ? "pass" : "FAIL"}  the engine's density against the reference's, step by step of the centre march: the widest gap ${steps.max.toFixed(5)} (limit 0.02), at step ${steps.at}`);
      }
      {
        const findings = entry.spaceTime;
        for (const label of ["near", "mid", "far"]) {
          const finding = findings[label];
          const ok = finding.low !== null && finding.expected >= finding.high - 0.02 && finding.expected <= finding.low + 0.02 && finding.low - finding.high < 0.1;
          failed ||= !ok;
          const lit = finding.low === null ? "no lit pixel in the band" : `the nearest lit one ${finding.low.toFixed(3)}`;
          console.log(`  ${"spaceTime".padEnd(17)} ${ok ? "pass" : "FAIL"}  ${label.padEnd(4)} shadow radius ${finding.expected.toFixed(3)} px, edge between the farthest black pixel ${finding.high.toFixed(3)} and ${lit} (${finding.black} black, ${finding.lit} lit pixels within 3 px of it)`);
        }
        const disk = entry.celestialDisk;
        const doppler = disk.left / disk.right;
        const dopplerReference = disk.leftReference / disk.rightReference;
        const ok = disk.meanError <= 0.3 && disk.off <= 0.0002 * disk.pixels && disk.litCaptured === 0 && disk.far > 1000 && Math.abs(doppler / dopplerReference - 1) <= 0.05;
        failed ||= !ok;
        const shift = disk.shiftMin === null ? "none" : `${disk.shiftMin.toFixed(3)}..${disk.shiftMax.toFixed(3)}`;
        console.log(`  ${"celestialDisk".padEnd(17)} ${ok ? "pass" : "FAIL"}  ${disk.pixels} disk pixels (${disk.far} far-side images) against the orbit-equation reference: mean display error ${disk.meanError.toFixed(3)} levels, ${disk.off} pixels off by more than 8; ${disk.captured} captured pixels, ${disk.litCaptured} lit; shift g ${shift}; approaching/receding radiance ${doppler.toFixed(3)} against ${dopplerReference.toFixed(3)} (the reference read back through the same 8-bit rounding)`);
      }
      {
        const sky = entry.structureSky;
        // the shadow's edge sits where the closed form puts it, within a tenth of a pixel
        const band = (finding) => finding.low !== null && Math.abs(finding.expected - finding.high) < 0.1 && Math.abs(finding.expected - finding.low) < 0.1 && finding.low - finding.high < 0.1;
        const ok = sky.redExcess > 20 && sky.greenExcess > 20 && sky.lensedShift > 8 && sky.litInside === 0 && sky.litOutside > 50 && band(sky.wide) && band(sky.tight) && sky.moved > 100;
        failed ||= !ok;
        console.log(`  ${"structureSky".padEnd(17)} ${ok ? "pass" : "FAIL"}  the sky through the structure is the scene's own: red ambient reads ${sky.redExcess.toFixed(1)} levels more red than green, green ambient ${sky.greenExcess.toFixed(1)} more green than red; the lensed sky leaves the plain one by up to ${sky.lensedShift} levels; a star field lights ${sky.litOutside} pixels outside the shadow and ${sky.litInside} inside; extent 4 radii moves ${sky.moved} far-field pixels and keeps the shadow between ${sky.tight.high.toFixed(3)} and ${sky.tight.low === null ? "none" : sky.tight.low.toFixed(3)} px (expected ${sky.tight.expected.toFixed(3)})`);
      }
      {
        const finding = entry.structureGeometry;
        const centre = (run) => (run === null ? null : run.centre);
        const off = (measured, reference) => (measured === null || reference === null ? null : Math.abs(measured.centre - reference.centre));
        const primary = off(finding.primary, finding.primaryReference);
        const secondary = off(finding.secondary, finding.secondaryReference);
        const behind = finding.behind;
        // twice the inverse impact parameter, in horizon radii, and its next term 15 pi / 16 over its square
        const weakField = 2 / 300 + (15 * Math.PI / 16) / 300 ** 2;
        const ok = Math.abs(finding.weakDeflection / weakField - 1) <= 0.002 && behind.found === 16 && behind.round <= 1.5 && behind.error <= 1.5 && behind.inside === 0 && behind.stray <= 4 && primary !== null && primary <= 2.5 && secondary !== null && secondary <= 2.5 && finding.primary.centre > finding.secondary.centre && finding.open === 0 && finding.front.at && finding.front.beyond === 0 && finding.front.ring.found >= 13 && finding.front.ring.error <= 1.5 && finding.front.ring.inside === 0;
        failed ||= !ok;
        console.log(`  ${"structureGeometry".padEnd(17)} ${ok ? "pass" : "FAIL"}  a sphere straight behind the structure forms a ring of ${behind.found} spokes, round within ${behind.round === null ? "none" : behind.round.toFixed(2)} px, its centre off the orbit-equation reference by at most ${behind.error.toFixed(2)} px (spoke ${behind.errorAt}), ${behind.width?.toFixed(1)} px wide against ${behind.referenceWidth?.toFixed(1)}; ${behind.inside} red pixels inside the shadow and ${behind.stray} outside the ring; moved to the side, the primary image sits at ${centre(finding.primary)?.toFixed(1)} px on its own side (reference ${centre(finding.primaryReference)?.toFixed(1)}) and the secondary at ${centre(finding.secondary)?.toFixed(1)} px on the other (reference ${centre(finding.secondaryReference)?.toFixed(1)}), with ${finding.open} of the two spokes at right angles still lit; a cube in front of the structure is drawn straight at its place (${finding.front.at}) with ${finding.front.beyond} of 8 probes clear of its outline lit, and the ring behind it found on ${finding.front.ring.found} of 16 spokes within ${finding.front.ring.error.toFixed(2)} px; the weak-field deflection at 300 radii reads ${finding.weakDeflection.toFixed(6)} against ${weakField.toFixed(6)}`);
        if (process.env.TRACE) console.log(`  geometry raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.skinTurn;
        const near = (value) => value !== null && value <= 1.5;
        const ok = near(finding.rest) && near(finding.quarter) && near(finding.bisector) && near(finding.blend) && near(finding.rigid) && near(finding.twin) && !near(finding.restError) && !near(finding.quarterError) && !near(finding.bisectorLate) && !near(finding.blendQuarter);
        failed ||= !ok;
        const gone = (value) => (value === null ? "gone" : Number(value).toFixed(2));
        console.log(`  ${"skinTurn".padEnd(17)} ${ok ? "pass" : "FAIL"}  a square a unit along +x of a skinned mesh, bones authored at the origin: a quarter turn about z carries it to +y, measured ${(finding.quarter ?? -1).toFixed(2)} px from the projected point (limit 1.5), the half turn to the bisector ${(finding.bisector ?? -1).toFixed(2)} px, two bones half and half with one turned to the midpoint of the chord ${(finding.blend ?? -1).toFixed(2)} px; an unskinned twin under the same track stays put ${(finding.rigid ?? -1).toFixed(2)} px, a fixed square ${finding.twin?.toFixed(2)} px; the square is gone from where it was (rest ${gone(finding.restError)} px, quarter ${gone(finding.quarterError)} px)`);
        if (process.env.TRACE) console.log(`  skin raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.skinShadow;
        const ok = finding.along >= 4 && finding.turned <= 0.6 && finding.rigid >= 4 && finding.alongPixels >= 60 && finding.turnedPixels >= 60;
        failed ||= !ok;
        console.log(`  ${"skinShadow".padEnd(17)} ${ok ? "pass" : "FAIL"}  seen from above, the shadow of a bar hung on a bone: ${finding.alongSpan} px (${finding.along.toFixed(1)} wide for tall) before the bone turns, ${finding.turnedSpan} px (${finding.turned.toFixed(2)}) after a quarter about y; unskinned under the same track it stays ${finding.rigid.toFixed(1)} (lit floor ${finding.lit.toFixed(0)} levels, the darkest pixels down to ${(100 * finding.restDarkest).toFixed(0)}% and ${(100 * finding.turnedDarkest).toFixed(0)}% of the bare floor)`);
      }
      {
        const finding = entry.vertexColour;
        const ok = finding.right.every((value) => value >= 180) && finding.left[0] >= 180 && finding.left[1] <= 4 && finding.left[2] <= 4 && Math.abs(finding.left[0] - finding.right[0]) <= 3 && finding.plainLeft.every((value) => value >= 180) && Math.max(...finding.blackLeft, ...finding.blackRight) <= 2;
        failed ||= !ok;
        console.log(`  ${"vertexColour".padEnd(17)} ${ok ? "pass" : "FAIL"}  an unlit white flag: the half under red vertex colours reads [${finding.left.map((v) => v.toFixed(0)).join(", ")}] against the plain half [${finding.right.map((v) => v.toFixed(0)).join(", ")}], without vertex colours the same half reads [${finding.plainLeft.map((v) => v.toFixed(0)).join(", ")}], and on a black base both stay under 3 (max ${Math.max(...finding.blackLeft, ...finding.blackRight).toFixed(1)}): the colours multiply the albedo`);
      }
      const edge = entry.hardEdge;
      const edgeOk = edge.measured <= edge.limit;
      failed ||= !edgeOk;
      console.log(`  ${"hardEdge".padEnd(10)} ${edgeOk ? "pass" : "FAIL"}  widest 10%-90% edge ${edge.measured} px (${edge.nearPx} px near vs ${edge.farPx} px far), limit ${edge.limit} px`);
      {
        const finding = entry.grazingShadow;
        const ok = finding.hardDark >= 12 && finding.kept >= 0.8 && finding.nearDark === 6 && finding.softLeak <= 2;
        failed ||= !ok;
        console.log(`  ${"grazingSun".padEnd(10)} ${ok ? "pass" : "FAIL"}  a column under an 8-degree light, softness 0.5: the soft shadow keeps ${finding.softDark} of the hard shadow's ${finding.hardDark} dark samples along the shadow line (${(100 * finding.kept).toFixed(0)}%, at least 80%), the first 6 all dark (${finding.nearDark}), floor beside it darkened at ${finding.softLeak} of 30 samples (hard: ${finding.hardLeak}, limit 2)`);
        if (process.env.TRACE) console.log(`  grazing raw ${JSON.stringify(finding.raw)}`);
      }
      const control = entry.mirrorControl;
      const controlOk = control.measured <= control.limit;
      failed ||= !controlOk;
      console.log(`  ${"mirrorCtrl".padEnd(10)} ${controlOk ? "pass" : "FAIL"}  shift away from the mirror point ${control.measured.toFixed(2)} levels, limit ${control.limit.toFixed(2)}`);
      if (process.env.TRACE) console.log(`  mirror raw ${JSON.stringify(entry.mirrorDebug)}`);
      if (process.env.TRACE) console.log(`  ambient raw ${JSON.stringify(entry.ambientDebug)}`);
      if (process.env.TRACE) console.log(`  lamp shadow raw ${JSON.stringify(entry.lampShadowDebug)}`);
      if (process.env.TRACE) console.log(`  occlusion raw ${JSON.stringify(entry.aoDebug)}`);
      {
        const finding = entry.anisotropy;
        const ok = finding.applied === 16 && finding.far > 1.5 && finding.near > 0.8 && finding.near < 1.25;
        failed ||= !ok;
        console.log(`  ${"anisotropy".padEnd(17)} ${ok ? "pass" : "FAIL"}  checkerboard floor at a grazing angle, horizontal gradient at 16x over 1x: far rows ${finding.far.toFixed(2)}, near rows ${finding.near.toFixed(2)} (far above 1.5, near within 0.8 to 1.25)`);
        if (process.env.TRACE) console.log(`  anisotropy raw ${JSON.stringify(finding.raw)}`);
      }
      {
        const finding = entry.releaseReuse;
        const white = (channels) => channels.every((value) => value >= 180);
        // the page's own background is a dark blue, not black
        const dark = (channels) => channels.every((value) => value <= 30);
        const ok = finding.busyWhileDrawn === -7 && finding.meshReleased === 0 && finding.sameMeshId && white(finding.leftFirst) && dark(finding.rightFirst) && dark(finding.leftSecond) && white(finding.rightSecond) && finding.busyWhileUsed === -7 && finding.textureReleased === 0 && finding.sameTextureId && finding.red[0] >= 180 && finding.red[1] <= 8 && finding.blue[2] >= 180 && finding.blue[0] <= 8;
        failed ||= !ok;
        console.log(`  ${"releaseReuse".padEnd(17)} ${ok ? "pass" : "FAIL"}  a sheet released and another uploaded into its id, equal vertex and index counts and another index list: the old sheet's half reads [${finding.leftSecond.map((v) => v.toFixed(0)).join(", ")}] and the wedge only the new index list covers [${finding.rightSecond.map((v) => v.toFixed(0)).join(", ")}] against [${finding.rightFirst.map((v) => v.toFixed(0)).join(", ")}] before (dark, white, dark); a red emissive map released and a blue one in its id reads [${finding.blue.map((v) => v.toFixed(0)).join(", ")}] against [${finding.red.map((v) => v.toFixed(0)).join(", ")}] before; a drawn mesh and a used texture are refused with -7 (${finding.busyWhileDrawn}, ${finding.busyWhileUsed})`);
      }
      {
        const pairs = entry.ggxHighlight;
        // each pair is one light: the peak of the smoother plane over the peak of the rougher
        // one, against the lesser of (r / r')^4 and the bound. Both main shaders floored the
        // distribution's denominator at
        // 0.0001 until 2026-12-09, which capped the peak at r^4 x 10^4: below roughness 0.274 a
        // smoother material was dimmer (against the unfixed build this reads 0.393 for 0.3 -> 0.2
        // and 0.000 for 0.2 -> 0.15, and the white light on roughness 0.05 reads 0.176).
        const errors = pairs.map((pair) => Math.abs(pair.ratio / pair.expected - 1));
        const mirror = entry.mirrorPeak;
        const ok = errors.every((error) => error <= 0.1) && mirror >= 0.9;
        failed ||= !ok;
        console.log(`  ${"ggxHighlight".padEnd(17)} ${ok ? "pass" : "FAIL"}  the key light's highlight on a metal plane against the GGX peak 1 / (pi r^4) bounded at what a roughness of 0.25 gives at grazing incidence, one light per pair: ${pairs.map((pair) => `${pair.from} -> ${pair.to} reads ${pair.ratio.toFixed(3)}x (closed form ${pair.expected.toFixed(3)}x)`).join("; ")}; a white light on roughness 0.05 stays white at the peak (${mirror.toFixed(3)}, the half-float clamp)`);
      }
      {
        const levels = entry.specularLevel.levels;
        const ok = levels[0] < levels[1] && levels[1] < levels[2] && levels[2] > 1.5 * levels[0];
        failed ||= !ok;
        console.log(`  ${"specular".padEnd(17)} ${ok ? "pass" : "FAIL"}  highlight at the centre pixel by specular level 0: ${levels[0].toFixed(3)}, 0.5: ${levels[1].toFixed(3)}, 1: ${levels[2].toFixed(3)}, rising strictly and at least 1.5x from 0 to 1`);
      }
      {
        const finding = entry.ssrBlur;
        const leaks = finding.leaks;
        const ordered = leaks.every((value, index) => index === 0 || value >= leaks[index - 1] - 0.02);
        const ok = ordered && finding.margin >= 0.15;
        failed ||= !ok;
        console.log(`  ${"ssrBlur".padEnd(17)} ${ok ? "pass" : "FAIL"}  share of the mirror image reaching past its edge by roughness ${leaks.map((value, index) => `${[0.05, 0.2, 0.35, 0.5][index]}: ${value.toFixed(3)}`).join(", ")}, rising with a margin of ${finding.margin.toFixed(3)}, limit 0.15`);
        if (process.env.TRACE) console.log(`  blur raw ${JSON.stringify(finding.raw)}`);
        if (process.env.TRACE) console.log(`  specular raw ${JSON.stringify(entry.ssrSpecular.raw)}`);
        if (process.env.TRACE) console.log(`  exposure raw ${JSON.stringify(entry.ssrExposure.raw)} blend ${JSON.stringify(entry.ssrExposureBlend.raw)} through ${JSON.stringify(entry.reflectionThrough.raw)}`);
      }
      {
        const finding = entry.stillAA;
        // the still with the antialias lever on: its present skips the edge filter, so it reads
        // like the one with the lever off (the coverage error within 10% and 0.002 px, the frames within a level)
        const unfiltered = finding.filtered <= finding.still * 1.1 + 0.002 && finding.filteredShift <= 1;
        const ok = finding.plain >= 0.05 && finding.ratio <= 0.4 && finding.drift <= 0.08 && unfiltered;
        failed ||= !ok;
        console.log(`  ${"stillAA".padEnd(17)} ${ok ? "pass" : "FAIL"}  slanted silhouette edge over ${finding.columns} columns, mean coverage error per column ${finding.plain.toFixed(3)} px in the plain frame against ${finding.still.toFixed(3)} px over 16 accumulated samples, ratio ${finding.ratio.toFixed(2)} (plain above 0.05, ratio below 0.4), signed drift ${finding.drift.toFixed(3)} px (below 0.08); with the antialias lever on the still reads ${finding.filtered.toFixed(3)} px, its largest shift from the lever-off still ${finding.filteredShift} levels (within 10% and a level)`);
        if (process.env.TRACE) console.log(`  still raw ${JSON.stringify({ from: finding.from, to: finding.to, plainDrift: finding.plainDrift })}`);
      }
      {
        const dof = entry.stillDoF;
        const error = Math.abs((dof.measured ?? 0) / (dof.expected ?? 1) - 1);
        const near = dof.near.variance - dof.sharp.variance;
        const linear = ((dof.wide.variance ?? 0) - (dof.sharp.variance ?? 0)) / Math.max(near, 1e-9);
        const focusBlur = ((dof.focus.variance ?? 0) - (dof.sharp.variance ?? 0));
        const ok = error <= 0.25 && linear >= 3.2 && linear <= 4.8 && focusBlur <= 0.15;
        failed ||= !ok;
        console.log(`  ${"stillDoF".padEnd(17)} ${ok ? "pass" : "FAIL"}  blur disc radius at the slab 5.9 away with focus 3, 32 samples: measured ${(dof.measured ?? 0).toFixed(2)} px, closed form ${(dof.expected ?? 0).toFixed(2)} px, error ${(100 * error).toFixed(1)}% (tolerance 25%); doubling the aperture scales the variance by ${linear.toFixed(2)} (3.2 to 4.8); focusing on the slab leaves ${focusBlur.toFixed(3)} px^2 (below 0.15)`);
        if (process.env.TRACE) console.log(`  dof raw ${JSON.stringify({ sharp: dof.sharp, near: dof.near, wide: dof.wide, focus: dof.focus })}`);
      
      {
        const lens = entry.lensDoF;
        const error = Math.abs((lens.measured ?? 0) / (lens.expected ?? 1) - 1);
        const near = lens.near.variance - lens.sharp.variance;
        const linear = ((lens.wide.variance ?? 0) - (lens.sharp.variance ?? 0)) / Math.max(near, 1e-9);
        const focusBlur = ((lens.focus.variance ?? 0) - (lens.sharp.variance ?? 0));
        // the gather is capped at 64 taps and reads one texel per tap, and the blur is laid
        // over the sharp frame where the disc is under a pixel: both leave a little less
        // than the closed form
        const ok = error <= 0.25 && linear >= 2.8 && linear <= 4.8 && focusBlur <= 0.25;
        failed ||= !ok;
        console.log(`  ${"lensDoF".padEnd(17)} ${ok ? "pass" : "FAIL"}  blur disc radius at the slab 5.9 away with focus 3, one frame through the post chain: measured ${(lens.measured ?? 0).toFixed(2)} px, closed form ${(lens.expected ?? 0).toFixed(2)} px, error ${(100 * error).toFixed(1)}% (tolerance 25%); doubling the aperture scales the variance by ${linear.toFixed(2)} (2.8 to 4.8); focusing on the slab leaves ${focusBlur.toFixed(3)} px^2 (below 0.25)`);
        if (process.env.TRACE) console.log(`  lens raw ${JSON.stringify({ sharp: lens.sharp, near: lens.near, wide: lens.wide, focus: lens.focus })}`);
      }}
      {
        const origin = entry.farOrigin ?? {};
        const near = origin.nearOrigin ?? [0, 0, 0];
        const far = origin.farOrigin ?? [0, 0, 0];
        const shift = far.map((value, axis) => value - near[axis]);
        const pickedSame = Array.isArray(origin.picked?.[0]) && origin.picked[0].join() === origin.picked[1]?.join();
        const cells = origin.cellOrigins ?? [[0, 0, 0], [0, 0, 0]];
        const cellShift = cells[1].map((value, axis) => value - cells[0][axis]);
        const ok = origin.differingBytes === 0 && origin.sameWords === true && origin.sameParticles === true && pickedSame && origin.picked[0][0] > 0 && shift.join() === "1000000,-2000000,3000000" && origin.sameSky === true && origin.cellSameSky === true && cellShift.join() === "1,0,0" && origin.shiftedSameSky === false;
        failed ||= !ok;
        console.log(`  ${"farOrigin".padEnd(17)} ${ok ? "pass" : "FAIL"}  the same scene with a jet, a turning slab and the sky table, placed twice with both cameras outside the box of +-16, a million units apart: ${origin.differingBytes} of ${origin.frameBytes} frame bytes differ; ${origin.planWords} bytes of plan words ${origin.sameWords ? "identical" : "DIFFER"}; ${origin.particleBytes} bytes of particles ${origin.sameParticles ? "identical" : "DIFFER"}; picks ${JSON.stringify(origin.picked)}; render origins ${near.join("/")} and ${far.join("/")}; ${origin.skyBytes} bytes of sky table ${origin.sameSky ? "identical" : "DIFFER"}; the scene half a unit over, which snaps the camera into the next unit cell, light and all: sky table ${origin.cellSameSky ? "identical" : "DIFFER"} (${origin.cellDifferingBytes} frame bytes differ, edge samples the other origin rounds another way, not judged), origins ${cells[0].join("/")} and ${cells[1].join("/")}; the light alone half a unit from the camera: sky table ${origin.shiftedSameSky ? "IDENTICAL" : "another"}`);
      }
      {
        const finding = entry.skyAzimuth ?? {};
        const ok = finding.sameSky === true && finding.bandOverTwelve === 0 && (finding.bandDiffering ?? 1) * 10 <= (finding.bandPixels ?? 0);
        failed ||= !ok;
        console.log(`  ${"skyAzimuth".padEnd(17)} ${ok ? "pass" : "FAIL"}  a matte orb lit from the left under a dark sky, placed twice eight units apart with its camera and light, inside the box both times: ${finding.skyBytes} bytes of sky table ${finding.sameSky ? "identical" : "DIFFER"}; in the band past the terminator, ${finding.bandDiffering} of ${finding.bandPixels} pixels differ, ${finding.bandOverTwelve} past twelve levels (largest ${finding.bandLargest}); the whole frame ${finding.differingBytes} of ${finding.frameBytes} bytes (limit: a tenth of the band, none past twelve)`);
      }
      {
        const finding = entry.culling ?? {};
        const ok = finding.differingBytes === 0 && finding.farCulled === true && finding.farDrawn === false && finding.casterDrawn === true && finding.casterCulled === false && finding.darkened > 200 && finding.brightened === 0;
        failed ||= !ok;
        console.log(`  ${"culling".padEnd(17)} ${ok ? "pass" : "FAIL"}  a lit floor and an orb, then a box far outside the frame and the shadow box: ${finding.differingBytes} of ${finding.frameBytes} frame bytes differ (limit 0), the plan leaves it out (${finding.farCulled ? "culled" : "DRAWN"}, draws ${finding.baseDraws} either way); then a caster out of the frame but on the light's way to the floor: the plan keeps it (${finding.casterDrawn ? "drawn" : "CULLED"}), ${finding.darkened} bytes darken and ${finding.brightened} brighten (limit: more than 200 darken, none brighten)`);
      }
      {
        const finding = entry.clusters ?? {};
        const ok = finding.differingBytes === 0 && finding.floorView > 0 && finding.floorCast !== -1 && finding.floorCast !== null && finding.casterView === -1 && finding.casterCast === 0 && finding.cubeView === 0 && finding.onView > 8000 && finding.offView === 0 && finding.offCast === 0 && finding.darkened > 200 && finding.brightened === 0 && finding.indicesOff - finding.indicesOn >= 3 * (finding.onView + finding.onCast) && finding.callsOn >= finding.callsOff;
        failed ||= !ok;
        const read = (value) => (value > 0 ? `${value} runs` : value === 0 ? "whole" : value === -1 ? "NONE" : "unreadable");
        console.log(`  ${"clusterCulling".padEnd(17)} ${ok ? "pass" : "FAIL"}  a floor of 73 728 triangles in 144 merged tiles, a block each, a cube on it and a caster out of the frame: read with the blocks on and switched off, ${finding.differingBytes} of ${finding.frameBytes} frame bytes differ (limit 0); the floor is ${read(finding.floorView)} for the camera and ${read(finding.floorCast)} for the light, ${finding.onView} triangles left out of the frame and ${finding.onCast} of what casts (limit: more than 8000 of the frame, and not all of what casts); the caster ${read(finding.casterView)} for the camera and ${read(finding.casterCast)} for the light, ${finding.darkened} bytes darker with it than without and ${finding.brightened} brighter (limit: more than 200 darker, none brighter); the cube ${read(finding.cubeView)} for the camera; this backend's indexed draws ask for ${finding.indicesOn} indices in the frame with the blocks on and ${finding.indicesOff} with them off, in ${finding.callsOn} and ${finding.callsOff} draws (limit: at least ${3 * (finding.onView + finding.onCast)} fewer, and no fewer draws); switched off ${finding.offView} and ${finding.offCast} left out (limit 0)`);
      }
      {
        const finding = entry.temporalMotion ?? [];
        const limits = (row) => row.trail !== null && row.trail <= 2 && row.lead <= 3 && row.centre <= 2 && (row.seam === null || row.seam <= 0.25);
        const ok = finding.length === 4 && finding.every(limits);
        failed ||= !ok;
        console.log(`  ${"temporalMotion".padEnd(17)} ${ok ? "pass" : "FAIL"}  bright slabs crossing a dark frame, the scene shaded at half and at three quarters of the size it is shown at, against the frame without the history: ${finding.map((row) => `${row.name}: a trail of ${row.trail} px, a ramp of ${row.lead} px, ${(row.centre ?? -1).toFixed(1)} px off its place${row.seam === null ? "" : `, the seam keeps a depth of ${Math.round(row.seam * 100)}% of the level`}`).join("; ")} (limits: 2, 3, 2 px, 25%; the history holds fifteen frames, so a slab that kept its past would trail fifteen times its speed)`);
        if (process.env.TRACE || !ok) console.log(`    temporalMotion raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.shadowFit ?? {};
        const widest = 24 / 1024;
        // a shaded point keeps mix(0.25, 1, 0) of the key light's direct term
        const shaded = (value) => Math.abs(value - 0.25) <= 0.03;
        const ok = finding.fitted === true && shaded(finding.centre ?? 9) && finding.left >= 0.97 && finding.right >= 0.97 && finding.wideTexel <= widest + 1e-6 && finding.closeTexel <= widest / 2 && shaded(finding.close ?? 9);
        failed ||= !ok;
        console.log(`  ${"shadowFit".padEnd(17)} ${ok ? "pass" : "FAIL"}  the shadow box follows what the frame shows: three lit patches in a row thirty units across with a caster over each, the box half ${(finding.wideHalf ?? 0).toFixed(3)} over x = ${(finding.wideCentre ?? 0).toFixed(2)} (texel ${((finding.wideTexel ?? 0) * 1000).toFixed(1)}‰, at most ${(widest * 1000).toFixed(1)}‰): the middle one keeps ${(100 * (finding.centre ?? 9)).toFixed(0)}% of its light (a shaded point keeps 25%), the outer two ${(100 * (finding.left ?? 0)).toFixed(0)}% and ${(100 * (finding.right ?? 0)).toFixed(0)}% (at least 97%); up close, a floor that fills the frame gets half ${(finding.closeHalf ?? 0).toFixed(3)} (texel ${((finding.closeTexel ?? 9) * 1000).toFixed(1)}‰, under half the widest) and its caster's shadow takes the point to ${(100 * (finding.close ?? 9)).toFixed(0)}%`);
      }
      {
        const finding = entry.manyDraws ?? {};
        const other = outcome.results[backend === "webgl2" ? "webgpu" : "webgl2"].manyDraws;
        const ok = finding.capacity === 256 && finding.draws === 196 && finding.hiddenDraws === 195 && finding.uneven === 0 && finding.last > 150 && finding.hiddenLast < 20 && finding.moved === 0 && Math.abs(finding.level - other.level) <= 1;
        failed ||= !ok;
        console.log(`  ${"manyDraws".padEnd(17)} ${ok ? "pass" : "FAIL"}  a world given a budget of ${finding.capacity} holds ${finding.draws} draws and the frame draws them: ${196 - (finding.uneven ?? 196)} of 196 emissive cubes read one level (${finding.level}, the other backend ${other?.level}, limit 1 apart), the last of them ${finding.last} (above 150); with it hidden the plan has ${finding.hiddenDraws} draws, its centre reads ${finding.hiddenLast} (below 20) and ${finding.moved} other centres moved (limit 0)`);
      }
      {
        const finding = entry.aoMap;
        const indirect = Math.abs(finding.indirect / finding.openExpected - 1);
        const combine = Math.abs(finding.combine / finding.expected - 1);
        const ok = indirect <= 0.05 && Math.abs(finding.direct - 1) <= 0.02 && combine <= 0.05;
        failed ||= !ok;
        console.log(`  ${"aoMap".padEnd(17)} ${ok ? "pass" : "FAIL"}  floor under a constant occlusion map of 128: open point under ambient light alone over without the map ${finding.indirect.toFixed(3)} (closed form ${finding.openExpected.toFixed(3)} for a map of 128 beside the untouched specular share), under the key light alone ${finding.direct.toFixed(3)} (1), and at the screen-occluded corner (occlusion ${finding.screen.toFixed(3)}) ${finding.combine.toFixed(3)} against the minimum ${finding.expected.toFixed(3)} (5%, 2%, 5%)`);
        if (process.env.TRACE) console.log(`  ao map raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.colourSpaces;
        const ramp = Math.max(...finding.srgb.map((value, index) => Math.abs(value - finding.closed[index])));
        const gamma = Math.max(...finding.gamma.map((value, index) => Math.abs(value - finding.closed[index])));
        const okRamp = ramp <= 1;
        failed ||= !okRamp;
        console.log(`  ${"srgbDecode".padEnd(17)} ${okRamp ? "pass" : "FAIL"}  an emissive quad wearing a grey ramp of ${finding.levels.join(", ")} under the sRGB colour space: every level within 1 display level of the closed form (worst ${ramp.toFixed(2)}; under the gamma of 2.2 the worst is ${gamma.toFixed(2)}, and the darkest of the eight is there a fifth of the light it is read as: ${((8 / 255) ** 2.2).toFixed(5)} against ${((8 / 255) / 12.92).toFixed(5)}`);
        const checker = finding.checker;
        const okMips = Math.abs(checker.srgb - checker.expected) <= 2;
        failed ||= !okMips;
        console.log(`  ${"mipLinear".padEnd(17)} ${okMips ? "pass" : "FAIL"}  a 64 by 64 checkerboard of black and white shown ${checker.pixels.toFixed(0)} pixels wide under the sRGB colour space: the centre reads ${checker.srgb.toFixed(0)} against the closed form ${checker.expected.toFixed(0)} (half the light of white); its bytes averaged and read as the gamma of 2.2 it reads ${checker.gamma.toFixed(0)} (closed form ${checker.legacy.toFixed(0)})`);
        {
          const emissive = finding.emissive;
          const ramp = Math.max(...emissive.srgb.map((value, index) => Math.abs(value - finding.closed[index])));
          const checker = Math.abs(emissive.checker.srgb - emissive.checker.expected);
          const ok = ramp <= 1 && checker <= 2;
          failed ||= !ok;
          console.log(`  ${"srgbEmissive".padEnd(17)} ${ok ? "pass" : "FAIL"}  the same ramp bound as the emissive map of a white quad under the sRGB colour space: every level within 1 display level of the closed form (worst ${ramp.toFixed(2)}); the checkerboard as an emissive map, shown ${emissive.checker.pixels.toFixed(0)} pixels wide, reads ${emissive.checker.srgb.toFixed(0)} against the closed form ${emissive.checker.expected.toFixed(0)}`);
        }
        {
          const vertex = finding.vertex;
          const srgb = Math.max(...vertex.srgb.map((value, index) => Math.abs(value - finding.closed[index])));
          const gamma = Math.max(...vertex.gamma.map((value, index) => Math.abs(value - vertex.closed[index])));
          const ok = srgb <= 1 && gamma <= 1;
          failed ||= !ok;
          console.log(`  ${"srgbVertex".padEnd(17)} ${ok ? "pass" : "FAIL"}  the same eight levels as the vertex colours of eight white quads under the sRGB colour space: every level within 1 display level of the closed form (worst ${srgb.toFixed(2)}); under the gamma of 2.2 a vertex colour is a linear factor, and the eight read as the bytes they are (worst ${gamma.toFixed(2)})`);
        }
        if (process.env.TRACE) console.log(`  colour spaces raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.brdfEnergy;
        const furnace = finding.furnace;
        const worst = (readings, expected) => Math.max(...readings.map((value, index) => Math.abs(value / expected[index] - 1)));
        const white = worst(furnace.white, furnace.white.map(() => furnace.light));
        const reference = worst(furnace.reference, furnace.reference.map(() => furnace.light));
        const grey = worst(furnace.grey, furnace.greyExpected);
        const dielectric = worst(furnace.dielectric, furnace.dielectricExpected);
        const okFurnace = reference <= 0.02 && white <= 0.02 && grey <= 0.02 && dielectric <= 0.02;
        failed ||= !okFurnace;
        console.log(`  ${"furnace".padEnd(17)} ${okFurnace ? "pass" : "FAIL"}  under a constant ambient light, against an emissive quad of radiance ${furnace.light.toFixed(4)} (reference within ${(100 * reference).toFixed(2)}%): a white metal returns all of it at four roughnesses and three views (worst ${(100 * white).toFixed(2)}%), a grey metal with F0 = 0.5 returns (F0·A + B)(1 + F0(1 − E)/E) of it read off the atlas (worst ${(100 * grey).toFixed(2)}%), and a white dielectric all of it as well, its diffuse yielding what its specular takes (worst ${(100 * dielectric).toFixed(2)}%); under the legacy model the white metal at full roughness returns ${(100 * furnace.whiteLegacy[0] / furnace.light).toFixed(0)}% and ${(100 * furnace.whiteLegacy[1] / furnace.light).toFixed(0)}% head on and at 75°, and the white dielectric ${(100 * furnace.dielectricLegacy[0] / furnace.light).toFixed(0)}%`);
        const direct = finding.energyDirect.readings;
        const directWorst = Math.max(...direct.map((reading) => Math.abs(reading.ratio / reading.expected - 1)));
        const okDirect = directWorst <= 0.015;
        failed ||= !okDirect;
        console.log(`  ${"energyDirect".padEnd(17)} ${okDirect ? "pass" : "FAIL"}  a white dielectric under the key light alone against the Lambertian the light's radiance gives, against kd + π·D·V·F(1 + 0.04(1 − E)/E) from the atlas, kd = 1 − (0.04·A + B)(1 + 0.04(1 − E)/E): five roughnesses, views and lights, worst ${(100 * directWorst).toFixed(2)}% (the five read ${direct.map((reading) => reading.ratio.toFixed(3)).join(", ")} against ${direct.map((reading) => reading.expected.toFixed(3)).join(", ")}; under the legacy model they read ${direct.map((reading) => reading.legacy.toFixed(3)).join(", ")}, its own closed form within ${(100 * Math.max(...direct.map((reading) => Math.abs(reading.legacy / reading.legacyExpected - 1)))).toFixed(2)}%: kd = 1 − F(h·v) and the separated G)`);
        const coat = finding.coatSplit.readings;
        const coatWorst = Math.max(...coat.map((reading) => Math.abs(reading.ratio / reading.expected - 1)));
        const okCoat = coatWorst <= 0.015;
        failed ||= !okCoat;
        console.log(`  ${"coatSplit".padEnd(17)} ${okCoat ? "pass" : "FAIL"}  a clearcoat over a white Lambertian, the key light on the view axis, against (1 − Fc) + π·Dc·Fc/4: three views, worst ${(100 * coatWorst).toFixed(2)}% (the coat reads ${coat.map((reading) => reading.ratio.toFixed(3)).join(", ")} against ${coat.map((reading) => reading.expected.toFixed(3)).join(", ")}; under the legacy model, which adds the coat without taking from the layer under it, ${coat.map((reading) => reading.legacyRatio.toFixed(3)).join(", ")})`);
        if (process.env.TRACE) console.log(`  brdf energy raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.heightParallax;
        const error = Math.max(...finding.measured.map((value, axis) => Math.abs(value - finding.expected[axis])));
        const ok = error <= 0.01 && Math.abs(finding.flat[0] - 0.5) <= 0.02 && Math.abs(finding.flat[1] - 0.5) <= 0.02;
        failed ||= !ok;
        console.log(`  ${"heightParallax".padEnd(17)} ${ok ? "pass" : "FAIL"}  ramp-textured plane at the centre pixel, lookup shift with a constant height map and scale 0.2: measured u ${finding.measured[0].toFixed(4)}, v ${finding.measured[1].toFixed(4)} against the closed form u ${finding.expected[0].toFixed(4)}, v ${finding.expected[1].toFixed(4)} (within 0.01); flat lookup u ${finding.flat[0].toFixed(3)}, v ${finding.flat[1].toFixed(3)} (0.5)`);
      }
      {
        const finding = entry.heightBump;
        const error = Math.abs(finding.ratio - finding.expected) / finding.expected;
        const ok = error <= 0.04 && Math.abs(finding.flatRatio - 1) <= 0.02;
        failed ||= !ok;
        console.log(`  ${"heightBump".padEnd(17)} ${ok ? "pass" : "FAIL"}  linear height ramp (dh/du ${finding.dhdu.toFixed(4)} at the centre pixel after 8-bit quantisation, slope ${finding.slope.toFixed(4)} on a 4x4 plane, scale 1): left/right lit ratio ${finding.ratio.toFixed(3)} against closed form ${finding.expected.toFixed(3)} (error ${(error * 100).toFixed(1)}%, tolerance 4%); flat ratio ${finding.flatRatio.toFixed(3)} (1)`);
      }
      {
        const finding = entry.heightSearch;
        const error = Math.abs(finding.on[1] - finding.expected);
        const apart = Math.abs(finding.on[1] - finding.off[1]);
        const constant = finding.constantOn[1] - finding.constantOff[1];
        const constantError = Math.max(Math.abs(constant), Math.abs(finding.constantOn[0] - finding.constantOff[0]));
        const kept = Math.abs(finding.constantOn[1] - finding.flat[1] - finding.constantExpected[1]);
        const ok = error <= 0.01 && apart >= 0.05 && Math.abs(finding.on[0] - finding.off[0]) <= 0.01 && constantError <= 0.005 && kept <= 0.01;
        failed ||= !ok;
        console.log(`  ${"heightSearch".padEnd(17)} ${ok ? "pass" : "FAIL"}  ridge height map (1 - 2|v - 0.5|, scale 0.8) under the ramp-textured plane, lever on: the lookup reads v ${finding.on[1].toFixed(4)} against the ray's root in the map ${finding.expected.toFixed(4)} (within 0.01), where one step reads ${finding.off[1].toFixed(4)} (closed form ${finding.oneStep.toFixed(4)}), ${(apart * 64).toFixed(1)} texels away (at least 3.2); with a constant map the lever leaves the lookup where one step put it (${constantError.toFixed(4)}, within 0.005) and it is the closed form's ${finding.constantExpected[1].toFixed(4)} off the flat lookup within 0.01`);
        if (process.env.TRACE) console.log(`    heightSearch raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.heightSelfShadow;
        const error = Math.abs(finding.edge - finding.expected);
        const ok = finding.inside <= 0.03 && finding.insideOff >= 0.9 && Math.abs(finding.outside - 1) <= 0.02 && error <= 0.125;
        failed ||= !ok;
        console.log(`  ${"heightSelfShadow".padEnd(17)} ${ok ? "pass" : "FAIL"}  a pit 0.4 deep (scale 0.4, height 1) lit from [-12, 12, 0], lever on: the floor half a shadow length (${finding.length.toFixed(3)} world units, depth / tan(elevation)) behind the wall reads ${(finding.inside * 100).toFixed(1)}% of the lit floor (at most 3%) and ${(finding.insideOff * 100).toFixed(1)}% with the lever off (at least 90%); 1.7 lengths away ${(finding.outside * 100).toFixed(1)}% of the lever-off reading (100% within 2%); the edge at ${finding.edge.toFixed(3)} of the length from the foot of the wall (closed form ${finding.expected.toFixed(3)}: the eighth sample sits on the macro surface; within an eighth)`);
        if (process.env.TRACE) console.log(`    heightSelfShadow raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.refractionSlab;
        const straight = finding.straight;
        const oblique = finding.oblique;
        const ok = Math.abs(straight.on.green - straight.greenExpected) <= 0.012 && Math.abs(straight.on.shift) <= 0.03 &&
          Math.abs(oblique.on.green - oblique.greenExpected) <= 0.012 && Math.abs(oblique.on.shift - oblique.shiftExpected) <= 0.03 &&
          Math.abs(oblique.off.green - straight.off.green) >= 0.04;
        failed ||= !ok;
        console.log(`  ${"refractionSlab".padEnd(17)} ${ok ? "pass" : "FAIL"}  a slab 0.5 thick (transmission 1, absorption 1, magenta) over a backdrop that codes its own x: straight on, green over blue ${straight.on.green.toFixed(4)} against the slab's own path ${straight.greenExpected.toFixed(4)} (3%), one step reading the distance to the backdrop instead ${straight.off.green.toFixed(4)} (closed form ${(0.65 * Math.exp(-1.5)).toFixed(4)}), the backdrop not moving ${(straight.on.shift * 1000).toFixed(1)} thousandths of a unit (30); at 45 degrees the path ${oblique.greenExpected.toFixed(4)} reads ${oblique.on.green.toFixed(4)} (3%) and the backdrop is seen ${(oblique.on.shift * 1000).toFixed(1)} thousandths toward the camera's side against the closed form ${(oblique.shiftExpected * 1000).toFixed(1)} (30)`);
        if (process.env.TRACE) console.log(`    refractionSlab raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.refractionIor;
        const entries = Object.values(finding);
        const ok = entries.length === 2 && entries.every((item) => Math.abs(item.shift - item.shiftExpected) <= 0.03 && Math.abs(item.green - item.greenExpected) <= 0.012);
        failed ||= !ok;
        const line = (eta) => `eta ${eta}: backdrop shift ${(finding[eta].shift * 1000).toFixed(1)} thousandths against ${(finding[eta].shiftExpected * 1000).toFixed(1)}, green over blue ${finding[eta].green.toFixed(4)} against ${finding[eta].greenExpected.toFixed(4)}`;
        console.log(`  ${"refractionIor".padEnd(17)} ${ok ? "pass" : "FAIL"}  the oblique slab at 1.25 and 2.5: ${line(1.25)}; ${line(2.5)} (shift 30 thousandths, green 3%)`);
        if (process.env.TRACE) console.log(`    refractionIor raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.refractionScatter;
        const slope = (finding.slopeOn[1] + finding.slopeOn[2]) / 2;
        const error = Math.abs(slope / finding.expected - 1);
        const ok = error <= 0.08 && Math.abs(finding.slopeOn[0] - slope) <= 0.004 && Math.abs(finding.slopeOff) <= 0.004;
        failed ||= !ok;
        console.log(`  ${"refractionScatter".padEnd(17)} ${ok ? "pass" : "FAIL"}  the same slab grey under white ambient, the key light off: the radiance rises ${(slope * 1000).toFixed(1)} thousandths per unit of the material's scatter (red ${(finding.slopeOn[0] * 1000).toFixed(1)}) against the closed form ${(finding.expected * 1000).toFixed(1)}, 0.85 * (1 - T) * base * the hemisphere term (8%); with the lever off it rises ${(finding.slopeOff * 1000).toFixed(1)} (at most 4)`);
        if (process.env.TRACE) console.log(`    refractionScatter raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.firstFrame;
        const expected = 0.65 * Math.exp(-0.5);
        const sides = ["webgl2", "webgpu"];
        const ok = sides.every((side) => finding[side].apart <= 8 && finding[side].reflectedApart <= 8 && finding[side].probedApart <= 8 && Math.abs(finding[side].green - expected) <= 0.012);
        failed ||= !ok;
        const column = (key) => sides.map((side) => finding[side][key]).join(" / ");
        const ratio = () => sides.map((side) => finding[side].green.toFixed(4)).join(" / ");
        console.log(`  ${"firstFrame".padEnd(17)} ${ok ? "pass" : "FAIL"}  drawn twice on a renderer that never drew before: the straight-on glass slab's first and second frame ${column("apart")} pixels apart, the slab on a mirror floor seen from above with reflections and the three filters ${column("reflectedApart")}, and the same with the scene probe on ${column("probedApart")} (limit 8; WebGL2 / WebGPU); the first frame reads green over blue ${ratio()} against the slab's own path ${expected.toFixed(4)} (3%)`);
        if (process.env.TRACE) console.log(`    firstFrame raw ${JSON.stringify(finding)}`);
      }
      {
        // a row per backend, read on that backend's own entry
        const rows = ["webgl2", "webgpu"].map((side) => outcome.results[side].carryDecay);
        const finding = { webgl2: rows[0], webgpu: rows[1] };
        const share = 0.75;
        const ok = rows.every((row) => row[0].measured >= 0.2 && row.every((reading, k) => Math.abs(reading.measured / reading.reference - 1) <= 0.1 && Math.abs(reading.mass / row[0].mass - share ** k) <= 0.01 && reading.timeMode === "stateful"));
        failed ||= !ok;
        const column = (read) => rows.map((row) => row.map((reading, k) => read(reading, k, row).toFixed(3)).join(", ")).join(" / ");
        console.log(`  ${"carryDecay".padEnd(17)} ${ok ? "pass" : "FAIL"}  a burst gone by tick 22, its field carrying 0.75 of itself from tick to tick: the opacity along the centre ray at ticks 22, 23, 24, 25 reads ${column((reading) => reading.measured)} (WebGL2 / WebGPU) against the reference marcher over each tick's own texture ${column((reading) => reading.reference)} (10%), and the mass each plan carries, as a share of the first tick's, ${rows.map((row) => row[0].mass > 0 ? row.map((reading) => (reading.mass / row[0].mass).toFixed(3)).join(", ") : "nothing").join(" / ")} against 0.75^k (1%)`);
        if (process.env.TRACE) console.log(`    carryDecay raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.sceneIndirectRoom;
        const ok = finding.on.every((value, channel) => Math.abs(value - finding.expected[channel]) <= 0.012) &&
          Math.max(...finding.off) <= 0.004 &&
          Math.abs(finding.on[0] - finding.on[1]) <= 0.004 && Math.abs(finding.on[0] - finding.on[2]) <= 0.004;
        failed ||= !ok;
        console.log(`  ${"sceneIndirectRoom".padEnd(17)} ${ok ? "pass" : "FAIL"}  closed room of six glowing slabs (0.5), ambient 0: matte white card reads ${finding.on.map((v) => v.toFixed(4)).join("/")} against closed form ${finding.expected[0].toFixed(4)} (within 0.012); lever off ${Math.max(...finding.off).toFixed(4)} (<=0.004)`);
        if (process.env.TRACE) console.log(`    sceneIndirectRoom raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.sceneIndirectFaces;
        const up = finding.up;
        const down = finding.down;
        const ok = Math.abs(up.on[0] - up.expected[0]) <= 0.012 && Math.max(up.on[1], up.on[2]) <= 0.004 &&
          Math.abs(down.on[2] - down.expected[2]) <= 0.012 && Math.max(down.on[0], down.on[1]) <= 0.004;
        failed ||= !ok;
        console.log(`  ${"sceneIndirectFaces".padEnd(17)} ${ok ? "pass" : "FAIL"}  red ceiling over blue floor, dark walls: facing up reads red ${up.on[0].toFixed(4)} against ${up.expected[0].toFixed(4)} (g/b ${up.on[1].toFixed(4)}/${up.on[2].toFixed(4)}); facing down reads blue ${down.on[2].toFixed(4)} against ${down.expected[2].toFixed(4)} (r/g ${down.on[0].toFixed(4)}/${down.on[1].toFixed(4)})`);
        if (process.env.TRACE) console.log(`    sceneIndirectFaces raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.sceneIndirectCentre;
        const ok = Math.abs(finding.on[0] - finding.expected[0]) <= 0.006 && Math.max(finding.on[1], finding.on[2]) <= 0.004 &&
          Math.max(...finding.off) <= 0.004;
        failed ||= !ok;
        console.log(`  ${"sceneIndirectCentre".padEnd(17)} ${ok ? "pass" : "FAIL"}  red cube centred in frame over a dark floor: probe moves to the camera and card reads red ${finding.on[0].toFixed(4)} against closed form ${finding.expected[0].toFixed(4)} (within 0.006; inside the cube reads ~0.325), g/b ${finding.on[1].toFixed(4)}/${finding.on[2].toFixed(4)}, lever off ${Math.max(...finding.off).toFixed(4)}`);
        if (process.env.TRACE) console.log(`    sceneIndirectCentre raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.sceneIndirectRound;
        const near = (value, level, tolerance) => Math.abs(value - level) <= tolerance;
        const falling = finding.fall.every((value, index) => index === 0 || value <= finding.fall[index - 1] + 0.004);
        const rising = finding.rise.every((value, index) => index === 0 || value >= finding.rise[index - 1] - 0.004);
        const ok = near(finding.jump, finding.on, 0.012) && near(finding.hold, finding.on, 0.012) &&
          finding.fall[0] < finding.on - 0.02 && near(finding.fall[5], finding.off, 0.008) && falling &&
          finding.rise[0] > finding.off + 0.02 && near(finding.rise[5], finding.on, 0.012) && rising &&
          near(finding.control, finding.off, 0.008);
        failed ||= !ok;
        console.log(`  ${"sceneIndirectRound".padEnd(17)} ${ok ? "pass" : "FAIL"}  closed room whose six slabs go dark at tick 18, on a round of six: a jump to tick 12 reads ${finding.jump.toFixed(4)} against the stride of one ${finding.on.toFixed(4)}; the light leaves one face a tick (${finding.fall.map((v) => v.toFixed(3)).join(" > ")}) and comes back the same way (${finding.rise.map((v) => v.toFixed(3)).join(" < ")}); the stride of one reads ${finding.control.toFixed(4)} at tick 18, dark ${finding.off.toFixed(4)}`);
        if (process.env.TRACE) console.log(`    sceneIndirectRound raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.orbRoundness;
        const ok = finding.maxRelError <= 0.02 && finding.ratio <= 1.03;
        failed ||= !ok;
        console.log(`  ${"orbRoundness".padEnd(17)} ${ok ? "pass" : "FAIL"}  unit built-in orb at z=3 over 24 azimuths: radius ${finding.min.toFixed(2)}..${finding.max.toFixed(2)} px against exact perspective sphere ${finding.expected.toFixed(2)} px (max err ${(finding.maxRelError * 100).toFixed(2)}% <= 2%, max/min ${finding.ratio.toFixed(4)} <= 1.03)`);
        if (process.env.TRACE) console.log(`    orbRoundness raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.subdivBall;
        const ok = finding.code === 0 && finding.maxError <= 1 && finding.lightRatio > 1.6 && finding.inward < 0.5 * finding.toward;
        failed ||= !ok;
        console.log(`  ${"subdivBall".padEnd(17)} ${ok ? "pass" : "FAIL"}  32x16 sphere cage subdivided once (${finding.stored} stored vertices on ${finding.places} places) at z=3 over 24 azimuths: radius ${finding.min.toFixed(2)}..${finding.max.toFixed(2)} px against the hull of its projected places ${finding.expected.toFixed(2)} px (max err ${finding.maxError.toFixed(2)} <= 1.00 px); patch 40 px above the centre lit from above ${finding.toward.toFixed(3)} against from below ${finding.away.toFixed(3)} (ratio ${finding.lightRatio.toFixed(2)} > 1.6); the same places with their normals negated read at most ${finding.inward.toFixed(3)} (< half)`);
        if (process.env.TRACE) console.log(`    subdivBall raw ${JSON.stringify(finding)}`);
      }
      {
        const f = entry.shellFade;
        const e50 = 0.5 * f.edge.c50.mu ** 2;
        const e28 = 0.5 * f.edge.c28.mu ** 2;
        const r50 = 0.5 * (1 - f.rim.c50.mu) ** 2;
        const r28 = 0.5 * (1 - f.rim.c28.mu) ** 2;
        const l50 = 0.5 * 4 * f.limb.c50.mu * (1 - f.limb.c50.mu);
        const l28 = 0.5 * 4 * f.limb.c28.mu * (1 - f.limb.c28.mu);
        const ok = Math.abs(f.plain.c100.value - 1.0) <= 0.04 &&
          Math.abs(f.edge.c100.value - 0.5) <= 0.025 && Math.abs(f.edge.c50.value - e50) <= 0.015 && Math.abs(f.edge.c28.value - e28) <= 0.012 &&
          Math.abs(f.rim.c100.value) <= 0.008 && Math.abs(f.rim.c50.value - r50) <= 0.015 && Math.abs(f.rim.c28.value - r28) <= 0.025 &&
          Math.abs(f.limb.c100.value) <= 0.008 && Math.abs(f.limb.c50.value - l50) <= 0.025 && Math.abs(f.limb.c28.value - l28) <= 0.025;
        failed ||= !ok;
        console.log(`  ${"shellFade".padEnd(17)} ${ok ? "pass" : "FAIL"}  additive unit orb (opacity 0.5, minus bg): plain centre ${f.plain.c100.value.toFixed(3)} (2x=1.000); edge(2,0) centre ${f.edge.c100.value.toFixed(3)} (1x=0.500), mid ${f.edge.c50.value.toFixed(3)} (${e50.toFixed(3)}), limb ${f.edge.c28.value.toFixed(3)} (${e28.toFixed(3)}); rim(0,2) centre ${f.rim.c100.value.toFixed(3)} (0), mid ${f.rim.c50.value.toFixed(3)} (${r50.toFixed(3)}), limb ${f.rim.c28.value.toFixed(3)} (${r28.toFixed(3)}); limb(1,1) centre ${f.limb.c100.value.toFixed(3)} (0), mid ${f.limb.c50.value.toFixed(3)} (${l50.toFixed(3)}), outer ${f.limb.c28.value.toFixed(3)} (${l28.toFixed(3)})`);
        if (process.env.TRACE) console.log(`    shellFade raw ${JSON.stringify(f)}`);
      }
      {
        const ae = entry.autoExposure;
        const ok = Math.abs(ae.darkOff - 0.05) <= 0.008 && Math.abs(ae.brightOff - 1.0) <= 0.04 &&
          Math.abs(ae.darkOn - 0.18) <= 0.01 && Math.abs(ae.brightOn - 0.18) <= 0.01 &&
          Math.abs(ae.compOn - 0.36) <= 0.018 && Math.abs(ae.halfOn - 0.59) <= 0.025 &&
          Math.abs(ae.clampedOn - 0.25) <= 0.015;
        failed ||= !ok;
        console.log(`  ${"autoExposure".padEnd(17)} ${ok ? "pass" : "FAIL"}  full-frame uniform glow: off dark ${ae.darkOff.toFixed(3)} (0.050) / bright ${ae.brightOff.toFixed(3)} (1.000); on=1 dark ${ae.darkOn.toFixed(3)} / bright ${ae.brightOn.toFixed(3)} (both 0.180); EV=2 ${ae.compOn.toFixed(3)} (0.360); half=0.5 ${ae.halfOn.toFixed(3)} (0.590); clamp(L=2, min 0.125) ${ae.clampedOn.toFixed(3)} (0.250)`);
        if (process.env.TRACE) console.log(`    autoExposure raw ${JSON.stringify(ae)}`);
      }
      {
        const lp = entry.linePrimitive;
        const ok = Math.abs(lp.w6 - 6) <= 1 && Math.abs(lp.w12 - 12) <= 1 &&
          Math.abs(lp.w8Near - 8) <= 1 && Math.abs(lp.w8Far - 8) <= 1 &&
          Math.abs(lp.w8Near - lp.w8Far) <= 1 &&
          lp.grad.left[0] > lp.grad.left[2] + 0.15 && lp.grad.right[2] > lp.grad.right[0] + 0.15 &&
          Math.abs(lp.grad.mid[0] - lp.grad.mid[2]) <= 0.06 && lp.grad.mid[1] < 0.05 &&
          lp.occ.occluded[1] > 0.7 && lp.occ.occluded[0] < 0.1 &&
          lp.occ.exposed[0] > 0.7 && lp.occ.exposed[1] > 0.7 && lp.occ.exposed[2] > 0.7;
        failed ||= !ok;
        console.log(`  ${"linePrimitive".padEnd(17)} ${ok ? "pass" : "FAIL"}  screen-space wide lines: w6=${lp.w6}px (6), w12=${lp.w12}px (12), 2x dist w8=${lp.w8Near}/${lp.w8Far}px; vertex grad L=(${lp.grad.left.map((v) => v.toFixed(2)).join(",")}) M=(${lp.grad.mid.map((v) => v.toFixed(2)).join(",")}) R=(${lp.grad.right.map((v) => v.toFixed(2)).join(",")}); depth occ=(${lp.occ.occluded.map((v) => v.toFixed(2)).join(",")}) exposed=(${lp.occ.exposed.map((v) => v.toFixed(2)).join(",")})`);
        if (process.env.TRACE) console.log(`    linePrimitive raw ${JSON.stringify(lp)}`);
      }
      {
        const pa = entry.postAA;
        const st = pa.stars;
        // the scene has to hold both kinds of small feature, or the trim is not being read
        const starsReadable = st.placed >= 100 && st.before.count >= 150 &&
          st.before.peaks >= 100 && st.before.paired >= 0.15 * st.before.count;
        const starsOk = starsReadable && st.countRatio >= 0.97 && st.lightRatio >= 0.97;
        const ok = pa.contrast > 0.4 && pa.errOff > 0.18 && pa.ratio <= 0.60 &&
          pa.flatDiff === 0 && pa.featureOn === "fxaa-specular" && pa.featureOff === "off" && starsOk;
        failed ||= !ok;
        console.log(`  ${"postAA".padEnd(17)} ${ok ? "pass" : "FAIL"}  tilted cutout silhouette (slope ${pa.slope.toFixed(3)}): coverage error off ${pa.errOff.toFixed(3)} px -> on ${pa.errOn.toFixed(3)} px (${(pa.ratio * 100).toFixed(1)}%, <=60%), flat shift ${pa.flatDiff} lv (0), features ${pa.featureOn}/${pa.featureOff}; the sub-pixel trim on ${st.placed} emissive blobs 1 to 3 px wide (${st.before.peaks} of the lit pixels are peaks, ${st.before.paired} sit in small blobs; ${starsReadable ? "readable" : "NOT READABLE"}): lit pixels ${st.before.count} -> ${st.after.count} (x${st.countRatio.toFixed(3)}, >= 0.97), their light x${st.lightRatio.toFixed(3)} (>= 0.97)`);
        if (process.env.TRACE) console.log(`    postAA raw ${JSON.stringify(pa)}`);
      }
      {
        const sd = entry.ssrDenoise;
        const kept = (a, b) => Math.abs(a / Math.max(b, 1e-6) - 1);
        // the scene has to have grain to begin with (an rms of 3 levels) and a bright floor
        // beside the box (40 levels), or the readings say nothing
        const ok = sd.varianceOff >= 9 && sd.varianceOn <= 0.4 * sd.varianceOff &&
          kept(sd.levelOn, sd.levelOff) <= 0.05 && sd.faceWidth >= 60 && sd.besideOff >= 40 &&
          sd.facePeak <= 2 &&
          kept(sd.besideOn, sd.besideOff) <= 0.05 &&
          sd.featureOn === "atrous-joint-bilateral" && sd.featureOff === "off";
        failed ||= !ok;
        console.log(`  ${"ssrDenoise".padEnd(17)} ${ok ? "pass" : "FAIL"}  the reflection's grain on a rough metal floor under a bright wall: the variance of horizontal neighbours x${(sd.varianceOn / Math.max(sd.varianceOff, 1e-6)).toFixed(3)} with the filter on (limit 0.40; ${Math.sqrt(sd.varianceOff).toFixed(2)} levels rms off, ${Math.sqrt(sd.varianceOn).toFixed(2)} on), the floor's mean level ${sd.levelOff.toFixed(1)} -> ${sd.levelOn.toFixed(1)}; the glossy box's front face beside the bright floor stays black with the filter on (peak ${sd.facePeak.toFixed(1)} levels, limit 2; mean ${sd.faceBefore.toFixed(1)} before, ${sd.faceMean.toFixed(1)} on; the face is ${sd.faceWidth} px wide), the floor beside it ${sd.besideOff.toFixed(1)} -> ${sd.besideOn.toFixed(1)}`);
        if (process.env.TRACE) console.log(`    ssrDenoise raw ${JSON.stringify(sd)}`);
      }
      {
        const ab = entry.aoBilateral;
        const kept = (a, b) => Math.abs(a / Math.max(b, 1e-6) - 1);
        const within = (value, low, high) => value >= low && value <= high;
        // the scene has to have something to read: a wall at least 0.1 in
        // radiance and a slab twice as bright; the slab's edge in the second
        // half of its pixel (it covers 55 to 90%), in an even column
        // for the first reading and in the next odd one for the second, so that
        // the first wall column there straddles a texel of each; its top edge
        // in an even row whose centre is the wall's (it covers a tenth to 45%
        // of it), so its first whole row is odd; and the slab dark enough for a
        // leak to show
        const readable = ab.wallLevel >= 0.1 && ab.slabLevel >= 2 * ab.wallLevel &&
          within(ab.evenShare, 0.55, 0.9) && within(ab.oddShare, 0.55, 0.9) &&
          ab.evenEdge % 2 === 0 && ab.oddEdge === ab.evenEdge - 1 &&
          ab.top % 2 === 1 && within(ab.topShare, 0.1, 0.45) && ab.oddInsideJoint <= 0.85;
        const ok = readable &&
          ab.besidePlain <= 0.95 && ab.besideJoint >= 0.98 &&
          ab.evenFirstPlain <= 0.9 && ab.evenFirstJoint >= 0.98 &&
          within(ab.evenFaceJoint, 0.96, 1.04) &&
          ab.oddFacePlain >= 1.05 && within(ab.oddFaceJoint, 0.96, 1.04) &&
          ab.oddFirstPlain <= 0.975 && ab.oddFirstJoint >= 0.99 &&
          within(ab.aboveJoint, 0.98, 1.02) && within(ab.topFirstJoint, 0.94, 1.07) &&
          ab.footPlain <= 0.9 && kept(ab.footJoint, ab.footPlain) <= 0.04 &&
          ab.cornerAt <= 0.9 && kept(ab.cornerAt, ab.cornerPlainAt) <= 0.06 && kept(ab.cornerOpen, 1) <= 0.06 &&
          ab.featureOn === "silhouette-aware-joint-bilateral" && ab.featureOff === "blur-linear";
        failed ||= !ok;
        const percent = (value) => (value * 100).toFixed(1);
        console.log(`  ${"aoBilateral".padEnd(17)} ${ok ? "pass" : "FAIL"}  the occlusion's halo at a slab's silhouette: with the slab's edge pixel in an even column (column ${ab.evenEdge}, ${(ab.evenShare * 100).toFixed(0)}% covered) the wall beside it keeps ${percent(ab.besideJoint)}% of its unoccluded level with the lever on and ${percent(ab.evenFirstJoint)}% in the first pixel, against ${percent(ab.besidePlain)}% and ${percent(ab.evenFirstPlain)}% with the blur (on >= 98%, blur <= 95% and <= 90%), and the slab's last columns read ${percent(ab.evenFaceJoint)}% of its interior (96..104%); with the edge in the odd column next to it (${ab.oddEdge}, ${(ab.oddShare * 100).toFixed(0)}% covered; the first wall column straddles a texel of each) the first wall column keeps ${percent(ab.oddFirstJoint)}% against ${percent(ab.oddFirstPlain)}% with the blur (on >= 99%, blur <= 97.5%), and the slab's last columns read ${percent(ab.oddFaceJoint)}% of its interior against ${percent(ab.oddFacePlain)}% (on 96..104%, blur >= 105%; the slab keeps ${percent(ab.oddInsideJoint)}% there); at the top (row ${ab.top}, the edge pixel ${(ab.topShare * 100).toFixed(0)}% covered) the wall over the slab keeps ${percent(ab.aboveJoint)}% (98..102%) and the slab's first whole row reads ${percent(ab.topFirstJoint)}% of its next rows against ${percent(ab.topFirstPlain)}% with the blur (on 94..107%; a filter reading the wrong row leaves it about 110%); the foot keeps ${percent(ab.footJoint)}% of its level against ${percent(ab.footPlain)}%, a concave corner ${percent(ab.cornerAt)}% against ${percent(ab.cornerPlainAt)}%, its open floor ${percent(ab.cornerOpen)}%; features ${ab.featureOn}/${ab.featureOff}`);
        if (process.env.TRACE) console.log(`    aoBilateral raw ${JSON.stringify(ab)}`);
      }
      {
        const sa = entry.specularAA;
        const ok = sa.peakOff > 0.2 && sa.peakRatio <= 0.85 && sa.varRatio <= 0.80 &&
          sa.flatOff > 0.15 && sa.flatShift <= 0.015;
        failed ||= !ok;
        console.log(`  ${"specularAA".padEnd(17)} ${ok ? "pass" : "FAIL"}  sinusoidal normal ridges (r=0.30): peak ${sa.peakOff.toFixed(3)} -> ${sa.peakOn.toFixed(3)} (${(sa.peakRatio * 100).toFixed(1)}%, <=85%), var ratio ${(sa.varRatio * 100).toFixed(1)}% (<=80%); flat plane ${sa.flatOff.toFixed(3)} -> ${sa.flatOn.toFixed(3)} (shift ${(sa.flatShift * 100).toFixed(2)}%, <=1.5%)`);
        if (process.env.TRACE) console.log(`    specularAA raw ${JSON.stringify(sa)}`);
      }
      {
        const finding = entry.particleCollide;
        const ok = finding.onAbove > 0.5 && finding.onBelow < 0.05 && finding.offAbove < 0.05;
        failed ||= !ok;
        console.log(`  ${"particleCollide".padEnd(17)} ${ok ? "pass" : "FAIL"}  drop emitter over static floor at tick 200: collide=true radiance above floor ${finding.onAbove.toFixed(3)} (>0.5), below ${finding.onBelow.toFixed(3)} (<0.05); collide=false above ${finding.offAbove.toFixed(3)} (<0.05)`);
      }
      {
        const finding = entry.additiveBlend;
        // the single-layer law is what both backends must agree on; the stacked
        // reading is reported but only gated on WebGPU, where it holds (WebGL2
        // reads 1.65x on SwiftShader with two instances in one additive group,
        // independent of the second layer's opacity: see design doc §20.2)
        const errorOne = Math.abs(finding.ratioOne - 0.5);
        const errorTwo = Math.abs(finding.ratioTwo - 1);
        const errorQuarter = Math.abs(finding.ratioQuarter - 0.25);
        const ok = finding.reference > 0.5 && errorOne <= 0.06 && errorTwo <= 0.06 && errorQuarter <= 0.04;
        failed ||= !ok;
        console.log(`  ${"additiveBlend".padEnd(17)} ${ok ? "pass" : "FAIL"}  additive light against an opaque quad of the same emission (radiance ${finding.reference.toFixed(3)}, background ${finding.background.toFixed(3)}): one layer at opacity 0.5 adds ${finding.ratioOne.toFixed(3)}x (within 6% of 0.500), two stacked layers add ${finding.ratioTwo.toFixed(3)}x (within 6% of 1.000), one layer at opacity 0.25 adds ${finding.ratioQuarter.toFixed(3)}x (within 4% of 0.250); a corner pixel ${finding.corner.slice(0, 3).join("/")} stays the background`);
      }
      {
        const finding = entry.skyBackground;
        const ok = finding.towardSun > finding.away * 2 && finding.away > 0.1 && finding.off < 0.05;
        failed ||= !ok;
        console.log(`  ${"skyBackground".padEnd(17)} ${ok ? "pass" : "FAIL"}  physical sky background: toward sun ${finding.towardSun.toFixed(3)} (>2x away ${finding.away.toFixed(3)}), off ${finding.off.toFixed(3)} (<0.05)`);
      }
      {
        const finding = entry.haze;
        const nearError = Math.abs(finding.near - finding.nearExpected) / finding.nearExpected;
        const farError = Math.abs(finding.far - finding.farExpected) / finding.farExpected;
        const halfError = Math.abs(finding.half - finding.halfExpected) / finding.halfExpected;
        const ok = nearError <= 0.05 && farError <= 0.05 && halfError <= 0.05 && Math.abs(finding.plainNear - finding.plainFar) <= 0.004;
        failed ||= !ok;
        console.log(`  ${"haze".padEnd(17)} ${ok ? "pass" : "FAIL"}  aerial perspective toward the sky's horizon colour (mean ${finding.colour.toFixed(3)}): quad at depth 4 reads ${finding.near.toFixed(3)} against the closed form ${finding.nearExpected.toFixed(3)}, at depth 14 ${finding.far.toFixed(3)} against ${finding.farExpected.toFixed(3)}, half strength ${finding.half.toFixed(3)} against ${finding.halfExpected.toFixed(3)} (each within 5%); un-hazed ${finding.plainNear.toFixed(3)} at depth 4 and ${finding.plainFar.toFixed(3)} at depth 14 (equal)`);
      }
      {
        const finding = entry.scatterLight;
        const ok = Math.abs(finding.lambert - Math.cos(80 * Math.PI / 180)) <= 0.03 && Math.abs(finding.wrapHalf - finding.expectedHalf) <= 0.03 && Math.abs(finding.wrapFull - finding.expectedFull) <= 0.03 && finding.transmit >= 0.9 && Math.abs(finding.behindOff) <= 0.03;
        failed ||= !ok;
        console.log(`  ${"scatterLight".padEnd(17)} ${ok ? "pass" : "FAIL"}  material scatter on a camera-facing quad, diffuse radiance over the head-on unit: light 80 degrees off the normal reads ${finding.lambert.toFixed(3)} (Lambert ${Math.cos(80 * Math.PI / 180).toFixed(3)}), with scatter 0.5 ${finding.wrapHalf.toFixed(3)} (closed form ${finding.expectedHalf.toFixed(3)}), with scatter 1 ${finding.wrapFull.toFixed(3)} (closed form ${finding.expectedFull.toFixed(3)}); the light straight behind the sheet adds ${finding.transmit.toFixed(3)} through it (above 0.9), and without scatter ${finding.behindOff.toFixed(3)} (within 0.03 of 0); unit ${finding.unit.toFixed(3)}`);
      }
      {
        const finding = entry.toonSteps;
        const ok = Math.abs(finding.headOn - 1) <= 0.03 &&
          Math.abs(finding.wide - 1) <= 0.03 &&
          finding.dark <= 0.02 &&
          Math.abs(finding.soft - finding.softExpected) <= 0.05 &&
          Math.abs(finding.specNear - finding.specNearExpected) <= 0.1 &&
          finding.specFar <= 0.05 &&
          Math.abs(finding.specSoft - finding.specSoftExpected) <= 0.15;
        failed ||= !ok;
        if (process.env.TRACE) console.log(`  toon raw ${JSON.stringify(finding.raw)}`);
        console.log(`  ${"toonSteps".padEnd(17)} ${ok ? "pass" : "FAIL"}  toon bands a camera-facing quad: head-on ${finding.headOn.toFixed(3)} and 40 degrees ${finding.wide.toFixed(3)} over the pbr head-on unit, 70 degrees ${finding.dark.toFixed(3)} (hard edge); softness 0.4 at 70 degrees ${finding.soft.toFixed(3)} against the closed form ${finding.softExpected.toFixed(3)}. Specular over the pbr reading: 30 degrees ${finding.specNear.toFixed(3)} against ${finding.specNearExpected.toFixed(3)}, 60 degrees ${finding.specFar.toFixed(3)} (hard cutoff), softness 0.4 ${finding.specSoft.toFixed(3)} against ${finding.specSoftExpected.toFixed(3)}`);
      }
      {
        const finding = entry.outlineSteps;
        const ok = Math.abs(finding.near - 6) <= 1.5 &&
          Math.abs(finding.far - 6) <= 1.5 &&
          Math.abs(finding.wide - 12) <= 1.5 &&
          Math.abs(finding.nearRadius - finding.nearExpectedRadius) <= 2 &&
          Math.abs(finding.farRadius - finding.farExpectedRadius) <= 2 &&
          finding.openLit === 0;
        failed ||= !ok;
        console.log(`  ${"outlineSteps".padEnd(17)} ${ok ? "pass" : "FAIL"}  outline on a black orb over black: width 6 at distance 6 reads ${finding.near.toFixed(3)} px, at distance 12 ${finding.far.toFixed(3)} px; width 12 reads ${finding.wide.toFixed(3)} px; the orb radius ${finding.nearRadius.toFixed(3)} / ${finding.farRadius.toFixed(3)} px against the closed form ${finding.nearExpectedRadius.toFixed(3)} / ${finding.farExpectedRadius.toFixed(3)}; the open plane lights ${finding.openLit} pixels; near runs ${JSON.stringify(finding.nearRuns)}`);
      }
      {
        const finding = entry.anisotropicHighlight;
        const ok = Math.abs(finding.ratio / finding.expected - 1) <= 0.25 &&
          finding.isotropicRatio <= 1.03;
        failed ||= !ok;
        console.log(`  ${"anisotropicHighlight".padEnd(17)} ${ok ? "pass" : "FAIL"}  anisotropic GGX on a black quad, roughness 0.5, light 60 degrees off the normal: the tangent reads ${finding.along.toFixed(4)} and the turned tangent ${finding.across.toFixed(4)}, ratio ${finding.ratio.toFixed(2)} against the closed form ${finding.expected.toFixed(2)} (tolerance 25%); with strength 0 the two rotations read ${finding.isotropic.toFixed(4)} / ${finding.isotropicTurned.toFixed(4)} (ratio ${finding.isotropicRatio.toFixed(4)}, at most 1.03)`);
      }
      {
        const finding = entry.lightRamp;
        const ok = finding.lit > 0.05 &&
          finding.dark <= 0.005 &&
          finding.ratio >= 20 &&
          finding.offRatio <= 1.03;
        failed ||= !ok;
        console.log(`  ${"lightRamp".padEnd(17)} ${ok ? "pass" : "FAIL"}  a toon quad with a threshold map read by the local light direction: light 60 degrees to the left samples the 0.2 half and reads ${finding.lit.toFixed(4)}, the same light to the right samples the 0.8 half and reads ${finding.dark.toFixed(4)} (lit/dark ${finding.ratio.toFixed(1)}, at least 20); without the map the two sides read ${finding.offLeft.toFixed(4)} / ${finding.offRight.toFixed(4)} (ratio ${finding.offRatio.toFixed(4)}, at most 1.03)`);
      }
      {
        const finding = entry.transparentOutline;
        const near = (value, reference) => Math.abs(value - reference) <= reference * 0.1 + 0.004;
        const ok = finding.centre < finding.background * 0.6 &&
          finding.ring > 0.5 &&
          near(finding.outside, finding.background) &&
          finding.additiveCentre < finding.background * 1.05 &&
          finding.additiveCentre > finding.background * 0.5 &&
          finding.additiveRing > 0.5;
        failed ||= !ok;
        console.log(`  ${"transparentOutline".padEnd(17)} ${ok ? "pass" : "FAIL"}  a half-opaque black orb with a 6 px white outline over the studio clear: the centre reads ${finding.centre.toFixed(4)} (the shell is masked out, below 0.6 of the background ${finding.background.toFixed(4)}), the ring ${finding.ring.toFixed(4)} (above 0.5), the background ${finding.outside.toFixed(4)} (within 10% of the clear); additive mode centre ${finding.additiveCentre.toFixed(4)} (the clear, ${finding.additiveBackground.toFixed(4)}) and ring ${finding.additiveRing.toFixed(4)}; opaque mode ring ${(finding.opaqueRing ?? 0).toFixed(4)}; full-opacity ring ${(finding.fullRing ?? 0).toFixed(4)} lit ${finding.fullLit?.length ?? 0} (${(finding.fullLit ?? []).slice(0, 6).join(",")})`);
      }
      {
        const finding = entry.volumeEdgeFade;
        const ok = finding.cornerSoft < finding.cornerNone * 0.5 && finding.centreSoft > finding.centreNone * 0.7;
        failed ||= !ok;
        console.log(`  ${"volumeEdgeFade".padEnd(17)} ${ok ? "pass" : "FAIL"}  edgeFade=0.4 near AABB corner ${finding.cornerSoft.toFixed(3)} vs bare ${finding.cornerNone.toFixed(3)} (<0.5x), centre ${finding.centreSoft.toFixed(3)} vs ${finding.centreNone.toFixed(3)} (>0.7x)`);
      }
      {
        const finding = entry.bakeMap;
        if (process.env.TRACE) console.log(`  bake map entry ${JSON.stringify(finding).slice(0, 900)}`);
        const error = Math.abs((finding.ambient ?? 0) / (finding.expected ?? 1) - 1);
        const ok = error <= 0.1 && Math.abs(finding.bare - 1) <= 0.05 && finding.direct <= 0.02;
        failed ||= !ok;
        console.log(`  ${"bakeMap".padEnd(17)} ${ok ? "pass" : "FAIL"}  a floor wearing the occlusion map painted from its own bake: under ambient light alone near the wall over far ${(finding.ambient ?? 0).toFixed(3)} against the texel ratio ${(finding.expected ?? 0).toFixed(3)} (texels ${(finding.texels ?? [0, 0]).map((value) => value.toFixed(3)).join(" / ")}), error ${(100 * error).toFixed(1)}% (tolerance 10%); without the map the same ratio ${(finding.bare ?? 0).toFixed(3)}; under the key light alone the map shifts the point by ${(100 * (finding.direct ?? 0)).toFixed(1)}% (below 2%)`);
        if (process.env.TRACE) console.log(`  bake map raw ${JSON.stringify(finding.raw)}`);
      }
      for (const [name, text] of [["stillRepeat", "two stills of one tick byte-identical, and the plain frame after them identical to the one before: largest difference"], ["stillLevel", "face radiance of the accumulated frame against the plain one, green channel"]]) {
        const finding = entry[name];
        const ok = name === "stillRepeat" ? finding.measured <= finding.limit : Math.abs(finding.measured / finding.expected - 1) <= 0.02;
        failed ||= !ok;
        console.log(`  ${name.padEnd(17)} ${ok ? "pass" : "FAIL"}  ${text} ${finding.measured.toFixed(3)}${name === "stillLevel" ? ` against ${finding.expected.toFixed(3)}` : ""}`);
      }
      {
        // The declared history, four findings off one measurement (next-version design §17.49)
        const finding = entry.temporal;
        if (process.env.TRACE) console.log(`  temporal raw ${JSON.stringify(finding)}`);
        const leverOn = finding.feature === "taa-upsample" && ["main-pass-resolved", "pre-pass-centres"].includes(finding.depth);
        const named = {
          temporalRest: leverOn && finding.rest <= 0,
          // the history brings the frame no nearer a tint of its own: the mean of a channel moves no farther from the full frame's than the first frame's did
          temporalConverge: finding.settled <= finding.first * 1.02 && finding.settledShift <= finding.firstShift + 0.05,
          temporalReplay: finding.replay <= 0,
          temporalReset: finding.counts[0] === 1 && finding.counts[1] === 17 && finding.counts[2] === 1,
          // and the lever off is the frame every frame took before
          temporalOff: finding.off <= 0,
        };
        for (const [name, ok] of Object.entries(named)) failed ||= !ok;
        console.log(`  ${"temporalRest".padEnd(17)} ${named.temporalRest ? "pass" : "FAIL"}  the scene shaded at half the size and shown at the full one: the first frame of a film is byte-identical to the first frame of the film drawn before and after a jump (largest difference ${finding.rest}), features.temporalUp ${finding.feature}, the depth ${finding.depth}`);
        console.log(`  ${"temporalConverge".padEnd(17)} ${named.temporalConverge ? "pass" : "FAIL"}  the same tick drawn seventeen times: the mean distance from the full frame ${finding.settled.toFixed(3)} levels against ${finding.first.toFixed(3)} on the first frame (no farther), the mean of a channel stands ${finding.settledShift.toFixed(3)} levels from the full frame's, ${finding.firstShift.toFixed(3)} on the first frame (no more than 0.05 farther)`);
        console.log(`  ${"temporalReplay".padEnd(17)} ${named.temporalReplay ? "pass" : "FAIL"}  the film drawn twice from its first frame: the seventeenth frame byte-identical (largest difference ${finding.replay})`);
        console.log(`  ${"temporalReset".padEnd(17)} ${named.temporalReset ? "pass" : "FAIL"}  frames the history holds: ${finding.counts.join(" / ")} after the first frame, the seventeenth and a jump (1 / 17 / 1)`);
        console.log(`  ${"temporalOff".padEnd(17)} ${named.temporalOff ? "pass" : "FAIL"}  the lever off again after the film, the full size back: the plain frame byte-identical to the one before the history came on (largest difference ${finding.off})`);
      }
      for (const [name, text, below] of [["cutoutAbove", "card at 0.6 under cutout, wall light left over", true], ["aoIndirect", "occluded corner under ambient light alone, with occlusion over without", true], ["lampShadow", "point under the card, lamp light left over the no-lamp level", true], ["lampLit", "point beside the shadow, shift relative to the lamp level", true], ["ambientHemisphere", "wall seen from above over level, hemisphere model", true], ["ambientMonotonic", "block top over side, sky model", false]]) {
        const finding = entry[name];
        const ok = below ? finding.measured <= finding.limit : finding.measured >= finding.limit;
        failed ||= !ok;
        const gap = below ? "" : ` (the two side faces differ by ${(100 * finding.sideGap).toFixed(1)}%)`;
        console.log(`  ${name.padEnd(17)} ${ok ? "pass" : "FAIL"}  ${text} ${finding.measured.toFixed(3)}, limit ${finding.limit}${gap}`);
      }
      {
        const finding = entry.volumeLight;
        const error = Math.abs(finding.measured / finding.expected - 1);
        const darkening = finding.measured / finding.unshadowed;
        const ok = error <= 0.12 && darkening < 0.9;
        failed ||= !ok;
        console.log(`  ${"volumeLight".padEnd(17)} ${ok ? "pass" : "FAIL"}  the key light behind the field and marched through it (8 steps): the volume's radiance at the centre ${finding.measured.toFixed(4)} against the reference marcher ${finding.expected.toFixed(4)}, error ${(100 * error).toFixed(1)}% (tolerance 12%); with the march off the same point reads ${finding.unshadowed.toFixed(4)}, so the self-shadow takes it down to ${(100 * darkening).toFixed(0)}%`);
        if (process.env.TRACE) console.log(`  volume light raw ${JSON.stringify(finding.raw)} plain ${JSON.stringify(finding.plainRaw)}`);
        if (process.env.TRACE) console.log(`  volume phase raw ${JSON.stringify(finding.raw)}`);
      }
      {
        const finding = entry.volumePhase;
        const errorBack = Math.abs(finding.back / finding.expectedBack - 1);
        const errorFront = Math.abs(finding.front / finding.expectedFront - 1);
        const ok = errorBack <= 0.15 && errorFront <= 0.15 && finding.back / finding.front > 3;
        failed ||= !ok;
        console.log(`  ${"volumePhase".padEnd(17)} ${ok ? "pass" : "FAIL"}  Henyey-Greenstein g = 0.6: the volume's radiance towards the light over isotropic ${finding.back.toFixed(2)} (reference ${finding.expectedBack.toFixed(2)}), away from the light ${finding.front.toFixed(2)} (reference ${finding.expectedFront.toFixed(2)}); towards is ${(finding.back / finding.front).toFixed(1)}x brighter (above 3)`);
      }
      {
        const finding = entry.fieldLight;
        const multiErr = Math.abs(finding.multi.measured / finding.multi.expected - 1);
        const powderErr = Math.abs(finding.powder.measured / finding.powder.expected - 1);
        const ok = multiErr <= 0.12 && powderErr <= 0.12 && finding.multi.measured > finding.single.measured * 1.3 && finding.powder.measured < finding.noPowder.measured * 0.85;
        failed ||= !ok;
        console.log(`  ${"fieldLight".padEnd(17)} ${ok ? "pass" : "FAIL"}  4-octave multi-scatter ${finding.multi.measured.toFixed(4)} vs ref ${finding.multi.expected.toFixed(4)} (err ${(100 * multiErr).toFixed(1)}%, >1.3x single ${finding.single.measured.toFixed(4)}); powder 0.7 ${finding.powder.measured.toFixed(4)} vs ref ${finding.powder.expected.toFixed(4)} (err ${(100 * powderErr).toFixed(1)}%, <0.85x off ${finding.noPowder.measured.toFixed(4)})`);
      }
      {
        const finding = entry.fieldNormals;
        const error = Math.abs(finding.back.measured / finding.back.expected - 1);
        const change = finding.back.measured / finding.plain.measured - 1;
        const reference = finding.back.expected / finding.plain.expected - 1;
        const front = finding.front.measured / finding.frontPlain.measured - 1;
        const ok = error <= 0.12 && Math.abs(change - reference) <= 0.1 && Math.abs(change) >= LIMITS.noiseChange && Math.abs(front) <= LIMITS.rimNone;
        failed ||= !ok;
        console.log(`  ${"fieldNormals".padEnd(17)} ${ok ? "pass" : "FAIL"}  normalShading 1 and rim 1 on a noise field lit from behind, the centre reads ${finding.back.measured.toFixed(4)} against the reference marcher ${finding.back.expected.toFixed(4)} (error ${(100 * error).toFixed(1)}%, tolerance 12%), ${(100 * change).toFixed(0)}% off its plain reading (reference ${(100 * reference).toFixed(0)}%, at least ${Math.round(100 * LIMITS.noiseChange)}% in size); with the light at the camera the rim moves it by ${(100 * front).toFixed(1)}% (at most ${Math.round(100 * LIMITS.rimNone)}%)`);
        if (process.env.TRACE) console.log(`  field normals raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.volumeNormals;
        const ratioError = Math.abs(finding.ratio / finding.expected - 1);
        const ok = finding.errorLit <= 0.12 && finding.errorDark <= 0.12 && ratioError <= 0.12 && Math.abs(finding.symmetry - 1) <= LIMITS.normalSymmetry && finding.ratio <= LIMITS.normalRatio && finding.ratio >= finding.floor && finding.errorMarched <= 0.12;
        failed ||= !ok;
        console.log(`  ${"volumeNormals".padEnd(17)} ${ok ? "pass" : "FAIL"}  the key light to the left of the blob, flanks ${finding.reach} px either side of the axis: with normalShading 1 the far flank reads ${(100 * finding.ratio).toFixed(0)}% of the near one (reference ${(100 * finding.expected).toFixed(0)}%, at most ${Math.round(100 * LIMITS.normalRatio)}% and at least ${Math.round(100 * finding.floor)}%, the share with no key light at all); without it the two flanks read ${(100 * finding.symmetry).toFixed(1)}% of each other; against the marcher the errors are ${(100 * finding.errorLit).toFixed(1)}% and ${(100 * finding.errorDark).toFixed(1)}% (tolerance 12%); with the key light marched through the field (8 steps) the flanks read ${(100 * finding.marched).toFixed(0)}% (reference ${(100 * finding.expectedMarched).toFixed(0)}%, error ${(100 * finding.errorMarched).toFixed(1)}%)`);
        if (process.env.TRACE) console.log(`  volume normals raw ${JSON.stringify(finding.raw)}`);
      }
      {
        const finding = entry.volumeRim;
        const ok = finding.errorBack <= 0.12 && finding.back - 1 >= LIMITS.rimGain && Math.abs(finding.back - finding.expectedBack) <= 0.1 && finding.front <= 1 + LIMITS.rimNone && finding.centre <= 1 + LIMITS.rimNone && finding.errorMarch <= 0.12 && finding.march <= finding.back + LIMITS.rimNone;
        failed ||= !ok;
        console.log(`  ${"volumeRim".padEnd(17)} ${ok ? "pass" : "FAIL"}  the rim from behind brightens the blob's limb (pixel ${finding.flank.join(",")}) by ${(100 * (finding.back - 1)).toFixed(0)}% (reference ${(100 * (finding.expectedBack - 1)).toFixed(0)}%, at least ${Math.round(100 * LIMITS.rimGain)}%; against the marcher the error is ${(100 * finding.errorBack).toFixed(1)}%, tolerance 12%), lit from the front by ${(100 * (finding.front - 1)).toFixed(1)}% and at the centre by ${(100 * (finding.centre - 1)).toFixed(1)}% (at most ${Math.round(100 * LIMITS.rimNone)}% each); with the key light marched through the field (8 steps) the limb gains ${(100 * (finding.march - 1)).toFixed(0)}% (reference ${(100 * (finding.expectedMarch - 1)).toFixed(0)}%, against the marcher the error is ${(100 * finding.errorMarch).toFixed(1)}%; never more than without the march, since the field between the limb and the light dims it)`);
        if (process.env.TRACE) console.log(`  volume rim raw ${JSON.stringify(finding.raw)}`);
      }
      {
        const finding = entry.volumeReceive;
        const mean = (values) => (values[0] + values[1] + values[2]) / 3;
        const plainError = Math.abs(finding.plainDark.measured / finding.plainDark.reference - 1);
        const error = Math.abs(finding.shadowed.measured / finding.shadowed.reference - 1);
        const marchError = Math.abs(finding.marched.measured / finding.marched.reference - 1);
        const ambient = mean(finding.ambient);
        const kept = finding.shadowed.measured / Math.max(finding.plainDark.measured, 1e-9);
        const untouched = Math.abs(finding.lit.measured / finding.plainLit.measured - 1);
        const ok = plainError <= 0.12 && error <= 0.12 && marchError <= 0.12 && finding.shadowed.measured <= ambient * 1.15 + 0.002 && kept <= LIMITS.receiveKept && untouched <= LIMITS.rimNone;
        failed ||= !ok;
        console.log(`  ${"volumeReceive".padEnd(17)} ${ok ? "pass" : "FAIL"}  the key light's shadow map inside a round blob, a slab on the light's way to its centre: the pixel ${finding.darkPixel.join(",")} reads ${finding.shadowed.measured.toFixed(4)} with receiveShadow 1 (reference ${finding.shadowed.reference.toFixed(4)}, the ambient term alone ${ambient.toFixed(4)}; at most 15% over it) where the unshaded field reads ${finding.plainDark.measured.toFixed(4)}, so it keeps ${(100 * kept).toFixed(0)}% (at most ${Math.round(100 * LIMITS.receiveKept)}%); a pixel clear of the slab (${finding.litPixel.join(",")}) moves by ${(100 * untouched).toFixed(1)}% (at most ${Math.round(100 * LIMITS.rimNone)}%); with the knob at 0 the slab moves the field by ${(100 * plainError).toFixed(1)}% (parity with the marcher, tolerance 12%; with the light marched through the field the shadowed pixel reads ${finding.marched.measured.toFixed(4)} against ${finding.marched.reference.toFixed(4)}, error ${(100 * marchError).toFixed(1)}%)`);
        if (process.env.TRACE) console.log(`  volume receive raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.volumeCast;
        const shadow = (entry_) => `the point under it (${entry_.point.map((value) => value.toFixed(2)).join(",")}; pixel ${entry_.pixel.join(",")}) reads ${(100 * entry_.measured).toFixed(1)}% of its unshaded radiance, as a point that keeps a quarter of the key light reads over the density integrated along the light's axis (${(100 * entry_.reference).toFixed(1)}%; the shader's thirty-two steps alone say ${(100 * entry_.coarse).toFixed(1)}%; error at most ${Math.round(100 * LIMITS.castError)} points), with the knob at 0 the floor there reads ${(100 * entry_.rest).toFixed(1)}% of what it reads with no field (at most ${Math.round(100 * LIMITS.castStill)}% off), and in a frame that holds both fields the blob's centre reads ${(100 * entry_.pair).toFixed(1)}% of what it reads alone (at most ${Math.round(100 * LIMITS.castPair)}% off)`;
        const ok = finding.shadows.every((entry_) => entry_.measured <= 1 - LIMITS.castDepth && Math.abs(entry_.measured - entry_.reference) <= LIMITS.castError && Math.abs(entry_.rest - 1) <= LIMITS.castStill && Math.abs(entry_.pair - 1) <= LIMITS.castPair) && Math.abs(finding.clear - 1) <= LIMITS.castStill;
        failed ||= !ok;
        console.log(`  ${"volumeCast".padEnd(17)} ${ok ? "pass" : "FAIL"}  a field's own shadow on a diffuse floor lit by the key light alone, two round blobs over it: under blob A ${shadow(finding.shadows[0])}; under blob B ${shadow(finding.shadows[1])}; a point clear of both (pixel ${finding.clearPixel.join(",")}) moves by ${(100 * Math.abs(finding.clear - 1)).toFixed(1)}% (at most ${Math.round(100 * LIMITS.castStill)}%)`);
        if (process.env.TRACE) console.log(`  volume cast raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.volumeInside;
        const error = (name) => Math.abs(finding[name].measured / finding[name].reference - 1);
        // the two readings next to each face, and the marcher's word is only asked for where there is something to read
        const parity = ["far", "nearFace", "justIn", "deep", "middle", "late", "almostOut"].every((name) => finding[name].reference < 0.05 || error(name) <= 0.12);
        const ok = parity && finding.middle.measured <= LIMITS.insideEye * finding.far.measured && finding.late.measured <= LIMITS.insideEye * finding.far.measured && Math.abs(finding.past.frame - finding.past.bare) <= 0.002;
        failed ||= !ok;
        console.log(`  ${"volumeInside".padEnd(17)} ${ok ? "pass" : "FAIL"}  the camera walks along its view axis into a noise cloud eight units deep and out of its far side, the centre pixel against the marcher (tolerance 12%): from far outside ${finding.far.measured.toFixed(4)} against ${finding.far.reference.toFixed(4)}; a quarter unit outside the near face ${finding.nearFace.measured.toFixed(4)} against ${finding.nearFace.reference.toFixed(4)}, a quarter unit inside it ${finding.justIn.measured.toFixed(4)} against ${finding.justIn.reference.toFixed(4)}; from the middle ${finding.middle.measured.toFixed(4)} against ${finding.middle.reference.toFixed(4)}, two units before the far face ${finding.late.measured.toFixed(4)} against ${finding.late.reference.toFixed(4)} (both at most ${Math.round(100 * LIMITS.insideEye)}% of the reading from far outside, since the march starts at the eye); past the far face the frame is the one without the field (${(100 * Math.abs(finding.past.frame - finding.past.bare) / Math.max(finding.past.bare, 1e-6)).toFixed(1)}% of it off)`);
        if (process.env.TRACE) console.log(`  volume inside raw ${JSON.stringify(finding)}`);
      }
      {
        const finding = entry.fieldHaze;
        const nearErr = Math.abs(finding.near / finding.expectedNear - 1);
        const farErr = Math.abs(finding.far / finding.expectedFar - 1);
        const ok = nearErr <= 0.05 && farErr <= 0.05 && finding.off < 0.02;
        failed ||= !ok;
        console.log(`  ${"fieldHaze".padEnd(17)} ${ok ? "pass" : "FAIL"}  volume aerial perspective toward horizon sky (mean ${finding.sky.toFixed(3)}): depth 4 reads ${finding.near.toFixed(3)} vs ${finding.expectedNear.toFixed(3)} (err ${(100 * nearErr).toFixed(1)}%), depth 14 reads ${finding.far.toFixed(3)} vs ${finding.expectedFar.toFixed(3)} (err ${(100 * farErr).toFixed(1)}%), haze off ${finding.off.toFixed(3)} (<0.02)`);
      }
      {
        const finding = entry.volumeHalfRes;
        const ok = finding.applied[0] === 0.5 && finding.applied[1] === 64 && finding.meanDiff <= 3.0 && finding.edgeBleed <= 2.0;
        failed ||= !ok;
        console.log(`  ${"volumeHalfRes".padEnd(17)} ${ok ? "pass" : "FAIL"}  half-res (0.5x, 64 steps) vs full-res: mean diff ${finding.meanDiff.toFixed(2)} levels (limit 3.0), foreground occluder edge bleed ${finding.edgeBleed.toFixed(2)} levels (limit 2.0)`);
      }
      {
        const vd = entry.volumeDenoise;
        const kept = (a, b) => Math.abs(a / Math.max(b, 1e-6) - 1);
        // the scene has to have grain to remove, in both frames: the half resolution
        // frame's laplacian over 1.2 levels and the full resolution frame's over it
        const readable = vd.plainLaplace >= 1.2 && vd.fullLaplace > vd.plainLaplace;
        // the cloud beside the occluder against the body: the same change in both
        const beside = (vd.besideLever / vd.besidePlain) / (vd.leverMean / vd.plainMean);
        const ok = readable &&
          vd.leverLaplace <= 0.5 * vd.plainLaplace &&
          vd.leverError <= 0.35 * vd.plainError &&
          vd.leverContrast >= 0.96 * vd.referenceContrast &&
          kept(vd.leverMean, vd.plainMean) <= 0.01 &&
          Math.abs(vd.leverEdge - vd.plainEdge) <= 1 && vd.leverRoughness <= vd.plainRoughness &&
          kept(vd.besideLever, vd.besidePlain) <= 0.02 && beside >= 0.98 && beside <= 1.02 &&
          vd.boxShift <= 0.2 &&
          vd.featureOn === "joint-bilateral" && vd.featureOff === "off";
        failed ||= !ok;
        console.log(`  ${"volumeDenoise".padEnd(17)} ${ok ? "pass" : "FAIL"}  the grain of a half resolution noise volume: the laplacian's rms in the cloud's body x${(vd.leverLaplace / Math.max(vd.plainLaplace, 1e-6)).toFixed(2)} with the filter on (${vd.plainLaplace.toFixed(2)} -> ${vd.leverLaplace.toFixed(2)} levels, limit 0.50; the full resolution frame's own ${vd.fullLaplace.toFixed(2)}, the reference's ${vd.referenceLaplace.toFixed(2)}); the body's error against the full resolution frame under a two pixel gaussian x${(vd.leverError / Math.max(vd.plainError, 1e-6)).toFixed(2)} (${vd.plainError.toFixed(2)} -> ${vd.leverError.toFixed(2)} levels, limit 0.35); what it still changes over six pixels ${vd.leverContrast.toFixed(2)} against the reference's ${vd.referenceContrast.toFixed(2)} (>= 96%; unfiltered ${vd.plainContrast.toFixed(2)}); the body's level ${vd.plainMean.toFixed(2)} -> ${vd.leverMean.toFixed(2)}, the cloud's top edge row ${vd.plainEdge.toFixed(2)} -> ${vd.leverEdge.toFixed(2)} with roughness ${vd.plainRoughness.toFixed(2)} -> ${vd.leverRoughness.toFixed(2)}, the cloud beside the occluder x${(vd.besideLever / Math.max(vd.besidePlain, 1e-6)).toFixed(3)} against the body's x${(vd.leverMean / vd.plainMean).toFixed(3)}, the occluder's face moved ${vd.boxShift.toFixed(3)} levels; features ${vd.featureOn}/${vd.featureOff}`);
        if (process.env.TRACE) console.log(`    volumeDenoise raw ${JSON.stringify(vd)}`);
      }
      const occlusion = entry.volumeOcclusion;
      const occlusionOk = occlusion.measured <= occlusion.limit;
      failed ||= !occlusionOk;
      console.log(`  ${"volumeOcc".padEnd(10)} ${occlusionOk ? "pass" : "FAIL"}  centre pixel shift behind an opaque box ${occlusion.measured} levels, limit ${occlusion.limit}`);
    }
    // what WebGPU refused, when it refused anything: the draws it dropped are what a black frame is
    for (const message of outcome.gpuErrors.slice(0, 5)) console.log(`    WebGPU error: ${message}`);
    failed ||= outcome.glError !== 0 || outcome.gpuErrors.length > 0 || outcome.deviceState !== "alive";
    return failed ? 1 : 0;
  } finally {
    await browser.close();
  }
}

