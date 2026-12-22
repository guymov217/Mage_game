extends Node
## A short chance to read a rival in the open. Only the bot's opening
## strategy changes. Its hands, sight, mana, projectiles, ability to defend
## and the student's journal are the ordinary duel systems.
const Tower := preload("res://scripts/ordan/hub/tower_lesson.gd")
const Card := preload("res://scripts/duel/rival_card.gd")
const Guard := preload("res://scripts/duel/tower_guard.gd")
var guard: Guard
const MAX_TIME := 21.0
const STUDY_TIME := 4.5
var duel: DuelMatch
var subject := ""
var original: BotBrain
var original_symbols: Array
var opening: Opening
var attempts := 0
var released := 0
var resume_at := MAX_TIME
var finished := false
var card: Card
var answered := false
var examples := 0


class Opening extends BotBrain:
	var glyph := ""
	var ready := true
	var target_ward := false

	func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
		if not ready or me.down or foe.is_empty() or me.mana < 22.0 or glyph not in symbols:
			return {}
		ready = false
		return {"symbols":[glyph], "ending":"bolt", "size":0.23, "noise":0.0,
			"charge_s":0.0, "speed":1.2, "delay":Guard.TELL if target_ward else 0.42, "feint":false, "echo":false,
			"arm":false, "high":false}

	func footwork(distance: float, covered: bool) -> Vector2:
		return super.footwork(distance, true) if covered else Vector2.ZERO

	func aim_error() -> Vector2:
		if target_ward:
			return Vector2.ZERO
		# Pass beside the student to leave one quiet stroke to answer.
		return Vector2(0.17, -0.07) + super.aim_error().limit_length(0.02)


static func requested(o: Dictionary) -> bool:
	if not o.get("rival_lesson") is String or o.rival_lesson not in Tower.RIVALS.values() \
			or o.get("mode")!="bot" or o.get("foe")!="bot" or o.get("arena")!="courtyard" \
			or o.get("players",2)!=2 or o.get("local_slot",0)!=0 or o.has("scroll_trial") or o.has("bans"):
		return false
	for key in ["ranked","cup","teams","party","training","open_arena","coop","school_lab",
			"doubles","evaluate_maps","replica","dedicated","ghost","playback","rector","demo"]:
		if o.get(key,false):
			return false
	return true


static func teach(m: DuelMatch) -> void:
	var teacher := new()
	teacher.name = "RivalLesson"
	m.court.add_child(teacher)
	teacher._prepare(m)


func _prepare(m: DuelMatch) -> void:
	duel = m
	subject = m.opts.rival_lesson
	var bot := m.bot
	original = bot.brain
	original_symbols = bot.caster.symbols
	opening = Opening.new(original.rank, original.rules, bot.seed_value)
	opening.rng = original.rng
	opening.glyph = Grammar.school(subject).symbol
	if m.opts.get("rival_parry",false) and Guard.Ink.copied(subject):
		guard = Guard.new()
		guard.train(self,m)
		opening.target_ward = true
	bot.brain = opening
	bot.caster.symbols = [opening.glyph]
	bot.input.stroke_started.connect(_began)
	(m.court.get_node("DuelSpells") as DuelSpells).released.connect(_cast)
	var pupil: Caster = m.casters[0]
	pupil.symbols = pupil.symbols.duplicate()
	if opening.glyph not in pupil.symbols:
		pupil.symbols.append(opening.glyph)


func _began(_hand: int, _point: Vector3) -> void:
	if not finished:
		attempts += 1
		resume_at = duel.clock + STUDY_TIME


func _cast(ev: CastEvent, effects: Array) -> void:
	if finished or effects.is_empty() or ev.slot != 1 or ev.spec.subject != subject \
			or ev.spec.quality != RecognitionResult.Quality.CLEAN or ev.spec.backfire or ev.auto_fired:
		return
	released += 1
	resume_at = duel.clock + STUDY_TIME


# Only the observer can supply this line, after its visibility check.
func example(page: Dictionary) -> void:
	if page.school != subject or answered or guard != null:
		return
	if page.learned:
		answered = true
		if is_instance_valid(card):
			card.queue_free()
		return
	examples += 1
	if duel.headless() or not is_instance_valid(duel.court.hud):
		return
	if not is_instance_valid(card):
		card = Card.new()
		duel.court.hud.add_child(card)
	card.show_line(duel, page.line, subject)


func _resume() -> void:
	finished = true
	duel.bot.brain = original
	duel.bot.caster.symbols = original_symbols
	set_physics_process(false)


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(duel) or duel.court != get_parent() or duel.phase == "bow" or duel.decided:
		return
	if duel.clock >= MAX_TIME or duel.phase != "fight":
		_resume()
	elif duel.clock >= resume_at:
		if attempts >= (3 if guard != null else 2) or answered:
			_resume()
		else:
			opening.ready = true
			resume_at = MAX_TIME
