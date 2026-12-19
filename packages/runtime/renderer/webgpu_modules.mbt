///|
// Every module the WebGPU renderer creates, by the name its text is known by:
// what the `wgsl` check compiles. A module is not always a literal any more —
// the struct of the uniform block is generated from its table — so the check
// reads what the renderer will hand over, not what a line of source says
pub fn wgsl_shaders() -> Array[(String, String)] {
  [
    ("SHADER", main_shader()),
    ("SHADOW_SHADER", SHADOW_SHADER),
    ("SCENE_TABLE_SHADER", SCENE_TABLE_SHADER),
    ("PARAM_SHADER", param_shader()),
    ("LINE_SHADER", line_shader()),
    ("OUTLINE_SHADER", outline_shader()),
    ("POST_SHADER", POST_SHADER),
    ("VOLUME_SHADER", VOLUME_SHADER),
    ("SSR_SHADER", ssr_shader),
    ("SSR_DENOISE_SHADER", SSR_DENOISE_SHADER),
    ("AO_BILATERAL_SHADER", AO_BILATERAL_SHADER),
    ("VOLUME_DENOISE_SHADER", VOLUME_DENOISE_SHADER),
    ("TEMPORAL_SHADER", TEMPORAL_SHADER),
    ("GAUSSIAN_WGSL", GAUSSIAN_WGSL),
  ]
}
