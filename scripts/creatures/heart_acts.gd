extends RefCounted
## The Heart of the Pot is opened three times, and each time it holds on to more (docs/tech/boss_fights.md; numbers in
## living_bosses.json pot_heart.acts):
##   1  one root torn out lets it thirst: break its jar, hit its heart.
##   2  it drinks through two roots, and thorn hedges grow out from its trunk: the way round it goes outside them, over them,
##      or through them with fire.
##   3  its last stand: it closes a crown of thorns over its bare heart while its roots sweep. Burn the crown open.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const UP := Vector3.UP
const THORN := Color("5a2a4a")
const TIP := Color("c8f05a")
const EMBER := Color("ff8a32")
const SEAM := Color("ffb23e")


static func cfg() -> Dictionary:
	return Ground.cfg("pot_heart").acts


## Only the story's own tree (tests of its body hold its will, or set memory.plain).
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and a.memory.has("beat") and is_finite(float(a.memory.beat_at)) \
		and a.director.difficulty != "hard" and not a.memory.get("plain",false)


## Roots it can still drink through once this one is out: 0, and it thirsts.
static func drinks(a: Creature, slot: int) -> bool:
	if not on(a):
		return false
	var need: Array = cfg().roots
	a.memory.torn = int(a.memory.get("torn",0))+1
	if int(a.memory.torn) >= int(need[mini(int(a.memory.heart_hits),need.size()-1)]):
		a.memory.torn = int(a.memory.torn)-1   # (the last one may still find its way back into the floor)
		return false
	# It clutches at the floor with the rest, and tears two of them half out itself, on its other sides: any bolt does for those.
	a.memory.loose = []
	for off: int in [2,4,3,1,5]:
		var other := (slot+off)%(a.memory.anchors as Array).size()
		if not other in a.memory.spent and a.memory.loose.size() < int(cfg().loosened):
			a.memory.loose.append(other)
	return true


## A bolt at a root that hangs half out of the floor tears it out.
static func loose(a: Creature, slot: int, form: String) -> bool:
	return on(a) and slot in a.memory.get("loose",[]) and form in ["bolt","burst","beam"]


## What burns its thorns.
static func burns(school: String, payload: String) -> bool:
	return (cfg().burn_with as Array).any(func(s: String) -> bool: return s in [school,payload])


# ----------------------------------------------------------------------------------------------------------- the hedges

static func grow(a: Creature) -> void:
	var m := a.memory
	var crown := Vector3(m.crown.x,0.0,m.crown.z)
	var to := Ground._flat(a.director.player())-crown
	var face := atan2(to.x,to.z)
	for i in int(cfg().hedges):
		# Never across the place where he stands: the first two to his sides.
		var way := Vector3.BACK.rotated(UP,face+PI/float(cfg().hedges)+TAU*i/float(cfg().hedges))
		var h: Dictionary = Ground.of(a).open(cfg().hedge,{"at":crown,"dir":way})
		var node := Area3D.new()
		node.name = "ThornHedge"
		node.collision_layer = SpellLayers.LAYER_SPELL
		node.collision_mask = 0
		node.monitoring = false
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = Vector3(0.7,0.6,float(h.r1)-float(h.r0))
		node.add_child(box)
		a.director.add_child(node)
		node.global_position = crown+way*(float(h.r0)+float(h.r1))*0.5+UP*0.3
		node.rotation.y = atan2(way.x,way.z)
		node.set_meta("spell_mark",func(spec: SpellSpec, p: Vector3) -> void:
			if not is_instance_valid(a):
				return
			if burns(spec.subject,spec.payload):
				a.director.flash(p,EMBER,1.0)
				h.phase = "gone"
				h.age = 0.0
				node.queue_free()
			else:
				a.director.flash(p,TIP,0.35))
		m.hedges.append(node)


static func clear(a: Creature) -> void:
	Ground.of(a).end("thorn_hedge")
	for node in a.memory.get("hedges",[]):
		if is_instance_valid(node):
			node.queue_free()
	a.memory.hedges = []


# ------------------------------------------------------------------------------------------------------- what he keeps
# He opened it and was too slow for the heart: that work is not lost (Guy, 25 Dec). The glass that grows back is a thin skin with
# amber seams, which bursts by itself as soon as it thirsts again; a crown that has burnt does not close a second time.

## It found its way back into the floor before he had broken the glass: it is drier for it, and thirsts longer the next time.
static func outlasted(a: Creature) -> void:
	if on(a):
		a.memory.dry = mini(int(a.memory.get("dry",0))+1,int(Ground.cfg("pot_heart").dry_most))


static func drier(a: Creature) -> float:
	return int(a.memory.get("dry",0))*float(Ground.cfg("pot_heart").dry_s) if on(a) else 0.0


static func thin(a: Creature) -> bool:
	return bool(a.memory.get("thin",false))


static func regrown(a: Creature) -> void:
	if not on(a):
		return
	var m := a.memory
	m.thin = true
	if a.director.yard.headless:
		return
	if not is_instance_valid(m.get("seams")):
		m.seams = VoxelShape.new()
		a.visual.carry(m.seams,"glass_pot",a.visual._pivot("glass_pot"))
		var out := []
		var half: Vector3 = (a.visual._parts[a.visual._names.find("glass_pot")] as MeshInstance3D).get_aabb().size*0.5
		# Forked cracks: each runs down the belly in short slanting strokes, and half of them throw off a branch.
		for i in 6:
			var turn := TAU*(i+0.13*sin(i*5.1))/6.0
			var side := 0.0
			for j in 34:
				var u := j/33.0
				side += 0.055*(1.0 if posmod(int(j/5.0)+i,3) != 1 else -1.3)
				var belly := lerpf(0.66,1.0,sin(PI*clampf(u*1.15,0.0,1.0)))+0.02
				out.append([Vector3(cos(turn+side)*half.x*belly,lerpf(0.66,-0.84,u)*half.y,sin(turn+side)*half.z*belly),0.062-0.026*u,SEAM,1.5,0.0])
				if i%2 == 0 and j > 11 and j < 21:
					var off := side-0.075*(j-11)
					out.append([Vector3(cos(turn+off)*half.x*belly,lerpf(0.66,-0.84,u)*half.y,sin(turn+off)*half.z*belly),0.045,SEAM,1.5,0.0])
		m.seams.set_cubes(out)
	m.seams.visible = true


## A blow on the heart: whatever he had kept is spent, and the glass after it is whole.
static func struck(a: Creature) -> void:
	a.memory.thin = false
	a.memory.crown_down = false
	a.memory.dry = 0
	if is_instance_valid(a.memory.get("seams")):
		a.memory.seams.visible = false


# ------------------------------------------------------------------------------------------------------------ the crown

static func crowned(a: Creature) -> bool:
	return bool(a.memory.get("crowned",false))


## Its glass is gone. In its last stand the thorns close over the heart before he can strike it.
static func bared(a: Creature) -> void:
	var m := a.memory
	if is_instance_valid(m.get("seams")):
		m.seams.visible = false
	if not on(a) or int(m.heart_hits) < int(cfg().goal)-1 or m.get("crown_down",false):
		return
	m.crowned = true
	m.crown_at = a.age
	m.burnt_at = INF
	m.regrow_until = maxf(float(m.regrow_until),a.age+float(cfg().crown_s))
	a.director.cue(a,"windup")
	if SoundDirector.current != null:
		SoundDirector.current.play("world.wood_hit",a.pos())
	if a.director.yard.headless:
		return
	if not is_instance_valid(m.get("thorns")):
		m.thorns = VoxelShape.new()
		a.visual.carry(m.thorns,"heart",a.visual._pivot("heart"))
	paint(a)


## A spell reaches the crowned heart. Returns whether the thorns took it.
static func shields(a: Creature, school: String, payload: String, at: Vector3) -> bool:
	var m := a.memory
	if not crowned(a):
		return a.age < float(m.get("burnt_at",-INF))+float(cfg().burn_s)
	if burns(school,payload):
		m.crowned = false
		m.crown_down = true
		m.burnt_at = a.age
		m.regrow_until = maxf(float(m.regrow_until),a.age+float(cfg().bare_s))
		a.director.flash(at,EMBER,1.4)
		a.director.cue(a,"hit")
		Life.of(a).lash((a.pos()-a.director.player()).slide(UP),1.0)
	else:
		a.director.flash(at,TIP,0.5)
	return true


static func step(a: Creature) -> void:
	var m := a.memory
	if not on(a):
		return
	if int(m.beat) > 0:
		m.heart_goal = int(cfg().goal)
	if int(m.heart_hits) == 1 and not m.get("grown",false) and a.age > float(m.reel_until):
		m.grown = true
		m.hedges = []
		grow(a)
	elif int(m.heart_hits) > 1 and not m.get("hedges",[]).is_empty():
		clear(a)
	if m.stage != 2:
		m.crowned = false
	if m.stage != 0 and not m.get("loose",[]).is_empty():
		for slot: int in m.loose:
			if slot != int(m.lifted):
				a.director.Boss.Green._set_lift(m.anchors[slot],0.0)
		m.loose = []
	for slot: int in m.get("loose",[]):
		a.director.Boss.Green._set_lift(m.anchors[slot],float(cfg().loose_m)+0.05*sin(a.age*31.0+slot))
	if is_instance_valid(m.get("thorns")):
		paint(a)


## A cage of thorns that knits itself shut from below, and falls open in embers.
static func paint(a: Creature) -> void:
	var m := a.memory
	var shut := clampf((a.age-float(m.crown_at))/float(cfg().close_s),0.0,1.0) if crowned(a) else 0.0
	var burn := clampf((a.age-float(m.burnt_at))/1.4,0.0,1.0) if is_finite(float(m.burnt_at)) else 0.0
	if not crowned(a) and (burn <= 0.0 or burn >= 1.0):
		m.thorns.visible = false
		return
	m.thorns.visible = true
	var out := []
	for i in 9:
		var turn := TAU*i/9.0
		for j in 9:
			var u := j/8.0
			if u > shut and crowned(a):
				continue
			var r := 0.62*sin(PI*(0.16+0.74*u))+0.05
			var p := Vector3(cos(turn+u*1.1)*r,-0.55+1.25*u,sin(turn+u*1.1)*r)
			var hue := THORN if j%2 else THORN.lightened(0.16)
			var glow := 0.0
			if burn > 0.0:
				p += Vector3(p.x,0.0,p.z)*burn*1.3+UP*(0.5*burn-2.6*burn*burn)
				hue = hue.lerp(EMBER,clampf(1.6-burn*1.6+0.2*sin(i*3.1+j),0.0,1.0))
				glow = 2.2*(1.0-burn)
			out.append([p,0.13*(1.0-0.75*burn),hue,glow,0.1])
			if j%3 == 1:
				out.append([p+Vector3(cos(turn+u*1.1),0.25,sin(turn+u*1.1))*0.13,0.07*(1.0-burn),TIP,0.7,0.0])
	m.thorns.set_cubes(out)


static func cleanup(a: Creature) -> void:
	for node in a.memory.get("hedges",[]):
		if is_instance_valid(node):
			node.queue_free()
	for id: String in ["thorns","seams"]:
		if is_instance_valid(a.memory.get(id)):
			a.memory[id].queue_free()
