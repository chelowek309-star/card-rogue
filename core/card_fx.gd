class_name CardFX
extends RefCounted

# «Дух» карты: персонаж поднимается из сыгранной карты и выполняет эффект.
# Яд — швыряет колбу с зельем, урон — рубит светящимися разрезами,
# защита — ставит купол, исцеление — световой столб, проклятия — рунный знак.

const SPIRIT_SIZE := Vector2(0.44, 0.58)

static var _art := CardArt.new()
static var _glow_tex: ImageTexture


# Главный вход: from — где стоит карта, to — куда летит эффект.
static func play(parent: Node, key: String, stats: Dictionary, from: Vector3, to: Vector3, on_shake: Callable) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	_run(parent, _art.spirit_texture(key), key, stats, from, to, on_shake, false)


# Ответная анимация противника: kind = hit/heavy/guard/curse/spit.
static func enemy_play(parent: Node, kind: String, from: Vector3, to: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var stats := {"dmg": 7}
	match kind:
		"heavy":
			stats = {"dmg": 14}
		"guard":
			stats = {"block": 10}
		"curse":
			stats = {"weak": 2, "vuln": 2}
		"spit":
			stats = {"poison": 4, "dmg": 3}
	_run(parent, _art.enemy_spirit(kind), "e_" + kind, stats, from, to, Callable(), true)


static func _run(parent: Node, spirit_tex: Texture2D, key: String, stats: Dictionary, from: Vector3, to: Vector3, on_shake: Callable, enemy: bool) -> void:
	var tree := parent.get_tree()
	var base_pos := from + Vector3(0.0, 0.015, 0.0)
	var kc := Color(0.9, 0.75, 0.4)
	if not enemy:
		kc = CardData.KIND_COLORS[str(CardData.base(key)["kind"])]
	else:
		kc = Color(0.35, 0.65, 0.6)

	var dmg := int(stats.get("dmg", 0))
	var poison := int(stats.get("poison", 0))
	var block := int(stats.get("block", 0))
	var heal := int(stats.get("heal", 0))
	var hexes := int(stats.get("weak", 0)) + int(stats.get("vuln", 0))
	var utility := int(stats.get("draw", 0)) + int(stats.get("energy", 0))
	var hits := maxi(int(stats.get("hits", 1)), 1)
	var selfdmg := int(stats.get("selfdmg", 0))

	# Корень эффектов живёт на сцене (переживает духа)
	var root := Node3D.new()
	root.name = "CardFX"
	parent.add_child(root)

	# --- Свечение карты перед подъёмом ---
	var glow := _additive_quad(root, 0.52, _glow(), Color(kc.r, kc.g, kc.b, 0.85))
	glow.position = base_pos + Vector3(0.0, 0.05, 0.0)
	glow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	glow.scale = Vector3(0.4, 0.4, 0.4)
	var tw0 := tree.create_tween()
	tw0.tween_property(glow, "scale", Vector3(1.15, 1.15, 1.15), 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# --- Поток искр из карты к духу (wisps) ---
	_motes(root, base_pos + Vector3(0.0, 0.02, 0.0), Color(kc.r, kc.g, kc.b, 1.0), 10, 0.55)

	# --- Дух: билборд с персонажем карты ---
	var spirit := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = SPIRIT_SIZE
	spirit.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_texture = spirit_tex
	sm.albedo_color = Color(1, 1, 1, 0)
	sm.emission_enabled = true
	sm.emission = kc.lightened(0.35)
	sm.emission_energy_multiplier = 0.5
	spirit.material_override = sm
	spirit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(spirit)
	spirit.position = base_pos + Vector3(0.0, 0.10, 0.0)
	spirit.scale = Vector3(0.55, 0.16, 1.0)

	# Подъём: распрямляется, встаёт, слегка перелетает
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spirit, "position", base_pos + Vector3(0.0, 0.335, 0.02), 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(spirit, "scale", Vector3(1.10, 1.14, 1.0), 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sm, "albedo_color:a", 1.0, 0.26)
	await tree.create_timer(0.40).timeout
	if not is_instance_valid(root):
		return
	var tw2 := tree.create_tween()
	tw2.tween_property(spirit, "scale", Vector3(1.0, 1.0, 1.0), 0.11)

	# Замах к цели
	var tw3 := tree.create_tween()
	tw3.tween_property(spirit, "rotation_degrees:x", -11.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tree.create_timer(0.13).timeout
	if not is_instance_valid(root):
		return

	# --- Выбор эффекта: яд > урон > проклятие > защита > исцеление > утилиты ---
	var primary := ""
	if poison > 0:
		primary = "poison"
	elif dmg > 0:
		primary = "dmg"
	elif hexes > 0:
		primary = "hex"
	elif block > 0:
		primary = "block"
	elif heal > 0:
		primary = "heal"
	elif utility > 0:
		primary = "utility"

	var impact := Vector3.ZERO
	match primary:
		"poison":
			impact = await _throw_flask(root, spirit, to, kc, on_shake)
			if dmg > 0:
				await _slashes(root, spirit, impact, 1, on_shake, 0.20)
			if hexes > 0:
				_burst(root, impact, Color(0.55, 0.3, 0.8), 14, 1.2, 0.9)
		"dmg":
			impact = await _slashes(root, spirit, to, hits, on_shake, 0.62 if dmg >= 10 else 0.38)
			if poison > 0:
				_burst(root, impact, Color(0.45, 0.9, 0.3), 18, 1.4, 1.0)
				_cloud(root, impact, Color(0.4, 0.85, 0.3))
			if hexes > 0:
				_ring(root, impact, Color(0.55, 0.3, 0.8), 0.5, 3.0)
		"hex":
			impact = await _throw_sigil(root, spirit, to, on_shake)
			if dmg > 0:
				await _slashes(root, spirit, impact, 1, on_shake, 0.20)
		"block":
			var p := base_pos + Vector3(0.0, 0.34, 0.0)
			_ring(root, p, Color(0.55, 0.75, 1.0), 0.7, 3.4)
			_barrier(root, base_pos)
			_motes(root, base_pos + Vector3(0.0, 0.1, 0.0), Color(0.7, 0.85, 1.0), 16)
			_shake(on_shake, 0.16)
		"heal":
			var p := base_pos + Vector3(0.0, 0.25, 0.0)
			_column(root, base_pos, Color(1.0, 0.85, 0.45))
			_motes(root, base_pos + Vector3(0.0, 0.1, 0.0), Color(1.0, 0.9, 0.5), 18)
			_ring(root, p, Color(1.0, 0.85, 0.45), 0.6, 2.6)
			_shake(on_shake, 0.10)
		"utility":
			var p := base_pos + Vector3(0.0, 0.30, 0.0)
			_ring(root, p, Color(0.55, 0.85, 1.0), 0.55, 2.4)
			_motes(root, base_pos + Vector3(0.0, 0.1, 0.0), Color(0.6, 0.9, 1.0), 14)
		_:
			_ring(root, base_pos + Vector3(0.0, 0.30, 0.0), kc.lightened(0.3), 0.5, 2.2)

	if selfdmg > 0:
		_flash(root, base_pos + Vector3(0.0, 0.32, 0.0), Color(1.0, 0.35, 0.25), 0.5)

	# --- Дух растворяется в искрах ---
	_motes(root, spirit.position, Color(1.0, 0.95, 0.75), 8, 0.5)
	var tw4 := tree.create_tween()
	tw4.set_parallel(true)
	tw4.tween_property(spirit, "position", base_pos + Vector3(0.0, 0.16, 0.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw4.tween_property(spirit, "scale", Vector3(0.42, 0.10, 1.0), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw4.tween_property(sm, "albedo_color:a", 0.0, 0.30)
	tw4.tween_property(spirit, "rotation_degrees:x", 0.0, 0.30)
	tw4.tween_property(glow, "scale", Vector3(0.25, 0.25, 0.25), 0.34)
	await tree.create_timer(0.42).timeout
	if is_instance_valid(root):
		root.queue_free()


# ---------- Эффекты ----------

# Бросок зелья: колба по дуге, взрыв ядовитым облаком.
static func _throw_flask(root: Node3D, spirit: Node3D, to: Vector3, kc: Color, on_shake: Callable) -> Vector3:
	var tree := root.get_tree()
	var hand := spirit.position + Vector3(signf(to.x - spirit.position.x) * 0.14, 0.02, 0.03)
	# колба: тело + горлышко + пробка
	var flask := _sphere(root, 0.032, Color(0.45, 0.95, 0.35), 2.6)
	flask.position = hand
	var neck := _sphere(root, 0.016, Color(0.55, 0.95, 0.42), 2.2)
	neck.position = hand + Vector3(0.0, 0.035, 0.0)
	neck.scale = Vector3(0.8, 1.3, 0.8)
	_trail(flask, Color(0.45, 0.9, 0.3))
	# замах и бросок
	var tw0 := tree.create_tween()
	tw0.tween_property(spirit, "rotation_degrees:x", 15.0, 0.11)
	await tree.create_timer(0.11).timeout
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flask, "position", to, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(flask, "position:y", (hand.y + to.y) * 0.5 + 0.34, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(flask, "rotation_degrees", Vector3(360.0, 240.0, 180.0), 0.46)
	tw.tween_property(neck, "position", to + Vector3(0.0, 0.035, 0.0), 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(neck, "position:y", (hand.y + to.y) * 0.5 + 0.375, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tree.create_timer(0.46).timeout
	if is_instance_valid(flask):
		flask.queue_free()
	if is_instance_valid(neck):
		neck.queue_free()
	# удар: вспышка + волна + облако + искры
	_flash(root, to, Color(0.55, 1.0, 0.4), 0.62)
	_ring(root, to, Color(0.5, 0.95, 0.35), 0.38, 3.6)
	_burst(root, to, Color(0.45, 0.9, 0.3), 30, 1.7, 1.1)
	_cloud(root, to, Color(0.4, 0.85, 0.3))
	_shake(on_shake, 0.5)
	var tw3 := tree.create_tween()
	tw3.tween_property(spirit, "rotation_degrees:x", -5.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return to


# Светящиеся разрезы: следы летят в цель и взрываются.
static func _slashes(root: Node3D, spirit: Node3D, to: Vector3, hits: int, on_shake: Callable, power: float) -> Vector3:
	var tree := root.get_tree()
	var from := spirit.position + Vector3(signf(to.x - spirit.position.x) * 0.16, 0.02, 0.05)
	# выпад духа
	var twl := tree.create_tween()
	twl.tween_property(spirit, "rotation_degrees:x", 9.0, 0.10)
	for h in hits:
		var streak := _additive_quad(root, 1.0, _glow(), Color(1.0, 0.85, 0.55, 0.9))
		var sq: QuadMesh = streak.mesh
		sq.size = Vector2(0.075 + power * 0.03, 0.68 + power * 0.25)
		streak.position = from + Vector3(0.0, float(h) * 0.014 - (hits - 1) * 0.007, 0.0)
		var tw := tree.create_tween()
		tw.set_parallel(true)
		tw.tween_property(streak, "position", to, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(streak, "rotation_degrees", Vector3(0.0, 0.0, 30.0 - float(h) * 24.0), 0.22)
		tw.chain().tween_callback(streak.queue_free)
		await tree.create_timer(0.115).timeout
		if not is_instance_valid(root):
			return to
	await tree.create_timer(0.12).timeout
	_flash(root, to, Color(1.0, 0.85, 0.55), 0.42 + power * 0.3)
	_ring(root, to, Color(1.0, 0.8, 0.5), 0.30, 3.2 + power)
	_burst(root, to, Color(1.0, 0.75, 0.4), 24 + int(power * 12.0), 1.7 + power, 1.5)
	_shake(on_shake, power)
	var tw2 := tree.create_tween()
	tw2.tween_property(spirit, "rotation_degrees:x", -4.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return to


# Рунный знак: медленный вращающийся диск к цели + тёмный взрыв.
static func _throw_sigil(root: Node3D, spirit: Node3D, to: Vector3, on_shake: Callable) -> Vector3:
	var tree := root.get_tree()
	var from := spirit.position + Vector3(signf(to.x - spirit.position.x) * 0.15, 0.02, 0.03)
	var ring := _torus(root, 0.085, 0.017, Color(0.65, 0.35, 0.95), 3.0)
	ring.position = from
	var core := _sphere(root, 0.048, Color(0.55, 0.25, 0.85), 2.4)
	core.position = from
	_trail(ring, Color(0.6, 0.35, 0.95))
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "position", to, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(core, "position", to, 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(ring, "rotation_degrees", Vector3(360.0, 540.0, 180.0), 0.58)
	await tree.create_timer(0.58).timeout
	if is_instance_valid(ring):
		ring.queue_free()
	if is_instance_valid(core):
		core.queue_free()
	_flash(root, to, Color(0.75, 0.5, 1.0), 0.58)
	_ring(root, to, Color(0.65, 0.35, 0.95), 0.42, 3.2)
	_ring(root, to, Color(0.45, 0.2, 0.7), 0.62, 2.0)
	_burst(root, to, Color(0.6, 0.35, 0.95), 22, 1.35, 0.6)
	_shake(on_shake, 0.38)
	return to


static func _ring(parent: Node, pos: Vector3, col: Color, dur: float, grow: float = 3.0) -> void:
	var ring := _torus(parent, 0.10, 0.013, col, 2.2)
	ring.position = pos
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat: StandardMaterial3D = ring.material_override
	var tree := parent.get_tree()
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(grow, grow, grow), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(ring.queue_free)


static func _barrier(parent: Node, pos: Vector3) -> void:
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.42
	dome.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.albedo_color = Color(0.5, 0.72, 1.0, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.78, 1.0)
	mat.emission_energy_multiplier = 1.1
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(dome)
	dome.position = pos + Vector3(0.0, -0.06, 0.02)
	dome.scale = Vector3(0.2, 0.2, 0.2)
	var tree := parent.get_tree()
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(dome, "scale", Vector3(1.15, 1.15, 1.15), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.10, 1.1).set_delay(0.45)
	tw.chain().tween_callback(dome.queue_free)


static func _column(parent: Node, pos: Vector3, col: Color) -> void:
	var q := _additive_quad(parent, 1.0, _glow(), Color(col.r, col.g, col.b, 0.55))
	q.mesh.size = Vector2(0.36, 1.1)
	q.position = pos + Vector3(0.0, 0.52, 0.0)
	q.scale = Vector3(0.25, 0.6, 1.0)
	var mat: StandardMaterial3D = q.material_override
	var tree := parent.get_tree()
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3(1.05, 1.05, 1.0), 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(q.queue_free)


static func _flash(parent: Node, pos: Vector3, col: Color, size: float) -> void:
	var q := _additive_quad(parent, size, _glow(), Color(col.r, col.g, col.b, 0.95))
	q.position = pos
	var mat: StandardMaterial3D = q.material_override
	var tree := parent.get_tree()
	var tw := tree.create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3(1.9, 1.9, 1.9), 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.30)
	tw.chain().tween_callback(q.queue_free)


# ---------- Частицы ----------

static func _burst(parent: Node, pos: Vector3, col: Color, count: int, speed: float, gravity: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.62
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.55
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -gravity, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var mesh := SphereMesh.new()
	mesh.radius = 0.014
	mesh.height = 0.028
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos
	p.emitting = true
	_auto_free(p, 1.1)


static func _motes(parent: Node, pos: Vector3, col: Color, count: int, rise: float = 0.3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 1.1
	p.explosiveness = 0.25
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = rise * 0.4
	p.initial_velocity_max = rise
	p.gravity = Vector3(0.0, 0.10, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.010
	mesh.height = 0.020
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos
	p.emitting = true
	_auto_free(p, 1.6)


static func _cloud(parent: Node, pos: Vector3, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 16
	p.lifetime = 1.5
	p.explosiveness = 0.6
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.10
	p.initial_velocity_max = 0.30
	p.gravity = Vector3(0.0, -0.05, 0.0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.030
	mesh.height = 0.06
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.8
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.position = pos
	p.emitting = true
	_auto_free(p, 2.2)


static func _trail(host: Node3D, col: Color) -> void:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.32
	p.direction = Vector3.BACK
	p.spread = 25.0
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.12
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var mesh := SphereMesh.new()
	mesh.radius = 0.011
	mesh.height = 0.022
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.5
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(p)
	p.emitting = true


# ---------- Геометрия и материалы ----------

static func _sphere(parent: Node, r: float, col: Color, em: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = em
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _torus(parent: Node, r: float, t: float, col: Color, em: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - t
	tm.outer_radius = r + t
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = em
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# Аддитивный билборд-квад со свечением.
static func _additive_quad(parent: Node, size: float, tex: Texture2D, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex
	mat.albedo_color = col
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _glow() -> ImageTexture:
	if _glow_tex != null:
		return _glow_tex
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32.0, y - 32.0).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


static func _auto_free(p: Node, delay: float) -> void:
	await p.get_tree().create_timer(delay).timeout
	if is_instance_valid(p):
		p.queue_free()


static func _shake(cb: Callable, amount: float) -> void:
	if cb.is_valid():
		cb.call(amount)
