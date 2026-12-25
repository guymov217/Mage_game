extends "res://tests/puzzle_kit.gd"
## docs/tech/campaign_puzzles.md, chapters 7 and 8: pulse, chimes, pipes, quill.


func test_the_mirror_shows_the_one_that_is_there() -> void:
	var d := await open("pulse")
	var m = d.mystery
	var fake: int = (m.real + 1) % 3
	await cast(d, "earth", m.STANDS[fake])
	t.check(m.ripple == fake and m.cracks == 0, "a spell goes straight through a false heart")
	var stand: int = m.real
	await cast(d, "fire", m.STANDS[stand])
	t.check(m.ring_t > 0.0 and m.cracks == 0 and m.real == stand, "real glass rings, but heat does not break it")
	await cast(d, "earth", m.STANDS[stand])
	t.check(m.cracks == 1 and m.real != stand, "a blow cracks it, and the hearts change places")
	await cast(d, "metal", m.STANDS[m.real])
	t.check(m.free and m.completed < 0.0, "the glass is gone and the heart lies loose")
	await cast(d, "air", m.STANDS[m.real])
	t.check(m.completed >= 0.0, "any push sends it home to the empty chest")
	await ends(d)
	await close(d)


func test_the_mirror_and_the_candles_agree() -> void:
	var d := await open("pulse")
	var m = d.mystery
	t.eq(m.row("candles").map(func(n) -> int: return int(n)), [1, 2, 3], "three stands, three counts")
	await frames(20)
	t.check(is_equal_approx(m._ghost.position.z, (1 - m.real) * 0.86), "the heart in the mirror stands behind the real one's candles, the order turned round")
	await close(d)


func test_the_song_from_its_end() -> void:
	var d := await open("chimes")
	var m = d.mystery
	await frames(500)
	t.check(m.rung_t[0] > 0.0 and m.rung_t[1] > 0.0 and m.rung_t[2] > 0.0, "the bells play by themselves")
	var first: int = m.wanted()
	await cast(d, "fire", m.BELLS[first])
	t.eq(m.played, 0, "a flame rings no bell")
	await cast(d, "earth", m.BELLS[int(m.song()[0])])
	t.check(m.wrong_t > 0.0 and m.played == 0, "played from its beginning, the hand springs back")
	for i in 4:
		await cast(d, ["earth", "telekinesis", "ice", "sound"][i], m.BELLS[m.wanted()], "bolt", "", 0.31, 60)
	t.check(m.completed >= 0.0, "from its end, with anything that strikes a bell, it comes undone")
	await ends(d)
	await close(d)


func test_time_takes_the_pendulum_back() -> void:
	var d := await open("chimes")
	await cast(d, "time", d.mystery.PENDULUM, "bolt", "", 0.31, 420)
	t.check(d.mystery.completed >= 0.0, "Time swings the pendulum back through the song")
	await close(d)


func test_every_pipe_agrees_with_its_bell() -> void:
	var d := await open("pipes")
	var m = d.mystery
	t.check(m.fits(2) and not m.fits(0) and not m.fits(1), "one pair is an example")
	await cast(d, "water", m.PIPES[2])
	t.check(m.level[2] == 2 and m.spill_t[2] > 0.0, "a full pipe runs over")
	await cast(d, "earth", m.PIPES[0])
	t.eq(m.level, [0, 1, 2], "a stone only knocks")
	await cast(d, "water", m.PIPES[0])
	t.check(m.level[0] == 1 and m.fits(0) and m.tuned_t[0] > 0.0, "one cast, one step, and its bell answers at once")
	await cast(d, "ice", m.PIPES[1])
	t.check(m.level[1] == 2 and m.completed < 0.0, "the wrong way is a step too, and can be undone")
	await cast(d, "fire", m.PIPES[1])
	await cast(d, "fire", m.PIPES[1])
	t.check(m.completed >= 0.0, "heat empties the last one and the organ plays")
	await ends(d)
	await close(d)


func test_ink_is_soot_and_water() -> void:
	var d := await open("quill")
	var m = d.mystery
	await cast(d, "water", m.BOWL)
	t.eq(m.state, m.SOAKED, "wet twigs")
	await cast(d, "fire", m.BOWL)
	t.eq(m.state, m.RAW, "will not burn: they only dry, and nothing is lost")
	await cast(d, "fire", m.BOWL)
	t.eq(m.state, m.SOOT, "dry ones burn to soot")
	await frames(560)
	t.check(m.completed < 0.0, "a line of dust does not hold")
	await cast(d, "air", m.BOWL)
	t.eq(m.state, m.RAW, "wind takes the soot, twigs are left")
	await cast(d, "fire", m.BOWL)
	await cast(d, "water", m.BOWL)
	t.eq(m.state, m.FULL, "soot and water are ink")
	await frames(720)
	t.check(m.completed >= 0.0, "and the quill writes by itself")
	await ends(d)
	await close(d)


func test_ink_in_one_cast_and_ink_of_another_kind() -> void:
	var d := await open("quill")
	var m = d.mystery
	await cast(d, "fire", m.BOWL, "bolt", "water")
	t.eq(m.state, m.FULL, "burnt and wetted in one cast")
	await close(d)
	d = await open("quill")
	m = d.mystery
	await cast(d, "blood", m.BOWL)
	t.eq(m.state, m.FULL, "blood is ink as it is")
	await close(d)
