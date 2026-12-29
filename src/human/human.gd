extends Avatar
class_name Human

@export var fullsize_paperdoll: bool = false


const SUBSLOT = preload("res://interface/human/subslot.tscn")


@onready var bones: Node3D = $bones
@onready var joints: Node3D = $joints
@onready var demo_man: Node3D = $demo_man_v2
@onready var demo_skeleton: Skeleton3D = $demo_man_v2 / demo_man_rig_v2 / Skeleton3D
@onready var face_poser_skeleton: FacePoserSkeleton = $visual_layer_manager / RE_demo_man_v2 / demo_man_rig_v2 / Skeleton3D
@onready var rotation_core: Marker3D = $rotation_core
@onready var paperdoll_master: Node3D = $paperdoll_master
@onready var pivot: Marker3D = $pivot
@onready var eyespoint: Marker3D = $bones / head / eyespoint
@onready var head_center: Marker3D = $bones / head / head_center
@onready var neutral_look_point: Marker3D = $bones / head / neutral_look_point
@onready var user_interface: CanvasLayer = $human_user_interface
@onready var inventory: Inventory = $inventory
@onready var visual_layer_manager: CosmeticLayerManager = $visual_layer_manager
@onready var skeleton_manager: SkeletonManager = $visual_layer_manager / RE_demo_man_v2
@onready var displayname_label_core: Node3D = $bones / head / displayname_label_core
@onready var body_interaction_point: InteractionPoint = $bones / midsection / body_interaction_point
@onready var bash_timer: Timer = $bash_timer
@onready var bash_cooldown_timer: Timer = $bash_cooldown_timer
@onready var interaction_timer: Timer = $interaction_timer
@onready var swap_hands_timer: Timer = $swap_hands_timer
@onready var arrest_pin: PinJoint3D = $bones / hand_L / arrest_pin
@onready var human_push_area_top: Area3D = $bones / midsection / human_push_area_top
@onready var human_push_collision_shape_top: CollisionShape3D = $bones / midsection / human_push_area_top / CollisionShape3D
@onready var human_push_area_bot: Area3D = $bones / hips / human_push_area_bot
@onready var human_push_collision_shape_bot: CollisionShape3D = $bones / hips / human_push_area_bot / CollisionShape3D
@onready var kick_sfx: AudioStreamPlayer3D = $bones / hips / kick_sfx
@onready var undercover_icon: MeshInstance3D = $bones / head / undercover_icon

@onready var armL_manager: Arm = $armL_manager
@onready var armR_manager: Arm = $armR_manager
@onready var legL_manager: Leg = $legL_manager
@onready var legR_manager: Leg = $legR_manager

@onready var stow_point_L: Marker3D = $bones / hips / stow_point_L
@onready var stow_point_R: Marker3D = $bones / hips / stow_point_R

@onready var following_dynamic_label: DynamicLabel = $bones / head / following_dynamic_label


@onready var speech_audio_player: DynamicAudioPlayer = $bones / head / speech_audio_player
@onready var radio_speech_audio_player: DynamicAudioPlayer = $bones / head / radio_speech_audio_player
@onready var speech_bubble_point: Marker3D = $bones / head / speech_bubble_point
@onready var radio_point: Marker3D = $bones / shoulders / radio_point
@onready var radio_audio_players: Node3D = $bones / shoulders / radio_point / radio_audio_players
@onready var radio_audio_player: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_audio_player
@onready var radio_start_sfx: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_start_sfx
@onready var radio_stop_sfx: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_stop_sfx
@onready var radio_on_sfx: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_on_sfx
@onready var radio_off_sfx: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_off_sfx
@onready var radio_static_sfx: DynamicAudioPlayer = $bones / shoulders / radio_point / radio_static_sfx
@onready var pager_on_sfx: AudioStreamPlayer3D = $bones / shoulders / radio_point / pager_on_sfx
@onready var pager_off_sfx: AudioStreamPlayer3D = $bones / shoulders / radio_point / pager_off_sfx
@onready var pager_alert_sfx: AudioStreamPlayer3D = $bones / shoulders / radio_point / pager_alert_sfx
@onready var command_area: Area3D = $bones / head / command_area





@onready var hips: HumanBone = $bones / hips
@onready var tummy: HumanBone = $bones / tummy
@onready var midsection: HumanBone = $bones / midsection
@onready var shoulders: HumanBone = $bones / shoulders

@onready var upper_arm_L: HumanBone = $bones / upper_arm_L
@onready var upper_arm_R: HumanBone = $bones / upper_arm_R
@onready var forearm_L: HumanBone = $bones / forearm_L
@onready var forearm_R: HumanBone = $bones / forearm_R
@onready var thigh_L: HumanBone = $bones / thigh_L
@onready var thigh_R: HumanBone = $bones / thigh_R
@onready var shin_L: HumanBone = $bones / shin_L
@onready var shin_R: HumanBone = $bones / shin_R

var torso: Array = [hips, tummy, midsection, shoulders]
@onready var head: HumanBone = $bones / head

@onready var foot_L: HumanBone = $bones / foot_L
@onready var foot_R: HumanBone = $bones / foot_R

@onready var hand_L: HumanBone = $bones / hand_L
@onready var hand_R: HumanBone = $bones / hand_R


@onready var ground_shapecast: ShapeCast3D = $bones / hips / ground_shapecast
@onready var stability_shapecast: ShapeCast3D = $bones / hips / stability_shapecast
@onready var belly_shapecast: ShapeCast3D = $bones / midsection / belly_shapecast
@onready var back_shapecast: ShapeCast3D = $bones / midsection / back_shapecast
@onready var waist_shapecast: ShapeCast3D = $bones / hips / waist_shapecast
@onready var forward_shapecast: ShapeCast3D = $bones / hips / forward_shapecast


var angular_velocity: Vector3 = Vector3.ZERO
var total_mass: float = 0.0
var center_of_mass: Vector3 = Vector3.ZERO
var counterweight: Vector3 = Vector3.ZERO

const DEFAULT_BONE_POWER: float = 0.075
var bone_power: float = 0.075
var bone_dampening: float = 0.03

var grab_power: float = 60.0
var grab_damp: float = 2.0


enum SPEAKING_MODE{NORMAL, INJURED, MEGAPHONE, MEGAPHONE_LOWP, MEGAPHONE_HIGHP}
enum STATE{STANDING, CROUCHING, FALLING, CRAWLING, INCAPACITATED, GETTING_UP, BOUND}
var current_state: int = STATE.STANDING
var previous_state: int = STATE.INCAPACITATED
var changing_state: bool = false
signal state_changed(new_state: STATE)
var current_speaking_mode: SPEAKING_MODE = SPEAKING_MODE.NORMAL
var is_ragdoll: bool = true
var is_falling_ragdoll: bool = false
var is_stunned: bool = false
var is_moving: bool = false
var is_grounded: bool = false
var is_standing: bool = false
var is_flashlight_active: bool = false
var is_remote_comms_active: bool = false
var grabbed_object_L = null
var grabbed_object_R = null
var bashing_arm: Arm = null
var has_helmet: bool = false
var has_gasmask: bool = false
var frozen: bool = false
var forced_ragdoll: bool = false


@export var swing_curve: Curve
var speed: float = 1.0
var motion_time: float = 0.0
var jump_charge: float = 0.0
var jump_velocity: float = 28.0
var reversed_motion_time: float = 0.0
var motion_multiplier: float = 1.0
var bone_power_multiplier: float = 1.0
var lerp_bone_power_multiplier: float = 1.0
var init_torso_twist: float = 0.0
var max_freelook_degrees = 60.0

var arm_swing_multiplier = 0.5
var leg_swing_multiplier = 0.5
var foot_lift_multiplier = 0.5
var hand_lift_multiplier = 0.5

var torso_bend = 0.0
var base_torso_twist = 0.0
var torso_twist = 0.0
var head_tilt = 0.0

var stability: float = 0.0
var stability_offset: Vector3 = Vector3.ZERO
var stability_direction: float = 0.0
var forward_height_difference: float = 0.0
var forward_facing_offset: float = 0.0

var throwing_arm: Arm = null

var original_head_pose: Transform3D = Transform3D.IDENTITY

var freelook_dir: float = 0.0
var blindfire_dir: Vector2 = Vector2.ZERO
var screen_shake_offset: Vector3 = Vector3.ZERO
var screen_shake_tween: Tween = null


var alive: bool = true
var blood: float = 100.0
var mod_since_hit: float = INF
var consciousness: float = 1.0
var clamped_consciousness: float = 1.0
var resistance: float = 0.0
var flash: float = 0.0
var concussion: float = 0.0
var dizziness: float = 0.0
var poison: float = 0.0
var kick_fatigue: float = 0.0
var recent_hits: Array = []
var flinch_amount: float = 0.0
var recent_blood_loss: float = 0.0
var severed_groups: Dictionary = {"armR": false, "armL": false, "legR": false, "legL": false, "head": false}
var spawn_protection_duration: float = 3.0
var target_interation_point: InteractionPoint = null
var protected: bool = true
var is_bound: bool = false
var is_arrested: bool = false
var is_looted: bool = false
var is_counterfeit: bool = false
var is_vip: bool = false
var is_poisoned: bool = false
var can_arrest: bool = false
var can_loot: bool = false
var death_contributors: Array[int] = []


var input_mouse_motion: Vector2 = Vector2.ZERO
var input_dir: Vector3 = Vector3.ZERO
var lerp_input_dir: Vector3 = Vector3.ZERO
var input_movement_state: int = 0
var input_is_crouching: bool = false
var input_swap_arm_priority: bool = false

var input_holding_blindfire: bool = false
var input_holding_freelook: bool = false

var input_holding_grab_item = false
var input_holding_drop_item = false
var input_holding_primary_item_action = false
var input_holding_alt_primary_item_action = false
var input_holding_secondary_item_action = false
var input_holding_tertiary_item_action = false
var input_holding_mount_item = false

var input_holding_jump = false
var input_holding_slide = false
var input_holding_bash = false

var rotated_input_dir: Vector3 = Vector3.ZERO
var lerp_rotated_input_dir: Vector3 = Vector3.ZERO

var enable_brainless: bool = false

var grab_interaction_progress: float = 0.0
var grab_interaction_finished: bool = false


var is_hostage: bool = false
var is_restrained: bool = false
var is_foreign_national: bool = false
var is_military: bool = false
var imprinted_human: Human = null
var hostage_wallet: HostageWallet = null
var travel_points: Array[Vector3] = []


var id = 0
var authority: bool = false
var displayname: String = "Unknown"
var team: int = 0
var radio_point_target: Node3D = null
var voice_amp: float = 0.0
var is_in_cosmetic_selector: bool = false
var is_innocent: bool = true
var can_hear_self: bool = false
var free_mouse_override: bool = false

@export var pivot_position = Vector3.ZERO

signal changed_avatar()
signal item_picked_up(item: Item)
signal ragdoll_toggled(value: bool)

func _ready() -> void :
	authority = Network.is_authority(self)

	if is_in_cosmetic_selector:
		body_interaction_point.queue_free()

	Signalbuffer.human_spawned.connect(disable_collisions_with_other_human)


	$demo_man_v2 / demo_man_rig_v2 / Skeleton3D / armL_ik.start()
	$demo_man_v2 / demo_man_rig_v2 / Skeleton3D / armR_ik.start()
	$demo_man_v2 / demo_man_rig_v2 / Skeleton3D / legL_ik.start()
	$demo_man_v2 / demo_man_rig_v2 / Skeleton3D / legR_ik.start()

	original_head_pose = demo_skeleton.get_bone_global_pose(demo_skeleton.find_bone("head"))


	for bone: HumanBone in bones.get_children():
		bone.set_collision_mask_value(3, false)
		pivot.stare_cast.add_exception(bone)
	protected = true
	$spawn_protection_timer.start(spawn_protection_duration)

	RPC_toggle_ragdoll(0, false)

	await get_tree().process_frame

	toggle_hide_clientside(false)
	if id == Network.steam_id:
		toggle_hide_clientside(true)
		for node in Util.get_all_children(self):
			if node is InteractionPoint:
				node.enabled = false
	else:
		user_interface.process_mode = Node.PROCESS_MODE_DISABLED
		inventory.process_mode = Node.PROCESS_MODE_DISABLED
		pivot.process_mode = Node.PROCESS_MODE_DISABLED

	if !authority:
		for joint: Generic6DOFJoint3D in joints.get_children():
			joint.node_a = NodePath("")
			joint.node_b = NodePath("")
			joint.process_mode = Node.PROCESS_MODE_DISABLED
		legL_manager.process_mode = Node.PROCESS_MODE_DISABLED
		legR_manager.process_mode = Node.PROCESS_MODE_DISABLED
		for node: Node in Util.get_all_children(self):
			if node is RayCast3D or node is ShapeCast3D:
				node.process_mode = Node.PROCESS_MODE_DISABLED

	if team == 2:
		has_helmet = true

func toggle_hide_clientside(value: bool):
	print("hiding clientside %s for %s" % [value, Globals.get_displayname_by_id(id)])

	if authority:
		user_interface.visible = value
		user_interface.resistance_canvas.visible = value
		user_interface.dizziness_canvas.visible = value
		user_interface.status_canvas.visible = value
		user_interface.ui_canvas.visible = value
	else:
		user_interface.visible = false
		user_interface.resistance_canvas.visible = false
		user_interface.dizziness_canvas.visible = false
		user_interface.status_canvas.visible = false
		user_interface.ui_canvas.visible = false

func RPC_change_speaking_mode(remote_id: int, new_speaking_mode: SPEAKING_MODE):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	current_speaking_mode = new_speaking_mode
	match new_speaking_mode:
		SPEAKING_MODE.NORMAL:
			speech_audio_player.pitch_scale = 1.0
			speech_audio_player.area_mask = 1
			speech_audio_player.original_db = 0.0
			speech_audio_player.max_distance = 30.0
			speech_audio_player.bus = &"Master"
			can_hear_self = false
		SPEAKING_MODE.MEGAPHONE:
			speech_audio_player.pitch_scale = 1.0
			speech_audio_player.area_mask = 0
			speech_audio_player.original_db = 1.0
			speech_audio_player.max_distance = 60.0
			speech_audio_player.bus = &"Megaphone"
			can_hear_self = SaveSystem.settings_megaphonefeedback
		SPEAKING_MODE.MEGAPHONE_LOWP:
			speech_audio_player.pitch_scale = 0.75
			speech_audio_player.area_mask = 0
			speech_audio_player.original_db = 1.0
			speech_audio_player.max_distance = 60.0
			speech_audio_player.bus = &"Megaphone"
			can_hear_self = SaveSystem.settings_megaphonefeedback
		SPEAKING_MODE.MEGAPHONE_HIGHP:
			speech_audio_player.pitch_scale = 1.25
			speech_audio_player.area_mask = 0
			speech_audio_player.original_db = 1.0
			speech_audio_player.max_distance = 60.0
			speech_audio_player.bus = &"Megaphone"
			can_hear_self = SaveSystem.settings_megaphonefeedback
		SPEAKING_MODE.INJURED:
			speech_audio_player.pitch_scale = 1.0
			speech_audio_player.area_mask = 1
			speech_audio_player.original_db = 0.0
			speech_audio_player.max_distance = 8.0
			speech_audio_player.bus = &"Master"
			can_hear_self = false

	radio_speech_audio_player.pitch_scale = speech_audio_player.pitch_scale
	radio_speech_audio_player.area_mask = speech_audio_player.area_mask
	radio_speech_audio_player.original_db = speech_audio_player.original_db
	radio_speech_audio_player.max_distance = speech_audio_player.max_distance
	radio_speech_audio_player.bus = speech_audio_player.bus

func RPC_setup(remote_id: int, new_is_hostage: bool, new_is_bound: bool, new_can_loot: bool, new_can_arrest: bool, new_is_armored: bool):
	if !Network.is_member_trusted(remote_id): return
	if player != null: return
	is_hostage = new_is_hostage
	is_bound = new_is_bound
	can_loot = new_can_loot
	can_arrest = new_can_arrest

	if new_is_armored:
		for bone in [hips, tummy, midsection, shoulders]:
			bone.armor = 50.0
		head.armor = 1.0

	if is_hostage:
		head.sever_resistance = 9999999.0

func RPC_set_hostage_wallet(remote_id: int, new_hostage_wallet_path: String, new_is_foreign: bool, new_is_military: bool):
	is_military = new_is_military
	is_foreign_national = new_is_foreign
	hostage_wallet = get_node_or_null(new_hostage_wallet_path)
	print("NEW HOSTAGE WALLET: ", hostage_wallet)
	if hostage_wallet:
		hostage_wallet.hostage = self
		hostage_wallet.RPC_reattach(remote_id, stow_point_R.get_path(), self.get_path())

func RPC_set_undercover_icon(remote_id: int):
	if !Network.is_member_trusted(remote_id):
		return

	undercover_icon.visible = true

func RPC_set_vip(remote_id: int, rand_seed: int):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	if is_vip: return
	is_vip = true

	head.sever_resistance = 9999999.0
	visual_layer_manager.spawn_vip_cosmetic_layers(rand_seed)


func update_inputs(input_dict: Dictionary, delta: float):
	if is_stunned: return
	if !alive: return

	input_mouse_motion = input_dict.input_mouse_motion
	if frozen:
		input_dir = Vector3.ZERO
	else:
		input_dir = - input_dict.input_dir
	input_movement_state = input_dict.input_movement_state

	input_is_crouching = input_dict.input_is_crouching
	if input_is_crouching and forced_ragdoll:
		Network.send(0, self, "RPC_toggle_forced_ragdoll")
	input_swap_arm_priority = input_dict.input_swap_arm_priority

	input_holding_blindfire = input_dict.input_holding_blindfire
	if is_ragdoll:
		input_holding_blindfire = false
	input_holding_freelook = input_dict.input_holding_freelook

	input_holding_grab_item = input_dict.input_holding_grab_item
	input_holding_drop_item = input_dict.input_holding_drop_item
	input_holding_primary_item_action = input_dict.input_holding_primary_item_action
	input_holding_alt_primary_item_action = input_dict.input_holding_alt_primary_item_action

	input_holding_secondary_item_action = input_dict.input_holding_secondary_item_action
	input_holding_tertiary_item_action = input_dict.input_holding_tertiary_item_action
	input_holding_mount_item = input_dict.input_holding_mount_item

	input_holding_jump = input_dict.input_holding_jump
	input_holding_slide = input_dict.input_holding_slide
	input_holding_bash = input_dict.input_holding_bash


	if dizziness >= 0.5:
		if sin(Globals.time * dizziness) > 0.0:
			var dx = sin(randf_range(-3.0, 3.0) + Globals.time * 2.0) * (dizziness)
			var dz = sin(randf_range(-3.0, 3.0) + Globals.time * 2.0) * (dizziness)
			input_dir.x += dx
			input_dir.z += dz

	if input_dir != Vector3.ZERO or forward_facing_offset > 0.2:
		is_moving = true
	else:
		is_moving = false

	if !bash_timer.is_stopped():
		var progress = bash_timer.time_left / bash_timer.wait_time
		base_torso_twist = lerp(init_torso_twist, - init_torso_twist, progress)
	if input_holding_bash or !bash_cooldown_timer.is_stopped():
		base_torso_twist -= input_mouse_motion.x / 4.0
		base_torso_twist = clamp(base_torso_twist, -0.3, 0.3)
	elif current_state == STATE.FALLING:
		base_torso_twist -= input_mouse_motion.x / 360.0
		base_torso_twist = clamp(base_torso_twist, -0.4, 0.4)
	else:
		base_torso_twist = 0.0

	var camera_rotation_mult = Vector2(1, 1)

	if armR_manager.attached_item:
		if armR_manager.attached_item.zoom_point and input_movement_state == 2:
			camera_rotation_mult = Vector2(0.15, 0.15)
		if armR_manager.attached_item is Melee and input_holding_primary_item_action and !input_swap_arm_priority:
			camera_rotation_mult = Vector2(0.05, 0.05)
	if armL_manager.attached_item:
		if armL_manager.attached_item.zoom_point and input_movement_state == 2:
			camera_rotation_mult = Vector2(0.15, 0.15)
		if armL_manager.attached_item is Melee and input_holding_alt_primary_item_action and !input_swap_arm_priority:
			camera_rotation_mult = Vector2(0.05, 0.05)

	if !input_holding_freelook and !input_holding_blindfire:
		pivot.rotation.y -= camera_rotation_mult.x * (input_mouse_motion.x / 120.0)
	var camera_limit = deg_to_rad(75)
	var new_rotation_x = pivot.rotation.x + camera_rotation_mult.y * (input_mouse_motion.y / 120.0)
	if new_rotation_x > camera_limit:
		new_rotation_x = camera_limit
	if new_rotation_x < - camera_limit:
		new_rotation_x = - camera_limit

	if !input_holding_blindfire:
		pivot.rotation.x = new_rotation_x
	pivot.global_rotation.z = 0.0

	if is_standing:
		eyespoint.rotation.y -= camera_rotation_mult.x * (input_mouse_motion.x / 180.0)
		eyespoint.rotation.x += camera_rotation_mult.y * (input_mouse_motion.y / 180.0)

	if current_state == STATE.FALLING:
		pivot.global_rotation.y = eyespoint.global_rotation.y

	if (input_holding_primary_item_action and !armR_manager.attached_item)\
	or (input_holding_alt_primary_item_action and !armL_manager.attached_item) or input_is_crouching:
		torso_bend = (pivot.rotation.x / 2.1)
	else:
		torso_bend = (pivot.rotation.x / 4.0)

	if input_holding_blindfire:
		blindfire_dir -= input_mouse_motion / 180.0
		blindfire_dir.x = clamp(blindfire_dir.x, -1, 1)
		blindfire_dir.y = clamp(blindfire_dir.y, -1, 1)

	if is_ragdoll:
		reset_blindfire()

	if input_holding_freelook:
		freelook_dir -= input_mouse_motion.x / 180.0
		freelook_dir = clamp(freelook_dir, -1.0, 1.0)
		base_torso_twist += freelook_dir * 0.1
	else:
		freelook_dir = lerp(freelook_dir, 0.0, clamp(delta * 8.0, 0.0, 1.0))

func jump():
	if frozen: return
	if !$jump_timer.is_stopped(): return
	if !is_standing or !is_grounded or current_state != STATE.STANDING: return

	$jump_timer.start(0.4)
	ground_shapecast.enabled = false
	stability_shapecast.enabled = false

	var jump_speed_multiplier: float = Globals.get_jump_multiplier(id)
	var jump_linear_velocity = Vector3.ZERO
	jump_linear_velocity += lerp_input_dir.rotated(Vector3(0, 1, 0), rotation_core.global_rotation.y) * (jump_charge * jump_velocity / 2.0) * jump_speed_multiplier
	jump_linear_velocity += Vector3(0.0, jump_charge * jump_velocity * jump_speed_multiplier, 0.0)

	if thigh_L.disabled or shin_L.disabled or foot_L.disabled or \
	thigh_R.disabled or shin_R.disabled or foot_R.disabled:
		jump_linear_velocity *= 0.5

	hips.linear_velocity += jump_linear_velocity
	tummy.linear_velocity += jump_linear_velocity * 0.6
	midsection.linear_velocity += jump_linear_velocity * 0.4
	shoulders.linear_velocity += jump_linear_velocity * 0.2

	jump_charge = 0.0

func _on_jump_timer_timeout() -> void :
	ground_shapecast.enabled = true
	stability_shapecast.enabled = true

func start_bash_action():
	if bash_cooldown_timer.is_stopped():
		bashing_arm = armR_manager
		var d = "R"
		if base_torso_twist > 0.0:
			d = "L"
			bashing_arm = armL_manager

		armL_manager.bashing_arm_direction = d
		armR_manager.bashing_arm_direction = d



		var force = ((pivot.global_transform.basis.z + pivot.global_position) - bashing_arm.hand.global_position).normalized()

		bashing_arm.hand.apply_central_impulse( - force * 50)
		shoulders.apply_impulse(force * 100.0, shoulders.global_position - bashing_arm.ik_base.global_position)

		init_torso_twist = base_torso_twist
		bash_timer.start()
		bash_cooldown_timer.start()

		# Local-only damage area: spawning it through the object spawner from a non-host
		# made the 1.0.8 host count "no permission" suspicion for spawn, effect and removal.
		var damage_area: DamageArea = Globals.get_object("damage_area").instantiate()
		Globals.main.world.object_spawner.add_child(damage_area)
		damage_area.owner_player = player
		damage_area.owner_body = bashing_arm.hand
		damage_area.exempt_bodies = bones.get_children()
		damage_area.player_damage = 4.0
		damage_area.max_unique_targets = 2
		damage_area.initialize(0.4, 0.5)

func reset_blindfire():
	blindfire_dir = Vector2.ZERO





func _physics_process(delta: float) -> void :

	if !is_instance_valid(player):
		player = null

	var y_damp: float = 0.1

	camera_target.global_position = eyespoint.global_position + screen_shake_offset

	if is_ragdoll or is_stunned or !SaveSystem.settings_stablecamera or !alive:
		camera_target.global_rotation = eyespoint.global_rotation
	else:
		camera_target.global_rotation = pivot.global_rotation

	rotation_core.global_position = hips.global_position
	paperdoll_master.global_position = hips.global_position
	paperdoll_master.global_rotation = Vector3(0.0, hips.global_rotation.y, 0.0)


	var foot_midpoint = (foot_L.global_position + foot_R.global_position) / 2.0
	human_push_area_bot.look_at(foot_midpoint + Vector3(0.001, 0.001, 0.001), Vector3.UP)
	human_push_area_bot.rotate_object_local(Vector3(1, 0, 0), PI / 2.0)


	if authority or Network.is_host:
		push_other_areas(delta, human_push_area_top, human_push_collision_shape_top)
		push_other_areas(delta, human_push_area_bot, human_push_collision_shape_bot)

	if !alive: return


	if !authority: return

	Globals.mod_regenerate(self, delta)
	if consciousness < 0.33 or blood < 40.0:
		if current_speaking_mode == SPEAKING_MODE.NORMAL:
			Network.send(0, self, "RPC_change_speaking_mode", [SPEAKING_MODE.INJURED])
	else:
		if current_speaking_mode == SPEAKING_MODE.INJURED:
			Network.send(0, self, "RPC_change_speaking_mode", [SPEAKING_MODE.NORMAL])

	var eyespoint_lerp_speed = clamp(delta * 9.0, 0.0, 1.0)

	var eyespoint_override_position = Vector3.ZERO
	for arm_manager in [armL_manager, armR_manager]:
		if arm_manager.attached_item and arm_manager.attached_item.zoom_point and blindfire_dir.is_equal_approx(Vector2.ZERO):
			eyespoint_override_position = arm_manager.attached_item.zoom_point.global_position
	if input_movement_state == 2:
		if !eyespoint_override_position.is_equal_approx(Vector3.ZERO):
			eyespoint.global_position = lerp(eyespoint.global_position, eyespoint_override_position, eyespoint_lerp_speed)
		elif armR_manager.attached_item:
			eyespoint.position = lerp(eyespoint.position, Vector3( - armR_manager.attached_item.eye_offset, 0.07, 0.067), eyespoint_lerp_speed)
		else:
			eyespoint.position = lerp(eyespoint.position, Vector3(0.0, 0.07, 0.067), eyespoint_lerp_speed)
	else:
		eyespoint.position = lerp(eyespoint.position, Vector3(0.0, 0.07, 0.067), eyespoint_lerp_speed)


	eyespoint.rotation.z = lerp(eyespoint.rotation.z, - head_tilt, eyespoint_lerp_speed)

	pivot.global_position = eyespoint.global_position
	eyespoint.rotation.x = lerp_angle(eyespoint.rotation.x, 0.0, eyespoint_lerp_speed)
	eyespoint.rotation.y = lerp_angle(eyespoint.rotation.y, 0.0, eyespoint_lerp_speed)


	if radio_point_target:
		radio_point.global_transform = radio_point_target.global_transform
	if player and player.comms_center.current_comms_device is RadioCommsDevice:
		if player.comms_center.is_voiping or player.comms_center.is_typing:
			if armL_manager.queue_sequence_start():
				player.start_input_queue_cooldown(0.05, true)
				armL_manager.queue_action_match(radio_point, 0.05)

	if !armL_manager.attached_item and !armR_manager.attached_item and !blindfire_dir.is_equal_approx(Vector2.ZERO):
		reset_blindfire()

	if !player and enable_brainless:
		if stability <= 0.7:
			input_is_crouching = true
		else:
			input_is_crouching = false

	if player and is_bound:
		is_bound = false
	if !is_instance_valid(imprinted_human):
		imprinted_human = null
	if imprinted_human:
		if Globals.physics_frame % 60 == 0.0:
			var new_travel_point = imprinted_human.hips.global_position
			if travel_points.size() > 0:
				if travel_points[travel_points.size() - 1].distance_to(new_travel_point) < 0.5:
					pass
				else:
					travel_points.append(new_travel_point)
			else:
				travel_points.append(new_travel_point)

		if travel_points.size() > 0:
			var target_travel_point = travel_points[0]
			target_travel_point.y = hips.global_position.y
			var target_distance = hips.global_position.distance_to(target_travel_point)
			var imprinted_human_distance = hips.global_position.distance_to(imprinted_human.hips.global_position)

			if target_distance < 0.5:
				travel_points.remove_at(0)

			if imprinted_human_distance > 4.0:
				input_movement_state = 0
			else:
				input_movement_state = 1

			if imprinted_human_distance > 2.0:
				is_moving = true
				var vec = target_travel_point - hips.global_position
				pivot.global_rotation.x = 0.0
				pivot.global_rotation.y = lerp_angle(pivot.global_rotation.y, pivot.global_transform.looking_at(target_travel_point, Vector3.UP, true).basis.get_euler().y, clamp(delta * 4.0, 0.0, 1.0))

				torso_bend = 0.0
				input_dir = lerp(input_dir, vec.rotated(Vector3(0, 1, 0), - pivot.global_rotation.y).normalized(), clamp(delta * 8.0, 0.0, 1.0))
			else:
				is_moving = false
				pivot.global_rotation.x = 0.0
				input_dir = Vector3.ZERO
		else:
			if Globals.physics_frame % 240 == 0.0:
				var turn_tween = create_tween()
				turn_tween.tween_property(pivot, "global_rotation:y", pivot.global_rotation.y + randf_range( - PI / 4.0, PI / 4.0), randf_range(0.5, 1.0))

			input_dir = Vector3(0, 0, 0)
	elif enable_brainless:
		is_moving = false







	if !is_instance_valid(grabbed_object_L) and !is_same(grabbed_object_L, null):

		Network.send(0, self, "RPC_update_grabbed_object", [armL_manager.direction, ""])
		armL_manager.hand.get_node("hand_grab_pin").node_a = NodePath("")
		armL_manager.hand.get_node("hand_grab_pin").node_b = NodePath("")
		if armL_manager.hand.get_node("hand_cross_network_pin").node_a:
			Network.send(0, armL_manager.hand.get_node("hand_cross_network_pin"), "RPC_set_nodes", ["", ""])

	if !is_instance_valid(grabbed_object_R) and !is_same(grabbed_object_R, null):

		Network.send(0, self, "RPC_update_grabbed_object", [armR_manager.direction, ""])
		armR_manager.hand.get_node("hand_grab_pin").node_a = NodePath("")
		armR_manager.hand.get_node("hand_grab_pin").node_b = NodePath("")
		if armR_manager.hand.get_node("hand_cross_network_pin").node_a:
			Network.send(0, armR_manager.hand.get_node("hand_cross_network_pin"), "RPC_set_nodes", ["", ""])

	grab_process(armR_manager, input_holding_primary_item_action, delta)
	grab_process(armL_manager, input_holding_alt_primary_item_action, delta)

	if grabbed_object_L is not HumanBone and grabbed_object_R is not HumanBone:
		user_interface.grab_interaction_progressbar.visible = false
		grab_interaction_progress = 0.0
		grab_interaction_finished = false

	if target_interation_point:
		target_interation_point.progress_bar.value = - ((interaction_timer.time_left / interaction_timer.wait_time) - 1.0)


	if input_holding_bash: holding_bash()
	if input_holding_primary_item_action: holding_primary_item_action()
	if input_holding_alt_primary_item_action: holding_primary_item_action(true)
	if input_holding_secondary_item_action: holding_secondary_item_action()
	if input_holding_tertiary_item_action: holding_tertiary_item_action()
	if input_holding_mount_item: holding_mount_item()
	if input_holding_jump:
		jump_charge = move_toward(jump_charge, 1.0, delta * 2.5)
	else:
		jump_charge = 0.0



	ground_shapecast.global_rotation = Vector3.ZERO
	is_grounded = ground_shapecast.is_colliding() or belly_shapecast.is_colliding()

	is_standing = stability_shapecast.is_colliding()


	if severed_groups["legR"] and severed_groups["legL"]:
		foot_midpoint = hips.global_position
	elif severed_groups["legL"]:
		foot_midpoint = foot_R.global_position
	elif severed_groups["legR"]:
		foot_midpoint = foot_L.global_position
	stability = Vector3(foot_midpoint.x, 0.0, foot_midpoint.z).distance_to(Vector3(center_of_mass.x, 0.0, center_of_mass.z))
	stability = clamp(abs(stability - 1.0), 0.0, 1.0)

	stability_offset = Vector3.ZERO
	if ground_shapecast.is_colliding():
		var pos1 = ground_shapecast.get_collision_point(0)
		var pos2 = stability_shapecast.global_transform.translated_local(stability_shapecast.target_position).origin
		if is_standing:
			pos2 = stability_shapecast.get_collision_point(0)
		stability_offset = pos1 - pos2

		if ground_shapecast.get_collider(0) is TankTrainBody and is_standing and !is_ragdoll:
			var m: float = 9.0
			if lerp_input_dir.length() > 0.1:
				m = lerp_input_dir.length() * 3.5
			for bone: HumanBone in bones.get_children():
				bone.linear_velocity += ground_shapecast.get_collider(0).linear_velocity * delta * m


	stability_direction = hips.global_transform.basis.z.dot(stability_offset)

	forward_facing_offset = abs(angle_difference(rotation_core.global_rotation.y, hips.global_rotation.y))


	var weighted_position = Vector3.ZERO
	total_mass = 0.0
	for bone in bones.get_children():
		if !bone.severed:
			weighted_position += bone.mass * bone.get_node("CollisionShape3D").global_position
			total_mass += bone.mass

	center_of_mass = weighted_position / total_mass
	counterweight = hips.get_node("CollisionShape3D").global_position + (hips.get_node("CollisionShape3D").global_position - center_of_mass) + Vector3(0.0, 0.15, 0.0)





	var forward_height_difference_target: float = 0.0
	waist_shapecast.target_position = lerp_input_dir * 0.5
	forward_shapecast.global_rotation = Vector3.ZERO
	forward_shapecast.global_position = waist_shapecast.global_transform.translated_local(waist_shapecast.target_position * waist_shapecast.get_closest_collision_safe_fraction()).origin


	if waist_shapecast.is_colliding():
		forward_height_difference_target = 0.0
	elif forward_shapecast.is_colliding() and ground_shapecast.is_colliding():
		forward_height_difference_target = (forward_shapecast.get_collision_point(0).y - ground_shapecast.get_collision_point(0).y)

	if forward_height_difference_target < 0.0:
		ground_shapecast.target_position.y = -1.5 + forward_height_difference_target
		forward_shapecast.target_position.y = ground_shapecast.target_position.y
	else:
		ground_shapecast.target_position.y = -1.2
		forward_shapecast.target_position.y = ground_shapecast.target_position.y


	var abs_min: float = 0.1
	if !is_zero_approx(forward_height_difference_target) and abs(forward_height_difference_target) < abs_min:
		if forward_height_difference_target < 0.0:
			forward_height_difference_target = - abs_min
		elif forward_height_difference_target > 0.0:
			forward_height_difference_target = abs_min
	forward_height_difference = lerp(forward_height_difference, forward_height_difference_target, delta * 4.0)


	lerp_input_dir = lerp(lerp_input_dir, input_dir, clamp(delta * 4.0, 0.0, 1.0))
	rotated_input_dir = input_dir.rotated(Vector3(0, 1, 0), rotation_core.global_rotation.y).normalized()
	lerp_rotated_input_dir = lerp(lerp_rotated_input_dir, rotated_input_dir, clamp(delta * 4.0, 0.0, 1.0))


	if !is_moving and lerp_input_dir.length() > 0.05:
		is_moving = true

	head_tilt = 0.0
	var mod_speed_multiplier: float = Globals.get_move_speed_multiplier(id)
	var adj_input_movement_state = input_movement_state
	if inventory.over_encumbered and adj_input_movement_state < 1:
		adj_input_movement_state = 1
	if thigh_L.disabled or shin_L.disabled or foot_L.disabled or \
	thigh_R.disabled or shin_R.disabled or foot_R.disabled:
		adj_input_movement_state = 1
	match adj_input_movement_state:
		0:
			speed = lerp(speed, (1.95 - forward_facing_offset) * mod_speed_multiplier, clamp(delta * 3.0, 0.0, 1.0))
			arm_swing_multiplier = clamp(0.6, 0.1, 1.0) * clamped_consciousness
			leg_swing_multiplier = clamp(0.45, 0.1, 1.0) * clamped_consciousness
			foot_lift_multiplier = clamp(0.6, 0.1, 1.0)
			hand_lift_multiplier = 0.35
		1:
			speed = lerp(speed, (1.2 - forward_facing_offset) * mod_speed_multiplier, clamp(delta * 3.0, 0.0, 1.0))
			arm_swing_multiplier = clamp(0.25, 0.1, 1.0) * clamped_consciousness
			leg_swing_multiplier = clamp(0.25, 0.1, 1.0) * clamped_consciousness
			foot_lift_multiplier = clamp(0.25, 0.1, 1.0)
			hand_lift_multiplier = 0.5
		2:
			speed = lerp(speed, 0.9 * mod_speed_multiplier, clamp(delta * 3.0, 0.0, 1.0))
			arm_swing_multiplier = 0.2 * clamped_consciousness
			leg_swing_multiplier = 0.2 * clamped_consciousness
			foot_lift_multiplier = 0.25
			hand_lift_multiplier = 0.5
			if armR_manager.attached_item is Weapon:
				head_tilt += armR_manager.attached_item.aiming_head_tilt
			if armL_manager.attached_item is Weapon:
				head_tilt -= armL_manager.attached_item.aiming_head_tilt
	if abs(forward_height_difference) > 0.2:
		speed = clamp(speed, 0.0, (1.6 - abs(forward_facing_offset)) * mod_speed_multiplier)
		leg_swing_multiplier = clamp(leg_swing_multiplier, 0.0, 0.2)
		foot_lift_multiplier = clamp(foot_lift_multiplier, 0.4, 1.0)
	if is_vip:
		speed = clamp(speed, 0.0, (1.4 - abs(forward_facing_offset)) * mod_speed_multiplier)
	if legL_manager.kick_progress > 0.2 or legR_manager.kick_progress > 0.2:
		speed = clamp(speed, 0.0, 0.5)
		leg_swing_multiplier = 0.0
		foot_lift_multiplier = 0.0



	var crippled = severed_groups["legR"] or severed_groups["legL"]

	var stability_threshold = 0.6
	if dizziness > 0.6:
		stability_threshold = 0.82
	if !is_grounded or input_holding_slide:
		change_state(STATE.FALLING)
	elif is_grounded and input_is_crouching and stability <= stability_threshold and $getting_up_disabled_timer.is_stopped() and current_state != STATE.CROUCHING and !crippled:
		if is_bound:
			change_state(STATE.BOUND)
		else:
			change_state(STATE.GETTING_UP)
	elif is_grounded and input_is_crouching and is_standing and !crippled:
		if is_bound:
			change_state(STATE.BOUND)
		else:
			change_state(STATE.CROUCHING)
	elif is_grounded and stability >= stability_threshold and is_standing and !crippled and !is_ragdoll:
		if is_bound:
			change_state(STATE.BOUND)
		else:
			change_state(STATE.STANDING)
	elif stability <= 0.5 and is_grounded and $getting_up_disabled_timer.is_stopped():
		change_state(STATE.CRAWLING)
	elif !is_standing or stability <= 0.5:
		change_state(STATE.FALLING)
	elif forced_ragdoll:
		change_state(STATE.CRAWLING)




	if crippled:
		if current_state == STATE.STANDING:
			change_state(STATE.FALLING)



	if !is_stunned:
		match current_state:
			STATE.BOUND:
				bound_process(delta)
			STATE.STANDING:
				is_falling_ragdoll = false
				lerp_bone_power_multiplier = 1.0
				motion_multiplier = 1.0
				if !is_restrained and consciousness > 0.0:
					stability_process(delta)
				motion_process(delta)
			STATE.CROUCHING:
				is_falling_ragdoll = false
				lerp_bone_power_multiplier = 1.0
				motion_multiplier = 0.7
				if !is_restrained and consciousness > 0.0:
					crouching_process(delta)
				motion_process(delta)
			STATE.GETTING_UP:
				is_falling_ragdoll = false
				lerp_bone_power_multiplier = 0.5
				motion_multiplier = 0.5
				if !is_restrained and consciousness > 0.0:
					getting_up_process(delta)
			STATE.FALLING:
				if !is_grounded:
					$getting_up_disabled_timer.start(1.5)
					if $falling_ragdoll_timer.is_stopped() and !is_falling_ragdoll:
						$falling_ragdoll_timer.start(0.5)
				lerp_bone_power_multiplier = 0.5
				falling_process(delta)
			STATE.CRAWLING:
				if !is_restrained:
					crawling_process(delta)

		if current_state == STATE.CRAWLING or is_falling_ragdoll:
			if !is_ragdoll:
				Network.send(0, self, "RPC_toggle_ragdoll", [true])
		elif consciousness > 0.15:
			if is_ragdoll:
				Network.send(0, self, "RPC_toggle_ragdoll", [false])


	if lerp_bone_power_multiplier > 0.5:
		lerp_bone_power_multiplier -= dizziness / 5.0
		lerp_bone_power_multiplier = clamp(lerp_bone_power_multiplier, 0.5, 1.0)

	bone_power_multiplier = lerp(bone_power_multiplier, lerp_bone_power_multiplier, clamp(delta, 0.0, 1.0))

	$bones / head / state_label.text = str(STATE.keys()[current_state], " ", is_ragdoll)
	$bones / head / stability_label.text = str(snappedf(stability, 0.01))



	rotation_core.global_rotation.y = pivot.global_rotation.y
	demo_man.global_transform = hips.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(-15))


	if is_ragdoll: return

	var total_ang_vel = Vector3.ZERO
	var angular_keep = 0.5
	var angular_damp = 5.0
	for bone: HumanBone in bones.get_children():
		if !bone.severed:
			total_ang_vel += bone.angular_velocity * bone.mass / 9.5

	var measured_ang_vel = total_ang_vel / total_mass
	angular_velocity = measured_ang_vel.lerp(angular_velocity, angular_keep)
	angular_velocity = angular_velocity.lerp(Vector3.ZERO, clamp(angular_damp * delta, 0.0, 1.0))


	for bone: HumanBone in bones.get_children():
		var clamped_health = clamp(bone.total_health, 0.333, 1.0)
		if !bone.disabled:
			if current_state == STATE.FALLING and bone != hips and grabbed_object_L is not StaticBody3D and grabbed_object_R is not StaticBody3D and !is_restrained:
				bone.angular_velocity += angular_velocity * clamped_health * clamped_consciousness * bone_power_multiplier / 6.0
			elif bone != hips:
				bone.angular_velocity = angular_velocity * clamped_health * clamped_consciousness * bone_power_multiplier

	for bone: HumanBone in bones.get_children():
		var clamped_health = clamp(bone.total_health, 0.333, 1.0)
		if bone != hips and !bone.disabled:
			if current_state == STATE.FALLING:
				animate_bone_by_joint_motor(bone, delta, bone_power * bone_power_multiplier * clamped_health * clamped_consciousness * 0.5, bone_dampening * bone_power_multiplier)
			else:
				animate_bone_by_joint_motor(bone, delta, bone_power * bone_power_multiplier * clamped_health * clamped_consciousness * 1.8, bone_dampening * bone_power_multiplier)

	var head_idx = demo_skeleton.find_bone("head")
	demo_skeleton.set_bone_global_pose(head_idx, original_head_pose)
	original_head_pose = demo_skeleton.get_bone_global_pose(head_idx)
	var head_x_rotation = pivot.rotation.x + 0.18
	var head_pose: Transform3D = original_head_pose.rotated_local(Vector3(1, 0, 0), head_x_rotation)
	head_pose = head_pose.rotated_local(Vector3(0, 0, 1), head_tilt)
	head_pose = head_pose.rotated_local(Vector3(0, 1, 0), deg_to_rad(freelook_dir * max_freelook_degrees))
	demo_skeleton.set_bone_global_pose(head_idx, head_pose)

	var swing_mult = 0.1
	if armL_manager.attached_item or armR_manager.attached_item:
		swing_mult = 0.02
	torso_twist = base_torso_twist + ( - (armL_manager.twist + armR_manager.twist) / 6.0 - swing_curve.sample(motion_time) * lerp_input_dir.z * - swing_mult * speed)
	flinch_amount = lerp(flinch_amount, 0.0, clamp(delta * consciousness * 4.0, 0.0, 1.0))
	for body_part_name in ["shoulders", "midsection", "tummy"]:
		var body_part_idx = demo_skeleton.find_bone(body_part_name)
		var blank_transform = Transform3D()
		var torso_x_rotation = 0.0
		if is_instance_valid(armR_manager.attached_item) and armR_manager.attached_item is Melee:
			var weapon: Melee = armR_manager.attached_item
			torso_x_rotation = - weapon.held_direction.y * 0.28
		if is_instance_valid(armL_manager.attached_item) and armL_manager.attached_item is Melee:
			var weapon: Melee = armL_manager.attached_item
			torso_x_rotation = - weapon.held_direction.y * 0.28
		blank_transform = blank_transform.rotated_local(Vector3(1, 0, 0), torso_bend + torso_x_rotation)
		blank_transform = blank_transform.rotated_local(Vector3(0, 1, 0), torso_twist + flinch_amount)
		var q: Quaternion = Quaternion.from_euler(blank_transform.basis.get_euler())

		demo_skeleton.set_bone_pose_rotation(body_part_idx, q)

























func RPC_update_grabbed_object(remote_id: int, direction: String, object_path: String):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	var old_object = get("grabbed_object_" + direction)
	var object = get_node_or_null(object_path)
	if !object:
		object = null

	set("grabbed_object_" + direction, object)
	if object:
		$bones / shoulders / grab_sfx.play()
		if object is PhysicsObject and object.id != "door_body":
			object.update_rate = 0.05
	else:
		$bones / shoulders / drop_sfx.play()
		if is_instance_valid(old_object) and old_object is PhysicsObject and old_object.id != "door_body":
			old_object.update_rate = 0.1

func register_command(follow: bool):
	if follow:
		for body in command_area.get_overlapping_bodies():
			if body is HumanBone:
				if body.human.is_hostage and body.human.alive:
					Network.send(0, body.human, "RPC_change_hostage_state", [self.get_path(), randi()])
					break
	else:
		for body in command_area.get_overlapping_bodies():
			if body is HumanBone:
				if body.human.is_hostage and body.human.alive:
					Network.send(0, body.human, "RPC_change_hostage_state", ["", randi()])
					break

func RPC_change_hostage_state(remote_id: int, new_imprinted_human_path: String, rand_seed: int):
	if !is_hostage: return

	var old_imprinted_human = imprinted_human
	var new_imprinted_human: Human = get_node_or_null(new_imprinted_human_path)
	var rand = RandomNumberGenerator.new()
	rand.seed = rand_seed

	if new_imprinted_human:
		is_bound = false
		travel_points.clear()
		imprinted_human = new_imprinted_human

		following_dynamic_label.RPC_disable(remote_id)
		if Network.steam_id == remote_id:
			following_dynamic_label.RPC_enable(remote_id)


		var local_human: Human = Globals.get_human_by_id(Network.steam_id)
		var level: Level = Globals.get_level()
		if local_human and local_human.team == 2 and new_imprinted_human.team == 2:
			level.hostage_depot.dynamic_label.RPC_enable(remote_id)


		var barks: Array = [
			"I'm coming!", 
			"OK!", 
			"Okay!", 
			"I'll follow you!", 
			"I understand.", 
			"Yes!"
		]
		Globals.spawn_speech_bubble(speech_bubble_point, barks[rand.randi_range(0, barks.size() - 1)], 2)


		if Network.is_host and imprinted_human.team == 2:
			level.gamemode.newspaper_manager.take_photo(imprinted_human.head, head, NewspaperManager.PHOTOTYPE.HOSTAGE_TAKE)

	elif !new_imprinted_human and old_imprinted_human:
		imprinted_human = null
		is_moving = false
		pivot.global_rotation.x = 0.0
		input_dir = Vector3.ZERO

		following_dynamic_label.RPC_disable(remote_id)


		var local_human: Human = Globals.get_human_by_id(Network.steam_id)
		if local_human:
			var level: Level = Globals.get_level()
			if level.hostage_depot:
				level.hostage_depot.dynamic_label.RPC_disable(remote_id)


		var barks: Array = [
			"OK!", 
			"Okay!", 
			"Yes!", 
			"Please don't hurt me.", 
			"Got it!", 
			"What?", 
		]
		Globals.spawn_speech_bubble(speech_bubble_point, barks[rand.randi_range(0, barks.size() - 1)], 2)

func bound_process(delta):
	var bend_mult = cos(Globals.physics_time * 5.0)
	var bend_amount = (sin(Globals.physics_time) * 0.05) + 0.2 - (recent_blood_loss / 10.0 * bend_mult)
	bend_amount = clamp(bend_amount, -0.6, 0.6)
	torso_bend = bend_amount

	Physics.align_rotation(hips, rotation_core.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(5)), 40.0 * consciousness)

	var mult = 40.0
	var adj_vec = lerp_rotated_input_dir
	adj_vec += Vector3(0.0, 0.06, 0.0)
	hips.linear_velocity += adj_vec * delta * speed * mult * 0.6 * consciousness * stability
	tummy.linear_velocity += adj_vec * delta * speed * mult * 0.4 * consciousness * stability
	midsection.linear_velocity += adj_vec * delta * speed * mult * 0.2 * consciousness * stability
	shoulders.linear_velocity += adj_vec * delta * speed * mult * 0.1 * consciousness * stability

func stability_process(delta):

	rotation_core.rotation.x = 0.0
	rotation_core.rotation.z = 0.0

	var lean = 6.0 - 8.0 * torso_bend
	if input_dir.z > 0.0 and input_movement_state == 0:
		lean = 7.0 - 12.0 * torso_bend

	Physics.align_rotation(hips, rotation_core.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(lean)), 400.0 * clamped_consciousness)
	Physics.align_position(hips, counterweight, 3.0 * clamped_consciousness, 0.4)

	if ground_shapecast.is_colliding():
		Physics.limited_align_position(hips, ground_shapecast.get_collision_point(0) + Vector3(0.0, 0.91 + forward_height_difference * 0.8, 0.0), 8.0 * clamped_consciousness, 0.8, Vector3(0, 1, 0))

	if stability_offset.length() > 0.1:
		var vel = stability_offset * delta * stability_offset.length() * clamped_consciousness * 10.0
		hips.linear_velocity -= vel
		shoulders.linear_velocity -= vel


	var standing_still: bool = false
	if lerp_input_dir.length() < 0.1 and is_standing and ground_shapecast.is_colliding():
		standing_still = true
		Physics.align_position(hips, ground_shapecast.get_collision_point(0) + Vector3(0.0, 0.95, 0.0), 12.0 * clamped_consciousness, 0.8)

	var mult = 40.0
	if forward_height_difference < 0.0:
		forward_height_difference *= 0.5
	if thigh_L.disabled or shin_L.disabled or foot_L.disabled or \
	thigh_R.disabled or shin_R.disabled or foot_R.disabled:
		mult = 15.0
	var adj_vec = lerp_rotated_input_dir
	if !waist_shapecast.is_colliding() and !standing_still:
		adj_vec += Vector3(0.0, (1.8 * forward_height_difference), 0.0)
	hips.linear_velocity += adj_vec * delta * speed * mult * 0.6 * clamped_consciousness * stability
	tummy.linear_velocity += adj_vec * delta * speed * mult * 0.4 * clamped_consciousness * stability
	midsection.linear_velocity += adj_vec * delta * speed * mult * 0.2 * clamped_consciousness * stability
	shoulders.linear_velocity += adj_vec * delta * speed * mult * 0.1 * clamped_consciousness * stability

func crouching_process(delta):

	rotation_core.rotation.x = 0.0
	rotation_core.rotation.z = 0.0

	var lean = 8.0 + 12.0 * torso_bend
	Physics.align_rotation(hips, rotation_core.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(lean)), 200.0 * clamped_consciousness)
	Physics.align_rotation(shoulders, rotation_core.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(lean)), 140.0 * clamped_consciousness)
	Physics.align_position(hips, counterweight, 3.0 * clamped_consciousness, 0.4)

	if ground_shapecast.is_colliding():
		Physics.limited_align_position(hips, ground_shapecast.get_collision_point(0) + Vector3(0.0, 0.68, 0.0), 9.0 * clamped_consciousness, 0.8, Vector3(0, 1, 0))

	if stability_offset.length() > 0.1:
		hips.linear_velocity -= stability_offset * delta * stability_offset.length() * clamped_consciousness * 20.0


	if lerp_input_dir.length() < 0.1 and is_standing and ground_shapecast.is_colliding():
		Physics.align_position(hips, ground_shapecast.get_collision_point(0) + Vector3(0.0, 0.7, 0.0), 9.0 * clamped_consciousness, 0.8)

	var mult = 20.0
	if forward_height_difference < 0.0:
		forward_height_difference *= 0.5
	if thigh_L.disabled or shin_L.disabled or foot_L.disabled or \
	thigh_R.disabled or shin_R.disabled or foot_R.disabled:
		mult = 10.0
	var adj_vec = lerp_rotated_input_dir
	if !waist_shapecast.is_colliding():
		adj_vec += Vector3(0.0, (1.6 * forward_height_difference) + 0.03, 0.0)
	hips.linear_velocity += adj_vec * delta * speed * mult * 0.6 * clamped_consciousness * stability
	tummy.linear_velocity += adj_vec * delta * speed * mult * 0.4 * clamped_consciousness * stability
	midsection.linear_velocity += adj_vec * delta * speed * mult * 0.2 * clamped_consciousness * stability
	shoulders.linear_velocity += adj_vec * delta * speed * mult * 0.1 * clamped_consciousness * stability

func getting_up_process(delta):
	rotation_core.rotation.x = 0.0
	rotation_core.rotation.z = 0.0

	Physics.align_rotation(hips, rotation_core.global_transform.rotated_local(Vector3(1, 0, 0), deg_to_rad(15)), 620.0 * clamped_consciousness)
	Physics.align_position(hips, center_of_mass, 2.5 * clamped_consciousness, 0.4)

	if ground_shapecast.is_colliding():
		Physics.limited_align_position(hips, ground_shapecast.get_collision_point(0) + Vector3(0.0, 0.6, 0.0), 4.0 * clamped_consciousness, 0.3, Vector3(0, 1, 0))

	var hip_velocity = Vector3.ZERO
	hip_velocity.y += 0.4
	hip_velocity = hip_velocity.rotated(Vector3(0, 1, 0), rotation_core.global_rotation.y)
	hips.linear_velocity += hip_velocity * clamped_consciousness
	shoulders.linear_velocity += hip_velocity * 2.0 * clamped_consciousness

func falling_process(delta):
	rotation_core.global_rotation = hips.global_rotation

	var force = lerp_rotated_input_dir * 10.0
	if grabbed_object_L is StaticBody3D and grabbed_object_R is StaticBody3D and input_dir.z > 0.0:
		force += Vector3(0.0, 1.0, 0.0) * 200.0


	for bone: HumanBone in [hips, tummy, midsection, shoulders, head]:
		bone.apply_central_force(force)

func crawling_process(delta):
	rotation_core.global_rotation.x = pivot.global_rotation.x
	rotation_core.global_rotation.z = 0

	if consciousness >= 0.1:
		Physics.align_rotation(shoulders, rotation_core.global_transform, 20 * consciousness)
		Physics.align_rotation(head, rotation_core.global_transform, 20 * consciousness)

	var midpoint: Vector3 = Vector3.ZERO
	var strength: float = 0.0
	if grabbed_object_L and grabbed_object_R:
		strength = 1.0
		midpoint = (hand_L.global_position + hand_R.global_position) / 2.0
	elif grabbed_object_L:
		strength = 0.5
		midpoint = hand_L.global_position
	elif grabbed_object_R:
		strength = 0.5
		midpoint = hand_R.global_position

	if strength > 0.0:
		var diff = (midpoint + Vector3(0.0, 0.3, 0.0)) - shoulders.global_position
		shoulders.apply_central_force(diff * 1300.0 * strength)


func motion_process(delta):
	if is_moving or forward_facing_offset > 0.2 or (is_grounded and hips.linear_velocity.length() > 1.0):
		motion_time += delta * speed * clamped_consciousness * motion_multiplier
		if motion_time >= 1.0:
			motion_time -= 1.0
		reversed_motion_time = abs(motion_time - 1.0)


func push_other_areas(delta: float, collision_area: Area3D, collision_shape: CollisionShape3D):
	var max_effective_distance = 0.5

	var shape: CapsuleShape3D = collision_shape.shape

	var radius = shape.radius
	var height = shape.height
	var capsule_transform = collision_shape.global_transform
	var inverse_transform = capsule_transform.inverse()
	var half_height = height / 2.0

	for node in collision_area.get_overlapping_areas() + collision_area.get_overlapping_bodies():
		if !is_instance_valid(node): continue
		if node is Item: continue

		var body_push_authority: bool = false

		if node is Area3D:
			if node == human_push_area_top or node == human_push_area_bot: continue
		elif node is RigidBody3D:
			if node == armL_manager.attached_item or node == armR_manager.attached_item: continue
			if node == grabbed_object_L or node == grabbed_object_R: continue
			body_push_authority = Network.is_authority(node)
		else:
			continue

		var repulsion_strength = 12.0
		var other_pos = node.global_position

		var local_point = inverse_transform * other_pos

		var clamped_y = clamp(local_point.y, - half_height, half_height)
		var closest_axis_point: = Vector3(0, clamped_y, 0)

		var offset = local_point - closest_axis_point
		var distance = offset.length()

		if distance > radius + max_effective_distance: continue
		if distance == 0: continue

		var local_push_dir = offset.normalized()
		var world_push_dir = capsule_transform.basis * local_push_dir

		var falloff = 1.0 - clamp((distance - radius) / max_effective_distance, 0.0, 1.0)
		var force = world_push_dir * repulsion_strength * falloff

		if (node is PhysicsObject and node.pushable) or node is Area3D:
			for bone: HumanBone in bones.get_children():
				if bone.severed: continue

				var mult: float = 2.0
				if is_ragdoll:
					mult = 0.7
				bone.apply_central_impulse( - force * bone.mass * mult * delta)


		if body_push_authority:
			node.apply_central_impulse((force + Vector3(0.0, 1.2, 0.0)) * node.mass * 4.0 * delta)

func animate_bone_by_joint_motor(bone: HumanBone, delta, stiffness, damping) -> void :
	var joint = bone.joint
	if joint.node_a.is_empty() and joint.node_b.is_empty(): return




	var joint_parent_bone = bone.parent_bone
	var joint_parent_quat = joint_parent_bone.global_basis.get_rotation_quaternion()
	var bone_current_global_quat = bone.global_basis.get_rotation_quaternion()
	var bone_current_local_quat = joint_parent_quat.inverse() * bone_current_global_quat

	var bone_target_local_quat: Quaternion
	var true_transform: Transform3D = bone.true_transform

	if bone.is_foot:
		var foot_basis: Basis = true_transform.basis
		foot_basis.x = - foot_basis.x
		foot_basis.z = - foot_basis.z
		bone_target_local_quat = foot_basis.get_rotation_quaternion()
	else:
		if poison > 0.5:
			var r: float = clamp(poison - 0.5, 0.0, 1.0)
			var trans = true_transform
			trans = trans.rotated_local(Vector3(1, 0, 0), randf_range( - r, r))
			trans = trans.rotated_local(Vector3(0, 1, 0), randf_range( - r, r))
			trans = trans.rotated_local(Vector3(0, 0, 1), randf_range( - r, r))
			bone_target_local_quat = trans.basis.get_rotation_quaternion()
		else:
			bone_target_local_quat = true_transform.basis.get_rotation_quaternion()




	var diff = bone_target_local_quat.inverse() * bone_current_local_quat
	var axis = diff.get_axis()
	var angle = diff.get_angle()

	if angle > PI:
		angle = TAU - angle
		axis = - axis

	var target_vel: Vector3 = Vector3.ZERO

	if axis.is_finite() and angle > 0.001:
		target_vel = axis.normalized() * (angle / delta)
		var current_vel = bone_current_global_quat.inverse() * bone.angular_velocity
		target_vel = Physics.hookes_law(target_vel, current_vel, stiffness, damping)

	joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, target_vel.x)
	joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, target_vel.y)
	joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, target_vel.z)

func _on_ik_modification_processed() -> void :
	if !authority: return
	if !demo_skeleton: return
	if is_stunned: return
	for bone in bones.get_children():
		bone.true_transform = demo_skeleton.get_bone_pose(bone.index)



func change_state(new_state: STATE):
	if changing_state: return
	if new_state == current_state: return

	changing_state = true
	var callback = func():
		changing_state = false
		previous_state = current_state
		current_state = new_state
		state_changed.emit(new_state)
	var state_tween = create_tween()
	match new_state:
		STATE.BOUND:
			state_tween.tween_callback(callback)
		STATE.STANDING:
			state_tween.tween_callback(callback)
		STATE.CROUCHING:
			state_tween.tween_callback(callback)
		STATE.GETTING_UP:
			state_tween.tween_callback(callback)
		STATE.FALLING:
			state_tween.tween_callback(callback).set_delay(0.2)
		STATE.CRAWLING:
			state_tween.tween_callback(callback)
		STATE.INCAPACITATED:
			state_tween.tween_callback(callback)

func _on_state_changed(new_state: Human.STATE) -> void :
	if !player: return
	match new_state:
		STATE.STANDING:
			if previous_state != STATE.CROUCHING:
				player.set_human_stability(true, pivot.global_rotation.y)
		STATE.CROUCHING:
			if previous_state != STATE.STANDING:
				player.set_human_stability(true, pivot.global_rotation.y)
		STATE.FALLING:
			player.set_human_stability(false)
		STATE.CRAWLING:
			player.set_human_stability(true, hips.global_rotation.y)
		STATE.INCAPACITATED:
			player.set_human_stability(false)

func RPC_toggle_forced_ragdoll(remote_id: int):
	forced_ragdoll = !forced_ragdoll
	if forced_ragdoll and !is_ragdoll:
		RPC_toggle_ragdoll(remote_id, true)

var ragdoll_tween: Tween
func RPC_toggle_ragdoll(remote_id: int, value: bool):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	if forced_ragdoll and !value: return
	if is_ragdoll == value: return
	is_ragdoll = value

	ragdoll_toggled.emit(value)
	if !authority: return

	finalize_ragdoll()

func finalize_ragdoll() -> void :
	for bone: HumanBone in bones.get_children():
		var joint = bone.joint

		for o_bone: HumanBone in bones.get_children():
			if o_bone != bone:
				if is_ragdoll:
					bone.remove_collision_exception_with(o_bone)
				else:
					bone.add_collision_exception_with(o_bone)

		if joint and joint.node_a != NodePath("") and joint.node_b != NodePath(""):
			bone.add_collision_exception_with(joint.get_node(joint.node_a))

		if joint and !bone.disabled:
			joint.set("angular_limit_x/enabled", is_ragdoll)
			joint.set("angular_limit_y/enabled", is_ragdoll)
			joint.set("angular_limit_z/enabled", is_ragdoll)

			joint.set("angular_motor_x/enabled", !is_ragdoll)
			joint.set("angular_motor_y/enabled", !is_ragdoll)
			joint.set("angular_motor_z/enabled", !is_ragdoll)

func RPC_shake_screen(remote_id: int, duration: float = 1.0, intensity: float = 1.0):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	if screen_shake_tween:
		screen_shake_tween.stop()
	screen_shake_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	screen_shake_tween.tween_method(rand_shake, intensity, 0, duration)

func rand_shake(intensity: float):
	var ix: float = randf_range( - intensity, intensity)
	var iy: float = randf_range( - intensity, intensity)
	var iz: float = randf_range( - intensity, intensity)
	screen_shake_offset = Vector3(ix, iy, iz)

func kick():
	if is_ragdoll: return
	if stability < 0.8: return
	if !is_zero_approx(legL_manager.kick_progress) or !is_zero_approx(legR_manager.kick_progress): return

	var legR_total_health: float = thigh_R.total_health + shin_R.total_health + foot_R.total_health
	var legL_total_health: float = thigh_L.total_health + shin_L.total_health + foot_L.total_health


	for i in 15:
		if legR_total_health >= legL_total_health and legR_manager.step_shapecast.is_colliding():
			legR_manager.kick()
			kick_fatigue += 0.25 + kick_fatigue / 3.0
			break
		elif legL_manager.step_shapecast.is_colliding():
			legL_manager.kick()
			kick_fatigue += 0.25 + kick_fatigue / 3.0
			break
		await get_tree().process_frame

func RPC_apply_velocity(remote_id: int, vector: Vector3, causal_node_path: NodePath = NodePath("")):
	if !Globals.is_causal_node_valid(remote_id, causal_node_path, hips):
		return

	for bone: HumanBone in bones.get_children():
		bone.apply_central_impulse(vector)

func RPC_flinch(remote_id: int, damage: float, impact_position: Vector3, impact_normal: Vector3):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	var LR_dir = hips.to_local(impact_position).x
	flinch_amount += randf_range(0.2, 1.0) * LR_dir
	flinch_amount = clamp(flinch_amount, -0.5, 0.5)

	face_poser_skeleton.set_override_emotion(FacePoserSkeleton.EMOTION.WINCING, 1.0)

func RPC_toggle_frozen(remote_id: int, value: bool):
	if Network.is_member_host(remote_id):
		frozen = value

func RPC_stun(remote_id: int, duration: float = 5.0):


	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	is_stunned = true


	$stun_timer.start(duration)

func RPC_arrest(remote_id: int, perpetrator_team: int = -1):
	if is_arrested: return

	if inventory.is_open:
		inventory.close()
	RPC_disarm(remote_id)
	is_arrested = true
	Signalbuffer.human_arrested.emit(self)

	var tween = create_tween()
	var target = midsection.global_position
	if belly_shapecast.is_colliding():
		target -= midsection.global_transform.basis.z * 0.25
	if back_shapecast.is_colliding():
		target += midsection.global_transform.basis.z * 0.25

	if !belly_shapecast.is_colliding() and !back_shapecast.is_colliding():
		target += midsection.global_transform.basis.z * 0.25

	tween.tween_property(hand_L, "global_position", target + midsection.global_transform.basis.x * 0.025, 0.4)
	tween.parallel().tween_property(hand_R, "global_position", target - midsection.global_transform.basis.x * 0.025, 0.4)
	tween.tween_callback( func():
		arrest_pin.node_a = NodePath(hand_L.get_path())
		arrest_pin.node_b = NodePath(hand_R.get_path())
		$bones / hand_L / cuff_L.visible = true
		$bones / hand_R / cuff_R.visible = true
		$bones / hand_L / arrest_sfx.play_dynamic()
		)

func RPC_unarrest(remote_id: int):
	if !is_arrested: return

	is_arrested = false
	arrest_pin.node_a = NodePath("")
	arrest_pin.node_b = NodePath("")
	$bones / hand_L / cuff_L.visible = false
	$bones / hand_R / cuff_R.visible = false

func RPC_loot(remote_id: int, perpetrator_team: int):
	if is_looted: return
	is_looted = true

	if Network.is_host:
		var level: Level = Globals.get_level()
		var gamemode: GamemodeManager = level.gamemode
		gamemode.profit_logger.add_profit(perpetrator_team, 500, "Stole %s's wallet." % [Globals.get_displayname_by_id(id)], ProfitLogger.PROFIT_TYPE.WALLET)

	hips.apply_central_impulse(Vector3.UP * 70)
	$bones / midsection / looted_sfx.play()

func RPC_equip_gasmask(remote_id: int):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	has_gasmask = true

	speech_audio_player.emission_angle_degrees = 0.1
	radio_speech_audio_player.emission_angle_degrees = 0.1
	speech_audio_player.unit_size = 4.0
	radio_speech_audio_player.unit_size = 4.0
	speech_audio_player.emission_angle_filter_attenuation_db = -20.0
	radio_speech_audio_player.emission_angle_filter_attenuation_db = -20.0
	speech_audio_player.max_cutoff = 800.0
	radio_speech_audio_player.max_cutoff = 800.0

	if id == Network.steam_id:
		$bones / head / eyespoint / gasmask_overlay.visible = true
		user_interface.gasmask_vignette.visible = true

	visual_layer_manager.spawn_gasmask_layer()

func disable_collisions_with_other_human(human: Human):
	if human == self: return
	for bone: HumanBone in bones.get_children():
		for obone: HumanBone in human.bones.get_children():
			bone.add_collision_exception_with(obone)

func disable_collisions_with(object_path: String):
	var object = get_node(object_path)
	if !object: return

	for bone: HumanBone in bones.get_children():
		bone.add_collision_exception_with(object)
	pivot.stare_cast.add_exception(object)

func enable_collisions_with(object_path: String):
	var object = get_node(object_path)
	if !object: return

	for bone: HumanBone in bones.get_children():
		bone.remove_collision_exception_with(object)
	pivot.stare_cast.remove_exception(object)

func RPC_teleport_to(remote_id: int, pos: Vector3, rot: Vector3, include_items: bool = true):
	if !Network.is_member_trusted(remote_id): return

	prints("Teleporting " + self.name + " to -", pos, rot)

	for x in 6:
		for bone: HumanBone in bones.get_children():
			var pos_diff = pos - bone.global_position
			bone.global_position += pos_diff
			bone.linear_velocity = Vector3.ZERO
			bone.angular_velocity = Vector3.ZERO
		rotation_core.global_rotation.y = rot.y
		pivot.global_rotation.y = rot.y
		if include_items:
			for i in 2:
				var item = (armL_manager if i == 0 else armR_manager).attached_item
				if item: item.global_position += pos - item.global_position
		await get_tree().process_frame

func RPC_kill(remote_id: int):
	if Globals.mod_hp_mode(id) == Globals.HPMode.IMMORTAL: return
	if !Network.is_member_trusted(remote_id) and remote_id != id:
		return

	if !alive: return

	print(name, " has died!")

	alive = false
	$vitality_tick_timer.stop()

	RPC_toggle_ragdoll(0, true)
	if user_interface:
		user_interface.visible = false
		user_interface.resistance_canvas.visible = false
		user_interface.dizziness_canvas.visible = false
		user_interface.status_canvas.visible = false
		user_interface.ui_canvas.visible = false
		user_interface.ear_ringing.stop()

	skeleton_manager.RE_skeleton.disable()
	$bones / head / eyespoint / gasmask_overlay.visible = false




	RPC_disarm(Network.steam_id)

	Signalbuffer.human_killed.emit(self)

	if id == Network.steam_id:
		Globals.update_diegetic_audio(1.0)
		Globals.unlock_achievement("not_the_worst_feeling")
		if resistance >= 0.5:
			Globals.unlock_achievement("mummified")
		if death_contributors.size() > 0 and death_contributors[-1] == id:
			Globals.unlock_achievement("mistake")

func RPC_disarm(remote_id: int):
	if !Network.is_member_trusted(remote_id) and remote_id != id:
		return

	if authority:
		for item: Item in inventory.get_all_items():
			Network.send(0, item, "RPC_detach", [2.0, Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0))])

	for arm: Arm in [armL_manager, armR_manager]:
		var hand: HumanBone = arm.hand
		var grab_pin: PinJoint3D = hand.get_node("hand_grab_pin")
		var grab_cross_network_pin: CrossNetworkPin = hand.get_node("hand_cross_network_pin")

		RPC_update_grabbed_object(id, "R", "")
		RPC_update_grabbed_object(id, "L", "")

		grab_pin.node_a = NodePath("")
		grab_pin.node_b = NodePath("")

		if grab_cross_network_pin.node_a:
			grab_cross_network_pin.RPC_set_nodes(Network.steam_id, "", "")





func pressed_grab_item():
	if is_stunned: return
	target_interation_point = pivot.closest_interaction_point
	if !target_interation_point or (grabbed_object_L and grabbed_object_R):
		var s: bool = false
		if grabbed_object_L and grabbed_object_L is not StaticBody3D and grabbed_object_R is not TankTrainBody:
			shake(hand_L, grabbed_object_L)
			if input_swap_arm_priority:
				Network.send(0, armL_manager.cross_network_pin, "RPC_nudge", [-10.0])
			else:
				Network.send(0, armL_manager.cross_network_pin, "RPC_nudge", [10.0])
			s = true
		if grabbed_object_R and grabbed_object_R is not StaticBody3D and grabbed_object_R is not TankTrainBody:
			shake(hand_R, grabbed_object_R)
			if input_swap_arm_priority:
				Network.send(0, armR_manager.cross_network_pin, "RPC_nudge", [-10.0])
			else:
				Network.send(0, armR_manager.cross_network_pin, "RPC_nudge", [10.0])
			s = true

		if s:
			if user_interface.grab_interaction_progressbar.visible == true:
				grab_interaction_progress += 0.15
			Network.send(0, $bones / shoulders / shake_sfx, "RPC_play_networked")
		return
	if grabbed_object_L and grabbed_object_R: return

	if target_interation_point.duration > 0.0:
		interaction_timer.start(target_interation_point.duration)
	else:
		_on_interaction_timer_timeout()

func released_grab_item():
	if is_stunned: return
	if grabbed_object_L and grabbed_object_R: return
	if target_interation_point:
		target_interation_point.progress_bar.value = 0.0
		target_interation_point = null
	interaction_timer.stop()

func _on_interaction_timer_timeout() -> void :
	if pivot.closest_interaction_point != target_interation_point: return
	if !target_interation_point: return

	player.start_input_queue_cooldown(0.4)
	target_interation_point.interacted_with.emit(self, input_swap_arm_priority)
	target_interation_point.progress_bar.value = 0.0
	target_interation_point = null

func shake(hand: HumanBone, node: Node3D):
	if node is PhysicsObject:
		if node.get_parent() is not Door:
			Network.send(0, node, "RPC_take_damage", [5.0])
		Network.send(0, node, "RPC_remote_apply_impulse", [ - head.global_transform.basis.z * 20.0 * randf_range(0.8, 1.2), Vector3.ZERO, hand.get_path()])
		Network.send(0, hand, "RPC_remote_apply_impulse", [head.global_transform.basis.z * 20.0 * randf_range(0.8, 1.2), Vector3.ZERO, hand.get_path()])
	elif node is HumanBone:
		Network.send(0, node, "RPC_take_damage", [0.5, HumanBone.DAMAGETYPE.BRUISE, player.get_path(), 1, hand.get_path()])
		Network.send(0, node, "RPC_remote_apply_impulse", [ - head.global_transform.basis.z * 80.0 * randf_range(0.8, 1.2), Vector3.ZERO, hand.get_path()])
		Network.send(0, hand, "RPC_remote_apply_impulse", [head.global_transform.basis.z * 20.0 * randf_range(0.8, 1.2), Vector3.ZERO, hand.get_path()])

func drop_item():
	if is_stunned: return
	var target_arm: Arm = null

	if input_swap_arm_priority:
		if armR_manager.attached_item != null:
			target_arm = armR_manager
		elif armL_manager.attached_item != null:
			target_arm = armL_manager
	else:
		if armL_manager.attached_item != null:
			target_arm = armL_manager
		elif armR_manager.attached_item != null:
			target_arm = armR_manager

	if target_arm:
		if target_arm.attached_item:
			target_arm.is_throwing = true
			throwing_arm = target_arm

func release_drop_item():
	if is_stunned: return
	if throwing_arm:
		if throwing_arm.queue_sequence_start():
			player.start_input_queue_cooldown(0.1)
			throwing_arm.queue_action_callback(throwing_arm.throw_sequence)

func swap_items():
	if is_stunned: return
	if !swap_hands_timer.is_stopped(): return
	if hand_L.disabled or hand_R.disabled:
		return
	var attached_item_R = armR_manager.attached_item
	var attached_item_L = armL_manager.attached_item

	if attached_item_R and attached_item_L:
		if armR_manager.queue_sequence_start() and armL_manager.queue_sequence_start():
			player.start_input_queue_cooldown(0.5)

			inventory.inventory_item_capture_hand_r.clear_item(false)

			var inventory_item_L: InventoryItem = inventory.find_inventory_item(attached_item_L)
			inventory.inventory_item_capture_hand_r.set_item(inventory_item_L)
			inventory_item_L.capture(inventory.inventory_item_capture_hand_r)



			inventory.inventory_item_capture_hand_l.clear_item(false)

			var inventory_item_R: InventoryItem = inventory.find_inventory_item(attached_item_R)
			inventory.inventory_item_capture_hand_l.set_item(inventory_item_R)
			inventory_item_R.capture(inventory.inventory_item_capture_hand_l)

			swap_hands_timer.start()
	elif attached_item_L:
		if armL_manager.queue_sequence_start():
			player.start_input_queue_cooldown(0.5)
			var inventory_item_L: InventoryItem = inventory.find_inventory_item(attached_item_L)
			inventory.inventory_item_capture_hand_l.clear_item(false)
			inventory.inventory_item_capture_hand_r.set_item(inventory_item_L)
			inventory_item_L.capture(inventory.inventory_item_capture_hand_r)

			swap_hands_timer.start()
	elif attached_item_R:
		if armR_manager.queue_sequence_start():
			player.start_input_queue_cooldown(0.3)
			var inventory_item_R: InventoryItem = inventory.find_inventory_item(attached_item_R)
			inventory.inventory_item_capture_hand_r.clear_item(false)
			inventory.inventory_item_capture_hand_l.set_item(inventory_item_R)
			inventory_item_R.capture(inventory.inventory_item_capture_hand_l)

			swap_hands_timer.start()
func primary_item_action(alt: bool = false):
	if is_stunned: return
	if alt:
		if armL_manager.attached_item:
			armL_manager.attached_item.do_primary_action.emit(armL_manager, armR_manager)
	else:
		if armR_manager.attached_item:
			armR_manager.attached_item.do_primary_action.emit(armR_manager, armL_manager)

func released_primary_item_action(alt: bool = false):
	if is_stunned: return
	if alt:
		if armL_manager.attached_item:
			armL_manager.attached_item.release_primary_action.emit(armL_manager, armR_manager)
	else:
		if armR_manager.attached_item:
			armR_manager.attached_item.release_primary_action.emit(armR_manager, armL_manager)

func holding_primary_item_action(alt: bool = false):
	if is_stunned: return
	if alt:
		if armL_manager.attached_item:
			armL_manager.attached_item.hold_primary_action.emit(armL_manager, armR_manager)
	else:
		if armR_manager.attached_item:
			armR_manager.attached_item.hold_primary_action.emit(armR_manager, armL_manager)

func secondary_item_action():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.do_secondary_action.emit(results.main_arm, results.off_arm)

func holding_secondary_item_action():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.hold_secondary_action.emit(results.main_arm, results.off_arm)

func tertiary_item_action():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.do_tertiary_action.emit(results.main_arm, results.off_arm)

func holding_tertiary_item_action():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.hold_tertiary_action.emit(results.main_arm, results.off_arm)

func holding_bash():
	pass

func mount_item():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.mount_item.emit(results.main_arm, results.off_arm)

func holding_mount_item():
	if is_stunned: return
	if is_arrested: return
	var results = find_arm_info()
	if results.main_arm == null: return
	if results.off_arm == null: return

	if results.main_arm.attached_item:
		results.main_arm.attached_item.hold_mount_item.emit(results.main_arm, results.off_arm)

func find_arm_info():
	var main_arm = null
	var off_arm = null

	var using_advanced_inventory = false
	if player:
		using_advanced_inventory = player.is_using_advanced_inventory

	if using_advanced_inventory:
		if input_swap_arm_priority:
			main_arm = armL_manager
			off_arm = armR_manager
		else:
			main_arm = armR_manager
			off_arm = armL_manager
	else:
		if input_swap_arm_priority:
			if armL_manager.attached_item != null:
				main_arm = armL_manager
				off_arm = armR_manager
			elif armR_manager.attached_item != null:
				main_arm = armR_manager
				off_arm = armL_manager
		else:
			if armR_manager.attached_item != null:
				main_arm = armR_manager
				off_arm = armL_manager
			elif armL_manager.attached_item != null:
				main_arm = armL_manager
				off_arm = armR_manager

	var results = {}
	results.main_arm = main_arm
	results.off_arm = off_arm
	return results

func grab_process(arm: Arm, holding_input: bool, delta: float):
	if frozen: return
	if is_stunned: return
	if consciousness <= 0.0: return
	if severed_groups["arm%s" % arm.direction]: return
	if arm.hand.disabled: return
	var hand: HumanBone = arm.hand
	var other_hand: HumanBone = arm.other_arm.hand
	var grab_pin: PinJoint3D = hand.get_node("hand_grab_pin")
	var grab_cross_network_pin: CrossNetworkPin = hand.get_node("hand_cross_network_pin")
	var grab_area: Area3D = hand.get_node("hand_grab_area")
	var grabbed_object: Node3D = get("grabbed_object_" + arm.direction)
	var grab_delay_timer: Timer = arm.grab_delay_timer

	if holding_input:
		if grab_delay_timer.is_stopped() and !arm.can_grab:
			grab_delay_timer.start(0.2)
		arm.is_grabbing = true
		if !grabbed_object and !arm.attached_item and arm.can_grab:
			for body in grab_area.get_overlapping_bodies():
				if !bones.get_children().has(body):
					if body is StaticBody3D or body is CharacterBody3D or body is TankTrainBody:
						grab_pin.node_a = NodePath(hand.get_path())
						grab_pin.node_b = NodePath(body.get_path())
						Network.send(0, self, "RPC_update_grabbed_object", [arm.direction, body.get_path()])
					elif body is HumanBone and !is_ragdoll:
						Network.send(0, grab_cross_network_pin, "RPC_set_nodes", [hand.get_path(), body.get_path()])
						Network.send(0, self, "RPC_update_grabbed_object", [arm.direction, body.get_path()])
					elif body is PhysicsObject and !is_ragdoll:
						Network.send(0, grab_cross_network_pin, "RPC_set_nodes", [hand.get_path(), body.get_path()])
						Network.send(0, self, "RPC_update_grabbed_object", [arm.direction, body.get_path()])
					break
		if grabbed_object is Furniture and arm.can_grab:
			Network.send(0, grabbed_object, "RPC_contribute_motion", [lerp_rotated_input_dir * speed, rotation_core.global_transform.basis.x])
		elif grabbed_object is Door and arm.can_grab:
			Network.send(0, grabbed_object, "RPC_contribute_motion", [grab_pin.global_position + (lerp_rotated_input_dir * speed * 0.2) + grab_pin.global_transform.basis.y * 0.4])
		elif grabbed_object is HumanBone and !is_arrested:
			if arm.attached_item is Handcuffs or arm.other_arm.attached_item is Handcuffs:
				pass
			elif !arm.other_arm.doing_grab_interaction:
				arm.doing_grab_interaction = true
				var human: Human = grabbed_object.human
				if !grab_interaction_finished:
					if human.is_arrested and !human.is_hostage and human.team == team and !is_arrested:
						user_interface.grab_interaction_progressbar.visible = true
						if grab_interaction_progress > 0.0:
							user_interface.grab_interaction_label.text = "Freeing..."
							grab_interaction_progress -= delta * 0.2
						else:
							user_interface.grab_interaction_label.text = "Repeatedly press [ %s ] to free from handcuffs." % SaveSystem.get_keybind_name(SaveSystem.keybind_grab)
							grab_interaction_progress = 0.0
						if grab_interaction_progress >= 1.0:
							Network.send(0, human, "RPC_unarrest")
							grab_interaction_progress = 0.0
							user_interface.grab_interaction_progressbar.visible = false
							grab_interaction_finished = true
					elif human.is_hostage and human.hostage_wallet:
						user_interface.grab_interaction_progressbar.visible = true
						if grab_interaction_progress > 0.0:
							user_interface.grab_interaction_label.text = "Taking wallet..."
							grab_interaction_progress -= delta * 0.2
						else:
							user_interface.grab_interaction_label.text = "Repeatedly press [ %s ] to take wallet." % SaveSystem.get_keybind_name(SaveSystem.keybind_grab)
							grab_interaction_progress = 0.0
						if grab_interaction_progress >= 1.0:
							grab_interaction_progress = 0.0
							user_interface.grab_interaction_progressbar.visible = false
							grab_interaction_finished = true
							Network.send(0, human.hostage_wallet, "RPC_detach")
							for i in 4:
								await get_tree().process_frame
							Network.send(0, human.hostage_wallet, "RPC_attach", [hand.get_path(), arm.get_path()])
							Network.send(0, human, "RPC_set_hostage_wallet", ["", is_foreign_national, is_military])
					elif human.inventory.get_valuables() and human.team != team:
						user_interface.grab_interaction_progressbar.visible = true
						if grab_interaction_progress > 0.0:
							user_interface.grab_interaction_label.text = "Pickpocketing..."
							grab_interaction_progress -= delta * 0.2
						else:
							user_interface.grab_interaction_label.text = "Repeatedly press [ %s ] to pickpocket." % SaveSystem.get_keybind_name(SaveSystem.keybind_grab)
							grab_interaction_progress = 0.0
						var valuable: Item = human.inventory.get_valuables()
						if grab_interaction_progress >= 1.0:
							grab_interaction_progress = 0.0
							user_interface.grab_interaction_progressbar.visible = false
							grab_interaction_finished = true
							Network.send(0, valuable, "RPC_detach")
							for i in 4:
								await get_tree().process_frame
							Network.send(0, valuable, "RPC_attach", [hand.get_path(), arm.get_path()])
							Network.send(1, self, "RPC_steal_wallet")
				user_interface.grab_interaction_progressbar.value = grab_interaction_progress
	else:
		arm.doing_grab_interaction = false
		arm.is_grabbing = false
		arm.can_grab = false

		if grabbed_object:
			Network.send(0, self, "RPC_update_grabbed_object", [arm.direction, ""])
			grab_pin.node_a = NodePath("")
			grab_pin.node_b = NodePath("")
			if grab_cross_network_pin.node_a:
				Network.send(0, grab_cross_network_pin, "RPC_set_nodes", ["", ""])

	if grabbed_object is RigidBody3D and grabbed_object is not TankTrainBody:
		if grab_cross_network_pin.global_pivot_a.distance_to(grab_cross_network_pin.global_pivot_b) > 2.0 or is_ragdoll:
			Network.send(0, self, "RPC_update_grabbed_object", [arm.direction, ""])
			grab_pin.node_a = NodePath("")
			grab_pin.node_b = NodePath("")
			if grab_cross_network_pin.node_a:
				Network.send(0, grab_cross_network_pin, "RPC_set_nodes", ["", ""])

func RPC_steal_wallet(remote_id: int):
	if Network.is_host:
		Globals.log_action(remote_id, Globals.ACTION_TYPE.LOOT, 1)

@onready var flashlight: SpotLight3D = $bones / head / flashlight

func RPC_toggle_flashlight(remote_id: int):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	if is_stunned: return
	if is_arrested: return
	is_flashlight_active = !is_flashlight_active
	flashlight.visible = is_flashlight_active

	$bones / head / flashlight_sfx.play()

func change_communication_mode():
	if is_stunned: return
	var swap = func():
		if is_instance_valid(player) and player.comms_center.current_comms_device != Globals.main.team_select_comms_device and !player.comms_center.is_typing and !player.comms_center.is_voiping:
			is_remote_comms_active = !is_remote_comms_active

			if is_remote_comms_active:
				if team == 1:
					player.comms_center.set_comms_device(Globals.main.pager_comms_device)
					Network.send(0, pager_on_sfx, "RPC_play_networked", [], Network.CHANNEL.COMMUNICATION)
				else:
					player.comms_center.set_comms_device(Globals.main.radio_comms_device)
					Network.send(0, radio_on_sfx, "RPC_play_networked", [], Network.CHANNEL.COMMUNICATION)
			else:
				if team == 1:
					player.comms_center.set_comms_device(Globals.main.speech_comms_device)
					Network.send(0, pager_off_sfx, "RPC_play_networked", [], Network.CHANNEL.COMMUNICATION)
				else:
					player.comms_center.set_comms_device(Globals.main.speech_comms_device)
					Network.send(0, radio_off_sfx, "RPC_play_networked", [], Network.CHANNEL.COMMUNICATION)

	if armL_manager.queue_sequence_start():
		player.start_input_queue_cooldown(0.4)
		armL_manager.queue_action_travel(radio_point, 0.2)
		armL_manager.queue_action_match(radio_point, 0.2)
		armL_manager.queue_action_callback(swap)



func open_inventory():
	if is_stunned: return
	if is_arrested: return
	inventory.open()

func close_inventory():
	if is_stunned: return
	if is_arrested: return
	inventory.close()

func RPC_equip_item(remote_id: int, slot_num: int, item_path: String):

	if !Network.is_member_trusted(remote_id): return

	var item = get_node_or_null(item_path)
	if !item: return
	if item is not Item: return

	if slot_num == -1 and armR_manager.attached_item and armL_manager.attached_item:
		slot_num = 0

	if slot_num == -1:
		var target_arm: Arm = null
		if !armR_manager.attached_item:
			target_arm = armR_manager
		elif !armL_manager.attached_item:
			target_arm = armL_manager

		if target_arm:
			Network.send(0, item, "RPC_attach", [target_arm.hand.get_path(), target_arm.get_path()])

	elif slot_num >= 0:

		var stow_point = stow_point_R
		if slot_num <= 2: stow_point = stow_point_L

		var possible_holster_point = visual_layer_manager.find_holster_point(item.holster_point_path)
		if possible_holster_point:
			stow_point = possible_holster_point

		Network.send(0, item, "RPC_attach", [stow_point.get_path(), self.get_path()])

func advanced_find_target_info(slot_primary_item: Item, primary_direction: String, secondary_direction: String):
	var arm1: Arm = get("arm" + primary_direction + "_manager")

	var stowing = false
	var target_item: Item = null
	var target_arm: Arm = arm1

	while true:
		if arm1.attached_item:
			target_item = arm1.attached_item
			stowing = true
			break
		if !arm1.attached_item and slot_primary_item:
			target_item = slot_primary_item
			stowing = false
			break

		return null

	var target_info = Dictionary()
	target_info.stowing = stowing
	target_info.target_arm = target_arm
	target_info.target_item = target_item

	return target_info

func find_target_info(slot_primary_item: Item, primary_direction: String, secondary_direction: String):
	var arm1: Arm = get("arm" + primary_direction + "_manager")
	var arm2: Arm = get("arm" + secondary_direction + "_manager")

	var stowing = false
	var target_item: Item = null
	var target_arm: Arm = null

	while true:
		if !arm1.attached_item:
			if slot_primary_item:
				if slot_primary_item.preferred_hand == primary_direction:
					target_item = slot_primary_item
					target_arm = arm1
					stowing = false
					break
		if arm1.attached_item:
			if slot_primary_item and !arm2.attached_item and primary_direction == "R":
				if slot_primary_item.preferred_hand == primary_direction:
					target_item = slot_primary_item
					target_arm = arm2
					stowing = false
					break
			else:
				target_item = arm1.attached_item
				target_arm = arm1
				stowing = true
				break

		if !arm2.attached_item:
			if slot_primary_item:
				if slot_primary_item.preferred_hand == secondary_direction:
					target_item = slot_primary_item
					target_arm = arm2
					stowing = false
					break
		if arm2.attached_item:
			if slot_primary_item and !arm1.attached_item and primary_direction == "R":
				if slot_primary_item.preferred_hand == secondary_direction:
					target_item = slot_primary_item
					target_arm = arm1
					stowing = false
					break
			else:
				target_item = arm2.attached_item
				target_arm = arm2
				stowing = true
				break
		return null

	var target_info = Dictionary()
	target_info.stowing = stowing
	target_info.target_arm = target_arm
	target_info.target_item = target_item

	return target_info

func RPC_sever_limb(remote_id: int, severing_group: String, faulted_player_id: int):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return
	# Other clients still simulate damage on their copies and broadcast limb loss;
	# with F5 on, the local player must ignore those broadcasts too.
	if Globals.mod_hp_mode(id) == Globals.HPMode.IMMORTAL:
		return

	var root_bone: HumanBone
	var gore_node: Node3D
	var gore_mesh: MeshInstance3D = null

	var debris_pool = []
	match severing_group:
		"head":
			root_bone = head
			gore_node = $bones / shoulders / head_gore
			gore_mesh = $gore_manager / gore_skeleton / head_gore

			debris_pool.append("debris_eye")
			debris_pool.append("debris_eye")
		"armL":
			root_bone = upper_arm_L
			gore_node = $bones / shoulders / armL_gore
			gore_mesh = $gore_manager / gore_skeleton / arm_gore_l
			$bones / upper_arm_L / severed_limb_bleed_particles.visible = true
			$bones / upper_arm_L / severed_limb_bleed_particles.restart()
		"armR":
			root_bone = upper_arm_R
			gore_node = $bones / shoulders / armR_gore
			gore_mesh = $gore_manager / gore_skeleton / arm_gore_r
			$bones / upper_arm_R / severed_limb_bleed_particles.visible = true
			$bones / upper_arm_R / severed_limb_bleed_particles.restart()
		"legL":
			root_bone = shin_L
			gore_node = $bones / thigh_L / legL_gore
			gore_mesh = $gore_manager / gore_skeleton / leg_gore_l
			$bones / shin_L / severed_limb_bleed_particles.visible = true
			$bones / shin_L / severed_limb_bleed_particles.restart()
		"legR":
			root_bone = shin_R
			gore_node = $bones / thigh_R / legR_gore
			gore_mesh = $gore_manager / gore_skeleton / leg_gore_r
			$bones / shin_R / severed_limb_bleed_particles.visible = true
			$bones / shin_R / severed_limb_bleed_particles.restart()

	if root_bone.joint and severing_group != "head":
		root_bone.joint.node_a = ""
		root_bone.joint.node_b = ""


	gore_mesh.visible = true

	severed_groups[severing_group] = true


	var splurt_marker = gore_node.get_node("splurt_marker")
	Globals.spawn_local_effect("severed_limb_explosion", splurt_marker.global_position, splurt_marker.global_transform.basis.z, splurt_marker)

	var blood_splatter_tween = create_tween()
	for i in 40:
		blood_splatter_tween.tween_callback( func():
			var ro: float = 0.5
			var rx: float = randf_range( - ro, ro)
			var ry: float = randf_range( - ro, ro)
			var rz: float = randf_range( - ro, ro)
			Globals.spawn_local_effect("blood_splatter", splurt_marker.global_position, (splurt_marker.global_transform.basis.y + Vector3(rx, ry, rz)).normalized())
			).set_delay(0.08)

	for debris_name in debris_pool:
		var r = 0.2
		var rand_offset = Vector3(randf_range( - r, r), randf_range( - r, r), randf_range( - r, r))
		var rand_normal = Vector3(randf_range( - r, r), randf_range(0, r), randf_range( - r, r)).normalized()

		Globals.spawn_local_effect(debris_name, root_bone.global_position + rand_offset, rand_normal)


	var skin_material: StandardMaterial3D = null
	for visual_layer: CosmeticLayer in visual_layer_manager.get_layers_of_type(CosmeticReference.TYPES.HEAD):
		for surface_material_index in visual_layer.mesh_instance.get_surface_override_material_count():
			var surface_name_path = "surface_" + str(surface_material_index) + "/name"
			var surface_name = visual_layer.mesh_instance.mesh.get(surface_name_path)
			if surface_name == "skin":
				skin_material = visual_layer.mesh_instance.get_surface_override_material(surface_material_index)


	var custom_material: StandardMaterial3D = null
	for visual_layer: CosmeticLayer in visual_layer_manager.visual_layers.get_children():

		skeleton_manager.shrink_bone(root_bone.bone_name)

		var cont = false
		if severing_group.contains("arm") and visual_layer.type == 1:
			cont = true
		if severing_group.contains("leg") and visual_layer.type == 2:
			cont = true

		if visual_layer.cosmetic_reference.skin_tone_gore:
			if visual_layer.is_head:
				gore_mesh.set_surface_override_material(2, skin_material)
			else:
				gore_mesh.set_surface_override_material(3, skin_material)
		elif cont:

			for surface_material_index in visual_layer.mesh_instance.get_surface_override_material_count():
				var surface_name_path = "surface_" + str(surface_material_index) + "/name"
				var surface_name = visual_layer.mesh_instance.mesh.get(surface_name_path)

				if surface_name == "custom%s" % [visual_layer.cosmetic_reference.clothing_gore_index + 1]:
					custom_material = visual_layer.mesh_instance.get_surface_override_material(surface_material_index)

			gore_mesh.set_surface_override_material(3, custom_material)
	if !root_bone.is_head:
		gore_mesh.set_surface_override_material(1, skin_material)


	if Network.is_host and faulted_player_id > 0:
		if faulted_player_id != id:
			Globals.remote_progress_achievement(faulted_player_id, "artist", "severed_limbs")

func RPC_register_flash(remote_id: int, flash_origin: Vector3, strength: float, faulted_player_path: String = ""):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	var flash_vec = (eyespoint.global_position - flash_origin).normalized()
	var stare_vec = - eyespoint.global_transform.basis.z
	var intensity = flash_vec.dot(stare_vec)

	concussion += strength / 4.0
	flash += strength * clamp(intensity, 0.0, 1.0)



func _on_body_interaction_point_interacted_with(human: Human, alt_use: bool) -> void :
	Network.send(0, self, "RPC_register_body_interaction", [human.get_path()])

func RPC_register_body_interaction(remote_id: int, interacter_path: String):
	var interacter: Human = get_node_or_null(interacter_path)

	if !interacter: return

	if Network.is_host:
		var level: Level = Globals.get_level()
		var gamemode: GamemodeManager = level.gamemode
		if can_arrest:
			gamemode.profit_logger.add_profit(interacter.team, 500, "Arrested %s." % [Globals.get_displayname_by_id(id)], ProfitLogger.PROFIT_TYPE.ARREST)
		elif can_loot:
			gamemode.profit_logger.add_profit(interacter.team, 500, "Stole %s's wallet." % [Globals.get_displayname_by_id(id)], ProfitLogger.PROFIT_TYPE.WALLET)
		elif is_hostage:
			Network.send(interacter.id, self, "RPC_verify_identity", [hash(interacter.name)])







	can_arrest = false
	can_loot = false

func RPC_verify_identity(remote_id: int, rand_seed: int):
	var rand = RandomNumberGenerator.new()
	rand.seed = rand_seed
	var message: String = ""
	if is_counterfeit:
		var variants = ["This is definitely not the guy.", 
		"The hostage’s documentation looks forged.", 
		"There are discrepancies between the hostage’s documentation and what we were given.", 
		"You can’t verify the identity of the hostage. The information was never supplied.", 
		]
		message = variants[rand.randi_range(0, variants.size() - 1)]
	else:
		var variants = ["The hostage’s identity corresponds with our information.", 
		"His documentation checks out. This is our guy.", 
		"This looks like the guy, let's get him out of here.", 
		"You can’t verify the identity of the hostage. The information was never supplied."
		]
		message = variants[rand.randi_range(0, variants.size() - 1)]

	Globals.send_local_system_message(message)
































func _on_vitality_tick_timer_timeout() -> void :
	if !authority: return

	var bleeding = false
	recent_blood_loss = 0.0
	for hit in recent_hits:
		recent_blood_loss += hit
	if recent_hits.size() > 0:
		blood -= recent_hits[0] / 10.0
		recent_hits.remove_at(0)
	if recent_blood_loss > 33.33:
		consciousness -= 0.15
	if resistance > 1.5:
		blood -= resistance / 10.0
		consciousness -= resistance / 100.0


	var bleeders: int = 0
	for bone: HumanBone in bones.get_children():
		if bone.bleeding:
			blood -= 0.01 * ((1.0 - bone.total_health) + 1.0)
			bleeding = true
			bleeders += 1
		if bone.fire_duration > 0.0:
			bone.RPC_take_damage(Network.steam_id, 0.1, HumanBone.DAMAGETYPE.BURN)
			if randf_range(0.0, 1.0) > 0.66:
				if bone.parent_bone:
					bone.parent_bone.fire_duration = bone.fire_duration / 8.0
				for child_bone in bone.child_bones:
					child_bone.fire_duration = bone.fire_duration / 8.0


	if recent_blood_loss <= 1.0 and !bleeding and blood <= 100.0:
		if Globals.mod_hp_mode(id) != Globals.HPMode.REGEN and !Globals.mod_stealth_immortal(id):
			blood += 0.25
			if is_vip:
				blood += 0.08
		for bone: HumanBone in bones.get_children():
			bone.heal(HumanBone.HEALTYPE.PASSIVE)

	if bleeding:
		if randf_range(0.0, 1.0) < bleeders * 0.05:
			var ro: float = 0.4
			var rx: float = randf_range( - ro, ro)
			var rz: float = randf_range( - ro, ro)
			Network.send(1, Globals, "RPC_request_spawn_effect", ["blood_splatter", hips.global_position, Vector3(rx, -1.0, rz).normalized(), NodePath(""), hips.get_path()])
			Network.send(0, $bones / hips / bleeding_sfx, "RPC_play_networked")


	if consciousness >= 0.5:
		consciousness += 0.024
	elif consciousness >= 0.1:
		consciousness += 0.018
	else:
		consciousness += 0.012

	if consciousness < 0.1 and !is_ragdoll and !Globals.mod_stealth_immortal(id):
		Network.send(0, self, "RPC_toggle_ragdoll", [true])


	if resistance > -0.1:
		resistance -= 0.004
	if resistance > 1.1:
		poison += 0.02


	if flash > 0.0:
		flash -= 0.06


	if concussion > 0.0:
		concussion -= 0.02


	if dizziness > 1.0:
		dizziness -= 0.004
	elif dizziness > 0.0:
		dizziness -= 0.006


	if is_poisoned:
		poison += 0.01

	if poison > 0.5:
		dizziness += 0.03
		concussion += 0.01
		blood -= 0.8
		if poison > 1.0:
			blood -= 0.8

	if kick_fatigue > 0.0:
		if is_zero_approx(legL_manager.kick_progress) or is_zero_approx(legR_manager.kick_progress):
			kick_fatigue -= 0.08
	else:
		kick_fatigue = 0.0


	blood = clamp(blood, -100.0, 100.0)
	if Globals.mod_stealth_immortal(id):
		blood = maxf(blood, 35.0)
	flash = clamp(flash, 0.0, 1.0)
	var max_consciousness = clamp(blood / 100.0, resistance, 1.0)
	consciousness = clamp(consciousness, resistance, max_consciousness)
	if Globals.mod_stealth_immortal(id):
		consciousness = maxf(consciousness, 0.35)
	clamped_consciousness = clamp(consciousness, 0.15, 1.0)
	concussion = clamp(concussion, - (consciousness - 1.0), 1.0)
	concussion = clamp(concussion, clamp(dizziness, 0.0, 1.0), 1.0)
	kick_fatigue = clamp(kick_fatigue, 0.0, 1.0)



	user_interface.update_paperdoll()

	if id == Network.steam_id:
		Globals.update_diegetic_audio( - (concussion - 1.0))
	Network.send(-1, self, "RPC_sync_stats", [blood, consciousness])

	if (blood <= 0.0 or head.broken or head.disabled) and alive:
		Network.send(0, self, "RPC_kill", [])

func RPC_sync_stats(remote_id: int, new_blood: float, new_consciousness: float):
	if remote_id != id and remote_id != Network.get_host_member_id():
		return

	if !authority:
		blood = new_blood
		consciousness = new_consciousness

func _on_spawn_protection_timer_timeout() -> void :
	for bone: HumanBone in bones.get_children():
		bone.set_collision_mask_value(3, true)
	protected = false



func _on_falling_ragdoll_timer_timeout() -> void :
	is_falling_ragdoll = true

func _on_stun_timer_timeout() -> void :
	is_stunned = false
