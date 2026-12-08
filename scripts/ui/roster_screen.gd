extends Control
## Choosing the season's clients before week 1: every candidate as a card
## (face, goal, personality, experience, days, fee) with a toggle, the
## introductory pair one press away, and the shed's capacity shown as pips.
## Clients still waiting (Unlocks) show darkened, with what brings them in:
## a race result and the kit they want, each locked or ticked. The rules (unique, at least one,
## capacity, signed up) live in RosterRules; this screen only sends toggles
## and the final choice.
const Style = preload("res://scripts/ui/style.gd")
const Charts = preload("res://scripts/ui/charts.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")
const KeyPanel = preload("res://scripts/ui/key_panel.gd")
const RosterRules = preload("res://scripts/core/roster_rules.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const Readiness = preload("res://scripts/core/readiness.gd")
const Balance = preload("res://addons/hatchery/core/balance.gd")

signal chosen(ids: Array)
signal back_requested

const COLUMNS: int = 4

var game: RefCounted
var selected: Array = []
var _grid: GridContainer
var _count: HBoxContainer
var _problem: Label
var _start: Button
var _focus_id: String = ""


func setup(owner: RefCounted, preset: Array = []) -> void:
	game = owner
	selected = preset.filter(func(id: String) -> bool: return Unlocks.is_open(owner, id))
	if selected.is_empty():
		selected = RosterRules.intro(owner)


func _ready() -> void:
	var column: VBoxContainer = Style.screen(self, 10, 22)
	var header: HBoxContainer = Style.ui.hbox(16)
	column.add_child(header)
	header.add_child(Style.ui.heading("Who trains this season?", 30))
	header.add_child(KeyPanel.button(self, game.catalog))
	header.add_child(Style.ui.spacer())
	_count = Style.ui.hbox(8)
	header.add_child(_count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	var footer: HBoxContainer = Style.ui.hbox(12)
	column.add_child(footer)
	footer.add_child(Style.ui.button("Title", func() -> void: back_requested.emit()))
	var intro_names: Array = RosterRules.intro(game).map(func(id: String) -> String: return game.catalog.client(id).short)
	footer.add_child(Style.ui.button("Just %s" % " & ".join(intro_names), _use_intro))
	_problem = Style.ui.label("", 15, Style.AMBER)
	footer.add_child(_problem)
	footer.add_child(Style.ui.spacer())
	_start = Style.ui.button("Start the season", _confirm, true)
	footer.add_child(_start)
	_rebuild()
	_start.grab_focus.call_deferred()


func _rebuild() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var focus_target: Button = null
	for entry in game.catalog.clients:
		var parts: Array = _card(entry) if Unlocks.is_open(game, entry.id) else _locked_card(entry)
		_grid.add_child(parts[0])
		if entry.id == _focus_id:
			focus_target = parts[1]
	for child in _count.get_children():
		_count.remove_child(child)
		child.queue_free()
	_count.add_child(Style.ui.label("Clients", 14, Style.MUTED))
	_count.add_child(Style.ui.utility("%d / %d" % [selected.size(), RosterRules.limit(game)], 22))
	_count.add_child(Charts.pips(selected.size(), RosterRules.limit(game), Style.ACCENT))
	var why: String = RosterRules.problem(game, selected)
	_problem.text = why
	_start.disabled = not why.is_empty()
	_start.tooltip_text = why if not why.is_empty() else "Meet them one by one, then plan week 1"
	if focus_target != null:
		focus_target.grab_focus.call_deferred()


## [card panel, toggle button]
func _card(entry: Dictionary) -> Array:
	var picked: bool = selected.has(entry.id)
	var panel: PanelContainer = Style.ui.panel(0.95 if picked else 0.7, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if picked:
		var box: StyleBoxFlat = (panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate()
		box.border_color = Style.ACCENT
		box.set_border_width_all(3)
		panel.add_theme_stylebox_override("panel", box)
	var inner: VBoxContainer = Style.ui.vbox(6)
	panel.add_child(inner)
	var top: HBoxContainer = Style.ui.hbox(10)
	inner.add_child(top)
	var face := Portrait.new()
	face.look = entry.look
	face.ready.connect(func() -> void: face.custom_minimum_size = Vector2(64, 64))
	top.add_child(face)
	var name_box: VBoxContainer = Style.ui.vbox(0)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_child(Style.ui.heading(String(entry.short), 22))
	name_box.add_child(Style.ui.wrapped(_goal(entry), 14, Style.PAPER))
	top.add_child(name_box)
	var chips: HBoxContainer = Style.ui.hbox(6)
	inner.add_child(chips)
	var personality: Dictionary = game.catalog.personalities[entry.personality]
	chips.add_child(Charts.chip(personality.name, Style.ACCENT, "Responds best to %s encouragement. %s" % [personality.approach, personality.about]))
	chips.add_child(Charts.chip({"none": "New", "some": "Casual", "experienced": "Runner"}[entry.experience], Style.HOLD, {"none": "Has never run regularly", "some": "Runs now and then", "experienced": "A trained runner"}[entry.experience]))
	var life: Label = Style.ui.wrapped(String(entry.life), 13, Style.MUTED)
	life.tooltip_text = String(entry.intake)
	inner.add_child(life)
	var facts: HBoxContainer = Style.ui.hbox(8)
	inner.add_child(facts)
	facts.add_child(Charts.icon_control("coin", 18.0, Style.AMBER, "Pays $%d a session" % int(entry.fee)))
	facts.add_child(Style.ui.utility("%d" % int(entry.fee), 15, Style.GREEN))
	facts.add_child(Style.ui.spacer())
	facts.add_child(Style.ui.label(" ".join((entry.available_days as Array).map(func(day: String) -> String: return day.left(2))), 14, Style.PAPER))
	var toggle: Button = Style.ui.button("✓ In the roster" if picked else "Add to roster", func() -> void: _toggle(entry.id), picked, 15)
	toggle.tooltip_text = "%s: %s" % [entry.short, String(entry.intake)]
	inner.add_child(toggle)
	return [panel, toggle]


## A client who hasn't signed up yet: a dark face, their goal, and the race
## result that brings them to the shed; why is in the tooltip, in their words.
func _locked_card(entry: Dictionary) -> Array:
	var panel: PanelContainer = Style.ui.panel(0.45, 12)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner: VBoxContainer = Style.ui.vbox(6)
	panel.add_child(inner)
	var top: HBoxContainer = Style.ui.hbox(10)
	inner.add_child(top)
	var face := Portrait.new()
	face.look = entry.look
	face.modulate = Color(0.16, 0.14, 0.15)
	face.ready.connect(func() -> void: face.custom_minimum_size = Vector2(64, 64))
	top.add_child(face)
	var name_box: VBoxContainer = Style.ui.vbox(0)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_child(Style.ui.heading(String(entry.short), 22, Style.MUTED))
	name_box.add_child(Style.ui.wrapped(_goal(entry), 14, Style.MUTED))
	top.add_child(name_box)
	var personality: Dictionary = game.catalog.personalities[entry.personality]
	var chips: HBoxContainer = Style.ui.hbox(6)
	inner.add_child(chips)
	chips.add_child(Charts.chip(personality.name, Style.MUTED, String(personality.about)))
	inner.add_child(Style.ui.spacer())
	for condition in Unlocks.conditions(game, entry.id):
		var met: bool = condition.met
		var gate: HBoxContainer = Style.ui.hbox(8)
		inner.add_child(gate)
		gate.add_child(Charts.icon_control("check" if met else "lock", 20.0, Style.GREEN if met else Style.AMBER))
		var words: Label = Style.ui.wrapped(String(condition.text), 14, Style.GREEN if met else Style.AMBER)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gate.add_child(words)
	var waiting: Button = Style.ui.button("Not signed up yet", Callable(), false, 15)
	waiting.disabled = true
	waiting.focus_mode = Control.FOCUS_NONE
	inner.add_child(waiting)
	panel.tooltip_text = "%s: \"%s\"" % [entry.short, String(entry.unlock.line)]
	return [panel, waiting]


func _goal(entry: Dictionary) -> String:
	var target: Dictionary = game.catalog.targets[entry.target.type]
	var words: Dictionary = {"cutoff": Readiness.format_minutes(Balance.number("event.cutoff_minutes")), "time": Readiness.format_minutes(float(entry.target.minutes))}
	return String(target.describe).format(words)


func _toggle(id: String) -> void:
	_focus_id = id
	var why: String = RosterRules.toggle(game, selected, id)
	_rebuild()
	if not why.is_empty():
		_problem.text = why


func _use_intro() -> void:
	selected = RosterRules.intro(game)
	_focus_id = ""
	_rebuild()
	_start.grab_focus.call_deferred()


func _confirm() -> void:
	if RosterRules.problem(game, selected).is_empty():
		chosen.emit(selected.duplicate())
