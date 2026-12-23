class_name HandView
extends Node3D

signal fx_shake(amount: float)

const HAND_Z := 0.62
const CARD_SIZE := Vector3(0.17, 0.004, 0.25)
const CW := 64
const CH := 96
const PX_X := 0.17 / 64.0
const PX_Z := 0.25 / 96.0
# Высота карты над центром колоды, пока она ждёт руку (верхняя грань стопки).
# Карта парит над колодой -> уменьши, уходит внутрь колоды -> увеличь.
const DECK_TOP := 0.043
const STACK_STEP := 0.006
# Все карты (до 6) лежат на столе аккуратной дугой: берутся и играются прямо со стола.
const FAN_TILT := 7.0        # наклон крайних карт, градусы
const FAN_Z_BOW := 0.020     # насколько центр ряда ближе к игроку, м
const HOVER_LIFT := 0.028    # подъём карты при наведении, м
const HOVER_TILT := -5.0     # наклон карты к игроку при наведении, градусы
const HOVER_SCALE := 1.03    # увеличение карты при наведении
# Сколько рука держит карту перед тем, как положить её из руки на стол.
const PLAY_PAUSE := 0.3
# Цвет бумаги карты: белый — лица карт уже покрашены (textures/cards).
const CARD_TINT := Color(1, 1, 1)
# Собственное свечение карты. 0.0 = карта только отражает свет.
const CARD_GLOW := 0.0
static var _face_mats := {}

var art := CardArt.new()
var hand: Array = []
var rewards: Array = []
var hovered: Node = null
# Сколько операций рук сейчас идёт (добор, розыгрыш, сброс)
var _flying := 0
var _card_box_mesh: BoxMesh
var _card_back_mat: StandardMaterial3D
var _card_plane_mesh: PlaneMesh
var _shape_table: BoxShape3D
var _spread_tw: Tween = null


func _ready() -> void:
	_ensure_shared()
	Hands.carry_started.connect(_on_carry_started)


func _exit_tree() -> void:
	if Hands.carry_started.is_connected(_on_carry_started):
		Hands.carry_started.disconnect(_on_carry_started)


func _ensure_shared() -> void:
	if _card_box_mesh != null:
		return
	_card_box_mesh = TableWorld.box(CARD_SIZE)
	_card_back_mat = StandardMaterial3D.new()
	_card_back_mat.albedo_texture = art.player_back_texture()
	_card_back_mat.albedo_color = Color(1, 1, 1)
	_card_back_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_card_back_mat.roughness = 0.85
	_card_back_mat.metallic_specular = 0.3
	_card_plane_mesh = PlaneMesh.new()
	_card_plane_mesh.size = Vector2(CARD_SIZE.x, CARD_SIZE.z)
	_shape_table = BoxShape3D.new()
	_shape_table.size = Vector3(CARD_SIZE.x, 0.024, CARD_SIZE.z)


func is_busy() -> bool:
	return _flying > 0
func _on_carry_started(card: Node) -> void:
	if is_instance_valid(card) and card.has_meta("waiting"):
		card.set_meta("waiting", false)
# ---------- Учёт карт ----------
# Все карты лежат на столе; рука подходит к выбранной и уносит её в зону розыгрыша.
func _entry_of_node(body: Node) -> Dictionary:
	for e in hand:
		var d: Dictionary = e
		if d["node"] == body:
			return d
	return {}


# Ближняя к карте рука: руки никогда не пересекаются над рядом карт.
func _side_for(x: float) -> float:
	return 1.0 if x >= 0.0 else -1.0
# ---------- События боя ----------
func on_drawn(key: String) -> void:
	# Уже лежащие на колоде карты приподнимаем: новая ляжет под ними,
	# старшая остаётся сверху, и рука берёт именно её. Подъём — плавный,
	# без вертикального «попа» на 6 мм.
	for e in hand:
		var d: Dictionary = e
		var n: Node3D = d["node"]
		if is_instance_valid(n) and bool(n.get_meta("waiting", false)):
			var lift_tw := create_tween()
			lift_tw.tween_property(n, "position:y", n.position.y + STACK_STEP, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var entry := spawn_card(key, "card")
	var body: StaticBody3D = entry["node"]
	# Пока карта не легла, её нельзя ни навести, ни разыграть
	body.collision_layer = 0
	body.set_meta("ready", false)
	body.set_meta("busy", true)
	body.set_meta("waiting", true)
	body.position = TableWorld.DECK_POS + Vector3(0, DECK_TOP, 0)
	hand.append(entry)
	layout_hand()
	_deliver(entry)


func _deliver(entry: Dictionary) -> void:
	var body: StaticBody3D = entry["node"]
	var slot := _hand_slot(maxi(index_of(body), 0), hand.size())
	var rot := Vector3(0.0, deg_to_rad(-slot.x * FAN_TILT), 0.0)
	_flying += 1
	await Hands.carry(body, slot, rot, _side_for(slot.x))
	_flying -= 1
	if not is_instance_valid(body):
		return
	body.set_meta("waiting", false)
	if bool(body.get_meta("dead", false)):
		_vanish(body)
		return
	body.set_meta("busy", false)
	body.set_meta("ready", true)
	body.collision_layer = 1
	layout_hand()
func on_played(index: int) -> void:
	if index < 0 or index >= hand.size():
		return
	var entry: Dictionary = hand[index]
	hand.remove_at(index)
	_kill_tween(entry)
	var body: StaticBody3D = entry["node"]
	body.collision_layer = 0
	body.set_meta("ready", false)
	body.set_meta("busy", true)
	# Карта взлетает над столом и ждёт руку: остальные в это время
	# переезжают под ней, а пальцы при захвате не задевают соседей.
	var tw := create_tween()
	tw.tween_property(body, "position:y", body.position.y + 0.06, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	layout_hand()
	_play_flow(body, _side_for(body.position.x))
func _play_flow(body: StaticBody3D, side: float) -> void:
	_flying += 1
	await Hands.carry(body, TableWorld.PLAY_POS, Vector3.ZERO, side, PLAY_PAUSE)
	_flying -= 1
	if not is_instance_valid(body):
		return
	body.set_meta("busy", false)
	# «Дух» карты поднимается из карты и выполняет эффект на противнике.
	_play_card_fx(body.position, str(body.get_meta("key", "")))
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(body):
		_discard_flow(body, 0.0)


func _play_card_fx(from: Vector3, key: String) -> void:
	await CardFX.play(get_tree().current_scene, key, CardData.stats(key), from,
			Vector3(0.0, 1.44, -1.06), Callable(self, "_emit_shake"))


func _emit_shake(amount: float) -> void:
	fx_shake.emit(amount)
func _vanish(body: Node3D) -> void:
	var tw := create_tween()
	tw.tween_property(body, "scale", Vector3(0.01, 0.01, 0.01), 0.2)
	tw.tween_callback(body.queue_free)
# Сыгранная или сброшенная карта уезжает в стопку колоды и исчезает в ней.
func _discard_flow(body: Node3D, delay: float) -> void:
	if not is_instance_valid(body):
		return
	body.collision_layer = 0
	body.set_meta("ready", false)
	body.set_meta("busy", true)
	body.set_meta("discarding", true)
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	var dst := TableWorld.DECK_POS + Vector3(0, 0.11, 0)
	# Карта летит по дуге: вверх-вперёд-вниз, а не прямой линией по столу.
	tw.tween_property(body, "position:x", dst.x, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "position:z", dst.z, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "position:y", body.position.y + 0.12, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "position:y", dst.y, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.17)
	tw.tween_property(body, "rotation_degrees:y", body.rotation_degrees.y + 14.0, 0.34)
	tw.chain().tween_property(body, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
	tw.chain().tween_callback(body.queue_free)
func clear_hand() -> void:
	# Карты уезжают в колоду каскадом (сброс в конце хода).
	var i := 0
	for e in hand:
		_kill_tween(e)
		var node: Node = e["node"]
		if not is_instance_valid(node):
			i += 1
			continue
		if bool(node.get_meta("busy", false)):
			# Эту карту прямо сейчас несёт рука: уберём, когда донесёт
			node.set_meta("dead", true)
		else:
			_discard_flow(node, 0.05 * float(i))
		i += 1
	hand.clear()


func clear_rewards() -> void:
	for e in rewards:
		_kill_tween(e)
		var node: Node = e["node"]
		if not is_instance_valid(node):
			continue
		if bool(node.get_meta("busy", false)):
			node.set_meta("dead", true)
		else:
			_discard_flow(node, 0.0)
	rewards.clear()
func show_rewards(keys: Array) -> void:
	clear_rewards()
	for i in keys.size():
		var entry := spawn_card(str(keys[i]), "reward")
		var node: Node3D = entry["node"]
		var target := Vector3((i - 1) * 0.26, 1.005, -0.05)
		var mid := Vector3((node.position.x + target.x) / 2.0, 1.4, (node.position.z + target.z) / 2.0)
		var tw := create_tween()
		entry["tw"] = tw
		tw.tween_interval(0.15 * i)
		tw.tween_property(node, "position", mid, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		# Посадка мягкая (замедление внизу), а не удар с ускорением.
		tw.tween_property(node, "position", target, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		rewards.append(entry)
func index_of(body: Node) -> int:
	for i in hand.size():
		if hand[i]["node"] == body:
			return i
	return -1
# ---------- Создание карты ----------
func spawn_card(key: String, meta_kind: String) -> Dictionary:
	_ensure_shared()
	var body := StaticBody3D.new()
	body.set_meta("kind", meta_kind)
	body.set_meta("key", key)
	body.position = TableWorld.DECK_POS + Vector3(0, 0.06, 0)
	add_child(body)
	var col := CollisionShape3D.new()
	col.shape = _shape_table
	col.position = Vector3(0, 0.01, 0)
	body.add_child(col)
	var visual := Node3D.new()
	body.add_child(visual)
	var back := MeshInstance3D.new()
	back.mesh = _card_box_mesh
	back.material_override = _card_back_mat
	visual.add_child(back)
	var face := MeshInstance3D.new()
	face.mesh = _card_plane_mesh
	if not _face_mats.has(key):
		var tex := art.texture(key)
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = CARD_TINT
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.9
		m.metallic_specular = 0.25
		if CARD_GLOW > 0.0:
			m.emission_enabled = true
			m.emission = Color(1, 1, 1)
			m.emission_texture = tex
			m.emission_energy_multiplier = CARD_GLOW
		_face_mats[key] = m
	face.material_override = _face_mats[key]
	face.position = Vector3(0, 0.0035, 0)
	visual.add_child(face)
	# Имя, стоимость и мод запечены в текстуре карты (таро-оформление).
	return {"key": key, "node": body, "visual": visual, "col": col, "tw": null}
# ---------- Карты на столе ----------
func _hand_slot(i: int, n: int) -> Vector3:
	# 1–6 карт аккуратной дугой. Зазор между соседними ≥ 1.8 см даже с наклоном,
	# а ряд не задевает колоду (справа) и колокол (слева).
	var spacing := 0.213 if n <= 4 else (0.206 if n == 5 else 0.200)
	var x := (i - (n - 1) / 2.0) * spacing
	return Vector3(x, 1.005, HAND_Z + FAN_Z_BOW * pow(x / 0.50, 2.0))
func _kill_tween(entry: Dictionary) -> void:
	if entry["tw"] != null:
		var old: Tween = entry["tw"]
		if old.is_valid():
			old.kill()
		entry["tw"] = null
# Раскладывает карты на столе дугой; руки в покое разъезжаются под ширину ряда.
# Карту, которую прямо сейчас несёт рука, не двигаем — её донесёт рука.
# Порядок важен: при расширении ряда сначала разъезжаются руки (карты ждут),
# при сужении — сначала едут карты, руки подтягиваются следом. Так пальцы
# никогда не оказываются на пути скользящей карты.
func layout_hand() -> void:
	var n := hand.size()
	var span := 0.0
	for i in n:
		var e: Dictionary = hand[i]
		var node: Node3D = e["node"]
		if not is_instance_valid(node):
			continue
		var target := _hand_slot(i, n)
		span = maxf(span, absf(target.x))
	var spread := maxf(0.40, span + Hands.HAND_SPREAD_GAP)
	var widening := spread > Hands.get_table_spread() + 0.01
	var tw_delay := 0.35 if widening else 0.0
	if widening:
		Hands.set_table_spread(spread)
	else:
		# сужаем руки после переезда карт
		if _spread_tw != null and _spread_tw.is_valid():
			_spread_tw.kill()
		_spread_tw = create_tween()
		_spread_tw.tween_interval(0.4)
		_spread_tw.tween_callback(func() -> void: Hands.set_table_spread(spread))
	for i in n:
		var e: Dictionary = hand[i]
		var node: Node3D = e["node"]
		if not is_instance_valid(node):
			continue
		if not bool(node.get_meta("ready", true)):
			continue
		var target := _hand_slot(i, n)
		var rot_y := -target.x * FAN_TILT
		_kill_tween(e)
		var tw := create_tween()
		e["tw"] = tw
		if tw_delay > 0.0:
			tw.tween_interval(tw_delay)
		tw.set_parallel(true)
		tw.tween_property(node, "position", target, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(node, "rotation_degrees:y", rot_y, 0.25)
func _process(delta: float) -> void:
	var k := 1.0 - exp(-delta * 14.0)
	for e in hand:
		var visual: Node3D = e["visual"]
		if not is_instance_valid(visual):
			continue
		var is_hov: bool = (e["node"] == hovered)
		# Наведение: карта мягко приподнимается, чуть наклоняется к игроку и растёт
		var ty := HOVER_LIFT if is_hov else 0.0
		var trx := HOVER_TILT if is_hov else 0.0
		var tsc := HOVER_SCALE if is_hov else 1.0
		visual.position.y = lerpf(visual.position.y, ty, k)
		visual.rotation_degrees.x = lerpf(visual.rotation_degrees.x, trx, k)
		var s := lerpf(visual.scale.x, tsc, k)
		visual.scale = Vector3(s, s, s)
	for e in rewards:
		var visual: Node3D = e["visual"]
		if not is_instance_valid(visual):
			continue
		var is_hov: bool = (e["node"] == hovered)
		var ty := 0.06 if is_hov else 0.0
		var trx := HOVER_TILT if is_hov else 0.0
		visual.position.y = lerpf(visual.position.y, ty, k)
		visual.rotation_degrees.x = lerpf(visual.rotation_degrees.x, trx, k)
