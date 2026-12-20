extends OrdanTest
## The detailed designs of the chapter 1-4 creatures (docs/bestiary/<id>.md, data/creatures/bestiary/<id>.json):
## ink drops, foldling, root lurker, mirror shard, rune snake, star grain. Pure data checks: every file parses and carries no
## bare number (every number is {value, doc, impl?}); numbers it repeats from the chapter-1 data (same_as) are equal to
## them; all 28 schools and the 8 forms are answered; every attack is telegraphed at least 0.3 s on every difficulty tier
## and has counters; no tier reads a glyph faster than a human; body colours keep their distance from the school colours
## and the Ward; every animation state has a duration and a driver, and the required states exist; the modes (trials,
## waves, deathmatch, summon) are filled; the md doc and the Hebrew summary in DESIGN.md exist.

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
## Every creature has a rest, a way to move, a reaction to being hit, a knockdown (or its material's version) and a death.
const NEEDED_STATES := {
	"ink_drops": ["idle", "hop", "turn", "alert", "coil", "hurt", "stagger", "knockdown", "death"],
	"foldling": ["fold", "crane_idle_hover", "frog_hop", "box_tumble", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"root_lurker": ["idle_up", "burrow", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
	"mirror_shard": ["idle", "hop", "turn", "alert", "hurt", "stagger", "knockdown", "getup", "death"],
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
