class_name TouchControls
extends Control
## On-screen controls for phones and tablets (GameSettings.touch). CozyHUD adds
## one over itself; the keyboard hints and the hover drawer stand down.
##
##   bottom right   hold-to-steer pads, port and starboard, under the right thumb
##   above the gauge   SAIL up / down and ENGINE + / -, each captioned with
##                  where it's set, under the left thumb
##   bottom centre  MOOR AT ... or CAST OFF, only while either is possible
##   top right      pause
##
## Every press goes in as the same input action a key would send, so the boat,
## the HUD and the pause menu can't tell a tap from a key. Dragging anywhere
## off the buttons still looks around (touch arrives as an emulated mouse).
## Held upright, the screen asks to be turned sideways.

const MARGIN := 24.0
const STEER := 118.0
const STEER_GAP := 18.0
const SMALL := 76.0
const PAUSE := 56.0
const COLUMN_GAP := 14.0
## How far the buttons fade while the player drags to look around.
const LOOK_ALPHA := 0.35

var _hud: CozyHUD
var _ship: ShipController
var _steer_left: Pad
var _steer_right: Pad
var _left: HBoxContainer
var _sail_caption: Label
var _engine_caption: Label
var _moor: Pill
var _pause: Pad
var _turn: CanvasLayer
var _alpha := 0.0


func _ready() -> void:
	# Keeps watching the screen's shape while the game is paused, too.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud = get_parent() as CozyHUD
	modulate.a = 0.0
	visible = false

	var steer := HBoxContainer.new()
	steer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steer.add_theme_constant_override("separation", int(STEER_GAP))
	_steer_left = Pad.new(&"left", STEER)
	_steer_right = Pad.new(&"right", STEER)
	_steer_left.held.connect(_hold.bind(&"steer_left"))
	_steer_right.held.connect(_hold.bind(&"steer_right"))
	steer.add_child(_steer_left)
	steer.add_child(_steer_right)
	add_child(steer)
	steer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	steer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	steer.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_left = HBoxContainer.new()
	_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_theme_constant_override("separation", int(COLUMN_GAP))
	_sail_caption = _column(&"up", &"down", &"sail_raise", &"sail_lower")
	_engine_caption = _column(&"plus", &"minus", &"throttle_up", &"throttle_down")
	add_child(_left)

	_moor = Pill.new()
	_moor.tapped.connect(func() -> void: _send(&"moor"))
	add_child(_moor)
	_moor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(MARGIN + 8.0))
	_moor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_moor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_moor.visible = false

	_pause = Pad.new(&"pause", PAUSE)
	_pause.held.connect(func(down: bool) -> void:
		if down:
			_press_key(KEY_ESCAPE))
	add_child(_pause)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	_pause.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	_build_turn_screen()


func _process(delta: float) -> void:
	if _ship == null:
		_ship = get_tree().get_first_node_in_group("player_ship") as ShipController
		if _ship == null:
			return
	var portrait := get_viewport_rect().size.y > get_viewport_rect().size.x
	_turn.visible = portrait
	var active := _ship.controls_enabled and _hud != null and _hud.intro_played() and not portrait
	if not active:
		_release_all()
	var target := (LOOK_ALPHA if _ship.is_orbiting() else 1.0) if active else 0.0
	_alpha = lerpf(_alpha, target, 1.0 - exp(-8.0 * delta))
	modulate.a = _alpha
	visible = _alpha > 0.01
	if not visible:
		return

	# The sail and engine columns ride just above the gauge.
	var top := _hud.instrument_top() if _hud else size.y - MARGIN
	_left.position = Vector2(MARGIN, top - 16.0 - _left.size.y)
	_sail_caption.text = "SAIL  %s" % CozyHUD.SAIL_SHORT[_ship.sail_level].to_upper()
	_engine_caption.text = "ENGINE  %s" % CozyHUD.ENGINE_SHORT[_ship.throttle_level].to_upper()

	var moor_text := ""
	if _ship.moored:
		moor_text = "CAST OFF"
	elif _ship.can_moor():
		moor_text = "MOOR AT %s" % String(_ship.berth_near["name"]).to_upper()
	_moor.set_text(moor_text)


## One column of two pads with a caption between them; returns the caption.
func _column(top_glyph: StringName, bottom_glyph: StringName, up_action: StringName, down_action: StringName) -> Label:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	var up := Pad.new(top_glyph, SMALL)
	var down := Pad.new(bottom_glyph, SMALL)
	up.held.connect(func(on: bool) -> void:
		if on:
			_send(up_action))
	down.held.connect(func(on: bool) -> void:
		if on:
			_send(down_action))
	up.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	down.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var caption := CozyHUD.make_label("", &"TouchCaption")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.custom_minimum_size.x = SMALL + 34.0
	col.add_child(up)
	col.add_child(caption)
	col.add_child(down)
	_left.add_child(col)
	return caption


func _hold(down: bool, action: StringName) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release_all() -> void:
	for pad: Pad in [_steer_left, _steer_right]:
		pad.release()
	Input.action_release(&"steer_left")
	Input.action_release(&"steer_right")


## A tap goes in as the action's key press and release, after the touch is handled.
func _send(action: StringName) -> void:
	(func() -> void:
		for on: bool in [true, false]:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = on
			Input.parse_input_event(ev)).call_deferred()


func _press_key(key: Key) -> void:
	(func() -> void:
		for on: bool in [true, false]:
			var ev := InputEventKey.new()
			ev.keycode = key
			ev.physical_keycode = key
			ev.pressed = on
			Input.parse_input_event(ev)).call_deferred()


## Held upright, a sheet of haze over everything asks for the phone to be turned.
func _build_turn_screen() -> void:
	_turn = CanvasLayer.new()
	_turn.layer = 50
	_turn.process_mode = Node.PROCESS_MODE_ALWAYS
	_turn.visible = false
	# Its own layer in the scene, so it shows even while these buttons are hidden.
	get_tree().current_scene.add_child.call_deferred(_turn)
	var sheet := ColorRect.new()
	sheet.color = Color(CozyHUD.HAZE, 0.97)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.theme = _hud.theme if _hud else CozyHUD.build_theme()
	_turn.add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := CozyHUD.make_vbox(26)
	centre.add_child(col)
	var phone := TurnGlyph.new()
	phone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(phone)
	var title := CozyHUD.make_label("TURN YOUR PHONE", &"PageTitle")
	title.add_theme_font_size_override(&"font_size", 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var line := CozyHUD.make_label("The sea is wider sideways.", &"PageNote")
	line.add_theme_font_size_override(&"font_size", 34)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(line)


## A round ink button with a drawn glyph. `held` fires on the first finger down
## and the last finger up; real mouse clicks work too (for desktop touchscreens
## and testing), but the mouse the system makes up from a touch is ignored.
class Pad extends Control:
	signal held(down: bool)

	var glyph := &"up"
	var _touches := {}
	var _mouse := false
	var _down := false
	var _press := 0.0:
		set(v):
			_press = v
			queue_redraw()

	func _init(kind: StringName, diameter: float) -> void:
		glyph = kind
		custom_minimum_size = Vector2.ONE * diameter
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		var touch := event as InputEventScreenTouch
		if touch:
			if touch.pressed:
				_touches[touch.index] = true
			else:
				_touches.erase(touch.index)
			_refresh()
			accept_event()
			return
		if event is InputEventScreenDrag:
			accept_event()
			return
		var mb := event as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.device != InputEvent.DEVICE_ID_EMULATION:
				_mouse = mb.pressed
				_refresh()
			accept_event()

	func release() -> void:
		_touches.clear()
		_mouse = false
		_refresh()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			release()

	func _refresh() -> void:
		var down := _mouse or not _touches.is_empty()
		if down == _down:
			return
		_down = down
		UiMotion.spring(self, ^"_press", 1.0 if down else 0.0, 0.35)
		held.emit(down)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 * (1.0 - 0.06 * _press)
		var well := CozyHUD.INK.lerp(Color(0.25, 0.17, 0.13, 0.9), _press)
		draw_circle(c + Vector2(0.0, 3.0), r, CozyHUD.SHADOW)
		draw_circle(c, r, well)
		draw_arc(c, r - 0.75, 0.0, TAU, 48, CozyHUD.LINE.lerp(Color(CozyHUD.AMBER, 0.8), _press), 1.5, true)
		var ink := CozyHUD.CREAM.lerp(CozyHUD.AMBER, _press)
		var s := r * 0.34
		match glyph:
			&"left", &"right":
				var d := -1.0 if glyph == &"left" else 1.0
				draw_colored_polygon(PackedVector2Array([c + Vector2(d * s * 1.1, 0.0),
					c + Vector2(-d * s * 0.7, -s), c + Vector2(-d * s * 0.7, s)]), ink)
			&"up", &"down":
				var d := -1.0 if glyph == &"up" else 1.0
				draw_polyline(PackedVector2Array([c + Vector2(-s, -d * s * 0.45), c + Vector2(0.0, d * s * 0.55),
					c + Vector2(s, -d * s * 0.45)]), ink, 5.0, true)
			&"plus", &"minus":
				draw_line(c - Vector2(s, 0.0), c + Vector2(s, 0.0), ink, 5.0, true)
				if glyph == &"plus":
					draw_line(c - Vector2(0.0, s), c + Vector2(0.0, s), ink, 5.0, true)
			&"pause":
				for x: float in [-0.42, 0.42]:
					draw_rect(Rect2(c + Vector2(x * s - 2.6, -s * 0.85), Vector2(5.2, s * 1.7)), ink)


## The moor / cast-off pill: an ink capsule with amber lettering, shown only
## while it has something to say.
class Pill extends PanelContainer:
	signal tapped

	var _label: Label
	var _text := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var style := StyleBoxFlat.new()
		style.bg_color = CozyHUD.INK
		style.set_corner_radius_all(40)
		style.corner_detail = 10
		style.border_color = Color(CozyHUD.AMBER, 0.55)
		style.set_border_width_all(2)
		style.content_margin_left = 30
		style.content_margin_right = 30
		style.content_margin_top = 16
		style.content_margin_bottom = 16
		style.shadow_color = CozyHUD.SHADOW
		style.shadow_size = 6
		style.shadow_offset = Vector2(0.0, 3.0)
		add_theme_stylebox_override(&"panel", style)
		_label = CozyHUD.make_label("", &"TouchPill")
		add_child(_label)

	func set_text(text: String) -> void:
		if text == _text:
			return
		_text = text
		if text.is_empty():
			UiMotion.fade(self, false, 0.18).tween_callback(func() -> void:
				if _text.is_empty():
					visible = false)
			return
		_label.text = text
		if not visible:
			visible = true
			modulate.a = 0.0
			pivot_offset = size * 0.5
			scale = Vector2(0.9, 0.9)
			UiMotion.fade(self, true, 0.2)
			UiMotion.spring(self, ^"scale", Vector2.ONE, 0.6)

	func _gui_input(event: InputEvent) -> void:
		var touch := event as InputEventScreenTouch
		var mb := event as InputEventMouseButton
		var tap := (touch != null and not touch.pressed) \
			or (mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and mb.device != InputEvent.DEVICE_ID_EMULATION)
		if touch or mb:
			accept_event()
		if tap and not _text.is_empty():
			tapped.emit()


## A phone outline turning from upright to sideways.
class TurnGlyph extends Control:
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(220.0, 220.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t = fposmod(_t + delta / 2.6, 1.0)
		queue_redraw()

	func _draw() -> void:
		var turn := smoothstep(0.25, 0.6, _t) * (1.0 - smoothstep(0.85, 1.0, _t))
		draw_set_transform(size * 0.5, -turn * PI * 0.5)
		var body := Rect2(Vector2(-52.0, -92.0), Vector2(104.0, 184.0))
		var ink := CozyHUD.INK_TEXT
		draw_rect(body, Color(ink, 0.08))
		draw_rect(body, ink, false, 5.0)
		draw_line(Vector2(-16.0, 74.0), Vector2(16.0, 74.0), ink, 5.0)
		draw_set_transform(Vector2.ZERO)
