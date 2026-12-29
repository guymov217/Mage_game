extends "res://scripts/duel/pairs/fire_front.gd"
## The wave pays one stagger. Every later clang is a bounded, physical
## concussion on the same surviving plate, even if the wearer runs away.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const IRON := Color("9fb3c8")
const CHIME := Color("f7ffcf")
var ringing := []
var found := {}
var drawn := {}
var quieted := false
var next_pull := 0.0


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[IRON,MINT],"light":SKY,"sparks":[MINT,CHIME],"n":11}


func water(_at: Vector3,_r: float) -> void: pass
func arcane(_at: Vector3,_r: float) -> void: pass


func _claim(f: Fighter,p: VoxelPart,at: Vector3) -> Dictionary:
	if f is Creature or not is_instance_valid(f) or not f.alive:
		return {}
	var near := []
	for body: VoxelPart in f.parts:
		if not is_instance_valid(body) or body.fighter!=f or body.severed or body.missing:
			continue
		for gear: Dictionary in body.get_meta(&"armor",[]):
			if Fighter._cosmetic(gear.id) or not ClashSound.is_metal(gear.mat) or gear.has("forge_owner") or not gear.get("anvil",{}).is_empty():
				continue
			var i: int = gear.on.find(1)
			if i<0 or not is_instance_valid(gear.node):
				continue
			var pos := body.to_global(gear.pts[i])
			var distance := at.distance_to(pos)
			if distance>float(cfg.front_m)+0.21 or not sees(at,pos):
				continue
			near.append({"ad":gear,"ci":i,"lp":gear.pts[i],"f":f,"p":body,"gap":distance+(0.0 if body==p else 0.71)})
	near.sort_custom(func(a,b):return a.gap<b.gap)
	for cell: Dictionary in near:
		if Forge.take(self,cell,true):
			return cell
	return {}


func _thump(f: Fighter,p: VoxelPart,pt: Vector3,d: Vector3,k: float,_hot: bool,side_blow := false) -> bool:
	if not super(f,p,pt,d,k,false,side_blow):
		return false
	if quieted or f is Creature:
		return true
	var cell := _claim(f,p,pt)
	if not cell.is_empty():
		_listen(cell.p.to_global(cell.lp),cell,null)
	return true


func _listen(at: Vector3,cell: Dictionary,prop: Breakable) -> void:
	var id := prop.get_instance_id() if prop!=null else (cell.ad.node as Node).get_instance_id()
	if found.has(id):
		if not cell.is_empty():
			Forge.release(self,cell)
		return
	found[id] = true
	var q := {"id":id,"gear":cell,"prop":prop,"at":at,"next":age+float(cfg.period_s),"end":age+Tuning.f("combo.ringing_iron.s"),
		"held":0.0,"born":age,"taps":0}
	ringing.append(q)
	_clang(q)
	note("ringing",id)


func _clang(q: Dictionary) -> void:
	q.born = age
	splash(q.at,UP,9,1.46,0.048,[MINT,CHIME,IRON],0.81)
	if is_instance_valid(court.sound):
		var p := court.sound.play("cast.spark",q.at,"ring"+str(q.id))
		if is_instance_valid(p):
			p.set("pitch_scale",0.76+0.067*(ringing.size()%6))
	cue("brand_clang",q.at)


func _feed(q: Dictionary,old: float,now: float) -> void:
	if quieted or ringing.size()>=int(cfg.prop_n):
		return
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.broken or b.kind not in ["iron","steel","bronze","metal"] or not court.is_ancestor_of(b) or found.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var pt: Vector3 = q.at.clamp(box.position,box.end)
		var off: Vector3 = pt-q.from
		var dist := off.slide(UP).length() if q.ring else off.dot(q.dir)
		if dist<old-0.99 or dist>now+0.2 or (absf(off.y) if q.ring else off.slide(q.dir).length())>float(cfg.front_m):
			continue
		if _visible_prop(q.from,box.get_center(),b):
			_listen(pt+pt.direction_to(q.from)*0.071,{},b)
			if ringing.size()>=int(cfg.prop_n):
				return


func _live_bell(q: Dictionary) -> bool:
	if q.gear.is_empty():
		return is_instance_valid(q.prop) and not q.prop.broken and not q.prop.is_queued_for_deletion() and q.prop.collision_layer!=0 and court.is_ancestor_of(q.prop)
	var gear: Dictionary = q.gear
	if not Forge.live(self,gear) or not eligible(gear.f):
		return false
	if not gear.ad.on[gear.ci]:
		var next: int = gear.ad.on.find(1)
		if next<0:
			return false
		gear.ci = next
		gear.lp = gear.ad.pts[next]
	q.at = gear.p.to_global(gear.lp)
	return true


func iron_sites(list: Array,ignore: Fighter) -> void:
	for q: Dictionary in ringing:
		if age>=float(q.end) or not _live_bell(q):
			continue
		if q.gear.is_empty():
			list.append({"at":q.at,"prop":q.prop,"magnet":true,"caster":source})
		elif ignore!=q.gear.f:
			list.append({"at":q.at,"f":q.gear.f,"magnet":true,"caster":source})


func _damping(q: Dictionary) -> bool:
	var f: Fighter = q.gear.f
	var hand: Caster = home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input) or hand.input.drawing or not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return false
	var side := "L" if hand.wizard.wand_side()=="R" else "R"
	if not CastBody.hand_there(hand.wizard,side) or hand.wizard.hauled.has(side):
		return false
	return hand.input.ward_held() or (not is_instance_valid(f.weapons.get(side)) and f.hand_world(side).distance_to(q.at)<0.128)


func _stop(q: Dictionary,why: String) -> void:
	ringing.erase(q)
	if not q.gear.is_empty():
		Forge.release(self,q.gear)
	if not retired:
		note("damped",why)


func _tick(q: Dictionary) -> void:
	_clang(q)
	q.taps += 1
	if q.gear.is_empty() or int(q.taps)>int(cfg.hits):
		return
	var f: Fighter = q.gear.f
	var p: VoxelPart = q.gear.p
	var d: Vector3 = (p.global_position-q.at).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	var h := blow(f,p,q.at,d,budget*float(cfg.ring_k)*Tuning.f("combo.payload_share"),"sound","blunt")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.41)
	note("afterbeat",int(q.taps))


func _pull(q: Dictionary,b: RigidBody3D) -> void:
	if b.is_queued_for_deletion() or b.freeze or not b.is_inside_tree() or b.collision_layer==0 or not court.is_ancestor_of(b) or b.mass>float(cfg.light_kg) or Stock._busy_piece(b):
		return
	var id := b.get_instance_id()
	if drawn.has(id) and age<float(drawn[id]):
		return
	var d: Vector3 = q.at-b.global_position
	if d.length()<0.19 or d.length()>Tuning.f("combo.disarm_max_m"):
		return
	var query := PhysicsRayQueryParameters3D.create(q.at,b.global_position,MASK,[b.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	var gain := clampf(2.48-b.linear_velocity.dot(d.normalized()),0.0,0.83)
	if gain<=0.0:
		return
	drawn[id] = age+float(cfg.pull_s)
	b.apply_central_impulse((d.normalized()*gain+UP*0.11)*b.mass)
	note("pulled",id)


func advance(dt: float,read: bool) -> void:
	super(dt,read)
	var pull := age>=next_pull
	if pull:
		next_pull = age+float(cfg.pull_s)
	for q: Dictionary in ringing.duplicate():
		if not _live_bell(q) or age>=float(q.end):
			_stop(q,"released")
			continue
		if not q.gear.is_empty():
			q.held = float(q.held)+dt if _damping(q) else 0.0
			if float(q.held)>=float(cfg.damp_s):
				_stop(q,"hand")
				continue
		if age>=float(q.next):
			q.next = age+float(cfg.period_s)
			_tick(q)
		if pull:
			for b: Variant in Breakable.pieces:
				if is_instance_valid(b) and b is Breakable.Piece and b.get_meta(&"kind","") in ["steel","iron","bronze"]:
					_pull(q,b)
			for plate: Node in get_tree().get_nodes_in_group(&"unlaced_plates"):
				if is_instance_valid(plate) and plate is RigidBody3D and not plate.reclaimed and ClashSound.is_metal(plate.gear.mat):
					_pull(q,plate)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	if _inside(at,r):
		quieted = true
	for q: Dictionary in ringing.duplicate():
		if _live_bell(q) and at.distance_to(q.at)<=r+0.19 and sees(at,q.at):
			_stop(q,"lightning")


func active() -> bool:
	return super() or not ringing.is_empty()


func retire() -> void:
	for q: Dictionary in ringing.duplicate():
		_stop(q,"retired")
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var x := flat_aim().cross(UP)
	var tip := at+UP*1.1*k
	Ink.line(out,at,tip,0.114*k,IRON,0.56)
	for n in 3:
		var across := x*(0.29+0.06*sin(seed+t*6.31+n))*k
		var head := tip-UP*n*0.226*k
		Ink.line(out,head-across,head+across,0.067,MINT,1.16)


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in ringing:
		var u := clampf((age-float(q.born))/0.42,0.0,1.0)
		for j in 8:
			var d := flat_aim().rotated(UP,TAU*j/8.0)
			var spread := d*(0.16+0.051*cos(t*7.0+j))
			var pt: Vector3 = q.at+spread
			Ink.line(out,pt-UP*0.105,pt+UP*0.106,0.043,CHIME if j%2 else IRON,0.83)
			if u<1.0:
				var b: Vector3 = q.at+d*(0.29+u*0.59)
				var edge := d.cross(UP)*0.061
				Ink.line(out,b-edge-UP*0.16,b+edge+UP*0.16,0.051,MINT,1.28-u)
	for q: Dictionary in fronts:
		for j in 6:
			var n := flat_aim().rotated(UP,j*TAU/6.0)
			var p: Vector3 = q.from+n*float(q.radius) if q.ring else q.at+flat_aim().cross(UP)*(j-2.5)*0.31
			out.append(VoxelShape.cube(p+UP*(0.18+sin(t*4.66+j)*0.18),0.094,IRON,0.56))


func glows() -> Array:
	var out := []
	for q: Dictionary in ringing:
		if not quiet and out.size()<2:
			out.append({"at":q.at,"c":MINT,"e":0.93,"r":1.53})
	return out
