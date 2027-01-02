extends "res://tests/pair_duel_kit.gd"
## The spellbook in the empty hand (docs/tech/spellbook.md): real key and mouse events in a local duel, a friends' room of
## four over the packets, and a boss's room. What opens it, what shuts it, what it must never touch, and who sees what.
const Grimoire := preload("res://scripts/ordan/book/grimoire.gd")
const Pages := preload("res://scripts/ordan/book/glance_pages.gd")
const Volume := preload("res://scripts/ordan/book/held_volume.gd")
const Book := preload("res://scripts/ordan/book/off_hand_book.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const SAVED := ["grimoire", "grimoire_ribbons", "trial_read_v1", "academy_story_glyphs_v1"]
var _before := {}


func _learn() -> void:
	for key: String in SAVED:
		_before[key] = Save.get_value(key, null)
	Save.set_value(Grimoire.SAVE_KEY, [])
	Save.set_value(Grimoire.RIBBON_KEY, [])
	for p: Array in [["telekinesis", "", "bolt"], ["ice", "water", "beam"], ["earth", "fire", "wall"], ["fire", "", "bolt"]]:
		Grimoire.record({"subject": p[0], "payload": p[1], "form": p[2], "outcome": "known"})


func _forget() -> void:
	for key: String in SAVED:
		Save.set_value(key, _before[key] if _before[key] != null else ([] if key.begins_with("grimoire") else {}))


func _fight(o := {}) -> DuelMatch:
	_learn()
	var m := Kit.start(self, {"round_s": 60.0, "final_test_at_s": 50.0, "clear_lane": true, "probe": true}.merged(o, true))
	t.check(await Kit.fight(self, m), "both wizards bowed")
	await Kit.steps(self, 40)
	return m


func _end(m: DuelMatch) -> void:
	_forget()
	await Kit.close(self, m)


func _glance(m: DuelMatch) -> Node:
	return DuelMatch.Glance.of(m.court)


func wheel(way := 1) -> void:
	var b := MOUSE_BUTTON_WHEEL_DOWN if way > 0 else MOUSE_BUTTON_WHEEL_UP
	await button_ev(b, true)
	await button_ev(b, false)


func pad(b: int, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	Input.parse_input_event(ev)
	await frames(1)


func _inks(v: Node3D) -> Array:
	return v.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)


# ------------------------------------------------------------------------------------------------ his keys, a local duel

func test_hold_let_go_leaf_and_put_away() -> void:
	var m := await _fight()
	var ci := m.court.caster
	var b := Book.of(m.wizard(0))
	var g := _glance(m)
	var hand := m.wizard(0).f.hand_world("L")
	await key_ev(KEY_F, true)
	t.check(b.open and g.showing and g.cards.size() == 4, "F opens it on his four pages")
	t.check(b.volume.visible and b.volume.reading, "held up")
	await wheel()
	t.eq(g.page, 1, "the wheel leafs")
	await key_ev(KEY_F, false)
	t.check(b.open and not g.showing and g.page == 1 and not b.volume.reading, "let go, it stays beside him on that page")
	await Kit.steps(self, 50)
	var at := m.wizard(0).f.hand_world("L")
	t.check(at.y > hand.y + 0.12, "the empty arm holds it up (%.2f m higher)" % (at.y - hand.y))
	t.check(b.volume.global_position.distance_to(at) < 1.2, "and it is at that hand")
	await Kit.steps(self, 40)
	t.check(b.volume._fold == 0.0, "wide open once the arm is up (%.2f)" % b.volume._fold)
	await wheel(-1)
	await wheel(-1)
	t.eq(g.page, 3, "round the other way")
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	t.check(not b.open and b.last == "key", "pressed again, it is put away")
	await key_ev(KEY_F, true)
	t.check(b.open and g.page == 3, "and opens where he left it")
	await key_ev(KEY_ESCAPE, true)
	await key_ev(KEY_ESCAPE, false)
	t.check(not b.open, "Esc lets the mouse go: no book without it")
	await key_ev(KEY_F, false)
	# The pad's own.
	await pad(JOY_BUTTON_LEFT_SHOULDER, true)
	await pad(JOY_BUTTON_DPAD_RIGHT, true)
	t.check(b.open and g.page == 0, "the left shoulder, and the cross to the right")
	await pad(JOY_BUTTON_LEFT_SHOULDER, false)
	t.check(b.open and m.court.hud.get_children().all(func(n: Node) -> bool: return n != g) if is_instance_valid(m.court.hud) else b.open, "nothing of it on the screen")
	ci.book(false)
	# The wheel is his own again once it is shut.
	var page: int = g.page
	await wheel()
	t.eq(g.page, page, "the wheel does nothing to a shut book")
	await _end(m)


func test_a_left_hander_and_a_change_of_hands() -> void:
	var m := await _fight()
	var w := m.wizard(0)
	var b := Book.of(w)
	m.court.caster.swap_hand()
	await Kit.steps(self, 60)
	t.eq(w.wand_side(), "L", "the wand in his left")
	var low := w.f.hand_world("R").y
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	await Kit.steps(self, 90)
	t.check(b.open and w.f.hand_world("R").y > low + 0.12, "the right arm holds it up (%.2f m higher)" % (w.f.hand_world("R").y - low))
	t.check(b.volume.global_position.distance_to(w.f.hand_world("R")) < b.volume.global_position.distance_to(w.f.hand_world("L")), "and it is there")
	m.court.caster.swap_hand()
	await Kit.steps(self, 90)
	t.check(not b.open or b.volume.global_position.distance_to(w.f.hand_world("L")) < b.volume.global_position.distance_to(w.f.hand_world("R")), "changing hands, the book is never in the wand's (%s)" % b.last)
	await _end(m)


func test_the_ward_takes_the_hand_at_once_and_gives_the_page_back() -> void:
	var m := await _fight()
	var w := m.wizard(0)
	var b := Book.of(w)
	var ward := DuelWard.of(w)
	var g := _glance(m)
	var n := [0, 0]
	for with in 2:
		if with == 1:
			await key_ev(KEY_F, true)
			await wheel()
			await key_ev(KEY_F, false)
			await Kit.steps(self, 30)
			t.check(b.open, "open")
		_button(MOUSE_BUTTON_RIGHT, true)
		while not ward.up and n[with] < 60:
			await Kit.steps(self, 1)
			n[with] += 1
			t.check(not (ward.up and (b.open or (b.volume != null and b.volume.visible))), "never both")
		if with == 1:
			await key_ev(KEY_G, true)
			t.check(b.stowed and not b.volume.visible, "the book is out of the hand")
			await wheel()
		await button_ev(MOUSE_BUTTON_RIGHT, false)
		await Kit.steps(self, 20)
	t.eq(n[0], n[1], "the Ward rises as soon with a book in the hand as without (%d steps)" % n[0])
	t.check(not ward.up and b.open and g.page == 1, "lowered, the same page is back")
	# Under the Ward F does not open it, and calls a waiting one off.
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	await Kit.steps(self, 6)
	await key_ev(KEY_F, true)
	t.check(ward.up and not b.open and not b.stowed, "no reading behind a Ward")
	await key_ev(KEY_F, false)
	await button_ev(MOUSE_BUTTON_RIGHT, false)
	await Kit.steps(self, 6)
	t.check(not b.open, "and it stays away")
	await _end(m)


func test_drawing_with_it_open_is_the_same_drawing() -> void:
	var got := []
	for with: bool in [false, true]:
		var m := await _fight({"seed": 23})
		var ci := m.court.caster
		ci.frame_clock = true
		ci.cam.frame_clock = true
		if with:
			await key_ev(KEY_F, true)
			await key_ev(KEY_F, false)
		else:
			await frames(2)
		await Kit.steps(self, 80)
		await button_ev(MOUSE_BUTTON_LEFT, false)
		var at: Dictionary = ci.cam.aim_hit()
		await mouse_draw(stroke("M", "bolt", 0.25, 0.4, 31))
		var s := ci.last_stroke
		var b := Book.of(m.wizard(0))
		if not t.check(s != null and ci.charged(), "drawn and charged"):
			await _end(m)
			return
		t.check(b.open == with, "the book is as it was")
		var ev: CastEvent = m.casters[0].charge.ev
		got.append([s.points, s.times, ev.spec.subject, ev.spec.form, ev.spec.quality, ev.result.accuracy, Vector2(ci.cam.yaw, ci.cam.pitch), ev.mana_before - ev.mana_after])
		got.append([at.point, ci.wizard.f.torso.global_position])
		await button_ev(MOUSE_BUTTON_LEFT, true)
		await button_ev(MOUSE_BUTTON_LEFT, false)
		await Kit.steps(self, 4)
		t.check(not ci.charged(), "fired")
		if with:
			t.check(not b.open and b.last == "cast" and ev.spec.subject == "fire", "the spell on the page left the wand: the book goes back")
		await _end(m)
	t.eq(got[0], got[2], "every sample, its time, the reading, the aim and the price: the same")
	print("   the point under the crosshair moved %.4f m, his trunk %.4f m" % [got[1][0].distance_to(got[3][0]), got[1][1].distance_to(got[3][1])])
	t.check(got[1][0].distance_to(got[3][0]) < 0.06, "and it looks at the same point")


func test_another_spell_leaves_it_open() -> void:
	var m := await _fight()
	var b := Book.of(m.wizard(0))
	await key_ev(KEY_F, true)
	await wheel()
	await key_ev(KEY_F, false)
	_glance(m).spoke("fire", "", "bolt")
	t.check(b.open, "not the one on the page")
	_glance(m).spoke("earth", "fire", "wall")
	t.check(not b.open, "the one on the page")
	await _end(m)


# ------------------------------------------------------------------------------------------------ what shuts it

func test_what_shuts_it_and_loses_the_page() -> void:
	for what: String in ["blow", "push", "grip", "ice", "hand", "round"]:
		var m := await _fight()
		var w := m.wizard(0)
		var b := Book.of(w)
		var g := _glance(m)
		await key_ev(KEY_F, true)
		await wheel()
		await wheel()
		await key_ev(KEY_F, false)
		await Kit.steps(self, 20)
		t.check(b.open and g.page == 2, "reading before the " + what)
		match what:
			"blow": Kit.cut(w.f, "R", 10.0)
			"push": Knockback.push_only(w.f, 260.0, Vector3.RIGHT, w.f.torso.global_position)
			"grip": m.court.knock.grips.append({"f": w.f, "t": 0.5, "v": Vector3.ZERO, "tier": 2, "mode": "hang", "parts": []})
			"ice": w.f.set_meta(&"frost_cocoon", self)
			"hand": w.f.sever(w.f.by_name.forearmL, {"removed": [], "severed": []}, PackedInt32Array(), true)
			"round": m.inputs[0].holds["round_over"] = true
		await Kit.steps(self, 1)
		t.check(not b.open and not b.stowed and not w.f.has_meta(Book.META), "%s: shut in a step (%s)" % [what, b.last])
		t.check(what in ["round", "hand"] or b.volume._flap, what + ": it claps shut in the hand")
		t.eq(g.page, 2 if what == "round" else 0, what + ": the page he was on")
		if what == "grip":
			m.court.knock.grips.clear()
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		if what in ["ice", "hand", "round"]:
			t.check(not b.open, "and it does not open: " + what)
		if what == "ice":
			w.f.remove_meta(&"frost_cocoon")
		await Kit.steps(self, 90)
		t.check(b.open or not b.volume.visible, "and out of sight")
		await _end(m)


## Nothing of a fall may stay behind: whoever is on his feet again with both hands can read again, as often as he falls.
func test_knocked_down_and_up_again_he_reads_on() -> void:
	var m := await _fight()
	var f := m.wizard(0).f
	var b := Book.of(m.wizard(0))
	for time in 2:
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		t.check(b.open, "fall %d: he reads before it (%s)" % [time, b.refusal()])
		Knockback.push_only(f, 300.0, Vector3.RIGHT if time == 0 else Vector3.LEFT, f.torso.global_position)
		await Kit.steps(self, 30)
		t.check(f.state != "stand" and not b.open, "fall %d: he lies, the book is shut (%s)" % [time, f.state])
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		t.check(not b.open, "fall %d: nobody reads lying down" % time)
		var n := 0
		while f.state != "stand" and n < 1200:
			await Kit.steps(self, 1)
			n += 1
		await Kit.steps(self, 60)
		t.check(f.state == "stand" and b.refusal() == "", "fall %d: up after %d steps, and nothing keeps the book shut (%s)" % [time, n, b.refusal()])
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		t.check(b.open, "fall %d: F opens it again" % time)
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		n = 0
		while Knockback.guarded(f) and n < 1200:   # (who has just stood up is not thrown down again)
			await Kit.steps(self, 1)
			n += 1
	await _end(m)


func test_a_jump_and_a_dash_keep_it() -> void:
	var m := await _fight()
	var b := Book.of(m.wizard(0))
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	await key_ev(KEY_W, true)
	await key_ev(KEY_SHIFT, true)
	await key_ev(KEY_SHIFT, false)
	await Kit.steps(self, 30)
	await key_ev(KEY_W, false)
	m.wizard(0).f.hit_taken.connect(func(_f: Fighter, res: Dictionary): print("   struck: ", res))
	await Kit.steps(self, 40)
	t.check(b.open, "his own dash shuts nothing (%s)" % b.last)
	# Standing, running, and out of a dash: wherever he comes down, he comes down reading.
	var stung := [0]
	m.wizard(0).f.hit_taken.connect(func(_f: Fighter, res: Dictionary): stung[0] += int(res.get("fall", false)))
	for way: Array in [[], [KEY_S], [KEY_S, KEY_SHIFT], [KEY_W, KEY_SHIFT]]:
		for k: int in way:
			await key_ev(k, true)
		await Kit.steps(self, 16)
		await key_ev(KEY_SPACE, true)
		await key_ev(KEY_SPACE, false)
		await Kit.steps(self, 100)
		for k: int in way:
			await key_ev(k, false)
		t.check(b.open and m.phase == "fight", "his own leap shuts nothing (%s, %s)" % [way, b.last])
	# A real drop that stings but does not throw him over.
	m.wizard(0).f._land_hard(7.0)
	t.check(stung[0] > 0 and b.open, "a hard landing on his feet stings and shuts nothing (%d stings, %s)" % [stung[0], b.last])
	m.wizard(0).f._land_hard(12.0)
	await Kit.steps(self, 2)
	t.check(not b.open and b.last == "fell", "one that throws him over does (%s)" % b.last)
	await _end(m)


# ------------------------------------------------------------------------------------------------ the pages

func test_which_pages() -> void:
	var m := await _fight()
	var cs := m.court.casting
	Save.set_value(Grimoire.SAVE_KEY, [])
	Save.set_value("trial_read_v1", {})
	Save.set_value("academy_story_glyphs_v1", {})
	var bare: Array = Pages.pages(cs)
	var known: Dictionary = Pages.Taught.known()
	if known.is_empty():
		t.eq(bare.map(func(c: Dictionary) -> String: return c.school_a + c.school_b + "/" + c.form), ["fire/bolt", "water/bolt", "earth/bolt", "air/bolt"], "nothing taught yet: the first lessons' four")
	else:
		t.check(bare.all(func(c: Dictionary) -> bool: return known.has(c.school_a)), "never a symbol he was not taught")
	if known.is_empty():
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		t.check(Book.of(m.wizard(0)).open and not _inks(Book.of(m.wizard(0)).volume).has(Loc.t("No spells yet")), "an empty book is not empty, and stays")
	# What the first chapter showed him, and what he drew in the margins.
	Save.set_value("trial_read_v1", {"read water>/bolt": 1})
	Save.set_value("academy_story_glyphs_v1", {"fire": true})
	var taught: Array = Pages.pages(cs).filter(func(c: Dictionary) -> bool: return not known.has(c.school_a))
	t.eq(taught.map(func(c: Dictionary) -> String: return c.school_a + c.school_b + "/" + c.form), ["water/bolt", "fire/bolt"], "taught, never cast: single spells, the last taught first")
	# Named first, then the latest, and the rule stays as it was.
	for p: Array in [["fire", "water", "bolt"], ["water", "fire", "bolt"], ["earth", "", "wall"], ["ice", "", "beam"], ["air", "", "burst"]]:
		Grimoire.record({"subject": p[0], "payload": p[1], "form": p[2], "outcome": "known"})
	t.check(Grimoire.rename_spell(Grimoire.entries()[4].key, "My steam"), "named")
	Grimoire.record({"subject": "fire", "payload": "", "form": "wall", "outcome": "tried"})
	var four: Array = Pages.pages(cs)
	t.eq(four.map(func(c: Dictionary) -> String: return c.school_a + c.school_b + "/" + c.form), ["firewater/bolt", "air/burst", "ice/beam", "earth/wall"], "named, then latest, four at most")
	t.eq(four[0].name, "My steam", "by his own name for it")
	cs.schools_banned.append("water")
	t.check(Pages.pages(cs).all(func(c: Dictionary) -> bool: return c.school_a != "water" and c.school_b != "water"), "a ban takes its pages out")
	await _end(m)


## The whole cost of opening it in one frame, with a grimoire of every pair in every form and nothing got ready beforehand
## (in the game the pages and the book are built before the bow: _prepare).
func test_opening_it_costs_less_than_a_frame() -> void:
	var m := await _fight()
	var book := []
	var ids: Array = Pages.Taught.LINES.keys()
	for one: String in ids:
		for two: String in ids:
			if one != two:
				Grimoire.record({"subject": one, "payload": two, "form": "bolt", "outcome": "known"})
				book.append(one + two)
	var t1 := Time.get_ticks_usec()
	var cards: Array = Pages.pages(m.court.casting)
	var t2 := Time.get_ticks_usec()
	var v: Node3D = Book.of(m.wizard(0))._body()
	v.set_recipe(cards[0])
	var t3 := Time.get_ticks_usec()
	v.set_recipe(cards[0])
	print("   the four pages chosen in %.1f ms, a page drawn in %.1f ms, again in %.1f ms" % [(t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (Time.get_ticks_usec() - t3) / 1000.0])
	var ms := []
	for i in 6:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		ev.keycode = KEY_F
		for down: bool in [true, false]:
			ev.pressed = down
			var t0 := Time.get_ticks_usec()
			m.court.caster.read_book(ev)
			if down:
				ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		await Kit.steps(self, 3)
	var b := Book.of(m.wizard(0))
	print("   opened with %d spells known: %s ms (1st, 3rd, 5th; putting away the others)" % [Grimoire.entries().size(), ms])
	t.check(b.last == "key" and not b.is_physics_processing() and not b.volume.open, "shut, it does nothing")
	# (The best of the three: wall clock on a loaded machine counts the others' work too.)
	t.check(minf(ms[0], minf(ms[2], ms[4])) < 16.0, "no frame is lost")
	await _end(m)


## The same painter's cloths as in the academy's book: a pair has the first sign on the left leaf and the second on the right, a
## single sign the right leaf and its words the left.
func test_the_pages_are_the_academys() -> void:
	var v: Node3D = Volume.new()
	add_child(v)
	for form: String in ["bolt", "beam", "wall", "rune", "raise", "burst", "nova", "imbue"]:
		for two: String in ["", "water"]:
			var card := {"name": "x", "form": form, "a": "", "b": "", "school_a": "ice", "school_b": two}
			v.set_recipe(card)
			var mine: Array = v._leaves[v.key_of(card)]
			t.eq(mine.size(), 1 if two == "" else 2, form + two + ": a cloth for every sign")
			t.eq(mine.map(func(c: Node3D) -> int: return v._mine_side.find(c.get_parent())), [1] if two == "" else [0, 1], "on its leaf")
			t.check(mine.all(func(c: Node3D) -> bool: return c.visible and c.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.mesh != null and m.mesh.get_surface_count() > 0)), "cut and there")
			var open_ := 0
			for key: String in v._leaves:
				open_ += int(v._leaves[key].any(func(c: Node3D) -> bool: return c.visible))
			t.eq(open_, 1, "and no other page's")
	v.queue_free()


func test_every_line_fits_the_page_in_every_language() -> void:
	var previous := Loc.code()
	var names := 0
	var cut := []
	var least := 1.0
	for lang: Array in Loc.LANGS:
		Loc.apply(lang[0])
		var font := OrdanFonts.name_font(Loc.code())
		var said := Loc.t("No spells yet")
		t.check(lang[0] == "en" or said != "No spells yet", "%s: %s is translated" % [lang[0], said])
		t.check(not Volume.fit(font, said, 0.066, 2).cut, "%s: %s fits" % [lang[0], said])
		for form: String in ["bolt", "beam", "wall", "burst", "nova", "rune", "raise", "imbue"]:
			var finish: String = preload("res://scripts/ordan/book/ending_help.gd").form_name(form)
			t.check(not Volume.fit(font, finish, Volume.TITLE, 1).cut, "%s: %s fits" % [lang[0], finish])
			for one: String in Pages.Taught.LINES:
				for two: String in ["", "water", "telekinesis", "necromancy"]:
					names += 1
					var name_ := SpellNames.render(Grammar.name_parts(one, two, form, false))
					var f: Dictionary = Volume.fit(font, Volume.short_name(name_, finish), Volume.TITLE, 2, Volume.OVER)
					least = minf(least, f.h)
					if f.cut:
						cut.append("%s %s" % [lang[0], name_])
	print("   %d names, %d cut: %s; the smallest letters %.1f of %.1f cm" % [names, cut.size(), cut.slice(0, 6), least * 100.0, Volume.TITLE * 100.0])
	t.check(cut.is_empty(), "no name in any language loses a letter")
	Loc.apply(previous)


# ------------------------------------------------------------------------------------------------ the wire

## His keys go through Commands as on a guest's machine.
class Hands extends Node:
	var commands: Variant
	var ci: CasterInput

	func _input(ev: InputEvent) -> void:
		if commands.input(ev, ci):
			get_viewport().set_input_as_handled()


func _room(players: int, guest: bool, seat := 1, o := {}) -> DuelMatch:
	var opts := {"mode": "net", "players": players, "round_s": 60.0, "final_test_at_s": 50.0, "replica": guest, "dedicated": not guest,
		"local_slot": seat, "probe": true, "party": true}
	if players > 2:
		opts.arena = "library"
	var m := Kit.start(self, opts.merged(o, true))
	m._fight()
	return m


func _pair(players: int, seat := 1, o := {}) -> Dictionary:
	_learn()
	var guest := _room(players, true, seat, o)
	var host := _room(players, false, seat, o)
	await Kit.steps(self, 30)
	var g_pose := Pose.new()
	g_pose.freeze(guest, seat)
	guest.set_physics_process(false)
	var hands := Hands.new()
	hands.commands = Commands.new()
	hands.ci = guest.inputs[seat]
	add_child(hands)
	return {"host": host, "guest": guest, "seat": seat, "send": hands, "take": Commands.new(), "pose": Pose.new(), "see": g_pose}


func _swap(r: Dictionary, n := 1) -> void:
	for i in n:
		t.check(r.take.apply(r.host, r.send.commands.sample(r.host.round_i), r.seat), "the host takes the packet")
		await Kit.steps(self, 4)
		t.check(r.see.apply(r.guest, r.pose.capture(r.host, r.seat)), "the guest takes the pose")


func _close(r: Dictionary) -> void:
	_forget()
	r.send.queue_free()
	r.guest.queue_free()
	await Kit.close(self, r.host)


func test_a_guest_reads_in_a_room_of_two() -> void:
	var r := await _pair(2)
	var mine := Book.of(r.guest.wizard(1))
	var his := Book.of(r.host.wizard(1))
	await key_ev(KEY_F, true)
	t.check(mine.open and mine.volume.visible and not his.open, "his own screen does not wait for the host")
	await wheel()
	await key_ev(KEY_F, false)
	await _swap(r)
	t.check(his.open and mine.open, "the host has it a packet later")
	var snap: Dictionary = r.pose.capture(r.host, 0)
	t.check(is_same(snap.fighters[1].get("book"), true) and not snap.fighters[0].has("book"), "one fact in the pose, and none for a shut one")
	t.check(not var_to_str(snap).contains("earth"), "what he reads is in nobody's packet")
	# The Ward.
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	t.check(not mine.open and not mine.volume.visible, "his Ward's button stows it on his screen at once")
	await _swap(r, 4)
	t.check(DuelWard.of(r.host.wizard(1)).up and not his.open and not mine.open, "and on the host")
	await button_ev(MOUSE_BUTTON_RIGHT, false)
	await _swap(r, 4)
	t.check(his.open and mine.open and _glance(r.guest).page == 1, "lowered: back on both, the same page")
	# Struck on the host: it claps shut on the guest's screen too.
	Kit.cut(r.host.wizard(1).f, "R", 14.0)
	t.check(not his.open, "struck")
	OS.delay_msec(int(1000.0 * Tuning.f("book.confirm_s")) + 20)
	await _swap(r, 2)
	t.check(not mine.open and mine.volume._flap and _glance(r.guest).page == 0, "his page is lost")
	# His spell leaves the wand: the host's notice puts it away.
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	await _swap(r, 2)
	t.check(his.open, "open again")
	_glance(r.guest).spoke("fire", "", "bolt")
	t.check(not mine.open, "the page is used")
	await _swap(r, 2)
	t.check(not his.open and not mine.open, "and the host knows")
	# An old packet has no such letter, a bad one is refused.
	var bad := {"round": r.host.round_i, "seq": 900, "move": Vector2.ZERO, "ops": PackedVector3Array([Vector3(Commands.BOOK, 2.0, 0.0)])}
	t.check(not Commands._valid(bad), "open or not, nothing else")
	bad.ops = PackedVector3Array([Vector3(Commands.BOOK + 1, 0.0, 0.0)])
	t.check(not Commands._valid(bad), "and no letter after it")
	await _close(r)


## A packet each way, each of them `lag` packets old when it arrives.
func _late(r: Dictionary, lag: int, n := 1) -> void:
	for i in n:
		r.up.append(r.send.commands.sample(r.host.round_i))
		if r.up.size() > lag:
			t.check(r.take.apply(r.host, r.up.pop_front(), r.seat), "the host takes the packet")
		await Kit.steps(self, 4)
		r.down.append(bytes_to_var(var_to_bytes(r.pose.capture(r.host, r.seat))))
		if r.down.size() > lag:
			t.check(r.see.apply(r.guest, r.down.pop_front()), "the guest takes the pose")


## What he sees of his own book follows his own keys, however late the host's word is: one change a key, never one back.
func test_a_guest_far_away_sees_no_old_news() -> void:
	# (His keys stay fresh for the whole test: a loaded machine runs these steps slower than the clock.)
	var fresh := Tuning.entry("book.confirm_s")
	var confirm: Variant = fresh.value
	fresh.value = 60.0
	for lag: int in [1, 2, 4]:
		var r := await _pair(2)
		var mine := Book.of(r.guest.wizard(1))
		var his := Book.of(r.host.wizard(1))
		r.merge({"up": [], "down": [], "turns": 0})
		var turned := func(): r.turns += 1
		mine.opened.connect(turned)
		mine.stowed_away.connect(turned)
		mine.shut.connect(turned.unbind(1))
		var at := "%d ms each way: " % (lag * 33)
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		await _late(r, lag, 12)
		t.check(mine.open and his.open and r.turns == 1, at + "open on both")
		for held: int in [14, 7]:
			r.turns = 0
			await button_ev(MOUSE_BUTTON_RIGHT, true)
			await _late(r, lag, held)
			t.check(not mine.open and r.turns == 1, at + "no book in front of his own Ward, held %d packets (%d changes)" % [held, r.turns])
			if held == 14:
				t.check(DuelWard.of(r.host.wizard(1)).up and not his.open, at + "the host's Ward is up")
			r.turns = 0
			await button_ev(MOUSE_BUTTON_RIGHT, false)
			await _late(r, lag, 14)
			t.check(mine.open and his.open and r.turns == 1, at + "lowered after %d: back once and for good (%d changes)" % [held, r.turns])
		await key_ev(KEY_F, true)
		await key_ev(KEY_F, false)
		await _late(r, lag, 14)
		t.check(not mine.open and not his.open, at + "put away")
		await _close(r)
	fresh.value = confirm


func test_a_guests_ward_his_pen_and_a_lost_mouse() -> void:
	var r := await _pair(2)
	var mine := Book.of(r.guest.wizard(1))
	var his := Book.of(r.host.wizard(1))
	# No reading behind a Ward, on his own screen either.
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	await _swap(r, 4)
	t.check(DuelWard.of(r.host.wizard(1)).up, "his Ward is up")
	await key_ev(KEY_F, true)
	t.check(not mine.open, "F behind it: nothing on his screen")
	await key_ev(KEY_F, false)
	await _swap(r, 3)
	t.check(not mine.open and not his.open, "nor on the host")
	await button_ev(MOUSE_BUTTON_RIGHT, false)
	await _swap(r, 3)
	t.check(not mine.open and not his.open, "and lowering it brings none")
	# The mouse lost under the Ward: its release never comes, and F works all the same.
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	await _swap(r, 2)
	r.send.commands.clear_input(r.guest.inputs[1])
	await _swap(r, 2)
	await key_ev(KEY_F, true)
	t.check(mine.open and _glance(r.guest).showing, "open, held up close")
	await _swap(r, 2)
	t.check(mine.open and his.open, "on both")
	# He begins to draw with F still down: it comes down beside him, as on his own machine.
	await button_ev(MOUSE_BUTTON_LEFT, true)
	t.check(mine.open and not _glance(r.guest).showing and not mine.volume.reading, "the stroke lowers it")
	r.send.commands.cancel()
	await button_ev(MOUSE_BUTTON_LEFT, false)
	await key_ev(KEY_F, false)
	await _swap(r, 2)
	t.check(mine.open and his.open, "still open")
	# Put away, and the mouse let go before the packet has left.
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	r.send.commands.clear_input(r.guest.inputs[1])
	await _swap(r, 2)
	OS.delay_msec(int(1000.0 * Tuning.f("book.confirm_s")) + 20)
	await _swap(r, 3)
	t.check(not mine.open and not his.open, "put away stays put away (guest %s, host %s)" % [mine.open, his.open])
	await _close(r)


func test_a_friends_room_of_four() -> void:
	var r := await _pair(4, 2)
	var mine := Book.of(r.guest.wizard(2))
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	# Another man at the table opens his.
	r.host.inputs[3].book(true)
	await _swap(r, 3)
	t.check(Book.of(r.host.wizard(2)).open and mine.open, "his own, over the packets")
	var other := Book.of(r.guest.wizard(3))
	t.check(other.open and other.volume.visible, "the third man's book is open on his screen")
	t.check(_inks(other.volume).all(func(s: String) -> bool: return s == "") and other.volume._leaves.is_empty() and other.volume._mine_side.all(func(i: Node3D) -> bool: return not i.visible), "and there is nothing to read in it")
	t.check(not Book.of(r.guest.wizard(0)).open and not Book.of(r.guest.wizard(1)).open, "nobody else's")
	t.check(DuelMatch.Glance.of(r.host.court) == null, "a server has no reader")
	r.host.inputs[3].book(false)
	await _swap(r, 2)
	t.check(not other.open, "put away on his screen too")
	await _close(r)


func test_a_new_body_in_the_open_arena_has_its_own() -> void:
	_learn()
	var m := Kit.start(self, {"mode": "net", "players": 8, "open_arena": true, "arena": "graveyard", "party": true, "dedicated": true, "round_s": 60.0, "final_test_at_s": 50.0})
	m._fight()
	await Kit.steps(self, 20)
	m.inputs[2].book(true)
	t.check(Book.is_open(m.wizard(2)), "open")
	var old := Book.of(m.wizard(2))
	m.respawn(2, m.court.spawns[2].global_position, 0.0)
	await Kit.steps(self, 20)
	t.check(not is_instance_valid(old) and Book.of(m.wizard(2)) != null and not Book.is_open(m.wizard(2)), "the new body, a shut book")
	m.inputs[2].book(true)
	t.check(Book.is_open(m.wizard(2)) and m.inputs[2].book_asked.get_connections().size() == 1, "which opens, and no dead one listens")
	await _end(m)


# ------------------------------------------------------------------------------------------------ a boss's room, the lessons

func test_a_boss_room() -> void:
	_learn()
	var d := CreatureDirector.open(self, CreatureDirector.index_of("moth_mother"), true)
	await Kit.steps(self, 30)
	var b := Book.of(d.wizard)
	var g := DuelMatch.Glance.of(d.yard)
	if not t.check(b != null and g != null, "his book is with him"):
		d.yard.queue_free()
		_forget()
		return
	d.yard.caster.holds.clear()
	await key_ev(KEY_F, true)
	await wheel()
	await key_ev(KEY_F, false)
	t.check(b.open and g.page == 1, "open, and the wheel leafs")
	await button_ev(MOUSE_BUTTON_RIGHT, true)
	await Kit.steps(self, 2)
	t.check(d.warded() and not b.open, "the room's own Ward takes the hand as well")
	await key_ev(KEY_F, true)
	t.check(not b.open, "no reading behind it")
	await key_ev(KEY_F, false)
	await button_ev(MOUSE_BUTTON_RIGHT, false)
	await key_ev(KEY_F, true)
	await key_ev(KEY_F, false)
	t.check(b.open, "open again")
	Kit.cut(d.wizard.f, "R", 12.0)
	await Kit.steps(self, 1)
	t.check(not b.open, "a blow shuts it")
	d.yard.queue_free()
	_forget()
	await frames(3)


func test_he_is_told_once_and_only_in_the_first_chapter() -> void:
	_learn()
	var room := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	await Kit.steps(self, 3)
	for q: int in RecognitionResult.Quality.values():
		room.guide._missed = 1
		var ev := CastEvent.new()
		ev.spec = SpellSpec.new()
		ev.spec.quality = q
		room.guide._used(ev)
		var worked := q in [RecognitionResult.Quality.CLEAN, RecognitionResult.Quality.MIXTURE]
		t.eq(room.guide._missed, 0 if worked else 2, "a spell that worked, tidy or not, is no drawing that came to nothing (quality %d)" % q)
	room.yard.queue_free()
	_forget()
	await frames(3)
	for beat: int in [1, 9]:
		_learn()
		Save.set_value("trial_read_v1", {})
		var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
		d.set_meta("story_beat", beat)
		d.guide.open()
		await Kit.steps(self, 3)
		d.guide.go()
		await Kit.steps(self, 2)
		var said := []
		for i in 4:
			d.caster.fizzled.emit(null, Vector3.ZERO, "unreadable")
			for k in 90:
				await Kit.steps(self, 1)
				if d.guide.line.contains("F") and d.guide.line == Loc.t("Forgot the symbol? Hold F to open your book.") and not said.has(i):
					said.append(i)
				if d.guide.calm():
					d.guide.go()
			if not said.is_empty() and i >= 2:
				break
		t.eq(said.size(), 1 if beat == 1 else 0, "chapter of page %d: told %s" % [beat, said])
		d.yard.queue_free()
		_forget()
		await frames(3)


## Three duels of one seed: twice with no book on anybody's body, once with both carrying theirs shut.
func test_a_duel_without_it_is_the_duel_it_was() -> void:
	var logs := []
	for with: bool in [false, false, true]:
		var m := await _fight({"seed": 17, "foe": "bot", "bot_tier": 3})
		if not with:
			for s in 2:
				Book.of(m.wizard(s)).free()
			_glance(m).free()
		await Kit.steps(self, 900)
		logs.append([var_to_str(m.round_log), m.court.rules.losses(), m.casters[1].pool.mana, m.casters[1].pool.focus, m.wizard(0).f.torso.global_position, m.wizard(1).f.torso.global_position])
		await _end(m)
	for k: int in [4, 5]:
		print("   body %d: %.5f m between the two without, %.5f m with" % [k - 4, logs[0][k].distance_to(logs[1][k]), logs[1][k].distance_to(logs[2][k])])
	t.check(logs.all(func(l: Array) -> bool: return l.slice(0, 4) == logs[0].slice(0, 4)), "log, voxels, mana and focus, 7.5 s against a bot")
