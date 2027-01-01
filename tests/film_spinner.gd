extends "res://tests/film_furniture.gd"
## Spinner (Animation + Air) from a bystander's place, in a hall as it stands. Not a suite.
##   -- --probe film_spinner film      the takes (ORDAN_FILM_ONLY=slap,back)
##   -- --probe film_spinner sketch    moments of one cast, for the drawing
## The cast is drawn by the practised hand of the suites' kit and fired by it; the foe's answer is a solid Bolt.
const PairKit := preload("res://tests/pair_kit.gd")
const Whole := preload("res://scripts/duel/pairs/whole_mover.gd")
const Coin := preload("res://scripts/duel/pairs/coin_spin.gd")
const Pairs := preload("res://scripts/duel/pairs/unique_pairs.gd")


class Pen extends "res://tests/pair_kit.gd":
	func check(ok: bool, what: String) -> bool:
		print("FILM ", "ok " if ok else "BAD ", what)
		return ok
	func frames(n: int) -> void:
		for i in n:
			await get_tree().physics_frame
	func draw(c: Courtyard, st: Stroke, h := R) -> void:
		var ci := c.caster
		ci.press(h)
		var end_t := maxf(st.released_at, st.times[st.size() - 1])
		var i := 1
		var fr := 0
		while fr / 120.0 < end_t or i < st.size():
			fr += 1
			while i < st.size() and st.times[i] <= fr / 120.0:
				ci.look(st.points[i] - st.points[i - 1])
				i += 1
			await get_tree().physics_frame
		ci.unpress(h)
		await get_tree().physics_frame


## name, arena, him who casts, the foe, the lens, what it looks at, field of view, right or left, seconds from the release, the foe
## strikes the coin back
const TAKES := [
	["slap", "lake", [-5.6, -1.2], [1.2, -1.2], [-1.0, 1.5, 6.3], [-1.2, 1.0, -1.2], 55.0, 1, 5.4, false],
	["back", "lake", [-5.6, -1.2], [2.4, 0.9], [-1.0, 1.5, 6.3], [-1.2, 1.0, -1.2], 55.0, 1, 5.4, true],
]
var pen: Pen


func _film() -> void:
	pen = Pen.new()
	pen.t = pen
	add_child(pen)
	Tuning.entry("party.first_s").value = 80.0
	var rows: Array = JSON.parse_string(OS.get_environment("ORDAN_FILM_SPIN")) if OS.has_environment("ORDAN_FILM_SPIN") else TAKES
	for row: Array in rows:
		if only == "" or row[0] in only.split(","):
			await _take(row)
	get_tree().quit()


func _hall(arena: String) -> DuelMatch:
	get_viewport().disable_3d = true
	var book: Array = Pairs.in_book(["T", "spiral"]) if false else ["T", "spiral"]
	var m := await pen.lab_match(book, {"arena": arena, "headless": false, "probe": true})
	for overlay: CanvasLayer in m.find_children("*", "CanvasLayer", true, false):
		overlay.visible = false
	if m.court.has_node("PartyRules"):
		m.court.get_node("PartyRules").set_physics_process(false)
	if not is_instance_valid(lens):
		lens = Camera3D.new()
		lens.near = 0.04
		lens.far = 60.0
		add_child(lens)
	lens.current = true
	return m


func _take(row: Array) -> void:
	var m := await _hall(row[1])
	var me := Vector3(row[2][0], 0, row[2][1])
	var him := Vector3(row[3][0], 0, row[3][1])
	m.wizard(0).f.teleport(me, true)
	m.wizard(1).f.teleport(him, true)
	await Kit.steps(self, 60)
	var at := Vector3(row[4][0], row[4][1], row[4][2])
	var to := Vector3(row[5][0], row[5][1], row[5][2])
	_shot(at, to, row[6])
	var go := [false]
	var moments := {}
	var args := OS.get_cmdline_user_args()
	# The film begins with the last of the drawing, so that the table is known before it stirs.
	m.court.caster.charged_changed.connect(func() -> void: pass) if m.court.caster.has_signal(&"charged_changed") else null
	var c: Node = null
	pen.aim_at(m, m.wizard(1).f.torso.global_position)
	await pen.draw_until(m.court, m.casters[0], ["T", "spiral"], "bolt", func(first: int) -> Stroke: return pen.pair_stroke(m, ["T", "spiral"], "bolt", 0.23, first))
	_roll(true)
	for i in 50:
		pen.aim_at(m, m.wizard(1).f.torso.global_position)
		await Kit.steps(self, 1)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await pen.tap(m.court, m.court.caster.wand_hand())
	await Kit.steps(self, 1)
	c = pen.pairs_of(m).last
	if c == null or c.coins.is_empty():
		print("FILM BAD no cast")
		_roll(false)
		await Kit.close(self, m)
		return
	var coin: Coin = c.coins[0]
	coin.w = -float(row[7]) * absf(coin.w)
	c.side = float(row[7])
	var notes: Dictionary = c.told
	var struck_back := false
	for i in int(float(row[8]) * 120.0):
		await Kit.steps(self, 1)
		for what: String in notes:
			if not moments.has(what):
				moments[what] = snappedf(i / 120.0, 0.01)
		if row[9] and not struck_back and notes.has("coin") and i / 120.0 > float(moments.coin) + 0.7:
			struck_back = true
			var foe := m.wizard(1)
			SpellPhysics.bolt({"school": "earth", "caster": foe.f, "from": foe.tip(), "to": coin.at + Vector3.UP * 0.5, "size": 1, "charge": 1.4, "cast": 660000})
	_roll(false)
	print("FILM take ", row[0], " ", moments, " ", Whole.of(m.court).log, " foe ", m.wizard(1).f.torso.global_position.snappedf(0.1))
	await Kit.close(self, m)
