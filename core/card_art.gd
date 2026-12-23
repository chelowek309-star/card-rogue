class_name CardArt
extends RefCounted

# Таро-карты: готовые иллюстрации из textures/cards/ (сборка — cardgen/compose.py).
# Лица карт запечены офлайн (рамка, римская цифра, шильдик, печать).
# Здесь: загрузка, оверлей варианта (цветные уголки, ободок печати, цифра цены),
# спрайты «духов» для анимаций розыгрыша, процедурная рубашка карт врага.

const DIR := "res://textures/cards/"
const FW := 256
const FH := 384
const CW := 64
const CH := 96

# Печать стоимости (совпадает с compose.py)
const SEAL_C := Vector2i(226, 30)
const SEAL_R := 17

static var _cache := {}

var _img: Image
var _clip: Rect2i
var _ox: float = 0.0
var _oy: float = 0.0
var _rng := RandomNumberGenerator.new()


func texture(key: String) -> Texture2D:
	var ck := "face:" + key
	if _cache.has(ck):
		return _cache[ck]
	var id := CardData.id_of(key)
	var tex: Texture2D = null
	var path := DIR + "face_" + id + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		tex = _fallback_face(id)
	var variant := int(CardData.variant_of(key))
	if variant > 0:
		tex = _apply_variant(tex, key, id)
	_cache[ck] = tex
	return tex


func enemy_texture(kind: String) -> Texture2D:
	var ck := "eface:" + kind
	if _cache.has(ck):
		return _cache[ck]
	var tex: Texture2D = null
	var path := DIR + "e_face_" + kind + ".png"
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		tex = _fallback_face("e_" + kind, true)
	_cache[ck] = tex
	return tex


func spirit_texture(key: String) -> Texture2D:
	var ck := "spirit:" + key
	if _cache.has(ck):
		return _cache[ck]
	var id := CardData.id_of(key)
	var tex := _load_spirit(id)
	_cache[ck] = tex
	return tex


func enemy_spirit(kind: String) -> Texture2D:
	var ck := "espirit:" + kind
	if _cache.has(ck):
		return _cache[ck]
	var tex := _load_spirit("e_" + kind)
	_cache[ck] = tex
	return tex


func _load_spirit(id: String) -> Texture2D:
	var path := DIR + "sp_" + id + ".png"
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		if t != null:
			return t
	return _fallback_spirit()


# ---------- Рубашка колоды игрока ----------

func player_back_texture() -> Texture2D:
	var ck := "back"
	if _cache.has(ck):
		return _cache[ck]
	var tex: Texture2D = null
	var path := DIR + "back_player.png"
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		tex = _fallback_back()
	_cache[ck] = tex
	return tex


func _fallback_back() -> Texture2D:
	var img := Image.create_empty(256, 384, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.10, 0.15, 0.30))
	var gold := Color(0.72, 0.58, 0.24)
	_ring_px(img, Vector2i(128, 192), 100, gold)
	_ring_px(img, Vector2i(128, 192), 92, gold)
	_disc_px(img, Vector2i(128, 192), 24, gold)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- Оверлей варианта ----------

func _apply_variant(tex: Texture2D, key: String, id: String) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	img.convert(Image.FORMAT_RGBA8)
	var md: Dictionary = CardData.MODS[CardData.mod_id(key)]
	var col: Color = md["color"]
	var edge := col.darkened(0.45)
	# цветные уголки-треугольники внутри рамки
	var t := 30
	_tri(img, Vector2i(13, 13), Vector2i(13 + t, 13), Vector2i(13, 13 + t), col, edge)
	_tri(img, Vector2i(FW - 14, 13), Vector2i(FW - 14 - t, 13), Vector2i(FW - 14, 13 + t), col, edge)
	_tri(img, Vector2i(13, FH - 14), Vector2i(13 + t, FH - 14), Vector2i(13, FH - 14 - t), col, edge)
	_tri(img, Vector2i(FW - 14, FH - 14), Vector2i(FW - 14 - t, FH - 14), Vector2i(FW - 14, FH - 14 - t), col, edge)
	# ободок печати в цвет мода
	_ring_px(img, SEAL_C, SEAL_R + 1, col)
	# перерисовка цены, если мод её изменил
	var base_cost := int(CardData.base(id)["stats"].get("cost", 0))
	var cost := int(CardData.stats(key).get("cost", 0))
	if cost != base_cost:
		_disc_px(img, SEAL_C, 14, Color(0.141, 0.188, 0.282))
		_ring_px(img, SEAL_C, 14, col)
		_draw_digit(img, cost, SEAL_C, Color(0.933, 0.902, 0.815))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _tri(img: Image, a: Vector2i, b: Vector2i, c: Vector2i, fill: Color, edge: Color) -> void:
	var minx := mini(mini(a.x, b.x), c.x)
	var maxx := maxi(maxi(a.x, b.x), c.x)
	var miny := mini(mini(a.y, b.y), c.y)
	var maxy := maxi(maxi(a.y, b.y), c.y)
	for y in range(miny, maxy + 1):
		for x in range(minx, maxx + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var s1 := signf((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x))
			var s2 := signf((c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x))
			var s3 := signf((a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x))
			if s1 == s2 and s2 == s3 and s1 != 0.0:
				var edge_hit := absf((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)) < (b - a).length() * 1.2 \
						or absf((c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x)) < (c - b).length() * 1.2 \
						or absf((a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x)) < (a - c).length() * 1.2
				img.set_pixel(x, y, edge if edge_hit else fill)


func _ring_px(img: Image, c: Vector2i, r: float, col: Color) -> void:
	for y in range(c.y - int(r) - 1, c.y + int(r) + 2):
		for x in range(c.x - int(r) - 1, c.x + int(r) + 2):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var d := Vector2(x + 0.5 - float(c.x), y + 0.5 - float(c.y)).length()
			if absf(d - r) <= 0.9:
				img.set_pixel(x, y, col)


func _disc_px(img: Image, c: Vector2i, r: float, col: Color) -> void:
	for y in range(c.y - int(r), c.y + int(r) + 1):
		for x in range(c.x - int(r), c.x + int(r) + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			if Vector2(x + 0.5 - float(c.x), y + 0.5 - float(c.y)).length() <= r:
				img.set_pixel(x, y, col)


# Цифры 5x7 для печати стоимости
const DIGITS := {
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
	"2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
	"3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
	"8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
	"9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
}


func _draw_digit(img: Image, n: int, c: Vector2i, col: Color) -> void:
	var s := str(clampi(n, 0, 99))
	var sc := 2
	var total_w := s.length() * 6 * sc - sc
	var x0 := c.x - total_w / 2
	var y0 := c.y - 7 * sc / 2
	for i in s.length():
		var g: Array = DIGITS[s[i]]
		for gy in 7:
			var row: String = g[gy]
			for gx in 5:
				if row[gx] == "1":
					for py in sc:
						for px in sc:
							var xx := x0 + i * 6 * sc + gx * sc + px
							var yy := y0 + gy * sc + py
							if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
								img.set_pixel(xx, yy, col)


# ---------- Запасные варианты (если текстуры ещё нет) ----------

func _fallback_face(id: String, dark: bool = false) -> Texture2D:
	_img = Image.create_empty(FW, FH, false, Image.FORMAT_RGBA8)
	_clip = Rect2i(0, 0, FW, FH)
	_ox = 0.0
	_oy = 0.0
	var paper := Color(0.22, 0.19, 0.16) if dark else Color(0.937, 0.898, 0.808)
	var ink := Color(0.06, 0.05, 0.04)
	_img.fill(paper)
	_rect_abs(6, 6, FW - 12, 3, ink)
	_rect_abs(6, FH - 9, FW - 12, 3, ink)
	_rect_abs(6, 6, 3, FH - 12, ink)
	_rect_abs(FW - 9, 6, 3, FH - 12, ink)
	_disc_px(_img, Vector2i(FW / 2, 172), 96.0, ink.darkened(0.2).lerp(paper, 0.5))
	_img.generate_mipmaps()
	return ImageTexture.create_from_image(_img)


func _fallback_spirit() -> Texture2D:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32.0, y - 32.0).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.92, 0.7, a * a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------- Рубашка карт врага (процедурная, сохранена) ----------

func enemy_back_texture() -> ImageTexture:
	var ckey := "__enemy_back"
	if _cache.has(ckey):
		return _cache[ckey]
	var edge_dark := Color(0.06, 0.09, 0.09)
	var teal_deep := Color(0.09, 0.16, 0.16)
	var teal_mid := Color(0.14, 0.25, 0.24)
	var gold := Color(0.66, 0.54, 0.26)
	var gold_hi := Color(0.84, 0.72, 0.38)
	var bone := Color(0.86, 0.80, 0.64)

	_rng.seed = 42071707
	_img = Image.create_empty(CW, CH, false, Image.FORMAT_RGBA8)
	_clip = Rect2i(0, 0, CW, CH)
	_ox = 0.0
	_oy = 0.0
	_img.fill(edge_dark)

	# Глубокий бирюзово-морской фон с лёгкой текстурой старой кожи
	for y in range(2, CH - 2):
		for x in range(2, CW - 2):
			var d := Vector2((x - 32.0) / 28.0, (y - 48.0) / 44.0).length()
			var g := clampf(1.0 - d, 0.0, 1.0)
			var n := 1.0 + _rng.randf_range(-0.07, 0.07)
			var c := teal_deep.lerp(teal_mid, g * 0.85)
			_img.set_pixel(x, y, Color(c.r * n, c.g * n, c.b * n, 1.0))

	# Двойная золотая филигранная рамка
	for inset in [3, 6]:
		var i: int = inset
		var col := gold if i == 3 else gold.darkened(0.25)
		_rect_abs(i, i, CW - i * 2, 1, col)
		_rect_abs(i, CH - 1 - i, CW - i * 2, 1, col)
		_rect_abs(i, i, 1, CH - i * 2, col)
		_rect_abs(CW - 1 - i, i, 1, CH - i * 2, col)

	# Угловые медальоны
	for cp in [Vector2i(8, 8), Vector2i(CW - 9, 8), Vector2i(8, CH - 9), Vector2i(CW - 9, CH - 9)]:
		var p: Vector2i = cp
		_circle_abs(float(p.x), float(p.y), 3.0, gold)
		_circle_abs(float(p.x), float(p.y), 1.4, teal_deep)

	# Центральный морской компас и ромб кракена
	_ox = 32.0
	_oy = 48.0
	_ft(0.0, -28.0, 16.0, 0.0, 0.0, 28.0, teal_deep.darkened(0.2))
	_ft(0.0, -28.0, -16.0, 0.0, 0.0, 28.0, teal_deep.darkened(0.2))
	_ln(0.0, -28.0, 16.0, 0.0, 1.4, gold)
	_ln(16.0, 0.0, 0.0, 28.0, 1.4, gold)
	_ln(0.0, 28.0, -16.0, 0.0, 1.4, gold)
	_ln(-16.0, 0.0, 0.0, -28.0, 1.4, gold)
	_rc(0.0, 0.0, 12.0, 1.4, gold_hi)
	# 4 луча розы ветров
	_ft(0.0, -20.0, 3.0, -4.0, -3.0, -4.0, gold_hi)
	_ft(0.0, 20.0, 3.0, 4.0, -3.0, 4.0, gold_hi)
	_ft(-15.0, 0.0, -4.0, -2.5, -4.0, 2.5, gold)
	_ft(15.0, 0.0, 4.0, -2.5, 4.0, 2.5, gold)
	# Череп кракена в центре (глаза + короткие щупальца)
	_fe(0.0, -2.0, 5.5, 5.0, bone)
	_fc(-2.2, -1.5, 1.4, edge_dark)
	_fc(2.2, -1.5, 1.4, edge_dark)
	for sx in [-4.0, -1.5, 1.5, 4.0]:
		var s: float = sx
		_ln(s * 0.7, 2.5, s * 1.15, 8.5, 1.3, bone.darkened(0.08))
	_ox = 0.0
	_oy = 0.0

	_img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(_img)
	_cache[ckey] = tex
	return tex


# ---------- Примитивы рисования ----------

func _px(x: int, y: int, col: Color) -> void:
	if _clip.has_point(Vector2i(x, y)):
		_img.set_pixel(x, y, col)


func _rect_abs(x: int, y: int, w: int, h: int, col: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(xx, yy, col)


func _circle_abs(cx: float, cy: float, r: float, col: Color) -> void:
	for y in range(int(floor(cy - r)), int(ceil(cy + r)) + 1):
		for x in range(int(floor(cx - r)), int(ceil(cx + r)) + 1):
			var dx := x + 0.5 - cx
			var dy := y + 0.5 - cy
			if dx * dx + dy * dy <= r * r:
				_px(x, y, col)


func _fc(cx: float, cy: float, r: float, col: Color) -> void:
	_circle_abs(_ox + cx, _oy + cy, r, col)


func _rc(cx: float, cy: float, r: float, t: float, col: Color) -> void:
	var ax := _ox + cx
	var ay := _oy + cy
	var out := r + t
	for y in range(int(floor(ay - out)), int(ceil(ay + out)) + 1):
		for x in range(int(floor(ax - out)), int(ceil(ax + out)) + 1):
			var d := Vector2(x + 0.5 - ax, y + 0.5 - ay).length()
			if absf(d - r) <= t * 0.5:
				_px(x, y, col)


func _fe(cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var ax := _ox + cx
	var ay := _oy + cy
	for y in range(int(floor(ay - ry)), int(ceil(ay + ry)) + 1):
		for x in range(int(floor(ax - rx)), int(ceil(ax + rx)) + 1):
			var dx := (x + 0.5 - ax) / rx
			var dy := (y + 0.5 - ay) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(x, y, col)


func _fr(x: float, y: float, w: float, h: float, col: Color) -> void:
	_rect_abs(int(round(_ox + x)), int(round(_oy + y)), int(round(w)), int(round(h)), col)


func _ln(x0: float, y0: float, x1: float, y1: float, t: float, col: Color) -> void:
	var a := Vector2(_ox + x0, _oy + y0)
	var b := Vector2(_ox + x1, _oy + y1)
	var steps := int(a.distance_to(b) * 2.0) + 1
	for i in steps:
		var p := a.lerp(b, float(i) / float(steps))
		var r := t * 0.5
		for yy in range(int(floor(p.y - r)), int(ceil(p.y + r)) + 1):
			for xx in range(int(floor(p.x - r)), int(ceil(p.x + r)) + 1):
				if Vector2(xx + 0.5 - p.x, yy + 0.5 - p.y).length() <= r:
					_px(xx, yy, col)


func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var s1 := signf((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x))
	var s2 := signf((c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x))
	var s3 := signf((a.x - c.x) * (p.y - c.y) - (a.y - c.y) * (p.x - c.x))
	return s1 == s2 and s2 == s3 and s1 != 0.0


func _ft(x0: float, y0: float, x1: float, y1: float, x2: float, y2: float, col: Color) -> void:
	var a := Vector2(_ox + x0, _oy + y0)
	var b := Vector2(_ox + x1, _oy + y1)
	var c := Vector2(_ox + x2, _oy + y2)
	var minx := int(floor(minf(minf(a.x, b.x), c.x)))
	var maxx := int(ceil(maxf(maxf(a.x, b.x), c.x)))
	var miny := int(floor(minf(minf(a.y, b.y), c.y)))
	var maxy := int(ceil(maxf(maxf(a.y, b.y), c.y)))
	for y in range(miny, maxy + 1):
		for x in range(minx, maxx + 1):
			if _in_tri(Vector2(x + 0.5, y + 0.5), a, b, c):
				_px(x, y, col)
