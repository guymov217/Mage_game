extends "res://scripts/duel/pairs/transmute_cast.gd"
## The lob converts a real chunk or one small freestanding prop. One
## loose hazard per cast, including Burst and Nova. Surfaces never
## multiply the caster's wound, and an occupied coat never fires twice.
const Pad := preload("res://scripts/duel/pairs/rubber_plate.gd")
const Cut := preload("res://scripts/duel/pairs/cut_panel.gd")
const TANGERINE := Color("e87534")
const HONEY := Color("ffd577")
const SEAM := Color("6e3540")
const CHALK := Color("fff1c9")
var pads := []
var ball := {}
var made := false
var pinched := false
var neutral := false
var bounces := 0
var squash := -2.0
var probe := PhysicsShapeQueryParameters3D.new()


func start() -> void:
	pinched = ev.result!=null and ev.result.glyphs.size()>=2 and ev.result.glyphs[1].polarity==RecognitionResult.Polarity.REVERSED
	var sphere := SphereShape3D.new()
	sphere.radius = float(cfg.ball_m)
	probe.shape = sphere
	probe.collision_mask = MASK
	super()


func release_look() -> Dictionary:
	return {"chunks":[TANGERINE,HONEY,SEAM],"sparks":[CHALK,HONEY],"n":11,"light":HONEY}


func _pad(p: VoxelPart, at := Vector3.INF) -> void:
	if pinched:
		if p.has_meta(Pad.KEY):
			var old: Dictionary = p.get_meta(Pad.KEY)
			var owner := (old.c as WeakRef).get_ref() as Node
			if is_instance_valid(owner):
				Pad.lift(owner,old)
				note("unpadded")
		return
	var s := Pad.put(self,p,float(cfg.wear_s),at)
	if not s.is_empty():
		pads.append(s)


func imbue() -> void:
	super()
	_pad(source.torso)


func _mark_material(q: Dictionary, h: HitEvent, before: int, speed: float, look: Dictionary) -> void:
	if q.f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
	q["rubber_face"] = true
	super(q,h,before,speed,look)


func _receive_matter(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or q.f.untouchable:
		stamps.erase(q)
		return
	if q.has("arrival"):
		var arrival: Dictionary = q.ticket.get_meta(&"forge_arrival",{})
		if arrival.get("status",0)==1:
			var section: VoxelPart = arrival.get("receiver")
			if not is_instance_valid(section) or section.fighter!=q.f or section.missing or section.severed or section.freeze or section.stone:
				stamps.erase(q)
				return
			q.p = section
			q.lp = section.to_local(q.ticket.point)
	super(q)


func dress(q: Dictionary) -> void:
	if q.has("rolling"):
		note("rolled_hit",q.f.get_instance_id())
		return
	if q.get("deflated",false):
		return
	var at: Vector3 = q.p.to_global(q.lp)
	_pad(q.p,at)
	if q.has("rebound") and not Knockback.guarded(q.f):
		Knockback.push_only(q.f,Knockback.body_mass(q.f)*0.92,q.rebound,at,"size",false,q.p)
		note("rebound",q.f.get_instance_id())


func _free_at(a: Vector3,omit: Breakable = null) -> bool:
	probe.transform = Transform3D(Basis.IDENTITY,a)
	probe.motion = Vector3.ZERO
	var excluded: Array[RID] = []
	if is_instance_valid(omit):
		excluded.append(omit.get_rid())
	probe.exclude = excluded
	var clear := get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()
	probe.exclude = []
	return clear


func _inflate(at: Vector3,d: Vector3,speed: float) -> void:
	if made or pinched or not at.is_finite():
		return
	made = true
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var v := flat*float(cfg.ball_mps)*clampf(speed,0.55,1.0)+UP*2.87
	ball = {"at":at,"v":v,"r":float(cfg.ball_m),"born":age,"end":age+Tuning.f("combo.rubber.bounce_s")}
	note("inflated",at)
	cue("orb_seat",at)


func obstacle(b: Breakable,a: Vector3,n: Vector3,d: Vector3) -> void:
	if made or pinched or not is_instance_valid(b) or b.broken or b.topples or b.structure!=null:
		return
	var reach := float(cfg.ball_m)
	var options := Cut.cut(b,a,d,0.74,1,false)
	var cells := Cut.take(self,options)
	if cells.is_empty():
		return
	var piece: Dictionary = cells.front()
	# An isolated crate is removed in full. A big prop gives one chip
	# and the ball starts outside the surviving face, never behind it.
	var whole: bool = piece.cell.is_empty()
	var at: Vector3 = piece.at if whole else a+n.normalized()*(reach+0.055)
	var foot := ground(at+UP*0.17,reach+0.41)
	if foot.is_finite() and foot.y<=at.y:
		at.y = maxf(at.y,foot.y+reach+0.04)
	if not _free_at(at,b if whole else null):
		Cut.release(self,cells)
		return
	var prop_number := b.pid
	if Cut.remove(self,cells)==1:
		_inflate(at,d if whole else d.bounce(n.normalized()),1.0)
		note("piece_taken",prop_number)


func pave(_p: SolidPieces.Piece,hit: Dictionary) -> bool:
	if is_instance_valid(SolidPieces.breakable_of(hit.get("collider"))):
		return true
	return false


func present(q: Dictionary) -> void:
	if made or pinched or q.single!=0 or spec.form in ["wall","raise","imbue"]:
		return
	if spec.form=="nova":
		var nearest: Breakable
		var best := float(q.r)
		var center: Vector3 = q.at+UP*0.74
		for b: Breakable in Breakable.all:
			if not is_instance_valid(b) or b.broken or b.structure!=null or b.topples:
				continue
			var pos := b.global_position
			if center.distance_to(pos)<best:
				var ray := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,pos,MASK))
				if ray.get("collider")==b:
					best = center.distance_to(pos)
					nearest = b
		if nearest!=null:
			var face := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center,nearest.global_position,MASK))
			if face.get("collider")==nearest:
				obstacle(nearest,face.position,face.normal,center.direction_to(nearest.global_position))
		return
	var at: Vector3 = q.at+UP*(float(cfg.ball_m)+0.06)
	if _free_at(at):
		_inflate(at,flat_aim(),0.86 if spec.form=="rune" else 0.67)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	# Ward and the wound see the approaching wave. The runner's
	# reflected stride only decides the later accepted recoil.
	if not super(f,p,at,d,k,frozen):
		return false
	if spec.form in ["wall","raise","rune","nova"]:
		var q: Dictionary = stamps.back()
		var v := f.torso.linear_velocity.slide(UP)
		var n := d.slide(UP).normalized()
		q["incoming"] = q.d
		if v.length()>0.21 and not n.is_zero_approx() and n.dot(v)<0.0:
			q.d = v.bounce(n).normalized()
		if not Knockback.guarded(f):
			q["rebound"] = q.d+UP*(0.61 if spec.form=="rune" else 0.27)
	return true


func _pop() -> void:
	if not ball.is_empty():
		var a: Vector3 = ball.at
		ball.clear()
		splash(a,UP,9,1.71,0.063,[TANGERINE,HONEY,SEAM],0.55)
		note("flat",a)


func _body(at: Vector3,v: Vector3,r: float) -> bool:
	for f: Fighter in Growth.bodies():
		if not home.can_hit(f) or DuelDodge.passing(f) or struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var own := friend(f) if not f is Creature else _allied_summon(f)
		if own and not neutral:
			continue
		var part := brushes(f,at,r)
		if part==null:
			continue
		var spot := part.to_global(part.to_local(at).clamp(-part.half_ext,part.half_ext))
		if not sees(at,spot):
			continue
		var dir := v.normalized()
		var id := f.get_instance_id()
		if warded(f,dir,spot,"alchemy"):
			return true
		var factor := clampf(v.length()/float(cfg.ball_mps),0.17,1.0)
		if own:
			# Friendly bank shots move the owner or a teammate but
			# never manufacture friendly damage or a new damage credit.
			blocked[id] = true
			if not Knockback.guarded(f):
				Knockback.push_only(f,Knockback.body_mass(f)*factor*1.34,dir,spot,"size",false,part)
				note("own_goal",id)
		else:
			if not _bank_hit(f,part,spot,dir,factor):
				continue
		return true
	return false


func _bank_hit(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	# A moving ball transfers momentum; it does not transmute a
	# second prop or an unrelated piece of armour.
	if not eligible(f) or struck.has(f.get_instance_id()) or p.missing or p.severed:
		return false
	var before: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*k,"alchemy")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*sqrt(k))
	h.set_meta(&"transmute_owner",get_instance_id())
	var stamp := {"f":f,"p":p,"lp":p.to_local(h.point),"cell":{},"d":d,"k":k,"due":age,
		"contact_school":"size","rolling":true}
	_mark_material(stamp,h,before,float(cfg.push_mps)*1.53*k/maxf(Tuning.f("knockback.gain_hit"),0.1),Etch.pay(false))
	return true


func _move_ball(dt: float) -> void:
	if age>=float(ball.end) or bounces>=int(cfg.ball_cap_n):
		_pop()
		return
	var a: Vector3 = ball.at
	var v: Vector3 = ball.v
	var r := float(ball.r)
	if age-float(ball.born)<float(cfg.ball_touch_s):
		return
	v -= UP*float(cfg.ball_drop_mps2)*dt
	var move := v*dt
	probe.transform = Transform3D(Basis.IDENTITY,a)
	probe.motion = move
	var world := get_world_3d().direct_space_state
	var fractions := world.cast_motion(probe)
	if fractions.is_empty():
		_pop()
		return
	var free := float(fractions[0])
	var next := a+move*free
	if _body(next,v,r):
		v = -v*0.74+UP*1.48
		next = a
		_bounced(a)
	elif free<1.0:
		probe.transform = Transform3D(Basis.IDENTITY,a+move*float(fractions[1]))
		probe.motion = Vector3.ZERO
		var hit := world.get_rest_info(probe)
		if hit.is_empty():
			hit = world.intersect_ray(PhysicsRayQueryParameters3D.create(a,next+move.normalized()*(r+0.03),MASK))
		if hit.is_empty() or (hit.normal as Vector3).is_zero_approx():
			_pop()
			return
		var n: Vector3 = hit.normal
		v = v.bounce(n.normalized())*float(cfg.bounce_k)
		next += n*0.006
		_bounced(next)
		if v.length()<1.93 or (n.y>0.61 and absf(v.y)<0.45):
			_pop()
			return
	ball.at = next
	ball.v = v.limit_length(float(cfg.ball_mps)*1.32)


func _bounced(a: Vector3) -> void:
	squash = age
	bounces += 1
	neutral = true
	note("banks",bounces)
	cue("rock_knock",a)


func travel(dt: float) -> void:
	for q: Dictionary in pads.duplicate():
		if not Pad.live(self,q) or (q.f==source and coat<=0.0) or (q.f!=source and not _still_opposed(q.f)):
			Pad.lift(self,q)
			pads.erase(q)
	if not ball.is_empty():
		_move_ball(dt)


func extra() -> bool:
	return not pads.is_empty() or not ball.is_empty()


func clear_all() -> void:
	for q: Dictionary in pads:
		Pad.lift(self,q)
	pads.clear()
	ball.clear()


func counter(at: Vector3,r: float) -> void:
	# Size can arrive between the real wound and dressing its limb.
	# Keep that wound and ordinary push but cancel rubber effects.
	for q: Dictionary in stamps:
		if not q.has("rolling") and is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<=r+0.27:
			q["deflated"] = true
			q.d = q.get("incoming",q.d)
	if not ball.is_empty() and at.distance_to(ball.at)<=r+float(ball.r):
		_pop()
	for q: Dictionary in pads.duplicate():
		if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<=r+0.27:
			Pad.lift(self,q)
			pads.erase(q)
			note("unpadded")


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired:
		return
	if school=="size":
		counter(at,r)
	if not ball.is_empty() and school=="blades" and energy>=Tuning.f("combo.rubber.puncture_J") and at.distance_to(ball.at)<=r+float(ball.r):
		_pop()


func _ball_skin(out: Array,a: Vector3,r: float,split: float) -> void:
	var w := r*0.30
	for y in range(-3,4):
		for z in range(-3,4):
			for x in range(-3,4):
				var v := Vector3(x,y,z)
				if v.length_squared()>11.0 or v.length_squared()<5.0:
					continue
				var col := SEAM if x==0 or z==0 else CHALK if y==0 else HONEY if y>=2 else TANGERINE
				var offset := v.rotated(Vector3.BACK,split)*w
				if not quiet:
					offset.y *= lerpf(0.64,1.0,clampf((age-squash)*8.8,0.0,1.0))
				out.append(VoxelShape.cube(a+offset,w*1.08,col,0.27))


func paint(out: Array) -> void:
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var a: Vector3 = q.at
		var side := flat_aim().cross(UP)
		var ready := q in fields
		var high := 1.72 if spec.form in ["wall","raise"] and ready else 0.25
		var w := minf(0.53,float(q.r)*0.39)
		for i in 21:
			var t := i/20.0
			var step := side*(absf(fmod(t*4.0,1.0)-0.5)*4.0-1.0)
			var at := a+step*w+UP*(0.065+t*high)
			if high<0.45:
				at += flat_aim()*(2.0*t-1.0)*w
			out.append(VoxelShape.cube(at,0.119,TANGERINE if i%4 else HONEY,0.74 if ready else 0.33))
		for j in 8:
			out.append(VoxelShape.cube(a+UP*high+side*w*(2.0*j/7.0-1.0),0.122,SEAM if ready else HONEY,0.46))
	for q: Dictionary in pads:
		if not is_instance_valid(q.p) or q.finished:
			continue
		var p: VoxelPart = q.p
		for i in 14:
			var side := Vector3.RIGHT.rotated(UP,i*TAU/14.0)
			var at := p.to_global(side*(p.half_ext+Vector3.ONE*0.064))
			out.append(VoxelShape.cube(at,0.117,HONEY if i%3 else SEAM,0.58))
	if not jet.is_empty():
		for i in 67:
			out.append(VoxelShape.cube(jet.from.lerp(jet.to,float(i)/66.0),0.093,HONEY if i%3 else TANGERINE,0.89))
	if not ball.is_empty():
		var t := age-float(ball.born)
		var r := float(ball.r)*lerpf(0.24,1.0,minf(1.0,t/float(cfg.ball_touch_s)))
		_ball_skin(out,ball.at,r,0.0 if quiet else t*7.2)
		for j in 4:
			var a: Vector3 = ball.at+ball.v*float(j+1)*0.045
			if not sees(ball.at,a):
				break
			out.append(VoxelShape.cube(a,0.097-0.01*j,CHALK,0.82))
