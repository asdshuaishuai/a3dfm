///|
// The systems behind a chart's map under a stretch budget, solved outright, in doubles: what
// they come to is rounded to a float once, at the end. All three are small symmetric systems
// over a chart, a corner's two places a unit: the least-squares conformal map the polish
// starts from (uv_solve_chart), the map with its boundary held which replaces it when the
// chart is too wide to factor (a Tutte embedding, which folds nowhere), and the global step of
// the polish (uv_arap), a Laplacian over the faces weighted by their areas.
// The first solver worked by conjugate gradients under a Jacobi preconditioner, in floats. A
// chart's conformal system there is pinned at two corners only, and its step count grows with
// the square of the chart's width: a strip of cylinder of 297 vertices read 1.40 at 128 steps
// and settled at 1.015 only past 512, and at 1105 vertices a thousand steps left it folded.
// Gathering the vertices into groups and recursing, which settles the Laplacian in a few
// dozen steps whatever the width, did nothing for the conformal system (554 steps at 4257
// vertices): what is left to solve there is smooth and of little energy, and a group of
// vertices sharing one place cannot stand for it. So a system is factored instead. The places
// are numbered from one end of the chart (the reverse of a breadth-first order, which keeps
// the width of the band to the chart's narrower side), and the band is factored once (LDLᵀ,
// UvBanded): a strip of 4257 vertices in about 70 million operations, and the polish, whose
// system does not change, solves against the one factor round after round. A chart too wide
// to factor in the memory allowed falls back to the map with its boundary held.
// The places a solve holds take no row and no column: what the system's work of their value
// adds to the other rows is taken off the right-hand side first (uv_entries_hold), and they
// come out at the value they were given.
priv struct UvBanded {
  places : Int32
  band : Int32
  order : Array[Int32]
  place_at : Array[Int32]
  lower : Array[Double]
  pivot : Array[Double]
}

///|
// the cells of the band a factor may hold (places times band); past it a system is not
// factored
const UV_BAND_CELLS : Int32 = 12000000

///|
// the corners of a chart joined, each pair once, as a system's off-diagonal places: a row, a
// column and a value for each
priv struct UvEntries {
  rows : Array[Int32]
  columns : Array[Int32]
  values : Array[Double]
}

///|
fn uv_entries_new() -> UvEntries {
  { rows: [], columns: [], values: [], }
}

///|
fn uv_entries_add(
  entries : UvEntries,
  row : Int32,
  column : Int32,
  value : Double,
) -> Unit {
  entries.rows.push(row)
  entries.columns.push(column)
  entries.values.push(value)
}

///|
// the vertices of a graph numbered from one end: a breadth-first order from a vertex far out,
// reversed, a connected piece at a time. Neighbours are visited in order of their degree
fn uv_banded_order(
  neighbours : Array[Array[Int32]],
  places : Int32,
) -> Array[Int32] {
  let sorted = neighbours.copy()
  for list in sorted {
    list.sort()
  }

  // the far end of the piece `from` is in: a breadth-first search from it, the lowest-degree
  // vertex of the last level
  let reach = Array::make(places, -1)
  let farthest = fn(from : Int32) -> Int32 {
    for index in 0..<places {
      reach[index] = -1
    }
    let queue : Array[Int32] = [from]
    reach[from] = 0
    let mut head = 0
    while head < queue.length() {
      let at = queue[head]
      head += 1
      for other in sorted[at] {
        if reach[other] < 0 {
          reach[other] = reach[at] + 1
          queue.push(other)
        }
      }
    }
    let mut best = from
    let mut level = reach[from]
    for at in queue {
      if reach[at] > level ||
        (reach[at] == level && sorted[at].length() < sorted[best].length()) {
        best = at
        level = reach[at]
      }
    }
    best
  }
  let seen = Array::make(places, false)
  let order : Array[Int32] = []
  let roots = Array::makei(places, fn(index : Int32) { index })
  roots.sort_by(fn(a : Int32, b : Int32) {
    let by = sorted[a].length() - sorted[b].length()
    if by != 0 {
      by
    } else {
      a - b
    }
  })
  for root in roots {
    if seen[root] {
      continue
    }
    let start = farthest(farthest(root))
    let walk : Array[Int32] = []
    let queue : Array[Int32] = [start]
    seen[start] = true
    let mut head = 0
    while head < queue.length() {
      let at = queue[head]
      head += 1
      walk.push(at)
      for other in sorted[at] {
        if !seen[other] {
          seen[other] = true
          queue.push(other)
        }
      }
    }
    let mut index = walk.length() - 1
    while index >= 0 {
      order.push(walk[index])
      index -= 1
    }
  }
  order
}

///|
// A symmetric system over `places` places factored. `entries` gives it once off its diagonal
// (a pair of places once, either way round) and its diagonal; the places `held` are left alone
// as told above. Returns nothing for a system whose band would not fit
fn uv_banded_factor(
  entries : UvEntries,
  places : Int32,
  held : Array[Bool],
) -> UvBanded? {
  let neighbours : Array[Array[Int32]] = Array::makei(places, fn(_) { [] })
  let diagonal = Array::make(places, 0.0)
  for index in 0..<entries.rows.length() {
    let row = entries.rows[index]
    let column = entries.columns[index]
    if held[row] || held[column] {
      continue
    }
    if row == column {
      diagonal[row] += entries.values[index]
    } else {
      neighbours[row].push(column)
      neighbours[column].push(row)
    }
  }
  for list in neighbours {
    list.sort()
  }
  // a neighbour listed twice is listed once
  for vertex in 0..<places {
    let list = neighbours[vertex]
    let mut write = 0
    for read in 0..<list.length() {
      if write == 0 || list[write - 1] != list[read] {
        list[write] = list[read]
        write += 1
      }
    }
    list.resize(write, -1)
  }
  let order = uv_banded_order(neighbours, places)
  let place_at = Array::make(places, -1)
  for at in 0..<places {
    place_at[order[at]] = at
  }
  let mut band = 1
  for vertex in 0..<places {
    let at = place_at[vertex]
    let mut left = at
    for other in neighbours[vertex] {
      if place_at[other] < left {
        left = place_at[other]
      }
    }
    if at - left + 1 > band {
      band = at - left + 1
    }
  }
  if places.to_int() * band.to_int() > UV_BAND_CELLS {
    return None
  }
  let lower = Array::make(places.to_int() * band.to_int(), 0.0)
  let pivot = Array::make(places, 1.0)
  for vertex in 0..<places {
    if !held[vertex] {
      pivot[place_at[vertex]] = diagonal[vertex]
    }
  }
  // the cell of row `row` and column `column`, the column no further back than the band
  let cell = fn(row : Int32, column : Int32) -> Int32 {
    row.to_int() * band.to_int() + column.to_int() - (row - band).to_int()
  }
  for index in 0..<entries.rows.length() {
    let a = entries.rows[index]
    let b = entries.columns[index]
    if held[a] || held[b] || a == b {
      continue
    }
    let value = entries.values[index]
    let i = place_at[a]
    let j = place_at[b]
    if i > j {
      lower[cell(i, j)] += value
    } else {
      lower[cell(j, i)] += value
    }
  }
  // LDLᵀ down the band: a column a step
  let width = band.to_int()
  for column in 0..<places.to_int() {
    let row_base = column * width
    let from = if column >= width { column - width } else { 0 }
    let mut sum = pivot[column]
    for k in from..<column {
      let value = lower[row_base + width - (column - k)]
      sum -= value * value * pivot[k]
    }
    pivot[column] = if sum > 0.000000000000000001 {
      sum
    } else {
      0.000000000000000001
    }
    let until = if column + width < places.to_int() {
      column + width
    } else {
      places.to_int()
    }
    for row in (column + 1)..<until {
      let row_at = row * width
      let back = if row >= width { row - width } else { 0 }
      let start = if back > from { back } else { from }
      let mut sum = lower[row_at + width - (row - column)]
      for k in start..<column {
        sum -= lower[row_at + width - (row - k)] *
          lower[row_base + width - (column - k)] *
          pivot[k]
      }
      lower[row_at + width - (row - column)] = sum / pivot[column]
    }
  }
  Some({ places, band, order, place_at, lower, pivot, })
}

///|
// the right-hand side of a system with places held made ready for its factor: the factor has
// no row and no column for a place held, so what the system's work of that place's value
// adds to every other place's row is taken off beforehand, and the place comes out at
// `target`'s value for it (which may not be what `right` had come to hold there)
fn uv_entries_hold(
  entries : UvEntries,
  held : Array[Bool],
  target : Array[Double],
  right : Array[Double],
) -> Unit {
  for index in 0..<entries.rows.length() {
    let row = entries.rows[index]
    let column = entries.columns[index]
    let value = entries.values[index]
    if row == column {
      continue
    }
    if held[row] && !held[column] {
      right[column] -= value * target[row]
    } else if held[column] && !held[row] {
      right[row] -= value * target[column]
    }
  }
  for place in 0..<held.length() {
    if held[place] {
      right[place] = target[place]
    }
  }
}

///|
// the factored system solved: `out` = system⁻¹ × `right`, with the places held coming out at
// what `right` holds for them
fn uv_banded_solve(
  banded : UvBanded,
  right : Array[Double],
  out : Array[Double],
) -> Unit {
  let places = banded.places.to_int()
  let width = banded.band.to_int()
  let lower = banded.lower
  let pivot = banded.pivot
  let work = Array::make(places, 0.0)
  // forward: L y = b
  for row in 0..<places {
    let from = if row >= width { row - width } else { 0 }
    let mut sum = right[banded.order[row]]
    for k in from..<row {
      sum -= lower[row * width + width - (row - k)] * work[k]
    }
    work[row] = sum
  }
  for row in 0..<places {
    work[row] = work[row] / pivot[row]
  }
  // back: Lᵀ x = y
  let mut row = places - 1
  while row >= 0 {
    let until = if row + width < places { row + width } else { places }
    let mut sum = work[row]
    for k in (row + 1)..<until {
      sum -= lower[k * width + width - (k - row)] * work[k]
    }
    work[row] = sum
    row -= 1
  }
  for at in 0..<places {
    out[banded.order[at]] = work[at]
  }
}

///|
// the faces of a chart which carry area, each with its own frame (the middle of the face the
// origin), its area against the largest, and how far its corners stand from the middle
priv struct UvFaces {
  frames : Array[Double]
  weights : Array[Double]
  spread : Array[Double]
  valid : Array[Bool]
  largest : Int32
}

///|
fn uv_chart_faces(chart : UvChart, vertices : Array[Float]) -> UvFaces {
  let triangle_count = chart.triangles.length() / 3
  let frames = Array::make(triangle_count * 6, 0.0)
  let weights = Array::make(triangle_count, 0.0)
  let spread = Array::make(triangle_count, 0.0)
  let valid = Array::make(triangle_count, false)
  let mut largest = -1
  for triangle in 0..<triangle_count {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let (qax, qay, qbx, qby, qcx, qcy) = uv_triangle_frame(
      vertices, chart, a, b, c,
    )
    frames[triangle * 6] = qax.to_double()
    frames[triangle * 6 + 1] = qay.to_double()
    frames[triangle * 6 + 2] = qbx.to_double()
    frames[triangle * 6 + 3] = qby.to_double()
    frames[triangle * 6 + 4] = qcx.to_double()
    frames[triangle * 6 + 5] = qcy.to_double()
    let area = uv_triangle_area(vertices, chart, a, b, c).to_double()
    let sum_q = qax * qax +
      qay * qay +
      qbx * qbx +
      qby * qby +
      qcx * qcx +
      qcy * qcy
    if area > 0.0000000001 && sum_q > 0.0000000001F {
      weights[triangle] = area
      spread[triangle] = sum_q.to_double()
      valid[triangle] = true
      if largest < 0 || area > weights[largest] {
        largest = triangle
      }
    }
  }
  if largest >= 0 {
    for triangle in 0..<triangle_count {
      if valid[triangle] {
        weights[triangle] = weights[triangle] / weights[largest]
      }
    }
  }
  { frames, weights, spread, valid, largest, }
}

///|
// the conformal system of a chart: a face's block is what is left of a map of the face when
// the best similarity carrying the face's own frame to it is taken off, which ties the two
// places of a corner together (a similarity turns as well as scales). It is the system the
// first solver evaluated face by face (uv_apply), given here once off the diagonal. The
// places of a corner are its slot times two and the next
fn uv_conformal_entries(chart : UvChart, faces : UvFaces) -> UvEntries {
  let entries = uv_entries_new()
  let spread = faces.spread
  for triangle in 0..<faces.valid.length() {
    if !faces.valid[triangle] {
      continue
    }
    let weight = faces.weights[triangle]
    let frame = [
      faces.frames[triangle * 6],
      faces.frames[triangle * 6 + 1],
      faces.frames[triangle * 6 + 2],
      faces.frames[triangle * 6 + 3],
      faces.frames[triangle * 6 + 4],
      faces.frames[triangle * 6 + 5],
    ]
    let corners = [
      chart.triangles[triangle * 3],
      chart.triangles[triangle * 3 + 1],
      chart.triangles[triangle * 3 + 2],
    ]
    for i in 0..<3 {
      for j in i..<3 {
        let ix = i * 2
        let iy = i * 2 + 1
        let jx = j * 2
        let jy = j * 2 + 1
        let d1 = frame[ix] * frame[jx] + frame[iy] * frame[jy]
        let d2 = frame[ix] * frame[jy] - frame[iy] * frame[jx]
        let middle = if i == j {
          0.6666666666666666
        } else {
          -0.3333333333333333
        }
        uv_entries_add(
          entries,
          corners[i] * 2,
          corners[j] * 2,
          weight * (middle - d1 / spread[triangle]),
        )
        uv_entries_add(
          entries,
          corners[i] * 2 + 1,
          corners[j] * 2 + 1,
          weight * (middle - d1 / spread[triangle]),
        )
        if i != j {
          uv_entries_add(
            entries,
            corners[i] * 2,
            corners[j] * 2 + 1,
            -weight * d2 / spread[triangle],
          )
          uv_entries_add(
            entries,
            corners[i] * 2 + 1,
            corners[j] * 2,
            weight * d2 / spread[triangle],
          )
        }
      }
    }
  }
  entries
}

///|
// the Laplacian of a chart over its faces, each face weighted by its area: a face's weight is
// shared by its three edges, and an edge pulls its ends toward each other
fn uv_laplacian_entries(chart : UvChart, faces : UvFaces) -> UvEntries {
  let entries = uv_entries_new()
  let seen : Map[Int64, Int32] = Map([])
  let weights : Array[Double] = []
  let edges : Array[Int32] = []
  for triangle in 0..<faces.valid.length() {
    if !faces.valid[triangle] {
      continue
    }
    let share = faces.weights[triangle] / 3.0
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      if pair.0 == pair.1 {
        continue
      }
      let key = uv_edge_key(pair.0, pair.1)
      match seen.get(key) {
        Some(index) => weights[index] += share
        None => {
          seen[key] = edges.length() / 2
          if pair.0 < pair.1 {
            edges.push(pair.0)
            edges.push(pair.1)
          } else {
            edges.push(pair.1)
            edges.push(pair.0)
          }
          weights.push(share)
        }
      }
    }
  }
  for edge in 0..<(edges.length() / 2) {
    let a = edges[edge * 2]
    let b = edges[edge * 2 + 1]
    let weight = weights[edge]
    uv_entries_add(entries, a * 2, b * 2, -weight)
    uv_entries_add(entries, a * 2 + 1, b * 2 + 1, -weight)
    uv_entries_add(entries, a * 2, a * 2, weight)
    uv_entries_add(entries, a * 2 + 1, a * 2 + 1, weight)
    uv_entries_add(entries, b * 2, b * 2, weight)
    uv_entries_add(entries, b * 2 + 1, b * 2 + 1, weight)
  }
  entries
}

///|
// the corners of a chart's boundary, one walk round it from the lowest (a chart which is a
// disk has one loop); empty for a chart without a boundary
fn uv_boundary_ring(chart : UvChart) -> Array[Int32] {
  let counts : Map[Int64, Int32] = Map([])
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      let key = uv_edge_key(pair.0, pair.1)
      match counts.get(key) {
        Some(count) => counts[key] = count + 1
        None => counts[key] = 1
      }
    }
  }
  let neighbours : Array[Array[Int32]] = Array::makei(chart.vertices.length(), fn(
    _,
  ) {
    []
  })
  let mut start = -1
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      match counts.get(uv_edge_key(pair.0, pair.1)) {
        Some(1) => {
          neighbours[pair.0].push(pair.1)
          neighbours[pair.1].push(pair.0)
          if start < 0 || pair.0 < start {
            start = pair.0
          }
        }
        _ => ()
      }
    }
  }
  if start < 0 {
    return []
  }
  let ring : Array[Int32] = [start]
  let mut previous = -1
  let mut at = start
  while ring.length() < chart.vertices.length() {
    let mut next = -1
    for other in neighbours[at] {
      if other != previous {
        next = other
        break
      }
    }
    if next == start || next < 0 {
      break
    }
    ring.push(next)
    previous = at
    at = next
  }
  ring
}

///|
// the map with its boundary held on a circle by the length of the boundary and its inside
// with no Laplacian over the faces' areas (a Tutte embedding): convex boundary and a mean of
// the neighbours make it fold nowhere. The circle is of the chart's area, and the boundary
// goes round it the way the chart's shadow on a plane goes, so the map is not the mirror of
// the chart. Nothing for a chart too wide to factor
fn uv_solve_held(
  chart : UvChart,
  vertices : Array[Float],
  faces : UvFaces,
  ring : Array[Int32],
) -> Array[Float]? {
  let vertex_count = chart.vertices.length()
  let plane = uv_project_chart(chart, vertices)
  let (area3d, _) = uv_chart_areas(chart, vertices, plane)
  // the length of the boundary, corner by corner
  let walked = Array::make(ring.length(), 0.0)
  let mut total = 0.0
  for step in 0..<ring.length() {
    let from = chart.vertices[ring[step]]
    let to = chart.vertices[ring[(step + 1) % ring.length()]]
    let mut squared = 0.0
    for axis in 0..<3 {
      let between = uv_point(vertices, to, axis).to_double() -
        uv_point(vertices, from, axis).to_double()
      squared += between * between
    }
    walked[step] = total
    total += squared.sqrt()
  }
  if total <= 0.0 {
    return None
  }
  // which way the boundary goes in the shadow: negative when it runs clockwise there
  let mut turned = 0.0
  for step in 0..<ring.length() {
    let from = ring[step]
    let to = ring[(step + 1) % ring.length()]
    turned += plane[from * 2].to_double() * plane[to * 2 + 1].to_double() -
      plane[to * 2].to_double() * plane[from * 2 + 1].to_double()
  }
  let rounds = ring.length()
  let radius = (area3d.to_double() / 3.141592653589793).sqrt()
  let right = Array::make(vertex_count * 2, 0.0)
  for step in 0..<rounds {
    let share = if turned >= 0.0 {
      walked[step] / total
    } else {
      walked[rounds - 1 - step] / total
    }
    let angle = 6.283185307179586 * share
    right[ring[step] * 2] = radius * @core.dcos(angle)
    right[ring[step] * 2 + 1] = radius * @core.dsin(angle)
  }
  let held = Array::make(vertex_count * 2, false)
  for slot in ring {
    held[slot * 2] = true
    held[slot * 2 + 1] = true
  }
  let entries = uv_laplacian_entries(chart, faces)
  uv_entries_hold(entries, held, right, right)
  let factor = uv_banded_factor(entries, vertex_count * 2, held)
  let map = Array::make(vertex_count * 2, 0.0)
  match factor {
    Some(banded) => uv_banded_solve(banded, right, map)
    None => return None
  }
  let uv = Array::make(map.length(), 0.0F)
  for index in 0..<map.length() {
    if map[index] - map[index] != 0.0 {
      return None
    }
    uv[index] = Float::from_double(map[index])
  }
  Some(uv)
}

///|
// how many faces of a chart a map does not turn the way most of them go: a map which folds
// nowhere turns every face the same way
fn uv_map_flips(chart : UvChart, uv : Array[Float]) -> Int32 {
  let mut positive = 0
  let mut negative = 0
  let triangles = chart.triangles.length() / 3
  for triangle in 0..<triangles {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let turned = (uv[b * 2] - uv[a * 2]) * (uv[c * 2 + 1] - uv[a * 2 + 1]) -
      (uv[c * 2] - uv[a * 2]) * (uv[b * 2 + 1] - uv[a * 2 + 1])
    if turned > 0.0F {
      positive += 1
    } else {
      negative += 1
    }
  }
  if positive < negative {
    positive
  } else {
    negative
  }
}

///|
// the same over the doubles a polish works in
fn uv_map_turned(chart : UvChart, map : Array[Double]) -> Int32 {
  let mut positive = 0
  let mut negative = 0
  let triangles = chart.triangles.length() / 3
  for triangle in 0..<triangles {
    let a = chart.triangles[triangle * 3] * 2
    let b = chart.triangles[triangle * 3 + 1] * 2
    let c = chart.triangles[triangle * 3 + 2] * 2
    let turned = (map[b] - map[a]) * (map[c + 1] - map[a + 1]) -
      (map[c] - map[a]) * (map[b + 1] - map[a + 1])
    if turned > 0.0 {
      positive += 1
    } else {
      negative += 1
    }
  }
  if positive < negative {
    positive
  } else {
    negative
  }
}

///|
// The map a chart's polish starts from, as floats, and whether the chart is a disk (anything
// else gets the planar projection). A disk takes its least-squares conformal map, pinned at
// two corners of its boundary a unit apart and solved outright. That map keeps angles and
// lets the area go where it will, and on a chart long and thin (a strip of cylinder nine
// times as long as its girth has read 9156 here) it folds; a map which turns a face the
// other way, or brings one down to nothing, is set aside for the map with the boundary held,
// which folds nowhere. When the chart is too wide to factor the held map stands in as well
fn uv_solve_chart(
  chart : UvChart,
  vertices : Array[Float],
) -> (Array[Float], Bool) {
  let (edge_count, boundary_edges, boundary) = uv_chart_edges(chart)
  let vertex_count = chart.vertices.length()
  let triangle_count = chart.triangles.length() / 3
  let chi = vertex_count - edge_count + triangle_count
  let disk = chi == 1 && boundary_edges > 0 && vertex_count >= 3
  if !disk {
    return (uv_project_chart(chart, vertices), false)
  }
  let faces = uv_chart_faces(chart, vertices)
  if faces.largest < 0 {
    return (uv_project_chart(chart, vertices), false)
  }
  let (pin0, pin1) = uv_boundary_pins(chart, vertices, boundary)
  if pin0 >= 0 && pin1 >= 0 && pin0 != pin1 {
    let held = Array::make(vertex_count * 2, false)
    held[pin0 * 2] = true
    held[pin0 * 2 + 1] = true
    held[pin1 * 2] = true
    held[pin1 * 2 + 1] = true
    let right = Array::make(vertex_count * 2, 0.0)
    right[pin1 * 2] = 1.0
    let map = Array::make(vertex_count * 2, 0.0)
    let entries = uv_conformal_entries(chart, faces)
    uv_entries_hold(entries, held, right, right)
    let solved = match uv_banded_factor(entries, vertex_count * 2, held) {
      Some(banded) => {
        uv_banded_solve(banded, right, map)
        true
      }
      None => false
    }
    if solved {
      let mut whole = true
      for index in 0..<map.length() {
        if map[index] - map[index] != 0.0 {
          whole = false
        }
      }
      if whole {
        let uv = Array::make(map.length(), 0.0F)
        for index in 0..<map.length() {
          uv[index] = Float::from_double(map[index])
        }
        let (worst, _) = uv_chart_area_stretch(chart, vertices, uv)
        if uv_map_flips(chart, uv) == 0 && worst < UV_STRETCH_CAP {
          return (uv, true)
        }
      }
    }
  }
  match uv_solve_tutte(chart, vertices, faces) {
    Some(uv) => (uv, true)
    None => (uv_project_chart(chart, vertices), false)
  }
}

///|
// the map with the chart's boundary held, for a chart which is a disk; nothing when it has
// no single boundary or is too wide to factor
fn uv_solve_tutte(
  chart : UvChart,
  vertices : Array[Float],
  faces : UvFaces,
) -> Array[Float]? {
  let (_, boundary_edges, _) = uv_chart_edges(chart)
  let ring = uv_boundary_ring(chart)
  if ring.length() >= 3 && ring.length() == boundary_edges {
    uv_solve_held(chart, vertices, faces, ring)
  } else {
    None
  }
}

///|
// the rounds of the local and global step a chart's map is polished with, four at a time
const UV_ARAP_ROUNDS : Int32 = 12

///|
const UV_ARAP_BATCH : Int32 = 4

///|
// the most rounds a polish is given: past the usual count it goes on only while every batch
// still brings the stretch down (a bent tube has read 20 after twelve rounds and 3 after
// forty)
const UV_ARAP_MOST : Int32 = 48

///|
// The map of a chart made as rigid as it can be, started from the map as given: the local
// and global steps of as-rigid-as-possible parameterization. A least-squares conformal map
// keeps angles and leaves the area to go where it will, and far from its pins it can bring a
// region down to almost nothing (a sphere cut along one meridian has read 7912 here, a torus
// 1361). A local step takes, for every face, the rotation which best carries the face's own
// frame to its place in the map; a global step solves for the map those rotations ask for,
// which is the Laplacian over the faces weighted by their areas with two vertices held. Faces
// which can lie flat lie flat; a face which cannot pays no more than its share.
// The map as given is brought to the scale of the surface first (its pins are a unit apart
// whatever their distance on the surface, which a conformal map does not mind and a rigid one
// cannot bear: a strip of cylinder has read 262 here), and the two vertices held are the ends
// of the base edge of the largest face, that edge's own length apart: that fixes where the
// map lies and how it is turned, and nothing else. Returns the map as given when the system
// cannot be factored.
// The polish is a local iteration and settles where it started when the start is far from
// flat, so a caller with a budget tries another start when the first stays past it
// (uv_measure). Its own account of a map is not the one here: the worst face of a chart can
// read worse round after round while the polish goes on (a hemisphere round a pole has read
// 2.16 after one round and 457 after seven, a torus 6, 18 and 1999: the strain of a dome is
// cheapest in the thin faces round a vertex of many faces, and the polish gathers it there),
// so the stretch is read every round and the map returned is the best one the rounds showed,
// not the last. The polish stops once that reading is within `enough`, and once the usual
// count of rounds has run it stops when a batch has brought the reading down by less than a
// twentieth of a per cent
fn uv_arap(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
  disk : Bool,
  rounds : Int32,
  enough : Float,
) -> Array[Float] {
  let count = chart.vertices.length()
  if !disk || chart.triangles.length() == 0 || rounds <= 0 {
    return uv
  }
  let faces = uv_chart_faces(chart, vertices)
  let largest = faces.largest
  if largest < 0 {
    return uv
  }
  let triangle_count = chart.triangles.length() / 3
  let frames = faces.frames
  let pin0 = chart.triangles[largest * 3]
  let pin1 = chart.triangles[largest * 3 + 1]
  let held = Array::make(count * 2, false)
  held[pin0 * 2] = true
  held[pin0 * 2 + 1] = true
  held[pin1 * 2] = true
  held[pin1 * 2 + 1] = true
  let system = uv_laplacian_entries(chart, faces)
  let banded = match uv_banded_factor(system, count * 2, held) {
    Some(banded) => banded
    None => return uv
  }
  let (area3d, area_uv) = uv_chart_areas(chart, vertices, uv)
  let scale = if area_uv > 0.0000000001F && area3d > 0.0F {
    (area3d / area_uv).sqrt().to_double()
  } else {
    1.0
  }
  let map = Array::makei(count * 2, fn(index : Int32) {
    uv[index].to_double() * scale
  })
  let ex = frames[largest * 6 + 2] - frames[largest * 6]
  let ey = frames[largest * 6 + 3] - frames[largest * 6 + 1]
  let rest = (ex * ex + ey * ey).sqrt()
  let dx = map[pin1 * 2] - map[pin0 * 2]
  let dy = map[pin1 * 2 + 1] - map[pin0 * 2 + 1]
  let span = (dx * dx + dy * dy).sqrt()
  if rest <= 0.0 || span <= 0.0 {
    return uv
  }
  let along = dx / span
  let across = dy / span
  let bring = rest / span
  let origin_u = map[pin0 * 2]
  let origin_v = map[pin0 * 2 + 1]
  for vertex in 0..<count {
    let du = map[vertex * 2] - origin_u
    let dv = map[vertex * 2 + 1] - origin_v
    map[vertex * 2] = (du * along + dv * across) * bring
    map[vertex * 2 + 1] = (dv * along - du * across) * bring
  }
  // the two vertices held stay, which every right-hand side carries for them
  let stay = Array::make(count * 2, 0.0)
  stay[pin1 * 2] = rest
  let turn_a = Array::make(triangle_count, 1.0)
  let turn_b = Array::make(triangle_count, 0.0)
  let right = Array::make(count * 2, 0.0)
  let read = Array::make(count * 2, 0.0F)
  let before = Array::make(count * 2, 0.0)
  let fresh = Array::make(count * 2, 0.0)
  let mut last = 0.0F
  let mut best_worst = UV_STRETCH_CAP * 2.0F
  let best = Array::make(count * 2, 0.0)
  for round in 0..<rounds {
    for index in 0..<map.length() {
      before[index] = map[index]
    }
    // the local step: every face's rotation
    for triangle in 0..<triangle_count {
      if !faces.valid[triangle] {
        continue
      }
      let a = chart.triangles[triangle * 3]
      let b = chart.triangles[triangle * 3 + 1]
      let c = chart.triangles[triangle * 3 + 2]
      let mean_u = (map[a * 2] + map[b * 2] + map[c * 2]) / 3.0
      let mean_v = (map[a * 2 + 1] + map[b * 2 + 1] + map[c * 2 + 1]) / 3.0
      let corners = [
        (a, frames[triangle * 6], frames[triangle * 6 + 1]),
        (b, frames[triangle * 6 + 2], frames[triangle * 6 + 3]),
        (c, frames[triangle * 6 + 4], frames[triangle * 6 + 5]),
      ]
      let mut along = 0.0
      let mut across = 0.0
      for corner in corners {
        let du = map[corner.0 * 2] - mean_u
        let dv = map[corner.0 * 2 + 1] - mean_v
        along += du * corner.1 + dv * corner.2
        across += dv * corner.1 - du * corner.2
      }
      let norm = (along * along + across * across).sqrt()
      if norm > 0.0 {
        turn_a[triangle] = along / norm
        turn_b[triangle] = across / norm
      }
    }
    // the global step: the map the rotations ask for, with the two vertices held
    for index in 0..<right.length() {
      right[index] = stay[index]
    }
    for triangle in 0..<triangle_count {
      if !faces.valid[triangle] {
        continue
      }
      let weight = faces.weights[triangle]
      for corner in 0..<3 {
        let vertex = chart.triangles[triangle * 3 + corner]
        let qx = frames[triangle * 6 + corner * 2]
        let qy = frames[triangle * 6 + corner * 2 + 1]
        right[vertex * 2] += weight *
          (turn_a[triangle] * qx - turn_b[triangle] * qy)
        right[vertex * 2 + 1] += weight *
          (turn_b[triangle] * qx + turn_a[triangle] * qy)
      }
    }
    uv_entries_hold(system, held, stay, right)
    uv_banded_solve(banded, right, fresh)
    // the global step is a linear solve and knows nothing of folding: from a start far from
    // flat it turns faces the other way (a bent tube with its caps has turned 24 of 160 after
    // twelve rounds). The new map is taken as a step from the one before, halved while a
    // face is turned, and the polish stops where no step is left
    let mut step = 1.0
    let mut whole = true
    for index in 0..<map.length() {
      map[index] = fresh[index]
    }
    if uv_map_turned(chart, map) > 0 {
      whole = false
      step = 0.5
      while step >= 0.03 {
        for index in 0..<map.length() {
          map[index] = before[index] + step * (fresh[index] - before[index])
        }
        if uv_map_turned(chart, map) == 0 {
          whole = true
          break
        }
        step = step / 2.0
      }
      if !whole {
        for index in 0..<map.length() {
          map[index] = before[index]
        }
        break
      }
    }
    ignore(whole)
    // the map of every round is read, and the one with the least stretch is kept
    for index in 0..<map.length() {
      read[index] = Float::from_double(map[index])
    }
    let (worst, _) = uv_chart_area_stretch(chart, vertices, read)
    if worst < best_worst {
      best_worst = worst
      for index in 0..<map.length() {
        best[index] = map[index]
      }
    }
    if (round + 1) % UV_ARAP_BATCH == 0 && round + UV_ARAP_BATCH < rounds {
      // the full count of rounds is always given: before it a slow batch may be the one
      // before the stretch falls away (a strip has read 1.034 after twelve rounds and 1.0004
      // after forty)
      let settled = round + 1 >= UV_ARAP_ROUNDS &&
        last > 0.0F &&
        worst > last * 0.9995F
      if best_worst <= enough || settled {
        break
      }
      last = worst
    }
  }
  if best_worst > UV_STRETCH_CAP {
    // no round came to a map which folds nowhere: the map as given stands
    return uv
  }
  for index in 0..<best.length() {
    if best[index] - best[index] != 0.0 {
      return uv
    }
  }
  let polished = Array::make(map.length(), 0.0F)
  for index in 0..<map.length() {
    polished[index] = Float::from_double(best[index])
  }
  polished
}
