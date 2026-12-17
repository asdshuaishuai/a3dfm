///|
// The keys of one mesh builder, in the order its code reads them. buildMesh is
// the one command whose keys depend on its kind, so the rule text, the
// diagnostics of a refused build and the parity test that holds both to the
// builder's code all read this one table.
priv struct KindKeys {
  kind : String
  params : Array[Param]
}

///|
// a value above zero and below what a Q16.16 word holds
fn size(name : String) -> Param {
  Param::{ ..above(name, 0.0F, 32_768.0F), open_high: true, }
}

///|
// the same with zero allowed
fn span(name : String) -> Param {
  Param::{ ..range(name, 0.0F, 32_768.0F), open_high: true, }
}

///|
// a flag read as 0 or off: true and false read the same, another whole number
// as on, and a fraction or a string is refused
fn flag(name : String) -> Param {
  count(name, 0.0F, 1.0F)
}

///|
// the keys every builder reads, before the ones of its kind
fn build_shared_params() -> Array[Param] {
  [
    choice("kind", [
      "plane", "box", "sphere", "cylinder", "capsule", "torus", "lathe", "tube",
      "extrude", "grid", "merge", "sdf", "petal", "ripple", "polyline", "lines",
    ]),
    choice("uvLayout", ["legacy", "atlas"]),
  ]
}

///|
fn mesh_build_kinds() -> Array[KindKeys] {
  let points = "points [x, y, z]"
  [
    KindKeys::{
      kind: "plane",
      params: [
        size("width"),
        size("depth"),
        count("segmentsX", 1.0F, 256.0F),
        count("segmentsZ", 1.0F, 256.0F),
      ],
    },
    KindKeys::{
      kind: "box",
      params: [
        size("width"),
        size("height"),
        size("depth"),
        count("segmentsX", 1.0F, 256.0F),
        count("segmentsY", 1.0F, 256.0F),
        count("segmentsZ", 1.0F, 256.0F),
      ],
    },
    KindKeys::{
      kind: "sphere",
      params: [
        size("radius"),
        count("segments", 3.0F, 256.0F),
        count("rings", 2.0F, 256.0F),
      ],
    },
    KindKeys::{
      kind: "cylinder",
      params: [
        span("radiusBottom"),
        span("radiusTop"),
        size("height"),
        count("segments", 3.0F, 256.0F),
        count("rows", 1.0F, 256.0F),
        flag("caps"),
      ],
    },
    KindKeys::{
      kind: "capsule",
      params: [
        size("radius"),
        span("length"),
        count("segments", 3.0F, 256.0F),
        count("capSegments", 1.0F, 256.0F),
      ],
    },
    KindKeys::{
      kind: "torus",
      params: [
        size("majorRadius"),
        size("minorRadius"),
        count("majorSegments", 3.0F, 256.0F),
        count("minorSegments", 3.0F, 256.0F),
      ],
    },
    KindKeys::{
      kind: "lathe",
      params: [
        count("segments", 3.0F, 256.0F),
        range("sweep", 0.0F, 6.2831797F),
        flag("caps"),
        needed(list("profile", 2.0F, 256.0F, 2, "profile points [radius, y]")),
      ],
    },
    KindKeys::{
      kind: "tube",
      params: [
        size("radius"),
        count("segments", 3.0F, 256.0F),
        flag("closed"),
        flag("caps"),
        count("subdivide", 0.0F, 16.0F),
        flag("miter"),
        needed(list("path", 2.0F, 1_024.0F, 3, points)),
      ],
    },
    KindKeys::{
      kind: "extrude",
      params: [
        size("height"),
        needed(list("polygon", 3.0F, 256.0F, 2, "points [x, y]")),
      ],
    },
    KindKeys::{
      kind: "grid",
      params: [
        count("columns", 2.0F, 256.0F),
        count("rows", 2.0F, 256.0F),
        size("width"),
        size("depth"),
        free("heightScale"),
        needed(list("heights", 1.0F, 65_536.0F, -1, "numbers")),
      ],
    },
    KindKeys::{
      kind: "merge",
      params: [
        needed(
          list(
            "parts", 1.0F, 256.0F, 0, "parts { meshId, position, scale, rotation }",
          ),
        ),
      ],
    },
    KindKeys::{
      kind: "sdf",
      params: [
        count("resolution", 4.0F, 48.0F),
        needed(
          list("bounds", 2.0F, 2.0F, 3, "corners [x, y, z], the least first"),
        ),
        needed(list("program", 1.0F, 16_384.0F, 0, "steps")),
      ],
    },
    KindKeys::{
      kind: "petal",
      params: [
        count("columns", 2.0F, 256.0F),
        count("rows", 2.0F, 256.0F),
        span("baseRadius"),
        span("lean"),
        size("height"),
        above("halfAngle", 0.0F, 3.1415935F),
        span("curl"),
        span("noiseAmplitude"),
        size("thickness"),
        whole_free("seed"),
        free("spread"),
        free("twist"),
        Param::{ ..above("peakShift", -1.0F, 1.0F), open_high: true, },
        range("ragged", 0.0F, 1.0F),
      ],
    },
    KindKeys::{
      kind: "ripple",
      params: [
        count("segments", 3.0F, 256.0F),
        count("rings", 1.0F, 256.0F),
        size("radius"),
        range("ringPower", 1.0F, 4.0F),
        free("moundHeight"),
        free("moundRadius"),
        free("ringRadius"),
        free("ringWidth"),
        free("ringDepth"),
        free("waveAmplitude"),
        free("waveFrequency"),
        free("waveDecay"),
        free("noiseAmplitude"),
        free("noiseScale"),
        whole_free("seed"),
        list("field", 11.0F, 11.0F, -1, "numbers"),
      ],
    },
    KindKeys::{
      kind: "polyline",
      params: [
        flag("closed"),
        needed(list("points", 2.0F, 1_024.0F, 3, points)),
      ],
    },
    KindKeys::{
      kind: "lines",
      params: [needed(list("points", 2.0F, 2_048.0F, 3, points))],
    },
  ]
}

///|
// every key a build of that kind reads: the two every kind shares, then its
// own; a kind that does not exist leaves the shared two
fn mesh_build_params(kind : String) -> Array[Param] {
  let params = build_shared_params()
  for keys in mesh_build_kinds() {
    if keys.kind == kind {
      for param in keys.params {
        params.push(param)
      }
    }
  }
  params
}

///|
// the kinds of buildMesh with the keys each one reads, for the reference
fn mesh_build_rule() -> String {
  let kinds : Array[String] = []
  for keys in mesh_build_kinds() {
    let names : Array[String] = []
    for param in keys.params {
      names.push(param.name)
    }
    kinds.push("\{keys.kind}(\{names.join(", ")})")
  }
  "kinds & params: \{kinds.join(", ")}; every key is listed with its range under kinds, and a key the kind does not read is ignored with a warning (AF201); sizes are above 0 and below 32768 unless their range says otherwise, and closed, caps and miter are 0 or 1; a builder is refused with AF301 when its mesh would pass the asset budget (8192 vertices and 49152 indices in the default tier; assetBudget raises it), so a fine sphere, a wide grid or a long tube lowers its counts; a tube's subdivide works on a path of three or more points and doubles the points of every segment at each step, to 1024 points in all; a lathe's sweep is 0 for the full turn and otherwise at most 6.2831797 (2*pi itself is refused: in Q16.16 it is a step past what the builder takes), and its caps close the two cut profiles of a partial sweep, never the ends of the profile; sdf's program is a list of steps: a shape { op, ... } with op sphere, box (halfX, halfY, halfZ), cylinder or capsule (radius, halfHeight), torus (majorRadius, minorRadius) or plane, each at position, scale and rotation; a combiner by name, union, subtract or intersect; or { op: smoothUnion | smoothSubtract, k } and { op: round, radius }; ripple takes its ten shape values as keys, as single-precision numbers with no Q16.16 step (moundRadius, ringWidth and waveDecay above 0, noiseAmplitude 0 or more), or field, 11 numbers that replace those ten and the seed in the order they are listed; polyline and lines produce line-topology meshes rendered as constant-pixel-width screen-space ribbons (width via lineWidth, colours via color or vertexColours); uvLayout is legacy by default (every built-in face maps the whole uv square) and atlas is an explicit opt-in for box and cylinder only (box faces each take a cell of a 3x2 grid; cylinder side takes the top half and the two caps the bottom quadrant each); idempotent by spec: the same spec answers with the mesh that exists"
}
