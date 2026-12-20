extends OrdanTest
## The detailed designs of the late bosses (docs/bestiary/<id>.md, data/creatures/bestiary/<id>.json): Mother of Moths,
## Mirror Double, the Forgotten Lecturer, and the encounter design of the duel with the Academy Rector. Pure data checks:
## - every file parses, carries no bare number ({value, doc, impl}), points at its md file and its Hebrew summary in DESIGN.md;
## - all 28 schools and the 8 forms are answered; the animation set is complete, keys ascend, every state says its drive;
## - every move is telegraphed >= 0.3 s on every tier and in every phase, says how to dodge it and how it meets draw-then-aim;
## - every push tier is recomputed through the knockback model (gain_hit 2.0, gain_blast 7.0, 59.3 kg, tiers 1.0/2.5/5.0)
##   and body hits carry at least their body's momentum; each boss hurts with its own body at least once;
## - the body's parts add up to its mass, it says what is inside (never hollow), how it wears down (no immunity), what it leaves;
## - palette: accents bright and away from every school colour and the Ward (CIEDE2000), matter unsaturated;
## - boss rules: at least three phases, every move belongs to a phase, resolve is finite and plain damage can end it,
##   an intro, a defeat and an original core (a school or none);
## - the mechanics keep their DESIGN numbers (the moths bite at 1.25 s, the Double copies three spells 0.3 s apart, a wrong
##   copy is answered in 0.45 s) and never read a glyph faster than a human;
## - the Rector is a wizard: casts by drawing, the 15% read size, human reaction floors, PvP body rules, CC0 human voice only.
## Revision 1 (the critique of 80f0414, each doc's section 11): every hit reads and the knockback on each body is calibrated
## against real spell momentum (Guy: monsters must visibly react to the spells that hit them); a tier x phase matrix of tells;
## a pose track per move; the timing arithmetic (darts, dives, rolls) adds up; the Rector's counter fits inside a Bolt's flight.

const IDS := ["moth_mother", "mirror_double", "forgotten_lecturer"]
const HEAD := "academy_head"
const SCHOOLS := ["fire", "water", "earth", "air", "ice", "lightning", "telekinesis", "levitation", "metal", "psychic",
	"shadow", "necromancy", "life", "blood", "arcane", "time", "gravity", "space", "alchemy", "size",
	"illusion", "sound", "nature", "light", "animation", "beasts", "chaos", "blades"]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]
const DIFFS := ["trials", "easy", "normal", "hard"]
const ANIMS := ["idle", "locomotion", "turn", "alert", "attack_anticipation", "attack_active", "attack_recovery",
	"hurt_flinch", "stagger", "knockdown_getup", "death"]
const TIERS := ["rock", "stagger", "knockdown", "fly"]
const TIER_DV := [1.0, 2.5, 5.0]   # data/tuning.json knockback.tier_dv (origin/combat/knockback)
const GAIN_HIT := 2.0              # knockback.gain_hit
const GAIN_BLAST := 7.0            # knockback.gain_blast
const WIZ_KG := 59.3               # docs/tech/knockback.md 1: the measured wizard
const WARD := "#f3ead2"            # CLAUDE.md: the Ward stays neutral warm white
const BLADES_COLOR := "#fff096"    # design/blades: the 28th school's colour (not yet in this branch's schools.json)
const TELEGRAPH_MIN_S := 0.3
const READ_FRAC := 0.15            # CLAUDE.md (Guy, 18 Dec): a drawn glyph is at least 15% of the foe's screen height at 12 m
const DV_SOFT := [5.5, 0.35, 7.0]  # docs/bestiary/ch1to4_shared.md 1: above 5.5 m/s only 35% passes, never over 7
const BOLT_J := {"fire": [12.6, 31.0, 138.0], "water": [25.2, 62.1, 276.4], "earth": [35.3, 86.9, 386.4],
	"air": [10.1, 24.8, 110.4], "ice": [20.2, 49.7, 221.2]}
const SCHOOL_K := {"fire": 1.15, "water": 1.75, "earth": 1.45, "air": 2.5, "ice": 1.15}
const READ_GLYPH_M := 2.78         # 15% of 900 px at 48.6 px/m
const MYTH := ["dragon", "hydra", "gorgon", "griffin", "basilisk", "manticore", "sphinx", "phoenix", "ghost", "lich", "wraith"]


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
			out.append(float(y))
	elif x != null:
		out.append(float(x))
	return out


func _text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f else ""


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


## sRGB hex -> CIELAB [L, a, b] (D65).
func _lab(hex: String) -> Array[float]:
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
	return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)]


## CIEDE2000 colour difference.
func _de00(h1: String, h2: String) -> float:
	var p := _lab(h1)
	var q := _lab(h2)
	var c1 := sqrt(p[1] * p[1] + p[2] * p[2])
	var c2 := sqrt(q[1] * q[1] + q[2] * q[2])
	var cb := (c1 + c2) / 2.0
	var g := 0.5 * (1.0 - sqrt(pow(cb, 7) / (pow(cb, 7) + pow(25.0, 7))))
	var a1 := p[1] * (1.0 + g)
	var a2 := q[1] * (1.0 + g)
	var c1p := sqrt(a1 * a1 + p[2] * p[2])
	var c2p := sqrt(a2 * a2 + q[2] * q[2])
	var h1p := fposmod(rad_to_deg(atan2(p[2], a1)), 360.0)
	var h2p := fposmod(rad_to_deg(atan2(q[2], a2)), 360.0)
	var dl := q[0] - p[0]
	var dc := c2p - c1p
	var dh := 0.0
	if c1p * c2p != 0.0:
		dh = h2p - h1p
		if dh > 180.0:
			dh -= 360.0
		elif dh < -180.0:
			dh += 360.0
	var dhh := 2.0 * sqrt(c1p * c2p) * sin(deg_to_rad(dh / 2.0))
	var lb := (p[0] + q[0]) / 2.0
	var cbp := (c1p + c2p) / 2.0
	var hb := h1p + h2p
	if c1p * c2p != 0.0:
		if absf(h1p - h2p) <= 180.0:
			hb = (h1p + h2p) / 2.0
		elif h1p + h2p < 360.0:
			hb = (h1p + h2p + 360.0) / 2.0
		else:
			hb = (h1p + h2p - 360.0) / 2.0
	var t := 1.0 - 0.17 * cos(deg_to_rad(hb - 30.0)) + 0.24 * cos(deg_to_rad(2.0 * hb)) \
		+ 0.32 * cos(deg_to_rad(3.0 * hb + 6.0)) - 0.2 * cos(deg_to_rad(4.0 * hb - 63.0))
	var sl := 1.0 + 0.015 * pow(lb - 50.0, 2) / sqrt(20.0 + pow(lb - 50.0, 2))
	var sc := 1.0 + 0.045 * cbp
	var sh := 1.0 + 0.015 * cbp * t
	var rt := -2.0 * sqrt(pow(cbp, 7) / (pow(cbp, 7) + pow(25.0, 7))) * sin(deg_to_rad(60.0 * exp(-pow((hb - 275.0) / 25.0, 2))))
	return sqrt(pow(dl / sl, 2) + pow(dc / sc, 2) + pow(dhh / sh, 2) + rt * (dc / sc) * (dhh / sh))


func _reserved() -> Dictionary:
	var out := {"ward": WARD, "blades": BLADES_COLOR}
	var raw: Variant = _json("res://data/schools.json")
	var list: Array = raw.get("schools", []) if raw is Dictionary else (raw if raw is Array else [])
	for s: Dictionary in list:
		out[String(s.id)] = String(s.color)
	return out


func _tier(dv: float) -> String:
	if dv <= 0.0:
		return "none"
	for i in TIER_DV.size():
		if dv < float(TIER_DV[i]):
			return TIERS[i]
	return TIERS[3]


func _check_push(id: String, name: String, p: Dictionary) -> void:
	var kind := String(p.get("kind", ""))
	if kind == "none":
		eq(String(p.get("tier", "")), "none", "%s.%s: no push has tier none" % [id, name])
		return
	var j: float = float(_v(p.get("J_Ns")))
	if kind == "point":
		var dv := GAIN_HIT * j / WIZ_KG
		near(float(_v(p.get("dv_mps"))), dv, 0.02, "%s.%s: point dv = 2 J / 59.3" % [id, name])
		eq(String(p.get("tier", "")), _tier(dv), "%s.%s: point tier from dv %.2f" % [id, name, dv])
	elif kind == "blast":
		var r: float = float(_v(p.get("radius_m")))
		var at: Array[float] = _floats(p.get("at_m"))
		var dvs: Array[float] = _floats(p.get("dv_mps"))
		var tiers: Array = p.get("tier", [])
		eq(dvs.size(), at.size(), "%s.%s: one dv per distance" % [id, name])
		for i in mini(at.size(), dvs.size()):
			var dv := GAIN_BLAST * j * maxf(0.0, 1.0 - at[i] / r) / WIZ_KG
			near(dvs[i], dv, 0.02, "%s.%s: blast dv at %.1f m" % [id, name, at[i]])
			eq(String(tiers[i]) if i < tiers.size() else "", _tier(dv), "%s.%s: blast tier at %.1f m" % [id, name, at[i]])
	elif kind == "spell":
		var dvs := GAIN_HIT * j * float(_v(p.get("school_k"))) / WIZ_KG
		near(float(_v(p.get("dv_mps"))), dvs, 0.02, "%s.%s: a spell's push dv = 2 J k / 59.3" % [id, name])
		eq(String(p.get("tier", "")), _tier(dvs), "%s.%s: spell push tier" % [id, name])
		check(String(p.get("text", "")).begins_with("the "), "%s.%s: says whose push it is (never 'none')" % [id, name])
	else:
		check(false, "%s.%s: push kind %s" % [id, name, kind])




func test_files_and_docs() -> void:
	var design := _text("res://docs/DESIGN.md")
	for id: String in IDS + [HEAD]:
		var d := _data(id)
		check(not d.is_empty(), "%s parses" % id)
		eq(String(d.get("id", "")), id, "%s: id" % id)
		check(String(d.get("doc", "")).begins_with("הבסטיארי הקסום"), "%s: doc points into the bestiary chapter" % id)
		var md := _text("res://" + String(d.get("design_doc", "")))
		check(md.length() > (8000 if id != HEAD else 6000), "%s: the md design exists and is full (%d chars)" % [id, md.length()])
		for sec in ["## 1.", "## 2.", "## 3.", "## 4.", "## 5.", "## 6.", "## 7.", "## 8.", "## 9."]:
			check(md.contains(sec), "%s.md has section %s" % [id, sec])
		var head := "# " + String(d.get("design_section", "?"))
		var at := design.find(head)
		check(at >= 0, "DESIGN.md has \"%s\"" % head)
		if at >= 0:
			check(design.substr(at, 4000).contains("docs/bestiary/%s.md" % id), "%s: the Hebrew summary points at its md file" % id)
		var bad: Array[String] = []
		_bare(d, id, bad)
		check(bad.is_empty(), "%s: numbers without {value, doc}: %s" % [id, ", ".join(bad)])


func test_schools_and_forms() -> void:
	for id: String in IDS:
		var d := _data(id)
		var sch: Dictionary = d.get("schools", {})
		eq(sch.size(), SCHOOLS.size(), "%s answers 28 schools" % id)
		for s: String in SCHOOLS:
			check(sch.has(s) and String((sch[s] as Dictionary).get("does", "")).length() > 6, "%s: school %s answered" % [id, s])
		var forms: Dictionary = d.get("forms", {})
		for f: String in FORMS:
			check(String(forms.get(f, "")).length() > 6, "%s: form %s answered" % [id, f])
		check(String(d.get("plain_matter", "")) != "", "%s: plain matter answered" % id)


func test_animation_set() -> void:
	for id: String in IDS:
		var an: Dictionary = _data(id).get("animations", {})
		for st: String in ANIMS:
			check(an.has(st), "%s has the %s state" % [id, st])
		check(an.size() > ANIMS.size(), "%s has states of its own mechanic" % id)
		for st: String in an.keys():
			var e: Dictionary = an[st]
			var keys: Array[float] = _floats(e.get("keys_s"))
			check(keys.size() >= 2, "%s.%s has keys" % [id, st])
			for i in range(1, keys.size()):
				check(keys[i] > keys[i - 1], "%s.%s keys ascend" % [id, st])
			check(String(e.get("drive", "")) != "" and String(e.get("what", "")).length() > 20, "%s.%s says how it is driven and what we see" % [id, st])
		check(String((an.get("death", {}) as Dictionary).get("what", "")).contains("by cause") \
			or String((an.get("death", {}) as Dictionary).get("what", "")).contains("frozen"), "%s: death by cause" % id)


func test_attacks() -> void:
	for id: String in IDS:
		var d := _data(id)
		var atk: Dictionary = d.get("attacks", {})
		at_least(atk.size(), 5, "%s has a full move list" % id)
		var bodily := 0
		for name: String in atk.keys():
			var a: Dictionary = atk[name]
			at_least(float(_v(a.get("telegraph_s"))), TELEGRAPH_MIN_S, "%s.%s telegraph" % [id, name])
			check(String(a.get("tell", "")).length() > 20, "%s.%s says what the player reads" % [id, name])
			check(String(a.get("dodge", "")).length() > 10, "%s.%s says how to dodge or counter" % [id, name])
			check(String(a.get("draw_then_aim", "")) != "", "%s.%s meets draw-then-aim" % [id, name])
			check(String(a.get("voxels", "")) != "", "%s.%s says what voxels it takes" % [id, name])
			check(_floats(a.get("range_m")).size() == 2, "%s.%s has a range" % [id, name])
			for k in ["active_s", "recover_s", "cooldown_s"]:
				check(a.has(k), "%s.%s.%s" % [id, name, k])
			_check_push(id, name, a.get("push", {}))
			if a.has("push_wave"):
				_check_push(id, name + ".wave", a["push_wave"])
			var h: Dictionary = a.get("hit", {})
			var hk := String(h.get("kind", "none"))
			if hk in ["blunt", "stab", "cut", "push"] and String((a.get("push", {}) as Dictionary).get("kind", "")) == "point":
				var mv := float(_v(h.get("mass_kg"))) * float(_v(h.get("speed_mps")))
				at_least(float(_v(a["push"]["J_Ns"])), 0.95 * mv, "%s.%s: the push carries the body's momentum" % [id, name])
			if hk in ["blunt", "stab", "cut"]:
				bodily += 1
		at_least(bodily, 1, "%s hurts with its own body" % id)


func test_mechanics_keep_design() -> void:
	var feast: Dictionary = _data("moth_mother")["attacks"]["line_feast"]
	eq(float(_v(feast["bite_at_s"])), 1.25, "the moths eat a line at 1.25 s (boss_ai.json line_time)")
	near(float(_v(feast["bite_at_s"])) - float(_v(feast["commit_at_s"])), float(_v(feast["telegraph_s"])), 0.001, "the feast's tell is commit to bite")
	at_least(float(_v(feast["ember_bite_at_s"])) - float(_v(feast["ember_commit_at_s"])), TELEGRAPH_MIN_S, "the ember phase still tells >= 0.3 s")
	check(String(feast.get("pause_resets", "")).contains("comma"), "chains reset the moths' clock (DESIGN: short glyphs and chains)")
	var refl: Dictionary = _data("mirror_double")["attacks"]["reflection"]
	eq(int(_v(refl["replays"])), 3, "DESIGN: the Double casts your last three spells")
	near(float(_v(refl["chain_gap_s"])), 0.3, 0.001, "copies 0.3 s apart (boss_ai.json double_chain_s)")
	at_least(float(_v(_data("mirror_double")["boss"]["enrage"]["phase3_preview_s"])), TELEGRAPH_MIN_S, "the shattering preview still tells")
	var lec: Dictionary = _data("forgotten_lecturer")
	near(float(_v(lec["attacks"]["red_correction"]["telegraph_s"])), 0.45, 0.001, "a wrong copy is answered in 0.45 s (boss_ai.json)")
	near(float(_v(lec["attacks"]["chalk_lesson"]["telegraph_s"])), 5.0, 0.001, "the chalk race is 5 s (boss_ai.json chalk_seconds)")
	near(float(_v(lec["attacks"]["chalk_lesson"]["copy_refund"])), 1.0, 0.001, "a correct copy refunds the mana")
	check(String(lec["copy_rules"]["judged"]).contains("on release"), "the copy is judged on release, never mid-stroke")
	var floor_s := float(_v(lec["boss"]["enrage"]["chalk_floor_s"]))
	at_least(floor_s, 2.0, "the chalk never runs faster than a human can copy")
	check(String(lec["boss"]["enrage"]["rule"]).contains("never under"), "the pop quiz is clamped to the floor")
	for t: String in DIFFS:
		at_least(float(_v(lec["ai"]["difficulty"][t]["exam_telegraph_s"])), floor_s, "%s: the examination is never faster than the floor" % t)


func test_difficulty_tiers() -> void:
	for id: String in IDS:
		var dif: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("difficulty", {})
		var keys: Array = (dif.get("trials", {}) as Dictionary).keys()
		for t: String in DIFFS:
			check(dif.has(t), "%s has the %s tier" % [id, t])
			eq((dif.get(t, {}) as Dictionary).keys(), keys, "%s: the %s tier sets the same values" % [id, t])
			for k: String in keys:
				if k.ends_with("telegraph_s"):
					at_least(float(_v(dif[t][k])), TELEGRAPH_MIN_S, "%s.%s.%s" % [id, t, k])
		var st: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("states", {})
		at_least(st.size(), 8, "%s: a state machine" % id)
		check(st.has("intro") and st.has("dead"), "%s: intro and dead states" % id)
		for s: String in st.keys():
			check(String(st[s].get("enter", "")) != "" and String(st[s].get("exit", "")) != "", "%s.%s has conditions" % [id, s])
		for k in ["target", "spacing", "cover", "group"]:
			check(String(_data(id)["ai"].get(k, "")).length() > 10, "%s: ai.%s" % [id, k])


func test_boss_rules() -> void:
	for id: String in IDS:
		var d := _data(id)
		var b: Dictionary = d.get("boss", {})
		var phases: Array = b.get("phases", [])
		at_least(phases.size(), 3, "%s has three phases" % id)
		var used := {}
		for ph: Dictionary in phases:
			check(String(ph.get("enter", "")) != "" and String(ph.get("changes", "")).length() > 10, "%s phase %s says when and what" % [id, ph.get("name")])
			for a: String in ph.get("attacks", []):
				check((d["attacks"] as Dictionary).has(a), "%s phase %s uses a listed move (%s)" % [id, ph.get("name"), a])
				used[a] = true
		for a: String in (d["attacks"] as Dictionary).keys():
			check(used.has(a), "%s: move %s belongs to a phase" % [id, a])
		for i in range(1, phases.size()):
			check(String(phases[i].get("transition", "")).length() > 20, "%s: the change into %s is a readable animation" % [id, phases[i].get("name")])
		check(String((b.get("resolve", {}) as Dictionary).get("rule", "")).contains("plain damage"), "%s: plain damage can end it (waves)" % id)
		for k in ["intro", "defeat"]:
			at_least(float(_v((b.get(k, {}) as Dictionary).get("length_s"))), 2.0, "%s: an %s sequence" % [id, k])
		var core: Dictionary = b.get("core", {})
		check(String(core.get("school", "")) in SCHOOLS + ["none"], "%s: the core has a school (or none)" % id)
		check(String(core.get("trait", "")).length() > 20, "%s: the core has a trait" % id)
		var name := String(core.get("name", "")).to_lower()
		for m: String in MYTH:
			check(not name.contains(m), "%s: the core is not mythological (%s)" % [id, m])
		check(String(b.get("enrage", {}).get("rule", "")).contains("End:"), "%s: says how it ends" % id)


func test_body_and_wear() -> void:
	for id: String in IDS:
		var b: Dictionary = _data(id).get("body", {})
		check(String(b.get("inside", "")).contains("never hollow"), "%s says what is inside (never hollow)" % id)
		var total := 0.0
		for p: String in (b.get("parts", {}) as Dictionary).keys():
			total += float(_v(b["parts"][p]["mass_kg"]))
			check(String(b["parts"][p].get("sever", "")) != "", "%s.%s says how it severs or breaks" % [id, p])
		near(total, float(_v(b.get("mass_kg"))), 0.01 * float(_v(b.get("mass_kg"))), "%s: parts add up to the mass" % id)
		check(String((b.get("wear", {}) as Dictionary).get("rule", "")).length() > 30, "%s: a wear rule (no immunity)" % id)
		check(String((b.get("poise", {}) as Dictionary).get("rule", "")) != "", "%s: pushes on it" % id)
		at_least((b.get("remains", {}) as Dictionary).size(), 4, "%s: remains by cause" % id)
	var moth: Dictionary = _data("moth_mother")["body"]["lift"]
	var hang: Array[float] = _floats(moth["height_m"])
	for i in range(1, hang.size()):
		check(hang[i] < hang[i - 1], "losing bearers lowers the lantern")
	near(float(_v(moth["bearer_lift_n"])) * 4.0, float(_v(_data("moth_mother")["body"]["mass_kg"])) * 9.8, 2.0, "four bearers carry her weight")
	near(float(_v(_data("mirror_double")["body"]["mass_kg"])), WIZ_KG, 8.0, "the Double weighs about a wizard (the same knockback model pushes it)")


func test_palette_rules() -> void:
	var res := _reserved()
	at_least(res.size(), 29, "27 school colours + blades + the Ward")
	for id: String in IDS + [HEAD]:
		var lk: Dictionary = _data(id).get("look", {})
		var pal: Dictionary = lk.get("palette", {})
		for k: String in pal.keys():
			check(Color.html_is_valid(String(pal[k])), "%s colour %s" % [id, k])
			check((lk.get("palette_roles", {}) as Dictionary).has(k), "%s colour %s has a role" % [id, k])
		if id != HEAD:
			at_least(float(_v(lk.get("accent_cover"))), 0.08, "%s: the bright accent covers 8%% (bible 1.3)" % id)
		for k: String in lk.get("accent_keys", []):
			at_least(_lab(pal[k])[0], float(_v(lk.get("accent_lstar_min"))), "%s accent %s L*" % [id, k])
			for s: String in res.keys():
				at_least(_de00(pal[k], res[s]), float(_v(lk.get("reserved_de_min"))), "%s accent %s vs %s" % [id, k, s])
		for k: String in lk.get("matter_keys", []):
			var l := _lab(pal[k])
			at_most(sqrt(l[1] * l[1] + l[2] * l[2]), float(_v(lk.get("matter_chroma_max"))), "%s matter %s is not saturated" % [id, k])
			for s: String in res.keys():
				at_least(_de00(pal[k], res[s]), float(_v(lk.get("matter_de_min"))), "%s matter %s vs %s" % [id, k, s])
		eq((lk.get("accent_keys", []) as Array).size() + (lk.get("matter_keys", []) as Array).size(), pal.size(), "%s: every colour is matter or accent" % id)


func test_readable_from_12m() -> void:
	for id: String in IDS:
		var lk: Dictionary = _data(id).get("look", {})
		var dims: Array[float] = _floats(lk.get("size_m"))
		dims.sort()
		var px := dims[1] * float(_v(lk.get("read_12m_px_per_m")))
		at_least(px, float(_v(lk.get("read_min_px"))), "%s at 12 m (px)" % id)
		report("%s at 12 m: %.0f px across its smaller read axis" % [id, px])


func test_modes_names_and_shots() -> void:
	var cat: Variant = _json("res://i18n/creatures/catalog.json")
	for id: String in IDS:
		var d := _data(id)
		var ap: Dictionary = d.get("appears", {})
		for m in ["trials", "waves", "deathmatch", "summon"]:
			check(String((ap.get(m, {}) as Dictionary).get("text", "")).length() > 10, "%s appears in %s (or says why not)" % [id, m])
		var nm := String((d.get("names", {}) as Dictionary).get("one", ""))
		check(cat is Dictionary and (cat as Dictionary).has(nm), "%s: \"%s\" is in i18n/creatures (16 languages)" % [id, nm])
		var suites: Dictionary = (d.get("tests", {}) as Dictionary).get("suites", {})
		at_least(suites.size(), 5, "%s lists its gate suites" % id)
		at_least(((d.get("tests", {}) as Dictionary).get("shots", []) as Array).size(), 6, "%s lists the shots" % id)
		at_least((d.get("sounds", {}) as Dictionary).size(), 8, "%s has its sound cues" % id)
		at_least((d.get("vfx", {}) as Dictionary).size(), 5, "%s has its VFX cues" % id)
		for k: String in (d.get("sounds", {}) as Dictionary).keys():
			if k == "voice":
				continue   # the voice line states what is never used
			var cue := String(d["sounds"][k]).to_lower()
			check(not cue.contains("elevenlabs") and not cue.contains("text-to-speech"), "%s sound %s: CC0 or our synthesis" % [id, k])
	check(String(_data("mirror_double")["sounds"]["voice"]).contains("never"), "the Double never makes a human sound")
	check(String(_data("forgotten_lecturer")["sounds"]["voice"]).contains("never speaks"), "the Lecturer never speaks")


func test_rector_is_a_wizard() -> void:
	var d := _data(HEAD)
	eq(String(d.get("kind", "")), "wizard_duel", "the Rector is a wizard duel, not a creature")
	check(String(d["moves"]["rule"]).contains("strokes through the recognizer"), "she casts by drawing (the bot rule)")
	near(float(_v(d["encounter"]["glyph_read_frac"])), READ_FRAC, 0.001, "her glyphs at the 15% read size")
	eq(int(_v(d["encounter"]["rounds_to_win"])), int(Tuning.f("duel.rounds_to_win")), "best of three as PvP")
	near(float(_v(d["encounter"]["round_s"])), Tuning.f("duel.round_s"), 0.001, "PvP round length")
	eq(int(_v(d["encounter"]["max_summons"])), int(Tuning.f("duel.max_summons")), "summons within the duel limit")
	eq(d["encounter"]["rounds"].size(), 3, "three round themes")
	var floor_r := float(_v(d["ai"]["reaction_floor_s"]))
	var floor_d := float(_v(d["ai"]["min_draw_floor_s"]))
	at_least(floor_r, 0.25, "no reaction faster than a fast human")
	for t: String in DIFFS:
		at_least(float(_v(d["ai"]["difficulty"][t]["reaction_s"])), floor_r, "%s: reaction floor" % t)
		at_least(float(_v(d["ai"]["difficulty"][t]["min_draw_s"])), floor_d, "%s: drawing floor" % t)
		at_most(float(_v(d["ai"]["difficulty"][t]["accuracy"])), 0.99, "%s: she can fail a glyph" % t)
	for m: String in d["moves"]["signature"].keys():
		at_least(float(_v(d["moves"]["signature"][m]["telegraph_s"])), floor_d, "her %s is drawn in view" % m)
	check(String(d["body"]["rule"]).contains("every PvP body rule"), "PvP body rules apply to her")
	near(float(_v(d["body"]["mass_kg"])), WIZ_KG, 0.01, "the measured wizard")
	var voice := String(d["sounds"]["voice"])
	check(voice.contains("CC0") and voice.contains("never AI"), "her voice is built from real CC0 recordings")
	check(String(d["reward"]["core"]).begins_with("none"), "a wizard drops no core")
	at_least((d["tests"]["suites"] as Dictionary).size(), 5, "her gate suites")


# ---- revision 1: the critique of 80f0414 ----

func _soft(dv: float) -> float:
	if dv <= DV_SOFT[0]:
		return dv
	return minf(DV_SOFT[2], DV_SOFT[0] + DV_SOFT[1] * (dv - DV_SOFT[0]))


func _ctier(dv: float, t: Array[float]) -> String:
	for i in t.size():
		if dv < t[i]:
			return TIERS[i]
	return "fly"


## Guy: monsters must visibly react to the spells that hit them. Every Bolt of the five physical schools on every body:
## dv = soft(take_k x push_mult x gain_hit x J x school_k / M); small fire rocks, medium fire at least rocks (and staggers the
## main body), no medium Bolt throws the main body; every hit reads within 0.1 s by moving the part and shedding pieces.
func test_knock_calibrated() -> void:
	for id: String in IDS:
		var d := _data(id)
		var bodies: Dictionary = (d.get("knock", {}) as Dictionary).get("bodies", {})
		at_least(bodies.size(), 1, "%s: a knock calibration" % id)
		var first := true
		for b: String in bodies.keys():
			var k: Dictionary = bodies[b]
			var m := float(_v(k.get("calib_mass_kg")))
			var take := float(_v(k.get("take_k")))
			var tdv: Array[float] = _floats(k.get("tier_dv"))
			check(m > 0.0 and take > 0.0 and tdv.size() == 3 and float(_v(k.get("impact_mps"))) > 0.0, "%s.%s: calibration fields" % [id, b])
			var rows: Array = k.get("calibration", [])
			eq(rows.size(), 15, "%s.%s: five schools x three sizes" % [id, b])
			for row: Dictionary in rows:
				var s := String(row.get("school", ""))
				var size := ["small", "medium", "great"].find(String(row.get("size", "")))
				near(float(_v(row.get("J_Ns"))), float(BOLT_J[s][size]), 0.01, "%s.%s %s: J" % [id, b, row.get("spell")])
				var dv := _soft(take * float(_v(row.get("push_mult"))) * GAIN_HIT * float(BOLT_J[s][size]) * float(SCHOOL_K[s]) / m)
				near(float(_v(row.get("dv_mps"))), dv, 0.02, "%s.%s %s: dv" % [id, b, row.get("spell")])
				eq(String(row.get("tier", "")), _ctier(dv, tdv), "%s.%s %s: tier" % [id, b, row.get("spell")])
				check(dv > 0.0, "%s.%s %s moves it (never nothing)" % [id, b, row.get("spell")])
				if first:
					if s == "fire" and size == 0:
						eq(String(row.get("tier")), "rock", "%s: a small fire Bolt rocks the main body" % id)
					if s == "fire" and size == 1:
						eq(String(row.get("tier")), "stagger", "%s: a medium fire Bolt staggers the main body" % id)
					if size == 1:
						check(String(row.get("tier")) != "fly", "%s: no medium %s Bolt throws the main body" % [id, s])
			first = false
		var hr: Dictionary = d.get("hit_read", {})
		at_most(float(_v(hr.get("latency_s"))), 0.1, "%s: every hit reads within 0.1 s" % id)
		at_least(float(_v(hr.get("min_flinch_m"))), 0.04, "%s: even a rock moves the struck part" % id)
		at_least(float(_v(hr.get("min_chips"))), 4.0, "%s: pieces leave at every hit" % id)
		for t: String in TIERS:
			check(String((hr.get("by_tier", {}) as Dictionary).get(t, "")).length() > 30, "%s: what a %s hit looks like" % [id, t])
		for k in ["matter_flash", "hurt_sound", "school_state"]:
			check(String(hr.get(k, "")).length() > 20, "%s: hit_read.%s" % [id, k])


## One table per tier per phase; every cell >= 0.3 s; the phases each tier runs match its resolve.
func test_tier_phase_matrix() -> void:
	for id: String in IDS:
		var d := _data(id)
		var ai: Dictionary = d.get("ai", {})
		var mat: Dictionary = ai.get("matrix", {})
		var pbt: Dictionary = ai.get("phases_by_tier", {})
		check(String(pbt.get("rule", "")).length() > 20, "%s: says which phases each tier runs" % id)
		for t: String in DIFFS:
			check(mat.has(t), "%s: matrix for %s" % [id, t])
			var phases: Array = pbt.get(t, [])
			var uniq := {}
			for ph in phases:
				uniq[ph] = true
			eq((mat.get(t, {}) as Dictionary).size(), uniq.size(), "%s.%s: one table per phase it runs" % [id, t])
			for ph: String in (mat.get(t, {}) as Dictionary).keys():
				var row: Dictionary = mat[t][ph]
				at_least(row.size(), 3, "%s.%s.%s lists its moves" % [id, t, ph])
				for mv: String in row.keys():
					check((d["attacks"] as Dictionary).has(mv), "%s.%s.%s: %s is a move" % [id, t, ph, mv])
					at_least(float(_v(row[mv])), TELEGRAPH_MIN_S, "%s.%s.%s.%s tell" % [id, t, ph, mv])
	eq((_data("moth_mother")["ai"]["phases_by_tier"]["easy"] as Array).size(), int(_v(_data("moth_mother")["ai"]["difficulty"]["easy"]["douses"])), "Mother: easy runs as many phases as douses")
	eq((_data("mirror_double")["ai"]["phases_by_tier"]["easy"] as Array).size(), int(_v(_data("mirror_double")["ai"]["difficulty"]["easy"]["planes"])), "Double: easy runs as many phases as planes")
	eq((_data("forgotten_lecturer")["ai"]["phases_by_tier"]["hard"] as Array).size(), int(_v(_data("forgotten_lecturer")["ai"]["difficulty"]["hard"]["lessons"])), "Lecturer: hard's four lessons fit its phases")
	var clock: Dictionary = _data("moth_mother")["ai"]["feast_clock"]
	for t: String in clock.keys():
		for ph: String in (clock[t] as Dictionary).keys():
			var c := float(_v(clock[t][ph]["commit_s"]))
			var b := float(_v(clock[t][ph]["bite_s"]))
			at_least(b - c, TELEGRAPH_MIN_S, "Mother %s.%s: commit to bite" % [t, ph])
			at_least(b, 1.0, "Mother %s.%s: never bites faster than a glyph moth (1.0 s)" % [t, ph])


## Each move has its own key track: the last anticipation key is its telegraph, keys ascend, the hold sits inside the
## anticipation, named poses, follow-through and secondary motion; active keys never outrun the move's active time.
func test_pose_tracks() -> void:
	for id: String in IDS:
		var d := _data(id)
		check((d.get("rig", {}) as Dictionary).has("channels"), "%s: rig channels" % id)
		var chans: Dictionary = _v(d["rig"]["channels"])
		for name: String in (d["attacks"] as Dictionary).keys():
			var a: Dictionary = d["attacks"][name]
			if not check(a.has("anim"), "%s.%s has its own pose track" % [id, name]):
				continue
			var t: Dictionary = _v(a["anim"])
			var ant: Array = t.get("anticipation", [])
			at_least(ant.size(), 3, "%s.%s: wind-up, hold and release keys" % [id, name])
			near(float(ant[-1]["t"]), float(_v(a["telegraph_s"])), 0.001, "%s.%s: the last anticipation key is the telegraph" % [id, name])
			var hold: Array = t.get("hold", [])
			check(hold.size() == 2 and float(hold[0]) < float(hold[1]) and float(hold[1]) <= float(ant[-1]["t"]), "%s.%s: the hold is inside the tell" % [id, name])
			for ph in ["anticipation", "active", "recovery"]:
				var prev := -1.0
				for k: Dictionary in t.get(ph, []):
					check(float(k["t"]) > prev, "%s.%s.%s keys ascend" % [id, name, ph])
					prev = float(k["t"])
					check(String(k.get("pose", "")) != "", "%s.%s.%s: named pose at %.2f" % [id, name, ph, k["t"]])
					for j: String in (k.get("j", {}) as Dictionary).keys():
						check(chans.has(j), "%s.%s: channel %s is on the rig" % [id, name, j])
						if chans.has(j):
							at_most(absf(float(k["j"][j])), float(chans[j]) + 0.001, "%s.%s: %s within its limit" % [id, name, j])
			var act: Array = t.get("active", [])
			at_most(float(act[-1]["t"]), float(_v(a["active_s"])) + 0.001, "%s.%s: active keys fit the active time" % [id, name])
			at_most(float(t.get("contact_frame_s", 0.0)), float(_v(a["active_s"])) + 0.001, "%s.%s: contact inside the active time" % [id, name])
			check((t.get("follow_through", {}) as Dictionary).has("overshoot_rad"), "%s.%s: follow-through" % [id, name])
			check(String(t.get("secondary", "")).length() > 30, "%s.%s: secondary motion" % [id, name])


## The arithmetic of travel: anything that travels takes its distance / speed of active time; the Mother's bite waits for
## the hunter's hover; the fall weighs what the lantern weighs.
func test_travel_adds_up() -> void:
	var mm := _data("moth_mother")
	var f: Dictionary = mm["attacks"]["line_feast"]
	var reach := _floats(f["range_m"])[1]
	var dart := float(_v(f["dart_mps"]))
	check(String(f["bite_rule"]).contains("max("), "the bite waits for arrival + hover")
	at_least(float(_v(f["hover_min_s"])), TELEGRAPH_MIN_S, "the V-hover is a full tell")
	report("Mother: a %.1f m dart takes %.2f s; the bite comes at max(bite, arrival + %.1f s)" % [reach, reach / dart, float(_v(f["hover_min_s"]))])
	var dive: Dictionary = mm["attacks"]["moth_dive"]
	near(float(_v(dive["active_s"])), _floats(dive["range_m"])[1] / float(_v(dive["hit"]["speed_mps"])), 0.02, "the dive's active time is its flight")
	var lantern := 0.0
	for p: String in mm["body"]["parts"].keys():
		if not p.contains("moths"):
			lantern += float(_v(mm["body"]["parts"][p]["mass_kg"]))
	near(float(_v(mm["attacks"]["lantern_fall"]["hit"]["mass_kg"])), lantern, 0.01, "the fall drops the whole lantern")
	var ram: Dictionary = _data("forgotten_lecturer")["attacks"]["easel_ram"]
	at_least(float(_v(ram["active_s"])), _floats(ram["range_m"])[1] / float(_v(ram["hit"]["speed_mps"])) - 0.01, "the easel rolls its whole path")
	var stub: Dictionary = _data("forgotten_lecturer")["attacks"]["chalk_stub"]
	near(float(_v(stub["active_s"])), _floats(stub["range_m"])[1] / float(_v(stub["hit"]["speed_mps"])), 0.02, "the stub's flight")
	var vol: Dictionary = _data("mirror_double")["attacks"]["shard_volley"]
	near(float(_v(vol["active_s"])), _floats(vol["range_m"])[1] / float(_v(vol["hit"]["speed_mps"])), 0.02, "the shards' flight")
	var step: Dictionary = _data("mirror_double")["attacks"]["mirror_step"]
	var slide := float(_v(_data("mirror_double")["locomotion"]["mirror_step"]["speed_mps"]))
	at_least(float(_v(step["active_s"])) * slide, _floats(step["range_m"])[1] - 0.01, "the step covers its slide")


## The puzzles cannot be skipped or cancel themselves, and the read sizes fit the bodies that show them.
func test_revision_rules() -> void:
	var mm := _data("moth_mother")
	check(String(mm["body"]["lift"]["settle_rule"]).contains("SETTLE"), "Mother: losing bearers before the ember phase only settles her")
	at_least(float(_v(mm["body"]["lift"]["heavy_hit_J"])), 50.0, "Mother: a bearer needs a heavy hit")
	at_least(float(_v(mm["body"]["lift"]["climb_s"])), 1.0, "Mother: a readable climb to a dead bearer's thread")
	check(String(mm["attacks"]["lantern_fall"]["effect"]).begins_with("ember phase only"), "Mother: the fall only after the second douse")
	check(String(mm["body"]["lift"]["carrier"]).contains("one driven carrier"), "Mother: one carrier body, no 26:1 rope chain")
	check(String(mm["attacks"]["line_feast"]["joined_clock"]).contains("HER clock"), "Mother: joined glyph moths use her clock")
	var dd := _data("mirror_double")
	check(String(dd["puzzle_rules"]["known_rule"]).contains("preview's start") and String(dd["puzzle_rules"]["known_rule"]).contains("never counted against itself"), "Double: the known schools are a snapshot; the judged spell never counts against itself")
	check(String(dd["puzzle_rules"]["window"]).contains("2 s after"), "Double: the counter window is stated")
	check(String(dd["attacks"]["reflection"]["consumed"]).contains("once"), "Double: each release is copied once")
	at_least(float(_v(dd["attacks"]["reflection"]["preview_layout"]["first_glyph_m"])), READ_GLYPH_M, "Double: the first glyph at read size")
	at_least(float(_v(dd["attacks"]["reflection"]["preview_layout"]["grow_before_release_s"])), TELEGRAPH_MIN_S, "Double: each later glyph at read size a full tell before its release")
	check(String(dd["body"]["wand_hand"]).contains("mirror"), "Double: the wand on the mirrored hand")
	check(dd["attacks"].has("mirror_return"), "Double: the mirror law is its first verb")
	var ll := _data("forgotten_lecturer")
	at_least(float(_v(ll["body"]["props"]["easel_board"]["board_m"])[1]), READ_GLYPH_M + 0.1, "Lecturer: the board holds a read-size glyph")
	at_least(float(_v(ll["body"]["hover"]["max_m"])) + 2.2, 0.5 + float(_v(ll["body"]["props"]["easel_board"]["board_m"])[1]) - 0.2, "Lecturer: he reaches the board's top")
	at_least(_floats(ll["look"]["size_m"])[1], 0.5 + float(_v(ll["body"]["props"]["easel_board"]["board_m"])[1]), "Lecturer: the catalog size holds the board")
	check(String(ll["copy_rules"]["judged"]).contains("aimed at the board or at him") and String(ll["copy_rules"]["judged"]).contains("caught"), "Lecturer: only aimed releases are judged; a wrong copy is caught")
	for ph in ["lecture", "seminar", "examination"]:
		check(String((ll["copy_rules"]["lesson_pools"] as Dictionary).get(ph, "")).length() > 20, "Lecturer: the %s school pool" % ph)
	check(String(ll["body"]["reform"]["rule"]).contains("stored cell mask") and String(ll["body"]["reform"]["pour_proxy"]).contains("damage state"), "Lecturer: regrowth and the pour proxy are specified")
	for id: String in IDS:
		var lk: Dictionary = _data(id)["look"]
		var keys: Array = lk.get("accent_keys", [])
		if lk.has("accent_pair_de_min") and keys.size() == 2:
			at_least(_de00(lk["palette"][keys[0]], lk["palette"][keys[1]]), float(_v(lk["accent_pair_de_min"])), "%s: its two accents are told apart" % id)
	var accents := {}
	for id: String in IDS:
		var lk: Dictionary = _data(id)["look"]
		for k: String in lk.get("accent_keys", []):
			var hexc := String(lk["palette"][k]).to_lower()
			check(not accents.has(hexc), "%s.%s: no two bosses share an accent hex (%s)" % [id, k, hexc])
			accents[hexc] = id


## The Rector's counter must fit inside a Bolt's flight on the tiers that claim it (DESIGN 939's 0.7 s window).
func test_rector_counter_fits() -> void:
	var d := _data(HEAD)
	var c: Dictionary = d["ai"]["counter"]
	var g := float(_v(c["glyph_s"]))
	var f := float(_v(c["tell_frac"]))
	var lane := float(_v(c["lane_m"]))
	var speeds: Array[float] = _floats(c["bolt_speed_mps"])
	var margin := float(_v(c["margin_s"]))
	check(String(c["read_rule"]).contains("never") and String(c["read_rule"]).contains("recognizer"), "she reads the drawn shape, never the recognizer")
	for t: String in DIFFS:
		var tier: Dictionary = d["ai"]["difficulty"][t]
		var cd := float(_v(tier["counter_draw_s"]))
		at_least(cd, float(_v(d["ai"]["min_draw_floor_s"])), "%s: the counter symbol is drawn in view" % t)
		var ready := g * f + float(_v(tier["reaction_s"])) + cd
		var slow_ok := ready <= g + lane / speeds[0] - margin
		check(slow_ok, "%s: she can counter at least a slow Bolt (ready %.2f s)" % [t, ready])
		if t == "normal" or t == "hard":
			check(ready <= g + lane / speeds[1] - margin, "%s: she can counter a medium Bolt (round 2 works)" % t)
		check(ready > g + lane / speeds[2] - margin, "%s: a fast Bolt released at once stays out of her reach (a human limit)" % t)
	check(String(d["moves"]["signature"]["feint"]["what"]).contains("normal and hard"), "feints: round 3 on normal and hard, as the table says")
	check(String(d["sounds"]["voice"]).contains("woman"), "her voice is a woman's (sourcing named)")
