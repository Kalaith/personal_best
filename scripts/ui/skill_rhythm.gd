extends "res://scripts/ui/skill_game.gd"
## Rhythm (step-ups, skipping): notes slide in from the right to a line on
## the left; tap as each one crosses. Close is a full beat, inside the
## window half of one; a tap with no note near it costs half a beat.

## Seconds of travel a note shows before it reaches the line.
const LOOK_AHEAD: float = 1.6
const LINE_SHARE: float = 0.14

## Per note: -1 waiting, else its score.
var _hits: Array = []
var _stray: int = 0
## Recent tap marks: [{x_time, good}] fading out.
var _marks: Array = []


func _begin() -> void:
	_hits = []
	for i in range(beat.notes.size()):
		_hits.append(-1.0)
	_stray = 0
	_marks = []


func _pressed() -> void:
	var window: float = float(beat.window)
	var best: int = -1
	var best_gap: float = window
	for i in range(beat.notes.size()):
		if float(_hits[i]) >= 0.0:
			continue
		var gap: float = absf(elapsed - float(beat.notes[i]))
		if gap <= best_gap:
			best = i
			best_gap = gap
	if best < 0:
		_stray += 1
		_marks.append({"at": elapsed, "good": false})
		return
	_hits[best] = 1.0 if best_gap <= window * 0.45 else 0.6
	_marks.append({"at": elapsed, "good": true})


func _tick(_delta: float) -> void:
	var window: float = float(beat.window)
	for i in range(beat.notes.size()):
		if float(_hits[i]) < 0.0 and elapsed > float(beat.notes[i]) + window:
			_hits[i] = 0.0
	if elapsed > float(beat.notes.back()) + window + 0.15:
		finish(_accuracy())


func _accuracy() -> float:
	var total: float = 0.0
	for score in _hits:
		total += maxf(float(score), 0.0)
	total -= 0.5 * float(_stray)
	return clampf(total / float(beat.notes.size()), 0.0, 1.0)


## Seconds until the next note still to be hit (capture tours use it).
func next_note_in() -> float:
	for i in range(beat.notes.size()):
		if float(_hits[i]) < 0.0:
			return float(beat.notes[i]) - elapsed
	return INF


func pose_phase() -> float:
	# One step (half a cycle) per note: the foot lands as the note does.
	var notes: Array = beat.notes
	var i: int = 0
	while i < notes.size() - 1 and elapsed >= float(notes[i + 1]):
		i += 1
	var from: float = float(notes[i])
	var to: float = float(notes[i + 1]) if i + 1 < notes.size() else from + 0.5
	var t: float = clampf((elapsed - from) / maxf(to - from, 0.05), 0.0, 1.0)
	return fposmod((float(i) + t) * 0.5, 1.0)


func _paint(area: Rect2) -> void:
	var line_x: float = area.position.x + area.size.x * LINE_SHARE
	var track_y: float = area.position.y + area.size.y * 0.55
	var span: float = area.end.x - line_x
	var px_per_second: float = span / LOOK_AHEAD
	var window_px: float = float(beat.window) * px_per_second
	draw_line(Vector2(area.position.x + 8, track_y), Vector2(area.end.x - 8, track_y), Color("5a4a3e"), 3.0)
	draw_rect(Rect2(line_x - window_px, area.position.y + 6, window_px * 2.0, area.size.y - 12), Color(Style.GREEN, 0.16))
	draw_line(Vector2(line_x, area.position.y + 4), Vector2(line_x, area.end.y - 4), Color.WHITE, 4.0)
	for i in range(beat.notes.size()):
		var x: float = line_x + (float(beat.notes[i]) - elapsed) * px_per_second
		if x > area.end.x + 20 or x < area.position.x - 20:
			continue
		var score: float = float(_hits[i])
		var colour: Color = Style.ACCENT if score < 0.0 else (Style.GREEN if score >= 1.0 else (Color("c9b48a") if score > 0.0 else Style.RED))
		var radius: float = 15.0 if score < 0.0 else 11.0
		draw_circle(Vector2(x, track_y), radius + 3.0, Color("1c1612"))
		draw_circle(Vector2(x, track_y), radius, colour)
	for mark in _marks:
		var age: float = elapsed - float(mark.at)
		if age < 0.5:
			var colour: Color = Style.GREEN if mark.good else Style.RED
			draw_arc(Vector2(line_x, track_y), 22.0 + age * 40.0, 0.0, TAU, 24, Color(colour, 1.0 - age * 2.0), 3.0)
	var left: int = _hits.filter(func(s: Variant) -> bool: return float(s) < 0.0).size()
	_text(Vector2(area.position.x + 6, area.end.y - 10), "♪ %d" % left, Style.MUTED, 60)
