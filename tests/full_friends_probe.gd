extends "res://tests/friends_probe.gd"
## An independent Godot process for every full replica, plus a separate referee.
## The parent scenario supplies the real commands, scripted KOs and verdict checks.
## Wait outside the network session until the launcher has booted every player.
var _peer := 0
var _roster: Array = []
var _poses := {}
var _last_seq := -1
var _score: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var root := OS.get_environment("ORDAN_LEAGUE_PROBE_DIR").replace("\\","/").simplify_path()
	var user := OS.get_user_data_dir().replace("\\","/").simplify_path()
	if args.size()!=4 or args[0]!="--probe" or args[1]!="full_friends_probe" \
			or args[2] not in ["server","alice","bob","cara","dan","eve","finn","gia","hugo"] \
			or not root.is_absolute_path() or not root.get_file().begins_with("run-") \
			or not user.to_lower().begins_with(root.path_join(args[2]).to_lower()+"/") \
			or OS.get_environment("ORDAN_PROBE_LEAN")!="0" or DisplayServer.get_name()!="headless" \
			or Save.path != "user://test_save_%d.json" % OS.get_process_id():
		printerr("Use tools/full_friends.py with a disposable profile")
		get_tree().quit(2)
		return
	var signal_file := root.path_join(args[2]).path_join("start")
	var until := Time.get_ticks_msec()+900000
	print("FULL_READY ",args[2]," ",OS.get_process_id())
	while not FileAccess.file_exists(signal_file):
		if Time.get_ticks_msec() >= until:
			get_tree().quit(2)
			return
		await get_tree().create_timer(0.15).timeout
	super._ready()


func _physics_process(dt: float) -> void:
	if not done_testing and actor != null and actor.state=="play" and is_instance_valid(actor.m):
		var m: DuelMatch = actor.m
		if not m._building and m.phase=="fight" and actor._seq > _last_seq:
			_last_seq = actor._seq
			var net := get_node("/root/Net")
			if net.transport != "enet" or not net.active() or lean:
				_finish(false,"expected an active full ENet peer")
				return
			_peer = net.my_id()
			# A lobby token or a decoded pose alone cannot pass. All player
			# bodies must actually exist in the local scene on distinct frames.
			if m.court.wizards.size()==count and _bodies(m):
				var round_key := str(m.round_i)
				_poses[round_key] = int(_poses.get(round_key,0))+1
				if role=="server" and _roster.is_empty():
					_roster = actor.seats.duplicate()
	super._physics_process(dt)


func _bodies(m: DuelMatch) -> bool:
	for slot in count:
		var wizard := m.wizard(slot)
		if not is_instance_valid(wizard) or not is_instance_valid(wizard.f) \
				or not is_instance_valid(wizard.f.torso) or not wizard.f.torso.is_inside_tree():
			return false
	return true


func _finish(ok: bool, reason: String) -> void:
	if done_testing:
		return
	if role!="server" and actor!=null and actor.state=="result":
		_score = actor.last_result.get("score",[])
	print("FULL_EVIDENCE ",JSON.stringify({"role":role,"pid":OS.get_process_id(),"peer":_peer,
		"roster":_roster,"poses":_poses,"players":count,"score":_score}))
	super._finish(ok,reason)
