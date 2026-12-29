"""Exercise the Globals menu in Godot without starting Steam or touching user profiles."""
import os
import re
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GLOBALS = (ROOT / "src/tools/autoload/globals.gd").read_text(encoding="utf-8")
HUMAN = (ROOT / "src/human/human.gd").read_text(encoding="utf-8")
BONE = (ROOT / "src/human/humanbone.gd").read_text(encoding="utf-8")
WEAPON = (ROOT / "src/objects/items/weapons/weapon.gd").read_text(encoding="utf-8")
PLAYER = (ROOT / "src/player/player.gd").read_text(encoding="utf-8")
if not __debug__:
    raise RuntimeError("assertions required")
assert "func _input(" in GLOBALS and "var f9_down" not in GLOBALS
assert "_sync_mod_session()" in GLOBALS.split("func _process(")[1].split("\nfunc ")[0]
assert BONE.count("Globals.mod_hit_damage(") == 1
assert "adj_amount = amount *" in BONE and BONE.count("effective_amount / damage_resistance") == 2
assert "Globals.get_jump_multiplier(id)" in HUMAN
assert "Globals.hp_mod_enabled" not in HUMAN + BONE
assert "const MOD_GIVE_LIMIT := 20" in GLOBALS
vitality = HUMAN[HUMAN.index("func _on_vitality_tick_timer_timeout("):HUMAN.index("func RPC_sync_stats(")]
assert "if Globals.mod_stealth_immortal(id):" in vitality
assert "blood = maxf(blood, 35.0)" in vitality and "consciousness = maxf(consciousness, 0.35)" in vitality

# Run Player's input, physics and queue methods against a small local scene.
player_script = """extends Node
var Globals
var Network = self
var SaveSystem = {"settings_sensitivity": 1.0, "settings_invertx": false, "settings_inverty": false}
var Signalbuffer = self
signal show_buy_menu
var camera = Camera3D.new()
var pause_menu = Control.new()
var input_queue_cooldown = Timer.new()
var comms_center
var networker
var steam_id = 7
func is_authority(_node): return true
func get_all_members(): return []
func send(_a, _b, _c): push_error("unexpected send")
class Avatar extends Node3D:
	var camera_target = self
class Cinecam extends Avatar:
	var possessing_human = false
	var saved_avatar
class Arm:
	var attached_item = true
	var is_throwing = false
	var is_actively_throwing = false
	var throw_angle = 1.0
	var throws = 0
	func queue_sequence_start(): return true
	func queue_action_callback(callback): callback.call()
	func throw_sequence(): throws += 1
class Human extends Avatar:
	var player
	var free_mouse_override = false
	var is_stunned = false
	var input_swap_arm_priority = false
	var armL_manager = Arm.new()
	var armR_manager = Arm.new()
	var throwing_arm
	var jump_charge = 0.0
	var jumps = 0
	var shots = 0
	var releases = 0
	var last_input = {}
	func jump(): jumps += 1
	func primary_item_action(_alt = false): shots += 1
	func released_primary_item_action(_alt = false): releases += 1
	func update_inputs(data, _delta): last_input = data
"""
player_script += "\n".join("\t" + line if line else "" for line in
    HUMAN[HUMAN.index("func drop_item()"):HUMAN.index("func swap_items()")].splitlines()) + "\n"
player_script += PLAYER[PLAYER.index("var input_dir:"):PLAYER.index("func _ready()")]
player_script += PLAYER[PLAYER.index("func _on_focus_changed"):PLAYER.index("func RPC_set_avatar")]
player_script = player_script.replace("Input.mouse_mode", "Globals.mouse_mode")
player_script += """
func setup(menu):
	Globals = menu
	set_physics_process(false)
	set_process_input(false)
	avatar = Human.new()
	avatar.player = self
	add_child(avatar)
	add_child(camera)
	add_child(input_queue_cooldown)
	add_child(pause_menu)
	pause_menu.hide()
	var layer = CanvasLayer.new()
	layer.name = "CanvasLayer"
	add_child(layer)
	var queue = VBoxContainer.new()
	queue.name = "queue_vbox"
	layer.add_child(queue)
	var progress = ProgressBar.new()
	progress.name = "queue_duration_progressbar"
	layer.add_child(progress)
"""
script = """extends Node
var frame = 1
var time = 0.0
var app_focused = true
class FakeNetwork:
	var is_host = true
	var lobby_id = 41
	var steam_id = 7
	var lobby_host_id = 7
	var lobby_members = [7, 8]
	var is_offline_lobby = true
	var always_permitted_methods = []
	var sent = []
	func is_member_host(member_id): return member_id == lobby_host_id
	func has_member(member_id): return lobby_members.has(member_id)
	func get_host_member_id(): return lobby_host_id
	func send(target_id, node, method, arguments = []):
		sent.append([target_id, node, method, arguments])
var Network = FakeNetwork.new()
class GamemodeManager:
	enum TEAM {SPECTATOR, BANDIT, POLICE, NONE}
class SecurityCameraNavigator extends Node:
	var player
	var current_security_camera
var player_stats = {}
var main = self
var world = self
class PlayerSpawner extends Node:
	var spawned_objects = []
var player_spawner = PlayerSpawner.new()
var human_spawner = self
var spawned_objects = []
var id = 7
var avatar
func _get_humans_list(): return spawned_objects.map(func(entry): return entry.node)
var mouse_mode = Input.MOUSE_MODE_CAPTURED
var gamemode = self
var hud_hidden = false
var ping = 0
var local_human = null
func _get_local_human(): return local_human
var admin_menu_layer = null
var admin_menu_panel = null
var admin_menu_list = null
var humans_by_id = {}
func get_human_by_id(pid): return humans_by_id.get(pid)
func get_displayname_by_id(pid): return "P%d" % pid
var object_list = {"bandage": null, "medkit": null}
var object_spawner = null
var spawned_items = []
func spawn_object(object_id, authority_id = -1, position = Vector3.ZERO, rotation = Vector3.ZERO):
	var item = Item.new()
	item.name = "object_" + str(object_id)
	add_child(item)
	spawned_items.append([object_id, authority_id, position, rotation, item])
	return item
func _admin_hotkey(_action): pass
var admin_calls := 0
func _host_admin_action(_target, _action): admin_calls += 1
"""
script += GLOBALS[GLOBALS.index("func _open_admin_menu"):GLOBALS.index("func _admin_button_pressed")]
script += GLOBALS[GLOBALS.index("func _admin_button_pressed"):GLOBALS.index("func _admin_hotkey")]
script += GLOBALS[GLOBALS.index("const MOD_GIVE_LIMIT"):GLOBALS.index("const SPMOD_TELEMETRY_VERSION")]
script += GLOBALS[GLOBALS.index("const SPMOD_TELEMETRY_VERSION"):GLOBALS.index("enum ACTION_TYPE")]
script += GLOBALS[GLOBALS.index("var aim_mod_enabled"):GLOBALS.index("func _process(")]
script += """
var Globals = self
class Item extends Node3D:
	var attach_calls = []
	func RPC_attach(remote_id, anchor_path, master_path, quick = false):
		attach_calls.append([remote_id, anchor_path, master_path, quick])
class HumanBone extends Node3D:
	var bleeding = false
	var fire_duration = 0.0
	var skin_health = 1.0
	var bone_health = 1.0
	var total_health = 1.0
	var broken = false
	var disabled = false
	var severed = false
	var all_motors_disabled = false
	var joint = null
	var human = null
class FakeUI extends Node:
	var interpolated_consciousness = 0.0
	var interpolated_blood = 0.0
	var interpolated_flash = 0.0
	var interpolated_concussion = 0.0
	var interpolated_dizziness = 0.0
	var interpolated_resistance = 0.0
class Arm extends Node3D:
	var human
	var attached_item = null
	var hand = Node3D.new()
	func _init():
		hand.name = "hand"
		add_child(hand)
class Human extends Node3D:
	var head
	var hips
	var shoulders
	var midsection
	var pivot
	var eyespoint
	var bones
	var armL_manager
	var armR_manager
	var id = 7
	var player
	var blood = 60.0
	var consciousness = 1.0
	var clamped_consciousness = 1.0
	var flash = 0.0
	var concussion = 0.0
	var dizziness = 0.0
	var resistance = 0.0
	var poison = 0.0
	var kick_fatigue = 0.0
	var recent_blood_loss = 0.0
	var recent_hits = []
	var flinch_amount = 0.0
	var screen_shake_offset = Vector3.ZERO
	var is_stunned = false
	var is_ragdoll = false
	var forced_ragdoll = false
	var user_interface = null
	var alive = true
	var mod_since_hit = INF
	var team = 0
	var is_arrested = false
	func RPC_toggle_ragdoll(_remote_id, value): is_ragdoll = value
	func _init():
		bones = Node3D.new()
		bones.name = "bones"
		add_child(bones)
		pivot = Node3D.new()
		pivot.name = "pivot"
		add_child(pivot)
		eyespoint = Node3D.new()
		eyespoint.name = "eyespoint"
		add_child(eyespoint)
		midsection = Node3D.new()
		midsection.name = "midsection"
		add_child(midsection)
		armL_manager = Arm.new()
		armL_manager.name = "armL_manager"
		add_child(armL_manager)
		armR_manager = Arm.new()
		armR_manager.name = "armR_manager"
		add_child(armR_manager)
class FakeObjectSpawner extends Node:
	var calls = []
	var last_item = null
	func RPC_spawn(remote_id, authority_id, unique_id, data):
		calls.append([remote_id, authority_id, unique_id, data])
		var item = Item.new()
		item.name = "object_" + str(data.object_id) + "_" + str(unique_id)
		add_child(item)
		last_item = item
		return item
var anchor_master = Arm.new()
var camera = Camera3D.new()
var test_authority := true
"""
script += WEAPON[WEAPON.index("@export var firing_speed"):WEAPON.index("@export var chambering_speed")]
script += WEAPON[WEAPON.index("func has_infinite_ammo"):WEAPON.index("func center_aim_point")].replace(
    "Network.is_authority(self)", "test_authority")
script += GLOBALS[GLOBALS.index("func _version_tuple"):GLOBALS.index("func _physics_process")]
script += GLOBALS[GLOBALS.index("func _update_hp_mod"):GLOBALS.index("func _update_money_mod")]
script += GLOBALS[GLOBALS.index("func _is_enemy_human"):GLOBALS.index("func _update_esp")]
# The headless display always reports VISIBLE. Record requested mode changes.
script = script.replace("Input.mouse_mode", "mouse_mode")
script += """
func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_input(event)

func run():
	assert(Network.always_permitted_methods.has("RPC_mod_hello") and Network.always_permitted_methods.has("RPC_mod_hello_ack") and Network.always_permitted_methods.has("RPC_mod_give_item"))
	assert(MOD_UPDATE_INTERVAL == 600.0)
	add_child(player_spawner)
	add_child(camera)
	camera.make_current()
	_sync_mod_session()
	var h = Human.new()
	add_child(h)
	h.player = self
	anchor_master.human = h
	assert(mod_hit_damage(h, 20) == 20)
	hp_mode = HPMode.REGEN
	mod_regenerate(h, 5)
	assert(h.blood == 60)
	hp_mode = HPMode.NORMAL
	mod_hit_damage(h, 10)
	mod_regenerate(h, 3)
	mod_hit_damage(h, 0)
	hp_mode = HPMode.REGEN
	mod_regenerate(h, 2.5)
	assert(h.blood == 62.5)
	h.blood = 60
	hp_mode = HPMode.IMMORTAL
	assert(mod_hit_damage(h, 20) == 0 and mod_hp_mode(8) == HPMode.NORMAL)
	mod_values.stealth_mode = true
	assert(is_equal_approx(mod_hit_damage(h, 20), 7.0))
	h.blood = 50
	h.mod_since_hit = 0.0
	mod_regenerate(h, 2.5)
	assert(is_equal_approx(h.blood, 52.0))
	mod_regenerate(h, 0.5)
	assert(is_equal_approx(h.blood, 54.0))
	mod_values.stealth_mode = false
	h.blood = 60
	hp_mode = HPMode.PROTECTION
	assert(is_equal_approx(mod_hit_damage(h, 20), 14.0))
	mod_values.protection = 90.0
	assert(is_equal_approx(mod_hit_damage(h, 20), 2.0))
	mod_values.protection = 0.0
	assert(mod_hit_damage(h, 20) == 20)
	hp_mode = HPMode.REGEN
	assert(mod_hit_damage(h, 20) == 20)
	mod_regenerate(h, 4)
	mod_hit_damage(h, 1)
	mod_regenerate(h, 5)
	assert(h.blood == 60)
	mod_regenerate(h, 0.5)
	assert(h.blood == 62.5)
	h.alive = false
	mod_regenerate(h, 1)
	assert(h.blood == 62.5)
	h.alive = true
	h.blood = 0
	mod_regenerate(h, 1)
	assert(h.blood == 0)
	h.blood = 99
	mod_regenerate(h, 1)
	assert(h.blood == 100)
	mod_values.regen_delay = 0.0
	h.blood = 50
	mod_hit_damage(h, 5)
	mod_regenerate(h, 0.2)
	assert(h.blood == 51)
	speed_mod_enabled = true
	jump_mod_enabled = true
	melee_mod_enabled = true
	aim_mod_enabled = true
	infinite_ammo_enabled = true
	fire_rate_mod_enabled = true
	mod_values.speed = 1.5
	mod_values.jump = 2.5
	mod_values.melee = 1.0
	mod_values.punch = 4.0
	mod_values.kick_human = 7.0
	mod_values.kick_object = 20.0
	assert(get_move_speed_multiplier(7) == 1.5 and get_jump_multiplier(7) == 2.5)
	assert(get_melee_force_multiplier(7, "melee") == 1 and get_melee_force_multiplier(7, "punch") == 4)
	assert(get_melee_force_multiplier(7, "kick_human") == 7 and get_melee_force_multiplier(7, "kick_object") == 20)
	firing_speed = 0.3
	assert(is_equal_approx(firing_speed, 0.1) and has_infinite_ammo() and use_center_aim(h))
	mod_values.fire_rate = 1.5
	assert(is_equal_approx(firing_speed, 0.2))
	test_authority = false
	assert(firing_speed == 0.3 and !has_infinite_ammo() and !use_center_aim(h))
	test_authority = true
	h.id = 8
	assert(firing_speed == 0.3 and !has_infinite_ammo() and !use_center_aim(h))
	assert(get_move_speed_multiplier(8) == 1 and get_jump_multiplier(8) == 1 and get_melee_force_multiplier(8, "punch") == 1)
	h.id = 7
	Network.is_host = false
	_sync_mod_session()
	assert(mod_game_active() and !mod_session_active())
	hp_mode = HPMode.REGEN
	speed_mod_enabled = true
	jump_mod_enabled = true
	melee_mod_enabled = true
	aim_mod_enabled = true
	infinite_ammo_enabled = true
	fire_rate_mod_enabled = true
	assert(is_equal_approx(firing_speed, 0.2) and has_infinite_ammo() and use_center_aim(h))
	assert(mod_hp_mode(7) == HPMode.REGEN and get_move_speed_multiplier(7) == 1.5 and get_jump_multiplier(7) == 2.5)
	assert(get_melee_force_multiplier(7, "kick_object") == 20)
	money_mod_enabled = true
	assert(money_mod_enabled and !mod_session_active())
	Network.is_host = true
	_reset_mod_rules()
	mod_values = MOD_DEFAULTS.duplicate()
	assert(firing_speed == 0.3 and get_melee_force_multiplier(7, "punch") == 1)
	InputMap.add_action("test_fire")
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	InputMap.action_add_event("test_fire", click)
	var move = InputEventKey.new()
	move.keycode = KEY_W
	InputMap.add_action("test_move")
	InputMap.action_add_event("test_move", move)
	var old_mode = mouse_mode
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	assert(Input.is_action_pressed("test_fire"))
	click.pressed = false
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	click.pressed = true
	key(KEY_F9)
	assert(mod_menu_open and !speed_mod_enabled and mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await get_tree().process_frame
	await get_tree().process_frame
	var speed_button = mod_rows.get_child(0).get_child(-1)
	var menu_panel = mod_status.get_parent().get_parent()
	assert(menu_panel.size.x == 550 and menu_panel.size.y > 100 and menu_panel.size.y <= 720 * 0.75)
	assert(mod_rows.get_child(0).get_child(1).get_theme_font_size("font_size") == 13)
	click.position = speed_button.get_global_rect().get_center()
	click.global_position = click.position
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	get_viewport().push_input(click, true)
	assert(!Input.is_action_pressed("test_fire"))
	click.pressed = false
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	get_viewport().push_input(click, true)
	await get_tree().process_frame
	assert(speed_mod_enabled)
	key(KEY_ESCAPE)
	assert(!mod_menu_open and mouse_mode == old_mode)
	assert(InputMap.action_has_event("test_fire", click))
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	assert(Input.is_action_pressed("test_fire"))
	click.pressed = false
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	key(KEY_END)
	assert(melee_mod_enabled)
	_update_mod_hud()
	assert("Импульс" in mod_hud.text)
	assert(mod_hud_panel.position.x == 12)
	get_viewport().size = Vector2i(3440, 1440)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(mod_hud_panel.get_rect().end.y == 1428)
	key(KEY_F9)
	for tab in range(6):
		mod_tabs.current_tab = tab
		await get_tree().process_frame
		if !(menu_panel.size.x == 550 and menu_panel.size.y > 100 and menu_panel.size.y <= 1440 * 0.75): push_error("menu size at 1440")
		if !(menu_panel.get_global_rect().position.y >= 0 and menu_panel.get_global_rect().end.y <= 1440): push_error("menu bounds at 1440")
	key(KEY_ESCAPE)
	assert(mod_hud.get_theme_constant("outline_size") <= 1)
	var preview := OS.get_environment("SP_HUD_PREVIEW")
	if preview:
		get_viewport().render_target_update_mode = SubViewport.UPDATE_ALWAYS
		mod_values.fps = true
		_mod_message("Импульс включено")
		_update_mod_hud()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(0, 1200, 320, 240)).save_png(preview + "-hud.png")
		key(KEY_F9)
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(1420, 420, 600, 600)).save_png(preview + "-menu.png")
		key(KEY_ESCAPE)
		mod_values.fps = false
	get_viewport().size = Vector2i(1280, 720)
	assert(mod_hud_panel.get_rect().end.y == 708)
	key(KEY_F9)
	for tab in range(6):
		mod_tabs.current_tab = tab
		await get_tree().process_frame
		if !(menu_panel.size.y > 100 and menu_panel.size.y <= 720 * 0.75): push_error("menu size at 720")
		if !(menu_panel.get_global_rect().position.y >= 0 and menu_panel.get_global_rect().end.y <= 720): push_error("menu bounds at 720")
	mod_tabs.current_tab = 1
	assert(!_valid_mod_key("melee_mod_enabled", KEY_W, mod_keys))
	var default_event = InputEventKey.new()
	default_event.physical_keycode = KEY_F8
	InputMap.action_add_event("ui_accept", default_event)
	assert(_valid_mod_key("aim_mod_enabled", KEY_F8, mod_keys))
	var ui_keys = mod_keys.duplicate()
	ui_keys.melee_mod_enabled = KEY_ENTER
	assert(_valid_mod_key("melee_mod_enabled", KEY_ENTER, ui_keys))
	assert(InputMap.action_get_events("ui_accept").size() > 0)
	assert(_valid_profile(mod_values, mod_keys, []))
	InputMap.action_erase_event("ui_accept", default_event)
	_save_profile()
	assert(FileAccess.file_exists(_profile_path()))
	rebinding = "jump_mod_enabled"
	key(KEY_BACKSPACE)
	assert(mod_keys.jump_mod_enabled == KEY_NONE)
	_load_profile()
	assert(mod_keys.jump_mod_enabled == KEY_NONE)
	assert(_valid_mod_key("hp_mod_enabled", mod_keys.hp_mod_enabled, mod_keys))
	mod_tabs.current_tab = 5
	assert(mod_rows.get_child_count() == 8)
	mod_tabs.current_tab = 4
	_toggle_mod("observer_enabled")
	assert(!observer_enabled and mod_rows.get_child(1).get_child(-1).disabled)
	var nav = SecurityCameraNavigator.new()
	set_meta("authority", 7)
	nav.set_meta("authority", 7)
	add_child(nav)
	nav.player = self
	nav.current_security_camera = Node3D.new()
	add_child(nav.current_security_camera)
	avatar = nav
	player_stats[7] = {"team": 1}
	_toggle_mod("observer_enabled")
	assert(!observer_enabled)
	player_stats[7].team = 0
	spawned_objects = [{"node": h}]
	_toggle_mod("observer_enabled")
	assert(!observer_enabled)
	h.id = 8
	h.player = null
	player_spawner.spawned_objects = [{"node": self}, {"node": self}]
	_toggle_mod("observer_enabled")
	assert(!observer_enabled)
	player_spawner.spawned_objects.pop_back()
	h.id = 7
	_toggle_mod("observer_enabled")
	assert(!observer_enabled)
	h.id = 8
	h.head = Node3D.new()
	h.hips = Node3D.new()
	h.shoulders = Node3D.new()
	for bone in [h.head, h.hips, h.shoulders]: h.add_child(bone)
	h.position.z = -10
	h.head.position.y = 1
	h.shoulders.position.y = 0.6
	_sync_mod_session()
	assert(!mod_rows.get_child(1).get_child(-1).disabled)
	_toggle_mod("observer_enabled")
	_sync_mod_session()
	assert(observer_enabled and observer_canvas.visible)
	assert(_observer_lines(camera, h).size() == 2)
	_toggle_mod("head")
	assert(_observer_lines(camera, h).size() == 3)
	_toggle_mod("pose")
	assert(_observer_lines(camera, h).size() > 3)
	mod_values.distance = 5.0
	assert(_observer_lines(camera, h).is_empty())
	mod_values.opacity = 75.0
	_sync_mod_session()
	assert(is_equal_approx(observer_canvas.modulate.a, 0.75))
	hud_hidden = true
	_sync_mod_session()
	assert(!observer_canvas.visible)
	hud_hidden = false
	_sync_mod_session()
	assert(observer_canvas.visible)
	var source = nav.current_security_camera
	nav.current_security_camera = null
	_sync_mod_session()
	assert(!observer_enabled and !observer_canvas.visible)
	nav.current_security_camera = source
	_toggle_mod("observer_enabled")
	assert(observer_enabled)
	avatar = h
	_sync_mod_session()
	assert(!observer_enabled and !observer_canvas.visible)
	var observer_state = ConfigFile.new()
	assert(observer_state.load(_state_path()) == OK and observer_state.get_value("state", "observer_enabled") == true)
	avatar = nav
	_sync_mod_session()
	assert(!observer_enabled)
	_toggle_mod("observer_enabled")
	assert(observer_enabled)
	player_stats.clear()
	_sync_mod_session()
	assert(!observer_enabled and !observer_canvas.visible)
	player_stats[7] = {"team": 0}
	Network.lobby_host_id = 8
	_toggle_mod("observer_enabled")
	assert(!observer_enabled)
	Network.lobby_host_id = 7
	_toggle_mod("observer_enabled")
	assert(observer_enabled)
	Network.is_host = false
	_sync_mod_session()
	assert(!observer_enabled and !observer_canvas.visible)
	Network.is_host = true
	_sync_mod_session()
	key(KEY_F9)
	mod_tabs.current_tab = 1
	rebinding = "melee_mod_enabled"
	key(KEY_F8)
	assert(mod_keys.melee_mod_enabled == KEY_END)
	rebinding = "melee_mod_enabled"
	key(KEY_F2)
	assert(mod_keys.melee_mod_enabled == KEY_F2)
	assert(_valid_profile(mod_values, mod_keys, []))
	for id in ["speed", "jump", "protection", "regen_delay", "regen_rate", "fire_rate", "melee", "punch", "kick_human", "kick_object", "distance", "opacity", "aimbot_fov", "aimbot_smooth", "aimbot_distance"]:
		var values = mod_values.duplicate()
		for boundary in [MOD_LIMITS[id][0], MOD_LIMITS[id][1]]:
			values[id] = float(boundary)
			if !_valid_profile(values, mod_keys, []): push_error(id + " boundary")
		for outside in [MOD_LIMITS[id][0] - 1, MOD_LIMITS[id][1] + 1]:
			values[id] = float(outside)
			if _valid_profile(values, mod_keys, []): push_error(id + " out of range")
	mod_values.protection = 45.0
	mod_favorites.append("protection")
	_save_profile()
	mod_values = MOD_DEFAULTS.duplicate()
	mod_favorites.clear()
	_load_profile()
	assert(mod_values.protection == 45.0 and "protection" in mod_favorites and mod_keys.melee_mod_enabled == KEY_F2)
	_reset_profile()
	assert(!melee_mod_enabled and mod_values.protection == MOD_DEFAULTS.protection and mod_favorites.is_empty() and mod_keys == MOD_KEYS)
	_load_profile()
	assert(mod_values.protection == MOD_DEFAULTS.protection and mod_keys == MOD_KEYS)
	var bad = ConfigFile.new()
	var invalid_keys = mod_keys.duplicate()
	invalid_keys.melee_mod_enabled = KEY_F9
	assert(!_valid_profile(mod_values, invalid_keys, mod_favorites))
	var invalid_values = mod_values.duplicate()
	invalid_values.protection = 999.0
	assert(!_valid_profile(invalid_values, mod_keys, mod_favorites))
	invalid_values.protection = 45.0
	invalid_values.speed_mod_enabled = true
	bad.set_value("profile", "keys", mod_keys)
	bad.set_value("profile", "values", invalid_values)
	bad.save(_profile_path())
	_load_profile()
	assert(!speed_mod_enabled and mod_values.protection == 45.0 and mod_keys.melee_mod_enabled != KEY_F9)
	var partial = ConfigFile.new()
	partial.set_value("profile", "values", {"protection": 999.0, "speed": "bad", "jump": 2.5})
	partial.set_value("profile", "keys", {"melee_mod_enabled": KEY_F9, "jump_mod_enabled": KEY_F2})
	partial.set_value("profile", "favorites", ["protection", "protection", "unknown", 5])
	partial.save(_profile_path())
	speed_mod_enabled = true
	hp_mode = HPMode.REGEN
	hp_mod_enabled = false
	_load_profile()
	assert(mod_values.protection == MOD_DEFAULTS.protection and mod_values.speed == MOD_DEFAULTS.speed and mod_values.jump == 2.5)
	assert(mod_keys.melee_mod_enabled == MOD_KEYS.melee_mod_enabled and mod_keys.jump_mod_enabled == KEY_F2)
	assert(mod_favorites == ["protection"])
	assert(speed_mod_enabled and hp_mode == HPMode.REGEN and !hp_mod_enabled)
	_reset_mod_rules()
	key(KEY_F9)
	_toggle_mod("hp_mod_enabled")
	assert(hp_mod_enabled)
	var admin_callback = _admin_button_pressed.bind(10, "money", mod_lobby, mod_game_id)
	admin_callback.call()
	assert(admin_calls == 0)
	admin_menu_open = true
	admin_callback.call()
	assert(admin_calls == 1)
	key(KEY_F9)
	assert(mouse_mode == Input.MOUSE_MODE_VISIBLE and mod_menu_open)
	Network.lobby_id += 1
	assert(!mod_session_active())
	_sync_mod_session()
	assert(!mod_menu_open and mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(InputMap.action_has_event("test_fire", click))
	assert(hp_mod_enabled and hp_mode == HPMode.IMMORTAL)
	admin_menu_open = true
	admin_callback.call()
	assert(admin_calls == 1)
	admin_menu_open = false
	mouse_mode = Input.MOUSE_MODE_CAPTURED
	key(KEY_F9)
	gamemode = null
	_sync_mod_session()
	assert(!mod_menu_open and mouse_mode == Input.MOUSE_MODE_VISIBLE)
	gamemode = self
	_sync_mod_session()
	admin_menu_open = true
	Network.is_host = false
	_admin_button_pressed(10, "money", mod_lobby, mod_game_id)
	assert(admin_calls == 1)
	_sync_mod_session()
	assert(!admin_menu_open)
	key(KEY_F5)
	assert(hp_mode == HPMode.PROTECTION and !hp_mod_enabled)
	key(KEY_F5)
	assert(hp_mode == HPMode.REGEN and !hp_mod_enabled)
	key(KEY_F5)
	assert(hp_mode == HPMode.NORMAL and !hp_mod_enabled)
	key(KEY_F5)
	assert(hp_mode == HPMode.IMMORTAL and hp_mod_enabled)
	key(KEY_F9)
	_toggle_mod("speed_mod_enabled")
	assert(speed_mod_enabled)
	Network.lobby_id += 1
	key(KEY_ESCAPE)
	assert(!mod_menu_open and InputMap.action_has_event("test_fire", click))
	await test_features()
	await test_player()
	print("OK F9 menu, HUD, bindings, profiles, HP, movement, weapons, impulses, observer and session reset")
	get_tree().quit()

func test_features():
	Network.is_host = true
	Network.steam_id = 7
	Network.lobby_host_id = 7
	Network.lobby_members = [7, 8]
	Network.lobby_id = 41
	gamemode = self
	_sync_mod_session()
	if mod_menu_open: _set_mod_menu(false)
	_reset_profile()
	mod_values = MOD_DEFAULTS.duplicate()
	mod_keys = MOD_KEYS.duplicate()
	mod_favorites.clear()
	mod_slot = 1
	mod_slot_button.text = "Профиль 1"
	var dir = DirAccess.open("user://")
	if dir:
		for f in ["f9_1.cfg", "f9_2.cfg", "f9_3.cfg", "f9_state.cfg"]:
			if dir.file_exists(f): dir.remove(f)
	mod_state_loaded = false
	mod_profile_dirty = false
	mod_profile_save_at = 0.0
	_sync_mod_session()
	# Startup loads the saved profile slot and its settings before active state.
	mod_slot = 2
	mod_values.protection = 55.0
	mod_values.stealth_mode = true
	mod_keys.esp_enabled = KEY_F3
	mod_keys.aimbot_enabled = KEY_F1
	_save_profile(true)
	_save_active_state()
	mod_slot = 1
	mod_values = MOD_DEFAULTS.duplicate()
	mod_keys = MOD_KEYS.duplicate()
	mod_state_loaded = false
	_sync_mod_session()
	assert(mod_slot == 2 and mod_values.protection == 55.0 and mod_values.stealth_mode)
	assert(mod_keys.esp_enabled == KEY_F3 and mod_keys.aimbot_enabled == KEY_F1)
	# _load_profile_data returns false on a missing file and keeps current values.
	mod_slot = 3
	mod_values.speed = 1.7
	assert(!_load_profile_data(true) and mod_values.speed == 1.7)
	# Restore slot 1 defaults for the autosave checks below.
	mod_slot = 1
	mod_values = MOD_DEFAULTS.duplicate()
	mod_keys = MOD_KEYS.duplicate()
	mod_favorites.clear()
	_save_profile(true)
	_save_active_state()
	if dir and dir.file_exists("f9_2.cfg"): dir.remove("f9_2.cfg")
	# Autosave: favorite, MOD_DEFAULTS toggle, bind, slider debounce, close flush.
	key(KEY_F9)
	assert(mod_menu_open)
	_favorite_mod("protection")
	var cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "favorites", []) == ["protection"])
	_toggle_mod("stealth_mode")
	assert(mod_values.stealth_mode)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "values", {}).get("stealth_mode") == true)
	_toggle_mod("stealth_mode")
	rebinding = "jump_mod_enabled"
	key(KEY_F2)
	assert(mod_keys.jump_mod_enabled == KEY_F2)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "keys", {}).get("jump_mod_enabled") == KEY_F2)
	rebinding = "jump_mod_enabled"
	key(KEY_BACKSPACE)
	assert(mod_keys.jump_mod_enabled == KEY_NONE)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "keys", {}).get("jump_mod_enabled") == KEY_NONE)
	var label = Label.new()
	_mod_slider(2.5, "speed", label)
	label.free()
	assert(mod_profile_dirty and mod_values.speed == 2.5)
	time = 0.0
	mod_profile_save_at = 0.0
	_mod_profile_process()
	assert(!mod_profile_dirty)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "values", {}).get("speed") == 2.5)
	mod_values.speed = 2.6
	mod_profile_dirty = true
	time = 0.1
	_mod_profile_process()
	assert(mod_profile_dirty)
	time = 0.5
	_mod_profile_process()
	assert(!mod_profile_dirty)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "values", {}).get("speed") == 2.6)
	mod_values.speed = 2.7
	mod_profile_dirty = true
	_set_mod_menu(false)
	assert(!mod_profile_dirty)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "values", {}).get("speed") == 2.7)
	# _next_profile: autosave current, load existing or defaults, keep active flags.
	key(KEY_F9)
	speed_mod_enabled = true
	mod_values.speed = 2.2
	mod_favorites = ["speed"]
	mod_keys.jump_mod_enabled = KEY_F2
	_next_profile()
	assert(mod_slot == 2 and mod_values.speed == MOD_DEFAULTS.speed and mod_keys == MOD_KEYS and mod_favorites.is_empty())
	assert(speed_mod_enabled)
	cfg = ConfigFile.new()
	assert(cfg.load("user://f9_1.cfg") == OK and cfg.get_value("profile", "values", {}).get("speed") == 2.2)
	assert(cfg.get_value("profile", "favorites", []) == ["speed"] and cfg.get_value("profile", "keys", {}).get("jump_mod_enabled") == KEY_F2)
	# Switching profile persists the active slot without a manual save.
	mod_state_loaded = false
	mod_slot = 1
	_load_active_state()
	assert(mod_slot == 2)
	mod_values.speed = 1.5
	_save_profile(true)
	_next_profile()
	assert(mod_slot == 3 and mod_values.speed == MOD_DEFAULTS.speed)
	_next_profile()
	assert(mod_slot == 1 and mod_values.speed == 2.2 and mod_favorites == ["speed"] and mod_keys.jump_mod_enabled == KEY_F2)
	assert(mod_status.text == "Профиль загружен")
	# Corrupt next profile reverts slot and settings.
	mod_slot = 1
	mod_values.speed = 2.2
	_save_profile(true)
	var corrupt = FileAccess.open("user://f9_2.cfg", FileAccess.WRITE)
	corrupt.store_string("[profile\nvalues={}")
	corrupt.close()
	_next_profile()
	assert(mod_slot == 1 and mod_values.speed == 2.2)
	if dir and dir.file_exists("f9_2.cfg"): dir.remove("f9_2.cfg")
	# Save failure keeps dirty and reports an error.
	mod_slot = 1
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://f9_1.cfg"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://f9_1.cfg"))
	mod_profile_dirty = true
	assert(!_save_profile(false) and mod_profile_dirty and mod_notice == "Ошибка записи")
	mod_profile_dirty = true
	time = 0.0
	mod_profile_save_at = 0.0
	_mod_profile_process()
	assert(mod_profile_dirty)
	# Discrete changes mark dirty before saving, so a failed write retries.
	mod_profile_dirty = false
	_favorite_mod("protection")
	assert(mod_profile_dirty and "protection" in mod_favorites)
	mod_favorites.erase("protection")
	mod_profile_dirty = false
	_toggle_mod("stealth_mode")
	assert(mod_profile_dirty and mod_values.stealth_mode)
	_toggle_mod("stealth_mode")
	assert(mod_profile_dirty and !mod_values.stealth_mode)
	mod_profile_dirty = false
	rebinding = "jump_mod_enabled"
	key(KEY_F2)
	assert(mod_profile_dirty and mod_keys.jump_mod_enabled == KEY_F2)
	rebinding = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://f9_1.cfg"))
	_save_profile(true)
	# _reset_profile resets settings, keys, favorites, active flags and saves both files.
	_reset_profile()
	assert(mod_values == MOD_DEFAULTS and mod_keys == MOD_KEYS and mod_favorites.is_empty())
	assert(!speed_mod_enabled and hp_mode == HPMode.NORMAL and !observer_enabled)
	cfg = ConfigFile.new()
	assert(cfg.load(_profile_path()) == OK and cfg.get_value("profile", "values", {}) == MOD_DEFAULTS)
	var state = ConfigFile.new()
	assert(state.load(_state_path()) == OK and state.get_value("state", "speed_mod_enabled") == false and state.get_value("state", "hp_mode") == HPMode.NORMAL)
	# Active state persists across _sync_mod_session and reloads lazily.
	speed_mod_enabled = true
	esp_enabled = true
	hp_mode = HPMode.PROTECTION
	hp_mod_enabled = false
	observer_enabled = false
	_save_active_state()
	speed_mod_enabled = false
	esp_enabled = false
	hp_mode = HPMode.NORMAL
	hp_mod_enabled = false
	mod_state_loaded = false
	_sync_mod_session()
	assert(speed_mod_enabled and esp_enabled and hp_mode == HPMode.PROTECTION and !hp_mod_enabled)
	Network.lobby_id += 1
	_sync_mod_session()
	assert(speed_mod_enabled and esp_enabled and hp_mode == HPMode.PROTECTION)
	_reset_mod_rules()
	assert(!speed_mod_enabled and !esp_enabled and hp_mode == HPMode.NORMAL)
	# F5 cycles all four modes in game and in the menu.
	hp_mode = HPMode.NORMAL
	hp_mod_enabled = false
	_toggle_mod("hp_mod_enabled")
	assert(hp_mode == HPMode.IMMORTAL and hp_mod_enabled and mod_notice == HP_NAMES[HPMode.IMMORTAL])
	_toggle_mod("hp_mod_enabled")
	assert(hp_mode == HPMode.PROTECTION and !hp_mod_enabled)
	_toggle_mod("hp_mod_enabled")
	assert(hp_mode == HPMode.REGEN and !hp_mod_enabled)
	_toggle_mod("hp_mod_enabled")
	assert(hp_mode == HPMode.NORMAL and !hp_mod_enabled)
	key(KEY_F9)
	key(KEY_F5)
	assert(hp_mode == HPMode.IMMORTAL and hp_mod_enabled)
	key(KEY_F5)
	assert(hp_mode == HPMode.PROTECTION and !hp_mod_enabled)
	key(KEY_ESCAPE)
	# F5 in the menu respects remapping and resets row opacity on open/close.
	mod_keys.hp_mod_enabled = KEY_F2
	mod_rows.modulate.a = 0.5
	key(KEY_F9)
	assert(mod_rows.modulate.a == 1.0)
	key(KEY_F5)
	assert(hp_mode == HPMode.PROTECTION and !hp_mod_enabled)
	key(KEY_ESCAPE)
	assert(mod_rows.modulate.a == 1.0)
	mod_keys.hp_mod_enabled = KEY_F5
	# Stealth mode: damage, regen and _update_hp_mod thresholds.
	var h2 = Human.new()
	add_child(h2)
	h2.id = 7
	h2.player = self
	h2.alive = true
	h2.blood = 50.0
	h2.consciousness = 1.0
	local_human = h2
	hp_mode = HPMode.IMMORTAL
	mod_values.stealth_mode = true
	assert(is_equal_approx(mod_hit_damage(h2, 20), 7.0))
	h2.blood = 50.0
	h2.mod_since_hit = 0.0
	mod_regenerate(h2, 2.5)
	assert(is_equal_approx(h2.blood, 52.0))
	mod_regenerate(h2, 0.5)
	assert(is_equal_approx(h2.blood, 54.0))
	var bone = HumanBone.new()
	h2.bones.add_child(bone)
	bone.bleeding = true
	bone.fire_duration = 1.0
	bone.skin_health = 0.1
	bone.bone_health = 0.1
	bone.total_health = 0.1
	bone.broken = true
	bone.disabled = true
	bone.all_motors_disabled = true
	var ui = FakeUI.new()
	add_child(ui)
	h2.user_interface = ui
	h2.blood = 10.0
	h2.consciousness = 0.1
	h2.clamped_consciousness = 0.2
	h2.flash = 0.8
	h2.concussion = 0.7
	h2.dizziness = 0.6
	h2.resistance = 0.5
	h2.poison = 0.9
	h2.kick_fatigue = 0.5
	h2.recent_blood_loss = 20.0
	h2.recent_hits = [5.0]
	h2.flinch_amount = 0.4
	h2.screen_shake_offset = Vector3(1, 1, 1)
	h2.is_stunned = true
	h2.is_ragdoll = true
	_update_hp_mod()
	assert(h2.blood == 35.0 and h2.consciousness == 0.35)
	assert(!bone.bleeding and bone.fire_duration == 0.0 and bone.skin_health == 0.5 and bone.bone_health == 0.5 and bone.total_health == 0.5)
	assert(h2.clamped_consciousness == 1.0 and h2.flash == 0.0 and h2.concussion == 0.0 and h2.dizziness == 0.0)
	assert(h2.resistance == 0.0 and h2.poison == 0.0 and h2.kick_fatigue == 0.0 and h2.recent_blood_loss == 0.0 and h2.recent_hits.is_empty())
	assert(h2.flinch_amount == 0.0 and h2.screen_shake_offset == Vector3.ZERO and !h2.is_stunned and !h2.is_ragdoll)
	assert(!bone.broken and !bone.disabled and !bone.all_motors_disabled)
	assert(ui.interpolated_consciousness == 1.0 and ui.interpolated_blood == 1.0 and ui.interpolated_flash == 0.0 and ui.interpolated_concussion == 0.0 and ui.interpolated_dizziness == 0.0 and ui.interpolated_resistance == 0.0)
	mod_values.stealth_mode = false
	h2.blood = 10.0
	h2.consciousness = 0.1
	h2.clamped_consciousness = 0.2
	h2.flash = 0.8
	h2.concussion = 0.7
	h2.dizziness = 0.6
	h2.resistance = 0.5
	h2.poison = 0.9
	h2.kick_fatigue = 0.5
	h2.recent_blood_loss = 20.0
	h2.recent_hits = [5.0]
	h2.flinch_amount = 0.4
	h2.screen_shake_offset = Vector3(1, 1, 1)
	h2.is_stunned = true
	h2.is_ragdoll = true
	bone.skin_health = 0.1
	bone.bone_health = 0.1
	bone.total_health = 0.1
	bone.broken = true
	bone.disabled = true
	bone.all_motors_disabled = true
	_update_hp_mod()
	assert(h2.blood == 100.0 and h2.consciousness == 1.0 and bone.skin_health == 1.0 and bone.bone_health == 1.0 and bone.total_health == 1.0)
	assert(h2.clamped_consciousness == 1.0 and h2.flash == 0.0 and h2.concussion == 0.0 and h2.dizziness == 0.0)
	assert(h2.resistance == 0.0 and h2.poison == 0.0 and h2.kick_fatigue == 0.0 and h2.recent_blood_loss == 0.0 and h2.recent_hits.is_empty())
	assert(h2.flinch_amount == 0.0 and h2.screen_shake_offset == Vector3.ZERO and !h2.is_stunned and !h2.is_ragdoll)
	assert(!bone.broken and !bone.disabled and !bone.all_motors_disabled)
	assert(ui.interpolated_consciousness == 1.0 and ui.interpolated_blood == 1.0 and ui.interpolated_flash == 0.0 and ui.interpolated_concussion == 0.0 and ui.interpolated_dizziness == 0.0 and ui.interpolated_resistance == 0.0)
	h2.user_interface = null
	hp_mode = HPMode.NORMAL
	# Aimbot settings, UI and logic.
	assert(MOD_DEFAULTS.aimbot_fov == 15.0 and MOD_DEFAULTS.aimbot_smooth == 0.3 and MOD_DEFAULTS.aimbot_head == true)
	assert(MOD_DEFAULTS.aimbot_visible == true and MOD_DEFAULTS.aimbot_distance == 150.0 and MOD_DEFAULTS.aimbot_hold == false)
	assert(MOD_LIMITS.aimbot_fov == [1, 90, 1] and MOD_LIMITS.aimbot_smooth == [0, 0.9, 0.05] and MOD_LIMITS.aimbot_distance == [10, 250, 5])
	assert(MOD_TITLES.aimbot_fov == "Угол автоприцела, °" and MOD_TITLES.aimbot_smooth == "Плавность автоприцела")
	assert(MOD_TITLES.aimbot_head == "Автоприцел в голову" and MOD_TITLES.aimbot_visible == "Только видимые")
	assert(MOD_TITLES.aimbot_distance == "Дальность автоприцела, м" and MOD_TITLES.aimbot_hold == "Только при прицеливании")
	assert(MOD_TABS["Оружие"].slice(4) == ["aimbot_enabled", "aimbot_fov", "aimbot_smooth", "aimbot_head", "aimbot_visible", "aimbot_distance", "aimbot_hold"])
	key(KEY_F9)
	mod_tabs.current_tab = 2
	_refresh_mod_rows()
	assert(mod_rows.get_child_count() == MOD_TABS["Оружие"].size())
	assert(mod_rows.get_child(5).get_child(2) is HSlider and mod_rows.get_child(7).get_child(2) is CheckBox)
	key(KEY_ESCAPE)
	var enemy = Human.new()
	add_child(enemy)
	enemy.id = 8
	enemy.alive = true
	enemy.team = 0
	enemy.is_arrested = false
	enemy.head = Node3D.new()
	enemy.shoulders = Node3D.new()
	enemy.hips = Node3D.new()
	for b in [enemy.head, enemy.shoulders, enemy.hips]: enemy.add_child(b)
	enemy.head.position = Vector3(2, 0, -10)
	enemy.shoulders.position = Vector3(2, -0.5, -10)
	enemy.hips.position = Vector3(2, -1, -10)
	spawned_objects = [{"node": enemy}]
	camera.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	camera.make_current()
	aimbot_enabled = true
	mod_values.aimbot_fov = 15.0
	mod_values.aimbot_distance = 150.0
	mod_values.aimbot_head = true
	mod_values.aimbot_visible = true
	mod_values.aimbot_hold = false
	mod_values.aimbot_smooth = 0.0
	h2.pivot.rotation = Vector3.ZERO
	_update_aimbot(0.016)
	await get_tree().process_frame
	var expected_yaw = atan2(-2.0, 10.0)
	assert(abs(h2.pivot.rotation.y - expected_yaw) < 0.01)
	mod_values.aimbot_fov = 5.0
	h2.pivot.rotation = Vector3.ZERO
	_update_aimbot(0.016)
	await get_tree().process_frame
	assert(h2.pivot.rotation.y == 0.0)
	mod_values.aimbot_fov = 15.0
	mod_values.aimbot_distance = 5.0
	_update_aimbot(0.016)
	await get_tree().process_frame
	assert(h2.pivot.rotation.y == 0.0)
	mod_values.aimbot_distance = 150.0
	mod_values.aimbot_head = false
	assert(_aimbot_target_point(enemy) == enemy.shoulders.global_position)
	mod_values.aimbot_head = true
	assert(_aimbot_target_point(enemy) == enemy.head.global_position)
	if !InputMap.has_action("alt_primary_item_action"): InputMap.add_action("alt_primary_item_action")
	mod_values.aimbot_hold = true
	h2.pivot.rotation = Vector3.ZERO
	_update_aimbot(0.016)
	await get_tree().process_frame
	assert(h2.pivot.rotation.y == 0.0)
	Input.action_press("alt_primary_item_action")
	_update_aimbot(0.016)
	await get_tree().process_frame
	assert(abs(h2.pivot.rotation.y - expected_yaw) < 0.01)
	Input.action_release("alt_primary_item_action")
	mod_values.aimbot_hold = false
	assert(_aimbot_visible(h2, enemy, enemy.head.global_position))
	var blocker = StaticBody3D.new()
	blocker.collision_layer = 1
	var shape = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(1, 1, 1)
	shape.shape = box
	blocker.add_child(shape)
	add_child(blocker)
	blocker.global_position = Vector3(1, 0, -5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(!_aimbot_visible(h2, enemy, enemy.head.global_position))
	blocker.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(_aimbot_visible(h2, enemy, enemy.head.global_position))
	var aim_dir = (enemy.head.global_position - h2.eyespoint.global_position).normalized()
	mod_values.aimbot_smooth = 0.5
	h2.pivot.rotation = Vector3.ZERO
	_apply_aim_rotation(h2, aim_dir, 0.016)
	assert(abs(h2.pivot.rotation.y - expected_yaw * 0.48) < 0.01)
	mod_values.aimbot_smooth = 0.0
	h2.pivot.rotation = Vector3.ZERO
	_apply_aim_rotation(h2, aim_dir, 0.016)
	assert(abs(h2.pivot.rotation.y - expected_yaw) < 0.01)
	aimbot_enabled = false
	spawned_objects = []
	# Guest admin panel, handshake and item giving.
	Network.is_host = false
	Network.steam_id = 8
	Network.lobby_host_id = 7
	Network.lobby_members = [7, 8]
	Network.lobby_id = 41
	_sync_mod_session()
	assert(mod_game_active() and !mod_session_active() and !mod_host_has_mod)
	key(KEY_F4)
	assert(admin_menu_open and mouse_mode == Input.MOUSE_MODE_VISIBLE)
	key(KEY_F4)
	assert(!admin_menu_open and mouse_mode == Input.MOUSE_MODE_CAPTURED)
	player_stats[8] = {"team": 0}
	h2.id = 8
	humans_by_id[8] = h2
	_open_admin_menu()
	assert(admin_menu_open)
	var options = []
	var action_buttons = []
	for child in admin_menu_list.get_children():
		if child is HBoxContainer:
			for sub in child.get_children():
				if sub is OptionButton: options.append(sub)
				if sub is Button and sub.text in ["Убить", "Взрыв", "Рага", "ТП", "Наруч", "Деньги"]: action_buttons.append(sub)
	assert(options.size() == 2)
	assert(options[0].item_count == 2 and options[0].get_item_text(0) == "bandage" and options[0].get_item_text(1) == "medkit")
	assert(options[1].item_count == 1 and options[1].get_item_metadata(0) == 8)
	assert(action_buttons.size() == 6)
	for btn in action_buttons:
		if !btn.disabled: push_error("guest action button enabled")
	var guest_hint_found = false
	for child in admin_menu_list.get_children():
		if child is Label and "Действия — только у ведущего; предметы — можно" in child.text: guest_hint_found = true
	assert(guest_hint_found)
	_close_admin_menu()
	assert(!admin_menu_open and mouse_mode == Input.MOUSE_MODE_CAPTURED)
	# Handshake survives a game_id change in the same lobby/host and resets on lobby/host change.
	mod_host_has_mod = false
	RPC_mod_hello(9)
	assert(!mod_host_has_mod)
	Network.sent.clear()
	RPC_mod_hello(7)
	assert(mod_host_has_mod and mod_hello_lobby == Network.lobby_id and mod_hello_host == Network.lobby_host_id)
	assert(Network.sent.size() == 1 and Network.sent[0][0] == 1 and Network.sent[0][2] == "RPC_mod_hello_ack")
	gamemode = null
	_sync_mod_session()
	assert(mod_host_has_mod)
	gamemode = self
	_sync_mod_session()
	assert(mod_host_has_mod)
	Network.lobby_id += 1
	_sync_mod_session()
	assert(!mod_host_has_mod)
	Network.lobby_id -= 1
	_sync_mod_session()
	assert(!mod_host_has_mod)
	RPC_mod_hello(7)
	assert(mod_host_has_mod)
	# Host change in the same lobby resets the handshake.
	Network.lobby_host_id = 9
	_sync_mod_session()
	assert(!mod_host_has_mod)
	Network.lobby_host_id = 7
	_sync_mod_session()
	assert(!mod_host_has_mod)
	RPC_mod_hello(7)
	assert(mod_host_has_mod)
	# Guest action buttons only show a message; host actions are not sent.
	admin_menu_open = true
	Network.sent.clear()
	_admin_button_pressed(7, "kill", mod_lobby, mod_game_id)
	assert(Network.sent.is_empty() and mod_notice == "Действия — только у ведущего")
	admin_menu_open = false
	# Session change closes the F4 admin menu.
	_open_admin_menu()
	assert(admin_menu_open)
	Network.lobby_id += 1
	_sync_mod_session()
	assert(!admin_menu_open)
	Network.lobby_id -= 1
	_sync_mod_session()
	# Giveable item filter: non-Item scenes are skipped.
	var non_item_scene = PackedScene.new()
	var non_item_node = Node3D.new()
	non_item_scene.pack(non_item_node)
	non_item_node.free()
	object_list["zone"] = non_item_scene
	var item_scene = PackedScene.new()
	var item_node = Item.new()
	item_scene.pack(item_node)
	item_node.free()
	object_list["real_item"] = item_scene
	mod_giveable_items = []
	var giveable = _giveable_item_ids()
	assert(giveable.has("bandage") and giveable.has("medkit") and giveable.has("real_item") and !giveable.has("zone"))
	object_list.erase("zone")
	object_list.erase("real_item")
	mod_giveable_items = []
	# Host RPCs.
	Network.is_host = true
	Network.steam_id = 7
	Network.lobby_host_id = 7
	Network.lobby_members = [7, 8]
	_sync_mod_session()
	# Host hello retries up to 3 times and stops after ack.
	mod_greeted.clear()
	Network.sent.clear()
	time = 0.0
	mod_hello_next = 0.0
	_mod_hello_process()
	assert(mod_greeted.get(8) == 1 and Network.sent.size() == 1 and Network.sent[0][2] == "RPC_mod_hello")
	mod_hello_next = 0.0
	_mod_hello_process()
	mod_hello_next = 0.0
	_mod_hello_process()
	assert(mod_greeted.get(8) == 3 and Network.sent.size() == 3)
	mod_hello_next = 0.0
	_mod_hello_process()
	assert(Network.sent.size() == 3)
	RPC_mod_hello_ack(8)
	assert(mod_greeted.get(8) == -1)
	mod_hello_next = 0.0
	_mod_hello_process()
	assert(Network.sent.size() == 3)
	admin_calls = 0
	admin_menu_open = true
	_admin_button_pressed(7, "kill", mod_lobby, mod_game_id)
	assert(admin_calls == 1)
	admin_menu_open = false
	spawned_items.clear()
	Network.sent.clear()
	h2.id = 7
	h2.alive = true
	h2.midsection.global_position = Vector3(1, 2, 3)
	h2.pivot.global_rotation = Vector3(0, 0.5, 0)
	humans_by_id[7] = h2
	RPC_mod_give_item(9, 7, "bandage")
	assert(spawned_items.is_empty())
	RPC_mod_give_item(8, 7, "bandage")
	assert(spawned_items.size() == 1 and spawned_items[0][0] == "bandage" and spawned_items[0][1] == 7)
	assert(Network.sent.size() == 1 and Network.sent[0][0] == 7 and Network.sent[0][2] == "RPC_equip_item")
	assert(Network.sent[0][3][0] == -1 and Network.sent[0][3][1] == spawned_items[0][4].get_path())
	RPC_mod_give_item(8, 7, "missing")
	assert(spawned_items.size() == 1)
	h2.alive = false
	RPC_mod_give_item(8, 7, "medkit")
	assert(spawned_items.size() == 1)
	h2.alive = true
	spawned_items.clear()
	Network.sent.clear()
	_admin_give_item(7, "medkit")
	assert(spawned_items.size() == 1 and spawned_items[0][0] == "medkit")
	# Guest give requests are capped at MOD_GIVE_LIMIT.
	mod_give_counts.clear()
	spawned_items.clear()
	Network.sent.clear()
	for i in range(20):
		RPC_mod_give_item(8, 7, "bandage")
	assert(spawned_items.size() == 20 and mod_give_counts.get(8) == 20)
	RPC_mod_give_item(8, 7, "bandage")
	assert(spawned_items.size() == 20)
	# Guest with host mod sends RPC; without host mod gives locally to self.
	Network.is_host = false
	Network.steam_id = 8
	Network.lobby_host_id = 7
	_sync_mod_session()
	mod_host_has_mod = true
	Network.sent.clear()
	_admin_give_item(7, "bandage")
	assert(Network.sent.size() == 1 and Network.sent[0][0] == 1 and Network.sent[0][2] == "RPC_mod_give_item" and Network.sent[0][3] == [7, "bandage"])
	mod_host_has_mod = false
	object_spawner = FakeObjectSpawner.new()
	add_child(object_spawner)
	h2.id = 8
	h2.alive = true
	h2.armR_manager.attached_item = null
	h2.armL_manager.attached_item = null
	local_human = h2
	Network.sent.clear()
	_admin_give_item(8, "bandage")
	assert(object_spawner.calls.size() == 1 and object_spawner.calls[0][0] == 7 and object_spawner.calls[0][1] == 8)
	assert(object_spawner.calls[0][3].object_id == "bandage")
	assert(object_spawner.last_item.attach_calls.size() == 1)
	assert(object_spawner.last_item.attach_calls[0][0] == 8 and object_spawner.last_item.attach_calls[0][2] == h2.armR_manager.get_path())
	assert(Network.sent.is_empty())
	var item_r = Item.new()
	add_child(item_r)
	var item_l = Item.new()
	add_child(item_l)
	h2.armR_manager.attached_item = item_r
	h2.armL_manager.attached_item = item_l
	_admin_give_item(8, "medkit")
	assert(object_spawner.calls.size() == 2 and object_spawner.last_item.attach_calls.is_empty())
	assert(object_spawner.last_item.global_position != h2.midsection.global_position)
	h2.armR_manager.attached_item = null
	h2.armL_manager.attached_item = null
	Network.is_offline_lobby = false
	Network.sent.clear()
	_admin_give_item(8, "bandage")
	assert(object_spawner.calls.size() == 3 and object_spawner.last_item.attach_calls.size() == 1)
	Network.is_offline_lobby = true
	Network.sent.clear()
	_admin_give_item(7, "bandage")
	assert(object_spawner.calls.size() == 3 and mod_notice == "Нужен мод у ведущего")
	# Outdated version shows the banner and starts the update automatically.
	mod_update_blocking = false
	mod_update_auto_started = false
	mod_latest_version = "9.9.9"
	mod_update_busy = true
	_apply_mod_update_state()
	assert(mod_update_blocking and mod_update_auto_started and is_instance_valid(mod_update_layer) and mod_update_layer.visible)
	mod_update_busy = false
	mod_update_blocking = false
	mod_latest_version = ""
	if is_instance_valid(mod_update_layer): mod_update_layer.visible = false
	# Restore host state.
	Network.is_host = true
	Network.steam_id = 7
	Network.lobby_host_id = 7
	Network.lobby_members = [7, 8]
	_sync_mod_session()
	local_human = null
	spawned_objects = []
	player_stats.clear()
	humans_by_id.clear()
	admin_menu_open = false
	mod_host_has_mod = false
	mod_values = MOD_DEFAULTS.duplicate()
	mod_keys = MOD_KEYS.duplicate()
	mod_favorites.clear()
	_reset_mod_rules()

func test_player():
	var player = load("player.gd").new()
	add_child(player)
	player.setup(self)
	var body = player.avatar
	for action in PLAYER_ACTIONS:
		if !InputMap.has_action(action): InputMap.add_action(action)
	var motion = InputEventMouseMotion.new()
	motion.relative = Vector2(9, 4)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player._input(motion)
	Input.action_press("jump")
	Input.action_press("drop_item")
	Input.action_press("primary_item_action")
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.shots == 1 and body.throwing_arm != null and body.last_input.input_holding_jump)
	assert(body.last_input.input_mouse_motion == motion.relative and mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.last_input.input_holding_primary_item_action)
	player._input(motion)
	key(KEY_F9)
	assert(Input.is_action_pressed("jump") and Input.is_action_pressed("drop_item"))
	await get_tree().physics_frame
	player._input(motion)
	assert(player.input_mouse_motion == Vector2.ZERO)
	player._physics_process(0.016)
	assert(mouse_mode == Input.MOUSE_MODE_VISIBLE and body.last_input.input_mouse_motion == Vector2.ZERO)
	assert(!body.last_input.input_holding_primary_item_action and !body.last_input.input_holding_jump)
	assert(!body.armL_manager.is_throwing and !body.throwing_arm)
	assert(body.jumps == 0 and body.armL_manager.throws == 0 and body.releases == 0)
	Input.action_release("primary_item_action")
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.releases == 0 and mouse_mode == Input.MOUSE_MODE_VISIBLE)
	key(KEY_ESCAPE)
	await get_tree().physics_frame
	player._physics_process(0.016)
	await get_tree().physics_frame
	player._physics_process(0.016)
	Input.action_release("jump")
	Input.action_release("drop_item")
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.jumps == 0 and body.armL_manager.throws == 0 and player.input_queue.is_empty())
	assert(!player.pause_menu.visible and mouse_mode == Input.MOUSE_MODE_CAPTURED)
	Input.action_press("jump")
	Input.action_press("drop_item")
	Input.action_press("primary_item_action")
	await get_tree().physics_frame
	player._physics_process(0.016)
	Input.action_release("jump")
	Input.action_release("drop_item")
	Input.action_release("primary_item_action")
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.shots == 2 and body.releases == 1 and body.jumps == 1 and body.armL_manager.throws == 1)
	# A quick open/close can occur entirely between two physics ticks.
	player.add_input_to_queue(body.drop_item)
	key(KEY_F9)
	Input.action_press("primary_item_action")
	Input.action_press("menu")
	key(KEY_ESCAPE)
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(player.input_queue.is_empty() and !player.pause_menu.visible and body.shots == 2)
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(!body.last_input.input_holding_primary_item_action)
	Input.action_release("primary_item_action")
	Input.action_release("menu")
	await get_tree().physics_frame
	player._physics_process(0.016)
	assert(body.releases == 1)
	await get_tree().process_frame
"""
script = script.replace("PLAYER_ACTIONS", repr(sorted(set(re.findall(
    r'Input\.is_action_\w+\("([^"]+)"', PLAYER)))))
# GDRE release builds strip GDScript assert(), including its argument.
script = re.sub(r"(?m)^\tassert\((.*)\)$",
                lambda m: '\tif !(' + m[1] + '): push_error(' + repr(m[1]) + ')', script)
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)
    (path / "player.gd").write_text(player_script, encoding="utf-8")
    (path / "menu.gd").write_text(script.replace("user://", path.as_posix() + "/"), encoding="utf-8")
    (path / "test.gd").write_text("""extends SceneTree
func _initialize():
	var menu = load("menu.gd").new()
	var viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	viewport.add_child(menu)
	menu.run.call_deferred()
	create_timer(3).timeout.connect(quit.bind(1))
""", encoding="utf-8")
    engine = Path(os.environ.get("GDRE_TOOLS") or ROOT / ".tools/gdre/gdre_tools.exe").resolve()
    display = ["--rendering-method", "gl_compatibility", "--minimized"] if os.getenv("SP_HUD_PREVIEW") else ["--headless"]
    result = subprocess.run([engine, *display, "--script", path / "test.gd"], cwd=path,
                            capture_output=True, timeout=20)
    output = (result.stdout + result.stderr).decode("utf-8", "replace")
    filtered = "\n".join(line for line in output.splitlines() if "ConfigFile parse error" not in line)
    assert result.returncode == 0 and "OK F9" in output and "ERROR:" not in filtered, output
    print(next(line for line in output.splitlines() if "OK F9" in line))
