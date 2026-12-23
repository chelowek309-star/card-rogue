class_name Hud
extends CanvasLayer

const HINT := "Мышь — смотреть | ЛКМ — действие | Пробел — конец хода | -/= чувствительность | R — заново | Esc — отпустить мышь"

var battle: Battle
var status_label: Label
var hint_label: Label
var toast_label: Label
# ---- Нижняя панель реплик противника (в духе капитана Ливси) ----
var say_panel: PanelContainer
var say_name: Label
var say_text: RichTextLabel
var _say_times: Array[float] = []
var _say_t := 0.0
var _say_chars := 0
var _say_typing := false
var _say_hold := 0.0
var _say_fading := false
var _say_tween: Tween
var center_label: Label
var popup: PanelContainer
var popup_label: RichTextLabel
var popup_style: StyleBoxFlat
var popup_text := ""
var _popup_col := Color(0.8, 0.65, 0.35)
var _popup_has_text := false
var _popup_dirty := true
var _popup_layout_dirty := true
var _last_hovered_id := 0
var _last_vp_size := Vector2.ZERO
var _last_captured := -1


func _ready() -> void:
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.6)
	dot.custom_minimum_size = Vector2(4, 4)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

	hint_label = _make_label(14, Color(1, 1, 1, 0.5))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	hint_label.offset_left = 16
	hint_label.offset_top = 12

	status_label = _make_label(20, Color(0.95, 0.85, 0.65))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	status_label.offset_left = 16
	status_label.offset_top = 40

	toast_label = _make_label(20, Color(1, 0.55, 0.45))
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	toast_label.offset_bottom = -100
	toast_label.modulate.a = 0.0

	_build_say_panel()

	center_label = _make_label(40, Color(1, 0.9, 0.7))

	popup = PanelContainer.new()
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.modulate.a = 0.0
	popup.visible = false
	popup_style = StyleBoxFlat.new()
	popup_style.bg_color = Color(0.05, 0.035, 0.045, 0.94)
	popup_style.set_border_width_all(2)
	popup_style.border_color = Color(0.8, 0.65, 0.35)
	popup_style.set_corner_radius_all(6)
	popup_style.set_content_margin_all(14)
	popup_style.shadow_size = 8
	popup_style.shadow_color = Color(0, 0, 0, 0.6)
	popup.add_theme_stylebox_override("panel", popup_style)
	add_child(popup)
	popup_label = RichTextLabel.new()
	popup_label.bbcode_enabled = true
	popup_label.fit_content = true
	popup_label.scroll_active = false
	popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_label.custom_minimum_size = Vector2(340, 0)
	popup_label.add_theme_font_size_override("normal_font_size", 18)
	popup.add_child(popup_label)
	popup.minimum_size_changed.connect(func() -> void: _popup_layout_dirty = true)


func _make_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


# ---------- Простые тексты ----------

func _show_text(lbl: Label, text: String, hold: float) -> void:
	lbl.text = text
	if lbl.has_meta("tw"):
		var old: Tween = lbl.get_meta("tw")
		if old != null and old.is_valid():
			old.kill()
	lbl.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(hold)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.6)
	lbl.set_meta("tw", tw)


func toast(text: String) -> void:
	_show_text(toast_label, text, 1.5)


# ---------- Реплики противника: нижняя панель «в духе капитана Ливси» ----------
# Золотая рамка, плашка имени, текст «печатается» с паузами на знаках,
# выразительные кавычки-акценты и мягкая появляшка. Возвращает время речи.

func _build_say_panel() -> void:
	say_panel = PanelContainer.new()
	say_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	say_panel.modulate.a = 0.0
	say_panel.visible = false
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color(0.115, 0.078, 0.062, 0.95)
	outer.set_border_width_all(2)
	outer.border_color = Color(0.85, 0.64, 0.26)
	outer.set_corner_radius_all(12)
	outer.set_content_margin_all(3)
	outer.shadow_size = 12
	outer.shadow_color = Color(0, 0, 0, 0.55)
	say_panel.add_theme_stylebox_override("panel", outer)
	add_child(say_panel)

	var inner := PanelContainer.new()
	var inner_sb := StyleBoxFlat.new()
	inner_sb.bg_color = Color(0, 0, 0, 0)
	inner_sb.set_border_width_all(1)
	inner_sb.border_color = Color(0.85, 0.64, 0.26, 0.35)
	inner_sb.set_corner_radius_all(9)
	inner_sb.set_content_margin_all(0)
	inner.add_theme_stylebox_override("panel", inner_sb)
	say_panel.add_child(inner)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	inner.add_child(col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	col.add_child(name_row)
	var name_plate := PanelContainer.new()
	var np := StyleBoxFlat.new()
	np.bg_color = Color(0.52, 0.11, 0.10)
	np.border_color = Color(0.9, 0.7, 0.3)
	np.set_border_width_all(1)
	np.set_corner_radius_all(6)
	np.set_content_margin_all(0)
	np.content_margin_left = 12.0
	np.content_margin_right = 12.0
	np.content_margin_top = 2.0
	np.content_margin_bottom = 3.0
	name_plate.add_theme_stylebox_override("panel", np)
	name_row.add_child(name_plate)
	say_name = Label.new()
	say_name.text = "◆ ДЭВИ · капитан"
	say_name.add_theme_font_size_override("font_size", 19)
	say_name.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	say_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	say_name.add_theme_constant_override("outline_size", 4)
	name_plate.add_child(say_name)
	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.64, 0.26, 0.55)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(rule)

	say_text = RichTextLabel.new()
	say_text.bbcode_enabled = true
	say_text.fit_content = true
	say_text.scroll_active = false
	say_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	say_text.custom_minimum_size = Vector2(520, 0)
	say_text.add_theme_font_size_override("normal_font_size", 25)
	say_text.add_theme_color_override("default_color", Color(0.96, 0.91, 0.78))
	col.add_child(say_text)

	say_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)


# Время, когда показывается каждый символ: с паузами на знаках препинания.
func _say_schedule(text: String) -> Array[float]:
	var times: Array[float] = []
	var t := 0.0
	for i in text.length():
		t += 0.036
		match text[i]:
			",": t += 0.14
			".": t += 0.24
			"!": t += 0.30
			"?": t += 0.30
			"—": t += 0.12
			":": t += 0.14
			";": t += 0.18
			"…": t += 0.34
			" ": t += 0.012
		times.append(t)
	return times


# Оформление реплики: золотые курсивные «цитаты» и крупная финальная фраза.
func _say_bbcode(line: String) -> String:
	var decorated := ""
	var in_q := false
	for i in line.length():
		var ch := line[i]
		if ch == "«":
			decorated += "[i][color=#ffd98a]«"
			in_q = true
		elif ch == "»":
			decorated += "»[/color][/i]"
			in_q = false
		else:
			decorated += ch
	if not in_q:
		var cut := maxi(decorated.rfind("!"), decorated.rfind("?"))
		if cut > 0 and decorated.find("[", cut) == -1:
			decorated = decorated.substr(0, cut + 1) + "[font_size=28]" + decorated.substr(cut + 1) + "[/font_size]"
	return "[b]" + decorated + "[/b]"


func say(key: String) -> float:
	var arr: Array = EnemyData.LINES[key]
	var line := str(arr.pick_random())
	say_text.text = _say_bbcode(line)
	_say_times = _say_schedule(line)
	_say_chars = line.length()
	_say_t = 0.0
	_say_typing = true
	_say_fading = false
	say_text.visible_characters = 0
	say_panel.visible = true
	if _say_tween != null and _say_tween.is_valid():
		_say_tween.kill()
	_say_tween = create_tween()
	say_panel.modulate.a = 0.0
	_say_tween.tween_property(say_panel, "modulate:a", 1.0, 0.22)
	say_name.pivot_offset = say_name.size * 0.5
	say_name.scale = Vector2(1.18, 1.18)
	_say_tween.parallel().tween_property(say_name, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return _say_times.back() if not _say_times.is_empty() else 1.5


func _say_step(delta: float) -> void:
	if not say_panel.visible:
		return
	say_name.pivot_offset = say_name.size * 0.5
	var vp := get_viewport().get_visible_rect().size
	var w: float = clampf(vp.x * 0.66, 440.0, 960.0)
	var h: float = maxf(say_panel.get_combined_minimum_size().y, 96.0)
	say_panel.offset_left = -w * 0.5
	say_panel.offset_right = w * 0.5
	say_panel.offset_bottom = -36.0
	say_panel.offset_top = -36.0 - h
	_say_t += delta
	if _say_typing:
		var shown := 0
		while shown < _say_times.size() and _say_times[shown] <= _say_t:
			shown += 1
		say_text.visible_characters = shown
		if shown >= _say_chars:
			_say_typing = false
			_say_hold = _say_t + 1.9
	elif not _say_fading and _say_t >= _say_hold:
		_say_fading = true
		if _say_tween != null and _say_tween.is_valid():
			_say_tween.kill()
		_say_tween = create_tween()
		_say_tween.tween_property(say_panel, "modulate:a", 0.0, 0.55)
		_say_tween.tween_callback(func() -> void: say_panel.visible = false)


func set_center(text: String) -> void:
	center_label.text = text


func set_hint(captured: bool) -> void:
	var state := 1 if captured else 0
	if state == _last_captured:
		return
	_last_captured = state
	hint_label.text = HINT if captured else "МЫШЬ ОТПУЩЕНА: кликни в окне игры"


func _process(delta: float) -> void:
	_say_step(delta)


func refresh() -> void:
	_popup_dirty = true
	var b := battle
	var turn := "Твой ход"
	if b.state == Battle.State.ENEMY:
		turn = "Ход противника..."
	elif b.state == Battle.State.LOST:
		turn = "Поражение"
	elif b.state == Battle.State.REWARD:
		turn = "Победа"
	var txt := "Бой %d — %s\n%s\nЖизнь: %d/%d   Блок: %d   Энергия: %d/%d\nДобор: %d   Рука: %d/%d" % [
		b.fight_no, b.enemy_name, turn, b.player_hp, Battle.PLAYER_MAX_HP, b.player_block,
		b.energy, Battle.ENERGY_MAX, b.draws_left, b.hand.size(), Battle.HAND_MAX
	]
	var ps := StatusData.short_text(b.player_status)
	if ps != "":
		txt += "\n" + ps
	status_label.text = txt


# ---------- Всплывающее окошко ----------

func _popup_card(key: String, is_reward: bool) -> String:
	var base := CardData.base(key)
	var variant := CardData.variant_of(key)
	var s := CardData.stats(key)
	var kc: Color = CardData.KIND_COLORS[base["kind"]]
	var t := "[center][font_size=26][color=#f0e0b8]%s[/color][/font_size]\n" % base["name"]
	t += "[color=#%s]%s[/color]  ·  вариант %d из 3[/center]\n\n" % [
		kc.lightened(0.35).to_html(false), CardData.KIND_NAMES[base["kind"]], variant + 1
	]
	t += "[color=#9ad0ff]%s[/color]" % CardData.cost_text(s)
	if not is_reward and battle.state == Battle.State.PLAYER and battle.energy < int(s.get("cost", 0)):
		t += "   [color=#ff6a5a](не хватает)[/color]"
	t += "\n"
	if variant > 0:
		var m: Dictionary = CardData.MODS[CardData.mod_id(key)]
		var mc: Color = m["color"]
		t += "[color=#%s]Модификатор «%s»[/color]: [color=#9a8f80]%s[/color]\n" % [
			mc.lightened(0.3).to_html(false), m["name"], m["tip"]
		]
	t += "\n" + CardData.describe(s)
	var tips := CardData.tips(s)
	if tips != "":
		t += "\n\n" + tips
	t += "\n\n[color=#7d7466]%s[/color]" % base["flavor"]
	if is_reward:
		t += "\n\n[color=#e8d9b0]ЛКМ — взять в колоду[/color]"
	return t


func _popup_enemy() -> String:
	var b := battle
	var t := "[center][font_size=26][color=#f0e0b8]%s[/color][/font_size][/center]\n" % b.enemy_name
	t += "Жизнь: [color=#ff8a70]%d/%d[/color]    Блок: [color=#7fb0ff]%d[/color]\n" % [b.enemy_hp, b.enemy_max_hp, b.enemy_block]
	if not b.intent.is_empty() and b.state != Battle.State.REWARD:
		t += "\nНамерение: [color=#ffd27f]%s[/color]\n" % b.intent_text()
	var tips := StatusData.tips_text(b.enemy_status)
	if tips != "":
		t += "\n" + tips
	return t


func _popup_deck() -> String:
	var b := battle
	var t := "[center][font_size=26][color=#f0e0b8]Колода[/color][/font_size][/center]\n"
	t += "В колоде: %d\nВ сбросе: %d\nИстощено: %d\n" % [b.deck.size(), b.discard.size(), b.exhausted.size()]
	t += "Добор в этот ход: [color=#c9a0ff]%d[/color]\n\n" % b.draws_left
	t += "[color=#9a8f80]Клик — взять карту. Когда колода пуста, сброс замешивается обратно.[/color]"
	return t


func _popup_bell() -> String:
	var t := "[center][font_size=26][color=#f0e0b8]Колокол[/color][/font_size][/center]\n"
	if battle.state == Battle.State.REWARD:
		t += "Пропустить награду и начать следующий бой."
	else:
		t += "Закончить ход. Твои слабость и уязвимость спадут на 1, затем походит противник."
	return t


func update_popup(hovered: Node, delta: float) -> void:
	var valid_hov := hovered != null and is_instance_valid(hovered)
	var hid := hovered.get_instance_id() if valid_hov else 0
	if hid != _last_hovered_id or _popup_dirty:
		_last_hovered_id = hid
		_popup_dirty = false
		var text := ""
		var col := Color(0.8, 0.65, 0.35)
		var kind := ""
		if valid_hov:
			kind = str(hovered.get_meta("kind", ""))
		if kind == "card" or kind == "reward":
			var key := str(hovered.get_meta("key", ""))
			if key != "":
				text = _popup_card(key, kind == "reward")
				var kc: Color = CardData.KIND_COLORS[CardData.base(key)["kind"]]
				col = kc.lightened(0.2)
		elif kind == "deck":
			text = _popup_deck()
		elif kind == "bell":
			text = _popup_bell()
		elif kind == "enemy":
			text = _popup_enemy()
		elif kind == "enemy_deck" or kind == "enemy_card":
			text = str(hovered.get_meta("desc", ""))
			col = Color(0.45, 0.72, 0.68) if kind == "enemy_deck" else Color(0.88, 0.56, 0.34)

		_popup_has_text = text != ""
		if _popup_has_text:
			if text != popup_text:
				popup_text = text
				popup_label.text = text
				_popup_layout_dirty = true
			if col != _popup_col:
				_popup_col = col
				popup_style.border_color = col

	if _popup_has_text:
		popup.modulate.a = move_toward(popup.modulate.a, 1.0, delta * 8.0)
	else:
		popup.modulate.a = move_toward(popup.modulate.a, 0.0, delta * 8.0)

	popup.visible = popup.modulate.a > 0.01
	if popup.visible:
		var vp := get_viewport().get_visible_rect().size
		if _popup_layout_dirty or vp != _last_vp_size:
			_popup_layout_dirty = false
			_last_vp_size = vp
			popup.size = popup.get_combined_minimum_size()
			popup.position = Vector2(vp.x - popup.size.x - 40.0, (vp.y - popup.size.y) * 0.5)
