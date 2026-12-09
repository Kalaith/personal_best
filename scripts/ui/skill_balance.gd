extends "res://scripts/ui/skill_game.gd"
## Balance (the plank): the hips sag unless the coach button lifts them, and
## the client wobbles more as they tire. Keep the hips inside the band; the
## share of the hold spent in it is the result.

const LIFT: float = 2.4
const SAG: float = 1.5
const DAMPING: float = 2.6

var hips: float = 0.5
var _velocity: float = 0.0
var _inside: float = 0.0


func _ready() -> void:
	super._ready()
	# Taller than the bar: the hips need room to rise and sag.
	custom_minimum_size = Vector2(0, 190)


func _begin() -> void:
	hips = 0.5
	_velocity = 0.0
	_inside = 0.0


func _wobble() -> float:
	var p: Array = beat.wobble_phases
	var t: float = elapsed
	return float(beat.wobble) * (sin(t * 2.1 + float(p[0])) + 0.6 * sin(t * 3.7 + float(p[1])) + 0.4 * sin(t * 5.3 + float(p[2])))


func _tick(delta: float) -> void:
	var push: float = LIFT if held else -SAG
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


## Up for lift, down to let them sag (capture tours steer with it).
func wants_lift() -> bool:
	return hips + _velocity * 0.25 < 0.5


func fault_shown() -> String:
	return "hips_sag" if running and hips < float(beat.band.from) else ""


func _paint(area: Rect2) -> void:
	var top: float = area.position.y + 8
	var height: float = area.size.y - 16
	var band_top: float = top + height * (1.0 - float(beat.band.to))
	var band_bottom: float = top + height * (1.0 - float(beat.band.from))
	draw_rect(Rect2(area.position.x + 8, band_top, area.size.x - 16, band_bottom - band_top), Color(Style.GREEN, 0.28))
	_text(Vector2(area.end.x - 130, top + 18), "Piking ▲", Style.MUTED, 120, 14)
	_text(Vector2(area.end.x - 130, area.end.y - 10), "Sagging ▼", Style.MUTED, 120, 14)
	# A side view: shoulders on the left, heels on the right, the hips between.
	var shoulder := Vector2(area.position.x + area.size.x * 0.22, top + height * 0.5)
	var heel := Vector2(area.position.x + area.size.x * 0.82, top + height * 0.5)
	var hip := Vector2((shoulder.x + heel.x) * 0.5, top + height * (1.0 - hips))
	var colour: Color = Style.GREEN if _in_band() else Style.RED
	draw_polyline(PackedVector2Array([shoulder, hip, heel]), Color("1c1612"), 16.0)
	draw_polyline(PackedVector2Array([shoulder, hip, heel]), colour, 10.0)
	draw_circle(shoulder + Vector2(-20, -8), 15.0, Color("1c1612"))
	draw_circle(shoulder + Vector2(-20, -8), 12.0, Style.PAPER)
	draw_circle(hip, 12.0, Color("1c1612"))
	draw_circle(hip, 9.0, Color.WHITE)
	var share: float = _inside / maxf(float(beat.seconds), 0.1)
	var timer := Rect2(area.position.x + 20, area.end.y - 30, 160, 10)
	draw_rect(timer, Color("2a221d"))
	draw_rect(Rect2(timer.position, Vector2(timer.size.x * clampf(elapsed / float(beat.seconds), 0.0, 1.0), timer.size.y)), Style.MUTED)
	draw_rect(Rect2(timer.position + Vector2(0, 14), Vector2(timer.size.x * share, 8)), Style.GREEN)
	_text(Vector2(area.position.x + 10, top + 18), "Hold ▲ · let go ▼", Style.MUTED, 200, 14)
