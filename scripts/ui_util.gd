extends RefCounted

static var F_HEAD: Font = null
static var F_BODY: Font = null

static func load_fonts():
	if F_HEAD != null:
		return
	F_HEAD = load("res://fonts/AlfaSlabOne-Regular.ttf") if ResourceLoader.exists("res://fonts/AlfaSlabOne-Regular.ttf") else load("res://fonts/Bungee-Regular.ttf")
	F_BODY = load("res://fonts/LilitaOne-Regular.ttf") if ResourceLoader.exists("res://fonts/LilitaOne-Regular.ttf") else load("res://fonts/Bungee-Regular.ttf")

static func sbox(bg: Color, border: Color, radius: int, bw: int) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

static func ctext(ci: CanvasItem, font: Font, text: String, rect: Rect2, fsize: int, col: Color, outline := Color(0, 0, 0, 0), osz := 0, shadow := 0.0):
	# centered text in rect, shrinks to fit
	var fs = fsize
	var w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > rect.size.x * 0.94:
		fs = int(fs * rect.size.x * 0.94 / w)
	var asc = font.get_ascent(fs)
	var hgt = font.get_height(fs)
	var p = Vector2(rect.position.x, rect.position.y + (rect.size.y - hgt) * 0.5 + asc)
	if shadow > 0.0:
		ci.draw_string(font, p + Vector2(0, shadow), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color(0, 0, 0, 0.35))
	if osz > 0:
		ci.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, osz, outline)
	ci.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, col)

