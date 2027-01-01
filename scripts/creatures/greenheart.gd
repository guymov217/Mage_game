extends RefCounted
## Chapter two only. Arena roots are spell targets, never movement blockers.
## The jar shares its visibility with CreatureTrace so a bare heart is shootable.
const TABLE := "res://data/creatures/bestiary/pot_heart.json"
const Pod := preload("res://scripts/creatures/pot_seed.gd")
const Spark := preload("res://scripts/creatures/pot_spark.gd")
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Acts := preload("res://scripts/creatures/heart_acts.gd")
const JAR_YAW := 1.36 # the jar hangs this far to the side of its face (the model)
const ROOTS := 6 # body.arena_roots_x6
const SEGMENTS := 3 # body.arena_roots_x6
const DEAD := 0.45     # how much of its height a torn root keeps
const LIFT := 1.2 # attacks.root_stab.read
const PATCH := 0.8 # attacks.root_stab.area
const UPDRAFT := 1.5 # mechanic.updraft
const PLUME_REACH := 2.4 # mechanic.updraft column
const SOUND_RANGE := 6.0 # mechanic.glass_break
const BASE_HEIGHT := 0.19
const BARK := Color("723b2b")
const SAP := Color("fcbc32")
const LEAF := Color("b0f000")
const GLASS := Color("9ce7e7")
const HEART := Color("e0306a")
static var _data := {}


static func _read(row: Dictionary) -> Dictionary:
	var out := {}
	for key in row:
		var item: Variant = row[key]
		if item is Dictionary:
			out[key] = item.value if item.has("value") else _read(item)
	return out


static func enter(a: Creature) -> void:
	if _data.is_empty():
		_data = _read(JSON.parse_string(FileAccess.get_file_as_string(TABLE)))
	var m := a.memory
	# The campaign uses the normal two-hit puzzle with the trials move set.
	m.merge({"anchors": [], "lifted": -1, "thirst_until": 0.0, "thirst_from": 0.0, "regrow_until": 0.0,
		"heart_hits": 0, "heart_goal": int(_data.boss.heart_hits[3 if a.director.difficulty == "hard" else 2]), "frost_until": 0.0,
		"bare_from": 0.0, "lit": "roots", "drag_until": 0.0, "snare": false, "runners": [],
		"crown": Vector3(a.home.x, 0, a.home.z), "reel_until": 0.0,
		"phase_move": "", "wave_end": 0.0, "wave_limit": 0.0})
	m.merge({"guard":"", "guard_at":INF, "facing":a.torso.global_rotation.y, "spent":[]})
	Beats.start(a)
	for i in ROOTS:
		_anchor(a, i)


static func _piece(parent: Node3D, p: Vector3, size: Vector3, tint: Color, glow := 0.0) -> MeshInstance3D:
	var block := BoxMesh.new()
	block.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = tint
		paint.emission_energy_multiplier = glow
	block.material = paint
	var mesh := MeshInstance3D.new()
	mesh.mesh = block
	parent.add_child(mesh)
	mesh.position = p
	return mesh


static func _glow(mesh: MeshInstance3D) -> StandardMaterial3D:
	return mesh.mesh.surface_get_material(0)


static func _anchor(a: Creature, i: int) -> void:
	var m := a.memory
	var span := float(_data.attacks.root_stab.range_m[1])
	var angle := -PI / 2.0 + TAU * i / ROOTS
	var axis := Vector3(sin(angle), 0, cos(angle))
	var root := Area3D.new()
	root.name = "Taproot%d" % i
	root.collision_layer = SpellLayers.LAYER_SPELL
	root.collision_mask = 0
	root.monitoring = false
	root.set_meta("root_owner", a)
	root.set_meta("slot", i)
	a.add_child(root)
	root.top_level = true
	root.global_position = m.crown + axis * span + Vector3.UP * BASE_HEIGHT
	root.rotation.y = angle
	m.anchors.append(root)
	# Three linked segments with the outer one pivoting out of its socket.
	var length := span / SEGMENTS
	var shapes := []
	var veins := []   # [paint, how bright, how far along from the tip]: Acts.light
	for j in SEGMENTS:
		var shaft := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size = Vector3(0.56, 0.48, length)
		shaft.shape = block
		root.add_child(shaft)
		shaft.position.z = -(j + 0.5) * length
		shapes.append(shaft)
		if not a.director.yard.headless:
			var width := 0.33 + j * 0.07
			_piece(shaft, Vector3.ZERO, Vector3(width, width, length), BARK)
			for k in 4:
				var side := 1.0 if (k + i) % 2 == 0 else -1.0
				var spot := Vector3(side * 0.09, width * 0.44, length * (k - 1.5) * 0.25)
				_piece(shaft, spot, Vector3(width * 0.78,0.12,0.32), Color("8a5236")).rotation.y = side * 0.24
				veins.append([_glow(_piece(shaft, spot + Vector3(0,0.065,0), Vector3(0.06,0.04,0.26), SAP, 0.8)),1.6,j * length + length * (0.5 - (k - 1.5) * 0.25)])
	var tip := Node3D.new()
	shapes[0].add_child(tip)
	tip.position.z = length * 0.5
	var shoots := Node3D.new()
	root.add_child(shoots)
	shoots.visible = false
	if not a.director.yard.headless:
		_piece(tip, Vector3(0,0.03,-0.08), Vector3(0.49,0.38,0.42), Color("285741"))
		for j in 5:
			var turn := TAU * j / 5.0
			var out := Vector3(cos(turn),0,sin(turn))
			var blade := _piece(tip, out * 0.14 + Vector3(0,0.29,-0.1), Vector3(0.13,0.32,0.13), LEAF, 0.55)
			blade.rotation = Vector3(out.z * 0.8,0,-out.x * 0.8)
			veins.append([_glow(blade),1.1,0.0])
			_piece(shoots, out * 0.44, Vector3(0.12,0.45,0.12), LEAF, 1.8)
			_piece(shoots, out * 0.44 + Vector3.UP * 0.32, Vector3.ONE * 0.1, SAP, 1.6)
	root.set_meta("veins", veins)
	root.set_meta("shoots", shoots)
	root.set_meta("shaft", shapes[0])


static func cleanup(a: Creature) -> void:
	if a.memory.has("ground") and is_instance_valid(a.memory.ground):
		a.memory.ground.cancel()
	_clear_tell(a)
	if is_instance_valid(a.memory.get("spark_art")):
		a.memory.spark_art.queue_free()
	if is_instance_valid(a.memory.get("pod")):
		a.memory.pod._retire()
	for root in a.memory.anchors:
		root.collision_layer = 0
		root.queue_free()
	Acts.cleanup(a)
	_end_snare(a)


static func _nearest(a: Creature, at: Vector3) -> int:
	var best := INF
	var slot := -1
	for root: Area3D in a.memory.anchors:
		var closest := Geometry3D.get_closest_point_to_segment(at, a.memory.crown, root.global_position)
		var distance := closest.distance_squared_to(at)
		if distance < best:
			best = distance
			slot = root.get_meta("slot")
	return slot


static func updraft(actors: Array, spell: SpellSpec, at: Vector3) -> void:
	for a: Creature in actors:
		if not a.alive or not a.memory.has("anchors"):
			continue
		var root: Area3D = a.memory.anchors[_nearest(a, at)]
		if Geometry3D.get_closest_point_to_segment(at, a.memory.crown, root.global_position).distance_to(at) <= UPDRAFT:
			root_hit(root, spell, at)


static func root_hit(root: Area3D, spell: SpellSpec, at: Vector3, serial := 0) -> void:
	var a: Creature = root.get_meta("root_owner")
	if not is_instance_valid(a) or not a.alive or not a.memory.anchors.has(root):
		return
	_sap_hit(a,spell,serial,at)   # (water and lightning run on through the whole root besides)
	Acts.root_blow(a,int(root.get_meta("slot")),spell,serial)


## Its next step, for whoever tells the player anything (boss_clue.gd).
static func next(a: Creature) -> Dictionary:
	return Acts.next(a) if a.alive else {}


static func story(a: Creature) -> bool:
	var d = a.director
	return a.alive and not d.finished and d.activity=="" and not d.challenge \
		and d.get_meta("story_beat",-1)==Pod.STORY and a.memory.has("anchors")


static func shocked(a: Creature) -> bool:
	return a.age<float(a.memory.get("spark_until",0.0))


# Chapter two, pot_heart §5. Only the wand's physical contact with an
# arena root or the root voxels counts. Never consult the latest cast,
# which can already be a different spell when this one lands.
static func _sap_hit(a: Creature, s: SpellSpec, serial: int, at: Vector3) -> bool:
	if serial<=0 or s==null or s.subject not in ["lightning","water"] or s.form!="bolt" \
			or s.payload!="" or s.copies!=1 or s.backfire or s.quality!=RecognitionResult.Quality.CLEAN \
			or s.polarity!=RecognitionResult.Polarity.NORMAL or not story(a):
		return false
	var d = a.director
	var ev: CastEvent = d.projectiles.event_for(serial)
	if ev==null or ev.spec!=s or ev.caster!=d.wizard or ev.slot!=0 or ev.stroke==null \
			or ev.result==null or ev.result.glyphs.size()!=1 or ev.result.echo or ev.fired_at<0.0 \
			or ev.mana_before<=ev.mana_after or not d.caster.events.has(ev):
		return false
	var m := a.memory
	if serial==m.get("sap_serial",0):
		return false
	m.sap_serial = serial
	if s.subject=="water":
		# The long taproots are Area3Ds, outside the voxel matter table.
		# Use CreatureReact's shared wet timer for the bestiary's six seconds.
		m.wet = a.age+6.0
		d.flash(at,GLASS,0.38)
		return true
	if a.age<float(m.get("spark_ready",0.0)):
		return false
	var wet := a.age<float(m.get("wet",0.0))
	if not wet and is_instance_valid(Matter.current):
		wet = float(Matter.current.read(a.body_for("roots")).get("wet",0.0))>=0.15
	var span := float(_data.schools.lightning.stun_s)
	m.spark_at = a.age
	m.spark_until = a.age+span*(2.0 if wet else 1.0)
	m.spark_ready = m.spark_until+span
	# Cancel only a winding snare or its own live pull. A volley, seed,
	# heave, jar timer or other source of hand tremor stays untouched.
	if m.snare and a.telegraph>0.0:
		a.telegraph = 0.0
		m.turn += 1
		a.next_attack = maxf(a.next_attack,a.age+float(a.cfg.interval)*0.5)
	if m.snare or m.drag_until>0.0:
		if m.has("tug_effect") and is_same(m.tug_effect,d._effects.get("tremor")):
			d.disrupt("tremor",0.0)
		_end_snare(a)
	d.flash(at,Spark.FLASH,0.42)
	d.cue(a,"weakness")
	if not d.yard.headless:
		if not is_instance_valid(m.get("spark_art")):
			m.spark_art = Spark.new()
			a.add_child(m.spark_art)
		m.spark_art.place(a)
	return true


static func _lift(a: Creature, slot: int) -> void:
	var m := a.memory
	if m.stage != 0:
		return
	if slot in m.spent:
		return   # (a root that has been torn out once is dead wood)
	if Acts.drinks(a,slot):
		# It has another one in the water: this one dies where it lies, and it drinks on.
		_set_lift(m.anchors[slot],0.0)
		_wither(a,slot)
		a.director.flash(m.anchors[slot].global_position,LEAF,0.65)
		a.director.cue(a,"hit")
		_sound(a,"world.column_crack")
		Life.of(a).lash(m.anchors[slot].global_position-a.pos(),0.8)
		return
	m.stage = 1
	m.turns = 0
	m.lifted = slot
	Acts.sunk(a)
	# (the first time it only hangs there, thirsty, and holds still: it turns its heart away from the second on)
	m.guard_at = a.age + float(Ground.cfg("pot_heart").guard.first_s) if int(m.heart_hits) >= int(Ground.cfg("pot_heart").guard.from_hit) else INF
	m.beat_at = maxf(float(m.beat_at), a.age + float(Ground.cfg("pot_heart").open_rest_s))
	m.thirst_until = a.age + Acts.thirst(a,float(_data.mechanic.thirst_s)) + Acts.drier(a)
	m.thirst_from = a.age
	m.owed = float(Ground.cfg("pot_heart").guard.owed_s)
	a.director.flash(m.anchors[slot].global_position, LEAF, 0.65)
	Life.of(a).hang(m.thirst_until-a.age)
	if Acts.thin(a):
		# Its glass has been broken before and only sap held the new skin: thirsty, it falls to pieces by itself.
		_bare(a, a.part_target("glass_pot"))


## The jar bursts, and the heart hangs free until its glass has grown again.
static func _bare(a: Creature, at: Vector3) -> void:
	var m := a.memory
	m.stage = 2
	m.frost_until = 0.0
	m.bare_from = a.age
	m.regrow_until = m.thirst_until + float(_data.mechanic.glass_regrow_s)
	_glass(a).visible = false
	Acts.bared(a)
	a.director.flash(at, GLASS, 0.95)


static func _glass(a: Creature) -> MeshInstance3D:
	return a.visual._parts[a.visual._names.find("glass_pot")]


static func hit(a: Creature, school: String, form: String, at: Vector3, payload: String) -> void:
	var m := a.memory
	var d = a.director
	var types := [school, payload]
	var part := a.last_part
	if part == "roots":
		var ev: CastEvent = d.projectiles.event_for(a.last_spell_id) if a.last_spell_id > 0 else null
		if ev != null and ev.spec != null and ev.spec.subject == school:
			_sap_hit(a,ev.spec,a.last_spell_id,at)
		var spec := SpellSpec.new()
		spec.subject = school
		spec.payload = payload
		spec.form = form
		# The knuckles of its roots heave while a spell flies and may catch it on the way: it still pulls at the root it was sent at.
		var meant := int(d.clue.sent.get(a.last_spell_id,-1)) if is_instance_valid(d.clue) else -1
		Acts.root_blow(a,meant if meant >= 0 and not meant in m.spent else _nearest(a,at),spec,a.last_spell_id)
		return
	if m.stage == 2:
		if part != "heart" or Acts.shields(a,school,payload,at):
			return
		m.heart_hits += 1
		m.torn = 0
		Acts.struck(a)
		d.flash(at, HEART, 0.8)
		if m.heart_hits < m.heart_goal:
			preload("res://scripts/creatures/boss_death.gd").spray(a,at,5.0,60)
		if m.heart_hits >= m.heart_goal:
			d.defeat(a)
			return
		_reel(a)
		# The teaching fight repeats the sequence after a successful hit.
		# The jar seals over the heart at once and refills from the rim.
		if m.lifted >= 0:
			var root: Area3D = m.anchors[m.lifted]
			_set_lift(root, 0.0)
			root.get_meta("shoots").visible = false
			_wither(a, m.lifted)
		m.lifted = -1
		m.thirst_until = 0.0
		m.stage = 0
		m.regrow_until = a.age + float(_data.mechanic.glass_regrow_s)
		_glass(a).visible = true
		d.cue(a, "weakness")
		if d.activity=="" and d.get_meta("story_beat",-1)==Pod.STORY:
			# One growth response on the first success, independent of
			# creature stagger and of the ordinary seed/snare rotation.
			var gap := _floor_point(m.crown).distance_to(_floor_point(d.player()))
			var reach: Array = _data.attacks.seed_lob.range_m
			if gap>=float(reach[0]) and gap<=float(reach[1]):
				if is_instance_valid(m.get("sprout")):
					m.marks.erase(m.sprout)
					m.sprout.queue_free()
					m.erase("sprout")
				m.pod = Pod.new()
				m.pod.toss(a,_data.attacks.seed_lob)
		return
	if part not in ["glass_pot","heart"]:
		return
	var breaks: bool = ("earth" in types and form == "bolt") or ("sound" in types and d.hand().distance_to(at) <= SOUND_RANGE) or a.age < m.frost_until or Acts.thin(a)
	if m.stage == 1 and a.age < m.thirst_until and breaks:
		_bare(a, at)
		if is_finite(float(m.guard_at)):
			m.guard_at = maxf(a.age + float(Ground.cfg("pot_heart").guard.bare_s), float(m.guard_at) if m.guard == "turn" else 0.0)
	elif "ice" in types and m.stage == 1:
		m.frost_until = a.age + float(_data.schools.ice.freeze_s)
		d.flash(at, GLASS, 0.5)
	elif m.stage == 1:
		Acts.cracked(a)
		d.flash(at, GLASS, 0.5)
	# (while it drinks the glass is shut: BossClue answers the blow)


static func _floor_point(point: Vector3) -> Vector3:
	return Vector3(point.x, BASE_HEIGHT, point.z)


static func _set_lift(root: Area3D, raised: float) -> void:
	var shaft: CollisionShape3D = root.get_meta("shaft")
	var length := (shaft.shape as BoxShape3D).size.z
	shaft.rotation.x = -asin(raised / length)
	shaft.position = Vector3(0, raised * 0.5 - float(root.get_meta("sunk",0.0)), -length + cos(shaft.rotation.x) * length * 0.5)


static func _wither(a: Creature, slot: int) -> void:
	var m := a.memory
	if slot in m.spent:
		return
	m.spent.append(slot)
	var root: Area3D = m.anchors[slot]
	var shaft: CollisionShape3D = root.get_meta("shaft")
	for part in root.find_children("*","MeshInstance3D",true,false):
		var paint := (part as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
		paint.emission_enabled = false
		paint.albedo_color = Color("5b5450").darkened(0.25)
	# Dead wood shrinks into the floor, all of it and its solid body with it: it no longer stops a spell for the root behind it.
	var full: Vector3 = (shaft.shape as BoxShape3D).size
	var left := BoxShape3D.new()
	left.size = Vector3(full.x*0.75,full.y*DEAD,full.z)
	root.set_meta("sunk",full.y*(1.0-DEAD)*0.5)
	for part in root.get_children():
		if part is CollisionShape3D:
			part.shape = left
			part.position.y -= full.y*(1.0-DEAD)*0.5
			if part.get_child_count() > 0 and part.get_child(0) is MeshInstance3D:
				(part.get_child(0) as Node3D).scale = Vector3(1.0,DEAD,1.0)


## Which way its face must look for the jar to hang behind the trunk, seen from `eye`.
static func _hiding_yaw(a: Creature, eye: Vector3) -> float:
	var away := _floor_point(a.memory.crown)-_floor_point(eye)
	# Behind the trunk and a little to one side: the shorter way round is the way he went.
	var yaw := atan2(away.x,away.z)-JAR_YAW
	var off := PI-float(Ground.cfg("pot_heart").guard.hide_rad)
	return yaw+off*(1.0 if angle_difference(yaw,a.memory.facing) > 0.0 else -1.0)


## It looks at him while all its roots drink. Once a root is torn it turns its heart behind its trunk, away from where he
## stands, and holds it there for a while: he has to go round it. It turns again only when that while is over.
static func turn(a: Creature, dt: float) -> void:
	var m := a.memory
	var g: Dictionary = Ground.cfg("pot_heart").guard
	var life = Life.of(a)
	m.facing = a.torso.global_rotation.y
	if m.stage == 0 or a.age < float(m.reel_until):
		m.guard = ""
		var to: Vector3 = a.director.player()-a.pos()
		var left := angle_difference(m.facing,atan2(to.x,to.z))
		_spin_to(a,m.facing+clampf(left,-float(g.face_rps)*dt,float(g.face_rps)*dt),dt)
		return
	match String(m.guard):
		"":
			_spin_to(a,m.facing,dt)
			# It turns again only after he has come round and had a fair look at its heart.
			if int(m.get("turns",0)) > 0 and is_finite(float(m.guard_at)) and Acts.on(a) and not Acts.open_line(a,a.part_target("heart")):
				m.guard_at = maxf(float(m.guard_at),a.age+float(g.chance_s))
			if a.age >= float(m.guard_at) and is_finite(a.next_attack):
				m.guard = "tell"
				m.guard_from = a.age
				life.now("turning",float(g.tell_s)+float(g.turn_s))
				a.director.cue(a,"windup")
				_sound(a,"world.column_groan")
				var goal := _hiding_yaw(a,a.director.player())
				m.guard_sign = signf(angle_difference(m.facing,goal))
		"tell":
			# The trunk winds up the other way first, creaking.
			life.push.y = 0.0
			life.lean.y = lerpf(life.lean.y,-float(m.guard_sign)*float(g.coil_rad),1.0-exp(-dt*9.0))
			_spin_to(a,m.facing,dt)
			if a.age-float(m.guard_from) >= float(g.tell_s):
				m.guard = "turn"
				m.turns = int(m.get("turns",0))+1
				m.guard_from = a.age
				m.guard_yaw = m.facing
				if m.lifted >= 0:
					# The weight comes off the root while it turns, but it must settle
					# by the time the glass regrows and another root can be lifted.
					m.thirst_until += float(g.longer_s)
					if m.stage == 2:
						m.thirst_until = minf(m.thirst_until,m.regrow_until)
				m.guard_goal = m.facing+angle_difference(m.facing,_hiding_yaw(a,a.director.player()))
				_sound(a,"world.column_crack")
		"turn":
			var u := clampf((a.age-float(m.guard_from))/float(g.turn_s),0.0,1.0)
			var e := u*u*(3.0-2.0*u)
			_spin_to(a,lerpf(m.guard_yaw,m.guard_goal,e),dt)
			if u >= 1.0:
				m.guard = ""
				m.guard_at = a.age+float(g.hold_s)
				life.rate.y += float(m.guard_sign)*1.6


static func _spin_to(a: Creature, yaw: float, dt: float) -> void:
	a.face(a.pos()+Vector3(sin(yaw),0.0,cos(yaw)),dt)


static func _sound(a: Creature, ev: String) -> void:
	if SoundDirector.current != null:
		SoundDirector.current.play(ev,a.pos())


## The ground's part of the fight. Between the tree's own blows (seeds, snares, thorns) its roots strike where he stands;
## never while it holds him, and never two floors at once except round the turning arms, which leave a way of their own.
static func pressure(a: Creature) -> void:
	var m := a.memory
	if m.drag_until > a.age or m.snare or a.age < float(m.reel_until) or shocked(a) or m.guard in ["tell","turn"]:
		return
	var open: bool = m.stage > 0
	if open:
		Ground.of(a).end("root_arms")   # (the sweeping roots go slack with the one he tore out)
		if int(m.heart_hits) < int(Ground.cfg("pot_heart").guard.from_hit) and Acts.on(a):
			return   # (the first opening is his: nothing strikes while he looks for what has changed)
	var struck := Beats.press(a,int(m.heart_hits),open,Ground.cfg("pot_heart").open_skip if open and not Acts.crowned(a) else [],Vector3(m.crown.x,0.0,m.crown.z))
	if struck != "" and open and Acts.on(a) and not Acts.open_line(a,a.part_target("heart")):
		m.beat_at += float(Ground.gentle(a).walk_s)   # (he is running round it: he gets the steps between two blows)


static func tick(a: Creature, dt: float) -> void:
	_update_move(a)
	Acts.step(a)
	Acts.light(a)
	Acts.waits(a,dt)
	pressure(a)
	var m := a.memory
	var d = a.director
	if m.has("pod"):
		m.pod.tick()
	if m.lifted >= 0:
		var root: Area3D = m.anchors[m.lifted]
		var left := float(m.thirst_until) - a.age
		var warn := float(_data.attacks.root_stab.telegraph_s) * float(_data.ai.tiers.trials.telegraph_k)
		var shoots: Node3D = root.get_meta("shoots")
		var arc := minf(1.0, (a.age - float(m.thirst_from)) / float(_data.mechanic.updraft_s))
		var height := LIFT * (1.0 - pow(1.0 - arc, 3.0))
		# If the charge ends before impact, still give the full stab tell.
		var safe := float(m.get("spark_until",-1.0))>=float(m.thirst_until)
		if safe:
			shoots.visible = false
		elif left < warn:
			shoots.visible = true
			shoots.scale.y = clampf(1.0 - left / warn, 0.05, 1.0)
			height += 0.06 * sin(a.age * 48.0)
		if left <= 0.0:
			height = 0.0
			shoots.visible = false
			m.lifted = -1
			m.frost_until = 0.0
			if m.stage == 1:
				m.stage = 0
				Acts.outlasted(a)
			if not safe and _floor_point(d.player()).distance_to(root.global_position) < PATCH and CastBody.stance(d.wizard) != CastContext.AIRBORNE:
				var blow := float(_data.attacks.root_stab.damage.J) * float(_data.ai.tiers.trials.damage_k)
				var base := float(d._balance.enemy_impulse) * float(d._balance.hostile_mass_kg)
				d.strike_at(root.global_position, "earth", blow / base)
			d.flash(root.global_position, Spark.FLASH if safe else SAP, 0.44)
		_set_lift(root, height)
	if m.stage == 2 and a.age >= m.regrow_until:
		m.stage = 0
		m.regrow_until = 0.0
		_glass(a).visible = true
		Acts.regrown(a)
		d.flash(_glass(a).global_position, GLASS, 0.6)
	if m.snare:
		if a.telegraph <= 0.0:
			_end_snare(a)
			return
		if a.telegraph > float(_data.attacks.root_snare.aim.lock_s):
			m.target = d.player()
		_trail(a, _floor_point(m.target), 1.0 - a.telegraph / float(m.snare_wind))
	elif m.drag_until > 0.0:
		var limb: VoxelPart = m.ankle
		if a.age >= m.drag_until or d.warded() or not is_instance_valid(limb) or limb.severed or limb.hanging or CastBody.stance(d.wizard) == CastContext.AIRBORNE:
			_end_snare(a)
			return
		var foot := limb.global_position
		var base := _floor_point(m.crown)
		if not _obstruction(a, base, foot).is_empty():
			_end_snare(a)
			return
		var tug := base - foot
		tug.y = 0.0
		if tug.length() > float(a.cfg.radius):
			limb.apply_central_impulse(tug.normalized() * limb.mass * float(_data.attacks.root_snare.drag_mps2) * dt)
		_trail(a, foot, 1.0)


static func warn_snare(a: Creature) -> bool:
	var m := a.memory
	var move: Dictionary = _data.attacks.root_snare
	if shocked(a) or m.turn % 2 == 0 or _floor_point(m.crown).distance_to(_floor_point(m.target)) > float(move.range_m[1]):
		return false
	m.snare = true
	m.snare_wind = float(move.telegraph_s) * float(_data.ai.tiers.trials.telegraph_k)
	if not a.director.yard.headless:
		for i in 14:
			var runner := _piece(a, Vector3.ZERO, Vector3(0.12,0.12,1.0), BARK)
			_piece(runner, Vector3(0,0.1,0), Vector3(0.08,0.18,0.1), LEAF, 1.1).rotation.x = 0.73
			m.runners.append(runner)
	a.director.warn(a, m.snare_wind)
	return true


static func _trail(a: Creature, foot: Vector3, progress: float) -> void:
	var m := a.memory
	var start := _floor_point(m.crown)
	var end := start.lerp(foot, clampf(progress, 0, 1))
	var side := start.direction_to(foot).cross(Vector3.UP)
	var last := start
	for i in m.runners.size():
		var runner: MeshInstance3D = m.runners[i]
		var u := float(i + 1) / float(m.runners.size())
		var p := start.lerp(end,u) + side * sin(u * PI) * sin(i * 1.2 - a.age * TAU * 3.0) * 0.13
		var length := p.distance_to(last)
		runner.visible = length > 0.03
		if runner.visible:
			runner.global_position = last.lerp(p,0.5)
			runner.look_at(p, Vector3.RIGHT if absf(last.direction_to(p).y) > 0.98 else Vector3.UP)
			runner.scale.z = length + 0.02
		last = p


static func _end_snare(a: Creature) -> void:
	var m := a.memory
	m.snare = false
	m.drag_until = 0.0
	m.erase("ankle")
	m.erase("tug_effect")
	for run in m.runners:
		run.queue_free()
	m.runners.clear()


# The regular cone sweep tests the trunk centre, but an anchor can be
# six metres closer. Sample the short updraft at the real aimed ground
# contact too.
static func _ground_cast(a: Creature, ev: CastEvent) -> void:
	var d = a.director
	if ev == null or ev.spec == null or ev.aim_dir.y >= 0.0:
		return
	var floor_hit := _floor_point(ev.lock_point)
	var reach := maxf(ev.spec.radius_m, PLUME_REACH)
	if ev.tip.distance_to(floor_hit) > reach or ev.lock_point.y > PATCH:
		return
	var obstruction: Dictionary = d.projectiles._ray(ev.tip, floor_hit)
	if not obstruction.is_empty():
		return
	var slot := _nearest(a, floor_hit)
	var root: Area3D = a.memory.anchors[slot]
	var closest := Geometry3D.get_closest_point_to_segment(floor_hit, _floor_point(a.memory.crown), root.global_position)
	if closest.distance_to(floor_hit) <= UPDRAFT and d.projectiles._ray(floor_hit, closest).is_empty():
		var had: Array = d.clue.before()
		_lift(a, slot)
		d.clue.judge(had, floor_hit)


static func release(a: Creature, school: String, form: String, aim: Vector3) -> void:
	var m := a.memory
	if school == "air" and form == "burst" and m.stage == 0:
		_ground_cast(a, a.director.last_cast)
	if m.drag_until <= a.age:
		return
	var limb: VoxelPart = m.ankle
	if school == "levitation" or (form == "bolt" and is_instance_valid(limb) and aim.distance_to(limb.global_position) < PATCH):
		_end_snare(a)


static func fire_snare(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var move: Dictionary = _data.attacks.root_snare
	var leg: VoxelPart = preload("res://scripts/creatures/creature_ai.gd")._ankle(a)
	if not is_instance_valid(leg) or d.warded() or CastBody.stance(d.wizard) == CastContext.AIRBORNE or _floor_point(m.target).distance_to(_floor_point(leg.global_position)) > float(move.dodge_m) or not _obstruction(a, _floor_point(m.crown), leg.global_position).is_empty():
		_end_snare(a)
		return
	m.ankle = leg
	m.snare = false
	m.drag_until = a.age + float(move.drag_s)
	d.disrupt("tremor", move.drag_s, 0.02) # root_snare.draw
	if story(a):
		m.tug_effect = d._effects.get("tremor")
	d.flash(leg.global_position, LEAF, 0.26)


# The second heart cycle. Alternate pressure at range with a committed lane
# attack, returning to the old seed/snare cycle every third move. Never read
# the player's input or shorten a tell after the aim has committed.
const THORNS := 7 # attacks.thorn_volley.area
const CONE_DEG := 6.0 # attacks.thorn_volley.area
const THORN_MPS := 28.0 # attacks.thorn_volley.damage
const THORN_KG := 0.04 # attacks.thorn_volley.damage
const BARE_CADENCE := 0.8 # boss.phases.bare_heart.cadence
const ROWS := 15 # decorative pairs of root knuckles in the marked lane


static func _reel(a: Creature) -> void:
	var m := a.memory
	_end_snare(a)
	a.telegraph = 0.0
	m.reel_until = a.age + float(_data.knock.down_s) + float(_data.knock.getup_s)
	Life.of(a).now("reel", float(m.reel_until)-a.age)
	if is_finite(a.next_attack):
		a.next_attack = m.reel_until
	m.phase_turn = 0
	m.phase_cooldowns = {}


static func warn_attack(a: Creature) -> bool:
	var m := a.memory
	if Acts.on(a) and int(m.heart_hits) < int(Ground.cfg("pot_heart").guard.from_hit):
		a.next_attack = a.age+float(a.cfg.interval)   # (one kind of danger at first: the roots in the floor)
		return true
	if m.heart_hits == 0:
		return warn_snare(a)
	var beat := int(m.phase_turn) % 3
	m.phase_turn += 1
	if beat == 2:
		return warn_snare(a)
	var dist := _floor_point(m.crown).distance_to(_floor_point(m.target))
	var choices := ["thorn_volley", "root_heave"] if beat == 0 else ["root_heave", "thorn_volley"]
	for id: String in choices:
		var move: Dictionary = _data.attacks[id]
		if dist < float(move.range_m[0]) or dist > float(move.range_m[1]) or a.age < float(m.phase_cooldowns.get(id, 0.0)):
			continue
		m.phase_move = id
		m.phase_wind = float(move.telegraph_s) * float(_data.ai.tiers.trials.telegraph_k)
		m.line = _floor_point(m.crown).direction_to(_floor_point(m.target))
		a.director.warn(a, m.phase_wind)
		if not a.director.yard.headless:
			_show_move(a)
			_animate(a, id, 0.0)
		return true
	return warn_snare(a)


static func _clear_tell(a: Creature) -> void:
	var m := a.memory
	if is_instance_valid(m.get("tell")):
		m.tell.queue_free()
	m.erase("tell")
	m.phase_move = ""
	m.wave_end = 0.0


static func _update_move(a: Creature) -> void:
	var m := a.memory
	if m.phase_move != "":
		if a.telegraph <= 0.0:
			# Interrupted by a heavy blow before release.
			_clear_tell(a)
			return
		if m.phase_move == "thorn_volley" and a.telegraph > float(_data.attacks.thorn_volley.aim.lock_s):
			m.target = a.director.player()
		if m.has("tell"):
			_animate(a, m.phase_move, 1.0 - a.telegraph / float(m.phase_wind))
	elif m.wave_end > 0.0:
		if a.age >= m.wave_end:
			_clear_tell(a)
		elif m.has("tell"):
			_animate(a, "root_heave", 2.0 - (float(m.wave_end) - a.age) / float(_data.attacks.root_heave.active_s))


static func fire_attack(a: Creature) -> void:
	var m := a.memory
	var move: Dictionary = _data.attacks[m.phase_move]
	m.phase_cooldowns[m.phase_move] = a.age + float(move.cooldown_s)
	if m.phase_move == "thorn_volley":
		_volley(a)
		_clear_tell(a)
	else:
		_heave(a)
		m.wave_end = a.age + float(move.active_s)
		m.phase_move = ""


static func _mouth(a: Creature) -> Vector3:
	# The bark on the front of the trunk, below the mask.
	var base := a.pos() + Vector3.DOWN * 0.85
	return base + base.direction_to(a.memory.target) * 0.74


static func _thorn_axis(axis: Vector3, i: int) -> Vector3:
	if i == 0:
		return axis
	var right := axis.cross(Vector3.UP).normalized()
	var ring := right.rotated(axis, TAU * (i - 1) / float(THORNS - 1))
	return (axis + ring * tan(deg_to_rad(CONE_DEG * 0.5))).normalized()


static func _volley(a: Creature) -> void:
	var d = a.director
	var from := _mouth(a)
	var axis := from.direction_to(a.memory.target)
	var spec := SpellSpec.new()
	spec.subject = "nature"
	spec.form = "bolt"
	spec.damage_kind = "stab"
	spec.mass_kg = THORN_KG * float(_data.ai.tiers.trials.damage_k)
	spec.speed_mps = THORN_MPS
	spec.radius_m = 0.04
	spec.power = spec.mass_kg * spec.speed_mps / float(d._balance.enemy_impulse)
	spec.color = LEAF
	# Use the live executor so thorns can stick in cloth, strike cover and
	# glance off a raised Ward. Each needle travels its own swept segment.
	for i in THORNS:
		var shot := CastEvent.new()
		shot.spec = spec
		d.projectiles.replay(a, shot, from + _thorn_axis(axis, i), from)
	d.flash(from, LEAF, 0.5)


# Include a wizard's non-solid spell curtain as well as breakable walls.
# Targets (including this tree's root areas) never count as cover.
static func _obstruction(a: Creature, start: Vector3, end: Vector3) -> Dictionary:
	if start.is_equal_approx(end):
		return {}
	var spells = a.director.projectiles
	var skip: Array[RID] = spells._parts(a)
	skip.append_array(spells._parts(a.director.wizard.f))
	return spells._world_hit(start, end - start, 0.0, skip, true)


static func _lane(a: Creature) -> Vector3:
	var m := a.memory
	var base := _floor_point(m.crown)
	var end: Vector3 = base + m.line * float(_data.attacks.root_heave.range_m[1])
	var hit := _obstruction(a, base, end)
	return hit.get("position", end)


## He stands in a lane of roots that glows now and will strike there: one of the floor's own, or the heave of its paired roots.
static func in_lane(a: Creature) -> bool:
	var m := a.memory
	var p: Vector3 = a.director.player()
	for h: Dictionary in Ground.of(a).list:
		if h.phase in ["tell","live"] and h.shape in ["lane","arm"] and float(h.J) > 0.0 and Ground.inside(h,p,0.3,Ground.eta(h)):
			return true
	if m.phase_move != "root_heave":
		return false
	var feet := _floor_point(p)
	var base := _floor_point(m.crown)
	var start: Vector3 = base + m.line * float(_data.attacks.root_heave.range_m[0])
	return feet.distance_to(Geometry3D.get_closest_point_to_segment(feet,start,_lane(a))) < float(_data.attacks.root_heave.push.radius_m)+0.2 \
		and _obstruction(a,base,feet).is_empty()


static func _heave(a: Creature) -> void:
	var d = a.director
	var m := a.memory
	var base := _floor_point(m.crown)
	var start: Vector3 = base + m.line * float(_data.attacks.root_heave.range_m[0])
	var end := _lane(a)
	m.wave_limit = base.distance_to(end)
	if m.wave_limit < base.distance_to(start):
		return
	var feet := _floor_point(d.player())
	var point := Geometry3D.get_closest_point_to_segment(feet, start, end)
	var radius := float(_data.attacks.root_heave.push.radius_m)
	if feet.distance_to(point) >= radius or not _obstruction(a, base, feet).is_empty():
		return
	var blow := float(_data.attacks.root_heave.push.J_Ns) * float(_data.ai.tiers.trials.damage_k)
	# The wave meets his trunk and throws him. It never takes the legs he needs to answer it.
	d.strike_at(d.player()-(base.direction_to(feet)*0.7+Vector3.UP*0.5).normalized()*1.1, "nature", blow / float(d._balance.enemy_impulse))
	d.flash(point, LEAF, 0.55)


# Chartreuse buds split from the trunk into seven needles. For a heave the
# full danger lane is marked first, then the paired roots pry tiles upward.
static func _show_move(a: Creature) -> void:
	var m := a.memory
	var node := Node3D.new()
	a.add_child(node)
	node.top_level = true
	m.tell = node
	if m.phase_move == "thorn_volley":
		for i in THORNS:
			var thorn := _piece(node, Vector3.ZERO, Vector3(0.11,0.11,0.45), Color("437340"))
			_piece(thorn, Vector3(0,0,-0.24), Vector3(0.075,0.075,0.2), LEAF, 1.5)
			_piece(thorn, Vector3(0,0,-0.36), Vector3(0.045,0.045,0.1), SAP, 1.8)
		return
	var base := _floor_point(m.crown)
	node.global_position = Vector3(base.x, 0.0, base.z)
	node.look_at(node.global_position + m.line, Vector3.UP)
	var near := float(_data.attacks.root_heave.range_m[0])
	var far := float(_data.attacks.root_heave.range_m[1])
	for i in ROWS:
		var distance := lerpf(near, far, float(i) / (ROWS - 1))
		for side in [-1.0, 1.0]:
			var root := _piece(node, Vector3(side * 0.37,0.0,-distance), Vector3(0.22,0.7,0.24), BARK)
			root.rotation.z = -side * 0.46
			_piece(root, Vector3(0,0.32,0), Vector3(0.16,0.22,0.17), LEAF, 1.5)
			var stone := _piece(root, Vector3(-side * 0.14,0.19,0), Vector3(0.23,0.26,0.28), Color("84726a"))
			stone.rotation.x = i * 2.31


static func _animate(a: Creature, id: String, progress: float) -> void:
	var m := a.memory
	var node: Node3D = m.tell
	if id == "thorn_volley":
		var from := _mouth(a)
		var axis := from.direction_to(m.target)
		for i in THORNS:
			var thorn: MeshInstance3D = node.get_child(i)
			var way := _thorn_axis(axis, i)
			thorn.global_position = from + (way - axis) * 6.0
			thorn.look_at(thorn.global_position + way, Vector3.UP)
			thorn.scale.z = 0.1 + 0.9 * progress
		return
	var limit := float(m.wave_limit) if m.wave_end > 0.0 else _floor_point(m.crown).distance_to(_lane(a))
	for i in node.get_child_count():
		var root: MeshInstance3D = node.get_child(i)
		root.visible = -root.position.z <= limit + 0.05
		var u := floorf(i / 2.0) / (ROWS - 1)
		var crest := maxf(0.0, 1.0 - absf(u - progress) * 4.0)
		root.position.y = -0.27 + crest * 0.28
		if progress >= 1.0:
			root.position.y = -0.27 + 0.75 * sin(PI * (progress - 1.0))
