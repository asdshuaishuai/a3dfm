///|
// Seams by distortion. The charts are solved, the face which stretches furthest from its
// chart's mean is found, and the faces around it are cut off as a chart of their own; then
// the charts are solved again. It ends when every chart still holding a cut to try is within
// the budget, when `max_cuts` seams are placed, or when no chart which stretches past the
// budget has a cut left to try. A cut is kept when it brings the worst stretch of the charts
// still being worked on down by a hundredth; one which does not is taken back, and the chart
// is tried with the next of its four regions (uv_attempt), four in all, the last of them kept
// to go on from while cuts are left. A region which has nothing to cut (under a tight budget
// the first ball is the whole of almost every chart) spends an attempt the same way. What
// comes back is the best layout the rounds saw.
// What is read is the relative area stretch of a face of a chart over the map its polish
// ends on: a sphere cut along one meridian reads 7912 by its conformal map and 3.2 by the
// polish, and three cuts bring it under 2 (the anisotropy, the older measure, reads 4 on the
// same chart). The charts too small to be charts go back into a neighbour when that costs no
// stretch.
// A chart which is not a disk has no map. It is read by how far it is from one — an annulus
// or a closed sphere one step, a handle with a boundary two, a closed handle three — a whole
// cap above the stretch of any disk, so that it is opened before any disk is worked on, and a
// cut is kept only when it brings it a step nearer. One with no boundary at all (a closed
// mesh with no seam vertex) takes a share of itself off, halved until it is a disk, and what
// stays is a disk too (uv_region_ring); by its planar projection the worst face of such a
// chart lies on the silhouette, and a ball there was a belt round it, which took ten cuts to
// clear. One with a boundary takes a band from one boundary to another (uv_isolate, a
// negative threshold), which cuts an annulus into two disks. A region never leaves a piece
// of the chart enclosed (uv_absorb_small), so a cut in a disk leaves disks.
priv struct UvMeasure {
  uv : Array[Float]
  disk : Bool
  stretch : Array[Float]
  worst : Float
  sources : Array[Int32]
  // whether it has no boundary at all
  whole : Bool
}

///|
// a name for the faces of a chart: a 64-bit pattern over their source indices, in slot
// order. A chart a later round cuts nothing out of has the same faces, so it is solved once
fn uv_faces_key(faces : Array[Int32]) -> Int64 {
  let mut hash : Int64 = 0xcbf29ce484222325L
  for face in faces {
    hash = (hash ^ (face.to_int64() & 0xFFL)) * 0x100000001B3L
    hash = (hash ^ ((face.to_int64() >> 8) & 0xFFL)) * 0x100000001B3L
  }
  hash
}

///|
// a chart solved and read: its map, whether it is a disk, the relative area stretch of every
// face, the worst, and the source vertex every slot of the map belongs to.
// The map is chosen among candidates, one which folds nowhere before one which stretches
// less: a folded chart is worse than a stretched one, since its texture does not come back
// from it. The candidates are the chart's start and the Möbius transformation of it which
// stretches least (uv_solve_chart, uv_mobius_best); the same over the map its polish ends on
// (uv_arap); and, when that one is past the budget by half or folds, the same again over the
// map with the boundary held, which folds nowhere and starts elsewhere (the polish is a local
// iteration and settles where it started when the start is far from flat). A chart which is
// not a disk keeps the map it starts from, a planar projection, and is read by how far it is
// from a disk (the note at the struct)
fn uv_measure(
  chart : UvChart,
  vertices : Array[Float],
  source_map : Array[Int32],
  budget : Float,
) -> UvMeasure {
  let (start, disk) = uv_solve_chart(chart, vertices)
  let mut uv = start
  if disk {
    let enough = budget * 0.5F
    // the best map so far: no face turned the other way, and the least stretch among those
    let mut chosen = uv_mobius_best(chart, vertices, start)
    let (first_worst, _) = uv_chart_area_stretch(chart, vertices, chosen)
    let mut chosen_worst = first_worst
    for held in [false, true] {
      if held && chosen_worst <= budget * 1.5F {
        break
      }
      let from = if held {
        match uv_solve_tutte(chart, vertices, uv_chart_faces(chart, vertices)) {
          Some(map) => map
          None => continue
        }
      } else {
        start
      }
      let polished = uv_mobius_best(
        chart,
        vertices,
        uv_arap(chart, vertices, from, true, UV_ARAP_MOST, enough),
      )
      let (stretch, _) = uv_chart_area_stretch(chart, vertices, polished)
      let folds = uv_map_flips(chart, polished)
      if folds == 0 && stretch < chosen_worst {
        chosen = polished
        chosen_worst = stretch
      }
    }
    uv = chosen
  }
  let (edge_count, boundary_edges, _) = uv_chart_edges(chart)
  let stretch = if disk {
    uv_chart_face_stretch(chart, vertices, uv)
  } else {
    Array::make(chart.triangles.length() / 3, UV_STRETCH_CAP)
  }
  let mut worst = 1.0F
  for face in 0..<stretch.length() {
    if stretch[face] > worst {
      worst = stretch[face]
    }
  }
  // how far a chart is from a disk, by Euler's characteristic: a disk with h holes and g
  // handles has 1 - h - 2g of it, a closed surface with g handles 2 - 2g. So a chart with a
  // boundary is 1 - chi steps from a disk (an annulus one, a handle with a boundary two), a
  // closed one 2 - chi, and one more for the cut which gives it a boundary
  if !disk {
    let chi = chart.vertices.length() -
      edge_count +
      chart.triangles.length() / 3
    let steps = if boundary_edges == 0 { 3 - chi } else { 1 - chi }
    worst = UV_STRETCH_CAP * Float::from_int(steps + 1)
  }
  let sources = Array::makei(chart.vertices.length(), fn(slot : Int32) {
    source_map[chart.vertices[slot]]
  })
  UvMeasure::{ uv, disk, stretch, worst, sources, whole: boundary_edges == 0, }
}

///|
// how many cuts have been tried on a chart and taken back
fn uv_attempted(attempts : Map[Int64, Int32], key : Int64) -> Int32 {
  match attempts.get(key) {
    Some(value) => value
    None => 0
  }
}

///|
// how few faces make a chart a fragment, which goes back into a neighbour
fn uv_fragment_size(triangle_count : Int32) -> Int32 {
  let share = triangle_count / 100
  if share < 16 {
    16
  } else {
    share
  }
}

///|
// The charts too small to be charts go back into the neighbour they share the most seam with
// (a cut which takes three faces off a corner has been kept here, and a packing of nine
// charts over a capsule held four with fewer than twelve faces). A fragment may be where the
// stretch of its neighbour was, though (the cap of a capsule, the pole of a sphere): the
// chart it goes back into is solved again, and the seam is given back unless the worst
// stretch of the two charts before has not grown by more than a hundredth. A chart kept so
// is left alone, and a chart which is not a disk takes nothing back. What is solved is kept
// in `measured`, by the faces of the chart. Returns the
// seams left and the cuts left: a seam given back is not a cut
fn uv_absorb_fragments(
  vertices : Array[Float],
  indices : Array[Int32],
  vertex_count : Int32,
  triangle_count : Int32,
  angle : Float,
  symmetry : Int32,
  regions : Array[Int32],
  seams : Array[Int64],
  cuts : Int32,
  budget : Float,
  measured : Map[Int64, UvMeasure],
) -> (Array[Int64], Int32) {
  let build = fn(kept : Array[Int64]) {
    uv_build_seam_charts(
      vertices, indices, vertex_count, triangle_count, angle, symmetry, regions,
      kept,
    )
  }
  let mut cuts = cuts
  let least = uv_fragment_size(triangle_count)
  let mut kept = seams.copy()
  let kept_out : Array[Int64] = []
  for _ in 0..<64 {
    let (_, _, charts, source_map, chart_faces) = build(kept)
    // the first chart too small to be a chart which was not kept on purpose
    let mut fragment = -1
    for chart in 0..<charts.length() {
      if chart_faces[chart].length() < least &&
        !kept_out.contains(uv_faces_key(chart_faces[chart])) {
        fragment = chart
        break
      }
    }
    if fragment < 0 {
      break
    }
    // which charts each seam kept separates
    let sides : Map[Int64, Array[Int32]] = Map([])
    for chart in 0..<charts.length() {
      let triangles = charts[chart].triangles
      for face in 0..<(triangles.length() / 3) {
        for corner in 0..<3 {
          let from = triangles[face * 3 + corner]
          let to = triangles[face * 3 + (corner + 1) % 3]
          let a = source_map[charts[chart].vertices[from]]
          let b = source_map[charts[chart].vertices[to]]
          let key = uv_edge_key(a, b)
          if kept.contains(key) {
            match sides.get(key) {
              Some(list) => if !list.contains(chart) { list.push(chart) }
              None => sides[key] = [chart]
            }
          }
        }
      }
    }
    // the neighbour the fragment shares the most seam with
    let shares : Map[Int32, Int32] = Map([])
    for key in kept {
      match sides.get(key) {
        Some(list) =>
          if list.contains(fragment) {
            for other in list {
              if other != fragment {
                match shares.get(other) {
                  Some(count) => shares[other] = count + 1
                  None => shares[other] = 1
                }
              }
            }
          }
        None => ()
      }
    }
    let mut host = -1
    let mut most = 0
    for other in shares.keys() {
      if shares[other] > most {
        most = shares[other]
        host = other
      }
    }
    if host < 0 {
      kept_out.push(uv_faces_key(chart_faces[fragment]))
      continue
    }
    let fragment_faces = chart_faces[fragment]
    let fragment_key = uv_faces_key(fragment_faces)
    let host_key = uv_faces_key(chart_faces[host])
    // a chart which is not a disk takes nothing back: its map is a projection, and the
    // fragment has a map of its own
    let host_disk = match measured.get(host_key) {
      Some(value) => value.disk
      None => true
    }
    if !host_disk {
      kept_out.push(fragment_key)
      continue
    }
    let final_host = host
    let joined = kept.filter(fn(key : Int64) {
      match sides.get(key) {
        Some(list) => !(list.contains(fragment) && list.contains(final_host))
        None => true
      }
    })
    let (split, _, charts, source_map, chart_faces) = build(joined)
    let was = match measured.get(fragment_key) {
      Some(value) => value.worst
      None => 1.0F
    }
    let was_host = match measured.get(host_key) {
      Some(value) => value.worst
      None => 1.0F
    }
    let ceiling = if was > was_host { was } else { was_host }
    // the chart the fragment went back into: the one which holds its first face
    let mut into = -1
    for chart in 0..<charts.length() {
      if chart_faces[chart].contains(fragment_faces[0]) {
        into = chart
        break
      }
    }
    if into >= 0 {
      let value = uv_measure(charts[into], split, source_map, budget)
      if value.worst <= ceiling * 1.01F {
        kept = joined
        cuts -= 1
        measured[uv_faces_key(chart_faces[into])] = value
        continue
      }
    }
    kept_out.push(fragment_key)
  }
  (kept, cuts)
}

///|
// the region a chart is tried with, in order: the ball of the faces stretching past the square
// root of the budget, then the half of the chart nearest the worst face, then the ball of the
// faces stretching past the budget itself, then the quarter of the chart nearest the worst
// face. A ball is what a peak of distortion wants (the cap of a capsule, the pole of a
// sphere); a share of the chart is what a shape distorted all over wants, and the share is
// the faces nearest the worst one taken in the order their distance is settled, which is one
// connected piece (the faces within half the greatest distance were tried first: on a torus
// that came out a ring of pieces, nine charts where four would do).
// `plain` tells a chart which is not a disk: 1 one with no boundary, 2 one with a boundary.
// The first has no map to read a ball off and takes shares, by halves; the second takes bands
// from one boundary to another, of the shares, read by a negative threshold. Returns the
// threshold of the ball and the share, one of them nothing
fn uv_attempt(budget : Float, attempt : Int32, plain : Int32) -> (Float, Float) {
  let share = if attempt == 0 {
    0.5F
  } else if attempt == 1 {
    0.25F
  } else if attempt == 2 {
    0.125F
  } else {
    0.0625F
  }
  if plain == 1 {
    (0.0F, share)
  } else if plain == 2 {
    (-1.0F, share)
  } else if attempt == 0 {
    (budget.sqrt(), 0.0F)
  } else if attempt == 1 {
    (0.0F, 0.5F)
  } else if attempt == 2 {
    (budget, 0.0F)
  } else {
    (0.0F, 0.25F)
  }
}

///|
// the seams to place by distortion, how many cuts they are, and the charts as they were last
// solved, by their faces, for the packing to take up
fn uv_distortion_cuts(
  vertices : Array[Float],
  indices : Array[Int32],
  vertex_count : Int32,
  triangle_count : Int32,
  angle : Float,
  symmetry : Int32,
  regions : Array[Int32],
  budget : Float,
  max_cuts : Int32,
) -> (Array[Int64], Int32, Map[Int64, UvMeasure]) {
  let seams : Array[Int64] = []
  let mut kept = 0
  // the layout the rounds go on from, and the best layout they saw: not always the same
  // once a last attempt is kept to go on from
  let mut held : Array[Int64] = []
  let mut held_kept = 0
  let mut held_stretch = UV_STRETCH_CAP * 2.0F
  let mut best : Array[Int64] = []
  let mut best_kept = 0
  let mut best_stretch = UV_STRETCH_CAP * 2.0F
  let measured : Map[Int64, UvMeasure] = Map([])
  let attempts : Map[Int64, Int32] = Map([])
  let mut tried_key = 0L
  let mut trial = false
  // every round either keeps a cut (no more than `max_cuts`) or spends an attempt (four a
  // chart), and a cut leaves at most fifty charts behind it (the pieces beside its region
  // hold a fiftieth of the chart each at least), so the rounds are bounded. The bound is a
  // net against a fault: the rounds are meant to end by the budget, by the cuts or by the
  // attempts, never by it (a tighter one has stopped a torus at 1.226 under a budget of
  // 1.05 with a cut to spare)
  let (_, _, first_charts, _, _) = uv_build_seam_charts(
    vertices,
    indices,
    vertex_count,
    triangle_count,
    angle,
    symmetry,
    regions,
    [],
  )
  let limit = 3 + 2 * max_cuts + 12 * (first_charts.length() + 50 * max_cuts)
  for _ in 0..<=limit {
    let (split, _, charts, source_map, chart_faces) = uv_build_seam_charts(
      vertices, indices, vertex_count, triangle_count, angle, symmetry, regions,
      seams,
    )
    let mut worst = 1.0F
    let mut open_worst = 1.0F
    let mut worst_chart = 0
    let mut worst_slot = 0
    let mut worst_key = 0L
    for chart_index in 0..<charts.length() {
      let key = uv_faces_key(chart_faces[chart_index])
      let measure = match measured.get(key) {
        Some(value) => value
        None => {
          let value = uv_measure(charts[chart_index], split, source_map, budget)
          measured[key] = value
          value
        }
      }
      if measure.worst > worst {
        worst = measure.worst
      }
      // the face to cut is the worst of the charts which still have an attempt left
      if uv_attempted(attempts, key) < 4 && measure.worst > open_worst {
        for face in 0..<measure.stretch.length() {
          if measure.stretch[face] == measure.worst {
            worst_slot = face
            break
          }
        }
        open_worst = measure.worst
        worst_chart = chart_index
        worst_key = key
      }
    }
    if trial {
      // a chart on its last attempt keeps its cut though the cut did not help, as long as
      // cuts are left: a chart cut in two is two charts with attempts of their own, and the
      // rounds go on from there. What comes back is the best layout the rounds saw, not the
      // one they ended on (a torus under a budget of 1.2 has stopped at 1.22 with a cut to
      // spare otherwise)
      // ...but not on a chart which is not a disk: its reading is how far it is from one,
      // and a cut which does not bring it nearer has nothing to explore from
      let tried_disk = match measured.get(tried_key) {
        Some(value) => value.disk
        None => true
      }
      let last_try = tried_disk &&
        uv_attempted(attempts, tried_key) == 3 &&
        kept <= max_cuts
      if open_worst < held_stretch * 0.99F || last_try {
        held = seams.copy()
        held_kept = kept
        held_stretch = open_worst
      } else {
        // taken back: the chart which was cut has an attempt fewer left
        attempts[tried_key] = uv_attempted(attempts, tried_key) + 1
        for _ in 0..<seams.length() {
          ignore(seams.pop())
        }
        for key in held {
          seams.push(key)
        }
        kept = held_kept
        trial = false
        continue
      }
    } else {
      held = seams.copy()
      held_kept = kept
      held_stretch = open_worst
    }
    if held_stretch < best_stretch {
      best = seams.copy()
      best_kept = kept
      best_stretch = held_stretch
    }
    trial = false
    if worst <= budget || open_worst <= budget || kept >= max_cuts {
      break
    }
    let measure = measured[worst_key]
    let plain = if measure.disk { 0 } else if measure.whole { 1 } else { 2 }
    let (threshold, share) = uv_attempt(
      budget,
      uv_attempted(attempts, worst_key),
      plain,
    )
    let cut = uv_isolate(
      charts[worst_chart],
      split,
      source_map,
      measure.stretch,
      worst_slot,
      threshold,
      share,
    )
    let mut added = 0
    for key in cut {
      if !seams.contains(key) {
        seams.push(key)
        added += 1
      }
    }
    if added == 0 {
      // nothing to cut here (the ball took the whole chart, or its border is cut already): a
      // spent attempt, not the chart's four — under a tight budget the first ball is the
      // whole of almost every chart, and the other three regions are the ones which cut
      attempts[worst_key] = uv_attempted(attempts, worst_key) + 1
      continue
    }
    kept += 1
    tried_key = worst_key
    trial = true
  }
  let (seams, kept) = uv_absorb_fragments(
    vertices, indices, vertex_count, triangle_count, angle, symmetry, regions, best,
    best_kept, budget, measured,
  )
  (seams, kept, measured)
}

///|
// The seam edges which take the faces around the worst face of a chart off as a chart of
// their own. The region is grown face by face in the order the distance over the surface from
// the worst face is settled: up to a share of the chart, or, with no share, as long as a face
// stretches past the threshold (one piece, without arms). A region past half the chart leaves
// the cut on its other side. A chart with no boundary takes the region's border as it stands;
// on one with a boundary the region is first joined to the boundary by the shortest run of
// faces, so that what remains beside it is a disk and not a ring; and the pieces beside it too
// small to be a chart go with it. A chart which is not a disk and has a boundary (an annulus)
// is given a negative threshold instead, and takes a band: grown round the shortest run of
// faces from one of its boundaries to another, up to its share, which cuts an annulus into two
// disks. No piece of the chart is left enclosed by a region (uv_absorb_small), so the cut of
// a disk leaves disks
fn uv_isolate(
  chart : UvChart,
  vertices : Array[Float],
  source_map : Array[Int32],
  stretch : Array[Float],
  seed : Int32,
  threshold : Float,
  share : Float,
) -> Array[Int64] {
  let count = chart.triangles.length() / 3
  let keys = Array::make(count * 3, 0L)
  let sides : Map[Int64, Array[Int32]] = Map([])
  for face in 0..<count {
    for corner in 0..<3 {
      let a = chart.triangles[face * 3 + corner]
      let b = chart.triangles[face * 3 + (corner + 1) % 3]
      let key = uv_edge_key(chart.vertices[a], chart.vertices[b])
      keys[face * 3 + corner] = key
      match sides.get(key) {
        Some(list) => list.push(face)
        None => sides[key] = [face]
      }
    }
  }
  // a band starts on a boundary: the first face of the chart which lies on one
  let mut origin = seed
  let marks = if threshold < 0.0F {
    let marks = uv_boundary_marks(chart, keys, sides)
    for face in 0..<count {
      if marks[face] >= 0 {
        origin = face
        break
      }
    }
    marks
  } else {
    Array::make(count, -1)
  }
  // the region grows from the worst face, or a band from the shortest run of faces from the
  // boundary it starts on to another boundary: a band grown round a single face wraps a long
  // tube before it reaches its other end, and a ring is not a band
  let mut sources : Array[Int32] = [origin]
  if threshold < 0.0F {
    let from = marks[origin]
    let starts : Array[Int32] = []
    for face in 0..<count {
      if marks[face] == from {
        starts.push(face)
      }
    }
    let (reached_from, parent) = uv_face_order(
      chart, vertices, keys, sides, starts,
    )
    let mut end = -1
    for face in reached_from {
      if marks[face] >= 0 && marks[face] != from {
        end = face
        break
      }
    }
    if end >= 0 {
      sources = []
      let mut face = end
      while face >= 0 {
        sources.push(face)
        face = parent[face]
      }
    }
  }
  let (order, _) = uv_face_order(chart, vertices, keys, sides, sources)
  let whole = uv_chart_whole(keys, count, sides)
  let region = Array::make(count, false)
  let mut size = 0
  // a ball is never a fragment: the fortieth of the chart at least, three faces at the very
  // least
  let least = if count / 40 < 3 { 3 } else { count / 40 }
  if share > 0.0F {
    let share_of = (share * Float::from_int(count)).to_int()
    let wanted = if share_of < least { least } else { share_of }
    for face in order {
      if size >= wanted {
        break
      }
      region[face] = true
      size += 1
    }
  } else {
    for face in order {
      if size >= least && stretch[face] <= threshold {
        break
      }
      region[face] = true
      size += 1
    }
  }
  // a chart with no boundary takes a disk off: a share which wraps the chart (a belt round a
  // long shape) leaves a ring behind it, and the rounds after that spend themselves on the
  // ring. So the share is halved until the border of the region is one loop
  if whole && size < count {
    let mut wanted = size
    while wanted > least && !uv_region_ring(chart, keys, sides, region) {
      wanted = if wanted / 2 < least { least } else { wanted / 2 }
      for face in 0..<count {
        region[face] = false
      }
      size = 0
      for face in order {
        if size >= wanted {
          break
        }
        region[face] = true
        size += 1
      }
    }
  }
  uv_absorb_small(keys, sides, region, whole)
  if size * 2 > count {
    // the region took most of the chart: the cut is the same with the region the other side
    // of it
    for face in 0..<count {
      region[face] = !region[face]
    }
    return uv_region_border(chart, source_map, keys, sides, region)
  }
  let mut touches = false
  for face in 0..<count {
    for corner in 0..<3 {
      if sides[keys[face * 3 + corner]].length() == 1 && region[face] {
        touches = true
      }
    }
  }
  if !whole && !touches {
    uv_join_boundary(keys, sides, region)
  }
  uv_region_border(chart, source_map, keys, sides, region)
}

///|
// whether a chart has no boundary edge at all
fn uv_chart_whole(
  keys : Array[Int64],
  count : Int32,
  sides : Map[Int64, Array[Int32]],
) -> Bool {
  let mut whole = true
  for face in 0..<count {
    if !whole {
      break
    }
    for corner in 0..<3 {
      if sides[keys[face * 3 + corner]].length() == 1 {
        whole = false
      }
    }
  }
  whole
}

///|
// whether the border of a region of a chart is one loop, every vertex of it on two of its
// edges: the region is then a disk, and what stays of the chart is what the chart was, with
// a boundary
fn uv_region_ring(
  chart : UvChart,
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
  region : Array[Bool],
) -> Bool {
  let ends_a : Array[Int32] = []
  let ends_b : Array[Int32] = []
  for face in 0..<region.length() {
    if !region[face] {
      continue
    }
    for corner in 0..<3 {
      let mut outside = false
      for other in sides[keys[face * 3 + corner]] {
        if !region[other] {
          outside = true
        }
      }
      if outside {
        ends_a.push(chart.triangles[face * 3 + corner])
        ends_b.push(chart.triangles[face * 3 + (corner + 1) % 3])
      }
    }
  }
  if ends_a.length() == 0 {
    return false
  }
  // the border edges which meet at every vertex of the border
  let at : Map[Int32, Array[Int32]] = Map([])
  for edge in 0..<ends_a.length() {
    for end in [ends_a[edge], ends_b[edge]] {
      match at.get(end) {
        Some(list) => list.push(edge)
        None => at[end] = [edge]
      }
    }
  }
  let seen = Array::make(ends_a.length(), false)
  let mut loops = 0
  for start in 0..<ends_a.length() {
    if seen[start] {
      continue
    }
    loops += 1
    let mut edge = start
    let mut from = -1
    // round the loop: over the edge to the end it did not come from, then on to the other
    // edge at that end
    while !seen[edge] {
      seen[edge] = true
      let next = if ends_a[edge] == from { ends_b[edge] } else { ends_a[edge] }
      let there = at[next]
      if there.length() != 2 {
        return false
      }
      let other = if there[0] == edge { there[1] } else { there[0] }
      from = next
      edge = other
    }
    if edge != start {
      return false
    }
  }
  loops == 1
}

///|
// every face of a chart in the order the distance over the surface from the nearest of the
// `sources` is settled, and the face each was reached from (-1 for a source)
fn uv_face_order(
  chart : UvChart,
  vertices : Array[Float],
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
  sources : Array[Int32],
) -> (Array[Int32], Array[Int32]) {
  let count = chart.triangles.length() / 3
  let distance = Array::make(count, 1.0e30F)
  let parent = Array::make(count, -1)
  let order : Array[Int32] = []
  let heap_keys : Array[Float] = []
  let heap_items : Array[Int32] = []
  for face in sources {
    if distance[face] > 0.0F {
      distance[face] = 0.0F
      uv_heap_push(heap_keys, heap_items, 0.0F, face, false)
    }
  }
  while heap_items.length() > 0 {
    let (so_far, face) = uv_heap_pop(heap_keys, heap_items, false)
    if so_far > distance[face] {
      continue
    }
    order.push(face)
    for corner in 0..<3 {
      for other in sides[keys[face * 3 + corner]] {
        if other != face {
          let reached = so_far + uv_face_step(chart, vertices, face, other)
          if reached < distance[other] {
            distance[other] = reached
            parent[other] = face
            uv_heap_push(heap_keys, heap_items, reached, other, false)
          }
        }
      }
    }
  }
  (order, parent)
}

///|
// the step from a face to the one across an edge: between their middles
fn uv_face_step(
  chart : UvChart,
  vertices : Array[Float],
  face : Int32,
  other : Int32,
) -> Float {
  let mut squared = 0.0F
  for axis in 0..<3 {
    let between = uv_face_middle(chart, vertices, other, axis) -
      uv_face_middle(chart, vertices, face, axis)
    squared += between * between
  }
  squared.sqrt()
}

///|
// one coordinate of the middle of a face
fn uv_face_middle(
  chart : UvChart,
  vertices : Array[Float],
  face : Int32,
  axis : Int32,
) -> Float {
  (
    uv_point(vertices, chart.vertices[chart.triangles[face * 3]], axis) +
    uv_point(vertices, chart.vertices[chart.triangles[face * 3 + 1]], axis) +
    uv_point(vertices, chart.vertices[chart.triangles[face * 3 + 2]], axis)
  ) /
  3.0F
}

///|
// the pieces of a chart outside a region which are too small to be charts of their own join
// the region, and so does every piece a region has enclosed (a chart with a boundary only):
// what stays beside a disk would otherwise be a ring
fn uv_absorb_small(
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
  region : Array[Bool],
  whole : Bool,
) -> Unit {
  let count = region.length()
  let least = if count < 200 { 4 } else { count / 50 }
  let piece = Array::make(count, -1)
  for start in 0..<count {
    if region[start] || piece[start] >= 0 {
      continue
    }
    let piece_index = start
    let members : Array[Int32] = []
    piece[start] = piece_index
    members.push(start)
    let mut head = 0
    let mut touches = false
    while head < members.length() {
      let face = members[head]
      head += 1
      for corner in 0..<3 {
        if sides[keys[face * 3 + corner]].length() == 1 {
          touches = true
        }
        for other in sides[keys[face * 3 + corner]] {
          if other != face && !region[other] && piece[other] < 0 {
            piece[other] = piece_index
            members.push(other)
          }
        }
      }
    }
    if members.length() < least || (!whole && !touches) {
      for face in members {
        region[face] = true
      }
    }
  }
}

///|
// the boundary a face lies on, named by a vertex of one of its boundary edges, -1 for a face
// on none: the ends of the boundary edges are joined, and a boundary is what they join into
fn uv_boundary_marks(
  chart : UvChart,
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
) -> Array[Int32] {
  let count = chart.triangles.length() / 3
  let parent = Array::makei(chart.vertices.length(), fn(slot : Int32) { slot })
  for face in 0..<count {
    for corner in 0..<3 {
      if sides[keys[face * 3 + corner]].length() == 1 {
        uv_union(
          parent,
          chart.triangles[face * 3 + corner],
          chart.triangles[face * 3 + (corner + 1) % 3],
        )
      }
    }
  }
  let marks = Array::make(count, -1)
  for face in 0..<count {
    for corner in 0..<3 {
      if sides[keys[face * 3 + corner]].length() == 1 {
        marks[face] = uv_find(parent, chart.triangles[face * 3 + corner])
      }
    }
  }
  marks
}

///|
// the edges between the faces of a region and the faces of its chart outside it, as seams
// of the source mesh
fn uv_region_border(
  chart : UvChart,
  source_map : Array[Int32],
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
  region : Array[Bool],
) -> Array[Int64] {
  let seams : Array[Int64] = []
  for face in 0..<region.length() {
    if !region[face] {
      continue
    }
    for corner in 0..<3 {
      let mut outside = false
      for other in sides[keys[face * 3 + corner]] {
        if !region[other] {
          outside = true
        }
      }
      if outside {
        let a = chart.triangles[face * 3 + corner]
        let b = chart.triangles[face * 3 + (corner + 1) % 3]
        seams.push(
          uv_edge_key(
            source_map[chart.vertices[a]],
            source_map[chart.vertices[b]],
          ),
        )
      }
    }
  }
  seams
}

///|
// join a region of a chart to the chart's boundary: the shortest run of faces from the
// region to a face on the boundary, counted in faces and read in slot order at equal length,
// and its faces become the region's
fn uv_join_boundary(
  keys : Array[Int64],
  sides : Map[Int64, Array[Int32]],
  region : Array[Bool],
) -> Unit {
  let count = region.length()
  let parent = Array::make(count, -1)
  let seen = region.copy()
  let queue : Array[Int32] = []
  for face in 0..<count {
    if region[face] {
      queue.push(face)
    }
  }
  let mut head = 0
  let mut reached = -1
  while head < queue.length() && reached < 0 {
    let face = queue[head]
    head += 1
    for corner in 0..<3 {
      let others = sides[keys[face * 3 + corner]]
      if others.length() == 1 {
        reached = face
        break
      }
      for other in others {
        if !seen[other] {
          seen[other] = true
          parent[other] = face
          queue.push(other)
        }
      }
    }
  }
  let mut face = reached
  while face >= 0 && !region[face] {
    region[face] = true
    face = parent[face]
  }
}

///|
// whether `a` comes out of a heap before `b`: with `descending` the larger key first, else
// the smaller; at equal keys the smaller item
fn uv_heap_before(
  key_a : Float,
  item_a : Int32,
  key_b : Float,
  item_b : Int32,
  descending : Bool,
) -> Bool {
  let keys = if descending { key_a > key_b } else { key_a < key_b }
  keys || (key_a == key_b && item_a < item_b)
}

///|
fn uv_heap_push(
  heap_keys : Array[Float],
  heap_items : Array[Int32],
  key : Float,
  item : Int32,
  descending : Bool,
) -> Unit {
  heap_keys.push(key)
  heap_items.push(item)
  let mut at = heap_keys.length() - 1
  while at > 0 {
    let parent = (at - 1) / 2
    if !uv_heap_before(
        heap_keys[at],
        heap_items[at],
        heap_keys[parent],
        heap_items[parent],
        descending,
      ) {
      break
    }
    let swap_key = heap_keys[parent]
    heap_keys[parent] = heap_keys[at]
    heap_keys[at] = swap_key
    let swap_item = heap_items[parent]
    heap_items[parent] = heap_items[at]
    heap_items[at] = swap_item
    at = parent
  }
}

///|
fn uv_heap_pop(
  heap_keys : Array[Float],
  heap_items : Array[Int32],
  descending : Bool,
) -> (Float, Int32) {
  let key = heap_keys[0]
  let item = heap_items[0]
  let last_key = heap_keys.pop().unwrap()
  let last_item = heap_items.pop().unwrap()
  let length = heap_keys.length()
  if length > 0 {
    heap_keys[0] = last_key
    heap_items[0] = last_item
    let mut at = 0
    while true {
      let left = at * 2 + 1
      if left >= length {
        break
      }
      let right = left + 1
      let mut first = left
      if right < length &&
        uv_heap_before(
          heap_keys[right],
          heap_items[right],
          heap_keys[left],
          heap_items[left],
          descending,
        ) {
        first = right
      }
      if !uv_heap_before(
          heap_keys[first],
          heap_items[first],
          heap_keys[at],
          heap_items[at],
          descending,
        ) {
        break
      }
      let swap_key = heap_keys[at]
      heap_keys[at] = heap_keys[first]
      heap_keys[first] = swap_key
      let swap_item = heap_items[at]
      heap_items[at] = heap_items[first]
      heap_items[first] = swap_item
      at = first
    }
  }
  (key, item)
}
