extends Control

const SPAWNABLE_LISTING = preload("uid://bdyxw367cuu7t")

@export var gamemode_manager: GamemodeManager

@onready var main: Control = $main
@onready var check: Control = $check

@onready var spawnable_item_box: HFlowContainer = $main / ScrollContainer / spawnable_item_box
@onready var filter_text: LineEdit = $main / filter

var local_player: Player

func spawn_item(item_id: String) -> void :
	var equip: bool = !Input.is_action_pressed("swap_arm_priority")
	print(equip)

	var object = Globals.spawn_object(item_id, Network.steam_id, local_player.get_front_pos())
	if equip and local_player.avatar is Human and object is Item:
		var h: Human = local_player.avatar
		Network.send(0, h, "RPC_equip_item", [-1, object.get_path()])

func _ready() -> void :
	if Globals.additional_client_permissions:
		await get_tree().process_frame
		_on_yes_button_hold_pressed()

	$main / VBoxContainer / become_cinecam_button.visible = Network.is_host

	local_player = Globals.get_player_by_id(Network.steam_id)
	if !local_player: return
	for item_id in Globals.object_list.keys():
		var spawner_button: SpawnableListing = SPAWNABLE_LISTING.instantiate()
		spawner_button.focus_mode = Control.FOCUS_NONE
		spawner_button.pressed.connect( func(): spawn_item(item_id))
		spawner_button.text = item_id
		spawnable_item_box.add_child(spawner_button)

		var additional = spawner_button.setup(item_id)
		if !additional.is_empty():
			spawner_button.gui_input.connect( func(event: InputEvent):
				if event.is_released(): return
				if event is InputEventMouseButton:
					if event.button_index == MOUSE_BUTTON_RIGHT:
						spawn_item(additional)
			)

var key_code: int = -1
var key_held: bool = false
func _input(event: InputEvent) -> void :
	# Host-menu lock: only the lobby host may open the in-game admin menu (even in Freeplay).
	if Network.is_host and (Globals.additional_client_permissions or OS.is_debug_build()):
		if event.is_action("show_admin_menu"):
			var pressed = event.is_pressed()
			key_code = event.keycode

			if !visible:
				key_held = true
			elif !pressed:
				key_held = false

			if pressed or !filter_text.has_focus():
				toggle(pressed)
		elif event.is_action_released("menu"):
			filter_text.release_focus()
			toggle(false)

	if Network.is_host and Input.is_action_just_pressed("spawn_cinecam"):
		_on_become_cinecam_button_pressed()

func toggle(value):
	visible = value
	local_player.admin_menu_active = value

func filter(text: String = ""):
	for spawnable_listing: SpawnableListing in spawnable_item_box.get_children():
		spawnable_listing.visible = false
		if text.is_empty():
			spawnable_listing.visible = true
		else:
			for keyword in spawnable_listing.keywords:
				if keyword.containsn(text):
					spawnable_listing.visible = true

func _on_spawn_hostage_button_pressed() -> void :
	var human: Human = Globals.spawn_human(0, 0)
	human.enable_brainless = true
	Network.send(0, human, "RPC_setup", [true, true, false, false, false])
	Network.send(0, human, "RPC_teleport_to", [local_player.get_front_pos(), local_player.camera.global_rotation])

func _on_spawn_vip_button_pressed() -> void :
	var human: Human = Globals.spawn_human(0, 1)
	human.enable_brainless = true
	Network.send(0, human, "RPC_setup", [false, false, false, true, false])
	Network.send(0, human, "RPC_teleport_to", [local_player.get_front_pos(), local_player.camera.global_rotation])
	Network.send(0, human, "RPC_set_vip", [randi()])

func _on_spawn_bandit_button_pressed() -> void :
	var human: Human = Globals.spawn_human(0, 1)
	human.enable_brainless = true
	Network.send(0, human, "RPC_setup", [false, false, false, true, false])
	Network.send(0, human, "RPC_teleport_to", [local_player.get_front_pos(), local_player.camera.global_rotation])

func _on_spawn_police_button_pressed() -> void :
	var human: Human = Globals.spawn_human(0, 2)
	human.enable_brainless = true
	Network.send(0, human, "RPC_setup", [false, false, true, false, true])
	Network.send(0, human, "RPC_teleport_to", [local_player.get_front_pos(), local_player.camera.global_rotation])

func _on_add_bandit_objective_button_pressed() -> void :
	gamemode_manager.profit_logger.add_bandit_profit(500, ["Case1", "Case2", "Case3"].pick_random())

func _on_add_police_objective_button_pressed() -> void :
	gamemode_manager.profit_logger.add_police_profit(500, ["Case1", "Case2", "Case3"].pick_random())

func _on_respawn_button_pressed() -> void :
	Network.send(Network.lobby_host_id, gamemode_manager, "RPC_request_respawn_self")

func _on_become_cinecam_button_pressed() -> void :
	var player: Player = Globals.get_player_by_id(Network.steam_id)
	var avatar: Avatar = player.avatar
	if !avatar:
		Globals.send_local_system_message("You have no avatar.")
		return
	if avatar is Cinecam:
		Globals.send_local_system_message("You are already Cinecam.")
		return

	var spawn_position: Vector3 = Vector3.ZERO
	spawn_position = avatar.camera_target.global_position

	var cinecam: Cinecam = Globals.spawn_object("cinecam", Network.steam_id, spawn_position)

	cinecam.saved_avatar = avatar
	if avatar is SecurityCameraNavigator:
		avatar.canvas_layer.visible = false
	Network.send(0, player, "RPC_set_avatar", [cinecam.get_path()])

func _on_filter_text_changed(new_text: String) -> void :
	if key_held:
		var caret = filter_text.caret_column
		var text = new_text.remove_char(key_code)
		filter_text.text = text
		filter_text.caret_column = caret + text.length() - new_text.length()
		return
	filter(new_text)


func _on_yes_button_hold_pressed() -> void :
	Globals.disable_achievements()

	check.visible = false
	main.visible = true
