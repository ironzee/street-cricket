extends Node
# META SECTION (gameplay-flow branch): settings (sound/music/level), saved stats and best score,
# achievements and streaks with toast banners, ambient crowd loop, bat sound variety.
# Saves to user:// (on the web export that is the browser's own persistent storage).

var m
const U = preload("res://scripts/ui_util.gd")
const CharsS = preload("res://scripts/chars.gd")
const PATH = "user://rooftopxi.cfg"
var cfg := ConfigFile.new()
var sfx_vol = 1.0
var music_vol = 0.5
var stats = {"matches": 0, "wins": 0, "streak": 0, "best_streak": 0, "best_score": 0, "total_runs": 0, "sixes": 0, "fours": 0, "super_wins": 0, "xp": 0, "daily_best": 0, "daily_date": "", "daily_plays": 0, "bowl_wkts": 0, "bowl_runs": 0, "bowl_balls": 0, "bowl_best_w": 0, "bowl_best_r": 0, "bowl_hauls": 0}
var unlocked: Array = []
var tour: Node = null
var history: Array = []
var coins = 0
const BATS = [["CLASSIC", Color(0, 0, 0, 0), 0], ["RED", Color(0.85, 0.12, 0.10), 80], ["BLUE", Color(0.15, 0.35, 0.90), 80], ["NEON GREEN", Color(0.30, 0.95, 0.25), 120], ["GOLD", Color(0.95, 0.75, 0.15), 200]]
var bat_owned: Array = [0]
var bat_sel = 0
var bat_view = 0

func apply_bat():
	CharsS.bat_tint = BATS[bat_sel][1]
	var b = m.get("batter") if m else null
	if b != null and b.has_meta("bat"):
		CharsS.tint_bat(b.get_meta("bat"))
var week_key_s = ""
var week_base = {"fours": 0, "sixes": 0, "wins": 0}
var week_done: Array = []
const MISSIONS = [["fours", 10, "HIT 10 FOURS", 40], ["sixes", 5, "HIT 5 SIXES", 50], ["wins", 3, "WIN 3 MATCHES", 60]]

func week_key() -> String:
	var d = int(Time.get_unix_time_from_system() / 86400.0)
	return "w%d" % int((d + 3) / 7)

func check_week():
	if week_key_s != week_key():
		week_key_s = week_key()
		week_base = {"fours": stats.fours, "sixes": stats.sixes, "wins": stats.wins}
		week_done = []

func mission_progress(i: int) -> int:
	check_week()
	var k = MISSIONS[i][0]
	return min(MISSIONS[i][1], stats[k] - week_base[k])

func check_missions():
	for i in MISSIONS.size():
		if mission_progress(i) >= MISSIONS[i][1] and not week_done.has(i):
			week_done.append(i)
			coins += MISSIONS[i][3]
			show_toast("MISSION DONE +%d COINS" % MISSIONS[i][3])

var layer: CanvasLayer
var root: Control
var gear: Button
var panel: Control
var lbl_sfx: Label
var lbl_music: Label
var lbl_stats: Label
var toast: Label
var toast_q: Array = []
var toast_busy = false
var ambient: AudioStreamPlayer
var boundary_run = 0
var six_run = 0
var last_perfect = 0
var first_six_seen = false

const ACH = {
	"first_six": "FIRST SIX",
	"two_sixes": "BACK-TO-BACK SIXES",
	"boundary_trio": "BOUNDARY STREAK x3",
	"perfect_five": "PERFECT x5 IN A MATCH",
	"thirty": "30+ RUNS IN A MATCH",
	"win_streak_3": "3 WINS IN A ROW",
	"chase_win": "SUCCESSFUL CHASE",
	"super_win": "SUPER OVER HERO",
	"career_100": "100 CAREER RUNS",
	"practice_done": "PRACTICE COMPLETE",
}

func setup(main_node):
	m = main_node
	U.load_fonts()
	load_all()
	check_week()
	if "--lefty" in OS.get_cmdline_user_args():
		lefty = true
	if "--rich" in OS.get_cmdline_user_args():
		coins = 500
		bat_owned = [0, 1]
		bat_sel = 1
		bat_view = 1
		pass
	apply_bat()
	if "--daily" in OS.get_cmdline_user_args():
		daily_on = true
	layer = CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	_build_gear()
	_build_panel()
	_build_toast()
	tour = load("res://scripts/tourney.gd").new()
	add_child(tour)
	tour.setup(self, m)
	ambient = AudioStreamPlayer.new()
	var st: AudioStreamWAV = m.SFX["ambient"].duplicate()
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = st.data.size() / 2
	ambient.stream = st
	add_child(ambient)
	apply_volumes()

func _process(_d):
	if gear:
		gear.visible = false  # the UI skin has its own gear buttons that call toggle_panel()
		var menu_ok = m.state == m.TITLE or m.state == m.FLOWMENU or m.state == m.PAUSED or m.state == m.RESULT
		if not menu_ok and panel.visible:
			panel.visible = false

# ---------- persistence ----------
func load_all():
	if cfg.load(PATH) == OK:
		sfx_vol = cfg.get_value("settings", "sfx", 1.0)
		m.tap_offset = cfg.get_value("settings", "tap_offset", 0.0)
		m.tap_announced = m.tap_offset
		music_vol = cfg.get_value("settings", "music", 0.5)
		for k in stats.keys():
			stats[k] = cfg.get_value("stats", k, stats[k])
		unlocked = cfg.get_value("ach", "unlocked", [])
		history = cfg.get_value("ach", "history", [])
		coins = cfg.get_value("ach", "coins", 0)
		bat_owned = cfg.get_value("ach", "bat_owned", [0])
		bat_sel = cfg.get_value("ach", "bat_sel", 0)
		lefty = cfg.get_value("ach", "lefty", false)
		week_key_s = cfg.get_value("ach", "week", "")
		week_base = cfg.get_value("ach", "week_base", week_base)
		week_done = cfg.get_value("ach", "week_done", [])
		print("[meta] loaded stats %s unlocked=%d" % [str(stats), unlocked.size()])
		m.ex.set_difficulty(cfg.get_value("settings", "level", "NORMAL")) if m.ex else null
		tod_mode = cfg.get_value("settings", "tod", "sunset")
		if tod_mode == "auto": tod_mode = "sunset"
		daily_on = cfg.get_value("settings", "daily", false)
		replay_on = cfg.get_value("settings", "replay", true)
		weather_mode = cfg.get_value("settings", "weather", "auto")
		call_deferred("_apply_modes")

func save_all():
	cfg.set_value("settings", "sfx", sfx_vol)
	cfg.set_value("settings", "music", music_vol)
	cfg.set_value("settings", "level", m.ex.DIFFS[m.ex.diff_i] if m.ex else "NORMAL")
	cfg.set_value("settings", "tod", tod_mode)
	cfg.set_value("settings", "daily", daily_on)
	cfg.set_value("settings", "replay", replay_on)
	cfg.set_value("settings", "weather", weather_mode)
	for k in stats.keys():
		cfg.set_value("stats", k, stats[k])
	cfg.set_value("ach", "unlocked", unlocked)
	cfg.set_value("ach", "history", history)
	cfg.set_value("ach", "coins", coins)
	cfg.set_value("ach", "bat_owned", bat_owned)
	cfg.set_value("ach", "bat_sel", bat_sel)
	cfg.set_value("ach", "lefty", lefty)
	cfg.set_value("ach", "week", week_key_s)
	cfg.set_value("ach", "week_base", week_base)
	cfg.set_value("ach", "week_done", week_done)
	cfg.save(PATH)

# ---------- audio ----------
func sfx_db() -> float:
	return linear_to_db(max(sfx_vol, 0.0001))

func apply_volumes():
	if ambient == null:
		return
	ambient.volume_db = -12.0 + linear_to_db(max(music_vol, 0.0001))
	if music_vol <= 0.001:
		ambient.stop()

func start_ambient():
	if music_vol > 0.001 and not ambient.playing:
		ambient.play()

func play_bat(q: float, power := 1.0, air := false, edge := false, defend := false):
	var pit = m.rng.randf_range(0.93, 1.07)
	if edge:
		m.sfx("bat_tick", -3.0, pit)
		return
	if defend:
		m.sfx("defend_thud", -3.0, pit)
		return
	var nm = "bat_crack" if q >= 1.0 else ("bat_thwack" if q > 0.5 else "bat_thud")
	if power < 0.85 and q < 1.0:
		nm = "bat_soft"
	elif power > 1.2 and q > 0.5:
		nm = "bat_full" if q < 1.0 else "bat_crack"
	m.sfx(nm, -2.0 if q >= 1.0 else -4.0, pit)
	if q >= 1.0 and power > 1.2:
		m.sfx("bat_full", -9.0, pit * 0.9)
	if air:
		m.sfx("loft_whoosh", -11.0, pit)
	elif q > 0.3:
		get_tree().create_timer(0.14).timeout.connect(func(): m.sfx("skid", -14.0, pit))
	if q >= 1.0:
		get_tree().create_timer(0.25).timeout.connect(func(): m.sfx("swell", -14.0))

var tod_mode := "sunset"    # day, sunset, night (chosen by the player; no per-over cycling)
var weather_mode := "auto"  # auto (team-based), clear, rain
var session_tod := "sunset"
var tod_btn: Button = null
var replay_on := true
var replay_btn: Button = null
var daily_btn: Button = null
var voice_btn: Button = null
var lefty_btn: Button = null
var lefty := false
var daily_on = false
var wx_btn: Button = null

# ---------- settings UI ----------
func _style(b: Button, col: Color):
	var sb = U.sbox(col, Color(0.97, 0.84, 0.55), 18, 3)
	var sbh = U.sbox(col.lightened(0.12), Color(0.97, 0.84, 0.55), 18, 3)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_color_override("font_color", Color(0.99, 0.94, 0.82))
	b.add_theme_font_override("font", U.F_HEAD)

func _lab(text: String, size: int, col: Color, parent: Node, head := false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", U.F_HEAD if head else U.F_BODY)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _btn(parent, text, size, pos, sz, cb, col = Color(0.10, 0.42, 0.42)) -> Button:
	var b = Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.position = pos
	b.size = sz
	_style(b, col)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_gear():
	gear = _btn(root, "SETTINGS", 14, Vector2(10, 438), Vector2(112, 34), toggle_panel, Color(0.38, 0.22, 0.45))
	gear.visible = false

func _build_panel():
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	root.add_child(panel)
	var dim = ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.15, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(dim)
	var box = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.93, 0.82)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(0.10, 0.42, 0.42)
	sb.set_border_width_all(5)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(207, 4)
	box.size = Vector2(440, 470)
	panel.add_child(box)
	var t = _lab("SETTINGS", 30, Color(0.06, 0.27, 0.29), box, true)
	t.position = Vector2(0, 2)
	t.size = Vector2(440, 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row = 46.0
	var items = [["SOUND", "sfx"], ["MUSIC", "music"]]
	for it in items:
		var nm = _lab(it[0], 20, Color(0.09, 0.16, 0.20), box)
		nm.position = Vector2(26, row + 6)
		_btn(box, "-", 22, Vector2(190, row), Vector2(44, 40), func(): _vol(it[1], -0.1), Color(0.82, 0.20, 0.12))
		var lb = _lab("", 22, Color(0.06, 0.27, 0.29), box)
		lb.position = Vector2(240, row + 6)
		lb.size = Vector2(80, 30)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_btn(box, "+", 22, Vector2(326, row), Vector2(44, 40), func(): _vol(it[1], 0.1))
		if it[1] == "sfx": lbl_sfx = lb
		else: lbl_music = lb
		row += 44
	var lv = _btn(box, "", 18, Vector2(130, row), Vector2(180, 40), func(): _cycle_level(), Color(0.31, 0.16, 0.42))
	lv.name = "lvbtn"
	row += 44
	tod_btn = _btn(box, "", 16, Vector2(40, row), Vector2(170, 40), func(): _cycle_tod(), Color(0.16, 0.28, 0.52))
	wx_btn = _btn(box, "", 16, Vector2(230, row), Vector2(170, 40), func(): _cycle_wx(), Color(0.20, 0.42, 0.50))
	row += 44
	daily_btn = _btn(box, "", 14, Vector2(30, row), Vector2(200, 40), func(): _toggle_daily(), Color(0.80, 0.36, 0.10))
	voice_btn = _btn(box, "", 14, Vector2(240, row), Vector2(170, 40), func():
		m.cm.cycle_mode()
		refresh_panel(), Color(0.16, 0.42, 0.50))
	lbl_stats = _lab("", 15, Color(0.06, 0.27, 0.29), box)
	lbl_stats.position = Vector2(20, row + 44)
	lbl_stats.size = Vector2(400, 130)
	lbl_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(box, "SOUND TEST", 12, Vector2(12, 424), Vector2(100, 40), func():
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.rxiBeep && window.rxiBeep()", true)
		m.sfx("bat_crack", 0.0)
		m.sfx("cheer", -6.0), Color(0.16, 0.42, 0.50))
	replay_btn = _btn(box, "", 12, Vector2(220, 424), Vector2(100, 40), func():
		replay_on = not replay_on
		save_all()
		refresh_panel(), Color(0.20, 0.42, 0.50))
	lefty_btn = _btn(box, "", 12, Vector2(116, 424), Vector2(100, 40), func():
		lefty = not lefty
		save_all()
		refresh_panel(), Color(0.31, 0.16, 0.42))
	_btn(box, "CLOSE", 16, Vector2(324, 424), Vector2(104, 40), toggle_panel, Color(0.95, 0.48, 0.09))

func toggle_panel():
	m.sfx("tap", -12.0)
	panel.visible = not panel.visible
	if panel.visible:
		refresh_panel()
	else:
		save_all()

func _vol(which: String, d: float):
	if which == "sfx":
		sfx_vol = clamp(snappedf(sfx_vol + d, 0.1), 0.0, 1.0)
	else:
		music_vol = clamp(snappedf(music_vol + d, 0.1), 0.0, 1.0)
		if music_vol > 0.001 and m.state != m.TITLE:
			start_ambient()
	apply_volumes()
	m.sfx("tap", -8.0)
	refresh_panel()

# DAILY CHALLENGE: one seed per calendar day for everyone, so the same deliveries come up for all players
func daily_key() -> String:
	var d = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

func daily_seed() -> int:
	return hash("rooftopxi-" + daily_key()) & 0x7fffffff

func _toggle_daily():
	daily_on = not daily_on
	m.sfx("tap", -12.0)
	refresh_panel()

# XP and levels: 1 level per rising step, shown in settings and as a toast on level-up
func level_of(xp: int) -> int:
	return 1 + int(sqrt(float(xp) / 40.0))

func xp_to_next() -> int:
	var lv = level_of(stats.xp)
	return lv * lv * 40 - stats.xp

func _cycle_level():
	m.ex.cycle_difficulty()
	refresh_panel()

func _cycle_tod():
	var order = ["day", "sunset", "night"]
	tod_mode = order[(order.find(tod_mode) + 1) % order.size()]
	m.sfx("tap", -12.0)
	_apply_tod()
	refresh_panel()

func _cycle_wx():
	var order = ["auto", "clear", "rain"]
	weather_mode = order[(order.find(weather_mode) + 1) % order.size()]
	m.sfx("tap", -12.0)
	_apply_weather()
	refresh_panel()

func _apply_tod():
	if tod_mode == "auto":
		m.set_time_of_day(session_tod)
	else:
		m.set_time_of_day(tod_mode)

func _apply_weather():
	if weather_mode == "auto":
		m.rain_on = m.bat_team == "monsoon" or m.field_team == "monsoon"
	else:
		m.rain_on = weather_mode == "rain"
	if m.wet_shine:
		m.wet_shine.visible = m.rain_on
	m.apply_quality(m.quality)

func save_field(home: Array):
	var arr: Array = []
	for h in home:
		arr.append([h.x, h.z])
	cfg.set_value("settings", "field_spots", arr)
	cfg.save(PATH)

func load_field() -> Array:
	var out: Array = []
	var arr: Array = cfg.get_value("settings", "field_spots", [])
	for p in arr:
		if p is Array and p.size() == 2:
			out.append(Vector2(float(p[0]), float(p[1])))
	return out

func clear_field():
	cfg.set_value("settings", "field_spots", [])
	cfg.save(PATH)

func _apply_modes():
	session_tod = m.tod_name
	_apply_tod()
	_apply_weather()
	refresh_panel()

func refresh_panel():
	lbl_sfx.text = "%d%%" % int(round(sfx_vol * 100))
	lbl_music.text = "%d%%" % int(round(music_vol * 100))
	var b: Button = panel.get_child(1).get_node("lvbtn")
	b.text = "LEVEL: " + m.ex.DIFFS[m.ex.diff_i]
	if tod_btn:
		tod_btn.text = "TIME: " + tod_mode.to_upper()
	if wx_btn:
		wx_btn.text = "WEATHER: " + weather_mode.to_upper()
	if daily_btn:
		daily_btn.text = "DAILY CHALLENGE: " + ("ON" if daily_on else "OFF")
	if replay_btn:
		replay_btn.text = "REPLAY: " + ("ON" if replay_on else "OFF")
	if lefty_btn:
		lefty_btn.text = "BATTER: " + ("LEFT" if lefty else "RIGHT")
	if voice_btn and m.cm:
		voice_btn.text = "COMMENTARY: " + ("ON" if m.cm.mode == 2 else "OFF")
	lbl_stats.text = "LEVEL %d  XP %d (%d TO NEXT)\nDAILY BEST %d\n" % [level_of(stats.xp), stats.xp, xp_to_next(), stats.daily_best if stats.daily_date == daily_key() else 0] + "MATCHES %d   WINS %d   WIN STREAK %d (BEST %d)\nBEST SCORE %d   CAREER RUNS %d\nSIXES %d   FOURS %d\nACHIEVEMENTS %d / %d" % [stats.matches, stats.wins, stats.streak, stats.best_streak, stats.best_score, stats.total_runs, stats.sixes, stats.fours, unlocked.size(), ACH.size()]

# ---------- toasts ----------
func _build_toast():
	toast = _lab("", 17, Color(0.25, 0.13, 0.02), root, true)
	toast.position = Vector2(12, -60)
	toast.size = Vector2(290, 38)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb = U.sbox(Color(0.99, 0.80, 0.28), Color(0.99, 0.94, 0.82), 19, 3)
	toast.add_theme_stylebox_override("normal", sb)

func show_toast(text: String):
	toast_q.append(text)
	print("[meta] toast: " + text)
	if not toast_busy:
		_next_toast()

func _next_toast():
	if toast_q.is_empty():
		toast_busy = false
		return
	toast_busy = true
	toast.text = toast_q.pop_front()
	var tw = create_tween()
	tw.tween_property(toast, "position:y", 62.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(toast, "position:y", -60.0, 0.25)
	tw.tween_callback(_next_toast)

func unlock(id: String):
	if unlocked.has(id):
		return
	unlocked.append(id)
	m.sfx("whistle", -8.0, 1.3)
	show_toast("ACHIEVEMENT: " + ACH[id])
	save_all()

# ---------- hooks from main ----------
func on_innings_start():
	boundary_run = 0
	six_run = 0
	last_perfect = 0
	start_ambient()

func on_ball(r: int, wicket: bool):
	if m.flow.mode == "practice":
		return
	if r >= 4:
		boundary_run += 1
		if boundary_run == 3:
			show_toast("BOUNDARY STREAK x3!")
			unlock("boundary_trio")
	elif r > 0 or wicket or r == 0:
		boundary_run = 0
	if r == 6:
		unlock("first_six")
		six_run += 1
		if six_run >= 2:
			unlock("two_sixes")
	else:
		six_run = 0
	if m.st_perfect >= 5:
		unlock("perfect_five")
	if m.runs >= 30:
		unlock("thirty")

func on_practice():
	unlock("practice_done")
	save_all()

func on_match_end(win: bool, tie: bool, super_win := false):
	var lv0 = level_of(stats.xp)
	stats.xp += m.runs + (30 if win else 8) + 4 * m.st_sixes + 2 * m.st_fours
	if level_of(stats.xp) > lv0:
		show_toast("LEVEL UP: %d" % level_of(stats.xp))
	if daily_on:
		stats.daily_plays += 1
		if stats.daily_date != daily_key():
			stats.daily_date = daily_key()
			stats.daily_best = 0
		if m.runs > stats.daily_best:
			stats.daily_best = m.runs
			show_toast("DAILY BEST: %d" % m.runs)
	if tour and tour.active and tour.round_i < 4 and m.flow.mode != "practice":
		var so = m.flow.super_over
		var orr = m.flow.ai_first_runs if m.flow.chasing else m.ai_runs
		var ob = m.flow.ai_first_balls if m.flow.chasing else m.ai_balls
		var ow = m.flow.ai_first_wkts if m.flow.chasing else m.ai_wickets
		var ub = m.TOTAL_BALLS if m.wickets >= m.TOTAL_WICKETS else m.balls
		if ow >= m.TOTAL_WICKETS: ob = m.TOTAL_BALLS
		tour.record(win, m.runs, ub, orr, ob, so)
	if m.flow.mode != "practice":
		var hr = m.flow.ai_first_runs if m.flow.chasing else m.ai_runs
		history.append("%s %d - %d%s" % ["TIE" if tie else ("WIN" if win else "LOSS"), m.runs, hr, " (SO)" if m.flow.super_over else ""])
		if history.size() > 8:
			history.pop_front()
	if m.flow.mode != "practice":
		var bw = m.flow.ai_first_wkts if m.flow.chasing else m.ai_wickets
		var br = m.flow.ai_first_runs if m.flow.chasing else m.ai_runs
		var bb = m.flow.ai_first_balls if m.flow.chasing else m.ai_balls
		stats.bowl_wkts += bw
		stats.bowl_runs += br
		stats.bowl_balls += bb
		if bw > stats.bowl_best_w or (bw == stats.bowl_best_w and br < stats.bowl_best_r):
			stats.bowl_best_w = bw
			stats.bowl_best_r = br
		if bw >= 3:
			stats.bowl_hauls += 1
	stats.matches += 1
	stats.total_runs += m.runs
	stats.sixes += m.st_sixes
	stats.fours += m.st_fours
	if win:
		stats.wins += 1
		stats.streak += 1
		stats.best_streak = max(stats.best_streak, stats.streak)
		if stats.streak >= 3:
			unlock("win_streak_3")
		if m.flow.chasing:
			unlock("chase_win")
	elif not tie:
		stats.streak = 0
	if super_win:
		stats.super_wins += 1
		unlock("super_win")
	if m.runs > stats.best_score and not m.flow.super_over:
		if stats.best_score > 0:
			show_toast("NEW BEST SCORE: %d" % m.runs)
		stats.best_score = m.runs
	if stats.total_runs >= 100:
		unlock("career_100")
	if m.flow.mode != "practice":
		var earn = m.runs / 2 + (10 if win else 2)
		coins += earn
		show_toast("+%d COINS" % earn)
		check_missions()
	save_all()
	print("[meta] saved stats %s" % str(stats))
