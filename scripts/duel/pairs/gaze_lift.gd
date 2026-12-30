extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The gaze is a visible tether, not a stored lift. Turn away to
## leave it early. Only the body’s normal landing can cause a fall wound.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Air := preload("res://scripts/duel/pairs/sky_lift.gd")
const TINT := Color("ddb1ff")
var ropes := {}
var bond := {}
var released := false


func core() -> Color:
	return TINT


func _valid_viewer(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or not is_instance_valid(f.torso):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _strike_eye(f: Fighter) -> bool:
	return _valid_viewer(f) and super(f)


func _takes(f: Fighter) -> bool:
	if not _valid_viewer(f) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Tuning.i("combo.zone_control_hits")<1:
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func _hand(f: Fighter) -> Caster:
	if f is Creature:
		return null
	var h: Caster = home.room.hand(f.slot)
	if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
		return null
	return h


func _mark(f: Fighter) -> void:
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	var id := f.get_instance_id()
	if not first:
		if ropes.has(id) and spec.form=="beam":
			ropes[id].beam = age+float(cfg.grace_s)
		return
	_mark(f)
	if not _takes(f) or RuneTrap._roots.has(id):
		return
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")*clampf(home.room.dazes(f),0.0,1.0)
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if span<0.14 or not RuneTrap.claim_control(f,span):
		return
	ropes[id] = {"f":f,"id":id,"base":f.torso.global_position.y,"end":age+span,"beam":-1.0,"high":0.0}
	note("lifted",id)


func _float_body(q: Dictionary,dt: float,ally := false) -> void:
	var f: Fighter = q.f
	var beam := age<float(q.beam)
	var height := float(cfg.beam_m_up if beam else cfg.rise_m)
	if ally:
		height = float(cfg.self_m)
	var peak := minf(height,Tuning.f("levitation.max_drift_m"))
	var rise := f.torso.global_position.y-float(q.base)
	var desired := clampf((peak-rise)*4.28,0.0,float(cfg.lift_mps))
	var eye := Sight.point(f)
	if not eye.is_finite() or not sees(eye,eye+UP*0.48):
		desired = 0.0
	var k := 1.0 if ally else clampf(home.room.yields(f),0.0,1.0)
	Air._drive(f,desired*k,dt,true)
	q.high = maxf(q.high,rise)
	if not ally:
		note("height",q.high)


func _cut(q: Dictionary) -> void:
	ropes.erase(q.id)
	note("released",q.id)
	if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
		cue("hand_open",q.f.torso.global_position)


func _watches(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not f.alive or f is Creature or not friend(f) or not f.is_inside_tree() or f.get_world_3d()!=get_world_3d():
		return false
	var a := Sight.point(source)
	var b := Sight.point(f)
	return a.is_finite() and b.is_finite() and a.distance_to(b)<float(cfg.bond_m) and Sight.sees(self,source,b)


func _ally(dt: float) -> void:
	if released:
		return
	if coat<=0.0 or source.state!="stand" or is_instance_valid(source.grabbed_by) or RuneTrap._roots.has(source.get_instance_id()):
		bond.clear()
		released = true
		return
	if bond.is_empty():
		var best := float(cfg.bond_m)
		for f: Fighter in Growth.bodies():
			if _watches(f):
				var gap := source.torso.global_position.distance_to(f.torso.global_position)
				if gap<best:
					best = gap
					bond = {"f":source,"friend":f,"base":source.torso.global_position.y,"beam":-1.0,"high":0.0}
		if not bond.is_empty():
			note("friend",bond.friend.get_instance_id())
	if bond.is_empty():
		return
	if not _watches(bond.friend):
		bond.clear()
		released = true
		return
	_float_body(bond,dt,true)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	for q: Dictionary in ropes.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not _takes(q.f) or RuneTrap._roots.has(q.id) or not facing(q.f):
			_cut(q)
		else:
			_float_body(q,dt)
	if spec.form=="imbue":
		_ally(dt)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	super(school,at,r,energy,origin)
	if school not in ["gravity","light"] or retired:
		return
	if not bond.is_empty() and at.distance_to(source.torso.global_position)<r+0.39 and sees(at,source.torso.global_position):
		bond.clear()
		released = true
	for q: Dictionary in ropes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			for p: Vector3 in [Sight.point(q.f),q.f.torso.global_position]:
				if p.is_finite() and at.distance_to(p)<r+0.31 and sees(at,p):
					_cut(q)
					break


func busy() -> bool:
	return super() or not ropes.is_empty()


func retire() -> void:
	ropes.clear()
	bond.clear()
	super()


func _thread(out: Array,a: Vector3,b: Vector3) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	var n := flat_aim().cross(UP)
	var rise := UP*0.23
	for i: int in [-1,1]:
		var end := b+n*0.29*i
		var mid := a.lerp(end,0.56)+rise
		Ink.line(out,a,mid,0.047,Lens.ROSE,0.87)
		Ink.line(out,mid,end,0.047,TINT,0.96)
		Ink.line(out,end-rise*1.88,end+rise*0.91,0.061,TINT,1.2)
		Ink.line(out,end+rise*0.91,end-n*0.14*i,0.053,Lens.ROSE,1.16)


func paint(out: Array) -> void:
	if not pane.is_empty():
		var rim_axis: Vector3 = pane.side
		var rim_span := float(pane.r)
		var rim_mid: Vector3 = pane.at
		var rim_age: float = 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
		# Moving upstrokes suspended between the two sides of the pane.
		for offset: int in [-1,0,1]:
			var column := rim_mid+rim_axis*rim_span*offset*0.68
			var tip_at := column+UP*(1.32+0.31*sin(rim_age*3.3+offset))
			Ink.line(out,column,tip_at,0.118,TINT,0.83)
			for tooth: int in [-1,1]:
				var notch := rim_axis*0.415*tooth-UP*0.48
				Ink.line(out,tip_at,tip_at+notch,0.172,Lens.PEARL,1.09)
				Ink.line(out,tip_at-UP*0.57,tip_at-UP*0.57+notch,0.125,TINT,0.84)
	super(out)
	for q: Dictionary in ropes.values():
		_thread(out,Sight.point(source),Sight.point(q.f))
	if not bond.is_empty():
		_thread(out,Sight.point(bond.friend),Sight.point(source))
