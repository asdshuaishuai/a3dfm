///|
priv struct Param {
  name : String
  low : Float
  high : Float
  open_low : Bool
  open_high : Bool
  whole : Bool
  vector : Bool
  needed : Bool
  when_kind : String
  choices : Array[String]
  items : Int32
  shape : String
}

///|
priv struct CommandSchema {
  name : String
  topic : String
  summary : String
  rule : String
  params : Array[Param]
}

///|
fn range(name : String, low : Float, high : Float) -> Param {
  Param::{
    name,
    low,
    high,
    open_low: false,
    open_high: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices: [],
    items: 0,
    shape: "",
  }
}

///|
fn count(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), whole: true, }
}

///|
fn above(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), open_low: true, }
}

///|
// a range closed at its lower end and open at its upper one
fn below(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), open_high: true, }
}

///|
fn vector(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), vector: true, }
}

///|
fn choice(name : String, choices : Array[String]) -> Param {
  Param::{
    name,
    low: 0.0F,
    high: 0.0F,
    open_low: false,
    open_high: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices,
    items: 0,
    shape: "",
  }
}

///|
// the classes a bone of a declared skeleton can belong to: a bind may limit
// itself to some of them by name
pub fn bone_parts() -> Array[String] {
  [
    "head", "torso", "upperLimb", "lowerLimb", "tail", "wing", "hand", "foot", "other",
  ]
}

///|
fn free(name : String) -> Param {
  Param::{
    name,
    low: 1.0F,
    high: 0.0F,
    open_low: false,
    open_high: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices: [],
    items: 0,
    shape: "",
  }
}

///|
// A list of `low` to `high` entries, counted by whole numbers. `items` says
// what an entry is: above zero a row of that many numbers (given flat as well,
// as the same numbers one after the other), at -1 a number, at 0 anything.
// `shape` names the entry for a message: "points [x, y, z]", "steps".
fn list(
  name : String,
  low : Float,
  high : Float,
  items : Int32,
  shape : String,
) -> Param {
  Param::{ ..range(name, low, high), whole: true, items, shape, }
}

///|
fn whole_free(name : String) -> Param {
  Param::{ ..free(name), whole: true, }
}

///|
fn needed(param : Param) -> Param {
  Param::{ ..param, needed: true, }
}

///|
fn needed_when(param : Param, kind : String) -> Param {
  Param::{ ..param, needed: true, when_kind: kind, }
}

///|
fn open_vector(name : String, low : Float, high : Float) -> Param {
  Param::{ ..above(name, low, high), vector: true, }
}

///|
fn bounded(param : Param) -> Bool {
  param.choices.length() > 0 || param.low <= param.high
}

///|
let coordinate_span : Float = 16.0F

///|
// the world: 2^30 units to every side of the origin, the same Q16.16 step
let world_span : Float = 1_073_741_824.0F

///|
let maximum_tick : Float = 5_184_000.0F

///|
let half_turn : Float = 3.1415927F

///|
fn spawn_params(mesh : Bool) -> Array[Param] {
  let params : Array[Param] = []
  if mesh {
    params.push(whole_free("meshId"))
  } else {
    params.push(choice("shape", ["cube", "orb", "torus", "cylinder"]))
  }
  params.push(vector("position", -world_span, world_span))
  params.push(open_vector("scale", 0.0F, coordinate_span))
  params.push(vector("rotation", -coordinate_span, coordinate_span))
  params.push(count("color", 0.0F, 16_777_215.0))
  params
}

///|
fn api_schema() -> Array[CommandSchema] {
  let spawn_rule = "position is a world position, every component within -1073741824..1073741824 (2^30 units); scale components must be above zero; built-in shapes are two units wide, so a scale of 1 is a 2x2x2 cube, a cylinder has radius scale.x = scale.z and half-height scale.y, and an orb radius scale.x; rotation is three Euler angles in radians, applied as Z, then X, then Y (R = Ry * Rx * Rz), so [0, yaw, 0] turns about the vertical"
  let place = "id, [x, y, z]: every component " +
    "within -1073741824..1073741824 (2^30 units, a world position)"
  [
    CommandSchema::{
      name: "spawn",
      topic: "scene",
      summary: "adds a built-in shape and returns lastSpawned",
      rule: spawn_rule,
      params: spawn_params(false),
    },
    CommandSchema::{
      name: "spawnMesh",
      topic: "scene",
      summary: "adds an entity that draws a built or uploaded mesh",
      rule: spawn_rule,
      params: spawn_params(true),
    },
    CommandSchema::{
      name: "move",
      topic: "scene",
      summary: "sets an entity position",
      rule: place,
      params: [],
    },
    CommandSchema::{
      name: "scale",
      topic: "scene",
      summary: "sets an entity scale",
      rule: "id, [x, y, z]: every component above 0 and at most 16",
      params: [],
    },
    CommandSchema::{
      name: "rotate",
      topic: "scene",
      summary: "sets an entity rotation in radians",
      rule: "id, [x, y, z]: every component within -16..16; Euler angles applied as Z, then X, then Y (R = Ry * Rx * Rz), so [0, yaw, 0] turns about the vertical",
      params: [],
    },
    CommandSchema::{
      name: "parent",
      topic: "scene",
      summary: "makes an entity a child of another: id, parentId; from then on its position, rotation and scale are taken in the parent frame, the parent scale included, so it follows every track that moves the parent",
      rule: "parentId 0 detaches it; an unknown parent is -4 and a cycle (its own ancestor) is -5; a parent that still has children cannot be deleted (-7): detach or delete them first",
      params: [],
    },
    CommandSchema::{
      name: "delete",
      topic: "scene",
      summary: "deletes an entity: id; its id is not given out again at once",
      rule: "an entity that still carries a track, emitter, collider, lamp, scatter field, skin, children or a space-time structure is refused (-7): clear those first; its label goes with it",
      params: [],
    },
    CommandSchema::{
      name: "material",
      topic: "material",
      summary: "sets the material of an entity: id, config",
      rule: "pattern is 0 solid, 1 checker, 2 grid, 3 slope; scatter wraps the diffuse terminator and passes light from behind the surface; shading is pbr (default) or toon, which bands the diffuse term at n·l = 0.5 and the specular term at n·h = 0.9, with toonSoftness (0-1, default 0) widening each band edge; anisotropic (0-1, default 0) stretches the GGX highlight along the surface tangent and anisotropicRotation (-pi..pi, default 0) turns that tangent about the normal",
      params: [
        whole_free("id"),
        range("metallic", 0.0F, 1.0F),
        range("roughness", 0.0F, 1.0F),
        range("emissive", 0.0F, 4.0F),
        count("pattern", 0.0F, 3.0F),
        above("patternScale", 0.0F, coordinate_span),
        range("clearcoat", 0.0F, 1.0F),
        range("scatter", 0.0F, 1.0F),
        choice("shading", ["pbr", "toon"]),
        range("toonSoftness", 0.0F, 1.0F),
        range("anisotropic", 0.0F, 1.0F),
        range("anisotropicRotation", -3.1415927F, 3.1415927F),
      ],
    },
    CommandSchema::{
      name: "color",
      topic: "material",
      summary: "sets the base colour of an entity: id, 0xRRGGBB",
      rule: "a colour map multiplies it",
      params: [whole_free("id"), count("color", 0.0F, 16_777_215.0)],
    },
    CommandSchema::{
      name: "texture",
      topic: "material",
      summary: "binds a colour map to an entity: id, texture id; the map multiplies the base colour",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "normalTexture",
      topic: "material",
      summary: "binds a tangent-space normal map to an entity: id, texture id; keep a procedural normal map smooth at the texel scale",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "roughnessTexture",
      topic: "material",
      summary: "binds a roughness map to an entity: id, texture id; its green channel multiplies the roughness",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "metallicTexture",
      topic: "material",
      summary: "binds a metallic map to an entity: id, texture id; its blue channel multiplies the metallic value",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "emissiveTexture",
      topic: "material",
      summary: "binds an emissive map to an entity: id, texture id; the colour of the map replaces the emissive colour and is scaled by emissive",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "uvTransform",
      topic: "material",
      summary: "scales and offsets the texture coordinates of an entity: id, { scale: [x, y], offset: [x, y] }; a uvOffset track adds to the offset",
      rule: "scale components above 0 and at most 16, offset components within -16..16; the defaults are scale [1, 1] and offset [0, 0]",
      params: [whole_free("id"), free("scale"), free("offset")],
    },
    CommandSchema::{
      name: "opacity",
      topic: "material",
      summary: "sets entity opacity: id, 0..1",
      rule: "",
      params: [whole_free("id"), range("opacity", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "transmission",
      topic: "material",
      summary: "sets entity transmission: id, 0..1",
      rule: "",
      params: [whole_free("id"), range("transmission", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "frameSize",
      topic: "authoring",
      summary: "sets the frame the plans are laid out for: width and height in pixels, multiples of 4 from 64 up to 1920 by 1080 (768 by 480 is the default); a smaller frame renders at a lower internal resolution and a larger one at a higher one, the page scales both to its canvas",
      rule: "the frame size is runtime state, not scene state: reset keeps it and it is not in the state hash, but it is in the plan hash",
      params: [count("width", 64.0F, 1920.0F), count("height", 64.0F, 1080.0F)],
    },
    CommandSchema::{
      name: "worldBudget",
      topic: "authoring",
      summary: "gives the world its entity budget: entities is how many it has to hold, and the world takes the smallest of four tiers that holds it (64, 256, 1024 or 4096; a world starts at 64)",
      rule: "the budget is not in the state, install or plan hash, so one content hashes alike at every tier; it is a staged command like any other (a rollback takes it back) and reset returns to 64; a budget that is smaller than the slots in use is refused, because entities keep their slots",
      params: [needed(count("entities", 1.0F, 4096.0F))],
    },
    CommandSchema::{
      name: "assetBudget",
      topic: "authoring",
      summary: "declares the asset budget: the default tier (8192 mesh vertices, 1024² textures, 64 bones, 128 tracks) or the hero tier (60000 vertices, 4096² textures, 150 bones, 500 tracks)",
      rule: "the tier is not in the state, install or plan hash, so the same content hashes alike at either tier; reset returns to default; send it before the assets it protects (in applyScene, the first op)",
      params: [choice("tier", ["default", "hero"])],
    },
    CommandSchema::{
      name: "bakeMesh",
      topic: "mesh",
      summary: "bakes geometry-derived fields per vertex of a built or uploaded mesh: id, then any of ao (ambient occlusion, the share of a hemisphere of rays that leaves the surface), curvature (the mean angle between the normals meeting at a point, 0 flat and 1 a right-angle corner of three faces) and thickness (the distance through the solid to the far side); with none of the three the bake is cleared",
      rule: "the bake is part of the mesh content hash and of the install manifest (meshes[].bake: ao, curvature and thickness, one value per vertex); updateMesh bakes again with the same configuration; rays and seed only matter to ao; the rays and the triangles meet by the intersection picking uses, which lets no ray through an edge two triangles share; a ray of the bake within a hundred-thousandth of a triangle's extent of an edge is taken to be on it, so that one landing on a vertex by the symmetry of a mesh does not slip past it",
      params: [
        whole_free("id"),
        free("ao"),
        free("curvature"),
        free("thickness"),
        count("rays", 1.0F, 64.0F),
        count("seed", 0.0F, 65535.0F),
        range("maxThickness", 0.0625F, 16.0F),
      ],
    },
    CommandSchema::{
      name: "vertexColours",
      topic: "mesh",
      summary: "gives a mesh a colour per vertex (rgb in 0..1, three numbers per vertex) that multiplies the base colour, so one draw shades a beak, an eye and feathers differently; none clears them",
      rule: "id is a built or uploaded mesh; pass exactly three numbers per vertex or none; the colours are part of the mesh content hash and of the install manifest (meshes[].colours, packed words with red in the low byte); updateMesh keeps them",
      params: [whole_free("id"), vector("colours", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "skin",
      topic: "mesh",
      summary: "binds a mesh to bone entities: every vertex takes up to four bones with weights, and the renderer moves the vertices by where the bones are against where they were authored, so tracks on the bones deform the mesh with no mesh update per tick",
      rule: "id is a built or uploaded mesh; bones names one to 64 existing entities in palette order (150 under the hero budget of assetBudget) (parent them to the skinned entity so it carries them); indices holds four bones per vertex as positions in that list, weights four numbers per vertex that sum above zero (they are scaled to share 1); the bind pose is the authored pose of every bone, so a bone at its authored pose leaves the mesh rigid; shadows and the depth pre-pass follow the bones; picking tests the bind pose; a bone cannot be deleted while a live mesh is skinned to it (ERR_BUSY): clearSkin first; the skin is part of the mesh content hash and of the install manifest (meshes[].bones and meshes[].skin); the palettes ride on the plan (plan.bones, boneBase per draw); the bind position of a vertex is in the coordinates of the mesh (installManifest().meshes[].vertices: eight floats per vertex, x, y, z, nx, ny, nz, u, v)",
      params: [
        whole_free("id"),
        needed(free("bones")),
        needed(free("indices")),
        needed(free("weights")),
      ],
    },
    CommandSchema::{
      name: "clearSkin",
      topic: "mesh",
      summary: "unbinds a mesh from its bones: the vertices are drawn as authored again",
      rule: "id is a built or uploaded mesh",
      params: [whole_free("id")],
    },
    CommandSchema::{
      name: "skeleton",
      topic: "mesh",
      summary: "declares a skeleton on a target entity: bones name existing entities, their parent in the same declaration, a part class and optional joint limits; the declaration is authoring input, the skin it produces is what the world hashes",
      rule: "target is an existing entity; bones is 1..64 entries (150 under the hero budget of assetBudget) { id, parent, name, part, joint? }; ids and names are unique; parent is 0 or another bone; part is head, torso, upperLimb, lowerLimb, tail, wing, hand, foot or other; joint is { type: revolute|continuous|prismatic|screw, axis, min, max, pitch } and min <= max unless continuous; pitch is the linear travel along the axis per full turn, -4..4 (default 0.25) and only read for screw; a cycle, a missing entity or a bad field is refused; the declaration is not in the state, install or plan hash, and skeletonReport gives its content hash and each joint's type, axis, limits and screw pitch",
      params: [needed(whole_free("target")), needed(free("bones"))],
    },
    CommandSchema::{
      name: "bind",
      topic: "mesh",
      summary: "binds a mesh to a declared skeleton with fixed-mathematics weights: nearest bone segments, inverse-distance falloff, at most four influences, normalized to one; the result is written into the existing skin",
      rule: "meshId is a built or uploaded mesh, target carries a skeleton; maxInfluences is 1..4 (default 4), falloff 1..4 (default 2), parts optionally limits the bind to a list of the bone part classes by name (head, torso, upperLimb, lowerLimb, tail, wing, hand, foot, other), and a misspelt one is refused rather than leaving vertices unweighted; gate components keeps a weight inside the mesh connected component its bone belongs to (the air-gap gate), gate geodesic walks the triangle edges from each bone's nearest vertices and weights by surface distance, so a weight cannot jump across an air gap inside one connected component; rigidVertices 0..256 makes a component that small move as one bone; the weights are written through skin, so the mesh and install hash change and the renderer is untouched; the bind pose is the bones' authored pose; skeletonReport reads the weights back",
      params: [
        needed(whole_free("meshId")),
        needed(whole_free("target")),
        count("maxInfluences", 1.0F, 4.0F),
        range("falloff", 1.0F, 4.0F),
        free("parts"),
        choice("gate", ["none", "components", "geodesic"]),
        count("rigidVertices", 0.0F, 256.0F),
      ],
    },
    CommandSchema::{
      name: "skeletonReport",
      topic: "authoring",
      summary: "reports a skeleton declaration: its content hash, bone and root counts, joint limits and the bind reports of its meshes, including the probe rotation at every non-leaf joint",
      rule: "target carries a skeleton; the report is read-only; the content hash covers ids, parents, names, parts, joints and limits; a bind report gives the per-vertex weight sum range, the maximum influences and the unweighted vertices, and probes every non-leaf joint ±30° about its axis at the bind pose: probeRotations is the number of probes, probeStretchP99 the 99th percentile of relative edge-length change, probeRigidError the same over edges whose two ends lie wholly inside or wholly outside the rotated subtree (zero when the rigid weights are exact)",
      params: [needed(whole_free("target"))],
    },
    CommandSchema::{
      name: "paint",
      topic: "mesh",
      summary: "paints a texture over a mesh's parameter domain and returns { code, id, hashHex, width, height }: the mesh's normals and baked fields rasterised per texel, then edge-preserving diffusion from sparse seeds, which hold, so the seeds' colour (or roughness or height) fills the domain without crossing geometric edges",
      rule: "meshId is a built or uploaded mesh; resolution is a power of two from 16 to 512; channel picks what the texture carries: color (rgb from the seeds' color), roughness and height (grey, from the seeds' own value) are filled from one to 64 seeds [{ u, v, color, roughness, height }] with u and v from 0 to 1; ao, curvature and thickness map that baked field in grey, need bakeMesh first and take no seeds; the fill is the fixed point of an edge-preserving diffusion solved by multigrid, so the seeds' colour (or roughness or height) fills each connected chart of the layout and stops at a geometric edge: a face whose normals meet at more than seamAngle degrees carries nothing; edge is the tensor difference across a face that slows the diffusion fourfold; iterations are extra red-black half-sweeps on the finest grid after the solve (the solve is already converged, so they move nothing visible); diffusivity only scales the weights and no longer changes a converged fill; the same spec over the same mesh content returns the texture that already exists; a rebaked or updated mesh is not repainted: paint again",
      params: [
        whole_free("meshId"),
        choice("channel", [
          "color", "roughness", "height", "ao", "curvature", "thickness",
        ]),
        count("resolution", 16.0F, 512.0F),
        count("iterations", 0.0F, 64.0F),
        range("diffusivity", 0.0F, 1.0F),
        range("edge", 0.03125F, 4.0F),
        range("seamAngle", 1.0F, 180.0F),
        free("seeds"),
      ],
    },
    CommandSchema::{
      name: "bakeTexture",
      topic: "mesh",
      summary: "bakes a texture from a field program and returns { code, id, hashHex, width, height }: a program of words, each node an opcode and its operands, evaluated per texel of a width by height grid inside the engine, the last four nodes the red, green, blue and alpha in 0..1",
      rule: "width and height are from 1 to 4096 and their texels' bytes must fit a texture; program is an array of at most 65536 whole numbers: a node is an opcode word (the FIELD_* constants) and as many operand words as it takes, and an operand that names a node is the index of an earlier one; a noise, an fbm and a plate name two nodes for the coordinates and carry their lattice, seed, hash and blend as words, a number being the bits of a single-precision value; the same program is the same bytes on every backend, in single precision, rounded to a byte as (clamp(x) * 255 + 0.5) floored; the opcodes are the FIELD_* constants the engine re-exports",
      params: [whole_free("width"), whole_free("height"), free("program")],
    },
    CommandSchema::{
      name: "still",
      topic: "authoring",
      summary: "renders one tick on the bound renderer as a still frame: samples jittered frames of that tick averaged into a float target, with a thin lens of the given aperture focused at the focus distance",
      rule: "changes no state and needs setRenderer first; the tick defaults to the current one and is validated like renderAt; the blur disc of a point at depth d has the radius aperture * focal / focus * |1 - focus / d| in world units, so the frame stays sharp at the focus distance; 16 samples take about 16 frames of time",
      params: [
        count("tick", 0.0F, maximum_tick),
        count("samples", 1.0F, 64.0F),
        range("aperture", 0.0F, 1.0F),
        range("focus", 0.25F, 200.0F),
      ],
    },
    CommandSchema::{
      name: "observeText",
      topic: "authoring",
      summary: "returns the observed state as compact text: a delta against the previous observeText that lists only the entities and fields that changed, every number at four decimals",
      rule: "the first call, or all: true, lists every entity; after a failed command it prints only that error and its diagnostics and keeps the baseline, so nothing that changed before is lost; a sync line appears when the last frame plan or still is older than the current revision; it changes nothing",
      params: [free("all")],
    },
    CommandSchema::{
      name: "applyScene",
      topic: "authoring",
      summary: "replaces the whole scene in one transaction: resets the world (with the seed, default 1) and then runs the ops in order, each `{ method, args }` calling the engine method of that name",
      rule: "every op runs on a staged revision that is committed once at the end; the first op the engine rejects rolls the whole batch back (the previous scene, its tick and its labels stay) and the result names its index and diagnostics; at most 512 ops; only scene commands are accepted (spawn, move, material, track, lamp, buildMesh, worldBudget and the like), not reset, frameSize, updateMesh, still or any read; the scene starts at tick 0; returns { code, ops, failedOp, failedMethod, joined, created, diagnostics, state }, created listing what each op made ({ op, method, id }: the entity of a spawn, the mesh or texture of a build or upload); each diagnostic carrying the index of its op; inside a revision that beginRevision opened the batch joins it instead: a good one leaves that revision staged for its owner to commit, a failed one rolls the whole open revision back; inside transact it is refused",
      params: [free("ops"), whole_free("seed"), free("canonical")],
    },
    CommandSchema::{
      name: "canonicalDigest",
      topic: "authoring",
      summary: "returns the canonical SHA-256 digests of the active state, for a receipt: { version, protocol, staged, tick, sequence, code, worldSha256, installSha256, planSha256, ms }",
      rule: "the world digest is the authoritative world as a versioned word stream; the install digest is the install region followed by the bytes of every mesh and texture it references; the plan digest is the plan at the current tick; the call renders once, so it costs a plan evaluation and a pass over the installed bytes; code is the plan's, and below 0 the plan did not render (its digest then covers the header only) while the diagnostics say why",
      params: [],
    },
    CommandSchema::{
      name: "exportBundle",
      topic: "authoring",
      summary: "writes the scene as it stands to bytes, for storage: { code, bytes, words, diagnostics, ms }, bytes a Uint8Array",
      rule: "the bundle is the world, the mesh and texture stores with their content, the tick, the three canonical digests and the labels; `note` is a string the page keeps with the scene and gets back from importBundle; refused (ERR_BUSY) while a revision is staged and over the texture window's 64 MiB (ERR_CAPACITY); a bundle is a build product: bake it once (npm run bake) and load it wherever the page is deployed, and a scene loaded from it has the identity it had when it was made",
      params: [free("note")],
    },
    CommandSchema::{
      name: "importBundle",
      topic: "authoring",
      summary: "makes a bundle's bytes the scene, whole: { code, note, observation, diagnostics, ms, hostMs }",
      rule: "the engine reads the stream back and works its digests out again: a bundle that is not one, is cut short, names another protocol or plan, or does not reproduce its own digests is refused (ERR_MALFORMED) and the scene stays as it was; a staged revision is ERR_BUSY; the labels and the note come back with it, and the loaded scene's stateHashHex, installHashHex and canonical digests are the ones it had when the bundle was made",
      params: [free("bytes")],
    },
    CommandSchema::{
      name: "patchScene",
      topic: "authoring",
      summary: "patches the current scene in one transaction: runs the ops in order, each `{ method, args }` calling the engine method of that name",
      rule: "like applyScene without the reset: every op runs on a staged revision that is committed once at the end; the first op the engine rejects rolls the whole patch back and the result names its index and diagnostics; at most 512 ops; only scene commands are accepted; returns { code, ops, failedOp, failedMethod, joined, created, diagnostics, state }, created listing what each op made ({ op, method, id }: the entity of a spawn, the mesh or texture of a build or upload); each diagnostic carrying the index of its op; inside a revision that beginRevision opened the patch joins it instead: a good one leaves that revision staged for its owner to commit, a failed one rolls the whole open revision back; inside transact it is refused",
      params: [free("ops"), free("canonical")],
    },
    CommandSchema::{
      name: "rsi",
      topic: "authoring",
      summary: "runs one controlled improvement: the mutations build candidates, each is tried on a staged revision and scored by the metrics, and only one that beats the incumbent is committed, so the scene moves towards the objective within the budget",
      rule: "target is the entity the metrics and mutations are about; metrics is one to sixteen of { kind: distance (from and to are target, camera, cameraTarget, light or [x, y, z], plus offset), field (of target or environment: the number to), picking (a columns x rows grid of probes over the frame: miss, offTarget and the middle probe's centre), lint (error findings and entities out of view), coverage (the shortfall under min), physics (the findings), clearance (the shortfall under min against every other entity), cost (the cost model's estimate of the frame in milliseconds, on backend webgl2, webgpu or max, the default; with budget, the shortfall over it, and nothing within it), radiance (the target's surface towards the camera, read without a frame by the default path of the main shaders: to is the value it should reach, as is luminance (the default), r, g or b, space is display (the default) or linear, the frame's value before the tone curve, and normal [x, y, z] names the facing in world units, towards the camera by default; the reading is reported as read; the surface point is where the facing leaves the entity's shape and the key light's shadow is the other entities' shapes; an effect the default path does not draw, on the target or in the environment, is warned of as AF210) }, each with weight (default 1), goal (default 0) and its own name; a metric is worth round(value * 1000) and the score is 100000 minus their weighted sum; hard is any of lint, inView, physics, targetHit, cost (a frame over the smallest budget a cost metric names, so the spec then needs one): a candidate that breaks one is rejected whatever it scores, and one that keeps them beats an incumbent that breaks them; mutations is one to 64 of cameraFocus, move, scale, rotate, material, light, environment (each stepping by rate towards to), sweep (steps candidates from..to of one field), jitter (steps offsets of at most amount, drawn from seed) and set (ops: an explicit candidate of scene commands); the schedule is tried in order, rounds (default 1) times, and the first budget that runs out ends the run: candidates (default 16), or ms (default 0, none); tier is the quality levers the cost is read at, an object as a page states a quality tier in (left out, every effect is on and at its full resolution); acceptance is score (strictly better by tolerance, the default) or pareto (that, and no metric worse by more than slack), and threshold is a score to stop at; a run needs no renderer, leaves the tick and the selection where they were, and is refused (-7) while a revision is open, inside transact included; it returns { code, candidates, accepted, rounds, stopped: goal, threshold, budget, time, done or refused, baseline, best, history, state, diagnostics, ms }, where baseline and best carry { score, metrics: [{ name, value, term, goal, read for a radiance metric }], stateHash, planHash } with the planHash of the published plan, and cost { webgl2, webgpu } in milliseconds when the spec reads the cost, and each history entry carries { index, mutation, op, step, accepted, rejected: invalid, refused, hard: <name>, score or pareto, code, message, score, metrics, stateHash, planHash } with the planHash of the staged candidate",
      params: [
        count("target", 0.0F, 64.0F),
        count("tick", -1.0F, maximum_tick),
        count("seed", 0.0F, 65_535.0F),
        needed(free("metrics")),
        free("hard"),
        needed(free("mutations")),
        count("rounds", 1.0F, 512.0F),
        free("budget"),
        free("acceptance"),
        free("tier"),
      ],
    },
    CommandSchema::{
      name: "aoTexture",
      topic: "material",
      summary: "binds an ambient-occlusion map: id, texture id; the map's red channel caps the screen-space occlusion, so only indirect diffuse light darkens where the map is dark",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "lightRamp",
      topic: "material",
      summary: "binds the shadow-threshold map a toon-shaded entity reads by its local light direction: id, texture id",
      rule: "0 unbinds; an unknown texture id is -4; the map's red channel is the n·l threshold, sampled at the direction to the key light in the entity's local frame; it only changes the toon branch, so a pbr entity ignores it",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "heightTexture",
      topic: "material",
      summary: "binds a height map: id, texture id; with heightScale above zero every texture lookup of the entity is offset along the view ray by the map's red channel times the scale (parallax offset mapping)",
      rule: "0 unbinds; an unknown texture id is -4; the map does not perturb the normal",
      params: [whole_free("id"), whole_free("textureId")],
    },
    CommandSchema::{
      name: "heightScale",
      topic: "material",
      summary: "sets how far the height map displaces lookups: id, 0..1 in world units (0 is the default and leaves the frame unchanged)",
      rule: "",
      params: [whole_free("id"), range("scale", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "shell",
      topic: "material",
      summary: "sets grazing-angle shell attenuation: id, { edge, rim } each in 0..8 (0,0 is the default and leaves the frame unchanged)",
      rule: "when either exponent is above zero, back-facing fragments (dot(geometricNormal, view) <= 0) are discarded to avoid double blending on closed shells, and opacity or additive radiance is multiplied by the peak-normalised envelope mu^edge * (1 - mu)^rim / h_max where mu = dot(n, v); edge > 0 feathers the silhouette smoothly to zero, rim > 0 brightens grazing angles, and both together form a limb shell that vanishes at the outer edge and at the centre",
      params: [
        whole_free("id"),
        range("edge", 0.0F, 8.0F),
        range("rim", 0.0F, 8.0F),
      ],
    },
    CommandSchema::{
      name: "lineWidth",
      topic: "material",
      summary: "sets the screen-space width of a line-topology mesh in pixels: id, 0.5..32 (1 is the default)",
      rule: "used only when the entity draws a mesh built with kind polyline or lines; triangle meshes ignore it",
      params: [whole_free("id"), range("width", 0.5F, 32.0F)],
    },
    CommandSchema::{
      name: "outline",
      topic: "material",
      summary: "draws a screen-space outline around a closed mesh: id, { width, color }; width is 0..32 pixels (0 clears it)",
      rule: "the outline is the back faces of the mesh expanded along its normals in screen space, so its width stays the same at any distance; open meshes and line topology show none, and the shell writes depth before the object draws, so it sits behind the surface and outside its silhouette",
      params: [
        whole_free("id"),
        range("width", 0.0F, 32.0F),
        count("color", 0.0F, 16_777_215.0),
      ],
    },
    CommandSchema::{
      name: "specular",
      topic: "material",
      summary: "sets the dielectric specular level: id, 0..1 (1 is the default 0.04 reflectance, 0 leaves no specular lobe)",
      rule: "",
      params: [whole_free("id"), range("specular", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "opacityMode",
      topic: "material",
      summary: "sets how opacity is applied: id, auto (blend below 1), opaque (ignore opacity), cutout (discard below half, depth written), additive (light adds, no depth), hidden (not drawn at all)",
      rule: "a hidden entity is a pose: it keeps its transform, tracks, children, lamp and collider, and draws nothing",
      params: [
        whole_free("id"),
        choice("mode", ["auto", "opaque", "cutout", "additive", "hidden"]),
      ],
    },
    CommandSchema::{
      name: "absorption",
      topic: "material",
      summary: "sets entity absorption: id, 0..1",
      rule: "",
      params: [whole_free("id"), range("absorption", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "ior",
      topic: "material",
      summary: "sets the index of refraction a transmissive material bends light by: id, 1.0..2.5 (1.5 is the default glass-like value)",
      rule: "the value is used at both interfaces of a transmissive surface and changes the total-internal-reflection angle; only a non-default value enters the state, install, plan or snapshot hash and the instance group key; the internal scattering is the material's scatter",
      params: [whole_free("id"), range("ior", 1.0F, 2.5F)],
    },
    CommandSchema::{
      name: "lamp",
      topic: "light",
      summary: "hangs a fill light on an entity",
      rule: "at most 3 lamps; deleting the entity needs clearLamp first",
      params: [
        whole_free("target"),
        count("color", 0.0F, 16_777_215.0),
        range("intensity", 0.0F, 8.0F),
      ],
    },
    CommandSchema::{
      name: "clearLamp",
      topic: "light",
      summary: "removes the lamp of an entity: target",
      rule: "",
      params: [whole_free("target")],
    },
    CommandSchema::{
      name: "spaceTime",
      topic: "spacetime",
      summary: "makes an entity the carrier of a space-time structure: light is integrated through it along null geodesics instead of drawn straight, so whatever is behind it is lensed, and a ray that never comes back is all a black hole is",
      rule: "one structure per world; it replaces the one before it, and it cannot move to another entity while celestial matter is still on the old one; radius is the Schwarzschild radius in world units, where rays terminate; extent is how far out the structure bends light, from four radii to 32 units, by default thirty-two radii; the carrier is a pose, not a body: hide it with opacityMode hidden unless you want a body drawn there; deleting it needs clearSpaceTime first",
      params: [
        whole_free("target"),
        choice("metric", ["schwarzschild"]),
        range("radius", 0.0625F, 2.0F),
        range("extent", 0.25F, 32.0F),
      ],
    },
    CommandSchema::{
      name: "celestial",
      topic: "spacetime",
      summary: "puts celestial matter on the carrier of a structure: an accretion disk is a thin Keplerian flow of emitting plasma, met along the bent rays, so its far side shows above and below the shadow",
      rule: "the target must already carry the structure (spaceTime first); inner and outer bound the disk in multiples of the structure's radius (3 is the innermost stable circular orbit, the default; nothing orbits stably below it and 1.5 is the photon sphere); outer is at least inner; the disk turns at the Keplerian rate, so its approaching side is brighter and bluer (relativistic beaming, Doppler and gravitational shift); loop above 0 rounds the disk's pattern speeds to whole turns per loop of that many ticks so the disk repeats exactly; turbulence is the strength of the disk's pattern (0 is a smooth disk); deleting the carrier needs clearCelestial first",
      params: [
        whole_free("target"),
        choice("kind", ["accretionDisk"]),
        range("inner", 1.5F, 8.0F),
        range("outer", 2.0F, 16.0F),
        count("temperature", 1000.0F, 40_000.0),
        range("brightness", 0.0F, 16.0F),
        range("timeScale", 0.0F, 64.0F),
        count("loop", 0.0F, maximum_tick),
        range("turbulence", 0.0F, 1.0F),
      ],
    },
    CommandSchema::{
      name: "clearCelestial",
      topic: "spacetime",
      summary: "removes the celestial matter from the carrier of a structure: target",
      rule: "",
      params: [whole_free("target")],
    },
    CommandSchema::{
      name: "clearSpaceTime",
      topic: "spacetime",
      summary: "removes the space-time structure from its carrier: target",
      rule: "clear the celestial matter first",
      params: [whole_free("target")],
    },
    CommandSchema::{
      name: "scatter",
      topic: "volume",
      summary: "gives an entity a volumetric field over a box: the emitter's particles diffused or advected, or a procedural density defined by parameters",
      rule: "source emitter (the default) needs the target to carry an emitter within 16 units of the anchor and takes resolution, iterations, diffusivity and operator; source noise needs none of them and takes octaves, frequency, seed, coverage, detail, warp, baseFeather and density (its density is a function of position, so resolution only sets the sampling grid of sampleScatter and the uvOffset track drifts it); at most 2 scatter fields; deleting the entity needs clearScatter first; the field is a pure function of the tick unless carry is set: carry (from 0 and below 1) is the share of an emitter's field that stays for the next tick, the tick's new samples making up the rest, so each tick runs the operator's steps on the two together, the field remembers about 1 / (1 - carry) ticks back, its amount at a steady emitter does not depend on carry, and the scene becomes state time (stepped like colliding particles, with checkpoints, a step budget that counts a carried field's operator steps and warmSimulation; a noise field takes no carry); anisotropy is the Henyey-Greenstein g of the volume's scattering (0 scatters equally in every direction, towards 1 forwards towards the light) and lightSteps is how many steps the key light is marched through the field from every sample for its self-shadowing (0 switches it off); scatterOctaves is how many multiple-scattering octaves shape the key light (1 is single scattering), powder darkens dense back-lit edges and ambientGradient darkens the bottom of the field against its top; normalShading darkens the side of a dense part that faces away from the key light by the gradient of its density (with lightSteps on, only where the march finds the field between them opaque, so thin cloud stays lit) and rim brightens the thin edges of a volume lit from behind; receiveShadow lets the key light's shadow map keep geometry's shadow off the field (a sample behind a wall is not lit) and castShadow throws the field's own shadow onto the geometry under it (the ground under a cloud darkens); all of these default to off and only shape the volume. A field over a closed-form emitter that nothing moves repeats with the emitter's period, and its cells are remembered phase by phase (sampleScatter says so in repeats), so after one period nothing is evaluated for it; a track on the emitter or on anything it hangs from, a colliding emitter, carry, or a period too long to remember turns that off",
      params: [
        whole_free("target"),
        choice("source", ["emitter", "noise"]),
        count("octaves", 1.0F, 6.0F),
        range("frequency", 0.0625F, 16.0F),
        whole_free("seed"),
        range("coverage", 0.0F, 1.0F),
        range("detail", 0.0F, 1.0F),
        range("warp", 0.0F, 1.0F),
        range("baseFeather", 0.01F, 1.0F),
        range("density", 0.0F, 8.0F),
        count("resolution", 2.0F, 16.0F),
        count("iterations", 0.0F, 64.0F),
        range("diffusivity", 0.0F, 1.0F),
        free("centre"),
        free("halfExtent"),
        range("extinction", 0.0F, 8.0F),
        range("emission", 0.0F, 4.0F),
        choice("operator", ["isotropic", "anisotropic", "advect"]),
        range("anisotropy", 0.0F, 1.0F),
        count("lightSteps", 0.0F, 16.0F),
        range("edgeFade", 0.0F, 1.0F),
        count("scatterOctaves", 1.0F, 4.0F),
        range("powder", 0.0F, 1.0F),
        range("ambientGradient", 0.0F, 1.0F),
        range("normalShading", 0.0F, 1.0F),
        range("rim", 0.0F, 1.0F),
        range("receiveShadow", 0.0F, 1.0F),
        range("castShadow", 0.0F, 1.0F),
        below("carry", 0.0F, 1.0F),
      ],
    },
    CommandSchema::{
      name: "emitter",
      topic: "time",
      summary: "attaches a closed-form particle emitter to an entity",
      rule: "period must be at least life, burst at most period and phase below period; at most 256 particles per emitter and 1024 in total; the target has to stand within 16 units of the anchor, everywhere its position tracks can take it (engine.anchor moves the anchor); deleting the entity needs clearEmitter first",
      params: [
        whole_free("target"),
        count("count", 1.0F, 256.0),
        range("speed", 0.0F, 16.0F),
        range("spread", 0.0F, half_turn),
        range("tilt", -half_turn, half_turn),
        range("gravity", 0.0F, 64.0F),
        count("life", 1.0F, maximum_tick),
        count("period", 1.0F, maximum_tick),
        whole_free("seed"),
        range("floor", -coordinate_span, coordinate_span),
        count("trail", 0.0F, 3.0),
        count("burst", 0.0F, maximum_tick),
        range("stretch", 0.0F, 1.0F),
        count("phase", 0.0F, maximum_tick),
        free("collide"),
        range("restitution", 0.0F, 1.0F),
        range("friction", 0.0F, 1.0F),
        range("drag", 0.0F, 4.0F),
        range("settleSpeed", 0.0F, 2.0F),
      ],
    },
    CommandSchema::{
      name: "clearTrack",
      topic: "time",
      summary: "removes a track: track id",
      rule: "",
      params: [whole_free("id")],
    },
    CommandSchema::{
      name: "clearEmitter",
      topic: "time",
      summary: "removes the emitter of an entity: target",
      rule: "a scatter field over it is refused until clearScatter",
      params: [whole_free("target")],
    },
    CommandSchema::{
      name: "warmSimulation",
      topic: "time",
      summary: "advances stateful colliding particle simulation in bounded chunks toward a target tick: targetTick, budgetSteps",
      rule: "targetTick 0..5184000, budgetSteps 1..3600 (default 3600); returns { code, reachedTick, targetTick, done, steps, checkpoints, digestHex, ms, diagnostics }",
      params: [],
    },
    CommandSchema::{
      name: "bakeIK",
      topic: "time",
      summary: "bakes contact windows into IK poses and position track specs: each window holds its target for start..start+length, sampled every step ticks; returns { code, samples, tracks, residualMax }",
      rule: "bones is 2..32 entity ids in root-to-tip order; windows is 1..64 [{ start, length, target }] with integer start/length 1..5184000 and world targets; windows may not overlap; pole is an optional world point shared by every window; step is 1..60 (default 1) and iterations 1..64 (default 16); each sample runs the same FABRIK as solveIK from the current authored chain; tracks are [{ target, property: position, kind: keys, interp: linear, mode: clamp, length, keys }] ready for engine.track; nothing is written to the world and the state hash does not change",
      params: [
        needed(free("bones")),
        needed(free("windows")),
        free("pole"),
        count("step", 1.0F, 60.0F),
        count("iterations", 1.0F, 64.0F),
      ],
    },
    CommandSchema::{
      name: "solveIK",
      topic: "time",
      summary: "solves a multi-bone chain with FABRIK: bones is the chain from root to tip, target the world place the tip should reach; returns { code, reachable, residual, iterations, positions }",
      rule: "bones is 2..32 entity ids in root-to-tip order; every consecutive pair needs a non-zero distance; iterations is 1..64 (default 16); the solver never moves the world: it returns the solved joint positions and whether the target was reachable; pole is an optional world point that picks the plane the chain bends in (without it FABRIK keeps the current bend plane); when it is out of reach the chain points straight at it and residual is the missing distance; deterministic for the same positions and target",
      params: [
        needed(free("bones")),
        needed(free("target")),
        free("pole"),
        count("iterations", 1.0F, 64.0F),
      ],
    },
    CommandSchema::{
      name: "track",
      topic: "time",
      summary: "defines or replaces a time track bound to an entity property",
      rule: "id is 1..128 (500 under the hero budget of assetBudget); keys are [tick, x, y, z], at most 1024 of them, with ticks non-negative, at most length and strictly increasing; start plus length stays within 5184000; a lampIntensity track needs a lamp on its target, a scatterIterations or scatterDiffusivity track a scatter field (iterations 0-64 whole steps, diffusivity 0-1); an absolute track of position, cameraPosition, cameraTarget or lightPosition names world places within -1073741824..1073741824 (2^30 units), except on a target that emits, collides or carries a field, which the track has to keep within 16 units of the anchor; relative tracks add to the absolute result and carry offsets within -16..16; noise, orbit and spring values are validated over the whole range they can reach; angles: true (rotation only) reads the components as angles that may turn many times, keys up to 4096 radians, the entity receiving the same orientation modulo 2*pi; wrap: [wx, wy, wz] (position only) gives each axis a spatial period, 0 for none, so the track brings what it moves back within half a period of the authored position instead of running away from the authored position (a relative track's keys on a wrapped axis reach 32); an orbit runs clockwise seen from above (+x towards +z), phase counts ticks and yaw turns the axes of the ellipse about the vertical; a spring is the damped second-order step response from from to to: x(t) = to - (to - from) * e^(-zeta * omega * t) * (cos(omega_d * t) + zeta * omega / omega_d * sin(omega_d * t)) with omega_d = omega * sqrt(1 - zeta^2), zeta = damping and t in seconds; an oscillate track is base + amplitude * sin(2*pi*frequency*t + phase) with frequency in (0, 64] Hz, amplitude per axis >= 0 and phase -2*pi..2*pi radians, and in loop mode length * frequency has to be a multiple of 60 (a whole number of cycles, so the seam joins) or the track is rejected; a rate track takes from and keys [[tick, vx, vy, vz], ...] whose values are velocities per second and integrates them over ticks from the first key (the value at that tick is from), with the same reach/anchor checks; a pattern track takes keys [[tick, x, y, z], ...] with the first key at tick 0 and the last before length, requires mode loop, and interpolates from the last key back to the first across the seam, so the value (and smooth/ease tangents) are continuous through the loop; hold/shortest/slerp are not allowed on a pattern; interp is linear, smooth, hold (each segment keeps the key before it until the next key) or ease (smootherstep within the segment) for any keys and, for the keys of a rotation, also shortest (each component takes the shortest angular step from the key before it, so a key comes to read the angle nearest the previous one and 3 to -3 passes through pi; a whole turn is no turn, use linear for that) or slerp (the orientation along the shortest arc between the two keys; absolute tracks only); sampleTracks reports the velocity of a rotation as the difference taken the short way round interp spline (keys only) draws a cubic through the keys: it leaves each key with the slope of the keys around it, so no key is a stop; where the keys lie on one line, equally spaced, it is the linear track to the bit, and it stays between the lowest and the highest key around each segment; kind periodicNoise takes the noise track's parameters and needs mode loop with length times frequency a multiple of 60 (a loop holds a whole number of cells of its lattice), so the seam of the loop is inside the noise, in value and in slope, and nothing is faded over it",
      params: [
        needed(count("id", 1.0F, 128.0)),
        whole_free("target"),
        choice("property", [
          "position", "scale", "rotation", "opacity", "emissive", "uvOffset", "roughness",
          "metallic", "transmission", "clearcoat", "color", "lampIntensity", "scatterIterations",
          "scatterDiffusivity", "cameraPosition", "cameraTarget", "lightPosition",
          "lightColor", "ambientColor",
        ]),
        choice("kind", [
          "keys", "orbit", "spring", "noise", "oscillate", "rate", "pattern", "periodicNoise",
        ]),
        choice("mode", ["clamp", "loop", "pingpong"]),
        choice("interp", [
          "linear", "smooth", "shortest", "slerp", "hold", "ease", "spline",
        ]),
        count("start", 0.0F, maximum_tick),
        needed(count("length", 1.0F, maximum_tick)),
        count("offset", -maximum_tick, maximum_tick),
        free("relative"),
        free("angles"),
        vector("wrap", 0.0F, 32.0F),
        free("keys"),
        free("base"),
        free("amplitude"),
        free("frequency"),
        free("phase"),
        free("from"),
        free("centre"),
        free("radii"),
        whole_free("period"),
        whole_free("phase"),
        free("yaw"),
        free("from"),
        free("to"),
        needed_when(range("omega", 0.0625F, 64.0F), "spring"),
        needed_when(range("damping", 0.0F, 4.0F), "spring"),
        free("base"),
        free("amplitude"),
        needed_when(above("frequency", 0.0F, 64.0F), "noise|periodicNoise"),
        needed_when(count("octaves", 1.0F, 4.0), "noise|periodicNoise"),
        whole_free("seed"),
      ],
    },
    CommandSchema::{
      name: "environment",
      topic: "light",
      summary: "replaces the whole environment",
      rule: "replaces the whole set: keys you leave out return to their defaults; colourSpace says how the bytes of a colour map and every hex colour are read: gamma22 (the default, a pure gamma of 2.2, as the engine always read them) or srgb (the standard's piecewise curve, with the mips of a colour map averaged in linear light); it joins the state, install and plan hashes only as srgb, and uploadProceduralTexture encodes the wood it makes by the colour space at the time of the call; brdfModel energy shades with Smith's height-correlated visibility, gives a rough surface its multiple scattering back, yields from the diffuse what the specular takes and lets a clearcoat take its share from the layer under it (it joins the state and plan hashes only as energy); ambientModel constant is one radiance from every direction",
      params: [
        range("exposure", 0.25F, 4.0F),
        count("ambientColor", 0.0F, 16_777_215.0),
        range("ambientIntensity", 0.0F, 2.0F),
        range("aoStrength", 0.0F, 1.0F),
        range("aoRadius", 0.0F, 4.0F),
        range("bloomStrength", 0.0F, 1.0F),
        range("bloomThreshold", 0.0F, 4.0F),
        range("gradeSaturation", 0.0F, 2.0F),
        range("gradeContrast", 0.0F, 2.0F),
        range("gradeVignette", 0.0F, 1.0F),
        range("gradeLift", -0.5F, 0.5F),
        range("gradeGamma", 0.25F, 4.0F),
        range("gradeGain", 0.0F, 2.0F),
        range("gradeTone", 0.0F, 1.0F),
        range("skyStrength", 0.0F, 1.0F),
        range("shadowSoftness", 0.0F, 1.0F),
        range("ssrStrength", 0.0F, 1.0F),
        choice("ambientModel", ["hemisphere", "sky", "constant"]),
        range("lampShadows", 0.0F, 1.0F),
        range("skyBackground", 0.0F, 1.0F),
        range("haze", 0.0F, 1.0F),
        range("hazeDistance", 0.25F, 64.0F),
        range("aperture", 0.0F, 1.0F),
        range("focus", 0.25F, 200.0F),
        range("autoExposure", 0.0F, 1.0F),
        range("starField", 0.0F, 1.0F),
        choice("colourSpace", ["gamma22", "srgb"]),
        choice("brdfModel", ["legacy", "energy"]),
      ],
    },
    CommandSchema::{
      name: "clearScatter",
      topic: "volume",
      summary: "removes the scatter field of an entity: target",
      rule: "",
      params: [whole_free("target")],
    },
    CommandSchema::{
      name: "collider",
      topic: "scene",
      summary: "declares an entity as a physics body for checkPhysics",
      rule: "the target has to stand within 16 units of the anchor, everywhere its position tracks can take it (engine.anchor moves the anchor); deleting the entity needs a none collider first",
      params: [
        whole_free("target"),
        choice("kind", ["box", "sphere", "none"]),
        free("isStatic"),
      ],
    },
    CommandSchema::{
      name: "camera",
      topic: "camera",
      summary: "sets the camera: position, target",
      rule: "both positions are world positions, every component " +
      "within -1073741824..1073741824 (2^30 units); the position differs from the target",
      params: [],
    },
    CommandSchema::{
      name: "cameraFocal",
      topic: "camera",
      summary: "sets the camera and its focal length: position, target, focal",
      rule: "both positions are world positions, every component " +
      "within -1073741824..1073741824 (2^30 units); focal within 0.25..12",
      params: [],
    },
    CommandSchema::{
      name: "anchor",
      topic: "scene",
      summary: "sets the anchor: the origin of the frame that particles, colliders and scatter fields are written in",
      rule: "positional arguments; a world position within -1073741824..1073741824 (2^30 units) whose box of 16 units covers everything that emits, collides or carries a field of particles, everywhere their tracks can take them (set the anchor before those, or keep them near the world origin); reset brings it home; it is an evaluation parameter: not hashed, and the sequence does not move",
      params: [],
    },
    CommandSchema::{
      name: "light",
      topic: "light",
      summary: "sets the key light: position, color",
      rule: "the position is a world position, every component " +
      "within -1073741824..1073741824 (2^30 units); the key light is the only shadow caster",
      params: [],
    },
    CommandSchema::{
      name: "label",
      topic: "scene",
      summary: "attaches a display label to an entity: id, text",
      rule: "text up to 64 characters (empty clears); carried by observations, manifests and plans without affecting state hashes or instancing",
      params: [],
    },
    CommandSchema::{
      name: "buildMesh",
      topic: "mesh",
      summary: "builds a procedural mesh inside the engine and returns { code, id, hashHex, topology, vertexCount, indexCount, triangles, bounds, diagnostics }",
      rule: mesh_build_rule(),
      params: build_shared_params(),
    },
    CommandSchema::{
      name: "subdivide",
      topic: "mesh",
      summary: "subdivides a mesh with Catmull-Clark: every triangle or quad face becomes quads, one level smoothed per step; returns a new mesh { code, id, hashHex, vertexCount, indexCount, triangles, bounds }",
      rule: "meshId is a built or uploaded triangle mesh; levels is 1..3 (default 1); vertices that share a position are one vertex of the surface, to a hundred-thousandth of the mesh's largest extent, so a builder's uv seam, pole or hard edge neither splits nor creases the result, while each copy keeps its own texture coordinates, so the seam stays in uv; normals come out smooth and outward; the output is triangulated for the renderer but its face count is kept as quads for meshTopology; the subdiv mesh is a normal store mesh, so it can be spawned, baked, painted, skinned or unwrapped; the budget still caps the output vertices and indices",
      params: [needed(whole_free("meshId")), count("levels", 1.0F, 3.0F)],
    },
    CommandSchema::{
      name: "meshTopology",
      topic: "mesh",
      summary: "reports a mesh's surface: vertices, triangles, quads, edges, boundary and non-manifold edges, valence, watertight and manifold, the quad ratio, winding conflicts, non-manifold vertices, degenerate and sliver triangles with the worst quality, components, closed components, genus, the signed volume and the welding tolerance",
      rule: "id is a built, uploaded or subdivided mesh; vertices counts distinct places: two within the tolerance (tolerance, a hundred-thousandth of the mesh's largest extent at least) are one place by connected groups, not by the order the vertices come in, so the report is the same in any order; a uv seam or a duplicated hard-edge vertex is neither a boundary nor a non-manifold edge; a triangle mesh reports quads 0, a Catmull-Clark result reports its face count; watertight means no boundary edge and no non-manifold edge, so a built box, sphere, cylinder, capsule or torus is watertight and a plane or sheet is not, and manifold adds no place with two fans of faces (a bow tie); windingConflicts counts the edges two faces run the same way, the mark of a face wound inside out; degenerateTriangles have two corners at one place and are left out of the edges; sliverTriangles have a quality 4 sqrt(3) A / (a^2 + b^2 + c^2) under 0.1 and worstQuality is the lowest of the mesh; components is what the edges connect and closedComponents those of them without a boundary edge; genus is the sum over the closed components of what Euler's characteristic leaves, (2 - places + edges - faces) / 2, when every component is closed and orientable, and -1 otherwise (a sphere 0, a torus 1); signedVolume is positive where the faces are wound outward; the report is read once for a geometry and kept until the mesh changes",
      params: [whole_free("id")],
    },
    CommandSchema::{
      name: "unwrap",
      topic: "mesh",
      summary: "unwraps a mesh into charts and packs them into the unit uv square: with no stretch budget the charts take least-squares conformal maps; with one each chart is solved outright, polished towards as rigid a map as it can take, and seams are placed by distortion until every chart is within the budget; with angle, symmetry or regions it first splits the mesh along seams; either way it returns the new mesh and its chart table; returns { code, meshId, sourceMeshId?, hashHex, charts, roughCharts, faces, vertices, conformalEnergy, maxStretch, areaStretch, cuts, utilization, margin, iterations, chartTable? }",
      rule: "meshId is a built or uploaded mesh; charts are vertex-connected triangle components, so an existing seam vertex starts a new chart; angle 0..180 (default 0, disabled) adds a seam where the dihedral angle between adjacent triangles exceeds it, symmetry none|x|y|z (default none) adds a seam where an edge crosses that plane or lies on it, and regions is a list of [firstFace, faceCount] spans whose boundaries are seams (faces in no region border only each other); with a seam the mesh is split into a new mesh with one private vertex set per chart, so meshId is the new id and sourceMeshId the input; without one the uv values are written back through updateMesh and meshId is unchanged; with no stretch budget a disk chart is solved with LSCM for iterations steps and pinned at two far boundary vertices, a closed or non-disk chart falls back to a planar projection and is counted in roughCharts; areaStretch is the worst relative area stretch of the layout, a face's uv area over its 3d area against its chart's mean, read the same way whether the face is stretched or compressed (1 is the mean), where maxStretch is the worst ratio of edge lengths within one face; stretchBudget 0..1000 (default 0) changes how the charts are solved and places seams by distortion: each chart starts from its least-squares conformal map solved outright (from a map with its boundary held on a circle when that turns a face the other way, or when the chart is too wide to solve) and is polished towards as rigid a map as it can take, never turning a face the other way; a chart which is not a disk has no map, is read by how far it is from one and is opened first, a closed chart by a share of it taken off as a disk and a chart with two boundaries by a band from one boundary to the other; then, while a chart's area stretch is past the budget, the faces around its worst face are cut off as a chart of their own by one of four regions tried in turn (the faces stretching past the square root of the budget, the half of the chart nearest the worst face, the faces stretching past the budget, the quarter nearest the worst face): a cut which brings the worst stretch down by a hundredth is kept, one which does not is taken back and the next region is tried, a chart's last region is kept while cuts are left, and the layout with the least stretch the rounds saw is the one returned, until every chart is within the budget, maxCuts 0..32 (default 12) seams are placed or no chart past it has a region left to try; charts too small to be charts go back into a neighbour when that costs no stretch; with maxCuts 0 the charts are only polished, and a budget past what the cuts allowed gets is reported honestly by areaStretch over it; cuts is how many seams were kept; margin is 0..0.25 (default 0.01) and iterations 8..1024 (default 128, the steps of the conformal solver, which a budget does not use); the operation is not a scene-batch command",
      params: [
        needed(whole_free("meshId")),
        range("margin", 0.0F, 0.25F),
        count("iterations", 8.0F, 1024.0F),
        range("angle", 0.0F, 180.0F),
        choice("symmetry", ["none", "x", "y", "z"]),
        free("regions"),
        range("stretchBudget", 0.0F, 1000.0F),
        count("maxCuts", 0.0F, 32.0F),
      ],
    },
    CommandSchema::{
      name: "uvCharts",
      topic: "mesh",
      summary: "reports the uv charts of a mesh: one entry per vertex-connected component with its vertex and face counts, its uv rectangle and its worst relative area stretch (stretch; 0 when the uv square gives the chart no area)",
      rule: "meshId is a built, uploaded or unwrapped mesh; each chart is a vertex-connected component, so an unwrap that split seams reports its charts one by one; the report is read-only",
      params: [needed(whole_free("meshId"))],
    },
    CommandSchema::{
      name: "sculpt",
      topic: "mesh",
      summary: "displaces the vertices of an existing mesh inside a brush: raise, flatten, gather, smooth, crease or clamp, with a smooth falloff and an optional per-vertex mask; returns { code, meshId, hashHex, vertices, moved }",
      rule: "meshId is a built or uploaded mesh; centre and radius bound the brush in the mesh's space; strength may be negative; falloff is 0.25..8; direction defaults to each vertex's normal; mask, when given, is one 0..1 weight per vertex; the normals are recomputed and the mesh is replaced through updateMesh, so the mesh and install hash change; the operation is not a scene-batch command",
      params: [
        needed(whole_free("meshId")),
        choice("brush", [
          "raise", "flatten", "gather", "smooth", "crease", "clamp",
        ]),
        free("centre"),
        range("radius", 0.001F, 16.0F),
        range("strength", -16.0F, 16.0F),
        range("falloff", 0.25F, 8.0F),
        free("direction"),
        free("mask"),
      ],
    },
    CommandSchema::{
      name: "strand",
      topic: "mesh",
      summary: "builds a tapered tube swept along a spine: the generic hair, wire or tendril builder; returns a normal mesh result",
      rule: "spine is 2..64 points [x, y, z]; radius is 0.001..4; taper 0..1 scales the tip radius; sides is 3..16; twist is the total rotation along the spine in radians (-16..16); the mesh is open at both ends",
      params: [
        needed(free("spine")),
        range("radius", 0.001F, 4.0F),
        range("taper", 0.0F, 1.0F),
        count("sides", 3.0F, 16.0F),
        range("twist", -16.0F, 16.0F),
      ],
    },
    CommandSchema::{
      name: "drape",
      topic: "mesh",
      summary: "builds a cloth sheet that sags and folds towards its free edge: the generic cloth builder; returns a normal mesh result",
      rule: "width and depth are 0..16; segmentsX and segmentsZ are 2..64; folds is 0..16 sinusoidal folds across the width, growing towards the free edge; amplitude 0..2 is the fold depth; sag 0..4 is the drop of the free edge",
      params: [
        range("width", 0.001F, 16.0F),
        range("depth", 0.001F, 16.0F),
        count("segmentsX", 2.0F, 64.0F),
        count("segmentsZ", 2.0F, 64.0F),
        count("folds", 0.0F, 16.0F),
        range("amplitude", 0.0F, 2.0F),
        range("sag", 0.0F, 4.0F),
      ],
    },
    CommandSchema::{
      name: "uploadMesh",
      topic: "mesh",
      summary: "uploads a mesh from arrays: vertices, then indices, then an optional { strict }; a vertex is eight floats (x, y, z, nx, ny, nz, u, v) and the indices are a triangle list; returns { code, id, hashHex, diagnostics }",
      rule: "3 to 8192 vertices and 3 to 49152 indices (60000 and 360000 under the hero budget of assetBudget) in multiples of three; every call makes a new mesh in the lowest free id, unlike buildMesh, which answers a repeated spec with the mesh that exists; the surface is read as the mesh arrives, the way meshTopology reads it: a triangle with two corners at one place, a non-manifold edge or vertex and a face wound against its neighbours are warnings in diagnostics (AF207, AF208, AF209), and with strict true (1) any of the three refuses the upload with code -5 and leaves no mesh behind; open meshes (boundary edges) and slivers upload without a word",
      params: [free("vertices"), free("indices"), count("strict", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "uploadTexture",
      topic: "mesh",
      summary: "uploads an RGBA texture: { width, height, pixels, wrap, filter }, pixels being width * height * 4 bytes; returns { code, id, hashHex, width, height }",
      rule: "at most 1024 on a side and 2 MiB (4096 and 64 MiB under the hero budget of assetBudget); wrap is 0 repeat or 1 clamp and filter 0 nearest or 1 linear; every call makes a new texture in the lowest free id, so budget the 64 textures and 8 MiB of a scene (96 MiB under the hero budget)",
      params: [
        count("width", 1.0F, 1024.0F),
        count("height", 1.0F, 1024.0F),
        free("pixels"),
        count("wrap", 0.0F, 1.0),
        count("filter", 0.0F, 1.0),
      ],
    },
    CommandSchema::{
      name: "releaseMesh",
      topic: "mesh",
      summary: "releases a mesh no entity draws: mesh id; returns { code, diagnostics }; the next upload or build takes the lowest free id",
      rule: "a mesh an entity still draws is -7 and the finding names that entity; an unknown id is -4; inside a revision a rollback brings the mesh back",
      params: [count("id", 1.0F, 128.0F)],
    },
    CommandSchema::{
      name: "releaseTexture",
      topic: "mesh",
      summary: "releases a texture no entity uses and hands its bytes back to the budget: texture id; returns { code, diagnostics }; the next upload takes the lowest free id",
      rule: "a texture an entity still uses in any slot is -7 and the finding names that entity; an unknown id is -4; inside a revision a rollback brings the texture back",
      params: [count("id", 1.0F, 64.0F)],
    },
    CommandSchema::{
      name: "uploadProceduralTexture",
      topic: "mesh",
      summary: "generates a tiling texture inside the engine and uploads it: { kind, width, height, seed }; kinds: wood, woodNormal, waterNormal (tileUnits, strength), caustics (the ripple field, radius, depth, gain and light of the water it refracts); returns { code, id, hashHex, width, height }",
      rule: "clamp: true for edge clamping (repeat by default), linear filtering and a mip chain built in the engine; the same spec answers the texture that already exists",
      params: [
        choice("kind", ["wood", "woodNormal", "waterNormal", "caustics"]),
        count("width", 1.0F, 1024.0F),
        count("height", 1.0F, 1024.0F),
        whole_free("seed"),
        free("tileUnits"),
        free("strength"),
        free("field"),
        free("radius"),
        free("depth"),
        free("gain"),
        free("light"),
        free("clamp"),
      ],
    },
    CommandSchema::{
      name: "diffusionReset",
      topic: "diffusion",
      summary: "resets the ML diffusion network: seed",
      rule: "positional arguments (seed); any integer seed, deterministic weight initialisation; the learning rate is fixed inside the network",
      params: [whole_free("seed")],
    },
    CommandSchema::{
      name: "diffusionLearn",
      topic: "diffusion",
      summary: "trains the ML diffusion network on a field: values, width, height, epochs, seed",
      rule: "positional arguments; values.length == width * height, from 1 to 4096 (64x64 at most), width and height above 0; returns loss metrics",
      params: [
        free("values"),
        whole_free("width"),
        whole_free("height"),
        count("epochs", 1.0F, 4096.0F),
        whole_free("seed"),
      ],
    },
    CommandSchema::{
      name: "diffusionLearnTexture",
      topic: "diffusion",
      summary: "trains the ML diffusion network on an uploaded texture channel: textureId, epochs, seed, channel",
      rule: "positional arguments; textureId must exist in the texture store and hold at most 4096 texels; channel 0 is luminance, 1..4 are R, G, B, A",
      params: [
        whole_free("textureId"),
        count("epochs", 1.0F, 4096.0F),
        whole_free("seed"),
        count("channel", 0.0F, 4.0F),
      ],
    },
    CommandSchema::{
      name: "diffusionLearnTextures",
      topic: "diffusion",
      summary: "trains the ML diffusion network across a deterministic multi-texture curriculum: textureIds, epochs, seed",
      rule: "positional arguments; 1..8 textureIds, each present in the texture store and at most 4096 texels; one step per texture per epoch",
      params: [
        whole_free("textureIds"),
        count("epochs", 1.0F, 4096.0F),
        whole_free("seed"),
      ],
    },
    CommandSchema::{
      name: "diffusionDenoise",
      topic: "diffusion",
      summary: "applies the trained ML diffusion network to a noisy field: values, width, height, passes, strength",
      rule: "positional arguments; values.length == width * height, from 1 to 4096; returns { code, values }",
      params: [
        free("values"),
        whole_free("width"),
        whole_free("height"),
        count("passes", 1.0F, 32.0F),
        range("strength", 0.0F, 1.0F),
      ],
    },
    CommandSchema::{
      name: "diffusionEvaluate",
      topic: "diffusion",
      summary: "measures the ML diffusion network against a reference field: values, reference",
      rule: "positional arguments; values.length == reference.length, from 1 to 4096; returns { code, mse }",
      params: [free("values"), free("reference")],
    },
    CommandSchema::{
      name: "diffusionTextureField",
      topic: "diffusion",
      summary: "reads an uploaded texture as a field: textureId, channel",
      rule: "positional arguments; textureId must exist in the texture store and hold at most 4096 texels; channel 0 is luminance, 1..4 are R, G, B, A",
      params: [whole_free("textureId"), count("channel", 0.0F, 4.0F)],
    },
  ]
}

///|
fn command_schema(name : String) -> CommandSchema? {
  for entry in api_schema() {
    if entry.name == name {
      return Some(entry)
    }
  }
  None
}

///|
fn param_object(param : Param) -> JsObject {
  let item = js_object_new()
  js_set(item, "name", to_js(param.name))
  if param.choices.length() > 0 {
    js_set(item, "choices", to_js(js_array_from(param.choices)))
  } else if bounded(param) {
    js_set(item, "low", to_js(param.low))
    js_set(item, "high", to_js(param.high))
    js_set(item, "openLow", to_js(param.open_low))
    js_set(item, "openHigh", to_js(param.open_high))
    js_set(item, "whole", to_js(param.whole))
    js_set(item, "vector", to_js(param.vector))
    if param.shape != "" {
      js_set(item, "items", to_js(param.items))
      js_set(item, "list", to_js(param.shape))
    }
  } else if param.whole {
    js_set(item, "whole", to_js(true))
  }
  item
}

///|
fn schema_object(entry : CommandSchema) -> JsObject {
  let object = js_object_new()
  js_set(object, "name", to_js(entry.name))
  js_set(object, "topic", to_js(entry.topic))
  js_set(object, "summary", to_js(entry.summary))
  js_set(object, "rule", to_js(entry.rule))
  let params : Array[JsObject] = []
  for param in entry.params {
    params.push(param_object(param))
  }
  js_set(object, "params", to_js(js_array_from(params)))
  if entry.name == "buildMesh" {
    // the keys that depend on the kind, one list per kind
    let kinds : Array[JsObject] = []
    for keys in mesh_build_kinds() {
      let kind = js_object_new()
      js_set(kind, "name", to_js(keys.kind))
      let own : Array[JsObject] = []
      for param in keys.params {
        own.push(param_object(param))
      }
      js_set(kind, "params", to_js(js_array_from(own)))
      kinds.push(kind)
    }
    js_set(object, "kinds", to_js(js_array_from(kinds)))
  }
  object
}

///|
// A Float is single precision, and as a double 0.001 reads 0.0010000000474974513:
// a message shows the shortest decimal that is still that Float.
fn show_number(value : Float) -> String {
  let whole = value.to_int()
  if Float::from_int(whole) == value {
    return "\{whole}"
  }
  let exact = value.to_double()
  let mut factor = 10.0
  let mut shown = exact
  for _ in 0..<8 {
    let rounded = (exact * factor).round() / factor
    if Float::from_double(rounded) == value {
      shown = rounded
      break
    }
    factor = factor * 10.0
  }
  "\{shown}"
}

///|
fn param_rule(param : Param) -> String {
  if !bounded(param) {
    if param.whole {
      "an integer"
    } else {
      "a number"
    }
  } else if param.choices.length() > 0 {
    "one of " + param.choices.join(", ")
  } else if param.shape != "" {
    let count = if param.low == param.high {
      "exactly \{show_number(param.low)}"
    } else {
      "\{show_number(param.low)} to \{show_number(param.high)}"
    }
    "a list of \{count} \{param.shape}"
  } else if param.whole {
    let low = show_number(param.low)
    let high = show_number(param.high)
    if param.open_low {
      "an integer above \{low} and at most \{high}"
    } else {
      "an integer from \{low} to \{high}"
    }
  } else {
    let low = show_number(param.low)
    let high = show_number(param.high)
    if param.open_low && param.open_high {
      "above \{low} and below \{high}"
    } else if param.open_low {
      "above \{low} and at most \{high}"
    } else if param.open_high {
      "from \{low} and below \{high}"
    } else {
      "from \{low} to \{high}"
    }
  }
}
