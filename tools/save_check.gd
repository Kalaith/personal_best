extends SceneTree
## Headless checks of the season save on its own files under user://checks/,
## never the player's save:
##
##     godot --headless --path . --script res://tools/save_check.gd
##
## - a season saved at the planner and loaded again plays the same next week
##   (and a finished season reloads to the same results without paying again);
## - malformed saves are refused, both when saving and when loading;
## - a damaged primary file recovers from its backup;
## - an injected write failure loses nothing and spends nothing;
## - an order placed in the last week is refused, so no money goes missing;
## - the coaching record keeps what race results earned, refuses unknown
##   achievements, and only signed-up clients can start a season.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const AtomicFile = preload("res://addons/hatchery/storage/atomic_file.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const GameState = preload("res://scripts/core/game_state.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const SessionSim = preload("res://scripts/core/session_sim.gd")
const SessionReport = preload("res://scripts/core/session_report.gd")
const WeekRules = preload("res://scripts/core/week_rules.gd")
const RoutineRules = preload("res://scripts/core/routine_rules.gd")
const ShopRules = preload("res://scripts/core/shop_rules.gd")
const CareerSave = preload("res://scripts/core/career_save.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const RosterRules = preload("res://scripts/core/roster_rules.gd")

const FOLDER: String = "user://checks"
const PATH: String = FOLDER + "/save_check.json"
const CAREER_PATH: String = FOLDER + "/career_check.json"
const SUFFIXES: Array[String] = ["", ".tmp", ".bak", ".corrupt", ".previous"]

var _catalog := Catalog.new()
var _failures: int = 0
var _passes: int = 0


func _initialize() -> void:
	if not _catalog.load_all():
		for error in _catalog.errors:
			print("DATA  ", error)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_check_round_trip()
	_check_finished_season()
	_check_malformed()
	_check_backup_recovery()
	_check_write_failure()
	_check_late_order()
	_check_career()
	_clean()
	print("save_check: %d passed, %d failed" % [_passes, _failures])
	quit(1 if _failures > 0 else 0)


# --- Cases -------------------------------------------------------------------


## Save at the start of week 5, load into a fresh game, play week 5 on both.
func _check_round_trip() -> void:
	_clean()
	var game: GameState = _season(31)
	_play_until(game, 5)
	var save := SaveGame.new(_catalog, PATH)
	_check(save.save(game.to_dict()), "round trip: saving a season under way (%s)" % save.last_error())
	var loaded: Dictionary = save.load_data()
	_check(not loaded.is_empty(), "round trip: the save loads back (%s)" % save.last_error())
	var copy := GameState.new(_catalog)
	copy.restore(loaded)
	_check(_same(game.to_dict(), copy.to_dict()), "round trip: the loaded season matches what was saved")
	var first: Dictionary = _play_week(game)
	var second: Dictionary = _play_week(copy)
	_check(_same(first, second), "round trip: the next week plays out the same after loading")
	_check(_same(game.to_dict(), copy.to_dict()), "round trip: both seasons reach the same next week")


## A done season saves, reloads and rebuilds its results with no money moving.
func _check_finished_season() -> void:
	_clean()
	var game: GameState = _season(47)
	_play_until(game, 99)
	_check(game.phase == "done", "finished season: the marathon was run")
	var save := SaveGame.new(_catalog, PATH)
	_check(save.save(game.to_dict()), "finished season: saving it (%s)" % save.last_error())
	var copy := GameState.new(_catalog)
	var loaded: Dictionary = save.load_data()
	_check(not loaded.is_empty(), "finished season: it loads back (%s)" % save.last_error())
	if loaded.is_empty():
		return
	copy.restore(loaded)
	var cash: int = copy.cash
	var results: Array = copy.clients.map(func(state: RefCounted) -> Dictionary: return state.event_result)
	_check(results.all(func(result: Dictionary) -> bool: return not result.is_empty()), "finished season: every client has a race result")
	_check(copy.cash == cash and copy.cash == game.cash, "finished season: reopening the results pays nothing again")
	for index in range(results.size()):
		_check(String(results[index].time) == String(game.clients[index].event_result.time), "finished season: %s's time survives the reload" % game.clients[index].id)


## Each broken save must be refused when saved and when found on disk.
func _check_malformed() -> void:
	var game: GameState = _season(53)
	_play_until(game, 3)
	var good: Dictionary = game.to_dict()
	var cases: Dictionary = {
		"routine with 999 sets and no load": func(data: Dictionary) -> void: data.clients[0].routine = [{"exercise": "easy_run", "sets": 999}],
		"routine with an unknown exercise": func(data: Dictionary) -> void: data.clients[0].routine[0].exercise = "moon_walk",
		"routine with sets out of range": func(data: Dictionary) -> void: data.clients[0].routine[0].sets = 9,
		"routine with an extra field": func(data: Dictionary) -> void: data.clients[0].routine[0]["bonus"] = 1,
		"routine with a weight off its steps": func(data: Dictionary) -> void: _set_kg(data, 1.0),
		"routine listing one exercise twice": func(data: Dictionary) -> void: data.clients[0].routine.append(data.clients[0].routine[0].duplicate()),
		"routine emptied after intake": func(data: Dictionary) -> void: data.clients[0].routine = [],
		"two clients with one id": func(data: Dictionary) -> void: data.clients[1].id = data.clients[0].id,
		"an unknown client": func(data: Dictionary) -> void: data.clients[0].id = "stranger",
		"intake in week 5": func(data: Dictionary) -> void:
			data.phase = "intake"
			data.week = 5,
		"planner before intake finished": func(data: Dictionary) -> void: data.intake_done = 0,
		"a week past the season": func(data: Dictionary) -> void: data.week = 13,
		"negative cash": func(data: Dictionary) -> void: data.cash = -5,
		"unknown weather": func(data: Dictionary) -> void: data.weather = "snow",
		"booked on a day the client can't make": func(data: Dictionary) -> void: data.clients[0].booked_day = "Sun",
		"an attribute missing": func(data: Dictionary) -> void: data.clients[0].attributes.erase("pace"),
		"an attribute over 100": func(data: Dictionary) -> void: data.clients[0].attributes.pace = 140.0,
		"readiness history the wrong length": func(data: Dictionary) -> void: data.clients[0].readiness_history.append(50.0),
		"a race result before race day": func(data: Dictionary) -> void: data.clients[0].event_result = {"achieved": true},
		"equipment owned twice": func(data: Dictionary) -> void: data.owned.append(data.owned[0]),
		"a delivery due after the last week": func(data: Dictionary) -> void:
			data.week = 12
			data.clients.map(func(client: Dictionary) -> void: client.readiness_history.resize(11))
			data.pending = [_buyable()],
		"injured for ten weeks": func(data: Dictionary) -> void: data.clients[0].injured_weeks = 10,
	}
	var save := SaveGame.new(_catalog, PATH)
	_check(save.store.accepts({"schema_version": SaveGame.VERSION, "game": good}), "malformed: the unbroken save is accepted (%s)" % ", ".join(save.errors))
	for name in cases:
		_clean()
		var data: Dictionary = JSON.parse_string(JSON.stringify(good))
		(cases[name] as Callable).call(data)
		_check(not save.save(data), "malformed: refused to save %s" % name)
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema_version": SaveGame.VERSION, "game": data}))
		file.close()
		_check(save.load_data().is_empty(), "malformed: refused to load %s" % name)


## A damaged primary falls back to the previous good save, kept as .bak.
func _check_backup_recovery() -> void:
	_clean()
	var game: GameState = _season(61)
	_play_until(game, 2)
	var save := SaveGame.new(_catalog, PATH)
	var earlier: Dictionary = game.to_dict()
	_check(save.save(earlier), "backup: first save")
	_play_week(game)
	_check(save.save(game.to_dict()), "backup: second save")
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{\"schema_version\": 1, \"game\": {\"phase\": \"pla")
	file.close()
	var loaded: Dictionary = save.load_data()
	_check(not loaded.is_empty() and save.store.recovered, "backup: a damaged primary recovers (%s)" % save.last_error())
	_check(_same(loaded, earlier), "backup: the recovered season is the previous good save")
	_check(save.save(loaded), "backup: saving again after recovery (%s)" % save.last_error())
	_check(FileAccess.file_exists(PATH + AtomicFile.CORRUPT), "backup: the damaged file is kept as .corrupt")


## A folder where the staged file goes makes every write fail. The season in
## memory and on disk must be untouched, and a purchase must be undone.
func _check_write_failure() -> void:
	_clean()
	var game: GameState = _season(71)
	_play_until(game, 3)
	var save := SaveGame.new(_catalog, PATH)
	_check(save.save(game.to_dict()), "write failure: the season saves before the fault")
	var on_disk: Dictionary = save.load_data()
	DirAccess.make_dir_absolute(PATH + AtomicFile.TMP)
	var before: Dictionary = game.to_dict()
	_check(not save.save(game.to_dict()), "write failure: the injected fault makes saving fail")
	_check(not save.last_error().is_empty(), "write failure: the failure says why")
	_check(_same(game.to_dict(), before), "write failure: the season in memory is unchanged")
	var item: String = _buyable()
	_check(not item.is_empty(), "write failure: something is for sale to test with")
	var cash: int = game.cash
	if ShopRules.buy(game, item) and not save.save(game.to_dict()):
		ShopRules.refund(game, item)
	_check(game.cash == cash and not game.pending.has(item), "write failure: a purchase that couldn't be saved spends nothing")
	_check(_same(save.load_data(), on_disk), "write failure: the save on disk is the last good one")
	DirAccess.remove_absolute(PATH + AtomicFile.TMP)
	_check(save.save(game.to_dict()), "write failure: retrying after the fault clears saves (%s)" % save.last_error())
	_check(_same(save.load_data(), game.to_dict()), "write failure: the retried save holds the season")


## Week 12 orders could never arrive, so they are refused before money moves.
func _check_late_order() -> void:
	var game: GameState = _season(83)
	_play_until(game, Balance.integer("campaign.weeks"))
	var item: String = ""
	for id in game.catalog.shop_order:
		if not ShopRules.is_future(game, id) and not game.owns(id) and not game.pending.has(id):
			item = id
			break
	game.cash = 100000
	var cash: int = game.cash
	_check(not ShopRules.problem(game, item).is_empty(), "late order: the last week refuses an order (%s)" % ShopRules.problem(game, item))
	_check(not ShopRules.buy(game, item) and game.cash == cash, "late order: no money is taken")


## A new coach starts with nothing and the introductory pair; a sub-four
## finish earns every easier result too, but Dev also waits for his
## treadmill, which then stays for later seasons. The record survives a
## reload and refuses unknown achievements and kit.
func _check_career() -> void:
	_clean()
	var game := GameState.new(_catalog)
	game.new_game(5)
	_check(game.cash == 0, "career: a new season starts with no money")
	_check(not RosterRules.problem(game, ["hannah"]).is_empty(), "career: a client who hasn't signed up can't start a season")
	_check(RosterRules.problem(game, RosterRules.intro(game)).is_empty(), "career: the introductory pair can always start")
	var earned: Array = Unlocks.record(game, [{"finished": true, "minutes": 238.4}, {"finished": false, "minutes": 400.0}])
	_check(earned == ["finish", "sub5", "sub4"], "career: a 3:58 finish earns finish, sub5 and sub4 (got %s)" % str(earned))
	_check(Unlocks.record(game, [{"finished": true, "minutes": 330.0}]).is_empty(), "career: an easier result earns nothing new")
	_check(not Unlocks.is_open(game, "dev"), "career: Dev waits for a treadmill even after a sub-five")
	game.pending = ["treadmill"]
	_check(game.keep_kit() and Unlocks.is_open(game, "dev") and not Unlocks.is_open(game, "hannah"), "career: a treadmill on order signs up Dev, but not Hannah")
	_check(not Unlocks.is_open(game, "jordan"), "career: Jordan still waits for a squat rack")
	game.new_game(6)
	_check(game.owns("treadmill") and game.cash == 0, "career: the next season opens with the treadmill and no money")
	var store := CareerSave.new(_catalog, CAREER_PATH)
	_check(store.save(game), "career: the record saves (%s)" % store.last_error())
	var back := GameState.new(_catalog)
	CareerSave.new(_catalog, CAREER_PATH).load_into(back)
	_check(back.achievements == game.achievements and back.kit == game.kit, "career: the record loads back the same")
	var season := SaveGame.new(_catalog, PATH)
	_check(season.save(game.to_dict()) and season.save(game.to_dict()), "new coach: a season and its backup are on disk")
	_check(season.clear() and not season.store.exists() and season.load_data().is_empty(), "new coach: the season save and its backup are gone")
	var fresh := GameState.new(_catalog)
	CareerSave.new(_catalog, CAREER_PATH).load_into(fresh)
	fresh.new_coach()
	_check(store.save(fresh), "new coach: the cleared record saves (%s)" % store.last_error())
	var reopened := GameState.new(_catalog)
	CareerSave.new(_catalog, CAREER_PATH).load_into(reopened)
	reopened.new_game(7)
	_check(reopened.kit.is_empty() and reopened.achievements.is_empty() and not reopened.owns("treadmill"), "new coach: the next launch has no kit or results")
	_check(not Unlocks.is_open(reopened, "dev") and RosterRules.intro(reopened).size() == 2, "new coach: only the introductory pair can sign up")
	game.achievements = ["finish", "olympics"]
	_check(not store.save(game), "career: an unknown achievement is refused")
	game.achievements = ["finish", "finish"]
	_check(not store.save(game), "career: an achievement listed twice is refused")
	game.achievements = []
	game.kit = ["jetpack"]
	_check(not store.save(game), "career: unknown kit is refused")
	for suffix in SUFFIXES:
		if FileAccess.file_exists(CAREER_PATH + suffix):
			DirAccess.remove_absolute(CAREER_PATH + suffix)


# --- Playing -----------------------------------------------------------------


## A new season past intake, at the start of week 1 like the planner sees it.
func _season(seed_value: int) -> GameState:
	var game := GameState.new(_catalog)
	game.new_game(seed_value)
	for state in game.clients:
		state.routine = RoutineRules.suggested(state, game.block().id, game)
		state.routine_block = game.block().id
	game.intake_done = game.clients.size()
	game.phase = "planner"
	WeekRules.begin_week(game)
	return game


func _play_until(game: GameState, week: int) -> void:
	while game.phase == "planner" and game.week < week:
		_play_week(game)


## One week from the planner to the next planner, as main.gd walks it.
func _play_week(game: GameState) -> Dictionary:
	for state in game.clients:
		if state.routine_block != game.block().id:
			state.routine = RoutineRules.suggested(state, game.block().id, game)
			state.routine_block = game.block().id
		for day in state.def.available_days:
			if WeekRules.book(game, state, day):
				break
	for state in WeekRules.sessions(game):
		var sim := SessionSim.new(game, state, state.booked_day)
		var press: float = 0.35
		while not sim.done:
			sim.press(press, true)
			press = fmod(press + 0.27, 1.0)
		SessionReport.apply(sim)
	var summary: Dictionary = WeekRules.end_week(game)
	if game.phase == "planner":
		summary["arrived"] = WeekRules.begin_week(game)
	return summary


# --- Helpers -----------------------------------------------------------------


func _buyable() -> String:
	for id in _catalog.shop_order:
		if not bool(_catalog.shop_items[id].get("future", false)) and int(_catalog.shop_items[id].reputation) <= 1:
			return id
	return ""


## Moves the first weighted routine entry off its kg steps.
func _set_kg(data: Dictionary, offset: float) -> void:
	for client in data.clients:
		for entry in client.routine:
			if entry.has("kg"):
				entry.kg = float(entry.kg) + offset
				return
	data.clients[0].routine[0]["kg"] = 7.5


## Equal once both have been through JSON, as the save file puts them.
## JSON keeps about 15 significant digits, so numbers match to 1e-9.
func _same(a: Variant, b: Variant) -> bool:
	return _close(JSON.parse_string(JSON.stringify(a)), JSON.parse_string(JSON.stringify(b)))


func _close(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) <= 1e-9 * maxf(1.0, absf(float(a)))
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for key in a:
			if not (b as Dictionary).has(key) or not _close(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for index in range((a as Array).size()):
			if not _close(a[index], b[index]):
				return false
		return true
	return typeof(a) == typeof(b) and a == b


func _clean() -> void:
	for suffix in SUFFIXES:
		var path: String = PATH + suffix
		if DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _check(ok: bool, message: String) -> void:
	if ok:
		_passes += 1
	else:
		_failures += 1
		print("FAIL  ", message)
