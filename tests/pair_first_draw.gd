extends "res://tests/pair_wave_kit.gd"
## --probe pair_first_draw [comma-separated BOOK ids] [1..3]
## Independent, fresh first attempts. Includes misses. No shortlist scan,
## redraw, force-cast or changes to the caster. The Beam uses the same
## flick as Bolt with a hold at the end. This measures release, not damage.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = Array(args[2].split(",")) if args.size() > 2 else BOOK.keys()
	var n := int(args[3]) if args.size() > 3 else 1
	if n < 1 or n > 3 or ids.is_empty() or not ids.all(func(id): return BOOK.has(id)):
		printerr("pair_first_draw expects BOOK ids, then 1 to 3 samples")
		get_tree().quit(2)
		return
	# Optional diagnostic selector for replaying a specific first attempt.
	# Selection happens before drawing. The pen and recognition stay unmodified.
	var focus := OS.get_environment("ORDAN_FIRST_CASES").split(",",false)
	var good := 0
	var total := 0
	for id: String in ids:
		for form: String in Pairs.forms_of(BOOK[id]):
			for i in n:
				if not focus.is_empty() and ("%s/%s/%d" % [id,form,12+i*12]) not in focus:
					continue
				var result := await _attempt(id, form, i)
				print("TRIAL ", JSON.stringify(result))
				good += int(result.launched)
				total += 1
	print("FIRST_DRAW ", good, " of ", total)
	get_tree().quit(0 if total > 0 and good == total and (focus.is_empty() or focus.size()==total) else 1)


func _attempt(id: String, form: String, sample: int) -> Dictionary:
	var syms: Array = BOOK[id]
	var m: DuelMatch = await lab_match(syms) if form in ["raise", "imbue"] and not (id=="hearth_hound" and form=="raise") else await duel({"book":syms}) if id=="hearth_hound" and form=="raise" else await _pair_match(id)
	await lane(m, 6.0)
	var seed_id := 12 + sample * 12
	var noise := 0.16 + sample * 0.12
	var size := 0.21 + sample * 0.02
	var pen := StrokeSynth.new(seed_id)
	if form in ["bolt", "beam"]:
		pen = Guide.GuidePen.new(seed_id)
		pen.direction = Picker.flick(syms[-1]).rotated(deg_to_rad([0.0, -4.0, 7.0][sample]))
	elif form == "imbue":
		pen = HookPen.new(seed_id)
		pen.body = m.inputs[0].cam.unproject_position(m.wizard(0).f.torso.global_position)
		size = 0.2
	var path := pen.draw({"symbols": syms, "ending": form, "size": size, "noise": noise,
		"speed": 1.12 + sample * 0.12, "comma_s": 0.55, "events": true, "hz": HZ,
		"screen": get_viewport().get_visible_rect().size})
	var ci := m.court.caster
	var old: CastEvent = m.casters[0].last_event
	var trace := OS.get_environment("ORDAN_FIRST_TRACE") == "1"
	if trace:
		m.casters[0].recognizer.debug = true
	await draw(m.court, path, ci.wand_hand())
	if trace:
		print("DRAW_DEBUG ",id," ",form," ",seed_id," ",JSON.stringify(m.casters[0].recognizer.last_debug))
		m.casters[0].recognizer.debug = false
	if ci.charged():
		await Kit.steps(self, 6)
		if form == "beam":
			ci.press(ci.wand_hand())
			await frames(2)
		else:
			await tap(m.court, ci.wand_hand())
	var ev: CastEvent = m.casters[0].last_event
	var got := ""
	var paid := false
	var exact := false
	if ev != null and ev != old and ev.spec != null:
		got = ev.spec.subject + "+" + ev.spec.payload + "/" + ev.spec.form
		paid = ev.mana_before > ev.mana_after or ev.blood_debt > 0.0
		exact = ev.stroke != null and ev.spec.subject == GlyphBank.school_of(syms[0]) and ev.spec.payload == GlyphBank.school_of(syms[1]) and ev.spec.form == form
	var u := pairs_of(m)
	var launched: bool = exact and paid and is_instance_valid(u) and is_instance_valid(u.last) and u.last.ev == ev
	if form == "beam":
		ci.unpress(ci.wand_hand())
	await Kit.close(self, m)
	return {"id": id, "form": form, "seed": seed_id, "noise": noise, "got": got,
		"paid": paid, "exact": exact, "launched": launched}
