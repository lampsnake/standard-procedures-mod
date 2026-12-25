from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
GLOBALS = (ROOT / "src" / "tools" / "autoload" / "globals.gd").read_text(encoding="utf-8")
HUMAN = (ROOT / "src" / "human" / "human.gd").read_text(encoding="utf-8")
AREA = (ROOT / "src" / "tools" / "areas" / "damage_area.gd").read_text(encoding="utf-8")

# Vanilla 1.0.8 host autobans after 8 add_suspicion() calls; an unknown RPC method
# on the host counts. Custom mod RPCs may only be sent after the host confirms it has the mod.
assert "func _mod_host_is_modded() -> bool:" in GLOBALS
assert 'Network.send(host_id, self, "RPC_mod_hello", [])' in GLOBALS
hostmod = GLOBALS[GLOBALS.index("func _mod_host_is_modded("):GLOBALS.index("func RPC_mod_hello(")]
assert 'pending_admin_action_name = ""' in hostmod
assert "func RPC_mod_hello(remote_id: int) -> void:" in GLOBALS
assert 'Network.send(remote_id, self, "RPC_mod_host_present", [])' in GLOBALS
assert "func RPC_mod_host_present(remote_id: int) -> void:" in GLOBALS
assert "mod_host_id = remote_id" in GLOBALS
money = GLOBALS[GLOBALS.index("func _update_money_mod("):GLOBALS.index("func RPC_mod_request_money(")]
assert 'if _mod_host_is_modded() and Time.get_ticks_msec() >= money_mod_next_request_ms:' in money
assert 'Network.send(1, self, "RPC_mod_request_money", [])' in money
admin = GLOBALS[GLOBALS.index("func _admin_request_action("):GLOBALS.index("func RPC_mod_admin_action(")]
assert "elif _mod_host_is_modded():" in admin
assert 'Network.send(1, self, "RPC_mod_admin_action", [target_id, action])' in admin
assert "pending_admin_action_name = action" in admin
assert 'if pending_admin_action_name != "":' in GLOBALS
assert 'Network.send(1, self, "RPC_mod_admin_action", [pending_admin_action_target, pending_admin_action_name])' in GLOBALS

# Unarmed punch: no object/effect spawner RPCs from a guest (1.0.8 host counts them as suspicion).
bash = HUMAN[HUMAN.index("func start_bash_action("):HUMAN.index("func reset_blindfire(")]
assert 'Globals.get_object("damage_area").instantiate()' in bash
assert "Globals.main.world.object_spawner.add_child(damage_area)" in bash
assert 'Globals.spawn_object("damage_area")' not in bash
assert 'Globals.spawn_effect("impact_body_intense"' not in AREA
assert 'Globals.spawn_local_effect("impact_body_intense"' in AREA
assert "Globals.remove_object(self)" not in AREA
assert "queue_free()" in AREA[AREA.index("func _on_destroy_timer_timeout"):]
# Hand bone as causal node lets remote clients accept the damage/impulse from a non-host.
assert "var causal_path: NodePath = owner_body.get_path() if owner_body else NodePath(\"\")" in AREA
assert "RPC_take_damage\", [player_damage * damage_multiplier, HumanBone.DAMAGETYPE.BRUISE, owner_player.get_path(), 2, causal_path]" in AREA
assert "RPC_remote_apply_impulse\", [owner_body.linear_velocity * 16.0 * force_multiplier, body.global_position - owner_body.global_position, causal_path]" in AREA
assert "RPC_remote_apply_impulse\", [owner_body.linear_velocity * 4.0 * force_multiplier, body.global_position - owner_body.global_position, causal_path]" in AREA
print("OK anticheat-safe mod RPCs")
