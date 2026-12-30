extends "res://scripts/duel/pairs/bench_drive.gd"
## The sound is a property of the piece that left the pile. Never
## substitute a nearby pane or reinterpret a stolen projectile.
const Hop := preload("res://scripts/duel/pairs/dance_foot.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("74ffe1")
const BLUE := Color("54b6fb")
const ICE := Color("b2f6fe")
var mode := ""
var dazed := {}
var marks := []
var broken := {}
var pending := {}
var dispersed := false
var body_collision := false
var last_cue := -1.0


static func supply(yard: Courtyard,from: Vector3) -> Dictionary:
	var item := Stock.nearest(yard,from,false,false,0.0,Hop.free_item)
	var tune: Dictionary = Tuning.value("combo.animation")
	var limit := float(item.d) if not item.is_empty() else float(tune.prop_reach)
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.kind not in ["glass","crystal"] or not yard.is_ancestor_of(b) or not Hop.free_item({"body":b}) or b.collision_layer==0:
			continue
		var box := Growth.box_of(b)
		if box.size.length()>1.8 or box.size.length()<0.09:
			continue
		var at := box.get_center()
		if from.distance_to(at)>=limit:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from,at,MASK,[b.get_rid()])
		if not yard.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		limit = from.distance_to(at)
		var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
		var kg := litres*float(Breakable.KINDS[b.kind].density)
		item = {"body":b,"d":limit,"at":at,"kg":kg,"k":clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0),"model":b.model,"kind":b.kind}
	return item


func wake_stock() -> Dictionary:
	if spec.form=="raise" and not Slots.enough(self):
		note("full")
		return {}
	var item := supply(court,source.torso.global_position)
	if not item.is_empty():
		mode = "ring" if item.kind in ["iron","bronze"] else ("shatter" if item.kind in ["glass","crystal"] else "boom")
		note("source_kind",item.kind)
		note("material",mode)
		court.hits.landed.connect(_paid)
	return item


func _body(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if Garden.opponent(self,f):
		super(f,p,at,d,k)


func _arrive(p: SolidPieces.Piece,hit: Dictionary,k: float,native: float) -> void:
	if not _owns_prop(p):
		return
	body_collision = is_instance_valid(hit.get("fighter"))
	super(p,hit,k,native)
	body_collision = false


func blow(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,J: float,school: String,kind := "blunt",heat := 0.0) -> HitEvent:
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := super(f,p,at,d,J,school,kind,heat)
	if h!=null:
		h.set_meta(&"origin_piece",prop.id)
		h.set_meta(&"instrument",mode)
		pending[h] = {"f":f,"p":p,"at":at,"before":before,"end":age+0.25}
	return h


func _paid(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not pending.has(h):
		return
	var q: Dictionary = pending[h]
	pending.erase(h)
	if retired or dispersed or q.f!=f or q.p!=p or res.is_empty() or res.get("stone",false) or res.get("clot",false) or res.get("blocked",false) or res.get("cocoon",false):
		return
	if not res.get("stopped",false):
		_ring_after(h,q)


func _ring_after(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or dispersed or age>=q.end or not Garden.opponent(self,f) or h.caster_id!=source.slot or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze:
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0 or f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	_blast(q.at,f)


# The acoustic rider follows _paid or the matching Story impact.
# Physical contact alone also occurs on a blocked puzzle limb.


func _daze(f: Fighter,span: float) -> void:
	if not Garden.opponent(self,f) or f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.in_air():
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var id := f.get_instance_id()
	if dazed.has(id) or Tuning.i("combo.zone_control_hits")<1:
		return
	var lease := minf(Tuning.f("rune.control_max_s"),span)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if lease<=0.045 or not RuneTrap.claim_control(f,lease):
		return
	dazed[id] = lease
	f.stagger = maxf(f.stagger,lease)
	note("dazed",id)


func _glass(at: Vector3,r: float) -> void:
	for b: Breakable in Breakable.all.duplicate():
		if broken.size()>=int(cfg.break_n):
			return
		if not is_instance_valid(b) or not b.is_inside_tree() or not court.is_ancestor_of(b) or b.broken or b.is_queued_for_deletion() or b.kind not in ["glass","ice","crystal"] or broken.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var point := at.clamp(box.position,box.end)
		if at.distance_to(point)>r:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,point,MASK,[b.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var d := at.direction_to(box.get_center())
		broken[b.get_instance_id()] = true
		b.burst_now(point,flat_aim() if d.is_zero_approx() else d,budget*0.11)
		note("shattered",point)
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		for point: Vector3 in c.ice_points():
			if broken.size()>=int(cfg.break_n):
				return
			if broken.has(point) or point.distance_to(at)>r or not sees(at,point-at.direction_to(point)*0.16):
				continue
			broken[point] = true
			c.shatter(point,0.51)
			note("shattered",point)


func _blast(at: Vector3,f: Fighter) -> void:
	if retired or dispersed or mode.is_empty():
		return
	var r := Tuning.f("combo.prop_blast.wood_r")
	if mode=="ring":
		if not is_instance_valid(f):
			return
		r = 0.76
		_daze(f,Tuning.f("combo.prop_blast.metal_s"))
	elif mode=="shatter":
		r = Tuning.f("combo.shatter.radius_m")
		_glass(at,r)
	else:
		for rival: Fighter in others():
			if not Garden.opponent(self,rival):
				continue
			var p := brushes(rival,at,r)
			if p==null or not sees(at,p.global_position):
				continue
			var dir := at.direction_to(p.global_position)
			if rival!=f and warded(rival,dir,p.global_position,"sound"):
				continue
			_daze(rival,float(cfg.stagger_s))
	if age-last_cue<0.07:
		return
	last_cue = age
	marks.append({"at":at,"born":age,"r":r})
	note(mode,at)
	cue("splinter_hum" if mode=="ring" else ("snow_glint" if mode=="shatter" else "rock_knock"),at)


func _break(at: Vector3,way: Vector3) -> void:
	super(at,way)
	if not body_collision and pending.is_empty() and age-last_cue>0.07 and spec.form not in ["rune","imbue"]:
		_blast(at,null)


func gust(at: Vector3,r: float) -> void:
	if retired:
		return
	for a: Vector3 in _points():
		if a.distance_to(at)<=r+0.36 and sees(at,a):
			dispersed = true
			note("muffled",a)
			return


func tick_extra(_dt: float) -> void:
	for h: HitEvent in pending.keys():
		var q: Dictionary = pending[h]
		if not is_instance_valid(q.f) or age>=float(q.end):
			pending.erase(h)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<q.before:
			pending.erase(h)
			_ring_after(h,q)
	marks = marks.filter(func(q):return age-float(q.born)<float(cfg.flash_s))


func ongoing() -> bool:
	return not pending.is_empty() or not marks.is_empty()


func finish_extra() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_paid):
		court.hits.landed.disconnect(_paid)
	pending.clear()
	marks.clear()


func _figurine(t: float,speed: float,state: Dictionary) -> Array:
	var out := super(t,speed,state)
	var reach := 0.24 if mode=="ring" else 0.34
	for sign_: float in [1.0,-1.0]:
		var end := Vector3.RIGHT*sign_*reach
		if mode=="shatter":
			Ink.line(out,end,end+UP*0.36,0.084,ICE,0.77)
			Ink.line(out,end+UP*0.36,UP*0.49,0.079,ICE,0.91)
		elif mode=="ring":
			Ink.line(out,end,end+UP*0.27,0.15,BLUE,0.61)
			Ink.line(out,end+UP*0.27,UP*0.27,0.13,STAR)
		else:
			Ink.line(out,end,end+UP*0.16,0.103,BRASS)
			out.append(VoxelShape.cube(end+UP*0.21,0.11,MINT,0.66))
	return out


func detail(out: Array) -> void:
	for q: Dictionary in marks:
		var u := clampf((age-float(q.born))/float(cfg.flash_s),0.0,1.0)
		for i in 12:
			var d := flat_aim().rotated(UP,i*TAU/12.0)
			var side := d.cross(UP)
			var at: Vector3 = q.at+d*float(q.r)*(0.26+u*0.69)
			if mode=="ring":
				for n in 3:
					var top := at+UP*(n-1)*0.31
					Ink.line(out,top-side*0.17,top+side*0.16,0.083,BLUE if n%2 else STAR,0.77)
			elif mode=="shatter":
				var tip := at+UP*(0.22+0.13*(i%3))
				Ink.line(out,at,tip+d*0.24,0.087,ICE,0.88)
				Ink.line(out,tip+d*0.24,tip+side*0.141,0.066,MINT,0.68)
			else:
				Ink.line(out,at,at+UP*(0.16+0.33*(i%2)),0.138,BRASS,0.59)
				Ink.line(out,at,at-side*0.23,0.073,MINT,0.74)
