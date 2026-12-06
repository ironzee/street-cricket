extends Node
# TOURNAMENT: 4-team league (user plays 3 group games, others simulated), top 2 reach the final.
# Points 2/win, ties broken by net run rate. State saved in the meta cfg ("tour" section).

var m
var meta
const TEAMS = ["SUN CHASERS", "MONSOON STRIKERS", "MIDNIGHT KITES", "ROOFTOP RAIDERS"]
# round r: user (team 0) vs opponent r+1; the other two teams play each other
const SIDE = [[2, 3], [1, 3], [1, 2]]
var active = false
var round_i = 0            # 0..2 group, 3 = final, 4 = finished
var tbl: Array = []        # per team {p,w,l,pts,rf,bf,ra,ba}
var final_pair: Array = [0, 1]
var champion = -1
var log_lines: Array = []

var panel: Control
var body: Label
var act_btn: Button
var title_lbl: Label
var pending_open = false
var shown_opp = 0

func setup(meta_node, main_node):
	meta = meta_node
	m = main_node
	load_state()
	_build()

func _new_tbl():
	var t = []
	for i in TEAMS.size():
		t.append({"p": 0, "w": 0, "l": 0, "pts": 0, "rf": 0, "bf": 0, "ra": 0, "ba": 0})
	return t

func start_new():
	active = true
	round_i = 0
	tbl = _new_tbl()
	champion = -1
	final_pair = [0, 1]
	log_lines = []
	save_state()

func nrr(i: int) -> float:
	var t = tbl[i]
	var f = float(t.rf) / max(float(t.bf) / 6.0, 0.01)
	var a = float(t.ra) / max(float(t.ba) / 6.0, 0.01)
	return f - a

func ranking() -> Array:
	var idx = [0, 1, 2, 3]
	idx.sort_custom(func(a, b):
		if tbl[a].pts != tbl[b].pts:
			return tbl[a].pts > tbl[b].pts
		return nrr(a) > nrr(b))
	return idx

func _apply(a: int, b: int, ar: int, ab: int, br: int, bb: int, a_wins: bool):
	for pair in [[a, ar, ab, br, bb, a_wins], [b, br, bb, ar, ab, not a_wins]]:
		var t = tbl[pair[0]]
		t.p += 1
		t.rf += pair[1]
		t.bf += pair[2]
		t.ra += pair[3]
		t.ba += pair[4]
		if pair[5]:
			t.w += 1
			t.pts += 2
		else:
			t.l += 1

func sim_pair(a: int, b: int) -> Array:
	var ra = m.flow.sim_ai_innings()
	var rb = m.flow.sim_ai_innings()
	var a_wins = ra[0] > rb[0] or (ra[0] == rb[0] and m.rng.randf() < 0.5)
	return [ra, rb, a_wins]

func current_opp() -> int:
	if round_i < 3:
		return round_i + 1
	return final_pair[1] if final_pair[0] == 0 else final_pair[0]

func user_in_final() -> bool:
	return final_pair.has(0)

# called from meta.on_match_end for tournament matches
# ur/ub: user runs/balls, orr/ob: opponent runs/balls
func record(win: bool, ur: int, ub: int, orr: int, ob: int, so: bool):
	if not active or round_i >= 4:
		return
	if round_i < 3:
		var opp = round_i + 1
		if so:
			ur = 0; ub = 0; orr = 0; ob = 0
		_apply(0, opp, ur, ub, orr, ob, win)
		var s = SIDE[round_i]
		var res = sim_pair(s[0], s[1])
		_apply(s[0], s[1], res[0][0], res[0][2], res[1][0], res[1][2], res[2])
		log_lines.append("R%d: %s %s %s" % [round_i + 1, "WON vs" if win else "LOST to", TEAMS[opp], "%d-%d" % [ur, orr]])
		round_i += 1
		if round_i == 3:
			var r = ranking()
			final_pair = [r[0], r[1]]
			if not user_in_final():
				champion = _sim_final()
				round_i = 4
	else:
		champion = 0 if win else current_opp()
		round_i = 4
		log_lines.append("FINAL: %s" % ("WON" if win else "LOST"))
	save_state()
	print("[tour] round now %d table %s champion %d" % [round_i, str(ranking()), champion])
	pending_open = true

func _sim_final() -> int:
	var res = sim_pair(final_pair[0], final_pair[1])
	return final_pair[0] if res[2] else final_pair[1]

func _process(_d):
	if pending_open and m.state == m.RESULT:
		pending_open = false
		await get_tree().create_timer(1.6).timeout
		open()

# ---------- UI ----------
func _build():
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	meta.root.add_child(panel)
	var dim = ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.15, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(dim)
	var box = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.93, 0.82)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(0.10, 0.42, 0.42)
	sb.set_border_width_all(5)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(177, 6)
	box.size = Vector2(500, 466)
	panel.add_child(box)
	title_lbl = meta._lab("TOURNAMENT", 30, Color(0.06, 0.27, 0.29), box, true)
	title_lbl.position = Vector2(0, 4)
	title_lbl.size = Vector2(500, 40)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body = meta._lab("", 17, Color(0.06, 0.27, 0.29), box)
	body.position = Vector2(20, 50)
	body.size = Vector2(460, 300)
	act_btn = meta._btn(box, "", 22, Vector2(30, 400), Vector2(260, 48), _on_act, Color(0.95, 0.48, 0.09))
	meta._btn(box, "CLOSE", 20, Vector2(320, 400), Vector2(150, 48), close, Color(0.38, 0.22, 0.45))

func open():
	m.sfx("tap", -12.0)
	refresh()
	panel.visible = true

func close():
	m.sfx("tap", -12.0)
	panel.visible = false

func _pad(s: String, n: int) -> String:
	while s.length() < n:
		s += " "
	return s

var grid_nodes: Array = []
const COLX = [0, 30, 215, 255, 295, 335, 395]

func _row(y: float, cells: Array, col: Color, size := 17):
	for k in cells.size():
		var l = meta._lab(str(cells[k]), size, col, panel.get_child(1))
		l.position = Vector2(20 + COLX[k], y)
		l.size = Vector2(60 if k > 1 else 185, 26)
		grid_nodes.append(l)

func refresh():
	for n in grid_nodes:
		n.queue_free()
	grid_nodes.clear()
	var ink = Color(0.06, 0.27, 0.29)
	if not active:
		body.position.y = 60
		body.text = "4 teams, 3 group games, then the top 2 meet in the final.\nWin = 2 points, ties split by net run rate.\nYour progress is saved on this device."
		act_btn.text = "START TOURNAMENT"
		return
	_row(52, ["#", "TEAM", "P", "W", "L", "PTS", "NRR"], Color(0.62, 0.30, 0.10), 15)
	var r = ranking()
	for k in r.size():
		var i = r[k]
		var x = tbl[i]
		_row(80 + k * 30, [k + 1, TEAMS[i] + (" *" if i == 0 else ""), x.p, x.w, x.l, x.pts, "%+.2f" % nrr(i)], ink if i != 0 else Color(0.80, 0.30, 0.05))
	var t = ""
	if round_i < 3:
		t += "NEXT: GROUP GAME %d of 3 vs %s\n" % [round_i + 1, TEAMS[round_i + 1]]
		act_btn.text = "PLAY NEXT MATCH"
	elif round_i == 3:
		t += "FINAL: %s vs %s\n" % [TEAMS[final_pair[0]], TEAMS[final_pair[1]]]
		act_btn.text = "PLAY THE FINAL"
	else:
		if champion == 0:
			t += "YOU ARE THE CHAMPIONS!\n"
		elif not user_in_final():
			t += "You missed the final. CHAMPIONS: %s\n" % TEAMS[champion]
		else:
			t += "Final lost. CHAMPIONS: %s\n" % TEAMS[champion]
		act_btn.text = "NEW TOURNAMENT"
	for l in log_lines.slice(max(0, log_lines.size() - 4)):
		t += l + "\n"
	body.position.y = 208
	body.text = t

func _on_act():
	if not active or round_i >= 4:
		start_new()
		refresh()
		return
	shown_opp = current_opp()
	panel.visible = false
	m.ui.goto("")
	m.flow._on_play_match()

# ---------- persistence ----------
func save_state():
	var c = meta.cfg
	c.set_value("tour", "active", active)
	c.set_value("tour", "round", round_i)
	c.set_value("tour", "tbl", tbl)
	c.set_value("tour", "final", final_pair)
	c.set_value("tour", "champ", champion)
	c.set_value("tour", "log", log_lines)
	c.save(meta.PATH)

func load_state():
	var c = meta.cfg
	tbl = _new_tbl()
	active = c.get_value("tour", "active", false)
	round_i = c.get_value("tour", "round", 0)
	var tt = c.get_value("tour", "tbl", [])
	if tt.size() == 4:
		tbl = tt
	final_pair = c.get_value("tour", "final", [0, 1])
	champion = c.get_value("tour", "champ", -1)
	log_lines = c.get_value("tour", "log", [])
	if "--tour" in OS.get_cmdline_user_args() and not active:
		start_new()

# ---------- CAREER RECORDS ----------
var rec_panel: Control
var rec_lbl: Label
var bat_btn: Button

func _bat_action():
	var i = meta.bat_view
	var cost = meta.BATS[i][2]
	if meta.bat_owned.has(i):
		meta.bat_sel = i
	elif meta.coins >= cost:
		meta.coins -= cost
		meta.bat_owned.append(i)
		meta.bat_sel = i
	else:
		m.sfx("ooh", -12.0)
		return
	meta.apply_bat()
	meta.save_all()
	m.sfx("tap", -8.0)
	open_records()

func build_records():
	rec_panel = Control.new()
	rec_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	rec_panel.visible = false
	meta.root.add_child(rec_panel)
	var dim = ColorRect.new()
	dim.color = Color(0.1, 0.05, 0.15, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	rec_panel.add_child(dim)
	var box = Panel.new()
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.93, 0.82)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(0.31, 0.16, 0.42)
	sb.set_border_width_all(5)
	box.add_theme_stylebox_override("panel", sb)
	box.position = Vector2(177, 6)
	box.size = Vector2(500, 466)
	rec_panel.add_child(box)
	var t = meta._lab("CAREER RECORDS", 30, Color(0.31, 0.16, 0.42), box, true)
	t.position = Vector2(0, 4)
	t.size = Vector2(500, 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rec_lbl = meta._lab("", 16, Color(0.06, 0.27, 0.29), box)
	rec_lbl.position = Vector2(30, 50)
	rec_lbl.size = Vector2(440, 340)
	meta._btn(box, "NEXT BAT", 17, Vector2(30, 402), Vector2(130, 48), func():
		meta.bat_view = (meta.bat_view + 1) % meta.BATS.size()
		m.sfx("tap", -12.0)
		open_records(), Color(0.16, 0.28, 0.52))
	bat_btn = meta._btn(box, "", 17, Vector2(175, 402), Vector2(150, 48), _bat_action, Color(0.95, 0.48, 0.09))
	meta._btn(box, "CLOSE", 17, Vector2(340, 402), Vector2(130, 48), func():
		m.sfx("tap", -12.0)
		rec_panel.visible = false, Color(0.38, 0.22, 0.45))

func open_records():
	if rec_panel == null:
		build_records()
	var s = meta.stats
	var wr = 0 if s.matches == 0 else int(round(100.0 * s.wins / s.matches))
	var champs = 0
	for l in log_lines:
		if l == "FINAL: WON": champs += 1
	var econ = "-" if s.bowl_balls == 0 else "%.1f" % (6.0 * s.bowl_runs / s.bowl_balls)
	var bestf = "-" if s.bowl_balls == 0 else "%d/%d" % [s.bowl_best_w, s.bowl_best_r]
	rec_lbl.text = "LEVEL %d   XP %d\nMATCHES %d   WINS %d   WIN RATE %d%%\nBEST WIN STREAK %d (NOW %d)   SUPER WINS %d\nBEST SCORE %d   CAREER RUNS %d\nSIXES %d   FOURS %d\nBOWLING: WICKETS %d   ECONOMY %s   BEST %s\nBALLS BOWLED %d   3+ WICKET HAULS %d\nACHIEVEMENTS %d / %d   TOURNAMENT: %s" % [meta.level_of(s.xp), s.xp, s.matches, s.wins, wr, s.best_streak, s.streak, s.super_wins, s.best_score, s.total_runs, s.sixes, s.fours, s.bowl_wkts, econ, bestf, s.bowl_balls, s.bowl_hauls, meta.unlocked.size(), meta.ACH.size(), ("CHAMPIONS" if champion == 0 else "IN PROGRESS") if active else "NOT STARTED"]
	meta.check_week()
	var ms = ""
	for i in meta.MISSIONS.size():
		ms += "\n  %s %d/%d%s" % [meta.MISSIONS[i][2], meta.mission_progress(i), meta.MISSIONS[i][1], " OK" if meta.week_done.has(i) else ""]
	rec_lbl.text += "\nCOINS %d   WEEKLY MISSIONS:" % meta.coins + ms
	var bi = meta.bat_view
	rec_lbl.text += "\nBAT SHOP: %s%s" % [meta.BATS[bi][0], " (IN USE)" if meta.bat_sel == bi else (" (OWNED)" if meta.bat_owned.has(bi) else " - %d COINS" % meta.BATS[bi][2])]
	bat_btn.text = "USE" if meta.bat_owned.has(bi) else "BUY %d" % meta.BATS[bi][2]
	rec_lbl.text += "\nRECENT: " + (", ".join(meta.history.slice(max(0, meta.history.size() - 4))) if meta.history.size() > 0 else "NONE YET")
	m.sfx("tap", -12.0)
	rec_panel.visible = true
