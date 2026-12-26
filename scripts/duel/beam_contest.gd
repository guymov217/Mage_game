extends Node
## The two channels collide in the air. Neither can hit through the join.
## The normal hand, mana drain, follow speed and contact windows stay live.
const Circle := preload("res://scripts/duel/beam_circle.gd")
const Art := preload("res://scripts/duel/beam_meeting.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const Mist := preload("res://scripts/ordan/vfx/mixed_fx.gd")
const LESSON := {"lightning":"water","metal":"earth","shadow":"telekinesis","life":"ice","arcane":"fire"}
const SCHOOLS := ["water","fire","ice","earth","air","telekinesis"]
const LIMIT := 0.34
var m: DuelMatch
var court: Courtyard
var channel: Array[BeamFx] = [null,null]
var hands := [Circle.new(),Circle.new()]
var pulse := [-2.0,-2.0]
var strokes := [0,0]
var center := Vector3.INF
var drift := 0.0
var pressure := 0.0
var age := 0.0
var turns := 0
var joins := 0
var result := ""
var winner := -1
var shove := 0.0
var steam := {}
var fog: VoxelShape
var art: Art
var subject := ""
var _clock := 0.0
var _schools: Array[String] = []


class Teacher extends BotBrain:
	var glyph := ""
	func footwork(distance: float, covered: bool) -> Vector2:
		return super.footwork(distance,true) if covered else Vector2.ZERO

	func aim_error() -> Vector2:
		return Vector2.ZERO

	func defend(_me: Dictionary, _threat: String) -> String:
		return ""

	func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
		# Wait for the orb the rival can actually see, never the player's spec.
		if me.down or me.mana < 20 or foe.is_empty() or foe.orb.is_empty() or glyph not in symbols:
			return {}
		return {"symbols":[glyph],"ending":"beam","size":0.23,"speed":1.35,"noise":0.0,
			"delay":0.46,"charge_s":0.0,"beam_hold_s":0.57,"feint":false,
			"echo":false,"arm":false,"high":false}


static func attach(duel: DuelMatch) -> void:
	if duel.networked or duel.bot==null or duel.opts.players!=2 or duel.opts.party or duel.opts.coop \
			or duel.opts.get("ranked",false) or duel.opts.get("cup",false):
		return
	var contest := new()
	contest.name = "BeamContest"
	contest.m = duel
	contest.court = duel.court
	var spells := duel.court.get_node("DuelSpells") as DuelSpells
	spells.add_child(contest)
	spells.released.connect(contest._offer)
	if not duel.rector:
		var old := duel.bot.brain
		var tactic := Teacher.new(old.rank.duplicate(),old.rules.duplicate(),duel.bot.seed_value)
		contest.subject = LESSON[duel.opts.rival_lesson]
		tactic.glyph = Grammar.school(contest.subject).symbol
		tactic.rules.beam_s = 2.5
		tactic.rank.think_s = 0.15
		duel.bot.brain = tactic
		duel.casters[0].charge_max_s = Tuning.f("casting.practice_aim_s")
	if not duel.headless():
		contest.art = Art.new()
		duel.court.add_child(contest.art)
		contest.art.prepare(contest,duel)


func _live() -> bool:
	return is_instance_valid(m) and m.court==court and not m.decided and m.phase=="fight" \
		and not court.rules.over and not m.is_out(0) and not m.is_out(1)


func eligible(ev: CastEvent) -> bool:
	if ev==null or ev.result==null or ev.result.echo or ev.result.glyphs.size()!=1:
		return false
	var s := ev.spec
	return s!=null and s.form=="beam" and s.subject in SCHOOLS and s.payload.is_empty() \
		and not s.backfire and s.quality==RecognitionResult.Quality.CLEAN and s.copies==1 \
		and s.polarity==RecognitionResult.Polarity.NORMAL


func _offer(ev: CastEvent, fx: Array) -> void:
	if not _live() or ev==null or ev.slot not in [0,1] or fx.size()!=1 or not fx[0] is BeamFx \
			or ev.auto_fired or not eligible(ev) \
			or ev.mana_before<=ev.mana_after or ev.fired_at<0.0 or ev.caster!=m.wizard(ev.slot):
		return
	var s := ev.spec
	var cs: Caster = m.casters[ev.slot]
	if cs.beam_state().get("ev")!=ev:
		return
	var ray := fx[0] as BeamFx
	if ray.draw_only or ray.school!=s.subject or not ray.held_fn.is_valid():
		return
	channel[ev.slot] = ray
	ray.set_meta(&"beam_ticket",ev.get_instance_id())
	ray.meeting = _clip


func _held(i: int) -> bool:
	var ray := channel[i]
	if not is_instance_valid(ray) or ray.done or ray.f<ray.fire_f or ray.f>=ray.stop_f:
		return false
	var cs: Caster = m.casters[i]
	var ev: CastEvent = cs.beam_state().get("ev")
	return cs.wizard.f.alive and cs.beam_held() and ev!=null and ev.get_instance_id()==ray.get_meta(&"beam_ticket")


static func crossing(a: Vector3, da: Vector3, b: Vector3, db: Vector3, width: float) -> Vector3:
	# Project the common middle plane first. Unlike two generic closest
	# points this gives a stable centre even for exactly parallel lines.
	if width<=0 or not a.is_finite() or not b.is_finite() or not da.is_normalized() or not db.is_normalized():
		return Vector3.INF
	if da.dot(db)>-0.45 or a.distance_to(b)<2.6:
		return Vector3.INF
	var axis := a.direction_to(b)
	if da.dot(axis)<0.52 or db.dot(axis)>-0.52:
		return Vector3.INF
	var half := a.distance_to(b)*0.5
	var x := a+da*half/da.dot(axis)
	var y := b-db*half/db.dot(axis)
	if x.distance_to(y)>width:
		var pair := Geometry3D.get_closest_points_between_segments(a,a+da*half*1.6,b,b+db*half*1.6)
		x = pair[0]
		y = pair[1]
		if x.distance_to(y)>width or minf(a.distance_to(x),b.distance_to(y))<maxf(1.0,half*0.55):
			return Vector3.INF
	return (x+y)*0.5


func _clear(i: int, point: Vector3) -> bool:
	var src := channel[i].tip()
	var reach := src.distance_to(point)
	if reach<0.88 or reach>float(BeamFx.dat("vfx.beam.max_m")):
		return false
	var h := SpellPhysics.beam_contact(src,point,m.wizard(i).f)
	return h.is_empty() or src.distance_to(h.at)>=src.distance_to(point)-0.01


func _clip(ray: BeamFx) -> Vector3:
	if not _live() or (ray!=channel[0] and ray!=channel[1]) or not _held(0) or not _held(1):
		return Vector3.INF
	if center.is_finite():
		return center if _clear(0,center) and _clear(1,center) else Vector3.INF
	var a := channel[0]
	var b := channel[1]
	var point := crossing(a._root(),a.beam_dir,b._root(),b.beam_dir,a.R+b.R)
	if not point.is_finite():
		return Vector3.INF
	for r: BeamFx in channel:
		var reach := r._run_m+float(BeamFx.dat("vfx.beam.strike_mps"))/r.FPS
		if r._root().distance_to(point)>minf(reach,float(BeamFx.dat("vfx.beam.max_m"))):
			return Vector3.INF
	if not _clear(0,point) or not _clear(1,point):
		return Vector3.INF
	center = point
	_schools = [a.school,b.school]
	age = 0.0
	drift = 0.0
	pressure = 0.0
	strokes = [0,0]
	pulse = [-2.0,-2.0]
	winner = -1
	shove = 0.0
	joins += 1
	result = "locked"
	for i in 2:
		hands[i].reset()
		m.inputs[i].beam_circle = _motion.bind(i)
	m._log("beam_meet",{"first":a.school,"second":b.school})
	return center


func _motion(delta: Vector2, i: int) -> bool:
	if not center.is_finite() or not _live() or not _held(0) or not _held(1):
		return false
	if i==0 and hands[i].feed(delta,age,get_viewport().get_visible_rect().size.y):
		_pulse(i)
	return true


func _pulse(i: int) -> void:
	if age-float(pulse[i])<0.26:
		return
	pulse[i] = age
	strokes[i] += 1
	turns += 1
	pressure += 0.17 if i==0 else -0.17


func _release(why: String) -> void:
	result = why
	for i in 2:
		if is_instance_valid(m.inputs[i]):
			m.inputs[i].beam_circle = Callable()
		if is_instance_valid(channel[i]):
			channel[i].width_k = 1.0
			channel[i].meeting = Callable()
		if why in ["push","steam"] and _held(i):
			m.casters[i].beam_state().clear()
			if i==1 and m.inputs[i].fire_held:
				m.inputs[i].unpress(m.inputs[i].fire_hand)
	if art!=null and is_instance_valid(art):
		art.finish(why,winner)
	center = Vector3.INF
	channel = [null,null]


func _physics_process(dt: float) -> void:
	if not is_instance_valid(m) or m.court!=court:
		return
	_clock += dt
	if not steam.is_empty():
		var elapsed := _clock - float(steam.born)
		if not _live() or elapsed >= float(steam.life):
			steam.clear()
			if is_instance_valid(fog):
				fog.hide()
		elif is_instance_valid(fog):
			Mist.draw(fog,steam,elapsed,"steam_lane","fire","water")
	if not center.is_finite():
		return
	if not _live() or not _held(0) or not _held(1):
		_release("apart")
		return
	if not _clear(0,center) or not _clear(1,center):
		_release("cover")
		return
	age += dt
	# The instructor takes a full turn every 1.1 seconds. The Rector
	# responds sooner. Both obey the same cap and hand-release rules.
	if age>= (0.69 if m.rector else 1.1) and age-float(pulse[1])>=(0.69 if m.rector else 1.1):
		_pulse(1)
	var a := channel[0]
	var b := channel[1]
	var rate := clampf((a.J-b.J)/maxf(0.001,a.J+b.J),-0.43,0.43)
	var shift := clampf(pressure,-dt*0.90,dt*0.90)
	pressure -= shift
	drift += shift + dt*0.22*rate
	var axis := a.tip().direction_to(b.tip())
	center += axis * (shift + dt*0.22*rate) * a.tip().distance_to(b.tip())
	if not _clear(0,center) or not _clear(1,center):
		_release("cover")
		return
	for i in 2:
		var ahead := drift if i==0 else -drift
		channel[i].width_k = 1.20 if age-float(pulse[i])<0.10 else 1.0+maxf(0.0,ahead)*0.36
	if is_instance_valid(art):
		art.paint(self)
	if "water" in _schools and "fire" in _schools and age>=0.22:
		_screen(axis)
		_release("steam")
	elif absf(drift)>=LIMIT-0.0001:
		winner = 0 if drift>0.0 else 1
		var f := m.wizard(1-winner).f
		var way := (axis if winner==0 else -axis).slide(Vector3.UP).normalized()
		if not way.is_zero_approx() and not Knockback.guarded(f):
			shove = Knockback.push_only(f,minf(90.0,channel[winner].J*age),way,f.torso.global_position)
		m._log("beam_push",{"slot":winner,"turns":strokes.duplicate()})
		_release("push")


func _screen(axis: Vector3) -> void:
	var side := axis.cross(Vector3.UP).normalized()
	# A single sight barrier. No second paid spell, scald or area hit.
	steam = {"at":center-side*1.8, "to":center+side*1.8, "shape":"corridor",
		"born":_clock, "life":2.0, "radius":1.15}
	if DisplayServer.get_name()!="headless":
		if not is_instance_valid(fog):
			fog = VoxelShape.new()
			add_child(fog)
		fog.show()
	m._log("beam_steam",{"point":center})


func obscures(a: Vector3,b: Vector3) -> bool:
	return not steam.is_empty() and Mix.field_obscures("steam_lane",steam,_clock-float(steam.born),
		Tuning.value("combo.duel"),a,b)
