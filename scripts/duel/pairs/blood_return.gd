extends "res://scripts/duel/pairs/red_shutter.gd"
## The ledger holds only measured losses. A body crossing another's old
## spill cannot claim it. The newest wound never replaces an older route.
const Ledger := preload("res://scripts/duel/pairs/blood_ledger.gd")
const Vein := preload("res://scripts/duel/pairs/vein_door_art.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
var ledger: Node
var routes := []
var falling := []


func start() -> void:
	ledger = Ledger.ensure(home)
	super()


func _needle(dir: Vector3,k: float) -> void:
	var before := thrown.size()
	super(dir,k)
	if thrown.size()>before:
		var p: SolidPieces.Piece = thrown.back()
		p.wet = float(Grammar.element("blood").wet)


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if not is_instance_valid(f) or not supports(f) or f==source:
		return
	if f is Creature and int(f.memory.get("summoner",-1))==source.slot:
		return
	super(f,p,at,dir)


func _usable(f: Fighter,base: Vector3,old: Dictionary) -> Vector3:
	if old.get("donor",0)!=f.get_instance_id() or float(old.v)<=0.0 or float(old.end)<=float(ledger.age):
		return Vector3.INF
	var to := Path._floor(self,old.at)
	if not to.is_finite() or base.distance_to(to)>Tuning.f("combo.blood_space.reach_m") or absf(base.y-to.y)>0.21:
		return Vector3.INF
	if not sees(base+UP*0.43,to+UP*0.43) or not Path.clear(self,f,base,to,Tuning.f("space.drop_height_m")):
		return Vector3.INF
	return to


## Called after confirmed tissue loss or a creature's paid cell loss.
func _shut(f: Fighter,_part: VoxelPart,_at: Vector3) -> void:
	var id := f.get_instance_id()
	if checked.has(id) or not Trip.allowed(self,f):
		return
	checked[id] = true
	var base := ground(f.torso.global_position)
	if not base.is_finite():
		return
	var to := base
	var stain := {}
	for sample: Dictionary in ledger.pool_marks:
		var foot := _usable(f,base,sample)
		if foot.is_finite():
			to = foot
			stain = sample
			break
	routes.append({"f":f,"base":base,"to":to,"stain":stain,"due":age+float(cfg.tell_s)})
	note("returning" if not stain.is_empty() else "local_drop",to)
	cue("charge_hum_rise",to)


func _cross_back(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not Trip.allowed(self,q.f) or flat_gap(q.f,q.base)>float(cfg.mouth_m):
		note("escaped")
		return
	var a: Dictionary
	if q.stain.is_empty():
		a = Trip.begin(self,q.f,q.base,float(cfg.mouth_m))
	else:
		if not ledger.pool_marks.has(q.stain) or not _usable(q.f,q.base,q.stain).is_finite():
			note("lost_stain")
			return
		a = Trip.begin(self,q.f,q.base,float(cfg.mouth_m),{},q.to)
	if not a.is_empty():
		falling.append(a)
		note("returned_to",a.at)


func arcane(at: Vector3,r: float) -> void:
	for q: Dictionary in routes.duplicate():
		for p: Vector3 in [q.base+UP*0.09,q.to+UP*Tuning.f("space.drop_height_m")]:
			if at.distance_to(p)<=r+0.59 and sees(at,p):
				routes.erase(q)
				note("collapse",p)
				break


func _arrival(a: Dictionary) -> void:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(a.f) or a.f==source or Suture.friendly(self,a.f):
		return
	if a.f is Creature and int(a.f.memory.get("summoner",-1))==source.slot:
		return
	if not home.can_hit(a.f) or DuelDodge.passing(a.f):
		return
	var p := leg(a.f) if not a.f is Creature else brushes(a.f,a.foot+UP*0.31,1.85)
	if not is_instance_valid(p) or p.missing or p.severed:
		return
	# Fall force comes from the traveller's mass, with no blood multiplier.
	var h := blow(a.f,p,p.global_position,Vector3.DOWN,Trip.fall_J(self,a,float(cfg.fall_k)),"space")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,0.033)
	splash(a.foot+UP*0.13,UP,14,2.19,0.054,INK)
	note("landing",a.f.get_instance_id())


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	super(dt)
	for q: Dictionary in routes.duplicate():
		if age>=float(q.due):
			routes.erase(q)
			_cross_back(q)
	for a: Dictionary in falling.duplicate():
		var state := Trip.step(self,a,dt)
		if not state.is_empty():
			falling.erase(a)
			if state=="landed":
				_arrival(a)


func busy() -> bool:
	return super() or not routes.is_empty() or not falling.is_empty()


func retire() -> void:
	for a: Dictionary in falling:
		Trip.end(self,a)
	falling.clear()
	routes.clear()
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("ff9778"),1.02)
	super(out)
	var time := 0.0 if calm else age
	for q: Dictionary in routes:
		Vein.Lip.lip(out,q.base+UP*0.059,UP,0.52,time,0.9)
		Vein.threshold(out,q.to,Tuning.f("space.drop_height_m"),time)
	for a: Dictionary in falling:
		Vein.threshold(out,a.at,Tuning.f("space.drop_height_m"),time)
