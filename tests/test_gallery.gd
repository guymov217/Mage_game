extends Node
## Real league handlers, courtyard and market, with an in-memory transport.
## No sockets, persisted account, matchmaking service or player profile.
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Frame := Feed.Frame
const Client := preload("res://scripts/duel/league/gallery_client.gd")
const Board := preload("res://scripts/duel/league/gallery_board.gd")
const Stage := preload("res://scripts/duel/league/gallery_stage.gd")
const Server := preload("res://scripts/duel/league/league_server.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const WATCH := {"op":"watch","v":Feed.Maps.VERSION}
var t


class Mail extends Node:
	var sent := []
	var left := false

	func send_to(peer: int, kind: String, packet: Dictionary, reliable := true) -> void:
		sent.append({"peer":peer,"kind":kind,"packet":packet.duplicate(true),"reliable":reliable})

	func send_host(kind: String, packet: Dictionary) -> void:
		send_to(1,kind,packet)

	func leave() -> void:
		left = true


func _frame(seq := 1, size := 4) -> Dictionary:
	var score := []
	var figures := []
	for i in size:
		score.append(0)
		figures.append([Vector2(i,0),false,false,""])
	return {"op":"gallery","seq":seq,"session":12,"score":score,"figures":figures,"area":Rect2(-12,-10,24,20),
		"arena":"lake","round":1,"clock":9,"teams":false,"coop":false}


func test_gallery_is_opt_in_bounded_and_only_for_pending_peers() -> void:
	var box := Mail.new()
	var feed := Feed.new()
	var pending := {3:1,4:1,5:1,6:1,7:1}
	feed.request(box,pending,2,WATCH)
	t.check(box.sent.is_empty(),"must complete the transport handshake first")
	feed.request(box,pending,3,WATCH)
	t.check(feed.audience.is_empty() and box.sent.back().packet.op=="error","closed by default")
	feed.enabled = true
	feed.request(box,pending,4,{"op":"watch","v":Feed.Maps.VERSION-1})
	t.check(feed.audience.is_empty() and box.sent.back().packet.op=="error","protocol mismatch")
	for peer in [5,6]:
		feed.request(box,pending,peer,WATCH)
		t.check(not pending.has(peer) and box.sent.back().packet.op=="gallery_ready","admission consumes handshake")
	var count := box.sent.size()
	feed.request(box,pending,5,WATCH)
	t.eq(box.sent.size(),count,"one subscription per peer")
	feed.request(box,pending,7,WATCH)
	t.eq(feed.audience.keys(),[5,6],"two independent spectator slots")
	t.eq(box.sent.back().packet.op,"error","no silent overflow into a wizard seat")
	box.free()


func test_spectators_cannot_join_act_or_change_the_build_barrier() -> void:
	var host := Server.new()
	var box := Mail.new()
	host.net = box
	host.players = 4
	host.gallery.enabled = true
	host._joined(9,{})
	host._message("duel_in",WATCH,9)
	t.check(host.gallery.audience.has(9) and not host._pending.has(9),"observer admitted")
	for peer in [2,3,4,5]:
		host._joined(peer,{})
		host._message("duel_in",{"op":"identity","v":Server.PROTOCOL,"handle":"","players":4},peer)
	t.eq(host.line.entries.keys(),[2,3,4,5],"four wizard seats still available")
	host._message("duel_in",WATCH,2)
	t.eq(host.gallery.audience.keys(),[9],"active wizard cannot consume a gallery place")
	host.seats = [2,3,4,5]
	host.state = "build"
	host._session = 12
	host._ready_seats = {0:true,2:true}
	var pending := host._ready_seats.duplicate()
	box.sent.clear()
	for op in ["identity","join","ready","input","vote","ack","cancel","watch"]:
		host._message("duel_in",{"op":op,"session":12,"handle":"","v":Server.PROTOCOL,
			"players":4,"ranked":false,"party":true},9)
	t.check(box.sent.is_empty() and not host.profiles.has(9) and host._commands.is_empty(),"no seat, commands, or replies")
	t.eq(host._ready_seats,pending,"no spectator vote or ready signal")
	host._both({"op":"state"})
	var recipients := []
	for item: Dictionary in box.sent:
		recipients.append(item.peer)
	t.eq(recipients,[2,3,4,5],"per-seat traffic excludes the gallery")
	host._message("duel_leave",{},9)
	t.check(host.gallery.audience.is_empty() and host._gone.is_empty() and host.state=="build","departure cannot forfeit a player")
	t.eq(host._ready_seats,pending,"departure never releases the barrier")
	host.free()
	box.free()


func test_public_stream_has_real_positions_limited_fields_cadence_and_reliable_end() -> void:
	var m := Kit.start(self,{"probe":true})
	if not t.check(await Kit.fight(self,m),"live courtyard"):
		await Kit.close(self,m)
		return
	var box := Mail.new()
	var feed := Feed.new()
	feed.enabled = true
	var before := m.score.duplicate()
	feed.update(box,m,"courtyard",Time.get_ticks_msec(),12)
	t.check(box.sent.is_empty() and feed.serial==0,"no broadcast without observers")
	var pending := {14:1}
	feed.request(box,pending,14,WATCH)
	box.sent.clear()
	feed.flash(0,"fire")
	feed.flash(1,"unknown")
	var now := Time.get_ticks_msec()
	feed.update(box,m,"courtyard",now,12)
	feed.update(box,m,"courtyard",now+1,12)
	if t.eq(box.sent.size(),1,"only one frame inside the sample interval"):
		var packet: Dictionary = box.sent[0].packet
		t.check(box.sent[0].peer==14 and box.sent[0].kind=="duel_out" and not box.sent[0].reliable,"only to the viewer")
		t.check(Feed.valid(packet,0) and packet.session==12,"authority produces a readable frame for this session")
		var keys := ["op","seq","session","arena","area","figures","round","clock","score","teams","coop","scene"]
		t.check(packet.size()==keys.size() and packet.has_all(keys),"no names, profiles, drafts, command paths or handles")
		var pos := m.wizard(0).f.torso.global_position
		t.eq(packet.figures[0][0],Vector2(pos.x,pos.z).snappedf(0.02),"live horizontal position")
		var scene := Frame.read(packet.scene,2)
		t.check(absf(scene.poses[0].x-pos.y)<0.006,"real torso elevation to one centimetre")
		t.check(absf(angle_difference(scene.poses[0].y,m.wizard(0).face_yaw))<0.013,"real facing within half a step")
		t.eq(scene.cover.size(),m.court.columns.size()+m.court.low_walls.size()+m.court.screens.size(),"live intact courtyard cover")
		t.check(packet.figures[0][3]=="fire" and packet.figures[1][3]=="","only allowed school sparks")
		feed.update(box,m,"courtyard",now+1000,12)
		t.eq(box.sent.back().packet.figures[0][3],"","release flash expires")
		feed.finish(box,before,1,12,false,false)
		var end: Dictionary = box.sent.back().packet
		t.check(box.sent.back().reliable and Feed.valid(end,packet.seq) and end.winner==1,"ordered reliable verdict")
		t.check(end.size()==7 and end.has_all(["op","seq","score","winner","session","teams","coop"]) \
			and end.session==12 and not end.teams and not end.coop and feed.sparks.is_empty(),"minimal verdict clears sparks")
	t.eq(m.score,before,"feed never mutates the live score")
	box.free()
	await Kit.close(self,m)


func test_reject_stale_malformed_and_out_of_bounds_frames() -> void:
	for n in [2,3,4,6,8]:
		t.check(Feed.valid(_frame(7,n),6),"supports %d seats"%n)
	t.check(not Feed.valid(_frame(7),7) and not Feed.valid(_frame(6),7),"late and duplicate packets")
	for patch: Dictionary in [{"op":"state"},{"seq":2.5},{"session":"wrong"},{"session":-1},{"teams":true,"coop":true},{"score":[0,-1,0,0]},{"score":[1,2]},
		{"score":[0,0,0,1000]},{"area":Rect2(-1,-1,0,10)},{"clock":-1},{"arena":"missing"},
		{"round":100},{"teams":0},{"coop":1},{"figures":[]},{"winner":-3},{"winner":4}]:
		var packet := _frame()
		packet.merge(patch,true)
		t.check(not Feed.valid(packet,0),"malformed "+str(patch.keys()))
	for figure in [[Vector2(NAN,0),false,false,""],[Vector2(800,0),false,false,""],
		[Vector2.ZERO,false,false,"unknown"],[Vector2.ZERO,1,false,""],[Vector2.ZERO]]:
		var packet := _frame()
		packet.figures[0] = figure
		t.check(not Feed.valid(packet,0),"invalid marker")
	t.check(not Feed.valid(_frame(1,1),0) and not Feed.valid(_frame(1,9),0),"seat bounds")


func test_viewer_requests_only_once_and_never_sends_controls_or_saves() -> void:
	var before := Save.data.duplicate(true)
	var box := Mail.new()
	var view := Client.new()
	view.net = box
	view.board = Board.new()
	view.add_child(view.board)
	var hall := {"op":"hall","v":Feed.Maps.VERSION}
	view.receive("duel_out",hall,8)
	view.receive("duel_in",hall,1)
	view.receive("duel_out",{"op":"gallery_ready"},1)
	t.check(box.sent.is_empty() and view.state=="opening","only the authority can start the handshake")
	view.receive("duel_out",hall,1)
	view.receive("duel_out",hall,1)
	view.receive("duel_out",_frame(),1)
	t.check(view.state=="asked" and view.board.sheet.is_empty(),"wait for admission")
	t.check(box.sent.size()==1 and box.sent[0].packet==WATCH and box.sent[0].kind=="duel_in","no identity payload")
	view.receive("duel_out",{"op":"gallery_ready"},1)
	view.receive("duel_out",_frame(2),1)
	view.receive("duel_out",_frame(1),1)
	view.receive("duel_out",_frame(3),9)
	view.receive("duel_out",{"op":"gallery","seq":4},1)
	t.check(view.last==2 and view.events==1 and view.board.sheet.seq==2,"ignore reordering, foreign and malformed packets")
	var centre := view.board._point(Vector2.ZERO)
	var original := view.board._point(Vector2(3,0))
	for key in [KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		view._input(event)
		t.eq(view.board.selected,{KEY_LEFT:3,KEY_RIGHT:0,KEY_SPACE:-1}[key],"local spectator controls")
		if key==KEY_LEFT:
			t.eq(view.board._point(Vector2(3,0)),centre,"camera follows seat D")
		elif key==KEY_SPACE:
			t.eq(view.board._point(Vector2(3,0)),original,"Space restores the full map")
	view.receive("duel_out",{"op":"gallery","seq":5,"session":12,"teams":false,"coop":false,"winner":1,"score":[0,2,0,0]},1)
	view.receive("duel_out",_frame(4),1)
	t.check(view.board.status=="Winner" and view.board.leaders==[1] and view.events==0,"late frame cannot undo verdict")
	t.eq(box.sent.size(),1,"no input, queue or acknowledgement from the observer")
	t.eq(Save.data,before,"spectating has no local game progress")
	view._dropped()
	t.check(view.state=="done" and view.board.leaders==[1] and view.board.status=="Winner","closing the room keeps the verdict on screen")
	view.free()
	box.free()


func test_trails_reset_at_knockout_or_new_round_and_results_respect_mode() -> void:
	var board := Board.new()
	for i in 20:
		var data := _frame(i+1,6)
		data.teams = true
		data.figures[0][0] = Vector2(i*0.1,0)
		board.accept(data)
	t.eq(board.trails[0].size(),16,"bounded history")
	var knockout := _frame(21,6)
	knockout.teams = true
	knockout.figures[0][1] = true
	board.accept(knockout)
	t.eq(board.trails[0].size(),1,"no trail to a knocked out marker")
	board.verdict({"session":12,"teams":true,"coop":false,"score":[0,0,0,1,1,1],"winner":3})
	t.eq(board.leaders,[3,4,5],"trio win belongs to the entire team")
	var fresh := _frame(23)
	fresh.session = 13
	fresh.round = 2
	fresh.coop = true
	board.accept(fresh)
	t.check(board.leaders.is_empty() and board.trails[0].size()==1 and board.trails.size()==4,"new match clears old team and trail")
	for result in [0,-1,-2]:
		board.verdict({"session":13,"teams":false,"coop":true,"score":[1,1,1,1],"winner":result})
		t.eq(board.status,{0:"Victory",-1:"Defeat",-2:"Match cancelled"}[result],"co-op verdict")
	var next := _frame(24)
	next.session = 14
	board.accept(next)
	board.choose(1)
	var change := _frame(25)
	change.session = 15
	board.accept(change)
	t.check(board.selected==-1 and board.trails[0].size()==1,"same arena and round in a new session resets the view")
	board.verdict({"session":16,"teams":false,"coop":true,"score":[0,0],"winner":-1})
	t.check(board.sheet.is_empty() and board.trails.is_empty() and board.status=="Defeat","a later co-op verdict cannot reuse the preceding match")
	board.free()


func _scene(seats: int, props := 0, shots := 0) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(Frame.HEADER+seats*Frame.POSE+props*Frame.PROP+shots*Frame.SHOT)
	data.fill(0)
	data[0] = props
	data[1] = shots
	var at := Frame.HEADER
	for i in seats:
		data.encode_s16(at,150)
		data[at+2] = 64
		at += Frame.POSE
	for i in props:
		data[at+6] = 90
		data[at+7] = 13
		at += Frame.PROP
	for i in shots:
		data.encode_s16(at,100)
		data.encode_s16(at+6,100 if i==0 else 500)
		at += Frame.SHOT
	return data


func test_public_3d_data_fits_one_frame_and_invalid_counts_fail_closed() -> void:
	var data := _frame(42,8)
	data.arena = "bell_market"
	for fig: Array in data.figures:
		fig[3] = "telekinesis"
	var scene := _scene(8,Frame.MAX_COVER,Frame.MAX_SHOTS)
	data.scene = scene
	t.check(Feed.valid(data,0) and scene.size()==Frame.LIMIT,"largest allowed miniature")
	t.check(var_to_bytes(data).size()<=1200,"bounded gallery payload with eight seats and long school IDs")
	for bad in [null,{},PackedByteArray(),scene.slice(0,-1),_scene(7),_scene(8,Frame.MAX_COVER+1),_scene(8,0,Frame.MAX_SHOTS+1)]:
		data.scene = bad
		t.check(not Feed.valid(data,0),"reject invalid or truncated miniature")
	scene[-1] = Frame.SCHOOLS.size()
	data.scene = scene
	t.check(not Feed.valid(data,0),"unknown school index")
	data.scene = _scene(8,1)
	data.scene[-1] = 0
	t.check(not Feed.valid(data,0),"degenerate cover")
	data.erase("scene")
	t.check(Feed.valid(data,0),"map-only hosts remain readable")


func _key(view: Client, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	view._input(event)


func test_local_3d_camera_tracks_a_wizard_and_resets_without_gameplay() -> void:
	var box := Mail.new()
	var view := Client.new()
	view.state = "watching"
	view.net = box
	var board := Board.new()
	view.board = board
	view.add_child(board)
	add_child(view)
	view.receive("duel_out",_frame(),1)
	_key(view,KEY_C)
	t.check(board.stage==null,"a legacy frame keeps the 2D map")
	var frame := _frame(2)
	frame.scene = _scene(4,1,2)
	frame.figures[0] = [Vector2.ZERO,false,true,"fire"]
	view.receive("duel_out",frame,1)
	t.check(board.stage==null,"the 3D viewport is opt-in")
	_key(view,KEY_C)
	var stage := board.stage
	t.check(stage.own_world_3d and stage.actors.size()==4 and stage.selected==-1,"independent wide camera")
	t.check(stage.find_children("*","CollisionObject3D",true,false).is_empty(),"no extra simulation")
	var a: Dictionary = stage.actors[0]
	t.check(a.ward.visible and a.spark.visible and not a.fallen.visible,"visible ward and release")
	t.check(stage.cover.get_child_count()>0 and stage.shots.size()==2,"pillar, bolt and live beam")
	_key(view,KEY_RIGHT)
	t.check(stage.selected==0 and stage.eye.projection==Camera3D.PROJECTION_PERSPECTIVE,"follow uses the wizard camera")
	var origin := stage.eye.position
	var move := _frame(3)
	move.scene = _scene(4)
	move.figures[0][0] = Vector2(2,0)
	view.receive("duel_out",move,1)
	stage._process(Feed.PERIOD*0.5)
	t.check(is_equal_approx(a.root.position.x,1.0) and stage.eye.position!=origin,"halfway between server samples")
	t.check(stage.cover.get_child_count()==0 and not stage.shots[0].visible,"destroyed cover and finished shots disappear")
	var ko := _frame(4)
	ko.scene = _scene(4)
	ko.figures[0] = [Vector2(9,0),true,false,""]
	view.receive("duel_out",ko,1)
	t.check(a.fallen.visible and not a.robe.visible and a.root.position.x==9,"knockout never drags a live wizard across the court")
	_key(view,KEY_SPACE)
	t.check(stage.selected==-1 and stage.eye.projection==Camera3D.PROJECTION_ORTHOGONAL,"Space restores the wide model")
	_key(view,KEY_C)
	t.check(board.stage==null and board.sheet.seq==4,"return to live map without reconnecting")
	_key(view,KEY_C)
	_key(view,KEY_LEFT)
	var next := _frame(5,6)
	next.teams = true
	next.session = 13
	next.scene = _scene(6)
	view.receive("duel_out",next,1)
	t.check(board.stage.actors.size()==6 and board.stage.selected==-1,"new team roster has no stale focus")
	view.receive("duel_out",{"op":"gallery","seq":6,"session":13,"score":[1,1,1,0,0,0],"winner":0,"teams":true,"coop":false},1)
	t.check(board.stage==null and board.leaders==[0,1,2],"verdict returns to the correct team scoreboard")
	t.check(box.sent.is_empty(),"all camera changes stay local")
	view.free()
	box.free()


func _fronts(market: Node3D) -> Array:
	var seen := []
	for i in 4:
		var masonry := market.get_node_or_null("Facade%d_0"%i) as MultiMeshInstance3D
		if masonry!=null and masonry.visible and masonry.multimesh.instance_count>0:
			seen.append(i)
	return seen


func test_three_friends_see_actual_market_scenery_and_only_live_cover() -> void:
	var m := Kit.start(self,{"mode":"net","arena":"bell_market","party":true,"players":3,
		"dedicated":true,"local_slot":1,"probe":true})
	m._fight()
	await Kit.steps(self,4)
	var host := Mail.new()
	var feed := Feed.new()
	feed.enabled = true
	feed.request(host,{8:1},8,WATCH)
	var now := Time.get_ticks_msec()
	feed.update(host,m,"bell_market",now,12)
	var frame: Dictionary = host.sent.back().packet
	t.check(Feed.valid(frame,0) and var_to_bytes(frame).size()<=1200,"same compact public sample")
	var props: Array = Frame.read(frame.scene,3).cover
	t.eq(props.size(),6,"three walls and three wooden screens")
	var count := Breakable.all.size()
	var box := Mail.new()
	var view := Client.new()
	view.state = "watching"
	view.net = box
	var board := Board.new()
	view.board = board
	view.add_child(board)
	add_child(view)
	view.receive("duel_out",frame,1)
	t.check(board.stage==null,"market opens on the map")
	_key(view,KEY_C)
	var stage := board.stage
	if t.check(stage!=null and stage.market!=null,"three-player Bell Market selected"):
		var market := stage.market
		t.check(stage.own_world_3d and market.get_world_3d()!=m.court.get_world_3d(),"private viewing world")
		t.check(market.has_node("Flagstones") and market.has_node("Moon") and not market.is_processing(),"paving, moon, static carillons")
		t.eq(_fronts(market),[2,3],"wide camera sees the two far elevations")
		t.check(stage.find_children("*","CollisionObject3D",true,false).is_empty(),"no physics bodies or areas")
		t.check(DuelMatch.current==m and Breakable.all.size()==count,"no second duel or extra cover in the registry")
		if t.eq(stage.cover.get_child_count(),6,"one model for each reported piece"):
			for i in props.size():
				var piece := stage.cover.get_child(i) as Node3D
				var model := "ac_low_wall" if i<3 else "ac_wood_screen"
				var mesh := piece is MeshInstance3D or not piece.find_children("*","MeshInstance3D",true,false).is_empty()
				t.check(String(piece.name).begins_with(model) and mesh,
					"known voxel art for %s"%model)
				t.check(piece.position.is_equal_approx(props[i][0]) and absf(angle_difference(piece.rotation.y,props[i][1]))<0.001,
					"reported placement and rotation")
		m.court.screens[0].away()
		feed.update(host,m,"bell_market",now+200,12)
		var remaining: Dictionary = host.sent.back().packet
		view.receive("duel_out",remaining,1)
		t.check(board.stage==stage and stage.market==market and stage.cover.get_child_count()==5,"remove broken screen, keep scenery")
		_key(view,KEY_RIGHT)
		# A follow camera behind the south gate must see through that
		# facade. Move to the centre and all four fronts return.
		var edge := remaining.duplicate(true)
		edge.seq += 1
		edge.figures[0][0] = Vector2(0,13)
		edge.scene[Frame.HEADER+2] = 128
		view.receive("duel_out",edge,1)
		stage._process(Feed.PERIOD)
		t.check(stage.eye.position.z>14 and stage.selected==0,"follow crosses the south wall")
		t.eq(_fronts(market),[1,2,3],"only the obstructing frontage is hidden")
		var centre := edge.duplicate(true)
		centre.seq += 1
		centre.figures[0][0] = Vector2.ZERO
		view.receive("duel_out",centre,1)
		stage._process(Feed.PERIOD)
		t.eq(_fronts(market),[0,1,2,3],"restore all four fronts inside the square")
		_key(view,KEY_SPACE)
		t.eq(_fronts(market),[2,3],"restore the wide sightline")
		var fresh := centre.duplicate(true)
		fresh.seq += 1
		fresh.round += 1
		view.receive("duel_out",fresh,1)
		t.check(board.stage!=stage and board.stage.market!=market and stage.is_queued_for_deletion(),"new round replaces the scenery")
		_key(view,KEY_C)
		t.check(board.stage==null and board.sheet.seq==fresh.seq,"map retains the latest sample")
		_key(view,KEY_C)
		var last := board.stage
		view._dropped()
		t.check(board.stage==null and last.is_queued_for_deletion() and box.left,"disconnect retires the viewport")
		await Kit.steps(self,3)
		t.check(not is_instance_valid(market) and not is_instance_valid(last),"no stale scene after leaving")
	t.check(box.sent.is_empty(),"no camera or scenery messages")
	view.free()
	box.free()
	host.free()
	await Kit.close(self,m)


func test_unrecognised_market_layouts_keep_the_miniature_or_map() -> void:
	var board := Board.new()
	add_child(board)
	var side := float(Tuning.arr("relics.side_m")[1])
	var square := Rect2(-Vector2.ONE*side*0.5,Vector2.ONE*side)
	for i in 5:
		var seats := 4 if i==0 else 3
		var frame := _frame(i+1,seats)
		frame.arena = "lake" if i==1 else "bell_market"
		frame.area = square
		if i==2:
			frame.area.position.x += 1.0
		frame.coop = i==3
		frame.scene = _scene(seats,1)
		board.accept(frame)
		if i==0:
			board.toggle_stage()
		t.eq(board.stage.market!=null,i==4,"restrict the art to the centred three-player friends square")
		t.eq(board.stage.cover.get_child_count(),2,"unrecognised pillar uses the ordinary model and cap")
	var classic := board.sheet.duplicate(true)
	classic.erase("scene")
	classic.seq += 1
	board.accept(classic)
	board.toggle_stage()
	t.check(board.stage==null,"legacy market frame falls back to the map and stays there")
	board.free()


func test_bell_overlay_is_optional_bounded_and_market_only() -> void:
	var packet := _frame(1,3)
	var side := float(Tuning.arr("relics.side_m")[1])
	packet.area = Rect2(-Vector2.ONE*side*0.5,Vector2.ONE*side)
	packet.arena = "bell_market"
	packet.scene = _scene(3,Frame.MAX_COVER,Frame.MAX_SHOTS)
	t.check(Feed.valid(packet,0),"old three-seat scene needs no bell field")
	var scene: PackedByteArray = packet.scene.duplicate()
	for bad in [null,1,[0,1,2],PackedByteArray([1,2]),PackedByteArray([0,1,2,0]),PackedByteArray([3,0,0])]:
		packet.bells = bad
		t.check(not Feed.valid(packet,0),"reject invalid bell type, count or state")
	packet.bells = PackedByteArray([0,1,2])
	var wire := var_to_bytes(packet)
	var parsed: Dictionary = bytes_to_var(wire)
	t.check(Feed.valid(parsed,0) and wire.size()<=1200 and parsed.scene==scene,"same miniature format and packet budget")
	for patch: Dictionary in [{"arena":"lake"},{"coop":true},{"area":Rect2(-13,-14,28,28)},{"winner":0}]:
		var bad := packet.duplicate(true)
		bad.merge(patch,true)
		t.check(not Feed.valid(bad,0),"no bells on other maps, modes, layouts or verdicts")
	var four := _frame(2,4)
	four.arena = packet.arena
	four.area = packet.area
	four.scene = _scene(4)
	four.bells = packet.bells
	t.check(not Feed.valid(four,0),"no three-seat indicator on a different roster")
	packet.erase("scene")
	t.check(not Feed.valid(packet,0),"no detached bell sample")
	packet.erase("bells")
	t.check(Feed.valid(packet,0),"map-only hosts still work")


func test_bell_warning_follows_the_authority_then_clears_on_both_views() -> void:
	var m := Kit.start(self,{"mode":"net","arena":"bell_market","party":true,"players":3,
		"dedicated":true,"local_slot":1,"probe":true})
	m._fight()
	await Kit.steps(self,4)
	var host := Mail.new()
	var feed := Feed.new()
	feed.enabled = true
	feed.request(host,{8:1},8,WATCH)
	var now := Time.get_ticks_msec()
	var relics: Variant = m.court.relics
	var bell: Dictionary = relics.props[0]
	feed.update(host,m,"bell_market",now,12)
	var quiet: Dictionary = host.sent.back().packet
	t.eq(quiet.get("bells"),PackedByteArray([0,0,0]),"three visible pedestals")
	t.check(relics.contact(bell.body,"fire",1) and relics.contact(relics.props[1].body,"water",2),"ring and water an unrelated seed")
	feed.update(host,m,"bell_market",now+200,12)
	var armed: Dictionary = host.sent.back().packet
	var fields := ["op","seq","session","arena","area","figures","round","clock","score","teams","coop","scene","bells"]
	t.check(armed.size()==fields.size() and armed.has_all(fields) and Feed.valid(armed,0),"only one public extension")
	var view := Client.new()
	var box := Mail.new()
	view.state = "watching"
	view.net = box
	var board := Board.new()
	view.board = board
	view.add_child(board)
	add_child(view)
	view.receive("duel_out",armed,1)
	t.eq(board.bell_states,PackedByteArray([1,0,0]),"late viewer sees the live map warning without a previous sample")
	_key(view,KEY_C)
	var stage := board.stage
	if t.check(stage!=null and stage.bells.size()==3,"three public bell models"):
		for i in 3:
			var pos: Vector3 = relics.props[i*3].foot
			t.check(stage.bells[i].position.distance_to(pos)<0.01 and Feed.bell_at(i).distance_to(Vector2(pos.x,pos.z))<0.01,
				"same position on the map, in 3D and in the actual market")
			t.check(stage.bells[i].visible and stage.warnings[i].visible==(i==0),"only the ringing bell has a halo")
		t.check(stage.find_children("*","CollisionObject3D",true,false).is_empty(),"bell visuals are inert")
		t.check(relics.contact(bell.body,"water",2),"water cancels the warning")
		feed.update(host,m,"bell_market",now+400,12)
		view.receive("duel_out",host.sent.back().packet,1)
		view.receive("duel_out",armed,1)
		t.check(board.bell_states==quiet.bells and stage.bells[0].visible and not stage.warnings[0].visible,
			"late active packet cannot undo a cancellation")
		await Kit.steps(self,3)
		t.check(relics.contact(bell.body,"earth",2),"another wizard lights the bell later")
		feed.update(host,m,"bell_market",now+600,12)
		var again: Dictionary = host.sent.back().packet
		view.receive("duel_out",again,1)
		t.check(again.bells==armed.bells and stage.warnings[0].visible,"owner, school and deadline do not change the public signal")
		board.last -= 600
		board._process(0.05)
		t.check(board.bell_states.is_empty() and not stage.bells[0].visible and not stage.warnings[0].visible,"stalled stream hides old warnings")
		m.clock = float(bell.due)+0.01
		await Kit.steps(self,4)
		feed.update(host,m,"bell_market",now+800,12)
		var spent: Dictionary = host.sent.back().packet
		view.receive("duel_out",spent,1)
		t.check(view.bell_discharged, "accepted warning followed by discharge")
		t.check(board.bell_states==PackedByteArray([2,0,0]) and not stage.bells[0].visible and stage.bells[1].visible,
			"next complete sample removes only the spent bell")
		var legacy := spent.duplicate(true)
		legacy.erase("bells")
		legacy.seq += 1
		view.receive("duel_out",legacy,1)
		t.eq(view.bell_samples,4,"count only validated, fresh samples carrying bell data")
		t.eq(view.events,5,"a legacy sample is still a playable frame")
		t.check(board.stage==stage and board.bell_states.is_empty() and not stage.bells[1].visible,
			"an older host shows scenery without guessing street fixtures")
	t.check(box.sent.is_empty(),"spectators send nothing to the referee")
	view.free()
	box.free()
	host.free()
	await Kit.close(self,m)


func test_short_and_team_markets_match_the_built_court() -> void:
	await _crowd(4,false,false)
	await _crowd(4,true,false)
	await _crowd(6,true,false)


func test_every_open_market_matches_the_built_court() -> void:
	for seats in range(4,9):
		await _crowd(seats,false,true)


## A doubles seat swap does not change the order of the bell objects.
## Compare both displayed layouts with the real props, not with a second
## copy of the same angular formula. Ring the last bell, not just index 0.
func _crowd(seats: int, teams: bool, opened: bool) -> void:
	var label := "%d %s" % [seats,"open" if opened else ("teams" if teams else "short")]
	var m := Kit.start(self,{"mode":"net","arena":"bell_market","party":true,"players":seats,
		"teams":teams,"open_arena":opened,"dedicated":true,"local_slot":1,"probe":true})
	m._fight()
	await Kit.steps(self,4)
	if not t.check(m.score.size()==seats and m.opts.teams==teams and m.opts.open_arena==opened,"real room "+label):
		await Kit.close(self,m)
		return
	var bells := []
	for prop: Dictionary in m.court.relics.props:
		if prop.kind=="bell":
			bells.append(prop)
	if not t.eq(bells.size(),seats,"one real pedestal per approach "+label):
		await Kit.close(self,m)
		return
	t.check(m.court.relics.contact(bells.back().body,"fire",0),"arm the last bell "+label)
	var host := Mail.new()
	var feed := Feed.new()
	feed.enabled = true
	feed.request(host,{9:1},9,WATCH)
	var now := Time.get_ticks_msec()
	feed.update(host,m,"bell_market",now,7)
	var wire := var_to_bytes(host.sent.back().packet)
	var frame: Dictionary = bytes_to_var(wire)
	var states := PackedByteArray()
	states.resize(seats)
	states.fill(Feed.Bell.QUIET)
	states[seats-1] = Feed.Bell.WARNING
	if not t.check(Feed.valid(frame,0) and frame.get("chimes")==states and not frame.has("bells") \
			and wire.size()<=1200 and frame.size()==13,"one compact public field "+label):
		host.free()
		await Kit.close(self,m)
		return
	var board := Board.new()
	add_child(board)
	board.accept(frame)
	t.eq(board.bell_states,states,"last public warning on map "+label)
	board.toggle_stage()
	var stage := board.stage
	if t.check(stage!=null and stage.market!=null and stage.bells.size()==seats,"market selected "+label):
		t.check(stage.own_world_3d and stage.find_children("*","CollisionObject3D",true,false).is_empty(),"visual-only market "+label)
		var tiles := stage.market.get_node("Flagstones") as MeshInstance3D
		t.eq((tiles.mesh as PlaneMesh).size,frame.area.size+Vector2(9,9),"paving spans the actual square "+label)
		t.check(_inside_market_camera(stage,frame.area),"all four corners and both distant belfries fit "+label)
		t.eq(_fronts(stage.market),[2,3],"far elevations "+label)
		for i in seats:
			var foot: Vector3 = bells[i].foot
			t.check(board.pedestals[i].distance_to(Vector2(foot.x,foot.z))<0.01 \
				and stage.bells[i].position.distance_to(foot)<0.01 and stage.warnings[i].visible==(i==seats-1),
				"map, miniature and active prop agree %d "%i+label)
		var props: Array = Frame.read(frame.scene,seats).cover
		var actual: Array = m.court.low_walls + m.court.screens
		if t.check(props.size()==2*seats and actual.size()==props.size() and stage.cover.get_child_count()==props.size(),
				"every actual wall and screen "+label):
			for i in props.size():
				var obj := stage.cover.get_child(i) as Node3D
				var collider: CollisionShape3D = actual[i].whole_shape
				t.check(obj.position.distance_to(collider.global_position.slide(Vector3.UP))<0.01 \
					and absf(angle_difference(obj.rotation.y,collider.global_rotation.y))<0.013,
					"live cover placement %d "%i+label)
		board.choose(-1)
		t.check(stage.selected==seats-1 and stage.eye.projection==Camera3D.PROJECTION_PERSPECTIVE,"follow the last seat "+label)
		board.choose(0)
		t.check(_inside_market_camera(stage,frame.area),"return to the full square "+label)
		m.court.screens.back().away()
		t.check(m.court.relics.contact(bells.back().body,"water",1),"cancel last warning "+label)
		feed.update(host,m,"bell_market",now+200,7)
		board.accept(host.sent.back().packet)
		t.check(board.stage==stage and stage.cover.get_child_count()==2*seats-1 and not stage.warnings.back().visible,
			"remove just the broken cover and clear the signal "+label)
		if opened and seats==4:
			# Unlike a short round, the open market restores spent props.
			# Only the authority advances that clock. A spectator just sees
			# two full snapshots before and after the pedestal is clear.
			var relics: Variant = m.court.relics
			var bell: Dictionary = bells.back()
			t.check(relics.contact(bell.body,"earth",2),"ring again after cancellation")
			m.clock = float(bell.due)+0.01
			relics.advance()
			feed.update(host,m,"bell_market",now+400,7)
			board.accept(host.sent.back().packet)
			t.check(board.bell_states[3]==Feed.Bell.SPENT and not stage.bells[3].visible,"open discharge")
			m.clock = float(bell.due)+0.01
			relics.advance()
			feed.update(host,m,"bell_market",now+600,7)
			board.accept(host.sent.back().packet)
			t.check(board.bell_states[3]==Feed.Bell.QUIET and stage.bells[3].visible and not stage.warnings[3].visible,"open pedestal restored")
		# If even one street prop no longer matches, keep the real cover
		# sample but omit every indicator rather than guessing its owner.
		var last_bell: StaticBody3D = bells.back().body
		last_bell.position += Vector3.RIGHT
		feed.update(host,m,"bell_market",now+800,7)
		var omitted: Dictionary = host.sent.back().packet
		board.accept(omitted)
		t.check(Feed.valid(omitted,frame.seq) and not omitted.has("chimes") and board.bell_states.is_empty() \
			and not stage.bells[0].visible and stage.market!=null,"unconfirmed layout or older sender "+label)
	board.free()
	host.free()
	await Kit.close(self,m)


func _inside_market_camera(stage: Stage, area: Rect2) -> bool:
	if stage.eye.projection!=Camera3D.PROJECTION_ORTHOGONAL:
		return false
	var edge := area.size.x*0.5
	# Include the model's rim, then check both tower crowns, not just
	# the four playable floor corners. Camera3D keeps vertical size.
	var samples := [Vector3(0,16.9,-edge-2.4),Vector3(-edge-2.4,16.9,0)]
	for x: float in [-1.0,1.0]:
		for z: float in [-1.0,1.0]:
			samples.append(Vector3(x*(edge+4.65),-1.23,z*(edge+4.65)))
			samples.append(Vector3(x*edge,0,z*edge))
	var height := stage.eye.size*0.5
	var width := height*float(stage.size.x)/stage.size.y
	for point: Vector3 in samples:
		var p := stage.eye.to_local(point)
		if absf(p.x)>width or absf(p.y)>height or -p.z<stage.eye.near or -p.z>stage.eye.far:
			return false
	return true


func test_crowd_packet_budget_and_wrong_layout_rejections() -> void:
	var p := _frame(3,8)
	p.arena = "bell_market"
	p.area = Rect2(-24,-24,48,48)
	p.scene = _scene(8,16,Frame.MAX_SHOTS)
	p.chimes = PackedByteArray([1,0,2,1,1,2,0,1])
	for fig: Array in p.figures:
		fig[3] = "telekinesis"
	var bytes := var_to_bytes(p).size()
	t.check(Feed.valid(p,0) and bytes<=1200,"eight long school names, 16 screens and walls, eight shots, eight chimes (%d bytes)"%bytes)
	for patch: Dictionary in [{"area":Rect2(-24,-23,48,48)},{"area":Rect2(-18,-18,36,36)},{"scene":_scene(8,17)},
			{"coop":true},{"teams":true},{"arena":"lake"},{"winner":2},{"bells":p.chimes},{"chimes":[0,0,0,0,0,0,0,0]},
			{"chimes":PackedByteArray([0,0,0,0])},{"chimes":PackedByteArray([0,0,0,0,0,0,0,3])}]:
		var bad := p.duplicate(true)
		bad.merge(patch,true)
		t.check(not Feed.valid(bad,0),"reject ambiguous crowd data")
	p.erase("scene")
	t.check(not Feed.valid(p,0),"no detached crowd signal")
	var square := Rect2(-15,-15,30,30)
	for mode: Array in [[4,true,true],[4,false,true],[3,false,false],[6,true,false],[2,false,false]]:
		t.eq(Feed.market_layout("bell_market",square,mode[0],mode[1],false).size()==4,mode[2],"small square requires four seats")
	for mode: Array in [[4,true],[6,true],[3,false]]:
		t.check(Feed.market_layout("bell_market",Rect2(-24,-24,48,48),mode[0],mode[1],false).is_empty(),"no team or triangle in open square")
	t.check(Feed.market_layout("bell_market",Rect2(-18,-18,36,36),6,false,false).is_empty(),"six seats require teams or the open map")


func test_four_seats_rebuild_across_the_two_market_sizes() -> void:
	var box := Mail.new()
	var view := Client.new()
	view.state = "watching"
	view.net = box
	var board := Board.new()
	view.board = board
	view.add_child(board)
	add_child(view)
	var short := _frame(1,4)
	short.arena = "bell_market"
	short.area = Rect2(-15,-15,30,30)
	short.scene = _scene(4)
	short.chimes = PackedByteArray([1,0,0,0])
	view.receive("duel_out",short,1)
	_key(view,KEY_C)
	var stage := board.stage
	if t.check(stage!=null and stage.bells.size()==4 and view.bell_warned,"new field reaches the actual observer"):
		var spent := short.duplicate(true)
		spent.seq = 2
		spent.chimes = PackedByteArray([2,0,0,0])
		view.receive("duel_out",spent,1)
		view.receive("duel_out",short,1)
		t.check(view.bell_discharged and view.bell_samples==2 and not stage.bells[0].visible,"ignore stale packets after discharge")
		var wide := short.duplicate(true)
		wide.seq = 3
		wide.session += 1
		wide.area = Rect2(-24,-24,48,48)
		wide.erase("chimes")
		view.receive("duel_out",wide,1)
		var next := board.stage
		if t.check(next!=null and next!=stage and next.market!=null and stage.is_queued_for_deletion(),"same roster, new square"):
			t.check(next.bells.is_empty() and board.bell_states.is_empty() and view.bell_samples==2,"AU host has scenery without inferred bells")
			wide = wide.duplicate(true)
			wide.seq = 4
			wide.chimes = PackedByteArray([0,0,1,0])
			view.receive("duel_out",wide,1)
			t.check(next.bells.size()==4 and next.warnings[2].visible and next.pedestals==board.pedestals \
				and next.pedestals[0].distance_to(stage.pedestals[0])>1.0,"both views use the open ring")
			board.last -= 600
			board._process(0.05)
			t.check(board.bell_states.is_empty() and not next.bells[2].visible,"clear the stale open warning")
	t.check(box.sent.is_empty(),"no requests or room commands while switching layouts")
	view.free()
	box.free()
