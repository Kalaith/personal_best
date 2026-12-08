extends RefCounted
## Choosing who trains this season. The catalog holds every candidate; a
## season's roster is the clients picked before week 1, unique, at least one
## and no more than the shed's client capacity. Everyone shares the same
## calendar and race, so nobody joins later. Only clients the shed's record
## has won over (Unlocks) can be picked.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")


## The two-client introduction: Jordan and Peg.
static func intro(game: RefCounted) -> Array:
	return Balance.list("campaign.intro_roster").duplicate()


## How many clients a season can start with: the shed's capacity before any
## purchase (a new season starts with the starting kit only).
static func limit(_game: RefCounted) -> int:
	return Balance.integer("gym.base_capacity")


## "" when `ids` is a roster this season can start with, else why not.
static func problem(game: RefCounted, ids: Array) -> String:
	if ids.is_empty():
		return "Choose at least one client."
	if ids.size() > limit(game):
		return "The shed has room for %d clients." % limit(game)
	var seen: Array = []
	for id in ids:
		if not id is String or game.catalog.client(id).is_empty():
			return "Unknown client."
		if not Unlocks.is_open(game, id):
			return "%s hasn't signed up yet." % game.catalog.client(id).short
		if seen.has(id):
			return "Each client can only be chosen once."
		seen.append(id)
	return ""


## Adds or removes `id` from `ids`; "" when the change is allowed.
static func toggle(game: RefCounted, ids: Array, id: String) -> String:
	if ids.has(id):
		ids.erase(id)
		return ""
	var tried: Array = ids.duplicate()
	tried.append(id)
	var why: String = problem(game, tried)
	if why.is_empty():
		ids.append(id)
	return why


## Starts the season with `ids` in catalog order, so cards always line up the
## same way. False (and nothing changed) when the roster is not allowed.
static func start(game: RefCounted, seed_value: int, ids: Array) -> bool:
	if not problem(game, ids).is_empty():
		return false
	var ordered: Array = game.catalog.clients.map(func(entry: Dictionary) -> String: return entry.id).filter(func(id: String) -> bool: return ids.has(id))
	game.new_game(seed_value, ordered)
	return true
