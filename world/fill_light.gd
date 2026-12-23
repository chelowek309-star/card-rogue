extends Node
# Невидимый мягкий свет у глаз игрока: подсвечивает руки, карты и колоду.
# Источника в комнате у него нет, он просто «отсвет свечей на лице».

const FILL_COLOR := Color(1.0, 0.86, 0.68)  # тёплый, как свечи
const FILL_ENERGY := 0.95                     # ярче → больше, темнее → меньше
const FILL_RANGE := 2.1                      # как далеко достаёт (метры)
const FILL_OFFSET := Vector3(0.0, 0.14, -0.30) # относительно камеры: чуть выше и вперёд
const FILL_ATTEN := 1.4                      # мягкость спада
const FLICKER := 0.03                        # дрожание, 0 = ровный свет

var _light: OmniLight3D
var _t := 0.0

func _ready() -> void:
	_create_light()


func _create_light() -> void:
	_light = OmniLight3D.new()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.name = "CardFillLight"
	_light.shadow_enabled = false
	_light.light_specular = 0.15
	_light.light_color = FILL_COLOR
	_light.omni_range = FILL_RANGE
	_light.omni_attenuation = FILL_ATTEN
	_light.light_energy = FILL_ENERGY
	# Помечаем до добавления в сцену, чтобы кино-слой не трогал этот свет
	_light.set_meta("cin_done", true)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not is_instance_valid(_light):
		_create_light()
	if _light.get_parent() != cam:
		if _light.get_parent() != null:
			_light.get_parent().remove_child(_light)
		cam.add_child(_light)
		_light.position = FILL_OFFSET
	_t += delta
	var f := 1.0 + FLICKER * sin(_t * 2.3) + FLICKER * 0.6 * sin(_t * 5.7 + 1.0)
	_light.light_energy = FILL_ENERGY * f
