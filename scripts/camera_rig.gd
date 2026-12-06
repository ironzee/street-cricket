extends Node
# CAMERA SECTION (camera-follow): batting view at delivery, smooth ball-follow after a hit,
# zoom out for long hits and run-chasing, short slow-mo punch-in on FOUR and SIX, pickup hold,
# glide back to the batting view for the next ball. The bowling view (bowling.gd) owns its own camera.
var m
var pos := Vector3.ZERO
var look := Vector3.ZERO
var fov = 64.0
var hold_t = 0.0
var hold_target := Vector3.ZERO
var punch = 0.0
var was_bowling = false
var slow_token = 0
var follow_on = true

# framing limits that keep the whole roof in view
const POS_MIN = Vector3(-7.0, 4.64, 16.6)
const POS_MAX = Vector3(7.0, 8.6, 23.0)
const LOOK_LIM = 14.0
const FOV_MAX_EXTRA = 12.0

func setup(main_node):
	m = main_node
	pos = m.cam_base
	look = m.BAT_LOOK
	fov = m.BAT_FOV

var cine_t := 0.0
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO

# closer low side cut on a diving catch, with a short slow-mo beat
func catch_cut(fpos: Vector3, fwd: Vector3):
	cine_t = 1.7
	var side = Vector3(-fwd.z, 0, fwd.x)
	if side.z < 0.0:
		side = -side  # camera on the batting-camera side, so nobody blocks the dive
	cine_pos = fpos + side * 4.2 + Vector3(0, 1.0, 0) + fwd * 2.4
	cine_look = fpos + Vector3(0, 0.55, 0) + fwd * 0.3
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.9, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

# bowled / run out: close cut on the broken stumps with a short slow-mo
func stump_cut(base: Vector3, away: Vector3):
	cine_t = 1.5
	cine_pos = base + Vector3(3.2, 1.3, 0.7 * (1.0 if away.z > 0.0 else -1.0))
	cine_look = base + Vector3(0, 0.5, 0.5 * away.z)
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.8, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

func _damp(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)

# returns false while another system (bowling view) owns the camera
func update(dt: float, shake: Vector3) -> bool:
	if m.state == m.BOWLING:
		was_bowling = true
		return false
	if was_bowling:
		was_bowling = false
		pos = m.cam_base
		look = m.BAT_LOOK
		fov = m.BAT_FOV
	if m.state == m.TITLE or m.state == m.FLOWMENU:
		# photo-style intro: slow sweep across the skyline that settles on the roof
		var k = clamp(m.elapsed / 13.0, 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k)
		pos = Vector3(-24.0, 10.5, 26.0).lerp(m.cam_base, k)
		look = Vector3(-34.0, 11.0, -34.0).lerp(m.BAT_LOOK, k)
		m.cam.position = pos + shake
		m.cam.fov = lerp(56.0, m.BAT_FOV, k)
		m.cam.look_at(look, Vector3.UP)
		return true
	if cine_t > 0.0:
		cine_t -= dt / maxf(Engine.time_scale, 0.1)
		pos = pos.lerp(cine_pos, _damp(6.0, dt))
		look = look.lerp(cine_look, _damp(8.0, dt))
		fov = lerp(fov, 46.0, _damp(5.0, dt))
		m.cam.position = pos + shake
		m.cam.fov = fov
		m.cam.look_at(look, Vector3.UP)
		return true
	if not follow_on:
		return false
	var following = m.state == m.HITBALL or (m.state == m.BETWEEN and hold_t > 0.0)
	var tpos: Vector3 = m.cam_base
	var tlook: Vector3 = m.BAT_LOOK
	var tfov = m.BAT_FOV
	var rate_p = 2.0
	var rate_l = 2.2
	if following:
		var bp: Vector3 = m.ball_pos if m.state == m.HITBALL else hold_target
		hold_target = bp
		var lead = m.ball_vel * 0.12 if m.state == m.HITBALL else Vector3.ZERO
		var dist = Vector2(bp.x, bp.z - m.Z_CONTACT).length()
		tlook = Vector3(clamp(bp.x + lead.x, -LOOK_LIM, LOOK_LIM), clamp(bp.y * 0.4 + 0.7, 0.8, 2.6), clamp(bp.z + lead.z, -LOOK_LIM, 10.0))
		tpos = m.cam_base + Vector3(bp.x * 0.22, dist * 0.12, dist * 0.10)
		tpos = tpos.clamp(POS_MIN, POS_MAX)
		tfov = m.BAT_FOV + clamp(dist * 0.5, 0.0, FOV_MAX_EXTRA)
		rate_p = 2.6
		rate_l = 4.5
	if m.state == m.BETWEEN and hold_t > 0.0:
		hold_t -= dt
	pos = pos.lerp(tpos, _damp(rate_p, dt))
	look = look.lerp(tlook, _damp(rate_l, dt))
	fov = lerp(fov, tfov, _damp(2.4, dt))
	punch = lerp(punch, 0.0, _damp(3.0, dt))
	m.cam.position = pos + shake
	m.cam.fov = fov - punch
	m.cam.look_at(look, Vector3.UP)
	return true

# FOUR / SIX: slow-mo beat, FOV punch, longer hold on the ball before gliding back
func highlight(kind: String):
	hold_t = 0.7 if kind == "six" else 0.5
	punch = 9.0 if kind == "six" else 5.0
	if m.fast:
		return
	slow_token += 1
	var tok = slow_token
	Engine.time_scale = 0.4
	await get_tree().create_timer(0.55 if kind == "six" else 0.4, true, false, true).timeout
	if tok == slow_token:
		Engine.time_scale = 1.0

# ball fielded: brief hold so the pickup is visible
func pickup():
	hold_t = max(hold_t, 0.35)

func reset():
	cine_t = 0.0
	slow_token += 1
	Engine.time_scale = 1.0
	hold_t = 0.0
	# hard-snap to the batting view so a new innings never inherits a stale
	# bowling camera, wherever the previous innings left things
	was_bowling = false
	pos = m.cam_base
	look = m.BAT_LOOK
	fov = m.BAT_FOV
	m.cam.position = m.cam_base
	m.cam.fov = m.BAT_FOV
	m.cam.look_at(m.BAT_LOOK, Vector3.UP)
