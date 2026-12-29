"""Static and headless checks for the glass-break action and Bonebreaker kick."""
import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GLOBALS = (ROOT / "src/tools/autoload/globals.gd").read_text(encoding="utf-8")
LEG = (ROOT / "src/human/leg_manager.gd").read_text(encoding="utf-8")

assert '"glass_break": KEY_NONE' in GLOBALS
assert '"bonebreaker_enabled": KEY_NONE' in GLOBALS
assert '"glass_break": "Разбить все стёкла"' in GLOBALS
assert '"bonebreaker_enabled": "Костолом"' in GLOBALS
assert '"glass_break"' in GLOBALS[GLOBALS.index('"Физика":'):GLOBALS.index('"Наблюдение":')]
assert "func _break_all_glass()" in GLOBALS
assert "func _host_break_all_glass(" in GLOBALS
assert "func _guest_break_all_glass(" in GLOBALS
assert "func RPC_mod_break_glass(" in GLOBALS
assert "func mod_bonebreaker_active(" in GLOBALS
assert "func mod_limb_bones(" in GLOBALS
assert 'get_nodes_in_group("Glass")' in GLOBALS
assert 'Network.send(0, node, "RPC_destroy")' in GLOBALS
assert "mod_glass_next[requester_id] = time + 3.0" in GLOBALS
assert '"RPC_mod_break_glass"' in GLOBALS

kick = LEG[LEG.index("func kick_process("):]
assert "Globals.mod_bonebreaker_active(human.id)" in kick
assert "Globals.mod_limb_bones(body.human)" in kick
assert 'RPC_take_damage", [100.0, HumanBone.DAMAGETYPE.TRAUMA, faulted_path, 1, foot.get_path()]' in kick
branch = kick[kick.index("if Globals.mod_bonebreaker_active"):kick.index("elif human.kick_fatigue < 0.5:")]
assert "RPC_apply_velocity" not in branch and "RPC_remote_apply_impulse" not in branch and "RPC_stun" not in branch

script = """extends Node
var time = 10.0
var mod_glass_next = {}
var mod_host_has_mod = false
var bonebreaker_enabled = false
var messages = []
class FakeNetwork:
	var is_host = true
	var steam_id = 7
	var lobby_members = [7, 8]
	var sent = []
	func has_member(id): return lobby_members.has(id)
	func send(target, node, method, args = []):
		sent.append([target, node, method, args])
		if method == "RPC_destroy":
			node.destroyed = true
			node.health = 0
		elif method == "RPC_take_damage":
			node.health -= 1
var Network = FakeNetwork.new()
class FakeHuman extends Node3D:
	var bones
class FakeGlass extends Node:
	var health = 4
	var mesh_instance = Node3D.new()
	var destroyed = false
	func _init(): add_to_group("Glass")
func _mod_message(text): messages.append(text)
func mod_game_active(): return true
func mod_session_active(): return Network.is_host
func mod_local_player(player_id): return player_id == Network.steam_id and mod_game_active()
"""
script += GLOBALS[GLOBALS.index("func _break_all_glass"):GLOBALS.index("func _profile_path")]
script += """
func run():
	var a = FakeGlass.new(); a.health = 4; add_child(a)
	var b = FakeGlass.new(); b.health = 0; add_child(b)
	var c = FakeGlass.new(); c.health = 2; c.mesh_instance.visible = false; add_child(c)
	assert(_host_break_all_glass(7) == 1)
	assert(a.destroyed and !b.destroyed and !c.destroyed)
	assert(Network.sent.size() == 1 and Network.sent[0][2] == "RPC_destroy")
	assert(_host_break_all_glass(7) == 0)
	time += 3.1
	a.health = 0
	assert(_host_break_all_glass(7) == 0)
	var d = FakeGlass.new(); d.health = 1; add_child(d)
	assert(_host_break_all_glass(7) == 1 and d.destroyed)
	Network.sent.clear()
	RPC_mod_break_glass(99)
	assert(Network.sent.is_empty())
	var e = FakeGlass.new(); e.health = 1; add_child(e)
	time += 3.1
	RPC_mod_break_glass(8)
	assert(Network.sent.size() == 1)
	Network.is_host = false
	Network.sent.clear()
	mod_host_has_mod = false
	var f = FakeGlass.new(); f.health = 2; add_child(f)
	_break_all_glass()
	assert(Network.sent.size() == 2 and Network.sent[0][2] == "RPC_take_damage" and f.health == 0)
	var g = FakeGlass.new(); g.health = 1; add_child(g)
	Network.sent.clear()
	mod_host_has_mod = true
	_break_all_glass()
	assert(Network.sent.size() == 1 and Network.sent[0][0] == 1 and Network.sent[0][2] == "RPC_mod_break_glass")
	Network.is_host = true
	g.health = 0
	Network.sent.clear()
	_break_all_glass()
	assert(Network.sent.size() == 0)
	var human = FakeHuman.new()
	var bones = Node3D.new(); bones.name = "bones"; human.add_child(bones)
	human.bones = bones
	for bone_name in ["upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R", "thigh_L", "thigh_R", "shin_L", "shin_R", "head"]:
		var bone = Node3D.new(); bone.name = bone_name; bones.add_child(bone)
	assert(mod_limb_bones(human).size() == 8)
	bonebreaker_enabled = true
	assert(mod_bonebreaker_active(7) and !mod_bonebreaker_active(8))
	bonebreaker_enabled = false
	assert(!mod_bonebreaker_active(7))
	print("OK glass + bonebreaker")
	get_tree().quit(0)
"""
script = re.sub(r"(?m)^\tassert\((.*)\)$", lambda m: '\tif !(' + m[1] + '): push_error(' + repr(m[1]) + ')', script)
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)
    (path / "test.gd").write_text("""extends SceneTree
func _initialize():
	var node = load("node.gd").new()
	root.add_child(node)
	node.run.call_deferred()
	create_timer(3).timeout.connect(quit.bind(1))
""", encoding="utf-8")
    (path / "node.gd").write_text(script, encoding="utf-8")
    engine = Path(os.environ.get("GDRE_TOOLS") or ROOT / ".tools/gdre/gdre_tools.exe").resolve()
    result = subprocess.run([engine, "--headless", "--script", path / "test.gd"], cwd=path, capture_output=True, timeout=20)
    output = (result.stdout + result.stderr).decode("utf-8", "replace")
    assert result.returncode == 0 and "OK glass + bonebreaker" in output and "ERROR:" not in output, output
    print("OK glass + bonebreaker")
