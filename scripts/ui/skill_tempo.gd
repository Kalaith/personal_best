extends "res://scripts/ui/skill_game.gd"
## Stroke tempo (rowing): each tap is a stroke; the gauge shows the stroke
## rate from the gap between taps, and falls while no stroke comes. Keep the
## needle in the band (which drifts as the client tires) for the whole piece.
## Rates run from SLOWEST to FASTEST taps a second across the gauge.

const SLOWEST: float = 0.4
const FASTEST: float = 2.4
## Seconds before the rate counts: the first strokes find the rhythm.
const SETTLE: float = 1.4

var rate: float = 0.0
var _last_tap: float = -1.0
var _gap: float = 0.0
var _inside: float = 0.0


func _begin() -> void:
	rate = 0.0
	_last_tap = -1.0
	_gap = 0.0
	_inside = 0.0


func _pressed() -> void:
	if _last_tap >= 0.0:
		_gap = elapsed - _last_tap
	_last_tap = elapsed


func band_centre() -> float:
	var band: Dictionary = beat.band
	var centre: float = (float(band.from) + float(band.to)) * 0.5
	return centre + float(beat.drift) * sin(elapsed * 0.9 + float(beat.drift_phase))


func _band() -> Vector2:
	var half: float = (float(beat.band.to) - float(beat.band.from)) * 0.5
	var centre: float = band_centre()
	return Vector2(centre - half, centre + half)


## Taps a second for a gauge position (capture tours aim with it).
static func taps_for(position: float) -> float:
	return SLOWEST + clampf(position, 0.0, 1.0) * (FASTEST - SLOWEST)


func _tick(delta: float) -> void:
	if _gap > 0.0:
		var since: float = elapsed - _last_tap
		var taps: float = 1.0 / maxf(_gap, since)
		rate = clampf((taps - SLOWEST) / (FASTEST - SLOWEST), 0.0, 1.0)
	if elapsed > SETTLE:
		var band: Vector2 = _band()
		if rate >= band.x and rate <= band.y:
			_inside += delta
	if elapsed >= float(beat.seconds):
		finish(clampf(_inside / (float(beat.seconds) - SETTLE), 0.0, 1.0))


func pose_phase() -> float:
	if _last_tap < 0.0:
		return 0.0
	var stroke: float = maxf(_gap, 0.6)
	return clampf((elapsed - _last_tap) / stroke, 0.0, 0.999)


func _paint(area: Rect2) -> void:
	var bar := Rect2(area.position + Vector2(10, 40), Vector2(area.size.x - 20, 36))
	draw_rect(bar, Color("2a221d"))
	var band: Vector2 = _band()
	var r := Rect2(bar.position + Vector2(bar.size.x * band.x, 0), Vector2(bar.size.x * (band.y - band.x), bar.size.y))
	draw_rect(r, Color(Style.GREEN, 0.55))
	var x: float = bar.position.x + bar.size.x * rate
	var inside: bool = rate >= band.x and rate <= band.y
	draw_line(Vector2(x, bar.position.y - 8), Vector2(x, bar.end.y + 8), Style.GREEN.lightened(0.4) if inside else Color.WHITE, 6.0)
	_text(Vector2(bar.position.x, bar.position.y - 10), "Slow", Style.MUTED, 80, 14)
	_text(Vector2(bar.end.x - 80, bar.position.y - 10), "Fast", Style.MUTED, 80, 14)
	var timer := Rect2(bar.position + Vector2(0, bar.size.y + 14), Vector2(bar.size.x, 8))
	draw_rect(timer, Color("2a221d"))
	draw_rect(Rect2(timer.position, Vector2(timer.size.x * clampf(elapsed / float(beat.seconds), 0.0, 1.0), timer.size.y)), Style.MUTED)
	if _last_tap < 0.0:
		_text(Vector2(bar.position.x, bar.end.y + 40), "Tap each stroke", Style.PAPER, bar.size.x, 15)
