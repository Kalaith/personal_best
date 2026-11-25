extends RefCounted
## The visual key: a "Key" button that sits in a screen's header and opens a
## panel spelling out every attribute short name (END, PAC, STR, REC, PK),
## every icon and the three signal colours. The button and the panel are
## reachable by keyboard and pad focus; Back or the close button closes it.
##
##     header.add_child(KeyPanel.button(self, game.catalog))
const Style = preload("res://scripts/ui/style.gd")
const Charts = preload("res://scripts/ui/charts.gd")

## [icon kind, colour, meaning]
const ICONS: Array = [
	["coin", Style.AMBER, "Money: fees, bonuses and the gym's budget"],
	["star", Style.AMBER, "Reputation: raises fees and unlocks kit"],
	["diamond", Style.PAPER, "Mini goal: a test at the end of weeks 4, 8 and 11"],
	["check", Style.GREEN, "Made it, or the right call"],
	["cross", Style.AMBER, "Missed it, or the wrong call"],
	["up", Style.PUSH, "Pushed at a peak moment"],
	["down", Style.HOLD, "Held back at a peak moment"],
	["fatigue", Style.AMBER, "Fatigue: tiredness carried between sessions"],
	["motivation", Style.GREEN, "Motivation: how keen they are to train"],
	["rapport", Color("9cc4e4"), "Rapport: trust in you; widens the target zones"],
	["sun", Color("f2c14e"), "Weather: sunny, cloudy or rain (rain slows outdoor runs)"],
]


## The header button that opens the key over `host`.
static func button(host: Control, catalog: RefCounted) -> Button:
	var opener: Button = Style.ui.button("? Key", Callable(), false, 15)
	opener.tooltip_text = "What the short names, icons and colours mean"
	opener.pressed.connect(func() -> void: open(host, catalog, opener))
	return opener


## Opens the key over `host`; focus returns to `back_to` when it closes.
static func open(host: Control, catalog: RefCounted, back_to: Control = null) -> Control:
	var layer := Control.new()
	layer.name = "VisualKey"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.z_index = 50
	var close := func() -> void:
		if is_instance_valid(back_to):
			back_to.grab_focus()
		layer.queue_free()
	layer.add_child(Style.ui.shade(0.6))
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(centre)
	var panel: PanelContainer = Style.ui.panel(0.97, 20)
	centre.add_child(panel)
	var column: VBoxContainer = Style.ui.vbox(10)
	column.custom_minimum_size.x = 900
	panel.add_child(column)
	var top: HBoxContainer = Style.ui.hbox(12)
	column.add_child(top)
	top.add_child(Style.ui.heading("Key", 28))
	top.add_child(Style.ui.spacer())
	var done: Button = Style.ui.button("Close", close, true)
	top.add_child(done)
	var body: HBoxContainer = Style.ui.hbox(28)
	column.add_child(body)
	body.add_child(_attributes(catalog))
	body.add_child(_icons())
	column.add_child(_signals(catalog))
	layer.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			close.call()
			layer.accept_event())
	done.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			close.call()
			done.accept_event())
	host.add_child(layer)
	done.grab_focus.call_deferred()
	return layer


static func _attributes(catalog: RefCounted) -> VBoxContainer:
	var list: VBoxContainer = Style.ui.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(Style.ui.label("Attributes", 18, Style.ACCENT))
	for entry in catalog.attributes:
		var row: HBoxContainer = Style.ui.hbox(10)
		var short: Label = Style.ui.utility(String(entry.short), 17, Style.ACCENT)
		short.custom_minimum_size.x = 48
		row.add_child(short)
		var words: VBoxContainer = Style.ui.vbox(0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(Style.ui.label(String(entry.name), 16))
		var about: Label = Style.ui.wrapped(String(entry.about), 13, Style.MUTED)
		about.custom_minimum_size.x = 340
		words.add_child(about)
		row.add_child(words)
		list.add_child(row)
	return list


static func _icons() -> VBoxContainer:
	var list: VBoxContainer = Style.ui.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(Style.ui.label("Icons", 18, Style.ACCENT))
	for entry in ICONS:
		var row: HBoxContainer = Style.ui.hbox(10)
		row.add_child(Charts.icon_control(String(entry[0]), 22.0, entry[1]))
		var meaning: Label = Style.ui.wrapped(String(entry[2]), 14)
		meaning.custom_minimum_size.x = 360
		row.add_child(meaning)
		list.add_child(row)
	return list


static func _signals(catalog: RefCounted) -> HBoxContainer:
	var row: HBoxContainer = Style.ui.hbox(18)
	row.add_child(Style.ui.label("Signals", 18, Style.ACCENT))
	var meaning: Dictionary = {"green": "push", "amber": "depends on the block", "red": "hold back"}
	for colour in ["green", "amber", "red"]:
		var chip: HBoxContainer = Style.ui.hbox(6)
		var dot: Control = Charts.canvas(Vector2(18, 18), func(holder: Control) -> void: holder.draw_circle(holder.size * 0.5, 8.0, Style.signal_color(colour)), "")
		chip.add_child(dot)
		chip.add_child(Style.ui.label("%s: %s" % [catalog.lines.signals[colour].name, meaning[colour]], 15))
		row.add_child(chip)
	return row
