class_name HitEvent
extends RefCounted
## CONTRACT: a spell (or its debris) touching a body or a prop. Spells never subtract "hit points": they hand the
## physics layer a hit described the way Wrecksmith describes a weapon blow (kind + momentum), and the voxels decide.
## Emitted by spell executors on the host; replayed on guests from the host's message.

var caster_id: int = -1            ## peer / wizard id
var spell_name: String = ""
var school: String = ""
var kind: String = "blunt"         ## cut, stab, blunt, burn, push
var point: Vector3 = Vector3.ZERO  ## world contact point
var normal: Vector3 = Vector3.UP
var velocity: Vector3 = Vector3.ZERO   ## of the missile at contact
var edge: Vector3 = Vector3.ZERO   ## a cut's edge line (world): the cut plane holds it and the velocity; ZERO: across the way it flies
var mass_kg: float = 0.0           ## momentum = mass x speed sets the depth, exactly like a weapon
var radius_m: float = 0.0          ## > 0 for area hits (bursts, explosions)
var heat: float = 0.0              ## adds to the material's temperature (-1 freezes, +1 ignites)
var wet: float = 0.0
var charge_e: float = 0.0
var target_path: NodePath = NodePath()   ## the body part or prop hit, if any
var part: String = ""              ## body part name ("arm_r_lower", "head"...) when a wizard is hit
var can_sever: bool = true         ## traps break but never sever; one spell severs at most one part (head included)
var time: float = 0.0              ## host time (for the 150 ms rewind checks)


func momentum() -> float:
	return mass_kg * velocity.length()


func to_dict() -> Dictionary:
	return {"caster": caster_id, "spell": spell_name, "school": school, "kind": kind, "point": [point.x, point.y, point.z],
		"normal": [normal.x, normal.y, normal.z], "vel": [velocity.x, velocity.y, velocity.z], "edge": [edge.x, edge.y, edge.z], "mass": mass_kg, "radius": radius_m,
		"heat": heat, "wet": wet, "charge": charge_e, "target": String(target_path), "part": part, "sever": can_sever, "t": time}
