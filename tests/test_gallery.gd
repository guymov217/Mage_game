extends Node
## Real league handlers and one live courtyard, with an in-memory transport.
## No sockets, persisted account, matchmaking service or player profile.
const Feed := preload("res://scripts/duel/league/gallery_feed.gd")
const Client := preload("res://scripts/duel/league/gallery_client.gd")
const Board := preload("res://scripts/duel/league/gallery_board.gd")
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
		var keys := ["op","seq","session","arena","area","figures","round","clock","score","teams","coop"]
		t.check(packet.size()==keys.size() and packet.has_all(keys),"no names, profiles, drafts, command paths or handles")
		var pos := m.wizard(0).f.torso.global_position
		t.eq(packet.figures[0][0],Vector2(pos.x,pos.z).snappedf(0.02),"live horizontal position")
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
