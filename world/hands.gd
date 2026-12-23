extends Node3D
# Руки и тело игрока (Autoload "Hands").
#
# Клавиши:
#   H - спрятать/показать руки
#   J - проверка анимации: рука берёт тестовую карту, переносит её и нажимает на точку
#
# Для остальных скриптов:
#   await Hands.carry(card, to_pos, to_rot, side, pause)
#       рука берёт card со стола (щипком), несёт к to_pos (мировые координаты)
#       по дуге над картами, держит pause секунд над местом, потом кладёт.
#       to_rot - углы Эйлера в радианах (Vector3.INF = не менять поворот).
#       side: 1.0 правая рука, -1.0 левая (лучше ближнюю к карте).
#   Hands.set_table_spread(x)
#       руки в покое разъезжаются до ±x, чтобы не лежать на картах.
#   await Hands.poke(pos, side)
#       рука нажимает на точку pos. В момент касания срабатывает сигнал poked.
signal poked
signal carry_started(card)
const TEX_DIR := "res://textures/room/"
const EXTS := ["jpg", "jpeg", "png", "webp"]
const HAND_FWD := 0.46        # как далеко от камеры вперёд лежат запястья, м
const HAND_SIDE := 0.27       # расстояние от центра до каждой руки в стороны, м
const HAND_SPREAD_MIN := 0.40 # минимальный разлёт рук, когда на столе есть карты, м
const HAND_SPREAD_GAP := 0.23 # запас от крайней карты до руки, м
const SHOULDER_SIDE := 0.20   # ширина плеч (от центра до плеча), м
const SHOULDER_BACK := 0.10   # плечи позади камеры, м
const REST_Y := 0.042         # высота запястья над столом: кисть лежит с естественным сводом, м
const HOVER := 0.08           # на какую высоту рука поднимается перед касанием, м
const POKE_BACK := 0.12       # расстояние от запястья до кончика пальца при нажатии, м
const MAX_LEAN := 0.40        # насколько корпус может наклониться вперёд, м
const MAX_TRIES := 8          # сколько раз пробовать найти стол
# Хват карты (координаты в системе кисти: пальцы смотрят в -Z, спина кисти вверх)
const GRIP_Y := 0.008         # высота карты над запястьем: больше = карта выше пальцев
const GRIP_EDGE := 0.07       # где ближний край карты (м от запястья): больше = карта глубже в пальцах
const CARD_HALF := 0.125      # половина длины карты
const CARD_STEP := 0.006      # зазор между картами в стопке
const GRIP_Z := GRIP_EDGE + CARD_HALF
const JOIN_TIME := 0.22       # за сколько карта «въезжает» в пальцы
const HOLD_PAUSE := 0.55      # сколько рука держит карту над местом, перед тем как положить
const SHOW_LIFT := 0.45       # на сколько рука приподнимает карту, пока «показывает» её
const ARC_OVER_CARDS := 0.06  # подъём руки над картами при переносе, м
# Рука с картами
const HOLD_SIDE := 0.50       # на каком расстоянии от центра рука держит карты, м
const HOLD_UP := 0.10         # высота запястья над столом, когда рука держит карты, м
const HOLD_LIFT := 0.72       # подъём кисти к лицу, рад (держим запястье в естественных ~40°)
const HOLD_YAW_HAND := 0.25   # поворот кисти внутрь при удержании
const HOLD_FAN := 0.30        # разворот карт веером, рад
# Позы пальцев: углы суставов (минус = сгиб вниз, плюс = вверх)
const POSE_OPEN := [[0.06, 0.02, -0.02], [0.06, 0.02, -0.02], [0.04, 0.0, -0.03], [0.02, -0.02, -0.04]]
const POSE_GRIP := [[-0.20, -0.14, -0.07], [-0.18, -0.13, -0.06], [-0.45, -0.80, -0.60], [-0.52, -0.85, -0.65]]
const THUMB_OPEN := [0.70, 0.22]
const THUMB_GRIP := [0.40, -0.14]
const TAP_WEIGHTS := [0.32, 0.22, 0.12]
const IK_POLES := [0.7, 0.35, 0.0, -0.4, -0.9]
var _cam_id := 0
var _check := 0.0
var _time := 0.0
var _tries := 0
var _retry := false
var _gen := 0
var _ticket_next := 0
var _ticket_serving := 0
var _spread := HAND_SIDE
var _spread_goal := HAND_SIDE
var _arms: Array = []
var _lean := Vector3.ZERO
var _torso: MeshInstance3D = null
var _torso_base := Vector3.ZERO
var _base := Vector3.ZERO
var _f := Vector3(0, 0, -1)
var _right := Vector3.RIGHT
var _top_y := 0.78
var _sh_y := 1.0
var _fwd := HAND_FWD
var _U := 0.34
var _F := 0.31
var _skin: StandardMaterial3D
var _nail: StandardMaterial3D
var _cloth: StandardMaterial3D
var _sphere: SphereMesh
var _sphere_lo: SphereMesh
var _rng := RandomNumberGenerator.new()
func _ready() -> void:
	_rng.randomize()
	_sphere = SphereMesh.new()
	_sphere.radius = 1.0
	_sphere.height = 2.0
	_sphere.radial_segments = 16
	_sphere.rings = 8
	_sphere_lo = SphereMesh.new()
	_sphere_lo.radius = 1.0
	_sphere_lo.height = 2.0
	_sphere_lo.radial_segments = 10
	_sphere_lo.rings = 5
	_make_materials()
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_H:
		visible = not visible
	elif k.keycode == KEY_J:
		_demo()
func _process(delta: float) -> void:
	_time += delta
	# мягкий разлёт рук под ширину ряда карт на столе
	_spread = lerpf(_spread, _spread_goal, 1.0 - exp(-6.0 * delta))
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var id := cam.get_instance_id()
		if id != _cam_id:
			_cam_id = id
			_tries = 0
			_retry = false
			_check = 0.0
			_rebuild(cam)
		elif _retry:
			_check -= delta
			if _check <= 0.0:
				_check = 0.5
				_retry = false
				_rebuild(cam)
	_pose(delta)
# ======================================================================
# Материалы
# ======================================================================
func _load_tex(key: String) -> Texture2D:
	for e in EXTS:
		var p: String = TEX_DIR + key + "." + e
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null
func _noise_normal(freq: float, strength: float) -> NoiseTexture2D:
	var key := ["hands_nn", freq, strength]
	if _res_cache.has(key):
		return _res_cache[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = 771133
	var t := NoiseTexture2D.new()
	t.width = 128
	t.height = 128
	t.noise = n
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = strength
	_res_cache[key] = t
	return t


# Кэш процедурных ресурсов между перезапусками сцены (R).
static var _res_cache := {}


func _make_materials() -> void:
	_skin = StandardMaterial3D.new()
	_skin.albedo_color = Color(0.545, 0.405, 0.335)
	_skin.roughness = 0.72
	_skin.normal_enabled = true
	_skin.normal_texture = _noise_normal(0.10, 3.0)
	_skin.normal_scale = 0.35
	_skin.uv1_scale = Vector3(2, 1, 1)
	_nail = StandardMaterial3D.new()
	_nail.albedo_color = Color(0.72, 0.56, 0.52)
	_nail.roughness = 0.30
	_cloth = StandardMaterial3D.new()
	_cloth.albedo_color = Color(0.075, 0.062, 0.058)
	_cloth.roughness = 1.0
	_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tex := _load_tex("cloth_color")
	if tex != null:
		_cloth.albedo_texture = tex
		_cloth.albedo_color = Color(0.5, 0.46, 0.46)
		_cloth.uv1_scale = Vector3(3, 2, 1)
	else:
		_cloth.normal_enabled = true
		_cloth.normal_texture = _noise_normal(0.035, 4.0)
		_cloth.normal_scale = 0.6
		_cloth.uv1_scale = Vector3(3, 2, 1)
# ======================================================================
# Поиск стола
# ======================================================================
func _find_table(cam: Camera3D) -> Dictionary:
	var room := get_node_or_null("/root/Room")
	var best := 0.0
	var found := {}
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if is_ancestor_of(mi):
			continue
		if room != null and room.is_ancestor_of(mi):
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.get_center().distance_to(cam.global_position) > 6.0:
			continue
		var area: float = b.size.x * b.size.z
		if area > best:
			best = area
			found = {"box": b}
	return found
# Расстояние от точки по горизонтали до ближнего края стола (-1, если луч мимо).
func _edge_dist(origin: Vector3, dir: Vector3, box: AABB) -> float:
	var tmin := 0.0
	var tmax := 100.0
	for axis in [0, 2]:
		var ax: int = axis
		var o: float = origin[ax]
		var d: float = dir[ax]
		var lo: float = box.position[ax]
		var hi: float = box.end[ax]
		if absf(d) < 0.0001:
			if o < lo or o > hi:
				return -1.0
		else:
			var t1 := (lo - o) / d
			var t2 := (hi - o) / d
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmin > tmax:
		return -1.0
	return tmin
# ======================================================================
# Построение
# ======================================================================
# Руки разъезжаются в стороны под ширину ряда карт (set_table_spread).
func set_table_spread(spread: float) -> void:
	_spread_goal = maxf(spread, HAND_SIDE)


func get_table_spread() -> float:
	return _spread_goal


func _shoulder(side: float) -> Vector3:
	return Vector3(_base.x, _sh_y, _base.z) - _f * SHOULDER_BACK + _right * side * SHOULDER_SIDE
func _rest_wrist(side: float) -> Vector3:
	return _base + _f * _fwd + _right * side * maxf(_spread, HAND_SIDE) + Vector3(0, REST_Y, 0)
# Где запястье, когда рука держит карты перед собой.
func _hold_wrist(side: float) -> Vector3:
	return _base + _f * _fwd + _right * side * HOLD_SIDE + Vector3(0, HOLD_UP, 0)
func _rebuild(cam: Camera3D) -> void:
	for c in get_children():
		c.queue_free()
	_arms.clear()
	_torso = null
	_gen += 1
	_ticket_next = 0
	_ticket_serving = 0
	_lean = Vector3.ZERO
	var cp := cam.global_position
	var info := _find_table(cam)
	var top_y := cp.y - 0.5
	var f := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z)
	var edge := 0.3
	if not info.is_empty():
		var tb: AABB = info["box"]
		top_y = tb.end.y
		var dir_t := tb.get_center() - cp
		dir_t.y = 0.0
		if dir_t.length() > 0.2:
			f = dir_t
	elif _tries < MAX_TRIES:
		_tries += 1
		_retry = true
	if f.length() < 0.01:
		f = Vector3(0, 0, -1)
	f = f.normalized()
	if not info.is_empty():
		var e := _edge_dist(cp, f, info["box"])
		if e >= 0.0:
			edge = e
	_f = f
	_right = f.cross(Vector3.UP).normalized()
	_base = Vector3(cp.x, top_y, cp.z)
	_top_y = top_y
	_sh_y = maxf(cp.y - 0.2, top_y + 0.15)
	_fwd = maxf(HAND_FWD, edge + 0.07)
	# длина руки подбирается под расстояние от плеча до запястья в покое
	var reach := _shoulder(1.0).distance_to(_rest_wrist(1.0))
	var total := clampf(reach * 1.12, 0.5, 0.9)
	_U = total * 0.52
	_F = total * 0.48
	for side in [-1.0, 1.0]:
		_arms.append(_build_arm(side))
	_build_torso()
	print("Руки построены: стол y=%.2f, край в %.2f м, рука %.2f м (H - спрятать, J - проверка)" % [top_y, edge, total])
func _build_torso() -> void:
	var center := Vector3(_base.x, _sh_y - 0.26, _base.z) - _f * 0.20
	var mi := _blob(self, center, Vector3(0.205, 0.30, 0.115), _cloth, false)
	mi.basis = Basis(_right, Vector3.UP, -_f)
	mi.scale = Vector3(0.205, 0.30, 0.115)
	_torso = mi
	_torso_base = center
	# плечи-дельты: руки выходят из округлых плеч, а не из пустоты
	for sd in [-1.0, 1.0]:
		var dp: Vector3 = center + _right * sd * 0.19 + Vector3(0, 0.17, 0) + _f * 0.025
		var d := _blob(self, dp, Vector3(0.082, 0.078, 0.082), _cloth, false)
		d.basis = Basis(_right, Vector3.UP, -_f)
		d.scale = Vector3(0.082, 0.078, 0.082)
	# грудная клетка: слегка выпуклая спереди
	var ch := _blob(self, center + _f * 0.075 + Vector3(0, 0.06, 0), Vector3(0.165, 0.16, 0.07), _cloth, false)
	ch.basis = Basis(_right, Vector3.UP, -_f)
	ch.scale = Vector3(0.165, 0.16, 0.07)
func _build_arm(side: float) -> Dictionary:
	var a := {
		"side": side,
		"sh0": _shoulder(side),
		"rest": _rest_wrist(side),
		"pos": _rest_wrist(side),
		"mid": 0,
		"touch": 0.0,
		"touch_goal": 0.0,
		"grip": 0.0,
		"grip_goal": 0.0,
		"open": 0.0,
		"open_goal": 0.0,
		"shw": 0.0,
		"show_goal": 0.0,
		"busy": false,
		"carry": null,
		"ck": 0,
		"cj": 1.0,
		"cfin": 0.0,
		"csc": Vector3.ONE,
		"cstart": Vector3.ZERO,
		"cq0": Quaternion.IDENTITY,
		"cq1": Quaternion.IDENTITY,
		"cpos": Vector3.ZERO,
		"crot_ok": false,
		"held": [],
		"hw": 0.0,
		"hold_on": false,
		"tap_start": -1.0,
		"tap_next": _time + _rng.randf_range(3.0, 8.0),
		"fingers": [],
	}
	# плечо: от плеча до локтя (рукав со складками), с уплощением сверху-снизу
	var up_mesh := _lathe(_prof(0.0, _U, 0.062, 0.049, true, true, 0.004, 10), 20, 0.05, 55.0, side * 3.0)
	a["upper"] = _add_mesh(self, up_mesh, _cloth, true, 0.88)
	# предплечье: начало в локте, ось смотрит на запястье; мякоть предплечья снизу
	var fore := Node3D.new()
	add_child(fore)
	a["fore"] = fore
	var sleeve := _lathe(_prof(0.0, _F * 0.60, 0.052, 0.0425, true, false, 0.0, 10), 20, 0.05, 60.0, side * 5.0)
	_add_mesh(fore, sleeve, _cloth, true, 0.92)
	# манжета: чуть шире рукава коротким кольцом — рука «входит» в рубашку
	var cuff := _lathe(_prof(_F * 0.585, _F * 0.052, 0.0472, 0.0448, true, true, 0.0, 4), 18)
	_add_mesh(fore, cuff, _cloth, true)
	var skin_arm := _lathe(_prof(_F * 0.32, _F * 0.70, 0.0345, 0.0255, false, true, 0.002, 8), 16)
	_add_mesh(fore, skin_arm, _skin, true)
	# кисть: запястье уже ладони, ладонь с анатомическими объёмами,
	# пальцы смотрят в -Z, спина кисти вверх (+Y)
	var hand := Node3D.new()
	add_child(hand)
	a["hand"] = hand
	# запястье: уплощённый овал (уже ладони)
	_blob(hand, Vector3(0, 0, 0.004), Vector3(0.0235, 0.0185, 0.024), _skin, true)
	# пястная часть: тонкая пластина, расширяющаяся к костяшкам, с лёгким сводом
	var palm := _lathe(_prof(0.010, 0.052, 0.0265, 0.0385, true, true, 0.0035, 6), 18)
	_add_mesh(hand, palm, _skin, true, 0.52)
	# метакарпальная «бобовина» — основание костяшек (арка пястных костей)
	var bean := _blob_lo(hand, Vector3(0, -0.001, -0.071), Vector3(0.0335, 0.0115, 0.0235), _skin, true)
	bean.rotation.x = 0.16
	# возвышение большого пальца (тенар): капля от запястья к указательному
	var thenar := _blob(hand, Vector3(-side * 0.0215, -0.006, -0.038), Vector3(0.0185, 0.0135, 0.036), _skin, true)
	thenar.rotation.y = side * 0.42
	thenar.rotation.x = 0.12
	# возвышение мизинца (гипотенар): валик вдоль наружного края ладони
	var hypo := _blob(hand, Vector3(side * 0.0255, -0.005, -0.046), Vector3(0.0105, 0.0115, 0.031), _skin, true)
	hypo.rotation.y = -side * 0.14
	# костяшки: бугорки на арке (средняя выше всех, мизинец ниже)
	var kn_x := [-0.0295, -0.009, 0.011, 0.0295]
	var kn_z := [-0.083, -0.0895, -0.0855, -0.0765]
	var kn_r := [0.0076, 0.0083, 0.0077, 0.0066]
	for i in 4:
		var kx: float = side * float(kn_x[i])
		var kr: float = float(kn_r[i])
		_blob_lo(hand, Vector3(kx, 0.004, float(kn_z[i])), Vector3(kr, kr * 0.60, kr * 0.88), _skin, true)
	# перепонки между пальцами: маленькие клинья у оснований
	for i in 3:
		var wx: float = side * (float(kn_x[i]) + float(kn_x[i + 1])) * 0.5
		var wz: float = (float(kn_z[i]) + float(kn_z[i + 1])) * 0.5 + 0.006
		var web := _blob_lo(hand, Vector3(wx, -0.0035, wz), Vector3(0.0068, 0.005, 0.010), _skin, true)
		web.rotation.x = 0.35
	var curl := 0.185 + (0.02 if side < 0.0 else 0.0) + _rng.randf_range(-0.015, 0.015)
	var lens := [[0.037, 0.024, 0.019], [0.041, 0.027, 0.020], [0.037, 0.025, 0.019], [0.029, 0.019, 0.016]]
	var radii := [0.0102, 0.0104, 0.0096, 0.0085]
	var zs := [-0.0865, -0.0925, -0.0885, -0.079]
	# лёгкий веер: пальцы почти параллельны, как в расслабленной руке
	var yaws := [0.09, 0.015, -0.05, -0.125]
	for i in 4:
		var x := side * (-0.0295 + i * 0.0197)
		var yaw_f: float = side * float(yaws[i]) + _rng.randf_range(-0.02, 0.02)
		var c := curl * (1.0 + 0.06 * i)
		var fd := _make_finger(hand, Vector3(x, -0.002, zs[i]), yaw_f, lens[i], radii[i], c)
		fd["tap"] = (side > 0.0 and i == 0)
		fd["open"] = POSE_OPEN[i]
		fd["grip"] = POSE_GRIP[i]
		fd["spd"] = [1.18, 1.05, 0.93, 0.82][i]
		a["fingers"].append(fd)
	# большой палец: пучок тенара выводит его вперёд, основание ниже и глубже
	var th := _make_finger(hand, Vector3(-side * 0.0225, -0.006, -0.022), side * 0.68, [0.040, 0.032], 0.0118, 0.30)
	th["tap"] = false
	th["thumb"] = true
	th["spd"] = 1.22
	th["open"] = THUMB_OPEN
	th["grip"] = THUMB_GRIP
	th["yaw_rest"] = side * 0.68
	th["yaw_open"] = side * 0.82
	th["yaw_grip"] = -side * 0.08
	a["fingers"].append(th)
	return a
# Палец: цепочка суставов, каждый вложен в предыдущий, поэтому палец сгибается.
func _make_finger(parent: Node3D, base_pos: Vector3, yaw: float, lens: Array, r0: float, curl: float) -> Dictionary:
	var joints: Array = []
	var rest: Array = []
	var par: Node3D = parent
	var r := r0
	for i in lens.size():
		var l: float = lens[i]
		var r_end := r * (0.88 if i < lens.size() - 1 else 0.84)
		var j := Node3D.new()
		if i == 0:
			j.position = base_pos
			j.rotation = Vector3(-curl * 0.55, yaw, 0.0)
		else:
			j.position = Vector3(0, 0, -float(lens[i - 1]))
			j.rotation = Vector3(-curl * (0.85 + 0.35 * i), 0.0, 0.0)
		par.add_child(j)
		joints.append(j)
		rest.append(j.rotation.x)
		# сегмент: слегка «колбаской» — утолщение в середине, сужение к концу
		var mesh := _lathe(_prof(0.0, l, r, r_end, true, true, r * 0.10, 4), 12)
		_add_mesh(j, mesh, _skin, true, 0.92)
		if i > 0:
			# костяшка межфалангового сустава: бугорок на спинке пальца
			_blob_lo(j, Vector3(0, r * 0.60, -r * 0.16), Vector3(r * 0.90, r * 0.58, r * 0.86), _skin, true)
		if i == lens.size() - 1:
			# подушечка (мякоть ладонной стороны) и ноготь (спинка, чуть утоплен)
			var pad := _blob_lo(j, Vector3(0, -r_end * 0.44, -l * 0.50), Vector3(r_end * 0.82, r_end * 0.62, l * 0.48), _skin, true)
			pad.rotation.x = 0.12
			var nail := _blob_lo(j, Vector3(0, r_end * 0.80, -l * 0.58), Vector3(r_end * 0.58, r_end * 0.15, l * 0.40), _nail, false)
			nail.rotation.x = -0.10
		par = j
		r = r_end
	return {"joints": joints, "rest": rest, "jv": [], "tap": false, "thumb": false, "open": [], "grip": [], "yaw_rest": 0.0, "yaw_open": 0.0, "yaw_grip": 0.0}
# ======================================================================
# Карты в руке
# ======================================================================
# Убирает из руки удалённые карты и возвращает, сколько осталось.
func _clean_held(a: Dictionary) -> int:
	var h: Array = a["held"]
	for i in range(h.size() - 1, -1, -1):
		if not is_instance_valid(h[i]):
			h.remove_at(i)
	return h.size()
func _home(a: Dictionary) -> Vector3:
	if _clean_held(a) > 0:
		return _hold_wrist(float(a["side"]))
	return _rest_wrist(float(a["side"]))
func _arm_holding(card: Node) -> Dictionary:
	for a in _arms:
		var h: Array = a["held"]
		if h.has(card):
			return a
	return {}
# Положение карты, зажатой в пальцах (мировые координаты).
#   hw: 0 - рука опущена, 1 - рука поднята к лицу (карты расходятся веером)
#   k: номер карты в стопке, s: разворот веера (-1..1)
func _pinch_xf(hand_t: Transform3D, hw: float, k: int, s: float, sc: Vector3) -> Transform3D:
	var ry := Basis(Vector3.UP, -HOLD_FAN * s * hw)
	var pivot := Vector3(0.0, GRIP_Y + CARD_STEP * float(k), -GRIP_EDGE)
	var center := pivot + ry * Vector3(0.0, 0.0, -CARD_HALF)
	return Transform3D(hand_t.basis * ry * Basis.from_scale(sc), hand_t * center)
# ======================================================================
# Поза каждый кадр
# ======================================================================
func _pose(delta: float) -> void:
	if _arms.is_empty():
		return
	var breath := sin(_time * 1.5) * 0.0025
	# корпус наклоняется к дальней руке
	var lt := Vector3.ZERO
	for a in _arms:
		var v: Vector3 = a["pos"] - a["sh0"]
		var ex := v.length() - (_U + _F) * 0.92
		if ex > 0.0:
			var vh := Vector3(v.x, 0.0, v.z)
			if vh.length() > 0.01:
				var c := vh.normalized() * minf(ex * 0.9, MAX_LEAN)
				if c.length() > lt.length():
					lt = c
	_lean = _lean.lerp(lt, 1.0 - exp(-5.0 * delta))
	for a in _arms:
		_pose_arm(a, delta, breath)
	if _torso != null and is_instance_valid(_torso):
		_torso.position = _torso_base + _lean * 0.65 + Vector3(0, breath * 1.5, 0)
	# карты в руке закончились (ход кончился): рука возвращается на стол
	for a in _arms:
		if not bool(a["busy"]) and bool(a["hold_on"]) and _clean_held(a) == 0:
			a["hold_on"] = false
			a["mid"] = int(a["mid"]) + 1
			a["busy"] = true
			_return_home(a, int(a["mid"]))
func _pose_arm(a: Dictionary, delta: float, breath: float) -> void:
	var side: float = a["side"]
	var held: Array = a["held"]
	var held_n := _clean_held(a)
	var busy: bool = a["busy"]
	if not busy:
		# рука свободна: пальцы сжаты, если в них карты
		a["grip_goal"] = 1.0 if held_n > 0 else 0.0
		a["open_goal"] = 0.0
		a["show_goal"] = 0.0
		a["touch_goal"] = 0.0
	var hg := 1.0 if (held_n > 0 and not busy) else 0.0
	# Сглаживание экспоненциальное: движения доезжают мягко, без линейной «ступеньки».
	var hw: float = lerpf(float(a["hw"]), hg, 1.0 - exp(-delta * 3.0))
	a["hw"] = hw
	var grip: float = lerpf(float(a["grip"]), float(a["grip_goal"]), 1.0 - exp(-delta * 7.5))
	a["grip"] = grip
	var opn: float = lerpf(float(a["open"]), float(a["open_goal"]), 1.0 - exp(-delta * 5.5))
	a["open"] = opn
	var shw: float = lerpf(float(a["shw"]), float(a["show_goal"]), 1.0 - exp(-delta * 3.2))
	a["shw"] = shw
	var touch: float = lerpf(float(a["touch"]), float(a["touch_goal"]), 1.0 - exp(-delta * 7.0))
	a["touch"] = touch
	var S: Vector3 = a["sh0"] + _lean + Vector3(0, breath, 0)
	var W: Vector3 = a["pos"]
	if not busy:
		# Живое микропокачивание: свободная рука никогда не стоит как вкопанная.
		var sw := 0.0022 * (1.0 - maxf(touch, grip))
		W += Vector3(
			sin(_time * 0.9 + side * 1.7) * 0.6 + sin(_time * 1.7 + side) * 0.4,
			sin(_time * 1.2 + side * 2.3) * 0.5,
			cos(_time * 0.8 + side * 0.9) * 0.5
		) * sw
	var res := _arm_ik(side, S, W)
	var E: Vector3 = res[0]
	var Wc: Vector3 = res[1]
	_place(a["upper"], S, E)
	_place(a["fore"], E, Wc)
	var hd := Vector3(Wc.x - S.x, 0.0, Wc.z - S.z)
	if hd.length() < 0.02:
		hd = _f
	hd = hd.normalized()
	var calm := 1.0 - maxf(touch, grip)
	var yaw_b := Basis(Vector3.UP, side * (0.12 * calm + HOLD_YAW_HAND * hw)) * Basis.looking_at(hd, Vector3.UP)
	# кисть слегка наклонена к столу: пальцы касаются подушечками, костяшки приподняты
	var pitch := (0.13 + clampf((Wc.y - _top_y - REST_Y) * 2.0, 0.0, 0.35)) * (1.0 - grip)
	var lift := HOLD_LIFT * hw + SHOW_LIFT * shw
	# естественный наклон кисти: мизинец чуть ниже, при хвате рука выравнивается
	var roll := side * (-0.11 * calm - 0.02) * (1.0 - 0.6 * grip)
	var hb := yaw_b * Basis(Vector3.RIGHT, lift - pitch) * Basis(Vector3(0, 0, 1), roll)
	var hand: Node3D = a["hand"]
	hand.transform = Transform3D(hb, Wc)
	# пальцы: покой -> раскрытая -> хват; у каждого свой темп (stagger),
	# как в настоящей руке: указательный и большой ведут, мизинец чуть отстаёт.
	var tp := _tap_value(a)
	for fd in a["fingers"]:
		var js: Array = fd["joints"]
		var rs: Array = fd["rest"]
		var op: Array = fd["open"]
		var gp: Array = fd["grip"]
		var is_tap: bool = fd["tap"]
		var spd: float = float(fd.get("spd", 1.0))
		fd["gv"] = lerpf(float(fd.get("gv", 0.0)), grip, 1.0 - exp(-delta * 7.5 * spd))
		fd["ov"] = lerpf(float(fd.get("ov", 0.0)), opn, 1.0 - exp(-delta * 5.5 * spd))
		fd["tv"] = lerpf(float(fd.get("tv", 0.0)), touch, 1.0 - exp(-delta * 7.0 * spd))
		var g := float(fd["gv"])
		var o := float(fd["ov"])
		var tv := float(fd["tv"])
		var jv: Array = fd.get("jv", [])
		if jv.size() != js.size():
			jv.assign(rs)
			fd["jv"] = jv
		# суставы идут каскадом: основное звено ведёт, кончик чуть отстаёт —
		# так палец складывается живой волной, а не жёсткой скобой
		var jspd := [9.5, 7.6, 6.2]
		for k in js.size():
			var jn: Node3D = js[k]
			var x: float = float(rs[k]) * lerpf(1.0, 0.25, tv)
			x = lerpf(x, float(op[k]), o)
			x = lerpf(x, float(gp[k]), g)
			if is_tap and tp > 0.0001 and k < 3:
				x += tp * float(TAP_WEIGHTS[k])
			jv[k] = lerpf(float(jv[k]), x, 1.0 - exp(-delta * jspd[k] * spd))
			jn.rotation.x = float(jv[k])
		if bool(fd["thumb"]):
			var jn0: Node3D = js[0]
			var yw := lerpf(float(fd["yaw_rest"]), float(fd["yaw_open"]), o)
			jn0.rotation.y = lerpf(yw, float(fd["yaw_grip"]), g)
	# карты, которые рука держит в пальцах
	var sm := 1.0 - exp(-delta * 10.0)
	for k in held.size():
		var hc: Node3D = held[k]
		var tgt := 0.0
		if held.size() > 1:
			tgt = -1.0 if k == 0 else 1.0
		var s_cur := lerpf(float(hc.get_meta("hs", tgt)), tgt, sm)
		hc.set_meta("hs", s_cur)
		var xf := _pinch_xf(hand.transform, hw, k, s_cur, hc.scale)
		var j := float(hc.get_meta("j", 1.0))
		if j < 1.0:
			# карта «въезжает» в пальцы
			j = minf(j + delta / JOIN_TIME, 1.0)
			hc.set_meta("j", j)
			var e := _ease(j)
			var jq0: Quaternion = hc.get_meta("jq")
			var jp0: Vector3 = hc.get_meta("jp")
			var jq1 := xf.basis.orthonormalized().get_rotation_quaternion()
			hc.global_transform = Transform3D(Basis(jq0.slerp(jq1, e)) * Basis.from_scale(hc.scale), jp0.lerp(xf.origin, e))
		else:
			hc.global_transform = xf
	# карта, которую рука несёт прямо сейчас
	var card = a["carry"]
	if is_instance_valid(card):
		var cn: Node3D = card
		var csc: Vector3 = a["csc"]
		var cxf := _pinch_xf(hand.transform, hw, int(a["ck"]), 0.0, csc)
		var pos := cxf.origin
		var q := cxf.basis.orthonormalized().get_rotation_quaternion()
		var cj := float(a["cj"])
		if cj < 1.0:
			var e1 := _ease(cj)
			var cq0: Quaternion = a["cq0"]
			var cs: Vector3 = a["cstart"]
			pos = cs.lerp(pos, e1)
			q = cq0.slerp(q, e1)
		var cf := float(a["cfin"])
		if cf > 0.0:
			var e2 := _ease(cf)
			var cp: Vector3 = a["cpos"]
			pos = pos.lerp(cp, e2)
			if bool(a["crot_ok"]):
				var cq1: Quaternion = a["cq1"]
				q = q.slerp(cq1, e2)
		cn.global_transform = Transform3D(Basis(q) * Basis.from_scale(csc), pos)
func _tap_value(a: Dictionary) -> float:
	var held: Array = a["held"]
	if bool(a["busy"]) or float(a["touch"]) > 0.05 or not held.is_empty():
		if float(a["tap_start"]) >= 0.0:
			a["tap_start"] = -1.0
			a["tap_next"] = _time + 4.0
		return 0.0
	if float(a["tap_start"]) < 0.0:
		if _time >= float(a["tap_next"]):
			a["tap_start"] = _time
		return 0.0
	var p: float = (_time - float(a["tap_start"])) / 0.9
	if p >= 1.0:
		a["tap_start"] = -1.0
		a["tap_next"] = _time + _rng.randf_range(6.0, 14.0)
		return 0.0
	return pow(maxf(0.0, sin(p * PI * 3.0)), 2.0) * (1.0 - 0.3 * p)
# ======================================================================
# Кинематика руки
# ======================================================================
func _arm_ik(side: float, S: Vector3, T: Vector3) -> Array:
	var res: Array = []
	for dn in IK_POLES:
		var d: float = dn
		var pole := _right * side - _f * 0.45 + Vector3.DOWN * d
		res = _solve(S, T, _U, _F, pole)
		var e: Vector3 = res[0]
		if e.y >= _top_y + 0.045:
			break
	return res
# Двухзвенная IK: возвращает [локоть, запястье].
func _solve(S: Vector3, T: Vector3, U: float, F: float, pole: Vector3) -> Array:
	var v := T - S
	var dir := Vector3(0, 0, -1)
	if v.length() > 0.0001:
		dir = v.normalized()
	var d := clampf(v.length(), absf(U - F) + 0.01, (U + F) * 0.999)
	var a := (U * U - F * F + d * d) / (2.0 * d)
	var h := sqrt(maxf(U * U - a * a, 0.0))
	var p := pole - dir * pole.dot(dir)
	if p.length() < 0.001:
		p = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	p = p.normalized()
	return [S + dir * a + p * h, S + dir * d]
func _place(n: Node3D, p: Vector3, q: Vector3) -> void:
	var d := q - p
	if d.length() < 0.001:
		return
	var ref := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	n.transform = Transform3D(Basis.looking_at(d, ref), p)
func _ease(t: float) -> float:
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
func _arm_of(side: float) -> Dictionary:
	return _arms[1] if side >= 0.0 else _arms[0]
# Где должно быть запястье, чтобы кисть оказалась "back" метров позади точки p.
func _wrist_for(S0: Vector3, p: Vector3, y_off: float, back: float = GRIP_Z) -> Vector3:
	var d := Vector3(p.x - S0.x, 0.0, p.z - S0.z)
	if d.length() < 0.01:
		d = _f
	d = d.normalized()
	return Vector3(p.x, p.y + y_off, p.z) - d * back
# ======================================================================
# Движения (для остальных скриптов)
# ======================================================================
func _acquire(gen: int) -> bool:
	var ticket := _ticket_next
	_ticket_next += 1
	while ticket != _ticket_serving:
		await get_tree().process_frame
		if gen != _gen:
			return false
	return true
func _release(gen: int) -> void:
	if gen == _gen:
		_ticket_serving += 1
func _move(a: Dictionary, to: Vector3, dur: float, arc: float, mid: int) -> bool:
	var gen := _gen
	var from: Vector3 = a["pos"]
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		if gen != _gen or int(a["mid"]) != mid:
			return false
		t += get_process_delta_time()
		var e := _ease(clampf(t / dur, 0.0, 1.0))
		a["pos"] = from.lerp(to, e) + Vector3.UP * (sin(e * PI) * arc)
	a["pos"] = to
	return true
# Плавно меняет число в словаре руки (join карты, финальная укладка).
func _ramp(a: Dictionary, key: String, to: float, dur: float, mid: int) -> bool:
	var gen := _gen
	var from := float(a[key])
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		if gen != _gen or int(a["mid"]) != mid:
			return false
		t += get_process_delta_time()
		a[key] = lerpf(from, to, _ease(clampf(t / dur, 0.0, 1.0)))
	a[key] = to
	return true
func _wait(a: Dictionary, dur: float, mid: int) -> bool:
	var gen := _gen
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		if gen != _gen or int(a["mid"]) != mid:
			return false
		t += get_process_delta_time()
	return true
# Рука возвращается домой: к картам в пальцах или на стол, если рука пустая.
# Пальцы сначала «дотягиваются» после действия (follow-through), потом расслабляются.
func _return_home(a: Dictionary, mid: int) -> void:
	var held_n := _clean_held(a)
	a["hold_on"] = held_n > 0
	a["touch_goal"] = 0.0
	a["grip_goal"] = 1.0 if held_n > 0 else 0.0
	a["show_goal"] = 0.0
	if held_n == 0:
		a["open_goal"] = 0.7
	var up: Vector3 = Vector3(a["pos"]) + Vector3.UP * 0.05
	if not await _move(a, up, 0.18, 0.0, mid):
		return
	a["open_goal"] = 0.0
	if not await _move(a, _home(a), 0.55, ARC_OVER_CARDS + 0.01, mid):
		return
	a["busy"] = false
func _snap(card, to_pos: Vector3, to_rot: Vector3) -> void:
	if not is_instance_valid(card):
		return
	var n := card as Node3D
	if n == null:
		return
	n.global_position = to_pos
	if to_rot.is_finite():
		n.global_basis = Basis.from_euler(to_rot) * Basis.from_scale(n.scale)
func _start_carry(a: Dictionary, card: Node3D, k: int, to_pos: Vector3, to_rot: Vector3) -> void:
	a["carry"] = card
	a["ck"] = k
	a["csc"] = card.scale
	a["cstart"] = card.global_position
	a["cq0"] = card.global_basis.orthonormalized().get_rotation_quaternion()
	a["cj"] = 0.0
	a["cfin"] = 0.0
	a["cpos"] = to_pos
	a["crot_ok"] = to_rot.is_finite()
	if to_rot.is_finite():
		a["cq1"] = Basis.from_euler(to_rot).get_rotation_quaternion()
func _drop(a: Dictionary, card, to_pos: Vector3, to_rot: Vector3) -> void:
	if not is_instance_valid(a["carry"]) or a["carry"] == card:
		a["carry"] = null
	_snap(card, to_pos, to_rot)
func _is_dead_card(card) -> bool:
	return not is_instance_valid(card) or bool(card.get_meta("dead", false))
func carry(card: Node3D, to_pos: Vector3, to_rot: Vector3 = Vector3.INF, side: float = 1.0, pause: float = HOLD_PAUSE) -> void:
	if _is_dead_card(card):
		return
	var gen := _gen
	if _arms.is_empty():
		_snap(card, to_pos, to_rot)
		await get_tree().process_frame
		return
	if not await _acquire(gen):
		_snap(card, to_pos, to_rot)
		return
	if _is_dead_card(card):
		if is_instance_valid(card):
			var holder := _arm_holding(card)
			if not holder.is_empty():
				(holder["held"] as Array).erase(card)
		_release(gen)
		return
	# если карта уже в чьей-то руке, играет именно эта рука
	var a := _arm_holding(card)
	var from_hand := not a.is_empty()
	if not from_hand:
		a = _arm_of(side)
	a["mid"] = int(a["mid"]) + 1
	var mid: int = a["mid"]
	a["busy"] = true
	a["show_goal"] = 0.0
	var S0: Vector3 = a["sh0"]
	var held: Array = a["held"]
	if from_hand:
		# достаём карту из пальцев, вторая остаётся в руке
		held.erase(card)
		a["open_goal"] = 0.0
		a["grip_goal"] = 1.0
		_start_carry(a, card, held.size(), to_pos, to_rot)
		carry_started.emit(card)
		if not await _ramp(a, "cj", 1.0, 0.18, mid):
			_drop(a, card, to_pos, to_rot)
			_release(gen)
			return
	else:
		# 1. раскрытая рука подходит к карте и опускается
		var g1 := _wrist_for(S0, card.global_position, -GRIP_Y)
		var hover1 := g1 + Vector3.UP * HOVER
		a["open_goal"] = 1.0
		a["grip_goal"] = 0.0
		var d1 := clampf(Vector3(a["pos"]).distance_to(hover1) / 1.6, 0.25, 0.7)
		if not await _move(a, hover1, d1, ARC_OVER_CARDS, mid):
			_snap(card, to_pos, to_rot)
			_release(gen)
			return
		if not await _move(a, g1, 0.18, 0.0, mid):
			_snap(card, to_pos, to_rot)
			_release(gen)
			return
		# 2. большой палец прижимает карту, она въезжает в пальцы
		if _is_dead_card(card):
			_release(gen)
			if gen == _gen and int(a["mid"]) == mid:
				_return_home(a, mid)
			return
		a["open_goal"] = 0.0
		a["grip_goal"] = 1.0
		_start_carry(a, card, held.size(), to_pos, to_rot)
		carry_started.emit(card)
		if not await _ramp(a, "cj", 1.0, JOIN_TIME, mid):
			_drop(a, card, to_pos, to_rot)
			_release(gen)
			return
		if not await _wait(a, 0.06, mid):
			_drop(a, card, to_pos, to_rot)
			_release(gen)
			return
	# 3. несём к месту и держим над ним
	var g2 := _wrist_for(S0, to_pos, -GRIP_Y)
	var up2 := g2 + Vector3.UP * 0.11
	a["show_goal"] = 1.0 if pause > 0.0 else 0.0
	var dur := clampf(Vector3(a["pos"]).distance_to(up2) / 1.3, 0.35, 0.9)
	if not await _move(a, up2, dur, ARC_OVER_CARDS, mid):
		_drop(a, card, to_pos, to_rot)
		_release(gen)
		return
	if pause > 0.0:
		if not await _wait(a, pause, mid):
			_drop(a, card, to_pos, to_rot)
			_release(gen)
			return
	# 4. опускаем и разжимаем пальцы (если в руке осталась вторая карта — приоткрываем слегка)
	a["show_goal"] = 0.0
	if not await _move(a, g2, 0.28, 0.0, mid):
		_drop(a, card, to_pos, to_rot)
		_release(gen)
		return
	var keep_hold := _clean_held(a) > 0
	a["open_goal"] = 0.2 if keep_hold else 0.7
	a["grip_goal"] = 0.6 if keep_hold else 0.0
	# Пальцы начинают разжиматься раньше, чем карта окончательно ложится:
	# укладка выглядит как настоящее отпускание, а не срез кадра.
	if not await _wait(a, 0.05, mid):
		_drop(a, card, to_pos, to_rot)
		_release(gen)
		return
	if not await _ramp(a, "cfin", 1.0, 0.16, mid):
		_drop(a, card, to_pos, to_rot)
		_release(gen)
		return
	_drop(a, card, to_pos, to_rot)
	_release(gen)
	if gen == _gen:
		_return_home(a, mid)
func poke(pos: Vector3, side: float = 1.0) -> void:
	var gen := _gen
	if _arms.is_empty():
		poked.emit()
		await get_tree().process_frame
		return
	if not await _acquire(gen):
		if gen == _gen:
			poked.emit()
		return
	var a := _arm_of(side)
	# если эта рука держит карты, а другая свободна, нажимает свободная
	var other := _arm_of(-side)
	if _clean_held(a) > 0 and _clean_held(other) == 0:
		a = other
	a["mid"] = int(a["mid"]) + 1
	var mid: int = a["mid"]
	a["busy"] = true
	a["open_goal"] = 0.0
	a["show_goal"] = 0.0
	a["grip_goal"] = 1.0 if _clean_held(a) > 0 else 0.0
	var S0: Vector3 = a["sh0"]
	var hit := _wrist_for(S0, pos, 0.03, POKE_BACK)
	var air := hit + Vector3.UP * (HOVER + 0.04)
	var d1 := clampf(Vector3(a["pos"]).distance_to(air) / 1.6, 0.25, 0.7)
	var poked_sent := false
	if await _move(a, air, d1, ARC_OVER_CARDS, mid):
		a["touch_goal"] = 0.6
		if await _move(a, hit, 0.14, 0.0, mid):
			poked_sent = true
			poked.emit()
			# Палец мягко продавливает кнопку и слегка отпускает — нажатие с весом.
			await _move(a, hit + (hit - air).normalized() * 0.004, 0.10, 0.0, mid)
			await _move(a, hit, 0.08, 0.0, mid)
	if gen != _gen:
		return
	if not poked_sent:
		poked.emit()
	_release(gen)
	_return_home(a, mid)
# ======================================================================
# Проверка по клавише J
# ======================================================================
func _demo() -> void:
	if _arms.is_empty():
		print("Руки ещё не построены")
		return
	var gen := _gen
	# Тестовая карта лежит на столе, как обычная: берём её ближней рукой,
	# несём по дуге в зону розыгрыша и нажимаем колокол.
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.17, 0.004, 0.25)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.8, 0.65)
	m.material_override = mat
	get_tree().root.add_child(m)
	var seat := _base + _f * 0.68 + _right * 0.30 + Vector3(0, 0.005, 0)
	var play := _base + _f * 1.20 - _right * 0.05 + Vector3(0, 0.01, 0)
	m.global_position = seat
	print("Проверка: карта со стола -> зона розыгрыша -> колокол")
	await carry(m, play, Vector3.ZERO, 1.0 if seat.x >= 0.0 else -1.0, 0.35)
	if gen == _gen:
		await get_tree().create_timer(0.6).timeout
	if gen == _gen:
		await poke(_base + _f * 1.02 - _right * 0.40, -1.0)
	if gen == _gen:
		await get_tree().create_timer(0.4).timeout
	if is_instance_valid(m):
		m.queue_free()
# ======================================================================
# Геометрия
# ======================================================================
# Профиль тела вращения: список (s, радиус), s растёт вдоль -Z.
func _prof(s0: float, l: float, r0: float, r1: float, cap_a: bool, cap_b: bool, bulge: float = 0.0, n: int = 6) -> Array:
	var p: Array = []
	if cap_a:
		for k in 4:
			var ang := (PI * 0.5) * float(k) / 4.0
			p.append(Vector2(s0 - r0 * cos(ang), r0 * sin(ang)))
	for k in n + 1:
		var t := float(k) / float(n)
		p.append(Vector2(s0 + l * t, lerpf(r0, r1, t) + bulge * sin(t * PI)))
	if cap_b:
		for k in range(1, 5):
			var ang := (PI * 0.5) * float(k) / 4.0
			p.append(Vector2(s0 + l + r1 * sin(ang), r1 * cos(ang)))
	return p
# Сетка вращения вокруг оси -Z, нормали считаются по соседним вершинам.
func _lathe(prof: Array, segs: int, wrinkle: float = 0.0, wfreq: float = 40.0, seed_: float = 0.0) -> ArrayMesh:
	var key := ["lathe", prof, segs, wrinkle, wfreq, seed_]
	if _res_cache.has(key):
		return _res_cache[key]
	var mesh := _lathe_build(prof, segs, wrinkle, wfreq, seed_)
	_res_cache[key] = mesh
	return mesh


func _lathe_build(prof: Array, segs: int, wrinkle: float, wfreq: float, seed_: float) -> ArrayMesh:
	var rings := prof.size()
	var grid: Array = []
	for i in rings:
		var s: float = prof[i].x
		var r0: float = prof[i].y
		var row := PackedVector3Array()
		for j in segs:
			var ang := TAU * float(j) / float(segs)
			var r := r0
			if wrinkle > 0.0:
				r *= 1.0 + wrinkle * (sin(s * wfreq + ang * 3.0 + seed_) + 0.5 * sin(s * wfreq * 0.55 - ang * 2.0 + seed_ * 1.7))
			row.append(Vector3(cos(ang) * r, sin(ang) * r, -s))
		grid.append(row)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in rings:
		var ia := maxi(i - 1, 0)
		var ib := mini(i + 1, rings - 1)
		var sv: float = prof[i].x
		for j in segs + 1:
			var jj := j % segs
			var jn := (jj + 1) % segs
			var jp := (jj - 1 + segs) % segs
			var p: Vector3 = grid[i][jj]
			var ts: Vector3 = grid[ib][jj] - grid[ia][jj]
			var tp: Vector3 = grid[i][jn] - grid[i][jp]
			var n := ts.cross(tp)
			if n.length_squared() < 1e-12:
				n = Vector3(0, 0, 1) if i * 2 < rings else Vector3(0, 0, -1)
			verts.append(p)
			norms.append(n.normalized())
			uvs.append(Vector2(float(j) / float(segs), sv * 10.0))
	var idx := PackedInt32Array()
	for i in rings - 1:
		for j in segs:
			var a0 := i * (segs + 1) + j
			var b0 := (i + 1) * (segs + 1) + j
			var c0 := (i + 1) * (segs + 1) + j + 1
			var d0 := i * (segs + 1) + j + 1
			idx.append(a0)
			idx.append(d0)
			idx.append(c0)
			idx.append(a0)
			idx.append(c0)
			idx.append(b0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, shadow: bool, flat: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if flat != 1.0:
		mi.scale = Vector3(1.0, flat, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
func _blob(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := _add_mesh(parent, _sphere, mat, shadow)
	mi.position = pos
	mi.scale = radii
	return mi
func _blob_lo(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := _add_mesh(parent, _sphere_lo, mat, shadow)
	mi.position = pos
	mi.scale = radii
	return mi
