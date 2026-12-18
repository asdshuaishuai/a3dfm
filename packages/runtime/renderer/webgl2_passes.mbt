///|
fn gl_anisotropy_max(gl : Gl, extension : JsValue) -> Int32 {
  if js_is_null(extension) || js_is_undefined(extension) {
    1
  } else {
    gl_max_anisotropy(gl, extension)
  }
}

///|
fn set_gl_anisotropy(
  renderer : GlRenderer,
  texture : GlTexture,
  level : Int32,
) -> Unit {
  if js_is_null(renderer.anisotropy_extension) ||
    js_is_undefined(renderer.anisotropy_extension) ||
    level <= 1 {
    return
  }
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  gl_tex_max_anisotropy(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    renderer.anisotropy_extension,
    level,
  )
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn apply_gl_anisotropy(renderer : GlRenderer, level : Int32) -> Unit {
  renderer.anisotropy = level
  set_gl_anisotropy(renderer, renderer.white_texture, level)
  set_gl_anisotropy(renderer, renderer.flat_normal_texture, level)
  for index in 0..<renderer.custom_textures.length() {
    if renderer.custom_textures[index] is Some(texture) {
      set_gl_anisotropy(renderer, texture, level)
    }
  }
  let features : JsObject = from_js(js_get(to_js(renderer), "features"))
  js_set(features, "anisotropy", to_js(level))
}

///|
fn raw_vec3(value : JsValue) -> JsArray {
  let vector = js_vec3(value)
  js_array_from([vector.x, vector.y, vector.z])
}

///|
fn create_lamp_shadow_resources(gl : Gl) -> (GlTexture, GlFramebuffer) raise {
  let target = gl_const(gl, "TEXTURE_2D_ARRAY")
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, target, to_js(texture))
  gl_tex_image_3d_depth(
    gl,
    target,
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    LAMP_SHADOW_SIZE,
    LAMP_SHADOW_SIZE,
    @core.MAX_LAMPS,
    0,
    gl_const(gl, "DEPTH_COMPONENT"),
    gl_const(gl, "UNSIGNED_INT"),
  )
  for name in ["TEXTURE_MIN_FILTER", "TEXTURE_MAG_FILTER"] {
    gl_tex_parameteri(gl, target, gl_const(gl, name), gl_const(gl, "NEAREST"))
  }
  for name in ["TEXTURE_WRAP_S", "TEXTURE_WRAP_T"] {
    gl_tex_parameteri(
      gl,
      target,
      gl_const(gl, name),
      gl_const(gl, "CLAMP_TO_EDGE"),
    )
  }
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_layer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    to_js(texture),
    0,
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 lamp shadow framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  (texture, framebuffer)
}

///|
fn draw_shadow_casters(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  gl_enable(gl, gl_const(gl, "POLYGON_OFFSET_FILL"))
  gl_polygon_offset(gl, 2.0F, 4.0F)
  for caster in shadow_casters(groups) {
    let mesh = renderer_mesh(renderer, caster.1.first)
    if mesh.is_lines {
      continue
    }
    let instance = ensure_gl_instance(renderer, plan, caster.1)
    gl_uniform1i(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uBoneBase"),
      draw_bone_base(caster.1.first),
    )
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
  gl_disable(gl, gl_const(gl, "POLYGON_OFFSET_FILL"))
  gl_bind_vao(gl, js_null())
}

///|
fn render_lamp_shadow(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  lamp : Int32,
) -> Unit raise {
  let gl = renderer.gl
  profile_mark(renderer, "lampShadow")
  // the array is bound for the main pass: it must not stay on a unit while one of its layers is drawn into
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D_ARRAY"), js_null())
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.lamp_shadow_framebuffer),
  )
  gl_framebuffer_texture_layer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    to_js(renderer.lamp_shadow_texture),
    0,
    lamp,
  )
  gl_viewport(gl, 0, 0, LAMP_SHADOW_SIZE, LAMP_SHADOW_SIZE)
  gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
  gl_use_program(gl, renderer.shadow_program)
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
    false,
    lamp_view_projection(plan, lamp),
  )
  draw_shadow_casters(renderer, plan, groups)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  profile_mark(renderer, "lampShadowed")
}

///|
fn render_shadow(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  profile_mark(renderer, "shadow")
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.shadow_framebuffer),
  )
  gl_viewport(gl, 0, 0, renderer.shadow_size, renderer.shadow_size)
  gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
  gl_use_program(gl, renderer.shadow_program)
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
    false,
    light_vp,
  )
  draw_shadow_casters(renderer, plan, groups)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  profile_mark(renderer, "shadowed")
}

///|
fn draw_line_group(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
  mesh : GpuMesh,
  depth_write : Bool,
) -> Unit raise {
  let gl = renderer.gl
  let draw = group.first
  let opacity : Float = from_js(js_get(draw, "opacity"))
  let mode = js_string(draw, "opacityMode")
  if mode == "additive" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_depth_mask(gl, false)
  } else if opacity < 0.9999 && mode == "auto" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(
      gl,
      gl_const(gl, "SRC_ALPHA"),
      gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
    )
    gl_depth_mask(gl, false)
  } else {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, depth_write)
  }
  let (program, line_u) = ensure_line_program(renderer)
  let u = to_js(line_u)
  gl_use_program(gl, program)
  let camera = js_get(plan, "camera")
  let environment = js_get(plan, "environment")
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(js_int(plan, "width")),
    Float::from_int(js_int(plan, "height")),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform2f(gl, js_get(u, "uJitter"), renderer.jitter_x, renderer.jitter_y)
  gl_uniform4f(
    gl,
    js_get(u, "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0,
  )
  gl_uniform1f(gl, js_get(u, "uLineWidth"), js_float(draw, "lineWidth"))
  gl_uniform3fv(gl, js_get(u, "uBaseColor"), to_js(draw_base_color(draw, plan)))
  gl_uniform1f(gl, js_get(u, "uEmissive"), from_js(js_get(draw, "emissive")))
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uOpacity"), opacity)
  gl_uniform1i(gl, js_get(u, "uOpacityMode"), opacity_mode_code(mode))
  gl_uniform1f(
    gl,
    js_get(u, "uLinear"),
    if renderer.frame_linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(u, "uColoured"),
    if mesh.coloured {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(gl, js_get(u, "uSrgb"), colour_space_of(environment))
  let instance = ensure_gl_instance(renderer, plan, group)
  gl_bind_vao(gl, to_js(instance.vao))
  gl_draw_elements_instanced(
    gl,
    gl_const(gl, "TRIANGLES"),
    mesh.index_count,
    gl_const(gl, "UNSIGNED_INT"),
    0,
    instance.count,
  )
  gl_use_program(gl, renderer.program)
}

///|
fn draw_outline_width(draw : JsValue) -> Float {
  js_float(draw, "outlineWidth")
}

///|
// an outline only writes a depth-testable shell for a fully opaque draw; a
// blended or transmissive one needs the mask pass instead
fn draw_outline_solid(draw : JsValue) -> Bool {
  let mode = js_string(draw, "opacityMode")
  (
    mode == "opaque" ||
    mode == "cutout" ||
    (mode == "auto" && js_float(draw, "opacity") >= 0.9999)
  ) &&
  js_float(draw, "transmission") <= 0.0001
}

///|
fn draw_outline_masked(draw : JsValue) -> Bool {
  draw_outline_width(draw) > 0.0F && !draw_outline_solid(draw)
}

///|
fn draw_color_group(
  renderer : GlRenderer,
  plan : JsValue,
  group : DrawGroup,
  ssr : Float,
  uniforms~ : JsObject = renderer.uniforms,
  depth_write~ : Bool = true,
) -> Unit raise {
  let gl = renderer.gl
  let draw = group.first
  let mesh = renderer_mesh(renderer, draw)
  if mesh.is_lines {
    if !renderer.in_probe &&
      mesh.index_count > 0 &&
      js_same_object(to_js(uniforms), to_js(renderer.uniforms)) {
      draw_line_group(renderer, plan, group, mesh, depth_write)
    }
    return
  }
  let instance = ensure_gl_instance(renderer, plan, group)
  let outline_width = js_float(draw, "outlineWidth")
  if !renderer.in_probe && outline_width > 0.0F && mesh.index_count > 0 {
    let (outline_program, outline_uniforms) = ensure_outline_program(renderer)
    let main_program = renderer.program
    gl_use_program(gl, outline_program)
    let camera = js_get(plan, "camera")
    let environment = js_get(plan, "environment")
    gl_uniform3fv(
      gl,
      js_get(to_js(outline_uniforms), "uCameraPosition"),
      to_js(raw_vec3(js_get(camera, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(to_js(outline_uniforms), "uCameraTarget"),
      to_js(raw_vec3(js_get(camera, "target"))),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(outline_uniforms), "uViewport"),
      Float::from_int(js_int(plan, "width")),
      Float::from_int(js_int(plan, "height")),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(outline_uniforms), "uFocal"),
      js_float(camera, "focal"),
    )
    gl_uniform4f(
      gl,
      js_get(to_js(outline_uniforms), "uPattern"),
      0.0F,
      0.0F,
      Float::from_int(draw_bone_base(draw)),
      0.0F,
    )
    gl_uniform1f(
      gl,
      js_get(to_js(outline_uniforms), "uExposure"),
      js_float(environment, "exposure"),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(outline_uniforms), "uLinear"),
      if renderer.hdr {
        1.0F
      } else {
        0.0F
      },
    )
    let outline = linear_color(js_string(draw, "outlineColor"))
    gl_uniform4f(
      gl,
      js_get(to_js(outline_uniforms), "uOutline"),
      outline_width,
      from_js(js_array_get(to_js(outline), 0)),
      from_js(js_array_get(to_js(outline), 1)),
      from_js(js_array_get(to_js(outline), 2)),
    )
    gl_uniform2f(
      gl,
      js_get(to_js(outline_uniforms), "uOutlineViewport"),
      Float::from_int(js_int(plan, "width")),
      Float::from_int(js_int(plan, "height")),
    )
    let masked = draw_outline_masked(draw)
    gl_uniform1f(
      gl,
      js_get(to_js(outline_uniforms), "uOutlineMaskOn"),
      if masked {
        1.0F
      } else {
        0.0F
      },
    )
    gl_active_texture(gl, gl_const(gl, "TEXTURE19"))
    if masked && renderer.outline_mask_texture is Some(mask) {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(mask))
    } else {
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.white_texture),
      )
    }
    gl_enable(gl, gl_const(gl, "CULL_FACE"))
    gl_cull_face(gl, gl_const(gl, "FRONT"))
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, true)
    gl_bind_vao(gl, to_js(instance.vao))
    gl_draw_elements_instanced(
      gl,
      gl_const(gl, "TRIANGLES"),
      mesh.index_count,
      gl_const(gl, "UNSIGNED_INT"),
      0,
      instance.count,
    )
    gl_disable(gl, gl_const(gl, "CULL_FACE"))
    gl_use_program(gl, main_program)
  }
  gl_uniform1f(gl, js_get(to_js(uniforms), "uSsr"), ssr)
  let opacity : Float = from_js(js_get(draw, "opacity"))
  let mode = js_string(draw, "opacityMode")
  if mode == "additive" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(gl, gl_const(gl, "ONE"), gl_const(gl, "ONE"))
    gl_depth_mask(gl, false)
  } else if (opacity < 0.9999 || draw_is_shell(draw)) && mode == "auto" {
    gl_enable(gl, gl_const(gl, "BLEND"))
    gl_blend_func(
      gl,
      gl_const(gl, "SRC_ALPHA"),
      gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
    )
    gl_depth_mask(gl, false)
  } else {
    gl_disable(gl, gl_const(gl, "BLEND"))
    gl_depth_mask(gl, depth_write)
  }
  gl_uniform1f(gl, js_get(to_js(uniforms), "uOpacity"), opacity)
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uSpecular"),
    js_float(draw, "specular"),
  )
  gl_uniform1i(
    gl,
    js_get(to_js(uniforms), "uOpacityMode"),
    opacity_mode_code(js_string(draw, "opacityMode")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uTransmission"),
    from_js(js_get(draw, "transmission")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uIor"),
    from_js(js_get(draw, "ior")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAbsorption"),
    from_js(js_get(draw, "absorption")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uSky"),
    from_js(js_get(js_get(plan, "environment"), "skyStrength")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uShadowSoftness"),
    from_js(js_get(js_get(plan, "environment"), "shadowSoftness")) *
    renderer.quality_soft,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uSrgb"),
    colour_space_of(js_get(plan, "environment")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uBrdf"),
    brdf_model_of(js_get(plan, "environment")),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(uniforms), "uBaseColor"),
    to_js(draw_base_color(draw, plan)),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uMaterial"),
    metallic,
    roughness,
    emissive,
    clearcoat,
  )
  let texture_id = js_int(draw, "textureId")
  let normal_id = js_int(draw, "normalTextureId")
  let roughness_id = js_int(draw, "roughnessTextureId")
  let emissive_id = js_int(draw, "emissiveTextureId")
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uPattern"),
    Float::from_int(js_int(draw, "pattern")),
    js_float(draw, "patternScale"),
    Float::from_int(draw_bone_base(draw)),
    if renderer_mesh(renderer, draw).coloured {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uTextureFlags"),
    if texture_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if normal_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if roughness_id > 0 {
      1.0F
    } else {
      0.0F
    },
    if emissive_id > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  let uv_scale = js_vec2(js_get(draw, "uvScale"))
  let uv_offset = js_vec2(js_get(draw, "uvOffset"))
  gl_uniform4f(
    gl,
    js_get(to_js(uniforms), "uUvTransform"),
    uv_scale.x,
    uv_scale.y,
    uv_offset.x,
    uv_offset.y,
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uMetallicFlag"),
    if js_int(draw, "metallicTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_normal_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_roughness_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_emissive_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_metallic_texture(renderer, draw)),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uAoMapFlag"),
    if js_int(draw, "aoTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uHeightScale"),
    js_float(draw, "heightScale"),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uScatter"),
    js_float(draw, "scatter"),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uShading"),
    Float::from_int(js_int(draw, "shading")),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uToonSoftness"),
    js_float(draw, "toonSoftness"),
  )
  gl_uniform2f(
    gl,
    js_get(to_js(uniforms), "uAnisotropy"),
    js_float(draw, "anisotropy"),
    js_float(draw, "anisotropyRotation"),
  )
  gl_uniform2f(
    gl,
    js_get(to_js(uniforms), "uShell"),
    js_float(draw, "shellEdge"),
    js_float(draw, "shellRim"),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE11"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_ao_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE12"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_height_texture(renderer, draw)),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE18"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer_light_ramp_texture(renderer, draw)),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(uniforms), "uLightRampFlag"),
    if js_int(draw, "lightRampTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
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

///|
// the far surface of every transmissive volume, frame sized, on its own
fn ensure_back_depth(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.back_depth_framebuffer is Some(_) &&
    renderer.back_depth_width == width &&
    renderer.back_depth_height == height {
    return
  }
  let gl = renderer.gl
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE16"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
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
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error("WebGL2 far-depth framebuffer is incomplete: \{status}")
  }
  renderer.back_depth_texture = Some(texture)
  renderer.back_depth_framebuffer = Some(framebuffer)
  renderer.back_depth_width = width
  renderer.back_depth_height = height
}

///|
// the far surface of what the transmissive draws enclose: the depth pre-pass's own
// draw, with the greater compare over a buffer cleared to zero, so a pixel keeps the
// farthest face whatever the winding of the mesh
fn render_back_depth(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  from : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_back_depth(renderer, width, height)
  if renderer.back_depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
    gl_depth_mask(gl, true)
    gl_clear_depth(gl, 0.0F)
    gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
    gl_depth_func(gl, gl_const(gl, "GREATER"))
    gl_use_program(gl, renderer.shadow_program)
    gl_uniform_matrix4fv(
      gl,
      js_get(to_js(renderer.shadow_uniforms), "uLightVP"),
      false,
      camera_view_projection(plan),
    )
    for index in from..<groups.length() {
      if js_float(groups[index].first, "transmission") > 0.0001 {
        let mesh = renderer_mesh(renderer, groups[index].first)
        if mesh.is_lines {
          continue
        }
        let instance = ensure_gl_instance(renderer, plan, groups[index])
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
    gl_depth_func(gl, gl_const(gl, "LEQUAL"))
    gl_clear_depth(gl, 1.0F)
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
// unit 16 carries the transmissive volumes' far surface, the scene's own depth until there is one
fn bind_back_depth(renderer : GlRenderer) -> Unit {
  let gl = renderer.gl
  gl_active_texture(gl, gl_const(gl, "TEXTURE16"))
  if renderer.back_depth_texture is Some(back) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(back))
  } else if renderer.depth_texture is Some(depth) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
}

///|
fn ensure_outline_mask(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.outline_mask_texture is Some(_) &&
    renderer.outline_mask_framebuffer is Some(_) &&
    renderer.outline_mask_width == width &&
    renderer.outline_mask_height == height {
    return
  }
  let gl = renderer.gl
  if renderer.outline_mask_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.outline_mask_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE19"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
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
  let framebuffer = gl_create_framebuffer(gl)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_framebuffer_texture_2d(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "TEXTURE_2D"),
    to_js(texture),
    0,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "NONE")]))
  gl_read_buffer(gl, gl_const(gl, "NONE"))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 outline mask framebuffer is incomplete: \{status}",
    )
  }
  renderer.outline_mask_texture = Some(texture)
  renderer.outline_mask_framebuffer = Some(framebuffer)
  renderer.outline_mask_width = width
  renderer.outline_mask_height = height
}

///|
fn render_outline_mask(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  width : Int32,
  height : Int32,
) -> Unit raise {
  let mut any = false
  for group in groups {
    if draw_outline_masked(group.first) &&
      !renderer_mesh(renderer, group.first).is_lines {
      any = true
    }
  }
  if !any || renderer.in_probe {
    return
  }
  ensure_outline_mask(renderer, width, height)
  let gl = renderer.gl
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.outline_mask_framebuffer.unwrap()),
  )
  gl_viewport(gl, 0, 0, width, height)
  gl_depth_mask(gl, true)
  gl_clear(gl, gl_const(gl, "DEPTH_BUFFER_BIT"))
  let (program, uniforms) = ensure_outline_mask_program(renderer)
  gl_use_program(gl, program)
  let camera = js_get(plan, "camera")
  gl_uniform3fv(
    gl,
    js_get(to_js(uniforms), "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(uniforms), "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(to_js(uniforms), "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(to_js(uniforms), "uFocal"), js_float(camera, "focal"))
  gl_uniform2f(gl, js_get(to_js(uniforms), "uJitter"), 0.0F, 0.0F)
  gl_uniform4f(gl, js_get(to_js(uniforms), "uLens"), 0.0F, 0.0F, 1.0F, 0.0F)
  for group in groups {
    if !draw_outline_masked(group.first) {
      continue
    }
    let mesh = renderer_mesh(renderer, group.first)
    if mesh.is_lines {
      continue
    }
    gl_uniform4f(
      gl,
      js_get(to_js(uniforms), "uPattern"),
      0.0F,
      0.0F,
      Float::from_int(draw_bone_base(group.first)),
      0.0F,
    )
    let instance = ensure_gl_instance(renderer, plan, group)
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
  gl_bind_vao(gl, js_null())
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
}

///|
fn render_depth_prepass(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_overlay_resources(renderer, width, height)
  if renderer.ssr_depth_framebuffer is Some(framebuffer) {
    let gl = renderer.gl
    gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
    gl_viewport(gl, 0, 0, width, height)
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
      let mesh = renderer_mesh(renderer, groups[index].first)
      if mesh.is_lines {
        continue
      }
      let instance = ensure_gl_instance(renderer, plan, groups[index])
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
    gl_bind_vao(gl, js_null())
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  }
}

///|
fn render_overlay(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
) -> Unit raise {
  ensure_overlay_resources(renderer, width, height)
  if renderer.overlay_framebuffer is Some(overlay) {
    let gl = renderer.gl
    if renderer.scene_framebuffer is Some(source) {
      gl_bind_framebuffer(gl, gl_const(gl, "READ_FRAMEBUFFER"), to_js(source))
      gl_bind_framebuffer(gl, gl_const(gl, "DRAW_FRAMEBUFFER"), to_js(overlay))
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
    if renderer.depth_framebuffer is Some(source) {
      gl_bind_framebuffer(gl, gl_const(gl, "READ_FRAMEBUFFER"), to_js(source))
      gl_bind_framebuffer(gl, gl_const(gl, "DRAW_FRAMEBUFFER"), to_js(overlay))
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
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(overlay))
    gl_viewport(gl, 0, 0, width, height)
    gl_use_program(gl, renderer.program)
    gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.shadow_texture),
    )
    if renderer.scene_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    for index in opaque_count..<groups.length() {
      draw_color_group(renderer, plan, groups[index], 0.0F)
    }
    gl_bind_framebuffer(
      gl,
      gl_const(gl, "FRAMEBUFFER"),
      renderer.msaa_framebuffer,
    )
  }
}

///|
fn profile_report(renderer : GlRenderer) -> JsArray {
  let names : Array[String] = []
  let totals : Array[Float] = []
  let counts : Array[Int32] = []
  for index in 1..<renderer.profile_marks.length() {
    let label = renderer.profile_marks[index]
    if label == "start" {
      continue
    }
    let spent = renderer.profile_times[index] -
      renderer.profile_times[index - 1]
    let mut found = -1
    for slot in 0..<names.length() {
      if names[slot] == label {
        found = slot
      }
    }
    if found < 0 {
      names.push(label)
      totals.push(0.0F)
      counts.push(0)
      found = names.length() - 1
    }
    totals[found] = totals[found] + spent
    counts[found] = counts[found] + 1
  }
  renderer.profile_marks.clear()
  renderer.profile_times.clear()
  let passes : Array[JsObject] = []
  for slot in 0..<names.length() {
    let entry = js_object_new()
    js_set(entry, "name", to_js(names[slot]))
    js_set(entry, "ms", to_js(totals[slot] / Float::from_int(counts[slot])))
    passes.push(entry)
  }
  js_array_from(passes)
}

///|
fn frame_texture_gl(renderer : GlRenderer, texture : JsValue) -> GlTexture {
  let gl = renderer.gl
  let key : String = from_js(js_get(texture, "key"))
  let width : Int32 = from_js(js_get(texture, "width"))
  let height : Int32 = from_js(js_get(texture, "height"))
  let depth : Int32 = from_js(js_get(texture, "depth"))
  let format : String = from_js(js_get(texture, "format"))
  let pixels : JsUint8Array = from_js(js_get(texture, "pixels"))
  let shape = (width << 20) | (height << 10) | depth
  let (internal, channels) = if format == "r8" {
    (gl_const(gl, "R8"), gl_const(gl, "RED"))
  } else {
    (gl_const(gl, "RGBA8"), gl_const(gl, "RGBA"))
  }
  let repeat = js_string_or(js_get(texture, "wrap"), "clamp") == "repeat"
  let fixed = !(js_is_undefined(js_get(texture, "static")) ||
    js_is_null(js_get(texture, "static"))) &&
    from_js(js_get(texture, "static"))
  let addressing = if repeat {
    gl_const(gl, "REPEAT")
  } else {
    gl_const(gl, "CLAMP_TO_EDGE")
  }
  let target = gl_const(gl, "TEXTURE_3D")
  let bytes = gl_const(gl, "UNSIGNED_BYTE")
  let mut found = -1
  for index in 0..<renderer.frame_keys.length() {
    if renderer.frame_keys[index] == key {
      found = index
    }
  }
  let allocate = fn(texture : GlTexture) -> Unit {
    if depth == 1 {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
      gl_tex_image_2d_rgba(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        0,
        internal,
        width,
        height,
        0,
        channels,
        bytes,
        pixels,
      )
    } else {
      gl_bind_texture(gl, target, to_js(texture))
      gl_tex_image_3d(
        gl, target, 0, internal, width, height, depth, 0, channels, bytes, pixels,
      )
    }
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE3"))
  if found < 0 {
    let handle = gl_create_texture(gl)
    allocate(handle)
    let wrap_target = if depth == 1 {
      gl_const(gl, "TEXTURE_2D")
    } else {
      target
    }
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_MIN_FILTER"),
      gl_const(gl, "LINEAR"),
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_MAG_FILTER"),
      gl_const(gl, "LINEAR"),
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_WRAP_S"),
      addressing,
    )
    gl_tex_parameteri(
      gl,
      wrap_target,
      gl_const(gl, "TEXTURE_WRAP_T"),
      addressing,
    )
    if depth > 1 {
      gl_tex_parameteri(gl, target, gl_const(gl, "TEXTURE_WRAP_R"), addressing)
    }
    renderer.frame_keys.push(key)
    renderer.frame_textures.push(handle)
    renderer.frame_shapes.push(shape)
    handle
  } else {
    let handle = renderer.frame_textures[found]
    if renderer.frame_shapes[found] != shape {
      allocate(handle)
      renderer.frame_shapes[found] = shape
    } else if fixed {
      let keep = handle
      ignore(keep)
    } else if depth == 1 {
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(handle))
      gl_tex_image_2d_rgba(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        0,
        internal,
        width,
        height,
        0,
        channels,
        bytes,
        pixels,
      )
    } else {
      gl_bind_texture(gl, target, to_js(handle))
      gl_tex_sub_image_3d(
        gl, target, 0, 0, 0, 0, width, height, depth, channels, bytes, pixels,
      )
    }
    handle
  }
}

///|
fn render_gl_sky_bg(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  sky_bg : Float,
  star_field : Float,
  linear : Bool,
) -> Unit {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let u = to_js(renderer.sky_bg_uniforms)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, false)
  gl_use_program(gl, renderer.sky_bg_program)
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform3fv(
    gl,
    js_get(u, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(u, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightColor"),
    to_js(linear_color(js_string(light, "color"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uSkyBackground"), sky_bg)
  gl_uniform1f(gl, js_get(u, "uStarField"), star_field)
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uLinear"), if linear { 1.0F } else { 0.0F })
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_depth_mask(gl, true)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|
// the direction the probe's face `face` looks in: along the axes of an
// orthonormal basis that has no axis upright (the shader's constants,
// SPACE_TIME_PROBE)
fn probe_axis(face : Int32) -> (Float, Float, Float) {
  let a = 0.57735026919F
  let b = 0.70710678118F
  let c = 0.40824829046F
  match face {
    0 => (a, a, a)
    1 => (-a, -a, -a)
    2 => (b, -b, 0.0F)
    3 => (-b, b, 0.0F)
    4 => (c, c, -2.0F * c)
    _ => (-c, -c, 2.0F * c)
  }
}

///|
// one side of a probe face: three quarters of the frame's height, from 96 to
// 384, in steps of 32. The lens near the shadow shows twice as much direction
// in a pixel as the frame does, so a texel of the probe may be about twice as
// wide as a pixel and the image it gives is no coarser than the frame
fn probe_face_size(height : Int32, structure~ : Bool = true) -> Int32 {
  // a structure's lens shows twice as much direction in a pixel as the frame does, so its
  // probe is three quarters of the frame's height; the indirect light goes through a table
  // of sixteen by thirty-two directions and needs a quarter
  let share = if structure { 3 } else { 1 }
  let size = height * share / 4 / 32 * 32
  if size < 96 {
    96
  } else if size > 384 {
    384
  } else {
    size
  }
}

///|
// the probe's atlas: three faces by two of `face` to a side in a float colour
// texture, with a depth of its own
fn ensure_probe_resources(renderer : GlRenderer, face : Int32) -> Unit raise {
  if renderer.probe_framebuffer is Some(_) && renderer.probe_face == face {
    return
  }
  let gl = renderer.gl
  let width = face * 3
  let height = face * 2
  let texture = gl_create_texture(gl)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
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
  let depth = gl_create_renderbuffer(gl)
  gl_bind_renderbuffer(gl, gl_const(gl, "RENDERBUFFER"), depth)
  gl_renderbuffer_storage_multisample(
    gl,
    gl_const(gl, "RENDERBUFFER"),
    0,
    gl_const(gl, "DEPTH_COMPONENT24"),
    width,
    height,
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
  gl_framebuffer_renderbuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    gl_const(gl, "DEPTH_ATTACHMENT"),
    gl_const(gl, "RENDERBUFFER"),
    depth,
  )
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 scene probe framebuffer is incomplete: \{status}",
    )
  }
  renderer.probe_texture = Some(texture)
  renderer.probe_framebuffer = Some(framebuffer)
  renderer.probe_face = face
  renderer.probe_key = ""
}

///|
// where the scene probe stands: at the structure's centre where there is one, else where
// scene_probe_centre puts it
fn probe_position(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> Vec3F {
  let structure = js_get(plan, "spaceTime")
  if !js_is_null(structure) && !js_is_undefined(structure) {
    return js_vec3(js_get(structure, "position"))
  }
  let shapes = renderer.gpu_meshes
  let meshes = renderer.custom_meshes
  scene_probe_centre(plan, groups, opaque_count, fn(
    shape : Int32,
    mesh_id : Int32,
  ) -> (Float, Float, Float) {
    draw_half_extents(
      fn(code : Int32) -> (Float, Float, Float) { shapes[code].half },
      fn(id : Int32) -> (Float, Float, Float) {
        match meshes[id] {
          Some(mesh) => mesh.half
          None => (1.0F, 1.0F, 1.0F)
        }
      },
      shape,
      mesh_id,
    )
  })
}

///|
// the scene probe: the opaque scene drawn from the structure's centre into
// six faces of one atlas, by the main program with the camera put at the
// centre, turned to a face and given a focal length of one. The lens is taken
// to sit where the structure is, so what surrounds it is what a bent ray
// leaves toward; a probe from the camera would move the lens to the eye and
// repeat whatever stands in front of the structure beside its own outline.
// Not drawn again while the scene, the centre and the frame are the ones it
// was drawn for. It holds what stands in each direction, lit the same way and
// with the same exposure, without the frame's own passes that read the frame
// (the occlusion, the reflection, the lens)
fn render_gl_probe(
  renderer : GlRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
  width : Int32,
  height : Int32,
  face : Int32,
  ao_strength : Float,
  linear~ : Bool = true,
) -> Bool raise {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let position = probe_position(renderer, plan, groups, opaque_count)
  let snapshot = js_string(plan, "snapshotHashHex")
  let install = js_string(plan, "installHashHex")
  let key = "\{snapshot}|\{install}|\{position.x},\{position.y},\{position.z}|" +
    "\{face}|\{renderer.anisotropy}"
  // on a stride of one the six faces are one probe, drawn again when what it was drawn for
  // moved; on a round only the faces whose turn this tick is, each clearing its own square
  let round = renderer.probe_schedule.stride > 1
  let tick = js_int(plan, "tick")
  let base = "\{install}|\{face}|\{renderer.anisotropy}"
  let due : Array[Int32] = []
  if round {
    for face_index in 0..<PROBE_FACES {
      if probe_face_due(
          renderer.probe_schedule,
          face_index,
          tick,
          snapshot,
          base,
        ) {
        due.push(face_index)
      }
    }
  } else if renderer.probe_key != key {
    for face_index in 0..<PROBE_FACES {
      due.push(face_index)
    }
  }
  if due.length() == 0 {
    return false
  }
  ensure_probe_resources(renderer, face)
  // the probe is drawn by the frame's program, which may read the table: until this frame's
  // table is made the unit holds a transparent texel, so the table covers no direction
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.blank_texture))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  let framebuffer = renderer.probe_framebuffer.unwrap()
  let uniforms = to_js(renderer.uniforms)
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  gl_viewport(gl, 0, 0, face * 3, face * 2)
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
  if !round {
    gl_clear(
      gl,
      gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
    )
  }
  gl_use_program(gl, renderer.program)
  // the unit the structure pass reads the probe on holds nothing of the probe
  // while the probe is drawn into
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  gl_uniform1f(gl, js_get(uniforms, "uAoStrength"), 0.0F)
  gl_uniform2f(gl, js_get(uniforms, "uJitter"), 0.0F, 0.0F)
  // the probe holds linear radiance with the exposure on it whatever path the frame takes:
  // the indirect light's table divides the exposure out again
  gl_uniform1f(gl, js_get(uniforms, "uLinear"), 1.0F)
  // the lens is off but its focus is not zero: the vertex shader divides by it
  gl_uniform4f(gl, js_get(uniforms, "uLens"), 0.0F, 0.0F, 1.0F, 0.0F)
  gl_uniform2f(
    gl,
    js_get(uniforms, "uViewport"),
    Float::from_int(face),
    Float::from_int(face),
  )
  gl_uniform1f(gl, js_get(uniforms, "uFocal"), 1.0F)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCameraPosition"),
    to_js(js_array_from([position.x, position.y, position.z])),
  )
  renderer.in_probe = true
  for face_index in due {
    if round {
      // only this face's square of the atlas is cleared; the other five stay
      gl_enable(gl, gl_const(gl, "SCISSOR_TEST"))
      gl_scissor(
        gl,
        face_index % 3 * face,
        (1 - face_index / 3) * face,
        face,
        face,
      )
      gl_clear(
        gl,
        gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
      )
      gl_disable(gl, gl_const(gl, "SCISSOR_TEST"))
    }
    let (x, y, z) = probe_axis(face_index)
    gl_uniform3fv(
      gl,
      js_get(uniforms, "uCameraTarget"),
      to_js(js_array_from([position.x + x, position.y + y, position.z + z])),
    )
    gl_viewport(
      gl,
      face_index % 3 * face,
      (1 - face_index / 3) * face,
      face,
      face,
    )
    for index in 0..<opaque_count {
      draw_color_group(renderer, plan, groups[index], 0.0F)
    }
  }
  renderer.in_probe = false
  // what the frame holds is put back for the passes that follow: the frame's
  // own clear colour and its camera
  gl_clear_color(
    gl,
    renderer.linear_clear[0],
    renderer.linear_clear[1],
    renderer.linear_clear[2],
    1.0F,
  )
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
  gl_uniform1f(gl, js_get(uniforms, "uAoStrength"), ao_strength)
  gl_uniform1f(
    gl,
    js_get(uniforms, "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uJitter"),
    renderer.jitter_x,
    renderer.jitter_y,
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0F,
  )
  if round {
    for face_index in due {
      probe_face_drawn(
        renderer.probe_schedule,
        face_index,
        tick,
        snapshot,
        base,
      )
    }
    renderer.probe_key = probe_round_key(renderer.probe_schedule)
  } else {
    renderer.probe_key = key
  }
  true
}

///|
// the structure's centre, radius and extent come from `plan.spaceTime`; the
// matter's axis, edges, temperature, brightness, time, loop and turbulence from
// `plan.celestial`, or nothing when the structure is a bare lens
fn render_gl_space_time(
  renderer : GlRenderer,
  plan : JsValue,
  width : Int32,
  height : Int32,
  sky_bg : Float,
  star_field : Float,
  linear : Bool,
  probe : Bool,
) -> Unit {
  let gl = renderer.gl
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let structure = js_get(plan, "spaceTime")
  let matter = js_get(plan, "celestial")
  let has_matter = !js_is_null(matter) && !js_is_undefined(matter)
  let u = to_js(renderer.space_time_uniforms)
  let matter_float = fn(name : String, fallback : Float) -> Float {
    if has_matter {
      js_float(matter, name)
    } else {
      fallback
    }
  }
  // the scene's opaque geometry is already there: the structure stays behind what stands nearer than it does and covers what stands farther
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, false)
  gl_use_program(gl, renderer.space_time_program)
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform2f(
    gl,
    js_get(u, "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(gl, js_get(u, "uFocal"), js_float(camera, "focal"))
  gl_uniform3fv(
    gl,
    js_get(u, "uStructureCentre"),
    to_js(raw_vec3(js_get(structure, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uStructureRadius"), js_float(structure, "radius"))
  let axis = if has_matter {
    js_vec3(js_get(matter, "axis"))
  } else {
    Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
  }
  let axis_words : Array[Float] = [axis.x, axis.y, axis.z]
  gl_uniform3fv(gl, js_get(u, "uMatterAxis"), to_js(js_array_from(axis_words)))
  gl_uniform4f(
    gl,
    js_get(u, "uDisk"),
    matter_float("inner", 1.0F),
    matter_float("outer", 0.0F),
    if has_matter {
      Float::from_int(js_int(matter, "temperature"))
    } else {
      0.0F
    },
    matter_float("brightness", 0.0F),
  )
  gl_uniform4f(
    gl,
    js_get(u, "uField"),
    matter_float("time", 0.0F),
    matter_float("loop", 0.0F),
    matter_float("turbulence", 0.0F),
    js_float(structure, "extent"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(u, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightColor"),
    to_js(linear_color(js_string(light, "color"))),
  )
  gl_uniform3fv(
    gl,
    js_get(u, "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  gl_uniform1f(gl, js_get(u, "uSkyBackground"), sky_bg)
  gl_uniform1f(gl, js_get(u, "uStarField"), star_field)
  gl_uniform1f(gl, js_get(u, "uExposure"), js_float(environment, "exposure"))
  gl_uniform1f(gl, js_get(u, "uLinear"), if linear { 1.0F } else { 0.0F })
  // the scene probe on a unit nothing else uses while the structure is drawn
  gl_uniform1i(gl, js_get(u, "uProbe"), GL_UNIT_PROBE)
  gl_active_texture(gl, gl_const(gl, "TEXTURE15"))
  if probe && renderer.probe_texture is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    gl_uniform1f(gl, js_get(u, "uProbeOn"), 1.0F)
    gl_uniform1f(
      gl,
      js_get(u, "uProbeTexel"),
      0.5F / Float::from_int(renderer.probe_face),
    )
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
    gl_uniform1f(gl, js_get(u, "uProbeOn"), 0.0F)
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_depth_mask(gl, true)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
}

///|

///|
// the second target of the half resolution volume's filter, made again with every size
fn ensure_volume_filter_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.volume_filter_framebuffer is Some(_) &&
    renderer.volume_half_width == width &&
    renderer.volume_half_height == height {
    return
  }
  let gl = renderer.gl
  if renderer.volume_filter_texture is Some(texture) {
    gl_delete_texture(gl, texture)
  }
  if renderer.volume_filter_framebuffer is Some(framebuffer) {
    gl_delete_framebuffer(gl, framebuffer)
  }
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
  gl_draw_buffers(gl, js_array_from([gl_const(gl, "COLOR_ATTACHMENT0")]))
  let status = gl_check_framebuffer_status(gl, gl_const(gl, "FRAMEBUFFER"))
  if status != gl_const(gl, "FRAMEBUFFER_COMPLETE") {
    raise bridge_error(
      "WebGL2 half-res volume filter framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.volume_filter_texture = Some(texture)
  renderer.volume_filter_framebuffer = Some(framebuffer)
}

///|
// the half resolution volume through the filter twice: into the second target,
// then back into its own, from where the upsampling reads it
fn run_volume_denoise(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
  half : GlTexture,
) -> Unit raise {
  ensure_volume_filter_resources(renderer, width, height)
  let gl = renderer.gl
  gl_use_program(gl, renderer.volume_denoise_program)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  let uniforms = to_js(renderer.volume_denoise_uniforms)
  gl_uniform1i(gl, js_get(uniforms, "uSource"), 0)
  gl_uniform2f(
    gl,
    js_get(uniforms, "uHalf"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(half))
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.volume_filter_framebuffer.unwrap()),
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.volume_filter_texture.unwrap()),
  )
  gl_bind_framebuffer(
    gl,
    gl_const(gl, "FRAMEBUFFER"),
    to_js(renderer.volume_half_framebuffer.unwrap()),
  )
  gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
}

///|
fn ensure_volume_half_resources(
  renderer : GlRenderer,
  width : Int32,
  height : Int32,
) -> Unit raise {
  if renderer.volume_half_framebuffer is Some(_) &&
    renderer.volume_half_width == width &&
    renderer.volume_half_height == height {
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
      "WebGL2 half-res volume framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.volume_half_texture = Some(texture)
  renderer.volume_half_framebuffer = Some(framebuffer)
  renderer.volume_half_width = width
  renderer.volume_half_height = height
}

///|
// what the volume program reads for the whole frame; a second volume program
// is given the same before its first draw of a frame
fn volume_globals(
  gl : Gl,
  renderer : GlRenderer,
  plan : JsValue,
  environment : JsValue,
  camera : JsValue,
  uniforms : JsValue,
  width : Int32,
  height : Int32,
) -> Unit {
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
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightColor"),
    to_js(linear_color(js_string(js_get(plan, "light"), "color"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExposure"),
    js_float(environment, "exposure"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uLinear"),
    if renderer.hdr {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1i(gl, js_get(uniforms, "uSceneDepth"), 0)
  gl_uniform1i(gl, js_get(uniforms, "uDensity"), 1)
  gl_uniform1i(gl, js_get(uniforms, "uColour"), 2)
  gl_uniform1i(gl, js_get(uniforms, "uNoise"), 4)
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uLightPosition"),
    to_js(raw_vec3(js_get(js_get(plan, "light"), "position"))),
  )
  gl_uniform2f(
    gl,
    js_get(uniforms, "uHaze"),
    js_float(environment, "haze"),
    js_float(environment, "hazeDistance"),
  )
}

///|
// a specialised volume program, compiled the first time a field that needs
// its switches is drawn (1 the normal shading, 2 the geometry shadow a field
// receives, 4 the field's own shadow)
fn ensure_volume_variant(
  renderer : GlRenderer,
  flags : Int32,
) -> (GlProgram, JsObject) raise {
  for built in renderer.volume_variants {
    if built.flags == flags {
      return (built.program, built.uniforms)
    }
  }
  let gl = renderer.gl
  let program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    volume_fragment_source(flags),
  )
  let uniforms = uniform_map(gl, program, volume_uniform_names(flags))
  renderer.volume_variants.push({ flags, program, uniforms, })
  (program, uniforms)
}

///|
// what one field brings to a volume program: its three textures and the
// uniforms that describe it. flags says which specialised program is current
fn volume_field_state(
  renderer : GlRenderer,
  field : JsValue,
  uniforms : JsValue,
  flags : Int32,
) -> Unit {
  let gl = renderer.gl
  let noise = js_string(field, "source") == "noise"
  let density = if noise {
    frame_texture_gl(renderer, js_get(field, "noise"))
  } else {
    frame_texture_gl(renderer, js_get(field, "density"))
  }
  let colour = if noise {
    density
  } else {
    frame_texture_gl(renderer, js_get(field, "colour"))
  }
  let noise_texture = density
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  if renderer.depth_texture is Some(depth_map) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(density))
  gl_active_texture(gl, gl_const(gl, "TEXTURE2"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(colour))
  gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_3D"), to_js(noise_texture))
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uCentre"),
    to_js(raw_vec3(js_get(field, "centre"))),
  )
  gl_uniform3fv(
    gl,
    js_get(uniforms, "uHalfExtent"),
    to_js(raw_vec3(js_get(field, "halfExtent"))),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uMaxDensity"),
    js_float(field, "maxDensity"),
  )
  gl_uniform1f(
    gl,
    js_get(uniforms, "uExtinction"),
    js_float(field, "extinction"),
  )
  gl_uniform1f(gl, js_get(uniforms, "uEmission"), js_float(field, "emission"))
  gl_uniform1f(
    gl,
    js_get(uniforms, "uAnisotropy"),
    js_float(field, "anisotropy"),
  )
  gl_uniform1i(gl, js_get(uniforms, "uLightSteps"), js_int(field, "lightSteps"))
  gl_uniform1f(gl, js_get(uniforms, "uEdgeFade"), js_float(field, "edgeFade"))
  if (flags & 1) != 0 {
    gl_uniform4f(
      gl,
      js_get(uniforms, "uNormal"),
      js_float(field, "normalShading"),
      js_float(field, "rim"),
      Float::from_int(js_int(field, "resolution")),
      0.0F,
    )
  }
  let noise_offset = js_vec2(js_get(field, "offset"))
  let noise_colour = linear_color(js_string(field, "color"))
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseA"),
    js_float(field, "octaves"),
    js_float(field, "frequency"),
    js_float(field, "coverage"),
    js_float(field, "densityScale"),
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseB"),
    js_float(field, "detail"),
    js_float(field, "warp"),
    js_float(field, "baseFeather"),
    if noise {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseC"),
    noise_offset.x,
    noise_offset.y,
    from_js(js_array_get(to_js(noise_colour), 0)),
    from_js(js_array_get(to_js(noise_colour), 1)),
  )
  gl_uniform4f(
    gl,
    js_get(uniforms, "uNoiseD"),
    from_js(js_array_get(to_js(noise_colour), 2)),
    js_float(field, "scatterOctaves"),
    js_float(field, "powder"),
    js_float(field, "ambientGradient"),
  )
}

///|
// the key light's transmittance through the fields that cast, a square the
// size of a quarter of the shadow map's side, made the first time a field casts
fn ensure_field_shadow_target(renderer : GlRenderer) -> Unit raise {
  if renderer.field_shadow_framebuffer is Some(_) {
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
    FIELD_SHADOW_SIZE,
    FIELD_SHADOW_SIZE,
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
      "WebGL2 field shadow framebuffer is incomplete: \{status}",
    )
  }
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  renderer.field_shadow_texture = Some(texture)
  renderer.field_shadow_framebuffer = Some(framebuffer)
}

///|
// what the fields that cast keep of the key light on its way to the scene: for
// each of them a texel is a line along the light's axis through a frame with
// the shadow map's sides and the casting fields' own depth, and what the field
// takes out along it is integrated; the fields multiply into one map, cleared
// to one
fn render_field_shadow(renderer : GlRenderer, plan : JsValue) -> Unit raise {
  ensure_field_shadow_target(renderer)
  let gl = renderer.gl
  if renderer.field_shadow_framebuffer is Some(framebuffer) {
    gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(framebuffer))
  }
  gl_viewport(gl, 0, 0, FIELD_SHADOW_SIZE, FIELD_SHADOW_SIZE)
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, false)
  gl_clear_color(gl, 1.0F, 1.0F, 1.0F, 1.0F)
  gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(gl, gl_const(gl, "DST_COLOR"), gl_const(gl, "ZERO"))
  let (program, uniform_map) = ensure_volume_variant(renderer, 4)
  gl_use_program(gl, program)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  let uniforms = to_js(uniform_map)
  let size = Float::from_int(FIELD_SHADOW_SIZE)
  gl_uniform2f(gl, js_get(uniforms, "uViewport"), size, size)
  gl_uniform_matrix4fv(
    gl,
    js_get(uniforms, "uInvLightVP"),
    false,
    js_f32_array(invert4(field_shadow_view_projection_words(plan))),
  )
  gl_uniform1i(gl, js_get(uniforms, "uSceneDepth"), 0)
  gl_uniform1i(gl, js_get(uniforms, "uDensity"), 1)
  gl_uniform1i(gl, js_get(uniforms, "uColour"), 2)
  gl_uniform1i(gl, js_get(uniforms, "uNoise"), 4)
  let scatters = js_get(plan, "scatters")
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    if js_float(field, "castShadow") <= 0.0001F {
      continue
    }
    volume_field_state(renderer, field, uniforms, 4)
    gl_uniform4f(
      gl,
      js_get(uniforms, "uCastShadow"),
      js_float(field, "castShadow"),
      0.0F,
      0.0F,
      0.0F,
    )
    gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
  }
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), js_null())
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn render_volumes(
  renderer : GlRenderer,
  plan : JsValue,
  target_fbo : JsValue,
  width : Int32,
  height : Int32,
) -> Unit raise {
  let gl = renderer.gl
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  gl_use_program(gl, renderer.volume_program)
  gl_bind_vao(gl, to_js(renderer.present_vao))
  gl_disable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, false)
  gl_enable(gl, gl_const(gl, "BLEND"))
  gl_blend_func(
    gl,
    gl_const(gl, "SRC_ALPHA"),
    gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
  )
  volume_globals(
    gl,
    renderer,
    plan,
    environment,
    camera,
    to_js(renderer.volume_uniforms),
    width,
    height,
  )
  // a field that uses the normal shading is drawn by its own program, compiled
  // the first time one is drawn: the default program holds none of that code
  let mut uniforms = to_js(renderer.volume_uniforms)
  let mut program = renderer.volume_program
  let mut flags_now = 0
  let mut shadow_bound = false
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let noise = js_string(field, "source") == "noise"
    // 1 the normal shading, 2 the geometry shadow a field receives
    let flags = (if js_float(field, "normalShading") > 0.0F ||
        js_float(field, "rim") > 0.0F {
        1
      } else {
        0
      }) |
      (if js_float(field, "receiveShadow") > 0.0F { 2 } else { 0 })
    if flags != flags_now {
      flags_now = flags
      if flags == 0 {
        program = renderer.volume_program
        uniforms = to_js(renderer.volume_uniforms)
        gl_use_program(gl, program)
      } else {
        let (variant_program, variant_uniforms) = ensure_volume_variant(
          renderer, flags,
        )
        program = variant_program
        uniforms = to_js(variant_uniforms)
        gl_use_program(gl, program)
        volume_globals(
          gl, renderer, plan, environment, camera, uniforms, width, height,
        )
        if (flags & 2) != 0 {
          // the light's matrix is the frame's; the depth map is on unit 5
          gl_uniform_matrix4fv(
            gl,
            js_get(uniforms, "uLightVP"),
            false,
            light_view_projection(plan),
          )
          gl_uniform1i(gl, js_get(uniforms, "uShadowMap"), 5)
        }
      }
    }
    if (flags & 2) != 0 {
      // the key light's depth map, for this field's samples to look up
      gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.shadow_texture),
      )
      shadow_bound = true
      gl_active_texture(gl, gl_const(gl, "TEXTURE4"))
      gl_uniform4f(
        gl,
        js_get(uniforms, "uVolumeShadow"),
        js_float(field, "receiveShadow"),
        0.0F,
        0.0F,
        0.0F,
      )
    }
    volume_field_state(renderer, field, uniforms, flags)
    let scaled = noise && renderer.volume_resolution < 0.999F
    if scaled {
      let vw = scaled_volume_size(width, renderer.volume_resolution)
      let vh = scaled_volume_size(height, renderer.volume_resolution)
      ensure_volume_half_resources(renderer, vw, vh)
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      if renderer.depth_texture is Some(depth_map) {
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
      }
      if renderer.volume_half_framebuffer is Some(half_fbo) &&
        renderer.volume_half_texture is Some(half_tex) {
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), to_js(half_fbo))
        gl_viewport(gl, 0, 0, vw, vh)
        gl_disable(gl, gl_const(gl, "BLEND"))
        gl_clear_color(gl, 0.0F, 0.0F, 0.0F, 0.0F)
        gl_clear(gl, gl_const(gl, "COLOR_BUFFER_BIT"))
        gl_uniform2f(
          gl,
          js_get(uniforms, "uViewport"),
          Float::from_int(vw),
          Float::from_int(vh),
        )
        gl_uniform2f(
          gl,
          js_get(uniforms, "uVolumeConfig"),
          Float::from_int(renderer.volume_steps),
          1.0F,
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        if renderer.quality_volume_denoise > 0.5 {
          run_volume_denoise(renderer, vw, vh, half_tex)
        }
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), target_fbo)
        gl_viewport(gl, 0, 0, width, height)
        gl_enable(gl, gl_const(gl, "BLEND"))
        gl_blend_func(
          gl,
          gl_const(gl, "ONE"),
          gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
        )
        gl_use_program(gl, renderer.volume_upsample_program)
        let up = to_js(renderer.volume_upsample_uniforms)
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(half_tex))
        gl_uniform1i(gl, js_get(up, "uVolumeHalf"), 0)
        gl_active_texture(gl, gl_const(gl, "TEXTURE1"))
        if renderer.depth_texture is Some(depth_map) {
          gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(depth_map))
        }
        gl_uniform1i(gl, js_get(up, "uSceneDepth"), 1)
        gl_uniform2f(
          gl,
          js_get(up, "uFullViewport"),
          Float::from_int(width),
          Float::from_int(height),
        )
        gl_uniform2f(
          gl,
          js_get(up, "uHalfViewport"),
          Float::from_int(vw),
          Float::from_int(vh),
        )
        gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
        gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
        gl_use_program(gl, program)
        gl_blend_func(
          gl,
          gl_const(gl, "SRC_ALPHA"),
          gl_const(gl, "ONE_MINUS_SRC_ALPHA"),
        )
        gl_uniform2f(
          gl,
          js_get(uniforms, "uViewport"),
          Float::from_int(width),
          Float::from_int(height),
        )
      }
    } else {
      gl_uniform2f(
        gl,
        js_get(uniforms, "uViewport"),
        Float::from_int(width),
        Float::from_int(height),
      )
      gl_uniform2f(
        gl,
        js_get(uniforms, "uVolumeConfig"),
        Float::from_int(renderer.volume_steps),
        0.0F,
      )
      gl_draw_arrays(gl, gl_const(gl, "TRIANGLES"), 0, 3)
    }
  }
  if shadow_bound {
    gl_active_texture(gl, gl_const(gl, "TEXTURE5"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), js_null())
  }
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_mask(gl, true)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}

///|
fn rebind_main_pass(renderer : GlRenderer, reflect_overlay : Bool) -> Unit {
  let gl = renderer.gl
  bind_back_depth(renderer)
  gl_use_program(gl, renderer.program)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  if reflect_overlay {
    if renderer.overlay_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.ssr_depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  } else {
    if renderer.scene_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
    if renderer.depth_texture is Some(texture) {
      gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    }
  }
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D_ARRAY"),
    to_js(renderer.lamp_shadow_texture),
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE17"))
  match renderer.scene_table_texture {
    Some(texture) =>
      gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
    None =>
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.blank_texture),
      )
  }
  bind_ao_texture(renderer, renderer.ao_bound)
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
}
