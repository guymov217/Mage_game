extends "res://scripts/duel/pairs/sender_mine.gd"
## A wheel is bought in advance. Its payload stays changeable until a
## real opponent crosses a gate. Parked mines each own their phase.
const Cards := preload("res://scripts/duel/pairs/wheel_lots.gd")
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
var options := []
var touching := {}
var locked := ""
var boost := 1.0
var trail := {}


func start() -> void:
	options = Cards.pool(home.table(),spec.form,false)
	var receipt: Dictionary = spec.get_meta(Cards.TICKET,{})
	if receipt.is_empty() and ev.stroke!=null:
		receipt = ev.stroke.get_meta(Cards.TICKET,{})
	if options.is_empty() or receipt.get("origin","")!="levitation+chaos" or receipt.get("form","")!=spec.form or receipt.get("payer",-1)!=source.get_instance_id() or not receipt.get("tickets",[]).is_empty():
		retire()
		return
	boost = Tuning.f("chaos.power_ranked" if duel!=null and duel.opts.get("ranked",false) else "chaos.power")
	budget = minf(float(home.room.limits().max_J),budget*boost)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	return super(f,single) and Garden.opponent(self,f)


func _gate(a: Vector3,b: Vector3,normal: Vector3,r: float,mode: String,k := 1.0,single := 0) -> Dictionary:
	var q := super(a,b,normal,r,mode,k,single)
	var die := VfxSeed.rng(cast_id,"wheel."+str(q.id),home.room.seed_of())
	q["face"] = Die.pick(options,die)
	q["next"] = age+Tuning.f("combo.roulette.cycle_s")
	q["fixed"] = false
	q["turns"] = 0
	note("visible_face",q.face)
	return q


func _park(q: Dictionary) -> void:
	if q.mode!="park":
		q.next = age+Tuning.f("combo.roulette.cycle_s")
	super(q)


func _touch_gate(q: Dictionary) -> void:
	touching = q
	super(q)
	touching = {}


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if spent or not eligible(f) or (touching.is_empty() and gates.is_empty()):
		return false
	var q: Dictionary = touching if not touching.is_empty() else gates[0]
	if q.mode=="fall" or q.face not in options:
		return false
	var v := Knockback.com_velocity(f).slide(UP)
	if not super(f,p,at,d,k,frozen):
		return false
	locked = q.face
	note("rolled","levitation+"+locked)
	note("settled_gate",q.id)
	if locked=="arcane":
		ticket.clear()
		_ride(f,v)
	return true


func _ride(f: Fighter,v: Vector3) -> void:
	if not mobile(f) or f.holding!=null or f.state!="stand" or f.torso.freeze or f.has_meta(&"floor_door_cast") or RuneTrap._roots.has(f.get_instance_id()) or RuneTrap.has_status(f,"rooted"):
		return
	var speed := v.length()
	if speed<float(cfg.walk_mps):
		note("quiet_step",f.get_instance_id())
		return
	var k := clampf(Tuning.f("combo.payload_share")*minf(spec.power*boost,2.25),0.0,1.0)
	var cap := minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps))
	var extra_speed := speed*(Tuning.f("combo.momentum_mine.mult")-1.0)*k
	var gift := minf(cap,extra_speed)*clampf(float(home.room.yields(f)),0.0,1.0)
	if gift<=0.05 or Tuning.i("combo.zone_control_hits")<1 or not RuneTrap.claim_control(f,float(cfg.boost_s)):
		return
	var dv := Knockback._cap(f,v.normalized()*gift)
	if dv.length()<=0.04:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(dv*p.mass)
	trail = {"f":f,"at":f.torso.global_position,"born":age}
	note("borrowed",v)
	note("impulse",dv)
	note("boosted",f.get_instance_id())
	cue("hand_open",f.torso.global_position)


func _passenger(q: Dictionary) -> void:
	if locked=="space" and is_instance_valid(q.f) and Garden.still_opposed(source,q.f):
		super(q)


func upkeep(dt: float) -> void:
	for q: Dictionary in gates:
		if spent or q.mode!="park" or q.fixed or age<float(q.next):
			continue
		q.turns += 1
		var die := VfxSeed.rng(cast_id,"wheel."+str(q.id)+"."+str(q.turns),home.room.seed_of())
		q.face = Die.pick(options,die,q.face) if options.size()>1 else options[0]
		q.next = age+Tuning.f("combo.roulette.cycle_s")
		note("visible_face",q.face)
		note("cycled",q.id)
		cue("snow_glint",q.at)
	if not trail.is_empty() and (age-float(trail.born)>0.29 or not is_instance_valid(trail.f) or not trail.f.alive):
		trail.clear()
	super(dt)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="time" and not spent:
		for q: Dictionary in gates:
			if q.mode!="fall" and q.at.distance_to(at)<=r+float(q.r) and sees(q.at,at):
				q.fixed = true
				note("fixed",q.face)
	super(school,at,r,energy,from)


func extra() -> bool:
	return super() or not trail.is_empty()


func stop_all() -> void:
	trail.clear()
	touching.clear()
	super()


func paint(out: Array) -> void:
	if not retired and held>=0.0 and not jet.is_empty():
		var gleam_from: Vector3 = jet.from
		var gleam_to: Vector3 = jet.to
		var gleam_axis := gleam_from.direction_to(gleam_to)
		var gleam_span := gleam_from.distance_to(gleam_to)
		var gleam_side := gleam_axis.cross(UP if absf(gleam_axis.y)<0.97 else Vector3.FORWARD).normalized()
		var gleam_steps := clampi(ceili(gleam_span/0.087),1,268)
		var gleam_phase := 0.0 if quiet else age*2.81
		for facet_ix: int in gleam_steps:
			var facet_u := (facet_ix+0.5)/float(gleam_steps)
			var facet_lit := fposmod(facet_u*7.0-gleam_phase,1.0)<0.21
			if not facet_lit:
				continue
			var facet_p := gleam_from.lerp(gleam_to,facet_u)+gleam_side*sin(facet_u*PI*10.0-gleam_phase)*0.057
			out.append(VoxelShape.cube(facet_p,0.109 if facet_lit else 0.072,Color("ffe595") if facet_lit else Color("7fdef1"),1.39 if facet_lit else 0.81))
		# A stopped ray folds back against the pane. Open air gets no impact burst.
		var gleam_hit: Dictionary = jet.get("hit",{})
		if gleam_hit.get("ward",false) and gleam_span>0.24:
			for fold_side: int in [-1,1]:
				for fold_ix: int in 4:
					var folded := gleam_to-gleam_axis*(0.044+0.036*fold_ix)+gleam_side*fold_side*(0.067+0.054*fold_ix)
					out.append(VoxelShape.cube(folded,0.084,Color("b9fcff"),1.41))
	# A die changing faces has gaps in the outer rim. It closes on commitment.
	if spec.form=="wall":
		for rim_post: Dictionary in gates:
			if rim_post.mode!="park":
				continue
			var rim_axis := flat_aim().cross(UP)
			var rim_tint := Die.color(rim_post.face)
			var rim_clock := 0.0 if quiet or rim_post.fixed else age*0.71
			for rim_ix: int in 20:
				if rim_ix%5==0 and not rim_post.fixed:
					continue
				var rim_angle := rim_ix*TAU/20.0+rim_clock
				var rim_at: Vector3 = rim_post.at+(rim_axis*cos(rim_angle)+UP*sin(rim_angle))*0.529
				out.append(VoxelShape.cube(rim_at,0.141 if rim_ix%5==0 else 0.104,rim_tint if rim_ix%2 else LILAC,1.11))
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in gates:
		if q.mode=="fall":
			continue
		var tint := Die.color(q.face)
		var side: Vector3 = q.n.cross(UP).normalized()
		if side.is_zero_approx():
			side = flat_aim()
		var a: Vector3 = q.at
		out.append(VoxelShape.cube(a,0.25,tint,1.37))
		for i in 5:
			var angle := TAU*i/5.0+(0.0 if q.fixed else t*2.11)
			var d := side*cos(angle)+UP*sin(angle)
			var tip := a+d*0.36
			Ink.line(out,a+d*0.13,tip,0.073,tint,1.31)
			out.append(VoxelShape.cube(tip,0.097,LILAC if not q.fixed else Color.WHITE,1.14))
		if q.face=="arcane":
			for sign_: float in [-1.0,1.0]:
				Ink.line(out,a+side*0.31+UP*0.31,a+UP*(0.31+sign_*0.14),0.08,tint,1.2)
		else:
			Ink.line(out,a+UP*0.33,a+UP*0.53,0.078,tint,1.41)
	if not trail.is_empty() and is_instance_valid(trail.f) and is_instance_valid(trail.f.torso):
		Ink.line(out,trail.at,trail.f.torso.global_position,0.116,LILAC,1.24)
