class_name EnemyData
extends RefCounted

const ENEMIES := [
	{"name": "Хранитель", "hp": 40, "intents": ["hit", "hit", "heavy", "guard"]},
	{"name": "Жрец воска", "hp": 46, "intents": ["hit", "curse", "guard", "spit"]},
	{"name": "Паук-жнец", "hp": 52, "intents": ["spit", "spit", "hit", "curse"]},
	{"name": "Безликий", "hp": 64, "intents": ["heavy", "hit", "curse", "spit", "guard"]},
]

const LINES := {
	"intro": [
		"Садись, любезный! Карты ждать не умеют — а вот твой гроб умеет.",
		"Пришёл за своей душой? Она пока в моём левом кармане. Сыграем — верну. Может быть.",
		"Свечи горят, море спит, прилив по расписанию... Идеальный вечер, чтобы кое-кто ушёл ко дну! Ха!",
	],
	"attack": [
		"Держи, голубчик! Второе — со скидкой на похороны.",
		"Вот ЭТО я называю ударом! Твои кости назовут это иначе.",
		"Свеча погасла. Не переживай — тьма у меня в родне!",
	],
	"curse": [
		"Чуешь? Старая морская магия... пахнет рыбой и вечностью.",
		"Не кисни! Самое неприятное я припас на десерт.",
		"Слабость заразительна, голубчик. Только не чихай — вдруг подхватишь!",
	],
	"hit": [
		"Ха! Недурно! Я почти почувствовал это одним щупальцем. Почти.",
		"Ого, какой размах! Ещё разок — и я, возможно, моргну.",
		"Больно? Отлично! Мёртвым я карт не показываю.",
	],
	"guard": [
		"Бей, бей! Моя броня старше твоей родословной.",
		"Не так быстро, любезный: сначала реверанс — потом на дно.",
	],
	"win": [
		"Забирай награду, победитель. И стул прихвати — он тебе ещё понадобится.",
		"Твой азарт мне нравится. Прекрасно смотрится на дне морском! Мы ещё сыграем.",
	],
	"lose": [
		"Тьма уже греет тебе стул. Она терпеливая — в отличие от меня.",
		"Твоя душа теперь в моей коллекции. Не волнуйся, капитан: я коллекционер, а не варвар.",
	],
}


static func get_enemy(fight_no: int) -> Dictionary:
	return ENEMIES[(fight_no - 1) % ENEMIES.size()]


static func make_intent(type: String, fight_no: int) -> Dictionary:
	var bonus := fight_no - 1
	match type:
		"hit":
			return {"text": "Удар", "dmg": randi_range(6, 9) + bonus}
		"heavy":
			return {"text": "Тяжёлый удар", "dmg": 13 + bonus * 2}
		"guard":
			return {"text": "Защита", "block": 8 + bonus * 2}
		"curse":
			return {"text": "Проклятие", "weak": 2, "vuln": 2}
		"spit":
			return {"text": "Ядовитый плевок", "dmg": 4 + bonus, "poison": 3 + int(bonus * 0.5)}
	return {"text": "...", "block": 0}


static func intent_text(intent: Dictionary, enemy_weak: int, player_vuln: int) -> String:
	if intent.is_empty():
		return ""
	var parts: Array = []
	if intent.has("dmg"):
		parts.append("%d урона" % StatusData.calc_damage(int(intent["dmg"]), enemy_weak, player_vuln))
	if intent.has("block"):
		parts.append("%d блока" % int(intent["block"]))
	if intent.has("poison"):
		parts.append("Яд +%d" % int(intent["poison"]))
	if intent.has("weak"):
		parts.append("Слабость +%d" % int(intent["weak"]))
	if intent.has("vuln"):
		parts.append("Уязвимость +%d" % int(intent["vuln"]))
	return "%s — %s" % [intent["text"], ", ".join(parts)]
