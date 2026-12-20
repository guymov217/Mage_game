extends OrdanTest
## The detailed designs of six creatures that disrupt the casting hand (docs/bestiary/<id>.md, data/creatures/bestiary/<id>.json):
## Mana Leech, Lantern Eater, Glyph Moth, Wandering Echo, Alchemy Toad, Living Bell. Pure data checks:
## - every file parses, carries no bare number ({value, doc, impl}), points at its md file and its Hebrew summary in DESIGN.md;
## - all 28 schools and the 8 forms are answered;
## - the animation set is complete (idle ... death), keys ascend, every state says how it is driven;
## - every attack is telegraphed >= 0.3 s on every difficulty tier, says how to dodge it and how it meets draw-then-aim;
## - every push tier is recomputed from the momentum through the knockback model (gain_hit 2.0, gain_blast 7.0, 59.3 kg,
##   tiers 1.0 / 2.5 / 5.0 m/s) and contact hits carry at least their body's momentum;
## - the body's parts add up to its mass, it says what is inside (never hollow), how it wears down and what it leaves;
## - palette rules: accents bright and away from every school colour and the Ward (CIEDE2000), matter unsaturated;
## - every creature is at least 10 px wide from the foe camera at 12 m;
## - modes are filled (trials, waves, deathmatch, summon), names exist in i18n/creatures, tests and shots are listed.
## Added with the answers to the critique of 80f0414 (docs/bestiary/<id>.md section 11):
## - every attack has a pose track (joint targets in rad on the rig's own channels, root offsets, strike and contact frames, follow-through,
##   recovery) whose last anticipation key is its telegraph; difficulty stretches only the hold, and on every tier the hold survives;
## - every creature has knock.tier_dv and every attack says how it is interrupted;
## - a point push carries m v for light bodies, or the documented effective-mass rule J = (1 + e) mu v (mu = M 59.3 / (M + 59.3)),
##   or a documented cap; never an unexplained number;
## - one colour rule: every colour CIE76 >= 10 from schools and the Ward, accents also CIEDE2000 >= 10 and >= 15 from the Ward,
##   and each creature's accents >= 10 from every other creature's in the group;
## - the specific fixes hold: the moth's comma reset and 1.0 s bite on every tier, the bell's swing-driven countdown, toll before death and
##   real ring blast, the toad's mouth swallow and orb-free tongue, the eater's non-hooded silhouette, the moth summon count matching the Rector.

const IDS := ["mana_leech", "lantern_eater", "glyph_moth", "wandering_echo", "alchemy_toad", "living_bell"]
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
const CAP_PER_WIZARD := 6          # data/tuning.json creature.cap_per_wizard
const HOLD_MIN_S := 0.05           # the stretched hold of a pose track never vanishes
const LIGHT_BODY_KG := 6.0         # below this a contact's J is m v; above it the effective-mass rule is required
const G := 9.81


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


func _de76(h1: String, h2: String) -> float:
	var p := _lab(h1)
	var q := _lab(h2)
	return sqrt(pow(p[0] - q[0], 2) + pow(p[1] - q[1], 2) + pow(p[2] - q[2], 2))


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
	else:
		check(false, "%s.%s: push kind %s" % [id, name, kind])


## Critique M3 / H2: a contact's J is the body's m v (light bodies), the effective-mass rule (heavy bodies) or a documented cap.
func _check_contact(id: String, name: String, h: Dictionary, j: float) -> void:
	var m := float(_v(h.get("mass_kg")))
	var v := float(_v(h.get("speed_mps")))
	var rule := String(h.get("effective_rule", "mv"))
	if rule == "effective_mass":
		var e := float(_v(h.get("restitution")))
		var mu := m * WIZ_KG / (m + WIZ_KG)
		near(j, (1.0 + e) * mu * v, 0.02 * j + 0.05, "%s.%s: J = (1 + e) mu v (effective-mass rule)" % [id, name])
	elif rule == "capped":
		check(String(h.get("cap_note", "")).length() > 40, "%s.%s: a capped push says why" % [id, name])
		at_most(j, m * v, "%s.%s: the cap is below m v" % [id, name])
	else:
		at_most(m, LIGHT_BODY_KG, "%s.%s: a body over 6 kg must use the effective-mass rule" % [id, name])
		near(j, m * v, 0.05 * m * v + 0.05, "%s.%s: J = m v (light body)" % [id, name])


func _tier_telegraphs(id: String, base: float, key: Variant) -> Array[float]:
	var out: Array[float] = []
	var dif: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("difficulty", {})
	for t: String in DIFFS:
		if key == null or String(key) == "":
			out.append(base)
		else:
			out.append(float(_v((dif.get(t, {}) as Dictionary).get(String(key)))))
	return out


func _check_keys(id: String, where: String, keys: Array, chans: Dictionary) -> void:
	var last := -1.0
	for k: Dictionary in keys:
		var t := float(k.get("t", -1.0))
		check(t > last, "%s %s: keys ascend" % [id, where])
		last = t
		check((k.get("root", []) as Array).size() == 3, "%s %s: a root offset [x, y, z]" % [id, where])
		var jd: Dictionary = k.get("j", {})
		check(not jd.is_empty(), "%s %s: joint targets" % [id, where])
		for ch: String in jd.keys():
			check(chans.has(ch), "%s %s: %s is a rig channel" % [id, where, ch])
			if chans.has(ch):
				at_most(absf(float(jd[ch])), float(chans[ch]) + 0.001, "%s %s: %s within its limit" % [id, where, ch])


## Critique C2: per-attack pose tracks; difficulty stretches only the hold.
func _check_track(id: String, name: String, a: Dictionary) -> void:
	var tr: Variant = _v(a.get("anim"))
	check(tr is Dictionary, "%s.%s has a pose track" % [id, name])
	if not tr is Dictionary:
		return
	var chans: Dictionary = _v((_data(id).get("rig", {}) as Dictionary).get("channels", {}))
	var ant: Array = tr.get("anticipation", [])
	at_least(ant.size(), 3, "%s.%s: at least three anticipation keys" % [id, name])
	_check_keys(id, name + " anticipation", ant, chans)
	_check_keys(id, name + " active", tr.get("active", []), chans)
	_check_keys(id, name + " recovery", tr.get("recovery", []), chans)
	var base := float(_v(a.get("telegraph_s")))
	var last := float((ant[ant.size() - 1] as Dictionary).get("t", 0.0)) if ant.size() > 0 else -1.0
	near(last, base, 0.001, "%s.%s: the last anticipation key is the telegraph" % [id, name])
	var hold: Array = tr.get("hold", [])
	check(hold.size() == 2 and float(hold[0]) >= 0.0 and float(hold[1]) <= base + 0.001 and float(hold[1]) >= float(hold[0]), "%s.%s: the hold lies inside the anticipation" % [id, name])
	if hold.size() == 2:
		var tels := _tier_telegraphs(id, base, tr.get("tier_key"))
		for i in tels.size():
			var stretched := float(hold[1]) - float(hold[0]) + tels[i] - base
			if tr.get("tier_key") != null:
				at_least(stretched, HOLD_MIN_S, "%s.%s: the hold survives on %s (%.2f s)" % [id, name, DIFFS[i], stretched])
			at_least(tels[i], TELEGRAPH_MIN_S, "%s.%s telegraph on %s" % [id, name, DIFFS[i]])
	check(float(tr.get("contact_frame_s", -1.0)) >= float(tr.get("strike_frame_s", 0.0)), "%s.%s: contact at or after the strike frame" % [id, name])
	at_most(float(tr.get("contact_frame_s", 0.0)), float(_v(a.get("active_s"))) + 0.001, "%s.%s: contact inside the active time" % [id, name])
	var ft: Dictionary = tr.get("follow_through", {})
	check(ft.has("overshoot_rad") and ft.has("settle_s"), "%s.%s: follow-through (overshoot and settle)" % [id, name])


func test_files_and_docs() -> void:
	var design := _text("res://docs/DESIGN.md")
	for id: String in IDS:
		var d := _data(id)
		check(not d.is_empty(), "%s parses" % id)
		eq(String(d.get("id", "")), id, "%s: id" % id)
		check(String(d.get("doc", "")).begins_with("הבסטיארי הקסום"), "%s: doc points into the bestiary chapter" % id)
		var md := _text("res://" + String(d.get("design_doc", "")))
		check(md.length() > 8000, "%s: the md design exists and is full (%d chars)" % [id, md.length()])
		for sec in ["## 1.", "## 2.", "## 3.", "## 4.", "## 5.", "## 6.", "## 7.", "## 8.", "## 9."]:
			check(md.contains(sec), "%s.md has section %s" % [id, sec])
		var head := "### " + String(d.get("design_section", "?"))
		var at := design.find(head)
		check(at >= 0, "DESIGN.md has \"%s\"" % head)
		if at >= 0:
			var body := design.substr(at, 3000)
			check(body.contains("docs/bestiary/%s.md" % id), "%s: the Hebrew summary points at its md file" % id)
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
		check(an.size() > ANIMS.size(), "%s has at least one state of its own mechanic" % id)
		for st: String in an.keys():
			var e: Dictionary = an[st]
			var keys: Array[float] = _floats(e.get("keys_s"))
			check(keys.size() >= 2, "%s.%s has keys" % [id, st])
			for i in range(1, keys.size()):
				check(keys[i] > keys[i - 1], "%s.%s keys ascend" % [id, st])
			check(String(e.get("drive", "")) != "" and String(e.get("what", "")).length() > 20, "%s.%s says how it is driven and what we see" % [id, st])
		var death := String((an.get("death", {}) as Dictionary).get("what", ""))
		check(death.contains("burn") or death.contains("fire") or death.contains("unravel") or death.contains("silent"), "%s: death by cause" % id)


func test_attacks() -> void:
	for id: String in IDS:
		var d := _data(id)
		var atk: Dictionary = d.get("attacks", {})
		at_least(atk.size(), 3, "%s has a move list" % id)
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
				_check_contact(id, name, h, float(_v(a["push"]["J_Ns"])))
			if hk == "blast":
				check(float(_v(h.get("J_Ns"))) > 0.0, "%s.%s: a blast emitter has a real impulse (never 0 kg)" % [id, name])
			check(String(a.get("interrupt", "")).length() > 10, "%s.%s says how it is interrupted" % [id, name])
			_check_track(id, name, a)
			if hk in ["blunt", "stab", "cut"]:
				bodily += 1
		check(bodily >= 1 or id == "glyph_moth", "%s hurts with its own body at least once" % id)


func test_difficulty_tiers() -> void:
	for id: String in IDS:
		var dif: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("difficulty", {})
		var keys: Array = (dif.get("trials", {}) as Dictionary).keys()
		for t: String in DIFFS:
			check(dif.has(t), "%s has the %s tier" % [id, t])
			eq((dif.get(t, {}) as Dictionary).keys(), keys, "%s: the %s tier sets the same values" % [id, t])
			for k: String in keys:
				if k.ends_with("telegraph_s") or k == "redraw_s":
					at_least(float(_v(dif[t][k])), TELEGRAPH_MIN_S, "%s.%s.%s" % [id, t, k])
		var st: Dictionary = (_data(id).get("ai", {}) as Dictionary).get("states", {})
		at_least(st.size(), 6, "%s: a state machine" % id)
		for s: String in st.keys():
			check(String(st[s].get("enter", "")) != "" and String(st[s].get("exit", "")) != "", "%s.%s has conditions" % [id, s])
		for k in ["target", "spacing", "cover", "group"]:
			check(String(_data(id)["ai"].get(k, "")).length() > 10, "%s: ai.%s" % [id, k])
	# the bite never comes before the human could read the stroke's length: it reacts to time, not to the glyph
	var bite: Dictionary = _data("glyph_moth")["attacks"]["line_bite"]
	near(float(_v(bite["bite_at_s"])) - float(_v(bite["commit_at_s"])), float(_v(bite["telegraph_s"])), 0.001, "the moth's tell is commit to bite")
	eq(float(_v(bite["bite_at_s"])), 1.0, "DESIGN: a symbol longer than one second comes out cut")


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
		at_least((b.get("remains", {}) as Dictionary).size(), 3, "%s: remains by cause" % id)
	var dmg: Dictionary = _data("lantern_eater")["body"]["wear"]
	check(float(_v(dmg["dmg_dark"])) > 0.0, "the Lantern Eater is never immune")
	check(float(_v(dmg["dmg_exposed"])) > float(_v(dmg["dmg_lit"])) and float(_v(dmg["dmg_lit"])) > float(_v(dmg["dmg_dark"])), "light makes it weaker step by step")


func test_palette_rules() -> void:
	var res := _reserved()
	at_least(res.size(), 29, "27 school colours + blades + the Ward")
	for id: String in IDS:
		var lk: Dictionary = _data(id).get("look", {})
		var pal: Dictionary = lk.get("palette", {})
		for k: String in pal.keys():
			check(Color.html_is_valid(String(pal[k])), "%s colour %s" % [id, k])
			check((lk.get("palette_roles", {}) as Dictionary).has(k), "%s colour %s has a role" % [id, k])
		at_least(float(_v(lk.get("accent_cover"))), 0.08, "%s: the bright accent covers 8%% (bible 1.3)" % id)
		at_least(float(_v(lk.get("reserved_de_min"))), 10.0, "%s: one bestiary threshold (>= 10)" % id)
		for k: String in lk.get("accent_keys", []):
			at_least(_lab(pal[k])[0], float(_v(lk.get("accent_lstar_min"))), "%s accent %s L*" % [id, k])
			for s: String in res.keys():
				at_least(_de00(pal[k], res[s]), float(_v(lk.get("reserved_de_min"))), "%s accent %s vs %s" % [id, k, s])
			at_least(_de00(pal[k], WARD), float(_v(lk.get("ward_de_min"))), "%s accent %s keeps 15 from the Ward" % [id, k])
		for k: String in pal.keys():
			if id == "mana_leech" and k == "mana_sac":
				continue
			for s: String in res.keys():
				at_least(_de76(pal[k], res[s]), float(_v(lk.get("reserved_min_de76"))), "%s colour %s vs %s (CIE76)" % [id, k, s])
		for k: String in lk.get("matter_keys", []):
			var l := _lab(pal[k])
			at_most(sqrt(l[1] * l[1] + l[2] * l[2]), float(_v(lk.get("matter_chroma_max"))), "%s matter %s is not saturated" % [id, k])
			for s: String in res.keys():
				at_least(_de00(pal[k], res[s]), float(_v(lk.get("matter_de_min"))), "%s matter %s vs %s" % [id, k, s])
		eq((lk.get("accent_keys", []) as Array).size() + (lk.get("matter_keys", []) as Array).size(), pal.size() - (1 if id == "mana_leech" else 0), "%s: every colour is matter or accent (the leech's sac is the HUD mana colour)" % id)


func test_accents_are_each_creatures_own() -> void:
	for i in IDS.size():
		for j in range(i + 1, IDS.size()):
			var a: Dictionary = _data(IDS[i])["look"]
			var b: Dictionary = _data(IDS[j])["look"]
			for ka: String in a.get("accent_keys", []):
				for kb: String in b.get("accent_keys", []):
					at_least(_de00(a["palette"][ka], b["palette"][kb]), 10.0, "%s %s vs %s %s: own accent family" % [IDS[i], ka, IDS[j], kb])


func test_knock_tiers() -> void:
	for id: String in IDS:
		var kn: Dictionary = _data(id).get("knock", {})
		var tv: Array[float] = _floats(kn.get("tier_dv"))
		eq(tv.size(), 3, "%s: knock.tier_dv [stagger, knockdown, fly]" % id)
		if tv.size() == 3:
			check(tv[0] < tv[1] and tv[1] < tv[2], "%s: tiers ascend" % id)
		check(String(kn.get("interrupt_rule", "")).length() > 20, "%s: the interrupt rule" % id)
		eq(_floats(kn.get("shed_by_tier")).size(), 4, "%s: shed by tier (rock, stagger, knockdown, fly)" % id)
		check(kn.has("bend_rad_per_mps") and kn.has("lag_s"), "%s: bend and lag chain" % id)


func test_critique_fixes() -> void:
	# glyph moth: commas reset the clock, the bite is never before 1.0 s, the dart reaches the segment in time
	var moth := _data("glyph_moth")
	var bite: Dictionary = moth["attacks"]["line_bite"]
	check(String(bite.get("comma_resets", "")).contains("comma"), "the moth's clock resets on a comma pause (as the Mother of Moths)")
	check(String(bite.get("dwell_rule", "")) != "", "the moth says what a bite during the dwell does")
	for t: String in DIFFS:
		at_least(float(_v(moth["ai"]["difficulty"][t]["bite_at_s"])), 1.0, "the moth bites at 1.0 s or later on %s" % t)
	at_most(float(_v(bite["dart_reach_m"])) / float(_v(moth["locomotion"]["dart"]["speed_mps"])), float(_v(bite["arrive_by_s"])) + 0.001, "the dart arrives by commit + 0.25 s")
	at_least(float(_v(moth["look"]["tell_read"]["flare_px_12m"])), 10.0, "the bite's tell reads >= 10 px at 12 m")
	var rector := JSON.stringify(_json("res://data/creatures/bestiary/academy_head.json"))
	check(not rector.contains("two glyph moths"), "the Rector summons a moth swarm like any beasts caster")
	check(String(moth["appears"]["summon"]["text"]).contains("swarm of 3"), "one summon cast is a swarm of 3")
	# living bell: a natural swing drives the ring, the toll comes before death, the ring is a real blast, no hold
	var bell := _data("living_bell")
	var period := 2.0 * PI * sqrt(float(_v(bell["body"]["poise"]["swing_len_m"])) / G)
	near(period, float(_v(bell["body"]["poise"]["period_s"])), 0.02, "the bell's period is its pendulum's")
	for t: String in DIFFS:
		var tier: Dictionary = bell["ai"]["difficulty"][t]
		check(not tier.has("hold_s"), "no tier holds a ring (%s)" % t)
		near(float(_v(tier["interval_s"])), float(_v(tier["half_swings"])) * period / 2.0, 0.05, "the interval is whole half-swings (%s)" % t)
	at_most(float(_v(bell["body"]["wear"]["toll_shell_lost"])), float(_v(bell["body"]["wear"]["shell_lost_dead"])) - 0.1, "the toll comes well before death")
	at_least(float(_v(bell["look"]["geometry"]["clapper_px_12m"])), 10.0, "the clapper ball reads at 12 m")
	at_most(float(_v(bell["look"]["geometry"]["lip_height_m"])) - float(_v(bell["look"]["geometry"]["clapper_below_lip_m"])) - float(_v(bell["look"]["geometry"]["clapper_ball_m"])) / 2.0, 1.8, "the clapper hangs at a standing wand's height")
	check(bell["look"]["palette"].has("hour_marks") and not bell["look"]["palette"].has("runes"), "the bell has hour marks, not runes")
	# alchemy toad: the mouth swallows, the tongue never takes orbs, the hop adds up
	var toad := _data("alchemy_toad")
	var sw: Dictionary = toad["body"]["swallow"]
	for s: String in ["time", "arcane", "psychic"]:
		check((sw["never_swallowed"] as Array).has(s), "the toad never swallows %s" % s)
	check(not toad["body"]["wear"].has("front_cone_deg"), "no front cone: the swallow is at the mouth")
	for t: String in DIFFS:
		check(not (toad["ai"]["difficulty"][t] as Dictionary).has("tongue_takes_orbs"), "the tongue never takes orbs (%s)" % t)
	var hop: Dictionary = toad["locomotion"]["hop"]
	near(2.0 * float(_v(hop["launch_up_mps"])) * float(_v(hop["launch_fwd_mps"])) / G, 1.1, 0.05, "the hop's numbers give its 1.1 m")
	# lantern eater: not a hooded figure, never cuts a stroke
	var eater := _data("lantern_eater")
	var sil := String(eater["look"]["silhouette"]).to_lower()
	check(not sil.contains("hood") and not sil.contains("cloak") and not sil.contains("robe"), "the eater's silhouette is no hooded cloak")
	var sz: Array[float] = _floats(eater["look"]["size_m"])
	check(sz[0] > sz[1], "the eater is wider than tall (never reads as a wizard)")
	check(not eater["attacks"].has("smother"), "no face-wrap smother")
	check(not String(eater["attacks"]["orb_gulp"]["area"]).contains("drawing a glyph"), "the gulp takes held orbs only")
	# the echo's chapter 7 lesson does not need sound (a chapter 8 school)
	check(not String(_data("wandering_echo")["appears"]["trials"]["lesson"]).to_lower().contains("sound"), "the echo's lesson uses chapter 7 tools")
	# stroke effects share one network rule
	for id: String in ["glyph_moth", "living_bell", "mana_leech"]:
		check(String(_data(id).get("net", "")).contains("tick"), "%s: stroke effects are judged on the sim tick" % id)
	for id: String in IDS:
		check(String((_data(id).get("tests", {}) as Dictionary).get("i18n", "")).contains("16"), "%s: an i18n line" % id)


func test_readable_from_12m() -> void:
	for id: String in IDS:
		var lk: Dictionary = _data(id).get("look", {})
		var sz: Array[float] = _floats(lk.get("size_m"))
		var dims: Array[float] = sz.duplicate()
		if lk.has("read_dims"):
			dims = []
			for i: float in _floats(lk["read_dims"]):
				dims.append(sz[int(i)])
		else:
			dims.sort()
			dims = [dims[1], dims[2]]
		var w := dims.min() as float
		var px := w * float(_v(lk.get("read_12m_px_per_m")))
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
		at_least(suites.size(), 4, "%s lists its gate suites" % id)
		at_least(((d.get("tests", {}) as Dictionary).get("shots", []) as Array).size(), 5, "%s lists the shots" % id)
		at_least((d.get("sounds", {}) as Dictionary).size(), 6, "%s has its sound cues" % id)
		at_least((d.get("vfx", {}) as Dictionary).size(), 4, "%s has its VFX cues" % id)
	var moth: Dictionary = _data("glyph_moth")["appears"]["summon"]
	at_most(float(_v(moth["swarm"])), CAP_PER_WIZARD, "a moth swarm fits the per-wizard cap")
