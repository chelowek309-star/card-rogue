extends Node
# Кино-слой: «взгляд живого человека».
# Размытие к краям кадра, мягкая виньетка, чуть цвета на краях,
# открывание глаз при старте, мерцание свечей, тени, настройка окружения.
# Подключается как Autoload, остальной код менять не нужно.
#
# Клавиши:
#   F1 - включить/выключить эффект экрана (сравнить «до и после»)
#   F3 / F4 - темнее / ярче

const POST_LAYER := -10          # слой эффекта (интерфейс рисуется поверх)
const DIR_LIGHT_SCALE := 0.10    # общий «ровный» свет почти убран
const ROOM_LIGHT_SCALE := 0.45   # теплые свечи комнаты (подсвечники в углах)
const COLD_LIGHT_SCALE := 0.85   # холодный свет за спиной противника
const MAX_SHADOW_LIGHTS := 4     # у скольких ламп включать тени
const FLICKER_AMOUNT := 0.08     # сила мерцания свечей
const EYE_OPEN_TIME := 2.2       # сколько секунд «открываются глаза»
const SHADOW_ATLAS := 2048       # размер карты теней (хватает на свечу + 3 лампы)
const CANDLE_FALLOFF := 1.6      # чем больше, тем быстрее гаснет свет свечи с расстоянием
const AMBIENT_ENERGY := 0.15     # общая подсветка комнаты (0 = полная темнота в тенях)

const POST_SHADER := preload("res://core/cinema_post.gdshader")

var _canvas: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _own_env: WorldEnvironment

var _enabled := true
var _exposure := 1.0
var _time := 0.0
var _lid_done := false
var _dirty := true
var _scene_id := 0
var _flickers: Array = []
var _noise := FastNoiseLite.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	_setup_shadows()
	_build_post()
	_apply()
	_mat.set_shader_parameter("lid", 0.0)
	get_tree().node_added.connect(_on_node_added)
	print("Кино-слой: F1 вкл/выкл, F3/F4 яркость")


func _on_node_added(node: Node) -> void:
	if node is Light3D or node is WorldEnvironment:
		if not node.has_meta("cin_done"):
			_dirty = true


func rescan() -> void:
	_dirty = true


# ---------- Качество теней ----------
func _setup_shadows() -> void:
	var vp := get_viewport()
	vp.positional_shadow_atlas_size = SHADOW_ATLAS
	vp.positional_shadow_atlas_16_bits = true
	vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(1, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(2, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	vp.set_positional_shadow_atlas_quadrant_subdiv(3, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)


func _build_post() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = POST_LAYER
	add_child(_canvas)

	_mat = ShaderMaterial.new()
	_mat.shader = POST_SHADER

	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_rect.material = _mat
	_canvas.add_child(_rect)


func _apply() -> void:
	_rect.visible = _enabled
	_mat.set_shader_parameter("exposure", _exposure)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_F1:
			_enabled = not _enabled
			print("Эффект экрана: ", "вкл" if _enabled else "выкл")
		KEY_F3:
			_exposure = maxf(0.4, _exposure - 0.1)
			print("Яркость: ", snappedf(_exposure, 0.1))
		KEY_F4:
			_exposure = minf(2.5, _exposure + 0.1)
			print("Яркость: ", snappedf(_exposure, 0.1))
		_:
			return
	_apply()


func _process(delta: float) -> void:
	_time += delta

	# открывание глаз
	if not _lid_done:
		var t := clampf((_time - 0.5) / EYE_OPEN_TIME, 0.0, 1.0)
		var s := t * t * (3.0 - 2.0 * t)
		_mat.set_shader_parameter("lid", s * 1.3)
		if t >= 1.0:
			_lid_done = true

	var sc := get_tree().current_scene
	if sc != null:
		var sid := sc.get_instance_id()
		if sid != _scene_id:
			_scene_id = sid
			_dirty = true

	if _dirty:
		_dirty = false
		_scan_world()

	_update_flicker()
	if _enabled:
		_mat.set_shader_parameter("flicker", 1.0 + 0.01 * _noise.get_noise_1d(_time * 5.0))


# ---------- Поиск света и окружения (только при старте, рестарте или появлении новых ламп) ----------
func _scan_world() -> void:
	if not is_inside_tree():
		return
	_scan_env()

	var room := get_node_or_null("/root/Room")
	var shadow_count := 0
	for e in _flickers:
		var l = e["light"]
		if is_instance_valid(l) and l.shadow_enabled:
			shadow_count += 1

	var pending_priority: Array = []
	var pending_rest: Array = []
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		var light := n as Light3D
		if light == null or light.has_meta("cin_done"):
			continue
		if light is DirectionalLight3D:
			light.set_meta("cin_done", true)
			light.light_energy *= DIR_LIGHT_SCALE
			light.shadow_enabled = true
			continue
		if light.shadow_enabled and not light.has_meta("cin_no_shadow"):
			pending_priority.append(light)
		else:
			pending_rest.append(light)

	for item in pending_priority + pending_rest:
		var light: Light3D = item
		light.set_meta("cin_done", true)

		# свет, который построила комната, приглушаем
		if room != null and light.get_parent() == room:
			if light.light_color.r >= light.light_color.b:
				light.light_energy *= ROOM_LIGHT_SCALE
			else:
				light.light_energy *= COLD_LIGHT_SCALE

		_tune_light(light)

		if light.has_meta("cin_no_shadow"):
			light.shadow_enabled = false
		elif light.shadow_enabled:
			shadow_count += 1
		elif shadow_count < MAX_SHADOW_LIGHTS:
			light.shadow_enabled = true
			shadow_count += 1

		_flickers.append({
			"light": light,
			"base": light.light_energy,
			"last": light.light_energy,
			"phase": randf() * 100.0,
			"speed": randf_range(0.8, 1.3),
		})


# Настройки теней одной лампы.
# Если на предметах появились полосы или рябь (shadow acne), поднимите shadow_bias до 0.06-0.08.
# Если тень «отлипает» от предмета, опустите до 0.02.
func _tune_light(light: Light3D) -> void:
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.shadow_blur = 1.4
	light.light_size = 0.03
	if light is OmniLight3D:
		var o := light as OmniLight3D
		o.omni_attenuation = CANDLE_FALLOFF
		if o.has_meta("cin_soft_shadow"):
			# Compatibility-рендер не знает dual paraboloid — там кубические тени
			if RenderingServer.get_current_rendering_method() == "gl_compatibility":
				o.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
			else:
				o.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID


func _scan_env() -> void:
	var found := false
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		found = true
		var we := n as WorldEnvironment
		if we == null or we.has_meta("cin_done"):
			continue
		we.set_meta("cin_done", true)
		if we.environment == null:
			we.environment = Environment.new()
		_tune_env(we.environment)
	if found:
		return

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if cam.environment != null:
		if not cam.environment.has_meta("cin_done"):
			cam.environment.set_meta("cin_done", true)
			_tune_env(cam.environment)
		return

	if _own_env != null:
		return
	_own_env = WorldEnvironment.new()
	_own_env.environment = Environment.new()
	_own_env.set_meta("cin_done", true)
	add_child(_own_env)
	_tune_env(_own_env.environment)


func _tune_env(env: Environment) -> void:
	env.background_mode = Environment.BG_COLOR
	# мистическая ночь за окном: глубокий фиолетово-синий, не чёрный
	env.background_color = Color(0.016, 0.011, 0.038)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.27, 0.38)
	env.ambient_light_energy = AMBIENT_ENERGY

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.98

	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.88

	# затенение в щелях и углах, влияет и на прямой свет, поэтому углы действительно темнеют
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 2.6
	env.ssao_light_affect = 0.5

	# лавандовая мистическая дымка + низкий туман у пола
	env.fog_enabled = true
	env.fog_light_color = Color(0.085, 0.062, 0.125)
	env.fog_density = 0.015
	env.fog_height = 0.7
	env.fog_height_density = 0.30
	env.volumetric_fog_enabled = false


# ---------- Мерцание свечей ----------
func _update_flicker() -> void:
	for i in range(_flickers.size() - 1, -1, -1):
		var e: Dictionary = _flickers[i]
		var l = e["light"]
		if not is_instance_valid(l):
			_flickers.remove_at(i)
			continue
		if not l.visible:
			continue
		# если кто-то другой поменял яркость (например, свеча погасла), берём это как новую базу
		if absf(l.light_energy - float(e["last"])) > 0.002:
			e["base"] = l.light_energy
		var base_e: float = float(e["base"])
		if base_e <= 0.0001:
			if float(e["last"]) != 0.0:
				l.light_energy = 0.0
				e["last"] = 0.0
			continue
		var t: float = _time * float(e["speed"]) + float(e["phase"])
		var f: float = 1.0 + FLICKER_AMOUNT * _noise.get_noise_1d(t * 4.0) + 0.03 * sin(t * 13.0)
		var v: float = base_e * f
		l.light_energy = v
		e["last"] = v
