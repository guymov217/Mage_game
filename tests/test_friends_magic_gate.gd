extends Node
## Who may play with the academy's book: friends' rooms and nobody else (scripts/duel/friends_magic.gd). A forged option
## changes nothing in any other room.
const Kit := preload("res://tests/duel_c_kit.gd")
const Friends := preload("res://scripts/duel/friends_magic.gd")
const BOT := {"mode":"bot", "foe":"bot", "party":true, "bot_tier":2, "arena":"lake", "full_magic":true}
const NET := {"mode":"net", "foe":"dummy", "party":true, "dedicated":true, "players":4, "arena":"lake", "full_magic":true}
## Only these may ask for it. The lab, the queue, the academy and the story have no business with it.
const CALLERS := ["res://scripts/duel/duel_entry.gd", "res://scripts/duel/duel_match.gd", "res://scripts/duel/friends_magic.gd",
	"res://scripts/duel/charge_view.gd", "res://scripts/duel/duel_pair.gd", "res://scripts/duel/league/league_server.gd",
	"res://scripts/duel/league/league_client.gd"]
var t


static func _with(base: Dictionary, more: Dictionary) -> Dictionary:
	var o := base.duplicate()
	o.merge(more, true)
	return o


func _asks(o: Dictionary, want: bool, line: String) -> void:
	var m := Kit.start(self, o)
	t.check(Friends.on(m) == want and m.opts.has("full_magic") == want, line)
	await Kit.close(self, m)


func test_friends_rooms_of_two_to_four() -> void:
	await _asks(BOT, true, "a bot party of two")
	for n in [3, 4]:
		await _asks(_with(BOT, {"players":n, "training":true}), true, "a bot party of %d" % n)
	await _asks(_with(BOT, {"players":4, "training":true, "teams":true, "party":false}), true, "bot pairs")
	for side in ["dedicated", "replica"]:
		for n in [3, 4]:
			var o := _with(NET, {"players":n})
			o.erase("dedicated")
			o[side] = true
			await _asks(o, true, "a networked party of %d, %s" % [n, side])
		var team := _with(NET, {"teams":true, "party":true})
		team.erase("dedicated")
		team[side] = true
		await _asks(team, true, "networked pairs, " + side)
	await _asks({"mode":"net", "foe":"dummy", "party":true, "arena":"courtyard", "full_magic":true}, true, "two friends, host and join")


## The same room with and without the forged flag: the same court, the same books, the same seeded log.
func _print(o: Dictionary, steps: int) -> Array:
	var m := Kit.start(self, o)
	var out := [m.court.has_node("FriendsMagic"), Friends.on(m), DuelMatch.Arenas.layout(m.court),
		m.casters.map(func(c): return [c.symbols, c.forms_here(), c.forms_allowed]), m.opts.party, m.opts.teams, m.opts.players, m.rector]
	for ci: CasterInput in m.inputs:
		if ci != null and (m.bot == null or ci != m.bot.input):
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
	await Kit.steps(self, steps)
	out.append(m.round_log.map(func(r): return [r.what, r.step]))
	await Kit.close(self, m)
	return out


func _same(o: Dictionary, line: String, steps := 40) -> void:
	var forged := await _print(o, steps)
	var honest := o.duplicate()
	honest.erase("full_magic")
	var plain := await _print(honest, steps)
	t.check(not forged[0] and not forged[1] and forged == plain, line)


func test_every_other_room_refuses_a_forged_flag() -> void:
	for key: String in Friends.CLOSED:
		if key in ["rector", "rival_lesson", "scroll_trial", "book", "coop", "doubles", "open_arena", "cup"]:
			continue
		await _same(_with(BOT, {key:true}), key)
	await _same(_with(BOT, {"book":["M", "wave"]}), "a room with its own book")
	await _same(_with(BOT, {"scroll_trial":"space"}), "a scroll trial")
	await _same(_with(NET, {"party":false, "cup":true, "players":2}), "the cup")
	await _same(_with(NET, {"party":false, "coop":true, "foe":"coop", "players":2, "difficulty":1}), "an expedition")
	await _same(_with(NET, {"party":false, "teams":true, "ranked":true, "doubles":true, "arena":"library"}), "ranked pairs")
	await _same(_with(BOT, {"open_arena":true, "players":4, "training":true}), "the deathmatch")
	await _same(_with(NET, {"teams":true, "players":6}), "six seats")
	await _same({"mode":"bot", "foe":"bot", "bot_tier":2, "full_magic":true}, "an ordinary duel")
	await _same({"mode":"bot", "foe":"bot", "bot_tier":2, "ranked":true, "full_magic":true}, "a ranked duel")
	await _same({"mode":"bot", "foe":"bot", "rector":true, "arena":"library", "full_magic":true}, "the final exam")
	await _same({"mode":"bot", "foe":"bot", "arena":"courtyard", "party":false, "rival_lesson":"lightning", "full_magic":true}, "a rival's lesson")
	await _same(_with(NET, {"hosted":true}), "bots in a networked room")


func test_only_true_is_true() -> void:
	for v in [1, "true", 1.0, false, [true]]:
		await _asks(_with(BOT, {"full_magic":v}), false, "not %s" % str(v))


## The lab keeps its own switch: neither of the two ever turns the other on.
func test_the_lab_is_not_a_friends_room() -> void:
	var m := Kit.start(self, _with(BOT, {"school_lab":true}))
	t.check(m.opts.school_lab and not Friends.on(m), "the lab stays the lab")
	await Kit.close(self, m)
	m = Kit.start(self, BOT)
	t.check(Friends.on(m) and not m.opts.school_lab, "a friends' room never sets the lab's flag")
	await Kit.close(self, m)


func _scan(path: String, found: Array) -> void:
	for d in DirAccess.get_directories_at(path):
		_scan(path + "/" + d, found)
	for f in DirAccess.get_files_at(path):
		if f.get_extension() == "gd" and FileAccess.get_file_as_string(path + "/" + f).contains("full_magic"):
			found.append(path + "/" + f)


func test_only_the_named_rooms_ask() -> void:
	var found := []
	_scan("res://scripts", found)
	for path: String in found:
		t.check(path in CALLERS, "an unknown caller: " + path)
