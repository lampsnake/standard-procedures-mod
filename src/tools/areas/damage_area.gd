extends Area3D
class_name DamageArea

@onready var collision_shape_3d: CollisionShape3D = $CollisionShape3D
@onready var destroy_timer: Timer = $destroy_timer

@export var instakill: bool = false
@export var player_damage: float = 1.0
@export var environment_damage: float = 10.0
@export var max_unique_targets: int = 1

var owner_player: Player = null
var owner_body: RigidBody3D = null
var hit_bodies: Array = []
var exempt_bodies: Array = []

func initialize(radius: float, duration: float):
	if radius == 0.0:
		collision_shape_3d.queue_free()
	else:
		collision_shape_3d.shape.radius = radius

	destroy_timer.start(duration)

func _physics_process(delta: float) -> void :
	if owner_body:
		global_transform = owner_body.global_transform
	if is_instance_valid(collision_shape_3d):
		pass


func _on_body_entered(body: Node3D) -> void :
	if !Network.is_authority(self): return
	if !hit_bodies.has(body) and hit_bodies.size() < max_unique_targets and !exempt_bodies.has(body):
		hit_bodies.append(body)
		var force_multiplier: float = Globals.get_melee_force_multiplier(owner_player.id, "punch") if is_instance_valid(owner_player) else 1.0
		var damage_multiplier: float = Globals.get_melee_damage_multiplier()
		var causal_path: NodePath = owner_body.get_path() if owner_body else NodePath("")

		if body is HumanBone:
			if owner_body:
				Network.send(Network.get_authority(body), body, "RPC_remote_apply_impulse", [owner_body.linear_velocity * 16.0 * force_multiplier, body.global_position - owner_body.global_position, causal_path])
			Network.send(0, body, "RPC_take_damage", [player_damage * damage_multiplier, HumanBone.DAMAGETYPE.BRUISE, owner_player.get_path(), 2, causal_path])
			Globals.spawn_local_effect("impact_body_intense", global_position, Vector3.FORWARD)
		elif body is PhysicsObject:
			if owner_body:
				Network.send(Network.get_authority(body), body, "RPC_remote_apply_impulse", [owner_body.linear_velocity * 4.0 * force_multiplier, body.global_position - owner_body.global_position, causal_path])
			Network.send(0, body, "RPC_take_damage", [environment_damage * damage_multiplier])

func _on_destroy_timer_timeout() -> void :
	queue_free()
