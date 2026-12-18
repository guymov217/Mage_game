extends Node
## Drive the real entry point through the viewport. Only skip the --test branch
## of _ready, which would start a second copy of the test runner.
class Entry extends "res://scripts/main.gd":
	func _ready() -> void:
		_open(-1)


var t


func _press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		get_viewport().push_input(event)
	# The entry defers scene replacement until after event dispatch.
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame


func _change(entry: Entry, key: Key, expected_room: int) -> bool:
	var previous := entry._court
	var queue := previous.hits
	var before := entry._trial
	var code := OS.get_keycode_string(key)
	await _press(key)
	t.check(not is_instance_valid(previous) and not is_instance_valid(queue), code + " freed the previous courtyard and its queue")
	t.check(not is_instance_valid(before), code + " removed the previous director")
	t.check(Matter.current == entry._court.matter and HitQueue.current == entry._court.hits, code + " uses only the new court's physics systems")
	t.eq(entry._court.hits.size(), 0, code + " no pending damage crossed rooms")
	if expected_room < 0:
		return t.check(entry._trial == null and not entry._court.trial_room, "B returns to the duelling courtyard")
	if not t.check(is_instance_valid(entry._trial), code + " started a trial"):
		return false
	t.eq(entry._trial.room, expected_room, code + " opened the expected room")
	return t.check(not entry._trial.finished and not entry._trial.active.is_empty(), code + " started a fresh encounter")


func test_trial_keys_and_room_cleanup() -> void:
	var entry := Entry.new()
	add_child(entry)
	await get_tree().process_frame
	await get_tree().physics_frame
	t.eq(entry._court.wizards.size(), 2, "normal play starts with two duellists")
	if not await _change(entry, KEY_B, 0):
		return
	var first := entry._trial
	await _press(KEY_TAB)
	t.check(get_tree().paused, "the bestiary pauses the fight")
	var stopped := first.clock
	await _press(KEY_DOWN)
	t.eq(first.clock, stopped, "choosing an opponent does not consume combat time")
	await _press(KEY_TAB)
	t.check(not get_tree().paused and entry._trial == first, "Tab resumes the same trial")
	await _press(KEY_ENTER)
	t.check(entry._trial == first, "Enter cannot skip an active encounter")
	await _press(KEY_TAB)
	await _press(KEY_DOWN)
	await _change(entry, KEY_ENTER, 1)
	t.check(not get_tree().paused, "starting from the bestiary resumes physics")
	await _change(entry, KEY_PAGEUP, 0)
	await _change(entry, KEY_PAGEDOWN, 1)
	await _change(entry, KEY_PAGEUP, 0)
	var old_drop := entry._trial.active.front() as Creature
	entry._trial.shoot(old_drop, "ice", entry._trial.player())
	var old_shots: Node = entry._trial.projectiles
	await _change(entry, KEY_HOME, 0)
	t.check(not is_instance_valid(old_drop) and not is_instance_valid(old_shots), "Home cleared living creatures and projectiles")

	entry._court.lose(0, "hands")
	await get_tree().physics_frame
	t.check(entry._trial.finished and not entry._trial.victory, "losing ends the encounter")
	await _change(entry, KEY_ENTER, 0)
	for actor: Creature in entry._trial.active.duplicate():
		entry._trial.defeat(actor, false)
	await get_tree().physics_frame
	t.check(entry._trial.finished and entry._trial.victory, "clearing the room permits advancement")
	await _change(entry, KEY_ENTER, 1)
	for actor: Creature in entry._trial.active.duplicate():
		entry._trial.defeat(actor,false)
	await get_tree().physics_frame
	await _change(entry, KEY_ENTER, 1)
	t.check(entry._trial.mixed, "after the crane comes the combined chapter-one encounter")
	var drops := 0
	var paper := 0
	for actor: Creature in entry._trial.active:
		drops += int(actor.cid == "ink_drops")
		paper += int(actor.cid == "foldling_crane")
	t.eq(drops,8,"mixed trial has eight independent drops")
	t.eq(paper,2,"two independent Foldlings")
	await _change(entry, KEY_HOME, 1)
	t.check(entry._trial.mixed, "Home keeps the combined encounter")
	for actor: Creature in entry._trial.active.duplicate():
		entry._trial.defeat(actor,false)
	await get_tree().physics_frame
	await _change(entry, KEY_ENTER, 2)
	t.check(not entry._trial.mixed, "victory proceeds to chapter two")
	await _change(entry, KEY_B, -1)
	t.eq(entry._court.wizards.size(), 2, "the normal duel was rebuilt")
	entry.free()
	await get_tree().process_frame
	await get_tree().physics_frame
	t.check(Matter.current == null and HitQueue.current == null, "teardown released the active physics systems")
	Physique.forced = ""
