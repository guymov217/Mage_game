class_name CreatureDef
extends RefCounted
## A creature's design file, data/creatures/bestiary/<id>.json, read into the shape the shared framework runs on
## (docs/bestiary/FRAMEWORK.md). The files were written by several hands in two schemas; this is the one place that knows both:
##   numbers     every {value, doc, impl?} leaf unwrapped to its value
##   moves       `attacks` (or `moves` when it holds attack dicts): {id: {telegraph_s, active_s, recover_s, cooldown_s, range_m [lo, hi],
##               hit {kind, mass_kg, speed_mps, J_Ns, radius_m, can_sever}, push_tier, anim, interrupt}} (CreatureMoves)
##   tiers       ai.tiers / ai.difficulty: {trials, easy, normal, hard: {telegraph_k, cooldown_k, damage_k, count_k, read_delay_s,
##               toughness_k, aggression, moves}} with the floor telegraph_floor_s (CreatureBrain)
##   poses       anim.poses: {name: {"section.channel": rad}} (CreatureAnimator); states: anim.states / animations
##   react       its row in data/creatures/react.json (CreatureReactData.of)
## Read once per id (cached). A file that is missing gives {} and the creature runs on the trial's own numbers.

const DIR := "res://data/creatures/bestiary/"
const TIERS := ["trials", "easy", "normal", "hard"]

static var _cache: Dictionary = {}


static func ids() -> Array:
	var out := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out


## The normalized definition of `id` ({} when there is no file).
static func load_def(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var path := DIR + id + ".json"
	if not FileAccess.file_exists(path):
		_cache[id] = {}
		return {}
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary:
		push_error("CreatureDef: %s does not parse" % path)
		_cache[id] = {}
		return {}
	var d: Dictionary = unwrap(raw)
	var out := {"id": id, "raw": d, "moves": _moves(d), "tiers": _tiers(d), "poses": _poses(d), "states": _states(d),
		"react": CreatureReactData.of(id, id, float(_mass(d)))}
	_cache[id] = out
	return out


## Every {value, doc, impl, why} leaf replaced by its value; docs dropped.
static func unwrap(v: Variant) -> Variant:
	if v is Dictionary:
		var dv: Dictionary = v
		if dv.has("value"):
			var extra := false
			for k in dv:
				if not (str(k) in ["value", "doc", "impl", "why", "md", "note"]):
					extra = true
					break
			if not extra:
				return unwrap(dv.value)
		var out := {}
		for k in dv:
			if str(k) in ["doc", "md", "_about"]:
				continue
			out[k] = unwrap(dv[k])
		return out
	if v is Array:
		var out := []
		for x in v:
			out.append(unwrap(x))
		return out
	return v


static func _mass(d: Dictionary) -> float:
	var b: Variant = d.get("body", {})
	if b is Dictionary:
		for k in ["mass_kg", "total_mass_kg", "mass"]:
			var m: Variant = (b as Dictionary).get(k)
			if m is float or m is int:
				return float(m)
			if m is Array and not (m as Array).is_empty() and ((m as Array)[0] is float or (m as Array)[0] is int):
				var s := 0.0
				for x in m:
					s += float(x)
				return s
	return 1.0


static func _num(v: Variant, fallback := 0.0) -> float:
	if v is float or v is int:
		return float(v)
	if v is Array and not (v as Array).is_empty() and ((v as Array)[0] is float or (v as Array)[0] is int):
		return float((v as Array)[0])
	return fallback


## Its attacks in one shape (CreatureMoves). A move with no telegraph number is not a move (a rule, a passive).
static func _moves(d: Dictionary) -> Dictionary:
	var src: Dictionary = {}
	for key in ["attacks", "moves"]:
		var a: Variant = d.get(key)
		if a is Dictionary:
			for id in a:
				if (a as Dictionary)[id] is Dictionary and ((a as Dictionary)[id] as Dictionary).has("telegraph_s"):
					src[id] = a[id]
	var out := {}
	for id in src:
		var m: Dictionary = src[id]
		var rng: Variant = m.get("range_m", [0.0, 2.0])
		var lo := 0.0
		var hi := 2.0
		if rng is Array and (rng as Array).size() >= 2:
			lo = _num((rng as Array)[0])
			hi = _num((rng as Array)[1], 2.0)
		else:
			hi = _num(rng, 2.0)
		var hit: Dictionary = m.get("hit", {}) if m.get("hit") is Dictionary else {}
		var push: Variant = m.get("push", m.get("push_tier", ""))
		var tier := str(push.get("tier", "")) if push is Dictionary else str(push)
		out[id] = {"id": str(id), "telegraph_s": _num(m.telegraph_s, 0.3), "active_s": _num(m.get("active_s", 0.1), 0.1),
			"recover_s": _num(m.get("recover_s", 0.4), 0.4), "cooldown_s": _num(m.get("cooldown_s", 2.0), 2.0), "range_m": [lo, hi],
			"hit": {"kind": str(hit.get("kind", "blunt")), "mass_kg": _num(hit.get("mass_kg", 0.0)), "speed_mps": _num(hit.get("speed_mps", 0.0)),
				"J_Ns": _num(hit.get("J_Ns", 0.0)), "radius_m": _num(hit.get("radius_m", 0.0)), "can_sever": bool(hit.get("can_sever", false))},
			"push_tier": tier, "anim": str(m.get("anim", id)) if m.get("anim", id) is String else str(id),
			"interrupt": str(m.get("interrupt", "")) if m.get("interrupt", "") is String else "", "src": m}
	return out


## A move's tell on a difficulty tier (CreatureMoves.telegraph_of): telegraph_s x telegraph_k, never under the floor
## (moves.telegraph_floor_s 0.3 s, or the file's own higher floor).
static func telegraph_of(def: Dictionary, id: String, difficulty: String) -> float:
	var tiers: Dictionary = def.get("tiers", {})
	var tier: Dictionary = tiers.get(difficulty, tiers.get("normal", {}))
	var floor_s := maxf(CreatureReactData.f("moves.telegraph_floor_s"), float(tiers.get("telegraph_floor_s", 0.0)))
	return maxf(floor_s, float(def.moves[id].telegraph_s) * float(tier.get("telegraph_k", 1.0)))


## Its difficulty tiers (CreatureBrain), every tier present (a missing one is normal's), the telegraph floor kept.
static func _tiers(d: Dictionary) -> Dictionary:
	var ai: Dictionary = d.get("ai", {}) if d.get("ai") is Dictionary else {}
	var t: Dictionary = {}
	for key in ["tiers", "difficulty"]:
		if ai.get(key) is Dictionary:
			t = ai[key]
			break
	var base := {"telegraph_k": 1.0, "cooldown_k": 1.0, "damage_k": 1.0, "count_k": 1.0, "read_delay_s": 0.35, "toughness_k": 1.0,
		"aggression": 0.75, "moves": ["all"]}
	var out := {"telegraph_floor_s": _num(t.get("telegraph_floor_s", CreatureReactData.f("moves.telegraph_floor_s")))}
	var normal: Dictionary = t.get("normal", {}) if t.get("normal") is Dictionary else {}
	for name in TIERS:
		var row: Dictionary = base.duplicate()
		for k in normal:
			row[k] = normal[k]
		if t.get(name) is Dictionary:
			for k in t[name]:
				row[k] = t[name][k]
		out[name] = row
	return out


## Its keyed poses: name -> {"section.channel": rad} (numbers only).
static func _poses(d: Dictionary) -> Dictionary:
	var out := {}
	for key in ["anim", "animations"]:
		var a: Variant = d.get(key)
		if a is Dictionary and (a as Dictionary).get("poses") is Dictionary:
			for name in a.poses:
				var p: Variant = a.poses[name]
				if p is Dictionary:
					var q := {}
					for ch in p:
						if p[ch] is float or p[ch] is int:
							q[str(ch)] = float(p[ch])
					out[str(name)] = q
	return out


## Its animation states as written (CreatureAnimator.play reads dur_s and keys [[t, pose]]).
static func _states(d: Dictionary) -> Dictionary:
	var out := {}
	for key in ["anim", "animations"]:
		var a: Variant = d.get(key)
		if not a is Dictionary:
			continue
		var s: Variant = (a as Dictionary).get("states", a)
		if s is Dictionary:
			for name in s:
				if s[name] is Dictionary and name != "poses":
					out[str(name)] = s[name]
	return out
