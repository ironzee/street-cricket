extends Node
# COMMENTARY: ball-by-ball commentary lines with subtitles, plus crowd chants (on-screen
# chant text and a chant sound synthesised in code, so no new asset files).
# Lives on its own CanvasLayer. main.gd only creates it and calls on_ball() / on_ai_ball().
# Modes: 0 = off, 1 = subtitles + chants, 2 = subtitles + chants + spoken voice (web only,
# uses the browser's built-in speech, free). The CC button cycles the modes.

var m
var layer: CanvasLayer
var panel: Panel
var comm_label: Label
var chant_label: Label
var cc_btn: Button
var mode = 1
var tw: Tween
var chant_tw: Tween
var last_line = {}
var streak_dots = 0
var streak_runs = 0
var chants := {}
var player: AudioStreamPlayer
var lines_log: Array = []

const CFG = "user://commentary.cfg"

const L = {
	"dot": ["Dot ball. Tight line, nothing to hit.", "Defended back to the bowler.", "Beaten! Straight past the outside edge.", "No run. The bowler is pleased with that.", "Solid forward defence. Nothing doing.", "Good length, good pace, no room to swing.", "Leaves it alone. The keeper gathers.", "Dot ball, and the pressure builds."],
	"one": ["Pushed into the gap for one.", "Quick single, and they scamper through.", "Nudged away, one more on the board.", "Worked off the pads for a single.", "Sharp running between the wickets.", "Just a single, but it keeps things ticking."],
	"two": ["Placed well, they come back for two.", "Two runs! Good running, they turn hard.", "Into the gap, easy two.", "Hustled through for a couple."],
	"three": ["Three! They run it hard, the fielder gives chase.", "All the way across the roof, they get three.", "Superb running, that is three."],
	"four": ["FOUR! Cracked through the gap, no stopping that.", "Four! Races to the boundary wall.", "What a shot. Four runs, pure timing.", "Four more! It sizzles along the rooftop.", "Drilled down the ground, that is a boundary."],
	"six": ["SIX! Gone over the rooftop, that is in the street!", "Six! Huge hit, the neighbours will want that back.", "Into the sunset! Massive six!", "Absolutely launched. Six runs!", "Clean strike, and it sails away. Six!"],
	"bowled": ["BOWLED! The stumps are shattered!", "Cleaned up! Middle stump out of the ground.", "Through the gate, and that is bowled!", "Timber! He never saw it."],
	"caught": ["CAUGHT! Straight into the hands.", "Gone! Up in the air and taken safely.", "Out caught, and the fielders are mobbing him.", "That is a catch! The shot was too ambitious."],
	"runout": ["RUN OUT! Short of the crease, and that is a big wicket.", "Direct hit! He is miles out.", "Mix-up in the middle, and it costs a wicket."],
	"wide": ["Wide ball. One extra, and they have to bowl it again.", "Too far down the leg side, that is a wide.", "Wide! The bowler lost his line."],
	"noball": ["No ball! And a free hit is coming.", "Overstepped! No ball, free hit next."],
	"freehit": ["Free hit. Time to swing hard.", "It is a free hit, so no bowled or caught."],
	"lost": ["Lost ball, and the fielders go hunting.", "Nothing off that one, it vanished on the roof."],
	"fielded": ["Straight to the fielder, a quick single at best.", "Fielded well, nothing doing."],
	"ai_dot": ["Dot ball from your bowler, nicely done.", "Beaten the batter all ends up.", "Good ball, nothing off it."],
	"ai_one": ["They sneak a single.", "Pushed away for one."],
	"ai_two": ["Two taken, good running by the Strikers."],
	"ai_four": ["Four! The Strikers find the boundary.", "That races away, four runs."],
	"ai_six": ["Six! The Strikers launch one over the roof.", "Out of the ground, that is six!"],
	"ai_wicket": ["WICKET! The Strikers lose one!", "Gone! Great bowling, that is a wicket."],
}

const CHANT_TEXT = {
	"six": ["SIX! SIX! SIX!", "SIX-ER! SIX-ER!", "OH-OH-OH! HUGE!"],
	"four": ["FOUR! FOUR!", "BOUN-DA-RY!", "OLE, OLE, OLE!"],
	"wicket": ["OUT! OUT! OUT!", "HOWZAT!", "BYE BYE! BYE BYE!"],
	"dots": ["DE-FENCE! DE-FENCE!", "BOWL-ER! BOWL-ER!"],
	"run": ["RUN! RUN! RUN!", "GO-GO-GO!"],
	"chase": ["WIN IT! WIN IT!", "COME ON, SUN!"],
	"ai_wicket": ["OUT! OUT! OUT!", "HOWZAT!"],
	"ai_boundary": ["OHHH!"],
}

func setup(main_node):
	m = main_node
	var cf = ConfigFile.new()
	if cf.load(CFG) == OK:
		mode = int(cf.get_value("c", "mode", 1))
	for a in OS.get_cmdline_user_args():
		if a == "--no-comm": mode = 0
		elif a == "--comm-voice": mode = 2
	layer = CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	var root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	panel = Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.74
	panel.anchor_bottom = 0.89
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.8)
	sb.set_corner_radius_all(14)
	sb.border_color = Color(0.95, 0.78, 0.35)
	sb.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	var vb = VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12
	vb.offset_right = -12
	vb.offset_top = 4
	vb.offset_bottom = -4
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	comm_label = _mk_label(20, Color(0.98, 0.95, 0.86))
	vb.add_child(comm_label)
	chant_label = _mk_label(19, Color(1.0, 0.82, 0.30))
	var f = load("res://fonts/LilitaOne-Regular.ttf")
	if f:
		chant_label.add_theme_font_override("font", f)
	vb.add_child(chant_label)
	panel.visible = false
	cc_btn = Button.new()
	cc_btn.focus_mode = Control.FOCUS_NONE
	cc_btn.anchor_left = 1.0
	cc_btn.anchor_right = 1.0
	cc_btn.offset_left = -190
	cc_btn.offset_right = -96
	cc_btn.offset_top = 22
	cc_btn.offset_bottom = 58
	cc_btn.add_theme_font_size_override("font_size", 15)
	cc_btn.pressed.connect(cycle_mode)
	root.add_child(cc_btn)
	_refresh_btn()
	player = AudioStreamPlayer.new()
	add_child(player)

func _mk_label(sz: int, c: Color) -> Label:
	var l = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func cycle_mode():
	var n = 3 if OS.has_feature("web") else 2
	mode = (mode + 1) % n
	var cf = ConfigFile.new()
	cf.set_value("c", "mode", mode)
	cf.save(CFG)
	_refresh_btn()
	if mode == 0 and panel:
		panel.visible = false
	m.sfx("tap", -10.0)

func _refresh_btn():
	cc_btn.text = ["CC OFF", "CC ON", "CC+VOICE"][mode]

func _pick(cat: String) -> String:
	var arr: Array = L[cat]
	var i = randi() % arr.size()
	if arr.size() > 1 and last_line.get(cat, -1) == i:
		i = (i + 1) % arr.size()
	last_line[cat] = i
	return arr[i]

func _pick_chant(cat: String) -> String:
	var arr: Array = CHANT_TEXT[cat]
	return arr[randi() % arr.size()]

func reset_innings():
	streak_dots = 0
	streak_runs = 0

# note: the end_ball note ("bowled", "caught", "caught behind", "run out", "fielded", ...)
func on_ball(r: int, wicket: bool, note: String, wide: bool, noball: bool, free_hit_next: bool):
	var cat = "dot"
	var chant = ""
	var tail = ""
	if wide:
		cat = "wide"
	elif noball:
		cat = "noball"
	elif wicket:
		cat = "runout" if note == "run out" else ("bowled" if note == "bowled" else "caught")
		chant = _pick_chant("wicket")
		streak_dots = 0
		streak_runs = 0
	elif r == 6:
		cat = "six"
		chant = _pick_chant("six")
		streak_dots = 0
	elif r == 4:
		cat = "four"
		chant = _pick_chant("four")
		streak_dots = 0
	elif r >= 1 and r <= 3:
		cat = ["", "one", "two", "three"][r]
		streak_dots = 0
		streak_runs += 1
		if streak_runs >= 3:
			chant = _pick_chant("run")
	else:
		cat = "lost" if note == "lost ball" else ("fielded" if note == "fielded" else "dot")
		streak_dots += 1
		streak_runs = 0
		if streak_dots >= 2:
			chant = _pick_chant("dots")
			tail = " %d dots in a row." % streak_dots
	if m.flow.mode == "match" and m.flow.chase_target > 0:
		var need = m.flow.chase_target - m.runs
		var left = m.TOTAL_BALLS - m.balls
		if need > 0 and left > 0:
			tail += " Need %d off %d." % [need, left]
			if need <= 6 and left <= 4 and chant == "":
				chant = _pick_chant("chase")
	var line = _pick(cat) + tail
	if free_hit_next and cat != "noball" and cat != "wide" and not wicket:
		line += " " + _pick("freehit")
	show_line(line, chant, cat)

func on_ai_ball(note: String):
	var cat = "ai_dot"
	var chant = ""
	var n = note.to_upper()
	if n.begins_with("WICKET"):
		cat = "ai_wicket"
		chant = _pick_chant("ai_wicket")
	elif n.begins_with("SIX"):
		cat = "ai_six"
		chant = _pick_chant("ai_boundary")
	elif n.begins_with("FOUR"):
		cat = "ai_four"
		chant = _pick_chant("ai_boundary")
	elif n.begins_with("2"):
		cat = "ai_two"
	elif n.begins_with("1"):
		cat = "ai_one"
	show_line(_pick(cat), chant, cat)

func show_line(line: String, chant: String, cat: String):
	lines_log.append(line)
	print("[commentary] %s%s" % [line, ("  | chant: " + chant) if chant != "" else ""])
	if mode == 0 or panel == null:
		return
	comm_label.text = line
	chant_label.text = ("\u266A " + chant + " \u266A") if chant != "" else ""
	chant_label.visible = chant != ""
	panel.visible = true
	panel.modulate.a = 0.0
	if tw != null and tw.is_valid():
		tw.kill()
	tw = create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.18)
	tw.tween_interval(3.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): panel.visible = false)
	if chant != "":
		_play_chant(cat)
		if chant_tw != null and chant_tw.is_valid():
			chant_tw.kill()
		chant_label.pivot_offset = chant_label.size / 2.0
		chant_label.scale = Vector2.ONE
		chant_tw = create_tween().set_loops(3)
		chant_tw.tween_property(chant_label, "scale", Vector2(1.1, 1.1), 0.18)
		chant_tw.tween_property(chant_label, "scale", Vector2.ONE, 0.18)
	if mode == 2 and OS.has_feature("web"):
		var js = "try{var u=new SpeechSynthesisUtterance(%s);u.rate=1.05;u.volume=0.9;speechSynthesis.cancel();speechSynthesis.speak(u);}catch(e){}" % JSON.stringify(line)
		JavaScriptBridge.eval(js, true)

# ---------------------------------------------------------------- chant audio
func _play_chant(cat: String):
	var key = "six"
	if cat in ["four", "ai_four", "ai_six"]:
		key = "four"
	elif cat in ["bowled", "caught", "runout", "ai_wicket"]:
		key = "wicket"
	elif cat in ["dot", "fielded", "lost"]:
		key = "dots"
	elif cat in ["one", "two", "three"]:
		key = "run"
	if not chants.has(key):
		chants[key] = _synth(key)
	player.stream = chants[key]
	player.volume_db = -9.0 + (m.meta.sfx_db() if m.meta else 0.0)
	player.play()

# Crowd chant: a few detuned voices through vowel formants, cut into syllables.
func _synth(key: String) -> AudioStreamWAV:
	var rate = 11025
	var syl: Array
	match key:
		"six": syl = [[0.0, 0.26, 150, 2], [0.34, 0.26, 150, 2], [0.68, 0.26, 150, 2], [1.0, 0.5, 190, 1]]
		"four": syl = [[0.0, 0.3, 140, 1], [0.38, 0.3, 170, 1], [0.76, 0.5, 200, 0]]
		"wicket": syl = [[0.0, 0.3, 170, 1], [0.4, 0.3, 160, 1], [0.8, 0.55, 140, 1]]
		"dots": syl = [[0.0, 0.22, 130, 0], [0.3, 0.22, 130, 0], [0.7, 0.22, 130, 0], [1.0, 0.22, 130, 0]]
		_: syl = [[0.0, 0.2, 150, 0], [0.3, 0.2, 150, 0], [0.6, 0.2, 150, 0]]
	var total = 0.0
	for s in syl:
		total = max(total, s[0] + s[1])
	var n = int((total + 0.15) * rate)
	var forms = [[800.0, 1200.0], [500.0, 900.0], [300.0, 2200.0]]
	var rng = RandomNumberGenerator.new()
	rng.seed = 77
	var voices = [0.94, 1.0, 1.07, 1.13]
	var vals = PackedFloat32Array()
	vals.resize(n)
	for s in syl:
		var i0 = int(s[0] * rate)
		var ln = int(s[1] * rate)
		var f0 = float(s[2])
		var fm: Array = forms[int(s[3])]
		for i in range(ln):
			var t = float(i) / rate
			var env = pow(sin(PI * float(i) / ln), 0.6)
			var acc = 0.0
			for v in voices:
				var f = f0 * v * (1.0 + 0.02 * sin(t * 6.0 * v))
				for h in range(1, 7):
					var fr = f * h
					var g = exp(-pow((fr - fm[0]) / 350.0, 2.0)) + 0.6 * exp(-pow((fr - fm[1]) / 450.0, 2.0)) + 0.05
					acc += g * sin(TAU * fr * t + float(h) * v) / h
			acc += rng.randf_range(-1.0, 1.0) * 0.4 * env
			vals[i0 + i] += acc * env
	var peak = 0.001
	for i in range(n):
		peak = max(peak, abs(vals[i]))
	var buf = PackedByteArray()
	buf.resize(n * 2)
	for i in range(n):
		buf.encode_s16(i * 2, int(clamp(vals[i] / peak * 0.8, -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = buf
	return w
