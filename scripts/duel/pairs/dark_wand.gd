extends "res://scripts/duel/pairs/bound_night.gd"
## The binding cuts the light supply, not the hand, input or recognizer.
## The force wall has one physical intercept, shared by every column.
const Gate := preload("res://scripts/duel/pairs/dust_gate.gd")
const TAG := &"dark_wand"
var _spent := false
var _exposed := false


func bolt() -> void:
	var p := throw_body("shadow",budget,_arrived.bind(1.0),_wisp,ev.tip,ev.aim_dir,by_size("wisp_mps"))
	if p!=null:
		Wisp.launch(self,p)


func _wisp(t: float,speed: float) -> Array:
	var out := Night.wisp(t,speed,look,"arcane",_quiet)
	for i in 9:
		var u := i/8.0
		var a := TAU*u+(0.0 if _quiet else t*2.8)
		var at := Vector3(cos(a),sin(a),0)*0.14+Vector3.FORWARD*0.17
		out.append(VoxelShape.cube(at,0.072,DARK[1] if i%2==0 else WHITE,0.0))
	return out


func wall() -> void:
	posts = row(int(cfg.wall_n),float(cfg.wall_half_m))
	if posts.is_empty():
		return
	for foot: Vector3 in posts:
		_bloom(foot+UP,float(cfg.wall_hit_m),"wall",float(cfg.arm_s))
	Gate.new().bind(self)
	cue("mud_out",posts[posts.size()/2])


func crossed(p: SolidPieces.Piece,at: Vector3) -> bool:
	if retired or _spent or age<float(cfg.arm_s) or not p.in_flight():
		return false
	_spent = true
	var normal := -p.vel.normalized()
	court.solid.cut_at_curtain(p,at,normal)
	splash(at,normal,14,1.69,0.064,[DARK[0],DARK[1],WHITE],0.06)
	note("stopped",p.get_instance_id())
	return true


func tell(f: Fighter,p: VoxelPart) -> void:
	if knots.has(f.get_instance_id()):
		return
	if f is Creature:
		# A creature has no trace. Recoil and a visible band travel with
		# the actual limb for a short beat, without disabling its moves.
		knots[f.get_instance_id()] = {"id":f.get_instance_id(),"f":f,"p":p,"end":age+0.58,"born":age,"owners":[]}
		note("darkened",f.get_instance_id())
		return
	var cs: Caster = home.room.hand(f.slot)
	if not is_instance_valid(cs) or not is_instance_valid(cs.wizard) or cs.wizard.f!=f:
		return
	var w := cs.wizard
	if w.has_meta(TAG) or not is_instance_valid(w.held_wand()):
		return
	var side := w.wand_side()
	if not f.arm.has(side):
		return
	var fore: VoxelPart = f.arm[side].fore
	if not is_instance_valid(fore) or fore.missing or fore.severed:
		return
	var actors := [w]
	if is_instance_valid(cs.input) and is_instance_valid(cs.input.cam) and is_instance_valid(cs.input.cam.overlay):
		actors.append(cs.input.cam.overlay)
	for actor: Node in actors:
		actor.set_meta(TAG,get_instance_id())
	w._update_glow()
	var time := Tuning.f("combo.dark_wand.s") * clampf(spec.power,0.52,1.0)
	knots[f.get_instance_id()] = {"id":f.get_instance_id(),"f":f,"p":fore,"end":age+time,"born":age,
		"owners":actors,"w":w,"held":w.held_wand(),"side":side}
	note("darkened",f.get_instance_id())


func keep(q: Dictionary) -> bool:
	if q.f is Creature:
		return true
	return is_instance_valid(q.w) and q.w.get_meta(TAG,-1)==get_instance_id() and q.w.wand_side()==q.side and is_instance_valid(q.held) and q.w.held_wand()==q.held


func unwind(q: Dictionary) -> void:
	for actor: Node in q.owners:
		if is_instance_valid(actor) and actor.get_meta(TAG,-1)==get_instance_id():
			actor.remove_meta(TAG)
			if actor is Wizard and actor.is_inside_tree() and is_instance_valid(actor.f):
				actor._update_glow()
			elif actor is RuneCrosshair:
				actor.queue_redraw()


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="light" and not trap.is_empty() and (trap.at as Vector3).distance_to(at)<=r+float(trap.r):
		_exposed = true
		note("revealed",trap.at)


func lit_segment(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	super(a,b,r,skin)
	if not trap.is_empty() and Geometry3D.get_closest_point_to_segment(trap.at,a,b).distance_to(trap.at)<=float(trap.r)+r:
		_exposed = true
		note("revealed",trap.at)


func paint(out: Array) -> void:
	super(out)
	if _exposed and not trap.is_empty():
		for j in 3:
			var a := Vector3.RIGHT.rotated(UP,TAU*j/3.0)
			Night.LINE.line(out,trap.at+UP*0.54+a*0.21,trap.at+UP*0.11,0.053,WHITE,1.31)
	if not _spent and age>=float(cfg.arm_s):
		for p: Vector3 in posts:
			Night.LINE.line(out,p+UP*0.06,p+UP*float(cfg.gate_h),0.091,WHITE,0.73)
	for q: Dictionary in knots.values():
		if not is_instance_valid(q.p):
			continue
		var fore: VoxelPart = q.p
		var k := minf(1.0, (age-float(q.born))*8.1)
		for i in 36:
			var u := i/35.0
			var a := u*TAU*2.32*k
			var offset := Vector3(cos(a)*float(cfg.ribbon_m),lerpf(-0.23,0.11,u),sin(a)*float(cfg.ribbon_m))
			var p := fore.to_global(offset)
			out.append(VoxelShape.cube(p,0.112,DARK[i%2],0.0))
			if i%3==0:
				out.append(VoxelShape.cube(p+fore.global_basis.y*0.066,0.036,SEAM,0.12))
