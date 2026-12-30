extends RefCounted
## The Ink Whale does not look where it swims, and it is beaten with that in four ways (docs/tech/boss_fights.md; numbers in
## living_bosses.json ink_whale.acts). Only a whale that lies helpless can be hurt, and one blow counts each time.
##   LID     it hunts him from below: led under a lid he has sealed, it breaks its head on it.
##   LEAP    its lids have burst. It leaps out of its mouths at him and over him: with a wall close behind him it hits that.
##   FLOOD   the hall is full of ink and only islands stand out. It breaks each one it comes up under; ice he makes himself
##           is an island that holds, and that it does not see.
##   CIRCLE  one island is left and it swims round it: ice in its way stops it.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Look := preload("res://scripts/creatures/boss_ground_look.gd")
enum {LID,LEAP,FLOOD,CIRCLE}
## (Rows of its score; the first three are the Master's, blow by blow.)
const SCORE := {LEAP:3,FLOOD:4,CIRCLE:5}
const UP := Vector3.UP
const INK := Color("1d1a3c")
const SHEEN := Color("3f3c8a")
const FROST := Color("bfeaf8")
const STONE := Color("8b8578")
const GOLD := Color("ffd67a")


static func cfg() -> Dictionary:
	return Ground.cfg("ink_whale").acts


## Only the story's own whale (the Master's keeps its order; tests of its body hold its will or set memory.plain).
static func on(a: Creature) -> bool:
	return is_finite(a.next_attack) and a.memory.has("beat") and is_finite(float(a.memory.beat_at)) \
		and not a.memory.hard and not a.memory.get("plain",false)


static func act(a: Creature) -> int:
	var parts: Array = cfg().parts
	return int(parts[clampi(int(a.memory.hits),0,parts.size()-1)]) if on(a) else LID


## In the later parts it lies on dry stone, not in a mouth: nothing has to be sealed for a blow to count.
static func helpless(a: Creature) -> bool:
	return on(a) and a.memory.mode == "breach" and a.age < float(a.memory.dazed_until)


static func step(a: Creature, dt: float) -> void:
	if not on(a):
		return
	var m := a.memory
	if int(m.beat) > 0:
		m.goal = (cfg().parts as Array).size()   # (from its first blow on it is the fight in parts)
	if int(m.get("part",LID)) != act(a) and m.mode in ["swim","dive"]:
		m.part = act(a)
		_change(a)
	if not m.get("apart",false):
		# It is as big as the hall is wide: its weight must never pin him into a wall. It shoulders him aside instead.
		m.apart = true
		for part: VoxelPart in a.parts:
			for own: VoxelPart in a.director.wizard.f.parts:
				if is_instance_valid(part) and is_instance_valid(own):
					part.add_collision_exception_with(own)
	if m.mode == "breach":
		_shoulder(a,dt)
	if m.get("flooded",false):
		if a.director.player().y < 1.7 and not dry(a,Ground._flat(a.director.player())):
			a.director.disrupt("slow",0.12,float(cfg().wade))
		for ice: Dictionary in m.ices.duplicate():
			if a.age > float(ice.until):
				m.ices.erase(ice)
		_paint(a)


static func _change(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	match int(m.part):
		LEAP:
			for pool: Area3D in m.all_pools:
				if not pool in m.pools:
					d.flash(pool.global_position+UP*0.3,GOLD,1.2)
					d.Boss.Whale._reopen(a,pool)
		FLOOD:
			_flood(a,cfg().islands)
		CIRCLE:
			_flood(a,[cfg().last_island])
			m.ring = atan2(a.pos().x-m.islands[0].at.x,a.pos().z-m.islands[0].at.z)
			m.way = 1.0
			m.crashes = 0
	m.counter = null
	m.retort = false
	m.beat_at = maxf(float(m.beat_at),a.age+float(cfg().change_s))
	d.cue(a,"windup")


# ------------------------------------------------------------------------------------------------------------- the leap

## What it does under the floor in the later parts. True: this file has moved it.
static func swim(a: Creature, dt: float) -> bool:
	var m := a.memory
	if not on(a) or act(a) == LID or float(m.daze_at) > 0.0:
		return false
	var d = a.director
	var g = Ground.of(a)
	var under := float(d.Boss.Whale.BELOW)
	var q: Vector3 = Ground._flat(a.pos())
	m.hunting = false
	match act(a):
		LEAP:
			var h: Dictionary = g.find("whale_leap")
			q = Ground._flat(m.current.global_position)
			if not h.is_empty() and h.phase == "tell":
				_aim(a,h)
			elif m.move == "" and not d.Boss.Whale._lane(a):
				if g.live() == "" and Ground._flat(a.pos()).distance_to(q) < 0.6 and a.age >= float(m.get("chosen",0.0)):
					m.current = _mouth(a)
					m.chosen = a.age+2.0
					q = Ground._flat(m.current.global_position)
				if a.pos().distance_to(Vector3(q.x,under,q.z)) < 0.6 and Beats.press(a,SCORE[LEAP],false,[],q) == "leap":
					h = g.find("whale_leap")
					m.mark = Ground._flat(d.player())
					h.when = func(h_: Dictionary) -> void:
						if is_instance_valid(a) and a.alive and a.memory.mode == "swim":
							_jump(a,h_)
		FLOOD:
			var h: Dictionary = g.find("whale_hunt")
			if not h.is_empty() and h.phase == "tell":
				q = h.at
				m.hunting = true
			elif m.move == "" and a.age >= float(m.leap_until) and not d.Boss.Whale._lane(a):
				if Beats.press(a,SCORE[FLOOD],false,[],q) == "hunt":
					h = g.find("whale_hunt")
					h.when = func(h_: Dictionary) -> void:
						if is_instance_valid(a) and a.alive and a.memory.mode == "swim":
							_ram(a,h_)
			if a.age < float(m.leap_until):
				under += float(Ground.cfg("ink_whale").leap_m)
		CIRCLE:
			_circle(a,dt)
			return true
	d.Boss.Whale._drive(a,Vector3(q.x,under,q.z),float(d.Boss.Whale._cfg.motion.swim_mps)*1.6,dt)
	return true


## The mouth it leaps from: not one he stands on, and rather one that is a good leap away.
static func _mouth(a: Creature) -> Area3D:
	var him: Vector3 = Ground._flat(a.director.player())
	var best: Area3D = a.memory.pools[0]
	var score := -INF
	for pool: Area3D in a.memory.pools:
		var gap := Ground._flat(pool.global_position).distance_to(him)
		var s := -absf(gap-5.0)-(1.5 if pool == a.memory.current else 0.0)
		if gap > 2.4 and s > score:
			score = s
			best = pool
	return best


## The lane shows how far it will come: over him and on, or into what stands behind him.
static func _aim(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	if float(h.tell)-float(h.age) > float(h.lock):
		m.mark = Ground._flat(a.director.player())
		return
	if h.has("measured"):
		return
	h.measured = true
	var reach := (m.mark as Vector3).distance_to(h.at)+float(cfg().over_m)
	var from: Vector3 = h.at+UP*1.3
	var wall: Dictionary = a.director.projectiles._ray(from,from+(h.dir as Vector3)*reach)
	h.rams = not wall.is_empty()
	h.r1 = from.distance_to(wall.position) if h.rams else reach
	if h.has("art"):
		Look.recast(Ground.of(a),h)


static func _jump(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	m.mode = "leap"
	m.since = a.age
	m.from = a.pos()
	m.rams = bool(h.get("rams",false))
	m.thrown = false
	m.land = (h.at as Vector3)+(h.dir as Vector3)*(float(h.r1)-(float(cfg().nose_m) if m.rams else 0.0))
	a.director.cue(a,"attack")
	a.director.flash(h.at+UP*0.3,SHEEN,1.4)


## Over him and into the floor again; or to the wall, and back from it onto the stone.
static func leap(a: Creature, dt: float) -> void:
	var m := a.memory
	var W = a.director.Boss.Whale
	var t := clampf((a.age-float(m.since))/float(cfg().leap_s),0.0,1.0)
	var goal := (Ground._flat(m.from)).lerp(m.land,t)
	goal.y = lerpf(float(m.from.y),W.BELOW,t)+4.0*float(cfg().arc_m)*t*(1.0-t)
	if m.thrown:
		# Up out of the ink, over, and down on the stone.
		t = clampf((a.age-float(m.since))/float(Ground.cfg("ink_whale").thrown_s),0.0,1.0)
		goal = (Ground._flat(m.from)).lerp(m.land,t)
		goal.y = lerpf(float(m.from.y),float(a.cfg.lift),t)+4.0*float(cfg().toss_m)*t*(1.0-t)
		W._drive(a,goal,26.0,dt)
		if t >= 1.0 and a.pos().y > a.extent.y*0.5:
			_beach(a,m.land)
		return
	if m.rams and t > 0.5:
		a.director.flash(m.land+UP*2.5,GOLD,1.8)
		a.director.cry(a,"hurt","hit")
		_crash(m.land)
		_beach(a,_room(a,m.land))
		return
	if m.rams:
		goal = (Ground._flat(m.from)).lerp(m.land,t*2.0)
		goal.y = lerpf(float(m.from.y),float(a.cfg.lift),smoothstep(0.0,0.8,t*2.0))
	W._drive(a,goal,26.0,dt)
	if t >= 1.0:
		a.director.flash(m.land+UP*0.3,SHEEN,1.4)
		m.mode = "swim"
		m.since = a.age


## It is as big as a house: where it falls there has to be room for it, and he must not lie under it.
static func _room(a: Creature, at: Vector3) -> Vector3:
	var hall: Array = cfg().hall_m
	var him: Vector3 = Ground._flat(a.director.player())
	var best := Vector3.ZERO
	var score := INF
	for i in range(-8,9):
		for j in range(-4,5):
			var p := Vector3(i/8.0*(float(hall[0])-float(cfg().body_m)),0.0,j/4.0*(float(hall[1])-float(cfg().body_m)))
			var s := p.distance_to(at)+6.0*maxf(0.0,float(cfg().clear_m)-p.distance_to(him))
			if s < score:
				score = s
				best = p
	return best


## His ice stopped it under the floor: its own way comes back at it and throws it out.
static func throw_out(a: Creature, near: Vector3) -> void:
	var m := a.memory
	Ground.of(a).cancel()
	m.mode = "leap"
	m.move = ""
	m.thrown = true
	m.rams = false
	m.since = a.age
	m.from = a.pos()
	m.land = _room(a,near)
	Life.of(a).now("dazed",float(Ground.cfg("ink_whale").thrown_s)+float(Ground.cfg("ink_whale").dazed_s))
	a.director.flash(near+UP*0.3,FROST,1.6)
	a.director.cry(a,"hurt","hit")
	_crash(near)


## It lies on the stone and cannot get back into its ink for a while.
static func _beach(a: Creature, at: Vector3) -> void:
	var m := a.memory
	var d = a.director
	var row: Dictionary = Ground.cfg("ink_whale")
	Ground.of(a).cancel()
	d.Boss.Whale._layer(a,true)
	m.mode = "breach"
	m.move = ""
	a.telegraph = 0.0
	m.scored = false
	m.held = false
	m.since = a.age
	m.breach_offset = at-Ground._flat(m.current.global_position)
	m.dazed_until = a.age+float(row.dazed_s)
	m.up_until = m.dazed_until
	m.flop_from = 0.0
	m.beat_at = maxf(float(m.beat_at),float(m.dazed_until)+0.8)
	a.next_attack = maxf(a.next_attack,float(m.dazed_until))
	Life.of(a).now("dazed",float(row.dazed_s))
	Life.of(a).hang(float(row.dazed_s),0.42)
	d.cue(a,"weakness")


## Whoever walks into the lying whale is pressed out of it again, to the side that has room.
static func _shoulder(a: Creature, dt: float) -> void:
	var c := cfg()
	var off := Ground._flat(a.director.player())-Ground._flat(a.pos())
	if off.length() > float(c.side_m):
		return
	var way := off.normalized() if off.length() > 0.2 else -Ground._flat(a.pos()).normalized()
	var at := Ground._flat(a.pos())+way*float(c.side_m)
	if absf(at.x) > float(c.hall_m[0])-0.8 or absf(at.z) > float(c.hall_m[1])-0.8:
		way = (way-Ground._flat(a.pos()).normalized()*1.5).normalized()
	_press(a,way*float(c.side_mps2)*dt)


static func _press(a: Creature, dv: Vector3) -> void:
	for part: VoxelPart in a.director.wizard.f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			part.apply_central_impulse(dv*part.mass)


static func _crash(at: Vector3) -> void:
	if SoundDirector.current != null:
		for ev in ["world.column_crash","world.column_groan"]:
			SoundDirector.current.play(ev,at)


# ------------------------------------------------------------------------------------------------------------ the flood

static func _flood(a: Creature, islands: Array) -> void:
	var m := a.memory
	m.islands = []
	for spot: Array in islands:
		m.islands.append({"at":Vector3(spot[0],0.0,spot[1]),"r":float(spot[2])})
	m.ices = []
	if m.get("flooded",false):
		return
	m.flooded = true
	m.flood_at = a.age
	for pool: Area3D in m.all_pools:
		pool.collision_layer = 0   # (its mouths lie under the ink now)
	# The ink takes his spells: ice freezes where it meets it.
	var sea := Area3D.new()
	sea.name = "InkFlood"
	sea.collision_layer = SpellLayers.LAYER_SPELL
	sea.collision_mask = 0
	sea.monitoring = false
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	(col.shape as BoxShape3D).size = Vector3(2.0*float(cfg().hall_m[0]),0.08,2.0*float(cfg().hall_m[1]))
	sea.add_child(col)
	a.director.add_child(sea)
	sea.global_position = UP*0.05
	sea.set_meta("spell_mark",func(spec: SpellSpec, p: Vector3) -> void:
		if is_instance_valid(a) and a.alive and "ice" in [spec.subject,spec.payload]:
			freeze(a,p))
	m.sea = sea


static func freeze(a: Creature, p: Vector3) -> void:
	var m := a.memory
	if not m.get("flooded",false):
		return
	if m.ices.size() >= int(cfg().ices):
		m.ices.remove_at(0)
	m.ices.append({"at":Ground._flat(p),"r":float(cfg().ice_m),"born":a.age,"until":a.age+float(cfg().ice_s)})
	a.director.flash(p+UP*0.1,FROST,0.9)
	if SoundDirector.current != null:
		SoundDirector.current.play("spell.ice.impact",p)


static func dry(a: Creature, p: Vector3) -> bool:
	return (a.memory.islands+a.memory.ices).any(func(i: Dictionary) -> bool: return (i.at as Vector3).distance_to(p) <= float(i.r)+0.15)


static func _ram(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	var d = a.director
	m.leap_until = a.age+0.45
	a.kick(UP*a.total_mass()*2.5)
	for ice: Dictionary in m.ices.duplicate():
		if (ice.at as Vector3).distance_to(h.at) <= float(ice.r)+0.35:
			# It holds; it splits only as the whale falls back from it, and the whale is thrown out beside it.
			m.ices.erase(ice)
			throw_out(a,ice.at)
			return
	for island: Dictionary in m.islands.duplicate():
		if (island.at as Vector3).distance_to(h.at) <= float(island.r)+0.3 and m.islands.size() > int(cfg().islands_left):
			m.islands.erase(island)
			d.flash(island.at+UP*0.3,STONE,1.4)
			_crash(island.at)


# ------------------------------------------------------------------------------------------------------- round the last one

static func _circle(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	var c := cfg()
	var mid: Vector3 = m.islands[0].at
	var pace := float(c.ring_mps)*pow(float(c.angrier),int(m.crashes))
	m.ring = float(m.ring)+float(m.way)*pace/float(c.ring_m)*dt
	# Its back is out of the ink all the way round: he sees where it is going.
	var q := ring_at(a,float(m.ring))
	d.Boss.Whale._drive(a,Vector3(q.x,float(c.back_m),q.z),pace*2.2,dt)
	var at := Ground._flat(a.pos())
	for ice: Dictionary in m.ices.duplicate():
		if a.age-float(ice.born) > 0.25 and (ice.at as Vector3).distance_to(at) <= float(ice.r)+float(c.nose_m)*0.6:
			m.ices.erase(ice)
			m.crashes = int(m.crashes)+1
			d.flash(ice.at+UP*0.4,FROST,1.5)
			_crash(ice.at)
			if int(m.crashes) >= int(c.crashes):
				m.crashes = 0
				throw_out(a,at)
			else:
				# It turns round, and is angrier.
				m.way = -float(m.way)
				d.cry(a,"hurt","hit")
				Life.of(a).lash(at-mid+UP,1.2)
			return
	if m.move == "" and not d.Boss.Whale._lane(a):
		Beats.press(a,SCORE[CIRCLE],false,[],at)


## Where its head points: at him, but the way it swims on its round.
static func heading(a: Creature) -> Vector3:
	if act(a) == CIRCLE and a.memory.mode == "swim" and a.memory.has("ring"):
		return ring_at(a,float(a.memory.ring)+float(a.memory.way)*1.2)
	return a.director.player()


## A place on its round.
static func ring_at(a: Creature, angle: float) -> Vector3:
	return a.memory.islands[0].at+Vector3(sin(angle),0.0,cos(angle))*float(cfg().ring_m)


# ---------------------------------------------------------------------------------------------------------- the next step

## The whale's next step, from its own state (boss_clue.gd). It can only be struck while it lies helpless, and what makes it so
## is each time his own place: the light lies on the floor where he has to stand.
static func next(a: Creature) -> Dictionary:
	var d = a.director
	var Clue = d.Clue
	var W = d.Boss.Whale
	var m := a.memory
	var c := cfg()
	var him: Vector3 = Ground._flat(d.player())
	var part := act(a)
	# A hit advances the score before the dive installs the new arena.
	# In that gap the old ice (if any) belongs to the previous act.
	var changing := part != int(m.get("part",LID))
	var islands: Array = m.get("islands",[])
	var ices: Array = m.get("ices",[])
	var circling := part == CIRCLE and not changing and m.has("ring") and m.has("way") and not islands.is_empty()
	var out: Dictionary = Clue.row("under","Wait until it lies helpless.","",a.pos(),{"shut":true})
	var bare: bool = m.exhausted or not m.scored and m.mode == "breach" and (W.dazed(a) or helpless(a) or not is_finite(a.next_attack)) and (m.pools.size() == 1 or helpless(a))
	if bare:
		out = Clue.row("belly","Strike the whale with an Earth Bolt!","earth",W.aim(a),{"any":true,"open":true,"wide":1.2,"out":1.8,
			"until":float(m.dazed_until) if W.dazed(a) or helpless(a) else INF,"span":float(Ground.cfg("ink_whale").dazed_s)})
	elif part == LID and m.pools.size() > 1:
		var pool: Vector3 = W.aim(a)
		out = Clue.row("pools","Seal all but one pool with Ice Bolts.","ice",pool,{"wide":0.9,"out":0.4})
	elif changing or m.mode == "breach" or m.mode == "leap" or float(m.daze_at) > 0.0:
		pass
	elif part == LID:
		var lid := Vector3.INF
		for pool: Area3D in m.all_pools:
			if not pool in m.pools and (not lid.is_finite() or pool.global_position.distance_to(him) < lid.distance_to(him)):
				lid = Ground._flat(pool.global_position)
		if lid.is_finite():
			out = _bait(d,lid,him,float(Ground.cfg("ink_whale").lid_m)*0.7)
	elif part == LEAP:
		var from: Vector3 = Ground._flat(m.current.global_position)
		var way := (him-from).normalized()
		var wall: Dictionary = d.projectiles._ray(him+UP*1.3,him+UP*1.3+way*30.0)
		if not wall.is_empty() and him.distance_to(Ground._flat(wall.position)) > float(c.over_m)*0.8:
			var spot := Ground._flat(wall.position)-way*1.3
			out = Clue.row("wall","Stand with a wall close behind you: it leaps at you.","",spot+UP*0.1,{"walk":true,"stand":spot,"wide":0.9})
		else:
			out = Clue.row("walled","It leaps at you and into the wall. Step aside in time!","",a.pos(),{"shut":true})
	elif part == FLOOD and m.get("flooded",false):
		if ices.is_empty():
			# If all the stone is gone, mark fresh ink beside the player.
			var isle: Dictionary = islands[0] if not islands.is_empty() else {"at":him,"r":c.ice_m}
			for island: Dictionary in islands:
				if (island.at as Vector3).distance_to(him) < (isle.at as Vector3).distance_to(him):
					isle = island
			var mid := Ground._flat(-(isle.at as Vector3)).normalized() if (isle.at as Vector3).length() > 0.5 else Vector3.RIGHT
			out = Clue.row("freeze","Freeze the ink beside you with an Ice Bolt.","ice",(isle.at as Vector3)+mid*(float(isle.r)+1.1)+UP*0.06,{"wide":0.8,"out":0.3})
		else:
			var ice: Dictionary = ices[-1]
			out = _bait(d,ice.at,him,float(ice.r))
	elif circling:
		if ices.is_empty():
			out = Clue.row("ring","Freeze the ink in its way with an Ice Bolt.","ice",ring_at(a,float(m.ring)+float(m.way)*float(c.ahead_rad))+UP*0.06,{"wide":0.8,"out":0.3})
		else:
			out = Clue.row("iced","It swims into your ice.","",a.pos(),{"shut":true})
	out.done = [int(m.hits),int(bare),int(m.get("crashes",0)),(m.all_pools as Array).size()-(m.pools as Array).size() if part == LID else 0,ices.size(),int(m.get("half",false))]
	if part == LID:
		out.parts = [(m.all_pools as Array).size()-(m.pools as Array).size(),(m.all_pools as Array).size()-1]
	elif circling:
		out.parts = [int(m.get("crashes",0)),int(c.crashes)]
	return out


## It comes up where he stands: under something that holds.
static func _bait(d, at: Vector3, him: Vector3, reach: float) -> Dictionary:
	if him.distance_to(at) > reach:
		return d.Clue.row("bait","Stand on the ice: it comes up under you.","",at+UP*0.1,{"walk":true,"stand":at,"wide":0.9})
	return d.Clue.row("baited","Let it come, and step off the ice in time!","",at+UP*0.1,{"shut":true})


# ------------------------------------------------------------------------------------------------------------ how it looks

static func _paint(a: Creature) -> void:
	var m := a.memory
	if a.director.yard.headless or a.age < float(m.get("sea_drawn",-1.0))+0.06:
		return
	m.sea_drawn = a.age
	if not is_instance_valid(m.get("sea_art")):
		m.sea_art = VoxelShape.new()
		a.director.add_child(m.sea_art)
		m.sea_art.top_level = true
	var out := []
	var hall: Array = cfg().hall_m
	var rise := clampf((a.age-float(m.flood_at))/float(cfg().change_s),0.0,1.0)
	var step_ := 0.7
	for i in range(-floori(float(hall[0])/step_),floori(float(hall[0])/step_)+1):
		for j in range(-floori(float(hall[1])/step_),floori(float(hall[1])/step_)+1):
			var p := Vector3(i*step_,0.0,j*step_)
			if dry(a,p):
				continue
			var wave := 0.05*sin(a.age*1.9+i*0.7+j*0.9)
			var crest := sin(a.age*1.3+i*0.55-j*0.8) > 0.9
			out.append([p+UP*(-0.27+wave-0.6*(1.0-rise)),0.71,SHEEN if crest else INK,0.0,0.4,0.9])
	for island: Dictionary in m.islands:
		_rim(out,island.at,float(island.r),STONE,0.30)
	for ice: Dictionary in m.ices:
		var left := clampf((float(ice.until)-a.age)/2.0,0.0,1.0)
		var grown := clampf((a.age-float(ice.born))/0.25,0.0,1.0)
		for i in 60:
			var q := Vector3(sin(i*2.4),0,cos(i*2.4))*float(ice.r)*grown*sqrt((i+0.5)/60.0)
			out.append([(ice.at as Vector3)+q+UP*0.03*sin(i*1.7),0.34*(0.55+0.45*left),FROST if i%4 else Color.WHITE,0.0,0.8,1.0])
	(m.sea_art as VoxelShape).set_cubes(out)


static func _rim(out: Array, at: Vector3, r: float, c: Color, size: float) -> void:
	var n := ceili(TAU*r/(size*1.05))
	for i in n:
		var ang := TAU*i/n
		out.append([at+Vector3(sin(ang),0,cos(ang))*r+UP*(0.03+0.05*(i%3)),size*(0.9+0.2*(i%2)),c.darkened(0.12*(i%3)),0.0,1.0])


static func cleanup(a: Creature) -> void:
	var m := a.memory
	m.flooded = false
	if is_instance_valid(m.get("sea")):
		m.sea.queue_free()
	if is_instance_valid(m.get("sea_art")):
		# The hall drains as it dies.
		var art: Node3D = m.sea_art
		var sink := art.create_tween()
		sink.tween_property(art,"position",Vector3.DOWN*0.9,1.6)
		sink.tween_callback(art.queue_free)
