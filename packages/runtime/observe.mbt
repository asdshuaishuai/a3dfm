///|
const OBS_NUMBER : Int32 = 0

///|
const OBS_INTEGER : Int32 = 1

///|
const OBS_COLOUR : Int32 = 2

///|
const OBS_SHAPE : Int32 = 3

///|
const OBS_MODE : Int32 = 4

///|
const OBS_SKY : Int32 = 5

///|
// a world position: a low and a high word per axis
const OBS_PLACE : Int32 = 6

///|
const OBS_COLOUR_SPACE : Int32 = 7

///|
const OBS_BRDF_MODEL : Int32 = 8

///|
const OBS_CAMERA : Int32 = 0

///|
const OBS_LIGHT : Int32 = 1

///|
const OBS_ENVIRONMENT : Int32 = 2

///|
const OBS_COUNTS : Int32 = 3

///|
const OBS_ONE : Int32 = 65_536

///|
const OBSERVED_WORDS : Int32 = @core.ENTITY_WORDS - 26

///|
// a lamp in a line: id, its world position, colour, intensity
const LAMP_WORDS : Int32 = 9

///|
// the world in lines: the camera position and target (six words each), the
// focal length, the light position (six words) and colour, the environment, three counts
const WORLD_HEAD_WORDS : Int32 = 51

///|
const WORLD_WORDS : Int32 = WORLD_HEAD_WORDS + @core.MAX_LAMPS * LAMP_WORDS

///|
priv struct ObservedField {
  name : String
  offset : Int32
  count : Int32
  kind : Int32
  identity : Bool
}

///|
let observed_fields : Array[ObservedField] = [
  ObservedField::{
    name: "shape",
    offset: @core.ENT_SHAPE,
    count: 1,
    kind: OBS_SHAPE,
    identity: true,
  },
  ObservedField::{
    name: "position",
    offset: @core.ENT_POS_X,
    count: 6,
    kind: OBS_PLACE,
    identity: true,
  },
  ObservedField::{
    name: "scale",
    offset: @core.ENT_SCALE_X,
    count: 3,
    kind: OBS_NUMBER,
    identity: true,
  },
  ObservedField::{
    name: "rotation",
    offset: @core.ENT_ROT_X,
    count: 3,
    kind: OBS_NUMBER,
    identity: true,
  },
  ObservedField::{
    name: "color",
    offset: @core.ENT_COLOR,
    count: 1,
    kind: OBS_COLOUR,
    identity: true,
  },
  ObservedField::{
    name: "metallic",
    offset: @core.ENT_METALLIC,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "roughness",
    offset: @core.ENT_ROUGHNESS,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "emissive",
    offset: @core.ENT_EMISSIVE,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "pattern",
    offset: @core.ENT_PATTERN,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "patternScale",
    offset: @core.ENT_PATTERN_SCALE,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "clearcoat",
    offset: @core.ENT_CLEARCOAT,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "meshId",
    offset: @core.ENT_MESH_ID,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "textureId",
    offset: @core.ENT_TEX_COLOR,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "normalTextureId",
    offset: @core.ENT_TEX_NORMAL,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "roughnessTextureId",
    offset: @core.ENT_TEX_ROUGHNESS,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "emissiveTextureId",
    offset: @core.ENT_TEX_EMISSIVE,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "parentId",
    offset: @core.ENT_PARENT_ID,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "uvScale",
    offset: @core.ENT_UV_SCALE_X,
    count: 2,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "uvOffset",
    offset: @core.ENT_UV_OFFSET_X,
    count: 2,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "metallicTextureId",
    offset: @core.ENT_TEX_METALLIC,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "opacity",
    offset: @core.ENT_OPACITY,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "transmission",
    offset: @core.ENT_TRANSMISSION,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "ior",
    offset: @core.ENT_IOR,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "absorption",
    offset: @core.ENT_ABSORPTION,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "specular",
    offset: @core.ENT_SPECULAR,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "opacityMode",
    offset: @core.ENT_OPACITY_MODE,
    count: 1,
    kind: OBS_MODE,
    identity: false,
  },
  ObservedField::{
    name: "aoTextureId",
    offset: @core.ENT_TEX_AO,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "heightTextureId",
    offset: @core.ENT_TEX_HEIGHT,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "heightScale",
    offset: @core.ENT_HEIGHT_SCALE,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "scatter",
    offset: @core.ENT_SCATTER,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "shellEdge",
    offset: @core.ENT_SHELL_EDGE,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "shellRim",
    offset: @core.ENT_SHELL_RIM,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "lineWidth",
    offset: @core.ENT_LINE_WIDTH,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "shading",
    offset: @core.ENT_SHADING,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
  ObservedField::{
    name: "toonSoftness",
    offset: @core.ENT_TOON_SOFTNESS,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "outlineWidth",
    offset: @core.ENT_OUTLINE_WIDTH,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "outlineColor",
    offset: @core.ENT_OUTLINE_COLOR,
    count: 1,
    kind: OBS_COLOUR,
    identity: false,
  },
  ObservedField::{
    name: "anisotropy",
    offset: @core.ENT_ANISOTROPY,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "anisotropyRotation",
    offset: @core.ENT_ANISOTROPY_ROTATION,
    count: 1,
    kind: OBS_NUMBER,
    identity: false,
  },
  ObservedField::{
    name: "lightRampTextureId",
    offset: @core.ENT_TEX_LIGHT_RAMP,
    count: 1,
    kind: OBS_INTEGER,
    identity: false,
  },
]

///|
priv struct WorldField {
  group : Int32
  name : String
  index : Int32
  count : Int32
  kind : Int32
  default : Int32
  always : Bool
}

///|
// where a world line reads its environment: plain words of the plan header.
// The camera, the light and the counts are read in observed_capture
let world_plan_slots : Array[Int32] = [
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
  32,
  33,
  34,
  35,
  36,
  37,
  42,
  43,
  63,
  64,
  65,
  66,
  67,
  68,
  69,
  70,
  71,
  @core.REQUEST_AUTO_EXPOSURE,
  @core.REQUEST_COLOUR_SPACE,
  @core.REQUEST_BRDF_MODEL,
]

///|
let world_titles : Array[String] = ["camera", "light", "environment", ""]

///|
let world_fields : Array[WorldField] = [
  WorldField::{
    group: OBS_CAMERA,
    name: "position",
    index: 0,
    count: 6,
    kind: OBS_PLACE,
    default: 0,
    always: true,
  },
  WorldField::{
    group: OBS_CAMERA,
    name: "target",
    index: 6,
    count: 6,
    kind: OBS_PLACE,
    default: 0,
    always: true,
  },
  WorldField::{
    group: OBS_CAMERA,
    name: "focal",
    index: 12,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: true,
  },
  WorldField::{
    group: OBS_LIGHT,
    name: "position",
    index: 13,
    count: 6,
    kind: OBS_PLACE,
    default: 0,
    always: true,
  },
  WorldField::{
    group: OBS_LIGHT,
    name: "color",
    index: 19,
    count: 1,
    kind: OBS_COLOUR,
    default: 0,
    always: true,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "exposure",
    index: 20,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "ambientColor",
    index: 21,
    count: 1,
    kind: OBS_COLOUR,
    default: 0xFFFFFF,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "ambientIntensity",
    index: 22,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "aoStrength",
    index: 23,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "aoRadius",
    index: 24,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE / 2,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "bloomStrength",
    index: 25,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "bloomThreshold",
    index: 26,
    count: 1,
    kind: OBS_NUMBER,
    default: 3 * OBS_ONE / 4,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeSaturation",
    index: 27,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeContrast",
    index: 28,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeVignette",
    index: 29,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeLift",
    index: 30,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeGamma",
    index: 31,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeGain",
    index: 32,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "gradeTone",
    index: 33,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "skyStrength",
    index: 34,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "shadowSoftness",
    index: 35,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "ssrStrength",
    index: 36,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "ambientModel",
    index: 37,
    count: 1,
    kind: OBS_SKY,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "lampShadows",
    index: 38,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "skyBackground",
    index: 39,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "haze",
    index: 40,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "hazeDistance",
    index: 41,
    count: 1,
    kind: OBS_NUMBER,
    default: 10 * OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "starField",
    index: 42,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "aperture",
    index: 43,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "focus",
    index: 44,
    count: 1,
    kind: OBS_NUMBER,
    default: OBS_ONE,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "autoExposure",
    index: 45,
    count: 1,
    kind: OBS_NUMBER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "colourSpace",
    index: 46,
    count: 1,
    kind: OBS_COLOUR_SPACE,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_ENVIRONMENT,
    name: "brdfModel",
    index: 47,
    count: 1,
    kind: OBS_BRDF_MODEL,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_COUNTS,
    name: "tracks",
    index: 48,
    count: 1,
    kind: OBS_INTEGER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_COUNTS,
    name: "lamps",
    index: 49,
    count: 1,
    kind: OBS_INTEGER,
    default: 0,
    always: false,
  },
  WorldField::{
    group: OBS_COUNTS,
    name: "scatters",
    index: 50,
    count: 1,
    kind: OBS_INTEGER,
    default: 0,
    always: false,
  },
]

///|
fn observed_offset(index : Int32) -> Int32 {
  if index < @core.ENT_MODEL {
    index
  } else {
    index + 25
  }
}

///|
fn observed_index(offset : Int32) -> Int32 {
  if offset < @core.ENT_MODEL {
    offset
  } else {
    offset - 25
  }
}

///|
fn observed_is_float(offset : Int32) -> Bool {
  (offset >= @core.ENT_SCALE_X && offset <= @core.ENT_ROT_Z) ||
  offset == @core.ENT_METALLIC ||
  offset == @core.ENT_ROUGHNESS ||
  offset == @core.ENT_EMISSIVE ||
  offset == @core.ENT_PATTERN_SCALE ||
  offset == @core.ENT_CLEARCOAT ||
  (offset >= @core.ENT_OPACITY && offset <= @core.ENT_SPECULAR) ||
  offset == @core.ENT_IOR ||
  offset == @core.ENT_HEIGHT_SCALE ||
  offset == @core.ENT_SCATTER ||
  offset == @core.ENT_SHELL_EDGE ||
  offset == @core.ENT_SHELL_RIM ||
  offset == @core.ENT_LINE_WIDTH ||
  offset == @core.ENT_TOON_SOFTNESS ||
  offset == @core.ENT_OUTLINE_WIDTH ||
  offset == @core.ENT_ANISOTROPY ||
  offset == @core.ENT_ANISOTROPY_ROTATION
}

///|
// a snapshot holds the world's own words first, then a record for every
// entity its ids name: one per entity at most, so it is sized by the world's
// budget and not by the most any world holds. The world's words come first,
// at the same place in every snapshot, so one taken at another budget is
// compared the same way; the first record's room after them is left empty, so
// that no record starts at the word a fresh snapshot has as zero
fn observe_snapshot_words(capacity : Int32) -> Int32 {
  WORLD_WORDS + (capacity + 2) * OBSERVED_WORDS
}

///|
fn observed_world_base() -> Int32 {
  0
}

///|
fn observed_fixed(view : JsDataView, index : Int32) -> Int32 {
  @math.round(float_word(view, index).to_double() * 65_536.0).to_int()
}

///|
// an Int64 of wasm memory: its low word, then its high word
fn observed_place(view : JsDataView, index : Int32) -> Int64 {
  place64(word(view, index), word(view, index + 1))
}

///|
fn observed_put_place(
  snapshot : FixedArray[Int32],
  index : Int32,
  value : Int64,
) -> Unit {
  snapshot[index] = (value & 0xFFFF_FFFFL).to_int()
  snapshot[index + 1] = (value >> 32).to_int()
}

///|
// where an entity the plan only names stood: the four words of one the frame
// left out, when no evaluated record of it can be had
fn observed_read_place(
  snapshot : FixedArray[Int32],
  ids : Map[Int32, Int32],
  view : JsDataView,
  cursor : Int32,
  origin~ : (Int64, Int64, Int64),
) -> Unit {
  let id = word(view, cursor)
  let record = observed_record(ids, id)
  if id >= 1 {
    let base = record + observed_index(@core.ENT_POS_X)
    for axis in 0..<3 {
      let relative = observed_fixed(view, cursor + 1 + axis).to_int64()
      let shift = match axis {
        0 => origin.0
        1 => origin.1
        _ => origin.2
      }
      observed_put_place(snapshot, base + axis * 2, shift + relative)
    }
  }
}

///|
// an entity's record is found through its id. Ids only grow: a world that has
// spawned and deleted many of them has ids far past any table that could be
// indexed by them, so each observation hands its records out in the order it
// first meets the ids
fn observed_record(ids : Map[Int32, Int32], id : Int32) -> Int32 {
  match ids.get(id) {
    Some(base) => base
    None => {
      let base = WORLD_WORDS + (ids.length() + 1) * OBSERVED_WORDS
      ids.set(id, base)
      base
    }
  }
}

///|
// one entity's words into its record. An observation carries world positions;
// a plan carries them relative to the render origin, so the origin goes back
// on before the record is written: a line always speaks of the world frame
fn observed_read(
  snapshot : FixedArray[Int32],
  ids : Map[Int32, Int32],
  view : JsDataView,
  cursor : Int32,
  world~ : Bool,
  origin~ : (Int64, Int64, Int64),
) -> Unit {
  let id = word(view, cursor)
  let record = observed_record(ids, id)
  if id >= 1 {
    for index in 0..<OBSERVED_WORDS {
      let offset = observed_offset(index)
      snapshot[record + index] = if observed_is_float(offset) {
        observed_fixed(view, cursor + offset)
      } else {
        word(view, cursor + offset)
      }
    }
    if !world {
      let base = record + observed_index(@core.ENT_POS_X)
      for axis in 0..<3 {
        let relative = observed_fixed(view, cursor + @core.ENT_POS_X + axis * 2).to_int64()
        let shift = match axis {
          0 => origin.0
          1 => origin.1
          _ => origin.2
        }
        observed_put_place(snapshot, base + axis * 2, shift + relative)
      }
    }
  }
}

///|
fn observed_capture(
  state : EngineState,
  view : JsDataView,
) -> (FixedArray[Int32], Map[Int32, Int32]) {
  let metrics = state.host.metrics
  // the budget of the world this observation reads; the most any world holds
  // when none was read yet
  let capacity = metrics[@core.METRIC_ENTITY_CAPACITY]
  let snapshot = FixedArray::make(
    observe_snapshot_words(
      if capacity > 0 {
        capacity
      } else {
        @core.MAX_ENTITIES
      },
    ),
    0,
  )
  let ids : Map[Int32, Int32] = Map([])
  let origin = (
    observed_place(view, @core.REQUEST_VIEW),
    observed_place(view, @core.REQUEST_VIEW + 2),
    observed_place(view, @core.REQUEST_VIEW + 4),
  )
  let shift = fn(axis : Int32) -> Int64 {
    match axis {
      0 => origin.0
      1 => origin.1
      _ => origin.2
    }
  }
  let authored = metrics[@core.METRIC_ENTITY_COUNT]
  if authored > 0 {
    let source = memory_data_view(
      state.memory,
      wasm_observe_address(state.exports),
      authored * ENTITY_WORDS * 4,
    )
    let mut cursor = 0
    for _ in 0..<authored {
      observed_read(snapshot, ids, source, cursor, world=true, origin~)
      cursor += ENTITY_WORDS
    }
  }
  // every entity the frame draws, from the plan's records
  let draws = word(view, 19)
  let mut cursor = REQUEST_HEADER_WORDS
  for _ in 0..<draws {
    observed_read(snapshot, ids, view, cursor, world=false, origin~)
    cursor += PLAN_RECORD_WORDS
  }
  // what the frame left out is named by four words; its evaluated record comes
  // from the readout of the plan's tick, which says the same of it the plan's
  // record used to
  let left_out = word(view, @core.REQUEST_CULLED)
  if left_out > 0 {
    let readout = evaluated_readout(
      state,
      word(view, 38),
      hash_u64(word(view, 40), word(view, 41)),
    )
    let records : Map[Int32, Int32] = Map([])
    let source = match readout {
      Some(records_view) => {
        let total = wasm_evaluated_length(state.exports) / 4 / ENTITY_WORDS
        for index in 0..<total {
          records.set(
            word(records_view, index * ENTITY_WORDS + @core.ENT_ID),
            index * ENTITY_WORDS,
          )
        }
        records_view
      }
      None => view
    }
    for _ in 0..<left_out {
      match records.get(word(view, cursor)) {
        Some(at) =>
          observed_read(snapshot, ids, source, at, world=false, origin~)
        // a plan that cannot be completed: where the entity stood is all it says
        None => observed_read_place(snapshot, ids, view, cursor, origin~)
      }
      cursor += @core.CULLED_WORDS
    }
  }
  // a hidden entity is a pose: its position and its drift stay as they were
  // last said, which is in the record its id had in the last observation
  if state.observed_valid {
    ids.each(fn(id : Int32, record : Int32) -> Unit {
      match state.observed_ids.get(id) {
        Some(before) =>
          if state.observed[before] != 0 &&
            snapshot[record + observed_index(@core.ENT_OPACITY_MODE)] ==
            @core.OPACITY_HIDDEN {
            for index in 0..<14 {
              let field = observed_index(@core.ENT_POS_X + index)
              snapshot[record + field] = state.observed[before + field]
            }
            for index in 0..<2 {
              let field = observed_index(@core.ENT_UV_OFFSET_X + index)
              snapshot[record + field] = state.observed[before + field]
            }
          }
        None => ()
      }
    })
  }
  // the camera and the lamps are evaluated, so they come off the plan: relative
  // to the render origin there, and put back into the world frame here
  let world = observed_world_base()
  for axis in 0..<3 {
    observed_put_place(
      snapshot,
      world + axis * 2,
      shift(axis) + word(view, 9 + axis).to_int64(),
    )
    observed_put_place(
      snapshot,
      world + 6 + axis * 2,
      shift(axis) + word(view, 12 + axis).to_int64(),
    )
  }
  snapshot[world + 12] = word(view, 21)
  for index in 0..<6 {
    snapshot[world + 13 + index] = word(view, @core.REQUEST_LIGHT + index)
  }
  snapshot[world + 19] = word(view, 18)
  for index in 0..<world_plan_slots.length() {
    snapshot[world + 20 + index] = word(view, world_plan_slots[index])
  }
  snapshot[world + 48] = metrics[@core.METRIC_TRACK_COUNT]
  snapshot[world + 49] = metrics[@core.METRIC_LAMP_COUNT]
  snapshot[world + 50] = metrics[@core.METRIC_SCATTER_COUNT]
  let declared = word(view, 44)
  let lamps = if declared > @core.MAX_LAMPS {
    @core.MAX_LAMPS
  } else {
    declared
  }
  for slot in 0..<lamps {
    let base = world + WORLD_HEAD_WORDS + slot * LAMP_WORDS
    snapshot[base] = word(view, 45 + slot * 6)
    for axis in 0..<3 {
      observed_put_place(
        snapshot,
        base + 1 + axis * 2,
        shift(axis) + word(view, 46 + slot * 6 + axis).to_int64(),
      )
    }
    snapshot[base + 7] = word(view, 49 + slot * 6)
    snapshot[base + 8] = word(view, 50 + slot * 6)
  }
  (snapshot, ids)
}

///|
// smallest first, for as few ids as a scene holds: the lines of an observation
// keep the order they always had
fn observed_sort(ids : Array[Int32]) -> Unit {
  for index in 1..<ids.length() {
    let value = ids[index]
    let mut cursor = index - 1
    while cursor >= 0 && ids[cursor] > value {
      ids[cursor + 1] = ids[cursor]
      cursor -= 1
    }
    ids[cursor + 1] = value
  }
}

///|
fn observed_decimal(value : Int32) -> String {
  let negative = value < 0
  let magnitude = if negative { -value } else { value }
  let mut whole = magnitude >> 16
  let mut fraction = ((magnitude & 0xFFFF) * 10_000 + 32_768) >> 16
  if fraction == 10_000 {
    whole += 1
    fraction = 0
  }
  let sign = if negative && (whole != 0 || fraction != 0) { "-" } else { "" }
  "\{sign}\{whole}.\{pad_left(fraction.to_string(), 4, "0")}"
}

///|
// a world position axis, Q16.16 in an Int64, with four decimals
fn observed_wide(value : Int64) -> String {
  let negative = value < 0L
  let magnitude = if negative { -value } else { value }
  let mut whole = magnitude >> 16
  let mut fraction = ((magnitude & 0xFFFFL) * 10_000L + 32_768L) >> 16
  if fraction == 10_000L {
    whole += 1L
    fraction = 0L
  }
  let sign = if negative && (whole != 0L || fraction != 0L) { "-" } else { "" }
  "\{sign}\{whole}.\{pad_left(fraction.to_string(), 4, "0")}"
}

///|
fn observed_shape(code : Int32) -> String {
  if code == @core.SHAPE_ORB {
    "orb"
  } else if code == @core.SHAPE_TORUS {
    "torus"
  } else if code == @core.SHAPE_CYLINDER {
    "cylinder"
  } else if code == @core.SHAPE_MESH {
    "mesh"
  } else {
    "cube"
  }
}

///|
fn observed_value(
  kind : Int32,
  count : Int32,
  words : FixedArray[Int32],
  base : Int32,
) -> String {
  if kind == OBS_COLOUR {
    color_hex(words[base])
  } else if kind == OBS_SHAPE {
    observed_shape(words[base])
  } else if kind == OBS_MODE {
    opacity_mode_name(words[base])
  } else if kind == OBS_SKY {
    ambient_model_name(words[base])
  } else if kind == OBS_COLOUR_SPACE {
    colour_space_name(words[base])
  } else if kind == OBS_BRDF_MODEL {
    brdf_model_name(words[base])
  } else if kind == OBS_INTEGER {
    words[base].to_string()
  } else if kind == OBS_PLACE {
    let parts : Array[String] = []
    for axis in 0..<(count / 2) {
      parts.push(
        observed_wide(
          place64(words[base + axis * 2], words[base + axis * 2 + 1]),
        ),
      )
    }
    "[" + parts.join(", ") + "]"
  } else if count == 1 {
    observed_decimal(words[base])
  } else {
    let parts : Array[String] = []
    for index in 0..<count {
      parts.push(observed_decimal(words[base + index]))
    }
    "[" + parts.join(", ") + "]"
  }
}

///|
fn observed_default(offset : Int32) -> Int32 {
  let unit = (offset >= @core.ENT_SCALE_X && offset <= @core.ENT_SCALE_Z) ||
    (offset >= @core.ENT_UV_SCALE_X && offset <= @core.ENT_UV_SCALE_Y) ||
    offset == @core.ENT_PATTERN_SCALE ||
    offset == @core.ENT_OPACITY ||
    offset == @core.ENT_SPECULAR ||
    offset == @core.ENT_LINE_WIDTH
  if unit {
    OBS_ONE
  } else if offset == @core.ENT_COLOR {
    0xFFFFFF
  } else if offset == @core.ENT_ROUGHNESS {
    OBS_ONE / 2
  } else if offset == @core.ENT_IOR {
    OBS_ONE + OBS_ONE / 2
  } else {
    0
  }
}

///|
fn observed_field_text(
  fields : Array[ObservedField],
  words : FixedArray[Int32],
  record : Int32,
) -> String {
  let parts : Array[String] = []
  for field in fields {
    parts.push(
      "\{field.name}=\{observed_value(field.kind, field.count, words, record + observed_index(field.offset))}",
    )
  }
  parts.join(" ")
}

///|
fn observed_summary(words : FixedArray[Int32], record : Int32) -> String {
  let fields : Array[ObservedField] = []
  for field in observed_fields {
    let base = record + observed_index(field.offset)
    let mut differs = field.identity
    for index in 0..<field.count {
      if words[base + index] != observed_default(field.offset + index) {
        differs = true
      }
    }
    let flat = field.offset == @core.ENT_ROT_X &&
      words[base] == 0 &&
      words[base + 1] == 0 &&
      words[base + 2] == 0
    if differs && !flat {
      fields.push(field)
    }
  }
  observed_field_text(fields, words, record)
}

///|
// the same entity in two observations: its record need not start at the same
// place in both, so each side has a base of its own
fn observed_changes(
  previous : FixedArray[Int32],
  before : Int32,
  current : FixedArray[Int32],
  record : Int32,
) -> Array[ObservedField] {
  let fields : Array[ObservedField] = []
  for field in observed_fields {
    let base = record + observed_index(field.offset)
    let was = before + observed_index(field.offset)
    let mut differs = false
    for index in 0..<field.count {
      if previous[was + index] != current[base + index] {
        differs = true
      }
    }
    if differs {
      fields.push(field)
    }
  }
  fields
}

///|
fn observed_finding(finding : JsValue) -> String {
  let param = js_string(finding, "param")
  let place = if param == "" {
    js_string(finding, "command")
  } else {
    "\{js_string(finding, "command")}.\{param}"
  }
  "\{js_string(finding, "code")} \{place}: \{js_string(finding, "message")}"
}

///|
fn observed_error_line(
  state : EngineState,
  code : Int32,
  explained : Bool,
) -> String {
  let recorded = state.failed_command != ""
  let command = if recorded {
    state.failed_command
  } else {
    match error_message(code) {
      Some(text) => text
      None => "error"
    }
  }
  let detail = if explained || state.failed_message == "" {
    ""
  } else {
    ": \{state.failed_message}"
  }
  "error \{command}\{detail} (code \{code})"
}

///|
fn observed_lamp_text(words : FixedArray[Int32], base : Int32) -> String {
  "lamp e\{words[base]} color=\{color_hex(words[base + 7])} intensity=\{observed_decimal(words[base + 8])} position=\{observed_value(OBS_PLACE, 6, words, base + 1)}"
}

///|
fn observed_groups(
  previous : FixedArray[Int32],
  current : FixedArray[Int32],
  baseline : Bool,
) -> Array[Array[String]] {
  let groups : Array[Array[String]] = [[], [], [], []]
  let world = observed_world_base()
  for field in world_fields {
    let mut differs = field.always && !baseline
    for index in 0..<field.count {
      let before = if baseline {
        previous[world + field.index + index]
      } else {
        field.default
      }
      if current[world + field.index + index] != before {
        differs = true
      }
    }
    if differs {
      groups[field.group].push(
        "\{field.name}=\{observed_value(field.kind, field.count, current, world + field.index)}",
      )
    }
  }
  groups
}

///|
fn observed_lamp_listed(
  previous : FixedArray[Int32],
  current : FixedArray[Int32],
  base : Int32,
) -> Bool {
  if current[base] == 0 {
    return previous[base] != 0
  }
  if previous[base] == 0 {
    return true
  }
  previous[base] != current[base] ||
  previous[base + 7] != current[base + 7] ||
  previous[base + 8] != current[base + 8]
}

///|
fn observe_text(state : EngineState, all : Bool) -> ObservationText raise {
  for index in 0..<METRIC_SLOTS {
    state.host.metrics[index] = 0
  }
  wasm_observe_active(state.exports)
  let metrics = state.host.metrics
  let revision = wasm_revision(state.exports)
  let state_hash = hash_hex(
    hash_u64(
      metrics[@core.METRIC_STATE_HASH_LO],
      metrics[@core.METRIC_STATE_HASH_HI],
    ),
  )
  let previous = state.observed
  let previous_ids = state.observed_ids
  let baseline = state.observed_valid && !all
  let failed = state.last_code < 0 || state.failed_command != ""
  let failure = if state.failed_command != "" {
    state.failed_code
  } else {
    state.last_code
  }
  let lines : Array[String] = []
  let changed : Array[JsObject] = []
  let added : Array[JsValue] = []
  let removed : Array[JsValue] = []
  let mut unchanged = 0
  let mut plan_stale = false
  let mut still_stale = false
  if failed {
    let errors : Array[String] = []
    for index in 0..<js_array_length(to_js(state.last_diagnostics)) {
      let finding = js_array_get(to_js(state.last_diagnostics), index)
      if js_string(finding, "severity") == "error" {
        errors.push("  " + observed_finding(finding))
      }
    }
    lines.push(observed_error_line(state, failure, errors.length() > 0))
    for line in errors {
      lines.push(line)
    }
  } else {
    ignore(render_plan(state))
    let view = memory_data_view(
      state.memory,
      wasm_plan_address(state.exports),
      wasm_plan_length(state.exports),
    )
    let (current, current_ids) = observed_capture(state, view)
    let staged = if metrics[@core.METRIC_STAGED] == 1 { " staged" } else { "" }
    lines.push(
      "ok seq=\{metrics[@core.METRIC_SEQUENCE]} rev=\{revision} tick=\{metrics[@core.METRIC_TICK]} entities=\{metrics[@core.METRIC_ENTITY_COUNT]}\{staged} state=\{state_hash}",
    )
    for index in 0..<js_array_length(to_js(state.last_diagnostics)) {
      let finding = js_array_get(to_js(state.last_diagnostics), index)
      if js_string(finding, "severity") == "warning" {
        lines.push("warn " + observed_finding(finding))
      }
    }
    let labels = active_labels(state, true)
    let current_names : Map[Int32, String] = Map([])
    // every id of this observation and of the last one, smallest first
    let ids : Array[Int32] = []
    current_ids.each(fn(id : Int32, _ : Int32) -> Unit { ids.push(id) })
    previous_ids.each(fn(id : Int32, _ : Int32) -> Unit {
      if !current_ids.contains(id) {
        ids.push(id)
      }
    })
    observed_sort(ids)
    for id in ids {
      let alive = current_ids.contains(id)
      let known = baseline && previous_ids.contains(id)
      let record = match current_ids.get(id) {
        Some(base) => base
        None => 0
      }
      let before = match previous_ids.get(id) {
        Some(base) => base
        None => 0
      }
      let was_named = match state.observed_names.get(id) {
        Some(text) => text
        None => ""
      }
      let label_text = match labels.get(id) {
        Some(label) => label
        None => ""
      }
      let name = if label_text == "" { "" } else { " \"\{label_text}\"" }
      current_names.set(id, name)
      if alive && !known {
        let marker = if baseline { "+ " } else { "" }
        lines.push(
          "\{marker}e\{id}\{name} \{observed_summary(current, record)}",
        )
        if baseline {
          added.push(to_js(id))
        }
      } else if alive && known {
        let fields = observed_changes(previous, before, current, record)
        let renamed = was_named != name
        if fields.is_empty() && !renamed {
          unchanged += 1
        } else {
          let parts : Array[String] = []
          let names : Array[String] = []
          if !fields.is_empty() {
            parts.push(observed_field_text(fields, current, record))
            for field in fields {
              names.push(field.name)
            }
          }
          if renamed {
            parts.push("label=\{name}")
            names.push("label")
          }
          lines.push("~ e\{id}\{name} " + parts.join(" "))
          let entry = js_object_new()
          js_set(entry, "id", to_js(id))
          js_set(entry, "label", to_js(label_text))
          js_set(entry, "fields", to_js(js_array_from(names)))
          changed.push(entry)
        }
      } else if known {
        lines.push("- e\{id}\{was_named}")
        removed.push(to_js(id))
      }
    }
    state.observed_names = current_names
    let world = observed_world_base()
    let groups = observed_groups(previous, current, baseline)
    let mut world_changed = false
    for group in 0..<4 {
      let parts = groups[group]
      if parts.length() > 0 {
        world_changed = true
        let title = if world_titles[group] == "" {
          ""
        } else {
          world_titles[group] + " "
        }
        lines.push(title + parts.join(" "))
      }
    }
    for slot in 0..<@core.MAX_LAMPS {
      let base = world + WORLD_HEAD_WORDS + slot * LAMP_WORDS
      let listed = if baseline {
        observed_lamp_listed(previous, current, base)
      } else {
        current[base] != 0
      }
      if !listed {
        continue
      }
      world_changed = true
      if current[base] == 0 {
        lines.push("- lamp e\{previous[base]}")
      } else {
        let marker = if baseline && previous[base] == 0 { "+ " } else { "" }
        lines.push(marker + observed_lamp_text(current, base))
      }
    }
    if baseline && (unchanged > 0 || !world_changed) {
      let parts : Array[String] = []
      if unchanged > 0 {
        parts.push(
          if unchanged == 1 {
            "1 entity"
          } else {
            "\{unchanged} entities"
          },
        )
      }
      if !world_changed {
        parts.push("world")
      }
      lines.push("unchanged: " + parts.join(" and "))
    }
    let tick = metrics[@core.METRIC_TICK]
    let install = hash_u64(word(view, 3), word(view, 4))
    plan_stale = state.served_revision >= 0 &&
      (
        state.served_revision != revision ||
        state.served_tick != tick ||
        state.served_install != install
      )
    still_stale = state.still_revision >= 0 &&
      (
        state.still_revision != revision ||
        state.still_tick != tick ||
        state.still_install != install
      )
    if plan_stale || still_stale {
      let parts : Array[String] = []
      if plan_stale {
        parts.push("plan=r\{state.served_revision}@t\{state.served_tick} stale")
      }
      if still_stale {
        parts.push("still=r\{state.still_revision}@t\{state.still_tick} stale")
      }
      lines.push("sync: " + parts.join(" "))
    }
    state.observed = current
    state.observed_ids = current_ids
    state.observed_valid = true
  }
  ObservationText::{
    text: lines.join("\n"),
    sequence: metrics[@core.METRIC_SEQUENCE],
    revision,
    tick: metrics[@core.METRIC_TICK],
    staged: metrics[@core.METRIC_STAGED] == 1,
    stateHashHex: state_hash,
    planHashHex: hash_hex(
      hash_u64(
        metrics[@core.METRIC_PLAN_HASH_LO],
        metrics[@core.METRIC_PLAN_HASH_HI],
      ),
    ),
    installHashHex: hash_hex(
      hash_u64(
        metrics[@core.METRIC_INSTALL_HASH_LO],
        metrics[@core.METRIC_INSTALL_HASH_HI],
      ),
    ),
    lastError: if failed {
      failure
    } else {
      metrics[@core.METRIC_LAST_ERROR]
    },
    error: if failed {
      Some(
        if state.failed_message == "" {
          match error_message(failure) {
            Some(text) => text
            None => "error"
          }
        } else {
          state.failed_message
        },
      )
    } else {
      None
    },
    diagnostics: state.last_diagnostics,
    changed: js_array_from(changed),
    added: js_array_from(added),
    removed: js_array_from(removed),
    unchanged,
    planRevision: state.served_revision,
    planTick: state.served_tick,
    planStale: plan_stale,
    stillRevision: state.still_revision,
    stillTick: state.still_tick,
    stillStale: still_stale,
  }
}

///|
fn register_observe(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "observeText",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "observeText", value)
      let config = config_object(value)
      let raw = js_get(to_js(config), "all")
      let all = !(js_is_undefined(raw) || js_is_null(raw)) &&
        js_bool(to_js(config), "all")
      let kept = state.last_diagnostics
      let own = diagnostics_for(state, 0)
      if js_array_length(to_js(own)) > 0 {
        let merged = js_array_new()
        for index in 0..<js_array_length(to_js(kept)) {
          js_array_push(merged, js_array_get(to_js(kept), index))
        }
        for index in 0..<js_array_length(to_js(own)) {
          js_array_push(merged, js_array_get(to_js(own), index))
        }
        state.last_diagnostics = merged
      }
      let result : Result[ObservationText, Error] = Ok(observe_text(state, all)) catch {
        error => Err(error)
      }
      state.last_diagnostics = kept
      match result {
        Ok(observed) => js_result(Ok(observed))
        Err(error) => {
          let failed : Result[ObservationText, Error] = Err(error)
          js_result(failed)
        }
      }
    }),
  )
}
