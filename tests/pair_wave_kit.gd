extends "res://tests/pair_beast_kit.gd"
## ONE HARNESS FOR EVERY BATCH of docs/tech/pairs_plan.md. A batch's suite extends this, names its pairs, calls the three sweeps below and
## then tests only what each pair does of its own. ONLY=<id> runs the sweeps for one pair, by hand.
const COAT_ANSWERS := ["burst_coat", "blew", "shed"]          # (what an Imbue notes when it answers a blow)
const COMES_NEAR := ["mud_pool"]                              # (their Raise works on whoever comes close to it)
var ONLY := OS.get_environment("ONLY")


func plain(o := {}) -> DuelMatch:
	var opts := {"book": []}
	opts.merge(o, true)
	return await duel(opts)


func _pair_match(id: String) -> DuelMatch:
	var base := GlyphBank.mvp_symbols()
	if BOOK[id].all(func(sym): return sym in base):
		return await plain()
	return await duel()


## The rival's plain stone at `at`, through the same flight and contact as a drawn Bolt.
func stone_at(m: DuelMatch, at: Vector3, school := "earth") -> SolidPieces.Piece:
	var from := m.wizard(1).f.torso.global_position + (at - m.wizard(1).f.torso.global_position).slide(UP).normalized() * 0.7
	return SpellPhysics.bolt({"cast": 991, "school": school, "from": from, "to": at, "size": "medium", "charge": 1.0,
		"caster": m.wizard(1).f, "draw": false, "speed": 14.0, "J": 24.0})


func foot_of(f: Fighter) -> Vector3:
	return Vector3(f.torso.global_position.x, 0.0, f.torso.global_position.z)


# Direct cloth events (e.g. a growing scorch) can open a real hole
# between impacts. Count changed cells independently of the event log.
# Keep the stationary rival's foot targets at its actual feet while
# moving the whole stance across a delayed arc's trigger boundary.
func _arc_stance(f: Fighter, at: Vector3) -> void:
	var shift := at - f.torso.global_position.slide(UP)
	f.teleport(at, true)
	for pose: Variant in f.feet.values():
		if pose != null:
			for point: String in ["anchor", "from", "land"]:
				pose[point] += shift


func _open_cells(f: Fighter) -> int:
	var total := 0
	for surf: ClothSurface in ClothLayer.surfaces_of(f):
		total += surf.gone_count()
	return total


# These casts all deliver a body contact. Older sweeps also exercise
# indirect world effects, so keep their dedicated evidence unchanged.
# Use a clear side exit for the positive gate trials. The marble column
# and low wall can seal both sides of the original lane at z=2.6.
const OPEN_GATE_LANE := ["ember_drop", "backdraft", "sinkdoor", "cascade", "rubble_rain", "side_crush", "flank_draught", "kneecap", "rear_edge", "warp_weft", "cloud_pipe", "remote_raise", "grave_draw", "undertow_gate"]
const DIRECT_SWEEP := ["sundial", "wrench", "wand_scale", "scale_vertigo", "pyre", "emberhold", "undertide", "keelbone", "backstop", "bellows", "frozen_dead", "caltrops", "slingbone", "wall_wrestler", "bone_carrier", "dead_cut", "flare", "rainbow", "heat_mirage", "scrapwind", "sunstone", "spall", "glitter_wake", "thermal", "shutter", "wand_pinch", "glint", "surgical", "cautery", "regrowth", "cleansing", "healing_spring", "ball_chain", "root_wedge", "spring_breeze", "fan_leaf", "frost_cocoon", "rime_hoop", "wound_root", "razorleaf", "blood_plume", "scald", "scab_wind", "red_mist", "chilblain", "red_crust", "blood_bank", "wring", "ripsaw", "crimson", "blood_scent", "bruise_bleed", "sealed_flame", "pressed_brand", "laminar", "washdown", "impale", "force_ice", "through_blow", "bound_boulder", "even_step", "jetstream", "force_cube", "pry", "pure_edge", "unlace", "rekindle", "kiln", "time_crown", "salt_crust", "keystone_return", "hanging_rubble", "weathering", "held_breath", "frost_seed", "supercool", "boomerang", "stone_hands", "gilt_echo", "blade_clock", "cairn_heart", "low_ram", "furnace", "slag", "maelstrom", "deluge", "cairn", "meteor", "topple", "downburst", "ice_bowl", "downspike", "trawl", "palm_pin", "crease", "guillotine", "ember_drop", "backdraft", "sinkdoor", "cascade", "rubble_rain", "side_crush", "sail_gate", "flank_draught", "frozen_gate", "kneecap", "cover_pass", "rear_edge", "bronze_face", "bronze_rill", "clay", "daub", "fossil", "petrify", "winnow", "plumage", "sight_glass", "glass_run", "birdlime", "resin_crust", "steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf", "crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring", "bone_porter", "behemoth", "waxing", "felled_tree", "spark_fork", "hanging_lens", "balloon", "pinweight", "ar_bigfoot", "ar_cushion", "dusk_spire", "hopvine", "red_lens", "ar_seam", "battlement", "moraine", "inflate", "amber_hem", "echo_scale", "plummet_bulk", "drawing_well", "downbeat", "pitchglass", "warp_weft", "sleeve_gate", "lens_parade", "looming", "wild_draft", "prismatic_wager", "lopsided", "penlight", "rubber_carom", "springstep", "hare_snare", "heartwood", "giant_prop", "marching_prop", "blind_moon", "smoke_lid", "whisper_back", "cloud_spark", "ion_thread", "iron_soot", "iron_mark", "wraith", "shadow_hands", "night_vine", "dusk_moss", "dark_bleed", "red_shutter", "dark_wand", "blind_ribbon", "held_strike", "still_smoke", "heavy_smoke", "dark_well", "mirror_puff", "mute", "cloud_pipe", "shade_step", "fog_troupe", "doppelganger", "twilight_lottery", "dusk_draw", "blackout", "dark_adapt", "charcoal_print", "charcoal_dust", "nightshade", "bramble_hide", "cloth_wake", "prop_shadow", "dusk_hound", "smoke_foldling", "grave_current", "galvanism", "air_skeleton", "hoist", "iron_hunter", "scavenger", "hand_puppet", "gaze_puppet", "overgrowth", "burial", "bone_splinter", "ghoul", "gravepost", "ivory_frame", "tracker", "rewind", "walking_well", "bone_hail", "calcify", "boneyard", "borrowed_robe", "false_muster", "clatter", "rattle", "grave_pollen", "grave_jaw", "stare", "xray", "wielded", "usurp", "carrion", "deathmark", "lottery_bones", "grave_draw", "eel", "leapfrog", "remote_raise", "pickpocket", "wyrm", "size_thief", "gull", "stoop", "mole", "stone_box", "ice_egg", "skater", "falcon", "retriever", "cloth_beast", "mantis", "static_fur", "feral_shock", "iron_mite", "iron_beetle", "white_leash", "locked_fold", "quickling", "mockingbird", "rider", "stargrains", "paper_jelly", "juggler", "tamer", "panic_bite", "scaled_awake", "fish", "vine_tail", "mender", "blood_hound", "mosquito", "bat", "howler", "shuffle_pack", "flanker", "thorn_ball", "root_lurker", "moths", "firefly", "pop_up", "herder", "wild_deck", "paper_menagerie", "fate", "undertow_gate", "heat_double", "false_fire", "false_floor", "mirror_spring", "frost_mirage", "false_frost", "left_behind", "false_cover", "wind_chaff", "cross_gust", "fleeing_cut", "feint", "false_weight", "phantom_volley", "false_current", "late_arc", "listing_shot", "hollow_wand", "thunderclap", "fire_front", "water_hammer", "fogbank", "tremor", "ground_wave", "thin_boom", "brace_break", "clapstones", "tremor_hand", "siren", "sawtooth", "prism_fire", "fuel_roll", "prism_core", "frost_draw", "tide_dice", "pool_reading", "die_rubble", "solid_cast", "painted_hand", "hem_draw", "wind_draw", "backdraft_lots", "seam_roots", "root_jack", "graft", "root_gate", "thistledown", "springpost", "edge_lottery", "whistling_draw", "thorn_cuff", "sawgrass", "cold_shackle", "glacier_heist", "twin_halves", "lost_blade", "junk_heap", "steered_prop", "barrel_skid", "puddle_drinker", "rain_hedge", "seed_ice", "cinder_chair", "gargoyle", "singing_shard", "beacon", "blood_gift", "false_gate", "glass_double", "perfect_quartet", "dust_drop", "false_wells", "rising_double", "hollow_steps", "late_double", "shuffled_return", "borrowed_scars", "living_tell", "poppet", "false_wounds", "delusion", "four_eyes", "afterglow_decoy", "last_flash", "own_replay", "silent_clap", "may_floor", "late_briar", "pyrite_floor", "fool_plate", "crooked_tell", "painted_draw", "borrowed_coat", "still_life", "paper_kite", "lane_spinner", "gilt_arc", "iron_rod", "sap_burst", "copper_roots", "charged_sleeves", "rolling_boom", "vine_leash", "iron_briar", "bronze_gong", "ringing_iron", "reed_drum", "waking_wood", "recall", "slow_chute", "dilation", "late_crush", "second_spring", "green_hour", "hanging_beat", "feather_clock", "red_rebate", "hanging_drops", "hindsight", "foresight", "backpull", "second_seal", "stale_light", "amber_print", "double_strike", "arc_cage", "thorn_year", "growth_rings", "lodestone_hour", "stored_shove", "rust_chain", "rust_hour", "clockwork_swing", "second_charge", "amber_wave", "wall_return", "spotlight_exit", "light_pipe", "sender_mine", "lift_carry", "swapped_eyes", "gaze_tunnel", "blood_return", "wound_siphon", "hollow_cover", "material_swap", "furniture_door", "freight_gate", "overhead_slam", "implosion", "limp_fall", "ring_arc", "iron_exit", "plate_pass", "briar_cradle", "pantry_thorns", "vine_pass", "rim_vine", "stride_fold", "ear_boom", "through_the_hat", "lucky_exit", "gullet", "blink_beast", "adrift", "momentum_mine", "mooring", "seeking_pod", "sprite", "static_drift", "iron_lift", "keel", "treetop", "wind_burr", "nerve_tic", "startled_release", "shell_shock", "iron_mind", "lotus", "gaze_vine", "ringing_gaze", "wrong_foot", "sky_mirror", "gaze_lift", "hanging_drum", "standing_wave", "dry_arc", "even_current", "repelling_palm", "plate_borer", "helm_knock", "tuned_wave", "afterspot", "pinhole", "thought_jolt", "clear_mind", "root_cage", "burrow", "wake_vine", "triage_arc", "magnet_root", "bone_pin", "drag_root", "bark_splint", "sunflower", "sunfed", "poppy", "calm", "listening_vine", "steady_hum", "wound_spark", "crimson_chain", "thorn_crown", "blood_thread", "wound_briar", "red_hedge", "red_veil", "luminous_blood", "frenzy", "swoon", "heart_drum", "red_tide", "ion_channel", "arc_eye", "compass", "mirror_slug", "phototropism", "sunstrip", "fixation", "open_eye", "sniper_shatter", "water_flash", "head_rush", "blood_bubble", "force_press", "blood_sigil", "force_brace", "life_seal", "snap_well", "drive_down", "emerald_lens", "gem_seal", "force_guard", "force_ram", "sure_hand", "high_draw", "blood_wells", "pooling", "ruby", "bloodstone", "red_springs", "risen_pool", "wound_draw", "blood_bid", "heavy_gourd", "vine_curtain", "light_hide", "rawhide", "wicker", "green_wood", "late_bloom", "growing_lot", "plumb_drop", "plumb_well", "prop_drop", "heavy_walk", "last_colour", "falling_lot", "iron_march", "iron_coat", "volatile", "patchwork", "lucky_prop", "spinning_prop", "carousel", "flip_drop", "steel_disc", "springboard", "ceiling_drop", "twin_fall", "orb_wheel", "light_lot", "pull_chain", "tall_strike", "gold_trail", "gold_press", "live_conductor", "spark_skip", "prismatic_chain", "charged_lots", "sinker", "iron_press", "gate_latch", "twin_clasp", "rebel_plate", "iron_guard", "scrap_lots", "pilgrim_iron", "tidal_joint", "falling_star", "glance", "silvering", "light_puppet", "lamp_guard", "spectrum_lot", "white_blink", "knee_root", "timber_fall", "bark_boots", "living_pier", "rooted_guard", "hedge_charge", "soil_lot", "running_lot", "heavy_head", "pink_ripple", "marble_gaze", "mercury_cuff", "evil_eye", "unwatched", "mind_lot", "view_lot", "double_beat", "fault_bell", "chime_lane", "bell_shirt", "dance", "prop_blast", "tone_lot", "last_crash", "ash_newt", "hearth_hound", "firewild"]
const SweepCast := preload("res://scripts/duel/pairs/pair_cast.gd")


# UniquePairs adds the paid cast before start(), including instant Novas.
# Keep the cast's own evidence even when it retires before the sample ends.
# Both soil orders and Last Crash spawn a delayed native actor.
# Retain its real impulse ledger before the first blow and past retirement.
func _observe_soil_child(node: Node,outer: Node,order: String,form: String,record: Dictionary) -> void:
	var child := node as SweepCast
	if child==null:
		return
	record.plays += 1
	var ticket: Dictionary = outer.ticket
	var source: Fighter = outer.source
	if child.get_parent()!=outer or outer.actor!=child or outer.plays!=[child] or child.source!=source or child.cast_id!=outer.cast_id or child.trial_id!=outer.trial_id:
		return
	if child.ev==outer.ev or child.ev.caster!=outer.ev.caster or child.ev.stroke!=outer.ev.stroke or child.ev.spec!=child.spec or child.ev.get_meta(&"unique_pair",-1)!=outer.cast_id:
		return
	if child.spec.form!=form or child.get_meta(&"rolled_receipt","")!=order or not is_same(child.struck,outer.struck) or not is_same(child.told,outer.told):
		return
	if ticket.origin!=order or ticket.form!=form or ticket.payer!=source.get_instance_id() or ticket.serial!=outer.cast_id or ticket.tickets.size()!=1:
		return
	var outcome := child.spec.subject+"+"+child.spec.payload
	if ticket.tickets[0].order!=outcome or outer.roll_ids!=[outcome] or not "_given" in child:
		return
	if order=="chaos+sound" and (not outcome.ends_with("+sound") or not is_same(outer.get("_given"),child.get("_given"))):
		return
	if not is_finite(child.budget) or child.budget<=0.0 or child.budget>outer.budget+0.001 or child.budget>float(outer.home.room.limits().max_J)+0.001:
		return
	record.native = child.get_instance_id()
	record.debited = child.get("_given")
	record.metered = true
	record.budget = child.budget
	record.cast = child.cast_id
	record.trial = child.trial_id
	record.outcome = outcome


func _observe_native(item: Node, cast: SweepCast, order: String, form: String, account: Dictionary) -> void:
	var native := item as SweepCast
	if native == null:
		return
	account.plays += 1
	if native.source!=cast.source or native.ev!=cast.ev or native.cast_id!=cast.cast_id or native.trial_id!=cast.trial_id \
			or native.spec.form!=form or native.get_meta(&"rolled_receipt","")!=order \
			or native.budget<=0.0 or native.budget>cast.budget+0.001 or native.budget>float(cast.home.room.limits().max_J)+0.001:
		return
	account.budget = native.budget
	account.cast = native.cast_id
	account.trial = native.trial_id
	account.native = native.get_instance_id()
	if "_given" in native:
		account.debited = native.get("_given")
		account.metered = true


# A Space draw pays once, then copies its event to a native actor. The
# child owns the impulse account, including after it leaves the tree.
# The column clock places warnings. Only the actual rolled bodies
# own debits, and only the first child aliases the parent notes.
func _observe_column(item: Node, cast: Node, book: Dictionary) -> void:
	if not item.has_meta(&"grave_index"):
		return
	var n := item as SweepCast
	var i := int(item.get_meta(&"grave_index"))
	if n==null or n.get_parent()!=cast or n not in cast.plays or not cast._valid_ticket() \
			or i<0 or i>=cast.divisor or cast.divisor!=cast.watch.issued or not cast.paid_indices.has(i) \
			or cast.site.order_index!=i or book.slots.has(i) or not "_given" in n:
		book.invalid = true
		return
	var rolled: CastEvent = n.ev
	var original: CastEvent = cast.ev
	var card: Dictionary = cast.ticket.tickets[0]
	var mark: Vector3 = cast.site.at
	var tip := mark+UP*float(cast.cfg.drop_m)
	var goal := mark+UP*0.61
	if not (n.source==cast.source and n.home==cast.home and rolled!=original and rolled.caster==original.caster
			and rolled.stroke==original.stroke and rolled.spec==n.spec and n.spec.subject+"+"+n.spec.payload==card.order
			and n.spec.form=="bolt" and n.get_meta(&"rolled_receipt","")=="chaos+gravity"
			and n.cast_id==cast.cast_id and n.trial_id==cast.trial_id and rolled.get_meta(&"unique_pair",-1)==n.cast_id
			and n.budget>0.0 and is_equal_approx(n.budget*cast.divisor,cast.budget)
			and tip.is_finite() and rolled.tip==tip and rolled.lock_point==goal
			and rolled.get_meta(&"ord_drop_anchor",Vector3.INF)==mark and rolled.aim_dir.is_equal_approx(tip.direction_to(goal))):
		book.invalid = true
		return
	var receipt := {"debit":n.get("_given"),"budget":n.budget,"landed":0.0,"paid":false}
	book.slots[i] = n.get_instance_id()
	book.actors[n.get_instance_id()] = receipt
	n.body_affected.connect(func(body: Fighter) -> void:
		if body.get_instance_id()==book.target and n.told.get("paid_off")==body and n.struck.has(book.target):
			receipt.paid = true
			receipt.confirmed = n.told.keys())


func _observe_mouth(item: Node, cast: Node, book: Dictionary) -> void:
	if not item.has_meta(&"grave_index"):
		return
	var n := item as SweepCast
	var index := int(item.get_meta(&"grave_index"))
	if n==null or n.get_parent()!=cast or n not in cast.plays or not cast._valid_ticket() \
			or index<0 or index>=cast.ticket.tickets.size() or book.slots.has(index):
		book.invalid = true
		return
	var card: Dictionary = cast.ticket.tickets[index]
	var count: int = cast.ticket.tickets.size()
	var rolled: CastEvent = n.ev
	var original: CastEvent = cast.ev
	var order: String = cast.spec.subject+"+"+cast.spec.payload
	var first := order=="chaos+space"
	var origin := rolled.tip
	var direction := rolled.aim_dir
	var valid: bool = n.source==cast.source and n.home==cast.home and rolled!=original and rolled.caster==original.caster \
		and rolled.stroke==original.stroke and rolled.spec==n.spec and n.spec.subject+"+"+n.spec.payload==card.order \
		and n.get_meta(&"rolled_receipt","")==order and cast.ticket.serial==cast.cast_id \
		and n.cast_id==cast.cast_id and n.trial_id==cast.trial_id and rolled.get_meta(&"unique_pair",-1)==n.cast_id \
		and n.budget>0.0 and is_equal_approx(n.budget*count,cast.budget) and n.budget<=float(cast.home.room.limits().max_J)+0.001 \
		and "_given" in n and origin.is_finite() and direction.is_normalized()
	if first:
		var q: Dictionary = cast.departure
		valid = valid and n.spec.form=="bolt" and not q.is_empty() and index==q.index and q.gate.passes==1 \
			and origin==q.exit and rolled.lock_point==q.goal and rolled.press_point==q.goal \
			and direction.is_equal_approx(origin.direction_to(q.goal))
	else:
		valid = valid and order=="space+chaos" and n.spec.form==cast.spec.form and origin==original.tip \
			and direction==original.aim_dir and rolled.lock_point==original.lock_point \
			and rolled.get_meta(&"ord_rolled_mouth",{})==card
	if not valid:
		book.invalid = true
		return
	book.slots[index] = n.get_instance_id()
	book.actors[n.get_instance_id()] = {"debit":n.get("_given"),"budget":n.budget,"landed":0.0}


func _mouth_account(book: Dictionary, recipient: int, cap: float, label: String) -> Dictionary:
	var total := {}
	var applied := 0.0
	var allocated := 0.0
	for child: Dictionary in book.actors.values():
		var paid: Dictionary = child.debit
		allocated += float(child.budget)
		applied += float(child.landed)
		t.check(is_finite(child.landed) and child.landed>=0.0 and child.landed<=float(paid.get(recipient,0.0))+0.001,
			label+" accepted impulse is covered by this native actor")
		for body: int in paid:
			var spent: float = paid[body]
			t.check(is_finite(spent) and spent>=0.0 and spent<=child.budget+0.001,label+" each native debit fits its share")
			total[body] = float(total.get(body,0.0))+spent
	t.check(not book.invalid and not book.actors.is_empty() and book.actors.size()==book.slots.size()
		and allocated<=cap+0.001 and applied>0.0 and applied<=cap+0.001,
		label+" live hit from the paid ticket and its own exit")
	return total


func _watch_sweep(home: Node, pen: Caster, target: Fighter, id: String, form: String) -> Dictionary:
	if id not in DIRECT_SWEEP:
		return {}
	var subject := GlyphBank.school_of(BOOK[id][0])
	var payload := GlyphBank.school_of(BOOK[id][1])
	var witness := {"first": pen.events.size(), "release": 0, "target": target.get_instance_id(),
		"before": 0, "opened": 0, "trial": 0, "struck": {}, "affected": false, "landed": false, "lost": 0}
	var owner_id := pen.wizard.f.get_instance_id()
	var owner_slot := pen.wizard.f.slot
	home.child_entered_tree.connect(func(child: Node) -> void:
		var cast := child as SweepCast
		var seen_target := instance_from_id(int(witness.target)) as Fighter
		if cast == null or not is_instance_valid(cast.source) or cast.source.get_instance_id() != owner_id or not is_instance_valid(seen_target) or not seen_target.alive:
			return
		if cast.spec.subject != subject or cast.spec.payload != payload or cast.spec.form != form:
			return
		if cast.ev.stroke == null or not home.room.spent(cast.ev):
			return
		witness.release = cast.get_instance_id()
		# The veiled carrier has no native child when the pen releases.
		# Observe this same child's contact and charge once it materialises.
		var delayed_tone := id=="last_crash" and form in ["bolt","beam","wall","rune","raise"]
		if not seen_target is Creature and (delayed_tone or (id=="soil_lot" and form in ["bolt","burst","nova"]) or (id=="running_lot" and form=="bolt")):
			var soil := {"plays":0,"budget":0.0,"debited":{},"metered":false,"landed":0.0,"hits":[],"outcome":"","native":0,"cast":-1}
			witness.account = soil
			cast.child_entered_tree.connect(_observe_soil_child.bind(cast,subject+"+"+payload,form,soil))
		if id=="falling_lot" and form!="imbue" and (not seen_target is Creature or form=="wall"):
			witness.mouth_book = {"slots":{},"actors":{},"invalid":false,"target":witness.target}
			cast.child_entered_tree.connect(_observe_column.bind(cast,witness.mouth_book))
		if id in ["through_the_hat","lucky_exit"] and not seen_target is Creature and form!="imbue":
			witness.mouth_book = {"slots":{},"actors":{},"invalid":false}
			cast.child_entered_tree.connect(_observe_mouth.bind(cast,witness.mouth_book))
		if id in ["fuel_roll","frost_draw","painted_hand","wind_draw","backdraft_lots","prism_core"] and not seen_target is Creature and form!="imbue":
			# Delayed draws have no child when the stroke ends. Keep the
			# actual native account alive even if the node retires on impact.
			var account := {"plays":0,"budget":0.0,"debited":{},"metered":false,"landed":0.0}
			witness.account = account
			cast.child_entered_tree.connect(_observe_native.bind(cast,subject+"+"+payload,form,account))
		if id=="tremor" and form in ["burst","nova"] and seen_target is Creature:
			const Support := preload("res://scripts/duel/pairs/fault_line.gd")
			var start := cast.feet_point()
			var base := Support.foot(cast,start)
			var at := Support.standing(cast,seen_target)
			print("TREMOR_FLOOR ",form," from=",cast.source.torso.global_position," feet=",start," support=",base,
				" foe=",seen_target.torso.global_position," touch=",at," gap=",cast.flat_gap(seen_target,start))
			t.check(base.is_finite(),id+" "+form+" released from solid floor")
		if not seen_target is Creature and ((id == "cairn" and form == "burst") or (id == "maelstrom" and form == "nova")):
			var gap := cast.flat_gap(seen_target, cast.feet_point())
			t.check(gap > 1.50 and gap < 2.52, "settled pair inside the edge at paid release")
		witness.struck = cast.struck
		if seen_target is Creature:
			witness.trial = cast.trial_id
			witness.before = (seen_target as Creature).visual.cell_count()
		else:
			witness.before = _voxels(seen_target)
			witness.opened = _open_cells(seen_target)
		cast.body_affected.connect(func(body: Fighter) -> void:
			if body.get_instance_id() == witness.target:
				witness.affected = true))
	if target is Creature:
		target.died.connect(func(body: Fighter, _cause: String) -> void:
			_sweep_loss(witness, body as Creature))
	else:
		home.court.hits.landed.connect(func(hit: HitEvent, body: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
			if body.get_instance_id() == witness.target and hit.caster_id == owner_slot and hit.get_meta(&"pair", "") == subject + "+" + payload:
				witness.landed = true
				if witness.has("mouth_book"):
					var roll: Dictionary = witness.mouth_book
					var uid := int(hit.get_meta(&"rolled_actor",-1))
					if roll.actors.has(uid) and is_instance_valid(_p) and _p.fighter==body and not _res.is_empty() and hit.momentum()>0.0:
						roll.actors[uid].landed += hit.momentum()
					else:
						roll.invalid = true
				if witness.has("account") and is_instance_valid(_p) and _p.fighter==body and not _res.is_empty() and hit.momentum()>0.0:
					var observed: Dictionary = witness.account
					if observed.has("hits"):
						var owner := int(hit.get_meta(&"rolled_actor",-1))
						if not observed.metered or owner!=observed.native or not hit.point.is_finite() or hit.part!=String(_p.part_name):
							t.check(false,"unowned or displaced rolled contact")
							return
						if _res.get("blocked",false) or _res.get("deflected",false) or _res.get("stopped",false) or _res.get("cocoon",false) or _res.get("clot",false):
							return
						observed.hits.append({"actor":str(owner),"part":hit.part,"receiver":str(body.get_instance_id()),"momentum":hit.momentum()})
					if hit.has_meta(&"rolled_native") and (hit.get_meta(&"rolled_native")!=observed.get("native")
							or hit.get_meta(&"rolled_cast_id",-1)!=observed.get("cast") or hit.get_meta(&"rolled_trial",-1)!=observed.get("trial")):
						return
					observed.landed += hit.momentum())
	return witness


## The victim may be retired by the very impact we are measuring. The
## death witness owns the last cell count. Never capture the node in a poll.
func _await_sweep_loss(w: Dictionary, steps: int) -> bool:
	for frame in range(steps+1):
		if _sweep_loss(w, instance_from_id(int(w.target)) as Creature):
			return true
		if frame < steps:
			await Kit.steps(self,1)
	return false


func _paid_sweep(witness: Dictionary, pen: Caster, cast: Node, label: String) -> bool:
	if witness.is_empty():
		return true
	var paid := []
	for ev: CastEvent in pen.events.slice(int(witness.first)):
		if ev.mana_before - ev.mana_after + ev.blood_debt > 0.0:
			paid.append(ev.spec.subject + "+" + ev.spec.payload + "/" + ev.spec.form)
	return t.check(is_instance_valid(cast) and witness.release == cast.get_instance_id()
		and paid.size() == 1 and int(witness.before) > 0, "%s needs one exact paid release on a live target, saw %s" % [label, paid])


func _sweep_loss(witness: Dictionary, a) -> bool:
	if is_instance_valid(a) and int(witness.trial) > 0 and a.last_spell_id == witness.trial:
		witness.lost = maxi(int(witness.lost), int(witness.before) - a.visual.cell_count())
	return witness.affected and witness.struck.has(witness.target) and int(witness.lost) > 0


## Every form of `ids` on a man: it moves him, takes matter, and leaves him alive.
func forms_on_a_man(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		for form: String in Pairs.forms_of(BOOK[id]):
			await _form(id, form)


func _form(id: String, form: String) -> void:
	if form=="imbue" and id in ["volatile", "patchwork", "lucky_prop", "spinning_prop", "carousel", "flip_drop", "steel_disc", "springboard", "ceiling_drop", "twin_fall", "orb_wheel", "light_lot", "pull_chain", "tall_strike", "gold_trail", "gold_press", "live_conductor", "spark_skip", "prismatic_chain", "charged_lots", "sinker", "iron_press", "gate_latch", "twin_clasp", "rebel_plate", "iron_guard", "scrap_lots", "pilgrim_iron", "tidal_joint", "falling_star", "glance", "silvering", "light_puppet", "lamp_guard", "spectrum_lot", "white_blink", "knee_root", "timber_fall", "bark_boots", "living_pier", "rooted_guard", "hedge_charge", "soil_lot", "running_lot", "heavy_head", "pink_ripple", "marble_gaze", "mercury_cuff", "evil_eye", "unwatched", "mind_lot", "view_lot", "double_beat", "fault_bell", "chime_lane", "bell_shirt", "dance", "prop_blast", "tone_lot", "last_crash", "ash_newt", "hearth_hound", "firewild"]:
		await _live_clasp(id)
		return
	var story: bool = form in ["raise", "imbue"] and not (id=="hearth_hound" and form=="raise")
	# Keep the same paid contact checks in an ordinary offline room.
	# The first-seat School Lab owns its own Fire then Beasts Raise.
	var hound_raise := id=="hearth_hound" and form=="raise"
	var m: DuelMatch = await lab_match(BOOK[id]) if story else await duel({"book":BOOK[id]}) if hound_raise else await _pair_match(id)
	# Feet settle outwards by about 0.6 m per fighter after the spawn warp.
	# Keep short-range spells near the intended 2.6 m at the actual release.
	var close_gap := 1.5 if id in ["fire_grasp", "undertow", "ricochet_volley", "whiplash", "rivet", "hook",
		"flint", "shear", "cinder", "jetcut", "glass_cut", "thaw_splash", "thaw_runoff",
		"pulse", "grove", "hoarfrost", "burning_glass", "nightglass", "icicle", "leech",
		"redwater", "drizzle", "clot", "sunmote", "blind_spot", "ossuary", "open_grave",
		"fire_shock", "shock_fire", "ground_stake", "fulgurite", "charged", "tempest",
		"scatter", "insulator", "shiver", "sting", "sling", "arc_gap", "fernmark",
		"sky_lantern", "lantern", "floating_screen", "water_globe", "raft", "deadweight",
		"tumble", "clean_air", "frost_weld", "ice_step", "ceiling_press", "catcher",
		"pendulum", "spinning_top", "iron_slip", "drip_trail", "dent", "ore", "weld",
		"cold_short", "shackle", "iron_leash", "hammer_throw", "iron_edge", "disc_saw",
		"panic", "hat_wick", "looking_glass", "tear_blur", "starfall", "concussion",
		"vertigo", "winded", "mirror_rink", "stiff_neck", "coin_turn", "wand_scale", "gaze_lock", "phantom_pain", "sight_edge",
		"smolder", "lightless", "ink", "soot_wand", "dusk_stone", "murk",
		"rolling_smoke", "snuffer", "hood_down", "shadow_stake", "blind_hem", "dark_slit",
		"pyre", "emberhold", "undertide", "keelbone", "backstop", "bellows",
		"frozen_dead", "caltrops", "slingbone", "wall_wrestler", "bone_carrier", "dead_cut",
		"flare", "rainbow", "heat_mirage", "scrapwind", "sunstone", "spall",
		"glitter_wake", "thermal", "shutter", "wand_pinch", "glint", "surgical",
		"cautery", "regrowth", "cleansing", "healing_spring", "ball_chain", "root_wedge",
		"spring_breeze", "fan_leaf", "frost_cocoon", "rime_hoop", "wound_root", "razorleaf",
		"blood_plume", "scald", "scab_wind", "red_mist", "chilblain", "red_crust",
		"blood_bank", "wring", "ripsaw", "crimson", "blood_scent", "bruise_bleed",
		"sealed_flame", "pressed_brand", "laminar", "washdown", "impale", "force_ice",
		"through_blow", "bound_boulder", "even_step", "jetstream", "force_cube", "pry",
		"pure_edge", "unlace", "rekindle", "kiln", "time_crown", "salt_crust",
		"keystone_return", "hanging_rubble", "weathering", "held_breath", "frost_seed", "supercool", "boomerang", "stone_hands",
		"gilt_echo", "blade_clock", "cairn_heart", "low_ram", "furnace", "slag",
		"maelstrom", "deluge", "cairn", "meteor", "topple", "downburst",
		"ice_bowl", "downspike", "trawl", "palm_pin", "crease", "guillotine",
		"ember_drop", "backdraft", "sinkdoor", "cascade", "rubble_rain", "side_crush",
		"sail_gate", "flank_draught", "frozen_gate", "kneecap", "cover_pass", "rear_edge",
		"bronze_face", "bronze_rill", "clay", "daub", "fossil", "petrify",
		"winnow", "plumage", "sight_glass", "glass_run", "birdlime", "resin_crust",
		"steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf",
		"crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring",
		"bone_porter", "behemoth", "waxing", "felled_tree", "spark_fork", "hanging_lens", "scale_vertigo", "wrench", "balloon", "pinweight", "ar_bigfoot", "ar_cushion", "dusk_spire", "hopvine", "red_lens", "ar_seam", "battlement", "moraine", "inflate", "amber_hem", "echo_scale", "plummet_bulk", "drawing_well", "downbeat", "pitchglass", "warp_weft", "sleeve_gate", "lens_parade", "looming", "wild_draft", "prismatic_wager", "lopsided", "penlight", "rubber_carom", "springstep", "hare_snare", "heartwood", "giant_prop", "marching_prop", "blind_moon", "smoke_lid", "whisper_back", "cloud_spark", "ion_thread", "iron_soot", "iron_mark", "wraith", "shadow_hands", "night_vine", "dusk_moss", "dark_bleed", "red_shutter", "dark_wand", "blind_ribbon", "held_strike", "still_smoke", "heavy_smoke", "dark_well", "mirror_puff", "mute", "cloud_pipe", "shade_step", "fog_troupe", "doppelganger", "twilight_lottery", "dusk_draw", "blackout", "dark_adapt", "charcoal_print", "charcoal_dust", "nightshade", "bramble_hide", "cloth_wake", "prop_shadow", "dusk_hound", "smoke_foldling", "grave_current", "galvanism", "air_skeleton", "hoist", "iron_hunter", "scavenger", "hand_puppet", "gaze_puppet", "overgrowth", "burial", "bone_splinter", "ghoul", "gravepost", "ivory_frame", "tracker", "rewind", "walking_well", "bone_hail", "calcify", "boneyard", "borrowed_robe", "false_muster", "clatter", "rattle", "grave_pollen", "grave_jaw", "stare", "xray", "wielded", "usurp", "carrion", "deathmark", "lottery_bones", "grave_draw", "eel", "leapfrog", "remote_raise", "pickpocket", "wyrm", "size_thief", "gull", "stoop", "mole", "stone_box", "ice_egg", "skater", "falcon", "retriever", "cloth_beast", "mantis", "static_fur", "feral_shock", "iron_mite", "iron_beetle", "white_leash", "locked_fold", "quickling", "mockingbird", "rider", "stargrains", "paper_jelly", "juggler", "tamer", "panic_bite", "scaled_awake", "fish", "vine_tail", "mender", "blood_hound", "mosquito", "bat", "howler", "shuffle_pack", "flanker", "thorn_ball", "root_lurker", "moths", "firefly", "pop_up", "herder", "wild_deck", "paper_menagerie", "fate", "undertow_gate", "heat_double", "false_fire", "false_floor", "mirror_spring", "frost_mirage", "false_frost", "left_behind", "false_cover", "wind_chaff", "cross_gust", "fleeing_cut", "feint", "false_weight", "phantom_volley", "false_current", "late_arc", "listing_shot", "hollow_wand", "thunderclap", "fire_front", "water_hammer", "fogbank", "tremor", "ground_wave", "thin_boom", "brace_break", "clapstones", "tremor_hand", "siren", "sawtooth", "prism_fire", "fuel_roll", "prism_core", "frost_draw", "tide_dice", "pool_reading", "die_rubble", "solid_cast", "painted_hand", "hem_draw", "wind_draw", "backdraft_lots", "seam_roots", "root_jack", "graft", "root_gate", "thistledown", "springpost", "edge_lottery", "whistling_draw", "thorn_cuff", "sawgrass", "cold_shackle", "glacier_heist", "twin_halves", "lost_blade", "junk_heap", "steered_prop", "barrel_skid", "puddle_drinker", "rain_hedge", "seed_ice", "cinder_chair", "gargoyle", "singing_shard", "beacon", "blood_gift", "false_gate", "glass_double", "perfect_quartet", "dust_drop", "false_wells", "rising_double", "hollow_steps", "late_double", "shuffled_return", "borrowed_scars", "living_tell", "poppet", "false_wounds", "delusion", "four_eyes", "afterglow_decoy", "last_flash", "own_replay", "silent_clap", "may_floor", "late_briar", "pyrite_floor", "fool_plate", "crooked_tell", "painted_draw", "borrowed_coat", "still_life", "paper_kite", "lane_spinner", "gilt_arc", "iron_rod", "sap_burst", "copper_roots", "charged_sleeves", "rolling_boom", "vine_leash", "iron_briar", "bronze_gong", "ringing_iron", "reed_drum", "waking_wood", "recall", "slow_chute", "dilation", "late_crush", "second_spring", "green_hour", "hanging_beat", "feather_clock", "red_rebate", "hanging_drops", "hindsight", "foresight", "backpull", "second_seal", "stale_light", "amber_print", "double_strike", "arc_cage", "thorn_year", "growth_rings", "lodestone_hour", "stored_shove", "rust_chain", "rust_hour", "clockwork_swing", "second_charge", "amber_wave", "wall_return", "spotlight_exit", "light_pipe", "sender_mine", "lift_carry", "swapped_eyes", "gaze_tunnel", "blood_return", "wound_siphon", "hollow_cover", "material_swap", "furniture_door", "freight_gate", "overhead_slam", "implosion", "limp_fall", "ring_arc", "iron_exit", "plate_pass", "briar_cradle", "pantry_thorns", "vine_pass", "rim_vine", "stride_fold", "ear_boom", "through_the_hat", "lucky_exit", "gullet", "blink_beast", "adrift", "momentum_mine", "mooring", "seeking_pod", "sprite", "static_drift", "iron_lift", "keel", "treetop", "wind_burr", "nerve_tic", "startled_release", "shell_shock", "iron_mind", "lotus", "gaze_vine", "ringing_gaze", "wrong_foot", "sky_mirror", "gaze_lift", "hanging_drum", "standing_wave", "dry_arc", "even_current", "repelling_palm", "plate_borer", "helm_knock", "tuned_wave", "afterspot", "pinhole", "thought_jolt", "clear_mind", "root_cage", "burrow", "wake_vine", "triage_arc", "magnet_root", "bone_pin", "drag_root", "bark_splint", "sunflower", "sunfed", "poppy", "calm", "listening_vine", "steady_hum", "wound_spark", "crimson_chain", "thorn_crown", "blood_thread", "wound_briar", "red_hedge", "red_veil", "luminous_blood", "frenzy", "swoon", "heart_drum", "red_tide", "ion_channel", "arc_eye", "compass", "mirror_slug", "phototropism", "sunstrip", "fixation", "open_eye", "sniper_shatter", "water_flash", "head_rush", "blood_bubble", "force_press", "blood_sigil", "force_brace", "life_seal", "snap_well", "drive_down", "emerald_lens", "gem_seal", "force_guard", "force_ram", "sure_hand", "high_draw", "blood_wells", "pooling", "ruby", "bloodstone", "red_springs", "risen_pool", "wound_draw", "blood_bid", "heavy_gourd", "vine_curtain", "light_hide", "rawhide", "wicker", "green_wood", "late_bloom", "growing_lot", "plumb_drop", "plumb_well", "prop_drop", "heavy_walk", "last_colour", "falling_lot", "iron_march", "iron_coat", "volatile", "patchwork", "lucky_prop", "spinning_prop", "carousel", "flip_drop", "steel_disc", "springboard", "ceiling_drop", "twin_fall", "orb_wheel", "light_lot", "pull_chain", "tall_strike", "gold_trail", "gold_press", "live_conductor", "spark_skip", "prismatic_chain", "charged_lots", "sinker", "iron_press", "gate_latch", "twin_clasp", "rebel_plate", "iron_guard", "scrap_lots", "pilgrim_iron", "tidal_joint", "falling_star", "glance", "silvering", "light_puppet", "lamp_guard", "spectrum_lot", "white_blink", "knee_root", "timber_fall", "bark_boots", "living_pier", "rooted_guard", "hedge_charge", "soil_lot", "running_lot", "heavy_head", "pink_ripple", "marble_gaze", "mercury_cuff", "evil_eye", "unwatched", "mind_lot", "view_lot", "double_beat", "fault_bell", "chime_lane", "bell_shirt", "dance", "prop_blast", "tone_lot", "last_crash", "ash_newt", "hearth_hound", "firewild"] else 2.6
	# The body range is shorter than the well. Stage settled upright rigs
	# before either stroke, without spawning their two wands on top of one another.
	var short_well := (id=="root_gate" and form=="raise") or (id == "cairn" and form == "burst") or (id == "maelstrom" and form == "nova")
	# On the column line a validly refused exit cannot demonstrate a live blow.
	# These hunters start off-axis and require clear floor for a real hull.
	var side_spawn := (form=="wall" and id in ["wyrm","size_thief","mantis","retriever","iron_beetle","locked_fold","juggler","fish","mender","shuffle_pack","flanker"]) or (id=="wyrm" and form=="raise")
	var guarding := id in ["retriever","iron_beetle","locked_fold","juggler","mender","howler","firefly"] and form=="raise"
	var perch := id=="falcon" and form in ["wall","raise"]
	var shield := id=="stargrains" and form=="raise"
	# The light beside the column protects the target from a folded
	# shadow. Use the unlit lane to demonstrate a real ambush.
	var open_gate := (id=="paper_menagerie" and form=="burst") or id in OPEN_GATE_LANE or (id=="material_swap" and form in ["bolt","rune"]) or side_spawn or (id=="skater" and form=="wall") or guarding or perch or shield or (id=="graft" and form=="raise") or (id=="root_jack" and form in ["bolt","beam"])
	# Each fighter settles about 0.6 m outward during the draw. The
	# short guards must have the rival inside the live radius on release.
	var guard_gap := 2.44 if id in ["locked_fold","juggler","mender","firefly"] else 3.55
	if id=="howler" and guarding:
		# The sentry stays at its post. Use the same approach as the two-breath control.
		guard_gap = 1.57
	# The False Gate mouth bends 0.97 m towards the column. At z=5,
	# its 0.53 m footing check falls on the z=3.5 column itself.
	# Blink's first flank is 2.27 * sin(0.704) m toward the column.
	# Its Rune entrant must reach and hold an open stance through the warning.
	# The side lane is clear of the low bell beside the centre paving.
	# These runes still require a free line to the ground and a later crossing.
	# The three added here cast low light or open a low mouth at the trap: a bell beside it is real cover.
	var clear_rune := form=="rune" and id in ["afterglow_decoy","sniper_shatter","plate_pass","chime_lane","bell_shirt","rebel_plate","tidal_joint","falling_star","glance","silvering","light_puppet","soil_lot","fault_bell","freefall","shell_game"]
	# A narrow trap (0.85 m) beside the bell: whoever is set down there is pushed off it before it wakes.
	clear_rune = clear_rune or (form=="rune" and id in ["lens_parade","pyrite_floor"])
	var guard_wall := form=="wall" and id in ["prop_blast","ash_newt","hearth_hound","iron_guard","lamp_guard","hedge_charge"]
	# Left Behind raises a stone slab almost four metres wide. The fountain, the bell and the column leave no room for it at z=2.6.
	var wide_exit := (id in ["firewild","left_behind"] and form=="wall") or clear_rune or guard_wall or (id=="patchwork" and form in ["bolt","rune"]) or (id=="ceiling_drop" and form in ["bolt","beam","wall","rune","raise"]) or (id=="prop_drop" and form in ["bolt","beam","wall","rune","raise"]) or (id=="blink_beast" and form=="rune") or (id in ["false_gate","recall"] and form=="nova") or (id=="wound_siphon" and form in ["bolt","beam","burst","raise","rune"]) or (id in ["implosion","pantry_thorns"] and form=="raise")
	if id=="wound_siphon" and form=="burst":
		# Meet the middle aperture at its actual travel distance.
		close_gap = float(Tuning.value("lab.wound_siphon").blast_m)
	if id=="recall" and form=="burst":
		# The three delayed exits fan out at a fixed distance from the caster.
		close_gap = float(Tuning.value("lab.recall").blast_m)
		open_gate = true
	# A wall hunter unfolds off-axis. Blink Beast also needs an open
	# flank for its announced exit. Keep the actual hull and sight checks.
	if (id=="gullet" and form=="wall") or (id=="blink_beast" and form in ["bolt","beam","wall","rune","raise"]):
		open_gate = true
	await lane(m, 3.24 if short_well else (close_gap if form in ["burst", "nova"] else (guard_gap if guarding else 5.0)), 5.93 if wide_exit or (id in ["clapstones","junk_heap"] and form!="imbue") or (id=="steered_prop" and form not in ["imbue","wall"]) else (5.0 if open_gate else 2.6))
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	if short_well:
		# Approach from behind. Two head-on wand tips can force the
		# rigs outside the short impact radius while the caster draws.
		aim_at(m, f.torso.global_position + Vector3.RIGHT * 3.0, 1)
		await Kit.steps(self, HZ)
		# Translate the pre-existing stance by the same horizontal offset.
		# Fighter.teleport only handles bodies and weapons. Old foot
		# anchors otherwise pull both actors back during the drawing.
		for actor: Fighter in [me, f]:
			var at := Vector3(-0.975 if actor==me else 0.975, 0.0, 5.0)
			var shift := at-actor.torso.global_position.slide(UP)
			actor.teleport(at)
			for pose: Variant in actor.feet.values():
				if pose!=null:
					for point: String in ["anchor","from","land"]:
						pose[point] += shift
		await Kit.steps(self, 14)
		t.check(m.wizard(0).tip().distance_to(m.wizard(1).tip()) > 0.20, "two distinct wands before the stroke")
	var foot := f.torso.global_position
	foot.y = 0.0
	var whole := _voxels(f)
	var open_before := _open_cells(f)
	var spot := foot if form in ["rune", "raise"] else (foot - Vector3(1.0, 0, 0) if form == "wall" else f.torso.global_position)
	var prop_wall := guard_wall or form == "wall" and id in ["giant_prop", "marching_prop", "usurp", "lost_blade", "furniture_door", "iron_coat", "lucky_prop", "twin_fall", "spark_skip", "keystone"]
	var perch_wall := perch and form=="wall"
	# The wet posts arm at 0.47 s, before the half-second entry.
	# Keep the fighter outside until entry so it cannot erase the first impulse.
	var pool_wall := form == "wall" and id in ["chime_lane","false_floor","tremor","sawtooth","rain_hedge","own_replay","charged_sleeves","ringing_iron","waking_wood","wall_return","spotlight_exit","wrong_foot","lotus","tuned_wave","steady_hum","red_tide","water_flash","double_beat","tone_lot"]
	if prop_wall or perch_wall or pool_wall:
		# Begin beyond the prop's reach. A teleport after the first paid
		# hit would erase its impulse and consume the only contact.
		f.teleport(foot + Vector3.RIGHT * 2.0, true)
	if form == "rune":
		# The water rune alone can reach beyond 2.4 m. Start in the opposite lane.
		if clear_rune or id in ["late_arc","barrel_skid","steered_prop","junk_heap","blink_beast"]:
			_arc_stance(f, foot + Vector3(0, 0, -4.4))
		else:
			f.teleport(foot + Vector3(0, 0, -4.4), true)
	if form == "raise":
		# Keep the portal exit clear of the column and point the
		# returning flame or blade down the open lane.
		spot = foot - (Vector3.RIGHT if id in ["backdraft", "rear_edge"] else Vector3(1.6, 0, 0.8))
		if id in ["sawgrass","implosion","wound_siphon","pantry_thorns"]:
			spot = foot - Vector3.RIGHT * 0.73
		# The stationary mine has no pursuit target at rest. The pod
		# travels 1.27 m forward from its mother. Aim both down the lane.
		if id=="momentum_mine":
			spot = foot - Vector3.RIGHT * 0.32
		if id=="sunstrip":
			# Direct the travelling tip through the defender's shins.
			spot = foot + Vector3.RIGHT * 0.34
		if id=="blood_bubble":
			# The raised cup advances 1.48 m along the casting axis.
			spot = foot - Vector3.RIGHT * 1.12
		if id=="seeking_pod":
			spot = foot - Vector3.RIGHT * 0.73
		if id in ["timber_fall","rooted_guard"]:
			# Aim the narrow fall across his actual stance, and run the
			# root to the shin instead of ending it short and to the side.
			spot = foot if id=="timber_fall" else foot+Vector3.RIGHT*0.28
		if id=="live_conductor":
			# Aim through the real dish. A diagonal landing misses its narrow cone.
			spot = foot - Vector3.RIGHT*1.60
		if id=="steered_prop":
			# This Raise follows the held reticle.
			spot = foot
	if id=="clapstones" and form!="imbue":
		var stock: Array = call("_two", m)
		t.check(stock.size()==2 and stock[0]!=stock[1] and stock[0].is_in_group(&"ammo") and stock[1].is_in_group(&"ammo"),
			id+" "+form+" two real pieces before the cast")
	if id=="ceiling_drop" and form in ["bolt","beam","wall","rune","raise"]:
		# Provide a single liftable bench away from the column and from the existing stock.
		var bench := _approach_stock(m.court,foot_of(me),Vector3.RIGHT)
		t.check(is_instance_valid(bench) and not bench.broken,id+" "+form+" loose bench")
		await Kit.steps(self,2)
	if id in ["borrowed_coat","lane_spinner"] or (id=="junk_heap" and form in ["bolt","beam","wall","raise","rune"]) or (id=="steered_prop" and form in ["rune","raise"]):
		var collect := foot-Vector3.RIGHT*1.53 if form=="rune" else foot_of(me)
		_approach_stock(m.court,collect,Vector3.RIGHT)
		await Kit.steps(self,2)
	if id=="running_lot" and form=="bolt":
		# Use the native bramble ticket from the real room.
		call("soil_seed",m,"chaos+nature","nature")
	var witness := _watch_sweep(pairs_of(m), m.casters[0], f, id, form)
	var c := await cast_pair(m, BOOK[id], form, spot, 0.16 if form == "imbue" else 0.23)
	if not _paid_sweep(witness, m.casters[0], c, id + " " + form):
		await Kit.close(self, m)
		return
	if t.check(c != null and c.spec.form == form, "%s %s is a live cast" % [id, form]):
		if not witness.is_empty():
			whole = int(witness.before)
			open_before = int(witness.opened)
		var told: Dictionary = c.told
		if id=="graft" and form=="raise":
			await _graft_guard(c, f, witness, "WAVE")
			await Kit.close(self, m)
			return
		if shield:
			await _grain_guard(c, f, witness, "WAVE")
			await Kit.close(self, m)
			return
		if id=="skater" and form=="wall":
			t.check(c.stops.size()==2 and c.pets.size()==1,"both ends of the ice lane are visible and the runner is present")
			print("SKATER_ROW duel ",c.stops," crossing=",spot+Vector3.RIGHT*0.25)
		if guarding:
			if id=="howler":
				t.check(c.pets.size()==1 and is_instance_valid(c.pets[0])
						and c.flat_gap(f,c.pets[0].global_position)<=float(c.radius)-0.17,
						"the living sentry can sound from its post")
			elif id=="firefly":
				t.check(c.birds.size()==1 and is_instance_valid(c.birds[0])
						and c.flat_gap(f,me.torso.global_position)<=float(c.cfg.guard_m),
						"the real lamp can patrol this entrant from the caster")
			else:
				t.check(c.pets.size()==1 and c.flat_gap(f,c.center)<=float(c.cfg.guard_m),id+" guards the caster within reach of the entrant")
		if perch and form=="raise":
			# The perch is set at the feet. Direct its dive with the actual camera.
			aim_at(m,f.head.global_position)
			t.check(c.birds.size()==1 and c.ev.aim_fn.is_valid(),"a raised falcon waits for the hand")
		if side_spawn:
			t.check(told.has("appeared") and c.pets.size()==1 and c.pets[0].get_instance_id()==told.appeared,
				id+" "+form+" summons the hunter before contact")
		var J: float = c.budget
		# Keep the live impulse ledger just as we keep told. Short blasts
		# can retire before the motion and material checks finish.
		var given: Dictionary = c._given
		if form == "rune":
			if not c.trap.is_empty():
				t.check(c.flat_gap(f,c.trap.at)>c.trap.r,"%s: the target starts outside the rune" % id)
			await Kit.steps(self, HZ)
			if not t.check(is_instance_valid(c), "%s: the rune must survive arming without a target. Events %s"%[id,told.keys()]):
				await Kit.close(self,m)
				return
			t.check(c.struck.is_empty(), "%s: the trap waits" % id)
			if id=="barrel_skid":
				# Cross beyond the centre so the rolling barrel has a
				# horizontal heading before its jet starts.
				_arc_stance(f,foot+Vector3.RIGHT*0.76)
			elif clear_rune or id in ["late_arc","steered_prop","junk_heap","blink_beast"]:
				_arc_stance(f, foot)
			else:
				f.teleport(foot, true)
		if form == "imbue":
			await Kit.steps(self, 30)
			var h := HitEvent.new()
			h.caster_id = 1
			h.school = "earth"
			h.kind = "blunt"
			h.velocity = Vector3(-9, 0, 0)
			h.mass_kg = 1.0
			HitQueue.current.push(h, me, me.torso, 9.0, me.torso.global_position + Vector3(0.1, 0, 0), 77, Vector3(-1, 0, 0))
		if form == "raise" and id in COMES_NEAR:
			await Kit.steps(self, HZ)
			f.teleport(spot + Vector3(1.0, 0, 0), true)       # (he comes near the heap)
		# These advancing fronts reach the rival before the usual half-second
		# entry. Do not erase that paid impact with the later teleport.
		# Left Behind's slab rises within its gate reach of him and shoves at once.
		var advancing := form=="wall" and id in ["seam_roots","root_jack","stride_fold","left_behind"]
		if form == "wall" and not advancing:
			if id in ["blind_hem", "snuffer"]:
				t.check(c.struck.is_empty() and not told.has("paid_off"), "%s: the warning precedes the hit" % id)
			await Kit.steps(self, HZ / 2)
			if id == "cold_short":
				t.check(not told.has("stab"), "no puncture while the rival is clear of the ice")
			if perch_wall:
				t.check(not c.birds.is_empty() and not told.has("launched"),"the falcon waits until the wizard enters the wall")
			if prop_wall:
				t.check(c.struck.is_empty() and not told.has("paid_off"), "%s: the prop waits for entry" % id)
			if pool_wall:
				t.check(c.struck.is_empty() and not told.has("paid_off"), "%s wall waits for entry" % id)
			if id=="firewild":
				# Cross an actual standing post while the lower branches burn.
				if t.check(is_instance_valid(c) and not c.posts.is_empty(),"standing hedge"):
					var middle: Dictionary = c.posts[c.posts.size()/2]
					_arc_stance(f,middle.foot)
			else:
				f.teleport(spot + Vector3(0.85 if prop_wall or pool_wall else 0.25, 0, 0), true)
		var fold_wall := id=="stride_fold" and form=="wall"
		var crossing := {}
		if fold_wall:
			# Sample the living torso synchronously at both ends. The next physics
			# tick can already include the step out of the arrival point.
			c.home.said.connect(func(who: Node,what: String) -> void:
				if who!=c:
					return
				if what=="step_at":
					crossing["from"]=f.torso.global_position
				elif what=="folded" and told.get("folded")==f.get_instance_id():
					crossing["to"]=f.torso.global_position)
		var fast := 0.0
		var most := 0
		var torn := {}
		var recipient_id: int = f.get_instance_id()
		m.court.hits.landed.connect(func(_h: HitEvent, who: Fighter, _p: VoxelPart, res: Dictionary) -> void:
			if who.get_instance_id() == recipient_id:
				for op: String in (res.get("cloth", {}) as Dictionary).get("ops", []):
					torn[op] = true)
		var t0 := Time.get_ticks_usec()
		var n := 0
		for i in roundi((4.5 if form == "raise" else 2.5) * HZ):
			await get_tree().physics_frame
			n += 1
			if not f.alive:
				break
			fast = maxf(fast, f.torso.linear_velocity.length())
			most = maxi(most, whole - _voxels(f))
		if form == "beam":
			m.court.caster.unpress(m.court.caster.wand_hand())
		if id == "pinweight":
			t.check(told.has("pinned") and told.has("released"), form+" pins and releases the wizard")
		if id=="clapstones" and form!="imbue":
			t.check(told.has("lifted") and told.has("clapped"),id+" "+form+" loaded clap reached the rival")
		if witness.has("account"):
			var account: Dictionary = witness.account
			var impulse: float = account.landed
			if account.has("hits"):
				var debit: float = account.debited.get(recipient_id,0.0)
				t.check(account.metered and not account.hits.is_empty() and account.native!=0 and account.cast>0 and is_finite(debit) and debit>0.0 and debit<=account.budget+0.001,"real native debit")
				t.check(told.get("paid_orders")==1 and told.get("orders")==[account.outcome] and told.get("rolled")==account.outcome and told.get("paid_off")==f and told.has("pressure"),"native outcome paid the struck wizard")
				print("CRASH_PAID " if id=="last_crash" else "SOIL_PAID ",JSON.stringify({"actor":id,"form":form,"native":str(account.native),"cast":account.cast,"receiver":str(recipient_id),"hits":account.hits,"impulse":impulse,"debit":debit,"budget":account.budget,"order":account.outcome}))
			J = account.budget
			t.check(account.plays==1 and is_finite(impulse) and impulse>0.0 and impulse<=J+0.001,
				"%s %s one paid native body, landed %.3f of %.3f" % [id,form,impulse,J])
			# Physical shards and direct stabs use HitQueue instead of
			# PairForms.blow. Measure accepted momentum on this rival.
			if account.metered:
				given = account.debited
				t.check(float(given.get(recipient_id,0.0))>0.0 and impulse<=float(given.get(recipient_id,0.0))+0.001,
					"%s %s debit covers the actual impact" % [id,form])
			else:
				given = {recipient_id:impulse}
		if witness.has("mouth_book"):
			given = _mouth_account(witness.mouth_book,recipient_id,J,id+" "+form)
		var spent: float = given.get(f.get_instance_id(), 0.0)
		for body_id: int in given:
			var total: float = given[body_id]
			t.check(is_finite(total) and total >= 0.0 and total <= J + 0.001,
				"%s %s body %d impulse %.3f exceeds budget %.3f" % [id, form, body_id, total, J])
		if fold_wall:
			t.check(told.get("pressure")==recipient_id and told.get("paid_off")==f and told.get("folded")==recipient_id
				and given.has(recipient_id) and float(given[recipient_id])>0.0,"one paid Wall carried the struck rival")
		elif advancing and id=="left_behind":
			t.check(told.has("solid") and told.get("gate")==recipient_id and told.get("paid_off")==f and told.get("pressure")==recipient_id,
				"the risen slab itself shoved this rival")
		elif advancing:
			var limb := told.get("rock_hit" if id=="seam_roots" else "levered") as VoxelPart
			t.check(told.has("crack") and is_instance_valid(limb) and limb.fighter==f and told.get("paid_off")==f,
					id+" advancing Wall met this rival")
		var opened := _open_cells(f) - open_before
		if opened > 0:
			torn["opened cells %d" % opened] = true
		print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, robe %s, blood %.0f, %.2f ms/step, %s" % [id, form, spent, J, fast, most, torn.keys(), f.blood, (Time.get_ticks_usec() - t0) / 1000.0 / n, told.keys()])
		t.check(f.alive, "%s %s: he lives" % [id, form])
		if form != "imbue":
			if not witness.is_empty():
				t.check(witness.affected and witness.struck.has(witness.target) and witness.landed,
					"%s %s affected this opponent and landed its own blow" % [id, form])
			if id=="rebel_plate" and form in ["wall","rune"]:
				t.check(told.has("pin") and told.has("rap_point") and told.has("tap") and not told.has("spring_jammed"),
					form+" can land a follow-up on a low shin in an open lane")
			if id=="steel_disc" and form=="beam":
				t.check(told.get("paid_off")==f and told.get("pressure")==recipient_id and _tow_kick(told),id+" beam paid one capped body bank")
			if id == "fog_troupe":
				t.check(told.get("pressure") == recipient_id and told.get("paid_off") == f and told.get("scale_hit") == 1.0,
					"the paid illusion hit recoils on this receiver at unchanged scale")
			if id == "cloud_pipe" and form in ["bolt", "beam", "rune"]:
				t.check(told.has("exit") and told.has("smoke") and told.get("pressure") == recipient_id and told.get("paid_off") == f,
					"one open mouth reaches the actual receiver")
			if fold_wall:
				var reach := Tuning.f("combo.displace.m")
				if t.check(crossing.has("from") and crossing.has("to") and told.has("step_to"),"both ends of the live fold"):
					var goal: Vector3 = told.step_to
					var travel := (Vector3(crossing.to)-Vector3(crossing.from)).slide(UP)
					var miss := (Vector3(crossing.to)-goal).slide(UP).length()
					t.check(fast>0.7 and travel.length()>reach*0.8 and miss<0.05 and travel.dot(goal-Vector3(crossing.from))>0.0,"Stride Fold moved the struck body to the announced exit")
			else:
				t.check(fast > 0.7, "%s %s moves him: %.1f m/s" % [id, form, fast])
			# (a light blow on a whole robe is the robe's to take: then it is the robe that must show it)
			t.check(most > 0 or not torn.is_empty(), "%s %s takes matter: %d voxels, robe %s" % [id, form, most, torn.keys()])
		else:
			t.check(told.keys().any(func(k): return k in COAT_ANSWERS), "%s: the coat answers the blow" % id)
	await Kit.close(self, m)


func _tow_kick(marks: Dictionary) -> bool:
	if not marks.get("body_bank") is Vector3:
		return false
	var kick: Vector3 = marks.body_bank
	return kick.is_finite() and kick.length()>0.05 and kick.length()<=Tuning.f("combo.max_push")+0.001


## Both seats draw their own spell. The open lane and the rival's paid water Bolt
## are identical across these sleeves. Neither hand injects a queued impact.
func _live_clasp(id: String,replay := false) -> void:
	var opts := {"pairs_both_seats":true,"foe":"still"}
	var order: String = GlyphBank.school_of(BOOK[id][0])+"+"+GlyphBank.school_of(BOOK[id][1])
	if id in ["volatile","patchwork"]:
		opts["seed"] = int(call("brass_seed",order,"water","imbue"))
	var m := await lab_match(BOOK[id],opts)
	await lane(m,4.9,5.93)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	for wearer: Fighter in [me,f]:
		var cells := wearer.armor_cells(wearer.by_name.keys())
		t.check(is_zero_approx(wearer.armor_weight()) and cells.all==0 and cells.on==0,id+" two unarmored wizards")
	if id=="ceiling_drop":
		# The clutter fixture already stocks the lane. Never stack a second box at the same point.
		var bench := _approach_stock(m.court,foot_of(me),Vector3.RIGHT)
		t.check(is_instance_valid(bench) and not bench.broken,id+" Imbue loose bench")
		await Kit.steps(self,2)
	elif id in ["lucky_prop","spinning_prop","twin_fall"]:
		for wearer: Fighter in [me,f]:
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.43,0.62,0.46)
			var b := Breakable.make(m.court,"ac_low_wall","wood",foot_of(wearer)+Vector3.BACK*1.17,0.0,shape,UP*0.36,[],{},false,0.31)
			b.has_chunk_model = false
			t.check(is_instance_valid(b) and not b.broken,"loose wood before the paid draw")
		await Kit.steps(self,2)
	if id in ["lucky_prop","spinning_prop"]:
		call("prop_draw_seed",m,order,"arcane" if id=="lucky_prop" else "fire","imbue")
	elif id in ["orb_wheel","light_lot"]:
		call("wheel_seed",m,order,"space" if id=="orb_wheel" else "time","imbue")
	elif id in ["prismatic_chain","charged_lots"]:
		call("volta_seed",m,order,"alchemy","imbue")
	elif id in ["scrap_lots","pilgrim_iron"]:
		call("scrap_seed",m,order,"nature" if id=="scrap_lots" else "alchemy","imbue")
	elif id in ["spectrum_lot","white_blink"]:
		call("spectrum_seed",m,order,"alchemy","imbue")
	elif id in ["soil_lot","running_lot"]:
		call("soil_seed",m,order,"light" if id=="soil_lot" else "nature","imbue")
	elif id in ["mind_lot","view_lot"]:
		call("mind_seed",m,order,"light" if id=="mind_lot" else "psychic","imbue")
	elif id in ["tone_lot","last_crash"]:
		call("tone_seed",m,order,"sound","imbue")
	var w := _watch_sweep(pairs_of(m),m.casters[0],f,id,"imbue")
	var c := await cast_pair(m,BOOK[id],"imbue",f.torso.global_position,0.16)
	if not _paid_sweep(w,m.casters[0],c,id+" Imbue") or not t.check(is_instance_valid(c) and c.ev.stroke!=null and c.spec.form=="imbue" and c.source==me and c.ev.caster==m.wizard(0) and c.ev.mana_before>c.ev.mana_after and c.ev.get_meta(&"unique_pair",-1)==c.cast_id and c.home.room.spent(c.ev),id+" one real sleeve"):
		await Kit.close(self,m)
		return
	var notes: Dictionary = c.told
	var given: Dictionary = c._given
	var cap: float = c.budget
	var answer_ids := []
	var discarded := []
	if replay:
		c.body_affected.connect(func(who: Fighter):answer_ids.append(who.get_instance_id()))
	if id in ["prismatic_chain","charged_lots","scrap_lots","pilgrim_iron","spectrum_lot","white_blink","soil_lot","running_lot","mind_lot","view_lot","tone_lot","last_crash"]:
		var native: String = {"prismatic_chain":"lightning+alchemy","charged_lots":"alchemy+lightning",
			"scrap_lots":"metal+nature","pilgrim_iron":"alchemy+metal",
			"spectrum_lot":"light+alchemy","white_blink":"alchemy+light",
			"soil_lot":"nature+light","running_lot":"nature+nature",
			"mind_lot":"psychic+light","view_lot":"psychic+psychic","tone_lot":"sound+sound","last_crash":"sound+sound"}[id]
		t.check(c.ticket.origin==order and c.ticket.form=="imbue" and c.ticket.payer==me.get_instance_id() and c.ticket.serial==c.cast_id and c.ticket.tickets.size()==1 and c.ticket.tickets[0].order==native,id+" native ticket on the paid cloak")
		c.body_affected.connect(func(who: Fighter):
			if who!=f or c.plays.size()!=1:
				return
			var child: Node = c.plays.front()
			if is_instance_valid(child) and child.source==me and child.get_parent()==c and child.ev!=c.ev and child.ev.caster==c.ev.caster and child.spec==child.ev.spec and child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.get_meta(&"rolled_receipt","")==order and child.spec.subject+"+"+child.spec.payload==native and is_same(child._given,given):
				discarded.append(child.get_instance_id()))
	# Clay carries water and puts out a shoulder pet before it can
	# retaliate. A dry, paid Earth Bolt exercises the return path.
	var dry := id in ["ash_newt","hearth_hound","firewild"]
	var challenge := "earth+alchemy" if dry else "water+alchemy"
	var received := []
	var returned := []
	m.court.hits.landed.connect(func(h: HitEvent,body: Fighter,part: VoxelPart,res: Dictionary) -> void:
		if not is_instance_valid(part) or part.fighter!=body or not h.point.is_finite() or h.momentum()<=0.0 or res.is_empty() or res.get("blocked",false) or res.get("stopped",false) or res.get("cocoon",false) or res.get("clot",false) or res.get("deflected",false):
			return
		if body==me and h.caster_id==f.slot and h.get_meta(&"pair","")==challenge:
			received.append(part.part_name)
		if body==f and h.caster_id==me.slot and h.get_meta(&"pair","")==order:
			returned.append(part.part_name))
	_arc_stance(f,foot_of(me)+Vector3.RIGHT*1.86)
	await Kit.steps(self,9)
	if not t.check(is_instance_valid(c) and (int(c.coat.get("left",0))>0 if id=="firewild" else c.coat>0.0) and not notes.has("shed") and not w.affected and w.struck.is_empty() and received.is_empty() and returned.is_empty(),id+" inert before the rival releases"):
		await Kit.close(self,m)
		return
	var rival: Caster = m.casters[1]
	var before: int = rival.events.size()
	await rival_casts(m,BOOK["fossil" if dry else "clay"])
	var paid: Array = rival.events.slice(before).filter(func(e: CastEvent):return e.mana_before>e.mana_after or e.blood_debt>0.0)
	t.check(paid.size()==1 and paid[0].caster==m.wizard(1) and paid[0].stroke!=null and paid[0].spec.subject+"+"+paid[0].spec.payload==challenge and paid[0].spec.form=="bolt" and paid[0].has_meta(&"unique_pair"),id+" one paid rival Bolt")
	var answered := await until(3*HZ,func():return not received.is_empty() and not returned.is_empty() and w.landed and w.affected)
	var uid := f.get_instance_id()
	if id=="spark_skip" and not replay:
		# The return contact lands one physics step before the wound receipt.
		t.check(await until(ceili(HZ*0.21),func():return notes.get("limp",0)==uid),id+" imbue catches the real attacker's step")
	if not replay:
		print("WAVE_SLEEVE ",id," received=",received," return=",returned," notes=",notes.keys()," debit=",given.get(uid,0.0))
	t.check(f.alive and me.alive and answered and w.struck.has(uid) and notes.has("shed") and notes.get("paid_off")==f and notes.get("pressure")==uid and (notes.get("returned")==f if id=="light_puppet" else notes.get("returned")==uid),id+" the attacking hand received the live reply")
	t.check(cap>0.0 and is_finite(cap) and float(given.get(uid,0.0))>0.0,id+" actual impulse recorded for the attacker")
	for body_id: int in given:
		var used: float = given[body_id]
		t.check(is_finite(used) and used>=0.0 and used<=cap+0.001,id+" per-target budget")
	if id in ["prismatic_chain","charged_lots","scrap_lots","pilgrim_iron","spectrum_lot","white_blink","soil_lot","running_lot","mind_lot","view_lot","tone_lot","last_crash"]:
		t.check(discarded.size()==1 and not returned.is_empty(),id+" the paid sleeve and its one quoted native child answered together")
	if replay:
		t.check(not is_instance_valid(c) or (int(c.coat.get("left",0))==0 if id=="firewild" else c.coat<=0.0),id+" the first paid hit spent the sleeve")
		await Kit.steps(self,HZ/2)
		if id=="hedge_charge":
			# His first reply plants physical cover in the replay lane.
			# Wait out its normal lifetime before asking for a second Bolt.
			var span := ceili((float(Tuning.value("lab.hedge_charge").leaf_s)+0.2)*HZ)
			await Kit.steps(self,span)
		if id=="tidal_joint":
			# The first contact can restrain the attacking hand. Wait for it to be released.
			t.check(await until(HZ*2,func():return not m.inputs[1].held_from("draw")),"attacker can draw again after the joint releases")
		var n := received.size()
		var count := rival.events.size()
		_arc_stance(f,foot_of(me)+Vector3.RIGHT*2.68)
		await Kit.steps(self,12)
		await rival_casts(m,BOOK["clay"])
		var again := rival.events.slice(count).filter(func(e: CastEvent):return e.mana_before>e.mana_after or e.blood_debt>0.0)
		t.check(again.size()==1 and again[0].caster==m.wizard(1) and again[0].stroke!=null and again[0].spec.subject=="water" and again[0].spec.payload=="alchemy" and again[0].spec.form=="bolt" and again[0].has_meta(&"unique_pair") and again[0].get_meta(&"unique_pair")!=paid[0].get_meta(&"unique_pair"),id+" the same attacker paid for another Bolt")
		t.check(await until(2*HZ,func():return received.size()>n),id+" the second release really struck the defending wizard")
		await Kit.steps(self,HZ)
		t.check(answer_ids==[uid],id+" a spent sleeve cannot answer a second blow")
	await Kit.close(self,m)


func _room_for_ending(_id: String,_form: String) -> CreatureDirector:
	return await room("alchemy_toad")


## The same on a beast that walks. What is laid on the floor is laid where it stands.
func forms_on_a_beast(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		for form: String in Pairs.forms_of(BOOK[id]):
			if form in ["bolt", "imbue"]:      # (the Bolt has its own tests; a Mantle answers whoever strikes its owner)
				continue
			var d := await _room_for_ending(id,form)
			var a: Creature = d.active[0]
			var way := (d.player() - a.pos()).slide(UP).normalized()
			var gap := 2.4 if form in ["nova", "burst"] else 5.0
			if id=="unwatched" and form in ["beam","wall"]:
				# On the five-metre line the solid stool reaches cover first.
				# Use the open approach already used by the radial launches.
				gap = 2.4
			if id=="recall" and form=="burst":
				# Allow the living toad its approach during the stroke and exit chime.
				gap = float(Tuning.value("lab.recall").blast_m)+0.64
			if (id in ["retriever","hearth_hound"] and form=="nova") or (id=="whistling_draw" and form=="nova") or (id in ["locked_fold","mockingbird","mender","shuffle_pack","flanker","painted_hand"] and form=="burst"):
				# Give the charging hull or the diving bird a clear approach.
				gap = 3.55
			if id in ["late_double","green_hour","feather_clock","hanging_drops","arc_cage","lodestone_hour","rust_hour","wound_siphon"] and form=="burst":
				# Give the straight pellets the same open approach as the other airborne fans.
				gap = 3.55
			if id=="graft" and form=="raise":
				gap = 8.0
			if id=="root_gate" and form=="raise":
				# The first full circle sweeps at the caster's feet.
				_arc_stance(d.wizard.f,a.pos().slide(UP)+way*2.56)
			elif id=="sunstrip" and form=="nova":
				# A low growth can reach only a nearby shin, even inside the ring.
				_arc_stance(d.wizard.f,a.pos().slide(UP)+way*1.12)
			elif id=="tremor" and form in ["burst","nova"]:
				# Step off the straight approach. Move the planted foot targets
				# with the wizard, leaving the actual toad free to approach.
				var stand := a.pos().slide(UP) + way.rotated(UP,1.25) * 2.76
				_arc_stance(d.wizard.f,stand)
			else:
				d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * gap, true)
			await Kit.steps(self, 20)
			if id=="live_conductor" and form=="burst":
				# The short Burst stance moves past the stock at the room entrance.
				var origin: Vector3 = d.wizard.f.torso.global_position
				_conductor_dish(d.yard,origin,(a.pos()-origin).slide(UP).normalized())
				await Kit.steps(self,3)
			if id=="freight_gate" and form=="rune":
				# Leave a real portable bench by the caster, clear of the rune.
				_approach_stock(d.yard,foot_of(d.wizard.f),-way)
				await Kit.steps(self,3)
			# These two forms fire on release. Keep any misread Bolt at
			# the tip for draw_until to discard, as in the Academy.
			if form in ["nova", "burst"]:
				d.caster.draw_then_aim = true
			var cells: int = a.visual.cell_count()
			var target := a.get_instance_id()
			var witness := _watch_sweep(pairs_in(d), d.caster, a, id, form)
			var c := await cast_at(d, a, BOOK[id], form)
			var correct: bool = t.check(is_instance_valid(c) and c.spec.form == form and c.ev.stroke != null
					and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1]),
					"%s %s in a creature's room" % [id, form])
			if correct and not witness.is_empty():
				if _paid_sweep(witness, d.caster, c, id + " " + form):
					if id=="graft" and form=="raise":
						await _graft_guard(c, a, witness, "BEAST-FORM")
						await shut(d)
						continue
					if id=="stargrains" and form=="raise":
						await _grain_guard(c, a, witness, "BEAST-FORM")
						await shut(d)
						continue
					var marks: Dictionary = c.told
					var landed := await _await_sweep_loss(witness, 5 * HZ)
					t.check(landed, "%s %s takes matter off the toad with its own contact: %s" % [id, form, marks.keys()])
					if id == "pinweight":
						t.check(marks.has("pinned"),form+" pins the wounded creature")
					if id=="steel_disc" and form=="beam" and landed:
						# Tissue acceptance is delivered on the following physics step.
						await until(ceili(HZ*0.21),func():return marks.has("body_bank"))
						t.check(marks.get("pressure")==witness.target and _tow_kick(marks),id+" beam received its own capped body bank")
					var report := marks.keys()
					if id=="falling_lot" and form=="wall":
						var observed: Dictionary = witness.mouth_book
						var found := false
						for native: Dictionary in observed.actors.values():
							if native.paid:
								var debit := float(native.debit.get(witness.target,0.0))
								if is_finite(debit) and debit>0.0 and debit<=native.budget+0.001:
									found = true
									for event_name: String in native.confirmed:
										if event_name not in report:
											report.append(event_name)
								print("COLUMN_RECEIPT ",id," ",form," native=",debit," cap=",native.budget," target=",witness.target)
						t.check(not observed.invalid and found and marks.get("pressure")==witness.target and landed,id+" "+form+" paid column on this creature")
					print("BEAST-FORM %-12s %-6s cells %d, %s" % [id, form, witness.lost, report])
			elif correct:
				var told: Dictionary = c.told
				# A killing blow can free the toad before the first poll.
				# Never close over a freed Node or credit an unrelated death.
				var struck: Dictionary = c.struck
				var lost := await until(5 * HZ, func() -> bool:
					var body := instance_from_id(target) as Creature
					if not is_instance_valid(body) or not body.alive:
						return struck.has(target)
					return body.visual.cell_count() < cells)
				t.check(lost, "%s %s takes matter off the toad: %s" % [id, form, told.keys()])
				print("BEAST-FORM %-12s %-6s cells %d, %s" % [id, form, cells - (a.visual.cell_count() if is_instance_valid(a) and a.alive else 0), told.keys()])
			if form == "beam":
				d.yard.caster.unpress(d.yard.caster.wand_hand())
			await shut(d)


## A Graft raised in front of the caster grows one breakable trunk.
## The hostile bolt must make its first real contact with that wood.
func _graft_guard(c: Node, enemy: Fighter, witness: Dictionary, label: String) -> void:
	if not t.check(c.ev.stroke!=null and c.ev.mana_before>c.ev.mana_after and c.stand.trees.size()==1
			and witness.release==c.get_instance_id(), "graft raise one paid graft planted"):
		return
	var cost: float = c.ev.mana_before-c.ev.mana_after
	var tree: Dictionary = c.stand.trees[0]
	if not t.check(await until(HZ,func():return is_instance_valid(tree.body) and tree.rise>=0.95),
			"graft raise the physical trunk has risen"):
		return
	var trunk: Breakable = tree.body
	var trunk_id := trunk.get_instance_id()
	var start := enemy.torso.global_position
	var defended: Vector3 = c.source.torso.global_position
	var direction := start.direction_to(defended)
	var contacts := []
	var bolt: SolidPieces.Piece = c.court.solid.spawn({"caster":enemy,"pos":start+direction*0.63,
		"vel":direction*16.0,"g":0.0,"form":"bolt","school":"earth","mass_kg":0.22,
		"on_contact":func(p: SolidPieces.Piece,info: Dictionary) -> void:
			if info.first:
				# Static Breakable damage is queued on the struck prop.
				# info.J belongs to fighters and loose rigid bodies only.
				var key := "%d|%d" % [p.cast,trunk_id]
				var queued: Dictionary = c.court.solid._brk.get(key,{})
				var exact: bool = info.get("collider")==trunk and queued.get("b")==trunk and queued.get("at")==info.at
				var delivered := float(queued.get("best",0.0))
				contacts.append([p.id,exact,info.at,delivered,info.body])})
	var launch := bolt.pos
	if not t.check(await until(HZ,func():return not contacts.is_empty()),"graft raise a real projectile reached the barrier"):
		return
	var hit: Array = contacts[0]
	var path := launch.distance_to(hit[2])
	var cap := SpellContact.cast_cap(bolt.cls,bolt.p0)
	t.check(hit[0]==bolt.id and hit[1] and not hit[4] and hit[3]>0.0 and hit[3]<=cap+0.0001 and path>0.05
			and path<launch.distance_to(defended) and bolt.caster==enemy and not bolt.ward_hit,
			"graft raise the incoming shot hit this trunk before the caster: "+str(hit))
	t.check(not witness.affected and witness.struck.is_empty() and c.shoots.is_empty(),
			"graft raise the trunk grants no free attack")
	print("%s %-12s %-6s cover cost=%.3f bolt=%d owner=%d trunk=%d travel=%.5f J=%.5f cap=%.5f" %
			[label,"graft","raise",cost,bolt.id,enemy.get_instance_id(),trunk_id,path,hit[3],cap])


## A raised knot only turns incoming bolts. Measure the surviving
## hostile projectile under live physics, with the same payment witness.
func _grain_guard(c: Node, enemy: Fighter, witness: Dictionary, label: String) -> void:
	var notes: Dictionary = c.told
	if not t.check(c.ev.stroke!=null and c.ev.mana_before>c.ev.mana_after and c.birds.size()==1
			and notes.get("shield")==c.birds[0].get_instance_id(), "one paid defensive constellation"):
		return
	var cost: float = c.ev.mana_before-c.ev.mana_after
	var cap: float = float(c.cfg.max_rad)*0.39
	var center: Vector3 = c.source.torso.global_position+UP*0.133
	var start := enemy.torso.global_position+UP*0.16
	var axis := start.direction_to(center)
	var aim := center+axis.cross(UP)*0.41
	var velocity := start.direction_to(aim)*12.7
	var bolt: SolidPieces.Piece = c.court.solid.spawn({"caster":enemy, "pos":start+axis*0.79,
		"vel":velocity, "g":0.0, "form":"bolt", "school":"earth", "mass_kg":0.22})
	var launch := bolt.pos
	var turned := await until(HZ, func(): return notes.get("bent",-1)==bolt.id or not bolt.in_flight())
	var angle := velocity.angle_to(bolt.vel)
	var spent := float(bolt.get_meta(&"ord_grain_guard",0.0))
	t.check(turned and notes.get("bent",-1)==bolt.id and not launch.is_equal_approx(bolt.pos)
			and angle>0.001 and angle<=spent+0.0001 and spent<=cap+0.0001, "the live knot turns this incoming bolt within its defensive limit")
	t.check(bolt.caster==enemy and bolt.in_flight() and not bolt.ward_hit and bolt.vel.dot(center-bolt.pos)>0.0
			and is_equal_approx(bolt.vel.length(),velocity.length()), "the bolt remains an incoming threat at its original speed")
	t.check(not witness.affected and witness.struck.is_empty() and not notes.has("bite"), "the guard grants no attack")
	print("%s %-12s %-6s shield cost=%.3f bolt=%d owner=%d turn=%.6f spent=%.6f cap=%.6f" %
			[label, "stargrains", "raise", cost, bolt.id, enemy.get_instance_id(), angle, spent, cap])


func _conductor_dish(court: Courtyard,a: Vector3,d: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.18,0.21,0.21)
	var spot := a+d*1.34+d.cross(UP)*0.19
	var b := Breakable.make(court,"ac_low_wall","iron",spot,0.0,box,Vector3.ZERO,[],{},false,0.31)
	b.has_chunk_model = false
	return b


## A single real carrier in the approach lane. Nearby loose pieces would
## otherwise take the same slot or obstruct the charged furniture.
func _approach_stock(yard: Courtyard, at: Vector3, axis: Vector3) -> Breakable:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	for i in 120:
		var item := Stock.nearest(yard,at+UP,false)
		if item.is_empty() or float(item.d)>6.0:
			break
		if not Stock.take(item):
			break
	var pos := at.slide(UP)+axis*0.85+axis.cross(UP)*0.64
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var bench := Breakable.make(yard,"ac_low_wall","wood",pos,0.0,shape,UP*0.36,[],{},false,0.31)
	bench.has_chunk_model = false
	return bench


## And from the other seat, at a player.
func from_the_other_seat(ids: Array) -> void:
	for id: String in ids if ONLY == "" else [ONLY]:
		var m := await plain({"book": wide()})
		await lane(m, 5.0 if id == "cross_gust" else 6.0, 5.93 if id in ["patchwork","steered_prop","shiver","fish"] else (5.0 if id in OPEN_GATE_LANE or id in ["false_gate","recall","material_swap","implosion","plate_pass","ear_boom","rim_vine"] else 2.6))
		if id in ["borrowed_coat","lane_spinner"] or id=="steered_prop":
			_approach_stock(m.court,foot_of(m.wizard(1).f),Vector3.LEFT)
			await Kit.steps(self,2)
		var me := m.wizard(0).f
		var c := await rival_casts(m, BOOK[id])
		if t.check(c != null, "%s from the other seat" % id):
			var told: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return told.has("paid_off")), "%s reaches me: %s" % [id, told.keys()])
			t.check(me.alive, "and I live")
		await Kit.close(self, m)


func noisy_bolts(batch: Array) -> void:
	# The form sweeps use practised hands. These are independent first
	# attempts in fresh duels, without reading ahead or replacing a stroke.
	for id: String in batch:
		var symbols: Array = BOOK[id]
		var payload := GlyphBank.school_of(symbols[-1])
		for i in 3:
			var m := await _pair_match(id)
			await lane(m, 6.0)
			var seed_id := 12 + i * 12
			var pen := Guide.GuidePen.new(seed_id)
			var tilt: float = [0.0, -4.0, 7.0][i]
			pen.direction = Picker.flick(symbols[-1]).rotated(deg_to_rad(tilt))
			var noise := 0.16 + 0.12 * i
			var path := pen.draw({"symbols": symbols, "ending": "bolt", "size": 0.21 + 0.02 * i,
				"speed": 1.12 + 0.12 * i, "noise": noise, "comma_s": 0.55, "events": true, "hz": HZ,
				"screen": get_viewport().get_visible_rect().size})
			var ci := m.court.caster
			await draw(m.court, path, ci.wand_hand())
			if ci.charged():
				await tap(m.court, ci.wand_hand())
			var ev: CastEvent = m.casters[0].last_event
			var u := pairs_of(m)
			var cast: Variant = u.last if is_instance_valid(u) else null
			var got := "none"
			if ev != null and ev.spec != null:
				got = "%s+%s/%s" % [ev.spec.subject, ev.spec.payload, ev.spec.form]
			var ok: bool = ev != null and ev.stroke != null and ev.spec != null and ev.spec.subject == GlyphBank.school_of(symbols[0]) \
				and ev.spec.payload == payload and ev.spec.form == "bolt" and (ev.mana_before > ev.mana_after or ev.blood_debt > 0.0) \
				and is_instance_valid(cast) and cast.ev == ev
			var trial := "%s seed=%d noise=%.2f tilt=%.0f got=%s" % [id, seed_id, noise, tilt, got]
			print("PAIR_FIRST_TRY %s launched=%s" % [trial, ok])
			t.check(ok, "first pass must release the paid pair, " + trial)
			await Kit.close(self, m)


## Drop all colours and project the actual voxels against the same image
## plane. Equal silhouettes cannot pass merely by using different palettes.
func distinct_walls(batch: Array) -> void:
	var masks := {}
	for id: String in batch:
		var m := await _pair_match(id)
		# Off-axis introductions need a clear landing outside the column row.
		# Both paid carriers need room for the solid gate, clear of the low bell.
		var handheld_gate := id in ["iron_guard","lamp_guard"]
		var moving_stock := id in ["unwatched","evil_eye","dance","prop_blast"]
		var patrol := id in ["ash_newt","hearth_hound"]
		await lane(m, 7.0, 5.93 if handheld_gate or moving_stock or patrol or id in ["hedge_charge","firewild"] else (5.0 if id in ["wyrm","size_thief","skater","retriever","mantis","iron_beetle","locked_fold","juggler","fish","mender","shuffle_pack","flanker","gullet","blink_beast"] else 2.6))
		var stock_id := 0
		var starts := []
		if id in ["borrowed_coat","lane_spinner","junk_heap"] or moving_stock:
			var here := foot_of(m.wizard(0).f)
			if id=="dance":
				# This wall takes timber only on a crossing. Place the loose
				# stool beside the future wave, outside the aiming line.
				here = foot_of(m.wizard(1).f)-Vector3.RIGHT*2.85
			var seat := _approach_stock(m.court,here,Vector3.RIGHT)
			stock_id = seat.get_instance_id()
			await Kit.steps(self,2)
			if moving_stock:
				t.check(is_instance_valid(seat) and not seat.broken and seat.kind=="wood" and seat.collision_layer!=0,id+" real loose timber before drawing")
				pairs_of(m).said.connect(func(actor: Node,event: String) -> void:
					if event=="woke" and actor.spec.form=="wall":
						starts.append([actor.cast_id,actor.told.woke]))
		var centre := m.wizard(1).f.torso.global_position.slide(UP) - Vector3.RIGHT * 2.0
		if id=="hedge_charge":
			# The camera and the ordinary wizard use a real shrub. Keep the
			# planting site clear of the bell and take the stock off the lane.
			var where := foot_of(m.wizard(0).f)+Vector3(0.77,0.0,-1.32)
			var space := m.court.get_world_3d().direct_space_state
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(where+UP*0.46,where-UP*0.37,VoxelPart.LAYER_WORLD))
			if t.check(not floor_hit.is_empty() and floor_hit.normal.y>0.90,"a supported bed for the hedge"):
				var shrub_box := BoxShape3D.new()
				shrub_box.size = Vector3(2.6,2.4,0.85)*0.41
				var centre_offset := UP*(0.012+shrub_box.size.y*0.5)
				var bush := Breakable.make(m.court,"hedge","wood",floor_hit.position,0.0,shrub_box,centre_offset,[],{},false,0.71)
				bush.has_chunk_model = false
				bush.visual = preload("res://scripts/ordan/maps/relic_models.gd").dress(bush,"hedge")
				bush.visual.scale = Vector3.ONE*0.41
				bush.visual.position = UP*0.012
				bush.local_box = AABB(centre_offset-shrub_box.size*0.5,shrub_box.size)
				stock_id = bush.get_instance_id()
				await Kit.steps(self,3)
				var offered := preload("res://scripts/duel/pairs/hedge_charge.gd").supply(m.court,m.wizard(0).f.torso.global_position)
				t.check(offered.get("body")==bush and offered.get("living",false),"a reachable living hedge before the draw")
		if id=="iron_guard":
			# The silhouette suite has no per-actor lane builder.
			# Offer real iron away from the intended wall footprint.
			var from := m.wizard(0).f.torso.global_position
			var axis := (centre-from).slide(UP).normalized()
			var plate_at := (from+axis*0.39-axis.cross(UP)*0.82).slide(UP)+UP*0.105
			var plate_shape := BoxShape3D.new()
			plate_shape.size = Vector3(0.18,0.21,0.21)
			var dish := Breakable.make(m.court,"ac_low_wall","iron",plate_at,0.0,plate_shape,Vector3.ZERO,[],{},false,0.31)
			dish.has_chunk_model = false
			stock_id = dish.get_instance_id()
			await Kit.steps(self,3)
			t.check(is_instance_valid(dish) and not dish.broken,"a loose iron carrier for the gate")
			var iron := preload("res://scripts/duel/pairs/iron_guard.gd").stock(m.court,from)
			t.check(iron.get("body")==dish,"the visible plate is available before drawing")
		if id=="lamp_guard":
			# The silhouette suite does not inherit the per-cast clutter kit.
			var socket := BoxShape3D.new()
			socket.size = Vector3(0.43,0.62,0.46)
			var pos := foot_of(m.wizard(0).f)+Vector3.BACK*1.17
			var lamp := Breakable.make(m.court,"ac_low_wall","wood",pos,0.0,socket,UP*0.36,[],{},false,0.31)
			lamp.has_chunk_model = false
			lamp.set_meta(&"ord_lantern",true)
			stock_id = lamp.get_instance_id()
			await Kit.steps(self,3)
			t.check(is_instance_valid(lamp) and not lamp.broken,"a real lit fixture for the gate")
			var lit := preload("res://scripts/duel/pairs/lamp_guard.gd").stock(m.court,m.wizard(0).f.torso.global_position)
			t.check(lit.get("body")==lamp,"the light is visible before drawing")
		if id=="live_conductor":
			var origin: Vector3 = m.wizard(0).f.torso.global_position
			_conductor_dish(m.court,origin,(centre-origin).slide(UP).normalized())
			await Kit.steps(self,3)
		var c := await cast_pair(m, BOOK[id], "wall", centre)
		if handheld_gate and t.check(is_instance_valid(c),id+" wall was cast"):
			var consumed := "suit" if id=="iron_guard" else "fixture"
			t.check(c.told.get(consumed)==stock_id and c.told.has("barricade"),id+" raised its own stock, saw "+str(c.told.keys()))
		await Kit.steps(self, 42)
		if moving_stock and t.check(is_instance_valid(c),id+" paid stock carrier survived"):
			if id in ["evil_eye","unwatched"]:
				t.check(stock_id>0 and starts.has([c.cast_id,stock_id]) and c.told.has("stock"),id+" the marked timber actually woke, saw "+str(c.told.keys()))
				t.check(c.told.has("caught_eye" if id=="evil_eye" else "quarry"),id+" registered its actual viewer")
			elif id=="prop_blast":
				t.check(stock_id>0 and c.prop.get("id",0)==stock_id and c.told.has("lifted") and c.told.has("barricade")
					and is_instance_valid(c.gate) and c.gate.is_inside_tree() and not c.gate.broken and c.gate.collision_layer!=0
					and c.gate.get_meta(&"awake_wall",false) and c.gate.global_position.is_equal_approx(c.told.barricade),"the selected timber made the standing sound wall")
			elif id=="dance":
				var held_piece := instance_from_id(stock_id) as Breakable
				t.check(c.told.has("installed") and not c.sites.is_empty() and c.spent.is_empty() and is_instance_valid(held_piece)
					and not held_piece.broken and held_piece.collision_layer!=0,"the armed beat leaves loose wood in place until an actual crossing")
		if patrol and is_instance_valid(c):
			var creature_id := int(c.told.get("appeared",0))
			var walker: Node3D = instance_from_id(creature_id) as Node3D if creature_id>0 and is_instance_id_valid(creature_id) else null
			t.check(is_instance_valid(walker) and walker in c.pets and walker.is_inside_tree() and not walker.dead
				and is_instance_valid(walker.hull) and not walker.hull.disabled,id+" the patrol is a live physical body")
		if id=="hedge_charge" and is_instance_valid(c):
			t.check(stock_id!=0 and c.told.get("timber")==stock_id and c.prop.get("id")==stock_id and c.living and c.told.get("plant",false),"the selected living plant paid for this wall")
			t.check(c.told.has("barricade") and not c.told.has("occupied") and is_instance_valid(c.gate)
					and c.gate.is_inside_tree() and not c.gate.broken and c.gate.kind=="wood" and c.gate.collision_layer!=0
					and c.gate.get_meta(&"awake_wall",false) and c.gate.global_position.is_equal_approx(c.told.barricade),"a standing solid hedge at the paid site")
		if id=="iron_guard" and is_instance_valid(c):
			t.check(c.told.has("suit") and c.told.has("barricade") and is_instance_valid(c.gate),"the paid iron gate exists before sampling")
		if id=="lamp_guard" and is_instance_valid(c):
			t.check(c.told.has("fixture") and c.told.has("barricade") and is_instance_valid(c.gate),"the paid lit gate exists before sampling")
		if id=="junk_heap" and is_instance_valid(c):
			t.check(c.told.has("woke") and c.told.get("weight",0.0)>0.0, id+" wall has a real carrier")
		if not t.check(is_instance_valid(c) and c.spec.form == "wall", id + " wall is standing"):
			await Kit.close(self, m)
			continue
		var cubes := []
		if id=="firewild":
			# The hedge is drawn by GrowthArt in the normal viewport. The
			# headless engine omits its visual child, not its living graph.
			var roots: Node3D = c.roots
			if t.check(is_instance_valid(roots) and roots.get_parent()==c and not roots.pos.is_empty() and roots.omit==c.source,"a real growing Firewild hedge"):
				var renderer := preload("res://scripts/duel/pairs/growth_art.gd").new()
				renderer.growth = roots
				for joint: int in roots.pos.size():
					renderer._bark(cubes,joint)
				renderer.free()
		else:
			c.paint(cubes)
		if id == "freefall":
			# The torn mouths are drawn by the card (PassageArt), which the headless engine omits: their own blocks, where they stand.
			for torn: Node3D in c.holes:
				for upper in 2:
					cubes.append_array(preload("res://scripts/duel/passage_art.gd").blocks(torn._slot, torn.r, upper == 1, torn.far() if upper == 1 else torn.at))
		if id=="dark_adapt":
			# Its band is drawn by the sun itself, which has no picture in the headless engine.
			for sun: Node3D in c.suns:
				sun._edge(cubes,sun.across,0.0,1.0,0.0)
		if id in ["left_behind", "false_cover"]:
			# The real stone face is a separate Breakable mesh. Reuse its
			# exact local cubes and pose alongside the cast's painted copies.
			var slab: Breakable = c.slab
			if t.check(is_instance_valid(slab) and slab.is_inside_tree() and not slab.broken
					and c.told.get("solid")==slab.pid, id+" has its own intact stone panel"):
				var stone := []
				c._face(stone, Vector3.ZERO, Vector3.RIGHT, true)
				for block: Array in stone:
					block[0] = slab.to_global(block[0])
					cubes.append(block)
		if id == "lane_spinner":
			# Whole tables (WholeMover), not painted blocks: their own solids, where they stand.
			t.check(c.coins.size() == 3, "three things stand in the row, %d" % c.coins.size())
			for coin: Node in c.coins:
				for shape: CollisionShape3D in coin.h.b.find_children("*", "CollisionShape3D", false, false):
					var half: Vector3 = (shape.shape.get_debug_mesh() as Mesh).get_aabb().size * 0.5
					for x in range(-5, 6):
						for y in range(-5, 6):
							for z in [-1, 1]:
								cubes.append([shape.global_transform * (half * Vector3(x / 5.0, y / 5.0, z)), 0.12])
		var mask := {}
		var forward: Vector3 = c.flat_aim()
		var right := forward.cross(UP)
		for block: Array in cubes:
			var d: Vector3 = block[0] - centre
			var scale_px := 180.0 / maxf(1.0, 12.0 + d.dot(forward))
			var at := Vector2(d.dot(right), d.y - 1.0) * scale_px
			var r := maxf(0.5, float(block[1]) * 0.5 * scale_px)
			for x in range(floori(at.x - r), ceili(at.x + r)):
				for y in range(floori(at.y - r), ceili(at.y + r)):
					mask[Vector2i(x, y)] = true
		t.check(mask.size() > 10, id + " has a visible silhouette")
		for other: String in masks:
			var prior: Dictionary = masks[other]
			var common := 0
			for cell: Vector2i in mask:
				common += int(prior.has(cell))
			var ratio := float(common) / maxi(1, mask.size() + prior.size() - common)
			print("WALL MASK ", id, " ", other, " ", ratio)
			t.check(ratio < 0.80, "%s and %s should differ without colour" % [id, other])
		masks[id] = mask
		await Kit.close(self, m)
