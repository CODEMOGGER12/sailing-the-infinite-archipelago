class_name StoryPage
extends MenuPage
## One card of the letter's voyage (see Story, StoryKeeper): the stop's name
## lettered at the top, what happens there in a few short paragraphs, and,
## when there is something to decide, the choices as ruled lines beneath.
##
## A card with no choices closes on CONTINUE (or Esc). A card with choices
## offers NOT YET at the foot: closing it decides nothing, and the moment comes
## round again. Either can be given its own closing words instead ("TAKE THE
## LETTER"). `chosen` fires with the id of the line picked.

signal chosen(id: StringName)

const WIDTH := 620.0

var _place := ""
var _lines: Array[String] = []
var _choices: Array = []
var _choice_rows: Array[Control] = []


## place: the island, lettered small above the text. choices: [[id, text, detail], ...].
## closing: what the item at the foot says instead of CONTINUE or NOT YET.
func _init(card_heading: String, place: String, lines: Array[String], choices: Array = [], closing := "") -> void:
	heading = card_heading
	_place = place
	_lines = lines
	_choices = choices
	if choices.is_empty():
		back_text = "CONTINUE"
		back_detail = "Enter or Esc"
	else:
		back_text = "NOT YET"
		back_detail = "Esc also waits"
	if not closing.is_empty():
		back_text = closing
		back_detail = "Enter or Esc"


func _build_body() -> void:
	body.custom_minimum_size.x = WIDTH
	var place := CozyHUD.make_label(_place.to_upper(), &"PageGroup")
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var top := MarginContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("margin_bottom", 14)
	top.add_child(place)
	add_row(top)
	for i in _lines.size():
		var text := _lines[i]
		var label := CozyHUD.make_label(text, &"PageRow")
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WIDTH
		var gap := MarginContainer.new()
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.add_theme_constant_override("margin_bottom", 12 if i < _lines.size() - 1 else 22)
		gap.add_child(label)
		add_row(gap)
	for i in _choices.size():
		var choice: Array = _choices[i]
		var row := Row.new()
		row.focus_mode = Control.FOCUS_ALL
		row.ruled = i < _choices.size() - 1
		var line := CozyHUD.make_hbox(16)
		var name_label := CozyHUD.make_label(choice[1], &"PageRow")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(CozyHUD.make_label(choice[2], &"PageNote"))
		row.add_child(line)
		var id: StringName = choice[0]
		row.activate = func() -> void:
			if is_open():
				chosen.emit(id)
		add_row(row)
		_choice_rows.append(row)


func _first_focus() -> Control:
	return _choice_rows[0] if not _choice_rows.is_empty() else get_back_item()


func _focus_chain() -> Array[Control]:
	return _choice_rows.duplicate()
