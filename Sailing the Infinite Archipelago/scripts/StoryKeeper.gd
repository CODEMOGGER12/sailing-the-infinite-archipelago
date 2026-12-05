class_name StoryKeeper
extends Node
## Plays the letter's voyage (see Story) as the boat sails it.
##
## WorldManager adds one. Each frame it looks at the stop being sailed for and
## the boat's place beside it:
##   0  tied up at Saltmarsh Quay, the old man gives you the letter (a card)
##   1  B sounds the horn; near enough Gull Rock, the lamp answers in flashes
##   2  off Blossom Holm a seed pod drifts out to the hull; lifting it aboard
##      puts it in a pot on deck, and G waters it until it flowers
##   3  a rower circles off Wren's Pier; come alongside slowly and Space hails her
##   4  tied up at Farlight Jetty, Wren; give the letter or keep it, then keep
##      sailing or drop anchor for good (the screen dims; back to the title)
## A glass float drifts off the harbour too, for anyone who steers for it.
##
## The HUD asks it for goal() (the compass marker) and hint() (the line under
## the instrument). Cards are StoryPages on a layer of their own; the world
## holds still while one is open.

## Within this of the stop being sailed for, its name comes up.
const APPROACH := 320.0
## Within this of Gull Rock's lamp the keeper hears the horn.
const HORN_REACH := 190.0
## Seconds between blasts of the horn.
const HORN_REST := 2.2
## Within this of Blossom Holm, the seed pod drifts out to meet the boat.
const SEED_REACH := 230.0
## How far ahead of the bow the pod appears, and how fast it drifts in (m/s).
const SEED_AHEAD := 36.0
const SEED_DRIFT := 0.5
## Close enough to lift something out of the water.
const PICK_REACH := 7.5
## Close enough, and slow enough (m/s), to hail the rower.
const HAIL_REACH := 26.0
const HAIL_SPEED := 4.0
## Seconds tied up before someone on the quay speaks (the "Moored" toast goes first).
const CARD_DELAY := 4.4
## The rower's slow circle in the shallows: radius (m) and pace (rad/s).
const ROW_RADIUS := 9.0
const ROW_PACE := 0.11
## Drifting things are drawn larger than life so they read across the water.
const DRIFT_SCALE := 2.4
## Where the pot stands on deck (ship model space): beside the cabin, to starboard,
## where the camera behind the boat can see it; and how much larger than life.
const POT_SPOT := Vector3(0.8, 0.64, 1.0)
const POT_SCALE := 1.5
## Seconds between "it's still damp" and the like, so keys can't stack toasts.
const TOAST_REST := 1.5

var _world: WorldManager
var _ship: ShipController
var _layer: CanvasLayer
var _card: StoryPage
var _material: Material
var _announced := -1
var _tied := 0.0
var _card_shown := false
var _horn: AudioStreamPlayer
var _horn_rest := 0.0
var _answering := false
var _toast_rest := 0.0
var _float: Node3D
var _pod: Node3D
var _rowboat: Node3D
var _row_angle := 0.0
var _pot: Node3D
var _sprout: MeshInstance3D
var _sprout_stage := -1
var _thirst := Story.THIRST_EVERY * 0.5
var _thirst_told := false


func _ready() -> void:
	add_to_group("story_keeper")
	_layer = CanvasLayer.new()
	_layer.layer = 9
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_horn = AudioStreamPlayer.new()
	_horn.stream = _make_horn()
	_horn.volume_db = -4.0
	add_child(_horn)
	_material = ProceduralMeshBuilder.toon_material()


func _process(delta: float) -> void:
	if not _find():
		return
	_horn_rest -= delta
	_toast_rest -= delta
	var stage := Story.stage()
	_keep_float(delta)
	_keep_pot(delta)
	var pier := _world.story_island(3)
	if pier and pier.is_generated:
		_keep_rower(delta, pier)
	if not _ship.controls_enabled or _card:
		return
	if stage >= Story.DONE:
		return
	var island := _world.story_island(stage)
	if island == null or not island.is_generated:
		return
	var here := _ship.global_position
	if _flat(here, island.global_position) < APPROACH and _announced != stage:
		_announced = stage
		_toast(Story.STOPS[stage]["name"], _approach_words(stage))
	match stage:
		0:
			_at_quay(delta, Story.QUAY, _harbour_card)
		2:
			_keep_pod(delta, island, here)
		4:
			_at_quay(delta, Story.JETTY, _last_card)


func _unhandled_input(event: InputEvent) -> void:
	if _ship == null or not _ship.controls_enabled or _card:
		return
	if event.is_action_pressed("horn", false, true):
		_sound_horn()
	elif event.is_action_pressed("water", false, true):
		_water()
	elif event.is_action_pressed("moor", false, true):
		_try_hail()


# =============================================================================
# For the HUD
# =============================================================================

## Where the compass points: {position, name} of what to sail for, or {}.
func goal() -> Dictionary:
	var stage := Story.stage()
	if stage >= Story.DONE or _world == null:
		return {}
	if stage == 2 and is_instance_valid(_pod):
		return {"position": _pod.global_position, "name": "Something drifting"}
	return {"position": Story.position_of(stage, _world.chunk_size), "name": Story.STOPS[stage]["name"]}


## A line for under the instrument when the story has something to say: [text, colour], or [].
func hint() -> Array:
	if not _find() or _card:
		return []
	var here := _ship.global_position
	match Story.stage():
		1:
			var lamp := _lamp()
			if lamp != Vector3.INF and _flat(here, lamp) < HORN_REACH:
				return ["B · sound the horn for the keeper", CozyHUD.AMBER_SOFT]
		2:
			if is_instance_valid(_pod) and _flat(here, _pod.global_position) < 70.0:
				return ["Something's drifting · come alongside it", CozyHUD.AMBER_SOFT]
		3:
			if is_instance_valid(_rowboat):
				var d := _flat(here, _rowboat.global_position)
				if d < HAIL_REACH:
					if absf(_ship.speed) < HAIL_SPEED:
						return ["Space · hail the rower", CozyHUD.AMBER_SOFT]
					return ["Slow down to hail the rower", CozyHUD.MUTED]
				if d < 110.0:
					return ["A rower in the shallows · come alongside", CozyHUD.MUTED]
	if _thirsty():
		return ["The seedling is thirsty · G to water it", CozyHUD.AMBER_SOFT]
	if is_instance_valid(_float) and _flat(here, _float.global_position) < 45.0:
		return ["A glass float · come alongside it", CozyHUD.MUTED]
	return []


# =============================================================================
# The stops
# =============================================================================

func _approach_words(stage: int) -> String:
	match stage:
		0:
			return "Someone is waiting on the quay · moor alongside"
		1:
			return "The keeper never comes down · B sounds the horn"
		2:
			return "An orchard in flower, and something drifting off the shore"
		3:
			return "The address on the letter"
		_:
			return "One lit window · moor at %s" % Story.JETTY


## Opens a stop's card once the boat has been tied up at `berth_name` a moment.
func _at_quay(delta: float, berth_name: String, open_card: Callable) -> void:
	if not _ship.moored:
		_tied = 0.0
		_card_shown = false
		return
	if _card_shown or _world.nearest_berth(_ship.global_position, 6.0).get("name", "") != berth_name:
		return
	_tied += delta
	if _tied >= CARD_DELAY:
		_card_shown = true
		open_card.call()


func _harbour_card() -> void:
	var stop: Dictionary = Story.STOPS[0]
	var page := StoryPage.new(stop["card"], stop["name"], Story.harbour_card(), [], "TAKE THE LETTER")
	_show(page).closed.connect(func() -> void:
		Story.set_stage(1)
		_save()
		_next_stop(1, Story.position_of(0, _world.chunk_size)))


func _last_card() -> void:
	var stop: Dictionary = Story.STOPS[4]
	var page := StoryPage.new(stop["card"], stop["name"], Story.last_card(), [
		[&"give", "Give her the letter", "What you came all this way for"],
		[&"keep", "Keep the letter", "It's been yours a long time now"],
	])
	_show(page).chosen.connect(func(id: StringName) -> void:
		var given := id == &"give"
		Story.set_flag("given", given)
		page.close()
		_after(0.6, _choice_card.bind(given)))


func _choice_card(given: bool) -> void:
	var stop: Dictionary = Story.STOPS[4]
	var bloomed := Story.number("water") >= StoryMeshes.BLOOM
	var lines := Story.given_card(bloomed) if given else Story.kept_card()
	if given and bloomed:
		Story.set_flag("flower_given")
	var page := StoryPage.new(stop["card"], stop["name"], lines, [
		[&"anchor", "Drop anchor for good", "End the voyage here, at Farlight"],
	], "KEEP SAILING")
	var anchored := [false]
	page.chosen.connect(func(_id: StringName) -> void:
		anchored[0] = true
		page.close())
	_show(page).closed.connect(func() -> void:
		Story.set_stage(Story.DONE)
		if anchored[0]:
			Story.set_flag("anchored")
			_save()
			_drop_anchor()
		else:
			_save()
			_toast("The letter's voyage is over",
				("Delivered to Wren" if given else "Still in your pocket") + " · the sea goes on"))


## The ending: the light goes, the last words, then the title screen.
func _drop_anchor() -> void:
	_ship.controls_enabled = false
	var dark := ColorRect.new()
	dark.color = Color(0.05, 0.035, 0.03, 0.0)
	dark.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().call_group("cozy_hud", "set_visible", false)
	var tween := dark.create_tween()
	tween.tween_property(dark, "color:a", 0.82, 4.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		var page := StoryPage.new("AT ANCHOR", Story.STOPS[4]["name"], Story.anchor_words(), [], "TITLE SCREEN")
		_show(page).closed.connect(func() -> void:
			get_tree().paused = false
			_save()
			get_tree().reload_current_scene()))


# -- Gull Rock: the horn and the lamp ----------------------------------------

func _sound_horn() -> void:
	if _horn_rest > 0.0:
		return
	_horn_rest = HORN_REST
	_horn.play()
	if Story.stage() != 1 or _answering:
		return
	var lamp := _lamp()
	if lamp == Vector3.INF:
		return
	var d := _flat(_ship.global_position, lamp)
	if d <= HORN_REACH:
		_answer(_world.story_island(1), lamp)
	elif d <= APPROACH * 1.6:
		_toast("Too far to be heard", "Closer in to Gull Rock, then sound the horn again")


## Gull Rock's lamp in world space, or Vector3.INF while the rock isn't loaded.
func _lamp() -> Vector3:
	var island := _world.story_island(1) if _world else null
	if island == null or not island.is_generated or not island.story_marks.has("lamp"):
		return Vector3.INF
	return island.to_global(island.story_marks["lamp"])


## The keeper's answer: long, short, short, long, from the lamp room.
func _answer(island: IslandGenerator, lamp: Vector3) -> void:
	_answering = true
	var flash := Node3D.new()
	island.add_child(flash)
	flash.global_position = lamp
	var glow := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.3
	sphere.height = 2.6
	sphere.radial_segments = 12
	sphere.rings = 6
	glow.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.9, 0.62)
	glow.material_override = mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.scale = Vector3.ZERO
	flash.add_child(glow)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.5)
	light.omni_range = 70.0
	light.light_energy = 0.0
	flash.add_child(light)
	var tween := flash.create_tween()
	tween.tween_interval(1.4)
	for hold: float in [1.1, 0.32, 0.32, 1.1]:
		tween.tween_property(glow, "scale", Vector3.ONE, 0.08)
		tween.parallel().tween_property(light, "light_energy", 9.0, 0.08)
		tween.tween_interval(hold)
		tween.tween_property(glow, "scale", Vector3.ZERO, 0.12)
		tween.parallel().tween_property(light, "light_energy", 0.0, 0.12)
		tween.tween_interval(0.42)
	tween.tween_callback(func() -> void:
		flash.queue_free()
		_answering = false
		if Story.stage() != 1:
			return
		Story.set_stage(2)
		_save()
		_toast("The keeper answers", "Long, short, short, long. Blossom Holm lies %s" %
			Story.how_far(lamp, Story.position_of(2, _world.chunk_size))))


# -- Blossom Holm: the seed --------------------------------------------------

func _keep_pod(delta: float, island: IslandGenerator, here: Vector3) -> void:
	if Story.flag("seed"):
		return
	if not is_instance_valid(_pod):
		if _flat(here, island.global_position) > SEED_REACH:
			return
		var spot := _water_ahead(here)
		if spot == Vector3.INF:
			return
		_pod = _drifter(StoryMeshes.build_seed_pod_mesh(), island)
		_pod.global_position = spot
		return
	var at := _pod.global_position
	var toward := Vector3(here.x - at.x, 0.0, here.z - at.z)
	if toward.length() > 1.0:
		at += toward.normalized() * SEED_DRIFT * delta
	_float_on(_pod, at)
	if _flat(here, at) < PICK_REACH:
		_pod.queue_free()
		_pod = null
		Story.set_flag("seed")
		Story.set_number("water", 0.0)
		Story.set_stage(3)
		_thirst = Story.THIRST_EVERY * 0.5
		_thirst_told = false
		_save()
		_toast("A seed, tagged \"for W.\"", "It's in a pot on deck now · G waters it when it's dry")
		_next_stop(3, island.global_position)


## Open water a little ahead of the bow, for the pod to come from; or Vector3.INF.
func _water_ahead(here: Vector3) -> Vector3:
	var ahead := -_ship.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, PI]:
		var spot := here + ahead.rotated(Vector3.UP, turn) * SEED_AHEAD
		if _world.terrain_height_at(spot) < -1.5:
			return spot
	return Vector3.INF


func _keep_pot(delta: float) -> void:
	var growing := Story.flag("seed") and not Story.flag("flower_given")
	if not growing:
		if is_instance_valid(_pot):
			_pot.queue_free()
			_pot = null
		return
	if not is_instance_valid(_pot):
		var model := _ship.get_node_or_null("Model") as Node3D
		if model == null:
			return
		_pot = Node3D.new()
		_pot.position = POT_SPOT
		_pot.scale = Vector3.ONE * POT_SCALE
		model.add_child(_pot)
		var pot := MeshInstance3D.new()
		pot.mesh = StoryMeshes.build_pot_mesh()
		pot.material_override = _material
		_pot.add_child(pot)
		_sprout = MeshInstance3D.new()
		_sprout.position = Vector3(0.0, 0.26, 0.0)
		_sprout.material_override = _material
		_pot.add_child(_sprout)
		_sprout_stage = -1
	var stage := int(Story.number("water"))
	if stage != _sprout_stage:
		_sprout_stage = stage
		_sprout.mesh = StoryMeshes.build_seedling_mesh(stage)
	if stage < StoryMeshes.BLOOM and _ship.controls_enabled and not _card:
		_thirst -= delta
		if _thirst <= 0.0 and not _thirst_told:
			_thirst_told = true
			_toast("The seedling is thirsty", "G to water it")


func _thirsty() -> bool:
	return Story.flag("seed") and not Story.flag("flower_given") \
		and Story.number("water") < StoryMeshes.BLOOM and _thirst <= 0.0


func _water() -> void:
	if not Story.flag("seed") or Story.flag("flower_given") or _toast_rest > 0.0:
		return
	_toast_rest = TOAST_REST
	var water := int(Story.number("water"))
	if water >= StoryMeshes.BLOOM:
		_toast("It's in flower", "No more water needed. It's for W.")
		return
	if _thirst > 0.0:
		_toast("The soil's still damp", "Water it again in a while")
		return
	water += 1
	Story.set_number("water", float(water))
	_thirst = Story.THIRST_EVERY
	_thirst_told = false
	_save()
	if water >= StoryMeshes.BLOOM:
		_toast("It's flowered", "A small orange flower. For W., the tag says")
	else:
		_toast("Watered", "It's growing · it'll want water again later")


# -- Wren's Pier: the rower --------------------------------------------------

func _keep_rower(delta: float, island: IslandGenerator) -> void:
	if not island.story_marks.has("rower"):
		return
	if not is_instance_valid(_rowboat):
		_rowboat = MeshInstance3D.new()
		(_rowboat as MeshInstance3D).mesh = StoryMeshes.build_rowboat_mesh()
		(_rowboat as MeshInstance3D).material_override = _material
		island.add_child(_rowboat)
	_row_angle = wrapf(_row_angle + ROW_PACE * delta, 0.0, TAU)
	var centre: Vector2 = island.story_marks["rower"]
	var local := Vector3(centre.x + cos(_row_angle) * ROW_RADIUS, 0.0, centre.y + sin(_row_angle) * ROW_RADIUS)
	var at := island.to_global(local)
	# Rowing round the circle: the bow (-Z) follows the tangent.
	var along := island.global_basis * Vector3(-sin(_row_angle), 0.0, cos(_row_angle))
	_rowboat.global_position = Vector3(at.x, WindManager.wave_height(at) - 0.05, at.z)
	_rowboat.global_rotation = Vector3(0.0, atan2(-along.x, -along.z), 0.0)


func _try_hail() -> void:
	if Story.stage() != 3 or not is_instance_valid(_rowboat) or _ship.moored or not _ship.berth_near.is_empty():
		return
	if _flat(_ship.global_position, _rowboat.global_position) > HAIL_REACH or absf(_ship.speed) >= HAIL_SPEED:
		return
	var stop: Dictionary = Story.STOPS[3]
	var from := _rowboat.global_position
	_show(StoryPage.new(stop["card"], stop["name"], Story.pier_card())).closed.connect(func() -> void:
		Story.set_stage(4)
		_save()
		_next_stop(4, from))


# -- The harbour's glass float -----------------------------------------------

func _keep_float(_delta: float) -> void:
	if Story.has_drift("float"):
		return
	var island := _world.story_island(0)
	if island == null or not island.is_generated or not island.story_marks.has("float"):
		return
	var mark: Vector2 = island.story_marks["float"]
	if not is_instance_valid(_float):
		_float = _drifter(StoryMeshes.build_glass_float_mesh(), island)
	var at := island.to_global(Vector3(mark.x, 0.0, mark.y))
	_float_on(_float, at)
	if _ship.controls_enabled and _flat(_ship.global_position, at) < PICK_REACH:
		_float.queue_free()
		_float = null
		Story.drift().append("float")
		_save()
		_toast("A glass float", "Green glass in a rope net · fished out and stowed below")


# =============================================================================
# Helpers
# =============================================================================

func _find() -> bool:
	if _world == null:
		_world = get_parent() as WorldManager
	if _ship == null:
		_ship = get_tree().get_first_node_in_group("player_ship") as ShipController
	return _world != null and _ship != null


## A thing afloat, parented to an island so it goes when the island does.
func _drifter(mesh: Mesh, island: IslandGenerator) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _material
	mi.scale = Vector3.ONE * DRIFT_SCALE
	island.add_child(mi)
	return mi


## Rides a drifting thing on the swell at `at`, turning slowly.
func _float_on(thing: Node3D, at: Vector3) -> void:
	var t := Time.get_ticks_msec() * 0.001
	thing.global_position = Vector3(at.x, WindManager.wave_height(at) + 0.05, at.z)
	thing.global_rotation = Vector3(sin(t * 1.3) * 0.12, t * 0.25, cos(t * 1.1) * 0.1)


## Says where the next stop lies, once the one before is done.
func _next_stop(stop: int, from: Vector3) -> void:
	_announced = -1
	_after(3.0, func() -> void:
		_toast("Next: %s" % Story.STOPS[stop]["name"],
			"%s · the compass marks the way" % Story.how_far(from, Story.position_of(stop, _world.chunk_size))))


func _show(page: StoryPage) -> StoryPage:
	_card = page
	page.theme = CozyHUD.build_theme()
	page.add_to_group("story_card")
	_layer.add_child(page)
	get_tree().paused = true
	page.open()
	page.closed.connect(func() -> void:
		get_tree().paused = false
		if _card == page:
			_card = null
		get_tree().create_timer(0.8, true).timeout.connect(page.queue_free))
	return page


func _after(seconds: float, call: Callable) -> void:
	get_tree().create_timer(seconds, true).timeout.connect(call)


func _toast(title: String, subtitle: String) -> void:
	get_tree().call_group("cozy_hud", "show_toast", title, subtitle, "discovery")


func _save() -> void:
	if _world:
		_world.save_voyage()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A ship's horn, made on the spot: a low note and its fifth, swelling and dying away.
static func _make_horn() -> AudioStreamWAV:
	var rate := 22050
	var length := 1.9
	var count := int(rate * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var env := minf(t / 0.18, 1.0) * clampf((length - t) / 0.6, 0.0, 1.0)
		var v := sin(TAU * 98.0 * t) * 0.55 + sin(TAU * 196.0 * t) * 0.22 + sin(TAU * 294.0 * t) * 0.1 \
			+ sin(TAU * 147.0 * t) * 0.32
		v = tanh(v * 1.5) * 0.62 * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
