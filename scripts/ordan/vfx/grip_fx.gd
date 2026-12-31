extends Node3D
## The hold itself, on whoever an aimed telekinetic bolt has taken by one part of him (social rooms: Knockback._by_part): two
## closed violet rings with a dark heart close round that part and go wherever it goes, and a thin beaded thread runs from
## them to the wand that holds him, until he is let go (CLAUDE.md: telekinesis is closed shapes, held things have a violet rim
## and a faint tether). The bolt's own rings stay where it struck; these are how one sees by what he hangs.
## Drawing only. The referee's Knockback calls hold() every step of the grip; a guest's copy, every snapshot that says so
## (DuelPose "held"). Nobody calls it any more: it opens and goes out.
const Self := preload("res://scripts/ordan/vfx/grip_fx.gd")
const META := &"ord_grip_fx"

var part: VoxelPart
var by: Wizard
var age := 0.0
var idle := 0.0            ## since the last hold()
var out := -1.0            ## since it was let go (< 0: held)
var rings: VoxelShape
var thread: VoxelShape
var r := 0.2


static func hold(p: VoxelPart, from: Wizard) -> void:
	var fx := Fx.current
	if not is_instance_valid(fx) or fx.headless or not is_instance_valid(p) or not is_instance_valid(p.fighter) or not is_instance_valid(from):
		return
	var f := p.fighter
	var was: Variant = f.get_meta(META) if f.has_meta(META) else null
	if is_instance_valid(was) and was.part == p and was.out < 0.0:
		was.idle = 0.0
		return
	var g := Self.new()
	g.name = "GripFx"
	g.part = p
	g.by = from
	f.set_meta(META, g)
	f.get_parent().get_parent().add_child(g)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var look: Dictionary = VfxData.dict("vfx.grip")
	r = maxf(part.half_ext.x, part.half_ext.z) + float(look.clear_m)
	rings = VoxelShape.new()
	thread = VoxelShape.new()
	add_child(rings)
	add_child(thread)
	_process(0.0)


func _process(dt: float) -> void:
	var look: Dictionary = VfxData.dict("vfx.grip")
	age += dt
	idle += dt
	if out >= 0.0:
		out += dt
	elif idle > float(look.let_go_s) or not is_instance_valid(part) or not part.is_inside_tree() or part.severed or not is_instance_valid(by):
		out = 0.0
	if out >= float(look.out_s):
		queue_free()
		return
	var pal := VfxPalette.get_default()
	var gone := clampf(out / float(look.out_s), 0.0, 1.0)
	# It closes on him in a moment, breathes a little while it holds, and springs open when it lets go.
	var close := 1.0 - smoothstep(0.0, float(look.close_s), age)
	var wide := r * (1.0 + 1.4 * close + 0.04 * sin(age * 9.0) + 1.1 * gone)
	var sz := float(look.vox_m)
	var cubes := []
	for k in 2:
		var at := Vector3.UP * (float(look.apart_m) * (k - 0.5) * (1.0 + 2.0 * close))
		var turn := age * (2.2 if k == 0 else -2.2)
		var n := int(TAU * wide / sz)
		for i in n:
			var a := TAU * i / n + turn
			var d := Vector3(cos(a), 0.0, sin(a))
			var lit := i % 6 == 0
			cubes.append(VoxelShape.cube(at + d * wide, sz * (1.3 if lit else 1.0), pal.color("telekinesis", "core" if lit else "body"), float(look.energy), 0.0))
			if i % 2 == 0:
				cubes.append(VoxelShape.cube(at + d * (wide - sz * 1.1), sz, Color(0.07, 0.04, 0.1), 0.0, 0.0))
	rings.set_cubes(cubes)
	rings.set_fade(1.0 - gone)
	if not is_instance_valid(part) or not part.is_inside_tree():
		thread.visible = false
		return
	var on := grasp(part)
	if out < 0.0:
		rings.global_transform = Transform3D(on.basis, on.origin)
	thread.visible = is_instance_valid(by)
	if thread.visible:
		var tip := by.tip()
		# It pays out from the wand to him as the grip closes, and is drawn back when he goes.
		var reach := smoothstep(0.0, float(look.close_s), age) * (1.0 - gone)
		var far := tip.lerp(rings.global_position, reach)
		thread.set_cubes(TetherFx.cord_cubes("telekinesis", far, tip, far.distance_to(tip) * 0.04, 0.35, age, int(age * 12.0), 7, pal))
		thread.global_transform = Transform3D.IDENTITY
		thread.set_fade(1.0 - gone, float(look.thread_k))


## Where it holds him: round the ankle, the wrist or the jaw, else round the middle of the part.
static func grasp(p: VoxelPart) -> Transform3D:
	var n := String(p.part_name)
	var low := 0.68 if n.begins_with("shin") or n.begins_with("forearm") else (0.45 if n == "head" else 0.0)
	var b := p.global_transform.basis.orthonormalized()
	return Transform3D(b, p.global_position + b * Vector3(0.0, -p.half_ext.y * low, 0.0))
