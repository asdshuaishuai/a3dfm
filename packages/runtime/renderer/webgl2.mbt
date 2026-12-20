///|
fn create_renderer(canvas : JsValue) -> JsValue raise {
  let context = webgl2_context(canvas)
  if js_is_null(context) || js_is_undefined(context) {
    return js_null()
  }
  let gl : Gl = from_js(context)
  let program = create_program(gl, vertex_source(), variant_fragment_source(0))
  let shadow_program = create_program(
    gl,
    shadow_vertex_source(),
    SHADOW_FRAGMENT_SOURCE,
  )
  let present_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    present_fragment_source,
  )
  let present_lens_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    present_lens_fragment_source,
  )
  let luma_down_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LUMA_DOWN_FRAGMENT_SOURCE,
  )
  let luma_avg_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LUMA_AVG_FRAGMENT_SOURCE,
  )
  let dof_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    DOF_FRAGMENT_SOURCE,
  )
  let lens_depth_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    LENS_DEPTH_FRAGMENT_SOURCE,
  )
  let accum_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    ACCUM_FRAGMENT_SOURCE,
  )
  let ao_program = create_program(gl, PRESENT_VERTEX_SOURCE, AO_FRAGMENT_SOURCE)
  let ao_blur_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    AO_BLUR_FRAGMENT_SOURCE,
  )
  let bloom_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_EXTRACT_FRAGMENT_SOURCE,
  )
  let bloom_blur_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_BLUR_FRAGMENT_SOURCE,
  )
  let bloom_downsample_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    BLOOM_DOWNSAMPLE_FRAGMENT_SOURCE,
  )
  let volume_program = create_program(gl, PRESENT_VERTEX_SOURCE, volume_source)
  let volume_upsample_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    VOLUME_UPSAMPLE_FRAGMENT_SOURCE,
  )
  let volume_denoise_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    VOLUME_DENOISE_FRAGMENT_SOURCE,
  )
  let uniforms = uniform_map(gl, program, colour_uniform_names())
  let scene_table_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    FRAGMENT_HEAD + SCENE_TABLE_HEAD + SPACE_TIME_PROBE + SCENE_TABLE_MAIN,
  )
  let scene_table_uniforms = uniform_map(gl, scene_table_program, [
    "uProbe", "uProbeTexel", "uExposure",
  ])
  let shadow_uniforms = uniform_map(gl, shadow_program, [
    "uLightVP", "uBones", "uBoneBase",
  ])
  let palette_texture = create_palette_texture(gl)
  let palette_data = js_f32_array_new(
    PALETTE_TEXELS_PER_ROW *
    4 *
    (@core.MAX_PALETTE_SLOTS / PALETTE_SLOTS_PER_ROW),
  )
  gl_use_program(gl, program)
  gl_uniform1i(gl, js_get(to_js(uniforms), "uBones"), GL_UNIT_BONES)
  gl_uniform1i(gl, js_get(to_js(uniforms), "uLightRamp"), GL_UNIT_LIGHT_RAMP)
  gl_use_program(gl, shadow_program)
  gl_uniform1i(gl, js_get(to_js(shadow_uniforms), "uBones"), GL_UNIT_BONES)
  // the reflection's parameter program draws with the main pass's per-draw uniforms,
  // so it looks them up by the same names; the ones it does not have come back null
  let ssr_param_program = create_program(
    gl,
    VERTEX_HEAD + SKIN_VERTEX_GLSL + SSR_PARAM_VERTEX_MAIN,
    FRAGMENT_HEAD +
    HEIGHT_SEARCH_SOURCE +
    srgb_decode_glsl +
    SSR_PARAM_FRAGMENT_SOURCE,
  )
  let ssr_trace_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    ssr_trace_fragment_source,
  )
  let ssr_replace_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    ssr_replace_fragment_source,
  )
  let ssr_param_uniforms = uniform_map(
    gl,
    ssr_param_program,
    colour_uniform_names(),
  )
  let ssr_trace_uniforms = uniform_map(gl, ssr_trace_program, [
    "uSceneColor", "uMaterial", "uFrame", "uExtra", "uSceneDepth", "uCameraPosition",
    "uCameraTarget", "uViewport", "uFocal",
  ])
  let ssr_replace_uniforms = uniform_map(gl, ssr_replace_program, [
    "uTrace", "uMeta", "uMaterial", "uFrame", "uShading", "uCameraPosition", "uCameraTarget",
    "uViewport", "uFocal", "uSsr", "uAmbientColor", "uAmbientIntensity", "uLightColor",
    "uLightPosition", "uSky", "uHaze", "uHazeDistance", "uTransmissive",
  ])
  gl_use_program(gl, ssr_param_program)
  for
    (name, unit) in [
      ("uBones", 13),
      ("uTexture", 1),
      ("uNormalTexture", 2),
      ("uRoughnessTexture", 3),
      ("uMetallicTexture", 5),
      ("uHeightMap", 12),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_param_uniforms), name), unit)
  }
  gl_use_program(gl, ssr_trace_program)
  for
    (name, unit) in [
      ("uSceneColor", 6),
      ("uMaterial", 1),
      ("uFrame", 2),
      ("uExtra", 3),
      ("uSceneDepth", 7),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_trace_uniforms), name), unit)
  }
  gl_use_program(gl, ssr_replace_program)
  for
    (name, unit) in [
      ("uTrace", 1),
      ("uMeta", 2),
      ("uMaterial", 3),
      ("uFrame", 4),
      ("uShading", 5),
    ] {
    gl_uniform1i(gl, js_get(to_js(ssr_replace_uniforms), name), unit)
  }
  let present_uniforms = uniform_map(gl, present_program, [
    "uSceneColor", "uAoTexture", "uBloomTexture", "uBloomTexture1", "uBloomTexture2",
    "uAoStrength", "uBloomStrength", "uGradeSaturation", "uGradeContrast", "uGradeVignette",
    "uGradeLift", "uGradeGamma", "uGradeGain", "uGradeTone", "uLinear", "uAutoExposure",
  ])
  let present_lens_uniforms = uniform_map(gl, present_lens_program, [
    "uSceneColor", "uAoTexture", "uBloomTexture", "uBloomTexture1", "uBloomTexture2",
    "uAoStrength", "uBloomStrength", "uGradeSaturation", "uGradeContrast", "uGradeVignette",
    "uGradeLift", "uGradeGamma", "uGradeGain", "uGradeTone", "uLinear", "uAutoExposure",
    "uDofTexture", "uDepth", "uFull", "uLens", "uFocal",
  ])
  let luma_down_uniforms = uniform_map(gl, luma_down_program, ["uSceneColor"])
  let luma_avg_uniforms = uniform_map(gl, luma_avg_program, [
    "uLumaDown", "uExposure", "uAutoExposure",
  ])
  let dof_uniforms = uniform_map(gl, dof_program, [
    "uSource", "uLensDepth", "uFull", "uHalf", "uLens", "uFocal",
  ])
  let lens_depth_uniforms = uniform_map(gl, lens_depth_program, [
    "uDepth", "uFull",
  ])
  let accum_uniforms = uniform_map(gl, accum_program, ["uScene", "uWeight"])
  let ao_uniforms = uniform_map(gl, ao_program, [
    "uDepth", "uSize", "uAspect", "uFocal", "uRadius",
  ])
  let ao_blur_uniforms = uniform_map(gl, ao_blur_program, ["uAo", "uTexel"])
  let bloom_uniforms = uniform_map(gl, bloom_program, ["uScene", "uThreshold"])
  let bloom_blur_uniforms = uniform_map(gl, bloom_blur_program, [
    "uBloom", "uDirection",
  ])
  let bloom_downsample_uniforms = uniform_map(gl, bloom_downsample_program, [
    "uSource", "uTexel",
  ])
  let volume_uniforms = uniform_map(gl, volume_program, volume_uniform_names(0))
  let volume_upsample_uniforms = uniform_map(gl, volume_upsample_program, [
    "uVolumeHalf", "uSceneDepth", "uFullViewport", "uHalfViewport",
  ])
  let volume_denoise_uniforms = uniform_map(gl, volume_denoise_program, [
    "uSource", "uHalf", "uStep",
  ])
  let sky_bg_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    sky_bg_fragment_source(),
  )
  let sky_bg_uniforms = uniform_map(gl, sky_bg_program, [
    "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uAmbientColor", "uAmbientIntensity",
    "uLightColor", "uLightPosition", "uSkyBackground", "uStarField", "uExposure",
    "uLinear",
  ])
  let space_time_program = create_program(
    gl,
    PRESENT_VERTEX_SOURCE,
    space_time_fragment_source(),
  )
  let space_time_uniforms = uniform_map(gl, space_time_program, [
    "uCameraPosition", "uCameraTarget", "uViewport", "uFocal", "uStructureCentre",
    "uStructureRadius", "uMatterAxis", "uDisk", "uField", "uAmbientColor", "uAmbientIntensity",
    "uLightColor", "uLightPosition", "uSkyBackground", "uStarField", "uExposure",
    "uLinear", "uProbe", "uProbeOn", "uProbeTexel",
  ])
  gl_pixel_storei(gl, gl_const(gl, "UNPACK_ALIGNMENT"), 1)
  let (_, profile_target) = create_color_target(gl, 1, 1, false)
  let hdr = gl_colour_buffer_float(gl)
  let linear_clear = [
    aces_inverse(display_to_linear(0.025F)),
    aces_inverse(display_to_linear(0.035F)),
    aces_inverse(display_to_linear(0.06F)),
  ]
  let gpu_meshes : Array[GpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(create_gpu_mesh(gl, js_array_get(to_js(meshes), index), 6))
  }
  let particle_orb_mesh = create_gpu_mesh(gl, to_js(particle_orb_mesh()), 6)
  let (shadow_texture, shadow_framebuffer, shadow_size) = create_shadow_resources(
    gl,
  )
  let (lamp_shadow_texture, lamp_shadow_framebuffer) = create_lamp_shadow_resources(
    gl,
  )
  let info = adapter_info(gl)
  let white_texture = create_white_texture(gl)
  let blank_texture = create_blank_texture(gl)
  let flat_normal_texture = create_flat_normal_texture(gl)
  let anisotropy_extension = gl_anisotropy_extension(gl)
  let anisotropy_max = gl_anisotropy_max(gl, anisotropy_extension)
  gl_enable(gl, gl_const(gl, "DEPTH_TEST"))
  gl_depth_func(gl, gl_const(gl, "LEQUAL"))
  gl_clear_color(gl, 0.025F, 0.035F, 0.06F, 1.0F)
  let renderer = GlRenderer::{
    canvas: from_js(canvas),
    gl,
    program,
    main_variants: main_variant_map(program, uniforms),
    frame_optional: 0,
    unit_drop_text: "none yet",
    line_program: None,
    line_uniforms: None,
    outline_program: None,
    outline_uniforms: None,
    outline_mask_program: None,
    outline_mask_uniforms: None,
    frame_linear: false,
    in_probe: false,
    shadow_program,
    uniforms,
    shadow_uniforms,
    scene_table_program,
    scene_table_uniforms,
    scene_table_texture: None,
    scene_table_framebuffer: None,
    scene_table_key: "",
    palette_texture,
    palette_data,
    gpu_meshes,
    particle_orb_mesh,
    custom_meshes: FixedArray::make(@core.MAX_MESHES + 1, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    custom_texture_digests: FixedArray::make(@core.MAX_TEXTURES + 1, ""),
    white_texture,
    blank_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_framebuffer,
    shadow_size,
    lamp_shadow_texture,
    lamp_shadow_framebuffer,
    lamp_matrices: js_f32_array_new(48),
    ao_bound: false,
    quality_ssr: 1.0,
    quality_ao: 1.0,
    quality_bloom: 1.0,
    quality_soft: 1.0,
    quality_parallax: 0.0,
    quality_refraction: 0.0,
    quality_indirect: 0.0,
    quality_aa: 0.0,
    quality_denoise: 0.0,
    post_aa_program: None,
    post_aa_uniforms: None,
    aa_texture: None,
    aa_framebuffer: None,
    aa_width: 0,
    aa_height: 0,
    temporal: temporal_state_new(),
    temporal_program: None,
    temporal_uniforms: None,
    temporal_texture: None,
    temporal_framebuffer: None,
    temporal_history: None,
    temporal_history_framebuffer: None,
    temporal_width: 0,
    temporal_height: 0,
    temporal_previous: FixedArray::make(16, 0.0F),
    quality_ao_bilateral: 0.0,
    ao_bilateral: None,
    ao_full_texture: None,
    ao_full_framebuffer: None,
    ao_full_width: 0,
    ao_full_height: 0,
    volume_resolution: 1.0,
    volume_steps: 48,
    volume_upsample_program,
    volume_upsample_uniforms,
    quality_volume_denoise: 0.0,
    volume_denoise_program,
    volume_denoise_uniforms,
    volume_filter_texture: None,
    volume_filter_framebuffer: None,
    volume_half_texture: None,
    volume_half_framebuffer: None,
    volume_half_width: 0,
    volume_half_height: 0,
    field_shadow_texture: None,
    field_shadow_framebuffer: None,
    probe_texture: None,
    probe_framebuffer: None,
    probe_face: 0,
    probe_key: "",
    probe_schedule: probe_schedule_new(),
    ssr_param_program,
    ssr_param_uniforms,
    ssr_trace_program,
    ssr_trace_uniforms,
    ssr_replace_program,
    ssr_replace_uniforms,
    ssr_material_texture: None,
    ssr_frame_texture: None,
    ssr_shading_texture: None,
    ssr_extra_texture: None,
    ssr_opaque_depth_texture: None,
    ssr_param_framebuffer: None,
    ssr_trace_texture: None,
    ssr_trace_meta_texture: None,
    ssr_trace_framebuffer: None,
    ssr_width: 0,
    ssr_height: 0,
    ssr_denoise_program: None,
    ssr_denoise_uniforms: None,
    ssr_denoise_roughness_program: None,
    ssr_denoise_roughness_uniforms: None,
    ssr_denoise_roughness_texture: None,
    ssr_denoise_roughness_framebuffer: None,
    ssr_denoise_texture: None,
    ssr_denoise_temporary: None,
    ssr_denoise_framebuffer: None,
    ssr_denoise_temporary_framebuffer: None,
    ssr_denoise_width: 0,
    ssr_denoise_height: 0,
    anisotropy_extension,
    anisotropy_max,
    anisotropy: 1,
    jitter_x: 0.0,
    jitter_y: 0.0,
    lens_x: 0.0,
    lens_y: 0.0,
    lens_focus: 1.0,
    still: false,
    still_weight: 1.0,
    present_only: false,
    accum_program,
    accum_uniforms,
    accum_texture: None,
    accum_framebuffer: None,
    accum_width: 0,
    accum_height: 0,
    still_probe: js_u8_array_new(4),
    features: js_object_new(),
    scene_texture: None,
    scene_framebuffer: None,
    scene_width: 0,
    scene_height: 0,
    present_program,
    present_uniforms,
    present_lens_program,
    present_lens_uniforms,
    dof_program,
    dof_uniforms,
    lens_depth_program,
    lens_depth_uniforms,
    ao_program,
    ao_uniforms,
    ao_blur_program,
    ao_blur_uniforms,
    bloom_program,
    bloom_uniforms,
    bloom_blur_program,
    bloom_blur_uniforms,
    bloom_downsample_program,
    bloom_downsample_uniforms,
    luma_down_program,
    luma_down_uniforms,
    luma_avg_program,
    luma_avg_uniforms,
    luma_down_texture: None,
    luma_down_framebuffer: None,
    luma_avg_texture: None,
    luma_avg_framebuffer: None,
    present_vao: gl_create_vao(gl),
    msaa_framebuffer: js_null(),
    msaa_color_renderbuffer: js_null(),
    msaa_depth_renderbuffer: js_null(),
    depth_texture: None,
    depth_framebuffer: None,
    overlay_texture: None,
    overlay_depth_texture: None,
    ssr_depth_texture: None,
    ssr_depth_framebuffer: None,
    back_depth_texture: None,
    back_depth_framebuffer: None,
    outline_mask_texture: None,
    outline_mask_framebuffer: None,
    outline_mask_width: 0,
    outline_mask_height: 0,
    back_depth_width: 0,
    back_depth_height: 0,
    overlay_framebuffer: None,
    overlay_width: 0,
    overlay_height: 0,
    ao_texture: None,
    ao_framebuffer: None,
    ao_blur_texture: None,
    ao_blur_framebuffer: None,
    ao_width: 0,
    ao_height: 0,
    bloom_texture: None,
    bloom_framebuffer: None,
    bloom_blur_texture: None,
    bloom_blur_framebuffer: None,
    bloom_width: 0,
    bloom_height: 0,
    lens_texture: None,
    lens_framebuffer: None,
    lens_width: 0,
    lens_height: 0,
    lens_depth_texture: None,
    lens_depth_framebuffer: None,
    lens_depth_width: 0,
    lens_depth_height: 0,
    bloom_level1_texture: None,
    bloom_level1_framebuffer: None,
    bloom_level1_blur_texture: None,
    bloom_level1_blur_framebuffer: None,
    bloom_level1_width: 0,
    bloom_level1_height: 0,
    bloom_level2_texture: None,
    bloom_level2_framebuffer: None,
    bloom_level2_blur_texture: None,
    bloom_level2_blur_framebuffer: None,
    bloom_level2_width: 0,
    bloom_level2_height: 0,
    volume_program,
    volume_uniforms,
    volume_variants: [],
    sky_bg_program,
    sky_bg_uniforms,
    space_time_program,
    space_time_uniforms,
    frame_keys: [],
    frame_textures: [],
    frame_shapes: [],
    hdr,
    single_float: gl_single_float_targets(gl),
    linear_clear,
    profile_target,
    profile: false,
    frame_fences: [],
    profile_marks: [],
    profile_times: [],
    installation_cache: InstallationCache::new(),
    instance_entries: js_object_new(),
    instance_order: [],
  }
  let api = js_object_new()
  let features = renderer.features
  js_set(features, "pbr", to_js(true))
  js_set(features, "customMeshes", to_js(true))
  js_set(features, "uvTextures", to_js(true))
  js_set(features, "normalMapping", to_js(true))
  js_set(features, "instancing", to_js(true))
  js_set(features, "pbrTextureSlots", to_js(true))
  js_set(features, "shadows", to_js("spot-pcf"))
  js_set(features, "ibl", to_js("analytic"))
  js_set(features, "ssao", to_js("depth-half-res-indirect-diffuse"))
  js_set(features, "bloom", to_js("bright-mip-chain"))
  js_set(features, "absorption", to_js("depth-beer-lambert"))
  js_set(features, "grading", to_js("present-pass"))
  js_set(features, "toneMapping", to_js("ACES"))
  js_set(features, "maxLights", to_js(4))
  js_set(features, "shadowLights", to_js(1))
  js_set(features, "screenSpaceReflection", to_js(true))
  // without float colour targets the reflection is drawn the old way, at full resolution
  js_set(
    features,
    "screenSpaceReflectionModel",
    to_js(if renderer.hdr { "specular-cone-half-res" } else { "specular-cone" }),
  )
  js_set(features, "screenSpaceReflectionMaxRoughness", to_js(0.6F))
  js_set(features, "depthOfField", to_js("thin-lens-gather-half-res"))
  js_set(features, "scatterVolumes", to_js("raymarch-r8-rgba8"))
  js_set(features, "spaceTimeModel", to_js("schwarzschild-null-geodesics"))
  js_set(
    features,
    "hdrScene",
    to_js(if renderer.hdr { "rgba16float" } else { "rgba8-display" }),
  )
  js_set(features, "skyIrradiance", to_js("lut-17x32"))
  js_set(features, "lampShadows", to_js("pcf3-512-down"))
  js_set(features, "shadowFit", to_js("visible-content"))
  js_set(features, "clusterCulling", to_js("index-blocks-512"))
  js_set(
    features,
    "sceneProbe",
    to_js(if renderer.hdr { "atlas-6-face" } else { "none" }),
  )
  js_set(features, "transparentSamples", to_js("msaa"))
  let quality = js_object_new()
  js_set(quality, "tier", to_js("final"))
  js_set(quality, "auto", to_js(false))
  js_set(quality, "resolutionScale", to_js(1.0))
  js_set(quality, "frameWidth", to_js(768))
  js_set(quality, "frameHeight", to_js(480))
  js_set(quality, "ssr", to_js(true))
  js_set(quality, "ao", to_js(true))
  js_set(quality, "bloom", to_js(true))
  js_set(quality, "softShadows", to_js(true))
  js_set(quality, "frameMs", to_js(0.0))
  js_set(quality, "switches", to_js(0))
  js_set(features, "quality", to_js(quality))
  js_set(features, "maxAnisotropy", to_js(anisotropy_max))
  js_set(features, "anisotropy", to_js(1))
  js_set(features, "volumeResolution", to_js(1.0))
  js_set(features, "volumeSteps", to_js(48))
  js_set(features, "parallaxOcclusion", to_js("off"))
  js_set(features, "refraction", to_js("off"))
  js_set(features, "sceneIndirect", to_js("off"))
  js_set(features, "antialias", to_js("off"))
  js_set(features, "ssrDenoise", to_js("off"))
  js_set(features, "aoFilter", to_js("blur-linear"))
  js_set(features, "volumeDenoise", to_js("off"))
  js_set(features, "linePrimitives", to_js("screen-space-quad"))
  js_set(features, "autoExposure", to_js("frame-log-average"))
  js_set(features, "toonShading", to_js("half-diffuse-0.9-specular"))
  js_set(features, "outline", to_js("screen-space-backface-shell"))
  js_set(features, "anisotropicSpecular", to_js("ggx-anisotropy"))
  js_set(features, "lightRamp", to_js("direction-threshold-map"))
  // the fragment texture units this device reports, and what a frame gave up of its
  // optional maps to stay within the sixteen every device guarantees
  let reported_units : Int32 = from_js(
    gl_get_parameter(gl, gl_const(gl, "MAX_TEXTURE_IMAGE_UNITS")),
  )
  js_set(features, "textureUnits", to_js(reported_units))
  let no_drops : Array[JsValue] = []
  js_set(features, "textureUnitDrops", to_js(js_array_from(no_drops)))
  js_set(features, "still", to_js("accumulate-rgba16float"))
  js_set(api, "backend", to_js("webgl2"))
  js_set(api, "features", to_js(features))
  js_set(api, "adapterInfo", to_js(info))
  js_set(api, "gl", to_js(gl))
  js_set(api, "installation", to_js(js_null()))
  js_set(
    api,
    "ensureInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_custom_meshes(renderer, manifest)
            sync_custom_textures(renderer, manifest)
            cache_ensure(
              renderer.installation_cache,
              manifest,
              "webgl2",
              @core.MAX_ENTITIES,
            )
          },
        ) catch {
          error => Err(error)
        },
      )
      js_set(api, "installation", installation)
      installation
    }),
  )
  js_set(
    api,
    "prepareInstallation",
    to_js(fn(manifest : JsValue) -> JsPromise[JsValue] {
      let pending = prepare_installation(renderer, manifest)
      js_promise_then(
        to_js(pending),
        fn(installation : JsValue) -> JsValue {
          js_set(api, "installation", installation)
          installation
        },
        fn(error : JsValue) -> JsValue {
          js_throw(error)
          js_undefined()
        },
      )
    }),
  )
  js_set(
    api,
    "publishInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_custom_meshes(renderer, manifest)
            sync_custom_textures(renderer, manifest)
            cache_publish(
              renderer.installation_cache,
              manifest,
              "webgl2",
              @core.MAX_ENTITIES,
            )
          },
        ) catch {
          error => Err(error)
        },
      )
      js_set(api, "installation", installation)
      installation
    }),
  )
  js_set(
    api,
    "retireInstallation",
    to_js(fn(hash : String) -> JsPromise[JsValue] {
      cache_retire(renderer.installation_cache, hash)
    }),
  )
  js_set(
    api,
    "installationStats",
    to_js(fn() -> JsObject { cache_stats(renderer.installation_cache) }),
  )
  js_set(
    api,
    "instanceStats",
    to_js(fn() -> JsObject {
      let stats = js_object_new()
      js_set(stats, "size", to_js(renderer.instance_order.length()))
      js_set(stats, "limit", to_js(INSTANCE_CACHE_LIMIT))
      stats
    }),
  )
  js_set(api, "lastGraph", to_js(js_null()))
  js_set(
    api,
    "render",
    to_js(fn(plan : JsValue, graph : JsValue) -> Unit {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      js_set(api, "lastGraph", to_js(resolved))
      render_webgl2_plan(renderer, plan, resolved) catch {
        error => js_throw(js_error(error.to_string()))
      }
      gl_frame_mark(renderer)
    }),
  )
  js_set(
    api,
    "framePending",
    to_js(fn() -> Bool { gl_frame_pending(renderer) }),
  )
  js_set(
    api,
    "renderStill",
    to_js(fn(
      plan : JsValue,
      graph : JsValue,
      samples : Int32,
      aperture : Float,
      focus : Float,
    ) -> Unit {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      render_still_gl(renderer, plan, resolved, samples, aperture, focus) catch {
        error => js_throw(js_error(error.to_string()))
      }
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { webgl2_finish_async(renderer.canvas) }),
  )
  js_set(
    api,
    "benchGaussians",
    to_js(fn(value : JsValue) -> JsValue {
      gaussian_bench_gl(renderer, value) catch {
        error => {
          let result = js_object_new()
          js_set(result, "code", to_js(-1))
          js_set(result, "backend", to_js("webgl2"))
          js_set(result, "error", to_js(error.to_string()))
          to_js(result)
        }
      }
    }),
  )
  js_set(api, "getError", to_js(fn() -> Int32 { gl_get_error(renderer.gl) }))
  js_set(
    api,
    "setOutputSize",
    to_js(fn(width : JsValue, height : JsValue) -> Unit {
      renderer.temporal.output_width = js_int_or(width, 0)
      renderer.temporal.output_height = js_int_or(height, 0)
    }),
  )
  js_set(
    api,
    "historyFrames",
    to_js(fn() -> Int32 {
      if renderer.temporal.enabled {
        renderer.temporal.frames
      } else {
        0
      }
    }),
  )
  js_set(
    api,
    "setProfile",
    to_js(fn(enabled : Bool) -> Unit { renderer.profile = enabled }),
  )
  js_set(
    api,
    "profileReport",
    to_js(fn() -> JsArray { profile_report(renderer) }),
  )
  js_set(
    api,
    "setQuality",
    to_js(fn(config : JsValue) -> Unit {
      renderer.quality_ssr = quality_flag(config, "ssr")
      renderer.quality_ao = quality_flag(config, "ao")
      renderer.quality_bloom = quality_flag(config, "bloom")
      renderer.quality_soft = quality_flag(config, "softShadows")
      renderer.quality_parallax = quality_opt_in(config, "parallaxOcclusion")
      renderer.quality_refraction = quality_opt_in(config, "refraction")
      renderer.quality_indirect = quality_opt_in(config, "sceneIndirect")
      renderer.quality_aa = quality_opt_in(config, "antialias")
      renderer.quality_denoise = quality_opt_in(config, "ssrDenoise")
      renderer.quality_volume_denoise = quality_opt_in(config, "volumeDenoise")
      renderer.quality_ao_bilateral = quality_opt_in(config, "aoBilateral")
      renderer.temporal.enabled = quality_opt_in(config, "temporalUp") > 0.5
      js_set(
        renderer.features,
        "temporalUp",
        to_js(if renderer.temporal.enabled { "taa-upsample" } else { "off" }),
      )
      // the depth the history is rebuilt from: this backend's main pass is
      // multisampled, and its own depth, resolved, is what the pass reads
      js_set(renderer.features, "temporalDepth", to_js("main-pass-resolved"))
      let stride = probe_stride_of(config)
      if stride != renderer.probe_schedule.stride {
        renderer.probe_schedule.stride = stride
        probe_round_reset(renderer.probe_schedule)
        renderer.probe_schedule.base = ""
        renderer.probe_key = ""
      }
      let level = quality_anisotropy(config, renderer.anisotropy_max)
      if level != renderer.anisotropy {
        apply_gl_anisotropy(renderer, level)
      }
      renderer.volume_resolution = quality_volume_resolution(
        config,
        renderer.volume_resolution,
      )
      renderer.volume_steps = quality_volume_steps(
        config,
        renderer.volume_steps,
      )
      js_set(
        renderer.features,
        "volumeResolution",
        to_js(renderer.volume_resolution),
      )
      js_set(renderer.features, "volumeSteps", to_js(renderer.volume_steps))
      js_set(
        renderer.features,
        "volumeDenoise",
        to_js(
          if renderer.quality_volume_denoise > 0.5 {
            "joint-bilateral"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "refraction",
        to_js(
          if renderer.quality_refraction > 0.5 {
            "two-interface-far-depth-material-ior"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "parallaxOcclusion",
        to_js(
          if renderer.quality_parallax > 0.5 {
            "texel-march-shadow8"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "sceneIndirect",
        to_js(
          if renderer.quality_indirect > 0.5 {
            "probe-table"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "antialias",
        to_js(if renderer.quality_aa > 0.5 { "fxaa-specular" } else { "off" }),
      )
      js_set(
        renderer.features,
        "ssrDenoise",
        to_js(
          if renderer.quality_denoise > 0.5 {
            "atrous-joint-bilateral"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "aoFilter",
        to_js(
          if renderer.quality_ao_bilateral > 0.5 {
            "silhouette-aware-joint-bilateral"
          } else {
            "blur-linear"
          },
        ),
      )
    }),
  )
  to_js(api)
}

///|
fn quality_flag(config : JsValue, name : String) -> Float {
  let value = js_get(config, name)
  if js_is_undefined(value) || js_is_null(value) {
    1.0
  } else {
    let enabled : Bool = from_js(value)
    if enabled {
      1.0
    } else {
      0.0
    }
  }
}

///|
// an effect that stays off until a tier asks for it: a config that does not
// mention it turns it off
fn quality_opt_in(config : JsValue, name : String) -> Float {
  let value = js_get(config, name)
  if js_is_undefined(value) || js_is_null(value) {
    0.0
  } else {
    let enabled : Bool = from_js(value)
    if enabled {
      1.0
    } else {
      0.0
    }
  }
}

///|
fn bind_ao_texture(renderer : GlRenderer, has_ao : Bool) -> Unit {
  let gl = renderer.gl
  renderer.ao_bound = has_ao
  gl_active_texture(gl, gl_const(gl, "TEXTURE10"))
  // with the joint filter the main pass reads the occlusion at its own resolution
  let bound = if has_ao {
    if renderer.quality_ao_bilateral > 0.5 &&
      renderer.ao_full_texture is Some(_) {
      renderer.ao_full_texture
    } else {
      renderer.ao_blur_texture
    }
  } else {
    None
  }
  if bound is Some(texture) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(texture))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
}

///|
fn upload_main_frame_uniforms(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
  width : Int32,
  height : Int32,
  ao_strength : Float,
  has_ao : Bool,
  linear : Bool,
) -> Unit {
  let gl = renderer.gl
  let environment = js_get(plan, "environment")
  gl_use_program(gl, renderer.program)
  gl_uniform2f(
    gl,
    js_get(to_js(renderer.uniforms), "uJitter"),
    renderer.jitter_x,
    renderer.jitter_y,
  )
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uLens"),
    renderer.lens_x,
    renderer.lens_y,
    renderer.lens_focus,
    0.0,
  )
  renderer.frame_linear = linear
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uLinear"),
    if linear {
      1.0F
    } else {
      0.0F
    },
  )
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uCameraPosition"),
    to_js(raw_vec3(js_get(camera, "position"))),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uCameraTarget"),
    to_js(raw_vec3(js_get(camera, "target"))),
  )
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightPosition"),
    to_js(raw_vec3(js_get(light, "position"))),
  )
  let light_color : String = from_js(js_get(light, "color"))
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightColor"),
    to_js(linear_color(light_color)),
  )
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uFillCount"), lamp_count)
  gl_uniform1f(gl, js_get(to_js(renderer.uniforms), "uAoStrength"), ao_strength)
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uAoTexture"), GL_UNIT_AO)
  bind_ao_texture(renderer, has_ao)
  let lamp_shadows = js_float(environment, "lampShadows")
  let lamp_shadows_on = lamp_shadows > 0.0001 && lamp_count > 0
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uLampShadows"),
    lamp_shadows,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uLampShadow"),
    GL_UNIT_LAMP_SHADOW,
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE9"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D_ARRAY"),
    to_js(renderer.lamp_shadow_texture),
  )
  for index in 0..<lamp_count {
    let matrix = lamp_view_projection(plan, index)
    for item in 0..<16 {
      float_set(
        renderer.lamp_matrices,
        index * 16 + item,
        float_get(matrix, item),
      )
    }
  }
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLampVP"),
    false,
    renderer.lamp_matrices,
  )
  js_set(
    renderer.features,
    "shadowLights",
    to_js(if lamp_shadows_on { 4 } else { 1 }),
  )
  for index in 0..<lamp_count {
    let lamp = js_array_get(lamps, index)
    gl_uniform3fv(
      gl,
      js_get(to_js(renderer.uniforms), "uFillPosition[\{index}]"),
      to_js(raw_vec3(js_get(lamp, "position"))),
    )
    gl_uniform3fv(
      gl,
      js_get(to_js(renderer.uniforms), "uFillColor[\{index}]"),
      to_js(linear_color(js_string(lamp, "color"))),
    )
    gl_uniform1f(
      gl,
      js_get(to_js(renderer.uniforms), "uFillIntensity[\{index}]"),
      js_float(lamp, "intensity"),
    )
  }
  gl_uniform3fv(
    gl,
    js_get(to_js(renderer.uniforms), "uAmbientColor"),
    to_js(linear_color(js_string(environment, "ambientColor"))),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uAmbientIntensity"),
    js_float(environment, "ambientIntensity"),
  )
  gl_uniform4f(
    gl,
    js_get(to_js(renderer.uniforms), "uHaze"),
    js_float(environment, "haze"),
    js_float(environment, "hazeDistance"),
    0.0,
    0.0,
  )
  gl_uniform2f(
    gl,
    js_get(to_js(renderer.uniforms), "uViewport"),
    Float::from_int(width),
    Float::from_int(height),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uFocal"),
    js_float(js_get(plan, "camera"), "focal"),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uExposure"),
    js_float(environment, "exposure"),
  )
  let sky_table = js_get(plan, "skyTable")
  // the uniform carries the ambient model's own code: the hemisphere, the
  // sky's table, or a constant. The table itself is bound whenever it is
  // there, which under the energy model it is for the BRDF's half alone
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uSkyModel"),
    ambient_model_code(environment),
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uSkyScale"),
    js_float(plan, "skyScale"),
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uSkyTable"),
    GL_UNIT_SKY_TABLE,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uFieldShadow"),
    GL_UNIT_FIELD_SHADOW,
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE14"))
  if field_shadow_count(plan) > 0 &&
    renderer.field_shadow_texture is Some(field_shadow) {
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(field_shadow))
  } else {
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uFieldShadowOn"),
    if field_shadow_count(plan) > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  gl_uniform1f(
    gl,
    js_get(to_js(renderer.uniforms), "uParallaxOcclusion"),
    renderer.quality_parallax,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uSceneTable"),
    GL_UNIT_SCENE_TABLE,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uBackDepth"),
    GL_UNIT_BACK_DEPTH,
  )
  bind_back_depth(renderer)
  let table_there = !js_is_null(sky_table) && !js_is_undefined(sky_table)
  if table_there {
    let table = frame_texture_gl(renderer, sky_table)
    gl_active_texture(gl, gl_const(gl, "TEXTURE8"))
    gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(table))
  } else {
    gl_active_texture(gl, gl_const(gl, "TEXTURE8"))
    gl_bind_texture(
      gl,
      gl_const(gl, "TEXTURE_2D"),
      to_js(renderer.white_texture),
    )
  }
  gl_uniform_matrix4fv(
    gl,
    js_get(to_js(renderer.uniforms), "uLightVP"),
    false,
    light_vp,
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
  gl_bind_texture(
    gl,
    gl_const(gl, "TEXTURE_2D"),
    to_js(renderer.shadow_texture),
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uShadowMap"),
    GL_UNIT_SHADOW,
  )
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uTexture"), GL_UNIT_COLOR)
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uNormalTexture"),
    GL_UNIT_NORMAL,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uRoughnessTexture"),
    GL_UNIT_ROUGHNESS,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uEmissiveTexture"),
    GL_UNIT_EMISSIVE,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uMetallicTexture"),
    GL_UNIT_METALLIC,
  )
  gl_uniform1i(gl, js_get(to_js(renderer.uniforms), "uAoMap"), GL_UNIT_AO_MAP)
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uHeightMap"),
    GL_UNIT_HEIGHT_MAP,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uSceneColor"),
    GL_UNIT_SCENE_COLOR,
  )
  gl_uniform1i(
    gl,
    js_get(to_js(renderer.uniforms), "uSceneDepth"),
    GL_UNIT_SCENE_DEPTH,
  )
}

///|

///|
// the main programs a renderer starts with: the lean one
fn main_variant_map(
  program : GlProgram,
  uniforms : JsObject,
) -> Map[Int32, MainVariant] {
  let variants : Map[Int32, MainVariant] = Map([])
  variants[0] = MainVariant::{ program, uniforms, }
  variants
}

///|
fn render_color(
  renderer : GlRenderer,
  plan : JsValue,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
) -> Unit raise {
  let gl = renderer.gl
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  let temporal = temporal_active(renderer, width, height)
  if temporal {
    // whether the history starts over is decided before anything is drawn, so the
    // shaded frame is sampled at the first of the rules' places in a pixel whenever
    // it is a film's first frame; the depth laid down first follows it, and the
    // history is rebuilt from where each sample truly was
    ignore(
      temporal_begin(
        renderer.temporal,
        js_int(plan, "tick"),
        js_string(plan, "installHashHex"),
        renderer.temporal.output_width,
        renderer.temporal.output_height,
        width,
        height,
      ),
    )
    let (jitter_x, jitter_y) = temporal_jitter(renderer.temporal.frames)
    renderer.jitter_x = jitter_x
    renderer.jitter_y = jitter_y
  }
  let shown_width = if temporal {
    renderer.temporal.output_width
  } else {
    width
  }
  let shown_height = if temporal {
    renderer.temporal.output_height
  } else {
    height
  }
  js_set(renderer.canvas, "width", to_js(shown_width))
  js_set(renderer.canvas, "height", to_js(shown_height))
  gl_viewport(gl, 0, 0, width, height)
  profile_mark(renderer, "start")
  let groups = ordered_groups(plan, groups)
  let mut opaque_count = 0
  let mut has_transmission = false
  let mut has_alpha = false
  let mut has_shell = false
  let mut has_cutout = false
  for group in groups {
    let opacity : Float = from_js(js_get(group.first, "opacity"))
    let transmission : Float = from_js(js_get(group.first, "transmission"))
    let mode = js_string(group.first, "opacityMode")
    let shell = draw_is_shell(group.first)
    if shell {
      has_shell = true
    }
    if mode == "cutout" {
      has_cutout = true
    }
    if mode == "additive" ||
      ((opacity < 0.9999 || shell) && mode == "auto") ||
      transmission > 0.0001 {
      if transmission > 0.0001 {
        has_transmission = true
      }
      has_alpha = true
    } else {
      opaque_count = opaque_count + 1
    }
  }
  // the scene's indirect light needs a probe, and a probe needs float colour targets; its
  // table is drawn into the offscreen frame, so a frame that reads it takes that path
  let indirect = renderer.quality_indirect > 0.5 &&
    opaque_count > 0 &&
    renderer.hdr
  let has_aa = renderer.quality_aa > 0.5
  render_outline_mask(renderer, plan, groups, width, height)
  // what the frame's draws and environment ask of the main program, in optional maps,
  // fitted to the texture units every device guarantees; a map the frame never reads
  // is not compiled in, and one over the units is given up and declared
  let asked_environment = js_get(plan, "environment")
  let mut optional = 0
  if field_shadow_count(plan) > 0 {
    optional = optional | MAIN_FIELD_SHADOW
  }
  if js_float(asked_environment, "lampShadows") > 0.0001F {
    optional = optional | MAIN_LAMP_SHADOWS
  }
  let asked_occlusion : Float = from_js(js_get(asked_environment, "aoStrength"))
  if asked_occlusion * renderer.quality_ao > 0.0F {
    optional = optional | MAIN_SCREEN_OCCLUSION
  }
  if js_float(asked_environment, "ssrStrength") * renderer.quality_ssr > 0.0001F ||
    has_transmission {
    optional = optional | MAIN_SCREEN_SCENE
  }
  let asked_sky = js_get(plan, "skyTable")
  if !js_is_null(asked_sky) && !js_is_undefined(asked_sky) {
    optional = optional | MAIN_SKY_TABLE
  }
  for group in groups {
    let draw = group.first
    if js_int(draw, "aoTextureId") > 0 {
      optional = optional | MAIN_AO_MAP
    }
    if js_float(draw, "heightScale") > 0.0F {
      optional = optional | MAIN_HEIGHT
    }
    if js_int(draw, "lightRampTextureId") > 0 {
      optional = optional | MAIN_LIGHT_RAMP
    }
  }
  renderer.frame_optional = fit_main_units(
    renderer, has_transmission, indirect, optional,
  )
  // opaque draws always use the lean non-refractive program; refractive draws switch lazily in the transparent batch
  select_main_program(
    renderer,
    false,
    indirect,
    has_shell,
    specular_aa=has_aa,
    cutout=has_cutout,
  )
  let environment = js_get(plan, "environment")
  let ao_strength : Float = from_js(js_get(environment, "aoStrength")) *
    renderer.quality_ao
  let has_ao = ao_strength > 0.0001
  let ssr_strength : Float = from_js(js_get(environment, "ssrStrength")) *
    renderer.quality_ssr
  let mut has_ssr = ssr_strength > 0.0001
  if has_ssr {
    let mut glossy = 0
    for group in groups {
      if group_glossy(group) {
        glossy = glossy + 1
      }
    }
    has_ssr = glossy > 0
  }
  let bloom_strength : Float = from_js(js_get(environment, "bloomStrength")) *
    renderer.quality_bloom
  let has_bloom = bloom_strength > 0.0001
  let has_lens = js_float(js_get(plan, "environment"), "aperture") > 0.0001
  let has_auto_exposure = js_float(environment, "autoExposure") > 0.0001
  let has_volume = js_array_length(js_get(plan, "scatters")) > 0
  let mut has_refractive = false
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      has_refractive = true
    }
  }
  let sky_bg : Float = from_js(js_get(environment, "skyBackground"))
  let star_field : Float = from_js(js_get(environment, "starField"))
  // the background pass draws the sky and the stars; either one calls for it
  let has_sky_bg = sky_bg > 0.0001 || star_field > 0.0001
  let structure = js_get(plan, "spaceTime")
  let has_structure = !js_is_null(structure) && !js_is_undefined(structure)
  let grade_saturation : Float = from_js(js_get(environment, "gradeSaturation"))
  let grade_contrast : Float = from_js(js_get(environment, "gradeContrast"))
  let grade_vignette : Float = from_js(js_get(environment, "gradeVignette"))
  let grade_lift : Float = from_js(js_get(environment, "gradeLift"))
  let grade_gamma : Float = from_js(js_get(environment, "gradeGamma"))
  let grade_gain : Float = from_js(js_get(environment, "gradeGain"))
  let grade_tone : Float = from_js(js_get(environment, "gradeTone"))
  let has_grading = grade_saturation != 1.0F ||
    grade_contrast != 1.0F ||
    grade_vignette != 0.0F ||
    grade_lift != 0.0F ||
    grade_gamma != 1.0F ||
    grade_gain != 1.0F ||
    grade_tone != 0.0F
  let offscreen = renderer.still ||
    has_transmission ||
    has_alpha ||
    has_ao ||
    has_bloom ||
    has_grading ||
    has_ssr ||
    has_volume ||
    has_sky_bg ||
    has_structure ||
    has_lens ||
    has_auto_exposure ||
    has_aa ||
    indirect ||
    temporal
  let linear = offscreen && renderer.hdr
  if renderer.present_only {
    if has_bloom {
      run_bloom(renderer, plan)
    }
    present_scene(
      renderer,
      plan,
      width,
      height,
      has_bloom,
      bloom_strength,
      true,
      filtered=false,
    )
    return
  }
  if !offscreen {
    gl_clear(
      gl,
      gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
    )
  }
  upload_main_frame_uniforms(
    renderer, plan, light_vp, width, height, ao_strength, has_ao, linear,
  )
  gl_active_texture(gl, gl_const(gl, "TEXTURE6"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  gl_active_texture(gl, gl_const(gl, "TEXTURE7"))
  gl_bind_texture(gl, gl_const(gl, "TEXTURE_2D"), to_js(renderer.white_texture))
  if !offscreen {
    for group in groups {
      draw_color_group(renderer, plan, group, 0.0F)
    }
    profile_mark(renderer, "opaque")
  } else {
    ensure_scene_resources(renderer, width, height)
    if linear {
      gl_clear_color(
        gl,
        renderer.linear_clear[0],
        renderer.linear_clear[1],
        renderer.linear_clear[2],
        1.0F,
      )
    }
    let msaa = renderer.msaa_framebuffer
    if !js_is_null(msaa) {
      // occlusion only reaches the diffuse albedo, so the scene's depth has to exist before the scene is shaded
      if has_ao {
        render_depth_prepass(renderer, plan, groups, width, height)
        profile_mark(renderer, "depth")
        if renderer.ssr_depth_texture is Some(depth) {
          run_ssao(renderer, plan, depth)
          profile_mark(renderer, "ao")
        }
        gl_viewport(gl, 0, 0, width, height)
        rebind_main_pass(renderer, false)
      }
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
      gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      gl_bind_texture(
        gl,
        gl_const(gl, "TEXTURE_2D"),
        to_js(renderer.shadow_texture),
      )
      gl_clear(
        gl,
        gl_const(gl, "COLOR_BUFFER_BIT") | gl_const(gl, "DEPTH_BUFFER_BIT"),
      )
      // without float colour targets the scene is drawn tone-mapped, which
      // the structure pass would tone-map once more
      let lens_probe = has_structure && opaque_count > 0 && renderer.hdr
      let probed = lens_probe || indirect
      let mut probe_drawn = false
      let mut table_drawn = false
      if probed {
        probe_drawn = render_gl_probe(
          renderer,
          plan,
          groups,
          opaque_count,
          width,
          height,
          probe_face_size(height, structure=has_structure),
          ao_strength,
          linear~,
        )
        if probe_drawn {
          profile_mark(renderer, "probe")
        }
        if indirect && renderer.scene_table_key != renderer.probe_key {
          render_gl_scene_table(renderer, plan)
          renderer.scene_table_key = renderer.probe_key
          table_drawn = true
          profile_mark(renderer, "sceneTable")
        }
        if probe_drawn || table_drawn {
          // restore the scene's target and viewport before any pass (such as the sky
          // background) draws into it
          gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
          gl_viewport(gl, 0, 0, width, height)
        }
      }
      if !lens_probe && has_sky_bg {
        render_gl_sky_bg(
          renderer, plan, width, height, sky_bg, star_field, linear,
        )
        profile_mark(renderer, "sky")
      }
      if probe_drawn || table_drawn || has_sky_bg {
        rebind_main_pass(renderer, false)
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
        gl_viewport(gl, 0, 0, width, height)
      } else if indirect {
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
        gl_active_texture(gl, gl_const(gl, "TEXTURE0"))
      }
      for index in 0..<opaque_count {
        draw_color_group(renderer, plan, groups[index], 0.0F)
      }
      profile_mark(renderer, "opaque")
      if has_structure {
        // after the scene's own geometry, which has left its depth: the
        // structure passes only where it stands nearer than that geometry does
        render_gl_space_time(
          renderer, plan, width, height, sky_bg, star_field, linear, probed,
        )
        profile_mark(renderer, "structure")
        rebind_main_pass(renderer, false)
      }
      resolve_color(renderer, width, height)
      profile_mark(renderer, "resolve")
      if has_transmission || has_ssr || has_volume {
        resolve_depth(renderer, width, height)
      }
      let reflect_overlay = has_ssr && opaque_count < groups.length()
      let mut switched_refraction = false
      // the far surface of every transmissive volume comes before the first draw that
      // refracts, the overlay's as well as the batch's: drawn later, the overlay read the
      // one the frame before left behind, or on a renderer's first frame the scene's own
      // depth, so that frame differed from every one after it
      if has_transmission && renderer.quality_refraction > 0.5 {
        render_back_depth(renderer, plan, groups, opaque_count, width, height)
        profile_mark(renderer, "backDepth")
      }
      if reflect_overlay {
        if !has_ao {
          render_depth_prepass(renderer, plan, groups, width, height)
          profile_mark(renderer, "depth")
        }
        if has_transmission && renderer.quality_refraction > 0.5 {
          select_main_program(
            renderer,
            true,
            indirect,
            has_shell,
            specular_aa=has_aa,
            cutout=has_cutout,
          )
          upload_main_frame_uniforms(
            renderer, plan, light_vp, width, height, ao_strength, has_ao, linear,
          )
          switched_refraction = true
        }
        render_overlay(renderer, plan, groups, opaque_count, width, height)
      }
      // the trace the replacement reads: the filtered one where the filter ran
      let mut filtered : GlTexture? = None
      if has_ssr && renderer.hdr {
        // a glossy opaque surface is not drawn a second time: its parameters are
        // written once, its reflection is traced at half resolution, and the
        // difference from the analytic sky is added to the scene
        profile_mark(renderer, "resolve")
        render_ssr_params(renderer, plan, groups, opaque_count, width, height)
        profile_mark(renderer, "ssrParams")
        render_ssr_trace(renderer, plan, width, height, reflect_overlay)
        profile_mark(renderer, "ssrTrace")
        if renderer.quality_denoise > 0.5 {
          // the trace's grain is smoothed where the reflection's lobe is wide
          filtered = Some(render_ssr_denoise(renderer, plan, width, height))
          profile_mark(renderer, "ssrDenoise")
        }
        render_ssr_replace(
          renderer,
          plan,
          msaa,
          width,
          height,
          ssr_strength,
          trace=filtered,
        )
        profile_mark(renderer, "ssrReplace")
      }
      gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
      rebind_main_pass(renderer, reflect_overlay)
      if has_ssr && !renderer.hdr {
        // without float colour targets the surface is drawn a second time, as before
        for index in 0..<opaque_count {
          if group_glossy(groups[index]) {
            draw_color_group(renderer, plan, groups[index], ssr_strength)
          }
        }
        profile_mark(renderer, "reflect")
      }
      if has_volume {
        render_volumes(renderer, plan, msaa, width, height)
        rebind_main_pass(renderer, reflect_overlay)
        profile_mark(renderer, "volumes")
      }
      if has_transmission && renderer.quality_refraction > 0.5 {
        gl_bind_framebuffer(gl, gl_const(gl, "FRAMEBUFFER"), msaa)
        gl_viewport(gl, 0, 0, width, height)
        if !switched_refraction {
          select_main_program(
            renderer,
            true,
            indirect,
            has_shell,
            specular_aa=has_aa,
            cutout=has_cutout,
          )
          upload_main_frame_uniforms(
            renderer, plan, light_vp, width, height, ao_strength, has_ao, linear,
          )
        }
        rebind_main_pass(renderer, reflect_overlay)
      }
      // a refractive surface is not traced here: its reflection comes from the
      // buffer, as an opaque surface's does, once the batch has drawn it
      for index in opaque_count..<groups.length() {
        draw_color_group(
          renderer,
          plan,
          groups[index],
          if has_ssr && !group_refractive(groups[index]) {
            ssr_strength
          } else {
            0.0F
          },
        )
      }
      profile_mark(renderer, "transparent")
      if has_ssr && has_refractive {
        render_ssr_replace(
          renderer,
          plan,
          msaa,
          width,
          height,
          ssr_strength,
          transmissive=true,
          trace=filtered,
        )
        profile_mark(renderer, "ssrThrough")
      }
      resolve_color(renderer, width, height)
      profile_mark(renderer, "resolve")
      if temporal {
        run_temporal_gl(renderer, plan, width, height)
      }
      if renderer.still {
        accumulate_frame(renderer, width, height)
      } else {
        if has_lens {
          // the blur reads the frame's depth; the passes before may not have drawn it
          if !has_ao && !reflect_overlay {
            render_depth_prepass(renderer, plan, groups, width, height)
          }
          run_lens_depth(renderer, width, height)
          run_lens(renderer, plan, width, height)
        }
        present_scene(
          renderer,
          plan,
          shown_width,
          shown_height,
          has_bloom,
          bloom_strength,
          linear,
          lens=has_lens,
          temporal~,
        )
      }
    }
  }
  if linear {
    gl_clear_color(gl, 0.025F, 0.035F, 0.06F, 1.0F)
  }
  gl_disable(gl, gl_const(gl, "BLEND"))
  gl_depth_mask(gl, true)
  gl_bind_vao(gl, js_null())
  if temporal {
    // the shift was this frame's alone
    renderer.jitter_x = 0.0
    renderer.jitter_y = 0.0
  }
}

///|
fn render_webgl2_plan(
  renderer : GlRenderer,
  plan : JsValue,
  graph : JsObject,
) -> Unit raise {
  note_colour_space(plan)
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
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
    } else if js_string(pass, "kind") != "probe" {
      // the probe is drawn inside the colour pass, from what that pass set up
      render_color(renderer, plan, light_vp, groups)
    }
  }
}

///|
pub fn create_webgl2_renderer(canvas : JsValue) -> JsValue {
  js_result(Ok(create_renderer(canvas)) catch { error => Err(error) })
}
