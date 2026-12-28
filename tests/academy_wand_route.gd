extends Node
## Record a silent music bus and the actual out-of-yard wand response, before and after a pause.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_walk")


func _walk() -> void:
	var s := AcademySession.start(self, false)
	var h := s.scene as AcademyHub
	Sfx._vary.seed = 117
	for i in 6:
		await get_tree().process_frame
	var music := AudioServer.get_bus_index("Music")
	if h == null or not h.visuals or h.in_yard() or h.wizard == null or Fx.current == null or music < 0:
		printerr("WAND BAD setup")
		get_tree().quit(3)
		return
	AudioServer.set_bus_mute(music,true)
	var sent := 0
	var last := 0
	var loops := 0
	var peak := 0
	var final_count := 0
	for frame in 176:
		if frame in [15, 41, 67, 93]:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT if sent%2==0 else MOUSE_BUTTON_RIGHT
			mb.pressed = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			Input.parse_input_event(mb)
			Input.flush_buffered_events()
			var up := mb.duplicate() as InputEventMouseButton
			up.pressed = false
			Input.parse_input_event(up)
			Input.flush_buffered_events()
			if s.input._sheath_t > 0.45:
				sent += 1
			print("WAND press ",frame," accepted=",sent," timer=",s.input._sheath_t)
		if frame == 125:
			s.open_pause()
		if frame == 143:
			s.close_pause()
			AudioServer.set_bus_mute(music,true)
		await get_tree().process_frame
		var n := 0
		for p: AudioStreamPlayer3D in Sfx._players:
			if p.playing:
				n += 1
				if p.stream is AudioStreamWAV and p.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
					loops += 1
		if n != last:
			print("WAND players ", frame," ",n)
			last = n
		if frame > 154:
			final_count = maxi(n, final_count)
		peak = maxi(peak,n)
	print("WAND result sent=",sent," peak=",peak," looping_frames=",loops," tail=",final_count)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	s.queue_free()
	for i in 10:
		await get_tree().process_frame
	get_tree().quit(0 if sent == 4 and peak == 1 and loops == 0 and final_count == 0 else 2)
