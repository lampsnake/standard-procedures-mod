extends Weapon

@onready var weapon_cover_open: DynamicAudioPlayer = $weapon_cover_open
@onready var weapon_cover_close: DynamicAudioPlayer = $weapon_cover_close

@onready var cover_point: Marker3D = $cover_point
@onready var belt_1: MeshInstance3D = $weapon_bubenka / belt1
@onready var belt_2: MeshInstance3D = $weapon_bubenka / belt2

var can_toggle_cover: bool = true
var is_cover_raised: bool = false
var is_locked_in: bool = false

var is_belt_visible: bool = false
var active_belt: MeshInstance3D = null

func _enter_tree() -> void :
	do_primary_action.connect(_on_do_primary_action)
	hold_primary_action.connect(_on_hold_primary_action)
	do_secondary_action.connect(_on_do_secondary_action)
	mount_item.connect(_on_mount_item)

func _ready() -> void :
	super ()
	active_belt = belt_1

func _process(delta: float) -> void :
	super (delta)

	is_belt_visible = false
	var magazine = find_attachment("magazine")
	if magazine:
		if magazine.bullets_left > 0:
			is_belt_visible = true
			active_belt.visible = true
		else:
			active_belt.visible = false
	else:
		active_belt.visible = false

func chamber_round(magazine: Item, speed: float = chambering_speed):
	if magazine:
		if magazine.bullets_left == 0:
			var chambering_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
			magazine_empty.play_dynamic()
			chambering_tween.tween_property(anim_slide_manager, slide_anim_parameter_path, 1.0, speed * 0.2).set_ease(Tween.EASE_IN)
			chambering_tween.tween_callback(cycle_round.bind(magazine))
		else:
			var chambering_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
			chambering_tween.tween_property(anim_slide_manager, slide_anim_parameter_path, 1.0, speed * 0.2).set_ease(Tween.EASE_IN)
			chambering_tween.tween_property(anim_slide_manager, slide_anim_parameter_path, 0.0, speed * 0.8).set_ease(Tween.EASE_OUT)
			chambering_tween.tween_callback(cycle_round.bind(magazine))
	else:
		var chambering_tween = create_tween().set_trans(Tween.TRANS_CUBIC)
		chambering_tween.tween_property(anim_slide_manager, slide_anim_parameter_path, 1.0, speed * 0.2).set_ease(Tween.EASE_IN)
		if has_infinite_ammo():
			chambering_tween.tween_property(anim_slide_manager, slide_anim_parameter_path, 0.0, speed * 0.8).set_ease(Tween.EASE_OUT)
		chambering_tween.tween_callback(cycle_round.bind(magazine))

func _on_do_primary_action(main_arm: Arm, off_arm: Arm) -> void :
	if main_arm.human.input_holding_secondary_item_action:
		return

	if bullets_left == 0 or !can_chamber_round or is_cover_raised:
		Network.send(0, self, "RPC_primary_action_sequence", [false, true])
		return

func _on_hold_primary_action(main_arm: Arm, off_arm: Arm) -> void :
	if main_arm.human.input_holding_secondary_item_action:
		return

	if bullets_left == 0 or !can_chamber_round or is_cover_raised:
		return

	Network.send(0, self, "RPC_primary_action_sequence", [bullets_left == max_bullets, false])

func RPC_primary_action_sequence(remote_id: int, spawn_casing: bool, is_empty: bool):
	if Network.get_authority(self) != remote_id:
		return

	if is_empty:
		weapon_empty.play_dynamic()
		return

	if spawn_casing:
		var debris_effect = Globals.get_bullet_casing(bullet_type)
		if !bullet_casing_effect_override.is_empty():
			debris_effect = bullet_casing_effect_override
		if !debris_effect.is_empty():
			Globals.spawn_local_effect(debris_effect, ejection_point.global_position, ejection_point.global_transform.basis.z)

	shoot_round()

	if is_belt_visible:
		belt_1.visible = false
		belt_2.visible = false
		if active_belt == belt_1:
			active_belt = belt_2
		elif active_belt == belt_2:
			active_belt = belt_1
		active_belt.visible = true

	can_chamber_round = false
	var magazine = find_attachment("magazine")
	self.chamber_round(magazine, firing_speed)

func _on_do_secondary_action(main_arm: Arm, off_arm: Arm):
	var magazine = find_attachment("magazine")
	if !magazine: return
	if magazine.bullets_left <= 0: return
	if bullets_left == max_bullets: return
	if !can_chamber_round: return

	if off_arm.queue_sequence_start():
		Network.send(0, self, "RPC_secondary_action_sequence", [off_arm.get_path(), magazine.get_path()])

func RPC_secondary_action_sequence(remote_id: int, off_arm_path: String, magazine_path: String):
	if Network.get_authority(self) != remote_id:
		return

	var off_arm = get_node_or_null(off_arm_path)

	if !off_arm: return

	weapon_charge_back.pitch_scale = 1.0
	weapon_charge_forward.pitch_scale = 1.0

	var saved_offset = holding_aim_offset
	can_chamber_round = false
	off_arm.human.player.start_input_queue_cooldown(chambering_speed + 0.2)
	off_arm.queue_action_callback( func(): holding_aim_offset = holding_offset)
	off_arm.queue_action_travel(rack_point, 0.2)
	off_arm.queue_action_callback(self.chamber_round.bind(get_node_or_null(magazine_path)))
	off_arm.queue_action_callback(weapon_charge_back.play_dynamic)
	off_arm.queue_action_match(rack_point, chambering_speed)
	off_arm.queue_action_callback(weapon_charge_forward.play_dynamic)
	off_arm.queue_action_callback( func(): holding_aim_offset = saved_offset)


func _on_mount_item(main_arm: Arm, off_arm: Arm):
	var magazine = find_attachment("magazine")

	if off_arm.attached_item and is_cover_raised and !is_locked_in:
		insert_magazine(main_arm, off_arm)
	elif !off_arm.attached_item and is_cover_raised and is_locked_in:
		remove_magazine(main_arm, off_arm)
		Network.send(0, self, "RPC_toggle_locked_in", [false])
	elif !off_arm.attached_item and can_toggle_cover:
		can_toggle_cover = false
		off_arm.human.player.start_input_queue_cooldown((chambering_speed / 2.0) + 0.2)
		Network.send(0, self, "RPC_toggle_cover", [off_arm.get_path(), !is_cover_raised])


func RPC_toggle_cover(remote_id: int, off_arm_path: String, value: bool):
	if Network.get_authority(self) != remote_id:
		return

	var off_arm = get_node_or_null(off_arm_path)

	if !off_arm: return

	is_cover_raised = value
	if !is_cover_raised and find_attachment("magazine"):

		RPC_toggle_locked_in(remote_id, true)

	var cover_callback = func():
		var cover_tween = create_tween()
		cover_tween.tween_property(anim_slide_manager, "parameters/cover/blend_position", float(value), chambering_speed / 4.0)

	weapon_charge_back.pitch_scale = 1.2
	weapon_charge_forward.pitch_scale = 1.2

	var saved_offset = holding_aim_offset
	off_arm.queue_action_callback( func(): holding_aim_offset = holding_offset)
	off_arm.queue_action_travel(cover_point, 0.2)
	if is_cover_raised:
		off_arm.queue_action_callback(weapon_cover_open.play_dynamic)
	else:
		off_arm.queue_action_callback(weapon_cover_close.play_dynamic)
	off_arm.queue_action_callback(cover_callback)
	off_arm.queue_action_match(cover_point, chambering_speed / 4.0)
	off_arm.queue_action_callback( func():
		holding_aim_offset = saved_offset
		can_toggle_cover = true)

func RPC_toggle_locked_in(remote_id: int, value: bool):
	if Network.get_authority(self) != remote_id:
		return

	is_locked_in = value
