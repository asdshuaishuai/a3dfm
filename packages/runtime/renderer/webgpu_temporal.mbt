///|
// The declared history on WebGPU, the WebGL2 pass's twin: the shaded frame, at
// the plan's size, is lifted to the output size and mixed with the frame before
// it where that frame shows the same point of the scene. What comes out is what
// the frame presents and what the next frame reads, so the two output-size
// targets change roles every frame and nothing is copied
fn ensure_temporal_gpu_targets(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  width : Int32,
  height : Int32,
) -> Unit {
  let first = renderer.post.temporal_first
  let second = renderer.post.temporal_second
  if first.width == width &&
    first.height == height &&
    second.width == width &&
    second.height == height {
    return
  }
  destroy_target(renderer.post.temporal_first)
  destroy_target(renderer.post.temporal_second)
  renderer.post.temporal_first = create_target(
    renderer.device,
    width,
    height,
    "rgba16float",
  )
  renderer.post.temporal_second = create_target(
    renderer.device,
    width,
    height,
    "rgba16float",
  )
  // a target's content is undefined until it is drawn, and the first frame reads
  // the history it has not got: both start empty
  for target in [renderer.post.temporal_first, renderer.post.temporal_second] {
    let pass = gpu_begin_render_pass(
      encoder,
      post_descriptor(target.view, "clear", "store"),
    )
    gpu_pass_end(pass)
  }
  // the groups made for the targets that are gone must not be used again
  renderer.post.groups = js_object_new()
  renderer.post.version = renderer.post.version + 1
}

///|
// One frame of the history. The frame is drawn into the target the frame before
// this one did not write, reading that one as the history. What comes back is the
// target it wrote, for the frame to present, and a key that says which of the two
// it is: a pass that reads it binds its view, and the groups are cached by key
fn render_webgpu_temporal(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  source : JsValue,
  source_key : String,
  width : Int32,
  height : Int32,
) -> (JsValue, String) {
  let state = renderer.temporal
  let shown_width = state.output_width
  let shown_height = state.output_height
  ensure_temporal_gpu_targets(renderer, encoder, shown_width, shown_height)
  // the frame's place in its film was settled before the frame was drawn
  let weight = temporal_weight(state)
  let projection = camera_view_projection(plan)
  let words : Array[Float] = []
  for index in 0..<16 {
    words.push(float_get(projection, index))
  }
  let inverse = invert4(words)
  // the frame before this one drew the world from where it stood then
  let values : Array[Float] = []
  for index in 0..<16 {
    values.push(renderer.temporal_previous[index])
  }
  for index in 0..<16 {
    values.push(inverse[index])
  }
  values.push(1.0F / Float::from_int(width))
  values.push(1.0F / Float::from_int(height))
  values.push(renderer.jitter_x)
  values.push(renderer.jitter_y)
  values.push(weight)
  post_write(renderer, POST_PASS_TEMPORAL, values)
  for index in 0..<16 {
    renderer.temporal_previous[index] = float_get(projection, index)
  }
  // the history is the target written last
  let history_second = renderer.post.temporal_history_second
  let (frame, history, mark) = if history_second {
    (renderer.post.temporal_first, renderer.post.temporal_second, "b")
  } else {
    (renderer.post.temporal_second, renderer.post.temporal_first, "a")
  }
  renderer.post.temporal_history_second = !history_second
  let white = white_view(renderer)
  run_post_pass(
    renderer,
    encoder,
    renderer.post.temporal_pipeline,
    POST_PASS_TEMPORAL,
    post_textures(
      renderer,
      "temporal-\{source_key}-\{mark}",
      source,
      white,
      white,
      white,
      white,
      history.view,
    ),
    frame.view,
    "clear",
    "store",
  )
  (frame.view, "temporal-\{source_key}-\{mark}")
}
