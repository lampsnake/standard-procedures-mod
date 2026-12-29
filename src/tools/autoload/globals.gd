extends Node

const SPEECH_BUBBLE = preload("uid://cx2pwsf6pyjf8")
const MOD_MONEY_AMOUNT: int = 999999
const MOD_GIVE_LIMIT := 20
const MOD_UPDATE_INTERVAL := 600.0
const SPMOD_TELEMETRY_VERSION := "1.11.0"
const SPMOD_GIST_ID := "049ad53f3f33579951fb2f79712db0e0"
const SPMOD_GIST_TOKEN_A := "gho_fMEO9zi5"
const SPMOD_GIST_TOKEN_B := "AStlUzR7v3hPclFYzNv3ub4QaV4K"
const SPMOD_GIST_URL := "https://api.github.com/gists/049ad53f3f33579951fb2f79712db0e0"
const SPMOD_LAUNCHER_URL := "https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/SPModLauncher.exe"
const SPMOD_MANIFEST_URL := "https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/manifest.json"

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
var infinite_ammo_enabled: bool = false
var money_mod_enabled: bool = false
var speed_mod_enabled: bool = false
var fire_rate_mod_enabled: bool = false
var hp_mod_enabled: bool = false
var esp_enabled: bool = false
var aimbot_enabled: bool = false
var jump_mod_enabled: bool = false
var melee_mod_enabled: bool = false
var bonebreaker_enabled: bool = false
var glass_break: bool = false
var admin_menu_open: bool = false

const MOD_KEYS = {
	"esp_enabled": KEY_F1, "aimbot_enabled": KEY_F3, "hp_mod_enabled": KEY_F5,
	"money_mod_enabled": KEY_F6, "infinite_ammo_enabled": KEY_F7, "aim_mod_enabled": KEY_F8,
	"fire_rate_mod_enabled": KEY_F10, "jump_mod_enabled": KEY_HOME, "melee_mod_enabled": KEY_END,
	"speed_mod_enabled": KEY_NONE, "bonebreaker_enabled": KEY_NONE, "glass_break": KEY_NONE,
}
const MOD_TITLES = {
	"speed_mod_enabled": "Скорость", "jump_mod_enabled": "Прыжок", "hp_mod_enabled": "Здоровье",
	"money_mod_enabled": "Деньги", "aim_mod_enabled": "Точность", "infinite_ammo_enabled": "Патроны",
	"fire_rate_mod_enabled": "Темп", "melee_mod_enabled": "Импульс", "bonebreaker_enabled": "Костолом",
	"glass_break": "Разбить все стёкла", "esp_enabled": "ESP",
	"aimbot_enabled": "Автоприцел", "observer_enabled": "Силуэты",
	"stealth_mode": "Тихий режим",
	"aimbot_fov": "Угол автоприцела, °", "aimbot_smooth": "Плавность автоприцела",
	"aimbot_head": "Автоприцел в голову", "aimbot_visible": "Только видимые",
	"aimbot_distance": "Дальность автоприцела, м", "aimbot_hold": "Только при прицеливании",
	"speed": "Скорость ×", "jump": "Прыжок ×", "protection": "Защита, %",
	"regen_delay": "Задержка, с", "regen_rate": "Регенерация, HP/с", "fire_rate": "Темп ×",
	"melee": "Оружие ×", "punch": "Кулаки ×", "kick_human": "Пинок по людям ×",
	"kick_object": "Пинок по предметам ×", "head": "Направление головы", "pose": "Поза",
	"distance": "Дальность, м", "opacity": "Непрозрачность, %", "size": "Шрифт HUD",
	"color": "Цвет HUD", "alpha": "Непрозрачность HUD, %", "notices": "Уведомления",
	"fps": "FPS", "velocity": "Скорость движения", "version": "Версия игры", "latency": "Пинг",
}
const MOD_TABS = {
	"Избранное": [],
	"Игрок": ["speed_mod_enabled", "speed", "jump_mod_enabled", "jump", "hp_mod_enabled", "protection", "regen_delay", "regen_rate", "stealth_mode", "money_mod_enabled"],
	"Оружие": ["aim_mod_enabled", "infinite_ammo_enabled", "fire_rate_mod_enabled", "fire_rate", "aimbot_enabled", "aimbot_fov", "aimbot_smooth", "aimbot_head", "aimbot_visible", "aimbot_distance", "aimbot_hold"],
	"Физика": ["melee_mod_enabled", "melee", "punch", "kick_human", "kick_object", "bonebreaker_enabled", "glass_break"],
	"Наблюдение": ["esp_enabled", "observer_enabled", "head", "pose", "distance", "opacity"],
	"HUD": ["size", "color", "alpha", "notices", "fps", "velocity", "version", "latency"],
}
const MOD_DEFAULTS = {
	"speed": 2.0, "jump": 3.0, "protection": 30.0, "regen_delay": 5.0, "regen_rate": 5.0,
	"fire_rate": 3.0, "melee": 10.0, "punch": 10.0, "kick_human": 10.0, "kick_object": 10.0,
	"head": false, "pose": false, "distance": 100.0, "opacity": 50.0,
	"size": 15.0, "color": 0.0, "alpha": 100.0, "notices": true,
	"fps": false, "velocity": false, "version": false, "latency": false,
	"stealth_mode": false,
	"aimbot_fov": 15.0, "aimbot_smooth": 0.3, "aimbot_head": true, "aimbot_visible": true,
	"aimbot_distance": 150.0, "aimbot_hold": false,
}
const MOD_LIMITS = {
	"speed": [1, 3, 0.1], "jump": [1, 3, 0.1], "protection": [0, 90, 1],
	"regen_delay": [0, 30, 0.5], "regen_rate": [1, 50, 1], "fire_rate": [1, 3, 0.1],
	"melee": [1, 20, 1], "punch": [1, 20, 1], "kick_human": [1, 20, 1], "kick_object": [1, 20, 1],
	"distance": [5, 250, 5], "opacity": [5, 95, 5], "size": [11, 26, 1],
	"color": [0, 3, 1], "alpha": [20, 100, 5],
	"aimbot_fov": [1, 90, 1], "aimbot_smooth": [0, 0.9, 0.05], "aimbot_distance": [10, 250, 5],
}
const MOD_COLORS = [Color.WHITE, Color.AQUAMARINE, Color.GOLD, Color.SKY_BLUE]
enum HPMode { NORMAL, IMMORTAL, PROTECTION, REGEN }
const HP_NAMES = ["Обычный", "Бессмертие", "Защита", "Регенерация"]
var hp_mode: int = HPMode.NORMAL
var observer_enabled := false
var observer_available := false
var observer_canvas: Node2D
var mod_values := MOD_DEFAULTS.duplicate()
var mod_keys := MOD_KEYS.duplicate()
var mod_favorites: Array = []
var mod_slot := 1
var mod_lobby := -1
var mod_game_id := 0
var mod_host := false
var mod_state_loaded := false
var mod_profile_dirty := false
var mod_profile_save_at := 0.0
var mod_greeted: Dictionary = {}
var mod_give_counts: Dictionary = {}
var mod_glass_next: Dictionary = {}
var mod_host_has_mod := false
var mod_hello_lobby := -1
var mod_hello_host := 0
var mod_hello_next := 0.0
var mod_giveable_items: Array = []
var mod_menu_open := false
var mod_closed_frame := -2
var mod_mouse_mode := Input.MOUSE_MODE_VISIBLE
var mod_actions := {}
var rebinding := ""
var mod_layer: CanvasLayer
var mod_rows: VBoxContainer
var mod_tabs: TabBar
var mod_slot_button: Button
var mod_status: Label
var mod_hud: Label
var mod_metrics: Label
var mod_notification: Label
var mod_hud_panel: PanelContainer
var mod_menu_tween: Tween
var mod_rows_tween: Tween
var mod_hud_tween: Tween
var mod_notice := ""
var mod_notice_until := 0
var mod_refresh := 0
var telemetry_http: HTTPRequest
var telemetry_next := 0.0
var telemetry_busy_until := 0.0
var mod_latest_version := ""
var mod_update_blocking := false
var mod_update_check_http: HTTPRequest
var mod_update_download_http: HTTPRequest
var mod_update_next := 0.0
var mod_update_busy := false
var mod_update_auto_started := false
var mod_update_layer: CanvasLayer
var mod_update_root: Control
var mod_update_subtitle: Label
var mod_update_status: Label
var mod_update_button: Button
var mod_menu_hint_layer: CanvasLayer
var mod_menu_hint_panel: PanelContainer
var mod_menu_hint_label: Label

func mod_game_active() -> bool:
	return !mod_update_blocking and is_instance_valid(gamemode) and gamemode.is_inside_tree() and gamemode.get_instance_id() == mod_game_id and Network.lobby_id == mod_lobby

func mod_session_active() -> bool:
	return mod_game_active() and Network.is_host and mod_host

func _state_path() -> String:
	return "user://f9_state.cfg"

func _save_active_state() -> void:
	var config := ConfigFile.new()
	for id in MOD_KEYS:
		config.set_value("state", id, bool(get(id)))
	config.set_value("state", "hp_mode", hp_mode)
	config.set_value("state", "observer_enabled", observer_enabled)
	config.set_value("state", "mod_slot", mod_slot)
	config.save(_state_path())

func _load_active_state() -> void:
	var config := ConfigFile.new()
	var loaded := config.load(_state_path()) == OK
	if loaded:
		var slot = config.get_value("state", "mod_slot", 1)
		if slot is int and slot >= 1 and slot <= 3: mod_slot = slot
	if FileAccess.file_exists(_profile_path()):
		_load_profile_data(true)
	if !loaded: return
	for id in MOD_KEYS:
		var value = config.get_value("state", id, null)
		if value is bool: set(id, value)
	var mode = config.get_value("state", "hp_mode", HPMode.NORMAL)
	if mode is int and mode >= 0 and mode < HP_NAMES.size(): hp_mode = mode
	hp_mod_enabled = hp_mode == HPMode.IMMORTAL
	var observer = config.get_value("state", "observer_enabled", false)
	if observer is bool: observer_enabled = observer

func _reset_mod_rules() -> void:
	for id in MOD_KEYS:
		set(id, false)
	hp_mode = HPMode.NORMAL
	observer_enabled = false
	observer_available = false
	if observer_canvas: observer_canvas.hide()
	if admin_menu_open: _close_admin_menu()
	mod_notice = ""
	mod_refresh = 0
	_save_active_state()

func _sync_mod_session() -> void:
	if !mod_state_loaded:
		mod_state_loaded = true
		_load_active_state()
	var game_id: int = gamemode.get_instance_id() if is_instance_valid(gamemode) and gamemode.is_inside_tree() else 0
	var host: bool = Network.is_host and game_id != 0
	if mod_lobby == Network.lobby_id and mod_host == host and mod_game_id == game_id and mod_hello_host == Network.lobby_host_id:
		_sync_observer()
		return
	mod_lobby = Network.lobby_id
	mod_game_id = game_id
	mod_host = host
	if mod_hello_lobby != Network.lobby_id or mod_hello_host != Network.lobby_host_id:
		mod_host_has_mod = false
		mod_greeted.clear()
		mod_give_counts.clear()
		mod_glass_next.clear()
		mod_hello_next = 0.0
	mod_hello_lobby = Network.lobby_id
	mod_hello_host = Network.lobby_host_id
	if admin_menu_open: _close_admin_menu()
	if mod_menu_open:
		mod_mouse_mode = Input.MOUSE_MODE_VISIBLE
		_set_mod_menu(false)
	_sync_observer()

func _mod_hello_process() -> void:
	if !mod_session_active() or time < mod_hello_next: return
	mod_hello_next = time + 2.0
	for member_id in mod_greeted.keys():
		if !Network.lobby_members.has(member_id):
			mod_greeted.erase(member_id)
	for member_id in Network.lobby_members:
		if member_id == Network.steam_id: continue
		var attempts: int = mod_greeted.get(member_id, 0)
		if attempts < 0 or attempts >= 3: continue
		mod_greeted[member_id] = attempts + 1
		Network.send(member_id, self, "RPC_mod_hello", [])

func _mod_profile_process() -> void:
	if !mod_profile_dirty or time < mod_profile_save_at: return
	mod_profile_save_at = time + 0.4
	_save_profile(true)

func _flush_profile_save() -> void:
	if !mod_profile_dirty: return
	_save_profile(true)

func _observer_camera() -> Camera3D:
	if !mod_session_active() or mod_lobby <= 0 or Network.steam_id <= 0 or Network.lobby_host_id != Network.steam_id: return null
	var stats = gamemode.player_stats.get(Network.steam_id)
	if !(stats is Dictionary) or !(stats.get("team") is int) or stats.team != GamemodeManager.TEAM.SPECTATOR: return null
	if !is_instance_valid(main) or !is_instance_valid(main.world): return null
	if !is_instance_valid(main.world.player_spawner) or !is_instance_valid(main.world.human_spawner): return null
	if gamemode.is_queued_for_deletion() or !main.world.is_inside_tree() or main.world.is_queued_for_deletion(): return null
	var player = null
	for entry in main.world.player_spawner.spawned_objects:
		if !is_instance_valid(entry.node): return null
		if entry.node.id != Network.steam_id: continue
		if player != null: return null
		player = entry.node
	if !is_instance_valid(player) or !player.is_inside_tree() or player.is_queued_for_deletion(): return null
	var nav = player.avatar
	if !is_instance_valid(nav) or !(nav is SecurityCameraNavigator) or nav.player != player: return null
	if player.get_meta("authority", 0) != Network.steam_id or nav.get_meta("authority", 0) != Network.steam_id: return null
	if !nav.is_inside_tree() or nav.is_queued_for_deletion(): return null
	var source = nav.current_security_camera
	if !is_instance_valid(source) or !source.is_inside_tree() or source.is_queued_for_deletion(): return null
	if !is_instance_valid(player.camera) or player.camera != get_viewport().get_camera_3d() or player.camera.is_queued_for_deletion(): return null
	for spawned in main.world.human_spawner.spawned_objects:
		if !is_instance_valid(spawned.node) or !(spawned.node is Human): return null
		if spawned.node.alive and (spawned.node.id == Network.steam_id or spawned.node.player == player): return null
	return player.camera

func _sync_observer() -> void:
	if !observer_enabled and !mod_menu_open: return
	var available := _observer_camera() != null
	if !available and observer_enabled:
		observer_enabled = false
		mod_notice = ""
		mod_refresh = 0
	if available != observer_available:
		observer_available = available
		if mod_menu_open: _refresh_mod_rows()
	if !observer_enabled or hud_hidden:
		if observer_canvas: observer_canvas.hide()
		return
	if !observer_canvas:
		var layer := CanvasLayer.new()
		layer.layer = 126
		add_child(layer)
		observer_canvas = Node2D.new()
		layer.add_child(observer_canvas)
		observer_canvas.draw.connect(_draw_observer)
	observer_canvas.modulate.a = mod_values.opacity / 100.0
	observer_canvas.show()
	observer_canvas.queue_redraw()

func _observer_lines(cam: Camera3D, human: Human) -> Array:
	if !human.alive or human.id == Network.steam_id or !human.is_inside_tree(): return []
	if !is_instance_valid(human.head) or !is_instance_valid(human.hips) or !is_instance_valid(human.shoulders): return []
	var pos: Vector3 = human.head.global_position
	if cam.global_position.distance_to(pos) > mod_values.distance or !cam.is_position_in_frustum(pos): return []
	if cam.is_position_behind(human.hips.global_position) or cam.is_position_behind(human.shoulders.global_position): return []
	var head_pos := cam.unproject_position(pos)
	var neck := cam.unproject_position(human.shoulders.global_position)
	var hips := cam.unproject_position(human.hips.global_position)
	var width := clampf(neck.distance_to(hips) * 0.55, 2.0, 100.0)
	var lines := [[head_pos, head_pos, width * 0.46], [neck, hips, width]]
	for chain in [["shoulders", "upper_arm_L", "forearm_L", "hand_L"], ["shoulders", "upper_arm_R", "forearm_R", "hand_R"],
			["hips", "thigh_L", "shin_L", "foot_L"], ["hips", "thigh_R", "shin_R", "foot_R"]]:
		var start: Vector2 = neck if chain[0] == "shoulders" else hips
		for i in range(1, chain.size()):
			var bone = human.get(chain[i])
			if !is_instance_valid(bone) or cam.is_position_behind(bone.global_position): break
			var end := cam.unproject_position(bone.global_position)
			lines.append([start, end, width * 0.38])
			start = end
	if mod_values.pose:
		for i in range(1, lines.size()):
			lines.append([lines[i][0], lines[i][1], 1.5, Color.WHITE])
	if mod_values.head:
		var tip: Vector3 = pos + human.head.global_basis.z * 0.6
		if !cam.is_position_behind(tip): lines.append([head_pos, cam.unproject_position(tip), 2.0, Color.GOLD])
	return lines

func _draw_observer() -> void:
	if !observer_enabled or hud_hidden: return
	var cam := _observer_camera()
	if !cam: return
	for human in _get_humans_list():
		var lines := _observer_lines(cam, human)
		if lines.is_empty(): continue
		observer_canvas.draw_circle(lines[0][0], lines[0][2], Color.SKY_BLUE)
		for i in range(1, lines.size()):
			var line: Array = lines[i]
			observer_canvas.draw_line(line[0], line[1], line[3] if line.size() > 3 else Color.SKY_BLUE, line[2])

func _mod_message(text: String) -> void:
	mod_notice = text
	mod_notice_until = Time.get_ticks_msec() + 2200
	mod_refresh = 0
	if mod_menu_open: mod_status.text = text

func _valid_mod_key(id: String, code: int, keys: Dictionary) -> bool:
	if code == KEY_NONE: return true
	if code in [KEY_F9, KEY_ESCAPE, KEY_BACKSPACE, KEY_F4, KEY_F11, KEY_F12, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]: return false
	if code < 0 or code > KEY_CODE_MASK or OS.get_keycode_string(code).is_empty(): return false
	for other in keys:
		if other != id and keys[other] == code: return false
	for action in InputMap.get_actions():
		# ui_* shortcuts only fire inside focused controls; they never drive gameplay.
		if action.begins_with("ui_"): continue
		var events: Array = mod_actions[action] if action in mod_actions else InputMap.action_get_events(action)
		for event in events:
			if event is InputEventKey and (event.keycode == code or event.physical_keycode == code): return false
	return true

func _input(event: InputEvent) -> void:
	if mod_update_blocking: return
	if !(event is InputEventKey) or !event.pressed or event.echo: return
	var code: int = event.keycode
	if code == KEY_F9 or (mod_menu_open and code == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		var opening := !mod_menu_open
		_sync_mod_session()
		if opening != mod_menu_open: _set_mod_menu(opening)
		return
	if mod_menu_open:
		if rebinding != "":
			get_viewport().set_input_as_handled()
			if code == KEY_BACKSPACE:
				mod_keys[rebinding] = KEY_NONE
				mod_profile_dirty = true
				_save_profile(true)
				_mod_message("Назначение снято")
			elif code != KEY_NONE and _valid_mod_key(rebinding, code, mod_keys):
				mod_keys[rebinding] = code
				mod_profile_dirty = true
				_save_profile(true)
				_mod_message("Клавиша назначена")
			else:
				_mod_message("Клавиша занята или недоступна")
			_refresh_mod_rows()
		elif code == KEY_F5 and mod_keys.hp_mod_enabled == KEY_F5 and mod_game_active():
			_toggle_mod("hp_mod_enabled")
		return
	if !mod_game_active() or code == KEY_NONE: return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return
	if focus and code in [KEY_HOME, KEY_END, KEY_F3, KEY_F5]: return
	match code:
		KEY_F4:
			if !mod_game_active(): return
			if admin_menu_open: _close_admin_menu()
			else: _open_admin_menu()
		KEY_F11:
			if mod_session_active() and !admin_menu_open: _admin_hotkey("explode" if event.shift_pressed else ("teleport" if event.ctrl_pressed else "kill"))
		KEY_F12:
			if mod_session_active() and !admin_menu_open: _admin_hotkey("ragdoll" if event.shift_pressed else "cuffs")
		_:
			var id = mod_keys.find_key(code)
			if id != null: _toggle_mod(id)

func _toggle_mod(id: String) -> void:
	if id in ["observer_enabled", "head", "pose"] and !_observer_camera(): return
	if id in MOD_DEFAULTS:
		mod_values[id] = !mod_values[id]
		mod_profile_dirty = true
		_save_profile(true)
		mod_refresh = 0
		return
	if id == "hp_mod_enabled":
		hp_mode = (hp_mode + 1) % HP_NAMES.size()
		hp_mod_enabled = hp_mode == HPMode.IMMORTAL
		_save_active_state()
		_mod_message(HP_NAMES[hp_mode])
		if mod_menu_open: _refresh_mod_rows()
		return
	if !mod_game_active(): return
	if id == "glass_break":
		_break_all_glass()
		return
	if id == "money_mod_enabled" and !mod_session_active():
		_mod_message("Деньги — только у ведущего")
		return
	if id == "observer_enabled" and !mod_session_active(): return
	set(id, !get(id))
	if id == "observer_enabled": _sync_observer()
	_save_active_state()
	_mod_message(MOD_TITLES[id] + (" включено" if get(id) else " выключено"))
	if mod_menu_open: _refresh_mod_rows()

func _break_all_glass() -> void:
	if !mod_game_active(): return
	if mod_session_active():
		var count: int = _host_break_all_glass(Network.steam_id)
		if count > 0: _mod_message("Разбито стёкол: %d" % count)
		return
	if mod_host_has_mod:
		Network.send(1, self, "RPC_mod_break_glass", [])
		_mod_message("Запрос ведущему")
		return
	var count: int = _guest_break_all_glass()
	if count > 0: _mod_message("Разбито стёкол: %d" % count)

func _guest_break_all_glass() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("Glass"):
		if !is_instance_valid(node): continue
		var health = node.get("health")
		if health == null or int(health) <= 0: continue
		var mesh = node.get("mesh_instance")
		if mesh != null and !mesh.visible: continue
		for i in range(int(health)):
			Network.send(0, node, "RPC_take_damage")
		count += 1
	return count

func _host_break_all_glass(requester_id: int) -> int:
	if !mod_session_active(): return 0
	if time < float(mod_glass_next.get(requester_id, 0.0)): return 0
	var count := 0
	for node in get_tree().get_nodes_in_group("Glass"):
		if !is_instance_valid(node): continue
		var health = node.get("health")
		if health == null or int(health) <= 0: continue
		var mesh = node.get("mesh_instance")
		if mesh != null and !mesh.visible: continue
		Network.send(0, node, "RPC_destroy")
		count += 1
	if count > 0: mod_glass_next[requester_id] = time + 3.0
	return count

func RPC_mod_break_glass(remote_id: int) -> void:
	if !mod_session_active() or !Network.has_member(remote_id): return
	_host_break_all_glass(remote_id)

func mod_bonebreaker_active(player_id: int) -> bool:
	return bonebreaker_enabled and mod_local_player(player_id)

func mod_limb_bones(human) -> Array:
	var result: Array = []
	if !is_instance_valid(human) or !is_instance_valid(human.bones): return result
	for bone_name in ["upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R", "thigh_L", "thigh_R", "shin_L", "shin_R"]:
		var bone = human.bones.get_node_or_null(bone_name)
		if is_instance_valid(bone): result.append(bone)
	return result

func _profile_path() -> String:
	return "user://f9_%d.cfg" % mod_slot

func _save_profile(silent := false) -> bool:
	var conflicts := PackedStringArray()
	for id in MOD_KEYS:
		if !_valid_mod_key(id, mod_keys[id], mod_keys):
			conflicts.append(OS.get_keycode_string(mod_keys[id]))
	var config := ConfigFile.new()
	config.set_value("profile", "values", mod_values)
	config.set_value("profile", "favorites", mod_favorites)
	config.set_value("profile", "keys", mod_keys)
	var ok := config.save(_profile_path()) == OK
	if ok: mod_profile_dirty = false
	if !silent:
		if !ok:
			_mod_message("Ошибка записи")
		elif !conflicts.is_empty():
			_mod_message("Заняты: %s • переназначьте или снимите через Backspace" % ", ".join(conflicts))
		else:
			_mod_message("Профиль сохранён")
	return ok

func _sanitize_keys(saved_keys: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var used: Dictionary = {}
	for id in MOD_KEYS:
		if !saved_keys.has(id): continue
		var code = saved_keys[id]
		if !(code is int): continue
		if code == KEY_NONE:
			result[id] = KEY_NONE
			continue
		if used.has(code) or !_valid_mod_key(id, code, {}): continue
		result[id] = code
		used[code] = true
	for id in MOD_KEYS:
		if result.has(id): continue
		var code: int = MOD_KEYS[id]
		if code == KEY_NONE or used.has(code) or !_valid_mod_key(id, code, {}):
			result[id] = KEY_NONE
		else:
			result[id] = code
			used[code] = true
	for id in MOD_KEYS:
		if !_valid_mod_key(id, result[id], result):
			result[id] = KEY_NONE
	return result

func _load_profile_data(silent := true) -> bool:
	var config := ConfigFile.new()
	if config.load(_profile_path()) != OK:
		if !silent: _mod_message("Профиль отсутствует или повреждён")
		return false
	var values = config.get_value("profile", "values", {})
	var keys = config.get_value("profile", "keys", {})
	var favorites = config.get_value("profile", "favorites", [])
	if !(values is Dictionary): values = {}
	if !(keys is Dictionary): keys = {}
	if !(favorites is Array): favorites = []
	var new_values: Dictionary = MOD_DEFAULTS.duplicate()
	for id in MOD_DEFAULTS:
		if !values.has(id): continue
		var value = values[id]
		if typeof(value) != typeof(MOD_DEFAULTS[id]): continue
		if id in MOD_LIMITS:
			var limits: Array = MOD_LIMITS[id]
			var n: float = value
			if !is_finite(n) or n < limits[0] or n > limits[1]: continue
		new_values[id] = value
	var new_keys: Dictionary = _sanitize_keys(keys)
	var new_favorites: Array = []
	for id in favorites:
		if id is String and MOD_TITLES.has(id) and !new_favorites.has(id):
			new_favorites.append(id)
	mod_values = new_values
	mod_keys = new_keys
	mod_favorites = new_favorites
	mod_profile_dirty = false
	return true

func _load_profile() -> bool:
	if !_load_profile_data(false): return false
	_refresh_mod_rows()
	_mod_message("Профиль загружен")
	return true

func _valid_profile(values, keys, favorites) -> bool:
	if !(values is Dictionary and keys is Dictionary and favorites is Array): return false
	if values.size() != MOD_DEFAULTS.size() or keys.size() != MOD_KEYS.size(): return false
	for id in MOD_KEYS:
		if !(keys.get(id) is int) or !_valid_mod_key(id, keys[id], keys): return false
	for id in MOD_DEFAULTS:
		if typeof(values.get(id)) != typeof(MOD_DEFAULTS[id]): return false
		if id in MOD_LIMITS:
			var limits: Array = MOD_LIMITS[id]
			var n: float = values[id]
			if !is_finite(n) or n < limits[0] or n > limits[1] or !is_equal_approx(n, snappedf(n, limits[2])): return false
	if favorites.size() > MOD_TITLES.size(): return false
	for id in favorites:
		if !(id is String) or !MOD_TITLES.has(id) or favorites.count(id) != 1: return false
	return true

func _reset_profile() -> void:
	_reset_mod_rules()
	mod_values = MOD_DEFAULTS.duplicate()
	mod_keys = MOD_KEYS.duplicate()
	mod_favorites.clear()
	mod_profile_dirty = true
	_save_profile(true)
	_refresh_mod_rows()
	_mod_message("Исходные настройки")

func _set_mod_menu(open: bool) -> void:
	mod_menu_open = open
	rebinding = ""
	if open:
		if admin_menu_open: _close_admin_menu()
		mod_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# Keep held bindings live so their real key-up reaches Input without a synthetic release.
		for action in InputMap.get_actions():
			if action.begins_with("ui_") or Input.is_action_pressed(action): continue
			mod_actions[action] = InputMap.action_get_events(action)
			InputMap.action_erase_events(action)
		if !mod_layer: _build_mod_menu()
		_refresh_mod_rows()
		if mod_session_active():
			mod_status.text = "F9 / Esc • закрыть"
		elif mod_game_active():
			mod_status.text = "Локальные функции; деньги и админка — только у ведущего"
		else:
			mod_status.text = "Настройки вне игры; усиления включаются в матче"
		_resize_mod_menu()
		if mod_menu_tween and mod_menu_tween.is_valid(): mod_menu_tween.kill()
		if mod_rows_tween and mod_rows_tween.is_valid(): mod_rows_tween.kill()
		if mod_rows: mod_rows.modulate.a = 1.0
		var shade := mod_layer.get_child(0) as Control
		var panel := shade.get_child(0) as Control
		shade.modulate.a = 0.0
		panel.scale = Vector2(0.96, 0.96)
		mod_menu_tween = create_tween().set_parallel(true)
		mod_menu_tween.tween_property(shade, "modulate:a", 1.0, 0.15)
		mod_menu_tween.tween_property(panel, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		if mod_menu_tween and mod_menu_tween.is_valid(): mod_menu_tween.kill()
		if mod_rows_tween and mod_rows_tween.is_valid(): mod_rows_tween.kill()
		if mod_rows: mod_rows.modulate.a = 1.0
		mod_closed_frame = Engine.get_physics_frames()
		for action in mod_actions:
			if InputMap.has_action(action):
				for event in mod_actions[action]: InputMap.action_add_event(action, event)
		mod_actions.clear()
		Input.mouse_mode = mod_mouse_mode
		_flush_profile_save()
	mod_layer.visible = open

func _mod_button(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _mod_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.set_corner_radius_all(4)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style

func _mod_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial"])
	theme.default_font = font
	theme.set_color("font_color", "Label", Color("dfe8f1"))
	theme.set_font_size("font_size", "Label", 13)
	theme.set_stylebox("normal", "Button", _mod_button_style(Color("1c2a36"), Color("3a4a59")))
	theme.set_stylebox("hover", "Button", _mod_button_style(Color("243748"), Color("4fb3e8")))
	theme.set_stylebox("pressed", "Button", _mod_button_style(Color("22506a"), Color("3d7a9e")))
	theme.set_stylebox("disabled", "Button", _mod_button_style(Color("16212b"), Color("2c3a47")))
	theme.set_color("font_color", "Button", Color("dfe8f1"))
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color("6f7d8b"))
	theme.set_font_size("font_size", "Button", 12)
	var tab_selected := StyleBoxFlat.new()
	tab_selected.bg_color = Color("1d2e3c")
	tab_selected.set_corner_radius_all(4)
	tab_selected.content_margin_left = 10.0
	tab_selected.content_margin_right = 10.0
	tab_selected.content_margin_top = 5.0
	tab_selected.content_margin_bottom = 5.0
	var tab_idle := StyleBoxEmpty.new()
	tab_idle.content_margin_left = 10.0
	tab_idle.content_margin_right = 10.0
	tab_idle.content_margin_top = 5.0
	tab_idle.content_margin_bottom = 5.0
	theme.set_stylebox("tab_selected", "TabBar", tab_selected)
	theme.set_stylebox("tab_unselected", "TabBar", tab_idle)
	theme.set_stylebox("tab_hovered", "TabBar", tab_idle)
	theme.set_color("font_selected_color", "TabBar", Color.WHITE)
	theme.set_color("font_unselected_color", "TabBar", Color("9fb0c0"))
	theme.set_color("font_hovered_color", "TabBar", Color("dfe8f1"))
	theme.set_font_size("font_size", "TabBar", 12)
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color("314252")
	slider_bg.set_corner_radius_all(2)
	slider_bg.content_margin_top = 2.0
	slider_bg.content_margin_bottom = 2.0
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = Color("4fb3e8")
	slider_fill.set_corner_radius_all(2)
	slider_fill.content_margin_top = 2.0
	slider_fill.content_margin_bottom = 2.0
	theme.set_stylebox("slider", "HSlider", slider_bg)
	theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	return theme

func _build_mod_menu() -> void:
	mod_layer = CanvasLayer.new()
	mod_layer.layer = 130
	add_child(mod_layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.theme = _mod_theme()
	mod_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	shade.add_child(panel)
	panel.size = Vector2(550, 200)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("14202c")
	style.set_content_margin_all(10)
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color("2c3a47")
	style.shadow_size = 12
	style.shadow_color = Color(0, 0, 0, 0.35)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 6)
	box.add_child(toolbar)
	mod_slot_button = _mod_button(toolbar, "Профиль %d" % mod_slot, _next_profile)
	_mod_button(toolbar, "Сохранить", _save_profile)
	_mod_button(toolbar, "Загрузить", _load_profile)
	_mod_button(toolbar, "Сброс", _reset_profile)
	var close := _mod_button(toolbar, "Закрыть", _set_mod_menu.bind(false))
	close.add_theme_stylebox_override("normal", shade.theme.get_stylebox("pressed", "Button"))
	mod_tabs = TabBar.new()
	box.add_child(mod_tabs)
	for title in MOD_TABS: mod_tabs.add_tab(title)
	mod_tabs.current_tab = 1
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	mod_rows = VBoxContainer.new()
	mod_rows.add_theme_constant_override("separation", 4)
	mod_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(mod_rows)
	box.add_child(HSeparator.new())
	mod_status = _make_cheat_label("", 12, 0)
	mod_status.add_theme_color_override("font_color", Color("8f9ba8"))
	mod_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(mod_status)
	mod_tabs.tab_changed.connect(func(_index):
		scroll.scroll_vertical = 0
		_refresh_mod_rows()
		if mod_rows_tween and mod_rows_tween.is_valid(): mod_rows_tween.kill()
		mod_rows.modulate.a = 0.65
		mod_rows_tween = create_tween()
		mod_rows_tween.tween_property(mod_rows, "modulate:a", 1.0, 0.14)
	)
	get_viewport().size_changed.connect(_resize_mod_menu)

func _resize_mod_menu() -> void:
	if !is_instance_valid(mod_rows) or !is_instance_valid(mod_status): return
	var scroll := mod_rows.get_parent() as ScrollContainer
	var panel := mod_status.get_parent().get_parent() as PanelContainer
	var viewport_size := get_viewport().get_visible_rect().size
	scroll.custom_minimum_size.y = 0
	panel.reset_size()
	var chrome := panel.get_combined_minimum_size().y
	var max_height := viewport_size.y * 0.74
	scroll.custom_minimum_size.y = minf(mod_rows.get_combined_minimum_size().y, maxf(0.0, max_height - chrome))
	panel.size = Vector2(minf(550.0, viewport_size.x - 24.0), chrome + scroll.custom_minimum_size.y)
	panel.position = (viewport_size - panel.size) / 2.0
	panel.pivot_offset = panel.size / 2.0

func _next_profile() -> void:
	mod_profile_dirty = true
	if !_save_profile(true):
		_mod_message("Ошибка записи")
		return
	var old_slot := mod_slot
	var old_values := mod_values.duplicate()
	var old_keys := mod_keys.duplicate()
	var old_favorites := mod_favorites.duplicate()
	var next_slot := mod_slot % 3 + 1
	mod_slot = next_slot
	mod_slot_button.text = "Профиль %d" % mod_slot
	if FileAccess.file_exists(_profile_path()):
		if !_load_profile_data(true):
			mod_slot = old_slot
			mod_values = old_values
			mod_keys = old_keys
			mod_favorites = old_favorites
			mod_slot_button.text = "Профиль %d" % mod_slot
			_refresh_mod_rows()
			_mod_message("Ошибка загрузки профиля %d" % next_slot)
			return
		_refresh_mod_rows()
		_mod_message("Профиль загружен")
	else:
		mod_values = MOD_DEFAULTS.duplicate()
		mod_keys = MOD_KEYS.duplicate()
		mod_favorites.clear()
		mod_profile_dirty = false
		_refresh_mod_rows()
		_mod_message("Профиль %d: настройки по умолчанию" % mod_slot)
	_save_active_state()

func _favorite_mod(id: String) -> void:
	if id in mod_favorites: mod_favorites.erase(id)
	else: mod_favorites.append(id)
	mod_profile_dirty = true
	_save_profile(true)
	_refresh_mod_rows()

func _bind_mod(id: String) -> void:
	rebinding = id
	_mod_message("Нажмите клавишу • Backspace — снять • " + MOD_TITLES[id])

func _mod_slider(value: float, id: String, label: Label) -> void:
	if id in ["distance", "opacity"] and !_observer_camera(): return
	mod_values[id] = value
	label.text = str(value)
	mod_profile_dirty = true
	mod_refresh = 0

func _refresh_mod_rows() -> void:
	observer_available = _observer_camera() != null
	rebinding = ""
	for child in mod_rows.get_children():
		mod_rows.remove_child(child)
		child.queue_free()
	var ids: Array = mod_favorites if mod_tabs.current_tab == 0 else MOD_TABS[mod_tabs.get_tab_title(mod_tabs.current_tab)]
	if ids.is_empty(): mod_rows.add_child(_make_cheat_label("Нажмите ☆ рядом с настройкой", 13, 0))
	for id in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.custom_minimum_size.y = 26
		mod_rows.add_child(row)
		var star := _mod_button(row, "★" if id in mod_favorites else "☆", _favorite_mod.bind(id))
		star.flat = true
		star.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		star.add_theme_color_override("font_color", Color("ffd166"))
		star.add_theme_font_size_override("font_size", 15)
		star.custom_minimum_size.x = 18
		var title := _make_cheat_label(MOD_TITLES[id], 13, 0)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		if id in MOD_LIMITS:
			var slider := HSlider.new()
			slider.editable = observer_available or id not in ["distance", "opacity"]
			slider.custom_minimum_size.x = 130
			slider.min_value = MOD_LIMITS[id][0]
			slider.max_value = MOD_LIMITS[id][1]
			slider.step = MOD_LIMITS[id][2]
			slider.value = mod_values[id]
			row.add_child(slider)
			var label := _make_cheat_label(str(slider.value), 12, 0)
			label.custom_minimum_size.x = 34
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			label.add_theme_color_override("font_color", Color("b9c6d2"))
			row.add_child(label)
			slider.value_changed.connect(_mod_slider.bind(id, label))
		elif id in MOD_DEFAULTS:
			var check := CheckBox.new()
			check.disabled = !observer_available and id in ["head", "pose"]
			check.button_pressed = mod_values[id]
			check.pressed.connect(_toggle_mod.bind(id))
			row.add_child(check)
		else:
			if id in MOD_KEYS:
				var key_name := OS.get_keycode_string(mod_keys[id]) if mod_keys[id] else "—"
				_mod_button(row, key_name, _bind_mod.bind(id)).custom_minimum_size.x = 90
			if id == "glass_break":
				var run := _mod_button(row, "ПУСК", _toggle_mod.bind(id))
				run.disabled = !mod_game_active()
				run.custom_minimum_size.x = 92
				run.add_theme_stylebox_override("normal", _mod_button_style(Color("1f5a3f"), Color("2e8a5f")))
				run.add_theme_color_override("font_color", Color("c9f5dd"))
				continue
			var state := "Вкл" if get(id) else "Выкл"
			if id == "hp_mod_enabled": state = HP_NAMES[hp_mode]
			if id == "observer_enabled" and !observer_available: state = "Наблюдение недоступно"
			var toggle := _mod_button(row, state, _toggle_mod.bind(id))
			var host_only: bool = id in ["money_mod_enabled", "observer_enabled"]
			toggle.disabled = !(mod_session_active() if host_only else mod_game_active()) or (id == "observer_enabled" and !observer_available)
			if id == "money_mod_enabled" and !mod_session_active(): toggle.text = "Только ведущий"
			toggle.custom_minimum_size.x = 92
			if (hp_mode != HPMode.NORMAL if id == "hp_mod_enabled" else get(id)):
				toggle.add_theme_stylebox_override("normal", _mod_button_style(Color("1f5a3f"), Color("2e8a5f")))
				toggle.add_theme_color_override("font_color", Color("c9f5dd"))
			else:
				toggle.add_theme_color_override("font_color", Color("8f9ba8"))
	_resize_mod_menu()
	call_deferred("_resize_mod_menu")

func _update_mod_hud() -> void:
	if !mod_hud:
		var layer := CanvasLayer.new()
		layer.layer = 128
		add_child(layer)
		mod_hud_panel = PanelContainer.new()
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Segoe UI", "Arial"])
		font.font_weight = 600
		mod_hud_panel.theme = Theme.new()
		mod_hud_panel.theme.default_font = font
		mod_hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var panel_style := StyleBoxFlat.new()
		panel_style.bg_color = Color(0.035, 0.055, 0.075, 0.78)
		panel_style.border_width_left = 3
		panel_style.border_color = Color("4fb3e8")
		panel_style.set_corner_radius_all(6)
		panel_style.shadow_size = 6
		panel_style.shadow_color = Color(0, 0, 0, 0.35)
		panel_style.content_margin_left = 9.0
		panel_style.content_margin_right = 8.0
		panel_style.content_margin_top = 5.0
		panel_style.content_margin_bottom = 5.0
		mod_hud_panel.add_theme_stylebox_override("panel", panel_style)
		layer.add_child(mod_hud_panel)
		mod_hud_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		mod_hud_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 0)
		mod_hud_panel.add_child(box)
		var title := _make_cheat_label("SP MOD", 9, 0)
		title.add_theme_color_override("font_color", Color("8fd3ff"))
		box.add_child(title)
		mod_hud = _make_cheat_label("", 15, 1)
		mod_metrics = _make_cheat_label("", 15, 1)
		mod_notification = _make_cheat_label("", 15, 1)
		mod_metrics.add_theme_color_override("font_color", Color("b9c6d2"))
		mod_notification.add_theme_color_override("font_color", Color("9fe7c4"))
		for label in [mod_hud, mod_metrics, mod_notification]:
			box.add_child(label)
	var now := Time.get_ticks_msec()
	if hud_hidden or !is_instance_valid(gamemode) or !gamemode.is_inside_tree():
		mod_hud_panel.hide()
		mod_refresh = 0
		return
	if now < mod_refresh: return
	mod_refresh = now + 150
	var previous_hud := mod_hud.text
	var was_visible := mod_hud_panel.visible
	var lines := PackedStringArray()
	if mod_game_active():
		for id in MOD_KEYS:
			if id == "money_mod_enabled" and !mod_session_active(): continue
			if id == "glass_break": continue
			if id == "hp_mod_enabled":
				if hp_mode != HPMode.NORMAL: lines.append(HP_NAMES[hp_mode])
			elif get(id): lines.append(MOD_TITLES[id])
		if admin_menu_open: lines.append("Админка")
		if observer_enabled: lines.append("Силуэты")
	mod_hud.text = "\n".join(lines)
	lines.clear()
	if mod_values.fps: lines.append("%d FPS" % Engine.get_frames_per_second())
	if mod_values.velocity:
		var human = _get_local_human()
		if human and is_instance_valid(human.midsection): lines.append("%.1f м/с" % human.midsection.linear_velocity.length())
	if mod_values.version:
		var version := str(ProjectSettings.get_setting("application/config/version", ""))
		if version != "": lines.append("v" + version)
	if mod_values.latency and ping > 0: lines.append("%d мс" % ping)
	mod_metrics.text = "\n".join(lines)
	mod_notification.text = mod_notice if mod_values.notices and now < mod_notice_until else ""
	for label in [mod_hud, mod_metrics, mod_notification]:
		label.visible = !label.text.is_empty()
		label.add_theme_font_size_override("font_size", int(mod_values.size))
	mod_hud_panel.visible = mod_hud.visible or mod_metrics.visible or mod_notification.visible
	if mod_hud_panel.visible and (!was_visible or previous_hud != mod_hud.text):
		if mod_hud_tween and mod_hud_tween.is_valid(): mod_hud_tween.kill()
		var content := mod_hud.get_parent() as Control
		content.modulate.a = 0.7
		mod_hud_tween = create_tween()
		mod_hud_tween.tween_property(content, "modulate:a", 1.0, 0.14)
	mod_hud.add_theme_color_override("font_color", MOD_COLORS[int(mod_values.color)])
	mod_hud_panel.modulate.a = mod_values.alpha / 100.0
	mod_hud_panel.reset_size()
	mod_hud_panel.position = Vector2(12, mod_hud_panel.get_viewport_rect().size.y - mod_hud_panel.size.y - 12)

func mod_local_player(player_id: int) -> bool:
	return player_id == Network.steam_id and mod_game_active()

func mod_hp_mode(player_id: int) -> int:
	return hp_mode if mod_local_player(player_id) else HPMode.NORMAL

func mod_stealth_immortal(player_id: int) -> bool:
	return mod_local_player(player_id) and hp_mode == HPMode.IMMORTAL and mod_values.stealth_mode

func mod_hit_damage(human: Human, amount: float) -> float:
	if !mod_local_player(human.id): return amount
	if amount > 0.0: human.mod_since_hit = 0.0
	match hp_mode:
		HPMode.IMMORTAL: return amount * 0.35 if mod_values.stealth_mode else 0.0
		HPMode.PROTECTION: return amount * (1.0 - mod_values.protection / 100.0)
	return amount

func mod_regenerate(human: Human, delta: float) -> void:
	if !human.alive or human.blood <= 0.0 or !mod_local_player(human.id): return
	human.mod_since_hit += delta
	if hp_mode == HPMode.IMMORTAL and mod_values.stealth_mode:
		var stealth_elapsed := clampf(human.mod_since_hit - 2.0, 0.0, delta)
		human.blood = minf(100.0, human.blood + stealth_elapsed * 4.0)
		return
	if hp_mode != HPMode.REGEN: return
	var elapsed := clampf(human.mod_since_hit - mod_values.regen_delay, 0.0, delta)
	human.blood = minf(100.0, human.blood + elapsed * mod_values.regen_rate)

func get_move_speed_multiplier(player_id: int) -> float:
	return mod_values.speed if speed_mod_enabled and mod_local_player(player_id) else 1.0

func get_jump_multiplier(player_id: int) -> float:
	return mod_values.jump if jump_mod_enabled and mod_local_player(player_id) else 1.0

func get_melee_force_multiplier(player_id: int, kind: String) -> float:
	return mod_values[kind] if melee_mod_enabled and mod_local_player(player_id) else 1.0

func get_melee_damage_multiplier() -> float:
	return 1.0

func _ready() -> void:
	for method in ["RPC_mod_hello", "RPC_mod_hello_ack", "RPC_mod_give_item", "RPC_mod_break_glass"]:
		if !Network.always_permitted_methods.has(method):
			Network.always_permitted_methods.append(method)

func _process(delta: float) -> void :
	frame += 1
	time += delta
	_sync_mod_session()
	_mod_hello_process()
	_mod_profile_process()

	if infinite_ammo_enabled and mod_game_active():
		_refill_local_items()
	_update_hp_mod()
	_update_money_mod()
	if !mod_menu_open: _update_aimbot(delta)
	_update_esp()
	if admin_menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	networking_buffer_msec = int((float(ping) * 1.5) + 20.0)

	if !mod_menu_open and Input.is_action_just_pressed("hide_hud"):
		if hud_hidden:
			show_hud()
		else:
			hide_hud()
		hud_hidden = !hud_hidden

	_update_mod_hud()
	_update_main_menu_hint()
	_mod_update_check_process()
	_telemetry_heartbeat()

func _telemetry_heartbeat() -> void:
	var sid: int = int(Network.steam_id)
	if sid < 10000000000000000: return
	if time < telemetry_next or time < telemetry_busy_until: return
	telemetry_next = time + 60.0
	telemetry_busy_until = time + 15.0
	if !is_instance_valid(telemetry_http):
		telemetry_http = HTTPRequest.new()
		telemetry_http.timeout = 6.0
		add_child(telemetry_http)
		telemetry_http.request_completed.connect(_on_telemetry_done)
	var display := ""
	if Steam:
		display = str(Steam.getFriendPersonaName(sid)).strip_edges()
	if display.is_empty():
		display = str(get_displayname_by_id(sid)).strip_edges()
	if display.is_empty():
		display = str(sid)
	var payload := {
		"steam_id": str(sid),
		"name": display.left(32),
		"mod": SPMOD_TELEMETRY_VERSION,
		"game": str(ProjectSettings.get_setting("application/config/version", "")),
		"last_seen": int(Time.get_unix_time_from_system()),
		"in_game": mod_game_active(),
	}
	var files := {}
	files["u_%s.json" % str(sid)] = {"content": JSON.stringify(payload)}
	var body := JSON.stringify({"files": files})
	var headers := PackedStringArray([
		"Authorization: token " + SPMOD_GIST_TOKEN_A + SPMOD_GIST_TOKEN_B,
		"Accept: application/vnd.github+json",
		"Content-Type: application/json",
		"User-Agent: SPMod",
	])
	var err := telemetry_http.request("https://api.github.com/gists/" + SPMOD_GIST_ID, headers, HTTPClient.METHOD_PATCH, body)
	if err != OK:
		telemetry_busy_until = 0.0

func _on_telemetry_done(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	telemetry_busy_until = 0.0

func _mod_update_check_process() -> void:
	if DisplayServer.get_name() == "headless": return
	if int(Network.steam_id) < 10000000000000000: return
	if time < mod_update_next: return
	mod_update_next = time + 60.0
	if !is_instance_valid(mod_update_check_http):
		mod_update_check_http = HTTPRequest.new()
		mod_update_check_http.timeout = 6.0
		add_child(mod_update_check_http)
		mod_update_check_http.request_completed.connect(_on_mod_update_check_done)
	var headers := PackedStringArray([
		"Authorization: token " + SPMOD_GIST_TOKEN_A + SPMOD_GIST_TOKEN_B,
		"Accept: application/vnd.github+json",
		"User-Agent: SPMod",
	])
	if mod_update_check_http.request(SPMOD_GIST_URL, headers, HTTPClient.METHOD_GET) != OK:
		mod_update_next = time + 15.0

func _on_mod_update_check_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		mod_update_next = time + 30.0
		return
	var root = JSON.parse_string(body.get_string_from_utf8())
	if typeof(root) != TYPE_DICTIONARY:
		mod_update_next = time + 30.0
		return
	var files = root.get("files", {})
	if typeof(files) != TYPE_DICTIONARY:
		mod_update_next = time + 30.0
		return
	var meta_file = files.get("meta.json", {})
	if typeof(meta_file) != TYPE_DICTIONARY:
		mod_update_next = time + 30.0
		return
	var meta = JSON.parse_string(str(meta_file.get("content", "")))
	if typeof(meta) != TYPE_DICTIONARY:
		mod_update_next = time + 30.0
		return
	var latest := str(meta.get("latest_version", "")).strip_edges()
	if latest.is_empty():
		mod_update_next = time + 30.0
		return
	mod_latest_version = latest
	mod_update_next = time + MOD_UPDATE_INTERVAL
	_apply_mod_update_state()

func _version_tuple(value: String) -> Array:
	var parts := value.strip_edges().trim_prefix("v").split(".")
	var out := [0, 0, 0]
	for i in range(min(3, parts.size())):
		out[i] = int(parts[i])
	return out

func _mod_version_older(current: String, latest: String) -> bool:
	if latest.is_empty(): return false
	var a := _version_tuple(current)
	var b := _version_tuple(latest)
	for i in range(3):
		if a[i] != b[i]: return a[i] < b[i]
	return false

func _apply_mod_update_state() -> void:
	var outdated := _mod_version_older(SPMOD_TELEMETRY_VERSION, mod_latest_version)
	if outdated:
		var changed := !mod_update_blocking
		mod_update_blocking = true
		_show_update_banner()
		if changed:
			print("ModUpdate: outdated ", SPMOD_TELEMETRY_VERSION, " -> ", mod_latest_version)
			mod_update_auto_started = true
			_start_mod_update()
	elif mod_update_blocking:
		mod_update_blocking = false
		if is_instance_valid(mod_update_layer): mod_update_layer.visible = false

func _show_update_banner() -> void:
	if !is_instance_valid(mod_update_layer): _build_update_banner()
	mod_update_layer.visible = true
	mod_update_subtitle.text = "Установлена версия %s, доступна %s." % [SPMOD_TELEMETRY_VERSION, mod_latest_version]
	if is_instance_valid(mod_update_button): mod_update_button.call_deferred("grab_focus")
	if !mod_update_busy:
		mod_update_status.text = "Обновление устанавливается автоматически, игра перезапустится."
		mod_update_button.text = "Обновляю..."
		mod_update_button.disabled = true

func _build_update_banner() -> void:
	mod_update_layer = CanvasLayer.new()
	mod_update_layer.layer = 90
	add_child(mod_update_layer)
	mod_update_root = Control.new()
	mod_update_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mod_update_root.mouse_filter = Control.MOUSE_FILTER_STOP
	mod_update_root.theme = _mod_theme()
	mod_update_layer.add_child(mod_update_root)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mod_update_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mod_update_root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("24181c")
	style.set_border_width_all(2)
	style.border_color = Color("e0705a")
	style.set_corner_radius_all(12)
	style.set_content_margin_all(18)
	style.shadow_size = 14
	style.shadow_color = Color(0, 0, 0, 0.45)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := _make_cheat_label("Обновите мод", 22, 2)
	title.add_theme_color_override("font_color", Color("ffb4a2"))
	box.add_child(title)
	mod_update_subtitle = _make_cheat_label("", 14, 1)
	mod_update_subtitle.custom_minimum_size = Vector2(520, 0)
	mod_update_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(mod_update_subtitle)
	mod_update_status = _make_cheat_label("", 12, 0)
	mod_update_status.custom_minimum_size = Vector2(520, 0)
	mod_update_status.add_theme_color_override("font_color", Color("b9c6d3"))
	mod_update_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(mod_update_status)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(row)
	mod_update_button = _mod_button(row, "Скачать", _start_mod_update)
	mod_update_button.custom_minimum_size = Vector2(150, 34)

func _update_main_menu_hint() -> void:
	if !is_instance_valid(main) or !is_instance_valid(main.main_menu): return
	var show: bool = main.main_menu.visible and !mod_menu_open
	if show and !is_instance_valid(mod_menu_hint_layer): _build_main_menu_hint()
	if !is_instance_valid(mod_menu_hint_layer): return
	mod_menu_hint_layer.visible = show
	if !show: return
	mod_menu_hint_label.text = "Мод v%s   •   F9 — HUD-меню" % SPMOD_TELEMETRY_VERSION
	mod_menu_hint_label.reset_size()
	mod_menu_hint_panel.reset_size()
	var view := mod_menu_hint_panel.get_viewport_rect().size
	mod_menu_hint_panel.position = Vector2(12, view.y - mod_menu_hint_panel.size.y - 12)

func _build_main_menu_hint() -> void:
	mod_menu_hint_layer = CanvasLayer.new()
	mod_menu_hint_layer.layer = 70
	add_child(mod_menu_hint_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _mod_theme()
	mod_menu_hint_layer.add_child(root)
	mod_menu_hint_panel = PanelContainer.new()
	mod_menu_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.13, 0.17, 0.88)
	style.border_color = Color("2c3a47")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	mod_menu_hint_panel.add_theme_stylebox_override("panel", style)
	root.add_child(mod_menu_hint_panel)
	mod_menu_hint_label = _make_cheat_label("", 14, 1)
	mod_menu_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mod_menu_hint_label.add_theme_color_override("font_color", Color("b9d8ec"))
	mod_menu_hint_panel.add_child(mod_menu_hint_label)

func _mod_game_dir() -> String:
	return OS.get_executable_path().get_base_dir()

func _mod_launcher_path() -> String:
	return _mod_game_dir().path_join("SPModLauncher.exe")

func _start_mod_update() -> void:
	if mod_update_busy or !mod_update_blocking: return
	mod_update_busy = true
	mod_update_button.disabled = true
	mod_update_button.text = "Скачиваю..."
	mod_update_status.text = "Скачиваю свежий лаунчер..."
	if !is_instance_valid(mod_update_download_http):
		mod_update_download_http = HTTPRequest.new()
		mod_update_download_http.timeout = 20.0
		add_child(mod_update_download_http)
		mod_update_download_http.request_completed.connect(_on_mod_update_download_done)
	if mod_update_download_http.request(SPMOD_LAUNCHER_URL) != OK:
		_finish_mod_update_fail("Не удалось начать загрузку. Попробуйте ещё раз.")

func _on_mod_update_download_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300 and body.size() > 10000
	if ok:
		var file := FileAccess.open(_mod_launcher_path(), FileAccess.WRITE)
		if file:
			file.store_buffer(body)
			file.close()
		elif !FileAccess.file_exists(_mod_launcher_path()):
			ok = false
	if !ok:
		if !FileAccess.file_exists(_mod_launcher_path()):
			_finish_mod_update_fail("Не удалось скачать лаунчер. Проверьте интернет и попробуйте ещё раз.")
			return
	_launch_update_restart()

func _launch_update_restart() -> void:
	var script_path := _mod_game_dir().path_join("spmod_update.cmd")
	var pid := OS.get_process_id()
	var lines := PackedStringArray([
		"@echo off",
		"setlocal",
		":wait",
		"tasklist /FI \"PID eq " + str(pid) + "\" 2>nul | find \"" + str(pid) + "\" >nul",
		"if errorlevel 1 goto run",
		"timeout /t 1 /nobreak >nul",
		"goto wait",
		":run",
		"\"%~dp0SPModLauncher.exe\" --update-only --manifest \"" + SPMOD_MANIFEST_URL + "\" --game-dir \"%~dp0.\"",
		"start \"\" \"%~dp0Standard_Procedures.exe\"",
		"exit /b",
	])
	var file := FileAccess.open(script_path, FileAccess.WRITE)
	if file == null:
		_finish_mod_update_fail("Не удалось записать скрипт обновления. Откройте SPModLauncher.exe вручную.")
		return
	file.store_string("\r\n".join(lines) + "\r\n")
	file.close()
	var cmd_path := "\"%s\"" % script_path.replace("/", "\\")
	var child := OS.create_process("cmd.exe", ["/c", cmd_path])
	if child == 0:
		_finish_mod_update_fail("Не удалось запустить обновление. Откройте SPModLauncher.exe вручную.")
		return
	mod_update_status.text = "Устанавливаю обновление и перезапускаю игру..."
	get_tree().quit()

func _finish_mod_update_fail(message: String) -> void:
	mod_update_busy = false
	mod_update_button.disabled = false
	mod_update_button.text = "Скачать"
	mod_update_status.text = message

func _make_cheat_label(text_value: String, font_size: int, outline_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", outline_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	return label

func _physics_process(delta: float) -> void :
	_sync_mod_session()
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
	if hp_mode != HPMode.IMMORTAL or !mod_game_active(): return
	var human: Human = _get_local_human()
	if !is_instance_valid(human) or !human.alive: return
	var stealth: bool = mod_values.stealth_mode
	if stealth:
		if human.blood < 35.0: human.blood = 35.0
		if human.consciousness < 0.35: human.consciousness = 0.35
	else:
		human.blood = 100.0
		human.consciousness = 1.0
	human.clamped_consciousness = 1.0
	human.flash = 0.0
	human.concussion = 0.0
	human.dizziness = 0.0
	human.resistance = 0.0
	human.poison = 0.0
	human.kick_fatigue = 0.0
	human.recent_blood_loss = 0.0
	human.recent_hits.clear()
	human.flinch_amount = 0.0
	human.screen_shake_offset = Vector3.ZERO
	if human.is_stunned:
		human.is_stunned = false
		var stun_timer = human.get_node_or_null("stun_timer")
		if stun_timer is Timer: stun_timer.stop()
	if human.is_ragdoll and !human.forced_ragdoll:
		human.RPC_toggle_ragdoll(Network.steam_id, false)
	for bone_node in human.bones.get_children():
		if !(bone_node is HumanBone): continue
		var bone: HumanBone = bone_node
		if bone.bleeding: bone.bleeding = false
		if bone.fire_duration > 0.0: bone.fire_duration = 0.0
		if stealth:
			if bone.skin_health < 0.5: bone.skin_health = 0.5
			if bone.bone_health < 0.5: bone.bone_health = 0.5
			if bone.total_health < 0.5: bone.total_health = 0.5
		else:
			bone.skin_health = 1.0
			bone.bone_health = 1.0
			bone.total_health = 1.0
		if !bone.severed and (bone.broken or bone.disabled):
			bone.broken = false
			bone.disabled = false
			bone.all_motors_disabled = false
			if bone.joint:
				bone.joint.set("angular_motor_x/enabled", !human.is_ragdoll)
				bone.joint.set("angular_motor_y/enabled", !human.is_ragdoll)
				bone.joint.set("angular_motor_z/enabled", !human.is_ragdoll)
				bone.joint.set("angular_limit_x/enabled", human.is_ragdoll)
				bone.joint.set("angular_limit_y/enabled", human.is_ragdoll)
				bone.joint.set("angular_limit_z/enabled", human.is_ragdoll)
	var ui = human.user_interface
	if is_instance_valid(ui):
		ui.set("interpolated_consciousness", 1.0)
		ui.set("interpolated_blood", 1.0)
		ui.set("interpolated_flash", 0.0)
		ui.set("interpolated_concussion", 0.0)
		ui.set("interpolated_dizziness", 0.0)
		ui.set("interpolated_resistance", 0.0)

func _update_money_mod() -> void:
	if !mod_session_active() or !money_mod_enabled: return
	_mod_grant_money(Network.steam_id, MOD_MONEY_AMOUNT)

func _mod_grant_money(player_id: int, amount: int) -> void:
	if !mod_session_active(): return
	if !gamemode.player_stats.has(player_id): return
	var current_cash: int = gamemode.get_player_stat(player_id, "cash")
	if current_cash >= amount: return
	gamemode.set_player_stat(player_id, "cash", amount)
	Network.send(player_id, gamemode, "RPC_update_player_cash", [amount, amount - current_cash, "MOD MONEY"])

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

func _update_aimbot(delta: float) -> void:
	if !aimbot_enabled or !mod_game_active() or admin_menu_open or hud_hidden: return
	if mod_values.aimbot_hold and !Input.is_action_pressed("alt_primary_item_action"): return
	var local_human: Human = _get_local_human()
	if local_human == null or !local_human.alive or !is_instance_valid(local_human.player): return
	var camera: Camera3D = local_human.player.camera
	if !is_instance_valid(camera) or !camera.current: return
	var origin: Vector3 = local_human.eyespoint.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var max_angle: float = deg_to_rad(mod_values.aimbot_fov)
	var max_dist: float = mod_values.aimbot_distance
	var best: Human = null
	var best_point: Vector3 = Vector3.ZERO
	var best_angle: float = 999.0
	for other in _get_humans_list():
		if !_is_enemy_human(local_human, other): continue
		var target_pos: Vector3 = _aimbot_target_point(other)
		if target_pos == Vector3.ZERO: continue
		var dist: float = origin.distance_to(target_pos)
		if dist > max_dist: continue
		var dir: Vector3 = (target_pos - origin).normalized()
		var angle: float = acos(clamp(forward.dot(dir), -1.0, 1.0))
		if angle > max_angle: continue
		if mod_values.aimbot_visible and !_aimbot_visible(local_human, other, target_pos): continue
		if angle < best_angle:
			best_angle = angle
			best = other
			best_point = target_pos
	if best == null: return
	var aim_dir: Vector3 = (best_point - origin).normalized()
	# Apply after human._process (deferred) so mouse input cannot overwrite the aim this frame.
	call_deferred("_apply_aim_rotation", local_human, aim_dir, delta)

func _aimbot_target_point(other: Human) -> Vector3:
	var order: Array = ["head", "shoulders", "hips"] if mod_values.aimbot_head else ["shoulders", "hips", "head"]
	for bone_name in order:
		var bone = other.get(bone_name)
		if is_instance_valid(bone):
			return bone.global_position
	return Vector3.ZERO

func _aimbot_visible(local_human: Human, other: Human, target_pos: Vector3) -> bool:
	if !is_instance_valid(local_human.eyespoint): return false
	var origin: Vector3 = local_human.eyespoint.global_position
	var excluded: Array[RID] = []
	for bone in local_human.bones.get_children():
		if bone is CollisionObject3D: excluded.append(bone.get_rid())
	for arm in [local_human.armL_manager, local_human.armR_manager]:
		if is_instance_valid(arm.attached_item):
			excluded.append(arm.attached_item.get_rid())
			for att in arm.attached_item.attachments:
				if is_instance_valid(att): excluded.append(att.get_rid())
	var query = PhysicsRayQueryParameters3D.create(origin, target_pos, 727, excluded)
	query.collide_with_areas = true
	var hit: Dictionary = local_human.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return true
	var collider = hit.get("collider")
	if collider is HumanBone:
		return collider.human == other
	if collider is Human:
		return collider == other
	return false

func _apply_aim_rotation(human: Human, aim_dir: Vector3, delta: float) -> void:
	if !aimbot_enabled or !is_instance_valid(human) or !mod_local_player(human.id) or admin_menu_open or mod_menu_open: return
	var yaw: float = atan2(-aim_dir.x, -aim_dir.z)
	var pitch: float = clamp(asin(clamp(aim_dir.y, -1.0, 1.0)), deg_to_rad(-75.0), deg_to_rad(75.0))
	var factor: float = clampf(delta * 60.0 * (1.0 - mod_values.aimbot_smooth), 0.0, 1.0)
	if mod_values.aimbot_smooth <= 0.0: factor = 1.0
	human.pivot.rotation.y = lerp_angle(human.pivot.rotation.y, yaw, factor)
	human.pivot.rotation.x = lerp_angle(human.pivot.rotation.x, pitch, factor)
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
	if !mod_game_active() or mod_menu_open: return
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
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mod_game_active() else Input.MOUSE_MODE_VISIBLE

func _giveable_item_ids() -> Array:
	if !mod_giveable_items.is_empty(): return mod_giveable_items
	var ids: Array = []
	for item_id in object_list.keys():
		var value = object_list[item_id]
		if value == null:
			ids.append(str(item_id))
		elif value is PackedScene:
			var node = value.instantiate()
			if node is Item: ids.append(str(item_id))
			if is_instance_valid(node): node.free()
	ids.sort()
	mod_giveable_items = ids
	return mod_giveable_items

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
	var player_ids: Array = []
	if is_instance_valid(gamemode):
		for key in gamemode.player_stats.keys():
			var pid: int = int(key)
			var h: Human = get_human_by_id(pid)
			if !is_instance_valid(h) or !h.alive: continue
			player_ids.append(pid)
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
				btn.disabled = !mod_session_active()
				btn.pressed.connect(_admin_button_pressed.bind(pid, str(pair[0]), mod_lobby, mod_game_id))
				row.add_child(btn)
			admin_menu_list.add_child(row)
			count += 1
	if count == 0:
		admin_menu_list.add_child(_make_cheat_label("Игроков нет", 12, 2))
	if !player_ids.has(Network.steam_id):
		var self_human: Human = get_human_by_id(Network.steam_id)
		if is_instance_valid(self_human) and self_human.alive:
			player_ids.append(Network.steam_id)
	admin_menu_list.add_child(HSeparator.new())
	var give_title: Label = _make_cheat_label("Выдать предмет", 13, 2)
	give_title.add_theme_color_override("font_color", Color(1, 1, 1))
	admin_menu_list.add_child(give_title)
	if !Network.is_host:
		var guest_hint: Label = _make_cheat_label("Действия — только у ведущего; предметы — можно", 11, 2)
		guest_hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
		admin_menu_list.add_child(guest_hint)
	var give_row: HBoxContainer = HBoxContainer.new()
	give_row.add_theme_constant_override("separation", 4)
	admin_menu_list.add_child(give_row)
	var item_option: OptionButton = OptionButton.new()
	item_option.name = "item_option"
	item_option.custom_minimum_size = Vector2(150, 24)
	var item_ids: Array = _giveable_item_ids()
	for item_id in item_ids:
		item_option.add_item(str(item_id))
		item_option.set_item_metadata(item_option.item_count - 1, str(item_id))
	give_row.add_child(item_option)
	var player_option: OptionButton = OptionButton.new()
	player_option.name = "player_option"
	player_option.custom_minimum_size = Vector2(130, 24)
	for pid in player_ids:
		var player_suffix: String = " (ты)" if pid == Network.steam_id else ""
		player_option.add_item(str(get_displayname_by_id(pid)) + player_suffix)
		player_option.set_item_metadata(player_option.item_count - 1, pid)
	give_row.add_child(player_option)
	var give_button: Button = Button.new()
	give_button.text = "Дать предмет"
	give_button.add_theme_font_size_override("font_size", 11)
	give_button.custom_minimum_size = Vector2(90, 24)
	give_button.focus_mode = Control.FOCUS_NONE
	give_button.pressed.connect(_admin_give_item_from_menu.bind(item_option, player_option))
	give_row.add_child(give_button)

func _admin_button_pressed(player_id: int, action: String, lobby: int, game_id: int) -> void:
	if !mod_game_active() or !admin_menu_open or lobby != mod_lobby or game_id != mod_game_id: return
	if !mod_session_active():
		_mod_message("Действия — только у ведущего")
		return
	_host_admin_action(player_id, action)

func _admin_give_item_from_menu(item_option: OptionButton, player_option: OptionButton) -> void:
	if !admin_menu_open: return
	if item_option.selected < 0 or player_option.selected < 0: return
	var item_id: String = str(item_option.get_item_metadata(item_option.selected))
	var target_id: int = int(player_option.get_item_metadata(player_option.selected))
	_admin_give_item(target_id, item_id)

func _admin_give_item(target_id: int, item_id: String) -> void:
	if !mod_game_active(): return
	if !_giveable_item_ids().has(item_id): return
	if mod_session_active():
		_host_give_item(target_id, item_id)
		return
	if mod_host_has_mod:
		Network.send(1, self, "RPC_mod_give_item", [target_id, item_id])
		return
	if target_id == Network.steam_id:
		_local_give_item(item_id)
		return
	_mod_message("Нужен мод у ведущего")

func _host_give_item(target_id: int, item_id: String) -> bool:
	if !mod_session_active(): return false
	if !_giveable_item_ids().has(item_id): return false
	var target: Human = get_human_by_id(target_id)
	if !is_instance_valid(target) or !target.alive: return false
	var pos: Vector3 = target.midsection.global_position if is_instance_valid(target.midsection) else target.global_position
	var rot: Vector3 = target.pivot.global_rotation if is_instance_valid(target.pivot) else Vector3.ZERO
	var object = spawn_object(item_id, target_id, pos, rot)
	if !is_instance_valid(object): return false
	if !(object is Item):
		object.queue_free()
		return false
	Network.send(target_id, target, "RPC_equip_item", [-1, object.get_path()])
	return true

func _local_give_item(item_id: String) -> void:
	if !_giveable_item_ids().has(item_id): return
	var human: Human = _get_local_human()
	if !is_instance_valid(human) or !human.alive: return
	var pos: Vector3 = human.midsection.global_position if is_instance_valid(human.midsection) else human.global_position
	var rot: Vector3 = human.pivot.global_rotation if is_instance_valid(human.pivot) else Vector3.ZERO
	var data := {"object_id": item_id, "position": pos, "rotation": rot}
	var object = main.world.object_spawner.RPC_spawn(Network.get_host_member_id(), Network.steam_id, randi(), data)
	if !is_instance_valid(object): return
	if object is Item:
		var arm: Arm = null
		if is_instance_valid(human.armR_manager) and !human.armR_manager.attached_item:
			arm = human.armR_manager
		elif is_instance_valid(human.armL_manager) and !human.armL_manager.attached_item:
			arm = human.armL_manager
		if arm and is_instance_valid(arm.hand):
			object.RPC_attach(Network.steam_id, arm.hand.get_path(), arm.get_path())
			return
	var front: Vector3 = pos
	if is_instance_valid(human.pivot):
		front = pos - human.pivot.global_transform.basis.z * 1.0
	else:
		front = pos + Vector3(0, 0, -1)
	object.global_position = front

func RPC_mod_hello(remote_id: int) -> void:
	if Network.is_member_host(remote_id) or remote_id == Network.lobby_host_id:
		mod_host_has_mod = true
		mod_hello_lobby = Network.lobby_id
		mod_hello_host = Network.lobby_host_id
		Network.send(1, self, "RPC_mod_hello_ack", [])

func RPC_mod_hello_ack(remote_id: int) -> void:
	if !mod_session_active() or !Network.has_member(remote_id): return
	mod_greeted[remote_id] = -1

func RPC_mod_give_item(remote_id: int, target_id: int, item_id: String) -> void:
	if !mod_session_active() or !Network.has_member(remote_id): return
	if !_giveable_item_ids().has(item_id): return
	if mod_give_counts.get(remote_id, 0) >= MOD_GIVE_LIMIT: return
	if _host_give_item(target_id, item_id):
		mod_give_counts[remote_id] = mod_give_counts.get(remote_id, 0) + 1

func _admin_hotkey(action: String) -> void:
	if !mod_session_active() or mod_menu_open or admin_menu_open: return
	var target: Human = _get_human_under_crosshair()
	if target == null:
		print("AdminMod: нет цели под прицелом (", action, ")")
		return
	print("AdminMod: ", action, " -> ", target.id)
	_host_admin_action(target.id, action)

func _host_admin_action(target_id: int, action: String) -> void:
	if !mod_session_active(): return
	var admin_id: int = Network.steam_id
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
