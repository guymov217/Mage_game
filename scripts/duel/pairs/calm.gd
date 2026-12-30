extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Eye contact grants composure, never a new hand or a healed voxel.
## On the other side, a single living vine tugs only one ankle.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MINT := Color("9bf5a0")
const MOSS := Color("429a55")
const CALM := &"ord_calm_hand"
var hands := {}
var knots := {}
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func core() -> Color:
	return MINT


func _friend(f: Fighter) -> bool:
	return Suture.friendly(self,f) and not DuelDodge.passing(f) and not f.untouchable and is_instance_valid(f.torso)


func _steady(f: Fighter) -> bool:
	if retired or _broken or not _friend(f) or (f!=source and not Sight.sees(self,f,Sight.point(source))):
		return false
	var id := f.get_instance_id()
	if hands.has(id):
		if spec.form=="beam":
			hands[id].end = age+Tuning.f("combo.calm.s")
		return false
	if f.has_meta(CALM) or struck.has(id):
		return false
	f.set_meta(CALM,get_instance_id())
	hands[id] = {"f":f,"end":age+Tuning.f("combo.calm.s")}
	struck[id] = true
	note("calmed",id)
	cue("snow_glint",Sight.point(f))
	return true


func _strike_eye(f: Fighter) -> bool:
	if retired or f==source or not is_instance_valid(f):
		return false
	if _friend(f):
		return _steady(f)
	return Garden.opponent(self,f) and super(f)


func _meet(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster!=source or p.has_meta(&"catcher_hold") or retired or hit.get("curtain",false):
		return
	if p.ward_hit or hit.get("ward",false):
		p.state = SolidPieces.GONE
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and f!=source and _friend(f) and not p.has_meta(&"unfocused"):
		p.state = SolidPieces.GONE
		if not _steady(f):
			_through(p,f,hit.at,hit.dir)
		return
	super(p,hit)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0:
		super(h,p)


func imbue() -> void:
	super()
	_steady(source)


func gazed(f: Fighter,_brow: VoxelPart,_at: Vector3,first: bool) -> void:
	if not first:
		return
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	if not Garden.opponent(self,f) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or (f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0)):
		return
	var ankle := leg(f)
	if not is_instance_valid(ankle) or ankle.missing or ankle.severed:
		return
	var at := ground(ankle.global_position,1.47)
	if not at.is_finite() or not sees(at+UP*0.084,ankle.global_position) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := float(cfg.ankle_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<0.055:
		return
	var g := hold(f,at,span,{"limbs":[ankle],"colors":[MOSS,MINT,Lens.ROSE],"emit":0.36,"width_m":0.071,"turns":2.61})
	if g!=null:
		knots[id] = g
		note("ankle",ankle)
		cue("root_creep",at)


func _clear_hand(id: int) -> void:
	var f: Fighter = hands[id].f
	hands.erase(id)
	if is_instance_valid(f) and f.get_meta(CALM,0)==get_instance_id():
		f.remove_meta(CALM)
	note("faded",id)


func _ally_beam() -> void:
	if held<0.0 or jet.is_empty() or _broken or jet.hit.get("ward",false):
		return
	for f: Fighter in Growth.bodies():
		if f==source or not _friend(f):
			continue
		var a := f.torso.global_position
		var contact := Geometry3D.get_closest_point_to_segment(a,jet.from,jet.to)
		if contact.distance_to(a)<float(cfg.friend_m) and sees(jet.from,a):
			_steady(f)


func work(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive:
		retire()
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.caster!=source or p.ward_hit or p.has_meta(&"catcher_hold") or p.has_meta(&"unfocused"):
			continue
		if not sees(p.pos,p.pos+p.vel*dt*2.5):
			continue
		var hit := meet_friend(p)
		if not hit.is_empty():
			_meet(p,hit)
	super(dt)
	if retired:
		return
	if spec.form=="beam":
		_ally_beam()
	for id: int in hands.keys():
		var q: Dictionary = hands[id]
		if age>=float(q.end) or not _friend(q.f) or q.f.get_meta(CALM,0)!=get_instance_id() or (q.f==source and coat<=0.0):
			_clear_hand(id)
	for id: int in knots.keys():
		var g: Grip = knots[id]
		if not is_instance_valid(g) or g.done:
			knots.erase(id)
		elif not Garden.opponent(self,g.f) or g.f.has_meta(&"ord_clear_mind") or not is_instance_valid(g.limbs[0]) or g.limbs[0].severed:
			g.release("freed")
			knots.erase(id)


func flame(at: Vector3,r: float) -> void:
	for g: Grip in knots.values():
		if not is_instance_valid(g) or g.done or not is_instance_valid(g.limbs[0]):
			continue
		var foot: Vector3 = g.limbs[0].global_position
		if foot.distance_to(at)<=r+0.25 and sees(foot,at):
			g.burn()
			note("burnt",g.f.get_instance_id())


func busy() -> bool:
	return super() or not hands.is_empty() or not knots.is_empty()


func retire() -> void:
	if retired:
		return
	for id: int in hands.keys():
		_clear_hand(id)
	for g: Grip in knots.values():
		if is_instance_valid(g) and not g.done:
			g.release("spent")
	knots.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in hands.values():
		if not is_instance_valid(q.f):
			continue
		var eye := Sight.point(q.f)
		if not eye.is_finite():
			continue
		var side := flat_aim().cross(UP)
		var a := eye+UP*0.41
		for j: int in [-1,1]:
			var top := a+side*0.112*j+UP*(0.109+0.02*sin(t*3.27))
			var edge := a+side*0.184*j
			Ink.line(out,a,top,0.072,MINT,1.07)
			Ink.line(out,top,edge,0.06,Lens.ROSE,0.91)
			Ink.line(out,edge,a-UP*0.17,0.07,MINT,1.07)
		for s: String in ["L","R"]:
			if not q.f.arm.has(s):
				continue
			var p: VoxelPart = q.f.arm[s].fore
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			var hand := p.global_position
			for i in 6:
				var d := side.rotated(UP,i*TAU/6.0+0.67*t)
				var leaf := hand+d*0.17
				Ink.line(out,leaf,leaf+UP*0.13+d*0.052,0.051,MINT,0.96)
