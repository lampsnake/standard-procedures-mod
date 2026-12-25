extends Weapon

@export var automatic: bool = true

func _enter_tree() -> void :
	do_primary_action.connect(_on_do_primary_action)
	hold_primary_action.connect(_on_hold_primary_action)
	do_secondary_action.connect(_on_do_secondary_action)
	mount_item.connect(_on_mount_item)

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

	if bullets_left == 0 or !can_chamber_round:
		Network.send(0, self, "RPC_primary_action_sequence", [false, true])
		return

	if !automatic:
		Network.send(0, self, "RPC_primary_action_sequence", [bullets_left == max_bullets, false])

func _on_hold_primary_action(main_arm: Arm, off_arm: Arm) -> void :
	if main_arm.human.input_holding_secondary_item_action:
		return

	if bullets_left == 0 or !can_chamber_round:
		return

	if automatic:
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

	var off_arm: Arm = get_node_or_null(off_arm_path)

	if !off_arm: return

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
	insert_magazine(main_arm, off_arm)
	remove_magazine(main_arm, off_arm)
