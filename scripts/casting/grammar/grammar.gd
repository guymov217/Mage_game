class_name Grammar
extends RefCounted
## THE SPELL GRAMMAR (docs/DESIGN.md "דקדוק הקסמים"): a spell is a sentence. Grammar.compose(RecognitionResult, CastContext)
## turns what the recognizer read into a SpellSpec:
##   subject  = glyph 1's school: the BODY of the spell and how it moves (mass, speed, width, damage kind)
##   payload  = glyph 2's school: what happens ON CONTACT (its heat / wet / charge / push, a blast)   -> order matters
##   verb     = the ending (form): burst, bolt, beam, wall, nova, rune, raise, imbue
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
##   power     total strength multiplier (charge x copy split x quality x echo x channels, capped) for heat, push, area.
##   mass_kg   per copy; for a Bolt it is chosen so that mass_kg x speed_mps (before a running caster's added speed) =
##             missile_mass_kg x (mass_floor + subject mass) x size_mass x bolt speed of the stroke x homing.speed x power.
##             Size, charge and heavy elements slow the missile, and the mass absorbs that, so "a large charged fireball is
##             heavy and SLOW" while its momentum still grows with power. Static forms: matter mass x power.
##   speed_mps Bolt: missile speed; Raise: how fast the pillar rises (launches who stands on it); other forms 0.
##   push      > 0 pushes / lifts, < 0 pulls / sinks. heat -1 freezes .. +1 ignites (a reversed glyph flips heat and push).

## EXTRAS keys (Grammar.extras(spec)):
##   launch: "forward" | "low" (crouching: along the floor) | "diagonal_down" (airborne)
##   lift_caster: bool (airborne Burst under you lifts you)      carry_velocity: Vector3 (running: the caster's velocity;
##   speed_mps already includes its component along aim_dir, carry_lateral is the rest)
##   body / contact: {heat, wet, charge, push} split of the subject and the payload; contact also has school
##   intended_form: the drawn ending (a backfire goes out as a burst at the wand tip)
##   discovery: bool (MIXTURE)   wand_damage: bool (BACKFIRE: the wand loses voxels)   echo, crescendo, spark: bool
##   channels: product of the boosts before the cap   channels_capped: bool   repeats: int   momentum: float
##   summon: bool, max_summons: int, replaces_summons: int   topples_walls: int   beam_mana_per_s: float
##   combo_result / order_rule: text from data/interactions.json   cost_parts: every factor of the mana cost

const FALLBACK_SCHOOL := "arcane"   ## an unreadable stroke backfires as raw force (empty hands cast "only a weak Arcane burst")
const META := "grammar"
const FORMS: Array[String] = ["burst", "bolt", "beam", "wall", "nova", "rune", "raise", "imbue"]

static var _loaded := false
static var _schools: Dictionary = {}       ## id -> school entry
static var _by_symbol: Dictionary = {}     ## glyph symbol -> school id
static var _endings: Dictionary = {}       ## id -> ending entry
static var _pairs: Array = []
static var _order_rules: Array = []
static var _adjectives: Dictionary = {}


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


static func school(id: String) -> Dictionary:
	_load()
	return _schools.get(id, {})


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


static func order_rule(subject: String, payload: String) -> String:
	_load()
	for o: Dictionary in _order_rules:
		if String(o["subject"]) == subject and String(o["payload"]) == payload:
			return String(o["result"])
	return ""


static func adjective(id: String) -> String:
	_load()
	return String(_adjectives.get(id, id.capitalize()))


## The metadata the contract has no field for (see EXTRAS above). Empty for a spec the grammar did not make.
static func extras(spec: SpellSpec) -> Dictionary:
	if spec == null or not spec.has_meta(META):
		return {}
	return spec.get_meta(META)


# ---------------------------------------------------------------- quality ("כשל הטלה")

## The band for an accuracy (shared with the recognizer so both read the doc's table the same way).
## 0.45..0.65 needs a close second symbol to mix with; without one there is nothing to mix and it crumbles
## ("מתחת לסף יוצאת תערובת או תקלה, אף פעם לא כלום").
static func quality_band(accuracy: float, close_second: bool) -> int:
	if accuracy >= Tuning.f("quality.clean_min"):
		return RecognitionResult.Quality.CLEAN
	if accuracy >= Tuning.f("quality.mixture_min"):
		return RecognitionResult.Quality.MIXTURE if close_second else RecognitionResult.Quality.CRUMBLE
	if accuracy >= Tuning.f("quality.crumble_min"):
		return RecognitionResult.Quality.CRUMBLE
	return RecognitionResult.Quality.BACKFIRE


static func has_close_second(g: RecognitionResult.Glyph) -> bool:
	return g != null and g.runner_up != "" and g.confidence - g.runner_up_confidence <= Tuning.f("quality.mixture_close_gap")


## The accuracy the grammar judges by: the recognizer's, minus the head-hit penalty while the head rings.
static func effective_accuracy(r: RecognitionResult, ctx: CastContext) -> float:
	var acc := r.accuracy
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


## Perfect cast: the recognizer said so, the cast is clean, and the (head-hit lowered) accuracy clears the threshold of the
## mode (quality.perfect_min, ranked quality.perfect_min_ranked).
static func judge_perfect(r: RecognitionResult, ctx: CastContext, quality: int) -> bool:
	if not r.perfect or quality != RecognitionResult.Quality.CLEAN:
		return false
	var ranked := ctx != null and ctx.ranked
	return effective_accuracy(r, ctx) >= Tuning.f("quality.perfect_min_ranked" if ranked else "quality.perfect_min")


static func charge_of(r: RecognitionResult) -> float:
	var t := clampf(r.charge_s / maxf(Tuning.f("casting.full_charge_s"), 1e-6), 0.0, 1.0)
	return 1.0 + (Tuning.f("casting.charge_power_max") - 1.0) * t


## The charge factor in the cost: 1 .. mana.charge_cost_max over the same hold (see the cost anchors in the report).
static func charge_cost_of(r: RecognitionResult) -> float:
	var t := clampf(r.charge_s / maxf(Tuning.f("casting.full_charge_s"), 1e-6), 0.0, 1.0)
	return 1.0 + (Tuning.f("mana.charge_cost_max") - 1.0) * t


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
	if quality == RecognitionResult.Quality.MIXTURE and subj_g != null:
		# the two closest symbols combine: subject + its runner-up (a drawn payload is displaced), and it is a discovery
		var ru := school_for_symbol(subj_g.runner_up)
		if ru != "" and ru != subject:
			payload = ru
			payload_glyph_polarity = RecognitionResult.Polarity.NORMAL
		ex["discovery"] = true
	if payload == "arcane" and quality == RecognitionResult.Quality.BACKFIRE:
		quality = RecognitionResult.Quality.CRUMBLE        # Arcane as payload stabilizes: it never backfires
	var backfire := quality == RecognitionResult.Quality.BACKFIRE

	# --- verb (form)
	var intended := src.ending if _endings.has(src.ending) else "burst"
	var form := "burst" if backfire else intended          # a backfire explodes at the wand tip
	ex["intended_form"] = intended

	# --- adverbs
	var size := clampi(src.size_class, RecognitionResult.Size.SMALL, RecognitionResult.Size.LARGE)
	var charge := charge_of(src)
	var loops := 0
	var dots := 0
	for g in src.glyphs:
		loops += maxi(g.loops, 0)
		dots += maxi(g.dots, 0)
	var copies := clampi(1 + dots, 1, Tuning.i("casting.max_copies"))
	if intended == "wall":
		copies = mini(copies, Tuning.i("duel.max_walls"))
	var subj_flip := -1.0 if subj_g != null and subj_g.polarity != RecognitionResult.Polarity.NORMAL else 1.0
	var pay_flip := -1.0 if payload_glyph_polarity != RecognitionResult.Polarity.NORMAL else 1.0

	# --- what it does to the world: body (subject) + contact (payload); a reversed glyph flips heat and push
	var e1 := element(subject)
	var e2 := element(payload)
	var body := {"heat": e1["heat"] * subj_flip, "wet": e1["wet"], "charge": e1["charge"], "push": e1["push"] * subj_flip}
	var contact := {"school": payload, "heat": e2["heat"] * pay_flip, "wet": e2["wet"], "charge": e2["charge"], "push": e2["push"] * pay_flip}
	ex["body"] = body
	ex["contact"] = contact
	spec.heat = clampf(float(body["heat"]) + float(contact["heat"]), -1.0, 1.0)
	spec.wet = clampf(float(body["wet"]) + float(contact["wet"]), 0.0, 1.0)
	spec.charge_e = clampf(float(body["charge"]) + float(contact["charge"]), -1.0, 1.0)
	spec.push = float(body["push"]) + float(contact["push"])
	var dmg := String(school(subject).get("damage", "blunt"))
	if dmg == "none" and payload != "":
		dmg = String(school(payload).get("damage", "none"))
	spec.damage_kind = dmg

	# --- power: the stroke's own strength, then the channels outside the stroke (capped), then the penalties
	var base := charge
	if copies > 1:
		base *= Tuning.f("casting.dot_copy_power")
	if quality == RecognitionResult.Quality.CRUMBLE:
		base *= Tuning.f("quality.crumble_power")
	elif backfire:
		base *= Tuning.f("quality.backfire_power")
	if payload == "arcane":
		base *= Tuning.f("spell.arcane_payload_power")
	if echo:
		base *= Tuning.f("casting.echo_power")
	if perfect and not ctx.ranked and not homing:
		base *= Tuning.f("quality.perfect_power")      # ranked: a discount only, never power ("דיוק מעל 0.9 נותן הנחה ולא עוצמה")
	var boosts := 1.0
	if ctx.stance == CastContext.STANDING:
		boosts *= Tuning.f("casting.standing_power")
	var crescendo := not echo and not homing and ctx.crescendo_due(subject, ctx.now - r.duration_s)
	if crescendo:
		boosts *= Tuning.f("casting.crescendo_power")
	if ctx.siphon:
		boosts *= Tuning.f("casting.siphon_volume")
	var cap := Tuning.f("casting.channel_power_cap")
	ex["channels"] = boosts
	ex["channels_capped"] = boosts > cap
	ex["crescendo"] = crescendo
	var power := base * minf(boosts, cap)
	if homing:
		power *= Tuning.f("homing.power")
	spec.power = power
	spec.charge = charge

	# --- geometry and time
	var radius := Tuning.f("spell.radius_m." + form) * _size_entry("spell.size_radius", size)
	radius *= 1.0 + absf(float(body["push"])) * Tuning.f("spell.subject_push_width")
	radius *= 1.0 + absf(float(contact["push"])) * Tuning.f("spell.payload_push_blast")
	radius *= pow(charge, Tuning.f("spell.charge_radius_exp"))
	spec.radius_m = radius
	spec.duration_s = Tuning.f("spell.duration_s." + form) * (1.0 + Tuning.f("casting.loops_duration_step") * float(loops))
	spec.bounces = loops if form == "bolt" else 0
	spec.copies = copies
	spec.spread_deg = Tuning.f("spell.copy_spread_deg") if copies > 1 else 0.0
	spec.arc = src.arc

	# --- body physics: speed, mass, momentum
	var matter := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(e1["mass"])) * _size_entry("spell.size_mass", size)
	var speed := 0.0
	var mass := matter * power
	if form == "bolt":
		var v0 := _size_entry("spell.bolt_speed_mps", src.speed_class)
		var hs := Tuning.f("homing.speed") if homing else 1.0
		var slow := _size_entry("spell.size_speed", size) * pow(charge, -Tuning.f("spell.charge_speed_exp")) / (1.0 + float(e1["mass"]) * Tuning.f("spell.mass_speed_drag"))
		speed = v0 * hs * slow
		mass = matter * v0 * hs * power / maxf(speed, 1e-6)
		if ctx.stance == CastContext.RUNNING:
			var fwd := ctx.caster_velocity.length()
			var lateral := Vector3.ZERO
			if ctx.aim_dir != Vector3.ZERO:
				var aim := ctx.aim_dir.normalized()
				fwd = ctx.caster_velocity.dot(aim)
				lateral = ctx.caster_velocity - aim * fwd
			speed = maxf(0.0, speed + fwd)
			ex["carry_velocity"] = ctx.caster_velocity
			ex["carry_lateral"] = lateral
	elif form == "raise":
		speed = Tuning.f("spell.raise_speed_mps")
	spec.speed_mps = speed
	spec.mass_kg = mass
	ex["momentum"] = mass * speed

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
	parts["base"] = float(school(subject).get("base_cost", 12.0))
	parts["size"] = _size_entry("mana.size_cost", size)
	parts["charge"] = charge_cost_of(src)
	parts["copies"] = float(copies)
	parts["payload"] = Tuning.f("mana.payload_cost") if drawn_payload else 1.0
	parts["perfect"] = Tuning.f("quality.perfect_cost") if perfect and not homing else 1.0
	parts["form"] = float(ending(intended).get("cost", 1.0))
	var reps := ctx.repeats(subject, intended)
	ex["repeats"] = reps
	parts["repeat"] = pow(1.0 + Tuning.f("mana.repeat_tax"), float(reps))
	parts["water"] = Tuning.f("mana.in_water_cost") if ctx.stance == CastContext.IN_WATER and subject == "water" else 1.0
	parts["siphon"] = Tuning.f("casting.siphon_mana") if ctx.siphon else 1.0
	parts["echo"] = Tuning.f("mana.echo_cost") if echo else 1.0
	var cost := 1.0
	for k: String in parts:
		cost *= float(parts[k])
	ex["cost_parts"] = parts

	var focus_cost := 0.0
	if ctx.burning and subject != "water" and subject != "ice":
		focus_cost += Tuning.f("focus.burning_extra") * r.duration_s * Tuning.f("focus.drain_drawing_per_s")
	var spark := size == RecognitionResult.Size.SMALL and intended == "burst" and not drawn_payload and ctx.mana < cost
	ex["spark"] = spark
	if spark:
		# the spark floor: a small Burst is always castable, paid in focus ("רצפה של ניצוץ")
		spec.mana_cost = 0.0
		spec.blood_debt = 0.0
		focus_cost += Tuning.f("focus.spark_cost")
	else:
		spec.mana_cost = cost
		spec.blood_debt = maxf(0.0, cost - maxf(ctx.mana, 0.0))   # cast in debt: the shortfall bleeds from the casting arm
	spec.focus_cost = focus_cost
	if intended == "beam":
		ex["beam_mana_per_s"] = cost * Tuning.f("beam.drain_cost_per_s")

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
	spec.combo = String(combo.get("name", ""))
	if not combo.is_empty():
		ex["combo_result"] = String(combo.get("result", ""))
	var rule := order_rule(subject, payload)
	if rule != "":
		ex["order_rule"] = rule
	spec.name = spell_name(subject, payload, form, subj_flip < 0.0)
	spec.color = Color.html(String(school(subject).get("color", "#ffffff")))
	spec.set_meta(META, ex)
	return spec


## "Steam Lance": the combo word (or the subject's adjective, "-payload adjective" when the pair has no name) + the
## form's noun. A reversed subject takes the form's noun_reversed if it has one ("Stone Pit"), else "Inverse ...".
static func spell_name(subject: String, payload: String, form: String, reversed: bool) -> String:
	var e := ending(form)
	var noun := String(e.get("noun", form.capitalize()))
	var flipped_noun := reversed and e.has("noun_reversed")
	if flipped_noun:
		noun = String(e["noun_reversed"])
	var words := adjective(subject)
	if payload != "" and payload != subject:
		var combo := combo_of(subject, payload)
		words = String(combo["name"]) if not combo.is_empty() else "%s-%s" % [adjective(subject), adjective(payload)]
	var n := "%s %s" % [words, noun]
	if reversed and not flipped_noun:
		n = "Inverse " + n
	return n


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
