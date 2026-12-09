extends RefCounted
## The first-session introduction: three practice presses on the real sliding
## bar before the first coached session. Stop in a target, push on green, hold
## back on red. A step repeats until it is right (or after a few tries, moves
## on with the answer shown), and nothing here touches the season.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const Beats = preload("res://scripts/core/session_beats.gd")

## Tries before a step moves on anyway, showing what was right.
const MAX_TRIES: int = 3

var steps: Array = []
var index: int = 0
var tries: int = 0


func _init() -> void:
	var perfect: float = Balance.number("bar.perfect_width")
	steps = [
		{
			"id": "target",
			"title": "Stop in the target",
			"instruction": "Stop in the green zone. The middle is Perfect.",
			"signal": "green",
			"zones": [Beats.zone("target", "", 0.62, 0.22, perfect, Beats.ZONE_COLOR)],
			"pass_seconds": Balance.number("bar.pass_seconds") * 1.2,
			"right": "target",
			"praise": "That's it: every call is one stop.",
			"retry": "Wait for the green zone.",
		},
		{
			"id": "green",
			"title": "Read the signal",
			"instruction": "Green: fresh. Push (orange, right).",
			"signal": "green",
			"zones": Beats.peak(),
			"pass_seconds": Balance.number("bar.pass_seconds"),
			"right": "push",
			"praise": "Right: fresh means push.",
			"retry": "Green: stop in Push, orange, right.",
		},
		{
			"id": "red",
			"title": "Hold back on red",
			"instruction": "Red: overreaching. Hold back (blue, left).",
			"signal": "red",
			"zones": Beats.peak(),
			"pass_seconds": Balance.number("bar.pass_seconds"),
			"right": "hold",
			"praise": "Right: holding back protects them.",
			"retry": "Red: stop in Hold back, blue, left.",
		},
	]


func done() -> bool:
	return index >= steps.size()


func step() -> Dictionary:
	return steps[index] if not done() else {}


## Grades a stop at `position` (0..1): {right, moved_on, text, tone}.
func press(position: float) -> Dictionary:
	var current: Dictionary = step()
	var hit: Dictionary = Beats.hit(current.zones, position)
	tries += 1
	var right: bool = hit.zone_id == current.right
	var outcome: Dictionary = {"right": right, "moved_on": false, "text": current.praise if right else current.retry, "tone": "good" if right else "warn"}
	if right or tries >= MAX_TRIES:
		if not right:
			outcome.moved_on = true
			outcome.text = current.retry + " Let's move on."
		index += 1
		tries = 0
	return outcome
