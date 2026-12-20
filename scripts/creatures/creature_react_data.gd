class_name CreatureReactData
extends RefCounted
## The shared spell-reaction layer's numbers (docs/bestiary/REACTIONS.md 2.12): data/creatures/react.json, read once. A creature's
## row is found by its cid, then by its model (CreatureReactData.of). Also the oracle of REACTIONS 4.1 in GDScript (predict): the
## same formula CreatureKnock runs, on any J, so a test compares the body's push with it (and tools/react_oracle.py writes the
## same rows into data/creatures/react_oracle.json: test_creature_framework_data keeps the two equal).
## Knockback's own numbers (knockback.*) are read from data/tuning.json and never copied here.

const PATH := "res://data/creatures/react.json"
const TIERS := ["rock", "stagger", "knockdown", "fly"]

static var _data: Dictionary = {}
static var _by_model: Dictionary = {}
static var _jref := -1.0


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_by_model.clear()
		for id: String in _data.creatures:
			for m in (_data.creatures[id] as Dictionary).get("models", [id]):
				_by_model[String(m)] = id
	return _data


static func shared() -> Dictionary:
	return data().shared


## A shared number (react.json "shared"), by dotted path ("read.onset_s").
static func f(key: String) -> float:
	var v: Variant = shared()
	for k in key.split("."):
		v = (v as Dictionary).get(k)
	return float(v)


static func arr(key: String) -> Array:
	var v: Variant = shared()
	for k in key.split("."):
		v = (v as Dictionary).get(k)
	return v as Array


## The react.json id for a creature (its cid, else its model, else the cid's family: "foldling_crane" -> "foldling").
static func id_of(cid: String, model := "") -> String:
	var all: Dictionary = data().creatures
	if model != "" and _by_model.has(model):
		return String(_by_model[model])
	if all.has(cid):
		return cid
	if _by_model.has(cid):
		return String(_by_model[cid])
	for id: String in all:
		if cid.begins_with(id):
			return id
	return ""


## The row for (cid, model), or a row made from its mass alone (a new creature with no row yet still reacts: free mount, the
## wizard's tiers, take by the rule; FRAMEWORK.md says to add the row).
static func of(cid: String, model := "", mass := 1.0) -> Dictionary:
	var id := id_of(cid, model)
	if id != "":
		return data().creatures[id]
	return {"M": mass, "class": "medium", "mount": ["free"], "tier_dv": Tuning.arr("knockback.tier_dv"), "answers": {},
		"max_tier": "fly", "H_m": 1.0, "boss": false, "matter": "flesh", "style": "soft", "models": [], "section_matter": {},
		"loose": [], "sever": {}, "no_sever": false, "cry_schools": [], "_default": true}


## The medium fire Bolt's J as the running grammar composes it (REACTIONS 2.1.2 "J_ref, read at run time"): the missile's matter
## (spell.missile_mass_kg x (spell.mass_floor + fire's element mass) x spell.size_mass[1]) at the Bolt speed of a medium stroke
## (spell.bolt_speed_mps[J_ref_speed_class]) and a standing cast (casting.standing_power), charge 1: Grammar.compose's own
## arithmetic for that Bolt. A grammar that changes any of these moves J_ref with it, so the ladder holds.
static func j_ref() -> float:
	if _jref > 0.0:
		return _jref
	var e: Dictionary = Grammar.school("fire").get("element", {})
	if e.is_empty():
		_jref = f("J_ref_fallback")
		return _jref
	var sizes: Array = Tuning.arr("spell.size_mass")
	var speeds: Array = Tuning.arr("spell.bolt_speed_mps")
	var matter := Tuning.f("spell.missile_mass_kg") * (Tuning.f("spell.mass_floor") + float(e.get("mass", 0.0))) * float(sizes[mini(1, sizes.size() - 1)])
	_jref = matter * float(speeds[mini(int(f("J_ref_speed_class")), speeds.size() - 1)]) * Tuning.f("casting.standing_power")
	return _jref


## take_k (REACTIONS 2.1.2): min(1, take_ref x a x M / (gain_hit x J_ref x tier_ref_k)); a row's own take_k only with its `take_k_why`.
static func take_k(row: Dictionary, J_ref := -1.0) -> float:
	if row.has("take_k_why"):
		return float(row.take_k)
	var jr := J_ref if J_ref > 0.0 else j_ref()
	var t: Array = row.tier_dv
	return minf(1.0, f("take_ref") * float(t[0]) * float(row.M) / (Tuning.f("knockback.gain_hit") * jr * Tuning.f("knockback.tier_ref_k")))


## The take for this hit: blasts take x blast_take_x; a vapour body takes its energy or its solid share by the school.
static func take_for(row: Dictionary, school: String, blast: bool, J_ref := -1.0) -> float:
	var m: Array = row.mount
	var tk := take_k(row, J_ref)
	if String(m[0]) == "vapour":
		tk = float(m[2]) if school in ["earth", "ice", "metal", "necromancy"] else float(m[1])
	return minf(1.0, tk * f("blast_take_x")) if blast else tk


## m/s of the tier point per N s of push, by mount (REACTIONS 2.1.3).
static func conv(row: Dictionary, point: bool, M := -1.0) -> float:
	var m: Array = row.mount
	var mass := M if M > 0.0 else float(row.M)
	match String(m[0]):
		"hung":
			var lh := float(m[1]) if point else float(m[2])
			var lc := float(m[2])
			var rg := float(m[3])
			return lh * lc / (mass * (lc * lc + rg * rg))
		"lever":
			var h := float(m[1]) if point else 1.0
			return h * float(m[2]) / float(m[3])
	return 1.0 / maxf(mass, 0.001)


## The creature's tiers [a, b, c] in its phase (REACTIONS 2.7.6: a and b x the phase's multiplier, c clamped at fly_cap).
static func tiers(row: Dictionary, phase := "") -> Array:
	var t: Array = row.tier_dv
	var x := 1.0
	if phase != "" and (row.get("phases", {}) as Dictionary).has(phase):
		x = float(row.phases[phase])
	var c: Variant = t[2]
	if c != null:
		c = minf(f("fly_cap"), float(c) * x) if x != 1.0 else float(c)
	return [float(t[0]) * x, float(t[1]) * x, c]


static func max_tier(row: Dictionary) -> int:
	return maxi(0, TIERS.find(String(row.get("max_tier", "fly"))))


## The oracle (REACTIONS 4.1): [dv m/s of the tier point (soft-capped, a stagger held), tier] for a spell of `school` with momentum
## `J` (point) or blast power `J` at `blast` = [d, r], on `row` (phase: a boss phase). `k`: the event's push factor (< 0: the school's).
static func predict(row: Dictionary, school: String, J: float, blast: Array = [], phase := "", k := -1.0, J_ref := -1.0, M := -1.0) -> Array:
	var sk := k if k > 0.0 else KnockbackModel.school_k(school)
	var point := blast.is_empty()
	var take := take_for(row, school, not point, J_ref)
	var P := 0.0
	if point:
		P = Tuning.f("knockback.gain_hit") * J * take * sk
	else:
		P = Tuning.f("knockback.gain_blast") * J * sk * maxf(0.0, 1.0 - float(blast[0]) / float(blast[1])) * take
	return ladder(row, school, P * conv(row, point, M), sk, point, phase)


## [dv, tier] for `raw` m/s of the tier point's speed change (P x take x conv): the school's named answer (point hits), else
## KnockbackModel.tier_for on the creature's ladder (a stagger held to stagger_dv_k x b), at most its max tier. The one rule
## predict and CreatureKnock share.
static func ladder(row: Dictionary, school: String, raw: float, sk: float, point: bool, phase := "") -> Array:
	var t := tiers(row, phase)
	var hd := f("hit_down_k") * float(t[1])
	var dv := 0.0
	var tier := 0
	var answers: Dictionary = row.get("answers", {})
	if answers.has(school) and point:
		var a: Array = answers[school]
		dv = KnockbackModel.soft_dv(raw * float(a[0]))
		tier = mini(int(a[1]), KnockbackModel.tier_of(dv, false, t, hd))
	else:
		tier = KnockbackModel.tier_for(raw, sk, false, point, t, hd)
		dv = KnockbackModel.soft_dv(raw)
		if tier == KnockbackModel.STAGGER:
			dv = minf(dv, f("stagger_dv_k") * float(t[1]))
	tier = mini(tier, max_tier(row))
	return [dv, tier]


## The boss phase a row's `phases` names for this creature now: memory.react_phase when its AI sets one, else the phase at its
## memory.stage (the row's phases in order), else "" (no phase).
static func phase_of(row: Dictionary, memory: Dictionary) -> String:
	var ph: Dictionary = row.get("phases", {})
	if ph.is_empty():
		return ""
	var named := String(memory.get("react_phase", ""))
	if ph.has(named):
		return named
	var keys := ph.keys()
	return String(keys[clampi(int(memory.get("stage", 0)), 0, keys.size() - 1)])


## The matter a section is made of (its row's section_matter, else the body's).
static func matter_of(row: Dictionary, section := "") -> String:
	var sm: Dictionary = row.get("section_matter", {})
	return String(sm.get(section, row.get("matter", "flesh")))


## Its flinch style (REACTIONS 2.5): rigid, soft, liquid, vapour or chain.
static func style_of(row: Dictionary, section := "") -> String:
	if section != "" and (row.get("section_matter", {}) as Dictionary).has(section):
		return String((shared().styles as Dictionary).get(matter_of(row, section), "soft"))
	return String(row.get("style", "soft"))


## The read bar (REACTIONS 2.5): [d1 by 0.1 s, d2 in all] in metres for a body `H` m tall.
static func read_bar(H: float) -> Array:
	var r: Dictionary = shared().read
	var caps: Array = r.caps
	var d1 := minf(float(caps[0]), maxf(float(r.d1[0]), float(r.d1[1]) * H))
	var d2 := minf(float(caps[1]), maxf(float(r.d2[0]), float(r.d2[1]) * H))
	return [d1, d2]
