extends "res://scripts/duel/pairs/clutter_walker.gd"
## Age, slots and collision continue in darkness. Walking, turning,
## and attacks do not. No movement is banked while the light is out.
var lit_until := 0.0
var dark_now := false
var lux := 0.0
var beam_goal := Vector3.INF
var lamp_at := Vector3.INF


func _enemy(f: Fighter) -> bool:
	return is_instance_valid(pair) and pair.targetable(f) and super(f)


func seize(_who: Fighter) -> void:
	if not dead:
		pair.note("stilled",origin_id)
		retire()


func _steer(mark: Vector3,dt: float) -> void:
	super(beam_goal if beam_goal.is_finite() else mark,dt)


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pilot) or not pilot.alive or pair.age>=finish_at:
		retire()
		return
	beam_goal = Vector3.INF
	lamp_at = Vector3.INF
	lux = pair.light_at(self)
	if lux<Tuning.f("combo.spotlight_puppet.min_light"):
		if not dark_now:
			pair.note("frozen_prop",origin_id)
		dark_now = true
		return
	if dark_now:
		pair.note("resumed",origin_id)
	dark_now = false
	super(dt*clampf(lux,0.0,1.0))


func paint(out: Array,t: float) -> void:
	if dead:
		return
	super(out,0.0 if dark_now else t)
	var top := global_position+UP*0.74
	for j in 2:
		var d := side*(j-0.5)
		var pull := d*0.51+UP*(0.085*sin(t*6.4+j*PI) if not dark_now else -0.14)
		Ink.line(out,top+d*0.61,global_position+pull,0.038,Ink.BLUE if dark_now else Ink.GOLD,0.74)
	Ink.line(out,top-side*0.38,top+side*0.38,0.072,Ink.BLUE if dark_now else Ink.WHITE,0.77)
	if lamp_at.is_finite() and not dark_now:
		for j in 6:
			var u := fposmod(t*1.76+j/6.0,1.0)
			out.append(VoxelShape.cube(top.lerp(lamp_at,u),0.048,Ink.GOLD,1.03))
