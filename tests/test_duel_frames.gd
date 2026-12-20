extends Node
## Net is opt-in. A later pose replaces an incomplete older one.
const Frames = preload("res://scripts/duel/duel_frames.gd")
var t


func test_partial_late_and_duplicate_fragments() -> void:
	var r := Frames.new()
	var samples := PackedFloat32Array()
	samples.resize(800)
	var d := {"round": 1, "seq": 3, "samples": samples}
	var a := Frames.split(d)
	d.seq += 1
	var b := Frames.split(d)
	t.check(a.size() >= 3, "more than a datagram")
	for packet: Dictionary in b:
		t.check(var_to_bytes(packet).size() < 1240, "room for ENet and RPC overhead")
	t.check(r.accept(a[0]).is_empty(), "partial update")
	t.check(r.accept(b[0]).is_empty(), "newer update")
	t.check(r.accept(a[1]).is_empty(), "ignore late packet")
	t.check(r.accept(b[0]).is_empty(), "ignore duplicate packet")
	for j in range(b.size()-1, 1, -1):
		t.check(r.accept(b[j]).is_empty(), "buffer out of order")
	t.eq(r.accept(b[1]), d, "delivers only the complete frame")
	t.check(r.accept(b[1]).is_empty(), "commit at most once")


func test_invalid_chunks_are_never_allocated() -> void:
	var r := Frames.new()
	var a := {"seq": 0, "round": 1, "bytes": PackedByteArray([0]), "total": 10000000, "i": 0}
	t.check(r.accept(a).is_empty() and r.parts.is_empty(), "bounded fragment count")
	a.total = 1
	a.i = -1
	t.check(r.accept(a).is_empty() and r.parts.is_empty(), "bounded index")
	a.i = 0
	a.bytes = var_to_bytes(123)
	t.check(r.accept(a).is_empty(), "only dictionary poses")
	a.seq = 1
	a.bytes = var_to_bytes({"seq": 1, "round": 3})
	t.check(r.accept(a).is_empty(), "outer and inner round must agree")


func test_room_is_opt_in_and_only_the_named_guest_can_send_inputs() -> void:
	var saved := Net.transport
	var old_cap := Net.room_cap()
	var events := []
	var take := func(kind: String, _data: Variant, id: int) -> void: events.append([kind, id])
	Net.message.connect(take)
	Net.transport = "enet"
	Net.peers[88] = {}
	Net._receive("duel_in", {}, 88)
	t.check(events.is_empty(), "regular room ignores duel packets")
	Net.duel_room = true
	t.eq(Net.room_cap(), 2, "one opponent")
	Net._receive("duel_out", {}, 88)
	Net._receive("duel_in", [], 88)
	Net._receive("duel_in", {}, 89)
	t.check(events.is_empty(), "unregistered and forged messages ignored")
	Net._receive("duel_in", {"op": "input"}, 88)
	t.eq(events, [["duel_in", 88]], "registered peer reaches input gate")
	Net.message.disconnect(take)
	Net.peers.erase(88)
	Net._rate.erase(88)
	Net.duel_room = false
	Net.transport = saved
	t.eq(Net.room_cap(), old_cap, "normal capacity restored")
