extends "res://scripts/duel/pairs/bone_crawler.gd"
## One set of strings on the original rigid ragdoll. Hand strings
## require a clear line. Eye strings also require continuous attention.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const PINK := Color("eca3cc")
var eye := false
var active := false
var single := 0
var origin := Vector3.INF
var target: Fighter


static func confuse(c: Node,f: Fighter) -> void:
	if f is Creature and (f.boss or f.reactor().guarded()):
		return
	if Sight.sees(c,f,Sight.point(c.source)) and Mind.invert(c,f,Mind.span(c)):
		c.note("confused",f.get_instance_id())


static func tie(c: Node,at: Vector3,r: float,only := 0) -> void:
	if c.retired or not at.is_finite() or c.taken>=2 or not is_instance_valid(c.source) or not c.source.alive or Hands.buried(c,at):
		return
	for row: Dictionary in Plot.remains(c.court,at,r):
		var p: VoxelPart = row.part
		if not cold(p) or Hands.buried(c,row.at) or not c.court.is_ancestor_of(p) or not c.sees(at+UP*0.12,row.at):
			continue
		if c.spec.form=="imbue" and p.fighter!=c.source:
			continue
		if c.spec.form=="burst" and (p.global_position-c.source.torso.global_position).slide(UP).angle_to(c.flat_aim())>1.08:
			continue
		if c.taken>=2 or not enough(c):
			break
		var actor = c.Puppets.new()
		if not actor.wake(c,p):
			actor.free()
			continue
		actor.eye = c.spec.subject=="psychic"
		actor.single = only
		c.taken += 1
		c.dolls.append(actor)
		c.note("puppet",p.get_instance_id())
		if c.spec.form not in ["nova","burst","wall"]:
			return


static func advance(c: Node,dt: float) -> void:
	for q: Node in c.dolls.duplicate():
		if is_instance_valid(q) and not q.done:
			q.step(dt)
		if not is_instance_valid(q) or q.done:
			c.dolls.erase(q)


static func cut(c: Node,at := Vector3.INF,r := 0.0,light := false) -> void:
	for q: Node in c.dolls.duplicate():
		if not is_instance_valid(q):
			c.dolls.erase(q)
			continue
		if at.is_finite() and q.alive():
			var pt: Vector3 = q.part.global_position
			if light and q.origin.is_finite():
				pt = Geometry3D.get_closest_point_to_segment(at,q.origin,pt)
			if at.distance_to(pt)>r+0.19 or not c.sees(at,pt):
				continue
			c.note("cut" if light else "dust",pt)
		q.retire()
		c.dolls.erase(q)
	if light:
		for f: Fighter in c.others():
			if c.brushes(f,at,r)!=null:
				Mind.clear_cast(c,f)


func _foe() -> Fighter:
	var c := owner_cast
	var best: Fighter
	var radius := 7.7
	for f: Fighter in c.others():
		if not f.alive or DuelDodge.passing(f) or c.blocked.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		if single!=0 and f.get_instance_id()!=single:
			continue
		if f is Creature:
			if int(f.memory.get("summoner",-1))==c.source.slot:
				continue
		elif c.friend(f):
			continue
		var dist := part.global_position.distance_to(f.torso.global_position)
		if dist>radius or not c.sees(part.global_position,f.torso.global_position):
			continue
		if f==part.fighter:
			return f
		best = f
		radius = dist
	return best


func step(dt: float) -> void:
	age += dt
	var c := owner_cast
	if not alive() or not is_instance_valid(c) or c.retired or not is_instance_valid(c.source) or not c.source.alive or age>float(c.cfg.puppet_s) or Hands.buried(c,part.global_position):
		retire()
		return
	var hand: VoxelPart = c.casting_arm()
	origin = Sight.point(c.source) if eye else (hand.global_position if is_instance_valid(hand) and not hand.severed and not hand.missing else Vector3.INF)
	var at := part.global_position
	var visible_to_owner: bool = origin.is_finite() and c.sees(origin,at) and not c.home.obscures(origin,at)
	if not eye and not visible_to_owner:
		c.note("cut",at)
		retire()
		return
	active = visible_to_owner and (not eye or Sight.sees(c,c.source,at)) and (c.spec.form!="beam" or c.held>=0.0)
	if not active:
		part.apply_central_impulse(-part.linear_velocity.slide(UP)*part.mass*minf(1.0,dt*22.0))
		if not c.told.has("unwatched"):
			c.note("unwatched",at)
		return
	target = _foe()
	if not is_instance_valid(target):
		return
	var p: VoxelPart = c.leg(target)
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var delta := p.global_position-at
	dir = delta.normalized() if not delta.is_zero_approx() else c.flat_aim()
	if not c.told.has("driven"):
		c.note("driven",part.get_instance_id())
	if delta.length()<0.56 and c.sees(at,p.global_position):
		if not c.warded(target,dir,p.global_position,"necromancy"):
			var h: HitEvent = c.blow(target,p,p.global_position,dir,c.budget*float(c.cfg.bite_k),"necromancy")
			if h!=null:
				h.set_meta(&"school_trial",true)
				h.set_meta(&"bone_safe",true)
				c.eats(h,0.031)
				c.pay_off(target,dir,1.18,Rib.print_of(),"necromancy")
				c.note("puppet_hit",target.get_instance_id())
		retire()
		return
	var goal := (delta*5.4).limit_length(float(c.cfg.drive_mps))
	var dv := (goal-part.linear_velocity).limit_length(17.5*dt)+UP*dt*9.8
	part.apply_central_impulse(dv*part.mass)
	part.apply_torque_impulse(part.global_basis.y.cross(dir)*part.mass*0.025*dt)


func paint(out: Array) -> void:
	if not active or not alive() or not origin.is_finite():
		return
	for side: float in [-1.0,1.0]:
		var knot := part.to_global(Vector3(part.half_ext.x*side,0,0))
		var n := clampi(ceili(origin.distance_to(knot)*10.1),6,121)
		for i: int in n:
			var r := i/float(n)
			var pos := knot.lerp(origin,r)+UP*sin(PI*r)*0.13
			out.append(VoxelShape.cube(pos,0.052 if eye else 0.042,PINK if eye else Rib.MINT,0.35))
		Hands.hand(out,knot,dir,UP,0.48,0.51,side)
