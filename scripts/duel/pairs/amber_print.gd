extends "res://scripts/duel/pairs/amber_contact.gd"
## A flash in slowed time fixes somebody's exact pose as a life-size figure of standing amber light (amber_statue.gd). He is free
## again a third of a second later and walks out of it; the figure stays, solid, lights the hall, and bursts when a body or a
## great blow meets it. Cover and a mark where there was nothing. It also shows what shadow and illusion hide, for that moment.
## Never blinds, follows or copies what he does. Shadow puts its light out, chaos cracks it.
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const Statue := preload("res://scripts/duel/pairs/amber_statue.gd")
const DAWN := Color("fffbe0")
const WAX := Color("d9883d")
var faces: Array = []                # Statue
var lit := {}                        # id -> [fighter, until]
var left := {}                       # id -> how many figures he has left in this cast
var scan_at := 0.0
var step_to := Vector3.ZERO          # the Imbue sets its wearer aside
var step_until := -1.0
var _flashes: Array = []             # the slowed places, while they are drawn
var _gates: Array = []               # and the posts of the pane


func release_look() -> Dictionary:
	return {"chunks":[WAX,HONEY],"light":DAWN,"sparks":[PEARL,DAWN],"n":14}


func life() -> float:
	return float(cfg.raise_s if spec.form == "raise" else cfg.short_s if spec.form == "burst" else cfg.stand_s)


# ------------------------------------------------------------------------------------------------ the figures

func leave(f: Fighter, point := Vector3.INF, wait := 0.0) -> Statue:
	if retired or faces.size() >= int(cfg.frames) or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return null
	var s := Statue.new()
	add_child(s)
	if not s.stand(self, f, point if point.is_finite() else f.torso.global_position, life(), wait + float(cfg.develop_s)):
		s.queue_free()
		return null
	faces.append(s)
	left[f.get_instance_id()] = int(left.get(f.get_instance_id(), 0)) + 1
	note("printed", s.at)
	cue("snow_flash", s.at)
	return s


func _pocket(a: Vector3,b: Vector3) -> Dictionary:
	var q := super(a,b)
	if not q.is_empty():
		q["subjects"] = {}
		q["shone"] = false
	return q


func _flash(q: Dictionary) -> void:
	q.shone = true
	var hub: Vector3 = q.a.lerp(q.b,0.5)
	if q.a!=q.b:
		Contacts.light(self,q.a,q.b)
	for i in 9:
		var d := flat_aim().rotated(UP,TAU*i/9.0)
		var end: Vector3 = hub+d*float(q.r)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hub,end,MASK))
		if not hit.is_empty():
			end = hit.position-d*0.036
		Contacts.light(self,hub,end)
	note("flash",hub)


func _expose(q: Dictionary,f: Fighter) -> void:
	var id := f.get_instance_id()
	if q.subjects.has(id):
		return
	var spot := f.torso.global_position
	var mid := closest(q,spot)
	if spot.distance_to(mid)>float(q.r) or not sees(mid,spot):
		return
	q.subjects[id] = true
	if not mid.is_equal_approx(spot):
		Contacts.light(self,mid,spot,f)
	if _allowed(f) and (spec.form!="imbue" or sender==id):
		Reveal.mark(self,f)
		lit[id] = [f, age+float(cfg.reveal_s)]
		note("revealed",id)
	# The Imbue leaves its wearer's figure only, and one flash one figure of each.
	if spec.form not in ["imbue","raise"] and f != source and not left.has(id):
		leave(f)


func _prune() -> void:
	faces = faces.filter(func(s): return is_instance_valid(s) and not s.gone)
	for id: int in lit.keys():
		if age>=float(lit[id][1]) or not is_instance_valid(lit[id][0]):
			if is_instance_valid(lit[id][0]):
				Reveal.clear(self,lit[id][0])
			lit.erase(id)


func advance(dt: float) -> void:
	super(dt)
	for s: Statue in faces:
		if age >= s.born:
			s.step(dt)
	for s: Node in get_children():
		if s is Statue and s.gone and not s.is_queued_for_deletion():
			s.queue_free()
	_prune()
	if age < step_until and is_instance_valid(source) and source.alive:
		carry(source, step_to, 90.0, dt)
	# While the ray holds him, his way is written in figures.
	if held >= 0.0 and not ray.is_empty():
		var f: Fighter = ray.hit.get("fighter")
		if _allowed(f) and int(left.get(f.get_instance_id(),0)) in range(1,int(cfg.beam_n)):
			var last: Statue = null
			for s: Statue in faces:
				if s.id == f.get_instance_id():
					last = s
			if last == null or age >= last.born+float(cfg.beam_gap_s) and last.at.distance_to(f.torso.global_position) > 0.6:
				leave(f)
	if age<scan_at:
		return
	scan_at = age+float(cfg.scan_s)
	for q: Dictionary in pockets:
		if not q.shone:
			_flash(q)
		for f: Fighter in Growth.bodies():
			if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not court.is_ancestor_of(f.torso) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
				continue
			_expose(q,f)


# ------------------------------------------------------------------------------------------------ forms of its own

func stations(_at: Vector3) -> void:
	leave(source)                     # (the Nova: yourself too)


func raise() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	# Your own figure, wand raised as it is now. A thing in its place: it stands a step nearer to you.
	var high := source.torso.global_position.y-source.ground_level
	var room := PhysicsShapeQueryParameters3D.new()
	var pole := CapsuleShape3D.new()
	pole.radius = 0.32
	pole.height = 1.5
	room.shape = pole
	room.collision_mask = MASK
	for i in 5:
		room.transform = Transform3D(Basis.IDENTITY,at+UP*0.95)
		if get_world_3d().direct_space_state.intersect_shape(room,1).is_empty():
			break
		var nearer := ground(at-flat_aim()*0.45+UP*0.3)
		if nearer.is_finite():
			at = nearer
	_warn(at,float(cfg.rise_s))
	leave(source,at+UP*high,float(cfg.rise_s))
	cue("orb_seat",at)


## The pane hangs for as long as a figure stands. Whoever goes through it is lit on his way, and pushed on along it.
func _watch() -> void:
	if spec.form != "wall":
		super()
		return
	for site: Dictionary in sites.duplicate():
		if age > float(site.ready)+float(cfg.stand_s):
			sites.erase(site)
			continue
		if age < float(site.ready):
			continue
		for f: Fighter in others():
			if not _allowed(f) or _touched.has(f.get_instance_id()) or flat_gap(f,site.at) > float(cfg.pane_m)+0.3 or absf((f.torso.global_position-site.at as Vector3).dot(flat_aim())) > float(cfg.pane_deep_m):
				continue
			var p := brushes(f,site.at+UP*0.97,1.4) if f is Creature else f.torso
			if _live(p):
				_touch(f,p,skin_at(f,site.at+UP*0.97),_going(f),1.0)


## The way he was going; one step on, not back.
func _going(f: Fighter) -> Vector3:
	var v := f.torso.linear_velocity.slide(UP)
	return v.normalized() if v.length() > 0.6 else flat_aim()


func _trigger() -> void:
	var before := _touched.size()
	super()
	if _touched.size() > before:
		note("stepped_on")


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	super(f,p,at,_going(f) if spec.form == "rune" else d,k)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat <= 0.0:
		return
	super(h,p)
	leave(source)
	# He is a step aside of it before whoever struck him has looked twice.
	var side := h.velocity.slide(UP).normalized().cross(UP)
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var at := source.torso.global_position
	if not sees(at,at+side*(float(cfg.aside_m)+0.5)):
		side = -side
	step_to = side*float(cfg.aside_m)/float(cfg.aside_s)
	step_until = age+float(cfg.aside_s)
	note("aside",at)


# ------------------------------------------------------------------------------------------------ what breaks it

## Splinters: whoever ran into it is cut where he met it, and whoever stands within a step is scratched. The caster too.
func splinters(s: Statue,way: Vector3,who: Fighter,part: VoxelPart) -> void:
	if is_instance_valid(who) and _live(part) and home.can_hit(who):
		var d := (s.at-part.global_position).normalized()
		eats(blow(who,part,part.global_position+d*part.half_ext.length()*0.6,-way.normalized(),float(cfg.ram_J),"light","blunt"),float(cfg.gouge_m))
		note("rammed",who.get_instance_id())
	for f: Fighter in others()+[source]:
		if f == who or not is_instance_valid(f) or not f.alive or not home.can_hit(f) or (f != source and friend(f)):
			continue
		var spot := Vector3(s.at.x,clampf(f.torso.global_position.y,s.foot,s.foot+s.tall),s.at.z)
		if flat_gap(f,s.at) > float(cfg.splinter_m)+0.3 or absf(f.torso.global_position.y-s.at.y) > 1.2 or not sees(spot,f.torso.global_position):
			continue
		var d := (f.torso.global_position-spot).normalized()
		var p := brushes(f,spot,2.0) if f is Creature else f.torso
		if not _live(p) or warded(f,d,p.global_position,"light"):
			continue
		eats(blow(f,p,p.global_position,d,float(cfg.splinter_J),"light","cut"),0.03)
		note("scratched",f.get_instance_id())


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	for s: Statue in faces:
		if s.gone or not s.near(at,0.95 if school in ["shadow","chaos"] else 0.32):
			continue
		if school == "chaos":
			s.burst(s.at-from if from.is_finite() else UP)
		elif school == "shadow":
			s.shade()
			for id: int in lit.keys():
				if id == s.id:
					lit[id][1] = 0.0
		elif energy > 0.0:
			s.struck(blow_J(energy,float(cfg.blow_mps)),from)
	_prune()


func active() -> bool:
	return super() or not faces.is_empty() or age < step_until


func clear_objects() -> void:
	for q: Array in lit.values():
		if is_instance_valid(q[0]):
			Reveal.clear(self,q[0])
	lit.clear()
	for s: Statue in faces:
		if is_instance_valid(s) and is_inside_tree():
			s._fade()
	faces.clear()
	super()


# ------------------------------------------------------------------------------------------------ the picture

func glows() -> Array:
	var out := []
	for s: Statue in faces:
		var g: Dictionary = s.glow() if is_instance_valid(s) and age >= s.born else {}
		if not g.is_empty():
			out.append(g)
	return out if not out.is_empty() else super()


func paint(out: Array) -> void:
	# The bubble and the pane are its own to draw: here the figure is the picture, not a ball of ticks round it.
	var slow := pockets
	var gates := sites
	_flashes = slow
	_gates = gates
	pockets = []
	if spec.form == "wall":
		sites = []
	super(out)
	pockets = slow
	sites = gates


func picture(out: Array,t: float) -> void:
	for q: Dictionary in _flashes:
		_burst_of_light(out,q)
	if spec.form == "wall" and not _gates.is_empty():
		var across := flat_aim().cross(UP)
		var k := smoothstep(0.0,1.0,clampf(age/maxf(0.05,float(_gates[0].ready)),0.0,1.0))
		var a: Vector3 = _gates[0].at
		var b: Vector3 = _gates[-1].at
		var high := 2.15*k
		for y: float in [0.03,high]:
			Ink.line(out,a+UP*y,b+UP*y,0.075,WAX if y < 1.0 else DAWN,0.8)
		for p: Vector3 in [a,b]:
			Ink.line(out,p,p+UP*high,0.075,HONEY,0.8)
		for i in 46:
			var at := a.lerp(b,rnd(i,2))+UP*high*fposmod(rnd(i,3)+t*0.09*(0.5+rnd(i,4)),1.0)+across.cross(UP)*(rnd(i,5)-0.5)*0.12
			out.append(VoxelShape.cube(at,0.035+0.05*rnd(i,6),[HONEY,DAWN,WAX][i%3],0.75))


func _burst_of_light(out: Array,q: Dictionary) -> void:
	var u := (age-float(q.born))/float(cfg.window_s)
	var n := 1 if q.a == q.b else 4
	for j in n:
		var mid: Vector3 = (q.a as Vector3).lerp(q.b,float(j)/maxi(1,n-1))
		for i in 26:
			var y := 1.0-2.0*(i+0.5)/26.0
			var d := Vector3(cos(i*2.4)*sqrt(1.0-y*y),y,sin(i*2.4)*sqrt(1.0-y*y))
			var far := 0.35+1.35*sqrt(clampf(u,0.0,1.0))
			Ink.line(out,mid+d*far,mid+d*(far+0.42*(1.0-u)),0.07*(1.0-u)+0.01,DAWN if i%2 else HONEY,1.25*(1.0-u))
