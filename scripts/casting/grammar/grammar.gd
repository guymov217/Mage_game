class_name Grammar
extends RefCounted
## THE SPELL GRAMMAR (docs/DESIGN.md "דקדוק הקסמים"): a spell is a sentence. Grammar.compose(RecognitionResult, CastContext)
## turns what the recognizer read into a SpellSpec:
##   subject  = glyph 1's school: the BODY of the spell and how it moves (mass, speed, width, damage kind)
##   payload  = glyph 2's school: what happens ON CONTACT (its heat / wet / charge / push, a blast)   -> order matters
##   verb     = the ending (form): burst, bolt, beam, wall, nova, rune, raise, imbue, and the three designed forms mark,
##              tether, orbit (DESIGN "שלוש צורות חדשות: סימן, קשירה, מסלול"; their numbers in extras mark / tether / orbit)
##   adverbs  = size, speed, charge, dots (copies), loops (duration / bounces), polarity (push-pull, hot-cold, rise-sink), arc
## then the casting itself: quality (clean / mixture / crumble / backfire, "כשל הטלה"), perfect, the channels outside the
## stroke (stance, rhythm, siphon, seal R; capped at casting.channel_power_cap), and the price ("עלות קסם": mana, focus,
## repeat tax, spark floor, blood debt).
##
## Every number comes from data/tuning.json; schools, endings and interactions from data/*.json.
## Pure and deterministic: no nodes, no randomness. The host runs it on the stroke it re-recognized.
##
## Things the SpellSpec contract has no field for travel as Object metadata (Grammar.extras(spec)): launch direction,
## carried velocity, body/contact split, discovery, wand damage, crescendo, spark, cost breakdown. See EXTRAS below.
##
## Physics semantics of the numbers it writes:
##   power     total strength multiplier (charge x copy split x quality x echo x school x channels, capped) for heat,
##             push, area.
##   mass_kg   per copy; for a Bolt momentum (mass_kg x the missile's speed) = missile_mass_kg x (mass_floor + subject mass)
##             x size_mass x bolt speed of the stroke x homing.speed x power. Size, charge and heavy elements slow the
##             missile, and the mass absorbs that, so "a large charged fireball is heavy and SLOW" while its momentum still
##             grows with power. A running caster's carried speed is a channel: it raises the momentum, and the channels
##             together stay under casting.channel_power_cap for momentum as for power (past the cap the mass gives way,
##             the missile keeps its speed). Static forms: matter mass x power.
##   speed_mps Bolt: missile speed along the aim (a running caster's forward speed included; the sideways part is
##             extras.carry_lateral); Raise: how fast the pillar rises (launches who stands on it); other forms 0.
##   push      > 0 pushes / lifts, < 0 pulls / sinks. heat -1 freezes .. +1 ignites (a reversed glyph flips heat and push).
##
## THIRD GLYPH ("הסדר קובע": allowed only after mastering the first two): read only when the stroke has a payload and
## both its subject and payload schools are in ctx.mastered. Then it is a second payload: its element joins the contact
## (extras.payload2 / contact2), it pays mana.payload_cost again, and its adjective joins the name. Unread, it changes
## nothing: its school and its dots (inside its line) are ignored. Loops always count: they sit between the last symbol and
## the ending, where the doc measures them ("לולאות נספרות כמתאם רק בקטע שבין הסמל לסיום").
##
## Inputs are sanitized: a NaN / negative time or accuracy from a broken (or lying) stroke reads as 0, never as NaN.

## EXTRAS keys (Grammar.extras(spec)):
##   launch: "forward" | "low" (crouching: along the floor) | "diagonal_down" (airborne)
##   lift_caster: bool (airborne Burst under you lifts you)      carry_velocity: Vector3 (running: the caster's velocity;
##   speed_mps already includes its component along aim_dir, carry_lateral is the rest)
##   body / contact: {heat, wet, charge, push} split of the subject and the payload; contact also has school
##   intended_form: the drawn ending (a backfire goes out as a burst at the wand tip)
##   discovery: bool (MIXTURE)   wand_damage: bool (BACKFIRE: the wand loses voxels)   echo, crescendo, spark: bool
##   channels: product of every boost before the cap (stance, rhythm, siphon, and a running caster's carry factor)
##   power_channels: the boosts on power only   carry: running's momentum factor (missile speed / speed without running)
##   channels_capped: bool   repeats: int   momentum: float (mass x the missile's whole speed, carried sideways part included; every form has one: spell_physics.md 2.1)   flux: Beam N s per s
##   summon: bool, max_summons: int, replaces_summons: int   topples_walls: int   beam_mana_per_s / beam_blood_per_s: float
##   combo_result / order_rule: text from data/interactions.json   cost_parts: every factor of the mana cost
##   combo_kind: the matrix entry's kind (double | named | plain)   combo_tier: plain | control   combo_mvp: bool
##   double: bool (a school then itself: power x combo.double_power)
##   spark_focus: the spark's focus price before burning   paid_in_blood: bool, blood_price: float (blood school)
##   payload2 / contact2: a read third glyph (see THIRD GLYPH)
##   name_parts: the parts of spec.name (name_parts()), for SpellNames.render in the player's language
##   mark / tether / orbit: the designed forms' numbers (form_extras(); DESIGN "המתאמים בשלוש הצורות", "המספרים"):
##     mark   {darts, dart_power, detonate_mult, detonate_cap, control, control_cost, speed_mps, max_per_target,
##             max_per_caster, radius_m, flipped}  (no damage of its own: mass_kg 0; its detonation is the hit)
##     tether {cords, pull_n, break_n, max_length_m, min_length_m, reel_mps, head_speed_mps, head_power, brace,
##             max_held_foes, copy_cords_hold_foes, second_end_s, short_hold_max_s, rigid_max_s}
##     orbit  {bodies, total_power, body_power, ring_radius_m, height_m, rev_per_s, control, regen_mult,
##             intercept_reach_m, strike_reach_m, strike_interval_s, flipped}

const FALLBACK_SCHOOL := "arcane"   ## an unreadable stroke backfires as raw force (empty hands cast "only a weak Arcane burst")
const META := "grammar"
const FORMS: Array[String] = ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
## The designed forms (data/endings.json status: designed): the grammar composes them, the spell runtime is to come.
const DESIGNED_FORMS: Array[String] = ["mark", "tether", "orbit"]

static var _loaded := false
static var _schools: Dictionary = {}       ## id -> school entry
static var _by_symbol: Dictionary = {}     ## glyph symbol -> school id
static var _endings: Dictionary = {}       ## id -> ending entry
static var _pairs: Array = []
static var _order_rules: Array = []
static var _adjectives: Dictionary = {}
static var _size_words: Dictionary = {}    ## size class name -> the word before the spell name
static var _matrix: Dictionary = {}        ## "subject>payload" -> data/interactions.json matrix entry (784, doubles included)
static var _forms: Dictionary = {}         ## data/interactions.json "forms": mark / tether / orbit per school


# ---------------------------------------------------------------- data

static func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Grammar: %s missing" % path)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var sd := _json("res://data/schools.json")
	for s: Dictionary in sd.get("schools", []):
		_schools[String(s["id"])] = s
		_by_symbol[String(s["symbol"])] = String(s["id"])
	var ed := _json("res://data/endings.json")
	for e: Dictionary in ed.get("endings", []):
		_endings[String(e["id"])] = e
	var idata := _json("res://data/interactions.json")
	_pairs = idata.get("pairs", [])
	_order_rules = idata.get("order_rules", [])
	_adjectives = idata.get("subject_adjectives", {})
	_size_words = idata.get("size_words", {})
	for m: Dictionary in idata.get("matrix", []):
		_matrix[_key(String(m["subject"]), String(m["payload"]))] = m
	_forms = idata.get("forms", {})


## What a designed form does in a school (data/interactions.json forms.<form>.schools.<school>), or {}.
static func form_school(form: String, school_id: String) -> Dictionary:
	_load()
	var f: Dictionary = _forms.get(form, {})
	return (f.get("schools", {}) as Dictionary).get(school_id, {})


static func school(id: String) -> Dictionary:
	_load()
	return _schools.get(id, {})


static func ending_ids() -> Array:
	_load()
	return _endings.keys()


static func ending(id: String) -> Dictionary:
	_load()
	return _endings.get(id, {})


static func school_for_symbol(symbol: String) -> String:
	_load()
	return String(_by_symbol.get(symbol, ""))


## The school a glyph belongs to: its own school field, else looked up from its symbol.
static func school_of(g: RecognitionResult.Glyph) -> String:
	if g == null:
		return ""
	_load()
	if g.school != "" and _schools.has(g.school):
		return g.school
	return school_for_symbol(g.symbol)


## Element properties with every key present (missing = 0).
static func element(id: String) -> Dictionary:
	var e: Dictionary = school(id).get("element", {})
	return {"heat": float(e.get("heat", 0.0)), "wet": float(e.get("wet", 0.0)), "charge": float(e.get("charge", 0.0)),
		"mass": float(e.get("mass", 0.0)), "push": float(e.get("push", 0.0))}


## The interaction entry for a subject + payload pair (data/interactions.json "pairs"), or {}.
static func combo_of(subject: String, payload: String) -> Dictionary:
	_load()
	if subject == "" or payload == "":
		return {}
	for p: Dictionary in _pairs:
		var a := String(p["a"])
		var b := String(p["b"])
		if a == subject and b == payload:
			return p
		if String(p.get("order", "any")) == "any" and a == payload and b == subject:
			return p
	return {}


static func _key(subject: String, payload: String) -> String:
	return subject + ">" + payload


## The combination matrix entry for subject (glyph 1, the body) then payload (glyph 2, the contact): data/interactions.json
## "matrix" ("מטריצת השילובים"). Every ordered pair of two schools has one, a school then itself included (a double):
##   kind: "double" | "named" | "plain"   name: the reaction's English part (named and double only)   mvp: bool
##   tier: "plain" | "control"   result, mechanic, forms, counter, vfx, risk: what it does and how it reads
## {} without a payload or for an unknown school.
static func matrix_entry(subject: String, payload: String) -> Dictionary:
	_load()
	if subject == "" or payload == "":
		return {}
	return _matrix.get(_key(subject, payload), {})


## How many entries the matrix has (28 x 28).
static func matrix_size() -> int:
	_load()
	return _matrix.size()


## The name a two-school spell's reaction carries, or "" for a plain pair: the order rule's, else the doc's pair (the
## first 15), else the matrix's named reaction or double.
static func reaction_name(subject: String, payload: String) -> String:
	if payload == "":
		return ""
	var rule := order_entry(subject, payload)
	if rule.has("name"):
		return String(rule["name"])
	if payload != subject:
		var combo := combo_of(subject, payload)
		if not combo.is_empty():
			return String(combo["name"])
	return String(matrix_entry(subject, payload).get("name", ""))


## The order rule for subject then payload (data/interactions.json "order_rules"), or {}.
static func order_entry(subject: String, payload: String) -> Dictionary:
	_load()
	for o: Dictionary in _order_rules:
		if String(o["subject"]) == subject and String(o["payload"]) == payload:
			return o
	return {}


static func order_rule(subject: String, payload: String) -> String:
	return String(order_entry(subject, payload).get("result", ""))


## A number read from the stroke: NaN (a broken or lying client stroke) reads as `fallback`.
static func _num(x: float, fallback: float = 0.0) -> float:
	return fallback if is_nan(x) else x


## The stroke's drawing time in seconds, never negative or NaN.
static func stroke_duration(r: RecognitionResult) -> float:
	if r == null:
		return 0.0
	return maxf(0.0, _num(r.duration_s))


static func adjective(id: String) -> String:
	_load()
	return String(_adjectives.get(id, id.capitalize()))


## The metadata the contract has no field for (see EXTRAS above). Empty for a spec the grammar did not make.
static func extras(spec: SpellSpec) -> Dictionary:
	if spec == null or not spec.has_meta(META):
		return {}
	return spec.get_meta(META)


# ---------------------------------------------------------------- quality ("כשל הטלה")

## The band for an accuracy (shared with the recognizer so both read the doc's table the same way, "כשל הטלה").
## 0.45..0.65 is a mixture of the two closest symbols: the reading and its runner-up (the recognizer gives every reading
## in the band one, the nearest other symbol); only a reading with no other symbol at all (a caster who knows one
## symbol) has nothing to mix with and crumbles. Below 0.45 it crumbles ("מתחת ל-0.45 הקסם מתפורר"), below 0.3 it
## backfires ("ורק מתחת ל-0.3 יש תקלה").
static func quality_band(accuracy: float, close_second: bool) -> int:
	if accuracy >= Tuning.f("quality.clean_min"):
		return RecognitionResult.Quality.CLEAN
	if accuracy >= Tuning.f("quality.mixture_min"):
		return RecognitionResult.Quality.MIXTURE if close_second else RecognitionResult.Quality.CRUMBLE
	if accuracy >= Tuning.f("quality.crumble_min"):
		return RecognitionResult.Quality.CRUMBLE
	return RecognitionResult.Quality.BACKFIRE


## The reading has a second symbol to mix with: its runner-up, the closest other symbol ("שני הסמלים הקרובים").
static func has_close_second(g: RecognitionResult.Glyph) -> bool:
	return g != null and g.runner_up != "" and g.runner_up != g.symbol


## The accuracy the grammar judges by: the recognizer's, minus the head-hit penalty while the head rings.
static func effective_accuracy(r: RecognitionResult, ctx: CastContext) -> float:
	var acc := _num(r.accuracy)
	if ctx != null and ctx.head_hit:
		acc -= Tuning.f("quality.head_hit_penalty")
	return acc


## The recognizer's quality is trusted; the context can only make it worse (a head hit re-bands the lowered accuracy).
static func judge_quality(r: RecognitionResult, ctx: CastContext) -> int:
	if r.glyphs.is_empty() or school_of(r.subject()) == "":
		return RecognitionResult.Quality.BACKFIRE
	var q := clampi(r.quality, RecognitionResult.Quality.CLEAN, RecognitionResult.Quality.BACKFIRE)
	if ctx != null and ctx.head_hit:
		q = maxi(q, quality_band(effective_accuracy(r, ctx), has_close_second(r.subject())))
	return q


## Perfect cast: the recognizer said so, the cast is clean, and the (head-hit lowered) accuracy is ABOVE the threshold of
## the mode ("מעל 0.85 (בדירוג 0.9)": quality.perfect_min, ranked quality.perfect_min_ranked; exactly 0.85 is not above).
static func judge_perfect(r: RecognitionResult, ctx: CastContext, quality: int) -> bool:
	if not r.perfect or quality != RecognitionResult.Quality.CLEAN:
		return false
	var ranked := ctx != null and ctx.ranked
	return effective_accuracy(r, ctx) > Tuning.f("quality.perfect_min_ranked" if ranked else "quality.perfect_min")


## How far the hold went toward a full charge, 0..1 (NaN reads as no hold).
static func _charge_t(r: RecognitionResult) -> float:
	return clampf(_num(r.charge_s) / maxf(Tuning.f("casting.full_charge_s"), 1e-6), 0.0, 1.0)


static func charge_of(r: RecognitionResult) -> float:
	return 1.0 + (Tuning.f("casting.charge_power_max") - 1.0) * _charge_t(r)


## The charge factor in the cost: 1 .. mana.charge_cost_max over the same hold (see the cost anchors in the report).
static func charge_cost_of(r: RecognitionResult) -> float:
	return 1.0 + (Tuning.f("mana.charge_cost_max") - 1.0) * _charge_t(r)


## data/spell_physics.json forms.<form>.form_k (0 when the form has none)
static func _form_k(form: String) -> float:
	var fk: Variant = ((SpellContact.data().get("forms", {}) as Dictionary).get(form, {}) as Dictionary).get("form_k")
	return float(fk) if (fk is float or fk is int) else 0.0


static func _size_entry(key: String, size: int) -> float:
	var a := Tuning.arr(key)
	return float(a[clampi(size, 0, a.size() - 1)])


# ---------------------------------------------------------------- compose

## RecognitionResult + CastContext -> SpellSpec. Returns null only when there is nothing to cast: an Echo with no spell
## to repeat, or a second Echo in a row ("אי אפשר להטיל שני Echo ברצף").
static func compose(r: RecognitionResult, ctx: CastContext = null) -> SpellSpec:
	_load()
	if r == null:
		return null
	if ctx == null:
		ctx = CastContext.new()
	var src := r
	var echo := false
	if r.echo:
		if ctx.last_result == null or ctx.last_was_echo:
			return null
		src = ctx.last_result
		echo = true

	var spec := SpellSpec.new()
	var ex: Dictionary = {"echo": echo}
	var homing := ctx.homing and not echo        # Echo never takes a seal

	# --- the casting: quality and perfect
	var quality := judge_quality(src, ctx)
	var perfect := judge_perfect(src, ctx, quality)

	# --- subject and payload (ORDER MATTERS: the first glyph is the body, the second what happens on contact)
	var subj_g := src.subject()
	var pay_g := src.payload()
	var subject := school_of(subj_g)
	if subject == "":
		subject = FALLBACK_SCHOOL
	var payload := school_of(pay_g)
	var drawn_payload := payload != ""
	var payload_glyph_polarity := pay_g.polarity if pay_g != null else RecognitionResult.Polarity.NORMAL
	# a third glyph only after mastering the first two ("סמל שלישי מותר רק אחרי שליטה בשני הראשונים"; see THIRD GLYPH)
	var third_g: RecognitionResult.Glyph = src.glyphs[2] if src.glyphs.size() > 2 else null
	var third := ""
	if third_g != null and drawn_payload and ctx.mastered.has(school_of(subj_g)) and ctx.mastered.has(payload):
		third = school_of(third_g)
	if quality == RecognitionResult.Quality.MIXTURE and subj_g != null:
		# the two closest symbols combine: subject + its runner-up (a drawn payload is displaced), and it is a discovery
		var ru := school_for_symbol(subj_g.runner_up)
		if ru != "" and ru != subject:
			payload = ru
			payload_glyph_polarity = RecognitionResult.Polarity.NORMAL
		ex["discovery"] = true
	var arcane_payload := payload == "arcane" or third == "arcane"
	if arcane_payload and quality == RecognitionResult.Quality.BACKFIRE:
		quality = RecognitionResult.Quality.CRUMBLE        # Arcane as payload stabilizes: it never backfires
	var backfire := quality == RecognitionResult.Quality.BACKFIRE
	var blood := bool(school(subject).get("casts_with_blood", false))   # "הטלה בדם במקום במאנה"

	# --- verb (form)
	var intended := src.ending if _endings.has(src.ending) else "burst"
	var form := "burst" if backfire else intended          # a backfire explodes at the wand tip
	ex["intended_form"] = intended

	# --- adverbs. Dots sit inside a glyph's line: only glyphs the grammar reads bring them. Loops sit between the last
	# symbol and the ending ("לולאות נספרות כמתאם רק בקטע שבין הסמל לסיום"): they always count.
	var size := clampi(src.size_class, RecognitionResult.Size.SMALL, RecognitionResult.Size.LARGE)
	var charge := charge_of(src)
	var loops := 0
	var dots := 0
	for k in src.glyphs.size():
		var g := src.glyphs[k]
		loops += maxi(g.loops, 0)
		if (k < 2 and school_of(g) != "") or (k == 2 and third != ""):
			dots += maxi(g.dots, 0)
	var copies := clampi(1 + dots, 1, Tuning.i("casting.max_copies"))
	if intended == "wall":
		copies = mini(copies, Tuning.i("duel.max_walls"))
	var subj_flip := -1.0 if subj_g != null and subj_g.polarity != RecognitionResult.Polarity.NORMAL else 1.0
	var pay_flip := -1.0 if payload_glyph_polarity != RecognitionResult.Polarity.NORMAL else 1.0
	var third_flip := -1.0 if third != "" and third_g.polarity != RecognitionResult.Polarity.NORMAL else 1.0

	# --- what it does to the world: body (subject) + contact (payload, and a read third glyph); a reversed glyph flips
	# heat and push
	var e1 := element(subject)
	var e2 := element(payload)
	var e3 := element(third)
	var body := {"heat": e1["heat"] * subj_flip, "wet": e1["wet"], "charge": e1["charge"], "push": e1["push"] * subj_flip}
	var contact := {"school": payload, "heat": e2["heat"] * pay_flip, "wet": e2["wet"], "charge": e2["charge"], "push": e2["push"] * pay_flip}
	var contact2 := {"school": third, "heat": e3["heat"] * third_flip, "wet": e3["wet"], "charge": e3["charge"], "push": e3["push"] * third_flip}
	ex["body"] = body
	ex["contact"] = contact
	if third != "":
		ex["payload2"] = third
		ex["contact2"] = contact2
	spec.heat = clampf(float(body["heat"]) + float(contact["heat"]) + float(contact2["heat"]), -1.0, 1.0)
	spec.wet = clampf(float(body["wet"]) + float(contact["wet"]) + float(contact2["wet"]), 0.0, 1.0)
	spec.charge_e = clampf(float(body["charge"]) + float(contact["charge"]) + float(contact2["charge"]), -1.0, 1.0)
	spec.push = float(body["push"]) + float(contact["push"]) + float(contact2["push"])
	var dmg := String(school(subject).get("damage", "blunt"))
	for p: String in [payload, third]:
		if dmg == "none" and p != "":
			dmg = String(school(p).get("damage", "none"))
	spec.damage_kind = dmg

	# --- power: the stroke's own strength, then the channels outside the stroke (capped), then the penalties
	var base := charge
	if copies > 1 and intended != "orbit":
		base *= Tuning.f("casting.dot_copy_power")      # an orbit's dots are more bodies at the same total power
	if quality == RecognitionResult.Quality.CRUMBLE:
		base *= Tuning.f("quality.crumble_power")
	elif backfire:
		base *= Tuning.f("quality.backfire_power")
	if arcane_payload:
		base *= Tuning.f("spell.arcane_payload_power")
	if blood:
		base *= Tuning.f("blood.power")                    # "קסם חזק פי 1.5 שעולה בריאות": the school's own strength
	if echo:
		base *= Tuning.f("casting.echo_power")
	var is_double := payload != "" and payload == subject
	if is_double:
		base *= Tuning.f("combo.double_power")              # a double: the school's signature one step further
	if perfect and not ctx.ranked and not homing:
		base *= Tuning.f("quality.perfect_power")      # ranked: a discount only, never power ("דיוק מעל 0.9 נותן הנחה ולא עוצמה")
	var boosts := 1.0
	if ctx.stance == CastContext.STANDING:
		boosts *= Tuning.f("casting.standing_power")
	var crescendo := not echo and not homing and ctx.crescendo_due(subject, ctx.now - stroke_duration(r))
	if crescendo:
		boosts *= Tuning.f("casting.crescendo_power")
	if ctx.siphon:
		boosts *= Tuning.f("casting.siphon_volume")
	const Parts := preload("res://scripts/duel/wand_parts.gd")
	var wand := Vector3.ONE
	if ctx.wand_code != 0 and not ctx.ranked and not backfire:
		wand = Parts.traits(Parts.clean(ctx.wand_code), subject, form == "bolt")
		boosts *= wand.x
		ex["wand"] = ctx.wand_code
	var cap := Tuning.f("casting.channel_power_cap")
	var homing_k := Tuning.f("homing.power") if homing else 1.0
	ex["power_channels"] = boosts
	ex["crescendo"] = crescendo
	var power := base * minf(boosts, cap) * homing_k
	spec.power = power
	spec.charge = charge

	# --- geometry and time
	var radius := Tuning.f("spell.radius_m." + form) * _size_entry("spell.size_radius", size)
	radius *= 1.0 + absf(float(body["push"])) * Tuning.f("spell.subject_push_width")
	radius *= 1.0 + absf(float(contact["push"])) * Tuning.f("spell.payload_push_blast")
	radius *= 1.0 + absf(float(contact2["push"])) * Tuning.f("spell.payload_push_blast")
	radius *= pow(charge, Tuning.f("spell.charge_radius_exp"))
	spec.radius_m = radius
	spec.duration_s = Tuning.f("spell.duration_s." + form) * (1.0 + Tuning.f("casting.loops_duration_step") * float(loops))
	spec.bounces = loops if form == "bolt" else 0
	spec.copies = copies
	spec.spread_deg = Tuning.f("spell.copy_spread_deg") if copies > 1 and form != "orbit" else 0.0
	spec.arc = src.arc and form != "orbit"                 # an orbit is not shot

	# --- body physics: speed, mass, momentum. Running is a channel ("רץ: הקליע מקבל את התנע שלך"): the missile keeps the
	# caster's speed, and the momentum obeys the same cap as the power ("תקרה אחת לכל הקסם"; "ערימת מתאמים").
	var matter := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(e1["mass"])) * _size_entry("spell.size_mass", size)
	var speed := 0.0
	var mass := matter * power
	var channels := boosts
	var momentum := 0.0
	if form == "bolt":
		var v0 := _size_entry("spell.bolt_speed_mps", src.speed_class)
		var hs := Tuning.f("homing.speed") if homing else 1.0
		var slow := _size_entry("spell.size_speed", size) * pow(charge, -Tuning.f("spell.charge_speed_exp")) / (1.0 + float(e1["mass"]) * Tuning.f("spell.mass_speed_drag"))
		var speed0 := v0 * hs * slow * wand.y
		speed = speed0
		mass = matter * v0 * hs * power / maxf(speed0, 1e-6)
		momentum = mass * speed0
		if ctx.stance == CastContext.RUNNING:
			var vel := ctx.caster_velocity if ctx.caster_velocity.is_finite() else Vector3.ZERO
			var aim_in := ctx.aim_dir if ctx.aim_dir.is_finite() else Vector3.ZERO
			var fwd := vel.length()
			var lateral := Vector3.ZERO
			if not aim_in.is_zero_approx():
				var aim := aim_in.normalized()
				fwd = vel.dot(aim)
				lateral = vel - aim * fwd
			speed = maxf(0.0, speed0 + fwd)
			var vmag := sqrt(speed * speed + lateral.length_squared())
			var carry := vmag / maxf(speed0, 1e-6)
			channels = boosts * maxf(carry, 1.0)
			# carried speed boosts with the other channels up to the cap; running away from the aim only slows it
			momentum = matter * v0 * hs * base * homing_k * minf(channels, cap) * minf(carry, 1.0)
			if vmag > 1e-6:
				mass = momentum / vmag
			ex["carry"] = carry
			ex["carry_velocity"] = vel
			ex["carry_lateral"] = lateral
	elif form == "raise":
		speed = Tuning.f("spell.raise_speed_mps")
		momentum = mass * speed
	elif form == "mark":
		# the sigil dart flies at mark.speed x the Bolt speed and lands with no push and no voxel taken: the mark is no
		# hit, its detonation is (DESIGN "סימן: בלי נזק"): mass_kg and momentum 0 (transfer 0 on a wizard). Its weight
		# against cover and spells (C1, spell_physics.md forms.mark: mass x v_ref x form_k) rides as extra.cover_momentum
		speed = _size_entry("spell.bolt_speed_mps", src.speed_class) * Tuning.f("mark.speed")
		ex["cover_momentum"] = mass * _size_entry("spell.bolt_speed_mps", 1) * _form_k(form)
		mass = 0.0
	elif form == "tether":
		# no momentum: the cord is a joint, its pull is Knockback's drive (docs/tech/spell_physics.md forms.tether)
		speed = _size_entry("spell.bolt_speed_mps", src.speed_class) * Tuning.f("tether.head_speed")
	else:
		# EVERY SPELL IS PHYSICAL (C1, docs/tech/spell_physics.md 2.1): every form carries a momentum, set here (one place).
		# v_ref is a medium Bolt's speed; form_k is data/spell_physics.json forms.<form>.form_k. Burst and Nova: a blast of
		# mass x v_ref x form_k; Beam: a flux of that many N s per second while held (extra.flux); Wall and Rune: matter rising
		# into what stands there, mass x raise speed (runes.json's own push spec rides on top, EVERY RUNE IS DIFFERENT); Orbit:
		# per body; Imbue the weapon's own swing.
		var v_ref := _size_entry("spell.bolt_speed_mps", 1)
		var k := _form_k(form)
		match form:
			"burst", "nova":
				momentum = mass * v_ref * k
			"beam":
				momentum = mass * v_ref * k
				ex["flux"] = momentum
			"wall", "rune":
				momentum = mass * Tuning.f("spell.raise_speed_mps")
			"orbit":
				momentum = mass / maxf(1.0, float(copies)) * v_ref * k
	spec.speed_mps = speed
	spec.mass_kg = mass
	ex["momentum"] = momentum
	ex["channels"] = channels
	ex["channels_capped"] = channels > cap

	# --- stance: where it leaves the wand
	var launch := "forward"
	if ctx.stance == CastContext.CROUCHING:
		launch = "low"
	elif ctx.stance == CastContext.AIRBORNE:
		launch = "diagonal_down"
	ex["launch"] = launch
	ex["lift_caster"] = ctx.stance == CastContext.AIRBORNE and form == "burst"

	# --- world caps ("בדיקת חורים": walls, summons)
	if form == "wall":
		ex["topples_walls"] = maxi(0, ctx.active_walls + copies - Tuning.i("duel.max_walls"))
	if form == "raise" and bool(school(subject).get("summons", false)):
		ex["summon"] = true
		ex["max_summons"] = Tuning.i("duel.max_summons")
		ex["replaces_summons"] = maxi(0, ctx.active_summons + copies - Tuning.i("duel.max_summons"))

	# --- cost ("עלות קסם")
	var parts: Dictionary = {}
	# combination cost (DESIGN "מטריצת השילובים" rule 11, approved by Guy): the base is the dearest of the drawn schools,
	# so a cheap subject never carries a dear payload at its own price; a control-tier reaction pays combo.tier_cost_control
	var base_cost := float(school(subject).get("base_cost", 12.0))
	if drawn_payload:
		base_cost = maxf(base_cost, float(school(payload).get("base_cost", 12.0)))
	if third != "":
		base_cost = maxf(base_cost, float(school(third).get("base_cost", 12.0)))
	parts["base"] = base_cost
	var cost_mx: Dictionary = matrix_entry(subject, payload) if drawn_payload else {}
	parts["tier"] = Tuning.f("combo.tier_cost_control") if String(cost_mx.get("tier", "plain")) == "control" else 1.0
	parts["size"] = _size_entry("mana.size_cost", size)
	parts["charge"] = charge_cost_of(src)
	parts["copies"] = float(copies)
	parts["payload"] = Tuning.f("mana.payload_cost") if drawn_payload else 1.0
	parts["payload2"] = Tuning.f("mana.payload_cost") if third != "" else 1.0
	parts["perfect"] = Tuning.f("quality.perfect_cost") if perfect and not homing else 1.0
	parts["form"] = float(ending(intended).get("cost", 1.0))
	if intended == "orbit" and bool(form_school("orbit", subject).get("control", false)):
		parts["control"] = Tuning.f("combo.tier_cost_control")   # bodies that control cost the control tier
	var reps := ctx.repeats(subject, intended)
	ex["repeats"] = reps
	parts["repeat"] = pow(1.0 + Tuning.f("mana.repeat_tax"), float(reps))
	parts["water"] = Tuning.f("mana.in_water_cost") if ctx.stance == CastContext.IN_WATER and subject == "water" else 1.0
	parts["siphon"] = Tuning.f("casting.siphon_mana") if ctx.siphon else 1.0
	parts["echo"] = Tuning.f("mana.echo_cost") if echo else 1.0
	if wand.z != 1.0:
		parts["wand"] = wand.z
	var cost := 1.0
	for k: String in parts:
		cost *= float(parts[k])
	ex["cost_parts"] = parts

	# focus: drawing drains it live (ManaPool.step); burning makes every non-water/ice spell cost focus.burning_extra more
	# focus, the drawing and the spark's price alike ("בוער: כל קסם שאינו מים או קרח עולה 20% יותר ריכוז")
	var mana_now := _num(ctx.mana)
	var burning := ctx.burning and subject != "water" and subject != "ice"
	var focus_k := 1.0 + Tuning.f("focus.burning_extra") if burning else 1.0
	var focus_cost := 0.0
	if burning:
		focus_cost += Tuning.f("focus.burning_extra") * stroke_duration(r) * Tuning.f("focus.drain_drawing_per_s")
	# the spark floor: at zero mana a small Burst is always castable, paid in focus ("רצפה של ניצוץ: גם במאנה אפס").
	# With mana left, the debt rule applies instead ("הטלה בחוב"). Its focus price carries the burst's own factors
	# (charge, copies, repeat tax...), so spamming sparks is no cheaper than spamming bursts ("ספאם של Burst").
	var spark := not blood and size == RecognitionResult.Size.SMALL and intended == "burst" and not drawn_payload \
		and mana_now < Tuning.f("mana.spark_below") and mana_now < cost
	ex["spark"] = spark
	# Only these two true two-symbol mantles exchange the quoted price
	# for a casting-arm debt. Blood's strength belongs to its subject.
	var mantle_price: bool = not echo and quality == RecognitionResult.Quality.CLEAN and form == "imbue" and subject in ["water", "earth"] and payload == "blood" \
			and src.glyphs.size() == 2 and drawn_payload and school_of(pay_g) == "blood" and not ex.get("discovery", false)
	# Only the price is split. A gravity body never receives blood.power.
	var pool_payment: bool = subject=="gravity" and payload=="blood" and drawn_payload and not echo and src.glyphs.size()==2 and school_of(pay_g)==payload and not ex.get("discovery",false)
	ex["paid_in_blood"] = blood or pool_payment or mantle_price
	if mantle_price:
		ex["blood_mantle"] = true
	if spark:
		var ratio := 1.0
		for k: String in parts:
			if not (k in ["base", "size", "form", "payload", "payload2"]):
				ratio *= float(parts[k])
		var spark_focus := Tuning.f("focus.spark_cost") * ratio
		ex["spark_focus"] = spark_focus
		focus_cost += spark_focus * focus_k
		spec.mana_cost = 0.0
		spec.blood_debt = 0.0
	elif pool_payment:
		var pool_cost := cost*minf(1.0,float(school("blood").base_cost)/maxf(1.0,base_cost))
		ex["pool_price"] = true
		ex["blood_price"] = pool_cost*Tuning.f("blood.debt_rate")
		spec.mana_cost = maxf(0.0,cost-pool_cost)
		spec.blood_debt = float(ex["blood_price"])+maxf(0.0,spec.mana_cost-maxf(mana_now,0.0))
	elif blood and payload in ["beasts", "life", "animation", "arcane", "psychic", "nature", "time", "space", "lightning", "metal", "sound", "levitation", "gravity", "alchemy"] and drawn_payload and not echo and src.glyphs.size() == 2 and school_of(pay_g) == payload and not ex.get("discovery", false):
		# Scale the two shares of a single adjusted quote. The same
		# ManaPool handles any shortfall on its mana portion once.
		var vein_cost := cost * minf(1.0, float(school("blood").base_cost) / maxf(1.0, base_cost))
		ex[{"beasts":"hound_price", "life":"gift_price", "animation":"spring_price", "arcane":"sigil_price", "psychic":"frenzy_price", "nature":"briar_price", "time":"rebate_price", "space":"return_price", "lightning":"vein_spark_price", "metal":"thorn_price", "sound":"drum_price", "levitation":"rush_price", "gravity":"well_price", "alchemy":"ruby_price"}[payload]] = true
		ex["blood_price"] = vein_cost * Tuning.f("blood.debt_rate")
		spec.mana_cost = maxf(0.0, cost - vein_cost)
		spec.blood_debt = float(ex["blood_price"]) + maxf(0.0, spec.mana_cost - maxf(0.0, mana_now))
	elif blood or mantle_price:
		# The entire ticket converts to blood here. ManaPool and Caster own payment.
		var price := cost * Tuning.f("blood.debt_rate")
		ex["blood_price"] = price
		spec.mana_cost = 0.0
		spec.blood_debt = price
	else:
		spec.mana_cost = cost
		spec.blood_debt = maxf(0.0, cost - maxf(mana_now, 0.0))   # cast in debt: the shortfall bleeds from the casting arm
	spec.focus_cost = focus_cost
	if intended == "beam":
		if blood or pool_payment:
			ex["beam_blood_per_s"] = float(ex["blood_price"]) * Tuning.f("beam.drain_cost_per_s")
			ex["beam_mana_per_s"] = spec.mana_cost * Tuning.f("beam.drain_cost_per_s") if ex.get("hound_price", false) or ex.get("gift_price", false) or ex.get("rebate_price", false) or ex.get("spring_price", false) or ex.get("sigil_price", false) or ex.get("frenzy_price", false) or ex.get("briar_price", false) or ex.get("return_price", false) or ex.get("vein_spark_price", false) or ex.get("thorn_price", false) or ex.get("drum_price", false) or ex.get("rush_price", false) or ex.get("well_price", false) or ex.get("pool_price", false) or ex.get("ruby_price", false) else 0.0
		else:
			ex["beam_mana_per_s"] = cost * Tuning.f("beam.drain_cost_per_s")

	# --- the designed forms' own numbers (a backfire is a burst: none)
	if DESIGNED_FORMS.has(form):
		ex[form] = form_extras(form, subject, size, charge, copies, power, subj_flip < 0.0, cost if not spark else 0.0, speed)

	# --- the casting outcome
	spec.quality = quality
	spec.perfect = perfect
	spec.backfire = backfire
	ex["wand_damage"] = backfire
	spec.homing = homing
	spec.hand = ctx.hand

	# --- identity: parts, name, colour
	spec.subject = subject
	spec.payload = payload
	spec.form = form
	spec.polarity = subj_g.polarity if subj_g != null else RecognitionResult.Polarity.NORMAL
	spec.size_class = size
	var combo := combo_of(subject, payload)
	var mx := matrix_entry(subject, payload)
	spec.combo = String(combo.get("name", mx.get("name", "")))
	if not combo.is_empty():
		ex["combo_result"] = String(combo.get("result", ""))
	elif mx.has("name"):
		ex["combo_result"] = String(mx.get("result", ""))
	if not mx.is_empty():
		ex["combo_kind"] = String(mx.get("kind", "plain"))
		ex["combo_tier"] = String(mx.get("tier", "plain"))
		ex["combo_mvp"] = bool(mx.get("mvp", false))
	ex["double"] = is_double
	var rule := order_rule(subject, payload)
	if rule != "":
		ex["order_rule"] = rule
	var nparts := name_parts(subject, payload, form, subj_flip < 0.0, third, size)
	spec.name = name_from_parts(nparts)
	ex["name_parts"] = nparts
	spec.color = Color.html(String(school(subject).get("color", "#ffffff")))
	spec.set_meta(META, ex)
	return spec


## The designed forms' numbers (DESIGN "שלוש צורות חדשות", "המתאמים בשלוש הצורות", "המספרים"; data/tuning.json mark.*,
## tether.*, orbit.*; data/interactions.json forms). size: the size class; charge: the charge multiplier; copies: 1 + dots;
## power: the spell's power (copies already split for mark and tether); flipped: a reversed subject; cast_cost: the mana
## the cast paid (a mark's control detonation costs a share of it then); speed_mps: the dart's or the head's speed.
static func form_extras(form: String, subject: String, size: int, charge: float, copies: int, power: float, flipped: bool,
		cast_cost: float, speed_mps: float = 0.0) -> Dictionary:
	var fs := form_school(form, subject)
	var si := clampi(size, RecognitionResult.Size.SMALL, RecognitionResult.Size.LARGE)
	match form:
		"mark":
			var control := bool(fs.get("control", false))
			return {"darts": copies, "dart_power": power, "detonate_mult": Tuning.f("mark.detonate_mult"),
				# the detonation is a channel: with the hitting spell's own channels it stays under the one ceiling
				"detonate_cap": Tuning.f("casting.channel_power_cap"),
				"control": control,
				"control_cost": (Tuning.f("combo.tier_cost_control") - 1.0) * cast_cost if control else 0.0,
				"speed_mps": speed_mps,
				"max_per_target": Tuning.i("mark.max_per_target"), "max_per_caster": Tuning.i("mark.max_per_caster"),
				"radius_m": Tuning.f("spell.radius_m.mark") * _size_entry("spell.size_radius", si), "flipped": flipped}
		"tether":
			var copy_k := Tuning.f("casting.dot_copy_power") if copies > 1 else 1.0
			var pull_k := maxf(float(fs.get("pull", 1.0)), Tuning.f("tether.min_school_pull"))
			return {"cords": copies,
				"pull_n": float((Tuning.value("tether.pull_N") as Array)[si]) * charge * pull_k * copy_k,
				"break_n": float((Tuning.value("tether.break_N") as Array)[si]) * charge * float(fs.get("break", 1.0)) * copy_k,
				"max_length_m": float((Tuning.value("tether.max_length_m") as Array)[si]),
				"min_length_m": Tuning.f("tether.min_length_m"),
				"reel_mps": Tuning.f("tether.reel_mps") * float(fs.get("reel", 1.0)),
				"head_speed_mps": speed_mps,
				"head_power": Tuning.f("tether.head_power") * power,
				"brace": flipped,                                   # the reversed noun: a strut that pushes the ends apart
				"max_held_foes": Tuning.i("tether.max_held_foes_per_cast"), "copy_cords_hold_foes": false,
				"second_end_s": Tuning.f("tether.second_end_s"), "short_hold_max_s": Tuning.f("tether.short_hold_max_s"),
				"rigid_max_s": Tuning.f("tether.rigid_max_s")}
		"orbit":
			var bodies_a: Array = Tuning.value("orbit.bodies")
			var bodies := int(bodies_a[clampi(copies - 1, 0, bodies_a.size() - 1)])
			var total := Tuning.f("orbit.total_power") * power
			return {"bodies": bodies, "total_power": total, "body_power": total / float(bodies),
				"ring_radius_m": float((Tuning.value("orbit.ring_radius_m") as Array)[si]), "height_m": Tuning.f("orbit.height_m"),
				"rev_per_s": Tuning.f("orbit.rev_per_s"), "control": bool(fs.get("control", false)),
				"regen_mult": Tuning.f("orbit.regen_mult"), "intercept_reach_m": Tuning.f("orbit.intercept_reach_m"),
				"strike_reach_m": Tuning.f("orbit.strike_reach_m"), "strike_interval_s": Tuning.f("orbit.strike_interval_s"),
				"flipped": flipped}
	return {}


## "Steam Lance": the combo word (or the subject's adjective, "-payload adjective" when the pair has no name) + the
## form's noun. When the doc makes the two orders different spells, the order rule's name wins ("Firestorm Burst" for air
## then fire, "Blastfire Burst" for fire then air: "הסדר קובע"). A read third glyph adds its adjective ("Charged Fire
## Lance"). A reversed subject takes the form's noun_reversed if it has one ("Stone Pit"), else "Inverse ...". A size
## class with a size word (data/interactions.json size_words) leads the name: a large M flicked is a "Great Fire Lance".
## This English name is the canonical key (grimoire, net, logs); the player reads it in his language through
## SpellNames.render(name_parts(...)), built from the same translated parts ("שמות קסמים מתורגמים מהחלקים").
static func spell_name(subject: String, payload: String, form: String, reversed: bool, third: String = "",
		size: int = RecognitionResult.Size.MEDIUM) -> String:
	return name_from_parts(name_parts(subject, payload, form, reversed, third, size))


## The parts a spell name is made of, as English part keys (each one a line of i18n/spells/catalog.json):
##   size: "Great" or ""     inverse: bool ("Inverse ...": a reversed subject whose form has no reversed noun)
##   main: the modifier: [one key] (a school adjective, a combo or an order rule name, a double's name) or [subject adj,
##         payload adj] (a plain pair of the matrix: "Fire-Shock")
##   main_kind: "school" (no payload) | "order" | "combo" (a named reaction) | "double" (a school then itself) | "pair"
##   third: a read third glyph's adjective or ""     noun: the form's noun ("Lance", or the reversed noun "Pit")
static func name_parts(subject: String, payload: String, form: String, reversed: bool, third: String = "",
		size: int = RecognitionResult.Size.MEDIUM) -> Dictionary:
	var e := ending(form)
	var noun := String(e.get("noun", form.capitalize()))
	var flipped_noun := reversed and e.has("noun_reversed")
	if flipped_noun:
		noun = String(e["noun_reversed"])
	var main: Array[String] = [adjective(subject)]
	var kind := "school"
	var size_word := size_word_of(size)
	if payload != "":
		# the matrix ("מטריצת השילובים"): an order rule's name, the doc's pair, a named reaction, a double, else both adjectives
		var rule := order_entry(subject, payload)
		var combo: Dictionary = combo_of(subject, payload) if payload != subject else {}
		var mx := matrix_entry(subject, payload)
		if rule.has("name"):
			main = [String(rule["name"])]
			kind = "order"
		elif not combo.is_empty():
			main = [String(combo["name"])]
			kind = "combo"
		elif mx.has("name"):
			main = [String(mx["name"])]
			kind = "double" if payload == subject else "combo"
			if not bool(mx.get("size_word", true)):
				size_word = ""                  # Outsize: the scale cap is its size, the drawn size only its radius
		elif payload != subject:
			main = [adjective(subject), adjective(payload)]
			kind = "pair"
	return {"size": size_word, "inverse": reversed and not flipped_noun, "main": main, "main_kind": kind,
		"third": adjective(third) if third != "" else "", "noun": noun}


## The canonical English name of a parts dictionary (name_parts).
static func name_from_parts(p: Dictionary) -> String:
	var words := "-".join(PackedStringArray(p["main"]))
	if String(p.get("third", "")) != "":
		words += " " + String(p["third"])
	var n := "%s %s" % [words, String(p["noun"])]
	if bool(p.get("inverse", false)):
		n = "Inverse " + n
	if String(p.get("size", "")) != "":
		n = "%s %s" % [String(p["size"]), n]
	return n


## The word a size class puts before the spell name ("" for none): data/interactions.json size_words.
static func size_word_of(size: int) -> String:
	_load()
	var key: String = RecognitionResult.Size.keys()[clampi(size, 0, RecognitionResult.Size.size() - 1)]
	return String(_size_words.get(key, ""))


## Compose, pay and remember in one step (what the host does at release). pool may be null (no resources tracked).
static func cast(r: RecognitionResult, ctx: CastContext, pool: ManaPool = null) -> SpellSpec:
	if pool != null:
		pool.sync(ctx)
	var spec := compose(r, ctx)
	if spec == null:
		return null
	if pool != null:
		pool.spend(spec)
	ctx.record(spec, r)
	return spec
