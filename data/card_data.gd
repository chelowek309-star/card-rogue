class_name CardData
extends RefCounted

const KIND_COLORS := {
	"attack": Color(0.78, 0.30, 0.25),
	"block": Color(0.30, 0.45, 0.72),
	"heal": Color(0.80, 0.68, 0.28),
	"utility": Color(0.55, 0.38, 0.72),
	"hex": Color(0.35, 0.65, 0.30),
}

const KIND_NAMES := {
	"attack": "Атака",
	"block": "Защита",
	"heal": "Исцеление",
	"utility": "Ритуал",
	"hex": "Порча",
}

const MODS := {
	"tempered": {"name": "Закалка", "color": Color(0.95, 0.60, 0.25), "tip": "основной эффект сильнее."},
	"light": {"name": "Лёгкость", "color": Color(0.60, 0.85, 1.00), "tip": "стоит на 1 энергии меньше."},
	"venom": {"name": "Яд", "color": Color(0.45, 0.90, 0.30), "tip": "дополнительно накладывает яд."},
	"frail": {"name": "Слабость", "color": Color(0.85, 0.65, 0.35), "tip": "дополнительно накладывает слабость."},
	"expose": {"name": "Уязвимость", "color": Color(0.90, 0.35, 0.50), "tip": "дополнительно накладывает уязвимость."},
	"swift": {"name": "Резвость", "color": Color(0.95, 0.90, 0.45), "tip": "даёт +1 добор."},
	"ghost": {"name": "Призрак", "color": Color(0.75, 0.80, 0.95), "tip": "дешевле на 1, но истощается."},
	"heavy": {"name": "Тяжесть", "color": Color(0.60, 0.55, 0.50), "tip": "дороже на 1, но намного сильнее."},
	"ward": {"name": "Оберег", "color": Color(0.40, 0.60, 0.95), "tip": "дополнительно даёт блок."},
	"blood": {"name": "Кровь", "color": Color(0.85, 0.20, 0.25), "tip": "дополнительно лечит."},
	"echo": {"name": "Эхо", "color": Color(0.80, 0.55, 0.95), "tip": "атака повторяется ещё раз."},
	"sacrifice": {"name": "Жертва", "color": Color(0.70, 0.10, 0.15), "tip": "стоит жизни, но намного сильнее."},
	"focus": {"name": "Фокус", "color": Color(0.35, 0.80, 0.85), "tip": "возвращает 1 энергию."},
}

# [id, название, тип, картинка, статы, [мод 2-го экземпляра, мод 3-го], флейвор]
# ПРАВИЛО: карта, дающая энергию, всегда стоит 0.
const BASE := [
	# ---------- Атака ----------
	["blade", "Клинок", "attack", "blade", {"cost": 1, "dmg": 6}, ["tempered", "venom"], "Тусклый, но помнит вкус крови."],
	["dagger", "Кинжал", "attack", "dagger", {"cost": 0, "dmg": 3}, ["swift", "venom"], "Быстрый — не значит честный."],
	["skull", "Череп", "attack", "skull", {"cost": 2, "dmg": 11}, ["expose", "blood"], "Он смеётся последним."],
	["raven", "Ворон", "attack", "raven", {"cost": 1, "dmg": 4, "draw": 1}, ["venom", "light"], "Приносит вести и падаль."],
	["claw", "Когти", "attack", "claw", {"cost": 1, "dmg": 3, "hits": 2}, ["tempered", "frail"], "Следы на двери изнутри."],
	["axe", "Топор", "attack", "axe", {"cost": 2, "dmg": 14}, ["expose", "sacrifice"], "Палач не задаёт вопросов."],
	["spear", "Копьё", "attack", "spear", {"cost": 1, "dmg": 7}, ["expose", "ward"], "Держи дистанцию."],
	["flame", "Пламя", "attack", "flame", {"cost": 2, "dmg": 9}, ["tempered", "ghost"], "Свечи тоже умеют злиться."],
	["thorn", "Шип", "attack", "thorn", {"cost": 1, "dmg": 5, "weak": 1}, ["echo", "venom"], "Роза не виновата."],
	["storm", "Буря", "attack", "storm", {"cost": 2, "dmg": 4, "hits": 3}, ["tempered", "light"], "Гром в закрытой комнате."],
	["sickle", "Серп", "attack", "sickle", {"cost": 1, "dmg": 5, "heal": 2}, ["tempered", "echo"], "Жатва начинается ночью."],
	["hammer", "Молот", "attack", "hammer", {"cost": 3, "dmg": 20}, ["light", "expose"], "Один удар — одна истина."],
	["needle", "Игла", "attack", "needle", {"cost": 1, "dmg": 2, "poison": 3}, ["echo", "expose"], "Шьёт судьбу чужими нитками."],
	["fang", "Клык", "attack", "fang", {"cost": 2, "dmg": 9, "vuln": 1}, ["light", "venom"], "След от поцелуя."],
	# ---------- Защита ----------
	["shadow", "Тень", "block", "shield", {"cost": 1, "block": 6}, ["light", "swift"], "Лучший щит — отсутствие цели."],
	["mirror", "Зеркало", "block", "mirror", {"cost": 2, "block": 13}, ["venom", "swift"], "В нём отражаешься не ты."],
	["wall", "Стена", "block", "bricks", {"cost": 2, "block": 10}, ["light", "blood"], "Кирпич к кирпичу, душа к душе."],
	["cloak", "Плащ", "block", "hood", {"cost": 1, "block": 4, "draw": 1}, ["tempered", "ghost"], "Капюшон скрывает лицо и намерения."],
	["bonew", "Костяной щит", "block", "bone", {"cost": 1, "block": 5, "weak": 1}, ["tempered", "expose"], "Чьи-то рёбра. Теперь твои."],
	["veil", "Вуаль", "block", "feather", {"cost": 0, "block": 3}, ["swift", "venom"], "Тонкая, как граница миров."],
	["chains", "Цепи", "block", "chain", {"cost": 1, "block": 4, "weak": 2}, ["tempered", "light"], "Звенят даже в тишине."],
	["door", "Дверь", "block", "door", {"cost": 2, "block": 8, "draw": 1}, ["tempered", "swift"], "Закрыта. Пока."],
	# ---------- Исцеление ----------
	["candle", "Свеча", "heal", "candle", {"cost": 2, "heal": 6}, ["light", "ward"], "Ещё одна ночь."],
	["heart", "Сердце", "heal", "heart", {"cost": 2, "heal": 5, "draw": 1}, ["tempered", "light"], "Бьётся не в твоей груди."],
	["chalice", "Чаша", "heal", "cup", {"cost": 1, "heal": 3, "block": 3}, ["tempered", "ghost"], "Не спрашивай, что внутри."],
	["herb", "Трава", "heal", "leaf", {"cost": 1, "heal": 4}, ["swift", "venom"], "Горькая, зато честная."],
	["dawn", "Рассвет", "heal", "sun", {"cost": 2, "heal": 8, "exhaust": true}, ["light", "ward"], "Бывает лишь раз за ночь."],
	# ---------- Ритуалы ----------
	["key", "Ключ", "utility", "key", {"cost": 0, "draw": 2}, ["swift", "ward"], "Открывает не только двери."],
	["moon", "Луна", "utility", "moon", {"cost": 0, "energy": 1}, ["swift", "ward"], "Приливы в крови."],
	["sands", "Песок", "utility", "hourglass", {"cost": 0, "draw": 1, "block": 2}, ["swift", "venom"], "Время течёт в одну сторону."],
	["eye", "Око", "utility", "eye", {"cost": 1, "draw": 1, "vuln": 2}, ["light", "frail"], "Оно видит, как ты моргаешь."],
	["coin", "Монета", "utility", "coin", {"cost": 0, "energy": 1, "selfdmg": 2}, ["swift", "ward"], "Цена всегда мелким шрифтом."],
	["star", "Звезда", "utility", "star", {"cost": 2, "draw": 3}, ["light", "ghost"], "Мёртвый свет ведёт вперёд."],
	# ---------- Порча ----------
	["venom", "Яд", "hex", "drop", {"cost": 1, "poison": 5}, ["tempered", "light"], "Капля — и разговор окончен."],
	["spider", "Паук", "hex", "spider", {"cost": 1, "poison": 3, "weak": 1}, ["swift", "expose"], "Терпение — тоже оружие."],
	["snake", "Змея", "hex", "snake", {"cost": 1, "dmg": 3, "poison": 4}, ["tempered", "light"], "Шипит у тебя в голове."],
	["curse", "Проклятие", "hex", "rune", {"cost": 1, "vuln": 2, "weak": 2}, ["tempered", "swift"], "Слово, сказанное задом наперёд."],
	["plague", "Мор", "hex", "cloud", {"cost": 2, "poison": 8}, ["light", "expose"], "Приходит без стука."],
	["hex", "Порча", "hex", "spiral", {"cost": 0, "weak": 1, "vuln": 1}, ["swift", "venom"], "Мелочь, а неприятно."],
	["rot", "Гниль", "hex", "mushroom", {"cost": 2, "dmg": 5, "poison": 5}, ["tempered", "ghost"], "Растёт там, где было тепло."],
]

const STARTER_DECK := [
	"blade:0", "blade:0", "blade:0", "dagger:0", "raven:0", "skull:0",
	"shadow:0", "shadow:0", "shadow:0", "mirror:0",
	"candle:0", "key:0", "moon:0", "venom:0", "spider:0",
]

static var _db := {}


# ---------- Доступ к данным ----------

static func db() -> Dictionary:
	if _db.is_empty():
		for c in BASE:
			_db[c[0]] = {"name": c[1], "kind": c[2], "art": c[3], "stats": c[4], "mods": c[5], "flavor": c[6]}
	return _db


static func id_of(key: String) -> String:
	return key.split(":")[0]


static func variant_of(key: String) -> int:
	var parts := key.split(":")
	return int(parts[1]) if parts.size() > 1 else 0


static func base(key: String) -> Dictionary:
	return db()[id_of(key)]


static func mod_id(key: String) -> String:
	var v := variant_of(key)
	if v <= 0:
		return ""
	var mods: Array = base(key)["mods"]
	return str(mods[v - 1])


static func stats(key: String) -> Dictionary:
	var s: Dictionary = (base(key)["stats"] as Dictionary).duplicate()
	var m := mod_id(key)
	if m != "":
		_apply_mod(s, m)
	return s


static func roll_variant() -> int:
	var r := randf()
	if r < 0.4:
		return 0
	if r < 0.7:
		return 1
	return 2


static func random_reward_keys(n: int) -> Array:
	var ids: Array = db().keys()
	ids.shuffle()
	var out: Array = []
	for i in n:
		out.append("%s:%d" % [ids[i], roll_variant()])
	return out


# ---------- Модификаторы ----------

static func _boost(s: Dictionary, pct: float, min_add: int) -> void:
	for k in ["dmg", "block", "heal", "poison"]:
		if int(s.get(k, 0)) > 0:
			var v := int(s[k])
			s[k] = v + maxi(min_add, int(round(v * pct)))
			return
	for k in ["draw", "energy", "weak", "vuln"]:
		if int(s.get(k, 0)) > 0:
			s[k] = int(s[k]) + 1
			return


static func _apply_mod(s: Dictionary, mod: String) -> void:
	match mod:
		"tempered":
			_boost(s, 0.4, 2)
		"light":
			s["cost"] = maxi(int(s.get("cost", 0)) - 1, 0)
		"venom":
			s["poison"] = int(s.get("poison", 0)) + 3
		"frail":
			s["weak"] = int(s.get("weak", 0)) + 2
		"expose":
			s["vuln"] = int(s.get("vuln", 0)) + 2
		"swift":
			s["draw"] = int(s.get("draw", 0)) + 1
		"ghost":
			s["cost"] = maxi(int(s.get("cost", 0)) - 1, 0)
			s["exhaust"] = true
		"heavy":
			s["cost"] = int(s.get("cost", 0)) + 1
			_boost(s, 0.8, 3)
		"ward":
			s["block"] = int(s.get("block", 0)) + 4
		"blood":
			s["heal"] = int(s.get("heal", 0)) + 3
		"echo":
			s["hits"] = int(s.get("hits", 1)) + 1
		"sacrifice":
			s["selfdmg"] = int(s.get("selfdmg", 0)) + 2
			_boost(s, 0.7, 3)
		"focus":
			s["energy"] = int(s.get("energy", 0)) + 1


# ---------- Тексты ----------

static func cost_text(s: Dictionary) -> String:
	var c := int(s.get("cost", 0))
	if c == 0:
		return "Бесплатно"
	return "Энергия: %d" % c


static func describe(s: Dictionary) -> String:
	var lines: Array = []
	var dmg := int(s.get("dmg", 0))
	if dmg > 0:
		var hits := int(s.get("hits", 1))
		if hits > 1:
			lines.append("Урон [color=#ff8a70]%d ×%d[/color]" % [dmg, hits])
		else:
			lines.append("Урон [color=#ff8a70]%d[/color]" % dmg)
	if int(s.get("block", 0)) > 0:
		lines.append("Блок [color=#7fb0ff]+%d[/color]" % int(s["block"]))
	if int(s.get("heal", 0)) > 0:
		lines.append("Жизнь [color=#ffd86b]+%d[/color]" % int(s["heal"]))
	if int(s.get("poison", 0)) > 0:
		lines.append("Врагу: [color=#8fdc5a]Яд +%d[/color]" % int(s["poison"]))
	if int(s.get("weak", 0)) > 0:
		lines.append("Врагу: [color=#d9a05a]Слабость +%d[/color]" % int(s["weak"]))
	if int(s.get("vuln", 0)) > 0:
		lines.append("Врагу: [color=#e0627a]Уязвимость +%d[/color]" % int(s["vuln"]))
	if int(s.get("draw", 0)) > 0:
		lines.append("Добор [color=#c9a0ff]+%d[/color]" % int(s["draw"]))
	if int(s.get("energy", 0)) > 0:
		lines.append("Энергия [color=#9ad0ff]+%d[/color]" % int(s["energy"]))
	if int(s.get("selfdmg", 0)) > 0:
		lines.append("[color=#ff5a5a]Потеря жизни: %d[/color]" % int(s["selfdmg"]))
	if bool(s.get("exhaust", false)):
		lines.append("[color=#c9c9c9]Истощение[/color]")
	return "\n".join(lines)


static func tips(s: Dictionary) -> String:
	var t := ""
	for k in StatusData.KEYS:
		if int(s.get(k, 0)) > 0:
			var info: Dictionary = StatusData.INFO[k]
			t += "[color=%s]%s[/color]: [color=#9a8f80]%s[/color]\n" % [info["color"], info["name"], info["tip"]]
	if bool(s.get("exhaust", false)):
		t += "[color=#c9c9c9]Истощение[/color]: [color=#9a8f80]карта уходит из боя до его конца.[/color]\n"
	if int(s.get("draw", 0)) > 0:
		t += "[color=#c9a0ff]Добор[/color]: [color=#9a8f80]столько карт можно взять из колоды кликом, сверх лимита хода.[/color]\n"
	return t.strip_edges()


# ---------- Проверка всех 120 карт ----------

static func validate() -> Array:
	var problems: Array = []
	for id in db():
		var b: Dictionary = db()[id]
		var mods: Array = b["mods"]
		if mods.size() != 2:
			problems.append("%s: должно быть ровно 2 модификатора" % id)
			continue
		for v in range(3):
			var key := "%s:%d" % [id, v]
			var s := stats(key)
			if int(s.get("energy", 0)) > 0 and int(s.get("cost", 0)) > 0:
				problems.append("%s: даёт энергию, но стоит энергию" % key)
			var has_effect := false
			for k in ["dmg", "block", "heal", "poison", "weak", "vuln", "draw", "energy"]:
				if int(s.get(k, 0)) > 0:
					has_effect = true
			if not has_effect:
				problems.append("%s: карта ничего не делает" % key)
			if v > 0:
				var m := str(mods[v - 1])
				if not MODS.has(m):
					problems.append("%s: неизвестный модификатор %s" % [key, m])
					continue
				var base_cost := int((b["stats"] as Dictionary).get("cost", 0))
				if (m == "light" or m == "ghost") and base_cost == 0:
					problems.append("%s: модификатор %s на бесплатной карте" % [key, m])
				if m == "echo" and int((b["stats"] as Dictionary).get("dmg", 0)) <= 0:
					problems.append("%s: модификатор echo на карте без урона" % key)
				if s == (b["stats"] as Dictionary):
					problems.append("%s: модификатор %s ничего не меняет" % [key, m])
	for sk in STARTER_DECK:
		var kstr := str(sk)
		var sid := id_of(kstr)
		if not db().has(sid):
			problems.append("STARTER_DECK: неизвестная карта %s" % kstr)
		elif not kstr.contains(":") or variant_of(kstr) < 0 or variant_of(kstr) > 2:
			problems.append("STARTER_DECK: неверный вариант %s" % kstr)
	return problems
