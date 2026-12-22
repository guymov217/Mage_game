extends Node
## The observer sends a single request after the normal room handshake.
## No identity, player commands, queue, undo, vetoes, ledger or ready messages.
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Board := preload("res://scripts/duel/league/gallery_board.gd")
var board: Board
var net: Variant
var state := "opening"
var until := 0
var last := 0
var events := 0
var models := 0
var bell_samples := 0
var bell_warned := false
var bell_discharged := false
var _result := false
var _leaving := false
var _music: ThemePlayer


func watch(address: String, port: int) -> void:
	Loc.apply()
	board = Board.new()
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	net = get_node("/root/Net")
	net.duel_room = true
	net.duel_viewer = true
	net.message.connect(receive)
	net.connection_failed.connect(_failed)
	net.disconnected.connect(_dropped)
	until = Time.get_ticks_msec()+60000
	if address.is_empty() or port<1024 or port>65535 or net.join_enet(address,port,OS.get_environment("ORDAN_DUEL_PASSWORD")) != OK:
		_failed("")
		return
	net.rejoin.clear()
	if DisplayServer.get_name() != "headless":
		_music = ThemePlayer.make(self, true)


func _dropped() -> void:
	# A LAN host may close the room as soon as everyone has a result.
	# Keep the final scoreboard on screen until Esc in that case.
	if _result and state=="watching":
		state = "done"
		print("GALLERY_CLOSED")
		return
	_failed("Connection lost")


func _failed(reason: String) -> void:
	if state in ["error","done"]:
		return
	state = "error"
	board.close_stage()
	board.sheet.clear()
	board.scores = []
	board.selected = -1
	board.status = "Connection lost" if reason=="Connection lost" else "Server unavailable"
	board.queue_redraw()
	print("GALLERY_ERROR ", board.status)
	net.leave()


func receive(kind: String, packet: Variant, sender: int) -> void:
	if state in ["error","done"] or sender!=1 or kind!="duel_out" or not packet is Dictionary or not packet.get("op") is String:
		return
	match packet.op:
		"hall":
			if state!="opening":
				return
			if not is_same(packet.get("v"), Feed.Maps.VERSION):
				_failed("")
				return
			state = "asked"
			net.send_host("duel_in", {"op":"watch","v":Feed.Maps.VERSION})
		"error":
			_failed("")
		"gallery_ready":
			if state=="asked":
				state = "watching"
				board.status = "Waiting for the match"
				board.queue_redraw()
				print("GALLERY_READY")
		"gallery":
			if state!="watching" or not Feed.valid(packet,last):
				return
			last = packet.seq
			_result = packet.has("winner")
			if _result:
				board.verdict(packet)
				print("GALLERY_END ",JSON.stringify({"frames":events,"models":models,"bell_samples":bell_samples,
					"bell_cycle":bell_discharged,"winner":packet.winner,"score":packet.score}))
				events = 0
				models = 0
				bell_samples = 0
				bell_warned = false
				bell_discharged = false
			else:
				events += 1
				if packet.has("scene"):
					models += 1
				var states := Feed.bell_states(packet)
				if not states.is_empty():
					bell_samples += 1
					if states[0] == Feed.Bell.WARNING:
						bell_warned = true
					elif states[0] == Feed.Bell.SPENT and bell_warned:
						bell_discharged = true
					else:
						bell_warned = false
				if events==1:
					print("GALLERY_LIVE ",packet.arena," ",packet.score.size())
				board.accept(packet)


func _process(_dt: float) -> void:
	if state in ["opening","asked"] and Time.get_ticks_msec()>=until:
		_failed("")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			_leave()
		elif event.keycode==KEY_C:
			board.toggle_stage()
		elif event.keycode in [KEY_RIGHT,KEY_LEFT]:
			board.choose(1 if event.keycode==KEY_RIGHT else -1)
		elif event.keycode==KEY_SPACE:
			board.choose(0)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if is_instance_valid(_music):
		_music.stop()
		_music.queue_free()
		for frame in 6:
			await get_tree().process_frame
	get_tree().quit()


func _exit_tree() -> void:
	if is_instance_valid(_music):
		_music.stop()
	if is_instance_valid(net) and state!="error":
		net.leave()
