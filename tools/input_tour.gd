extends "res://tools/capture.gd"
## Plays a whole season through input events only, the way a pad or keyboard
## player would: focus moves with the d-pad along the game's own focus
## neighbours, buttons are pressed with pad A, and coaching uses rebound
## controls (the coach key moved to K, the coach pad button moved to X).
## Along the way it focuses chart explanations and checks their bubbles.
## Saving is off. Needs a window (not --headless):
##
##     godot --path . --audio-driver Dummy --script res://tools/input_tour.gd
##
## Prints every step it could not do by input and exits 1 if there were any.
const SessionScreen = preload("res://scripts/ui/session_screen.gd")
const PracticeScreen = preload("res://scripts/ui/practice_screen.gd")
const IntakeScreen = preload("res://scripts/ui/intake_screen.gd")
const RoutineScreen = preload("res://scripts/ui/routine_screen.gd")
const PlannerScreen = preload("res://scripts/ui/planner_screen.gd")
const WrapupScreen = preload("res://scripts/ui/wrapup_screen.gd")
const WeekScreen = preload("res://scripts/ui/week_screen.gd")
const RaceScreen = preload("res://scripts/ui/race_screen.gd")
const FinaleScreen = preload("res://scripts/ui/finale_screen.gd")
const TitleScreen = preload("res://scripts/ui/title_screen.gd")
const ExplainFocus = preload("res://scripts/ui/explain_focus.gd")
const Balance = preload("res://addons/hatchery/core/balance.gd")
const RosterScreen = preload("res://scripts/ui/roster_screen.gd")

## The season runs this many times faster than real time.
const SPEED: float = 6.0
const COACH_KEY: Key = KEY_K
const COACH_PAD: JoyButton = JOY_BUTTON_X
## Frames one screen may take before the tour gives up on it.
const STUCK_FRAMES: int = 6000
const SIDES: Dictionary = {
	SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_TOP: JOY_BUTTON_DPAD_UP,
	SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN,
}

var problems: Array[String] = []
var presses: Dictionary = {"pad_a": 0, "dpad": 0, "coach_key": 0, "coach_pad": 0}
var explained: Dictionary = {}
var _coach_with_key: bool = true
## The control a screen focused when it appeared: its way on.
var _entry_focus: Control = null


func tour() -> void:
	main = await open_scene("res://scenes/main.tscn")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	main.save.store.enabled = false
	main.settings.store.save_enabled = false
	# A new coach: only the introductory pair has signed up, and the tour's
	# race results stay out of the player's coaching record.
	main.career.store.enabled = false
	main.game.achievements = []
	main.game.kit = []
	main.game.announced = []
	# The title was built before saving was turned off; rebuild it without the player's save.
	main.show_title()
	await frames(5)
	_rebind()
	Engine.time_scale = SPEED
	var last: Node = null
	var stuck: int = 0
	while true:
		var current: Node = main.screens.current
		if current != last:
			last = current
			stuck = 0
			await frames(4)
			# A screen that arrives through a fade ignores input until it ends.
			while root.gui_disable_input:
				await process_frame
			_entry_focus = root.gui_get_focus_owner()
		stuck += 1
		# A session screen takes many presses; nothing else needs sixty.
		if stuck > STUCK_FRAMES or (stuck > 60 and not current is SessionScreen and not current is PracticeScreen):
			_problem("stuck on %s" % _name(current))
			break
		if current is FinaleScreen:
			await _explain_on(current, "finale")
			await shot("in_finale")
			break
		await _act(current)
		await frames(1)
	Engine.time_scale = 1.0
	print("INPUT %s" % str(presses))
	print("INPUT explanations reached: %s" % str(explained))
	for problem in problems:
		print("INPUT PROBLEM  ", problem)
	print("input_tour: %s" % ("clean" if problems.is_empty() else "%d problem(s)" % problems.size()))
	main.stop_audio()
	await seconds(0.15)
	if not problems.is_empty():
		# The capture runner quits with 0 once the tour returns, so quit here and never return.
		quit(1)
		await create_timer(60.0).timeout


func _rebind() -> void:
	var store: RefCounted = main.settings.store
	var error: String = store.rebind("coach", 0, COACH_KEY)
	if not error.is_empty():
		_problem("rebinding coach to K: " + error)
	error = store.rebind_pad("coach", COACH_PAD)
	if not error.is_empty():
		_problem("rebinding coach to pad X: " + error)
	var events: Array = InputMap.action_get_events("coach")
	if not events.any(func(e: InputEvent) -> bool: return e is InputEventKey and (e as InputEventKey).physical_keycode == COACH_KEY):
		_problem("K is not bound to coach after rebinding")


# --- One step on whatever screen is up -----------------------------------------


func _act(current: Node) -> void:
	if current is TitleScreen:
		await _press_button(current, "New season")
	elif current.get_script() == RosterScreen:
		await _press_button(current, "Start the season")
	elif current is IntakeScreen:
		await _press_focused(current)
	elif current is RoutineScreen:
		var confirm: Button = current._confirm_button
		if confirm.disabled:
			await _press_button(current, "Use suggested routine")
		else:
			await _press_button(current, "Confirm routine")
	elif current is PlannerScreen:
		await _plan_week(current)
	elif current is PracticeScreen:
		await _coach_practice(current)
	elif current is SessionScreen:
		await _coach_session(current)
	elif current is WrapupScreen or current is WeekScreen or current is RaceScreen:
		if current is WrapupScreen and not explained.has("wrapup"):
			await _explain_on(current, "wrapup")
		# Each of these screens focuses its way on when it appears; go back
		# to that button with the d-pad (an explanation may have moved focus)
		# and press it.
		if not _entry_focus is Button or not is_instance_valid(_entry_focus):
			_problem("%s: no button focused when it appeared" % _name(current))
			return
		await _focus_and_press(current, _entry_focus)


func _plan_week(planner: Control) -> void:
	var game: RefCounted = main.game
	if game.week == 1 and not explained.has("planner"):
		await _explain_on(planner, "planner")
		await shot("in_planner_explanation")
	for index in range(game.clients.size()):
		var state: RefCounted = game.clients[index]
		if state.routine_block != game.block().id:
			await _press_nth(planner, "New block: review", 0)
			return
		if state.booked_day.is_empty() and state.is_available(game.week):
			for day in state.def.available_days:
				if WeekRules.booking_problem(game, state, day).is_empty():
					await _press_day(planner, index, day)
					return
	await _press_button(planner, "Start")


func _coach_practice(screen: Control) -> void:
	if screen.state == "result":
		await _coach_press()
		return
	if screen.state != "running":
		return
	var step: Dictionary = screen.practice.step()
	for zone in step.zones:
		if zone.id == step.right:
			await _wait_for_marker(screen._bar, zone)
	await _coach_press()


func _coach_session(screen: Control) -> void:
	match screen.state:
		"intro":
			await _coach_press()
		"result":
			await _coach_press()
		"running":
			if screen._skill != null:
				await _play_skill(screen._skill)
				_coach_with_key = not _coach_with_key
				return
			var beat: Dictionary = screen.sim.prompt()
			var zone: Dictionary = _best_zone(screen.sim, beat)
			if not zone.is_empty():
				await _wait_for_marker(screen._bar, zone, beat.kind == "spot")
			await _coach_press()
			_coach_with_key = not _coach_with_key


## Plays a skill game with the coach button only: taps on the beat or the
## stroke, or holds it down and lets go, the way a player would.
func _play_skill(skill: Control) -> void:
	var last_tap: float = -10.0
	for i in range(STUCK_FRAMES):
		if not is_instance_valid(skill) or not skill.running:
			break
		match String(skill.beat.kind):
			"rhythm":
				if skill.next_note_in() <= 0.03:
					await _coach_press()
			"hold":
				if not skill.held:
					await _coach_hold(true)
				elif skill.depth >= float(skill.beat.zones[0].perfect_from):
					await _coach_hold(false)
			"balance":
				var lift: bool = skill.wants_lift()
				if lift != skill.held:
					await _coach_hold(lift)
			"tempo":
				var gap: float = 1.0 / skill.taps_for(skill.band_centre())
				if skill.elapsed - last_tap >= gap:
					last_tap = skill.elapsed
					await _coach_press()
		await process_frame
	if is_instance_valid(skill) and skill.held:
		await _coach_hold(false)


## Puts the coach button (key or pad, whichever is in turn) down or up.
func _coach_hold(down: bool) -> void:
	if down:
		if _coach_with_key:
			presses.coach_key += 1
		else:
			presses.coach_pad += 1
	InputFeed.send(InputFeed.key(COACH_KEY, down) if _coach_with_key else InputFeed.pad_button(COACH_PAD, down))
	await process_frame


## Waits (in game time) until the marker sits inside `zone`.
func _wait_for_marker(bar: Control, zone: Dictionary, needs_reveal: bool = false) -> void:
	for i in range(1200):
		if not is_instance_valid(bar) or not bar.running:
			return
		var inside: bool = bar.marker >= float(zone.from) + 0.01 and bar.marker <= float(zone.to) - 0.01
		if inside and (not needs_reveal or bar.zones_visible()):
			return
		await process_frame


# --- Input ----------------------------------------------------------------------


func _coach_press() -> void:
	if _coach_with_key:
		presses.coach_key += 1
		await press_key(COACH_KEY)
	else:
		presses.coach_pad += 1
		await press_pad(COACH_PAD)


## Pad A on whatever has focus.
func _press_focused(screen: Node) -> void:
	if root.gui_get_focus_owner() == null:
		_problem("%s: nothing has focus, so a pad can't start" % _name(screen))
		var first: Control = _buttons(screen).front() if not _buttons(screen).is_empty() else null
		if first != null:
			first.grab_focus()
	presses.pad_a += 1
	await press_pad(JOY_BUTTON_A)


func _press_button(screen: Node, text: String) -> void:
	await _press_nth(screen, text, 0)


func _press_nth(screen: Node, text: String, nth: int) -> void:
	var matches: Array = _buttons(screen).filter(func(b: Button) -> bool: return b.text.begins_with(text))
	if matches.size() <= nth:
		_problem("%s: no '%s' button" % [_name(screen), text])
		await frames(10)
		return
	await _focus_and_press(screen, matches[nth])


## The day button inside `client_index`'s card (the panel under their name).
func _press_day(planner: Node, client_index: int, day: String) -> void:
	var short: String = main.game.clients[client_index].def.short
	var card: Node = _card_of(planner, short)
	var matches: Array = _buttons(card, true).filter(func(b: Button) -> bool: return b.text == day or b.text == day.left(2)) if card != null else []
	if matches.is_empty():
		_problem("planner: no %s button on %s's card" % [day, short])
		return
	await _focus_and_press(planner, matches[0])


## The nearest panel holding a label that reads `text`.
func _card_of(node: Node, text: String) -> Node:
	if node is Label and (node as Label).text == text:
		var up: Node = node.get_parent()
		while up != null and not up is PanelContainer:
			up = up.get_parent()
		return up
	for child in node.get_children():
		var found: Node = _card_of(child, text)
		if found != null:
			return found
	return null


func _focus_and_press(screen: Node, target: Button) -> void:
	if not await _focus(screen, target):
		_problem("%s: can't reach '%s' with the d-pad" % [_name(screen), target.text])
		target.grab_focus()
	print("INPUT press '%s' on %s" % [target.text, _name(screen)])
	presses.pad_a += 1
	await press_pad(JOY_BUTTON_A)
	# Give the press time to act (a fade, a rebuilt screen) before the next one.
	for i in range(120):
		await process_frame
		if main.screens.current != screen or not is_instance_valid(target):
			break
	if OS.get_cmdline_user_args().has("--trace"):
		print("INPUT   bookings now %s, focus %s" % [str(main.game.clients.map(func(c: RefCounted) -> String: return c.booked_day)), root.gui_get_focus_owner()])


## Moves focus to `target` with d-pad presses along the shortest path through
## the focus neighbours. False when no path exists.
func _focus(_screen: Node, target: Control) -> bool:
	var start: Control = root.gui_get_focus_owner()
	if start == null:
		_problem("%s: nothing has focus to start from" % _name(main.screens.current))
		return false
	if start == target:
		return true
	var came: Dictionary = {start: null}
	var queue: Array = [start]
	while not queue.is_empty():
		var node: Control = queue.pop_front()
		if node == target:
			break
		for side in SIDES:
			var next: Control = node.find_valid_focus_neighbor(side)
			if next != null and not came.has(next):
				came[next] = [node, side]
				queue.append(next)
	if not came.has(target):
		return false
	var path: Array = []
	var step: Control = target
	while came[step] != null:
		path.push_front(came[step][1])
		step = came[step][0]
	for side in path:
		presses.dpad += 1
		await press_pad(SIDES[side])
	return root.gui_get_focus_owner() == target


# --- Explanations -----------------------------------------------------------------


## Moves focus onto the first explained control reachable by d-pad and checks
## that its explanation bubble appears.
func _explain_on(screen: Node, label: String) -> void:
	explained[label] = false
	var start: Control = root.gui_get_focus_owner()
	if start == null:
		_problem("%s: nothing focused to reach explanations from" % label)
		return
	var seen: Dictionary = {start: true}
	var queue: Array = [start]
	var target: Control = null
	while not queue.is_empty() and target == null:
		var node: Control = queue.pop_front()
		for side in SIDES:
			var next: Control = node.find_valid_focus_neighbor(side)
			if next != null and not seen.has(next):
				seen[next] = true
				if next.has_meta(ExplainFocus.WIRED):
					target = next
					break
				queue.append(next)
	if target == null:
		_problem("%s: no explanation reachable with the d-pad" % label)
		return
	var back_to: Control = start
	if not await _focus(screen, target):
		_problem("%s: d-pad path to an explanation failed" % label)
		return
	await frames(3)
	var bubble: bool = screen.get_children().any(func(child: Node) -> bool: return child is PanelContainer and child.z_index == 40)
	explained[label] = bubble
	if not bubble:
		_problem("%s: focusing '%s' showed no explanation" % [label, target.tooltip_text.left(40)])
	await shot("in_explain_" + label)
	await _focus(screen, back_to)


# --- Helpers ------------------------------------------------------------------------


func _buttons(node: Node, include_disabled: bool = false) -> Array:
	var found: Array = []
	if node is Button and (node as Button).is_visible_in_tree() and (include_disabled or not (node as Button).disabled):
		found.append(node)
	for child in node.get_children():
		found.append_array(_buttons(child, include_disabled))
	return found


func _name(node: Node) -> String:
	if node == null:
		return "nothing"
	var script: Script = node.get_script()
	return script.resource_path.get_file().get_basename() if script != null else node.name


func _problem(text: String) -> void:
	if not problems.has(text):
		problems.append(text)
		print("INPUT PROBLEM  ", text)
