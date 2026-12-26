extends DuelBot
## Offline final exam. Ordinary duelists still attach through DuelBot.
## This seat inherits its steering, aim, injuries and releases, with a
## round-specific syllabus and one extra, symmetric input under Ward.
const Plan := preload("res://scripts/duel/bot/rector_brain.gd")
const Reader := preload("res://scripts/duel/bot/rector_eyes.gd")
const Counters := preload("res://scripts/duel/rector_counter.gd")
const Summons := preload("res://scripts/duel/rector_summons.gd")
var plan: Plan
var counters: Counters
var exam := 1
var theme := ""
var difficulty := ""
var _pending_mark := 0
var _counter := {}
var _pillar := Vector3.INF
var _counter_pen: StrokeSynth
var _first := true
var _allow_after := 0.0


static func join(room: Courtyard, w: Wizard, rs: int, round_i: int, level: String) -> DuelBot:
	var bot = load("res://scripts/duel/bot/rector.gd").new()
	bot._prepare(room,w,rs,round_i,level)
	return bot


func _prepare(room: Courtyard, w: Wizard, rs: int, round_i: int, level: String) -> void:
	court = room
	wizard = w
	name = "Rector"
	seed_value = rs
	difficulty = level if Plan.LEVEL.has(level) else "trials"
	tier = Plan.LEVEL[difficulty]
	exam = clampi(round_i,1,3)
	theme = Plan.THEMES[exam-1]
	cam = MagisterCam.attach(w,false)
	cam.frame_clock = true
	input = CasterInput.attach(w,cam,false)
	input.human = false
	input.frame_clock = true
	input.capture_mouse = false
	input.tremor_seed = rs
	caster = Caster.attach(input)
	caster.draw_then_aim = true
	caster.forms_allowed = Tuning.arr("duel.forms").duplicate()
	var seats := [room.casting,caster]
	for cs: Caster in seats:
		cs.symbols = GlyphShapes.all_symbols()
		if exam==3:
			for glyph: String in cs.symbols:
				var school := GlyphBank.school_of(glyph)
				if school!="" and not cs.ctx.mastered.has(school):
					cs.ctx.mastered.append(school)
	var sd := hash([rs,w.slot])
	var row := Plan.profile(difficulty)
	plan = Plan.new(row,sd,exam,difficulty)
	brain = plan
	eyes = Reader.new(row.reaction_s,Plan.schools(exam),Plan.data().ai.counter.tell_frac)
	hand = BotHand.new(hash([sd,"pen"]))
	_counter_pen = StrokeSynth.new(hash([sd,"chalk"]))
	_profiles = Tuning.value("combo.duel_profiles")
	_review_s = Tuning.f("hud.reticle_morph_s")/float(row.speed_k)
	room.add_child(self)
	counters = Counters.new()
	counters.name = "ExamCounters"
	add_child(counters)
	counters.setup(room,seats)
	counters.deflected.connect(_deflected)
	if exam==3:
		Summons.attach(room,seats)


func _deflected(slot: int, school: String, point: Vector3) -> void:
	_note("deflect",{"slot":slot,"school":school,"at":point})


func _physics_process(dt: float) -> void:
	if _first and input.holds.is_empty():
		_first = false
		_allow_after = clock+(1.15 if exam==1 else 0.64)
		_next_attack = _allow_after
	# Keep pressing in a genuine contest. Free fire retains its normal
	# duration and neither hand can outlast its charge or mana.
	if input.fire_held and input.beam_circle.is_valid():
		_beam_end += dt
	super._physics_process(dt)
	if input.drawing and is_instance_valid(input.trace):
		_present(input.trace)
	if not counters.pens[1].is_empty():
		_present(counters.pens[1].trace)


## Only the visible line changes, never pen samples or spell power.
func _present(trace: WandTrace) -> void:
	var pupil := court.magister
	if not is_instance_valid(pupil) or trace.pts.size()<4:
		return
	var box := Rect2(trace.pts[0],Vector2.ZERO)
	for p in trace.pts:
		box = box.expand(p)
	var extent := maxf(box.size.x,box.size.y)
	if extent<0.065*get_viewport().get_visible_rect().size.y:
		return
	var depth := minf(14.5,pupil.global_position.distance_to(trace.global_position))
	var goal := 2.0*tan(deg_to_rad(pupil.fov*0.5))*depth*float(Plan.data().encounter.glyph_read_frac)
	var boost := clampf(goal/maxf(0.025,extent*trace.m_per_px),1.0,5.0)
	trace.scale = Vector3(1.0,1.0,1.0)*boost


func _note(what: String, info := {}) -> void:
	if what=="draw" and hand.path!=null:
		var length := maxf(0.001,hand.path.duration())
		var minimum := float(_intent.minimum)
		var peak := minimum
		if _intent.feint:
			hand.feint_at = length*0.68
			peak = minimum/0.68
		hand.stretch = maxf(hand.stretch,peak/length)
		info["minimum"] = minimum
		info["kind"] = _intent.kind
		if exam==3 and _intent.kind=="structure_break":
			_pillar = _column()
	if what in ["fire","cancel"]:
		_pillar = Vector3.INF
	super._note(what,info)


func _column() -> Vector3:
	var best := Vector3.INF
	var dist := INF
	if not _last_pos.is_finite():
		return best
	for post: Breakable in court.columns:
		if not is_instance_valid(post) or post.broken:
			continue
		var foot := post.global_position+Vector3.UP*0.82
		var near := foot.distance_to(_last_pos)
		if near<dist and cam.is_position_in_frustum(foot):
			best = foot
			dist = near
	return best


func _start_answer(symbol: String, foe: Dictionary, me: Dictionary) -> bool:
	if symbol=="" or input.charged() or input.fire_held or me.down or me.airborne:
		return false
	var ward := DuelWard.of(wizard)
	if ward==null or ward.sealed or ward.need_press or ward.hp<=0.0 or input.wand_hand()<0:
		return false
	if brain.rng.randf()>=float(brain.rank.counter_chance):
		return false
	if hand.path!=null:
		if input.drawing:
			input.cancel("button")
		hand.advance(input)
		_note("cancel")
	if not ward.can_raise():
		return false
	if _ward_button<0:
		_ward_button = 1-input.wand_hand()
		input.press(_ward_button)
	_ward_end = clock+2.74
	_next_attack = _ward_end
	_counter = {"symbol":symbol,"commit":clock,"seen":foe.visible_at,"cursor":1,"started":false}
	_note("counter",{"symbol":symbol,"seen_at":foe.visible_at,"source":foe.glyph})
	return true


func _stop_answer(armed: bool) -> void:
	if not counters.pens[1].is_empty():
		counters.end(1,true)
	_counter = {}
	_ward_end = clock+(Tuning.f("defense.counter_window_s") if armed else 0.06)
	_next_attack = _ward_end+0.14


func _write_answer(foe: Dictionary) -> void:
	if not _counter.started:
		if not counters.begin(1):
			if clock-_counter.commit>0.09:
				_stop_answer(false)
			return
		_counter.started = true
		_counter.at = clock
		_counter.path = _counter_pen.draw({"symbol":_counter.symbol,"ending":"burst","events":true,
			"size":0.24,"speed":1.45,"noise":brain.rank.noise,"hand":input.wand_hand(),
			"screen":get_viewport().get_visible_rect().size,"hz":Engine.physics_ticks_per_second})
	if counters.pens[1].is_empty():
		_stop_answer(false)
		return
	var path: Stroke = _counter.path
	var elapsed := clock-float(_counter.at)
	var duration := float(brain.rank.counter_draw_s)
	# Hold the final stroke while the visible orb waits. A feint,
	# a changed aim or an obscured hand may waste the entire effort.
	var wait: bool = not foe.is_empty() and not foe.orb.is_empty() and elapsed<1.64
	var advance := minf(0.94 if wait else 1.0,elapsed/duration)*path.duration()
	while _counter.cursor<path.size() and path.times[_counter.cursor]<=advance+0.00001:
		var i := int(_counter.cursor)
		counters.draw(1,path.points[i]-path.points[i-1])
		_counter.cursor += 1
	if _counter.cursor==path.size() and elapsed>=duration:
		var read := counters.end(1)
		_note("counter_end",{"symbol":_counter.symbol,"read":read,"duration":elapsed})
		_stop_answer(read!="")


func _answer(me: Dictionary, foe: Dictionary) -> void:
	if not _counter.is_empty():
		_write_answer(foe)
		return
	if not foe.is_empty():
		plan.pressure = not foe.orb.is_empty()
		if foe.has("mark") and _pending_mark!=foe.mark:
			_pending_mark = foe.mark
			var answer := plan.observe_school(foe.glyph)
			if exam>=2 and _start_answer(answer,foe,me):
				return
		if _pillar.is_finite() and input.charged() and caster.charge.form=="bolt":
			# A fresh sighting is owned by this delayed tick. Keep the
			# last visible player track separate from the structure target.
			foe.pos = _pillar
			foe.vel = Vector3.ZERO
			foe.head = _pillar
			foe.arm = _pillar
		if exam==3 and input.charged() and _intent.get("kind","")=="held_orb" and foe.drawing and not foe.ward:
			_fire_at = minf(_fire_at,caster.charge.t0-caster.clock+clock+0.38)
	super._answer(me,foe)
