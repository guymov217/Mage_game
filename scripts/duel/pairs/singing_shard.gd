extends "res://scripts/duel/pairs/chord_hand.gd"
## Ice first. The shard stabs before it sings. The pulse spends only
## material already in the room and has a shared splinter allowance.
const Teeth := preload("res://scripts/duel/pairs/splinter.gd")
const LIME := Color("76f4ce")
const FROST := Color("b3faff")
const AZURE := Color("316fc6")
var tones := []
var hushed := []
var rings := []
var spent := {}
var teeth := {}
var silenced := {}
var chips := 0
var bell_at := 0.0


func release_look() -> Dictionary:
	return {"chunks":[LIME,FROST,AZURE],"sparks":[FROST,LIME],"light":FROST,"n":11,"shape":"shard"}


func _send(a: Vector3,d: Vector3,k: float,small := false) -> void:
	var p := throw_body("ice",budget*k,_arrive.bind(k,small),_prism.bind(small),a,d,float(cfg.speed_mps)*(0.69 if small else 1.0))
	if p==null:
		return
	p.kind = "stab"
	p.can_sever = false
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.radius = float(cfg.radius_m)*(0.43 if small else 1.0)
	p.half = Vector3.ZERO
	if small:
		p.set_meta(&"singing_tooth",true)
		chips += 1
		note("splinters",chips)
	else:
		cue("splinter_hum",a)


func bolt() -> void:
	_send(ev.tip,ev.aim_dir,1.0)


func burst() -> void:
	for i in range(-1,2):
		_send(ev.tip,ev.aim_dir.rotated(UP,deg_to_rad(float(cfg.fan_deg))*i),0.39)


func nova() -> void:
	var a := source.torso.global_position
	for q: Array in near(a,float(cfg.ring_m)):
		offer(q[0],a,q[2].global_position,0.71)
	_resonate(a)


func _arrive(piece: SolidPieces.Piece,hit: Dictionary,k: float,small: bool) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false):
		return
	piece.state = SolidPieces.GONE
	if piece.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if piece.caster!=source:
		return
	var f: Fighter = hit.get("fighter")
	var at: Vector3 = hit.at
	if is_instance_valid(f):
		if not valid(f) or warded(f,hit.dir,at,"ice"):
			return
		_stab(f,hit.part,at,hit.dir,k,small)
	splash(at,hit.normal,8,1.86,0.053,[FROST,AZURE],0.94)
	if not small and not silenced.has(piece.id):
		_resonate(at+hit.normal*0.084)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var d := from.direction_to(p.global_position)
	if d.is_zero_approx():
		d = flat_aim()
	_stab(f,p,p.global_position,d,k,false)
	_resonate(p.global_position-d*0.13)


func _stab(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,small: bool) -> void:
	if not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	var fresh := not struck.has(id)
	if not fresh and not small:
		return
	var h := blow(f,p,at,d,budget*k*(1.0 if small else float(cfg.impact)),"ice","stab",-1.0)
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*(0.53 if small else 1.0))
	if fresh:
		pay_off(f,d,float(cfg.push_mps)*sqrt(k),{"kind":"plaster","colors":[LIME,FROST],"climb_s":0.11,"burn_s":0.18,"linger_s":0.42,"fill":0.18,"size":0.076,"top":0.81},"ice")
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
	if small and not teeth.has(p.get_instance_id()):
		teeth[p.get_instance_id()] = true
		var proud: Dictionary = SolidPieces.r("lodge.proud_max_m")
		var length := minf(0.154,0.039+float(proud.get(SolidPieces.part_group(String(p.part_name)),0.11)))
		court.solid.after_strike(h,p,{"mat":"ice_shard","school":"ice","form":spec.form,
			"cast":cast_id,"caster":source,"size_m":length,"thick_m":length*0.29,
			"mass_kg":minf(h.mass_kg,0.058),"cubes":Teeth._tooth(length)})
		note("embedded_contact",p)


func _resonate(at: Vector3) -> void:
	if not at.is_finite() or tones.size()>=int(cfg.note_n):
		return
	for hush: Dictionary in hushed:
		if at.distance_to(hush.at)<=float(hush.r) and sees(at,hush.at):
			return
	tones.append({"at":at,"due":age+float(cfg.delay_s)})
	cue("splinter_hum",at)
	note("hummed",at)


func _fan(at: Vector3,d: Vector3) -> void:
	for j in range(-1,2):
		if chips>=int(cfg.chip_n):
			return
		var dir := d.rotated(UP,0.26*j)
		var a := at+dir*0.094
		if sees(at,a):
			_send(a,dir,float(cfg.tooth_k),true)


func _ring(at: Vector3) -> void:
	var radius := Tuning.f("combo.shatter.radius_m")
	var sampled := []
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.kind not in ["ice","crystal","glass"] or not court.is_ancestor_of(b):
			continue
		var id := b.get_instance_id()
		if spent.has(id):
			continue
		var box := Growth.box_of(b)
		var edge := at.clamp(box.position,box.end)
		if at.distance_to(edge)>radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK,[b.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			sampled.append({"at":edge,"dir":at.direction_to(box.get_center()),"b":b,"d":at.distance_to(edge)})
	sampled.sort_custom(func(a,b):return a.d<b.d)
	for q: Dictionary in sampled:
		if spent.size()>=int(cfg.shatter_n) or not is_instance_valid(q.b) or q.b.broken:
			continue
		var d: Vector3 = q.dir if not q.dir.is_zero_approx() else flat_aim()
		spent[q.b.get_instance_id()] = true
		q.b.burst_now(q.at,d,budget*0.083)
		_fan(q.at,d)
		note("brittle",q.at)
	for c: Node in home._alive():
		if c==self or c.retired:
			continue
		if "rimes" in c and c.has_method(&"_crack"):
			for frost: Rime in c.rimes.duplicate():
				if frost.done or not is_instance_valid(frost.f) or (frost.f==source and spec.form!="nova"):
					continue
				for p: VoxelPart in frost.parts:
					if is_instance_valid(p) and at.distance_to(p.global_position)<=radius and sees(at,p.global_position):
						if frost.f==source:
							c.rimes.erase(frost)
							frost.thaw()
						elif valid(frost.f):
							c._crack(frost,at.direction_to(p.global_position))
						note("rang_ice",p)
						break
		for pt: Vector3 in c.ice_points().duplicate():
			if pt.distance_to(at)<=radius and sees(at,pt):
				c.shatter(pt,0.32)
	rings.append({"at":at,"born":age})
	cue("ice_crack",at)
	note("rang",at)


func advance(_dt: float) -> void:
	if spec.form=="raise" and not posts.is_empty() and age>=bell_at:
		bell_at = age+float(cfg.period_s)
		_resonate(posts[0]+UP*0.89)
	if not jet.is_empty() and age>=bell_at:
		bell_at = age+float(cfg.pulse_s)
		var length: float = jet.from.distance_to(jet.to)
		for i in range(1,ceili(length/2.7)+1):
			_resonate(jet.from+jet.dir*minf(length,i*2.7))
	for tone: Dictionary in tones.duplicate():
		if age>=float(tone.due):
			tones.erase(tone)
			_ring(tone.at)
	rings = rings.filter(func(q):return age-q.born<0.38)
	hushed = hushed.filter(func(q):return age<q.end)


func moving() -> bool:
	return not tones.is_empty() or not rings.is_empty()


func release_all() -> void:
	tones.clear()
	rings.clear()
	hushed.clear()


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in tones.duplicate():
		if q.at.distance_to(at)<=r+0.24 and sees(q.at,at):
			tones.erase(q)
			note("damped",q.at)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			silenced[p.id] = true
			note("damped",p.pos)
	if hushed.size()<6:
		hushed.append({"at":at,"r":r,"end":age+0.39})


func flame(at: Vector3,r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("melted",p.pos)
	for pt: Vector3 in posts.duplicate():
		if at.distance_to(pt)<=r+0.67:
			posts.erase(pt)
	if not trap.is_empty() and at.distance_to(trap.at)<=r:
		trap.clear()


func _prism(t: float,_speed: float,small: bool) -> Array:
	var out := []
	var k := 0.54 if small else 1.0
	for i in 3:
		var d := Vector3.UP.rotated(Vector3.FORWARD,i*TAU/3.0+(0.0 if quiet else t*7.16))
		Ink.line(out,(d*0.148+Vector3.BACK*0.16)*k,Vector3.FORWARD*0.34*k,0.079*k,AZURE if i else FROST,1.09)
		if not small:
			Ink.line(out,d*0.14,d*0.23+Vector3.BACK*0.21,0.037,LIME,1.33)
	return out


func paint(out: Array) -> void:
	if retired:
		return
	for q: Dictionary in rings:
		var u := clampf((age-float(q.born))/0.38,0.0,1.0)
		for j in 17:
			var d := flat_aim().rotated(UP,TAU*j/17.0)
			var tip: Vector3 = q.at+d*u*Tuning.f("combo.shatter.radius_m")
			var wing := d.cross(UP)*0.123
			Ink.line(out,tip-wing,tip+UP*0.16,0.047,LIME,1.24)
			Ink.line(out,tip+wing,tip+UP*0.16,0.047,FROST,1.31)
	for foot: Vector3 in posts:
		for j in range(-1,2):
			var base := foot+flat_aim().cross(UP)*0.192*j
			Ink.line(out,base,base+UP*(1.78-abs(j)*0.52),0.164,AZURE if j else FROST,0.93)
	if not jet.is_empty():
		var start: Vector3 = jet.from
		var end: Vector3 = jet.to
		for i in 9:
			Ink.line(out,start.lerp(end,i/9.0),start.lerp(end,(i+1)/9.0),0.116,LIME,1.23)
	if not trap.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0)
			Ink.line(out,trap.at+UP*0.057,trap.at+d*0.56+UP*0.31,0.086,FROST)
	if coat>0.0 and is_instance_valid(casting_arm()):
		for j in 4:
			var limb_ := casting_arm().global_position
			Ink.line(out,limb_,limb_+flat_aim().rotated(UP,j*1.57)*0.22+UP*0.27,0.11,FROST,0.76)
