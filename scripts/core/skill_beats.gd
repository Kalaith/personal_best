extends RefCounted
## The skill minigames: still one coach button, but not the sweeping bar.
## Rhythm (tap on each step or skip), hold (hold to sink, release at depth),
## balance (hold to lift the hips, let go to lower them, stay in the band)
## and tempo (tap each stroke at a steady rate). Each beat carries what its
## control needs to play, and `zones` to grade what the control reports:
## hold reports the depth it was released at; the others report an accuracy
## 0..1, graded against one zone from `skill.good_at` to 1.0.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Beats = preload("res://scripts/core/session_beats.gd")

const KINDS: Array[String] = ["rhythm", "hold", "balance", "tempo"]
const GOOD_TEXT: Dictionary = {
	"rhythm": "Right on the beat.",
	"hold": "Right to depth.",
	"balance": "Hips held in line.",
	"tempo": "Smooth, even strokes.",
}


static func is_skill(kind: String) -> bool:
	return KINDS.has(kind)


## How much faster than normal the client is moving: 1 fresh and easy, more
## when the exercise is hard or they are tired.
static func _speed(pass_seconds: float) -> float:
	return Balance.number("bar.pass_seconds") / maxf(pass_seconds, 0.2)


## 0 fresh .. 1 empty.
static func _tired(energy: float) -> float:
	return 1.0 - clampf(energy / 100.0, 0.0, 1.0)


## The grading zone over an accuracy (0..1).
static func accuracy_zone() -> Array:
	return [{
		"id": "target",
		"label": "",
		"from": Balance.number("skill.good_at"),
		"to": 1.0,
		"perfect_from": Balance.number("skill.perfect_at"),
		"perfect_to": 1.0,
		"color": Beats.ZONE_COLOR,
	}]


## Fills `beat` (from SessionSim._common) for the exercise's skill game.
## `width` is the usual target width (rapport, energy and mood).
static func build(beat: Dictionary, rng: RandomNumberGenerator, def: Dictionary, width: float, energy: float) -> Dictionary:
	var skill: Dictionary = def.skill
	var speed: float = _speed(float(beat.pass_seconds))
	var tired: float = _tired(energy)
	var share: float = width / Balance.number("bar.zone_width")
	match String(def.minigame):
		"rhythm":
			beat["notes"] = _notes(rng, skill, speed)
			beat["window"] = Balance.number("skill.rhythm_window") * share
			beat["zones"] = accuracy_zone()
		"hold":
			var centre: float = float(skill.depth) + rng.randf_range(-0.04, 0.04)
			beat["fill_seconds"] = Balance.number("skill.hold_fill_seconds") / speed
			beat["zones"] = [Beats.zone("target", "Depth", centre, width, Balance.number("bar.perfect_width"), Beats.ZONE_COLOR)]
		"balance":
			beat["seconds"] = float(skill.seconds)
			beat["band"] = Beats.zone("target", "", 0.5, width * Balance.number("skill.balance_band_scale"), 0.0, Beats.ZONE_COLOR)
			beat["wobble"] = float(skill.wobble) * (1.0 + tired) * speed
			beat["wobble_phases"] = [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
			beat["zones"] = accuracy_zone()
		"tempo":
			beat["seconds"] = float(skill.seconds)
			beat["band"] = Beats.zone("target", "", float(skill.rate), width * Balance.number("skill.tempo_band_scale"), 0.0, Beats.ZONE_COLOR)
			beat["drift"] = Balance.number("skill.tempo_drift") * tired
			beat["drift_phase"] = rng.randf() * TAU
			beat["zones"] = accuracy_zone()
	return beat


## Note times in seconds from the start: an even step with, now and then,
## a quick double (skipping) that comes in half the gap.
static func _notes(rng: RandomNumberGenerator, skill: Dictionary, speed: float) -> Array:
	var gap: float = float(skill.gap) / speed
	var count: int = int(skill.notes)
	var at: float = Balance.number("skill.rhythm_lead_in")
	var notes: Array = []
	for i in range(count):
		notes.append(at)
		var quick: bool = i < count - 2 and rng.randf() < float(skill.doubles)
		at += gap * (0.5 if quick else 1.0)
	return notes


## What went wrong on a missed skill beat, in a few words.
static func miss_text(beat: Dictionary, position: float) -> String:
	match String(beat.kind):
		"rhythm":
			return "Off the beat." if position > 0.0 else "Lost the rhythm."
		"hold":
			if position <= 0.0:
				return "No rep: hold to lower."
			return "Too shallow." if position < float(beat.zones[0].from) else "Too deep: lost the brace."
		"balance":
			return "Hips drifted out of line."
		"tempo":
			return "Stroke rate wandered."
	return "Missed."
