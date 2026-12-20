extends OrdanTest
## The detailed designs of four bosses (docs/bestiary/<id>.md, data/creatures/bestiary/<id>.json): Heart of the Pot, Devouring
## Cloud, The Open Tome, Ink Whale. Pure data checks:
## - every file parses, carries no bare number ({value, doc, impl}), and the numbers it repeats from beasts/chapter1 (same_as)
##   still equal them;
## - all 28 schools and the 8 forms are answered;
## - every attack is telegraphed >= 0.3 s on every tier, says what the player reads, how to counter it and how it meets
##   draw-then-aim, belongs to a phase, and its push tier is recomputed from its momentum through the knockback model
##   (gain_hit 2.0, gain_blast 7.0, a 59.3 kg wizard, tiers 1.0 / 2.5 / 5.0 m/s);
## - the boss is a puzzle with phases (every phase's attacks exist), a wear path, an end, an intro, a defeat, a win count per
##   tier and a core of a real school;
## - no tier reads a glyph faster than a human;
## - the body's parts add up to its mass, it says what is inside (never hollow) and what it leaves;
## - body colours keep their distance from every school colour, blades and the Ward (CIE76);
## - the animation set has rest, locomotion, turn, intro, alert, hurt, stagger, knockdown, getup, a phase change and a death by
##   cause, each with a duration and a driver;
## - bosses appear only in boss waves (5 and 10), never as deathmatch creatures or summons; the md file and the Hebrew summary exist.

const IDS := ["pot_heart", "devouring_cloud", "open_tome", "ink_whale"]
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "lightning", "telekinesis", "levitation", "metal", "psychic",
	"shadow", "necromancy", "life", "blood", "arcane", "time", "gravity", "space", "alchemy", "size",
	"illusion", "sound", "nature", "light", "animation", "beasts", "chaos", "blades"]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const TIERS := ["trials", "easy", "normal", "hard"]
const PUSH_KINDS := ["point", "blast", "as_spell", "none"]
const TIER_NAMES := ["rock", "stagger", "knockdown", "fly"]
const TIER_DV := [1.0, 2.5, 5.0]   # data/tuning.json knockback.tier_dv (origin/combat/knockback)
const GAIN_HIT := 2.0              # knockback.gain_hit
const GAIN_BLAST := 7.0            # knockback.gain_blast
const WIZ_KG := 59.3               # docs/tech/knockback.md 1: the measured wizard
const WARD := "#f3ead2"            # CLAUDE.md: the Ward stays neutral warm white
const BLADES_COLOR := "#fff096"    # design/blades: the 28th school's colour (not yet in this branch's schools.json)
const TELEGRAPH_MIN_S := 0.3
const READ_DELAY_MIN_S := 0.25
const BOSS_WAVES := [5, 10]        # DESIGN "מצבים": a boss every fifth wave
const NEEDED_STATES := ["idle", "turn", "intro", "alert", "hurt", "stagger", "knockdown", "getup", "phase_change", "death"]
const LOCOMOTION := {"pot_heart": "root_creep", "devouring_cloud": "drift", "open_tome": "glide", "ink_whale": "swim"}
const WIN_COUNT := {"pot_heart": "heart_hits", "devouring_cloud": "breaks", "open_tome": "solving_hits", "ink_whale": "solving_hits"}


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


## The knockback tier a push gives a 59.3 kg wizard at the hit (point) or the blast's centre.
func _tier(push: Dictionary) -> String:
	var kind := String(push.get("kind", ""))
	var j := float(_v(push.get("J_Ns", 0.0)))
	var dv := 0.0
	if kind == "point":
		dv = GAIN_HIT * j / WIZ_KG
	elif kind == "blast":
		dv = GAIN_BLAST * j / WIZ_KG
	else:
		return kind
	var t := 0
	while t < TIER_DV.size() and dv >= TIER_DV[t]:
		t += 1
	return TIER_NAMES[t]


func test_files_parse_no_bare_numbers() -> void:
	for id in IDS:
		var d := _data(id)
		if not check(not d.is_empty(), "%s.json parses" % id):
			continue
		eq(String(d.get("id", "")), id, "%s id" % id)
		check(d.get("boss") is Dictionary and not (d["boss"] as Dictionary).is_empty(), "%s is a boss (its boss block)" % id)
		check(String(d.get("doc", "")).begins_with("הבסטיארי הקסום"), "%s doc points into the bestiary chapter" % id)
		var bad: Array[String] = []
		_bare(d, id, bad)
		check(bad.is_empty(), "%s: bare or doc-less numbers: %s" % [id, ", ".join(bad.slice(0, 8))])
		var refs: Array[Dictionary] = []
		_same_as(d, refs)
		for r in refs:
			var parts := String(r["same_as"]).split("#")
			var want: Variant = _at(_json("res://" + parts[0]), parts[1])
			check(want != null, "%s: %s exists" % [id, r["same_as"]])
			check(str(want) == str(r["value"]), "%s: %s is %s on beasts/chapter1, %s here" % [id, r["same_as"], str(want), str(r["value"])])


func test_every_school_and_form_answered() -> void:
	for id in IDS:
		var d := _data(id)
		var sch: Dictionary = d.get("schools", {})
		for s in SCHOOLS:
			var e: Dictionary = sch.get(s, {})
			check(String(e.get("effect", "")).length() > 20, "%s answers %s" % [id, s])
			check(e.has("kill") and e.has("state"), "%s says whether %s can kill it and what state it leaves" % [id, s])
		eq(sch.size(), SCHOOLS.size(), "%s: exactly the 28 schools" % id)
		var forms: Dictionary = d.get("forms", {})
		for f in FORMS:
			check(String(forms.get(f, "")).length() > 10, "%s answers the %s form" % [id, f])


func test_attacks_telegraphed_pushed_and_phased() -> void:
	for id in IDS:
		var d := _data(id)
		var tiers: Dictionary = (d.get("ai", {}) as Dictionary).get("tiers", {})
		near(float(_v(tiers.get("telegraph_floor_s"))), TELEGRAPH_MIN_S, 0.0001, "%s telegraph floor" % id)
		var phase_ids: Array[String] = []
		for p in (d.get("boss", {}) as Dictionary).get("phases", []):
			phase_ids.append(String((p as Dictionary).get("id", "")))
		var attacks: Dictionary = d.get("attacks", {})
		at_least(attacks.size(), 5.0, "%s has a full move list" % id)
		var body_or_blast := 0
		for aid: String in attacks.keys():
			var a: Dictionary = attacks[aid]
			var tel := float(_v(a.get("telegraph_s")))
			at_least(tel, TELEGRAPH_MIN_S, "%s.%s base telegraph" % [id, aid])
			for tier in TIERS:
				var k := float(_v((tiers.get(tier, {}) as Dictionary).get("telegraph_k")))
				at_least(tel * k, TELEGRAPH_MIN_S, "%s.%s telegraph on %s (never below the floor, even before the clamp)" % [id, aid, tier])
			check(String(a.get("read", "")).length() > 20, "%s.%s says what the player reads" % [id, aid])
			check((a.get("counters", []) as Array).size() >= 1, "%s.%s has counters" % [id, aid])
			check(String(a.get("draw", "")).length() > 10, "%s.%s says how it meets draw-then-aim" % [id, aid])
			eq(_floats(a.get("range_m")).size(), 2, "%s.%s range [min, max]" % [id, aid])
			check(a.has("cooldown_s") and a.has("active_s") and a.has("recover_s"), "%s.%s timing" % [id, aid])
			check(String((a.get("damage", {}) as Dictionary).get("text", "")).length() > 10, "%s.%s damage" % [id, aid])
			var push: Dictionary = a.get("push", {})
			var kind := String(push.get("kind", ""))
			check(PUSH_KINDS.has(kind), "%s.%s push kind %s" % [id, aid, kind])
			eq(String(a.get("push_tier", "")).split(" ")[0], _tier(push), "%s.%s push tier from its momentum" % [id, aid])
			if kind == "blast":
				check(float(_v(push.get("radius_m", 0.0))) > 0.0, "%s.%s blast radius" % [id, aid])
			if kind in ["point", "blast"] and _tier(push) != "rock":
				body_or_blast += 1
			var ph: Array = a.get("phases", [])
			check(not ph.is_empty(), "%s.%s belongs to a phase" % [id, aid])
			for p in ph:
				check(phase_ids.has(String(p)), "%s.%s phase %s exists" % [id, aid, p])
		check(body_or_blast >= 1, "%s has at least one move that staggers or more by its own body or blast" % id)


func test_boss_puzzle_phases_and_core() -> void:
	for id in IDS:
		var d := _data(id)
		var boss: Dictionary = d.get("boss", {})
		var attacks: Dictionary = d.get("attacks", {})
		var phases: Array = boss.get("phases", [])
		at_least(phases.size(), 2.0, "%s has phases" % id)
		var used := {}
		for p in phases:
			var pd: Dictionary = p
			for k in ["id", "enter", "cadence", "change"]:
				check(String(pd.get(k, "")) != "", "%s phase %s.%s" % [id, pd.get("id", "?"), k])
			for a in pd.get("attacks", []):
				check(attacks.has(String(a)), "%s phase %s attack %s exists" % [id, pd.get("id", "?"), a])
				used[String(a)] = true
		for aid: String in attacks.keys():
			check(used.has(aid), "%s.%s is used by a phase" % [id, aid])
		for k in ["puzzle", "guarded", "wear", "enrage", "end", "intro", "defeat"]:
			check(String(boss.get(k, "")).length() > 20, "%s boss.%s" % [id, k])
		var win := _floats(boss.get(WIN_COUNT[id]))
		eq(win.size(), 4, "%s %s per tier" % [id, WIN_COUNT[id]])
		for i in win.size():
			at_least(win[i], 1.0, "%s %s on %s" % [id, WIN_COUNT[id], TIERS[i]])
			if i > 0:
				at_least(win[i], win[i - 1], "%s %s never drops with the tier" % [id, WIN_COUNT[id]])
		var core: Dictionary = boss.get("core", {})
		check(String(core.get("name", "")) != "", "%s core name" % id)
		check(SCHOOLS.has(String(core.get("school", ""))), "%s core school %s" % [id, core.get("school", "")])
		check(String(core.get("trait", "")).length() > 30, "%s core trait" % id)
		var mech: Dictionary = d.get("mechanic", {})
		check(String(mech.get("disrupts", "")) != "" and String(mech.get("beat", "")) != "", "%s says what it disrupts and how to beat it" % id)


func test_tiers_never_read_faster_than_a_human() -> void:
	for id in IDS:
		var tiers: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("tiers", {})
		for tier in TIERS:
			var t: Dictionary = tiers.get(tier, {})
			check(not t.is_empty(), "%s has the %s tier" % [id, tier])
			at_least(float(_v(t.get("read_delay_s"))), READ_DELAY_MIN_S, "%s %s read delay" % [id, tier])
			for k in ["telegraph_k", "cooldown_k", "damage_k", "count_k", "toughness_k", "aggression", "phases", "moves"]:
				check(t.has(k), "%s %s.%s" % [id, tier, k])
		at_most(float(_v((tiers.get("hard", {}) as Dictionary).get("telegraph_k"))), float(_v((tiers.get("easy", {}) as Dictionary).get("telegraph_k"))), "%s: hard telegraphs no longer than easy" % id)
		var ai: Dictionary = _data(id).get("ai", {})
		for k in ["target", "cover", "group"]:
			check(String(ai.get(k, "")).length() > 20, "%s ai.%s" % [id, k])
		at_least(float((ai.get("states", {}) as Dictionary).size()), 4.0, "%s has an AI state machine" % id)


func test_body_never_hollow_and_mass() -> void:
	for id in IDS:
		var d := _data(id)
		var body: Dictionary = d.get("body", {})
		var matter: Dictionary = body.get("matter", {})
		check(String(matter.get("inside", "")).contains("never hollow"), "%s says what is inside (never hollow)" % id)
		check(String(matter.get("remains", "")).length() > 20, "%s says what it leaves" % id)
		var parts: Array = body.get("parts", [])
		at_least(parts.size(), 3.0, "%s has parts" % id)
		var sum := 0.0
		for p in parts:
			var pd: Dictionary = p
			check(pd.has("sever") and pd.has("matter") and pd.has("joint"), "%s.%s has joint, matter and sever rule" % [id, pd.get("id", "?")])
			sum += float(_v(pd.get("mass_kg")))
		near(sum, float(_v(body.get("mass_kg"))), 0.005 * float(_v(body.get("mass_kg"))), "%s parts add up to its mass" % id)
		var dv := _floats((d.get("knock", {}) as Dictionary).get("tier_dv"))
		eq(dv.size(), 3, "%s knockback tiers" % id)
		if dv.size() == 3:
			check(dv[0] < dv[1] and dv[1] < dv[2], "%s knockback tiers ascend" % id)
		at_least(float(_v((d.get("look", {}) as Dictionary).get("read_12m_px"))), 10.0, "%s readable at 12 m" % id)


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
		var anim: Dictionary = _data(id).get("anim", {})
		var st: Dictionary = anim.get("states", {})
		var need: Array = NEEDED_STATES.duplicate()
		need.append(LOCOMOTION[id])
		for s: String in need:
			check(st.has(s), "%s animates %s" % [id, s])
		for sid: String in st.keys():
			var s: Dictionary = st[sid]
			check(s.has("dur_s") and String(s.get("driver", "")).length() > 3, "%s.%s has a duration and a driver" % [id, sid])
		check(String((st.get("death", {}) as Dictionary).get("secondary", "")).contains("by cause"), "%s: death differs by cause" % id)
		at_least(float((anim.get("poses", {}) as Dictionary).size()), 4.0, "%s has key poses" % id)
		var windups := 0
		for sid: String in st.keys():
			if sid.ends_with("_windup") or sid == "write_glyph" or sid == "surface":
				windups += 1
		at_least(float(windups), 4.0, "%s animates an anticipation for its attacks" % id)


func test_modes_and_docs() -> void:
	var f := FileAccess.open("res://docs/DESIGN.md", FileAccess.READ)
	var design := f.get_as_text() if f else ""
	for id in IDS:
		var d := _data(id)
		var modes: Dictionary = d.get("modes", {})
		for m in ["trials", "waves", "deathmatch", "summon"]:
			check(modes.has(m), "%s: mode %s" % [id, m])
		eq(int(_v((modes.get("trials", {}) as Dictionary).get("chapter"))), int(_v(d.get("chapter"))), "%s trials chapter" % id)
		var appear: Array = (modes.get("waves", {}) as Dictionary).get("appear", [])
		check(not appear.is_empty(), "%s appears in the waves" % id)
		for e in appear:
			var w := int(_v((e as Dictionary).get("wave")))
			check(BOSS_WAVES.has(w), "%s appears only in boss waves (wave %d)" % [id, w])
			eq(_floats((e as Dictionary).get("count")).size(), 3, "%s wave %d counts easy/normal/hard" % [id, w])
		check((modes.get("deathmatch", {}) as Dictionary).get("eligible", true) == false, "%s is not a deathmatch creature" % id)
		check((modes.get("summon", {}) as Dictionary).get("summonable", true) == false, "%s is not a summon" % id)
		check(FileAccess.file_exists("res://docs/bestiary/%s.md" % id), "docs/bestiary/%s.md exists" % id)
		var he := String(d.get("doc", "")).replace("הבסטיארי הקסום: ", "")
		check(design.contains("#### %s: התכנון המפורט" % he), "DESIGN.md has the Hebrew summary of %s" % id)
		check((d.get("tests", []) as Array).size() >= 5 and (d.get("shots", []) as Array).size() >= 4, "%s lists its tests and shots" % id)
