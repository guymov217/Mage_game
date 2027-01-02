extends Node3D
## One special physical thing of a social map (Guy, 31 Dec 2026). Extend it in scripts/ordan/maps/things/<kind>.gd, name it in
## map_things.gd, give it its switch in party.fun: docs/tech/map_things.md. The board (map_things.gd) owns its state, its clock,
## its triggers and its row on the wire; the thing says what it is made of, how it moves and whom it touches.
##
## It never keeps time or counts frames: everything it shows and does is a function of `age` (seconds since it was set off) and of
## its row (blow, seat, extra), so that a guest who comes in the middle sees what everybody sees.
enum { READY, LOOSE, ACTIVE, SPENT }
const Shell := preload("res://scripts/ordan/maps/thing_shell.gd")
const Cells := preload("res://scripts/ordan/maps/thing_cells.gd")

var board: Node3D             # map_things.gd
var kind := ""
var number := 0               # its kind's number on the wire
var state := READY
var due := 0.0                # ACTIVE: when it is over. SPENT: when it may stand again
var blow := Vector3.ZERO      # which way (flat) and how fast (m/s) came what set it off
var seat := -1                # who set it off with his body (or whose spell), -1: nobody knows
var extra := 0.0              # one number of its own, set in `armed` (0 to extra_most)
var extra_most := 255.0
var shells: Array = []        # thing_shell.gd
var room := Vector3(2, 2, 2)  # the box that must be empty before it stands again, its foot on the floor
var marks := true             # its danger area is drawn on the floor by the base (danger_mark.gd)
var tail_s := 4.0             # drawn for so long after it is over (what still rolls and settles)
var drawn := false
# the host's own
var first_t := -INF           # the last spell's first blow
var sum_J := 0.0
var retry_t := 0.0


# ------------------------------------------------------------------------------- what a thing says about itself

## Its solids (add_shell) and, where `drawn`, its look. The same solids in the same order on every machine.
func build() -> void:
	pass


## From the first touch to the ruin, seconds. The same on every machine for the same row.
func play_s() -> float:
	return 1.0


## The host, just before it goes: the last moment to choose `extra` from the hit {by, at, normal, incoming, f, speed, part}.
func armed(_hit: Dictionary) -> void:
	pass


## The host: he who set it off with his body, at the first touch. Nothing here: he falls at its foot. board.hold carries him.
func took(_f: Fighter, _hit: Dictionary) -> void:
	pass


## Everywhere: where its parts and its solids are at `age` (LOOSE and READY: 0).
func pose(_age: float) -> void:
	pass


## The host only, every physics step while it plays: whom it lifts, pushes, fells (board.hold, release, push).
func step(_age: float, _dt: float) -> void:
	pass


## The host only, every step after the round is over while it still plays (`last`: its age at the step before): what comes down
## now must not come down on somebody and stand in him. Move him aside; no blow, no fall.
func aftermath(_age: float, _last: float, _dt: float) -> void:
	pass


## The host only, every step of the fight for its tail after it is over: what still lies there and settles.
func settle(_age: float, _dt: float) -> void:
	pass


## The host only, once, as it is over.
func ended() -> void:
	pass


## Where it is drawn, every frame while it plays and for tail_s after.
func draw(_age: float) -> void:
	pass


## Everywhere, once: it came loose, went off, is a ruin, stands again. `old` is what this machine knew before: a guest who comes
## late goes from READY to anything.
func look(_state: int, _old: int) -> void:
	pass


## Where it is not safe now: [{at, r}] a disc, {at, r, inner} a ring, {from, to, r} a strip. Bots leave it, nobody returns in it.
func danger(_age: float) -> Array:
	return []


## A bolt or a burst of `school` touched it (before its blow is weighed): water, ice or fire may answer it. True: it is dealt with.
func spelled(_school: String, _slot: int, _at: Vector3, _heat: float) -> bool:
	return false


## The host, once, for each man it still holds as the round ends (the hold goes no further): he is let go, clear of its solids.
func let_go(f: Fighter) -> void:
	board.release(f)


## The held man pressed a key and is off, the way of `dir`.
func freed(_f: Fighter, _dir: Vector3) -> void:
	pass


## Where the thing that carries a man is at `age`, in the world (board.hold).
func carrier(_age: float) -> Transform3D:
	return global_transform


## Voxels out of it where a blow landed: by default out of every thing_cells.gd it has.
func bite(at: Vector3, J: float, _dir: Vector3) -> void:
	for c: Node in find_children("*", "MultiMeshInstance3D", true, false):
		if c is Cells and (c as Cells).visible:
			(c as Cells).carve(at, bite_m(J))


# ------------------------------------------------------------------------------------------------- for its use

static func bite_m(J: float) -> float:
	var c: Array = Tuning.value("party.things").bite_m
	return clampf(float(c[0]) * sqrt(maxf(J, 0.0)), float(c[1]), float(c[2]))


## A solid at `at` in the thing's own frame, of one of Breakable.KINDS (its sound, dust and chips).
func add_shell(shape: Shape3D, at: Transform3D, matter := "stone") -> Breakable:
	var b := Shell.make_for(self, board.court, shape, global_transform * at, matter)
	b.set_meta(&"home", at)
	shells.append(b)
	return b


static func box(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func drum(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return s


## The unit way of the blow along the floor, and the machine's own answer where there was none.
func way() -> Vector3:
	return blow.normalized() if blow.length() > 0.01 else global_basis.z.slide(Vector3.UP).normalized()


func strength() -> float:
	return blow.length()


func stand(on: bool) -> void:
	for b: Variant in shells:
		if is_instance_valid(b):
			b.stand(on)


func mend() -> void:
	for c: Node in find_children("*", "MultiMeshInstance3D", true, false):
		if c is Cells:
			(c as Cells).mend()
