extends RigidBody3D
class_name HumanBone

@export_category("Bone Settings")
@export var child_bones: Array[HumanBone]
@export var parent_bone: HumanBone
@export var joint: Generic6DOFJoint3D

enum HEALTYPE{BANDAGE, MEDKIT, PASSIVE, STIMULANT, POISON}
enum DAMAGETYPE{BRUISE, SHARP, BURN, BURN_PASSIVE, GRENADE, GAS, TRAUMA}

@onready var human: Human = $"../.."
@onready var fire_base: GPUParticles3D = $"../midsection/fire_base"

var on_fire = false
var broken = false
var severed = false
var bleeding = false
var disabled = false
var all_motors_disabled: bool = false
var all_values_disabled: bool = false
var skin_health = 1.0
var bone_health = 1.0
var fire_duration = 0.0
var armor = -1.0
@export var total_health = 1.0
var impact_damage_timeout = 0
var impact_timeout = 0

var interpolated_transform: Transform3D
var true_transform: Transform3D
var gore_remote_transformer: RemoteTransform3D


var stop_sync = false
var buffer: Array[Dictionary]

@export var bone_name = "hips"
@export var real_name = "hips"
@export var index: int = 0
@export var blood_multiplier = 1.0
@export var damage_resistance = 1.0
@export var sever_resistance = 12.0
@export var force_limit = 1500.0
@export var can_break = true
@export var is_head = false
@export var is_foot = false
@export var severing_group = ""
var override_enabled = false
var override_rotation = Vector3.ZERO
var override_position = Vector3.ZERO
var attachment: BoneAttachment3D = null
var stored_velocity = Vector3.ZERO
var prev_pos: Vector3 = Vector3.ZERO

var collision_area: Area3D = null
var collision_area_enabled: bool = false

func _ready() -> void :
	await get_tree().process_frame

	attachment = human.visual_layer_manager.skeleton_manager.RE_skeleton.get_node(name + "_attachment")

	if !human.authority:
		freeze = true
		collision_mask = 0

	else:
		if joint:
			joint.set("angular_motor_x/force_limit", force_limit)
			joint.set("angular_motor_y/force_limit", force_limit)
			joint.set("angular_motor_z/force_limit", force_limit)

		contact_monitor = true
		max_contacts_reported = 1

func RPC_take_damage(remote_id: int, amount: float, type: = HumanBone.DAMAGETYPE.SHARP, faulted_player_path: String = "", repeat: int = 2, causal_node_path: NodePath = NodePath("")):
	if !human: return
	if human.protected: return
	if !Globals.is_causal_node_valid(remote_id, causal_node_path, self): return

	if human.is_vip:
		amount *= 0.5

	var stealth_immortal: bool = Globals.mod_stealth_immortal(human.id)
	# Keep amount independent of protection for damage propagated to adjacent bones.
	var effective_amount := Globals.mod_hit_damage(human, amount)
	if effective_amount == 0.0 and Globals.mod_hp_mode(human.id) == Globals.HPMode.IMMORTAL: return

	var faulted_player: Player = get_node_or_null(faulted_player_path)
	var faulted_player_id: int = -1
	if faulted_player:
		faulted_player_id = faulted_player.id

	var initial_blood = clamp(human.blood, 0, 100)
	var blood_damage = (effective_amount / damage_resistance) * blood_multiplier * 0.8
	var body_damage = (effective_amount / damage_resistance) * 0.1
	var just_severed: bool = false
	var just_broke: bool = false
	var head_crit: bool = true
	var cause_sever: bool = true
	if repeat <= 1:
		blood_damage = 0
	match type:
		HumanBone.DAMAGETYPE.SHARP:
			var blood_amount = blood_damage
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			skin_health -= body_damage * 1.2
			bleeding = true
		HumanBone.DAMAGETYPE.BRUISE:
			var blood_amount = blood_damage / 2.0
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			bone_health -= body_damage
			cause_sever = false
		HumanBone.DAMAGETYPE.BURN:
			var blood_amount = blood_damage
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			skin_health -= body_damage
			fire_duration += blood_damage * 10.0
			head_crit = false
			cause_sever = false
		HumanBone.DAMAGETYPE.GRENADE:
			var blood_amount = blood_damage * 4.0
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			human.concussion += blood_amount / 10.0
			skin_health -= body_damage * 6.0
			bone_health -= body_damage / 4.0
			bleeding = true
		HumanBone.DAMAGETYPE.GAS:
			var blood_amount = blood_damage
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			if human.consciousness > 0.0:
				human.consciousness -= 0.002
			skin_health -= body_damage
			cause_sever = false
		HumanBone.DAMAGETYPE.TRAUMA:
			var blood_amount = blood_damage / 8.0
			human.blood -= blood_amount
			human.recent_hits.append(blood_amount)
			bone_health -= body_damage / 2.0
			human.concussion += 0.06
			human.consciousness -= 0.05
			cause_sever = false
	if is_head and blood_damage > 10.0 and head_crit:
		if blood_damage <= 25.0:
			human.consciousness -= 0.5
		else:
			human.consciousness = 0.0
	if bone_health <= -1.5 and can_break and !broken and !stealth_immortal:
		human.consciousness *= 0.5
		broken = true
		disabled = true
		bleeding = true
		just_broke = true
		if human.authority:
			Network.send(0, $bone_crack, "RPC_play_networked")

	if (skin_health <= - sever_resistance or (type == HumanBone.DAMAGETYPE.GRENADE and skin_health <= - sever_resistance / 4.0)) and !disabled and !severing_group.is_empty() and cause_sever and !stealth_immortal:
		human.consciousness = 0.0
		severed = true
		disabled = true
		just_severed = true
		for bone: HumanBone in human.bones.get_children():
			if bone.severing_group == severing_group:
				bone.linear_velocity *= 1.0
				bone.severed = true
				bone.disabled = true

			bone.sever_resistance *= 1.66

		if human.authority:
			Network.send(0, human, "RPC_sever_limb", [severing_group, faulted_player_id])

	total_health = clamp((skin_health + bone_health) / 2.0, 0.0, 1.0)
	if repeat > 1 and !severed:
		var bones = child_bones.duplicate()
		if parent_bone:
			bones.append(parent_bone)
		for bone: HumanBone in bones:
			if Network.is_host:
				var adj_amount = amount * 0.5
				if bone.is_head:
					adj_amount = amount * 0.3
				Network.send(0, bone, "RPC_take_damage", [adj_amount, type, faulted_player_path, repeat - 1, causal_node_path])

	if human.user_interface:
		update_health([total_health, bleeding])
		human.user_interface.update_paperdoll()

	var final_blood = clamp(human.blood, 0, 100)

	if faulted_player is Player and repeat == 2 and human.alive and faulted_player_id > 0:
		human.death_contributors.append(faulted_player_id)

	if Network.is_host and faulted_player and repeat == 2 and faulted_player_id > 0:
		if is_head:
			Globals.log_action(faulted_player_id, Globals.ACTION_TYPE.HEADSHOT, 1)
		Globals.log_action(human.id, Globals.ACTION_TYPE.HURT, 1)

		var faulted_human: Human = Globals.get_human_by_id(faulted_player_id)
		var level: Level = Globals.get_level()
		if faulted_human and level:
			if faulted_human.is_innocent:

				faulted_human.is_innocent = false
				if human.is_innocent:
					if level.gamemode.other_settings.has("Reputation") and level.gamemode.other_settings["Reputation"] and level.gamemode.bandit_scenario_id != "h_desperation":
						level.gamemode.profit_logger.log_damaged_innocent(human.id, faulted_human.team)

func heal(type: = HumanBone.HEALTYPE.PASSIVE, faulted_player_path: String = ""):
	if !human: return

	var faulted_player: Player = get_node_or_null(faulted_player_path)

	var initial_blood = clamp(human.blood, 0, 100)

	match type:
		HumanBone.HEALTYPE.BANDAGE:
			bleeding = false
			skin_health += 0.4
			human.blood += 0.6
		HumanBone.HEALTYPE.MEDKIT:
			bone_health += 0.5
			skin_health += 0.3
			human.blood += 3
		HumanBone.HEALTYPE.PASSIVE:
			if !broken:
				bone_health += 0.025
			if !bleeding:
				skin_health += 0.015
		HumanBone.HEALTYPE.STIMULANT:
			skin_health += 0.02
			human.resistance += 0.06
			human.blood -= 0.4
		HumanBone.HEALTYPE.POISON:
			human.is_poisoned = true
	skin_health = clamp(skin_health, -10.0, 1.0)
	bone_health = clamp(bone_health, 0.0, 1.0)

	total_health = clamp((clamp(skin_health, 0.0, 1.0) + bone_health) / 2.0, 0.0, 1.0)

	var final_blood = clamp(human.blood, 0, 100)






	if faulted_player and type != HEALTYPE.PASSIVE and Network.is_host:

		var level: Level = Globals.get_level()
		var gamemode: GamemodeManager = level.gamemode

		if gamemode:
			if human.alive and faulted_player.avatar is Human:
				var cash_reward = clamp(final_blood - initial_blood, 0, 100)
				var reason = ""
				if type == HEALTYPE.STIMULANT and human.id != faulted_player.id:
					cash_reward = 1
					reason = "Boosted " + Globals.get_displayname_by_id(human.id)
				elif human.id == faulted_player.id:
					cash_reward *= 0.5
					reason = "Self care"
				else:
					reason = "Healed " + Globals.get_displayname_by_id(human.id) + "'s " + real_name




func RPC_remote_apply_impulse(remote_id: int, impulse: Vector3, pos: Vector3 = Vector3.ZERO, causal_node_path: NodePath = NodePath("")):
	if !Globals.is_causal_node_valid(remote_id, causal_node_path, self, pos):
		return

	apply_impulse(impulse, pos)

func update_health(data: Array):
	total_health = data[0]
	bleeding = data[1]

func RPC_update_ignited(remote_id: int, value: bool):
	if remote_id != human.id and remote_id != Network.get_host_member_id():
		return

	on_fire = value
	var bones_on_fire: int = 0
	for o_bone: HumanBone in get_parent().get_children():
		if o_bone.on_fire:
			bones_on_fire += 1
	fire_base.emitting = bones_on_fire > 0
	fire_base.amount_ratio = bones_on_fire / 17.0

func _physics_process(delta: float) -> void :
	if !human.authority:
		return

	if disabled and !all_values_disabled:
		center_of_mass_mode = RigidBody3D.CenterOfMassMode.CENTER_OF_MASS_MODE_AUTO
		skin_health = 0.0
		bone_health = 0.0
		total_health = 0.0

	if override_enabled:
		override_enabled = false
		global_position = override_position
		global_rotation = override_rotation


	if fire_duration > 0.0:
		if !on_fire:
			Network.send(0, self, "RPC_update_ignited", [true])

		var mult = 2.5
		if !human.is_grounded:
			mult = 5.0
		fire_duration -= linear_velocity.length() * delta * mult
		if !human.alive:
			fire_duration -= delta * mult * 5.0
	elif on_fire:
		Network.send(0, self, "RPC_update_ignited", [false])


	if impact_damage_timeout == 0 and !human.protected and stored_velocity.length() > 0.1:
		for node in get_colliding_bodies():
			var vel_length = stored_velocity.length()





			if node is Glass:
				if vel_length > 4.0 and impact_damage_timeout == 0:
					impact_damage_timeout += 40
					if node.health == 1:
						RPC_take_damage(Network.steam_id, vel_length / 2.0, HumanBone.DAMAGETYPE.SHARP)
					else:
						RPC_take_damage(Network.steam_id, vel_length / 4.0, HumanBone.DAMAGETYPE.BRUISE)
					Network.send(0, node, "RPC_take_damage")
					Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_glass_small", global_position, Vector3.FORWARD, NodePath(""), self.get_path()])
			elif (node is StaticBody3D or node is TankTrainBody) and node is not SetupBarrier and !node.get_collision_layer_value(16) and !node.get_collision_layer_value(17):
				if vel_length > 8.0 and impact_damage_timeout == 0:
					impact_damage_timeout += 40
					RPC_take_damage(Network.steam_id, vel_length, HumanBone.DAMAGETYPE.BRUISE)
					Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body_intense", global_position, Vector3.FORWARD, NodePath(""), self.get_path()])
				elif vel_length > 4.0 and impact_timeout == 0:
					impact_timeout += 40
					Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body", global_position, Vector3.FORWARD, NodePath(""), self.get_path()])
			elif node is HumanBone and node.get_parent() != self.get_parent():
				pass
	if impact_damage_timeout > 0:
		impact_damage_timeout -= 1
	if impact_timeout > 0:
		impact_timeout -= 1

	stored_velocity = linear_velocity

	if !joint: return


	if (broken or severed or disabled or !human.alive) and !all_motors_disabled:
		all_motors_disabled = true

		joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
		joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
		joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)

		joint.set("angular_motor_x/enabled", false)
		joint.set("angular_motor_y/enabled", false)
		joint.set("angular_motor_z/enabled", false)

		joint.set("angular_limit_x/enabled", true)
		joint.set("angular_limit_y/enabled", true)
		joint.set("angular_limit_z/enabled", true)

func enable_area_collisions(body):
	if body == self: return
	collision_area_enabled = true
	$area_collision_timer.start(3.0)

func disable_area_collisions():
	collision_area_enabled = false
