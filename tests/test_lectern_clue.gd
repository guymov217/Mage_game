extends Node
## Exercise the real library prompt without loading the whole academy.
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
var t


func _return_to_lectern(ui: HubUI) -> String:
	ui.show_prompt("") # AcademySession clears the prompt while the book is open.
	ui.show_prompt("Open the book")
	await get_tree().process_frame
	await get_tree().process_frame
	var hint := ui.prompt.get_node_or_null("InkHint") as Label
	if hint == null:
		return ""
	t.eq(ui.shown_count(), 1, "the clue shares the existing prompt")
	var box := hint.get_global_rect()
	t.check(box.position.x >= 0 and box.end.x <= ui.vsize().x and box.end.y <= ui.vsize().y, "on screen")
	t.check(box.position.y > ui.vsize().y * 0.70, "below the crosshair")
	return hint.text


func test_lectern_follows_the_next_unread_reward_then_falls_quiet() -> void:
	if not t.check(Save._scratch, "isolated profile only"):
		return
	var ui := HubUI.new()
	add_child(ui)
	t.eq(await _return_to_lectern(ui), "", "no hint before any reward")
	# A non-leading slot exercises the filtered group, not its chapter's first clue.
	Save.set_value(Ink.PROMOTIONS, {"Student":"gravity"})
	var ink := Loc.t("Ink scrolls") + "   ·   "
	t.eq(await _return_to_lectern(ui), "B  ›  " + ink + Loc.t("Pin feet down"), "the exact eligible clue, not the answer")
	var row := ui.prompt.get_child(0)
	t.eq(row.get_child(0).get_child(0).text, "E", "the lectern still uses E")
	t.eq(row.get_child(1).text, Loc.t("Open the book"), "preserve the original action")
	t.check(Ink.record().is_empty(), "looking does not decipher the scroll")
	ui.show_prompt("Enter the duel", "F")
	await get_tree().process_frame
	t.check(not ui.prompt.has_node("InkHint"), "no clue at another station")
	ui.pad = true
	t.eq(await _return_to_lectern(ui), ink + Loc.t("Pin feet down"), "gamepad B closes the book")
	t.check(Ink.decipher("gravity", Ink.pattern("gravity")), "solve the early scroll")
	t.eq(await _return_to_lectern(ui), "", "no unopened sibling disclosed")
	ui.pad = false
	Save.set_value(Course.BOOK[0], Course.pages(0))
	t.eq(await _return_to_lectern(ui), "B  ›  " + ink + Loc.t("Wake the rubble"), "chapter reward")
	t.check(Ink.decipher("animation", Ink.pattern("animation")), "solve a chapter scroll")
	t.eq(await _return_to_lectern(ui), "B  ›  " + ink + Loc.t("Lift a falling rival"), "fresh clue on closing the book")
	ui.show_prompt("")
	await get_tree().process_frame
	t.check(ui.prompt == null, "walk away from the lectern")
	ui.queue_free()
	await get_tree().process_frame
