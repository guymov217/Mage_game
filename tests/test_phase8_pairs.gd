extends Node
## Phase 8. Admission, grammar, actual Bolt dispatch plans and a standard contact
## probe. No arena, drawing, frame simulation, win-rate claims or save changes.
## -- --test test_phase8_pairs --pair-report writes a TSV under user:// only.
const Ex := preload("res://tests/casting/spell_examples.gd")
const Lab := preload("res://scripts/duel/school_bolt.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
# Direct, impulse-only reactions support a controlled sample with no scene.
# Other handlers require heat, clothing, perception, surfaces or a seeded roll.
const KINETIC := ["earth", "air", "telekinesis", "levitation", "metal", "necromancy",
	"blood", "arcane", "time", "gravity", "space", "size", "sound", "nature", "animation", "beasts"]
const REPORT := "user://phase8_pairs.tsv"
const COLS := [
	"subject", "payload", "name_en", "kind", "price_tier", "mana", "blood_debt",
	"duel_forms", "lab_forms", "lab_route", "duel_profile", "lab_effects",
	"lab_class", "lab_mps", "lab_in_Ns", "lab_robe", "lab_robe_Ns", "lab_ward",
	"lab_ward_cost", "lab_ward_push", "double_matches_solo_plan", "post_contact", "solo_mana", "solo_blood_debt",
	"lab_still_xyz", "lab_falling_xyz", "same_reactions_reverse",
	"same_lab_probe_reverse", "same_name_reverse", "same_locales_reverse",
	"extra_locale_collisions", "presenter_body", "presenter_variant", "same_presenter_reverse"
]

var t
var _lab: Lab
var _target: Fighter


# Clean, normal, non-perfect, medium, stationary, fully supplied, standard wand.
# The same grammar fixture as test_combinations allows equal inputs across pairs.
func _spell(a: String, b: String) -> SpellSpec:
	var glyphs := [Ex.glyph(Grammar.school(a).symbol, a)]
	if b != "":
		glyphs.append(Ex.glyph(Grammar.school(b).symbol, b))
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	return Grammar.compose(Ex.result(glyphs, "bolt"), ctx)


func _num(x: float) -> String:
	return "%.4f" % x


# _reaction returns the movement request before _move's caps, guard, control
# claim and ceiling check. No body enters the tree. Use the same one-part
# target at rest, then moving sideways at 2 m/s and falling at 3 m/s.
func _movement(plan: Dictionary, velocity: Vector3) -> String:
	_target.torso.linear_velocity = velocity
	var request := Vector3.ZERO
	var debris := {}
	for id: String in plan.effects:
		if id not in KINETIC:
			return ""
		request += _lab._reaction(id, _target, _target, _target.torso, Vector3.ZERO,
			Vector3.FORWARD, plan.effects[id], debris)
	t.check(request.is_finite(), "finite reaction request")
	return ",".join([_num(request.x), _num(request.y), _num(request.z)])


# Same inputs as SchoolBolt.launch -> SpellPhysics.bolt -> SpellContact.
# Stationary, head-on, no second conductor. Read pooled results immediately.
# A robe contact measures transfer before SolidMatter, health, or control.
func _probe(row: Dictionary, spec: SpellSpec, cfg: Dictionary) -> void:
	var plan := Lab.recipe(spec, cfg)
	var speed := float(plan.speed)
	var impulse := float(plan.momentum)
	var cls := SpellContact.class_of(spec.subject)
	if cls == "borrow":
		cls = "stone"
	t.check(speed > 0 and impulse > 0 and impulse <= float(cfg.max_J), "lab budget " + spec.name)
	var effects := PackedStringArray()
	var total := 0.0
	for id: String in plan.effects:
		var k := float(plan.effects[id])
		effects.append(id + "=" + _num(k))
		total += k
	t.check(total > 0.0 and total <= 1.00001, "one shared reaction budget " + spec.name)
	row.lab_effects = ",".join(effects)
	row.lab_class = cls
	row.lab_mps = _num(speed)
	row.lab_in_Ns = _num(impulse)
	var mass := impulse / speed
	var v := Vector3.FORWARD * speed
	var mult := FxRecipes.count_mult(spec.size_class, spec.charge)
	var robe := SpellContact.resolve(cls, "robe", mass, v, Vector3.ZERO, Vector3.BACK, INF, false, mult)
	t.check(robe.ok and robe.J.is_finite(), "robe contact " + spec.name)
	row.lab_robe = robe.kind
	row.lab_robe_Ns = _num(robe.J.length())
	var ward := SpellContact.resolve(cls, "ward", mass, v, Vector3.ZERO, Vector3.BACK, INF, false, mult)
	t.check(ward.ok and ward.J.is_finite(), "Ward contact " + spec.name)
	row.lab_ward = ward.kind
	row.lab_ward_cost = _num(SpellContact.ward_cost(ward.p_in, spec.charge))
	row.lab_ward_push = _num(SpellContact.ward_push(mass, ward.w, ward.n))
	# Separate the pre-reaction contact outcome from weighted status handlers.
	row.probe = [row.lab_mps, row.lab_in_Ns, row.lab_robe, row.lab_robe_Ns,
		row.lab_ward, row.lab_ward_cost, row.lab_ward_push]
	if spec.subject == spec.payload:
		var solo := _spell(spec.subject, "")
		row.double_matches_solo_plan = int(plan == Lab.recipe(solo, cfg))
		row.solo_mana = _num(solo.mana_cost)
		row.solo_blood_debt = _num(solo.blood_debt)
		row.post_contact = Lab.double_path(spec.subject)
		return # movement depends on the live field, target and cover
	row.lab_still_xyz = _movement(plan, Vector3.ZERO)
	row.lab_falling_xyz = _movement(plan, Vector3(2, -3, 0))


func _pair(a: String, b: String, picker: Picker, caster: Caster, languages: Array, cfg: Dictionary) -> Dictionary:
	var s := _spell(a, b)
	var key := a + ">" + b
	var data := Grammar.matrix_entry(a, b)
	t.check(not data.is_empty() and s.subject == a and s.payload == b and s.form == "bolt", "pair " + key)
	t.check(is_finite(s.mana_cost) and is_finite(s.blood_debt) and maxf(s.mana_cost, s.blood_debt) > 0.0, "cost " + key)
	var row := {"subject": a, "payload": b, "kind": data.get("kind", ""), "price_tier": data.get("tier", ""),
		"mana": _num(s.mana_cost), "blood_debt": _num(s.blood_debt), "names": {}}
	for code: String in languages:
		var label := SpellNames.of(s, code)
		t.check(not label.strip_edges().is_empty() and not label.contains(SpellNames.MISSING_L), "spell words " + code + " " + key)
		row.names[code] = label
	row.name_en = row.names.en
	var x := String(Grammar.school(a).symbol)
	var y := String(Grammar.school(b).symbol)
	picker._choices = [x, y]
	var allowed := picker._forms()
	row.lab_forms = ",".join(allowed)
	var forms := PackedStringArray()
	if x in caster.symbols and y in caster.symbols:
		for form: String in SpellPresenter.FORMS_FX:
			if caster.form_allowed(form):
				forms.append(form)
	row.duel_forms = ",".join(forms)
	var profile := Mix.profile(s)
	row.duel_profile = profile.get("id", "")
	var presenter := SpellPresenter.opts_of(s, Vector3.ZERO, Vector3.FORWARD)
	row.presenter_body = presenter.school
	row.presenter_variant = presenter.variant
	t.check("bolt" in allowed, "picker admits the pair " + key)
	if Lab.takes(s):
		row.lab_route = "lab"
		for ending in ["rune", "raise"]:
			t.check(ending in allowed, "picker admits " + ending + " for " + key)
		_probe(row, s, cfg)
	else:
		row.lab_route = "mix" if not profile.is_empty() else "fallback"
	t.check(row.lab_route != "fallback", "no silent lab fallback " + key)
	if "bolt" in forms:
		t.check(not profile.is_empty(), "standard duel profile " + key)
	return row


func _compare(row: Dictionary, reverse: Dictionary) -> void:
	if row.subject == row.payload:
		return
	var same := PackedStringArray()
	for code: String in row.names:
		if row.names[code] == reverse.names[code]:
			same.append(code)
	row.same_name_reverse = int("en" in same)
	row.same_locales_reverse = same.size()
	if "en" not in same:
		row.extra_locale_collisions = ",".join(same)
	row.same_presenter_reverse = int(row.presenter_body == reverse.presenter_body and row.presenter_variant == reverse.presenter_variant)
	if row.has("probe") and reverse.has("probe"):
		row.same_lab_probe_reverse = int(row.probe == reverse.probe)
		if row.lab_still_xyz != "" and reverse.lab_still_xyz != "":
			row.same_reactions_reverse = int(row.lab_still_xyz == reverse.lab_still_xyz and row.lab_falling_xyz == reverse.lab_falling_xyz)


func _write(rows: Dictionary) -> void:
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	if not t.check(file != null, "open " + REPORT):
		return
	file.store_line("\t".join(COLS))
	for item: Dictionary in rows.values():
		var fields := PackedStringArray()
		for key: String in COLS:
			var cell := str(item.get(key, "")).replace("\t", " ").replace("\n", " ").replace("\r", " ")
			fields.append(cell if cell != "" else "-")
		file.store_line("\t".join(fields))
	file.flush()
	t.check(file.get_error() == OK, "flush " + REPORT)
	file.close()
	print("   ", ProjectSettings.globalize_path(REPORT))


func test_pair_audit() -> void:
	var languages: Array = JSON.parse_string(FileAccess.get_file_as_string(SpellNames.RULES_PATH)).languages.keys()
	t.eq(languages.size(), 16, "spell languages")
	var cfg: Dictionary = Tuning.value("party.lab")
	_lab = Lab.new()
	_lab.cfg = cfg
	_lab.duel = DuelMatch.new()
	_lab.duel.court = Courtyard.new()
	_lab.duel.court.solid = SolidPieces.new()
	_target = Fighter.new()
	_target.torso = VoxelPart.new()
	_target.parts = [_target.torso]
	_target.blood = 100.0
	var picker := Picker.new()
	var caster := Caster.new()
	caster.symbols = Caster.mvp_symbols()
	caster.forms_allowed = Tuning.arr("duel.forms").duplicate()
	var ids := []
	for symbol: String in GlyphShapes.all_symbols():
		var id := GlyphBank.school_of(symbol)
		t.check(id != "" and id not in ids and SpellContact.data().schools.has(id), "physical school " + symbol)
		ids.append(id)
	t.eq(ids.size(), 28, "drawable schools")
	var rows := {}
	for a: String in ids:
		for b: String in ids:
			rows[a + ">" + b] = _pair(a, b, picker, caster, languages, cfg)
	_target.torso.free()
	_target.free()
	_lab.duel.court.solid.free()
	_lab.duel.court.free()
	_lab.duel.free()
	_lab.free()
	caster.free()
	picker.free()
	t.eq(rows.size(), 784, "all ordered pairs including doubles")
	var standard := 0
	var lab := 0
	var symmetric := 0
	var names := {}
	for row: Dictionary in rows.values():
		_compare(row, rows[row.payload + ">" + row.subject])
		standard += int(row.duel_forms != "")
		lab += int(row.lab_route == "lab")
		symmetric += int(row.get("same_lab_probe_reverse", 0))
		names[row.name_en] = true
	print("   ", rows.size(), " pairs, ", standard, " standard, ", lab, " lab-dispatched, ",
		symmetric, " lab rows with equal reverse contact probe, ", names.size(), " English names")
	if OS.get_cmdline_user_args().has("--pair-report"):
		_write(rows)
