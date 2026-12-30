extends "res://tests/hint_hand.gd"
## A hint is a promise (docs/tech/boss_fights.md). Whole fights are walked by the hint alone: whatever BossClue.next says is done
## to the letter, from where he stands or from the place it leads him to, with the spell its glyph shows and with every other
## it allows, drawn small and drawn at middle size, through the real recogniser and the real flight. Each time something of what
## he has achieved must change, and the strip, the ring and the thread must say the new thing at once.


func test_tree_small() -> void:
	var seen := await walk("pot_heart","small")
	for id: String in ["root","crown","heart"]:
		t.check(id in seen or id+"_behind" in seen,"it came to: "+id)


func test_tree_medium() -> void:
	await walk("pot_heart","medium")


func test_tree_with_other_schools() -> void:
	await walk("pot_heart","small",true)


## What cannot be struck now answers, and the light runs to what can.
func test_tree_wrong_blow_answers() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	_calm(d)
	for part: String in ["glass_pot","trunk","mask"]:
		await _steps(0.7)
		_calm(d)
		var was: Array = d.Clue.next(d).done.duplicate(true)
		var n: int = d.clue.refusals
		_n += 1
		d.impact(a,"earth","bolt",1.0,a.part_target(part),Vector3.RIGHT,"",part,_n)
		t.eq(d.clue.refusals,n+1,"a blow on its %s is answered" % part)
		t.check(d.Clue.next(d).done == was,"and has not counted")
		t.check(d.clue.thread.to.distance_to(d.Clue.next(d).at) < 0.6,"the light runs to what comes first")
	await _close(d)


## It glows where it can be struck and nowhere else, and dead roots never again.
func test_tree_glows_only_where_it_can_be_struck() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	var m := a.memory
	var Acts := d.Boss.Green.Acts
	for want: Array in [["roots",0],["glass_pot",1],["heart",2]]:
		_calm(d)
		await _steps(0.1)
		t.eq(m.lit,want[0],"stage %d" % want[1])
		t.eq(d.Clue.next(d).id.trim_suffix("_behind"),{"roots":"root","glass_pot":"jar","heart":"heart"}[want[0]],"and the hint is the same")
		await obey(d,d.Clue.next(d),d.Clue.next(d).school,0.27,1)
	t.eq(m.heart_hits,1,"one round of it")
	t.check(not Acts.root_next(a) in m.spent,"a dead root is never the next one")
	# It ran out: the hint goes back at once, and says so.
	await obey(d,d.Clue.next(d),"telekinesis",0.27,1)
	if m.stage == 0:
		await obey(d,d.Clue.next(d),"telekinesis",0.27,1)
	t.eq(m.stage,1,"it thirsts again")
	a.age = m.thirst_until+0.01
	await _steps(STEP_S)
	t.eq(d.clue.step.id,"root","the time is over and the light is on a root")
	await _close(d)


func test_thread_comes_by_itself_and_grows() -> void:
	var d := await _open("pot_heart")
	_calm(d)
	var n: int = d.clue.threads
	d.clue.stuck = float(d.Clue.cfg("stuck").first_s)-0.05
	await _steps(0.2)
	t.eq(d.clue.threads,n+1,"twenty seconds without progress")
	var k: float = d.clue.thread.k
	d.clue.stuck += float(d.Clue.cfg("stuck").again_s)
	await _steps(0.2)
	t.check(d.clue.threads == n+2 and d.clue.thread.k > k,"and stronger the next time")
	await _close(d)
