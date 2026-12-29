extends "res://scripts/duel/pairs/pale_guard.gd"
## The guard does not chase. A rushing fighter can move it a little.
## One grip stakes both bodies to that footing, even against the caster.
const KEY := &"ord_gravepost"
var pinned := {}
var plated := false


func _register(f: Fighter) -> void:
	var records: Dictionary = f.get_meta(KEY,{})
	records[get_instance_id()] = true
	f.set_meta(KEY,records)


func _forget(f: Fighter) -> void:
	if not is_instance_valid(f) or not f.has_meta(KEY):
		return
	var records: Dictionary = f.get_meta(KEY)
	records.erase(get_instance_id())
	if records.is_empty():
		f.remove_meta(KEY)


func imbue() -> void:
	super()
	if coat>0.0:
		_register(source)
		plated = true
		note("plates",source.get_instance_id())


func _release(id: int,why: String) -> void:
	if not pinned.has(id):
		return
	var q: Dictionary = pinned[id]
	pinned.erase(id)
	_forget(q.f)
	if is_instance_valid(q.g) and not q.g.done:
		q.g.release(why)
	if is_instance_valid(q.guard):
		q.guard.chain = null
		q.guard.curl = 0.0
	note("released",why)


func _ended(why: String,id: int) -> void:
	_release(id,why)


func _plant(f: Fighter,guard: Guard=null) -> void:
	if not _live_foe(f) or not mobile(f) or f.in_air() or Tuning.i("combo.zone_control_hits")<1:
		return
	var id := f.get_instance_id()
	if used.has(id):
		return
	var p := leg(f)
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var at := ground(p.global_position)
	if not at.is_finite() or p.global_position.distance_to(at)>float(cfg.shin_m) or not sees(at+UP*0.065,p.global_position):
		return
	var span := float(cfg.anchor_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if spec.form in ["burst","nova"]:
		span *= 0.72
	if span<0.055:
		return
	var g := hold(f,at,span,{"colors":[Fingers.IVORY,ENAMEL,CHALK],"limbs":[p],"width_m":0.056,"turns":1.29,"emit":0.29})
	if not is_instance_valid(g):
		return
	used[id] = true
	_register(f)
	pinned[id] = {"f":f,"p":p,"at":at,"g":g,"guard":guard,"base":f.torso.global_position}
	g.ended.connect(_ended.bind(id),CONNECT_ONE_SHOT)
	if guard!=null:
		guard.chain = g
		guard.curl = 1.0
	note("anchored",id)
	cue("bone_click",at)


func _answer_bone(f: Fighter,_p: VoxelPart,at: Vector3) -> void:
	if spec.form in ["imbue","rune","nova","burst","bolt","beam"]:
		_plant(f)
		return
	var body := rouse(at,f)
	_plant(f,body)


func rouse(at: Vector3,foe_: Fighter = null) -> Guard:
	var body := super(at,foe_)
	if body!=null:
		body.anchor = body.global_position
		body.lead = {"fixed":true,"kick":Vector3.ZERO}
	return body


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall" and spent<2:
		rouse(q.at)


func _rock(body: Guard,way: Vector3,force: float) -> void:
	if not is_instance_valid(body) or body.dead or force<=0.0:
		return
	var d := way.slide(UP).normalized()
	if d.is_zero_approx():
		d = -body.face
	var k := Tuning.f("combo.anchored.knockback_mult") if body.lead.fixed else 1.0
	var shove := minf(float(cfg.recoil_m),force*float(cfg.travel_per_J))*k
	body.lead.kick = ((body.lead.kick as Vector3)+d*shove).limit_length(float(cfg.recoil_m))
	note("rock",shove)


func _on_guard(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or p.ward_hit or not hit.get("first",false) or hit.get("collider") not in guards:
		return
	var body: Guard = hit.collider
	if p.school=="space":
		_unbind(body)
	super(p,hit)
	if body.dead:
		return
	_rock(body,hit.get("dir",-body.face),maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0))))


func gust(at: Vector3,r: float) -> void:
	for body: Guard in guards:
		if body.gap(at)<=r and body.clear_to(at):
			_rock(body,at.direction_to(body.global_position),float(cfg.wind_J))


func _unbind(body: Guard) -> void:
	body.lead.fixed = false
	body.curl = 0.0
	if is_instance_valid(body.chain) and not body.chain.done:
		body.chain.release("space")
	note("unbound",body.get_instance_id())


func _beat_guard(body: Guard,dt: float) -> void:
	var kick: Vector3 = body.lead.kick
	if kick.length()>0.001:
		var d := kick.limit_length(dt*float(cfg.recoil_mps))
		body.lead.kick = kick-d
		var dest := body.global_position+d
		if body.lead.fixed:
			dest = body.anchor+(dest-body.anchor).limit_length(Tuning.f("combo.anchored.max_shove_m"))
		var floor_ := body.floor_at(dest)
		if floor_.is_finite() and absf(floor_.y-body.global_position.y)<0.12:
			body.move_and_collide(floor_-body.global_position)
		else:
			body.lead.kick = Vector3.ZERO
	if body.used_hand or is_instance_valid(body.chain):
		return
	var f := choose(body)
	if f==null:
		return
	var pt := collar(body,f)
	if not pt.is_finite() or body.gap(pt)>float(cfg.claw_m) or not body.clear_to(pt):
		body.quarry = null
		return
	var d := (pt-body.global_position).slide(UP).normalized()
	if not d.is_zero_approx():
		body.face = d
	body.used_hand = true
	if rake(body,f,pt) and body.lead.fixed:
		_plant(f,body)


func _maintain(dt: float) -> void:
	if plated and coat<=0.0:
		_forget(source)
		plated = false
	for id: int in pinned.keys():
		var q: Dictionary = pinned[id]
		if not _live_foe(q.f) or not is_instance_valid(q.g) or q.g.done or not is_instance_valid(q.p) or q.p.severed or q.p.missing:
			_release(id,"lost")
			continue
		if q.guard!=null and (not is_instance_valid(q.guard) or q.guard.dead or q.guard.gap(q.p.global_position)>float(cfg.chain_m) or not q.guard.clear_to(q.p.global_position)):
			_release(id,"broken")
			continue
		var f: Fighter = q.f
		var delta := (f.torso.global_position-(q.base as Vector3)).slide(UP)
		var cap := Tuning.f("combo.anchored.max_shove_m")
		var back := delta.limit_length(cap)-delta
		carry(f,(back*float(cfg.return_gain)).limit_length(float(cfg.reel_mps)),float(cfg.brake_mps2),dt)


func extra() -> bool:
	return not pinned.is_empty() or plated or super()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	if retired:
		return
	super(school,at,r,energy,from_)
	if school in ["water","telekinesis","gravity","earth"]:
		for body: Guard in guards:
			if body.gap(at)<=r and body.clear_to(at):
				var origin := from_ if from_.is_finite() else at
				_rock(body,origin.direction_to(body.global_position),energy)
		return
	if school not in ["space","life"]:
		return
	_cancel_receipts(at,r)
	if school=="space":
		for body: Guard in guards:
			if body.gap(at)<=r:
				_unbind(body)
	for id: int in pinned.keys():
		var q: Dictionary = pinned[id]
		if q.at.distance_to(at)<=r+0.31 or not is_instance_valid(q.f) or brushes(q.f,at,r)!=null:
			_release(id,school)
	if plated and (coat<=0.0 or brushes(source,at,r)!=null):
		coat = 0.0
		plated = false
		_forget(source)


func _leave() -> void:
	for id: int in pinned.keys():
		_release(id,"retired")
	if plated:
		_forget(source)
		plated = false
	super()


func _foot(out: Array,at: Vector3,way: Vector3,k: float) -> void:
	for i in 4:
		var d := way.rotated(UP,i*PI*0.5)
		var heel := at+UP*0.054
		var tip := heel+d*0.49*k
		_strand(out,heel,tip,0.089*k)
		Anatomy.bone(out,tip,tip+(UP*0.17-d*0.065)*k,0.094*k)
		_strand(out,tip,heel+UP*0.33*k,0.047*k)


func _site_art(out: Array,at: Vector3,_r: float,t: float,primed: bool) -> void:
	var d := flat_aim()
	_foot(out,at,d,0.93)
	if spec.form=="wall":
		var high := 0.27 if primed else 1.43
		var side := d.cross(UP)
		for i: int in [-1,0,1]:
			var foot := at+side*0.26*i
			var tip := foot+UP*high*(1.0-absf(i)*0.19)
			Anatomy.bone(out,foot,tip,0.123)
			_strand(out,foot+d*0.34,tip,0.061)
		Jaw.draw(out,at+UP*high,d,0.71,0.58,0.14,GLASS)
	else:
		Fingers.hand(out,at+UP*0.174,UP,d,1.14,0.31+0.17*sin(t*3.1))


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	if not body.lead.get("fixed",false):
		return
	_foot(out,body.anchor,body.face,1.55*body.growth)
	for j: int in hands.size():
		var side := body.face.cross(UP)*(1.0 if j else -1.0)
		var heel := body.anchor+side*0.58*body.growth
		_strand(out,heel,body.global_position+(UP*1.12+side*0.24)*body.growth,0.064*body.growth)
		if is_instance_valid(body.chain) and not body.chain.done:
			_strand(out,hands[j],body.chain.anchor+UP*0.29,0.054*body.growth)


func _extras(out: Array) -> void:
	if plated and is_instance_valid(source) and is_instance_valid(source.torso):
		var at := source.torso.global_position
		var way := flat_aim()
		for s: float in [-1.0,1.0]:
			var across := way.cross(UP)*s
			for j in 4:
				var shoulder := at+across*0.31+UP*(0.37-j*0.12)
				Anatomy.bone(out,shoulder,shoulder+across*0.19+way*0.15,0.115,CHALK)
	for q: Dictionary in pinned.values():
		_foot(out,q.at,flat_aim(),0.81)
		if is_instance_valid(q.p):
			Fingers.hand(out,q.at-UP*0.035,UP,flat_aim(),1.07,0.97)
			_strand(out,q.at+UP*0.23,q.p.global_position,0.068)


func glows() -> Array:
	var lights := []
	for body: Guard in guards:
		if body.lead.get("fixed",false):
			lights.append({"at":body.anchor+UP*0.23,"c":CHALK,"e":0.93,"r":1.21})
	for q: Dictionary in pinned.values():
		if lights.size()>=3:
			break
		lights.append({"at":q.at+UP*0.21,"c":CHALK,"e":0.72,"r":0.91})
	return lights
