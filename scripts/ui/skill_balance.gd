extends "res://scripts/ui/skill_game.gd"
## Balance (the plank): the hips sink unless the coach button is held, which
## lifts them. The client wobbles more as they tire. Keep the hips in the
## green band until the timer runs out; the share of the hold spent there
## is the result. A live prompt says what to do: hold, let go, or steady.
const GameSettings = preload("res://scripts/ui/game_settings.gd")

## Hips sink at this rate (accel, gauge units/s²); holding adds LIFT on top.
const SINK: float = 1.1
const LIFT: float = 2.3
const DAMPING: float = 2.8
## How much of the exercise's wobble reaches the hips; it ramps in over the
## first second so the start is calm.
const WOBBLE_SHARE: float = 0.35
const GAUGE_WIDTH: float = 46.0

var hips: float = 0.5
var _velocity: float = 0.0
var _inside: float = 0.0
var _pressed_once: bool = false


func _ready() -> void:
	super._ready()
	# Taller than the bar: the hips need room to rise and sink.
	custom_minimum_size = Vector2(0, 190)


func _begin() -> void:
	hips = 0.5
	_velocity = 0.0
	_inside = 0.0
	_pressed_once = false


func _pressed() -> void:
	_pressed_once = true


func _wobble() -> float:
	var p: Array = beat.wobble_phases
	var t: float = elapsed
	var wave: float = sin(t * 1.7 + float(p[0])) + 0.6 * sin(t * 2.9 + float(p[1])) + 0.3 * sin(t * 4.3 + float(p[2]))
	return float(beat.wobble) * WOBBLE_SHARE * clampf(elapsed, 0.0, 1.0) * wave


func _tick(delta: float) -> void:
	var push: float = -SINK + (LIFT if held else 0.0)
	_velocity += (push + _wobble() - _velocity * DAMPING) * delta
	hips = clampf(hips + _velocity * delta, 0.0, 1.0)
	if hips <= 0.0 or hips >= 1.0:
		_velocity = 0.0
	if _in_band():
		_inside += delta
	if elapsed >= float(beat.seconds):
		finish(clampf(_inside / float(beat.seconds), 0.0, 1.0))


func _in_band() -> bool:
	return hips >= float(beat.band.from) and hips <= float(beat.band.to)


## Up for lift, down to let them sink (capture tours steer with it).
func wants_lift() -> bool:
	return hips + _velocity * 0.25 < 0.5


func fault_shown() -> String:
	return "hips_sag" if running and hips < float(beat.band.from) else ""


## What to do now, and its colour.
func _prompt() -> Array:
	if not _pressed_once and hips >= float(beat.band.from):
		return ["Hold %s to lift the hips" % GameSettings.coach_key(), Style.PAPER]
	if hips < float(beat.band.from):
		return ["HOLD ▲  hips sinking", Style.ACCENT]
	if hips > float(beat.band.to):
		return ["LET GO ▼  hips too high", Style.ACCENT]
	return ["Steady ✓", Style.GREEN]


func _paint(area: Rect2) -> void:
	var band_from: float = float(beat.band.from)
	var band_to: float = float(beat.band.to)
	# The gauge on the left: the band in green, the hips as a white arrow.
	var gauge := Rect2(area.position + Vector2(16, 12), Vector2(GAUGE_WIDTH, area.size.y - 24))
	draw_rect(gauge, Color("2a221d"))
	var y_of := func(value: float) -> float: return gauge.end.y - gauge.size.y * value
	draw_rect(Rect2(gauge.position.x, y_of.call(band_to), gauge.size.x, y_of.call(band_from) - y_of.call(band_to)), Color(Style.GREEN, 0.6))
	var marker_y: float = y_of.call(hips)
	var colour: Color = Style.GREEN if _in_band() else Style.RED
	draw_rect(Rect2(gauge.position.x - 4, marker_y - 3, gauge.size.x + 8, 6), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(gauge.end.x + 6, marker_y), Vector2(gauge.end.x + 20, marker_y - 9), Vector2(gauge.end.x + 20, marker_y + 9)]), Color.WHITE)
	_paint_plank(Rect2(gauge.end.x + 40, area.position.y, area.size.x * 0.42, area.size.y), colour)
	# The prompt and the timer on the right.
	var right := Rect2(area.position.x + area.size.x * 0.56, area.position.y, area.size.x * 0.42, area.size.y)
	var prompt: Array = _prompt()
	_text(Vector2(right.position.x, right.position.y + right.size.y * 0.42), String(prompt[0]), prompt[1], right.size.x, 26)
	var timer := Rect2(right.position + Vector2(20, right.size.y * 0.62), Vector2(right.size.x - 40, 12))
	draw_rect(timer, Color("2a221d"))
	draw_rect(Rect2(timer.position, Vector2(timer.size.x * clampf(elapsed / float(beat.seconds), 0.0, 1.0), timer.size.y)), Style.MUTED)
	draw_rect(Rect2(timer.position + Vector2(0, 18), Vector2(timer.size.x * clampf(_inside / float(beat.seconds), 0.0, 1.0), 10)), Style.GREEN)
	_text(Vector2(timer.position.x, timer.end.y + 42), "%.0fs left · green = time in line" % maxf(float(beat.seconds) - elapsed, 0.0), Style.MUTED, timer.size.x, 14)


## A side-on plank: forearms on the floor at the left, heels at the right,
## the hips rising and sinking between them.
func _paint_plank(box: Rect2, colour: Color) -> void:
	var floor_y: float = box.end.y - 18
	draw_line(Vector2(box.position.x, floor_y), Vector2(box.end.x, floor_y), Color("5a4a3e"), 3.0)
	var elbow := Vector2(box.position.x + box.size.x * 0.14, floor_y - 4)
	var hand := elbow + Vector2(-38, 0)
	var shoulder := Vector2(elbow.x, floor_y - 52)
	var heel := Vector2(box.end.x - 12, floor_y - 6)
	var straight: float = (shoulder.y + heel.y) * 0.5
	var hip := Vector2((shoulder.x + heel.x) * 0.5, straight - (hips - 0.5) * 84.0)
	var band_top: float = straight - (float(beat.band.to) - 0.5) * 84.0
	var band_bottom: float = straight - (float(beat.band.from) - 0.5) * 84.0
	draw_rect(Rect2(hip.x - 34, band_top, 68, band_bottom - band_top), Color(Style.GREEN, 0.35))
	var ink := Color("1c1612")
	for part in [[hand, elbow], [elbow, shoulder], [shoulder, hip], [hip, heel]]:
		draw_line(part[0], part[1], ink, 18.0)
	draw_line(hand, elbow, Style.PAPER, 11.0)
	draw_line(elbow, shoulder, Style.PAPER, 11.0)
	draw_line(shoulder, hip, colour, 13.0)
	draw_line(hip, heel, colour.darkened(0.15), 11.0)
	var head := shoulder + Vector2(-26, -14)
	draw_circle(head, 17.0, ink)
	draw_circle(head, 14.0, Style.PAPER)
	draw_circle(hip, 10.0, ink)
	draw_circle(hip, 7.0, Color.WHITE)
