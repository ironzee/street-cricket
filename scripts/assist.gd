extends Node
# Rooftop XI: aim assist, difficulty-tier assist levels, and LEAVE / BLOCK shots.
# Self-contained so it does not collide with other feature work. main.gd only calls the small
# hooks listed under HOOKS, and the on-screen buttons are built here into the live skin HUD.
#
# Difficulty tiers (EASY / NORMAL / HARD live in extras.gd) pick the default assist level:
#   EASY   FULL   timing magnet 45%, gap-finder +-0.40 rad, long aim guide, landing ring (extras)
#   NORMAL LIGHT  timing magnet 25%, gap-finder +-0.22 rad, short aim guide
#   HARD   OFF    nothing, you are on your own
# The ASSIST chip (top right, under pause) overrides the tier: AUTO > FULL > LIGHT > OFF.
#
# LEAVE (button, key L): shoulder arms. The batter holds the bat up and will not swing.
#   Outside the stumps it is a dot ("WELL LEFT"). On the stumps it is BOWLED. Wides still count.
# BLOCK (button, key B): forced defensive shot with a wider timing window and low edge risk.
#   Ball dies at your feet, no runs, no big edge.
#
# HOOKS in main.gd: setup (after cam_rig.setup), contact() (err, angle, ctx), _on_swing() guard,
#   step_ball() dot branch -> on_pass(), deliver() -> on_deliver(), pick_shot_kind() -> block pose,
#   _unhandled_input keys B and L. physics.resolve_shot honours ctx.force.

var m
var leaving := false
var block_next := false
var mode := -1            # -1 AUTO, 0 OFF, 1 LIGHT, 2 FULL
var st_left := 0
var st_blocks := 0
var guide: MeshInstance3D
var guide_mat: StandardMaterial3D
var btn_leave
var btn_block
var chip
var bot_leave := 0.0
var bot_block := 0.0

const TIER_LEVEL = [2, 1, 0]            # EASY, NORMAL, HARD
const MAGNET = [0.0, 0.25, 0.45]        # fraction of timing error forgiven
const GAP_RAD = [0.0, 0.22, 0.40]       # how far the aim may slide to find a gap
const LEVEL_NAMES = ["OFF", "LIGHT", "FULL"]
const BLOCK_WINDOW = 1.45               # block timing window multiplier

func setup(main_node):
	m = main_node
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--assist="):
			mode = a.get_slice("=", 1).to_int()
		elif a.begins_with("--bot-leave="):
			bot_leave = a.get_slice("=", 1).to_float()
		elif a.begins_with("--bot-block="):
			bot_block = a.get_slice("=", 1).to_float()
	var cfg = ConfigFile.new()
	if cfg.load("user://rooftop.cfg") == OK and mode == -1:
		mode = int(cfg.get_value("assist", "mode", -1))
	_build_guide()
	_build_buttons()

func level() -> int:
	if mode >= 0:
		return mode
	return TIER_LEVEL[clampi(m.ex.diff_i, 0, 2)]

func level_name() -> String:
	return LEVEL_NAMES[level()]

# ---------------------------------------------------------------- shot helpers
func assist_err(err: float) -> float:
	if block_next:
		return err
	return err * (1.0 - MAGNET[level()])

func window_boost() -> float:
	return BLOCK_WINDOW if block_next else 1.0

func forced_shot() -> String:
	return "DEFENCE" if block_next else ""

func _angdiff(a: float, b: float) -> float:
	return absf(atan2(sin(a - b), cos(a - b)))

# Slide the aim a little to the nearest gap between fielders. Direction: 0 = straight, + = off side.
func assist_angle(ang: float, bx: float) -> float:
	if block_next:
		return 0.0
	var lv = level()
	if lv == 0:
		return ang
	var rad = GAP_RAD[lv]
	var best = ang
	var best_score = -99.0
	for i in range(-6, 7):
		var cand = clampf(ang + rad * float(i) / 6.0, -1.45, 1.45)
		var mn = 0.6
		for f in m.fielders:
			if not is_instance_valid(f):
				continue
			var dx = f.position.x - bx
			var dz = f.position.z - m.Z_CONTACT
			if dx * dx + dz * dz > 900.0:
				continue
			mn = minf(mn, _angdiff(cand, atan2(dx, -dz)))
		var score = mn - 0.30 * absf(cand - ang)
		if score > best_score:
			best_score = score
			best = cand
	return best

func current_aim() -> float:
	return m.swipe_ang if m.use_swipe_ang else m.AIM_ANGLES[m.aim_idx]

# ---------------------------------------------------------------- leave and block
func can_act() -> bool:
	return m.state == m.FLIGHT and not m.resolved and m.swing_age > 0.45

func press_leave():
	if not can_act():
		return
	leaving = true
	block_next = false
	m.show_timing("LEAVE")
	m.sfx("leave_whoosh", -8.0)

func press_block():
	if not can_act():
		return
	leaving = false
	block_next = true
	m._on_swing()

func on_deliver():
	# a new ball: clear the last choice, then let the test bot make one
	leaving = false
	block_next = false
	if m.bot_mode == "human":
		var r = m.rng.randf()
		if r < bot_leave:
			leaving = true
			m.will_swing = false
		elif r < bot_leave + bot_block:
			block_next = true
			m.will_swing = true
			m.planned_err = clampf(m.planned_err, -0.1, 0.1)

# swing blocked? (called from _on_swing)
func swing_blocked() -> bool:
	return leaving

# the ball went past the bat and was not bowled
func on_pass():
	if leaving and not m.contacted:
		st_left += 1
		m.show_callout("WELL LEFT", m.COL.gold)
		m.sfx("ooh", -12.0)
		print("  [assist] ball left alone (%d)" % st_left)

func on_contact(res: Dictionary):
	if block_next and res.type != "miss":
		st_blocks += 1
		if res.type == "hit":
			m.show_callout("BLOCKED", m.COL.teal)
		print("  [assist] block %s (%d)" % [res.type, st_blocks])

# ---------------------------------------------------------------- visuals
func _build_guide():
	guide = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.6, 0.02, 1.0)
	guide.mesh = bm
	guide_mat = m.mat(Color(1.0, 0.95, 0.3), false, true, 0.6)
	guide.material_override = guide_mat
	guide.visible = false
	m.add_child(guide)

func _process(_d):
	if m == null:
		return
	# keep the bat up while leaving (main sets the idle pose each frame, this runs after it)
	if leaving and m.bat_pivot and m.state == m.FLIGHT:
		m.bat_pivot.rotation_degrees = Vector3(0, -55, 75)
	# aim guide on the roof while the ball is in flight and you have not swung
	var lv = level()
	var show = lv > 0 and m.state == m.FLIGHT and not m.resolved and m.swing_age > 0.45 and not leaving and not block_next
	if show:
		var bx = m.batter.position.x if m.batter else 0.55
		var ang = assist_angle(current_aim(), m.ball_pos.x)
		var len = 9.0 if lv == 2 else 4.5
		guide_mat.albedo_color.a = 0.6 if lv == 2 else 0.4
		(guide.mesh as BoxMesh).size = Vector3(0.6, 0.02, len)
		var dir = Vector3(sin(ang), 0.0, -cos(ang))
		guide.position = Vector3(bx, 0.09, m.Z_CONTACT) + dir * (len * 0.5 + 0.6)
		guide.rotation = Vector3(0, PI - ang, 0)
	guide.visible = show
	# buttons only on the batting side
	var on = m.state in [m.BOWL_RUNUP, m.BOWL_ARM, m.FLIGHT, m.HITBALL, m.BETWEEN]
	if btn_leave:
		btn_leave.visible = on and m.ui != null and m.ui.hud_r.visible
		btn_block.visible = btn_leave.visible
	if chip:
		chip.visible = m.ui != null and m.ui.hud_r.visible and on
		chip.text = "ASSIST: " + ("AUTO " if mode == -1 else "") + level_name()
		chip.queue_redraw()
	if btn_shot:
		btn_shot.visible = btn_leave.visible
		btn_pow.visible = btn_leave.visible
		btn_shot.text = "SHOT: " + SHOT_NAMES[shot_mode]
		btn_pow.text = "POWER: " + POW_NAMES[pow_mode]
		btn_shot.kind = "teal" if shot_mode == 0 else "orange"
		btn_pow.kind = "teal" if pow_mode == 0 else "orange"
		btn_shot.queue_redraw()
		btn_pow.queue_redraw()
	if btn_leave:
		btn_leave.kind = "orange" if leaving and m.state == m.FLIGHT else "teal_d"
		btn_leave.queue_redraw()
		btn_block.kind = "orange" if block_next and m.state == m.FLIGHT else "teal_d"
		btn_block.queue_redraw()

var shot_mode = 0   # 0 AUTO, 1 GROUND, 2 LOFT
var pow_mode = 0    # 0 AUTO (swipe length), 1 SOFT, 2 NORMAL, 3 HARD
var btn_shot: Control
var btn_pow: Control
const POW_NAMES = ["AUTO", "SOFT", "NORMAL", "HARD"]
const SHOT_NAMES = ["AUTO", "GROUND", "LOFT"]

func power_value(swipe_len: float, swiped: bool) -> float:
	if pow_mode > 0:
		return [0.7, 1.0, 1.3][pow_mode - 1]
	if not swiped:
		return 1.0
	if swipe_len < 60.0: return 0.75
	if swipe_len < 110.0: return 1.0
	if swipe_len < 170.0: return 1.15
	return 1.35

func _build_buttons():
	var u = m.ui
	if u == null:
		return
	btn_block = u.mk_btn(u.hud_r, "BLOCK", "teal_d", "", Vector2(30, -8), Vector2(106, 36), 15)
	btn_block.pressed.connect(press_block)
	btn_leave = u.mk_btn(u.hud_r, "LEAVE", "teal_d", "", Vector2(30, -50), Vector2(106, 36), 15)
	btn_leave.pressed.connect(press_leave)
	var top_r = u.get_node("top_r")
	btn_shot = u.mk_btn(u.hud_r, "SHOT: AUTO", "teal", "", Vector2(30, -92), Vector2(106, 36), 13)
	btn_shot.pressed.connect(func():
		shot_mode = (shot_mode + 1) % 3
		m.sfx("tap", -12.0))
	btn_pow = u.mk_btn(u.hud_r, "POWER: AUTO", "teal", "", Vector2(30, -134), Vector2(106, 36), 13)
	btn_pow.pressed.connect(func():
		pow_mode = (pow_mode + 1) % 4
		m.sfx("tap", -12.0))
	chip = u.mk_btn(top_r, "ASSIST", "cream", "", Vector2(58, 62), Vector2(130, 28), 12)
	chip.pressed.connect(cycle_mode)

func cycle_mode():
	# AUTO (tier decides) > FULL > LIGHT > OFF
	mode = -1 if mode == 0 else (2 if mode == -1 else mode - 1)
	var cfg = ConfigFile.new()
	cfg.load("user://rooftop.cfg")
	cfg.set_value("assist", "mode", mode)
	cfg.save("user://rooftop.cfg")
	m.sfx("tap", -12.0)
