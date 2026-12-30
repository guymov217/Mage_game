extends "res://scripts/duel/pairs/hanging_lens.gd"
## A stationary replay receipt, not a second shot. A rune can share its
## first real footfall. It cannot duplicate a hold or feed another clock.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffca59")
const LILAC := Color("e6d8ff")
var pending := []
var answered := {}
var listened := {}
var linked := {}
var read_at := 0.0


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[LILAC,GOLD],"light":LILAC,"sparks":[GOLD,LILAC],"n":11}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func burst() -> void:
	for i: int in [-1,0,1]:
		var d := ev.aim_dir.rotated(UP,float(i)*float(cfg.fan_rad))
		_gate(ev.tip,ev.tip+d*float(cfg.train_m),d,float(cfg.orb_m),"train",0.82)


func _queue_touch(a: Vector3,d: Vector3,k: float,single: int,material: String) -> void:
	if pending.size()>=int(cfg.receipts) or retired:
		return
	pending.append({"at":a,"d":d,"k":k,"single":single,"material":material,"due":age+Tuning.f("combo.time.replay_s")})
	cue("charge_hum_rise",a)
	note("recorded",a)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,way,k,frozen):
		return false
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	_queue_touch(at,d,k,f.get_instance_id() if spec.form=="imbue" else 0,"levitation")
	home.touch("levitation","bolt",at,budget*k,at,self,source.slot)
	return true


func _repeat(q: Dictionary) -> void:
	cue("snow_glint",q.at)
	_flash(q.at,q.d,1.0)
	var share := Tuning.f("combo.payload_share")*float(q.k)
	note("echo",q.at)
	home.touch(q.material,"bolt",q.at,budget*share,q.at,self,source.slot)
	for f: Fighter in others():
		if not eligible(f,q.single) or answered.has(f.get_instance_id()):
			continue
		var p := brushes(f,q.at,float(cfg.repeat_m))
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		var at := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
		if not sees(q.at,at) or warded(f,q.d,at,"levitation"):
			continue
		var h := blow(f,p,at,q.d,budget*float(cfg.impact)*share,"levitation")
		if h==null:
			continue
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"replayed",true)
		eats(h,float(cfg.pit_m)*sqrt(share))
		var dv: Vector3 = q.d*minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*share)*clampf(home.room.yields(f),0.0,1.0)
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and not limb.freeze and not limb.missing and not limb.severed:
				limb.apply_central_impulse(dv*limb.mass)
		answered[f.get_instance_id()] = true
		note("answered",f.get_instance_id())
		break


func _near_orb(at: Vector3) -> bool:
	for q: Dictionary in gates:
		if q.mode in ["fall","wand"] or at.distance_to(q.at)>float(q.r)+0.58:
			continue
		if sees(q.at,at):
			return true
	return false


func _rune_burst(rune: RuneTrap,info: Dictionary) -> void:
	if retired or not is_instance_valid(rune) or rune.caster!=source or rune.get_meta(&"beat_spent",false):
		return
	var a := rune.global_position+UP*0.22
	if not _near_orb(a):
		return
	for body: Dictionary in info.get("bodies",[]):
		if not is_instance_valid(body.f) or body.ally or body.ward or not eligible(body.f):
			continue
		rune.set_meta(&"beat_spent",true)
		_queue_touch(a,UP,0.61,0,rune.school)
		note("rune_echo",a)
		return


func _link() -> void:
	if spec.form=="imbue" or gates.is_empty():
		return
	for rune: RuneTrap in RuneTrap.waiting:
		if not is_instance_valid(rune) or rune.caster!=source or listened.has(rune.get_instance_id()) or not court.is_ancestor_of(rune):
			continue
		if _near_orb(rune.global_position+UP*0.22):
			rune.burst.connect(_rune_burst,CONNECT_ONE_SHOT)
			listened[rune.get_instance_id()] = true
			note("linked",rune.global_position)
	for other: Node in home._alive():
		if other==self or other.retired or other.source!=source or other.spec.subject!="levitation" or not other.has_method(&"_touch_gate") or other.has_method(&"_queue_touch"):
			continue
		for gate: Dictionary in other.gates:
			var key := Vector2i(other.cast_id,gate.id)
			if linked.has(key) or gate.mode!="park" or not _near_orb(gate.at):
				continue
			linked[key] = true
			_queue_touch(gate.at,gate.n,0.53,0,"levitation")
			note("resonance",gate.at)


func upkeep(dt: float) -> void:
	super(dt)
	if age>=read_at:
		_link()
		read_at = age+float(cfg.read_s)
	for q: Dictionary in pending.duplicate():
		if age>=float(q.due):
			pending.erase(q)
			_repeat(q)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,origin)
	elif school=="chaos" and not retired:
		for q: Dictionary in pending.duplicate():
			if at.distance_to(q.at)<=r+float(cfg.repeat_m) and sees(at,q.at):
				pending.erase(q)
				note("broken",at)


func extra() -> bool:
	return super() or not pending.is_empty()


func stop_all() -> void:
	pending.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in pending:
		var progress := clampf(1.0-(float(q.due)-age)/Tuning.f("combo.time.replay_s"),0.0,1.0)
		var side := flat_aim().cross(UP)
		for i in 16:
			var d := UP.rotated(flat_aim(),i*TAU/16.0)
			var at: Vector3 = q.at+d*(0.36+0.04*sin(i*PI/2))
			out.append(VoxelShape.cube(at,0.081,GOLD if i<16*progress else LILAC,0.93))
		var needle := UP.rotated(flat_aim(),progress*TAU)
		Ink.line(out,q.at,q.at+needle*0.31,0.064,GOLD,1.18)
		Ink.line(out,q.at,q.at+side*0.16,0.061,LILAC,0.88)
