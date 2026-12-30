extends RefCounted
## Chapter 7. A known release rings off the facet it REALLY met. Separately,
## fresh releases make a single-use phrase, shown in the glass before it plays.
## Neither path reads Caster.preview, a drawn line, or an orb still at the tip.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Acts := preload("res://scripts/creatures/prism_acts.gd")
const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const Art := preload("res://scripts/creatures/mirror_boss_art.gd")
const Trace := preload("res://scripts/creatures/creature_trace.gd")
const LIMBS := ["arm_l","arm_r","boot_l","boot_r"]
const DATA := "res://data/creatures/bestiary/mirror_double.json"
const PHASE := ["reflection","cracked mirror","shattering"]
const PINK := Color("ffe4f0")
const ICE := Color("d8f0ff")
const STEEL := Color("8291ac")
const U := Vector3.UP
static var _cfg := {}


static func _values(data: Dictionary) -> Dictionary:
	var result := {}
	for k in data:
		var row: Variant = data[k]
		if row is Dictionary:
			result[k] = row.value if row.has("value") else _values(row)
	return result


static func enter(a: Creature, counters: Dictionary) -> void:
	if _cfg.is_empty():
		_cfg = _values(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	var m := a.memory
	var d = a.director
	var hard: bool = d.activity=="expert"
	var tier := "hard" if hard else "trials"
	m.merge({"double":true,"tier":tier,"hard":hard,"goal":int(_cfg.ai.difficulty[tier].planes),
		"stage":0,"move":"","wind":0.0,"start":0.0,"ready":{},"cool_until":0.0,
		"cracked_at":-5.0,"wear":0.0,"mask_lost":false,"cracks":{},
		"order":0,"fresh":[],"recent":[],"known":[],"phrase":[],"serials":{},"snapshot":0,
		"copied":"","answer":"","counters":counters,"window_until":0.0,"cursor":0,
		"copy_at":0.0,"copy_count":0,"return_count":0,"copy_k":1.0,"sand":false,
		"returns":[],"pane":"","pane_at":Vector3.ZERO,"pane_face":Vector3.ZERO,
		"pane_until":0.0,"pane_hits":0,"pane_mark":-5.0,"pane_broke":-5.0,
		"blind_until":0.0,"frost_until":0.0,"roots_until":0.0,"heavy_until":0.0,
		"hot_until":0.0,"heat":0,"mist_until":0.0,"burst_at":-5.0,"lone_at":INF,
		"trail":[],"step_start":-5.0,"step_to":Vector3.ZERO,"step_from":Vector3.ZERO,
		"volley":[],"volley_at":0.0,"next_draw":0.0,"slice":0.0,"bounce_at":-5.0,
		"panes":[],"raised":false,"twin":null,
		"shiver_until":0.0,"tuned":{},"chime_at":-5.0},true)
	# Unsuccessful releases skip Boss.cast in the director. Listen only
	# to that case so a failure also consumes a slot and replays as a fizzle.
	m.listen = _failure.bind(a)
	d.caster.cast.connect(m.listen)
	m.taken = func(p: Vector3) -> bool: return Acts.taken(a,p)
	m.ready.reflection = a.age+float(_cfg.boss.intro.length_s)
	a.next_attack = a.age+0.72
	Art.enter(a)
	Beats.start(a)


## It comes at him. Three cuts in a row, each a wide sweep of glass that no sidestep leaves, each a stride nearer: he has to
## give ground. After the last it has overreached; its staff is fast in the floor, and its glass turns nothing back.
static func _press(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack) or a.age < m.cool_until or a.age < m.shiver_until or a.age < m.roots_until:
		return
	var row: Dictionary = Ground.cfg("mirror_double")
	if a.age < float(m.get("stuck_until",-1.0)):
		return
	var g = Ground.of(a)
	if int(m.get("cuts",0)) > 0:
		if a.age >= float(m.next_cut) and not Ground.fallen(a.director):
			_cut(a)
		return
	if m.move != "" or m.cursor < m.phrase.size() or in_window(a):
		return
	var act := Acts.act(a) if Acts.on(a) else mini(2,int(m.stage))
	var id := Beats.press(a,act)
	if id == "chase":
		g.cancel("glass_sweep")
		m.cuts = int((row.cuts as Array)[act])
		m.next_cut = a.age
		_cut(a,float(row.run_m))


static func _cut(a: Creature, far := 0.0) -> void:
	var m := a.memory
	var row: Dictionary = Ground.cfg("mirror_double")
	var sweep: Dictionary = row.chase
	var him: Vector3 = Ground._flat(a.director.player())
	var from: Vector3 = Ground._flat(a.pos())
	# First it strides up to the length of its sweep, then it cuts: the mark shows both.
	var way := (him-from).normalized() if him.distance_to(from) > 0.1 else Vector3.LEFT
	var foot := from+way*clampf(him.distance_to(from)-float(row.near_m),0.0,maxf(far,float(row.stride_m)))
	foot.x = clampf(foot.x,-9.0,9.9)
	foot.z = clampf(foot.z,-7.6,7.6)
	m.stride_to = foot
	m.cuts -= 1
	var h: Dictionary = Ground.of(a).open(sweep,{"at":foot,"dir":way,"cue":"windup"})
	h.tell = maxf(float(h.tell),from.distance_to(foot)/float(row.stride_mps)+0.35)
	Acts.twin_cut(a,h,m.cuts == 0)
	m.stride_until = a.age+float(h.tell)+0.1
	m.next_cut = a.age+float(h.tell)+float(sweep.active)+float(row.gap_s)*float(Ground.tier(a).rest_k)
	a.next_attack = maxf(a.next_attack,float(m.next_cut)+0.4)
	m.beat_at = float(m.next_cut)+0.6
	Life.of(a).now("glass_sweep",float(h.tell))
	Life.of(a).lash(-way,0.8)
	var last: bool = m.cuts == 0
	if last or not m.panes.is_empty():
		h.when = func(b: Dictionary) -> void:
			# Only a cut that meets nothing but the floor buries its staff there. One he took is drawn back out of him.
			if not is_instance_valid(a) or not a.alive:
				return
			Acts.cut_fell(a,b)
			if not last:
				return
			m.slipped = not Ground.inside(b,a.director.player(),float(Ground.cfg("rules").body_m))
			if m.slipped and Acts.holds(a):
				m.stuck_until = a.age+float(row.stuck_s)
				m.beat_at = float(m.stuck_until)+0.5
				a.next_attack = maxf(a.next_attack,float(m.stuck_until)+0.3)
				Life.of(a).hang(float(row.stuck_s),0.34)
				a.director.cue(a,"weakness")


static func stuck(a: Creature) -> bool:
	return a.age < float(a.memory.get("stuck_until",-1.0))


static func cleanup(a: Creature) -> void:
	var m := a.memory
	if a.director.caster.cast.is_connected(m.listen):
		a.director.caster.cast.disconnect(m.listen)
	m.erase("listen")
	for key in ["fresh","recent","phrase","returns","volley","serials"]:
		m[key].clear()
	Acts.cleanup(a)
	if is_instance_valid(m.get("facets")):
		m.facets.queue_free()


static func aim(a: Creature) -> Vector3:
	return a.flesh_at(Vector3(0.028,0.014,0.226))


static func _failure(ev: CastEvent, a: Creature) -> void:
	if not is_instance_valid(a) or not a.alive or ev==null or ev.spec==null:
		return
	if ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		release(a,ev)


static func _failed(ev: CastEvent) -> bool:
	return ev.spec.backfire or ev.spec.quality==RecognitionResult.Quality.CRUMBLE \
		or ev.spec.form=="summon" or ev.spec.subject in ["beasts","illusion"]


static func release(a: Creature, ev: CastEvent) -> void:
	if not is_instance_valid(a) or not a.alive or ev==null or ev.spec==null:
		return
	var m := a.memory
	if m.serials.has(ev):
		return
	if m.hard and not _failed(ev) and ev.spec.form in ["burst","nova"] and "air" in [ev.spec.subject,ev.spec.payload]:
		_turn_glass(a,ev)
	m.order += 1
	m.serials[ev] = m.order
	if m.serials.size()>40:
		m.serials.erase(m.serials.keys()[0])
	var rec := {"ev":ev,"id":int(m.order),"at":a.age,"school":ev.spec.subject,"failed":_failed(ev)}
	m.fresh.append(rec)
	m.recent.append(rec)
	if m.recent.size()>int(_cfg.attacks.mirror_pane.habit_window):
		m.recent.pop_front()


static func in_window(a: Creature) -> bool:
	return a.age<a.memory.window_until and a.memory.copied!=""


static func _recent(a: Creature, except_ev: CastEvent = null) -> Array:
	var m := a.memory
	var seen := []
	for i in range(m.recent.size()-1,-1,-1):
		var rec: Dictionary = m.recent[i]
		if rec.ev==except_ev:
			continue
		seen.append(rec.school)
		if seen.size()>=int(_cfg.attacks.reflection.replays):
			break
	seen.reverse()
	return seen


static func _habit(a: Creature) -> String:
	var count := {}
	var winner := ""
	var high := 2
	for rec: Dictionary in a.memory.recent:
		if rec.failed:
			continue
		var school: String = rec.school
		count[school] = int(count.get(school,0))+1
		if count[school]>high:
			high = count[school]
			winner = school
	return winner


static func _tell(a: Creature, id: String) -> float:
	var m := a.memory
	var phase: String = PHASE[mini(2,m.stage)]
	return float(_cfg.ai.matrix[m.tier][phase][id])


static func _source(a: Creature) -> Vector3:
	var side := -1.0 if a.director.wizard.wand_side()=="L" else 1.0
	if not a.active_part("arm_r" if side>0.0 else "arm_l"):
		side *= -1.0
	return a.flesh_at(Vector3(0.88*side,0.41,0.44))


## Fire three real splinters on the same twelve-degree fan seen in
## the shoulders. All origins, heights and bearings commit together.
static func _fan(a: Creature) -> Array:
	var source := a.pos()+U*0.38
	var toward: Vector3 = a.memory.target-source
	var axis := toward.slide(U).normalized()
	if axis.is_zero_approx():
		axis = Vector3.LEFT
	source += axis*0.53
	var side := axis.cross(U)
	var rows := []
	for slot: float in [-1.0,0.0,1.0]:
		var origin := source+side*0.53*slot
		var ray := axis.rotated(U,-slot*deg_to_rad(6.0))
		var aim := origin+ray*maxf(0.8,toward.slide(U).length()-0.53)+U*toward.y
		rows.append({"origin":origin,"aim":aim,"slot":slot})
	return rows


## A localized gust turns each incoming shard once. Keep its speed and
## remaining range so a player walking into the new path can still be hit.
static func _turn_glass(a: Creature, ev: CastEvent) -> void:
	var spells = a.director.projectiles
	var limit := cos(deg_to_rad(float(spells._cfg.cone_degrees)))
	for s: Dictionary in spells._shots:
		if not s.has("shard_slot") or s.get("turned",false):
			continue
		var to: Vector3 = s.pos-ev.tip
		if to.length()>ev.spec.radius_m or not spells._ray(ev.tip,s.pos).is_empty():
			continue
		if ev.spec.form=="burst" and to.normalized().dot(ev.aim_dir)<limit:
			continue
		var side := -1.0 if s.shard_slot<0.0 else 1.0
		s.v = (s.v as Vector3).rotated(U,-side*PI*0.42)
		s.turned = true
		a.director.flash(s.pos,ICE,0.27)


static func _warn(a: Creature, id: String) -> void:
	var m := a.memory
	m.start = a.age
	m.move = id
	m.wind = _tell(a,id)
	m.target = a.director.player()
	if id=="shard_volley" and m.hard:
		m.fan = _fan(a)
	if id=="mirror_step":
		m.step_from = a.pos()
		m.step_to = a.pos()+Vector3.BACK*(3.0 if a.pos().z<0.0 else -3.0)
	elif id=="mirror_pane":
		m.pane = _habit(a)
		m.pane_face = (m.target-a.pos()).slide(U).normalized()
		m.pane_at = (a.pos()+m.pane_face).slide(U)+U*1.02
		m.pane_hits = 0
	a.director.warn(a,m.wind)


static func _preview(a: Creature) -> void:
	var m := a.memory
	var lone: bool = a.age>=m.lone_at
	var n := 1 if lone else int(_cfg.attacks.reflection.replays)
	if m.fresh.size()<n or a.age<m.blind_until or in_window(a):
		return
	_warn(a,"reflection")
	m.snapshot = m.order
	m.known = _recent(a)
	m.phrase = []
	for i in n:
		m.phrase.append(m.fresh.pop_front())
	m.copied = m.phrase[0].school
	m.answer = m.counters.get(m.copied,"")
	# Keep the actual three reflections, including duplicates. In the
	# Academy story a crack by counter requires the advertised three
	# schools. Facet damage and the final lone reflection are independent.
	m.needs_variety = false
	if not lone and a.director.activity=="" and a.director.get_meta("story_beat",-1)==29:
		var schools := {}
		for entry: Dictionary in m.phrase:
			if not entry.failed and entry.ev.spec.form=="bolt":
				schools[entry.school] = true
		if schools.size()!=n:
			m.needs_variety = true
			m.answer = ""
	m.cursor = 0
	m.copy_k = float(_cfg.ai.difficulty[m.tier].power_k)*(0.7 if m.sand else 1.0)
	if Acts.on(a) and not m.hard:
		m.copy_k *= float(Acts.cfg().copy_k)   # (his own spell comes back smaller: a mistake, not the end of the fight)
	m.sand = false
	m.copy_at = a.age+float(m.wind)
	m.window_until = m.copy_at+(n-1)*float(_cfg.ai.difficulty[m.tier].chain_gap_s)+2.0
	m.ready.reflection = a.age+float(_cfg.attacks.reflection.cooldown_s)


static func _copy(a: Creature) -> void:
	var m := a.memory
	if m.cursor>=m.phrase.size() or a.age<m.blind_until:
		return
	var row: Dictionary = m.phrase[m.cursor]
	var ev: CastEvent = row.ev
	var origin := _source(a)
	var target: Vector3 = m.target
	if row.failed:
		a.director.flash(origin,STEEL,0.43)
	else:
		var copy := Kit.copy_cast(ev,m.copy_k)
		if copy.spec.form in ["wall","rune","raise"]:
			# A field goes where its author laid it, across the seam.
			target = Vector3(clampf(-ev.lock_point.x,-10.9,10.9),0.0,clampf(ev.lock_point.z,-8.9,8.9))
		if copy.spec.form=="beam":
			copy.spec.duration_s = minf(1.0,copy.spec.duration_s)
		if copy.spec.subject=="blood":
			m.wear += 0.03
		a.director.projectiles.replay(a,copy,target,origin)
		a.director.flash(origin,Caster.school_color(row.school),0.30)
	m.cursor += 1
	m.copy_count += 1
	if m.cursor<m.phrase.size():
		m.copy_at = a.age+float(_cfg.ai.difficulty[m.tier].chain_gap_s)
		m.target = a.director.player()
	else:
		m.copy_at = INF
		m.window_until = a.age+2.0
		a.next_attack = a.age+float(_cfg.attacks.reflection.recover_s)


static func _silence(a: Creature) -> void:
	var m := a.memory
	if m.move=="reflection":
		m.move = ""
		a.telegraph = 0.0
	m.copy_at = INF
	m.cursor = m.phrase.size()


static func _crack(a: Creature, at: Vector3, stuck_ := false) -> void:
	var m := a.memory
	if a.age<m.cool_until:
		return
	_silence(a)
	if not stuck_:
		if not Acts.may_crack(a):
			# The glass gives and closes again: it has to stop for that, and that is all.
			m.wear = 0.0
			m.shiver_until = a.age+0.9
			m.window_until = 0.0
			a.director.flash(at,ICE,0.6)
			return
		m.side_crack = Acts.act(a)
	a.telegraph = 0.0
	m.move = ""
	m.window_until = 0.0
	m.wear = 0.0
	m.stage += 1
	m.cracked_at = a.age
	m.cool_until = a.age+1.2
	m.volley.clear()
	m.returns.clear()
	m.pane_until = 0.0
	a.next_attack = m.cool_until
	a.director.flash(at,ICE,1.0)
	if m.stage>=m.goal:
		Acts.over(a)
		a.director.defeat(a)
	elif Acts.on(a):
		if Acts.act(a) >= Acts.ECHO and not is_finite(float(m.lone_at)):
			m.lone_at = a.age+float(_cfg.boss.enrage.lone_copy_after_s)
	elif m.stage==2:
		m.lone_at = a.age+float(_cfg.boss.enrage.lone_copy_after_s)


static func _forget(a: Creature) -> void:
	var m := a.memory
	_silence(a)
	m.known.clear()
	m.recent.clear()
	m.fresh.clear()
	m.window_until = 0.0
	m.returns.clear()
	m.pane_until = 0.0
	if m.move=="mirror_pane":
		m.move = ""
		a.telegraph = 0.0
	m.copied = ""
	m.answer = ""
	a.director.flash(aim(a),PINK,0.88)


# The habit pane is a finite rectangle. Intersect the incoming segment
# before the body contact, not a global "reflect this school" flag.
static func pane_contact(a: Creature, origin: Vector3, at: Vector3) -> Vector3:
	var m := a.memory
	if a.age>=m.pane_until or m.pane=="":
		return Vector3.INF
	var front: Vector3 = m.pane_face
	var center: Vector3 = m.pane_at
	var step := at-origin
	var approach := step.dot(front)
	if approach>=-0.0001:
		return Vector3.INF
	var u := (center-origin).dot(front)/approach
	if u<0.0 or u>1.0:
		return Vector3.INF
	var contact := origin+step*u
	var delta := contact-center
	if absf(delta.y)>1.0 or absf(delta.dot(U.cross(front)))>0.8:
		return Vector3.INF
	return contact


static func _normal(a: Creature, at: Vector3, direction: Vector3) -> Vector3:
	var p := a.torso.to_local(at)
	if not direction.is_zero_approx() and absf(p.x-0.028)<0.18 and absf(p.y)<0.20:
		return -direction.normalized()
	var slope := clampf((p.x-0.028)*1.8,-0.74,0.74)
	if a.last_part.begins_with("pauldron") or a.last_part.begins_with("arm"):
		slope = signf(p.x)*0.75
	return (a.torso.global_basis*Vector3(slope,clampf(p.y*0.32,-0.23,0.23),1.0)).normalized()


static func _ring(a: Creature, at: Vector3, direction: Vector3, normal: Vector3, ev: CastEvent,
		school: String, power: float, scale: float) -> void:
	var m := a.memory
	var incoming := direction.normalized()
	if incoming.is_zero_approx():
		incoming = -normal
	var out := incoming.bounce(normal.normalized())
	var due := a.age+float(_cfg.attacks.mirror_return.telegraph_s)
	var row := {"pos":at,"axis":out,"due":due,"cast":ev,"school":school,"k":scale,"power":power}
	m.returns.append(row)
	a.director.flash(at,PINK,0.43)


static func _send(a: Creature, row: Dictionary) -> void:
	var ev: CastEvent = row.cast
	var from: Vector3 = row.pos+row.axis*0.08
	var range_m := maxf(1.6,from.distance_to(a.director.player()))
	var to: Vector3 = from+row.axis*range_m
	if ev!=null and ev.spec!=null and ev.spec.form in ["bolt","burst","beam"]:
		var bounce := Kit.copy_cast(ev,row.k)
		if bounce.spec.form=="beam":
			bounce.spec.duration_s = minf(1.0,bounce.spec.duration_s)
		a.director.projectiles.replay(a,bounce,to,from)
	else:
		a.director.shoot_from(a,from,row.school,to,float(row.power)*float(row.k))
	a.memory.return_count += 1
	a.memory.bounce_at = a.age


## Mirror Double, school reactions. Only a live, held Sound Nova can
## prepare the glass. A tap echo, a copied spell and a mere preview cannot.
static func _held_note(a: Creature, ev: CastEvent) -> bool:
	var d = a.director
	if ev==null or ev.caster!=d.wizard or ev.slot!=0 or ev.stroke==null or ev.result==null or ev.spec==null \
			or ev.mana_after>=ev.mana_before or ev.fired_at<0.0 or not a.memory.serials.has(ev):
		return false
	var r := ev.result
	var s := ev.spec
	return s.subject=="sound" and s.form=="nova" and s.charge>1.0 and not s.backfire \
		and s.quality==RecognitionResult.Quality.CLEAN and r.quality==RecognitionResult.Quality.CLEAN \
		and not r.echo and r.ending=="nova" and r.charge_s>0.0 and r.glyphs.size()==1 and r.subject().school=="sound"


## Only the first contact of this field gets here (Boss.hit deduplicates
## its spell id). The caster can carry a Nova, so start at the live torso.
## Probe two places on each moving limb. Only real exposed glass in range
## gets a first crack. The mask, prism and ordinary wear remain independent.
static func _resonate(a: Creature, radius: float) -> void:
	var m := a.memory
	var center: Vector3 = a.director.player()
	for limb: String in LIMBS:
		if not a.active_part(limb) or m.cracks.has(limb):
			continue
		var part := a.visual.get_node(limb) as MeshInstance3D
		var bounds := part.get_aabb()
		var local := bounds.get_center()
		local.z += bounds.size.z*0.42
		for side: float in [0.0,-0.24 if limb.ends_with("_l") else 0.24]:
			var target: Vector3 = a.visual.on_part(limb,local+Vector3.RIGHT*side*bounds.size.x+a.visual._pivot(limb))
			var hit := Trace.actor(a,center,center.direction_to(target)*radius,0.0)
			if hit.get("part","")!=limb or not a.director.projectiles._ray(center,hit.position).is_empty():
				continue
			m.cracks[limb] = 1
			m.chime_at = a.age
			m.tuned[limb] = {"cell":a._nearest(hit.position,limb),"at":a.age}
			break


static func hit(a: Creature, school: String, form: String, power: float,
		at: Vector3, direction: Vector3, payload: String) -> void:
	var m := a.memory
	var d = a.director
	var ev: CastEvent = d.projectiles.event_for(a.last_spell_id)
	var rank := int(m.serials.get(ev,0))
	var direct := form in ["bolt","beam","burst"]
	if stuck(a) and direct and Acts.wears(a) and school in Acts.worn(a,ev):
		_ring(a,at,direction,_normal(a,at,direction),ev,school,power,0.60)
		return
	if stuck(a) and direct:
		m.stuck_until = -1.0
		Life.of(a).slump_until = -INF
		_crack(a,at,true)
		return
	var released_late: bool = ev==null or rank>m.snapshot
	var window := in_window(a)
	var known: Array = m.known if window and released_late else _recent(a,ev)
	var origin: Vector3 = ev.tip if ev!=null else d.hand()
	var glass := pane_contact(a,origin,at)
	if direct and glass.is_finite():
		if school==m.pane:
			_ring(a,glass,direction,m.pane_face,ev,school,power,float(_cfg.attacks.mirror_pane.reflect_k))
			return
		m.pane_hits += 1
		m.pane_mark = a.age
		if m.pane_hits>=2:
			m.pane_until = 0.0
			m.pane_broke = a.age
		d.flash(glass,PINK,0.47)
	if direct and school in known and a.age>=m.blind_until:
		_ring(a,at,direction,_normal(a,at,direction),ev,school,power,0.60)
		return
	# A counter that arrived during the preview is judged against the
	# snapshot, even though the director has already recorded its release.
	if window and released_late and school==m.answer and school not in known:
		if school=="ice":
			m.frost_until = a.age+3.0
			m.blind_until = m.frost_until
		_crack(a,at)
		return
	if a.age<m.cool_until:
		return
	if m.stage>=2 and a.last_part in ["prism","clasp"] and school in ["earth","sound","metal"]:
		_crack(a,at)
		return
	if "arcane" in [school,payload]:
		_forget(a)
		return
	if school=="light" and m.stage==0 and direct:
		_ring(a,at,direction,_normal(a,at,direction),ev,school,power,0.70)
		return
	var resonance := school=="sound" and form=="nova" and _held_note(a,ev)
	var k := 1.0
	match school:
		"fire":
			k = 0.4
			m.heat = int(m.heat)+1 if a.age<m.hot_until else 1
			m.hot_until = a.age+4.0
		"ice","shadow":
			m.blind_until = a.age+(3.0 if school=="ice" else 4.0)
			if school=="ice":
				m.frost_until = m.blind_until
			_silence(a)
		"air":
			m.sand = true
		"time":
			if m.move=="reflection":
				a.telegraph += 1.0
				m.copy_at += 1.0
				m.window_until += 1.0
			elif not m.fresh.is_empty():
				m.fresh.pop_back()
		"sound":
			k = 1.5
			m.shiver_until = a.age+0.5
			_silence(a)
			m.move = ""
			a.telegraph = 0.0
			if resonance:
				_resonate(a,ev.spec.radius_m)
		"metal","earth":
			k = 1.5
			if a.age<m.frost_until:
				k *= 2.0
			if school=="metal":
				a.kick(a.pos().direction_to(d.player())*a.total_mass()*1.42)
		"levitation":
			m.roots_until = a.age+3.0
			a.kick(U*a.total_mass()*3.1)
		"gravity":
			m.heavy_until = a.age+4.0
		"nature":
			m.roots_until = a.age+3.0
		"psychic":
			m.mist_until = a.age+4.0
		"lightning":
			k = 1.2 if m.stage>0 else 0.5
		"blood":
			k = 0.6
		"life","necromancy","animation":
			k = 0.0
	if school in ["ice","water"] and a.age<m.hot_until and m.heat>=2:
		k *= 2.0
		m.heat = 0
		d.flash(at,ICE,0.66)
	var part := a.last_part
	if form=="bolt" and part=="mantle":
		# A swinging fold directly over a crack can carry the blow. An
		# orbiting shard, a clasp or a different limb is its own surface.
		# At a crossing of the feet, use the closest mark under the
		# incoming line, independent of the order they started ringing.
		var best := INF
		var axis := direction.normalized()
		for limb: String in LIMBS:
			if not m.tuned.has(limb) or not a.active_part(limb):
				continue
			var offset := Art.tuned_at(a,limb)-at
			if offset.length_squared()>=0.45*0.45:
				continue
			var depth := maxf(0.0,offset.dot(axis))
			var miss := (offset-axis*depth).length_squared()+depth*depth*0.15
			if miss<best:
				best = miss
				part = limb
	if (part=="mask" or (not resonance and part in LIMBS)) and school in ["earth","sound","blades","telekinesis","metal"]:
		m.cracks[part] = int(m.cracks.get(part,0))+1
		if m.cracks[part]==2 and a.active_part(part):
			a.sever_piece(part)
			m.tuned.erase(part)
			if part!="mask":
				return      # (a limb broken off is the whole of that blow: it does not wear the glass as well)
	if not a.active_part("mask") and not m.mask_lost:
		m.mask_lost = true
		_crack(a,at)
		return
	# Quest protection preserves a physical target. Count the surface
	# cells actually lost, with the school's documented wear factor.
	m.wear += k*a.last_wear/maxf(1.0,float(a._stock.get("mantle",a._whole_cells)))
	if m.wear>=float(_cfg.boss.resolve.step_lost):
		_crack(a,at)
	elif m.stage>=2 and a.age>=m.slice and d.player().distance_to(at)<float(_cfg.boss.enrage.spray_m):
		m.slice = a.age+0.42
		if not d.warded():
			d.strike_at(at,"ice",0.32)


static func _available(a: Creature, id: String) -> bool:
	return a.age>=float(a.memory.ready.get(id,0.0))


static func _lane(a: Creature) -> bool:
	var challenge = a.director.challenge
	return challenge!=null and challenge.phase in ["tell","fire"]


static func _move(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	var p: Vector3 = d.player()
	var at := a.pos()
	m.trail.append({"time":a.age,"at":p})
	while m.trail.size()>1 and m.trail[1].time<=a.age-0.15:
		m.trail.pop_front()
	var old: Vector3 = m.trail.front().at
	var target := Vector3(clampf(-old.x,0.92,9.9),0.0,clampf(old.z,-7.6,7.6))
	var speed := float(_cfg.locomotion.mirror_run.speed_mps if target.distance_to(at)>2.0 else _cfg.locomotion.mirror_walk.speed_mps)
	if a.age<m.mist_until:
		target.z = -target.z
	if not a.active_part("boot_l") or not a.active_part("boot_r"):
		speed = float(_cfg.locomotion.limp.speed_mps)
	if a.age<m.heavy_until:
		speed *= 0.60
	if m.move!="" or in_window(a) or a.age<m.roots_until or a.age<m.cool_until or a.age<m.shiver_until:
		target = at
		speed = 0.0
	elif a.age<float(m.get("stride_until",-1.0)):
		target = m.stride_to
		speed = float(Ground.cfg("mirror_double").stride_mps)
	elif stuck(a):
		target = at
		speed = 0.0
	elif a.age-m.step_start<float(_cfg.attacks.mirror_step.active_s):
		target = m.step_to
		speed = float(_cfg.locomotion.mirror_step.speed_mps)
	var chasing: bool = a.age < float(m.get("stride_until",-1.0)) or stuck(a) or int(m.get("cuts",0)) > 0
	if not chasing and at.x<0.95 and a.torso.linear_velocity.x<0.0:
		# A pushed reflection brakes at the seam by impulse. No teleport. Only its chase carries it across.
		a.kick(Vector3.RIGHT*minf(6.0,0.50-a.torso.linear_velocity.x)*a.total_mass())
	# Ground movement must never switch off gravity while the preview holds.
	target.y = 0.0
	a.seek(target,speed,dt)
	a.face(p,dt)


static func _choose(a: Creature) -> void:
	var m := a.memory
	if m.move!="" or a.age<m.cool_until or a.age<m.shiver_until or in_window(a) or _lane(a) or stuck(a) or int(m.get("cuts",0))>0:
		return
	var want := 1 if a.age>=m.lone_at else int(_cfg.attacks.reflection.replays)
	# Who stands in its cuts gets more of them. It stops to trace his phrase once he has slipped its blade.
	var slipped: bool = not is_finite(a.next_attack) or m.get("slipped",false)
	if slipped and m.fresh.size()>=want and _available(a,"reflection") and a.age>=m.blind_until and m.volley.is_empty():
		if want==1 and a.age-m.fresh[0].at<float(_cfg.boss.enrage.lone_copy_delay_s):
			return
		_preview(a)
		return
	if a.age<a.next_attack or not m.returns.is_empty():
		return
	var gap := a.pos().distance_to(a.director.player())
	if gap<1.2 and _available(a,"mirror_shove"):
		_warn(a,"mirror_shove")
	elif gap<1.6 and _available(a,"staff_strike"):
		_warn(a,"staff_strike")
	elif m.stage>=2 and gap<4.0 and _available(a,"shatter_burst"):
		_warn(a,"shatter_burst")
	elif m.stage>=1 and _available(a,"mirror_pane") and _habit(a)!="":
		_warn(a,"mirror_pane")
	elif m.stage>=1 and gap<=10.0 and _available(a,"shard_volley"):
		_warn(a,"shard_volley")
	elif gap<4.0 and _available(a,"mirror_step") and a.age>=m.heavy_until and a.age>=m.roots_until \
			and a.active_part("boot_l") and a.active_part("boot_r"):
		_warn(a,"mirror_step")


static func _splinter(a: Creature, from: Vector3, target: Vector3, id: String) -> void:
	var sp := SpellSpec.new()
	var data: Dictionary = _cfg.attacks[id].hit
	sp.subject = "ice"
	sp.form = "bolt"
	sp.mass_kg = float(data.mass_kg)*(float(Acts.cfg().shard_k) if Acts.on(a) and not a.memory.hard else 1.0)
	sp.speed_mps = float(data.speed_mps)
	sp.radius_m = 0.062
	sp.damage_kind = "stab"
	sp.power = 0.33
	var travel := from.direction_to(target)*sp.speed_mps
	var executor = a.director.projectiles
	executor._shot(from,travel,sp.radius_m,sp.subject,sp.power,sp,executor._parts(a),0.0,true)
	var shot: Dictionary = executor._shots.back()
	shot.left = float(_cfg.attacks[id].range_m[1])


static func fire(a: Creature) -> void:
	var d = a.director
	var m := a.memory
	var id: String = m.move
	if id=="":
		return
	m.move = ""
	var row: Dictionary = _cfg.attacks[id]
	a.next_attack = a.age+float(row.recover_s)+0.62
	if id!="reflection":
		m.ready[id] = a.age+float(row.cooldown_s)
	match id:
		"reflection":
			_copy(a)
		"mirror_pane":
			m.pane_until = a.age+float(row.active_s)
			d.flash(m.pane_at,Caster.school_color(m.pane),0.41)
		"mirror_step":
			m.step_start = a.age
			m.step_from = a.pos()
			a.kick(a.pos().direction_to(m.step_to)*a.total_mass()*2.6)
		"shard_volley":
			m.wear += float(row.self_cost)
			m.volley = m.fan.duplicate() if m.hard else [-0.79,0.0,0.79]
			m.volley_at = a.age
			if m.hard:
				m.chain_until = a.age+float(row.active_s)+float(row.range_m[1])/float(row.hit.speed_mps)
		"shatter_burst":
			m.wear += float(row.self_cost)
			m.burst_at = a.age
			for i in 18:
				var ray := Vector3.FORWARD.rotated(U,TAU*i/18.0)
				_splinter(a,a.pos()+ray*0.38,a.pos()+ray*4.0,id)
			if a.pos().distance_to(d.player())<4.0 and d.projectiles._ray(a.pos(),d.player()).is_empty():
				d.strike(a,"air",0.30 if d.warded() else 0.62)
		"mirror_shove","staff_strike":
			var p: Vector3 = d.player()
			if p.distance_to(a.pos())>float(row.range_m[1]) or not d.projectiles._ray(a.pos(),p).is_empty():
				return
			if p.distance_to(m.target)>0.94:
				return
			if id=="staff_strike" and d.drawing() and not d.warded():
				d.paper_cut(a,0.62)
				d.cancel()
			else:
				d.strike(a,"earth" if id=="staff_strike" else "air",0.42 if d.warded() else 0.9)


static func tick(a: Creature, dt: float) -> void:
	var m := a.memory
	for limb: String in (m.tuned as Dictionary).keys():
		if not a.active_part(limb):
			m.tuned.erase(limb)      # (what has fallen off rings no more)
	if m.move!="" and a.telegraph<=0.0:
		# Ordinary recoil cannot erase the answer window of an already
		# committed preview. A named counter or silence can cancel it.
		if m.move=="reflection":
			m.copy_at = minf(a.age+0.08,float(m.copy_at))
		m.move = ""
	if m.move=="reflection":
		m.copy_at = a.age+a.telegraph
		m.window_until = m.copy_at+float(m.phrase.size()-1)*float(_cfg.ai.difficulty[m.tier].chain_gap_s)+2.0
	if not m.volley.is_empty() and a.age>=m.volley_at:
		if m.hard:
			var row: Dictionary = m.volley.pop_front()
			_splinter(a,row.origin,row.aim,"shard_volley")
			a.director.projectiles._shots.back().shard_slot = row.slot
		else:
			var dx := float(m.volley.pop_front())
			var side := a.torso.global_basis.x*dx
			var origin := a.pos()+side*0.72+U*0.38
			_splinter(a,origin,m.target+side,"shard_volley")
		m.volley_at = a.age+0.28
	while not m.returns.is_empty() and a.age>=m.returns[0].due:
		_send(a,m.returns.pop_front())
	if m.move!="reflection" and m.cursor<m.phrase.size() and a.age>=m.copy_at:
		_copy(a)
	if Acts.on(a) and int(m.beat) > 0:
		m.goal = (Acts.cfg().parts as Array).size()
	Acts.step(a)
	_press(a)
	_move(a,dt)
	_choose(a)
	if not a.director.yard.headless and a.age>=m.next_draw:
		Art.draw(a)
