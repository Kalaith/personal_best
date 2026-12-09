extends Control
## The title: the shed at dusk, the game's promise in one line, and the way
## in. Explains coaching in a few lines so the first session is not a mystery.
const Style = preload("res://scripts/ui/style.gd")
const TitleBackdrop = preload("res://addons/hatchery/ui/title_backdrop.gd")
const TITLE_ART: Texture2D = preload("res://assets/art/ui/title_screen.png")
const Display = preload("res://addons/hatchery/settings/display.gd")
const GameSettings = preload("res://scripts/ui/game_settings.gd")
const Confirm = preload("res://addons/hatchery/ui/confirm.gd")
const CreditsPage = preload("res://addons/hatchery/ui/credits_page.gd")

## The game's own lines on the credits page, above Godot's licences.
const CREDIT_LINES: Array[String] = [
	"A WebHatchery game, designed, written and built by Kalaith.",
	"Original music, composed in code.",
	"Original title artwork.",
	"Built on the WebHatchery Godot toolkit. No third-party assets beyond the Godot Engine and the parts below.",
]

signal continue_requested
signal results_requested
signal new_requested
signal new_coach_requested
signal quit_requested
signal settings_requested

var has_save: bool = false
## A finished season is on disk; its results can be looked at again.
var has_results: bool = false
## Kit, race results or welcomed clients a new coach would clear.
var has_career: bool = false
var notice: String = ""
var _scroll: ScrollContainer
var _confirm: Confirm
var _coach_confirm: Confirm
var _coach_button: Button
var _new_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	TitleBackdrop.mount(self, TITLE_ART)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.anchor_right = 0.46
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 28)
	add_child(frame)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(_scroll)
	var column: VBoxContainer = Style.ui.vbox(14)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll.add_child(column)
	var heading: Label = Style.ui.heading("Personal Best", 54)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var tagline: Label = Style.ui.wrapped("Coach runners from a backyard shed. Twelve weeks to the marathon.", 19, Style.PAPER)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tagline)
	var how: Label = Style.ui.wrapped("Press %s, click or A to stop the marker. Push or hold back: harder isn't always better." % GameSettings.coach_key(), 15)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(how)
	var buttons: VBoxContainer = Style.ui.vbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	if has_save:
		buttons.add_child(Style.ui.button("Continue season", func() -> void: continue_requested.emit(), true))
	if has_results:
		buttons.add_child(Style.ui.button("Last season's results", func() -> void: results_requested.emit()))
	_new_button = Style.ui.button("New season", _ask_new, not has_save)
	buttons.add_child(_new_button)
	if has_career or has_save:
		_coach_button = Style.ui.button("New coach", ask_new_coach)
		_coach_button.tooltip_text = "Start over: no kit, results or unlocked clients."
		buttons.add_child(_coach_button)
	buttons.add_child(Style.ui.button("Settings", func() -> void: settings_requested.emit()))
	buttons.add_child(Style.ui.button("Credits", func() -> void: CreditsPage.open(self, Style.ui, CREDIT_LINES)))
	var quit: Button = Style.ui.button("Quit", func() -> void: quit_requested.emit())
	quit.disabled = not Display.can_quit()
	buttons.add_child(quit)
	_confirm = Confirm.new()
	_confirm.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm.add_theme_constant_override("separation", 8)
	_confirm.setup(Style.ui.wrapped("Start over? The current season will be replaced.", 16, Style.AMBER),
		Style.ui.button("Start over", Callable(), true), Style.ui.button("Keep it"))
	_confirm.confirmed.connect(func() -> void: new_requested.emit())
	column.add_child(_confirm)
	_coach_confirm = Confirm.new()
	_coach_confirm.alignment = BoxContainer.ALIGNMENT_CENTER
	_coach_confirm.add_theme_constant_override("separation", 8)
	_coach_confirm.setup(Style.ui.wrapped("Start fresh? Kit, results, clients and the season are cleared.", 16, Style.AMBER),
		Style.ui.button("Start fresh", Callable(), true), Style.ui.button("Keep it"))
	_coach_confirm.confirmed.connect(func() -> void: new_coach_requested.emit())
	column.add_child(_coach_confirm)
	if not notice.is_empty():
		column.add_child(Style.ui.wrapped(notice, 14, Style.AMBER))
	var note: Label = Style.ui.wrapped("Simplified game values, not training advice.", 13)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)


## Asks before wiping the coaching record, scrolled so both answers show.
func ask_new_coach() -> void:
	_confirm.hide()
	_coach_confirm.ask(_coach_button)
	await get_tree().process_frame
	_scroll.ensure_control_visible(_coach_confirm)


func _ask_new() -> void:
	if has_save:
		_confirm.ask(_new_button)
	else:
		new_requested.emit()
