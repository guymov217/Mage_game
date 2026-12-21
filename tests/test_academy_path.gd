extends Node
const Parts := preload("res://scripts/duel/wand_parts.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var t


func _key(key: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode=key
		ev.pressed=down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _settle(s: AcademySession) -> void:
	for i in 420:
		if not s._busy:
			return
		await get_tree().process_frame
	t.check(false,"transition did not finish")


func test_wand_workshop_keyboard_accept_and_cancel() -> void:
	var old: Variant = Save.get_value(Parts.KEY,0)
	Save.set_value(Parts.KEY,0)
	var s := AcademySession.start(self,true)
	await _key(KEY_I)
	t.check(get_tree().paused and s.overlay!=null, "workshop owns input")
	await _key(KEY_RIGHT)
	await _key(KEY_ESCAPE)
	t.check(not get_tree().paused and s.overlay==null and Parts.saved(Save)==0, "cancel discards unfinished design")
	await _key(KEY_I)
	await _key(KEY_RIGHT)
	await _key(KEY_DOWN)
	await _key(KEY_LEFT)
	await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	t.eq(Parts.saved(Save),29,"shaft, core and gem save together")
	t.check(not get_tree().paused and s.overlay==null,"back at the academy")
	Save.set_value(Parts.KEY,old)
	s.queue_free()
	await get_tree().process_frame


func test_wand_bounds_and_ranked_neutrality() -> void:
	for raw in [-1,64,1.0,{},[3],null,"1",true]:
		t.eq(Parts.clean(raw),0,"reject malformed wire part code")
	var r := RecognitionResult.new()
	var glyph := RecognitionResult.Glyph.new()
	glyph.symbol=Grammar.school("fire").symbol
	glyph.school="fire"
	glyph.confidence=0.94
	r.glyphs.append(glyph)
	r.ending="bolt"
	r.size_class=1
	r.speed_class=RecognitionResult.Speed.MEDIUM
	r.quality=RecognitionResult.Quality.CLEAN
	r.accuracy=0.88
	var ctx := CastContext.new()
	ctx.mana=100.0
	ctx.focus=100.0
	var plain := Grammar.compose(r,ctx)
	t.check(plain.speed_mps>0.0 and plain.mana_cost>0.0, "clean starting bolt")
	for code in 64:
		for school in ["fire","earth","water","air","ice","blades","telekinesis"]:
			var stats := Parts.traits(code,school,true)
			t.check(stats.x<=1.12001 and stats.y<=1.22001 and stats.z>=0.9099,"bounded build")
		ctx.wand_code=code
		ctx.ranked=true
		var ranked := Grammar.compose(r,ctx)
		t.check(ranked.mana_cost==plain.mana_cost and ranked.speed_mps==plain.speed_mps and ranked.power==plain.power,"ranked neutral")
	ctx.ranked=false
	ctx.wand_code=1+2*4+16
	var special := Grammar.compose(r,ctx)
	t.check(special.mana_cost<plain.mana_cost and special.speed_mps>plain.speed_mps and special.power<plain.power,"faster but weaker custom bolt with affinity")
	t.check(is_equal_approx(special.mass_kg*special.speed_mps,Grammar.extras(special).momentum),"impulse matches composed bolt")
	ctx.mana=1
	t.check(is_equal_approx(Grammar.compose(r,ctx).blood_debt,special.mana_cost-1.0),"same custom price for debt")


func test_course_checkpoints_and_return() -> void:
	var old: Variant=Save.get_value(Course.KEY,"")
	Save.set_value(Course.KEY,"")
	var s := AcademySession.start(self,true)
	var stages := Course.route()
	t.check(stages.size()==20 and stages[2]=="ink_and_paper","mixed lesson follows foldling")
	await _key(KEY_F3)
	await _settle(s)
	if not t.check(s.scene is Course,"F3 opens the course"):
		s.queue_free()
		return
	var c: Course=s.scene
	t.check(c.trial.active.size()==6 and c.index==0,"first encounter")
	c.trial._finish(false)
	t.eq(Course.checkpoint(),0,"loss does not award progress")
	await _key(KEY_ENTER)
	for i in 6:
		await get_tree().process_frame
	t.check(not c.trial.finished and c.trial.active.size()==6,"retry starts clean")
	c.trial._finish(true)
	t.eq(Course.checkpoint(),1,"victory saves next encounter")
	await _key(KEY_ESCAPE)
	await _settle(s)
	t.check(s.scene is AcademyHub and s.in_hub,"escape returns to academy")
	await _key(KEY_F3)
	await _settle(s)
	t.check(s.scene.index==1 and s.scene.trial.room==1,"return resumes paper lesson")
	Save.set_value(Course.KEY,old)
	s.queue_free()
	await get_tree().process_frame
	Physique.forced=""


func test_all_twenty_stages_advance_once_and_return_after_the_last_boss() -> void:
	# Exercise room cleanup and checkpoint sequencing independently of difficulty.
	# Combat progress here is deliberately injected at the victory boundary.
	var old: Variant = Save.get_value(Course.KEY,"")
	Save.set_value(Course.KEY,"")
	var c := Course.new()
	add_child(c)
	var done := []
	c.returned.connect(func() -> void: done.append(true))
	c.start(true)
	var rows := CreatureDirector.encounters()
	var chapters := {}
	for i in 20:
		if not t.check(is_instance_valid(c.trial) and not c.trial.finished and not c.trial.active.is_empty(),"room %d playable" % i):
			break
		t.eq(c.index,i,"correct step")
		var chapter: int = int(rows[c.trial.room].stats.chapter.value)
		chapters[chapter]=true
		t.eq(c.trial.mixed,i==2,"ink joins paper only in third test")
		c.trial._finish(true)
		t.eq(Course.checkpoint(),i+1,"checkpoint before leaving room")
		c.press(KEY_ENTER)
		c.press(KEY_ENTER)
		for j in 9:
			await get_tree().process_frame
	t.eq(chapters.size(),8,"visits all eight chapter groups")
	t.eq(done,[true],"the final encounter returns once")
	Save.set_value(Course.KEY,old)
	c.queue_free()
	await get_tree().process_frame
	Physique.forced=""
