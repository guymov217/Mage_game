extends SceneTree
## The predicted tables of docs/tech/spell_physics.md (2.2, 2.5, 4.4, 5): every momentum comes from Grammar.compose, never by
## hand (critic C2), run through the REFERENCE contact law of section 3 (`law()` below). When SpellContact.resolve exists
## (scripts/spells/spell_contact.gd) the build makes `law()` call it and keeps this tool as the doc's generator.
## Headless, pure (no scene, no physics):
##   godot --headless --path . --script res://tools/spell_physics_table.gd [-- --out=/abs/path.txt]

const Ex := preload("res://tests/casting/spell_examples.gd")
const BODY_KG := 59.3          # the wizard (knockback.md 2): Knockback's own inertia, never the contact law's (C3)

var SP: Dictionary
var lines: PackedStringArray = []


func _init() -> void:
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
	SP = JSON.parse_string(FileAccess.get_file_as_string("res://data/spell_physics.json"))
	_schools()
	_charged()
	_forms()
	_clashes()
	var text := "\n".join(lines)
	print(text)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(text + "\n")
	quit()


func _t(k: String) -> float:
	return Tuning.f("spell_physics." + k)


func _ids() -> Array:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var list: Array = raw.get("schools", raw) if raw is Dictionary else raw
	var ids := []
	for s: Dictionary in list:
		ids.append(String(s.id))
	return ids


func _cls(school: String) -> String:
	return String((SP.schools as Dictionary).get(school, {}).get("class", "stone"))


## A standing, clean cast of `school` as `form`.
func _spec(school: String, form: String, size := RecognitionResult.Size.MEDIUM, charge_s := 0.0) -> SpellSpec:
	var r := Ex.result([Ex.glyph("M", school)], form, size, RecognitionResult.Speed.MEDIUM, charge_s)
	return Grammar.compose(r, CastContext.new())


static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The reference law (section 3). m kg, v the spell's velocity, u the struck point's, n out of the struck surface, M the struck
## thing's mass for the contact (INF: a wizard's part, a wall, the Ward). `action` false: the class action has no target and folds
## back. Returns {J (vector on the struck thing), Jn, Jt, m_r, w_out (relative, after), v_out, alpha, kind, q (action share)}.
func law(cls_id: String, surf_id: String, m: float, v: Vector3, u: Vector3, n: Vector3, M: float, action := false) -> Dictionary:
	var c: Dictionary = SP.classes[cls_id]
	var s: Dictionary = SP.surfaces[surf_id]
	u = u.limit_length(_t("u_max_mps"))
	var w := v - u
	var wn := w.dot(n)
	if wn >= 0.0:
		return {}
	var an := -wn
	var wt := w - wn * n
	var alpha := rad_to_deg(acos(clampf(an / w.length(), -1.0, 1.0)))
	var q := 0.0
	if action and c.get("action") is Dictionary:
		q = float(c.action.share)
	var mm := m * (1.0 - q)
	var sg := _smooth(_t("head_on_deg"), _t("graze_deg"), alpha)
	var e: float
	var f: float
	var absorb: float
	if cls_id == "light":
		var shine := float(s.shine)
		var shiny := shine >= _t("live_shine_min")
		var se := shine + (1.0 - shine) * _smooth(float(c.graze_deg), 90.0, alpha) if shiny else shine
		absorb = 1.0 - se * float(c.reflect)
		e = 1.0 if shiny else float(c.e_matte)
		f = 0.0
	else:
		e = float(c.restitution) * lerpf(float(s.restitution), 1.0, float(c.get("e_own", 0.0)))
		f = sqrt(float(c.friction) * float(s.friction))
		absorb = float(c.absorb)
	if cls_id != "field":
		absorb *= lerpf(1.0, _t("graze_absorb"), sg)
	var ms := mm * absorb
	var mr := mm - ms
	var kM := 1.0 if M == INF else M / (mm + M)
	var Jn := (ms + (1.0 + e) * mr) * an * kM
	var Jt := ms * wt.length() * kM + minf(f * (1.0 + e) * mr * an * kM, mr * wt.length() * kM)
	var J := -n * Jn + (wt.normalized() * Jt if wt.length() > 1e-6 else Vector3.ZERO)
	if cls_id == "phantom":
		J *= float(c.real_share)
	var w_out := Vector3.ZERO
	if mr > 1e-6 and cls_id != "phantom":
		var JM := Vector3.ZERO if M == INF else J * (mm / M)
		w_out = (mm * w - J - JM) / mr
	var v_out := u + (Vector3.ZERO if M == INF else J / M) + w_out
	var kind := "scatter"
	if w_out.length() < _t("stop_mps"):
		kind = "stop"
	elif alpha < _t("head_on_deg") and w_out.length() < _t("crown_k") * w.length():
		kind = "crown"
	elif alpha > _t("graze_deg"):
		kind = "glance"
	return {"J": J, "Jn": Jn, "Jt": Jt, "m_r": mr, "w_out": w_out, "v_out": v_out, "alpha": alpha, "kind": kind, "q": q, "an": an, "w": w.length()}


## The spray count of a contact (C4): from the incoming momentum, medium uncharged (count_mult 1).
func spray_n(cls_id: String, p_in: float) -> int:
	var sp: Variant = (SP.classes[cls_id] as Dictionary).get("spray")
	if not (sp is Dictionary) or not (sp as Dictionary).has("n"):
		return 0
	return int(round(float(sp.n) * pow(p_in / _t("spray_p_ref_Ns"), _t("spray_p_exp"))))


func spray_speed(cls_id: String, r: Dictionary) -> float:
	var sp: Variant = (SP.classes[cls_id] as Dictionary).get("spray")
	var keep := float((sp as Dictionary).get("speed_keep", 0.5)) if sp is Dictionary else 0.5
	return maxf((r.w_out as Vector3).length() * keep, _t("crown_speed_k") * float(r.an))


## Ward cost (4.4): from the incoming momentum; uncharged clamped to ward_bolt_damage, charged x charge^ward_charge_exp.
static func ward_cost(p: float, charge: float) -> float:
	var rng: Array = Tuning.arr("spell_physics.ward_p_range")
	var dmg: Array = Tuning.arr("defense.ward_bolt_damage")
	var t := clampf((p - float(rng[0])) / (float(rng[1]) - float(rng[0])), 0.0, 1.0)
	return lerpf(float(dmg[0]), float(dmg[1]), t) * pow(maxf(charge, 1.0), Tuning.f("spell_physics.ward_charge_exp"))


func _dv(J: float, school: String) -> float:
	return KnockbackModel.hit_P(J, KnockbackModel.school_k(school)) / BODY_KG


func _schools() -> void:
	lines.append("SPELL PHYSICS PREDICTED (tools/spell_physics_table.gd; Grammar.compose, standing, clean, medium Bolt, uncharged)")
	lines.append("J = momentum into the struck thing (N s) and its share of p; robe = a wizard's part (M infinite: Knockback moves the body, C3);")
	lines.append("graze 70 deg: share of the head-on J; toward = head-on with the foe stepping in at 3 m/s; wall = static stone at 45 deg;")
	lines.append("dv = Knockback's whole-body push of the head-on J (gain_hit x school_k / 59.3 kg; knock-down at 3.5); ward = durability cost.")
	lines.append("")
	var head := "%-12s %-8s %5s %5s %5s | %-22s | %5s | %5s | %-28s | %4s %5s %4s" % ["school", "class", "p", "m", "v", "robe head-on J (share)",
		"graze", "towrd", "wall 45: J, out speed, deg n", "dv", "ward", "n"]
	lines.append(head)
	lines.append("-".repeat(head.length()))
	var lo := INF
	var hi := 0.0
	var graze_max := 0.0
	for id: String in _ids():
		var s := _spec(id, "bolt")
		var p := float(Grammar.extras(s).get("momentum", 0.0))
		var m := s.mass_kg
		var v := s.speed_mps
		lo = minf(lo, p)
		hi = maxf(hi, p)
		var cls := _cls(id)
		if cls == "borrow":
			lines.append("%-12s %-8s %5.1f %5.2f %5.1f | (borrows the rolled or made material's class)" % [id, cls, p, m, v])
			continue
		var n := Vector3(0, 0, 1)
		var head_on := law(cls, "robe", m, Vector3(0, 0, -v), Vector3.ZERO, n, INF, cls in ["wave", "gust"])
		var a := deg_to_rad(70.0)
		var graze := law(cls, "robe", m, Vector3(sin(a) * v, 0, -cos(a) * v), Vector3.ZERO, n, INF, cls in ["wave", "gust"])
		var toward := law(cls, "robe", m, Vector3(0, 0, -v), Vector3(0, 0, 3.0), n, INF, cls in ["wave", "gust"])
		var b := deg_to_rad(45.0)
		var wall := law(cls, "stone", m, Vector3(sin(b) * v, 0, -cos(b) * v), Vector3.ZERO, n, INF, cls in ["wave", "gust"])
		var Jh := (head_on.J as Vector3).length()
		var Jg := (graze.J as Vector3).length()
		var gr := Jg / maxf(Jh, 1e-6)
		if cls != "field" and cls != "light":
			graze_max = maxf(graze_max, gr)
		var Jw := (wall.J as Vector3).length()
		var wo: Vector3 = wall.w_out
		var wdeg := rad_to_deg(wo.angle_to(n)) if wo.length() > 1e-3 else 0.0
		lines.append("%-12s %-8s %5.1f %5.2f %5.1f | %5.1f (%4.2f) %-9s | %5.2f | %5.2f | %5.1f, %4.1f m/s, %3.0f %-8s | %4.2f %5.1f %4d" % [id, cls, p, m, v,
			Jh, Jh / p, head_on.kind, gr, (toward.J as Vector3).length() / maxf(Jh, 1e-6), Jw, wo.length(), wdeg, wall.kind,
			_dv(Jh, id), ward_cost(p, 1.0), spray_n(cls, m * v)])
	lines.append("")
	lines.append("medium uncharged p range: %.1f .. %.1f N s (spell_physics.ward_p_range); largest graze share (field, light exempt): %.2f" % [lo, hi, graze_max])
	lines.append("")


func _charged() -> void:
	lines.append("LARGE and LARGE FULLY CHARGED Bolts (casting.full_charge_s): p, head-on J on a robe, Knockback dv, Ward cost (100 = broken)")
	var head := "%-12s | %6s %5s %6s | %6s %5s %6s %6s" % ["school", "L p", "dv", "ward", "L+ch p", "charge", "dv", "ward"]
	lines.append(head)
	lines.append("-".repeat(head.length()))
	for id: String in ["fire", "water", "earth", "ice", "metal", "air", "telekinesis", "lightning", "arcane"]:
		var L := _spec(id, "bolt", RecognitionResult.Size.LARGE)
		var C := _spec(id, "bolt", RecognitionResult.Size.LARGE, Tuning.f("casting.full_charge_s"))
		var pL := float(Grammar.extras(L).get("momentum", 0.0))
		var pC := float(Grammar.extras(C).get("momentum", 0.0))
		var cls := _cls(id)
		var JL := (law(cls, "robe", L.mass_kg, Vector3(0, 0, -L.speed_mps), Vector3.ZERO, Vector3(0, 0, 1), INF).J as Vector3).length()
		var JC := (law(cls, "robe", C.mass_kg, Vector3(0, 0, -C.speed_mps), Vector3.ZERO, Vector3(0, 0, 1), INF).J as Vector3).length()
		lines.append("%-12s | %6.1f %5.2f %6.1f | %6.1f %6.2f %5.2f %6.1f" % [id, pL, _dv(JL, id), ward_cost(pL, 1.0), pC, C.charge, _dv(JC, id), ward_cost(pC, C.charge)])
	lines.append("")


## C1: the proposed momentum of every form (data/spell_physics.json forms.<f>.p), from the grammar's mass (matter x power).
func _forms() -> void:
	var v_ref := float(Tuning.arr("spell.bolt_speed_mps")[1])
	lines.append("FORMS (C1): the grammar's momentum today (extra.momentum) and the proposed rule, medium, standing (v_ref %.0f m/s)" % v_ref)
	var head := "%-12s %-7s | %8s | %-44s" % ["school", "form", "today", "proposed"]
	lines.append(head)
	lines.append("-".repeat(head.length()))
	for id: String in ["fire", "earth", "air"]:
		for form: String in ["bolt", "burst", "nova", "beam", "wall", "raise", "rune", "imbue"]:   # (Mark, Tether, Orbit: design/new-forms, not in this grammar yet)
			var s := _spec(id, form)
			var today := float(Grammar.extras(s).get("momentum", 0.0))
			var fk: Variant = (SP.forms[form] as Dictionary).get("form_k")
			var prop := ""
			match form:
				"bolt", "raise":
					prop = "%.1f N s (as built)" % today
				"burst", "nova", "mark":
					prop = "%.1f N s (mass %.2f x %.0f x %.2f)" % [s.mass_kg * v_ref * float(fk), s.mass_kg, v_ref, float(fk)]
				"beam":
					prop = "flux %.1f N s per s, %.1f over %.0f s" % [s.mass_kg * v_ref * float(fk), s.mass_kg * v_ref * float(fk) * s.duration_s, s.duration_s]
				"orbit":
					prop = "%.1f N s per body (x%d)" % [s.mass_kg / maxf(1.0, s.copies) * v_ref * float(fk), maxi(1, s.copies)]
				"wall":
					prop = "rising %.1f N s (mass x raise speed)" % [s.mass_kg * Tuning.f("spell.raise_speed_mps")]
				"rune":
					prop = "runes.json (rune.burst_J x power x k)"
				"imbue":
					prop = "the weapon swing's own"
				"tether":
					prop = "none (a joint; tether.cut_J)"
			lines.append("%-12s %-7s | %8.1f | %s" % [id, form, today, prop])
	lines.append("")


## Section 5: two medium bolts meeting head-on (two-body law along the line of centres, e = e1 x e2).
func _clashes() -> void:
	lines.append("CLASHES (section 5): medium Bolts head-on; J = the impulse each loses; breaks when J / p_i >= break_share")
	var pairs := [["fire", "fire"], ["earth", "fire"], ["earth", "ice"], ["metal", "arcane"], ["water", "air"]]
	for pr: Array in pairs:
		var a := _spec(pr[0], "bolt")
		var b := _spec(pr[1], "bolt")
		var ca: Dictionary = SP.classes[_cls(pr[0])]
		var cb: Dictionary = SP.classes[_cls(pr[1])]
		var e := float(ca.restitution) * float(cb.restitution)
		var mu := a.mass_kg * b.mass_kg / (a.mass_kg + b.mass_kg)
		var rel := a.speed_mps + b.speed_mps
		var J := (1.0 + e) * mu * rel
		var pa := a.mass_kg * a.speed_mps
		var pb := b.mass_kg * b.speed_mps
		var bs := _t("break_share")
		var fa := "breaks" if J / pa >= bs else "flies on at %.1f m/s" % [(pa - J) / a.mass_kg]
		var fb := "breaks" if J / pb >= bs else "flies on at %.1f m/s" % [(pb - J) / b.mass_kg]
		lines.append("  %s (%.1f) vs %s (%.1f): J %.1f; %s %s (loses %.2f), %s %s (loses %.2f)" % [pr[0], pa, pr[1], pb, J, pr[0], fa, J / pa, pr[1], fb, J / pb])
	lines.append("")
