extends "res://scripts/duel/pairs/gravity_cast.gd"
## Looking up once during the warning earns a mark, not an instant
## control. Leave the disk before the landing and nothing follows.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const PINK := Color("fa6dbc")
const PEARL := Color("ffe6f7")
const VIOLET := Color("3b204c")
var quiet := false
var confused := []
var landing := {}
var pending := {}


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	court.hits.landed.connect(_paid)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,PINK],"sparks":[PEARL],"light":PINK,"n":12}


func eligible(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func _high(q: Dictionary) -> Vector3:
	return q.at+UP*float(cfg.height_m)


func _record(q: Dictionary) -> void:
	if q.lifted or q.get("clear",false):
		return
	var spot := _high(q)
	var cone := cos(deg_to_rad(Tuning.f("psychic.sight_cone")))
	for f: Fighter in others():
		if not eligible(f,q.single) or f.has_meta(&"ord_clear_mind") or q.seen.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		var eye := Sight.point(f)
		var look := Garden.direction(self,f)
		if eye.is_finite() and look.y>0.45 and look.dot(eye.direction_to(spot))>=cone and sees(eye,spot):
			q.seen[f.get_instance_id()] = f
			note("watched",f)


func after(_dt: float) -> void:
	for h: HitEvent in pending.keys():
		var receipt: Dictionary = pending[h]
		if age>=float(receipt.end) or not is_instance_valid(receipt.f):
			pending.erase(h)
		elif receipt.f is Creature and trial_id>0 and receipt.f.last_spell_id==trial_id and receipt.f.visual.cell_count()<int(receipt.before):
			pending.erase(h)
			_accept_turn(h,receipt)
	for q: Dictionary in marks:
		_record(q)
	for f: Variant in confused.duplicate():
		if not is_instance_valid(f) or not Mind.owns(self,f):
			confused.erase(f)
		elif not Garden.still_opposed(source,f) or f.has_meta(&"ord_clear_mind"):
			Mind.clear_cast(self,f)
			confused.erase(f)


func _open(q: Dictionary) -> void:
	landing = q
	super(q)
	landing = {}


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null:
		h.set_meta(&"mind_cast",cast_id)
		if not landing.is_empty() and not landing.frozen and not landing.get("clear",false) and landing.seen.get(f.get_instance_id())==f and not f.has_meta(&"ord_clear_mind"):
			pending[h] = {"f":f,"p":p,"at":at,"before":before,"end":age+0.24}
	return h


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if f==q.f and p==q.p and not res.is_empty() and not res.get("stone",false) and not res.get("blocked",false) and not res.get("clot",false) and not res.get("stopped",false) and not res.get("cocoon",false):
		_accept_turn(h,q)


func _accept_turn(h: HitEvent,q: Dictionary) -> void:
	if retired or age>=float(q.end) or not is_instance_valid(source) or h.caster_id!=source.slot or h.get_meta(&"mind_cast",-1)!=cast_id:
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not is_instance_valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.freeze or p.stone:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0 or f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	_turn(f,q.at)


func _turn(f: Fighter,at: Vector3) -> void:
	if retired or not Garden.opponent(self,f) or f.has_meta(&"ord_clear_mind") or Tuning.i("combo.zone_control_hits")<1:
		return
	if Mind.invert(self,f,Mind.span(self)):
		var lease := Mind.current(f)
		if lease!=null:
			lease.pair = get_meta(&"rolled_receipt",spec.subject+"+"+spec.payload)
		confused.append(f)
		note("turned",f)
		splash(at,UP,9,1.43,0.061,[PINK,PEARL,VIOLET],0.64)


func _light(a: Vector3,b: Vector3,r: float,skin: Fighter) -> void:
	for q: Dictionary in marks:
		var top := _high(q)
		var next := Geometry3D.get_closest_point_to_segment(top,a,b) if not a.is_equal_approx(b) else a
		if next.distance_to(top)<=r+0.35 and sees(next,top):
			q.seen.clear()
			q["clear"] = true
			note("dispelled",top)
	# A clearing flash can arrive after the marker has been removed
	# but before its queued impact. Keep the hit, cancel only the turn.
	for h: HitEvent in pending.keys():
		var f: Fighter = pending[h].f
		if not is_instance_valid(f):
			continue
		var eye := Sight.point(f)
		if not eye.is_finite():
			continue
		var next := Geometry3D.get_closest_point_to_segment(eye,a,b) if not a.is_equal_approx(b) else a
		if f==skin or (next.distance_to(eye)<=r+0.32 and sees(next,eye)):
			pending.erase(h)
			note("cleared",f)
	for f: Variant in confused.duplicate():
		if not is_instance_valid(f):
			continue
		var eye := Sight.point(f)
		if not eye.is_finite():
			continue
		var next := Geometry3D.get_closest_point_to_segment(eye,a,b) if not a.is_equal_approx(b) else a
		if f==skin or (next.distance_to(eye)<=r+0.32 and sees(next,eye)):
			Mind.clear_cast(self,f)
			confused.erase(f)
			note("cleared",f)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter=null) -> void:
	if not retired:
		_light(a,b,width,skin)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not retired and school=="light":
		_light(at,at,r,null)


func busy() -> bool:
	return super() or Mind.busy(self) or not pending.is_empty()


func retire() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)
	pending.clear()
	for f: Variant in confused:
		if is_instance_valid(f):
			Mind.clear_cast(self,f)
	confused.clear()
	super()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,9,Color("e867ad"),Color("fff1fb"))
	super(out)
	for q: Dictionary in marks:
		if q.get("clear",false) or q.lifted:
			continue
		var a := _high(q)
		var u := clampf((age-float(q.born))/Tuning.f("combo.gravity_drop_delay_s"),0.0,1.0)
		var bend := 0.0 if quiet else sin(age*12.4)*0.083
		var side := flat_aim().cross(UP)
		for i in 10:
			var x := float(i)/10.0
			var y := x+0.1
			for sign_: float in [-1.0,1.0]:
				var b := a+side*(x-0.5)*1.28+UP*sign_*(0.28+bend)*sin(x*PI)
				var c := a+side*(y-0.5)*1.28+UP*sign_*(0.28+bend)*sin(y*PI)
				Ink.line(out,b,c,0.088,PINK,0.81)
		out.append(VoxelShape.cube(a,0.29,VIOLET,0.26))
		out.append(VoxelShape.cube(a-flat_aim()*0.16,0.123,PEARL,0.93))
		for i in 5:
			var d := side.rotated(UP,i*TAU/5.0)
			var p := a+d*(0.22+u*0.19)
			Ink.line(out,p,p-UP*(0.43+u),0.062,PINK,0.57)
