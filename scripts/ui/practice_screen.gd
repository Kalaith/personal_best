extends Control
## The first-session introduction on the real sliding bar (rules in
## scripts/core/practice.gd): stop in a target, push on green, hold back on
## red. Skippable at any point; it changes nothing in the season.
const Style = preload("res://scripts/ui/style.gd")
const GameSettings = preload("res://scripts/ui/game_settings.gd")
const GymView = preload("res://scripts/ui/gym_view.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")
const SlideBar = preload("res://scripts/ui/slide_bar.gd")
const Practice = preload("res://scripts/core/practice.gd")

## Emitted when the practice is finished or skipped.
signal finished

const RESULT_SECONDS: float = 2.0

var game: RefCounted
## The client who stands in for the practice (whoever is coached first).
var client: RefCounted
## The coaching sounds, set by main; may be null.
var sounds: Node
var practice := Practice.new()
## "running", "result" or "done".
var state: String = "running"
var _view: GymView
var _portrait: Portrait
var _bar: SlideBar
var _title: Label
var _progress: Label
var _instruction: Label
var _signal_name: Label
var _cue: Label
var _feedback: Label
var _wait: float = 0.0


func setup(owner: RefCounted, stand_in: RefCounted) -> void:
	game = owner
	client = stand_in


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column: VBoxContainer = Style.screen(self, 8, 18)
	var top: HBoxContainer = Style.ui.hbox(16)
	column.add_child(top)
	top.add_child(Style.ui.heading("Before the first session", 26))
	_title = Style.ui.label("", 20, Style.PAPER)
	top.add_child(_title)
	top.add_child(Style.ui.spacer())
	_progress = Style.ui.utility("", 15, Style.MUTED)
	top.add_child(_progress)
	var skip: Button = Style.ui.button("Skip practice", _finish)
	skip.focus_mode = Control.FOCUS_NONE
	top.add_child(skip)
	var middle: HBoxContainer = Style.ui.hbox(12)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)
	_view = GymView.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.owned = game.owned
	_view.look = client.def.look
	_view.set_activity("road", "run", 1.1)
	middle.add_child(_view)
	var panel: PanelContainer = Style.ui.panel(0.9, 10)
	panel.custom_minimum_size.x = 290
	middle.add_child(panel)
	var side: VBoxContainer = Style.ui.vbox(6)
	panel.add_child(side)
	_portrait = Portrait.new()
	_portrait.look = client.def.look
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(_portrait)
	_signal_name = Style.ui.label("", 20)
	_signal_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_signal_name)
	_cue = Style.ui.wrapped("", 15, Style.PAPER)
	side.add_child(_cue)
	_instruction = Style.ui.wrapped("", 17, Style.PAPER)
	column.add_child(_instruction)
	_bar = SlideBar.new()
	_bar.stopped.connect(_on_stopped)
	column.add_child(_bar)
	_feedback = Style.ui.wrapped("Press %s, click or A to stop the marker." % GameSettings.coach_key(), 16, Style.MUTED)
	_feedback.custom_minimum_size.y = 64
	column.add_child(_feedback)
	_show_step()


func _show_step() -> void:
	if practice.done():
		_finish()
		return
	var step: Dictionary = practice.step()
	_title.text = step.title
	_progress.text = "%d/%d" % [practice.index + 1, practice.steps.size()]
	_instruction.text = step.instruction
	var colour: String = step.signal
	_portrait.set_signal(colour)
	_signal_name.text = game.catalog.lines.signals[colour].name
	_signal_name.add_theme_color_override("font_color", Style.signal_color(colour))
	_cue.text = String(game.catalog.lines.signals[colour].cues[0])
	_view.expression = {"green": "smile", "amber": "focus", "red": "grimace"}[colour]
	_bar.start(step, [])
	state = "running"


func _on_stopped(position: float, _visible: bool) -> void:
	if state != "running":
		return
	var step: Dictionary = practice.step()
	var outcome: Dictionary = practice.press(position)
	if sounds != null:
		sounds.cue("stop")
		var cue: String = "wrong"
		if outcome.right:
			cue = "safe_stop" if step.signal == "red" else "right"
		get_tree().create_timer(0.07).timeout.connect(func() -> void:
			if is_instance_valid(sounds):
				sounds.cue(cue))
	_bar.flash(Style.tone_color(outcome.tone))
	_feedback.text = "%s %s" % [Style.tone_mark(outcome.tone), outcome.text]
	_feedback.add_theme_color_override("font_color", Style.tone_color(outcome.tone))
	_wait = RESULT_SECONDS
	state = "result"


func _finish() -> void:
	if state == "done":
		return
	state = "done"
	finished.emit()


func _process(delta: float) -> void:
	if state == "result":
		_wait -= delta
		if _wait <= 0.0:
			_show_step()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("coach"):
		_press()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_press()
		accept_event()


func _press() -> void:
	match state:
		"running":
			_bar.stop()
		"result":
			_wait = 0.0
