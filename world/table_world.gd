class_name TableWorld
extends Node3D

const DECK_POS := Vector3(0.35, 1.04, 0.35)
const BELL_POS := Vector3(-0.4, 1.0, 0.3)
const PLAY_POS := Vector3(0, 1.02, 0.1)
const CANDLE_COUNT := 5
const TABLE_TOP := 1.0

var deck_mat: StandardMaterial3D
var deck_top_mat: StandardMaterial3D
var _deck_edge_tex: ImageTexture = null
var _wood_tex: ImageTexture = null
var bell_mat: StandardMaterial3D
var deck_label: Label3D
var enemy_label: Label3D
var main_light: OmniLight3D
var bell_body: StaticBody3D
var opp_root: Node3D
var opp_model: EnemyDavy
var opp_hitbox: StaticBody3D
var _opp_dying := false
var _opp_hide_gen := 0
var candles: Array = []
var main_candle: Dictionary = {}
var lit_count := CANDLE_COUNT
var time := 0.0

var bell_top: Node3D
var clapper: Node3D
var bell_t := 99.0

var _has_cinema := false
var _rng := RandomNumberGenerator.new()
# Общие процедурные ресурсы: живут между перезапусками сцены (R),
# поэтому рестарт строит стол почти мгновенно. Узлы сюда класть нельзя.
static var _unit_sphere: SphereMesh = null
static var _wick_mesh: CylinderMesh = null
static var _saucer_meshes := {}
static var _flame_meshes := {}
static var _wax_normal: NoiseTexture2D = null
static var _wax_mat: StandardMaterial3D = null
static var _holder_mat: StandardMaterial3D = null
static var _flame_outer: StandardMaterial3D = null
static var _flame_core: StandardMaterial3D = null
static var _flame_blue: StandardMaterial3D = null
static var _flare_outer: StandardMaterial3D = null
static var _flare_core: StandardMaterial3D = null
static var _spark_mesh: BoxMesh = null
static var _shimmer_shader: Shader = null
static var _shimmer_mat: ShaderMaterial = null
static var _dust_mesh: QuadMesh = null
static var _smoke_mesh: QuadMesh = null
static var _smoke_curve: Curve = null
static var _smoke_ramp: Gradient = null
static var _lathe_cache := {}


# ---------- Общие помощники ----------

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func add_mesh(mesh: Mesh, color: Color, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


static func glow(mi: MeshInstance3D, color: Color, energy: float) -> void:
	var m: StandardMaterial3D = mi.material_override
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy


# Нормаль отрезка профиля (r, y): вправо от направления обхода.
static func _seg_normal(a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	if d.length() < 0.000001:
		return Vector2.ZERO
	return Vector2(d.y, -d.x).normalized()


# Тело вращения вокруг оси Y. profile - массив Vector2(радиус, высота).
# Обход: снизу вверх по внешней стороне (для замкнутых тел: низ, бок, верх, ось).
# Две одинаковые точки подряд дают жёсткое ребро.
static func lathe(profile: Array, segs: int = 28, wobble: float = 0.0, seed_: float = 0.0) -> ArrayMesh:
	var cache_key := [profile, segs, wobble, seed_]
	if _lathe_cache.has(cache_key):
		return _lathe_cache[cache_key]
	var mesh := _lathe_build(profile, segs, wobble, seed_)
	_lathe_cache[cache_key] = mesh
	return mesh


static func _lathe_build(profile: Array, segs: int, wobble: float, seed_: float) -> ArrayMesh:
	var n := profile.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var v_acc := 0.0
	for i in n:
		var p: Vector2 = profile[i]
		var n_prev := Vector2.ZERO
		var n_next := Vector2.ZERO
		if i > 0:
			var q: Vector2 = profile[i - 1]
			n_prev = _seg_normal(q, p)
			v_acc += (p - q).length()
		if i < n - 1:
			n_next = _seg_normal(p, profile[i + 1])
		var pn := n_prev + n_next
		if pn.length() < 0.0001:
			pn = n_prev if n_prev != Vector2.ZERO else n_next
		if pn == Vector2.ZERO:
			pn = Vector2(1, 0)
		pn = pn.normalized()
		for j in segs + 1:
			var ang := TAU * float(j) / float(segs)
			var w := 1.0
			if wobble > 0.0:
				w += wobble * (sin(ang * 2.0 + seed_) + 0.5 * sin(ang * 5.0 + seed_ * 1.7))
			var r := p.x * w
			var ca := cos(ang)
			var sa := sin(ang)
			verts.append(Vector3(ca * r, p.y, sa * r))
			norms.append(Vector3(ca * pn.x, pn.y, sa * pn.x).normalized())
			uvs.append(Vector2(float(j) / float(segs), v_acc * 8.0))
	for i in n - 1:
		for j in segs:
			var a := i * (segs + 1) + j
			var b := a + 1
			var d := (i + 1) * (segs + 1) + j
			var c := d + 1
			idx.append(a)
			idx.append(c)
			idx.append(d)
			idx.append(a)
			idx.append(b)
			idx.append(c)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# Профиль пламени-капли.
static func flame_profile(fh: float, fr: float) -> Array:
	var p: Array = []
	for k in 15:
		var t := float(k) / 14.0
		var r := fr * sin(PI * pow(t, 0.62))
		p.append(Vector2(maxf(r, 0.0), t * fh))
	return p


func _ready() -> void:
	# Фиксированный seed: геометрия свечей одинакова при каждом старте,
	# и кэш процедурных мешей/материалов срабатывает после рестарта (R).
	_rng.seed = 927141
	_has_cinema = get_node_or_null("/root/Cinema") != null
	_make_materials()
	_build_environment()
	_build_table()
	_build_main_candle()
	_build_hp_candles()
	_build_bell()
	_build_opponent()
	_build_fireflies()
	var hands := get_node_or_null("/root/Hands")
	if hands != null and hands.has_signal("poked"):
		hands.connect("poked", ring_bell)


func _exit_tree() -> void:
	var hands := get_node_or_null("/root/Hands")
	if hands != null and hands.has_signal("poked") and hands.poked.is_connected(ring_bell):
		hands.poked.disconnect(ring_bell)


# ---------- Материалы ----------

func _make_materials() -> void:
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0
		_unit_sphere.height = 2.0
		_unit_sphere.radial_segments = 12
		_unit_sphere.rings = 6
	if _wax_normal == null:
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = 0.04
		nz.seed = 104729
		_wax_normal = NoiseTexture2D.new()
		_wax_normal.width = 128
		_wax_normal.height = 128
		_wax_normal.noise = nz
		_wax_normal.seamless = true
		_wax_normal.as_normal_map = true
		_wax_normal.bump_strength = 2.0
	if _wax_mat == null:
		# Один общий воск на все свечи (тёплый, полуматовый; без subsurf —
		# он требует полноэкранного прохода, а разницу не видно при свете свечей).
		_wax_mat = StandardMaterial3D.new()
		_wax_mat.albedo_color = Color(0.70, 0.63, 0.50)
		_wax_mat.roughness = 0.72
		_wax_mat.metallic_specular = 0.42
		_wax_mat.normal_enabled = true
		_wax_mat.normal_texture = _wax_normal
		_wax_mat.normal_scale = 0.25
		_wax_mat.uv1_scale = Vector3(3, 3, 1)
	if _holder_mat == null:
		_holder_mat = StandardMaterial3D.new()
		_holder_mat.albedo_color = Color(0.5, 0.37, 0.17)
		_holder_mat.metallic = 0.7
		_holder_mat.roughness = 0.42
	if _flame_outer == null:
		_flame_outer = StandardMaterial3D.new()
		_flame_outer.albedo_color = Color(1.0, 0.55, 0.15, 0.5)
		_flame_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flame_outer.emission_enabled = true
		_flame_outer.emission = Color(1.0, 0.5, 0.12)
		_flame_outer.emission_energy_multiplier = 2.4
		_flame_outer.disable_receive_shadows = true

		_flame_core = StandardMaterial3D.new()
		_flame_core.albedo_color = Color(1.0, 0.9, 0.6)
		_flame_core.emission_enabled = true
		_flame_core.emission = Color(1.0, 0.85, 0.45)
		_flame_core.emission_energy_multiplier = 4.5
		_flame_core.disable_receive_shadows = true

		_flame_blue = StandardMaterial3D.new()
		_flame_blue.albedo_color = Color(0.3, 0.45, 1.0, 0.55)
		_flame_blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flame_blue.emission_enabled = true
		_flame_blue.emission = Color(0.25, 0.4, 1.0)
		_flame_blue.emission_energy_multiplier = 1.2
		_flame_blue.disable_receive_shadows = true
	if _flare_outer == null:
		_flare_outer = StandardMaterial3D.new()
		_flare_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flare_outer.albedo_color = Color(0.12, 0.3, 0.9)
		_flare_outer.emission_enabled = true
		_flare_outer.emission = Color(0.25, 0.5, 1.0)
		_flare_outer.emission_energy_multiplier = 3.0
		_flare_outer.disable_receive_shadows = true

		_flare_core = StandardMaterial3D.new()
		_flare_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flare_core.albedo_color = Color(0.65, 0.82, 1.0)
		_flare_core.emission_enabled = true
		_flare_core.emission = Color(0.7, 0.85, 1.0)
		_flare_core.emission_energy_multiplier = 4.0
		_flare_core.disable_receive_shadows = true

		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.0035, 0.0035, 0.0035)
		var scm := StandardMaterial3D.new()
		scm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		scm.albedo_color = Color(0.5, 0.75, 1.0)
		scm.emission_enabled = true
		scm.emission = Color(0.45, 0.7, 1.0)
		scm.emission_energy_multiplier = 3.0
		_spark_mesh.material = scm
	if _shimmer_shader == null:
		_shimmer_shader = load("res://core/heat_shimmer.gdshader")
		_shimmer_mat = ShaderMaterial.new()
		_shimmer_mat.shader = _shimmer_shader
	if _dust_mesh == null:
		var dg := Gradient.new()
		dg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		dg.offsets = PackedFloat32Array([0.0, 1.0])
		var dtex := GradientTexture2D.new()
		dtex.gradient = dg
		dtex.fill = GradientTexture2D.FILL_RADIAL
		dtex.fill_from = Vector2(0.5, 0.5)
		dtex.fill_to = Vector2(0.5, 0.0)
		dtex.width = 32
		dtex.height = 32
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		dm.vertex_color_use_as_albedo = true
		dm.albedo_texture = dtex
		dm.albedo_color = Color(1.0, 0.82, 0.55)
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(0.0075, 0.0075)
		_dust_mesh.material = dm
	if _smoke_mesh == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.vertex_color_use_as_albedo = true
		sm.albedo_texture = tex
		sm.albedo_color = Color(0.75, 0.75, 0.78)
		sm.particles_anim_h_frames = 1
		sm.particles_anim_v_frames = 1
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.size = Vector2(0.03, 0.03)
		_smoke_mesh.material = sm

		_smoke_curve = Curve.new()
		_smoke_curve.max_value = 3.0
		_smoke_curve.add_point(Vector2(0.0, 0.5))
		_smoke_curve.add_point(Vector2(1.0, 2.6))
		_smoke_ramp = Gradient.new()
		_smoke_ramp.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
		_smoke_ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])


# ---------- Мистическая атмосфера ----------
static var _glow_tex: ImageTexture = null


static func glow_texture() -> ImageTexture:
	if _glow_tex != null:
		return _glow_tex
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var r := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var a: float = pow(maxf(0.0, 1.0 - r), 2.4)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


# мягкий аддитивный ореол-билборд (свечение пламени, светлячки)
func _make_glow(parent: Node3D, pos: Vector3, size: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = glow_texture()
	m.albedo_color = color
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_receive_shadows = true
	m.no_depth_test = false
	mi.mesh = qm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


# светлячки-споры: медленно дрейфуют в воздухе, зеленовато-золотые,
# как магия морских глубин — отсвет Дэйви в комнате
func _build_fireflies() -> void:
	var flies := GPUParticles3D.new()
	flies.name = "Fireflies"
	flies.amount = 46
	flies.lifetime = 18.0
	flies.preprocess = 12.0
	flies.randomness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.9, 1.0, 1.5)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.gravity = Vector3(0, 0.0, 0)
	pm.initial_velocity_min = 0.010
	pm.initial_velocity_max = 0.032
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	pm.color_ramp = fade_tex
	flies.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = glow_texture()
	m.albedo_color = Color(0.72, 1.0, 0.55, 0.9)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_receive_shadows = true
	qm.material = m
	flies.draw_pass_1 = qm
	flies.position = Vector3(0, 1.45, -0.45)
	add_child(flies)


# ---------- Построение ----------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.016, 0.011, 0.038)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.27, 0.38)
	env.ambient_light_energy = 0.15
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.98
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.88
	env.fog_enabled = true
	env.fog_light_color = Color(0.085, 0.062, 0.125)
	env.fog_density = 0.015
	env.fog_height = 0.7
	env.fog_height_density = 0.30
	env.volumetric_fog_enabled = false
	# SSAO включаем сразу (те же параметры, что настраивает Cinema):
	# переключение на первом кадре перекомпилировало шейдеры и тормозило старт.
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.6
	env.ssao_light_affect = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_table() -> void:
	var table_mesh := add_mesh(box(Vector3(2.4, 0.1, 1.6)), Color(0.18, 0.1, 0.06), Vector3(0, 0.95, 0), self)
	var tmat: StandardMaterial3D = table_mesh.material_override
	tmat.albedo_texture = _wood_texture()
	tmat.albedo_color = Color(1, 1, 1)
	tmat.roughness = 0.62
	tmat.uv1_scale = Vector3(2.4, 1.6, 1.0)
	# пылинки, плывущие в тёплом воздухе над столом
	var dust := CPUParticles3D.new()
	dust.position = Vector3(0, 1.12, 0.0)
	dust.emitting = true
	dust.amount = 26
	dust.lifetime = 7.0
	dust.lifetime_randomness = 0.5
	dust.preprocess = 7.0
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 170.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.95
	dust.gravity = Vector3(0, -0.0015, 0)
	dust.initial_velocity_min = 0.006
	dust.initial_velocity_max = 0.02
	dust.scale_amount_min = 0.3
	dust.scale_amount_max = 1.0
	dust.mesh = _dust_mesh
	add_child(dust)
	table_mesh.name = "TableTop"

	var deck_body := StaticBody3D.new()
	deck_body.position = DECK_POS
	deck_body.set_meta("kind", "deck")
	add_child(deck_body)
	var deck_size := Vector3(0.18, 0.08, 0.26)
	var deck_mesh := add_mesh(box(deck_size), Color(0.25, 0.15, 0.1), Vector3.ZERO, deck_body)
	deck_mat = deck_mesh.material_override
	deck_mat.albedo_texture = _deck_edge_texture()
	deck_mat.albedo_color = Color(1, 1, 1)
	deck_mat.emission_enabled = true
	deck_mat.emission = Color(0.4, 0.25, 0.05)
	deck_mat.emission_energy_multiplier = 0.0
	# рубашка верхней карты колоды
	var top := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(deck_size.x, deck_size.z)
	top.mesh = pm
	top.position = Vector3(0, deck_size.y * 0.5 + 0.0007, 0)
	deck_body.add_child(top)
	deck_top_mat = StandardMaterial3D.new()
	deck_top_mat.albedo_texture = CardArt.new().player_back_texture()
	deck_top_mat.albedo_color = Color(1, 1, 1)
	deck_top_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	deck_top_mat.roughness = 0.85
	deck_top_mat.metallic_specular = 0.3
	deck_top_mat.emission_enabled = true
	deck_top_mat.emission = Color(0.4, 0.25, 0.05)
	deck_top_mat.emission_energy_multiplier = 0.0
	top.material_override = deck_top_mat
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = deck_size
	col.shape = shape
	deck_body.add_child(col)

	deck_label = Label3D.new()
	deck_label.font_size = 64
	deck_label.pixel_size = 0.001
	deck_label.outline_size = 0
	deck_label.modulate = Color(0.9, 0.8, 0.6)
	deck_label.rotation_degrees = Vector3(-90, 0, 0)
	deck_label.position = Vector3(0, 0.045, 0)
	deck_body.add_child(deck_label)


func _wood_texture() -> ImageTexture:
	# Тёмное тёплое дерево стола: продольная свиль + сучки.
	if _wood_tex != null:
		return _wood_tex
	var w := 128
	var h := 96
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 340717
	var knots: Array = []
	for k in 3:
		knots.append(Vector2(rng.randf() * w, rng.randf() * h))
	# фаза свили по X предвычисляется один раз на столбец
	var phase := PackedFloat32Array()
	phase.resize(w)
	for x in w:
		phase[x] = sin(x * 0.055) * 2.6 + sin(x * 0.013) * 5.0
	for y in h:
		var yfine := y * 1.7
		var ywave := y * 0.42
		for x in w:
			var wave := sin(ywave + phase[x])
			var fine := sin(yfine + x * 0.21) * 0.5
			var v := 0.5 + 0.5 * wave * 0.65 + fine * 0.12
			var k := 1.0
			for kn in knots:
				var dx := x - (kn as Vector2).x
				if dx > 26.0 or dx < -26.0:
					continue
				var dy := y - (kn as Vector2).y
				if dy > 26.0 or dy < -26.0:
					continue
				k *= 1.0 - 0.35 * exp(-(dx * dx + dy * dy) / 260.0)
			var n := rng.randf_range(0.94, 1.05)
			var m := clampf(v * k * n, 0.0, 1.2)
			img.set_pixel(x, y, Color(0.34 * m + 0.045, 0.20 * m + 0.026, 0.115 * m + 0.014))
	img.generate_mipmaps()
	_wood_tex = ImageTexture.create_from_image(img)
	return _wood_tex


func _deck_edge_texture() -> ImageTexture:
	# Торец колоды игрока: слои кремовых карточных краёв.
	if _deck_edge_tex != null:
		return _deck_edge_tex
	var w := 32
	var h := 64
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42071707
	for y in h:
		var band := 1.0 if (y % 2 == 0) else 0.68
		for x in w:
			var n := rng.randf_range(0.90, 1.06)
			var stain := 0.82 if (y < 3 or y > h - 4) else 1.0
			var k := band * n * stain
			img.set_pixel(x, y, Color(0.86 * k, 0.80 * k, 0.66 * k))
	img.generate_mipmaps()
	_deck_edge_tex = ImageTexture.create_from_image(img)
	return _deck_edge_tex


func _blob(parent: Node3D, pos: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _unit_sphere
	mi.material_override = mat
	mi.position = pos
	mi.scale = radii
	parent.add_child(mi)
	return mi


func _mesh_node(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_smoke(parent: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = false
	p.one_shot = true
	p.amount = 16
	p.lifetime = 3.5
	p.lifetime_randomness = 0.3
	p.explosiveness = 0.0
	p.direction = Vector3.UP
	p.spread = 14.0
	p.gravity = Vector3(0.0, 0.03, 0.0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.09
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	p.scale_amount_curve = _smoke_curve
	p.color_ramp = _smoke_ramp
	p.mesh = _smoke_mesh
	parent.add_child(p)
	return p


# Свеча на блюдце. Возвращает словарь с узлами для анимации.
func _build_candle(x: float, z: float, height: float, radius: float, light_range: float, shadows: bool, big: bool, energy: float) -> Dictionary:
	var seed_ := _rng.randf() * 10.0
	var root := Node3D.new()
	root.position = Vector3(x, TABLE_TOP, z)
	add_child(root)

	# блюдце-подсвечник (общее для свечей одного радиуса)
	var saucer_key := int(round(radius * 10000.0))
	if not _saucer_meshes.has(saucer_key):
		var hr := radius * 1.9
		var saucer: Array = [
			Vector2(0.0, 0.0),
			Vector2(hr * 0.84, 0.0),
			Vector2(hr * 0.94, 0.004),
			Vector2(hr, 0.0085),
			Vector2(hr * 0.96, 0.0105),
			Vector2(hr * 0.88, 0.0075),
			Vector2(hr * 0.82, 0.0055),
			Vector2(0.0, 0.0055),
		]
		_saucer_meshes[saucer_key] = lathe(saucer, 22)
	_mesh_node(root, _saucer_meshes[saucer_key], _holder_mat)

	# воск (общий материал на все свечи)
	var wax := _wax_mat

	var y0 := 0.0055
	var r := radius
	var h := height
	# весь воск (тело + подтёки) под одним корнем — свеча прогорает целиком
	var wax_root := Node3D.new()
	wax_root.position = Vector3(0, y0, 0)
	root.add_child(wax_root)
	var body: Array = [
		Vector2(0.0, 0.0),
		Vector2(r * 1.55, 0.0),
		Vector2(r * 1.5, 0.002),
		Vector2(r * 1.28, 0.005),
		Vector2(r * 1.12, 0.009),
		Vector2(r * 1.03, 0.015),
		Vector2(r * 1.0, h * 0.5),
		Vector2(r * 0.97, h),
		Vector2(r * 0.9, h - 0.002),
		Vector2(r * 0.55, h - 0.007),
		Vector2(r * 0.16, h - 0.009),
		Vector2(0.0, h - 0.009),
	]
	_mesh_node(wax_root, lathe(body, 24, 0.03, seed_), wax, Vector3.ZERO)
	var top_y := y0 + h

	# подтёки
	var drips := 2 + _rng.randi() % 3
	for k in drips:
		var a := _rng.randf() * TAU
		var ln := _rng.randf_range(0.018, minf(0.05, h * 0.6))
		var dr := _rng.randf_range(0.0035, 0.0048)
		var px := cos(a) * r * 0.99
		var pz := sin(a) * r * 0.99
		_blob(wax_root, Vector3(px, top_y - ln * 0.5 - y0, pz), Vector3(dr, ln * 0.5, dr), wax)
		_blob(wax_root, Vector3(px, top_y - ln - y0, pz), Vector3(dr * 1.45, dr * 1.5, dr * 1.45), wax)

	# фитиль (свечение тлеющего фитиля — через energy, без перекомпиляции шейдера)
	var wick_mat := StandardMaterial3D.new()
	wick_mat.albedo_color = Color(0.12, 0.09, 0.06)
	wick_mat.roughness = 1.0
	wick_mat.emission_enabled = true
	wick_mat.emission = Color(1.0, 0.25, 0.05)
	wick_mat.emission_energy_multiplier = 0.0
	if _wick_mesh == null:
		_wick_mesh = CylinderMesh.new()
		_wick_mesh.top_radius = 0.0011
		_wick_mesh.bottom_radius = 0.0014
		_wick_mesh.height = 0.014
		_wick_mesh.radial_segments = 8
	var wick := _mesh_node(root, _wick_mesh, wick_mat, Vector3(0, top_y - 0.002, 0), false)
	wick.rotation.z = 0.12

	# пламя (общие меши для большой и малых свечей)
	var flame := Node3D.new()
	flame.position = Vector3(0, top_y + 0.003, 0)
	root.add_child(flame)
	if not _flame_meshes.has(big):
		var k := 1.2 if big else 1.0
		_flame_meshes[big] = [
			lathe(flame_profile(0.036 * k, 0.0092 * k), 14),
			lathe(flame_profile(0.022 * k, 0.0048 * k), 12),
			lathe(flame_profile(0.012 * k, 0.0042 * k), 10),
		]
	var fms: Array = _flame_meshes[big]
	_mesh_node(flame, fms[0], _flame_outer, Vector3.ZERO, false)
	_mesh_node(flame, fms[1], _flame_core, Vector3(0, 0.002, 0), false)
	_mesh_node(flame, fms[2], _flame_blue, Vector3(0, -0.001, 0), false)

	# синий всплеск при гашении (отдельный узел: per-frame анимация не трогает)
	var flare := Node3D.new()
	flare.position = flame.position
	flare.visible = false
	root.add_child(flare)
	_mesh_node(flare, fms[0], _flare_outer, Vector3.ZERO, false)
	_mesh_node(flare, fms[1], _flare_core, Vector3(0, 0.002, 0), false)

	# синие искры всплеска
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0, top_y + 0.012, 0)
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 12
	sparks.lifetime = 0.55
	sparks.lifetime_randomness = 0.4
	sparks.direction = Vector3.UP
	sparks.spread = 24.0
	sparks.gravity = Vector3(0, -0.3, 0)
	sparks.initial_velocity_min = 0.22
	sparks.initial_velocity_max = 0.5
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	sparks.mesh = _spark_mesh
	root.add_child(sparks)

	# марево над пламенем
	var shim := MeshInstance3D.new()
	var sp_mesh := PlaneMesh.new()
	sp_mesh.size = Vector2(maxf(radius * 4.2, 0.05), 0.075)
	shim.mesh = sp_mesh
	shim.material_override = _shimmer_mat
	shim.position = Vector3(0, top_y + 0.034, 0)
	shim.rotation.x = -PI / 2.0
	shim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shim)

	# свет (мерцанием управляет Cinema, чтобы не было двойного дрожания)
	var light := OmniLight3D.new()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	light.position = Vector3(0, top_y + 0.035, 0)
	light.light_color = Color(1, 0.6, 0.25)
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = shadows
	if not shadows:
		light.set_meta("cin_no_shadow", true)
	root.add_child(light)

	# мягкий тёплый ореол вокруг пламени (billboard, аддитивный)
	_make_glow(root, Vector3(0, top_y + 0.02, 0), maxf(radius * 8.0, 0.11), Color(1.0, 0.62, 0.26, 0.55))

	var smoke := _make_smoke(root, Vector3(0, top_y + 0.01, 0))

	return {
		"root": root, "flame": flame, "light": light, "wick_mat": wick_mat,
		"smoke": smoke, "seed": seed_, "lit": true, "ember": 0.0, "base_energy": energy,
		"wax_root": wax_root, "wick": wick, "flare": flare, "sparks": sparks,
		"top_y": top_y, "y0": y0,
	}


# Гашение свечи: синий всплеск -> прогорание до остатка-огрызка.
func _snuff(c: Dictionary) -> void:
	if not bool(c["lit"]):
		return
	c["lit"] = false
	var root: Node3D = c["root"]
	var f: Node3D = c["flame"]
	var flare: Node3D = c["flare"]
	var l: OmniLight3D = c["light"]
	var wm: StandardMaterial3D = c["wick_mat"]
	var sp: CPUParticles3D = c["smoke"]
	var sparks: CPUParticles3D = c["sparks"]
	var wax_root: Node3D = c["wax_root"]
	var wick: Node3D = c["wick"]
	var y0: float = float(c["y0"])
	var top_y: float = float(c["top_y"])
	var base_energy: float = float(c["base_energy"])
	var stub := 0.22
	var stub_top := y0 + (top_y + 0.003 - y0) * stub

	# 1) синий всплеск
	f.visible = false
	flare.visible = true
	flare.scale = Vector3(1.15, 1.35, 1.15)
	l.light_color = Color(0.35, 0.55, 1.0)
	l.light_energy = base_energy * 2.6
	wm.albedo_color = Color(0.06, 0.1, 0.2)
	wm.emission = Color(0.35, 0.55, 1.0)
	c["ember"] = 1.4
	sparks.restart()
	sparks.emitting = true

	var tw := root.create_tween()
	tw.tween_property(flare, "scale", Vector3(1.55, 1.9, 1.55), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "light_energy", base_energy * 1.15, 0.3)
	# 2) прогорание до остатка
	tw.tween_callback(func() -> void: sp.restart())
	tw.tween_callback(func() -> void: sp.emitting = true)
	tw.tween_property(wax_root, "scale:y", stub, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(flare, "scale", Vector3(0.2, 0.1, 0.2), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(flare, "position:y", stub_top, 0.8)
	tw.parallel().tween_property(f, "position:y", stub_top, 0.8)
	tw.parallel().tween_property(wick, "position:y", y0 + (top_y - 0.002 - y0) * stub, 0.8)
	tw.parallel().tween_property(sp, "position:y", y0 + (top_y + 0.01 - y0) * stub, 0.8)
	tw.parallel().tween_property(l, "position:y", y0 + (top_y + 0.035 - y0) * stub, 0.8)
	tw.parallel().tween_property(l, "light_energy", 0.0, 0.65)
	# 3) гаснущий остаток: тёплый уголёк на чёрном фитиле
	tw.tween_callback(func() -> void: flare.visible = false)
	tw.tween_callback(func() -> void: wm.emission = Color(1.0, 0.25, 0.05))
	tw.tween_callback(func() -> void: wm.albedo_color = Color(0.02, 0.02, 0.02))
	tw.tween_callback(func() -> void: c["ember"] = 0.5)


# Зажигание: воск отрастает, короткая вспышка, тёплое пламя.
func _relight(c: Dictionary) -> void:
	if bool(c["lit"]):
		return
	c["lit"] = true
	var root: Node3D = c["root"]
	var f: Node3D = c["flame"]
	var flare: Node3D = c["flare"]
	var l: OmniLight3D = c["light"]
	var wm: StandardMaterial3D = c["wick_mat"]
	var sp: CPUParticles3D = c["smoke"]
	var wax_root: Node3D = c["wax_root"]
	var wick: Node3D = c["wick"]
	var y0: float = float(c["y0"])
	var top_y: float = float(c["top_y"])
	var base_energy: float = float(c["base_energy"])
	sp.emitting = false
	f.visible = true
	f.scale = Vector3.ONE
	l.light_color = Color(1, 0.6, 0.25)
	l.light_energy = 0.0
	wm.albedo_color = Color(0.12, 0.09, 0.06)
	wm.emission = Color(1.0, 0.25, 0.05)
	wm.emission_energy_multiplier = 0.0
	c["ember"] = 0.0
	# короткая синяя искра зажигания
	flare.position = Vector3(0, y0 + (top_y + 0.003 - y0) * float(wax_root.scale.y), 0)
	flare.visible = true
	flare.scale = Vector3(0.55, 0.7, 0.55)
	var tw := root.create_tween()
	tw.parallel().tween_property(flare, "scale", Vector3(0.08, 0.04, 0.08), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(wax_root, "scale:y", 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(f, "position:y", top_y + 0.003, 0.5)
	tw.parallel().tween_property(wick, "position:y", top_y - 0.002, 0.5)
	tw.parallel().tween_property(sp, "position:y", top_y + 0.01, 0.5)
	tw.parallel().tween_property(l, "position:y", top_y + 0.035, 0.5)
	tw.parallel().tween_property(l, "light_energy", base_energy, 0.55)
	tw.tween_callback(func() -> void: flare.visible = false)


func _build_main_candle() -> void:
	main_candle = _build_candle(-0.4, -0.1, 0.2, 0.03, 6.0, true, true, 1.4)
	main_light = main_candle["light"]


func _build_hp_candles() -> void:
	for i in CANDLE_COUNT:
		var c := _build_candle(-1.0 + i * 0.2, -0.55, 0.12 + _rng.randf() * 0.06, 0.025, 2.5, false, false, 0.6)
		candles.append(c)


# ---------- Колокольчик ----------

func _bell_radius(u: float) -> float:
	var r := 0.013 + 0.046 * pow(1.0 - u, 1.9)
	r += 0.004 * exp(-pow((u - 0.025) / 0.035, 2.0))
	if u > 0.9:
		var k := (u - 0.9) / 0.1
		r *= sqrt(maxf(1.0 - k * k, 0.0))
	return r


func _build_bell() -> void:
	bell_body = StaticBody3D.new()
	bell_body.position = BELL_POS
	bell_body.set_meta("kind", "bell")
	add_child(bell_body)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.17, 0.095, 0.05)
	wood.roughness = 0.55

	bell_mat = StandardMaterial3D.new()
	bell_mat.albedo_color = Color(0.8, 0.6, 0.22)
	bell_mat.metallic = 0.75
	bell_mat.roughness = 0.28
	bell_mat.emission_enabled = true
	bell_mat.emission = Color(0.5, 0.35, 0.1)
	bell_mat.emission_energy_multiplier = 0.6

	# деревянная подставка
	var base: Array = [
		Vector2(0.0, 0.0),
		Vector2(0.070, 0.0),
		Vector2(0.074, 0.003),
		Vector2(0.074, 0.009),
		Vector2(0.066, 0.014),
		Vector2(0.0, 0.014),
	]
	_mesh_node(bell_body, lathe(base, 24), wood)

	# подвижная часть: колокол, ручка, язычок
	bell_top = Node3D.new()
	bell_top.position = Vector3(0, 0.014, 0)
	bell_body.add_child(bell_top)

	var H := 0.072
	var T := 0.0032
	var hin := H - 0.005
	var N := 26
	var shell: Array = []
	for k in N + 1:
		var u := 1.0 - float(k) / float(N)
		shell.append(Vector2(maxf(_bell_radius(u) - T, 0.0), u * hin))
	var p_in := Vector2(maxf(_bell_radius(0.0) - T, 0.0), 0.0)
	var p_out := Vector2(_bell_radius(0.0), 0.0)
	shell.append(p_in)
	shell.append(p_out)
	shell.append(p_out)
	for k in range(1, N + 1):
		var u := float(k) / float(N)
		shell.append(Vector2(_bell_radius(u), u * H))
	_mesh_node(bell_top, lathe(shell, 32), bell_mat)

	# декоративные пояски
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.55, 0.38, 0.15)
	band_mat.metallic = 0.7
	band_mat.roughness = 0.35
	for uy in [0.16, 0.26]:
		var yy: float = uy * H
		var rr := _bell_radius(uy)
		var ring: Array = [
			Vector2(rr - 0.001, yy - 0.002),
			Vector2(rr + 0.0012, yy - 0.0012),
			Vector2(rr + 0.0014, yy),
			Vector2(rr + 0.0012, yy + 0.0012),
			Vector2(rr - 0.001, yy + 0.002),
		]
		_mesh_node(bell_top, lathe(ring, 24), band_mat)

	# деревянная ручка
	var knob: Array = [
		Vector2(0.0, -0.001),
		Vector2(0.011, -0.001),
		Vector2(0.0075, 0.003),
		Vector2(0.006, 0.008),
		Vector2(0.0065, 0.0137),
	]
	var cy := 0.0255
	var R := 0.0135
	for k in 16:
		var th := deg_to_rad(-61.0 + 151.0 * float(k) / 15.0)
		knob.append(Vector2(maxf(R * cos(th), 0.0), cy + R * sin(th)))
	_mesh_node(bell_top, lathe(knob, 18), wood, Vector3(0, H, 0))

	# язычок
	clapper = Node3D.new()
	clapper.position = Vector3(0, hin - 0.003, 0)
	bell_top.add_child(clapper)
	var rod := CylinderMesh.new()
	rod.top_radius = 0.0012
	rod.bottom_radius = 0.0012
	rod.height = 0.05
	rod.radial_segments = 8
	_mesh_node(clapper, rod, _holder_mat, Vector3(0, -0.025, 0), false)
	_blob(clapper, Vector3(0, -0.052, 0), Vector3(0.0065, 0.0065, 0.0065), _holder_mat)

	# зона нажатия по всей высоте колокольчика
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.075
	shape.height = 0.125
	col.shape = shape
	col.position = Vector3(0, 0.0625, 0)
	bell_body.add_child(col)


# Вызывается, когда палец коснулся колокольчика.
func ring_bell() -> void:
	bell_t = 0.0


func _build_opponent() -> void:
	opp_root = Node3D.new()
	add_child(opp_root)
	opp_model = EnemyDavy.new()
	# тяжёлая сборка модели Дэви — за пределы стартового кадра
	opp_root.call_deferred("add_child", opp_model)
	opp_hitbox = StaticBody3D.new()
	opp_hitbox.set_meta("kind", "enemy")
	opp_hitbox.position = Vector3(0, 1.5, -1.28)
	opp_root.add_child(opp_hitbox)
	var cs := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.42
	cap_shape.height = 1.65
	cs.shape = cap_shape
	opp_hitbox.add_child(cs)
	enemy_label = Label3D.new()
	enemy_label.font_size = 64
	enemy_label.pixel_size = 0.0012
	enemy_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	enemy_label.position = Vector3(0, 2.28, -1.28)
	add_child(enemy_label)


# ---------- Управление извне ----------

func set_lit(n: int) -> void:
	lit_count = n
	for i in candles.size():
		var c: Dictionary = candles[i]
		if i < n:
			_relight(c)
		else:
			_snuff(c)


func set_deck_count(n: int) -> void:
	deck_label.text = str(n)


func set_enemy_text(text: String, color: Color) -> void:
	enemy_label.text = text
	enemy_label.modulate = color


func set_enemy_visible(v: bool) -> void:
	if v:
		_opp_dying = false
		_opp_hide_gen += 1
		enemy_label.visible = true
		opp_root.visible = true
		opp_hitbox.collision_layer = 1
		if opp_model != null:
			opp_model.set_card_colliders_enabled(true)
			if opp_model.is_dead():
				opp_model.reset_alive()
	else:
		enemy_label.visible = false
		opp_hitbox.collision_layer = 0
		if opp_model != null:
			opp_model.set_card_colliders_enabled(false)
		if not _opp_dying:
			opp_root.visible = false


func set_main_light(v: bool) -> void:
	main_light.visible = v
	if v:
		_relight(main_candle)
	else:
		_snuff(main_candle)


func set_hover(kind: String) -> void:
	# Подсветка свечением — через энергию: переключение emission_enabled
	# меняло набор шейдеров и добавляло подвисания.
	deck_mat.emission_energy_multiplier = 1.0 if kind == "deck" else 0.0
	deck_top_mat.emission_energy_multiplier = 1.0 if kind == "deck" else 0.0
	bell_mat.emission_energy_multiplier = 1.6 if kind == "bell" else 0.6


func lunge() -> void:
	play_enemy_action("hit")


func recoil(blocked: bool = false, big: bool = false) -> void:
	if opp_model != null:
		opp_model.play_hurt(blocked, big)


func play_enemy_intro() -> void:
	if opp_model != null:
		opp_model.play_intro()


func play_enemy_card(kind: String, data: Dictionary) -> void:
	if opp_model != null:
		opp_model.play_card_intent(kind, data)


func finish_enemy_card_turn() -> void:
	if opp_model != null:
		opp_model.finish_card_turn()


func react_enemy(kind: String) -> void:
	if opp_model != null:
		opp_model.play_reaction(kind)


func set_enemy_player_turn(active: bool) -> void:
	if opp_model != null:
		opp_model.set_player_turn(active)


func play_enemy_windup(kind: String) -> void:
	if opp_model != null:
		opp_model.play_windup(kind)


func play_enemy_action(kind: String) -> void:
	if opp_model != null:
		opp_model.play_action(kind)


func play_enemy_talk(duration: float = 1.35) -> void:
	if opp_model != null:
		opp_model.play_talk(duration)


func play_enemy_victory() -> void:
	if opp_model != null:
		opp_model.play_victory()


func play_enemy_death() -> void:
	if opp_model == null:
		set_enemy_visible(false)
		return
	_opp_dying = true
	_opp_hide_gen += 1
	var gen := _opp_hide_gen
	enemy_label.visible = false
	opp_hitbox.collision_layer = 0
	opp_model.set_card_colliders_enabled(false)
	opp_model.play_death()
	await get_tree().create_timer(0.92).timeout
	if not is_inside_tree() or _opp_hide_gen != gen:
		return
	_opp_dying = false
	opp_root.visible = false


func update_enemy_state(intent_type: String, hp_ratio: float, block: int, status: Dictionary) -> void:
	if opp_model != null:
		opp_model.set_battle_state(intent_type, hp_ratio, block, status)


func set_enemy_look_target(pos: Vector3) -> void:
	if opp_model != null:
		opp_model.set_look_target(pos)


func preview_next_enemy_anim() -> String:
	if opp_model == null:
		return ""
	return opp_model.preview_next()


func _animate_flame(c: Dictionary, delta: float) -> void:
	var s: float = c["seed"]
	if bool(c["lit"]):
		var fl: Node3D = c["flame"]
		var fy := 1.0 + sin(time * 9.0 + s) * 0.05 + sin(time * 23.0 + s * 2.0) * 0.04 + sin(time * 37.0 + s * 3.1) * 0.015
		var fx := 1.0 - (fy - 1.0) * 0.5
		fl.scale = Vector3(fx, fy, fx)
		fl.rotation.z = sin(time * 5.0 + s) * 0.07 + sin(time * 13.0 + s) * 0.03
		fl.rotation.x = sin(time * 4.3 + s * 1.3) * 0.05
	var ember: float = c["ember"]
	if ember > 0.0:
		ember = maxf(0.0, ember - delta * 0.35)
		c["ember"] = ember
		var wm: StandardMaterial3D = c["wick_mat"]
		wm.emission_energy_multiplier = ember * 3.0


func _process(delta: float) -> void:
	time += delta
	_animate_flame(main_candle, delta)
	if not _has_cinema and bool(main_candle["lit"]):
		main_light.light_energy = 1.4 + sin(time * 13.0) * 0.1 + sin(time * 29.0) * 0.06
	for c in candles:
		var cd: Dictionary = c
		_animate_flame(cd, delta)
		if not _has_cinema and bool(cd["lit"]):
			var light: OmniLight3D = cd["light"]
			var s: float = cd["seed"]
			light.light_energy = 0.6 + sin(time * 11.0 + s) * 0.08 + sin(time * 25.0 + s * 1.7) * 0.04

	# колокольчик: проседание и затухающее покачивание (после затухания не трогаем)
	if bell_t < 2.5:
		bell_t += delta
		if bell_t >= 2.5:
			bell_top.position.y = 0.014
			bell_top.rotation.z = 0.0
			clapper.rotation.z = 0.0
		else:
			var env := exp(-bell_t * 3.0)
			var press := 0.0
			if bell_t < 0.14:
				press = sin(bell_t / 0.14 * PI) * 0.006
			var ang := 0.075 * env * sin(bell_t * 26.0)
			bell_top.position.y = 0.014 - press
			bell_top.rotation.z = ang
			clapper.rotation.z = -ang * 3.0 + sin(bell_t * 31.0) * 0.2 * env
