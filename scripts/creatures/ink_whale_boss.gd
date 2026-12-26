extends RefCounted
## Chapter 5. Each opening is a real spell target independent of the
## creature. While diving the same articulated body swims in the vault's
## submerged collision layer. No hiding, respawning or frozen bodies.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Acts := preload("res://scripts/creatures/whale_acts.gd")
const Art := preload("res://scripts/creatures/ink_whale_art.gd")
const TABLE := "res://data/creatures/bestiary/ink_whale.json"
const INK_LAYER := 1 << 26
const BED_LAYER := 1 << 27
const BELOW := -4.73
const WALL := Vector3(0.2,2.0,7.91)
const STORY_BEAT := 20
const WIND_M := 3.0 # bestiary/ink_whale.md §5, Air
const WIND_S := 0.18
const INK := Color("343370")
const GOLD := Color("ffd67a")
const LIDS := {"ice":Color("8eeaff"),"earth":Color("c8976c"),"life":Color("5cda89"),
	"necromancy":Color("b688eb"),"fire":Color("ff7450"),"alchemy":Color("c3a37b")}
const MOVES := {"spout":"ink_spout","rim":"breach_strike","flop":"belly_flop","rain":"ink_rain",
	"ram":"lid_ram","plug":"plug_blast","undertow":"undertow","tail":"tail_slap","brood":"splash_brood"}
static var _cfg := {}


const HARD := ["earth","ice","fire","arcane","blades"]   # what goes through its blubber in one blow


static func _read(row: Dictionary) -> Dictionary:
	var out := {}
	for key in row:
		var item: Variant = row[key]
		if item is Dictionary:
			out[key] = item.value if item.has("value") else _read(item)
	return out


static func mass_kg() -> float:
	if _cfg.is_empty():
		_cfg = _read(JSON.parse_string(FileAccess.get_file_as_string(TABLE)))
	return float(_cfg.body.mass_kg)


static func enter(a: Creature) -> void:
	mass_kg()
	var m := a.memory
	var hard: bool = a.director.activity == "expert"
	var tier := 3 if hard else 2
	m.merge({"vault":true,"hard":hard,"hits":0,"goal":int(_cfg.boss.solving_hits[tier]),
		"all_pools":[],"pools":[],"mouths":{},"layers":[],"mode":"swim","since":a.age,
		"move":"","wind":0.0,"ready":{},"target":Vector3.ZERO,"counter":null,
		"up_until":0.0,"next_rise":a.age+3.4,"rise_at":0.0,"scored":false,"exhausted":false,
		"corner_at":0.0,"drain":0.0,"held":false,"dim_until":0.0,"dilute_until":0.0,
		"pull_until":0.0,"rain_until":0.0,"rain_at":Vector3.ZERO,"flow_at":Vector3.ZERO,
		"stain_until":0.0,"washed_until":0.0,"rain_ink":null,
		"rain_from":Vector3.ZERO,"wind_delta":Vector3.ZERO,"wind_at":0.0,
		"flop_from":0.0,"flop_dir":Vector3.ZERO,"grounded":false,"wait_until":0.0,
		"next_draw":0.0,"last_hit_at":-1.0,"trail":[],"last_wake":-1.0,"retort":false,
		"radius":float(_cfg.motion.pool_radius_m),"breach_offset":Vector3.ZERO,"sand":{}},true)
	m.merge({"dazed_until":0.0,"daze_at":-1.0,"hunting":false,"leap_until":0.0})
	Beats.start(a)
	a.visual.get_node("ink_pool").visible = false
	var sites := [Vector3(3.9,0.07,0),Vector3(-0.18,0.07,-3.55),Vector3(-0.18,0.07,3.55),Vector3(5.9,0.07,-3.8)]
	for i in int(_cfg.mechanic.pools[tier]):
		var area := Area3D.new()
		area.name = "InkMouth%d" % i
		var col := CollisionShape3D.new()
		var bowl := CylinderShape3D.new()
		bowl.radius = m.radius
		bowl.height = 0.21
		col.shape = bowl
		area.add_child(col)
		area.collision_layer = SpellLayers.LAYER_SPELL
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta("pool_owner",a)
		a.add_child(area)
		area.top_level = true
		area.global_position = sites[i]
		m.all_pools.append(area)
		m.pools.append(area)
		m.mouths[area] = {"seal":"","rams":0,"since":0.0,"expires":0.0,"heat":0.0,"flame":-1.0,"fixed":false}
	m.current = m.pools[0]
	# A bed just under the deepest stroke. The whale never touches the
	# player or the building while below, even through a shattered tile.
	var bed := StaticBody3D.new()
	bed.name = "InkBed"
	bed.collision_layer = BED_LAYER
	bed.collision_mask = INK_LAYER
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(28.0,0.40,20.0)
	floor_col.shape = floor_shape
	bed.add_child(floor_col)
	a.add_child(bed)
	bed.top_level = true
	bed.global_position = Vector3(0,BELOW-a.extent.y*0.5-0.61,0)
	m.bed = bed
	for body: VoxelPart in a.parts:
		m.layers.append([body,body.collision_layer,body.collision_mask])
		body.gravity_scale = 0.0
	_layer(a,false)
	a.set_pose(Transform3D(a.torso.global_basis,_point(m.current,BELOW)))
	Art.enter(a)


static func cleanup(a: Creature) -> void:
	var m := a.memory
	Acts.cleanup(a)
	for area in m.all_pools:
		if is_instance_valid(area):
			area.collision_layer = 0
			area.queue_free()
	m.pools.clear()
	m.mouths.clear()
	for key in ["bed","calligraphy"]:
		if is_instance_valid(m.get(key)):
			m[key].queue_free()


static func _point(area: Area3D, height: float) -> Vector3:
	var p := area.global_position
	p.y = height
	return p


static func _bank(a: Creature) -> Vector3:
	var m := a.memory
	if m.pools.size()!=1 or m.hits==0 or m.exhausted:
		return Vector3.ZERO
	if not m.hard and (a.director.activity!="" or a.director.get_meta("story_beat",-1)!=STORY_BEAT):
		return Vector3.ZERO
	# Start under the same pool. Cross the waterline inside its rim, then
	# carry that diagonal into the air. Side pools bank along the long
	# axis of the vault so the flukes stay clear of the nearest wall.
	var axis := Vector3.BACK if m.current==m.all_pools[0] else Vector3.RIGHT
	var side := 1.0 if m.hits%2==1 else -1.0
	return axis*side*float(m.radius)*1.75


static func _crest(a: Creature) -> Vector3:
	return _point(a.memory.current,float(a.cfg.lift))+a.memory.breach_offset


static func _layer(a: Creature, up: bool) -> void:
	for record in a.memory.layers:
		var part: VoxelPart = record[0]
		if not is_instance_valid(part) or part.severed or part.alive_count <= 0:
			continue
		part.collision_layer = int(record[1]) if up else INK_LAYER
		part.collision_mask = int(record[2]) if up else BED_LAYER


static func aim(a: Creature) -> Vector3:
	var m := a.memory
	if m.pools.size() > 1 and not m.exhausted and Acts.act(a) == Acts.LID:
		# Keep a clear line to the far pool. Avoid taking a shot through
		# a creature currently filling one of the closer mouths.
		var best: Area3D = m.pools.back()
		var cost := INF
		for area: Area3D in m.pools:
			var range_m := area.global_position.distance_to(a.director.hand())
			if m.mode == "breach" and area == m.current:
				range_m += 15.0
			if range_m < cost:
				cost = range_m
				best = area
		return best.global_position
	var center := Vector3(0.83,1.60,0.02)
	if m.mode == "breach":
		var model: Node3D = a.visual.get_node("whale")
		return model.to_global(a.visual.bent(center)-a.visual._pivot("whale"))
	return _crest(a)+a.torso.global_basis*center


static func raise_lid(actors: Array, at: Vector3, spec: SpellSpec) -> void:
	if spec == null or spec.form != "raise" or spec.subject not in ["life","necromancy"]:
		return
	for a: Creature in actors:
		if not is_instance_valid(a) or not a.alive or not a.memory.has("vault"):
			continue
		var nearest: Area3D
		var best := float(a.memory.radius)+0.25
		for pool: Area3D in a.memory.pools:
			var gap := (at-pool.global_position).slide(Vector3.UP).length()
			if gap < best:
				nearest = pool
				best = gap
		if nearest:
			seal(a,nearest,spec,at)
		return


## Time on the last opening, not on the body. A hit as the ink starts
## swelling can still slow the remaining ascent. Stop before the head
## appears, when the player should already be aiming the finishing shot.
static func time_window(a: Creature) -> bool:
	var m := a.memory
	if a.director.activity!="" or m.exhausted or m.pools.size()!=1 or not m.sand.is_empty():
		return false
	return m.mode in ["swim","dive"] or (m.mode=="surface" and m.rise_at-a.age>=float(_cfg.motion.surface_s)*0.5)


static func _slow(m: Dictionary) -> float:
	return 1.0 if m.sand.is_empty() else float(_cfg.schools.time.slow_k)


static func _hourglass(a: Creature, spec: SpellSpec, serial: int) -> void:
	if serial<=0 or not time_window(a) or spec.form!="bolt" or spec.subject!="time" or spec.payload!="" \
			or spec.copies!=1 or spec.backfire or spec.quality!=RecognitionResult.Quality.CLEAN:
		return
	var ev: CastEvent = a.director.projectiles.event_for(serial)
	if ev==null or ev.spec!=spec or ev.caster!=a.director.wizard or ev.mana_before<=ev.mana_after:
		return
	var m := a.memory
	var at: Vector3 = m.current.global_position
	var eye: Vector3 = (a.director.player()-at).slide(Vector3.UP).normalized()
	m.sand = {"serial":serial,"at":a.age,"eye":eye if not eye.is_zero_approx() else Vector3.LEFT}
	if m.mode=="surface":
		# Preserve both the physical path fraction and the painted swell.
		m.rise_at = a.age+(m.rise_at-a.age)*_slow(m)
		m.since = a.age-(a.age-m.since)*_slow(m)
		m.wind = m.rise_at-m.since
	a.director.flash(at,Art.SAND,0.46)


static func seal(a: Creature, pool: Area3D, spec: SpellSpec, at: Vector3, serial := 0) -> void:
	if not is_instance_valid(a) or not a.alive or not a.memory.has("vault") or spec == null:
		return
	var m := a.memory
	if not m.mouths.has(pool):
		return
	var lid: Dictionary = m.mouths[pool]
	var school := spec.subject
	if school not in LIDS and spec.payload in LIDS:
		school = spec.payload
	if school == "nature":
		school = "life"
	if school == "gravity" and lid.seal == "earth":
		lid.fixed = true
		return
	if school == "levitation" and lid.seal == "earth":
		_reopen(a,pool)
		return
	if school == "time" and lid.seal == "ice":
		lid.rams = 0
		return
	if school=="time" and pool==m.current and pool in m.pools:
		_hourglass(a,spec,serial)
		return
	if school in ["lightning","sound"] and pool in m.pools and m.mode == "swim":
		m.current = pool
		m.next_rise = a.age + float(_cfg.mechanic.breach_tell_s)
		m.dim_until = m.next_rise + float(_cfg.schools.lightning.stun_s)
		return
	if school not in LIDS or lid.seal in ["fire","alchemy"] or (pool in m.pools and m.pools.size()==1):
		return
	if school == "earth" and spec.form != "bolt":
		return
	if school == "necromancy" and spec.form != "raise":
		return
	if school == "fire":
		if spec.form != "beam":
			return
		# The trial executor samples Beam contacts at its pulse interval.
		# A missed pulse abandons the hold, duplicate copies add no time.
		var elapsed := a.age-float(lid.flame)
		var pulse := float(a.director.projectiles._cfg.pulse_s)
		lid.heat = float(lid.heat)+elapsed if lid.flame >= 0.0 and elapsed < pulse*1.45 else 0.0
		lid.flame = a.age
		if float(lid.heat)+0.0001 < float(_cfg.mechanic.fire_seal_s):
			return
	var fresh: bool = m.pools.has(pool)
	lid.seal = school
	lid.since = a.age
	lid.rams = 0
	lid.heat = 0.0
	lid.fixed = false
	lid.expires = 0.0
	if school in ["life","necromancy"]:
		lid.expires = a.age + (4.0 if school == "life" else 6.0)
	if m.counter == pool:
		m.counter = null
		if m.move in ["plug","ram"]:
			a.telegraph = 0.0
			m.move = ""
	a.director.flash(at,LIDS[school],0.91)
	if not fresh:
		return
	m.pools.erase(pool)
	if m.pools.size() == 1:
		m.corner_at = a.age
	if pool == m.current and not m.exhausted:
		if m.mode in ["breach","surface"]:
			_dive(a,pool)
		m.current = m.pools[0]


static func _reopen(a: Creature, pool: Area3D) -> void:
	var m := a.memory
	if m.pools.has(pool):
		return
	var lid: Dictionary = m.mouths[pool]
	lid.seal = ""
	lid.rams = 0
	lid.expires = 0.0
	lid.fixed = false
	m.pools.append(pool)
	if m.mode in ["swim","dive"]:
		m.sand = {} # Reopening another exit spoils a pending trap.
	a.director.flash(pool.global_position,INK,0.83)


# The last third of the rise puts the visible head in the path of a
# pre-charged Bolt. Only the usual live voxel trace can contact it.
static func rising_target(a: Creature) -> bool:
	var m := a.memory
	return m.has("vault") and m.mode=="surface" and a.pos().y>=0.30 \
		and float(m.rise_at)-a.age <= float(_cfg.motion.surface_s)*_slow(m)/3.0


static func hit(a: Creature, school: String, payload: String, at: Vector3) -> void:
	var m := a.memory
	if m.mode != "breach" and (at.y<0.3 or not rising_target(a)):
		return
	# The voxel model has a separate ink curtain hanging across the face.
	# The upper drops are physically in the line of fire. An aimed shot
	# through them is valid, but wet floor foam is still safe for the whale.
	if a.last_part in ["drips","splash"]:
		if at.y < a.pos().y-1.4:
			return
	elif a.last_part not in ["whale","dorsal","eye_near","eye_far","fin_near","fin_far"]:
		return
	var elements := [school,payload]
	if "water" in elements:
		m.dilute_until = a.age+float(_cfg.schools.water.dilute_s)
	if "light" in elements or "lightning" in elements:
		m.dim_until = a.age+float(_cfg.schools.light.dazzle_s)
		if m.move == "spout":
			m.move = ""
			a.telegraph = 0.0
	if not m.held and ("ice" in elements or "telekinesis" in elements or "lightning" in elements):
		m.held = true
		m.up_until += float(_cfg.schools.telekinesis.hold_s)
	# Loss of ink is independent of the body's guarded voxel budget.
	if not m.exhausted and not Acts.on(a):   # (in the story only its own four mistakes end it)
		var gain := 1.2 if "water" in elements else 1.0
		m.drain = minf(1.0,float(m.drain)+gain*maxf(0.037,a.last_wear/maxf(1.0,float(a._whole_cells))))
		if m.drain >= float(_cfg.boss.drained_share):
			m.exhausted = true
			m.scored = false
			m.up_until = INF
			a.director.flash(a.pos(),INK,1.7)
	if not m.exhausted and (m.pools.size()!=1 and not Acts.helpless(a) or m.scored):
		return
	if not m.exhausted and is_finite(a.next_attack) and not dazed(a) and m.daze_at <= 0.0:
		a.director.flash(at,INK,0.5)   # (its blubber closes over the blow: it has to be helpless first)
		return
	if not m.exhausted and not HARD.any(func(s: String) -> bool: return s in elements) and not m.get("half",false):
		m.half = true   # (what does not bruise it needs a second blow)
		a.director.flash(at,GOLD,0.6)
		a.director.cue(a,"hit")
		return
	m.half = false
	m.scored = not m.exhausted
	m.hits += 1
	m.last_hit_at = a.age
	m.retort = not m.exhausted
	m.corner_at = a.age
	a.director.flash(at,GOLD,1.15)
	if m.hits >= m.goal:
		for other: Creature in a.director.active.duplicate():
			if other != a and other.cid == "ink_drops":
				a.director.defeat(other,false)
		a.director.defeat(a)


## Between two openings it hunts under the floor: its shadow runs after him, stops, and the stone bursts where he stood. It
## is as heavy as a house and it does not look up: led under a lid he has sealed, it breaks its own head on it, and is thrown
## out of the last open pool with its belly up. Nothing else brings it up helpless.
static func _hunt(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack) or m.exhausted:
		return
	var ground = Ground.of(a)
	m.hunting = not ground.find("whale_hunt").is_empty()
	if m.mode == "breach" and m.move == "" and not dazed(a):
		Beats.press(a,int(m.hits),true,["hunt"],a.pos())   # (up and awake it blows ink over the hall)
		return
	if m.mode != "swim" or m.move != "" or a.age < float(m.dazed_until) or m.daze_at > 0.0:
		return
	var id := Beats.press(a,int(m.hits),false,[],m.current.global_position)
	if id == "hunt":
		m.hunting = true
		m.next_rise = maxf(float(m.next_rise),a.age+float(Ground.cfg("ink_whale").hunt.tell)+float(_cfg.mechanic.breach_tell_s)+0.6)
		ground.find("whale_hunt").when = func(h: Dictionary) -> void:
			if is_instance_valid(a) and a.alive:
				_ram_up(a,h)


static func sealed_near(a: Creature, p: Vector3) -> Area3D:
	for pool: Area3D in a.memory.all_pools:
		if not pool in a.memory.pools and Ground._flat(pool.global_position).distance_to(Ground._flat(p)) <= float(Ground.cfg("ink_whale").lid_m):
			return pool
	return null


static func _ram_up(a: Creature, h: Dictionary) -> void:
	var m := a.memory
	m.leap_until = a.age+0.45
	a.kick(Vector3.UP*a.total_mass()*2.5)
	var lid := sealed_near(a,h.at)
	if lid == null:
		return
	# The lid rings and holds. Its own weight comes back at it.
	m.daze_at = a.age+float(Ground.cfg("ink_whale").thrown_s)
	Life.of(a).now("dazed",float(Ground.cfg("ink_whale").thrown_s)+float(Ground.cfg("ink_whale").dazed_s))
	a.director.flash(lid.global_position+Vector3.UP*0.3,GOLD,1.5)
	for ev in ["world.column_crash","world.column_groan"]:
		if SoundDirector.current != null:
			SoundDirector.current.play(ev,lid.global_position)
	a.director.cry(a,"hurt","hit")


static func dazed(a: Creature) -> bool:
	return a.age < float(a.memory.dazed_until)


static func _attack(id: String) -> Dictionary:
	return _cfg.attacks[MOVES[id]]


static func _warn(a: Creature, id: String) -> void:
	var m := a.memory
	var move := _attack(id)
	m.move = id
	m.wind = float(move.telegraph_s)
	m.target = a.director.player()
	if id == "rain":
		# The warning commits the fall. Aim tracking for other attacks
		# cannot follow the wizard or undo a gust while drops are falling.
		m.rain_from = (m.target as Vector3).slide(Vector3.UP)
		m.rain_at = m.rain_from
		m.wind_delta = Vector3.ZERO
	if id == "flop":
		m.flop_dir = (m.target-m.current.global_position-m.breach_offset).slide(Vector3.UP).normalized()
		m.flop_from = a.age+0.60
		m.up_until = m.flop_from+float(move.ballistics.flight_s)+float(move.recover_s)
	a.director.warn(a,m.wind)


static func _lane(a: Creature) -> bool:
	var challenge = a.director.challenge
	return challenge != null and challenge.phase in ["tell","fire"]


static func _counter(a: Creature) -> void:
	var m := a.memory
	var enraged: bool = m.pools.size() == 1 and a.age-m.corner_at >= float(_cfg.boss.enrage_s)
	if not m.retort and not enraged:
		return
	m.retort = false
	m.counter = null
	for school in ["earth","ice","necromancy","life"]:
		for area: Area3D in m.all_pools:
			var lid: Dictionary = m.mouths[area]
			if lid.seal != school or lid.fixed:
				continue
			var id := "plug" if school=="earth" else "ram"
			if not enraged and a.age < float(m.ready.get(id,0.0)):
				continue
			m.counter = area
			if enraged:
				lid.rams = int(_cfg.mechanic.rams_to_break)-1
				m.corner_at = a.age
			_warn(a,id)
			return


static func _choose(a: Creature) -> void:
	var m := a.memory
	var p: Vector3 = a.director.player()
	var gap: float = (p-m.current.global_position).slide(Vector3.UP).length()
	var order := []
	if gap < 3.0:
		order.append("undertow")
	if m.pools.size() == 1 or m.exhausted:
		var flop_gap: float = (p-m.current.global_position-m.breach_offset).slide(Vector3.UP).length()
		if flop_gap <= 7.0 and flop_gap >= 2.0:
			order.append("flop")
		if m.hard and m.hits == 1 and a.director.active.size()==1:
			order.append("brood")
		if m.turn%2 == 0 and gap<=12.0:
			order.append("rain")
	if gap <= 14.0:
		order.append("spout")
	for id: String in order:
		if float(m.ready.get(id,0.0)) <= a.age and (id != "spout" or a.age >= m.dim_until):
			_warn(a,id)
			return


static func _dive(a: Creature, mouth: Area3D) -> void:
	var m := a.memory
	m.sand = {}
	_layer(a,false)
	m.move = ""
	a.telegraph = 0.0
	m.mode = "dive"
	m.breach_offset = Vector3.ZERO
	m.since = a.age
	m.from = a.pos()
	m.to = _point(mouth,BELOW)
	m.current = m.pools[(m.pools.find(mouth)+1)%m.pools.size()]
	m.flop_from = 0.0
	m.grounded = false
	if not _lane(a):
		_counter(a)


static func _rise(a: Creature) -> void:
	var m := a.memory
	m.mode = "surface"
	# Lock once for the entire warning and rise. A hit on the emerging
	# head may increment hits early, but can never move this destination.
	m.breach_offset = _bank(a)
	m.since = a.age
	m.rise_at = a.age+float(_cfg.mechanic.breach_tell_s)*_slow(m)
	m.scored = false
	m.held = false
	m.retort = false
	m.from = a.pos()
	m.move = "rim"
	m.wind = m.rise_at-a.age
	a.director.cue(a,"windup")


static func _breach(a: Creature) -> void:
	var m := a.memory
	m.mode = "breach"
	m.move = ""
	m.turn += 1
	m.since = a.age
	m.up_until = a.age+float(_cfg.boss.exposed_s)
	m.next_rise = a.age+float(_cfg.boss.cornered_interval_s)
	_layer(a,true)
	_blast(a,m.current.global_position,"rim")
	if m.daze_at > 0.0:
		var row: Dictionary = Ground.cfg("ink_whale")
		m.daze_at = -1.0
		m.dazed_until = a.age+float(row.dazed_s)
		m.up_until = m.dazed_until
		m.next_rise = float(m.dazed_until)+float(_cfg.boss.cornered_interval_s)
		a.next_attack = a.age+float(a.cfg.interval)
		Life.of(a).hang(float(row.dazed_s),0.42)
		a.director.cue(a,"weakness")
		a.director.flash(m.current.global_position,GOLD,1.0)
		return
	_choose(a)
	if m.move == "spout":
		m.up_until = a.age+float(_cfg.motion.spyhop_s)
	if not m.sand.is_empty():
		# One scored mark as usual. Double the exposed interval only:
		# neither the flop's flight nor a separate grip is stretched.
		var open := float(_attack("flop").recover_s) if m.move=="flop" else float(m.up_until)-a.age
		m.up_until += open*(_slow(m)-1.0)
	if m.held:
		m.up_until += float(_cfg.schools.telekinesis.hold_s)
	if m.exhausted:
		m.up_until = INF
	a.next_attack = a.age+float(a.cfg.interval)
	a.director.flash(m.current.global_position,GOLD,0.7)


# Track a continuous path by impulses on the physical assembly. Its actual
# position drives the wake. This never moves the actor by setting its pose
# except at spawn. A wall, hit or stagger can delay arrival.
static func _drive(a: Creature, goal: Vector3, max_speed: float, dt: float) -> void:
	if dt <= 0.0:
		return
	var want := ((goal-a.pos())*minf(32.0,1.0/dt)).limit_length(max_speed)
	var delta := (want-a.torso.linear_velocity).limit_length(dt*86.0)
	for part: VoxelPart in a.parts:
		if is_instance_valid(part) and not part.severed and part.alive_count>0:
			part.apply_central_impulse(delta*part.mass)


static func _emerged(a: Creature, dt: float) -> void:
	var m := a.memory
	if m.exhausted:
		if a.age >= a.next_attack and m.move == "" and not _lane(a):
			_choose(a)
			a.next_attack = a.age+float(a.cfg.interval)
	elif a.age >= m.up_until and a.telegraph <= 0.0:
		_dive(a,m.current)
		return
	var above := _crest(a)
	if m.flop_from > 0.0 and a.age > m.flop_from:
		var flight: Dictionary = _attack("flop").ballistics
		var t := clampf((a.age-float(m.flop_from))/float(flight.flight_s),0.0,1.0)
		var slide := clampf((a.age-float(m.flop_from)-float(flight.flight_s))/1.90,0.0,1.0)
		above += m.flop_dir*float(flight.centre_travel_m)*t*(1.0-slide)
		above.y += 4.9*pow(float(flight.flight_s),2.0)*t*(1.0-t)
	elif m.move=="spout":
		above.y += float(_cfg.motion.breach_lift_m)*(1.0-a.telegraph/float(m.wind))
	_drive(a,above,8.0,dt)


static func _swim(a: Creature, dt: float) -> void:
	var m := a.memory
	if Acts.swim(a,dt):
		return
	_hunt(a)
	var q := _point(m.current,BELOW)
	if m.hunting:
		q = Ground.of(a).find("whale_hunt").at
		q.y = BELOW
	if a.age < float(m.leap_until):
		q = Vector3(a.pos().x,BELOW+float(Ground.cfg("ink_whale").leap_m),a.pos().z)
	_drive(a,q,float(_cfg.motion.swim_mps),dt)
	if m.daze_at > 0.0:
		if a.age >= m.daze_at and a.pos().distance_to(_point(m.current,BELOW)) < 0.5:
			_rise(a)
		return
	if m.move!="" or _lane(a) or m.hunting or a.age < float(m.leap_until):
		return
	_counter(a)
	if m.move!="":
		return
	var wizard: Vector3 = a.director.player()
	if wizard.distance_to(WALL) <= 3.22 and a.age >= float(m.ready.get("tail",0.0)):
		_warn(a,"tail")
		return
	if a.age < m.wait_until or a.age < m.next_rise - float(_cfg.mechanic.breach_tell_s):
		return
	if a.pos().distance_to(q)<0.14:
		_rise(a)


static func tick(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	if not m.sand.is_empty():
		var stale: bool = m.mode in ["swim","dive"] and a.age-m.sand.at>float(_cfg.boss.cornered_interval_s)
		if stale or (m.exhausted and m.mode=="breach"):
			m.sand = {}
	for pool: Area3D in m.all_pools:
		var lid: Dictionary = m.mouths[pool]
		if lid.expires>0.0 and a.age>=lid.expires:
			_reopen(a,pool)
		if lid.heat>0.0 and a.age-lid.flame > float(d.projectiles._cfg.pulse_s)*1.45:
			lid.heat = 0.0
	if m.move!="" and m.move!="rim" and a.telegraph <= 0.0:
		m.move = "" # a stagger spoiled the windup
		m.counter = null
	if m.move in ["plug","spout"] and a.telegraph > float(_attack(m.move).aim.lock_s):
		m.target = d.player()
	_hazards(a,dt)
	Acts.step(a,dt)
	a.face(Acts.heading(a),dt)
	match m.mode:
		"dive":
			var t := clampf((a.age-float(m.since))/float(_cfg.motion.submerge_s),0.0,1.0)
			_drive(a,(m.from as Vector3).lerp(m.to,t),13.6,dt)
			if t >= 1.0 and a.pos().y < BELOW+0.21:
				m.mode = "swim"
				m.since = a.age
		"swim":
			_swim(a,dt)
		"surface":
			var remaining := float(m.rise_at)-a.age
			var t := clampf(1.0-remaining/(float(_cfg.motion.surface_s)*_slow(m)),0.0,1.0)
			var goal := _crest(a)
			_drive(a,(m.from as Vector3).lerp(goal,t),13.6,dt)
			if remaining <= 0.0 and a.pos().y > a.extent.y*0.5:
				_breach(a)
		"leap":
			Acts.leap(a,dt)
		"breach":
			_emerged(a,dt)
	if not d.yard.headless and a.age >= m.next_draw:
		Art.draw(a,aim(a))


## A single paid Air Burst can carry the marked shower downwind.
## Cast direction and reach are those of the real cone at the wand tip.
## This is a release response, never a second damage contact.
static func fan(a: Creature, ev: CastEvent) -> void:
	var m := a.memory
	var d = a.director
	var warning: bool = m.move=="rain" and a.telegraph>0.0
	if (not warning and a.age>=m.rain_until) or not m.wind_delta.is_zero_approx() \
			or ev==null or ev!=d.last_cast or ev.caster!=d.wizard or ev.spec==null:
		return
	var s := ev.spec
	if s.form!="burst" or s.subject!="air" or s.payload!="" or s.copies!=1 or ev.results.size()>1 \
			or s.backfire or s.quality!=RecognitionResult.Quality.CLEAN or not is_finite(s.radius_m) or s.radius_m<=0.0 \
			or (ev.mana_before<=ev.mana_after and ev.blood_debt<=0.0):
		return
	var tip := ev.tip
	if not tip.is_finite() or tip.y<0.10 or tip.y>4.0 or not ev.aim_dir.is_finite():
		return
	# At wand height the shower is a disc. Project the closest ray in
	# the cone onto it, accounting for how far the player aimed up/down.
	var horizontal := ev.aim_dir.normalized().slide(Vector3.UP)
	var threshold := cos(deg_to_rad(float(d.projectiles._cfg.cone_degrees)))
	if horizontal.length()<threshold:
		return
	var axis := horizontal.normalized()
	var half_angle := acos(clampf(threshold/horizontal.length(),0.0,1.0))
	var center: Vector3 = m.rain_at+Vector3.UP*tip.y
	var delta := center-tip
	var turn := 0.0 if delta.is_zero_approx() else axis.signed_angle_to(delta.normalized(),Vector3.UP)
	var ray := axis.rotated(Vector3.UP,clampf(turn,-half_angle,half_angle))
	var contact := tip+ray*clampf(delta.dot(ray),0.0,s.radius_m)
	if contact.distance_to(center)>Art.RAIN_RADIUS or not d.projectiles._ray(tip,contact).is_empty() \
			or not d.projectiles._ray(contact,center).is_empty():
		return
	# Clip the leading edge against real cover, keeping the footprint
	# on this side of a wall. A blocked gust spends no further opportunity.
	var travel := WIND_M
	var wall: Dictionary = d.projectiles._ray(center,center+axis*(travel+Art.RAIN_RADIUS))
	if not wall.is_empty():
		travel = center.distance_to(wall.position)-Art.RAIN_RADIUS
	if travel>0.0:
		m.wind_delta = axis*minf(WIND_M,travel)
		m.wind_at = a.age


## Use the same status identity in the coach and at release. A spout
## can replace a rain stain before the old timer expires.
static func can_wash(a: Creature) -> bool:
	var m := a.memory
	var d = a.director
	return a.age<m.stain_until and d.has_effect("ink") and is_same(m.rain_ink,d._effects.get("ink"))


## A clean Water release rinses the wand for the rest of this shower.
## A cast made before the first drop cannot ward off the next shower.
static func wash(a: Creature) -> void:
	if not can_wash(a):
		return
	var m := a.memory
	var d = a.director
	m.stain_until = 0.0
	m.rain_ink = null
	m.washed_until = m.rain_until
	d.disrupt("ink",0.0)
	d.flash(d.hand(),LIDS.ice,0.31)


static func _hazards(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	var p: Vector3 = d.player()
	if (m.move=="rain" or a.age<m.rain_until) and not m.wind_delta.is_zero_approx():
		m.rain_at = m.rain_from+m.wind_delta*smoothstep(0.0,WIND_S,a.age-float(m.wind_at))
	if a.age<m.rain_until and a.age>=m.washed_until and not d.warded() and (p-m.rain_at).slide(Vector3.UP).length()<Art.RAIN_RADIUS:
		if d.projectiles._ray(p,p+Vector3.UP*3.5).is_empty():
			var duration := 5.0 if m.hard else 2.0
			m.stain_until = a.age+duration
			d.disrupt("ink",duration,0.10)
			m.rain_ink = d._effects.get("ink")
	if a.age>=m.pull_until or p.y>1.7:
		return
	var toward: Vector3 = (m.flow_at-p).slide(Vector3.UP)
	if toward.length()>3.0 or not d.projectiles._ray(p,p+toward).is_empty():
		return
	var data := _attack("undertow")
	if toward.length()<float(m.radius)*0.72:
		d.disrupt("root",float(data.rooted_s))
		m.wait_until = a.age+float(data.rooted_s)+float(_cfg.ai.hold_rule.grace_s)
		m.pull_until = 0.0
		return
	for part: VoxelPart in d.wizard.f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			part.apply_central_impulse(toward.normalized()*dt*float(data.pull_mps2)*part.mass)


static func _blast(a: Creature, at: Vector3, id: String) -> void:
	var d = a.director
	var p: Vector3 = d.player()
	var data := _attack(id)
	var flat := (p-at).slide(Vector3.UP)
	var radius := float(data.range_m[1])
	if id == "flop":
		var line: Vector3 = a.memory.flop_dir
		flat -= line*clampf(flat.dot(line),0.5,6.5)
		radius = 1.0
	if flat.length()>radius or (p.y>1.85 and id!="tail"):
		return
	if id == "tail" and (flat.z>0.0 or flat.normalized().dot(Vector3.FORWARD)<0.5):
		return
	if not d.projectiles._ray(p-flat,p).is_empty():
		return
	var power := float(data.push.J_Ns)/float(CreatureDirector._balance.enemy_impulse)
	if d.warded():
		power *= 0.5
	d.strike_at(at,"earth" if id=="ram" else "water",power)


static func fire(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var move: String = m.move
	if move == "" or move == "rim":
		return
	var data := _attack(move)
	m.move = ""
	m.ready[move] = a.age+float(data.cooldown_s)
	match move:
		"spout":
			if a.age >= m.dim_until:
				var strength := float(data.power)*(0.8 if a.age<m.dilute_until else 1.0)
				d.shoot_from(a,a.pos()+Vector3.UP*1.88,"water",m.target,strength)
		"ram","plug":
			var pool: Area3D = m.counter
			m.counter = null
			if not is_instance_valid(pool):
				return
			var lid: Dictionary = m.mouths[pool]
			if move=="plug" and lid.seal=="earth" and not lid.fixed:
				_reopen(a,pool)
				_plug(a,pool,m.target)
			elif move=="ram" and lid.seal in ["ice","life","necromancy"]:
				lid.rams += 1
				d.flash(pool.global_position,LIDS[lid.seal],0.57)
				_blast(a,pool.global_position,"ram")
				if lid.seal!="ice" or lid.rams>=int(_cfg.mechanic.rams_to_break):
					_reopen(a,pool)
		"rain":
			m.rain_until = a.age+float(data.active_s)
		"undertow":
			m.flow_at = m.current.global_position
			m.pull_until = a.age+float(data.active_s)
		"tail":
			_blast(a,WALL,"tail")
		"flop":
			m.grounded = true
			_blast(a,m.current.global_position+m.breach_offset,"flop")
			d.flash(a.pos()-Vector3.UP*3.4,GOLD,1.6)
		"brood":
			for sign_x: float in [-1.0,1.0]:
				if d.active.size()<mini(4,Tuning.i("creature.cap_arena")):
					var spot: Vector3 = m.current.global_position+Vector3(-1.8,0.1,sign_x*1.53)
					var droplet: Creature = d.spawn("ink_drops",spot)
					if droplet:
						droplet.memory.brood = true


static func _plug(a: Creature, pool: Area3D, target: Vector3) -> void:
	var d = a.director
	var source := pool.global_position+Vector3.UP*0.76
	var spec := SpellSpec.new()
	var data: Dictionary = _attack("plug").contact
	spec.subject = "earth"
	spec.form = "bolt"
	spec.mass_kg = float(data.mass_kg)
	spec.speed_mps = float(data.speed_mps)
	spec.power = 1.0
	spec.radius_m = 0.22
	spec.damage_kind = "blunt"
	var flight := source.distance_to(target)/spec.speed_mps
	var g := 3.0
	var velocity := source.direction_to(target)*spec.speed_mps+Vector3.UP*flight*g*0.5
	d.projectiles._shot(source,velocity,spec.radius_m,"earth",1.0,spec,d.projectiles._parts(a),g,true)
