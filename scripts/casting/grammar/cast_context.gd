class_name CastContext
extends RefCounted
## What the grammar needs beyond the stroke (docs/DESIGN.md "הטלה מעבר לשרביט", "מאנה, ריכוז וסיכון",
## "פציעות משנות את ההטלה", "קסמים עוקבים", "בדיקת חורים").
## One per wizard. At release the input layer refreshes the live fields (stance, velocity, injuries, seal, aim),
## ManaPool.sync(ctx) copies mana / focus / time, Grammar.compose(r, ctx) reads it, and record() keeps the recent casts
## that the repeat tax ("ספאם של Burst") and the rhythm chain ("קצב", crescendo) look back on.

const STANDING := "standing"
const RUNNING := "running"
const CROUCHING := "crouching"
const AIRBORNE := "airborne"
const IN_WATER := "in_water"
const STANCES: Array[String] = [STANDING, RUNNING, CROUCHING, AIRBORNE, IN_WATER]

# resources at the moment of release (ManaPool.sync fills these)
var mana: float = 0.0
var focus: float = 0.0
var now: float = 0.0                       ## seconds (match/host time); the release time of the stroke being composed

# body ("מצב הגוף", stance channel)
var stance: String = STANDING
var caster_velocity: Vector3 = Vector3.ZERO
var aim_dir: Vector3 = Vector3.ZERO        ## unit vector toward the locked point; ZERO = unknown (running adds the full speed)
var burning: bool = false                  ## every non-water/ice spell costs focus.burning_extra more focus
var bleeding: bool = false                 ## focus regenerates slower (ManaPool)
var head_hit: bool = false                 ## the 15 s after a head hit: the reading is less forgiving

# match
var wand_code := 0                       ## Approved by the host. Standard in ranked and cup play.
var ranked: bool = false                   ## perfect needs quality.perfect_min_ranked; perfect is a discount only
var final_test: bool = false               ## mana regen x duel.final_test_mana_regen (ManaPool)

# hands, seals, other channels
var hand: int = Stroke.Hand.RIGHT
var dominant_hand: int = Stroke.Hand.RIGHT
var homing: bool = false                   ## seal R ("קסמים עוקבים")
var siphon: bool = false                   ## the stroke started on a source ("שאיבה"): half mana, double volume
var active_walls: int = 0                  ## this caster's walls standing now (duel.max_walls)
var active_summons: int = 0                ## this caster's summons alive now (duel.max_summons)

# progression ("הסדר קובע": a third symbol is allowed only after mastering the first two, on the progression path)
var mastered: Array[String] = []           ## school ids this caster has mastered (the grimoire fills it); a third glyph
                                           ## is read only when the stroke's subject and payload schools are both here

# wand (placeholders for "שרביטים, ליבות וחפצים"; the grammar does not read them yet)
var wand_body: String = "wood"
var wand_core: String = ""
var wand_tip: String = ""

# history
var recent_casts: Array[Dictionary] = []   ## {school, form, time (release), start (first point), crescendo, echo}
var last_result: RecognitionResult = null  ## what Echo repeats
var last_was_echo: bool = false            ## two Echoes in a row are not allowed
var last_crescendo_time: float = -1.0e9


func _init() -> void:
	mana = Tuning.f("mana.max")
	focus = Tuning.f("focus.max")


func is_off_hand() -> bool:
	return hand != dominant_hand


## How many casts of this school with this form went out within mana.repeat_window_s before now.
func repeats(school: String, form: String) -> int:
	var window := Tuning.f("mana.repeat_window_s")
	var n := 0
	for c: Dictionary in recent_casts:
		if String(c["school"]) == school and String(c["form"]) == form and now - float(c["time"]) <= window:
			n += 1
	return n


## The rhythm channel: is a cast of `school` whose first point was drawn at `start` the last link of a chain
## (casting.crescendo_chain spells from different schools, each started within the rhythm window after the previous release)?
func crescendo_due(school: String, start: float) -> bool:
	var need := Tuning.i("casting.crescendo_chain") - 1
	if need < 1 or recent_casts.size() < need:
		return false
	if now - last_crescendo_time < Tuning.f("casting.crescendo_cooldown_s"):
		return false
	var win := Tuning.arr("casting.rhythm_window_ranked_s" if ranked else "casting.rhythm_window_s")
	var lo := float(win[0])
	var hi := float(win[1])
	var schools: Array[String] = [school]
	var next_start := start
	for k in range(recent_casts.size() - 1, recent_casts.size() - 1 - need, -1):
		var c: Dictionary = recent_casts[k]
		if bool(c["crescendo"]) or bool(c["echo"]):
			return false
		var gap := next_start - float(c["time"])
		if gap < lo or gap > hi:
			return false
		var s := String(c["school"])
		if schools.has(s):
			return false
		schools.append(s)
		next_start = float(c["start"])
	return true


## Remember a cast that went out (call after Grammar.compose, at the same `now`).
func record(spec: SpellSpec, r: RecognitionResult = null) -> void:
	if spec == null:
		return
	var ex := Grammar.extras(spec)
	var echo := bool(ex.get("echo", false))
	var dur := Grammar.stroke_duration(r)
	var crescendo := bool(ex.get("crescendo", false))
	recent_casts.append({"school": spec.subject, "form": String(ex.get("intended_form", spec.form)), "time": now,
		"start": now - dur, "crescendo": crescendo, "echo": echo})
	if crescendo:
		last_crescendo_time = now
	if not echo and r != null:
		last_result = r
	last_was_echo = echo
	prune()


## Forget casts nobody looks back on any more: older than the repeat window, except the last links a rhythm chain needs.
func prune() -> void:
	var window := Tuning.f("mana.repeat_window_s")
	var chain := Tuning.i("casting.crescendo_chain") - 1
	while recent_casts.size() > chain and now - float(recent_casts[0]["time"]) > window:
		recent_casts.pop_front()
