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
