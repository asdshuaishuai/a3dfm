///|
fn temporal_active(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Bool {
  temporal_wanted(renderer.temporal, renderer.still, width, height)
}

///|
fn ensure_temporal_program(
  renderer : GlRenderer,
) -> (GlProgram, JsObject) raise {
  match (renderer.temporal_program, renderer.temporal_uniforms) {
    (Some(program), Some(uniforms)) => (program, uniforms)
    _ => {
      let gl = renderer.gl
      let program = create_program(
        gl,
        PRESENT_VERTEX_SOURCE,
        TEMPORAL_FRAGMENT_SOURCE,
      )
      let uniforms = uniform_map(gl, program, [
        "uScene", "uDepth", "uHistory", "uInverseViewProjection", "uPreviousViewProjection",
        "uSceneTexel", "uJitter", "uWeight",
      ])
      renderer.temporal_program = Some(program)
      renderer.temporal_uniforms = Some(uniforms)
      (program, uniforms)
    }
  }
}

///|
// the frame as it is shown and the frame before it, at the output size, in the
// scene's own colour depth
fn ensure_temporal_targets(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.temporal_texture is Some(_) &&
    renderer.temporal_width == width &&
    renderer.temporal_height == height {
    return
  }
  let gl = renderer.gl
  for texture in [renderer.temporal_texture, renderer.temporal_history] {
    if texture is Some(held) {
      gl_delete_texture(gl, held)
    }
  }
  for
    framebuffer in [
      renderer.temporal_framebuffer,
      renderer.temporal_history_framebuffer,
    ] {
    if framebuffer is Some(held) {
      gl_delete_framebuffer(gl, held)
    }
  }
  let (frame, frame_target) = create_color_target(
    gl,
    width,
    height,
    renderer.hdr,
  )
  let (history, history_target) = create_color_target(
    gl,
    width,
    height,
    renderer.hdr,
  )
  renderer.temporal_texture = Some(frame)
  renderer.temporal_framebuffer = Some(frame_target)
  renderer.temporal_history = Some(history)
  renderer.temporal_history_framebuffer = Some(history_target)
  // a target's content is undefined until it is drawn: the first frame reads the
  // history it has not got, at a weight of zero
  gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
  for framebuffer in [frame_target, history_target] {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  renderer.temporal_width = width
  renderer.temporal_height = height
}

///|
// The declared history on WebGL2. The shaded frame, at the plan's size, is
// lifted to the output size and mixed with the frame before it where that frame
// shows the same point of the scene; what comes out is what the frame presents
// and what the next frame remembers
fn run_temporal_gl(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  let state = renderer.temporal
  let shown_width = state.output_width
  let shown_height = state.output_height
  ensure_temporal_targets(renderer, shown_width, shown_height)
  let (program, uniforms) = ensure_temporal_program(renderer)
  // the depth of the shaded frame as single samples, for the place of a pixel
  // in the frame before
  resolve_depth(renderer, width, height)
  let jitter_x = renderer.jitter_x
  let jitter_y = renderer.jitter_y
  // the frame's place in its film was settled before the frame was drawn
  let weight = temporal_weight(state)
  let projection = camera_view_projection(plan)
  let words : Array[Float] = []
  for index in 0..<16 {
    words.push(float_get(projection, index))
  }
  let previous : Array[Float] = []
  for index in 0..<16 {
    previous.push(renderer.temporal_previous[index])
  }
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.temporal_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, shown_width, shown_height)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_use_program(gl, program)
  // the shaded frame, its depth, the frame before
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.scene_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uScene"), 0)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  if renderer.depth_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uDepth"), 1)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.temporal_history.unwrap()),
  )
  gl_uniform1i(gl, js_get(to_js(uniforms), "uHistory"), 2)
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(uniforms), "uInverseViewProjection"),
    false,
    js_f32_array(invert4(words)),
  )
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(uniforms), "uPreviousViewProjection"),
    false,
    js_f32_array(previous),
  )
  gl_uniform2f(
    gl,
    js_get(to_js(uniforms), "uSceneTexel"),
    1.0F / Float::from_int(width),
    1.0F / Float::from_int(height),
  )
  gl_uniform2f(gl, js_get(to_js(uniforms), "uJitter"), jitter_x, jitter_y)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uWeight"), weight)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  profile_mark(renderer, "temporal")
  // the frame is what the next one remembers
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "READ_FRAMEBUFFER"),
    to_js(renderer.temporal_framebuffer.unwrap()),
  )
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "DRAW_FRAMEBUFFER"),
    to_js(renderer.temporal_history_framebuffer.unwrap()),
  )
  gl_blit_framebuffer(
    gl,
    0,
    0,
    shown_width,
    shown_height,
    0,
    0,
    shown_width,
    shown_height,
    gl_const(gl, "COLOR_BUFFER_BIT"),
    gl_const(gl, "NEAREST"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  for index in 0..<16 {
    renderer.temporal_previous[index] = words[index]
  }
}
