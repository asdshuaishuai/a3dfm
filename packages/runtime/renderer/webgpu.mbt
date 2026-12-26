///|
fn create_webgpu_renderer_state(
  canvas : JsValue,
  adapter_value : JsValue,
  device_value : JsValue,
) -> JsValue {
  let context_value = gpu_canvas_context(canvas)
  if js_is_null(context_value) || js_is_undefined(context_value) {
    return js_null()
  }
  let device : GpuDevice = from_js(device_value)
  let context : GpuContext = from_js(context_value)
  let format = gpu_preferred_format()
  gpu_configure(context, device, format)
  let shadow_texture = gpu_create_texture(
    device,
    1024,
    1024,
    "depth24plus",
    1,
    0x10 | 0x04,
  )
  let shadow_view = gpu_texture_view(shadow_texture)
  let shadow_sampler = gpu_create_sampler(device)
  let shadow_module = gpu_create_shader_module(device, SHADOW_SHADER)
  let shadow_bind_group_layout = gpu_create_bind_group_layout(
    device,
    shadow_layout_descriptor(),
  )
  let shadow_pipeline_layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(shadow_bind_group_layout),
    ),
  )
  let shadow_pipeline = create_shadow_pipeline(
    device, shadow_module, shadow_pipeline_layout,
  )
  let palette = gpu_create_buffer(device, PALETTE_BYTES, 0x80 | 0x8)
  let light_ramp_fallback = gpu_create_buffer(device, 12, 0x80 | 0x8)
  let fallback_words = js_u32_array_new(3)
  u32_set(fallback_words, 0, 1U)
  u32_set(fallback_words, 1, 1U)
  u32_set(fallback_words, 2, 0x80808080U)
  gpu_queue_write_buffer_u32(device, light_ramp_fallback, 0, fallback_words)
  let lamp_shadow_texture = gpu_create_texture_layers(
    device,
    LAMP_SHADOW_SIZE,
    LAMP_SHADOW_SIZE,
    @core.MAX_LAMPS,
    "depth24plus",
    0x10 | 0x04,
  )
  let lamp_shadow_view = to_js(gpu_texture_view(lamp_shadow_texture))
  let lamp_layer_views = FixedArray::makei(@core.MAX_LAMPS, fn(index) {
    to_js(gpu_texture_view_layer(lamp_shadow_texture, index))
  })
  let shader_module = gpu_create_shader_module(device, main_shader())
  let color_layout = gpu_create_bind_group_layout(
    device,
    bind_group_layout_descriptor(),
  )
  let light_ramp_layout = gpu_create_bind_group_layout(
    device,
    light_ramp_layout_descriptor(),
  )
  let layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_pair_descriptor(color_layout, light_ramp_layout),
    ),
  )
  let outline_layout = gpu_create_bind_group_layout(
    device,
    outline_layout_descriptor(),
  )
  let outline_pipeline_layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(outline_layout),
    ),
  )
  let color = create_color_pipelines(
    device, shader_module, format, layout, false, false,
  )
  let param_pipeline = create_param_pipeline(
    device,
    gpu_create_shader_module(device, param_shader()),
    layout,
  )
  let scene_sampler = gpu_create_sampler_filtered(device, 1, 1)
  let gpu_meshes : Array[WebGpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(
      create_webgpu_mesh(device, js_array_get(to_js(meshes), index), 6),
    )
  }
  let particle_orb_mesh = create_webgpu_mesh(
    device,
    to_js(particle_orb_mesh()),
    6,
  )
  let slots : Array[GpuSlot] = []
  let white_texture = create_gpu_white_texture(device)
  let flat_normal_texture = create_gpu_flat_normal_texture(device)
  for _ in 0..<64 {
    slots.push(create_slot(device, shadow_bind_group_layout, palette))
  }
  let renderer = GpuRenderer::{
    canvas: from_js(canvas),
    device,
    context,
    format,
    gpu_meshes,
    particle_orb_mesh,
    custom_meshes: FixedArray::make(@core.MAX_MESHES + 1, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    white_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_view,
    shadow_sampler,
    shadow_pipeline,
    lamp_shadow_view,
    lamp_layer_views,
    lamp_shadow_data: js_f32_array_new(16),
    palette,
    lamp_shadows: 0.0F,
    lamp_matrices: js_f32_array_new(48),
    features: js_object_new(),
    shader_module,
    pipeline_layout: layout,
    light_ramp_layout,
    outline_layout,
    outline_pipeline_layout,
    light_ramp_fallback,
    color_variants: FixedArray::makei(48, fn(index) {
      if index == 0 {
        Some(color)
      } else {
        None
      }
    }),
    line_pipelines: None,
    outline_module: None,
    outline_pipeline: None,
    outline_hdr_pipeline: None,
    outline_single_pipeline: None,
    quality_indirect: 0.0,
    frame_indirect: false,
    scene_table_key: "",
    param_pipeline,
    scene_sampler,
    slots,
    shadow_layout: shadow_bind_group_layout,
    width: 0,
    height: 0,
    depth_texture: js_null(),
    color_texture: js_null(),
    scene_texture: js_null(),
    depth_view: js_null(),
    color_view: js_null(),
    hdr_color_texture: js_null(),
    hdr_color_view: js_null(),
    sky_view: js_null(),
    sky_key: "",
    sky_model: 0.0F,
    sky_scale: 1.0F,
    ao_view: to_js(white_texture.view),
    ao_key: "white",
    ao_strength: 0.0F,
    quality_ssr: 1.0,
    quality_ao: 1.0,
    quality_bloom: 1.0,
    quality_soft: 1.0,
    quality_parallax: 0.0,
    quality_refraction: 0.0,
    quality_aa: 0.0,
    quality_denoise: 0.0,
    quality_volume_denoise: 0.0,
    quality_ao_bilateral: 0.0,
    volume_resolution: 1.0,
    volume_steps: 48,
    profile_stop: -1,
    profile_step: 0,
    encoder_flushed: false,
    frames_in_flight: 0,
    profile_names: [],
    anisotropy: 1,
    sampler_version: 0,
    haze: 0.0,
    haze_distance: 10.0,
    jitter_x: 0.0,
    jitter_y: 0.0,
    temporal: temporal_state_new(),
    temporal_previous: FixedArray::make(16, 0.0F),
    lens_x: 0.0,
    lens_y: 0.0,
    lens_focus: 1.0,
    still: false,
    still_first: false,
    still_weight: 1.0,
    still_shadows: false,
    probe_key: "",
    probe_face: 0,
    probe_schedule: probe_schedule_new(),
    probe_centre: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    scene_view: js_null(),
    scene_version: 0,
    scene_depth_texture: js_null(),
    scene_depth_view: js_null(),
    back_depth_texture: js_null(),
    back_depth_view: js_null(),
    outline_mask_texture: js_null(),
    outline_mask_view: js_null(),
    outline_mask_ready: false,
    overlay_depth_texture: js_null(),
    overlay_depth_view: js_null(),
    overlay_frame: js_null(),
    overlay_frame_view: js_null(),
    post: create_gpu_post(device, format, shadow_pipeline_layout),
    installation_cache: InstallationCache::new(),
    instance_entries: js_object_new(),
    instance_order: [],
    retired_buffers: [],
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
  js_set(
    features,
    "screenSpaceReflectionModel",
    to_js("specular-cone-half-res"),
  )
  js_set(features, "screenSpaceReflectionMaxRoughness", to_js(0.6F))
  js_set(features, "depthOfField", to_js("thin-lens-gather-half-res"))
  js_set(features, "scatterVolumes", to_js("raymarch-r8-rgba8"))
  js_set(features, "spaceTimeModel", to_js("schwarzschild-null-geodesics"))
  js_set(features, "hdrScene", to_js("rgba16float"))
  js_set(features, "skyIrradiance", to_js("lut-17x32"))
  js_set(features, "lampShadows", to_js("pcf3-512-down"))
  js_set(features, "shadowFit", to_js("visible-content"))
  js_set(features, "clusterCulling", to_js("index-blocks-512"))
  js_set(features, "sceneProbe", to_js("atlas-6-face"))
  js_set(features, "transparentSamples", to_js("single"))
  js_set(features, "autoExposure", to_js("frame-log-average"))
  js_set(features, "linePrimitives", to_js("screen-space-quad"))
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
  js_set(features, "maxAnisotropy", to_js(16))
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
  js_set(features, "toonShading", to_js("half-diffuse-0.9-specular"))
  js_set(features, "outline", to_js("screen-space-backface-shell"))
  js_set(features, "anisotropicSpecular", to_js("ggx-anisotropy"))
  js_set(features, "lightRamp", to_js("direction-threshold-map"))
  js_set(features, "still", to_js("accumulate-rgba16float"))
  js_set(api, "backend", to_js("webgpu"))
  js_set(api, "features", to_js(features))
  js_set(api, "adapterInfo", to_js(webgpu_adapter_info(adapter_value)))
  js_set(api, "device", to_js(device))
  js_set(api, "context", to_js(context))
  js_set(api, "installation", to_js(js_null()))
  js_set(
    api,
    "ensureInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_gpu_custom_meshes(renderer, manifest)
            sync_gpu_custom_textures(renderer, manifest)
            cache_ensure(
              renderer.installation_cache,
              manifest,
              "webgpu",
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
      let pending = prepare_gpu_installation(renderer, manifest)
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
            sync_gpu_custom_meshes(renderer, manifest)
            sync_gpu_custom_textures(renderer, manifest)
            cache_publish(
              renderer.installation_cache,
              manifest,
              "webgpu",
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
      render_webgpu_plan(renderer, plan, resolved) catch {
        error => js_throw(js_error(error.to_string()))
      }
      gpu_frame_mark(renderer)
    }),
  )
  js_set(
    api,
    "framePending",
    to_js(fn() -> Bool { gpu_frame_pending(renderer) }),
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
      render_still(renderer, plan, resolved, samples, aperture, focus) catch {
        error => js_throw(js_error(error.to_string()))
      }
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { gpu_queue_done(renderer.device) }),
  )
  js_set(
    api,
    "benchGaussians",
    to_js(fn(value : JsValue) -> JsPromise[JsValue] {
      gaussian_bench_gpu(renderer, value)
    }),
  )
  js_set(api, "setProfile", to_js(fn(_enabled : Bool) -> Unit {  }))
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
      // the depth the history is rebuilt from: the depth pre-pass, at the pixel
      // centres and without the frame's shift
      js_set(renderer.features, "temporalDepth", to_js("pre-pass-centres"))
      let stride = probe_stride_of(config)
      if stride != renderer.probe_schedule.stride {
        renderer.probe_schedule.stride = stride
        probe_round_reset(renderer.probe_schedule)
        renderer.probe_schedule.base = ""
        renderer.probe_key = ""
      }
      // the pipelines a lever adds are made when the lever turns on, not left to the first
      // draw that would shade with them
      if renderer.quality_refraction > 0.5 ||
        renderer.quality_indirect > 0.5 ||
        renderer.quality_aa > 0.5 {
        ignore(
          color_pipelines_of(
            renderer,
            renderer.quality_refraction > 0.5,
            renderer.quality_indirect > 0.5,
            specular_aa=renderer.quality_aa > 0.5,
          ),
        )
      }
      let level = quality_anisotropy(config, 16)
      if level != renderer.anisotropy {
        apply_gpu_anisotropy(renderer, level)
        publish_gpu_anisotropy(renderer)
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
  js_set(api, "profileReport", to_js(fn() -> JsArray { js_array_new() }))
  js_set(
    api,
    "profilePasses",
    to_js(fn(
      plan : JsValue,
      graph : JsValue,
      frames : Int32,
      other : JsValue,
      other_graph : JsValue,
    ) -> JsPromise[JsValue] {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      let other_plan = if js_is_undefined(other) { js_null() } else { other }
      let resolved_other : JsObject = if js_is_null(other_plan) {
        from_js(js_null())
      } else if js_is_undefined(other_graph) || js_is_null(other_graph) {
        build_render_graph(other)
      } else {
        from_js(other_graph)
      }
      gpu_profile_passes(
        renderer,
        plan,
        resolved,
        frames,
        other=other_plan,
        other_graph=resolved_other,
      )
    }),
  )
  to_js(api)
}

///|

///|
fn quality_anisotropy(config : JsValue, maximum : Int32) -> Int32 {
  let value = js_get(config, "anisotropy")
  if js_is_undefined(value) || js_is_null(value) {
    return 1
  }
  let requested : Float = from_js(value)
  let level = requested.round().to_int()
  if level < 1 {
    1
  } else if level > maximum {
    maximum
  } else {
    level
  }
}

///|
fn quality_volume_resolution(config : JsValue, current : Float) -> Float {
  let value = js_get(config, "volumeResolution")
  if js_is_undefined(value) || js_is_null(value) {
    return current
  }
  let requested : Float = from_js(value)
  requested.clamp(min=0.25F, max=1.0F)
}

///|
fn quality_volume_steps(config : JsValue, current : Int32) -> Int32 {
  let value = js_get(config, "volumeSteps")
  if js_is_undefined(value) || js_is_null(value) {
    return current
  }
  let requested : Float = from_js(value)
  let steps = requested.round().to_int()
  if steps < 16 {
    16
  } else if steps > 128 {
    128
  } else {
    steps
  }
}

///|
fn publish_gpu_anisotropy(renderer : GpuRenderer) -> Unit {
  js_set(renderer.features, "anisotropy", to_js(renderer.anisotropy))
}

///|
// the canvas shows the output size: the plan's own, or the size the history is
// rebuilt at, whichever the frame is drawn for
fn resize_canvas(renderer : GpuRenderer, width : Int32, height : Int32) -> Unit {
  if js_int(to_js(renderer.canvas), "width") == width &&
    js_int(to_js(renderer.canvas), "height") == height {
    return
  }
  js_set(renderer.canvas, "width", to_js(width))
  js_set(renderer.canvas, "height", to_js(height))
}

///|
fn resize_renderer(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if width == renderer.width && height == renderer.height {
    return
  }
  renderer.width = width
  renderer.height = height
  resize_canvas(renderer, width, height)
  if !js_is_null(renderer.depth_texture) {
    let texture : GpuTexture = from_js(renderer.depth_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.color_texture) {
    let texture : GpuTexture = from_js(renderer.color_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.scene_texture) {
    let texture : GpuTexture = from_js(renderer.scene_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.hdr_color_texture) {
    let texture : GpuTexture = from_js(renderer.hdr_color_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.scene_depth_texture) {
    let texture : GpuTexture = from_js(renderer.scene_depth_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.back_depth_texture) {
    let texture : GpuTexture = from_js(renderer.back_depth_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.outline_mask_texture) {
    let texture : GpuTexture = from_js(renderer.outline_mask_texture)
    gpu_texture_destroy(texture)
  }
  for name in [renderer.overlay_depth_texture, renderer.overlay_frame] {
    if !js_is_null(name) {
      let texture : GpuTexture = from_js(name)
      gpu_texture_destroy(texture)
    }
  }
  let depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth24plus",
    4,
    0x10,
  )
  let color_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    renderer.format,
    4,
    0x10,
  )
  let hdr_color_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    4,
    0x10,
  )
  let scene_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    1,
    0x10 | 0x04 | 0x01,
  )
  let scene_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10 | 0x04,
  )
  renderer.depth_texture = to_js(depth_texture)
  renderer.color_texture = to_js(color_texture)
  renderer.scene_texture = to_js(scene_texture)
  renderer.depth_view = to_js(gpu_texture_view(depth_texture))
  renderer.color_view = to_js(gpu_texture_view(color_texture))
  renderer.hdr_color_texture = to_js(hdr_color_texture)
  renderer.hdr_color_view = to_js(gpu_texture_view(hdr_color_texture))
  renderer.scene_view = to_js(gpu_texture_view(scene_texture))
  renderer.scene_depth_texture = to_js(scene_depth_texture)
  renderer.scene_depth_view = to_js(gpu_texture_view(scene_depth_texture))
  // the far surface of every transmissive volume, drawn by the batch's own pre-pass
  let back_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10 | 0x04,
  )
  renderer.back_depth_texture = to_js(back_depth_texture)
  renderer.back_depth_view = to_js(gpu_texture_view(back_depth_texture))
  let outline_mask_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10 | 0x04,
  )
  renderer.outline_mask_texture = to_js(outline_mask_texture)
  renderer.outline_mask_view = to_js(gpu_texture_view(outline_mask_texture))
  renderer.outline_mask_ready = false
  // the reflection source is single-sample, like the WebGL2 one: a copy of the
  // resolved opaque frame, the opaque depth, then the other groups
  let overlay_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10,
  )
  let overlay_frame = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    1,
    0x10 | 0x04 | 0x02,
  )
  renderer.overlay_depth_texture = to_js(overlay_depth_texture)
  renderer.overlay_depth_view = to_js(gpu_texture_view(overlay_depth_texture))
  renderer.overlay_frame = to_js(overlay_frame)
  renderer.overlay_frame_view = to_js(gpu_texture_view(overlay_frame))
  renderer.scene_version = renderer.scene_version + 1
  // the groups bound to the textures that are gone must not be used again: the post
  // targets clear this cache when they are made again, and they keep their size while
  // a frame takes the direct path, so a post pass keyed without the scene version, as
  // the history's is, would hand WebGPU a destroyed view on the next frame of the size
  // it was cached for, and every draw is refused
  renderer.post.groups = js_object_new()
  renderer.post.version = renderer.post.version + 1
}

///|
fn set_vec4(
  data : JsFloat32Array,
  offset : Int32,
  x : Float,
  y : Float,
  z : Float,
  w : Float,
) -> Unit {
  float_set(data, offset, x)
  float_set(data, offset + 1, y)
  float_set(data, offset + 2, z)
  float_set(data, offset + 3, w)
}

///|
fn set_js_vec3(
  data : JsFloat32Array,
  offset : Int32,
  value : JsValue,
  w : Float,
) -> Unit {
  let vector = js_vec3(value)
  set_vec4(data, offset, vector.x, vector.y, vector.z, w)
}

///|
fn set_js_color(
  data : JsFloat32Array,
  offset : Int32,
  color : JsArray,
  w : Float,
) -> Unit {
  set_vec4(
    data,
    offset,
    from_js(js_array_get(to_js(color), 0)),
    from_js(js_array_get(to_js(color), 1)),
    from_js(js_array_get(to_js(color), 2)),
    w,
  )
}

///|
fn set_js_matrix(
  data : JsFloat32Array,
  offset : Int32,
  value : JsValue,
  count : Int32,
) -> Unit {
  let values = js_numbers(value)
  for index in 0..<count {
    float_set(data, offset + index, values[index])
  }
}

///|
// the frame's palettes go up once, before the first pass that skins
fn upload_gpu_palette(renderer : GpuRenderer, plan : JsValue) -> Unit {
  let bones = js_get(plan, "bones")
  if !js_is_null(bones) && !js_is_undefined(bones) && js_array_length(bones) > 0 {
    gpu_queue_write_buffer_float(
      renderer.device,
      renderer.palette,
      0,
      from_js(bones),
    )
  }
}

///|
fn write_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  draw : JsValue,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  ssr : Float,
  linear : Float,
  probe~ : Int32 = -1,
) -> Unit raise {
  let data = slot.data
  let camera = js_get(plan, "camera")
  let light_position = js_get(plan, "light")
  // a probe face puts the eye at the probe's centre, turned to the face,
  // with a focal length of one and a square frame of the face's size
  let face = probe >= 0
  let centre = if face {
    renderer.probe_centre
  } else {
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  }
  let turn = if face { probe_axis(probe) } else { (0.0F, 0.0F, 0.0F) }
  set_js_vec3(data, WGPU_U_POSITION, js_get(draw, "position"), 0.0F)
  set_js_vec3(data, WGPU_U_SCALE, js_get(draw, "scale"), 0.0F)
  set_js_vec3(data, WGPU_U_ROTATION, js_get(draw, "rotation"), 0.0F)
  set_js_color(data, WGPU_U_COLOR, draw_base_color(draw, plan), 1.0F)
  if face {
    float_set(data, WGPU_U_CAMERA_POSITION, centre.x)
    float_set(data, WGPU_U_CAMERA_POSITION + 1, centre.y)
    float_set(data, WGPU_U_CAMERA_POSITION + 2, centre.z)
    float_set(data, WGPU_U_CAMERA_POSITION + 3, 0.0F)
    float_set(data, WGPU_U_CAMERA_TARGET, centre.x + turn.0)
    float_set(data, WGPU_U_CAMERA_TARGET + 1, centre.y + turn.1)
    float_set(data, WGPU_U_CAMERA_TARGET + 2, centre.z + turn.2)
    float_set(data, WGPU_U_CAMERA_TARGET + 3, 0.0F)
  } else {
    set_js_vec3(data, WGPU_U_CAMERA_POSITION, js_get(camera, "position"), 0.0F)
    set_js_vec3(data, WGPU_U_CAMERA_TARGET, js_get(camera, "target"), 0.0F)
  }
  set_js_vec3(
    data,
    WGPU_U_LIGHT_POSITION,
    js_get(light_position, "position"),
    0.0F,
  )
  set_js_color(data, WGPU_U_LIGHT_COLOR, light, 1.0F)
  let width : Int32 = if face {
    renderer.probe_face
  } else {
    from_js(js_get(plan, "width"))
  }
  let height : Int32 = if face {
    renderer.probe_face
  } else {
    from_js(js_get(plan, "height"))
  }
  let environment = js_get(plan, "environment")
  set_vec4(
    data,
    WGPU_U_VIEWPORT,
    Float::from_int(width),
    Float::from_int(height),
    if face {
      1.0F
    } else {
      js_float(camera, "focal")
    },
    js_float(environment, "exposure"),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  set_vec4(data, WGPU_U_MATERIAL, metallic, roughness, emissive, clearcoat)
  let pattern : Int32 = from_js(js_get(draw, "pattern"))
  let pattern_scale : Float = from_js(js_get(draw, "patternScale"))
  set_vec4(
    data,
    WGPU_U_PATTERN,
    Float::from_int(pattern),
    pattern_scale,
    Float::from_int(draw_bone_base(draw)),
    if gpu_renderer_mesh(renderer, draw).coloured {
      1.0F
    } else {
      0.0F
    },
  )
  let ambient_color = linear_color(js_string(environment, "ambientColor"))
  set_vec4(
    data,
    WGPU_U_AMBIENT,
    from_js(js_array_get(to_js(ambient_color), 0)),
    from_js(js_array_get(to_js(ambient_color), 1)),
    from_js(js_array_get(to_js(ambient_color), 2)),
    js_float(environment, "ambientIntensity"),
  )
  for index in 0..<16 {
    float_set(data, WGPU_U_LIGHT_VP + index, float_get(light_vp, index))
  }
  set_vec4(
    data,
    WGPU_U_TEXTURE_FLAGS,
    if js_int(draw, "textureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "normalTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "roughnessTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "emissiveTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  let uv_scale = js_vec2(js_get(draw, "uvScale"))
  let uv_offset = js_vec2(js_get(draw, "uvOffset"))
  set_vec4(
    data,
    WGPU_U_UV_TRANSFORM,
    uv_scale.x,
    uv_scale.y,
    uv_offset.x,
    uv_offset.y,
  )
  float_set(
    data,
    WGPU_U_METALLIC_FLAG,
    if js_int(draw, "metallicTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, WGPU_U_OPACITY, from_js(js_get(draw, "opacity")))
  float_set(data, WGPU_U_TRANSMISSION, from_js(js_get(draw, "transmission")))
  float_set(data, WGPU_U_IOR, from_js(js_get(draw, "ior")))
  float_set(
    data,
    WGPU_U_SKY,
    from_js(js_get(js_get(plan, "environment"), "skyStrength")),
  )
  float_set(data, WGPU_U_ABSORPTION, from_js(js_get(draw, "absorption")))
  // the soft shadows are the scene's own unless the quality lever gives them up
  let scene_softness = from_js(
    js_get(js_get(plan, "environment"), "shadowSoftness"),
  )
  let shadow_softness = scene_softness * renderer.quality_soft
  float_set(data, WGPU_U_SHADOW_SOFTNESS, shadow_softness)
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  for index in 0..<lamp_count {
    let lamp = js_array_get(lamps, index)
    let position = js_vec3(js_get(lamp, "position"))
    let colour = linear_color(js_string(lamp, "color"))
    set_vec4(
      data,
      WGPU_U_FILL + index * 4,
      position.x,
      position.y,
      position.z,
      js_float(lamp, "intensity"),
    )
    set_vec4(
      data,
      WGPU_U_FILL_COLOR + index * 4,
      from_js(js_array_get(to_js(colour), 0)),
      from_js(js_array_get(to_js(colour), 1)),
      from_js(js_array_get(to_js(colour), 2)),
      0.0F,
    )
  }
  float_set(data, WGPU_U_FILL_COUNT, Float::from_int(lamp_count))
  // a probe face has none of what reads the frame itself
  float_set(data, WGPU_U_SSR, if face { 0.0F } else { ssr })
  float_set(data, WGPU_U_LINEAR, linear)
  float_set(data, WGPU_U_SKY_MODEL, renderer.sky_model)
  float_set(data, WGPU_U_SKY_SCALE, renderer.sky_scale)
  float_set(data, WGPU_U_LAMP_SHADOWS, renderer.lamp_shadows)
  float_set(
    data,
    WGPU_U_AO_STRENGTH,
    if face {
      0.0F
    } else {
      renderer.ao_strength
    },
  )
  float_set(data, WGPU_U_SPECULAR, js_float(draw, "specular"))
  float_set(
    data,
    WGPU_U_OPACITY_MODE,
    Float::from_int(opacity_mode_code(js_string(draw, "opacityMode"))),
  )
  float_set(data, WGPU_U_HEIGHT_SCALE, js_float(draw, "heightScale"))
  float_set(
    data,
    WGPU_U_AO_MAP_FLAG,
    if js_int(draw, "aoTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, WGPU_U_JITTER, if face { 0.0F } else { renderer.jitter_x })
  float_set(
    data,
    WGPU_U_JITTER + 1,
    if face {
      0.0F
    } else {
      renderer.jitter_y
    },
  )
  float_set(data, WGPU_U_LENS, if face { 0.0F } else { renderer.lens_x })
  float_set(data, WGPU_U_LENS + 1, if face { 0.0F } else { renderer.lens_y })
  // the lens is off but its focus is not zero: the vertex shader divides by it
  float_set(
    data,
    WGPU_U_LENS + 2,
    if face {
      1.0F
    } else {
      renderer.lens_focus
    },
  )
  float_set(data, WGPU_U_FOG, renderer.haze)
  float_set(data, WGPU_U_FOG + 1, renderer.haze_distance)
  float_set(data, WGPU_U_FOG + 2, 0.0F)
  float_set(data, WGPU_U_FOG + 3, 0.0F)
  float_set(data, WGPU_U_SCATTER, js_float(draw, "scatter"))
  float_set(data, WGPU_U_SRGB, colour_space_of(js_get(plan, "environment")))
  float_set(data, WGPU_U_BRDF, brdf_model_of(js_get(plan, "environment")))
  float_set(
    data,
    WGPU_U_FIELD_SHADOW_ON,
    if field_shadow_count(plan) > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, WGPU_U_PARALLAX_OCCLUSION, renderer.quality_parallax)
  float_set(data, WGPU_U_SHELL, js_float(draw, "shellEdge"))
  float_set(data, WGPU_U_SHELL + 1, js_float(draw, "shellRim"))
  float_set(data, WGPU_U_SHELL + 2, js_float(draw, "lineWidth"))
  float_set(
    data,
    WGPU_U_SHELL + 3,
    if js_int(draw, "lightRampTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, WGPU_U_TOON, Float::from_int(js_int(draw, "shading")))
  float_set(data, WGPU_U_TOON + 1, js_float(draw, "toonSoftness"))
  float_set(data, WGPU_U_TOON + 2, js_float(draw, "anisotropy"))
  float_set(data, WGPU_U_TOON + 3, js_float(draw, "anisotropyRotation"))
  float_set(data, WGPU_U_OUTLINE, js_float(draw, "outlineWidth"))
  let outline_color = linear_color(js_string(draw, "outlineColor"))
  float_set(
    data,
    WGPU_U_OUTLINE + 1,
    from_js(js_array_get(to_js(outline_color), 0)),
  )
  float_set(
    data,
    WGPU_U_OUTLINE + 2,
    from_js(js_array_get(to_js(outline_color), 1)),
  )
  float_set(
    data,
    WGPU_U_OUTLINE + 3,
    from_js(js_array_get(to_js(outline_color), 2)),
  )
  float_set(data, WGPU_U_OUTLINE_PIXELS, Float::from_int(js_int(plan, "width")))
  float_set(
    data,
    WGPU_U_OUTLINE_PIXELS + 1,
    Float::from_int(js_int(plan, "height")),
  )
  float_set(
    data,
    WGPU_U_OUTLINE_PIXELS + 2,
    if draw_outline_masked(draw) {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, WGPU_U_OUTLINE_PIXELS + 3, 0.0F)
  for index in 0..<48 {
    float_set(
      data,
      WGPU_U_LAMP_VP + index,
      float_get(renderer.lamp_matrices, index),
    )
  }
  set_js_matrix(data, WGPU_U_MODEL, js_get(draw, "model"), 16)
  set_js_matrix(data, WGPU_U_NORMAL_MATRIX, js_get(draw, "normalMatrix"), 9)
  gpu_queue_write_buffer_float(renderer.device, slot.buffer, 0, data)
}

///|
fn write_shadow_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  light_vp : JsFloat32Array,
  bone_base : Int32,
  view : Int32,
) -> Unit {
  let data = slot.shadow_data
  for index in 0..<16 {
    float_set(data, index, float_get(light_vp, index))
  }
  float_set(data, 16, Float::from_int(bone_base))
  gpu_queue_write_buffer_float(
    renderer.device,
    slot.shadow_buffer,
    view * SHADOW_SLOT_BYTES,
    data,
  )
}

///|
fn depth_attachment(
  view : JsValue,
  store_op : String,
  load_op~ : String = "clear",
  clear~ : Float = 1.0F,
) -> JsObject {
  let attachment = js_object_new()
  js_set(attachment, "view", to_js(view))
  js_set(attachment, "depthClearValue", to_js(clear))
  js_set(attachment, "depthLoadOp", to_js(load_op))
  js_set(attachment, "depthStoreOp", to_js(store_op))
  attachment
}

///|
// a pass that writes depth only has no colour slot at all. A list of one null is the same
// pass to the specification, but WebKit reads it as a colour attachment, refuses the
// pipeline that has no fragment stage, and the frame's whole submission is lost
fn depth_only_descriptor(depth : JsObject) -> JsObject {
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_new()))
  js_set(descriptor, "depthStencilAttachment", to_js(depth))
  descriptor
}

///|
fn render_webgpu_lamp_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  pass : JsValue,
  lamp : Int32,
  groups : Array[DrawGroup],
) -> Unit raise {
  let descriptor = depth_only_descriptor(
    depth_attachment(
      renderer.lamp_layer_views[lamp],
      js_string(pass, "storeOp"),
    ),
  )
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(render_pass, renderer.shadow_pipeline)
  let matrix = lamp_view_projection(plan, lamp)
  for item in 0..<16 {
    float_set(renderer.lamp_shadow_data, item, float_get(matrix, item))
  }
  for caster in shadow_casters(groups) {
    let group = caster.1
    let draw = group.first
    let slot = draw_slot(renderer, caster.0)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(
      renderer,
      slot,
      renderer.lamp_shadow_data,
      draw_bone_base(draw),
      1 + lamp,
    )
    gpu_pass_set_bind_group_at(
      render_pass,
      0,
      slot.shadow_bind_group,
      (1 + lamp) * SHADOW_SLOT_BYTES,
    )
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines {
      continue
    }
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    gpu_draw_blocks(
      render_pass,
      group,
      @core.CLUSTER_CAST,
      mesh,
      instance.count,
    )
  }
  gpu_pass_end(render_pass)
}

///|
fn render_webgpu_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light_vp : JsFloat32Array,
  pass : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let descriptor = depth_only_descriptor(
    depth_attachment(to_js(renderer.shadow_view), js_string(pass, "storeOp")),
  )
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(render_pass, renderer.shadow_pipeline)
  for caster in shadow_casters(groups) {
    let group = caster.1
    let draw = group.first
    let slot = draw_slot(renderer, caster.0)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(renderer, slot, light_vp, draw_bone_base(draw), 0)
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines {
      continue
    }
    gpu_pass_set_bind_group_at(render_pass, 0, slot.shadow_bind_group, 0)
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    gpu_draw_blocks(
      render_pass,
      group,
      @core.CLUSTER_CAST,
      mesh,
      instance.count,
    )
  }
  gpu_pass_end(render_pass)
}

///|
fn color_attachment(
  view : JsValue,
  resolve : JsValue,
  clear : JsObject,
  load_op : String,
  store_op : String,
) -> JsObject {
  let attachment = js_object_new()
  js_set(attachment, "view", to_js(view))
  if !js_is_null(resolve) {
    js_set(attachment, "resolveTarget", to_js(resolve))
  }
  js_set(attachment, "clearValue", to_js(clear))
  js_set(attachment, "loadOp", to_js(load_op))
  js_set(attachment, "storeOp", to_js(store_op))
  attachment
}

///|
// the pipeline a draw's main pass uses: the parameter pass's, or one of the
// colour sets chosen by blend mode, refraction, indirect light, parallax, specular
// antialiasing, and whether the draw kills fragments (a cutout, a shell)
fn color_pipeline_for(
  renderer : GpuRenderer,
  draw : JsValue,
  mesh : WebGpuMesh,
  param_pass : Bool,
  hdr : Bool,
  single_sample : Bool,
  probe : Int32,
) -> GpuRenderPipeline {
  if param_pass {
    return renderer.param_pipeline
  }
  let blended = if js_string(draw, "opacityMode") == "additive" {
    2
  } else if (js_float(draw, "opacity") < 0.9999 || draw_is_shell(draw)) &&
    js_string(draw, "opacityMode") == "auto" {
    1
  } else {
    0
  }
  let set = if mesh.is_lines {
    line_pipelines_of(renderer)
  } else {
    let refractive = renderer.quality_refraction > 0.5 &&
      js_float(draw, "transmission") > 0.0001
    let indirect = renderer.frame_indirect && probe < 0
    let parallax = renderer.quality_parallax > 0.5 &&
      js_int(draw, "heightTextureId") > 0 &&
      js_float(draw, "heightScale") > 0.0001
    let specular_aa = renderer.quality_aa > 0.5
    // a draw that kills fragments gets a pipeline that holds its discard, and every other
    // draw one that holds none: its fragments are depth-tested before they are shaded
    let cutout = js_string(draw, "opacityMode") == "cutout"
    let shell = draw_is_shell(draw)
    color_pipelines_of(
      renderer,
      refractive,
      indirect,
      parallax~,
      specular_aa~,
      cutout~,
      shell~,
    )
  }
  color_pipeline(set, blended, hdr, single_sample)
}

///|
fn draw_color_range(
  renderer : GpuRenderer,
  render_pass : GpuRenderPassEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  start : Int32,
  end : Int32,
  scene_key : String,
  scene_view : JsValue,
  ssr : Float,
  param_pass : Bool,
  hdr : Bool,
  single_sample~ : Bool = false,
  probe~ : Int32 = -1,
) -> Unit raise {
  for index in start..<end {
    let group = groups[index]
    let draw = group.first
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines && (param_pass || probe >= 0 || mesh.index_count == 0) {
      continue
    }
    let slot = draw_slot(renderer, index)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_uniform(
      renderer,
      slot,
      draw,
      plan,
      light,
      light_vp,
      ssr,
      if hdr {
        1.0F
      } else {
        0.0F
      },
      probe~,
    )
    let main_pipeline = color_pipeline_for(
      renderer, draw, mesh, param_pass, hdr, single_sample, probe,
    )
    let texture = gpu_renderer_texture(renderer, draw)
    let normal = gpu_renderer_normal_texture(renderer, draw)
    let roughness = gpu_renderer_roughness_texture(renderer, draw)
    let emissive = gpu_renderer_emissive_texture(renderer, draw)
    let metallic = gpu_renderer_metallic_texture(renderer, draw)
    let ao_map = gpu_renderer_ao_texture(renderer, draw)
    let height_map = gpu_renderer_height_texture(renderer, draw)
    let light_ramp = gpu_renderer_light_ramp_texture(renderer, draw)
    let main_bind_group = slot_texture_bind_group(
      renderer,
      slot,
      texture,
      normal,
      roughness,
      emissive,
      metallic,
      ao_map,
      height_map,
      scene_key,
      scene_view,
      renderer.scene_sampler,
    )
    gpu_pass_set_bind_group(render_pass, 0, main_bind_group)
    gpu_pass_set_bind_group(
      render_pass,
      1,
      slot_light_ramp_bind_group(renderer, slot, light_ramp),
    )
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    if !param_pass &&
      probe < 0 &&
      !mesh.is_lines &&
      js_float(draw, "outlineWidth") > 0.0F {
      gpu_pass_set_pipeline(
        render_pass,
        ensure_outline_pipeline(renderer, hdr, single_sample),
      )
      gpu_pass_set_bind_group(
        render_pass,
        0,
        slot_outline_bind_group(renderer, slot, renderer.outline_mask_view),
      )
      gpu_draw_blocks(
        render_pass,
        group,
        if probe >= 0 {
          CLUSTER_ALL
        } else {
          @core.CLUSTER_VIEW
        },
        mesh,
        instance.count,
      )
      gpu_pass_set_bind_group(render_pass, 0, main_bind_group)
    }
    gpu_pass_set_pipeline(render_pass, main_pipeline)
    gpu_draw_blocks(
      render_pass,
      group,
      if probe >= 0 {
        CLUSTER_ALL
      } else {
        @core.CLUSTER_VIEW
      },
      mesh,
      instance.count,
    )
  }
}

///|
// the groups the opaque pass draws, counted from the start of the ordered
// list: everything that neither adds, nor blends in the automatic mode below
// full opacity, nor shows the scene behind it
fn opaque_draw_count(groups : Array[DrawGroup]) -> Int32 {
  let mut count = 0
  for group in groups {
    let opacity : Float = from_js(js_get(group.first, "opacity"))
    let transmission : Float = from_js(js_get(group.first, "transmission"))
    let mode = js_string(group.first, "opacityMode")
    if mode != "additive" &&
      !((opacity < 0.9999 || draw_is_shell(group.first)) && mode == "auto") &&
      transmission <= 0.0001 {
      count = count + 1
    }
  }
  count
}

///|
// what every draw of a frame reads from the renderer: the sky's table and the
// aerial perspective, with the occlusion off. The colour pass sets the same
// before its first draw; the probe runs before it
fn prepare_gpu_probe(renderer : GpuRenderer, plan : JsValue) -> Unit {
  let environment = js_get(plan, "environment")
  renderer.haze = from_js(js_get(environment, "haze"))
  renderer.haze_distance = from_js(js_get(environment, "hazeDistance"))
  let sky_table = js_get(plan, "skyTable")
  // the table carries the BRDF's half too, so it is there under the energy
  // model with the hemisphere or a constant for the ambient light
  if js_is_null(sky_table) || js_is_undefined(sky_table) {
    renderer.sky_key = "white"
    renderer.sky_view = to_js(renderer.white_texture.view)
  } else {
    renderer.sky_key = "sky"
    renderer.sky_view = frame_texture_view(renderer, sky_table)
  }
  renderer.sky_model = ambient_model_code(environment)
  renderer.sky_scale = js_float(plan, "skyScale")
  renderer.ao_key = "white"
  renderer.ao_view = to_js(renderer.white_texture.view)
}

///|

///|
// whether the plan carries a space-time structure
fn plan_has_structure(plan : JsValue) -> Bool {
  let structure = js_get(plan, "spaceTime")
  !js_is_null(structure) && !js_is_undefined(structure)
}

///|
// where the scene probe stands: at the structure's centre where there is one, else where
// scene_probe_centre puts it
fn gpu_probe_position(
  renderer : GpuRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> Vec3F {
  if plan_has_structure(plan) {
    return js_vec3(js_get(js_get(plan, "spaceTime"), "position"))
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
// what the probe was drawn for: the scene, its installation, the probe's centre,
// the size of a face and the sampler's anisotropy
fn probe_key_of(
  renderer : GpuRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> String {
  let centre = gpu_probe_position(renderer, plan, groups, opaque_count)
  let snapshot = js_string(plan, "snapshotHashHex")
  let install = js_string(plan, "installHashHex")
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  "\{snapshot}|\{install}|\{centre.x},\{centre.y},\{centre.z}|" +
  "\{face}|\{renderer.anisotropy}"
}

///|
// the scene probe: the opaque scene drawn from the structure's centre into
// six faces of one atlas, by the main program with the eye put at the centre,
// turned to a face and given a focal length of one. The lens is taken to sit
// where the structure is, so what surrounds it is what a bent ray leaves
// toward; a probe from the camera would move the lens to the eye and repeat
// whatever stands in front of the structure beside its own outline. Not drawn
// again while the scene, the centre and the frame are the ones it was drawn
// for. A write to a uniform buffer reaches the GPU before the whole encoder
// runs, so every face is drawn by an encoder of its own and submitted on its
// own; the shadow maps it reads were submitted before this pass began. On a
// stride of one the six faces are one probe (render_webgpu_probe_whole); on a
// round only the faces whose turn this tick is are drawn, each into a face of
// its own that is copied into the atlas (render_webgpu_probe_face)
fn render_webgpu_probe(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  count : Int32,
) -> Unit raise {
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  if renderer.probe_schedule.stride <= 1 {
    let key = probe_key_of(renderer, plan, groups, count)
    render_webgpu_probe_whole(
      renderer, plan, light, light_vp, groups, count, key,
    )
    return
  }
  let tick = js_int(plan, "tick")
  let scene = js_string(plan, "snapshotHashHex")
  let base = probe_base_key(renderer, plan)
  let due : Array[Int32] = []
  for face_index in 0..<PROBE_FACES {
    if probe_face_due(renderer.probe_schedule, face_index, tick, scene, base) {
      due.push(face_index)
    }
  }
  if due.length() == 0 {
    return
  }
  ensure_probe(renderer, face)
  renderer.probe_face = face
  renderer.probe_centre = gpu_probe_position(renderer, plan, groups, count)
  prepare_gpu_probe(renderer, plan)
  for face_index in due {
    render_webgpu_probe_face(
      renderer, plan, light, light_vp, groups, count, face_index, face,
    )
    probe_face_drawn(renderer.probe_schedule, face_index, tick, scene, base)
  }
  renderer.probe_key = probe_round_key(renderer.probe_schedule)
}

///|
// one face of the round: drawn into the face of its own, which the pass clears whole, then
// copied into its place in the atlas, where the other five stay as they are
fn render_webgpu_probe_face(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  count : Int32,
  face_index : Int32,
  face : Int32,
) -> Unit raise {
  ensure_probe_scratch(renderer, face)
  let blank = js_object_new()
  js_set(blank, "r", to_js(0.0F))
  js_set(blank, "g", to_js(0.0F))
  js_set(blank, "b", to_js(0.0F))
  js_set(blank, "a", to_js(0.0F))
  let scene_key = "fallback-\{renderer.scene_version}"
  let attachment = color_attachment(
    renderer.post.probe_scratch.view,
    js_null(),
    blank,
    "clear",
    "store",
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(
      depth_attachment(to_js(renderer.post.probe_scratch_depth.view), "discard"),
    ),
  )
  let encoder = gpu_create_command_encoder(renderer.device)
  let pass = gpu_begin_render_pass(encoder, descriptor)
  draw_color_range(
    renderer,
    pass,
    plan,
    light,
    light_vp,
    groups,
    0,
    count,
    scene_key,
    to_js(renderer.white_texture.view),
    0.0F,
    false,
    true,
    single_sample=true,
    probe=face_index,
  )
  gpu_pass_end(pass)
  // the atlas rows run top-down, as the copy's origins do
  gpu_copy_texture_region(
    encoder,
    renderer.post.probe_scratch.texture,
    renderer.post.probe.texture,
    face_index % 3 * face,
    face_index / 3 * face,
    face,
    face,
  )
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
}

///|
// what a face of the round depends on besides the scene and the tick: the installation, the
// size of a face and the sampler's anisotropy. The centre is not among them
fn probe_base_key(renderer : GpuRenderer, plan : JsValue) -> String {
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  "\{js_string(plan, "installHashHex")}|\{face}|\{renderer.anisotropy}"
}

///|
// whether this frame draws the probe: on a stride of one when what the whole probe was
// drawn for moved, on a round when any face's turn is come
fn gpu_probe_wanted(
  renderer : GpuRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
) -> Bool {
  if renderer.probe_schedule.stride <= 1 {
    return probe_key_of(renderer, plan, groups, opaque_draw_count(groups)) !=
      renderer.probe_key
  }
  probe_any_due(
    renderer.probe_schedule,
    js_int(plan, "tick"),
    js_string(plan, "snapshotHashHex"),
    probe_base_key(renderer, plan),
  )
}

///|

///|
// the six faces at once, for the key the caller found stale
fn render_webgpu_probe_whole(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  count : Int32,
  key : String,
) -> Unit raise {
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  ensure_probe(renderer, face)
  renderer.probe_face = face
  renderer.probe_key = key
  renderer.probe_centre = gpu_probe_position(renderer, plan, groups, count)
  prepare_gpu_probe(renderer, plan)
  let blank = js_object_new()
  js_set(blank, "r", to_js(0.0F))
  js_set(blank, "g", to_js(0.0F))
  js_set(blank, "b", to_js(0.0F))
  js_set(blank, "a", to_js(0.0F))
  let scene_key = "fallback-\{renderer.scene_version}"
  for face_index in 0..<6 {
    // the first face clears the whole atlas; the others keep what is there
    let attachment = color_attachment(
      renderer.post.probe.view,
      js_null(),
      blank,
      if face_index == 0 {
        "clear"
      } else {
        "load"
      },
      "store",
    )
    let descriptor = js_object_new()
    js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
    js_set(
      descriptor,
      "depthStencilAttachment",
      to_js(depth_attachment(to_js(renderer.post.probe_depth.view), "discard")),
    )
    let encoder = gpu_create_command_encoder(renderer.device)
    let pass = gpu_begin_render_pass(encoder, descriptor)
    // the atlas rows run top-down, as the viewport's do
    gpu_pass_set_viewport(
      pass,
      Float::from_int(face_index % 3 * face),
      Float::from_int(face_index / 3 * face),
      Float::from_int(face),
      Float::from_int(face),
    )
    draw_color_range(
      renderer,
      pass,
      plan,
      light,
      light_vp,
      groups,
      0,
      count,
      scene_key,
      to_js(renderer.white_texture.view),
      0.0F,
      false,
      true,
      single_sample=true,
      probe=face_index,
    )
    gpu_pass_end(pass)
    gpu_queue_submit(
      renderer.device,
      js_array_from([to_js(gpu_encoder_finish(encoder))]),
    )
  }
}

///|
fn render_webgpu_color(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  pass : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let clear = js_object_new()
  js_set(clear, "r", to_js(0.025F))
  js_set(clear, "g", to_js(0.035F))
  js_set(clear, "b", to_js(0.06F))
  js_set(clear, "a", to_js(1.0F))
  let linear_clear = js_object_new()
  js_set(linear_clear, "r", to_js(aces_inverse(display_to_linear(0.025F))))
  js_set(linear_clear, "g", to_js(aces_inverse(display_to_linear(0.035F))))
  js_set(linear_clear, "b", to_js(aces_inverse(display_to_linear(0.06F))))
  js_set(linear_clear, "a", to_js(1.0F))
  let load_op = js_string(pass, "loadOp")
  let store_op = js_string(pass, "storeOp")
  let groups = ordered_groups(plan, groups)
  if !renderer.outline_mask_ready {
    let mask_groups : Array[DrawGroup] = []
    for group in groups {
      if draw_outline_masked(group.first) &&
        !gpu_renderer_mesh(renderer, group.first).is_lines {
        mask_groups.push(group)
      }
    }
    if mask_groups.length() > 0 {
      render_webgpu_depth(
        renderer,
        encoder,
        plan,
        mask_groups,
        mask_groups.length(),
        target=renderer.outline_mask_view,
      )
      renderer.outline_mask_ready = true
    }
  }
  let mut has_transmission = false
  for group in groups {
    if js_float(group.first, "transmission") > 0.0001 {
      has_transmission = true
    }
  }
  let opaque_count = opaque_draw_count(groups)
  // the scene's indirect light: the frame's probe was drawn before this pass, so its table
  // can be made, once per probe; set before any path returns
  renderer.frame_indirect = renderer.quality_indirect > 0.5 && opaque_count > 0
  if renderer.frame_indirect && renderer.scene_table_key != renderer.probe_key {
    if gpu_profile_step(renderer, "sceneTable") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_scene_table(renderer, encoder, plan)
    renderer.scene_table_key = renderer.probe_key
  }
  let environment = js_get(plan, "environment")
  let ao_strength : Float = from_js(js_get(environment, "aoStrength")) *
    renderer.quality_ao
  let has_ao = ao_strength > 0.0001
  // set before any path returns: a frame that skips the offscreen path must not keep the last occlusion
  renderer.ao_strength = ao_strength
  renderer.ao_key = if has_ao { "ao" } else { "white" }
  if !has_ao {
    renderer.ao_view = to_js(renderer.white_texture.view)
  }
  let has_overlay = opaque_count < groups.length()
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
  let has_lens = js_float(environment, "aperture") > 0.0001
  let has_auto_exposure = js_float(environment, "autoExposure") > 0.0001
  let has_aa = renderer.quality_aa > 0.5
  let has_volume = js_array_length(js_get(plan, "scatters")) > 0
  let sky_bg : Float = from_js(js_get(environment, "skyBackground"))
  // aerial perspective state, read by write_uniform for every draw of this frame
  renderer.haze = from_js(js_get(environment, "haze"))
  renderer.haze_distance = from_js(js_get(environment, "hazeDistance"))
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
  let mut has_refractive = false
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      has_refractive = true
    }
  }
  let fallback_key = "fallback-\{renderer.scene_version}"
  let sky_table = js_get(plan, "skyTable")
  // the table carries the BRDF's half too, so it is there under the energy
  // model with the hemisphere or a constant for the ambient light
  if js_is_null(sky_table) || js_is_undefined(sky_table) {
    renderer.sky_key = "white"
    renderer.sky_view = to_js(renderer.white_texture.view)
  } else {
    renderer.sky_key = "sky"
    renderer.sky_view = frame_texture_view(renderer, sky_table)
  }
  renderer.sky_model = ambient_model_code(environment)
  renderer.sky_scale = js_float(plan, "skyScale")
  // the declared history, for a plan of this size: it decides before any path returns
  let temporal = temporal_wanted(
    renderer.temporal,
    renderer.still,
    js_int(plan, "width"),
    js_int(plan, "height"),
  )
  if !has_transmission &&
    !has_ao &&
    !has_bloom &&
    !has_grading &&
    !has_ssr &&
    !has_volume &&
    !has_overlay &&
    !has_sky_bg &&
    !has_structure &&
    !has_lens &&
    !has_auto_exposure &&
    !has_aa &&
    !temporal &&
    !renderer.still {
    if gpu_profile_step(renderer, "color") {
      gpu_flush(renderer, encoder)
      return
    }
    let attachment = color_attachment(
      renderer.color_view,
      to_js(gpu_current_texture_view(renderer.context)),
      clear,
      load_op,
      "store",
    )
    let descriptor = js_object_new()
    js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
    js_set(
      descriptor,
      "depthStencilAttachment",
      to_js(depth_attachment(to_js(renderer.depth_view), store_op)),
    )
    let render_pass = gpu_begin_render_pass(encoder, descriptor)
    draw_color_range(
      renderer,
      render_pass,
      plan,
      light,
      light_vp,
      groups,
      0,
      groups.length(),
      fallback_key,
      to_js(renderer.white_texture.view),
      0.0F,
      false,
      false,
    )
    gpu_pass_end(render_pass)
    return
  }
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  ensure_post_targets(renderer, width, height)
  // the occlusion only reaches the diffuse albedo, so it is ready before the scene is shaded
  // with the joint filter the main pass reads the occlusion at its own resolution;
  // the key says which texture, and the full resolution one is made again with
  // every size, so a bind group made for one is not reused for the next
  renderer.ao_view = if has_ao {
    if renderer.quality_ao_bilateral > 0.5 {
      renderer.ao_key = "ao-full-\{width}x\{height}"
      ensure_ao_full_resolution(renderer, width, height)
    } else {
      renderer.ao_key = "ao"
      renderer.post.ao_blur.view
    }
  } else {
    renderer.ao_key = "white"
    to_js(renderer.white_texture.view)
  }
  // the history finds where a pixel stood in the frame before it from the depth
  if has_transmission || has_ao || has_ssr || has_volume || has_lens || temporal {
    if gpu_profile_step(renderer, "depth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_depth(
      renderer,
      encoder,
      plan,
      groups,
      if has_ssr {
        groups.length()
      } else {
        opaque_count
      },
      target=renderer.scene_depth_view,
    )
  }
  if has_ao {
    if gpu_profile_step(renderer, "ao") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ao(renderer, encoder, plan, width, height)
  }
  if gpu_profile_step(renderer, "opaque") {
    gpu_flush(renderer, encoder)
    return
  }
  let scene_attachment = color_attachment(
    renderer.hdr_color_view,
    renderer.scene_view,
    linear_clear,
    "clear",
    "store",
  )
  let scene_descriptor = js_object_new()
  js_set(
    scene_descriptor,
    "colorAttachments",
    to_js(js_array_from([scene_attachment])),
  )
  js_set(
    scene_descriptor,
    "depthStencilAttachment",
    to_js(
      depth_attachment(
        to_js(renderer.depth_view),
        // stored whenever a later pass loads it: the composite's depth test against a
        // discarded attachment is undefined, and a frame with a volume composites too
        if has_transmission || has_overlay || has_volume {
          "store"
        } else {
          store_op
        },
      ),
    ),
  )
  let opaque_pass = gpu_begin_render_pass(encoder, scene_descriptor)
  if has_sky_bg && !has_structure {
    render_webgpu_sky_bg(renderer, opaque_pass, plan, sky_bg, star_field)
  }
  draw_color_range(
    renderer,
    opaque_pass,
    plan,
    light,
    light_vp,
    groups,
    0,
    opaque_count,
    fallback_key,
    to_js(renderer.white_texture.view),
    0.0F,
    false,
    true,
  )
  if has_structure {
    // after the scene's own geometry, which has left its depth: the structure
    // passes only where it stands nearer than that geometry does
    render_webgpu_space_time(
      renderer,
      opaque_pass,
      plan,
      sky_bg,
      star_field,
      opaque_count > 0,
    )
  }
  gpu_pass_end(opaque_pass)
  if has_transmission && renderer.quality_refraction > 0.5 {
    // the far surface of every transmissive volume, before the batch reads it
    if gpu_profile_step(renderer, "backDepth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_back_depth(renderer, encoder, plan, groups, opaque_count)
  }
  let mut final_view = renderer.scene_view
  let mut final_key = "scene"
  let scene_key = "scene-\{renderer.scene_version}"
  let reflect_overlay = has_ssr && opaque_count < groups.length()
  let reflect_key = if reflect_overlay {
    "overlay-\{renderer.scene_version}"
  } else {
    scene_key
  }
  let reflect_view = if reflect_overlay {
    renderer.overlay_frame_view
  } else {
    renderer.scene_view
  }
  if reflect_overlay {
    if gpu_profile_step(renderer, "overlay") {
      gpu_flush(renderer, encoder)
      return
    }
    gpu_copy_texture_to_texture(
      encoder,
      renderer.scene_texture,
      renderer.overlay_frame,
      width,
      height,
    )
    render_webgpu_depth(
      renderer,
      encoder,
      plan,
      groups,
      opaque_count,
      target=renderer.overlay_depth_view,
    )
    let overlay_attachment = color_attachment(
      renderer.overlay_frame_view,
      js_null(),
      clear,
      "load",
      "store",
    )
    let overlay_descriptor = js_object_new()
    js_set(
      overlay_descriptor,
      "colorAttachments",
      to_js(js_array_from([overlay_attachment])),
    )
    js_set(
      overlay_descriptor,
      "depthStencilAttachment",
      // stored, not discarded: the reflection's parameter pass tests the opaque
      // depth against this afterwards, and a discarded attachment is undefined
      to_js(
        depth_attachment(
          to_js(renderer.overlay_depth_view),
          "store",
          load_op="load",
        ),
      ),
    )
    let overlay_pass = gpu_begin_render_pass(encoder, overlay_descriptor)
    draw_color_range(
      renderer,
      overlay_pass,
      plan,
      light,
      light_vp,
      groups,
      opaque_count,
      groups.length(),
      scene_key,
      renderer.scene_view,
      0.0F,
      false,
      true,
      single_sample=true,
    )
    gpu_pass_end(overlay_pass)
  }
  // the trace the replacement reads: the filtered one where the filter runs
  let mut filtered : JsValue? = None
  if has_ssr {
    // a glossy opaque surface is not drawn a second time: its parameters are
    // written once at the depth of the pre-pass, its reflection is traced at half
    // resolution, and the difference from the analytic sky is added to the scene
    if gpu_profile_step(renderer, "ssrParams") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_params(
      renderer,
      encoder,
      plan,
      light,
      light_vp,
      groups,
      opaque_count,
      if reflect_overlay {
        renderer.overlay_depth_view
      } else {
        renderer.scene_depth_view
      },
    )
    if gpu_profile_step(renderer, "ssrTrace") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_trace(
      renderer, encoder, plan, light, reflect_view, reflect_key, ssr_strength,
    )
    if renderer.quality_denoise > 0.5 {
      if gpu_profile_step(renderer, "ssrDenoise") {
        gpu_flush(renderer, encoder)
        return
      }
      // the trace's grain is smoothed where the reflection's lobe is wide
      filtered = Some(render_webgpu_ssr_denoise(renderer, encoder, plan))
    }
    if gpu_profile_step(renderer, "ssrReplace") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_replace(
      renderer,
      encoder,
      plan,
      light,
      reflect_key,
      ssr_strength,
      trace_view=filtered,
    )
    if !(has_transmission || has_overlay || has_volume) {
      // nothing else is drawn into the scene: resolve what is there
      let resolve_attachment = color_attachment(
        renderer.hdr_color_view,
        renderer.post.final_frame.view,
        clear,
        "load",
        "store",
      )
      let resolve_descriptor = js_object_new()
      js_set(
        resolve_descriptor,
        "colorAttachments",
        to_js(js_array_from([resolve_attachment])),
      )
      gpu_pass_end(gpu_begin_render_pass(encoder, resolve_descriptor))
    }
    final_view = renderer.post.final_frame.view
    final_key = "final"
  }
  if has_volume {
    if gpu_profile_step(renderer, "volume") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_volumes(
      renderer,
      encoder,
      plan,
      invert4(light_view_projection_words(plan)),
    )
  }
  if has_transmission || has_overlay || has_volume {
    if gpu_profile_step(renderer, "composite") {
      gpu_flush(renderer, encoder)
      return
    }
    let composite_attachment = color_attachment(
      renderer.hdr_color_view,
      renderer.post.final_frame.view,
      clear,
      "load",
      "store",
    )
    let composite_descriptor = js_object_new()
    js_set(
      composite_descriptor,
      "colorAttachments",
      to_js(js_array_from([composite_attachment])),
    )
    js_set(
      composite_descriptor,
      "depthStencilAttachment",
      to_js(
        depth_attachment(to_js(renderer.depth_view), store_op, load_op="load"),
      ),
    )
    let transparent_pass = gpu_begin_render_pass(encoder, composite_descriptor)
    // a refractive surface is not traced here: its reflection comes from the buffer,
    // as an opaque surface's does, once this pass has drawn it
    for index in opaque_count..<groups.length() {
      draw_color_range(
        renderer,
        transparent_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        reflect_key,
        reflect_view,
        if has_ssr && !group_refractive(groups[index]) {
          ssr_strength
        } else {
          0.0F
        },
        false,
        true,
      )
    }
    gpu_pass_end(transparent_pass)
    final_view = renderer.post.final_frame.view
    final_key = "final"
    if has_ssr && has_refractive {
      if gpu_profile_step(renderer, "ssrThrough") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_ssr_replace(
        renderer,
        encoder,
        plan,
        light,
        reflect_key,
        ssr_strength,
        transmissive=true,
        trace_view=filtered,
      )
    }
  }
  // what the frame presents: the scene as it was drawn, or the history's rebuild of
  // it at the output size; bloom and the lens are gathered from the scene as it was
  // drawn, at the plan's size
  let mut shown_view = final_view
  let mut shown_key = final_key
  if temporal {
    if gpu_profile_step(renderer, "temporal") {
      gpu_flush(renderer, encoder)
      return
    }
    let (view, key) = render_webgpu_temporal(
      renderer, encoder, plan, final_view, final_key, width, height,
    )
    shown_view = view
    shown_key = key
  }
  if renderer.still {
    // one sample of a still frame: its linear colour joins the accumulation, nothing is presented
    post_write(renderer, POST_PASS_ACCUMULATE, [renderer.still_weight])
    let white = to_js(renderer.white_texture.view)
    run_post_pass(
      renderer,
      encoder,
      renderer.post.accumulate_pipeline,
      POST_PASS_ACCUMULATE,
      post_textures(
        renderer,
        "accumulate-\{final_key}",
        final_view,
        white,
        white,
        white,
        white,
        white_view(renderer),
      ),
      renderer.post.accumulate.view,
      if renderer.still_first {
        "clear"
      } else {
        "load"
      },
      "store",
    )
    return
  }
  if has_lens {
    if gpu_profile_step(renderer, "lensDepth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_lens_depth(renderer, encoder)
    if gpu_profile_step(renderer, "dof") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_dof(renderer, encoder, plan, final_view, final_key)
  }
  if has_bloom {
    if gpu_profile_step(renderer, "bloom") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_bloom(
      renderer,
      encoder,
      final_view,
      final_key,
      from_js(js_get(environment, "bloomThreshold")),
    )
  }
  if gpu_profile_step(renderer, "present") {
    gpu_flush(renderer, encoder)
    return
  }
  // a frame rebuilt from jittered samples needs no edge filter over it
  render_webgpu_present(
    renderer,
    encoder,
    plan,
    shown_view,
    to_js(gpu_current_texture_view(renderer.context)),
    load_op,
    "store",
    0.0F,
    bloom_strength,
    shown_key,
    lens=has_lens,
    filtered=!temporal,
  )
}

///|
// frames submitted but not yet off the GPU; a page that renders on requestAnimationFrame
// fills the browser's queue faster than a slow GPU drains it and is then blocked
// for the whole queue at once, so it asks framePending before the next frame
fn gpu_frame_mark(renderer : GpuRenderer) -> Unit {
  renderer.frames_in_flight = renderer.frames_in_flight + 1
  gpu_frame_done(renderer.device, fn() {
    renderer.frames_in_flight = renderer.frames_in_flight - 1
  })
}

///|
fn gpu_frame_pending(renderer : GpuRenderer) -> Bool {
  renderer.frames_in_flight >= 2
}

///|
fn gpu_flush(renderer : GpuRenderer, encoder : GpuCommandEncoder) -> Unit {
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
  renderer.encoder_flushed = true
}

///|
// Prefix timing: every pass counts one step; when the profiler's stop is
// reached the frame ends there, so the difference between two prefixes that
// each waited for the GPU is the cost of the pass between them.
fn gpu_profile_step(renderer : GpuRenderer, name : String) -> Bool {
  if renderer.profile_stop < 0 {
    return false
  }
  renderer.profile_step = renderer.profile_step + 1
  if renderer.profile_step > renderer.profile_stop {
    return true
  }
  if renderer.profile_step == renderer.profile_names.length() + 1 {
    renderer.profile_names.push(name)
  }
  false
}

///|
priv struct GpuProfileRun {
  renderer : GpuRenderer
  plan : JsValue
  graph : JsObject
  // a second plan of the scene one step on, with null for none: it takes the odd frames
  other : JsValue
  other_graph : JsObject
  names : Array[String]
  totals : Array[Float]
  // the runs of PROFILE_BATCH frames counted for every prefix
  count : Int32
  mut baseline : Float
  // the prefix the frames stop at, the rounds of all of them counted so far, and the
  // frames drawn
  mut prefix : Int32
  mut frame : Int32
  mut turn : Int32
}

///|

///|
// the frames of one run of a prefix: submitted one after the other and waited for once, so
// that the GPU is kept busy (an integrated GPU's clocks drop between frames that each wait
// for it) and the round trip is a run's share of a frame
const PROFILE_BATCH : Int32 = 8

///|
// Prefix timing: every pass counts its runs; when the profiler's stop is reached the frame
// ends there, so the difference between two prefixes that each waited for the GPU is the cost
// of the pass between them. The prefixes take their runs in turn, round after round: what
// still drifts over seconds (an integrated GPU's clocks) then lands on every pass alike.
fn gpu_profile_next(run : GpuProfileRun) -> JsPromise[JsValue] {
  if run.frame > run.count {
    run.renderer.profile_stop = -1
    let frames = Float::from_int(run.count * PROFILE_BATCH)
    let frame_total = run.totals[run.names.length() - 1] / frames
    // prefix 0 is an empty submission: the round trip to the GPU that every
    // prefix pays, taken off the first pass
    let baseline = run.baseline / frames
    let passes : Array[JsObject] = []
    for index in 0..<run.names.length() {
      let before = if index == 0 {
        baseline
      } else {
        run.totals[index - 1] / frames
      }
      let entry = js_object_new()
      js_set(entry, "name", to_js(run.names[index]))
      js_set(entry, "ms", to_js(run.totals[index] / frames - before))
      passes.push(entry)
    }
    let report = js_object_new()
    js_set(report, "frameMs", to_js(frame_total))
    // what an empty frame costs to submit and hear back from: the round trip to the GPU,
    // which is no work of the frame's and is named so a reader can take it off a frame
    js_set(report, "baseline", to_js(baseline))
    js_set(report, "passes", to_js(js_array_from(passes)))
    return js_promise_resolve(to_js(report))
  }
  run.renderer.profile_step = 0
  run.renderer.profile_stop = run.prefix
  let started = performance_now()
  let mut failure = ""
  for _ in 0..<PROFILE_BATCH {
    // what a frame draws for a scene that changed (the probe, the scene's table) is then in
    // every frame but the first, as it is in a scene that plays
    let (plan, graph) = if !js_is_null(run.other) && run.turn % 2 == 1 {
      (run.other, run.other_graph)
    } else {
      (run.plan, run.graph)
    }
    run.turn = run.turn + 1
    failure = gpu_profile_render(run.renderer, plan, graph)
    if failure != "" {
      run.renderer.profile_stop = -1
      return js_promise_reject(js_error(failure))
    }
  }
  js_promise_then(
    to_js(gpu_queue_done(run.renderer.device)),
    fn(_ : JsValue) -> JsValue {
      // the first round of runs warms the caches up and is not counted
      if run.frame > 0 {
        let spent = performance_now() - started
        if run.prefix == 0 {
          run.baseline = run.baseline + spent
        } else {
          run.totals[run.prefix - 1] = run.totals[run.prefix - 1] + spent
        }
      }
      run.prefix = run.prefix + 1
      if run.prefix > run.names.length() {
        run.prefix = 0
        run.frame = run.frame + 1
      }
      let next = gpu_profile_next(run)
      to_js(next)
    },
    fn(error : JsValue) -> JsValue {
      run.renderer.profile_stop = -1
      js_throw(error)
      js_undefined()
    },
  )
}

///|
fn gpu_profile_render(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
) -> String {
  let failure = try {
    render_webgpu_plan(renderer, plan, graph)
    ""
  } catch {
    error => error.to_string()
  }
  failure
}

///|
fn gpu_profile_passes(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
  frames : Int32,
  other~ : JsValue = js_null(),
  other_graph~ : JsObject,
) -> JsPromise[JsValue] {
  // the runs counted for every prefix, from the frames asked for
  let count = if frames < 16 { 2 } else if frames > 64 { 8 } else { frames / 8 }
  renderer.profile_names.clear()
  renderer.profile_step = 0
  renderer.profile_stop = -1
  // the plan the names are found by has to follow a frame of the other one, or the scene
  // would not count as changed and the passes only a changed scene draws would stay unnamed
  let mut failure = ""
  if !js_is_null(other) {
    failure = gpu_profile_render(renderer, other, other_graph)
  }
  if failure == "" {
    renderer.profile_stop = 999
    failure = gpu_profile_render(renderer, plan, graph)
  }
  renderer.profile_stop = -1
  if failure != "" {
    return js_promise_reject(js_error(failure))
  }
  let names : Array[String] = []
  for name in renderer.profile_names {
    names.push(name)
  }
  renderer.profile_stop = -1
  let totals : Array[Float] = []
  for _ in 0..<names.length() {
    totals.push(0.0F)
  }
  gpu_profile_next(GpuProfileRun::{
    renderer,
    plan,
    graph,
    other,
    other_graph,
    names,
    totals,
    count,
    baseline: 0.0F,
    prefix: 0,
    frame: 0,
    turn: 0,
  })
}

///|
fn render_still(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
  samples : Int32,
  aperture : Float,
  focus : Float,
) -> Unit raise {
  let count = if samples < 1 { 1 } else if samples > 64 { 64 } else { samples }
  if count == 1 && aperture <= 0.0 {
    render_webgpu_plan(renderer, plan, graph)
    return
  }
  renderer.still = true
  renderer.still_weight = 1.0 / Float::from_int(count)
  for sample in 1..<=count {
    renderer.still_first = sample == 1
    // the shadow maps do not depend on the sample, so only the first one renders them
    renderer.still_shadows = sample == 1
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
    render_webgpu_plan(renderer, plan, graph)
  }
  renderer.still = false
  renderer.still_first = false
  renderer.still_shadows = false
  renderer.jitter_x = 0.0
  renderer.jitter_y = 0.0
  renderer.lens_x = 0.0
  renderer.lens_y = 0.0
  renderer.lens_focus = 1.0
  // bloom and present run once over the mean
  let environment = js_get(plan, "environment")
  let bloom = js_float(environment, "bloomStrength") * renderer.quality_bloom
  let encoder = gpu_create_command_encoder(renderer.device)
  if bloom > 0.0001 {
    render_webgpu_bloom(
      renderer,
      encoder,
      renderer.post.accumulate.view,
      "still",
      js_float(environment, "bloomThreshold"),
    )
  }
  render_webgpu_present(
    renderer,
    encoder,
    plan,
    renderer.post.accumulate.view,
    to_js(gpu_current_texture_view(renderer.context)),
    "clear",
    "store",
    0.0F,
    bloom,
    "still",
    filtered=false,
  )
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
}

///|
fn render_webgpu_plan(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
) -> Unit raise {
  note_colour_space(plan)
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  resize_renderer(renderer, width, height)
  // the canvas shows the output size the history is rebuilt at, where there is one
  let temporal = temporal_wanted(
    renderer.temporal,
    renderer.still,
    width,
    height,
  )
  if temporal {
    resize_canvas(
      renderer,
      renderer.temporal.output_width,
      renderer.temporal.output_height,
    )
  } else {
    resize_canvas(renderer, width, height)
  }
  let mut encoder = gpu_create_command_encoder(renderer.device)
  renderer.encoder_flushed = false
  renderer.outline_mask_ready = false
  let light_color : String = from_js(js_get(js_get(plan, "light"), "color"))
  let light = linear_color(light_color)
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  renderer.lamp_shadows = from_js(
    js_get(js_get(plan, "environment"), "lampShadows"),
  )
  for lamp in 0..<lamp_count {
    let matrix = lamp_view_projection(plan, lamp)
    for item in 0..<16 {
      float_set(
        renderer.lamp_matrices,
        lamp * 16 + item,
        float_get(matrix, item),
      )
    }
  }
  js_set(
    renderer.features,
    "shadowLights",
    to_js(if renderer.lamp_shadows > 0.0001 && lamp_count > 0 { 4 } else { 1 }),
  )
  upload_gpu_palette(renderer, plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      if renderer.still && !renderer.still_shadows {
        continue
      }
      if gpu_profile_step(renderer, "shadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_shadow(renderer, encoder, plan, light_vp, pass, groups)
    } else if js_string(pass, "kind") == "lampShadow" {
      if renderer.still && !renderer.still_shadows {
        continue
      }
      if gpu_profile_step(renderer, "lampShadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_lamp_shadow(
        renderer,
        encoder,
        plan,
        pass,
        js_int(pass, "lamp"),
        groups,
      )
    } else if js_string(pass, "kind") == "fieldShadow" {
      if gpu_profile_step(renderer, "fieldShadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_field_shadow(renderer, encoder, plan)
    } else if js_string(pass, "kind") == "probe" {
      if gpu_profile_step(renderer, "probe") {
        gpu_flush(renderer, encoder)
        return
      }
      // the shadow maps the probe reads are in the encoder: it goes to the GPU
      // before the probe's own encoders, and the frame goes on in a new one.
      // Only when the probe is drawn again: a frame that keeps the probe keeps
      // its one submission too
      if gpu_probe_wanted(renderer, plan, groups) {
        let ordered = ordered_groups(plan, groups)
        let count = opaque_draw_count(ordered)
        if count > 0 {
          gpu_flush(renderer, encoder)
          render_webgpu_probe(renderer, plan, light, light_vp, ordered, count)
          encoder = gpu_create_command_encoder(renderer.device)
          renderer.encoder_flushed = false
        }
      }
    } else {
      // the probe of the scene's indirect light where no structure asks for one: the
      // opaque scene from the centre of what the frame shows, in small faces, by encoders
      // of its own before the frame's colour pass, as the structure's is
      if renderer.quality_indirect > 0.5 && !plan_has_structure(plan) {
        let ordered = ordered_groups(plan, groups)
        let count = opaque_draw_count(ordered)
        if count > 0 && gpu_probe_wanted(renderer, plan, ordered) {
          if gpu_profile_step(renderer, "probe") {
            gpu_flush(renderer, encoder)
            return
          }
          gpu_flush(renderer, encoder)
          render_webgpu_probe(renderer, plan, light, light_vp, ordered, count)
          encoder = gpu_create_command_encoder(renderer.device)
          renderer.encoder_flushed = false
        }
      }
      if temporal {
        // whether the history starts over is decided before anything is drawn, so
        // the shaded frame is sampled at the first of the rules' places in a pixel
        // whenever it is a film's first frame; the depth laid down first follows it,
        // and the history is rebuilt from where each sample truly was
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
      render_webgpu_color(
        renderer, encoder, plan, light, light_vp, pass, groups,
      )
      if temporal {
        // the shift was this frame's alone
        renderer.jitter_x = 0.0
        renderer.jitter_y = 0.0
      }
    }
  }
  if renderer.encoder_flushed {
    return
  }
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
}

///|
pub fn create_webgpu_renderer(canvas : JsValue) -> JsPromise[JsValue] {
  webgpu_create_ffi(canvas, fn(
    canvas_value : JsValue,
    adapter_value : JsValue,
    device_value : JsValue,
  ) -> JsValue {
    create_webgpu_renderer_state(canvas_value, adapter_value, device_value)
  })
}
