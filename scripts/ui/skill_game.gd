extends Control
## Base for the skill minigames (rhythm, hold, balance, tempo): the same one
## coach button as the sliding bar, used another way. The session screen
## forwards the button with `press_down` / `press_up`; a left click on the
## control works too. When the game ends the control reports one number
## with `stopped`, like the bar: the depth released at (hold) or the
## accuracy 0..1 it measured (the others), which the session grades.
const Style = preload("res://scripts/ui/style.gd")

signal stopped(position: float, visible: bool)

var beat: Dictionary = {}
var running: bool = false
## True while the coach button is down.
var held: bool = false
var elapsed: float = 0.0
var _flash: float = 0.0
var _flash_color: Color = Color.WHITE
var _font: Font


func _ready() -> void:
	custom_minimum_size = Vector2(0, 136)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = get_theme_default_font()


func start(new_beat: Dictionary) -> void:
	beat = new_beat
	elapsed = 0.0
	held = false
	running = true
	_begin()
	queue_redraw()


## Ends the game now with `position` (also used by capture tours).
func finish(position: float) -> void:
	if not running:
		return
	running = false
	held = false
	stopped.emit(position, true)


func press_down() -> void:
	if running and not held:
		held = true
		_pressed()


func press_up() -> void:
	if running and held:
		held = false
		_released()


func flash(colour: Color) -> void:
	_flash = 1.0
	_flash_color = colour


## The client's pose phase this game wants shown (0..1), or -1 to leave the
## usual animation running.
func pose_phase() -> float:
	return -1.0


## A form fault the client shows right now (gym_view show ids), or "".
func fault_shown() -> String:
	return ""


## The result a perfect coach would report (capture tours aim with it).
func perfect_result() -> float:
	var zone: Dictionary = beat.zones[0]
	return (float(zone.perfect_from) + float(zone.perfect_to)) * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			press_down()
		else:
			press_up()


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 2.5, 0.0)
	if running:
		elapsed += delta
		_tick(delta)
	queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2(14, 14), Vector2(size.x - 28, size.y - 28))
	draw_rect(area.grow(3), Color("1c1612"))
	draw_rect(area, Color("3a2f28"))
	_paint(area)
	if _flash > 0.0:
		draw_rect(area.grow(6), Color(_flash_color, _flash * 0.8), false, 4.0)


## A small label at `at`, centred over `width`.
func _text(at: Vector2, text: String, colour: Color, width: float = 200.0, font_size: int = 15) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, Style.ui.readable(font_size), colour)


# --- For each game ------------------------------------------------------------


func _begin() -> void:
	pass


func _pressed() -> void:
	pass


func _released() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _paint(_area: Rect2) -> void:
	pass
