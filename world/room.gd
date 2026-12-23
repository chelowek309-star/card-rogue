extends Node3D
# Комната вокруг стола. Подключается как Autoload "Room".
# Размеры считает сама по тому, что уже стоит в сцене (стол, противник, камера).
# Текстуры берёт из res://textures/room/ (floor_*, wall_*, table_*, rug_*).
# Если текстуры нет, рисует простым цветом.

const TEX_DIR := "res://textures/room/"
const EXTS := ["jpg", "jpeg", "png", "webp"]

const ROOM_HEIGHT := 3.4     # высота потолка, м
const TABLE_HEIGHT := 0.78   # во сколько раз стол выше пола, м
const MARGIN := 2.6          # запас от крайних предметов до стены
const MIN_HALF := 3.4        # минимальная половина размера комнаты
const MAX_HALF := 6.0        # максимальная
const WALL_T := 0.3          # толщина стен

const TILE_FLOOR := 1.6      # сколько метров занимает одно повторение текстуры
const TILE_WALL := 1.8
const TILE_WOOD := 1.2
const TILE_RUG := 1.0

var _table: MeshInstance3D = null
var _table_mat: StandardMaterial3D = null
var _cache := {}
var _check := 0.0
var _cand_iron: StandardMaterial3D = null
var _cand_wax: StandardMaterial3D = null
var _cand_flame_mat: StandardMaterial3D = null
var _cand_base_mesh: CylinderMesh = null
var _cand_stem_mesh: CylinderMesh = null
var _cand_cup_mesh: CylinderMesh = null
var _cand_wax_mesh: CylinderMesh = null
var _cand_flame_mesh: SphereMesh = null


func _ready() -> void:
	await get_tree().create_timer(0.25).timeout
	_build()


func _process(delta: float) -> void:
	# Пока стол жив, ничего не сканируем; при рестарте (R) подхватываем сразу
	if _table_mat == null or is_instance_valid(_table):
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.25
	var info := _measure(get_viewport().get_camera_3d())
	_table = info["table"]
	_apply_table()
	if is_instance_valid(_table):
		_check = 0.0


# ---------- Текстуры и материалы ----------
func _tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = null
	for e in EXTS:
		var p: String = TEX_DIR + key + "." + e
		if ResourceLoader.exists(p):
			t = load(p) as Texture2D
			break
	_cache[key] = t
	return t


func _mat(prefix: String, fallback: Color, tile: float, tint: Color = Color(1, 1, 1)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var c := _tex(prefix + "_color")
	if c != null:
		m.albedo_texture = c
		m.albedo_color = tint
	else:
		m.albedo_color = fallback
	var n := _tex(prefix + "_normal")
	if n != null:
		m.normal_enabled = true
		m.normal_texture = n
	var r := _tex(prefix + "_rough")
	if r != null:
		m.roughness_texture = r
		m.roughness = 1.0
	else:
		m.roughness = 0.9
	var ao := _tex(prefix + "_ao")
	if ao != null:
		m.ao_enabled = true
		m.ao_texture = ao
		m.ao_light_affect = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / tile
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _plain(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


# ---------- Измерение сцены ----------
func _measure(cam: Camera3D) -> Dictionary:
	var box := AABB()
	var has := false
	var table: MeshInstance3D = null
	var table_box := AABB()
	var best := 0.0
	var hands := get_node_or_null("/root/Hands")
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if is_ancestor_of(mi):
			continue
		if hands != null and hands.is_ancestor_of(mi):
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if cam != null and b.get_center().distance_to(cam.global_position) > 9.0:
			continue
		if has:
			box = box.merge(b)
		else:
			box = b
			has = true
		var area: float = b.size.x * b.size.z
		if area > best:
			best = area
			table = mi
			table_box = b
	if cam != null:
		if has:
			box = box.expand(cam.global_position)
		else:
			box = AABB(cam.global_position - Vector3(1, 1, 1), Vector3(2, 2, 2))
			has = true
	if not has:
		box = AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	return {"box": box, "table": table, "table_box": table_box}


# ---------- Построение ----------
func _build() -> void:
	var cam := get_viewport().get_camera_3d()
	var info := _measure(cam)
	var box: AABB = info["box"]
	var table_box: AABB = info["table_box"]
	_table = info["table"]

	var center := box.get_center()
	var hx := clampf(box.size.x * 0.5 + MARGIN, MIN_HALF, MAX_HALF)
	var hz := clampf(box.size.z * 0.5 + MARGIN, MIN_HALF, MAX_HALF)

	var top_y := 0.78
	if _table != null:
		top_y = table_box.end.y
	elif cam != null:
		top_y = cam.global_position.y - 0.45
	var floor_y := minf(top_y - TABLE_HEIGHT, box.position.y)
	var H := ROOM_HEIGHT
	var T := WALL_T

	var m_floor := _mat("floor", Color(0.42, 0.27, 0.15), TILE_FLOOR, Color(1.25, 1.06, 0.84))
	var m_wall := _mat("wall", Color(0.52, 0.40, 0.30), TILE_WALL, Color(1.22, 1.08, 0.94))
	var m_wood := _mat("table", Color(0.38, 0.22, 0.12), TILE_WOOD, Color(1.22, 1.0, 0.80))
	var m_rug := _mat("rug", Color(0.52, 0.14, 0.16), TILE_RUG)
	_table_mat = _mat("table", Color(0.38, 0.22, 0.12), TILE_WOOD, Color(1.18, 1.0, 0.82))

	# пол и потолок
	_box(Vector3(2 * hx + 2 * T, T, 2 * hz + 2 * T),
		Vector3(center.x, floor_y - T * 0.5, center.z), m_floor, false)
	_box(Vector3(2 * hx + 2 * T, T, 2 * hz + 2 * T),
		Vector3(center.x, floor_y + H + T * 0.5, center.z), m_wall, false)

	# стены
	for s in [-1.0, 1.0]:
		_box(Vector3(T, H, 2 * hz + 2 * T),
			Vector3(center.x + s * (hx + T * 0.5), floor_y + H * 0.5, center.z), m_wall, false)
		_box(Vector3(2 * hx, H, T),
			Vector3(center.x, floor_y + H * 0.5, center.z + s * (hz + T * 0.5)), m_wall, false)

	# плинтусы
	for s in [-1.0, 1.0]:
		_box(Vector3(0.05, 0.16, 2 * hz),
			Vector3(center.x + s * (hx - 0.025), floor_y + 0.08, center.z), m_wood, false)
		_box(Vector3(2 * hx, 0.16, 0.05),
			Vector3(center.x, floor_y + 0.08, center.z + s * (hz - 0.025)), m_wood, false)

	# потолочные балки
	var count := maxi(2, int(round(2 * hx / 1.7)))
	for i in count:
		var x := center.x - hx + (i + 0.5) * (2 * hx / count)
		_box(Vector3(0.24, 0.28, 2 * hz), Vector3(x, floor_y + H - 0.14, center.z), m_wood, true)

	# ковёр и ножки стола
	if _table != null:
		var tc := table_box.get_center()
		_box(Vector3(table_box.size.x + 1.0, 0.02, table_box.size.z + 1.0),
			Vector3(tc.x, floor_y + 0.01, tc.z), m_rug, false)

		var leg_h := table_box.position.y - floor_y
		if leg_h > 0.15:
			var ix := maxf(table_box.size.x * 0.5 - 0.2, 0.1)
			var iz := maxf(table_box.size.z * 0.5 - 0.2, 0.1)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_box(Vector3(0.17, leg_h, 0.17),
						Vector3(tc.x + sx * ix, floor_y + leg_h * 0.5, tc.z + sz * iz), m_wood, true)

	# подсвечники в углах
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_candelabra(Vector3(center.x + sx * (hx - 0.5), floor_y, center.z + sz * (hz - 0.5)))

	# холодный свет за спиной противника (дальняя от камеры стена)
	var far := Vector3(0, 0, -1)
	if cam != null:
		far = Vector3(center.x - cam.global_position.x, 0.0, center.z - cam.global_position.z)
	var dir := Vector3(0, 0, signf(far.z) if far.z != 0.0 else -1.0)
	var span := hz
	if absf(far.x) > absf(far.z):
		dir = Vector3(signf(far.x), 0, 0)
		span = hx
	var back := OmniLight3D.new()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		back.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	back.light_color = Color(0.52, 0.42, 1.0)
	back.light_energy = 1.0
	back.omni_range = 5.5
	back.position = center + dir * (span - 0.8) + Vector3(0, (floor_y + 2.0) - center.y, 0)
	back.set_meta("cin_soft_shadow", true)
	add_child(back)

	_apply_table()

	var cin := get_node_or_null("/root/Cinema")
	if cin != null and cin.has_method("rescan"):
		cin.call("rescan")

	print("Комната построена: %.1f x %.1f м, пол y=%.2f, стол: %s" % [
		2 * hx, 2 * hz, floor_y,
		str(_table.name) if _table != null else "не найден"])
	var missing: Array = []
	for key in ["floor_color", "wall_color", "table_color"]:
		if _tex(key) == null:
			missing.append(key)
	if missing.size() > 0:
		print("Нет текстур (рисую цветом): ", ", ".join(missing))


func _apply_table() -> void:
	if _table == null or not is_instance_valid(_table):
		return
	if _tex("table_color") == null:
		return
	_table.material_override = _table_mat


func _box(size: Vector3, pos: Vector3, mat: Material, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _make_cyl(radius: float, height: float) -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	return cm


func _place_shared(mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _init_candelabra_assets() -> void:
	if _cand_iron != null:
		return
	_cand_iron = _plain(Color(0.05, 0.05, 0.06), 0.5, 0.7)
	_cand_wax = _plain(Color(0.70, 0.63, 0.50), 0.8)
	_cand_flame_mat = StandardMaterial3D.new()
	_cand_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cand_flame_mat.albedo_color = Color(1.0, 0.75, 0.35)
	_cand_base_mesh = _make_cyl(0.16, 0.05)
	_cand_stem_mesh = _make_cyl(0.035, 1.25)
	_cand_cup_mesh = _make_cyl(0.1, 0.03)
	_cand_wax_mesh = _make_cyl(0.035, 0.26)
	_cand_flame_mesh = SphereMesh.new()
	_cand_flame_mesh.radius = 0.025
	_cand_flame_mesh.height = 0.075
	_cand_flame_mesh.radial_segments = 8
	_cand_flame_mesh.rings = 4


func _candelabra(base: Vector3) -> void:
	_init_candelabra_assets()

	_place_shared(_cand_base_mesh, base + Vector3(0, 0.025, 0), _cand_iron)
	_place_shared(_cand_stem_mesh, base + Vector3(0, 0.65, 0), _cand_iron)
	_place_shared(_cand_cup_mesh, base + Vector3(0, 1.27, 0), _cand_iron)
	_place_shared(_cand_wax_mesh, base + Vector3(0, 1.415, 0), _cand_wax)
	var flame := _place_shared(_cand_flame_mesh, base + Vector3(0, 1.585, 0), _cand_flame_mat)

	var l := OmniLight3D.new()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	l.light_color = Color(1.0, 0.66, 0.30)
	l.light_energy = 0.9
	l.omni_range = 5.5
	l.position = flame.position + Vector3(0, 0.03, 0)
	l.set_meta("cin_soft_shadow", true)
	add_child(l)
