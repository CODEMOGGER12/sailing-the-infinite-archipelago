class_name StoryPieces
extends RefCounted
## Sets the scene on the letter's five islands (see Story): the harbour's quay
## and cottages, the lighthouse on Gull Rock, Blossom Holm's orchard, the broken
## pier and its empty house, and Farlight's house and jetty, with the two people
## standing on the quays.
##
## Runs on the island's generation thread like the rest of IslandGenerator._build:
## pure data. `facing` (local, unit) points toward where the boat comes from, so
## quays and the pier reach out that way.

const COTTAGE_GAP := 9.5


## Places stop `stop`'s pieces into `props` and its lamps into `lights`.
## Returns {docks, clear, beams} like a great island's _settle, plus marks:
## local points StoryKeeper needs {lamp, float, rower}.
static func settle(stop: int, heights: PackedFloat32Array, n: int, step: float, extent: float, r: float,
		seed_value: int, facing: Vector2, props: Dictionary, lights: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 313
	var sample := func(q: Vector2) -> Vector4:
		return IslandGenerator._sample_surface(heights, n, step, extent, seed_value, q.x, q.y)
	var out := {"docks": [], "clear": [], "beams": [], "marks": {}}
	if facing.length_squared() < 0.5:
		facing = Vector2(0.0, 1.0)
	match stop:
		0:
			var quay := _dock(sample, facing, Story.QUAY, out, props)
			if not quay.is_empty():
				var root: Vector2 = quay["root"]
				var toward: Vector2 = quay["toward"]
				_cottages(sample, root - toward * 22.0, 4, rng, props, lights, out, true)
				_cargo(quay, rng, props)
				_figure(quay, &"keeper", props)
				_dock_lamp(quay, props, lights)
				var side := Vector2(-toward.y, toward.x)
				out["marks"]["float"] = root + toward * (ProceduralMeshBuilder.DOCK_LENGTH + 30.0) + side * 14.0
		1:
			var top := _summit(sample, extent)
			var basis := Basis(Vector3.UP, atan2(-facing.x, -facing.y))
			IslandGenerator._push(props, &"lighthouse", Transform3D(basis, top), Color(1, 1, 1))
			IslandGenerator._push(props, &"lighthouse_glow", Transform3D(basis, top), Color(1, 1, 1))
			var lamp := top + Vector3.UP * ProceduralMeshBuilder.LIGHTHOUSE_LAMP
			lights.append([lamp, IslandGenerator.LAMP_COLOUR, 2.4, 30.0, 0.0])
			out["beams"].append(lamp)
			out["clear"].append(Vector3(top.x, top.z, 6.0))
			out["marks"]["lamp"] = lamp
			# The keeper's hut, a few steps down the rock, its window lit.
			_cottages(sample, Vector2(top.x, top.z) - facing * 9.0, 1, rng, props, lights, out, true, 0.75)
		2:
			_orchard(sample, extent, facing, rng, props, out)
		3:
			var root := _shore(sample, facing, 0.6)
			var toward := facing
			var basis := Basis(Vector3.UP, atan2(-toward.x, -toward.y))
			IslandGenerator._push(props, &"pier_ruin", Transform3D(basis, Vector3(root.x, 1.0, root.y)), Color(1, 1, 1))
			out["clear"].append(Vector3(root.x, root.y, 5.0))
			# The house, dark and greyed, back from the pier.
			_cottages(sample, root - toward * 16.0, 1, rng, props, lights, out, false)
			out["marks"]["rower"] = root + toward * (StoryMeshes.PIER_LENGTH + 34.0)
		4:
			var jetty := _dock(sample, facing, Story.JETTY, out, props)
			if not jetty.is_empty():
				var root: Vector2 = jetty["root"]
				_cottages(sample, root - (jetty["toward"] as Vector2) * 14.0, 1, rng, props, lights, out, true)
				_figure(jetty, &"wren", props)
				_dock_lamp(jetty, props, lights)
	return out


## Where land gives way to water walking out from the middle along `dir`.
static func _shore(sample: Callable, dir: Vector2, level: float) -> Vector2:
	var walk := Vector2.ZERO
	for k in 120:
		if (sample.call(walk) as Vector4).x < level:
			break
		walk += dir * 1.0
	return walk - dir * 1.0


## A pier with a berth down either side, out from the shore toward `facing`
## (turning a little either way until the water at both berths is deep enough).
## Records it in out.docks; returns {root, toward, basis, origin} or {}.
static func _dock(sample: Callable, facing: Vector2, dock_name: String, out: Dictionary, props: Dictionary) -> Dictionary:
	for k in 9:
		var turn := (0.3 * ceili(k / 2.0)) * (1.0 if k % 2 == 1 else -1.0)
		var toward := facing.rotated(turn)
		var across := Vector2(-toward.y, toward.x)
		var root := _shore(sample, toward, 0.6)
		var deep := true
		for t: float in [0.4, 0.6, 0.85, 1.0]:
			for sgn: float in [-1.0, 1.0]:
				var q := root + toward * ProceduralMeshBuilder.DOCK_LENGTH * t \
					+ across * sgn * (ProceduralMeshBuilder.DOCK_WIDTH * 0.5 + ProceduralMeshBuilder.BERTH_OFFSET)
				if (sample.call(q) as Vector4).x > -1.6:
					deep = false
		if not deep:
			continue
		var basis := Basis(Vector3.UP, atan2(-toward.x, -toward.y))
		var origin := Vector3(root.x, ProceduralMeshBuilder.DOCK_DECK, root.y)
		IslandGenerator._push(props, &"dock", Transform3D(basis, origin), Color(1, 1, 1))
		var berths: Array = []
		for sgn: float in [-1.0, 1.0]:
			var b := root + toward * ProceduralMeshBuilder.DOCK_LENGTH * 0.55 \
				+ across * sgn * (ProceduralMeshBuilder.DOCK_WIDTH * 0.5 + ProceduralMeshBuilder.BERTH_OFFSET)
			berths.append(Vector3(b.x, 0.0, b.y))
		out["docks"].append({"name": dock_name, "kind": &"dock", "xform": Transform3D(basis, origin),
			"berths": berths, "yaw": basis.get_euler().y})
		out["clear"].append(Vector3(root.x, root.y, 6.0))
		return {"root": root, "toward": toward, "basis": basis, "origin": origin}
	return {}


static func _dock_lamp(dock: Dictionary, props: Dictionary, lights: Array) -> void:
	var basis: Basis = dock["basis"]
	var end: Vector3 = (dock["origin"] as Vector3) + basis * Vector3(ProceduralMeshBuilder.DOCK_WIDTH * 0.5 - 0.5, 0.0,
		-ProceduralMeshBuilder.DOCK_LENGTH + 0.6)
	IslandGenerator._push(props, &"beacon", Transform3D(basis, end), Color(1, 1, 1))
	IslandGenerator._push(props, &"beacon_glow", Transform3D(basis, end), Color(1, 1, 1))
	lights.append([end + Vector3.UP * 2.1, IslandGenerator.LAMP_COLOUR, 1.4, 12.0, 0.1])


static func _cargo(dock: Dictionary, rng: RandomNumberGenerator, props: Dictionary) -> void:
	var basis: Basis = dock["basis"]
	var origin: Vector3 = dock["origin"]
	for c in 4:
		var at := origin + basis * Vector3(-1.0 + (c % 2) * 0.8, 0.0, -2.0 - c * 0.6)
		IslandGenerator._push(props, &"barrel" if c == 2 else &"crate",
			Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), at), Color(1, 1, 1))


## Someone standing near the end of a pier, looking out to sea.
static func _figure(dock: Dictionary, kind: StringName, props: Dictionary) -> void:
	var basis: Basis = dock["basis"]
	var at: Vector3 = (dock["origin"] as Vector3) + basis * Vector3(-0.5, 0.06, -ProceduralMeshBuilder.DOCK_LENGTH + 2.6)
	IslandGenerator._push(props, kind, Transform3D(basis, at), Color(1, 1, 1))


## Up to `count` cottages on level ground around `near`, facing the water.
## Lit ones get glowing windows and a pool of light by the door; an unlit one is
## greyed, long empty.
static func _cottages(sample: Callable, near: Vector2, count: int, rng: RandomNumberGenerator, props: Dictionary,
		lights: Array, out: Dictionary, lit: bool, scale := 1.0) -> void:
	var homes: Array[Vector3] = []
	for attempt in 500:
		if homes.size() >= count:
			break
		var q := near + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 16.0 + attempt * 0.05)
		var s: Vector4 = sample.call(q)
		if s.x < 1.3 or s.z < 0.9:
			continue
		var crowded := false
		for h in homes:
			if Vector2(h.x, h.z).distance_to(q) < COTTAGE_GAP * scale:
				crowded = true
				break
		if crowded:
			continue
		var low := s.x
		var level := true
		for corner: Vector2 in [Vector2(2.3, 2.0), Vector2(-2.3, 2.0), Vector2(2.3, -2.0), Vector2(-2.3, -2.0)]:
			var hc: float = (sample.call(q + corner * scale) as Vector4).x
			low = minf(low, hc)
			if absf(hc - s.x) > 1.1 or hc < 0.9:
				level = false
		if level:
			homes.append(Vector3(q.x, low, q.y))
	for home in homes:
		var to_water := -Vector2(home.x, home.z)
		var basis := Basis(Vector3.UP, atan2(-to_water.x, -to_water.y) + rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * scale)
		var at := Vector3(home.x, home.y - 0.1, home.z)
		if lit:
			IslandGenerator._push(props, &"cottage", Transform3D(basis, at), Color(1, 1, 1))
			IslandGenerator._push(props, &"cottage_glow", Transform3D(basis, at), Color(1, 1, 1))
			lights.append([at + basis * Vector3(0.0, 2.0, -3.0), ProceduralMeshBuilder.WINDOW_GLOW, 1.3, 13.0, 0.05])
		else:
			IslandGenerator._push(props, &"cottage", Transform3D(basis, at), Color(0.78, 0.78, 0.8))
		out["clear"].append(Vector3(home.x, home.z, 5.5 * scale))


## The highest level spot near the middle, for the lighthouse.
static func _summit(sample: Callable, extent: float) -> Vector3:
	var best := Vector3(0.0, -INF, 0.0)
	var reach := extent * 0.5
	var q := Vector2(-reach, -reach)
	while q.y <= reach:
		q.x = -reach
		while q.x <= reach:
			var s: Vector4 = sample.call(q)
			if s.z > 0.85 and s.x > best.y:
				var low := s.x
				for corner: Vector2 in [Vector2(2.3, 2.3), Vector2(-2.3, 2.3), Vector2(2.3, -2.3), Vector2(-2.3, -2.3)]:
					low = minf(low, (sample.call(q + corner) as Vector4).x)
				if s.x - low < 1.2:
					best = Vector3(q.x, low - 0.2, q.y)
			q.x += 2.0
		q.y += 2.0
	if best.y == -INF:
		best = Vector3(0.0, maxf((sample.call(Vector2.ZERO) as Vector4).x - 0.2, 1.0), 0.0)
	return best


## Rows of blossom across the island's level ground, the rows running side-on
## to the way the boat comes in, each tree a little off its mark.
static func _orchard(sample: Callable, extent: float, facing: Vector2, rng: RandomNumberGenerator, props: Dictionary,
		out: Dictionary) -> void:
	var along := Vector2(-facing.y, facing.x)
	var row := -extent
	while row <= extent:
		var t := -extent
		while t <= extent:
			var q := facing * row + along * t + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8))
			var s: Vector4 = sample.call(q)
			if s.x > 1.4 and s.z > 0.88:
				var size := rng.randf_range(0.85, 1.15)
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.1), size))
				var tint := Color(rng.randf_range(0.95, 1.05), rng.randf_range(0.93, 1.03), rng.randf_range(0.95, 1.05))
				IslandGenerator._push(props, &"blossom", Transform3D(basis, Vector3(q.x, s.x - 0.15, q.y)), tint)
			t += 5.5
		row += 7.0
