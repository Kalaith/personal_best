extends RefCounted
## The campaign save: one JSON file under user://, written at the weekly
## planner. Leaving mid-week replays that week from its start; every roll is
## seeded by week, so it plays out the same way given the same choices.
const JsonSave = preload("res://addons/hatchery/storage/json_save.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")
const DataRules = preload("res://addons/hatchery/core/data_rules.gd")
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const RoutineRules = preload("res://scripts/core/routine_rules.gd")

const PATH: String = "user://personal_best_save.json"
const VERSION: int = 1
## Upper bound for money and reputation points, far above any season.
const MAX_AMOUNT: int = 100000000

var store: JsonSave
var catalog: Catalog
## Why the last save file was refused, for checks and the log.
var errors: Array[String] = []


## `path` is only changed by checks, which keep to their own files.
func _init(source: Catalog, path: String = PATH) -> void:
	catalog = source
	store = JsonSave.new(path, VERSION, _valid)
	store.schema_key = "schema_version"
	store.noun = "the season save"


func has_save() -> bool:
	return not load_data().is_empty()


## The saved campaign (as GameState.to_dict) or {} when there is none.
func load_data() -> Dictionary:
	var data: Dictionary = store.load_data()
	return data.get("game", {}) if not data.is_empty() else {}


func save(game_data: Dictionary) -> bool:
	return store.save_data({"schema_version": VERSION, "game": game_data})


func last_error() -> String:
	return store.last_error


## Removes the season and every copy kept beside it, for a new coach. False
## (with `last_error`) if a file could not be removed.
func clear() -> bool:
	for suffix in ["", AtomicFile.BAK, AtomicFile.TMP, AtomicFile.PREVIOUS]:
		var file: String = store.path + suffix
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) != OK:
			store.last_error = "Could not clear the season save."
			return false
	return true


## Shape, bounds and coherence: everything GameState.restore and the screens
## rely on, checked with the catalog's own constraints.
func _valid(data: Dictionary) -> bool:
	errors = []
	if not data.get("game") is Dictionary:
		errors.append("save: no game")
		return false
	var game: Dictionary = data.game
	var rules := DataRules.new(errors, "save")
	var weeks: int = Balance.integer("campaign.weeks")
	rules.one_of(game, "phase", ["intake", "planner", "done"])
	rules.integer_between(game, "week", 1, weeks)
	rules.integer_between(game, "cash", 0, MAX_AMOUNT)
	rules.integer_between(game, "rep_points", 0, MAX_AMOUNT)
	rules.integer(game, "seed")
	rules.one_of(game, "weather", Balance.list("weather.kinds").map(func(kind: Dictionary) -> String: return kind.id))
	for key in ["owned", "pending", "notes"]:
		rules.list(game, key)
	if rules.list(game, "clients", false):
		rules.unique_ids(game.clients)
		if (game.clients as Array).size() > _capacity(game):
			rules.fail("more clients than the shed holds")
		rules.integer_between(game, "intake_done", 0, (game.clients as Array).size())
	if not errors.is_empty():
		return false
	_check_kit(rules, game)
	for note in game.notes:
		if not note is String:
			rules.fail("notes must be text")
	var phase: String = game.phase
	var week: int = int(game.week)
	var intake_done: int = int(game.intake_done)
	var count: int = (game.clients as Array).size()
	if phase == "intake" and week != 1:
		rules.fail("intake happens in week 1")
	if phase != "intake" and intake_done != count:
		rules.fail("every client finishes intake before the planner")
	# Weeks already resolved: their readiness and mini goals are on record.
	var finished: int = 0
	if phase == "planner":
		finished = week - 1
	elif phase == "done":
		finished = weeks
	for index in range(count):
		var routine_needed: bool = phase != "intake" or index < intake_done
		_check_client(rules, game.clients[index], phase, finished, routine_needed)
	return errors.is_empty()


## Starting kit and purchases: known, not doubled, and only buyable items pending.
func _check_kit(rules: DataRules, game: Dictionary) -> void:
	var seen: Array = []
	for id in game.owned + game.pending:
		if not id is String or (not catalog.shop_items.has(id) and not catalog.starting_equipment.any(func(item: Dictionary) -> bool: return item.id == id)):
			rules.fail("unknown equipment " + str(id))
		elif seen.has(id):
			rules.fail("equipment listed twice: " + str(id))
		seen.append(id)
	for id in game.pending:
		if id is String and (not catalog.shop_items.has(id) or bool(catalog.shop_items[id].get("future", false))):
			rules.fail("pending item is not for sale: " + str(id))
	if not (game.pending as Array).is_empty() and (game.phase == "done" or int(game.week) >= Balance.integer("campaign.weeks")):
		rules.fail("a delivery is pending after the last week")


func _check_client(rules: DataRules, entry: Variant, phase: String, finished: int, routine_needed: bool) -> void:
	if not entry is Dictionary or catalog.client(str(entry.get("id"))).is_empty():
		rules.fail("unknown client")
		return
	var def: Dictionary = catalog.client(entry.id)
	var check: DataRules = rules.at("save.clients[%s]" % entry.id)
	for key in ["fatigue", "motivation", "rapport"]:
		check.number_between(entry, key, 0.0, 100.0)
	check.integer_between(entry, "injured_weeks", 0, 1)
	check.integer_between(entry, "sessions_done", 0, Balance.integer("campaign.weeks") * 2)
	for key in ["fees_paid", "bonuses_paid"]:
		check.integer_between(entry, key, 0, MAX_AMOUNT)
	for key in ["trained_this_week", "new_injury"]:
		check.boolean(entry, key)
	for key in ["routine", "milestones", "readiness_history"]:
		check.list(entry, key)
	check.object(entry, "event_result")
	if not entry.get("routine_block") is String:
		check.fail("routine_block must be text")
	elif not (entry.routine_block as String).is_empty() and not Balance.list("campaign.blocks").any(func(block: Dictionary) -> bool: return block.id == entry.routine_block):
		check.fail("unknown routine_block " + str(entry.routine_block))
	if not entry.get("booked_day") is String:
		check.fail("booked_day must be text")
	elif not (entry.booked_day as String).is_empty() and (phase == "intake" or not (def.available_days as Array).has(entry.booked_day)):
		check.fail("can't be booked on " + str(entry.booked_day))
	if check.object(entry, "attributes"):
		if (entry.attributes as Dictionary).size() != Catalog.ATTRIBUTES.size():
			check.fail("attributes must be exactly " + ", ".join(Catalog.ATTRIBUTES))
		for attribute in Catalog.ATTRIBUTES:
			check.number_between(entry.attributes, attribute, 0.0, 100.0)
	if entry.get("routine") is Array:
		_check_routine(check, entry.routine, routine_needed)
	if entry.get("readiness_history") is Array:
		if (entry.readiness_history as Array).size() != finished:
			check.fail("readiness history must cover %d weeks" % finished)
		for value in entry.readiness_history:
			if not DataRules.finite(value) or float(value) < 0.0 or float(value) > 100.0:
				check.fail("readiness history must be numbers from 0 to 100")
	if entry.get("milestones") is Array:
		_check_milestones(check, entry.milestones, finished)
	if entry.get("event_result") is Dictionary:
		_check_result(check, entry.event_result, entry.id, phase == "done")


## The same bounds the catalog puts on suggested routines: at most
## RoutineRules.MAX_ENTRIES exercises, each once, sets and load in range.
func _check_routine(check: DataRules, routine: Array, needed: bool) -> void:
	if needed and routine.is_empty():
		check.fail("routine is empty after intake")
	if routine.size() > RoutineRules.MAX_ENTRIES:
		check.fail("routine has more than %d exercises" % RoutineRules.MAX_ENTRIES)
	var used: Array = []
	for item in routine:
		if not item is Dictionary or not catalog.exercises.has(item.get("exercise")):
			check.fail("bad routine entry")
			continue
		var def: Dictionary = catalog.exercises[item.exercise]
		if used.has(item.exercise):
			check.fail("routine lists %s twice" % item.exercise)
		used.append(item.exercise)
		var amount: String = "kg" if def.load_kind == "kg" else "load"
		if (item as Dictionary).size() != 3 or not item.has(amount) or not item.has("sets"):
			check.fail("routine entry %s must be exercise, sets and %s" % [item.exercise, amount])
			continue
		check.integer_between(item, "sets", int(def.sets.min), int(def.sets.max))
		if amount == "kg":
			var step: int = maxi(int(def.kg.step), 1)
			if check.integer_between(item, "kg", int(def.kg.min), int(def.kg.max)) and (int(item.kg) - int(def.kg.min)) % step != 0:
				check.fail("%s weight must be in %d kg steps" % [item.exercise, step])
		else:
			check.one_of(item, "load", Catalog.LOADS)


## One result per mini goal already tested, in week order.
func _check_milestones(check: DataRules, milestones: Array, finished: int) -> void:
	var expected: Array = Balance.list("milestones").filter(func(milestone: Dictionary) -> bool: return int(milestone.week) <= finished)
	if milestones.size() != expected.size():
		check.fail("mini goal results must cover %d tests" % expected.size())
		return
	for index in range(milestones.size()):
		var result: Variant = milestones[index]
		var week: int = int(expected[index].week)
		if not result is Dictionary or not DataRules.integer_in(result.get("week"), week, week):
			check.fail("mini goal results out of order")
			continue
		check.boolean(result, "passed")
		check.text(result, "name")
		check.number_between(result, "threshold", 0.0, 100.0)
		check.number(result, "readiness")


## A race result exists only once the season is done, with everything the
## race and finale screens read.
func _check_result(check: DataRules, result: Dictionary, client_id: String, done: bool) -> void:
	if not done:
		if not result.is_empty():
			check.fail("a race result before race day")
		return
	if result.get("client") != client_id:
		check.fail("race result belongs to another client")
	for key in ["achieved", "finished", "withdrew", "niggle"]:
		check.boolean(result, key)
	for key in ["client_name", "goal", "time", "predicted", "advice"]:
		check.text(result, key)
	for key in ["minutes", "readiness", "race_readiness", "race_fatigue", "spread", "swing", "predicted_minutes", "goal_minutes", "cutoff_minutes"]:
		check.number(result, key)
	for key in ["position", "field", "withdrew_km", "bonus", "rep_change", "fees", "bonuses"]:
		check.integer(result, key)
	for key in ["moments", "explain"]:
		if check.list(result, key, false):
			for line in result[key]:
				if not line is String:
					check.fail(key + " must be text")


## Clients the saved shed holds: the base plus what its kit adds.
func _capacity(game: Dictionary) -> int:
	var total: int = Balance.integer("gym.base_capacity")
	if game.get("owned") is Array:
		for id in game.owned:
			if id is String and catalog.shop_items.has(id):
				total += int(catalog.shop_items[id].get("clients", 0))
	return total
