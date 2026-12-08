extends Node
# COMMENTARY: ball-by-ball commentary lines with subtitles, plus crowd chants (on-screen
# chant text and a chant sound synthesised in code, so no new asset files).
# Lives on its own CanvasLayer. main.gd only creates it and calls on_ball() / on_ai_ball().
# Modes: 0 = off, 1 = subtitles + chants, 2 = subtitles + chants + spoken voice (web only,
# uses the browser's built-in speech, free; Indian-English voice when the device has one). The CC button cycles the modes.

var m
var layer: CanvasLayer
var panel: Panel
var comm_label: Label
var chant_label: Label
var cc_btn: Button
var mode_default = 2
var mode = 2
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
	"dot": ["Dot ball. Nothing doing, bhai. Even the pigeons are bored.", "Defended back to the bowler. Very, very correct, like a school textbook.", "Beaten! Arre, so close, he missed it by a chai biscuit.", "No run. The bowler is smiling like he found free Wi-Fi.", "Solid forward defence. Nobody is getting past this wall today.", "Good length, good pace, and absolutely no room. Tight, tight bowling.", "Leaves it alone. The keeper says thank you very much.", "Dot ball, and now the pressure is cooking like pressure cooker, three whistles coming."],
	"one": ["Pushed into the gap for one. Cheap and best, as they say.", "Quick single! They run like the ice cream truck has arrived.", "Nudged away, one more on the board, step by step.", "Worked off the pads for a single. Smart cricket, very smart.", "Sharp running between the wickets. Great understanding, like two brothers sharing one remote.", "Just a single, but singles pay the rent, my friend."],
	"two": ["Placed well, and they come back for two. Wah, wah!", "Two runs! Good running, they turn like an auto-rickshaw at a corner.", "Into the gap, easy two. No tension at all.", "Hustled through for a couple. Fitness level, very high."],
	"three": ["Three! They run it hard, and the fielder is chasing like he forgot his slippers.", "All the way across the roof, three runs. Somebody get these boys some water.", "Superb running, that is three. Legs are on fire, but the scoreboard is happy."],
	"four": ["FOUR! Cracked through the gap, what a shot, what a shot!", "Four! Races to the boundary wall like it is late for work.", "Arre wah! Pure timing, four runs. Kya baat hai!", "Four more! It sizzles along the rooftop like hot jalebi.", "Drilled down the ground, that is a boundary. Beautiful, simply beautiful."],
	"six": ["SIX! Gone over the rooftop, and that is in the street! Oh my goodness gracious!", "Six! Huge hit! The neighbour auntie is going to want a word.", "Into the sunset! Massive six! Helicopter, rocket, whatever you like to call it!", "Absolutely launched! Six runs! Somebody call the ball a taxi.", "Clean strike, and it sails away. Six! Now that is what we call tamasha!"],
	"bowled": ["BOWLED! The stumps are flying like confetti at a wedding!", "Cleaned up! Middle stump has gone for a walk.", "Through the gate, and that is bowled! He is looking for the ball in his pocket.", "Timber! He never saw it. Maybe he was thinking about biryani."],
	"caught": ["CAUGHT! Straight into the hands. Safe as a bank locker.", "Gone! Up in the air and taken. Gravity wins again, my friend.", "Out caught, and the fielders are mobbing him like it is a Diwali sale.", "That is a catch! The shot was too ambitious, he wanted the moon and got the fielder."],
	"runout": ["RUN OUT! Short of the crease. Very short. Like the queue at the ATM.", "Direct hit! He is miles out, and walking back with a very long face.", "Mix-up in the middle, and it costs a wicket. Who called, who called?"],
	"wide": ["Wide ball. One extra. The bowler's line has gone for a morning walk.", "Too far down the leg side, that is a wide. Even the keeper is saying, what is this?", "Wide! The bowler lost his line, maybe it was left in the auto."],
	"noball": ["No ball! Overstepped, and a free hit is coming. Oh, he is in trouble now.", "Overstepped! No ball, free hit next. Careful, bowler sahab."],
	"freehit": ["Free hit. Now swing hard, there is no tension, no tension at all.", "It is a free hit, so no bowled or caught. Time to go bananas."],
	"lost": ["Lost ball, and the fielders go hunting. Maybe the neighbours have kept it as a souvenir.", "Nothing off that one, it vanished on the roof. Mysterious, very mysterious."],
	"fielded": ["Straight to the fielder, a quick single at best. Nice and tidy.", "Fielded well, nothing doing. Good, good effort, boys."],
	"ai_dot": ["Dot ball from your bowler. Very nicely done, sir!", "Beaten the batter all ends up. He is scratching his head like it is exam time.", "Good ball, nothing off it. Tight, tight."],
	"ai_one": ["They sneak a single. Small steps, but they are watching.", "Pushed away for one. Easy, easy."],
	"ai_two": ["Two taken, good running by the Strikers. Wah!"],
	"ai_four": ["Four! The Strikers find the boundary. Arre baba, what a shot.", "That races away, four runs. Sigh, nothing to be done."],
	"ai_six": ["Six! The Strikers launch one over the roof. Oh my goodness, somebody get the ladder!", "Out of the ground, that is six! The pigeons are very upset."],
	"ai_wicket": ["WICKET! The Strikers lose one! Bye bye, bye bye, go home and have chai!", "Gone! Great bowling, that is a wicket. Take a bow, my friend."],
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
		mode = int(cf.get_value("c", "voice", 2))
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
	cc_btn.visible = false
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
	mode = 0 if mode == 2 else 2
	var cf = ConfigFile.new()
	cf.load(CFG)
	cf.set_value("c", "voice", mode)
	cf.save(CFG)
	_refresh_btn()
	if mode == 0 and panel:
		panel.visible = false
	m.sfx("tap", -10.0)

func _refresh_btn():
	cc_btn.text = "VOICE ON" if mode == 2 else "VOICE OFF"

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
	if chant != "":
		_play_chant(cat)
	if mode == 2 and OS.has_feature("web"):
		var js = "try{var u=new SpeechSynthesisUtterance(%s);u.lang='en-IN';u.rate=1.0;u.volume=0.95;var vs=speechSynthesis.getVoices();var v=vs.filter(function(x){return /en[-_]IN/i.test(x.lang);})[0]||vs.filter(function(x){return /rishi|veena|neel|heera/i.test(x.name);})[0];if(v){u.voice=v;}speechSynthesis.cancel();speechSynthesis.speak(u);}catch(e){}" % JSON.stringify(line)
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
