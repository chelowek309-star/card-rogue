class_name PlayerHead
extends Node3D

signal clicked(target: Node)

const YAW_LIMIT := 45.0
const PITCH_UP := 20.0
const PITCH_DOWN := 60.0
const BASE_Y := 1.55
const BASE_Z := 1.3

# Насколько голова следует за наклоном корпуса (1.0 = полностью, как плечи)
const LEAN_FOLLOW := 0.7
# Голова немного опускается, смотрит вниз и кренится, когда корпус тянется
const LEAN_DROP := 0.25
const LEAN_PITCH := 9.0
const LEAN_ROLL := 14.0

var camera: Camera3D
var hovered: Node = null
var mouse_sens := 0.06
var yaw := 0.0
var pitch := -18.0
var target_yaw := 0.0
var target_pitch := -18.0
var shake := 0.0
var time := 0.0
var on_toast: Callable

var _hands: Node = null
var _body := Vector3.ZERO
var _ray_query: PhysicsRayQueryParameters3D


func _ready() -> void:
	position = Vector3(0, BASE_Y, BASE_Z)
	camera = Camera3D.new()
	camera.fov = 70
	camera.near = 0.05
	camera.far = 30.0
	add_child(camera)
	_hands = get_node_or_null("/root/Hands")
	_ray_query = PhysicsRayQueryParameters3D.new()


func get_hovered() -> Node:
	if is_instance_valid(hovered):
		return hovered
	return null


func add_shake(v: float) -> void:
	shake = maxf(shake, v)


func _change_sens(d: float) -> void:
	mouse_sens = clampf(mouse_sens + d, 0.02, 0.2)
	if on_toast.is_valid():
		on_toast.call("Чувствительность: %.2f" % mouse_sens)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			target_yaw = clampf(target_yaw - event.relative.x * mouse_sens, -YAW_LIMIT, YAW_LIMIT)
			target_pitch = clampf(target_pitch - event.relative.y * mouse_sens, -PITCH_DOWN, PITCH_UP)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				clicked.emit(get_hovered())
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
				_change_sens(-0.01)
			elif event.keycode == KEY_EQUAL or event.keycode == KEY_KP_ADD:
				_change_sens(0.01)


func _physics_process(_delta: float) -> void:
	var from := camera.global_position
	_ray_query.from = from
	_ray_query.to = from - camera.global_transform.basis.z * 5.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if hit.has("collider"):
		hovered = hit["collider"]
	else:
		hovered = null


# Наклон корпуса берём у рук: когда рука тянется далеко, тело идёт вперёд,
# и голова едет вместе с ним.
func _body_lean() -> Vector3:
	if _hands != null and is_instance_valid(_hands):
		var v = _hands.get("_lean")
		if v is Vector3:
			return v
	return Vector3.ZERO


func _process(delta: float) -> void:
	time += delta
	shake = move_toward(shake, 0.0, delta * 2.5)
	var sm := 1.0 - exp(-delta * 10.0)
	yaw = lerpf(yaw, target_yaw, sm)
	pitch = lerpf(pitch, target_pitch, sm)

	# тяжёлая голова: догоняет корпус с небольшим запаздыванием
	_body = _body.lerp(_body_lean(), 1.0 - exp(-delta * 6.0))
	var lean_len := Vector2(_body.x, _body.z).length()

	var breath := sin(time * 1.5) * 0.0025
	var sway := sin(time * 0.37) * 0.004
	position = Vector3(
		_body.x * LEAN_FOLLOW + sway,
		BASE_Y + breath - lean_len * LEAN_DROP,
		BASE_Z + _body.z * LEAN_FOLLOW)

	var off := Vector3.ZERO
	if shake > 0.001:
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake
	rotation_degrees = Vector3(
		pitch - lean_len * LEAN_PITCH + sin(time * 1.5) * 0.12,
		yaw,
		-_body.x * LEAN_ROLL) + off
