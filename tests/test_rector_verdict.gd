extends "res://tests/duel_a_kit.gd"
## Exercise the actual Rector score, verdict, saved stamp and resume path.
## Only the chapter bookmarks and individual round endings are fixtures.
const Kit := preload("res://tests/duel_c_kit.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Board := preload("res://scripts/ordan/hub/exam_board.gd")


func _press(s: AcademySession, key: Key) -> void:
	for down: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = down
		get_viewport().push_input(ev)
	await frames(5)
	for i in 450:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"Rector transition timeout")


func _exam(m: DuelMatch, outcomes: Array) -> bool:
	if not t.check(m != null and m.rector and not m.networked and m.opts.rector_tier == "trials",
			"real local exam"):
		return false
	for i in outcomes.size():
		if not t.check(await Kit.wait_round(self,m,i+1,1200),"round started"):
			return false
		if not t.check(await Kit.fight(self,m),"both bowed"):
			return false
		if outcomes[i] == "draw":
			var timeout: Dictionary = m.court.rules.time_up()
			t.eq(timeout.cause,"draw","no voxel difference on an untouched round")
		else:
			m.court.rules._out(m.wizard(1),"hands")
	return t.check(await Kit.wait_phase(self,m,"match_over",360),"verdict delivered")


func _check_resume(s: AcademySession) -> void:
	await _press(s,KEY_F5)
	var first := s.scene as DuelMatch
	if not await _exam(first,["win","draw","draw"]):
		return
	t.eq(first.score,[1,0],"one real round on the scoreboard")
	t.eq(DuelMatch.match_result(first.score,3,2,3),0,"ordinary duel rules retain their one-point win")
	t.check(first.decided and first.winner == -1,"exam closed without a second win")
	t.check(s.overlay is Board and not s.overlay.won,"retry is offered after the inconclusive exam")
	t.check(Board.complete() and not Board.graduated() and Save.get_value(Board.STAMP,"") == "",
		"all chapters retained, no seal issued")
	await _press(s,KEY_ESCAPE)
	if not t.check(s.state == "hub" and not Board.graduated(),"return to the courtyard"):
		return
	await _press(s,KEY_F5)
	var next := s.scene as DuelMatch
	if not await _exam(next,["draw","win","win"]):
		return
	t.check(next.winner == 0 and next.score == [2,0] and next.round_i == 3,"two wins after a draw count")
	t.check(Board.graduated() and s.overlay is Board and s.overlay.won,"the successful retry earns a seal")


func test_rector_requires_two_round_wins_even_after_draws() -> void:
	if not t.check(Save._scratch,"scratch campaign only"):
		return
	var kept := {}
	for k: String in Course.BOOK + [Board.STAMP,"settings","hub_place"]:
		kept[k] = Save.get_value(k,{} if k == "settings" else "")
	Save.set_value("settings",{"arrive":"court"})
	Save.set_value(Board.STAMP,"")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],Course.pages(i))
	var s := AcademySession.start(self,true)
	await frames(6)
	await _check_resume(s)
	s.queue_free()
	await frames(4)
	Physique.forced = ""
	Engine.time_scale = 1.0
	for k in kept:
		Save.set_value(k,kept[k])
