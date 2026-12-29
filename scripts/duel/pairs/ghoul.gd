extends "res://scripts/duel/pairs/marrow_claws.gd"
## A fresh ticket belongs to the blood subject only. The red sinew
## pays for speed from the frame's own remaining health every step.
var next_drop := 0.0


func _send(dir: Vector3,part: float) -> void:
	var p := throw_body("blood",budget*part,_arrive,_dart,ev.tip,dir,float(cfg.speed_mps))
	if p==null:
		return
	p.kind = "cut"
	p.g = 0.0
	p.g_after = 0.0
	p.hits = p.bounces+1
	p.mass_kg = float(Grammar.element("blood").mass)*part
	p.wet = float(Grammar.element("blood").wet)
	p.can_sever = false
	note("launched",p.id)


func _dart(_t: float,_v: float) -> Array:
	var out := []
	for i in 11:
		var at := Vector3.FORWARD*(0.34-0.069*i)
		var rad := 0.049+0.095*sin(i*PI/11.0)
		out.append(VoxelShape.cube(at,rad,CRIMSON,0.15))
		if i>3:
			for s: float in [-1.0,1.0]:
				out.append(VoxelShape.cube(at+UP*rad*s*0.78,0.041,PALE,0.0))
	return out


func run_speed() -> float:
	return super()*Tuning.f("combo.ghoul.speed_mult")


func on_surface(hit: Dictionary,_k: float) -> void:
	rouse(hit.at+hit.normal*0.07)


func _open(q: Dictionary) -> void:
	if spec.form=="raise":
		var near_ := feet_point()+flat_aim().cross(UP)*1.04
		if rouse(near_)!=null:
			return
	super(q)


func _beat_guard(body: Guard,dt: float) -> void:
	if not body.used_hand:
		body.hp -= Tuning.f("combo.ghoul.bleed_hp_s")*dt
		if body.hp<=0.0:
			body.retire()
			note("bled_out")
			return
	if age>=next_drop:
		next_drop = age+0.118
		var a := body.global_position+UP*0.84
		fling(a,-body.face*0.71,0.052,CRIMSON,0.0,0.64)
		for c: Node in home._alive():
			if c!=self and not c.retired and "fire" in [c.spec.subject,c.spec.payload]:
				c.water(a,0.59)
		for f: Fighter in others():
			var p := brushes(f,a,0.64)
			if is_instance_valid(p) and body.clear_to(p.global_position) and Matter.douse_part(p):
				note("doused",p)
	super(body,dt)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	for body: Guard in guards.duplicate():
		if body.gap(at)<=r:
			body.hp -= Tuning.f("necromancy.skeleton_J")*0.74
			if body.hp<=0.0:
				body.retire()
			note("conducted")


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school!="life" or not is_instance_valid(casting_arm()):
		return
	close_price(at,r,"sealed")
	if told.has("sealed"):
		if spec.form=="beam" and ev.held_fn.is_valid():
			var pen := ev.held_fn.get_object() as Caster
			if pen!=null and pen.beam_state().get("ev")==ev:
				pen.beam_state().clear()
		retire()


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	super(out,body,hands)
	var torso := body.global_position+UP*body.growth*1.11
	var side := body.face.cross(UP)
	for i: int in hands.size():
		var s := -1.0 if i==0 else 1.0
		var shoulder := torso+side*s*0.21*body.growth
		Anatomy.bone(out,shoulder,hands[i],0.061*body.growth,CRIMSON)
		var knee := torso+body.growth*(side*s*0.16-UP*0.64+body.face*(0.13+sin(body.stride)*s*0.13))
		Anatomy.bone(out,knee,shoulder,0.069*body.growth,CRIMSON)
	for i in 13:
		var d := Vector3.RIGHT.rotated(UP,i*TAU/13.0)
		out.append(VoxelShape.cube(torso+d*0.24*body.growth,0.069*body.growth,CRIMSON,0.19))


func _wall_art(out: Array,at: Vector3,across: Vector3,t: float,primed: bool) -> void:
	var h := 0.23 if primed else 1.52
	for i in 5:
		var strand := at+across*(i-2)*0.201
		var knot := strand+UP*h
		var end := strand+UP*h*(0.18+0.12*sin(i+t*1.9))
		Anatomy.bone(out,knot,end,0.068,CRIMSON)
		Anatomy.bone(out,end,end-UP*0.22+across*0.08,0.081)
