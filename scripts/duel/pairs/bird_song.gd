extends RefCounted
## Snapshot the paid reading like a Wandering Echo, then replay only its
## physical layer. No Caster signal, status lease, second summon or script.
const Echo := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const Bird := preload("res://scripts/duel/pairs/wind_bird.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const GOLD := Color("ffb833")
const CREAM := Color("fff3bc")
const BROWN := Color("663647")
const SKIP := ["beasts","necromancy","animation","illusion","time","echo","replay","copy","summon"]


static func allowed(e: CastEvent) -> bool:
	if e==null or e.spec==null or e.spec.backfire or e.results.size()>1 or e.spec.form in ["raise","summon"]:
		return false
	if e.spec.subject in SKIP or e.spec.payload in SKIP:
		return false
	return true


static func remember(c: Node3D,body: Bird,e: CastEvent,f: Fighter) -> void:
	body.prey = f.get_instance_id()
	if not allowed(e):
		body.mode = "dive"
		c.note("unheard",e.spec.name)
		return
	var copy := Echo.copy_cast(e,Tuning.f("combo.payload_share"))
	body.mode = "song"
	body.route.event = copy
	body.route.due = float(c.age)+1.0
	body.route.enemy = f
	body.route.mark = f.torso.global_position
	c.note("recorded",copy.spec.name)
	c.note("heard_at",c.age)
	c.cue("rune_carve",body.global_position)


static func release(c: Node3D,body: Bird) -> void:
	var e: CastEvent = body.route.event
	var f: Fighter = body.route.enemy if is_instance_valid(body.route.enemy) else null
	if e==null or not c.valid(f,body.prey):
		return
	var a := body.global_position
	var q: Dictionary = c.target_piece(body,f,false)
	if q.is_empty() or q.gap>Tuning.f("combo.mockingbird.reach_m") or not body.clear(a,q.at):
		c.note("escaped")
		return
	var s := e.spec
	var mark: Vector3 = body.route.mark
	# A Rune remembers the original place. A returned Wall catches a
	# wider crossing. A step out of that space defeats either copy.
	if s.form in ["wall","rune"] and (mark-f.torso.global_position).slide(UP).length()>maxf(0.82,s.radius_m):
		c.note("escaped")
		return
	if s.form in ["burst","nova","imbue"] and q.gap>float(c.cfg.burst_m):
		c.note("escaped")
		return
	var d := a.direction_to(q.at)
	if d.is_zero_approx():
		d = body.face
	e.tip = a
	e.aim_dir = d
	e.lock_point = q.at
	e.caster = c.ev.caster
	e.slot = c.ev.slot
	var speed := clampf(s.speed_mps,6.0,32.0) if s.form=="bolt" else 0.0
	var range_ := a.distance_to(q.at)+0.28
	c.notes_in_air.append({"event":e,"enemy":f,"at":a,"start":a,"dir":d,"speed":speed,"left":range_})
	c.note("sang_at",c.age)
	c.note("copy",s.form)
	c.cue("prism_ray",a)


static func advance(c: Node3D,q: Dictionary,dt: float) -> bool:
	var f: Fighter = q.enemy if is_instance_valid(q.enemy) else null
	if not c.valid(f):
		return true
	var a: Vector3 = q.at
	var d: Vector3 = q.dir
	var step := minf(float(q.left),float(q.speed)*dt) if q.speed>0.0 else float(q.left)
	var to := a+d*step
	var s: SpellSpec = q.event.spec
	var omit: Array[RID] = []
	omit.assign(c.home.room.own_rids(c.source.slot))
	var probe := PhysicsRayQueryParameters3D.create(a,to,SolidPieces.mask(),omit)
	var hit := c.get_world_3d().direct_space_state.intersect_ray(probe)
	q.at = hit.get("position",to)
	q.left -= step
	if hit.is_empty() and q.left>0.001:
		return false
	c.refrains.append({"from":q.start,"to":q.at,"color":s.color,"until":float(c.age)+0.21,"form":s.form})
	var contact := hit.get("collider") as VoxelPart
	if not is_instance_valid(contact) or contact.fighter!=f or contact.severed or contact.missing:
		c.note("escaped")
		return true
	var p := contact.host_part(int(hit.get("shape",-1)))
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing or c.warded(f,d,q.at,s.subject):
		return true
	var size := clampf(s.power,0.03,1.48)
	var momentum := s.mass_kg*s.speed_mps
	if momentum<=0.0:
		momentum = SpellPhysics.momentum(s.subject,"bolt",s.size_class,s.charge)
	var amount := minf(float(c.budget)*Tuning.f("combo.payload_share"),momentum*size)
	var kind := s.damage_kind if s.damage_kind in ["blunt","cut","stab","burn"] else "blunt"
	var h: HitEvent = c.blow(f,p,q.at,d,amount,s.subject,kind,s.heat*size)
	if h==null:
		return true
	h.spell_name = s.name
	h.wet = clampf(s.wet*size,0.0,1.0)
	h.charge_e = clampf(s.charge_e*size,0.0,1.0)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"mockingbird_echo",s.form)
	c.eats(h,float(c.cfg.pit_m)*sqrt(size))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = c.flat_aim()
	var speed := minf(Tuning.f("combo.max_push"),float(c.cfg.push_mps)*sqrt(size))
	var look := Line.pay(false)
	look.colors = [s.color,CREAM,GOLD]
	c.pay_off(f,flat,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),look,s.subject)
	c.splash(q.at,UP,14,3.2,0.071,[s.color,GOLD,CREAM],0.71)
	c.note("pressure",f.get_instance_id())
	c.note("echo_hit",s.name)
	if c.spec.form=="imbue":
		c.note("returned",f.get_instance_id())
	return true


static func draw(out: Array,body: Bird,t: float) -> void:
	var a := body.global_position
	var d := body.face
	var side := d.cross(UP)
	var bright := body.mode=="song"
	var ink := GOLD
	if bright:
		ink = body.route.event.spec.color
	for i in range(5):
		var rib := a+d*(0.144-0.079*i)
		out.append(VoxelShape.cube(rib,0.221 if i in [1,2] else 0.178,BROWN,0.0))
		out.append(VoxelShape.cube(rib-UP*0.059,0.132,CREAM,0.0))
	var head := a+d*0.169+UP*0.117
	out.append(VoxelShape.cube(head,0.194,CREAM,0.0))
	Line.line(out,head+d*0.089,head+d*(0.263 if bright else 0.216),0.073,ink,1.07)
	for s: float in [-1.0,1.0]:
		out.append(VoxelShape.cube(head+side*s*0.089+d*0.06,0.047,BROWN,0.0))
		var root := a+side*s*0.079
		var span := side*s
		var tilt := sin(t*14.0)*0.31 if body.mode!="song" else 0.037
		var bend := root+span*0.18+UP*(0.069+tilt*0.24)
		Line.line(out,root,bend,0.127,BROWN)
		for i in range(4):
			var tip := bend+span*(0.194-i*0.031)+UP*tilt-d*(0.057+i*0.083)
			Line.line(out,bend-d*i*0.039,tip,0.078,CREAM if i%2 else GOLD,0.59)
		var tail := a-d*0.21
		Line.line(out,tail,tail-d*0.31+span*0.079+UP*0.082,0.074,GOLD,0.42)
	for i: int in body.trail.size():
		if i%2==0:
			out.append(VoxelShape.cube(body.trail[i],0.124-0.012*i,GOLD,0.29))
	if bright:
		var mark := head+UP*0.45
		var glyph := Echo.glyph_points(body.route.event.stroke,mark,d,0.43,14)
		for i in range(1,glyph.size()):
			Line.line(out,glyph[i-1],glyph[i],0.036,ink,0.87)
		var tick := side.rotated(d,t*TAU)
		Line.line(out,mark,mark+tick*0.296,0.046,GOLD,1.07)
