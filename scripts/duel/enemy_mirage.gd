extends Node
## One voluntary lesson at the bow. The same DuelBot reads, turns,
## draws, pays and clicks. Nothing here casts, stuns or redirects a shot.
const Mirage := preload("res://scripts/duel/mirage_art.gd")
const Art := preload("res://scripts/duel/school_fx.gd")
var duel: DuelMatch
var lab
var state := "waiting"
var anchor := Vector3.ZERO
var deadline := -1.0
var born := -1.0
var resolved := -1.0
var attack: SolidPieces.Piece
var answer: SolidPieces.Piece
var _brain: BotBrain
var _pen: StrokeSynth
var _symbols: Array
var _opening: Opening
var _candidate: CastEvent
var _image: Mirage


# Only the first stroke is a demonstration. Aim at an offset paving
# stone to leave the student's view clear. Retain some seeded scatter.
class Opening extends BotBrain:
	var attempted := false

	func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
		if attempted or me.down or foe.is_empty() or me.mana < 20.0 or "question" not in symbols:
			return {}
		attempted = true
		return {"symbols":["question"], "ending":"bolt", "size":0.23, "noise":0.0,
			"charge_s":0.0, "speed":1.2, "delay":0.36, "feint":false, "echo":false,
			"arm":false, "high":false}

	func footwork(distance: float, covered: bool) -> Vector2:
		return super.footwork(distance, covered) if covered else Vector2.ZERO

	func aim_error() -> Vector2:
		# A steep pitch landed short. At the downward edge of the
		# scatter the actual floor contact was 3.001 m away (seed 189).
		# Aim two degrees farther along the lane. Keep all the scatter,
		# projectile physics and the ordinary 3 m line-of-sight check.
		return Vector2(0.16,-0.165) + super.aim_error().limit_length(0.025)


class Chalk extends StrokeSynth:
	func _tail(_end: String, _glyph: PackedVector2Array, pen: Vector2, box: Rect2, _stroke: Stroke,
			_hand: int, _noise: float) -> PackedVector2Array:
		var out := PackedVector2Array([pen])
		_line_to(out, pen + Vector2(-1,-1).normalized() * box.size.length() * 0.65, 10)
		return out


static func _local(m: DuelMatch) -> bool:
	if not is_instance_valid(m) or not is_instance_valid(m.court) or not is_instance_valid(m.bot) \
			or m.networked or m.rector or m.opts.has("scroll_trial") or m.opts.get("school_lab") != true \
			or m.opts.get("players") != 2 or m.opts.get("mode") != "bot" or m.opts.get("foe") != "bot" \
			or m.opts.get("arena") != "courtyard" or m.opts.get("local_slot",0) != 0:
		return false
	for key in ["ranked","coop","training","cup","dedicated","replica","playback","ghost"]:
		if m.opts.get(key,false):
			return false
	return m.bot.wizard == m.wizard(1) and m.bot.caster == m.casters[1] and m.bot.input == m.inputs[1]


static func offered(m: DuelMatch) -> bool:
	if not _local(m) or (not m._building and (m.phase!="bow" or m.bowed.has(true))):
		return false
	var magic := m.court.get_node_or_null("PartyMagic")
	return magic != null and magic.lab != null and not is_instance_valid(magic.lab.mirage_lesson)


static func begin(m: DuelMatch) -> bool:
	if not offered(m) or m.phase != "bow" or m._building or m.bowed.has(true):
		return false
	var lesson := new()
	lesson.duel = m
	lesson.lab = m.court.get_node("PartyMagic").lab
	lesson.lab.mirage_lesson = lesson
	lesson.lab.add_child(lesson)
	lesson._prepare()
	return true


func _prepare() -> void:
	# A side aisle beside the fountain. Both still face one another
	# along X. Never move a participant after the bow.
	for seat in 2:
		duel.wizard(seat).f.teleport(Vector3(-3.0 if seat==0 else 3.0, 0.0, -5.45))
		duel.cams[seat].place(0.0)
	var bot := duel.bot
	_brain = bot.brain
	_symbols = bot.caster.symbols
	_pen = bot.hand.synth
	_opening = Opening.new(_brain.rank, _brain.rules, bot.seed_value)
	_opening.rng = _brain.rng
	bot.brain = _opening
	bot.hand.synth = Chalk.new(12)
	bot.caster.symbols = ["question"]
	bot.caster.charged.connect(_charged)
	bot.acted.connect(_action)
	(duel.court.get_node("DuelSpells") as DuelSpells).released.connect(_released)
	duel.court.solid.contacted.connect(_contact)


func _resume_bot() -> void:
	var bot := duel.bot
	if not is_instance_valid(bot) or bot.brain != _opening:
		return
	bot.brain = _brain
	bot.caster.symbols = _symbols
	bot.hand.synth = _pen
	bot.caster.charged.disconnect(_charged)
	bot.acted.disconnect(_action)


func _action(entry: Dictionary) -> void:
	if entry.what in ["cancel","release"] and _opening.attempted and _candidate == null:
		_finish("miss")


func _charged(ev: CastEvent) -> void:
	if _opening.attempted and duel.bot.hand.path != null and ev.stroke == duel.bot.input.last_stroke:
		_candidate = ev


func _paid(ev: CastEvent, slot: int, school: String) -> bool:
	if not _local(duel) or not lab._active() or ev.slot!=slot or ev.caster!=duel.wizard(slot) \
			or duel.casters[slot].last_event!=ev or ev.result==null or ev.result.glyphs.size()!=1 \
			or ev.stroke==null or ev.stroke!=duel.inputs[slot].last_stroke or ev.result.echo or ev.auto_fired:
		return false
	var s := ev.spec
	return s != null and s.subject==school and s.payload=="" and s.form=="bolt" and s.copies==1 \
		and ev.result.glyphs[0].symbol==Grammar.school(school).symbol and s.quality==RecognitionResult.Quality.CLEAN \
		and s.polarity==RecognitionResult.Polarity.NORMAL and not s.backfire and not s.homing \
		and s.bounces==0 and s.power>0.0 and ev.charged_at>=0.0 and ev.fired_at>=ev.charged_at and ev.blood_debt==0.0 \
		and ev.mana_before>ev.mana_after and absf(ev.mana_before-ev.mana_after-s.mana_cost)<0.001


func accept(ev: CastEvent) -> bool:
	if state!="waiting" or ev!=_candidate or not _paid(ev,1,"illusion"):
		return false
	state = "flight"
	return true


func _released(ev: CastEvent, _effects: Array) -> void:
	var p: SolidPieces.Piece = lab.last_body
	if ev == _candidate and state in ["waiting","flight"]:
		if state!="flight" or p==null or p.caster!=ev.caster.f or p.school!="illusion" or p.cast!=lab.serial:
			_finish("miss")
			return
		attack = p
		_resume_bot()
	elif state in ["flight","visible"] and _paid(ev,0,"light") and p!=null \
			and p.caster==ev.caster.f and p.school=="light" and p.cast==lab.serial:
		answer = p


func _near(at: Vector3, point: Vector3) -> bool:
	return at.distance_to(point)<=float(lab.cfg.radius_m) and lab._clear(at,point)


func _contact(p: SolidPieces.Piece, info: Dictionary) -> void:
	if (p!=attack and p!=answer) or not info.first or not _local(duel) or not lab._active():
		return
	if p.ward_hit or info.get("ward",false) or info.get("curtain",false):
		if p==attack and state=="flight":
			_finish("blocked")
		return
	var at: Vector3 = info.at + info.normal * 0.06
	var student := duel.wizard(0).f
	var tutor := duel.wizard(1).f
	if not lab._live(tutor) or not lab._live(student) or (info.body and (info.fighter==p.caster or info.part.severed)):
		return
	var origin := tutor.torso.global_position
	var eye := student.torso.global_position
	if p==attack and state=="flight":
		if not _near(at,eye):
			_finish("miss")
			return
		var side := (info.dir as Vector3).slide(Vector3.UP).normalized().cross(Vector3.UP)
		for sign_k: float in [-1.0,1.0]:
			var point := origin + side * (1.35 * sign_k)
			if side.is_zero_approx() or not lab._clear(origin,point) or not lab._clear(eye,point):
				continue
			anchor = point
			born = duel.clock
			var span := float(lab.cfg.max_s) * clampf(_candidate.spec.power,0.0,1.0)
			deadline = born + span
			state = "visible"
			if not duel.headless() and DisplayServer.get_name()!="headless":
				_image = Mirage.new()
				add_child(_image)
				var hud := duel.court.hud
				_image.place(anchor,eye-origin,span,is_instance_valid(hud) and hud.reduce_motion)
			_notice(Loc.t("Light") + "  ·  " + Loc.t("Dispel a decoy"),span)
			return
		_finish("miss")
	elif p==answer and state=="visible" and duel.clock<deadline and (_near(at,anchor) or _near(at,origin)):
		Art.mark(duel.court,anchor,"light",0.42)
		_finish("revealed")


func _notice(line: String, span: float) -> void:
	var hud := duel.court.hud
	if is_instance_valid(hud):
		hud.lesson_notice(line,span,state=="revealed")


func _finish(result: String) -> void:
	_resume_bot()
	state = result
	resolved = duel.clock
	if is_instance_valid(_image):
		_image.hide()
		_image.queue_free()
	set_physics_process(false)
	if result=="revealed":
		_notice(Loc.t("Lesson complete") + "  ·  " + Loc.t("Light"),1.8)
	elif result=="blocked":
		_notice(Loc.t("Ward") + "  ·  " + Loc.t("Completed"),1.8)
	elif result in ["expired","miss"]:
		_notice(Loc.t("Dispel a decoy") + "  ·  " + Loc.t("Try again"),1.8)


func _physics_process(_dt: float) -> void:
	if duel.phase=="bow":
		return
	if not _local(duel) or duel.court!=lab.get_parent().get_parent() or not lab._active() \
			or not lab._live(duel.wizard(0).f) or not lab._live(duel.wizard(1).f):
		_finish("ended")
	elif state=="visible":
		if duel.clock>=deadline:
			_finish("expired")
		elif is_instance_valid(_image):
			_image.track(deadline-duel.clock)
	elif state=="flight" and attack!=null and attack.ward_hit:
		_finish("blocked")
	elif duel.clock>9.0:
		_finish("miss")
