class_name EnemyDavy
extends Node3D

signal card_slammed(heavy: bool)

const ROOT_SCALE := 1.04
const ENEMY_DECK_SIZE := 12
const ENEMY_HAND_TARGET := 3
const MAX_DISCARD_VISIBLE := 6
const CARD_SIZE := Vector3(0.17, 0.004, 0.25)
const CARD_CW := 64.0
const CARD_CH := 96.0
const CARD_PX_X := CARD_SIZE.x / CARD_CW
const CARD_PX_Z := CARD_SIZE.z / CARD_CH

const ENEMY_DECK_POS := Vector3(0.46, 1.00, -0.44)
const ENEMY_DECK_YAW := -0.24
const ENEMY_DISCARD_POS := Vector3(0.70, 1.00, -0.48)
const ENEMY_DISCARD_YAW := -0.18
const ENEMY_PLAY_POS := Vector3(0.14, 1.008, -0.24)
const ENEMY_PLAY_YAW := 0.05
const DECK_STEP_Y := 0.0046

const CLAW_GRIP_LOCAL := Vector3(-0.048, -0.004, 0.285)
const HAND_GRIP_LOCAL := Vector3(0.0, -0.035, 0.0)
const BASE_FEATHER_ROT := Vector3(0.12, -0.18, -0.12)

# Процедурный 3D-противник в стиле Дэйви Джонса под мрачную свечную эстетику CardRogue.
# Состоит из иерархического рига (стул, корпус, руки, клешня-краб, голова, треуголка,
# дыхательный сифон, веки, брови) и скелетной бороды из 16 щупалец (80 костей, Skeleton3D)
# со вторичной инерцией, отслеживанием взгляда, намерениями и полным набором анимаций.

const BONES_PER_TENT := 8
const TENT_RINGS := 18
const TENT_SEGS := 8
const BLINK_CLOSE := 0.065
const BLINK_OPEN := 0.115

# Параметры 16 щупалец бороды:
# [root, dir, length, r0, r1, curl_x, curl_z, tier, phase, freq]
const TENTACLE_SPECS := [
	[Vector3(-0.021, -0.050, 0.132), Vector3(-0.19, -0.87, 0.42), 0.24, 0.023, 0.0040, 0.048, 0.036, 0, 0.3, 1.30],
	[Vector3(0.021, -0.050, 0.132), Vector3(0.21, -0.86, 0.42), 0.26, 0.023, 0.0040, -0.046, 0.030, 0, 1.2, 1.24],
	[Vector3(-0.050, -0.045, 0.123), Vector3(-0.36, -0.83, 0.38), 0.29, 0.024, 0.0042, -0.058, 0.038, 0, 2.4, 1.18],
	[Vector3(0.050, -0.045, 0.123), Vector3(0.36, -0.83, 0.38), 0.31, 0.024, 0.0042, 0.060, 0.032, 0, 3.3, 1.14],
	[Vector3(-0.078, -0.039, 0.104), Vector3(-0.49, -0.78, 0.36), 0.32, 0.024, 0.0040, 0.068, 0.030, 1, 0.8, 1.10],
	[Vector3(0.078, -0.039, 0.104), Vector3(0.49, -0.78, 0.36), 0.34, 0.024, 0.0040, -0.068, 0.034, 1, 2.0, 1.06],
	[Vector3(-0.016, -0.078, 0.114), Vector3(-0.08, -0.92, 0.38), 0.335, 0.027, 0.0046, -0.068, 0.058, 2, 0.5, 0.94],
	[Vector3(0.020, -0.080, 0.112), Vector3(0.12, -0.91, 0.38), 0.315, 0.026, 0.0044, 0.070, 0.048, 2, 1.7, 1.02],
	[Vector3(-0.052, -0.072, 0.105), Vector3(-0.24, -0.89, 0.37), 0.325, 0.025, 0.0042, 0.062, 0.052, 2, 2.9, 0.98],
	[Vector3(0.054, -0.072, 0.103), Vector3(0.26, -0.89, 0.37), 0.33, 0.025, 0.0044, -0.060, 0.054, 2, 4.0, 0.92],
	[Vector3(-0.090, -0.058, 0.080), Vector3(-0.42, -0.86, 0.28), 0.32, 0.023, 0.0038, -0.052, 0.030, 3, 1.4, 1.16],
	[Vector3(0.090, -0.058, 0.080), Vector3(0.44, -0.85, 0.28), 0.34, 0.023, 0.0038, 0.056, 0.032, 3, 2.6, 1.12],
	[Vector3(-0.112, -0.026, 0.046), Vector3(-0.54, -0.82, 0.16), 0.24, 0.018, 0.0034, 0.038, 0.026, 3, 3.8, 1.30],
	[Vector3(0.112, -0.026, 0.046), Vector3(0.54, -0.82, 0.16), 0.26, 0.018, 0.0034, -0.040, 0.026, 3, 5.0, 1.26],
	[Vector3(-0.026, -0.094, 0.084), Vector3(-0.12, -0.95, 0.26), 0.28, 0.025, 0.0042, 0.030, 0.026, 4, 2.2, 0.88],
	[Vector3(0.028, -0.094, 0.082), Vector3(0.14, -0.95, 0.26), 0.29, 0.025, 0.0042, -0.032, 0.024, 4, 4.4, 0.86],
]

const PREVIEW_ORDER := [
	["intro", "Выход из тени и раздача"],
	["draw", "Добор карты с колоды"],
	["play_hit", "Розыгрыш карты: Удар"],
	["play_heavy", "Розыгрыш карты: Сокрушение"],
	["attack", "Удар клешнёй"],
	["heavy", "Тяжёлый удар"],
	["guard", "Защита клешнёй"],
	["curse", "Проклятие"],
	["spit", "Ядовитый плевок"],
	["hat_tip", "Поправить треуголку"],
	["tease_card", "Дразнить картой"],
	["peek_fan", "Осмотр карт в руке"],
	["lean_stare", "Пристальный взгляд"],
	["claw_snap", "Двойной щелчок клешнёй"],
	["siphon_huff", "Выдох тумана"],
	["hurt", "Получение урона"],
	["big_hurt", "Сильный удар по врагу"],
	["blocked", "Блок удара"],
	["victory", "Победа (во тьме)"],
	["death", "Поражение и разлёт карт"],
]

# Базовые трансформы костей рига (для чистого аддитивного смешивания)
const BASE_HIPS_POS := Vector3(0.0, 0.80, -0.02)
const BASE_SPINE_ROT := Vector3(0.06, 0.0, 0.0)
const BASE_CHEST_ROT := Vector3(0.08, 0.0, 0.0)
const BASE_NECK_ROT := Vector3(-0.07, 0.0, 0.0)
const BASE_HEAD_POS := Vector3(0.0, 0.155, 0.015)
const BASE_HEAD_ROT := Vector3(-0.07, 0.0, 0.0)
const BASE_SH_R_ROT := Vector3(-0.30, -0.04, -0.22)
const BASE_EL_R_ROT := Vector3(-1.16, 0.06, 0.22)
const BASE_WR_R_ROT := Vector3(-0.22, 0.25, -0.05)
const BASE_SH_L_ROT := Vector3(-0.48, -0.14, 0.28)
const BASE_EL_L_ROT := Vector3(-1.12, -0.38, -0.10)
const BASE_WR_L_ROT := Vector3(PI * 0.44, -0.18, 0.32)
const BASE_PINCER_X := 0.18
const BASE_SIPHON_ROT := Vector3(0.0, 0.22, -0.08)
const BASE_HAT_ROT := Vector3(0.02, 0.04, -0.065)
const BASE_EYELID_U_X := 0.03
const BASE_EYELID_L_X := -0.05
const BASE_BROW_Y := 0.046

var _rng := RandomNumberGenerator.new()
var _mats := {}
var _mat_skin: StandardMaterial3D
var _mat_beard_skin: StandardMaterial3D
var _mat_eye: StandardMaterial3D

# Узлы иерархического рига
var _hips: Node3D
var _spine: Node3D
var _chest: Node3D
var _neck: Node3D
var _head: Node3D
var _hat: Node3D
var _siphon: Node3D
var _ep_r: Node3D
var _ep_l: Node3D
var _sh_r: Node3D
var _el_r: Node3D
var _wr_r: Node3D
var _sh_l: Node3D
var _el_l: Node3D
var _wr_l: Node3D
var _pincer: Node3D
var _kelp_hat: Node3D
var _kelp_chest: Node3D
var _fob: Node3D
var _feather: Node3D
var _tent_finger: Node3D
var _fingers_r: Array[Node3D] = []
var _finger_base_rot: Array[Vector3] = []
var _eyes: Array[Node3D] = []
var _eyelids_u: Array[Node3D] = []
var _eyelids_l: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _skel: Skeleton3D

# Предрасчитанные метаданные 16 щупалец (для быстрого _process)
var _tent_base: PackedInt32Array
var _tent_tier: PackedInt32Array
var _tent_phase: PackedFloat32Array
var _tent_freq: PackedFloat32Array
var _tent_side: PackedFloat32Array
var _tent_twitch_i := -1
var _tent_twitch_t := 0.0
var _tent_twitch_next := 2.4

# Вспышки частиц (выключены в покое -> нулевая нагрузка)
var _fx_spit: CPUParticles3D
var _fx_curse: CPUParticles3D
var _fx_guard: CPUParticles3D
var _fx_slam: CPUParticles3D
var _fx_siphon: CPUParticles3D
var _fx_card_slam: CPUParticles3D

# Состояние анимаций
var _time := 0.0
var _breath_phase := 0.0
var _tent_time := 0.0
var _action := ""
var _action_t := 0.0
var _action_dur := 0.0
var _action_fx_fired := false
var _heavy_from_windup := false
var _hurt_t := 0.0
var _hurt_blocked := false
var _hurt_big := false
var _hurt_flash := 0.0
var _hurt_dir := 1.0
var _talk_t := 0.0
var _dead := false
var _victory := false
var _victory_t := 0.0

# Боевое состояние для позы-телеграфа и оттенка глаз
var _intent := ""
var _hp_ratio := 1.0
var _has_block := false
var _poison := 0
var _weak := 0
var _vuln := 0
var _w_hit := 0.0
var _w_heavy := 0.0
var _w_guard := 0.0
var _w_curse := 0.0
var _w_spit := 0.0
var _w_block := 0.0
var _w_fatigue := 0.0

# Взгляд, моргание, постукивание пальцами
var _has_look := false
var _look_world := Vector3(0.0, 1.55, 1.30)
var _look_yaw := 0.0
var _look_pitch := 0.0
var _eye_yaw := 0.0
var _eye_pitch := 0.0
var _blink_next := 3.2
var _blink_t := 0.0
var _blink_double := false
var _drum_next := 4.5
var _drum_t := -1.0

# Вторичная инерция бороды и подвесок
var _prev_head_rot := Vector3.ZERO
var _prev_head_pos := Vector3.ZERO
var _prev_chest_rot := Vector3.ZERO
var _beard_sway := Vector2.ZERO
var _sm_h_drot := Vector3.ZERO
var _sm_h_dpos := Vector3.ZERO
var _sm_c_drot := Vector3.ZERO
var _beard_vel := Vector2.ZERO
var _kelp_h_rot := Vector2.ZERO
var _kelp_h_vel := Vector2.ZERO
var _kelp_c_rot := Vector2.ZERO
var _kelp_c_vel := Vector2.ZERO
var _fob_rot := Vector2.ZERO
var _fob_vel := Vector2.ZERO
var _feather_rot := Vector2.ZERO
var _feather_vel := Vector2.ZERO
var _eye_col_cur := Color(0.56, 0.90, 0.78)
var _eye_energy_cur := 1.25
var _preview_idx := 0
var _built := false

# Автономные «развлекательные» микродвижения, нетерпение и реакции на игрока
var _player_turn := false
var _turn_idle_t := 0.0
var _fidget := ""
var _fidget_t := 0.0
var _fidget_dur := 0.0
var _fidget_next := 5.2
var _fidget_fx_fired := false
var _last_fidget := ""
var _react := ""
var _react_t := 0.0
var _react_dur := 0.0
var _react_fx_fired := false

# Физическая колода, сброс, рука из карт и хореография IK
var _card_art := CardArt.new()
var _cards_root: Node3D
var _deck_node: Node3D
var _deck_side_mesh: MeshInstance3D
var _deck_top_mesh: MeshInstance3D
var _deck_body: StaticBody3D
var _deck_label: Label3D
var _discard_node: Node3D
var _play_body: StaticBody3D
var _card_box_mesh: BoxMesh
var _card_plane_mesh: PlaneMesh
var _card_edge_mat: StandardMaterial3D
var _card_back_mat: StandardMaterial3D
var _card_colliders_on := true
var _deck_count := ENEMY_DECK_SIZE
var _hand_cards: Array[Dictionary] = []
var _discard_cards: Array[Dictionary] = []
var _played_card: Dictionary = {}
var _active_card: Dictionary = {}
var _scattered_cards: Array[Dictionary] = []
var _card_queue: Array[Dictionary] = []
var _card_task: Dictionary = {}
var _card_t := 0.0
var _card_dur := 0.0
var _card_stage := 0
var _deal_pending := 0
var _deal_delay := 0.0
var _card_look_w := 0.0
var _card_look_world := Vector3.ZERO
var _fan_ik_w := 1.0
var _hand_fan_wr_rel := Basis.IDENTITY
var _hand_fan_pos_local := Vector3.ZERO
var _hand_fan_basis_local := Basis.IDENTITY
# Плавное «прилипание» активной карты к клешне: захват без рывков и скачков.
var _attach_blend := 1.0
var _attach_pos := Vector3.ZERO
var _attach_basis := Basis.IDENTITY
var _pluck_pos := Vector3(-0.14, 1.44, -0.74)
var _pluck_valid := false
# Небольшие паузы между операциями карт (добор/розыгрыш/сброс) — «дыхание» ритма.
var _card_gap_t := 0.0


func _ready() -> void:
	_rng.seed = 17070525
	position = Vector3(0.0, 0.0, -1.28)
	scale = Vector3(ROOT_SCALE, ROOT_SCALE, ROOT_SCALE)
	# Точная локальная связка веера карт с правой кистью (чтобы карты никогда не отрывались от пальцев)
	var f_dir := _safe_norm(Vector3(0.38, 0.90, -0.18))
	var p_dir := _safe_norm(Vector3(0.20, 0.10, -0.97))
	_hand_fan_wr_rel = _basis_from_minus_y(f_dir, p_dir)
	var hand_target_rel := Vector3(-0.044, -0.090, 0.036)
	_hand_fan_pos_local = HAND_GRIP_LOCAL + _hand_fan_wr_rel.transposed() * (-hand_target_rel / ROOT_SCALE)
	_hand_fan_basis_local = _hand_fan_wr_rel.transposed()
	_make_materials()
	_build_rig()
	_build_particles()
	_build_enemy_cards()
	_prev_head_pos = _head.global_position
	_built = true
	_apply_pose(0.016)


# ---------- Внешнее управление ----------

func is_dead() -> bool:
	return _dead


func reset_alive() -> void:
	_dead = false
	_victory = false
	_victory_t = 0.0
	_action = ""
	_action_t = 0.0
	_action_dur = 0.0
	_heavy_from_windup = false
	_hurt_t = 0.0
	_hurt_big = false
	_hurt_flash = 0.0
	_talk_t = 0.0
	_fidget = ""
	_fidget_t = 0.0
	_fidget_next = _rng.randf_range(4.8, 7.6)
	_turn_idle_t = 0.0
	_react = ""
	_react_t = 0.0
	_reset_enemy_cards()
	_stop_particles()
	if _built:
		_apply_pose(0.016)


func set_battle_state(intent_type: String, hp_ratio: float, block: int, status: Dictionary) -> void:
	_intent = intent_type
	_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
	_has_block = block > 0
	_poison = int(status.get("poison", 0))
	_weak = int(status.get("weak", 0))
	_vuln = int(status.get("vuln", 0))


func set_player_turn(active: bool) -> void:
	if active and not _player_turn:
		_turn_idle_t = 0.0
	_player_turn = active


func set_card_colliders_enabled(enabled: bool) -> void:
	_card_colliders_on = enabled
	_sync_card_colliders()


func set_look_target(world_pos: Vector3) -> void:
	_look_world = world_pos
	_has_look = true


func clear_look_target() -> void:
	_has_look = false


func play_intro() -> void:
	reset_alive()
	_start_action("intro", 1.08)
	_deal_pending = ENEMY_HAND_TARGET
	_deal_delay = 0.56


func play_card_intent(kind: String, data: Dictionary) -> void:
	if _dead or not _built:
		return
	_fidget = ""
	_react = ""
	_flush_pending_cards_for_play()
	if _hand_cards.is_empty():
		var c := _spawn_card_entry(kind, data, false)
		_hand_cards.append(c)
		_consume_deck_card()
	_card_queue.append({"op": "play", "kind": kind, "data": data.duplicate()})


func finish_card_turn() -> void:
	if _dead or not _built:
		return
	if not _played_card.is_empty():
		_card_queue.append({"op": "discard"})
	var planned_hand := _hand_cards.size()
	for q in _card_queue:
		if str(q.get("op", "")) == "draw":
			planned_hand += 1
	if str(_card_task.get("op", "")) == "draw":
		planned_hand += 1
	while planned_hand < ENEMY_HAND_TARGET:
		_card_queue.append({"op": "draw"})
		planned_hand += 1


func play_reaction(kind: String) -> void:
	if _dead or not _built or _victory:
		return
	if _action != "" and _action != "intro":
		return
	var dur := 0.55
	match kind:
		"player_draw":
			if not _card_task.is_empty():
				return
			dur = 0.45
		"player_block":
			dur = 0.68
			_fire_fx(_fx_siphon)
		"player_skill":
			dur = 0.55
		"player_hurt":
			dur = 0.72
		"candle_lost":
			_fidget = ""
			dur = 1.15
		_:
			return
	_react = kind
	_react_t = 0.0
	_react_dur = dur
	_react_fx_fired = false
	_turn_idle_t = 0.0


func play_windup(kind: String) -> void:
	if _dead or kind != "heavy":
		return
	_heavy_from_windup = false
	_start_action("heavy_windup", 0.72)


func play_action(kind: String) -> void:
	match kind:
		"hit", "attack":
			play_attack()
		"heavy":
			play_heavy()
		"guard":
			play_guard()
		"curse":
			play_curse()
		"spit":
			play_spit()
		_:
			play_attack()


func play_attack() -> void:
	if _dead:
		return
	_start_action("attack", 0.78)


func play_heavy() -> void:
	if _dead:
		return
	_heavy_from_windup = _action == "heavy_windup"
	_start_action("heavy", 0.78 if _heavy_from_windup else 1.15)


func play_guard() -> void:
	if _dead:
		return
	_start_action("guard", 0.95)


func play_curse() -> void:
	if _dead:
		return
	_start_action("curse", 1.05)


func play_spit() -> void:
	if _dead:
		return
	_start_action("spit", 0.88)


func play_hurt(blocked: bool = false, big: bool = false) -> void:
	if _dead:
		return
	_fidget = ""
	_hurt_t = 0.001
	_hurt_blocked = blocked
	_hurt_big = big and not blocked
	_hurt_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	if blocked:
		_fire_fx(_fx_guard)
	else:
		_hurt_flash = 1.25 if _hurt_big else 1.0


func play_talk(duration: float = 1.35) -> void:
	if _dead:
		return
	_talk_t = maxf(_talk_t, duration)


func play_death() -> void:
	_dead = true
	_victory = false
	_talk_t = 0.0
	_hurt_t = 0.0
	_hurt_flash = 0.0
	_fidget = ""
	_react = ""
	_deal_pending = 0
	_scatter_all_cards()
	_start_action("death", 1.10)


func play_victory() -> void:
	if _dead:
		return
	_victory = true
	_victory_t = 0.0
	_action = ""
	_fidget = ""
	_react = ""


func preview_next() -> String:
	var item: Array = PREVIEW_ORDER[_preview_idx % PREVIEW_ORDER.size()]
	_preview_idx += 1
	var key := str(item[0])
	var label := str(item[1])
	if key != "death" and _dead:
		reset_alive()
	if key != "victory":
		_victory = false
	_fidget = ""
	_react = ""
	match key:
		"intro":
			play_intro()
		"draw":
			if _hand_cards.size() >= ENEMY_HAND_TARGET:
				var drop: Dictionary = _hand_cards.pop_back()
				_free_card_entry(drop)
			_card_queue.append({"op": "draw"})
		"play_hit":
			play_card_intent("hit", {"dmg": 8})
		"play_heavy":
			play_card_intent("heavy", {"dmg": 15})
		"attack":
			play_attack()
		"heavy":
			_action = ""
			play_heavy()
		"guard":
			play_guard()
		"curse":
			play_curse()
		"spit":
			play_spit()
		"hat_tip", "tease_card", "peek_fan", "lean_stare", "claw_snap", "siphon_huff":
			_flush_pending_cards_for_play()
			if _hand_cards.is_empty():
				for _i in ENEMY_HAND_TARGET:
					_hand_cards.append(_spawn_card_entry("hit", {"dmg": 6}, false))
			_start_fidget(key)
		"hurt":
			play_hurt(false, false)
		"big_hurt":
			play_hurt(false, true)
		"blocked":
			play_hurt(true, false)
		"victory":
			play_victory()
		"death":
			play_death()
	return label


func _start_action(kind: String, duration: float) -> void:
	_fidget = ""
	_action = kind
	_action_t = 0.0
	_action_dur = duration
	_action_fx_fired = false


# Запомнить текущую позицию карты, чтобы плавно подтянуть её к клешне.
func _capture_attach(n: Node3D) -> void:
	_attach_blend = 0.0
	_attach_pos = n.position
	_attach_basis = n.basis


func _fire_fx(fx: CPUParticles3D) -> void:
	if fx == null or not is_inside_tree():
		return
	fx.restart()
	fx.emitting = true


func _stop_particles() -> void:
	for fx in [_fx_spit, _fx_curse, _fx_guard, _fx_slam, _fx_siphon, _fx_card_slam]:
		var p: CPUParticles3D = fx
		if p != null:
			p.emitting = false


# ---------- Материалы и процедурные карты нормалей ----------

# Кэш процедурных ресурсов (текстуры): переживают рестарт сцены (R).
static var _res_cache := {}


static func _white_texture() -> ImageTexture:
	if _res_cache.has("white"):
		return _res_cache["white"]
	var img := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var t := ImageTexture.create_from_image(img)
	_res_cache["white"] = t
	return t


func _noise_normal(freq: float, strength: float, seed_val: int, octaves: int = 3) -> NoiseTexture2D:
	var key := ["nn", freq, strength, seed_val, octaves]
	if _res_cache.has(key):
		return _res_cache[key]
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = octaves
	nz.seed = seed_val
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.noise = nz
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = strength
	_res_cache[key] = tex
	return tex


func _std_mat(
	col: Color,
	rough: float,
	metal: float = 0.0,
	norm_tex: NoiseTexture2D = null,
	norm_scale: float = 0.4,
	tri_scale: float = 4.0,
	double_sided: bool = false,
	rim_amt: float = 0.0,
	triplanar: bool = true
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if norm_tex != null:
		m.normal_enabled = true
		m.normal_texture = norm_tex
		m.normal_scale = norm_scale
		m.uv1_triplanar = triplanar
		if triplanar:
			m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3(tri_scale, tri_scale, tri_scale)
	if rim_amt > 0.0:
		m.rim_enabled = true
		m.rim = rim_amt
		m.rim_tint = 0.45
	return m


func _mottled_albedo(c_dark: Color, c_mid: Color, c_hi: Color, freq: float, seed_val: int, octaves: int = 3) -> ImageTexture:
	# Синхронная бесшовная пятнистая текстура 64x64 (без белого/чёрного кадра при старте)
	var key := ["ma", c_dark, c_mid, c_hi, freq, seed_val, octaves]
	if _res_cache.has(key):
		return _res_cache[key]
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = freq
	nz.fractal_octaves = octaves
	nz.seed = seed_val
	var sz := 64
	var src := nz.get_seamless_image(sz, sz)
	var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var v := src.get_pixel(x, y).r
			var c := c_dark.lerp(c_mid, v * 2.0) if v < 0.5 else c_mid.lerp(c_hi, (v - 0.5) * 2.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var mottled := ImageTexture.create_from_image(img)
	_res_cache[key] = mottled
	return mottled


func _make_iris_textures() -> Array:
	if _res_cache.has("iris"):
		return _res_cache["iris"]
	# Радиальная радужка 64x64: тёмная склера, тёмное лимбальное кольцо, волокнистое свечение, зрачок и мокрый блик
	var sz := 64
	var alb := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var em := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		var dy := (float(y) + 0.5) / (float(sz) * 0.5) - 1.0
		for x in sz:
			var dx := (float(x) + 0.5) / (float(sz) * 0.5) - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var ac := Color(0.14, 0.20, 0.17)
			var ec := Color(0.0, 0.0, 0.0)
			var pr := (dx / 0.26) * (dx / 0.26) + (dy / 0.34) * (dy / 0.34)
			if r <= 0.66:
				if r > 0.56:
					ac = Color(0.03, 0.06, 0.05)
				elif pr < 1.0:
					ac = Color(0.01, 0.01, 0.015)
				else:
					var ang := atan2(dy, dx)
					var fib := 0.68 + 0.32 * (0.5 + 0.5 * sin(ang * 22.0 + r * 9.0) * cos(ang * 13.0 - r * 5.0))
					var ring := exp(-((r - 0.36) / 0.09) * ((r - 0.36) / 0.09)) * 0.32
					var edge_fade := smoothstep(0.56, 0.48, r)
					var lum := clampf((fib + ring) * (0.55 + 0.45 * edge_fade), 0.18, 1.0)
					ac = Color(0.30 * lum, 0.72 * lum, 0.54 * lum)
					ec = Color(0.22 * lum, 0.78 * lum, 0.55 * lum)
			var cdx := dx + 0.17
			var cdy := dy + 0.17
			if cdx * cdx + cdy * cdy < 0.0085:
				ac = Color(1.0, 1.0, 1.0)
				ec = Color(0.88, 0.96, 0.92)
			alb.set_pixel(x, y, ac)
			em.set_pixel(x, y, ec)
	alb.generate_mipmaps()
	em.generate_mipmaps()
	var iris_pair: Array = [ImageTexture.create_from_image(alb), ImageTexture.create_from_image(em)]
	_res_cache["iris"] = iris_pair
	return iris_pair


func _make_deck_edge_texture() -> ImageTexture:
	if _res_cache.has("deck_edge"):
		return _res_cache["deck_edge"]
	var w := 16
	var h := 32
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991707
	for y in h:
		var band := 1.0 if (y % 2 == 0) else 0.62
		for x in w:
			var n := rng.randf_range(0.88, 1.08)
			var stain := 0.80 if (y < 4 or y > h - 5) else 1.0
			var k := band * n * stain
			img.set_pixel(x, y, Color(0.56 * k, 0.51 * k, 0.41 * k))
	img.generate_mipmaps()
	var edge := ImageTexture.create_from_image(img)
	_res_cache["deck_edge"] = edge
	return edge


func _make_materials() -> void:
	var n_skin := _noise_normal(0.085, 2.8, 101, 3)
	var n_cloth := _noise_normal(0.18, 2.4, 202, 2)
	var n_chitin := _noise_normal(0.11, 3.6, 303, 4)

	var a_skin := _mottled_albedo(Color(0.145, 0.195, 0.170), Color(0.230, 0.290, 0.245), Color(0.330, 0.365, 0.300), 0.10, 401, 3)
	var a_claw := _mottled_albedo(Color(0.105, 0.046, 0.038), Color(0.205, 0.092, 0.064), Color(0.300, 0.142, 0.082), 0.12, 402, 4)
	var a_coat := _mottled_albedo(Color(0.042, 0.082, 0.122), Color(0.082, 0.138, 0.188), Color(0.135, 0.205, 0.262), 0.16, 403, 3)
	var a_vest := _mottled_albedo(Color(0.115, 0.048, 0.052), Color(0.205, 0.088, 0.088), Color(0.305, 0.135, 0.118), 0.20, 404, 2)
	var a_brass := _mottled_albedo(Color(0.28, 0.34, 0.24), Color(0.56, 0.45, 0.22), Color(0.76, 0.62, 0.30), 0.18, 405, 3)
	var a_wood := _mottled_albedo(Color(0.08, 0.055, 0.038), Color(0.13, 0.088, 0.062), Color(0.19, 0.13, 0.092), 0.14, 406, 3)

	# Мокрый «скользкий» вид без subsurf/clearcoat: они давали полноэкранные
	# проходы и лишние варианты шейдеров. Блик держим на roughness + specular + rim.
	_mat_skin = _std_mat(Color.WHITE, 0.30, 0.0, n_skin, 0.42, 5.5, false, 0.30, true)
	_mat_skin.albedo_texture = a_skin
	_mat_skin.metallic_specular = 0.75

	# Отдельный материал для скининговой бороды (без triplanar, чтобы рельеф не «плыл» по щупальцам)
	_mat_beard_skin = _std_mat(Color.WHITE, 0.33, 0.0, n_skin, 0.42, 1.0, false, 0.30, false)
	_mat_beard_skin.albedo_texture = a_skin
	_mat_beard_skin.metallic_specular = 0.75

	var claw := _std_mat(Color.WHITE, 0.22, 0.0, n_chitin, 0.52, 4.8, false, 0.32, true)
	claw.albedo_texture = a_claw
	claw.metallic_specular = 0.8

	var coat := _std_mat(Color.WHITE, 0.82, 0.0, n_cloth, 0.30, 4.5, true, 0.22, true)
	coat.albedo_texture = a_coat
	var hat_m := _std_mat(Color(0.34, 0.42, 0.56), 0.76, 0.0, n_cloth, 0.34, 5.0, false, 0.26, true)
	hat_m.albedo_texture = a_coat
	var vest := _std_mat(Color.WHITE, 0.86, 0.0, n_cloth, 0.38, 5.5, false, 0.12, true)
	vest.albedo_texture = a_vest
	var brass := _std_mat(Color.WHITE, 0.32, 0.76, n_chitin, 0.18, 6.0, false, 0.10, true)
	brass.albedo_texture = a_brass
	var chair_m := _std_mat(Color.WHITE, 0.86, 0.0, n_chitin, 0.36, 3.0, false, 0.06, true)
	chair_m.albedo_texture = a_wood

	var iris := _make_iris_textures()
	_mat_eye = StandardMaterial3D.new()
	_mat_eye.albedo_color = Color.WHITE
	_mat_eye.albedo_texture = iris[0]
	_mat_eye.roughness = 0.26
	_mat_eye.clearcoat_enabled = true
	_mat_eye.clearcoat = 0.38
	_mat_eye.clearcoat_roughness = 0.06
	_mat_eye.emission_enabled = true
	_mat_eye.emission = _eye_col_cur
	_mat_eye.emission_texture = iris[1]
	_mat_eye.emission_energy_multiplier = _eye_energy_cur

	# Сплошные цветные материалы с теми же флагами, что и текстурные:
	# одинаковая сигнатура шейдера = меньше переключений и компиляций.
	var white := _white_texture()
	var skin_lid := _std_mat(Color(0.15, 0.185, 0.165), 0.38, 0.0, n_skin, 0.28, 6.0, false, 0.16, true)
	skin_lid.albedo_texture = white
	var cravat := _std_mat(Color(0.40, 0.36, 0.29), 0.88, 0.0, n_cloth, 0.36, 6.0, false, 0.12, true)
	cravat.albedo_texture = white
	var leather := _std_mat(Color(0.14, 0.092, 0.062), 0.64, 0.0, n_cloth, 0.32, 5.0, false, 0.12, true)
	leather.albedo_texture = white
	var barnacle := _std_mat(Color(0.40, 0.38, 0.32), 0.80, 0.0, n_chitin, 0.58, 10.0, false, 0.06)
	barnacle.albedo_texture = white

	_mats = {
		"skin": _mat_skin,
		"beard_skin": _mat_beard_skin,
		"skin_lid": skin_lid,
		"skin_dark": _std_mat(Color(0.05, 0.065, 0.06), 0.58),
		"sucker": _std_mat(Color(0.41, 0.35, 0.28), 0.42),
		"coat": coat,
		"hat": hat_m,
		"vest": vest,
		"cravat": cravat,
		"brass": brass,
		"leather": leather,
		"barnacle": barnacle,
		"kelp": _std_mat(Color(0.13, 0.20, 0.12), 0.54, 0.0, null, 0.0, 1.0, true, 0.18),
		"feather": _std_mat(Color(0.030, 0.038, 0.052), 0.95, 0.0, null, 0.0, 1.0, true, 0.02),
		"feather_tip": _std_mat(Color(0.30, 0.27, 0.22), 0.72),
		"claw": claw,
		"claw_tooth": _std_mat(Color(0.44, 0.39, 0.29), 0.46),
		"beak_tooth": _std_mat(Color(0.68, 0.62, 0.48), 0.30),
		"eye_glow": _mat_eye,
		"pupil": _std_mat(Color(0.015, 0.015, 0.018), 0.05),
		"chair": chair_m,
	}


# ---------- Базовые генераторы геометрии (CW обход Godot 4) ----------

static func _safe_norm(v: Vector3) -> Vector3:
	var ln := v.length()
	return Vector3.UP if ln < 1e-8 else v / ln


static func _recompute_cw_normals(verts: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(verts.size())
	var tri_end := idx.size()
	var k := 0
	while k < tri_end:
		var i0 := idx[k]
		var i1 := idx[k + 1]
		var i2 := idx[k + 2]
		var p0 := verts[i0]
		var fn := (verts[i2] - p0).cross(verts[i1] - p0)
		n[i0] += fn
		n[i1] += fn
		n[i2] += fn
		k += 3
	for i in n.size():
		n[i] = _safe_norm(n[i])
	return n


static func _fix_closed_volume(verts: PackedVector3Array, norms: PackedVector3Array, idx: PackedInt32Array) -> void:
	var vol6 := 0.0
	var k := 0
	var tri_end := idx.size()
	while k < tri_end:
		var p0 := verts[idx[k]]
		vol6 += p0.dot((verts[idx[k + 2]] - p0).cross(verts[idx[k + 1]] - p0))
		k += 3
	if vol6 < 0.0:
		_flip_part(norms, idx)


static func _flip_part(norms: PackedVector3Array, idx: PackedInt32Array) -> void:
	var k := 0
	var tri_end := idx.size()
	while k < tri_end:
		var tmp := idx[k + 1]
		idx[k + 1] = idx[k + 2]
		idx[k + 2] = tmp
		k += 3
	for i in norms.size():
		norms[i] = -norms[i]


static func _build_loft(
	rings: Array,
	closed_u: bool = true,
	cap_start: bool = false,
	cap_end: bool = false,
	closed_v: bool = false,
	invert: bool = false,
	uv_u_scale: float = 2.0,
	uv_v_scale: float = 2.0
) -> Array:
	var r_cnt := rings.size()
	var first_ring: PackedVector3Array = rings[0]
	var s_cnt := first_ring.size()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var extra := (1 if cap_start and closed_u else 0) + (1 if cap_end and closed_u else 0)
	verts.resize(r_cnt * s_cnt + extra)
	uvs.resize(r_cnt * s_cnt + extra)
	var v_denom := float(maxi(r_cnt - (0 if closed_v else 1), 1))
	var u_denom := float(maxi(s_cnt - (0 if closed_u else 1), 1))
	for i in r_cnt:
		var ring: PackedVector3Array = rings[i]
		var fv := float(i) / v_denom * uv_v_scale
		for j in s_cnt:
			var vi := i * s_cnt + j
			verts[vi] = ring[j]
			var fu := (1.0 - absf(1.0 - 2.0 * float(j) / u_denom)) if closed_u else (float(j) / u_denom)
			uvs[vi] = Vector2(fu * uv_u_scale, fv)

	var idx := PackedInt32Array()
	var r_steps := r_cnt if closed_v else r_cnt - 1
	var s_steps := s_cnt if closed_u else s_cnt - 1
	for i in r_steps:
		var inext := (i + 1) % r_cnt
		for j in s_steps:
			var jn := (j + 1) % s_cnt
			var a := i * s_cnt + j
			var b := i * s_cnt + jn
			var d := inext * s_cnt + j
			var c := inext * s_cnt + jn
			if not invert:
				idx.append_array(PackedInt32Array([a, b, c, a, c, d]))
			else:
				idx.append_array(PackedInt32Array([a, c, b, a, d, c]))

	var cursor := r_cnt * s_cnt
	if cap_start and closed_u:
		var mean0 := Vector3.ZERO
		for j in s_cnt:
			mean0 += first_ring[j]
		verts[cursor] = mean0 / float(s_cnt)
		uvs[cursor] = Vector2(0.5 * uv_u_scale, 0.0)
		for j in s_cnt:
			var jn := (j + 1) % s_cnt
			if not invert:
				idx.append_array(PackedInt32Array([cursor, jn, j]))
			else:
				idx.append_array(PackedInt32Array([cursor, j, jn]))
		cursor += 1

	if cap_end and closed_u:
		var last_ring: PackedVector3Array = rings[r_cnt - 1]
		var mean1 := Vector3.ZERO
		for j in s_cnt:
			mean1 += last_ring[j]
		verts[cursor] = mean1 / float(s_cnt)
		uvs[cursor] = Vector2(0.5 * uv_u_scale, uv_v_scale)
		var base := (r_cnt - 1) * s_cnt
		for j in s_cnt:
			var jn := (j + 1) % s_cnt
			if not invert:
				idx.append_array(PackedInt32Array([cursor, base + j, base + jn]))
			else:
				idx.append_array(PackedInt32Array([cursor, base + jn, base + j]))

	var norms := _recompute_cw_normals(verts, idx)
	if (closed_u and cap_start and cap_end) or (closed_u and closed_v):
		_fix_closed_volume(verts, norms, idx)
	return [verts, norms, uvs, idx]


static func _build_box(size: Vector3, center: Vector3 = Vector3.ZERO) -> Array:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3.RIGHT],
		[Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3.LEFT],
		[Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3.UP],
		[Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3.DOWN],
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3.BACK],
		[Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3.FORWARD],
	]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for f in faces:
		var fd: Array = f
		var b := verts.size()
		var p0: Vector3 = fd[0]
		var p1: Vector3 = fd[1]
		var p2: Vector3 = fd[2]
		var p3: Vector3 = fd[3]
		var nm: Vector3 = fd[4]
		verts.append_array(PackedVector3Array([p0 + center, p1 + center, p2 + center, p3 + center]))
		norms.append_array(PackedVector3Array([nm, nm, nm, nm]))
		uvs.append_array(PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]))
		if (p2 - p0).cross(p1 - p0).dot(nm) > 0.0:
			idx.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
		else:
			idx.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
	return [verts, norms, uvs, idx]


static func _build_tube(
	pts: PackedVector3Array,
	rads: PackedFloat32Array,
	segs: int = 8,
	squish: Vector2 = Vector2.ONE,
	cap_start: bool = true,
	cap_end: bool = true,
	closed_loop: bool = false,
	init_ref: Vector3 = Vector3.ZERO,
	uv_u: float = 2.0,
	uv_v: float = 2.0
) -> Array:
	var p_cnt := pts.size()
	var tangents := PackedVector3Array()
	tangents.resize(p_cnt)
	for i in p_cnt:
		var tv: Vector3
		if closed_loop:
			tv = pts[(i + 1) % p_cnt] - pts[(i - 1 + p_cnt) % p_cnt]
		elif i == 0:
			tv = pts[1] - pts[0]
		elif i == p_cnt - 1:
			tv = pts[p_cnt - 1] - pts[p_cnt - 2]
		else:
			tv = pts[i + 1] - pts[i - 1]
		tangents[i] = _safe_norm(tv)

	var ref := init_ref
	if ref.length_squared() < 1e-6:
		ref = Vector3.BACK if absf(tangents[0].z) < 0.85 else Vector3.RIGHT
	var u0 := ref - tangents[0] * ref.dot(tangents[0])
	if u0.length() < 1e-6:
		ref = Vector3.UP if absf(tangents[0].y) < 0.85 else Vector3.RIGHT
		u0 = ref - tangents[0] * ref.dot(tangents[0])
	u0 = _safe_norm(u0)
	var frames_u := PackedVector3Array()
	var frames_v := PackedVector3Array()
	frames_u.resize(p_cnt)
	frames_v.resize(p_cnt)
	frames_u[0] = u0
	frames_v[0] = _safe_norm(u0.cross(tangents[0]))
	for i in range(1, p_cnt):
		var tc := tangents[i]
		var uc := frames_u[i - 1] - tc * frames_u[i - 1].dot(tc)
		if uc.length() < 1e-6:
			uc = Vector3.RIGHT - tc * tc.x
		uc = _safe_norm(uc)
		frames_u[i] = uc
		frames_v[i] = _safe_norm(uc.cross(tc))

	var rings: Array = []
	for i in p_cnt:
		var ring := PackedVector3Array()
		ring.resize(segs)
		var u := frames_u[i]
		var v := frames_v[i]
		var r := rads[i]
		var p := pts[i]
		for j in segs:
			var a := TAU * float(j) / float(segs)
			ring[j] = p + u * (cos(a) * r * squish.x) + v * (sin(a) * r * squish.y)
		rings.append(ring)

	var part := _build_loft(
		rings, true, (not closed_loop) and cap_start, (not closed_loop) and cap_end,
		closed_loop, false, uv_u, uv_v
	)
	return [part, tangents]


static func _build_lathe_y(
	profile: Array,
	segs: int = 16,
	wobble: float = 0.0,
	seed_val: float = 0.0,
	sx: float = 1.0,
	sz: float = 1.0,
	cap_start: bool = true,
	cap_end: bool = true
) -> Array:
	var rings: Array = []
	for item in profile:
		var pt: Vector2 = item
		var r := pt.x
		var y := pt.y
		var ring := PackedVector3Array()
		ring.resize(segs)
		for j in segs:
			var a := TAU * float(j) / float(segs)
			var w := 1.0 + wobble * (sin(a * 2.0 + seed_val + y * 24.0) + 0.5 * cos(a * 5.0 - seed_val * 1.7 + y * 14.0))
			ring[j] = Vector3(cos(a) * r * w * sx, y, sin(a) * r * w * sz)
		rings.append(ring)
	return _build_loft(rings, true, cap_start, cap_end)


static func _build_sphere(rx: float, ry: float, rz: float, nu: int = 12, nv: int = 8) -> Array:
	var rings: Array = []
	for iv in range(1, nv):
		var phi := -PI * 0.5 + PI * float(iv) / float(nv)
		var sp := sin(phi)
		var cp := cos(phi)
		var ring := PackedVector3Array()
		ring.resize(nu)
		for j in nu:
			var a := TAU * float(j) / float(nu)
			ring[j] = Vector3(cos(a) * cp * rx, sp * ry, sin(a) * cp * rz)
		rings.append(ring)
	return _build_loft(rings, true, true, true)


static func _xform_part(part: Array, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> Array:
	var basis := Basis.from_euler(rot, EULER_ORDER_YXZ)
	var inv_sc := Vector3(1.0 / maxf(absf(sc.x), 1e-6), 1.0 / maxf(absf(sc.y), 1e-6), 1.0 / maxf(absf(sc.z), 1e-6))
	var v_in: PackedVector3Array = part[0]
	var n_in: PackedVector3Array = part[1]
	var v_out := PackedVector3Array()
	var n_out := PackedVector3Array()
	v_out.resize(v_in.size())
	n_out.resize(n_in.size())
	for i in v_in.size():
		v_out[i] = basis * (v_in[i] * sc) + pos
		n_out[i] = _safe_norm(basis * (n_in[i] * inv_sc))
	return [v_out, n_out, part[2], part[3]]


static func _basis_xform_part(part: Array, basis: Basis, pos: Vector3) -> Array:
	var v_in: PackedVector3Array = part[0]
	var n_in: PackedVector3Array = part[1]
	var v_out := PackedVector3Array()
	var n_out := PackedVector3Array()
	v_out.resize(v_in.size())
	n_out.resize(n_in.size())
	for i in v_in.size():
		v_out[i] = basis * v_in[i] + pos
		n_out[i] = _safe_norm(basis * n_in[i])
	return [v_out, n_out, part[2], part[3]]


static func _merge_parts(parts: Array) -> Array:
	var total_v := 0
	var total_i := 0
	for p in parts:
		var pd: Array = p
		var pv: PackedVector3Array = pd[0]
		var pi: PackedInt32Array = pd[3]
		total_v += pv.size()
		total_i += pi.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(total_v)
	norms.resize(total_v)
	uvs.resize(total_v)
	idx.resize(total_i)
	var v_off := 0
	var i_off := 0
	for p in parts:
		var pd: Array = p
		var pv: PackedVector3Array = pd[0]
		var pn: PackedVector3Array = pd[1]
		var pu: PackedVector2Array = pd[2]
		var pi: PackedInt32Array = pd[3]
		for k in pv.size():
			verts[v_off + k] = pv[k]
			norms[v_off + k] = pn[k]
			uvs[v_off + k] = pu[k]
		for k in pi.size():
			idx[i_off + k] = pi[k] + v_off
		v_off += pv.size()
		i_off += pi.size()
	return [verts, norms, uvs, idx]


func _attach_surfaces(parent: Node3D, surfaces: Array, cast_shadow: bool = true) -> MeshInstance3D:
	# surfaces: [[mat_key, part_or_array_of_parts], ...]
	var mesh := ArrayMesh.new()
	for entry in surfaces:
		var ed: Array = entry
		var mat_key := str(ed[0])
		var raw: Array = ed[1]
		var part: Array = raw if (raw.size() == 4 and raw[0] is PackedVector3Array) else _merge_parts(raw)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = part[0]
		arr[Mesh.ARRAY_NORMAL] = part[1]
		arr[Mesh.ARRAY_TEX_UV] = part[2]
		arr[Mesh.ARRAY_INDEX] = part[3]
		var s_idx := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(s_idx, _mats[mat_key])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


static func _make_node(parent: Node3D, node_name: String, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


# ---------- Скульптурные детали ----------

static func _build_barnacle(r_base: float, h: float, seed_val: float) -> Array:
	var segs := 7
	var profile := [
		Vector3(r_base * 1.12, -h * 0.30, 0.06),
		Vector3(r_base * 1.02, h * 0.20, 0.14),
		Vector3(r_base * 0.72, h * 0.72, 0.17),
		Vector3(r_base * 0.54, h * 0.98, 0.12),
		Vector3(r_base * 0.36, h * 0.90, 0.05),
		Vector3(r_base * 0.20, h * 0.30, 0.0),
	]
	var rings: Array = []
	for item in profile:
		var pr: Vector3 = item
		var ring := PackedVector3Array()
		ring.resize(segs)
		for j in segs:
			var a := TAU * float(j) / float(segs)
			var rr := pr.x * (1.0 + pr.z * cos(a * 3.0 + seed_val) + 0.05 * sin(a * 2.0 - seed_val * 1.3))
			var yy := pr.y + (0.08 * h * sin(a * 2.0 + seed_val) if pr.y > 0.0 else 0.0)
			ring[j] = Vector3(cos(a) * rr, yy, sin(a) * rr)
		rings.append(ring)
	return _build_loft(rings, true, true, true)


static func _build_barnacle_batch(specs: Array) -> Array:
	var shells: Array = []
	var cores: Array = []
	for item in specs:
		var sp: Array = item
		var pos: Vector3 = sp[0]
		var up := _safe_norm(sp[1])
		var r: float = sp[2]
		var h: float = sp[3]
		var sd: float = sp[4]
		var ref := Vector3.BACK if absf(up.z) < 0.85 else Vector3.RIGHT
		var rt := _safe_norm(up.cross(ref))
		var fw := _safe_norm(rt.cross(up))
		var basis := Basis(rt, up, fw)
		if basis.determinant() < 0.0:
			basis.x = -basis.x
		var seated := pos - up * 0.002
		shells.append(_basis_xform_part(_build_barnacle(r, h, sd), basis, seated))
		cores.append(_basis_xform_part(_build_sphere(r * 0.34, h * 0.18, r * 0.34, 6, 4), basis, seated + up * (h * 0.62)))
	return [_merge_parts(shells), _merge_parts(cores)]


static func _build_seaweed_strip(ln: float, width: float, seed_val: float) -> Array:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	for k in 6:
		var t := float(k) / 5.0
		pts.append(Vector3(sin(t * 4.2 + seed_val) * width * 0.8 * t, -ln * t, cos(t * 3.0 - seed_val) * width * 0.55 * t + 0.012 * t))
		rads.append(width * (1.0 - 0.80 * pow(t, 1.3)))
	return _build_tube(pts, rads, 4, Vector2(1.0, 0.22), true, true, false, Vector3.RIGHT)[0]


static func _build_cranium() -> Array:
	var nv := 20
	var nu := 24
	var rings: Array = []
	for iv in range(1, nv):
		var phi := -PI * 0.5 + PI * float(iv) / float(nv)
		var sp := sin(phi)
		var cp := cos(phi)
		var ring := PackedVector3Array()
		ring.resize(nu)
		for iu in nu:
			var th := TAU * float(iu) / float(nu)
			var ct := cos(th)
			var st := sin(th)
			var x := ct * cp * 0.130
			var y := sp * 0.138
			var z := st * cp * 0.132

			if y > 0.03:
				var dome := smoothstep(0.03, 0.12, y)
				x *= 1.0 + 0.04 * dome * (1.0 - 0.5 * maxf(st, 0.0))
				z -= 0.010 * dome * (1.0 - st) * 0.5

			var ax := absf(x)
			# Глубокие глазницы
			for sx: float in [-1.0, 1.0]:
				var dx := (x - sx * 0.052) / 0.034
				var dy := (y - 0.020) / 0.026
				var d2 := dx * dx + dy * dy
				if d2 < 2.8 and st > 0.30:
					var g := exp(-d2 * 1.40) * smoothstep(0.30, 0.68, st)
					z -= 0.035 * g
					y -= 0.002 * g

			# Нахмуренная надбровная дуга
			var brow_y := 0.044 + 0.020 * smoothstep(0.012, 0.072, ax) - 0.012 * smoothstep(0.072, 0.118, ax)
			var dy_b := (y - brow_y) / 0.017
			var dx_b := ax / 0.104
			if dy_b * dy_b < 4.0 and dx_b < 1.3 and st > 0.30:
				var bg := exp(-dy_b * dy_b * 1.2) * (1.0 - smoothstep(0.75, 1.2, dx_b)) * smoothstep(0.30, 0.72, st)
				z += 0.019 * bg

			# Широкая переносица и складка межбровья
			if ax < 0.034 and y > -0.040 and y < 0.050 and st > 0.55:
				var nf := smoothstep(0.55, 0.85, st)
				z += 0.012 * exp(-pow(ax / 0.019, 2.0)) * exp(-pow((y - 0.002) / 0.036, 2.0)) * nf
				if ax < 0.012 and y > 0.020:
					z -= 0.009 * exp(-pow(ax / 0.0065, 2.0)) * smoothstep(0.020, 0.044, y)

			# Ноздри
			for sx: float in [-1.0, 1.0]:
				var dxn := (x - sx * 0.016) / 0.0075
				var dyn := (y + 0.024) / 0.011
				if dxn * dxn + dyn * dyn < 2.2 and st > 0.65:
					z -= 0.014 * exp(-(dxn * dxn + dyn * dyn) * 1.55)

			# Мясистые щёчные мешки
			for sx: float in [-1.0, 1.0]:
				var dxc := (x - sx * 0.095) / 0.046
				var dyc := (y + 0.024) / 0.040
				if dxc * dxc + dyc * dyc < 2.8 and st > -0.15:
					var cg := exp(-(dxc * dxc + dyc * dyc) * 1.05) * smoothstep(-0.15, 0.45, st)
					x += sx * 0.010 * cg
					z += 0.011 * cg
					y -= 0.007 * cg

			# Валик над щупальцами усов
			if y > -0.108 and y < -0.032 and st > 0.15:
				var mf := exp(-pow((y + 0.062) / 0.027, 2.0)) * smoothstep(0.15, 0.65, st)
				z += (0.012 + 0.005 * cos(x * 82.0)) * mf
				x *= 1.0 + 0.06 * mf

			# Скрытая пасть (открывается при плевке)
			if ax < 0.030 and y > -0.088 and y < -0.048 and st > 0.65:
				z -= 0.020 * exp(-pow(ax / 0.019, 2.0) - pow((y + 0.066) / 0.015, 2.0))

			if y < -0.075:
				var jt := smoothstep(-0.075, -0.136, y)
				x *= 1.0 - 0.24 * jt
				z *= 1.0 - 0.20 * jt

			var bump := 0.0020 * sin(th * 5.0 + phi * 4.0) * cos(th * 3.0 - phi * 6.0)
			ring[iu] = Vector3(x + ct * bump, y, z + st * bump)
		rings.append(ring)
	return _build_loft(rings, true, true, true)


static func _build_eyelid(r: float = 0.022, start_phi: float = 0.18, end_phi: float = PI * 0.54) -> Array:
	var nu := 12
	var nv := 5
	var thick := 0.0044
	var outer: Array = []
	var inner: Array = []
	for iv in range(nv + 1):
		var phi := lerpf(start_phi, end_phi, float(iv) / float(nv))
		var cp := cos(phi)
		var sp := sin(phi)
		var ro := PackedVector3Array()
		var ri := PackedVector3Array()
		ro.resize(nu)
		ri.resize(nu)
		for iu in nu:
			var u := float(iu) / float(nu - 1)
			var th := PI * (0.05 + 0.90 * u)
			var ct := cos(th)
			var st := sin(th)
			var corner := pow(sin(u * PI), 0.35)
			var r_o := r + thick * corner
			var r_i := r * 0.95
			ro[iu] = Vector3(ct * cp * r_o * 1.12, sp * r_o, st * cp * r_o)
			ri[iu] = Vector3(ct * cp * r_i * 1.12, sp * r_i, st * cp * r_i)
		outer.append(ro)
		inner.append(ri)
	var rings: Array = outer.duplicate()
	for iv in range(nv, -1, -1):
		rings.append(inner[iv])
	var part := _build_loft(rings, false, false, false, true)
	var norms: PackedVector3Array = part[1]
	var idx: PackedInt32Array = part[3]
	var mid_i := int(nv * 0.5) * nu + int(nu * 0.5)
	if norms[mid_i].z < 0.0:
		_flip_part(norms, idx)
	return part


static func _brim_point(th: float, u: float) -> Vector3:
	var alpha := th - PI * 0.5
	var a_norm := fposmod(alpha + PI, TAU) - PI
	var lim := deg_to_rad(108.0)
	var phi3: float
	if absf(a_norm) <= lim:
		phi3 = PI * (2.0 / 3.0) * (a_norm / lim)
	else:
		var s := 1.0 if a_norm > 0.0 else -1.0
		phi3 = s * (PI * (2.0 / 3.0) + PI * (1.0 / 3.0) * ((absf(a_norm) - lim) / deg_to_rad(72.0)))
	var c3 := cos(3.0 * phi3)
	var corner := smoothstep(-0.20, 1.0, c3)
	var fold := smoothstep(0.30, -1.0, c3)
	var front_w := smoothstep(0.25, 0.96, cos(a_norm))
	var wing_w := smoothstep(0.10, 0.85, absf(sin(a_norm)))
	var back_w := smoothstep(0.25, 0.96, -cos(a_norm))

	var span := lerpf(0.095, 0.178, corner)
	span *= 1.0 + 0.14 * wing_w - 0.18 * front_w - 0.18 * back_w
	span += 0.008 * sin(a_norm * 5.0 + 0.6) + 0.006 * cos(a_norm * 2.0 - 0.4)
	# Небольшая боевая выемка на левом крыле
	span -= 0.020 * exp(-pow((a_norm - 1.52) / 0.09, 2.0)) * smoothstep(0.65, 1.0, u)

	var r_mult := u - 0.30 * fold * pow(u, 2.2)
	var rx := 0.134 + span * r_mult * (1.0 + 0.08 * wing_w)
	var rz := 0.146 + span * r_mult

	var y0 := 0.005 + 0.004 * front_w + 0.004 * back_w
	var y_up := fold * (0.118 * pow(u, 1.34)) * (1.0 + 0.06 * back_w)
	var y_corner := corner * (0.004 * front_w * pow(u, 1.3) + 0.056 * wing_w * pow(u, 1.25))
	var y_sag := 0.011 * sin(a_norm + 0.3) * pow(u, 1.6)
	return Vector3(cos(th) * rx, y0 + y_up + y_corner + y_sag, sin(th) * rz)


static func _build_tricorn_hat() -> Array:
	var nv := 10
	var nu := 24
	var rings: Array = []
	for iv in nv:
		var t := float(iv) / float(nv - 1)
		var y := 0.104 * sin(t * PI * 0.46)
		var r_prof := 0.152 * pow(cos(t * PI * 0.44), 0.45)
		var ring := PackedVector3Array()
		ring.resize(nu)
		for iu in nu:
			var th := TAU * float(iu) / float(nu)
			var dent := 1.0 - 0.04 * sin(t * PI) * cos(th * 2.0 + 0.7)
			ring[iu] = Vector3(cos(th) * r_prof * dent, y, sin(th) * r_prof * 1.10 * dent)
		rings.append(ring)
	var crown := _build_loft(rings, true, true, true)

	var band_pts := PackedVector3Array()
	var band_rads := PackedFloat32Array()
	for k in nu:
		var th := TAU * float(k) / float(nu)
		band_pts.append(Vector3(cos(th) * 0.139, 0.018, sin(th) * 0.152))
		band_rads.append(0.0085)
	var band: Array = _build_tube(band_pts, band_rads, 6, Vector2(0.55, 1.5), true, true, true, Vector3.UP)[0]
	var buckle := _build_box(Vector3(0.032, 0.026, 0.012), Vector3(0.0, 0.020, 0.155))

	var nu_b := 40
	var nr_b := 6
	var thick := 0.0072
	var top_rings: Array = []
	var bot_rings: Array = []
	var rim_pts := PackedVector3Array()
	var rim_rads := PackedFloat32Array()
	for iv in range(nr_b + 1):
		var u := float(iv) / float(nr_b)
		var tr := PackedVector3Array()
		var br := PackedVector3Array()
		tr.resize(nu_b)
		br.resize(nu_b)
		for iu in nu_b:
			var th := TAU * float(iu) / float(nu_b)
			var p := _brim_point(th, u)
			var pu := _brim_point(th, minf(u + 0.025, 1.0)) - _brim_point(th, maxf(u - 0.025, 0.0))
			var pt := _brim_point(th + 0.035, u) - _brim_point(th - 0.035, u)
			var sn := _safe_norm(pt.cross(pu))
			if iv == nr_b:
				rim_pts.append(p)
				rim_rads.append(0.0068)
			tr[iu] = p + sn * (thick * 0.5)
			br[iu] = p - sn * (thick * 0.5)
		top_rings.append(tr)
		bot_rings.append(br)

	var mid_rim := PackedVector3Array()
	mid_rim.resize(nu_b)
	var top_last: PackedVector3Array = top_rings[nr_b]
	var top_prev: PackedVector3Array = top_rings[nr_b - 1]
	var bot_last: PackedVector3Array = bot_rings[nr_b]
	for j in nu_b:
		mid_rim[j] = 0.5 * (bot_last[j] + top_last[j]) + _safe_norm(top_last[j] - top_prev[j]) * (thick * 0.42)

	var brim_rings: Array = bot_rings.duplicate()
	brim_rings.append(mid_rim)
	for iv in range(nr_b, -1, -1):
		brim_rings.append(top_rings[iv])
	var brim := _build_loft(brim_rings, true, false, false, true)
	var trim: Array = _build_tube(rim_pts, rim_rads, 6, Vector2.ONE, true, true, true, Vector3.UP)[0]
	return [_merge_parts([crown, brim]), _merge_parts([band, trim, buckle])]


static func _build_crab_claw() -> Array:
	var nv := 18
	var nu := 14
	var rings: Array = []
	for i in nv:
		var t := float(i) / float(nv - 1)
		var z := t * 0.35
		var cx := -0.062 * pow(smoothstep(0.28, 1.0, t), 1.5) + 0.016 * sin(t * PI)
		var cy := 0.020 * sin(t * PI * 0.90) + 0.030 * smoothstep(0.30, 0.70, t) - 0.044 * pow(smoothstep(0.66, 1.0, t), 1.8)
		var rx: float
		var ry: float
		if t < 0.46:
			var u := t / 0.46
			rx = lerpf(0.034, 0.061, sin(u * PI * 0.62))
			ry = lerpf(0.036, 0.064, sin(u * PI * 0.60))
		else:
			var u := (t - 0.46) / 0.54
			rx = lerpf(0.051, 0.0045, pow(u, 1.15))
			ry = lerpf(0.048, 0.0045, pow(u, 1.25))
		var ring := PackedVector3Array()
		ring.resize(nu)
		for j in nu:
			var a := TAU * float(j) / float(nu)
			var ca := cos(a)
			var sa := sin(a)
			var ridge := 1.0 + 0.16 * pow(maxf(sa, 0.0), 3.0) + 0.10 * pow(maxf(ca, 0.0), 2.0)
			var bump := 1.0 + 0.04 * sin(a * 5.0 + t * 18.0) * smoothstep(0.05, 0.8, t)
			var flat := lerpf(1.0, 0.50, smoothstep(0.44, 0.65, t)) if (t > 0.44 and sa < 0.0) else 1.0
			ring[j] = Vector3(cx + ca * rx * ridge * bump, cy + sa * ry * ridge * bump * flat, z)
		rings.append(ring)
	var palm := _build_loft(rings, true, true, true, false, true)

	var teeth_u: Array = []
	for spec in [
		[0.185, -0.010, 0.014, 0.014, 0.019],
		[0.220, -0.018, 0.016, 0.013, 0.018],
		[0.252, -0.028, 0.016, 0.011, 0.016],
		[0.282, -0.040, 0.014, 0.009, 0.013],
		[0.308, -0.052, 0.010, 0.007, 0.010],
	]:
		var sd: Array = spec
		var tr: float = sd[3]
		var th: float = sd[4]
		var tooth := _build_lathe_y([Vector2(tr * 0.48, -th), Vector2(tr * 0.95, -th * 0.42), Vector2(tr, 0.0)], 7)
		teeth_u.append(_xform_part(tooth, Vector3(sd[1], sd[2], sd[0]), Vector3(0.0, 0.0, -0.12)))

	var dnv := 12
	var dnu := 12
	var drings: Array = []
	for i in dnv:
		var t := float(i) / float(dnv - 1)
		var z := t * 0.195
		var cx := -0.048 * pow(t, 1.45)
		var cy := -0.018 * sin(t * PI * 0.78) + 0.036 * pow(smoothstep(0.54, 1.0, t), 1.7)
		var rx := lerpf(0.031, 0.0040, pow(t, 1.15))
		var ry := lerpf(0.028, 0.0040, pow(t, 1.2))
		var ring := PackedVector3Array()
		ring.resize(dnu)
		for j in dnu:
			var a := TAU * float(j) / float(dnu)
			var ca := cos(a)
			var sa := sin(a)
			var bump := 1.0 + 0.05 * sin(a * 4.0 + t * 14.0)
			ring[j] = Vector3(cx + ca * rx * bump, cy + sa * ry * bump * (0.56 if sa > 0.0 else 1.12), z)
		drings.append(ring)
	var dactyl := _build_loft(drings, true, true, true, false, true)

	var teeth_d: Array = []
	for spec in [
		[0.050, -0.006, 0.007, 0.012, 0.016],
		[0.084, -0.014, 0.005, 0.011, 0.014],
		[0.116, -0.022, 0.005, 0.009, 0.012],
		[0.146, -0.032, 0.008, 0.007, 0.010],
	]:
		var sd: Array = spec
		var tr: float = sd[3]
		var th: float = sd[4]
		var tooth := _build_lathe_y([Vector2(tr, 0.0), Vector2(tr * 0.92, th * 0.45), Vector2(tr * 0.44, th)], 7)
		teeth_d.append(_xform_part(tooth, Vector3(sd[1], sd[2], sd[0])))

	return [palm, _merge_parts(teeth_u), dactyl, _merge_parts(teeth_d)]


static func _build_coat_torso() -> Array:
	var nv := 10
	var nu := 22
	var rings: Array = []
	for iv in nv:
		var t := float(iv) / float(nv - 1)
		var y := lerpf(-0.24, 0.30, t)
		var rx := 0.232 - 0.020 * sin(t * PI * 0.75) + 0.130 * pow(smoothstep(0.22, 0.94, t), 0.88) - 0.042 * smoothstep(0.88, 1.0, t)
		var rz := 0.156 + 0.040 * sin(t * PI * 0.78) - 0.020 * smoothstep(0.86, 1.0, t)
		var cz := 0.010 * sin(t * PI) - 0.014 * (1.0 - t)
		var open_ang := lerpf(0.34, 0.56, smoothstep(0.12, 0.85, t))
		var ring := PackedVector3Array()
		ring.resize(nu)
		for iu in nu:
			var u := float(iu) / float(nu - 1)
			var th := (PI * 0.5 + open_ang) + u * (TAU - 2.0 * open_ang)
			var ct := cos(th)
			var st := sin(th)
			var wrinkle := 1.0 + 0.032 * sin(th * 6.0 + t * 5.0) + 0.016 * cos(th * 11.0 - t * 8.0)
			var yy := y - 0.032 * pow(absf(ct), 2.2) * smoothstep(0.74, 1.0, t)
			ring[iu] = Vector3(ct * rx * wrinkle, yy, cz + st * rz * wrinkle)
		rings.append(ring)
	var coat := _build_loft(rings, false)

	var coat_parts: Array = [coat]
	# Плечевые заглушки, перекрывающие стык рукавов при любом подъёме рук
	for sx in [-1.0, 1.0]:
		coat_parts.append(_xform_part(_build_sphere(0.118, 0.098, 0.115, 12, 8), Vector3(sx * 0.285, 0.238, 0.005)))

	var brass_parts: Array = []
	# Лацканы с латунной окантовкой
	for sx: float in [-1.0, 1.0]:
		var lrings: Array = []
		var outer_edge := PackedVector3Array()
		var outer_rads := PackedFloat32Array()
		for iv in 8:
			var t := float(iv) / 7.0
			var y := lerpf(-0.14, 0.27, t)
			var x_in := sx * lerpf(0.072, 0.118, smoothstep(0.0, 0.9, t))
			var z_in := lerpf(0.142, 0.146, t) + 0.028 * sin(t * PI)
			var width := lerpf(0.028, 0.102, smoothstep(0.0, 0.72, t)) * (1.0 - 0.18 * smoothstep(0.80, 1.0, t))
			width -= 0.018 * exp(-pow((t - 0.68) / 0.07, 2.0))
			var row := PackedVector3Array()
			row.resize(4)
			for iu in 4:
				var u := float(iu) / 3.0
				var px := x_in + sx * width * u
				var pz := z_in + 0.012 * sin(u * PI) - 0.048 * pow(u, 1.55) * smoothstep(0.15, 1.0, t) + 0.006
				row[iu] = Vector3(px, y + 0.006 * u, pz)
			outer_edge.append(row[3])
			outer_rads.append(0.0058)
			if sx < 0.0:
				var rev := PackedVector3Array([row[3], row[2], row[1], row[0]])
				lrings.append(rev)
			else:
				lrings.append(row)
		coat_parts.append(_build_loft(lrings, false))
		brass_parts.append(_build_tube(outer_edge, outer_rads, 5)[0])

	# Высокий поднятый воротник
	var crings: Array = []
	var collar_rim := PackedVector3Array()
	var collar_rads := PackedFloat32Array()
	var ncv := 6
	var ncu := 18
	for iv in ncv:
		var t := float(iv) / float(ncv - 1)
		var y := lerpf(0.25, 0.42, t)
		var rx := lerpf(0.142, 0.205, pow(t, 1.12))
		var rz := lerpf(0.130, 0.168, pow(t, 1.12))
		var open_a := lerpf(0.64, 0.94, t)
		var ring := PackedVector3Array()
		ring.resize(ncu)
		for iu in ncu:
			var u := float(iu) / float(ncu - 1)
			var th := (PI * 0.5 + open_a) + u * (TAU - 2.0 * open_a)
			var ct := cos(th)
			var st := sin(th)
			var p := Vector3(ct * rx, y + 0.028 * maxf(-st, 0.0) * t + 0.007 * sin(th * 5.0 + 0.4) * t, 0.012 + st * rz)
			ring[iu] = p
			if iv == ncv - 1:
				collar_rim.append(p)
				collar_rads.append(0.0065)
		crings.append(ring)
	coat_parts.append(_build_loft(crings, false))
	brass_parts.append(_build_tube(collar_rim, collar_rads, 5)[0])

	# Перевязь-бандольер через правое плечо
	var sash_pts := PackedVector3Array()
	var sash_rads := PackedFloat32Array()
	for k in 11:
		var t := float(k) / 10.0
		var px := lerpf(-0.225, 0.155, t)
		var py := lerpf(0.285, -0.175, t) + 0.035 * sin(t * PI)
		var pz := lerpf(0.115, 0.185, sin(t * PI * 0.85)) + 0.012
		sash_pts.append(Vector3(px, py, pz))
		sash_rads.append(0.030 * (1.0 - 0.25 * absf(t - 0.5) * 2.0))
	brass_parts.append(_build_tube(sash_pts, sash_rads, 6, Vector2(1.0, 0.35), true, true, false, Vector3(0.35, 0.15, 0.92))[0])
	var sash_buckle := _xform_part(_build_box(Vector3(0.052, 0.042, 0.014)), Vector3(-0.032, 0.055, 0.185), Vector3(0.0, -0.55, 0.42))
	brass_parts.append(sash_buckle)

	var vest := _build_lathe_y([
		Vector2(0.192, -0.22), Vector2(0.184, -0.10), Vector2(0.202, 0.04),
		Vector2(0.214, 0.17), Vector2(0.184, 0.27), Vector2(0.118, 0.30),
	], 18, 0.01, 1.2, 0.98, 0.69)

	# Шейный платок (жабо) из 4 складок
	var crav_parts: Array = []
	var crav_specs := [
		[0.0, 0.23, 0.138, 0.088, 0.105, 0.028, 0.0],
		[-0.028, 0.17, 0.154, 0.054, 0.090, 0.022, 0.15],
		[0.028, 0.16, 0.152, 0.052, 0.095, 0.022, -0.17],
		[0.0, 0.13, 0.160, 0.048, 0.080, 0.022, 0.04],
	]
	for k in crav_specs.size():
		var cs: Array = crav_specs[k]
		var w: float = cs[3]
		var h: float = cs[4]
		var d: float = cs[5]
		var cpart := _build_lathe_y([
			Vector2(w * 0.35, -h), Vector2(w * 0.95, -h * 0.2),
			Vector2(w * 1.05, h * 0.4), Vector2(w * 0.65, h),
		], 9, 0.14, float(k) * 2.1, 1.0, d / w)
		crav_parts.append(_xform_part(cpart, Vector3(cs[0], cs[1], cs[2]), Vector3(0.10, 0.0, cs[6])))

	# 8 пуговиц жилета, цепочка и брошь
	for row_s: float in [-1.0, 1.0]:
		for bi in 4:
			var by := -0.09 + float(bi) * 0.072
			var bx := row_s * (0.042 + float(bi) * 0.007)
			var bz := 0.136 + 0.015 * sin(float(bi) / 3.0 * PI)
			var btn := _build_lathe_y([Vector2(0.010, 0.0), Vector2(0.012, 0.004), Vector2(0.008, 0.009)], 8)
			brass_parts.append(_xform_part(btn, Vector3(bx, by, bz), Vector3(PI * 0.45, row_s * 0.22, 0.0)))

	var ch_pts := PackedVector3Array()
	var ch_rads := PackedFloat32Array()
	for k in 9:
		var fk := float(k) / 8.0
		ch_pts.append(Vector3(
			lerpf(-0.044, -0.106, fk),
			-0.015 - 0.046 * sin(fk * PI),
			0.152 - 0.008 * fk + 0.008 * sin(fk * PI)
		))
		ch_rads.append(0.0038)
	brass_parts.append(_build_tube(ch_pts, ch_rads, 5)[0])

	var brooch := _build_lathe_y([Vector2(0.016, 0.0), Vector2(0.019, 0.006), Vector2(0.012, 0.013)], 9)
	brass_parts.append(_xform_part(brooch, Vector3(0.0, 0.252, 0.168), Vector3(PI * 0.42, 0.0, 0.0)))

	return [_merge_parts(coat_parts), vest, _merge_parts(crav_parts), _merge_parts(brass_parts)]


static func _build_epaulette(side: float) -> Array:
	var pts := PackedVector3Array([
		Vector3(-side * 0.055, 0.058, 0.0),
		Vector3(side * 0.008, 0.072, 0.0),
		Vector3(side * 0.072, 0.062, 0.0),
		Vector3(side * 0.112, 0.032, 0.0),
	])
	var rads := PackedFloat32Array([0.021, 0.031, 0.043, 0.035])
	var pad: Array = _build_tube(pts, rads, 9, Vector2(0.38, 1.05), true, true, false, Vector3.UP)[0]
	var brass: Array = []
	for k in 9:
		var ang := -0.88 + 1.76 * float(k) / 8.0
		var fringe := _build_lathe_y([Vector2(0.0030, -0.060), Vector2(0.0050, 0.0)], 5)
		brass.append(_xform_part(fringe, Vector3(side * 0.108, 0.020 - 0.012 * absf(ang), sin(ang) * 0.052), Vector3(0.0, 0.0, side * 0.30)))
	var arc_pts := PackedVector3Array()
	var arc_rads := PackedFloat32Array()
	for k in 8:
		var a := lerpf(-0.88, 0.88, float(k) / 7.0)
		arc_pts.append(Vector3(side * (0.096 + 0.018 * cos(a)), 0.042 - 0.012 * absf(a), sin(a) * 0.052))
		arc_rads.append(0.0085)
	brass.append(_build_tube(arc_pts, arc_rads, 6)[0])
	return [pad, _merge_parts(brass)]


static func _build_tentacle_finger() -> Array:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	for k in 9:
		var f := float(k) / 8.0
		pts.append(Vector3(0.038 * pow(f, 1.6), -0.140 * f + 0.032 * pow(f, 2.5), 0.044 * sin(f * PI * 1.15) + 0.018 * f * f))
		rads.append(lerpf(0.0115, 0.0024, pow(f, 0.78)))
	return _build_tube(pts, rads, 6, Vector2.ONE, true, true, false, Vector3.BACK)[0]


# ---------- Сборка скелетной бороды (16 щупалец, 80 костей) ----------

func _build_beard(parent_head: Node3D) -> void:
	# «Мягкая» подчелюстная масса вокруг пасти: щупальца прорастают ИЗ неё,
	# а не приклеены к голой поверхности черепа.
	var jaw_parts: Array = []
	jaw_parts.append(_xform_part(_build_sphere(0.072, 0.038, 0.030, 12, 8), Vector3(0.0, -0.052, 0.104), Vector3.ZERO))
	for sx in [-1.0, 1.0]:
		jaw_parts.append(_xform_part(_build_sphere(0.058, 0.064, 0.044, 12, 9), Vector3(sx * 0.060, -0.072, 0.090), Vector3(0.0, 0.0, sx * 0.22)))
		jaw_parts.append(_xform_part(_build_sphere(0.048, 0.056, 0.046, 10, 8), Vector3(sx * 0.102, -0.038, 0.052), Vector3(0.0, sx * 0.35, 0.0)))
	jaw_parts.append(_xform_part(_build_sphere(0.078, 0.050, 0.050, 12, 8), Vector3(0.0, -0.112, 0.088), Vector3.ZERO))
	_attach_surfaces(parent_head, [["skin", jaw_parts]])

	_skel = Skeleton3D.new()
	_skel.name = "BeardSkeleton"
	parent_head.add_child(_skel)

	var skin_parts: Array = []
	var skin_bones := PackedInt32Array()
	var skin_weights := PackedFloat32Array()
	var suck_parts: Array = []
	var suck_bones := PackedInt32Array()
	var suck_weights := PackedFloat32Array()

	var t_cnt := TENTACLE_SPECS.size()
	_tent_base.resize(t_cnt)
	_tent_tier.resize(t_cnt)
	_tent_phase.resize(t_cnt)
	_tent_freq.resize(t_cnt)
	_tent_side.resize(t_cnt)

	for ti in t_cnt:
		var sp: Array = TENTACLE_SPECS[ti]
		var root_p: Vector3 = sp[0]
		var dn := _safe_norm(sp[1])
		var ln: float = sp[2]
		var r0: float = sp[3]
		var r1: float = sp[4]
		var cx: float = sp[5]
		var cz: float = sp[6]
		var tier: int = sp[7]
		var phase: float = sp[8]
		var freq: float = sp[9]

		var pts := PackedVector3Array()
		var rads := PackedFloat32Array()
		pts.resize(TENT_RINGS)
		rads.resize(TENT_RINGS)
		for k in TENT_RINGS:
			var f := float(k) / float(TENT_RINGS - 1)
			var root_pull := -0.014 * (1.0 - smoothstep(0.0, 0.16, f))
			var sag := Vector3(0.0, -0.225 * ln * pow(f, 1.55), 0.078 * ln * sin(f * PI * 0.72))
			var wave_s := sin(f * PI * 1.85 + phase * 0.55) * pow(f, 1.18) * 1.35
			var hook := pow(smoothstep(0.42, 1.0, f), 1.45)
			pts[k] = root_p + dn * (ln * f + root_pull) + sag + Vector3(cx * (wave_s + 0.82 * hook), 0.052 * ln * hook, cz * (wave_s + 0.82 * hook))
			rads[k] = lerpf(r0, r1, pow(f, 0.74)) * (1.0 + 0.26 * exp(-pow((f - 0.06) / 0.16, 2.0)))

		var base_b := _skel.get_bone_count()
		var prev_bp := Vector3.ZERO
		for bi in BONES_PER_TENT:
			var fk := float(bi) / float(BONES_PER_TENT - 1) * float(TENT_RINGS - 1)
			var i0 := mini(int(floor(fk)), TENT_RINGS - 2)
			var bp := pts[i0].lerp(pts[i0 + 1], fk - float(i0))
			var b_idx := _skel.add_bone("t_%d_%d" % [ti, bi])
			if bi > 0:
				_skel.set_bone_parent(b_idx, base_b + bi - 1)
			var local_off := bp if bi == 0 else (bp - prev_bp)
			_skel.set_bone_rest(b_idx, Transform3D(Basis.IDENTITY, local_off))
			prev_bp = bp

		_tent_base[ti] = base_b
		_tent_tier[ti] = tier
		_tent_phase[ti] = phase
		_tent_freq[ti] = freq
		_tent_side[ti] = 1.0 if root_p.x >= 0.0 else -1.0

		var tube_res := _build_tube(pts, rads, TENT_SEGS, Vector2.ONE, true, true, false, Vector3.BACK, 2.0, 5.0)
		var t_part: Array = tube_res[0]
		var tangents: PackedVector3Array = tube_res[1]
		skin_parts.append(t_part)

		var tv: PackedVector3Array = t_part[0]
		var start_bw := skin_bones.size()
		skin_bones.resize(start_bw + tv.size() * 4)
		skin_weights.resize(start_bw + tv.size() * 4)
		for ri in TENT_RINGS:
			var bw := _tent_weight(base_b, float(ri) / float(TENT_RINGS - 1))
			for j in TENT_SEGS:
				var off := start_bw + (ri * TENT_SEGS + j) * 4
				skin_bones[off] = int(bw.x)
				skin_bones[off + 1] = int(bw.y)
				skin_weights[off] = bw.z
				skin_weights[off + 1] = bw.w
		var cap0 := start_bw + (TENT_RINGS * TENT_SEGS) * 4
		skin_bones[cap0] = base_b
		skin_weights[cap0] = 1.0
		var cap1 := cap0 + 4
		skin_bones[cap1] = base_b + BONES_PER_TENT - 1
		skin_weights[cap1] = 1.0

		# Присоски на всех видимых рядах щупалец
		if tier != 4:
			var side_s := _tent_side[ti]
			for ri in range(3, TENT_RINGS - 2):
				var f := float(ri) / float(TENT_RINGS - 1)
				var p := pts[ri]
				var r := rads[ri]
				var t_ax := tangents[ri]
				var alt := 1.0 if (ri % 2 == 0) else -1.0
				var want := _safe_norm(Vector3(-side_s * 0.44 + alt * 0.32, -0.05, 0.84))
				var out := _safe_norm(want - t_ax * want.dot(t_ax))
				var sr := r * (0.37 + 0.06 * f)
				var sh := r * 0.22
				var cup := _build_lathe_y([Vector2(sr * 0.86, 0.0), Vector2(sr * 1.12, sh * 0.65), Vector2(sr * 0.68, sh)], 6)
				var rt := _safe_norm(out.cross(t_ax))
				var fw := _safe_norm(rt.cross(out))
				var basis := Basis(rt, out, fw)
				if basis.determinant() < 0.0:
					basis.x = -basis.x
				cup = _basis_xform_part(cup, basis, p + out * (r * 0.70))
				suck_parts.append(cup)
				var cv: PackedVector3Array = cup[0]
				var cbw := _tent_weight(base_b, f)
				var c_off := suck_bones.size()
				suck_bones.resize(c_off + cv.size() * 4)
				suck_weights.resize(c_off + cv.size() * 4)
				for vi in cv.size():
					var oo := c_off + vi * 4
					suck_bones[oo] = int(cbw.x)
					suck_bones[oo + 1] = int(cbw.y)
					suck_weights[oo] = cbw.z
					suck_weights[oo + 1] = cbw.w

	_skel.reset_bone_poses()

	var beard_mesh := ArrayMesh.new()
	var m_skin := _merge_parts(skin_parts)
	var arr0 := []
	arr0.resize(Mesh.ARRAY_MAX)
	arr0[Mesh.ARRAY_VERTEX] = m_skin[0]
	arr0[Mesh.ARRAY_NORMAL] = m_skin[1]
	arr0[Mesh.ARRAY_TEX_UV] = m_skin[2]
	arr0[Mesh.ARRAY_INDEX] = m_skin[3]
	arr0[Mesh.ARRAY_BONES] = skin_bones
	arr0[Mesh.ARRAY_WEIGHTS] = skin_weights
	beard_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr0)
	beard_mesh.surface_set_material(0, _mats["beard_skin"])

	var m_suck := _merge_parts(suck_parts)
	var arr1 := []
	arr1.resize(Mesh.ARRAY_MAX)
	arr1[Mesh.ARRAY_VERTEX] = m_suck[0]
	arr1[Mesh.ARRAY_NORMAL] = m_suck[1]
	arr1[Mesh.ARRAY_TEX_UV] = m_suck[2]
	arr1[Mesh.ARRAY_INDEX] = m_suck[3]
	arr1[Mesh.ARRAY_BONES] = suck_bones
	arr1[Mesh.ARRAY_WEIGHTS] = suck_weights
	beard_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr1)
	beard_mesh.surface_set_material(1, _mats["sucker"])

	var beard_mi := MeshInstance3D.new()
	beard_mi.name = "BeardMesh"
	beard_mi.mesh = beard_mesh
	beard_mi.extra_cull_margin = 0.65
	_skel.add_child(beard_mi)
	# Узел уже в дереве сцены (_ready), поэтому скин сразу регистрируется корректно
	beard_mi.skin = _skel.create_skin_from_rest_transforms()
	beard_mi.skeleton = NodePath("..")


static func _tent_weight(base_b: int, f: float) -> Vector4:
	var pos_b := f * float(BONES_PER_TENT - 1)
	var b0 := mini(int(floor(pos_b)), BONES_PER_TENT - 2)
	var w1 := pos_b - float(b0)
	w1 = w1 * w1 * (3.0 - 2.0 * w1)
	return Vector4(float(base_b + b0), float(base_b + b0 + 1), 1.0 - w1, w1)


# ---------- Сборка полного рига ----------

func _build_rig() -> void:
	# Неподвижный деревянный капитанский стул (остаётся на месте при выпадах)
	var chair := _make_node(self, "Chair", Vector3(0.0, 0.0, -0.25))
	var cw: Array = []
	var cb: Array = []
	for sx in [-1.0, 1.0]:
		var stile := _build_lathe_y([
			Vector2(0.026, 0.22), Vector2(0.023, 0.78),
			Vector2(0.021, 1.54), Vector2(0.027, 1.58),
		], 7)
		cw.append(_xform_part(stile, Vector3(sx * 0.34, 0.0, 0.0)))
		var finial := _build_lathe_y([
			Vector2(0.020, 1.58), Vector2(0.026, 1.615),
			Vector2(0.011, 1.65), Vector2(0.004, 1.67),
		], 7)
		cb.append(_xform_part(finial, Vector3(sx * 0.34, 0.0, 0.0)))
	for spec in [[1.52, 0.072, 0.052], [1.26, 0.052, 0.015], [1.02, 0.052, 0.0]]:
		var sd: Array = spec
		var rpts := PackedVector3Array()
		var rrads := PackedFloat32Array()
		for k in 9:
			var fk := float(k) / 8.0
			rpts.append(Vector3(lerpf(-0.34, 0.34, fk), float(sd[0]) + float(sd[2]) * sin(fk * PI), -0.02 * sin(fk * PI)))
			rrads.append(float(sd[1]) * 0.5)
		cw.append(_build_tube(rpts, rrads, 6, Vector2(0.45, 1.0), true, true, false, Vector3.BACK)[0])
	for sx in [-0.17, 0.17]:
		cw.append(_build_box(Vector3(0.042, 0.56, 0.018), Vector3(sx, 1.28, -0.012)))
	var crest_w := _build_lathe_y([Vector2(0.058, 0.0), Vector2(0.062, 0.012), Vector2(0.042, 0.020)], 10)
	cw.append(_xform_part(crest_w, Vector3(0.0, 1.57, -0.015), Vector3(PI * 0.5, 0.0, 0.0)))
	var crest_b := _build_lathe_y([Vector2(0.034, 0.0), Vector2(0.036, 0.008), Vector2(0.020, 0.015)], 8)
	cb.append(_xform_part(crest_b, Vector3(0.0, 1.57, 0.002), Vector3(PI * 0.5, 0.0, 0.0)))
	_attach_surfaces(chair, [["chair", cw], ["brass", cb]])

	# Таз и полы сюртука
	_hips = _make_node(self, "Hips", BASE_HIPS_POS)
	var skirt := _build_lathe_y([
		Vector2(0.29, -0.54), Vector2(0.26, -0.22),
		Vector2(0.23, 0.0), Vector2(0.21, 0.14),
	], 14, 0.04, 0.0, 1.18, 0.82)
	_attach_surfaces(_hips, [["coat", skirt]], false)

	# Поясница и ремень
	_spine = _make_node(_hips, "Spine", Vector3(0.0, 0.16, 0.0), BASE_SPINE_ROT)
	var belt := _build_lathe_y([Vector2(0.212, -0.02), Vector2(0.218, 0.02), Vector2(0.214, 0.07)], 16, 0.0, 0.0, 1.12, 0.76)
	var buckle := _build_box(Vector3(0.088, 0.074, 0.022), Vector3(0.0, 0.025, 0.164))
	var buckle_in := _build_box(Vector3(0.052, 0.044, 0.025), Vector3(0.0, 0.025, 0.165))
	var buckle_prong := _build_box(Vector3(0.009, 0.048, 0.027), Vector3(0.0, 0.025, 0.166))
	_attach_surfaces(_spine, [["leather", [belt, buckle_in]], ["brass", [buckle, buckle_prong]]], false)

	# Грудная клетка, сюртук, жилет, жабо, балянусы
	_chest = _make_node(_spine, "Chest", Vector3(0.0, 0.28, 0.015), BASE_CHEST_ROT)
	var torso := _build_coat_torso()
	var c_barn := _build_barnacle_batch([
		[Vector3(0.18, 0.20, 0.13), Vector3(0.4, 0.3, 0.8), 0.022, 0.020, 0.3],
		[Vector3(0.21, 0.17, 0.11), Vector3(0.6, 0.2, 0.7), 0.016, 0.015, 1.4],
		[Vector3(0.16, 0.24, 0.12), Vector3(0.3, 0.4, 0.8), 0.014, 0.013, 2.7],
		[Vector3(0.15, 0.34, 0.09), Vector3(0.6, 0.4, 0.6), 0.018, 0.016, 3.8],
		[Vector3(0.18, 0.37, 0.04), Vector3(0.8, 0.4, 0.3), 0.013, 0.012, 4.9],
		[Vector3(-0.205, 0.05, 0.105), Vector3(-0.70, 0.1, 0.70), 0.015, 0.013, 5.2],
		[Vector3(-0.220, 0.02, 0.092), Vector3(-0.78, 0.0, 0.62), 0.012, 0.010, 6.1],
	])
	var chest_coat: Array = torso[0] if not (torso[0].size() == 4 and torso[0][0] is PackedVector3Array) else [torso[0]]
	chest_coat = chest_coat.duplicate()
	chest_coat.append(_build_mantle_flap(-1.0))
	chest_coat.append(_build_mantle_flap(1.0))
	var chest_brass: Array = torso[3] if not (torso[3].size() == 4 and torso[3][0] is PackedVector3Array) else [torso[3]]
	chest_brass = chest_brass.duplicate()
	for ap in _build_aiguillette():
		chest_brass.append(ap)
	chest_brass.append(_xform_part(_build_box(Vector3(0.036, 0.030, 0.012), Vector3.ZERO), Vector3(-0.01, 0.055, 0.168), Vector3(0.08, 0.0, -0.78)))
	var strap_pts := PackedVector3Array()
	var strap_rads := PackedFloat32Array()
	for k in 10:
		var fk := float(k) / 9.0
		strap_pts.append(Vector3(lerpf(-0.18, 0.16, fk), lerpf(0.24, -0.14, fk), 0.140 + 0.026 * sin(fk * PI)))
		strap_rads.append(0.020)
	var baldric: Array = _build_tube(strap_pts, strap_rads, 6, Vector2(0.28, 1.0), true, true, false, Vector3.BACK)[0]
	_attach_surfaces(_chest, [
		["coat", chest_coat], ["vest", torso[1]], ["cravat", torso[2]],
		["brass", chest_brass], ["leather", baldric], ["barnacle", c_barn[0]], ["skin_dark", c_barn[1]],
	])

	# Эполеты (на груди — плавно повторяют часть поворота плеч без разрывов)
	_ep_r = _make_node(_chest, "EpR", Vector3(-0.305, 0.255, 0.008))
	var er := _build_epaulette(-1.0)
	_attach_surfaces(_ep_r, [["coat", er[0]], ["brass", er[1]]], false)

	_ep_l = _make_node(_chest, "EpL", Vector3(0.308, 0.260, 0.008))
	var el := _build_epaulette(1.0)
	var eb := _build_barnacle_batch([
		[Vector3(0.05, 0.078, 0.018), Vector3(0.2, 0.9, 0.3), 0.024, 0.022, 1.1],
		[Vector3(0.088, 0.062, -0.010), Vector3(0.6, 0.8, -0.1), 0.018, 0.017, 2.3],
		[Vector3(0.02, 0.082, -0.020), Vector3(0.0, 0.95, -0.2), 0.015, 0.014, 3.7],
	])
	_attach_surfaces(_ep_l, [["coat", el[0]], ["brass", el[1]], ["barnacle", eb[0]], ["skin_dark", eb[1]]], false)

	# Водоросли на плече и латунный ключ на цепочке
	_kelp_chest = _make_node(_chest, "KelpChest", Vector3(0.25, 0.25, 0.09), Vector3(0.06, 0.0, 0.04))
	_attach_surfaces(_kelp_chest, [["kelp", [
		_build_seaweed_strip(0.22, 0.019, 0.5),
		_xform_part(_build_seaweed_strip(0.17, 0.015, 2.1), Vector3(0.03, 0.0, -0.02)),
		_xform_part(_build_seaweed_strip(0.15, 0.013, 4.0), Vector3(-0.02, 0.0, 0.02)),
	]]], false)

	_fob = _make_node(_chest, "Fob", Vector3(-0.106, -0.015, 0.148))
	var key_stem := _build_lathe_y([
		Vector2(0.004, -0.064), Vector2(0.004, -0.016),
		Vector2(0.013, -0.008), Vector2(0.013, 0.002), Vector2(0.006, 0.007),
	], 7)
	var key_bit := _build_box(Vector3(0.015, 0.011, 0.004), Vector3(0.009, -0.054, 0.0))
	_attach_surfaces(_fob, [["brass", [key_stem, key_bit]]], false)

	# Правая рука (-X, слева от игрока): лежит у края стола, безопасно позади свечей HP
	_sh_r = _make_node(_chest, "ShoulderR", Vector3(-0.315, 0.242, 0.006), BASE_SH_R_ROT)
	_attach_surfaces(_sh_r, [["coat", [
		_build_lathe_y([Vector2(0.060, -0.34), Vector2(0.072, -0.18), Vector2(0.088, -0.03), Vector2(0.072, 0.05)], 12, 0.045, 0.8),
		_xform_part(_build_sphere(0.064, 0.062, 0.064, 10, 6), Vector3(0.0, -0.33, 0.0)),
	]]])

	_el_r = _make_node(_sh_r, "ElbowR", Vector3(0.0, -0.33, 0.0), BASE_EL_R_ROT)
	var ctrim_pts := PackedVector3Array()
	var ctrim_rads := PackedFloat32Array()
	for k in 12:
		var a := TAU * float(k) / 12.0
		ctrim_pts.append(Vector3(cos(a) * 0.092, -0.13, sin(a) * 0.092))
		ctrim_rads.append(0.0055)
	var cuff_brass: Array = [_build_tube(ctrim_pts, ctrim_rads, 5, Vector2.ONE, true, true, true)[0]]
	for bk in 3:
		var cbtn := _build_lathe_y([Vector2(0.009, 0.0), Vector2(0.010, 0.006)], 6)
		cuff_brass.append(_xform_part(cbtn, Vector3(-0.088, -0.17 - float(bk) * 0.028, 0.018), Vector3(0.0, 0.0, PI * 0.5)))
	_attach_surfaces(_el_r, [
		["coat", [
			_build_lathe_y([Vector2(0.040, -0.26), Vector2(0.054, -0.16), Vector2(0.064, -0.02), Vector2(0.048, 0.04)], 11, 0.045, 2.2),
			_build_lathe_y([Vector2(0.058, -0.285), Vector2(0.094, -0.225), Vector2(0.090, -0.13), Vector2(0.068, -0.12)], 12, 0.035, 3.1),
		]],
		["brass", cuff_brass],
		["cravat", _build_lathe_y([Vector2(0.046, -0.312), Vector2(0.062, -0.278), Vector2(0.050, -0.255)], 10, 0.14, 1.9)],
	])

	_wr_r = _make_node(_el_r, "WristR", Vector3(0.0, -0.30, 0.0), BASE_WR_R_ROT)
	var palm := _build_lathe_y([Vector2(0.044, -0.082), Vector2(0.048, -0.042), Vector2(0.034, 0.0)], 9, 0.0, 0.0, 1.18, 0.50)
	var webs: Array = []
	for wx in [-0.020, -0.038, 0.004]:
		webs.append(_build_box(Vector3(0.016, 0.022, 0.005), Vector3(wx, -0.090, -0.002)))
	_attach_surfaces(_wr_r, [["skin", palm], ["skin_lid", webs]], false)

	var f_specs := [
		[-0.010, -0.004, 0.048, 0.042, 0.0095, -0.05],
		[-0.030, -0.008, 0.044, 0.038, 0.0088, -0.16],
		[-0.046, -0.014, 0.036, 0.030, 0.0076, -0.28],
	]
	for fi in f_specs.size():
		var fs: Array = f_specs[fi]
		var frot := Vector3(0.14, float(fs[5]), 0.0)
		var fn := _make_node(_wr_r, "FingerR%d" % fi, Vector3(fs[0], -0.080, fs[1]), frot)
		var l1: float = fs[2]
		var l2: float = fs[3]
		var fr: float = fs[4]
		var fpts := PackedVector3Array([
			Vector3.ZERO, Vector3(0.0, -l1 * 0.5, -0.006), Vector3(0.0, -l1, -0.004),
			Vector3(0.0, -(l1 + l2 * 0.6), 0.014), Vector3(0.0, -(l1 + l2), 0.036),
		])
		var frads := PackedFloat32Array([fr, fr * 0.92, fr * 0.84, fr * 0.66, fr * 0.42])
		var npts := PackedVector3Array([fpts[4], Vector3(0.0, -(l1 + l2 + 0.012), 0.052)])
		var nrads := PackedFloat32Array([fr * 0.44, fr * 0.10])
		_attach_surfaces(fn, [
			["skin", _build_tube(fpts, frads, 6, Vector2.ONE, true, true, false, Vector3.RIGHT)[0]],
			["claw_tooth", _build_tube(npts, nrads, 5, Vector2.ONE, true, true, false, Vector3.RIGHT)[0]],
		], false)
		_fingers_r.append(fn)
		_finger_base_rot.append(frot)

	var thumb_rot := Vector3(0.12, 0.55, 0.42)
	var thumb := _make_node(_wr_r, "ThumbR", Vector3(0.038, -0.042, 0.008), thumb_rot)
	_attach_surfaces(thumb, [["skin", _build_tube(
		PackedVector3Array([Vector3.ZERO, Vector3(0.006, -0.034, 0.004), Vector3(0.002, -0.066, 0.020)]),
		PackedFloat32Array([0.011, 0.009, 0.005]), 6, Vector2.ONE, true, true, false, Vector3.RIGHT
	)[0]]], false)
	_fingers_r.append(thumb)
	_finger_base_rot.append(thumb_rot)

	_tent_finger = _make_node(_wr_r, "TentFingerR", Vector3(0.016, -0.080, 0.004), Vector3(0.02, 0.16, 0.10))
	_attach_surfaces(_tent_finger, [["skin", _build_tentacle_finger()]], false)

	# Левая рука (+X, справа от игрока): массивная крабья клешня по диагонали у края стола
	_sh_l = _make_node(_chest, "ShoulderL", Vector3(0.318, 0.246, 0.006), BASE_SH_L_ROT)
	var ub := _build_barnacle_batch([
		[Vector3(0.084, -0.06, 0.035), Vector3(0.85, 0.1, 0.5), 0.020, 0.018, 4.4],
		[Vector3(0.078, -0.11, 0.045), Vector3(0.8, -0.1, 0.6), 0.014, 0.012, 5.8],
	])
	_attach_surfaces(_sh_l, [
		["coat", [
			_build_lathe_y([Vector2(0.064, -0.33), Vector2(0.075, -0.18), Vector2(0.090, -0.03), Vector2(0.072, 0.05)], 12, 0.055, 4.2),
			_xform_part(_build_sphere(0.066, 0.064, 0.066, 10, 6), Vector3(0.0, -0.32, 0.0)),
		]],
		["barnacle", ub[0]], ["skin_dark", ub[1]],
	])

	_el_l = _make_node(_sh_l, "ElbowL", Vector3(0.0, -0.32, 0.0), BASE_EL_L_ROT)
	var carp: Array = []
	for spec in [[-0.12, -0.23, 0.050, 0.062, 0.0], [-0.21, -0.31, 0.054, 0.044, 3.1]]:
		var sd: Array = spec
		carp.append(_build_lathe_y([
			Vector2(sd[3], sd[1]), Vector2(float(sd[2]) * 1.12, (float(sd[0]) + float(sd[1])) * 0.5), Vector2(sd[2], sd[0]),
		], 11, 0.065, float(sd[4]), 1.12, 0.95))
	var spines: Array = []
	for spec in [[-0.16, 0.011, 0.028], [-0.21, 0.010, 0.025], [-0.26, 0.008, 0.020]]:
		var sd: Array = spec
		var spine_p := _build_lathe_y([Vector2(sd[1], 0.0), Vector2(float(sd[1]) * 0.2, sd[2])], 6)
		spines.append(_xform_part(spine_p, Vector3(0.056, sd[0], -0.01), Vector3(0.0, 0.0, -1.25)))
	_attach_surfaces(_el_l, [
		["coat", _build_lathe_y([Vector2(0.074, -0.15), Vector2(0.068, -0.06), Vector2(0.066, 0.03)], 11, 0.14, 5.5)],
		["claw", carp], ["claw_tooth", spines],
	])

	_wr_l = _make_node(_el_l, "WristL", Vector3(0.0, -0.30, 0.0), BASE_WR_L_ROT)
	var claw := _build_crab_claw()
	var clb := _build_barnacle_batch([
		[Vector3(0.026, 0.070, 0.088), Vector3(0.35, 0.9, 0.15), 0.020, 0.018, 0.9],
		[Vector3(0.050, 0.054, 0.118), Vector3(0.65, 0.72, 0.2), 0.015, 0.014, 2.2],
		[Vector3(0.004, 0.072, 0.128), Vector3(0.05, 0.96, 0.22), 0.013, 0.012, 4.1],
		[Vector3(-0.014, 0.064, 0.068), Vector3(-0.25, 0.92, -0.1), 0.015, 0.014, 5.7],
	])
	var hcap := _xform_part(_build_sphere(0.032, 0.028, 0.024, 8, 6), Vector3(-0.016, -0.024, 0.142))
	var claw_teeth: Array = claw[1] if not (claw[1].size() == 4 and claw[1][0] is PackedVector3Array) else [claw[1]]
	claw_teeth = claw_teeth.duplicate()
	for cspec in [[0.055, 0.052, 0.016], [0.092, 0.068, 0.020], [0.132, 0.072, 0.019], [0.172, 0.066, 0.015], [0.210, 0.058, 0.012]]:
		var cd: Array = cspec
		var sp := _build_lathe_y([Vector2(0.0085, 0.0), Vector2(0.0020, cd[2])], 5)
		claw_teeth.append(_xform_part(sp, Vector3(0.008, cd[1], cd[0]), Vector3(0.28, 0.0, -0.18)))
	_attach_surfaces(_wr_l, [
		["claw", claw[0]], ["claw_tooth", claw_teeth],
		["barnacle", clb[0]], ["skin_dark", [clb[1], hcap]],
	])

	_pincer = _make_node(_wr_l, "ClawPincer", Vector3(-0.018, -0.030, 0.148), Vector3(BASE_PINCER_X, 0.0, 0.0))
	_attach_surfaces(_pincer, [["claw", claw[2]], ["claw_tooth", claw[3]]])

	# Шея и голова
	_neck = _make_node(_chest, "Neck", Vector3(0.0, 0.34, 0.040), BASE_NECK_ROT)
	_attach_surfaces(_neck, [["skin", _build_lathe_y([Vector2(0.098, -0.06), Vector2(0.080, 0.06), Vector2(0.074, 0.16)], 12, 0.055, 1.5)]], false)

	_head = _make_node(_neck, "Head", BASE_HEAD_POS, BASE_HEAD_ROT)
	var hdark: Array = []
	for sx in [-1.0, 1.0]:
		hdark.append(_xform_part(_build_sphere(0.0215, 0.0165, 0.0085, 10, 6), Vector3(sx * 0.051, 0.017, 0.100), Vector3(0.0, -sx * 0.26, 0.0)))
		hdark.append(_xform_part(_build_sphere(0.0055, 0.0085, 0.0050, 6, 5), Vector3(sx * 0.016, -0.020, 0.128), Vector3(0.0, 0.0, sx * 0.22)))
	hdark.append(_xform_part(_build_sphere(0.026, 0.018, 0.011, 8, 6), Vector3(0.0, -0.066, 0.114)))
	var fb := _build_barnacle_batch([
		[Vector3(-0.100, 0.014, 0.068), Vector3(-0.75, 0.25, 0.6), 0.014, 0.012, 0.4],
		[Vector3(-0.110, 0.000, 0.052), Vector3(-0.85, 0.1, 0.5), 0.011, 0.009, 1.9],
		[Vector3(0.098, 0.032, 0.062), Vector3(0.72, 0.45, 0.52), 0.012, 0.010, 3.3],
	])
	hdark.append(fb[1])
	var maw_teeth: Array = []
	for k in 6:
		var a := float(k) * PI / 3.0 + 0.25
		var tx := cos(a) * 0.017
		var ty := -0.066 + sin(a) * 0.011
		var mt := _build_lathe_y([Vector2(0.0038, 0.0), Vector2(0.0012, 0.014)], 5)
		maw_teeth.append(_xform_part(mt, Vector3(tx, ty, 0.124), Vector3(0.95, 0.0, a + PI * 0.5)))
	var furrows: Array = []
	for sx in [-1.0, 1.0]:
		var fpts := PackedVector3Array([Vector3(sx * 0.008, 0.026, 0.125), Vector3(sx * 0.012, 0.044, 0.130), Vector3(sx * 0.016, 0.056, 0.126)])
		furrows.append(_build_tube(fpts, PackedFloat32Array([0.0022, 0.0034, 0.0022]), 5, Vector2.ONE, true, true, false, Vector3.RIGHT)[0])
	_attach_surfaces(_head, [
		["skin", _build_cranium()], ["skin_lid", furrows],
		["beak_tooth", maw_teeth], ["barnacle", fb[0]], ["skin_dark", hdark],
	])

	# Дыхательный сифон на левой стороне головы
	_siphon = _make_node(_head, "Siphon", Vector3(0.112, -0.016, 0.008), BASE_SIPHON_ROT)
	# Серьга-кольцо у основания сифона
	var hoop_pts := PackedVector3Array()
	var hoop_rads := PackedFloat32Array()
	for k in 13:
		var ha := TAU * float(k) / 12.0
		hoop_pts.append(Vector3(0.012 * cos(ha), -0.030 - 0.026 * sin(ha), 0.004 + 0.026 * cos(ha) * 0.55))
		hoop_rads.append(0.0038)
	hoop_pts.append(Vector3(0.012, -0.030, 0.004))
	hoop_rads.append(0.0038)
	_attach_surfaces(_siphon, [["brass", [_build_tube(hoop_pts, hoop_rads, 6)[0]]]], false)
	var sph_tube: Array = _build_tube(
		PackedVector3Array([Vector3.ZERO, Vector3(0.015, 0.002, 0.006), Vector3(0.030, -0.003, 0.010), Vector3(0.040, -0.009, 0.012)]),
		PackedFloat32Array([0.025, 0.020, 0.016, 0.021]), 10, Vector2(1.0, 1.18), true, true, false, Vector3.UP
	)[0]
	var sph_hole := _xform_part(_build_sphere(0.012, 0.014, 0.008, 7, 5), Vector3(0.040, -0.009, 0.012))
	_attach_surfaces(_siphon, [["skin", sph_tube], ["skin_dark", sph_hole]], false)

	# Глаза со светящейся радужкой, точечными зрачками, тяжёлыми веками и нахмуренными бровями
	for sx in [-1.0, 1.0]:
		var ep := _make_node(_head, "Eye", Vector3(sx * 0.052, 0.019, 0.108))
		var eye_part := _build_sphere(0.0198, 0.0198, 0.0198, 16, 12)
		var ev: PackedVector3Array = eye_part[0]
		var euv := PackedVector2Array()
		euv.resize(ev.size())
		for vi in ev.size():
			var p := ev[vi]
			if p.z > 0.0:
				euv[vi] = Vector2(clampf(0.5 + p.x / 0.0396, 0.02, 0.98), clampf(0.5 - p.y / 0.0396, 0.02, 0.98))
			else:
				euv[vi] = Vector2(0.02, 0.02)
		eye_part[2] = euv
		_attach_surfaces(ep, [["eye_glow", eye_part]], false)
		_eyes.append(ep)

		var elu := _make_node(_head, "EyelidU", Vector3(sx * 0.052, 0.019, 0.108), Vector3(BASE_EYELID_U_X, -sx * 0.18, sx * 0.22))
		_attach_surfaces(elu, [["skin_lid", _build_eyelid(0.0220, 0.18, PI * 0.54)]], false)
		_eyelids_u.append(elu)

		var ell := _make_node(_head, "EyelidL", Vector3(sx * 0.052, 0.020, 0.108), Vector3(BASE_EYELID_L_X, -sx * 0.18, sx * 0.08))
		_attach_surfaces(ell, [["skin_lid", _build_eyelid(0.0214, -PI * 0.48, -0.22)]], false)
		_eyelids_l.append(ell)

		var br := _make_node(_head, "Brow", Vector3(sx * 0.050, BASE_BROW_Y, 0.126), Vector3(0.0, -sx * 0.26, sx * 0.32))
		var btube: Array = _build_tube(
			PackedVector3Array([Vector3(-0.038, -0.006, -0.002), Vector3(-0.012, 0.006, 0.009), Vector3(0.014, 0.005, 0.008), Vector3(0.038, -0.006, -0.007)]),
			PackedFloat32Array([0.0095, 0.0145, 0.0125, 0.0085]), 7, Vector2(1.0, 0.72), true, true, false, Vector3.UP
		)[0]
		_attach_surfaces(br, [["skin_lid", btube]], false)
		_brows.append(br)

	# Скелетная борода (16 щупалец, 80 костей)
	_build_beard(_head)

	# Капитанская треуголка, сидящая вплотную над нахмуренными бровями
	_hat = _make_node(_head, "Hat", Vector3(0.0, 0.084, -0.008), BASE_HAT_ROT)
	var hat_parts := _build_tricorn_hat()
	var hb_specs: Array = []
	for spec in [
		[PI * 0.5 - 1.15, 0.58, 0.020, 0.018, 0.2],
		[PI * 0.5 - 1.32, 0.72, 0.015, 0.014, 1.5],
		[PI * 0.5 - 0.98, 0.44, 0.013, 0.012, 2.8],
		[PI * 0.5 + 0.42, 0.66, 0.014, 0.013, 4.1],
		[PI * 0.5 + 0.56, 0.52, 0.011, 0.010, 5.4],
	]:
		var sd: Array = spec
		var th: float = sd[0]
		var bp := _brim_point(th, float(sd[1])) + Vector3(0.0, 0.001, 0.0)
		hb_specs.append([bp, _safe_norm(Vector3(cos(th) * 0.4, 0.85, sin(th) * 0.4)), sd[2], sd[3], sd[4]])
	var hb := _build_barnacle_batch(hb_specs)
	var hat_mesh: Array = hat_parts[0] if not (hat_parts[0].size() == 4 and hat_parts[0][0] is PackedVector3Array) else [hat_parts[0]]
	hat_mesh = hat_mesh.duplicate()
	hat_mesh.append(_build_box(Vector3(0.016, 0.014, 0.015), Vector3(0.0, 0.020, 0.156)))
	var hat_brass: Array = hat_parts[1] if not (hat_parts[1].size() == 4 and hat_parts[1][0] is PackedVector3Array) else [hat_parts[1]]
	hat_brass = hat_brass.duplicate()
	var rosette := _build_lathe_y([Vector2(0.020, 0.0), Vector2(0.024, 0.005), Vector2(0.014, 0.010)], 9)
	hat_brass.append(_xform_part(rosette, Vector3(0.142, 0.046, 0.068), Vector3(PI * 0.42, 0.85, 0.0)))
	_attach_surfaces(_hat, [
		["hat", hat_mesh], ["brass", hat_brass],
		["barnacle", hb[0]], ["skin_dark", hb[1]],
	])

	# Изогнутое потрепанное воронье перо за левой кокардой треуголки (с живой пружинной инерцией)
	_feather = _make_node(_hat, "Feather", Vector3(0.118, 0.056, 0.048), BASE_FEATHER_ROT)
	var fp := _build_feather()
	_attach_surfaces(_feather, [["feather", fp[0]], ["feather_tip", fp[1]]], false)

	# Свисающие водоросли на правом (для зрителя) крыле шляпы
	_kelp_hat = _make_node(_hat, "KelpHat", _brim_point(PI * 0.5 - 1.66, 0.96), Vector3(0.0, 0.0, 0.06))
	_attach_surfaces(_kelp_hat, [["kelp", [
		_build_seaweed_strip(0.16, 0.015, 1.1),
		_xform_part(_build_seaweed_strip(0.12, 0.012, 3.2), Vector3(-0.015, 0.0, 0.025)),
	]]], false)


# ---------- Лёгкие вспышки частиц (одноразовые, выключены в покое) ----------
# CPU-частицы с одним общим QuadMesh: для коротких вспышек из 12–20 частиц
# это дешевле GPUParticles3D (без отдельного шейдера частиц и GPU-синхронизации).

static var _puff_mesh: QuadMesh = null
static var _puff_ramp: Gradient = null


static func _shared_puff() -> QuadMesh:
	if _puff_mesh == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.95), Color(1.0, 1.0, 1.0, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 32
		tex.height = 32
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.vertex_color_use_as_albedo = true
		sm.albedo_texture = tex
		sm.albedo_color = Color.WHITE
		sm.particles_anim_h_frames = 1
		sm.particles_anim_v_frames = 1
		_puff_mesh = QuadMesh.new()
		_puff_mesh.size = Vector2(1.0, 1.0)
		_puff_mesh.material = sm
		_puff_ramp = Gradient.new()
		_puff_ramp.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.9), Color(1.0, 1.0, 1.0, 0.0)])
		_puff_ramp.offsets = PackedFloat32Array([0.0, 1.0])
	return _puff_mesh


func _make_burst(
	parent: Node3D,
	pos: Vector3,
	amount: int,
	lifetime: float,
	explosiveness: float,
	color: Color,
	quad_size: float,
	dir: Vector3,
	spread: float,
	v_min: float,
	v_max: float,
	gravity: Vector3,
	radius: float = 0.02
) -> CPUParticles3D:
	var cp := CPUParticles3D.new()
	cp.position = pos
	cp.amount = amount
	cp.lifetime = lifetime
	cp.one_shot = true
	cp.explosiveness = explosiveness
	cp.emitting = false
	cp.local_coords = false
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cp.direction = dir
	cp.spread = spread
	cp.initial_velocity_min = v_min
	cp.initial_velocity_max = v_max
	cp.gravity = gravity
	cp.damping_min = 0.6
	cp.damping_max = 1.4
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = radius
	cp.scale_amount_min = quad_size * 0.6
	cp.scale_amount_max = quad_size * 1.35
	cp.color = color
	cp.color_ramp = _puff_ramp
	cp.mesh = _shared_puff()
	parent.add_child(cp)
	return cp


func _build_particles() -> void:
	_fx_spit = _make_burst(
		_head, Vector3(0.0, -0.066, 0.135), 18, 0.52, 0.88,
		Color(0.62, 1.0, 0.34, 0.9), 0.036,
		Vector3(0.0, -0.04, 1.0), 14.0, 2.2, 3.6, Vector3(0.0, -1.8, 0.0), 0.018
	)
	_fx_curse = _make_burst(
		_wr_r, Vector3(0.0, -0.10, 0.02), 20, 0.72, 0.35,
		Color(0.32, 0.96, 0.80, 0.72), 0.068,
		Vector3(0.0, -0.70, 0.70).normalized(), 50.0, 0.45, 1.15, Vector3(0.0, 0.25, 0.0), 0.055
	)
	_fx_guard = _make_burst(
		_wr_l, Vector3(-0.02, 0.0, 0.14), 14, 0.42, 0.92,
		Color(0.55, 0.92, 1.0, 0.78), 0.042,
		Vector3(0.0, 0.15, 1.0), 65.0, 0.45, 1.05, Vector3(0.0, -0.6, 0.0), 0.06
	)
	_fx_slam = _make_burst(
		_wr_l, Vector3(-0.02, -0.04, 0.14), 16, 0.50, 0.94,
		Color(0.46, 0.44, 0.38, 0.58), 0.075,
		Vector3(0.0, 0.35, 0.1), 82.0, 0.55, 1.35, Vector3(0.0, -0.8, 0.0), 0.07
	)
	_fx_siphon = _make_burst(
		_siphon, Vector3(0.042, -0.008, 0.012), 12, 0.62, 0.65,
		Color(0.62, 0.78, 0.76, 0.48), 0.052,
		Vector3(0.92, -0.08, 0.35).normalized(), 24.0, 0.48, 1.05, Vector3(0.0, 0.18, 0.0), 0.014
	)


static func _feather_curve(t: float) -> Vector3:
	return Vector3(0.052 * t + 0.078 * pow(t, 1.9), 0.21 * sin(t * PI * 0.62) + 0.03 * t - 0.09 * pow(t, 2.8), -0.11 * t - 0.09 * pow(t, 1.6))


static func _build_feather() -> Array:
	# Настоящее перо: стержень + два ряда бородок, загнутых к кончику,
	# с парой проплешин (перо потрёпанное, воронье).
	var pts := PackedVector3Array()
	var qrads := PackedFloat32Array()
	for k in 16:
		var t := float(k) / 15.0
		pts.append(_feather_curve(t))
		qrads.append(lerpf(0.0058, 0.0013, pow(t, 0.8)))
	var quill: Array = _build_tube(pts, qrads, 5, Vector2.ONE, true, true, false, Vector3.BACK)[0]

	var plane_n := _safe_norm(Vector3(0.55, 0.22, 0.80))
	var vane_parts: Array = []
	var core_rads := PackedFloat32Array()
	for k in 16:
		var tc := float(k) / 15.0
		core_rads.append(0.012 + 0.062 * sin(PI * clampf(0.16 + 0.84 * tc, 0.0, 1.0)) * (1.0 - 0.26 * tc))
	var vane_core: Array = _build_tube(pts, core_rads, 6, Vector2(1.0, 0.07), true, true, false, plane_n)[0]
	vane_parts.append(vane_core)
	for k in 26:
		var t := 0.09 + 0.91 * float(k) / 25.0
		var p := _feather_curve(t)
		var p_next := _feather_curve(minf(t + 0.02, 1.0))
		var p_prev := _feather_curve(maxf(t - 0.02, 0.0))
		var tan := _safe_norm(p_next - p_prev)
		var side := _safe_norm(tan.cross(plane_n))
		var barb_len := (0.018 + 0.072 * sin(PI * clampf(0.16 + 0.84 * t, 0.0, 1.0))) * (1.0 - 0.26 * t)
		for sg in [-1.0, 1.0]:
			# проплешины (перо потрёпанное)
			if (sg < 0.0 and absf(t - 0.52) < 0.030) or (sg > 0.0 and absf(t - 0.74) < 0.030):
				continue
			var d := _safe_norm(side * sg + tan * (0.88 + 0.22 * t))
			var bl := barb_len * (0.58 if (absf(t - 0.62) < 0.045 and sg > 0.0) else 1.0)
			# бородка изгибается к кончику пера (4 точки)
			var b0 := p + d * 0.002
			var b1 := p + d * (bl * 0.42) + tan * (bl * 0.30)
			var b2 := p + d * (bl * 0.78) + tan * (bl * 0.78)
			var b3 := p + d * (bl * 0.88) + tan * (bl * 1.22)
			vane_parts.append(_build_tube(
				PackedVector3Array([b0, b1, b2, b3]),
				PackedFloat32Array([0.0080, 0.0062, 0.0038, 0.0012]), 4,
				Vector2(1.0, 0.30), true, true, false, plane_n)[0])
	# кончик: короткие осколки
	for sg in [-1.0, 1.0]:
		var ptip := _feather_curve(1.0)
		var d := _safe_norm(Vector3(0.35, -0.72, -0.60) + plane_n * sg * 0.22)
		vane_parts.append(_build_tube(
			PackedVector3Array([ptip, ptip + d * 0.010, ptip + d * 0.020]),
			PackedFloat32Array([0.0038, 0.0024, 0.0010]), 4,
			Vector2(1.0, 0.30), true, true, false, plane_n)[0])
	return [vane_parts, [quill]]


static func _build_aiguillette() -> Array:
	var parts: Array = []
	for spec in [[0.13, 0.02, 0.0], [0.19, 0.05, 0.012]]:
		var sd: Array = spec
		var pts := PackedVector3Array()
		var rads := PackedFloat32Array()
		for i in 9:
			var t := float(i) / 8.0
			var x := lerpf(0.26, 0.11 - float(sd[1]) * 0.2, t)
			var y := lerpf(0.24, 0.19, t) - float(sd[0]) * sin(t * PI)
			var z := lerpf(0.06, 0.145, t) + (0.045 + float(sd[2])) * sin(t * PI)
			pts.append(Vector3(x, y, z))
			rads.append(0.0052)
		parts.append(_build_tube(pts, rads, 5, Vector2.ONE, true, true, false, Vector3.BACK)[0])
	for ap in [Vector3(0.115, 0.16, 0.155), Vector3(0.105, 0.135, 0.158)]:
		var tip := _build_lathe_y([Vector2(0.0025, -0.036), Vector2(0.0065, -0.008), Vector2(0.0045, 0.0)], 6)
		parts.append(_xform_part(tip, ap, Vector3(0.15, 0.0, 0.08)))
	return parts


static func _build_mantle_flap(side: float) -> Array:
	var rings: Array = []
	for iv in 5:
		var t := float(iv) / 4.0
		var y := lerpf(0.245, 0.09, t)
		var rx := lerpf(0.21, 0.365, pow(t, 0.82))
		var rz := lerpf(0.14, 0.18, pow(t, 0.85))
		var row := PackedVector3Array()
		row.resize(8)
		for iu in 8:
			var u := float(iu) / 7.0
			var ang := lerpf(-0.95, 0.95, u) if side > 0.0 else lerpf(PI - 0.95, PI + 0.95, u)
			var jag := -0.020 * sin(u * PI * 5.0 + side) * pow(t, 1.8)
			var idx := (7 - iu) if side < 0.0 else iu
			row[idx] = Vector3(cos(ang) * rx, y + jag - 0.03 * t, 0.005 + sin(ang) * rz)
		rings.append(row)
	return _build_loft(rings, false)


# ---------- Физическая колода, сброс, карты в руке и аналитическая IK ----------

func _build_enemy_cards() -> void:
	# Корневой узел в точных мировых координатах (компенсирует позицию и масштаб EnemyDavy, но наследует visible)
	_cards_root = Node3D.new()
	_cards_root.name = "EnemyTableCards"
	_cards_root.position = Vector3(0.0, 0.0, 1.28 / ROOT_SCALE)
	_cards_root.scale = Vector3.ONE / ROOT_SCALE
	add_child(_cards_root)

	_fx_card_slam = _make_burst(
		_cards_root, ENEMY_PLAY_POS + Vector3(0.0, 0.012, 0.0), 14, 0.42, 0.92,
		Color(0.58, 0.54, 0.44, 0.52), 0.048,
		Vector3(0.0, 0.45, 0.0), 86.0, 0.38, 0.95, Vector3(0.0, -0.75, 0.0), 0.065
	)

	_card_box_mesh = BoxMesh.new()
	_card_box_mesh.size = CARD_SIZE
	_card_plane_mesh = PlaneMesh.new()
	_card_plane_mesh.size = Vector2(CARD_SIZE.x, CARD_SIZE.z)

	_card_edge_mat = StandardMaterial3D.new()
	_card_edge_mat.albedo_color = Color(0.09, 0.13, 0.13)
	_card_edge_mat.roughness = 0.86

	_card_back_mat = StandardMaterial3D.new()
	_card_back_mat.albedo_texture = _card_art.enemy_back_texture()
	_card_back_mat.albedo_color = Color(0.84, 0.82, 0.78)
	_card_back_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_card_back_mat.roughness = 0.82
	_card_back_mat.metallic_specular = 0.28

	# Стопка колоды противника (справа-впереди от него, вдали от свечей и колоды игрока)
	_deck_node = Node3D.new()
	_deck_node.name = "EnemyDeck"
	_deck_node.position = ENEMY_DECK_POS
	_deck_node.rotation = Vector3(0.0, ENEMY_DECK_YAW, 0.0)
	_cards_root.add_child(_deck_node)

	var edge_mat := StandardMaterial3D.new()
	edge_mat.albedo_texture = _make_deck_edge_texture()
	edge_mat.albedo_color = Color(0.80, 0.76, 0.70)
	edge_mat.roughness = 0.88
	var deck_box := BoxMesh.new()
	deck_box.size = Vector3(CARD_SIZE.x * 1.01, 1.0, CARD_SIZE.z * 1.01)
	_deck_side_mesh = MeshInstance3D.new()
	_deck_side_mesh.mesh = deck_box
	_deck_side_mesh.material_override = edge_mat
	_deck_node.add_child(_deck_side_mesh)

	_deck_top_mesh = MeshInstance3D.new()
	_deck_top_mesh.mesh = _card_plane_mesh
	_deck_top_mesh.material_override = _card_back_mat
	_deck_node.add_child(_deck_top_mesh)

	_deck_label = Label3D.new()
	_deck_label.font_size = 42
	_deck_label.pixel_size = 0.0007
	_deck_label.modulate = Color(0.88, 0.82, 0.64)
	_deck_label.shaded = true
	_deck_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_deck_label.position = Vector3(0.0, 0.06, 0.095)
	_deck_node.add_child(_deck_label)

	_deck_body = StaticBody3D.new()
	_deck_body.set_meta("kind", "enemy_deck")
	var dcol := CollisionShape3D.new()
	var dshp := BoxShape3D.new()
	dshp.size = Vector3(CARD_SIZE.x + 0.02, 0.09, CARD_SIZE.z + 0.02)
	dcol.shape = dshp
	dcol.position = Vector3(0.0, 0.045, 0.0)
	_deck_body.add_child(dcol)
	_deck_node.add_child(_deck_body)

	# Стопка сброса противника
	_discard_node = Node3D.new()
	_discard_node.name = "EnemyDiscard"
	_discard_node.position = ENEMY_DISCARD_POS
	_discard_node.rotation = Vector3(0.0, ENEMY_DISCARD_YAW, 0.0)
	_cards_root.add_child(_discard_node)

	# Невидимый коллайдер для подсказки при наведении на выложенную карту
	_play_body = StaticBody3D.new()
	_play_body.set_meta("kind", "enemy_card")
	_play_body.position = ENEMY_PLAY_POS
	_play_body.rotation = Vector3(0.0, ENEMY_PLAY_YAW, 0.0)
	var pcol := CollisionShape3D.new()
	var pshp := BoxShape3D.new()
	pshp.size = Vector3(CARD_SIZE.x + 0.02, 0.03, CARD_SIZE.z + 0.02)
	pcol.shape = pshp
	pcol.position = Vector3(0.0, 0.015, 0.0)
	_play_body.add_child(pcol)
	_cards_root.add_child(_play_body)

	_update_deck_visual()
	_sync_card_colliders()


func _card_info(kind: String, data: Dictionary) -> Dictionary:
	var dmg := int(data.get("dmg", 0))
	var blk := int(data.get("block", 0))
	var pois := int(data.get("poison", 0))
	var weak := int(data.get("weak", 0))
	var vuln := int(data.get("vuln", 0))
	match kind:
		"heavy":
			return {
				"title": "СОКРУШЕНИЕ",
				"badge": str(dmg) if dmg > 0 else "!",
				"sub": "Тяжёлый удар",
				"glow": Color(1.0, 0.48, 0.18),
				"desc": "Сокрушение\nТяжёлая атака: %d урона" % dmg,
			}
		"guard":
			return {
				"title": "ПАНЦИРЬ",
				"badge": str(blk) if blk > 0 else "!",
				"sub": "Защита",
				"glow": Color(0.38, 0.78, 1.0),
				"desc": "Панцирь\nПолучает %d блока" % blk,
			}
		"curse":
			var parts: Array[String] = []
			if weak > 0:
				parts.append("Слабость %d" % weak)
			if vuln > 0:
				parts.append("Уязвим. %d" % vuln)
			var sub := ", ".join(parts) if not parts.is_empty() else "Порча"
			return {
				"title": "ПРОКЛЯТИЕ",
				"badge": "!",
				"sub": sub,
				"glow": Color(0.68, 0.40, 1.0),
				"desc": "Проклятие\nНакладывает: %s" % sub,
			}
		"spit":
			var sub_s := ("Яд %d" % pois) if pois > 0 else "Яд"
			return {
				"title": "ПЛЕВОК",
				"badge": str(dmg) if dmg > 0 else "!",
				"sub": sub_s,
				"glow": Color(0.46, 0.96, 0.34),
				"desc": "Ядовитый плевок\n%d урона, %s" % [dmg, sub_s],
			}
		_:
			return {
				"title": "УДАР",
				"badge": str(dmg) if dmg > 0 else "!",
				"sub": "Урон",
				"glow": Color(0.96, 0.36, 0.24),
				"desc": "Удар клешнёй\nНаносит %d урона" % dmg,
			}


func _make_card_label(parent: Node3D, fsize: int, px: float, py: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font_size = fsize
	l.pixel_size = 0.0006
	l.modulate = col
	l.outline_size = 6
	l.outline_modulate = Color(0.04, 0.03, 0.04)
	l.shaded = true
	l.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	l.position = Vector3((px - CARD_CW * 0.5) * CARD_PX_X, 0.0046, (py - CARD_CH * 0.5) * CARD_PX_Z)
	parent.add_child(l)
	return l


func _spawn_card_entry(kind: String, data: Dictionary, reveal_glow: bool = false) -> Dictionary:
	var node := Node3D.new()
	_cards_root.add_child(node)
	var edge := MeshInstance3D.new()
	edge.mesh = _card_box_mesh
	edge.material_override = _card_edge_mat
	node.add_child(edge)

	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.86, 0.82, 0.76)
	fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fmat.roughness = 0.84
	fmat.metallic_specular = 0.22
	var face := MeshInstance3D.new()
	face.mesh = _card_plane_mesh
	face.material_override = fmat
	face.position = Vector3(0.0, 0.0028, 0.0)
	node.add_child(face)

	var back := MeshInstance3D.new()
	back.mesh = _card_plane_mesh
	back.material_override = _card_back_mat
	back.position = Vector3(0.0, -0.0028, 0.0)
	back.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	node.add_child(back)

	var lbl_title := _make_card_label(node, 30, 32.0, 71.0, Color(0.95, 0.89, 0.74))
	var lbl_badge := _make_card_label(node, 44, 12.0, 11.0, Color(0.98, 0.90, 0.70))
	var lbl_sub := _make_card_label(node, 24, 32.0, 84.0, Color(0.84, 0.82, 0.76))

	var entry := {
		"node": node,
		"fmat": fmat,
		"lbl_title": lbl_title,
		"lbl_badge": lbl_badge,
		"lbl_sub": lbl_sub,
		"glow_col": Color(0.9, 0.5, 0.3),
		"desc": "",
	}
	_configure_card_entry(entry, kind, data, 0.25 if reveal_glow else 0.0)
	return entry


func _configure_card_entry(entry: Dictionary, kind: String, data: Dictionary, glow_energy: float) -> void:
	var info := _card_info(kind, data)
	var fmat: StandardMaterial3D = entry["fmat"]
	var tex := _card_art.enemy_texture(kind)
	fmat.albedo_texture = tex
	var gc: Color = info["glow"]
	entry["glow_col"] = gc
	entry["desc"] = str(info["desc"])
	_set_card_glow(entry, glow_energy)
	var lt: Label3D = entry["lbl_title"]
	var title := str(info["title"])
	lt.text = title
	lt.font_size = 38 if title.length() <= 6 else (32 if title.length() <= 9 else 26)
	var lb: Label3D = entry["lbl_badge"]
	lb.text = str(info["badge"])
	var ls: Label3D = entry["lbl_sub"]
	ls.text = str(info["sub"])
	ls.modulate = gc.lightened(0.35)


func _set_card_glow(entry: Dictionary, energy: float) -> void:
	if entry.is_empty():
		return
	var fmat: StandardMaterial3D = entry["fmat"]
	var on := energy > 0.01
	fmat.emission_enabled = on
	if on:
		fmat.emission = entry["glow_col"]
		fmat.emission_texture = fmat.albedo_texture
		fmat.emission_energy_multiplier = energy


func _free_card_entry(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	var n: Variant = entry.get("node", null)
	if n != null and is_instance_valid(n):
		(n as Node).queue_free()


func _deck_top_y() -> float:
	return maxf(float(_deck_count), 0.0) * DECK_STEP_Y


func _update_deck_visual() -> void:
	if _deck_side_mesh == null:
		return
	var has := _deck_count > 0
	_deck_side_mesh.visible = has
	_deck_top_mesh.visible = has
	var h := maxf(_deck_top_y(), 0.004)
	_deck_side_mesh.scale = Vector3(1.0, h, 1.0)
	_deck_side_mesh.position = Vector3(0.0, h * 0.5, 0.0)
	_deck_top_mesh.position = Vector3(0.0, h + 0.0008, 0.0)
	_deck_label.position = Vector3(0.0, h + 0.0025, 0.092)
	_deck_label.text = str(_deck_count)
	_deck_body.set_meta("desc", "Колода капитана\nОсталось карт: %d" % _deck_count)


func _sync_card_colliders() -> void:
	if _deck_body != null:
		_deck_body.collision_layer = 1 if (_card_colliders_on and not _dead) else 0
	if _play_body != null:
		_play_body.collision_layer = 1 if (_card_colliders_on and not _dead and not _played_card.is_empty()) else 0


func _consume_deck_card() -> void:
	if _deck_count > 0:
		_deck_count -= 1
	_update_deck_visual()


func _push_to_discard(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_set_card_glow(entry, 0.0)
	var n: Node3D = entry["node"]
	var idx := _discard_cards.size()
	var yaw := ENEMY_DISCARD_YAW + _rng.randf_range(-0.085, 0.085)
	var y := 1.003 + float(mini(idx, MAX_DISCARD_VISIBLE)) * 0.0044
	var ox := _rng.randf_range(-0.008, 0.008)
	var oz := _rng.randf_range(-0.008, 0.008)
	n.position = Vector3(ENEMY_DISCARD_POS.x + ox, y, ENEMY_DISCARD_POS.z + oz)
	n.basis = _card_basis(Vector3.UP, Vector3(sin(yaw), 0.0, -cos(yaw)))
	_discard_cards.append(entry)
	while _discard_cards.size() > MAX_DISCARD_VISIBLE:
		var old: Dictionary = _discard_cards.pop_front()
		_free_card_entry(old)
	for i in _discard_cards.size():
		var dn: Node3D = _discard_cards[i]["node"]
		dn.position.y = 1.003 + float(i) * 0.0044


func _reset_enemy_cards() -> void:
	if _cards_root == null:
		return
	_card_queue.clear()
	_card_task = {}
	_card_gap_t = 0.0
	_deal_pending = 0
	_deal_delay = 0.0
	for c in _hand_cards:
		_free_card_entry(c)
	_hand_cards.clear()
	for c in _discard_cards:
		_free_card_entry(c)
	_discard_cards.clear()
	for sc in _scattered_cards:
		_free_card_entry(sc)
	_scattered_cards.clear()
	_free_card_entry(_played_card)
	_played_card = {}
	_free_card_entry(_active_card)
	_active_card = {}
	_deck_count = ENEMY_DECK_SIZE
	_update_deck_visual()
	_sync_card_colliders()


func _flush_pending_cards_for_play() -> void:
	# Мгновенно завершаем незавершённые доборы/сбросы, если игрок прожал ход очень быстро
	if not _card_task.is_empty():
		var op := str(_card_task.get("op", ""))
		if op == "draw":
			if not _active_card.is_empty():
				_hand_cards.append(_active_card)
				_active_card = {}
			else:
				_consume_deck_card()
				_hand_cards.append(_spawn_card_entry("hit", {"dmg": 6}, false))
		elif op == "discard":
			if not _active_card.is_empty():
				_push_to_discard(_active_card)
				_active_card = {}
			elif not _played_card.is_empty():
				_push_to_discard(_played_card)
				_played_card = {}
		elif op == "play":
			if not _active_card.is_empty():
				_push_to_discard(_active_card)
				_active_card = {}
		elif op == "reshuffle":
			_complete_reshuffle()
		_card_task = {}
	for q in _card_queue:
		var qop := str(q.get("op", ""))
		if qop == "discard" and not _played_card.is_empty():
			_push_to_discard(_played_card)
			_played_card = {}
		elif qop == "draw" and _hand_cards.size() < ENEMY_HAND_TARGET:
			if _deck_count <= 0:
				_complete_reshuffle()
			_consume_deck_card()
			_hand_cards.append(_spawn_card_entry("hit", {"dmg": 6}, false))
		elif qop == "reshuffle":
			_complete_reshuffle()
	_card_queue.clear()
	while _deal_pending > 0 and _hand_cards.size() < ENEMY_HAND_TARGET:
		_deal_pending -= 1
		_consume_deck_card()
		_hand_cards.append(_spawn_card_entry("hit", {"dmg": 6}, false))
	_deal_pending = 0
	if not _played_card.is_empty():
		_push_to_discard(_played_card)
		_played_card = {}
	_sync_card_colliders()


func _complete_reshuffle() -> void:
	for c in _discard_cards:
		_free_card_entry(c)
	_discard_cards.clear()
	_deck_count = ENEMY_DECK_SIZE
	_update_deck_visual()


func _scatter_all_cards() -> void:
	_card_queue.clear()
	_card_task = {}
	if not _active_card.is_empty():
		_hand_cards.append(_active_card)
		_active_card = {}
	if not _played_card.is_empty():
		_push_to_discard(_played_card)
		_played_card = {}
	for i in _hand_cards.size():
		var c: Dictionary = _hand_cards[i]
		_set_card_glow(c, 0.0)
		var f := float(i) - float(_hand_cards.size() - 1) * 0.5
		c["vel"] = Vector3(f * 0.42 + _rng.randf_range(-0.14, 0.14), _rng.randf_range(0.65, 1.05), _rng.randf_range(0.10, 0.36))
		c["avel"] = Vector3(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-6.0, 6.0), _rng.randf_range(-4.0, 4.0))
		c["landed"] = false
		_scattered_cards.append(c)
	_hand_cards.clear()
	_sync_card_colliders()


func _start_fidget(kind: String) -> void:
	_fidget = kind
	_last_fidget = kind
	_fidget_t = 0.0
	_fidget_fx_fired = false
	match kind:
		"hat_tip":
			_fidget_dur = 1.65
		"peek_fan":
			_fidget_dur = 2.05
		"tease_card":
			_fidget_dur = 1.75
		"lean_stare":
			_fidget_dur = 2.35
		"claw_snap":
			_fidget_dur = 1.15
		"siphon_huff":
			_fidget_dur = 1.35
		"deck_tap":
			_fidget_dur = 1.55
		_:
			_fidget_dur = 1.40


static func _basis_from_minus_y(down_dir: Vector3, hint_fwd: Vector3) -> Basis:
	var y_ax := _safe_norm(-down_dir)
	var z_ax := hint_fwd - y_ax * hint_fwd.dot(y_ax)
	if z_ax.length_squared() < 1e-6:
		z_ax = Vector3.BACK - y_ax * y_ax.z
	if z_ax.length_squared() < 1e-6:
		z_ax = Vector3.RIGHT - y_ax * y_ax.x
	z_ax = _safe_norm(z_ax)
	var x_ax := _safe_norm(y_ax.cross(z_ax))
	z_ax = _safe_norm(x_ax.cross(y_ax))
	return Basis(x_ax, y_ax, z_ax)


static func _card_basis(face_normal: Vector3, top_dir: Vector3) -> Basis:
	var y_ax := _safe_norm(face_normal)
	var z_ax := -top_dir - y_ax * (-top_dir).dot(y_ax)
	if z_ax.length_squared() < 1e-6:
		z_ax = Vector3.BACK - y_ax * y_ax.z
	z_ax = _safe_norm(z_ax)
	var x_ax := _safe_norm(y_ax.cross(z_ax))
	z_ax = _safe_norm(x_ax.cross(y_ax))
	return Basis(x_ax, y_ax, z_ax)


static func _slerp_basis(a: Basis, b: Basis, t: float) -> Basis:
	var qa := Quaternion(a.orthonormalized())
	var qb := Quaternion(b.orthonormalized())
	return Basis(qa.slerp(qb, clampf(t, 0.0, 1.0))).orthonormalized()


func _solve_arm_ik(
	sh_node: Node3D,
	el_node: Node3D,
	wr_node: Node3D,
	grip_world: Vector3,
	wr_world_basis: Basis,
	grip_local: Vector3,
	l1: float,
	l2: float,
	pole_chest: Vector3,
	weight: float
) -> void:
	if weight <= 0.001 or not is_inside_tree():
		return
	var wr_b := wr_world_basis.orthonormalized()
	var wr_target_w := grip_world - wr_b * (grip_local * ROOT_SCALE)
	var t_local := _chest.global_transform.affine_inverse() * wr_target_w
	var s_local := sh_node.position
	var d_vec := t_local - s_local
	var raw_d := d_vec.length()
	var d := clampf(raw_d, absf(l1 - l2) + 0.01, l1 + l2 - 0.004)
	var dir_v := d_vec / maxf(raw_d, 1e-6)
	var t_end := s_local + dir_v * d
	var pv := pole_chest - s_local
	pv -= dir_v * pv.dot(dir_v)
	if pv.length_squared() < 1e-6:
		pv = Vector3.DOWN - dir_v * (-dir_v.y)
	pv = _safe_norm(pv)
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var e_local := s_local + dir_v * (l1 * cos_a) + pv * (l1 * sin_a)

	var b_sh := _basis_from_minus_y(e_local - s_local, Vector3.BACK)
	var b_el_c := _basis_from_minus_y(t_end - e_local, Vector3.BACK)
	var b_el := b_sh.transposed() * b_el_c
	sh_node.basis = _slerp_basis(sh_node.basis, b_sh, weight)
	el_node.basis = _slerp_basis(el_node.basis, b_el, weight)
	var el_w_rot := el_node.global_transform.basis.orthonormalized()
	var b_wr := el_w_rot.transposed() * wr_b
	wr_node.basis = _slerp_basis(wr_node.basis, b_wr, weight)


func _update_hand_fan_cards(tease_idx: int, tease_amt: float, dt: float) -> void:
	if _hand_cards.is_empty() or not is_inside_tree():
		return
	var wr_gt := _wr_r.global_transform
	var fan_center := wr_gt * _hand_fan_pos_local
	var fan_base := wr_gt.basis.orthonormalized() * _hand_fan_basis_local
	var cnt := _hand_cards.size()
	for i in cnt:
		var hc: Dictionary = _hand_cards[i]
		var n: Node3D = hc["node"]
		var f := float(i) - float(cnt - 1) * 0.5
		# Сглаженное положение в веере: когда карту вынимают, соседние
		# плавно съезжаются, а не перескакивают на новые места.
		var fx := lerpf(float(hc.get("fx", f)), f, 1.0 - exp(-dt * 11.0))
		hc["fx"] = fx
		var ang := fx * 0.25
		var r_card_rel := fan_base * Basis.from_euler(Vector3(0.0, 0.0, -ang), EULER_ORDER_YXZ)
		var face_n := r_card_rel * Vector3.FORWARD
		var top_d := r_card_rel * Vector3.UP
		var bc := _card_basis(face_n, top_d)
		var lift := 0.068 + (tease_amt if i == tease_idx else 0.0)
		n.position = fan_center + bc * Vector3(-fx * 0.032, fx * 0.0055, -lift)
		n.basis = bc


func _update_scattered_cards(dt: float) -> void:
	for sc in _scattered_cards:
		if bool(sc.get("landed", false)):
			continue
		var n: Node3D = sc["node"]
		var vel: Vector3 = sc["vel"]
		var avel: Vector3 = sc["avel"]
		vel.y -= 4.8 * dt
		n.position += vel * dt
		n.rotation += avel * dt
		if n.position.y <= 1.006 and n.position.z > -0.78 and n.position.z < 0.76 and absf(n.position.x) < 1.16:
			n.position.y = 1.006
			var yaw := n.rotation.y
			n.basis = _card_basis(Vector3.DOWN if cos(n.rotation.x) < 0.0 else Vector3.UP, Vector3(sin(yaw), 0.0, -cos(yaw)))
			sc["landed"] = true
		elif n.position.y <= 0.24:
			n.position.y = 0.24
			sc["landed"] = true
		else:
			sc["vel"] = vel


func _step_card_queue(dt: float) -> void:
	if _dead or _victory:
		return
	if _deal_pending > 0:
		_deal_delay -= dt
		if _deal_delay <= 0.0 and _card_task.is_empty() and _card_queue.is_empty():
			_deal_pending -= 1
			_card_queue.append({"op": "draw"})
	if _card_task.is_empty():
		# Ритмическая пауза между операциями — рука не работает как автомат.
		if _card_gap_t > 0.0:
			_card_gap_t -= dt
			return
		if not _card_queue.is_empty():
			var next_op: Dictionary = _card_queue.pop_front()
			if str(next_op.get("op", "")) == "draw" and _deck_count <= 0:
				_card_queue.push_front(next_op)
				next_op = {"op": "reshuffle"}
			_card_task = next_op
			_card_t = 0.0
			_card_stage = 0
			match str(_card_task.get("op", "")):
				"draw":
					_card_dur = 0.56
				"play":
					_card_dur = 0.80
					_pluck_valid = false
				"discard":
					_card_dur = 0.48
				"reshuffle":
					_card_dur = 0.42
				_:
					_card_task = {}


# ---------- Обновление и смешивание анимаций ----------

static func _damp_step(cur: Vector2, vel: Vector2, target: Vector2, stiffness: float, damping: float, dt: float) -> Vector4:
	var acc := (target - cur) * stiffness - vel * damping
	var nv := vel + acc * dt
	var nc := cur + nv * dt
	return Vector4(nc.x, nc.y, nv.x, nv.y)


func _process(delta: float) -> void:
	if not _built or not is_visible_in_tree():
		return
	var dt := minf(delta, 0.05)
	_time += dt
	_apply_pose(dt)


func _apply_pose(dt: float) -> void:
	var sm := 1.0 - exp(-dt * 4.5)
	var alive_f := 0.0 if _dead else 1.0
	_w_hit = lerpf(_w_hit, alive_f if _intent == "hit" else 0.0, sm)
	_w_heavy = lerpf(_w_heavy, alive_f if _intent == "heavy" else 0.0, sm)
	_w_guard = lerpf(_w_guard, alive_f if _intent == "guard" else 0.0, sm)
	_w_curse = lerpf(_w_curse, alive_f if _intent == "curse" else 0.0, sm)
	_w_spit = lerpf(_w_spit, alive_f if _intent == "spit" else 0.0, sm)
	_w_block = lerpf(_w_block, alive_f if _has_block else 0.0, sm)
	var fat_target := clampf((0.45 - _hp_ratio) / 0.40, 0.0, 1.0) * alive_f
	_w_fatigue = lerpf(_w_fatigue, fat_target, sm)

	# Дыхание (учащается при низком HP, яде и подготовке плевка)
	var breath_rate := 1.72 * (1.0 + 0.38 * _w_fatigue + 0.16 * _w_spit + (0.22 if _poison > 0 else 0.0))
	if _dead:
		breath_rate = 0.0
	_breath_phase += dt * breath_rate
	var breath := sin(_breath_phase)
	var sway := sin(_time * 0.72)

	# 1. Базовая поза
	var hips_p := BASE_HIPS_POS
	var spine_r := BASE_SPINE_ROT
	var chest_r := BASE_CHEST_ROT
	var neck_r := BASE_NECK_ROT
	var head_p := BASE_HEAD_POS
	var head_r := BASE_HEAD_ROT
	var sh_r := BASE_SH_R_ROT
	var el_r := BASE_EL_R_ROT
	var wr_r := BASE_WR_R_ROT
	var sh_l := BASE_SH_L_ROT
	var el_l := BASE_EL_L_ROT
	var wr_l := BASE_WR_L_ROT
	var pincer_x := BASE_PINCER_X
	var lid_u_off := 0.0
	var lid_u_l := 0.0
	var lid_u_r := 0.0
	var lid_l_off := 0.0
	var brow_off := 0.0
	var brow_l := 0.0
	var brow_r := 0.0
	var brow_tl := 0.0
	var brow_tr := 0.0
	var hat_off := Vector3.ZERO
	var finger_splay := 0.0
	var siphon_boost := 0.0
	var part_mouth := 0.0
	var flare := 0.0
	var whip_x := 0.0
	var look_weight := 1.0
	var claw_ik_w := 0.0
	var claw_ik_pos := Vector3.ZERO
	var claw_ik_basis := Basis.IDENTITY
	var fan_center := Vector3(-0.24, 1.30 + breath * 0.008 * alive_f, -0.78)
	var fan_tilt := 0.14
	var fan_yaw := 0.24 + sway * 0.03
	var fan_ik_target := 1.0 if (not _dead and not _hand_cards.is_empty()) else 0.0
	var tease_idx := 1 if _hand_cards.size() >= 3 else (_hand_cards.size() - 1)
	var tease_amt := 0.018 * (0.5 + 0.5 * sin(_time * 1.35)) * alive_f
	_card_look_w = 0.0

	# 2. Живое дыхание и покачивание в покое
	var idle_amp := (1.0 - (0.35 if _action != "" and not _dead else 0.0)) * alive_f
	hips_p.y += breath * (0.008 + 0.004 * _w_fatigue) * idle_amp
	spine_r.x += breath * (0.022 + 0.012 * _w_fatigue) * idle_amp
	spine_r.z += sway * 0.018 * idle_amp
	chest_r.x += breath * 0.024 * idle_amp
	chest_r.y += sin(_time * 0.53) * 0.028 * idle_amp
	head_r.x -= breath * 0.026 * idle_amp
	head_r.z += sin(_time * 0.61) * 0.032 * idle_amp
	pincer_x += (0.04 + 0.10 * maxf(sin(_time * 1.05), 0.0)) * idle_amp

	# 3. Телеграф намерений, блока, усталости и статусов
	if alive_f > 0.0:
		spine_r.x += 0.05 * _w_hit - 0.06 * _w_heavy + 0.04 * _w_guard + 0.05 * _w_spit
		spine_r.y += 0.10 * _w_heavy - 0.06 * _w_guard - 0.08 * _w_hit
		hips_p.y += 0.025 * _w_heavy - 0.022 * _w_fatigue
		hips_p.z += 0.035 * _w_hit - 0.02 * _w_heavy + 0.025 * _w_spit
		head_r.x -= 0.05 * _w_hit + 0.05 * _w_spit
		head_r.z += 0.12 * _w_curse - 0.04 * _w_heavy
		# Клешня чуть приподнимается при heavy / сводится ближе при guard или активном блоке
		var brace := clampf(_w_guard + _w_block * 0.75, 0.0, 1.0)
		sh_l += Vector3(-0.22 * _w_heavy - 0.10 * _w_hit - 0.14 * brace, -0.10 * brace, 0.12 * _w_heavy - 0.08 * brace)
		el_l += Vector3(-0.18 * _w_heavy - 0.12 * brace, -0.18 * brace, 0.0)
		pincer_x += 0.18 * _w_heavy + 0.06 * _w_hit - 0.10 * brace
		# Правая рука чуть приподнимается при curse
		sh_r += Vector3(-0.24 * _w_curse, 0.08 * _w_curse, -0.06 * _w_curse)
		el_r += Vector3(-0.12 * _w_curse, 0.0, 0.0)
		finger_splay += 0.14 * _w_curse
		part_mouth += 0.14 * _w_spit
		siphon_boost += 0.14 * _w_spit
		flare += 0.12 * _w_heavy + 0.08 * _w_curse + (0.08 if _vuln > 0 else 0.0)
		lid_u_off += 0.10 * brace + 0.12 * _w_fatigue - (0.06 if _vuln > 0 else 0.0)
		brow_off -= 0.004 * _w_heavy + 0.002 * _w_hit
		# Сутулость от усталости и лёгкая дрожь от яда
		spine_r.x += 0.08 * _w_fatigue + (0.06 if _weak > 0 else 0.0)
		chest_r.x += 0.05 * _w_fatigue
		if _weak > 0:
			pincer_x -= 0.08
			sh_l.z += 0.06
		if _poison > 0:
			var shiv := sin(_time * 19.0) * 0.006
			spine_r.z += shiv
			head_r.z -= shiv * 1.4

	# 4. Цвет и яркость глаз
	var eye_col := Color(0.56, 0.90, 0.78)
	var eye_energy := 1.25
	eye_col = eye_col.lerp(Color(0.88, 0.82, 0.52), _w_hit)
	eye_col = eye_col.lerp(Color(1.0, 0.62, 0.28), _w_heavy)
	eye_col = eye_col.lerp(Color(0.42, 0.88, 0.96), _w_guard)
	eye_col = eye_col.lerp(Color(0.32, 0.98, 0.82), _w_curse)
	eye_col = eye_col.lerp(Color(0.56, 0.98, 0.36), _w_spit)
	eye_energy += 0.10 * _w_hit + 0.28 * _w_heavy + 0.18 * _w_curse + 0.18 * _w_spit - 0.18 * _w_fatigue

	# 5. Одноразовые анимации действий (фазовые кривые без скачков)
	if _action != "":
		_action_t += dt
		var t := _action_t
		match _action:
			"intro":
				var k := 1.0 - smoothstep(0.05, 1.05, t)
				var lift := sin(smoothstep(0.0, 1.0, t) * PI)
				hips_p += Vector3(0.0, -0.15, -0.07) * k
				spine_r.x += 0.24 * k
				chest_r.x += 0.16 * k
				head_r.x -= 0.22 * k + 0.06 * lift
				lid_u_off += 0.34 * k
				eye_energy *= lerpf(0.28, 1.0, 1.0 - k)
				whip_x -= 0.16 * lift
				look_weight = 1.0 - k * 0.7
				fan_ik_target *= 1.0 - k * 0.5

			"attack":
				# 0..0.11 замах -> 0.11..0.25 резкий выпад (удар в 0.25с!) -> 0.34..0.78 возврат
				var wind := _env_trapezoid(t, 0.0, 0.09, 0.13, 0.22)
				var hit := _env_trapezoid(t, 0.10, 0.24, 0.33, 0.76)
				hips_p += Vector3(0.0, 0.02, -0.07) * wind + Vector3(0.0, 0.02, 0.22) * hit
				spine_r += Vector3(-0.08, 0.16, 0.0) * wind + Vector3(0.30, -0.26, 0.0) * hit
				chest_r += Vector3(-0.05, 0.10, 0.0) * wind + Vector3(0.16, -0.18, 0.0) * hit
				neck_r.x -= 0.18 * hit
				head_r += Vector3(0.06, -0.20, 0.0) * wind + Vector3(-0.38, 0.40, 0.0) * hit
				sh_l += Vector3(-0.36, -0.12, 0.18) * wind + Vector3(-0.92, 0.10, -0.05) * hit
				el_l += Vector3(-0.28, 0.10, 0.0) * wind + Vector3(0.62, 0.20, 0.12) * hit
				wr_l += Vector3(-0.18, -0.15, 0.10) * hit
				sh_r += Vector3(0.24, -0.20, -0.12) * hit
				pincer_x = lerpf(pincer_x + 0.38 * wind, -0.08, hit)
				flare += 0.26 * hit + 0.12 * wind
				whip_x += 0.22 * hit - 0.12 * wind
				brow_off -= 0.007 * hit
				eye_col = eye_col.lerp(Color(1.0, 0.78, 0.32), hit)
				eye_energy += 0.55 * hit
				look_weight = 1.0 - hit * 0.65

			"heavy_windup":
				var w := smoothstep(0.0, 0.38, t)
				hips_p += Vector3(0.0, 0.08, -0.06) * w
				spine_r += Vector3(-0.18, 0.28, -0.05) * w
				chest_r += Vector3(-0.10, 0.14, 0.0) * w
				head_r += Vector3(0.20, -0.34, 0.05) * w
				sh_l += Vector3(-1.35, -0.25, 0.35) * w
				el_l += Vector3(-0.55, 0.35, -0.20) * w
				wr_l += Vector3(-0.35, -0.20, 0.45) * w
				sh_r += Vector3(-0.42, 0.25, -0.32) * w
				pincer_x = lerpf(pincer_x, 0.62, w)
				flare += 0.42 * w
				whip_x -= 0.18 * w
				brow_off -= 0.006 * w
				eye_col = eye_col.lerp(Color(1.0, 0.58, 0.22), w)
				eye_energy += 0.65 * w
				look_weight = 1.0 - w * 0.7

			"heavy":
				var w := 0.0
				var slam := 0.0
				var fx_time := 0.24 if _heavy_from_windup else 0.64
				if _heavy_from_windup:
					w = 1.0 - smoothstep(0.0, 0.18, t)
					slam = _env_trapezoid(t, 0.06, 0.24, 0.36, 0.76)
				else:
					w = _env_trapezoid(t, 0.0, 0.36, 0.46, 0.60)
					slam = _env_trapezoid(t, 0.46, 0.64, 0.76, 1.13)
				if not _action_fx_fired and t >= fx_time:
					_action_fx_fired = true
					_fire_fx(_fx_slam)
				hips_p += Vector3(0.0, 0.08, -0.06) * w + Vector3(0.0, 0.01, 0.24) * slam
				spine_r += Vector3(-0.18, 0.28, -0.05) * w + Vector3(0.32, -0.14, 0.05) * slam
				chest_r += Vector3(-0.10, 0.14, 0.0) * w + Vector3(0.16, -0.08, 0.04) * slam
				neck_r.x -= 0.18 * slam
				head_r += Vector3(0.20, -0.34, 0.05) * w + Vector3(-0.38, 0.22, -0.08) * slam
				sh_l += Vector3(-1.35, -0.25, 0.35) * w + Vector3(-0.88, 0.02, -0.04) * slam
				el_l += Vector3(-0.55, 0.35, -0.20) * w + Vector3(0.56, 0.24, 0.08) * slam
				wr_l += Vector3(-0.35, -0.20, 0.45) * w + Vector3(-0.26, -0.12, 0.12) * slam
				sh_r += Vector3(-0.42, 0.25, -0.32) * w + Vector3(0.28, -0.16, -0.16) * slam
				pincer_x = lerpf(lerpf(pincer_x, 0.62, w), -0.08, slam)
				flare += 0.42 * w + 0.46 * slam
				whip_x += -0.18 * w + 0.32 * slam
				brow_off -= 0.008 * maxf(w, slam)
				eye_col = eye_col.lerp(Color(1.0, 0.56, 0.20), maxf(w, slam))
				eye_energy += 0.65 * w + 0.85 * slam
				look_weight = 1.0 - maxf(w, slam) * 0.75

			"guard":
				var g := _env_trapezoid(t, 0.0, 0.22, 0.58, 0.93)
				if not _action_fx_fired and t >= 0.20:
					_action_fx_fired = true
					_fire_fx(_fx_guard)
				hips_p.z -= 0.03 * g
				spine_r += Vector3(0.10, -0.14, 0.0) * g
				chest_r += Vector3(0.08, -0.08, 0.0) * g
				head_p.y -= 0.016 * g
				head_r += Vector3(-0.14, 0.20, -0.06) * g
				sh_l = sh_l.lerp(Vector3(-1.18, -0.22, 0.30), g)
				el_l = el_l.lerp(Vector3(-1.05, -0.82, -0.68), g)
				wr_l = wr_l.lerp(Vector3(1.18, -0.20, 0.85), g)
				sh_r += Vector3(-0.12, 0.18, -0.06) * g
				pincer_x = lerpf(pincer_x, -0.04, g)
				lid_u_off += 0.22 * g
				lid_l_off -= 0.12 * g
				eye_col = eye_col.lerp(Color(0.45, 0.94, 1.0), g)
				eye_energy += 0.60 * g
				look_weight = 1.0 - g * 0.55

			"curse":
				var c := _env_trapezoid(t, 0.0, 0.28, 0.72, 1.03)
				if not _action_fx_fired and t >= 0.26:
					_action_fx_fired = true
					_fire_fx(_fx_curse)
				hips_p.z += 0.10 * c
				spine_r += Vector3(0.12, 0.14, 0.0) * c
				head_r += Vector3(-0.18, -0.12, 0.22 + 0.05 * sin(t * 9.0)) * c
				sh_r = sh_r.lerp(Vector3(-1.25, 0.18, -0.24), c)
				el_r = el_r.lerp(Vector3(-0.78, 0.12, 0.25), c)
				wr_r = wr_r.lerp(Vector3(-0.85, 0.15, 0.22 + 0.14 * sin(t * 11.0)), c)
				finger_splay += 0.30 * c
				pincer_x = lerpf(pincer_x, 0.30, c)
				flare += 0.36 * c
				part_mouth += 0.18 * c
				eye_col = eye_col.lerp(Color(0.28, 1.0, 0.84), c)
				eye_energy += 0.80 * c
				look_weight = 1.0 - c * 0.5
				fan_ik_target = minf(fan_ik_target, 1.0 - c)

			"spit":
				var w := _env_trapezoid(t, 0.0, 0.12, 0.16, 0.24)
				var sp_f := _env_trapezoid(t, 0.13, 0.24, 0.42, 0.86)
				if not _action_fx_fired and t >= 0.23:
					_action_fx_fired = true
					_fire_fx(_fx_spit)
				hips_p.z += -0.05 * w + 0.10 * sp_f
				spine_r.x += -0.10 * w + 0.16 * sp_f
				neck_r.x += -0.08 * w - 0.14 * sp_f
				head_r.x += -0.18 * w - 0.26 * sp_f
				siphon_boost += 0.42 * maxf(w, sp_f)
				part_mouth += 0.72 * sp_f + 0.25 * w
				flare += 0.36 * sp_f + 0.18 * w
				whip_x += -0.14 * w + 0.20 * sp_f
				eye_col = eye_col.lerp(Color(0.62, 1.0, 0.30), sp_f)
				eye_energy += 0.75 * sp_f
				look_weight = 1.0 - sp_f * 0.65

			"death":
				var stag := _env_trapezoid(t, 0.0, 0.16, 0.22, 0.42)
				var d := smoothstep(0.16, 0.96, t)
				hips_p += Vector3(0.0, 0.04, -0.06) * stag + Vector3(0.0, -0.36, -0.22) * d
				spine_r += Vector3(-0.14, 0.0, -0.08) * stag + Vector3(0.28, 0.08, 0.24) * d
				chest_r += Vector3(0.24, 0.0, 0.14) * d
				head_r += Vector3(-0.22, 0.10, -0.12) * stag + Vector3(0.42, 0.0, 0.28) * d
				sh_l += Vector3(0.28, 0.0, 0.35) * d
				sh_r += Vector3(0.24, 0.0, -0.28) * d
				pincer_x = lerpf(pincer_x, 0.50, d)
				lid_u_off += 0.60 * d + 0.40 * stag
				eye_energy = lerpf(eye_energy, 0.02, d)
				flare += 0.28 * stag
				look_weight = 0.0

		if _action != "death" and t >= _action_dur:
			_action = ""
	elif _dead:
		# Остаёмся безвольно поникшим в кресле до начала следующего боя
		hips_p += Vector3(0.0, -0.36, -0.22)
		spine_r += Vector3(0.28, 0.08, 0.24)
		chest_r += Vector3(0.24, 0.0, 0.14)
		head_r += Vector3(0.42, 0.0, 0.28)
		sh_l += Vector3(0.28, 0.0, 0.35)
		sh_r += Vector3(0.24, 0.0, -0.28)
		pincer_x = 0.50
		lid_u_off += 0.60
		eye_energy = 0.02
		look_weight = 0.0

	# 6. Победа врага (медленный мрачный смех во тьме)
	if _victory and not _dead:
		_victory_t += dt
		var v := smoothstep(0.0, 0.9, _victory_t)
		var laugh := maxf(sin(_victory_t * 5.2), 0.0) * (0.5 + 0.5 * sin(_victory_t * 1.4))
		hips_p += Vector3(0.0, 0.04 + 0.015 * laugh, 0.12) * v
		spine_r += Vector3(0.16 - 0.04 * laugh, 0.0, 0.04) * v
		head_r += Vector3(-0.30 - 0.06 * laugh, -0.06, -0.14) * v
		sh_l += Vector3(-0.28, 0.12, 0.12) * v
		pincer_x = lerpf(pincer_x, 0.42, v)
		flare += (0.20 + 0.14 * laugh) * v
		part_mouth += (0.16 + 0.18 * laugh) * v
		eye_col = Color(0.66, 1.0, 0.84)
		eye_energy = 1.65 + 0.35 * laugh
		fan_ik_target = 0.0

	# 7. Аддитивное вздрагивание от удара / парирование блоком (ограничено спинкой стула)
	if _hurt_t > 0.0 and not _dead:
		_hurt_t += dt
		var dur := 0.38 if _hurt_blocked else (0.64 if _hurt_big else 0.48)
		var h := _env_trapezoid(_hurt_t, 0.0, 0.06, 0.12, dur)
		if _hurt_blocked:
			hips_p.z -= 0.03 * h
			spine_r += Vector3(-0.06, -0.08, -0.04) * h
			head_r += Vector3(-0.08, 0.10, -0.04) * h
			sh_l += Vector3(-0.26, -0.24, -0.12) * h
			el_l += Vector3(-0.22, -0.28, -0.12) * h
			pincer_x -= 0.14 * h
			lid_u_off += 0.24 * h
			eye_col = eye_col.lerp(Color(0.55, 0.96, 1.0), h)
			eye_energy += 0.40 * h
		elif _hurt_big:
			hips_p += Vector3(0.0, -0.015, -0.048) * h
			spine_r += Vector3(-0.14, 0.08 * _hurt_dir, -0.14 * _hurt_dir) * h
			chest_r += Vector3(-0.14, 0.14 * _hurt_dir, -0.10 * _hurt_dir) * h
			head_r += Vector3(-0.34, 0.34 * _hurt_dir, -0.24 * _hurt_dir) * h
			hat_off += Vector3(-0.18, 0.08 * _hurt_dir, -0.16 * _hurt_dir) * h
			sh_l += Vector3(-0.28, 0.26, 0.34) * h
			sh_r += Vector3(-0.26, -0.22, -0.30) * h
			lid_u_off -= 0.09 * h
			brow_off += 0.012 * h
			flare += 0.56 * h
			whip_x -= 0.44 * h
			fan_ik_target = minf(fan_ik_target, 1.0 - h)
		else:
			hips_p.z -= 0.045 * h
			spine_r += Vector3(-0.12, 0.0, -0.10 * _hurt_dir) * h
			chest_r += Vector3(-0.08, 0.06 * _hurt_dir, -0.06 * _hurt_dir) * h
			head_r += Vector3(-0.26, 0.24 * _hurt_dir, -0.15 * _hurt_dir) * h
			hat_off += Vector3(-0.08, 0.0, -0.08 * _hurt_dir) * h
			sh_l += Vector3(-0.16, 0.16, 0.18) * h
			sh_r += Vector3(-0.14, -0.12, -0.16) * h
			lid_u_off += 0.52 * h
			flare += 0.38 * h
			whip_x -= 0.28 * h
			fan_ik_target = minf(fan_ik_target, 1.0 - h * 0.65)
		if _hurt_t >= dur:
			_hurt_t = 0.0
			_hurt_big = false

	# 7б. Развлекательные автономные микродвижения, нетерпение и реакции на действия игрока
	var can_fidget := _player_turn and not _dead and not _victory and _action == "" and _card_task.is_empty() and _deal_pending == 0 and _react == "" and _hurt_t <= 0.0
	if can_fidget and _fidget == "":
		_turn_idle_t += dt
		_fidget_next -= dt * (1.45 if _turn_idle_t > 10.0 else 1.0)
		if _fidget_next <= 0.0:
			var pool: Array[String] = ["hat_tip", "claw_snap", "siphon_huff", "lean_stare", "deck_tap"]
			if _hand_cards.size() >= 2:
				pool.append("peek_fan")
				pool.append("tease_card")
			if _turn_idle_t > 10.0:
				pool.append("deck_tap")
				pool.append("claw_snap")
				pool.append("lean_stare")
			var pick := pool[_rng.randi_range(0, pool.size() - 1)]
			if pick == _last_fidget and pool.size() > 1:
				pick = pool[(pool.find(pick) + 1) % pool.size()]
			_start_fidget(pick)
			_fidget_next = _rng.randf_range(4.2, 7.0) if _turn_idle_t > 10.0 else _rng.randf_range(5.8, 9.6)

	if _fidget != "" and not _dead:
		_fidget_t += dt
		var ft := _fidget_t
		match _fidget:
			"hat_tip":
				var w := _env_trapezoid(ft, 0.0, 0.42, 1.10, _fidget_dur)
				var nudge := _env_trapezoid(ft, 0.38, 0.56, 1.02, 1.24)
				spine_r += Vector3(0.06, -0.06, 0.03) * w
				head_r += Vector3(-0.14, 0.08, -0.10) * w
				hat_off += Vector3(-0.16, 0.0, 0.08) * nudge
				brow_r += 0.011 * nudge
				brow_tr -= 0.22 * nudge
				lid_u_r -= 0.08 * nudge
				eye_energy += 0.35 * nudge
				if is_inside_tree():
					var hat_pt := _head.global_transform * (Vector3(0.0, 0.084, -0.008) + Vector3(0.22, 0.03 + 0.04 * nudge, 0.18))
					claw_ik_w = w
					claw_ik_pos = hat_pt
					claw_ik_basis = Basis.from_euler(Vector3(-0.55, -0.58, 0.35), EULER_ORDER_YXZ)
				pincer_x = lerpf(pincer_x, 0.02, w)
			"peek_fan":
				var w := _env_trapezoid(ft, 0.0, 0.38, 1.55, _fidget_dur)
				var scan := sin(ft * 4.4)
				head_r += Vector3(0.10, -0.14 + scan * 0.08, 0.06) * w
				brow_l += 0.009 * w
				brow_r -= 0.004 * w
				fan_center = fan_center.lerp(Vector3(-0.13, 1.47, -0.82), w)
				fan_tilt = lerpf(fan_tilt, 0.05, w)
				fan_yaw = lerpf(fan_yaw, 0.10, w)
				look_weight = 1.0 - w * 0.8
			"tease_card":
				var w := _env_trapezoid(ft, 0.0, 0.32, 1.28, _fidget_dur)
				var wig := sin(ft * 14.0) * 0.012
				hips_p.z += 0.08 * w
				head_r += Vector3(-0.06, -0.06, 0.14) * w
				brow_r += 0.014 * w
				brow_tr -= 0.28 * w
				lid_u_r -= 0.08 * w
				lid_u_l += 0.14 * w
				fan_center = fan_center.lerp(Vector3(-0.19, 1.33, -0.72), w)
				fan_tilt = lerpf(fan_tilt, 0.12, w)
				fan_yaw = lerpf(fan_yaw, 0.18, w)
				tease_amt = lerpf(tease_amt, 0.095 + wig, w)
			"lean_stare":
				var w := _env_trapezoid(ft, 0.0, 0.48, 1.75, _fidget_dur)
				hips_p += Vector3(0.0, -0.02, 0.25) * w
				spine_r += Vector3(0.28, 0.0, 0.04) * w
				chest_r += Vector3(0.16, 0.0, 0.0) * w
				neck_r.x -= 0.20 * w
				head_r += Vector3(-0.26, 0.0, -0.26) * w
				lid_u_off += 0.16 * w
				lid_l_off -= 0.10 * w
				brow_off -= 0.006 * w
				eye_energy += 0.42 * w
				fan_center = fan_center.lerp(Vector3(-0.29, 1.24, -0.68), w)
				fan_tilt = lerpf(fan_tilt, 0.24, w)
				claw_ik_w = w
				claw_ik_pos = Vector3(0.24, 1.078, -0.58)
				claw_ik_basis = Basis.from_euler(Vector3(0.18, -0.45, 0.05), EULER_ORDER_YXZ)
				pincer_x = lerpf(pincer_x, 0.06, w)
			"claw_snap":
				var w := _env_trapezoid(ft, 0.0, 0.22, 0.85, _fidget_dur)
				head_r += Vector3(-0.04, 0.04, -0.14) * w
				brow_r += 0.009 * w
				sh_l += Vector3(-0.34, -0.18, 0.10) * w
				el_l += Vector3(0.18, 0.12, 0.0) * w
				var snap1 := sin(clampf((ft - 0.26) / 0.20, 0.0, 1.0) * PI)
				var snap2 := sin(clampf((ft - 0.54) / 0.20, 0.0, 1.0) * PI)
				pincer_x = lerpf(pincer_x, 0.44 - 0.48 * maxf(snap1, snap2), w)
				flare += 0.14 * maxf(snap1, snap2)
			"siphon_huff":
				var w := _env_trapezoid(ft, 0.0, 0.28, 0.88, _fidget_dur)
				var puff := _env_trapezoid(ft, 0.30, 0.42, 0.56, 0.85)
				if not _fidget_fx_fired and ft >= 0.36:
					_fidget_fx_fired = true
					_fire_fx(_fx_siphon)
				spine_r += Vector3(-0.04 * (w - puff), 0.0, -0.05 * w)
				head_r += Vector3(0.06 * w, -0.10 * puff, 0.12 * w)
				siphon_boost += 0.65 * puff + 0.20 * w
				lid_u_off += 0.18 * w
				flare += 0.22 * puff
			"deck_tap":
				var w := _env_trapezoid(ft, 0.0, 0.28, 1.22, _fidget_dur)
				var tap := 0.0
				for ti in 3:
					var st := 0.34 + float(ti) * 0.28
					tap = maxf(tap, sin(clampf((ft - st) / 0.14, 0.0, 1.0) * PI))
				hips_p.z += 0.10 * w
				spine_r += Vector3(0.14, 0.14, 0.0) * w
				head_r += Vector3(-0.10, -0.10, -0.10) * w
				lid_u_off += 0.14 * w
				brow_r += 0.010 * w
				claw_ik_w = w
				claw_ik_pos = ENEMY_DECK_POS + Vector3(-0.04, _deck_top_y() + 0.055 - 0.036 * tap, -0.04)
				claw_ik_basis = Basis.from_euler(Vector3(0.45, 0.12, 0.12), EULER_ORDER_YXZ)
				pincer_x = lerpf(pincer_x, 0.04, w)
		if _fidget_t >= _fidget_dur:
			_fidget = ""

	if _react != "" and not _dead:
		_react_t += dt
		var rw := _env_trapezoid(_react_t, 0.0, 0.12, _react_dur * 0.55, _react_dur)
		match _react:
			"player_draw":
				head_r += Vector3(0.04, 0.10, -0.04) * rw
				brow_r += 0.009 * rw
			"player_block":
				var shake := sin(_react_t * 16.0) * 0.11 * rw
				head_r += Vector3(0.03 * rw, shake, 0.06 * rw)
				lid_u_off += 0.16 * rw
				pincer_x = lerpf(pincer_x, -0.02, sin(clampf(_react_t / 0.22, 0.0, 1.0) * PI) * 0.8)
			"player_skill":
				head_r += Vector3(-0.04, -0.04, 0.14) * rw
				brow_l -= 0.005 * rw
				brow_r += 0.008 * rw
				lid_u_l += 0.16 * rw
			"player_hurt":
				var nod := sin(clampf(_react_t / 0.35, 0.0, 1.0) * PI)
				head_r += Vector3(0.14 * nod, 0.0, -0.08 * rw)
				part_mouth += 0.18 * rw
				eye_energy += 0.38 * rw
			"candle_lost":
				if not _react_fx_fired and _react_t >= 0.42:
					_react_fx_fired = true
					_fire_fx(_fx_siphon)
				hips_p.z += 0.14 * rw
				spine_r += Vector3(0.16, -0.12, 0.0) * rw
				head_r += Vector3(-0.12, -0.10, -0.16) * rw
				eye_col = eye_col.lerp(Color(0.70, 1.0, 0.88), rw)
				eye_energy += 0.60 * rw
				var snap := sin(clampf((_react_t - 0.36) / 0.24, 0.0, 1.0) * PI)
				pincer_x = lerpf(pincer_x, 0.46 - 0.50 * snap, rw)
				part_mouth += 0.14 * rw
				flare += 0.22 * snap
		if _react_t >= _react_dur:
			_react = ""

	# 7в. Физическая хореография карт (добор, розыгрыш с переворотом и ударом, сброс, перетасовка)
	_step_card_queue(dt)
	var card_task_op := ""
	var card_task_u := 0.0
	if not _card_task.is_empty() and not _dead:
		_card_t += dt
		card_task_op = str(_card_task.get("op", ""))
		card_task_u = clampf(_card_t / maxf(_card_dur, 0.05), 0.0, 1.0)
		var u := card_task_u
		var deck_top := ENEMY_DECK_POS + Vector3(-0.04, _deck_top_y() + 0.016, -0.05)
		var deck_hover := deck_top + Vector3(0.0, 0.14, -0.02)
		var play_grip := ENEMY_PLAY_POS + Vector3(0.055, 0.062, -0.05)
		var disc_grip := ENEMY_DISCARD_POS + Vector3(0.04, 0.064 + float(mini(_discard_cards.size(), MAX_DISCARD_VISIBLE)) * 0.0044, -0.04)
		var b_deck := Basis.from_euler(Vector3(0.55, 0.18, 0.15), EULER_ORDER_YXZ)
		var b_mid := Basis.from_euler(Vector3(0.08, -0.65, 0.45), EULER_ORDER_YXZ)
		var b_pluck := Basis.from_euler(Vector3(-0.08, -0.82, 0.50), EULER_ORDER_YXZ)
		var b_rev := Basis.from_euler(Vector3(0.05, -0.48, 0.28), EULER_ORDER_YXZ)
		var b_slam := Basis.from_euler(Vector3(0.42, -0.35, 0.18), EULER_ORDER_YXZ)

		match card_task_op:
			"draw":
				var lean_d := _env_trapezoid(u, 0.0, 0.30, 0.45, 0.78)
				var lean_c := _env_trapezoid(u, 0.45, 0.68, 0.85, 1.0)
				hips_p += Vector3(0.06, -0.02, 0.19) * lean_d + Vector3(0.0, 0.0, 0.06) * lean_c
				spine_r += Vector3(0.22, 0.24, 0.04) * lean_d + Vector3(0.08, -0.06, 0.0) * lean_c
				chest_r += Vector3(0.12, 0.14, 0.03) * lean_d
				head_r += Vector3(0.06, 0.12, -0.04) * lean_d + Vector3(0.10, 0.0, 0.0) * lean_c
				fan_center = fan_center.lerp(Vector3(-0.18, 1.33, -0.74), lean_c)
				fan_yaw = lerpf(fan_yaw, 0.16, lean_c)
				fan_ik_target = 1.0 if lean_c > 0.05 else fan_ik_target
				var mid_p := Vector3(-0.02, 1.36, -0.72)
				if u >= 0.34 and _card_stage == 0:
					_card_stage = 1
					var y0 := _deck_top_y()
					_consume_deck_card()
					_active_card = _spawn_card_entry("hit", {"dmg": 6}, false)
					# карта появляется ровно на вершине колоды и плавно уходит в клешню
					var dn: Node3D = _active_card["node"]
					dn.position = ENEMY_DECK_POS + Vector3(0.0, y0 + DECK_STEP_Y * 0.5, 0.02)
					dn.basis = b_deck
					_capture_attach(dn)
				if u >= 0.82 and _card_stage < 2:
					_card_stage = 2
					if not _active_card.is_empty():
						_hand_cards.append(_active_card)
						_active_card = {}
				if u < 0.34:
					var s := smoothstep(0.0, 0.34, u)
					claw_ik_w = s
					claw_ik_pos = deck_hover.lerp(deck_top, s)
					claw_ik_basis = b_deck
					pincer_x = lerpf(pincer_x, 0.28, s)
					_card_look_w = s * 0.85
					_card_look_world = deck_top
				elif u < 0.44:
					claw_ik_w = 1.0
					claw_ik_pos = deck_top
					claw_ik_basis = b_deck
					pincer_x = 0.02
					_card_look_w = 0.85
					_card_look_world = deck_top
				elif u < 0.82:
					var s := smoothstep(0.44, 0.82, u)
					claw_ik_w = 1.0
					var arc := sin(s * PI) * 0.16
					claw_ik_pos = deck_top.lerp(mid_p, s) + Vector3(0.0, arc, 0.04 * sin(s * PI))
					claw_ik_basis = _slerp_basis(b_deck, b_mid, s)
					pincer_x = 0.02
					_card_look_w = 0.75
					_card_look_world = claw_ik_pos
				else:
					var s := smoothstep(0.82, 1.0, u)
					claw_ik_w = 1.0 - s
					claw_ik_pos = mid_p.lerp(mid_p + Vector3(0.24, -0.10, 0.08), s)
					claw_ik_basis = b_mid
					pincer_x = lerpf(0.24, pincer_x, s)
					brow_r += 0.008 * sin(s * PI)

			"play":
				var kind := str(_card_task.get("kind", "hit"))
				var data: Dictionary = _card_task.get("data", {})
				var pluck_p := _pluck_pos if _pluck_valid else Vector3(-0.14, 1.44, -0.74)
				# Пока карта в веере — точка съёма следует за ней (и с её «подкруткой»),
				# чтобы клешня брала карту ровно там, где она реально лежит.
				if card_task_u < 0.24:
					var ti := 1 if _hand_cards.size() >= 3 else (_hand_cards.size() - 1)
					if ti >= 0:
						_pluck_pos = (_hand_cards[ti]["node"] as Node3D).position
						_pluck_valid = true
						pluck_p = _pluck_pos
				var rev_p := Vector3(0.16, 1.42, -0.46)
				var lift_p := Vector3(0.18, 1.50, -0.34)
				var lean_r := _env_trapezoid(u, 0.24, 0.44, 0.62, 0.82)
				var lean_s := _env_trapezoid(u, 0.62, 0.82, 0.90, 1.0)
				hips_p += Vector3(0.0, 0.02, 0.15) * lean_r + Vector3(0.04, -0.02, 0.24) * lean_s
				spine_r += Vector3(0.16, -0.10, 0.02) * lean_r + Vector3(0.28, -0.08, 0.04) * lean_s
				chest_r += Vector3(0.08, -0.04, 0.0) * lean_r + Vector3(0.16, -0.06, 0.02) * lean_s
				neck_r.x -= 0.16 * lean_s
				head_r += Vector3(-0.14, 0.08, -0.08) * lean_r + Vector3(-0.22, 0.12, 0.0) * lean_s
				brow_r += 0.013 * lean_r
				brow_tr -= 0.26 * lean_r
				lid_u_r -= 0.08 * lean_r
				fan_center = fan_center.lerp(Vector3(-0.27, 1.24, -0.68), maxf(lean_r, lean_s))
				tease_amt = lerpf(tease_amt, 0.075, _env_trapezoid(u, 0.0, 0.14, 0.22, 0.28))
				if u >= 0.24 and _card_stage == 0:
					_card_stage = 1
					var take_i := 1 if _hand_cards.size() >= 3 else (_hand_cards.size() - 1)
					if take_i >= 0:
						_active_card = _hand_cards[take_i]
						_hand_cards.remove_at(take_i)
					else:
						_active_card = _spawn_card_entry(kind, data, true)
						var sp: Node3D = _active_card["node"]
						sp.position = Vector3(-0.14, 1.44, -0.74)
						sp.basis = b_pluck
					_configure_card_entry(_active_card, kind, data, 0.55)
					_capture_attach(_active_card["node"])
				if u >= 0.86 and _card_stage < 2:
					_card_stage = 2
					if not _active_card.is_empty():
						var pn: Node3D = _active_card["node"]
						pn.position = ENEMY_PLAY_POS
						pn.basis = _card_basis(Vector3.UP, Vector3(sin(ENEMY_PLAY_YAW), 0.0, -cos(ENEMY_PLAY_YAW)))
						_set_card_glow(_active_card, 0.16)
						_played_card = _active_card
						_active_card = {}
						_play_body.set_meta("desc", str(_played_card.get("desc", "")))
						_sync_card_colliders()
					_fire_fx(_fx_card_slam)
					card_slammed.emit(kind == "heavy")
					# «Дух» карты противника: поднимается и атакует игрока эффектом.
					CardFX.enemy_play(get_tree().current_scene, kind,
							Vector3(ENEMY_PLAY_POS.x, ENEMY_PLAY_POS.y + 0.02, ENEMY_PLAY_POS.z),
							Vector3(0.0, 1.46, 1.02))
				if u < 0.24:
					var s := smoothstep(0.0, 0.24, u)
					claw_ik_w = s
					claw_ik_pos = (pluck_p + Vector3(0.28, -0.10, 0.12)).lerp(pluck_p, s)
					claw_ik_basis = b_pluck
					pincer_x = lerpf(pincer_x, 0.28, s)
					spine_r.y -= 0.16 * s
				elif u < 0.64:
					var s := smoothstep(0.24, 0.48, u)
					var hold_bob := sin((u - 0.48) * 14.0) * 0.012 if u > 0.48 else 0.0
					claw_ik_w = 1.0
					claw_ik_pos = pluck_p.lerp(rev_p, s) + Vector3(0.0, 0.08 * sin(s * PI) + hold_bob, 0.0)
					claw_ik_basis = _slerp_basis(b_pluck, b_rev, s)
					pincer_x = 0.02
					eye_energy += 0.35 * s
					_card_look_w = 0.65 * (1.0 - s * 0.6)
					_card_look_world = claw_ik_pos
				elif u < 0.86:
					var s := clampf((u - 0.64) / 0.22, 0.0, 1.0)
					var es := s * s * s
					claw_ik_w = 1.0
					claw_ik_pos = rev_p.lerp(lift_p, sin(s * PI) * 0.55).lerp(play_grip, es)
					claw_ik_basis = _slerp_basis(b_rev, b_slam, smoothstep(0.0, 1.0, s))
					pincer_x = 0.02
					_card_look_w = 0.70
					_card_look_world = ENEMY_PLAY_POS
				else:
					var s := smoothstep(0.86, 1.0, u)
					claw_ik_w = 1.0 - s
					claw_ik_pos = play_grip.lerp(play_grip + Vector3(0.08, 0.16, -0.06), s)
					claw_ik_basis = b_slam
					pincer_x = lerpf(0.28, pincer_x, s)

			"discard":
				var lean := _env_trapezoid(u, 0.0, 0.28, 0.72, 1.0)
				hips_p.z += 0.18 * lean
				spine_r += Vector3(0.22, lerpf(-0.08, 0.24, u), 0.0) * lean
				chest_r.x += 0.12 * lean
				if u >= 0.34 and _card_stage == 0:
					_card_stage = 1
					if not _played_card.is_empty():
						_active_card = _played_card
						_played_card = {}
						_set_card_glow(_active_card, 0.0)
						_sync_card_colliders()
						_capture_attach((_active_card["node"]) as Node3D)
				if u >= 0.78 and _card_stage < 2:
					_card_stage = 2
					if not _active_card.is_empty():
						_push_to_discard(_active_card)
						_active_card = {}
				if u < 0.34:
					var s := smoothstep(0.0, 0.34, u)
					claw_ik_w = s
					claw_ik_pos = (play_grip + Vector3(0.10, 0.14, -0.06)).lerp(play_grip, s)
					claw_ik_basis = b_slam
					pincer_x = lerpf(pincer_x, 0.24, s)
				elif u < 0.78:
					var s := smoothstep(0.34, 0.78, u)
					claw_ik_w = 1.0
					claw_ik_pos = play_grip.lerp(disc_grip, s) + Vector3(0.0, 0.14 * sin(s * PI), 0.0)
					claw_ik_basis = _slerp_basis(b_slam, b_deck, s)
					pincer_x = 0.02
				else:
					var s := smoothstep(0.78, 1.0, u)
					claw_ik_w = 1.0 - s
					claw_ik_pos = disc_grip + Vector3(0.0, 0.12 * s, 0.0)
					claw_ik_basis = b_deck
					pincer_x = lerpf(0.24, pincer_x, s)

			"reshuffle":
				var lean := _env_trapezoid(u, 0.0, 0.25, 0.75, 1.0)
				hips_p.z += 0.16 * lean
				spine_r += Vector3(0.20, 0.22, 0.0) * lean
				var s := smoothstep(0.15, 0.75, u)
				for di in _discard_cards.size():
					var dn: Node3D = _discard_cards[di]["node"]
					var st := clampf(s * 1.4 - float(di) * 0.08, 0.0, 1.0)
					dn.position = ENEMY_DISCARD_POS.lerp(ENEMY_DECK_POS, st) + Vector3(0.0, 0.03 + 0.16 * sin(st * PI), 0.0)
				claw_ik_w = lean
				claw_ik_pos = disc_grip.lerp(ENEMY_DECK_POS + Vector3(-0.04, 0.085, -0.04), s) + Vector3(0.0, 0.08 * sin(s * PI), 0.0)
				claw_ik_basis = b_deck
				if u >= 0.78 and _card_stage == 0:
					_card_stage = 1
					_complete_reshuffle()

		if _card_t >= _card_dur:
			_card_gap_t = 0.18 if card_task_op == "draw" else 0.12
			_card_task = {}
			card_task_op = ""

	# 8. Аддитивная речь: слоги с разной амплитудой и микропаузами,
	# уверенные кивки, приподнятые брови — речь «в духе капитана Ливси».
	if _talk_t > 0.0 and not _dead:
		_talk_t = maxf(_talk_t - dt, 0.0)
		var env := minf(_talk_t * 2.5, 1.0)
		var st := _time * 8.2
		var syl_i := floorf(st)
		var ph := st - syl_i
		var amp := 0.30 + 0.70 * float(absi(hash(int(syl_i))) % 997) / 997.0
		if fmod(syl_i, 9.0) == 8.0 and ph > 0.45:
			amp *= 0.15
		var syl := amp * pow(sin(ph * PI), 1.5)
		part_mouth += 0.30 * syl * env
		head_r.x += 0.036 * sin(_time * 5.4) * env
		head_r.z += 0.026 * cos(_time * 3.1) * env
		head_r.y += 0.05 * sin(_time * 1.85) * env
		brow_off += 0.007 * env * (0.6 + 0.4 * sin(_time * 2.2))
		lid_u_off += 0.05 * env
		siphon_boost += 0.22 * syl * env

	# 9. Плавное отслеживание взгляда (голова + опережающие зрачки)
	var tgt_yaw := 0.0
	var tgt_pitch := 0.0
	if (_has_look or _card_look_w > 0.01) and not _dead and is_inside_tree():
		var eff_look := _look_world.lerp(_card_look_world, _card_look_w) if _has_look else _card_look_world
		var eff_w := maxf(look_weight, _card_look_w)
		var local_tgt := to_local(eff_look) - Vector3(0.0, 1.72, 0.14)
		if local_tgt.length() > 0.08:
			tgt_yaw = clampf(atan2(local_tgt.x, maxf(local_tgt.z, 0.25)), -0.34, 0.34) * eff_w
			var horiz := maxf(Vector2(local_tgt.x, local_tgt.z).length(), 0.25)
			tgt_pitch = clampf(-atan2(local_tgt.y, horiz), -0.18, 0.24) * eff_w
	_look_yaw = lerpf(_look_yaw, tgt_yaw, 1.0 - exp(-dt * 4.2))
	_look_pitch = lerpf(_look_pitch, tgt_pitch, 1.0 - exp(-dt * 4.2))
	_eye_yaw = lerpf(_eye_yaw, clampf(tgt_yaw * 1.15, -0.22, 0.22), 1.0 - exp(-dt * 12.0))
	_eye_pitch = lerpf(_eye_pitch, clampf(tgt_pitch * 1.10, -0.12, 0.14), 1.0 - exp(-dt * 12.0))
	neck_r.y += _look_yaw * 0.28
	head_r.y += _look_yaw * 0.52
	head_r.x += _look_pitch * 0.62

	# 10. Естественное моргание
	var blink_amt := 0.0
	if not _dead:
		if _blink_t > 0.0:
			_blink_t += dt
			if _blink_t < BLINK_CLOSE:
				blink_amt = _blink_t / BLINK_CLOSE
			elif _blink_t < BLINK_CLOSE + BLINK_OPEN:
				blink_amt = 1.0 - (_blink_t - BLINK_CLOSE) / BLINK_OPEN
			else:
				_blink_t = 0.0
				if _blink_double:
					_blink_double = false
					_blink_next = 0.12
				else:
					_blink_next = _rng.randf_range(2.8, 6.0)
		else:
			_blink_next -= dt
			if _blink_next <= 0.0:
				_blink_t = 0.001
				_blink_double = _rng.randf() < 0.18
	lid_u_off = maxf(lid_u_off, blink_amt * 0.62)

	# 11. Применение трансформ к узлам
	_hips.position = hips_p
	_spine.rotation = spine_r
	_chest.rotation = chest_r
	_neck.rotation = neck_r
	_head.position = head_p
	_head.rotation = head_r
	_sh_r.rotation = sh_r
	_el_r.rotation = el_r
	_wr_r.rotation = wr_r
	_sh_l.rotation = sh_l
	_el_l.rotation = el_l
	_wr_l.rotation = wr_l
	_pincer.rotation.x = clampf(pincer_x, -0.10, 0.68)

	# 11б. Аналитическая двухкостная IK рук (правая держит веер карт, левая клешня берёт и кладёт карты)
	_fan_ik_w = lerpf(_fan_ik_w, fan_ik_target, 1.0 - exp(-dt * 11.0))
	if is_inside_tree():
		if _fan_ik_w > 0.002:
			var r_yaw_base := Basis.from_euler(Vector3(-fan_tilt, fan_yaw, 0.0), EULER_ORDER_YXZ)
			var r_wr_w := r_yaw_base * _hand_fan_wr_rel
			var hand_tgt := fan_center + r_yaw_base * Vector3(-0.044, -0.090, 0.036)
			_solve_arm_ik(_sh_r, _el_r, _wr_r, hand_tgt, r_wr_w, HAND_GRIP_LOCAL, 0.33, 0.30, Vector3(-0.68, -0.38, -0.45), _fan_ik_w)
		if claw_ik_w > 0.002:
			_solve_arm_ik(_sh_l, _el_l, _wr_l, claw_ik_pos, claw_ik_basis, CLAW_GRIP_LOCAL, 0.32, 0.30, Vector3(0.72, -0.22, -0.52), claw_ik_w)

		# Позиционируем веер карт в руке и активную карту в кончиках клешни (ноль отрывов!)
		_update_hand_fan_cards(tease_idx, tease_amt, dt)
		if not _active_card.is_empty():
			var grip_w := _wr_l.global_transform * CLAW_GRIP_LOCAL
			var an: Node3D = _active_card["node"]
			var bc_deck := _card_basis(Vector3.DOWN, Vector3(sin(ENEMY_DECK_YAW), 0.0, -cos(ENEMY_DECK_YAW)))
			var bc_mid := _card_basis(Vector3(0.10, 0.0, -1.0), Vector3(0.15, 1.0, 0.0))
			var bc_pluck := _card_basis(Vector3(0.20, 0.0, -0.95), Vector3(-0.10, 1.0, 0.0))
			var bc_rev := _card_basis(Vector3(-0.08, 0.12, 1.0), Vector3(0.0, 1.0, -0.12))
			var bc_flat := _card_basis(Vector3.UP, Vector3(sin(ENEMY_PLAY_YAW), 0.0, -cos(ENEMY_PLAY_YAW)))
			var tgt_b: Basis = an.basis
			var tgt_p: Vector3 = an.position
			if card_task_op == "draw":
				var s := smoothstep(0.44, 0.82, card_task_u)
				var bc := _slerp_basis(bc_deck, bc_mid, s)
				tgt_b = bc
				tgt_p = grip_w + bc * Vector3(lerpf(-0.04, 0.068, s), 0.0, lerpf(0.05, 0.045, s))
			elif card_task_op == "play":
				if card_task_u < 0.64:
					var s := smoothstep(0.24, 0.48, card_task_u)
					var bc := _slerp_basis(bc_pluck, bc_rev, s)
					tgt_b = bc
					tgt_p = grip_w + bc * Vector3(lerpf(0.068, -0.072, s), 0.0, lerpf(0.088, 0.065, s))
				else:
					var s := smoothstep(0.64, 0.86, card_task_u)
					var bc := _slerp_basis(bc_rev, bc_flat, s)
					tgt_b = bc
					tgt_p = grip_w + bc * Vector3(lerpf(-0.072, -0.055, s), -0.054 * s, lerpf(0.065, 0.05, s))
			elif card_task_op == "discard":
				tgt_b = bc_flat
				tgt_p = grip_w + bc_flat * Vector3(-0.05, -0.048, 0.05)
			# Карта плавно «прилипает» к клешне из точки захвата — без телепорта.
			if _attach_blend < 1.0:
				_attach_blend = minf(_attach_blend + dt / 0.22, 1.0)
				var e := smoothstep(0.0, 1.0, _attach_blend)
				an.basis = _slerp_basis(_attach_basis, tgt_b, e)
				an.position = _attach_pos.lerp(tgt_p, e)
			else:
				an.basis = tgt_b
				an.position = tgt_p

	_update_scattered_cards(dt)

	# Эполеты мягко следуют за реальным поворотом плеч (включая IK)
	var dl := _sh_l.rotation - BASE_SH_L_ROT
	_ep_l.rotation = Vector3(dl.x * 0.22, dl.y * 0.22, clampf(dl.z * 0.38, -0.32, 0.32))
	var dr := _sh_r.rotation - BASE_SH_R_ROT
	_ep_r.rotation = Vector3(dr.x * 0.22, dr.y * 0.22, clampf(dr.z * 0.38, -0.32, 0.32))

	# Дыхательный сифон
	var spuff := (maxf(breath, 0.0) * 0.18 + siphon_boost) * alive_f
	_siphon.scale = Vector3(1.0 + spuff, 1.0 + spuff * 1.35, 1.0 + spuff)

	# Лёгкая тряска шляпы от движения и асимметричных жестов
	_hat.rotation = BASE_HAT_ROT + hat_off + Vector3(_beard_sway.y * 0.06, 0.0, -_beard_sway.x * 0.05)

	# Глаза, веки и независимые выразительные брови (левая/правая)
	var rel_ey := clampf(_eye_yaw - _look_yaw * 0.72, -0.18, 0.18)
	var rel_ep := clampf(_eye_pitch - _look_pitch * 0.55, -0.10, 0.12)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var lu := lid_u_off + (lid_u_l if i == 0 else lid_u_r)
		var bo := brow_off + (brow_l if i == 0 else brow_r)
		var bt := brow_tl if i == 0 else brow_tr
		_eyes[i].rotation = Vector3(rel_ep, rel_ey, 0.0)
		_eyelids_u[i].rotation = Vector3(clampf(BASE_EYELID_U_X + lu, -0.12, 0.68), -sx * 0.18, sx * 0.22)
		_eyelids_l[i].rotation = Vector3(clampf(BASE_EYELID_L_X + lid_l_off, -0.26, 0.12), -sx * 0.18, sx * 0.08)
		_brows[i].position.y = BASE_BROW_Y + bo + (0.002 if _vuln > 0 else 0.0)
		_brows[i].rotation.z = sx * 0.32 + bt

	# Пальцы правой руки: плавный обхват веера карт или постукивание по столу + живой палец-щупальце
	var holding_cards := not _hand_cards.is_empty() and not _dead
	var drum_active := _action == "" and not _dead and _w_curse < 0.2 and not holding_cards
	if drum_active:
		if _drum_t >= 0.0:
			_drum_t += dt
			if _drum_t > 0.95:
				_drum_t = -1.0
				_drum_next = _rng.randf_range(4.2, 7.8)
		else:
			_drum_next -= dt
			if _drum_next <= 0.0:
				_drum_t = 0.0
	else:
		_drum_t = -1.0

	var grip_f := _fan_ik_w if holding_cards else 0.0
	for fi in _fingers_r.size():
		var fr := _finger_base_rot[fi]
		if fi < 3:
			var curl_x := 0.78 + sin(_time * 1.9 + float(fi) * 0.8) * 0.04 * alive_f
			fr.x = lerpf(fr.x - finger_splay, curl_x, grip_f)
			if _drum_t >= 0.0:
				var local_d := _drum_t - float(fi) * 0.13
				if local_d > 0.0 and local_d < 0.24:
					fr.x -= sin(local_d / 0.24 * PI) * 0.34
		else:
			fr = fr.lerp(Vector3(0.35, -0.45, -0.42), grip_f)
		_fingers_r[fi].rotation = fr

	var tf_wave := sin(_time * 2.3) * 0.14 * alive_f
	var tf_idle := Vector3(0.02 - finger_splay * 1.2 + tf_wave, 0.16 + cos(_time * 1.7) * 0.10 * alive_f, 0.10)
	var tf_hold := Vector3(0.55 - finger_splay * 0.8 + tf_wave * 0.65, 0.12 + cos(_time * 1.7) * 0.08 * alive_f, -0.15)
	_tent_finger.rotation = tf_idle.lerp(tf_hold, grip_f)

	# 12. Вторичная инерция (борода, водоросли, ключ)
	var cur_hp := _head.global_position if is_inside_tree() else head_p
	var cur_hr := spine_r + chest_r + neck_r + head_r
	var cur_cr := spine_r + chest_r
	var inv_dt := 1.0 / maxf(dt, 0.004)
	var h_drot := ((cur_hr - _prev_head_rot) * inv_dt).lerp(_sm_h_drot, 0.72).limit_length(2.4)
	var h_dpos := ((cur_hp - _prev_head_pos) * inv_dt).lerp(_sm_h_dpos, 0.72).limit_length(2.0)
	var c_drot := ((cur_cr - _prev_chest_rot) * inv_dt).lerp(_sm_c_drot, 0.72).limit_length(2.4)
	_sm_h_drot = h_drot
	_sm_h_dpos = h_dpos
	_sm_c_drot = c_drot
	_prev_head_rot = cur_hr
	_prev_head_pos = cur_hp
	_prev_chest_rot = cur_cr

	var b_tgt := Vector2(
		clampf(-h_drot.y * 0.12 - h_dpos.x * 0.35, -0.35, 0.35),
		clampf(h_drot.x * 0.10 + h_dpos.z * 0.32, -0.35, 0.35)
	)
	var bs := _damp_step(_beard_sway, _beard_vel, b_tgt, 46.0, 12.4, dt)
	_beard_sway = Vector2(bs.x, bs.y)
	_beard_vel = Vector2(bs.z, bs.w)

	var kh_tgt := Vector2(
		clampf(-h_drot.z * 0.16 - h_dpos.x * 0.4 + sway * 0.03, -0.45, 0.45),
		clampf(-h_drot.x * 0.14 + h_dpos.z * 0.35, -0.40, 0.40)
	)
	var khs := _damp_step(_kelp_h_rot, _kelp_h_vel, kh_tgt, 28.0, 9.6, dt)
	_kelp_h_rot = Vector2(khs.x, khs.y)
	_kelp_h_vel = Vector2(khs.z, khs.w)
	_kelp_hat.rotation = Vector3(_kelp_h_rot.y, 0.0, 0.06 + _kelp_h_rot.x)

	var kc_tgt := Vector2(
		clampf(-c_drot.z * 0.15 + sin(_time * 0.9) * 0.025, -0.35, 0.35),
		clampf(-c_drot.x * 0.14 + 0.06, -0.20, 0.40)
	)
	var kcs := _damp_step(_kelp_c_rot, _kelp_c_vel, kc_tgt, 30.0, 10.2, dt)
	_kelp_c_rot = Vector2(kcs.x, kcs.y)
	_kelp_c_vel = Vector2(kcs.z, kcs.w)
	_kelp_chest.rotation = Vector3(_kelp_c_rot.y, 0.0, 0.04 + _kelp_c_rot.x)

	var fb_tgt := Vector2(clampf(-c_drot.z * 0.25 + sway * 0.04, -0.45, 0.45), clampf(-c_drot.x * 0.20, -0.25, 0.45))
	var fbs := _damp_step(_fob_rot, _fob_vel, fb_tgt, 40.0, 11.6, dt)
	_fob_rot = Vector2(fbs.x, fbs.y)
	_fob_vel = Vector2(fbs.z, fbs.w)
	_fob.rotation = Vector3(_fob_rot.y, 0.0, _fob_rot.x)

	var ft_tgt := Vector2(
		clampf(-h_drot.z * 0.22 - h_dpos.x * 0.55 + sway * 0.04, -0.42, 0.42),
		clampf(-h_drot.x * 0.18 + h_dpos.z * 0.42 + sin(_time * 1.15) * 0.025, -0.35, 0.35)
	)
	var fts := _damp_step(_feather_rot, _feather_vel, ft_tgt, 32.0, 10.4, dt)
	_feather_rot = Vector2(fts.x, fts.y)
	_feather_vel = Vector2(fts.z, fts.w)
	if _feather != null:
		_feather.rotation = BASE_FEATHER_ROT + Vector3(_feather_rot.y, 0.0, _feather_rot.x)

	# 13. Скелетная анимация 16 щупалец (80 костей)
	_update_beard_bones(dt, part_mouth, flare, whip_x, alive_f)

	# 14. Обновление материалов глаз (светится только волокнистая радужка через emission_texture)
	var esm := 1.0 - exp(-dt * 8.0)
	_eye_col_cur = _eye_col_cur.lerp(eye_col, esm)
	_eye_energy_cur = lerpf(_eye_energy_cur, eye_energy, esm)
	_mat_eye.emission = _eye_col_cur
	_mat_eye.emission_energy_multiplier = _eye_energy_cur * 0.85

	_hurt_flash = maxf(_hurt_flash - dt * 5.2, 0.0)
	var pois_glow := (0.04 + 0.03 * sin(_time * 4.5)) if (_poison > 0 and not _dead) else 0.0
	var use_em := _hurt_flash > 0.01 or pois_glow > 0.005
	_mat_skin.emission_enabled = use_em
	_mat_beard_skin.emission_enabled = use_em
	if use_em:
		var ec := Color(0.55, 0.10, 0.08) * _hurt_flash + Color(0.28, 0.65, 0.14) * pois_glow
		_mat_skin.emission = ec
		_mat_beard_skin.emission = ec
		_mat_skin.emission_energy_multiplier = 1.0
		_mat_beard_skin.emission_energy_multiplier = 1.0


func _update_beard_bones(dt: float, part_mouth: float, flare: float, whip_x: float, alive_f: float) -> void:
	# Периодическое отдельное подёргивание одного случайного щупальца
	if alive_f > 0.5:
		if _tent_twitch_i >= 0:
			_tent_twitch_t += dt
			if _tent_twitch_t > 0.55:
				_tent_twitch_i = -1
				_tent_twitch_next = _rng.randf_range(1.4, 3.8)
		else:
			_tent_twitch_next -= dt
			if _tent_twitch_next <= 0.0:
				_tent_twitch_i = _rng.randi_range(0, _tent_base.size() - 1)
				_tent_twitch_t = 0.0
	else:
		_tent_twitch_i = -1

	var speed_mult := 0.25 if alive_f < 0.5 else (1.0 + 0.25 * _w_spit + 0.20 * _w_fatigue)
	_tent_time += dt * speed_mult
	var t_cnt := _tent_base.size()
	for ti in t_cnt:
		var base_b := _tent_base[ti]
		var tier := _tent_tier[ti]
		var phase := _tent_phase[ti]
		var freq := _tent_freq[ti]
		var side_s := _tent_side[ti]
		var tw := 0.0
		if ti == _tent_twitch_i:
			tw = sin(_tent_twitch_t / 0.55 * PI) * sin(_tent_twitch_t * 22.0) * 0.24
		var flare_dir := -1.0 if tier < 3 else -0.4
		# Повороты костей СУММИРУЮТСЯ по цепи: все «глобальные» изгибы делим на
		# число звеньев, иначе кончик делает штопор и щупальце «переламывается».
		var bend_share := 1.0 / float(BONES_PER_TENT - 1)
		for k in BONES_PER_TENT:
			var fk := float(k) / float(BONES_PER_TENT - 1)
			var amp := (0.020 + 0.105 * fk) * (0.28 + 0.72 * alive_f)
			var w1 := sin(_tent_time * freq * 1.45 - fk * 2.8 + phase)
			var w2 := cos(_tent_time * freq * 0.92 - fk * 2.1 + phase * 1.7)
			var rx := w1 * amp + ((whip_x + _beard_sway.y) * fk * 0.60 + flare * (0.06 + 0.14 * fk) * flare_dir) * bend_share
			var rz := w2 * amp * 0.85 + (_beard_sway.x * fk * 0.60 + tw * fk * side_s) * bend_share
			if tier == 0:
				var inner_boost := 1.45 if ti < 2 else 1.0
				rz += side_s * part_mouth * (0.42 + 0.22 * fk) * inner_boost * bend_share
				rx -= part_mouth * (0.26 + 0.18 * fk) * inner_boost * bend_share
			elif tier == 1:
				rz += side_s * part_mouth * (0.26 + 0.15 * fk) * bend_share
				rx -= part_mouth * 0.12 * fk * bend_share
			elif tier == 2:
				rz += side_s * part_mouth * (0.13 + 0.09 * fk) * bend_share
				rx += part_mouth * 0.07 * fk * bend_share
			if tier == 2 or tier == 3:
				rz += side_s * flare * (0.04 + 0.12 * fk) * bend_share
			rx = clampf(rx, -0.42, 0.42)
			rz = clampf(rz, -0.42, 0.42)
			_skel.set_bone_pose_rotation(base_b + k, Quaternion.from_euler(Vector3(rx, 0.0, rz)))


static func _env_trapezoid(t: float, a: float, b: float, c: float, d: float) -> float:
	if t <= a or t >= d:
		return 0.0
	if t < b:
		return smoothstep(a, b, t)
	if t <= c:
		return 1.0
	return 1.0 - smoothstep(c, d, t)
