extends "res://tests/duel_a_kit.gd"
## Saved story, key input and full scene transitions. Round exits are
## explicit fixtures here. The match and counter suites exercise combat.
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const Board = preload("res://scripts/ordan/hub/exam_board.gd")
const Kit = preload("res://tests/duel_c_kit.gd")
const Hall = preload("res://scripts/ordan/maps/great_hall.gd")


func _begin() -> Dictionary:
	var kept := {}
	for name_: String in Course.BOOK+[Course.KEY,Board.STAMP,"settings","hub_place","ordan_bestiary"]:
		kept[name_]=Save.get_value(name_,{} if name_ in ["settings","ordan_bestiary"] else "")
	Save.set_value("settings",{"arrive":"court"})
	Save.set_value(Board.STAMP,"")
	Save.set_value(Course.KEY,"")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],Course.pages(i))
	return kept


func _restore(s: AcademySession,kept: Dictionary) -> void:
	s.queue_free()
	Engine.time_scale=1.0
	Physique.forced=""
	await frames(4)
	for k in kept:
		Save.set_value(k,kept[k])


func _key(s: AcademySession,k: Key,shift:=false) -> void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=k
		ev.shift_pressed=shift
		ev.pressed=down
		get_viewport().push_input(ev)
	await frames(5)
	for i in 450:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"exam transition timeout")


func _sweep(m: DuelMatch,loser: int) -> bool:
	m.opts.between_s=0.04
	for round_ in [1,2]:
		if not await Kit.fight(self,m):
			return false
		m.court.rules._out(m.wizard(loser),"hands")
		if round_==1 and not await Kit.wait_round(self,m,2):
			return false
	return await Kit.wait_phase(self,m,"match_over",280)


func test_from_lecture_to_retry_seal_and_hard_rematch() -> void:
	var kept:=_begin()
	Save.set_value(Course.BOOK[7],3)
	var s:=AcademySession.start(self,true)
	await frames(6)
	s.exam_board()
	t.check(s.overlay==null and not Board.unlocked(),"no early rematch")
	await _key(s,KEY_F5)
	if t.check(s.scene is Course and s.scene.beat==33,"last chapter page"):
		s.scene.trial._finish(true)
		await _key(s,KEY_ENTER)
	if t.check(s.scene is DuelMatch and s.scene.rector and s.scene.court is Hall,"enter an actual exam"):
		t.check(Board.complete() and not Board.graduated(),"lecture alone gives no seal")
		t.check(await _sweep(s.scene,0),"two losses reach the verdict")
	if t.check(s.overlay is Board and not Board.graduated(),"offer retry after losing"):
		await _key(s,KEY_ESCAPE)
		t.check(s.state=="hub","leave results")
		await _key(s,KEY_F5)
		if t.check(s.scene is DuelMatch and s.scene.rector,"resume at Rector, no replay of the Lecturer"):
			t.check(await _sweep(s.scene,1),"two wins reach graduation")
			t.check(Board.graduated() and s.overlay is Board and s.overlay.won,"seal is saved immediately")
	if s.overlay is Board:
		await _key(s,KEY_ESCAPE)
		await _key(s,KEY_B)
		if t.check(s.ui.book!=null,"the last page is in the spellbook"):
			s.ui.book.call("_seal_page")
			await frames(2)
			t.check(s.ui.book.get("_show_seal") and s.ui.book.get("edit")==null,"read-only final page")
			await _key(s,KEY_B)
		await _key(s,KEY_F4)
		await _key(s,KEY_R)
		t.check(s.overlay is Board and not s.overlay.result,"journal reopens the challenge")
		await _key(s,KEY_3)
		if t.check(s.scene is DuelMatch and s.scene.opts.rector_tier=="hard","rematch after graduation"):
			await s.back_to_academy()
			t.check(s.state=="hub" and Board.graduated(),"quitting rematch cannot erase the seal")
	await _restore(s,kept)


func test_direct_visit_cannot_award_missing_chapters() -> void:
	var kept:=_begin()
	Save.set_value(Course.BOOK[0],0)
	var s:=AcademySession.start(self,true)
	await frames(6)
	var spot:=s.scene.get_node_or_null("Spot_Academy_Rector") as HubSpot
	if t.check(spot!=null and spot.action.is_valid(),"board in the Great Hall"):
		spot.action.call()
		await _key(s,KEY_3)
		t.check(s.overlay is Board and s.state=="hub","hard rematch locked")
		await _key(s,KEY_ENTER)
		if t.check(s.scene is DuelMatch,"practice the exam"):
			t.check(await _sweep(s.scene,1),"practice win")
			t.check(not Board.graduated() and Save.get_value(Board.STAMP,"")=="" and Course.resume_chapter()==0,"no skipped pages")
	await _restore(s,kept)
