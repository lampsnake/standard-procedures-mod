extends Node3D
class_name AttachmentUnderbarrel

@onready var weapon: Weapon = $".."
@onready var shooter: Node3D = $shooter
@onready var chamber: MeshInstance3D = $chamber
@onready var weapon_empty: DynamicAudioPlayer = $weapon_empty
@onready var weapon_mag_in: DynamicAudioPlayer = $weapon_mag_in

@export var bullet_type: Bullet.TYPE = Bullet.TYPE.GRENADE
@export var bullet_velocity: float = 50.0
@export var bullet_damage_multiplier: float = 1.0
@export var recoil: float = 7.0
@export var mag_insert_speed: float = 0.4
@export var bullets_per_shot: int = 1
@export var valid_magazine_ids: Array[String] = ["vog_grenade"]
@export var muzzle_flash_effect: String = "muzzle_flash_rg"
@export var active_round_model: Mesh = null
@export var ejects_casings: bool = false

@export var hand_rotation_x: float = PI / 4
@export var hand_rotation_y: float = PI / 6

var has_round: bool = false

func _ready() -> void :
	weapon.do_primary_action.connect(_on_do_primary_action)
	weapon.mount_item.connect(_on_mount_item)

func _on_do_primary_action(main_arm: Arm, off_arm: Arm) -> void :
	if !main_arm.human.input_holding_secondary_item_action:
		return

	Network.send(0, self, "RPC_primary_action_sequence", [ejects_casings, !has_round])

func RPC_primary_action_sequence(_remote_id: int, spawn_casing: bool, is_empty: bool) -> void :
	if !weapon.offhand_point_occupied:
		return

	if is_empty:
		weapon_empty.play_dynamic()
		return

	if spawn_casing:
		var debris_effect = Globals.get_bullet_casing(bullet_type)
		if !debris_effect.is_empty():
			Globals.spawn_local_effect(debris_effect, shooter.global_position, shooter.global_transform.basis.z)

	shoot_round()

@onready var original_shooter_rotation: Vector3 = shooter.rotation
func shoot_round() -> void :
	Globals.spawn_local_effect(muzzle_flash_effect, global_position, global_transform.basis.y)

	var human: Human = weapon.anchor_master.human
	if !human: return

	has_round = false
	chamber.mesh = null
	if weapon.shoot_centered(human, shooter, bullets_per_shot, true): return

	var final_accuracy: float = weapon.final_accuracy
	for i in bullets_per_shot:
		var vel_multi = randf_range(0.9, 1.1)
		shooter.rotation.x = original_shooter_rotation.x + randf_range( - final_accuracy, final_accuracy)
		shooter.rotation.y = original_shooter_rotation.y + randf_range( - final_accuracy, final_accuracy)
		shooter.rotation.z = original_shooter_rotation.z + randf_range( - final_accuracy, final_accuracy)

		if Network.is_authority(self):
			Network.send(1, Globals, "RPC_request_spawn_bullet", [shooter.global_position, shooter.global_transform.basis.y, human.player.get_path(), weapon.get_path(), true])

	var mult = 1.0
	if human.input_movement_state == 2 and weapon.offhand_point_occupied:
		mult -= 0.2
	if human.input_is_crouching:
		mult -= 0.1

	var force = (shooter.global_transform.basis.z * recoil - shooter.global_transform.basis.y * recoil) * mult
	if Network.is_authority(self):
		weapon.apply_impulse(force, Vector3.ZERO)
		if weapon.anchor is RigidBody3D:
			weapon.anchor.apply_impulse(force, Vector3.ZERO)

func insert_magazine(main_arm: Arm, off_arm: Arm) -> bool:
	if off_arm.attached_item and !has_round:
		for item_id in valid_magazine_ids:
			if off_arm.attached_item.id.contains(item_id):
				if off_arm.queue_sequence_start():
					off_arm.human.player.start_input_queue_cooldown(mag_insert_speed)
					off_arm.queue_action_callback( func():
						main_arm.hand_rotation.x += hand_rotation_x
						main_arm.hand_rotation.y += hand_rotation_y
					)
					off_arm.queue_action_travel(shooter, mag_insert_speed)
					off_arm.queue_action_callback( func():
						Network.send(0, self, "RPC_load_ammo", [off_arm.attached_item.get_path()])
					, mag_insert_speed)
					off_arm.queue_action_match(shooter, mag_insert_speed)
					off_arm.queue_action_callback( func():
						main_arm.hand_rotation.x -= hand_rotation_x
						main_arm.hand_rotation.y -= hand_rotation_y
					)

					return true
				break
	return false

func RPC_load_ammo(_remote_id: int, magazine_path: String):
	var magazine: Item = get_node(magazine_path)
	magazine.bullets_left -= 1

	has_round = true
	chamber.mesh = active_round_model
	weapon_mag_in.play_dynamic()

func _on_mount_item(main_arm: Arm, off_arm: Arm) -> void :
	if !has_round:
		insert_magazine(main_arm, off_arm)
