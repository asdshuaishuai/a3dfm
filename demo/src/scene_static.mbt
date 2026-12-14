///|
// The decoration of a chapter that never moves, gathered while it is placed and built as
// one merged mesh per material (`s_static`, then `s_static_flush`, which leaves the
// entities behind by label and colour for the tracks that drive some of them), with
// the parts a merge was made from released once the merge exists. The harbour's
// town and the world tree's roots are built this way: five hundred entities were
// five hundred records in every frame's plan and six times that many draws in the
// scene probe. A merge holds 256 parts, so a piece that is itself many parts — a
// lantern's cage — is merged once and placed as one.

///|
priv struct StaticBatch {
  key : String
  label : String
  colour : Int32
  roughness : Float
  emissive : Float
  clearcoat : Float
  texture : Int32
  glow : Int32
  uv_x : Float
  uv_y : Float
  parts : Array[JsObject]
}

///|
// the chapter's static decoration, gathered while the chapter is placed
let s_static_batches : Array[StaticBatch] = []

///|
// what the gathered decoration became, by label and colour: the tracks that
// drive some of it need the entity
let s_static_entities : Array[(String, Int32, Int32)] = []

///|
// the meshes the gathered decoration is merged from
let s_static_parts : Array[Int32] = []

///|
// the tops of the first chimneys the town places, for their smoke
let city_chimneys : Array[Vec3F] = []

///|
// the entity one label and colour of the gathered decoration became, 0 if none
fn s_static_id(label : String, colour : Int32) -> Int32 {
  let mut found = 0
  for (name, tint, entity) in s_static_entities {
    if name == label && tint == colour {
      found = entity
    }
  }
  found
}

///|
// One piece of decoration that never moves on its own — a house, a lantern, a
// tree — gathered with everything that shares its material, to be drawn as one
// mesh at the end: five hundred entities are five hundred records in every
// frame's plan, and six times that in the scene probe.
fn s_static(
  mesh : Int32,
  at : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  colour : Int32,
  roughness : Float,
  emissive~ : Float = 0.0F,
  clearcoat~ : Float = 0.0F,
  texture~ : Int32 = 0,
  glow~ : Int32 = 0,
  uv~ : (Float, Float) = (1.0F, 1.0F),
  label~ : String,
) -> Unit {
  let (uv_x, uv_y) = uv
  let key = "\{colour}|\{roughness}|\{emissive}|\{clearcoat}|\{texture}|\{glow}|\{uv_x}|\{uv_y}"
  let mut found = None
  for batch in s_static_batches {
    if batch.key == key {
      found = Some(batch.parts)
    }
  }
  let parts = match found {
    Some(list) => list
    None => {
      let made : Array[JsObject] = []
      s_static_batches.push(StaticBatch::{
        key,
        label,
        colour,
        roughness,
        emissive,
        clearcoat,
        texture,
        glow,
        uv_x,
        uv_y,
        parts: made,
      })
      made
    }
  }
  parts.push(s_merge_part(mesh, at, scale, rot~))
  s_static_parts.push(mesh)
}

///|
// the gathered decoration: one entity per material, over a mesh the engine merges
fn s_static_flush(state : AppState) -> Unit {
  s_static_entities.clear()
  for batch in s_static_batches {
    let id = s_mesh(
      state,
      "city-static-\{batch.key}",
      s_merge_spec(batch.parts),
    )
    let entity = s_spawn_mesh(
      state,
      id,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      batch.colour,
      label=batch.label,
    )
    s_mat(
      state,
      entity,
      0.0F,
      batch.roughness,
      emissive=batch.emissive,
      clearcoat=batch.clearcoat,
    )
    if batch.texture > 0 {
      engine_do(state, "texture", [to_js(entity), to_js(batch.texture)])
    }
    if batch.glow > 0 {
      engine_do(state, "emissiveTexture", [to_js(entity), to_js(batch.glow)])
    }
    if batch.uv_x != 1.0F || batch.uv_y != 1.0F {
      s_uv(state, entity, batch.uv_x, batch.uv_y, 0.0F, 0.0F)
    }
    s_static_entities.push((batch.label, batch.colour, entity))
  }
  s_static_batches.clear()
}

///|
// the gathered decoration is inside its batches now: a part no entity draws any more is let
// go, and the page's cache forgets it, so a later visit builds it again. The store then holds
// what the chapter shows: before this the harbour kept sixty-two meshes to draw forty-nine,
// and thirteen chapters in one engine came to the last mesh of the store
fn s_release_parts(state : AppState) -> Unit {
  let manifest = call_engine(state, "installManifest", [])
  let meshes = js_get(manifest, "meshes")
  let drawn : Array[Int32] = []
  for index in 0..<js_array_length(meshes) {
    drawn.push(js_int(js_array_get(meshes, index), "id"))
  }
  let released : Array[Int32] = []
  for id in s_static_parts {
    let mut kept = false
    for other in drawn {
      if other == id {
        kept = true
      }
    }
    let mut done = false
    for other in released {
      if other == id {
        done = true
      }
    }
    if kept || done {
      continue
    }
    ignore(call_engine(state, "releaseMesh", [to_js(id)]))
    released.push(id)
  }
  drop_cached_ids(state.mesh_cache, released)
  s_static_parts.clear()
}

///|
// a box of the unit mesh with its centre at `at`
fn s_box(
  state : AppState,
  at : Vec3F,
  size : Vec3F,
  yaw : Float,
  colour : Int32,
  label : String,
  rough~ : Float = 0.85F,
) -> Int32 {
  let id = s_spawn_mesh(
    state,
    s_unit_box(state),
    at,
    size,
    s_v(0.0F, yaw, 0.0F),
    colour,
    label~,
  )
  s_mat(state, id, 0.0F, rough)
  id
}
