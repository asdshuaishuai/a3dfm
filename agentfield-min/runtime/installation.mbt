///|
const INSTALLATION_CACHE_LIMIT : Int32 = 8

///|
extern "js" fn js_delete(object : JsObject, key : String) -> Unit =
  #| (object, key) => { delete object[key]; }

///|
extern "js" fn js_promise_resolve(value : JsValue) -> JsPromise[JsValue] =
  #| (value) => Promise.resolve(value)

///|
extern "js" fn js_promise_reject(error : JsValue) -> JsPromise[JsValue] =
  #| (error) => Promise.reject(error)

///|
priv struct InstallationCache {
  entries : JsObject
  order : Array[String]
  mut current : JsValue
}

///|
fn InstallationCache::new() -> InstallationCache {
  InstallationCache::{
    entries: js_object_new(),
    order: [],
    current: js_null(),
  }
}

///|
fn cache_ensure(
  cache : InstallationCache,
  manifest : JsValue,
  backend : String,
  capacity : Int32,
) -> JsObject raise {
  let hash = js_string(manifest, "hashHex")
  let cached = js_get(to_js(cache.entries), hash)
  if !js_is_undefined(cached) && !js_is_null(cached) {
    let installation : JsObject = from_js(cached)
    cache.current = to_js(installation)
    return installation
  }
  let entity_count = js_int(manifest, "entityCount")
  if entity_count > capacity {
    raise BridgeError("\{backend} installation capacity exceeded")
  }
  let revision = js_int(manifest, "revision")
  let installation = js_object_new()
  js_set(installation, "id", to_js("\{backend}-\{revision}-\{hash}"))
  js_set(installation, "revision", to_js(revision))
  js_set(installation, "hash", to_js(hash))
  js_set(installation, "capacity", to_js(capacity))
  js_set(cache.entries, hash, to_js(installation))
  cache.order.push(hash)
  if cache.order.length() > INSTALLATION_CACHE_LIMIT {
    let oldest = cache.order.remove(0)
    js_delete(cache.entries, oldest)
  }
  cache.current = to_js(installation)
  installation
}

///|
fn cache_prepare(
  cache : InstallationCache,
  manifest : JsValue,
  backend : String,
  capacity : Int32,
) -> JsPromise[JsValue] {
  match
    (Ok(cache_ensure(cache, manifest, backend, capacity)) catch {
      error => Err(error)
    }) {
    Ok(installation) => js_promise_resolve(to_js(installation))
    Err(error) => js_promise_reject(js_error(error.to_string()))
  }
}

///|
fn cache_publish(
  cache : InstallationCache,
  manifest : JsValue,
  backend : String,
  capacity : Int32,
) -> JsValue {
  js_result(
    Ok(cache_ensure(cache, manifest, backend, capacity)) catch {
      error => Err(error)
    },
  )
}

///|
fn cache_retire(cache : InstallationCache, hash : String) -> JsPromise[JsValue] {
  if !js_is_null(cache.current) && js_string(cache.current, "hash") == hash {
    return js_promise_reject(js_error("Cannot retire the active installation"))
  }
  let cached = js_get(to_js(cache.entries), hash)
  let existed = !js_is_undefined(cached) && !js_is_null(cached)
  js_delete(cache.entries, hash)
  for index in 0..<cache.order.length() {
    if cache.order[index] == hash {
      ignore(cache.order.remove(index))
      break
    }
  }
  js_promise_resolve(to_js(existed))
}

///|
fn cache_stats(cache : InstallationCache) -> JsObject {
  let stats = js_object_new()
  js_set(stats, "size", to_js(cache.order.length()))
  js_set(stats, "limit", to_js(INSTALLATION_CACHE_LIMIT))
  js_set(
    stats,
    "currentHash",
    if js_is_null(cache.current) {
      js_null()
    } else {
      to_js(js_string(cache.current, "hash"))
    },
  )
  stats
}
