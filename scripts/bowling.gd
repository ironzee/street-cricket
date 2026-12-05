extends Node
# BOWLING SECTION (gameplay-screens): the user bowls. Bowler-end camera, a direction slider and a
# power bar that you lock with RELEASE (tap 1 locks direction, tap 2 locks power), then an AI
# batter answers. Input hook: bowl_release() (RELEASE button, Space, Enter all call it).
var m
var active = false
var phase = "none"      # dir, power, fly, hit, gap
var t = 0.0
var dir_v = 0.0
var pow_v = 0.0
var locked_dir = 0.0
var kind = "first"      # first innings or chase
var target = 0
var r_runs = 0
var r_wkts = 0
var r_balls = 0
var bot = false
var bot_dir = 0.3
var bot_pow = 0.8
var bot_timer = 0.0
var shots_dir = ""
var shot_n = 0
# delivery
var pos = Vector3.ZERO
var vel = Vector3.ZERO
var outcome = "dot"
var out_runs = 0
var deliv_x = 0.0
var deliv_q = 0.0
var passed = false
var hit_dir = Vector3.ZERO
var hit_t = 0.0
var saved_cam_base = Vector3.ZERO
var hidden_nodes: Array = []

func setup(main):
	m = main
	for a in OS.get_cmdline_user_args():
		if a == "--bowl-auto": bot = true
		elif a.begins_with("--bowl-shots="): shots_dir = a.get_slice("=", 1)
	if m.ui != null:
		m.ui.bowl_released.connect(bowl_release)

func interactive() -> bool:
	return (not m.auto_play) or bot

func start(tgt: int, k: String):
	kind = k
	target = tgt
	r_runs = 0
	r_wkts = 0
	r_balls = 0
	active = true
	saved_cam_base = m.cam_base
	m.cam_base = Vector3(0.2, 3.3, -16.8)
	m.cam.position = m.cam_base
	m.cam.look_at(Vector3(0.0, 0.9, 8.0), Vector3.UP)
	m.cam.fov = 46
	m.bowler.visible = false
	m.nonstriker.visible = false
	hide_bat_controls()
	m.state = m.BOWLING
	m.chase_ticker.visible = true
	m.ball.visible = false
	update_ticker()
	m.ui.show_bowl_hud(true)
	m.show_callout("YOU BOWL", m.COL.gold)
	begin_ball()

func begin_ball():
	phase = "dir"
	t = 0.0
	dir_v = 0.0
	pow_v = 0.0
	passed = false
	m.ball.visible = false
	m.ui.show_bowl_hud(true)
	m.ui.set_bowl_dir(0.0)
	m.ui.set_bowl_power(0.0)
	bot_timer = 0.0
	bot_dir = m.rng.randf_range(0.05, 0.55)
	bot_pow = m.rng.randf_range(0.6, 0.9)
	if m.rng.randf() < 0.2:
		bot_dir = m.rng.randf_range(-1.0, 1.0)

func update_ticker():
	var tgt = "" if target <= 0 else "  (need %d off %d)" % [max(0, target - r_runs), m.TOTAL_BALLS - r_balls]
	m.chase_ticker.text = "MONSOON STRIKERS %d/%d  %s%s" % [r_runs, r_wkts, m.over_text(r_balls), tgt]

func _unhandled_input(e):
	if active and e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		bowl_release()

# INPUT HOOK: called by the RELEASE button (ui.bowl_released), Space and Enter.
func bowl_release():
	if not active or m.state != m.BOWLING:
		return
	if phase == "dir":
		locked_dir = dir_v
		phase = "power"
		t = 0.0
		m.sfx("tap", -10.0)
		if shots_dir != "" and r_balls == 2:
			m.save_shot("%s/aim.png" % shots_dir)
	elif phase == "power":
		deliver()

func _process(delta):
	if not active or m.state != m.BOWLING:
		return
	m.ui.stick.visible = false
	m.ui.bat_btn.visible = false
	var d = delta * (2.5 if m.fast else 1.0)
	t += d
	match phase:
		"dir":
			dir_v = sin(t * 2.1)
			m.ui.set_bowl_dir(dir_v)
			if bot and t >= 0.5 + bot_timer and abs(dir_v - bot_dir) < 0.12:
				bowl_release()
		"power":
			pow_v = abs(fmod(t * 1.15, 2.0) - 1.0)
			m.ui.set_bowl_power(pow_v)
			if bot and abs(pow_v - bot_pow) < 0.06 and t > 0.3:
				bowl_release()
		"fly":
			step_fly(d)
		"hit":
			step_hit(d)
		"gap":
			if t >= 0.9:
				next_ball_or_end()

func deliver():
	var x_t = locked_dir * 1.6
	var p = pow_v
	m.ui.show_bowl_hud(false)
	var T = lerp(1.25, 0.72, p)
	var z_t = clamp(2.6 + (0.7 - p) * 3.0 + m.rng.randf_range(-0.5, 0.5), 0.9, 4.8)
	pos = Vector3(0.1, 2.0, -9.0)
	vel.x = (x_t - pos.x) / T
	vel.z = (z_t - pos.z) / T
	vel.y = (0.0 - pos.y + 0.5 * m.GRAV * T * T) / T
	deliv_x = x_t
	# how good was the ball? line near off stump, a good length, decent pace
	var line_q = 1.0 - clamp(abs(abs(x_t) - 0.3) / 1.0, 0.0, 1.0)
	var len_q = 1.0 - clamp(abs(z_t - 2.6) / 2.5, 0.0, 1.0)
	var pow_q = 1.0 - clamp(abs(p - 0.8) / 0.8, 0.0, 1.0)
	deliv_q = (line_q + len_q + pow_q) / 3.0
	decide(x_t, p)
	m.ball.visible = true
	m.ball.position = pos
	m.sfx("whoosh", -12.0, 0.8)
	phase = "fly"
	t = 0.0
	passed = false
	print("[bowl %d] dir=%.2f power=%.2f x=%.2f z=%.1f q=%.2f -> %s %d" % [r_balls + 1, locked_dir, p, x_t, z_t, deliv_q, outcome, out_runs])

func decide(x_t: float, p: float):
	out_runs = 0
	if abs(x_t) > 1.35:
		outcome = "wide"
		out_runs = 1
		return
	var q = deliv_q
	var skill = [1.0, 0.88, 0.72, 0.55, 0.45][min(r_wkts, 4)]
	var bowled_p = 0.0
	if abs(x_t) < 0.4:
		bowled_p = 0.12 + 0.30 * q * p
	var w = [
		0.12 + 0.38 * q,                          # dot
		0.26,                                     # 1
		0.10,                                     # 2
		0.04 + 0.26 * (1.0 - q) * skill,          # four
		0.01 + 0.15 * pow(1.0 - q, 1.6) * skill,  # six
		0.04 + 0.14 * q * (1.3 - skill) + 0.06 * p, # caught
	]
	if m.rng.randf() < bowled_p:
		outcome = "bowled"
		return
	var tot = 0.0
	for x in w: tot += x
	var roll = m.rng.randf() * tot
	var acc = 0.0
	var pick = 0
	for i in range(w.size()):
		acc += w[i]
		if roll <= acc:
			pick = i
			break
	match pick:
		0: outcome = "dot"
		1:
			outcome = "run"
			out_runs = 1
		2:
			outcome = "run"
			out_runs = 2
		3:
			outcome = "four"
			out_runs = 4
		4:
			outcome = "six"
			out_runs = 6
		_: outcome = "caught"

func step_fly(d: float):
	var steps = max(1, int(ceil(d / 0.008)))
	var sd = d / steps
	for i in range(steps):
		vel.y -= m.GRAV * sd
		pos += vel * sd
		if pos.y <= 0.16 and vel.y < 0:
			pos.y = 0.16
			vel.y = -vel.y * 0.72
			vel.x *= 0.93
			vel.z *= 0.93
			m.dust_puff(pos)
			m.sfx("bounce", -12.0, m.rng.randf_range(0.9, 1.1))
		if not passed and pos.z >= m.Z_CONTACT - 0.4:
			passed = true
			arrive()
			if phase != "fly":
				break
	m.ball.position = pos
	if phase == "fly" and passed and (pos.z >= 9.6 or t > 2.5):
		finish_ball()

func arrive():
	match outcome:
		"wide", "dot":
			if outcome == "dot":
				m.sfx("bat", -14.0, 0.7)
			# ball carries on to the keeper
		"bowled":
			# ball keeps going into the stumps
			pass
		_:
			swing_hit()

func swing_hit():
	m.sfx("bat", -4.0, 0.9 + 0.3 * deliv_q)
	var ang = m.rng.randf_range(-1.3, 1.3)
	hit_dir = Vector3(sin(ang), 0, -cos(ang))
	var sp = 9.0
	var up = 1.5
	match outcome:
		"run":
			sp = 6.0 + out_runs * 1.5
		"four":
			sp = 19.0
		"six":
			sp = 20.0
			up = 10.0
		"caught":
			sp = 11.0
			up = 7.5
	vel = hit_dir * sp
	vel.y = up
	phase = "hit"
	hit_t = 0.0

func step_hit(d: float):
	hit_t += d
	var steps = max(1, int(ceil(d / 0.008)))
	var sd = d / steps
	for i in range(steps):
		vel.y -= m.GRAV * sd
		pos += vel * sd
		if pos.y <= 0.16 and vel.y < 0:
			pos.y = 0.16
			vel.y = -vel.y * 0.5
			vel.x *= 0.86
			vel.z *= 0.86
	m.ball.position = pos
	if hit_t >= 1.0:
		finish_ball()

func finish_ball():
	ball_result()

func ball_result():
	var counted = outcome != "wide"
	if counted:
		r_balls += 1
	r_runs += out_runs
	var txt = ""
	var col = m.COL.teal
	match outcome:
		"wide":
			txt = "WIDE +1"
			col = m.COL.rust
		"dot":
			txt = "DOT BALL"
		"run":
			txt = "%d RUN%s" % [out_runs, "" if out_runs == 1 else "S"]
		"four":
			txt = "FOUR"
			col = m.COL.gold
			m.sfx("cheer", -10.0)
		"six":
			txt = "SIX"
			col = m.COL.gold
			m.sfx("cheer", -8.0)
		"bowled":
			txt = "BOWLED!"
			col = m.COL.red
			r_wkts += 1
			m.sfx("stumps", -5.0)
			m.sfx("cheer", -6.0)
		"caught":
			txt = "CAUGHT!"
			col = m.COL.red
			r_wkts += 1
			m.sfx("cheer", -6.0)
	m.show_callout(txt, col)
	update_ticker()
	if shots_dir != "":
		save_frame()
	phase = "gap"
	t = 0.0

func save_frame():
	shot_n += 1
	await m.save_shot("%s/b%d.png" % [shots_dir, shot_n])

func next_ball_or_end():
	if r_balls >= m.TOTAL_BALLS or r_wkts >= m.TOTAL_WICKETS or (target > 0 and r_runs >= target):
		end_innings()
	else:
		begin_ball()

func end_innings():
	active = false
	phase = "none"
	m.ui.show_bowl_hud(false)
	m.ball.visible = false
	m.bowler.visible = true
	m.nonstriker.visible = true
	restore_controls()
	m.cam_base = saved_cam_base
	m.cam.position = m.cam_base
	m.cam.fov = 62
	m.cam.look_at(Vector3(0.4, 1.2, -4), Vector3.UP)
	m.ai_runs = r_runs
	m.ai_wickets = r_wkts
	m.ai_balls = r_balls
	print("[bowl] innings over %d/%d off %d" % [r_runs, r_wkts, r_balls])
	if kind == "first":
		m.chase_ticker.visible = false
		m.flow.after_user_bowled(r_runs, r_wkts, r_balls)
	else:
		m.finish_match()

# batting controls (stick, bat button, timing bar) are hidden while the user bowls
func hide_bat_controls():
	hidden_nodes.clear()
	for host in [m.ui.hud_l, m.ui.hud_r, m.ui.hud_c]:
		for c in host.get_children():
			if c == m.ui.bowl_release or c == m.ui.bowl_group:
				continue
			if c is CanvasItem and c.visible:
				hidden_nodes.append(c)
				c.visible = false

func restore_controls():
	for c in hidden_nodes:
		if is_instance_valid(c):
			c.visible = true
	hidden_nodes.clear()
