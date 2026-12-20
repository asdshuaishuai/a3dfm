///|
// a strip of a cylinder of `segments` columns and `rows` rows, radius `radius` and height
// `height`, standing on y, as the mesh arrays the unwrapping reads: eight words a vertex,
// the uv in the sixth and seventh, every quad two triangles
fn uv_test_cylinder(
  segments : Int32,
  rows : Int32,
  radius : Float,
  height : Float,
) -> (Array[Float], Array[Int32], Int32, Int32) {
  let columns = segments + 1
  let vertex_count = columns * (rows + 1)
  let vertices = Array::make(vertex_count * 8, 0.0F)
  for row in 0..<=rows {
    for column in 0..<=segments {
      let vertex = row * columns + column
      let angle = 6.2831855F *
        Float::from_int(column) /
        Float::from_int(segments)
      vertices[vertex * 8] = radius *
        Float::from_double(@core.dcos(angle.to_double()))
      vertices[vertex * 8 + 1] = height *
        Float::from_int(row) /
        Float::from_int(rows)
      vertices[vertex * 8 + 2] = radius *
        Float::from_double(@core.dsin(angle.to_double()))
      vertices[vertex * 8 + 5] = 1.0F
    }
  }
  let indices : Array[Int32] = []
  for row in 0..<rows {
    for column in 0..<segments {
      let a = row * columns + column
      let b = a + 1
      let c = a + columns
      let d = c + 1
      indices.push(a)
      indices.push(c)
      indices.push(b)
      indices.push(b)
      indices.push(c)
      indices.push(d)
    }
  }
  (vertices, indices, vertex_count, indices.length() / 3)
}

///|
// what a system comes to when it is solved, read against the system itself over the places
// not held: the system's work on the answer, with the places held at their value, against
// the size of the answer
fn uv_entries_left(
  entries : UvEntries,
  places : Int32,
  held : Array[Bool],
  map : Array[Double],
  asked : Array[Double],
) -> Double {
  let work = Array::make(places, 0.0)
  for index in 0..<entries.rows.length() {
    let row = entries.rows[index]
    let column = entries.columns[index]
    let value = entries.values[index]
    if row == column {
      work[row] += value * map[row]
    } else {
      work[row] += value * map[column]
      work[column] += value * map[row]
    }
  }
  let mut left = 0.0
  let mut scale = 0.0
  for place in 0..<places {
    if !held[place] {
      let gap = work[place] - asked[place]
      left += gap * gap
      scale += work[place] * work[place]
    }
  }
  (left / (scale + 0.000000000001)).sqrt()
}

///|
test "a strip of a cylinder lies flat under the rigid polish" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    32, 8, 0.5F, 1.2F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  assert_eq(charts.length(), 1)
  let chart = charts[0]
  let (start, disk) = uv_solve_chart(chart, vertices)
  assert_true(disk)
  assert_eq(uv_map_flips(chart, start), 0)
  let (before, _) = uv_chart_area_stretch(chart, vertices, start)
  let (stretch4, _) = uv_chart_area_stretch(
    chart,
    vertices,
    uv_arap(chart, vertices, start, true, 4, 0.0F),
  )
  let polished = uv_arap(chart, vertices, start, true, UV_ARAP_ROUNDS, 0.0F)
  let (stretch12, _) = uv_chart_area_stretch(chart, vertices, polished)
  println(
    "strip 32 x 8: start \{before}, rigid 4 rounds \{stretch4}, \{UV_ARAP_ROUNDS} rounds \{stretch12}",
  )
  assert_true(before < 1.01F)
  assert_true(stretch4 < 1.01F)
  assert_true(stretch12 < 1.002F)
  assert_eq(uv_map_flips(chart, polished), 0)
}

///|
// the first solver's conformal map, settled over a thousand steps, is the map the factor
// gives outright (the thousand steps stop short of it by a thousandth)
test "the conformal map is the first solver's, without the thousand steps" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    32, 8, 0.5F, 1.2F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let chart = charts[0]
  let (_, _, boundary) = uv_chart_edges(chart)
  let (pin0, pin1) = uv_boundary_pins(chart, vertices, boundary)
  let settled = uv_lscm(chart, vertices, pin0, pin1, 1024)
  let (small, _, _, _) = uv_chart_disk_pins(chart, vertices, 128)
  let (mine, _) = uv_solve_chart(chart, vertices)
  let mut worst = 0.0F
  for index in 0..<settled.length() {
    let gap = (mine[index] - settled[index]).abs()
    if gap > worst {
      worst = gap
    }
  }
  let (a, _) = uv_chart_area_stretch(chart, vertices, small)
  let (b, _) = uv_chart_area_stretch(chart, vertices, settled)
  let (c, _) = uv_chart_area_stretch(chart, vertices, mine)
  println(
    "the conformal map of a strip: the first solver at 128 steps \{a}, at 1024 \{b}; the factor \{c}, furthest from the 1024 by \{worst}",
  )
  assert_true(worst < 0.002F)
  assert_true(c <= b)
}

///|
// the same strip at four widths: the start turns no face the other way, and the polish
// brings each of them flat
test "strips of every width start unfolded and lie flat under the polish" {
  for (segments, rows) in [(8, 2), (32, 8), (64, 24), (128, 48)] {
    let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
      segments, rows, 0.5F, 1.2F,
    )
    let charts = uv_build_charts(indices, vertex_count, triangle_count)
    let chart = charts[0]
    let (start, disk) = uv_solve_chart(chart, vertices)
    assert_true(disk)
    assert_eq(uv_map_flips(chart, start), 0)
    let (before, _) = uv_chart_area_stretch(chart, vertices, start)
    let polished = uv_arap(chart, vertices, start, true, 40, 0.0F)
    let (rigid, _) = uv_chart_area_stretch(chart, vertices, polished)
    println(
      "strip \{segments} x \{rows} (\{chart.vertices.length()} vertices): start \{before}, polished 40 rounds \{rigid}",
    )
    assert_true(rigid < 1.01F)
    assert_eq(uv_map_flips(chart, polished), 0)
  }
}

///|
// asked for a map within a stretch the polish stops once it is there: the finest strip reads
// 1.034 after twelve rounds and 1.0004 after forty, and asked for 1.01 it is within it
test "the polish stops once the map is within what was asked" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    128, 48, 0.5F, 1.2F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let chart = charts[0]
  let (start, _) = uv_solve_chart(chart, vertices)
  let polished = uv_arap(chart, vertices, start, true, 40, 1.01F)
  let (rigid, _) = uv_chart_area_stretch(chart, vertices, polished)
  println("asked for 1.01: \{rigid}")
  assert_true(rigid <= 1.01F)
}

///|
test "the map with the boundary held folds nowhere" {
  for (segments, rows) in [(8, 2), (32, 8), (128, 32)] {
    let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
      segments,
      rows,
      0.5F,
      Float::from_int(rows) * 0.15F,
    )
    let charts = uv_build_charts(indices, vertex_count, triangle_count)
    let chart = charts[0]
    let faces = uv_chart_faces(chart, vertices)
    let map = match uv_solve_tutte(chart, vertices, faces) {
      Some(map) => map
      None => fail("the map with the boundary held was not solved")
    }
    let (worst, _) = uv_chart_area_stretch(chart, vertices, map)
    println(
      "held at \{segments} x \{rows}: flips \{uv_map_flips(chart, map)}, stretch \{worst}",
    )
    assert_eq(uv_map_flips(chart, map), 0)
  }
}

///|
// a strip nine times as long as its girth: its conformal map turns faces the other way, and
// the chart then starts from the map with the boundary held, which turns none
test "a folded conformal map is set aside for the held one" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    64, 96, 0.5F, 9.6F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let chart = charts[0]
  let faces = uv_chart_faces(chart, vertices)
  let (_, _, boundary) = uv_chart_edges(chart)
  let (pin0, pin1) = uv_boundary_pins(chart, vertices, boundary)
  let held = Array::make(chart.vertices.length() * 2, false)
  held[pin0 * 2] = true
  held[pin0 * 2 + 1] = true
  held[pin1 * 2] = true
  held[pin1 * 2 + 1] = true
  let right = Array::make(chart.vertices.length() * 2, 0.0)
  right[pin1 * 2] = 1.0
  let entries = uv_conformal_entries(chart, faces)
  uv_entries_hold(entries, held, right, right)
  let factor = uv_banded_factor(entries, chart.vertices.length() * 2, held).unwrap()
  let answer = Array::make(right.length(), 0.0)
  uv_banded_solve(factor, right, answer)
  let conformal = Array::make(answer.length(), 0.0F)
  for place in 0..<answer.length() {
    conformal[place] = Float::from_double(answer[place])
  }
  let (start, disk) = uv_solve_chart(chart, vertices)
  println(
    "the long strip: its conformal map turns \{uv_map_flips(chart, conformal)} faces the other way; the start turns \{uv_map_flips(chart, start)}",
  )
  assert_true(uv_map_flips(chart, conformal) > 0)
  assert_true(disk)
  assert_eq(uv_map_flips(chart, start), 0)
}

///|
// the factor answers the system it was built from: both systems, two corners held in one and
// the whole boundary in the other, the answer's own work over the system nothing
test "what the factor solves satisfies the system" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    24, 10, 0.5F, 1.2F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let chart = charts[0]
  let faces = uv_chart_faces(chart, vertices)
  let places = chart.vertices.length() * 2
  let (_, boundary_edges, boundary) = uv_chart_edges(chart)
  let (pin0, pin1) = uv_boundary_pins(chart, vertices, boundary)
  let mut seed = 23
  let right = Array::make(places, 0.0)
  for index in 0..<places {
    seed = (seed * 137 + 71) % 10007
    right[index] = Float::from_int(seed % 1001).to_double() / 500.0 - 1.0
  }
  let ring = uv_boundary_ring(chart)
  let edge = Array::make(places, false)
  for slot in ring {
    edge[slot * 2] = true
    edge[slot * 2 + 1] = true
  }
  assert_eq(ring.length(), boundary_edges)
  let two = Array::make(places, false)
  two[pin0 * 2] = true
  two[pin0 * 2 + 1] = true
  two[pin1 * 2] = true
  two[pin1 * 2 + 1] = true
  let conformal = uv_conformal_entries(chart, faces)
  let laplacian = uv_laplacian_entries(chart, faces)
  let answer = Array::make(places, 0.0)
  for
    (system, held, name) in [
      (conformal, two, "conformal, two corners held"),
      (laplacian, two, "laplacian, two corners held"),
      (laplacian, edge, "laplacian, the boundary held"),
    ] {
    let asked = right.copy()
    uv_entries_hold(system, held, right, asked)
    let factor = uv_banded_factor(system, places, held).unwrap()
    uv_banded_solve(factor, asked, answer)
    let left = uv_entries_left(system, places, held, answer, right)
    println(
      "\{name}: \{places} places in a band of \{factor.band}, work left \{left}, a held place back at its value \{(answer[pin0 * 2] - right[pin0 * 2]).abs() < 0.000000000001}",
    )
    assert_true(left < 0.000001)
    assert_true((answer[pin0 * 2] - right[pin0 * 2]).abs() < 0.000000000001)
  }
}

///|
test "the map is the same solved twice, and so is the polish" {
  let (vertices, indices, vertex_count, triangle_count) = uv_test_cylinder(
    48, 12, 0.5F, 1.2F,
  )
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let chart = charts[0]
  let (first, _) = uv_solve_chart(chart, vertices)
  let (second, _) = uv_solve_chart(chart, vertices)
  for index in 0..<first.length() {
    assert_eq(first[index], second[index])
  }
  let one = uv_arap(chart, vertices, first, true, UV_ARAP_ROUNDS, 0.0F)
  let two = uv_arap(chart, vertices, first, true, UV_ARAP_ROUNDS, 0.0F)
  for index in 0..<one.length() {
    assert_eq(one[index], two[index])
  }
}
