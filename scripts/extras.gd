extends Node
# EXTRAS SECTION (gameplay-flow branch): fielder variety and crowd/fielder reactions.
# Hooks live in main.gd (end_ball, _ready). Visual-only here, no scoring logic.

var m
const SKINS = [Color(0.78, 0.55, 0.38), Color(0.62, 0.42, 0.28), Color(0.88, 0.68, 0.50), Color(0.50, 0.33, 0.22), Color(0.72, 0.50, 0.34), Color(0.93, 0.74, 0.58)]
const HAIRS = [Color(0.10, 0.07, 0.06), Color(0.25, 0.14, 0.08), Color(0.05, 0.04, 0.04), Color(0.35, 0.22, 0.10)]
const SIZES = [1.0, 0.9, 1.08, 0.95, 1.04, 0.88]

func setup(main_node):
	m = main_node

func _tint(node: Node, skin: Color, hair: Color, shirt_shift: float):
	for c in node.get_children():
		if c is MeshInstance3D and c.material_override is StandardMaterial3D:
			var col: Color = c.material_override.albedo_color
			if col.is_equal_approx(m.COL.skin):
				c.material_override.albedo_color = skin
			elif col.is_equal_approx(Color(0.10, 0.07, 0.06)):
				c.material_override.albedo_color = hair
			elif col.is_equal_approx(m.COL.rust) or col.is_equal_approx(m.COL.blue):
				c.material_override.albedo_color = col.lightened(shirt_shift) if shirt_shift >= 0 else col.darkened(-shirt_shift)
		_tint(c, skin, hair, shirt_shift)

func vary_fielders():
	for i in range(m.fielders.size()):
		var f: Node3D = m.fielders[i]
		f.scale *= SIZES[i % SIZES.size()]
		_tint(f, SKINS[(i * 2 + 1) % SKINS.size()], HAIRS[i % HAIRS.size()], [0.0, 0.12, -0.12][i % 3])
	_tint(m.keeper, SKINS[4], HAIRS[2], 0.0)
	print("[extras] fielder variety applied to %d fielders" % m.fielders.size())

func _hop(f: Node3D, h: float, n: int, delay: float):
	var tw = create_tween()
	tw.tween_interval(delay)
	for i in range(n):
		tw.tween_property(f, "position:y", h, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(f, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _slump(f: Node3D, delay: float):
	var tw = create_tween()
	tw.tween_interval(delay)
	tw.tween_property(f, "rotation_degrees:x", 14.0, 0.25)
	tw.tween_interval(0.7)
	tw.tween_property(f, "rotation_degrees:x", 0.0, 0.3)

# kind: "six", "four", "wicket", "extra", "dot", "run"
func react(kind: String):
	match kind:
		"six":
			m.sfx("roar", -5.0)
			m.pigeon_flutter()
			for i in range(m.fielders.size()):
				_slump(m.fielders[i], 0.1 + 0.07 * i)
		"four":
			m.sfx("clap", -6.0)
			for i in range(m.fielders.size()):
				_slump(m.fielders[i], 0.15 + 0.05 * i)
		"wicket":
			m.sfx("groan", -7.0)
			for i in range(m.fielders.size()):
				_hop(m.fielders[i], 0.45, 2, 0.05 * i)
			_hop(m.keeper, 0.5, 2, 0.0)
		"extra":
			m.sfx("whistle", -10.0)
		"run":
			m.sfx("clap", -16.0, 1.2)
	print("[extras] reaction %s" % kind)

# ---------- difficulty ----------
const DIFFS = ["EASY", "NORMAL", "HARD"]
const WINDOW_MULT = [1.35, 1.0, 0.8]      # timing window scale
const CATCH_MULT = [0.7, 1.0, 1.2]        # fielders hold more catches on hard
const PACE_MULT = [1.12, 1.0, 0.9]        # delivery flight time scale (smaller = faster)
var diff_i = 1
var diff_btn: Button

func window_mult() -> float:
	return WINDOW_MULT[diff_i]

func add_difficulty_button(parent: Control):
	diff_btn = Button.new()
	if m.font: diff_btn.add_theme_font_override("font", m.font)
	diff_btn.add_theme_font_size_override("font_size", 18)
	diff_btn.add_theme_color_override("font_color", Color.WHITE)
	diff_btn.position = Vector2(327, 430)
	diff_btn.size = Vector2(200, 40)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.38, 0.22, 0.45)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.97, 0.92, 0.80)
	sb.set_border_width_all(2)
	diff_btn.add_theme_stylebox_override("normal", sb)
	diff_btn.add_theme_stylebox_override("hover", sb)
	diff_btn.add_theme_stylebox_override("pressed", sb)
	diff_btn.pressed.connect(cycle_difficulty)
	parent.add_child(diff_btn)
	_refresh_diff()

func cycle_difficulty():
	diff_i = (diff_i + 1) % DIFFS.size()
	_refresh_diff()
	m.sfx("tap", -12.0)

func _refresh_diff():
	if diff_btn:
		diff_btn.text = "LEVEL: " + DIFFS[diff_i]

func set_difficulty(name: String):
	var i = DIFFS.find(name.to_upper())
	if i >= 0:
		diff_i = i
		_refresh_diff()

func catch_prob(base: float, ball_speed: float) -> float:
	# faster hits are harder to hold
	return clamp(base * CATCH_MULT[diff_i] - 0.004 * max(ball_speed - 14.0, 0.0), 0.15, 0.97)

func on_drop():
	m.show_callout("DROPPED!", m.COL.gold)
	m.sfx("ooh", -8.0)
	print("[extras] catch dropped")

# ---------- pitch variety ----------
var pending_turn = 0.0

func pick_delivery() -> Dictionary:
	# practice stays plain. Hard difficulty mixes in more variation.
	if m.flow.mode == "practice":
		return {"name": "", "pace": PACE_MULT[1], "turn": 0.0}
	var r = m.rng.randf()
	var spin_p = [0.10, 0.18, 0.26][diff_i]
	var seam_p = [0.08, 0.14, 0.20][diff_i]
	var pace_p = [0.10, 0.14, 0.18][diff_i]
	var d = {"name": "", "pace": PACE_MULT[diff_i], "turn": 0.0}
	var sgn = 1.0 if m.rng.randf() < 0.5 else -1.0
	if r < spin_p:
		d.name = "SPIN"
		d.pace = PACE_MULT[diff_i] * 1.18
		d.turn = sgn * m.rng.randf_range(2.0, 3.6)
	elif r < spin_p + seam_p:
		d.name = "SEAM"
		d.turn = sgn * m.rng.randf_range(0.9, 1.7)
	elif r < spin_p + seam_p + pace_p:
		d.name = "FAST"
		d.pace = PACE_MULT[diff_i] * 0.82
	pending_turn = d.turn
	if d.name != "":
		m.show_timing(d.name + " BALL")
	return d

func apply_bounce_turn():
	if pending_turn != 0.0:
		m.ball_vel.x += pending_turn
		pending_turn = 0.0

# ---------- scorecard ----------
var c_balls = 0
var c_dots = 0
var c_runs_bat = 0
var c_extras = 0
var c_wides = 0
var c_nb = 0
var c_boundary_runs = 0

func reset_card():
	c_balls = 0
	c_dots = 0
	c_runs_bat = 0
	c_extras = 0
	c_wides = 0
	c_nb = 0
	c_boundary_runs = 0
	pending_turn = 0.0

func record(r: int, legal: bool, extra: int, wicket: bool, wide: bool, noball: bool):
	c_runs_bat += r
	c_extras += extra
	if wide: c_wides += 1
	if noball: c_nb += 1
	if legal or noball:
		# batter faces legal balls and no-balls, not wides
		c_balls += 1
		if r == 0 and not wicket:
			c_dots += 1
	if r == 4 or r == 6:
		c_boundary_runs += r

func scorecard_text() -> String:
	var sr = 0.0
	if c_balls > 0:
		sr = 100.0 * c_runs_bat / c_balls
	return "BALLS %d   DOTS %d   STRIKE RATE %d\nBOUNDARY RUNS %d   EXTRAS %d (W%d NB%d)\nLEVEL: %s" % [c_balls, c_dots, int(sr), c_boundary_runs, c_extras, c_wides, c_nb, DIFFS[diff_i]]
