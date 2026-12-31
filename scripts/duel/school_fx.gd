extends RefCounted
## Presentation only. The court owns every cue so a round change removes
## the visuals along with the underlying simulation.
const Impact := preload("res://scripts/duel/school_impact.gd")
const Missile := preload("res://scripts/duel/school_missile.gd")
const Surf := preload("res://scripts/duel/surf_fx.gd")


## A friends' room listens here for what the other machines must see too (friends_magic.gd).
static var heard := Callable()


static func mark(court: Node3D, at: Vector3, id: String, duration: float, part: Node3D = null, offset := Vector3.ZERO) -> void:
	if heard.is_valid():
		heard.call(court, at, id, duration, part, offset)
	var fx: Variant = Impact.play(court, at, id, "", duration, 0.55)
	if fx != null:
		fx.follow = part
		fx.drift = offset


static func patch(court: Node3D, kind: String, start: Vector3, end: Vector3, radius: float, duration: float) -> void:
	Surf.patch(court, kind, start, end, radius, duration)
