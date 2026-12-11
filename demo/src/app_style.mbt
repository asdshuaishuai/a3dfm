///|
// An opt-in page style: `?style=toon` (or `ramp`) dresses the opaque entities of
// whatever chapter loads with the engine's stylised material, outline and
// anisotropic specular, and `ramp` also binds a small direction-threshold map.
// No chapter uses it by default, so the shipped scenes keep their pixels.
fn style_ramp_texture(state : AppState) -> Int32 {
  if state.style_ramp_id > 0 {
    return state.style_ramp_id
  }
  let pixels = js_array_new()
  for _ in 0..<4 {
    for column in 0..<4 {
      let value = if column < 2 { 89 } else { 166 }
      for _ in 0..<4 {
        js_array_push(pixels, to_js(value))
      }
    }
  }
  let config = js_object_new()
  js_set(config, "width", to_js(4))
  js_set(config, "height", to_js(4))
  js_set(config, "pixels", to_js(pixels))
  let uploaded = call_engine(state, "uploadTexture", [to_js(config)])
  let id = js_int(uploaded, "id")
  state.style_ramp_id = id
  id
}

///|
fn style_one_entity(
  state : AppState,
  entity : JsValue,
  ramp_id : Int32,
) -> Unit {
  let mode = js_string(entity, "opacityMode")
  if mode == "hidden" ||
    mode == "additive" ||
    js_float(entity, "opacity") < 0.9999 ||
    js_float(entity, "transmission") > 0.0001 {
    return
  }
  let id = js_int(entity, "id")
  let material = js_object_new()
  for
    name in [
      "metallic", "roughness", "emissive", "pattern", "patternScale", "clearcoat",
      "scatter",
    ] {
    js_set(material, name, js_get(entity, name))
  }
  js_set(material, "shading", to_js("toon"))
  js_set(material, "toonSoftness", to_js(0.08F))
  js_set(material, "anisotropic", to_js(0.25F))
  engine_do(state, "material", [to_js(id), to_js(material)])
  let outline = js_object_new()
  js_set(outline, "width", to_js(2.0F))
  js_set(outline, "color", to_js(0x101014))
  engine_do(state, "outline", [to_js(id), to_js(outline)])
  if ramp_id > 0 {
    engine_do(state, "lightRamp", [to_js(id), to_js(ramp_id)])
  }
}

///|
fn apply_page_style(state : AppState) -> Unit {
  let style = url_query_param("style")
  if style != "toon" && style != "ramp" {
    return
  }
  let ramp_id = if style == "ramp" { style_ramp_texture(state) } else { 0 }
  let observation = call_engine(state, "observe", [])
  let entities = js_get(observation, "entities")
  for index in 0..<js_array_length(to_js(entities)) {
    style_one_entity(state, js_array_get(to_js(entities), index), ramp_id)
  }
}
