extends "res://scripts/duel/open_creatures.gd"
## The third exam. The same two Beast Bolts have the same cost and effect
## for either seat. The normal duel executor has already checked backfire.
## No grammar overrides, artificial casts, transport or scoring entries.
const MOTH := "glyph_moth"
const CRANE := "foldling_crane"
const SWARM := 3
const BITE_WARN := 0.58
const BITE_TIME := 1.0
const DIVE_WARN := 0.5
const DIVE_SPEED := 7.0
const DIVE_REACH := 6.0
const DIVE_CONTACT := 0.65
const MOTH_SECONDS := 20.0
const CRANE_SECONDS := 30.0
var _hands: Array[CasterInput] = []
var _calls := [0,0]
var _strokes := [-1,-1]
var _comma := [-1.0,-1.0]
var _biters: Array[Creature] = [null,null]
var _shake := [0.0,0.0]


static func attach(court: Courtyard, casters: Array) -> Node:
	var duel := court.get_parent() as DuelMatch
	if duel == null or duel.networked or duel.opts.get("rector",false) != true or duel.round_i != 3 or casters.size() != 2:
		return null
	var existing := court.get_node_or_null("OpenCreatures")
	if existing != null:
		return existing
	var calls = load("res://scripts/duel/rector_summons.gd").new()
	calls.name = "OpenCreatures"
	court.add_child(calls)
	calls._open(duel,casters)
	return calls


func _open(duel: DuelMatch, casters: Array) -> void:
	_setup_common(duel)
	for slot in 2:
		_hands.append(casters[slot].input)
		# No voxel import, body splitting or joint setup on the casting tick.
		for i in SWARM+1:
			var id := slot*(SWARM+1)+i+1
			_reserve[id] = _prepare(id,MOTH if i<SWARM else CRANE)
	m.court.hits.landed.connect(_hit)
	m.court.rules.round_over.connect(_over)


func _radius(cid: String) -> float:
	return DIVE_CONTACT if cid==CRANE else super._radius(cid)


func _running() -> bool:
	return is_instance_valid(m.court) and m.opts.get("rector",false) == true and m.round_i==3 \
		and not m.networked and m.phase in ["fight","final_test"] and not m.decided and not m.court.rules.over


## Counts only the successful public summon entrances.
func calls_left(slot: int) -> bool:
	return slot in [0,1] and int(_calls[slot])<mini(2,Tuning.i("duel.max_summons"))


## True consumes this release. If there is no clear space, or the two
## exam summons have already been used, the spell remains a regular Bolt.
func summon_cast(ev: CastEvent) -> bool:
	if ev == null or ev.spec == null or ev.spec.backfire or not _running():
		return false
	var s := ev.spec
	if s.subject != "beasts" or s.form != "bolt" or not s.payload.is_empty() or ev.results.size()>1:
		return false
	var slot := ev.slot
	if slot not in [0,1] or ev.caster != m.wizard(slot) or not ev.caster.f.alive:
		return false
	if not calls_left(slot):
		return false
	var count := SWARM if _calls[slot]==0 else 1
	var owned := 0
	for animal in active:
		if animal.memory.summoner == slot:
			owned += 1
	if count+owned>Tuning.i("creature.cap_per_wizard"):
		return false
	var cid := MOTH if count==SWARM else CRANE
	var points := _gates(ev,cid,count)
	if points.size()<count:
		return false
	_calls[slot] += 1
	for i in count:
		var serial := slot*(SWARM+1)+(i if cid==MOTH else SWARM)+1
		var direction := m.wizard(1-slot).f.torso.global_position-points[i]
		var a := _spawn(serial,cid,points[i],atan2(direction.x,direction.z),false)
		a.team = ev.caster.f.team
		a.memory.summoner = slot
		a.memory.target_slot = 1-slot
		a.memory.end_at = m.clock+(MOTH_SECONDS if cid==MOTH else CRANE_SECONDS)
		a.memory.number = i
		a.memory.silenced = false
		a.memory.diving = false
		a.memory.ended = false
		a.next_attack = m.clock+0.65
	m._log("summon",{"slot":slot,"cid":cid,"count":count})
	return true


## Admit the whole flock together. The ward, columns, surviving gallery,
## player bodies and any cover the opponent raised are all real obstacles.
func _gates(ev: CastEvent, cid: String, count: int) -> Array[Vector3]:
	var chosen: Array[Vector3] = []
	var base := ev.caster.f.torso.global_position
	var start := atan2(ev.aim_dir.x,ev.aim_dir.z)
	var radius := 0.79 if cid==CRANE else 0.26
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	var ward := m.court.ward
	for i in 16:
		var angle := start+(float(i%8)-3.5)*0.57*(1.0 if i<8 else -1.0)
		# Prefer the edges of the wand arc. Keep the reticle clear.
		var p := base+Vector3(sin(angle),0,cos(angle))*(1.85 if i<8 else 2.65)
		p.y = maxf(1.4,base.y+0.74+0.24*(i%3))
		if p.x<ward.x0+radius or p.x>ward.x1-radius or p.z<ward.z0+radius or p.z>ward.z1-radius:
			continue
		query.transform = Transform3D(Basis.IDENTITY,p)
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty() or not _visible(base,p):
			continue
		chosen.append(p)
		if chosen.size()==count:
			break
	return chosen


func _hit(ev: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	if not f is Creature or f not in active:
		return
	var a := f as Creature
	if ev.school=="psychic" or (a.cid==MOTH and ev.school in ["air","fire"]) or (a.cid==CRANE and ev.school=="fire"):
		a.memory.ended = true
	a.memory.silenced = true
	a.memory.diving = false
	a.memory.warn_until = 0.0
	a.telegraph = 0.0
	a.next_attack = m.clock+0.8


func _over(_winner: int, _loser: int, _reason: String) -> void:
	for a: Creature in active.duplicate():
		_retire(a)
	for hand in _hands:
		hand.trial_tremor = 0.0


func _physics_process(dt: float) -> void:
	if not is_instance_valid(m) or not _running():
		return
	for a: Creature in active.duplicate():
		var lost := not a.alive or a.torso.alive_count == 0 or a.lost_fraction()>=0.35 or bool(a.memory.ended)
		if lost or m.clock>=float(a.memory.end_at) or not m.wizard(a.memory.summoner).f.alive or a.pos().y < -1.0:
			_retire(a)
			continue
		a.age += dt
		a.stagger = maxf(0.0,a.stagger-dt)
	for target in 2:
		_hands[target].trial_tremor = 0.02 if m.clock<float(_shake[target]) else 0.0
		_bite(target)
	for a: Creature in active.duplicate():
		var slot := int(a.memory.target_slot)
		var rival := m.wizard(slot)
		if a.stagger <= 0.0 and rival.f.alive:
			if a.cid==MOTH:
				_flutter(a,rival,dt)
			else:
				_dive(a,rival,dt)
		a.visual.animate(a,dt)


## One visible commitment per opposing line, even in a three-body swarm.
## A true comma starts a fresh line. A dwell alone never resets the clock.
## The bite releases the actual partial stroke to the normal recognizer.
func _bite(slot: int) -> void:
	var ci := _hands[slot]
	if not ci.drawing or ci.stroke==null:
		_biters[slot] = null
		return
	var ts := ci.stroke.times
	var start := 0.0
	var pause := Tuning.f("casting.comma_pause_s")
	for i in range(ts.size()-1,0,-1):
		if ts[i]-ts[i-1] >= pause-0.0001:
			start = ts[i]
			break
	var age := ci.stroke_time()-start
	if ci.strokes_begun != _strokes[slot] or start != _comma[slot]:
		_strokes[slot] = ci.strokes_begun
		_comma[slot] = start
		_biters[slot] = null
	if age < BITE_WARN:
		return
	var tip := ci.wizard.tip()
	var attacker := _biters[slot]
	if not is_instance_valid(attacker) and age<0.7:
		var best := 2.25
		for a in active:
			if a.cid != MOTH or a.memory.target_slot != slot or a.next_attack>m.clock or a.stagger>0.0:
				continue
			var d := a.pos().distance_to(tip)
			if d<best and _visible(a.pos(),tip):
				best = d
				attacker = a
		if attacker != null:
			attacker.memory.silenced = false
			_biters[slot] = attacker
			_sound(attacker,"windup")
	if not is_instance_valid(attacker) or attacker not in active or attacker.memory.silenced:
		return
	attacker.telegraph = maxf(0.0,BITE_TIME-age)
	if age<BITE_TIME:
		return
	attacker.memory.silenced = true
	attacker.next_attack = m.clock+0.87
	if attacker.stagger>0.0 or attacker.pos().distance_to(tip)>0.73 or not _visible(attacker.pos(),tip):
		return
	if DuelDodge.passing(ci.wizard.f) or DuelWard.area_take(ci.wizard.f,attacker.pos(),1.0,1.0,"beasts"):
		return
	_sound(attacker,"hit")
	m._log("moth_bite",{"slot":slot,"age":age})
	ci.release()


func _flutter(a: Creature, enemy: Wizard, dt: float) -> void:
	# Only the pursuit is fooled. Bites still need the real wand within reach.
	var tip := preload("res://scripts/duel/pairs/shadow_twin.gd").offer(m.wizard(a.memory.summoner).f,enemy.f,a.pos(),enemy.tip(),int(a.memory.number))
	var theta := a.age*1.44+float(a.memory.number)*TAU/SWARM
	var committed: bool = a==_biters[enemy.slot] and not a.memory.silenced
	var target := tip
	if not committed:
		a.telegraph = 0.0
		target += Vector3(1.16*cos(theta),0.44+0.21*sin(2.0*theta),1.16*sin(theta))
	target.y = maxf(target.y,0.38)
	a.face(tip,dt)
	a.seek(target,7.0 if committed else float(a.cfg.speed),dt)


## The crane's beak points at a fixed hand position for half a second.
## It cannot turn in flight, retarget after a sidestep or sever the arm.
func _dive(a: Creature, enemy: Wizard, dt: float) -> void:
	var state := a.memory
	var part := enemy.f.by_name.get("forearm"+enemy.wand_side()) as VoxelPart
	if not is_instance_valid(part) or part.severed:
		state.warn_until = 0.0
		state.diving = false
		a.telegraph = 0.0
		a.seek(a.home,a.cfg.speed,dt)
		return
	var arm := part.global_position
	if state.diving:
		var at := a.pos()
		var delta := arm-at
		var distance := delta.length()
		if distance<=DIVE_CONTACT and _visible(at,arm):
			state.diving = false
			if not DuelDodge.passing(enemy.f) and not DuelWard.area_take(enemy.f,at,1.0,1.0,"beasts"):
				var hit := HitEvent.new()
				hit.caster_id = state.summoner
				hit.school = "beasts"
				hit.kind = "cut"
				hit.point = arm
				hit.velocity = state.course*DIVE_SPEED
				hit.mass_kg = a.total_mass()
				hit.normal = -state.course
				hit.can_sever = false
				hit.time = m.clock
				m.court.hits.push(hit,enemy.f,part)
				_shake[enemy.slot] = m.clock+0.3
				_sound(a,"hit")
		elif m.clock>=float(state.arrive):
			state.diving = false
		return
	if state.warn_until>0.0:
		a.face(state.aim,dt)
		a.telegraph = maxf(0.0,float(state.warn_until)-m.clock)
		if a.telegraph>0.0:
			a.seek(state.rise,a.cfg.speed,dt)
			return
		state.warn_until = 0.0
		a.next_attack = m.clock+float(a.cfg.interval)
		if not _visible(a.pos(),state.aim):
			return
		state.diving = true
		state.course = a.pos().direction_to(state.aim)
		state.arrive = m.clock+minf(0.8,a.pos().distance_to(state.aim)/DIVE_SPEED+0.1)
		a.kick((state.course*DIVE_SPEED-a.torso.linear_velocity)*a.total_mass())
		return
	var dir := a.pos()-arm
	dir.y = 0.0
	var flank := dir.normalized() if dir.length()>0.1 else Vector3.RIGHT
	a.seek(arm+flank*3.1+Vector3.UP*1.3,a.cfg.speed,dt)
	a.face(arm,dt)
	var hand := _hands[enemy.slot]
	if not hand.drawing or hand.stroke_time()<0.25 or m.clock<a.next_attack:
		return
	if a.pos().distance_to(arm)>DIVE_REACH or not _visible(a.pos(),arm):
		return
	# The crane commits to one position. The real arm remains the only hit target.
	state.aim = preload("res://scripts/duel/pairs/shadow_twin.gd").offer(m.wizard(state.summoner).f,enemy.f,a.pos(),arm,int(state.number))
	state.rise = a.pos()+Vector3.UP*0.5
	state.warn_until = m.clock+DIVE_WARN
	a.telegraph = DIVE_WARN
	_sound(a,"windup")
