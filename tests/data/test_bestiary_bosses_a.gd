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
## Round 2 (critique of 0ffb091):
## - every aimed attack has an aim kind and a lock of at least 0.3 s that fits inside the hard telegraph (committed = the whole telegraph);
## - no windup may start while a wizard is held by the same boss (the hold rule and its grace);
## - enrage never shortens a telegraph;
## - every rig joint is in creature_rig.gd's units (kp 1/s, kd, max_speed, accel); heavy parts are slow; the cock is slower than the strike;
## - the wear threshold is reachable under the guard (exempt with a reason, or within the 75% floor);
## - body contacts follow the contact rule (m v, effective mass, or a documented cap) and point pushes equal their contact J;
## - poise lines recompute from their lever and land in the boss's own tier; a medium bolt rocks, a great earth bolt staggers;
##   an interrupt cooldown exists; every boss answers every spell (reactions);
## - glow entries keep 20 from every reserved colour; the boss camera frames every anchor (Magister camera, data/tuning.json);
## - every telegraph cue has four phases and three layers; floor tells are unique; pacing bands exist; every finding 1-20 is answered.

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
const AIM_KINDS := ["tracked", "committed", "self_area", "none"]
const RIG_KP_MAX := 120.0          # creature_rig.gd: kp is a velocity gain in 1/s (global 42, moth 84)
const RIG_KD_MAX := 1.0
const RIG_SPEED_MAX := 36.0        # joints.json tuning.max_speed
const RIG_ACCEL_MAX := 2800.0      # joints.json tuning.accel
const HEAVY_KG := 100.0            # parts this heavy are capped so they read heavy
const HEAVY_SPEED := 3.0
const HEAVY_ACCEL := 40.0
const LIGHT_BODY_KG := 6.0         # below this a contact's J is m v (as test_bestiary_hand_group)
const HOLD_GRACE_MIN_S := 0.6
const GLOW_MIN_DE := 20.0
const FRAME_MARGIN_DEG := 3.0
const MEDIUM_BOLT := [31.0, 1.15]  # docs/tech/knockback.md 2.5: medium fire bolt J, school factor
const GREAT_EARTH := [386.4, 1.45] # great charged earth bolt
const FINDINGS := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20"]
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



# ---------------------------------------------------------------------------------------------------------------- round 2

func _tier_of_boss(dv: float, tiers: Array[float]) -> int:
	var t := 0
	while t < tiers.size() and dv >= tiers[t]:
		t += 1
	return t


func test_aim_lock_on_every_aimed_attack() -> void:
	for id in IDS:
		var d := _data(id)
		var hard_k := float(_v((((d.get("ai", {}) as Dictionary).get("tiers", {}) as Dictionary).get("hard", {}) as Dictionary).get("telegraph_k")))
		var attacks: Dictionary = d.get("attacks", {})
		for aid: String in attacks.keys():
			var a: Dictionary = attacks[aid]
			var am: Dictionary = a.get("aim", {})
			var kind := String(am.get("kind", ""))
			if not check(AIM_KINDS.has(kind), "%s.%s says how it aims (%s)" % [id, aid, kind]):
				continue
			check(String(am.get("note", "")).length() > 10, "%s.%s aim note" % [id, aid])
			if kind == "tracked" or kind == "committed":
				var lock := float(_v(am.get("lock_s")))
				var tel := float(_v(a.get("telegraph_s")))
				at_least(lock, TELEGRAPH_MIN_S, "%s.%s aim lock >= 0.3 s" % [id, aid])
				if kind == "committed":
					near(lock, tel, 0.001, "%s.%s committed: the whole telegraph is the lock" % [id, aid])
				else:
					at_most(lock, tel * hard_k + 0.001, "%s.%s lock fits inside the hard telegraph" % [id, aid])
				if am.has("lock_wet_s"):
					at_least(float(_v(am["lock_wet_s"])), lock, "%s.%s wet lock is longer" % [id, aid])
					at_most(float(_v(am["lock_wet_s"])), tel * hard_k + 0.001, "%s.%s wet lock fits the hard telegraph" % [id, aid])


func test_no_windup_while_held() -> void:
	for id in IDS:
		var d := _data(id)
		var rule: Dictionary = (d.get("ai", {}) as Dictionary).get("hold_rule", {})
		check(String(rule.get("text", "")).length() > 30, "%s states the hold rule" % id)
		at_least(float(_v(rule.get("grace_s", 0.0))), HOLD_GRACE_MIN_S, "%s hold grace" % id)
		var attacks: Dictionary = d.get("attacks", {})
		for aid: String in attacks.keys():
			var h: Variant = (attacks[aid] as Dictionary).get("holds")
			if h == null:
				continue
			var hd: Dictionary = h
			check(String(hd.get("kind", "")) != "", "%s.%s hold kind" % [id, aid])
			check(float(_v(hd.get("s", 0.0))) > 0.0, "%s.%s hold has an end" % [id, aid])
			check(String(hd.get("release", "")).contains("windup") or String(hd.get("release", "")).contains("dome"), "%s.%s: a windup that would reach him releases him" % [id, aid])
			check(String(rule.get("text", "")).contains(aid) or String(rule.get("text", "")).contains("undertow") or String(rule.get("text", "")).contains("shoot"), "%s.%s is named by the hold rule" % [id, aid])


func test_enrage_never_shortens_a_telegraph() -> void:
	for id in IDS:
		var boss: Dictionary = _data(id).get("boss", {})
		var ek: Dictionary = boss.get("enrage_k", {})
		check(ek.has("telegraph_k"), "%s enrage_k.telegraph_k" % id)
		at_least(float(_v(ek.get("telegraph_k", 0.0))), 1.0, "%s: enrage never shortens a telegraph" % id)
		var txt := String(boss.get("enrage", "")).to_lower()
		check(not txt.contains("skips the"), "%s: enrage skips no tell" % id)
		check(txt.contains("telegraph") or txt.contains("lift keeps") or txt.contains("visible"), "%s: enrage text says the telegraphs stay" % id)


func test_rig_in_rig_units() -> void:
	for id in IDS:
		var d := _data(id)
		var rig: Dictionary = d.get("rig", {})
		check(not rig.is_empty() and String(rig.get("note", "")).length() > 40, "%s has a rig block" % id)
		var mass := {}
		for p in (d.get("body", {}) as Dictionary).get("parts", []):
			mass[String((p as Dictionary).get("id", ""))] = float(_v((p as Dictionary).get("mass_kg")))
			var jt := String((p as Dictionary).get("joint", ""))
			var rx := RegEx.create_from_string("kp (\\d+)")
			for m in rx.search_all(jt):
				at_most(float(m.get_string(1)), RIG_KP_MAX, "%s.%s joint text kp in rig units" % [id, (p as Dictionary).get("id", "?")])
		var joints: Dictionary = rig.get("joints", {})
		for k: String in joints.keys():
			var j: Dictionary = joints[k]
			var kp := float(_v(j.get("kp")))
			var ms := float(_v(j.get("max_speed")))
			var ac := float(_v(j.get("accel")))
			check(kp > 0.0 and kp <= RIG_KP_MAX, "%s rig %s kp %.1f in 1/s" % [id, k, kp])
			check(float(_v(j.get("kd"))) >= 0.0 and float(_v(j.get("kd"))) <= RIG_KD_MAX, "%s rig %s kd" % [id, k])
			check(ms > 0.0 and ms <= RIG_SPEED_MAX, "%s rig %s max_speed" % [id, k])
			check(ac > 0.0 and ac <= RIG_ACCEL_MAX, "%s rig %s accel" % [id, k])
			var part := String(j.get("part", ""))
			check(mass.has(part), "%s rig %s drives a real part (%s)" % [id, k, part])
			# a chain joint drives one segment at a time; it says how heavy that segment is
			var driven := float(_v(j["segment_kg"])) if j.has("segment_kg") else float(mass.get(part, 0.0))
			if j.has("segment_kg"):
				at_most(driven * 6.0, float(mass.get(part, 0.0)) + 0.5, "%s rig %s: the segment is a share of its part" % [id, k])
			if driven >= HEAVY_KG:
				at_most(ms, HEAVY_SPEED, "%s rig %s: a %d kg part reads heavy (speed)" % [id, k, int(driven)])
				at_most(ac, HEAVY_ACCEL, "%s rig %s: a %d kg part reads heavy (accel)" % [id, k, int(driven)])
		var attacks: Dictionary = d.get("attacks", {})
		var ant: Dictionary = rig.get("anticipation", {})
		for aid: String in ant.keys():
			var x: Dictionary = ant[aid]
			check(attacks.has(aid), "%s anticipation %s is an attack" % [id, aid])
			check(joints.has(String(x.get("joint", ""))), "%s anticipation %s joint" % [id, aid])
			if not attacks.has(aid) or not joints.has(String(x.get("joint", ""))):
				continue
			var wr := float(_v(x["windup_rad_s"]))
			var sr := float(_v(x["strike_rad_s"]))
			at_least(sr, 1.5 * wr, "%s.%s: the strike turns faster than the cock" % [id, aid])
			at_most(sr, float(_v((joints[x["joint"]] as Dictionary)["max_speed"])) + 0.001, "%s.%s strike within max_speed" % [id, aid])
			var a: Dictionary = attacks[aid]
			at_most(float(_v(x["windup_rad"])) / wr, float(_v(a["telegraph_s"])) + 0.001, "%s.%s: the cock fits in the telegraph" % [id, aid])
			at_most(float(_v(x["strike_rad"])) / sr, float(_v(a["active_s"])) + 0.05, "%s.%s: the strike fits in the active time" % [id, aid])
		for k: String in (rig.get("springs", {}) as Dictionary).keys():
			var s: Dictionary = rig["springs"][k]
			var per := TAU * sqrt(float(_v(s["mass_kg"])) / float(_v(s["k_N_m"])))
			near(per, float(_v(s["period_s"])), 0.01, "%s spring %s period" % [id, k])
		check(joints.size() > 0 or (rig.get("springs", {}) as Dictionary).size() > 0, "%s rig has joints or springs" % id)


func test_wear_threshold_reachable_under_guard() -> void:
	for id in IDS:
		var boss: Dictionary = _data(id).get("boss", {})
		var g: Dictionary = boss.get("guard", {})
		var floor_share := float(_v(g.get("floor", 0.0)))
		near(floor_share, 0.75, 0.0001, "%s guard floor as on beasts/chapter1" % id)
		near(float(_v(g.get("chip", 0.0))), 0.3, 0.0001, "%s guard chip" % id)
		var wt: Dictionary = boss.get("wear_threshold", {})
		var share := float(_v(wt.get("share", 2.0)))
		var exempt := bool(wt.get("exempt_from_guard", false))
		check(exempt or share <= 1.0 - floor_share + 0.0001, "%s: the wear threshold (%.2f) is reachable under the guard" % [id, share])
		if exempt:
			check(String(wt.get("why", "")).length() > 30, "%s says why the wear path is exempt" % id)
	var whale := _data("ink_whale")
	var wt: Dictionary = (whale.get("boss", {}) as Dictionary).get("wear_threshold", {})
	check(String((whale.get("boss", {}) as Dictionary).get("wear", "")).contains("exempt"), "ink_whale: drained ink is exempt from the guard")
	at_least(float(_v(wt.get("share"))), 0.26, "ink_whale: its drain needs the exemption (critique 8)")
	check(String((whale.get("mechanic", {}) as Dictionary).get("ink_visible", "")).contains("seam"), "ink_whale: progress is visible (shrink, gilt seams)")


func test_contact_rule() -> void:
	for id in IDS:
		var attacks: Dictionary = _data(id).get("attacks", {})
		for aid: String in attacks.keys():
			var a: Dictionary = attacks[aid]
			if not a.has("contact"):
				continue
			var c: Dictionary = a["contact"]
			var m := float(_v(c.get("mass_kg")))
			var vv := float(_v(c.get("speed_mps")))
			var j := float(_v(c.get("J_Ns")))
			var rule := String(c.get("effective_rule", ""))
			if rule == "effective_mass":
				var e := float(_v(c.get("restitution")))
				var mu := m * WIZ_KG / (m + WIZ_KG)
				near(j, (1.0 + e) * mu * vv, 0.02 * j + 0.1, "%s.%s: J = (1 + e) mu v" % [id, aid])
			elif rule == "capped":
				check(String(c.get("cap_note", "")).length() > 40, "%s.%s: the cap says why" % [id, aid])
				at_most(j, m * vv, "%s.%s: the cap is below m v" % [id, aid])
			elif rule == "mv":
				at_most(m, LIGHT_BODY_KG, "%s.%s: m v only for light bodies" % [id, aid])
				near(j, m * vv, 0.05 * m * vv + 0.05, "%s.%s: J = m v" % [id, aid])
			else:
				check(false, "%s.%s contact rule %s" % [id, aid, rule])
			var push: Dictionary = a.get("push", {})
			if String(push.get("kind", "")) == "point":
				near(float(_v(push.get("J_Ns"))), j, 0.11, "%s.%s: the point push is the contact's J" % [id, aid])
	for pair in [["pot_heart", "bough_slam"], ["open_tome", "spine_slam"], ["ink_whale", "belly_flop"], ["ink_whale", "breach_strike"]]:
		var a: Dictionary = (_data(pair[0]).get("attacks", {}) as Dictionary).get(pair[1], {})
		check(a.has("contact") and String((a.get("push", {}) as Dictionary).get("kind", "")) == "blast", "%s.%s: crush and blast are separate" % pair)
	var flop: Dictionary = (_data("ink_whale").get("attacks", {}) as Dictionary).get("belly_flop", {})
	var b: Dictionary = flop.get("ballistics", {})
	var v0 := float(_v(b.get("launch_mps")))
	var th := deg_to_rad(float(_v(b.get("launch_deg"))))
	near(float(_v(b.get("flight_s"))), 2.0 * v0 * sin(th) / 9.81, 0.01, "ink_whale flop: flight time from its launch")
	at_least(float(_v(flop.get("telegraph_s"))), float(_v(b.get("flight_s"))), "ink_whale flop: the airborne shadow is inside the telegraph")
	check((_data("open_tome").get("anim", {}) as Dictionary).get("poses", {}).has("slam_splay"), "open_tome has the splayed slam pose")


func test_poise_lines_and_reactions() -> void:
	for id in IDS:
		var d := _data(id)
		var tiers := _floats((d.get("knock", {}) as Dictionary).get("tier_dv"))
		var p: Dictionary = d.get("poise", {})
		check(String(p.get("rule", "")).length() > 40, "%s poise rule" % id)
		at_least(float(_v(p.get("interrupt_cooldown_s", 0.0))), 3.0, "%s interrupt cooldown (no stun-lock)" % id)
		at_least(float(_v(p.get("knockdown_cooldown_s", 0.0))), float(_v(p.get("interrupt_cooldown_s", 0.0))), "%s knockdown cooldown" % id)
		var ex: Array = p.get("examples", [])
		at_least(ex.size(), 4.0, "%s poise examples" % id)
		var medium_rock := false
		var great_staggers := false
		for e: Dictionary in ex:
			var dv := float(_v(e["coef"])) * float(_v(e["J_Ns"])) * float(_v(e["school_k"]))
			near(float(_v(e["dv_mps"])), dv, 0.002, "%s poise %s recomputed" % [id, e["spell"]])
			var t := _tier_of_boss(dv, tiers)
			if is_equal_approx(float(_v(e["J_Ns"])), MEDIUM_BOLT[0]) and is_equal_approx(float(_v(e["school_k"])), MEDIUM_BOLT[1]):
				medium_rock = t == 0
			if is_equal_approx(float(_v(e["J_Ns"])), GREAT_EARTH[0]):
				great_staggers = t >= 1
		check(medium_rock, "%s: a medium bolt only rocks it" % id)
		check(great_staggers, "%s: a great charged earth bolt staggers it" % id)
		var r: Dictionary = d.get("reaction", {})
		for k in ["push", "voxels", "lodge", "sever", "flinch", "cry", "status", "interrupt"]:
			check(String(r.get(k, "")).length() > 30, "%s reacts to every spell: %s" % [id, k])
		check(not String(r.get("cry", "")).contains("human voice") and String(r.get("cry", "")).contains("never a voice"), "%s: its cry is not a voice" % id)


func test_glow_and_framing() -> void:
	var res := _reserved()
	var tun: Variant = _json("res://data/tuning.json")
	var cam := {}
	for k in ["distance_m", "height_m", "pivot_h_m", "fov_deg"]:
		cam[k] = float(_v((tun as Dictionary).get("camera." + k))) if tun is Dictionary else 0.0
		check(cam[k] > 0.0, "data/tuning.json camera.%s" % k)
	var eye_h: float = cam["pivot_h_m"] + cam["height_m"]
	var half: float = cam["fov_deg"] * 0.5
	for id in IDS:
		var d := _data(id)
		var look: Dictionary = d.get("look", {})
		var pal: Dictionary = look.get("palette", {})
		check(look.has("glow"), "%s lists its glow entries" % id)
		for role in look.get("glow", []):
			check(pal.has(role), "%s glow %s is a palette entry" % [id, role])
			for school: String in res.keys():
				var de := _lab(String(pal.get(role, "#000000"))).distance_to(_lab(String(res[school])))
				check(de >= GLOW_MIN_DE, "%s glow %s is %.1f from %s (>= 20)" % [id, role, de, school])
		var c: Dictionary = d.get("camera", {})
		var pitch := float(_v(c.get("pitch_deg", 99.0)))
		var hips := rad_to_deg(atan2(1.0 - eye_h, cam["distance_m"])) - pitch
		at_least(hips, -half, "%s: the wizard's hips stay in frame at pitch %.1f" % [id, pitch])
		var anchors: Array = c.get("anchors", [])
		at_least(anchors.size(), 4.0, "%s camera anchors" % id)
		for a: Dictionary in anchors:
			var ang := rad_to_deg(atan2(float(_v(a["h_m"])) - eye_h, float(_v(a["d_m"])) + cam["distance_m"])) - pitch
			at_most(absf(ang), half - FRAME_MARGIN_DEG, "%s: %s in frame (%.1f deg)" % [id, a["id"], ang])


func test_vfx_phases_signatures_pacing_and_answers() -> void:
	var shapes := {}
	var answered := {}
	for id in IDS:
		var d := _data(id)
		var vfx: Dictionary = d.get("vfx", {})
		at_least(vfx.size(), 6.0, "%s vfx cues" % id)
		for k: String in vfx.keys():
			var x: Variant = vfx[k]
			if not check(x is Dictionary, "%s vfx %s is written in phases" % [id, k]):
				continue
			for ph in ["anticipation", "release", "impact", "dissipation"]:
				check((x as Dictionary).has(ph), "%s vfx %s %s" % [id, k, ph])
			at_least(((x as Dictionary).get("layers", []) as Array).size(), 3.0, "%s vfx %s has layered matter (no flat shape)" % [id, k])
		var tells: Dictionary = d.get("tells", {})
		at_least(tells.size(), 3.0, "%s telegraph signatures" % id)
		for k: String in tells.keys():
			var t: Dictionary = tells[k]
			var sh := String(t.get("shape", ""))
			check(not shapes.has(sh), "%s tell %s has its own shape" % [id, k])
			shapes[sh] = true
			check(String(t.get("differs_from", "")).length() > 10, "%s tell %s says what it differs from" % [id, k])
			check(String(t.get("attack", "")).begins_with("(") or (d.get("attacks", {}) as Dictionary).has(String(t.get("attack", ""))), "%s tell %s names its attack" % [id, k])
		var pace: Dictionary = (d.get("pacing", {}) as Dictionary).get("target_s", {})
		for tier in TIERS:
			var b := _floats(pace.get(tier))
			check(b.size() == 2 and b[0] < b[1], "%s pacing band %s" % [id, tier])
		for c: Dictionary in d.get("critique_r2", []):
			answered[String(c.get("id", ""))] = true
			check(String(c.get("answer", "")).length() > 20, "%s answers finding %s" % [id, c.get("id", "?")])
		var shots := ""
		for s: Dictionary in d.get("shots", []):
			shots += String(s.get("shows", ""))
		check(shots.contains("colour-blind"), "%s: telegraph shots in colour-blind modes" % id)
	for f in FINDINGS:
		check(answered.has(f) or f == "18", "finding %s is answered by a boss of the group" % f)
	check(FileAccess.file_exists("res://docs/bestiary/boss_rules.md"), "finding 18: the shared boss-rules page exists")
	var cloud: Dictionary = _data("devouring_cloud").get("boss", {})
	eq(_floats(cloud.get("breaks")), [1.0, 2.0, 2.0, 4.0] as Array[float], "devouring_cloud: hard is exactly 4 breaks (finding 12)")
	var inhale: Dictionary = (_data("devouring_cloud").get("attacks", {}) as Dictionary).get("inhale", {})
	check(not inhale.has("orb_steal_s") and String((inhale.get("damage", {}) as Dictionary).get("text", "")).contains("never tears"), "devouring_cloud: the inhale never steals the orb")
	var pot: Dictionary = _data("pot_heart").get("mechanic", {})
	check(pot.has("anchor_tear_J") and not pot.has("lift_hold_s"), "pot_heart: the lift is an anchor tear (finding 2)")
	var dv := 7.0 * 24.0 * 2.5 * (1.0 - 1.5 / 2.4)
	at_least(dv, float(_v(pot.get("anchor_tear_J"))), "pot_heart: a medium air Burst at 1.5 m tears a root (%.0f N s)" % dv)
