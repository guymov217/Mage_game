class_name BotBrain
extends RefCounted
## The duel bot's pure choices. The eyes delay the foe's visible state before
## handing it over. All random choices share this duellist's own seeded stream.

var rank: Dictionary
var rules: Dictionary
var rng := RandomNumberGenerator.new()


func _init(profile: Dictionary, tactics: Dictionary, seed_: int) -> void:
	rank = profile
	rules = tactics
	rng.seed = seed_


static func tier(table: Dictionary, level: int) -> Dictionary:
	var row := {}
	for key: String in table:
		row[key] = table[key][level - 1]
	return row


static func delay_s(row: Dictionary, floor_s: float) -> float:
	return maxf(float(row.reaction_s), floor_s)


func aim_error() -> Vector2:
	return Vector2(rng.randfn(), rng.randfn()) * deg_to_rad(float(rank.aim_error_deg))


## Decide once per threat. Rolling every physics step would turn a modest
## chance to defend into an almost guaranteed response on every tier.
func defend(me: Dictionary, threat: String) -> String:
	if me.down or me.airborne:
		return ""
	# Going sideways may still leave us inside a widening fan. Try the
	# pane first and give it only one roll, even when the dash is down.
	if threat == "wide" and me.can_ward and rng.randf() < float(rank.ward_p):
		return "ward"
	if threat == "blast" and rng.randf() < float(rank.dodge_p):
		return "jump"
	if threat != "blast" and me.can_dash and rng.randf() < float(rank.dodge_p):
		return "dodge"
	if threat != "wide" and me.can_ward and rng.randf() < float(rank.ward_p):
		return "ward"
	return ""


## Infer a danger from delayed colours and visible motion. Prefer the
## soonest approaching trail to an unfinished drawing. The table describes
## what a player might expect, not the actual size or landing point.
func mixed_threat(pos: Vector3, right: Vector3, foe: Dictionary, incoming: Array, profiles: Dictionary) -> Dictionary:
	var pair := String(foe.get("pair", ""))
	var side := 0.0
	var soonest := INF
	for p: Dictionary in incoming:
		var key := String(p.get("pair", ""))
		if not profiles.has(key):
			continue
		var v: Vector3 = p.vel
		var delta := pos - (p.pos as Vector3)
		if delta.dot(v) <= 0.0:
			continue
		var time := delta.dot(v) / v.length_squared()
		var offset := delta - v * time
		var row: Dictionary = profiles[key]
		var margin := float(rules.danger_m) + float(p.radius)
		if row.shape == "cone":
			margin += float(row.radius) * (v * time).length()
		elif row.shape in ["wave", "pool", "cloud", "burst", "ring", "corridor", "vortex", "fan"]:
			margin += float(row.radius)
		if offset.length() <= margin and time < soonest:
			soonest = time
			pair = key
			side = signf(offset.dot(right))
	if not profiles.has(pair):
		return {}
	var shape := String(profiles[pair].shape)
	var wide := shape in ["cone", "wave", "fan", "plane", "ring", "vortex", "burst"]
	var retreat := shape in ["cloud", "pool", "roll", "wave", "burst"]
	return {"pair": pair, "side": side, "retreat": retreat, "wide": wide, "flight": is_finite(soonest)}


## Called once per encounter. Clear a narrow lane laterally, and leave
## ground hazards behind instead of advancing into them.
func escape(me: Dictionary, hazard: Dictionary, walking: Vector2) -> Vector2:
	if me.down or me.airborne or rng.randf() >= float(rank.read_p):
		return Vector2.ZERO
	var side := float(hazard.side)
	if is_zero_approx(side):
		side = -1.0 if walking.x < 0.0 else 1.0
	return Vector2(side, -1.0 if hazard.retreat else 0.0).normalized()


## Strafe between attacks. Close an open gap, or step out from behind
## cover if the foe has stepped out of sight.
func footwork(distance: float, covered: bool) -> Vector2:
	var side := -1.0 if rng.randi_range(0, 1) == 0 else 1.0
	if covered:
		return Vector2(side, 0)
	var range_m := float(rules.duel_m if rank.aim_arms else rules.close_from_m)
	if distance > range_m:
		return Vector2(side * float(rules.strafe_k), 1.0).normalized()
	if distance < float(rules.retreat_at_m):
		return Vector2(side * float(rules.strafe_k), -1.0).normalized()
	return Vector2(side * float(rules.strafe_k), 0.0)


## A recipe for the hand to try. The pen, its owner's injuries and the actual
## recognizer decide what comes out. A bot on low mana rests or tries a spark.
func attack(me: Dictionary, foe: Dictionary, symbols: Array) -> Dictionary:
	var dist := (me.pos as Vector3).distance_to(foe.pos)
	var close := dist < float(rules.burst_m)
	var low := float(me.mana) < float(rules.reserve)
	var rich := float(me.mana) >= float(rules.surplus)
	# Trained casters keep the same reserve up close. Otherwise each
	# precision attempt can replace the spark with a bolt, wound the
	# casting arm and restart the regeneration delay before it expires.
	if low and (not close or rank.aim_arms):
		return {}
	var form := "bolt"
	if close and (low or rng.randf() < float(rules.burst_p)):
		form = "burst"
	elif rich and not foe.down and rng.randf() < float(rules.alternate_p):
		var choices: Array = rank.forms.duplicate()
		choices.erase("bolt")
		choices.erase("burst")
		if not choices.is_empty():
			form = choices[rng.randi_range(0, choices.size() - 1)]
	var n := mini(int(rank.schools), symbols.size())
	var i := rng.randi_range(0, n - 1)
	# A trained duellist gets close enough to make an aimed shot count.
	# A raised pane calls for power. An exposed target calls for a point.
	var precise: bool = bool(rank.aim_arms) and not foe.ward and rng.randf() < float(rules.precision_p)
	if precise:
		form = "bolt"
		var preferred: Array = rules.piercing
		var j := symbols.find(preferred[rng.randi_range(0, preferred.size() - 1)])
		if j >= 0 and j < n:
			i = j
	var glyphs := [symbols[i]]
	if rich and not precise and bool(rank.chains) and n > 1 and form == "bolt" and rng.randf() < float(rules.chain_p):
		glyphs.append(symbols[(i + rng.randi_range(1, n - 1)) % n])
	var size_i := 0 if low else 1
	if rich and (precise or foe.ward or foe.down or rng.randf() < float(rules.heavy_p)):
		size_i = 2
	var power_s := float(rules.windup_s) if rich and foe.ward else 0.0
	if precise and rich:
		power_s = float(rules.charge_s)
	return {"symbols": glyphs, "ending": form, "size": rules.sizes[size_i], "noise": rank.noise,
		"charge_s": power_s, "speed": float(rules.speed) * float(rank.speed_k),
		"delay": rng.randf_range(0, float(rules.wait_s)) if bool(rank.hold_charge) else 0.0,
		"feint": not low and rng.randf() < float(rank.feint_p),
		"echo": me.can_echo and not low and bool(rank.echo) and rng.randf() < float(rules.echo_p),
		"high": precise, "arm": bool(rank.aim_arms) and foe.drawing and rng.randf() < float(rank.read_p)}
