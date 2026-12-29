extends Node3D
class_name Leg

@onready var human: Human = $".."

@export var other_leg: Leg
@export var ik: SkeletonIK3D
@export var ik_base: Marker3D
@export var ik_target: Marker3D
@export var ik_magnet: Marker3D
@export var shin: HumanBone
@export var foot: HumanBone
@export var step_shapecast: ShapeCast3D
@export var leg_shapecast: ShapeCast3D
@export var kick_shapecast: ShapeCast3D
@export var direction_multiplier: int = 0

@export var step_curve: Curve

var swing_offset: float = -15

var swing_angle = 0.0
var foot_lift = 0.0

var ik_base_rotation_target = Vector3.ZERO
var ik_target_position_target = Vector3.ZERO

var stepped = false

var kick_tween: Tween = null
var kick_progress: float = 0.0
var kick_hit: bool = false

func _ready() -> void :
	await human.ready
	for bone: HumanBone in human.bones.get_children():
		kick_shapecast.add_exception(bone)

func _physics_process(delta: float) -> void :
	if !ik_target.global_transform.is_finite():
		ik_target.global_transform = Transform3D.IDENTITY
	if !ik_magnet.global_transform.is_finite():
		ik_magnet.global_transform = Transform3D.IDENTITY
	if !ik_base.global_transform.is_finite():
		ik_base.global_transform = Transform3D.IDENTITY

	if !human.authority: return

	step_shapecast.target_position.z = 0.1 + abs(human.forward_height_difference)

	leg_shapecast.global_position = foot.global_position
	leg_shapecast.global_position.y = human.hips.global_position.y

	ik_magnet.position.z = ik_target.position.z / 2.0
	ik.magnet = ik.to_local(ik_magnet.global_position)

	ik_base_rotation_target = Vector3.ZERO
	ik_target_position_target = Vector3.ZERO

	if is_zero_approx(kick_progress):
		match human.current_state:
			Human.STATE.BOUND:
				bound_process(delta)
			Human.STATE.STANDING:
				standing_process(delta)
			Human.STATE.CROUCHING:
				crouching_process(delta)
			Human.STATE.GETTING_UP:
				getting_up_process(delta)
			Human.STATE.FALLING:
				falling_process(delta)
			Human.STATE.INCAPACITATED:
				pass
	else:
		kick_process(delta)


	if leg_shapecast.is_colliding() and other_leg.leg_shapecast.is_colliding():
		var self_offset = leg_shapecast.get_collision_point(0).y - leg_shapecast.global_position.y
		var other_offset = other_leg.leg_shapecast.get_collision_point(0).y - other_leg.leg_shapecast.global_position.y
		var diff = self_offset - other_offset

		ik_target_position_target.z += diff * 0.8

	var lerp_speed = clamp(delta * human.consciousness * human.motion_multiplier * 24.0, 0.0, 1.0)
	var b1 = ik_base.transform.basis.orthonormalized()
	var b2 = Basis.from_euler(ik_base_rotation_target)
	if b1.is_finite() and b2.is_finite():
		ik_base.rotation = b1.slerp(b2, lerp_speed).get_euler()
	if ik_target_position_target.is_finite():
		ik_target.position = lerp(ik_target.position, ik_target_position_target, lerp_speed)

	if human.current_state == Human.STATE.STANDING and !human.is_ragdoll and !human.is_stunned:
		if !stepped and step_shapecast.is_colliding():
			stepped = true
			var sfx: DynamicAudioPlayer = foot.get_node("bandit_footstep_sfx")
			if human.player:
				if human.team == 2:
					sfx = foot.get_node("police_footstep_sfx")
			if step_shapecast.get_collider(0) is GrassSpawner:
				sfx = foot.get_node("grass_footstep_sfx")
			var vol = (human.speed - 2.5) * 24.0
			Network.send(0, sfx, "RPC_play_networked", [vol])
		elif stepped and !step_shapecast.is_colliding():
			stepped = false
	else:
		stepped = false

	if !ik_target.global_transform.is_finite():
		ik_target.global_transform = Transform3D.IDENTITY
	if !ik_magnet.global_transform.is_finite():
		ik_magnet.global_transform = Transform3D.IDENTITY
	if !ik_base.global_transform.is_finite():
		ik_base.global_transform = Transform3D.IDENTITY

func kick():
	Network.send(0, human.kick_sfx, "RPC_play_networked")

	if kick_tween:
		kick_tween.stop()
	kick_tween = create_tween().set_trans(Tween.TRANS_QUAD)

	kick_tween.tween_callback( func():
		kick_hit = false
		kick_shapecast.enabled = true)
	kick_tween.tween_property(self, "kick_progress", 1.0, 0.2 + human.kick_fatigue).set_ease(Tween.EASE_IN)
	kick_tween.tween_property(self, "kick_progress", 0.0, 0.4).set_ease(Tween.EASE_OUT)
	kick_tween.tween_callback( func(): kick_shapecast.enabled = false)

func kick_process(delta):
	ik_target.global_rotation = ik_base.global_rotation

	swing_angle = kick_progress
	if !is_zero_approx(human.kick_fatigue):
		swing_angle *= - (human.kick_fatigue - 1.0) + 0.25
	foot_lift = remap(kick_progress, 0.0, 1.0, -1.0, 3.0)

	ik_target_position_target.z = - clamp(abs(foot_lift), 0.33, 1.0)
	ik_target_position_target.y = 0.0


	ik_base_rotation_target.x = swing_angle * (PI / 1.5)

	if kick_shapecast.is_colliding() and Util.is_in_range(kick_progress, 0.5, 1.0) and !kick_hit:
		kick_hit = true

		var body = kick_shapecast.get_collider(0)
		var impact_position = kick_shapecast.get_collision_point(0)
		var impact_normal = kick_shapecast.get_collision_normal(0)
		var force_multiplier: float = Globals.get_melee_force_multiplier(human.id, "kick_human")
		var damage_multiplier: float = Globals.get_melee_damage_multiplier()
		var linear_velocity = foot.linear_velocity + Vector3(0.0, 3.0, 0.0)
		var human_damage = 1.0 * damage_multiplier
		var env_damage = 8.0 * damage_multiplier
		var env_knockback = Globals.get_melee_force_multiplier(human.id, "kick_object")

		if body is HumanBone:
			var faulted_player: Player = null
			if human.player:
				faulted_player = human.player

			if Globals.mod_bonebreaker_active(human.id) and is_instance_valid(body.human) and body.human != human:
				var faulted_path: String = faulted_player.get_path() if faulted_player else ""
				for limb in Globals.mod_limb_bones(body.human):
					Network.send(0, limb, "RPC_take_damage", [100.0, HumanBone.DAMAGETYPE.TRAUMA, faulted_path, 1, foot.get_path()])
				Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body_intense", impact_position, impact_normal, NodePath(""), foot.get_path()])
			elif human.kick_fatigue < 0.5:
				Network.send(0, body, "RPC_take_damage", [human_damage, HumanBone.DAMAGETYPE.BRUISE, faulted_player.get_path(), 2, foot.get_path()])
				Network.send(0, body.human, "RPC_apply_velocity", [linear_velocity * 0.1 * force_multiplier, foot.get_path()])
				Network.send(0, body.human, "RPC_stun", [0.5])
				Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * 12.0 * force_multiplier, body.global_position - impact_position, foot.get_path()])
				Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body_intense", impact_position, impact_normal, NodePath(""), foot.get_path()])
			else:
				Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * 8.0 * force_multiplier, body.global_position - impact_position, foot.get_path()])
				Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body", impact_position, impact_normal, NodePath(""), foot.get_path()])

		elif body is Glass:
			Globals.remote_progress_achievement(human.id, "anti_object_task_force", "object_damage", 2)
			Network.send(0, body, "RPC_take_damage")

			Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_glass_small", impact_position, impact_normal, NodePath(""), foot.get_path()])
		elif body is PhysicsObject:
			if body.id == "door_body":
				Network.send(0, body.get_node("break_sfx"), "RPC_play_networked")
				Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * 30.0 * env_knockback, impact_position - body.global_position, foot.get_path()])
			if body.pushable:
				Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * env_knockback * body.mass, impact_position - body.global_position, foot.get_path()])
			else:
				Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * env_knockback / 2.0, impact_position - body.global_position, foot.get_path()])
			if body.can_take_bullet_damage or body.can_take_environmental_damage:
				var achievement_damage: int = clamp(roundi(env_damage), 0, body.health)
				if achievement_damage > 0:
					Globals.remote_progress_achievement(human.id, "anti_object_task_force", "object_damage", achievement_damage)
				Network.send(0, body, "RPC_take_damage", [env_damage, impact_position, impact_normal])

			Network.send(1, Globals, "RPC_request_spawn_effect", [body.on_impact_effect, impact_position, impact_normal, NodePath(""), foot.get_path()])
		else:
			Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_body", impact_position, impact_normal, NodePath(""), foot.get_path()])

func bound_process(delta):
	ik_target.global_rotation = ik_base.global_rotation
	ik_target.rotate_object_local(Vector3(1, 0, 0), -2.2)

	ik_base_rotation_target.x = -0.6
	ik_target_position_target.z = -0.4

func standing_process(delta):
	ik_target.global_rotation = ik_base.global_rotation

	if !human.is_moving and human.forward_facing_offset <= 0.2:
		var lerp_speed: float = clamp(delta * 8.0, 0.0, 1.0)
		swing_angle = lerp(swing_angle, 0.0, lerp_speed)
		foot_lift = lerp(foot_lift, 0.0, lerp_speed)
	elif direction_multiplier == 1:

		swing_angle = (human.swing_curve.sample(human.reversed_motion_time) * (PI / 2.0)) * human.leg_swing_multiplier
		foot_lift = - (step_curve.sample(human.reversed_motion_time) - 1.0) * human.foot_lift_multiplier * (abs(human.forward_height_difference) + 1.0)
	else:
		swing_angle = (human.swing_curve.sample(human.motion_time) * (PI / 2.0)) * human.leg_swing_multiplier
		foot_lift = step_curve.sample(human.motion_time) * human.foot_lift_multiplier * (abs(human.forward_height_difference) + 1.0)

	foot_lift = clamp(foot_lift, 0.0, 0.666)
	ik_target_position_target.z = (foot_lift) - 1.0
	ik_target_position_target.y = 0.0

	ik_base_rotation_target.y = swing_angle * human.lerp_input_dir.x
	ik_base_rotation_target.x = swing_angle * human.lerp_input_dir.z + deg_to_rad(swing_offset - 3.0)

func crouching_process(delta):
	ik_target.global_rotation = ik_base.global_rotation

	if !human.is_moving:
		var lerp_speed: float = clamp(delta * 8.0, 0.0, 1.0)
		swing_angle = lerp(swing_angle, 0.0, lerp_speed)
		foot_lift = lerp(foot_lift, 0.0, lerp_speed)
	elif direction_multiplier == 1:

		swing_angle = (human.swing_curve.sample(human.reversed_motion_time) * (PI / 2.0)) * human.leg_swing_multiplier
		foot_lift = abs(step_curve.sample(human.motion_time) - 1.0) * human.foot_lift_multiplier
	else:
		swing_angle = (human.swing_curve.sample(human.motion_time) * (PI / 2.0)) * human.leg_swing_multiplier
		foot_lift = step_curve.sample(human.motion_time) * human.foot_lift_multiplier

	foot_lift = clamp(foot_lift, 0.0, 0.666)
	ik_target_position_target.z = ((foot_lift) - 1.0) * 0.7
	ik_target_position_target.y = 0.0

	ik_base_rotation_target.y = swing_angle * human.lerp_input_dir.x * 0.7
	ik_base_rotation_target.x = swing_angle * human.lerp_input_dir.z + deg_to_rad(swing_offset)


func falling_process(delta):
	ik_target.global_rotation = ik_base.global_rotation
	ik_base_rotation_target.z = deg_to_rad(3.0) * - direction_multiplier
	ik_base_rotation_target.x = deg_to_rad(3.0)
	ik_base_rotation_target.y = deg_to_rad(3.0) * - direction_multiplier

	ik_base_rotation_target += human.angular_velocity

	ik_target_position_target.z = -0.8

func getting_up_process(delta):
	ik_target.global_rotation = ik_base.global_rotation
	ik_target_position_target.z = -0.7

	ik_base_rotation_target.x = clamp(deg_to_rad(360.0) * human.stability_direction * 0.4, -1.2, 1.2)

func crawling_belly_process(delta):
	ik_target.global_rotation = ik_base.global_rotation
	ik_target.global_transform = ik_target.global_transform.rotated_local(Vector3(1, 0, 0), - PI / 4.0)

	if !human.is_moving:
		swing_angle = 0.0
	elif direction_multiplier == 1:

		swing_angle = (human.swing_curve.sample(human.reversed_motion_time) * (PI / 2.0))
	else:
		swing_angle = (human.swing_curve.sample(human.motion_time) * (PI / 2.0))

	ik_target_position_target.z = -0.75 + swing_angle * 0.1
	ik_target_position_target.y = -0.5 + swing_angle * 0.1
	ik_target_position_target.x = 0.3 * direction_multiplier

	ik_base_rotation_target.x = PI / 3.0
	ik_base_rotation_target.y = deg_to_rad(15) * direction_multiplier
	ik_base_rotation_target.z = deg_to_rad(5) * direction_multiplier

func crawling_back_process(delta):
	ik_target.global_rotation = ik_base.global_rotation
	ik_target.global_transform = ik_target.global_transform.rotated_local(Vector3(1, 0, 0), - PI / 2.0)

	if !human.is_moving:
		swing_angle = 0.0
	elif direction_multiplier == 1:

		swing_angle = (human.swing_curve.sample(human.reversed_motion_time) * (PI / 2.0))
	else:
		swing_angle = (human.swing_curve.sample(human.motion_time) * (PI / 2.0))

	ik_target_position_target.z = -0.75 + swing_angle * 0.1


	ik_base_rotation_target.x = - deg_to_rad(16.0) + swing_angle / 12.0
	ik_base_rotation_target.y = - deg_to_rad(10) * direction_multiplier
	ik_base_rotation_target.z = - deg_to_rad(10) * direction_multiplier
