class_name StatusData
extends RefCounted

const KEYS := ["poison", "weak", "vuln"]

const INFO := {
	"poison": {"name": "Яд", "color": "#8fdc5a", "tip": "В начале своего хода носитель теряет жизнь, равную яду (блок не спасает), затем яд уменьшается на 1."},
	"weak": {"name": "Слабость", "color": "#d9a05a", "tip": "Атаки носителя наносят на 25% меньше урона. Спадает на 1 в конце его хода."},
	"vuln": {"name": "Уязвимость", "color": "#e0627a", "tip": "Носитель получает на 50% больше урона от атак. Спадает на 1 в конце его хода."},
}


static func empty() -> Dictionary:
	return {"poison": 0, "weak": 0, "vuln": 0}


static func calc_damage(base: int, attacker_weak: int, target_vuln: int) -> int:
	var d := float(base)
	if attacker_weak > 0:
		d *= 0.75
	if target_vuln > 0:
		d *= 1.5
	return int(floor(d))


static func tick_down(st: Dictionary) -> void:
	st["weak"] = maxi(int(st["weak"]) - 1, 0)
	st["vuln"] = maxi(int(st["vuln"]) - 1, 0)


static func tips_text(st: Dictionary) -> String:
	var t := ""
	for k in KEYS:
		var v := int(st[k])
		if v > 0:
			var info: Dictionary = INFO[k]
			t += "[color=%s]%s %d[/color]: [color=#9a8f80]%s[/color]\n" % [info["color"], info["name"], v, info["tip"]]
	return t.strip_edges()


static func short_text(st: Dictionary) -> String:
	var parts: Array = []
	if int(st["poison"]) > 0:
		parts.append("Яд %d" % int(st["poison"]))
	if int(st["weak"]) > 0:
		parts.append("Слабость %d" % int(st["weak"]))
	if int(st["vuln"]) > 0:
		parts.append("Уязвимость %d" % int(st["vuln"]))
	return " · ".join(parts)
