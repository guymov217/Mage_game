class_name TrialGuide
extends Node
## Who explains, when, and how long the world waits for it (docs/tech/campaign_readability.md).
## Only the first story chapter explains. There an opening card waits for the player, the first need of a glyph is told once
## while the creatures and their shots stand still for a reading time, and the second is not told. Every later fight opens on
## one line of story and is learnt by watching. Tab, held, answers in any campaign room, with the world paused.
## Solo rooms only: the director owns this clock. The view draws what this says and decides nothing.

const DATA := "res://data/creatures/trial_guidance.json"
const READ := "trial_read_v1"       # what this student has read or used: key -> 1
const BOOK := "read book in hand"   # told once that his own book is in his other hand
const LOST := "trial_losses_v1"     # defeats in a row, by fight
const NOTHING := ""
const CARD := "card"                # the opening card: waits for the player
const STORY := "story"              # one line of story: waits for a reading time
const LESSON := "lesson"            # a new thing in the fight: waits for a reading time
## What each new creature of the tutorial does, in one plain idea.
const IDEAS := {
	"ink_drops": "Ink drops hop closer and melt together into a big one.",
	"foldling_crane": "The paper bird circles, then dives at your wand arm.",
}
static var _cfg := {}

var d: CreatureDirector
var wait := NOTHING
var left := 0.0            # seconds the world still waits (a story line, a lesson)
var span := 0.0
var since := 0.0
var story := ""            # the opening line, translated
var idea := ""             # the card's plain idea, translated; empty on the short card
var plan := {}             # the lesson on show: TrialView's plan ({} none)
var line := ""             # its sentence while it is unfolded
var asking := false        # Tab is down
var losses := 0
var _linger := 0.0
var _next := {}
var _next_for := 0.0
var _shaken := false
var _settle := false
var _begun := 0            # strokes begun when the wait started: one more says the line was read
var _missed := 0           # drawings in a row that came to nothing
var _coach: Object         # reads the fight: the view, or one of its own where there is no screen
var _effects: Node         # the spell pictures, held with the fight
var _held := []            # [body, its velocity, its spin] while the fight stands still


static func num(key: String) -> float:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return float(_cfg[key].value)


## Words a reader works through: a word, a few Chinese or Japanese signs, a run of Thai letters.
static func words(text: String) -> float:
	var n := 0.0
	var inside := false
	for i in text.length():
		var u := text.unicode_at(i)
		if (u >= 0x3040 and u <= 0x30ff) or (u >= 0x3400 and u <= 0x9fff):
			n += 1.0/num("cjk_per_word")
			inside = false
		elif u >= 0x0e00 and u <= 0x0e7f:
			n += 1.0/num("thai_per_word")
			inside = false
		elif u <= 0x40 or u == 0xb7:
			inside = inside and u != 0x20
		elif not inside:
			n += 1.0
			inside = true
	return n


static func reading_s(text: String, glyph := false) -> float:
	if text.is_empty():
		return 0.0
	return minf(num("wait_max_s"),num("notice_s")+words(text)/num("words_per_s")+(num("glyph_s") if glyph else 0.0))


## The spell a plan asks for, however its sentence is worded: the thing that is explained once.
static func key_of(p: Dictionary) -> String:
	if not p.has("school"):
		return ""
	var form := "bolt" if p.get("bolt",false) else "burst"
	for other: String in ["nova","rune","raise","wall","beam","imbue"]:
		if p.get(other,false):
			form = other
	return "%s>%s/%s" % [p.school,p.get("payload",""),form]


func _init(director: CreatureDirector) -> void:
	d = director
	name = "TrialGuide"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if asking:
		asking = false
		get_tree().paused = false
	if is_instance_valid(_coach) and _coach != d._view:
		_coach.free()


func _known(key: String) -> bool:
	var book: Variant = Save.get_value(READ,{})
	return book is Dictionary and book.has(key)


func _learn(key: String) -> void:
	if key.is_empty() or _known(key):
		return
	var book: Variant = Save.get_value(READ,{})
	var next: Dictionary = book.duplicate() if book is Dictionary else {}
	next[key] = 1
	Save.set_value(READ,next)


func _fight() -> String:
	return "%s%s%s" % [d.encounters()[d.room].id," mixed" if d.mixed else ""," master" if d.challenge else ""]


## This room explains itself: a story fight of the first chapter, never a duel, a Master trial or a side class.
func teaches() -> bool:
	var beat: int = d.get_meta("story_beat",-1)
	var starts: Array = load("res://scripts/ordan/hub/academy_course.gd").STARTS
	return beat >= 0 and beat < int(starts[int(num("tutorial_chapters"))]) and not d.mystery and not d.challenge


## The course calls this once the room is built and its page is known. Rooms opened without it start as they always did.
func open() -> void:
	var book: Variant = Save.get_value(LOST,{})
	losses = int(book.get(_fight(),0)) if book is Dictionary else 0
	d.resolved.connect(_resolved)
	var beat: int = d.get_meta("story_beat",-1)
	if beat < 0 or d.mystery or d.visitors:
		return
	var page := "page %d" % beat
	story = Loc.t(d.Presentation.story(beat))
	if teaches():
		d.caster.cast.connect(_used)
		d.caster.fizzled.connect(func(_s: Stroke, _at: Vector3, _why: String): _missed += 1)
		var hand := DuelMatch.Book.of(d.wizard)
		if hand != null:
			hand.opened.connect(_learn.bind(BOOK))   # (who has found it needs no telling)
		var id: String = d.encounters()[d.room].id
		var first := not _known(page)
		plan = _read_fight()
		if first and not d.mixed:
			idea = Loc.t(IDEAS[id])
		# The exam that closes the chapter opens like any later fight. So does a page whose first glyph is already known.
		if idea.is_empty() and (d.mixed or _known("cast "+key_of(plan))):
			plan = {}
			if first:
				_pause(STORY,reading_s(story))
			return
		if not first:
			story = ""
		line = plan.get("goal","")
		_pause(CARD,INF)
		d.yard.caster.holds["card"] = true
	elif not _known(page):
		_pause(STORY,reading_s(story))


func calm() -> bool:
	return wait != NOTHING


## The hint key is offered on the defeat page only, after a few defeats in the same fight. Never during one.
func offers() -> bool:
	return d.finished and not d.victory and losses >= int(num("offer_after"))


func _resolved(won: bool) -> void:
	losses = 0 if won else losses+1
	var raw: Variant = Save.get_value(LOST,{})
	var book: Dictionary = raw.duplicate() if raw is Dictionary else {}
	if won:
		book.erase(_fight())
	else:
		book[_fight()] = losses
	Save.set_value(LOST,book)
	_unfreeze()


func _reader() -> Object:
	if _coach == null:
		_coach = d._view if d._view != null else d.Presentation.new()
		_coach.d = d
	return _coach


func _pause(why: String, seconds: float) -> void:
	wait = why
	span = seconds
	left = seconds
	since = 0.0
	_begun = d.yard.caster.strokes_begun
	# An opening lets the room take one step first, so that everything a creature's mind places is in its place.
	_settle = why != LESSON
	if not _settle:
		_freeze()


## The fight goes on: the reader is done, or said so by acting.
func go() -> void:
	if not calm():
		return
	var was := wait
	wait = NOTHING
	d.yard.caster.holds.erase("card")
	_unfreeze()
	match was:
		CARD, STORY:
			_learn("page %d" % int(d.get_meta("story_beat",-1)))
			story = ""
			idea = ""
			if was == STORY:
				return
	_learn("read "+(key_of(plan) if not plan.is_empty() else line))
	_linger = num("linger_s")


## One physics step. True: the fight stands still for it (the director advances nothing hostile).
func step(dt: float) -> bool:
	if not calm():
		if teaches():
			_teach(dt)
		return calm()
	if _settle:
		_settle = false
		return false
	if since == 0.0 and wait != LESSON:
		_freeze()
	since += dt
	left -= dt
	var ci := d.yard.caster
	if wait == CARD:
		if since >= num("arm_s"):
			ci.holds.erase("card")
		if _travel() >= num("pen_share"):
			go()
	elif left <= 0.0 or (since >= num("act_s") and ci.strokes_begun > _begun):
		go()
	return calm()


## How far the pen went from where it was put down, in screen heights.
func _travel() -> float:
	var ci := d.yard.caster
	if not ci.drawing or ci.stroke == null:
		return 0.0
	return ci.pen.distance_to(ci.stroke.points[0])/ci.stroke.screen_height()


## The first need of a glyph is explained. Its name stays beside the creature until it has been cast once. Then it is known.
func _teach(dt: float) -> void:
	_linger -= dt
	if _linger <= 0.0:
		line = ""
	if d.drawing():
		_shaken = _shaken or (d.yard.caster.trial_tremor > 0.0 and d.has_effect("tremor"))
		return
	if d.yard.caster.charged():
		return
	var shake := Loc.t("A hit shook your hand. Redraw.")
	if _shaken and not _known("read "+shake):
		_shaken = false
		plan = {}
		line = shake
		_pause(LESSON,reading_s(line))
		return
	if _missed >= int(num("book_after")) and not _known(BOOK) and _has_pages():
		_learn(BOOK)
		plan = {}
		line = Loc.t("Forgot the symbol? Hold LB to open your book.") if _pad() else Loc.t("Forgot the symbol? Hold F to open your book.")
		_pause(LESSON,reading_s(line))
		return
	var now := _read_fight()
	var key := key_of(now)
	if key != key_of(_next):
		_next = now
		_next_for = 0.0
	_next_for += dt
	if _next_for < num("settle_s"):
		return
	if key.is_empty() or _known("cast "+key):
		if not plan.is_empty():
			line = ""
		plan = {}
		return
	var fresh := key != key_of(plan)
	plan = now
	if fresh:
		line = ""   # (a sentence never outlives its glyph)
	if fresh and not _known("read "+key):
		line = plan.goal
		_pause(LESSON,reading_s(line+" "+label_of(plan),true))


func _has_pages() -> bool:
	var glance := DuelMatch.Glance.of(d.yard)
	if glance == null or DuelMatch.Book.of(d.wizard) == null or DuelMatch.Book.of(d.wizard).refusal() != "":
		return false
	return not glance.cards.is_empty()


func _pad() -> bool:
	var ui: Variant = d._view.get("ui") if d._view != null else null
	return ui is Object and ui.get("pad") == true


func _read_fight() -> Dictionary:
	return _reader()._guide()


## The short name of the spell on show, "Fire · Bolt", in the player's language.
static func label_of(p: Dictionary) -> String:
	var key := key_of(p)
	var parts := key.get_slice("/",0).split(">",false)
	if parts.is_empty():
		return ""
	var out := " + ".join(Array(parts).map(func(s: String) -> String: return Loc.t(s.capitalize())))
	return out+" · "+Loc.t(key.get_slice("/",1).capitalize())


func _used(ev: CastEvent) -> void:
	var s := ev.spec
	if s == null or s.backfire or s.quality not in [RecognitionResult.Quality.CLEAN, RecognitionResult.Quality.MIXTURE]:
		_missed += 1
		return
	_missed = 0
	if s.quality == RecognitionResult.Quality.CLEAN:
		_learn("cast %s>%s/%s" % [s.subject,s.payload,s.form])


## The creatures and everything they threw stop where they are and go on with the same speed.
func _freeze() -> void:
	for a: Creature in d.active:
		a.still = true
	for body: RigidBody3D in d.find_children("*","RigidBody3D",true,false):
		if not body.freeze:
			_held.append([body,body.linear_velocity,body.angular_velocity])
			body.freeze = true
	# (a spell already burning must not burn out in the picture while its field waits)
	_effects = d.projectiles._vfx if is_instance_valid(d.projectiles._vfx) else null
	if _effects != null:
		_effects.process_mode = Node.PROCESS_MODE_DISABLED


func _unfreeze() -> void:
	for a: Creature in d.active:
		if is_instance_valid(a):
			a.still = false
	for row: Array in _held:
		if is_instance_valid(row[0]):
			row[0].freeze = false
			row[0].linear_velocity = row[1]
			row[0].angular_velocity = row[2]
	_held.clear()
	if is_instance_valid(_effects):
		_effects.process_mode = Node.PROCESS_MODE_INHERIT
	_effects = null


# ------------------------------------------------------------------------------------------------ the player asks

func _input(ev: InputEvent) -> void:
	var ci := d.yard.caster
	if wait == CARD and since >= num("arm_s"):
		if ev is InputEventMouseButton and not ev.pressed and ci.drawing and _travel() < num("pen_share"):
			ci.cancel("held")   # (a stray click on the card is no spell and costs nothing)
		elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			go()
			get_viewport().set_input_as_handled()
	if not ev is InputEventKey or ev.keycode != KEY_TAB or not d.has_meta("course_step"):
		return
	if d.mystery and d.mystery.has_method("ask"):   # (a puzzle has its own ladder of hints, one step a press)
		if ev.pressed and not ev.echo and not ev.alt_pressed and not get_tree().paused and not d.finished:
			d.mystery.ask()
	elif not ev.echo:
		if not ev.pressed:
			answer(false)
		elif wait != CARD and not ev.alt_pressed and not d.drawing() and not get_tree().paused and not (d.finished and d.victory):
			answer(true)
	get_viewport().set_input_as_handled()


## The hint, for as long as Tab is held. The whole room is paused, the player's wizard too.
func answer(on: bool) -> void:
	if on == asking:
		return
	asking = on
	var ci := d.yard.caster
	if on:
		ci.unpress(Stroke.Hand.LEFT)
		ci.unpress(Stroke.Hand.RIGHT)
		for key in ci.keys:
			ci.keys[key] = false
		d.guard_button = 0
		d.squeezing = false
	elif is_instance_valid(ci) and ci.is_inside_tree() and ci.human:
		var down := ci.held_directions()
		for code in down:
			ci.keys[ci.DIRECTION_KEYS[code]] = bool(down[code])
	if d._view != null:
		d._view.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	get_tree().paused = on


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and asking:
		answer(false)
