extends RefCounted
## The Mirror Double's fight has four parts (docs/tech/boss_fights.md; numbers in living_bosses.json mirror_double.acts). It is
## open only while its staff is fast in the floor, after the last cut of a chase met nothing. What else that takes changes:
##   CHASE  nothing: give ground, then strike.
##   PANES  panes of glass cut the hall. Its blade slides off the floor as long as one of them stands, they ring his spells
##          back, and only its own cuts break them: he has to stand so that it cuts through its glass.
##   ECHO   it wears the colours of his last spells, and what it wears it gives back. Another school cracks it, twice.
##   TWINS  two of it close in from two sides. One throws no shadow: that one bursts when it is struck.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
enum {CHASE,PANES,ECHO,TWINS}
const UP := Vector3.UP
const GLASS := Color("bfe9ff")
const RIM := Color("8291ac")


static func cfg() -> Dictionary:
	return Ground.cfg("mirror_double").acts


## (Tests of its body hold its will or its score, or set memory.plain: then the parts are off.)
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and is_finite(float(a.memory.beat_at)) and not a.memory.get("plain",false)


static func act(a: Creature) -> int:
	if not on(a):
		return CHASE
	return int((cfg().parts as Array)[clampi(int(a.memory.stage),0,(cfg().parts as Array).size()-1)])


# ----------------------------------------------------------------------------------------------------------- what he cast

## The last few schools he sent before `ev` (or up to now): their colours lie on its shoulders, and they do not crack it.
## A school is fresh again as soon as he has sent `wears` others, so nobody can run out of answers.
static func worn(a: Creature, ev: CastEvent = null) -> Array:
	var before := int(a.memory.serials.get(ev,int(a.memory.order)+1))
	var out := []
	for i in range(a.memory.recent.size()-1,-1,-1):
		var rec: Dictionary = a.memory.recent[i]
		if int(rec.id) < before and not rec.failed and not rec.school in out:
			out.append(rec.school)
			if out.size() >= int(cfg().wears):
				break
	return out


static func wears(a: Creature) -> bool:
	return on(a) and act(a) >= ECHO


## Whether a crack may come from anything but its stuck staff now: once in each part, and never while its glass stands or
## its twin walks. (The answer to the phrase it shows stays a way in, but not the way through.)
static func may_crack(a: Creature) -> bool:
	return not on(a) or act(a) in [CHASE,ECHO] and int(a.memory.get("side_crack",-1)) != act(a)


# ------------------------------------------------------------------------------------------------------------- the panes

static func raise_panes(a: Creature) -> void:
	var m := a.memory
	if m.raised:
		return
	m.raised = true
	var him: Vector3 = Ground._flat(a.director.player())
	for spot: Array in cfg().panes:
		var at := Vector3(spot[0],0.0,spot[1])
		if at.distance_to(him) < 1.3:
			at += (at-him).normalized()*1.3 if at.distance_to(him) > 0.1 else Vector3.RIGHT*1.3
		_pane(a,at,deg_to_rad(float(spot[2])))
	a.director.cue(a,"windup")


static func _pane(a: Creature, at: Vector3, yaw: float) -> void:
	var size := Vector3(cfg().pane_m[0],cfg().pane_m[1],0.14)
	var pane := StaticBody3D.new()
	pane.name = "GlassPane"
	pane.collision_layer = VoxelPart.LAYER_WORLD
	pane.collision_mask = 0
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = size
	pane.add_child(box)
	box.position = UP*size.y*0.5
	a.director.add_child(pane)
	pane.global_transform = Transform3D(Basis(UP,yaw),at)
	for part in a.parts:   # (it walks through its own glass)
		if part is PhysicsBody3D:
			pane.add_collision_exception_with(part)
	# Its face, a little in front of the body, gives his spells back.
	var face := Area3D.new()
	face.collision_layer = SpellLayers.LAYER_SPELL
	face.collision_mask = 0
	face.monitoring = false
	var skin := CollisionShape3D.new()
	skin.shape = BoxShape3D.new()
	(skin.shape as BoxShape3D).size = size+Vector3(0.05,0.05,0.12)
	face.add_child(skin)
	skin.position = box.position
	pane.add_child(face)
	face.set_meta("spell_mark",func(spec: SpellSpec, p: Vector3) -> void: _ring(a,spec,p))
	a.memory.panes.append(pane)
	if a.director.yard.headless:
		return
	var art := VoxelShape.new()
	pane.add_child(art)
	var out := []
	for i in 13:
		for j in 12:
			var x := (i-6)/12.0*size.x
			var y := 0.1+j/11.0*(size.y-0.16)
			var rim := i in [0,12] or j in [0,11]
			var gleam := absi(i-j) in [2,3]
			if rim or gleam or (i*5+j*3)%7 == 0:
				out.append([Vector3(x,y,0.0),Vector3(size.x/12.5,size.y/11.8,0.16 if rim else 0.05),RIM if rim else GLASS,0.55 if gleam else (0.0 if rim else 0.18),0.5 if rim else 0.0])
	art.set_cubes(out)
	a.director.flash(at+UP,GLASS,0.9)


static func _ring(a: Creature, spec: SpellSpec, p: Vector3) -> void:
	if not is_instance_valid(a) or not a.alive or a.age < float(a.memory.get("rung_at",-1.0))+0.4:
		return   # (a beam rings once, not at every step)
	a.memory.rung_at = a.age
	a.director.flash(p,GLASS,0.45)
	var axis: Vector3 = p.direction_to(a.director.player())
	a.memory.returns.append({"pos":p,"axis":axis,"due":a.age+float(cfg().ring_s),"cast":null,"school":spec.subject,"k":float(cfg().ring_k),"power":1.0})


static func _smash(a: Creature, pane: StaticBody3D) -> void:
	a.memory.panes.erase(pane)
	var d = a.director
	var at := pane.global_position
	if SoundDirector.current != null:
		SoundDirector.current.play("spell.ice.impact",at+UP)
	d.flash(at+UP,GLASS,1.3)
	if not d.yard.headless:
		_shards(d,at,pane.global_basis.x)
	pane.queue_free()
	Life.of(a).lash(a.pos()-at,0.9)
	d.cue(a,"hit")


## The glass falls out of its frame in pieces and lies there for a moment.
static func _shards(host: Node, at: Vector3, along: Vector3) -> void:
	var art := VoxelShape.new()
	host.add_child(art)
	art.top_level = true
	art.global_position = at
	var bits := []
	for i in 46:
		bits.append([along*sin(i*2.4)*1.3+UP*(0.2+2.0*fposmod(i*0.382,1.0)),Vector3(cos(i*1.7),0.4+0.8*fposmod(i*0.27,1.0),sin(i*1.7))*1.7,0.07+0.09*fposmod(i*0.61,1.0)])
	var paint := func(s: float) -> void:
		if not is_instance_valid(art):
			return
		var out := []
		var sink := clampf((s-1.6)/0.8,0.0,1.0)
		for i in bits.size():
			var b: Array = bits[i]
			var fall := minf(s,(b[1].y+sqrt(b[1].y*b[1].y+19.6*b[0].y))/9.8)
			var p: Vector3 = b[0]+b[1]*fall+Vector3.DOWN*4.9*fall*fall
			p.y = maxf(0.03,p.y)
			out.append([p,Vector3(b[2],0.03 if fall < s else b[2]*1.4,b[2]*0.8)*(1.0-sink),GLASS if i%3 else RIM,0.5*(1.0-sink),0.2])
		art.set_cubes(out)
	var tw := art.create_tween()
	tw.tween_method(paint,0.0,2.4,2.4)
	tw.tween_callback(art.queue_free)


## Each cut as it falls: what of its own glass stands in it breaks.
static func cut_fell(a: Creature, h: Dictionary) -> void:
	for pane: StaticBody3D in a.memory.panes.duplicate():
		if is_instance_valid(pane):
			for k: float in [-1.0,0.0,1.0]:
				if Ground.inside(h,pane.global_position+pane.global_basis.x*k,float(cfg().reach_m)):
					_smash(a,pane)
					break


## Whether the last cut, meeting only the floor, holds it.
static func holds(a: Creature) -> bool:
	return act(a) != PANES or a.memory.panes.is_empty()


# -------------------------------------------------------------------------------------------------------------- the twin

## The second of the pair stands where the first does not: he has them on two sides. Its sweep is as sharp.
static func twin_cut(a: Creature, h: Dictionary, last: bool) -> void:
	var m := a.memory
	if act(a) != TWINS:
		return
	var him: Vector3 = Ground._flat(a.director.player())
	if float(m.get("twin_side",0.0)) == 0.0 or m.twin_new:
		m.twin_side = 1.0 if (int(m.beat)*7+int(m.stage)*3)%4 < 2 else -1.0
		m.twin_new = false
	var way: Vector3 = (h.dir as Vector3).rotated(UP,float(m.twin_side)*deg_to_rad(float(cfg().twin_deg)))
	var foot := him-way*float(Ground.cfg("mirror_double").near_m)
	foot.x = clampf(foot.x,-9.4,9.9)
	foot.z = clampf(foot.z,-8.0,8.0)
	if not is_instance_valid(m.get("twin")):
		_twin(a,foot)
	m.twin_from = m.twin.global_position
	m.twin_to = foot
	m.twin_at = a.age
	h.tell = maxf(float(h.tell),float(cfg().twin_tell_s)/Ground.legs(a.director))
	m.twin_s = float(h.tell)
	var b: Dictionary = Ground.of(a).open(Ground.cfg("mirror_double").chase,{"at":foot,"dir":way,"name":"glass_sweep"})
	b.tell = h.tell
	if last:
		m.twin_new = true


static func _twin(a: Creature, at: Vector3) -> void:
	var m := a.memory
	var twin := Area3D.new()
	twin.name = "Reflection"
	twin.collision_layer = SpellLayers.LAYER_SPELL
	twin.collision_mask = 0
	twin.monitoring = false
	var box := CollisionShape3D.new()
	box.shape = CapsuleShape3D.new()
	(box.shape as CapsuleShape3D).radius = 0.5
	(box.shape as CapsuleShape3D).height = 2.1
	twin.add_child(box)
	box.position = UP*1.05
	a.director.add_child(twin)
	twin.global_position = Ground._flat(a.pos())
	twin.set_meta("spell_mark",func(_spec: SpellSpec, _p: Vector3) -> void: burst_twin(a))
	m.twin = twin
	if a.director.yard.headless:
		return
	var body: Node3D = a.visual.duplicate(0)
	twin.add_child(body)
	body.set_script(null)
	for node in body.find_children("*","GeometryInstance3D",true,false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (that is how he can tell)
	a.director.flash(at+UP,GLASS,1.0)


## He struck the wrong one: it was only glass, and it flies apart where it stood.
static func burst_twin(a: Creature) -> void:
	var m := a.memory
	if not is_instance_valid(a) or not is_instance_valid(m.get("twin")):
		return
	var at := Ground._flat(m.twin.global_position)
	Ground.of(a).open(cfg().splinters,{"at":at})
	a.director.flash(at+UP,GLASS,1.4)
	if not a.director.yard.headless:
		_shards(a.director,at,Vector3.RIGHT)
	m.twin.queue_free()
	m.twin = null


static func step(a: Creature) -> void:
	var m := a.memory
	match act(a):
		PANES:
			raise_panes(a)
		TWINS:
			if is_instance_valid(m.get("twin")):
				var u := clampf((a.age-float(m.twin_at))/maxf(0.2,float(m.twin_s)-0.25),0.0,1.0)
				m.twin.global_position = (m.twin_from as Vector3).lerp(m.twin_to,u*u*(3.0-2.0*u))
				if m.twin.get_child_count() > 1:
					# It is the same body, seen in glass: it does what the first one does.
					var body: Node3D = m.twin.get_child(1)
					var to: Vector3 = Ground._flat(a.director.player()-m.twin.global_position)
					if to.length() > 0.1:
						m.twin.rotation.y = atan2(to.x,to.z)
					body.transform = Transform3D(a.visual.transform.basis,UP*a.pos().y+a.visual.transform.origin)
					for n in mini(body.get_child_count(),a.visual.get_child_count()):
						if body.get_child(n) is Node3D and a.visual.get_child(n) is Node3D:
							(body.get_child(n) as Node3D).transform = (a.visual.get_child(n) as Node3D).transform
	if act(a) not in [CHASE,PANES] and not m.panes.is_empty():
		for pane: StaticBody3D in m.panes.duplicate():
			_smash(a,pane)


## It is broken: all its glass goes with it.
static func over(a: Creature) -> void:
	for pane: StaticBody3D in a.memory.panes.duplicate():
		if is_instance_valid(pane):
			_smash(a,pane)
	if is_instance_valid(a.memory.get("twin")):
		if not a.director.yard.headless:
			_shards(a.director,Ground._flat(a.memory.twin.global_position),Vector3.RIGHT)
		a.memory.twin.queue_free()
		a.memory.twin = null


static func taken(a: Creature, p: Vector3) -> bool:
	return a.memory.panes.any(func(q: StaticBody3D) -> bool: return is_instance_valid(q) and q.global_position.distance_to(p) < 1.6)


static func cleanup(a: Creature) -> void:
	for pane in a.memory.get("panes",[]):
		if is_instance_valid(pane):
			pane.queue_free()
	if is_instance_valid(a.memory.get("twin")):
		a.memory.twin.queue_free()
