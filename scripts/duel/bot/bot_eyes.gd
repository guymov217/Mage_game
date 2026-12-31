class_name BotEyes
extends RefCounted
## The only observer of the *other* wizard and of incoming spells. Each
## sighting owns its numbers and colours. An occluded body is never updated
## through cover. Discard a sighting only once the brain has had time to see it.

var buffer: Array[Dictionary] = []
var reaction_s: float
var enemy_input: CasterInput
var _margin := float(Tuning.value("bot.tactics").danger_m)
var blank := Color.hex((Tuning.i("trace.color_hex") << 8) | 0xff)
var _ink := {}


func _init(delay: float) -> void:
	reaction_s = BotBrain.delay_s({"reaction_s": delay}, Tuning.f("bot.read_floor_s"))
	for pair: String in Tuning.value("combo.duel_profiles"):
		var name := pair.get_slice("+", 0)
		if not _ink.has(name):
			_ink[name] = Caster.school_color(name)


## A straight ending can repeat the previous colour. Two distinct colours
## are a clue, including on a feint, never proof of a completed spell.
func ink_pair(colors: Array) -> String:
	var first := ""
	for col: Color in colors:
		for school: String in _ink:
			if not col.is_equal_approx(_ink[school]):
				continue
			if first == "":
				first = school
			elif school != first:
				return first + "+" + school
			break
	return ""


## Match only a visible moving body to its own two-school trail. A chip or
## an unrelated orb in the same scene cannot disclose the second colour.
static func _trail_pair(piece: SolidPieces.Piece) -> String:
	var vd := VfxDirector.current
	if is_instance_valid(vd):
		for fx: SpellFx in vd.effects:
			if fx.piece == piece and fx.phase == "travel" and fx.school2 != "" and fx.is_visible_in_tree():
				return fx.school + "+" + fx.school2
	return ""


func observe(now: float, sighting: Dictionary) -> Dictionary:
	buffer.append(sighting)
	var ready := {}
	while not buffer.is_empty() and float(buffer[0].t) <= now - reaction_s + 1e-6:
		ready = buffer.pop_front()
	return ready


static func self_state(w: Wizard, cs: Caster) -> Dictionary:
	var ward := DuelWard.of(w)
	var dash := DuelDodge.of(w)
	return {"pos": w.f.torso.global_position, "floor_y": w.f.torso.global_position.y - w.f.torso_y * w.f.S,
		"down": w.f.state != "stand", "airborne": w.airborne(), "mana": (0.0 if cs.pool.mana < Tuning.f("hud.low_mana") else Tuning.f("mana.max") * 0.5) if cs.pool.has_meta(&"soot_ink") else cs.pool.mana,
		"focus": cs.pool.focus, "can_echo": cs.last_event != null and not cs.echo_pending(),
		"ward": ward.state() if ward != null else {}, "can_ward": ward != null and ward.can_raise(),
		"dash": dash.state() if dash != null else {}, "can_dash": dash != null and dash.can_dash()}


## A wall between the camera and an object blocks the view. The view is
## checked before queuing a snapshot, never again at the decision tick.
func visible(cam: MagisterCam, p: Vector3, rival: Fighter=null) -> bool:
	if not cam.is_position_in_frustum(p):
		return false
	if not preload("res://scripts/duel/pairs/nightshade_view.gd").in_frame(cam,p):
		return false
	if is_instance_valid(cam.wizard) and is_instance_valid(cam.wizard.f) and cam.wizard.f.has_meta(&"ord_red_eye"):
		var shutter: Variant = cam.wizard.f.get_meta(&"ord_red_eye")
		if is_instance_valid(shutter) and shutter.blocks_eye(cam.wizard.f,cam.global_position,cam.global_basis.x,p):
			return false
	# A paid gaze can see its own partner through the wall, only
	# within this camera's field of view and after the vision guards.
	if is_instance_valid(rival) and is_instance_valid(cam.wizard) and preload("res://scripts/duel/pairs/gaze_lane.gd").visible(cam.wizard.f,rival):
		return true
	if not preload("res://scripts/duel/pairs/flare_reveal.gd").at_point(cam, p):
		if is_instance_valid(Matter.current) and Matter.current.obscures(cam.global_position, p):
			return false
		if is_instance_valid(DuelSpells.current):
			for effect in DuelSpells.current.get_children():
				if effect.has_method("obscures") and effect.obscures(cam.global_position, p):
					return false
			var pairs := DuelSpells.current.court.get_node_or_null("UniquePairs") if is_instance_valid(DuelSpells.current.court) else null
			if pairs != null and pairs.obscures(cam.global_position, p):
				return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position, p, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return preload("res://scripts/duel/pairs/pane_light.gd").visible(cam.get_world_3d().direct_space_state, ray)


## Exclude public eliminations, then keep only what this camera can see.
## Prefer a clear shot over a shorter one through a teammate. A small
## bias to the current target keeps crossing foes from swapping each tick.
func _opponent(c: Courtyard, ci: CasterInput, state: Dictionary) -> Wizard:
	var own := ci.wizard
	var players := c.wizards.size()
	var team := RoundRules.team_leader(own.slot, players) if c.rules.teams else own.slot
	var team_size := (players >> 1) if c.rules.teams else 1
	var allies := PackedVector3Array()
	for slot in range(team, team + team_size):
		var ally: Wizard = c.wizards[slot]
		if ally == own or c.rules.out.has(ally.get_instance_id()) or not is_instance_valid(ally.f.torso):
			continue
		if visible(ci.cam, ally.f.torso.global_position):
			allies.append(ally.f.torso.global_position)
	state.allies = allies
	var nearest := INF
	var selected: Wizard
	var origin := own.f.torso.global_position
	for w: Wizard in c.wizards:
		if (w.slot >= team and w.slot < team + team_size) or c.rules.out.has(w.get_instance_id()):
			continue
		if not w.f.alive or not is_instance_valid(w.f.torso):
			continue
		var here := w.f.torso.global_position
		if not visible(ci.cam, here, w.f) or BotAim.blocked(origin, here, allies, _margin):
			continue
		var distance := here.distance_to(origin)
		if is_instance_valid(enemy_input) and enemy_input.wizard == w:
			distance -= _margin
		if distance < nearest:
			nearest = distance
			selected = w
	return selected


## A water spell would put these flames out. Only a visible flame
## enters the delayed sighting, never an unseen target's fire state.
func _sees_flame(cam: MagisterCam, f: Fighter) -> bool:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		for spot: Dictionary in p.spots:
			if spot.kind in ["fire", "sealed_fire"] and spot.t > 0.0 and visible(cam, Fire.spot_world(p, spot)):
				return true
	if ClothLayer.on():
		for s: ClothSurface in ClothLayer.surfaces_of(f):
			if not s.live() or s.p.severed or s.p.missing:
				continue
			for front: Dictionary in s.fronts:
				var node: Node3D = s.mi if s.hat != null else s.p
				if front.t_left > 0.0 and is_instance_valid(node) and visible(cam, node.to_global(front.c)):
					return true
	return false


func see(c: Courtyard, ci: CasterInput, now: float) -> Dictionary:
	var w := ci.wizard
	var state := {"t": now, "foe": {}, "incoming": []}
	var group := c.wizards.size() > 2
	var other: Wizard = _opponent(c, ci, state) if group else c.wizards[1 - w.slot]
	if other != null and (not is_instance_valid(enemy_input) or enemy_input.wizard != other):
		enemy_input = null
		for child in c.get_children():
			if child is CasterInput and child.wizard == other:
				enemy_input = child
				break
	var f := other.f if other != null else null
	if f != null and is_instance_valid(f.torso) and (group or visible(ci.cam, f.torso.global_position, f)):
		var arm: VoxelPart = f.by_name.get("forearm" + other.wand_side())
		var human := {"slot": other.slot, "pos": f.torso.global_position, "vel": f.torso.linear_velocity,
			"facing": other.face_yaw, "airborne": other.airborne(), "down": f.state != "stand",
			"hands": [CastBody.hand_there(other, "L"), CastBody.hand_there(other, "R")],
			"arm": f.torso.global_position, "head": f.torso.global_position,
			"ward": DuelWard.held(other), "dashing": DuelDodge.passing(f),
			"drawing": false, "colors": [], "orb": {}}
		if is_instance_valid(arm) and not arm.severed and visible(ci.cam, arm.global_position):
			human.arm = arm.global_position
		if is_instance_valid(f.head) and not f.head.severed and visible(ci.cam, f.head.global_position):
			human.head = f.head.global_position
		if _sees_flame(ci.cam, f):
			human["flames"] = true
		# Snapshot only a visible drip or arterial flow, with the same
		# reaction delay as a raised Ward. Never hand the brain a body.
		for part: VoxelPart in f.parts:
			if not is_instance_valid(part) or part.severed or part.missing or SpellHits.cauterized(part):
				continue
			# Same minimum as VoxelPart.update_drips, independent of FX quality.
			if (part.bleed / 1.2 > 0.03 or part.artery > 0.0) and visible(ci.cam, part.global_position):
				human["open_cut"] = true
				break
		if enemy_input != null:
			var trace := enemy_input.trace
			if is_instance_valid(trace) and trace.is_visible_in_tree() and c.can_read_trace(w, other) and visible(ci.cam, trace.global_position):
				human.drawing = true
				for i in trace.part_count():
					var col := trace.part_color(i)
					if not w.f.has_meta(&"ord_red_veil") and not col.is_equal_approx(blank):
						human.colors.append(col)
				human["pair"] = ink_pair(human.colors)
			if enemy_input.caster != null and enemy_input.caster.charge != null and visible(ci.cam, other.tip()):
				human.orb = enemy_input.caster.charge.seen()
				human.orb["tip"] = other.tip()
				human.orb["direction"] = (other.tip() - (human.arm as Vector3)).normalized()
		var magic := c.get_node_or_null("PartyMagic")
		state.foe = human
		if magic != null and magic.lab != null:
			state.foe = magic.lab.perceived(human)
			if not state.foe.is_empty() and not visible(ci.cam, state.foe.pos):
				state.foe = {}
		var home := c.get_node_or_null("FriendsMagic")
		if home != null:
			state.foe = home.seen_as(w.slot, human)
			if state.foe != human and not visible(ci.cam, state.foe.pos):
				state.foe = human
		if not state.foe.is_empty() and is_instance_valid(f) and (f.has_meta(&"ord_shadow_echo") or w.f.has_meta(&"ord_delusion")):
			var viewer: Fighter = w.f if w.f.has_meta(&"ord_delusion") else null
			var reflection: Vector3 = preload("res://scripts/duel/pairs/shadow_twin.gd").offer(viewer,f,ci.cam.global_position,state.foe.pos,int(w.slot)*2)
			if reflection!=state.foe.pos and visible(ci.cam,reflection):
				var shift: Vector3 = reflection-state.foe.pos
				state.foe = state.foe.duplicate()
				for mark: String in ["pos","head","arm"]:
					if state.foe.has(mark):
						state.foe[mark] += shift
				state.foe.orb = {}
		if not state.foe.is_empty() and is_instance_valid(f) and is_instance_valid(w.f) and w.f.has_meta(&"ord_swapped_eyes"):
			var lens: Variant = w.f.get_meta(&"ord_swapped_eyes")
			if is_instance_valid(lens) and lens.behind_view(w.f,f):
				state.foe = {}
		if not state.foe.is_empty() and is_instance_valid(f) and f.has_meta(&"ord_xray_marks") and (state.foe.pos as Vector3).is_equal_approx(f.torso.global_position):
			var bone_views: Dictionary = f.get_meta(&"ord_xray_marks")
			var bone_view: Variant = bone_views.get(w.f.get_instance_id())
			if is_instance_valid(bone_view):
				var crack: Vector3 = bone_view.weak_hint(f)
				if crack.is_finite() and visible(ci.cam,crack):
					state.foe["xray_point"] = crack
	var lag_view: Node = w.f.get_meta(&"stale_viewer") if w.f.has_meta(&"stale_viewer") else null
	if is_instance_valid(lag_view) and is_instance_valid(f) and not state.foe.is_empty() and (state.foe.pos as Vector3).is_equal_approx(f.torso.global_position):
		var delayed_at: Vector3 = lag_view.old_point(w.f,f)
		if not visible(ci.cam,delayed_at):
			state.foe = {}
		else:
			state.foe = state.foe.duplicate()
			for delayed_key: String in ["pos","head","arm","xray_point"]:
				if state.foe.has(delayed_key):
					state.foe[delayed_key] += delayed_at-f.torso.global_position
	# Blinded (a unique pair's flash): nobody and nothing in the air until his eyes come back.
	var pairs := c.get_node_or_null("UniquePairs")
	if pairs != null and pairs.blinded(w.f):
		state.foe = {}
		if pairs.lab() == null:
			return observe(now, state)
	# The sweep's read-only fallback for R9. Only the visible flight is copied.
	if is_instance_valid(c.solid):
		for p: SolidPieces.Piece in c.solid.pieces:
			if p.caster == w.f or not p.in_flight() or not visible(ci.cam, p.pos):
				continue
			var seen_pos: Vector3 = lag_view.old_shot(w.f,p) if is_instance_valid(lag_view) else p.pos
			if not seen_pos.is_equal_approx(p.pos) and not visible(ci.cam,seen_pos):
				continue
			state.incoming.append({"pos": seen_pos, "vel": p.vel, "school": "" if w.f.has_meta(&"ord_red_veil") else p.school, "form": p.form, "pair": "" if w.f.has_meta(&"ord_red_veil") else _trail_pair(p),
				"caster_slot": other.slot if other != null and p.caster == f else -1, "born_t": now - p.age, "radius": p.radius})
	return observe(now, state)
