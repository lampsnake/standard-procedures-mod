extends Node

const SPEECH_BUBBLE = preload("uid://cx2pwsf6pyjf8")
const MOD_MONEY_AMOUNT: int = 999999
const MOVE_SPEED_MOD_MULTIPLIER: float = 2.0
const FIRE_RATE_MOD_DIVISOR: float = 3.0
const MELEE_FORCE_MULTIPLIER: float = 10.0
const MELEE_DAMAGE_MULTIPLIER: float = 1.0

enum ACTION_TYPE{KILL, HEADSHOT, ARREST, LOOT, SPENDING, HEAL, GENEROSITY, TALKING, INNOCENT, HOLD_DUFFEL, HOLD_HWALLET, PULL_PIN, HURT, USE_STIM, USE_BEER}
var logged_actions: Dictionary[int, Dictionary] = {}

var suspicious_members: Dictionary[int, int] = {}

var ping: int = 0
var frame: int = 0
var physics_frame: int = 0
var time: float = 0.0
var physics_time: float = 0.0
var main: Main = null
var gamemode: GamemodeManager = null
var cheat_indicator: VBoxContainer = null
var cheat_indicator_common: Label = null
var cheat_indicator_esp: Label = null
var cheat_indicator_aimbot: Label = null
var cheat_indicator_admin: Label = null
var cheat_indicator_hp: Label = null
var cheat_indicator_money: Label = null
var cheat_indicator_f7: Label = null
var cheat_indicator_f8: Label = null
var cheat_indicator_speed: Label = null
var cheat_indicator_fire_rate: Label = null
var cheat_indicator_jump: Label = null
var cheat_indicator_melee: Label = null
var esp_layer: CanvasLayer = null
var esp_labels: Dictionary = {}
var admin_menu_layer: CanvasLayer = null
var admin_menu_panel: PanelContainer = null
var admin_menu_list: VBoxContainer = null

var networking_buffer_msec: int = 30
var networking_interpolation = 24.0

var bandit_color: Color = Color("33ab79")
var police_color: Color = Color("6b2e9e")

var achievements_disabled: bool = false
var hud_hidden: bool = false
var app_focused: bool = true
var listening_body: Node3D = null
var buffering_timer: Timer = null
var additional_client_permissions: bool = false
var aim_mod_enabled: bool = false
var aim_mod_key_was_down: bool = false
var infinite_ammo_enabled: bool = false
var infinite_ammo_key_was_down: bool = false
var money_mod_enabled: bool = false
var money_mod_key_was_down: bool = false
var speed_mod_enabled: bool = false
var speed_mod_key_was_down: bool = false
var fire_rate_mod_enabled: bool = false
var fire_rate_mod_key_was_down: bool = false
var hp_mod_enabled: bool = false
var hp_mod_key_was_down: bool = false
var esp_enabled: bool = false
var esp_key_was_down: bool = false
var aimbot_enabled: bool = false
var aimbot_key_was_down: bool = false
var jump_mod_enabled: bool = false
var jump_mod_key_was_down: bool = false
var melee_mod_enabled: bool = false
var melee_mod_key_was_down: bool = false
var admin_menu_open: bool = false
var admin_menu_key_was_down: bool = false
var admin_f11_was_down: bool = false
var admin_f12_was_down: bool = false
var money_mod_next_request_ms: int = 0
var mod_host_id: int = 0
var mod_host_checked_id: int = 0
var mod_host_checked_lobby: int = 0
var pending_admin_action_target: int = 0
var pending_admin_action_name: String = ""
var fire_rate_modified_weapons: Dictionary = {}

func _process(delta: float) -> void :
	frame += 1
	time += delta

	var f8_down = Input.is_key_pressed(KEY_F8)
	if f8_down and !aim_mod_key_was_down:
		aim_mod_enabled = !aim_mod_enabled
		print("PreciseAim: ", "ON" if aim_mod_enabled else "OFF")
	aim_mod_key_was_down = f8_down

	var f7_down = Input.is_key_pressed(KEY_F7)
	if f7_down and !infinite_ammo_key_was_down:
		infinite_ammo_enabled = !infinite_ammo_enabled
		print("InfiniteAmmo: ", "ON" if infinite_ammo_enabled else "OFF")
	infinite_ammo_key_was_down = f7_down

	var f6_down = Input.is_key_pressed(KEY_F6)
	if f6_down and !money_mod_key_was_down:
		money_mod_enabled = !money_mod_enabled
		money_mod_next_request_ms = 0
		print("MoneyMod: ", "ON" if money_mod_enabled else "OFF")
	money_mod_key_was_down = f6_down

	var f9_down = Input.is_key_pressed(KEY_F9)
	if f9_down and !speed_mod_key_was_down:
		speed_mod_enabled = !speed_mod_enabled
		print("SpeedMod: ", "ON" if speed_mod_enabled else "OFF")
	speed_mod_key_was_down = f9_down

	var f10_down = Input.is_key_pressed(KEY_F10)
	if f10_down and !fire_rate_mod_key_was_down:
		fire_rate_mod_enabled = !fire_rate_mod_enabled
		print("FireRateMod: ", "ON" if fire_rate_mod_enabled else "OFF")
	fire_rate_mod_key_was_down = f10_down

	var f5_down = Input.is_key_pressed(KEY_F5)
	if f5_down and !hp_mod_key_was_down:
		hp_mod_enabled = !hp_mod_enabled
		print("HpMod: ", "ON" if hp_mod_enabled else "OFF")
	hp_mod_key_was_down = f5_down

	var f1_down = Input.is_key_pressed(KEY_F1)
	if f1_down and !esp_key_was_down:
		esp_enabled = !esp_enabled
		print("EspMod: ", "ON" if esp_enabled else "OFF")
	esp_key_was_down = f1_down

	var f3_down = Input.is_key_pressed(KEY_F3)
	if f3_down and !aimbot_key_was_down:
		aimbot_enabled = !aimbot_enabled
		print("AimbotMod: ", "ON" if aimbot_enabled else "OFF")
	aimbot_key_was_down = f3_down

	var home_down = Input.is_key_pressed(KEY_HOME)
	if home_down and !jump_mod_key_was_down:
		jump_mod_enabled = !jump_mod_enabled
		print("JumpMod: ", "ON" if jump_mod_enabled else "OFF")
	jump_mod_key_was_down = home_down

	var end_down = Input.is_key_pressed(KEY_END)
	if end_down and !melee_mod_key_was_down:
		melee_mod_enabled = !melee_mod_enabled
		print("MeleeMod: ", "ON" if melee_mod_enabled else "OFF")
	melee_mod_key_was_down = end_down

	var f4_down = Input.is_key_pressed(KEY_F4)
	if f4_down and !admin_menu_key_was_down:
		if admin_menu_open:
			_close_admin_menu()
		elif is_instance_valid(gamemode) and gamemode.is_inside_tree():
			_open_admin_menu()
	admin_menu_key_was_down = f4_down
	if admin_menu_open and (!is_instance_valid(gamemode) or !gamemode.is_inside_tree()):
		_close_admin_menu()

	if !admin_menu_open:
		var f11_down = Input.is_key_pressed(KEY_F11)
		if f11_down and !admin_f11_was_down:
			if Input.is_key_pressed(KEY_SHIFT):
				_admin_hotkey("explode")
			elif Input.is_key_pressed(KEY_CTRL):
				_admin_hotkey("teleport")
			else:
				_admin_hotkey("kill")
		admin_f11_was_down = f11_down
		var f12_down = Input.is_key_pressed(KEY_F12)
		if f12_down and !admin_f12_was_down:
			_admin_hotkey("ragdoll" if Input.is_key_pressed(KEY_SHIFT) else "cuffs")
		admin_f12_was_down = f12_down

	if infinite_ammo_enabled:
		_refill_local_items()
	_update_hp_mod()
	_update_fire_rate_mod()
	_update_money_mod()
	_update_aimbot()
	_update_esp()
	if admin_menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	networking_buffer_msec = int((float(ping) * 1.5) + 20.0)

	if Input.is_action_just_pressed("hide_hud"):
		if hud_hidden:
			show_hud()
		else:
			hide_hud()
		hud_hidden = !hud_hidden

	_update_cheat_indicator()

func _update_cheat_indicator() -> void:
	if cheat_indicator == null:
		var layer: CanvasLayer = CanvasLayer.new()
		layer.layer = 128
		add_child(layer)
		cheat_indicator = VBoxContainer.new()
		cheat_indicator.position = Vector2(12, 10)
		cheat_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cheat_indicator.add_theme_constant_override("separation", 2)
		layer.add_child(cheat_indicator)
		cheat_indicator_common = _make_cheat_label("● ЧИТЫ", 16, 4)
		cheat_indicator_esp = _make_cheat_label("● F1 - ESP", 14, 3)
		cheat_indicator_aimbot = _make_cheat_label("● F3 - аимбот", 14, 3)
		cheat_indicator_admin = _make_cheat_label("● F4 - админка", 14, 3)
		cheat_indicator_hp = _make_cheat_label("● F5 - бесконечное HP", 14, 3)
		cheat_indicator_money = _make_cheat_label("● F6 - деньги", 14, 3)
		cheat_indicator_f7 = _make_cheat_label("● F7 - патроны", 14, 3)
		cheat_indicator_f8 = _make_cheat_label("● F8 - прицел", 14, 3)
		cheat_indicator_speed = _make_cheat_label("● F9 - бег x2", 14, 3)
		cheat_indicator_fire_rate = _make_cheat_label("● F10 - темп x3", 14, 3)
		cheat_indicator_jump = _make_cheat_label("● Home - прыжок x3", 14, 3)
		cheat_indicator_melee = _make_cheat_label("● End - удар x10", 14, 3)
		cheat_indicator.add_child(cheat_indicator_common)
		cheat_indicator.add_child(cheat_indicator_esp)
		cheat_indicator.add_child(cheat_indicator_aimbot)
		cheat_indicator.add_child(cheat_indicator_admin)
		cheat_indicator.add_child(cheat_indicator_hp)
		cheat_indicator.add_child(cheat_indicator_money)
		cheat_indicator.add_child(cheat_indicator_f7)
		cheat_indicator.add_child(cheat_indicator_f8)
		cheat_indicator.add_child(cheat_indicator_speed)
		cheat_indicator.add_child(cheat_indicator_fire_rate)
		cheat_indicator.add_child(cheat_indicator_jump)
		cheat_indicator.add_child(cheat_indicator_melee)
	cheat_indicator.visible = is_instance_valid(gamemode) and gamemode.is_inside_tree() and !hud_hidden
	var active_color: Color = Color(0.25, 1.0, 0.4)
	var inactive_color: Color = Color(1.0, 0.25, 0.2)
	var any_cheat: bool = aim_mod_enabled or infinite_ammo_enabled or money_mod_enabled or speed_mod_enabled or fire_rate_mod_enabled or hp_mod_enabled or esp_enabled or aimbot_enabled or jump_mod_enabled or melee_mod_enabled or admin_menu_open
	cheat_indicator_common.add_theme_color_override("font_color", active_color if any_cheat else inactive_color)
	cheat_indicator_esp.add_theme_color_override("font_color", active_color if esp_enabled else inactive_color)
	cheat_indicator_aimbot.add_theme_color_override("font_color", active_color if aimbot_enabled else inactive_color)
	cheat_indicator_admin.add_theme_color_override("font_color", active_color if admin_menu_open else inactive_color)
	cheat_indicator_hp.add_theme_color_override("font_color", active_color if hp_mod_enabled else inactive_color)
	cheat_indicator_money.add_theme_color_override("font_color", active_color if money_mod_enabled else inactive_color)
	cheat_indicator_f7.add_theme_color_override("font_color", active_color if infinite_ammo_enabled else inactive_color)
	cheat_indicator_f8.add_theme_color_override("font_color", active_color if aim_mod_enabled else inactive_color)
	cheat_indicator_speed.add_theme_color_override("font_color", active_color if speed_mod_enabled else inactive_color)
	cheat_indicator_fire_rate.add_theme_color_override("font_color", active_color if fire_rate_mod_enabled else inactive_color)
	cheat_indicator_jump.add_theme_color_override("font_color", active_color if jump_mod_enabled else inactive_color)
	cheat_indicator_melee.add_theme_color_override("font_color", active_color if melee_mod_enabled else inactive_color)

func _make_cheat_label(text_value: String, font_size: int, outline_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", outline_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return label

func _physics_process(delta: float) -> void :
	physics_frame += 1
	physics_time += delta

func _refill_local_items() -> void:
	if !main or !is_instance_valid(main.world): return
	var human: Human = get_human_by_id(Network.steam_id)
	if !is_instance_valid(human) or !is_instance_valid(human.inventory): return
	var items: Array[Item] = []
	for item: Item in human.inventory.get_all_items():
		if is_instance_valid(item): items.append(item)
	for arm: Arm in [human.armL_manager, human.armR_manager]:
		if is_instance_valid(arm.attached_item) and !items.has(arm.attached_item):
			items.append(arm.attached_item)
	for item in items:
		_refill_item(item)

func _refill_item(item: Item) -> void:
	if !is_instance_valid(item) or Network.get_authority(item) != Network.steam_id: return
	if item.bullets_left < item.max_bullets:
		item.bullets_left = item.max_bullets
	for attachment: Item in item.attachments:
		if is_instance_valid(attachment):
			_refill_item(attachment)

func _update_hp_mod() -> void:
	if !hp_mod_enabled or !main or !is_instance_valid(main.world): return
	var human: Human = get_human_by_id(Network.steam_id)
	if !is_instance_valid(human): return
	if human.blood < 100.0: human.blood = 100.0
	if human.consciousness < 1.0: human.consciousness = 1.0
	for bone_node in human.bones.get_children():
		if !(bone_node is HumanBone): continue
		var bone: HumanBone = bone_node
		if bone.bleeding: bone.bleeding = false
		if bone.fire_duration > 0.0: bone.fire_duration = 0.0
		if bone.skin_health < 1.0: bone.skin_health = 1.0
		if bone.bone_health < 1.0: bone.bone_health = 1.0
		bone.total_health = 1.0

func _update_fire_rate_mod() -> void:
	var held_weapons: Array[Weapon] = []
	if main and is_instance_valid(main.world):
		var human: Human = get_human_by_id(Network.steam_id)
		if is_instance_valid(human):
			for arm: Arm in [human.armL_manager, human.armR_manager]:
				if is_instance_valid(arm.attached_item):
					_collect_weapon(arm.attached_item, held_weapons)
					for attachment: Item in arm.attached_item.attachments:
						_collect_weapon(attachment, held_weapons)
	var held_ids: Dictionary = {}
	for weapon in held_weapons:
		held_ids[weapon.get_instance_id()] = true
	for id in fire_rate_modified_weapons.keys():
		var tracked = fire_rate_modified_weapons[id]
		var weapon = tracked.get_ref() if tracked != null else null
		if !is_instance_valid(weapon):
			fire_rate_modified_weapons.erase(id)
		elif !fire_rate_mod_enabled or !held_ids.has(id):
			_restore_firing_speed(weapon)
			fire_rate_modified_weapons.erase(id)
	if fire_rate_mod_enabled:
		for weapon in held_weapons:
			if !weapon.has_meta("mod_base_firing_speed"):
				weapon.set_meta("mod_base_firing_speed", weapon.firing_speed)
			weapon.firing_speed = float(weapon.get_meta("mod_base_firing_speed")) / FIRE_RATE_MOD_DIVISOR
			fire_rate_modified_weapons[weapon.get_instance_id()] = weakref(weapon)

func _collect_weapon(item: Item, out: Array[Weapon]) -> void:
	if !is_instance_valid(item) or !(item is Weapon): return
	var weapon: Weapon = item
	if !out.has(weapon): out.append(weapon)

func _restore_firing_speed(weapon: Weapon) -> void:
	if weapon.has_meta("mod_base_firing_speed"):
		weapon.firing_speed = float(weapon.get_meta("mod_base_firing_speed"))
		weapon.remove_meta("mod_base_firing_speed")

func get_move_speed_multiplier(player_id: int) -> float:
	return MOVE_SPEED_MOD_MULTIPLIER if speed_mod_enabled and player_id == Network.steam_id else 1.0

func get_melee_force_multiplier() -> float:
	return MELEE_FORCE_MULTIPLIER if melee_mod_enabled else 1.0

func get_melee_damage_multiplier() -> float:
	return MELEE_DAMAGE_MULTIPLIER if melee_mod_enabled else 1.0

func _mod_host_is_modded() -> bool:
	if Network.is_host: return true
	var host_id: int = Network.get_host_member_id()
	if host_id == 0: return false
	if host_id != mod_host_checked_id or Network.lobby_id != mod_host_checked_lobby:
		mod_host_checked_id = host_id
		mod_host_checked_lobby = Network.lobby_id
		mod_host_id = 0
		pending_admin_action_target = 0
		pending_admin_action_name = ""
		Network.send(host_id, self, "RPC_mod_hello", [])
	return mod_host_id == host_id

func RPC_mod_hello(remote_id: int) -> void:
	if !Network.is_host: return
	Network.send(remote_id, self, "RPC_mod_host_present", [])

func RPC_mod_host_present(remote_id: int) -> void:
	if !Network.is_member_host(remote_id): return
	mod_host_id = remote_id
	if pending_admin_action_name != "":
		Network.send(1, self, "RPC_mod_admin_action", [pending_admin_action_target, pending_admin_action_name])
		pending_admin_action_name = ""

func _update_money_mod() -> void:
	if !money_mod_enabled or !is_instance_valid(gamemode) or !gamemode.is_inside_tree(): return
	if Network.is_host:
		_mod_grant_money(Network.steam_id, MOD_MONEY_AMOUNT)
	else:
		if _get_displayed_cash() < MOD_MONEY_AMOUNT:
			_set_displayed_cash(MOD_MONEY_AMOUNT)
		if _mod_host_is_modded() and Time.get_ticks_msec() >= money_mod_next_request_ms:
			money_mod_next_request_ms = Time.get_ticks_msec() + 1000
			Network.send(1, self, "RPC_mod_request_money", [])

func RPC_mod_request_money(remote_id: int) -> void:
	if !Network.is_host: return
	_mod_grant_money(remote_id, MOD_MONEY_AMOUNT)

func _mod_grant_money(player_id: int, amount: int) -> void:
	if !is_instance_valid(gamemode) or !gamemode.is_inside_tree(): return
	if !gamemode.player_stats.has(player_id): return
	var current_cash: int = gamemode.get_player_stat(player_id, "cash")
	if current_cash >= amount: return
	gamemode.set_player_stat(player_id, "cash", amount)
	Network.send(player_id, gamemode, "RPC_update_player_cash", [amount, amount - current_cash, "MOD MONEY"])

func _get_displayed_cash() -> int:
	if !is_instance_valid(gamemode) or !is_instance_valid(gamemode.cash_label): return 0
	var digits: String = ""
	var text_value: String = gamemode.cash_label.text
	for i in text_value.length():
		var ch: String = text_value[i]
		if ch >= "0" and ch <= "9":
			digits += ch
	return int(digits) if digits != "" else 0

func _set_displayed_cash(value: int) -> void:
	if is_instance_valid(gamemode) and is_instance_valid(gamemode.cash_label):
		gamemode.cash_label.text = str(value) + "Р"

# ---- Admin, aimbot, ESP helpers ----

func _get_local_human() -> Human:
	if !main or !is_instance_valid(main.world): return null
	var h: Human = get_human_by_id(Network.steam_id)
	return h if is_instance_valid(h) else null

func _get_humans_list() -> Array[Human]:
	var out: Array[Human] = []
	if !main or !is_instance_valid(main.world): return out
	if is_instance_valid(main.world.human_spawner):
		for spawned in main.world.human_spawner.spawned_objects:
			if is_instance_valid(spawned.node) and spawned.node is Human and !out.has(spawned.node):
				out.append(spawned.node)
	if out.is_empty() and is_instance_valid(gamemode):
		for key in gamemode.player_stats.keys():
			var h: Human = get_human_by_id(int(key))
			if is_instance_valid(h) and !out.has(h):
				out.append(h)
	return out

func _is_enemy_human(local_human: Human, other: Human) -> bool:
	if !is_instance_valid(other) or other.id == local_human.id: return false
	if !other.alive or other.is_arrested: return false
	var lt: int = local_human.team
	var ot: int = other.team
	if (lt == 1 or lt == 2) and (ot == 1 or ot == 2):
		return lt != ot
	return true

func _update_aimbot() -> void:
	if !aimbot_enabled or admin_menu_open or hud_hidden: return
	var local_human: Human = _get_local_human()
	if local_human == null or !local_human.alive or !is_instance_valid(local_human.player): return
	var camera: Camera3D = local_human.player.camera
	if !is_instance_valid(camera) or !camera.current: return
	var origin: Vector3 = local_human.eyespoint.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var best: Human = null
	var best_angle: float = 999.0
	for other in _get_humans_list():
		if !_is_enemy_human(local_human, other): continue
		var target_pos: Vector3 = other.head.global_position
		var dist: float = origin.distance_to(target_pos)
		if dist > 250.0: continue
		var dir: Vector3 = (target_pos - origin).normalized()
		var angle: float = acos(clamp(forward.dot(dir), -1.0, 1.0))
		if angle < best_angle:
			best_angle = angle
			best = other
	if best == null: return
	var aim_dir: Vector3 = (best.head.global_position - origin).normalized()
	# Apply after human._process (deferred) so mouse input cannot overwrite the aim this frame.
	call_deferred("_apply_aim_rotation", local_human, aim_dir)

func _apply_aim_rotation(human: Human, aim_dir: Vector3) -> void:
	if !aimbot_enabled or !is_instance_valid(human) or admin_menu_open: return
	var yaw: float = atan2(-aim_dir.x, -aim_dir.z)
	var pitch: float = clamp(asin(clamp(aim_dir.y, -1.0, 1.0)), deg_to_rad(-75.0), deg_to_rad(75.0))
	human.pivot.rotation.y = yaw
	human.pivot.rotation.x = pitch
	human.pivot.global_rotation.z = 0.0
	human.eyespoint.rotation.x = 0.0
	human.eyespoint.rotation.y = 0.0

func _update_esp() -> void:
	if esp_layer == null:
		esp_layer = CanvasLayer.new()
		esp_layer.layer = 127
		add_child(esp_layer)
	if !esp_enabled or hud_hidden or !is_instance_valid(gamemode) or !gamemode.is_inside_tree():
		esp_layer.visible = false
		return
	var local_human: Human = _get_local_human()
	if local_human == null or !is_instance_valid(local_human.player): 
		esp_layer.visible = false
		return
	var camera: Camera3D = local_human.player.camera
	if !is_instance_valid(camera) or !camera.current:
		esp_layer.visible = false
		return
	esp_layer.visible = true
	var alive_ids: Dictionary = {}
	var screen_rect: Rect2 = camera.get_viewport().get_visible_rect()
	for other in _get_humans_list():
		if other.id == local_human.id or !other.alive: continue
		var pid: int = other.id
		alive_ids[pid] = true
		var label: Label = esp_labels.get(pid)
		if label == null or !is_instance_valid(label):
			label = Label.new()
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_size_override("font_size", 13)
			label.add_theme_constant_override("outline_size", 3)
			label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			esp_layer.add_child(label)
			esp_labels[pid] = label
		var enemy: bool = _is_enemy_human(local_human, other)
		var name_text: String = str(get_displayname_by_id(pid))
		var hp: int = int(clamp(other.blood, 0.0, 100.0))
		var dist: float = local_human.eyespoint.global_position.distance_to(other.head.global_position)
		label.text = "%s  %d%%  %dm" % [name_text, hp, int(dist)]
		label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3) if enemy else Color(0.4, 0.85, 1.0))
		label.reset_size()
		var world_pos: Vector3 = other.head.global_position + Vector3(0.0, 0.28, 0.0)
		if camera.is_position_behind(world_pos):
			label.visible = false
			continue
		var screen_pos: Vector2 = camera.unproject_position(world_pos)
		if !screen_rect.has_point(screen_pos):
			label.visible = false
			continue
		label.visible = true
		label.position = screen_pos - Vector2(label.size.x * 0.5, label.size.y + 6.0)
	for pid in esp_labels.keys():
		if !alive_ids.has(pid):
			var old: Label = esp_labels[pid]
			if is_instance_valid(old): old.visible = false

func _open_admin_menu() -> void:
	if admin_menu_layer == null:
		admin_menu_layer = CanvasLayer.new()
		admin_menu_layer.layer = 129
		add_child(admin_menu_layer)
		admin_menu_panel = PanelContainer.new()
		admin_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.04, 0.07, 0.94)
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
		admin_menu_panel.add_theme_stylebox_override("panel", sb)
		admin_menu_layer.add_child(admin_menu_panel)
		admin_menu_list = VBoxContainer.new()
		admin_menu_list.add_theme_constant_override("separation", 4)
		admin_menu_panel.add_child(admin_menu_list)
	admin_menu_open = true
	_build_admin_menu()
	admin_menu_layer.visible = true
	var vsize: Vector2 = get_viewport().get_visible_rect().size
	admin_menu_panel.position = Vector2(max(16.0, vsize.x - 640.0), 16.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_admin_menu() -> void:
	admin_menu_open = false
	if admin_menu_layer != null:
		admin_menu_layer.visible = false
	if is_instance_valid(gamemode) and gamemode.is_inside_tree():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_admin_menu() -> void:
	for child in admin_menu_list.get_children():
		admin_menu_list.remove_child(child)
		child.queue_free()
	var title: Label = _make_cheat_label("АДМИНКА  [F4 - закрыть]", 16, 4)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	admin_menu_list.add_child(title)
	var hint: Label = _make_cheat_label("F11 - убить | Shift+F11 - взрыв | Ctrl+F11 - ТП к себе | F12 - наручники | Shift+F12 - рагадолл", 11, 2)
	hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	admin_menu_list.add_child(hint)
	var count: int = 0
	if is_instance_valid(gamemode):
		for key in gamemode.player_stats.keys():
			var pid: int = int(key)
			var h: Human = get_human_by_id(pid)
			if !is_instance_valid(h) or !h.alive: continue
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var suffix: String = " (ты)" if pid == Network.steam_id else ""
			var name_label: Label = _make_cheat_label(str(get_displayname_by_id(pid)) + suffix, 12, 2)
			name_label.add_theme_color_override("font_color", Color(1, 1, 1))
			name_label.custom_minimum_size = Vector2(130, 0)
			row.add_child(name_label)
			var actions: Array = [["kill", "Убить"], ["explode", "Взрыв"], ["ragdoll", "Рага"], ["teleport", "ТП"], ["cuffs", "Наруч"], ["money", "Деньги"]]
			for pair in actions:
				var btn: Button = Button.new()
				btn.text = str(pair[1])
				btn.add_theme_font_size_override("font_size", 11)
				btn.custom_minimum_size = Vector2(52, 24)
				btn.focus_mode = Control.FOCUS_NONE
				btn.pressed.connect(_admin_button_pressed.bind(pid, str(pair[0])))
				row.add_child(btn)
			admin_menu_list.add_child(row)
			count += 1
	if count == 0:
		admin_menu_list.add_child(_make_cheat_label("Игроков нет", 12, 2))

func _admin_button_pressed(player_id: int, action: String) -> void:
	_admin_request_action(player_id, action)

func _admin_hotkey(action: String) -> void:
	var target: Human = _get_human_under_crosshair()
	if target == null:
		print("AdminMod: нет цели под прицелом (", action, ")")
		return
	print("AdminMod: ", action, " -> ", target.id)
	_admin_request_action(target.id, action)

func _admin_request_action(target_id: int, action: String) -> void:
	if Network.is_host:
		_host_admin_action(Network.steam_id, target_id, action)
	elif _mod_host_is_modded():
		Network.send(1, self, "RPC_mod_admin_action", [target_id, action])
	else:
		pending_admin_action_target = target_id
		pending_admin_action_name = action

func RPC_mod_admin_action(remote_id: int, target_id: int, action: String) -> void:
	if !Network.is_host: return
	_host_admin_action(remote_id, target_id, action)

func _host_admin_action(admin_id: int, target_id: int, action: String) -> void:
	var target: Human = get_human_by_id(target_id)
	if !is_instance_valid(target): return
	match action:
		"kill":
			Network.send(0, target, "RPC_kill", [])
		"explode":
			var pos: Vector3 = target.midsection.global_position
			var burst: BurstArea = spawn_object("burst_area", 1, pos)
			if burst:
				burst.environment_damage = 300.0
				burst.player_damage = 5.0
				burst.initialize(4.0, get_player_by_id(admin_id), [])
		"ragdoll":
			Network.send(0, target, "RPC_toggle_ragdoll", [!target.is_ragdoll])
		"teleport":
			var admin_human: Human = get_human_by_id(admin_id)
			if is_instance_valid(admin_human):
				Network.send(0, target, "RPC_teleport_to", [admin_human.midsection.global_position + Vector3(0, 0.1, 0), admin_human.pivot.global_rotation, true])
		"cuffs":
			if target.is_arrested:
				Network.send(0, target, "RPC_unarrest", [])
			else:
				var admin_human2: Human = get_human_by_id(admin_id)
				var team: int = admin_human2.team if is_instance_valid(admin_human2) else 0
				Network.send(0, target, "RPC_arrest", [team])
		"money":
			_mod_grant_money(target_id, MOD_MONEY_AMOUNT)

func _get_human_under_crosshair() -> Human:
	if !is_instance_valid(gamemode) or !gamemode.is_inside_tree(): return null
	var local_human: Human = _get_local_human()
	if local_human == null or !is_instance_valid(local_human.player): return null
	var camera: Camera3D = local_human.player.camera
	if !is_instance_valid(camera) or !camera.current: return null
	var viewport = camera.get_viewport()
	if !viewport: return null
	var center: Vector2 = viewport.get_visible_rect().get_center()
	var origin: Vector3 = camera.project_ray_origin(center)
	var dir: Vector3 = camera.project_ray_normal(center)
	var excluded: Array[RID] = []
	for bone in local_human.bones.get_children():
		if bone is CollisionObject3D: excluded.append(bone.get_rid())
	for arm in [local_human.armL_manager, local_human.armR_manager]:
		if is_instance_valid(arm.attached_item):
			excluded.append(arm.attached_item.get_rid())
			for att in arm.attached_item.attachments:
				if is_instance_valid(att): excluded.append(att.get_rid())
	var query = PhysicsRayQueryParameters3D.create(origin, origin + dir * 250.0, 727, excluded)
	query.collide_with_areas = true
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return null
	var collider = hit.get("collider")
	if collider is HumanBone:
		var h: Human = collider.human
		if is_instance_valid(h) and h.id != Network.steam_id: return h
	elif collider is Human:
		if collider.id != Network.steam_id: return collider
	return null

func _notification(what: int) -> void :
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			app_focused = false
		NOTIFICATION_APPLICATION_FOCUS_IN:
			app_focused = true

func show_buffering_screen():
	main.buffering_screen.visible = true
	buffering_timer = Timer.new()
	buffering_timer.one_shot = true
	buffering_timer.timeout.connect(buffering_timeout)
	add_child(buffering_timer)
	buffering_timer.start(30.0)

func hide_buffering_screen():
	main.buffering_screen.visible = false
	if buffering_timer:
		buffering_timer.stop()

func buffering_timeout():
	Network.popup_warning("Timed out!")
	Network.leave_lobby()


var level_references: Array = [
	null, 
	preload("res://levels/maps/street/street_REF.tres"), 
	preload("res://levels/maps/district/district_REF.tres"), 
	preload("res://levels/maps/showers/showers_new_REF.tres"), 

	preload("res://levels/maps/firm/firm_REF.tres"), 







]
var gamemode_references: Array = [
	null, 
	preload("res://levels/gamemodes/hostage/gamemode_hostage_REF.tres"), 
	preload("res://levels/gamemodes/vip/gamemode_vip_REF.tres"), 
	preload("res://levels/gamemodes/tdm/gamemode_tdm_REF.tres"), 
	preload("res://levels/gamemodes/arena/gamemode_arena_REF.tres"), 
	preload("res://levels/gamemodes/undercover/gamemode_undercover_REF.tres"), 
	preload("res://levels/gamemodes/freeplay/gamemode_freeplay_REF.tres"), 

]

var firstnames: Array = [
	"Andrey", 
	"Aslan", 
	"Artur", 
	"Afanasy", 
	"Arkady", 
	"Artyom", 
	"Aleksandr", 
	"Aleksey", 
	"Anatoly", 
	"Boris", 
	"Danila", 
	"Dmitry", 
	"Denis", 
	"Eduard", 
	"Filip", 
	"Fyodor", 
	"Gennadiy", 
	"Grigory", 
	"Georgy", 
	"Ivan", 
	"Ilya", 
	"Igor", 
	"Kirill", 
	"Konstantin", 
	"Leonid", 
	"Lev", 
	"Mikhail", 
	"Matvey", 
	"Maksim", 
	"Mitrofan", 
	"Nikolay", 
	"Nikita", 
	"Oleg", 
	"Pavel", 
	"Pyotr", 
	"Rodion", 
	"Roman", 
	"Sergey", 
	"Simon", 
	"Stepan", 
	"Semyon", 
	"Timofey", 
	"Timur", 
	"Vladimir", 
	"Vyacheslav", 
	"Valentin", 
	"Valery", 
	"Vitaly", 
	"Viktor", 
	"Yegor", 
	"Yaroslav", 
	"Yevgeny", 
]
var alt_firstnames: Array = [
	"Emil", 
	"Paul", 
	"Anton", 
	"Stefan", 
	"Marko", 
	"Luka", 
	"Georgi", 
	"Andrei", 
	"Milos", 
	"Frank", 
	"Jan", 
	"Josef", 
	"Martin", 
	"Albert", 
	"Jarek", 
	"Arnold", 
	"Edvin", 
	"Fabijan", 
	"Radovan", 
	"Matko", 
	"Mikael", 
	"Toma", 
	"Gustav", 
	"Ignaz", 
	"Jakob", 
	"Kristofer", 
	"Herman", 
	"Hugo", 
	"Elias", 
	"Bartolomeu", 
	"Dorian", 
	"Matias", 
	"Ondrej", 
	"Eugen", 
	"Ferdinand", 
	"Simeon", 
	"Matey", 
	"Fridolin", 
	"Karl", 
	"Antony", 
	"Adrian", 
	"Gary", 
	"Isaak", 
	"Valter", 
]

var lastnames: Array = [
	"Aduyev", 
	"Akatov", 
	"Akimenko", 
	"Alikhanov", 
	"Averin", 
	"Abayantsev", 
	"Aizenberg", 
	"Abramtsev", 
	"Baburin", 
	"Balabin", 
	"Baratov", 
	"Baryshev", 
	"Berezin", 
	"Butusov", 
	"Bobrov", 
	"Bulychev", 
	"Chagin", 
	"Chebykin", 
	"Chertov", 
	"Chekhov", 
	"Degtyarev", 
	"Demichev", 
	"Derzhavin", 
	"Dolgov", 
	"Drozdetsky", 
	"Dubin", 
	"Dunayev", 
	"Dyatlov", 
	"Dynkin", 
	"Fedin", 
	"Fomin", 
	"Formozev", 
	"Filatov", 
	"Gorokhovsky", 
	"Govorov", 
	"Gnesin", 
	"Gulman", 
	"Gitselov", 
	"Galanov", 
	"Golyshev", 
	"Grushin", 
	"Ionov", 
	"Ipatov", 
	"Ilinykh", 
	"Ignatov", 
	"Izmaylov", 
	"Ilyushechkin", 
	"Kabachnik", 
	"Kalachyov", 
	"Kuznetsov", 
	"Kalugin", 
	"Kamalov", 
	"Karpov", 
	"Khazov", 
	"Karazin", 
	"Kruglov", 
	"Khudayberdiev", 
	"Khorokhodin", 
	"Kholmogorov", 
	"Krupin", 
	"Lagunov", 
	"Lapin", 
	"Lepyokhin", 
	"Lipkin", 
	"Lyubushkin", 
	"Malyshev", 
	"Maleyev", 
	"Matyunin", 
	"Migunov", 
	"Mogilny", 
	"Mukhin", 
	"Mozgov", 
	"Nabokov", 
	"Nadezhdin", 
	"Norkin", 
	"Nurov", 
	"Onuchin", 
	"Oryol", 
	"Osokin", 
	"Osinsky", 
	"Panin", 
	"Petunin", 
	"Panyushkin", 
	"Petrakov", 
	"Pchyolkin", 
	"Radunov", 
	"Ragulin", 
	"Rukavishnikov", 
	"Rudnev", 
	"Rodmer", 
	"Ryzhkin", 
	"Sablin", 
	"Savichev", 
	"Seleznyov", 
	"Serebrenikov", 
	"Shakhov", 
	"Smolov", 
	"Strelkov", 
	"Suslov", 
	"Tarasov", 
	"Terekhov", 
	"Topilin", 
	"Trefilov", 
	"Tsoi", 
	"Tumenko", 
	"Ugryumov", 
	"Ufimtsev", 
	"Uskov", 
	"Valuyev", 
	"Volchok", 
	"Volgin", 
	"Vershinin", 
	"Volodarsky", 
	"Veldman", 
	"Yakunin", 
	"Yachmenev", 
	"Yarmak", 
	"Yelchin", 
	"Yuzhin", 
	"Zaichik", 
	"Zaikin", 
	"Zarubin", 
	"Zharov", 
	"Zazdravnykh", 
	"Zatsepin", 
	"Zverev", 
]
var alt_lastnames: Array = [
	"Brevda", 
	"Chernik", 
	"Dudko", 
	"Kuchta", 
	"Bursak", 
	"Koffka", 
	"Lisowski", 
	"Galowych", 
	"Fousek", 
	"Bartek", 
	"Dejmek", 
	"Duchoslav", 
	"Blach", 
	"Czachowski", 
	"Drozd", 
	"Fiedorowicz", 
	"Golik", 
	"Gotfryd", 
	"Hilevich", 
	"Gromek", 
	"Jurewicz", 
	"Klocek", 
	"Kozak", 
	"Marchewka", 
	"Pipan", 
	"Korenjak", 
	"Golic", 
	"Janic", 
	"Svoboda", 
	"Novotny", 
	"Vesely", 
	"Niemetz", 
	"Petrovic", 
	"Horvat", 
	"Duric", 
	"Zagar", 
	"Abrams", 
	"Novik", 
	"Kogan", 
	"Horowicz", 
	"Kligman", 
	"Sverdlin", 
	"Litman", 
	"Grosman", 
	"Gruber", 
	"Rozenbaum", 
	"Waldmeyer", 
	"Gottwald", 
	"Marek", 
	"Slanina", 
	"Moravec", 
	"Belic", 
	"Laske", 
	"Kasun", 
	"Marowicz", 
	"Masur", 
	"Koljic", 
	"Stoch", 
	"Formanek", 
	"Adamek", 
	"Bobrovsky", 
	"Hadamczik", 
	"Pekar", 
	"Nesvadba", 
	"Prorok", 
	"Samec", 
	"Silny", 
	"Zednik", 
	"Vitek", 
	"Veleba", 
	"Tomek", 
	"Trefny", 
	"Uhl", 
	"Surovy", 
	"Detzer", 
	"Ehlert", 
	"Faas", 
	"Jaschek", 
	"Kreisky", 
	"Krakouer", 
	"Lotz", 
	"Oppolzer", 
	"Nischwicz", 
	"Protschka", 
	"Powolny", 
	"Roleder", 
	"Bartosiak", 
	"Gregorczyk", 
	"Kisiel", 
	"Magdziak", 
	"Mroczek", 
	"Nowaczyk", 
	"Parys", 
	"Pawlak", 
	"Volk", 
	"Zier", 
	"Zimerman", 
	"Rychly", 
	"Slezak", 
	"Pleva", 
	"Majer", 

]

var banned_words: Array[String] = [
	"nigger", 
	"niggger", 
	"nnigger", 
	"niigger", 
	"niggeer", 
	"niggerr", 
	"n1gger", 
	"nigg3r", 
	"n1gg3r", 
	"niggr", 
	"n igger", 
	"ni gger", 
	"nig ger", 
	"nigg er", 
	"nigge r"
]

var replacement_messages: Array[String] = [
	"I've been having a bad day but you all brought it around!", 
	"Can you all add me after this game? I loved playing with you guys!", 
	"I've had such an amazing time with you all. I'll cherish this day forever!", 
	"I hope you all have an amazing rest of your day!", 
	"I think we're all gonna become fast friends!"
]

func spawn_level(level_idx: int, gamemode_idx: int, gamemode_settings: Dictionary):
	if !Network.is_host: return null
	var authority_id = Network.steam_id
	var unique_id = randi()
	var data = {}
	data.level_idx = level_idx
	data.gamemode_idx = gamemode_idx
	data.gamemode_settings = gamemode_settings
	var level: Level = main.world.level_spawner.propagate_spawn(authority_id, unique_id, data)
	return level

func get_level():
	if main.world.level_spawner.get_child_count() > 0:
		return main.world.level_spawner.get_child(0)
	return null


func get_all_players() -> Array[Player]:
	var all_players: Array[Player] = []
	for spawned_object: Spawner.SpawnedObject in main.world.player_spawner.spawned_objects:
		all_players.append(spawned_object.node)
	return all_players

func get_player_by_id(player_id: int) -> Player:
	if !main: return null
	if !main.world: return null
	for spawned_object: Spawner.SpawnedObject in main.world.player_spawner.spawned_objects:
		if spawned_object.node.id == player_id:
			return spawned_object.node
	return null

func spawn_player(id: int):
	if !Network.is_host: return null
	for p: Player in Globals.get_all_players():
		if p.id == id:
			return
	var authority_id = id
	var unique_id = randi()
	var data = {}
	var player: Player = main.world.player_spawner.propagate_spawn(authority_id, unique_id, data)

	var message: String = "%s joined."
	var messages: Array = [
		"%s has arrived.", 
		"%s is now here.", 
		"%s has entered."
	]
	if randi_range(1, 100) == 1:
		message = messages.pick_random()
	send_system_message(0, message % get_displayname_by_id(id))

	return player

func remove_player(id: int):
	if !Network.is_host: return
	if !Globals.get_player_by_id(id):
		return

	var message: String = "%s left."
	var messages: Array = [
		"%s ran away.", 
		"%s is gone.", 
		"%s exited."
	]
	if randi_range(1, 100) == 1:
		message = messages.pick_random()
	send_system_message(0, "%s left." % get_displayname_by_id(id))

	for spawned_player: Spawner.SpawnedObject in main.world.player_spawner.spawned_objects:
		if spawned_player.node.id == id:

			for member_id in Network.lobby_members:
				if member_id != id:
					Network.send(member_id, main.world.player_spawner, "RPC_remove", [spawned_player.node.get_path()])
			break

func get_displayname_by_id(id: int):
	if Network.lobby_members.has(id):
		return Steam.getFriendPersonaName(id).left(20)
	var rand: RandomNumberGenerator = RandomNumberGenerator.new()
	rand.seed = id

	var human: Human = Globals.get_human_by_id(id)
	if human and human.is_foreign_national:
		return "%s %s" % [alt_firstnames[rand.randi_range(0, alt_firstnames.size() - 1)], alt_lastnames[rand.randi_range(0, alt_lastnames.size() - 1)]]
	return "%s %s" % [firstnames[rand.randi_range(0, firstnames.size() - 1)], lastnames[rand.randi_range(0, lastnames.size() - 1)]]


func get_all_humans() -> Array[Human]:
	var all_humans: Array[Human] = []
	for spawned_object: Spawner.SpawnedObject in main.world.human_spawner.spawned_objects:
		all_humans.append(spawned_object.node)
	return all_humans

func spawn_human(id: int, team: int = 0):
	if !Network.is_host: return null
	var authority_id = id
	var unique_id = randi()
	var data = {}
	data.team = team
	var human: Human = main.world.human_spawner.propagate_spawn(authority_id, unique_id, data)
	return human

func remove_human(human: Human):
	if !Network.is_host: return
	Network.send(0, main.world.human_spawner, "RPC_remove", [human.get_path()])

func get_human_by_id(player_id: int):
	if !main: return
	for spawned_object: Spawner.SpawnedObject in main.world.human_spawner.spawned_objects:
		if spawned_object.node.id == player_id:
			return spawned_object.node
	return null


var effect_list = {
	"explosion": preload("res://objects/effects/explosion/explosion.tscn"), 
	"smoke_explosion": preload("res://objects/effects/explosion/smoke_explosion.tscn"), 
	"tear_gas_explosion": preload("res://objects/effects/explosion/tear_gas_explosion.tscn"), 
	"flash_explosion": preload("res://objects/effects/explosion/flash_explosion.tscn"), 
	"electrical_explosion_1": preload("res://objects/effects/explosion/electrical_explosion_1.tscn"), 
	"electrical_explosion_2": preload("res://objects/effects/explosion/electrical_explosion_2.tscn"), 
	"bulb_explosion_1": preload("res://objects/effects/explosion/bulb_explosion_1.tscn"), 
	"severed_limb_explosion": preload("res://objects/effects/explosion/severed_limb_explosion.tscn"), 
	"bottle_explosion": preload("res://objects/effects/explosion/bottle_explosion.tscn"), 
	"molotov_explosion": preload("res://objects/effects/explosion/molotov_explosion.tscn"), 
	"paper_explosion": preload("res://objects/effects/explosion/paper_explosion.tscn"), 

	"blood_drip": preload("res://objects/effects/misc/blood_drip.tscn"), 
	"impact_body": preload("res://objects/effects/impacts/impact_body.tscn"), 
	"impact_body_intense": preload("res://objects/effects/impacts/impact_body_intense.tscn"), 
	"impact_body_sharp": preload("res://objects/effects/impacts/impact_body_sharp.tscn"), 
	"impact_metal": preload("res://objects/effects/impacts/impact_metal.tscn"), 
	"impact_metal_small": preload("res://objects/effects/impacts/impact_metal_small.tscn"), 
	"impact_glass_small": preload("res://objects/effects/impacts/impact_glass_small.tscn"), 
	"impact_ball": preload("res://objects/effects/impacts/impact_ball.tscn"), 

	"bullet_impact_generic": preload("res://objects/effects/bullet_impacts/bullet_impact_generic.tscn"), 
	"bullet_impact_body": preload("res://objects/effects/bullet_impacts/bullet_impact_body.tscn"), 
	"bullet_impact_paper": preload("res://objects/effects/bullet_impacts/bullet_impact_paper.tscn"), 
	"bullet_impact_sparks": preload("res://objects/effects/bullet_impacts/bullet_impact_sparks.tscn"), 
	"bullet_impact_glass": preload("res://objects/effects/bullet_impacts/bullet_impact_glass.tscn"), 
	"bullet_impact_armor": preload("res://objects/effects/bullet_impacts/bullet_impact_armor.tscn"), 

	"nail_impact_generic": preload("res://objects/effects/bullet_impacts/nail_impact_generic.tscn"), 
	"nail_impact_body": preload("res://objects/effects/bullet_impacts/nail_impact_body.tscn"), 

	"muzzle_flash_aks": preload("res://objects/effects/muzzle_flashes/muzzle_flash_aks.tscn"), 
	"muzzle_flash_akms": preload("res://objects/effects/muzzle_flashes/muzzle_flash_akms.tscn"), 
	"muzzle_flash_bubenka": preload("res://objects/effects/muzzle_flashes/muzzle_flash_bubenka.tscn"), 
	"muzzle_flash_devyatka": preload("res://objects/effects/muzzle_flashes/muzzle_flash_devyatka.tscn"), 
	"muzzle_flash_asa": preload("res://objects/effects/muzzle_flashes/muzzle_flash_asa.tscn"), 
	"muzzle_flash_vsk": preload("res://objects/effects/muzzle_flashes/muzzle_flash_vsk.tscn"), 
	"muzzle_flash_auto": preload("res://objects/effects/muzzle_flashes/muzzle_flash_auto.tscn"), 
	"muzzle_flash_izh": preload("res://objects/effects/muzzle_flashes/muzzle_flash_izh.tscn"), 
	"muzzle_flash_kedr": preload("res://objects/effects/muzzle_flashes/muzzle_flash_kedr.tscn"), 
	"muzzle_flash_pm": preload("res://objects/effects/muzzle_flashes/muzzle_flash_pm.tscn"), 
	"muzzle_flash_pps": preload("res://objects/effects/muzzle_flashes/muzzle_flash_pps.tscn"), 
	"muzzle_flash_samo": preload("res://objects/effects/muzzle_flashes/muzzle_flash_samo.tscn"), 
	"muzzle_flash_suchka": preload("res://objects/effects/muzzle_flashes/muzzle_flash_suchka.tscn"), 
	"muzzle_flash_sv": preload("res://objects/effects/muzzle_flashes/muzzle_flash_sv.tscn"), 
	"muzzle_flash_svds": preload("res://objects/effects/muzzle_flashes/muzzle_flash_svds.tscn"), 
	"muzzle_flash_kiparis": preload("res://objects/effects/muzzle_flashes/muzzle_flash_kiparis.tscn"), 
	"muzzle_flash_pp": preload("res://objects/effects/muzzle_flashes/muzzle_flash_pp.tscn"), 
	"muzzle_flash_svu": preload("res://objects/effects/muzzle_flashes/muzzle_flash_svu.tscn"), 
	"muzzle_flash_pb": preload("res://objects/effects/muzzle_flashes/muzzle_flash_pb.tscn"), 
	"muzzle_flash_tt": preload("res://objects/effects/muzzle_flashes/muzzle_flash_tt.tscn"), 
	"muzzle_flash_aps": preload("res://objects/effects/muzzle_flashes/muzzle_flash_aps.tscn"), 
	"muzzle_flash_rpg": preload("res://objects/effects/muzzle_flashes/muzzle_flash_rpg.tscn"), 
	"muzzle_flash_rg": preload("res://objects/effects/muzzle_flashes/muzzle_flash_rg.tscn"), 
	"muzzle_flash_revolver": preload("res://objects/effects/muzzle_flashes/muzzle_flash_revolver.tscn"), 
	"muzzle_flash_toz": preload("res://objects/effects/muzzle_flashes/muzzle_flash_toz.tscn"), 
	"muzzle_flash_groza": preload("res://objects/effects/muzzle_flashes/muzzle_flash_groza.tscn"), 
	"muzzle_flash_pkms": preload("res://objects/effects/muzzle_flashes/muzzle_flash_pkms.tscn"), 
	"muzzle_flash_osa": preload("res://objects/effects/muzzle_flashes/muzzle_flash_osa.tscn"), 
	"muzzle_flash_taser": preload("res://objects/effects/muzzle_flashes/muzzle_flash_taser.tscn"), 
	"muzzle_flash_nailgun": preload("res://objects/effects/muzzle_flashes/muzzle_flash_nailgun.tscn"), 
	"muzzle_flash_mp": preload("res://objects/effects/muzzle_flashes/muzzle_flash_mp.tscn"), 
	"muzzle_flash_sw": preload("res://objects/effects/muzzle_flashes/muzzle_flash_sw.tscn"), 
	"muzzle_flash_rpk": preload("res://objects/effects/muzzle_flashes/muzzle_flash_rpk.tscn"), 

	"debris_pistol_casing": preload("res://objects/effects/bullet_casings/debris_pistol_casing.tscn"), 
	"debris_pistol_2_casing": preload("res://objects/effects/bullet_casings/debris_pistol_2_casing.tscn"), 
	"debris_pistol_3_casing": preload("res://objects/effects/bullet_casings/debris_pistol_3_casing.tscn"), 
	"debris_intermediate_heavy_casing": preload("res://objects/effects/bullet_casings/debris_intermediate_heavy_casing.tscn"), 
	"debris_intermediate_light_casing": preload("res://objects/effects/bullet_casings/debris_intermediate_light_casing.tscn"), 
	"debris_intermediate_subsonic_casing": preload("res://objects/effects/bullet_casings/debris_intermediate_subsonic_casing.tscn"), 
	"debris_rifle_casing": preload("res://objects/effects/bullet_casings/debris_rifle_casing.tscn"), 
	"debris_shell_casing": preload("res://objects/effects/bullet_casings/debris_shell_casing.tscn"), 
	"debris_revolver_casing": preload("res://objects/effects/bullet_casings/debris_revolver_casing.tscn"), 
	"debris_osa_casing": preload("res://objects/effects/bullet_casings/debris_osa_casing.tscn"), 
	"debris_saiga_casing": preload("res://objects/effects/bullet_casings/debris_saiga_casing.tscn"), 

	"debris_grenade_pin": preload("res://objects/effects/misc/debris_grenade_pin.tscn"), 
	"debris_grenade_frag_lever": preload("res://objects/effects/misc/debris_grenade_frag_lever.tscn"), 

	"debris_stimulant_cap": preload("res://objects/effects/misc/debris_stimulant_cap.tscn"), 
	"debris_poison_cap": preload("res://objects/effects/misc/debris_poison_cap.tscn"), 
	"debris_beer_cap": preload("res://objects/effects/misc/debris_beer_cap.tscn"), 

	"blood_splatter": preload("res://objects/effects/splatters/blood_splatter.tscn"), 

	"rocket_trail": preload("res://objects/effects/misc/rocket_trail.tscn"), 
	"stun_dart": preload("res://objects/effects/misc/stun_dart.tscn"), 

	"helmet_gib": preload("res://objects/gibs/helmet_gib.tscn"), 
}
var client_blacklisted_effects: Array = [
	"explosion", 
	"smoke_explosion", 
	"tear_gas_explosion", 
	"flash_explosion", 
	"electrical_explosion_1", 
	"electrical_explosion_2", 
	"bulb_explosion_1", 
	"severed_limb_explosion", 
	"bottle_explosion", 
	"molotov_explosion", 
	"paper_explosion", 
	"rocket_trail", 
	"helmet_gib", 
]

func get_effect(effect_id: String):
	if effect_list.has(effect_id):
		return effect_list[effect_id]
	return effect_list["impact_body"]

func spawn_local_effect(effect_id: String, position: Vector3, normal: Vector3 = Vector3.FORWARD, parent: Node3D = null):
	var authority_id = Network.steam_id
	var unique_id = randi()
	var data = {}
	data.effect_id = effect_id
	data.position = position
	data.normal = normal
	if parent: data.parent_path = parent.get_path()
	else: data.parent_path = ""
	var effect: Effect = main.world.effect_spawner.RPC_spawn(authority_id, authority_id, unique_id, data)
	if effect:
		effect.is_local = true
	return effect

func RPC_request_spawn_effect(remote_id: int, effect_id: String, position: Vector3, normal: Vector3 = Vector3.FORWARD, parent_path: NodePath = NodePath(""), causal_node_path: NodePath = NodePath("")):
	if !Network.is_host:
		return
	if remote_id != Network.steam_id and client_blacklisted_effects.has(effect_id):
		push_warning("Non-host (%s) is trying to spawn blacklisted effect: %s" % [remote_id, effect_id])
		return
	if !is_causal_node_valid_alone(remote_id, causal_node_path, position):
		return



	spawn_effect(effect_id, position, normal, get_node_or_null(parent_path))

func spawn_effect(effect_id: String, position: Vector3, normal: Vector3 = Vector3.FORWARD, parent: Node3D = null):
	var authority_id = Network.steam_id
	var unique_id = randi()
	var data = {}
	data.effect_id = effect_id
	data.position = position
	data.normal = normal
	if parent: data.parent_path = parent.get_path()
	else: data.parent_path = ""
	var effect: Effect = main.world.effect_spawner.propagate_spawn(authority_id, unique_id, data)
	return effect

func remove_effect(effect: Effect):
	if Network.is_authority(effect):
		if !effect.is_local:
			Network.send(0, main.world.effect_spawner, "RPC_remove", [effect.get_path()])
		else:
			main.world.effect_spawner.RPC_remove(Network.steam_id, effect.get_path())


func RPC_request_spawn_bullet(remote_id: int, position: Vector3, forward: Vector3, owner_player_path: String = "", owner_item_path: String = "", alt: bool = false, centered: bool = false):
	var weapon: Weapon = get_node_or_null(owner_item_path)
	if !is_instance_valid(weapon):
		return
	if Network.get_authority(weapon) != remote_id:
		return
	var type: Bullet.TYPE = weapon.bullet_type
	var velocity: Vector3 = (forward.normalized() * weapon.bullet_velocity * randf_range(0.9, 1.1)) + weapon.linear_velocity
	var damage_multiplier: float = weapon.bullet_damage_multiplier

	if weapon.muzzle_point.global_position.distance_to(position) > 4.0:
		push_warning("Muzzle point too far away- adjusting...")
		position = weapon.muzzle_point.global_position


	if weapon is WeaponLauncher and alt:
		type = Bullet.TYPE.GRENADE
		velocity = (forward.normalized() * weapon.launcher_bullet_velocity * randf_range(0.9, 1.1)) + weapon.linear_velocity

	if centered:
		velocity = forward.normalized() * velocity.length()

	spawn_bullet(type, position, velocity, damage_multiplier, get_node_or_null(owner_player_path), get_node_or_null(owner_item_path))

func spawn_bullet(type: Bullet.TYPE, position: Vector3, velocity: Vector3, damage_multiplier: float, owner_player: Player = null, owner_item: Item = null):
	var authority_id = Network.get_host_member_id()
	var unique_id = randi()
	var data = {}
	data.type = type
	data.position = position
	data.velocity = velocity
	data.damage_multiplier = damage_multiplier
	if owner_item: data.owner_item_path = owner_item.get_path()
	else: data.owner_item_path = ""
	if owner_player: data.owner_player_path = owner_player.get_path()
	else: data.owner_player_path = ""
	var bullet: Bullet = main.world.bullet_spawner.propagate_spawn(authority_id, unique_id, data)
	return bullet

func remove_bullet(bullet: Bullet):
	Network.send(0, main.world.bullet_spawner, "RPC_remove", [bullet.get_path()])

func get_bullet_casing(type: Bullet.TYPE) -> String:
	match type:
		Bullet.TYPE.PISTOL: return "debris_pistol_casing"
		Bullet.TYPE.INTERMEDIATE_LIGHT: return "debris_intermediate_light_casing"
		Bullet.TYPE.INTERMEDIATE_HEAVY: return "debris_intermediate_heavy_casing"
		Bullet.TYPE.INTERMEDIATE_SUBSONIC: return "debris_intermediate_subsonic_casing"
		Bullet.TYPE.PELLET: return "debris_shell_casing"
		Bullet.TYPE.RIFLE: return "debris_rifle_casing"
	return ""


var object_list = {




	"box": preload("res://objects/items/misc/box.tscn"), 




	"bandage": preload("res://objects/items/medical/bandage.tscn"), 
	"medkit": preload("res://objects/items/medical/medkit.tscn"), 
	"stimulants": preload("res://objects/items/medical/stimulants.tscn"), 
	"poison": preload("res://objects/items/medical/poison.tscn"), 


	"frag_grenade": preload("res://objects/items/utility/grenades/frag_grenade.tscn"), 
	"smoke_grenade": preload("res://objects/items/utility/grenades/smoke_grenade.tscn"), 
	"flash_grenade": preload("res://objects/items/utility/grenades/flash_grenade.tscn"), 
	"tear_gas_grenade": preload("res://objects/items/utility/grenades/tear_gas_grenade.tscn"), 
	"molotov": preload("res://objects/items/utility/grenades/molotov.tscn"), 




	"vog_grenade": preload("res://objects/items/magazines/magazine_vog.tscn"), 
	"shield_bzt": preload("res://objects/items/utility/equipment/shield_bzt.tscn"), 


	"magazine_osa": preload("res://objects/items/magazines/magazine_osa.tscn"), 

	"explosive_charge": preload("res://objects/items/utility/equipment/explosive_charge.tscn"), 
	"detonator": preload("res://objects/items/utility/equipment/detonator.tscn"), 
	"propane_tank": preload("res://objects/items/dynamic/explosive/explosive_canister.tscn"), 
	"plank": preload("res://objects/items/utility/equipment/plank.tscn"), 
	"tripwire": preload("res://objects/items/utility/equipment/tripwire.tscn"), 
	"circular_saw": preload("res://objects/items/utility/powertools/circular_saw.tscn"), 
	"megaphone": preload("res://objects/items/utility/equipment/megaphone.tscn"), 

	"camera": preload("res://objects/items/utility/camera.tscn"), 
	"beer": preload("res://objects/items/utility/equipment/beer.tscn"), 
	"beer_case": preload("res://objects/items/utility/equipment/beer_case.tscn"), 
	"gasmask": preload("res://objects/items/utility/equipment/gasmask.tscn"), 



	"satchel": preload("res://objects/items/utility/undercover/satchel.tscn"), 
	"handcuffs": preload("res://objects/items/utility/equipment/handcuffs.tscn"), 
	"universal_handcuffs": preload("res://objects/items/utility/equipment/universal_handcuffs.tscn"), 
	"photo": preload("res://objects/items/misc/photo.tscn"), 
	"duffel_bag": preload("res://objects/items/utility/mission/duffel_bag.tscn"), 
	"wallet": preload("res://objects/items/utility/mission/wallet.tscn"), 
	"hostage_wallet": preload("res://objects/items/utility/mission/hostage_wallet.tscn"), 
	"money_wad": preload("res://objects/items/utility/mission/money_wad.tscn"), 
	"vip_phone": preload("res://objects/items/utility/mission/vip_phone.tscn"), 


	"rpg": preload("res://objects/items/weapons/weapon_rpg.tscn"), 
	"rg": preload("res://objects/items/weapons/weapon_rg.tscn"), 
	"osa": preload("res://objects/items/weapons/weapon_osa.tscn"), 
	"aks": preload("res://objects/items/weapons/weapon_aks.tscn"), 
	"aks_gl": preload("res://objects/items/weapons/weapon_aks_gl.tscn"), 
	"magazine_aks": preload("res://objects/items/magazines/magazine_aks.tscn"), 
	"akms": preload("res://objects/items/weapons/weapon_akms.tscn"), 
	"magazine_akms": preload("res://objects/items/magazines/magazine_akms.tscn"), 
	"bubenka": preload("res://objects/items/weapons/weapon_bubenka.tscn"), 
	"magazine_bubenka": preload("res://objects/items/magazines/magazine_bubenka.tscn"), 
	"devyatka": preload("res://objects/items/weapons/weapon_devyatka.tscn"), 
	"magazine_devyatka": preload("res://objects/items/magazines/magazine_devyatka.tscn"), 
	"asa": preload("res://objects/items/weapons/weapon_asa.tscn"), 
	"magazine_asa": preload("res://objects/items/magazines/magazine_asa.tscn"), 

	"izh": preload("res://objects/items/weapons/weapon_izh.tscn"), 
	"magazine_izh": preload("res://objects/items/magazines/magazine_izh.tscn"), 
	"kedr": preload("res://objects/items/weapons/weapon_kedr.tscn"), 
	"magazine_kedr": preload("res://objects/items/magazines/magazine_kedr.tscn"), 
	"pm": preload("res://objects/items/weapons/weapon_pm.tscn"), 
	"magazine_pm": preload("res://objects/items/magazines/magazine_pm.tscn"), 
	"pps": preload("res://objects/items/weapons/weapon_pps.tscn"), 
	"magazine_pps": preload("res://objects/items/magazines/magazine_pps.tscn"), 


	"samo": preload("res://objects/items/weapons/weapon_samo.tscn"), 
	"magazine_samo": preload("res://objects/items/magazines/magazine_samo.tscn"), 
	"suchka": preload("res://objects/items/weapons/weapon_suchka.tscn"), 
	"magazine_suchka": preload("res://objects/items/magazines/magazine_suchka.tscn"), 


	"svds": preload("res://objects/items/weapons/weapon_svds.tscn"), 
	"magazine_svds": preload("res://objects/items/magazines/magazine_svds.tscn"), 
	"kiparis": preload("res://objects/items/weapons/weapon_kiparis.tscn"), 
	"magazine_kiparis": preload("res://objects/items/magazines/magazine_kiparis.tscn"), 


	"ppn": preload("res://objects/items/weapons/weapon_ppn.tscn"), 
	"magazine_ppn": preload("res://objects/items/magazines/magazine_ppn.tscn"), 




	"pb": preload("res://objects/items/weapons/weapon_pb.tscn"), 
	"magazine_pb": preload("res://objects/items/magazines/magazine_pb.tscn"), 
	"tt": preload("res://objects/items/weapons/weapon_tt.tscn"), 
	"magazine_tt": preload("res://objects/items/magazines/magazine_tt.tscn"), 
	"aps": preload("res://objects/items/weapons/weapon_aps.tscn"), 
	"magazine_aps": preload("res://objects/items/magazines/magazine_aps.tscn"), 
	"snubnose": preload("res://objects/items/weapons/weapon_snubnose.tscn"), 
	"revolver": preload("res://objects/items/weapons/weapon_revolver.tscn"), 
	"magazine_revolver": preload("res://objects/items/magazines/magazine_revolver.tscn"), 
	"groza": preload("res://objects/items/weapons/weapon_groza.tscn"), 
	"magazine_groza": preload("res://objects/items/magazines/magazine_groza.tscn"), 
	"toz": preload("res://objects/items/weapons/weapon_toz.tscn"), 

	"magazine_toz": preload("res://objects/items/magazines/magazine_izh.tscn"), 


	"hunter": preload("res://objects/items/weapons/weapon_hunter.tscn"), 
	"magazine_hunter": preload("res://objects/items/magazines/magazine_hunter.tscn"), 
	"sw": preload("res://objects/items/weapons/weapon_sw.tscn"), 
	"magazine_sw": preload("res://objects/items/magazines/magazine_sw.tscn"), 
	"mp": preload("res://objects/items/weapons/weapon_mp.tscn"), 
	"magazine_mp": preload("res://objects/items/magazines/magazine_mp.tscn"), 


	"saiga": preload("res://objects/items/weapons/weapon_saiga.tscn"), 
	"magazine_saiga": preload("res://objects/items/magazines/magazine_saiga.tscn"), 
	"rpk": preload("res://objects/items/weapons/weapon_rpk.tscn"), 
	"magazine_rpk": preload("res://objects/items/magazines/magazine_rpk.tscn"), 
	"nailgun": preload("res://objects/items/utility/powertools/nailgun.tscn"), 
	"drill": preload("res://objects/items/utility/powertools/drill.tscn"), 


	"bat": preload("res://objects/items/melee/melee_bat.tscn"), 
	"hammer_A": preload("res://objects/items/melee/melee_hammer.tscn"), 
	"hammer_B": preload("res://objects/items/melee/melee_hammer_2.tscn"), 
	"knife_A": preload("res://objects/items/melee/knife_1.tscn"), 
	"knife_B": preload("res://objects/items/melee/knife_2.tscn"), 
	"broken_bottle": preload("res://objects/items/melee/broken_bottle.tscn"), 
	"bayonet": preload("res://objects/items/melee/bayonet.tscn"), 
	"baton": preload("res://objects/items/melee/melee_baton.tscn"), 
	"kuvalda": preload("res://objects/items/melee/melee_kuvalda.tscn"), 
	"screwdriver_A": preload("res://objects/items/melee/screwdriver_1.tscn"), 
	"screwdriver_B": preload("res://objects/items/melee/screwdriver_2.tscn"), 










	"damage_area": preload("res://tools/areas/damage_area.tscn"), 
	"burst_area": preload("res://tools/areas/burst_area.tscn"), 
	"flash_area": preload("res://tools/areas/flash_area.tscn"), 
	"gas_propagule": preload("res://objects/other/propagules/gas_propagule.tscn"), 
	"flammable_propagule": preload("res://objects/other/propagules/flammable_propagule.tscn"), 
	"tear_gas_propagule": preload("res://objects/other/propagules/tear_gas_propagule.tscn"), 



	"factory_stool_1": preload("res://objects/props/factory/factory_stool_1.tscn"), 
	"factory_cabinet_3_door": preload("res://objects/props/factory/factory_cabinet_3_door.tscn"), 

	"pc_keyboard_1": preload("res://objects/props/office/pc_keyboard_1_local.tscn"), 
	"pc_tower_1": preload("res://objects/props/office/pc_tower_1.tscn"), 
	"pc_monitor_1": preload("res://objects/props/office/pc_monitor_1.tscn"), 
	"pc_mouse_1": preload("res://objects/props/office/pc_mouse_1_local.tscn"), 

	"firm_chair_1": preload("res://objects/props/firm/physics/firm_chair_1.tscn"), 
	"firm_filebox_1": preload("res://objects/props/firm/physics/firm_filebox_1.tscn"), 
	"firm_copypaper_1": preload("res://objects/props/firm/physics/firm_copypaper_1.tscn"), 
	"firm_cabinet_4_physics": preload("res://objects/props/firm/physics/firm_cabinet_4_physics.tscn"), 
	"firm_couch": preload("res://objects/props/firm/physics/firm_couch.tscn"), 
	"firm_trashcan": preload("res://objects/props/firm/physics/firm_trashcan.tscn"), 
	"firm_holder_paper_1": preload("res://objects/props/firm/physics/firm_holder_paper_1.tscn"), 
	"firm_holder_paper_2": preload("res://objects/props/firm/physics/firm_holder_paper_2.tscn"), 
	"firm_binder_1": preload("res://objects/props/firm/physics/firm_binder_1.tscn"), 
	"firm_binder_2": preload("res://objects/props/firm/physics/firm_binder_2.tscn"), 
	"firm_mug_1": preload("res://objects/props/firm/physics/firm_mug_1.tscn"), 
	"firm_mug_2": preload("res://objects/props/firm/physics/firm_mug_2.tscn"), 
	"firm_desklamp_2": preload("res://objects/props/firm/physics/firm_desklamp_2.tscn"), 
	"firm_microwave_1": preload("res://objects/props/firm/physics/firm_microwave_1.tscn"), 
	"firm_radio": preload("res://objects/props/firm/physics/firm_radio.tscn"), 
	"street_radio": preload("res://objects/props/street/physics/street_radio.tscn"), 
	"firm_vending_machine_1": preload("res://objects/props/firm/physics/firm_vending_machine_physics.tscn"), 
	"firm_watercooler_1": preload("res://objects/props/firm/physics/firm_watercooler_1.tscn"), 
	"firm_sign_2": preload("res://objects/props/firm/physics/firm_sign_2.tscn"), 
	"firm_bucket": preload("res://objects/props/firm/physics/firm_bucket.tscn"), 
	"street_trashcan_1": preload("res://objects/props/street/physics/street_trashcan_1.tscn"), 
	"street_scale_1": preload("res://objects/props/street/physics/street_scale_1.tscn"), 
	"street_cabinet_1_physics": preload("res://objects/props/street/physics/street_cabinet_1_physics.tscn"), 
	"sprawl_industrial_lamp_4_physics": preload("res://objects/props/sprawl/interactable/sprawl_industrial_lamp_4_physics.tscn"), 
	"sprawl_crate_1_physics": preload("res://objects/props/sprawl/interactable/sprawl_crate_1_physics.tscn"), 
	"sprawl_radio": preload("res://objects/props/sprawl/interactable/sprawl_radio.tscn"), 
	"district_basketball": preload("res://objects/props/district/interactable/district_basketball.tscn"), 

	"firm_stickynotes_1": preload("res://objects/props/firm/interactable/firm_stickynotes_1.tscn"), 
	"firm_paper_stack_1": preload("res://objects/props/firm/interactable/firm_paper_stack_1.tscn"), 
	"firm_binder_destructible_1": preload("res://objects/props/firm/interactable/firm_binder_destructible_1.tscn"), 
	"firm_binder_stack_destructible_1": preload("res://objects/props/firm/interactable/firm_binder_stack_destructible_1.tscn"), 
	"firm_binder_stack_destructible_2": preload("res://objects/props/firm/interactable/firm_binder_stack_destructible_2.tscn"), 
	"firm_mug_destructible_1": preload("res://objects/props/firm/interactable/firm_mug_destructible_1.tscn"), 
	"firm_glass_1": preload("res://objects/props/firm/interactable/firm_glass_1.tscn"), 
	"firm_paper_stack_4": preload("res://objects/props/firm/interactable/firm_paper_stack_4.tscn"), 


	"plank_object": preload("res://objects/other/placeables/plank_object.tscn"), 
	"tripwire_object": preload("res://objects/other/placeables/tripwire_object.tscn"), 


	"security_camera_navigator": preload("res://levels/mechanics/security_camera_navigator.tscn"), 
	"level_camera": preload("res://levels/mechanics/level_camera.tscn"), 
	"cinecam": preload("res://objects/other/cinecam/cinecam.tscn"), 


	"pager": preload("res://objects/items/ui/pager.tscn"), 
	"passport": preload("res://objects/items/ui/passport.tscn"), 
	"workvisa": preload("res://objects/items/ui/workvisa.tscn"), 
	"drivers_license": preload("res://objects/items/ui/drivers_license.tscn"), 
	"metro_coin_2": preload("res://objects/items/ui/metro_coin.tscn"), 
	"work_book": preload("res://objects/items/ui/work_book.tscn"), 
	"bank_card_foreign": preload("res://objects/items/ui/bankcard.tscn"), 
	"bank_note": preload("res://objects/items/ui/banknote.tscn"), 
	"metro_card": preload("res://objects/items/ui/metrocard.tscn"), 
	"medical_card": preload("res://objects/items/ui/medicalcard.tscn"), 
	"note_2": preload("res://objects/items/ui/note.tscn"), 
	"receipt": preload("res://objects/items/ui/receipt.tscn"), 
	"work_book_open": preload("res://objects/items/ui/work_book_open.tscn"), 
	"tradeunion_book": preload("res://objects/items/ui/tradeunion_book.tscn"), 
	"army_book": preload("res://objects/items/ui/army_book.tscn"), 
	"business_card": preload("res://objects/items/ui/business_card.tscn"), 
	"hotel_card": preload("res://objects/items/ui/hotel_card.tscn"), 
	"coupons_1": preload("res://objects/items/ui/coupons_1.tscn"), 
	"coupons_2": preload("res://objects/items/ui/coupons_2.tscn"), 
	"coin_50": preload("res://objects/items/ui/coin_50.tscn"), 
	"usd_bill": preload("res://objects/items/ui/usd_bill.tscn"), 
	"radio": preload("res://objects/items/ui/radio.tscn"), 
	"phone_ui": preload("res://objects/items/ui/phone_ui.tscn"), 
	"phone_ui_button": preload("res://objects/items/ui/phone_ui_button.tscn"), 
	"phone_ui_clr_button": preload("res://objects/items/ui/phone_ui_clr_button.tscn"), 

}
func get_object(object_id: String):
	if object_list.has(object_id):
		return object_list[object_id]
	return object_list["box"]

func get_all_objects() -> Array:
	var all_objects: Array = []
	for spawned_object: Spawner.SpawnedObject in main.world.object_spawner.spawned_objects:
		all_objects.append(spawned_object.node)
	return all_objects

func spawn_local_object(object_id: String, position: Vector3 = Vector3.ZERO, rotation: Vector3 = Vector3.ZERO):
	var authority_id = Network.steam_id
	var unique_id = randi()
	var data = {}
	data.object_id = object_id
	data.position = position
	data.rotation = rotation
	var object: Node3D = main.world.object_spawner.RPC_spawn(authority_id, authority_id, unique_id, data)
	return object

func spawn_object(object_id: String, authority_id: int = -1, position: Vector3 = Vector3.ZERO, rotation: Vector3 = Vector3.ZERO):
	if authority_id < 0: authority_id = Network.steam_id
	if authority_id == 1: authority_id = Network.get_host_member_id()
	var unique_id = randi()
	var data = {}
	data.object_id = object_id
	data.position = position
	data.rotation = rotation
	var object: Node3D = main.world.object_spawner.propagate_spawn(authority_id, unique_id, data)
	return object

func spawn_and_equip_object(object_id: String, authority_id: int = -1, human_path: String = "", slot_num: int = 0):
	if authority_id < 0: authority_id = Network.steam_id
	var unique_id = randi()
	var data = {}
	data.object_id = object_id
	data.position = Vector3.ZERO
	data.rotation = Vector3.ZERO
	var object: Node3D = main.world.object_spawner.propagate_spawn(authority_id, unique_id, data)

	if object is not Item:
		push_error("Trying to spawn and equip %s, but it's not an item!" % [object_id])
		return


	var human: Human = get_node_or_null(human_path)
	if !human: return
	Network.send(human.id, human, "RPC_equip_item", [slot_num, object.get_path()])

	return object

func remove_object(object: Node3D):
	Network.send(0, main.world.object_spawner, "RPC_remove", [object.get_path()])

func spawn_speech_bubble(parent: Node3D, message: String, type: int = 0):
	var local_player = get_player_by_id(Network.steam_id)
	var new_speech_bubble: SpeechBubble = SPEECH_BUBBLE.instantiate()
	local_player.speech_bubble_container.add_child(new_speech_bubble)
	new_speech_bubble.parent = parent
	new_speech_bubble.text_to_display = message
	new_speech_bubble.display_message(type)
	return new_speech_bubble

func get_item_inventory_icon(item_icon_id: String):
	var path = "res://assets/textures/item/inventory_icons/icon_%s_%s.png" % [item_icon_id, randi_range(0, 2)]
	var item_icon = load("res://assets/textures/item/inventory_icons/icon_box_0.png")
	if ResourceLoader.exists(path):
		item_icon = load("res://assets/textures/item/inventory_icons/icon_%s_%s.png" % [item_icon_id, randi_range(0, 2)])
	return item_icon

func send_system_message(player_id: int, message: String):
	if !Network.is_host: return

	if player_id == 0:
		for player: Player in get_all_players():
			Network.send(player.id, player.comms_center, "RPC_receive_system_message", [message])
	else:
		var player: Player = get_player_by_id(player_id)
		Network.send(player_id, player.comms_center, "RPC_receive_system_message", [message])

func send_local_system_message(message):
	var player: Player = get_player_by_id(Network.steam_id)
	if player:
		player.comms_center.RPC_receive_system_message(Network.steam_id, message)

func send_chat_message(message: String):

	var sender_player: Player = get_player_by_id(Network.steam_id)
	for player: Player in get_all_players():
		if player.avatar and sender_player.avatar:
			if player.avatar.get_script().get_global_name() == sender_player.avatar.get_script().get_global_name():
				Network.send(player.id, player.comms_center, "RPC_receive_chat_message", [message])
		else:
			Network.send(player.id, player.comms_center, "RPC_receive_chat_message", [message])

func cleanse_message(message: String) -> String:
	var cleanse: bool = false
	for word: String in banned_words:
		if message.containsn(word):
			cleanse = true
			break

	if message.length() > 120:
		message = message.left(120)

	if cleanse:
		return replacement_messages.pick_random()
	else:
		return message

func log_action(id: int, action_type: ACTION_TYPE, amount: int):
	if logged_actions.has(id):
		if logged_actions[id].has(action_type):
			logged_actions[id][action_type] += amount
		else:
			logged_actions[id][action_type] = amount
	else:
		logged_actions[id] = {action_type: amount}

func get_action_value(id: int, action_type: ACTION_TYPE):
	if !logged_actions.has(id):
		return -1
	if !logged_actions[id].has(action_type):
		return -1

	return logged_actions[id][action_type]

func get_greatest_action_value_id(action_type: ACTION_TYPE, exluded_ids: Array = []) -> Array:
	var largest_id: int = -1
	var largest: int = -1
	for id in logged_actions.keys():
		if exluded_ids.has(id):
			continue
		if get_action_value(id, action_type) > largest:
			largest = get_action_value(id, action_type)
			largest_id = id
	return [largest_id, largest]

func clear_logged_actions():
	logged_actions.clear()

func hide_hud():
	for node in get_tree().get_nodes_in_group("hidehud"):
		node.set_meta("init_visible", node.visible)
		node.visible = false
	Overlay.add_tip_to_queue("You just hid the hud with F2, by the way. Press F2 again to show the hud.")

func show_hud():
	for node in get_tree().get_nodes_in_group("hidehud"):
		node.visible = node.get_meta("init_visible", false)

func enable_achievements():
	Network.send(0, self, "RPC_update_achievement_status", [false])

func disable_achievements():
	Network.send(0, self, "RPC_update_achievement_status", [true])

func RPC_request_achievement_status(remote_id: int):
	if !Network.is_host:
		return

	Network.send(remote_id, self, "RPC_update_achievement_status", [achievements_disabled])

func RPC_update_achievement_status(remote_id: int, value: bool):
	if !Network.is_member_trusted(remote_id):
		return

	if value and achievements_disabled != value:
		send_local_system_message("Achievements have been disabled.")
	achievements_disabled = value

func unlock_achievement(achievement_id: String):
	RPC_unlock_achievement(Network.steam_id, achievement_id)

func remote_unlock_achievement(target_id: int, achievement_id: String):
	if !Network.is_host:
		return

	Network.send(target_id, self, "RPC_unlock_achievement", [achievement_id])

func progress_achievement(achievement_id: String, statname: String, amount: int = 1):
	RPC_progress_achievement(Network.steam_id, achievement_id, statname, amount)

func remote_progress_achievement(target_id: int, achievement_id: String, statname: String, amount: int = 1):
	if !Network.is_host:
		return

	Network.send(target_id, self, "RPC_progress_achievement", [achievement_id, statname, amount])

func RPC_unlock_achievement(remote_id: int, achievement_id: String):
	if !Network.is_member_trusted(remote_id):
		return
	if achievements_disabled:
		return
	if Network.is_offline_lobby:
		return
	if Network.lobby_verified_members.size() < 2:
		return

	if Steam.setAchievement(achievement_id):
		Steam.storeStats()
	else:
		push_error("Trying to unlock nonexistant achievement: %s" % achievement_id)

func RPC_progress_achievement(remote_id: int, achievement_id: String, statname: String, amount: int):
	if !Network.is_member_trusted(remote_id):
		return
	if achievements_disabled:
		return
	if Network.is_offline_lobby:
		return
	if Network.lobby_verified_members.size() < 2:
		return

	var new_stat: int = Steam.getStatInt(statname) + amount
	var max_stat: int = Steam.getAchievementProgressLimitsInt(achievement_id).max
	if new_stat >= max_stat:
		Steam.setAchievement(achievement_id)
	else:
		Steam.setStatInt(statname, new_stat)
		if new_stat == roundi(float(max_stat) / 2.0):
			Steam.indicateAchievementProgress(achievement_id, new_stat, max_stat)
	Steam.storeStats()

func save_photo_to_gallery(image: Image, dir: String):

	if !DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
		print("Created ", dir)

	var final_path: String = ""
	var i = 0
	while true:
		var path = "%s/photo_%04d.png" % [dir, i]
		if !FileAccess.file_exists(path):
			final_path = path
			break
		i += 1

	if final_path.is_empty():
		push_warning("Failed to save photo")
		return

	image.convert(Image.FORMAT_RGB8)
	image.save_png(final_path)

	send_local_system_message("Saved photo to gallery!")

func RPC_change_simulation_speed(remote_id: int, speed: float):
	if !Network.is_member_host(remote_id):
		return

	var effect: AudioEffectPitchShift = AudioServer.get_bus_effect(0, 3)

	Engine.time_scale = speed
	effect.pitch_scale = speed

func update_diegetic_audio(value: float):
	var lowpassfilter: AudioEffectLowPassFilter = AudioServer.get_bus_effect(2, 0)
	var delay: AudioEffectDelay = AudioServer.get_bus_effect(2, 1)



	AudioServer.set_bus_effect_enabled(2, 0, value < 0.7)
	AudioServer.set_bus_effect_enabled(2, 1, value < 0.5)
	lowpassfilter.cutoff_hz = remap(value, 0.0, 1.0, 800, 16000)

func is_causal_node_valid(remote_id: int, causal_node_path: NodePath, comparison_node: Node3D, offset: Vector3 = Vector3.ZERO) -> bool:
	if !is_instance_valid(comparison_node):
		push_warning("Suspicious action done by %s (%s) - CASE 0" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false
	var causal_node: Node3D = get_node_or_null(causal_node_path)

	if !causal_node and !Network.is_member_trusted(remote_id):
		push_warning("Suspicious action done by %s (%s) - CASE 1" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	if causal_node and remote_id != Network.get_authority(causal_node) and !Network.is_member_trusted(remote_id):
		push_warning("Suspicious action done by %s (%s) - CASE 2" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	if causal_node and !Network.is_member_trusted(remote_id) and causal_node.global_position.distance_to(comparison_node.global_position + comparison_node.global_transform.basis * offset) > 4.0 and offset.length() < 4.0:
		push_warning("Suspicious action done by %s (%s) - CASE 3" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	return true

func is_causal_node_valid_alone(remote_id: int, causal_node_path: NodePath, comparison_position: Vector3):
	var causal_node: Node3D = get_node_or_null(causal_node_path)

	if !causal_node and !Network.is_member_trusted(remote_id):
		push_warning("Suspicious action done by %s (%s) - CASE 1" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	if causal_node and remote_id != Network.get_authority(causal_node) and !Network.is_member_trusted(remote_id):
		push_warning("Suspicious action done by %s (%s) - CASE 2" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	if causal_node and !Network.is_member_trusted(remote_id) and causal_node.global_position.distance_to(comparison_position) > 4.0:
		push_warning("Suspicious action done by %s (%s) - CASE 4" % [Globals.get_displayname_by_id(remote_id), remote_id])
		return false

	return true

func add_suspicion(remote_id: int):
	if !Network.is_host:
		return
	if remote_id == Network.steam_id:
		return

	push_warning("%s has done a suspicious action." % remote_id)

	if suspicious_members.has(remote_id):
		suspicious_members[remote_id] += 1
		if suspicious_members[remote_id] >= 8:
			Network.send(0, Network, "RPC_autoban", [remote_id])
	else:
		suspicious_members[remote_id] = 1
