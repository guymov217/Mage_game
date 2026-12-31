class_name Match
extends Node3D
## One match (game.js): the arena, the fighters, the rounds. Modes: "campaign" (a stage of
## three rounds from the campaign tables, then back to the yard), "training" (a sparring
## partner that comes back) and "duel". The host runs the physics; guests draw snapshots.

signal feed(text: String)
signal banner(text: String, sub: String)
signal finished(result: Dictionary)
signal lost(result: Dictionary)   # a campaign bout lost: at once, before the kill cam (the save resets then)
@warning_ignore("unused_signal")   # sent by the yard (YardPlay)
signal station(id: String)
signal gate_picks   # (a guest's) the party's picks at the gate, as the host told them (yard.picks_seen)
## The campaign's physician: a player lost a limb or an eye this round (Body). The menu shows
## the local one; the host asks a guest over the network.
signal doctor(e: Dictionary, body: Dictionary, news: Array)

const ENEMY_TEAM := 1
const TICK := 1.0 / 120.0
const SNAP_EVERY := 3           # snapshots at 40 Hz (the guest draws between them)
const INPUT_EVERY := 0.008       # a guest's hands to the host at most this often (s)
const MIN_SNAP_GAP := 2.0 / 120.0   # a guest takes snapshots to come no closer than this (the players' fighters can come every other step)
const PLAYER_SNAP_EVERY := 0.0125   # the players' fighters at most this often (s of game time: 60 a second at most)

var mode := "campaign"
var stage := 1
var coop := false   # the co-op ladder: a campaign of its own for a party, saved apart
var round := 0
var role := "local"             # local | host | guest
var arena: Arena
var combat: Combat
var cam: CameraRig
var input: PlayerInput
var my_hit := {}               # where the player last struck a foe: {p, f, t} (the camera keeps the spot in view for a moment)
var entities: Array = []        # {id, f, kind, team, bot, peer, boss, spec}
var me = null
var over := false
var between := 0.0
var late_wave: Array = []   # the bout's second wave (Ladder "late"), not yet in
var late_specs: Array = []  # and as it will come: drawn with the first wave (the gate's cards show it: bout_foes)
var late_at := 0.0
var doctor_wait := {}            # entity id -> true while that player is at the physician
var doctor_t := 0.0
var time := 0.0
var tick := 0
var stage_info: Dictionary = {}
var players_count := 1
var round_pay := 0
var bout_purse := {}   # what the won stage's purse is made of (BoutReport.build: each, base, rounds, crowd, fav, favourite), for the bout's report
## A fight of several rounds (Series): where the match stands, as the host tells it (Series.to_dict) and as the HUD reads it.
var series := {}
var series_text := ""
## A tournament's bracket as the host last told it (Tourney.to_dict, made safe on arrival), the viewer's own key in it, and how long the HUD still shows it large (after a bout, at the draw).
var bracket: Tourney = null
var bracket_mine := ""
var bracket_big_t := 0.0
var bracket_ver := 0
var paired_bout := false   # a bout of a pair of the room (the tournament's, the duel's, the king's court's): the rest of the room looks on, and the host goes on to the next bout
var fstat := ""                 # (a guest's) the line the host gives the fight's state in (wave, round, score), fight_status
var _fstat_sent := ""
var board: Array = []           # a fight on a clock: the scoreboard, rows [name, kills, deaths, team, id] (the host's: Modes.board; a guest's: the host's word, made safe); the HUD draws it
var board_ver := 0
var _board_sent := ""
var mind_aim_until := -1.0   # while the local player may hold a man in the Hand of Jupiter
var jupiter_fx: JupiterFx = null   # the grip drawn and heard (not in a headless run)
var gaze: Gaze                     # the stares that turn men to stone (the host's; a guest is told and draws them: gaze_fx)
var gaze_fx: GazeFx = null         # the stares drawn (not in a headless run)
var ashes: Ashes                   # the Phoenix's ashes: the heaps it rises from (the host's; a guest is told, and draws them)
var guest_minds := {}        # (a guest's) the grips the host told of: the held man's entity id -> {c: his captor's id, until_ms}
var mind_ready_local := 0.0  # (a guest's) the clock at which his glove is ready again, as the host told him
## Denarii are scarce: a bout pays well under half of the web game's tables, so a new sword
## is saved for over several fights, not bought after the first.
const PAY_SCALE := 0.5
## What a bout pays is a quarter more than that: he came to the boss with two knives, there had been
## too little to buy better (user: a little, ten per cent; then, a little more yet: the money hardly
## paid for the physician and a better weapon both). Only what is paid goes up: what follows the
## list (the physician's prices, Body.price_unit) stays where it was.
const PAY_RAISE := 1.25
## What `points` of a stage's list are paid as.
static func paid(points: float) -> int:
	return int(round(points * PAY_SCALE * PAY_RAISE))
## The crowd's purse: up to this share of the stage's pay more for a lively bout (Spectacle.heat),
## nothing for a dull one. Small, so it spurs a man on without paying for the campaign.
const CROWD_BONUS := 0.25
const PLAYER_BLEED := 0.6
## The campaign won and begun again (the rudis in hand): each time round the foes are tougher
## by LAP_TOUGH and the beasts bigger by LAP_SCALE.
const LAP_TOUGH := 0.3
const LAP_SCALE := 0.1
var lap := 1
## A boss of men late in the campaign (past as many bouts as the bosses' table holds, four to a
## boss: the 36th): the steel set in place of the bronze and iron, and a coating of his own on
## his weapon.
const RETURN_ARMOR := ["steelLorica", "murmilloHelm", "steelGreaves", "manica"]
const RETURN_ARMOR_OFF := ["helmet", "lorica", "greaves", "manica"]
const RETURN_COAT := {"cyclops": "fire", "minotaur": "venom", "giant": "frost", "titan": "fire", "talos": "fire", "medusa": "venom"}
var kills := {}
## The party's own tallies of the bout, by name (PartyGlory: the kills, the friends lifted, the
## limbs left on the sand), the one the crowd crowned at its end, and the one who wears the laurel
## through it (the crowd's favourite of the bout before: the host's word, opts "crowned").
var party_tally := {}
var favourite_now := ""
var crowned := ""
var rng := RandomNumberGenerator.new()
var next_id := 1
var training: Dictionary = {}
var headless := false
var guest_bot_on := false
var guest_bot_target = null   # an entity the guest's bot goes for, in place of the nearest enemy (FriendPilot's quarrels in the yard)
var input_acc := 0.0
var probe_input := {}      # a test's own hands for a guest without a screen (tests/net_lat_guest.gd); empty: none
var fair_force := false    # a test's: the room is taken to be people fighting each other (see _fair_active)
var _fair_lines := {}      # host: entity id -> the wait on his hands (InputDelay)
var _fair_hold := {}       # host: peer id (1: the host) -> how long his hands are held, in a fight of people against each other
var _fair_ping := {}       # host: peer id -> his round trip as the host reads it (smoothed, ms)
var _fair_t := 0.0
const FAIR_EVERY := 0.25
const FAIR_STEP := 0.004   # a wait is changed only by this much or more (the line's round trip wobbles by a few ms)
var _players_by_frame := false   # host: the players' fighters go out from _process, once a frame
var _player_snap_t := -1.0
var predictor := MovePredictor.new()   # guest: his own man walked ahead of the host's word (see _predict_own)
var pred_f = null           # the fighter the predictor is for
var pred_w := 0.0           # how far the prediction is shown (0..1: it eases in and out as he can and cannot walk on his own legs)
var pred_baked := {}        # his bodies (parts, weapons) -> what is added to where the host's snapshots have them
var puppets := {}           # guest: body -> [from, to, t0, length]: drawn between the host's snapshots
var guest_pending := {}     # guest: id -> the spawn of a fighter not built yet (its "_said": what the host said of him meanwhile, said again once he is in)
var _guest_queue: Array = []   # guest: the host's spawns still to build, one at a time
var _joining := 0           # host: players whose fighters are being built (over the frames) as they join: their places are kept
var _guest_building := false
var snap_t := -1.0
var snap_gap := SNAP_EVERY / 120.0
var guest_bot: Bot
var social: Social
var items: Items
var throwables: Throwables
var spectacle: Spectacle
var hazards: Hazards
var decrees: Array = []
var dec: Dictionary = Decrees.combine([])
var lion_t := -1.0
var loose_ids := {}              # net id -> loose weapon (host and guests alike)
var next_wid := 1
var hazard_specs: Array = []
var _map_obs: Array = []   # the footprints of the map's cover (ArenaMap.obstacles_of), told to the bots with the world
var _map_id := ""          # the map the arena is ("" for the colosseum's round)
var props_gone: Array = []  # the numbers of the map's props broken so far (ArenaMap.breakables_of: told to one who joins late)
var _taken := []           # the map's places given out in the last seconds ([{p, r, t}]: map_place): who comes in with others is not put on them
const MAP_PLACE_HOLD := 3.0
var modes: Modes = null
var fx: Fx
var bone_drip_t := 0.0
var drip_t := 0.0
var drag_t := 0.0
var _drag_last := {}   # part -> where it last left a furrow
var _slammed := {}     # torso -> when it last left the hollow of a fall
var _tip_prev := {}    # weapon -> [where its tip was, in which physics frame]: the sand's answer to a blade that comes down on it (_sand_strikes)
var _strike_t := {}    # weapon -> when it last threw the sand up
var breaths: Array = []
var attract := false            # the menu backdrop: bots only, an orbiting camera
var hero: Fighter = null        # the menu's champion, posing in front of the fight
var hero_inp := {}
var hero_cam := {}              # {pos, look}: a fixed shot instead of the orbit
var cam_aiming := false         # the camera was along a throw's or a draw's aim last frame
var tags := {}                  # fighter -> Label3D: a player's name over his head
var rules: BoutRules = null     # Bread & Circuses: the bout's special rules
var killcam: KillCam = null
var tut: Tutorial = null
var yard: YardPlay = null
var mcount := {}                # mission events by the local player this fight
var hit_by_me := {}
var last_local_inp := {}
var last_hit_of := {}           # fighter -> the last hit it took (for the kill cam)
var circus := {}                # {bout, day, bout_index, mods, fortune}

## The menu's champion: a fighter outside the fight (no bot, not a target) who just stands.
## `still`: a mannequin for the dressing screen. He settles once, then stands frozen; dressed
## again, the new body takes the old one's exact pose (parts and weapons) and stays frozen, so
## nothing jitters, falls or flings its weapons when a choice changes.
func add_hero(pos: Vector3, yaw_: float, lo: Dictionary, color: Color, skin = null, still := false, build := "") -> Fighter:
	var pose := {}
	var old = hero if hero and is_instance_valid(hero) else null
	if old and still and old.get_meta("frozen", false):
		for p in old.parts:
			pose[p.part_name] = p.global_transform
		for side in old.weapons:
			if old.weapons[side]:
				pose["w" + side] = old.weapons[side].global_transform
	if old:
		# His arms are not his children (they lie in the world beside him): put away with him,
		# or every change on the dressing screen left a sword and a shield on the sand.
		for w in old.weapons.values():
			if w and is_instance_valid(w):
				for l in w.chain_links:
					if is_instance_valid(l):
						l.queue_free()
				if w.chain_head and is_instance_valid(w.chain_head):
					w.chain_head.queue_free()
				w.queue_free()
		old.queue_free()
	hero = Fighter.new()
	add_child(hero)
	var o := {"name": "Champion", "slot": 7, "team": 9, "team_color": color}
	if skin != null:
		o["skin"] = int(skin)
	o["build"] = build
	hero.build(pos, yaw_, _resolve_loadout(lo), o)
	# A soft light on his face from the camera's side: the sun is behind him on the dressing
	# screen, and the face, hair and beard being chosen were in shadow.
	var fill := get_node_or_null("HeroFill") as OmniLight3D
	if fill == null:
		fill = OmniLight3D.new()
		fill.name = "HeroFill"
		fill.omni_range = 4.5
		fill.light_energy = 1.3
		fill.light_color = Color(1.0, 0.92, 0.82)
		fill.shadow_enabled = false
		add_child(fill)
	fill.position = pos + Vector3(1.5, 1.9, -1.9)
	hero.set_meta("anchor", hero.torso.global_position)
	hero.set_meta("still", still)
	hero_still_t = 1.6 if still else -1.0
	if not pose.is_empty():
		for p in hero.parts:
			if pose.has(p.part_name):
				p.global_transform = pose[p.part_name]
		for side in hero.weapons:
			if hero.weapons[side] and pose.has("w" + side):
				hero.weapons[side].global_transform = pose["w" + side]
		for p in hero.parts:
			p.snap_drawing()
		for side in hero.weapons:
			if hero.weapons[side]:
				hero.weapons[side].snap_drawing()
		_freeze_hero(true)
	return hero

var hero_still_t := -1.0

## The champion on the dressing screen turned round where he stands by `a` (radians), to be
## seen from every side (user): every body of him and of what he holds turned about the upright
## through his middle, held as he stands; and he faces that way from now on.
func turn_hero(a: float) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	var piv: Vector3 = hero.torso.global_position
	var r := Basis(Vector3.UP, a)
	var bodies: Array = hero.parts.duplicate()
	for side in hero.weapons:
		if hero.weapons[side]:
			bodies.append(hero.weapons[side])
	for b in bodies:
		var t: Transform3D = b.global_transform
		b.global_transform = Transform3D(r * t.basis, piv + r * (t.origin - piv))
		b.snap_drawing()
	hero.yaw = wrapf(hero.yaw + a, -PI, PI)

## The fight behind the menus begins again in place: the fighters (and what they dropped, cut
## off or threw) are cleared away and a fresh lot come in; the arena, the camera and the
## champion stay as they are.
func restart_attract(opts: Dictionary) -> void:
	for e in entities.duplicate():
		_remove_entity(e)
	me = null
	for n in get_children():
		if (n is Weapon or n is VoxelPart) and not _is_hero_body(n):
			n.queue_free()
	over = false
	if Modes.handles(mode):
		modes = Modes.new(self, mode)
		modes.setup(opts)

## The menu backdrop: a man who has lain a while is taken away and a fresh one walks on, one
## at a time a few seconds apart. (The whole lot was cleared and four men built again in one
## frame when a round ended: two seconds with the menu frozen, user.)
var attract_cool := 0.0
const ATTRACT_DOWN := 4.0
const ATTRACT_GAP := 3.0
func _attract_tick(dt: float) -> void:
	attract_cool -= dt
	for e in entities:
		if not is_instance_valid(e.f):
			continue
		if e.f.alive and not e.f.is_beaten():
			e.down_t = 0.0
			continue
		e.down_t = float(e.get("down_t", 0.0)) + dt
		if e.down_t < ATTRACT_DOWN or attract_cool > 0.0:
			continue
		attract_cool = ATTRACT_GAP
		var spec: Dictionary = e.spec.duplicate(true)
		spec.erase("id")
		var a := randf() * TAU
		spec.pos = Vector3(cos(a) * 6.0, 0.1, sin(a) * 6.0)
		spec.yaw = atan2(-spec.pos.x, -spec.pos.z)
		var was_me: bool = me == e
		_remove_entity(e)
		var ne = spawn_fighter(spec)
		if was_me:
			me = ne
		# What the fallen dropped does not pile up behind the menus for ever.
		var loose: Array = combat.loose_weapons.filter(func(w): return is_instance_valid(w))
		while loose.size() > 6:
			var w = loose.pop_front()
			combat.loose_weapons.erase(w)
			w.queue_free()
		return

func _is_hero_body(n: Node) -> bool:
	if hero == null or not is_instance_valid(hero):
		return false
	return hero.parts.has(n) or hero.weapons.values().has(n)

func _freeze_hero(on: bool) -> void:
	var bodies: Array = hero.parts.duplicate()
	for side in hero.weapons:
		if hero.weapons[side]:
			bodies.append(hero.weapons[side])
	for b in bodies:
		b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		b.freeze = on
		b.linear_velocity = Vector3.ZERO
		b.angular_velocity = Vector3.ZERO
	hero.set_meta("frozen", on)

## The smooth skin over the bodies (VoxelSkin) is set aside for now: bodies are drawn as plain
## voxels whatever the saved setting. True brings back the menu option and the smooth default.
const SMOOTH_BODIES_OFFERED := false

## The match's start, with a note in the performance record of what the players waited for (FpsMeter.note).
func setup(opts: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	_setup(opts)
	FpsMeter.note("match setup: %s as %s, %d men in %.0f ms%s" % [mode, role, entities.size(), float(Time.get_ticks_usec() - t0) / 1000.0, (", %d more on their way in" % coming) if coming > 0 else ""])

func _setup(opts: Dictionary) -> void:
	# Bodies smooth-skinned or as plain voxels (Settings, Graphics; VA_BODIES overrides).
	var bodies := OS.get_environment("VA_BODIES") if OS.has_environment("VA_BODIES") else (str(Save.get_value("settings", {}).get("bodies", "smooth")) if SMOOTH_BODIES_OFFERED else "blocky")
	VoxelPart.smooth_skin = bodies == "smooth"
	Fighter.stance_level = Fighter.stance_level_of(Save.get_value("settings", {}).get("stance", Fighter.stance_default_word))   # (Settings, Game: how a man stands when still; one for the match, the host's: a guest only draws what the host simulates)
	mode = opts.get("mode", "campaign")
	stage = int(opts.get("stage", 1))
	coop = bool(opts.get("coop", false))
	lap = maxi(1, int(opts.get("lap", Save.get_value("coop_lap" if coop else "lap", 1)))) if mode == "campaign" else 1
	role = opts.get("role", "local")
	crowned = String(opts.get("crowned", "")) if role != "guest" else ""
	training = opts.get("training", {})
	circus = opts.get("circus", {})
	headless = opts.get("headless", false)
	set_series(opts.get("series"))
	paired_bout = bool(opts.get("pr", false)) or mode == "tourney"
	if opts.get("tr") is Dictionary and not (opts.tr as Dictionary).is_empty():
		set_bracket(opts.tr, String(opts.get("tr_mine", "")), 4.5 if bool(opts.get("tr_draw", false)) else 0.0)
	rng.seed = int(opts.get("seed", stage * 1009 + 7))
	fx = Fx.new(headless)
	add_child(fx)
	arena = Arena.new()
	add_child(arena)
	# (The arena: the one the start names, a map for a campaign bout whose ladder entry names one, the colosseum otherwise; a map under its own sky.)
	var arena_id := arena_for(mode, opts.get("arena", campaign_arena(stage, int(opts.get("bout", 0))) if mode == "campaign" and role != "guest" else ArenaMap.COLOSSEUM))
	arena.build(arena_id, not headless, ArenaMap.sky_of(arena_id, str(opts.get("sky", "noon"))) if ArenaMap.has(arena_id) else str(opts.get("sky", "noon")))
	combat = Combat.new()
	add_child(combat)
	social = Social.new(self)
	gaze = Gaze.new(self)
	ashes = Ashes.new(self)
	add_child(ashes)
	items = Items.new()
	items.headless = headless
	add_child(items)
	throwables = Throwables.new(self)
	add_child(throwables)
	items.on_event = throwables.on_item
	spectacle = Spectacle.new(self)
	if not headless:
		jupiter_fx = JupiterFx.new(self)
		add_child(jupiter_fx)
		gaze_fx = GazeFx.new()
		add_child(gaze_fx)
	# The kill cam, if the player wants it (Settings): alone, the host and every guest each tape
	# the fight as they see it and replay the best kill at its end.
	if (opts.get("killcam", false) or (not headless and bool(Save.get_value("settings", {}).get("killcam", true)))) and not opts.get("autopilot", false) and not attract:
		killcam = KillCam.new(self)
		add_child(killcam)
	hazards = Hazards.new()
	add_child(hazards)
	# The Emperor's decrees: chosen by the host (or the test), told to the guests with "start".
	var ids: Array = opts.get("decrees", [])
	var decree_n := Modes.decree_count(mode, opts)
	if not opts.has("decrees") and role != "guest" and decree_n > 0 and (mode == "ffa" or opts.get("decree_setting", "sometimes") != "off"):
		ids = Decrees.roll(1.0 if mode == "ffa" or opts.get("decree_setting") == "always" else 0.6, decree_n, rng).map(func(d): return d.id)
	decrees = ids.map(func(i): return Decrees.by_id(str(i))).filter(func(d): return not d.is_empty())
	dec = Decrees.combine(decrees)
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, dec.gravity)
	if dec.timeScale != 1.0:
		Engine.time_scale = dec.timeScale
	combat.chip_mult = dec.chip
	var hspecs: Array = opts.get("hazards", [])
	if not opts.has("hazards") and not dec.hazards.is_empty():
		hspecs = Hazards.random_specs(dec.hazards, rng)
	if ArenaMap.has(arena.theme):   # (a map's own traps run on it all the bout: the guests are told them with the start)
		hspecs = hspecs + ArenaMap.hazards_of(arena.theme)
	hazards.build(hspecs)
	hazard_specs = hspecs
	_map_obs = ArenaMap.obstacles_of(arena)
	_map_id = arena.theme if ArenaMap.has(arena.theme) else ""
	# The map's props that can be broken: the host's blows on them are told to the guests (a guest breaks nothing by himself: Combat is off for him), and which are gone is kept for one who comes late.
	props_gone = []
	if role != "guest":
		for b in ArenaMap.breakables_of(arena):
			(b as Breakable).hit.connect(_on_prop_hit)
			(b as Breakable).broke.connect(_on_prop_broke)
	if bool(opts.get("props", false)) and role != "guest" and not NO_PROP_MODES.has(mode) and not bool(opts.get("tutorial", false)) and not attract:
		_spawn_props()
	lion_t = 5.0 if dec.lions else -1.0
	spectacle.drops_on = role != "guest" and decree_n > 0
	combat.hit.connect(_on_hit)
	combat.chip.connect(func(c): if role == "host": _send_weapon_vox(c.weapon, c.indices))
	combat.clang.connect(_on_clang)
	if not headless:
		input = PlayerInput.new()
		add_child(input)
		cam = CameraRig.new()
		add_child(cam)
		CameraRig.clear_on = bool(Save.get_value("settings", {}).get("camSight", true))   # (Settings: the camera's place in a fight)
	if role == "guest":
		combat.enabled = false
		guest_bot_on = bool(opts.get("autopilot", false))
		if mode == "yard":
			yard = YardPlay.new(self)   # the stalls and their prompts; the host spawns the keepers
			yard.scenery()              # (the board by the gate reads what the host sends: yard_next)
		if bool(opts.get("hold", false)):
			# The host holds his start for everyone (his "start" said so): this guest builds the men he is told of behind the veil and says when he has, then the host says "go".
			hold = true
			_hold_on()
			get_tree().create_timer(HOLD_MOST_S).timeout.connect(_hold_timeout)
		return
	if Modes.handles(mode):
		modes = Modes.new(self, mode)
		modes.setup(opts)
		if not decrees.is_empty():
			_banner("The Emperor decrees", ", ".join(dec.names.map(func(dn): return Loc.t(String(dn)))))
		return
	# Players: the local one, then a fighter for every friend in the room.
	var lo: Dictionary = opts.get("loadout", {"main": "gladius", "off": "roundShield"})
	var campaign := mode == "campaign"
	# (Where they come in: on a map the west gate's places, the first the host's own; in the colosseum where they always stood, south of the middle, the friends in a row beside him.)
	var my_at := map_place("a", 0) if on_map() else Vector3(0, 0, -6)
	me = spawn_fighter({"kind": "local", "name": opts.get("name", "Gladiator"), "loadout": lo, "team": 0, "pos": my_at, "yaw": ArenaMap.face_middle(my_at) if on_map() else 0.0, "worn": opts.get("worn", {}), "skin": opts.get("skin"), "build": opts.get("build", ""), "color": opts.get("color"), "mods": opts.get("mods", {}), "body": Body.sanitize(opts.get("body", {})) if campaign or mode == "yard" else null})
	me.inventory = opts.get("inventory", {})
	# The yard with a screen: the friends' men are built over the frames that follow its start, not all before its first frame (the user's record: "match setup: yard as host,
	# 8 men in 1484 ms", a stop of 1.6 s); the host's own man is in at once. Each is in the place he would have had (the host's man first, then the friends in order) and has his kit
	# when he is in, and the boards by the gate are written again for the party when the last is. Without a screen, and in a fight, every man is built in the frame that asks, as before.
	var friends_staged: bool = mode == "yard" and stage_start() and not opts.get("peers", []).is_empty()
	var staged_peers := []
	var kits := {}
	for p in opts.get("peers", []):
		var peer_at := map_place("a", entities.size() + staged_peers.size()) if on_map() else Vector3(1.2 * float(entities.size() + staged_peers.size()), 0, -6)
		var pspec := {"kind": "remote", "peer": p.id, "name": p.name, "loadout": p.get("loadout", {"main": "gladius"}), "team": 0, "pos": peer_at, "yaw": ArenaMap.face_middle(peer_at) if on_map() else 0.0, "skin": p.get("skin"), "build": p.get("build", ""), "mods": p.get("mods", {}), "worn": clean_worn(p.get("worn")) if campaign or mode == "yard" else {}, "body": Body.sanitize(p.get("body", {})) if campaign or mode == "yard" else null}
		if friends_staged:
			staged_peers.append(pspec)
			kits[int(p.id)] = Net.sanitize_kit(p.get("kit", {}))
			continue
		var pe = spawn_fighter(pspec)
		pe.inventory = Net.sanitize_kit(p.get("kit", {}))
	if friends_staged:
		var on_peer := func(pe):
			var id := int(pe.get("peer", -1))
			if Net.active() and not Net.peers.has(id):
				drop_peer(id)   # (he left while his man was being built: Net.peer_left found no man of his to take away)
				return
			pe.inventory = kits.get(id, {})
			if coming == 0:
				players_count = humans().size()   # (the party as it is now, one who left on the way not counted)
				_send_yard_next()
		bring_in(staged_peers, on_peer, true)
	players_count = 1 + opts.get("peers", []).size()
	# Tests and attract mode: the player's fighter fights by itself.
	if opts.get("autopilot", false):
		me.bot = Bot.new(me.f, float(opts.get("autopilot_diff", 0.9)), "standard", 99)
	if mode == "campaign":
		# (The bout chosen at the gate: the ladder's own, another of its stretch, the crowd's fight.)
		stage_info = Data.stage(stage, players_count, int(opts.get("bout", 0)), bool(opts.get("crowd", false)))
		_spawn_round(0)
		if stage_info.get("duel", false):
			var first: Array = stage_info.get("rounds", [[]])[0]
			var sub := "For the crowd: %s" if stage_info.get("crowd", false) else ("One on one: %s" if first.size() <= 1 else "Together: %s")
			_banner(stage_info.get("title", Loc.t("Bout %d") % stage), Loc.t(sub) % stage_info.get("foe_name", Loc.t("your opponent")))
		else:
			_banner(stage_info.get("title", Loc.t("Stage %d") % stage), "Round 1 of 3")
	elif mode == "training":
		_spawn_training()
		if opts.get("tutorial", false):
			tut = Tutorial.new(self)
			tut.setup()
	elif mode == "circus":
		_setup_circus(opts)
	elif mode == "yard":
		yard = YardPlay.new(self)
		yard.setup()
		_send_yard_next()
		if Net.active() and Net.room_kind == Net.KIND_ARENA:
			_banner("The friends' yard", "Shop and train as you like: money is no object here, your campaign is not touched · the gate opens the Arena's fights")
		else:
			_banner("The Ludus yard", "Walk to a station and press G · dummies and throwing boards to play · the gate shows the fights on offer")
	if not decrees.is_empty():
		_banner("The Emperor decrees", ", ".join(dec.names.map(func(dn): return Loc.t(String(dn)))))

# ---------- Spawning ----------

## The arena a campaign bout is fought in: the map its ladder entry names (Ladder.BOUTS, `arena`), else the colosseum. None names one yet: the maps are Training's, until the owner says
## which bouts are fought where.
static func campaign_arena(st: int, bout_: int) -> String:
	var info := Data.stage(st, 1, bout_, false)
	return ArenaMap.clean_choice(Ladder.bout(int(info.get("bout", st))).get("arena", ArenaMap.COLOSSEUM))

## The arena a fight of `mode_` is fought in when `asked` is asked for: a map only where the fight is one a map can hold (its own scenery and rules are the colosseum's in the yard, the
## games of the circus and the first lesson), and only one the game knows (what a start from another machine names is made safe here).
const NO_MAP_MODES := ["yard", "circus"]
static func arena_for(mode_: String, asked) -> String:
	var a := String(asked) if asked is String or asked is StringName else ArenaMap.COLOSSEUM
	if ArenaMap.has(a) and NO_MAP_MODES.has(mode_):
		return ArenaMap.COLOSSEUM
	return a if a != "" else ArenaMap.COLOSSEUM

## The arena's loose things (MapProps: an amphora, a stool, a wheel, a pitchfork, a bust...) put where the arena has them: things a man picks up, strikes with, throws and breaks (the owner:
## "make sure there are things that can be destroyed and that the players can pick up, use and strike with"). Only where the start asks for them (`opts.props`: Menu.start does, for
## every fight a player begins; a fight set up by hand, a test or the replay check, is as it was), never in the yard, the circus's games or the first lesson. The host's, or a lone
## game's: the guests are told each as they are told any loose weapon (_sync_loose).
const NO_PROP_MODES := ["yard", "circus"]
func _spawn_props() -> void:
	for r in MapProps.places(_map_id if _map_id != "" else String(arena.theme)):
		var kind := String(r.kind)
		var d := MapProps.design(kind)
		if d.is_empty():
			continue
		var up: bool = MapProps.UPRIGHT.has(kind)
		var p := fit_place(r.pos as Vector3, 0.7)
		var w := spawn_loose_weapon(d, Vector3(p.x, MapProps.DROP_STANDING if up else MapProps.DROP_LYING, p.z))
		if w:
			w.rotation = Vector3(0.0 if up else PI * 0.5, float(r.yaw), 0.0)

## A blow on a prop of the map (Breakable.hit, the host's or a lone game's): the guests are told it, with whether the prop went of it, and do the same to theirs (Breakable.told).
const PROP_J_MAX := 2000.0
func _on_prop_hit(prop: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	if role == "host":
		Net.send_all("mapb", prop_row(prop, at, J, dir))

## The host's word of a blow on a prop, as it is sent: [its number, where (x, y, z), how hard, the way it went (x, y, z), whether the prop went of it, how many broke in that second].
static func prop_row(prop: Breakable, at: Vector3, J: float, dir: Vector3) -> Array:
	return [prop.pid, snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(minf(J, PROP_J_MAX), 0.1), snappedf(dir.x, 0.01), snappedf(dir.y, 0.01), snappedf(dir.z, 0.01), prop.hp <= 0.0, mini(prop.crowd, 255)]

func _on_prop_broke(prop: Breakable) -> void:
	if not props_gone.has(prop.pid):
		props_gone.append(prop.pid)

## A guest's: the host's word of a blow on a prop ("mapb": [number, where x y z, how hard, the way x y z, gone]), made safe; and of the props gone before he came ("mapb_all": numbers).
func _guest_prop(data) -> void:
	if not (data is Array) or (data as Array).size() < 9:
		return
	for k in 8:
		if not (data[k] is float or data[k] is int) or not is_finite(float(data[k])):
			return
	var b := ArenaMap.breakable(arena, int(data[0]))
	if b == null:
		return
	var h := ArenaMap.half_of(_map_id) + Vector2(8.0, 8.0)
	var at := Vector3(clampf(float(data[1]), -h.x, h.x), clampf(float(data[2]), -2.0, 30.0), clampf(float(data[3]), -h.y, h.y))
	var dir := Vector3(float(data[5]), float(data[6]), float(data[7])).limit_length(1.0)
	b.told(at, clampf(float(data[4]), 0.0, PROP_J_MAX), dir, data[8] is bool and data[8], clampi(int(data[9]), 0, 255) if (data as Array).size() > 9 and data[9] is int else 0)

func _guest_props_gone(data) -> void:
	if not (data is Array):
		return
	for v in (data as Array).slice(0, 256):
		if v is int or v is float:
			var b := ArenaMap.breakable(arena, int(v))
			if b != null:
				b.away()

## Whether the bout is fought on a map with places of its own to come in at (ArenaMap `spawn`): the Temple Court, the Hippodrome. Not the colosseum's round.
func on_map() -> bool:
	return _map_id != "" and ArenaMap.has_spawns(_map_id)

## A place on the map for one who comes in now (the owner: "the enemies and the players are to come in at places that make sense on the map", "for up to eight real players and bots"):
## the `i`-th of a list of the map's (`a`: the west gate's, the players and the first side; `b`: the east gate's, the foes and the second side; `ring`: spread over the court, everyone for
## himself), a great one (`big`: a beast, a giant, a boss) from his side's two clear places first. Never one given out in the last seconds to another who comes in with him
## (ArenaMap.spawn_pick: the next free of the list). Asked only where `on_map()`.
func map_place(list: String, i: int, big := false) -> Vector3:
	_taken = _taken.filter(func(k): return time - float(k.t) < MAP_PLACE_HOLD)
	var n := _taken.size()
	var p := ArenaMap.spawn_pick(_map_id, list, i, big, _taken)
	for k in range(n, _taken.size()):
		_taken[k].t = time
	return p

## `p` (a place worked out for the colosseum's round: where a decree's beast is let in, where a gift falls from the Emperor's box) on a map: the nearest ground of the court that no cover
## stands on. `p` itself in the colosseum.
func fit_place(p: Vector3, margin := 0.8) -> Vector3:
	return ArenaMap.free_near(_map_id, _map_obs, p, margin) if _map_id != "" else p

## spec: {kind, name, loadout, team, pos, yaw, mods, personality, diff, color, boss, worn}
func spawn_fighter(spec: Dictionary):
	var mk := _new_fighter(spec)
	var f: Fighter = mk[0]
	f.build(spec.pos, spec.get("yaw", 0.0), _resolve_loadout(spec.loadout), mk[1])
	return _fighter_in(f, spec)

## The same, brought in while a fight goes on (training's next foe as one dies): built a part a
## frame, out of the world (not moving, not drawn, not struck) until he is whole, then in. Built
## in one frame, a man was a stop of a quarter of a second (user: the frames dropped as men bled
## and burnt to death). The entity when he is in, null if the match went first.
func spawn_fighter_staged(spec: Dictionary):
	var f = await _build_apart(spec)
	if f == null:
		return null
	return _bring_in(f, spec)

## A man built over the frames that follow, out of the world (not moving, not drawn, not struck) and not yet one of the match's:
## `_bring_in` makes him one when it is time. Null if the match went first.
func _build_apart(spec: Dictionary):
	var mk := _new_fighter(spec)
	var f: Fighter = mk[0]
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.visible = false
	var opts: Dictionary = mk[1]
	opts.staged = true
	await f.build(spec.pos, spec.get("yaw", 0.0), _resolve_loadout(spec.loadout), opts)
	if not is_instance_valid(f) or not is_inside_tree() or over:
		if is_instance_valid(f):
			f.queue_free()
		return null
	return f

## A man built apart, into the world (and into the match), in the one frame.
func _bring_in(f: Fighter, spec: Dictionary):
	f.process_mode = Node.PROCESS_MODE_INHERIT
	f.visible = true
	for p in f.parts:
		p.snap_drawing()
	return _fighter_in(f, spec)

## Training's next foe, built over the frames that follow while the fight goes on.
func _respawn_staged(spec: Dictionary, training_: String) -> void:
	var ne = await spawn_fighter_staged(spec)
	if ne:
		ne.training = training_

## Foes brought into a fight that is going on (a bout's second wave, its next round, a wave of
## the endless arena, of a hunt, of the party's bouts): each built over the frames that follow,
## out of the world until whole, one after another (spawn_fighter_staged, spawn_beast_staged),
## not all of them in the frame that called for them: a man is a third of a second of work, a
## lion half, and a wave of four was a stop of two seconds in the middle of the fight (user: the
## frame rate drops in a fight). `coming` counts those not yet in: no round or wave is won while
## its foes are still on their way (_check_round, Endless.check, Modes.check). `on_in`: called
## with each as it comes in. Only the host's or a lone player's game with a screen, once the
## fight is on (staging): a guest builds what the host sends as it always did, and without a
## screen (the tests, the benchmark fights) every foe is built in the frame that calls for him,
## as before, so a fight plays out the same to the bit.
var coming := 0
var stage_in := true        # (false: never staged)
var stage_always := false   # (a test's: staged without a screen too, from the first frame)
## (The e2e's `--staged`: a game without a screen builds as one with a screen does, to see the staged builds against real guests.)
static var screen_emulated := false
static func _has_screen() -> bool:
	return screen_emulated or DisplayServer.get_name() != "headless"

func staging() -> bool:
	return stage_in and role != "guest" and (stage_always or (not headless and _has_screen() and time > 1.0))

## The yard's own people (its dummies and the keepers of its stalls: YardPlay.setup) are built over the first frames of the
## yard, not all before its first frame: with a screen from the start (a fight's first foes are there at its first
## frame, the yard's people need not be), on the host's or a lone player's game only.
func stage_start() -> bool:
	return stage_in and role != "guest" and (stage_always or (not headless and _has_screen()))

## A guest builds what the host spawns the same way: one after another, a part a frame, and not all in the frame the
## spawn message came in. Built in one go a man was 130 ms, an armoured one up to 700, a lion half a second, and the
## eleven of a free-for-all at its start stopped a guest's game for 1.6 to 2.4 seconds (the load test, `net_load.sh`);
## a wave in a bout stopped every guest at once, in the middle of the fight.
func guest_staging() -> bool:
	return role == "guest" and stage_in and (stage_always or (not headless and _has_screen()))

## A foe waits at the gate while the host cannot afford one more (user: the endless arena with eight players ran at 40% of its speed with sixteen on the sand, a step of 12 to 14 ms for the
## 8.3 there is, whatever the processor: his record's SLOW lines). With what a step costs now (Net.step_ms) and one man's share of it, if one more man would take the step over GATE_BUDGET_MS (or the
## room is over its budget already) the foe is held back, never while fewer than GATE_MIN_FOES are on the sand, and only a foe: the players are not held. The foes come in as the others fall: the wave is all of it, not all of it at
## once. A host that keeps up is not touched (and the tests', without a screen, never ask: bring_in builds them at once).
const GATE_BUDGET_MS := 7.6   # the 8.3 ms a step has, less what a heavy moment asks (the record: 7.6 ms a step was 93% of the speed, 8.5 was 83%, 9.8 was 66%)
const GATE_MIN_FOES := 2
## The frames a second the gate keeps room for (the owner's choice, after the second diagnostic report: docs/PERF_RESEARCH.md, section 19). A budget of 7.6 ms a step is 912 ms of every
## second for the steps and 88 for the frames: whatever was saved in a step was spent on more foes at once, and a full room sat at the edge of its slow motion however fast the code.
const GATE_FPS := 45.0

## What a step may cost for the frames to have their share of a second: GATE_FPS frames of `rest_ms` each (what a frame costs beside its steps: Net.rest_ms) and 120 steps.
## Never more than GATE_BUDGET_MS; the old budget while no frame has been read (a game with no screen).
static func gate_budget(rest_ms: float) -> float:
	if rest_ms <= 0.0:
		return GATE_BUDGET_MS
	return minf(GATE_BUDGET_MS, (1000.0 - GATE_FPS * rest_ms) / 120.0)
var gate_cost_ms := -1.0   # (a test's: the step's cost to hold the gate by, instead of the room's)
var gate_held := 0         # the foes held at the gate now
## Near what a step may cost, the foes come in one at a time. A foe let in costs little while he walks to the fight, and the step's cost is a smoothed one: all eight of a wave were
## let in while the step read 4.0 ms of the 5.5 it might, and five seconds later, all of them fighting, it was 7.5 and the picture at 15 to 17 frames a second for eight seconds of every
## wave (the owner's third report, docs/PERF_RESEARCH.md section 22). So where one more man would bring the step within a quarter of its budget, the next foe waits until the last one
## let in has been on the sand GATE_SETTLE_S: by then the step says what he costs. A host far from its budget is not touched, nor the first GATE_MIN_FOES of a wave.
const GATE_SETTLE_S := 4.0
const GATE_NEAR := 0.75
var _gate_in_t := -1000.0   # when the last foe was let in (the game's clock)
var _gate_turn := false     # the gate's last "no" was a foe waiting his turn, not a step over its budget (the record says which)

## Whether the next foe waits his turn: the steps cost `step_ms` with `men` alive, `foes` of them foes, of the `budget` a step has, and the last foe was let in `since_s` ago.
static func foe_gate_waits(step_ms: float, men: int, foes: int, budget: float, since_s: float) -> bool:
	if step_ms <= 0.0 or men < 2 or foes < GATE_MIN_FOES or since_s >= GATE_SETTLE_S:
		return false
	return step_ms * (1.0 + 1.0 / float(men)) > budget * GATE_NEAR

## Whether a foe is held: the steps cost `step_ms` with `men` alive on the sand, `foes` of them foes; `over`: the room is over its budget for good (Net.overloaded).
static func foe_gate_holds(step_ms: float, men: int, foes: int, over := false, budget := GATE_BUDGET_MS) -> bool:
	if step_ms <= 0.0 or men < 2 or foes < GATE_MIN_FOES:
		return false
	return over or step_ms * (1.0 + 1.0 / float(men)) > budget

func _foe_gate_holds() -> bool:
	var men := 0
	var foes := 0
	for e in entities:
		if is_instance_valid(e.f) and e.f.alive:
			men += 1
			if int(e.team) == ENEMY_TEAM:
				foes += 1
	# (A test's own cost is held against the old budget; the room's against what leaves the frames their share.)
	_gate_turn = false
	if foe_gate_holds(gate_cost_ms if gate_cost_ms >= 0.0 else Net.step_ms, men, foes, gate_cost_ms < 0.0 and Net.overload_on and Net.overloaded, GATE_BUDGET_MS if gate_cost_ms >= 0.0 else gate_budget(Net.rest_ms)):
		return true
	# (And near the budget, one at a time: the room's own cost only, a test's is what the test says it is.)
	_gate_turn = gate_cost_ms < 0.0 and foe_gate_waits(Net.step_ms, men, foes, gate_budget(Net.rest_ms), time - _gate_in_t)
	return _gate_turn

func bring_in(specs: Array, on_in := Callable(), at_start := false) -> void:
	if not (staging() or (at_start and stage_start())):
		for spec in specs:
			var e0 = spawn_beast(spec) if spec.get("kind", "") == "beast" else spawn_fighter(spec)
			if e0 and on_in.is_valid():
				on_in.call(e0)
		return
	# The start of a game in a room waits for everyone (see `hold`): the men of the start are counted, and the world does not begin until they are all in and every guest has built them too.
	var held_start := at_start and _hold_wanted()
	if held_start:
		_begin_hold()
		start_coming += specs.size()
	coming += specs.size()
	var left := specs.size()
	var t_in := Time.get_ticks_usec()
	for spec in specs:
		if over or not is_inside_tree():
			break
		# (A foe, not the goat out of a pot nor the first round's, comes in when the host can afford him.)
		if not at_start and int(spec.get("team", -1)) == ENEMY_TEAM and not bool(spec.get("harmless", false)) and _foe_gate_holds():
			gate_held += 1
			FpsMeter.note("%s: a step costs %.1f ms of the %.1f it may (a frame's rest %.1f ms), %d men on the sand" % ["a foe waits his turn at the gate (one at a time near the budget)" if _gate_turn else "foes held at the gate",
				gate_cost_ms if gate_cost_ms >= 0.0 else Net.step_ms, GATE_BUDGET_MS if gate_cost_ms >= 0.0 else gate_budget(Net.rest_ms), Net.rest_ms, entities.filter(func(x): return is_instance_valid(x.f) and x.f.alive).size()])
			while _foe_gate_holds() and not over and is_inside_tree():
				await get_tree().create_timer(0.25).timeout
			gate_held -= 1
			if over or not is_inside_tree():
				break
		if not at_start and int(spec.get("team", -1)) == ENEMY_TEAM and not bool(spec.get("harmless", false)):
			_gate_in_t = time
		var e = null
		if spec.get("kind", "") == "beast":
			e = await spawn_beast_staged(spec)
		else:
			e = await spawn_fighter_staged(spec)
		left -= 1
		coming -= 1
		if e and on_in.is_valid():
			on_in.call(e)
		if held_start:
			start_coming -= 1
			_check_assembled()
	coming -= left
	if held_start and left > 0:
		start_coming -= left
		_check_assembled()
	if at_start and left == 0:
		FpsMeter.note("%s are all in: %d in %.0f ms" % ["the friends' men" if specs.all(func(s): return s.get("kind", "") == "remote") else "the first of the bout's foes", specs.size(), float(Time.get_ticks_usec() - t_in) / 1000.0])

## The start of a game in a room waits for everyone (user: "why can't they all be there before the map is shown, and only then the screen change to it? that they come in one by one makes
## the start unequal"). The friends' men of a start are built over the frames that follow it (`bring_in`: eight men built in the one frame were a stop of 1.5 s), and while they were, the map was
## on the screen and the fight on: the first man in could walk, the last came in four or five seconds after, and a guest saw it all later still. Now the world is held from the first frame
## (the physics asleep and nothing of the match asked, `_physics_process`), the menu's veil is on the screen (`StartVeil`), and the men are built a good share of every frame (the veil hides
## it and the picture is not drawn: `HOLD_BUILD_US`). When the host has every man in he says "assembled"; each guest says "ready" when he has built them all too; the host says "go": the veil
## comes off and the fight begins for everyone at once. A guest who does not answer is waited for `HOLD_GUESTS_S`; a start not done in `HOLD_MOST_S` is begun as it stands. Only in a room, with
## a screen (a game without one builds every man in the frame that asks and has nothing to wait for), and only for the men a start brings in (`bring_in`'s `at_start`).
signal released             # the hold is over: the game begins (the menu takes its veil off)
var hold := false
var hold_always := false    # (a test's: held as a room's host does, without a room)
var start_coming := 0       # the men of the start still being built
var _assembled := false     # (the host's) every man of the start is in
var _hold_waiting := {}     # (the host's) the guests who have not said they are ready
var _hold_t0 := 0
var _hold_used := false     # (a match is held once, at its start: not again when a bout's first round is called a second time)
var hold_stats := {}        # how the hold ended: {why, men, ms} (what the e2e reads, and the record says)
var _held_calls: Array = [] # what the start would have said (its banner), said when it begins
var _hold_budget := 0
var _assembled_seen := false   # (a guest's) the host has said every man is in
var _ready_sent := false
const HOLD_BUILD_US := 30000
const HOLD_GUESTS_S := 20.0
const HOLD_MOST_S := 60.0

## Whether the host's start will be held, told to the guests in "start" (`opts` as `Menu._start_match` has them): a room and a screen.
static func start_hold_expected(opts: Dictionary) -> bool:
	return String(opts.get("role", "local")) == "host" and not bool(opts.get("headless", false)) and _has_screen() and Net.active() and not (opts.get("peers", []) as Array).is_empty()

func _hold_wanted() -> bool:
	return role == "host" and stage_start() and not _hold_used and (hold_always or (Net.active() and not Net.peers.is_empty()))

func _begin_hold() -> void:
	if hold:
		return
	hold = true
	_hold_used = true
	_hold_on()
	get_tree().create_timer(HOLD_MOST_S).timeout.connect(_hold_timeout)

## The world asleep and not drawn, the staged builds given the frames (a guest's too).
func _hold_on() -> void:
	_hold_t0 = Time.get_ticks_msec()
	PhysicsServer3D.set_active(false)
	Net.sim_held = true
	_hold_budget = Physique.budget_us
	Physique.budget_us = HOLD_BUILD_US
	if is_inside_tree():
		get_viewport().disable_3d = true

func _hold_off() -> void:
	PhysicsServer3D.set_active(true)
	Net.sim_held = false
	Physique.budget_us = _hold_budget
	if is_inside_tree():
		get_viewport().disable_3d = false

func _hold_timeout() -> void:
	_release("it took too long")

func _guests_timeout() -> void:
	_release("the guests were waited for long enough")

## How far the start is: the men in, and the men the start has (the guest's: the men the host said that he has built and has still to build).
func hold_progress() -> Vector2i:
	var built := entities.filter(func(e): return is_instance_valid(e.f)).size()
	return Vector2i(built, built + (guest_pending.size() if role == "guest" else start_coming))

## The start has `n` more men to wait for (the yard's own people, who are built after the friends), or `-n` of them are in: counted with the others while the start is held.
func hold_count(n: int) -> void:
	if not hold:
		return
	start_coming = maxi(0, start_coming + n)
	if n < 0:
		_check_assembled()

## The host: every man of the start is in. Said to the guests, who answer when they have built them too.
func _check_assembled() -> void:
	if not hold or _assembled or start_coming > 0 or over or not is_inside_tree():
		return
	_assembled = true
	_hold_waiting = {}
	if Net.active():
		for id in Net.peers:
			_hold_waiting[int(id)] = true
		Net.send_all("assembled", {})
	FpsMeter.note("the start is built: %d men in %.0f ms, %d guests to say they have built them too" % [entities.size(), float(Time.get_ticks_msec() - _hold_t0), _hold_waiting.size()])
	if _hold_waiting.is_empty():
		_release("everyone is in")
	else:
		get_tree().create_timer(HOLD_GUESTS_S).timeout.connect(_guests_timeout)

## A guest says he has built them all (the host's).
func hold_ready(from: int) -> void:
	_hold_waiting.erase(from)
	if hold and _assembled and _hold_waiting.is_empty():
		_release("everyone is ready")

## The game begins: for the host and for a guest who is told so. What the start would have said is said now.
func _release(why := "") -> void:
	if not hold:
		return
	hold = false
	_hold_off()
	if role == "host" and Net.active():
		Net.send_all("go", {})
	hold_stats = {"why": why, "men": entities.size(), "ms": Time.get_ticks_msec() - _hold_t0}
	FpsMeter.note("the game begins (%s): %d men, %d ms after the start" % [why, entities.size(), int(hold_stats.ms)])
	var calls := _held_calls
	_held_calls = []
	for c in calls:
		c.call()
	released.emit()

## A guest: the host has said every man is in; when this guest has built them he says so.
func _guest_ready_check() -> void:
	if _assembled_seen and not _ready_sent and guest_pending.is_empty() and not _guest_building:
		_ready_sent = true
		Net.send_host("ready", {})

## A fighter made for `spec` (in the tree, not yet built) and how he is to be built.
func _new_fighter(spec: Dictionary) -> Array:
	# Pieces designed at the armourer's bench come with the spec (a guest has never seen them).
	if spec.get("loadout") is Dictionary and spec.loadout.get("armor_defs") is Dictionary:
		Armory.register(spec.loadout.armor_defs)
	# A decree on the weapons or the bodies goes into the spec, so guests build the same man.
	if role != "guest" and not decrees.is_empty():
		var lo_k: String = dec.get("loadout", "")
		if lo_k != "":
			var lo2 := Decrees.loadout(lo_k, rng)
			spec.loadout = {"main": lo2.main, "off": lo2.off, "armor": spec.loadout.get("armor", []) if spec.loadout is Dictionary else []}
			spec.erase("worn")
		var mods: Dictionary = spec.get("mods", {}).duplicate()
		for k in dec.mods:
			mods[k] = dec.mods[k]
		spec.mods = mods
	var f := Fighter.new()
	add_child(f)
	var opts := {"name": spec.name, "slot": int(spec.get("slot", entities.size())), "team": spec.team, "mods": spec.get("mods", {}), "boss": spec.get("boss", false), "bot": spec.kind == "bot"}
	if spec.get("skin") != null:
		opts["skin"] = int(spec.skin)
	if spec.get("build") is String:
		opts["build"] = spec.build
	if spec.get("color") != null:
		opts["team_color"] = Color.hex(int(spec.color) << 8 | 0xff)
	elif spec.team == ENEMY_TEAM:
		opts["team_color"] = Color(0.19, 0.19, 0.19)
	if spec.get("body") is Dictionary:
		opts["body"] = Body.sanitize(spec.body)
	return [f, opts]

## A built fighter into the fight: his weapons' chips and his armour's wear, and the entity.
func _fighter_in(f: Fighter, spec: Dictionary) -> Dictionary:
	# Chips the weapons came in with (the campaign's arms, unmended): the arms' own weapon only,
	# never a blade arm the physician riveted in its place (the sword's chips, laid on it by
	# index, tore out its grip and the arm had nothing to swing: user, no control of the arm).
	for side in spec.get("worn", {}):
		if f.weapons.get(side) and not f.fixed_hand[side]:
			f.weapons[side].remove_voxels(spec.worn[side])
	# And the plates his armour came in without.
	if spec.get("loadout") is Dictionary and spec.loadout.get("armor_wear") is Dictionary:
		f.apply_armor_wear(spec.loadout.armor_wear)
	if role == "guest":
		f.make_puppet()
	elif spec.kind == "remote" or spec.kind == "local":
		# A player bleeds slower than the bots, time enough to see the wound and answer it.
		f.mods.bleed = float(f.mods.get("bleed", 1.0)) * PLAYER_BLEED
		f.spare = _may_spare
		f.player = true
		f.sturdy_arms = not _extreme()   # (his arms crack before they break: Fighter.ARM_CRACK_GRACE)
	# The crowd's favourite of the bout before wears the laurel (the host's word; a guest draws it as
	# the spawn says, a plain yes and nothing else).
	if role != "guest" and (spec.kind == "remote" or spec.kind == "local") and crowned != "" and String(spec.get("name", "")) == crowned:
		spec["wreath"] = true
	if spec.get("wreath") is bool and bool(spec.wreath):
		f.set_wreath(true)
	if spec.kind == "bot":
		f.foe_dmg = clampf(float(spec.get("foe_dmg", 1.0)), 1.0, 3.0)   # (a party's foe lands harder: Data.duel)
	var e := {"id": spec.get("id", next_id), "f": f, "kind": spec.kind, "team": spec.team, "peer": spec.get("peer", -1), "boss": spec.get("boss", false), "spec": spec}
	next_id = maxi(next_id, e.id) + 1
	if spec.kind == "bot":
		e.bot = Bot.new(f, clampf(float(spec.get("diff", 0.7)), 0.1, 1.0), spec.get("personality", "standard"), rng.randi())
	f.gravity = dec.gravity
	_register(e)
	if (spec.kind == "remote" or spec.kind == "local") and not headless:
		_name_tag(f, String(spec.get("name", "")))
	return e

## A player's name floats over his head, in the yard and in the fight alike (not over your own,
## which the camera rides behind; the host's and the guests' over theirs).
func _name_tag(f, text: String) -> void:
	if text == "" or tags.has(f):
		return
	var l := Label3D.new()
	l.text = text
	l.font = UIStyle.serif(2)
	l.font_size = 48
	l.pixel_size = 0.004
	l.outline_size = 12
	l.modulate = Color(0.96, 0.9, 0.72)
	l.outline_modulate = Color(0.1, 0.06, 0.03, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	l.visible = false   # shown once it has a head to float over (_update_tags)
	add_child(l)
	tags[f] = l

func _update_tags() -> void:
	for f in tags.keys():
		var l: Label3D = tags[f]
		if not is_instance_valid(f):
			if is_instance_valid(l):
				l.queue_free()
			tags.erase(f)
			continue
		var own: bool = me != null and me.f == f and not attract
		l.visible = f.alive and not own
		if not l.visible:
			continue
		l.modulate = Color(1.0, 0.86, 0.5, 0.7) if f.get("untouchable") else Color.WHITE   # (a man at a stall: gold, and faint)
		var top: VoxelPart = f.head if f.get("head") and is_instance_valid(f.head) and not f.head.severed else f.torso
		l.global_position = top.global_position + Vector3(0, top.half_ext.y + 0.3 * float(f.S), 0)

## The body turns after the eyes, not in jumps with every twitch of the mouse: it closes most
## of the gap in a few steps, never faster than a fighter can wheel round, and the arms and the
## blade (aimed in the body's frame) come round with it.
static func ease_yaw(cur: float, to: float, dt: float) -> float:
	var d := wrapf(to - cur, -PI, PI)
	return cur + clampf(d * minf(1.0, dt * 16.0), -11.0 * dt, 11.0 * dt)

func spawn_beast(spec: Dictionary):
	var b := Beast.new()
	add_child(b)
	b.build_beast(spec.beast, spec.pos, spec.get("yaw", 0.0), _beast_opts(spec))
	return _beast_in(b, spec)

## How a beast is built for `spec`.
func _beast_opts(spec: Dictionary) -> Dictionary:
	return {"name": spec.get("name", Data.beasts.get(spec.beast, {}).get("name", spec.beast)), "scale": spec.scale if spec.get("scale") != null else Data.beasts.get(spec.beast, {}).get("scale", 1.0), "boss": spec.get("boss", false), "team": spec.team, "seed": rng.randi()}

## The same, brought in while a fight goes on (bring_in, training's next beast as one dies): built
## a part a frame, out of the world (not moving, not drawn, not struck) until it is whole, then
## in, as spawn_fighter_staged brings a man. Built in one frame a lion was a stop of half a
## second. The entity when it is in, null if the match went first.
func spawn_beast_staged(spec: Dictionary):
	var b := Beast.new()
	add_child(b)
	b.process_mode = Node.PROCESS_MODE_DISABLED
	b.visible = false
	var opts := _beast_opts(spec)
	opts.staged = true
	await b.build_beast(spec.beast, spec.pos, spec.get("yaw", 0.0), opts)
	if not is_instance_valid(b) or not is_inside_tree() or over or b.torso == null:
		if is_instance_valid(b):
			b.queue_free()
		return null
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.visible = true
	for p in b.parts:
		p.snap_drawing()
	return _beast_in(b, spec)

## Training's next beast, built over the frames that follow while the fight goes on.
func _respawn_beast_staged(spec: Dictionary, training_: String) -> void:
	var nb = await spawn_beast_staged(spec)
	if nb:
		nb.training = training_

## A built beast into the fight: what it does to the match (its breath, its stomp, its cries), and
## the entity.
func _beast_in(b: Beast, spec: Dictionary) -> Dictionary:
	b.gravity = dec.gravity
	b.on_breath = _breath
	b.on_stomp = _stomp
	b.on_venom = _venom
	b.on_volley = _volley
	b.on_huff = func(bb):
		if fx and is_instance_valid(bb):
			fx.burst("smoke", bb.mouth_point(), 6, bb.mouth_dir() + Vector3(0, 0.4, 0), 0.5)
	b.on_strike = func(bb, p):
		# (One whoosh a strike, not one a step of a charge: the bull's horns swung every
		# frame of a charge and the whooshes piled into a roar of noise.)
		if time - float(bb.get_meta("whoosh_t", -9.0)) > 0.3:
			bb.set_meta("whoosh_t", time)
			sfx("whoosh", p.global_position, 0.6)
		# (Not a cry at every peck or swipe: Voices.call_gap.)
		if time - float(bb.get_meta("voice_t", -9.0)) > Voices.call_gap(bb.species):
			bb.set_meta("voice_t", time)
			say(bb, Voices.beast_call(bb.species), 0.9, "call")
	b.on_roar = func(bb):
		bb.set_meta("voice_t", time)
		say(bb, Voices.beast_call(bb.species), 1.2, "call")
		feed.emit(("%s beats its chest and roars!" if bb.species == "gorilla" else ("%s raises its spiked tail!" if bb.species == "manticore" else "%s trumpets and charges!")) % bb.display_name)
	b.on_thump = func(bb):
		sfx("thump", bb.torso.global_position, 1.0)
	if role == "guest":
		b.make_puppet()
	# A party's bout (Data.duel): a boss tougher and stronger for each friend, and every foe's blows harder and wits keener (a beast's skill is how soon it strikes again).
	if spec.get("hp_k") != null:
		b.mods.toughness = float(b.mods.get("toughness", 1.0)) * clampf(float(spec.hp_k), 1.0, 4.0)
	if spec.get("str_k") != null:
		b.mods.strength = float(b.mods.get("strength", 1.0)) * clampf(float(spec.str_k), 1.0, 4.0)
	b.foe_dmg = clampf(float(spec.get("foe_dmg", 1.0)), 1.0, 3.0)
	if spec.get("skill_k") != null:
		b.skill = clampf(b.skill * clampf(float(spec.skill_k), 1.0, 1.5), 0.0, 1.0)
	var e := {"id": spec.get("id", next_id), "f": b, "kind": "beast", "team": spec.team, "peer": -1, "boss": spec.get("boss", false), "spec": spec, "harmless": spec.get("harmless", false)}
	next_id = maxi(next_id, e.id) + 1
	_register(e)
	return e

func _register(e: Dictionary) -> void:
	entities.append(e)
	combat.fighters.append(e.f)
	e.f.died.connect(_on_death)
	e.f.stoned.connect(_on_stoned)
	e.f.stone_broke.connect(_on_stone_broke)
	_monster_aura(e)
	# One that stares (the Basilisk, Medusa): the host runs the stare (Gaze); a guest is told of it.
	e["gaze"] = Gaze.kind_of(e.f)
	if String(e.gaze) != "" and role != "guest":
		gaze.add(e)
	if role == "guest":
		e.f.stone_freeze = false   # (a guest's men are drawn from the host's snapshots: a statue there is held still by them)
	e.f.voxels_lost.connect(_on_voxels_lost)
	e.f.bone_bits_lost.connect(_on_bone_bits_lost)
	e.f.guts_spilled.connect(_on_guts_spilled)
	if e.f.has_signal("note"):
		e.f.note.connect(func(f, text):
			if me and f == me.f:
				feed.emit(text))
	if e.f.has_signal("took_up"):
		e.f.took_up.connect(_on_took_up)
		e.f.lodged.connect(_on_lodged)
	if e.f.has_signal("raged"):
		e.f.raged.connect(func(f):
			feed.emit(Loc.t("%s's eye is put out: he goes berserk!") % f.display_name)
			if Voices.giant_voice(f) == "cyclops":
				# The Cyclops has the one eye: a long scream, then he roars on as he rages blind.
				say(f, "scream", 2.0, "rage")
				f.set_meta("rage_t", time + 1.4)
			else:
				say(f, "scream", 1.6, "rage"))
	e.f.guts_pulled.connect(func(f, g):
		var en = entity_of(f)
		if role == "host" and en:
			Net.send_all("gutp", {"id": en.id, "g": g}))
	if role == "host":
		Net.send_all("spawn", _spawn_msg(e))

## The chips a guest says his weapons carry (Arms wear: R and L, voxel indices), as the host takes
## them: whole numbers only, never more than a weapon could have. (His blade came into the yard
## and the bout as new, the knocks of the last fight gone: user, weapon damage is not carried.)
static func clean_worn(raw) -> Dictionary:
	var out := {}
	if not (raw is Dictionary):
		return out
	for side in ["R", "L"]:
		var v = raw.get(side)
		if not (v is Array):
			continue
		var list := []
		for i in (v as Array).slice(0, 4096):
			if (i is int or i is float) and is_finite(float(i)) and int(i) >= 0:
				list.append(int(i))
		out[side] = list
	return out

## A guest who joins the room while it is in the yard: he gets the world as it stands, then a
## fighter of his own by the gate (its spawn reaches everyone, him included).
func add_peer(id: int, p: Dictionary) -> void:
	if role != "host":
		return
	Net.send_to(id, "start", {"mode": mode, "stage": stage, "coop": coop, "decrees": decrees.map(func(d): return d.id), "hazards": hazard_specs.filter(func(h): return not ArenaMap.MAP_HAZARDS.has(String(h.get("type", "")))), "keep": mode == "campaign" and CampaignRun.walks_in(stage, coop), "run": int(Save.get_value("run_seed", 0)),
		"arena": ArenaMap.clean_choice(_map_id), "sky": arena.time_of_day})
	for e in entities:
		if is_instance_valid(e.f):
			Net.send_to(id, "spawn", _spawn_msg(e))
	if not props_gone.is_empty():
		Net.send_to(id, "mapb_all", props_gone)
	var join_at := map_place("a", entities.size() + _joining) if on_map() else Vector3(1.2 * (entities.size() + _joining) - 3.0, 0, -6)
	var pspec := {"kind": "remote", "peer": id, "name": p.name, "loadout": p.get("loadout", {"main": "gladius"}), "team": 0, "pos": join_at, "yaw": ArenaMap.face_middle(join_at) if on_map() else 0.0, "skin": p.get("skin"), "build": p.get("build", ""), "mods": p.get("mods", {}), "worn": clean_worn(p.get("worn")) if mode == "yard" or mode == "campaign" else {}, "body": Body.sanitize(p.get("body", {})) if mode == "yard" or mode == "campaign" else null}
	# (A man built in one frame was a stop of the host's game, and so of every guest's: over the frames, as a wave is.)
	var pe = null
	if staging():
		_joining += 1
		pe = await spawn_fighter_staged(pspec)
		_joining -= 1
	else:
		pe = spawn_fighter(pspec)
	if pe == null:
		return   # (the match went first)
	pe.inventory = Net.sanitize_kit(p.get("kit", {}))
	for e in entities:
		e.erase("held_sig")   # (what everyone holds ready, to him too)
	players_count = humans().size()
	feed.emit(Loc.t("%s came into the yard") % p.name)
	_send_yard_next()
	if yard and yard.team_setup != null:
		Net.send_to(id, "teams", yard.team_setup.state())   # (the circles are on the sand for him too)

## The fights on offer at the gate (GateChoice), as many as the party is now (a friend more, a
## friend less, each bout is sized again), on the host's cards and on every guest's.
func _send_yard_next() -> void:
	if yard == null or role != "host":
		return
	yard.set_boards(YardPlay.board_texts(humans().size()))
	if Net.active():
		# (And the fights themselves, for a guest's gate screen to show: none at the demo's end.)
		var cs := int(Save.get_value("coop_stage", 1))
		var g := {"s": cs, "l": int(Save.get_value("coop_lap", 1)), "b": [] if Edition.demo_over(cs) else GateChoice.now(true).map(func(o): return [int(o.bout), String(o.kind)] + ([String(o.arena)] if o.has("arena") else []))}
		Net.send_all("yard_next", {"t": yard.next_text, "o": yard.board_texts_now, "g": g})

## A guest who left: his fighter goes, here and on every guest's screen.
func drop_peer(id: int) -> void:
	for e in entities.duplicate():
		if e.kind == "remote" and int(e.get("peer", -1)) == id and is_instance_valid(e.f):
			feed.emit(Loc.t("%s left") % e.f.display_name)
			_remove_entity(e)
			if role == "host":
				Net.send_all("despawn", {"id": e.id})
	players_count = humans().size()
	_send_yard_next()
	hold_ready(id)   # (a start waiting for him waits for him no more)

func _spawn_msg(e: Dictionary) -> Dictionary:
	var s: Dictionary = e.spec.duplicate(true)
	s["id"] = e.id
	s["pos"] = [e.f.torso.global_position.x, 0.0, e.f.torso.global_position.z]
	if s.kind == "local":
		s["kind"] = "remote"
		s["peer"] = 1
	return s

static func _resolve_loadout(lo: Dictionary) -> Dictionary:
	var out := {}
	for k in ["main", "off"]:
		var v = lo.get(k)
		if v is String and v != "":
			out[k] = Data.preset(v)
		elif v is Dictionary:
			out[k] = v
	out["armor"] = lo.get("armor", [])
	return out

## Blades of better metal as the stages go on (stages.js temperDesign).
static func temper(design: Dictionary, t) -> Dictionary:
	if design.is_empty() or t == null:
		return design
	var up := {"bronze": "steel", "iron": "steel"} if t == "steel" else {"bronze": "iron"}
	var d := design.duplicate(true)
	var vox := []
	for v in d.voxels:
		vox.append([v[0], v[1], v[2], up.get(v[3], v[3]) if v[4] != "grip" else v[3], v[4]])
	d.voxels = vox
	return d

## An enemy from a campaign entry: the type's kit plus the stage's armour, temper and skill.
## They come in through the gates (east and west, by turns), never out of thin air at your
## back: each a little way inside the gate it came through, the ones after it behind it.
## The campaign's foes come up the ladder by what they carry: each bout a weapon picked at
## random from those its stage can afford (by what it can do in a fight, Arms.power_price), from
## a dagger or a fish at the first bout to a warhammer late on; their skill, and their armour,
## grow with the bouts too. The stage's own men keep their loadout once it is within the budget.
const LADDER_WEAPONS := ["dagger", "fish", "chicken", "javelin", "plank", "gladius", "hammer", "axe", "spear", "trident", "chair", "longsword", "mace", "executionerAxe", "zweihander", "warhammer"]
static var _ladder_power := {}
static func weapon_budget(st: int) -> float:
	return 90.0 + 25.0 * float(maxi(1, st) - 1)

static func ladder_power(key: String) -> int:
	if not _ladder_power.has(key):
		_ladder_power[key] = Arms.power_price(Data.preset(key))
	return int(_ladder_power[key])

## A foe's main weapon for campaign bout `st`: from its own loadouts if one is within the bout's
## budget, else at random from the ladder's weapons that are (and not far below it, so later
## foes do not come with daggers).
static func ladder_weapon(st: int, own: Array, rng_: RandomNumberGenerator) -> String:
	var cap := weapon_budget(st)
	var fit := own.filter(func(k): return k != "" and ladder_power(k) <= cap)
	if not fit.is_empty() and rng_.randf() < 0.5:
		return fit[rng_.randi_range(0, fit.size() - 1)]
	var pool := LADDER_WEAPONS.filter(func(k): return ladder_power(k) <= cap and ladder_power(k) >= cap * 0.4)
	if pool.is_empty():
		# Past the dearest weapon's worth (late in the campaign) the budget buys anything: the
		# strongest few, never back down to a dagger.
		var by := LADDER_WEAPONS.duplicate()
		by.sort_custom(func(a, b): return ladder_power(a) > ladder_power(b))
		pool = by.filter(func(k): return ladder_power(k) <= cap).slice(0, 4)
		if pool.is_empty():
			pool = ["dagger"]
	return pool[rng_.randi_range(0, pool.size() - 1)]

## How much of a foe's skill (and how far up its armour) the campaign's bout `st` brings out.
static func ladder_skill(st: int) -> float:
	# A slow climb: the foes fight at their best from the 24th bout, not the ninth (their
	# toughness and weapons keep rising the whole way).
	return clampf(0.6 + 0.4 * float(st - 1) / 23.0, 0.6, 1.0)

## The second wave's foes as they will come: through the far gate (the odd slots).
func _late_specs(list: Array) -> Array:
	var out := []
	for i in list.size():
		out.append(enemy_spec(list[i], 2 * i + 1, 2 * (i + 1)))
	return out

## The foes of a campaign bout as the fight will bring them (the gate's cards stand them up:
## GateScreen), drawn as setup and _spawn_round draw them for a bout nobody seeded: the first wave,
## then the second. Each {"spec", "slot": his place among the fighters (a man's face is drawn from
## his name and it), "late": of the second wave}.
static func bout_foes(st: int, players: int, bout: int, crowd: bool, lap_ := 1) -> Array:
	var m := Match.new()
	m.mode = "campaign"
	m.stage = st
	m.lap = maxi(1, lap_)
	m.rng.seed = st * 1009 + 7
	var info := Data.stage(st, players, bout, crowd)
	var rounds: Array = info.get("rounds", [])
	var first: Array = rounds[0] if not rounds.is_empty() else []
	var out := []
	for i in first.size():
		out.append({"spec": m.enemy_spec(first[i], i, first.size()), "slot": players + i, "late": false})
		m.rng.randi()   # (his wits, or a beast's own chances, drawn as he is brought in: _fighter_in, _beast_opts)
	var late := m._late_specs(info.get("late", []))
	for i in late.size():
		out.append({"spec": late[i], "slot": players + first.size() + i, "late": true})
	m.free()
	return out

func enemy_spec(en: Dictionary, i: int, total: int) -> Dictionary:
	var gx := 1.0 if i % 2 == 0 else -1.0
	var row := i / 2
	var big: bool = en.has("beast") or en.get("boss", false)
	var depth := (3.2 if big else 1.6) + row * 1.1
	var pos := Vector3(gx * (Arena.RADIUS - depth), 0.1, (0.6 if row % 2 else -0.6) if total > 2 else 0.0)
	if on_map():
		# (A map: through the east gate, the foes' own, each at a place of his own; the second wave too: the west gate is the players'.)
		pos = map_place("b", i, big)
		pos.y = 0.1
	if en.has("beast"):
		var sc: float = float(en.scale) if en.get("scale") != null else float(Data.beasts.get(en.beast, {}).get("scale", 1.0))
		# (A party's bout, Data.duel: the boss's health and strength, a beast's as a man's, and every foe's damage and wits.)
		return {"kind": "beast", "beast": en.beast, "scale": sc * (1.0 + LAP_SCALE * (lap - 1)), "name": en.get("name", Data.beasts.get(en.beast, {}).get("name", en.beast)), "boss": en.get("boss", false), "team": ENEMY_TEAM, "pos": pos, "yaw": atan2(-pos.x, -pos.z),
			"hp_k": float(en.get("party_hp", 1.0)), "str_k": float(en.get("party_str", 1.0)), "foe_dmg": float(en.get("party_dmg", 1.0)), "skill_k": float(en.get("party_skill", 1.0))}
	var t := Data.enemy_type(en.get("e", "recruit"))
	var g: Dictionary = en.get("gear", {}) if en.get("gear") else {}
	var los: Array = t.get("loadouts", [{"main": "gladius"}])
	var lo: Dictionary = los[rng.randi_range(0, los.size() - 1)]
	var main: Dictionary = temper(Data.preset(lo.main), g.get("temper")) if lo.get("main") else {}
	var off: Dictionary = temper(Data.preset(lo.off), g.get("temper")) if lo.get("off") else {}
	# Later in the campaign foes come with coated weapons; the fire-thrower's always burns.
	var coat := "fire" if en.get("e", "") == "pyro" else ""
	if coat == "" and mode == "campaign" and stage >= 12 and rng.randf() < clampf((stage - 10) * 0.025, 0.0, 0.45):
		coat = Arms.COATINGS[rng.randi_range(0, Arms.COATINGS.size() - 1)]
	# A boss of men late in the campaign comes better armed than the bosses before him: steel on
	# him where they wore bronze and iron, and his weapon coated with his own.
	var returning: bool = en.get("boss", false) and mode == "campaign" and stage > int(Data.campaign.get("bosses", []).size()) * int(Data.campaign.get("bossEvery", 4))
	if returning:
		coat = RETURN_COAT.get(String(en.get("e", "")), "fire")
	# (Coatings are no longer sold at the smith, so Arms.can_upgrade says no to one; a foe's
	# weapon is coated straight, as a weapon coated before keeps its coating.)
	if coat != "" and not main.is_empty() and main.get("kind", "weapon") != "shield":
		main = main.duplicate(true)
		main.imbue = coat
	if en.get("loadout") is String and en.loadout != "":
		main = Data.preset(en.loadout)
		off = {}
	var ladder: bool = mode == "campaign" and not en.get("boss", false) and not (en.get("loadout") is String and en.loadout != "")
	# (An archer keeps his bow: the bout's weapon put in his hands, a Bowman came at a man with a
	# mace, user.)
	var shooter: bool = String(t.get("personality", "")) == "archer" or main.has("shoots")
	if ladder and not main.is_empty() and lo.get("main") and not shooter:
		var own: Array = los.map(func(x): return String(x.get("main", "")))
		var key := ladder_weapon(stage, own, rng)
		if key != String(lo.main):
			main = temper(Data.preset(key), g.get("temper"))
			# (A shield goes with its own man's loadout; from the fourth bout on.)
			if stage < 4 or key not in own:
				off = {}
		elif stage < 4:
			off = {}
	var armor: Array = lo.get("armor", []).duplicate()
	for x in g.get("armor", []):
		if not armor.has(x):
			armor.append(x)
	if ladder and stage <= 2:
		armor.clear()   # the first bouts' men fight in their tunics
	if returning:
		armor = armor.filter(func(x): return not RETURN_ARMOR_OFF.has(x)) + RETURN_ARMOR
	# (Medusa's snakes are her crown: no helm over them, whatever the stage's gear and a boss's steel say.)
	if MonsterLook.look_of(String(en.get("e", ""))) == "medusa":
		armor = armor.filter(func(x): return not MonsterLook.HELMS.has(String(x)))
	var names: Array = t.get("names", ["Gladiator"])
	var nm: String = Loc.t(String(en.get("name", names[rng.randi_range(0, names.size() - 1)])))
	if g.get("rank") and not en.get("boss", false):
		nm = Loc.t({"Veteran": "Veteran %s", "Champion": "Champion %s"}.get(String(g.rank), String(g.rank) + " %s")) % nm
	var mods: Dictionary = t.get("mods", {}).duplicate()
	for k in g.get("mods", {}):
		mods[k] = g.mods[k]
	for k in en.get("mods", {}):
		mods[k] = en.mods[k]
	# A gladiator of the campaign (a man: not a boss, a giant or a beast) grows with the bout in every ability the trainer teaches: the data gave his toughness and strength, Training.foe_mods
	# gives the other four. By the bout only: what the man he fights has been taught does not enter into it.
	if mode == "campaign" and not en.get("boss", false) and float(mods.get("bodyScale", 1.0)) <= 1.3:
		var grown := Training.foe_mods(stage)
		for k in grown:
			mods[k] = float(mods.get(k, 1.0)) * float(grown[k])
	if lap > 1:
		mods["toughness"] = float(mods.get("toughness", 1.0)) * (1.0 + LAP_TOUGH * (lap - 1))
		mods["strength"] = float(mods.get("strength", 1.0)) * (1.0 + 0.1 * (lap - 1))
	# A party's boss: tougher and stronger than himself for each friend (Data.duel), not instead of what he is.
	if en.has("party_hp"):
		mods["toughness"] = float(mods.get("toughness", 1.0)) * float(en.party_hp)
		mods["strength"] = float(mods.get("strength", 1.0)) * float(en.get("party_str", 1.0))
	var spec := {"kind": "bot", "name": nm, "loadout": {"main": main, "off": off, "armor": armor}, "team": ENEMY_TEAM, "pos": pos, "yaw": atan2(-pos.x, -pos.z), "mods": mods,
		"personality": t.get("personality", "standard"), "diff": float(t.get("diff", 0.8)) * float(g.get("diff", 1.0)) * (ladder_skill(stage) if ladder else 1.0) * float(en.get("party_skill", 1.0)), "color": t.get("color"), "boss": en.get("boss", false),
		"foe_dmg": float(en.get("party_dmg", 1.0))}
	# The giants of myth look the part (MonsterLook): one eye, a bull's head, tusks, a crown.
	var look := MonsterLook.look_of(String(en.get("e", "")))
	if look != "":
		mods["look"] = look
		mods["voice"] = String(en.e)
		spec["skin"] = MonsterLook.SKIN[look]
		for id in MonsterLook.WEARS[look]:
			if not armor.has(id):
				armor.append(id)
	return spec

func _spawn_round(r: int) -> void:
	round = r
	var rounds: Array = stage_info.get("rounds", [])
	if r >= rounds.size():
		return
	var list: Array = rounds[r]
	if staging() or (r == 0 and stage_start()):
		# (A later round's foes, while the players stand on the sand: over the frames that follow. The first round's too, with a screen: the
		# gates swing open and the foes come through them one after another, not all built before the bout's first frame, a stop of
		# some seconds at its start (user): the players are in at once, the foes within the first seconds.)
		var specs := []
		for i in list.size():
			specs.append(enemy_spec(list[i], i, list.size()))
		bring_in(specs, Callable(), r == 0)
	else:
		for i in list.size():
			var spec := enemy_spec(list[i], i, list.size())
			if spec.kind == "beast":
				spawn_beast(spec)
			else:
				spawn_fighter(spec)
	_open_gates(list.size())
	late_wave = stage_info.get("late", []).duplicate(true) if r == 0 else []
	late_specs = _late_specs(late_wave)
	late_at = time + Ladder.LATE_AFTER

## The bout's second wave (Ladder "late"): through the other gate, LATE_AFTER seconds in or as
## soon as the first wave is down, the horn and the feed its only warning (the board by the
## gate named the first wave alone: the surprise is the point).
func _spawn_late() -> void:
	var list := late_wave
	var specs := late_specs if late_specs.size() == list.size() else _late_specs(list)
	late_wave = []
	late_specs = []
	# (In the middle of the fight: over the frames that follow, bring_in.)
	bring_in(specs)
	if arena and arena.has_method("open_gate"):
		arena.open_gate(-1)
	sfx("horn", Vector3(-Arena.RADIUS, 2.0, 0), 0.6)
	feed.emit(Loc.t("The other gate opens: %s!") % Ladder.foe_name(list))

## The gates swing open as a wave comes in, with a blast of the horn.
func _open_gates(n: int) -> void:
	if arena and arena.has_method("open_gate"):
		arena.open_gate(1)
		if n > 1:
			arena.open_gate(-1)
	if n > 0:
		sfx("horn", Vector3(Arena.RADIUS, 2.0, 0), 0.6)

## A Bread & Circuses bout: its enemies (one more for every extra player), its rules, its intro.
func _setup_circus(opts: Dictionary) -> void:
	circus = opts.get("circus", {})
	var bout: Dictionary = circus.get("bout", {})
	var list := Circus.scaled_enemies(bout, players_count)
	for i in list.size():
		var spec := enemy_spec(list[i], i, list.size())
		if spec.kind == "beast":
			spawn_beast(spec)
		else:
			spawn_fighter(spec)
	_open_gates(list.size())
	rules = BoutRules.new(self, bout)
	rules.setup()
	_banner(String(bout.get("name", "Bout")), String(bout.get("intro", "")))
	if circus.get("fortune"):
		feed.emit(String(circus.fortune.get("text", "")))

## A decree in the middle of a bout (the Emperor's Whims).
func apply_decree(d: Dictionary) -> void:
	if d.is_empty():
		return
	decrees.append(d)
	dec = Decrees.combine(decrees)
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, dec.gravity)
	Engine.time_scale = dec.timeScale
	combat.chip_mult = dec.chip
	for e in entities:
		if is_instance_valid(e.f):
			e.f.gravity = dec.gravity
			for k in d.get("mods", {}):
				if k != "weaponScale" and k != "bodyScale":
					e.f.mods[k] = d.mods[k]
	_banner(String(d.get("name", "")), String(d.get("desc", "")))
	sfx("horn", Vector3.ZERO, 1.0)

## Something the local player did that a mission may count (yard.js missionEvent).
func mission_event(kind: String, n := 1) -> void:
	if mode == "yard" or mode == "training" or role == "guest":
		return
	mcount[kind] = int(mcount.get(kind, 0)) + n

func circus_status() -> String:
	var head := Loc.t("Day %s · bout %d") % [["I", "II", "III", "IV", "V", "VI", "VII"][clampi(int(circus.get("day", 0)), 0, 6)], int(circus.get("bout_index", 0)) + 1]
	var s := rules.status() if rules else ""
	return head + ((" · " + s) if s != "" else "")

## A sparring partner told not to fight (game.js trainingBehaviour): a dummy stands and faces
## you, a walker moves about without ever swinging, a defender keeps the shield up, sword still.
func _training_calm(e: Dictionary, inp: Dictionary, tgt) -> Dictionary:
	var calm := inp.duplicate()
	for k in ["power", "kick", "shove", "throw", "grab", "jump", "trip"]:
		calm[k] = false
	calm.thrust = 0.0
	calm.offThrust = 0.0
	calm.main = {"x": 0.1, "y": 0.25}
	if tgt:
		calm.faceAt = tgt.f.torso.global_position
	match String(e.training):
		"still":
			calm.mx = 0.0; calm.mz = 0.0; calm.sprint = false
		"defends":
			calm.off = {"x": -0.2, "y": 0.35}
	return calm

## In training you cannot die if you chose so: blood refills and nothing bleeds (game.js trainingTick).
func _training_tick(dt: float) -> void:
	if not training.get("immortal", true) or me == null or not is_instance_valid(me.f):
		return
	var f: Fighter = me.f
	f.blood = minf(100.0, f.blood + 40.0 * dt)
	for p in f.parts:
		p.bleed = 0.0
		p.artery = 0.0

const TRAINING_BOSSES := ["cyclops", "giant", "minotaur", "titan", "medusa", "talos"]
func _spawn_training() -> void:
	var who: String = training.get("enemy", "gladiator")
	for i in clampi(int(training.get("count", 1)), 1, 3):
		var pos := Vector3(i * 1.5, 0.1, 5.0)
		if who == "none":
			break
		var yaw := PI
		if on_map() and not who.begins_with("foe:"):
			# (A map: across the court from the player, by the east gate. A campaign foe has his place from enemy_spec.)
			pos = map_place("b", i, Data.beasts.has(who))
			pos.y = 0.1
			yaw = ArenaMap.face_middle(pos)
		var e
		var skill := float(training.get("difficulty", 0.5))
		if Data.beasts.has(who):
			e = spawn_beast({"beast": who, "team": ENEMY_TEAM, "pos": pos, "yaw": yaw})
			e.f.skill = skill
		elif who.begins_with("foe:"):
			# A campaign foe as he comes in the campaign, his own arms and size: the giant, the
			# Cyclops, a troll, an archer.
			var key := who.trim_prefix("foe:")
			var spec := enemy_spec({"e": key, "boss": TRAINING_BOSSES.has(key)}, 0, 1)
			if not on_map():
				spec.pos = Vector3(i * 3.0, 0.1, 6.0 if TRAINING_BOSSES.has(key) else 5.0)
				spec.yaw = PI
			spec.diff = skill   # the slider, not the campaign's stage
			e = spawn_fighter(spec)
		else:
			var w: String = training.get("weapon", "random")
			if w == "random":
				w = ["gladius", "axe", "spear", "mace"][rng.randi_range(0, 3)]
			e = spawn_fighter({"kind": "bot", "name": "Sparring partner", "loadout": {"main": "" if w == "fists" else w, "off": ""}, "team": ENEMY_TEAM, "pos": pos, "yaw": yaw, "diff": skill, "personality": "archer" if w == "bow" or w == "crossbow" else "standard"})
		if e:
			e.training = String(training.get("behaviour", "fights"))

# ---------- The loop ----------

# ---------- EXPERIMENTAL: the men's controls on the engine's worker threads ----------
## A fighter's control is four fifths of a step's scripts and the game runs it for one man after another on one core of a processor that has many. With this on (`-- --control-threads`,
## and the diagnostic test's steps_threads and fight_threads) the controls of the men who are only fighting (_threadable) are gathered while the loop goes over everyone and run
## together on the worker pool when it is done; the rest run where they always did. On four threads (two cores) a step of sixteen men costs a third less (docs/PERF_RESEARCH.md,
## section 17); a processor of six cores and more is what the test is to say.
## OFF by default, and for measuring only, for two reasons. The fight is not the same fight: every control held back to the loop's end and run in the same order is the same to the
## bit (tools/replay_check.sh), but the men's controls run in another order are not (no dice are drawn in a control: something one writes another reads, or the order their forces reach the physics in), so
## with threads no two runs are alike: a fair fight still, not a repeatable one. And what a control may not do from a thread (add a node, as picking a weapon up does; emit to the
## game's own listeners; fill a shared table for the first time) is kept off the threads by _threadable's list of the plain cases, which is a list made by hand and not yet a proof.
static var control_threads := false
## Another experiment, off in the game (`-- --control-half`; docs/PERF_RESEARCH.md, section 19): a man's control every other step, the step it runs standing for two (its `dt` doubled: the same
## pushes in a second, given half as often), half of the men on the even steps and half on the odd so that a step costs the same as the next. The bodies, their contacts and a blow's harm are
## stepped as ever, 120 times a second; what is thinned is how often a man's muscles are told what to do. A third off a step with sixteen fighting. It is not the same fight to the bit (the
## fingerprints differ from the first step), so it is not on without the owner's word.
static var control_half := false

## The orders of the step a man's control left out, with this step's: an order given for one step only (a jab, a kick, a throw let go) is not lost with the step it fell in.
static func merge_skipped(inp: Dictionary, skipped) -> Dictionary:
	if not (skipped is Dictionary):
		return inp
	var out := inp
	for k in skipped:
		if skipped[k] is bool and skipped[k] and not (inp.get(k) is bool and inp[k]) and (inp.get(k) == null or inp[k] is bool):
			if is_same(out, inp):
				out = inp.duplicate()
			out[k] = true
	return out
var _jobs := []          # [fighter, input] of this step, for the threads
var _job_dt := 0.0
static var pool_space: PhysicsDirectSpaceState3D = null   # (the space's state cannot be asked for from a thread: it is handed over)

## The physics space's state for a fighter's rays: the one handed to the threads while they run, else the world's own.
static func dss(n: Node3D) -> PhysicsDirectSpaceState3D:
	return pool_space if pool_space != null else n.get_world_3d().direct_space_state

## Whether a man's control this step is the plain work of standing and fighting, with none of the rare things in it that change the scene or speak to the rest of the game: a hand
## reaching for a weapon or wrenching one free, a grip or a swap asked for, something readied to throw, a net on him, a fall, a death near. And not in his first second (the tables
## that are filled at a first use are filled on the main thread).
func _threadable(f, inp: Dictionary) -> bool:
	if not (f is Fighter) or f is Beast or not f.alive or f.state != "stand" or f.limp or f.time < 1.0 or f.blood < 25.0:
		return false
	if f.reach.R != null or f.reach.L != null or f.held_item != null or f.throw_anim != null or f.net_timer > 0.0 or f.stowed.R != null or f.stowed.L != null:
		return false
	if inp.get("grip", false) or inp.get("swap", false):
		return false
	for w in f.weapons.values():
		if w != null and is_instance_valid(w) and w.stuck != null:
			return false
	return true

func _job(i: int) -> void:
	Thread.set_thread_safety_checks_enabled(false)   # (each thread touches its own man's bodies and no other's: the engine cannot know that)
	var j: Array = _jobs[i]
	(j[0] as Fighter).control(_job_dt, j[1])

func _run_jobs(dt: float) -> void:
	_job_dt = dt
	if _jobs.size() == 1:
		(_jobs[0][0] as Fighter).control(dt, _jobs[0][1])
	else:
		pool_space = (_jobs[0][0] as Node3D).get_world_3d().direct_space_state
		if combat:
			combat.beasts()   # (the one list every man's control reads, picked out here before the threads start: Combat.beasts)
		var id := WorkerThreadPool.add_group_task(_job, _jobs.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(id)
		pool_space = null
		# (What the threads asked of the physics waits in its queue until the main thread next speaks to it, and the step itself does not empty it first: the forces came a
		# step late. Emptied here, before anything else is done to those bodies.)
		PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS)
	_jobs.clear()

func _physics_process(dt: float) -> void:
	if social == null:
		return   # not set up (a Match made only to read its tables)
	if hold:
		PhysicsServer3D.set_active(false)   # (the start waits for everyone: nothing of the game is asked, and nothing wakes the world, a pause menu's closing included)
		return
	time += dt
	dead_t = (dead_t + dt) if (me != null and is_instance_valid(me.f) and not me.f.alive) else 0.0
	tick += 1
	if attract:
		_attract_tick(dt)
	if hero and is_instance_valid(hero) and hero.get_meta("frozen", false):
		pass
	elif hero and is_instance_valid(hero):
		if hero_still_t > 0.0:
			hero_still_t -= dt
			if hero_still_t <= 0.0:
				_freeze_hero(true)
		hero.control(dt, hero_inp)
		# He holds his mark: a soft spring on the torso, so the balance never walks him off.
		var d: Vector3 = hero.get_meta("anchor") - hero.torso.global_position
		var v: Vector3 = hero.torso.linear_velocity
		hero.torso.apply_central_force(Vector3(d.x * 600.0 - v.x * 60.0, 0, d.z * 600.0 - v.z * 60.0) * hero.torso.mass)
	if role == "guest":
		_update_streams(dt)
		throwables.update(dt)
		if not headless and items.has_nets():
			var seen := []
			for x in entities:
				if is_instance_valid(x.f):
					seen.append(x.f)
			items.update_guest_nets(dt, seen)
		for e in entities:
			if is_instance_valid(e.f) and _any_spots(e.f):
				Fire.tick(e.f, dt, false)
			if is_instance_valid(e.f) and e.f.stone_n > 0:
				Stone.tick(e.f, dt)
		if not ashes.heaps.is_empty():
			ashes.update(dt)   # (a guest only draws: the heaps glow and smoulder here too)
		_send_guest_input(dt)
		_drive_puppets()
		_predict_own(dt)
		if yard:
			yard.update(dt, last_local_inp)
		if modes:
			modes.fight_t += dt   # (a timed fight's clock on the HUD, kept as the host keeps it)
		return
	var local_inp := {}
	if modes and me == null and input:
		local_inp = input.sample(dt)
	_fair_update(dt)
	_roster_begin()
	if Fighter.lying_ground_on and tick % 4 == 0:
		_pass_lying()
	for e in entities:
		var f = e.f
		if not is_instance_valid(f):
			continue
		# The dead at rest are seen to now and then, not every step: each body lying still cost
		# as much as a man on his feet (eight of them and the game crawled, user). Anything that
		# moves one (a blow, a blast, a man treading on it) has it seen to again at once.
		if not f.alive and _at_rest(e, f, dt) and (tick + int(e.get("id", 0))) % REST_EVERY != 0:
			continue
		# And one who only stands where he is put, nobody near him nor watching him work (the
		# yard's keepers at their stalls, its dummies): each cost as much as a man in a fight, six
		# of them the yard's whole step five times over (user: the lobby's frame rate drops
		# sharply for nothing).
		if f.alive and e.get("harmless", false) and _stands_idle(e, f, dt):
			continue
		var inp := {}
		# Tests (and the tutorial) can drive any fighter by hand.
		var kind_: String = "drive" if e.has("drive") else String(e.kind)
		if kind_ == "drive":
			inp = e.drive.call(e)
			if inp.has("look"):
				f.yaw = float(inp.look.yaw)
		match kind_:
			"local":
				if e.has("bot"):
					var tl = nearest_enemy(e)
					if tl:
						var dl: Vector3 = tl.f.torso.global_position - f.torso.global_position
						f.yaw = atan2(dl.x, dl.z)
					inp = e.bot.update(dt, tl.f if tl else null, _world_of(e))
				else:
					inp = _fair_input(e, _player_input(f, dt))
					if inp.has("look"):
						f.yaw = ease_yaw(f.yaw, float(inp.look.yaw), dt)
			"remote":
				inp = _fair_input(e, Net.input_of(e.peer))
				# Which of his inputs he is walking by and for how many steps: his guest's model of him goes on from there
				# (the snapshot's last element; MovePredictor).
				var sq := int(inp.get("seq", -1))
				if sq != int(e.get("in_seq", -2)):
					e.in_seq = sq
					e.in_ticks = 0
				e.in_ticks = int(e.get("in_ticks", 0)) + 1
				if inp.has("look"):
					f.yaw = ease_yaw(f.yaw, float(inp.look.yaw), dt)
					# A guest sends his own crosshair; an older guest without one thrusts along his eyes.
					if not (inp.get("aimAt") is Vector3) and (float(inp.get("thrust", 0.0)) > 0.0 or float(inp.get("offThrust", 0.0)) > 0.0):
						var lk: Dictionary = inp.look
						inp.aimAt = f.head.global_position + Vector3(sin(float(lk.yaw)) * cos(float(lk.pitch)), sin(float(lk.pitch)), cos(float(lk.yaw)) * cos(float(lk.pitch))) * 6.0
			"bot" when not f.alive:
				pass   # the dead think no more (whatever a bot chose, his body takes no orders now)
			"bot":
				var tgt = nearest_enemy(e, true)
				var mt = e.get("manual_target")
				if mt != null and is_instance_valid(mt.f) and mt.f.alive and mt.team != e.team:   # (the man a bot was set on may have been taken off the sand since)
					tgt = mt
				if tgt:
					var d: Vector3 = tgt.f.torso.global_position - f.torso.global_position
					f.yaw = atan2(d.x, d.z)
					f.gaze = tgt.f.head.global_position
				inp = e.bot.update(dt, tgt.f if tgt else null, _world_of(e))
				if e.get("training", "fights") != "fights":
					inp = _training_calm(e, inp, tgt)
				# The Cyclops blinded bellows and roars every few seconds as he lashes about.
				if f.enraged and f.has_meta("rage_t") and time - float(f.get_meta("rage_t")) > float(f.get_meta("rage_gap", 2.4)):
					f.set_meta("rage_t", time)
					f.set_meta("rage_gap", rng.randf_range(2.2, 4.2))
					say(f, "scream", 1.4, "rampage")
			"beast":
				var tb = nearest_enemy(e, true)
				f.target = tb.f if tb else null
				if e.get("training", "fights") != "fights":
					f.target = null   # a beast told not to fight stands its ground
					f.watch = tb.f if tb else null   # (and looks at whoever stands by it: Beast.watch)
				# A beast on the hunt gives voice now and then, between its strikes.
				elif f.target and f.alive and time - float(f.get_meta("voice_t", -9.0)) > float(f.get_meta("voice_gap", 6.0)):
					f.set_meta("voice_t", time)
					# A pack does not all give voice at once: each of them the rarer the more of
					# its kind are about (a run of rats screeching was a din).
					var kin := entities.filter(func(o): return o.kind == "beast" and is_instance_valid(o.f) and o.f.alive and o.f.get("species") == f.species).size()
					f.set_meta("voice_gap", rng.randf_range(12.0, 24.0) * maxf(1.0, kin))
					say(f, Voices.beast_call(f.species), 0.7, "call")
		if modes and modes.frozen():
			inp = {"main": inp.get("main", {"x": 0.1, "y": 0.15}), "off": inp.get("off", {"x": -0.35, "y": 0.1}), "look": inp.get("look"), "throw": inp.get("throw", false), "charging": inp.get("charging", 0.0)}
			if inp.look == null:
				inp.erase("look")
		if e.kind == "local":
			local_inp = inp
		if inp.get("ability") is Dictionary:
			use_ability(f, inp.ability)
		if int(inp.get("useItem", -1)) >= 0:
			e.last_aim = inp.get("aimAt")
			e.last_aim_from = inp.get("aimFrom")
			throwables.use_item(e, int(inp.useItem))
		if inp.get("faceAt") is Vector3:
			var fd: Vector3 = inp.faceAt - f.torso.global_position
			f.yaw = atan2(fd.x, fd.z)
		if e.kind == "beast":
			f.control(dt)   # (a beast's control stays on the main thread: _threadable is the men's)
		else:
			# (The players, and a test's driven men; the yard's keepers are seen to by _stands_idle.)
			var player_like: bool = e.kind != "npc" and (kind_ == "local" or kind_ == "remote" or kind_ == "drive")
			if player_like and _human_idle(e, f, inp, dt):
				continue
			var cdt := dt
			if control_half:
				if ((Engine.get_physics_frames() + int(e.id)) & 1) == 1:
					e["inp_skipped"] = merge_skipped(inp, e.get("inp_skipped"))
					continue
				cdt = dt * 2.0
				if e.has("inp_skipped"):
					inp = merge_skipped(inp, e.inp_skipped)
					e.erase("inp_skipped")
			e.input = inp
			if ((tick + int(e.get("id", 0))) & 3) == 0:
				f.idle_ok = (((e.kind == "local" or e.kind == "remote") and not e.has("bot")) or Physique.giant_of(f) != "") and not _foe_within(e, f.torso.global_position, Fighter.IDLE_FOE)   # (Fighter.IDLE_AFTER: a human's man, or a giant of myth, bot or not, no foe near; not an autopilot's)
			inp = social.before(e, inp, cdt)
			f.arm_lod_ok = player_like and mode == "yard" and role != "guest"   # (the yard's men's arms at rest are seen to every other step: Fighter.arm_lod_ok)
			if control_threads and not control_half and _threadable(f, inp):
				_jobs.append([f, inp])
			else:
				f.control(cdt, inp)
	_roster_live = false
	if not _jobs.is_empty():
		_run_jobs(dt)
	social.after(dt)
	if modes:
		modes.update(dt, local_inp)
	spectacle.update(dt)
	if rules and not over:
		rules.update(dt)
	if yard:
		yard.update(dt, last_local_inp)
	if tut and not over:
		tut.update(dt, last_local_inp)
		if tut.finished:
			_end(true, "You are ready", "Next, the forge: how to make a weapon of your own.")
	hazards.update(dt)
	if _map_id != "":
		ArenaMap.tick(self, dt)
	if lion_t > 0.0:
		lion_t -= dt
		if lion_t <= 0.0:
			var den := map_place("b", 0, true) + Vector3(0, 0.08, 0) if on_map() else Vector3(0, 0.1, 12)
			spawn_beast({"beast": "lion", "team": ENEMY_TEAM, "pos": den, "yaw": ArenaMap.face_middle(den) if on_map() else PI})
			feed.emit("Lions' Den! Here comes the Emperor's pet.")
	if role == "host":
		_sync_loose()
	var chars := []
	for x in entities:
		if is_instance_valid(x.f):
			chars.append(x.f)
	items.update(dt, chars)
	_update_streams(dt)
	throwables.update(dt)
	throwables.update_shooters(dt)
	_materials_tick(dt)
	for e in entities:
		if is_instance_valid(e.f) and _any_spots(e.f):
			Fire.tick(e.f, dt, true)
		if is_instance_valid(e.f) and e.f.stone_n > 0:
			Stone.tick(e.f, dt)
	gaze.update(dt)
	if not ashes.heaps.is_empty():
		ashes.update(dt)
	if role == "host" and tick % SNAP_EVERY == 2:
		Net.send_all("isnap", items.snapshot(), false)
		var ls := []
		for id in loose_ids:
			var lw0 = loose_ids[id]
			if is_instance_valid(lw0):
				var lw: Weapon = lw0
				var lq := lw.global_transform.basis.get_rotation_quaternion()
				ls.append([id, snappedf(lw.global_position.x, 0.001), snappedf(lw.global_position.y, 0.001), snappedf(lw.global_position.z, 0.001), snappedf(lq.x, 0.001), snappedf(lq.y, 0.001), snappedf(lq.z, 0.001), snappedf(lq.w, 0.001)])
		for part in lsnap_messages(ls, hazards.snapshot()):
			Net.send_all("lsnap", part, false)
	if role == "host" and tick % SNAP_EVERY == 1:
		_sync_held()
	if role != "guest" and tick % 30 == 11:
		_send_board()
	if role == "host" and tick % 30 == 11:
		_send_fstat()
	if role != "guest" and tick % 120 == 37:
		_note_load()
	if role == "host":
		# A room that is not full: the players' fighters go out once a frame (_send_player_rows), the rest as below.
		_players_by_frame = Net.peers.size() > 0 and Net.peers.size() < 4 and entities.size() <= 10
	if role == "host" and tick % SNAP_EVERY == 0:
		# One fighter to a message: each fits in one packet (a whole snapshot was split into
		# fragments, and one lost fragment lost all of it).
		# A full room (many guests or many fighters): the players' fighters at the full rate, the
		# enemies every other time, which halves what goes up the host's line.
		var full := Net.peers.size() >= 4 or entities.size() > 10
		var odd := (tick / SNAP_EVERY) % 2 == 1
		for row in snapshot(false, 2 if _players_by_frame else 0):
			if full and odd:
				var re = entity_by_id(int(row[0]))
				if re != null and re.kind != "remote" and re.kind != "local":
					continue
			Net.send_all("snap", [row], false)
	if mode == "yard" and role != "guest":
		# Nobody bleeds in the yard: the wounds a bout left (and a friend's blade there) are
		# staunched, for the physician to see to (user: won the bout, bled to death in the yard).
		for e in entities:
			if e.has("stall_until"):
				if float(e.stall_until) <= time:
					e.erase("stall_until")
				_apply_stall(e)
			if is_instance_valid(e.f) and e.f is Fighter and e.f.alive:
				(e.f as Fighter).staunch()
	_read_fallen()
	_check_round(dt)

## Whether a dead body has lain still a while (nothing on it moving, nothing burning on it):
## then its parts may sleep, and it is looked after only every REST_EVERY steps.
const REST_EVERY := 15
const REST_AFTER := 1.5
func _at_rest(e: Dictionary, f, dt: float) -> bool:
	var still := true
	for p in f.parts:
		if not p.severed and (p.linear_velocity.length_squared() > 0.04 or not p.spots.is_empty()):
			still = false
			break
	e.rest_t = float(e.get("rest_t", 0.0)) + dt if still else 0.0
	var resting: bool = e.rest_t > REST_AFTER
	if resting:
		# Put to sleep: the physics wakes a part itself the moment anything touches or pushes it.
		for p in f.parts:
			if not p.severed and not p.sleeping:
				p.can_sleep = true
				p.sleeping = true
		# And what hangs on him by a strip or a joint (a flap of flesh, the links of his guts: Chunk.flap_of), with him: each is a body on a joint that never slept, and one
		# awake kept the parts it hung from awake with it, every step, for as long as he lay there (the second diagnostic report: late in a wave a room's step cost the same
		# with eight alive as with twelve; here, 57 of them on four dead men were 2.7 ms of a 9.5 ms step). Touched or pushed they wake and swing as they did.
		if int(e.get("hang_n", -1)) != Chunk.made:
			e.hang_n = Chunk.made
			e.hangers = Chunk.hanging_on(f)
		for c in e.hangers:
			if is_instance_valid(c) and c.flap_of != null and not c.sleeping and not c.freeze:
				c.sleeping = true
	elif e.has("hangers"):
		e.erase("hangers")
		e.erase("hang_n")
	return resting

## A man down on the sand is no wall to the legs of a man who walks on (user, a video: the player did not get over the men lying on the sand: stood against them, or got up on them and his knees folded and he went
## over). The dead are passed through (a standing man's parts do not meet the dead's layer, and the ground under his foot is the body's top), and a man down and alive is now ground to a foot too
## (Fighter._is_dead_ground), but he is a body of the living's layer, which the legs met: stepped on, the foot was on one thing and the shin against another, and in twelve walks of twenty the hips went down
## to a quarter of his height, one knee straight and the other folded under him. So while a man stands over or near one lying, his thighs and shins pass through the lying man's parts (a collision exception, each
## way); in a kick (kick_timer) or a stamp they meet him as ever, and the fists and the head always do. Seen to every fourth step. A giant's legs pass through him too (a giant walking on over a man down
## had his soles held up by the man's body and was drawn down to the sand at three metres a second, "both soles in the air", to a trunk half his height and his legs sunk to the knee: four walks in ten, as
## it has always been): the man is no ground to the giant, whose soles go down to the sand through him.
const PASS_NEAR := 1.7   # m (x his size): how near the trunks of the two for the legs to pass through (a man down: Fighter.LYING_GROUND_S)
var _passing := {}   # Fighter walking -> {Fighter lying: true}
func _pass_lying() -> void:
	var downs: Array = []
	for e in entities:
		var f = e.f
		if is_instance_valid(f) and f is Fighter and not (f is Beast) and f.alive and f.state == "down" and float(f.S) < Fighter.LYING_GROUND_S:
			downs.append(f)
	for w in _passing.keys():
		if not is_instance_valid(w):
			_passing.erase(w)
	for e in entities:
		var w = e.f
		if not is_instance_valid(w) or not (w is Fighter) or w is Beast:
			continue
		var have: Dictionary = _passing.get(w, {})
		var want := {}
		if w.alive and w.state == "stand" and w.kick_timer <= 0.0 and not downs.is_empty():
			var wp: Vector3 = w.torso.global_position
			for d in downs:
				if d == w or not is_instance_valid(d.torso):
					continue
				var dp: Vector3 = d.torso.global_position
				if Vector2(wp.x - dp.x, wp.z - dp.z).length() < PASS_NEAR * maxf(float(w.S), float(d.S)):
					want[d] = true
		for d in want.keys():
			if not have.has(d):
				_pass_pair(w, d, true)
		for d in have.keys():
			if not want.has(d):
				_pass_pair(w, d, false)
		if want.is_empty():
			_passing.erase(w)
		else:
			_passing[w] = want

func _pass_pair(w: Fighter, d, on: bool) -> void:
	if not is_instance_valid(d):
		return
	for sd in ["L", "R"]:
		for n in ["thigh" + sd, "shin" + sd]:
			var leg: VoxelPart = w.by_name.get(n)
			if leg == null or leg.severed:
				continue
			for dpart in d.parts:
				if dpart.severed or not is_instance_valid(dpart):
					continue
				if on:
					leg.add_collision_exception_with(dpart)
				else:
					leg.remove_collision_exception_with(dpart)

## Whether a man who harms nobody and only stands where he is put (`harmless`: a stall's keeper,
## a dummy) stands idle: on his feet where he stands, nothing burning on him, no player within
## IDLE_NEAR of him and, if he moves at his work (`works`: the trader over his wares, the
## physician at his table), none who may see him at it (_in_sight), for IDLE_AFTER. Then his
## parts sleep as he stands and he is not driven at all, until a player comes within IDLE_NEAR
## again, looks his way while he works, or anything touches him (the physics wakes what is
## touched: a thrown blade, a man walked into), when he is at once the man he was. Nothing seen
## changes: one who stands still stands as still asleep, and one at his work is at it whenever
## he is looked at. On the host, as all of him is: a guest draws him as he is told.
const IDLE_NEAR := 5.0
const IDLE_FAR := 6.0      # (as far again before he is let stand idle: no flicker at the edge)
const IDLE_AFTER := 1.0
func _stands_idle(e: Dictionary, f, dt: float) -> bool:
	if not (f is Fighter):
		return false
	var idle: bool = e.get("idle", false)
	var at: Vector3 = f.torso.global_position
	# (Whether a player is near: looked at every fourth step, a man walks a hand's breadth in that.)
	var near: bool = bool(e.get("knear", false))
	if tick - int(e.get("knear_tick", -99)) >= 4:
		e.knear_tick = tick
		var reach := IDLE_FAR if not idle else IDLE_NEAR
		near = false
		for h in entities:
			if (h.kind == "local" or h.kind == "remote") and is_instance_valid(h.f) and Vector2(h.f.torso.global_position.x - at.x, h.f.torso.global_position.z - at.z).length_squared() < reach * reach:
				near = true
				break
		if not near and e.get("works", false):
			near = _in_sight(at)
		e.knear = near
	if idle:
		# (Touched, his parts are awake again: a part of his own, or what he holds. The bodies tell it, `hwake`.)
		var woken: bool = near or bool(e.get("hwake", false))
		if not woken:
			return true
		e.idle = false
		e.idle_t = 0.0
		f.draw_rest = false
		f.draw_rest_ready = false
		_unwatch_sleeper(e, f)
		for b in _idle_bodies(f):
			b.can_sleep = false
			b.sleeping = false
			if b is VoxelPart:
				b.stands_idle = false
		return false
	# (Where he stands: his trunk all but still. Struck or shoved, he is seen to until he is.)
	var still: bool = not near and f.state == "stand" and f.torso.linear_velocity.length_squared() < 0.04 and f.heart_t < 0.0 and f.blood > 99.0   # (unhurt: one whose heart is torn or who bleeds is seen to, as he dies)
	if still:
		for p in f.parts:
			if not p.severed and not p.spots.is_empty():
				still = false
				break
	e.idle_t = float(e.get("idle_t", 0.0)) + dt if still else 0.0
	if e.idle_t < IDLE_AFTER:
		return false
	e.idle = true
	f.draw_rest = true
	_watch_sleeper(e, f)
	for b in _idle_bodies(f):
		b.can_sleep = true
		b.sleeping = true
		if b is VoxelPart:
			b.stands_idle = true
	return true

## The bodies of a man put to sleep tell when the engine wakes one of them (a blow, a man walked into: the physics' own word, never ours): `hwake`
## is read in place of looking at every part of him every step.
func _watch_sleeper(e: Dictionary, f) -> void:
	e.hwake = false
	var cb := _on_sleeper_woke.bind(int(e.id))
	for b in _idle_bodies(f):
		if not b.sleeping_state_changed.is_connected(cb):
			b.sleeping_state_changed.connect(cb)

func _unwatch_sleeper(e: Dictionary, f) -> void:
	var cb := _on_sleeper_woke.bind(int(e.id))
	for b in _idle_bodies(f):
		if b.sleeping_state_changed.is_connected(cb):
			b.sleeping_state_changed.disconnect(cb)
	e.hwake = false

func _on_sleeper_woke(id: int) -> void:
	var e = entity_by_id(id)
	if e != null:
		e.hwake = true

func _wake_sleeper(e: Dictionary, f) -> void:
	e.hidle = false
	e.hidle_t = 0.0
	f.draw_rest = false
	f.draw_rest_ready = false
	_unwatch_sleeper(e, f)
	for b in _idle_bodies(f):
		b.can_sleep = false
		b.sleeping = false
		if b is VoxelPart:
			b.stands_idle = false

## The yard's men at a stall, away from the keys or left standing (#298: eight men cost the host more than a step has): one who stands where
## he is, unhurt, nothing ordered of his keys and hands, his view held where it was, nobody who may strike him within HUMAN_NEAR and nothing
## burning on him, for HUMAN_IDLE_AFTER, is let sleep as he stands (as the keepers are, _stands_idle) and is not driven at all until anything orders
## him, comes near him or touches him: then he is at once the man he was (the step it happens in is his as ever: nothing waits on him). On the
## host, as all of him is: a guest draws him as he is told.
const HUMAN_NEAR := 2.5
const HUMAN_IDLE_AFTER := 0.5           # (he sleeps sooner than a keeper: a word wakes him in the very step it comes)
static var human_idle_on := true       # (tests that hold two builds to the bit: off)
## Whether another man who may strike him is within HUMAN_NEAR: looked at every fourth step (a man walks a hand's breadth in that).
func _human_near(e: Dictionary, at: Vector3) -> bool:
	if tick - int(e.get("hnear_tick", -99)) < 4:
		return bool(e.get("hnear", false))
	e.hnear_tick = tick
	var near := false
	for h in entities:
		# (A neighbour who stands quiet as he is, nothing ordered of him, is no man who may strike him: two of them side by side let each other sleep.
		# The step either is ordered anything he is no such man, and the other is looked at again within a few steps, long before a blow could come.)
		if h != e and (h.kind == "local" or h.kind == "remote" or h.kind == "bot") and not h.get("hcalm", false) and is_instance_valid(h.f) and h.f.alive:
			var hp: Vector3 = h.f.torso.global_position
			if Vector2(hp.x - at.x, hp.z - at.z).length_squared() < HUMAN_NEAR * HUMAN_NEAR:
				near = true
				break
	e.hnear = near
	return near

## A foe of this man (another team, alive, not a yard's dummy or keeper) within `r` m of `p` on the sand: what the idle rule asks (Fighter.IDLE_FOE), a few steps' answer.
func _foe_within(e: Dictionary, p: Vector3, r: float) -> bool:
	var r2 := r * r
	for o in entities:
		if o == e or o.team == e.team or o.kind == "npc" or not is_instance_valid(o.f) or not o.f.alive or o.get("harmless", false):
			continue
		var q: Vector3 = o.f.torso.global_position
		if Vector2(q.x - p.x, q.z - p.z).length_squared() < r2:
			return true
	return false

func _human_idle(e: Dictionary, f, inp: Dictionary, dt: float) -> bool:
	if not human_idle_on or mode != "yard" or role == "guest" or not (f is Fighter):
		return false
	if not f.alive:
		# (One killed asleep, by a blow or a rule: his parts are awake to fall, and he is looked after as the dead are.)
		if e.get("hidle", false):
			_wake_sleeper(e, f)
		return false
	# (What he is ordered, and whether his view and his hands are where they were.)
	var look = inp.get("look")
	var m = inp.get("main")
	var o = inp.get("off")
	var sig := [
		float(look.get("yaw", 0.0)) if look is Dictionary else 0.0, float(look.get("pitch", 0.0)) if look is Dictionary else 0.0,
		float(m.get("x", 0.0)) if m is Dictionary else 0.0, float(m.get("y", 0.0)) if m is Dictionary else 0.0,
		float(o.get("x", 0.0)) if o is Dictionary else 0.0, float(o.get("y", 0.0)) if o is Dictionary else 0.0]
	var was = e.get("hsig")
	e.hsig = sig
	var quiet: bool = was is Array and Fighter.orders_quiet(inp) and absf(float(inp.get("mx", 0.0))) < 0.05 and absf(float(inp.get("mz", 0.0))) < 0.05 \
			and not inp.get("jump", false) and not inp.get("crouch", false) and not inp.get("sprint", false)
	if quiet:
		for i in 6:
			if absf(float(sig[i]) - float((was as Array)[i])) > (0.002 if i < 2 else 0.0005):
				quiet = false
				break
	var idle: bool = e.get("hidle", false)
	e.hcalm = quiet and f.state == "stand" and not f.limp and f.stagger < 0.05 and f.torso.linear_velocity.length_squared() < 0.04
	var near: bool = _human_near(e, f.torso.global_position) if quiet else false
	if idle:
		# (A blow or a man walked into wakes the bodies, and they tell it (`hwake`). What the physics does not tell, a poison's or a fire's harm,
		# a hold, a fall, is in what he has: looked at every eighth step.)
		var woken: bool = not quiet or near or bool(e.get("hwake", false))
		if not woken and tick - int(e.get("hslow", -99)) >= 8:
			e.hslow = tick
			woken = f.state != "stand" or f.grabbed_by != null or f.blood != float(e.hblood) or f.pain != float(e.hpain) \
					or f.stagger > 0.0 or f.jolt_t != float(e.hjolt) or f.stamina != float(e.hstam)
			if not woken:
				var hp_sum := 0.0
				for p in f.parts:
					if not p.severed:
						if not p.sleeping or not p.spots.is_empty() or p.bleed > 0.0 or p.artery > 0.0:
							woken = true
							break
						hp_sum += p.hp
				woken = woken or hp_sum != float(e.hhp)
		if not woken:
			return true
		_wake_sleeper(e, f)
		return false
	var still: bool = quiet and not near and f.state == "stand" and not f.limp and f.holding == null and f.grabbed_by == null and f.held_item == null and f.stagger < 0.05 \
			and f.emote_t <= 0.0 and f.taunt_t <= 0.0 and f.taunt_pose <= 0.0 and f.torso.linear_velocity.length_squared() < 0.04 \
			and not e.has("grab_try") and not e.has("throw_q")
	e.hidle_t = float(e.get("hidle_t", 0.0)) + dt if still else 0.0
	if float(e.hidle_t) < HUMAN_IDLE_AFTER:
		return false
	# (Once he has stood so a while, a look at all of him, not every step: is anything still running down or building up in him? Then not yet.)
	if not f.at_ease():
		e.hidle_t = 0.0
		return false
	# (And his arms at rest: asleep with one still going back to its place, he would be woken where no man awake ever is: Fighter.arms_settled. He waits
	# for them, the time he has stood still kept, and is let sleep the step they are.)
	if not f.arms_settled():
		return false
	var hp_now := 0.0
	for p in f.parts:
		if not p.severed:
			hp_now += p.hp
	e.hblood = f.blood
	e.hpain = f.pain
	e.hjolt = f.jolt_t
	e.hstam = f.stamina
	e.hhp = hp_now
	e.hidle = true
	e.hslow = tick - (int(e.id) & 7)   # (the men's slow looks are not all in one step)
	f.draw_rest = true   # (nothing of him is drawn again until he wakes: Fighter.draw_rest)
	_watch_sleeper(e, f)
	for b in _idle_bodies(f):
		b.can_sleep = true
		b.sleeping = true
		if b is VoxelPart:
			b.stands_idle = true
	return true

## Whether a player may see what stands at `at`: on this machine's own screen (its camera's
## view), or before a guest, whose camera the host does not have: the way he looks, from behind
## him, as wide as the widest screen.
const SIGHT_MARGIN := 12.0    # degrees round the view (a man's own width, six paces off)
const GUEST_EYE_BACK := 6.0   # how far behind a guest his camera is taken to be
func _in_sight(at: Vector3) -> bool:
	var p := at + Vector3(0.0, 0.3, 0.0)
	if not headless:
		var c := get_viewport().get_camera_3d()
		var vs: Vector2 = get_viewport().get_visible_rect().size
		if c != null and sees(c.global_transform, c.fov, vs.x / maxf(vs.y, 1.0), p):
			return true
	for h in entities:
		if h.kind == "remote" and is_instance_valid(h.f):
			var fwd := Vector3(sin(h.f.yaw), 0.0, cos(h.f.yaw))
			var eye: Vector3 = h.f.torso.global_position - fwd * GUEST_EYE_BACK
			if sees(Transform3D(Basis.looking_at(fwd), eye), CameraRig.FOV, 2.4, p):
				return true
	return false

## Whether a camera at `xf` (looking along its -z, `fov` degrees high, `aspect` times as wide)
## has point `p` in its view or within SIGHT_MARGIN of it.
static func sees(xf: Transform3D, fov: float, aspect: float, p: Vector3) -> bool:
	var d := xf.affine_inverse() * p
	if d.z >= 0.0:
		return false
	var half := deg_to_rad(fov * 0.5)
	var pad := deg_to_rad(SIGHT_MARGIN)
	return absf(d.y) < -d.z * tan(minf(half + pad, 1.5)) and absf(d.x) < -d.z * tan(minf(atan(tan(half) * aspect) + pad, 1.5))

## The bodies of a man that sleep as he stands idle: his parts on him, and what he holds.
func _idle_bodies(f) -> Array:
	var out := []
	for p in f.parts:
		if not p.severed:
			out.append(p)
	for side in f.weapons:
		var w = f.weapons[side]
		if w != null and is_instance_valid(w):
			for b in w.bodies():
				if is_instance_valid(b) and b is RigidBody3D:
					out.append(b)
	return out

## The player's own hands on his fighter: the same for the host's player and for a guest on his
## own machine (whose input then goes to the host): the bow's aim mode and sway, E by a keeper,
## and the crosshair his camera looks along for a bow, a thrust, a throw or a pot.
var faced_for = null

## Fair hands: in a fight of people against each other (two of them on different sides, not the yard) every man's hands wait for the
## slowest friend's trip before they reach the physics, the host's as well (InputDelay), so that the host's blade starts when a guest's
## does and nobody's is quicker; against beasts and bots, in the yard and for the party of a campaign nothing is held.
func _fair_active() -> bool:
	if role != "host" or over:
		return false
	if fair_force:
		return true
	if not Net.active() or modes == null:
		return false
	var side = null
	for e in entities:
		if (e.kind == "local" or e.kind == "remote") and is_instance_valid(e.f) and e.f.alive:
			if side != null and e.team != side:
				return true
			side = e.team
	return false

## Four times a second: whether hands are held, and by how much (the host's, and each guest's: what is left of the slowest's trip).
func _fair_update(dt: float) -> void:
	_fair_t -= dt
	if _fair_t > 0.0:
		return
	_fair_t = FAIR_EVERY
	for id in _fair_lines.keys():
		if entity_by_id(int(id)) == null:
			_fair_lines.erase(id)   # (a man who has gone)
	if not _fair_active():
		_fair_hold.clear()
		_fair_ping.clear()
		return
	var pings := {}
	for e in entities:
		if e.kind != "remote":
			continue
		var id := int(e.peer)
		var raw := float(Net.guest_pings.get(id, -1.0))
		if raw >= 0.0:
			_fair_ping[id] = lerpf(float(_fair_ping.get(id, raw)), raw, 0.35)
			pings[id] = _fair_ping[id]
	var want := InputDelay.holds(pings)
	for id in want:
		if not _fair_hold.has(id) or absf(float(_fair_hold[id]) - float(want[id])) >= FAIR_STEP:
			_fair_hold[id] = want[id]
	for id in _fair_hold.keys():
		if not want.has(id):
			_fair_hold.erase(id)

## One man's hands for this tick, after the wait (his own: the host's by 1, a guest's by his peer id).
func _fair_input(e: Dictionary, inp: Dictionary) -> Dictionary:
	var hold := float(_fair_hold.get(1 if e.kind == "local" else int(e.peer), 0.0))
	var line = _fair_lines.get(e.id)
	if hold <= 0.0 and line == null:
		return inp
	if line == null:
		line = InputDelay.new()
		_fair_lines[e.id] = line
	var out: Dictionary = line.step(inp, int(roundf(hold * float(Engine.physics_ticks_per_second))))
	if hold <= 0.0 and line.idle():
		_fair_lines.erase(e.id)
	return out

func _player_input(f, dt: float) -> Dictionary:
	var shooter := _shooter_of(f)
	# A new fighter of ours (a bout starting, a respawn): the camera starts where he faces,
	# not at a fixed angle that would turn him round with his back to the foe.
	if input and f != faced_for:
		faced_for = f
		input.look_yaw = f.yaw
		input.look_pitch = 0.0
		# And the hands at their guard: the marks were left wherever the last fight's last stroke
		# had them (across the body, up over the head), and a new man in the yard came up with
		# his arms twisted over and behind him (user).
		input.reset_hands()
	if input:
		input.aiming = shooter != null or input.held("throw")
		input.set_two_handed(f.net_two_handed if role == "guest" else f.two_handed)
		# (A two-hander held from the left side: the main marks are the left hand's.)
		var ms: String = f.net_two_side if role == "guest" else f.two_side
		var os := "L" if ms == "R" else "R"
		input.set_two_side(ms)
		var item_side: String = f.item_hand() if f.held_item != null else ""
		# (A guest's copy of his man is not told when the hands change over: its weapon is still
		# in the hand it was taken up in, which is the main marks' hand to it.)
		if role == "guest":
			input.set_unarmed(f.weapons.R == null and item_side != "R", f.weapons.L == null and item_side != "L")
		else:
			input.set_unarmed(f.weapons[ms] == null and item_side != ms, f.weapons[os] == null and item_side != os)
		_bow_sway(f, shooter, dt)
	var inp: Dictionary = input.sample(dt) if input else {}
	if not probe_input.is_empty():
		inp = probe_input.duplicate()   # (a test's hands for the host's own man too: tests/net_lat_host.gd)
	if yard and inp.get("kick", false) and yard.station_here(f.torso.global_position) != "":
		inp.kick = false
		inp.talk = true
	# (A man held in the Hand of Jupiter hangs where the crosshair points: the aim goes every
	# step for as long as the grip can last, from the host's own player and a guest alike.)
	if int(inp.get("useItem", -1)) >= 0 and me and Throwables.hotbar_of(me.get("inventory", {})).slice(int(inp.useItem), int(inp.useItem) + 1).has("telekinesis"):
		mind_aim_until = time + Social.MIND_T + 0.5
	if input:
		input.wheel_to_grip = time < mind_aim_until   # the wheel draws the held man in and out, not the blade round
	if cam and (shooter != null or int(inp.get("useItem", -1)) >= 0 or float(inp.get("charging", 0.0)) > 0.0 or inp.get("throw", false) or float(inp.get("thrust", 0.0)) > 0.0 or float(inp.get("offThrust", 0.0)) > 0.0 or time < mind_aim_until):
		inp.aimAt = aim_point(f)
		inp.aimFrom = aim_from
	last_local_inp = inp
	return inp

## A guest's fighter played by a bot on the guest's side: it reads the host's snapshots like a
## player would and sends inputs back, so two windows (or two processes) fight without hands.
func _guest_bot_input(dt: float) -> Dictionary:
	if me == null or not is_instance_valid(me.f):
		return {}
	if guest_bot == null or guest_bot.c != me.f:
		guest_bot = Bot.new(me.f, 0.9, "standard", 99)
	var tgt = nearest_enemy(me)
	# (A friend who is not there picks a quarrel in the yard: FriendPilot names whom the bot goes for.)
	if guest_bot_target != null and is_instance_valid(guest_bot_target.f) and guest_bot_target.f.alive:
		tgt = guest_bot_target
	var inp: Dictionary = guest_bot.update(dt, tgt.f if tgt else null, _world_of(me))
	var yaw: float = me.f.yaw
	if tgt:
		var d: Vector3 = tgt.f.torso.global_position - me.f.torso.global_position
		yaw = atan2(d.x, d.z)
	inp.look = {"yaw": yaw, "pitch": 0.0}
	return inp

func _world_of(e: Dictionary) -> Dictionary:
	var team = e.team
	# (In the step's loop over the men: his team's world, made once. Its allies are all of his team, he among them: the one who reads them, a medicus looking for the
	# most hurt of his friends (Bot.update), passes himself over.)
	if _roster_live and entities.size() == _roster_n:
		var w = _roster_own.get(team)
		if w == null:
			var own := []
			for o in entities:
				if o.team == team:
					own.append(o.f)
			w = {"loose": combat.loose_weapons, "allies": own, "obstacles": _map_obs, "map": _map_id, "hazards": hazards}
			_roster_own[team] = w
		return w
	var allies := []
	for o in entities:
		if o.team == team and not is_same(o, e):
			allies.append(o.f)
	return {"loose": combat.loose_weapons, "allies": allies, "obstacles": _map_obs, "map": _map_id, "hazards": hazards}

## Something burning or eating into one of his parts (fire, acid): Fire.tick has work there.
static func _any_spots(f) -> bool:
	for p in f.parts:
		if not p.spots.is_empty():
			return true
	return false

## A bot's ranged trick (ai.js abilities): a rock or a net at the head, a pot at the feet, or a
## medicus patching up a friend.
const BOULDER_SPEED := 15.0   # m/s: a giant's rock

func use_ability(c, ab: Dictionary) -> void:
	if not c.alive or ab.get("target") == null or not is_instance_valid(ab.target):
		return
	var t = ab.target
	var type: String = ab.type
	if type == "rock" or type == "boulder" or type == "net" or type.begins_with("pot_"):
		var from: Vector3 = c.hand_world("R") + Vector3(0, 0.3, 0)
		var aim: Vector3
		if type.begins_with("pot_"):
			aim = Vector3(t.torso.global_position.x + randf_range(-0.4, 0.4), 0.1, t.torso.global_position.z + randf_range(-0.4, 0.4))
		else:
			aim = t.head.global_position + Vector3(0, -0.15, 0)
		if type == "net":
			items.throw_net(type, from, aim, c, 9.0)
		else:
			items.throw_at(type, from, aim, c, 10.0 if type.begins_with("pot_") else (BOULDER_SPEED if type == "boulder" else 13.0))
		sfx("whoosh", from)
	elif type == "heal" and t.alive:
		t.blood = minf(100.0, t.blood + 25.0)
		for p in t.parts:
			p.bleed = 0.0
			p.artery = 0.0
			if not p.severed:
				p.hp = minf(100.0, p.hp + 20.0)
		t.stagger = 0.0
		feed.emit(Loc.t("%s patched up %s") % [c.display_name, t.display_name])

## A decree in the middle of a fight (the Emperor's whims): gravity, bodies, traps change now.
func add_runtime_decree(d: Dictionary) -> void:
	decrees = decrees.filter(func(x): return x.id != d.id and not (x.has("hazards") and d.has("hazards"))) + [d]
	dec = Decrees.combine(decrees)
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, dec.gravity)
	Engine.time_scale = dec.timeScale
	combat.chip_mult = dec.chip
	for e in entities:
		e.f.gravity = dec.gravity
		for k in d.get("mods", {}):
			e.f.mods[k] = d.mods[k]
	if d.has("hazards"):
		hazard_specs = Hazards.random_specs(d.hazards, rng)
		hazards.build(hazard_specs)
	if d.get("lions", false):
		lion_t = 1.0
	_banner(d.name, d.desc)
	sfx("horn", Vector3.ZERO)

## Sets `part` of `c` alight (or lets acid eat it) where it struck, and tells the guests.
func add_spot(c, part: VoxelPart, kind: String, seconds: float, by = null, point = null) -> void:
	if c == null or not c.alive or part == null or role == "guest":
		return
	# What breathes fire does not burn (nor what spits venom melt in it): a dragon walking through
	# its own burning trail was set alight, and stood in a cloud of its own flames.
	if c is Beast and c.sp.get("breath") == ("venom" if kind == "acid" else kind):
		return
	var was: bool = Fire.is_burning(c) if kind == "fire" else c.parts.any(func(p): return p.spots.any(func(s): return s.kind == "acid" and s.t > 0.0))
	var s := Fire.add_spot(part, kind, seconds, point)
	if s.is_empty():
		return
	if by and by != c:
		c.last_attacker = by
	var e = entity_of(c)
	if role == "host" and e:
		Net.send_all("spot", {"id": e.id, "part": c.parts.find(part), "kind": kind, "lp": [s.lp.x, s.lp.y, s.lp.z], "t": s.t})
	if not was and kind != "frost":   # (frostbite is told by the sapphire that brings it)
		feed.emit(("%s is on fire!" if kind == "fire" else "The poison eats into %s!") % c.display_name)

## A weapon lying loose in the arena (a crowd's gift, chickens out of a crate).
func spawn_loose_weapon(design: Dictionary, pos: Vector3) -> Weapon:
	if design.is_empty():
		return null
	var w := Weapon.new()
	w.setup(design, 1.0)
	add_child(w)
	w.global_position = pos
	w.build_chain()
	combat.loose_weapons.append(w)
	return w

## A coin picked up off the sand (the crowd module pays it).
func on_coin(c) -> void:
	if rules:
		rules.on_coin(c)

## Host: loose weapons get a number and the guests are told when one is dropped, thrown,
## spawned or picked up.
## What each fighter has readied in a hand to throw and the weapon he put out of sight for it
## (Fighter.stow), sent to the guests when it changes: a shield put away for a throw was left
## hanging in the air on their screens, and the pot was never seen in the hand.
func _sync_held() -> void:
	for e in entities:
		var f = e.f
		if not is_instance_valid(f) or not (f is Fighter):
			continue
		var h = f.held_item
		var t: String = str(h.type) if h != null else ""
		var sd: String = str(h.get("side", "")) if h != null else ""
		var sig := "%s|%s|%d%d" % [t, sd, 1 if f.stowed.R != null else 0, 1 if f.stowed.L != null else 0]
		if str(e.get("held_sig", "||00")) == sig:
			continue
		e.held_sig = sig
		Net.send_all("held", {"id": e.id, "t": t, "s": sd, "st": [f.stowed.R != null, f.stowed.L != null]})

## The loose weapons' snapshot in packets that fit the line: one over the MTU (1392 bytes for ENet) is cut in pieces and lost with any one of them, and eight friends' weapons lying
## about made one of 1464 bytes (the host's console, user: "Sending 1464 bytes unreliably which is above the MTU"). The hazards go with the first; each part is a snapshot of its own rows.
const MTU_SAFE := 1300
static func lsnap_messages(rows: Array, haz) -> Array:
	var out := []
	var chunk := []
	var size := 32 + var_to_bytes(haz).size()
	for r in rows:
		var rs := var_to_bytes(r).size()
		if size + rs > MTU_SAFE and not chunk.is_empty():
			out.append({"w": chunk})
			chunk = []
			size = 32
		chunk.append(r)
		size += rs
	out.append({"w": chunk})
	out[0]["h"] = haz
	return out

func _sync_loose() -> void:
	for w in combat.loose_weapons:
		if not is_instance_valid(w) or w.net_id >= 0:
			continue
		w.net_id = next_wid
		next_wid += 1
		loose_ids[w.net_id] = w
		var owner_e = entity_of(w.own_by) if w.own_by else null
		if owner_e and w.last_side != "":
			Net.send_all("wloose", {"w": w.net_id, "id": owner_e.id, "side": w.last_side})
		else:
			var key := Combat._preset_key(w.design)
			var msg := {"w": w.net_id, "key": key, "p": [w.global_position.x, w.global_position.y, w.global_position.z]}
			if key == "" and w.design.get("prop") is String and not w.design.get("broken", false):
				msg["prop"] = String(w.design.prop)   # (a thing of the arena's, whole: built on the guest from its kind, MapProps)
			if key == "" and w.design.get("broken", false):
				msg["d"] = {"name": w.design.get("name", ""), "voxels": w.design.get("voxels", []), "grips": w.design.get("grips", {}), "kind": w.design.get("kind", "weapon")}
			Net.send_all("wspawn", msg)
	for id in loose_ids.keys():
		var w0 = loose_ids[id]   # (untyped: a weapon freed with the dead carried off is not assigned to a Weapon, that stopped this function at its first one, every step)
		if not is_instance_valid(w0):
			loose_ids.erase(id)
			continue
		var w: Weapon = w0
		if w.holder != null:
			var he = entity_of(w.holder)
			if he:
				Net.send_all("wpick", {"w": id, "id": he.id, "side": "R" if he.f.weapons.R == w else "L"})
			loose_ids.erase(id)
			w.net_id = -1

## Guests: what the host sends besides spawns and snapshots.
## A kill (or a man beaten senseless, out of the fight) for the kill cam; the host tells his
## guests, who tape it on their own kill cams.
func _tape_kill(f, cause: String) -> void:
	var lh: Dictionary = last_hit_of.get(f, {})
	if killcam and role != "guest":   # (a guest tapes the host's word on it: "kc")
		killcam.on_death(f, cause, lh)
	if role == "host":
		var ve = _entity_of(f)
		var ke = _entity_of(f.last_attacker) if f.get("last_attacker") else null
		var w = lh.get("weapon")
		if ve != null:
			Net.send_all("kc", {"v": ve.id, "k": ke.id if ke != null else -1, "cause": cause, "J": float(lh.get("J", 0.0)),
				"w": String(w.design.get("name", "")) if w != null and is_instance_valid(w) else "", "th": w != null and is_instance_valid(w) and w.holder == null,
				"ago": time - float(lh.get("at", time))})

func _entity_of(f) -> Variant:
	for e in entities:
		if e.f == f:
			return e
	return null

## A wait that ends with the match: its timer is the match's own, run paused or not, so a match
## left while the end of a bout or a replay waits (Esc, the main menu, the next fight begun)
## takes the wait with it. (On the tree's own timer the wait came back on a match long gone.)
func _wait(t: float) -> Signal:
	var tm := Timer.new()
	tm.one_shot = true
	tm.autostart = true
	tm.wait_time = maxf(0.001, t)
	tm.process_mode = Node.PROCESS_MODE_ALWAYS
	tm.timeout.connect(tm.queue_free)
	add_child(tm)
	return tm.timeout

## After every round won and before the next: the best kill of that round, the same on every
## screen online (the host names it: "kcr"), then a fresh tape for the next round.
func _round_replay() -> void:
	if killcam == null or role == "guest":
		return
	var left := killcam.tape_left()
	if left > 0.0:
		await _wait(left + 0.05)
	var show := killcam.has_clip()
	if role == "host":
		var ve = _entity_of(killcam.best.get("victim")) if show else null
		Net.send_all("kcr", {"kc_v": ve.id if ve != null else -1})
	if show:
		await killcam.play(func(): pass)
	killcam.reset()

func _guest_round_replay(data: Dictionary) -> void:
	if killcam == null:
		return
	var left := killcam.tape_left()
	if left > 0.0:
		await _wait(left + 0.05)
	killcam.has_clip()
	var ve = entity_by_id(int(data.get("kc_v", -1)))
	if ve != null and is_instance_valid(ve.f) and killcam.choose(ve.f):
		await killcam.play(func(): pass)
	killcam.reset()

## The end of the fight on a guest: his own kill cam's best kill, then the result.
func guest_end(data: Dictionary) -> void:
	if over:
		return
	over = true
	if Sfx.music and not headless:
		Sfx.music.set_state("victory" if bool(data.get("won", false)) else "defeat")
	banner.emit(str(data.get("text", "")), str(data.get("sub", "")))
	if killcam:
		var left := killcam.tape_left()
		if left > 0.0:
			await _wait(left + 0.05)
		var show := killcam.has_clip()
		if data.has("kc_v"):
			# The host's pick, the same kill for everyone (none, if his tape had none worth it).
			var ve = entity_by_id(int(data.kc_v))
			show = ve != null and is_instance_valid(ve.f) and killcam.choose(ve.f)
		if show:
			await killcam.play(func(): pass)
	# (Dead on the sand as the bout ended: carried off it, if the party won.)
	var gr := {"won": bool(data.get("won", false)), "stage": stage, "pay": int(data.get("pay", 0)), "fell": me != null and is_instance_valid(me.f) and not me.f.alive}
	if data.get("report") is Dictionary:
		gr["report"] = BoutReport.clean(data.report)   # (the host's report of the bout: made safe)
	finished.emit(gr)

## The host's messages that name a fighter by his id (kept for one not built yet: guest_spawn).
const PENDING_TYPES := ["bone", "gutp", "guts", "held", "wloose", "wpick", "breath", "douse", "spot", "stone", "shatter"]

func guest_message(type: String, data) -> void:
	if not guest_pending.is_empty() and data is Dictionary and PENDING_TYPES.has(type) and _guest_keep(int(data.get("id", -1)), type, data):
		return
	match type:
		"mapb":
			_guest_prop(data)
		"mapb_all":
			_guest_props_gone(data)
		"bone":
			# (Taken only as a part of someone, a point near it and a reach.)
			if data is Dictionary and data.get("p") is Array and (data.p as Array).size() == 3:
				var e = entity_by_id(int(data.get("id", -1)))
				var pi := int(data.get("part", -1))
				if e != null and is_instance_valid(e.f) and pi >= 0 and pi < e.f.parts.size():
					var prt: VoxelPart = e.f.parts[pi]
					var at := Vector3(float(data.p[0]), float(data.p[1]), float(data.p[2])).clamp(Vector3.ONE * -3.0, Vector3.ONE * 3.0)
					var bits := prt.break_bone_out(at, clampf(float(data.get("r", 0.0)), 0.0, 0.5))
					if not bits.is_empty():
						Chunk.spawn(prt, bits, Vector3.DOWN)
		"yard_next":
			if yard and data is Dictionary:
				# (Three fights at most, six short lines each: set_boards cuts what is longer.)
				if data.get("o") is Array and not (data.o as Array).is_empty():
					yard.set_boards((data.o as Array).slice(0, YardPlay.MOST_FIGHTS).map(func(x): return str(x).left(400)))
				else:
					yard.set_next(str(data.get("t", "")))
				yard.gate_info = YardPlay.clean_gate(data.get("g"))
		"teams":
			if yard:
				yard.take_teams(data)
		"fstat":
			if data is String:
				fstat = data.left(120)
		"board":
			# The scoreboard of a fight on a clock (the host's word, made safe: at most eight rows of a name and four small numbers).
			if data is Array:
				var rows := []
				for r in (data as Array).slice(0, 8):
					if r is Array and (r as Array).size() >= 5 and r[0] is String:
						rows.append([Net.clean_name(r[0]), clampi(int(Net.num(r[1])), 0, 9999), clampi(int(Net.num(r[2])), 0, 9999), clampi(int(Net.num(r[3])), 0, 99), int(Net.num(r[4]))])
				board = rows
				board_ver += 1
		"assembled":
			# The host has every man of the start in: I say when I have built them too.
			_assembled_seen = true
			_guest_ready_check()
		"go":
			# The host's word that the game begins (the veil comes off with it).
			_release("the host said go")
		"gate_picks":
			if yard:
				yard.picks_seen = YardPlay.clean_picks(data)
				gate_picks.emit()
		"kcr":
			if data is Dictionary:
				_guest_round_replay(data)
		"kc":
			if killcam and data is Dictionary:
				var ve = entity_by_id(int(data.get("v", -1)))
				var ke = entity_by_id(int(data.get("k", -1)))
				if ve != null and is_instance_valid(ve.f):
					killcam.on_death(ve.f, str(data.get("cause", "")).left(16), {"J": clampf(float(data.get("J", 0.0)), 0.0, 500.0), "at": time - clampf(float(data.get("ago", 0.0)), 0.0, 10.0)},
						ke.f if ke != null and is_instance_valid(ke.f) else null, str(data.get("w", "")).left(32).to_lower(), bool(data.get("th", false)))
		"gutp":
			# Another length pulled out of a belly already open (sanitized like "guts").
			var e = entity_by_id(int(data.get("id", -1))) if data is Dictionary else null
			if e == null or not (e.f is Fighter) or not e.f.guts_out or not (data.get("g") is Array):
				return
			var n: int = e.f.torso.fx.size()
			var g: Array = (data.g as Array).slice(0, GutRope.LINK_VOX).map(func(i): return clampi(int(i), 0, n - 1))
			if e.f.gut_rope and is_instance_valid(e.f.gut_rope):
				e.f.gut_rope.pull(g)
			else:
				e.f.torso.remove_voxels(g, true, false)
		"guts":
			# Sanitized: a known fighter, at most the chain's links of the torso's own voxels.
			var e = entity_by_id(int(data.get("id", -1))) if data is Dictionary else null
			if e == null or not (e.f is Fighter) or e.f.guts_out or not (data.get("g") is Array) or not (data.get("p") is Array) or not (data.get("o") is Array) or data.p.size() != 3 or data.o.size() != 3:
				return
			var n: int = e.f.torso.fx.size()
			var groups := []
			for g in (data.g as Array).slice(0, GutRope.FIRST_LINKS):
				if g is Array:
					groups.append((g as Array).slice(0, GutRope.LINK_VOX).map(func(i): return clampi(int(i), 0, n - 1)))
			var o := Vector3(float(data.o[0]), float(data.o[1]), float(data.o[2]))
			e.f.spill_guts(groups, Vector3(float(data.p[0]), float(data.p[1]), float(data.p[2])), o.normalized() if o.length_squared() > 1e-6 else Vector3.FORWARD)
		"held":
			# A pot readied in a hand and the weapon put out of sight for it (Match._sync_held);
			# sanitized: a known fighter, a known pot, R or L.
			var eh = entity_by_id(int(data.get("id", -1))) if data is Dictionary else null
			if eh == null or not is_instance_valid(eh.f) or not (eh.f is Fighter):
				return
			var fh: Fighter = eh.f
			var st = data.get("st", [])
			for i in 2:
				var sdh := "R" if i == 0 else "L"
				var wh = fh.weapons.get(sdh)
				if wh and is_instance_valid(wh):
					var hide: bool = st is Array and (st as Array).size() > i and bool(st[i])
					for b in wh.bodies():
						if is_instance_valid(b):
							b.visible = not hide
			if fh.held_item != null and fh.held_item.get("node") and is_instance_valid(fh.held_item.node):
				fh.held_item.node.queue_free()
			fh.held_item = null
			var th := str(data.get("t", ""))
			var sh := str(data.get("s", ""))
			if (sh == "R" or sh == "L") and (Throwables.POTS.values().has(th) or Throwables.HELD.values().has(th)):
				var node := Items.visual(th)
				fh.arm[sh].fore.add_child(node)
				node.position = fh.hand_point
				if th == "torch":
					throwables.light_torch(node)
				fh.held_item = {"type": th, "id": "", "node": node, "side": sh}
		"wloose":
			var e = entity_by_id(int(data.get("id", -1))) if data is Dictionary else null
			if e and (data.side == "R" or data.side == "L") and e.f.weapons.get(data.side):
				var w: Weapon = e.f.release(data.side)
				if w:
					w.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					w.freeze = true   # the host flies it; here it is drawn where he says
				loose_ids[int(data.w)] = w
		"wspawn":
			if data is Dictionary and data.get("p") is Array and not loose_ids.has(int(data.get("w", -1))):
				var dz: Dictionary = Data.preset(str(data.get("key", "")))
				if dz.is_empty() and data.get("prop") is String and MapProps.kinds().has(String(data.prop)):
					dz = MapProps.design(String(data.prop))   # a loose thing of the arena's
				if dz.is_empty() and data.get("d") is Dictionary:
					dz = _broken_piece_design(data.d)   # a piece broken off a weapon
				var w := spawn_loose_weapon(dz, Vector3(data.p[0], data.p[1], data.p[2]))
				if w:
					w.freeze = true
					w.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					loose_ids[int(data.w)] = w
		"wpick":
			var e2 = entity_by_id(int(data.get("id", -1))) if data is Dictionary else null
			var w2 = loose_ids.get(int(data.get("w", -1)) if data is Dictionary else -1)
			if e2 and w2 and (data.side == "R" or data.side == "L"):
				e2.f.weapons[data.side] = w2
				w2.holder = e2.f
				loose_ids.erase(int(data.w))
		"lsnap":
			if data is Dictionary:
				for r in data.get("w", []):
					var lw = loose_ids.get(int(r[0])) if r is Array and r.size() >= 8 else null
					if lw and is_instance_valid(lw):
						_puppet_to(lw, _xf(r, 1))
				if data.has("h"):   # (only the first part of a snapshot carries them)
					hazards.apply_snapshot(data.h)
		"isnap":
			if data is Array:
				items.apply_snapshot(data)
		"zone":
			if data is Dictionary and Throwables.ZONE_COLORS.has(str(data.get("type"))) and data.get("p") is Array:
				throwables.add_zone(str(data.type), Vector3(data.p[0], data.p[1], data.p[2]), clampf(float(data.r), 0.1, 5.0), clampf(float(data.t), 0.0, 30.0))
		"splash":
			# The host's firebomb: the same drops fly here (for the eye; the host's burn).
			if data is Dictionary and data.get("p") is Array and (data.p as Array).size() == 3 and data.get("d") is Array and (data.d as Array).size() == 3:
				throwables.splash_burning(Vector3(float(data.p[0]), float(data.p[1]), float(data.p[2])), Vector3(float(data.d[0]), float(data.d[1]), float(data.d[2])), clampi(int(data.get("n", 48)), 1, 80), null, null, null, "acid" if str(data.get("k")) == "acid" else "fire", int(data.get("s", 0)), true)
		"wet":
			if data is Dictionary and data.get("c") is Array:
				throwables.set_wet(data.c)
		"bees":
			if data is Dictionary and data.get("b") is Array:
				throwables.set_bees(data.b)
		"breath":
			if data is Dictionary and data.get("d") is Array and (data.d as Array).size() == 3:
				var eb = entity_by_id(int(data.get("id", -1)))
				var bd := Vector3(float(data.d[0]), float(data.d[1]), float(data.d[2]))
				if eb and eb.f is Beast and bd.length_squared() > 0.01:
					breath_at(eb.f, "venom" if data.get("kind") == "venom" else "fire", bd.normalized(), clampf(float(data.get("r", 6.0)), 1.0, 30.0), 0.9)
					var mk: Vector3 = eb.f.mouth_point() + bd.normalized() * 4.0
					if data.get("m") is Array and (data.m as Array).size() == 3:
						mk = Vector3(float(data.m[0]), float(data.m[1]), float(data.m[2]))
					stream(eb.f, "venom" if data.get("kind") == "venom" else "fire", mk, clampf(float(data.get("r", 6.0)), 1.0, 30.0), 0.9)
		"douse":
			# The host's man poured a water skin over himself: his fire and acid out here too.
			if data is Dictionary:
				var ed = entity_by_id(int(data.get("id", -1)))
				if ed and is_instance_valid(ed.f):
					throwables.douse(ed.f)
		"zone_off":
			# Oil lit on the host: gone here too (its fire comes as a zone of its own).
			if data is Dictionary and Throwables.ZONE_COLORS.has(str(data.get("type"))) and data.get("p") is Array and (data.p as Array).size() == 3:
				throwables.zone_off(str(data.type), Vector3(float(data.p[0]), float(data.p[1]), float(data.p[2])))
		"spot":
			if data is Dictionary:
				var e = entity_by_id(int(data.get("id", -1)))
				var pi := int(data.get("part", -1))
				if e and pi >= 0 and pi < e.f.parts.size() and data.get("lp") is Array:
					var part: VoxelPart = e.f.parts[pi]
					Fire.add_spot(part, "acid" if data.get("kind") == "acid" else "fire", clampf(float(data.get("t", 1.0)), 0.0, 12.0), part.global_transform * Vector3(data.lp[0], data.lp[1], data.lp[2]))
		"stone":
			# The groups of a man that are stone now (each with what turned it): made so on his copy here (Stone.apply_state), every field made safe.
			if data is Dictionary and data.get("g") is Dictionary:
				var es = entity_by_id(int(Net.num(data.get("id"), -1.0)))
				if es and is_instance_valid(es.f):
					var groups := {}
					for g in (data.g as Dictionary):
						if Stone.GROUPS.has(str(g)):
							groups[str(g)] = clampi(int(Net.num(data.g[g], -1.0)), -1, 100000)
					var sfrom = null
					if data.get("p") is Array and (data.p as Array).size() == 3:
						sfrom = Vector3(Net.num(data.p[0]), Net.num(data.p[1]), Net.num(data.p[2]))
					Stone.apply_state(es.f, groups, sfrom)
		"shatter":
			# Parts of stone broke on the host: crumbled here too (the numbers made safe: a few parts, where they are, a place on the sand).
			if data is Dictionary and data.get("parts") is Array and (data.parts as Array).size() <= 32 and data.get("p") is Array and (data.p as Array).size() == 3:
				var esb = entity_by_id(int(Net.num(data.get("id"), -1.0)))
				if esb and is_instance_valid(esb.f):
					var bat := Vector3(Net.num(data.p[0]), Net.num(data.p[1]), Net.num(data.p[2]))
					var bdir := Vector3(Net.num(data.d[0]), Net.num(data.d[1]), Net.num(data.d[2])).limit_length(1.0) if data.get("d") is Array and (data.d as Array).size() == 3 else Vector3.DOWN
					var bparts := []
					for bp in data.parts:
						bparts.append(clampi(int(Net.num(bp, -1.0)), -1, 64))
					if bat.length() < 500.0:
						Stone.break_local(esb.f, bparts, bat, bdir)
						sfx("crunch", bat, 1.0)
		"ash":
			# The Phoenix's ashes on the host: a heap drawn where it fell (the body that was there hidden), and gone when it rose or was trodden.
			if data is Dictionary and data.get("p") is Array and (data.p as Array).size() == 3 and ["heap", "rise", "scatter", "gone"].has(str(data.get("k", ""))):
				var ap := Vector3(Net.num(data.p[0]), Net.num(data.p[1]), Net.num(data.p[2]))
				var aid := int(Net.num(data.get("id"), -1.0))
				if ap.length() < 500.0:
					if str(data.k) == "heap":
						ashes.hide_body(aid)
						ashes.show_heap(aid, ap)
					else:
						ashes.clear_heap(aid, str(data.k), ap)
		"gaze":
			# A stare the host runs begins, falls, turns or goes out: drawn here (GazeFx), the numbers made safe, a kind that is none ignored.
			if data is Dictionary and gaze_fx != null and data.get("o") is Array and (data.o as Array).size() == 3 and data.get("d") is Array and (data.d as Array).size() == 3:
				var gk := str(data.get("k", ""))
				var gsrc = entity_by_id(int(Net.num(data.get("id"), -1.0)))
				if ["wind", "fire", "aim", "off"].has(gk) and gsrc and Gaze.SPECS.has(String(gsrc.get("gaze", ""))):
					var gs: Dictionary = Gaze.SPECS[String(gsrc.gaze)]
					var go := Vector3(Net.num(data.o[0]), Net.num(data.o[1]), Net.num(data.o[2]))
					var gd := Vector3(Net.num(data.d[0]), Net.num(data.d[1]), Net.num(data.d[2]))
					if go.length() < 500.0 and gd.length() < 4.0:
						if gk == "wind":
							sfx("whoosh", go, 0.7)
						elif gk == "fire" and String(gsrc.gaze) == "gust":
							sfx("whoosh", go, 1.4)
							sfx("thump", go + gd * 2.0, 0.6)
						gaze_fx.event(int(gsrc.id), gk, go, gd, clampf(Net.num(data.get("t")), 0.0, 10.0), String(gsrc.gaze), float(gs.range), float(gs.w0), float(gs.k))
						_gust_embers(gsrc, gk, go, gd)
		"feed":
			if data is String:
				feed.emit(data.left(160))
		"mind":
			# The Hand of Jupiter: a grip taken ("hold") or let go (how: "hurl", "slam", "drop", "broken", "gone"), by entity ids, made safe.
			if data is Dictionary:
				var mk := str(data.get("k", ""))
				var held_id := int(clampf(Net.num(data.get("t"), -1.0), -1.0, 100000.0))
				var cap_id := int(clampf(Net.num(data.get("c"), -1.0), -1.0, 100000.0))
				if mk == "hold":
					guest_minds[held_id] = {"c": cap_id, "until_ms": Time.get_ticks_msec() + int(clampf(float(data.get("left", 3.0)), 0.0, 5.0) * 1000.0) + 300}
				elif ["hurl", "slam", "drop", "broken", "gone"].has(mk):
					guest_minds.erase(held_id)
					if (mk == "hurl" or mk == "slam") and jupiter_fx:
						var fe = entity_by_id(held_id)
						if fe != null:
							jupiter_fx.track_flight(fe.f)
					if me != null and cap_id == int(me.id):
						mind_ready_local = time + clampf(float(data.get("wait", 20.0)), 0.0, 60.0)
		"fx":
			if data is Dictionary and data.get("p") is Array and (data.p as Array).size() == 3:
				var fp := Vector3(data.p[0], data.p[1], data.p[2])
				match str(data.get("k")):
					"hit":
						var fd := Vector3(data.d[0], data.d[1], data.d[2]) if data.get("d") is Array and (data.d as Array).size() == 3 else Vector3.UP
						var fj := clampf(float(data.get("J", 5.0)), 0.0, 80.0)
						if data.get("g") is Array and (data.g as Array).size() == 3:
							glance_fx(fp, Vector3(data.g[0], data.g[1], data.g[2]).limit_length(1.0), fj)
						elif fj > 6.0 and bool(data.get("st", false)):
							stone_hit_fx(fp, fd, fj)
						elif fj > 6.0:
							var wv = entity_by_id(int(data.get("v", -1)))
							var gopened := int(clampf(float(data.get("o", -1)), -1.0, 2000.0))
							var gturned := bool(data.get("hd", false))
							if gturned:
								hide_fx(fp, fd, fj)
							if not gturned or gopened > 0:
								hit_fx(fp, fd, fj, str(data.get("t", "blunt")), bool(data.get("s", false)), bool(data.get("a", false)), wv.f if wv else null, gopened)
							if bool(data.get("pl", false)):
								plug_fx(fp, fd)
						if me != null and data.get("b") != null and int(clampf(float(data.get("b", -1)), -1.0, 100000.0)) == int(me.id):
							_guest_my_hit(fp, int(clampf(float(data.get("v", -1)), -1.0, 100000.0)))
						if data.get("sn") is Array:
							for sn in (data.sn as Array).slice(0, 3):
								if sn is Array and sn.size() == 2 and (HIT_SOUNDS.has(str(sn[0])) or ClashSound.is_kind(str(sn[0]))):
									sfx(str(sn[0]), fp, clampf(float(sn[1]), 0.0, 1.0))
					"clang":
						# (A host that sends no flag threw its sparks always: kept so for it.)
						if bool(data.get("sp", true)):
							fx.burst("sparks", fp, int(clampf(float(data.get("J", 5.0)) * 3.0, 6.0, 90.0)))
						var ck := str(data.get("s", ""))
						sfx(ClashSound.kind_of(ck) if ClashSound.KEYS.has(ck) else "clang", fp, minf(1.0, clampf(float(data.get("J", 5.0)), 0.0, 80.0) / 8.0))
					"mland":
						# (The Hand of Jupiter's man come down: the flash, the ring of shock, the sparks and the dust, the shake.)
						if jupiter_fx:
							jupiter_fx.land(fp, clampf(float(data.get("J", 30.0)), 0.0, 60.0), bool(data.get("s", false)))
					"pickup":
						sfx("pickup", fp)
					"lodge":
						lodge_fx("free" if str(data.get("w", "")) == "free" else "in", fp, Vector3.UP)
					"pool":
						fx.pool(fp, 1.4 * clampf(float(data.get("s", 1.0)), 0.3, 4.0), 8.0)
					"boom":
						_boom_fx(fp, clampi(int(data.get("n", 4)), 1, 60))
					"pot":
						# (Only a sound there is a file of: what else a host sends is not played.)
						if Sfx and not headless and Sfx.POT_SOUNDS.has(str(data.get("t", ""))):
							Sfx.pot(str(data.t), fp, clampf(float(data.get("g", 1.0)), 0.0, 1.5))
					"nails":
						var nd := Vector3(data.d[0], data.d[1], data.d[2]).limit_length(1.0) if data.get("d") is Array and (data.d as Array).size() == 3 else Vector3.ZERO
						throwables.nail_burst(fp, nd, int(data.get("n", 0)), null, true)
					"torch":
						throwables.lay_torch(fp, Net.num(data.get("y")))
					"boing":
						sfx("boing", fp, 0.8)
					"stomp":
						_stomp_fx(fp, clampf(float(data.get("n", 27)) / 10.0, 0.5, 5.0))
					"voice":
						if Sfx and not headless and Voices.KINDS.has(str(data.get("v"))):
							var vf := str(data.get("f", ""))
							if not vf.is_valid_identifier():
								vf = ""
							Sfx.voice(str(data.v), fp, clampf(float(data.get("g", 1.0)), 0.0, 1.5), clampf(float(data.get("h", 1.0)), 0.3, 3.0), vf)

## (A guest) a blow of his own landed on the man `victim_id` at `p`, as the host told it: noted as the host's own are in `_on_hit` (`my_hit`), for his camera to keep in view.
func _guest_my_hit(p: Vector3, victim_id: int) -> void:
	var ve = entity_by_id(victim_id)
	if ve == null or me == null or not is_instance_valid(ve.f) or not is_instance_valid(me.f) or ve.f == me.f or ve.team == me.team:
		return
	my_hit = {"p": p, "f": ve.f, "t": time}

## The roster for the step's loop over the men (_physics_process): for each team, those a man of it may go for (its foes: not of his team, not harmless) or a beast of it
## (its prey: other beasts only where harmless, a goat), and the world a bot of it is given (its own men). nearest_enemy and _world_of asked every entity's record for its
## team, its kind and whether it is harmless, for every bot, every step: two and a half million instructions of a fight of sixteen, and none of it changes while the loop
## runs. Made at a team's first asking in the loop, good while the loop runs and nobody has come or gone (`entities` as long as it was); else the two ask as they did.
var _roster_live := false
var _roster_n := 0
var _roster_foes := {}
var _roster_prey := {}
var _roster_own := {}
func _roster_begin() -> void:
	_roster_foes.clear()
	_roster_prey.clear()
	_roster_own.clear()
	_roster_n = entities.size()
	_roster_live = true

func _roster_of(team, beast: bool) -> Array:
	var tab: Dictionary = _roster_prey if beast else _roster_foes
	var got = tab.get(team)
	if got == null:
		got = []
		for o in entities:
			if o.team == team:
				continue
			var harmless = o.get("harmless", false)
			if not (o.kind == "beast" and beast and not harmless) and not (harmless and not beast):
				got.append(o)
		tab[team] = got
	return got

func nearest_enemy(e: Dictionary, blind := false):
	var best = null
	var bd := INF
	var p: Vector3 = e.f.torso.global_position
	var cands := []
	var team = e.team
	var beast: bool = e.kind == "beast"
	if _roster_live and entities.size() == _roster_n:
		for o in _roster_of(team, beast):
			if o.f.alive:
				cands.append(o)
	else:
		for o in entities:
			if o.team == team or not o.f.alive:
				continue
			var harmless = o.get("harmless", false)
			if not (o.kind == "beast" and beast and not harmless) and not (harmless and not beast):
				cands.append(o)
	# Predators cannot resist a goat.
	if e.kind == "beast":
		for o in cands:
			if o.get("harmless", false) and o.f.torso.global_position.distance_to(p) < 12.0:
				return o
	# A bot (or a beast) cannot pick out a man through smoke: it has lost him (a smoke pot's cloud: Throwables.smoke_blocks).
	if blind and throwables != null and throwables.has_smoke():
		cands = cands.filter(func(o): return not throwables.smoke_blocks(p, o.f.torso.global_position))
	var st = social.target_for(e, cands) if social else null
	if st is Dictionary and st.has("only"):
		cands = st.only
	elif st != null:
		return st
	for o in cands:
		# (A statue is a target that does not fight: a living man within six metres more is looked to first. Nothing else left, it is smashed.)
		var d := p.distance_to(o.f.torso.global_position) + (6.0 if o.f.petrified else 0.0)
		if d < bd:
			bd = d
			best = o
	return best

## What the match's leaving the world does: the time scale and the sun's gravity put back, a replay's pause let go (left in the middle of a replay, which pauses the game and lets go only at
## its end, the game would be frozen behind the menu).
func _leave_world() -> void:
	Engine.time_scale = 1.0
	if hold:
		hold = false   # (left before the game began: the world is woken and drawn again, the veil goes with the match)
		_hold_off()
	if is_inside_tree():
		PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.81)
		if killcam and killcam.playing:
			get_tree().paused = false

func _exit_tree() -> void:
	if not _let_go:
		_leave_world()

## A match let go of (`let_go`): its leaving the world is done, and what is left of it is being taken down.
var _let_go := false
## How many nodes a frame takes down of a match let go of (0: as many as fit in `let_go_budget_us`; a test's: a number, for the same every time).
var let_go_each := 0
var let_go_budget_us := 6000

## Whether a match that is over is taken down over the frames that follow (with a screen: freeing the 1400 to 2400 nodes of a fight of eight, the sand, its men and the dead, all in the frame the
## next match is built in, was a stop of 0.2 to 0.9 s: the user's record, "nodes -2054": the drawing's and the physics' own bookkeeping of every body and every cube instance).
func staged_exit() -> bool:
	return stage_in and (stage_always or (not headless and _has_screen()))

## The match is over and whoever held it lets go of it. At once the world is rid of it: nothing of it moves, is drawn, struck or heard, and what its leaving used to do at the end of the
## frame (the time scale and gravity put back) is done now, not over the next match's own, built in the same frame (an Emperor's decree of gravity or of slow time was put back to the
## world's by the old match's late leaving; the crowd's murmur likewise, Arena). Its systems (the sand and its lights, the combat, the effects) go as they always went, at the end of the
## frame; its men, their weapons and what they left lie out of the world until each is taken down, a few a frame, and the match itself goes last.
func let_go() -> void:
	if _let_go:
		return
	if not staged_exit() or not is_inside_tree():
		queue_free()
		return
	_let_go = true
	over = true   # (what is still being built for it stops: bring_in, a guest's queue)
	_leave_world()
	process_mode = Node.PROCESS_MODE_DISABLED
	visible = false
	var systems := {}
	for sys in [fx, arena, combat, items, throwables, hazards, killcam, input, cam, tut]:
		if sys != null and is_instance_valid(sys):
			systems[sys.get_instance_id()] = true
	var bulk: Array = []
	for c in get_children():
		if systems.has(c.get_instance_id()):
			c.queue_free()
		else:
			bulk.append(c)
	# (Not in this frame: what held the match, its HUD, looks at it once more before it is freed at the end of the frame. A frame is over when the engine's count of them has moved on: a
	# `process_frame` asked for from a timer's or a coroutine's turn comes in the frame it is asked in.)
	var frame0 := Engine.get_process_frames()
	while Engine.get_process_frames() == frame0 and is_inside_tree():
		await get_tree().process_frame
	while not bulk.is_empty() and is_inside_tree():
		var t0 := Time.get_ticks_usec()
		var n := 0
		while not bulk.is_empty() and ((let_go_each > 0 and n < let_go_each) or (let_go_each <= 0 and (n == 0 or Time.get_ticks_usec() - t0 < let_go_budget_us))):
			var c = bulk.pop_back()
			n += 1
			if is_instance_valid(c):
				(c as Node).free()
		if bulk.is_empty():
			break
		await get_tree().process_frame
	queue_free()

func sfx(kind: String, at: Vector3, gain := 1.0) -> void:
	if Sfx and not headless:
		Sfx.play(kind, at, gain)

## The name of the sound the last pot to burst was heard as (a test looks at it where no sound is played).
var last_pot_sound := ""

## A pot bursting at `at`: the sound of its kind (Sfx.pot), heard here and by the guests.
func pot_sound(type: String, at: Vector3, gain := 1.0) -> void:
	last_pot_sound = Sfx.pot_key(type) if Sfx else type
	if Sfx and not headless:
		Sfx.pot(type, at, gain)
	if role == "host":
		Net.send_all("fx", {"k": "pot", "t": last_pot_sound, "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "g": snappedf(gain, 0.01)}, false)

## A character's voice from his mouth (Voices): heard here, and by the guests.
func say(f, kind: String, gain := 1.0, event := "") -> void:
	if kind == "" or f == null or not is_instance_valid(f):
		return
	var at: Vector3 = f.head.global_position if f.get("head") and not f.head.severed else f.torso.global_position
	if f is Beast:
		gain *= Voices.call_gain(f.species)
	var pitch := Voices.pitch_of(f)
	var file := Voices.file_key(f, event) if event != "" else ""
	# A rendered voice is already the animal's own depth; only the odd-sized get a shift.
	var fp := clampf(pitch / Voices.pitch_of_species(f), 0.7, 1.4) if file != "" else pitch
	if Sfx and not headless:
		Sfx.voice(kind, at, gain, fp, file)
	if role == "host":
		Net.send_all("fx", {"k": "voice", "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "v": kind, "g": snappedf(gain, 0.01), "h": snappedf(fp, 0.01), "f": file}, false)

## The crowd's favour (filled in by the crowd module when there is one).
func crowd_add(f, n: float, why: String) -> void:
	if spectacle and role != "guest":
		spectacle.add(f, n, why)

func has_gadget(e: Dictionary, id: String) -> bool:
	return e.get("gadgets", []).has(id)

## Blood, sparks and marks for a blow at `p` (host and guests alike): a cut sprays, a thrust
## spurts, a blunt blow bruises with little blood; a limb coming off opens the floodgates. As much
## blood as the wound is big (`opened`: the voxels the blow took out of him; -1 not known, then as
## hard as the blow was): a nick spits a little, a gash throws a spray, a limb off a fountain. What
## it throws comes down on the sand and lands on whoever stands close in its way (`victim` not).
func hit_fx(p: Vector3, dir: Vector3, J: float, type: String, severed := false, artery := false, victim = null, opened := -1) -> void:
	if headless:
		return
	var bronze := is_bronze(victim)
	var fiery := bleeds_fire(victim)
	if artery and not dec.confetti:
		# A cut artery sprays: a jet of blood back out of the wound, and a splash on the sand.
		fx.burst("ichorspurt" if bronze else ("emberstream" if fiery else "spurt"), p, 90, (-dir + Vector3(0, 0.5, 0)).normalized(), 1.3)
		if not bronze and not fiery:
			fx.blood_at(Vector3(p.x - dir.x * 0.6, 0, p.z - dir.z * 0.6), 0.6)
	arena.set_excitement(maxf(arena.excitement, minf(1.0, J / 45.0 + (0.6 if severed else 0.0))))
	# (A gladius's nick on a chest takes some fifty voxels, a deep cut a hundred and twenty.)
	var w := clampf(opened / 120.0, 0.0, 2.5) if opened >= 0 else clampf(J / 28.0, 0.15, 2.0)
	if bronze:
		_bronze_hit_fx(p, dir, J, w, severed)
		return
	if fiery:
		_firebird_hit_fx(p, dir, J, w, severed)
		return
	var flesh := 1.0 if type != "blunt" else 0.5
	var n := int(clampf((4.0 + 46.0 * w) * flesh, 3.0, 140.0)) + (120 if severed else 0)
	var up := (dir + Vector3(0, 0.6, 0)).normalized()
	fx.burst("confetti" if dec.confetti else "blood", p, n, up, 0.8 + J / 40.0)
	if w > 0.15 and not dec.confetti and type != "blunt":
		fx.burst("bloodmist", p, int(clampf(4.0 + 16.0 * w, 4.0, 40.0)), (dir + Vector3(0, 0.3, 0)).normalized())
	if dec.confetti:
		return
	if w > 0.2 or severed:
		fx.blood_at(Vector3(p.x + dir.x * 0.4, 0, p.z + dir.z * 0.4), clampf(0.12 + 0.22 * w, 0.14, 0.7) * (1.8 if severed else 1.0))
	_drops(p, up, int(round((1.0 + 4.0 * w) * flesh)), 1.5 + J / 25.0, clampf(0.06 + 0.05 * w, 0.06, 0.18))
	if type != "blunt" and J > 8.0 and w > 0.1:
		_cast_off(p, dir, J, w)
	if severed:
		# The fountain: blood thrown up out of him as the limb goes (the stump pours on after:
		# VoxelPart.add_stream), and a pool where it comes down.
		fx.burst("spurt", p, 160, (Vector3.UP * 0.9 - dir * 0.3).normalized(), 1.5)
		_late_mark(p, 0.75, 0.45)
	if w > 0.12:
		_spatter(p, dir, clampf(w * flesh * 0.8, 0.0, 1.0), victim)

## A blow on Talos (hit_fx): sparks off the bronze, and where it opened him molten gold thrown out of the wound, in place of blood; no mark on the sand. Drawing only.
func _bronze_hit_fx(p: Vector3, dir: Vector3, J: float, w: float, severed: bool) -> void:
	var away := (-dir + Vector3(0, 0.5, 0)).normalized()
	fx.burst("sparks", p, int(clampf(J * 0.7, 3.0, 30.0)), away, 0.8 + J / 50.0)
	if w > 0.12 or severed:
		fx.burst("ichor", p, int(clampf(6.0 + 40.0 * w, 6.0, 90.0)) + (80 if severed else 0), (dir + Vector3(0, 0.6, 0)).normalized(), 0.8 + J / 40.0)
	if severed:
		fx.burst("ichorspurt", p, 120, (Vector3.UP * 0.9 - dir * 0.3).normalized(), 1.4)

## A blow on the Phoenix (hit_fx): sparks off the flame, and where it opened it a spray of embers and a lick of fire thrown out of the wound, in place of blood; no mark on the sand. Drawing only.
func _firebird_hit_fx(p: Vector3, dir: Vector3, J: float, w: float, severed: bool) -> void:
	var out := (dir + Vector3(0, 0.6, 0)).normalized()
	fx.burst("sparks", p, int(clampf(J * 0.5, 3.0, 24.0)), out, 0.8 + J / 50.0)
	if w > 0.12 or severed:
		fx.burst("ashspark", p, int(clampf(8.0 + 40.0 * w, 8.0, 90.0)) + (60 if severed else 0), out, 0.9 + J / 40.0)
		fx.burst("fire", p, int(clampf(4.0 + 14.0 * w, 4.0, 30.0)), out, 0.6)
	if severed:
		fx.burst("emberstream", p, 80, (Vector3.UP * 0.9 - dir * 0.3).normalized(), 1.3)

## The Nemean Lion's hide turned a blade (host and guests): sparks thrown off the way the blow came, and a few pale glints that hang a moment where it rang. Drawing only.
func hide_fx(p: Vector3, dir: Vector3, J: float) -> void:
	if headless or fx == null:
		return
	var away := (-dir + Vector3(0, 0.45, 0)).normalized()
	fx.burst("sparks", p, int(clampf(J * 1.2, 6.0, 40.0)), away, 0.9 + J / 50.0)
	fx.burst("hidegleam", p, int(clampf(4.0 + J / 6.0, 5.0, 14.0)), away, 0.8)

## The nail goes from Talos' heel (host and guests): a bolt of gold sparks thrown out of the wound, the first of the ichor, and a flash of heat. Drawing only.
func plug_fx(p: Vector3, dir: Vector3) -> void:
	if headless or fx == null:
		return
	var away := (-dir + Vector3(0, 0.4, 0)).normalized()
	fx.burst("goldspark", p, 46, away, 1.3)
	fx.burst("ichor", p, 26, (away + Vector3(0, 0.5, 0)).normalized(), 1.0)
	fx.flash(p, Color(1.0, 0.72, 0.25), 6.0, 5.0)

## What a blade carries out of the wound flies on the way the blow was going: a spray along it, and
## drops on the sand in a line, smaller the further they flew, landing a moment after; as much as
## the wound gave (`w`).
func _cast_off(p: Vector3, dir: Vector3, J: float, w: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.05:
		return
	var fd := flat.normalized()
	fx.burst("blood", p + fd * 0.05, int(clampf(6.0 + 30.0 * w, 6.0, 70.0)), (fd + Vector3(0, 0.22, 0)).normalized(), 1.3 + J / 50.0)
	var side := Vector3(-fd.z, 0.0, fd.x)
	var ang := atan2(fd.x, fd.z)
	for i in 1 + int(clampf(3.0 * w, 0.0, 4.0)):
		var at := p + fd * (0.5 + 0.45 * i + randf() * 0.15) + side * randf_range(-0.1, 0.1)
		_late_mark(at, clampf(0.06 + 0.08 * w, 0.06, 0.3) * (1.0 - 0.12 * i), 0.25 + 0.07 * i, ang, 1.8)

## Drops of a spray coming down on the sand where they would: `n` of them flung along `d` at up to
## `speed`, each landing when it would (and running together where they fall together).
func _drops(p: Vector3, d: Vector3, n: int, speed: float, size: float) -> void:
	for i in mini(n, 12):
		var v := (d + Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.4), randf_range(-0.5, 0.5))).normalized() * speed * randf_range(0.35, 0.8)
		var t := (v.y + sqrt(maxf(0.0, v.y * v.y + 19.6 * maxf(0.05, p.y)))) / 9.8
		var at := p + Vector3(v.x, 0.0, v.z) * t
		_late_mark(at, size * randf_range(0.7, 1.3), minf(t, 1.2), atan2(v.x, v.z), 1.0 + 0.3 * Vector2(v.x, v.z).length())

## Blood on the sand under `at` a moment from now (when what was thrown comes down): pooling with
## what is there.
func _late_mark(at: Vector3, size: float, delay: float, angle := -1.0, stretch := 1.0) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func() -> void:
		if is_instance_valid(fx):
			fx.blood_at(Vector3(at.x, 0.0, at.z), size, angle, stretch))

## Blood thrown off a wound lands on whoever stands close in its way, friend or foe: the man who
## struck, a man beside them (arms, chest, face, thighs: the nearer the more, more on the side it
## flew to), and a shield held there, the wounded man's own too; as much as the wound gave
## (`amount` 0..1). Drawing only.
func _spatter(p: Vector3, dir: Vector3, amount: float, victim) -> void:
	var fd := Vector3(dir.x, 0.0, dir.z)
	fd = fd.normalized() if fd.length_squared() > 1e-4 else Vector3.ZERO
	var spots := 0
	for e in entities:
		var a = e.get("f")
		if a == victim or not is_instance_valid(a) or not (a is Fighter) or a is Beast:
			continue
		var f: Fighter = a
		if f.torso == null or f.torso.global_position.distance_to(p) > 2.2 * f.S:
			continue
		var reach := (0.6 + 0.7 * amount) * f.S
		for pt in [f.arm.R.fore, f.arm.R.upper, f.torso, f.head, f.arm.L.fore, f.arm.L.upper, f.by_name.get("thighR"), f.by_name.get("thighL")]:
			if pt == null or not is_instance_valid(pt):
				continue
			var part: VoxelPart = pt
			if part.severed or part.missing:
				continue
			var q := part.to_local(p)
			var lp := q.clamp(-part.half_ext, part.half_ext)
			var to := part.to_global(lp) - p
			var near := to.length()
			if near > reach:
				continue
			# (More where the blood flew, along the blow; less behind it. Spread over the side that
			# faces the wound, not into him.)
			var way := 1.0 if fd == Vector3.ZERO or near < 1e-3 else clampf(0.55 + 0.6 * fd.dot(to / near), 0.25, 1.15)
			var o := q - lp
			var ax := 0 if absf(o.x) >= absf(o.y) and absf(o.x) >= absf(o.z) else (1 if absf(o.y) >= absf(o.z) else 2)
			var v := part.vf * part.part_scale
			var k := int(round((1.0 - near / reach) * way * (2.0 + 8.0 * amount)))
			for i in k:
				var jit := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * v * 3.5
				jit[ax] = 0.0
				part.wound((lp + jit).clamp(-part.half_ext, part.half_ext), v * randf_range(1.2, 2.2) * (0.8 + 0.4 * amount), "blood")
			spots += k
			if spots >= 20:
				return
		var sh = f.weapons.get("L")
		if is_instance_valid(sh) and sh is Weapon and sh.is_shield:
			_spray_on(sh, p, amount)
	if is_instance_valid(victim) and victim is Fighter:
		var vs = victim.weapons.get("L")
		if is_instance_valid(vs) and vs is Weapon and vs.is_shield:
			_spray_on(vs, p, amount)

## Spots of blood on a weapon (a shield) where it is nearest `p`, if it is near.
func _spray_on(w: Weapon, p: Vector3, amount: float) -> void:
	if w.vox.is_empty():
		return
	var q := w.to_local(p) / w.vs
	var best := -1
	var bd := INF
	var places := w.voxel_places()
	var nc = Greedy.core()
	if nc != null and nc.has_method("point_nearest"):
		best = nc.point_nearest(places, w.alive, q)
		if best >= 0:
			bd = places[best].distance_squared_to(q)
	else:
		for i in w.vox.size():
			if w.alive[i] == 0:
				continue
			var d := places[i].distance_squared_to(q)
			if d < bd:
				bd = d
				best = i
	if best < 0 or sqrt(bd) * w.vs > 1.4:
		return
	var c := Vector3(w.vox[best][0], w.vox[best][1], w.vox[best][2])
	# (The spots lie over one another: each voxel they wet is drawn once, after them all.)
	var wet := {}
	for s in 3 + int(amount * 5.0):
		w.bloody(w.to_global((c + Vector3(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0), randf_range(-1.0, 1.0))) * w.vs), 0.45 + 0.4 * amount, wet)
	w.draw_blood(wet.keys())

## A hand has closed on a weapon it reached for (G) and holds it now.
func _on_took_up(f, w) -> void:
	if not is_instance_valid(w):
		return
	feed.emit(Loc.t("%s picks up a %s") % [f.display_name, Loc.lower(String(w.design.get("name", "Weapon")))])
	var at: Vector3 = f.hand_world("R" if f.weapons.R == w else "L")
	sfx("pickup", at)
	if role == "host":
		Net.send_all("fx", {"k": "pickup", "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]}, false)

## A blow left the weapon in him ("in"), or it was wrenched out of him ("free"): the bite of it
## going in and holding, the tearing and the blood of it coming out (host and guests).
func _on_lodged(f, w, what: String, at: Vector3) -> void:
	if role == "guest":
		return
	lodge_fx(what, at, w.global_transform.basis.y if is_instance_valid(w) else Vector3.UP)
	if what == "in" and is_instance_valid(w) and w.stuck != null and is_instance_valid(w.stuck.char):
		feed.emit(Loc.t("%s's %s is stuck fast in %s!") % [f.display_name, String(w.design.get("name", "weapon")).to_lower(), w.stuck.char.display_name])
	if role == "host":
		Net.send_all("fx", {"k": "lodge", "w": what, "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)]}, false)

func lodge_fx(what: String, at: Vector3, dir: Vector3) -> void:
	if what == "free":
		sfx("chop", at, 0.6)
		sfx("flat", at, 0.4)
		if not headless and fx:
			fx.burst("confetti" if dec.confetti else "blood", at, 50, (dir + Vector3(0, 0.5, 0)).normalized(), 1.2)
	else:
		sfx("crunch", at, 0.45)

## What a blow sounds like, as [kind, gain] pairs: steel skidding off a plate, the flat of a blade
## slapping flesh, a clean cut biting in, a stab, a knock; bone giving way under it and a plate
## ringing on top.
const HIT_SOUNDS := ["scrape", "flat", "chop", "slash", "stab", "thud", "crunch", "clang"]
static func hit_sounds(h: Dictionary) -> Array:
	if h.get("blast", false):
		return []
	var res: Dictionary = h.get("res", {}) if h.get("res") is Dictionary else {}
	var J := float(h.get("J", 0.0))
	var g := minf(1.0, J / 30.0)
	if res.get("glance", 0.0):
		# Steel skidding off a plate of metal is the "shing" of a blade drawn on a blade; off anything else, a scrape.
		if _armor_key(h, String(res.get("armor_mat", ""))) != "":
			return [[ClashSound.kind_of("slide_shing"), clampf(0.3 + J / 40.0, 0.3, 0.8)]]
		return [["scrape", clampf(0.3 + J / 40.0, 0.3, 0.7)]]
	if res.get("stone", false):
		# Stone: it rings, and where it chips or breaks it cracks.
		var so := [["clang", clampf(0.3 + J / 60.0, 0.3, 0.75)]]
		if res.get("stone_broke", false) or not (res.get("removed", []) as Array).is_empty():
			so.append(["crunch", clampf(0.4 + J / 60.0, 0.4, 0.9)])
		return so
	var out := []
	match String(h.get("type", "blunt")):
		"edge":
			if res.get("slid", false):
				out.append(["flat", clampf(0.25 + J / 40.0, 0.25, 0.7)])
			elif J > 8.0 and not res.get("armor", false):
				out.append(["chop", minf(0.8, J / 35.0)])
			else:
				out.append(["slash", g])
		"point":
			out.append(["stab", g])
		_:
			# A fist lands short and dry, a foot or a stamp heavier: the same thud, the fist's a
			# little lighter than its weight, the foot's a little fuller.
			if h.get("punch", false):
				out.append(["thud", clampf(0.2 + J / 45.0, 0.2, 0.75)])
			elif h.get("kick", false):
				out.append(["thud", clampf(0.4 + J / 25.0, 0.4, 1.0)])
			else:
				out.append(["thud", g])
	# (Laid under the blow's own sound, not over it: two and three at full strength at once
	# were a din.)
	# A bone broken through is heard over the blow: a loud, wet snap.
	if res.has("fractured") or res.has("broke"):
		out.append(["crunch", clampf(0.5 + J / 60.0, 0.5, 0.85)])
	elif res.get("bone", false):
		out.append(["crunch", clampf(0.25 + J / 60.0, 0.25, 0.6)])
	if res.get("armor", false):
		# A weapon of metal on a plate of metal is a clash of its own kind (a helmet, a breastplate, a bracer or a greave: ClashSound); bare flesh on a plate is heard as that: the plate rings louder
		# than under a weapon's blow, the thud of the knuckles or the heel under it.
		var ak := _armor_key(h, String(res.get("armor_mat", "")))
		if ak != "":
			out.append([ClashSound.kind_of(ak), clampf(0.3 + g * 0.55, 0.3, 0.85)])
		else:
			out.append(["clang", g * (0.6 if h.get("punch", false) or h.get("kick", false) else 0.3)])
	# The myth pack: a hide that turns a blade rings (the Nemean Lion's), Talos is bronze and every blow on him rings, and the nail going from his heel rings loudest.
	if res.get("hide", false):
		out.append(["clang", clampf(0.4 + J / 45.0, 0.4, 0.85)])
	elif is_bronze(h.get("char")) and J > 5.0:
		var bk := _armor_key(h, "bronze")
		out.append([ClashSound.kind_of(bk) if bk != "" else "clang", clampf(0.35 + J / 50.0, 0.35, 0.8)])
	if res.get("plug", false):
		out.append(["clang", 1.0])
	return out

## The metal-on-metal sound (ClashSound key) of a blow `h` of a weapon on a plate of `plate_mat`, "" for what is not: no weapon, the weapon's spot not metal, the plate not.
static func _armor_key(h: Dictionary, plate_mat: String) -> String:
	var w = h.get("weapon")
	var part = h.get("part")
	if not is_instance_valid(w) or not (w is Weapon) or not is_instance_valid(part) or not (part is VoxelPart):
		return ""
	return ClashSound.for_armor((w as Weapon).sound_class(), String(h.get("mat", "")), plate_mat, String((part as VoxelPart).part_name))

## What of a blow the guests must be told for their own drawing of it (the "fx" message's flags): stone struck ("st": sparks and grit, no blood), a blade
## turned by the Nemean Lion's hide ("hd": sparks and glints), the nail taken from Talos' heel ("pl": a bolt of gold).
static func hit_flags(res) -> Array:
	var out := []
	if res is Dictionary:
		if res.get("stone", false):
			out.append("st")
		if res.get("hide", false):
			out.append("hd")
		if res.get("plug", false):
			out.append("pl")
	return out

## A body of flame (the Phoenix, `bleeds: fire` in its data): what is struck out of it is embers and fire, and nothing of it stains the sand.
static func bleeds_fire(f) -> bool:
	return f is Beast and String(Data.beasts.get(String(f.species), {}).get("bleeds", "")) == "fire"

## A man whose body is bronze (Talos): his blows ring and throw sparks, and what pours from him is molten gold, not blood.
static func is_bronze(f) -> bool:
	return f is Fighter and not (f is Beast) and String(f.mods.get("look", "")) == "talos"

## Sparks off a plate a weapon skidded across, thrown on along `dir` (host and guests).
func glance_fx(p: Vector3, dir: Vector3, J: float) -> void:
	if headless or fx == null:
		return
	fx.burst("sparks", p, int(clampf(J * 2.5, 8.0, 70.0)), dir, 0.9 + J / 30.0)

## Two weapons throw sparks only when they meet hard and fast (user: sparks flew off every touch of two
## blades): the clash's impulse at least SPARK_J and the two coming together at SPARK_V m/s or more at
## the spot. (Bots' clashes, 279 measured: blades laid against each other, a parry that barely moves, a
## shield rim brushed, mostly J 1.3 to 2.4 at under 3 m/s; the blows that were meant, J 6 to 43 at 4 m/s
## and more. 66 of the 279 threw sparks, 7 do now.)
const SPARK_J := 5.0
const SPARK_V := 3.0

static func clang_sparks(J: float, v: float) -> bool:
	return J >= SPARK_J and v >= SPARK_V

## Two weapons that touch over and over, softly, a few tenths of a second apart are held against each other and drawn along: pair -> [when it last touched (the combat's time), how many soft touches in a row].
var _clash_runs := {}
## The key of the last metal-on-metal sound heard here ("" the clang made on the fly): a test looks at it where no sound is played.
var last_clash := ""

func _held_together(c: Dictionary) -> bool:
	var pair := String(c.get("pair", ""))
	if pair == "":
		return false
	if _clash_runs.size() > 64:
		_clash_runs.clear()
	var run = _clash_runs.get(pair)
	var n := 1
	if run != null and combat.time - float(run[0]) <= ClashSound.BIND_GAP and float(c.J) < ClashSound.BIND_J:
		n = int(run[1]) + 1
	_clash_runs[pair] = [combat.time, n]
	return n >= ClashSound.BIND_RUN and n % ClashSound.BIND_RUN == 0

func _on_clang(c: Dictionary) -> void:
	var key := String(c.get("key", ""))
	if key != "" and _held_together(c):
		key = "bind_drag"
	last_clash = key
	if Sfx:
		Sfx.play(ClashSound.kind_of(key) if key != "" else "clang", c.p, minf(1.0, c.J / 8.0))
	var sparks := clang_sparks(c.J, float(c.get("v", INF)))
	if sparks:
		fx.burst("sparks", c.p, int(clampf(c.J * 3.0, 6.0, 90.0)), Vector3.UP, 0.8 + c.J / 30.0)
	# (The guests hear the clash as the host's ear does, past a touch; they see the sparks only if it threw any.)
	if c.J > 2.0 and role == "host":
		Net.send_all("fx", {"k": "clang", "p": [snappedf(c.p.x, 0.01), snappedf(c.p.y, 0.01), snappedf(c.p.z, 0.01)], "J": snappedf(c.J, 0.1), "sp": sparks, "s": key}, false)

## A blow that did not come through the physics contacts (a slam, a man landing on another).
func report_hit(h: Dictionary) -> void:
	combat.hit.emit(h)

func humans() -> Array:
	return entities.filter(func(x): return x.kind == "local" or x.kind == "remote")

func enemies() -> Array:
	return entities.filter(func(x): return x.team == ENEMY_TEAM)

func _check_round(dt: float) -> void:
	if over:
		return
	if modes:
		modes.check(dt)
		return
	if not doctor_wait.is_empty():
		# Nobody fights on while a man is at the physician (a guest who never answers is let go).
		doctor_t += dt
		if doctor_t < 150.0:
			return
		doctor_wait.clear()
	if between > 0.0:
		between -= dt
		if between <= 0.0:
			_spawn_round(round + 1)
			_banner(Loc.t("Round %d of 3") % (round + 1), "")
		return
	# Beaten is beaten: dead, or out cold on the sand and never getting up again, or down on
	# the sand unable to stand (crawling at most) for UNFIT_OUT seconds.
	var alive_h := humans().filter(func(x): return not x.f.is_beaten() and x.f.dying <= 0.0 and not _unfit(x, dt))
	_lift_tick(dt)
	var alive_e := enemies().filter(func(x): return _boss_fights_on(x) or (not x.get("beaten", false) and not x.f.is_beaten() and not _unfit(x, dt) and not yielded_out(x)))
	if role != "guest" and not late_wave.is_empty() and (time >= late_at or (alive_e.is_empty() and coming == 0)):   # (not while the first wave is still being brought in)
		_spawn_late()
		return
	# Once the round is called (every foe dead or out of it), a foe it counted beaten stays
	# beaten: he does not get up and fight on after its kill cam. (Before that, a man who comes
	# round gets up and fights again.)
	# (Not while foes are still on their way in, built over these frames: bring_in.)
	if alive_e.is_empty() and coming == 0 and mode != "training" and mode != "yard":
		_hold_beaten(enemies())
	# Beaten without dying (out cold, or down for good): on the kill cam's tape as a kill.
	for x in entities:
		if x.f.alive and not x.get("taped", false) and not alive_h.has(x) and not alive_e.has(x) and (x.team == ENEMY_TEAM or humans().has(x)):
			x.taped = true
			_tape_kill(x.f, "out")
	if mode == "training":
		for e in enemies():
			# (One who has given himself up is done with, as one who fell: the next man comes in, and he is led off the sand when that one is on his way.)
			if e.f.alive and e.get("respawned", false) and yielded_out(e) and time - float(e.get("yield_at", time)) >= Social.YIELD_OUT + YIELD_LED_OFF:
				remove_corpse(e)
				continue
			if (not e.f.alive or yielded_out(e)) and not e.get("respawned", false) and training.get("respawn", true):
				e.respawned = true
				var spec: Dictionary = e.spec.duplicate()
				spec.erase("id")
				if e.kind == "beast":
					if staging():
						_respawn_beast_staged(spec, String(e.get("training", "fights")))
					else:
						var nb = spawn_beast(spec)
						if nb:
							nb.training = e.get("training", "fights")
				else:
					_respawn_staged(spec, String(e.get("training", "fights")))
		_training_tick(dt)
		return
	if mode == "yard":
		# Nobody stays dead in the yard: a man killed there (a friend's blade, a bad fall) is
		# back on his feet by the gate three seconds later, whole, with his kit.
		for e in humans():
			if not e.f.alive:
				e.dead_t = float(e.get("dead_t", 0.0)) + dt
				if e.dead_t >= YARD_RESPAWN:
					if staging():
						_respawn_apart(e)
					else:
						respawn_player(e)
		return
	if mode == "circus":
		_check_circus(alive_h, alive_e)
		return
	if alive_h.is_empty():
		var crawled := humans().any(func(x): return x.f.alive)
		_hold_beaten(humans())
		var why := ("None of you can stand. The crowd moves on. Your campaign ends here: the next begins at the first bout." if mode == "campaign" else "None of you can stand. The crowd moves on.") if crawled else ("The crowd moves on. Your campaign ends here: the next begins at the first bout." if mode == "campaign" else "The crowd moves on.")
		var sub := Loc.t(why)
		# A Legionary goes back to his checkpoint, not to the first bout (it said the campaign was over).
		var back := CampaignRun.falls_back_to(coop) if mode == "campaign" else 0
		if back > 0:
			sub = Loc.t("You fell. Back to the last checkpoint: bout %d, as you left it.") % back
		_end(false, "You can fight no more" if crawled else "You fall", sub)
		return
	if alive_e.is_empty() and coming == 0:
		if mode == "campaign":
			round_pay += paid(float(stage_info.get("roundPay", 10)))
			if round + 1 < int(stage_info.get("rounds", []).size()):
				between = 2.5
				_settle_beaten(true)
				feed.emit(Loc.t("Round %d won") % (round + 1))
				if role != "guest":
					_round_wounds()
				_round_replay()
				return
			var base := paid(float(stage_info.get("stagePay", 30)))
			var crowd := int(round(base * CROWD_BONUS * spectacle.heat(humans())))
			# A party: the crowd crowns its favourite of them, who brings the purse a share more
			# and wears the laurel through the next bout (PartyGlory).
			favourite_now = PartyGlory.favourite(party_favour()) if coop else ""
			var fav := PartyGlory.bonus(base) if favourite_now != "" else 0
			var pay := base + round_pay + crowd + fav
			bout_purse = {"each": pay, "base": base, "rounds": round_pay, "crowd": crowd, "fav": fav, "favourite": favourite_now}
			var purse := ("%d denarii to each of you" if players_count > 1 else "%d denarii") % pay
			if crowd > 0:
				purse += Loc.t(", %d of them the crowd's") % crowd
			if fav > 0:
				purse += Loc.t(", %d for its favourite, %s") % [fav, favourite_now]
				feed.emit(Loc.t("The crowd crowns %s its favourite") % favourite_now)
			_end(true, Loc.t("Bout %d won" if stage_info.get("duel", false) else "Stage %d cleared") % stage, Loc.t("%s. Back to the yard: spend, mend, gear up.") % purse, pay)
		else:
			_end(true, "Victory", "")

## A party's edge: a player beaten down (his torso or his head spent, not the blood gone) is spared at death's door while a friend
## still stands to lift him (Fighter.dying). Not one who bleeds to death: as alone in the campaign, in every mode, the blood gone is
## the end of him (user: players had stopped bleeding to death in a room). Nor one hurt past any saving, the head gone or the brain
## torn through, the heart torn, the trunk a wreck (Fighter.beyond_saving; user): he dies where he falls and no one lifts him.
## Alone, or the last one up, he dies as he always did.
var deaths_door := true
func _may_spare(f: Fighter, cause: String) -> bool:
	if not deaths_door or role == "guest" or mode == "yard" or mode == "training" or cause == "bleed":
		return false
	return humans().any(func(x): return x.f != f and x.f is Fighter and x.f.alive and x.f.dying <= 0.0 and not x.f.is_beaten())

## A man of the party's tally (PartyGlory; alone, his run's scroll: RunScroll): `k` (kills, lifts,
## limbs lost, cut: limbs he cut off, RunScroll.WEAPON and a weapon's name: its kills) by `n`. The
## host's (or a lone game's) count, in the campaign; anyone else (a foe, a beast) is not counted.
func _tally(f, k: String, n := 1) -> void:
	if not (coop or mode == "campaign") or role == "guest" or f == null or not is_instance_valid(f):
		return
	var e = entity_of(f)
	if e == null or not (e.kind == "local" or e.kind == "remote"):
		return
	var row: Dictionary = party_tally.get(f.display_name, {})
	row[k] = int(row.get(k, 0)) + n
	party_tally[f.display_name] = row

## A man of the party's tally of a quantity that is not a count (the damage he dealt and took): `v` more of `k`, kept as it comes (BoutReport.build rounds it).
func _tally_add(f, k: String, v: float) -> void:
	if not (coop or mode == "campaign") or role == "guest" or f == null or not is_instance_valid(f):
		return
	var e = entity_of(f)
	if e == null or not (e.kind == "local" or e.kind == "remote"):
		return
	var row: Dictionary = party_tally.get(f.display_name, {})
	row[k] = float(row.get(k, 0.0)) + v
	party_tally[f.display_name] = row

## The most of a quantity a man of the party reached (his hardest blow).
func _tally_max(f, k: String, v: float) -> void:
	if not (coop or mode == "campaign") or role == "guest" or f == null or not is_instance_valid(f):
		return
	var e = entity_of(f)
	if e == null or not (e.kind == "local" or e.kind == "remote"):
		return
	var row: Dictionary = party_tally.get(f.display_name, {})
	row[k] = maxf(float(row.get(k, 0.0)), v)
	party_tally[f.display_name] = row

## A blow counted for the bout's report: the damage a man of the party took (from anyone, a hazard too), and what a man of it dealt to one not of his side (the damage, the blows
## that landed, the hardest of them). A blow the shield took did no damage and counts for nothing.
func _tally_hit(h: Dictionary) -> void:
	if not (coop or mode == "campaign") or role == "guest" or not (h.get("res") is Dictionary):
		return
	var dm := float(h.res.get("dmg", 0.0))
	var victim = h.get("char")
	if dm <= 0.0 or victim == null or not is_instance_valid(victim):
		return
	_tally_add(victim, "hurt", dm)
	var by = h.get("attacker")
	if by == null or by == victim or not is_instance_valid(by):
		return
	var ea = entity_of(by)
	var ev = entity_of(victim)
	if ea != null and ev != null and ea.team != ev.team:
		_tally_add(by, "dmg", dm)
		_tally(by, "hits")
		_tally_max(by, "big", float(h.get("J", 0.0)))

## The bout's report (BoutReport): every man of the party, what he did, and what the purse was made of.
func _bout_report(won: bool) -> Dictionary:
	var order := []
	var alive := {}
	var favour := {}
	for e in humans():
		if not is_instance_valid(e.f):
			continue
		var n: String = e.f.display_name
		if order.has(n):
			continue
		order.append(n)
		alive[n] = e.f.alive
		favour[n] = spectacle.get_favor(e.f)
	return BoutReport.build(order, party_tallies(), alive, favour, bout_purse, time, won)

## The hardest setting (the trainer's Extreme): the old rules stand there, a player's arm breaks
## as any man's does.
func _extreme() -> bool:
	if mode == "training":
		return float(training.get("difficulty", 0.5)) >= 0.9
	return modes != null and float(modes.difficulty) >= 0.9

## The dead set down for the one who dealt it: the bout's kills and the tallies (PartyGlory, the
## run's scroll), once for each of them however he died (user: the scroll read nothing for the foes
## who bled out of a wound after the blow, or who were beaten and fell only after the bout was called).
var kill_credited := {}
func _credit_kill(victim, attacker, weapon = null) -> void:
	if victim == null or attacker == null or victim == attacker or not is_instance_valid(victim) or not is_instance_valid(attacker) or kill_credited.has(victim):
		return
	kill_credited[victim] = true
	if modes != null:
		modes.on_kill(victim, attacker)
	kills[attacker.display_name] = int(kills.get(attacker.display_name, 0)) + 1
	_tally(attacker, "kills")
	if weapon != null and is_instance_valid(weapon) and String(weapon.design.get("name", "")) != "":
		_tally(attacker, RunScroll.WEAPON + String(weapon.design.name).left(40))

## A man or a beast gone (or beaten) is set down for whoever struck him last: the one who
## bled him, burned him, poisoned him or shoved him to his fall gets the kill as he who dealt the
## last blow does (see _credit_kill).
func _credit_death(f) -> void:
	if role == "guest" or f == null or not is_instance_valid(f):
		return
	var a = f.get("last_attacker")
	if a != null and is_instance_valid(a):
		_credit_kill(f, a, last_hit_of.get(f, {}).get("weapon"))

## The round or the bout called: every foe dead or beaten is set down for whoever struck him last
## (one beaten out of the fight never dies), and a beast beaten but still on its feet goes down and
## dies now, not seconds later behind the kill cam (user: "you won", and the lion stood there, and
## only after the replay did it fall). `finish`: the beaten beasts die.
func _settle_beaten(finish: bool) -> void:
	if role == "guest":
		return
	for e in entities:
		var f = e.f
		if not is_instance_valid(f) or e.kind == "local" or e.kind == "remote":
			continue
		if finish and mode == "campaign" and f is Beast and f.alive and e.team == ENEMY_TEAM:
			f.die("beaten")
		if f.alive and not (f.is_beaten() or e.get("beaten", false)):
			continue
		_credit_death(f)

## The party's tallies of the bout, every one of them in it (a man who did none of it, too).
func party_tallies() -> Dictionary:
	var out := party_tally.duplicate(true)
	for e in humans():
		if is_instance_valid(e.f) and not out.has(e.f.display_name):
			out[e.f.display_name] = {}
	return out

## How much the crowd loves each of the party now (Spectacle), by name.
func party_favour() -> Dictionary:
	var out := {}
	for e in humans():
		if is_instance_valid(e.f):
			out[e.f.display_name] = spectacle.get_favor(e.f)
	return out

## A friend beside a man at death's door holds the revive key LIFT_T seconds to lift him.
func _lift_tick(dt: float) -> void:
	if role == "guest":
		return
	for e in humans():
		var f = e.f
		if not (f is Fighter) or not f.alive or f.state != "stand" or not bool(e.get("input", {}).get("revive", false)):
			e.lift_t = 0.0
			continue
		var who = dying_friend_of(e)
		if who == null:
			e.lift_t = 0.0
			continue
		e.lift_t = float(e.get("lift_t", 0.0)) + dt
		if float(e.lift_t) >= Fighter.LIFT_T:
			e.lift_t = 0.0
			who.f.lift()
			_tally(f, "lifts")
			feed.emit(Loc.t("%s lifts %s") % [f.display_name, who.f.display_name])

## The nearest friend at death's door within reach of `e`, if any.
func dying_friend_of(e: Dictionary):
	var p: Vector3 = e.f.torso.global_position
	var best = null
	var bd := 1.8 * float(e.f.S)
	for o in humans():
		if o == e or not (o.f is Fighter) or not o.f.alive or o.f.dying <= 0.0 or o.f.beyond_saving():
			continue
		var d: float = o.f.torso.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = o
	return best

## A fighter who can no longer stand (legs gone, too little blood, his head ringing) and has lain
## or crawled about on the sand that way for UNFIT_OUT seconds can fight no more: he counts as
## beaten, so a bout where no one on a side can stand is over. So does one who has lain there
## DOWN_OUT seconds on end for whatever reason, never getting up (a ruin of a man the numbers
## still let stand): a bout never hangs on men who cannot fight.
const UNFIT_OUT := 5.0
const DOWN_OUT := 12.0
## One down on the sand who has landed a blow within this many seconds is still fighting, as one crawling at his foe is: neither count runs (user: he lost a bout to a boar
## while still striking it from the sand, "None of you can stand").
const FIGHTING_T := 4.0

## A boss is in the fight till he dies (the owner: "a special case is the boss fights only: if the giant or the bosses are disabled and cannot walk, the fight goes on until the boss dies"):
## a boss or a giant of a boss bout lying with his legs gone, crawling with nothing to hurt with, or out cold is not beaten for that, as any other man is (_unfit, is_beaten); only his death
## ends it (a statue, which a boss may be made, is out of it as any man is).
func _boss_fights_on(e: Dictionary) -> bool:
	var f = e.get("f")
	return bool(e.get("boss", false)) and is_instance_valid(f) and f.alive and not bool(f.get("petrified"))

func _unfit(e: Dictionary, dt: float) -> bool:
	if _boss_fights_on(e):
		e.unfit_t = 0.0
		e.down_t = 0.0
		return false
	var f = e.f
	# A statue can fight no more, however whole he is (user: when every player is turned to stone, that is the end of the fight too): out of it at once, and counted fallen, as a man
	# down for good is, in the modes that stand the fallen up again (his time runs from the stone).
	if f is Fighter and f.alive and f.petrified:
		e.unfit_t = float(e.get("unfit_t", 0.0)) + dt
		e.stone_out = true
		return true
	if e.get("stone_out", false):
		e.stone_out = false   # (let go of the stone: a man again, from nothing)
		e.unfit_t = 0.0
	var down: bool = f is Fighter and f.alive and f.state != "stand"
	# Only standing a while counts as being up again: one who keeps half rising and falling
	# back is still down.
	e.stand_t = 0.0 if down else float(e.get("stand_t", 0.0)) + dt
	# (Still landing blows from where he lies: FIGHTING_T.)
	var fighting: bool = down and time - float(f.get_meta("landed_at", -1.0e9)) < FIGHTING_T
	if down:
		# One crawling at his foe is still fighting, not down for good: the count does not run
		# while he crawls (a giant with a leg blown off would crawl and swing until the twelve
		# seconds were up and then be out: user), nor while he still lands blows from the sand.
		# And it stands still while a foe is at him: a man a boar keeps knocking down, up a second and down again, is in the fight, not lying out of it (the count
		# ran on over the second he stood between its charges: user).
		var harried: bool = last_hit_of.has(f) and time - float((last_hit_of[f] as Dictionary).get("at", -1.0e9)) < FIGHTING_T
		e.down_t = 0.0 if (f.crawling or fighting) else float(e.get("down_t", 0.0)) + (0.0 if harried else dt)
	elif float(e.stand_t) > 2.0:
		e.down_t = 0.0
	# Nothing left to hurt anyone with, he is out of it whether he crawls or not: a man with
	# no arm that can swing or hold and no legs to get up and kick on, a beast with no bite,
	# horn, claw, sting or fire and no legs to run a man down with (user: one of them could
	# not fight any more, nor could the other, and the bout went on).
	var spent := _spent(f, e)
	if (down and not f.can_stand() and (not (f.crawling or fighting) or spent)) or (spent and not down):
		e.unfit_t = float(e.get("unfit_t", 0.0)) + dt
	else:
		e.unfit_t = 0.0
	if float(e.get("down_t", 0.0)) >= DOWN_OUT:
		e.unfit_t = maxf(float(e.unfit_t), UNFIT_OUT)
	return float(e.unfit_t) >= UNFIT_OUT

## Can do no harm to anyone any more (_unfit): see there. (`e`: his entry, where a man's pots are.)
func _spent(f, e = null) -> bool:
	if not is_instance_valid(f) or not f.alive:
		return false
	if f is Beast:
		return f.disarmed() and f.leg_power() < 0.2 and not bool(f.sp.get("flies", false))
	if f is Fighter:
		if f.arm_func("L") < 0.08 and f.arm_func("R") < 0.08 and not f.can_stand():
			return true
		# Down for good with nothing in his hands: a fist and a foot land only from the feet (Combat), and so do a grab and a
		# throw, so one who lies or crawls bare-handed hurts no one, whatever his arms can still do (user: a Cyclops, wounded and
		# weaponless, crawled at a party too wounded to finish him, and the fight hung on him).
		return f.state != "stand" and not f.can_stand() and not _hurts_from_the_sand(f, e)
	return false

## Whether a man down on the sand can still hurt: a weapon in either hand (swung from where he lies), a pot readied or in his bag
## (thrown from there), a man held.
func _hurts_from_the_sand(f: Fighter, e) -> bool:
	if f.weapons.R != null or f.weapons.L != null or f.held_item != null or f.holding != null:
		return true
	var inv = e.get("inventory") if e is Dictionary else null
	return inv is Dictionary and not Throwables.hotbar_of(inv).is_empty()

## The bout called against them, the men it counted beaten stay down: one out cold who came
## round got up after the kill cam and fought on into a bout already lost (user, a cyclops).
## One who gave himself up stays as he is, on his knees (Social.before keeps him there): he is not thrown down limp.
func _hold_beaten(es: Array) -> void:
	for x in es:
		if not x.get("beaten", false) and is_instance_valid(x.f) and x.f.alive:
			x.beaten = true
			x.erase("bot")
			x.drive = (func(_e): return {}) if x.get("yielded", false) else (func(_e): return {"limp": true})

## Whether a man has given himself up and been on his knees long enough to be out of the fight (Social: YIELD_OUT seconds from his giving in, the time it takes him to go down and
## be seen and heard to beg): the rules that end a fight count him with the fallen (the owner: "and the fight is to end").
const YIELD_LED_OFF := 4.0   # s more before training's next man has him led off the sand
func yielded_out(e: Dictionary) -> bool:
	return bool(e.get("yielded", false)) and time - float(e.get("yield_at", time)) >= Social.YIELD_OUT

## Whether a man is no part of the fight for the rules that end it: one who harms nobody (a stall's keeper, a goat), but not one who has only just given himself up (not until he is on
## his knees and has begged: yielded_out).
func out_of_it(e: Dictionary) -> bool:
	return bool(e.get("harmless", false)) and (not e.get("yielded", false) or yielded_out(e))

func _check_circus(alive_h: Array, alive_e: Array) -> void:
	if alive_h.is_empty():
		_hold_beaten(humans())
		_end(false, "DEFEAT", "The Emperor turns his thumb down")
		return
	var r := rules.check() if rules else ""
	var won := r == "win" or (r == "" and rules != null and rules.default_rule() and alive_e.filter(func(e): return not out_of_it(e)).is_empty())
	if r == "lose":
		_end(false, "DEFEAT", "The Emperor turns his thumb down")
	elif won:
		_end(true, "VICTORY!", "The crowd roars your name")

## What the fight did to my arms, for the smith: the voxels knocked off each weapon in hand, or
## "lost" for one that went with the arm holding it.
func my_wear() -> Dictionary:
	return wear_of(me) if me else {}

## What a bout left of a man's gear: the chips in his weapons (R, L: indices, or "lost" with
## the arm) and the plates off his armour ("armor": Armory wear). A weapon that fell to the sand
## with the arm holding it is picked up after the bout with the chips it had (it was "lost": all
## but its grip gone, and an arm grown back by the Elixir had nothing to hold, user).
func wear_of(e: Dictionary) -> Dictionary:
	var wear := {}
	if e and e.get("f") != null and is_instance_valid(e.f) and e.f is Fighter:
		for side in ["R", "L"]:
			var w = e.f.weapons.get(side)
			# (A torch lent to the hand is not part of his arms: what it was put in the place of is.)
			if w and is_instance_valid(w) and w.design.get("torch", false):
				w = e.f.stowed.get(side)
			if not (w and is_instance_valid(w)) and e.f.arm[side].fore.severed:
				w = e.f.fell_with_arm.get(side)
			if w and is_instance_valid(w):
				var lost := []
				for i in w.alive.size():
					if w.alive[i] == 0:
						lost.append(i)
				wear[side] = lost
			elif e.f.arm[side].fore.severed:
				wear[side] = "lost"
		wear["armor"] = e.f.armor_wear()
	return wear

## The tournament's bracket (the host's word, made safe: Tourney.from_dict) and whom it is shown to; large on the HUD for `big_s` seconds.
func set_bracket(v, mine_key: String, big_s := 0.0) -> void:
	bracket = Tourney.from_dict(v)
	bracket_mine = mine_key
	bracket_big_t = big_s
	bracket_ver += 1

## He has no man of his own on the sand and looks on (a bout of a tournament he is not in): the camera goes with the fight, the HUD says so.
func watching() -> bool:
	return (me == null or _fallen_looks_on()) and not attract and mode != "yard" and mode != "training" and mode != "campaign" and not entities.is_empty()

var dead_t := 0.0   # how long his man has lain (the view leaves it for the fight after a moment, if the fallen do not stand up again)

## He has fallen in a fight where the fallen do not stand up again (the last one standing: the melee over rounds, the teams, Last Limb) and the others fight on: after a moment the view leaves his body
## for the fight, as a spectator's (user: every mode fits many players). Not where the fallen stand up again (a clock, the hill: the board tells a guest), nor with no one left to look at.
func _fallen_looks_on() -> bool:
	if me == null or not is_instance_valid(me.f) or me.f.alive or over or dead_t < 1.5 or not ["ffa", "teams", "lastLimb"].has(mode):
		return false
	if modes != null and modes.respawns():
		return false
	if modes == null and not board.is_empty():
		return false   # (a guest: the host sends a board only for a fight on a clock)
	for e in entities:
		if e != me and e.kind != "beast" and is_instance_valid(e.f) and e.f.alive:
			return true
	return false

## Where a match of several rounds stands (the host's word, made safe); {} for a fight of one.
func set_series(v) -> void:
	series = Series.clean(v)
	series_text = Series.from_dict(series).hud_line() if not series.is_empty() else ""

## The line under the arena's name on the HUD: the fight's own state, and where the match of several rounds stands.
## (A guest has no Modes of his own: he reads the line the host gives, `fstat`.)
func fight_status() -> String:
	if role == "guest" and fstat != "":
		return fstat
	var s := modes.status() if modes else Modes.title_of(mode)
	var note := load_note()
	if note != "":
		s += " · " + note
	return "%s · %s" % [s, series_text] if series_text != "" else s

## What the host's own cost does to the fight, said on the state line (to the host, and to every guest, for the line goes to them): foes kept outside the gate (`bring_in`: the sand is as full
## as the computer can keep up with) and the world slowed (the room over its budget, two steps a frame: `Net.overloaded`), with its speed. Both were silent (a line in the log), and a fight that
## slowed down looked like a fault (the user: "it appeared without warning").
func load_note() -> String:
	if role == "guest":
		return ""
	var parts := []
	if gate_held == 1:
		parts.append(Loc.t("a foe waits outside"))
	elif gate_held > 1:
		parts.append(Loc.t("%d foes wait outside") % gate_held)
	if Net.overload_on and Net.overloaded and Net.step_rate > 0.0:
		var speed := Net.step_rate / (float(Engine.physics_ticks_per_second) * maxf(0.01, Engine.time_scale))
		var on_sand := entities.filter(func(e): return is_instance_valid(e.f) and e.f.alive and not e.get("harmless", false)).size()
		parts.append(Loc.t("game at %d%% speed: %s on the sand") % [clampi(int(roundf(speed * 20.0)) * 5, 5, 100), Loc.t("1 man") if on_sand == 1 else Loc.t("%d men") % on_sand])
	return " · ".join(parts)

var _was_heavy := false

## Once a second, on the host: when the room turns heavy or light again (`Net.overloaded`), what it was made of at that moment goes into the performance record, so that a game that slowed down
## has its reason written beside it (the men alive and who they are, those on their way or held at the gate, the bits of flesh and the weapons lying about, the fallen).
func _note_load() -> void:
	if Net.overloaded == _was_heavy:
		return
	_was_heavy = Net.overloaded
	var mine := 0
	var foes := 0
	var fallen := 0
	for e in entities:
		if not is_instance_valid(e.f) or e.get("harmless", false):
			continue
		if not e.f.alive:
			fallen += 1
		elif e.kind == "local" or e.kind == "remote":
			mine += 1
		else:
			foes += 1
	var loose := 0
	if combat != null:
		loose = combat.loose_weapons.filter(func(w): return is_instance_valid(w)).size()
	FpsMeter.note("the room turned %s: %d players and %d foes alive, %d fallen lying, %d on their way in, %d held at the gate, %d bits of flesh, %d weapons loose, a step %.1f ms" % ["heavy" if _was_heavy else "light", mine, foes, fallen, coming, gate_held, Chunk.all.size(), loose, Net.step_ms])

## A line for the feed on the host's screen and on every guest's.
func feed_all(line: String) -> void:
	feed.emit(line)
	if role == "host":
		Net.send_all("feed", line)

## The host tells the guests the fight's state line when it changes (twice a second at most).
## The scoreboard of a fight on a clock, as the host has it now (and told to the guests when it changes).
func _send_board() -> void:
	if modes == null or role == "guest" or modes.dm.is_empty() or modes.time_s <= 0.0:
		return
	var rows: Array = modes.board()
	var sig := str(rows)
	if sig == _board_sent:
		return
	_board_sent = sig
	board = rows
	board_ver += 1
	if role == "host":
		Net.send_all("board", rows)

func _send_fstat() -> void:
	if role != "host" or modes == null or mode == "yard":
		return
	var s := fight_status()
	if s != _fstat_sent:
		_fstat_sent = s
		Net.send_all("fstat", s.left(120))

func _end(won: bool, text: String, sub: String, pay := 0, _linger := false) -> void:
	if attract:
		return   # (the fight behind the menus never ends: the fallen are replaced one at a time)
	over = true
	_settle_beaten(won)
	if Sfx.music and not headless and not attract:
		Sfx.music.set_state("victory" if won else "defeat")
		music_hot = false
	_banner(text, sub)
	var wear := my_wear()
	var result := {"won": won, "stage": stage, "bout": int(stage_info.get("bout", stage)), "coop": coop, "pay": pay, "checkpoint": stage_info.get("checkpoint"), "wear": wear, "kills": kills.duplicate(), "boss": stage_info.get("boss", false)}
	if (coop or mode == "campaign") and role != "guest":
		result["party"] = party_tallies()
	if mode == "campaign" and role != "guest":
		result["report"] = _bout_report(won)
	if coop and role != "guest":
		result["favourite"] = favourite_now if won else ""
	if modes and modes.last_winner != null and is_instance_valid(modes.last_winner):
		result["winner"] = String(modes.last_winner.display_name)   # (the one rudis fought for: PartyGlory)
	if modes:
		result["round_key"] = modes.round_key     # (who the round is for: the match of several rounds counts it, Series)
		result["round_name"] = modes.round_name
	if mode == "campaign" and role != "guest":
		# A fall sends everyone back to the checkpoint whole; a cleared stage, as they are (the
		# dead among them carried off the sand as they died: final_bodies).
		if won:
			for e in humans():
				if fell(e) and is_instance_valid(e.f):
					var line := Loc.t("%s is carried off the sand") % e.f.display_name
					feed.emit(line)
					if role == "host":
						Net.send_all("feed", line)
		var bodies := final_bodies() if won else {}
		result["body"] = bodies.get(me.id, Body.empty()) if me else Body.empty()
		result["fell"] = me != null and fell(me)
		if role == "host":
			for e in humans():
				if e.kind == "remote":
					Net.send_to(int(e.peer), "body", bodies.get(e.id, Body.empty()))
					# His armour as the bout left it: the plates off it stay off until he mends it.
					Net.send_to(int(e.peer), "armor_wear", wear_of(e).get("armor", {}))
	if me and is_instance_valid(me.f) and me.f.alive:
		mission_event("survive")
		if won and me.f.blood > 66.0:
			mission_event("clean")
	result["missions"] = mcount.duplicate()
	if mode == "campaign" and role != "guest" and not won:
		lost.emit(result)
	if mode == "circus":
		result["circus"] = true
		result["coins"] = rules.coins if rules else 0
		result["favor"] = spectacle.get_favor(me.f) if me and is_instance_valid(me.f) else 0.0
		result["time"] = time
	var show := false
	if killcam:
		# Let the last blow play out on tape (only as long as it still needs), then show the
		# best kill of the match; with nothing to show, straight on (a dead pause of near two
		# seconds after every round felt like the game had hung).
		var left := killcam.tape_left()
		if left > 0.0:
			await _wait(left + 0.05)
		show = killcam.has_clip()
	if role == "host":
		# Online one kill is shown, the fight's best of all, on every screen: the host names it.
		var msg := {"won": won, "text": text, "sub": sub, "pay": pay}
		if result.has("report"):
			msg["report"] = result.report
		if killcam:
			var ve = _entity_of(killcam.best.get("victim")) if show else null
			msg["kc_v"] = ve.id if ve != null else -1
		Net.send_all("end", msg)
	if show:
		await killcam.play(func(): pass)
	finished.emit(result)

# ---------- Events ----------

func _banner(text: String, sub: String) -> void:
	if hold:
		_held_calls.append(func(): _banner(text, sub))   # (the start's banner is for when the game begins, not for the veil)
		return
	banner.emit(text, sub)
	if role == "host":
		Net.send_all("banner", {"text": text, "sub": sub})

## Every frame, drawing only: faces blink and wince, chests breathe (Physique.live); a body slid
## or dragged over the sand leaves a furrow behind it.
func _alive_and_marked(dt: float) -> void:
	for e in entities:
		var f = e.f
		if f is Fighter and not (f is Beast) and is_instance_valid(f):
			Physique.live(f, dt)
	_sand_strikes()
	drag_t -= dt
	if drag_t > 0.0 or fx == null:
		return
	drag_t = 0.1
	if _drag_last.size() > 300:
		_drag_last.clear()
	if _slammed.size() > 100:
		_slammed.clear()
	for e in entities:
		var f = e.f
		if not (f is Fighter) or f is Beast or not is_instance_valid(f) or f.state == "stand":
			continue
		for prt in [f.torso, f.by_name.get("thighL"), f.by_name.get("thighR")]:
			if prt == null or not is_instance_valid(prt) or prt.severed:
				continue
			var at: Vector3 = prt.global_position
			if at.y > 0.32 * f.S:
				continue
			var v: Vector3 = prt.linear_velocity
			# Come down hard on the sand: the hollow a body leaves.
			if prt == f.torso and v.y < -2.0 and float(_slammed.get(prt, -9.0)) < time - 1.5:
				_slammed[prt] = time
				fx.footprint("body", at, f.yaw, f.S)
				# And the sand stays on him where he came down.
				prt.wound(prt.to_local(at + Vector3.DOWN * 0.12 * f.S), 0.2 * f.S, "dust")
				# And is thrown up round him, grains and a puff, more the harder he came down.
				var hard := clampf(-v.y, 2.0, 12.0)
				fx.burst("sandgrain", Vector3(at.x, 0.04, at.z), int((8.0 + hard * 3.0) * sqrt(float(f.S))), Vector3.UP, 0.6 + hard / 14.0)
				fx.burst("debris", Vector3(at.x, 0.05, at.z), int(3.0 + hard * 0.8), Vector3.UP, 0.5 + hard / 18.0, SAND_CHUNK)
				fx.burst("dust", Vector3(at.x, 0.06, at.z), int(2.0 + hard * 0.8), Vector3.UP, 0.5 + hard / 20.0, SAND_PUFF)
			v.y = 0.0
			if v.length() < 0.7:
				continue
			var last = _drag_last.get(prt)
			if last != null and (last as Vector3).distance_to(at) < 0.16 * f.S:
				continue
			_drag_last[prt] = at
			fx.footprint("drag", at, atan2(v.x, v.z), f.S, 0.22 * f.S + v.length() * 0.06)

## The sand's answer to a weapon that comes down on it (drawing only, host and guests alike, from where the weapons are and not from a message): a held weapon's tip that gets near the
## sand still falling, or that skims it fast, throws grains and a little dust up the way it came, more the harder it came, once in a STRIKE_GAP. Nothing answered a blade that found the
## sand and no man (the owner: the world should throw up what is struck, as in Teardown). Speed from the tip's own run between two physics frames, so that it is the same at any frame rate.
const STRIKE_ZONE := 0.1        # m (times the man's size): how near the sand the tip must get
const STRIKE_FALL := 3.5        # m/s it must be coming down at
const STRIKE_SKIM := 8.0        # m/s along the sand, low, to throw a little (a blade dragged or swept over it)
const STRIKE_GAP := 0.22        # s between two throws of one weapon
const SAND_PUFF := Color(0.82, 0.7, 0.5, 0.4)
const SAND_CHUNK := Color(0.9, 0.79, 0.57, 1.0)   # (a few bigger lumps among the grains)
## How hard a tip that went from `last` to `tip` in `frames` physics frames strikes the sand of a man of size `size`, in m/s (2 to 14), or 0 when it does not: it is within a hand's breadth of
## the sand, and falling on it or skimming it fast, between two frames that are not far apart.
static func sand_strike(last: Vector3, tip: Vector3, frames: int, size: float) -> float:
	if frames < 1 or frames > 6 or tip.y > STRIKE_ZONE * size:
		return 0.0
	var v := (tip - last) * (float(Engine.physics_ticks_per_second) / float(frames))
	var flat := Vector2(v.x, v.z).length()
	var down := -v.y
	if down < STRIKE_FALL and flat < STRIKE_SKIM:
		return 0.0
	return clampf(maxf(down, flat * 0.5), 2.0, 14.0)

func _sand_strikes() -> void:
	if fx == null or headless:
		return
	var pf := Engine.get_physics_frames()
	if _tip_prev.size() > 120:
		_tip_prev.clear()
	if _strike_t.size() > 120:
		_strike_t.clear()
	for e in entities:
		var f = e.f
		if not (f is Fighter) or not is_instance_valid(f):
			continue
		for side in ["R", "L"]:
			var w = f.weapons.get(side)
			if w == null or not is_instance_valid(w) or w.is_shield or w.holder != f or w.is_hazard:
				continue
			var tip: Vector3 = w.global_transform * Vector3(0, w.reach, 0)
			var last = _tip_prev.get(w)
			if last != null and int(last[1]) == pf:
				continue
			_tip_prev[w] = [tip, pf]
			if last == null:
				continue
			var hard := sand_strike(last[0] as Vector3, tip, pf - int(last[1]), float(f.S))
			if hard <= 0.0 or float(_strike_t.get(w, -9.0)) > time - STRIKE_GAP:
				continue
			_strike_t[w] = time
			var at := Vector3(tip.x, 0.03, tip.z)
			var run := Vector3(tip.x - (last[0] as Vector3).x, 0.0, tip.z - (last[0] as Vector3).z)
			var away := Vector3.UP
			if run.length() > 0.02:
				away = (run.normalized() * 0.6 + Vector3.UP).normalized()
			fx.burst("sandgrain", at, int((6.0 + hard * 3.2) * sqrt(float(f.S))), away, 0.6 + hard / 14.0)
			fx.burst("debris", at, int(2.0 + hard * 0.7), away, 0.5 + hard / 16.0, SAND_CHUNK)
			fx.burst("dust", at, int(2.0 + hard * 0.6), away, 0.5 + hard / 20.0, SAND_PUFF)

func _on_hit(h: Dictionary) -> void:
	if rules and role != "guest":
		rules.on_hit(h)
	# Blood on what drew it (drawing only): the blade or the club's head where it went in, the
	# fist that split the skin.
	if not headless and h.get("p") is Vector3 and h.get("res") is Dictionary and not dec.confetti:
		var rs: Dictionary = h.res
		var cut = rs.get("removed", [])
		if (cut is Array and not (cut as Array).is_empty()) or rs.get("artery", false):
			var wpn = h.get("weapon")
			if wpn is Weapon and is_instance_valid(wpn):
				wpn.bloody(h.p, clampf(0.35 + float(rs.get("dmg", 0.0)) / 30.0, 0.35, 0.85))
			elif h.get("punch", false) and h.get("att_part") is VoxelPart and is_instance_valid(h.att_part):
				var ap: VoxelPart = h.att_part
				ap.wound(ap.to_local(h.p), 0.05 * ap.part_scale, "blood")
	if h.get("char"):
		h["at"] = time
		last_hit_of[h.char] = h
		# (When a man last landed a blow on another: one down who still lands them is fighting, not out of it: _unfit.)
		var by = h.get("attacker")
		if by is Fighter and is_instance_valid(by) and by != h.char and float(h.get("J", 0.0)) >= 4.0:
			by.set_meta("landed_at", time)
	if tut:
		tut.on_hit(h)
	# A fist or a foot landing on the player jolts his view (camera_rig.jolt).
	if me and cam and h.get("char") == me.f and (h.get("punch", false) or h.get("kick", false)) and h.get("dir") is Vector3:
		cam.jolt(h.dir, float(h.get("J", 0.0)) / 25.0)
	# And a fist or a foot of his own that lands, a little: felt through his own arm or leg, back
	# along the blow (only one that lands solidly; a third of what a blow taken does at the most).
	if me and cam and h.get("attacker") == me.f and h.get("char") != me.f and (h.get("punch", false) or h.get("kick", false)) and h.get("dir") is Vector3 and float(h.get("J", 0.0)) > 8.0:
		cam.jolt(-(h.dir as Vector3), float(h.get("J", 0.0)) / 90.0)
	if me and h.get("attacker") == me.f and h.get("char") is Fighter and h.char.team != me.f.team:
		hit_by_me[h.char] = true
		if h.get("p") is Vector3:
			my_hit = {"p": h.p, "f": h.char, "t": time}
		if h.get("punch", false):
			mission_event("punch")
		if h.get("part") == h.char.head:
			mission_event("head")
		var res = h.get("res")
		if res is Dictionary and not res.get("severed", []).is_empty():
			mission_event("sever", res.severed.size())
	if role != "guest":
		spectacle.on_hit(h)
	# Blood where it struck (a party of colours under Confetti Blood), and on the sand below.
	var jn: float = h.get("J", 0.0)
	var snd := hit_sounds(h)
	if h.get("p") is Vector3:
		var dir: Vector3 = h.get("dir", Vector3.UP) if h.get("dir") is Vector3 else Vector3.UP
		var art: bool = h.res.get("artery", false)
		# (How big the wound is: the voxels the blow took out of him.)
		var opened := 0
		for rm in h.res.get("removed", []):
			if rm is Dictionary and rm.get("indices") != null:
				opened += (rm.indices as Array).size()
		# A blow that skidded off a plate throws sparks along the way it went, and no blood.
		var skid = null
		if h.res.get("glance_n") is Vector3:
			var gn: Vector3 = h.res.glance_n
			skid = (dir - gn * dir.dot(gn) + gn * 0.35).normalized()
			glance_fx(h.p, skid, jn)
		elif jn > 6.0:
			if h.res.get("stone", false):
				stone_hit_fx(h.p, dir, jn)   # (sparks and grit where stone is struck, no blood)
			else:
				var turned: bool = h.res.get("hide", false)
				if turned:
					hide_fx(h.p, dir, jn)   # (the Nemean Lion's hide turned the blade: it rang)
				if not turned or opened > 0:
					hit_fx(h.p, dir, jn, String(h.get("type", "blunt")), not h.res.get("severed", []).is_empty(), art, h.get("char"), opened)
				if h.res.get("plug", false):
					plug_fx(h.p, dir)   # (the nail from Talos' heel)
		if role == "host":
			var msg := {"k": "hit", "p": [snappedf(h.p.x, 0.01), snappedf(h.p.y, 0.01), snappedf(h.p.z, 0.01)], "d": [snappedf(dir.x, 0.01), snappedf(dir.y, 0.01), snappedf(dir.z, 0.01)], "J": snappedf(jn, 0.1), "t": h.get("type", "blunt"), "s": not h.res.get("severed", []).is_empty(), "a": art, "sn": snd, "o": opened}
			# (Who was struck: the blood thrown lands on the others round him on every screen.)
			var ev = entity_of(h.get("char")) if h.get("char") != null else null
			if ev:
				msg.v = ev.id
			# (A guest's own blow: his camera keeps the spot in view, as the host's does for the host's: `_guest_my_hit`.)
			var eb = entity_of(h.get("attacker")) if h.get("attacker") != null else null
			if eb and eb.kind == "remote":
				msg.b = eb.id
			if skid != null:
				msg.g = [snappedf(skid.x, 0.01), snappedf(skid.y, 0.01), snappedf(skid.z, 0.01)]
			for fk in hit_flags(h.res):
				msg[fk] = true
			Net.send_all("fx", msg, false)
	if role != "guest" and h.get("weapon") and String(h.weapon.design.get("imbue", "")) != "":
		_coating(h)
		if h.weapon.design.get("torch", false):
			throwables.torch_struck(h.get("attacker"), float(h.get("J", 0.0)))   # (a torch burns down with its blows)
	if role != "guest" and h.get("weapon") and is_instance_valid(h.weapon):
		_gems(h)
		_gold(h)
		_materials(h)
	_tally_hit(h)
	if h.res.get("severed", []).size() > 0:
		_tally(h.char, "limbs", (h.res.severed as Array).size())
		if h.attacker:
			_tally(h.attacker, "cut", (h.res.severed as Array).size())
	if h.killed and h.attacker:
		_credit_kill(h.char, h.attacker, h.get("weapon"))
		feed.emit(Loc.t("%s kills %s") % [h.attacker.display_name, h.char.display_name])
	elif h.get("rag", false):
		feed.emit(Loc.t("%s SLAMS %s INTO THE SAND!") % [h.attacker.display_name, h.char.display_name])
	elif h.res.get("severed", []).size() > 0:
		feed.emit(Loc.t("%s loses the %s!") % [h.char.display_name, Loc.lower(String(h.res.severed[0].label))])
	elif h.res.get("fractured") is VoxelPart and h.char is Fighter:
		var bp: VoxelPart = h.res.fractured
		# Broken out through the skin: the blood comes out with it.
		if bp.fracture >= 3 and fx and not headless and h.get("p") is Vector3:
			fx.burst("confetti" if dec.confetti else "blood", h.p, 70, (h.get("dir", Vector3.UP) as Vector3 if h.get("dir") is Vector3 else Vector3.UP) * -1.0 + Vector3(0, 0.6, 0), 1.4)
		feed.emit(Loc.t("%s's %s is BROKEN%s!") % [h.char.display_name, Loc.lower(String(bp.label)), Loc.t(", the bone out through the skin") if bp.fracture >= 3 else ""])
	elif String(h.res.get("broke", "")).begins_with("skull") and h.char is Fighter:
		feed.emit(Loc.t("%s's skull is cracked!" if h.char.skull_fracture == 1 else "%s's skull is broken!") % h.char.display_name)
	if h.get("p") is Vector3:
		for sn in snd:
			sfx(sn[0], h.p, sn[1])
	if role != "guest":
		_voices_on_hit(h)
	_music_tick()
	if role == "host" and h.get("chip", {}).get("indices", []).size() > 0:
		_send_weapon_vox(h.weapon, h.chip.indices)

## Who cries out at a blow: the one struck (a grunt of pain, a scream for a limb lost or a
## death blow, a beast's own call), and the one who dealt a heavy one (the effort).
## The music rises to the end of a fight: when the last foe or you are near the end, the boss
## loop (faster, the horn on top) takes over the fight's.
var music_hot := false
func _music_tick() -> void:
	if Sfx.music == null or headless or attract or over or mode == "yard" or mode == "training":
		return
	var foes := enemies().filter(func(e): return e.f.alive and not e.get("harmless", false))
	var hot := false
	if foes.size() == 1 and foes[0].f.vitality() < 0.35:
		hot = true
	if me and is_instance_valid(me.f) and me.f.alive and me.f.blood < 30.0:
		hot = true
	if hot and not music_hot:
		music_hot = true
		Sfx.music.set_state("boss")

func _voices_on_hit(h: Dictionary) -> void:
	var c = h.get("char")
	var J := float(h.get("J", 0.0))
	# A man cries out for a blow that hurts, not for every touch: a quiet grunt for a light one,
	# a short cry for a heavy one, and not again for a couple of seconds unless it is a limb or
	# his life. Quiet, and seldom: the fight is heard in the blows, not in the men.
	if c is Fighter and is_instance_valid(c) and J > 9.0:
		var severed: bool = not h.res.get("severed", []).is_empty()
		var grave: bool = severed or bool(h.get("killed", false))
		var since: float = time - float(c.get_meta("voice_t", -9.0))
		# (A beast's or a monster's cry, seldomer: Voices.HURT_GAP_BIG.)
		var big: bool = c is Beast or Voices.giant_voice(c) != ""
		var recent: bool = since < (Voices.HURT_GAP_BIG if big else (1.8 if J > 14.0 else 2.4))
		if (c.alive or h.get("killed", false)) and (not recent or grave):
			c.set_meta("voice_t", time)
			var gain := 0.7 if grave else clampf(0.2 + J / 80.0, 0.25, 0.5)
			say(c, Voices.hurt_call(c, J, grave), gain, "grave" if grave else ("hurt" if J > 14.0 else "grunt"))
	var a = h.get("attacker")
	if a is Fighter and is_instance_valid(a) and a.alive and a.kind != "beast" and J > 18.0 and time - float(a.get_meta("effort_t", -9.0)) > 2.5:
		a.set_meta("effort_t", time)
		say(a, "grunt", 0.3, "effort")

## A coated weapon's blow: a burning one sets alight what it strikes, venom poisons (only a cut
## or a stab lets it in), frost slows and saps the breath. Not more than twice a second on a man.
func _coating(h: Dictionary) -> void:
	var c = h.get("char")
	var part = h.get("part")
	# (A torch sets alight whatever it touches, a tap too: a coated blade only a blow.)
	var least := 0.5 if h.weapon.design.get("torch", false) else 4.0
	if not (c is Fighter) or not c.alive or not (part is VoxelPart) or part.severed or c == h.get("attacker") or float(h.get("J", 0.0)) < least:
		return
	if time - float(c.get_meta("coat_t", -9.0)) < 0.5:
		return
	c.set_meta("coat_t", time)
	var kind: String = h.weapon.design.imbue
	var p: Vector3 = h.p if h.get("p") is Vector3 else part.global_position
	var say := time - float(c.get_meta("coat_say", -9.0)) > 4.0
	match kind:
		"fire":
			add_spot(c, part, "fire", 3.0, h.get("attacker"), p)
			if fx:
				fx.flash(p, Color(1.0, 0.5, 0.15), 3.0, 3.0)
			if say:
				feed.emit(Loc.t("%s is set alight!") % c.display_name)
		"venom":
			if h.get("type", "blunt") == "blunt":
				return
			part.bleed += 0.6
			c.slow(3.5, 0.75)
			c.pain = minf(1.0, c.pain + 0.12)
			c.stamina = maxf(0.0, c.stamina - 6.0)
			if fx:
				fx.burst("venom", p, 14, h.get("dir", Vector3.UP), 1.5)
			if say:
				feed.emit(Loc.t("%s is poisoned!") % c.display_name)
		"frost":
			c.slow(3.0, 0.5)
			c.stamina = maxf(0.0, c.stamina - 10.0)
			if fx:
				fx.burst("frost", p, 22, Vector3.UP, 1.5)
			if say:
				feed.emit(Loc.t("%s is chilled to the bone!") % c.display_name)
	if say:
		c.set_meta("coat_say", time)

## Gems set in a weapon (forge voxels of ruby, sapphire, emerald): every blow that lands has a
## chance, more the more of the stone there is, of setting the part it struck alight (ruby),
## freezing the man or the beast stiff (sapphire), or poisoning the wound so that it festers and
## eats into the flesh (emerald).
const GEM_CHANCE := 0.1     # per voxel of the stone, to a cap
const GEM_CAP := 0.7
func _gems(h: Dictionary) -> void:
	var c = h.get("char")
	var part = h.get("part")
	if not (c is Fighter) or not c.alive or not (part is VoxelPart) or part.severed or c == h.get("attacker") or float(h.get("J", 0.0)) < 4.0:
		return
	var counts: Dictionary = h.weapon.gem_counts()
	if counts.is_empty():
		return
	var p: Vector3 = h.p if h.get("p") is Vector3 else part.global_position
	var say := time - float(c.get_meta("gem_say", -9.0)) > 4.0
	for gem in counts:
		var key := "gem_t_" + String(gem)
		if time - float(c.get_meta(key, -9.0)) < 0.6:
			continue
		if rng.randf() > minf(GEM_CAP, 1.0 - pow(1.0 - GEM_CHANCE, float(counts[gem]))):
			continue
		c.set_meta(key, time)
		# Each stone more makes it surer and fiercer: longer flames, a deeper frost, more venom.
		var k := minf(3.0, 1.0 + 0.2 * float(int(counts[gem]) - 1))
		match gem:
			"ruby":
				add_spot(c, part, "fire", 3.5 * k, h.get("attacker"), p)
				if fx:
					fx.flash(p, Color(1.0, 0.35, 0.1), 3.0, 3.0)
				if say:
					feed.emit(Loc.t("The ruby flares: %s's %s catches fire!") % [c.display_name, _part_word(part)])
			"sapphire":
				# Frozen stiff, and frostbitten: the flesh at the blow dies over the next seconds
				# (Fire.tick "frost": white, then black, then it falls away; no blood from it).
				part.frozen_until = VoxelPart.clock() + 2.5 * k
				add_spot(c, part, "frost", 4.0 * k, h.get("attacker"), p)
				c.slow(2.5 * k, maxf(0.15, 0.45 - 0.08 * k))
				c.stamina = maxf(0.0, c.stamina - 10.0 * k)
				c.stagger = minf(1.0, c.stagger + 0.25 * k)
				if fx:
					fx.burst("frost", p, 30, Vector3.UP, 1.8)
				if say:
					feed.emit(Loc.t("The sapphire bites cold: frostbite in %s's %s!") % [c.display_name, _part_word(part)])
			"emerald":
				part.bleed += 0.5 * k
				c.slow(4.0 * k, 0.7)
				c.pain = minf(1.0, c.pain + 0.15 * k)
				c.stamina = maxf(0.0, c.stamina - 8.0 * k)
				add_spot(c, part, "acid", 2.5 * k, h.get("attacker"), p)
				if fx:
					fx.burst("venom", p, 18, h.get("dir", Vector3.UP), 1.5)
				if say:
					feed.emit(Loc.t("The emerald's poison eats into %s's %s!") % [c.display_name, _part_word(part)])
		if say:
			c.set_meta("gem_say", time)
			say = false

## Gold in a weapon: the crowd loves every blow it lands, the more gold the more.
func _gold(h: Dictionary) -> void:
	var att = h.get("attacker")
	var c = h.get("char")
	if att == null or not (c is Fighter) or c == att or float(h.get("J", 0.0)) < 4.0:
		return
	var n := 0
	var w: Weapon = h.weapon
	for i in w.vox.size():
		if w.alive[i] and w.vox[i][3] == "gold":
			n += 1
	if n == 0 or time - float(att.get_meta("gold_t", -9.0)) < 1.5:
		return
	att.set_meta("gold_t", time)
	crowd_add(att, minf(8.0, 1.0 + n * 0.15), "a golden blow")

## The odd stuff of the forge does what the smith was told it does. Explosive powder goes off on
## a hard blow, once: a blast round the place it struck that hurts everyone close, the man who
## swung it as well, and the powder is gone from the weapon. A spring throws the man it hits
## away (boing). Glue holds the weapon where it struck for a moment, a thrown one longer. Ice
## chills, a feather makes him laugh and drop his guard, and each has its sound.
const BOOM_J := 8.0
const GLUE_T := 1.4
const GLUE_THROWN_T := 5.0
var glued: Array = []   # [{"j": joint, "t": until, "w": weapon}]
func _materials(h: Dictionary) -> void:
	var c = h.get("char")
	var w: Weapon = h.weapon
	if not (c is Fighter) or c == h.get("attacker") or not (h.get("p") is Vector3):
		return
	var J := float(h.get("J", 0.0))
	var p: Vector3 = h.p
	var mat := String(h.get("mat", ""))
	var dir: Vector3 = h.get("dir", Vector3.FORWARD) if h.get("dir") is Vector3 else Vector3.FORWARD
	var att = h.get("attacker")
	var sound := String(Data.material(mat).get("sound", ""))
	if sound != "" and sound != "boing":
		sfx(sound, p, minf(1.0, 0.4 + J / 30.0))
	if J >= BOOM_J:
		var powder := w.voxels_near(p, 4.0, "explosive")
		if not powder.is_empty():
			_boom(w, powder, p, att)
	if (mat == "spring" or not w.voxels_near(p, 2.5, "spring").is_empty()) and J >= 3.0 and c.alive:
		var out: Vector3 = Vector3(dir.x, 0.0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.05 else (c.torso.global_position - p).normalized()
		var k := minf(1.0, J / 25.0)
		c.torso.apply_central_impulse((out * 140.0 + Vector3.UP * 55.0) * k * maxf(1.0, c.torso.mass / 20.0))
		c.stagger = minf(1.0, c.stagger + 0.35 * k)
		w.apply_central_impulse(-out * w.mass * 3.0 * k)
		sfx("boing", p, 0.5 + 0.5 * k)
		_send_fx("boing", p)
		if time - float(c.get_meta("spring_say", -9.0)) > 4.0:
			c.set_meta("spring_say", time)
			feed.emit(Loc.t("BOING! %s goes flying!") % c.display_name)
	var part = h.get("part")
	if (mat == "glue" or not w.voxels_near(p, 2.0, "glue").is_empty()) and J >= 4.0 and part is VoxelPart and not part.severed and not w.freeze and time - float(w.get_meta("glue_t", -9.0)) > GLUE_T + 0.8:
		w.set_meta("glue_t", time)
		var j := PinJoint3D.new()
		add_child(j)
		j.global_position = p
		j.node_a = w.get_path()
		j.node_b = part.get_path()
		glued.append({"j": j, "t": time + (GLUE_T if w.holder else GLUE_THROWN_T)})
		if time - float(c.get_meta("glue_say", -9.0)) > 4.0:
			c.set_meta("glue_say", time)
			feed.emit(Loc.t("Stuck! The glue holds %s fast.") % c.display_name)
	if Data.material(mat).get("chill", false) and J >= 4.0 and c.alive:
		c.slow(1.5, 0.7)
		c.stamina = maxf(0.0, c.stamina - 5.0)
		if fx:
			fx.burst("frost", p, 12, Vector3.UP, 1.2)
	if Data.material(mat).get("tickle", false) and c.alive and c.kind != "beast":
		# He laughs: out of breath, off balance, the guard down a moment.
		c.stamina = maxf(0.0, c.stamina - 6.0)
		c.stagger = minf(1.0, c.stagger + 0.2)
		c.slow(1.0, 0.8)
		if time - float(c.get_meta("tickle_say", -9.0)) > 5.0:
			c.set_meta("tickle_say", time)
			feed.emit(Loc.t("%s giggles helplessly!") % c.display_name)

## Explosive powder going off: the voxels at `powder` are spent (what they held falls off), and a
## blast the bigger the more of it there was.
func _boom(w: Weapon, powder: Array, p: Vector3, owner_) -> void:
	var n := powder.size()
	var gone := w.spend(powder)
	if role == "host":
		_send_weapon_vox(w, gone)
		_send_fx("boom", p, n)
	_boom_fx(p, n)
	var r := minf(3.2, 1.3 + 0.12 * n)
	throwables.blast(p, r, minf(42.0, 14.0 + 2.2 * n), owner_)
	for e in entities:
		var c = e.f
		if not is_instance_valid(c) or not c.alive:
			continue
		var d: float = c.torso.global_position.distance_to(p)
		if d > r:
			continue
		var f := 1.0 - d / r
		c.concussion = minf(1.0, c.concussion + 0.4 * f)
		var out: Vector3 = c.torso.global_position - p
		out.y = 0.0
		out = (out.normalized() if out.length() > 0.01 else Vector3.FORWARD) + Vector3.UP * 0.4
		c.torso.apply_central_impulse(out * 120.0 * f * maxf(1.0, c.torso.mass / 20.0))
		if f > 0.5 and not c.mods.get("unstoppable", false):
			c.fall(1.2, true)
		if owner_ and owner_ != c:
			c.last_attacker = owner_
	feed.emit("BOOM!")

func _boom_fx(p: Vector3, n: int) -> void:
	sfx("boom", p, clampf(0.5 + n * 0.05, 0.5, 1.0))
	if fx:
		var k := clampf(0.4 + n * 0.06, 0.4, 1.0)
		fx.flash(p, Color(1.0, 0.8, 0.55), 12.0 * k, 8.0 * k)
		fx.burst("blastfire", p, int(60 * k), Vector3.UP)
		fx.burst("smoke", p + Vector3(0, 0.3, 0), int(40 * k), Vector3.UP, 1.4)
		fx.burst("sparks", p, int(90 * k), Vector3.UP, 2.0)
		fx.mark("scorch", Vector3(p.x, 0.0, p.z), 1.8 * k)

func _send_fx(k: String, p: Vector3, n := 0) -> void:
	if role == "host":
		Net.send_all("fx", {"k": k, "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "n": n}, false)

## Glue lets go when its time is up; a magnet pulls iron and steel to it: loose blades slide in,
## and one held close enough by a weaker hand is torn out of it (host).
const MAGNET_R := 1.8
var _magnet_t := 0.0
func _materials_tick(dt: float) -> void:
	for g in glued.duplicate():
		if time >= g.t or not is_instance_valid(g.j) or not is_instance_valid(g.j.get_node_or_null(g.j.node_a)) or not is_instance_valid(g.j.get_node_or_null(g.j.node_b)):
			if is_instance_valid(g.j):
				g.j.queue_free()
			glued.erase(g)
	_magnet_t -= dt
	if _magnet_t > 0.0:
		return
	_magnet_t = 0.1
	var all := []
	for e in entities:
		if is_instance_valid(e.f):
			for side in ["R", "L"]:
				var hw = e.f.weapons.get(side)
				if hw and is_instance_valid(hw):
					all.append(hw)
	for lw in combat.loose_weapons:
		if is_instance_valid(lw) and not all.has(lw):
			all.append(lw)
	for m in all:
		var nm: int = m.material_count(["magnet"])
		if nm == 0:
			continue
		var mp: Vector3 = m.material_centre("magnet")
		for o in all:
			if o == m or o.freeze:
				continue
			var iron: int = o.material_count(["iron", "steel"])
			if iron == 0:
				continue
			var to: Vector3 = mp - o.global_position
			var d := to.length()
			if d > MAGNET_R or d < 0.05:
				continue
			var pull := minf(60.0, nm * minf(iron, 40) * 0.05 / maxf(0.09, d * d))
			o.apply_central_impulse(to / d * pull * 0.1)
			m.apply_central_impulse(-to / d * pull * 0.03)
			var hf = o.holder
			if hf and hf != m.holder and d < 0.6 and pull > 25.0 and not o.is_shield and rng.randf() < 0.15:
				for side in ["R", "L"]:
					if hf.weapons.get(side) == o:
						hf.release(side)
						feed.emit(Loc.t("The magnet tears the %s out of %s's hand!") % [String(o.design.get("name", "weapon")).to_lower(), hf.display_name])

static func _part_word(part: VoxelPart) -> String:
	var n := String(part.part_name).to_lower()
	for w in ["head", "torso", "arm", "leg", "tail", "wing", "neck", "body"]:
		if n.contains(w):
			return "body" if w == "torso" else w
	return "flesh"

func _on_death(f: Fighter, cause: String) -> void:
	if role != "guest":
		spectacle.on_death(f)
		_note_fall(f)
		_credit_death.call_deferred(f)   # (a killing blow credits itself, with its weapon, in _on_hit this very step)
	var dead_e = _entity_of(f)
	if dead_e == null or not dead_e.get("taped", false):   # (one beaten, out of the fight, is on the tape already)
		_tape_kill(f, cause)
	# Whoever it turned to stone is flesh again (Stone: Medusa's and the Basilisk's gaze lasts as long as they do): on the host,
	# and by the message on every screen. (A man struck dead while stone is not let go: he is dead.)
	if role != "guest" and dead_e != null:
		release_stone_of(int(dead_e.id))
		if f is Beast:
			ashes.begin(dead_e)   # (the Phoenix: its ashes, and its rising from them)
	if me and f != me.f and f.last_attacker == me.f:
		mission_event("kill")
		var lw = last_hit_of.get(f, {}).get("weapon")
		if lw != null and is_instance_valid(lw) and lw.holder == null:
			mission_event("throwKill")
		if not headless and not attract:
			Achievements.unlock("first_blood")
			if f.kind == "beast":
				Achievements.unlock("beast_slayer")
			if lw != null and is_instance_valid(lw) and lw.holder == null and f.kind != "beast":
				Achievements.unlock("javelin")
			if f.get("head") != null and f.head.severed:
				Achievements.count("headsman")
	if me and (f.boss or f.S >= 1.8) and hit_by_me.has(f):
		mission_event("bigKill")
	if cause != "shattered" and (f.kind != "beast" or not Data.beasts.get(f.get("species") if f.get("species") else "", {}).get("bloodless", false)):
		fx.pool(f.torso.global_position, 1.4 * f.S, 8.0)
		arena.set_excitement(1.0)
		if role == "host":
			var tp := f.torso.global_position
			Net.send_all("fx", {"k": "pool", "p": [tp.x, tp.y, tp.z], "s": f.S})
	feed.emit(Loc.t("%s is dead" if cause != "decap" else "%s is beheaded") % f.display_name)
	if role != "guest" and cause != "decap" and time - float(f.get_meta("voice_t", -9.0)) > 0.2:
		f.set_meta("voice_t", time)
		say(f, Voices.death_call(f), 0.8 if f.kind != "beast" else 1.1, "death")

## A stare begins, falls, is held and turned, or goes out (Gaze, on the host): drawn here, the sound of it made, and every guest told (GazeFx).
func gaze_event(e: Dictionary, k: String, o: Vector3, d: Vector3, t: float) -> void:
	var spec: Dictionary = Gaze.SPECS.get(String(e.get("gaze", "")), {})
	if spec.is_empty():
		return
	if k == "wind":
		sfx("whoosh", o, 0.7)
		if is_instance_valid(e.f):
			if String(e.gaze) == "gust":
				if e.f.has_method("flare_wings"):
					e.f.flare_wings(t)
				say(e.f, "screech", 1.0, "gaze")
			else:
				say(e.f, "hiss", 1.0, "gaze")
	elif k == "fire" and String(e.gaze) == "gust":
		sfx("whoosh", o, 1.4)
		sfx("thump", o + d * 2.0, 0.6)
	if gaze_fx != null:
		gaze_fx.event(int(e.id), k, o, d, t, String(e.gaze), float(spec.range), float(spec.w0), float(spec.k))
	_gust_embers(e, k, o, d)
	if role == "host":
		Net.send_all("gaze", {"id": e.id, "k": k, "o": [snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01)], "d": [snappedf(d.x, 0.001), snappedf(d.y, 0.001), snappedf(d.z, 0.001)], "t": snappedf(t, 0.01)}, k != "aim")

## The Phoenix's wing-beat throws embers along the cone it blows over, and a gust of fire off the wings (host and guests, drawing only); the griffin's is the sand it lifts.
func _gust_embers(e: Dictionary, k: String, o: Vector3, d: Vector3) -> void:
	if headless or fx == null or k != "fire" or String(e.get("gaze", "")) != "gust" or not is_instance_valid(e.f):
		return
	if not (e.f is Beast) or not bool((e.f as Beast).sp.get("rebirth", false)):
		return
	var flat := Vector3(d.x, 0.0, d.z)
	if flat.length() < 0.05:
		return
	flat = flat.normalized()
	fx.burst("fire", o + Vector3(0, 0.3, 0) + flat * 0.8, 36, flat + Vector3(0, 0.2, 0), 2.2)   # (a gust of flame off the wings)
	for i in 4:
		fx.burst("emberstream", Vector3(o.x, 0.4, o.z) + flat * (1.8 + 2.2 * float(i)), 12, flat + Vector3(0, 0.25, 0), 1.6 + 0.3 * float(i))

## The glow that some of the foes of myth carry (drawing only, built on every screen alike): a warm light that goes with the Phoenix and embers streaming off its
## wings, a few more off the crest of Talos' helm. It goes out with the one who burns (what lies there after is no longer alight).
func _monster_aura(e: Dictionary) -> void:
	if headless or fx == null or not is_instance_valid(e.f):
		return
	var f: Fighter = e.f
	var nodes := []
	if f is Beast and bool((f as Beast).sp.get("rebirth", false)):
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.light_energy = 1.4
		light.omni_range = 7.0
		light.shadow_enabled = false
		f.torso.add_child(light)
		light.position = Vector3(0, f.torso.half_ext.y * 1.2, 0)
		nodes.append(light)
		for w in (f as Beast).wings:
			var ps: GPUParticles3D = fx.emitter("emberstream", w, 14, maxf(w.half_ext.x, w.half_ext.z) * 0.6)
			if ps != null:
				nodes.append(ps)
			var pf: GPUParticles3D = fx.emitter("fire", w, 16, maxf(w.half_ext.x, w.half_ext.z) * 0.5)   # (its wings burn: flame licking up off them)
			if pf != null:
				nodes.append(pf)
		for tn in ["tail", "tail2"]:
			var tp = (f as Beast).by_name.get(tn)
			if tp != null:
				var pt: GPUParticles3D = fx.emitter("emberstream" if tn == "tail2" else "fire", tp, 10, maxf(tp.half_ext.x, tp.half_ext.z) * 0.8)   # (and what it trails behind it)
				if pt != null:
					nodes.append(pt)
	elif String(f.mods.get("look", "")) == "talos" and f.head != null:
		var ps2: GPUParticles3D = fx.emitter("embers", f.head, 7, 0.14)
		if ps2 != null:
			nodes.append(ps2)
	if nodes.is_empty():
		return
	f.died.connect(func(_f, _cause) -> void:
		for n in nodes:
			if is_instance_valid(n):
				if n is GPUParticles3D:
					(n as GPUParticles3D).emitting = false
				else:
					(n as Node3D).visible = false)

## Stone struck: sparks and grit, no blood (drawing).
func stone_hit_fx(p: Vector3, dir: Vector3, J: float) -> void:
	if headless:
		return
	var away := (-dir + Vector3(0, 0.5, 0)).normalized()
	fx.burst("sparks", p, int(clampf(J * 0.8, 4.0, 40.0)), away, 0.8 + J / 60.0)
	fx.burst("dust", p, int(clampf(J / 6.0, 3.0, 12.0)), away, 0.7, Color(0.66, 0.64, 0.6, 0.35))
	# And the stone itself flies: chips of it, light and dark, little cubes of what was struck (the world throws up what it is made of).
	fx.burst("debris", p, int(clampf(J * 0.35, 3.0, 18.0)), away, 0.8 + J / 60.0, Color(0.62, 0.6, 0.56, 1.0))
	fx.burst("debris", p, int(clampf(J * 0.2, 2.0, 10.0)), away, 0.6 + J / 80.0, Color(0.4, 0.38, 0.36, 1.0))

## Parts of stone broke and crumbled (Stone.break_part): the sound of it, and (the host) every guest told, who crumbles his own copy.
func _on_stone_broke(f: Fighter, part_indices: Array, at: Vector3, dir: Vector3) -> void:
	var e = entity_of(f)
	if e == null:
		return
	if not headless:
		sfx("crunch", at, 1.0)
		sfx("thud", at, 0.8)
	if role == "host":
		Net.send_all("shatter", {"id": e.id, "parts": part_indices, "p": [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], "d": [snappedf(dir.x, 0.01), snappedf(dir.y, 0.01), snappedf(dir.z, 0.01)]})

## Every man the entity `src` turned to stone lets go (it died, or left the fight).
func release_stone_of(src: int) -> void:
	for e in entities:
		if is_instance_valid(e.f) and e.f.stone_n > 0 and e.f.alive:
			Stone.release_source(e.f, src)

## Stone began on a part, or a group of a man is flesh again: the dust and the grating where it is, and (the host) every screen told
## how he is now (the groups that are stone on him, each with what turned it).
func _on_stoned(f: Fighter, part: VoxelPart, on: bool) -> void:
	var e = entity_of(f)
	if e == null or not is_instance_valid(part):
		return
	var at: Vector3 = part.global_position
	if not headless:
		# (A little grit by the size of the part: a man all stone made a cloud of it, and the cloud hid him.)
		Stone.dust_at(part, clampi(part.fx.size() / 600, 4, 14) * (1 if on else 2))
		if not on and fx != null:
			fx.burst("goldmote", at, 10, Vector3.UP, 0.8)   # (flesh again: warm motes rise off him)
		if time - float(f.get_meta("stone_snd", -9.0)) > 0.4:
			f.set_meta("stone_snd", time)
			sfx("scrape" if on else "crunch", at, 0.9 if on else 0.7)
	if role == "host":
		Net.send_all("stone", {"id": e.id, "g": Stone.state_of(f), "p": [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]})

func _on_voxels_lost(f: Fighter, part_index: int, indices: Array, _voxels: Array) -> void:
	if role != "host":
		return
	var e = entity_of(f)
	if e:
		var msg := {"id": e.id, "part": part_index, "idx": indices}
		# (A crushing blow's: the plates over the hole it made fall on the guests' screens too, Fighter.shed_unsupported.)
		if f.crushing:
			msg.m = true
		# (What of a limb cut through stays on him: the guests draw it on his stump as the host does.)
		if part_index >= 0 and part_index < f.parts.size() and f.parts[part_index].get_meta("stump_end", false):
			msg.end = true
		Net.send_all("vox", msg)

## The host tells the guests where an open break's bone was struck and how hard (the cubes there
## knocked off on every screen, the end snapped off with them when the blow went through it).
func _on_bone_bits_lost(f: Fighter, part_index: int, at: Vector3, rad: float) -> void:
	if role != "host":
		return
	var e = entity_of(f)
	if e:
		Net.send_all("bone", {"id": e.id, "part": part_index, "p": [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], "r": snappedf(rad, 0.001)})

## The host tells the guests whose guts came out, which voxels and where: each draws the chain.
func _on_guts_spilled(f: Fighter, groups: Array, at: Vector3, out: Vector3) -> void:
	if role != "host":
		return
	var e = entity_of(f)
	if e:
		Net.send_all("guts", {"id": e.id, "g": groups, "p": [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], "o": [snappedf(out.x, 0.01), snappedf(out.y, 0.01), snappedf(out.z, 0.01)]})

func _send_weapon_vox(w: Weapon, idx: Array) -> void:
	for e in entities:
		for side in ["R", "L"]:
			if e.f.weapons.get(side) == w:
				Net.send_all("wvox", {"id": e.id, "side": side, "idx": idx})

## The point under the crosshair (game.js aimPoint): a ray from the camera through the middle
## of the screen, past the player's own body and weapons. Backed up against the wall the camera
## is outside it, so anything nearer than his own head is behind him: cast again from the head.
## The bow or crossbow in a fighter's hands, if any (the hand that shoots).
func _shooter_of(f) -> Weapon:
	if f == null or not is_instance_valid(f) or not f.alive:
		return null
	for side in ["R", "L"]:
		var w = f.weapons[side]
		if w and (str(w.design.get("shoots", "")) == "arrow" or str(w.design.get("shoots", "")) == "bolt"):
			return w
	return null

## A drawn bow is not a tripod (game.js): the view drifts while the string is back, a little on
## a fresh full draw, more the longer it is held, the more tired and hurt the archer is. A drift
## to fight with the mouse, not a jolt.
var bow_sway := {"y": 0.0, "p": 0.0, "a": 0.0}
func _bow_sway(f, w, dt: float) -> void:
	var want := 0.0
	if w and str(w.design.get("shoots", "")) == "arrow":
		var draw: float = w.get_meta("draw", 0.0)
		var hold: float = w.get_meta("hold_t", 0.0)
		if draw > 0.0:
			var tired: float = 1.0 - minf(1.0, f.stamina / 100.0)
			want = (0.007 + 0.012 * draw + 0.045 * minf(1.0, maxf(0.0, hold - 0.8) / 3.0) + 0.022 * tired) * (1.0 if f.state == "stand" else 2.0) * (1.0 + float(f.eye_hurt) + 0.6 * (1.0 - minf(1.0, f.arm_func("L"))))
	bow_sway.a += (want - bow_sway.a) * minf(1.0, dt * (2.5 if want > bow_sway.a else 6.0))
	var ny: float = bow_sway.a * (sin(time * 1.3) + 0.6 * sin(time * 3.1 + 1.0) + 0.25 * sin(time * 9.7))
	var np: float = bow_sway.a * 0.8 * (cos(time * 1.1) + 0.5 * sin(time * 2.7 + 2.0) + 0.25 * cos(time * 11.3))
	input.look_yaw += ny - bow_sway.y
	input.look_pitch += np - bow_sway.p
	bow_sway.y = ny
	bow_sway.p = np

## The grips of the Hand of Jupiter in force, for the drawing: [{c: the captor's Fighter, t: the held Fighter, left: seconds, charge: how far he has wound up a slam}] (a host's own, a
## guest's as the host told of them).
func mind_links() -> Array:
	var out := []
	if role == "guest":
		var now := Time.get_ticks_msec()
		for tid in guest_minds.keys():
			var g: Dictionary = guest_minds[tid]
			var te = entity_by_id(int(tid))
			var ce = entity_by_id(int(g.c))
			if now >= int(g.until_ms):
				guest_minds.erase(tid)
			elif te != null and ce != null and is_instance_valid(te.f) and is_instance_valid(ce.f):
				out.append({"c": ce.f, "t": te.f, "left": maxf(0.0, float(int(g.until_ms) - now) / 1000.0 - 0.3), "charge": 0.0})
		return out
	for mnd in social.minds:
		if not mnd.flung and not mnd.freed and is_instance_valid(mnd.t) and is_instance_valid(mnd.e.f):
			out.append({"c": mnd.e.f, "t": mnd.t, "left": float(mnd.left), "charge": clampf(float(mnd.e.get("input", {}).get("charging", 0.0)) / Social.MIND_SLAM_CHARGE, 0.0, 1.0)})
	return out

## The grip the local player holds, {t: the held Fighter, left: seconds}, or {}.
func local_mind() -> Dictionary:
	if me == null:
		return {}
	for l in mind_links():
		if l.c == me.f:
			return {"t": l.t, "left": l.left}
	return {}

## Seconds until the local player's glove is ready (0: it is).
func mind_wait_local() -> float:
	if me == null:
		return 0.0
	if role == "guest":
		return maxf(0.0, mind_ready_local - time)
	return social.mind_wait(me)

## A man hurled or slammed is followed through the air by a trail of gold, on this screen (the guests are told by the grip's "hurl" or "slam").
func mind_flight_fx(t) -> void:
	if jupiter_fx and is_instance_valid(t):
		jupiter_fx.track_flight(t)

## A man of the Hand of Jupiter come down where `at` with the blow `J`: the flash, the ring of shock, the sparks and the shake on this screen, and on the guests'.
func mind_land_fx(at: Vector3, J: float, slam: bool) -> void:
	if jupiter_fx:
		jupiter_fx.land(at, J, slam)
	if role == "host":
		Net.send_all("fx", {"k": "mland", "p": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "J": snappedf(J, 0.1), "s": slam}, false)

var aim_from := Vector3.ZERO   # where the crosshair's line of sight starts (the last aim_point)
func aim_point(f: Fighter) -> Vector3:
	var dir := -cam.global_basis.z
	var o := cam.global_position
	var mine := []
	for p in f.parts:
		mine.append(p.get_rid())
	for w in f.weapons.values():
		if w:
			for b in w.bodies():
				mine.append(b.get_rid())
	var space := f.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(o, o + dir * 80.0)
	q.exclude = mine
	var hit := space.intersect_ray(q)
	var head: Vector3 = f.head.global_position
	var to_head := maxf(0.0, (head - o).dot(dir))
	if not hit.is_empty() and (hit.position - o).dot(dir) < to_head + 0.1:
		var from := head + dir * 0.25
		q = PhysicsRayQueryParameters3D.create(from, from + dir * 80.0)
		q.exclude = mine
		hit = space.intersect_ray(q)
		o = from
	aim_from = o
	return hit.position if not hit.is_empty() else o + dir * 40.0

# ---------- The body between rounds (Body) ----------

## After a won round: what it left on every player. One who lost a limb or an eye goes to the
## physician before the next round (the local one in the menu, a guest on his own screen).
func _round_wounds() -> void:
	for e in humans():
		if not is_instance_valid(e.f) or not e.f.alive:
			continue
		var r := Body.merge(e.f.body, Body.snapshot(e.f))
		e.f.body = r.body
		for n in r.news:
			feed.emit("%s: %s" % [e.f.display_name, n])
		if r.doctor and not e.has("bot"):   # an autopilot has nobody to take it to the physician
			doctor_wait[e.id] = true
			doctor_t = 0.0
			if e.kind == "remote" and role == "host":
				Net.send_to(int(e.peer), "doctor", {"body": r.body, "news": r.news, "stage": stage})
			else:
				doctor.emit(e, r.body, r.news)

## Back from the physician with `body`: he goes into the next round rebuilt with it.
func doctor_done(id: int, body_: Dictionary) -> void:
	var e = entity_by_id(id)
	doctor_wait.erase(id)
	if e == null or not is_instance_valid(e.f):
		return
	rebuild(e, Body.sanitize(body_))

## A guest's body as it is now (the physician saw to him in the yard, and he told the host), and
## his armour (the smith): his fighter here is built again with them, where what shows or works on
## him changed.
func peer_body(peer: int, body_, lo := {}) -> void:
	if role != "host" or mode != "yard":
		return
	var nb := Body.sanitize(body_)
	for e in humans():
		if e.kind == "remote" and int(e.peer) == peer and is_instance_valid(e.f):
			var was := Body.sanitize(e.f.body)
			var again: bool = nb.missing != was.missing or nb.prosthetics != was.prosthetics or nb.eyes != was.eyes or nb.fractures != was.fractures or nb.stone != was.stone or nb.pro_up != was.pro_up or nb.scars != was.scars or nb.fresh != was.fresh
			# His armour bought, taken off or mended at the smith (`lo`, his loadout as he sent it):
			# on him as it is now, on every screen (user: mending the armour, in a room too).
			var sl: Dictionary = e.spec.get("loadout", {}) if e.spec.get("loadout") is Dictionary else {}
			if not lo.is_empty() and (sl.get("armor", []) != lo.get("armor", []) or Armory.mended(e.f.armor_wear(), lo.get("armor_wear", {}))):
				var nl := sl.duplicate()
				for k in ["main", "off"]:
					if lo.has(k):
						nl[k] = lo[k]   # (and in his hands what he holds on his own screen)
				nl["armor"] = lo.get("armor", [])
				nl["armor_defs"] = lo.get("armor_defs", {})
				nl["armor_wear"] = lo.get("armor_wear", {})
				e.spec["loadout"] = nl
				again = true
			if again:
				rebuild(e, nb, true)
			return

const YARD_RESPAWN := 3.0

## A fallen player up again where he first came in (the host's word; the guests are sent the
## despawn and the spawn): the body he came into the yard with, full of blood, his kit.
func respawn_player(e: Dictionary) -> Dictionary:
	var spec: Dictionary = e.spec.duplicate(true)
	spec.id = e.id
	var struck := _struck_by(e.f)
	_remove_entity(e)
	if role == "host":
		Net.send_all("despawn", {"id": e.id})
	var ne = spawn_fighter(spec)
	for k in ["inventory", "peer", "gadgets", "respawned_at"]:
		if e.has(k):
			ne[k] = e[k]
	_struck_again_by(struck, ne.f)
	if me == e:
		me = ne
	feed.emit(Loc.t("%s is back on his feet") % ne.f.display_name)
	return ne

const RESPAWN_COOLDOWN := 10.0   # R in the yard: back on his feet by the gate, at most every ten seconds
const STALL_TTL := 3.0           # a guest's word that he is at a stall stands this long unless he says it again

## The seconds until R can put him back on his feet again (0: now).
func respawn_wait(e: Dictionary) -> float:
	return maxf(0.0, float(e.get("respawned_at", -1000.0)) + RESPAWN_COOLDOWN - time)

## R in the yard (the host's own man's word, or a guest's by message): up again by the gate, whole, with the body he came
## into the yard with and every piece of his kit (respawn_player), at once if he is down, every RESPAWN_COOLDOWN seconds.
## Not at a stall (its menu is open: R is not his then). True when it was done.
func respawn_request(e) -> bool:
	if e == null or role == "guest" or mode != "yard" or not is_instance_valid(e.get("f")):
		return false
	if float(e.get("stall_until", -1.0)) > time or respawn_wait(e) > 0.0:
		return false
	if staging():
		e["respawned_at"] = time
		_respawn_apart(e)
		return true
	var ne = respawn_player(e)
	ne["respawned_at"] = time
	return true

func respawn_peer(peer: int) -> bool:
	for e in humans():
		if e.kind == "remote" and int(e.peer) == peer:
			return respawn_request(e)
	return false

## The yard's stalls: a man at one (its menu is open) cannot be hurt. The host's own man is told by the menu (Menu._stall_tick);
## a guest says so every second (the "stall" message) and it lapses STALL_TTL after the last word, so that a game that stops
## or is lost does not leave him untouchable.
func set_stall(e, on: bool, ttl := -1.0) -> void:
	if e == null or role == "guest":
		return
	if on:
		e["stall_until"] = INF if ttl < 0.0 else time + ttl
	else:
		e.erase("stall_until")
	_apply_stall(e)

func _apply_stall(e: Dictionary) -> void:
	var f = e.get("f")
	if not (f is Fighter) or not is_instance_valid(f):
		return
	var on: bool = mode == "yard" and float(e.get("stall_until", -1.0)) > time
	if f.untouchable != on:
		f.untouchable = on
		e.erase("st_tick")   # (his status goes to the guests with the next snapshot, who see him as he is)

func stall_peer(peer: int, on: bool) -> void:
	for e in humans():
		if e.kind == "remote" and int(e.peer) == peer:
			set_stall(e, on, STALL_TTL)

## The same man spawned again with another body (a prosthetic fitted between rounds): where he
## stood, with the blood he had (the physician stopped the bleeding).
func rebuild(e: Dictionary, body_: Dictionary, stage := false) -> void:
	if stage and staging() and is_instance_valid(e.get("f")) and e.f.alive and e.f.torso != null:
		_rebuild_apart(e, body_)
		return
	var old: Fighter = e.f
	var spec: Dictionary = e.spec.duplicate(true)
	spec.body = body_
	spec.id = e.id
	spec.pos = Vector3(old.torso.global_position.x, 0, old.torso.global_position.z)
	spec.yaw = old.yaw
	var blood := maxf(old.blood, 55.0)
	_remove_entity(e)
	if role == "host":
		Net.send_all("despawn", {"id": e.id})
	var ne = spawn_fighter(spec)
	ne.f.blood = blood
	for k in ["inventory", "peer", "bot", "gadgets"]:
		if e.has(k):
			ne[k] = e[k]
	if me == e:
		me = ne

## `rebuild` while the game goes on (a friend's armour bought or mended at the smith, a limb given back at the physician's, in the yard): the
## new man is built apart over the frames that follow, the old one stays as he is meanwhile, and in the one frame they change places. Built in
## one frame he was a stop of the host's game, and so of every guest's, of a tenth of a second to a third (tests/buildcost). Not when there is
## no screen to stop (the tests, the benchmark fights: as before, so that a fight plays out the same to the bit).
func _rebuild_apart(e: Dictionary, body_: Dictionary) -> void:
	if e.get("swapping", false):
		e["swap_again"] = body_   # (one is on its way: this is done when it is in, with what the first left)
		return
	e["swapping"] = true
	var old: Fighter = e.f
	var spec: Dictionary = e.spec.duplicate(true)
	spec.body = body_
	spec.id = e.id
	var at: Vector3 = old.torso.global_position
	spec.pos = Vector3(at.x, 0, at.z)
	spec.yaw = old.yaw
	var f = await _build_apart(spec)
	if f == null or not entities.has(e) or e.f != old or not is_instance_valid(old):
		if f != null:
			f.queue_free()   # (he went meanwhile, or the match did)
		e.erase("swapping")
		return
	# He may have walked on while the new man was built (not in the world yet: moved to where the old one stands).
	var now: Vector3 = old.torso.global_position
	var shift := Vector3(now.x - at.x, 0, now.z - at.z)
	if shift != Vector3.ZERO:
		for p in f.parts:
			p.global_position += shift
	spec.pos = Vector3(now.x, 0, now.z)
	spec.yaw = old.yaw
	var blood := maxf(old.blood, 55.0)
	var again = e.get("swap_again")
	var wish: Dictionary = e.spec.get("loadout", {}) if e.spec.get("loadout") is Dictionary else {}
	_remove_entity(e)
	if role == "host":
		Net.send_all("despawn", {"id": e.id})
	var ne = _bring_in(f, spec)
	ne.f.blood = blood
	for k in ["inventory", "peer", "bot", "gadgets"]:
		if e.has(k):
			ne[k] = e[k]
	if me == e:
		me = ne
	if again != null:
		ne.spec["loadout"] = wish
		_rebuild_apart(ne, again)

## The yard's respawn (R, or three seconds after a fall) the same way: the fallen man lies where he is until the new one, built apart, takes
## his place. (`respawned_at` is stamped on the fallen: it goes to the new man with the rest.)
func _respawn_apart(e: Dictionary):
	if e.get("swapping", false):
		return null
	e["swapping"] = true
	var spec: Dictionary = e.spec.duplicate(true)
	spec.id = e.id
	var f = await _build_apart(spec)
	if f == null or not entities.has(e):
		if f != null:
			f.queue_free()
		e.erase("swapping")
		return null
	var struck := _struck_by(e.f)
	_remove_entity(e)
	if role == "host":
		Net.send_all("despawn", {"id": e.id})
	var ne = _bring_in(f, spec)
	for k in ["inventory", "peer", "gadgets", "respawned_at"]:
		if e.has(k):
			ne[k] = e[k]
	_struck_again_by(struck, ne.f)
	if me == e:
		me = ne
	feed.emit(Loc.t("%s is back on his feet") % ne.f.display_name)
	return ne

## A body carried off the sand (the host's word: every guest is told, and drops the one he has): the fallen foes of the endless arena
## (Endless._sweep). What it held stays lying, if it let go.
func remove_corpse(e: Dictionary) -> void:
	_remove_entity(e)
	if role == "host":
		Net.send_all("despawn", {"id": e.id})

## Every fallen foe carried off the sand, of whatever wave (each as `remove_corpse` does it: a guest is told and drops the one he has): what every round of the monster hunt and of the endless arena begins with
## (user, #431: "in every round of Monster Hunt and Endless clear away all the corpses of the opponents, but not the players'"). A player's own body, a friend's too, stays where it fell. The number carried off.
func clear_foe_corpses() -> int:
	var n := 0
	for e in enemies():
		if e.kind == "local" or e.kind == "remote" or not is_instance_valid(e.f) or e.f.alive:
			continue
		remove_corpse(e)
		n += 1
	return n

## The men whose last blow came from `f`.
func _struck_by(f) -> Array:
	var out := []
	for o in entities:
		if is_instance_valid(o.f) and o.f != f and o.f.get("last_attacker") == f:
			out.append(o.f)
	return out

## The men `old` struck last were struck by the man he stood up again as (a bleeding man's fall is his who bled him, whatever body he is in now).
func _struck_again_by(struck: Array, nf) -> void:
	for c in struck:
		if is_instance_valid(c):
			c.last_attacker = nf

func _remove_entity(e: Dictionary) -> void:
	entities.erase(e)
	for c in _struck_by(e.f):
		c.last_attacker = null   # (a freed man is nobody's last blow)
	if tags.has(e.f):
		if is_instance_valid(tags[e.f]):
			tags[e.f].queue_free()
		tags.erase(e.f)
	if is_instance_valid(e.f):
		combat.fighters.erase(e.f)
		for w in e.f.weapons.values():
			if w and is_instance_valid(w):
				w.queue_free()
		e.f.queue_free()

## A guest drops the fighter the host is about to send again.
func guest_despawn(id: int) -> void:
	if guest_pending.has(id):
		# (Not built yet, or being built just now: he is dropped before his turn, or the moment he is in.)
		(guest_pending[id] as Dictionary)["_cancelled"] = true
		guest_pending.erase(id)
		return
	var e = entity_by_id(id)
	if e:
		_remove_entity(e)
		if me == e:
			me = null

## A player dead in a campaign bout his party goes on to win is carried off the sand: he walks
## into the yard alive, with the wounds he died of (the limb he lost still lost, the bones broken,
## the flesh torn), for the physician to see to, not whole as he came into the campaign (a death
## cost him nothing: it healed him). The wounds are read a step after the blow that killed him:
## all that blow took off him is on them then, and nothing done to his body afterwards is (a
## corpse is still cut by a blade swung over it). The body it makes is one he can live in (Body
## keeps a head and a trunk above what kills, and an old wound tears nothing open).
func _note_fall(f: Fighter) -> void:
	if mode != "campaign":
		return
	var e = entity_of(f)
	if e != null and (e.kind == "local" or e.kind == "remote") and not e.has("fell_tick"):
		e.fell_tick = tick

func _read_fallen() -> void:
	for e in humans():
		if e.has("fell_tick") and not e.has("fell_body") and tick > int(e.fell_tick) and is_instance_valid(e.f):
			e.fell_body = Body.merge(e.f.body, Body.snapshot(e.f)).body

## Whether this player fell in the bout (dead on the sand, whoever won it).
func fell(e: Dictionary) -> bool:
	return e.has("fell_tick")

## Every player's body at the end of the stage: {entity id: body}, read off what is left of them;
## a dead man's as it was when he died (_note_fall; read now if he died this very step).
func final_bodies() -> Dictionary:
	var out := {}
	for e in humans():
		if is_instance_valid(e.f):
			out[e.id] = e.fell_body if e.has("fell_body") else Body.merge(e.f.body, Body.snapshot(e.f)).body
	return out

func entity_of(f) -> Variant:
	for e in entities:
		if e.f == f:
			return e
	return null

func entity_by_id(id: int) -> Variant:
	for e in entities:
		if e.id == id:
			return e
	return null

## Fire (or venom) breathed in a cone in front of the beast: a stream out of the jaws, burning
## patches on the sand, and everyone standing in it hit and set alight (or eaten by the venom).
func _breath(b: Beast, kind_: String, rng_: float) -> void:
	var mouth: Vector3 = b.mouth_point()
	var fwd := PD.quat_of(b.torso) * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var aim := (fwd + Vector3(0, -0.12, 0)).normalized()
	if b.flying and is_instance_valid(b.target):
		aim = (Vector3(b.target.global_position.x, 0.3, b.target.global_position.z) - mouth).normalized()
	# Where it is meant to land: on the prey if it is in reach, else ahead on the sand.
	var mark := mouth + aim * rng_ * 0.8
	var prey = null
	if is_instance_valid(b.target) and b.target.get("torso") and (b.target.torso.global_position - mouth).length() < rng_ * 1.4:
		mark = b.target.torso.global_position
		prey = b.target
	aim = (b.mouth_dir() as Vector3)
	breath_at(b, kind_, aim, rng_, 0.9)
	stream(b, kind_, mark, rng_, 0.9, prey)
	if role == "host":
		var e0 = entity_of(b)
		if e0:
			Net.send_all("breath", {"id": e0.id, "kind": kind_, "d": [aim.x, aim.y, aim.z], "r": rng_, "m": [snappedf(mark.x, 0.01), snappedf(mark.y, 0.01), snappedf(mark.z, 0.01)]})
	sfx("whoosh", mouth, 1.5)
	feed.emit(("%s spits venom!" if kind_ == "venom" else "%s breathes FIRE!") % b.display_name)

## The breath itself: burning fuel (or venom) poured out of the mouth as globs for `secs`, each
## on its own flight (the way the head points, gravity, the air), so it is only where it lands
## that burns: the man it splashes, the shield he puts in the way, the wall behind him, a
## burning streak along the sand. On every screen; only the host's globs do harm.
var streams: Array = []
static func stream_speed(rng_: float) -> float:
	return clampf(rng_ * 1.7, 6.0, 16.0)

## Whether the jaws point within 15 degrees of `mark` in their turn, and near enough in their
## tilt (the head is still tipping onto it) for the fire to go where it is meant to.
static func mouth_faces(b: Beast, mark: Vector3) -> bool:
	var md := b.mouth_dir()
	var to := mark - b.mouth_point()
	var a := Vector2(md.x, md.z)
	var c := Vector2(to.x, to.z)
	if a.length() < 0.2 or c.length() < 0.3:
		return true
	return absf(a.angle_to(c)) < deg_to_rad(15.0) and absf(b.breath_err) < 0.35

func stream(b: Beast, kind_: String, mark: Vector3, rng_: float, secs: float, prey = null) -> void:
	streams.append({"b": b, "kind": "acid" if kind_ == "venom" else "fire", "mark": mark, "prey": prey, "speed": stream_speed(rng_), "t": secs, "acc": 0.0})

func _update_streams(dt: float) -> void:
	for st in streams.duplicate():
		var b = st.b
		# It turns to the mark first and pours once its jaws face it (at most a moment's wait).
		var facing: bool = is_instance_valid(b) and mouth_faces(b, st.mark)
		st.wait = float(st.get("wait", 0.0)) + (0.0 if facing else dt)
		if facing or st.wait > 1.2:
			st.t -= dt
		if st.t <= 0.0 or not is_instance_valid(b) or not b.alive or b.breath_part().severed:
			streams.erase(st)
			if is_instance_valid(b):
				b.breath_mark = null
			continue
		b.breath_mark = st.mark
		b.breath_t = maxf(b.breath_t, 0.15)   # the jaws stay wide as long as it pours
		var head: VoxelPart = b.breath_part()
		# It hoses the prey: the mark follows him (a beat behind, so a quick man can get out
		# from under it), and the head is tipped to aim the jaws at it (Beast).
		var prey = st.prey
		if prey != null and is_instance_valid(prey) and prey.alive:
			st.mark = (st.mark as Vector3).move_toward(prey.torso.global_position, dt * 3.5)
		if not facing and st.wait <= 1.2:
			continue
		# Out of the jaws, straight the way the mouth points: it is the head that aims the fire.
		var mouth: Vector3 = b.mouth_point()
		var dir: Vector3 = b.mouth_dir()
		st.acc += dt * 55.0
		while st.acc >= 1.0:
			st.acc -= 1.0
			var a := randf() * TAU
			var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
			var up := side.cross(dir)
			var off := (side * cos(a) + up * sin(a)) * randf() * 0.12
			throwables.spit(st.kind, mouth, (dir + off).normalized() * st.speed * randf_range(0.85, 1.1) + head.linear_velocity * 0.25, b, role == "guest")

## The stream itself, drawn on every screen: flames (or venom) poured out of the mouth along
## `dir` for `secs`, following the head as it moves.
func breath_at(b: Beast, kind_: String, dir: Vector3, rng_: float, secs: float) -> void:
	if headless or fx == null or fx.headless:
		return
	var fire := kind_ != "venom"
	var life := 0.55
	var pm: ParticleProcessMaterial = Fx._process_mat("blastfire" if fire else "acid").duplicate()
	pm.direction = dir
	pm.spread = 9.0
	pm.initial_velocity_min = rng_ / life * 0.75
	pm.initial_velocity_max = rng_ / life * 1.05
	pm.gravity = Vector3(0, 2.0 if fire else -6.0, 0)
	pm.damping_min = 0.0
	pm.damping_max = rng_ * 0.4
	pm.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.08 * b.S
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(0.6, 1.0))
	grow.add_point(Vector2(1, 0.7))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	pm.scale_min = 0.6 + rng_ * 0.08
	pm.scale_max = 1.0 + rng_ * 0.14
	var ps := GPUParticles3D.new()
	ps.amount = 260 if fx.quality != "low" else 90
	ps.lifetime = life
	ps.local_coords = false
	ps.process_material = pm
	ps.draw_pass_1 = Fx._draw_mesh("blastfire" if fire else "acid")
	ps.visibility_aabb = AABB(Vector3.ONE * -rng_ * 1.2, Vector3.ONE * rng_ * 2.4)
	fx.add_child(ps)
	ps.global_position = b.mouth_point()
	ps.emitting = true
	var light: OmniLight3D = null
	if fire:
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.55, 0.2)
		light.light_energy = 6.0
		light.omni_range = rng_ * 0.9
		fx.add_child(light)
	breaths.append({"b": b, "ps": ps, "pm": pm, "light": light, "dir": dir, "dir0": dir, "t": secs, "range": rng_, "fire": fire})

func _update_breaths(dt: float) -> void:
	for br in breaths.duplicate():
		br.t -= dt
		var b = br.b
		var ok: bool = is_instance_valid(b) and not b.breath_part().severed
		if ok and br.t > 0.0:
			# Lit with the stream: none while it is still turning to the mark.
			var pouring := true
			for st in streams:
				if st.b == b and not mouth_faces(b, st.mark) and float(st.get("wait", 0.0)) <= 1.2:
					pouring = false
			br.ps.emitting = pouring
			if not pouring:
				br.t += dt
			var mouth: Vector3 = b.mouth_point()
			br.ps.global_position = mouth
			# The flames leave the way the mouth points now; those already out fly on.
			br.dir = b.mouth_dir()
			br.pm.direction = br.dir
			if br.light:
				br.light.global_position = mouth + br.dir * br.range * 0.4
				br.light.light_energy = 4.0 + randf() * 4.0
			if br.fire and randf() < 0.3:
				fx.burst("smoke", mouth + br.dir * br.range * randf_range(0.4, 1.0), 2, Vector3.UP)
			continue
		br.ps.emitting = false
		if br.light:
			br.light.queue_free()
		get_tree().create_timer(br.ps.lifetime + 0.3, false).timeout.connect(br.ps.queue_free)
		breaths.erase(br)

## A sting or a venomous bite: the poison eats into the flesh where it went in, the wound
## bleeds, and the limbs grow heavy for a while.
func _venom(b, c, part: VoxelPart, at: Vector3) -> void:
	if c == null or not c.alive or part == null or part.severed:
		return
	add_spot(c, part, "acid", 6.0, b, at)
	part.bleed += 1.5
	c.slow(5.0, 0.55)
	c.pain = minf(1.0, c.pain + 0.25)
	if not c.has_meta("venom_feed") or time - float(c.get_meta("venom_feed")) > 4.0:
		c.set_meta("venom_feed", time)
		feed.emit(Loc.t("%s is poisoned by the %s!") % [c.display_name, Loc.lower(String(b.display_name))])

## The manticore's volley (Beast._volley): five spikes off its tail at the man, spread a little,
## each a poisoned dart that sticks where it lands, bleeds and slows (a poisoned arrow's).
func _volley(b: Beast, from: Vector3, at: Vector3) -> void:
	sfx("twang", from, 1.0)
	sfx("whoosh", from, 0.8)
	for i in 5:
		var aim: Vector3 = at + Vector3(0, 0.3, 0) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.25), rng.randf_range(-0.3, 0.3)) * b.S
		var dir := (aim - from).normalized()
		var it: Dictionary = items.spawn("pot_arrow_poison", from + dir * 0.35 * b.S, Items.flat_shot(aim - from, 24.0), b)
		it.power = 0.55

## An elephant brings a forefoot down (character.js beastStomp): everyone near is knocked off
## his feet, and the part of him the foot lands on is crushed flat, a crater of voxels the
## size of the foot.
func _stomp(b: Beast) -> void:
	var fwd := PD.quat_of(b.torso) * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized()
	var front: Vector3 = b.torso.global_position + fwd * (b.torso.half_ext.z * 1.2)
	front.y = 0.1
	_stomp_fx(front, b.S)
	_send_fx("stomp", front, int(b.S * 10.0))
	var shake := 2.4 * maxf(1.0, b.S * 0.6)
	for e in entities:
		if e.team == ENEMY_TEAM or not e.f.alive or e.f == b or e.f is Beast:
			continue
		var c = e.f
		var tp: Vector3 = c.torso.global_position
		var dd := Vector2(tp.x - front.x, tp.z - front.z).length()
		if dd > shake:
			continue
		# The part the foot comes down on takes it, as hard as the foot lands (the physics'
		# contact impulse); no touch, no stomp. Those close by only feel the ground jump: they
		# reel and stagger back from it.
		var part: VoxelPart = combat.touch_part(b, c, 0.3)
		if part == null or part.severed:
			var k := 1.0 - dd / shake
			c.stagger = minf(1.0, c.stagger + 0.45 * k)
			var away := Vector3(tp.x - front.x, 0.0, tp.z - front.z).normalized()
			c.torso.apply_central_impulse((away * 20.0 + Vector3.UP * 8.0) * k * c.MS)
			continue
		var J := clampf(combat.touch_impulse(b, c, 0.3) * 0.08, 10.0, 40.0)
		var at: Vector3 = part.global_position + Vector3(0, part.half_ext.y * 0.5, 0)
		var wasa: bool = c.alive
		var res: Dictionary = c.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": at, "dir": Vector3.DOWN, "crush": minf(0.12, 0.003 * J * sqrt(b.S)), "heavy": 0.8})
		c.last_attacker = b
		c.fall(2.0, true)
		combat.hit.emit({"kind": "hit", "p": at, "dir": Vector3.DOWN, "J": J, "type": "blunt", "char": c, "part": part, "attacker": b, "res": res, "killed": wasa and not c.alive})

## The forefeet coming down: a boom, the sand thrown up all round in a ring, grit flying.
func _stomp_fx(p: Vector3, size: float) -> void:
	sfx("thud", p, 1.5)
	sfx("thump", p, 1.0)
	if fx:
		var k := clampf(size / 2.7, 0.6, 1.6)
		fx.burst("dust", p, int(90 * k), Vector3.UP, 2.4 * k)
		fx.burst("debris", p, int(30 * k), Vector3.UP, 1.6 * k)
		fx.burst("dust", p + Vector3(0, 0.3, 0), int(40 * k), Vector3.UP, 1.0)

# ---------- Network (host side snapshots, guest side drawing) ----------

## The snapshot on the wire, 40 times a second to every guest: each body's place and turn in 14
## bytes (int16s: 2 mm, and the quaternion to 1/32767) instead of 28 bytes of floats; the state
## of a fighter (blood, breath, each part's hp) 8 times a second or when he goes down or gets
## up; the dead, settled on the sand, once a second.
const POS_Q := 512.0
const STATUS_EVERY := 15      # physics ticks between a fighter's status (8 a second)
const STILL_EVERY := 120      # and between snapshots of one that has not moved (once a second)
const SLEEP_EVERY := 15       # and of a man asleep, nothing of him moving (8 a second: his row is not even packed in between)
const STILL_POS := 6          # how far a corpse may drift (int16 steps, 2 mm each) and still be still
const STILL_ROT := 400        # and turn (1/32767 of the quaternion: about 0.7 degree)

static func pack_xf(b: PackedByteArray, o: int, t: Transform3D) -> void:
	var q := t.basis.get_rotation_quaternion()
	b.encode_s16(o, clampi(roundi(t.origin.x * POS_Q), -32767, 32767))
	b.encode_s16(o + 2, clampi(roundi(t.origin.y * POS_Q), -32767, 32767))
	b.encode_s16(o + 4, clampi(roundi(t.origin.z * POS_Q), -32767, 32767))
	b.encode_s16(o + 6, roundi(q.x * 32767.0))
	b.encode_s16(o + 8, roundi(q.y * 32767.0))
	b.encode_s16(o + 10, roundi(q.z * 32767.0))
	b.encode_s16(o + 12, roundi(q.w * 32767.0))

static func unpack_xf(b: PackedByteArray, o: int) -> Transform3D:
	var q := Quaternion(b.decode_s16(o + 6), b.decode_s16(o + 8), b.decode_s16(o + 10), b.decode_s16(o + 12))
	if q.length_squared() < 1e-6:
		q = Quaternion.IDENTITY
	return Transform3D(Basis(q.normalized()), Vector3(b.decode_s16(o), b.decode_s16(o + 2), b.decode_s16(o + 4)) / POS_Q)

static func pack_parts(parts: Array) -> PackedByteArray:
	# (The lot in one call of the C++ core, to the byte what the lines below write: a snapshot's rows were a million instructions of a fight of eight.)
	var nc := Greedy.core()
	if nc != null and Greedy.bulk_ok:
		return nc.pack_parts(parts)
	var b := PackedByteArray()
	b.resize(parts.size() * 14)
	for i in parts.size():
		pack_xf(b, i * 14, (parts[i] as Node3D).global_transform)
	return b

static func _moved(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return true
	for o in range(0, a.size(), 2):
		if absi(a.decode_s16(o) - b.decode_s16(o)) > (STILL_POS if (o % 14) < 6 else STILL_ROT):
			return true
	return false

## Every fighter's row (`all`: none left out, for a guest who has just come in). `who`: 0 everyone, 1 the players' fighters
## only, 2 everyone but them.
func snapshot(all := true, who := 0) -> Array:
	var out := []
	for e in entities:
		var f = e.f
		if not is_instance_valid(f):
			continue
		if who != 0 and (e.kind == "local" or e.kind == "remote") != (who == 1):
			continue
		# A man asleep (_human_idle, _stands_idle) has not moved a hair: his row goes 8 a second, and is not made in between.
		if not all and (e.get("hidle", false) or e.get("idle", false)) and e.has("snap_b") and f.state == "stand" and tick - int(e.get("snap_tick", -9999)) < SLEEP_EVERY:
			continue
		var w := []
		var bows := []
		for side in ["R", "L"]:
			var wp = f.weapons.get(side)
			if wp:
				var wb := PackedByteArray()
				wb.resize(14)
				pack_xf(wb, 0, wp.global_transform)
				w.append([side, wb])
				# A drawn bow: the string, the arrow, the archer's sway and his camera go by it.
				if str(wp.design.get("shoots", "")) == "arrow":
					bows.append([side, snappedf(float(wp.get_meta("draw", 0.0)), 0.01), snappedf(float(wp.get_meta("hold_t", 0.0)), 0.01)])
		var pb := pack_parts(f.parts)
		var still: bool = not all and f.state == "dead" and e.has("snap_b") and not _moved(pb, e.snap_b) and tick - int(e.get("snap_tick", -9999)) < STILL_EVERY
		if still and bows.is_empty():
			continue
		e.snap_b = pb
		e.snap_tick = tick
		var st = null
		if all or tick - int(e.get("st_tick", -9999)) >= STATUS_EVERY or String(e.get("st_state", "")) != String(f.state):
			st = f.status_packed()
			e.st_tick = tick
			e.st_state = String(f.state)
		var row := [e.id, pb, w, st, bows]
		if e.kind == "remote":
			# The word his guest's model of him is put to (MovePredictor.reconcile): the input he is walking by, for how many
			# steps, where his torso goes and how fast, which way he faces, the pace he walks at (0: not on his own legs) and
			# whether he is in the air.
			var tv: Vector3 = f.torso.linear_velocity
			row.append(PackedFloat32Array([float(e.get("in_seq", -1)), float(e.get("in_ticks", 0)), snappedf(tv.x, 0.01), snappedf(tv.z, 0.01), snappedf(f.yaw, 0.001), snappedf(f.walk_pace(), 0.01), 1.0 if f.in_air() else 0.0]))
		out.append(row)
	return out

## Guest: the others (men, foes, beasts) are drawn on from where the host's snapshots have them by the way they are going over the time
## their picture is behind where his blows will meet them (the line's round trip and a snapshot's wait): see Lead. Off, they are drawn as
## the host's snapshots have them.
var lead_on := true
var _rtt_s := -1.0   # the line's round trip, smoothed (s)

func _lead_for(e: Dictionary, a: PackedByteArray, eg: float) -> Vector3:
	if role != "guest" or not lead_on or is_same(e, me) or not is_instance_valid(e.f):
		return Vector3.ZERO
	var f: Fighter = e.f
	var ti := f.parts.find(f.torso)
	if ti < 0 or a.size() < (ti + 1) * 14:
		return Vector3.ZERO
	if Net.ping_ms >= 0.0:
		_rtt_s = Net.ping_ms / 1000.0 if _rtt_s < 0.0 else lerpf(_rtt_s, Net.ping_ms / 1000.0, 0.05)
	var l: Lead = e.get("lead")
	if l == null:
		l = Lead.new()
		e["lead"] = l
	return l.step(unpack_xf(a, ti * 14).origin, time, f.state == "stand" and not f.torso.severed, maxf(0.0, _rtt_s) + eg)

## Guest: a body is moved to where the host had it over the time until the next snapshot is due,
## in the physics step (so the engine's own interpolation smooths every frame between): his
## screen moves as smoothly as the host's, a snapshot behind.
func _puppet_to(b: Node3D, to: Transform3D, gap := -1.0, run_on := false) -> void:
	if not is_instance_valid(b):
		return
	var from: Transform3D = b.global_transform
	if pred_baked.has(b):
		from.origin -= pred_baked[b]   # (his own man's: where the host's snapshots had him, without the model's lead)
	if from.origin.distance_squared_to(to.origin) > 9.0:
		b.global_transform = to   # a jump (a spawn, a throw across the arena): straight there
		b.reset_physics_interpolation()
		puppets.erase(b)
		if pred_baked.has(b):
			pred_baked[b] = Vector3.ZERO
		return
	puppets[b] = [from, to, time, snap_gap if gap <= 0.0 else gap, run_on]

## A snapshot that is late (the host's game hitched, a packet was lost): the bodies had stopped where the last one sent
## them, the whole world for as long as it was late, in a game that drew 100 frames a second. The living (`run_on`: every
## snapshot has a row for them) go on the way they were going for up to this long, easing to a stop; the next snapshot takes
## them from there. The dead are not sent while they lie still, so one that has stopped would stand where it overshot.
const EXTRAP := 0.05

func _drive_puppets() -> void:
	for b in puppets.keys():
		if not is_instance_valid(b):
			puppets.erase(b)
			continue
		if pred_baked.has(b):
			continue   # (his own man's bodies: _predict_own moves them, with the model's lead)
		var r: Array = puppets[b]
		var gap := maxf(0.005, float(r[3]))
		var t: float = time - float(r[2])
		var run_on: bool = r.size() > 4 and bool(r[4])
		if t <= gap or not run_on:
			var k := clampf(t / gap, 0.0, 1.0)
			b.global_transform = (r[0] as Transform3D).interpolate_with(r[1] as Transform3D, k)
			if k >= 1.0 and not run_on:
				puppets.erase(b)
			continue
		var over := minf(t - gap, EXTRAP)
		b.global_transform = (r[0] as Transform3D).interpolate_with(r[1] as Transform3D, puppet_weight(over, gap))
		if t - gap >= EXTRAP:
			puppets.erase(b)

## How far along its move a body is `over` seconds after it should have arrived: past the end by the way it was going,
## its speed easing to nothing over EXTRAP (1: where the snapshot said; a move of `gap` seconds).
static func puppet_weight(over: float, gap: float) -> float:
	var o := clampf(over, 0.0, EXTRAP)
	return 1.0 + (o / maxf(0.005, gap)) * (1.0 - o / (2.0 * EXTRAP))

## A guest's hands go to the host from the first physics step of every frame, with at least INPUT_EVERY since the last (a frame of 60
## a second a hair short of a sixtieth is not left out, and a game at 30 sends at 30): not from the frame's own process, which
## comes after that frame's steps, so the keys were read a frame after the steps that could walk his man by them. Read here, his
## man's model (MovePredictor) takes them in the very step that reads them.
var _input_frame := -1
func _send_guest_input(dt: float) -> void:
	if not Net.active():
		return
	input_acc += dt
	var fr := Engine.get_process_frames()
	if fr == _input_frame or input_acc < INPUT_EVERY:
		return
	_input_frame = fr
	var step := minf(input_acc, 0.1)
	input_acc = 0.0
	var gi := {}
	if guest_bot_on:
		gi = _guest_bot_input(step)
		last_local_inp = gi
	elif not probe_input.is_empty():
		gi = probe_input
	elif me and is_instance_valid(me.f):
		gi = _player_input(me.f, step)
	elif input:
		gi = input.sample(step)
	if gi.is_empty():
		return
	var gs := gi.duplicate()   # (a test's hands are one dictionary, used again)
	gs.seq = predictor.sent(time - dt, gs)   # (in force from the start of this step, as the host's walks by it)
	Net.send_host("input", PlayerInput.pack(gs), PlayerInput.has_one_shot(gs))

## Where a puppet's record has its body now (the same as _drive_puppets draws it, never erasing it).
func _puppet_xf(r: Array) -> Transform3D:
	var gap := maxf(0.005, float(r[3]))
	var t: float = time - float(r[2])
	var run_on: bool = r.size() > 4 and bool(r[4])
	if t <= gap or not run_on:
		return (r[0] as Transform3D).interpolate_with(r[1] as Transform3D, clampf(t / gap, 0.0, 1.0))
	return (r[0] as Transform3D).interpolate_with(r[1] as Transform3D, puppet_weight(minf(t - gap, EXTRAP), gap))

## A guest's own man is shown where the host's snapshots have him moved on by what the model of his walking (MovePredictor) has
## him ahead of them: along the sand only, all his bodies by the same, so he stays whole. The host's snapshot of him is a round
## trip behind his keys (the keys, the host's step, the snapshot back), and the picture of him started to move that long after
## he pressed. Off, and eased out over 0.15 s, while he is not walking on his own legs (down, held, in the air): then he is
## the host's picture alone.
const PRED_EASE := 0.15
func _predict_own(dt: float) -> void:
	var f = me.f if me != null and is_instance_valid(me.f) else null
	if f == null or role != "guest" or f.petrified:   # (a statue is not walked by his keys)
		pred_baked.clear()
		pred_f = null
		return
	if f != pred_f:
		pred_f = f   # (a new man: the model starts over)
		predictor.reset()
		pred_baked.clear()
		pred_w = 0.0
	predictor.stamina_ok = f.stamina > 5.0
	predictor.advance(time)
	var rec = puppets.get(f.torso)
	var tx: Transform3D = _puppet_xf(rec) if rec != null else f.torso.global_transform
	if rec == null:
		tx.origin -= pred_baked.get(f.torso, Vector3.ZERO)
	var want := Vector3.ZERO
	var on: bool = predictor.live and predictor.pace > 0.0 and f.alive and f.state == "stand"
	if predictor.live:
		var d := predictor.shown() - Vector2(tx.origin.x, tx.origin.z)
		if d.length() > MovePredictor.LEAD_MAX:
			on = false
			pred_w = 0.0   # (the model and the host far apart: not believed at all, the host's picture alone)
		else:
			want = Vector3(d.x, 0.0, d.y)   # (kept while it eases out: the model's own lead has gone with his pace, in the model, as it goes here)
	pred_w = move_toward(pred_w, 1.0 if on else 0.0, dt / PRED_EASE)
	var off := want * pred_w
	var mine := {}
	for p in f.parts:
		_show_own(p, Vector3.ZERO if p.severed else off)   # (a limb he lost lies where it fell)
		mine[p] = true
	for w in f.weapons.values():
		if w != null and is_instance_valid(w):
			_show_own(w, off)
			mine[w] = true
	for b in pred_baked.keys():
		if not mine.has(b):
			pred_baked.erase(b)   # (a weapon he let go: the host's snapshots have it from here)

## The host's word of his own man (the last element of his snapshot row): where his torso is in it, and what it had got to of his inputs.
func _reconcile_own(f: Fighter, packed: PackedByteArray, ctl: PackedFloat32Array) -> void:
	var ti := f.parts.find(f.torso)
	if ti < 0 or ctl.size() < 7 or packed.size() < (ti + 1) * 14:
		return
	if f != pred_f:
		return   # (not yet taken up by _predict_own)
	var tp := unpack_xf(packed, ti * 14).origin
	predictor.stamina_ok = f.stamina > 5.0
	predictor.reconcile(time, int(ctl[0]), int(ctl[1]), Vector2(tp.x, tp.z), Vector2(ctl[2], ctl[3]), ctl[4], ctl[5], ctl[6] > 0.5)

func _show_own(b: Node3D, off: Vector3) -> void:
	var r = puppets.get(b)
	var base := Vector3.ZERO if r != null else pred_baked.get(b, Vector3.ZERO)
	if r == null and off == Vector3.ZERO and base == Vector3.ZERO:
		pred_baked[b] = Vector3.ZERO   # (not driven by the host's snapshots, and nothing to add: left where it is)
		return
	var xf: Transform3D = _puppet_xf(r) if r != null else b.global_transform
	if r == null:
		xf.origin -= base
	xf.origin += off
	b.global_transform = xf
	pred_baked[b] = off

static func _xf(a, o: int) -> Transform3D:
	return Transform3D(Basis(Quaternion(float(a[o + 3]), float(a[o + 4]), float(a[o + 5]), float(a[o + 6])).normalized()), Vector3(float(a[o]), float(a[o + 1]), float(a[o + 2])))

func apply_snapshot(s: Array) -> void:
	# How often they really come (the network decides): each move lasts until the next is due.
	# (The fighters of one snapshot come as separate messages in the same moment.)
	if snap_t < 0.0 or time - snap_t > 0.006:
		if snap_t >= 0.0:
			snap_gap = lerpf(snap_gap, clampf(time - snap_t, MIN_SNAP_GAP, 0.2), 0.25)
		snap_t = time
	for row in s:
		if not (row is Array) or row.size() < 4:
			continue
		var e = entity_by_id(int(row[0]))
		if e == null:
			continue
		# Each fighter moves over the time until his own next snapshot is due (in a full room the
		# host sends the enemies at half the rate of the players).
		var eg := snap_gap
		if e.has("snap_seen"):
			eg = clampf(time - float(e.snap_seen), MIN_SNAP_GAP, 0.25)
			e.snap_gap = lerpf(float(e.get("snap_gap", eg)), eg, 0.3)
			eg = float(e.snap_gap)
		e.snap_seen = time
		var alive_row: bool = String(e.f.state) != "dead"
		var a = row[1]
		var lead := Vector3.ZERO
		if a is PackedByteArray:
			var bparts: Array = e.f.parts
			lead = _lead_for(e, a, eg)
			for i in mini(a.size() / 14, bparts.size()):
				var pxf := unpack_xf(a, i * 14)
				if lead != Vector3.ZERO and not (bparts[i] as VoxelPart).severed:
					pxf.origin += lead   # (a limb he lost lies where it fell)
				_puppet_to(bparts[i], pxf, eg, alive_row)
		elif a is PackedFloat32Array:
			var parts: Array = e.f.parts
			for i in mini(a.size() / 7, parts.size()):
				_puppet_to(parts[i], _xf(a, i * 7))
		else:
			e.f.apply_snapshot(a)
		for w in row[2]:
			var wp = e.f.weapons.get(w[0])
			if wp:
				if not wp.freeze:
					wp.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
					wp.freeze = true
				var wxf: Transform3D = unpack_xf(w[1], 0) if w.size() == 2 and w[1] is PackedByteArray else _xf(w, 1)
				wxf.origin += lead   # (what he holds goes on with him)
				_puppet_to(wp, wxf, eg, alive_row)
		if row[3] is Dictionary or row[3] is Array:
			e.f.apply_status(row[3])
		if row.size() > 5 and row[5] is PackedFloat32Array and is_same(e, me) and a is PackedByteArray:
			_reconcile_own(e.f, a, row[5])
		if row.size() > 4:
			for bw in row[4]:
				var bwp = e.f.weapons.get(bw[0]) if bw is Array and bw.size() >= 3 else null
				if bwp:
					var d := clampf(float(bw[1]), 0.0, 1.0)
					bwp.set_meta("draw", d)
					bwp.set_meta("hold_t", maxf(0.0, float(bw[2])))
					throwables._show_draw(bwp, e.f, d)

## A guest builds what the host spawned: his own man at once (he must be able to act), the others over the
## frames that follow (guest_staging), what the host says of one of them meanwhile kept and said again when he is in.
func guest_spawn(spec: Dictionary) -> void:
	if entity_by_id(int(spec.id)) != null or guest_pending.has(int(spec.id)):
		return
	spec.pos = Vector3(spec.pos[0], spec.pos[1], spec.pos[2]) if spec.pos is Array else spec.pos
	if spec.has("worn"):
		spec.worn = clean_worn(spec.worn)
	var mine: bool = spec.kind == "remote" and int(spec.get("peer", -1)) == Net.my_id()
	if mine or not guest_staging():
		_guest_build(spec)
		return
	spec["_said"] = []
	guest_pending[int(spec.id)] = spec
	_guest_queue.append(spec)
	if not _guest_building:
		_guest_build_queue()

func _guest_build(spec: Dictionary) -> void:
	if spec.kind == "beast":
		spawn_beast(spec)
	else:
		var e = spawn_fighter(spec)
		if spec.kind == "remote" and int(spec.get("peer", -1)) == Net.my_id():
			me = e

func _guest_build_queue() -> void:
	_guest_building = true
	while not _guest_queue.is_empty() and is_inside_tree() and not over:
		var spec: Dictionary = _guest_queue.pop_front()
		if spec.get("_cancelled", false):
			continue   # (the host dropped him before his turn)
		var e = null
		if spec.kind == "beast":
			e = await spawn_beast_staged(spec)
		else:
			e = await spawn_fighter_staged(spec)
		if not is_inside_tree():
			return
		var said: Array = spec.get("_said", [])
		spec.erase("_said")
		if is_same(guest_pending.get(int(spec.id)), spec):
			guest_pending.erase(int(spec.id))
		if e == null:
			continue
		if spec.get("_cancelled", false):
			_remove_entity(e)   # (dropped while he was being built)
			continue
		for h in said:
			if h[0] == "vox":
				guest_vox(h[1])
			else:
				guest_message(h[0], h[1])
	_guest_building = false
	_guest_ready_check()

## Said of a fighter the guest has not built yet: kept (not too many) for when he is in.
func _guest_keep(id: int, type: String, data) -> bool:
	if not guest_pending.has(id):
		return false
	var said: Array = (guest_pending[id] as Dictionary).get("_said", [])
	if said.size() < 400:
		said.append([type, data])
	return true

func guest_vox(m: Dictionary) -> void:
	if not guest_pending.is_empty() and _guest_keep(int(m.get("id", -1)), "vox", m):
		return
	var e = entity_by_id(int(m.id))
	if e and int(m.part) >= 0 and int(m.part) < e.f.parts.size():
		var p: VoxelPart = e.f.parts[int(m.part)]
		if m.get("end", false) == true and m.idx is Array:
			p.leave_on_stump(m.idx)   # (what of a limb cut through stays on his stump)
			# (And the skin the part it hangs from draws over it, as on the host: FineBody.guests.)
			p.set_meta("stump_end", true)
			p.remove_voxels(m.idx, false)
			p.remove_meta("stump_end")
			return
		if p.stone and m.idx is Array:
			for ci in m.idx:
				if ci is int or ci is float:
					p.stone_chips.append(int(ci))   # (grit: it comes back with the flesh, here as on the host)
		p.remove_voxels(m.idx, false)
		# (A part left with almost nothing of its flesh loses its armour as it does on the host: Fighter.shed_armor.)
		if p != e.f.torso and not p.missing and p.integrity < Fighter.SHED_BELOW:
			e.f.shed_armor(p, Vector3.DOWN)
		elif m.get("m", false) == true and not p.missing:
			e.f.shed_unsupported(p, Vector3.DOWN)   # (and, from a crushing blow, those over the hole it made)

## A broken-off piece the host describes, taken only as voxels of known stuff and a grip on one
## of them (nothing else of it is trusted).
static func _broken_piece_design(d: Dictionary) -> Dictionary:
	var vx := []
	if not (d.get("voxels") is Array):
		return {}
	for v in d.voxels:
		if vx.size() >= 2000:
			break
		if v is Array and v.size() >= 5 and (v[3] is String) and (v[4] is String) and Data.materials.has(v[3]) and String(v[4]).length() <= 12:
			vx.append([clampi(int(v[0]), -64, 64), clampi(int(v[1]), -64, 64), clampi(int(v[2]), -64, 64), String(v[3]), String(v[4])])
	if vx.is_empty():
		return {}
	var out := {"name": String(d.get("name", "Broken weapon")).left(40), "voxels": vx, "broken": true, "kind": "weapon"}
	var g = d.get("grips")
	if g is Dictionary and g.get("main") is Array and g.main.size() == 3 and g.get("off") is Array and g.off.size() == 3:
		out["grips"] = {"main": [int(g.main[0]), int(g.main[1]), int(g.main[2])], "off": [int(g.off[0]), int(g.off[1]), int(g.off[2])]}
	return out

func guest_wvox(m: Dictionary) -> void:
	var e = entity_by_id(int(m.id))
	if e and e.f.weapons.get(m.side):
		e.f.weapons[m.side].remove_voxels(m.idx)

## The host sends the players' fighters once a frame, after the frame's last physics step, at most 60 times a second: the
## freshest state, at even gaps. (Every third physics step, 40 a second, two steps to a frame at 60 frames a second, came as
## a gap of one frame then of two, and as late as the step it fell on; a guest saw his man a snapshot behind and in lurches.)
func _send_player_rows() -> void:
	if time - _player_snap_t < PLAYER_SNAP_EVERY:
		return
	_player_snap_t = time
	for row in snapshot(false, 1):
		Net.send_all("snap", [row], false)

func _process(dt: float) -> void:
	if FpsMeter.prof_on:
		var t0 := Time.get_ticks_usec()
		_process_frame(dt)
		FpsMeter.prof_match_us += Time.get_ticks_usec() - t0
	else:
		_process_frame(dt)

var _net_warm_asked := false
func _process_frame(dt: float) -> void:
	# The rope shader of a net, made before the first net is thrown (Items.warm_net): where a line of sight a little below the middle of the view passes under the sand (in the view, and hidden by the sand).
	if not _net_warm_asked and not headless and cam != null and items != null:
		_net_warm_asked = true
		var down: Vector3 = Basis(cam.global_basis.x, deg_to_rad(-20.0)) * (-cam.global_basis.z)
		var reach: float = (cam.global_position.y + 0.25) / maxf(-down.y, 0.1) if cam.global_position.y > -0.2 else 6.0
		items.warm_net(cam.global_position + down * minf(reach, 60.0))
	if role == "host" and _players_by_frame and Net.active():
		_send_player_rows()
	_update_breaths(dt)
	_update_tags()
	if not headless:
		_alive_and_marked(dt)
	# A bone out through the skin: blood runs from the wound and drips off the limb, all the time.
	bone_drip_t -= dt
	if bone_drip_t <= 0.0 and not headless and fx:
		bone_drip_t = 0.12
		for e in entities:
			var f = e.f
			if not is_instance_valid(f) or (not f.alive and randf() < 0.7):
				continue
			for prt in f.parts:
				if prt.bone_out != null and prt.bone_out.visible and not prt.severed:
					var wp: Vector3 = prt.global_transform * prt.bone_wound
					fx.burst("confetti" if dec.confetti else "drip", wp, 2 if f.alive else 1, Vector3.DOWN, 0.6)
					if randf() < 0.25:
						fx.mark("blood", Vector3(wp.x + randf_range(-0.08, 0.08), 0, wp.z + randf_range(-0.08, 0.08)), randf_range(0.05, 0.12) * f.S)
	# A bleeding man leaves a trail of drops on the sand.
	drip_t -= dt
	if drip_t <= 0.0 and not headless:
		drip_t = 0.35
		for e in entities:
			var f = e.f
			if not is_instance_valid(f) or not f.alive:
				continue
			var bleed := 0.0
			for prt in f.parts:
				bleed += prt.bleed + prt.artery
				# A spurting artery throws its blood a pace off and pools under the wound.
				if prt.artery > 0.3 and not prt.severed and randf() < 0.7:
					var wp: Vector3 = prt.global_position
					fx.mark("blood", Vector3(wp.x + randf_range(-0.5, 0.5), 0, wp.z + randf_range(-0.5, 0.5)), randf_range(0.12, 0.3) * f.S)
			if bleed > 0.6 and randf() < minf(1.0, bleed * 0.25):
				var tp: Vector3 = f.torso.global_position
				fx.mark("blood", Vector3(tp.x + randf_range(-0.2, 0.2), 0, tp.z + randf_range(-0.2, 0.2)), randf_range(0.08, 0.22) * f.S)
	if cam and attract and not hero_cam.is_empty():
		var sway := Vector3(sin(time * 0.23) * 0.12, sin(time * 0.31) * 0.05, 0)
		cam.global_position = cam.global_position.lerp(hero_cam.pos + sway, minf(1.0, dt * 3.0))
		cam.look_at(hero_cam.look, Vector3.UP)
	elif cam and attract:
		var c := Vector3.ZERO
		var n := 0
		for e in entities:
			if is_instance_valid(e.f) and e.f.alive:
				c += e.f.torso.global_position
				n += 1
		cam.orbit(Vector3(c.x / n, 0.4, c.z / n) if n > 0 else Vector3(0, 0.4, 0), dt)
	elif cam and watching():
		# A man who looks on: the view keeps the fighters in the frame, turned as his mouse turns it.
		var pts := []
		for e in entities:
			if is_instance_valid(e.f) and e.kind != "beast" and e.f.alive and not e.get("harmless", false):
				pts.append(e.f.torso.global_position)
		if pts.is_empty():
			for e in entities:
				if is_instance_valid(e.f) and e.kind != "beast":
					pts.append(e.f.torso.global_position)
		cam.watch(pts, input.look_yaw + input.free_look.x if input else 0.0, clampf(input.look_pitch + input.free_look.y, -1.45, 1.35) if input else 0.0, dt)
	elif cam:
		var f = me.f if me else null
		var yaw := input.look_yaw + input.free_look.x if input else 0.0
		var pitch := clampf(input.look_pitch + input.free_look.y, -1.45, 1.35) if input else 0.0
		var aiming: bool = f != null and is_instance_valid(f) and f.alive and last_local_inp is Dictionary and float(last_local_inp.get("charging", 0.0)) > 0.0
		var sh := _shooter_of(f)
		var sighting: bool = sh != null and (float(sh.get_meta("draw", 0.0)) > 0.0 or str(sh.design.get("shoots", "")) == "bolt")
		var foe = null
		var tip_i := -1
		if me and f != null and is_instance_valid(f) and f.alive:
			var ne = nearest_enemy(me)
			if ne and is_instance_valid(ne.f):
				# What the camera keeps in view: the foe from head to feet, and where you last
				# struck him (for a moment after the blow).
				var of: Fighter = ne.f
				var low := of.torso.global_position
				for p in of.parts:
					if not p.severed and p.global_position.y < low.y:
						low = p.global_position
				foe = [of.torso.global_position + Vector3(0, 0.25, 0), of.head.global_position + Vector3(0, 0.15 * of.S, 0) if not of.head.severed else of.torso.global_position, low]
				if not my_hit.is_empty() and time - float(my_hit.t) < 1.5 and my_hit.f == of:
					foe.append(my_hit.p)
				# And the point of the weapon as it comes on him: where the blow is about to land
				# (user: not always seen where I hit with the weapon). Only then: aimed about
				# anywhere within three strides of him, the view went after it (user: the camera
				# runs off as I aim).
				var wt: Weapon = f.weapons.R if f.weapons.R and not f.weapons.R.is_shield else f.weapons.L
				if wt != null and last_local_inp is Dictionary and bool(last_local_inp.get("power", false)):
					var tip: Vector3 = wt.global_transform * (wt.center_of_mass + Vector3(0, float(wt.reach) * 0.5 / maxf(0.1, wt.vs), 0))
					if tip.distance_to(of.torso.global_position) < 1.2 * maxf(1.0, of.S):
						tip_i = foe.size()
						foe.append(tip)
		# The aim takes over from where the view is the moment it begins (see CameraRig.reaim_k).
		if (aiming or sighting) and not cam_aiming and input:
			var va: Vector2 = cam.view_angles()
			input.look_yaw = va.x - input.free_look.x
			input.look_pitch = clampf(va.y - input.free_look.y, -1.45, 1.35)
			yaw = input.look_yaw + input.free_look.x
			pitch = clampf(input.look_pitch + input.free_look.y, -1.45, 1.35)
		cam_aiming = aiming or sighting
		# Over the left shoulder while he holds a two-hander from the left side (user: the camera
		# goes with the change of sides). (A guest's gladiator not in yet, the host's word on its
		# way: none, and the camera goes round the arena, CameraRig.follow.)
		var held_side: String = "" if f == null or not is_instance_valid(f) else String(f.net_two_side if role == "guest" else f.two_side)
		cam.view_side = -1.0 if held_side == "L" else 1.0
		cam.follow(f, yaw, pitch, dt, aiming or sighting, foe, tip_i)
	tick += 1 if role == "guest" else 0
