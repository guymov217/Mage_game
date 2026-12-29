extends "res://scripts/duel/pairs/rolled_size.gd"
## The same random ticket can change bands on the way to an intercept.
## A Bolt selects its actor only when the real swept lens comes to rest.
var tape := {}
var reversed := false
var pools := {}


## Both bands read the very same ticket. Preserve the random stream
## used by the earlier distance draw, including its confidence roll.
var ticket := {}
var near_ink := Color.TRANSPARENT
var far_ink := Color.TRANSPARENT


static func _band(pool: Array, dice: RandomNumberGenerator, confidence: float, far: bool) -> Dictionary:
	var school := Die.pick(pool,dice)
	var visible := school if dice.randf()<confidence else Die.pick(pool,dice,school)
	return {"id":school,"hint":visible,"far":far}


static func issue(p: Dictionary, cast: int, seed_: int, confidence: float) -> Dictionary:
	var dice := VfxSeed.rng(cast,"size_pool",seed_)
	var threshold := dice.randf()
	var cursor := dice.state
	var near := _band(p.close,dice,confidence,false)
	dice.state = cursor
	var far := _band(p.far,dice,confidence,true)
	return {"threshold":threshold,"near":near,"far":far}


static func resolve(hand: Dictionary, distance_m: float) -> Dictionary:
	if float(hand.threshold)<smoothstep(1.85,Tuning.f("size.grow_range_m"),distance_m):
		return hand.far
	return hand.near


static func draw(p: Dictionary, cast: int, seed_: int, distance_m: float, confidence: float) -> Dictionary:
	return resolve(issue(p,cast,seed_,confidence),distance_m)


func _seed() -> void:
	if tier>=0:
		return
	tier=spec.size_class
	reversed=ev.result.glyphs[0].polarity==RecognitionResult.Polarity.REVERSED
	pools=Tuning.value("combo.chaos.range_pools")
	var length := ev.tip.distance_to(ev.lock_point)
	if spec.form=="imbue":
		length=0.0
	elif spec.form in ["nova","burst"]:
		length=spec.radius_m
	ticket=issue(pools,cast_id,home.room.seed_of(),float(cfg.tell))
	near_ink=Die.color(ticket.near.id)
	far_ink=Die.color(ticket.far.id)
	tape=resolve(ticket,length)
	hint=tape.hint


func start() -> void:
	_setup()
	if spec.form!="bolt":
		_delegate(tape.id)
		return
	active=throw_body("size",budget,_contact,_portrait,ev.tip,ev.aim_dir,float(cfg.speed_mps))
	if active!=null:
		active.hits=active.bounces+1
		active.kind="blunt"
		active.can_sever=false
		active.g=0.0
		active.g_after=0.0
		active.set_meta(&"waxing_lens",{"k":1.0})
		_travel(0.0)
		note("launched",active.id)


func _aperture(m: float) -> float:
	var u := clampf(m/Tuning.f("size.grow_range_m"),0.0,1.0)
	if active.has_meta(&"ord_pinched"):
		return Tuning.f("size.min_scale")
	return lerpf(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),1.0-u if reversed else u)


func _travel(_dt: float) -> void:
	if active==null or not active.in_flight():
		return
	var native := _aperture(ev.tip.distance_to(active.pos))
	var k := clampf(native*float(active.get_meta(&"lens_factor",1.0)),Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	active.set_meta(&"lens_native",native)
	var face: Dictionary=active.get_meta(&"waxing_lens")
	face.k=k
	active.mass_kg=budget*minf(1.0,k/Tuning.f("size.min_scale")/Tuning.f("size.max_mass_mult"))/float(cfg.speed_mps)
	active.radius=float(cfg.radius_m)*k
	active.clash_r=active.radius+0.018
	active.size_m=2.0*active.radius
	active.half=Vector3.ZERO


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or awake or p!=active or not hit.get("first",false) or hit.get("curtain",false):
		return
	p.state=SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	if p.caster!=source or p.cast!=cast_id:
		return
	var m := ev.tip.distance_to(hit.at)
	var k := clampf(_aperture(m)*float(p.get_meta(&"lens_factor",1.0)),Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	p.set_meta(&"measure_k",k)
	tape=resolve(ticket,m)
	marker=hit.at
	end_at=age+float(cfg.fade_s)
	note("settled_m",m)
	note("far",tape.far)
	_delegate(tape.id,true)
	if is_instance_valid(actor):
		# Initialize the real rolled actor without launching a second Bolt.
		# The original matter and hit record go through its ordinary arrival.
		actor._arrive(p,hit)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	if not retired and school=="size" and active!=null and active.in_flight() and active.pos.distance_to(at)<=r+active.radius:
		active.set_meta(&"ord_pinched",true)
		_travel(0.0)
	super(school,at,r,energy,from)


func _portrait(time: float, _speed: float) -> Array:
	var out := []
	if active==null:
		return out
	var k := float(active.get_meta(&"waxing_lens").k)
	var turn := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else time*3.1
	var band := resolve(ticket,active.pos.distance_to(ev.tip))
	var tint := far_ink if band.far else near_ink
	for j in 3:
		for i in 10:
			var a := TAU*i/10.0+turn+j*0.22
			var v := Vector3(cos(a),sin(a),0.0).rotated(UP,j*PI/3.0)
			out.append(VoxelShape.cube(v*k*0.124,0.052*k,GOLD if i%3==0 else tint,1.07))
	return out
