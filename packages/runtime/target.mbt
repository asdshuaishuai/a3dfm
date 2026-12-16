///|
// Which of the engine's two builds these bytes are. The one that needs WasmGC
// has array and struct types in its type section; the other has function types
// only. The section is walked as the format lays it out: sections of an id, a
// size and a body, and inside the type section the types one by one, each a
// plain one or one that names the types it extends, alone or in a group
pub fn engine_target(bytes : Bytes) -> String {
  let mut at = 8
  let read = fn() -> Int32 {
    let mut value = 0
    let mut shift = 0
    let mut more = true
    while more {
      if at >= bytes.length() {
        return -1
      }
      let byte = bytes[at].to_int()
      at += 1
      value = value | ((byte & 0x7F) << shift)
      more = (byte & 0x80) != 0
      shift += 7
    }
    value
  }
  let byte = fn() -> Int32 {
    if at >= bytes.length() {
      -1
    } else {
      let held = bytes[at].to_int()
      at += 1
      held
    }
  }
  // a value type: a number, a vector, or a reference with the heap type after it
  let value_type = fn() -> Unit {
    let tag = byte()
    if tag == 0x63 || tag == 0x64 {
      ignore(read())
    }
  }
  // a storage type: a value type, or a packed one
  let storage_type = fn() -> Unit {
    if at < bytes.length() &&
      (bytes[at].to_int() == 0x78 || bytes[at].to_int() == 0x77) {
      at += 1
    } else {
      value_type()
    }
  }
  // one type, by the tag it opens with; true for an array or a struct, the two
  // kinds only WasmGC has
  let comptype = fn(tag : Int32) -> Bool {
    if tag == 0x60 {
      for _ in 0..<read() {
        value_type()
      }
      for _ in 0..<read() {
        value_type()
      }
      false
    } else if tag == 0x5E {
      storage_type()
      at += 1
      true
    } else if tag == 0x5F {
      for _ in 0..<read() {
        storage_type()
        at += 1
      }
      true
    } else {
      true
    }
  }
  let subtype = fn() -> Bool {
    let tag = byte()
    if tag == 0x50 || tag == 0x4F {
      for _ in 0..<read() {
        ignore(read())
      }
      comptype(byte())
    } else {
      comptype(tag)
    }
  }
  while at + 1 < bytes.length() {
    let id = byte()
    let size = read()
    if id < 0 || size < 0 {
      return "wasm"
    }
    let end = at + size
    if id == 1 {
      for _ in 0..<read() {
        if at < bytes.length() && bytes[at].to_int() == 0x4E {
          at += 1
          for _ in 0..<read() {
            if subtype() {
              return "wasm-gc"
            }
          }
        } else if subtype() {
          return "wasm-gc"
        }
      }
      return "wasm"
    }
    at = end
  }
  "wasm"
}
