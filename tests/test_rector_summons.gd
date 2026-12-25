extends "res://tests/duel_a_kit.gd"
const Summons = preload("res://scripts/duel/rector_summons.gd")
const Kit = preload("res://tests/duel_c_kit.gd")


## Keep the recognizer, real payment, charge and release signals. Select a
## clean synthetic hand, then feed its actual samples through CasterInput.
func _claws(cs: Caster) -> bool:
	var pen := cs.input
	pen.frame_clock = true
	cs.symbols = GlyphShapes.all_symbols()
	var trace: Stroke
	for attempt in 24:
		var candidate := StrokeSynth.new(5823+attempt).draw({"symbol":"horns","ending":"bolt",
			"noise":0.0,"size":0.25,"speed":1.2,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
		var read := cs.recognizer.recognize(candidate,cs.read_opts())
		if read.glyphs.size()==1 and read.glyphs[0].symbol=="horns" and read.ending=="bolt" and read.quality==RecognitionResult.Quality.CLEAN:
			trace = candidate
			break
	if trace==null:
		return false
	var index := 1
	pen.begin(pen.wand_hand())
	for i in 360:
		await get_tree().physics_frame
		while pen.drawing and index<trace.size() and pen.stroke_time()>=trace.times[index]:
			pen.pen_to(trace.crosshair+trace.points[index]-trace.points[0])
			index += 1
		if not pen.drawing or pen.stroke_time()>=trace.released_at:
			break
	pen.release()
	return cs.fire()


func test_offline_summons_both_seats() -> void:
	var m := DuelMatch.start(self,{"headless":true,"seed":82,"mode":"bot","foe":"bot","arena":"library",
		"rector":true,"rector_tier":"trials","probe":true})
	m.bot.set_physics_process(false)
	t.check(Summons.attach(m.court,m.casters)==null,"no summons in round one")
	m.round_i = 3
	m.opts.rector = false
	t.check(Summons.attach(m.court,m.casters)==null,"no summons in ordinary duel")
	m.opts.rector = true
	var flock := Summons.attach(m.court,m.casters) as Summons
	var started := await Kit.fight(self,m)
	if not t.check(flock!=null and started,"third exam starts"):
		await Kit.close(self,m)
		return
	for slot in 2:
		if not t.check(await _claws(m.casters[slot]),"real Beast Bolt for seat %d"%slot):
			await Kit.close(self,m)
			return
		t.eq(flock.active.size(),3,"three moths from one release")
		for a in flock.active:
			t.eq(a.cid,"glyph_moth","swarm")
			t.eq(a.memory.target_slot,1-slot,"only enemy lines")
			t.eq(a.memory.summoner,slot,"caster owns summon")
		await Kit.steps(self,10)
		t.check(await _claws(m.casters[slot]),"second real Beast Bolt")
		if t.check(flock.active.size()==4,"two releases below the cap"):
			t.eq(flock.active[-1].cid,"foldling_crane","one paper crane")
		for a in flock.active:
			a.memory.end_at = m.clock
		await Kit.steps(self,3)
		t.check(flock.active.is_empty(),"expired summons leave this seat and its opponent clear")
	await Kit.close(self,m)
