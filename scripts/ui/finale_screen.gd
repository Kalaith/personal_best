extends Control
## The end of the season: every client's journey side by side (three to a row
## and scrolling for larger rosters), so the player can see how differently
## they needed coaching toward the same race. Each journey is
## a readiness line across the twelve weeks (a dot per mini goal) and the shape
## their attributes finished in against what the goal needed. Anyone the
## race results brought to the shed's door waits underneath, face first.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Style = preload("res://scripts/ui/style.gd")
const Widgets = preload("res://scripts/ui/widgets.gd")
const GymView = preload("res://scripts/ui/gym_view.gd")
const Charts = preload("res://scripts/ui/charts.gd")
const KeyPanel = preload("res://scripts/ui/key_panel.gd")
const Portrait = preload("res://scripts/ui/portrait.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")

signal new_requested
signal title_requested

var game: RefCounted
var results: Array = []
## Catalog entries of the clients this race signed up (Unlocks).
var joined: Array = []
## Three or more clients: cards in a scrolling three-column grid.
var compact: bool = false


func setup(owner: RefCounted, race_results: Array, new_clients: Array = []) -> void:
	game = owner
	results = race_results
	joined = new_clients


func _ready() -> void:
	var column: VBoxContainer = Style.screen(self, 12, 28)
	var achieved: int = results.filter(func(r: Dictionary) -> bool: return r.achieved).size()
	var header: HBoxContainer = Style.ui.hbox(22)
	column.add_child(header)
	header.add_child(Style.ui.heading("Season complete: %d/%d goals" % [achieved, results.size()], 34))
	header.add_child(KeyPanel.button(self, game.catalog))
	header.add_child(Style.ui.spacer())
	var cash: HBoxContainer = Style.ui.hbox(6)
	cash.add_child(Charts.icon_control("coin", 28.0, Style.AMBER))
	cash.add_child(Style.ui.utility("%d" % game.cash, 24, Style.GREEN))
	header.add_child(cash)
	var rep: HBoxContainer = Style.ui.hbox(6)
	rep.add_child(Charts.icon_control("star", 28.0, Style.AMBER))
	rep.add_child(Style.ui.utility("%d" % game.reputation(), 24))
	rep.tooltip_text = "Reputation. %d pieces of kit in the shed." % game.owned.size()
	rep.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(rep)
	var view := GymView.new()
	var nearly: Array = Unlocks.waiting_on_kit_only(game)
	var arrivals: bool = not joined.is_empty() or not nearly.is_empty()
	view.custom_minimum_size = Vector2(0, 90 if arrivals else 130)
	view.owned = game.owned
	view.look = game.clients[0].def.look if achieved > 0 else {}
	view.client_x = 0.66
	view.set_activity("shed", "wave", 0.6)
	column.add_child(view)
	compact = results.size() > 2
	var cards: Container
	if compact:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		scroll.add_child(grid)
		cards = grid
	else:
		cards = Style.ui.hbox(14)
		cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(cards)
	for result in results:
		cards.add_child(_journey(result))
	if not joined.is_empty():
		column.add_child(_arrivals("star", "Signed up for next season", joined, Style.GREEN))
	if not nearly.is_empty():
		column.add_child(_arrivals("lock", "Will sign up once the shed has their kit", nearly, Style.AMBER))
	if not arrivals:
		column.add_child(Style.ui.wrapped("Same race, same twelve weeks, different people. Pick a new roster and do it again.", 16))
	var buttons: HBoxContainer = Style.ui.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	buttons.add_child(Style.ui.button("Title", func() -> void: title_requested.emit()))
	var again: Button = Style.ui.button("Coach a new season", func() -> void: new_requested.emit(), true)
	buttons.add_child(again)
	again.grab_focus.call_deferred()


func _journey(result: Dictionary) -> PanelContainer:
	var client: RefCounted = game.client(result.client)
	var parts: Array = Widgets.card("", 0.92)
	var panel: PanelContainer = parts[0]
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner: VBoxContainer = parts[1]
	var top: HBoxContainer = Style.ui.hbox(10)
	inner.add_child(top)
	var face := Portrait.new()
	face.look = client.def.look
	face.ready.connect(func() -> void: face.custom_minimum_size = Vector2(52, 52))
	top.add_child(face)
	top.add_child(Style.ui.heading(client.def.short, 24))
	top.add_child(Style.ui.spacer())
	var personality: Dictionary = game.catalog.personalities[client.def.personality]
	top.add_child(Charts.chip(personality.name, Style.ACCENT, "Responded best to %s encouragement. %s" % [personality.approach, personality.about]))
	var outcome: HBoxContainer = Style.ui.hbox(8)
	inner.add_child(outcome)
	var made: bool = bool(result.achieved)
	outcome.add_child(Charts.icon_control("check" if made else "cross", 28.0, Style.GREEN if made else Style.AMBER))
	var finish: String = "Withdrew" if result.withdrew else String(result.time)
	outcome.add_child(Style.ui.heading(finish, 26, Style.GREEN if made else Style.AMBER))
	outcome.add_child(Style.ui.spacer())
	var earned: HBoxContainer = Style.ui.hbox(6)
	earned.add_child(Charts.icon_control("coin", 24.0, Style.AMBER))
	earned.add_child(Style.ui.utility("%d" % (client.fees_paid + client.bonuses_paid), 18, Style.GREEN))
	earned.tooltip_text = "Coached %d sessions: $%d in fees and $%d in bonuses." % [client.sessions_done, client.fees_paid, client.bonuses_paid]
	earned.mouse_filter = Control.MOUSE_FILTER_PASS
	outcome.add_child(earned)
	var body: HBoxContainer = Style.ui.hbox(8)
	inner.add_child(body)
	var line: Control = Charts.journey(_points(client, made), 170.0 if compact else 260.0, "Readiness each week. Dots mark the mini goals (green passed, red missed); the dashed line is 90%, where the goal time is in reach.")
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(line)
	var values: Dictionary = {}
	for attribute in client.attributes:
		values[attribute] = client.attributes[attribute]
	body.add_child(Charts.radar(game.catalog, values, client.def.requirements, 140.0 if compact else 230.0, "Where they finished (shape) against what the goal needed (white line)."))
	return panel


## A row of clients (`entries`) under a heading, each with what they wait
## for or what won them over; what they said is in the tooltip.
func _arrivals(icon: String, heading: String, entries: Array, colour: Color) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 18)
	row.add_theme_constant_override("v_separation", 6)
	var title: HBoxContainer = Style.ui.hbox(8)
	title.add_child(Charts.icon_control(icon, 26.0, Style.AMBER))
	title.add_child(Style.ui.heading(heading, 22))
	row.add_child(title)
	for entry in entries:
		var badge: HBoxContainer = Style.ui.hbox(8)
		badge.tooltip_text = "%s: \"%s\"" % [entry.short, String(entry.unlock.line)]
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		var face := Portrait.new()
		face.look = entry.look
		face.ready.connect(func() -> void: face.custom_minimum_size = Vector2(46, 46))
		badge.add_child(face)
		badge.add_child(Style.ui.heading(String(entry.short), 20))
		for condition in Unlocks.conditions(game, entry.id):
			if colour != Style.GREEN and condition.met:
				continue
			var label: String = String(Unlocks.achievement(condition.id).name) if condition.kind == "result" else game.catalog.equipment_name(condition.id)
			badge.add_child(Charts.chip(label, colour, String(condition.text)))
		row.add_child(badge)
	return row


## Readiness at intake and at the end of every week; a mini goal's week
## carries its result and the last point is the race.
func _points(client: RefCounted, achieved: bool) -> Array:
	var points: Array = [{"week": 0, "value": _intake(client)}]
	for i in range(client.readiness_history.size()):
		points.append({"week": i + 1, "value": float(client.readiness_history[i])})
	for milestone in client.milestones:
		for point in points:
			if int(point.week) == int(milestone.week):
				point["passed"] = bool(milestone.passed)
	points.back()["passed"] = achieved
	return points


## Readiness when they walked in, from their catalog entry's attributes.
func _intake(client: RefCounted) -> float:
	var weights: Dictionary = Balance.dict("readiness.weights")
	var total: float = 0.0
	for key in weights:
		total += float(weights[key]) * clampf(float(client.def.attributes[key]) / float(client.def.requirements[key]), 0.0, 1.0)
	return total * 100.0
