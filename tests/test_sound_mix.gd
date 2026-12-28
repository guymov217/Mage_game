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


func test_positional_levels_follow_the_fade_and_the_next_cast() -> void:
	var p := AudioStreamPlayer3D.new()
	var d := SoundDirector.new()
	d._info[p] = {"base":-4.0,"live":-8.0,"env":0.1}
	d._apply(p)
	t.check(is_equal_approx(p.volume_db,-32.0) and is_equal_approx(p.max_db,-32.0), "close voices respect the fade")
	d._info[p].env = 1.0
	d._apply(p)
	t.check(is_equal_approx(p.max_db,-12.0), "the next attack is free of the previous fade")
	SoundBank.spatial_level(p, 3.0)
	t.check(p.max_db <= 0.0, "no positive close-up boost")
	p.free()
	d.free()


func test_shared_spell_sample_obeys_effects_bus_and_never_stacks_on_one_frame() -> void:
	SoundBank.build_buses()
	var idx := AudioServer.get_bus_index("SFX")
	var previous := AudioServer.is_bus_mute(idx)
	AudioServer.set_bus_mute(idx, true)
	var q := SoundCues.new()
	add_child(q)
	# Both names resolve to the same take. Keep the beat log even for
	# voices declined while the steam sample is already starting.
	for i in 18:
		q.schedule("steam_hiss" if i % 2 == 0 else "steam_burst", 7, Vector3.RIGHT * i, 0)
	q.tick(7)
	t.eq(q.fired.size(),18,"timing retained under a burst")
	t.eq(q.fired.filter(func(row: Dictionary) -> bool: return row.played).size(),1,"one steam sample starts")
	if t.check(q._players.size()==1, "duplicate cues cost no extra players"):
		var p: AudioStreamPlayer3D = q._players[0]
		t.check(p.bus == &"SFX" and AudioServer.is_bus_mute(AudioServer.get_bus_index(p.bus)), "effects mute reaches the rendered cue")
		t.check(p.max_db <= 0.0 and is_equal_approx(p.max_db,p.volume_db), "close hisses keep their own trim")
		t.check(p.stream != null and q.gaps.is_empty(), "resolved steam")
	var previous_enabled := SoundDirector.enabled
	SoundDirector.enabled = false
	q.schedule("chunk_rise", 8, Vector3.ZERO, 1)
	q.tick(8)
	t.check(not SoundBank.enabled and q.fired.size()==19 and not q.fired.back().played and q._players.size()==1, "mute records the cue without a new player")
	SoundDirector.enabled = previous_enabled
	q.free()
	AudioServer.set_bus_mute(idx, previous)
	SoundBank.build_buses()
	var master := AudioServer.get_bus_index("Master")
	var count := 0
	for slot in AudioServer.get_bus_effect_count(master):
		var effect := AudioServer.get_bus_effect(master,slot)
		if effect is AudioEffectHardLimiter:
			count += 1
			t.check(AudioServer.is_bus_effect_enabled(master,slot) and effect.ceiling_db <= -2.0, "master reserves headroom")
	t.eq(count,1,"rebuild keeps just one final limiter")


func test_ward_touch_settles_before_the_next_gesture() -> void:
	for take in Sfx.TAKES:
		var st: AudioStreamWAV = Sfx._one_shot("ward_touch",take)
		t.eq(st.loop_mode,AudioStreamWAV.LOOP_DISABLED,"a sheathed click cannot latch")
		t.check(st.get_length() > 0.1 and st.get_length()/0.88 < 0.4,"even the slow take ends before the cooldown")
		var data := st.data
		var peak := 0
		var change := 0
		var previous := 0
		for i in range(0,data.size(),2):
			var v := data.decode_s16(i)
			peak = maxi(peak,absi(v))
			change = maxi(change,absi(v - previous))
			previous = v
		t.check(peak > 1000 and peak < 11500 and change < 1850,"soft pulse with no static bursts")
		t.check(data.decode_s16(0)==0 and previous==0,"no discontinuity at either edge")


func test_one_shot_paths_do_not_take_ownership_of_loops() -> void:
	var grip := Sfx.hum_stream() as AudioStreamWAV
	t.eq(grip.loop_mode,AudioStreamWAV.LOOP_FORWARD,"only an explicitly managed grip may sustain")
	for take in Sfx.TAKES:
		t.check(Sfx._one_shot("hum",take) == Sfx._make("ward_touch",take),"a generic hum request is finite")
	t.eq(Sfx._one_shot("murmur").loop_mode, AudioStreamWAV.LOOP_DISABLED,"a crowd loop cannot get into the one-shot pool")
	t.eq(Sfx._make("murmur").loop_mode, AudioStreamWAV.LOOP_FORWARD,"the crowd's own cache is untouched")
	t.eq(grip.loop_mode,AudioStreamWAV.LOOP_FORWARD,"the original grip still loops")
