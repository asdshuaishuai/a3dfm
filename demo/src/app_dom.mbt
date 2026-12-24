///|
extern "js" fn document_query(selector : String) -> JsObject =
  #| (selector) => document.querySelector(selector)

///|
// what a meta tag of the page says, with a base kept ending in a slash
extern "js" fn meta_base(name : String) -> String =
  #| (name) => {
  #|   const meta = document.querySelector(`meta[name="${name}"]`);
  #|   const content = meta && meta.content ? meta.content : "./";
  #|   return content.endsWith("/") ? content : `${content}/`;
  #| }

///|
extern "js" fn url_query_param(name : String) -> String =
  #| (name) => {
  #|   try {
  #|     return new URLSearchParams(window.location.search).get(name) || "";
  #|   } catch (_) {
  #|     return "";
  #|   }
  #| }

///|
extern "js" fn parse_frame_size(text : String) -> JsObject =
  #| (text) => {
  #|   const match = /^(\d+)x(\d+)$/.exec(text || "");
  #|   return match ? { width: Number(match[1]), height: Number(match[2]) } : { width: 0, height: 0 };
  #| }

///|
extern "js" fn canvas_client_size(canvas : JsObject) -> JsObject =
  #| (canvas) => {
  #|   if (!canvas) return { width: 0, height: 0 };
  #|   return { width: canvas.clientWidth || 0, height: canvas.clientHeight || 0 };
  #| }

///|
extern "js" fn window_device_pixel_ratio() -> Float =
  #| () => window.devicePixelRatio || 1

///|
extern "js" fn window_on_resize(callback : () -> Unit) -> Unit =
  #| (callback) => window.addEventListener("resize", callback)

///|
extern "js" fn document_query_all(selector : String) -> JsArray =
  #| (selector) => Array.from(document.querySelectorAll(selector))

///|
extern "js" fn dom_set_text(element : JsObject, value : String) -> Unit =
  #| (element, value) => { if (element) element.textContent = value; }

///|
extern "js" fn dom_set_dataset(
  element : JsObject,
  key : String,
  value : String,
) -> Unit =
  #| (element, key, value) => { if (element) element.dataset[key] = value; }

///|
extern "js" fn dom_get_dataset(element : JsObject, key : String) -> String =
  #| (element, key) => (element && element.dataset && element.dataset[key]) || ""

///|
extern "js" fn dom_set_attr(
  element : JsObject,
  name : String,
  value : String,
) -> Unit =
  #| (element, name, value) => { if (element) element.setAttribute(name, value); }

///|
extern "js" fn dom_set_value(element : JsObject, value : String) -> Unit =
  #| (element, value) => { if (element) element.value = value; }

///|
extern "js" fn dom_get_float(element : JsObject, fallback : Float) -> Float =
  #| (element, fallback) => {
  #|   if (!element) return fallback;
  #|   const parsed = Number.parseFloat(element.value);
  #|   return Number.isFinite(parsed) ? parsed : fallback;
  #| }

///|
extern "js" fn dom_get_int(element : JsObject, fallback : Int32) -> Int32 =
  #| (element, fallback) => {
  #|   if (!element) return fallback;
  #|   const parsed = Number.parseInt(element.value, 10);
  #|   return Number.isFinite(parsed) ? parsed : fallback;
  #| }

///|
extern "js" fn dom_on(
  element : JsObject,
  name : String,
  callback : (JsValue) -> Unit,
) -> Unit =
  #| (element, name, callback) => { if (element) element.addEventListener(name, callback); }

///|
extern "js" fn dom_on_passive_false(
  element : JsObject,
  name : String,
  callback : (JsValue) -> Unit,
) -> Unit =
  #| (element, name, callback) => { if (element) element.addEventListener(name, callback, { passive: false }); }

///|
extern "js" fn event_prevent_default(event : JsValue) -> Unit =
  #| (event) => event.preventDefault()

///|
extern "js" fn event_button(event : JsValue) -> Int32 =
  #| (event) => event.button

///|
extern "js" fn event_client_x(event : JsValue) -> Float =
  #| (event) => event.clientX

///|
extern "js" fn event_client_y(event : JsValue) -> Float =
  #| (event) => event.clientY

///|
extern "js" fn event_alt_key(event : JsValue) -> Bool =
  #| (event) => event.altKey

///|
extern "js" fn event_shift_key(event : JsValue) -> Bool =
  #| (event) => event.shiftKey

///|
extern "js" fn event_delta_y(event : JsValue) -> Float =
  #| (event) => event.deltaY

///|
extern "js" fn event_pointer_id(event : JsValue) -> Int32 =
  #| (event) => event.pointerId

///|
extern "js" fn canvas_set_pointer_capture(
  canvas : JsObject,
  pointer_id : Int32,
) -> Unit =
  #| (canvas, pointerId) => canvas.setPointerCapture(pointerId)

///|
extern "js" fn canvas_rect(canvas : JsObject) -> JsObject =
  #| (canvas) => {
  #|   const rect = canvas.getBoundingClientRect();
  #|   return { left: rect.left, top: rect.top, width: rect.width, height: rect.height };
  #| }

///|
extern "js" fn canvas_replace(canvas : JsObject) -> JsObject =
  #| (canvas) => {
  #|   const fresh = canvas.cloneNode(false);
  #|   canvas.replaceWith(fresh);
  #|   return fresh;
  #| }

///|
extern "js" fn window_set_agentfield(value : JsValue) -> Unit =
  #| (value) => { window.agentfield = value; }

///|
extern "js" fn console_error(value : JsValue) -> Unit =
  #| (value) => console.error(value)

///|
extern "js" fn console_warn(text : String) -> Unit =
  #| (text) => console.warn(text)

///|
extern "js" fn js_error_message(value : JsValue) -> String =
  #| (value) => value instanceof Error ? value.message : String(value)

///|
extern "js" fn js_clone_object(value : JsValue) -> JsObject =
  #| (value) => ({ ...value })

///|
extern "js" fn fixed2(value : Float) -> String =
  #| (value) => value.toFixed(2)

///|
extern "js" fn fixed3(value : Float) -> String =
  #| (value) => value.toFixed(3)

///|
extern "js" fn png_delivery_ffi(
  canvas : JsObject,
  complete : (JsObject) -> JsValue,
) -> JsPromise[JsValue] =
  #| async (canvas, complete) => {
  #|   const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
  #|   if (!blob) throw new Error("PNG encoding failed");
  #|   const bytes = new Uint8Array(await blob.arrayBuffer());
  #|   const digest = await crypto.subtle.digest("SHA-256", bytes);
  #|   const sha256 = Array.from(new Uint8Array(digest)).map((value) => value.toString(16).padStart(2, "0")).join("");
  #|   return complete({ blob, bytes, mime: blob.type, sha256 });
  #| }

///|
// a WebGL2 canvas hands its drawing to the compositor at the end of the task that drew
// it and keeps none, so its image is taken in that task; the digest is made after
extern "js" fn png_capture_ffi(canvas : JsObject) -> JsObject =
  #| (canvas) => {
  #|   const url = canvas.toDataURL("image/png");
  #|   const bytes = Uint8Array.from(atob(url.slice(url.indexOf(",") + 1)), (value) => value.charCodeAt(0));
  #|   return { blob: new Blob([bytes], { type: "image/png" }), bytes, mime: "image/png" };
  #| }

///|
extern "js" fn png_digest_ffi(
  delivery : JsObject,
  complete : (JsObject) -> JsValue,
) -> JsPromise[JsValue] =
  #| async (delivery, complete) => {
  #|   const digest = await crypto.subtle.digest("SHA-256", delivery.bytes);
  #|   delivery.sha256 = Array.from(new Uint8Array(digest)).map((value) => value.toString(16).padStart(2, "0")).join("");
  #|   return complete(delivery);
  #| }

///|
extern "js" fn download_file(blob : JsValue, filename : String) -> Unit =
  #| (blob, filename) => {
  #|   const url = URL.createObjectURL(blob);
  #|   const anchor = document.createElement("a");
  #|   anchor.href = url;
  #|   anchor.download = filename;
  #|   anchor.click();
  #|   setTimeout(() => URL.revokeObjectURL(url), 1000);
  #| }

///|
extern "js" fn js_is_true(value : JsValue) -> Bool =
  #| (value) => value === true

///|
extern "js" fn request_frame(callback : () -> Unit) -> Unit =
  #| (callback) => { requestAnimationFrame(() => callback()); }

///|
extern "js" fn js_set_body_scene(value : String) -> Unit =
  #| (value) => { document.body.dataset.scene = value; }

///|
extern "js" fn canvas_data_url(canvas : JsObject) -> String =
  #| (canvas) => canvas.toDataURL("image/png")

///|
extern "js" fn sheet_clear(container : JsObject) -> Unit =
  #| (container) => { if (container) container.replaceChildren(); }

///|
extern "js" fn sheet_show(
  container : JsObject,
  url : String,
  caption : String,
) -> Unit =
  #| (container, url, caption) => {
  #|   if (!container) return;
  #|   const figure = document.createElement("figure");
  #|   const image = document.createElement("img");
  #|   image.src = url;
  #|   image.alt = caption;
  #|   const label = document.createElement("figcaption");
  #|   label.textContent = caption;
  #|   figure.append(image, label);
  #|   container.append(figure);
  #| }
