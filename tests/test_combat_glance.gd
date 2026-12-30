extends Node
## Opt-in combat book. All input goes through the ordinary duel controller.
const Kit := preload("res://tests/duel_c_kit.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Glance := preload("res://scripts/ordan/book/combat_glance.gd")
var t


func _fight() -> DuelMatch:
	var m := Kit.start(self, {"round_s": 30.0, "final_test_at_s": 25.0})
	t.check(await Kit.fight(self, m), "both wizards bowed")
	return m


func _mount(m: DuelMatch, recipes: Array = []) -> Glance:
	var layer := CanvasLayer.new()
	m.court.add_child(layer)
	var g := Glance.new()
	layer.add_child(g)
	g.bind(m, recipes)
	return g


func _cards() -> Array:
	var cards := []
	for form: String in ["bolt", "beam", "burst", "wall", "rune"]:
		cards.append({"name": "Steam " + form, "form": form, "a": "M", "b": "wave",
			"school_a": "fire", "school_b": "water"})
	return cards


func _read_leaf(g: Glance, heading: String, finish: String, cue: String) -> void:
	var ink: Array[String] = []
	for line: Label3D in g.volume.find_children("*", "Label3D", true, false):
		t.check(line.is_visible_in_tree() and line.get_parent() is MultiMeshInstance3D, "ink rides the actual board")
		ink.append(line.text)
	t.eq(ink, [heading, "Pause", finish, cue], "one copy, in reading order, on the two leaves")


func _in_hand(g: Glance, label: String) -> void:
	t.check(not g.visible and g.get_child_count() == 0, label + " has no second drawing on the HUD")
	t.check(g.volume.is_visible_in_tree(), label + " has an open physical book")


func test_empty_grimoire_cannot_pin_a_missing_card() -> void:
	var m := await _fight()
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY, [])
	Save.set_value(Book.SAVE_KEY, [])
	var g := _mount(m)
	g.show_book()
	g.step_page(-1)
	g.step_page(1)
	g.release_book()
	g.cast_result(false)
	t.check(g.cards.is_empty() and not g.pinned and not g.visible and not g.volume.visible, "no imaginary recipe")
	g.cancel()
	Save.set_value(Book.SAVE_KEY, snapshot)
	await Kit.close(self, m)


func test_default_cards_come_from_personally_learned_spells() -> void:
	var m := await _fight()
	var snapshot: Variant = Save.get_value(Book.SAVE_KEY, [])
	Save.set_value(Book.SAVE_KEY, [])
	var first := Book.record({"subject": "fire", "payload": "water", "form": "bolt", "outcome": "known"})
	t.check(Book.rename_spell(first.key, "My steam"), "named favorite")
	Book.record({"subject": "water", "payload": "fire", "form": "bolt", "outcome": "known"})
	Book.record({"subject": "fire", "payload": "water", "form": "beam", "outcome": "seen"})
	Book.record({"subject": "fire", "payload": "water", "form": "wall", "outcome": "tried"})
	var before := Book.entries()
	var g := _mount(m)
	g.show_book()
	if t.check(g.cards.size() == 2, "only learned spells"):
		var card: Dictionary = g.cards[0]
		t.check(card.name == "My steam" and card.form == "bolt" and card.a == "M" and card.b == "wave", "named spell first")
		_read_leaf(g, "My steam", "Bolt", "Flick, let go")
		t.check(g.cards[1].a == "wave" and g.cards[1].b == "M", "the other order remains distinct")
	g.cancel()
	m.court.casting.schools_banned.append("water")
	g.show_book()
	t.check(g.cards.is_empty(), "a ban on either glyph removes that page on reopening")
	g.cancel()
	t.eq(Book.entries(), before, "browsing never writes to the book")
	Save.set_value(Book.SAVE_KEY, snapshot)
	await Kit.close(self, m)


func test_wrap_pin_retry_and_clear() -> void:
	var m := await _fight()
	var g := _mount(m, _cards())
	g.show_book()
	t.check(g.showing and g.cards.size() == 4, "four recipes at most")
	_in_hand(g, "browsing")
	var first := g.page
	g.step_page(-1)
	t.eq(g.page, posmod(first - 1, 4), "backward wrap")
	g.step_page(1)
	t.eq(g.page, first, "forward wrap")
	g.step_page(1)
	var chosen := g.page
	g.release_book()
	t.check(g.pinned and not g.showing and chosen != first and g.page == chosen, "release keeps the selected page")
	_in_hand(g, "resting")
	_read_leaf(g, "Steam beam", "Ray", "Flick & hold")
	for i in 2:
		g.cast_result(false)
		t.check(g.pinned and g.page == chosen, "retry keeps the same recipe")
	_in_hand(g, "retry")
	g.cast_result(true)
	t.check(not g.pinned and not g.showing and not g.volume.visible, "successful match puts the book away")
	await Kit.close(self, m)


func test_browsing_keeps_the_live_wand_and_aim_and_cleans_up() -> void:
	var m := await _fight()
	var ci := m.court.caster
	var hand := ci.wand_hand()
	var wand := ci.wizard.held_wand()
	t.check(hand >= 0 and is_instance_valid(wand), "live wand before browsing")
	var aim := Vector2(ci.cam.yaw, ci.cam.pitch)
	var locked_at := ci.lock_point
	var mouse := Input.mouse_mode
	var speed := Engine.time_scale
	var clock := m.clock
	var g := _mount(m, _cards())
	g.show_book()
	g.step_page(1)
	t.check(not get_tree().paused and Engine.time_scale == speed, "no pause or slow motion")
	# If a regression paused the tree, keep the runner able to finish.
	get_tree().paused = false
	Engine.time_scale = speed
	t.check(g.mouse_filter == Control.MOUSE_FILTER_IGNORE and Input.mouse_mode == mouse, "no mouse capture change")
	t.check(Vector2(ci.cam.yaw, ci.cam.pitch) == aim and ci.lock_point == locked_at and not ci.cam.frozen, "aim stays put")
	t.check(ci.holds.is_empty() and not ci.drawing and not ci.ward_held() and not ci.charged(), "no cast, hold or Ward")
	await Kit.steps(self, 40)
	var model := g.volume
	t.check(is_instance_valid(model) and model.is_visible_in_tree(), "3D book opened")
	t.check(m.phase == "fight" and m.clock > clock, "the duel kept running")
	t.check(ci.wand_hand() == hand and ci.wizard.held_wand() == wand, "book leaves the wand in place while open")
	ci.look(Vector2(16.0, 0.0))
	t.check(ci.cam.yaw != aim.x, "the player can still turn")
	g.cancel()
	t.check(not g.showing and not g.pinned, "escape while browsing")
	await Kit.steps(self, 45)
	t.check(not is_instance_valid(model) or not model.is_visible_in_tree(), "the closing animation has finished")
	g.show_book()
	g.release_book()
	t.check(g.pinned and ci.can_begin(hand), "the pinned recipe leaves the wand free to draw")
	# Use the real off-hand input. It must stow the book before the Ward rises.
	var chosen := g.page
	var free_hand := 1 - hand
	ci.press(free_hand)
	t.check(not model.visible and not g.visible, "the book leaves the hand on press")
	await Kit.steps(self, 12)
	g.show_book()
	t.check(ci.ward_held() and not g.showing and not model.visible, "cannot browse with a raised shield")
	ci.unpress(free_hand)
	await Kit.steps(self, 12)
	t.check(not ci.ward_held() and g.pinned and g.page == chosen, "lowering the shield returns the same page")
	_in_hand(g, "after guarding")
	ci.press(hand)
	t.check(ci.drawing and ci.stroke.hand == hand, "the ordinary wand button still starts a stroke")
	_in_hand(g, "drawing")
	# An empty tap through the real reader must not erase the reference.
	ci.unpress(hand)
	await Kit.steps(self, 12)
	t.check(not ci.drawing and not ci.charged() and g.pinned and g.page == chosen, "empty stroke leaves the page ready to retry")
	_in_hand(g, "after a missed stroke")
	g.cancel()
	t.check(not g.showing and not g.pinned and not model.visible, "escape while pinned")
	t.check(ci.wand_hand() == hand and ci.wizard.held_wand() == wand, "the same hand still holds the same wand")
	g.show_book()
	model = g.volume
	await Kit.close(self, m)
	t.check(not is_instance_valid(g) and not is_instance_valid(model), "no orphan book on round teardown")
