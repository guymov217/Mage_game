extends RefCounted
## The chapter-four Atlas. Progress is per spell, never per contact.
## The ribbon is a real part of the tome's posed voxel mesh. Hide it while
## burnt so CreatureTrace can't hit an invisible ribbon on the other side.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Art := preload("res://scripts/creatures/atlas_boss_art.gd")
const Leaf := preload("res://scripts/creatures/atlas_leaf.gd")
const Acts := preload("res://scripts/creatures/tome_acts.gd")
const TABLE := "res://data/creatures/bestiary/open_tome.json"
const PAGES := ["earth","fire","water"]
const BINDINGS := ["spine","left_binding","right_binding"]
const GOLD := Color("ffce70")
const RED := Color("fc3054")
# docs/bestiary/open_tome.md §5. Neither use of Nature solves the book.
const ROOT_SECONDS := 1.5
const MOSS_SECONDS := 2.0
static var _cfg := {}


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
	var hard: bool = a.director.activity == "expert"
	a.memory.merge({"atlas":true,"hard":hard,"page":"earth","move":"","wind":0.0,
		"jam_until":0.0,"burn_until":0.0,"regrowths":0,"hits":0,
		"goal":int(_cfg.boss.solving_hits[3 if hard else 2]),"unbound":false,
		"floor_until":0.0,"lanes":[0.0],"floor_start":0.0,"floor_center":Vector3.ZERO,
		"strike_at":0.0,"next":"","ready":{},"echo_at":0.0,"echo_target":Vector3.ZERO,
		"freeze_until":0.0,"grip_until":0.0,"seen":-1.0,"shut":false,
		"guard_until":0.0,"smear":false,"wear":false,"sheets":a._remaining.duplicate(),
		"root_until":0.0,"root_base":Vector3.ZERO,"root_hold":Vector3.ZERO,"moss":{},
		"hit_at":-1.0,"last_hit":Vector3.ZERO,"stamp":0.0},true)
	a.memory.merge({"ribbon_until":a.age,"turned":false,"leaves":[],"torn":0,"burnt":0,"wedges":0,"wedged":false,"split":false,
		"jammed_at":-1,"shut_at":-INF,"clap":{},"clap_k":0.0})
	a.memory.taken = func(p: Vector3) -> bool: return Acts.taken(a,p)
	a.next_attack = a.age + 1.55
	Beats.start(a)
	Art.enter(a)


# Coordinates in the source volume, transformed by the animated part
# instead of its physics proxy. The ribbon's lower tassel is the widest.
static func _mark(a: Creature, part: String, local: Vector3) -> Vector3:
	return a.visual.on_part(part,local)


static func ribbon(a: Creature) -> Vector3:
	return _mark(a,"bookmark",Vector3(0.99,-2.12,2.22))


static func cover(a: Creature, side := -1.0) -> Vector3:
	return _mark(a,"left_binding" if side < 0 else "right_binding",Vector3(side*1.45,0.22,-1.25))


static func _ribbon_visible(a: Creature, show: bool) -> void:
	var node := a.visual.get_node("bookmark")
	node.visible = show


static func _jam(a: Creature) -> void:
	var m := a.memory
	m.stage = 1
	m.shut = false
	m.root_until = 0.0
	m.seen = -1.0
	m.burn_until = 0.0
	m.half = false
	m.jam_until = a.age + float(_cfg.mechanic.jam_s)
	_ribbon_visible(a,false)
	a.director.flash(ribbon(a),GOLD,0.74)
	a.director.cue(a,"weakness")


## Any other spell on the ribbon only pulls at it; the second one tears it out.
static func _tug(a: Creature) -> void:
	if a.memory.get("half",false):
		a.memory.half = false
		_jam(a)
		return
	a.memory.half = true
	a.director.flash(ribbon(a),RED,0.4)
	a.director.cue(a,"hit")


## The hall is its open book. It turns the page he stands on: that half of the floor is thrown over, and he has to cross the
## fold to the other page. Only the turning flings its ribbon out of the leaves; a moment later the book has drawn it in again.
static func _pages(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack) or folded(a):
		return
	var row: Dictionary = Ground.cfg("open_tome")
	Acts.step(a)
	if m.beat > 0 and Acts.on(a):
		m.goal = int(Acts.cfg().goal)   # (from its first page on it is the fight in parts)
	if m.stage == 0 and m.burn_until <= 0.0:
		var out: bool = a.age < float(m.ribbon_until) and Acts.ribbon(a)
		if a.visual.get_node("bookmark").visible != out:
			_ribbon_visible(a,out)
			if out:
				a.director.flash(ribbon(a),RED,0.6)
	if m.floor_until > 0.0 or m.move != "" or a.age < m.grip_until:
		return
	var id := Beats.press(a,(Acts.act(a) if Acts.on(a) else 0) if m.stage == 0 else Acts.JAMMED,m.stage == 1,[],Vector3(a.home.x,0.0,a.home.z))
	if id == "turn":
		m.turned = true
		var h: Dictionary = Ground.of(a).find("page_turn")
		Life.of(a).now("page_turn",float(h.tell))
		a.next_attack = maxf(a.next_attack,a.age+float(h.tell)+float(row.after_turn_s))
		h.when = func(_h: Dictionary) -> void:
			if is_instance_valid(a) and a.alive:
				a.memory.ribbon_until = a.age+float(row.ribbon_s)
				Acts.turned(a,h)
				if Acts.ribbon(a):
					a.director.cue(a,"weakness")
				Life.of(a).lash(a.director.player()-a.pos(),1.6)


	elif id == "clap":
		Acts.clap(a,Ground.of(a).find("board_clap"))


static func ribbon_out(a: Creature) -> bool:
	return a.memory.stage == 0 and a.visual.get_node("bookmark").visible


static func _wear(a: Creature) -> bool:
	for part in ["left_pages","right_pages"]:
		var original := float(a.memory.sheets.get(part,0))
		if original <= 0.0 or float(a.part_left(part)) > (1.0-float(_cfg.boss.pages_jam_share))*original:
			return false
	return true


static func _nature(a: Creature, serial: int) -> bool:
	var ev: CastEvent = a.director.projectiles.event_for(serial)
	if ev==null or ev.caster!=a.director.wizard or ev.mana_before<=ev.mana_after or ev.spec==null:
		return false
	var s := ev.spec
	return s.subject=="nature" and s.form=="bolt" and s.payload=="" and s.copies==1 \
		and not s.backfire and s.quality==RecognitionResult.Quality.CLEAN


static func _paving(d, body: Object) -> bool:
	return is_instance_valid(body) and (body==d.yard.floor_body or body.get_meta("tag","")=="floor")


## The vines grip the exposed tassel. They can steady a drifting page but
## cannot interrupt an attack, stop a recoil, or reach through a desk.
static func _bind(a: Creature) -> void:
	var m := a.memory
	if a.age<m.root_until or not _nature(a,a.last_spell_id):
		return
	var tip := ribbon(a)
	var floor_hit: Dictionary = a.director.projectiles._ray(tip,tip.slide(Vector3.UP)-Vector3.UP)
	if floor_hit.is_empty() or not _paving(a.director,floor_hit.collider) or floor_hit.normal.y<0.8:
		return
	m.root_until = a.age+ROOT_SECONDS
	m.root_base = floor_hit.position
	m.root_hold = a.pos()
	m.shut = false
	m.seen = -1.0
	m.guard_until = 0.0
	m.grip_until = maxf(m.grip_until,m.root_until)
	a.director.flash(tip,Art.SPROUT,0.35)


static func lava(a: Creature) -> bool:
	var m := a.memory
	return m.page=="fire" and not folded(a) and (m.floor_until>a.age or (m.move=="floor_page" and a.telegraph>0.0))


## Lane bounds are shared with _floor_tick. Only the strip the student
## actually struck grows moss. Marks made during a tell wait for its fire.
static func on_floor(d, body: Object, p: Vector3, serial: int) -> void:
	if not _paving(d,body):
		return
	for a: Creature in d.active:
		if not a.alive or not a.memory.has("atlas") or not lava(a) or not _nature(a,serial):
			continue
		var m := a.memory
		if not m.moss.is_empty():
			return
		var lane := _lane(a,p)
		if not is_finite(lane):
			return
		var waiting: bool = m.move=="floor_page"
		m.moss = {"lane":lane,"at":p,"serial":serial,"start":a.age,
			"until":0.0 if waiting else minf(a.age+MOSS_SECONDS,m.floor_until)}
		a.director.flash(p+Vector3.UP*0.11,Art.SPROUT,0.4)
		return


static func _lane(a: Creature, p: Vector3) -> float:
	var offset: Vector3 = p-a.memory.floor_center
	var strip: Array = _cfg.attacks.floor_page.strip_m
	for lane: float in a.memory.lanes:
		if absf(offset.z-lane)<=float(strip[1])*0.5 and absf(offset.x)<=float(strip[0])*0.5:
			return lane
	return INF


static func moss_at(a: Creature, p: Vector3) -> bool:
	var m := a.memory
	return lava(a) and not m.moss.is_empty() and (m.move=="floor_page" or a.age<m.moss.until) and _lane(a,p)==m.moss.lane


static func hit(a: Creature, school: String, form: String, power: float, at: Vector3, payload: String) -> void:
	var m := a.memory
	var d = a.director
	var elements := [school,payload]
	var part := a.last_part
	if "ice" in elements:
		m.freeze_until = a.age + float(_cfg.schools.ice.freeze_s)
	if "water" in elements:
		m.smear = true
	if "telekinesis" in elements or "shadow" in elements:
		m.grip_until = a.age + float(_cfg.schools.telekinesis.grip_s if "telekinesis" in elements else _cfg.schools.shadow.blind_s)
		m.guard_until = 0.0
		m.shut = false
	if "lightning" in elements and m.move == "page_cast":
		a.telegraph = 0.0
		m.move = ""
		a.next_attack = a.age + float(_cfg.schools.lightning.stun_s)
	if m.stage == 0 and Acts.wedge(a,elements,at):
		return
	if not m.wear and not Acts.on(a) and _wear(a):
		m.wear = true
		if m.stage == 0:
			_jam(a)
		return
	if m.stage == 0:
		if m.burn_until > 0.0 or not a.visual.get_node("bookmark").visible:
			return
		if m.move == "leaf_cut" and part.ends_with("turning_leaf") and ("fire" in elements or "blades" in elements):
			m.move = ""
			a.telegraph = 0.0
			a.next_attack = a.age + float(_cfg.motion.turn_page_s)
		var touches := part == "bookmark" or at.distance_to(ribbon(a)) < 0.66
		if part=="bookmark" and school=="nature" and form=="bolt" and payload=="":
			_bind(a)
		elif touches and "blades" in elements:
			_jam(a)
		elif "fire" in elements and (form == "rune" or (touches and not m.shut and a.age >= m.guard_until)):
			m.burn_until = a.age + float(_cfg.mechanic.ribbon_burn_s)
			m.root_until = 0.0
			m.seen = -1.0
			m.shut = false
			d.flash(ribbon(a),RED,0.52)
		elif touches and Acts.on(a) and a.age >= m.guard_until and not m.shut:
			_tug(a)
		return
	if part not in BINDINGS or (not m.wear and a.age >= m.jam_until):
		return
	# On Master stone lodges in the stitching for two marks. Other heavy Bolts use
	# their actual momentum, not the spell's visual size.
	var stone := "earth" in elements and form == "bolt"
	var ev: CastEvent = d.projectiles.event_for(a.last_spell_id)
	var force := power * float(CreatureDirector._balance.spell_impulse)
	if ev != null and ev.spec != null:
		force = ev.spec.speed_mps * ev.spec.mass_kg
	if not stone and force < float(_cfg.mechanic.solving_hit_J):
		if not Acts.on(a) or not m.get("half",false):
			m.half = Acts.on(a)   # (a lighter blow splits the leather: the second one is through)
			d.flash(at,GOLD,0.5)
			return
	m.half = false
	m.hits = mini(m.goal,int(m.hits)+(2 if stone and m.hard and not Acts.on(a) else 1))
	m.hit_at = a.age
	m.last_hit = at
	if not m.hard and not m.wear:
		# The blow shakes the stuck page loose: it reads on, and he has to cross for the next one.
		m.jam_until = minf(float(m.jam_until),a.age+float(Ground.cfg("open_tome").after_blow_s))
		m.ribbon_until = a.age
	var cracked := bool(m.unbound)
	m.unbound = int(m.hits)*2 >= int(m.goal)
	d.flash(at,GOLD,0.83)
	if m.hits >= m.goal:
		d.flash(a.pos(),Color.WHITE,1.4)
		d.defeat(a)
	elif not cracked and m.unbound and d.get_meta("story_beat",-1)==Leaf.STORY and d.activity=="":
		# A detached sheet takes the place of the current floor. Never
		# tell the player to sidestep into the previous page's spikes.
		if m.move=="floor_page":
			a.telegraph = 0.0
			m.move = ""
		m.floor_until = 0.0
		_remove_bridge(a)
		m.fold = Leaf.new()
		m.fold.raise_page(a)
		m.stamp = 0.0


static func folded(a: Creature) -> bool:
	return is_instance_valid(a.memory.get("fold")) and a.memory.fold.opened<0.0


# The Master tries to catch a held fire orb, but can't defend while
# writing. Register the condition at release, never retroactively in flight.
static func release(a: Creature, shot: CastEvent) -> void:
	if shot == null or shot.spec == null:
		return
	var m := a.memory
	if m.shut and shot.spec.form == "bolt" and shot.spec.subject == "fire":
		m.guard_until = a.age + minf(0.9,shot.tip.distance_to(ribbon(a))/maxf(shot.spec.speed_mps,1.0)+0.12)


static func _watch(a: Creature) -> void:
	var m := a.memory
	var ch: ChargedSpell = a.director.caster.charge
	if not m.hard or ch == null or ch.ev.spec.subject != "fire" or m.move != "" or m.stage == 1 or m.burn_until > 0.0 or a.age < m.grip_until:
		m.seen = -1.0
		m.shut = false
		return
	if m.seen < 0.0:
		m.seen = a.age
	m.shut = a.age - float(m.seen) > float(_cfg.ai.tiers.hard.read_delay_s)+0.52


static func _warn(a: Creature, move: String) -> void:
	var m := a.memory
	m.move = move
	var data: Dictionary = _cfg.attacks[move]
	var tier: Dictionary = _cfg.ai.tiers.hard if m.hard else _cfg.ai.tiers.trials
	m.wind = float(data.telegraph_s) * maxf(1.0 if move == "page_cast" else 0.9,float(tier.telegraph_k))
	m.target = a.director.player()
	if move == "floor_page":
		m.moss.clear()
		# Commit the footprint now. Cracking the spine during the warning
		# must never add a new dangerous lane under a moving student.
		m.lanes = [0.0,-4.8,4.8] if m.unbound and m.page != "earth" else [0.0]
		m.floor_center = Vector3(m.target.x,0.0,m.target.z)
	a.director.warn(a,m.wind)


static func _choose(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	if d.challenge and d.challenge.phase in ["tell","fire"]:
		return
	var gap := a.pos().slide(Vector3.UP).distance_to(d.player().slide(Vector3.UP))
	if m.next != "":
		var request: String = m.next
		m.next = ""
		if request == "floor_page" and (m.turn%3 != 0 or Ground.of(a).live() != "") and not m.hard and not d.get_meta("story_beat",-1) == -1:
			request = "page_cast"   # (in the story the floor is turned, and only every third page is laid out in strips)
		if request=="floor_page" and (folded(a) or Acts.on(a) and Acts.act(a) != Acts.READ):   # (later the torn pages take the floor)
			request = "page_cast"
		_warn(a,request)
		return
	for move in ["spine_slam","cover_clap","leaf_cut"]:
		if move == "spine_slam" and not m.unbound:
			continue
		if move == "leaf_cut" and (m.stage == 1 or a.age < m.freeze_until):
			continue
		if a.age >= float(m.ready.get(move,0.0)) and gap <= float(_cfg.attacks[move].range_m[1]):
			_warn(a,move)
			return
	if m.stage == 0 and m.burn_until == 0.0 and a.age >= m.freeze_until:
		m.page = PAGES[int(m.turn)%3]
	_warn(a,"page_cast")


static func tick(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	if m.has("fold"):
		m.fold.tick()
	if m.burn_until > 0.0 and a.age >= m.burn_until:
		_jam(a)
	if m.stage == 1 and not m.wear and a.age >= m.jam_until:
		m.stage = 0
		m.regrowths += 1
		m.grip_until = a.age + 1.0
		_ribbon_visible(a,true)
		d.flash(ribbon(a),RED,0.43)
	var away: bool = m.stage == 1 or (m.burn_until > 0.0 and m.burn_until-a.age < 0.43)
	var goal := a.home + Vector3.UP*(0.09*sin(a.age*1.6))
	if a.age<m.root_until and m.move not in ["spine_slam","cover_clap","leaf_cut"] and (a.rx==null or not a.rx.busy()):
		goal = m.root_hold
		a.torso.angular_velocity = a.torso.angular_velocity.move_toward(Vector3.ZERO,dt*18.0)
	else:
		a.face(a.pos()*2.0-d.player() if away else d.player(),dt)
	Acts.swing(a,dt)
	Acts.sheet(a)
	Acts.stone(a)
	var over := Acts.place(a)
	if over.is_finite():
		goal = over
	if m.move == "spine_slam":
		goal.y += 1.6
	elif m.move == "cover_clap":
		goal.y -= 0.87
	a.seek(goal,float(Acts.cfg().fly_mps) if over.is_finite() else 3.3 if m.move in ["spine_slam","cover_clap"] else float(a.cfg.speed),dt)
	_watch(a)
	_pages(a)
	if m.floor_until > 0.0:
		_floor_tick(a)
	if m.echo_at > 0.0 and a.age >= m.echo_at:
		m.echo_at = 0.0
		d.shoot_from(a,Art.pen(a),m.page,m.echo_target,0.55)
	if a.telegraph > 0.0:
		if m.move in ["page_cast","page_storm"] and a.telegraph > float(_cfg.attacks[m.move].aim.lock_s):
			m.target = d.player()
	else:
		if m.move != "":
			if m.move=="floor_page":
				m.moss.clear()
			m.move = "" # Interrupted windup
			a.next_attack = maxf(a.next_attack,a.age+0.65)
		if a.age >= a.next_attack and a.age >= m.floor_until:
			_choose(a)
	if not d.yard.headless and a.age >= m.stamp:
		Art.draw(a,ribbon(a),cover(a),cover(a,1.0))


static func fire(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var move: String = m.move
	if move == "":
		return
	var attack: Dictionary = _cfg.attacks[move]
	m.move = ""
	m.ready[move] = a.age + float(attack.cooldown_s)
	a.next_attack = a.age + float(attack.recover_s)
	var enraged: bool = m.regrowths >= 2 or a.age >= float(_cfg.boss.enrage_s)
	match move:
		"page_cast":
			var power := float(attack.power)*(0.5 if m.smear else 1.0)
			m.smear = false
			d.shoot_from(a,Art.pen(a),m.page,m.target,power)
			m.turn += 1
			if enraged:
				m.echo_at = a.age + float(_cfg.mechanic.echo_s)
				m.echo_target = m.target
				a.next_attack = m.echo_at + 0.3
			var fan: bool = (m.stage == 1 or m.unbound) and m.turn % 2 == 0
			m.next = "page_storm" if fan and a.age >= float(m.ready.get("page_storm",0.0)) else "floor_page"
		"floor_page":
			m.floor_start = a.age
			m.floor_until = a.age + float(attack.page_s)
			m.strike_at = a.age
			if m.page=="fire" and not m.moss.is_empty():
				m.moss.until = minf(m.floor_until,a.age+MOSS_SECONDS)
			if m.page == "earth":
				_bridge(a)
			var k := float(_cfg.mechanic.jam_cadence_k if m.stage == 1 else _cfg.mechanic.regrow_speedup if m.regrowths > 0 else 1.0)
			a.next_attack = m.floor_until + (0.11 if m.hard else 0.47)*k
		"page_storm":
			# Light paper leaves are independent sweeps. Ward and intact
			# scenery resolve each one through the trial projectile path.
			var start := Art.pen(a)
			var axis := start.direction_to(m.target)
			var skip: Array[RID] = d.projectiles._parts(a)
			for i in 8:
				var v := Art.page_ray(axis,i)*11.0
				d.projectiles._shot(start,v,0.10,"air",0.084,null,skip,0.0,true)
				d.projectiles._shots.back()["atlas_fan"] = i
				if m.hard:
					d.projectiles._shots.back()["master_leaf"] = true
			a.next_attack = a.age + (0.82 if m.hard else 1.15)
		_:
			_contact(a,move,attack)


## Test each page at its own place in the live fan. Fire burns paper.
## Air scatters it outwards once at its original speed. The player's
## bolt keeps flying and can still reach the book behind the fan.
static func counter_page(d: CreatureDirector, page: Dictionary) -> bool:
	var pos: Vector3 = page.pos
	for shot: Dictionary in d.projectiles._shots:
		if shot.enemy or not (shot.school in ["fire","air"] or shot.payload in ["fire","air"]):
			continue
		var radius := 0.31+float(shot.radius)
		if pos.distance_squared_to(shot.pos)>radius*radius or not d.projectiles._ray(pos,shot.pos).is_empty():
			continue
		if "fire" in [shot.school,shot.payload]:
			d.flash(pos,RED,0.38)
			return true
		if not page.get("scattered",false):
			var signum := -1.0 if int(page.atlas_fan)<4 else 1.0
			page.v = (page.v as Vector3).rotated(Vector3.UP,signum*PI/4.0)
			page.scattered = true
			d.flash(pos,GOLD,0.24)
	return false


static func _contact(a: Creature, move: String, attack: Dictionary) -> void:
	var d = a.director
	var p: Vector3 = d.player()
	var source := a.pos()
	source.y = p.y
	var slam := move == "spine_slam"
	if slam:
		source = a.memory.target
		source.y = p.y
		d.flash(Vector3(source.x,0.1,source.z),GOLD,1.75)
	var reach := float(attack.push.radius_m if slam else attack.range_m[1])
	if source.distance_to(p) > reach:
		return
	var wall: Dictionary = d.projectiles._ray(source,p)
	if not wall.is_empty():
		if move == "cover_clap" and wall.collider is Breakable:
			for field in d.projectiles._fields:
				if wall.collider in field.panels:
					wall.collider.burst_now(wall.position,source.direction_to(p),float(attack.push.J_Ns))
					a.stagger = float(attack.wall_stun_s)
					break
		return
	if move == "leaf_cut":
		d.paper_cut(a,0.36)
		if not d.warded():
			d.disrupt("tremor",0.30,0.03)
		return
	var impulse := float(attack.push.J_Ns)
	if slam:
		impulse *= 1.0 - 0.5 * source.distance_to(p)/reach
	var way := a.pos().direction_to(p)
	if slam:
		way = (way.slide(Vector3.UP) + Vector3.UP*0.63).normalized()
	d.strike_at(a.pos(),"earth",impulse/24.0,"",null,{},way)


static func _bridge(a: Creature) -> void:
	var deck := StaticBody3D.new()
	deck.collision_layer = VoxelPart.LAYER_WORLD
	deck.name = "RaisedFolio"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var strip: Array = _cfg.attacks.floor_page.strip_m
	shape.size = Vector3(strip[0],0.10,strip[1])
	col.shape = shape
	deck.add_child(col)
	a.director.add_child(deck)
	deck.global_position = a.memory.floor_center + Vector3.UP*0.05
	a.memory.bridge = deck


static func cleanup(a: Creature) -> void:
	_remove_bridge(a)
	Acts.cleanup(a)
	if is_instance_valid(a.memory.get("fold")):
		a.memory.fold.away()
		a.memory.erase("fold")
	if is_instance_valid(a.memory.get("scripture")):
		a.memory.scripture.queue_free()


static func _remove_bridge(a: Creature) -> void:
	a.memory.moss.clear()
	var deck: StaticBody3D = a.memory.get("bridge")
	if is_instance_valid(deck):
		deck.collision_layer = 0
		deck.queue_free()
	a.memory.erase("bridge")


static func _floor_tick(a: Creature) -> void:
	var m := a.memory
	if a.age >= m.floor_until:
		m.floor_until = 0.0
		_remove_bridge(a)
		return
	var d = a.director
	var p: Vector3 = d.player()
	if p.y > float(_cfg.motion.floor_reach_m) or a.age < m.strike_at:
		return
	var floor_spec: Dictionary = _cfg.attacks.floor_page
	var offset: Vector3 = (p - m.floor_center).slide(Vector3.UP)
	var on_strip := is_finite(_lane(a,p))
	var earth: bool = m.page == "earth"
	if earth == on_strip or offset.length() > float(floor_spec.earth_reach_m) or moss_at(a,p):
		return
	if m.page == "water":
		d.disrupt("slow",0.24,float(floor_spec.slow))
		d.disrupt("atlas_soaked",float(_cfg.schools.water.soak_s))
		m.strike_at = a.age+0.16
	else:
		d.strike_at(Vector3(p.x,0.01,p.z),m.page,float(floor_spec.push.J_Ns)/24.0 if earth else 0.17)
		m.strike_at = a.age + (0.5 if earth else 0.25)
