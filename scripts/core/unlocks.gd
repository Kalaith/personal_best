extends RefCounted
## Who will train at the shed. A new coach has only the introductory pair;
## everyone else signs up once the shed has a race result that speaks to
## them (a finisher, a sub-five, sub-four or sub-three runner), as their
## catalog entry's `unlock` says. Achievements are earned from marathon
## results and kept for every later season (CareerSave), in
## `GameState.achievements`.
const Balance = preload("res://addons/hatchery/core/balance.gd")


## The achievement `id` from balance.json, or {}.
static func achievement(id: String) -> Dictionary:
	for entry in Balance.list("achievements"):
		if entry.id == id:
			return entry
	return {}


static func ids() -> Array:
	return Balance.list("achievements").map(func(entry: Dictionary) -> String: return entry.id)


## Achievement ids one race result earns, in catalog order.
static func earned_by(result: Dictionary) -> Array:
	var earned: Array = []
	if not bool(result.get("finished", false)):
		return earned
	var minutes: int = int(round(float(result.minutes)))
	for entry in Balance.list("achievements"):
		if not entry.has("under_minutes") or minutes < int(entry.under_minutes):
			earned.append(entry.id)
	return earned


## Adds what `results` earned to the coach's achievements, kept in catalog
## order, and returns only the new ones.
static func record(game: RefCounted, results: Array) -> Array:
	var fresh: Array = []
	for result in results:
		for id in earned_by(result):
			if not game.achievements.has(id) and not fresh.has(id):
				fresh.append(id)
	if fresh.is_empty():
		return fresh
	var all: Array = game.achievements + fresh
	game.achievements = ids().filter(func(id: String) -> bool: return all.has(id))
	return ids().filter(func(id: String) -> bool: return fresh.has(id))


## The achievement a client waits for, or "" when they train from the start.
static func needs(game: RefCounted, client_id: String) -> String:
	var unlock: Dictionary = game.catalog.client(client_id).get("unlock", {})
	return String(unlock.get("achievement", ""))


static func is_open(game: RefCounted, client_id: String) -> bool:
	var need: String = needs(game, client_id)
	return need.is_empty() or game.achievements.has(need)


## Catalog entries of the clients that `achievement_ids` brought to the door.
static func joined_by(game: RefCounted, achievement_ids: Array) -> Array:
	return game.catalog.clients.filter(func(entry: Dictionary) -> bool: return achievement_ids.has(needs(game, entry.id)))
