extends Node3D

# Если палец «зависает» над колокольчиком, поставь отрицательное число (например -0.01).
# Если всё ещё проваливается внутрь, положительное (например 0.01).
const BELL_TOUCH := 0.0

var world: TableWorld
var hand_view: HandView
var player: PlayerHead
var hud: Hud
var battle: Battle

var _bell_node: Node = null
var _bell_busy := false
var _last_enemy_hp := 0


func _ready() -> void:
	var problems := CardData.validate()
	for p in problems:
		print("ВНИМАНИЕ: ", p)
	print("Проверка карт завершена. Найдено проблем: ", problems.size())

	world = TableWorld.new()
	add_child(world)
	_bell_node = world.bell_body
	hand_view = HandView.new()
	add_child(hand_view)
	player = PlayerHead.new()
	add_child(player)
	hud = Hud.new()
	add_child(hud)
	battle = Battle.new()
	add_child(battle)
	hud.battle = battle

	player.on_toast = Callable(hud, "toast")
	if world.opp_model != null:
		world.opp_model.card_slammed.connect(func(heavy: bool) -> void: player.add_shake(0.32 if heavy else 0.14))

	battle.changed.connect(_refresh)
	battle.toast.connect(hud.toast)
	battle.say.connect(_on_say)
	battle.card_drawn.connect(_on_card_drawn)
	battle.card_played.connect(hand_view.on_played)
	hand_view.fx_shake.connect(func(a: float) -> void: player.add_shake(a))
	battle.hand_cleared.connect(hand_view.clear_hand)
	battle.enemy_hit.connect(_on_enemy_hit)
	battle.enemy_blocked.connect(func() -> void: world.recoil(true, false))
	battle.enemy_card_play.connect(_on_enemy_card_play)
	battle.enemy_card_done.connect(world.finish_enemy_card_turn)
	battle.enemy_windup.connect(world.play_enemy_windup)
	battle.enemy_action.connect(world.play_enemy_action)
	battle.enemy_defeated.connect(world.play_enemy_death)
	battle.player_hurt.connect(_on_hurt)
	battle.candle_lost.connect(_on_candle_lost)
	battle.reward_offered.connect(_on_reward_offered)
	battle.reward_closed.connect(hand_view.clear_rewards)
	battle.fight_started.connect(_on_fight_started)
	battle.player_lost.connect(_on_player_lost)
	player.clicked.connect(_on_click)

	battle.start_run()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_say(key: String) -> void:
	var dur := hud.say(key)
	if key != "win":
		world.play_enemy_talk(maxf(dur - 0.25, 1.0))


func _on_fight_started() -> void:
	_last_enemy_hp = battle.enemy_hp
	hud.set_center("")
	world.set_main_light(true)
	world.set_enemy_visible(true)
	world.play_enemy_intro()
	hand_view.clear_rewards()


func _on_card_drawn(key: String) -> void:
	hand_view.on_drawn(key)
	if battle.state == Battle.State.PLAYER:
		world.react_enemy("player_draw")


func _on_enemy_hit() -> void:
	var dealt := maxi(_last_enemy_hp - battle.enemy_hp, 0)
	_last_enemy_hp = battle.enemy_hp
	world.recoil(false, dealt >= 9)


func _on_enemy_card_play(kind: String, data: Dictionary) -> void:
	world.play_enemy_card(kind, data)


func _on_candle_lost() -> void:
	hud.toast("Свеча погасла...")
	world.react_enemy("candle_lost")


func _on_player_lost() -> void:
	world.set_main_light(false)
	world.play_enemy_victory()
	hud.set_center("Последняя свеча погасла.\n\nЛКМ — новая партия")


func _on_reward_offered(keys: Array) -> void:
	hand_view.show_rewards(keys)
	hud.set_center("Награда: выбери карту\n(колокол — пропустить)")


func _on_hurt(amount: int) -> void:
	if amount <= 0:
		player.add_shake(0.4)
	else:
		player.add_shake(clampf(amount * 0.25, 0.8, 3.5))
		world.react_enemy("player_hurt")


func _on_click(target: Node) -> void:
	if battle.state == Battle.State.LOST:
		if battle.restart_ready:
			get_tree().reload_current_scene()
		return
	if _bell_busy or target == null:
		return
	var kind := str(target.get_meta("kind", ""))
	if kind == "deck":
		battle.draw_card()
	elif kind == "bell":
		_press_bell(target)
	elif kind == "card":
		# Карта, которую ещё несёт рука, играться не может
		if not bool(target.get_meta("ready", true)):
			return
		var idx := hand_view.index_of(target)
		if idx >= 0:
			var ckey := str(target.get_meta("key", ""))
			if battle.play_card(idx) and ckey != "" and battle.enemy_hp > 0:
				var s := CardData.stats(ckey)
				if int(s.get("dmg", 0)) <= 0:
					if int(s.get("block", 0)) > 0:
						world.react_enemy("player_block")
					else:
						world.react_enemy("player_skill")
	elif kind == "reward":
		battle.pick_reward(str(target.get_meta("key", "")))


# ---------- Колокол ----------

# Верхняя точка колокольчика в мировых координатах: сюда рука кладёт палец.
func _bell_top(bell: Node3D) -> Vector3:
	var base := bell.global_position

	# 1) Лучом сверху вниз по коллайдеру колокольчика
	var space := get_world_3d().direct_space_state
	var best_y := -INF
	var best := Vector3.ZERO
	for c in bell.get_children():
		var cs := c as CollisionShape3D
		if cs == null:
			continue
		var origin := cs.global_position
		var q := PhysicsRayQueryParameters3D.create(origin + Vector3(0, 1.5, 0), origin - Vector3(0, 0.5, 0))
		q.collide_with_bodies = true
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		if hit["collider"] != bell:
			continue
		var p: Vector3 = hit["position"]
		if p.y > best_y:
			best_y = p.y
			best = p
	if best_y > -INF:
		return best + Vector3(0, BELL_TOUCH, 0)

	# 2) По габаритам мешей внутри колокольчика
	var meshes: Array = []
	_collect_meshes(bell, meshes)
	if not meshes.is_empty():
		var top_y := -INF
		var top_pos := base
		for mi in meshes:
			var m: MeshInstance3D = mi
			var box: AABB = m.global_transform * m.get_aabb()
			var y := box.position.y + box.size.y
			if y > top_y:
				top_y = y
				top_pos = box.position + box.size * 0.5
				top_pos.y = y
		return top_pos + Vector3(0, BELL_TOUCH, 0)

	# 3) Запасной вариант
	return base + Vector3(0, 0.08 + BELL_TOUCH, 0)


func _collect_meshes(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_collect_meshes(c, out)


# Колокол: рука тянется и нажимает, ход заканчивается после нажатия
# и только когда все взятые карты уже легли.
func _press_bell(bell: Node) -> void:
	if _bell_busy:
		return
	if battle.state != Battle.State.PLAYER and battle.state != Battle.State.REWARD:
		return
	if battle.state == Battle.State.REWARD and not battle.reward_ready:
		return
	var start_state := battle.state
	var start_fight := battle.fight_no
	_bell_busy = true
	var b3 := bell as Node3D
	if b3 != null and is_instance_valid(b3):
		var side := 1.0 if b3.global_position.x >= 0.0 else -1.0
		await Hands.poke(_bell_top(b3), side)
	while hand_view.is_busy():
		await get_tree().process_frame
	_bell_busy = false
	if battle.state != start_state or battle.fight_no != start_fight:
		return
	if battle.state == Battle.State.PLAYER:
		battle.end_turn()
	elif battle.state == Battle.State.REWARD:
		battle.skip_reward()


func _enemy_text() -> String:
	var b := battle
	var t := "%s\nЖизнь: %d/%d   Блок: %d" % [b.enemy_name, b.enemy_hp, b.enemy_max_hp, b.enemy_block]
	if not b.intent.is_empty():
		t += "\n" + b.intent_text()
	var es := StatusData.short_text(b.enemy_status)
	if es != "":
		t += "\n" + es
	return t


func _refresh() -> void:
	hud.refresh()
	world.set_lit(battle.lit_count())
	world.set_deck_count(battle.deck.size())
	world.set_enemy_visible(battle.state != Battle.State.REWARD)
	_last_enemy_hp = battle.enemy_hp
	var hp_ratio := float(battle.enemy_hp) / float(maxi(battle.enemy_max_hp, 1))
	world.update_enemy_state(battle.intent_type, hp_ratio, battle.enemy_block, battle.enemy_status)
	world.set_enemy_player_turn(battle.state == Battle.State.PLAYER)
	var color := Color(0.9, 0.85, 0.75)
	if battle.intent.has("dmg"):
		color = Color(1, 0.5, 0.4)
	elif battle.intent.has("block"):
		color = Color(0.6, 0.75, 1)
	elif not battle.intent.is_empty():
		color = Color(0.75, 0.6, 1)
	world.set_enemy_text(_enemy_text(), color)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_press_bell(_bell_node)
		elif event.keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.keycode == KEY_K and world.opp_root.visible:
			hud.toast("Анимация: " + world.preview_next_enemy_anim())


func _process(delta: float) -> void:
	var h := player.get_hovered()
	var kind := ""
	if h != null:
		kind = str(h.get_meta("kind", ""))
	world.set_hover(kind)
	if player.camera != null and world.opp_root.visible:
		var look_pos := player.camera.global_position
		var h3 := h as Node3D
		if h3 != null and is_instance_valid(h3) and (kind == "card" or kind == "deck" or kind == "bell" or kind == "enemy_card" or kind == "enemy_deck"):
			look_pos = look_pos.lerp(h3.global_position, 0.55)
		world.set_enemy_look_target(look_pos)
	hand_view.hovered = h
	hud.update_popup(h, delta)
	hud.set_hint(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
