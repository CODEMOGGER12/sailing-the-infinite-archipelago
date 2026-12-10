class_name CozyHUD
extends Control
## Cozy sailing HUD, built entirely in code on top of a generated Theme.
##
## The sea is the screen, so the HUD stays small and low:
##   Bottom left:   the helm, on night-sea glass: a wind instrument (compass card,
##                  close-hauled arcs, wind needle), speed in km/h, point of sail,
##                  wind and heading, a coaching line, and a strip of drawn gauges
##                  (sail hoist, engine telegraph, trim). Hovering it slides up a
##                  drawer with the full sail / trim / engine controls.
##   Top centre:    toast stack (discoveries, wind shifts); slides in with TRANS_BACK
##   Bottom right:  control hints that tuck away into a chip (H toggles)
## While the player drags the camera to look around, the instrument and hints fade
## back so nothing sits in front of the view.
##
## Discrete feedback (hover, press, focus, spawn, state changes) uses Tweens with
## TRANS_SPRING / EASE_OUT (see UiMotion). Values that change every frame (compass
## angles, speed) run on small spring or exponential smoothers instead, since
## restarting a tween each frame would stutter.
##
## The title screen calls hold_intro() and later play_intro() when the voyage
## starts. Other systems announce discoveries with:
##   get_tree().call_group("cozy_hud", "announce_discovery", "Lanternfall Isle", "A quiet cove")

# -- Palette: warm ink panels, cream type, amber and sea-glass accents --------
const INK := Color(0.137, 0.094, 0.078, 0.82)
const INK_SOLID := Color("2a1d18")
const WELL := Color(1.0, 0.92, 0.8, 0.07)
const WELL_HOVER := Color(1.0, 0.92, 0.8, 0.14)
const LINE := Color(1.0, 0.9, 0.76, 0.16)
const CREAM := Color("fbefdc")
const CREAM_DIM := Color(0.984, 0.937, 0.863, 0.72)
const MUTED := Color("cbb398")
const AMBER := Color("f3a65a")
const AMBER_SOFT := Color("f7bf86")
const CORAL := Color("ee7b5e")
const SEA := Color("85ccb9")
const SHADOW := Color(0.08, 0.04, 0.02, 0.32)
# -- Menus are lettered in ink on the sea haze (the fog colour) ---------------
const HAZE := Color(0.98, 0.82, 0.67)
const INK_TEXT := Color(0.165, 0.114, 0.094, 0.92)
const INK_FAINT := Color(0.165, 0.114, 0.094, 0.62)
const EMBER := Color("9c4022")
# -- The helm (the gauge and the controls drawer in play): night-sea glass lettered
#    in bone, with the yacht's own signal colours. Code-flag yellow marks the live
#    setting, the port running light means careful, the starboard light all is well.
const HELM_GLASS := Color(0.047, 0.09, 0.141, 0.9)
const HELM_SOLID := Color("0c1724")
const HELM_FACE := Color(0.016, 0.039, 0.071, 0.62)
const HELM_EDGE := Color(0.93, 0.9, 0.84, 0.16)
const HELM_RULE := Color(0.93, 0.9, 0.84, 0.1)
const HELM_UNLIT := Color(0.93, 0.9, 0.84, 0.12)
const HELM_SHADOW := Color(0.0, 0.02, 0.05, 0.42)
const BONE := Color("eee7d8")
const BONE_DIM := Color(0.933, 0.906, 0.847, 0.66)
const SIGNAL := Color("f2c33a")
const PORT := Color("ec5b42")
const STARBOARD := Color("4fcb8e")
## Roboto Mono (Apache 2.0, licence beside the file) for the measured numbers.
const MONO_FONT_PATH := "res://Sailing the Infinite Archipelago/assets/fonts/RobotoMono-Variable.ttf"
const HELM_RADIUS := 6
## Width of the name column down the left of the drawer.
const HELM_LABEL_COLUMN := 76.0

const FONT_NAMES: PackedStringArray = ["Avenir Next", "Nunito", "Segoe UI", "Helvetica Neue", "Arial"]
## Marcellus (SIL OFL 1.1, licence beside the file): a flared titling face in the
## spirit of engraved chart lettering, bundled so the title reads the same everywhere.
const DISPLAY_FONT_PATH := "res://Sailing the Infinite Archipelago/assets/fonts/Marcellus-Regular.ttf"
const SAIL_SHORT: PackedStringArray = ["Furl", "Reef", "Half", "Full"]
const ENGINE_SHORT: PackedStringArray = ["Astern", "Stop", "Slow", "Half", "Full"]
const CARD_RADIUS := 18
const SCREEN_MARGIN := 24.0
const TOAST_WIDTH := 360.0
const TOAST_GAP := 10.0
const TOAST_HOLD := 3.6
const MAX_TOASTS := 3
const HINT_AUTO_HIDE := 14.0
## How far the HUD fades while the player looks around.
const LOOK_ALPHA := 0.22
## Seconds the drawer stays open after the pointer leaves the instrument.
const DRAWER_LINGER := 0.45

const HINT_ROWS := [
	[["W", "S"], "Sail up / down, back up"],
	[["A", "D"], "Helm"],
	[["Q", "E"], "Trim by hand"],
	[["T"], "Auto-trim"],
	[["R", "F"], "Engine ahead / astern"],
	[["Space"], "Moor / cast off"],
	[["Drag"], "Look around"],
	[["H"], "Hide controls"],
	[["Esc"], "Pause"],
]

var _ship: ShipController
var _dock: VBoxContainer
var _drawer: PanelContainer
var _instrument: PanelContainer
var _dial: WindDial
var _rig: RigStatus
var _wind_label: Label
var _speed_label: Label
var _unit_label: Label
var _pos_label: Label
var _pos_flag: ColorRect
var _pos_box: HBoxContainer
var _heading_label: Label
var _heading_name: Label
var _trim_hint: Label
var _sail_selector: Selector
var _sail_value: Label
var _engine_selector: Selector
var _engine_label: Label
var _trim_meter: TrimMeter
var _trim_selector: Selector
var _trim_value: Label
var _toast_stack: VBoxContainer
var _toast_queue: Array[Dictionary] = []
var _hint_holder: Control
var _hints: PanelContainer
var _hint_chip: PanelContainer
var _hints_open := true
var _hints_touched := false
var _drawer_open := false
var _drawer_linger := 0.0
var _view_alpha := 1.0
var _shown_kmh := 0.0
var _last_point_of_sail := ""
var _intro_held := false
var _intro_played := false


func _ready() -> void:
	add_to_group("cozy_hud")
	GameSettings.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = build_theme()

	_build_dock()
	_build_toast_stack()
	_build_hints()
	_dock.visible = false
	_hint_holder.visible = false
	# On a phone or tablet, buttons on the glass stand in for the keys.
	if GameSettings.touch:
		add_child(TouchControls.new())

	WindManager.wind_shift_started.connect(_on_wind_shift_started)
	WindManager.gust_started.connect(_on_gust_started)
	_connect_ship.call_deferred()
	_auto_intro.call_deferred()


func _process(delta: float) -> void:
	if _ship == null:
		return
	_dial.heading_target = _ship.heading
	_dial.wind_target = WindManager.angle
	_dial.strength = WindManager.strength
	_dial.boom = _ship.boom_angle
	_set_text(_wind_label, "%s from %s" % [WindManager.get_strength_name(), WindManager.get_from_cardinal()])
	_set_text(_heading_label, "%03d" % (roundi(rad_to_deg(_ship.heading)) % 360))
	_set_text(_heading_name, WindManager.bearing_to_cardinal(_ship.heading))

	_shown_kmh = lerpf(_shown_kmh, _ship.get_speed_kmh(), 1.0 - exp(-6.0 * delta))
	_set_text(_speed_label, "%d" % roundi(absf(_shown_kmh)))
	_set_text(_unit_label, "KM/H ASTERN" if _shown_kmh < -0.3 else "KM/H")

	var pos := _ship.point_of_sail
	if pos != _last_point_of_sail:
		_last_point_of_sail = pos
		_pos_label.text = pos.to_upper()
		var pos_colour := _point_of_sail_colour(pos)
		_pos_label.add_theme_color_override("font_color", pos_colour)
		_pos_flag.color = pos_colour
		UiMotion.pulse(_pos_box, 1.1)

	var hint := _trim_hint_for_ship()
	_set_text(_trim_hint, hint[0])
	_trim_hint.add_theme_color_override("font_color", hint[1])
	_trim_meter.target = _ship.trim_efficiency
	_trim_meter.dim = _ship.hoist < 0.05
	var trim_state := _trim_state()
	_set_text(_trim_value, trim_state[0])
	_trim_value.add_theme_color_override("font_color", trim_state[1])
	_rig.trim = _ship.trim_efficiency
	_rig.dim_trim = _ship.hoist < 0.05

	# Step back while the player looks around, so the view is clear.
	var looking := _ship.is_orbiting()
	_view_alpha = lerpf(_view_alpha, LOOK_ALPHA if looking else 1.0, 1.0 - exp(-(9.0 if looking else 4.0) * delta))
	_dock.modulate.a = _view_alpha
	_hint_holder.modulate.a = _view_alpha
	_toast_stack.modulate.a = lerpf(0.35, 1.0, (_view_alpha - LOOK_ALPHA) / (1.0 - LOOK_ALPHA))

	_update_drawer(delta, looking)


func _unhandled_input(event: InputEvent) -> void:
	if not _intro_played:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_H:
		_hints_touched = true
		_set_hints_open(not _hints_open)
		get_viewport().set_input_as_handled()


# =============================================================================
# Public API
# =============================================================================

## kind: what was found, shown before the detail ("New island", "Great island",
## "Massive island", or "Landmark" for a place on a massive island).
func announce_discovery(place_name: String, detail := "", kind := "New island") -> void:
	show_toast(place_name, kind + " · " + detail if not detail.is_empty() else kind, "discovery")


## kind: "discovery" (amber compass star) or "wind" (sea-glass gusts); the drawn
## icon and its accent tell them apart, so there is no label above the title.
func show_toast(title: String, subtitle := "", kind := "discovery") -> void:
	var data := {"title": title, "subtitle": subtitle, "kind": kind}
	if _toast_stack.get_child_count() >= MAX_TOASTS:
		_toast_queue.append(data)
	else:
		_spawn_toast(data)


## Keeps the HUD hidden until play_intro() (the title screen owns the opening).
func hold_intro() -> void:
	_intro_held = true


func intro_played() -> bool:
	return _intro_played


## The top edge of the gauge, in HUD coordinates (TouchControls sit above it).
func instrument_top() -> float:
	return _instrument.get_global_rect().position.y


func play_intro() -> void:
	if _intro_played:
		return
	_intro_played = true
	_play_intro()


# =============================================================================
# Ship and wind events
# =============================================================================

func _connect_ship() -> void:
	_ship = get_tree().get_first_node_in_group("player_ship") as ShipController
	if _ship == null:
		push_warning("CozyHUD: no node in group 'player_ship'; the HUD will stay idle.")
		return
	_ship.sail_level_changed.connect(_on_sail_level_changed)
	_ship.trim_mode_changed.connect(_on_trim_mode_changed)
	_ship.throttle_changed.connect(_on_throttle_changed)
	_on_sail_level_changed(_ship.sail_level, false)
	_on_trim_mode_changed(_ship.auto_trim, false)
	_on_throttle_changed(_ship.throttle_level, false)
	_dial.snap(_ship.heading, WindManager.angle)
	_shown_kmh = _ship.get_speed_kmh()


func _auto_intro() -> void:
	if not _intro_held:
		play_intro()


func _on_sail_level_changed(level: int, animate := true) -> void:
	_sail_selector.select(level, animate)
	_sail_value.text = ShipController.SAIL_LEVEL_NAMES[level]
	_sail_value.add_theme_color_override("font_color", BONE_DIM if level == ShipController.SailLevel.FURLED else SIGNAL)
	_rig.set_sail(level, animate)
	if animate and _drawer_open:
		UiMotion.pulse(_sail_value, 1.1)


func _on_throttle_changed(level: int, animate := true) -> void:
	_engine_selector.select(level, animate)
	_engine_label.text = ShipController.THROTTLE_NAMES[level]
	_engine_label.add_theme_color_override("font_color", engine_colour(level, BONE_DIM))
	_rig.set_throttle(level, animate)
	if animate and _drawer_open:
		UiMotion.pulse(_engine_label, 1.1)


func _on_trim_mode_changed(is_auto: bool, animate := true) -> void:
	_trim_selector.select(0 if is_auto else 1, animate)
	_rig.auto_trim = is_auto
	_rig.queue_redraw()


func _on_wind_shift_started(target_angle: float, target_strength: float) -> void:
	if absf(angle_difference(WindManager.base_angle, target_angle)) < deg_to_rad(30.0):
		return
	var from := WindManager.bearing_to_cardinal(target_angle + PI)
	show_toast("Wind from the %s" % from,
		"%s · your sails will want a fresh trim" % WindManager.strength_name(target_strength), "wind")


func _on_gust_started(_peak: float) -> void:
	_dial.punch()
	UiMotion.pulse(_wind_label, 1.1)


func _point_of_sail_colour(pos: String) -> Color:
	match pos:
		"In irons":
			return PORT
		"Close-hauled", "Close reach":
			return SIGNAL
		"Beam reach", "Broad reach":
			return STARBOARD
	return BONE


## The engine order's colour: astern is careful, stop is neutral, ahead is live.
static func engine_colour(level: int, stopped: Color) -> Color:
	if level == ShipController.Throttle.ASTERN:
		return PORT
	if level == ShipController.Throttle.STOP:
		return stopped
	return SIGNAL


## Trim quality: port red when the sail flogs or stalls, signal yellow when close,
## starboard green when it draws.
static func trim_colour(quality: float) -> Color:
	return PORT.lerp(SIGNAL, smoothstep(0.35, 0.7, quality)).lerp(STARBOARD, smoothstep(0.75, 0.95, quality))


## [word, colour] for how the sail is drawing, under TRIM in the drawer.
func _trim_state() -> Array:
	if _ship.hoist < 0.05:
		return ["Sails down", BONE_DIM]
	var quality := _ship.trim_efficiency
	if quality >= 0.85:
		return ["Drawing", STARBOARD]
	var word := "Luffing" if _ship.sheet_angle > _ship.ideal_sheet_angle else "Too tight"
	return [word, trim_colour(quality)]


## [text, colour] for the line under the speed readout.
## The keyboard's wording, or the touch buttons' on a phone.
static func _say(keys: String, touch: String) -> String:
	return touch if GameSettings.touch else keys


func _trim_hint_for_ship() -> Array:
	var motoring := _ship.engine_rpm > 0.05
	if _ship.moored:
		return [_say("Moored · Space or W to cast off", "Moored · tap Cast off, or hoist sail"), STARBOARD]
	if not _ship.berth_near.is_empty():
		if _ship.can_moor():
			return [_say("Space · moor at %s", "Tap Moor to tie up at %s") % _ship.berth_near["name"], SIGNAL]
		return ["Slow down to moor at %s" % _ship.berth_near["name"], BONE_DIM]
	if _ship.speed < -0.3:
		return [_say("Going astern · W stops, A / D swing the stern", "Going astern · sail up stops, steer swings the stern"), PORT]
	if _ship.sail_level == ShipController.SailLevel.FURLED:
		if motoring:
			return [_say("Motoring · W to hoist sail", "Motoring · sail up to hoist"), BONE_DIM]
		return [_say("Sails furled · W to hoist, S to back up", "Sails furled · sail up to hoist, down to back up"), BONE_DIM]
	if _ship.point_of_sail == "In irons":
		if motoring:
			return ["Motoring into the wind", BONE_DIM]
		return [_say("Head to wind · bear away, or R for engine", "Head to wind · bear away, or engine +"), PORT]
	if _ship.auto_trim:
		return ["Sails auto-trimmed", BONE_DIM]
	var over := _ship.sheet_angle - _ship.ideal_sheet_angle
	if over > deg_to_rad(8.0):
		return ["Sails luffing · haul in with Q", SIGNAL]
	if over < deg_to_rad(-10.0):
		return ["Over-trimmed · ease out with E", SIGNAL]
	return ["Drawing beautifully", STARBOARD]


# =============================================================================
# Layout
# =============================================================================

func _build_dock() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "Dock"
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.add_theme_constant_override("separation", 8)
	add_child(_dock)

	_drawer = _build_drawer()
	_drawer.visible = false
	_dock.add_child(_drawer)
	_instrument = _build_instrument()
	_instrument.modulate.a = 0.0   # revealed by the intro
	_dock.add_child(_instrument)

	_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(SCREEN_MARGIN))
	_dock.grow_horizontal = Control.GROW_DIRECTION_END
	_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN


## The always-visible gauge: the compass on the left; speed, wind, heading, the
## coaching line and the rig strip on the right.
func _build_instrument() -> PanelContainer:
	var card := _helm_card(Vector4(14, 14, 18, 14))
	var row := make_hbox(18)
	card.add_child(row)

	_dial = WindDial.new()
	_dial.custom_minimum_size = Vector2(132.0, 132.0)
	_dial.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_dial)

	var col := make_vbox(0)
	col.custom_minimum_size.x = 280.0
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)

	# Speed in measured figures; the point of sail flies its flag on the right.
	var readout := make_hbox(8)
	_speed_label = make_label("0", &"HelmNumeral")
	readout.add_child(_speed_label)
	_unit_label = make_label("KM/H", &"HelmLabel")
	readout.add_child(_on_baseline(_unit_label, 11))
	readout.add_child(make_spacer())
	_pos_box = make_hbox(7)
	_pos_flag = ColorRect.new()
	_pos_flag.custom_minimum_size = Vector2(8.0, 8.0)
	_pos_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pos_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pos_box.add_child(_pos_flag)
	_pos_label = make_label("BEAM REACH", &"HelmTag")
	_pos_box.add_child(_pos_label)
	readout.add_child(_on_baseline(_pos_box, 12))
	col.add_child(readout)

	col.add_child(make_gap(6))
	col.add_child(_rule())
	col.add_child(make_gap(8))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	grid.add_child(_row_name("WIND"))
	_wind_label = make_label("Fresh breeze from West", &"HelmValue")
	grid.add_child(_wind_label)
	grid.add_child(_row_name("HDG"))
	var heading := make_hbox(0)
	_heading_label = make_label("000", &"HelmMono")
	heading.add_child(_heading_label)
	# The degree sign from the text face: the mono one carries a full cell of air.
	heading.add_child(make_label("°", &"HelmValue"))
	heading.add_child(make_gap(10))
	_heading_name = make_label("North", &"HelmNote")
	heading.add_child(_heading_name)
	grid.add_child(heading)
	col.add_child(grid)

	col.add_child(make_gap(7))
	_trim_hint = make_label("Sails auto-trimmed", &"HelmValue")
	col.add_child(_trim_hint)
	col.add_child(make_gap(12))
	_rig = RigStatus.new()
	col.add_child(_rig)
	return card


## Full controls; slides up above the gauge while the pointer is over it. Each row
## names its control down the left, with the setting underneath in its colour.
func _build_drawer() -> PanelContainer:
	var card := _helm_card(Vector4(16, 6, 16, 6))
	var col := make_vbox(0)
	card.add_child(col)

	_sail_selector = Selector.new(SAIL_SHORT, [BONE, SIGNAL, SIGNAL, SIGNAL])
	for i in SAIL_SHORT.size():
		_sail_selector.buttons[i].tooltip_text = "%s  (W / S)" % ShipController.SAIL_LEVEL_NAMES[i]
	_sail_selector.chosen.connect(_on_sail_button_pressed)
	_sail_value = make_label("Furled", &"HelmValueSmall")
	col.add_child(_helm_row("SAIL", _sail_value, _sail_selector))
	col.add_child(_rule())

	var trim := make_hbox(12)
	_trim_meter = TrimMeter.new()
	_trim_meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trim_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trim.add_child(_trim_meter)
	_trim_selector = Selector.new(["Auto", "Hand"], [STARBOARD, SIGNAL])
	_trim_selector.custom_minimum_size.x = 116.0
	_trim_selector.buttons[0].tooltip_text = "Auto-trim the sheet  (T)"
	_trim_selector.buttons[1].tooltip_text = "Trim by hand  (Q / E)"
	_trim_selector.chosen.connect(func(index: int) -> void:
		if _ship:
			_ship.set_auto_trim(index == 0))
	trim.add_child(_trim_selector)
	_trim_value = make_label("Drawing", &"HelmValueSmall")
	col.add_child(_helm_row("TRIM", _trim_value, trim))
	col.add_child(_rule())

	_engine_selector = Selector.new(ENGINE_SHORT, [PORT, BONE, SIGNAL, SIGNAL, SIGNAL])
	for i in ENGINE_SHORT.size():
		_engine_selector.buttons[i].tooltip_text = "%s  (R / F)" % ShipController.THROTTLE_NAMES[i]
	_engine_selector.chosen.connect(_on_engine_button_pressed)
	_engine_label = make_label("Stop", &"HelmValueSmall")
	col.add_child(_helm_row("ENGINE", _engine_label, _engine_selector))
	return card


## One drawer row: the control's name and its current setting, then the control.
func _helm_row(title: String, value: Label, control: Control) -> Control:
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	var row := make_hbox(14)
	pad.add_child(row)
	var names := make_vbox(2)
	names.custom_minimum_size.x = HELM_LABEL_COLUMN
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_child(make_label(title, &"HelmLabel"))
	names.add_child(value)
	row.add_child(names)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return pad


func _row_name(text: String) -> Label:
	var label := make_label(text, &"HelmLabel")
	label.custom_minimum_size.x = 34.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	return label


## A hairline across the helm, between groups.
func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color = HELM_RULE
	line.custom_minimum_size.y = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Sits a small label on the big numeral's baseline rather than its descender.
func _on_baseline(control: Control, lift: int) -> MarginContainer:
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_bottom", lift)
	pad.size_flags_vertical = Control.SIZE_SHRINK_END
	pad.add_child(control)
	return pad


func _on_engine_button_pressed(level: int) -> void:
	if _ship:
		_ship.set_throttle(level)


func _on_sail_button_pressed(level: int) -> void:
	if _ship:
		_ship.set_sail_level(level)


func _update_drawer(delta: float, looking: bool) -> void:
	# The touch buttons do the drawer's job on a phone; a tap there would only fight them.
	if not _intro_played or GameSettings.touch:
		return
	var mouse := get_global_mouse_position()
	var over := _instrument.get_global_rect().has_point(mouse) \
		or (_drawer.visible and _drawer.get_global_rect().grow(10.0).has_point(mouse))
	if over and not looking:
		_drawer_linger = DRAWER_LINGER
	else:
		_drawer_linger -= delta
	var want := _drawer_linger > 0.0
	if want != _drawer_open:
		_set_drawer_open(want)


func _set_drawer_open(open: bool) -> void:
	_drawer_open = open
	_drawer.pivot_offset = Vector2(0.0, _drawer.size.y)
	if open:
		_drawer.scale = Vector2(0.94, 0.94)
		UiMotion.fade(_drawer, true, 0.2)
		UiMotion.spring(_drawer, ^"scale", Vector2.ONE, 0.7)
	else:
		UiMotion.fade(_drawer, false, 0.16)
		UiMotion.spring(_drawer, ^"scale", Vector2(0.96, 0.96), 0.4)


func _build_toast_stack() -> void:
	_toast_stack = VBoxContainer.new()
	_toast_stack.name = "Toasts"
	_toast_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_stack.add_theme_constant_override("separation", 0)
	add_child(_toast_stack)
	_toast_stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, int(SCREEN_MARGIN))
	_toast_stack.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _build_hints() -> void:
	_hint_holder = Control.new()
	_hint_holder.name = "Hints"
	_hint_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_holder)
	_hint_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hints = PanelContainer.new()
	_hints.theme_type_variation = &"HintPanel"
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints.add_child(build_controls_list(6))

	_hint_chip = PanelContainer.new()
	_hint_chip.theme_type_variation = &"HintPanel"
	_hint_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chip_row := make_hbox(6)
	for pair: Array in [["H", "Controls"], ["Esc", "Pause"]]:
		chip_row.add_child(make_keycap(pair[0]))
		var chip_text := make_label(pair[1], &"Caption")
		chip_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip_row.add_child(chip_text)
		chip_row.add_child(make_gap(4))
	_hint_chip.add_child(chip_row)
	_hint_chip.visible = false

	for panel: PanelContainer in [_hints, _hint_chip]:
		_hint_holder.add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(SCREEN_MARGIN))
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.resized.connect(func() -> void: panel.pivot_offset = panel.size)


## Key caps and labels for every control; shared with the pause menu.
static func build_controls_list(separation := 7) -> VBoxContainer:
	var col := make_vbox(separation)
	for entry: Array in HINT_ROWS:
		var row := make_hbox(5)
		for key: String in entry[0]:
			row.add_child(make_keycap(key))
		var text := make_label(entry[1], &"Caption")
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(make_gap(4))
		row.add_child(text)
		col.add_child(row)
	return col


func _set_hints_open(open: bool) -> void:
	_hints_open = open
	var show_panel := _hints if open else _hint_chip
	var hide_panel := _hint_chip if open else _hints
	var out := hide_panel.create_tween().set_parallel()
	out.tween_property(hide_panel, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE)
	out.tween_property(hide_panel, "scale", Vector2(0.9, 0.9), 0.18).set_trans(Tween.TRANS_SINE)
	out.chain().tween_callback(func() -> void: hide_panel.visible = false)

	show_panel.visible = true
	show_panel.modulate.a = 0.0
	show_panel.scale = Vector2(0.86, 0.86)
	var tw := show_panel.create_tween().set_parallel()
	tw.tween_property(show_panel, "modulate:a", 1.0, 0.25).set_delay(0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_property(show_panel, "scale", Vector2.ONE, 0.75).set_delay(0.12) \
		.set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)


func _play_intro() -> void:
	_dock.visible = true
	_hint_holder.visible = not GameSettings.touch
	await get_tree().process_frame
	var rest_y := _dock.position.y
	_dock.position.y = rest_y + 40.0
	var slide := _dock.create_tween()
	slide.tween_property(_dock, "position:y", rest_y, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_instrument.pivot_offset = _instrument.size * 0.5
	_instrument.scale = Vector2(0.86, 0.86)
	var tw := _instrument.create_tween().set_parallel()
	tw.tween_property(_instrument, "modulate:a", 1.0, 0.35).set_delay(0.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_instrument, "scale", Vector2.ONE, 0.9).set_delay(0.1) \
		.set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)
	_hints.modulate.a = 0.0
	_hints.create_tween().tween_property(_hints, "modulate:a", 1.0, 0.6).set_delay(0.5)
	get_tree().create_timer(HINT_AUTO_HIDE).timeout.connect(func() -> void:
		if _hints_open and not _hints_touched:
			_set_hints_open(false))

	await get_tree().create_timer(0.9).timeout
	if VoyageLog.time_at_sea > 1.0:
		var found := VoyageLog.discoveries.size()
		show_toast("Back at sea", "%s sailed · %d %s on your chart" % [GameSettings.format_distance(VoyageLog.distance_sailed),
			found, "island" if found == 1 else "islands"])
	else:
		show_toast("A new voyage", "Follow the wind. Every horizon hides an island.")


# =============================================================================
# Toasts
# =============================================================================

func _spawn_toast(data: Dictionary) -> void:
	var kind: String = data["kind"]
	var accent := SEA if kind == "wind" else AMBER

	var toast := PanelContainer.new()
	toast.theme_type_variation = &"ToastPanel"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outer := make_vbox(0)
	toast.add_child(outer)
	var row := make_hbox(14)
	var icon := ToastIcon.new()
	icon.kind = kind
	icon.accent = accent
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := make_vbox(2)
	text.add_child(make_label(data["title"], &"ToastTitle"))
	if not String(data["subtitle"]).is_empty():
		text.add_child(make_label(data["subtitle"], &"Caption"))
	row.add_child(text)
	outer.add_child(row)
	outer.add_child(make_gap(12))
	var timer_line := ColorRect.new()
	timer_line.color = Color(accent, 0.55)
	timer_line.custom_minimum_size.y = 2.0
	timer_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(timer_line)

	# The slot lives in the VBox and animates its height; the toast inside it is free
	# to slide, so neighbours glide out of the way instead of jumping.
	var slot := Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(toast)
	_toast_stack.add_child(slot)
	var min_size := toast.get_combined_minimum_size()
	var toast_size := Vector2(maxf(TOAST_WIDTH, min_size.x), min_size.y)
	slot.custom_minimum_size = Vector2(toast_size.x, 0.0)
	toast.size = toast_size
	toast.pivot_offset = toast_size * 0.5
	toast.position = Vector2(0.0, -32.0)
	toast.modulate.a = 0.0
	toast.scale = Vector2(0.92, 0.92)

	var tw := toast.create_tween()
	tw.tween_property(slot, "custom_minimum_size:y", toast_size.y + TOAST_GAP, 0.4) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(toast, "position:y", 0.0, 0.65) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(toast, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(toast, "scale", Vector2.ONE, 0.85) \
		.set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)
	# The thin line drains while the toast holds, so the player can see it is about to go.
	tw.parallel().tween_property(timer_line, "scale:x", 0.0, TOAST_HOLD + 0.65).from(1.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(toast, "position:y", -14.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(slot, "custom_minimum_size:y", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(slot.queue_free)
	tw.tween_callback(_drain_toast_queue)


func _drain_toast_queue() -> void:
	if not _toast_queue.is_empty():
		_spawn_toast(_toast_queue.pop_front())


# =============================================================================
# Small builders (static: the title and pause screens use them too)
# =============================================================================

## A helm panel: night-sea glass whose hairline warms to signal yellow on hover.
func _helm_card(margins: Vector4) -> HelmCard:
	var card := HelmCard.new()
	var style := (theme.get_stylebox(&"panel", &"HelmCard") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.content_margin_left = margins.x
	style.content_margin_top = margins.y
	style.content_margin_right = margins.z
	style.content_margin_bottom = margins.w
	card.add_theme_stylebox_override(&"panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_entered.connect(func() -> void: UiMotion.spring(style, ^"border_color", Color(SIGNAL, 0.38), 0.5, card))
	card.mouse_exited.connect(func() -> void: UiMotion.spring(style, ^"border_color", HELM_EDGE, 0.5, card))
	return card


static func make_keycap(key: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.theme_type_variation = &"KeyCap"
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := make_label(key, &"KeyCapLabel")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size.x = 24.0
	cap.add_child(text)
	return cap


static func make_label(text: String, variation := &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func make_vbox(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func make_hbox(separation: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box


static func make_spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func make_gap(px: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


# =============================================================================
# Theme
# =============================================================================

static func build_theme() -> Theme:
	var t := Theme.new()
	var regular := _system_font(500)
	var strong := _system_font(600)
	var heavy := _system_font(700)
	var tracked := FontVariation.new()
	tracked.base_font = strong
	tracked.spacing_glyph = 2
	var numerals := FontVariation.new()
	numerals.base_font = heavy
	numerals.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}

	t.default_font = regular
	t.default_font_size = 15

	t.set_color(&"font_color", &"Label", CREAM)
	_variation(t, &"Eyebrow", &"Label", tracked, 11, MUTED)
	_variation(t, &"Caption", &"Label", regular, 13, MUTED)
	_variation(t, &"Body", &"Label", regular, 14, CREAM)
	_variation(t, &"Numeral", &"Label", numerals, 40, CREAM)
	_variation(t, &"Unit", &"Label", strong, 14, MUTED)
	_variation(t, &"ToastTitle", &"Label", heavy, 20, CREAM)
	_variation(t, &"KeyCapLabel", &"Label", strong, 11, CREAM)
	# Touch controls: captions over open water carry an ink outline to stay readable.
	_variation(t, &"TouchCaption", &"Label", tracked, 12, CREAM)
	t.set_constant(&"outline_size", &"TouchCaption", 6)
	t.set_color(&"font_outline_color", &"TouchCaption", Color(INK_SOLID, 0.75))
	_variation(t, &"TouchPill", &"Label", tracked, 15, AMBER_SOFT)

	t.set_stylebox(&"panel", &"PanelContainer", _flat(INK, CARD_RADIUS, Vector4(18, 16, 18, 16), LINE, 14))

	t.set_type_variation(&"ToastPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"ToastPanel", _flat(Color(INK, 0.9), 16, Vector4(16, 14, 22, 12), LINE, 20))

	t.set_type_variation(&"HintPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"HintPanel", _flat(Color(INK, 0.62), 14, Vector4(12, 10, 14, 10), Color(LINE, 0.1), 0))

	t.set_type_variation(&"KeyCap", &"PanelContainer")
	var cap := _flat(WELL_HOVER, 6, Vector4(6, 2, 6, 3), LINE, 0)
	cap.border_width_bottom = 2
	t.set_stylebox(&"panel", &"KeyCap", cap)

	# Buttons: quiet wells that fill with amber when selected.
	var normal := _flat(WELL, 10, Vector4(10, 7, 10, 7), Color(LINE, 0.1), 0)
	var hover := _flat(WELL_HOVER, 10, Vector4(10, 7, 10, 7), LINE, 0)
	var pressed := _flat(AMBER, 10, Vector4(10, 7, 10, 7), AMBER_SOFT, 0)
	var hover_pressed := _flat(AMBER_SOFT, 10, Vector4(10, 7, 10, 7), AMBER_SOFT, 0)
	var focus := _flat(Color(0, 0, 0, 0), 11, Vector4.ZERO, AMBER, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	t.set_stylebox(&"normal", &"Button", normal)
	t.set_stylebox(&"hover", &"Button", hover)
	t.set_stylebox(&"pressed", &"Button", pressed)
	t.set_stylebox(&"hover_pressed", &"Button", hover_pressed)
	t.set_stylebox(&"disabled", &"Button", normal)
	t.set_stylebox(&"focus", &"Button", focus)
	t.set_font(&"font", &"Button", strong)
	t.set_font_size(&"font_size", &"Button", 13)
	t.set_color(&"font_color", &"Button", CREAM_DIM)
	t.set_color(&"font_hover_color", &"Button", CREAM)
	t.set_color(&"font_focus_color", &"Button", CREAM)
	t.set_color(&"font_pressed_color", &"Button", INK_SOLID)
	t.set_color(&"font_hover_pressed_color", &"Button", INK_SOLID)

	# Pill: small rounded toggle (AUTO / HAND, On / Off).
	t.set_type_variation(&"Pill", &"Button")
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var sb := (t.get_stylebox(state, &"Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
		sb.set_corner_radius_all(99)
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		if state == &"pressed" or state == &"hover_pressed":
			sb.bg_color = Color(SEA, 0.9 if state == &"pressed" else 1.0)
			sb.border_color = SEA
		t.set_stylebox(state, &"Pill", sb)
	var pill_focus := focus.duplicate() as StyleBoxFlat
	pill_focus.set_corner_radius_all(99)
	t.set_stylebox(&"focus", &"Pill", pill_focus)
	t.set_font(&"font", &"Pill", tracked)
	t.set_font_size(&"font_size", &"Pill", 10)

	# Segment: a tighter button for five-way rows (the engine telegraph).
	t.set_type_variation(&"Segment", &"Button")
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		var sb := (t.get_stylebox(state, &"Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
		if state != &"focus":
			sb.content_margin_left = 4
			sb.content_margin_right = 4
		t.set_stylebox(state, &"Segment", sb)
	t.set_font_size(&"font_size", &"Segment", 12)

	# Sliders (settings): a cream well that fills amber, with a round grabber.
	var track := _flat(WELL_HOVER, 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0)
	var fill := _flat(AMBER, 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0)
	var fill_hover := _flat(AMBER_SOFT, 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0)
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", fill)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", fill_hover)
	t.set_icon(&"grabber", &"HSlider", _disc_texture(9, CREAM, AMBER))
	t.set_icon(&"grabber_highlight", &"HSlider", _disc_texture(10, CREAM, AMBER_SOFT))
	t.set_icon(&"grabber_disabled", &"HSlider", _disc_texture(9, MUTED, MUTED))
	t.set_icon(&"tick", &"HSlider", ImageTexture.new())
	var slider_focus := focus.duplicate() as StyleBoxFlat
	slider_focus.set_corner_radius_all(6)
	slider_focus.set_expand_margin_all(6)
	t.set_stylebox(&"focus", &"HSlider", slider_focus)

	t.set_stylebox(&"panel", &"TooltipPanel", _flat(Color(INK_SOLID, 0.96), 8, Vector4(10, 6, 10, 6), LINE, 8))
	t.set_color(&"font_color", &"TooltipLabel", CREAM)
	t.set_font_size(&"font_size", &"TooltipLabel", 12)

	_add_helm_styles(t, regular, strong)
	_add_menu_styles(t, strong, numerals)
	return t


## The helm (gauge and drawer) has type styles of its own, so the menus keep theirs.
static func _add_helm_styles(t: Theme, regular: Font, strong: Font) -> void:
	var weight := TextServerManager.get_primary_interface().name_to_tag("wght")
	var mono_file := load(MONO_FONT_PATH) as FontFile
	var mono := FontVariation.new()
	mono.base_font = mono_file
	mono.variation_opentype = {weight: 500}
	var mono_text := FontVariation.new()
	mono_text.base_font = mono_file
	mono_text.variation_opentype = {weight: 450}
	var caps := FontVariation.new()
	caps.base_font = strong
	caps.spacing_glyph = 2

	_variation(t, &"HelmLabel", &"Label", caps, 10, BONE_DIM)
	_variation(t, &"HelmTag", &"Label", caps, 11, BONE)
	_variation(t, &"HelmValue", &"Label", regular, 13, BONE)
	_variation(t, &"HelmValueSmall", &"Label", strong, 12, BONE)
	_variation(t, &"HelmNote", &"Label", regular, 13, BONE_DIM)
	_variation(t, &"HelmNumeral", &"Label", mono, 46, BONE)
	_variation(t, &"HelmMono", &"Label", mono_text, 13, BONE)
	# The numeral's line box is tall; pull the next row up under it.
	t.set_constant(&"line_spacing", &"HelmNumeral", -8)

	t.set_type_variation(&"HelmCard", &"PanelContainer")
	var card := _flat(HELM_GLASS, HELM_RADIUS, Vector4(14, 14, 16, 14), HELM_EDGE, 0)
	card.shadow_color = HELM_SHADOW
	card.shadow_size = 18
	card.shadow_offset = Vector2(0, 7)
	t.set_stylebox(&"panel", &"HelmCard", card)

	# Choices in a Selector: bare type; the sliding block behind them shows the choice.
	t.set_type_variation(&"HelmSegment", &"Button")
	var bare := StyleBoxEmpty.new()
	bare.content_margin_left = 8
	bare.content_margin_right = 8
	bare.content_margin_top = 6
	bare.content_margin_bottom = 6
	var wash := _flat(Color(BONE, 0.07), 3, Vector4(8, 6, 8, 6), Color(0, 0, 0, 0), 0)
	for state: StringName in [&"normal", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		t.set_stylebox(state, &"HelmSegment", bare)
	t.set_stylebox(&"hover", &"HelmSegment", wash)
	t.set_font(&"font", &"HelmSegment", strong)
	t.set_font_size(&"font_size", &"HelmSegment", 12)
	t.set_color(&"font_color", &"HelmSegment", BONE_DIM)
	t.set_color(&"font_hover_color", &"HelmSegment", BONE)
	t.set_color(&"font_focus_color", &"HelmSegment", BONE)
	t.set_color(&"font_pressed_color", &"HelmSegment", HELM_SOLID)
	t.set_color(&"font_hover_pressed_color", &"HelmSegment", HELM_SOLID)


## Title and pause screens: ink lettering straight onto the sea haze, no panels.
static func _add_menu_styles(t: Theme, strong: Font, numerals: Font) -> void:
	var display := load(DISPLAY_FONT_PATH) as FontFile
	# Anything outside Marcellus' Latin set falls through to the UI face.
	display.fallbacks = [strong]
	var display_tracked := FontVariation.new()
	display_tracked.base_font = display
	display_tracked.spacing_glyph = 2
	var lead := FontVariation.new()
	lead.base_font = display
	lead.spacing_glyph = 9
	var item := FontVariation.new()
	item.base_font = strong
	item.spacing_glyph = 3

	_variation(t, &"DisplayTitle", &"Label", display_tracked, 60, INK_TEXT)
	_variation(t, &"DisplayLead", &"Label", lead, 18, INK_FAINT)
	_variation(t, &"MenuLine", &"Label", _system_font(500), 15, INK_FAINT)
	_variation(t, &"MenuFoot", &"Label", _system_font(500), 13, Color(INK_TEXT, 0.6))

	t.set_type_variation(&"MenuKey", &"PanelContainer")
	var key_cap := _flat(Color(HAZE, 0.35), 5, Vector4(6, 1, 6, 2), Color(INK_TEXT, 0.4), 0)
	key_cap.border_width_bottom = 2
	t.set_stylebox(&"panel", &"MenuKey", key_cap)
	_variation(t, &"MenuKeyLabel", &"Label", strong, 11, Color(INK_TEXT, 0.75))
	t.set_type_variation(&"MenuFootPanel", &"PanelContainer")
	t.set_stylebox(&"panel", &"MenuFootPanel", _flat(Color(HAZE, 0.62), 99, Vector4(16, 6, 18, 6), Color(0, 0, 0, 0), 0))


	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 12
	empty.content_margin_right = 12
	empty.content_margin_top = HorizonMenu.LABEL_TOP
	empty.content_margin_bottom = 6
	for variation: StringName in [&"HorizonItem", &"HorizonPrimary"]:
		t.set_type_variation(variation, &"Button")
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			t.set_stylebox(state, variation, empty)
		t.set_font(&"font", variation, item)
		t.set_color(&"font_color", variation, INK_FAINT)
		for state: StringName in [&"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
			t.set_color(state, variation, EMBER)
		# Set back (not gone) while a card is open over the menu.
		t.set_color(&"font_disabled_color", variation, Color(INK_TEXT, 0.34))
	t.set_font_size(&"font_size", &"HorizonItem", 13)
	t.set_font_size(&"font_size", &"HorizonPrimary", 16)
	t.set_color(&"font_color", &"HorizonPrimary", INK_TEXT)

	# Full-screen pages (settings, controls): the same ink on a denser sheet of haze.
	var page_title := FontVariation.new()
	page_title.base_font = display
	page_title.spacing_glyph = 5
	_variation(t, &"PageTitle", &"Label", page_title, 40, INK_TEXT)
	_variation(t, &"PageRow", &"Label", _system_font(500), 16, INK_TEXT)
	_variation(t, &"PageNote", &"Label", _system_font(500), 13, INK_FAINT)
	_variation(t, &"PageValue", &"Label", numerals, 15, EMBER)
	_variation(t, &"PageValueOff", &"Label", numerals, 15, INK_FAINT)
	_variation(t, &"PageGroup", &"Label", item, 11, INK_FAINT)
	t.set_type_variation(&"PageKey", &"PanelContainer")
	var page_cap := _flat(Color(1.0, 0.96, 0.9, 0.45), 6, Vector4(9, 3, 9, 4), Color(INK_TEXT, 0.42), 0)
	page_cap.border_width_bottom = 2
	t.set_stylebox(&"panel", &"PageKey", page_cap)
	_variation(t, &"PageKeyLabel", &"Label", strong, 13, INK_TEXT)

	# Page sliders: an inked groove that fills ember, with a cream bead.
	t.set_type_variation(&"PageSlider", &"HSlider")
	t.set_stylebox(&"slider", &"PageSlider", _flat(Color(INK_TEXT, 0.13), 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0))
	t.set_stylebox(&"grabber_area", &"PageSlider", _flat(EMBER, 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0))
	t.set_stylebox(&"grabber_area_highlight", &"PageSlider", _flat(EMBER.lightened(0.12), 3, Vector4(0, 3, 0, 3), Color(0, 0, 0, 0), 0))
	t.set_icon(&"grabber", &"PageSlider", _disc_texture(10, CREAM, EMBER))
	t.set_icon(&"grabber_highlight", &"PageSlider", _disc_texture(11, CREAM, EMBER.lightened(0.12)))
	t.set_icon(&"grabber_disabled", &"PageSlider", _disc_texture(10, HAZE, INK_FAINT))
	t.set_icon(&"tick", &"PageSlider", ImageTexture.new())
	var page_focus := _flat(Color(0, 0, 0, 0), 8, Vector4.ZERO, EMBER, 0)
	page_focus.draw_center = false
	page_focus.set_border_width_all(2)
	page_focus.set_expand_margin_all(8)
	t.set_stylebox(&"focus", &"PageSlider", page_focus)

	# Page scroll bars: a slim inked grabber on no track at all.
	var bar := StyleBoxEmpty.new()
	bar.content_margin_left = 3
	bar.content_margin_right = 3
	t.set_stylebox(&"scroll", &"VScrollBar", bar)
	t.set_stylebox(&"scroll_focus", &"VScrollBar", bar)
	t.set_stylebox(&"grabber", &"VScrollBar", _flat(Color(INK_TEXT, 0.22), 3, Vector4.ZERO, Color(0, 0, 0, 0), 0))
	t.set_stylebox(&"grabber_highlight", &"VScrollBar", _flat(Color(INK_TEXT, 0.38), 3, Vector4.ZERO, Color(0, 0, 0, 0), 0))
	t.set_stylebox(&"grabber_pressed", &"VScrollBar", _flat(EMBER, 3, Vector4.ZERO, Color(0, 0, 0, 0), 0))


static func _variation(t: Theme, type_name: StringName, base: StringName, font: Font, font_size: int, colour: Color) -> void:
	t.set_type_variation(type_name, base)
	t.set_font(&"font", type_name, font)
	t.set_font_size(&"font_size", type_name, font_size)
	t.set_color(&"font_color", type_name, colour)


static func _system_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = FONT_NAMES
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f


## margins = (left, top, right, bottom)
static func _flat(bg: Color, radius: int, margins: Vector4, border: Color, shadow: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	sb.content_margin_left = margins.x
	sb.content_margin_top = margins.y
	sb.content_margin_right = margins.z
	sb.content_margin_bottom = margins.w
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	if shadow > 0:
		sb.shadow_color = SHADOW
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.4)
	return sb


## An antialiased disc with a coloured ring, drawn at 2x and filtered down.
static func _disc_texture(radius: int, fill: Color, ring: Color) -> ImageTexture:
	var size := radius * 2 + 2
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var edge := clampf(radius - d + 0.5, 0.0, 1.0)
			var inner := clampf(radius - 2.5 - d + 0.5, 0.0, 1.0)
			var col := ring.lerp(fill, inner)
			col.a *= edge
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# =============================================================================
# Custom-drawn widgets
# =============================================================================

## The helm's glass panel, with a fine light edge along the top like a lens catching the sky.
class HelmCard extends PanelContainer:
	func _draw() -> void:
		var inset := float(CozyHUD.HELM_RADIUS) + 2.0
		draw_line(Vector2(inset, 1.5), Vector2(size.x - inset, 1.5), Color(1.0, 1.0, 1.0, 0.07), 1.0)


## A groove of choices with one signal block that springs to the chosen one, like the
## handle of an engine-room telegraph. Each choice lights the block its own colour
## (astern port red, stop bone, ahead signal yellow). The choices are real Buttons.
class Selector extends MarginContainer:
	signal chosen(index: int)

	var buttons: Array[Button] = []
	var _colours: Array[Color] = []
	var _row: HBoxContainer
	var _at := 0.0
	var _colour := CozyHUD.SIGNAL
	var _tween: Tween
	var _groove := StyleBoxFlat.new()
	var _block := StyleBoxFlat.new()

	func _init(labels: PackedStringArray, colours: Array[Color]) -> void:
		_colours = colours
		mouse_filter = Control.MOUSE_FILTER_PASS
		for side: String in ["left", "top", "right", "bottom"]:
			add_theme_constant_override("margin_" + side, 3)
		_groove.bg_color = Color(0.0, 0.0, 0.0, 0.24)
		_groove.border_color = CozyHUD.HELM_RULE
		_groove.set_border_width_all(1)
		_groove.set_corner_radius_all(5)
		_groove.anti_aliasing = true
		_block.set_corner_radius_all(3)
		_block.anti_aliasing = true
		_block.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		_block.shadow_size = 3
		_block.shadow_offset = Vector2(0.0, 1.0)
		_row = HBoxContainer.new()
		_row.add_theme_constant_override("separation", 2)
		_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_row)
		var group := ButtonGroup.new()
		for i in labels.size():
			var b := Button.new()
			b.text = labels[i]
			b.theme_type_variation = &"HelmSegment"
			b.toggle_mode = true
			b.button_group = group
			b.focus_mode = Control.FOCUS_NONE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: chosen.emit(i))
			UiMotion.make_tactile(b, 1.04, 0.93)
			_row.add_child(b)
			buttons.append(b)
		_row.sort_children.connect(func() -> void:
			_ink()
			queue_redraw())

	func select(index: int, animate: bool) -> void:
		for i in buttons.size():
			buttons[i].set_pressed_no_signal(i == index)
		var colour: Color = _colours[index] if index < _colours.size() else CozyHUD.SIGNAL
		if _tween and _tween.is_valid():
			_tween.kill()
		if not animate:
			_at = float(index)
			_colour = colour
			_ink()
			queue_redraw()
			return
		_tween = create_tween().set_parallel()
		_tween.tween_method(_set_at, _at, float(index), 0.6).set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_colour, _colour, colour, 0.22).set_trans(Tween.TRANS_SINE)

	func _set_at(value: float) -> void:
		_at = value
		_ink()
		queue_redraw()

	## Where the block will draw this frame.
	func _block_rect() -> Rect2:
		# Between two choices the block glides; a spring's overshoot carries it past a little.
		var lo := clampi(floori(_at), 0, buttons.size() - 2)
		var t := _at - lo
		var a := _button_rect(lo)
		var b := _button_rect(lo + 1)
		return Rect2(a.position.lerp(b.position, t), a.size.lerp(b.size, t))

	## A choice's type turns dark only as far as the block lies under it, so no word
	## goes dark on the bare groove while the block is still on its way.
	func _ink() -> void:
		if buttons.size() < 2:
			return
		var block := _block_rect()
		for b in buttons:
			var own := Rect2(_row.position + b.position, b.size)
			var cover := 0.0
			if own.size.x > 0.0:
				cover = clampf((minf(own.end.x, block.end.x) - maxf(own.position.x, block.position.x)) / own.size.x, 0.0, 1.0)
			var dark := smoothstep(0.35, 0.8, cover)
			var still := CozyHUD.BONE_DIM.lerp(CozyHUD.HELM_SOLID, dark)
			var hovered := CozyHUD.BONE.lerp(CozyHUD.HELM_SOLID, dark)
			b.add_theme_color_override(&"font_color", still)
			b.add_theme_color_override(&"font_pressed_color", still)
			b.add_theme_color_override(&"font_hover_color", hovered)
			b.add_theme_color_override(&"font_hover_pressed_color", hovered)

	func _set_colour(value: Color) -> void:
		_colour = value
		queue_redraw()

	func _button_rect(i: int) -> Rect2:
		var b := buttons[clampi(i, 0, buttons.size() - 1)]
		return Rect2(_row.position + b.position, b.size)

	func _draw() -> void:
		draw_style_box(_groove, Rect2(Vector2.ZERO, size))
		if buttons.size() < 2:
			return
		var rect := _block_rect()
		# Hairline stops between the unlit choices.
		for i in range(1, buttons.size()):
			var x := _button_rect(i).position.x - 1.0
			if x > rect.position.x - 4.0 and x < rect.end.x + 4.0:
				continue
			draw_line(Vector2(x, size.y * 0.34), Vector2(x, size.y * 0.66), CozyHUD.HELM_RULE, 1.0)
		_block.bg_color = _colour
		draw_style_box(_block, rect)
		draw_line(rect.position + Vector2(3.0, 0.5), Vector2(rect.end.x - 3.0, rect.position.y + 0.5),
			Color(1.0, 1.0, 1.0, 0.3), 1.0)


## The wind instrument, read like a yacht's: the card turns under a fixed lubber mark
## (bow always up), port red and starboard green arcs mark the close-hauled sectors
## either side of the bow, and the wind needle blows in from the rim toward the boat.
## A gust snaps the needle; travelling gaps run down it faster in stronger wind. The
## boat glyph's boom shows the real sheet. Angles ride on springs.
## Laid out at radius 64; scales with k.
class WindDial extends Control:
	const STIFFNESS := 70.0
	const DAMPING := 10.0
	## Close-hauled lies between these angles off the bow (ShipController's points of sail).
	const IRONS := 38.0
	const CLOSE := 62.0

	var heading_target := 0.0
	var wind_target := 0.0
	var strength := 0.5
	var boom := 0.0
	var _heading := 0.0
	var _heading_vel := 0.0
	var _wind := 0.0
	var _wind_vel := 0.0
	var _flow := 0.0
	var _punch := 1.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func snap(heading: float, wind: float) -> void:
		_heading = heading
		_wind = wind
		heading_target = heading
		wind_target = wind
		_heading_vel = 0.0
		_wind_vel = 0.0

	func punch() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_punch", 1.3, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "_punch", 1.0, 0.9).set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		delta = minf(delta, 1.0 / 30.0)
		_heading_vel += (wrapf(heading_target - _heading, -PI, PI) * STIFFNESS - _heading_vel * DAMPING) * delta
		_heading = wrapf(_heading + _heading_vel * delta, 0.0, TAU)
		_wind_vel += (wrapf(wind_target - _wind, -PI, PI) * STIFFNESS - _wind_vel * DAMPING) * delta
		_wind = wrapf(_wind + _wind_vel * delta, 0.0, TAU)
		_flow = fposmod(_flow + delta * lerpf(0.3, 1.0, strength), 1.0)
		queue_redraw()

	## Screen direction of a bearing measured clockwise from "up".
	static func _dir(bearing: float) -> Vector2:
		return Vector2(sin(bearing), -cos(bearing))

	## draw_arc angle for a bearing (draw_arc measures from +x, turning clockwise on screen).
	static func _arc(bearing_deg: float) -> float:
		return deg_to_rad(bearing_deg) - PI * 0.5

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		var k := r / 64.0
		var bone := CozyHUD.BONE
		var from := _wind - _heading + PI

		# Face and bezel: a darker well inside the glass, an outer hairline and an inner one.
		draw_circle(c, r, CozyHUD.HELM_FACE, true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 96, CozyHUD.HELM_EDGE, 1.0, true)
		var card_r := r - 9.0 * k
		draw_arc(c, card_r, 0.0, TAU, 96, CozyHUD.HELM_RULE, 1.0, true)

		# Close-hauled sectors on the bezel band, fixed to the boat; the no-go between them.
		var band := r - 4.5 * k
		draw_arc(c, band, _arc(-CLOSE), _arc(-IRONS), 16, CozyHUD.PORT, 3.0 * k, true)
		draw_arc(c, band, _arc(IRONS), _arc(CLOSE), 16, CozyHUD.STARBOARD, 3.0 * k, true)
		draw_arc(c, band, _arc(-IRONS + 9.0), _arc(IRONS - 9.0), 24, Color(bone, 0.1), 3.0 * k, true)

		# The card: ticks every 5 degrees, heavier at 10, 30 and the cardinals.
		for i in 72:
			var deg := i * 5
			var d := _dir(deg_to_rad(deg) - _heading)
			var length := 2.5
			var colour := Color(bone, 0.2)
			var width := 1.0
			if deg % 90 == 0:
				length = 7.0
				colour = Color(bone, 0.9)
				width = 1.5
			elif deg % 30 == 0:
				length = 5.5
				colour = Color(bone, 0.55)
			elif deg % 10 == 0:
				length = 4.0
				colour = Color(bone, 0.34)
			if deg == 0:
				continue
			draw_line(c + d * (card_r - 1.0), c + d * (card_r - 1.0 - length * k), colour, width, true)

		# North wears the signal colour: a small pointer on the card's rim.
		var north := _dir(-_heading)
		var north_side := Vector2(-north.y, north.x)
		draw_colored_polygon(PackedVector2Array([c + north * (card_r - 1.0),
			c + north * (card_r - 8.0 * k) + north_side * 3.2 * k,
			c + north * (card_r - 8.0 * k) - north_side * 3.2 * k]), CozyHUD.SIGNAL)

		var font := get_theme_font(&"font", &"HelmLabel")
		var font_size := clampi(roundi(11.0 * k), 9, 12)
		for i in 4:
			var letter: String = ["N", "E", "S", "W"][i]
			var bearing := i * PI * 0.5 - _heading
			var p := c + _dir(bearing) * (card_r - 10.0 * k - font_size * 0.62)
			var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var baseline := font.get_ascent(font_size) - font.get_height(font_size) * 0.5
			var colour := CozyHUD.SIGNAL if i == 0 else Color(bone, 0.82)
			# Letters step aside (fade) while the wind needle crosses them.
			colour.a *= lerpf(0.15, 1.0, smoothstep(0.16, 0.4, absf(angle_difference(bearing, from))))
			draw_string(font, p + Vector2(-w * 0.5 + 1.0, baseline), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)

		# Lubber mark: fixed at the bow, across the bezel band.
		draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, -r + 11.0 * k),
			c + Vector2(-4.5 * k, -r + 1.5 * k), c + Vector2(4.5 * k, -r + 1.5 * k)]), CozyHUD.SIGNAL)

		# Boat, bow up: a fine hull outline, the mast, and the boom at the real sheet.
		var g := maxf(k, 0.8)
		var hull := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -17), Vector2(4.6, -9), Vector2(6, 0), Vector2(5.4, 9), Vector2(3.6, 13),
				Vector2(-3.6, 13), Vector2(-5.4, 9), Vector2(-6, 0), Vector2(-4.6, -9)]:
			hull.append(c + Vector2(0.0, 2.0) * g + p * g)
		draw_colored_polygon(hull, Color(bone, 0.12))
		hull.append(hull[0])
		draw_polyline(hull, Color(bone, 0.72), 1.2, true)
		var mast := c + Vector2(0.0, -3.0) * g
		draw_line(mast, mast + Vector2(sin(boom), cos(boom)) * 13.0 * g, CozyHUD.SIGNAL, 2.0, true)
		draw_circle(mast, 2.0 * g, bone, true, -1.0, true)

		# Wind needle: a vane tail at the rim, the shaft, and the head pointing at the boat.
		var fd := _dir(from)
		var perp := Vector2(-fd.y, fd.x)
		var tail := c + fd * (card_r - 3.0 * k)
		var tip := c + fd * 24.0 * g
		var head := 10.0 * k * _punch
		var spread := 5.0 * k * _punch
		draw_line(tail, tip + fd * head * 0.7, bone, maxf(2.2 * k, 1.6) * _punch, true)
		draw_colored_polygon(PackedVector2Array([tip, tip + fd * head + perp * spread, tip + fd * head - perp * spread]), bone)
		for n in 2:
			var base := tail - fd * (n * 5.0 * k)
			draw_line(base, base + fd * 5.0 * k + perp * 4.5 * k, bone, 1.6, true)
			draw_line(base, base + fd * 5.0 * k - perp * 4.5 * k, bone, 1.6, true)
		# Travelling gaps run down the shaft, faster as the wind rises.
		for n in 3:
			var t := fposmod(_flow + n / 3.0, 1.0)
			draw_circle(tail.lerp(tip + fd * head, t), 1.3 * k, Color(CozyHUD.HELM_SOLID, sin(t * PI) * 0.85), true, -1.0, true)


## The strip under the readouts, three cells split by hairlines, each named with its
## setting on the right in its colour:
##   SAIL: four hoist bars rising | ENGINE: astern, stop, three ahead | TRIM: lamps + AUTO/HAND
## Each bar or lamp fills on a spring when the setting changes.
class RigStatus extends Control:
	const CELL_GAP := 16.0
	const SAIL_W := 68.0
	const ENGINE_W := 100.0

	var trim := 1.0
	var dim_trim := false
	var auto_trim := true
	var _sail_level := 0
	var _throttle_level := 1
	var _sail_fill: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var _engine_fill: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var _sail_tweens: Array[Tween] = [null, null, null, null]
	var _engine_tweens: Array[Tween] = [null, null, null, null, null]
	var _trim_shown := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(280.0, 30.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Fills bars 1..level (level 0 = furled, nothing up).
	func set_sail(level: int, animate: bool) -> void:
		_sail_level = level
		for i in 4:
			_set_fill(_sail_fill, _sail_tweens, i, 1.0 if i < level else 0.0, absf(i - level) * 0.04, animate)

	## Cell 0 = astern, 1 = stop, 2..4 = slow, half, full ahead (filled up to the level).
	func set_throttle(level: int, animate: bool) -> void:
		_throttle_level = level
		for i in 5:
			var on := i == level if i <= 1 else level >= i
			_set_fill(_engine_fill, _engine_tweens, i, 1.0 if on else 0.0, absf(i - level) * 0.04, animate)

	func _set_fill(fills: Array[float], tweens: Array[Tween], i: int, target: float, delay: float, animate: bool) -> void:
		if tweens[i] and tweens[i].is_valid():
			tweens[i].kill()
		queue_redraw()
		if not animate:
			fills[i] = target
			return
		if is_equal_approx(fills[i], target):
			return
		var tw := create_tween().set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float) -> void:
			fills[i] = v
			queue_redraw(), fills[i], target, 0.6).set_delay(delay)
		tweens[i] = tw

	func _process(delta: float) -> void:
		var next := lerpf(_trim_shown, trim, 1.0 - exp(-8.0 * delta))
		if absf(next - _trim_shown) > 0.0005:
			_trim_shown = next
			queue_redraw()

	func _caption(x: float, w: float, title: String, value: String, colour: Color) -> void:
		var font := get_theme_font(&"font", &"HelmLabel")
		var y := font.get_ascent(9)
		draw_string(font, Vector2(x, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, CozyHUD.BONE_DIM)
		draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_RIGHT, w, 9, colour)

	func _draw() -> void:
		var bottom := size.y - 1.0
		var unlit := CozyHUD.HELM_UNLIT
		var trim_w := size.x - SAIL_W - ENGINE_W - CELL_GAP * 2.0
		var engine_x := SAIL_W + CELL_GAP
		var trim_x := engine_x + ENGINE_W + CELL_GAP
		for x: float in [SAIL_W + CELL_GAP * 0.5, engine_x + ENGINE_W + CELL_GAP * 0.5]:
			draw_line(Vector2(x, 1.0), Vector2(x, bottom), CozyHUD.HELM_RULE, 1.0)

		# Sail: four bars rising left to right, lit up to the hoist.
		var furled := _sail_level == ShipController.SailLevel.FURLED
		_caption(0.0, SAIL_W, "SAIL", CozyHUD.SAIL_SHORT[_sail_level].to_upper(),
			CozyHUD.BONE_DIM if furled else CozyHUD.SIGNAL)
		var bar_w := (SAIL_W - 9.0) / 4.0
		for i in 4:
			var h := 4.0 + i * 3.0
			var f := clampf(_sail_fill[i], 0.0, 1.0)
			draw_rect(Rect2(i * (bar_w + 3.0), bottom - h, bar_w, h), unlit.lerp(CozyHUD.SIGNAL, f))

		# Engine: astern points back, three ahead step up and the last points forward.
		var engine_col := CozyHUD.engine_colour(_throttle_level, CozyHUD.BONE)
		_caption(engine_x, ENGINE_W, "ENGINE", CozyHUD.ENGINE_SHORT[_throttle_level].to_upper(), engine_col)
		var cell_w := (ENGINE_W - 12.0) / 5.0
		var top := bottom - 7.0
		for i in 5:
			var x := engine_x + i * (cell_w + 3.0)
			var lit := CozyHUD.SIGNAL
			if i == 0:
				lit = CozyHUD.PORT
			elif i == 1:
				lit = CozyHUD.BONE
			var colour := unlit.lerp(lit, clampf(_engine_fill[i], 0.0, 1.0))
			var shape := PackedVector2Array([Vector2(x, top), Vector2(x + cell_w, top),
				Vector2(x + cell_w, bottom), Vector2(x, bottom)])
			if i == 0:
				shape = PackedVector2Array([Vector2(x + 4.0, top), Vector2(x + cell_w, top),
					Vector2(x + cell_w, bottom), Vector2(x + 4.0, bottom), Vector2(x, (top + bottom) * 0.5)])
			elif i == 4:
				shape = PackedVector2Array([Vector2(x, top), Vector2(x + cell_w - 4.0, top),
					Vector2(x + cell_w, (top + bottom) * 0.5), Vector2(x + cell_w - 4.0, bottom), Vector2(x, bottom)])
			draw_colored_polygon(shape, colour)

		# Trim: lamps lit as far as the sail draws, in the trim colour; AUTO or HAND.
		_caption(trim_x, trim_w, "TRIM", "AUTO" if auto_trim else "HAND",
			CozyHUD.STARBOARD if auto_trim else CozyHUD.SIGNAL)
		var lamps := 7
		var lamp_w := (trim_w - (lamps - 1) * 2.0) / lamps
		var lamp_col := CozyHUD.trim_colour(_trim_shown)
		for i in lamps:
			var rect := Rect2(trim_x + i * (lamp_w + 2.0), top, lamp_w, 7.0)
			draw_rect(rect, unlit)
			var lit := clampf(_trim_shown * lamps - i, 0.0, 1.0)
			if lit > 0.0 and not dim_trim:
				draw_rect(rect, Color(lamp_col, lit))


## How well the sail draws, as a row of lamps under a fine scale: port red when it
## flogs or stalls, signal yellow when close, starboard green when it draws.
class TrimMeter extends Control:
	const LAMPS := 12

	var target := 1.0
	var dim := false
	var _value := 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(96.0, 16.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		var next := lerpf(_value, target, 1.0 - exp(-8.0 * delta))
		if absf(next - _value) > 0.0005:
			_value = next
			queue_redraw()

	func _draw() -> void:
		var gap := 2.0
		var w := (size.x - gap * (LAMPS - 1)) / LAMPS
		var h := 9.0
		var y := (size.y - h) * 0.5
		var colour := CozyHUD.trim_colour(_value)
		for i in LAMPS:
			var rect := Rect2(i * (w + gap), y, w, h)
			draw_rect(rect, CozyHUD.HELM_UNLIT)
			var lit := clampf(_value * LAMPS - i, 0.0, 1.0)
			if lit > 0.0 and not dim:
				draw_rect(rect, Color(colour, lit))
		# The best of the sail lies in the last quarter: a fine mark where it begins.
		var mark := roundf((w + gap) * LAMPS * 0.75) - gap * 0.5
		draw_line(Vector2(mark, y - 3.0), Vector2(mark, y + h + 3.0), Color(CozyHUD.BONE, 0.35), 1.0)


## Round badge: a four-point compass star for discoveries, drifting gusts for wind.
class ToastIcon extends Control:
	var kind := "discovery"
	var accent := Color.WHITE

	func _init() -> void:
		custom_minimum_size = Vector2(40.0, 40.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 20.0, Color(accent, 0.16))
		draw_arc(c, 19.5, 0.0, TAU, 48, Color(accent, 0.5), 1.0, true)
		if kind == "wind":
			for k in 3:
				var y := -6.0 + k * 6.0
				var half := 9.0 - absf(k - 1) * 2.5
				var line := PackedVector2Array()
				for s in 9:
					var x := lerpf(-half, half, s / 8.0)
					line.append(c + Vector2(x + (k - 1) * 1.5, y + sin(x * 0.45) * 1.6))
				draw_polyline(line, accent, 2.0, true)
		else:
			var star := PackedVector2Array()
			for i in 8:
				var ang := i * PI / 4.0
				var rad := 11.0 if i % 2 == 0 else 3.6
				star.append(c + Vector2(sin(ang), -cos(ang)) * rad)
			draw_colored_polygon(star, accent)
			draw_circle(c, 1.8, CozyHUD.INK_SOLID)
