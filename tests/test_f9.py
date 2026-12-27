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
var app_focused = true
var Network = {"is_host": true, "lobby_id": 41, "steam_id": 7, "lobby_host_id": 7}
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
func _get_local_human(): return null
func _close_admin_menu(): admin_menu_open = false
func _open_admin_menu(): admin_menu_open = true
func _admin_hotkey(_action): pass
var admin_calls := 0
func _host_admin_action(_target, _action): admin_calls += 1
"""
script += GLOBALS[GLOBALS.index("func _admin_button_pressed"):GLOBALS.index("func _admin_hotkey")]
script += GLOBALS[GLOBALS.index("var aim_mod_enabled"):GLOBALS.index("func _process(")]
script += """
var Globals = self
class Arm:
	var human
class Human extends Node3D:
	var head
	var hips
	var shoulders
	var id = 7
	var player
	var blood = 60.0
	var alive = true
	var mod_since_hit = INF
var anchor_master = Arm.new()
var camera = Camera3D.new()
var test_authority := true
"""
script += WEAPON[WEAPON.index("@export var firing_speed"):WEAPON.index("@export var chambering_speed")]
script += WEAPON[WEAPON.index("func has_infinite_ammo"):WEAPON.index("func center_aim_point")].replace(
    "Network.is_authority(self)", "test_authority")
script += GLOBALS[GLOBALS.index("func _make_cheat_label"):GLOBALS.index("func _physics_process")]
# The headless display always reports VISIBLE. Record requested mode changes.
script = script.replace("Input.mouse_mode", "mouse_mode")
script += """
func key(code):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_input(event)

func run():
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
	assert(mod_status.get_parent().get_parent().size == Vector2(620, 520))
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
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(1380, 430, 680, 580)).save_png(preview + "-menu.png")
		key(KEY_ESCAPE)
		mod_values.fps = false
	get_viewport().size = Vector2i(1280, 720)
	assert(mod_hud_panel.get_rect().end.y == 708)
	key(KEY_F9)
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
	assert(mod_keys == MOD_KEYS)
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
	for id in ["speed", "jump", "protection", "regen_delay", "regen_rate", "fire_rate", "melee", "punch", "kick_human", "kick_object", "distance", "opacity"]:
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
	_reset_profile()
	_load_profile()
	assert(!melee_mod_enabled and mod_values.protection == 45.0)
	assert("protection" in mod_favorites and mod_keys.melee_mod_enabled == KEY_F2)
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
	assert(!speed_mod_enabled and mod_values.protection <= 90 and mod_keys.melee_mod_enabled != KEY_F9)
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
	assert(!hp_mod_enabled and hp_mode == 0)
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
	key(KEY_F5)
	assert(hp_mod_enabled)
	key(KEY_F9)
	_toggle_mod("speed_mod_enabled")
	assert(speed_mod_enabled)
	Network.lobby_id += 1
	key(KEY_ESCAPE)
	assert(!mod_menu_open and InputMap.action_has_event("test_fire", click))
	await test_player()
	print("OK F9 menu, HUD, bindings, profiles, HP, movement, weapons, impulses, observer and session reset")
	get_tree().quit()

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
                            capture_output=True, timeout=10)
    output = (result.stdout + result.stderr).decode("utf-8", "replace")
    assert result.returncode == 0 and "OK F9" in output and "ERROR:" not in output, output
    print(next(line for line in output.splitlines() if "OK F9" in line))
