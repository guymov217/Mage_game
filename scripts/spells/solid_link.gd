class_name SolidLink
extends RefCounted
## The spell effects' one door to the solid-matter sweep (SolidPieces) and the fighters it strikes, with no compile-time
## tie to them: SpellFx and BurstFx are loaded by the pure effect suites (tests/data/test_vfx_*.gd, run by
## tests/run_suites.gd with no autoloads), and a typed SolidPieces / Fighter there pulled the whole fighter chain
## (Fighter, Knockback, Fx: the Data, Sfx and Save autoloads) into their compile and failed it (integration fix round 1).
## SolidPieces registers itself here (its _ready / _exit_tree); with none in the scene every query answers "no solid
## matter" and the effects keep their drawn plans, as before.

## Registered by SolidPieces with the sweep. Static spell queries are scene-side,
## so an effect suite with no scene can still compile without the game's autoloads.
static var physics: Variant = null    # the SpellPhysics script
static var current: Node = null      # the SolidPieces in the scene (SolidPieces.current), or null
static var combat: Node = null       # the scene's Combat (Combat.current), or null: its fighters
## Who draws a wound's impact dust (HitChips._dust) instead of Fx's soft puff: Callable(at: Vector3, normal: Vector3,
## n: int, tint: Color, school: String). VfxDirector sets it while it is in the scene; empty: Fx's puff.
static var dust_hook := Callable()


static func physics_on() -> bool:
	return physics != null and physics.on()


## The scene's SolidPieces when it is live (in the tree), else null.
static func live() -> Node:
	if current != null and is_instance_valid(current) and current.is_inside_tree():
		return current
	return null


## The wizards in the scene (Combat's fighters, in their order there: SolidPieces.fighters()).
static func fighters() -> Array:
	var out := []
	if combat != null and is_instance_valid(combat):
		for f: Variant in combat.get("fighters"):
			if is_fighter(f):
				out.append(f)
	return out


## True when `x` is a Fighter (its script, or one it extends, is the global class Fighter).
static func is_fighter(x: Variant) -> bool:
	return is_global(x, &"Fighter")


## True when `x` is a node whose script, or one it extends, is the global class `cname` (Fighter, Breakable, VoxelPart).
static func is_global(x: Variant, cname: StringName) -> bool:
	if not (x is Node) or not is_instance_valid(x):
		return false
	var s: Script = (x as Node).get_script()
	while s != null:
		if s.get_global_name() == cname:
			return true
		s = s.get_base_script()
	return false
