extends Node
## The coach reads a live vault and the same status used to rinse a wand.
## The separate test_ink_rain suite exercises physical rain and real input.
const View := preload("res://scripts/creatures/trial_view.gd")
const Whale := preload("res://scripts/creatures/ink_whale_boss.gd")
var t


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_whale"),true,false,
			AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	for i in 5:
		await get_tree().physics_frame
	d.active[0].memory.plain = true   # (its body and its old order; the parts of the story fight: test_boss_acts.gd)
	return d


func _close(d: CreatureDirector, view: View) -> void:
	view.free()
	d.cancel()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func test_warning_follows_its_mark_without_replacing_the_course_objective() -> void:
	var d := await _open()
	var ui := View.new()
	ui.d = d
	var a := d.active[0]
	var m := a.memory
	t.check(ui._rain_hint(a).is_empty(),"no unsolicited cue")
	var plan := ui._guide()
	Whale._warn(a,"rain")
	var advice := ui._rain_hint(a)
	t.check(advice.get("school")=="air" and advice.get("line")==Loc.t("Ink rain! Ward or Air Burst."),
			"warning points at the spiral")
	t.eq(ui._guide(),plan,"boss lesson is unchanged")
	var initial := d.player()
	d.wizard.f.teleport(initial+Vector3.BACK*2.8)
	t.check(ui._rain_hint(a).is_empty(),"no warning outside the committed footprint")
	d.wizard.f.teleport(initial)
	d.guard_button = MOUSE_BUTTON_RIGHT
	t.check(ui._rain_hint(a).is_empty(),"guarding already")
	d.guard_button = 0
	d.broken_until = d.clock+0.5
	t.eq(ui._rain_hint(a).get("line"),Loc.t("Step aside!"),"never suggest a broken shield")
	d.broken_until = 0.0
	d.caster.charge = ChargedSpell.new()
	t.eq(ui._rain_hint(a).get("line"),Loc.t("Step aside!"),"do not replace a charged shot")
	d.caster.charge = null
	var letters := d.caster.symbols.duplicate()
	d.caster.symbols.erase(d.glyph("air"))
	t.check(not ui._rain_hint(a).has("school"),"unavailable school")
	d.caster.symbols = letters
	m.wind_delta = Vector3.RIGHT*3.0
	t.check(ui._rain_hint(a).is_empty(),"successful gust needs no second spell")
	m.wind_delta = Vector3.RIGHT
	t.eq(ui._rain_hint(a).get("line"),Loc.t("Step aside!"),"short gust against cover leaves the feet exposed")
	await _close(d,ui)


func test_water_cue_obeys_status_identity_and_master_warnings() -> void:
	for hard: bool in [false,true]:
		var d := await _open(hard)
		var ui := View.new()
		ui.d = d
		var a := d.active[0]
		Whale._warn(a,"rain")
		a.telegraph = 0.0
		Whale.fire(a)
		Whale._hazards(a,0.0)
		var advice := ui._rain_hint(a)
		t.check(advice.get("school")=="water" and advice.get("line")==Loc.t("Rinse the wand with Water."),
				"wash only after contact")
		if hard:
			d.challenge.pattern = "ink"
			d.challenge.phase = "tell"
			t.check(ui._rain_hint(a).is_empty(),"Master lane stays legible")
			d.challenge.phase = "rest"
		Whale.wash(a)
		Whale._hazards(a,0.0)
		t.check(ui._rain_hint(a).is_empty(),"no repeated rinse until the next stain")
		a.age = a.memory.rain_until+0.1
		Whale._warn(a,"rain")
		a.telegraph = 0.0
		Whale.fire(a)
		Whale._hazards(a,0.0)
		t.eq(ui._rain_hint(a).get("school"),"water","fresh rain")
		a.age = a.memory.rain_until+0.1
		t.eq(ui._rain_hint(a).get("school"),"water","a real stain survives the falling drops")
		d.disrupt("ink",2.0,0.14)
		t.check(ui._rain_hint(a).is_empty(),"do not promise Water will rinse the spout")
		await _close(d,ui)


func test_short_cues_fit_the_narrow_master_strip_in_every_language() -> void:
	var previous := Loc.code()
	# At 1370 px the upper Master strip is 360 px with 12 px padding per side.
	for locale: Array in Loc.LANGS:
		var code: String = locale[0]
		Loc.apply(code)
		var font := OrdanFonts.name_font(code)
		for key: String in ["Ink rain! Ward or Air Burst.","Rinse the wand with Water."]:
			var line := Loc.t(key)
			t.check(not line.is_empty() and (code=="en" or line!=key),"translated rain hint "+code)
			t.check(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=336.0,"fits at 14 px "+code)
	Loc.apply(previous)
