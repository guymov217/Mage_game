extends "res://scripts/duel/pairs/force_order.gd"
## THE ROOM SHIES AWAY FROM AN OPEN PALM. Everything iron round the palm lifts a hand's breadth, hangs a fifth of a second, and
## leaves at once, the iron first and fastest, then whatever is held together by nails: one round wall of pans, lamps and
## chairs. Shots of iron turn about and go home to whoever sent them. A man with no iron on him is not touched by the palm,
## only by what flies at him, and never by more than two things of one cast. The air keeps a clean round place a moment.
## Plates it has touched keep pushing from iron for a while (poles), and turn iron shots aside from a friend who wears them.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbff")
var reply := {}
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Plate := preload("res://scripts/duel/pairs/plate_arc.gd")
const STEEL := Color("9fb3c8")
const DUST := [Color("c9c0ae"),Color("a99f8d"),Color("8d8475")]
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Room := preload("res://scripts/duel/pairs/loose_room.gd")
const NAILED := ["wood", "iron", "steel", "metal", "bronze", "brass", "plaster"]
const METALS := ["iron", "steel", "metal", "bronze", "brass"]
const HARD := ["stone", "earth", "metal", "iron", "steel", "bone", "crystal", "glass", "obsidian", "salt"]
var poles := {}
var sweeps := []          # palms opening: {at, r, way, half, v, go, done, n, lane}
var loads := []           # what is on its way: Load
var edges := []           # the clean round place it leaves in the dust: {at, r, way, half, born}
var clear := []           # places iron shots cannot enter for a second: {at, r, end}
var took := {}            # who was struck by what flew, how many times
var _moved := 0
var _mast := {}           # site -> {next, n}
var angles := {}
var sparks := []
var aligned := true


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f) or spec.form in ["bolt","beam","burst","nova"]


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit,k)


func answer(h: HitEvent,p: VoxelPart) -> void:
	if reply.is_empty() and coat>0.0:
		reply = coat_hit(h,p.global_position)
		coat = 0.0
		_palm(source.torso.global_position,float(cfg.coat_ring_m),float(cfg.ring_mps))


func _return_hit() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var other: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		if other is Fighter:
			reply = coat_grab(other,source.torso.global_position)
			coat = 0.0
			_palm(source.torso.global_position,float(cfg.coat_ring_m),float(cfg.ring_mps))
	if reply.is_empty():
		return
	var hit := reply
	reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,hit):
			continue
		var p := brushes(f,hit.at,float(cfg.coat_m))
		if _live(p) and sees(hit.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-hit.at,0.85)
		break


func release_look() -> Dictionary:
	return {"chunks":[WHITE,STEEL],"light":WHITE,"sparks":[Art.LILAC,STEEL],"n":12}


func _bind(f: Fighter,ally: bool) -> bool:
	var p := Plate.plate(f)
	if not aligned or p==null:
		return false
	var id := f.get_instance_id()
	poles[id] = {"id":id,"f":f,"p":p,"ally":ally,"end":age+float(cfg.pole_s),
		"anchor":age,"next":age,"drive":float(cfg.total_mps),"start":age}
	note("guarded" if ally else "aligned",id)
	cue("brand_clang",p.global_position)
	return true


func help(f: Fighter) -> bool:
	return friend(f) and _bind(f,true)


func clothe() -> void:
	_bind(source,true)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if not super(f,p,at,d,k):
		return false
	if not friend(f):
		note("pressure",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
	return true


func deliver(f: Fighter,_p: VoxelPart) -> void:
	if _allowed(f) and not friend(f):
		_bind(f,false)


func sustain(f: Fighter,dt: float) -> void:
	var q: Dictionary = poles.get(f.get_instance_id(),{})
	if not q.is_empty():
		q.end = minf(float(q.start)+float(cfg.pole_s)*1.3,float(q.end)+dt)


func _push_off(q: Dictionary,dt: float) -> void:
	var f: Fighter = q.f
	if q.ally or float(q.drive)<=0.0 or f.state!="stand" or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or RuneTrap._roots.has(q.id):
		return
	var a: Vector3 = q.p.global_position
	if age>=float(q.anchor):
		q.anchor = age+float(cfg.scan_s)
		var sites_ := []
		for actor: Fighter in Growth.bodies():
			if actor==f or not is_instance_valid(actor) or not actor.alive or not actor.is_inside_tree() or actor.get_world_3d()!=get_world_3d() or DuelDodge.passing(actor):
				continue
			var iron := Plate.plate(actor)
			if iron!=null:
				sites_.append({"at":iron.global_position})
		for prop: Breakable in Breakable.all:
			if is_instance_valid(prop) and prop.is_inside_tree() and prop.get_world_3d()==get_world_3d() and not prop.broken and prop.kind in Iron.METAL:
				sites_.append({"at":Growth.box_of(prop).get_center(),"prop":prop})
		q["point"] = Iron.nearest(self,a,sites_,Tuning.f("metal.home_range"))
	var b: Vector3 = q.get("point",Vector3.INF)
	if not b.is_finite() or not sees(a,b):
		return
	var n := (a-b).slide(UP).normalized()
	var strength := clampf(1.0-a.distance_to(b)/Tuning.f("metal.home_range"),0.0,1.0)
	var up := minf(float(q.drive),dt*float(cfg.gain_mps2)*strength)
	var gain := clampf(float(cfg.drive_mps)-f.torso.linear_velocity.dot(n),0.0,up)
	if gain<=0.0 or n.is_zero_approx():
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			p.apply_central_impulse(n*gain*p.mass)
	q.drive -= gain
	note("repelled",n*gain)


# ------------------------------------------------------------------------------------------------ the room

## An open palm at `at`: everything within `r` (or only the half of it before `way`) lifts now and leaves in cfg.lift_s.
func _palm(at: Vector3,r: float,v: float,way := Vector3.ZERO) -> void:
	if retired or not at.is_finite():
		return
	var foot := ground(at+UP*0.1,4.0)
	var q := {"at":at,"foot":foot if foot.is_finite() else at-UP*0.95,"r":r,"v":v*clampf(sqrt(spec.power),0.8,1.15),"way":way,"go":age+float(cfg.lift_s),"born":age,"things":[],"lumps":[],"left":-1.0}
	var room: int = int(cfg.room_n)-_moved
	var iron := []
	var rest := []
	for b: Breakable in Room.near(self,at,r,float(cfg.load_kg)):
		if b.kind in NAILED and _faces(q,Room.middle(b)) and _only(at,b):
			(iron if b.kind in METALS else rest).append(b)
	for b: Breakable in (iron+rest).slice(0,room):
		var l: RefCounted = Room.take(self,b)
		l.upright = false
		l.vel = UP*float(cfg.lift_m)/float(cfg.lift_s)
		loads.append(l)
		q.things.append(l)
	for o: Variant in Room.lumps(self,at,r,room-q.things.size()):
		var here := Room.lump_at(o)
		if not _faces(q,here) or (o is SolidPieces.Piece and not _iron(o)) or not sees(at,here+UP*0.12):
			continue
		q.lumps.append(o)
		Room.shove(o,UP*1.6)
	_moved += q.things.size()+q.lumps.size()
	sweeps.append(q)
	note("lifted",q.things.size()+q.lumps.size())
	cue("charge_hum_rise",at)


func _faces(q: Dictionary,p: Vector3) -> bool:
	return (q.way as Vector3).is_zero_approx() or (p-(q.at as Vector3)).slide(UP).dot(q.way)>-0.25


## Whether the first thing between the palm and it is itself.
func _only(at: Vector3,b: Breakable) -> bool:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,Room.middle(b),MASK))
	return h.is_empty() or SolidPieces.breakable_of(h.collider)==b


static func _iron(p: SolidPieces.Piece) -> bool:
	return p.school=="metal" or p.mat.begins_with("metal") or p.mat in METALS


static func _hard(p: SolidPieces.Piece) -> bool:
	return not p.energy and (_iron(p) or p.cls in HARD or HARD.any(func(k): return p.mat.begins_with(k)))


## The palm is open: all of it goes at once, the iron at full speed, the nailed things after it at seven tenths.
func _leave(q: Dictionary) -> void:
	var clang := false
	for l: RefCounted in q.things:
		if l.done or not l.alive():
			continue
		var metal: bool = l.b.kind in METALS
		clang = clang or metal
		_send_off(q,l,float(q.v)*(1.0 if metal else float(cfg.wood_k)))
	for o: Variant in q.lumps:
		var here := Room.lump_at(o)
		if here.is_finite():
			clang = clang or o is SolidPieces.Piece
			Room.shove(o,_out(q,here)*float(q.v)*(1.0 if o is SolidPieces.Piece else float(cfg.wood_k))+UP*1.3)
	for f: Fighter in others():
		_iron_man(q,f)
	q.left = age
	edges.append({"at":q.foot,"r":q.r,"way":q.way,"born":age})
	clear.append({"at":q.at,"r":q.r,"end":age+float(cfg.clear_s)})
	if clang:
		cue("brand_clang",q.at)
	cue("blast_out",q.at)
	cue("hand_open",q.at)
	note("cleared",q.things.size()+q.lumps.size())


func _out(q: Dictionary,p: Vector3) -> Vector3:
	var d := (p-(q.at as Vector3)).slide(UP)
	if q.has("lane"):
		return ((q.way as Vector3)*0.55+d.slide((q.way as Vector3)).normalized()).normalized()
	return d.normalized() if d.length()>0.05 else (flat_aim() if (q.way as Vector3).is_zero_approx() else q.way as Vector3)


func _send_off(q: Dictionary,l: RefCounted,v: float) -> void:
	var out := _out(q,l.mid())
	# Heavier things leave a little slower and lower; all of them turn over the way they go.
	var k := lerpf(1.0,0.82,clampf(l.kg/float(cfg.load_kg),0.0,1.0))
	l.fly(out*v*k+UP*lerpf(2.6,1.7,1.0-k),out.cross(UP)*-lerpf(3.4,1.9,1.0-k))
	note("flew",l.b.kind)


## A man is moved only by the iron he wears.
func _iron_man(q: Dictionary,f: Fighter) -> void:
	if not _allowed(f) or friend(f) or f is Creature or Plate.plate(f)==null:
		return
	var gap := flat_gap(f,q.at)
	if gap>float(q.r) or not _faces(q,f.torso.global_position) or not sees(q.at,f.torso.global_position) or Knockback.guarded(f) or RuneTrap._roots.has(f.get_instance_id()):
		return
	var out := _out(q,f.torso.global_position)
	if warded(f,out,f.torso.global_position,spec.subject):
		return
	Push.kick(f,out*Push.speed(self,f,float(cfg.iron_man_mps)))
	note("iron_man",f.get_instance_id())
	cue("brand_clang",f.torso.global_position)


func _things(dt: float) -> void:
	for q: Dictionary in sweeps.duplicate():
		if q.left<0.0 and age>=float(q.go):
			_leave(q)
		elif q.left>=0.0 and age-float(q.left)>0.55:
			sweeps.erase(q)
	for l: RefCounted in loads.duplicate():
		if l.done or l.c!=self:
			loads.erase(l)
			continue
		if not l.flying and l.vel.y>0.0:
			l.vel = UP*float(cfg.lift_m)/float(cfg.lift_s)
		match l.step(dt):
			"broken":
				note("smashed",l.met_at)
				loads.erase(l)
			"wall","landed","gone":
				loads.erase(l)
	edges = edges.filter(func(e): return age-float(e.born)<float(cfg.edge_s))
	clear = clear.filter(func(e): return age<float(e.end))
	# While the place is clear no iron shot of a foe comes into it.
	for e: Dictionary in clear:
		for p: SolidPieces.Piece in court.solid.live():
			if p.state==SolidPieces.FLY and _iron(p) and p.pos.distance_to(e.at)<float(e.r):
				_home(p)


func thing_strikes(l: RefCounted,f: Fighter,p: VoxelPart,at: Vector3,v: float) -> void:
	var id := f.get_instance_id()
	if not _allowed(f) or friend(f) or int(took.get(id,0))>=Tuning.i("combo.repelling_palm.most_hits") or DuelWard.covers(f,l.vel.normalized()):
		return
	took[id] = int(took.get(id,0))+1
	var h := strike(f,p,at,l.vel.normalized(),minf(budget,l.kg*v*float(cfg.thing_k)),spec.subject)
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
	note("struck_by",l.b.kind)
	if Room.bowl(self,l,f,v):
		note("bowled",f.get_instance_id())


## A foe's hard shot turns about in the air and goes home to him who sent it.
func _home(p: SolidPieces.Piece,k := 1.0) -> bool:
	if p.state!=SolidPieces.FLY or p.caster==source or p.has_meta(&"catcher_hold") or p.has_meta(&"palm_home") or not is_instance_valid(p.caster) or not is_instance_valid(p.caster.torso):
		return false
	if p.caster is Creature:
		if _allied_summon(p.caster):
			return false
	elif friend(p.caster):
		return false
	p.set_meta(&"palm_home",true)
	var v := maxf(p.vel.length()*k,9.0)
	var to: Vector3 = p.caster.torso.global_position
	note("deflected",p.id)
	note("turned_home",p.id)
	angles[p.id] = p.vel.angle_to(p.pos.direction_to(to))
	sparks.append({"a":p.pos-p.vel.normalized()*0.8,"b":p.pos,"born":age})
	Room.turn(self,p,p.pos.direction_to(to)*v+UP*maxf(0.0,p.g)*p.pos.distance_to(to)/v*0.5,_came_home)
	cue("brand_clang",p.pos)
	return true


func _came_home(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if not hit.get("first",false) or hit.get("curtain",false) or p.ward_hit or hit.get("ward",false) or not is_instance_valid(hit.get("fighter")):
		return
	var f: Fighter = hit.fighter
	var id := f.get_instance_id()
	if not home.can_hit(f) or f==source or (not f is Creature and friend(f)) or int(took.get(id,0))>=Tuning.i("combo.repelling_palm.most_hits"):
		return
	took[id] = int(took.get(id,0))+1
	var h := strike(f,hit.part,hit.at,hit.dir,minf(budget,maxf(p.p0,p.mass_kg*float(hit.speed))),spec.subject)
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.gouge_m))
	note("home_hit",p.id)


## The held palm keeps a lane empty; the pane sends back what comes at it; the mast opens its palm three times.
func _guard(dt: float) -> void:
	if not aligned:
		return
	if not ray.is_empty() and held>=0.0:
		var a: Vector3 = ray.from
		var d: Vector3 = (ray.dir as Vector3).slide(UP).normalized()
		var far := minf(float(cfg.lane_m),a.distance_to(ray.to)+0.6)
		var half := float(cfg.lane_half_m)
		if age>=float(_mast.get("lane",0.0)):
			_mast["lane"] = age+0.12
			var q := {"at":a,"foot":ground(a,4.0),"r":far,"way":d,"v":float(cfg.lane_mps),"go":age,"born":age,"things":[],"lumps":[],"left":-1.0,"lane":half}
			for b: Breakable in Room.near(self,a+d*far*0.5,far*0.5+half,float(cfg.load_kg)):
				var rel := Room.middle(b)-a
				if _moved<int(cfg.room_n) and b.kind in NAILED and rel.dot(d)>0.3 and rel.dot(d)<far and rel.slide(UP).slide(d).length()<half+0.25 and _only(a,b):
					var l: RefCounted = Room.take(self,b)
					loads.append(l)
					q.things.append(l)
					_moved += 1
			for o: Variant in Room.lumps(self,a+d*far*0.5,far*0.5+half,int(cfg.room_n)-_moved):
				var rel := Room.lump_at(o)-a
				if rel.dot(d)>0.2 and rel.dot(d)<far and rel.slide(UP).slide(d).length()<half and (not o is SolidPieces.Piece or _iron(o)):
					q.lumps.append(o)
					_moved += 1
			for l: RefCounted in q.things:
				_send_off(q,l,float(q.v)*(1.0 if l.b.kind in METALS else float(cfg.wood_k)))
			for o: Variant in q.lumps:
				Room.shove(o,_out(q,Room.lump_at(o))*float(q.v)*float(cfg.wood_k)+UP*1.3)
			if not q.things.is_empty() or not q.lumps.is_empty():
				q.left = age
				sweeps.append(q)
				cue("brand_clang",a+d)
				note("cleared",q.things.size()+q.lumps.size())
		for p: SolidPieces.Piece in court.solid.live():
			var rel := p.pos-a
			if p.state==SolidPieces.FLY and _iron(p) and rel.dot(d)>0.2 and rel.dot(d)<far and rel.slide(d).length()<half:
				_home(p)
	if spec.form=="wall" and not sites.is_empty() and age>=float(sites[0].ready):
		_pane(dt)
	if spec.form=="raise":
		for site: Dictionary in sites:
			if age>=float(site.ready) and int(site.get("n",0))<int(cfg.mast_n) and age>=float(site.get("next",0.0)):
				site["n"] = int(site.get("n",0))+1
				site["next"] = age+float(cfg.mast_s)
				_palm(site.at+UP*0.9,float(cfg.mast_m),float(cfg.ring_mps))


func _pane(dt: float) -> void:
	var n := flat_aim()
	var mid := Vector3.ZERO
	for site: Dictionary in sites:
		mid += site.at/float(sites.size())
	var side := n.cross(UP)
	for p: SolidPieces.Piece in court.solid.live():
		if p.state!=SolidPieces.FLY or not _hard(p) or p.caster==source:
			continue
		var gap := (p.pos-mid).dot(n)
		if absf((p.pos-mid).dot(side))<float(cfg.half_m)+0.2 and p.pos.y-mid.y<2.6 and gap*p.vel.dot(n)<0.0 and absf(gap)<=absf(p.vel.dot(n))*dt*2.0+0.12:
			if _home(p,Tuning.f("combo.repelling_palm.back_k")):
				note("pane",p.id)
	# Thrown furniture comes back by the way it came, at whoever threw it.
	for l: RefCounted in Room.moving:
		if l.done or not l.alive() or not l.flying or (l.c==self and not l.has_meta(&"pane")) or l.vel.length()<2.0:
			continue
		var gap: float = (l.mid()-mid).dot(n)
		if absf((l.mid()-mid).dot(side))<float(cfg.half_m)+0.3 and gap*l.vel.dot(n)<0.0 and absf(gap)<=absf(l.vel.dot(n))*dt*2.0+l.box.size.length()*0.35:
			l.set_meta(&"pane",true)
			l.vel = l.vel.bounce(n)*Tuning.f("combo.repelling_palm.back_k")+UP*0.6
			l.men.clear()
			if l.c!=self:
				l.c = self
				loads.append(l)
			note("pane",l.b.kind)
			cue("brand_clang",l.mid())
	for b: Variant in Breakable.pieces:
		if not is_instance_valid(b) or not b is RigidBody3D or b.freeze or b.has_meta(&"palm_back"):
			continue
		var gap: float = (b.global_position-mid).dot(n)
		if b.linear_velocity.length()>3.0 and absf((b.global_position-mid).dot(side))<float(cfg.half_m) and gap*b.linear_velocity.dot(n)<0.0 and absf(gap)<absf(b.linear_velocity.dot(n))*dt*2.0+0.1:
			b.set_meta(&"palm_back",true)
			b.linear_velocity = b.linear_velocity.bounce(n)*Tuning.f("combo.repelling_palm.back_k")


# ------------------------------------------------------------------------------------------------ forms

func burst() -> void:
	super()
	_palm(source.torso.global_position,float(cfg.half_ring_m),float(cfg.nova_mps),flat_aim())


func nova() -> void:
	super()
	_palm(source.torso.global_position,float(cfg.clear_m),float(cfg.nova_mps))


func stopped(hit: Dictionary) -> void:
	if spec.form=="bolt":
		var at: Vector3 = hit.at
		_palm(at-(hit.dir as Vector3)*0.15 if hit.has("dir") else at,float(cfg.ring_m),float(cfg.ring_mps))


func under(_f: Fighter,at: Vector3) -> void:
	_palm(at+UP*0.7,float(cfg.rune_ring_m),float(cfg.ring_mps))


func _deflect(p: SolidPieces.Piece,origin: Vector3,shield_holder: Fighter,dt: float) -> bool:
	if p.state!=SolidPieces.FLY or p.vel.length_squared()<0.05 or p.caster==shield_holder or p.has_meta(&"catcher_hold"):
		return false
	if shield_holder!=null and is_instance_valid(p.caster):
		var slot := int(p.caster.memory.get("summoner",-1)) if p.caster is Creature else p.caster.slot
		if slot>=0 and (slot==shield_holder.slot or SpellHits.teammate(slot,shield_holder)):
			return false
	var v := p.vel.normalized()
	var rel := origin-p.pos
	if rel.length()>Tuning.f("metal.home_range") or rel.dot(v)<=0.0 or not sees(origin,p.pos):
		return false
	var gap := rel.slide(v)
	if gap.length()>float(cfg.pass_m)+p.radius:
		return false
	var side := -gap.normalized()
	if side.is_zero_approx():
		side = v.cross(UP).normalized()
	var axis := v.cross(side)
	var room := deg_to_rad(float(cfg.turn_deg))-float(angles.get(p.id,0.0))
	if room<=0.0001 or axis.is_zero_approx():
		return false
	var turn := minf(room,dt*deg_to_rad(float(cfg.turn_deg_s)))
	if not angles.has(p.id):
		sparks.append({"a":origin,"b":p.pos,"born":age})
		cue("brand_clang",p.pos)
	angles[p.id] = float(angles.get(p.id,0.0))+turn
	p.vel = p.vel.rotated(axis.normalized(),turn)
	note("deflected",p.id)
	return true


func _active_pole(q: Dictionary) -> bool:
	if not aligned or age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or Plate.plate(q.f)!=q.p:
		return false
	if q.f==source:
		return coat>0.0
	return q.ally==friend(q.f) and _allowed(q.f)


func advance(dt: float) -> void:
	_return_hit()
	if coat>0.0:
		for p: SolidPieces.Piece in court.solid.live():
			var rel := source.torso.global_position-p.pos
			if p.state==SolidPieces.FLY and _hard(p) and rel.length()<float(cfg.catch_m) and rel.dot(p.vel)>0.0 and rel.slide(p.vel.normalized()).length()<0.9 and _home(p):
				coat = 0.0
				note("shed")
				_palm(source.torso.global_position,float(cfg.coat_ring_m),float(cfg.ring_mps))
				break
	_guard(dt)
	_things(dt)
	sparks = sparks.filter(func(x):return age-float(x.born)<0.22)
	for q: Dictionary in poles.values():
		if not _active_pole(q):
			poles.erase(q.id)
		else:
			_push_off(q,dt)
	if not aligned or (poles.is_empty() and sites.is_empty()):
		return
	for p: SolidPieces.Piece in court.solid.live():
		if p.school!="metal" and not p.mat.begins_with("metal"):
			continue
		var moved := false
		for q: Dictionary in poles.values():
			if _deflect(p,q.p.global_position,q.f,dt):
				moved = true
				break
		if moved or p.caster==source:
			continue
		for site: Dictionary in sites:
			if age>=float(site.ready) and _deflect(p,site.at+UP*0.93,source,dt):
				break


func cancel_at(at: Vector3,r: float,_school: String) -> void:
	for q: Dictionary in poles.values():
		if _live(q.p) and at.distance_to(q.p.global_position)<r+0.41 and sees(at,q.p.global_position):
			poles.erase(q.id)
			note("discharged",q.id)


func spark(at: Vector3,r: float) -> void:
	if retired:
		return
	cancel_at(at,r,"lightning")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at)<=p.radius+r and sees(at,p.pos):
			aligned = false
	for q: Dictionary in sites.duplicate():
		var mid: Vector3 = q.at+UP*0.93
		if mid.distance_to(at)<r+0.48 and sees(at,mid):
			sites.erase(q)
			note("discharged",mid)


func felt(school: String,at: Vector3,r: float,power: float,from_: Vector3) -> void:
	super(school,at,r,power,from_)
	if school=="lightning":
		spark(at,r)


func work(dt: float) -> void:
	super(dt)
	if retired:
		_things(dt)      # (what is in the air comes down and breaks, whoever threw it)


func _exit_tree() -> void:
	for l: RefCounted in loads:
		if not l.done and l.alive() and l.c==self:
			l.settle()
	super()


func clear_objects() -> void:
	poles.clear()
	angles.clear()
	sparks.clear()
	reply.clear()
	sweeps.clear()
	clear.clear()
	for l: RefCounted in loads:
		if l.flying or not l.alive() or l.c!=self:
			continue
		l.settle()
	loads = loads.filter(func(l): return not l.done and l.alive() and l.c==self)


func active() -> bool:
	return not reply.is_empty() or not poles.is_empty() or not sparks.is_empty() or not sweeps.is_empty() or not loads.is_empty() or not edges.is_empty()


## Broad wedges of white and steel stand folded on the palm while the iron hangs, and open all at once like the fingers of a
## hand: they go out ahead of the iron, thin toward the far end and gone before they reach it.
func _hand(out: Array,q: Dictionary) -> void:
	var way: Vector3 = q.way
	var full := way.is_zero_approx()
	var axis := flat_aim() if full else way
	var n := 14 if full else 8
	var u := clampf((age-float(q.born))/maxf(0.01,float(cfg.lift_s)),0.0,1.0) if q.left<0.0 else 1.0
	var o := clampf((age-float(q.left))/0.34,0.0,1.0) if q.left>=0.0 else 0.0
	var fade := 1.0-smoothstep(0.45,1.0,(age-float(q.left))/0.5) if q.left>=0.0 else 1.0
	if fade<=0.0:
		return
	var reach := lerpf(0.35,float(q.r),1.0-pow(1.0-o,2.4))
	for i in n:
		var a := TAU*float(i)/n if full else lerpf(-PI*0.5,PI*0.5,float(i)/(n-1))
		if q.has("lane"):
			a = lerpf(-0.35,0.35,float(i)/(n-1))
		var d := axis.rotated(UP,a)
		var side := d.cross(UP)
		var mid: Vector3 = q.at+UP*(0.12*float(i%3)-0.12)
		var tail := maxf(0.25,reach-lerpf(0.4,1.7,o))
		var steps := 9
		for j in steps:
			var k := float(j)/(steps-1)
			var p := mid+d*lerpf(tail,reach,k)-UP*0.55*o*k*k
			var w := lerpf(0.30,0.055,k)*(0.45+0.55*u)*fade       # (a wedge: broad at the palm, a point at the far end)
			out.append(VoxelShape.cube(p,maxf(0.03,w*0.62),WHITE if (i+j)%3 else STEEL,lerpf(0.55,1.35,k)*(0.4+0.6*u)))
			if w>0.09:
				for s: float in [-1.0,1.0]:
					out.append(VoxelShape.cube(p+side*w*s,w*0.5,STEEL,0.5))


## The dust of the floor swept back to one clean round edge.
func _edge(out: Array,e: Dictionary) -> void:
	var foot: Vector3 = e.at
	if not foot.is_finite():
		return
	var way: Vector3 = e.way
	var full := way.is_zero_approx()
	var axis := flat_aim() if full else way
	var u := clampf((age-float(e.born))/0.3,0.0,1.0)
	var fade := 1.0-smoothstep(float(cfg.edge_s)-0.9,float(cfg.edge_s),age-float(e.born))
	var r := float(e.r)*(1.0-pow(1.0-u,2.2))
	var n := clampi(int(r*(TAU if full else PI)/0.13),8,150)
	for i in n:
		var a := TAU*float(i)/n if full else lerpf(-PI*0.5,PI*0.5,float(i)/(n-1))
		var d := axis.rotated(UP,a)
		var j := rnd(i,3)
		out.append(VoxelShape.cube(foot+d*(r+0.03)+UP*(0.02+0.03*j),(0.05+0.05*j)*fade,DUST[i%3],0.0))
		if i%2==0:
			out.append(VoxelShape.cube(foot+d*(r+0.1+0.24*rnd(i,5))+UP*0.015,(0.03+0.04*rnd(i,7))*fade,DUST[(i+1)%3],0.0))


func picture(out: Array,t: float) -> void:
	if spec.form=="wall":
		# Paired iron wedges push outward from each charging hand.
		var pole_axis := flat_aim().cross(UP)
		for post: Dictionary in sites:
			var pole_mid: Vector3 = post.at+UP*1.06
			for sign_: int in [-1,1]:
				var pole_dir := pole_axis*float(sign_)
				var jaw_at := pole_mid+pole_dir*(0.58+0.083*sin(t*5.73))
				for tilt: int in [-1,1]:
					var lip_at := pole_mid+pole_dir*0.19+UP*(0.51*tilt)
					Ink.line(out,jaw_at,lip_at,0.15,STEEL,0.78)
					Ink.line(out,lip_at,lip_at+pole_dir*0.23,0.107,WHITE,0.97)
				out.append(VoxelShape.cube(jaw_at,0.216,WHITE,1.01))
	for q: Dictionary in sweeps:
		_hand(out,q)
	for e: Dictionary in edges:
		_edge(out,e)
	for l: RefCounted in loads:
		if l.alive() and l.flying and l.b.kind in METALS:
			Ink.line(out,l.mid(),l.mid()-l.vel*0.06,0.05,STEEL,0.7)
	for q: Dictionary in poles.values():
		if not _live(q.p):
			continue
		var a: Vector3 = q.p.global_position
		for i in 4:
			var n := Vector3.RIGHT.rotated(UP,TAU*i/4.0+t*2.85)
			var b := a+n*0.44
			for j: int in [-1,1]:
				Ink.line(out,b,b-n*0.14+UP*0.16*j,0.071,STEEL,0.93)
				Ink.line(out,b+n*0.12,b+UP*0.14*j,0.054,WHITE,1.24)
	for q: Dictionary in sparks:
		var b: Vector3 = q.a.lerp(q.b,0.46)+UP*0.26
		Ink.line(out,q.a,b,0.049,STEEL,0.78)
		Ink.line(out,b,q.b,0.058,WHITE,1.14)
