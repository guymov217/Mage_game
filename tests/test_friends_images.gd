extends Node
## Illusion in a friends' room: images of the one who cast it, of any seat. They fool a bot's eyes and never its aim at an
## open pen; whatever flies through one ends it; Light ends them all, whoever cast it; a partner is not fooled.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
const World := preload("res://scripts/duel/duel_world.gd")
var t


func _cast(m: DuelMatch, seat: int, at: int, ids := ["illusion", "illusion"]) -> void:
	var ev := await Room.cast(self, m, seat, ids, "bolt", m.wizard(at).f.torso.global_position)
	t.check(ev != null and ev.spec.subject == ids[0], "seat %d draws %s" % [seat, ids])
	for i in 90:
		await Kit.steps(self, 1)
		if Room.home(m).mirage != null and Room.home(m).mirage.left(seat) > 0.0:
			return


func _put(m: DuelMatch) -> void:
	Room.put(m, 1, Vector3(-3.0, 0, 0.0))
	Room.put(m, 2, Vector3(3.0, 0, 0.0))
	Room.put(m, 0, Vector3(0.0, 0, 5.5))
	Room.put(m, 3, Vector3(0.0, 0, -5.5))
	await Kit.steps(self, 60)


func test_images_of_the_third_seat() -> void:
	var m := await Room.room(self, {"seed":71})
	await _put(m)
	await _cast(m, 2, 1)
	var home := Room.home(m)
	if not t.check(home.mirage != null and home.mirage.rows.has(2), "images stand"):
		await Kit.close(self, m)
		return
	var im: Node = home.mirage
	await Kit.steps(self, 80)
	t.check(im.rows[2].spots.size() >= 2, "a double gives more than one (%d)" % im.rows[2].spots.size())
	var me := m.wizard(2).f.torso.global_position
	for i in im.rows[2].spots.size():
		t.check(absf(im.at(2, i).distance_to(me) - 1.7) < 0.2, "a step or two from him")
	# Bots: some viewer is fooled over many castings, the same for one casting, and an open pen fools nobody.
	var human := {"slot":2, "pos":me, "head":me + Vector3.UP * 0.6, "drawing":false, "orb":{}}
	var fooled := 0
	var born: float = im.rows[2].born
	for i in 40:
		im.rows[2].born = born - i * 0.13
		var seen: Dictionary = im.seen_as(1, human)
		t.eq(im.seen_as(1, human).pos, seen.pos, "he keeps to the one he took")
		fooled += int(seen.pos != human.pos)
		t.check((seen.head - seen.pos).is_equal_approx(human.head - human.pos), "the head goes with it")
	im.rows[2].born = born
	t.check(fooled > 12 and fooled < 40, "taken for him often, not always (%d of 40)" % fooled)
	var open := human.duplicate()
	open.drawing = true
	t.eq(im.seen_as(1, open), open, "ink in the air gives him away")
	# He walks: they walk.
	Room.put(m, 2, Vector3(4.2, 0, 1.0))
	await Kit.steps(self, 30)
	t.check(im.at(2, 0).distance_to(m.wizard(2).f.torso.global_position) < 2.0, "they go with him")
	# A shot goes through one and it is gone; the shot flies on.
	var n: int = im.rows[2].spots.size()
	var c: Vector3 = im.at(2, 0)
	var shot := m.court.solid.spawn({"pos":c - Vector3.BACK * 1.2, "vel":Vector3.BACK * 20.0, "form":"bolt", "school":"fire", "cast":880, "mass_kg":0.1, "g":0.0, "draw_fly":false})
	await Kit.steps(self, 12)
	t.eq(im.rows[2].spots.size() if im.rows.has(2) else 0, n - 1, "popped")
	t.check(shot.in_flight(), "and the shot flies on")
	# Light, from a seat that is neither.
	await _cast(m, 3, 2, ["light"])
	await Kit.steps(self, 60)
	t.check(not im.rows.has(2), "light takes the rest")
	await _cast(m, 2, 1)
	t.check(not im.rows.has(2), "and none again at once")
	await Kit.close(self, m)


func test_a_partner_is_not_fooled() -> void:
	var m := await Room.room(self, {"seed":72, "teams":true, "party":false, "arena":"lake"})
	await _put(m)
	var home := Room.home(m)
	home.vision("illusion", m.wizard(0).f, m.wizard(2).f.torso.global_position, true)
	if t.check(home.mirage != null and home.mirage.rows.has(0), "images"):
		var im: Node = home.mirage
		var human := {"slot":0, "pos":m.wizard(0).f.torso.global_position, "drawing":false, "orb":{}}
		var foes := 0
		var friends := 0
		var born: float = im.rows[0].born
		for i in 40:
			im.rows[0].born = born - i * 0.13
			friends += int(im.seen_as(1, human).pos != human.pos)
			foes += int(im.seen_as(2, human).pos != human.pos)
		t.eq(friends, 0, "never his partner")
		t.check(foes > 12, "his foe, often (%d of 40)" % foes)
	await Kit.close(self, m)


func test_a_guest_sees_the_same_places() -> void:
	var o := {"mode":"net", "foe":"dummy", "dedicated":true, "training":false, "bot_tier":0, "players":3, "seed":73}
	var h := await Room.room(self, o)
	var world := World.new()
	world.bind(h, true)
	var home := Room.home(h)
	home.vision("illusion", h.wizard(2).f, h.wizard(1).f.torso.global_position, true)
	if not t.check(home.mirage != null and home.mirage.rows.has(2), "images on the host"):
		await Kit.close(self, h)
		return
	var spots: Array = home.mirage.rows[2].spots.duplicate()
	var rows := []
	for i in 150:
		await Kit.steps(self, 1)
		rows.append_array(world.drain())
	var told := rows.filter(func(r): return r[0] == "images")
	t.check(told.size() == 1 and told[0][1] == 2 and told[0][2] == spots, "told once (%s)" % [told])
	var book := rows.filter(func(r): return r[0] == "book")
	t.eq(h.court.get_node("FriendsWire").dropped, 0, "every row is a good one")
	await Kit.close(self, h)
	o.merge({"full_magic":true, "party":true, "arena":"lake", "replica":true, "dedicated":false, "local_slot":1}, true)
	var g := Kit.start(self, o)
	await Kit.steps(self, 4)
	var picture := World.new()
	picture.bind(g, false)
	t.check(not told.is_empty() and picture.apply([told[0]]), "a guest takes it")
	var im: Node = g.court.get_node("FriendsWire").mirage
	t.check(im.rows.has(2) and im.rows[2].spots == spots, "the same places on the guest's side")
	t.check(picture.apply([["images", 2, [], 0.0]]) and im.rows.is_empty(), "and gone with his")
	t.check(not book.is_empty() and picture.apply([book[-1]]) and im.rows.has(2) and im.rows[2].spots == spots, "one who comes late sees them")
	t.check(not picture.apply([["images", 0, [Vector3(9, 0, 0)], 2.0]]) and not picture.apply([["images", 7, [], 2.0]]), "nonsense is refused")
	await Kit.close(self, g)
