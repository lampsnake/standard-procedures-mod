extends Item
class_name Melee

@onready var hurtcast: ShapeCast3D = $hurtcast
@onready var swing_sfx: DynamicAudioPlayer = $swing_sfx
@onready var woosh_sfx: DynamicAudioPlayer = $woosh_sfx

@export_category("Melee Stats")
@export var damage: float = 1.0
@export var deft: float = 16.0
@export var knockback: float = 4.0
@export var bounceback: float = 2.0
@export var swing_duration: float = 0.5
@export var swing_rest_duration: float = 0.5
@export var damage_speed_threshold: float = 4.0
@export var damage_type: HumanBone.DAMAGETYPE = HumanBone.DAMAGETYPE.BRUISE
@export var damage_effect: String = "impact_body_intense"
@export_category("Melee Hold Settings")
@export var swing_rotation_offset: Vector3 = Vector3.ZERO
@export var y_extent_angle: float = 1.0
@export var upper_x_extent_angle: float = 1.0
@export var lower_x_extent_angle: float = 1.0
@export var left_extents: float = 0.3
@export var right_extents: float = -0.3
@export var up_extents: float = 0.3
@export var down_extents: float = -0.3
@export var forward_extents: float = 0.3
@export var back_extents: float = -0.3

var swing_tween: Tween
var is_swinging: bool = false
var is_resting: bool = false
var is_active: bool = false
var held_direction: Vector2 = Vector2.ZERO
var saved_held_direction: Vector2 = Vector2.ZERO
var speed_ratio: float = 0.0
var minimum_speed: float = 1.0

func _physics_process(delta: float) -> void :
	super (delta)

	is_active = !held_direction.is_zero_approx()

	var speed: float = linear_velocity.length()
	speed_ratio = speed / damage_speed_threshold
	if speed >= damage_speed_threshold and is_active:

		hurtcast.enabled = true
		is_swinging = true
		if hurtcast.is_colliding() and !is_resting:
			hurtcast_body_entered(hurtcast.get_collider(0), hurtcast.get_collision_point(0), hurtcast.get_collision_normal(0))
	else:
		hurtcast.enabled = false
		is_swinging = false

	if speed > minimum_speed and is_active:
		if woosh_sfx.stream_paused:
			woosh_sfx.stream_paused = false
		woosh_sfx.pitch_scale = speed_ratio
	else:
		if !woosh_sfx.stream_paused:
			woosh_sfx.stream_paused = true




























func interupt_swing():
	if swing_tween:
		swing_tween.stop()
	swing_tween = create_tween()

	held_direction = saved_held_direction
	is_resting = true
	swing_tween.tween_callback( func(): is_resting = false).set_delay(swing_rest_duration)

func hurtcast_body_entered(body: Node3D, impact_position: Vector3, impact_normal: Vector3):
	if !Network.is_authority(self): return

	var owner_human: Human = null
	if anchor_master is Arm:
		owner_human = anchor_master.human
	if !owner_human: return

	var force_multiplier: float = Globals.get_melee_force_multiplier(owner_human.id, "melee")
	var damage_multiplier: float = Globals.get_melee_damage_multiplier()
	var do_bounceback: bool = false
	if body is HumanBone:
		if body.human != owner_human:
			var final_damage = damage * linear_velocity.length() * damage_multiplier
			var faulted_player: Player = null
			if anchor_master.human.player:
				faulted_player = anchor_master.human.player
			Network.send(0, body, "RPC_take_damage", [final_damage, damage_type, faulted_player.get_path(), 2, self.get_path()])
			Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * knockback * force_multiplier, body.global_position - impact_position, self.get_path()])
			if bounceback > 0.0:
				do_bounceback = true
				if anchor is HumanBone:
					anchor.apply_impulse( - linear_velocity * bounceback, impact_position - body.global_position)
			Network.send(1, Globals, "RPC_request_spawn_effect", [damage_effect, impact_position, impact_normal, NodePath(""), self.get_path()])

			if body.armor > 0.0:
				Network.send(1, Globals, "RPC_request_spawn_effect", ["bullet_impact_sparks", impact_position, impact_normal, NodePath(""), self.get_path()])
			else:
				Network.send(1, Globals, "RPC_request_spawn_effect", [damage_effect, impact_position, impact_normal, NodePath(""), self.get_path()])

				var r = randi_range(0, 2)
				for i in r:
					var ro: float = 50
					var rx: float = randf_range( - ro, ro)
					var ry: float = randf_range( - ro, ro)
					var rz: float = randf_range( - ro, ro)
					Network.send(1, Globals, "RPC_request_spawn_effect", ["blood_splatter", impact_position, linear_velocity + Vector3(rx, ry, rz).normalized(), NodePath(""), self.get_path()])

	elif body is Glass:
		Globals.progress_achievement("anti_object_task_force", "object_damage", 2)
		Network.send(0, body, "RPC_take_damage")
		Network.send(1, Globals, "RPC_request_spawn_effect", ["impact_glass_small", impact_position, impact_normal, NodePath(""), self.get_path()])
	elif body is PhysicsObject:
		if bounceback > 0.0:
			do_bounceback = true
			if anchor is HumanBone:
				anchor.apply_impulse( - linear_velocity * bounceback, impact_position - body.global_position)
		Network.send(0, body, "RPC_remote_apply_impulse", [linear_velocity * knockback * force_multiplier, impact_position - body.global_position, self.get_path()])
		if body.can_take_bullet_damage or body.can_take_environmental_damage:
			var achievement_damage: int = clamp(roundi(damage * linear_velocity.length() * damage_multiplier), 0, body.health)
			if achievement_damage > 0:
				Globals.progress_achievement("anti_object_task_force", "object_damage", achievement_damage)
			Network.send(0, body, "RPC_take_damage", [damage * linear_velocity.length() * damage_multiplier, impact_position, impact_normal])

		var parent_path = ""
		if body.shoot_effect_parented:
			parent_path = body.get_path()
		if body is Melee or body is Shield:
			Network.send(1, Globals, "RPC_request_spawn_effect", ["bullet_impact_armor", impact_position, impact_normal, parent_path, self.get_path()])
		elif body.on_shoot_effect.is_empty():
			Network.send(1, Globals, "RPC_request_spawn_effect", ["bullet_impact_sparks", impact_position, impact_normal, parent_path, self.get_path()])
		else:
			if body.shoot_effect_is_along_normal:
				Network.send(1, Globals, "RPC_request_spawn_effect", [body.on_shoot_effect, impact_position, impact_normal, parent_path, self.get_path()])
			else:
				Network.send(1, Globals, "RPC_request_spawn_effect", [body.on_shoot_effect, impact_position, - linear_velocity.normalized(), parent_path, self.get_path()])
	elif body is Item:
		if bounceback > 0.0:
			do_bounceback = true
			if anchor is HumanBone:
				anchor.apply_impulse( - linear_velocity * bounceback, impact_position - body.global_position)
		Network.send(1, Globals, "RPC_request_spawn_effect", ["bullet_impact_sparks", impact_position, impact_normal, NodePath(""), self.get_path()])
	else:
		if bounceback > 0.0:
			do_bounceback = true
			if anchor is HumanBone:
				anchor.apply_impulse( - linear_velocity * bounceback, impact_position - body.global_position)
		Network.send(1, Globals, "RPC_request_spawn_effect", ["bullet_impact_sparks", impact_position, impact_normal, NodePath(""), self.get_path()])

	if do_bounceback:
		interupt_swing()
