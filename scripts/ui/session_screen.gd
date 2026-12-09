extends Control
## A coached session. The gym view shows the client working; their face,
## signal and body language sit beside it; the sliding bar runs underneath.
## Each exercise opens with a card saying what it is for and how to coach
## it, then its beats play out. Space, a left click or gamepad A stops the
## marker (and starts or skips a card).
const Style = preload("res://scripts/ui/style.gd")
const GameSettings = preload("res://scripts/ui/game_settings.gd")
const GymView = preload("res://scripts/ui/gym_view.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")
const SlideBar = preload("res://scripts/ui/slide_bar.gd")
const BodyLanguage = preload("res://scripts/ui/body_language.gd")
const SkillGame = preload("res://scripts/ui/skill_game.gd")
## The skill minigames, by beat kind; the other beats use the sliding bar.
const SKILL_SCRIPTS: Dictionary = {
	"rhythm": preload("res://scripts/ui/skill_rhythm.gd"),
	"hold": preload("res://scripts/ui/skill_hold.gd"),
	"balance": preload("res://scripts/ui/skill_balance.gd"),
	"tempo": preload("res://scripts/ui/skill_tempo.gd"),
}

signal finished

## Seconds an outcome stays up before the next beat (peaks read longer).
const RESULT_SECONDS: float = 1.1
const PEAK_RESULT_SECONDS: float = 2.2
## How much larger people are drawn at the check-in, where their body
## language is the thing to read; and where the client walks in from and to.
const CHECK_IN_SCALE: float = 1.3
const DOOR_X: float = 0.93
const CHECK_IN_X: float = 0.56
const POSES: Dictionary = {
	"goblet_squat": "squat", "barbell_squat": "back_squat", "lunges": "lunge", "step_ups": "step",
	"skipping": "skip", "core_circuit": "plank", "foam_rolling": "roll", "rowing": "row",
}
const MINIGAME_NAMES: Dictionary = {
	"pace": "Pace coaching", "technique": "Technique observation", "encouragement": "Encouragement", "effort": "Effort management",
	"rhythm": "Rhythm", "hold": "Depth control", "balance": "Balance", "tempo": "Stroke tempo",
}
## One line for the short card, when an exercise has no cue of its own.
const MINIGAME_SHORT: Dictionary = {
	"pace": "Stop the marker in the green zone.",
	"technique": "Stop on the fault, then pick the fix.",
	"encouragement": "Read them, then pick your tone.",
	"effort": "Each repeat: Stop, Ease off or Continue.",
	"rhythm": "Tap as each note crosses the line.",
	"hold": "Hold to sink, let go at depth.",
	"balance": "Hold to lift, let go to lower.",
	"tempo": "Tap each stroke; keep the rate in the band.",
}
const MINIGAME_HOWTO: Dictionary = {
	"pace": "Easy to Hard. Stop in the green zone.",
	"technique": "When the fault flashes up, stop inside it, then pick the fix.",
	"encouragement": "Each zone is a tone. Their usual works when settled; exhausted, frustrated or flying may need another.",
	"effort": "Each repeat: Stop, Ease off or Continue. Stop on red, not green.",
	"rhythm": "Tap the coach button as each note reaches the white line. Stray taps cost you.",
	"hold": "Hold the coach button to sink. Let go inside the green depth band.",
	"balance": "The hips sink on their own. Hold the coach button to lift them, let go to let them drop. Keep the white marker in the green until the timer ends.",
	"tempo": "Tap once per stroke. Steady taps keep the rate in the band; it drifts as they tire.",
}

var game: RefCounted
var sim: RefCounted
## The coaching sounds, set by main; null in tools that build the screen alone.
var sounds: Node
## The player's settings, which remember the cards and tips already seen;
## null shows every card in full.
var tips: GameSettings
## "intro", "running", "result" or "done".
var state: String = "intro"
var _view: GymView
var _portrait: Portrait
var _bar: SlideBar
## kind -> SkillGame, and the one playing now (null on bar beats).
var _skills: Dictionary = {}
var _skill: SkillGame
## The exercise's own animation speed, restored after a skill game drives
## the pose.
var _activity_tempo: float = 0.0
var _title: Label
var _progress: Label
var _instruction: Label
var _cue: Label
var _signal_name: Label
var _energy: ProgressBar
var _energy_value: Label
var _feedback: VBoxContainer
var _card: Control
var _card_text: VBoxContainer
var _peak_banner: Label
var _shown_index: int = -2
var _wait: float = 0.0
## Seconds the current outcome has been up: a skill game's last quick taps
## don't skip it.
var _result_age: float = 0.0
var _bands: Array = []
## How the client carries themselves today (body_language.gd stance ids).
var _stance: Array = []


func setup(owner: RefCounted, session: RefCounted) -> void:
	game = owner
	sim = session


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in range(game.catalog.efforts.size()):
		var band: Dictionary = (game.catalog.efforts[i] as Dictionary).duplicate()
		band["index"] = i
		_bands.append(band)
	var column: VBoxContainer = Style.screen(self, 8, 18)
	column.add_child(_top_row())
	var middle: HBoxContainer = Style.ui.hbox(12)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(middle)
	_view = GymView.new()
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_view.owned = game.owned
	_view.rain = game.bad_weather()
	_view.look = sim.client.def.look
	middle.add_child(_view)
	middle.add_child(_side_panel())
	_instruction = Style.ui.wrapped("", 16, Style.PAPER)
	column.add_child(_instruction)
	_bar = SlideBar.new()
	_bar.stopped.connect(_on_stopped)
	column.add_child(_bar)
	for kind in SKILL_SCRIPTS:
		var game_control: SkillGame = SKILL_SCRIPTS[kind].new()
		game_control.stopped.connect(_on_stopped)
		game_control.hide()
		column.add_child(game_control)
		_skills[kind] = game_control
	_feedback = Style.ui.vbox(2)
	_feedback.custom_minimum_size.y = 64
	column.add_child(_feedback)
	_build_card()
	_peak_banner = Style.ui.heading("PEAK MOMENT", 40, Style.PUSH)
	_peak_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_peak_banner.position.y = 90
	_peak_banner.hide()
	add_child(_peak_banner)
	_show_current()


func _top_row() -> HBoxContainer:
	var row: HBoxContainer = Style.ui.hbox(16)
	row.add_child(Style.ui.heading("%s · %s" % [sim.client.def.short, sim.day], 26))
	_title = Style.ui.label("", 20, Style.PAPER)
	row.add_child(_title)
	row.add_child(Style.ui.spacer())
	var block: Dictionary = game.block()
	var rule: String = "push at amber" if block.push_on_amber else "hold back at amber"
	row.add_child(Style.ui.label("%s block: %s" % [block.name, rule], 15, Style.ACCENT))
	_progress = Style.ui.utility("", 15, Style.MUTED)
	row.add_child(_progress)
	return row


func _side_panel() -> PanelContainer:
	var panel: PanelContainer = Style.ui.panel(0.9, 10)
	panel.custom_minimum_size.x = 290
	var column: VBoxContainer = Style.ui.vbox(6)
	panel.add_child(column)
	_portrait = Portrait.new()
	_portrait.look = sim.client.def.look
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_portrait)
	_signal_name = Style.ui.label("", 20)
	_signal_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_signal_name)
	var heart: bool = game.has_effect("show_energy")
	var energy_row: HBoxContainer = Style.ui.hbox(6)
	energy_row.add_child(Style.ui.label("Energy", 14, Style.MUTED))
	_energy = Style.ui.meter(100, 100, 150)
	energy_row.add_child(_energy)
	_energy_value = Style.ui.utility("", 14)
	energy_row.add_child(_energy_value)
	energy_row.visible = heart
	column.add_child(energy_row)
	if not heart:
		column.add_child(Style.ui.wrapped("A heart-rate monitor shows exact energy.", 12))
	_cue = Style.ui.wrapped("", 15, Style.PAPER)
	column.add_child(_cue)
	return panel


## The exercise card: a shaded layer with a fixed-width panel in its centre,
## so wrapped text has a real width to wrap to.
func _build_card() -> void:
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	var shade: ColorRect = Style.ui.shade(0.55)
	shade.gui_input.connect(_gui_input)
	_card.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(centre)
	var panel: PanelContainer = Style.ui.panel(0.97, 22)
	panel.custom_minimum_size = Vector2(680, 0)
	centre.add_child(panel)
	_card_text = Style.ui.vbox(12)
	panel.add_child(_card_text)


## A card in full, or (`short` not empty) just its title and that one line
## with a button to read the full instructions again.
func _show_card(title: String, lines: Array, short: String = "") -> void:
	for child in _card_text.get_children():
		_card_text.remove_child(child)
		child.queue_free()
	_card_text.add_child(Style.ui.heading(title, 26))
	for line in ([short] if not short.is_empty() else lines):
		var text: Label = Style.ui.wrapped(line, 16, Style.PAPER)
		text.custom_minimum_size.x = 636
		_card_text.add_child(text)
	var buttons: HBoxContainer = Style.ui.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	_card_text.add_child(buttons)
	if not short.is_empty():
		buttons.add_child(Style.ui.button("How to coach this", func() -> void: _show_card(title, lines)))
	var begin: Button = Style.ui.button("Begin  (%s)" % GameSettings.coach_key(), _begin, true)
	buttons.add_child(begin)
	_card.show()
	begin.grab_focus.call_deferred()
	state = "intro"


## The full card the first time (`tip` is then remembered), a short one after
## the introduction has been played.
func _show_exercise_card(tip: String, title: String, lines: Array, short: String) -> void:
	if tips != null and tips.tip_seen("intro") and tips.tip_seen(tip):
		_show_card(title, lines, short)
		return
	_show_card(title, lines)
	if tips != null:
		tips.mark_tip(tip)


## The amber rule, explained at the first amber call the player meets.
func _amber_card(beat: Dictionary) -> bool:
	if tips == null or tips.tip_seen("amber") or beat.get("signal") != "amber" or not (beat.kind == "peak" or beat.kind == "effort"):
		return false
	tips.mark_tip("amber")
	var block: Dictionary = game.block()
	var call: String
	if beat.kind == "peak":
		call = "push" if block.push_on_amber else "hold back"
	else:
		call = "continue" if block.push_on_amber else "ease off"
	_show_card("Amber: it depends on the block", [
		"%s block: %s at amber." % [block.name, call],
		"Green: push. Red: hold back. The rule stays top right.",
	])
	return true


## Shows the card for a new exercise, or starts the next beat of this one.
func _show_current() -> void:
	var beat: Dictionary = sim.prompt()
	if beat.kind == "done":
		state = "done"
		finished.emit()
		return
	_refresh_client()
	if sim.index != _shown_index:
		_shown_index = sim.index
		_set_activity()
		if beat.kind == "check_in":
			var arrives: String = "%s arrives for their session." % sim.client.def.short
			_show_exercise_card("card_check_in", "Check-in", [arrives, "Read how they walk in, then ask the right question."], arrives + " Read how they walk in.")
		else:
			var rec: Dictionary = sim.record()
			var title: String = "%d/%d  %s  ·  %s" % [beat.exercise, beat.exercises, rec.def.name, MINIGAME_NAMES[rec.def.minigame]]
			_show_exercise_card("card_" + String(rec.def.id), title, [rec.def.why, MINIGAME_HOWTO[rec.def.minigame], "Peak moments: green push, red hold back, amber depends on the block."], String(rec.def.get("cue", MINIGAME_SHORT[rec.def.minigame])))
		return
	if _amber_card(beat):
		return
	_run_beat(beat)


func _begin() -> void:
	if state != "intro":
		return
	_card.hide()
	var beat: Dictionary = sim.prompt()
	if _amber_card(beat):
		return
	if beat.kind == "check_in":
		_view.walk(DOOR_X, CHECK_IN_X, BodyLanguage.walk_seconds(_stance))
	_run_beat(beat)


func _run_beat(beat: Dictionary) -> void:
	get_viewport().gui_release_focus()
	_title.text = beat.get("title", "")
	_progress.text = "" if beat.kind == "check_in" else "press %d/%d" % [int(beat.press), int(beat.presses)]
	_instruction.text = beat.instruction
	if beat.kind == "check_in":
		_cue.text = beat.cue
	elif beat.has("cue"):
		_cue.text = beat.cue
	_peak_banner.visible = beat.kind == "peak"
	_skill = _skills.get(beat.kind)
	for kind in _skills:
		_skills[kind].visible = _skills[kind] == _skill
	_bar.visible = _skill == null
	if _skill != null:
		_skill.start(beat)
	else:
		_bar.start(beat, _bands)
	state = "running"


func _on_stopped(position: float, visible: bool) -> void:
	if state != "running":
		return
	var beat: Dictionary = sim.prompt()
	var kind: String = beat.kind
	var outcome: Dictionary = sim.press(position, visible)
	_play_outcome(beat, outcome)
	if kind == "check_in":
		_view.react(BodyLanguage.reaction(String(sim.check_in.question), _stance))
	if _skill != null:
		_skill.flash(Style.tone_color(outcome.tone))
		_view.tempo = _activity_tempo
	else:
		_bar.flash(Style.tone_color(outcome.tone))
	_add_feedback(outcome)
	_refresh_client()
	_wait = PEAK_RESULT_SECONDS if kind == "peak" or kind == "check_in" else RESULT_SECONDS
	_result_age = 0.0
	state = "result"


## The stop tick, then how the call went. Holding back or stopping on red
## gets its own settling sound, so the careful call never sounds like a loss.
func _play_outcome(beat: Dictionary, outcome: Dictionary) -> void:
	if sounds == null:
		return
	sounds.cue("stop")
	var cue: String = "right" if outcome.tone == "good" else "wrong"
	if outcome.tone == "good" and beat.get("signal") == "red":
		cue = "safe_stop"
	get_tree().create_timer(0.07).timeout.connect(func() -> void:
		if is_instance_valid(sounds):
			sounds.cue(cue))


func _add_feedback(outcome: Dictionary) -> void:
	while _feedback.get_child_count() >= 3:
		var oldest: Node = _feedback.get_child(0)
		_feedback.remove_child(oldest)
		oldest.queue_free()
	for child in _feedback.get_children():
		(child as Label).modulate.a = 0.55
	_feedback.add_child(Style.ui.wrapped("%s %s" % [Style.tone_mark(outcome.tone), outcome.text], 16, Style.tone_color(outcome.tone)))


func _refresh_client() -> void:
	var colour: String = sim.current_signal()
	_portrait.set_signal(colour)
	_signal_name.text = game.catalog.lines.signals[colour].name
	_signal_name.add_theme_color_override("font_color", Style.signal_color(colour))
	_energy.value = sim.energy
	_energy.add_theme_stylebox_override("fill", Style.ui.box(Style.signal_color(colour), Color(0, 0, 0, 0), 4, 0))
	_energy_value.text = "%d  ·  %d bpm" % [int(round(sim.energy)), int(round(70.0 + (100.0 - sim.energy) * 1.1))]
	_view.expression = {"green": "smile", "amber": "focus", "red": "grimace"}[colour]


func _set_activity() -> void:
	var rec: Dictionary = sim.record()
	if rec.is_empty():
		# The check-in: the client waits at the door, larger than usual, and
		# shows how they are before a word is said.
		_stance = BodyLanguage.stance(String(sim.condition.id), sim.client.fatigue, sim.client.injured_weeks > 0)
		_view.figure_scale = CHECK_IN_SCALE
		_view.client_x = DOOR_X
		_view.facing = -1.0
		_view.set_body_language(_stance, BodyLanguage.idle_gestures(_stance))
		_view.set_activity("shed", "stand", 0.0)
		return
	_view.figure_scale = 1.0
	_view.facing = 1.0
	_view.set_body_language([], [])
	var def: Dictionary = rec.def
	if def.kind == "run":
		var indoors: bool = game.bad_weather() and game.has_effect("weatherproof_runs")
		var place: String = "shed" if indoors else ("track" if def.minigame == "effort" and game.has_effect("full_intervals") else "road")
		_view.client_x = 0.68 if indoors else 0.5
		_view.set_activity(place, "run", 0.9 + float(def.effort) * 0.9)
		_activity_tempo = _view.tempo
		return
	_view.client_x = 0.68 if def.id == "rowing" else 0.5
	_view.set_activity("shed", POSES.get(def.id, "stand"), 0.5 if def.kind == "strength" else 0.8)
	_activity_tempo = _view.tempo


## The client shows the form fault while it is up on the bar and until a
## cue fixes it.
func _update_fault() -> void:
	var beat: Dictionary = sim.prompt()
	var shown: Dictionary = {}
	if beat.kind == "cue" or (beat.kind == "spot" and state == "running" and _bar.zones_visible()):
		shown = beat.fault
	if _skill != null and state == "running":
		shown = {"show": _skill.fault_shown()}
	_view.show_fault(String(shown.get("show", "")))


## A skill game moves the client in step with the player's input.
func _drive_pose() -> void:
	if _skill == null or state != "running" or not _skill.running:
		return
	var phase: float = _skill.pose_phase()
	if phase >= 0.0:
		_view.tempo = 0.0
		_view.phase = phase


func _process(delta: float) -> void:
	if state != "done":
		_update_fault()
		_drive_pose()
	if state == "result":
		_result_age += delta
		_wait -= delta
		if _wait <= 0.0:
			_show_current()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("coach"):
		_press()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("coach"):
		_release()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press()
		else:
			_release()
		accept_event()


func _release() -> void:
	if state == "running" and _skill != null:
		_skill.press_up()


func _press() -> void:
	match state:
		"running":
			if _skill != null:
				_skill.press_down()
			else:
				_bar.stop()
		"intro":
			_begin()
		"result":
			if _skill == null or _result_age > 0.5:
				_wait = 0.0
