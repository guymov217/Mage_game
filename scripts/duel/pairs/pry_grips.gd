extends RefCounted
## Each owner releases its own grip. A frost lock, rooted boot, stone,
## cocoon, clothing pin, active burn or control immunity never belongs here.
const Grip := preload("res://scripts/duel/pairs/grip.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const OldAI := preload("res://scripts/creatures/creature_ai.gd")
const HANDS := ["backstop", "catcher", "emberhold", "fire_grasp", "ossuary", "snatch", "talons"]
const LINKS := ["hook_line", "snatch_hand", "undertow", "whiplash_pivot"]


static func _grasp(n: Node) -> bool:
	if n is Grip:
		if not is_instance_valid(n.pair):
			return false
		return String(n.pair.get_script().resource_path).get_file().get_basename() in HANDS
	var script: Script = n.get_script()
	# The ankle grip is an inner class of Undertow.
	return script != null and (script.resource_path.get_file().get_basename() in LINKS \
		or (n.get_parent() != null and n.get_parent().get_script() != null \
		and String(n.get_parent().get_script().resource_path).ends_with("/undertow.gd")))


static func leave(c: Node, holder: Fighter) -> bool:
	if not is_instance_valid(holder) or not holder.holding is Dictionary:
		return false
	var grip: Dictionary = holder.holding
	if not grip.has("extra") or not grip.has("joint") or not grip.has("limb") or not grip.has("target"):
		return false
	Social.new(c.court).let_go(holder)
	return true


static func leech(a: Creature, f: Fighter) -> bool:
	if a.model_id != "mana_leech" or not bool(a.memory.get("attached", false)):
		return false
	if is_instance_valid(a.brain) and a.brain.has_method(&"_let_go"):
		var p: VoxelPart = a.brain.get("latched_part")
		if not is_instance_valid(p) or p.fighter != f:
			return false
		a.brain.call(&"_let_go", "pried")
		return true
	if is_instance_valid(a.director) and a.director.wizard.f == f:
		OldAI._unlatch(a)
		return true
	return false


static func free_person(c: Node, f: Fighter) -> int:
	if not is_instance_valid(f) or not f.alive:
		return 0
	var count := 0
	var holder := f.grabbed_by as Fighter
	if is_instance_valid(holder) and holder.holding is Dictionary:
		var hand: Dictionary = holder.holding
		if hand.get("target") is Dictionary and hand.target.get("f") == f and hand.get("limb") == null and leave(c, holder):
			count += 1
	if is_instance_valid(Knockback.current) and Knockback.current.pry_grip(f):
		count += 1
	for trap: Node in c.get_tree().get_nodes_in_group(&"pry_hangs"):
		if is_instance_valid(trap) and trap.pry_hang(f):
			count += 1
	for g: Node in c.get_tree().get_nodes_in_group(&"pair_grips"):
		if is_instance_valid(g) and _grasp(g) and g.get("f") == f and not g.get("done") and g.has_method(&"release"):
			g.release("rescued")
			count += 1
	for other: Node in c.home._alive():
		if other == c or other.retired:
			continue
		if other.has_method(&"pry_grip") and other.pry_grip(f):
			count += 1
	var spells: Node = c.court.get_node_or_null("DuelSpells")
	if spells != null:
		for mix: Node in spells.get_children():
			if not mix is Mix or mix.kind not in ["whiplash", "hook", "arm_lock", "burning_hem", "undertow", "vise", "cyclone", "talons"]:
				continue
			for g: Dictionary in mix.grips:
				if g.f == f and float(g.end) > mix.age:
					var left := float(g.end) - float(mix.age)
					g.end = mix.age - 0.01
					if mix.kind in ["talons", "vise"] and f.slow_factor <= 0.001 and absf(f.slow_timer - left) < 0.066 and not RuneTrap.has_status(f, "rooted"):
						f.slow_timer = 0.0
					count += 1
	for body: Fighter in c.others():
		if body is Creature and leech(body, f):
			count += 1
	return count
