extends Control
## Shown when the season could not be saved at a week boundary. The season
## stays in memory and nothing moves on until a save succeeds, so leaving
## the game never loses more than the player can see here.
const Style = preload("res://scripts/ui/style.gd")
const Charts = preload("res://scripts/ui/charts.gd")

signal retry_requested
signal settings_requested

var reason: String = ""


func setup(message: String) -> void:
	reason = message


func _ready() -> void:
	var column: VBoxContainer = Style.screen(self, 16, 40)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	var top: HBoxContainer = Style.ui.hbox(12)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(Charts.icon_control("cross", 34.0, Style.AMBER))
	top.add_child(Style.ui.heading("The season could not be saved", 32, Style.AMBER))
	column.add_child(top)
	var why: Label = Style.ui.wrapped(reason, 17)
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(why)
	var safe: Label = Style.ui.wrapped("Your season is safe while the game stays open. Free some space or close other programs using the save folder, then try again.", 15, Style.MUTED)
	safe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(safe)
	var buttons: HBoxContainer = Style.ui.hbox(12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	var retry: Button = Style.ui.button("Try saving again", func() -> void: retry_requested.emit(), true)
	buttons.add_child(retry)
	buttons.add_child(Style.ui.button("Settings", func() -> void: settings_requested.emit()))
	retry.grab_focus.call_deferred()
