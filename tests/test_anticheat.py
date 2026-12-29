from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
GLOBALS = (ROOT / "src" / "tools" / "autoload" / "globals.gd").read_text(encoding="utf-8")
HUMAN = (ROOT / "src" / "human" / "human.gd").read_text(encoding="utf-8")
AREA = (ROOT / "src" / "tools" / "areas" / "damage_area.gd").read_text(encoding="utf-8")

# Mod RPCs exist; admin/money entry points stay host-only except the guest admin panel.
for name in ("RPC_mod_hello", "RPC_mod_hello_ack", "RPC_mod_give_item"):
    assert f"func {name}(" in GLOBALS, name
assert "func RPC_mod_admin_action(" not in GLOBALS
assert "pending_admin_action" not in GLOBALS
give = GLOBALS.split("func RPC_mod_give_item(", 1)[1].splitlines()[1]
assert "mod_session_active()" in give and "Network.has_member(remote_id)" in give
for name in ("_admin_button_pressed", "_open_admin_menu"):
    first = GLOBALS.split(f"func {name}(", 1)[1].splitlines()[1]
    assert "!mod_game_active()" in first and "return" in first, name
for name in ("_admin_hotkey", "_host_admin_action", "_update_money_mod", "_mod_grant_money"):
    first = GLOBALS.split(f"func {name}(", 1)[1].splitlines()[1]
    assert "!mod_session_active()" in first and "return" in first, name
assert "Input.MOUSE_MODE_CAPTURED if mod_game_active() else Input.MOUSE_MODE_VISIBLE" in GLOBALS
assert 'var admin_id: int = Network.steam_id' in GLOBALS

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
print("OK static anticheat checks")
