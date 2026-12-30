extends RefCounted
## Chapter 8. Only a released spell can be marked. The next step is
## independent of the school order in any free-play trial or head duel.
const Ground := preload("res://scripts/creatures/boss_ground.gd")
const Beats := preload("res://scripts/creatures/boss_beats.gd")
const Life := preload("res://scripts/creatures/boss_life.gd")
const Acts := preload("res://scripts/creatures/exam_acts.gd")
const Art := preload("res://scripts/creatures/lecturer_boss_art.gd")
const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const DATA := "res://data/creatures/bestiary/forgotten_lecturer.json"
const U := Vector3.UP
const CHALK := Color("f4d6d0")
const RED := Color("ff5d58")
const WET := Color("8ad4e7")
const FIRST := ["fire","earth","ice","water","air","lightning","telekinesis","levitation"]
const PAIRS := [["water","earth"],["fire","air"],["lightning","ice"],["telekinesis","water"],
	["fire","shadow"],["air","life"],["earth","necromancy"],["water","psychic"]]
const FINALS := [["ice","lightning"],["water","earth"],["fire","air"],["shadow","psychic"],
	["arcane","levitation"],["lightning","telekinesis"],["fire","life"],["time","earth"]]
const STORY_BEAT := 33
const REPLY_WIND := 1.20
const REPLY_POWER := 0.56
# Bestiary, Forgotten Lecturer, school reactions: rewind written chalk only.
const CHALK_REWIND_S := 1.5
# The books belong to the lecturer's desk in the voxel model. Set the
# desk beside the slate, clear of both the writing and his silhouette.
const DESK_SHIFT := Vector3(2.30,-0.31,0.56)
const DESK_PAUSE := 2.0
const COPY_ANCHORS := Creature.QUEST_PARTS + ["head","mantle","beard","mortarboard","sleeve_left","sleeve_right"]
const PHASE := ["lecture","seminar","examination"]
static var _cfg := {}


static func _values(raw: Dictionary) -> Dictionary:
	var result := {}
	for k in raw:
		var row: Variant = raw[k]
		if row is Dictionary:
			result[k] = row.value if row.has("value") else _values(row)
	return result


static func enter(a: Creature) -> void:
	if _cfg.is_empty():
		_cfg = _values(JSON.parse_string(FileAccess.get_file_as_string(DATA)))
	var d = a.director
	var session: Node = d.yard.get_parent()
	var hard: bool = d.activity=="expert"
	var tier := "hard" if hard else "trials"
	var seed_n := int(session.get_meta(&"slate_attempt",0))
	session.set_meta(&"slate_attempt",seed_n+1)
	var m := a.memory
	m.merge({"lecture":true,"hard":hard,"tier":tier,"stage":0,"goal":int(_cfg.ai.difficulty[tier].lessons),
		"sheet":seed_n+(1 if hard else 0),"last":[],"claimed":[],"asked":[],"lesson":"","subject":"",
		"payload":"","alternate":"","phase":"lecture","start":0.0,"move":"","wind":0.0,
		"mistake":null,"marked":[],"correct":0,"refund":0.0,"flourish":-5.0,"bad_at":-5.0,
		"hourglass":null,"rewind_at":-5.0,"rewind_s":0.0,
		"desk_cast":null,"desk_at":-5.0,"desk_until":-5.0,"lesson_id":0,
		"memory_mode":false,"slate_hits":0,"board_wet":0.0,"slippery":0.0,"veil":0.0,
		"break_at":-5.0,"wet_until":0.0,"plaster_until":0.0,"frozen_until":0.0,"wear":0.0,
		"next_draw":0.0,"pause_until":0.0,"bare_until":0.0,"extra":false,"ready":{},
		"late_at":INF,"pop":false,"shots":[],"lesson_end":-5.0,
		"dust":Vector3.ZERO,"dust_until":0.0,"cloud_r":float(_cfg.attacks.eraser_clap.cloud_r_m),"ram_from":Vector3.ZERO,
		"ram_dir":Vector3.ZERO,"ram_at":-10.0,"ram_hit":false,"ram_stop":5.0,"closing":INF,
		"home":a.home,"body_losses":0.0,"last_chip":-5.0,"copy_ids":[]},true)
	a.next_attack = a.age+1.1
	m.merge({"seat":Vector3.INF,"seat_at":-INF,"moved":false})
	Beats.start(a)
	Art.enter(a)


static func cleanup(a: Creature) -> void:
	var m := a.memory
	m.shots.clear()
	m.erase("reply")
	m.marked.clear()
	m.hourglass = null
	m.desk_cast = null
	m.mistake = null
	if is_instance_valid(m.get("writing")):
		m.writing.queue_free()


static func aim(a: Creature) -> Vector3:
	return a.flesh_at(Vector3(-0.55,0.06,0.48))


static func board(a: Creature) -> Vector3:
	return Art.board_basis(a).origin


static func _phase(a: Creature) -> String:
	return Acts.PHASE[Acts.act(a)] if Acts.on(a) else PHASE[mini(2,a.memory.stage)]


static func _tell(a: Creature, id: String) -> float:
	var m := a.memory
	return float(_cfg.ai.matrix[m.tier][_phase(a)][id])


static func _seconds(a: Creature) -> float:
	var m := a.memory
	var id := "examination" if _phase(a)=="examination" else "chalk_lesson"
	var seconds := _tell(a,"lesson_from_memory" if m.memory_mode else id)*Acts.pace(a)
	if not m.memory_mode:
		if a.age<m.board_wet:
			seconds += 1.5
		if a.age<m.slippery:
			seconds *= 1.30
	if a.age>=m.late_at:
		m.pop = true
		seconds *= float(_cfg.boss.enrage.pop_quiz_k)
	return maxf(float(_cfg.boss.enrage.chalk_floor_s),seconds)


static func _school_pair(a: Creature, pool: Array) -> Array:
	var m := a.memory
	pool = Acts.ask(a,pool)
	for step in pool.size():
		var pair: Array = pool[(int(m.sheet)+step)%pool.size()]
		if not m.last.has(pair[0]) and not m.last.has(pair[1]):
			return pair
	return pool[0]


static func _lesson(a: Creature) -> void:
	var m := a.memory
	m.lesson_id += 1
	m.phase = _phase(a)
	m.hourglass = null
	m.rewind_at = -5.0
	m.rewind_s = 0.0
	m.retry_exam = false
	m.start = a.age
	m.claimed = []
	m.mistake = null
	m.payload = ""
	m.alternate = ""
	match m.phase:
		"lecture":
			var first: Array = Acts.ask(a,FIRST)
			m.subject = first[int(m.sheet)%first.size()]
		"seminar":
			var pair := _school_pair(a,PAIRS)
			m.subject = pair[0]
			m.payload = pair[1]
		"examination":
			var pair := _school_pair(a,FINALS)
			m.subject = pair[0]
			m.alternate = pair[1]
	var again := Acts.again(a)
	if not again.is_empty():
		m.subject = again.subject
		m.payload = again.payload
		m.phase = "seminar" if m.payload != "" else "lecture"
	m.last = [m.subject,m.payload,m.alternate]
	m.lesson = m.subject
	m.start = a.age
	m.wind = _seconds(a)
	m.move = "lesson"
	m.target = a.director.player()
	m.moved = false
	_seat(a)
	# A glancing hit cannot discard an entire legible assignment.
	# Specific counters alter the timer explicitly in hit().
	m.no_interrupt = true
	a.director.warn(a,m.wind)


## Every lesson has a place. He rings one seat on the floor with chalk and strikes the rest of the hall with his ruler until
## the lesson is over: only there is it quiet, and only from there does he hear an answer.
static func _seat(a: Creature) -> void:
	var m := a.memory
	if not is_finite(a.next_attack) or m.hard or m.get("plain",false):   # (his Master keeps to the slate and the hourglass)
		m.seat = Vector3.INF
		return
	var row: Dictionary = Ground.cfg("forgotten_lecturer")
	var ground = Ground.of(a)
	ground.end("ruler")
	var him: Vector3 = Ground._flat(a.director.player())
	var best := him
	var score := -INF
	var far: Array = row.seat_m
	for spot: Array in row.seats:
		var at := Vector3(spot[0],0.0,spot[1])
		var gap := at.distance_to(him)
		var k := -10.0*(maxf(0.0,float(far[0])-gap)+maxf(0.0,gap-float(far[1])))+fmod(absf(at.x*3.7+at.z*5.3+m.sheet*2.9+a.age),3.0)
		if k > score:
			score = k
			best = at
	m.seat = best
	m.seat_at = a.age
	var need: float = Ground.walk_s(a.director,maxf(0.0,best.distance_to(him)-float(row.ruler.r0)*0.5))+0.35
	var h: Dictionary = ground.open(row.ruler,{"at":best,"wait":maxf(0.0,need-float(row.ruler.tell)),"cue":"windup"})
	ground.open(row.mark,{"at":best,"tell":h.tell,"stay":60.0})
	Life.of(a).now("ruler",float(h.tell))
	if Acts.on(a) and m.move == "lesson":
		# (never less time than the way there and one spell take: a hurt leg does not fail an exam)
		_delay_to(a,need+float(Acts.cfg().draw_s))


static func _delay_to(a: Creature, seconds: float) -> void:
	if a.telegraph > 0.0:
		_delay(a,maxf(0.0,seconds-a.telegraph))
	else:
		a.memory.wind = maxf(float(a.memory.wind),seconds)


static func seated(a: Creature, from: Vector3) -> bool:
	var seat: Vector3 = a.memory.seat
	return not seat.is_finite() or Ground._flat(from).distance_to(seat) <= float(Ground.cfg("forgotten_lecturer").ruler.r0)+0.25


static func _rows(a: Creature) -> void:
	var m := a.memory
	if m.move == "lesson":
		# From the second lesson on he makes him change his place in the middle of it.
		var change: Array = Acts.cfg().change_s if Acts.on(a) else Ground.cfg("forgotten_lecturer").change_s
		if m.stage >= 1 and not m.moved and is_finite(a.next_attack) and a.age-float(m.seat_at) > float(change[mini(Acts.act(a) if Acts.on(a) else int(m.stage),change.size()-1)]) \
				and a.telegraph > (0.6 if Acts.on(a) else 2.6) and not a.director.drawing() and not a.director.yard.caster.charged():
			m.moved = true
			_seat(a)
		return
	if m.seat.is_finite():   # (also while his last chalk flies: he needs the floor to step off its line)
		Ground.of(a).end("ruler")
		Ground.of(a).end("seat")
		m.seat = Vector3.INF
	if m.shots.is_empty() and m.move == "":
		Beats.press(a,Acts.act(a) if Acts.on(a) else int(m.stage))


static func _allowed(a: Creature, ev: CastEvent) -> bool:
	if ev.spec==null or ev.spec.form in ["wall","ward"] or ev.spec.backfire \
			or ev.spec.quality==RecognitionResult.Quality.CRUMBLE:
		return false
	var axis := ev.aim_dir.normalized()
	if axis.is_zero_approx():
		return false
	var gate := cos(deg_to_rad(float(_cfg.copy_rules.judge_cone_deg)))
	var points := [aim(a),board(a)]
	if a.memory.alternate!="":
		points.append(Art.side_basis(a).origin)
	for point: Vector3 in points:
		if axis.dot(ev.tip.direction_to(point))>=gate and a.director.projectiles._ray(ev.tip,point).is_empty():
			return true
	return false


static func _answer(a: Creature, ev: CastEvent) -> String:
	var m := a.memory
	var school := ev.spec.subject
	if m.claimed.has(school):
		return ""
	if m.phase=="seminar":
		# A low-confidence mixture can have a runner-up payload. It is
		# not a two-glyph answer. A real chain has a comma and two glyphs.
		if ev.result!=null and ev.result.glyphs.size()!=2:
			return ""
		return school if school==m.subject and ev.spec.payload==m.payload else ""
	if ev.spec.payload!="" or (ev.result!=null and ev.result.glyphs.size()>1):
		return ""
	if school==m.subject or (m.phase=="examination" and school==m.alternate):
		return school
	return ""


static func story(a: Creature) -> bool:
	return a.director.activity=="" and a.director.get_meta(&"story_beat",-1)==STORY_BEAT


## A single optional aid in the story, before the two-glyph final.
## The ordinary answer remains live throughout the desk's interruption.
static func desk_offer(a: Creature) -> bool:
	var m := a.memory
	return m.has("desk_shift") and m.desk_cast==null and m.move=="lesson" and a.telegraph>0.0 \
		and m.stage<2 and not m.memory_mode and a.active_part("desk") and a.age>=m.pause_until


static func _aimed_desk(a: Creature, ev: CastEvent) -> bool:
	var s := ev.spec
	var d = a.director
	if s==null or s.subject!="animation" or s.payload!="" or s.form!="bolt" or s.copies!=1 \
			or s.backfire or s.quality!=RecognitionResult.Quality.CLEAN or s.polarity!=RecognitionResult.Polarity.NORMAL \
			or ev.caster!=d.wizard or ev.slot!=0 or ev.mana_before<=ev.mana_after or ev.fired_at<0.0 \
			or ev.stroke==null or ev.result==null or ev.result.glyphs.size()!=1 or ev.result.echo \
			or not d.caster.events.has(ev) or not desk_offer(a):
		return false
	var end := ev.tip + ev.aim_dir.normalized()*(ev.tip.distance_to(a.pos())+5.0)
	var hit: Dictionary = d.projectiles.raycast(ev.tip,end)
	return hit.get("actor")==a and hit.get("part")=="desk"


## Aimed is not the same as landed. A fresh wall or a moving desk can
## intercept the bolt. Unlock the hint again once that exact shot is gone.
static func _desk_flight(a: Creature) -> void:
	var m := a.memory
	if m.desk_cast==null or m.desk_at>=0.0:
		return
	var flights = a.director.projectiles
	for shot: Dictionary in flights._shots:
		if not shot.enemy and flights.event_for(shot.id)==m.desk_cast:
			return
	m.desk_cast = null


static func _desk_shove(a: Creature) -> void:
	var m := a.memory
	if m.desk_at>=0.0 or m.desk_lesson!=m.lesson_id or a.last_part!="desk" or m.move!="lesson" \
			or a.telegraph<=0.0 or m.memory_mode or not story(a):
		return
	# Include the ordinary impact falter in the two-second budget.
	var falter := 0.0
	if a.rx!=null and a.rx.falter_t0==a.rx.now and a.rx.tell_seen==a.telegraph:
		falter = minf(a.rx.tell_delay,CreatureReactData.f("rock_delay_s"))
	m.desk_at = a.age
	m.desk_until = a.age+DESK_PAUSE-falter
	m.desk_anchor = a.torso.global_transform
	m.slate_frame = m.desk_anchor
	# Move the real jointed teacher. His wheels stay put while the open
	# books shove him away. Neither a wall nor his rig can be bypassed.
	var away := -a.torso.global_basis.x.slide(U).normalized()
	m.desk_away = away
	a.kick(away*a.total_mass()*2.8)
	a.director.cue(a,"weakness")


## A local gust shakes chalk loose, a wash settles it. A distant or
## failed cast never grants a free clean slate.
static func _clean(a: Creature, ev: CastEvent) -> void:
	var s := ev.spec
	var m := a.memory
	if s==null or s.backfire or s.quality==RecognitionResult.Quality.CRUMBLE:
		return
	if s.form!="nova" and s.subject not in ["water","air"] and s.payload not in ["water","air"]:
		return
	var d = a.director
	var point: Vector3 = m.dust+U
	if (ev.tip-point).slide(U).length()>m.cloud_r or not d.projectiles._ray(ev.tip,point).is_empty():
		return
	m.dust_until = 0.0
	m.chain_until = minf(a.age+0.22,float(m.get("chain_until",0.0)))
	d.disrupt("ink",0.0)
	d.flash(point,WET if "water" in [s.subject,s.payload] else CHALK,0.68)


## An intentional board shot in Master, once per assignment. The judge's
## usual cone includes the teacher and the hanging glyph. Neither is slate.
## This trace admits the shot for flight; only its own swept impact can pay off.
static func _aimed_hourglass(a: Creature, ev: CastEvent) -> bool:
	var m := a.memory
	var s := ev.spec
	if not m.hard or m.hourglass!=null or m.rewind_at>=0.0 or "time" in m.last:
		return false
	if s.subject!="time" or s.payload!="" or s.form!="bolt" or s.copies!=1 \
			or s.quality!=RecognitionResult.Quality.CLEAN or ev.mana_before<=ev.mana_after:
		return false
	var end := ev.tip+ev.aim_dir.normalized()*(ev.tip.distance_to(board(a))+3.0)
	var hit: Dictionary = a.director.projectiles.raycast(ev.tip,end)
	return hit.get("actor")==a and hit.get("part")=="slate"


## Called by the director between committing a release and launching it.
## Null means the board physically caught it. No cast is duplicated.
static func judged(d: CreatureDirector, ev: CastEvent) -> CastEvent:
	if ev==null or d.active.is_empty() or d.yard.name!="LectureHall":
		return ev
	var a: Creature = d.active[0]
	if not is_instance_valid(a) or not a.alive or not a.memory.has("lecture"):
		return ev
	var m := a.memory
	if m.marked.has(ev):
		return null
	if m.hard and a.age<m.dust_until:
		_clean(a,ev)
	# The bookshelf is outside the answer cone at close range. Authorise
	# flight only. The original projectile must reach the actual books.
	if _aimed_desk(a,ev):
		m.desk_cast = ev
		m.desk_lesson = m.lesson_id
		m.marked.append(ev)
		if m.marked.size()>20:
			m.marked.pop_front()
		return ev
	if m.move!="lesson" or a.telegraph<=0.0 or a.age<m.pause_until or not _allowed(a,ev):
		return ev
	if not seated(a,d.player()):
		d.flash(board(a),RED,0.35)   # (he does not hear those who stand about)
		return ev
	var answer := _answer(a,ev)
	m.marked.append(ev)
	if m.marked.size()>20:
		m.marked.pop_front()
	if answer=="":
		if m.memory_mode:
			return ev
		if _aimed_hourglass(a,ev):
			m.hourglass = ev
			return ev
		m.move = "red_correction"
		m.mistake = ev
		m.target = d.player()
		m.bad_at = a.age
		m.wind = _tell(a,"red_correction")
		d.warn(a,m.wind)
		d.flash(board(a),RED,0.60)
		return null
	var power := float(_cfg.attacks.chalk_lesson.stolen_power_k)
	var shot := Kit.copy_cast(ev,power)
	shot.lock_point = aim(a)
	if story(a):
		m.copy_anchors = COPY_ANCHORS
		shot.lock_point = a.flesh_at(Vector3(-0.55,-0.39,0.48))
	shot.aim_dir = shot.tip.direction_to(shot.lock_point)
	shot.aim_fn = ev.aim_fn
	shot.held_fn = ev.held_fn
	# Refund the mana actually taken. Blood and focus are separate.
	var paid := maxf(0.0,ev.mana_before-ev.mana_after)
	d.caster.pool.mana = minf(Tuning.f("mana.max"),d.caster.pool.mana+paid)
	m.refund += paid
	m.claimed.append(answer)
	m.flourish = a.age
	m.target = d.player()
	m.wear = 0.0
	m.copy_ids.append(shot)
	d.flash(board(a),CHALK,0.71)
	d.cue(a,"weakness")
	Acts.learnt(a)
	if Acts.on(a) and Acts.act(a) == Acts.MEMORY and m.claimed.size() == 1:
		# One of two is right: the other, from another seat.
		m.lesson = m.alternate if answer==m.subject else m.subject
		_seat(a)
		return shot
	if m.phase=="examination" and story(a) and m.claimed.size()==1:
		# Answering cancels exactly one glyph. Fix the other one's lane
		# now, before either the stolen spell or a sidestep moves a body.
		m.lesson = m.alternate if answer==m.subject else m.subject
		var face := Art.side_basis(a) if m.lesson==m.alternate else Art.board_basis(a)
		m.reply_face = face.translated_local(Vector3.BACK*(0.0 if m.lesson==m.alternate else 0.21))
		m.origin = m.reply_face*Vector3(0.0,0.0,0.12)
		m.move = "last_chalk"
		m.no_interrupt = true
		m.wind = REPLY_WIND
		m.start = a.age
		d.warn(a,m.wind)
		return shot
	m.correct += 1
	m.stage += 1
	if m.stage>=m.goal:
		# Leave the live shot in flight so the finishing blow actually
		# lands. A field, or the vestige of a moving target, may miss.
		m.move = "stolen"
		m.no_interrupt = true
		m.closing = a.age+1.25
		a.telegraph = 0.0
		return shot
	if m.stage==2:
		m.late_at = a.age+float(_cfg.boss.enrage.pop_quiz_after_s)
	if m.phase=="examination" and m.claimed.size()==1 and not Acts.on(a):
		# Master: keep the other glyph live on the same clock. Its
		# companion is already yours and can no longer fire at you.
		m.lesson = m.alternate if answer==m.subject else m.subject
	else:
		_rest(a)
	return shot


static func _rest(a: Creature) -> void:
	var m := a.memory
	m.move = ""
	m.lesson = ""
	m.no_interrupt = false
	m.mistake = null
	m.extra = true
	m.lesson_end = a.age
	a.telegraph = 0.0
	a.next_attack = a.age+float(_cfg.attacks.chalk_lesson.recover_s)


static func _delay(a: Creature, seconds: float) -> void:
	if a.memory.move=="lesson":
		a.telegraph += seconds
		a.memory.wind += seconds


static func _start_over(a: Creature) -> void:
	var m := a.memory
	if m.move=="lesson":
		m.wind = _seconds(a)
		a.telegraph = m.wind
		m.start = a.age
		dust_off(a)


static func dust_off(a: Creature) -> void:
	a.memory.dust_until = 0.0
	a.director.flash(board(a),CHALK,0.49)


static func _break_board(a: Creature) -> void:
	var m := a.memory
	if m.memory_mode:
		return
	m.memory_mode = true
	m.hourglass = null
	m.break_at = a.age
	m.ram_at = -10.0
	m.mistake = null
	if m.move in ["red_correction","easel_ram"]:
		_rest(a)
	elif m.move=="lesson":
		m.wind = _seconds(a)
		a.telegraph = m.wind
		m.start = a.age
	# Retire the exact slate cells from the rig and the spell trace;
	# breaking the board cannot take the teacher's body with it.
	var stone := []
	for key: Vector3i in a.visual.cells:
		if a.visual.part_name_at(key) in ["slate","easel"]:
			stone.append(key)
	a.erase_cells(stone)
	a.director.flash(board(a),CHALK,1.28)


static func hit(a: Creature, school: String, at: Vector3, payload: String) -> void:
	var m := a.memory
	var original: CastEvent = a.director.projectiles.event_for(a.last_spell_id)
	if original!=null and m.copy_ids.has(original):
		# The stolen spell already scored. Its physical blow and chips
		# still happened, but it cannot mark a second lesson.
		if m.move=="stolen" and original==m.copy_ids.back():
			a.director.defeat(a)
		return
	if m.move in ["stolen","last_chalk","last_flight"]:
		return
	if original!=null and original==m.desk_cast:
		_desk_shove(a)
		return
	if original!=null and original==m.hourglass:
		if m.move=="lesson" and a.telegraph>0.0 and not m.memory_mode and a.last_part=="slate" \
				and school=="time" and payload=="" and m.rewind_at<0.0:
			# Preserve the lesson duration, the two exam claims and the enrage
			# deadline. A very early hit cannot bank unwritten seconds.
			# CreatureReact processes this same physical contact first. Count
			# its ordinary falter inside the budget, never on top of it.
			var before := a.telegraph
			var rx := a.rx
			if rx!=null and rx.falter_t0==rx.now and rx.tell_seen==a.telegraph:
				before -= minf(rx.tell_delay,CreatureReactData.f("rock_delay_s"))
			m.rewind_s = clampf(float(m.wind)-before,0.0,CHALK_REWIND_S)
			m.rewind_at = a.age
			a.telegraph = before+float(m.rewind_s)
			a.director.cue(a,"weakness")
			return
	var pair := [school,payload]
	var slate: bool = not m.memory_mode and a.last_part in ["slate","desk","easel"]
	if "water" in pair:
		m.wet_until = a.age+float(_cfg.body.wear.wet_s)
		m.dust_until = 0.0
		if slate:
			if m.board_wet<=a.age:
				_delay(a,1.5)
			m.board_wet = a.age+6.0
	if "ice" in pair:
		m.frozen_until = a.age+4.0
		if slate:
			if m.slippery<=a.age:
				_delay(a,a.telegraph*0.30)
			m.slippery = a.age+4.0
	if "air" in pair:
		m.dust_until = 0.0
		if (slate or m.memory_mode) and m.move=="lesson" and a.telegraph>0.45*m.wind:
			_start_over(a)
	if "earth" in pair or "metal" in pair or "sound" in pair:
		if slate:
			m.slate_hits += 1
			a.director.flash(at,CHALK,0.46)
			if m.slate_hits>=2:
				_break_board(a)
			return
		if m.memory_mode:
			_start_over(a)
	if "telekinesis" in pair:
		m.bare_until = a.age+6.0
		m.pause_until = a.age+2.0
	elif "metal" in pair or "lightning" in pair:
		m.bare_until = a.age+(6.0 if "metal" in pair else 2.0)
	if "levitation" in pair:
		m.pause_until = a.age+3.0
	if "psychic" in pair and m.move=="lesson":
		m.sheet += 1
		_rest(a)
		m.extra = false
		a.next_attack = a.age+1.0
	if "shadow" in pair and slate:
		m.veil = a.age+3.0
	if "fire" in pair and a.age<m.wet_until:
		m.plaster_until = a.age+6.0
		m.wet_until = 0.0
	if slate or school in ["life","necromancy"]:
		return
	var k := 1.5 if a.age<m.wet_until else (1.2 if "air" in pair else 1.0)
	if "fire" in pair:
		k *= 0.6 if a.age<m.plaster_until else 0.5
	if a.age<m.frozen_until and a.age<m.wet_until and "earth" in pair:
		k *= 2.0
	m.last_chip = a.age
	var body := maxf(1.0,float(a._whole_cells)-float(a._stock.get("slate",0))-float(a._stock.get("proof",0))-float(a._stock.get("easel",0)))
	var lost := a.last_wear*k/body
	m.wear += lost
	m.body_losses += lost
	if Acts.on(a) and Acts.act(a) != Acts.FINAL:
		m.body_losses = minf(m.body_losses,float(_cfg.body.wear.lost_dead)*0.9)   # (he does not leave in the middle of the year)
	if m.body_losses>=float(_cfg.body.wear.lost_dead):
		a.director.defeat(a)
		return
	if m.wear>=float(_cfg.body.wear.step_lost):
		m.wear = 0.0
		if Acts.on(a):
			# Chipped, he breaks the lesson off and asks another. Only an answer takes him on.
			m.flourish = a.age
			if m.move != "":
				_rest(a)
			return
		m.stage += 1
		m.flourish = a.age
		if m.stage>=m.goal:
			a.director.defeat(a)
		else:
			_rest(a)


static func _available(a: Creature, id: String, gap: float) -> bool:
	return a.age>=float(a.memory.ready.get(id,0.0)) and gap<=float(_cfg.attacks[id].range_m[1])


static func _warn(a: Creature, id: String) -> void:
	var m := a.memory
	m.move = id
	m.start = a.age
	m.wind = _tell(a,id)
	m.target = a.director.player()
	m.ready[id] = a.age+float(_cfg.attacks[id].cooldown_s)
	if id=="eraser_clap":
		m.dust = Vector3(m.target.x,0.09,m.target.z)
	if id=="chalk_stub" and m.hard:
		var origin := aim(a)
		var side := origin.direction_to(m.target).cross(U).normalized()
		m.stubs = []
		for n in (3 if m.stage>=1 else 1):
			var point: Vector3 = m.target+side*float([0.0,-0.64,0.64][n])
			var flight := origin.distance_to(point)/float(_cfg.attacks[id].hit.speed_mps)
			m.stubs.append({"origin":origin,"target":point,"stub":true,"flight":flight})
	if id=="easel_ram":
		var at := a.pos()
		var axis: Vector3 = (m.target-at).slide(U).normalized()
		var reach := float(_cfg.attacks.easel_ram.range_m[1])
		var cover: Dictionary = a.director.projectiles._ray(at,at+axis*reach)
		m.ram_stop = reach if cover.is_empty() else maxf(0.0,at.distance_to(cover.position)-0.8)
		m.ram_from = at
		m.ram_dir = axis
	a.director.warn(a,m.wind)


static func _choose(a: Creature) -> void:
	var m := a.memory
	if m.move!="" or a.age<a.next_attack or not m.shots.is_empty() or a.age<m.pause_until:
		return
	var hazard = a.director.challenge
	if hazard!=null and hazard.phase in ["tell","fire"]:
		return
	if m.extra:
		m.extra = false
		var gap := a.pos().distance_to(a.director.player())
		if a.age>=m.bare_until and _available(a,"pointer_rap",gap):
			_warn(a,"pointer_rap")
			return
		if m.stage>=1 and not m.memory_mode and _available(a,"easel_ram",gap):
			_warn(a,"easel_ram")
			return
		if m.stage>=2 and _available(a,"eraser_clap",gap) and a.age>=m.wet_until:
			_warn(a,"eraser_clap")
			return
		if _available(a,"chalk_stub",gap):
			_warn(a,"chalk_stub")
			return
	_lesson(a)


static func _stub(a: Creature, origin: Vector3, target: Vector3) -> void:
	var spec := SpellSpec.new()
	var data: Dictionary = _cfg.attacks.chalk_stub.hit
	spec.subject = "earth"
	spec.form = "bolt"
	spec.mass_kg = float(data.mass_kg)
	spec.speed_mps = float(data.speed_mps)
	spec.radius_m = 0.055
	spec.damage_kind = "blunt"
	spec.power = 0.24
	var executor = a.director.projectiles
	var velocity := origin.direction_to(target)*spec.speed_mps
	executor._shot(origin,velocity,spec.radius_m,spec.subject,spec.power,spec,executor._parts(a),1.0,true)
	executor._shots.back().left = float(_cfg.attacks.chalk_stub.range_m[1])


static func _launch(a: Creature) -> void:
	var m := a.memory
	while not m.shots.is_empty() and m.shots[0].due<=a.age:
		var row: Dictionary = m.shots.pop_front()
		if row.has("stub"):
			_stub(a,row.origin,row.target)
		else:
			a.director.shoot_from(a,row.origin,row.school,row.target,0.82,row.payload)
		a.director.flash(row.origin,CHALK,0.24)


static func _return_lesson(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var origin := board(a)
	var delay := 0.0
	if m.mistake!=null and not m.memory_mode:
		var wrong := Kit.copy_cast(m.mistake,1.0)
		if wrong.spec.form=="beam":
			wrong.spec.duration_s = minf(1.0,wrong.spec.duration_s)
		d.projectiles.replay(a,wrong,m.target,origin)
		d.flash(origin,RED,0.83)
		delay += 0.45
	if m.subject not in m.claimed:
		m.shots.append({"due":a.age+delay,"origin":origin,"school":m.subject,"payload":m.payload,"target":m.target})
		delay += 0.35
	if m.alternate!="" and m.alternate not in m.claimed:
		m.shots.append({"due":a.age+delay,"origin":Art.side_basis(a).origin,
			"school":m.alternate,"payload":"","target":m.target})
	_launch(a)
	m.sheet += 1
	_rest(a)


static func fire(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	var id := str(m.move)
	if id=="":
		return
	if id=="last_chalk":
		m.move = "last_flight"
		m.reply = d.projectiles.hostile_from(a,m.origin,m.lesson,m.target,REPLY_POWER)
		if not m.reply.is_empty():
			m.reply.left = m.origin.distance_to(m.target)+1.6
		d.flash(m.origin,RED,0.41)
		return
	if id in ["lesson","red_correction"]:
		_return_lesson(a)
		return
	var at := a.pos()
	var recover := float(_cfg.attacks[id].recover_s)
	match id:
		"pointer_rap":
			if a.age>=m.bare_until and at.distance_to(d.player())<=float(_cfg.attacks[id].range_m[1]) \
					and d.projectiles._ray(at,d.player()).is_empty():
				d.paper_cut(a,0.36)
				if not d.warded():
					d.cancel()
		"chalk_stub":
			if m.hard:
				for n in m.stubs.size():
					var row: Dictionary = m.stubs[n]
					row.due = a.age+0.18*n
					m.shots.append(row)
					m.chain_until = row.due+row.flight
			else:
				var origin := aim(a)
				var side := origin.direction_to(m.target).cross(U).normalized()
				for n in (3 if m.stage>=1 else 1):
					var offset := [0.0,-0.64,0.64]
					m.shots.append({"due":a.age+0.18*n,"origin":origin,"stub":true,
						"target":m.target+side*offset[n]})
			_launch(a)
			recover += 0.36
		"eraser_clap":
			if a.age>=m.wet_until and d.projectiles._ray(at,m.dust+U).is_empty():
				m.dust_until = a.age+float(_cfg.attacks[id].active_s)
				if m.hard:
					m.chain_until = m.dust_until
				d.flash(m.dust+U,CHALK,1.0)
		"easel_ram":
			m.ram_at = a.age
			m.ram_hit = false
			recover += float(_cfg.attacks[id].active_s)
			if m.hard:
				m.chain_until = a.age+float(_cfg.attacks[id].active_s)
	m.move = ""
	a.next_attack = a.age+recover


static func _drive(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	var age := a.age-float(m.ram_at)
	var target: Vector3 = m.home
	var speed := 2.2
	var face: Vector3 = d.player()
	if m.has("slate_frame"):
		var elapsed: float = a.age-m.desk_at
		var pin: Transform3D = m.desk_anchor
		var settle := smoothstep(1.42,DESK_PAUSE,elapsed)
		m.slate_frame = pin.interpolate_with(a.torso.global_transform,settle)
		if elapsed>=DESK_PAUSE:
			m.erase("slate_frame")
		elif m.move=="lesson":
			var shove := 1.0-smoothstep(0.66,1.35,elapsed)
			target = pin.origin+m.desk_away*shove+U*0.16*sin(shove*PI)
			face = a.pos()+pin.basis.z
			a.seek(target,2.8,dt)
			a.face(face,dt)
			return
	if age<float(_cfg.attacks.easel_ram.active_s) and not m.memory_mode:
		speed = float(_cfg.attacks.easel_ram.hit.speed_mps)
		if m.hard:
			# A wall raised after the warning can still stop this rush.
			# Probe ahead only. Newly raised stone behind him cannot
			# drag the easel backwards or restart an interrupted ram.
			var along: float = maxf(0.0,(a.pos()-m.ram_from).dot(m.ram_dir))
			if along<m.ram_stop:
				var from: Vector3 = m.ram_from+m.ram_dir*along
				var wall: Dictionary = d.projectiles._ray(from,m.ram_from+m.ram_dir*m.ram_stop)
				if not wall.is_empty():
					m.ram_stop = along+maxf(0.0,from.distance_to(wall.position)-0.8)
			if along>=m.ram_stop-0.04:
				speed = 0.0
				m.ram_hit = true
		target = m.ram_from+m.ram_dir*minf(m.ram_stop,speed*age+0.65)
		face = a.pos()+m.ram_dir
		if not m.ram_hit and a.pos().distance_to(d.player())<1.52 and d.projectiles._ray(a.pos(),d.player()).is_empty():
			m.ram_hit = true
			d.strike_at(a.pos(),"earth",1.08)
	elif m.move!="":
		target = a.pos()
		if m.move=="easel_ram":
			face = a.pos()+m.ram_dir
		# Steady the actual easel and lettering while a glyph is active.
		target.y = m.home.y
	a.seek(target,speed,dt)
	a.face(face,dt)


## Wait for the same swept projectile that deals the damage. Cover,
## a miss or a frontal Ward all count. An unrelated hit cannot fail it.
static func _finish_exam(a: Creature) -> void:
	var m := a.memory
	var d = a.director
	if d.projectiles._shots.has(m.reply):
		return
	var failed: bool = m.reply.is_empty() or bool(m.reply.get("landed",false))
	m.erase("reply")
	if failed:
		m.retry_exam = true
		m.bad_at = a.age
		m.sheet += 1
		m.late_at = a.age+float(_cfg.boss.enrage.pop_quiz_after_s)
		m.pop = false
		_rest(a)
		m.extra = false
		d.flash(board(a),RED,0.48)
		return
	m.correct += 1
	m.stage += 1
	m.move = "stolen"
	d.defeat(a)


static func tick(a: Creature, dt: float) -> void:
	var m := a.memory
	var d = a.director
	if m.move=="last_flight":
		_finish_exam(a)
		if a.alive and not d.yard.headless:
			Art.draw(a)
		return
	if m.move=="stolen":
		if a.age>=m.closing:
			d.defeat(a)
		elif not d.yard.headless:
			Art.draw(a)
		return
	if Acts.on(a) and int(m.beat) > 0:
		m.goal = (Acts.cfg().parts as Array).size()
	if m.move!="" and a.telegraph<=0.0:
		m.no_interrupt = false
		m.move = ""
		a.next_attack = a.age+0.55
	if not m.has("desk_shift") and story(a) and d.caster.symbols.has(d.glyph("animation")):
		m.desk_shift = DESK_SHIFT
	if m.has("desk_shift"):
		_desk_flight(a)
	if m.move=="lesson" and (a.age<m.pause_until or a.age<m.desk_until):
		a.telegraph += dt
		m.start += dt
	if a.age-m.last_chip>1.0 and a.age>=m.wet_until:
		var recovery := dt*float(_cfg.body.wear.reform_per_s)
		m.wear = maxf(0.0,m.wear-recovery)
		m.body_losses = maxf(0.0,m.body_losses-recovery)
	if a.age<m.dust_until and not d.warded() and (d.player()-m.dust).slide(U).length()<float(_cfg.attacks.eraser_clap.cloud_r_m):
		d.disrupt("ink",0.18,float(_cfg.attacks.eraser_clap.smudge))
	_launch(a)
	_rows(a)
	_drive(a,dt)
	_choose(a)
	if not d.yard.headless and a.age>=m.next_draw:
		Art.draw(a)
		m.next_draw = a.age+1.0/45.0
