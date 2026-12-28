extends Node
class_name Player

@onready var camera: Camera3D = $camera
@onready var canvas_layer: CanvasLayer = $CanvasLayer
@onready var chat: Control = $CanvasLayer/chat
@onready var comms_center: CommsCenter = $CanvasLayer/comms_center
@onready var pause_menu: Control = $CanvasLayer/pause_menu
@onready var speech_bubble_container: Control = $CanvasLayer/speech_bubble_container
@onready var networker: MultiVector3Networker = $networker
@onready var input_queue_cooldown: Timer = $input_queue_cooldown


var input_dir: Vector3 = Vector3.ZERO
var input_mouse_motion: Vector2 = Vector2.ZERO
var input_camera_rotation: Vector3 = Vector3.ZERO
var input_movement_state: int = 1
var input_thirdperson_state: int = 0
var input_is_crouching: bool = false
var input_swap_arm_priority: bool = false

var input_holding_blindfire: bool = false
var input_holding_freelook: bool = false
var input_holding_show_inventory: bool = false

var input_holding_grab_item: bool = false
var input_holding_drop_item: bool = false
var input_holding_primary_item_action: bool = false
var input_holding_alt_primary_item_action: bool = false
var input_holding_secondary_item_action: bool = false
var input_holding_tertiary_item_action: bool = false
var input_holding_mount_item: bool = false

var input_holding_jump: bool = false
var input_holding_slide: bool = false
var input_holding_bash: bool = false

var fov_override_enabled: bool = false
var fov_override: float = 60.0


var buy_menu_active: bool = false
var admin_menu_active: bool = false

var is_typing: bool = false
var focused_node: Control = null

var input_queue: Array[Callable] = []
const RELEASE_ACTIONS = ["jump", "drop_item", "grab", "primary_item_action", "alt_primary_item_action", "show_inventory"]
var mod_wait_for_press: Array = []


var id: int = 0
var avatar: Avatar = null
var camera_position: Vector3

var is_using_advanced_inventory: bool = false

func _ready() -> void :

	var authority = Network.is_authority(self)
	camera.current = authority
	canvas_layer.visible = authority
	pause_menu.visible = false

	if !authority:
		$CanvasLayer.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		Globals.listening_body = camera

	comms_center.set_comms_device(Globals.main.lobby_comms_device)
	camera.attributes.set("auto_exposure_enabled", SaveSystem.settings_autoexposure)

	get_viewport().gui_focus_changed.connect(_on_focus_changed)

func _on_focus_changed(control: Control) -> void :
	focused_node = control
	is_typing = control is TextEdit or control is LineEdit

func _input(event: InputEvent) -> void :
	if !Network.is_authority(self): return
	if Globals.mod_menu_open or Globals.mod_update_blocking:
		input_mouse_motion = Vector2.ZERO
		return
	if !avatar: return


	if event is InputEventMouseMotion and !pause_menu.visible:
		input_mouse_motion = event.relative * SaveSystem.settings_sensitivity
		if SaveSystem.settings_inverty:
			input_mouse_motion = input_mouse_motion * Vector2(1.0, -1.0)
		if SaveSystem.settings_invertx:
			input_mouse_motion = input_mouse_motion * Vector2(-1.0, 1.0)
		if Input.is_action_pressed("show_inventory") or Input.is_action_pressed("hand_signal_menu") or buy_menu_active or admin_menu_active or (avatar is Human and avatar.free_mouse_override):
			input_mouse_motion = input_mouse_motion * 0.05
		elif Input.is_action_pressed("drop_item"):
			input_mouse_motion = input_mouse_motion * Vector2(0.9, 0.05)
	elif event is InputEventKey and is_typing:
		if event.is_action_released("menu"):
			get_viewport().gui_release_focus()
			_on_focus_changed(null)
		elif !(is_instance_valid(focused_node) and focused_node.has_focus()):
			_on_focus_changed(null)

func _cancel_menu_inputs(active_avatar) -> void:
	input_mouse_motion = Vector2.ZERO
	input_dir = Vector3.ZERO
	input_is_crouching = false
	input_swap_arm_priority = false
	input_holding_blindfire = false
	input_holding_freelook = false
	input_holding_grab_item = false
	input_holding_drop_item = false
	input_holding_primary_item_action = false
	input_holding_alt_primary_item_action = false
	input_holding_secondary_item_action = false
	input_holding_tertiary_item_action = false
	input_holding_mount_item = false
	input_holding_jump = false
	input_holding_slide = false
	input_holding_bash = false
	if input_holding_show_inventory and is_instance_valid(active_avatar) and active_avatar.has_method("close_inventory"):
		active_avatar.close_inventory()
	input_holding_show_inventory = false
	if active_avatar is Human:
		active_avatar.jump_charge = 0.0
		var arm = active_avatar.throwing_arm
		if is_instance_valid(arm) and !arm.is_actively_throwing:
			arm.is_throwing = false
			arm.throw_angle = 0.0
			active_avatar.throwing_arm = null
	if !input_queue.is_empty():
		input_queue.clear()
		for label in $CanvasLayer/queue_vbox.get_children():
			label.queue_free()

func _physics_process(delta: float) -> void :


	if Globals.frame % 120 == 0.0:
		if Network.is_authority(self):
			camera_position = camera.global_position
			for player_id in Network.get_all_members():
				if player_id != Network.steam_id:
					networker.send_data(player_id)

	if !Network.is_authority(self): return

	# Input edges from the closing click/Esc can still be visible on the next physics tick.
	var menu_blocked: bool = Globals.mod_menu_open or Globals.mod_update_blocking or Engine.get_physics_frames() <= Globals.mod_closed_frame + 1
	if !menu_blocked and Input.is_action_just_pressed("menu") and !is_typing and !admin_menu_active:
		pause_menu.visible = !pause_menu.visible
	if !is_instance_valid(avatar):
		avatar = null

	var active_avatar = avatar
	if avatar is Cinecam:
		if avatar.possessing_human:
			active_avatar = avatar.saved_avatar

	if menu_blocked:
		_cancel_menu_inputs(active_avatar)
		mod_wait_for_press.assign(RELEASE_ACTIONS)
	elif !pause_menu.visible and is_instance_valid(active_avatar) and !is_typing:
		# Only a new gameplay press can arm a release after the menu.
		for i in range(mod_wait_for_press.size() - 1, -1, -1):
			if Input.is_action_just_pressed(mod_wait_for_press[i]): mod_wait_for_press.remove_at(i)

		if Input.is_action_just_pressed("progress_thirdperson_state") and OS.is_debug_build():
			input_thirdperson_state += 1
			if input_thirdperson_state > 3:
				input_thirdperson_state = 0

		input_dir = Vector3.ZERO
		if Input.is_action_pressed("forward"): input_dir.z -= 1
		if Input.is_action_pressed("back"): input_dir.z += 1
		if Input.is_action_pressed("left"): input_dir.x -= 1
		if Input.is_action_pressed("right"): input_dir.x += 1

		if Input.is_action_just_pressed("increment_movement_mode") and input_movement_state < 2:
			input_movement_state += 1
		elif Input.is_action_just_pressed("decrement_movement_mode") and input_movement_state > 0:
			input_movement_state -= 1

		if Input.is_action_pressed("crouch"):
			input_is_crouching = true
		else:
			input_is_crouching = false

		if "jump" in mod_wait_for_press:
			input_holding_jump = false
		elif Input.is_action_pressed("jump"):
			input_holding_jump = true
		elif Input.is_action_just_released("jump"):
			input_holding_jump = false
			if active_avatar.has_method("jump"):
				active_avatar.jump()

		input_holding_show_inventory = false
		if "show_inventory" not in mod_wait_for_press and Input.is_action_pressed("show_inventory"):
			input_holding_show_inventory = true
		if Input.is_action_just_pressed("show_inventory"):
			if active_avatar.has_method("open_inventory"):
				start_input_queue_cooldown(0.5, true)
				active_avatar.open_inventory()
		if "show_inventory" not in mod_wait_for_press and Input.is_action_just_released("show_inventory"):
			if active_avatar.has_method("close_inventory"):
				start_input_queue_cooldown(0.5, true)
				active_avatar.close_inventory()

		if Input.is_action_just_pressed("access_inv_slot1"):
			if active_avatar is Human:
				add_input_to_queue( func(): active_avatar.inventory.access_hotbar_slot(0, input_swap_arm_priority))
				start_input_queue_cooldown(0.5)
		if Input.is_action_just_pressed("access_inv_slot2"):
			if active_avatar is Human:
				add_input_to_queue( func(): active_avatar.inventory.access_hotbar_slot(1, input_swap_arm_priority))
				start_input_queue_cooldown(0.5)
		if Input.is_action_just_pressed("access_inv_slot3"):
			if active_avatar is Human:
				add_input_to_queue( func(): active_avatar.inventory.access_hotbar_slot(2, input_swap_arm_priority))
				start_input_queue_cooldown(0.5)
		if Input.is_action_just_pressed("access_inv_slot4"):
			if active_avatar is Human:
				add_input_to_queue( func(): active_avatar.inventory.access_hotbar_slot(3, input_swap_arm_priority))
				start_input_queue_cooldown(0.5)

		if Input.is_action_just_pressed("show_buy_menu"):
			if active_avatar is Human:
				Signalbuffer.show_buy_menu.emit()


		if !input_holding_show_inventory and !admin_menu_active and !buy_menu_active:
			if Input.is_action_pressed("swap_arm_priority"):
				input_swap_arm_priority = true
			else:
				input_swap_arm_priority = false

			input_holding_grab_item = false
			if Input.is_action_just_pressed("grab"):
				if active_avatar.has_method("pressed_grab_item"):
					add_input_to_queue( func(): active_avatar.pressed_grab_item())
			elif "grab" in mod_wait_for_press:
				pass
			elif Input.is_action_pressed("grab"):
				input_holding_grab_item = true
			elif Input.is_action_just_released("grab"):
				if active_avatar.has_method("released_grab_item"):
					add_input_to_queue( func(): active_avatar.released_grab_item())

			input_holding_drop_item = false
			if Input.is_action_just_pressed("drop_item"):
				if active_avatar.has_method("drop_item"):
					add_input_to_queue( func(): active_avatar.drop_item())
			elif "drop_item" in mod_wait_for_press:
				pass
			elif Input.is_action_pressed("drop_item"):
				input_holding_drop_item = true
			elif Input.is_action_just_released("drop_item"):
				if active_avatar.has_method("release_drop_item"):
					add_input_to_queue( func(): active_avatar.release_drop_item())

			if Input.is_action_just_pressed("swap_items"):
				if active_avatar.has_method("swap_items"):
					add_input_to_queue( func(): active_avatar.swap_items())

			if Input.is_action_just_pressed("force_ragdoll"):
				if active_avatar.has_method("RPC_toggle_forced_ragdoll"):
					Network.send(0, active_avatar, "RPC_toggle_forced_ragdoll")

			if !(avatar is Human and avatar.free_mouse_override):
				input_holding_primary_item_action = false
				if Input.is_action_just_pressed("primary_item_action"):
					if active_avatar.has_method("primary_item_action"):
						active_avatar.primary_item_action()
				elif "primary_item_action" in mod_wait_for_press:
					pass
				elif Input.is_action_just_released("primary_item_action"):
					if active_avatar.has_method("released_primary_item_action"):
						active_avatar.released_primary_item_action()
				elif Input.is_action_pressed("primary_item_action"):
					input_holding_primary_item_action = true

				input_holding_alt_primary_item_action = false
				if Input.is_action_just_pressed("alt_primary_item_action"):
					if active_avatar.has_method("primary_item_action"):
						active_avatar.primary_item_action(true)
				elif "alt_primary_item_action" in mod_wait_for_press:
					pass
				elif Input.is_action_just_released("alt_primary_item_action"):
					if active_avatar.has_method("released_primary_item_action"):
						active_avatar.released_primary_item_action(true)
				elif Input.is_action_pressed("alt_primary_item_action"):
					input_holding_alt_primary_item_action = true

			input_holding_secondary_item_action = false
			if Input.is_action_just_pressed("secondary_item_action"):
				if active_avatar.has_method("secondary_item_action"):
					add_input_to_queue( func(): active_avatar.secondary_item_action())
			elif Input.is_action_pressed("secondary_item_action"):
				input_holding_secondary_item_action = true

			input_holding_tertiary_item_action = false
			if Input.is_action_just_pressed("tertiary_item_action"):
				if active_avatar.has_method("tertiary_item_action"):
					add_input_to_queue( func(): active_avatar.tertiary_item_action())
			elif Input.is_action_pressed("tertiary_item_action"):
				input_holding_tertiary_item_action = true

			input_holding_mount_item = false
			if Input.is_action_just_pressed("mount_item"):
				if active_avatar.has_method("mount_item"):
					add_input_to_queue( func(): active_avatar.mount_item())
			elif Input.is_action_pressed("mount_item"):
				input_holding_mount_item = true

			if Input.is_action_just_pressed("toggle_flashlight"):


				if active_avatar.has_method("kick"):
					active_avatar.kick()

			if Input.is_action_just_pressed("change_communication_mode"):
				if active_avatar.has_method("change_communication_mode") and !comms_center.is_typing and !comms_center.is_voiping:
					add_input_to_queue( func(): active_avatar.change_communication_mode())

			input_holding_blindfire = false
			if Input.is_action_just_pressed("blindfire"):
				if active_avatar.has_method("reset_blindfire"):
					active_avatar.reset_blindfire()
			elif Input.is_action_pressed("blindfire"):
				input_holding_blindfire = true

			if Input.is_action_just_pressed("convenience_slot"):
				if active_avatar is Human:
					add_input_to_queue( func(): active_avatar.inventory.access_convenience_slot())

	var final_mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(avatar) and (avatar is Human or avatar is Cinecam):
		final_mouse_mode = Input.MOUSE_MODE_CAPTURED
		if Globals.mod_menu_open or Globals.mod_update_blocking or Globals.admin_menu_open or pause_menu.visible or Input.is_action_pressed("show_inventory") or buy_menu_active or admin_menu_active:
			final_mouse_mode = Input.MOUSE_MODE_VISIBLE
		if avatar is Human and avatar.free_mouse_override:
			final_mouse_mode = Input.MOUSE_MODE_VISIBLE

		if !Globals.app_focused:
			final_mouse_mode = Input.MOUSE_MODE_VISIBLE

		match input_movement_state:
			2:
				var target_fov = 60.0
				if avatar is Human:
					if avatar.armR_manager.attached_item:
						if avatar.armR_manager.attached_item.zoom_point:
							target_fov = avatar.armR_manager.attached_item.zoom_fov
				camera.fov = lerp(camera.fov, target_fov, clamp(delta * 4.0, 0.0, 1.0))
			1:
				camera.fov = lerp(camera.fov, 85.0, clamp(delta * 4.0, 0.0, 1.0))
			0:
				if input_dir.z >= 0.0 or input_is_crouching:
					input_movement_state = 1
				else:
					camera.fov = lerp(camera.fov, 100.0, clamp(delta * 4.0, 0.0, 1.0))
	if fov_override_enabled:
		camera.fov = fov_override
		fov_override_enabled = false
	if Input.mouse_mode != final_mouse_mode:
		Input.mouse_mode = final_mouse_mode

	var input_dict = {}
	input_dict.input_mouse_motion = input_mouse_motion
	input_dict.input_dir = input_dir
	input_dict.input_movement_state = input_movement_state
	input_dict.input_camera_rotation = camera.global_transform.rotated_local(Vector3(0, 1, 0), PI).basis.get_euler()

	input_dict.input_is_crouching = input_is_crouching
	input_dict.input_swap_arm_priority = input_swap_arm_priority

	input_dict.input_holding_blindfire = input_holding_blindfire
	input_dict.input_holding_freelook = input_holding_freelook

	input_dict.input_holding_grab_item = input_holding_grab_item
	input_dict.input_holding_drop_item = input_holding_drop_item
	input_dict.input_holding_primary_item_action = input_holding_primary_item_action
	input_dict.input_holding_alt_primary_item_action = input_holding_alt_primary_item_action

	input_dict.input_holding_secondary_item_action = input_holding_secondary_item_action
	input_dict.input_holding_tertiary_item_action = input_holding_tertiary_item_action
	input_dict.input_holding_mount_item = input_holding_mount_item

	input_dict.input_holding_jump = input_holding_jump
	input_dict.input_holding_slide = input_holding_slide
	input_dict.input_holding_bash = input_holding_bash

	if active_avatar and active_avatar.has_method("update_inputs"):
		active_avatar.update_inputs(input_dict, delta)

	input_mouse_motion = Vector2.ZERO

	var offset: Vector3 = Vector3.ZERO
	match input_thirdperson_state:
		1: offset = Vector3(0.8, -0.4, 1.2)
		2: offset = Vector3(-0.8, -0.4, 1.2)
		3: offset = Vector3(0, 0.2, 1.2)

	if is_instance_valid(avatar) and avatar is Human:
		camera.global_position = lerp(camera.global_position, avatar.camera_target.global_position, clamp(delta * 64.0, 0.0, 1.0))
		camera.global_transform = camera.global_transform.translated_local(offset)
		var b1 = camera.global_transform.basis.orthonormalized()
		var b2 = avatar.camera_target.global_transform.rotated_local(Vector3(0, 1, 0), PI).basis.orthonormalized()
		camera.global_rotation = b1.slerp(b2, clamp(delta * 12.0, 0.0, 1.0)).get_euler()
	elif avatar:

		camera.global_position = avatar.camera_target.global_position
		camera.global_rotation = avatar.camera_target.global_rotation

	if input_queue_cooldown.is_stopped() and input_queue.size() > 0:
		input_queue[0].call()
		input_queue.remove_at(0)
		var label = $CanvasLayer/queue_vbox.get_child(0)
		$CanvasLayer/queue_vbox.remove_child(label)
		label.queue_free()

	$CanvasLayer/queue_duration_progressbar.value = input_queue_cooldown.time_left/input_queue_cooldown.wait_time

func add_input_to_queue(callable: Callable):
	input_queue.append(callable)
	var new_label: Label = Label.new()
	new_label.text = callable.get_method()
	$CanvasLayer/queue_vbox.add_child(new_label)

func start_input_queue_cooldown(duration: float = 0.0, restart: bool = false):
	await get_tree().process_frame
	if input_queue_cooldown.is_stopped() or restart:
		input_queue_cooldown.start(duration + 0.05)

func RPC_set_avatar(remote_id: int, new_avatar_path: String):
	if !Network.is_member_host(remote_id): return

	var new_avatar: Avatar = get_node_or_null(new_avatar_path)

	if is_instance_valid(avatar):
		if avatar is Human:
			avatar.player = null

	var old_avatar = avatar
	avatar = new_avatar

	if !new_avatar: return

	admin_menu_active = false
	start_input_queue_cooldown(1.0, true)

	if old_avatar:
		old_avatar.player = null
	new_avatar.player = self
	if new_avatar is Human:
		camera.set_cull_mask_value(4, false)
		comms_center.set_comms_device(Globals.main.speech_comms_device)
		new_avatar.displayname = Globals.get_displayname_by_id(id)
	elif new_avatar is SecurityCameraNavigator:
		camera.set_cull_mask_value(4, true)
		comms_center.set_comms_device(Globals.main.camera_comms_device)
		var level = Globals.get_level()
		new_avatar.switch_camera(level.security_cameras.get_child(0))
	elif new_avatar is LevelCamera:
		comms_center.set_comms_device(Globals.main.team_select_comms_device)
	elif new_avatar is Cinecam:
		camera.set_cull_mask_value(4, true)

	print("%s set new avatar as: %s" % [name, avatar])

func get_front_pos() -> Vector3:
	return camera.global_position - camera.global_transform.basis.z
