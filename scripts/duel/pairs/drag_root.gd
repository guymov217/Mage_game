extends "res://scripts/duel/pairs/living_scale.gd"
## A walking anchor rides a boot. It limits the victim's escape, but
## also spoils the caster's next attempt to shove them off the ledge.
const Hedge := preload("res://scripts/duel/pairs/growing_screen.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const ANKLE := &"ord_drag_root"
const MINT := Color("75ffd4")
var knots := {}
var roots := []


func palette() -> Array:
	return [Hedge.BARK,Hedge.LEAF,MINT,Hedge.GOLD]


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and SpellHits.teammate(summoner_slot,source):
			return false
	return true


func _pin(f: Fighter,helping: bool) -> void:
	var id := f.get_instance_id()
	if knots.has(id) or f.has_meta(ANKLE) or f.has_meta(&"ord_gravepost") or f.has_meta(&"floor_door_cast") or not mobile(f) or DuelDodge.passing(f):
		return
	var shoe := leg(f)
	if not is_instance_valid(shoe) or shoe.missing or shoe.severed:
		return
	var foot := ground(shoe.global_position,1.72)
	if not foot.is_finite() or not sees(foot+UP*0.09,shoe.global_position):
		return
	var span := minf(Tuning.f("combo.life_nature.anchor_s"),Tuning.f("rune.control_max_s"))
	if not helping:
		span = control(f,span)
	if span<=0.0:
		return
	f.set_meta(ANKLE,get_instance_id())
	knots[id] = {"f":f,"p":shoe,"help":helping,"born":age,"end":age+span}
	note("brace" if helping else "drag",id)
	cue("root_creep",foot)


func received(f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void:
	_pin(f,false)


func aid(f: Fighter,_p: VoxelPart,_d: Vector3) -> void:
	if not Suture.friendly(self,f):
		return
	var cuts := Suture.wounds(f)
	var sealed := not cuts.is_empty() and Suture.close(cuts[0])
	if sealed:
		note("sealed",cuts[0])
	_pin(f,true)
	if spec.form=="rune" and not sealed and not knots.has(f.get_instance_id()):
		assisted.erase(f.get_instance_id())


func _assist(f: Fighter) -> void:
	var id := f.get_instance_id()
	if not assisted.has(id) and Suture.friendly(self,f) and home.can_hit(f) and is_instance_valid(f.torso) and not DuelDodge.passing(f):
		assisted[id] = true
		aid(f,f.torso,flat_aim())


func imbue() -> void:
	super()
	_assist(source)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if is_instance_valid(jet.hit.get("fighter")):
		_impact(jet.hit.fighter,jet.hit.part,jet.to,jet.dir,0.84,false)
	if age<beam_due:
		return
	beam_due = age+float(cfg.read_s)
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or not is_instance_valid(f.torso):
			continue
		var at := f.torso.global_position
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to))<float(cfg.beam_width) and sees(jet.from,at):
			_assist(f)


func setup_site(q: Dictionary) -> void:
	if spec.form in ["wall","raise"]:
		Hedge.add(self,q.at,0.48,1.63 if spec.form=="wall" else 2.44,age,float(cfg.grow_s),q.end)
		q["planted"] = true


func _sweep(q: Dictionary) -> void:
	if q.get("planted",false) and not roots.any(func(v):return v.at==q.at):
		return
	super(q)
	if spec.form not in ["wall","raise","nova","rune"]:
		return
	var a: Vector3 = q.at+UP*0.88
	var r := float(cfg.grip_m) if spec.form=="raise" else float(q.r)
	for f: Fighter in Growth.bodies():
		if not Suture.friendly(self,f) or not is_instance_valid(f.torso) or (f==source and spec.form=="rune"):
			continue
		var b := f.torso.global_position
		if flat_gap(f,q.at)<=r and absf(b.y-a.y)<1.48 and sees(a,b):
			_assist(f)


func _stepper() -> void:
	super()
	if trap.is_empty() or age<float(trap.arm):
		return
	for f: Fighter in Growth.bodies():
		if f!=source and Suture.friendly(self,f) and not f.in_air() and is_instance_valid(f.torso) and flat_gap(f,trap.at)<=float(trap.r) and sees(trap.at+UP*0.17,f.torso.global_position):
			_assist(f)
			if not assisted.has(f.get_instance_id()):
				continue
			note("sprung",f)
			trap.clear()
			return


func _untie(id: int,why: String) -> void:
	var q: Dictionary = knots[id]
	knots.erase(id)
	if is_instance_valid(q.f) and q.f.get_meta(ANKLE,0)==get_instance_id():
		q.f.remove_meta(ANKLE)
	note(why,id)


func _alive(q: Dictionary) -> bool:
	if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
		return false
	if q.f.get_meta(ANKLE,0)!=get_instance_id() or q.f.has_meta(&"floor_door_cast") or q.f.state=="down":
		return false
	return Suture.friendly(self,q.f) if q.help else eligible(q.f)


func upkeep(_dt: float) -> void:
	for id: int in knots.keys():
		if not _alive(knots[id]):
			_untie(id,"freed")
	roots = roots.filter(func(q):return Hedge.living(self,q))
	if roots.is_empty():
		Hedge.detach(self)


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in knots.keys():
		var q: Dictionary = knots[id]
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.global_position
		if a.distance_to(at)>r+float(cfg.ankle_m) or not sees(at,a):
			continue
		_untie(id,"burnt")
		cue("root_snap",a)
		splash(a,UP,11,1.59,0.071,[Hedge.BARK,Hedge.GOLD,Hedge.JADE],0.52)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("burnt",at)
	Hedge.sever(self,at,at+UP*0.09,r,"burnt")
	for q: Dictionary in fields.duplicate():
		var a: Vector3 = q.at+UP*0.31
		if a.distance_to(at)<=r+0.62 and sees(at,a):
			finish(q)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	if not retired:
		Hedge.sever(self,a,b,r,"cut")


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	return Hedge.cross(self,p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	return Hedge.stop(self,p,cut)


func extra() -> bool:
	return not knots.is_empty() or not roots.is_empty()


func stop_all() -> void:
	for id: int in knots.keys():
		_untie(id,"freed")
	Hedge.detach(self)
	roots.clear()


func paint(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	# Each warning grows at the real planting site. At bloom its live actor takes over.
	var across := flat_aim().cross(UP)
	for site: Dictionary in marks:
		var foot: Vector3 = site.at+UP*0.055
		var reach := clampf(float(site.r)*0.63,0.32,0.55)
		var pulse := 0.65 if quiet else clampf((age-float(site.born))/maxf(0.01,float(site.due)-float(site.born)),0.0,1.0)
		for sign_ in [-1.0,1.0]:
			var flank: Vector3 = across*sign_*reach
			var elbow := foot+flank*0.88+UP*0.071
			var claw := foot+flank*(0.78-0.28*pulse)+UP*0.237
			Ink.line(out,foot-flank*0.37+UP*0.13,elbow,0.083,Hedge.BARK,0.16)
			Ink.line(out,elbow,claw,0.085,MINT,0.62)
			Ink.line(out,claw,claw-flank*0.25-UP*0.068,0.072,Hedge.GOLD,0.98)
	details(out)


func details(out: Array) -> void:
	if held>=0.0 and not retired and not jet.is_empty():
		for segment in 8:
			var stem_a: Vector3 = jet.from.lerp(jet.to,segment/8.0)
			var stem_b: Vector3 = jet.from.lerp(jet.to,(segment+1)/8.0)
			Ink.line(out,stem_a,stem_b,0.084,Hedge.GOLD if segment%4==1 else MINT,1.09)
	if spec.form=="wall":
		var snare_axis := flat_aim().cross(UP)
		for stem: Dictionary in roots:
			var rise := Hedge.height(self,stem)
			if rise<0.17 or not Hedge.living(self,stem):
				continue
			var reach := float(stem.r)*minf(1.0,rise/float(stem.high))
			for flank: float in [-1.0,1.0]:
				var hook: Vector3 = stem.at+snare_axis*flank*reach+UP*0.071
				var knee: Vector3 = stem.at+(snare_axis*flank*0.61+UP*0.96)*reach
				Ink.line(out,stem.at+UP*0.21,knee,0.113,Hedge.BARK,0.47)
				Ink.line(out,knee,hook,0.106,MINT,0.87)
				Ink.line(out,hook,hook-snare_axis*flank*reach*0.42,0.087,Hedge.GOLD,1.06)
	var t := 0.0 if quiet else age
	Hedge.draw(self,out,t)
	for q: Dictionary in knots.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.global_position
		var b := ground(a,1.72)
		if not b.is_finite():
			continue
		var twist := clampf((age-float(q.born))*5.73,0.0,1.0)
		var drag: Vector3 = q.p.linear_velocity.slide(UP).limit_length(2.14)*0.12
		for j in 5:
			var d := flat_aim().rotated(UP,j*TAU/5.0)
			var high := a+UP*0.13+d*0.119
			var mid := a.lerp(b,0.53)+d.rotated(UP,0.9)*0.22
			var low := b+UP*0.054+d*0.34-drag
			Ink.line(out,high,mid,0.093,MINT if q.help else Hedge.LEAF,0.66)
			Ink.line(out,mid,mid.lerp(low,twist),0.119,Hedge.BARK)
			Ink.line(out,low,low+UP*(0.083+0.039*sin(4.7*t+j))+d*0.12,0.078,Hedge.GOLD)
			Ink.line(out,high,high+UP*0.14+d*0.156,0.061,Hedge.LEAF,0.54)
