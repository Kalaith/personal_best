extends RefCounted
## Who will train at the shed. A new coach has only the introductory pair;
## everyone else signs up once the shed has a race result that speaks to
## them (a finisher, a sub-five, sub-four or sub-three runner) and the kit
## they want to train with, as their catalog entry's `unlock` says.
## Achievements are earned from marathon results and kit is kept from
## purchases; both last every later season (CareerSave), in
## `GameState.achievements` and `GameState.kit`.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Achievements = preload("res://addons/hatchery/core/achievements.gd")

static var _list: Achievements = null


## The toolkit catalog over balance.json's achievements, easiest first.
## Catalog._check_achievements checks the entries; this only reads them.
static func list() -> Achievements:
	if _list == null:
		_list = Achievements.new(Balance.list("achievements"))
	return _list


## The achievement `id` from balance.json, or {}.
static func achievement(id: String) -> Dictionary:
	return list().entry(id)


## A copy: callers may keep it as an earned list, which `earn` changes.
static func ids() -> Array:
	return list().ids.duplicate()


## Achievement ids one race result earns, in catalog order.
static func earned_by(result: Dictionary) -> Array:
	var earned: Array = []
	if not bool(result.get("finished", false)):
		return earned
	var minutes: int = int(round(float(result.minutes)))
	for id in list().ids:
		var entry: Dictionary = list().entry(id)
		if not entry.has("under_minutes") or minutes < int(entry.under_minutes):
			earned.append(entry.id)
	return earned


## Adds what `results` earned to the coach's achievements, kept in catalog
## order, and returns only the new ones.
static func record(game: RefCounted, results: Array) -> Array:
	var met: Array = []
	for result in results:
		met.append_array(earned_by(result))
	return list().earn(game.achievements, met)


## The achievement a client waits for, or "" when they train from the start.
static func needs(game: RefCounted, client_id: String) -> String:
	var unlock: Dictionary = game.catalog.client(client_id).get("unlock", {})
	return String(unlock.get("achievement", ""))


## The shop item a client waits for, or "".
static func kit_needed(game: RefCounted, client_id: String) -> String:
	var unlock: Dictionary = game.catalog.client(client_id).get("unlock", {})
	return String(unlock.get("kit", ""))


static func is_open(game: RefCounted, client_id: String) -> bool:
	return conditions(game, client_id).all(func(condition: Dictionary) -> bool: return condition.met)


## What a client is waiting for: [{kind: "result" or "kit", id, text, met}],
## empty for the introductory pair.
static func conditions(game: RefCounted, client_id: String) -> Array:
	var result: Array = []
	var need: String = needs(game, client_id)
	if not need.is_empty():
		result.append({"kind": "result", "id": need, "text": String(achievement(need).describe), "met": game.achievements.has(need)})
	var item: String = kit_needed(game, client_id)
	if not item.is_empty():
		var met: bool = game.kit.has(item) or game.owned.has(item)
		result.append({"kind": "kit", "id": item, "text": "%s in the shed" % game.catalog.equipment_name(item), "met": met})
	return result


## Catalog entries of clients who have signed up but not been welcomed yet.
static func newly_open(game: RefCounted) -> Array:
	return game.catalog.clients.filter(func(entry: Dictionary) -> bool: return entry.has("unlock") and not game.announced.has(entry.id) and is_open(game, entry.id))


## Remembers that `entries` were welcomed, so they are not again.
static func announce(game: RefCounted, entries: Array) -> void:
	for entry in entries:
		if not game.announced.has(entry.id):
			game.announced.append(entry.id)


## Catalog entries of clients won over by the shed's results who only wait
## for their kit.
static func waiting_on_kit_only(game: RefCounted) -> Array:
	return game.catalog.clients.filter(func(entry: Dictionary) -> bool:
		var open: Array = conditions(game, entry.id).filter(func(condition: Dictionary) -> bool: return not condition.met)
		return open.size() == 1 and open[0].kind == "kit")


## Clients still waiting for the shop item `id`.
static func waiting_for_kit(game: RefCounted, id: String) -> Array:
	return game.catalog.clients.filter(func(entry: Dictionary) -> bool: return kit_needed(game, entry.id) == id and not game.kit.has(id) and not game.owned.has(id))
