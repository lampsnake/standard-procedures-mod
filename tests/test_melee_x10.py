from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required; disable PYTHONOPTIMIZE")

ROOT = Path(__file__).resolve().parent.parent
GLOBALS = (ROOT / "src" / "tools" / "autoload" / "globals.gd").read_text(encoding="utf-8")
MELEE = (ROOT / "src" / "objects" / "items" / "melee" / "melee.gd").read_text(encoding="utf-8")
LEG = (ROOT / "src" / "human" / "leg_manager.gd").read_text(encoding="utf-8")
DAMAGE_AREA = (ROOT / "src" / "tools" / "areas" / "damage_area.gd").read_text(encoding="utf-8")

# Toggle: End key, off by default. Knockback is x10, HP damage stays vanilla (x1).
assert "const MELEE_FORCE_MULTIPLIER: float = 10.0" in GLOBALS
assert "const MELEE_DAMAGE_MULTIPLIER: float = 1.0" in GLOBALS
assert "var melee_mod_enabled: bool = false" in GLOBALS
assert "var melee_mod_key_was_down: bool = false" in GLOBALS
assert "var end_down = Input.is_key_pressed(KEY_END)" in GLOBALS
assert "if end_down and !melee_mod_key_was_down:" in GLOBALS
assert "melee_mod_enabled = !melee_mod_enabled" in GLOBALS
assert "● End - удар x10" in GLOBALS
any_cheat = next(line for line in GLOBALS.splitlines() if "var any_cheat: bool =" in line)
assert "melee_mod_enabled" in any_cheat
assert 'cheat_indicator_melee.add_theme_color_override("font_color", active_color if melee_mod_enabled else inactive_color)' in GLOBALS
assert "func get_melee_force_multiplier() -> float:" in GLOBALS
assert "return MELEE_FORCE_MULTIPLIER if melee_mod_enabled else 1.0" in GLOBALS
assert "func get_melee_damage_multiplier() -> float:" in GLOBALS
assert "return MELEE_DAMAGE_MULTIPLIER if melee_mod_enabled else 1.0" in GLOBALS

# Melee weapons: knockback x10, damage vanilla.
assert "var force_multiplier: float = Globals.get_melee_force_multiplier()" in MELEE
assert "var damage_multiplier: float = Globals.get_melee_damage_multiplier()" in MELEE
assert "var final_damage = damage * linear_velocity.length() * damage_multiplier" in MELEE
assert MELEE.count("linear_velocity * knockback * force_multiplier") == 2
assert "damage * linear_velocity.length() * damage_multiplier" in MELEE
assert MELEE.count("damage * linear_velocity.length() * damage_multiplier") >= 3
assert "clamp(roundi(damage * linear_velocity.length() * damage_multiplier), 0, body.health)" in MELEE

# Kick: knockback x10, damage vanilla.
assert "var force_multiplier: float = Globals.get_melee_force_multiplier()" in LEG
assert "var damage_multiplier: float = Globals.get_melee_damage_multiplier()" in LEG
assert "var human_damage = 1.0 * damage_multiplier" in LEG
assert "var env_damage = 8.0 * damage_multiplier" in LEG
assert "const OBJECT_KICK_MULTIPLIER: float = 10.0" in LEG
assert "var env_knockback = OBJECT_KICK_MULTIPLIER" in LEG
assert "linear_velocity * 0.1 * force_multiplier" in LEG
assert "linear_velocity * 12.0 * force_multiplier" in LEG
assert "linear_velocity * 8.0 * force_multiplier" in LEG
assert "linear_velocity * 30.0 * OBJECT_KICK_MULTIPLIER" in LEG
kick = LEG[LEG.index("func kick_process("):]
assert kick.count("force_multiplier") >= 4

# Unarmed punch (DamageArea spawned by Human.start_bash_action): knockback x10, damage vanilla.
assert "var force_multiplier: float = Globals.get_melee_force_multiplier()" in DAMAGE_AREA
assert "var damage_multiplier: float = Globals.get_melee_damage_multiplier()" in DAMAGE_AREA
assert "owner_body.linear_velocity * 16.0 * force_multiplier" in DAMAGE_AREA
assert "player_damage * damage_multiplier" in DAMAGE_AREA
assert "owner_body.linear_velocity * 4.0 * force_multiplier" in DAMAGE_AREA
assert "environment_damage * damage_multiplier" in DAMAGE_AREA
print("OK melee weapons + kick + punch: knockback x10, vanilla damage")
