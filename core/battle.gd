class_name Battle
extends Node
enum State { PLAYER, ENEMY, LOST, REWARD }
signal changed
signal toast(text: String)
signal say(key: String)
signal card_drawn(key: String)
signal card_played(index: int)
signal hand_cleared
signal enemy_hit
signal enemy_blocked
signal enemy_lunge
signal enemy_windup(kind: String)
signal enemy_action(kind: String)
signal enemy_card_play(kind: String, data: Dictionary)
signal enemy_card_done
signal enemy_defeated
signal player_hurt(amount: int)
signal candle_lost
signal reward_offered(keys: Array)
signal reward_closed
signal fight_started
signal player_lost
const PLAYER_MAX_HP := 30
const HP_PER_CANDLE := 6
const ENERGY_MAX := 3
const DRAWS_PER_TURN := 3
const HAND_MAX := 6
var state := State.PLAYER
var restart_ready := false
var reward_ready := false
var fight_no := 1
var player_hp := PLAYER_MAX_HP
var player_block := 0
var energy := ENERGY_MAX
var draws_left := 0
var enemy_name := ""
var enemy_max_hp := 40
var enemy_hp := 40
var enemy_block := 0
var enemy_pool: Array = []
var intent := {}
var intent_type := ""
var player_status := StatusData.empty()
var enemy_status := StatusData.empty()
var deck_list: Array = []
var deck: Array = []
var discard: Array = []
var exhausted: Array = []
var hand: Array = []
var reward_keys: Array = []
func lit_count() -> int:
	if player_hp <= 0:
		return 0
	return ceili(float(player_hp) / HP_PER_CANDLE)
func intent_text() -> String:
	return EnemyData.intent_text(intent, int(enemy_status["weak"]), int(player_status["vuln"]))
# ---------- Забег и бой ----------
var _run_id := 0
func start_run() -> void:
	_run_id += 1
	fight_no = 1
	player_hp = PLAYER_MAX_HP
	deck_list = CardData.STARTER_DECK.duplicate()
	_start_fight()
func _start_fight() -> void:
	var e: Dictionary = EnemyData.get_enemy(fight_no)
	enemy_name = str(e["name"])
	enemy_pool = e["intents"]
	enemy_max_hp = int(e["hp"]) + (fight_no - 1) * 5
	enemy_hp = enemy_max_hp
	enemy_block = 0
	enemy_status = StatusData.empty()
	player_status = StatusData.empty()
	player_block = 0
	if fight_no > 1:
		player_hp = mini(player_hp + 6, PLAYER_MAX_HP)
	deck = deck_list.duplicate()
	deck.shuffle()
	discard = []
	exhausted = []
	hand.clear()
	hand_cleared.emit()
	fight_started.emit()
	pick_intent()
	_start_player_turn()
	say.emit("intro")
func _start_player_turn() -> void:
	state = State.PLAYER
	player_block = 0
	energy = ENERGY_MAX
	draws_left = DRAWS_PER_TURN
	var p := int(player_status["poison"])
	if p > 0:
		player_status["poison"] = p - 1
		toast.emit("Яд жжёт: -%d" % p)
		_lose_hp(p)
		if state != State.PLAYER:
			return
	changed.emit()
func pick_intent() -> void:
	intent_type = str(enemy_pool.pick_random())
	intent = EnemyData.make_intent(intent_type, fight_no)
	changed.emit()
# ---------- Колода и рука ----------
func _take_from_deck() -> String:
	if deck.is_empty():
		if discard.is_empty():
			return ""
		deck = discard.duplicate()
		discard.clear()
		deck.shuffle()
		toast.emit("Сброс замешан в колоду")
	return deck.pop_back()
func draw_card() -> void:
	if state != State.PLAYER:
		return
	if draws_left <= 0:
		toast.emit("Добор на этот ход закончился")
		return
	if hand.size() >= HAND_MAX:
		toast.emit("Рука полна")
		return
	var key := _take_from_deck()
	if key == "":
		toast.emit("Колода пуста")
		return
	draws_left -= 1
	hand.append(key)
	card_drawn.emit(key)
	changed.emit()
func play_card(index: int) -> bool:
	if state != State.PLAYER or index < 0 or index >= hand.size():
		return false
	var key: String = hand[index]
	var s := CardData.stats(key)
	var cost := int(s.get("cost", 0))
	if energy < cost:
		toast.emit("Не хватает энергии")
		return false
	if int(s.get("selfdmg", 0)) >= player_hp:
		toast.emit("Слишком опасно: не хватит жизни")
		return false
	energy -= cost
	hand.remove_at(index)
	if bool(s.get("exhaust", false)):
		exhausted.append(key)
	else:
		discard.append(key)
	card_played.emit(index)
	_apply_card(s)
	changed.emit()
	return true
func _apply_card(s: Dictionary) -> void:
	var dmg := int(s.get("dmg", 0))
	if dmg > 0:
		for i in int(s.get("hits", 1)):
			if enemy_hp <= 0 or state != State.PLAYER:
				break
			_damage_enemy(StatusData.calc_damage(dmg, int(player_status["weak"]), int(enemy_status["vuln"])), false)
	# Хил и само-урон срабатывают даже если удар добил противника
	var heal := int(s.get("heal", 0))
	if heal > 0:
		player_hp = mini(player_hp + heal, PLAYER_MAX_HP)
	var sd := int(s.get("selfdmg", 0))
	if sd > 0:
		_lose_hp(sd)
	if state != State.PLAYER:
		return
	if enemy_hp <= 0:
		_finish(true)
		return
	player_block += int(s.get("block", 0))
	for k in StatusData.KEYS:
		enemy_status[k] = int(enemy_status[k]) + int(s.get(k, 0))
	draws_left += int(s.get("draw", 0))
	energy += int(s.get("energy", 0))
# ---------- Урон ----------
func _damage_enemy(amount: int, check_death: bool = true) -> void:
	var absorbed := mini(enemy_block, amount)
	enemy_block -= absorbed
	var dmg := amount - absorbed
	enemy_hp = maxi(enemy_hp - dmg, 0)
	if dmg > 0 or absorbed == 0:
		enemy_hit.emit()
	else:
		enemy_blocked.emit()
	changed.emit()
	if enemy_hp <= 0:
		if check_death:
			_finish(true)
	elif dmg > 0 and randf() < 0.4:
		say.emit("hit")
func _damage_player(amount: int) -> void:
	var absorbed := mini(player_block, amount)
	player_block -= absorbed
	var dmg := amount - absorbed
	if dmg > 0:
		_lose_hp(dmg)
	else:
		player_hurt.emit(0)
		changed.emit()
func _lose_hp(amount: int) -> void:
	if amount <= 0:
		return
	var before := lit_count()
	player_hp = maxi(player_hp - amount, 0)
	player_hurt.emit(amount)
	if lit_count() < before and player_hp > 0:
		candle_lost.emit()
	changed.emit()
	if player_hp <= 0:
		_finish(false)
# ---------- Ходы ----------
func end_turn() -> void:
	if state != State.PLAYER:
		return
	StatusData.tick_down(player_status)
	state = State.ENEMY
	changed.emit()
	_enemy_turn()
func _enemy_turn() -> void:
	var rid := _run_id
	var p := int(enemy_status["poison"])
	if p > 0:
		await get_tree().create_timer(0.45).timeout
		if state != State.ENEMY or _run_id != rid:
			return
		enemy_block = 0
		enemy_status["poison"] = p - 1
		enemy_hp = maxi(enemy_hp - p, 0)
		toast.emit("Яд мучает противника: -%d" % p)
		enemy_hit.emit()
		changed.emit()
		if enemy_hp <= 0:
			_finish(true)
			return
		await get_tree().create_timer(0.30).timeout
		if state != State.ENEMY or _run_id != rid:
			return
		enemy_card_play.emit(intent_type, intent.duplicate())
		await get_tree().create_timer(0.78).timeout
	else:
		enemy_card_play.emit(intent_type, intent.duplicate())
		await get_tree().create_timer(0.78).timeout
		if state != State.ENEMY or _run_id != rid:
			return
		enemy_block = 0
	if state != State.ENEMY or _run_id != rid:
		return
	if intent_type == "heavy":
		enemy_windup.emit("heavy")
		await get_tree().create_timer(0.38).timeout
		if state != State.ENEMY or _run_id != rid:
			return
	if intent.has("block"):
		enemy_block += int(intent["block"])
		say.emit("guard")
		enemy_action.emit("guard")
	if intent.has("dmg"):
		say.emit("attack")
		enemy_action.emit(intent_type)
		enemy_lunge.emit()
		await get_tree().create_timer(0.25).timeout
		if state != State.ENEMY or _run_id != rid:
			return
		_damage_player(StatusData.calc_damage(int(intent["dmg"]), int(enemy_status["weak"]), int(player_status["vuln"])))
		if state != State.ENEMY or _run_id != rid:
			return
	elif intent.has("weak") or intent.has("vuln"):
		say.emit("curse")
		enemy_action.emit("curse")
	for k in StatusData.KEYS:
		player_status[k] = int(player_status[k]) + int(intent.get(k, 0))
	StatusData.tick_down(enemy_status)
	changed.emit()
	await get_tree().create_timer(0.68).timeout
	if state != State.ENEMY or _run_id != rid:
		return
	enemy_card_done.emit()
	pick_intent()
	_start_player_turn()
# ---------- Конец боя и награды ----------
func _finish(won: bool) -> void:
	if state == State.LOST or state == State.REWARD:
		return
	if won:
		say.emit("win")
		enemy_defeated.emit()
		_start_reward()
	else:
		var rid := _run_id
		state = State.LOST
		say.emit("lose")
		restart_ready = false
		player_lost.emit()
		changed.emit()
		await get_tree().create_timer(1.2).timeout
		if state == State.LOST and _run_id == rid:
			restart_ready = true
func _start_reward() -> void:
	var rid := _run_id
	var fno := fight_no
	state = State.REWARD
	reward_ready = false
	enemy_block = 0
	hand.clear()
	hand_cleared.emit()
	reward_keys = CardData.random_reward_keys(3)
	reward_offered.emit(reward_keys)
	changed.emit()
	await get_tree().create_timer(0.9).timeout
	if state == State.REWARD and _run_id == rid and fight_no == fno:
		reward_ready = true
func pick_reward(key: String) -> void:
	if state != State.REWARD or not reward_ready:
		return
	deck_list.append(key)
	_next_fight()
func skip_reward() -> void:
	if state != State.REWARD or not reward_ready:
		return
	_next_fight()
func _next_fight() -> void:
	reward_closed.emit()
	fight_no += 1
	_start_fight()
