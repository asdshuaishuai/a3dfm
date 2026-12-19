///|
fn colour_storage(gl : Gl, width : Int32, height : Int32, hdr : Bool) -> Unit {
  if hdr {
    gl_tex_image_2d_null(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      gl_const(gl, "RGBA16F"),
      width,
      height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "HALF_FLOAT"),
    )
  } else {
    gl_tex_image_2d_rgba(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      0,
      gl_const(gl, "RGBA8"),
      width,
      height,
      0,
      gl_const(gl, "RGBA"),
      gl_const(gl, "UNSIGNED_BYTE"),
      js_u8_array_new(width * height * 4),
    )
  }
}

///|
fn aces_curve(x : Float) -> Float {
  let top = x * (2.51 * x + 0.03)
  let mut value = top / (top + 2.43 * (0.14 * x + 0.59) + 0.0001)
  if value < 0.0F {
    value = 0.0F
  }
  if value > 1.0F {
    value = 1.0F
  }
  value
}

///|
fn aces_inverse(y : Float) -> Float {
  let mut low = 0.0F
  let mut high = 8.0F
  for _ in 0..<48 {
    let middle = (low + high) * 0.5F
    if aces_curve(middle) < y {
      low = middle
    } else {
      high = middle
    }
  }
  (low + high) * 0.5F
}

///|
fn display_to_linear(value : Float) -> Float {
  if value <= 0.04045F {
    value / 12.92F
  } else {
    @math.powf((value + 0.055F) / 1.055F, 2.4F)
  }
}

///|
fn create_color_target(
  gl : Gl,
  width : Int32,
  height : Int32,
  hdr : Bool,
) -> (GlTexture, GlFramebuffer) raise {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 bloom level framebuffer is incomplete: \{status}",
    )
  }
  (texture, framebuffer)
}

///|
fn ensure_scene_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.scene_width == width &&
    renderer.scene_height == height &&
    renderer.scene_texture is Some(_) &&
    renderer.depth_texture is Some(_) &&
    renderer.ao_texture is Some(_) &&
    renderer.ao_blur_texture is Some(_) &&
    renderer.bloom_texture is Some(_) &&
    renderer.bloom_blur_texture is Some(_) &&
    renderer.bloom_level1_texture is Some(_) &&
    renderer.bloom_level1_blur_texture is Some(_) &&
    renderer.bloom_level2_texture is Some(_) &&
    renderer.bloom_level2_blur_texture is Some(_) &&
    !js_is_null(renderer.msaa_framebuffer) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene capture framebuffer is incomplete: \{status}",
    )
  }
  let msaa_framebuffer = gl_create_framebuffer(gl)
  let color_renderbuffer = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), color_renderbuffer)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    4,
    if renderer.hdr {
      gl_const(gl, "RGBA16F")
    } else {
      gl_const(gl, "RGBA8")
    },
    width,
    height,
  )
  let depth_renderbuffer = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), depth_renderbuffer)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    4,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(msaa_framebuffer))
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "RENDERBUFFER"),
    color_renderbuffer,
  )
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "RENDERBUFFER"),
    depth_renderbuffer,
  )
  let msaa_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if msaa_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene MSAA framebuffer is incomplete: \{msaa_status}",
    )
  }
  let depth_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_texture))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "NEAREST"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  let depth_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(depth_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth_texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let depth_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if depth_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene depth framebuffer is incomplete: \{depth_status}",
    )
  }
  let ao_width = if width / 2 < 1 { 1 } else { width / 2 }
  let ao_height = if height / 2 < 1 { 1 } else { height / 2 }
  let ao_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ao_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    ao_width,
    ao_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(ao_width * ao_height * 4),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let ao_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(ao_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ao_texture),
    0,
  )
  let ao_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ao_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene AO framebuffer is incomplete: \{ao_status}",
    )
  }
  let ao_blur_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ao_blur_texture))
  gl_tex_image_2d_rgba(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA8"),
    ao_width,
    ao_height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "UNSIGNED_BYTE"),
    js_u8_array_new(ao_width * ao_height * 4),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let ao_blur_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(ao_blur_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ao_blur_texture),
    0,
  )
  let ao_blur_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ao_blur_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene AO blur framebuffer is incomplete: \{ao_blur_status}",
    )
  }
  let bloom_width = if width / 4 < 1 { 1 } else { width / 4 }
  let bloom_height = if height / 4 < 1 { 1 } else { height / 4 }
  let bloom_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_texture))
  colour_storage(gl, bloom_width, bloom_height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let bloom_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(bloom_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(bloom_texture),
    0,
  )
  let bloom_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if bloom_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene bloom framebuffer is incomplete: \{bloom_status}",
    )
  }
  let bloom_blur_texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(bloom_blur_texture))
  colour_storage(gl, bloom_width, bloom_height, renderer.hdr)
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_S"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_WRAP_T"),
    gl_const(gl, "CLAMP_TO_EDGE"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MIN_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  gl_tex_parameteri(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    gl_const(gl, "TEXTURE_MAG_FILTER"),
    gl_const(gl, "LINEAR"),
  )
  let bloom_blur_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(bloom_blur_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(bloom_blur_texture),
    0,
  )
  let bloom_blur_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if bloom_blur_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene bloom blur framebuffer is incomplete: \{bloom_blur_status}",
    )
  }
  renderer.scene_texture = Some(texture)
  renderer.scene_framebuffer = Some(framebuffer)
  renderer.scene_width = width
  renderer.scene_height = height
  renderer.msaa_framebuffer = to_js(msaa_framebuffer)
  renderer.msaa_color_renderbuffer = color_renderbuffer
  renderer.msaa_depth_renderbuffer = depth_renderbuffer
  renderer.depth_texture = Some(depth_texture)
  renderer.depth_framebuffer = Some(depth_framebuffer)
  renderer.ao_texture = Some(ao_texture)
  renderer.ao_framebuffer = Some(ao_framebuffer)
  renderer.ao_blur_texture = Some(ao_blur_texture)
  renderer.ao_blur_framebuffer = Some(ao_blur_framebuffer)
  renderer.ao_width = ao_width
  renderer.ao_height = ao_height
  let bloom_level1_width = if width / 8 < 1 { 1 } else { width / 8 }
  let bloom_level1_height = if height / 8 < 1 { 1 } else { height / 8 }
  let (bloom_level1_texture, bloom_level1_framebuffer) = create_color_target(
    gl,
    bloom_level1_width,
    bloom_level1_height,
    renderer.hdr,
  )
  let (bloom_level1_blur_texture, bloom_level1_blur_framebuffer) = create_color_target(
    gl,
    bloom_level1_width,
    bloom_level1_height,
    renderer.hdr,
  )
  let bloom_level2_width = if width / 16 < 1 { 1 } else { width / 16 }
  let bloom_level2_height = if height / 16 < 1 { 1 } else { height / 16 }
  let (bloom_level2_texture, bloom_level2_framebuffer) = create_color_target(
    gl,
    bloom_level2_width,
    bloom_level2_height,
    renderer.hdr,
  )
  let (bloom_level2_blur_texture, bloom_level2_blur_framebuffer) = create_color_target(
    gl,
    bloom_level2_width,
    bloom_level2_height,
    renderer.hdr,
  )
  renderer.bloom_texture = Some(bloom_texture)
  renderer.bloom_framebuffer = Some(bloom_framebuffer)
  renderer.bloom_blur_texture = Some(bloom_blur_texture)
  renderer.bloom_blur_framebuffer = Some(bloom_blur_framebuffer)
  renderer.bloom_width = bloom_width
  renderer.bloom_height = bloom_height
  renderer.bloom_level1_texture = Some(bloom_level1_texture)
  renderer.bloom_level1_framebuffer = Some(bloom_level1_framebuffer)
  renderer.bloom_level1_blur_texture = Some(bloom_level1_blur_texture)
  renderer.bloom_level1_blur_framebuffer = Some(bloom_level1_blur_framebuffer)
  renderer.bloom_level1_width = bloom_level1_width
  renderer.bloom_level1_height = bloom_level1_height
  renderer.bloom_level2_texture = Some(bloom_level2_texture)
  renderer.bloom_level2_framebuffer = Some(bloom_level2_framebuffer)
  renderer.bloom_level2_blur_texture = Some(bloom_level2_blur_texture)
  renderer.bloom_level2_blur_framebuffer = Some(bloom_level2_blur_framebuffer)
  renderer.bloom_level2_width = bloom_level2_width
  renderer.bloom_level2_height = bloom_level2_height
}

///|
fn resolve_color(renderer : GlRenderer, width : Int32, height : Int32) -> Unit {
  if renderer.scene_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "READ_FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "DRAW_FRAMEBUFFER"),
      to_js(framebuffer),
    )
    gl_blit_framebuffer(
      gl,
      0,
      0,
      width,
      height,
      0,
      0,
      width,
      height,
      gl_const(gl, "COLOR_BUFFER_BIT"),
      gl_const(gl, "NEAREST"),
    )
  }
}

///|
fn resolve_depth(renderer : GlRenderer, width : Int32, height : Int32) -> Unit {
  if renderer.depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "READ_FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "DRAW_FRAMEBUFFER"),
      to_js(framebuffer),
    )
    gl_blit_framebuffer(
      gl,
      0,
      0,
      width,
      height,
      0,
      0,
      width,
      height,
      gl_const(gl, "DEPTH_BUFFER_BIT"),
      gl_const(gl, "NEAREST"),
    )
  }
}

///|
fn run_ssao(
  renderer : GlRenderer,
  plan : JsValue,
  depth : GlTexture,
) -> Unit raise {
  let gl = renderer.gl
  let radius : Float = from_js(js_get(js_get(plan, "environment"), "aoRadius"))
  if renderer.ao_framebuffer is Some(framebuffer) {
    // with the lever on the occlusion pass is the one that reads a silhouette's
    // normal off its own surface, and the blur gives way to the joint filter
    let bilateral = if renderer.quality_ao_bilateral > 0.5 {
      Some(ensure_ao_bilateral_programs(renderer))
    } else {
      None
    }
    let program = match bilateral {
      Some(set) => set.occlusion
      None => renderer.ao_program
    }
    let uniforms = match bilateral {
      Some(set) => to_js(set.occlusion_uniforms)
      None => to_js(renderer.ao_uniforms)
    }
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.ao_width, renderer.ao_height)
    gl_use_program(gl, program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    gl_uniform1i(gl, js_get(uniforms, "uDepth"), 0)
    gl_uniform2f(
      gl,
      js_get(uniforms, "uSize"),
      Float::from_int(renderer.scene_width),
      Float::from_int(renderer.scene_height),
    )
    gl_uniform1f(
      gl,
      js_get(uniforms, "uAspect"),
      Float::from_int(renderer.scene_width) /
      Float::from_int(renderer.scene_height),
    )
    gl_uniform1f(
      gl,
      js_get(uniforms, "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
    gl_uniform1f(gl, js_get(uniforms, "uRadius"), radius)
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    match bilateral {
      Some(set) => run_ssao_bilateral(renderer, plan, depth, set)
      None =>
        if renderer.ao_blur_framebuffer is Some(blur_framebuffer) {
          gl_bind_framebuffer(
            gl,
            gl_const(gl, "FRAMEBUFFER"),
            to_js(blur_framebuffer),
          )
          gl_use_program(gl, renderer.ao_blur_program)
          gl_bind_vao(gl, to_js(renderer.present_vao))
          gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
          if renderer.ao_texture is Some(texture) {
            gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
          }
          gl_uniform1i(gl, js_get(to_js(renderer.ao_blur_uniforms), "uAo"), 0)
          gl_uniform2f(
            gl,
            js_get(to_js(renderer.ao_blur_uniforms), "uTexel"),
            1.0F / Float::from_int(renderer.ao_width),
            1.0F / Float::from_int(renderer.ao_height),
          )
          gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        }
    }
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// the occlusion filtered where the surface continues: the raw half resolution
// occlusion through the joint filter into the blur's target, then up to full
// resolution by depth, where the main pass reads it from then on. The depth is
// the one the occlusion pass read, on the unit it read it from
fn run_ssao_bilateral(
  renderer : GlRenderer,
  plan : JsValue,
  depth : GlTexture,
  set : GlAoBilateral,
) -> Unit raise {
  let width = renderer.scene_width
  let height = renderer.scene_height
  ensure_ao_full_target(renderer, width, height)
  let gl = renderer.gl
  let scene_width = Float::from_int(width)
  let scene_height = Float::from_int(height)
  let half_width = Float::from_int(renderer.ao_width)
  let half_height = Float::from_int(renderer.ao_height)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_use_program(gl, set.joint)
  let joint_uniforms = to_js(set.joint_uniforms)
  gl_uniform2f(gl, js_get(joint_uniforms, "uSize"), scene_width, scene_height)
  gl_uniform2f(gl, js_get(joint_uniforms, "uHalf"), half_width, half_height)
  gl_uniform1f(
    gl,
    js_get(joint_uniforms, "uAspect"),
    scene_width / scene_height,
  )
  gl_uniform1f(
    gl,
    js_get(joint_uniforms, "uFocal"),
    js_float(js_get(plan, "camera"), "focal"),
  )
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.ao_blur_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, renderer.ao_width, renderer.ao_height)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.ao_texture.unwrap()),
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_use_program(gl, set.upsample)
  let upsample_uniforms = to_js(set.upsample_uniforms)
  gl_uniform2f(
    gl,
    js_get(upsample_uniforms, "uSize"),
    scene_width,
    scene_height,
  )
  gl_uniform2f(gl, js_get(upsample_uniforms, "uHalf"), half_width, half_height)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.ao_full_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, width, height)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.ao_blur_texture.unwrap()),
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
}

///|
fn run_bloom(renderer : GlRenderer, plan : JsValue) -> Unit {
  let gl = renderer.gl
  let threshold : Float = from_js(
    js_get(js_get(plan, "environment"), "bloomThreshold"),
  )
  if renderer.bloom_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.bloom_width, renderer.bloom_height)
    gl_use_program(gl, renderer.bloom_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    if renderer.scene_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.bloom_uniforms), "uScene"), 0)
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.bloom_uniforms), "uThreshold"),
      threshold,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    if renderer.bloom_blur_framebuffer is Some(blur_framebuffer) {
      gl_bind_framebuffer(
        gl,
        gl_const(gl, "FRAMEBUFFER"),
        to_js(blur_framebuffer),
      )
      gl_use_program(gl, renderer.bloom_blur_program)
      gl_bind_vao(gl, to_js(renderer.present_vao))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.bloom_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform1i(gl, js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"), 0)
      gl_uniform2f(
        gl,
        js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
        1.0F / Float::from_int(renderer.bloom_width),
        0.0F,
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.bloom_blur_texture is Some(texture) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      }
      gl_uniform2f(
        gl,
        js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
        0.0F,
        1.0F / Float::from_int(renderer.bloom_height),
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    }
    match
      (
        renderer.bloom_level1_framebuffer,
        renderer.bloom_level1_texture,
        renderer.bloom_level1_blur_framebuffer,
        renderer.bloom_level1_blur_texture,
      ) {
      (
        Some(level_framebuffer),
        Some(level_texture),
        Some(level_blur_framebuffer),
        Some(level_blur_texture),
      ) => {
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_viewport(
          gl,
          0,
          0,
          renderer.bloom_level1_width,
          renderer.bloom_level1_height,
        )
        gl_use_program(gl, renderer.bloom_downsample_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        if renderer.bloom_texture is Some(texture) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
        }
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uSource"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uTexel"),
          1.0F / Float::from_int(renderer.bloom_width),
          1.0F / Float::from_int(renderer.bloom_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_blur_framebuffer),
        )
        gl_use_program(gl, renderer.bloom_blur_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(level_texture))
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          1.0F / Float::from_int(renderer.bloom_level1_width),
          0.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(
          gl,
          gl_const(gl, "TEXTURE_2D"),
          to_js(level_blur_texture),
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          0.0F,
          1.0F / Float::from_int(renderer.bloom_level1_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      }
      _ => ()
    }
    match
      (
        renderer.bloom_level2_framebuffer,
        renderer.bloom_level2_texture,
        renderer.bloom_level2_blur_framebuffer,
        renderer.bloom_level2_blur_texture,
      ) {
      (
        Some(level_framebuffer),
        Some(level_texture),
        Some(level_blur_framebuffer),
        Some(level_blur_texture),
      ) => {
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_viewport(
          gl,
          0,
          0,
          renderer.bloom_level2_width,
          renderer.bloom_level2_height,
        )
        gl_use_program(gl, renderer.bloom_downsample_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        if renderer.bloom_level1_texture is Some(texture) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
        }
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uSource"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_downsample_uniforms), "uTexel"),
          1.0F / Float::from_int(renderer.bloom_level1_width),
          1.0F / Float::from_int(renderer.bloom_level1_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_blur_framebuffer),
        )
        gl_use_program(gl, renderer.bloom_blur_program)
        gl_bind_vao(gl, to_js(renderer.present_vao))
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(level_texture))
        gl_uniform1i(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uBloom"),
          0,
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          1.0F / Float::from_int(renderer.bloom_level2_width),
          0.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_bind_framebuffer(
          gl,
          gl_const(gl, "FRAMEBUFFER"),
          to_js(level_framebuffer),
        )
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(
          gl,
          gl_const(gl, "TEXTURE_2D"),
          to_js(level_blur_texture),
        )
        gl_uniform2f(
          gl,
          js_get(to_js(renderer.bloom_blur_uniforms), "uDirection"),
          0.0F,
          1.0F / Float::from_int(renderer.bloom_level2_height),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
      }
      _ => ()
    }
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
fn ensure_overlay_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.overlay_width == width &&
    renderer.overlay_height == height &&
    renderer.overlay_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "LINEAR"),
    )
  }
  let depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "NEAREST"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 overlay framebuffer is incomplete: \{status}")
  }
  let ssr_depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(ssr_depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for filter in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, filter),
      gl_const(gl, "NEAREST"),
    )
  }
  for axis in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, axis),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let ssr_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(ssr_framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(ssr_depth),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let ssr_status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if ssr_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 depth pre-pass framebuffer is incomplete: \{ssr_status}",
    )
  }
  renderer.ssr_depth_texture = Some(ssr_depth)
  renderer.ssr_depth_framebuffer = Some(ssr_framebuffer)
  renderer.overlay_texture = Some(texture)
  renderer.overlay_depth_texture = Some(depth)
  renderer.overlay_framebuffer = Some(framebuffer)
  renderer.overlay_width = width
  renderer.overlay_height = height
}

///|
// one float a texel: the share of its shading a transmissive surface keeps. R16F where
// that format renders (the float colour extension), RGBA16F where only the half-float
// one is had, which renders that format alone; the texel's red is read either way
fn ssr_scalar_texture(
  gl : Gl,
  width : Int32,
  height : Int32,
  single : Bool,
) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    if single {
      gl_const(gl, "R16F")
    } else {
      gl_const(gl, "RGBA16F")
    },
    width,
    height,
    0,
    if single {
      gl_const(gl, "RED")
    } else {
      gl_const(gl, "RGBA")
    },
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  texture
}

///|
fn ssr_half(size : Int32) -> Int32 {
  if size / 2 < 1 {
    1
  } else {
    size / 2
  }
}

///|
fn ssr_colour_texture(gl : Gl, width : Int32, height : Int32) -> GlTexture {
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, true)
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  texture
}

///|
// the reflection's parameters at full resolution over a depth of their own, and
// its trace at half resolution; the draw buffers of each are set once, here
fn ensure_ssr_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.ssr_width == width &&
    renderer.ssr_height == height &&
    renderer.ssr_param_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let material = ssr_colour_texture(gl, width, height)
  let frame = ssr_colour_texture(gl, width, height)
  let shading = ssr_colour_texture(gl, width, height)
  let extra = ssr_scalar_texture(gl, width, height, renderer.single_float)
  let trace = ssr_colour_texture(gl, ssr_half(width), ssr_half(height))
  let meta = ssr_colour_texture(gl, ssr_half(width), ssr_half(height))
  let depth = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  gl_tex_image_2d_depth(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "NEAREST"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  for
    (attachment, texture) in [
      ("COLOR_ATTACHMENT0", material),
      ("COLOR_ATTACHMENT1", frame),
      ("COLOR_ATTACHMENT2", shading),
      ("COLOR_ATTACHMENT3", extra),
    ] {
    gl_framebuffer_texture_2d(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      gl_const(gl, attachment),
      gl_const(gl, "TEXTURE_2D"),
      to_js(texture),
      0,
    )
  }
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(depth),
    0,
  )
  gl_draw_buffers(
    gl,
    js_array_from([
      gl_const(gl, "COLOR_ATTACHMENT0"),
      gl_const(gl, "COLOR_ATTACHMENT1"),
      gl_const(gl, "COLOR_ATTACHMENT2"),
      gl_const(gl, "COLOR_ATTACHMENT3"),
    ]),
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  let trace_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(trace_framebuffer))
  for
    (attachment, texture) in [
      ("COLOR_ATTACHMENT0", trace),
      ("COLOR_ATTACHMENT1", meta),
    ] {
    gl_framebuffer_texture_2d(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      gl_const(gl, attachment),
      gl_const(gl, "TEXTURE_2D"),
      to_js(texture),
      0,
    )
  }
  gl_draw_buffers(
    gl,
    js_array_from([
      gl_const(gl, "COLOR_ATTACHMENT0"),
      gl_const(gl, "COLOR_ATTACHMENT1"),
    ]),
  )
  let trace_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") ||
    trace_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 reflection framebuffer is incomplete: \{status}, \{trace_status}",
    )
  }
  renderer.ssr_material_texture = Some(material)
  renderer.ssr_frame_texture = Some(frame)
  renderer.ssr_shading_texture = Some(shading)
  renderer.ssr_extra_texture = Some(extra)
  renderer.ssr_opaque_depth_texture = Some(depth)
  renderer.ssr_trace_texture = Some(trace)
  renderer.ssr_trace_meta_texture = Some(meta)
  renderer.ssr_param_framebuffer = Some(framebuffer)
  renderer.ssr_trace_framebuffer = Some(trace_framebuffer)
  renderer.ssr_width = width
  renderer.ssr_height = height
}

///|
// the glossy opaque groups are drawn once more, into the reflection parameters
// only, over a depth of the opaque groups that this pass writes first at every
// pixel's centre: what stands in front of them in a transparent group does not
// hide their reflection. A refractive surface is written after them, over the same
// depth and over the farther of two such surfaces
fn render_ssr_params(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_ssr_resources(renderer, width, height)
  if renderer.ssr_param_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    // the depth pre-pass draws with a program that has no colour output, which this
    // driver refuses while a colour attachment is a draw buffer; the attachments go
    // back to being draw buffers before anything writes them
    gl_draw_buffers(
      gl,
      js_array_from([
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
        gl_const(gl, "NONE"),
      ]),
    )
    gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
    gl_depth_mask(gl, true)
    gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
    gl_use_program(gl, renderer.shadow_program)
    gl_uniform_matrix4fv(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
      false,
      camera_view_projection(plan),
    )
    for index in 0..<groups.length() {
      if index < opaque_count || group_refractive(groups[index]) {
        let instance = ensure_gl_instance(renderer, plan, groups[index])
        let mesh = renderer_mesh(renderer, groups[index].first)
        gl_bind_vao(gl, to_js(instance.vao))
        gl_draw_elements_instanced(
          gl,
          gl_const(gl, "TRIANGLES"),
          mesh.index_count,
          gl_const(gl, "UNSIGNED_INT"),
          0,
          instance.count,
        )
      }
    }
    gl_bind_vao(gl, js_null())
    gl_draw_buffers(
      gl,
      js_array_from([
        gl_const(gl, "COLOR_ATTACHMENT0"),
        gl_const(gl, "COLOR_ATTACHMENT1"),
        gl_const(gl, "COLOR_ATTACHMENT2"),
        gl_const(gl, "COLOR_ATTACHMENT3"),
      ]),
    )
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_depth_mask(gl, false)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_use_program(gl, renderer.ssr_param_program)
    let uniforms = to_js(renderer.ssr_param_uniforms)
    let camera = js_get(plan, "camera")
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraPosition"),
      to_js(raw_vec3(js_get(camera, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(raw_vec3(js_get(camera, "target"))),
    )
    gl_uniform2f(
      gl,
      js_get(uniforms, "uViewport"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
    gl_uniform1f(
      gl,
      js_get(uniforms, "uParallaxOcclusion"),
      renderer.quality_parallax,
    )
    for index in 0..<opaque_count {
      if group_glossy(groups[index]) {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          0.0F,
          uniforms=renderer.ssr_param_uniforms,
          depth_write=false,
        )
      }
    }
    for index in opaque_count..<groups.length() {
      if group_refractive(groups[index]) {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          0.0F,
          uniforms=renderer.ssr_param_uniforms,
          depth_write=false,
        )
      }
    }
    gl_depth_mask(gl, true)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// a reflection is traced for one texel in two along each axis, from the
// parameters of the nearest of the four it covers
fn render_ssr_trace(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  reflect_overlay : Bool,
) -> Unit {
  if renderer.ssr_trace_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, ssr_half(width), ssr_half(height))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_use_program(gl, renderer.ssr_trace_program)
    let uniforms = to_js(renderer.ssr_trace_uniforms)
    let camera = js_get(plan, "camera")
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraPosition"),
      to_js(raw_vec3(js_get(camera, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(raw_vec3(js_get(camera, "target"))),
    )
    gl_uniform2f(
      gl,
      js_get(uniforms, "uViewport"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
    // the same scene colour and scene depth the inline trace of the transparent
    // groups reads after this
    let source = if reflect_overlay {
      renderer.overlay_texture
    } else {
      renderer.scene_texture
    }
    let depth = if reflect_overlay {
      renderer.ssr_depth_texture
    } else {
      renderer.depth_texture
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    if source is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
    if renderer.ssr_material_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    if renderer.ssr_frame_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
    if renderer.ssr_extra_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
    if depth is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// the two half resolution targets the reflection's filter alternates between,
// one draw buffer each
fn ensure_ssr_denoise_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.ssr_denoise_framebuffer is Some(_) &&
    renderer.ssr_denoise_temporary_framebuffer is Some(_) &&
    renderer.ssr_denoise_roughness_framebuffer is Some(_) &&
    renderer.ssr_denoise_width == width &&
    renderer.ssr_denoise_height == height {
    return
  }
  let gl = renderer.gl
  if renderer.ssr_denoise_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.ssr_denoise_temporary is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.ssr_denoise_roughness_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.ssr_denoise_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  if renderer.ssr_denoise_temporary_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  if renderer.ssr_denoise_roughness_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  let half_width = ssr_half(width)
  let half_height = ssr_half(height)
  let texture = ssr_colour_texture(gl, half_width, half_height)
  let temporary = ssr_colour_texture(gl, half_width, half_height)
  let roughness = ssr_scalar_texture(
    gl,
    half_width,
    half_height,
    renderer.single_float,
  )
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  let temporary_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(temporary_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(temporary),
    0,
  )
  let temporary_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  let roughness_framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(roughness_framebuffer),
  )
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(roughness),
    0,
  )
  let roughness_status = gl_check_framebuffer_status(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
  )
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") ||
    temporary_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") ||
    roughness_status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 reflection filter framebuffer is incomplete: \{status}, \{temporary_status}, \{roughness_status}",
    )
  }
  renderer.ssr_denoise_texture = Some(texture)
  renderer.ssr_denoise_temporary = Some(temporary)
  renderer.ssr_denoise_roughness_texture = Some(roughness)
  renderer.ssr_denoise_framebuffer = Some(framebuffer)
  renderer.ssr_denoise_temporary_framebuffer = Some(temporary_framebuffer)
  renderer.ssr_denoise_roughness_framebuffer = Some(roughness_framebuffer)
  renderer.ssr_denoise_width = width
  renderer.ssr_denoise_height = height
}

///|
// the reflection's spatial filter: the roughness of every trace texel's
// surface is read once, then two iterations run over the half resolution
// trace. The first reads the trace, the second what the first wrote, and each
// stops its taps at the surfaces that traced them, by the trace's own depth
// and normal. The target that holds the filtered trace is what the
// replacement reads from then on
fn render_ssr_denoise(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> GlTexture raise {
  ensure_ssr_denoise_resources(renderer, width, height)
  let gl = renderer.gl
  let half_width = ssr_half(width)
  let half_height = ssr_half(height)
  let traced = renderer.ssr_trace_texture.unwrap()
  let first = renderer.ssr_denoise_texture.unwrap()
  let second = renderer.ssr_denoise_temporary.unwrap()
  let meta = renderer.ssr_trace_meta_texture.unwrap()
  let material = renderer.ssr_material_texture.unwrap()
  let frame = renderer.ssr_frame_texture.unwrap()
  let roughness = renderer.ssr_denoise_roughness_texture.unwrap()
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  let (roughness_program, _) = ensure_ssr_denoise_roughness_program(renderer)
  gl_use_program(gl, roughness_program)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.ssr_denoise_roughness_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, half_width, half_height)
  for (unit, texture) in [("TEXTURE3", material), ("TEXTURE4", frame)] {
    gl_active_texture(gl, gl_const(gl, unit))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  let (program, uniform_object) = ensure_ssr_denoise_program(renderer)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_use_program(gl, program)
  let uniforms = to_js(uniform_object)
  let camera = js_get(plan, "camera")
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  let focal = js_float(camera, "focal")
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), focal)
  // an angle, in half resolution texels of the frame's height
  gl_uniform1f(
    gl,
    js_get(uniforms, "uLobe"),
    focal * Float::from_int(height) / 4.0F,
  )
  // the filter starts where the reflection's lobe is 3.25 texels wide for
  // every texel of the iteration's reach, and is whole at 7.3
  gl_uniform2f(gl, js_get(uniforms, "uRange"), 3.25F, 7.3F)
  for
    (step, source, framebuffer) in [
      (1.0F, traced, renderer.ssr_denoise_framebuffer.unwrap()),
      (2.0F, first, renderer.ssr_denoise_temporary_framebuffer.unwrap()),
    ] {
    gl_uniform1f(gl, js_get(uniforms, "uStep"), step)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, half_width, half_height)
    for
      (unit, texture) in [
        ("TEXTURE1", source),
        ("TEXTURE2", meta),
        ("TEXTURE3", roughness),
      ] {
      gl_active_texture(gl, gl_const(gl, unit))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  }
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  second
}

///|
// the reflection's radiance takes the analytic sky's place where something was
// hit: the difference, times the specular share, is added to the scene. The
// trace it reads is the filtered one where the filter ran
fn render_ssr_replace(
  renderer : GlRenderer,
  plan : JsValue,
  target : JsValue,
  width : Int32,
  height : Int32,
  ssr : Float,
  transmissive~ : Bool = false,
  trace~ : GlTexture? = None,
) -> Unit {
  let gl = renderer.gl
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), target)
  gl_viewport(gl, 0, 0, width, height)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
  gl_use_program(gl, renderer.ssr_replace_program)
  let uniforms = to_js(renderer.ssr_replace_uniforms)
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), js_float(camera, "focal"))
  gl_uniform1f(gl, js_get(uniforms, "uSsr"), ssr)
  // the scene carries the exposure, so does the analytic sky it is compared with
  let exposure = js_float(environment, "exposure")
  let ambient = linear_color_values(js_string(environment, "ambientColor"))
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uAmbientColor"),
    to_js(
      js_array_from([
        ambient[0] * exposure,
        ambient[1] * exposure,
        ambient[2] * exposure,
      ]),
    ),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  let light_color : String = from_js(js_get(light, "color"))
  let light_rgb = linear_color_values(light_color)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightColor"),
    to_js(
      js_array_from([
        light_rgb[0] * exposure,
        light_rgb[1] * exposure,
        light_rgb[2] * exposure,
      ]),
    ),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uSky"),
    from_js(js_get(environment, "skyStrength")),
  )
  gl_uniform1f(gl, js_get(uniforms, "uHaze"), js_float(environment, "haze"))
  gl_uniform1f(
    gl,
    js_get(uniforms, "uHazeDistance"),
    js_float(environment, "hazeDistance"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uTransmissive"),
    if transmissive {
      1.0F
    } else {
      0.0F
    },
  )
  for
    (unit, texture) in [
      (
        "TEXTURE1",
        if trace is Some(filtered) {
          Some(filtered)
        } else {
          renderer.ssr_trace_texture
        },
      ),
      ("TEXTURE2", renderer.ssr_trace_meta_texture),
      ("TEXTURE3", renderer.ssr_material_texture),
      ("TEXTURE4", renderer.ssr_frame_texture),
      ("TEXTURE5", renderer.ssr_shading_texture),
    ] {
    gl_active_texture(gl, gl_const(gl, unit))
    if texture is Some(resource) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(resource))
    }
  }
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
fn profile_mark(renderer : GlRenderer, label : String) -> Unit {
  if renderer.profile {
    gl_read_pixel_sync(renderer.gl, renderer.profile_target)
    renderer.profile_marks.push(label)
    renderer.profile_times.push(performance_now())
  }
}

///|
fn ensure_accum_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.accum_width == width &&
    renderer.accum_height == height &&
    renderer.accum_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_image_2d_null(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    0,
    gl_const(gl, "RGBA16F"),
    width,
    height,
    0,
    gl_const(gl, "RGBA"),
    gl_const(gl, "HALF_FLOAT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "LINEAR"),
    )
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 accumulation framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.accum_texture = Some(texture)
  renderer.accum_framebuffer = Some(framebuffer)
  renderer.accum_width = width
  renderer.accum_height = height
}

///|
fn accumulate_frame(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_accum_resources(renderer, width, height)
  if renderer.accum_framebuffer is Some(framebuffer) &&
    renderer.scene_texture is Some(source) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_use_program(gl, renderer.accum_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(source))
    gl_uniform1i(gl, js_get(to_js(renderer.accum_uniforms), "uScene"), 0)
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.accum_uniforms), "uWeight"),
      renderer.still_weight,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.program)
  }
}

///|
fn render_still_gl(
  renderer : GlRenderer,
  plan : JsValue,
  graph : JsObject,
  samples : Int32,
  aperture : Float,
  focus : Float,
) -> Unit raise {
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  let count = if samples < 1 { 1 } else if samples > 64 { 64 } else { samples }
  if !renderer.hdr || (count == 1 && aperture <= 0.0) {
    render_webgl2_plan(renderer, plan, graph)
    return
  }
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
  ensure_accum_resources(renderer, width, height)
  let gl = renderer.gl
  if renderer.accum_framebuffer is Some(framebuffer) {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_clear_color(gl, 0.0, 0.0, 0.0, 0.0)
    gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
  // the shadow maps do not depend on the sample, so they are rendered once
  upload_palette(renderer, plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      render_shadow(renderer, plan, light_vp, groups)
    } else if js_string(pass, "kind") == "lampShadow" {
      render_lamp_shadow(renderer, plan, groups, js_int(pass, "lamp"))
    } else if js_string(pass, "kind") == "fieldShadow" {
      render_field_shadow(renderer, plan)
    }
  }
  renderer.still = true
  renderer.still_weight = 1.0 / Float::from_int(count)
  for sample in 1..<=count {
    // the scene target is 4x multisampled, so each sample only moves a quarter
    // pixel: every subsample then sweeps its own quarter of the pixel
    renderer.jitter_x = (
        (Float::from_int(sample) - 0.5) / Float::from_int(count) - 0.5
      ) *
      0.25
    renderer.jitter_y = (radical_inverse(sample, 2) - 0.5) * 0.25
    let turn = 6.2831853F * radical_inverse(sample, 7)
    let reach = aperture * radical_inverse(sample, 5).sqrt()
    renderer.lens_x = reach * Float::from_double(@core.dcos(turn.to_double()))
    renderer.lens_y = reach * Float::from_double(@core.dsin(turn.to_double()))
    // the shader divides by the focus distance, so it never reaches zero
    renderer.lens_focus = if focus < 0.05F { 0.05F } else { focus }
    render_color(renderer, plan, light_vp, groups)
  }
  renderer.still = false
  renderer.jitter_x = 0.0
  renderer.jitter_y = 0.0
  renderer.lens_x = 0.0
  renderer.lens_y = 0.0
  renderer.lens_focus = 1.0
  // the mean goes back into the scene texture; bloom and present run once over it
  if renderer.accum_framebuffer is Some(_) &&
    renderer.scene_framebuffer is Some(scene) &&
    renderer.accum_texture is Some(mean) {
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(scene))
    gl_viewport(gl, 0, 0, width, height)
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.accum_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(mean))
    gl_uniform1i(gl, js_get(to_js(renderer.accum_uniforms), "uScene"), 15)
    gl_uniform1f(gl, js_get(to_js(renderer.accum_uniforms), "uWeight"), 1.0)
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
    gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_use_program(gl, renderer.program)
  }
  renderer.present_only = true
  render_color(renderer, plan, light_vp, groups)
  renderer.present_only = false
  // a still is complete when the call returns: one pixel read back waits for the graphics work
  gl_read_pixel(gl, renderer.still_probe)
}

///|
fn ensure_lens_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let half_width = if width / 2 < 1 { 1 } else { width / 2 }
  let half_height = if height / 2 < 1 { 1 } else { height / 2 }
  if renderer.lens_texture is Some(_) &&
    renderer.lens_width == half_width &&
    renderer.lens_height == half_height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, half_width, half_height, renderer.hdr)
  for
    (name, value) in [
      ("TEXTURE_WRAP_S", "CLAMP_TO_EDGE"),
      ("TEXTURE_WRAP_T", "CLAMP_TO_EDGE"),
      ("TEXTURE_MIN_FILTER", "LINEAR"),
      ("TEXTURE_MAG_FILTER", "LINEAR"),
    ] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, value),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 lens blur framebuffer is incomplete: \{status}")
  }
  renderer.lens_texture = Some(texture)
  renderer.lens_framebuffer = Some(framebuffer)
  renderer.lens_width = half_width
  renderer.lens_height = half_height
}

///|
fn ensure_lens_depth_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.lens_depth_texture is Some(_) &&
    renderer.lens_depth_width == width &&
    renderer.lens_depth_height == height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  colour_storage(gl, width, height, renderer.hdr)
  for
    (name, value) in [
      ("TEXTURE_WRAP_S", "CLAMP_TO_EDGE"),
      ("TEXTURE_WRAP_T", "CLAMP_TO_EDGE"),
      ("TEXTURE_MIN_FILTER", "NEAREST"),
      ("TEXTURE_MAG_FILTER", "NEAREST"),
    ] {
    gl_tex_parameteri(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      gl_const(gl, name),
      gl_const(gl, value),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "COLOR_ATTACHMENT0"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 lens depth framebuffer is incomplete: \{status}")
  }
  renderer.lens_depth_texture = Some(texture)
  renderer.lens_depth_framebuffer = Some(framebuffer)
  renderer.lens_depth_width = width
  renderer.lens_depth_height = height
}

///|
// the depth the lens reads: one pass over the depth pre-pass, before anything gathers
fn run_lens_depth(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  ensure_lens_depth_target(renderer, width, height)
  if renderer.lens_depth_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    // the gather leaves this target on its own sampler unit: a texture that is both
    // sampled and drawn into drops the whole draw without an error
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_use_program(gl, renderer.lens_depth_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
    if renderer.ssr_depth_texture is Some(depth) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.lens_depth_uniforms), "uDepth"), 1)
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.lens_depth_uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    profile_mark(renderer, "lensDepth")
  }
}

///|
// the lens blur of one frame, gathered at half resolution from the resolved frame
// and the depth the lens reads
fn run_lens(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  ensure_lens_target(renderer, width, height)
  if renderer.lens_framebuffer is Some(framebuffer) {
    gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, renderer.lens_width, renderer.lens_height)
    gl_use_program(gl, renderer.dof_program)
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    if renderer.scene_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.dof_uniforms), "uSource"), 0)
    gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
    if renderer.lens_depth_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(renderer.dof_uniforms), "uLensDepth"), 2)
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uHalf"),
      Float::from_int(renderer.lens_width),
      Float::from_int(renderer.lens_height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uLens"),
      js_float(environment, "aperture"),
      js_float(environment, "focus"),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.dof_uniforms), "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    profile_mark(renderer, "dof")
  }
}

///|
fn ensure_auto_exposure_targets(renderer : GlRenderer) -> Unit raise {
  if renderer.luma_avg_framebuffer is Some(_) {
    return
  }
  let gl = renderer.gl
  let (down_tex, down_fb) = create_color_target(gl, 16, 16, renderer.hdr)
  let (avg_tex, avg_fb) = create_color_target(gl, 1, 1, renderer.hdr)
  renderer.luma_down_texture = Some(down_tex)
  renderer.luma_down_framebuffer = Some(down_fb)
  renderer.luma_avg_texture = Some(avg_tex)
  renderer.luma_avg_framebuffer = Some(avg_fb)
}

///|
// single-frame pure log-average luminance reduction (16x16 -> 1x1) of the linear HDR scene
fn run_auto_exposure(
  renderer : GlRenderer,
  plan : JsValue,
  auto_exposure : Float,
) -> Unit raise {
  ensure_auto_exposure_targets(renderer)
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  let exposure : Float = from_js(js_get(environment, "exposure"))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.luma_down_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, 16, 16)
  gl_use_program(gl, renderer.luma_down_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.scene_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(renderer.luma_down_uniforms), "uSceneColor"), 0)
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.luma_avg_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, 1, 1)
  gl_use_program(gl, renderer.luma_avg_program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.luma_down_texture.unwrap()),
  )
  gl_uniform1i(gl, js_get(to_js(renderer.luma_avg_uniforms), "uLumaDown"), 0)
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.luma_avg_uniforms), "uExposure"),
    exposure,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.luma_avg_uniforms), "uAutoExposure"),
    auto_exposure,
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
}

///|
fn ensure_aa_target(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.aa_framebuffer is Some(_) &&
    renderer.aa_width == width &&
    renderer.aa_height == height {
    return
  }
  let gl = renderer.gl
  if renderer.aa_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.aa_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  let (texture, framebuffer) = create_color_target(gl, width, height, false)
  renderer.aa_texture = Some(texture)
  renderer.aa_framebuffer = Some(framebuffer)
  renderer.aa_width = width
  renderer.aa_height = height
}

///|
fn present_scene(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  has_bloom : Bool,
  bloom_strength : Float,
  linear : Bool,
  lens~ : Bool = false,
  filtered~ : Bool = true,
  temporal~ : Bool = false,
) -> Unit raise {
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  let uniforms = if lens {
    renderer.present_lens_uniforms
  } else {
    renderer.present_uniforms
  }
  let auto_exposure : Float = from_js(js_get(environment, "autoExposure"))
  let has_auto_exposure = auto_exposure > 0.0001 && linear
  let grade_saturation : Float = from_js(js_get(environment, "gradeSaturation"))
  let grade_contrast : Float = from_js(js_get(environment, "gradeContrast"))
  let grade_vignette : Float = from_js(js_get(environment, "gradeVignette"))
  let grade_lift : Float = from_js(js_get(environment, "gradeLift"))
  let grade_gamma : Float = from_js(js_get(environment, "gradeGamma"))
  let grade_gain : Float = from_js(js_get(environment, "gradeGain"))
  let grade_tone : Float = from_js(js_get(environment, "gradeTone"))
  if has_auto_exposure {
    run_auto_exposure(renderer, plan, auto_exposure)
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if has_bloom {
    run_bloom(renderer, plan)
  }
  profile_mark(renderer, "bloom")
  // a still is accumulated from jittered samples and needs no edge filter: presenting
  // it through one would only blur the coverage the samples already got right; so is
  // a frame rebuilt from the history
  let run_aa = renderer.quality_aa > 0.5 && filtered && !temporal
  if run_aa {
    ensure_aa_target(renderer, width, height)
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      to_js(renderer.aa_framebuffer.unwrap()),
    )
  } else {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
  gl_viewport(gl, 0, 0, width, height)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_use_program(
    gl,
    if lens {
      renderer.present_lens_program
    } else {
      renderer.present_program
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAutoExposure"),
    if has_auto_exposure {
      1.0F
    } else {
      0.0F
    },
  )
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if temporal {
    // the frame as the history rebuilt it, at the size it is shown at
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.temporal_texture.unwrap()),
    )
  } else if renderer.scene_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uSceneColor"), 0)
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  if has_auto_exposure {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.luma_avg_texture.unwrap()),
    )
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uAoTexture"), 1)
  // the occlusion was applied to the diffuse albedo while the scene was shaded
  gl_uniform1f(gl, js_get(to_js(uniforms), "uAoStrength"), 0.0F)
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  if has_bloom {
    if renderer.bloom_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture"), 2)
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  if has_bloom {
    if renderer.bloom_level1_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture1"), 3)
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  if has_bloom {
    if renderer.bloom_level2_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBloomTexture2"), 4)
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uBloomStrength"),
    if has_bloom {
      bloom_strength
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uGradeSaturation"),
    grade_saturation,
  )
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeContrast"), grade_contrast)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeVignette"), grade_vignette)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeLift"), grade_lift)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeGamma"), grade_gamma)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeGain"), grade_gain)
  gl_uniform1f(gl, js_get(to_js(uniforms), "uGradeTone"), grade_tone)
  if lens {
    gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
    if renderer.lens_texture is Some(texture) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    gl_uniform1i(gl, js_get(to_js(uniforms), "uDofTexture"), 5)
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    if renderer.ssr_depth_texture is Some(depth) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
    }
    gl_uniform1i(gl, js_get(to_js(uniforms), "uDepth"), 6)
    gl_uniform2f(
      gl,
      js_get(to_js(uniforms), "uFull"),
      Float::from_int(width),
      Float::from_int(height),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(uniforms), "uLens"),
      js_float(environment, "aperture"),
      js_float(environment, "focus"),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(uniforms), "uFocal"),
      js_float(js_get(plan, "camera"), "focal"),
    )
  }
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  profile_mark(renderer, "present")
  if run_aa {
    // the frame is now a finished picture in the aa target; the filter reads it
    // through explicit lod 0 alone, since it returns early and searches in
    // divergent loops, where a derivative-fed lookup is undefined
    let (aa_program, aa_uniforms) = ensure_post_aa_program(renderer)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
    gl_viewport(gl, 0, 0, width, height)
    gl_use_program(gl, aa_program)
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.aa_texture.unwrap()),
    )
    gl_uniform1i(gl, js_get(to_js(aa_uniforms), "uSource"), 0)
    gl_uniform2f(
      gl,
      js_get(to_js(aa_uniforms), "uTexel"),
      1.0F / Float::from_int(width),
      1.0F / Float::from_int(height),
    )
    gl_bind_vao(gl, to_js(renderer.present_vao))
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    profile_mark(renderer, "postAA")
  }
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_use_program(gl, renderer.program)
}

///|
// a fence after each frame's last command; the fence of the frame before the
// previous one is polled without waiting, so a frame still on the GPU is seen
// before the next one is drawn rather than by blocking on it
fn gl_frame_mark(renderer : GlRenderer) -> Unit {
  renderer.frame_fences.push(gl_fence(renderer.gl))
  if renderer.frame_fences.length() > 2 {
    gl_delete_fence(renderer.gl, renderer.frame_fences[0])
    ignore(renderer.frame_fences.remove(0))
  }
}

///|
fn gl_frame_pending(renderer : GlRenderer) -> Bool {
  renderer.frame_fences.length() > 1 &&
  gl_fence_pending(renderer.gl, renderer.frame_fences[0])
}
