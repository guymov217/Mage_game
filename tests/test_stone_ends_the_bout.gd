extends Node
## A statue can fight no more (user: "when all the players turn to stone, that also counts as the end of the fight, because they cannot fight"): a man turned all to stone (Fighter.petrified)
## is out of every bout at once, as one dead is, however whole he is: when no player of a party is left who can fight, the bout is lost (Match._unfit, Modes), where it used to wait
## the five seconds a man lying unable to stand waits, or not end at all (a team fight, the last standing of the limbs).

var t

func _match(mode: String, opts := {}) -> Match:
	var m := Match.new()
	add_child(m)
	var o := {"mode": mode, "headless": true, "seed": 3, "decrees": [], "hazards": []}
	o.merge(opts, true)
	m.setup(o)
	if m.modes != null:
		m.modes.wait_t = 0.0
	return m

func _party() -> Dictionary:
	return {"peers": [{"id": 7, "name": "Friend0", "loadout": {"main": "gladius", "off": ""}, "kit": {}}]}

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _stone(e: Dictionary) -> void:
	Stone.petrify(e.f, "torso", -1, null, true)

## Every mode that is over when its players are out of it, with every player a statue: over within a second and a half (it was five seconds, or never), and lost.
func test_the_bout_ends_when_every_player_is_stone() -> void:
	for mode in ["king", "hunt", "coop", "endless", "campaign"]:
		var m := _match(mode, _party())
		var result := []
		m.finished.connect(func(r): result.append(r))
		await _steps(30)
		t.check(m.humans().size() == 2 and not m.over, "%s: two players, the bout on" % mode)
		for e in m.humans():
			_stone(e)
		await _steps(180)
		t.check(m.over and not result.is_empty() and not result[0].won, "%s: both are stone and the bout is lost, over at once (over %s)" % [mode, str(m.over)])
		m.queue_free()
		await _steps(2)

## One player still on his feet: the bout goes on (a statue is a man lost to it, no more).
func test_a_bout_goes_on_while_a_player_is_not_stone() -> void:
	var m := _match("hunt", _party())
	await _steps(30)
	_stone(m.humans()[0])
	await _steps(240)
	t.check(not m.over, "one of two is stone: the other fights on")
	# The stone lets go of him: he is a man in the bout again, and counted so.
	Stone.release_all(m.humans()[0].f)
	await _steps(30)
	t.check(not m.humans()[0].f.petrified and not m.over, "freed, he is in it again")
	m.queue_free()

## A statue is not one of the men on their feet: the last standing of a fight of the limbs is a man, not a statue, and a statue holds no hill.
func test_a_statue_is_not_on_his_feet() -> void:
	var m := _match("lastLimb")
	await _steps(30)
	var all: int = m.modes._alive_fighters().size()
	_stone(m.me)
	t.eq(m.modes._alive_fighters().size(), all - 1, "of %d on their feet, the statue is no one of them" % all)
	t.check(m._unfit(m.me, 0.01), "and he can fight no more (Match._unfit), at once")
	Stone.release_all(m.me.f)
	m._unfit(m.me, 0.01)
	t.check(float(m.me.get("unfit_t", 0.0)) == 0.0 and not m._unfit(m.me, 0.01), "freed, he is fit again, his count from nothing")
	m.queue_free()

## Where the fallen stand up again (a fight on a clock), a statue is counted fallen in his turn and stands up a man.
func test_a_statue_stands_up_a_man_where_the_fallen_stand_up_again() -> void:
	var m := _match("ffa", {"time_n": 3})
	await _steps(30)
	_stone(m.me)
	t.check(m.me.f.petrified and m.me.f.alive, "a statue, alive")
	await _steps(120 * 5 + 30)
	t.check(not m.me.f.alive, "five seconds out of it and he is fallen (%s)" % str(m.me.f.alive))
	await _steps(120 * 8)
	t.check(m.me.f.alive and not m.me.f.petrified, "and in his turn he stands up again, a man")
	m.queue_free()
