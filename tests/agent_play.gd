extends Node
## Manual QA transport only. No scene traversal, reading state or choosing
## actions. Game entry is the ordinary boot path. One command is an atomic
## batch of hardware-like input samples, followed by one viewport picture.
const DEVICE := preload("res://tests/agent_play_device.gd")
const MAX_BYTES := 16384
const INACTIVE_MS := 900000
const STEPS := 10000
var _device: DEVICE
var _dir: DirAccess
var _folder := ""
var _frame_id := -1
var _serial := 0
var _closing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_device = get_node_or_null("/root/AgentDevices") as DEVICE
	if not _isolated():
		get_tree().quit(2)
		return
	# Native events must not reach menus or the game. All player events go
	# to the viewport directly, never to Input.parse_input_event or the OS.
	if not DisplayServer.has_method("window_set_input_event_callback"):
		get_tree().quit(2)
		return
	DisplayServer.call("window_set_input_event_callback", _discard, get_window().get_window_id())
	get_tree().node_added.connect(_device_clock)
	get_tree().physics_frame.connect(_pump)
	_device.schedule([["wait", 48]])
	get_parent().call("_academy", false, "boot")


func _isolated() -> bool:
	if not is_instance_valid(_device) or OS.get_cmdline_user_args() != PackedStringArray(["--probe","agent_play"]):
		return false
	if DisplayServer.get_name() == "headless" or Engine.physics_ticks_per_second != 120:
		return false
	if not OS.get_environment("ORDAN_DUEL_ADDRESS").is_empty() or not OS.get_environment("ORDAN_QA_CAPTURE").is_empty():
		return false
	var root := OS.get_environment("ORDAN_PLAY_LAB").replace("\\","/").simplify_path()
	var profile := OS.get_environment("ORDAN_PLAY_HOME").replace("\\","/").simplify_path()
	_folder = OS.get_environment("ORDAN_PLAY_BOARD").replace("\\","/").simplify_path()
	if not root.is_absolute_path() or not profile.begins_with(root + "/private/agent-"):
		return false
	for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
		if OS.get_environment(key).replace("\\","/").simplify_path() != profile:
			return false
	if not OS.get_user_data_dir().replace("\\","/").simplify_path().begins_with(profile + "/"):
		return false
	if Save.path != "user://test_save_%d.json" % OS.get_process_id() or _folder.get_base_dir() != root + "/boards":
		return false
	if not FileAccess.file_exists("res://.blind-qa") or not _folder.get_file().is_valid_identifier():
		return false
	_dir = DirAccess.open(_folder)
	return _dir != null and not _dir.file_exists("status.json")


func _discard(_event: InputEvent) -> void:
	pass


# Both controllers already expose the deterministic sample clock. The
# deferred assignment also covers the book's preview changing it on open.
func _device_clock(node: Node) -> void:
	if node is CasterInput or node is MagisterCam:
		node.set("frame_clock", true)
		node.set_deferred("frame_clock", true)


# Always create fresh output files, never truncate through an existing link.
func _fresh(file_name: String) -> bool:
	if _dir.is_link(file_name) or _dir.dir_exists(file_name):
		return false
	for _attempt in 5:
		if not _dir.file_exists(file_name) or _dir.remove(file_name) == OK:
			return true
		OS.delay_msec(5)
	return false


func _status(state: String) -> bool:
	if not _fresh("status.json"):
		return false
	var file := FileAccess.open(_folder.path_join("status.json"), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"step":_serial, "status":state}))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok


func _picture() -> bool:
	var name_png := "frame%d.png" % (_serial % 2)
	if not _fresh(name_png):
		return false
	var viewport := get_viewport()
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != Vector2i(DEVICE.SIZE):
		return false
	return image.save_png(_folder.path_join(name_png)) == OK


func _quit(state: String, code: int) -> void:
	_closing = true
	_status(state)
	get_tree().quit(code)


func _pump() -> void:
	var frame := Engine.get_process_frames()
	if _closing or _frame_id == frame:
		return
	_frame_id = frame
	if _device.idle():
		if not _picture() or not _status("ready"):
			_quit("unavailable", 2)
			return
		_wait_for_command()
	if not _closing:
		_device.tick()


# Block before the next gameplay tick, including PROCESS_MODE_ALWAYS UI
# and paused overlays. No time scale or gameplay pause flag is changed.
# Poll the display to keep the window responsive during long decisions.
func _wait_for_command() -> void:
	var deadline := Time.get_ticks_msec() + INACTIVE_MS
	while not _dir.file_exists("next.json"):
		if Time.get_ticks_msec() >= deadline or _serial >= STEPS:
			_quit("expired", 0)
			return
		DisplayServer.process_events()
		OS.delay_msec(25)
	if _dir.is_link("next.json"):
		_quit("invalid", 2)
		return
	var file := FileAccess.open(_folder.path_join("next.json"), FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		_quit("invalid", 2)
		return
	var json := JSON.new()
	var error := json.parse(file.get_as_text())
	file.close()
	if _dir.remove("next.json") != OK:
		_quit("invalid", 2)
		return
	_serial += 1
	if error != OK or not json.data is Dictionary:
		_quit("invalid", 2)
		return
	var packet: Dictionary = json.data
	if packet.size() != 2 or not packet.has("step") or not packet.has("actions") \
			or not DEVICE._number(packet.step, _serial, _serial):
		_quit("invalid", 2)
		return
	if packet.actions is Array and packet.actions.is_empty():
		_quit("closed", 0)
		return
	if not _device.schedule(packet.actions):
		_quit("invalid", 2)


func _exit_tree() -> void:
	if not _closing and _dir != null:
		_status("closed")
