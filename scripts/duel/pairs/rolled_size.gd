extends "res://scripts/duel/pairs/pair_cast.gd"
## The outer node is the actual paid drawing. The inner actor owns its
## matter and receives the original event and trial id, never a new cast.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Plan := preload("res://scripts/duel/school_bolt.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const PINK := Color("ff62c5")
const GOLD := Color("ffc247")
var actor: Node
var settled := ""
var hint := ""
# Immutable per release. The tell may be misleading by design. The
# material which has actually arrived always shows its selected school.
var tell_ink := Color.TRANSPARENT
var settled_ink := Color.TRANSPARENT
var tier := -1
var boost := 1.0
var end_at := 0.0
var halo: VoxelShape
var awake := false
var caster_first := false
var active: SolidPieces.Piece
var marker := Vector3.INF
var trap: Dictionary:
	get:
		return actor.trap if is_instance_valid(actor) and "trap" in actor else get_meta(&"banked_gust",get_meta(&"banked_fuel",{}))
var coat: float:
	get:
		if is_instance_valid(actor) and "coat" in actor and actor.coat is Dictionary:
			return maxf(0.0,float(actor.coat.get("until",0.0))-actor.age) if int(actor.coat.get("left",0))>0 else 0.0
		return actor.coat if is_instance_valid(actor) and "coat" in actor else float(get_meta(&"unrolled_coat",0.0))
var _given: Dictionary:
	get:
		return actor._given if is_instance_valid(actor) and "_given" in actor else {}
var thrown: Array:
	get:
		return actor.thrown if is_instance_valid(actor) and "thrown" in actor else ([active] if active!=null else [])


func _seed() -> void:
	pass


func _prepare_ticket() -> void:
	if tier < 0:
		_seed()
		tell_ink = Die.color(hint)


func release_look() -> Dictionary:
	_prepare_ticket()
	var color := tell_ink
	return {"chunks":[PINK,GOLD,color],"sparks":[color,PINK],"light":color,"n":9+3*tier}


func _setup() -> void:
	lasting=true
	caster_first=spec.subject=="chaos"
	_prepare_ticket()
	boost=Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	end_at=age+float(cfg.fade_s)
	if DisplayServer.get_name()!="headless":
		halo=VoxelShape.new()
		halo.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(halo)
		if is_instance_valid(court.sound):
			var voice: Node=court.sound.play("world.market_bell",ev.tip,"size_roll",-14.0)
			if is_instance_valid(voice):
				voice.set("pitch_scale",1.37-0.31*tier)
	note("thickness",tier)
	note("tell",hint)


func _actual(school: String) -> SpellSpec:
	var s := SpellSpec.new()
	for name_: String in spec.to_dict():
		s.set(name_,spec.get(name_))
	for tag: StringName in spec.get_meta_list():
		s.set_meta(tag,spec.get_meta(tag))
	s.subject=school if caster_first else spec.subject
	s.payload=spec.payload if caster_first else school
	s.combo=Grammar.reaction_name(s.subject,s.payload)
	s.color=Die.color(s.subject)
	var radii := Tuning.arr("spell.size_radius")
	var speed := Tuning.arr("spell.size_speed")
	var masses := Tuning.arr("spell.size_mass")
	s.radius_m*=float(radii[tier])/float(radii[spec.size_class])
	s.speed_mps*=float(speed[tier])/float(speed[spec.size_class])
	s.mass_kg*=float(masses[tier])/float(masses[spec.size_class])
	s.size_class=tier
	s.power=minf(spec.power*boost,2.25)
	return s


func _delegate(school: String, arrival := false) -> void:
	if awake or retired or school in ["chaos","size","blood","necromancy"] or not home.live() or not is_instance_valid(source) or not source.alive:
		return
	var rolled := _actual(school)
	var order := rolled.subject+"+"+rolled.payload
	var row: Dictionary=home.table().get(order,{})
	if row.is_empty() or spec.form not in row.forms or Grammar.matrix_entry(rolled.subject,rolled.payload).is_empty():
		retire()
		return
	awake=true
	settled=order
	settled_ink=Die.color(school)
	var child: Node=load(row.script).new()
	actor=child
	child.home=home
	child.ev=ev
	child.spec=rolled
	child.source=source
	child.court=court
	child.duel=duel
	child.cfg=Tuning.value(row.tuning).duplicate(true)
	var rates := Tuning.arr("spell.size_speed")
	var masses := Tuning.arr("spell.size_mass")
	var radii := Tuning.arr("spell.size_radius")
	var room_cap := float(home.room.limits().max_J)
	var modifier := float(masses[tier])*float(rates[tier])/(float(masses[spec.size_class])*float(rates[spec.size_class]))
	budget=minf(room_cap,budget*modifier*boost)
	child.budget=budget
	child.share=Plan.recipe(rolled,home.room.limits()).effects
	child.trial_id=trial_id
	child.cast_id=cast_id
	child.rng=VfxSeed.rng(cast_id,"size_order",home.room.seed_of())
	child.struck=struck
	child.blocked=blocked
	child.told=told
	child.set_meta(&"rolled_receipt",spec.subject+"+"+spec.payload)
	if arrival:
		child.set_meta(&"rolled_arrival",true)
	if caster_first and spec.payload=="size":
		var k := float(radii[tier])/float(radii[1])
		for field: String in ["nova_m","ring_m","wall_m","half_m","raise_m","bolt_m","radius_m"]:
			if child.cfg.get(field) is float or child.cfg.get(field) is int:
				child.cfg[field]=float(child.cfg[field])*sqrt(k)
	child.body_affected.connect(_landed)
	child.tree_exiting.connect(_finished)
	add_child(child)
	note("rolled",order)
	child.start()
	_keep_identity()


func _landed(f: Fighter) -> void:
	body_affected.emit(f)


func _finished() -> void:
	if is_instance_valid(actor) and actor.has_meta(&"field_landed"):
		set_meta(&"field_landed",true)


func _keep_identity() -> void:
	if caster_first:
		for p: SolidPieces.Piece in thrown:
			if p.state==SolidPieces.FLY and p.caster==source and p.cast==cast_id and not p.has_meta(&"wild_tier"):
				p.set_meta(&"wild_tier",tier)
				p.school="chaos"


func step(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	if is_instance_valid(actor):
		_keep_identity()
		if actor.has_meta(&"field_landed"):
			set_meta(&"field_landed",true)
	else:
		_travel(dt)


func _travel(_dt: float) -> void:
	pass


func _matches(at: Vector3, r: float) -> bool:
	if not trap.is_empty() and trap.at.distance_to(at)<=r+float(trap.r):
		return true
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius:
			return true
	if is_instance_valid(actor):
		for name_: String in ["fields","marks","pops","gates","posts"]:
			if not name_ in actor or not actor.get(name_) is Array:
				continue
			for q: Variant in actor.get(name_):
				if q is Dictionary and q.has("at") and q.at is Vector3 and q.at.distance_to(at)<=r+float(q.get("r",0.36)):
					return true
		if "jet" in actor and actor.jet is Dictionary and actor.jet.has("from") and actor.jet.has("to"):
			var q: Dictionary=actor.jet
			if Geometry3D.get_closest_point_to_segment(at,q.from,q.to).distance_to(at)<=r+0.24:
				return true
	if coat>0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at)<=r+0.74:
		return true
	return false


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if retired:
		return
	if school=="time" and _matches(at,r):
		marker=at
		end_at=age+float(cfg.fade_s)
		note("rewound",at)
		retire()
	elif is_instance_valid(actor):
		actor.felt(school,at,r,energy,from)


func water(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.water(at,r)
func cold(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.cold(at,r)
func flame(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.flame(at,r)
func blade(a: Vector3,b: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.blade(a,b,r)
func arcane(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.arcane(at,r)
func shade(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.shade(at,r)
func gust(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.gust(at,r)
func shatter(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.shatter(at,r)
func spark(at: Vector3,r: float) -> void:
	if is_instance_valid(actor) and not retired: actor.spark(at,r)
func meets() -> bool:
	return true
func hazard(at: Vector3) -> Vector3:
	return actor.hazard(at) if is_instance_valid(actor) and not retired else Vector3.INF
func obscures(a: Vector3,b: Vector3) -> bool:
	return is_instance_valid(actor) and not retired and actor.obscures(a,b)
func ice_points() -> Array:
	return actor.ice_points() if is_instance_valid(actor) and not retired else []
func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	if is_instance_valid(actor) and not retired and actor.has_method(&"lit_segment"):
		actor.lit_segment(a,b,width,skin)


func retire() -> void:
	if retired:
		return
	super()
	if active!=null and active.in_flight():
		active.state=SolidPieces.GONE
	if is_instance_valid(actor) and not actor.retired:
		actor.retire()


func over() -> bool:
	return age>end_at and not is_instance_valid(actor) and (active==null or not active.in_flight())


## The child already paints its own matter via PairForms. Only the
## parent crest is submitted to our halo. A combined view for captures
## samples those same two painters once, without another gameplay step.
func paint(out: Array) -> void:
	if is_instance_valid(actor):
		actor.paint(out)
	paint_roll(out)


func _process(_dt: float) -> void:
	if not is_instance_valid(halo):
		return
	var out := []
	paint_roll(out)
	halo.set_cubes(out)


func paint_roll(out: Array) -> void:
	var still := is_instance_valid(court.hud) and court.hud.reduce_motion
	var turn := 0.0 if still else age*3.51
	if spec.form == "wall" and is_instance_valid(actor) and not retired and not actor.retired:
		_crest(out,turn)
	if age >= end_at:
		return
	var width := 0.036+0.026*tier
	var d := ev.aim_dir
	var x := d.cross(UP).normalized()
	var a := ev.tip
	var b := a+d*1.14
	if marker.is_finite():
		b=marker
		a=marker-d*0.53 if not retired or still else marker.lerp(ev.tip,clampf(1.0-(end_at-age)/float(cfg.fade_s),0.0,1.0))
	var color := tell_ink if settled.is_empty() else settled_ink
	for j in 3:
		for i in 13:
			var u := i/12.0
			var t := turn+TAU*(u+j/3.0)
			var at := a.lerp(b,u)+(x*cos(t)+UP*sin(t))*width*2.45
			out.append(VoxelShape.cube(at,width,color if j==1 else (PINK if caster_first else GOLD),1.02))


## Follow actual wall sites, never an intended position behind cover.
## Wild has a crooked, tiered crown. Wager carries a split prism.
func _crest(out: Array, turn: float) -> void:
	var x := ev.aim_dir.cross(UP).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	var count := 0
	for group: String in ["marks","fields"]:
		if not group in actor or not actor.get(group) is Array:
			continue
		for site: Variant in actor.get(group):
			if not site is Dictionary or not site.get("at") is Vector3:
				continue
			var foot: Vector3 = site.at
			if not foot.is_finite():
				continue
			var at := foot + UP*(1.36 + 0.12*tier + 0.053*sin(turn+count*1.71))
			out.append(VoxelShape.cube(at,0.163,settled_ink,1.20))
			if caster_first:
				for i in range(-1,2):
					var base := at + x*(0.25*i)
					var top := base + UP*(0.29+0.11*tier+0.12*i) + x*(0.09+0.044*sin(turn))
					Etch.line(out,at,base,0.094,settled_ink,0.94)
					Etch.line(out,base,top,0.093,PINK,0.91)
					out.append(VoxelShape.cube(top,0.121,settled_ink,1.24))
			else:
				for sign_: float in [-1.0,1.0]:
					var wing := at + x*sign_*0.34
					Etch.line(out,at-UP*0.59,wing,0.087,GOLD,0.93)
					Etch.line(out,wing,at+UP*0.46,0.095,settled_ink,1.08)
					out.append(VoxelShape.cube(wing,0.112,settled_ink,1.22))
			count+=1
			if count>=5:
				return
