class_name GrownBody
extends Node
## A man drawn larger or smaller AS ONE: limbs, robe, hat, wand and the book in his hand about the point he stands on, so he gets taller and
## not only thicker. His bones, his walk and his joints stay his own; a shot at the drawn head of a grown man still meets it
## (SolidPieces.sweep), and his own camera steps back with him (MagisterCam). Whoever changes his weight (measure_body.gd) asks for it.
static var live := 0      # how many there are (SolidPieces.sweep asks no further while there is none)
var f: Fighter
var goal := 1.0
var k := 1.0
var v := 0.0


static func start(who: Fighter, to: float) -> void:
	if who is Creature or not is_instance_valid(who.torso):
		return
	var g := who.get_node_or_null("GrownBody") as GrownBody
	if g == null:
		g = GrownBody.new()
		g.name = "GrownBody"
		g.f = who
		g.process_priority = -10      # (before the parts are drawn in this frame)
		who.add_child(g)
	g.goal = to


static func stop(who: Fighter) -> void:
	start(who, 1.0)


func _enter_tree() -> void:
	live += 1


func _physics_process(dt: float) -> void:
	# (A spring: he shoots up, a little too far, and settles.)
	v += ((goal - k) * Tuning.f("wizard.grow_spring") - v * Tuning.f("wizard.grow_damp")) * dt
	k = maxf(0.2, k + v * dt)
	if goal == 1.0 and absf(k - 1.0) < 0.01 and absf(v) < 0.1:
		_plain()
		queue_free()
		set_physics_process(false)
		set_process(false)
		return
	f.draw_grow = k
	_frame()


func _process(_dt: float) -> void:
	_frame()


func _frame() -> void:
	if not is_instance_valid(f.torso):
		return
	var at := f.torso.get_global_transform_interpolated().origin
	var low := f.ground_level
	if f.state != "stand":
		low = INF
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed:
				var b := p.global_basis
				low = minf(low, p.global_position.y - Vector3(b.x.y, b.y.y, b.z.y).abs().dot(p.half_ext))
	var foot := Vector3(at.x, low, at.z)
	f.draw_frame = Transform3D(Basis.from_scale(Vector3.ONE * k), foot * (1.0 - k))


func _plain() -> void:
	if is_instance_valid(f):
		f.draw_grow = 1.0
		f.draw_frame = Transform3D()


func _exit_tree() -> void:
	live -= 1
	_plain()
