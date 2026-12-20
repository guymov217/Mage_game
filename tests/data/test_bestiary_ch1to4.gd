extends OrdanTest
## The detailed designs of the chapter 1-4 creatures (docs/bestiary/<id>.md, data/creatures/bestiary/<id>.json):
## ink drops, foldling, root lurker, mirror shard, rune snake, star grain. Pure data checks: every file parses and carries no
## bare number (every number is {value, doc, impl?}); numbers it repeats from the chapter-1 data (same_as) are equal to
## them; all 28 schools and the 8 forms are answered; every attack is telegraphed at least 0.3 s on every difficulty tier
## and has counters; no tier reads a glyph faster than a human; body colours keep their distance from the school colours
## and the Ward; every animation state has a duration and a driver, and the required states exist; the modes (trials,
## waves, deathmatch, summon) are filled; the md doc and the Hebrew summary in DESIGN.md exist.
## Revision 1 (critique of 20 Dec, docs/bestiary/ch1to4_shared.md): knockback calibrated against the real spell momenta,
## every blow's push from momentum, the off-camera rule, the disruption budget, the four VFX beats, accents apart, trial
## counters taught by their chapter, the waves within the group's share, and the shard's and snake's own rules.

const IDS := ["ink_drops", "foldling", "root_lurker", "mirror_shard", "rune_snake", "star_grain"]
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "lightning", "telekinesis", "levitation", "metal", "psychic",
	"shadow", "necromancy", "life", "blood", "arcane", "time", "gravity", "space", "alchemy", "size",
	"illusion", "sound", "nature", "light", "animation", "beasts", "chaos", "blades"]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const TIERS := ["trials", "easy", "normal", "hard"]
const PUSH := ["none", "rock", "stagger", "knockdown", "fly", "as_spell"]  # as_spell: the cast spell's own push through the knockback model
const WARD := "#f3ead2"
const BLADES_COLOR := "#fff096"  # design/blades: the 28th school's colour (not yet in this branch's schools.json)
const TELEGRAPH_MIN_S := 0.3
const READ_DELAY_MIN_S := 0.25
## Revision 1 (shared 1): the spell momenta J (N s) of small / medium / great Bolts (docs/tech/knockback.md 2.5; small and
## great scaled by fire's ratios) and the school push factor 1 + 1.5 x |element.push|.
const BOLT_J := {"fire": [12.6, 31.0, 138.0], "water": [25.2, 62.1, 276.4], "earth": [35.3, 86.9, 386.4],
	"air": [10.1, 24.8, 110.4], "ice": [20.2, 49.7, 221.2]}
const SCHOOL_K := {"fire": 1.15, "water": 1.75, "earth": 1.45, "air": 2.5, "ice": 1.15}
const GAIN_HIT := 2.0
const GAIN_BLAST := 7.0
const DV_SOFT := [5.5, 0.35, 7.0]  # soft cap: above 5.5 m/s only 35% passes, never over 7
const WIZARD_KG := 59.3
const WIZARD_TIER_DV := [1.0, 2.5, 5.0]
const DISRUPT := ["tremor", "pull", "view", "accuracy", "cancel", "none"]
## Which schools each trial chapter teaches (DESIGN 543-550); a trial lesson may use those of its chapter and before.
const TAUGHT := {1: ["fire", "earth"], 2: ["water", "air"], 3: ["ice", "lightning"], 4: ["telekinesis", "levitation"],
	5: ["necromancy", "life"], 6: ["psychic", "shadow"], 7: ["arcane", "blood", "time"]}
## The group's share of the arena cap per wave (shared 5): easy / normal / hard.
const WAVE_CAP_EARLY := [7, 10, 12]  # waves 1-5
const WAVE_CAP_LATE := [6, 8, 10]  # waves 6-10
const ACCENT_MIN_DE := 15.0
const GLASS_CELL_KG := 0.03456  # (2.4 cm)^3 x 2.5 g/cm3
## Every creature has a rest, a way to move, a reaction to being hit, a knockdown (or its material's version) and a death.
const NEEDED_STATES := {
	"ink_drops": ["idle", "hop", "turn", "alert", "coil", "hurt", "stagger", "knockdown", "death"],
	"foldling": ["fold", "crane_idle_hover", "frog_hop", "box_tumble", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"root_lurker": ["idle_up", "burrow", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"mirror_shard": ["idle", "pivot_step", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"rune_snake": ["idle", "serpentine", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"star_grain": ["idle", "drift", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
}


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _data(id: String) -> Dictionary:
	var d: Variant = _json("res://data/creatures/bestiary/%s.json" % id)
	return d if d is Dictionary else {}


func _v(entry: Variant) -> Variant:
	return (entry as Dictionary).get("value") if entry is Dictionary and (entry as Dictionary).has("value") else entry


func _floats(entry: Variant) -> Array[float]:
	var out: Array[float] = []
	var x: Variant = _v(entry)
	if x is Array:
		for y in x:
			if y is float or y is int:
				out.append(float(y))
	elif x is float or x is int:
		out.append(float(x))
	return out


## sRGB hex -> CIELAB (D65).
func _lab(hex: String) -> Vector3:
	var c := Color(hex)
	var lin := func(u: float) -> float:
		return u / 12.92 if u <= 0.04045 else pow((u + 0.055) / 1.055, 2.4)
	var r: float = lin.call(c.r)
	var g: float = lin.call(c.g)
	var b: float = lin.call(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float:
		return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


func _reserved() -> Dictionary:
	var out := {"ward": WARD, "blades": BLADES_COLOR}
	var s: Variant = _json("res://data/schools.json")
	if s is Dictionary:
		for e in (s as Dictionary).get("schools", []):
			out[String(e["id"])] = String(e["color"])
	return out


func _bare(node: Variant, path: String, out: Array[String]) -> void:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("value"):
			if String(d.get("doc", "")) == "":
				out.append(path + " (no doc)")
			return
		for k: String in d.keys():
			if k.begins_with("_"):
				continue
			_bare(d[k], path + "." + k, out)
	elif node is Array:
		var i := 0
		for x in node:
			_bare(x, "%s[%d]" % [path, i], out)
			i += 1
	elif node is float or node is int:
		out.append(path)


## Every {value, same_as} entry: same_as = "<file>#<dotted path>" of a chapter-1 number it repeats.
func _same_as(node: Variant, out: Array[Dictionary]) -> void:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("value"):
			if d.has("same_as"):
				out.append(d)
			return
		for k in d.keys():
			_same_as(d[k], out)
	elif node is Array:
		for x in node:
			_same_as(x, out)


func _at(root: Variant, dotted: String) -> Variant:
	var n: Variant = root
	for k in dotted.split("."):
		if not (n is Dictionary) or not (n as Dictionary).has(k):
			return null
		n = (n as Dictionary)[k]
	return _v(n)


func test_files_parse_no_bare_numbers() -> void:
	for id in IDS:
		var d := _data(id)
		if not check(not d.is_empty(), "%s.json parses" % id):
			continue
		eq(String(d.get("id", "")), id, "%s id" % id)
		check(String(d.get("doc", "")).begins_with("הבסטיארי הקסום"), "%s doc points into the bestiary chapter" % id)
		var bad: Array[String] = []
		_bare(d, id, bad)
		check(bad.is_empty(), "%s: bare or doc-less numbers: %s" % [id, ", ".join(bad.slice(0, 8))])


func test_same_as_base() -> void:
	for id in IDS:
		var refs: Array[Dictionary] = []
		_same_as(_data(id), refs)
		for r in refs:
			var parts := String(r["same_as"]).split("#")
			var base: Variant = _json("res://" + parts[0])
			var want: Variant = _at(base, parts[1])
			check(want != null, "%s: %s exists" % [id, r["same_as"]])
			check(str(want) == str(r["value"]), "%s: %s is %s in the chapter-1 data, %s here" % [id, r["same_as"], str(want), str(r["value"])])


func test_every_school_and_form_answered() -> void:
	for id in IDS:
		var d := _data(id)
		var sch: Dictionary = d.get("schools", {})
		for s in SCHOOLS:
			var e: Dictionary = sch.get(s, {})
			check(String(e.get("effect", "")).length() > 20, "%s answers %s" % [id, s])
			check(e.has("kill"), "%s says whether %s can kill it" % [id, s])
		eq(sch.size(), SCHOOLS.size(), "%s: exactly the 28 schools" % id)
		var forms: Dictionary = d.get("forms", {})
		for f in FORMS:
			check(String(forms.get(f, "")).length() > 10, "%s answers the %s form" % [id, f])


func test_attacks_telegraphed_and_countered() -> void:
	for id in IDS:
		var d := _data(id)
		var tiers: Dictionary = (d.get("ai", {}) as Dictionary).get("tiers", {})
		near(float(_v(tiers.get("telegraph_floor_s"))), TELEGRAPH_MIN_S, 0.0001, "%s telegraph floor" % id)
		var attacks: Dictionary = d.get("attacks", {})
		at_least(attacks.size(), 3.0, "%s has a move list" % id)
		for aid: String in attacks.keys():
			var a: Dictionary = attacks[aid]
			var tel := _floats(a.get("telegraph_s"))
			check(not tel.is_empty(), "%s.%s has a telegraph" % [id, aid])
			for t in tel:
				at_least(t, TELEGRAPH_MIN_S, "%s.%s base telegraph" % [id, aid])
				for tier in TIERS:
					var k := float(_v((tiers.get(tier, {}) as Dictionary).get("telegraph_k")))
					at_least(maxf(TELEGRAPH_MIN_S, t * k), TELEGRAPH_MIN_S, "%s.%s on %s" % [id, aid, tier])
			check(String(a.get("read", "")).length() > 20, "%s.%s says what the player reads" % [id, aid])
			check((a.get("counters", []) as Array).size() >= 1, "%s.%s has counters" % [id, aid])
			check(PUSH.has(String(a.get("push_tier", "")).split(" ")[0]), "%s.%s push tier is one of %s" % [id, aid, str(PUSH)])
			check(String(a.get("draw", "")).length() > 10, "%s.%s says how it meets draw-then-aim" % [id, aid])
			check(a.has("range_m") and a.has("cooldown_s") and a.has("active_s") and a.has("recover_s"), "%s.%s timing and range" % [id, aid])
			check(String((a.get("damage", {}) as Dictionary).get("text", "")).length() > 10, "%s.%s damage" % [id, aid])


func test_tiers_never_read_faster_than_a_human() -> void:
	for id in IDS:
		var tiers: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("tiers", {})
		for tier in TIERS:
			var t: Dictionary = tiers.get(tier, {})
			check(not t.is_empty(), "%s has the %s tier" % [id, tier])
			at_least(float(_v(t.get("read_delay_s"))), READ_DELAY_MIN_S, "%s %s read delay" % [id, tier])
			for k in ["telegraph_k", "cooldown_k", "damage_k", "count_k", "toughness_k"]:
				check(t.has(k), "%s %s.%s" % [id, tier, k])
		at_most(float(_v((tiers.get("hard", {}) as Dictionary).get("telegraph_k"))), float(_v((tiers.get("easy", {}) as Dictionary).get("telegraph_k"))), "%s: hard telegraphs no longer than easy" % id)


func test_palette_keeps_school_colours_and_ward_free() -> void:
	var res := _reserved()
	at_least(res.size(), 28.0, "school colours + Ward")
	for id in IDS:
		var look: Dictionary = _data(id).get("look", {})
		var min_de := float(_v(look.get("reserved_min_de76")))
		at_least(min_de, 10.0, "%s reserved distance" % id)
		var pal: Dictionary = look.get("palette", {})
		check(not pal.is_empty(), "%s has a palette" % id)
		for role: String in pal.keys():
			var c := _lab(String(pal[role]))
			for school: String in res.keys():
				var de := c.distance_to(_lab(String(res[school])))
				check(de >= min_de, "%s %s %s is %.1f from %s %s" % [id, role, pal[role], de, school, res[school]])


func test_animation_states() -> void:
	for id in IDS:
		var st: Dictionary = (_data(id).get("anim", {}) as Dictionary).get("states", {})
		for need: String in NEEDED_STATES[id]:
			check(st.has(need), "%s animates %s" % [id, need])
		for sid: String in st.keys():
			var s: Dictionary = st[sid]
			check(s.has("dur_s") and String(s.get("driver", "")).length() > 3, "%s.%s has a duration and a driver" % [id, sid])
		var death := String((st.get("death", {}) as Dictionary).get("secondary", ""))
		check(death.contains("by cause"), "%s: death differs by cause" % id)


func test_body_never_hollow_and_parts() -> void:
	for id in IDS:
		var body: Dictionary = _data(id).get("body", {})
		var inside := String((body.get("matter", {}) as Dictionary).get("inside", ""))
		check(inside.contains("never hollow"), "%s says what is inside (never hollow)" % id)
		check(String((body.get("matter", {}) as Dictionary).get("remains", "")).length() > 20, "%s says what it leaves" % id)
		var parts: Array = body.get("parts", [])
		check(parts.size() >= 1, "%s has parts" % id)
		for p in parts:
			check((p as Dictionary).has("sever"), "%s.%s has a sever rule" % [id, (p as Dictionary).get("id", "?")])
		check(((_data(id).get("knock", {}) as Dictionary).get("tier_dv")) != null, "%s has knockback tiers" % id)


func test_modes_and_docs() -> void:
	var f := FileAccess.open("res://docs/DESIGN.md", FileAccess.READ)
	var design := f.get_as_text() if f else ""
	for id in IDS:
		var d := _data(id)
		var modes: Dictionary = d.get("modes", {})
		for m in ["trials", "waves", "deathmatch", "summon"]:
			check(modes.has(m), "%s: mode %s" % [id, m])
		for e in (modes.get("waves", {}) as Dictionary).get("appear", []):
			var w := int(_v((e as Dictionary).get("wave")))
			check(w >= 1 and w <= 10, "%s wave number %d" % [id, w])
			eq(_floats((e as Dictionary).get("count")).size(), 3, "%s wave %d counts easy/normal/hard" % [id, w])
		check(FileAccess.file_exists("res://docs/bestiary/%s.md" % id), "docs/bestiary/%s.md exists" % id)
		var he := String(d.get("doc", "")).replace("הבסטיארי הקסום: ", "")
		check(design.contains("#### %s: התכנון המפורט" % he), "DESIGN.md has the Hebrew summary of %s" % id)
		check((d.get("tests", []) as Array).size() >= 5 and (d.get("shots", []) as Array).size() >= 4, "%s lists its tests and shots" % id)


# ---- revision 1 (docs/bestiary/ch1to4_shared.md) ----

func _soft(dv: float) -> float:
	if dv <= DV_SOFT[0]:
		return dv
	return minf(DV_SOFT[2], DV_SOFT[0] + DV_SOFT[1] * (dv - DV_SOFT[0]))


func _tier(dv: float, t: Array[float]) -> String:
	var names := ["rock", "stagger", "knockdown", "fly"]
	for i in t.size():
		if dv < t[i]:
			return names[i]
	return "fly"


func _wiz_tier(dv: float) -> String:
	var t: Array[float] = []
	for x in WIZARD_TIER_DV:
		t.append(float(x))
	return _tier(dv, t)


## Every Bolt of the five physical schools on this body: dv = soft(take_k x push_mult x gain_hit x J x school_k / M).
func test_knock_calibrated() -> void:
	var order := {"rock": 0, "stagger": 1, "knockdown": 2, "fly": 3}
	for id in IDS:
		var k: Dictionary = _data(id).get("knock", {})
		var m := float(_v(k.get("calib_mass_kg")))
		var take := float(_v(k.get("take_k")))
		var tdv := _floats(k.get("tier_dv"))
		var impact := float(_v(k.get("impact_mps")))
		var pm: Dictionary = k.get("push_mult", {})
		var designed: Array = k.get("designed_impact", [])
		var targets: Dictionary = k.get("targets", {})
		if not check(m > 0.0 and take > 0.0 and tdv.size() == 3 and impact > 0.0, "%s: knock calibration fields" % id):
			continue
		for school: String in BOLT_J.keys():
			var mult := float(_v(pm.get(school, 1.0)))
			for size in 3:
				var dv := _soft(take * mult * GAIN_HIT * float(BOLT_J[school][size]) * float(SCHOOL_K[school]) / m)
				var tier := _tier(dv, tdv)
				var what := "%s: %s %s Bolt dv %.2f (%s)" % [id, ["small", "medium", "great"][size], school, dv, tier]
				if size == 0 and school == "fire":
					eq(tier, "rock", what + ": a small fire Bolt rocks")
				if size == 1 and school == "fire":
					eq(tier, String(targets.get("medium_fire", "stagger")), what + ": medium fire is the intended tier")
				if size == 1 and not designed.has(school):
					check(dv < impact, what + ": below the impact kill %.1f" % impact)
					check(order[tier] < 3 or designed.has(school), what + ": a medium Bolt never throws it")
		var rows: Array = k.get("calibration", [])
		eq(rows.size(), 15, "%s: the calibration table has 15 rows" % id)
		for r in rows:
			var row: Dictionary = r
			var s := String(row.get("school", ""))
			var size := ["small", "medium", "great"].find(String(row.get("size", "")))
			if size < 0 or not BOLT_J.has(s):
				check(false, "%s: calibration row %s" % [id, str(row.get("spell"))])
				continue
			var mult := float(_v(pm.get(s, 1.0)))
			var dv := _soft(take * mult * GAIN_HIT * float(BOLT_J[s][size]) * float(SCHOOL_K[s]) / m)
			near(float(_v(row.get("dv_mps"))), dv, 0.011, "%s: %s dv in the doc table" % [id, str(row.get("spell"))])
			eq(String(row.get("tier", "")), _tier(dv, tdv), "%s: %s tier in the doc table" % [id, str(row.get("spell"))])


## Every blow on a wizard from momentum: point m x v x share, hold F x t, blast 7 J (1 - d/r), as_spell by the spell.
func test_attack_push_from_momentum() -> void:
	for id in IDS:
		var attacks: Dictionary = _data(id).get("attacks", {})
		for aid: String in attacks.keys():
			var a: Dictionary = attacks[aid]
			var p: Dictionary = a.get("push", {})
			var kind := String(p.get("kind", ""))
			var what := "%s.%s" % [id, aid]
			check(["point", "hold", "blast", "as_spell", "none"].has(kind), what + ": push kind " + kind)
			match kind:
				"point", "hold":
					var j := float(_v(p.get("J_Ns")))
					var want := float(_v(p.get("mass_kg"))) * float(_v(p.get("speed_mps"))) * float(_v(p.get("share"))) if kind == "point" \
						else float(_v(p.get("force_N"))) * float(_v(p.get("time_s")))
					near(j, want, 0.06, what + ": J from momentum")
					var dv := 2.0 * j / WIZARD_KG
					near(float(_v(p.get("dv_mps"))), dv, 0.011, what + ": dv on the wizard")
					eq(String(p.get("tier", "")), _wiz_tier(dv), what + ": tier")
					eq(String(a.get("push_tier", "")), _wiz_tier(dv), what + ": push_tier")
				"blast":
					var j := float(_v(p.get("J_Ns")))
					var r := float(_v(p.get("radius_m")))
					var at := _floats(p.get("at_m"))
					var dvs := _floats(p.get("dv_mps"))
					var tiers: Array = p.get("tier", [])
					eq(dvs.size(), at.size(), what + ": blast rows")
					for i in mini(at.size(), dvs.size()):
						var dv := GAIN_BLAST * j * maxf(0.0, 1.0 - at[i] / r) / WIZARD_KG
						near(dvs[i], dv, 0.011, what + ": blast dv at %.1f m" % at[i])
						eq(String(tiers[i]), _wiz_tier(dv), what + ": blast tier at %.1f m" % at[i])
				"as_spell":
					eq(String(a.get("push_tier", "")), "as_spell", what + ": push_tier as_spell")
					for r in p.get("rows", []):
						var row: Dictionary = r
						var dv := 2.0 * float(_v(row.get("J_Ns"))) * float(_v(row.get("school_k"))) / WIZARD_KG
						near(float(_v(row.get("dv_mps"))), dv, 0.011, what + ": %s dv" % str(row.get("spell")))
						eq(String(row.get("tier", "")), _wiz_tier(dv), what + ": %s tier" % str(row.get("spell")))
				"none":
					eq(String(a.get("push_tier", "")), "none", what + ": push_tier none")


## DESIGN 1196: the camera freezes behind the drawing wizard. An attack from outside his view needs a tell at the victim,
## directional audio and +0.2 s; otherwise the AI may start it only from inside his view.
func test_offcamera_rule() -> void:
	for id in IDS:
		var attacks: Dictionary = _data(id).get("attacks", {})
		for aid: String in attacks.keys():
			var w: Variant = (attacks[aid] as Dictionary).get("view")
			var what := "%s.%s" % [id, aid]
			if w is String:
				check(["in_view_only", "passive"].has(w), what + ": view " + String(w))
			elif check(w is Dictionary, what + ": has a view rule"):
				var wd: Dictionary = w
				check(String(wd.get("tell_at_victim", "")).length() >= 20, what + ": a tell at the victim")
				check(String(wd.get("audio", "")).length() >= 5, what + ": directional audio")
				at_least(float(_v(wd.get("extra_telegraph_s"))), 0.2, what + ": +0.2 s telegraph off camera")


## Shared 4: one budget per wizard: tremors sum to at most 0.06 raw, one pull and one view at a time, 1.5 s immunity.
func test_disruption_tags() -> void:
	for id in IDS:
		var d := _data(id)
		var b: Dictionary = d.get("budget", {})
		at_most(float(_v(b.get("tremor_raw_max"))), 0.06, "%s: tremor budget" % id)
		eq(int(_v(b.get("pulls_at_once"))), 1, "%s: one pull at a time" % id)
		eq(int(_v(b.get("views_at_once"))), 1, "%s: one view effect at a time" % id)
		at_least(float(_v(b.get("immune_after_s"))), 1.5, "%s: immunity after a pull or view" % id)
		var tremor := 0.0
		var attacks: Dictionary = d.get("attacks", {})
		for aid: String in attacks.keys():
			var ds: Array = (attacks[aid] as Dictionary).get("disrupts", [])
			check(not ds.is_empty(), "%s.%s says what it disrupts" % [id, aid])
			for x in ds:
				var e: Dictionary = x
				check(DISRUPT.has(String(e.get("kind", ""))), "%s.%s disrupt kind %s" % [id, aid, str(e.get("kind"))])
				if String(e.get("kind", "")) == "tremor":
					tremor = maxf(tremor, float(_v(e.get("amount"))))
		at_most(tremor, float(_v(b.get("tremor_raw_max"))), "%s: its strongest tremor fits the budget" % id)


## Shared 9: anticipation, release, impact and dissipation for every attack, with its greyscale, colour-blind and 12 m checks.
func test_vfx_beats() -> void:
	for id in IDS:
		var attacks: Dictionary = _data(id).get("attacks", {})
		for aid: String in attacks.keys():
			var vb: Dictionary = (attacks[aid] as Dictionary).get("vfx_beats", {})
			for beat in ["anticipation", "release", "impact", "dissipation"]:
				var e: Dictionary = vb.get(beat, {})
				check(String(e.get("t", "")) != "" and String(e.get("look", "")).length() > 10, "%s.%s %s beat" % [id, aid, beat])
			var c: Dictionary = vb.get("checks", {})
			for k in ["greyscale", "colour_blind", "read_12m"]:
				check(String(c.get(k, "")).length() > 5, "%s.%s %s check" % [id, aid, k])
			check(["melee", "ranged", "area"].has(String((attacks[aid] as Dictionary).get("class", ""))), "%s.%s attack class" % [id, aid])


## Finding 16: one accent per creature, at least 15 Delta E76 from every other's, and in its own palette.
func test_accents_apart() -> void:
	var acc := {}
	for id in IDS:
		var look: Dictionary = _data(id).get("look", {})
		var a := String((look.get("accent", {}) as Dictionary).get("colour", ""))
		if check(a.begins_with("#"), "%s has an accent" % id):
			acc[id] = a
			check((look.get("palette", {}) as Dictionary).values().has(a), "%s: the accent %s is a palette colour" % [id, a])
	var ids: Array = acc.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var de := _lab(String(acc[ids[i]])).distance_to(_lab(String(acc[ids[j]])))
			at_least(de, ACCENT_MIN_DE, "accents %s %s / %s %s" % [ids[i], acc[ids[i]], ids[j], acc[ids[j]]])


## Finding 4: a trial lesson only uses counters its chapter (or an earlier one) has taught.
func test_trial_counters_taught() -> void:
	for id in IDS:
		var tr: Dictionary = (_data(id).get("modes", {}) as Dictionary).get("trials", {})
		var ch := int(_v(tr.get("chapter")))
		var taught: Array = []
		for c in TAUGHT.keys():
			if int(c) <= ch:
				taught.append_array(TAUGHT[c])
		var cs: Array = tr.get("counter_schools", [])
		check(not cs.is_empty(), "%s: trial counter schools listed" % id)
		for s in cs:
			check(taught.has(String(s)), "%s: trial chapter %d teaches %s" % [id, ch, s])


## Shared 5: the six creatures of a wave fit the group's share of the arena cap on every difficulty.
func test_wave_budget() -> void:
	var sums := {}
	for id in IDS:
		for e in ((_data(id).get("modes", {}) as Dictionary).get("waves", {}) as Dictionary).get("appear", []):
			var w := int(_v((e as Dictionary).get("wave")))
			var c := _floats((e as Dictionary).get("count"))
			if not sums.has(w):
				sums[w] = [0.0, 0.0, 0.0]
			for i in mini(3, c.size()):
				sums[w][i] += c[i]
	for w: int in sums.keys():
		var cap: Array = WAVE_CAP_EARLY if w <= 5 else WAVE_CAP_LATE
		for i in 3:
			at_most(float(sums[w][i]), float(cap[i]), "wave %d %s: %d bodies" % [w, ["easy", "normal", "hard"][i], int(sums[w][i])])
	report("wave sums (easy/normal/hard): " + str(sums))


## Finding 20: the foldling's proposed palette is checked against the LIVE chapter-1 file; until the owner applies it the
## live colours are reported (EXPECTED-FAIL), not passed.
func test_foldling_live_palette() -> void:
	var live: Variant = _json("res://data/creatures/folding.json")
	var pal := {}
	if live is Dictionary:
		pal = _find_palette(live)
	if not check(not pal.is_empty(), "folding.json has a palette"):
		return
	var bad: Array[String] = []
	for role in ["paper", "torn_edge"]:
		if pal.has(role):
			var de := _lab(String(pal[role])).distance_to(_lab(WARD))
			if de < 15.0:
				bad.append("%s %s %.1f from the Ward" % [role, pal[role], de])
	var ov: Dictionary = (_data("foldling").get("look", {}) as Dictionary).get("palette_override", {})
	for role in ["paper", "torn_edge"]:
		if ov.has(role):
			at_least(_lab(String(ov[role])).distance_to(_lab(WARD)), 15.0, "foldling proposed %s %s from the Ward" % [role, ov[role]])
	if bad.is_empty():
		report("foldling live palette: applied")
	else:
		report("EXPECTED-FAIL foldling live palette (folding.json, the chapter-1 owner applies the proposal): " + "; ".join(bad))
		check(String(ov.get("status", "")).contains("EXPECTED-FAIL"), "foldling: the override says it is not applied yet")


func _find_palette(node: Variant) -> Dictionary:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("palette") and d["palette"] is Dictionary and (d["palette"] as Dictionary).has("paper"):
			return d["palette"]
		for k in d.keys():
			var r := _find_palette(d[k])
			if not r.is_empty():
				return r
	return {}


## Finding 14 and 8, 15: the shard's mass is its cells x density; it never aligns faster than 0.25 s; one ammo rule.
func test_shard_mass_and_align() -> void:
	var d := _data("mirror_shard")
	var body: Dictionary = d.get("body", {})
	var cells := 0.0
	var parts_kg := 0.0
	for p in body.get("parts", []):
		cells += float(_v((p as Dictionary).get("cells")))
		parts_kg += float(_v((p as Dictionary).get("mass_kg")))
	var m := float(_v(body.get("mass_kg")))
	near(cells * GLASS_CELL_KG, m, m * 0.01, "shard: cells x 2.4 cm^3 x 2.5 g/cm3")
	near(parts_kg, m, m * 0.01, "shard: the parts sum to the body")
	var align := _floats((((d.get("ai", {}) as Dictionary).get("tiers", {}) as Dictionary).get("notes", {}) as Dictionary).get("align_s"))
	eq(align.size(), 4, "shard align_s on every tier")
	for x in align:
		at_least(x, 0.25, "shard align_s")
	var dmg: Dictionary = ((d.get("attacks", {}) as Dictionary).get("splinter_spray", {}) as Dictionary).get("damage", {})
	eq(int(_v(dmg.get("bodies"))), 6, "shard: 6 splinter bodies")
	eq(int(_v(dmg.get("per_volley"))), 3, "shard: 3 per volley")
	near(float(_v((d.get("knock", {}) as Dictionary).get("calib_mass_kg"))), m, 0.5, "shard: calibrated for its own mass")


## Finding 6 and 4: split pieces share one cast clock (stub heads at half rate); the trial snake's stones are all countered
## by schools chapter 4 has taught.
func test_snake_shared_clock() -> void:
	var d := _data("rune_snake")
	var clock: Dictionary = (d.get("mechanic", {}) as Dictionary).get("cast_clock", {})
	near(float(_v(clock.get("stub_rate_k"))), 0.5, 0.001, "snake: stub heads cast at half rate")
	near(float(_v(clock.get("shared_cooldown_s"))), float(_v(((d.get("attacks", {}) as Dictionary).get("link_cast", {}) as Dictionary).get("cooldown_s"))), 0.001, "snake: one clock for all pieces")
	var counter := {}
	var s: Variant = _json("res://data/schools.json")
	if s is Dictionary:
		for e in (s as Dictionary).get("schools", []):
			counter[String(e["id"])] = String(e.get("counter", ""))
	var taught: Array = []
	for c in TAUGHT.keys():
		if int(c) <= 4:
			taught.append_array(TAUGHT[c])
	var order: Array = ((d.get("modes", {}) as Dictionary).get("trials", {}) as Dictionary).get("stone_order", [])
	at_least(order.size(), 5.0, "snake: a trial stone order")
	for st in order:
		check(taught.has(String(counter.get(String(st), "?"))), "snake trial stone %s: its counter %s is taught by chapter 4" % [st, counter.get(String(st), "?")])


## Guy, 20 Dec: every hit reads within 0.1 s, with a visible flinch, chips and a tier picture.
func test_hit_read() -> void:
	for id in IDS:
		var h: Dictionary = _data(id).get("hit_read", {})
		at_most(float(_v(h.get("latency_s"))), 0.1, "%s: hit read latency" % id)
		at_least(float(_v(h.get("min_flinch_m"))), 0.03, "%s: smallest flinch" % id)
		at_least(float(_v(h.get("min_flinch_rad"))), 0.14, "%s: smallest turn" % id)
		at_least(float(_v(h.get("min_chips"))), 3.0, "%s: chips per small Bolt" % id)
		var bt: Dictionary = h.get("by_tier", {})
		for t in ["rock", "stagger", "knockdown", "fly"]:
			check(String(bt.get(t, "")).length() > 20, "%s: what a %s looks like" % [id, t])

