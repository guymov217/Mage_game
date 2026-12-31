class_name DuelMatch
extends Node
## A duel, offline (docs/DESIGN.md "מצבים": the best of three rounds of 90 s, the final test after 60 s; "לולאות המשחק";
## "אישיות: קידה"; docs/tech/duel_core.md 4.4 and package C): the round controller. Phases are NetMsg.ROUND's ("bow",
## "fight", "final_test", "over") plus "match_over". Each round is a fresh Courtyard (bodies whole again, the map whole
## again: Guy, 20 Dec), seeded by round_seed(match seed, round); the score, the phase and the clock are this node's.
##   bow         both inputs hold "bow" (no stroke, nothing fires, no walk); a press of either hand is his bow
##               (CasterInput.bow_pressed); the fight starts when both bowed or after duel.bow_timeout_s. Three bells
##               toll (sound cue duel_bell, request R6); the HUD shows the round, the foe's name and the bow prompt.
##   fight       the clock runs from 0; at final_test_at_s() the FINAL TEST: both pools refill x duel.final_test_mana_regen,
##               both Wards sealed (DuelWard.seal), the final bell and the music's change, the academy ward's flare and the
##               palm runes sealing (R6/R7 hooks: called when they exist, always logged).
##   over        RoundRules said it: a body out (every Fighter.died cause, "hands", "ring_out"; simultaneous: a draw) or the
##               time (fewer voxels lost wins, "time"; equal within duel.time_tie_voxels: "draw", nobody scores). Holds
##               "round_over" on both, strokes cancelled ("round"), charged spells dropped; the beat runs in slow motion
##               through FeelService.base_time_scale for duel.round_end_slowmo_s (offline only,
##               none with reduced motion; in an offline party room the loser lands before anything else: landing_beat.gd);
##               DuelReplay plays the last duel.replay_s from the loser's camera (windowed); duel.between_rounds_s later the next round is built.
##   match_over  a score reached rounds_to_win, or max_rounds rounds were played: the higher score wins, an equal score is
##               a drawn match (match_ended(-1, score)). Draw-draw-draw is a drawn match at 0-0.
## Rebuild (the statics outlive a court, docs/tech/duel_core.md 1.8): the old court is freed, one frame passes (its
## _exit_trees run), RuneTrap.reset() and the instance-id dictionaries are pruned, and only then is the next court built,
## its duellists given their Wards, dashes, draw-then-aim and the duel's forms, DuelWard.install_hooks() called again.
## Time: FeelService (the court's VfxDirector) owns Engine.time_scale. Offline it drives it (the 40-60 ms hitstop stops both
## bodies); networked (opts.mode "net") never (Guy, 18 Dec: no hitstop at all; R5 turns the picture's freeze off too);
## headless runs (every test) keep it off unless opts.drive_time_scale says otherwise.
## Deterministic: every RNG of a round is seeded by round_seed; `log` holds every decision by physics step.

signal phase_changed(phase: String, round_i: int)
signal respawned(slot: int)
signal round_ended(info: Dictionary)          ## {round, winner_slot (-1 draw), loser_slot, cause, time_s, voxels_lost: [a, b], score: [a, b]}
signal match_ended(winner_slot: int, score: Array)   ## winner_slot -1: a drawn match (equal score after duel.max_rounds)

const HatHand := preload("res://scripts/duel/hat_gesture.gd")
const Arenas = preload("res://scripts/duel/duel_arenas.gd")
const SealFx := preload("res://scripts/ordan/vfx/seal_fx.gd")

static var current: DuelMatch

## {mode: "bot" | "net", bot_tier: 1..5, seed: int, headless: bool, rounds_to_win: int, max_rounds: int,
##  round_s: float, final_test_at_s: float, between_s: float (tests run short rounds; the defaults are duel.*),
##  foe: "bot" | "beginner" | "dummy", drive_time_scale: bool (default: not headless), first_matches: bool}
var opts: Dictionary = {}
var phase := "bow"
var round_i := 0                   ## 1-based once the first round starts
var score: Array = [0, 0]
var clock := 0.0                   ## the round's physics time, from the end of the bow
var court: Courtyard
var phase_t := 0.0                 ## physics time in the current phase
var step_n := 0                    ## physics steps of the round (the log's clock)
var bowed: Array = [false, false]
var inputs: Array = [null, null]   ## CasterInput per slot
var casters: Array = [null, null]  ## Caster per slot
var cams: Array = [null, null]     ## MagisterCam per slot (the replay films the loser's)
var _music: OrdanScore
var bot: DuelBot
var training_bots: Array[DuelBot] = []
var life := []
var return_at := []
var protected_until := []
var open_rules: RefCounted
var coop_rules: RefCounted
var replay: DuelReplay
var archive: Variant  ## Match lifetime only, opt-in by the 1v1 results surfaces.
var rounds: Array = []             ## every round_ended info
var round_log: Array = []          ## the deterministic log: {round, step, what, ...}
var events: Array = []             ## the world's events (bells, flare, seal): {round, step, what}
var last: Dictionary = {}          ## the last round's info
var winner := -2                   ## the match's: -2 while it goes on, -1 a drawn match, else the slot
var decided := false
var networked := false
var rector := false                  ## Explicit solo final exam. Never a network arena id.
var last_contacts := {}
var first_matches := true          ## the player's first duel.final_test_caption_matches matches (the HUD's caption)
var _building := false
var _slowmo := false
var beat: RefCounted               ## landing_beat.gd: offline party rooms only, null everywhere else
var _beat_over := true             ## false: the half-second beat is done, and what follows it waits for him to land


## The Great Hall has no replay schema or network ID. The library is
## its music key only. Keep selectors from leaking into other matches.
static func _exam(o: Dictionary) -> bool:
	if o.get("rector")!=true or o.get("mode")!="bot" or o.get("foe","bot")!="bot" \
			or o.get("arena","library")!="library" or o.get("players",2)!=2 or o.get("local_slot",0)!=0:
		return false
	for key in ["ranked","cup","teams","party","training","open_arena","coop","school_lab",
			"doubles","evaluate_maps","replica","dedicated","ghost","playback"]:
		if o.get(key,false):
			return false
	return true


## A duel under `parent` with `o` (see opts). The first round is built at once (its bow begins).
static func start(parent: Node, o: Dictionary) -> DuelMatch:
	var m := DuelMatch.new()
	m.name = "DuelMatch"
	m.opts = o.duplicate()
	var wants_open: bool = o.get("open_arena") == true
	m.opts.party = (wants_open or bool(o.get("party", false))) and not bool(o.get("ranked", false))
	var testing: bool = o.get("evaluate_maps") == true and o.get("mode") == "net" and o.get("ranked") == true \
		and (o.get("dedicated") == true or o.get("replica") == true) and not o.get("cup", false)
	if not Arenas.valid(m.opts.get("arena"), bool(o.get("ranked", false)) and not testing) \
			or ((testing or o.get("coop") == true) and m.opts.get("arena") not in Arenas.CASUAL):
		m.opts.arena = "courtyard"
	m.networked = String(o.get("mode", "bot")) == "net"
	m.rector = _exam(o)
	if not o.has("rival_lesson") or not load("res://scripts/duel/rival_lesson.gd").requested(o):
		m.opts.erase("rival_lesson")
	else:
		m.opts.merge({"rounds_to_win":1, "max_rounds":1, "full_replay":false}, true)
	if m.rector:
		var hall = load("res://scripts/ordan/maps/great_hall.gd")
		var tier := str(o.get("rector_tier","trials"))
		var looks: Variant = o.get("room_looks",[])
		var pupil: Variant = looks[0] if looks is Array and looks.size()==2 and looks[0] is Dictionary else null
		m.opts.merge({"arena":"library","rector_tier":tier if tier in ["trials","easy","normal","hard"] else "trials",
			"room_looks":[pupil,hall.rector_look()],"round_s":Tuning.f("duel.round_s"),
			"rounds_to_win":Tuning.i("duel.rounds_to_win"),"max_rounds":Tuning.i("duel.max_rounds"),
			"final_test_at_s":Tuning.f("duel.final_test_at_s"),"full_replay":false},true)
		# The score stays through its verdict, without ten empty replay seconds.
		m.opts.between_s = o.get("between_s",Tuning.f("hud.verdict_s"))
		m.opts.erase("bans")
	else:
		m.opts.erase("rector")
		m.opts.erase("rector_tier")
	# A bot room needs explicit training and the same sizes as LAN.
	var seats: Variant = o.get("players", 1 if o.get("coop") == true else 4)
	m.opts.coop = o.get("coop") == true and not m.opts.party and not o.get("ranked", false) \
		and Arenas.valid_room(seats, o.get("teams", false), wants_open, true) \
		and o.get("difficulty", 2) is int and o.get("difficulty", 2) in [1, 2, 3] \
		and ((seats == 1 and not m.networked) or (seats > 1 and m.networked and (o.get("dedicated", false) or o.get("replica", false))))
	var room: bool = Arenas.valid_room(seats, o.get("teams", false), wants_open) and seats > 2
	m.opts.training = o.get("mode") == "bot" and o.get("foe") == "bot" and o.get("training") == true \
		and room and (o.get("teams") == true or m.opts.party) and m.opts.arena in Arenas.GROUP and not o.get("ranked", false) \
		and not o.get("replica", false) and not o.get("dedicated", false)
	m.opts.players = 2
	if m.opts.coop:
		m.opts.erase("bans")
		m.opts.foe = "coop"
		m.opts.difficulty = o.get("difficulty", 2)
		m.opts.players = seats
	elif m.opts.training:
		m.opts.players = seats
	elif m.networked and o.get("doubles") == true and o.get("ranked") == true and o.get("teams") == true \
			and room and o.get("players") == 4 and m.opts.arena in Arenas.ranked_pool(true, testing) and not o.get("party", false) \
			and not o.get("coop", false) and not o.get("cup", false) \
			and (o.get("dedicated", false) or o.get("replica", false)):
		# Never admit a map without four valid spawn points.
		m.opts.players = seats
	elif m.opts.party and m.opts.arena in Arenas.GROUP and m.networked \
			and (o.get("dedicated", false) or o.get("replica", false)) \
			and Arenas.valid_room(o.get("players"), o.get("teams", false), wants_open):
		m.opts.players = o.players
	if m.opts.players > 2 or m.opts.coop:
		m.score.resize(m.opts.players)
		m.score.fill(0)
	# Both ranked pairs and private teams use the team clock and rules.
	m.opts.teams = m.opts.players in [4, 6] and o.get("teams", false) == true
	m.opts.open_arena = wants_open and m.opts.players >= 4 and not m.opts.teams
	if m.opts.party or m.opts.training or m.opts.teams:
		m.opts.erase("bans")
		var mode := "teams" if m.opts.teams else "party"
		m.opts.merge({"round_s": Tuning.f(mode + ".round_s"), "final_test_at_s": Tuning.f(mode + ".final_test_at_s")})
		m.opts.party = not m.opts.teams
	m.opts.school_lab = o.get("school_lab") == true and m.opts.party and m.opts.players == 2 \
		and o.get("mode") == "bot" and not m.networked and not o.get("cup", false) and not o.get("replica", false)
	if m.opts.coop:
		m.opts.max_rounds = 1
		m.coop_rules = load("res://scripts/duel/coop_rules.gd").new(m)
		m.open_rules = m.coop_rules # Shared seat replacement and creature presentation.
	elif m.opts.open_arena:
		m.opts.round_s = Tuning.f("open.match_s")
		m.opts.final_test_at_s = m.opts.round_s + 1.0
		m.opts.max_rounds = 1
		m.open_rules = preload("res://scripts/duel/open_arena.gd").new(m)
	if o.get("cup", false) and m.networked and m.opts.players == 2:
		m.score = o.get("cup_score", [0, 0]).duplicate()
	m.first_matches = bool(o.get("first_matches", _played() < Tuning.i("duel.final_test_caption_matches")))
	parent.add_child(m)
	m._next_round()
	return m


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
		DuelWard.remove_hooks()
	SpellLabel.policy = "world"
	if _drives():
		Engine.time_scale = 1.0


## Whether the final test is on (Wards sealed, mana refills x duel.final_test_mana_regen).
func final_test() -> bool:
	return phase == "final_test"


## The round's length: opts.round_s, else duel.round_s.
func round_s() -> float:
	return float(opts.get("round_s", Tuning.f("duel.round_s")))


## When the final test begins: opts.final_test_at_s, else duel.final_test_at_s.
func final_test_at_s() -> float:
	return float(opts.get("final_test_at_s", Tuning.f("duel.final_test_at_s")))


func between_s() -> float:
	return float(opts.get("between_s", Tuning.f("duel.between_rounds_s")))


func rounds_to_win() -> int:
	return int(opts.get("rounds_to_win", Tuning.i("duel.rounds_to_win")))


func max_rounds() -> int:
	return int(opts.get("max_rounds", Tuning.i("duel.max_rounds")))


func headless() -> bool:
	return bool(opts.get("headless", DisplayServer.get_name() == "headless"))


## The seed of round `round_i` of a match seeded `seed_` (Courtyard.build, the bot, every RNG of the round).
static func round_seed(seed_: int, round_i_: int) -> int:
	return hash([seed_, round_i_])


## Seconds left in the round (the HUD's dial).
func time_left() -> float:
	return maxf(0.0, round_s() - clock)


## The round's state as NetMsg.ROUND carries it: {t, phase, round, score, winner, reason}. (The contract has no
## "match_over" and no draw winner yet: docs/tech/duel_core.md 9.3; "match_over" goes out as "over".)
func round_msg() -> Dictionary:
	var ph := "over" if phase == "match_over" else phase
	return {"t": NetMsg.ROUND, "phase": ph, "round": round_i, "score": score.duplicate(), "winner": int(last.get("winner_slot", -1)), "reason": String(last.get("cause", ""))}


## The match's outcome after `played` rounds at `score_`: -2 it goes on, -1 a drawn match, else the winning slot. A score
## reaching `to_win` wins; after `max_` rounds the higher score wins and an equal one is a drawn match.
static func match_result(score_: Array, played: int, to_win: int, max_: int) -> int:
	var lead := int(score_.max())
	if lead < to_win and played < max_:
		return -2
	return score_.find(lead) if score_.count(lead) == 1 else -1


## The duellist in `slot` (null between rounds).
func wizard(slot: int) -> Wizard:
	if not is_instance_valid(court) or slot < 0 or court.wizards.size() <= slot:
		return null
	return court.wizards[slot]


func is_out(slot: int) -> bool:
	var w := wizard(slot)
	return not is_instance_valid(w) or court.rules.out.has(w.get_instance_id())


func same_team(a: int, b: int) -> bool:
	if opts.coop:
		return a >= 0 and b >= 0 and a < score.size() and b < score.size()
	return opts.get("teams", false) and a >= 0 and a < score.size() \
		and RoundRules.team_leader(a, score.size()) == RoundRules.team_leader(b, score.size())


## The rank's name of a bot tier (Loc: the academy's ranks, Guy 20 Dec), English.
static func tier_name(tier: int) -> String:
	var names := ["Initiate", "Student", "Scholar", "Magister", "Archmage"]
	return names[clampi(tier - 1, 0, names.size() - 1)]


## The foe's name the HUD shows at the bow (English; the HUD translates).
func foe_name() -> String:
	if rector:
		return "Academy Rector"
	if networked:
		return String(opts.get("peer_name", "Duelist"))
	return tier_name(int(opts.get("bot_tier", Tuning.i("bot.default_tier"))))


# ------------------------------------------------------------------------------------------------ the rounds

func _next_round() -> void:
	const Travel = preload("res://scripts/ordan/hub/travel_screen.gd")
	var sheet: Travel
	_building = true
	if court != null:
		# Only offline rematches may wait for the rendered page. Remote
		# peers use their own status screens and keep the existing clock.
		if not networked and not headless() and not opts.get("probe",false) and DisplayServer.get_name() != "headless":
			sheet = Travel.new()
			await sheet.enter(self,Travel.for_match(opts))
			if not is_inside_tree() or decided:
				if is_instance_valid(sheet):
					sheet.queue_free()
				return
		if replay != null:
			replay.stop_playback()
		var old := court
		court = null
		replay = null
		bot = null
		training_bots.clear()
		inputs = []
		casters = []
		cams = []
		old.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
		if not is_inside_tree() or decided:
			if is_instance_valid(sheet):
				sheet.queue_free()
			return
	RuneTrap.reset()
	_prune_statics()
	round_i += 1
	var rs := round_seed(int(opts.get("seed", 0)), round_i)
	seed(rs)
	var c: Courtyard = load("res://scripts/ordan/maps/great_hall.gd").new() if rector else Arenas.make(opts.arena)
	c.group_size = maxi(2, opts.players)
	c.open_arena = opts.open_arena
	c.build_seed = rs if rs != 0 else 1
	add_child(c)
	c.build(headless())
	if opts.has("rival_lesson") or (opts.arena == "courtyard" and opts.get("probe", false) and opts.get("clear_lane", false)):
		c.spawns[0].position = Vector3(6.0, 0.0, 4.5)
		c.spawns[1].position = Vector3(6.0, 0.0, -7.5)
	if opts.players == 1:
		c.spawns.resize(1)
	elif opts.players > 2:
		c.party_spawns(opts.players)
	if opts.teams and opts.players == 4:
		# The free-for-all puts A and B opposite each other. Start each
		# pair on neighbouring lanes, related to the other by a half turn.
		var partner := 3 if opts.arena == "library" else 2
		var spot: Marker3D = c.spawns[1]
		c.spawns[1] = c.spawns[partner]
		c.spawns[partner] = spot
	if opts.party:
		# Before the wizards and the wire's list of props, the same on every peer.
		preload("res://scripts/ordan/maps/party_furnish.gd").populate(c, opts.arena)
		preload("res://scripts/ordan/maps/map_things.gd").place(c, opts)
	c.rules.teams = opts.teams
	c.rules.open_arena = opts.open_arena or opts.coop
	c.spawn_duelists(opts.get("room_looks", []))
	if opts.teams:
		for w: Wizard in c.wizards:
			w.f.set_meta("duel_side", int(w.slot >= (score.size() >> 1)))
			w.f.set_meta("duel_players", score.size())
	c.rules.floor_y = (c.spawns[0] as Marker3D).position.y
	c.play()
	court = c
	_duellists(rs)
	if rector or ray_lesson():
		load("res://scripts/duel/beam_contest.gd").attach(self)
	elif opts.has("rival_lesson"):
		load("res://scripts/duel/rival_lesson.gd").teach(self)
	if c.relics != null:
		c.relics.bind(self)
	if c.things != null:
		c.things.bind(self)
	if open_rules != null:
		open_rules.begin()
	if opts.party:
		load("res://scripts/duel/party_rules.gd").attach(self)
		load("res://scripts/duel/party_magic.gd").attach(self)
		if not headless():
			SpellPresenter.director(c).set_meta(&"social_impacts", true)
			preload("res://scripts/duel/surf_fx.gd").prepare()
		if opts.school_lab:
			load("res://scripts/duel/school_picker.gd").attach(self)
		elif not headless():
			load("res://scripts/duel/party_view.gd").attach(self)
	last_contacts.clear()
	if opts.get("dedicated", false):
		c.hits.landed.connect(_landed)
		load("res://scripts/ordan/book/cast_record.gd").attach(c, casters, true)
	elif int(opts.get("local_slot", 0)) == 0 and not opts.get("replica", false):
		c.hits.landed.connect(_landed)
		if not headless() and not opts.school_lab and not ray_lesson() and not opts.get("probe", false):
			load("res://scripts/ordan/book/cast_record.gd").attach(c, casters)
	_feel_setup()
	SpellLabel.policy = "duel"
	c.rules.round_over.connect(_on_round_over)
	beat = load("res://scripts/duel/landing_beat.gd").attach(self)
	_beat_over = true
	if opts.players > 2 or opts.coop:
		c.rules.wizard_out.connect(_eliminated)
	# No ordinary replay can represent a counter return or the exam summons.
	if not rector and not ray_lesson() and opts.players == 2 and not opts.coop and not opts.get("dedicated", false):
		replay = DuelReplay.attach(c, self)
		if opts.get("full_replay", false) and not opts.get("probe", false) and not opts.get("cup", false) \
				and not opts.get("ranked", false) and not opts.school_lab:
			if archive == null:
				archive = load("res://scripts/duel/replay_archive.gd").new()
			archive.begin_round(self)
	if c.hud != null:
		c.hud.bind_duel(self, int(opts.get("local_slot", 0)))
		if rector and not headless():
			load("res://scripts/duel/rector_view.gd").attach(self)
		if opts.coop and not headless():
			load("res://scripts/duel/coop_view.gd").attach(self)
		preload("res://scripts/duel/foe_name_tag.gd").attach(self)
		if open_rules != null and not headless():
			load("res://scripts/duel/beast_view.gd").attach(self)
	clock = 0.0
	phase_t = 0.0
	step_n = 0
	bowed.resize(opts.players)
	bowed.fill(false)
	for s in opts.players:
		var ci: CasterInput = inputs[s]
		if ci != null:
			ci.holds["bow"] = true
			ci.walk_mods["bow"] = 0.0
	if not headless():
		_music = OrdanScore.attach(c, Arenas.score(opts.arena), c.wizards, c.columns + c.low_walls)
	_set_phase("bow")
	for k in Tuning.i("duel.bells"):
		_world("duel_bell", k * Tuning.f("duel.bell_gap_s"))
	_building = false
	if sheet:
		sheet.leave()


## Each seat has its own input, caster, Ward and dash. The private team
## trainer fills every seat except the player's with a drawing bot.
func _duellists(rs: int) -> void:
	inputs.resize(opts.players)
	casters.resize(opts.players)
	cams.resize(opts.players)
	inputs[0] = court.caster
	casters[0] = court.casting
	cams[0] = court.magister
	var w1: Wizard = wizard(1)
	var foe := String(opts.get("foe", "bot"))
	if opts.players == 2 and foe in ["bot", "beginner"]:
		var tier := int(opts.get("bot_tier", Tuning.i("bot.default_tier")))
		var profile: Dictionary = Tuning.value("bot.beginner") if foe == "beginner" else {}
		if rector:
			bot = load("res://scripts/duel/bot/rector.gd").join(court,w1,rs,round_i,opts.rector_tier)
		else:
			bot = DuelBot.attach(court, w1, tier, rs, profile)
		inputs[1] = bot.input
		casters[1] = bot.caster
		cams[1] = bot.cam
	else:
		for s in range(1, opts.players):
			var w: Wizard = court.wizards[s]
			var cam := MagisterCam.attach(w, false)
			var ci := CasterInput.attach(w, cam, false)
			inputs[s] = ci
			casters[s] = Caster.attach(ci)
			cams[s] = cam
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells == null:
		spells = DuelSpells.attach(court)
	if opts.teams and not opts.get("replica", false):
		spells.team_cast = preload("res://scripts/duel/team_cast.gd").new(self)
	for s in opts.players:
		var w: Wizard = court.wizards[s]
		var ci: CasterInput = inputs[s]
		var cs: Caster = casters[s]
		cs.ctx.ranked = bool(opts.get("ranked", false))
		var wands: Variant = opts.get("wands", [])
		if not cs.ctx.ranked and not opts.get("cup", false) and wands is Array and s < wands.size():
			cs.ctx.wand_code = preload("res://scripts/duel/wand_parts.gd").clean(wands[s])
			w.show_wand_build(cs.ctx.wand_code)
		if opts.get("dedicated", false):
			ci.human = false
			ci.frame_clock = true
			ci.set_process_input(false)
			cams[s].frame_clock = true
		ci.bow_pressed.connect(_bow.bind(s))
		cs.draw_then_aim = true
		cs.forms_allowed = Tuning.arr("duel.forms").duplicate()
		cs.earth_spring = preload("res://scripts/duel/party_spring.gd").enabled(opts)
		if opts.has("bans"):
			preload("res://scripts/duel/duel_draft.gd").apply(cs, opts.bans)
		if not cs.cast.is_connected(spells.execute):
			cs.cast.connect(spells.execute)
		DuelWard.attach(w, ci, cs.pool)
		DuelDodge.attach(w, ci)
		HatHand.attach(w, ci)
		if opts.training and s > 0:
			training_bots.append(DuelBot.drive(court, cs, int(opts.get("bot_tier", 2)), rs))
	if opts.players == 2 and not networked and not opts.school_lab and not opts.get("ranked", false):
		var book: Variant = opts.get("book")     # (a wider book for both seats, an offline duel's own choice: symbols)
		if book is Array and not book.is_empty() and not rector and not opts.get("cup", false):
			for cs: Caster in casters:
				cs.symbols = book.filter(func(sym): return not GlyphBank.school_entry(sym).is_empty())
				# Offline book only. The Lab keeps its separate Fire + Beasts lesson.
				cs.hearth_raise = cs.symbols.has("M") and cs.symbols.has("claws")
		load("res://scripts/duel/pairs/unique_pairs.gd").attach_books(court, casters)
	DuelWard.install_hooks()


func _physics_process(dt: float) -> void:
	if _building or court == null or not is_instance_valid(court):
		return
	# The half-second beat lasts half a second for the spectator, even
	# though the bodies are moving in slow motion during that beat.
	phase_t += (1.0 / Engine.physics_ticks_per_second) if phase == "over" else dt
	step_n += 1
	if beat != null and phase in ["fight", "final_test", "over"]:
		beat.step(dt)
	match phase:
		"bow":
			if not bowed.has(false) or phase_t >= Tuning.f("duel.bow_timeout_s") - 1e-6:
				_fight()
		"fight", "final_test":
			clock += dt
			if court.relics != null:
				court.relics.advance()
			if court.things != null:
				court.things.advance(dt)
			if _music != null:
				_music.advance(clock)
			if replay != null:
				replay.record(clock)
			if not opts.coop and phase == "fight" and clock >= final_test_at_s() - 1e-6:
				_final_test()
			if open_rules != null:
				open_rules.tick(dt)
			elif clock >= round_s() - 1e-6 and not court.rules.over:
				court.rules.time_up()
		"over":
			if _slowmo and phase_t >= Tuning.f("duel.round_end_slowmo_s") - 1e-6:
				_slowmo = false
				var fs := _feel()
				if fs != null:
					fs.base_time_scale = 1.0
				_beat_over = false
			if not _beat_over and not (beat != null and beat.waiting()):
				_beat_over = true
				if decided:
					_end_match()
				elif replay != null and not headless():
					replay.play(int(last.get("loser_slot", -1)), _decisive())
					if beat != null:   # (it keeps its pace and its end: it comes in where it would have been by now)
						replay.play_t = maxf(0.0, phase_t - Tuning.f("duel.round_end_slowmo_s")) * replay.tape_s() / maxf(between_s(), 0.001)
			if not decided and phase_t >= Tuning.f("duel.round_end_slowmo_s") + between_s() - 1e-6:
				_next_round()


## `slot` bowed (a press in the bow phase).
func _bow(slot: int) -> void:
	if phase != "bow" or bowed[slot]:
		return
	bowed[slot] = true
	_log("bow", {"slot": slot})


func _fight() -> void:
	for s in opts.players:
		var ci: CasterInput = inputs[s]
		if ci != null and is_instance_valid(ci):
			ci.holds.erase("bow")
			ci.walk_mods.erase("bow")
	clock = 0.0
	if _music != null:
		_music.begin(INF if opts.coop else final_test_at_s())
	_set_phase("fight")
	if archive != null and not opts.get("replica", false):
		replay.record(0.0)


func _final_test() -> void:
	for s in opts.players:
		var cs: Caster = casters[s]
		if cs != null and is_instance_valid(cs):
			cs.pool.final_test = true
		var wd := DuelWard.of(wizard(s))
		if wd != null:
			wd.seal(true)
	_set_phase("final_test")
	_world("duel_final_bell")
	_world("music_final_test")
	_world("academy_ward_flare")
	_world("palm_runes_seal")


func respawn(slot: int, at: Vector3, yaw: float) -> void:
	if open_rules != null and slot >= 0 and slot < score.size() and at.is_finite() and is_finite(yaw):
		open_rules.restore(slot, at, yaw)


func credit(victim: int, attacker: int) -> void:
	if opts.open_arena:
		open_rules.credit(victim, attacker)


func leave_open(slot: int) -> void:
	if opts.open_arena:
		open_rules.leave(slot)


func _eliminated(w: Wizard, why: String) -> void:
	# Losing a seat does not end the remaining players' fight. Also
	# release the bow barrier if a player leaves during the countdown.
	bowed[w.slot] = true
	_stop_slot(w.slot)
	var ci: CasterInput = inputs[w.slot]
	ci.walk_mods["out"] = 0.0
	ci.unpress(Stroke.Hand.LEFT)
	ci.unpress(Stroke.Hand.RIGHT)
	# A channel already streaming has no charge left to cancel.
	(casters[w.slot] as Caster).beam_state().clear()
	var wd := DuelWard.of(w)
	if wd != null:
		wd.seal(true)
	if open_rules != null:
		open_rules.eliminated(w, why)
	_log("out", {"slot": w.slot, "cause": why})


func _stop_slot(s: int) -> void:
	var ci: CasterInput = inputs[s]
	if is_instance_valid(ci):
		ci.holds.erase("bow")
		ci.holds["round_over"] = true
		if ci.drawing:
			ci.cancel("round")
	var cs: Caster = casters[s]
	if is_instance_valid(cs) and cs.charge != null:
		cs.drop_charge("dropped")


func _stop_casting() -> void:
	# A forfeit may arrive between freeing the court and building the next.
	for s in mini(opts.players,mini(inputs.size(),casters.size())):
		_stop_slot(s)


func ray_lesson() -> bool:
	# Only the validated offline tower challenge may enter this practice.
	return opts.has("rival_lesson") and opts.get("beam_lesson",false) == true


func fade_music(seconds: float) -> void:
	if is_instance_valid(_music):
		_music.leave(seconds)


## Leaving an offline match loses it outright, even between rounds. Keep the score of rounds actually played.
func forfeit(slot: int) -> void:
	if networked or decided or slot not in [0, 1]:
		return
	decided = true
	winner = -1 if opts.coop else ((score.size() >> 1) if opts.teams else 1 - slot)
	_stop_casting()
	if _slowmo:
		_slowmo = false
		var fs := _feel()
		if fs != null:
			fs.base_time_scale = 1.0
	last = {"round": round_i, "winner_slot": winner, "loser_slot": slot, "cause": "forfeit", "score": score.duplicate()}
	if is_instance_valid(_music):
		_music.finish(winner, false)
	_log("forfeit", {"slot": slot})
	_end_match()


## Keep the last actual body contact separate from the replay's last drawing.
func _landed(ev: HitEvent, fighter: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	if phase not in ["fight", "final_test"] or not is_instance_valid(part):
		return
	for slot in opts.players:
		if wizard(slot).f == fighter:
			last_contacts[slot] = {"school": ev.school, "part": part.part_name, "kind": ev.kind}
			return


func _on_round_over(winner_slot: int, loser_slot: int, cause: String) -> void:
	if phase == "over" or phase == "match_over":
		return
	_stop_casting()
	if winner_slot >= 0 and open_rules == null:
		score[winner_slot] = int(score[winner_slot]) + 1
		if opts.teams:
			for i in range(1, score.size() >> 1):
				score[winner_slot + i] = score[winner_slot]
	var info := {"round": round_i, "winner_slot": winner_slot, "loser_slot": loser_slot, "cause": cause,
		"time_s": snappedf(clock, 0.001), "voxels_lost": court.rules.losses(),
		"score": score.duplicate()}
	if cause not in ["time", "draw"] and last_contacts.has(loser_slot):
		info["contact"] = last_contacts[loser_slot]
	last = info
	rounds.append(info)
	if replay != null:
		replay.decisive = _decisive()
	# One result per side, mirrored across seats in snapshots.
	var half := score.size() >> 1
	var r := winner_slot if open_rules != null else match_result([score[0], score[half]] if opts.teams else score, round_i, rounds_to_win(), max_rounds())
	# The Academy exam requires two round wins (academy_head.md, yield).
	# A 1-0 lead and two draws settle ordinary duels, but earn no seal.
	if rector and opts.rector_tier == "trials" and r >= 0 and score[r] < rounds_to_win():
		r = -1
	# A drawn round consumes neither contestant's chance to reach two
	# wins (three in the final). A tournament must advance a real winner.
	if opts.get("cup", false):
		r = winner_slot if winner_slot >= 0 and score[winner_slot] >= rounds_to_win() else -2
	if opts.teams and r >= 0:
		r *= half
	decided = r != -2
	winner = r
	if _music != null:
		_music.finish(1 if opts.coop and winner_slot < 0 else winner_slot, cause in ["time", "draw"])
	_set_phase("over")
	_log("round_over", {"winner": winner_slot, "loser": loser_slot, "cause": cause, "voxels_lost": info.voxels_lost})
	_slowmo = true
	var fs := _feel()
	if fs != null and not networked and not court.prefers_reduced_motion():
		fs.base_time_scale = Tuning.f("duel.round_end_slowmo_scale")
	round_ended.emit(info)


func _end_match() -> void:
	_set_phase("match_over")
	if rector:
		if winner==0 and last.get("cause")!="forfeit" and is_instance_valid(court):
			court.call("lift_banners")
	elif not opts.coop and not opts.school_lab and not opts.has("rival_lesson") and not opts.get("cup", false) and not headless() and not bool(opts.get("probe", false)):
		Save.set_value("duel_matches_played", _played() + 1)
	match_ended.emit(winner, score.duplicate())


## A caller with its own exit flow (the academy) can retain its usual
## timed return if this game is not reviewable.
func show_review(done: Callable, standalone := false) -> bool:
	if rector or headless() or phase != "match_over" or last.get("cause") == "forfeit" or archive == null \
			or not archive.complete(round_i) or not is_inside_tree() or is_queued_for_deletion() or has_node("DuelReview"):
		return false
	load("res://scripts/duel/replay_view.gd").open(self, done, standalone)
	return true


## Direct desktop duels already use Esc to leave the game.
func review_standalone(_winner: int, _score: Array) -> void:
	if archive == null or headless():
		return
	await get_tree().create_timer(Tuning.f("duel.match_end_s")).timeout
	if is_inside_tree():
		show_review(get_tree().quit, true)


## The decisive spell: the winner's last cast in the round (its name and glyph for the replay), or {}.
func _decisive() -> Dictionary:
	var ws := int(last.get("winner_slot", -1))
	if ws < 0 or casters[ws] == null or not is_instance_valid(casters[ws]):
		return {}
	var ev: CastEvent = (casters[ws] as Caster).last_event
	if ev == null:
		return {}
	return {"slot": ws, "name": ev.name_local, "color": ev.spec.color if ev.spec != null else Color.WHITE,
		"points": ev.stroke.points if ev.stroke != null else PackedVector2Array()}


func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	_log("phase", {"phase": p})
	phase_changed.emit(p, round_i)


func _log(what: String, extra := {}) -> void:
	var e := {"round": round_i, "step": step_n, "what": what}
	e.merge(extra)
	round_log.append(e)


static func _played() -> int:
	var s: Node = Engine.get_main_loop().root.get_node_or_null("Save") if Engine.get_main_loop() is SceneTree else null
	return int(s.call("get_value", "duel_matches_played", 0)) if s != null else 0


# ------------------------------------------------------------------------------------------------ the world's events, the feel

## A world event (docs/tech/duel_core.md R6/R7): logged always; its sound cue scheduled on the court's VfxDirector; the
## flare and the palms' seal called where their hooks exist (a missing hook or file does nothing).
func _world(what: String, delay_s := 0.0) -> void:
	events.append({"round": round_i, "step": step_n, "what": what, "delay_s": delay_s})
	var d := _director()
	if d != null and d.cues != null:
		var at := Vector3.ZERO
		for marker: Marker3D in court.spawns:
			at += marker.position
		at /= float(court.spawns.size())
		d.cues.schedule(what, d.frame + int(round(delay_s * d.feel.fps)), at, round_seed(int(opts.get("seed", 0)), round_i) + events.size())
	match what:
		"academy_ward_flare":
			if court.ward != null:
				court.ward.flare()
		"palm_runes_seal":
			if not headless():
				for w: Wizard in court.wizards:
					SealFx.palms(w)


## The court's VfxDirector (SpellPresenter.director's node when spell-look has made it), made if none.
func _director() -> VfxDirector:
	if court == null or not is_instance_valid(court):
		return null
	var d := court.get_node_or_null("VfxDirector") as VfxDirector
	if d == null or d.is_queued_for_deletion():
		d = VfxDirector.attach(court, headless())
	return d


func _feel() -> FeelService:
	var d := _director()
	return d.feel if d != null else null


func _drives() -> bool:
	return not networked and bool(opts.get("drive_time_scale", not headless()))


## FeelService owns Engine.time_scale: offline it drives it (the hitstop stops both bodies), networked never.
func _feel_setup() -> void:
	var fs := _feel()
	if fs == null:
		return
	fs.mode = FeelService.Mode.NETWORKED if networked else FeelService.Mode.OFFLINE
	fs.hitstop_enabled = not networked
	fs.drive_time_scale = _drives()
	fs.base_time_scale = 1.0
	if _drives():
		Engine.time_scale = 1.0


## The instance-id dictionaries that outlive a court lose the freed bodies' ids (docs/tech/duel_core.md 1.8).
static func _prune_statics() -> void:
	for d: Dictionary in [Knockback.own_push, Knockback._added, DuelWard.by_fighter, DuelDodge.by_fighter]:
		for id in d.keys():
			if not is_instance_id_valid(int(id)):
				d.erase(id)
