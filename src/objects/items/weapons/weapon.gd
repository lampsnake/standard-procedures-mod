extends Item
class_name Weapon

@onready var muzzle_point: Marker3D = $muzzle_point
@onready var ejection_point: Marker3D = $ejection_point
@onready var magazine_point: Marker3D = $magazine_point
@onready var rack_point: Marker3D = $rack_point
@onready var shooter: Marker3D = $muzzle_point / shooter
@onready var muzzle_light: OmniLight3D = $muzzle_point / muzzle_light
@onready var crosshair_raycast: RayCast3D = $muzzle_point / crosshair_raycast
@onready var crosshair: Node3D = $muzzle_point / crosshair
@onready var anim_slide: AnimationPlayer = $anim_slide
@onready var anim_slide_manager: AnimationTree = $anim_slide_manager

@onready var weapon_empty: DynamicAudioPlayer = $weapon_empty
@onready var weapon_charge_forward: DynamicAudioPlayer = $weapon_charge_forward
@onready var weapon_charge_back: DynamicAudioPlayer = $weapon_charge_back
@onready var weapon_mag_in: DynamicAudioPlayer = $weapon_mag_in
@onready var weapon_mag_out: DynamicAudioPlayer = $weapon_mag_out
@onready var magazine_empty: DynamicAudioPlayer = $magazine_empty

@export_category("Weapon Settings")
@export var bullet_type: Bullet.TYPE = Bullet.TYPE.INTERMEDIATE_LIGHT
@export var bullet_velocity: float = 100.0
@export var bullet_damage_multiplier: float = 1.0
@export var bullet_spread: float = 0.2
@export var recoil: float = 15.0
@export var firing_speed: float = 0.1:
	get:
		if Globals.fire_rate_mod_enabled and _mod_local_weapon():
			return firing_speed / Globals.mod_values.fire_rate
		return firing_speed
@export var chambering_speed: float = 0.4
@export var mag_insert_speed: float = 0.4
@export var bullets_per_shot: int = 1
@export var valid_magazine_ids: Array[String] = []
@export var muzzle_flash_effect: String = "muzzle_flash_suchka"
@export var slide_anim_parameter_path: String = "parameters/blend_position"
@export var bullet_casing_effect_override: String = ""

var hide_crosshair: bool = false
var can_chamber_round: bool = true
var original_shooter_rotation: Vector3 = Vector3.ZERO
var final_accuracy: float = 0.0

var muzzle_light_tween: Tween


func _ready() -> void :
	super ()
	original_shooter_rotation = shooter.rotation
	crosshair_raycast.add_exception(self)

func _process(delta: float) -> void :
	super (delta)
	final_accuracy = deg_to_rad(bullet_spread)
	if is_instance_valid(anchor_master) and anchor_master is Arm and !zoom_point and Network.is_authority(self):
		var human: Human = anchor_master.human

		if human:
			var mult = 1.0
			if human.input_movement_state == 2 and offhand_point_occupied:
				mult -= 0.2
			if human.input_is_crouching:
				mult -= 0.1
			if human.is_vip and id != "snubnose":
				mult += 4.0
			final_accuracy *= mult
			var centered = use_center_aim(human)
			if centered:
				final_accuracy = 0.0

			if human.input_movement_state == 2:

				if centered:
					var camera: Camera3D = human.player.camera
					crosshair.global_position = camera.project_position(camera.get_viewport().get_visible_rect().get_center(), 5.0)
				elif crosshair_raycast.is_colliding():
					crosshair.global_position = crosshair_raycast.get_collision_point()
				else:
					crosshair.global_position = crosshair_raycast.global_position + (crosshair_raycast.global_transform.basis.y * crosshair_raycast.target_position.y)



				crosshair.visible = true
				crosshair.look_at(human.eyespoint.global_position, Vector3.UP, true)


				var extents = 0.065
				var alpha = final_accuracy
				var b = shooter.global_position.distance_to(crosshair.global_position)
				var c = b / cos(alpha)

				var a = sqrt(pow(c, 2) - pow(b, 2))
				extents += a

				crosshair.get_child(0).position.x = lerp(crosshair.get_child(0).position.x, - extents, delta * 8.0)
				crosshair.get_child(1).position.x = lerp(crosshair.get_child(1).position.x, extents, delta * 8.0)
				crosshair.get_child(2).position.y = lerp(crosshair.get_child(2).position.y, - extents, delta * 8.0)
				crosshair.get_child(3).position.y = lerp(crosshair.get_child(3).position.y, extents, delta * 8.0)
			else:
				crosshair.visible = false
		else:
			crosshair.visible = false
	else:
		crosshair.visible = false
	if Globals.hud_hidden:
		crosshair.visible = false

func chamber_round(magazine: Item, speed: float = chambering_speed):
	pass

func cycle_round(magazine: Item):
	if magazine:
		if magazine.bullets_left > 0:
			magazine.bullets_left -= 1
			if bullets_left < max_bullets:
				bullets_left += 1

	can_chamber_round = true

func has_infinite_ammo() -> bool:
	return Globals.infinite_ammo_enabled and _mod_local_weapon()

func _mod_local_weapon() -> bool:
	return anchor_master is Arm and is_instance_valid(anchor_master.human) and Globals.mod_local_player(anchor_master.human.id) and Network.is_authority(self)

func use_center_aim(human: Human) -> bool:
	return Globals.aim_mod_enabled and _mod_local_weapon() and anchor_master.human == human and is_instance_valid(human.player) and human.player.camera.current

func center_aim_point(human: Human) -> Vector3:
	var camera: Camera3D = human.player.camera
	var center = camera.get_viewport().get_visible_rect().get_center()
	var origin = camera.project_ray_origin(center)
	var target = origin + camera.project_ray_normal(center) * camera.far
	var excluded: Array[RID] = [get_rid()]
	for attachment in attachments:
		excluded.append(attachment.get_rid())
	for bone in human.bones.get_children():
		if bone is CollisionObject3D:
			excluded.append(bone.get_rid())
	# Match Bullet's collision layers and area hits.
	var query = PhysicsRayQueryParameters3D.create(origin, target, 727, excluded)
	query.collide_with_areas = true
	var hit = camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position", target)

func shoot_centered(human: Human, muzzle: Node3D, count: int, alt: bool = false) -> bool:
	if !use_center_aim(human): return false
	var origin = muzzle.global_position
	var forward = origin.direction_to(center_aim_point(human))
	for i in count:
		# Keep the vanilla 5-argument RPC layout (no extra "centered" argument):
		# hosts without the mod reject excess arguments.
		Network.send(1, Globals, "RPC_request_spawn_bullet", [origin, forward, human.player.get_path(), self.get_path(), alt])
	return true

func shoot_round():
	if !is_instance_valid(anchor_master): return

	Globals.spawn_local_effect(muzzle_flash_effect, muzzle_point.global_position, muzzle_point.global_transform.basis.y)
	if muzzle_light_tween:
		if muzzle_light_tween.is_running():
			muzzle_light_tween.stop()
	muzzle_light_tween = get_tree().create_tween().set_ease(Tween.EASE_IN)
	muzzle_light.visible = true
	muzzle_light.light_energy = 1.0
	muzzle_light_tween.tween_property(muzzle_light, "light_energy", 0.0, 0.07)
	muzzle_light_tween.tween_callback( func(): muzzle_light.visible = false)

	var human: Human = anchor_master.human
	if !human: return

	bullets_left -= 1
	if shoot_centered(human, shooter, bullets_per_shot): return
	for i in bullets_per_shot:
		var vel_multi = randf_range(0.9, 1.1)

		shooter.rotation.x = original_shooter_rotation.x + randf_range( - final_accuracy, final_accuracy)
		shooter.rotation.y = original_shooter_rotation.y + randf_range( - final_accuracy, final_accuracy)
		shooter.rotation.z = original_shooter_rotation.z + randf_range( - final_accuracy, final_accuracy)

		if Network.is_authority(self):
			Network.send(1, Globals, "RPC_request_spawn_bullet", [shooter.global_position, shooter.global_transform.basis.y, human.player.get_path(), self.get_path()])

	var mult = 1.0
	if human.input_movement_state == 2 and offhand_point_occupied:
		mult -= 0.2
	if human.input_is_crouching:
		mult -= 0.1


	var force = shooter.global_transform.basis.z * recoil
	force -= shooter.global_transform.basis.y * recoil
	force *= mult

	if Network.is_authority(self):
		apply_impulse(force, Vector3.ZERO)
		if anchor is RigidBody3D:
			anchor.apply_impulse(force, Vector3.ZERO)


func insert_magazine(main_arm: Arm, off_arm: Arm):
	var magazine = find_attachment("magazine")
	var active_arm: Arm = off_arm
	if active_arm.attached_item and magazine == null:
		for item_id in valid_magazine_ids:
			if active_arm.attached_item.id.contains(item_id):
				if active_arm.queue_sequence_start():
					main_arm.human.player.start_input_queue_cooldown(mag_insert_speed + 0.5)

					active_arm.queue_action_travel(magazine_point, mag_insert_speed / 2.0)
					active_arm.queue_action_match(magazine_point, mag_insert_speed / 2.0)
					active_arm.queue_action_callback(Network.send.bind(0, active_arm.attached_item, "RPC_detach", []))


					active_arm.queue_action_match(magazine_point, 0.1)

					if Network.is_authority(self):
						active_arm.queue_action_callback(Network.send.bind(0, active_arm.attached_item, "RPC_attach", [magazine_point.get_path(), self.get_path()]))

					active_arm.queue_action_callback(Network.send.bind(0, weapon_mag_in, "RPC_play_networked", []))
					return true
				break
	return false

func remove_magazine(main_arm: Arm, off_arm: Arm):
	var magazine = find_attachment("magazine")
	var active_arm: Arm = off_arm
	if !active_arm.attached_item and magazine != null:
		if active_arm.queue_sequence_start():
			main_arm.human.player.start_input_queue_cooldown(mag_insert_speed + 0.5)

			active_arm.queue_action_travel(magazine_point, mag_insert_speed / 2.0)
			active_arm.queue_action_match(magazine_point, mag_insert_speed / 2.0)
			active_arm.queue_action_callback(Network.send.bind(0, magazine, "RPC_detach", []))


			active_arm.queue_action_match(magazine_point, 0.1)

			if Network.is_authority(self):
				active_arm.queue_action_callback(Network.send.bind(0, magazine, "RPC_attach", [active_arm.hand.get_path(), active_arm.get_path()]))

			active_arm.queue_action_callback(Network.send.bind(0, weapon_mag_out, "RPC_play_networked", []))
			return true
	return false
