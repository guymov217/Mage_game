extends Node
const Mix = preload("res://scripts/ordan/sound_mix.gd")
var t


func test_safe_steps_keep_access_to_zero() -> void:
	for bad in [null, [], {"mix_music":-21}, {"mix_music":101}, {"mix_music":INF}, {"mix_music": "0"}]:
		t.eq(Mix.percent(bad,"mix_music"),100,"ignore malformed preference")
	t.eq(Mix.percent({"mix_music":0.0},"mix_music"),0,"saved mute")
	t.eq(Mix.percent({"mix_fx":57},"mix_fx"),60,"recover nearest tenth")


func test_bus_changes_are_independent_and_survive_a_room_change() -> void:
	var settings: Variant = Save.get_value("settings", {})
	var place: Variant = Save.get_value("hub_place","")
	Save.set_value("settings",{"camera_motion":"off", "mix_room":70})
	SoundBank.build_buses()
	var music := AudioServer.get_bus_index("Music")
	var effects := AudioServer.get_bus_index("SFX")
	var room := AudioServer.get_bus_index("Ambience")
	var voices := AudioServer.get_bus_index("Voices")
	var s := AcademySession.start(self,true)
	await get_tree().process_frame
	s.open_pause("settings")
	s.ui.pause_action.emit("audio")
	t.eq(s.ui.menu,"audio","subpage opens")
	t.check(s.ui.items.has(["mix_room","Ambience",70]),"restored atmosphere")
	s.ui.pause_action.emit("mix_music")
	var button := get_viewport().gui_get_focus_owner() as Button
	t.check(s.ui.focused_id()=="mix_music" and button != null and "0%" in button.text,"zero is visible and still adjustable")
	t.check(AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(effects),"music alone muted")
	s.ui.pause_action.emit("previous:mix_fx")
	SoundBank.build_buses()
	SoundBank.build_buses()
	t.check(AudioServer.is_bus_mute(music),"music stays muted across rebuilds")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(effects), Tuning.f("sound.bus_sfx_db")+linear_to_db(0.9)),"rebuild does not stack")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(room), Tuning.f("sound.bus_ambience_db")+linear_to_db(0.7)),"room preference independent")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(voices), Tuning.f("sound.bus_voices_db")),"voices keep default")
	s.ui.pause_action.emit("mix_music")
	t.check(not AudioServer.is_bus_mute(music),"player can restore music from zero")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(music),Tuning.f("sound.bus_music_db")-20.0),"first step from mute is quiet")
	s.pause_back()
	t.check(s.ui.menu=="settings" and s.ui.focused_id()=="audio","back and focus")
	t.eq(Save.get_value("settings",{}).camera_motion,"off","unrelated preferences survive")
	s.close_pause()
	s.queue_free()
	await get_tree().process_frame
	Save.set_value("settings", settings)
	Save.set_value("hub_place",place)
	SoundBank.build_buses()
