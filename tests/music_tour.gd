extends Node
## Render with --fixed-fps 30 --write-movie tour.avi -- --probe music_tour.
## Save uses a throwaway file for probes. Check the actual playing streams
## during transitions, including the re-entry into the main theme's tail.

var failed := false
var checked := 0


func _listen(expected: String) -> void:
	var heard := []
	for player in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		if player.playing and player.bus == &"Music":
			heard.append(player.stream.get_meta("ordan_piece", "UNKNOWN"))
	print("SCORE_TOUR ", expected, " ", heard)
	if heard != [expected] or Sfx.music != null:
		failed = true
	checked += 1


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().quit(2)
		return
	var s := AcademySession.start(self, false, "first_run")
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	await get_tree().create_timer(2.0).timeout
	_listen("theme_own")
	s.title.language_chosen.emit("en")
	await get_tree().create_timer(5.0).timeout
	_listen("theme_own")
	s.title.chosen.emit("start")
	while s.state != "maker" or s._busy:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	_listen("theme_own")
	s.maker.apply()
	while s.state != "hub" or s._busy:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	_listen("theme_own")
	await s._to_duel("duel")
	var m := s.scene as DuelMatch
	m.opts["probe"] = true
	var hand := m.court.caster.wand_hand()
	m.court.caster.press(hand)
	m.court.caster.unpress(hand)
	while m.phase == "bow":
		await get_tree().physics_frame
	await get_tree().create_timer(2.0).timeout
	_listen("courtyard_a_own")
	await s.back_to_academy()
	await get_tree().create_timer(3.0).timeout
	_listen("theme_own")
	s.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	var room := GreatLibrary.open(self, false)
	await get_tree().create_timer(6.0).timeout
	_listen("library_a_own")
	room.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("SCORE_TOUR checks ", checked, " failed ", failed)
	get_tree().quit(1 if failed else 0)
