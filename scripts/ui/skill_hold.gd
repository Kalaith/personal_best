extends "res://scripts/ui/skill_game.gd"
## Hold and release (barbell squat): hold the coach button and the client
## sinks; let go inside the depth band. Past the end of the gauge they bottom
## out (too deep); never pressing within a few seconds is no rep.

const WAIT_SECONDS: float = 4.0

var depth: float = 0.0
var _released_at: float = -1.0
var _pressed_once: bool = false


func _begin() -> void:
	depth = 0.0
	_released_at = -1.0
	_pressed_once = false


func _pressed() -> void:
	_pressed_once = true


func _released() -> void:
	if depth > 0.0:
		finish(depth)


func _tick(delta: float) -> void:
	if held:
		# Slow at the top, quicker as they drop: the band comes up fast.
		var rate: float = (0.6 + depth * 0.9) / float(beat.fill_seconds)
		depth = minf(depth + rate * delta, 1.0)
		if depth >= 1.0:
			finish(1.0)
	elif not _pressed_once and elapsed > WAIT_SECONDS:
		finish(0.0)


func pose_phase() -> float:
	return clampf(depth, 0.0, 1.0) * 0.5


func _paint(area: Rect2) -> void:
	var bar := Rect2(area.position + Vector2(10, 40), Vector2(area.size.x - 20, 36))
	draw_rect(bar, Color("2a221d"))
	var zone: Dictionary = beat.zones[0]
	var band := Rect2(bar.position + Vector2(bar.size.x * float(zone.from), 0), Vector2(bar.size.x * (float(zone.to) - float(zone.from)), bar.size.y))
	draw_rect(band, Color(Style.GREEN, 0.5))
	var core := Rect2(bar.position + Vector2(bar.size.x * float(zone.perfect_from), 0), Vector2(bar.size.x * (float(zone.perfect_to) - float(zone.perfect_from)), bar.size.y))
	draw_rect(core, Color(Style.GREEN.lightened(0.35), 0.9))
	var fill := Rect2(bar.position, Vector2(bar.size.x * depth, bar.size.y))
	draw_rect(fill.grow_individual(0, -10, 0, -10), Color(Style.PAPER, 0.85))
	var x: float = bar.position.x + bar.size.x * depth
	draw_line(Vector2(x, bar.position.y - 6), Vector2(x, bar.end.y + 6), Color.WHITE, 4.0)
	draw_rect(Rect2(bar.end.x - 10, bar.position.y, 10, bar.size.y), Color(Style.RED, 0.7))
	_text(Vector2(bar.position.x, bar.position.y - 10), "▲ Stand", Style.MUTED, 120, 14)
	_text(Vector2(band.position.x - 40, bar.position.y - 10), "Depth", Style.GREEN.lightened(0.3), band.size.x + 80, 15)
	_text(Vector2(bar.end.x - 140, bar.end.y + 24), "Too deep ▼", Style.MUTED, 140, 14)
	if not _pressed_once:
		_text(Vector2(bar.position.x, bar.end.y + 24), "Hold to sink", Style.PAPER, bar.size.x, 15)
