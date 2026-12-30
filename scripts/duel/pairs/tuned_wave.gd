extends "res://scripts/duel/pairs/fire_front.gd"
## The first rigid surface is the entire Arcane budget. If the
## surface goes away, no neighbouring piece inherits its timer.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const WHITE := Color("fffef3")
const CLAIM := &"ord_tuned_piece"
var lock_on := {}
var committed := false
var warned := false
var screen: SolidPieces


func start() -> void:
	hot_voice = false
	super()
	if spec.form=="wall" and is_instance_valid(court.solid):
		screen = court.solid
		screen.blade_walls.append(self)


func release_look() -> Dictionary:
	return {"chunks":[SKY,MINT],"light":MINT,"sparks":[MINT,WHITE],"n":14}


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass
func _brittle(_at: Vector3,_r: float,_inner := 0.0) -> void: pass
func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single) or friend(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==source.slot or SpellHits.teammate(summoner_slot,source)):
			return false
	return true


func _mark(prop: Breakable,gear: Dictionary,at: Vector3,axis: Vector3) -> void:
	if committed or muted or retired:
		return
	committed = true
	lock_on = {"prop":prop,"gear":gear,"at":at,"d":axis,"born":age,"due":age+Tuning.f("combo.tuned_wave.ring_s")}
	if is_instance_valid(prop):
		prop.set_meta(CLAIM,get_instance_id())
		lock_on["local"] = prop.to_local(at)
		note("rigid",prop.get_instance_id())
	else:
		note("plate",gear.ad.node.get_instance_id())
	cue("splinter_hum",at)
	note("marked",at)


func _eligible_prop(b: Breakable) -> bool:
	if not is_instance_valid(b) or b.broken or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b):
		return false
	if b.collision_layer==0 or b.family=="tile" or b.kind in ["cloth","paper","straw"]:
		return false
	return not b.has_meta(&"ord_woken_prop") and not b.has_meta(&"ord_scavenged")


func _surface_on_arc(q: Dictionary,old: float,now: float) -> Dictionary:
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	var width := float(cfg.front_m)
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = now+0.36 if q.ring else width+0.46
	probe.shape = sphere
	probe.transform = Transform3D(Basis.IDENTITY,a if q.ring else q.at)
	probe.collision_mask = VoxelPart.LAYER_WORLD
	var best := {}
	var seen := {}
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(probe,48):
		var b := SolidPieces.breakable_of(hit.collider)
		if not _eligible_prop(b) or seen.has(b.get_instance_id()) or b.has_meta(CLAIM):
			continue
		seen[b.get_instance_id()] = true
		var box := Growth.box_of(b)
		var sample := a.clamp(box.position,box.end)
		if not q.ring:
			sample = (a+d*now).clamp(box.position,box.end)
		var delta := sample-a
		var axis := delta.normalized() if q.ring else d
		if axis.is_zero_approx():
			axis = a.direction_to(box.get_center())
		var at := sample+axis*0.11
		var contact := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,at,MASK))
		if contact.is_empty() or SolidPieces.breakable_of(contact.collider)!=b:
			continue
		var pt: Vector3 = contact.position
		delta = pt-a
		var gap := delta.slide(UP).length() if q.ring else delta.dot(d)
		if gap<maxf(0.0,old-0.27) or gap>now+0.11 or gap>=float(best.get("gap",INF)):
			continue
		if (absf(delta.y)>width if q.ring else delta.slide(d).length()>width):
			continue
		best = {"prop":b,"at":pt,"d":axis,"gap":gap}
	return best


func _rune_marker(q: Dictionary,old: float,now: float,gap: float) -> bool:
	var selected: RuneTrap
	var point := Vector3.ZERO
	var a: Vector3 = q.from
	for rune: RuneTrap in RuneTrap.waiting:
		if not is_instance_valid(rune) or rune.is_queued_for_deletion() or rune.state!="wait" or rune.has_meta(CLAIM) or not court.is_ancestor_of(rune):
			continue
		if not is_instance_valid(rune.caster) or not rune.caster.alive or not eligible(rune.caster):
			continue
		var at := rune.global_position+UP*0.081
		var delta := at-a
		var reach := delta.slide(UP).length() if q.ring else delta.dot(q.dir)
		if reach<maxf(0.0,old-0.12) or reach>now+0.09 or reach>=gap:
			continue
		var side := absf(delta.y) if q.ring else delta.slide(q.dir).length()
		if side>float(cfg.front_m) or not sees(a,at):
			continue
		selected = rune
		point = at
		gap = reach
	if not is_instance_valid(selected):
		return false
	committed = true
	selected.set_meta(CLAIM,get_instance_id())
	lock_on = {"rune":selected,"owner":selected.caster,"prop":null,"gear":{},"at":point,"d":q.dir,"born":age,"due":age+Tuning.f("combo.tuned_wave.ring_s")}
	note("rune_plate",selected.get_instance_id())
	cue("splinter_hum",point)
	return true


func _touch_arc(q: Dictionary,old: float,now: float) -> void:
	if committed or q.blocked or q.seed or spec.form=="wall":
		super(q,old,now)
		return
	var piece := _surface_on_arc(q,old,now)
	if _rune_marker(q,old,now,float(piece.get("gap",INF))) or piece.is_empty():
		super(q,old,now)
		return
	# Let an earlier armoured body or Ward take precedence in this step.
	super(q,old,minf(now,float(piece.gap)))
	if not committed and not q.blocked and _eligible_prop(piece.prop) and not piece.prop.has_meta(CLAIM):
		_mark(piece.prop,{},piece.at,piece.d)
	if not q.blocked and float(piece.gap)<now:
		super(q,float(piece.gap),now)


func _plate_at(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3) -> void:
	if f is Creature or committed or not eligible(f):
		return
	var best := {}
	var gap := float(cfg.pick_m)
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.fighter!=f or limb.missing or limb.severed:
			continue
		for ad: Dictionary in limb.get_meta(&"armor",[]):
			if Fighter._cosmetic(ad.id) or not is_instance_valid(ad.node) or ad.node.is_queued_for_deletion() or ad.has("forge_owner") or not ad.get("anvil",{}).is_empty():
				continue
			if not ClashSound.is_metal(ad.mat) and ad.mat not in ["stone","ice","glass","crystal"]:
				continue
			for i: int in ad.on.size():
				if not ad.on[i]:
					continue
				var point := limb.to_global(ad.pts[i])
				var distance := pt.distance_to(point)+(0.0 if limb==p else 0.08)
				if distance>=gap or not sees(pt,point):
					continue
				gap = distance
				best = {"f":f,"p":limb,"ad":ad,"ci":i,"lp":ad.pts[i],"at":point}
	if not best.is_empty() and Forge.take(self,best,true):
		_mark(null,best,best.at,d)


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if spec.form!="wall":
		_plate_at(f,p,pt,d)
	return true


func _present() -> bool:
	if lock_on.is_empty():
		return false
	if lock_on.has("rune"):
		if not is_instance_valid(lock_on.rune) or lock_on.rune.is_queued_for_deletion() or lock_on.rune.state!="wait" or not court.is_ancestor_of(lock_on.rune) or lock_on.rune.get_meta(CLAIM,0)!=get_instance_id():
			return false
		if not is_instance_valid(lock_on.owner) or lock_on.rune.caster!=lock_on.owner or not lock_on.owner.alive or not eligible(lock_on.owner):
			return false
		lock_on.at = lock_on.rune.global_position+UP*0.081
		return true
	var gear: Dictionary = lock_on.gear
	if gear.is_empty():
		if not is_instance_valid(lock_on.prop) or not _eligible_prop(lock_on.prop) or lock_on.prop.get_meta(CLAIM,0)!=get_instance_id():
			return false
		lock_on.at = lock_on.prop.to_global(lock_on.local)
		return true
	if not Forge.live(self,gear) or not eligible(gear.f):
		return false
	if not gear.ad.on[gear.ci]:
		var i: int = gear.ad.on.find(1)
		if i<0:
			return false
		gear.ci = i
		gear.lp = gear.ad.pts[i]
	lock_on.at = gear.p.to_global(gear.lp)
	return true


func _cancel(reason: String) -> void:
	if lock_on.is_empty():
		return
	var q := lock_on
	lock_on = {}
	Forge.release(self,q.gear)
	if is_instance_valid(q.get("rune")) and q.rune.get_meta(CLAIM,0)==get_instance_id():
		q.rune.remove_meta(CLAIM)
	if is_instance_valid(q.prop) and q.prop.get_meta(CLAIM,0)==get_instance_id():
		q.prop.remove_meta(CLAIM)
	note(reason,q.at)


func _rupture() -> void:
	if not _present():
		_cancel("lost")
		return
	var q := lock_on
	var gear: Dictionary = q.gear
	if q.has("rune"):
		q.rune.put_out("tuned")
		note("plate_broken",q.at)
	elif not gear.is_empty():
		var f: Fighter = gear.f
		f._tuck_hold += 1
		var fragments := int(cfg.plate_n)
		for i: int in gear.ad.on.size():
			if gear.ad.on[i]:
				f._knock_plate(gear.p,gear.ad,i,q.d,budget*float(cfg.break_k),fragments>0)
				fragments -= 1
		f._tuck_end()
		f.armor_changed()
		note("stripped",f.get_instance_id())
	else:
		var b: Breakable = q.prop
		b.burst_now(q.at,q.d,budget*float(cfg.break_k))
		note("burst_piece",b.get_instance_id())
	splash(q.at,q.d,18,2.83,0.082,[SKY,MINT,WHITE],1.02)
	cue("splinter_burst",q.at)
	_cancel("ruptured")


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or muted or committed or motion.is_zero_approx() or p.ward_hit or p.state!=SolidPieces.FLY or not is_instance_valid(p.caster) or not p.caster is Fighter or not eligible(p.caster):
		return {}
	var best := {}
	for site: Dictionary in sites:
		if age>=float(site.end):
			continue
		var half := Vector3(0.46,0.96,0.46)+Vector3.ONE*p.radius
		var box := AABB(site.at+UP*1.04-half,half*2.0)
		if box.has_point(p.pos):
			continue
		var a: Variant = box.intersects_segment(p.pos,p.pos+motion)
		if a==null or not sees(p.pos,a):
			continue
		var u := p.pos.distance_to(a)/motion.length()
		if u<float(best.get("fraction",INF)):
			best = {"curtain":self,"at":a,"fraction":u,"site":site}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or muted or committed or p.state!=SolidPieces.FLY or not sites.has(cut.site) or not is_instance_valid(p.caster) or not p.caster is Fighter or not eligible(p.caster):
		return false
	committed = true
	if p.school=="space":
		note("swallowed",cut.at)
		return false
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	note("intercepted",p.cast)
	cue("splinter_burst",cut.at)
	splash(cut.at,UP,17,2.21,0.081,[SKY,MINT,WHITE],1.19)
	return true


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	if lock_on.is_empty():
		return
	if not _present():
		_cancel("lost")
		return
	if not warned and age-float(lock_on.born)>=Tuning.f("combo.tuned_wave.ring_s")*0.55:
		warned = true
		cue("snow_glint",lock_on.at)
	if (held<0.0 if spec.form=="beam" else age>=float(lock_on.due)):
		_rupture()


func _stop_at(at: Vector3,r: float,why: String) -> void:
	if lock_on.is_empty() or at.distance_to(lock_on.at)>r+0.3:
		return
	var b: Variant = lock_on.prop
	if (is_instance_valid(b) and _visible_prop(at,lock_on.at,b)) or (not is_instance_valid(b) and sees(at,lock_on.at)):
		_cancel(why)


func gust(at: Vector3,r: float) -> void:
	super(at,r)
	_stop_at(at,r,"damped")


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if school=="space":
		_stop_at(at,r,"swallowed")
		for q: Dictionary in fronts:
			if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at):
				committed = true
				note("lost_force",at)


func active() -> bool:
	return super() or not lock_on.is_empty()


func retire() -> void:
	if not retired:
		_cancel("spent")
		if is_instance_valid(screen):
			screen.blade_walls.erase(self)
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	for i in 3:
		var d := flat_aim().rotated(UP,seed+i*TAU/3.0)
		Ink.line(out,at+d*0.12,at+d*0.12+UP*k*(0.68+0.16*sin(t*5.1+i)),0.077,WHITE if i==0 else MINT,0.93)


func _details(out: Array,t: float) -> void:
	super(out,t)
	if lock_on.is_empty():
		return
	var a: Vector3 = lock_on.at
	var h := Vector3(0.21,0.31,0.17)
	if is_instance_valid(lock_on.prop):
		var box := Growth.box_of(lock_on.prop)
		a = box.get_center()
		h = box.size*0.51+Vector3.ONE*0.041
	h += Vector3.ONE*(0.015*sin(27.1*t))
	for j in 3:
		var x := Vector3.ZERO
		var y := Vector3.ZERO
		var z := Vector3.ZERO
		x[j] = h[j]
		y[(j+1)%3] = h[(j+1)%3]
		z[(j+2)%3] = h[(j+2)%3]
		for v: int in [-1,1]:
			for w: int in [-1,1]:
				Ink.line(out,a-x+y*v+z*w,a+x+y*v+z*w,0.044,WHITE,1.08)
	for i in 9:
		var d := flat_aim().rotated(UP,i*TAU/9.0)
		var tip: Vector3 = lock_on.at+d*0.16
		Ink.line(out,tip,tip+UP*(0.17+0.09*sin(t*16.7+i)),0.068,MINT,0.91)
