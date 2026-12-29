extends "res://tests/pair_wave_kit.gd"
## --probe ap_hooks [comma-separated BOOK ids] [--original]. One fresh match per row.
const AP := preload("res://tests/test_pairs_wave3ap.gd").BATCH_AP


class OriginalPen extends HookPen:
	func _orient(_path: PackedVector2Array, _pen: Vector2, _target: Vector2) -> void:
		pass


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	args.erase("--original")
	var ids: Array = Array(args[2].split(",")) if args.size() > 2 else AP
	if args.size() > 3 or ids.is_empty() or not ids.all(func(id): return BOOK.has(id)) or Engine.physics_ticks_per_second != HZ:
		get_tree().quit(2)
		return
	var misses := 0
	for sample in range(-2, 3):
		var good := 0
		var previews := 0
		var charges := 0
		var negatives := 0
		for id: String in ids:
			var row := await _attempt(id, sample)
			print("HOOK ", JSON.stringify(row))
			previews += int(row.preview)
			charges += int(row.charged)
			negatives += int(row.backwards_rejected)
			good += int(row.launched)
		print("HOOKS sample=", sample, " preview=", previews, " charged=", charges, " backwards_rejected=", negatives, " launched=", good, "/", ids.size())
		misses += (ids.size() - good) + (ids.size() - negatives)
	get_tree().quit(1 if misses else 0)


func _exact(ev: CastEvent, syms: Array) -> bool:
	return ev != null and ev.stroke != null and ev.spec != null and ev.spec.form == "imbue" \
		and ev.spec.subject == GlyphBank.school_of(syms[0]) and ev.spec.payload == GlyphBank.school_of(syms[1])


func _attempt(id: String, sample: int) -> Dictionary:
	var syms: Array = BOOK[id]
	var small := sample < 0
	var gap := 5.0 if sample == -2 else (1.61 if small else 6.0)
	var m := await lab_match(syms)
	await lane(m, gap, 5.0 if sample == -1 else 2.6)
	var at := m.wizard(1).f.torso.global_position
	var c: Caster = m.casters[0]
	var ci := m.court.caster
	if small:
		c.pool.mana = Tuning.f("mana.max")
		aim_at(m, at)
	var hand_seed := 13 if small else 12 + sample * 12
	var pen := OriginalPen.new(hand_seed) if OS.get_cmdline_user_args().has("--original") else HookPen.new(hand_seed)
	pen.body = m.inputs[0].cam.unproject_position(m.wizard(0).f.torso.global_position)
	var st := pen.draw({"symbols": syms, "ending": "imbue", "size": 0.16 if small else 0.2,
		"noise": 0.0 if small else 0.16 + sample * 0.12, "speed": 1.2 if small else 1.12 + sample * 0.12,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size})
	# Only pair_stroke translates the sheet. draw() consumes relative motion.
	if small:
		var shift := st.crosshair - st.points[0]
		for i in st.size():
			st.points[i] += shift
	var read := c.recognizer.recognize(st, c.read_opts())
	var seen := read.glyphs.map(func(g): return g.symbol)
	var tip: Vector2 = pen.last_info.hook_tip
	var aim := rad_to_deg(absf((st.points[-1] - st.points[0] - tip).angle_to(pen.body - st.crosshair - tip)))
	var first := c.events.size()
	var old := c.last_event
	await draw(m.court, st, ci.wand_hand())
	var held: CastEvent = c.charge.ev if c.charge != null else null
	var charged := ci.charged()
	var released := held if charged else c.last_event
	if charged:
		await Kit.steps(self, 6)
		if small:
			aim_at(m, at)
		await tap(m.court, ci.wand_hand())
	if small:
		await Kit.steps(self, 1)
	var ev := c.last_event
	var u := pairs_of(m)
	var paid := ev != null and ev != old and (ev.mana_before > ev.mana_after or ev.blood_debt > 0.0)
	var launched: bool = paid and c.events.size() == first + 1 and ev == released and c.charge == null and _exact(ev, syms) and is_instance_valid(u) \
		and is_instance_valid(u.last) and u.last.ev == ev
	# Replay only after the live result. Move the body to the opposite
	# side of the planned turn without changing any wire samples.
	var rejected := false
	if ev != null and ev != old and ev.stroke != null:
		var wire := Stroke.from_net(ev.stroke.to_net(), st.screen_size.y)
		wire.caster_screen = 2.0 * (wire.crosshair + tip) - wire.caster_screen
		rejected = c.recognizer.recognize(wire, c.read_opts()).ending != "imbue"
	var row := {"backwards_rejected": rejected, "aim": snappedf(aim, 0.1), "id": id, "gap": gap, "seed": hand_seed, "sheet": [seen, read.ending],
		"preview": read.ending == "imbue" and seen == syms, "charged": charged, "paid": paid, "launched": launched,
		"live": [ev.spec.subject, ev.spec.payload, ev.spec.form] if ev != null and ev != old and ev.spec != null else []}
	await Kit.close(self, m)
	return row
