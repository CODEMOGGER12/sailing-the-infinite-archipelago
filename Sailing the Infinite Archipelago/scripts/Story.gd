class_name Story
extends RefCounted
## The letter's voyage: five stops, sailed in order.
##
##   0  The Harbour You Left  (Saltmarsh Harbour) moor at the quay; an old man
##      gives you a letter for his daughter, Wren. A glass float drifts by.
##   1  The Lighthouse        (Gull Rock) the keeper never comes down. Sound the
##      horn and the lamp answers, then holds steady toward the next stop.
##   2  The Orchard           (Blossom Holm) a seed drifts up to the hull, tagged
##      "for W."; it grows in a pot on deck while you keep it watered.
##   3  The Ruined Pier       (Wren's Pier) the address, long empty. Hail the
##      rower in the shallows: she went out to the far light.
##   4  The Last Stop         (Farlight) moor at the jetty and find Wren. Give her
##      the letter or keep it; then keep sailing, or drop anchor for good.
##
## The stops are real islands at fixed spots on a route out from home, the same
## in every voyage (nudged, once, off anything already charted or any big
## island's ground, then saved). The next stop is only known, on the compass and
## the chart, once the one before is done. All of it is saved with the voyage in
## VoyageLog.story; StoryKeeper plays it, StoryPieces builds the set pieces.

## Each stop: name, card heading, chart description, island shape (radius, peak,
## and the plateau its top is levelled to), terrain seed, and how wooded it is
## (1 = like any island, 0 = no trees of its own).
const STOPS := [
	{"name": "Saltmarsh Harbour", "card": "THE HARBOUR YOU LEFT", "about": "A quay, a few lit windows, and someone waiting",
		"radius": 42.0, "peak": 7.0, "plateau": 3.2, "seed": 40117, "trees": 1.0},
	{"name": "Gull Rock", "card": "THE LIGHTHOUSE", "about": "A lighthouse whose keeper never comes down",
		"radius": 26.0, "peak": 11.0, "plateau": 7.5, "seed": 40231, "trees": 0.0},
	{"name": "Blossom Holm", "card": "THE ORCHARD", "about": "An orchard in flower, and no one to pick it",
		"radius": 48.0, "peak": 6.0, "plateau": 3.0, "seed": 40343, "trees": 0.0},
	{"name": "Wren's Pier", "card": "THE RUINED PIER", "about": "The address on the letter. The pier has fallen in",
		"radius": 34.0, "peak": 7.0, "plateau": 3.4, "seed": 40459, "trees": 0.5},
	{"name": "Farlight", "card": "THE LAST STOP", "about": "One small house, and a window that's always lit",
		"radius": 28.0, "peak": 6.0, "plateau": 3.0, "seed": 40567, "trees": 0.7},
]
## Where each stop wants to be, in world metres from home (north is -z): the
## harbour just off the starting berth, then about a kilometre and a half apart.
const TARGETS: Array[Vector2] = [Vector2(130.0, -130.0), Vector2(650.0, -1150.0), Vector2(1900.0, -1550.0),
	Vector2(2750.0, -500.0), Vector2(2250.0, 850.0)]
## Cells searched around a target for one that is free.
const SEARCH := 5
## Stops stand at least this many cells apart (and from home's cell).
const SPACING := 3
const COUNT := 5
## Stage once the letter's voyage is over.
const DONE := COUNT

const QUAY := "Saltmarsh Quay"
const JETTY := "Farlight Jetty"
## Seconds at sea between waterings, and how many waterings bring the flower.
const THIRST_EVERY := 75.0


# =============================================================================
# State (kept in VoyageLog.story)
# =============================================================================

## Which stop the voyage is heading for (0-4), or DONE.
static func stage() -> int:
	return int(VoyageLog.story.get("stage", 0))


static func set_stage(value: int) -> void:
	VoyageLog.story["stage"] = clampi(value, 0, DONE)


static func flag(key: String) -> bool:
	return bool(VoyageLog.story.get(key, false))


static func set_flag(key: String, on := true) -> void:
	VoyageLog.story[key] = on


static func number(key: String) -> float:
	return float(VoyageLog.story.get(key, 0.0))


static func set_number(key: String, value: float) -> void:
	VoyageLog.story[key] = value


## Things the sea has left at the hull, in the order found (ids).
static func drift() -> Array:
	if not VoyageLog.story.has("drift"):
		VoyageLog.story["drift"] = []
	return VoyageLog.story["drift"]


static func has_drift(id: String) -> bool:
	return drift().has(id)


# =============================================================================
# Route
# =============================================================================

## Picks, once per voyage, the cell each stop stands in: the free cell nearest
## its target, clear of charted islands and big islands' ground, and at least
## SPACING cells from the other stops (and from home, but for the harbour).
static func ensure_route(world: WorldManager) -> void:
	var route: Array = VoyageLog.story.get("route", [])
	if route.size() == COUNT:
		return
	route = []
	var taken: Array[Vector2i] = []
	for stop in COUNT:
		var target := TARGETS[stop]
		var home_cell := world.world_to_cell(Vector3(target.x, 0.0, target.y))
		var best := home_cell
		var best_d := INF
		for dz in range(-SEARCH, SEARCH + 1):
			for dx in range(-SEARCH, SEARCH + 1):
				var cell := home_cell + Vector2i(dx, dz)
				var centre := (Vector2(cell) + Vector2.ONE * 0.5) * world.chunk_size
				var d := centre.distance_to(target)
				# The harbour sits just off home; the rest keep their distance from it.
				var home_gap := maxi(absi(cell.x), absi(cell.y))
				var clear_of_home := home_gap > 0 and (stop == 0 or home_gap >= SPACING)
				if d < best_d and clear_of_home and _spaced(cell, taken) and _free(world, cell):
					best_d = d
					best = cell
		taken.append(best)
		route.append([best.x, best.y])
	VoyageLog.story["route"] = route


static func _spaced(cell: Vector2i, taken: Array[Vector2i]) -> bool:
	for other in taken:
		if maxi(absi(cell.x - other.x), absi(cell.y - other.y)) < SPACING:
			return false
	return true


static func _free(world: WorldManager, cell: Vector2i) -> bool:
	if VoyageLog.is_discovered(cell):
		return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var c := cell + Vector2i(dx, dz)
			if world._owner_cell(c) != c:
				return false
			if world.plan_cell_raw(c).get("great", false) or world.plan_cell_raw(c).get("massive", false):
				return false
	return true


static func cell_of(stop: int) -> Vector2i:
	var route: Array = VoyageLog.story.get("route", [])
	if stop < 0 or stop >= route.size():
		return Vector2i(1 << 29, 1 << 29)
	var c: Array = route[stop]
	return Vector2i(int(c[0]), int(c[1]))


## The stop standing in a cell, or -1.
static func stop_at(cell: Vector2i) -> int:
	var route: Array = VoyageLog.story.get("route", [])
	for i in route.size():
		var c: Array = route[i]
		if int(c[0]) == cell.x and int(c[1]) == cell.y:
			return i
	return -1


## The centre of a stop's island, in world space.
static func position_of(stop: int, chunk: float) -> Vector3:
	var cell := cell_of(stop)
	return Vector3((cell.x + 0.5) * chunk, 0.0, (cell.y + 0.5) * chunk)


## A stop's island plan, as WorldManager.plan_cell gives it. `facing` points
## from the island toward where the boat comes from (the stop before, or home).
static func plan(stop: int, chunk: float) -> Dictionary:
	var spec: Dictionary = STOPS[stop]
	var at := position_of(stop, chunk)
	var from := position_of(stop - 1, chunk) if stop > 0 else Vector3.ZERO
	var facing := Vector2(from.x - at.x, from.z - at.z).normalized()
	return {
		"seed": spec["seed"],
		"radius": spec["radius"],
		"peak": spec["peak"],
		"position": at,
		"story": stop,
		"facing": facing,
	}


# =============================================================================
# Words
# =============================================================================

## "1.2 km to the northeast" from one world point to another.
static func how_far(from: Vector3, to: Vector3) -> String:
	var d := Vector2(to.x - from.x, to.z - from.z)
	var bearing := atan2(d.x, -d.y)
	return "%s to the %s" % [GameSettings.format_distance(d.length()),
		WindManager.bearing_to_cardinal(bearing).to_lower()]


static func harbour_card() -> Array[String]:
	return [
		"An old man is waiting at the end of the quay, as if he has been waiting a long time. "
			+ "He presses a letter into your hands. The paper has gone soft from being held.",
		"\"For my daughter,\" he says. \"Wren. She'll be grown now. She hums while she works, and she "
			+ "never wears a coat, whatever the weather. The last I heard, she was at Wren's Pier. "
			+ "I don't know the way, and I can't follow.\"",
		"You can't go ashore. You never could. But you can carry a letter.",
		"\"Ask at Gull Rock,\" he calls as you take it. \"The keeper sees everything from up there.\"",
	]


static func pier_card() -> Array[String]:
	return [
		"The address on the letter. The pier has fallen in, its piles standing in the water like a "
			+ "broken fence, and the house behind it has been dark for years.",
		"A rower is working the shallows. When you hold up the letter, she rests her oars.",
		"\"Wren? She left when the pier went. Took her lamp out to the far rock, where nobody would "
			+ "bother her.\" She nods out across the water. \"Farlight. You'll see her window before you "
			+ "see the island.\"",
	]


static func last_card() -> Array[String]:
	return [
		"A small house with one lit window. At the end of the jetty a woman sits mending a net, "
			+ "humming, her sleeves pushed up. No coat.",
		"She looks at you, then at the letter in your hand, and goes very still.",
	]


static func given_card(bloomed: bool) -> Array[String]:
	var lines: Array[String] = [
		"She reads it twice. The second time she laughs, once, the kind of laugh you hear across water.",
	]
	if bloomed:
		lines.append("You hand her the flower too. She sets it on the jetty beside her, where the lamp can find it.")
	lines.append("\"He never could find the way,\" she says. \"Thank you for finding it for him.\"")
	return lines


static func kept_card() -> Array[String]:
	return [
		"You hold the letter a moment longer. It has been yours for a long time now: every island, "
			+ "every night at anchor, every horizon.",
		"Perhaps it was always for whoever carried it. She smiles as if she understands, and goes back to her net.",
	]


static func anchor_words() -> Array[String]:
	return [
		"So you drop anchor, for good.",
		"The boat rocks. The window stays lit. Somewhere out past the fog the sea goes on, "
			+ "island after island, and you let it.",
	]
