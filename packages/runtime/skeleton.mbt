///|
fn skeleton_part_valid(part : String) -> Bool {
  bone_parts().contains(part)
}

///|
fn skeleton_joint_valid(joint : String) -> Bool {
  joint == "revolute" ||
  joint == "continuous" ||
  joint == "prismatic" ||
  joint == "screw"
}

///|
fn skeleton_id_exists(entities : JsArray, id : Int32) -> Bool {
  let list = to_js(entities)
  for index in 0..<js_array_length(list) {
    if js_int(js_array_get(list, index), "id") == id {
      return true
    }
  }
  false
}

///|
fn skeleton_id_listed(ids : Array[Int32], id : Int32) -> Bool {
  for item in ids {
    if item == id {
      return true
    }
  }
  false
}

///|
fn skeleton_name_listed(names : Array[String], name : String) -> Bool {
  for item in names {
    if item == name {
      return true
    }
  }
  false
}

///|
fn skeleton_from_config(
  state : EngineState,
  value : JsValue,
) -> Result[Skeleton, Int32] {
  let config = config_object(value)
  let target = cfg_int(config, "target", 0)
  if target == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let list = js_get(to_js(config), "bones")
  if !js_is_array(list) {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let limit = @core.budget_skin_bones(wasm_asset_budget(state.exports))
  let count = js_array_length(list)
  if count < 1 || count > limit {
    return Err(@core.ERR_CAPACITY)
  }
  let observation = observe_state(state, true)
  let entities = observation.entities
  if !skeleton_id_exists(entities, target) {
    return Err(@core.ERR_NOT_FOUND)
  }
  let bones : Array[SkeletonBone] = []
  let ids : Array[Int32] = []
  let names : Array[String] = []
  for index in 0..<count {
    let entry = js_array_get(list, index)
    let id = js_int(entry, "id")
    if id == outside_every_range {
      return Err(@core.ERR_INVALID_VALUE)
    }
    if id < 1 || !skeleton_id_exists(entities, id) {
      return Err(@core.ERR_NOT_FOUND)
    }
    if skeleton_id_listed(ids, id) {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let name = js_string_or(js_get(entry, "name"), "")
    if name.length() == 0 || skeleton_name_listed(names, name) {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let part = js_string_or(js_get(entry, "part"), "other")
    if !skeleton_part_valid(part) {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let parent = js_int(entry, "parent")
    if parent == outside_every_range {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let joint_value = js_get(entry, "joint")
    let mut joint = ""
    let mut axis = Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
    let mut limit_low = 0.0F
    let mut limit_high = 0.0F
    let mut pitch = 0.0F
    let mut has_joint = false
    if !(js_is_undefined(joint_value) || js_is_null(joint_value)) {
      let joint_config = config_object(joint_value)
      joint = js_string_or(js_get(to_js(joint_config), "type"), "")
      if !skeleton_joint_valid(joint) {
        return Err(@core.ERR_INVALID_VALUE)
      }
      axis = config_vec3(joint_config, "axis", axis)
      limit_low = js_float_or(js_get(to_js(joint_config), "min"), 0.0F)
      limit_high = js_float_or(js_get(to_js(joint_config), "max"), 0.0F)
      if joint != "continuous" && limit_low > limit_high {
        return Err(@core.ERR_INVALID_VALUE)
      }
      if joint == "screw" {
        pitch = js_float_or(js_get(to_js(joint_config), "pitch"), 0.25F)
        if pitch < -4.0F || pitch > 4.0F {
          return Err(@core.ERR_INVALID_VALUE)
        }
      }
      has_joint = true
    }
    bones.push(SkeletonBone::{
      id,
      parent,
      name,
      part,
      joint,
      axis,
      limit_low,
      limit_high,
      pitch,
      has_joint,
    })
    ids.push(id)
    names.push(name)
  }
  for bone in bones {
    if bone.parent != 0 && !skeleton_id_listed(ids, bone.parent) {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let mut cursor = bone.parent
    let mut steps = 0
    while cursor != 0 && steps <= bones.length() {
      if cursor == bone.id {
        return Err(@core.ERR_INVALID_VALUE)
      }
      let mut next = 0
      for other in bones {
        if other.id == cursor {
          next = other.parent
        }
      }
      cursor = next
      steps += 1
    }
    if steps > bones.length() {
      return Err(@core.ERR_INVALID_VALUE)
    }
  }
  Ok(Skeleton::{ target, bones, })
}

///|
fn skeleton_bone_position(entities : JsArray, id : Int32) -> Vec3F {
  let list = to_js(entities)
  for index in 0..<js_array_length(list) {
    let entity = js_array_get(list, index)
    if js_int(entity, "id") == id {
      let position = js_get(entity, "position")
      return Vec3F::{
        x: js_float_or(js_get(position, "x"), 0.0F),
        y: js_float_or(js_get(position, "y"), 0.0F),
        z: js_float_or(js_get(position, "z"), 0.0F),
      }
    }
  }
  Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
}

///|
fn skeleton_segment_distance(
  point : Vec3F,
  head : Vec3F,
  tail : Vec3F,
) -> Float {
  let dx = tail.x - head.x
  let dy = tail.y - head.y
  let dz = tail.z - head.z
  let length2 = dx * dx + dy * dy + dz * dz
  let mut t = 0.0F
  if length2 > 0.000001F {
    t = (
        (point.x - head.x) * dx +
        (point.y - head.y) * dy +
        (point.z - head.z) * dz
      ) /
      length2
    if t < 0.0F {
      t = 0.0F
    } else if t > 1.0F {
      t = 1.0F
    }
  }
  let x = head.x + dx * t
  let y = head.y + dy * t
  let z = head.z + dz * t
  let ax = point.x - x
  let ay = point.y - y
  let az = point.z - z
  (ax * ax + ay * ay + az * az).sqrt()
}

///|
fn skeleton_bone_points(
  bones : Array[SkeletonBone],
  entities : JsArray,
) -> (Array[Vec3F], Array[Array[Vec3F]]) {
  let heads : Array[Vec3F] = []
  let tails : Array[Array[Vec3F]] = []
  for bone in bones {
    let head = skeleton_bone_position(entities, bone.id)
    heads.push(head)
    let children : Array[Vec3F] = []
    for other in bones {
      if other.parent == bone.id {
        children.push(skeleton_bone_position(entities, other.id))
      }
    }
    if children.length() == 0 {
      children.push(head)
    }
    tails.push(children)
  }
  (heads, tails)
}

///|
fn skeleton_bone_distance(
  point : Vec3F,
  bone_index : Int32,
  heads : Array[Vec3F],
  tails : Array[Array[Vec3F]],
) -> Float {
  let head = heads[bone_index]
  let mut best = skeleton_segment_distance(point, head, head)
  for tail in tails[bone_index] {
    let distance = skeleton_segment_distance(point, head, tail)
    if distance < best {
      best = distance
    }
  }
  best
}

///|
fn skeleton_probe_percentile(values : Array[Float], fraction : Float) -> Float {
  if values.length() == 0 {
    return 0.0F
  }
  values.sort()
  let at = (Float::from_int(values.length() - 1) * fraction).to_int()
  values[at]
}

///|
fn skeleton_probe_rotate(
  px : Float,
  py : Float,
  pz : Float,
  centre_x : Float,
  centre_y : Float,
  centre_z : Float,
  axis_x : Float,
  axis_y : Float,
  axis_z : Float,
  cosine : Float,
  sine : Float,
) -> (Float, Float, Float) {
  let vx = px - centre_x
  let vy = py - centre_y
  let vz = pz - centre_z
  let projection = vx * axis_x + vy * axis_y + vz * axis_z
  let cross_x = axis_y * vz - axis_z * vy
  let cross_y = axis_z * vx - axis_x * vz
  let cross_z = axis_x * vy - axis_y * vx
  (
    centre_x +
    vx * cosine +
    cross_x * sine +
    axis_x * projection * (1.0F - cosine),
    centre_y +
    vy * cosine +
    cross_y * sine +
    axis_y * projection * (1.0F - cosine),
    centre_z +
    vz * cosine +
    cross_z * sine +
    axis_z * projection * (1.0F - cosine),
  )
}

///|
fn skeleton_probe_report(
  bones : Array[SkeletonBone],
  heads : Array[Vec3F],
  vertices_value : JsValue,
  indices_value : JsValue,
  skin_indices : Array[Int32],
  skin_weights : Array[Float],
  vertex_count : Int32,
) -> (Int32, Float, Float) {
  let bone_count = bones.length()
  let has_child = Array::make(bone_count, false)
  for bone in bones {
    if bone.parent != 0 {
      for index in 0..<bone_count {
        if bones[index].id == bone.parent {
          has_child[index] = true
        }
      }
    }
  }
  let positions : Array[Float] = []
  for index in 0..<(vertex_count * 8) {
    positions.push(js_float_or(js_array_get(vertices_value, index), 0.0F))
  }
  let mesh_indices = to_js(indices_value)
  let stretch : Array[Float] = []
  let rigid : Array[Float] = []
  let mut rotations = 0
  for candidate in 0..<bone_count {
    if !bones[candidate].has_joint || !has_child[candidate] {
      continue
    }
    let ancestor = bones[candidate].id
    let subtree = Array::make(bone_count, false)
    for index in 0..<bone_count {
      let mut parent = bones[index].parent
      let mut inside = bones[index].id == ancestor
      while parent != 0 && !inside {
        if parent == ancestor {
          inside = true
        } else {
          let mut next = 0
          for other in 0..<bone_count {
            if bones[other].id == parent {
              next = bones[other].parent
            }
          }
          if next == parent {
            parent = 0
          } else {
            parent = next
          }
        }
      }
      subtree[index] = inside
    }
    let share = Array::make(vertex_count, 0.0F)
    for vertex in 0..<vertex_count {
      let mut value = 0.0F
      for slot in 0..<4 {
        let weight = skin_weights[vertex * 4 + slot]
        if weight > 0.0F {
          let bone = skin_indices[vertex * 4 + slot]
          if bone >= 0 && bone < bone_count && subtree[bone] {
            value += weight
          }
        }
      }
      share[vertex] = value
    }
    let axis = bones[candidate].axis
    let (axis_x, axis_y, axis_z) = (axis.x, axis.y, axis.z)
    let axis_length = (axis_x * axis_x + axis_y * axis_y + axis_z * axis_z).sqrt()
    let (ux, uy, uz) = if axis_length < 0.0000001F {
      (0.0F, 1.0F, 0.0F)
    } else {
      (axis_x / axis_length, axis_y / axis_length, axis_z / axis_length)
    }
    let head = heads[candidate]
    for sign in [1.0F, -1.0F] {
      let cosine = 0.8660254F
      let sine = 0.5F * sign
      let shift : Array[Float] = []
      for vertex in 0..<vertex_count {
        let base = vertex * 8
        let (px, py, pz) = (
          positions[base],
          positions[base + 1],
          positions[base + 2],
        )
        let (rx, ry, rz) = skeleton_probe_rotate(
          px,
          py,
          pz,
          head.x,
          head.y,
          head.z,
          ux,
          uy,
          uz,
          cosine,
          sine,
        )
        let amount = share[vertex]
        shift.push((rx - px) * amount)
        shift.push((ry - py) * amount)
        shift.push((rz - pz) * amount)
      }
      for triangle in 0..<(js_array_length(mesh_indices) / 3) {
        let a = js_whole(js_array_get(mesh_indices, triangle * 3))
        let b = js_whole(js_array_get(mesh_indices, triangle * 3 + 1))
        let c = js_whole(js_array_get(mesh_indices, triangle * 3 + 2))
        for pair in [(a, b), (b, c), (c, a)] {
          let first = pair.0
          let second = pair.1
          if first < 0 ||
            first >= vertex_count ||
            second < 0 ||
            second >= vertex_count {
            continue
          }
          let ax = positions[first * 8]
          let ay = positions[first * 8 + 1]
          let az = positions[first * 8 + 2]
          let bx = positions[second * 8]
          let by = positions[second * 8 + 1]
          let bz = positions[second * 8 + 2]
          let bind = ((bx - ax) * (bx - ax) +
          (by - ay) * (by - ay) +
          (bz - az) * (bz - az)).sqrt()
          if bind < 0.000001F {
            continue
          }
          let probe = ((bx + shift[second * 3] - ax - shift[first * 3]) *
          (bx + shift[second * 3] - ax - shift[first * 3]) +
          (by + shift[second * 3 + 1] - ay - shift[first * 3 + 1]) *
          (by + shift[second * 3 + 1] - ay - shift[first * 3 + 1]) +
          (bz + shift[second * 3 + 2] - az - shift[first * 3 + 2]) *
          (bz + shift[second * 3 + 2] - az - shift[first * 3 + 2])).sqrt()
          let error = (probe / bind - 1.0F).abs()
          stretch.push(error)
          let first_share = share[first]
          let second_share = share[second]
          if (first_share < 0.001F && second_share < 0.001F) ||
            (first_share > 0.999F && second_share > 0.999F) {
            rigid.push(error)
          }
        }
      }
      rotations += 1
    }
  }
  (
    rotations,
    skeleton_probe_percentile(stretch, 0.99F),
    skeleton_probe_percentile(rigid, 0.99F),
  )
}

///|
fn skeleton_zero_ints(count : Int32) -> Array[Int32] {
  let values : Array[Int32] = []
  for _ in 0..<count {
    values.push(0)
  }
  values
}

///|
fn skeleton_zero_floats(count : Int32) -> Array[Float] {
  let values : Array[Float] = []
  for _ in 0..<count {
    values.push(0.0F)
  }
  values
}

///|
fn skeleton_find(parent : Array[Int32], start : Int32) -> Int32 {
  let mut root = start
  while parent[root] != root {
    root = parent[root]
  }
  let mut cursor = start
  while parent[cursor] != cursor {
    let next = parent[cursor]
    parent[cursor] = root
    cursor = next
  }
  root
}

///|
// the connected components of a mesh: two vertices that share an edge of any
// triangle are in one component. A weight may not cross from one to another;
// that is the air-gap gate B1 asks for.
fn skeleton_components(
  indices_value : JsArray,
  vertex_count : Int32,
) -> (Array[Int32], Int32) {
  let indices = to_js(indices_value)
  let parent : Array[Int32] = []
  for index in 0..<vertex_count {
    parent.push(index)
  }
  for triangle in 0..<(js_array_length(indices) / 3) {
    let a = js_whole(js_array_get(indices, triangle * 3))
    let b = js_whole(js_array_get(indices, triangle * 3 + 1))
    let c = js_whole(js_array_get(indices, triangle * 3 + 2))
    let ra = skeleton_find(parent, a)
    let rb = skeleton_find(parent, b)
    if ra != rb {
      parent[rb] = ra
    }
    let rc = skeleton_find(parent, c)
    let rd = skeleton_find(parent, a)
    if rc != rd {
      parent[rd] = rc
    }
  }
  let roots : Array[Int32] = []
  let component_of = skeleton_zero_ints(vertex_count)
  for vertex in 0..<vertex_count {
    let root = skeleton_find(parent, vertex)
    let mut id = -1
    for index in 0..<roots.length() {
      if roots[index] == root {
        id = index
      }
    }
    if id < 0 {
      id = roots.length()
      roots.push(root)
    }
    component_of[vertex] = id
  }
  (component_of, roots.length())
}

///|
fn skeleton_adjacency(
  indices_value : JsArray,
  vertex_count : Int32,
) -> Array[Array[Int32]] {
  let indices = to_js(indices_value)
  let neighbours : Array[Array[Int32]] = []
  for _ in 0..<vertex_count {
    neighbours.push([])
  }
  for triangle in 0..<(js_array_length(indices) / 3) {
    let a = js_whole(js_array_get(indices, triangle * 3))
    let b = js_whole(js_array_get(indices, triangle * 3 + 1))
    let c = js_whole(js_array_get(indices, triangle * 3 + 2))
    for pair in [(a, b), (b, c), (c, a)] {
      neighbours[pair.0].push(pair.1)
    }
  }
  neighbours
}

///|
fn skeleton_heap_push(
  heap_distance : Array[Float],
  heap_vertex : Array[Int32],
  distance : Float,
  vertex : Int32,
) -> Unit {
  heap_distance.push(distance)
  heap_vertex.push(vertex)
  let mut at = heap_distance.length() - 1
  while at > 0 {
    let parent = (at - 1) / 2
    if heap_distance[parent] <= heap_distance[at] {
      break
    }
    let swap_distance = heap_distance[parent]
    heap_distance[parent] = heap_distance[at]
    heap_distance[at] = swap_distance
    let swap_vertex = heap_vertex[parent]
    heap_vertex[parent] = heap_vertex[at]
    heap_vertex[at] = swap_vertex
    at = parent
  }
}

///|
fn skeleton_heap_pop(
  heap_distance : Array[Float],
  heap_vertex : Array[Int32],
) -> (Float, Int32) {
  let distance = heap_distance[0]
  let vertex = heap_vertex[0]
  let last_distance = heap_distance.pop().unwrap()
  let last_vertex = heap_vertex.pop().unwrap()
  let length = heap_distance.length()
  if length > 0 {
    heap_distance[0] = last_distance
    heap_vertex[0] = last_vertex
    let mut at = 0
    while true {
      let left = at * 2 + 1
      if left >= length {
        break
      }
      let right = left + 1
      let mut small = left
      if right < length && heap_distance[right] < heap_distance[left] {
        small = right
      }
      if heap_distance[at] <= heap_distance[small] {
        break
      }
      let swap_distance = heap_distance[at]
      heap_distance[at] = heap_distance[small]
      heap_distance[small] = swap_distance
      let swap_vertex = heap_vertex[at]
      heap_vertex[at] = heap_vertex[small]
      heap_vertex[small] = swap_vertex
      at = small
    }
  }
  (distance, vertex)
}

///|
fn skeleton_geodesic_distances(
  seeds : Array[Int32],
  neighbours : Array[Array[Int32]],
  vertex_count : Int32,
  positions : Array[Float],
) -> Array[Float] {
  let distances = Array::make(vertex_count, 1.0e9F)
  let heap_distance : Array[Float] = []
  let heap_vertex : Array[Int32] = []
  for seed in seeds {
    if seed >= 0 && seed < vertex_count {
      distances[seed] = 0.0F
      skeleton_heap_push(heap_distance, heap_vertex, 0.0F, seed)
    }
  }
  while heap_vertex.length() > 0 {
    let (distance, vertex) = skeleton_heap_pop(heap_distance, heap_vertex)
    if distance > distances[vertex] {
      continue
    }
    for edge in 0..<neighbours[vertex].length() {
      let other = neighbours[vertex][edge]
      let dx = positions[other * 8] - positions[vertex * 8]
      let dy = positions[other * 8 + 1] - positions[vertex * 8 + 1]
      let dz = positions[other * 8 + 2] - positions[vertex * 8 + 2]
      let length = (dx * dx + dy * dy + dz * dz).sqrt()
      let next = distance + length
      if next < distances[other] {
        distances[other] = next
        skeleton_heap_push(heap_distance, heap_vertex, next, other)
      }
    }
  }
  distances
}

///|
fn skeleton_geodesic_insert(
  best_distance : Array[Float],
  best_bone : Array[Int32],
  vertex : Int32,
  bone : Int32,
  distance : Float,
  max_influences : Int32,
) -> Unit {
  let base = vertex * max_influences
  let mut at = max_influences
  while at > 0 {
    let previous = base + at - 1
    if best_distance[previous] < distance ||
      (best_distance[previous] == distance && best_bone[previous] <= bone) {
      break
    }
    at -= 1
  }
  if at < max_influences {
    let mut shift = max_influences - 1
    while shift > at {
      best_distance[base + shift] = best_distance[base + shift - 1]
      best_bone[base + shift] = best_bone[base + shift - 1]
      shift -= 1
    }
    best_distance[base + at] = distance
    best_bone[base + at] = bone
  }
}

///|
fn skeleton_part_allowed(parts : Array[String], part : String) -> Bool {
  if parts.length() == 0 {
    return true
  }
  for item in parts {
    if item == part {
      return true
    }
  }
  false
}

///|
fn skeleton_bind_state(state : EngineState, value : JsValue) -> Observation {
  let config = config_object(value)
  let mesh_id = cfg_int(config, "meshId", 0)
  let target = cfg_int(config, "target", 0)
  if mesh_id == outside_every_range || target == outside_every_range {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let found = host_mesh_index(state, mesh_id)
  if found < 0 {
    return failed_command(state, @core.ERR_NOT_FOUND)
  }
  let skeleton = match state.skeletons.get(target) {
    Some(skeleton) => skeleton
    None => return failed_command(state, @core.ERR_NOT_FOUND)
  }
  let max_influences = cfg_int(config, "maxInfluences", 4)
  if max_influences == outside_every_range ||
    max_influences < 1 ||
    max_influences > 4 {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let falloff = js_float_or(js_get(to_js(config), "falloff"), 2.0F)
  if falloff < 1.0F || falloff > 4.0F {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let parts_value = js_get(to_js(config), "parts")
  let parts : Array[String] = []
  if !(js_is_undefined(parts_value) || js_is_null(parts_value)) {
    if !js_is_array(parts_value) {
      return failed_command(state, @core.ERR_INVALID_VALUE)
    }
    for index in 0..<js_array_length(parts_value) {
      let item = js_array_get(parts_value, index)
      if !js_is_string(item) || !skeleton_part_valid(from_js(item)) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      parts.push(from_js(item))
    }
  }
  let gate = js_string_or(js_get(to_js(config), "gate"), "none")
  if gate != "none" && gate != "components" && gate != "geodesic" {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let rigid_vertices = cfg_int(config, "rigidVertices", 0)
  if rigid_vertices == outside_every_range ||
    rigid_vertices < 0 ||
    rigid_vertices > 256 {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let use_components = gate == "components"
  let use_geodesic = gate == "geodesic"
  let use_gate = gate != "none"
  let vertex_count = state.host.meshes[found].vertexCount
  let vertices = to_js(state.host.meshes[found].vertices)
  let observation = observe_state(state, true)
  let entities = observation.entities
  let bones = skeleton.bones
  let bone_ids : Array[Int32] = []
  for bone in bones {
    bone_ids.push(bone.id)
  }
  let (heads, tails) = skeleton_bone_points(bones, entities)
  let mut component_of = skeleton_zero_ints(vertex_count)
  let mut component_count = 0
  let mut component_size : Array[Int32] = []
  let bone_component = skeleton_zero_ints(bones.length())
  let bone_nearest_vertex = skeleton_zero_ints(bones.length())
  let bone_nearest_distance : Array[Float] = []
  for _ in 0..<bones.length() {
    bone_nearest_distance.push(1.0e9F)
  }
  let mut component_has_bone : Array[Int32] = []
  let mut rigid_bone = skeleton_zero_ints(0)
  let mut rigid_components = 0
  if use_gate {
    let (components, count) = skeleton_components(
      state.host.meshes[found].indices,
      vertex_count,
    )
    component_of = components
    component_count = count
    component_size = skeleton_zero_ints(component_count)
    for vertex in 0..<vertex_count {
      component_size[component_of[vertex]] += 1
    }
    for bone_index in 0..<bones.length() {
      let mut nearest = 0
      let mut best = 1.0e9F
      for vertex in 0..<vertex_count {
        let base = vertex * 8
        let point = Vec3F::{
          x: js_float_or(js_array_get(vertices, base), 0.0F),
          y: js_float_or(js_array_get(vertices, base + 1), 0.0F),
          z: js_float_or(js_array_get(vertices, base + 2), 0.0F),
        }
        let distance = skeleton_bone_distance(point, bone_index, heads, tails)
        if distance < best {
          best = distance
          nearest = vertex
        }
      }
      bone_nearest_distance[bone_index] = best
      bone_nearest_vertex[bone_index] = nearest
      bone_component[bone_index] = component_of[nearest]
    }
    component_has_bone = skeleton_zero_ints(component_count)
    for bone_index in 0..<bones.length() {
      component_has_bone[bone_component[bone_index]] += 1
    }
    rigid_bone = skeleton_zero_ints(component_count)
    for component in 0..<component_count {
      rigid_bone[component] = -1
      if rigid_vertices > 0 && component_size[component] <= rigid_vertices {
        let mut best_bone = -1
        let mut best_distance = 1.0e9F
        for bone_index in 0..<bones.length() {
          if bone_component[bone_index] == component &&
            bone_nearest_distance[bone_index] < best_distance {
            best_distance = bone_nearest_distance[bone_index]
            best_bone = bone_index
          }
        }
        if best_bone < 0 {
          for bone_index in 0..<bones.length() {
            if bone_nearest_distance[bone_index] < best_distance {
              best_distance = bone_nearest_distance[bone_index]
              best_bone = bone_index
            }
          }
        }
        rigid_bone[component] = best_bone
        rigid_components += 1
      }
    }
  }
  let mut geodesic_distance = skeleton_zero_floats(0)
  let mut geodesic_bone = skeleton_zero_ints(0)
  if use_geodesic {
    let positions : Array[Float] = []
    for index in 0..<(vertex_count * 8) {
      positions.push(js_float_or(js_array_get(vertices, index), 0.0F))
    }
    let neighbours = skeleton_adjacency(
      state.host.meshes[found].indices,
      vertex_count,
    )
    let nearest_bone = Array::make(vertex_count, -1)
    for vertex in 0..<vertex_count {
      let base = vertex * 8
      let point = Vec3F::{
        x: positions[base],
        y: positions[base + 1],
        z: positions[base + 2],
      }
      let mut best = 1.0e9F
      let mut chosen = -1
      for bone_index in 0..<bones.length() {
        if !skeleton_part_allowed(parts, bones[bone_index].part) {
          continue
        }
        let distance = skeleton_bone_distance(point, bone_index, heads, tails)
        if distance < best {
          best = distance
          chosen = bone_index
        }
      }
      nearest_bone[vertex] = chosen
    }
    let seeds : Array[Array[Int32]] = []
    for _ in 0..<bones.length() {
      seeds.push([])
    }
    for vertex in 0..<vertex_count {
      let bone = nearest_bone[vertex]
      if bone >= 0 {
        seeds[bone].push(vertex)
      }
    }
    geodesic_distance = skeleton_zero_floats(vertex_count * max_influences)
    geodesic_bone = skeleton_zero_ints(vertex_count * max_influences)
    for vertex in 0..<(vertex_count * max_influences) {
      geodesic_distance[vertex] = 1.0e9F
      geodesic_bone[vertex] = -1
    }
    for bone_index in 0..<bones.length() {
      if !skeleton_part_allowed(parts, bones[bone_index].part) {
        continue
      }
      if seeds[bone_index].length() == 0 {
        seeds[bone_index].push(bone_nearest_vertex[bone_index])
      }
      let distances = skeleton_geodesic_distances(
        seeds[bone_index],
        neighbours,
        vertex_count,
        positions,
      )
      for vertex in 0..<vertex_count {
        let distance = distances[vertex]
        if distance < 1.0e8F {
          skeleton_geodesic_insert(
            geodesic_distance, geodesic_bone, vertex, bone_index, distance, max_influences,
          )
        }
      }
    }
  }
  let indices : Array[Int32] = []
  let weights : Array[Float] = []
  for vertex in 0..<vertex_count {
    let base = vertex * 8
    let point = Vec3F::{
      x: js_float_or(js_array_get(vertices, base), 0.0F),
      y: js_float_or(js_array_get(vertices, base + 1), 0.0F),
      z: js_float_or(js_array_get(vertices, base + 2), 0.0F),
    }
    let component = if use_gate { component_of[vertex] } else { 0 }
    if use_gate && rigid_bone[component] >= 0 {
      for slot in 0..<4 {
        indices.push(if slot == 0 { rigid_bone[component] } else { 0 })
        weights.push(if slot == 0 { 1.0F } else { 0.0F })
      }
      continue
    }
    let chosen_index : Array[Int32] = []
    let chosen_distance : Array[Float] = []
    if use_geodesic {
      for slot in 0..<max_influences {
        let bone = geodesic_bone[vertex * max_influences + slot]
        if bone >= 0 {
          chosen_index.push(bone)
          chosen_distance.push(
            geodesic_distance[vertex * max_influences + slot],
          )
        }
      }
    }
    if chosen_index.length() == 0 {
      for bone_index in 0..<bones.length() {
        let bone = bones[bone_index]
        if !skeleton_part_allowed(parts, bone.part) {
          continue
        }
        if use_components &&
          component_has_bone[component] > 0 &&
          bone_component[bone_index] != component {
          continue
        }
        let distance = skeleton_bone_distance(point, bone_index, heads, tails)
        let mut at = chosen_distance.length()
        while at > 0 && chosen_distance[at - 1] > distance {
          at -= 1
        }
        if at < max_influences {
          chosen_distance.insert(at, distance)
          chosen_index.insert(at, bone_index)
          if chosen_distance.length() > max_influences {
            ignore(chosen_distance.pop())
            ignore(chosen_index.pop())
          }
        }
      }
    }
    let mut total = 0.0F
    let chosen_weights : Array[Float] = []
    for distance in chosen_distance {
      let weight = 1.0F / @math.powf(distance + 0.0001F, falloff)
      chosen_weights.push(weight)
      total += weight
    }
    for slot in 0..<4 {
      if slot < chosen_index.length() && total > 0.0F {
        indices.push(chosen_index[slot])
        weights.push(chosen_weights[slot] / total)
      } else {
        indices.push(0)
        weights.push(0.0F)
      }
    }
  }
  let mut cross_component_vertices = 0
  if use_gate {
    for vertex in 0..<vertex_count {
      let component = component_of[vertex]
      if component_has_bone[component] == 0 {
        continue
      }
      let mut crossed = false
      for slot in 0..<4 {
        if weights[vertex * 4 + slot] > 0.0F &&
          bone_component[indices[vertex * 4 + slot]] != component {
          crossed = true
        }
      }
      if crossed {
        cross_component_vertices += 1
      }
    }
  }
  let skin_config = js_object_new()
  js_set(skin_config, "bones", to_js(js_array_from(bone_ids)))
  js_set(skin_config, "indices", to_js(js_array_from(indices)))
  js_set(skin_config, "weights", to_js(js_array_from(weights)))
  let observation = mesh_skin_state(state, mesh_id, skin_config)
  if observation.lastError == 0 {
    let mut weight_low = 1.0F
    let mut weight_high = 0.0F
    let mut max_seen = 0
    let mut unweighted = 0
    for vertex in 0..<vertex_count {
      let mut sum = 0.0F
      let mut used = 0
      for slot in 0..<4 {
        let weight = weights[vertex * 4 + slot]
        if weight > 0.0F {
          used += 1
          sum += weight
        }
      }
      if sum < weight_low {
        weight_low = sum
      }
      if sum > weight_high {
        weight_high = sum
      }
      if used == 0 {
        unweighted += 1
      }
      if used > max_seen {
        max_seen = used
      }
    }
    let (probe_rotations, probe_stretch_p99, probe_rigid_error) = skeleton_probe_report(
      bones,
      heads,
      to_js(state.host.meshes[found].vertices),
      to_js(state.host.meshes[found].indices),
      indices,
      weights,
      vertex_count,
    )
    state.bind_reports[mesh_id] = BindReport::{
      mesh: mesh_id,
      target,
      vertices: vertex_count,
      bones: bones.length(),
      max_influences: max_seen,
      weight_low,
      weight_high,
      unweighted,
      components: if use_gate {
        component_count
      } else {
        0
      },
      rigid_components,
      cross_component_vertices,
      probe_rotations,
      probe_stretch_p99,
      probe_rigid_error,
    }
  }
  observation
}

///|
fn skeleton_hash_string(hash : UInt64, text : String) -> UInt64 {
  let mut value = hash
  for index in 0..<text.length() {
    value = @core.hash_u64(
      value,
      text.unsafe_get(index).to_int().reinterpret_as_uint().to_uint64(),
    )
  }
  value
}

///|
fn skeleton_hash(skeleton : Skeleton) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  hash = @core.hash_u64(hash, skeleton.target.reinterpret_as_uint().to_uint64())
  for bone in skeleton.bones {
    hash = @core.hash_u64(hash, bone.id.reinterpret_as_uint().to_uint64())
    hash = @core.hash_u64(hash, bone.parent.reinterpret_as_uint().to_uint64())
    hash = skeleton_hash_string(hash, bone.name)
    hash = skeleton_hash_string(hash, bone.part)
    hash = skeleton_hash_string(hash, bone.joint)
    hash = @core.hash_u64(hash, bone.axis.x.reinterpret_as_uint().to_uint64())
    hash = @core.hash_u64(hash, bone.axis.y.reinterpret_as_uint().to_uint64())
    hash = @core.hash_u64(hash, bone.axis.z.reinterpret_as_uint().to_uint64())
    hash = @core.hash_u64(
      hash,
      bone.limit_low.reinterpret_as_uint().to_uint64(),
    )
    hash = @core.hash_u64(
      hash,
      bone.limit_high.reinterpret_as_uint().to_uint64(),
    )
    hash = @core.hash_u64(
      hash,
      (if bone.has_joint { 1U } else { 0U }).to_uint64(),
    )
    if bone.joint == "screw" {
      hash = @core.hash_u64(hash, bone.pitch.reinterpret_as_uint().to_uint64())
    }
  }
  hash
}

///|
fn skeleton_report_state(state : EngineState, value : JsValue) -> JsValue {
  let config = config_object(value)
  let target = cfg_int(config, "target", 0)
  if target == outside_every_range {
    let report = js_object_new()
    js_set(report, "code", to_js(@core.ERR_INVALID_VALUE))
    js_set(
      report,
      "diagnostics",
      to_js(diagnostics_for(state, @core.ERR_INVALID_VALUE)),
    )
    return to_js(report)
  }
  let skeleton = match state.skeletons.get(target) {
    Some(skeleton) => skeleton
    None => {
      let report = js_object_new()
      js_set(report, "code", to_js(@core.ERR_NOT_FOUND))
      js_set(
        report,
        "diagnostics",
        to_js(diagnostics_for(state, @core.ERR_NOT_FOUND)),
      )
      return to_js(report)
    }
  }
  let report = js_object_new()
  js_set(report, "code", to_js(0))
  js_set(report, "target", to_js(target))
  js_set(report, "hashHex", to_js(hash_hex(skeleton_hash(skeleton))))
  js_set(report, "bones", to_js(skeleton.bones.length()))
  let mut roots = 0
  let joints : Array[JsValue] = []
  for bone in skeleton.bones {
    if bone.parent == 0 {
      roots += 1
    }
    if bone.has_joint {
      let joint = js_object_new()
      js_set(joint, "bone", to_js(bone.id))
      js_set(joint, "name", to_js(bone.name))
      js_set(joint, "type", to_js(bone.joint))
      js_set(
        joint,
        "axis",
        to_js(
          js_array_from([
            to_js(bone.axis.x),
            to_js(bone.axis.y),
            to_js(bone.axis.z),
          ]),
        ),
      )
      js_set(joint, "min", to_js(bone.limit_low))
      js_set(joint, "max", to_js(bone.limit_high))
      if bone.joint == "screw" {
        js_set(joint, "pitch", to_js(bone.pitch))
      }
      joints.push(to_js(joint))
    }
  }
  js_set(report, "roots", to_js(roots))
  js_set(report, "joints", to_js(js_array_from(joints)))
  let bindings : Array[JsValue] = []
  state.bind_reports.each(fn(_mesh, binding) -> Unit {
    if binding.target == target {
      let item = js_object_new()
      js_set(item, "mesh", to_js(binding.mesh))
      js_set(item, "vertices", to_js(binding.vertices))
      js_set(item, "bones", to_js(binding.bones))
      js_set(item, "maxInfluences", to_js(binding.max_influences))
      js_set(item, "weightMin", to_js(binding.weight_low))
      js_set(item, "weightMax", to_js(binding.weight_high))
      js_set(item, "unweighted", to_js(binding.unweighted))
      js_set(item, "components", to_js(binding.components))
      js_set(item, "rigidComponents", to_js(binding.rigid_components))
      js_set(
        item,
        "crossComponentVertices",
        to_js(binding.cross_component_vertices),
      )
      js_set(item, "probeRotations", to_js(binding.probe_rotations))
      js_set(item, "probeStretchP99", to_js(binding.probe_stretch_p99))
      js_set(item, "probeRigidError", to_js(binding.probe_rigid_error))
      bindings.push(to_js(item))
    }
  })
  js_set(report, "bindings", to_js(js_array_from(bindings)))
  to_js(report)
}

///|
fn register_skeleton(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "skeleton",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "skeleton", value)
      match skeleton_from_config(state, value) {
        Ok(skeleton) => {
          state.skeletons[skeleton.target] = skeleton
          state.last_code = 0
          state.last_message = ""
          attribute_observation(state)
        }
        Err(code) => failed_command(state, code)
      }
    }),
  )
  js_set(
    api,
    "bind",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "bind", value)
      skeleton_bind_state(state, value)
    }),
  )
  js_set(
    api,
    "skeletonReport",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "skeletonReport", value)
      skeleton_report_state(state, value)
    }),
  )
}
