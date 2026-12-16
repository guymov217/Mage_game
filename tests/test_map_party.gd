extends Node
## The maps in a party and in the campaign (the owner said yes to the groundwork; no bout is fought on a map yet but Training's): the arena a fight is fought in is named in the start
## the guests are told and made safe on arrival, a campaign bout may name its own in the ladder (none does), a guest builds the map and its traps from the name, the props the host
## breaks break on every guest (and are gone for one who comes late), and the traps' clocks are the host's.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _host(map: String, extra := {}) -> Match:
	var m := Match.new()
	add_child(m)
	var o := {"mode": "campaign", "coop": true, "stage": 3, "role": "host", "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": map, "loadout": {"main": "gladius", "off": ""}}
	o.merge(extra, true)
	m.setup(o)
	return m

func _guest(map) -> Match:
	var g := Match.new()
	add_child(g)
	# (As Menu's "start" hands it on: the arena made safe, the sky the map's own.)
	var a := ArenaMap.clean_choice(map)
	g.setup({"mode": "campaign", "coop": true, "stage": 3, "role": "guest", "headless": true, "seed": 5, "decrees": [], "hazards": [], "arena": a, "sky": ArenaMap.sky_of(a, "noon")})
	return g

func test_the_arena_of_a_fight_is_made_safe() -> void:
	for bad in [null, 7, "", "..", "temple/../x", "TEMPLE", ["temple"], {"a": 1}, "yard"]:
		t.eq(ArenaMap.clean_choice(bad), "colosseum", "a start that names %s is fought in the colosseum" % str(bad))
	t.eq(ArenaMap.clean_choice("temple"), "temple", "the Temple Court is one the game knows")
	t.eq(ArenaMap.clean_choice(&"hippodrome"), "hippodrome", "and the Hippodrome")
	for mode in Match.NO_MAP_MODES:
		t.eq(Match.arena_for(mode, "temple"), "colosseum", "%s is the colosseum's own, whatever is asked" % mode)
	t.eq(Match.arena_for("campaign", "temple"), "temple", "a campaign bout can be fought on a map")
	t.eq(Match.arena_for("teams", "hippodrome"), "hippodrome", "and a fight of the Arena")
	t.eq(Match.arena_for("campaign", null), "colosseum", "nothing asked: the colosseum")
	# Nothing in the campaign is fought on a map until the owner says where: every bout of the ladder is the colosseum's.
	var maps := 0
	for st in range(1, Ladder.BOUTS.size() + 1):
		if Match.campaign_arena(st, 0) != "colosseum" or Match.campaign_arena(st, st) != "colosseum":
			maps += 1
	t.eq(maps, 0, "every bout of the campaign is the colosseum's (%d bouts)" % Ladder.BOUTS.size())
	var m := Match.new()
	add_child(m)
	m.setup({"mode": "campaign", "stage": 2, "headless": true, "seed": 3, "decrees": [], "hazards": []})
	t.check(m.arena.theme == "colosseum" and not m.on_map(), "a campaign bout begun with no arena named is in the colosseum")
	m.let_go()
	m.queue_free()
	await _steps(3)

func test_a_guest_builds_the_map_it_is_told() -> void:
	for map in ["temple", "hippodrome"]:
		var h := _host(map)
		var g := _guest(map)
		await _steps(3)
		t.check(g.arena.theme == map and g.on_map(), "%s: the guest's arena is the host's" % map)
		t.eq(g.arena.time_of_day, h.arena.time_of_day, "%s: under the same sky" % map)
		t.eq(ArenaMap.obstacles_of(g.arena).size(), ArenaMap.obstacles_of(h.arena).size(), "%s: the same cover" % map)
		t.eq(ArenaMap.breakables_of(g.arena).size(), ArenaMap.breakables_of(h.arena).size(), "%s: the same props to break (%d)" % [map, ArenaMap.breakables_of(h.arena).size()])
		t.check(ArenaMap.breakables_of(h.arena).size() >= 8, "%s: it has props to break" % map)
		var same := true
		for i in ArenaMap.breakables_of(h.arena).size():
			var a: Breakable = ArenaMap.breakables_of(h.arena)[i]
			var b: Breakable = ArenaMap.breakables_of(g.arena)[i]
			if a.pid != i or b.pid != i or a.model != b.model or not a.global_position.is_equal_approx(b.global_position):
				same = false
		t.check(same, "%s: each prop has the same number on both (the order the map made them)" % map)
		t.eq(g.hazards.list.size(), h.hazards.list.size(), "%s: and the map's own trap" % map)
		t.eq(String(g.hazards.list[0].type), String(h.hazards.list[0].type), "%s: the same one (%s)" % [map, String(h.hazards.list[0].type)])
		h.let_go()
		h.queue_free()
		g.queue_free()
		await _steps(4)
	# One told a map nobody knows, or none: the colosseum.
	var g2 := _guest("atlantis")
	t.check(g2.arena.theme == "colosseum" and ArenaMap.breakables_of(g2.arena).is_empty(), "a guest told of a map nobody knows is in the colosseum")
	g2.queue_free()
	await _steps(3)

func test_what_the_host_breaks_breaks_on_the_guest() -> void:
	for map in ["temple", "hippodrome"]:
		var h := _host(map)
		var g := _guest(map)
		await _steps(3)
		var rows := []
		for b in ArenaMap.breakables_of(h.arena):
			(b as Breakable).hit.connect(func(prop, at, J, dir): rows.append(Match.prop_row(prop, at, J, dir)))
		var hp: Breakable = ArenaMap.breakables_of(h.arena)[2]
		var pid := hp.pid
		var gp: Breakable = ArenaMap.breakable(g.arena, pid)
		t.check(gp != null and is_equal_approx(gp.hp, hp.hp), "%s: the prop stands whole on both" % map)
		var feet_h := ArenaMap.obstacles_of(h.arena).size()
		var feet_g := ArenaMap.obstacles_of(g.arena).size()
		# One blow that does not break it: the guest's is hurt as the host's.
		var at := hp.global_position + Vector3(0, 0.6, 0)
		hp.struck(at, 12.0, Vector3(1, 0, 0))
		t.eq(rows.size(), 1, "%s: the host has a word to send of the blow" % map)
		g.guest_message("mapb", rows[0])
		t.check(not hp.broken and not gp.broken and absf(gp.hp - hp.hp) < 0.5 and gp.hp < gp.hp_max, "%s: a blow that does not break it hurts the guest's as the host's (%.0f, %.0f of %.0f)" % [map, hp.hp, gp.hp, hp.hp_max])
		# Blows until it goes: gone on the guest the moment the host says so, its footprint with it.
		var n := 0
		while not hp.broken and n < 60:
			hp.struck(at, 45.0, Vector3(1, 0, 0))
			n += 1
		t.check(hp.broken, "%s: the host's prop is broken (%d blows)" % [map, n])
		for i in range(1, rows.size()):
			g.guest_message("mapb", rows[i])
		await _steps(3)
		t.check(ArenaMap.breakable(g.arena, pid) == null and ArenaMap.breakable(h.arena, pid) == null, "%s: and so is the guest's" % map)
		t.check(ArenaMap.obstacles_of(h.arena).size() == feet_h - 1 and ArenaMap.obstacles_of(g.arena).size() == feet_g - 1, "%s: its footprint is gone from both (the bots walk where it stood)" % map)
		t.check(h.props_gone == [pid], "%s: the host keeps which are gone (%s)" % [map, str(h.props_gone)])
		# The guest is never the one to break a prop: a word that it was hurt, however hard, leaves it standing.
		var other: Breakable = ArenaMap.breakable(g.arena, 4)
		for i in 40:
			g.guest_message("mapb", [4, other.global_position.x, 0.5, other.global_position.z, 400.0, 1.0, 0.0, 0.0, false])
		t.check(ArenaMap.breakable(g.arena, 4) != null and other.hp >= 1.0, "%s: a prop goes on a guest only when the host says it went" % map)
		# Words that are not what they should be do nothing.
		for bad in [null, "x", [], [4], [4, "a", 0, 0, 1, 0, 0, 0, true], [999, 0, 0, 0, 50, 1, 0, 0, true], [-1, 0, 0, 0, 50, 1, 0, 0, true], [4, NAN, 0, 0, 50, 1, 0, 0, true], [4.0, INF, 0, 0, 50, 1, 0, 0, true]]:
			g.guest_message("mapb", bad)
		t.check(ArenaMap.breakable(g.arena, 4) != null, "%s: a garbled word breaks nothing" % map)
		# One who comes late is told which are gone, and has them gone.
		var late := _guest(map)
		await _steps(2)
		t.check(ArenaMap.breakable(late.arena, pid) != null, "%s: one who comes late builds the map whole" % map)
		late.guest_message("mapb_all", h.props_gone)
		late.guest_message("mapb_all", ["x", 9999, -3, null])
		await _steps(2)
		t.check(ArenaMap.breakable(late.arena, pid) == null and ArenaMap.breakables_of(late.arena).filter(func(b): return is_instance_valid(b) and not b.broken).size() == ArenaMap.breakables_of(h.arena).filter(func(b): return is_instance_valid(b) and not b.broken).size(), "%s: and is told what was broken before he came" % map)
		h.let_go()
		h.queue_free()
		g.queue_free()
		late.queue_free()
		await _steps(4)

func test_the_traps_clocks_are_the_hosts() -> void:
	# The Race: a guest whose start was later, or who came in the middle, has the host's clock from the next snapshot.
	var h := _host("hippodrome")
	await _steps(int(9.5 * 120.0))   # (the first horn is at eight seconds)
	var g := _guest("hippodrome")
	await _steps(2)
	var hr: Dictionary = h.hazards.list[0]
	var gr: Dictionary = g.hazards.list[0]
	t.check(float(gr.t) < 0.5 and float(hr.t) > 9.0, "the guest's race begins at nought (%.2f), the host's is %.2f s in" % [float(gr.t), float(hr.t)])
	var snap := h.hazards.snapshot()
	t.check(snap[0] is Array and (snap[0] as Array).size() >= 8 and absf(float(snap[0][7]) - float(hr.t)) < 0.02, "the host's snapshot carries the race's clock")
	g.hazards.apply_snapshot(snap)
	t.check(absf(float(gr.t) - float(hr.t)) < 0.02, "and the guest's is set by it (%.2f)" % float(gr.t))
	g.hazards.update(1.0 / 120.0)
	t.eq(String(gr.state), String(hr.state), "the same moment of the race on both (%s)" % String(hr.state))
	# A clock that is right already is left alone (it runs by itself between the host's words), a garbled one too.
	var before := float(gr.t)
	g.hazards.apply_snapshot([[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, before + 0.03]])
	t.check(is_equal_approx(float(gr.t), before), "a clock within the slack is not jerked about")
	g.hazards.apply_snapshot([[0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, NAN]])
	t.check(is_equal_approx(float(gr.t), before), "nor set by a word that is no number")
	h.let_go()
	h.queue_free()
	g.queue_free()
	await _steps(4)
	# The Wrath of Mars: the same.
	var h2 := _host("temple")
	await _steps(int(3.0 * 120.0))
	var g2 := _guest("temple")
	await _steps(2)
	g2.hazards.apply_snapshot(h2.hazards.snapshot())
	t.check(absf(float(g2.hazards.list[0].node.t) - float(h2.hazards.list[0].node.t)) < 0.02, "the Wrath's clock on a guest is the host's (%.2f)" % float(h2.hazards.list[0].node.t))
	h2.let_go()
	h2.queue_free()
	g2.queue_free()
	await _steps(4)
