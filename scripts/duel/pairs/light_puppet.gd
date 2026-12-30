extends "res://scripts/duel/pairs/live_filament.gd"
## A clean ray through a lane keeps the ordinary pinpoint burn. Only
## a genuine prop takes a seat, and only after a clear landing check.
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Doll := preload("res://scripts/duel/pairs/lantern_doll.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Lights := preload("res://scripts/duel/pairs/spotlight_lights.gd")
var lamps := []
var puppets: Array[Doll] = []
var pile := false
var read_at := 0.0
var summoned := 0


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	enamel = Color("ffd262")
	lamps = Lights.Fixtures.fixtures(court)
	super()


func _max_count() -> int:
	return mini(Tuning.i("duel.max_summons"),2 if spec.form in ["burst","wall","nova","raise"] else 1)


func _wake(item: Dictionary,origin: Vector3) -> bool:
	if retired or summoned>=_max_count() or not is_instance_valid(source) or not source.alive or not Supply._live(self,item.body):
		return false
	if not Slots.enough(self):
		note("full")
		return false
	var ignore: Array[RID] = [item.body.get_rid()]
	var a: Vector3 = item.at
	var world := get_world_3d().direct_space_state
	var cover := PhysicsRayQueryParameters3D.create(origin,a,MASK,ignore)
	if not world.intersect_ray(cover).is_empty() or Lights.Shade._smoke(self,origin,a) or Lights.Shade._blocked(self,a):
		return false
	var support := world.intersect_ray(PhysicsRayQueryParameters3D.create(a,a-UP*3.16,MASK,ignore))
	if support.is_empty() or support.normal.y<0.55:
		return false
	var doll := Doll.new()
	var pos := doll.fit(self,support.position+UP*0.43,ignore)
	if not pos.is_finite() or not Slots.enough(self) or not Supply.take(self,item):
		doll.free()
		return false
	doll.assemble(self,item,pos,flat_aim(),0)
	doll.lit_until = age+float(cfg.spark_s)
	doll.finish_at = age+float(cfg.life_s)
	puppets.append(doll)
	summoned += 1
	lasting = true
	note("puppet",item.id)
	return true


func _near_prop(origin: Vector3,r: float) -> void:
	if summoned>=_max_count():
		return
	for q: Dictionary in Supply.row(self,origin,origin,r):
		if _wake(q,origin) and summoned>=_max_count():
			return


func focus(hit: Dictionary,at: Vector3,d: Vector3,k: float) -> void:
	if retired:
		return
	if is_instance_valid(hit.get("fighter")):
		super(hit,at,d,k)
		return
	var body: Variant = hit.get("collider")
	if body is Doll and body in puppets:
		body.lit_until = age+float(cfg.spark_s)
		return
	if not body is CollisionObject3D or summoned>=_max_count():
		return
	var b := SolidPieces.breakable_of(body)
	if b==null and not body is Breakable.Piece:
		return
	var from := at-d.normalized()*0.11
	var candidates := []
	Supply._offer(self,candidates,b if b!=null else body,from,at,2.4)
	if not candidates.is_empty():
		_wake(candidates.front(),from)


func nova() -> void:
	super()
	_near_prop(source.torso.global_position,minf(spec.radius_m,float(cfg.read_m)))


func sprung_light(f: Fighter,foot: Vector3) -> void:
	super(f,foot)
	_near_prop(foot+UP*0.22,float(cfg.read_m))


func light_at(doll: Doll) -> float:
	var point := doll.global_position+UP*0.39
	if Lights.Shade._blocked(self,point):
		return 0.0
	var level := 1.0 if age<doll.lit_until else 0.0
	if held>=0.0 and spec.form=="beam" and is_instance_valid(ev.caster):
		var a := ev.caster.tip()
		var goal: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		if goal.is_finite() and a.distance_to(point)<float(cfg.beam_m) and sees(a,point) and not Lights.Shade._smoke(self,a,point):
			var projected := Geometry3D.get_closest_point_to_segment(point,a,a+a.direction_to(goal)*float(cfg.beam_m))
			if projected.distance_to(point)<float(cfg.cone_m):
				doll.beam_goal = goal
				doll.lamp_at = a
				return 1.0
	if lamp.is_finite() and lamp.distance_to(point)<float(cfg.read_m) and sees(lamp,point) and not Lights.Shade._smoke(self,lamp,point):
		doll.lamp_at = lamp
		return 0.96
	for foot: Vector3 in posts:
		var top := foot+UP*0.81
		if top.distance_to(point)<float(cfg.wall_half_m) and sees(top,point) and not Lights.Shade._smoke(self,top,point):
			doll.lamp_at = top
			return 0.88
	for row: Dictionary in Lights.brightest(self,point,float(cfg.read_m)):
		var k := clampf(float(row.lux)/(1.0+0.093*point.distance_squared_to(row.at)),0.0,1.0)
		if k>level:
			level = k
			doll.lamp_at = row.at
	return level


func smash(doll: Doll,f: Fighter,p: VoxelPart) -> bool:
	if retired or doll.dead or doll.dark_now or not targetable(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	if doll.lux<Tuning.f("combo.spotlight_puppet.min_light") or not doll._clear(p.global_position):
		return false
	var j := minf(left_for(f),budget*float(cfg.fight_k)*doll.weight*Tuning.f("combo.payload_share"))
	# strike() records the target synchronously, even though the hit
	# queue may still reject the contact. Remember the first attempt.
	var first := not struck.has(f.get_instance_id())
	var h := blow(f,p,p.global_position,doll.axis,j,"animation")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.mass_kg = maxf(doll.kg,0.12)
	h.velocity = doll.axis*j/h.mass_kg
	eats(h,float(cfg.pit_m)*sqrt(doll.weight))
	# A creature takes its own impact through the director. A wizard
	# gets one bounded kick on the actual limb after this blow lands.
	if first and not f is Creature:
		court.hits.on_strike(h,f,p,cast_id,_kick_landed.bind(doll.axis,float(cfg.kick_mps)*doll.weight))
	note("pressure",f.get_instance_id())
	note("kicked",doll.origin_id)
	cue("rock_knock",p.global_position)
	return true


func _kick_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary,axis: Vector3,dv: float) -> void:
	if not targetable(f) or h.caster_id!=source.slot or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	if res.get("injured_part",0)!=p.get_instance_id() and not res.get("cloth_only",false):
		return
	for key: String in ["blocked","deflected","stopped","stone","clot","cocoon"]:
		if res.get(key,false):
			return
	var at: Vector3 = res.get("contact_point",Vector3.INF)
	if at.is_finite():
		pay_off_at(f,axis,dv,Ink.pay(false),"animation",p,at)


func try_pin(_doll: Doll,_f: Fighter) -> bool:
	return false


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if age>=read_at and summoned<_max_count():
		read_at = age+float(cfg.read_s)
		if lamp.is_finite():
			_near_prop(lamp,float(cfg.read_m))
		elif not posts.is_empty():
			for p: Vector3 in posts:
				_near_prop(p+UP*0.74,float(cfg.wall_half_m))
		elif coat>0.0 and is_instance_valid(ev.caster):
			_near_prop(ev.caster.tip(),float(cfg.touch_m))
	for doll: Doll in puppets.duplicate():
		if is_instance_valid(doll) and not doll.dead:
			doll.step(dt)
		if not is_instance_valid(doll) or doll.dead:
			puppets.erase(doll)


func felt(school: String,at: Vector3,r: float,energy: float,_from: Vector3) -> void:
	if retired or school!="necromancy" or energy<=0.0:
		return
	for doll: Doll in puppets:
		if is_instance_valid(doll) and doll.global_position.distance_to(at)<=r+0.27 and doll._clear(at):
			doll.seize(null)


func busy() -> bool:
	return super() or not puppets.is_empty()


func retire() -> void:
	for doll: Doll in puppets:
		if is_instance_valid(doll) and not doll.dead:
			doll.retire()
	puppets.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,8,Color("f272af"),Color("ffeaa3"))
	super(out)
	for doll: Doll in puppets:
		if is_instance_valid(doll):
			doll.paint(out,0.0 if still_frame else age)
