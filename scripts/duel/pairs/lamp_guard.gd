extends "res://scripts/duel/pairs/bench_drive.gd"
## The public beam warns everyone but only a paid, visible, front-facing
## impact can blind. Revealing the path cannot inflict a second injury.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Proof := preload("res://scripts/duel/pairs/pod_landing.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Glare := preload("res://scripts/duel/pairs/glare_flash.gd")
const Haze := preload("res://scripts/duel/pairs/sunmote_drift.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const DAWN := Color("fff5c2")
const MINT := Color("66ecd8")
var proof := Proof.new()
var dark := []
var rays := []
var flares := []
var check_at := 0.0
var out_until := -1.0


static func light_source(b: Breakable) -> bool:
	if b.get_meta(&"ord_lantern",false):
		return true
	var tag := String(b.model).to_lower()
	for token: String in ["lantern","lamp","candle","sconce","candelabra","chandelier","torch","brazier"]:
		if token in tag:
			return true
	return false


static func stock(court_: Courtyard,from: Vector3) -> Dictionary:
	return _fixture(court_,from,true)


static func _fixture(court_: Courtyard,from: Vector3,lamps_only: bool) -> Dictionary:
	var tune: Dictionary = Tuning.value("combo.animation")
	var reach := float(tune.prop_reach)
	var found := {}
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or not b.is_inside_tree() or b.family=="tile" or not court_.is_ancestor_of(b) or (lamps_only and not light_source(b)) or not Stock._accept(b,false):
			continue
		if b.has_meta(&"raised_by") or b.has_meta(&"ord_tk_held") or b.has_meta(&"through_layer") or b.get_meta(&"through",false):
			continue
		var box := Growth.box_of(b)
		var a := box.get_center()
		var d := from.distance_to(a)
		if d>reach or box.size.length()<0.09 or a.y>from.y+4.2:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from,a,Stock.MASK,[b.get_rid()])
		if not court_.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var volume := b.litres_total if b.litres_total>0.0 else 127.0*box.get_volume()
		var kg := volume*float(Breakable.KINDS[b.kind].density)
		found = {"body":b,"at":a,"d":d,"kind":b.kind,"model":b.model,"kg":kg,"lamp":light_source(b),
			"k":clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)}
		reach = d
	if not found.is_empty() or not lamps_only:
		return found
	var item := Stock.nearest(court_,from,false)
	if not item.is_empty():
		var thing: Node = item.body
		if thing.has_meta(&"ord_tk_held") or thing.has_meta(&"raised_by") or thing.has_meta(&"through_layer") or thing.get_meta(&"through",false):
			# A nearer held fixture must neither be stolen nor hide the
			# next visible free bench from the searchlight.
			return _fixture(court_,from,false)
	return item


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func wake_stock() -> Dictionary:
	if spec.form=="raise" and not Slots.enough(self):
		note("full")
		return {}
	return stock(court,source.torso.global_position)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	court.hits.landed.connect(proof.confirm)
	super()
	if not prop.is_empty():
		note("lantern",prop.id)
		if prop.get("lamp",false):
			note("fixture",prop.id)


func eligible(f: Fighter) -> bool:
	return not retired and Garden.opponent(self,f) and not blocked.has(f.get_instance_id())


func release_look() -> Dictionary:
	return {"chunks":[MINT,INK,BRASS],"sparks":[DAWN,MINT],"light":DAWN,"n":12}


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and eligible(source.grabbed_by.f):
		backs = coat_grab(source.grabbed_by.f,source.torso.global_position)
		coat = 0.0
		note("shed")
	super()


func _fire() -> void:
	var n := thrown.size()
	super()
	if n<thrown.size():
		var p: SolidPieces.Piece = thrown.back()
		p.g = 0.0
		p.g_after = 0.0
		p.drag = 0.0
		p.radius = float(cfg.radius_m)
		p.half = Vector3.ZERO


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if _owns_prop(p):
		super(p,hit,k,native)


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if eligible(f):
		super(f,p,at,d,k)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,j: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,j,school,kind,heat)
	if h!=null and age>=out_until:
		proof.record(self,h,f,p,before,{"at":at-d.normalized()*0.18})
	return h


func _flash_end(f: Fighter,_p: VoxelPart,q: Dictionary) -> void:
	var eye := Glare.Sight.point(f)
	var a: Vector3 = q.at
	if age<out_until or not eligible(f) or not eye.is_finite() or not sees(a,eye) or Haze._blocked(self,a) or Haze._smoke(self,a,eye):
		return
	Contacts.light(self,a,eye,f)
	flares.append({"at":a,"born":age})
	note("shone",f.get_instance_id())
	if is_instance_valid(f.grabbed_by) or is_instance_valid(f.holding) or RuneTrap.has_status(f,"rooted") or (f is Creature and (f.boss or f.reactor().guarded())):
		return
	var span := float(cfg.glare_s)*Tuning.f("combo.payload_share")
	if Tuning.i("combo.zone_control_hits")>0 and Glare.flash(self,a,float(cfg.glare_m),span,1.0,false,f)>0:
		note("dazzled",f.get_instance_id())


func _beam_pass(a: Vector3,d: Vector3) -> void:
	if age<out_until or d.is_zero_approx() or Haze._blocked(self,a):
		return
	var range_m := float(cfg.light_m)
	if not prop.get("lamp",false):
		range_m *= float(cfg.borrowed_k)
	for i in range(-2,3):
		var far := a+d.rotated(UP,float(cfg.spread_rad)*i*0.5)*range_m
		var query := PhysicsRayQueryParameters3D.create(a,far,MASK)
		var h := get_world_3d().direct_space_state.intersect_ray(query)
		var b: Vector3 = h.get("position",far)
		if Haze._smoke(self,a,b):
			continue
		for q: Dictionary in dark:
			var near_ := Geometry3D.get_closest_point_to_segment(q.at,a,b)
			if near_.distance_to(q.at)<float(q.r):
				b = a.move_toward(near_,maxf(0.0,a.distance_to(near_)-float(q.r)))
		if a.distance_to(b)>0.02:
			Contacts.light(self,a,b)
			rays.append({"a":a,"b":b,"born":age})
	for f: Fighter in others():
		if not eligible(f):
			continue
		var eye := Glare.Sight.point(f)
		if not eye.is_finite() or a.distance_to(eye)>range_m or a.direction_to(eye).dot(d)<cos(float(cfg.spread_rad)) or not sees(a,eye) or Haze._smoke(self,a,eye):
			continue
		if dark.any(func(q):return Geometry3D.get_closest_point_to_segment(q.at,a,eye).distance_to(q.at)<=float(q.r)):
			continue
		Contacts.light(self,a,eye,f)
		if not told.has("revealed"):
			note("revealed",f.get_instance_id())
			note("lead",a)


func _scatter(cone: bool) -> void:
	var a := source.torso.global_position
	for i: int in (4 if cone else 8):
		_beam_pass(a,flat_aim().rotated(UP,(i-1.5)*0.46 if cone else TAU*i/8.0))
	super(cone)


func shade(at: Vector3,r: float) -> void:
	if retired:
		return
	dark.append({"at":at,"r":r,"ends":age+float(cfg.shadow_s)})
	for a: Vector3 in _points():
		if at.distance_to(a)<r+0.27 and sees(at,a):
			out_until = age+float(cfg.shadow_s)
			proof.pending.clear()
			rays.clear()
			note("dimmed",a)
			break


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if energy<=0.0 or retired:
		return
	if school=="shadow":
		shade(at,r)
	elif school=="necromancy":
		for a: Vector3 in _points():
			if at.distance_to(a)<r+0.34 and sees(at,a):
				super(school,at,r,energy,origin)
				return


func tick_extra(_dt: float) -> void:
	rays = rays.filter(func(q):return age-float(q.born)<float(cfg.ray_s))
	flares = flares.filter(func(q):return age-float(q.born)<0.31)
	dark = dark.filter(func(q):return age<float(q.ends))
	proof.step(self,_flash_end)
	if age<check_at or age<out_until:
		return
	check_at = age+float(cfg.scan_s)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_prop(p):
			_beam_pass(p.pos,p.vel.normalized())
	if base.is_finite():
		_beam_pass(base+UP*0.83,flat_aim().rotated(UP,sin(age*3.86)*1.22))
	if is_instance_valid(gate):
		_beam_pass(gate.global_position+UP*0.98,flat_aim())
	if not trap.is_empty() and age>float(trap.arm):
		_beam_pass(trap.at+UP*0.65,flat_aim())


func ongoing() -> bool:
	return not proof.pending.is_empty() or not rays.is_empty() or not flares.is_empty()


func finish_extra() -> void:
	proof.pending.clear()
	rays.clear()
	flares.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(proof.confirm):
		court.hits.landed.disconnect(proof.confirm)


func _draw_chair(out: Array,a: Vector3,s: Vector3,k: float,t: float) -> void:
	var glow := INK if age<out_until else DAWN
	var centre := a+UP*k*(0.07+0.03*sin(t*5.43))
	for i in 2:
		var width := s*(i-0.5)*0.41*k
		Ink.line(out,centre+width-UP*0.21*k,centre+width+UP*0.25*k,0.075*k,BRASS)
		Ink.line(out,centre-UP*0.22*k,centre+width-UP*0.22*k,0.092*k,INK)
		Ink.line(out,centre+width+UP*0.25*k,centre+UP*0.38*k,0.083*k,MINT,0.75)
	out.append(VoxelShape.cube(centre,0.28*k,glow,1.25 if age>=out_until else 0.05))


func detail(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,9,Color("91dbbd"),Color("fff7ac"))
	for q: Dictionary in rays:
		Ink.line(out,q.a,q.b,0.047,DAWN,0.83)
	for q: Dictionary in flares:
		var u := (age-float(q.born))/0.31
		for j in 8:
			var d := UP.rotated(flat_aim(),TAU*j/8.0)
			Ink.line(out,q.at+d*u*0.27,q.at+d*(0.18+u*0.54),0.052,MINT if j%2 else DAWN,1.06)
