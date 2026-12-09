extends Control
## Owns the catalog, the campaign and its save, and walks the season from
## screen to screen: title → each client's intake and first routine → the
## weekly planner → that week's coached sessions and their wrap-ups → the
## week's summary (with any mini goal) → … → race day → the season's end.
## Also owns the player's settings and the settings page over the title and
## the planner, and the workout theme that loops under every screen.
const Balance = preload("res://addons/hatchery/core/balance.gd")
const ScreenSwitcher = preload("res://addons/hatchery/ui/screen_switcher.gd")
const SettingsHost = preload("res://addons/hatchery/ui/settings_host.gd")
const Display = preload("res://addons/hatchery/settings/display.gd")
const ScreenFit = preload("res://addons/hatchery/settings/screen_fit.gd")
const Focus = preload("res://addons/hatchery/ui/focus.gd")
const Catalog = preload("res://scripts/core/catalog.gd")
const GameState = preload("res://scripts/core/game_state.gd")
const SaveGame = preload("res://scripts/core/save_game.gd")
const WeekRules = preload("res://scripts/core/week_rules.gd")
const ShopRules = preload("res://scripts/core/shop_rules.gd")
const SessionSim = preload("res://scripts/core/session_sim.gd")
const SessionReport = preload("res://scripts/core/session_report.gd")
const Style = preload("res://scripts/ui/style.gd")
const GameSettings = preload("res://scripts/ui/game_settings.gd")
const TitleScreen = preload("res://scripts/ui/title_screen.gd")
const IntakeScreen = preload("res://scripts/ui/intake_screen.gd")
const RoutineScreen = preload("res://scripts/ui/routine_screen.gd")
const PlannerScreen = preload("res://scripts/ui/planner_screen.gd")
const ShopScreen = preload("res://scripts/ui/shop_screen.gd")
const SessionScreen = preload("res://scripts/ui/session_screen.gd")
const WrapupScreen = preload("res://scripts/ui/wrapup_screen.gd")
const WeekScreen = preload("res://scripts/ui/week_screen.gd")
const RaceScreen = preload("res://scripts/ui/race_screen.gd")
const FinaleScreen = preload("res://scripts/ui/finale_screen.gd")
const SaveFailedScreen = preload("res://scripts/ui/save_failed_screen.gd")
const CoachSounds = preload("res://scripts/ui/coach_sounds.gd")
const PracticeScreen = preload("res://scripts/ui/practice_screen.gd")
const ExplainFocus = preload("res://scripts/ui/explain_focus.gd")
const RosterScreen = preload("res://scripts/ui/roster_screen.gd")
const RosterRules = preload("res://scripts/core/roster_rules.gd")
const Unlocks = preload("res://scripts/core/unlocks.gd")
const CareerSave = preload("res://scripts/core/career_save.gd")
const SignalsClient = preload("res://addons/hatchery/telemetry/signals_client.gd")
const SignalsConfig = preload("res://addons/hatchery/telemetry/signals_config.gd")
const RunReport = preload("res://scripts/ui/run_report.gd")
const THEME: AudioStreamOggVorbis = preload("res://assets/audio/shed_theme.ogg")

var catalog := Catalog.new()
var game: GameState
var save: SaveGame
## Race results the shed can point to, across every season.
var career: CareerSave
var settings: GameSettings
## Anonymous play stats for Hatchery Signals, for the whole launch.
var analytics: SignalsClient
## Opens the settings page over the current screen, and gives focus back on close.
var settings_host: SettingsHost = SettingsHost.new(self) as SettingsHost
## The settings page while it is open.
var settings_page: Control:
	get:
		return settings_host.page
var screens: ScreenSwitcher = ScreenSwitcher.new(self) as ScreenSwitcher
## This week's booked clients, in day order, and which one is next.
var _week_sessions: Array = []
var _week_index: int = 0
## Clients this season's marathon brought to the door, for the finale.
var _joined: Array = []
## Deliveries that arrived when the current week began.
var _arrived: Array = []
var _notice: String = ""
var _fade: ColorRect
var _music: AudioStreamPlayer
## Coaching, shop and milestone sounds on the Effects bus.
var sounds: CoachSounds


func _ready() -> void:
	get_tree().auto_accept_quit = false
	# Screens pick their own first focus (Continue, Start...); the switcher
	# would otherwise move it to the first control, the header's Key button.
	screens.auto_focus = false
	# A bigger screen shows more room, not bigger text: one layout unit per
	# screen point between 1280x800 (the Deck) and 1920x1080, scaled beyond.
	ScreenFit.watch(get_tree().root, ScreenFit.FULL, Vector2(1280, 800))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme()
	settings = GameSettings.new(get_tree())
	settings.load_and_apply()
	_start_analytics()
	_start_music()
	sounds = CoachSounds.new()
	add_child(sounds)
	if not catalog.load_all():
		var error: Label = Style.ui.wrapped("Personal Best could not load its data:\n" + "\n".join(catalog.errors), 16, Style.RED)
		error.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(error)
		push_error("\n".join(catalog.errors))
		return
	game = GameState.new(catalog)
	save = SaveGame.new(catalog)
	career = CareerSave.new(catalog)
	career.load_into(game)
	_record_saved_season()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 100
	add_child(_fade)
	show_title()


## The looping theme (rendered by tools/compose_theme.gd) on the Music bus,
## whose level the settings page sets. Headless runs skip playback.
func _start_music() -> void:
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.stream = THEME
	_music.bus = &"Music"
	_music.volume_db = -4.0
	add_child(_music)
	if not Display.is_headless():
		_music.play()


## Quits once the theme has stopped: the audio server lets go of a stopped
## playback on its next mix, so quitting while it plays leaves the stream
## alive at exit. The window's close button comes here too.
func quit_game() -> void:
	stop_audio()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func stop_audio() -> void:
	if sounds != null:
		sounds.stop_all()
	if _music != null:
		_music.stop()
		_music.stream = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func _unhandled_input(event: InputEvent) -> void:
	screens.handle_back(event)


func _show(next: Control, back: Callable = Callable()) -> void:
	close_settings()
	screens.show(next, back)
	ExplainFocus.watch(next)
	_focus_if_unfocused.call_deferred(next)
	if next.has_signal("settings_requested"):
		next.connect("settings_requested", open_settings)
	move_child(_fade, -1)


## Runs after the screen's own deferred grab_focus: only a screen that chose
## nothing gets its first control focused, so a pad always has a start.
func _focus_if_unfocused(screen: Control) -> void:
	if not is_instance_valid(screen) or not screen.is_inside_tree():
		return
	var owner: Control = get_viewport().gui_get_focus_owner()
	if owner == null or not screen.is_ancestor_of(owner):
		Focus.focus_first(screen)


func open_settings() -> void:
	var page: Control = settings_host.open(settings.make_page)
	if page == null:
		return
	move_child(_fade, -1)


func close_settings() -> void:
	settings_host.close()


## Fades to black, runs `between` (which swaps the screen) and fades back.
## Buttons ignore every input while it runs, so a second press cannot start
## the same step twice.
func fade_through(between: Callable, hold: float = 0.4) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	get_viewport().gui_disable_input = true
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.6)
	tween.tween_callback(between)
	tween.tween_interval(hold)
	tween.tween_property(_fade, "color:a", 0.0, 0.6)
	tween.tween_callback(func() -> void:
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		get_viewport().gui_disable_input = false)


# --- Title -----------------------------------------------------------------


## Reporting runs for the whole launch; active time counts away from the title with no settings page open.
func _start_analytics() -> void:
	analytics = SignalsClient.new()
	add_child(analytics)
	analytics.is_playing = func() -> bool:
		var current: Variant = screens.current
		return is_instance_valid(current) and not (current is TitleScreen) and not settings_host.is_open()
	# Capture tours (a SceneTree with shot()) never report.
	var allowed: bool = SignalsConfig.allowed() and not get_tree().has_method("shot")
	analytics.start("res://data/analytics.json", allowed, bool(settings.store.values.get(SignalsClient.SETTING_KEY, true)), false)
	settings.changed.connect(func(key: String) -> void:
		if key == SignalsClient.SETTING_KEY or key.is_empty():
			analytics.set_enabled(bool(settings.store.values.get(SignalsClient.SETTING_KEY, true))))


## The season on disk counts toward the record (its kit, and its results
## once finished) even if the record's own save failed or came after it, so
## nothing earned or bought is lost for good.
func _record_saved_season() -> void:
	var saved: Dictionary = save.load_data()
	if saved.is_empty():
		return
	var season := GameState.new(catalog)
	season.restore(saved)
	season.kit = game.kit.duplicate()
	var grown: bool = season.keep_kit()
	game.kit = season.kit
	var results: Array = season.clients.map(func(state: RefCounted) -> Dictionary: return state.event_result) if season.phase == "done" else []
	if not Unlocks.record(game, results).is_empty() or grown:
		_save_career()


## The record is rebuilt from a finished season, so a failed write only warns.
func _save_career() -> void:
	if not career.save(game):
		push_warning("Could not save the coaching record: " + career.last_error())


func show_title(problem: String = "") -> void:
	var title := TitleScreen.new()
	var saved: Dictionary = save.load_data()
	title.has_save = not saved.is_empty() and saved.get("phase") != "done"
	title.has_results = not saved.is_empty() and saved.get("phase") == "done"
	title.has_career = not (game.kit.is_empty() and game.achievements.is_empty() and game.announced.is_empty())
	title.notice = problem if not problem.is_empty() else save.last_error()
	title.continue_requested.connect(_continue)
	title.results_requested.connect(_show_results)
	title.new_requested.connect(_new_season)
	title.new_coach_requested.connect(_new_coach)
	title.quit_requested.connect(quit_game)
	_show(title)


## A new season starts by choosing who trains in it.
func _new_season() -> void:
	show_roster()


## Starts over as a coach with an empty shed: the season save goes first,
## since the coaching record is rebuilt from it at launch, then the record.
func _new_coach() -> void:
	_report_abandoned()
	if not save.clear():
		show_title(save.last_error())
		return
	game.new_coach()
	if not career.save(game):
		show_title("Could not clear the coaching record: " + career.last_error())
		return
	show_roster()


func show_roster() -> void:
	var roster := RosterScreen.new()
	roster.setup(game, _last_roster())
	roster.chosen.connect(_start_season)
	roster.back_requested.connect(show_title)
	_show(roster, show_title)


## The roster of the season in memory, to start the next one from.
func _last_roster() -> Array:
	return game.clients.map(func(state: RefCounted) -> String: return state.id) if not game.clients.is_empty() else []


func _start_season(ids: Array) -> void:
	_report_abandoned()
	# The only place a seed is chosen; the rules never read the clock.
	if not RosterRules.start(game, hash([Balance.integer("campaign.seed"), Time.get_ticks_usec(), Time.get_unix_time_from_system()]), ids):
		show_roster()
		return
	_save_or_hold(func() -> void:
		analytics.run_started(RunReport.started(game))
		show_intake())


## A saved season still under way is abandoned when a new one replaces it.
func _report_abandoned() -> void:
	var saved: Dictionary = save.load_data()
	if saved.is_empty() or saved.get("phase") == "done":
		return
	var old := GameState.new(catalog)
	old.restore(saved)
	analytics.run_ended(RunReport.ended(old, [], "abandoned", analytics.run_seconds()))


func _continue() -> void:
	var saved: Dictionary = save.load_data()
	if saved.is_empty():
		_new_season()
		return
	game.restore(saved)
	if game.phase == "done":
		_show_results()
		return
	analytics.run_started({})
	if game.phase == "intake":
		show_intake()
	else:
		show_planner()


func _save_now() -> bool:
	if save.save(game.to_dict()):
		if game.keep_kit():
			_save_career()
		return true
	_notice = "Could not save: " + save.last_error()
	return false


## Saves at a boundary and only then runs `next`. A failed save holds the
## player on a retry screen with the season kept in memory.
func _save_or_hold(next: Callable) -> void:
	if _save_now():
		next.call()
		return
	_notice = ""
	var held := SaveFailedScreen.new()
	held.setup(save.last_error())
	held.retry_requested.connect(func() -> void: _save_or_hold(next))
	_show(held)


## A finished season reopened from the title: the race results and finale
## rebuilt from the saved results, without running the race or paying again.
func _show_results() -> void:
	var saved: Dictionary = save.load_data()
	if saved.is_empty() or saved.get("phase") != "done":
		show_title()
		return
	game.restore(saved)
	_joined = []
	var results: Array = []
	for state in game.clients:
		results.append(state.event_result)
	_show_race(results, 0)


# --- Intake ----------------------------------------------------------------


func show_intake() -> void:
	if game.intake_done >= game.clients.size():
		game.phase = "planner"
		_arrived = WeekRules.begin_week(game)
		_save_or_hold(_open_week)
		return
	var state: RefCounted = game.clients[game.intake_done]
	var intake := IntakeScreen.new()
	intake.setup(game, state, game.intake_done)
	intake.accepted.connect(func() -> void: show_routine(state, true))
	_show(intake, show_title)


# --- Routines and planner -------------------------------------------------


func show_routine(state: RefCounted, first: bool) -> void:
	var editor := RoutineScreen.new()
	editor.setup(game, state, first)
	editor.confirmed.connect(func(routine: Array) -> void: _routine_confirmed(state, routine, first))
	_show(editor, Callable() if first else show_planner)


func _routine_confirmed(state: RefCounted, routine: Array, first: bool) -> void:
	state.routine = routine
	state.routine_block = game.block().id
	if first:
		game.intake_done += 1
		_save_or_hold(show_intake)
	else:
		_save_or_hold(show_planner)


func show_planner() -> void:
	var planner := PlannerScreen.new()
	planner.setup(game, _arrived, _notice)
	_notice = ""
	planner.edit_routine.connect(func(state: RefCounted) -> void: show_routine(state, false))
	planner.open_shop.connect(show_shop)
	planner.book.connect(func(state: RefCounted, day: String) -> void:
		WeekRules.book(game, state, day)
		analytics.milestone_once("first_session_planned")
		show_planner())
	planner.start_week.connect(_start_week)
	planner.quit_to_title.connect(show_title)
	_show(planner, show_title)


func show_shop(message: String = "") -> void:
	var shop := ShopScreen.new()
	shop.setup(game, message)
	shop.buy.connect(_buy)
	shop.closed.connect(show_planner)
	_show(shop, show_planner)


func _buy(id: String) -> void:
	if not ShopRules.buy(game, id):
		return
	if not _save_now():
		# A purchase that cannot be saved is not made, and the shop says so.
		ShopRules.refund(game, id)
		_notice = ""
		show_shop("%s was not bought: the season could not be saved (%s). Your money is back." % [catalog.equipment_name(id), save.last_error()])
		return
	analytics.milestone_once("first_shop_purchase")
	sounds.cue("purchase")
	show_shop()


# --- The week ----------------------------------------------------------------


func _start_week() -> void:
	_save_or_hold(_begin_sessions)


func _begin_sessions() -> void:
	_week_sessions = WeekRules.sessions(game)
	_week_index = 0
	if not _week_sessions.is_empty() and not settings.tip_seen("intro"):
		_show_practice(_week_sessions[0])
		return
	_next_session()


## The introduction on the sliding bar, once per player, before the first
## coached session; finished or skipped, it is not shown again.
func _show_practice(stand_in: RefCounted) -> void:
	var practice := PracticeScreen.new()
	practice.setup(game, stand_in)
	practice.sounds = sounds
	practice.finished.connect(func() -> void:
		settings.mark_tip("intro")
		_next_session())
	fade_through(func() -> void: _show(practice), 0.2)


func _next_session() -> void:
	if _week_index >= _week_sessions.size():
		_end_week()
		return
	var state: RefCounted = _week_sessions[_week_index]
	_week_index += 1
	var sim := SessionSim.new(game, state, state.booked_day)
	var screen := SessionScreen.new()
	screen.setup(game, sim)
	screen.sounds = sounds
	screen.tips = settings
	screen.finished.connect(func() -> void: _session_finished(sim))
	fade_through(func() -> void: _show(screen), 0.2)


func _session_finished(sim: SessionSim) -> void:
	var report: Dictionary = SessionReport.apply(sim)
	var wrapup := WrapupScreen.new()
	wrapup.setup(game, report)
	wrapup.continued.connect(_next_session)
	_show(wrapup)


func _end_week() -> void:
	var summary: Dictionary = WeekRules.end_week(game)
	analytics.milestone_once("week_%d_completed" % int(summary.week))
	var screen := WeekScreen.new()
	screen.setup(game, summary)
	screen.continued.connect(func() -> void: _after_week(summary))
	var hold: float = 1.0 if not summary.milestone.is_empty() else 0.3
	fade_through(func() -> void:
		_show(screen)
		if not summary.milestone.is_empty():
			sounds.cue("milestone"), hold)


func _after_week(summary: Dictionary) -> void:
	if not summary.marathon.is_empty():
		var earned: Array = Unlocks.record(game, summary.marathon)
		for id in earned:
			analytics.milestone_once("achievement_%s" % id)
		game.keep_kit()
		_joined = Unlocks.newly_open(game)
		Unlocks.announce(game, _joined)
		_save_career()
		_save_or_hold(func() -> void:
			analytics.milestone_once("marathon_reached")
			analytics.run_ended(RunReport.ended(game, summary.marathon, "completed", analytics.run_seconds()))
			analytics.game_completed()
			_show_race(summary.marathon, 0))
		return
	_arrived = WeekRules.begin_week(game)
	_save_or_hold(_open_week)


## The planner on a new week, with a knock at the door if kit arrived.
func _open_week() -> void:
	show_planner()
	if not _arrived.is_empty():
		sounds.cue("delivery")


# --- Race day ---------------------------------------------------------------


func _show_race(results: Array, index: int) -> void:
	if index >= results.size():
		var finale := FinaleScreen.new()
		finale.setup(game, results, _joined)
		finale.new_requested.connect(_new_season)
		finale.title_requested.connect(show_title)
		fade_through(func() -> void: _show(finale))
		return
	var race := RaceScreen.new()
	race.setup(game, results[index])
	race.continued.connect(func() -> void: _show_race(results, index + 1))
	fade_through(func() -> void: _show(race), 1.4)


func can_quit() -> bool:
	return Display.can_quit()
