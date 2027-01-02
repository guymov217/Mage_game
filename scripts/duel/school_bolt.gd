extends Node
## Local school trial. A bolt spends its regular cast cost before release.
## One swept body per dot, and a single shared contact budget for all dots.
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Marks := preload("res://scripts/duel/school_marks.gd")
const Support := preload("res://scripts/duel/double_support.gd")
const Contact := preload("res://scripts/duel/school_contact.gd")
const Ground := preload("res://scripts/duel/school_floor.gd")
const GlassBoots := preload("res://scripts/duel/glass_boots.gd")
const Kiln := preload("res://scripts/duel/alchemy_floor.gd")
const Murk := preload("res://scripts/duel/school_murk.gd")
const Reverse := preload("res://scripts/duel/reverse_alchemy.gd")
const Spring := preload("res://scripts/duel/spring_pair.gd")
const Machine := preload("res://scripts/duel/wind_machine.gd")
const Resonance := preload("res://scripts/duel/school_resonance.gd")
const Storm := preload("res://scripts/duel/school_storm.gd")
const GateBeast := preload("res://scripts/duel/gate_beast.gd")
const Palm := preload("res://scripts/duel/school_palm.gd")
const Trawl := preload("res://scripts/duel/school_trawl.gd")
const Tides := preload("res://scripts/duel/school_tides.gd")
const Pressure := preload("res://scripts/duel/school_pressure.gd")
const Fold := preload("res://scripts/duel/school_implosion.gd")
const Wire := preload("res://scripts/duel/shadow_wire.gd")
const MixedOrder := preload("res://scripts/duel/mixed_order.gd")
const VisionContact := preload("res://scripts/ordan/vfx/vision_impact.gd")
const Art := preload("res://scripts/duel/school_fx.gd")
const Mirage := preload("res://scripts/duel/mirage_art.gd")
const Rules := preload("res://scripts/duel/party_rules.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const VOLATILE := ["air", "earth", "sound", "levitation", "ice", "metal"]

## A friends' room (friends_magic.gd): any seat may cast, a foe is whoever that home says, and only what its table opens
## comes out. null in the School Lab, which stays one student against one bot.
var friends: Node

signal reacted(school: String, at: Vector3, strength: float)
var duel: DuelMatch
var cfg: Dictionary
var serial := 100000000
var ready_at := {}
var mirrors := {}
var mirage_lesson
var _decoy: Mirage
var trick_after := -1.0
var last_body: SolidPieces.Piece
var portals: Node
var forces
var support
var perception
var contact: Contact
var glass: GlassBoots
var wire: Wire
var tide: Tides
var pressure: Pressure
var fold: Fold
var trawl: Trawl
var palm: Palm
var beast: GateBeast
var resonance: Resonance
var storm: Storm
var machine: Machine
var kiln: Kiln
var reverse_alchemy: Reverse


static func double_path(id:String) -> String:
	if id in ["life","blood","lightning","sound"]:
		return "support"
	if id in ["light","shadow","illusion","psychic"]:
		return "perception"
	return "forces"


func _ready() -> void:
	set_physics_process(false)
	cfg = Tuning.value("party.lab")
	if is_instance_valid(duel) and duel.opts.get("school_lab", false):
		var spells := duel.court.get_node_or_null("DuelSpells") as DuelSpells
		if spells != null:
			contact = Contact.new()
			add_child(contact)
			spells.released.connect(_ground)
	elif friends != null:
		serial = 1 << 20   # (never a number of the ordinary spells: a piece is known by its cast)
		var spells := duel.court.get_node_or_null("DuelSpells") as DuelSpells
		if spells != null:
			spells.released.connect(_ground)


func _ground(ev: CastEvent, effects: Array) -> void:
	if friends != null:
		if ev.spec.form == "rune" and ev.spec.subject == "alchemy" and friends.allows(ev.spec):
			_boots(ev, effects)
		return
	if ev.spec.form in ["raise", "rune"]:
		preload("res://scripts/duel/ordered_ground.gd").bind_cast(self, ev, effects)
		Ground.bind_cast(self, ev, effects)
		if ev.spec.form == "rune" and ev.spec.subject == "alchemy" and ev.spec.payload == "":
			_boots(ev, effects)


func _boots(ev: CastEvent, effects: Array) -> void:
	if glass == null:
		glass = GlassBoots.new()
		add_child(glass)
	glass.bind_cast(ev, effects)


static func takes(s: SpellSpec) -> bool:
	return s != null and s.form == "bolt" and not s.backfire and (not Grammar.school(s.subject).get("mvp", false) \
		or (s.payload != "" and not Grammar.school(s.payload).get("mvp", false)))


static func recipe(s: SpellSpec, tune: Dictionary) -> Dictionary:
	var dots := maxi(1, s.copies)
	var speed := clampf(s.speed_mps, tune.speed_min, tune.speed_max)
	var momentum := minf(float(tune.max_J) / dots, float(Grammar.extras(s).get("momentum", 0.0)))
	var effects := {}
	if s.quality == RecognitionResult.Quality.CLEAN:
		var power := clampf(s.power, 0.0, 1.0)
		if s.payload == "" or s.subject == s.payload:
			effects[s.subject] = power
		else:
			effects[s.subject] = power * float(tune.share)
			effects[s.payload] = power * (1.0 - float(tune.share))
	return {"speed": speed, "momentum": momentum, "effects": effects}


func _active() -> bool:
	if friends != null:
		return is_instance_valid(friends) and friends.playing()
	return duel.opts.school_lab and not duel.networked and Rules._authority(duel) and not duel.decided \
		and duel.phase in ["fight", "final_test"] and duel.court == get_parent().get_parent() and not duel.court.rules.over


func _live(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and not f.untouchable \
		and not duel.is_out(f.slot) and duel.wizard(f.slot).f == f and not Rules.shielded(duel, f.slot)


func launch(ev: CastEvent) -> bool:
	var s := ev.spec
	if not takes(s):
		return false
	# A repeated native event must not allocate another serial.
	if ev.has_meta(&"resonance"):
		return true
	# A paid ordered actor has spent this Bolt. Replaying an old event
	# after another charge must not fall back to an ordinary Lab body.
	if ev.has_meta(&"unique_pair") or ev.has_meta(&"reverse_alchemy") or ev.has_meta(&"murk_cast"):
		return true
	if not _active() or not is_instance_valid(ev.caster) or not _live(ev.caster.f):
		return true
	# The optional tutor can spend one verified, hand-drawn Illusion.
	# Its floor sweep is ordinary. Its picture never enters BotEyes.
	if friends != null:
		if not friends.allows(s):
			return true
	elif ev.slot != 0 and (not is_instance_valid(mirage_lesson) or not mirage_lesson.accept(ev)):
		return true
	if ev.has_meta(&"tide_cast") or ev.has_meta(&"beast_ticket"):
		return true
	if ev.has_meta(&"fold_cast") or ev.has_meta(&"pressure_cast") or ev.has_meta(&"spring_paving") or ev.has_meta(&"trawl_cast") or ev.has_meta(&"palm_cast") or ev.has_meta(&"storm_cast"):
		return true
	# A preview or replay cannot take a new serial or launch a machine.
	if ev.has_meta(&"wind_machine") or (ev.fired_at < 0.0 and Machine.matches(ev)):
		return true
	var frost := Murk.matches(ev) and Wire.paid(duel, ev)
	if frost and (ev.fired_at < 0.0 or duel.opts.get("coop", false) or duel.opts.get("cup", false)):
		return true
	var plan := recipe(s, cfg)
	var shared := {"used": false, "double": s.subject == s.payload, "effects": plan.effects, "reverse": s.polarity == RecognitionResult.Polarity.REVERSED}
	shared["rinse"] = s.subject == "alchemy" and s.payload == "" and s.polarity == RecognitionResult.Polarity.MIRRORED
	serial += 1
	if Fold.matches(ev) and Wire.paid(duel, ev):
		if fold == null:
			fold = Fold.new()
			add_child(fold)
		fold.release(ev, plan, serial)
		return true
	if Pressure.matches(ev) and Wire.paid(duel, ev):
		if pressure == null:
			pressure = Pressure.new()
			add_child(pressure)
		pressure.release(ev, plan, serial)
		return true
	if Machine.matches(ev) and Wire.paid(duel, ev):
		if machine == null:
			machine = Machine.new()
			add_child(machine)
		machine.release(ev, plan, serial)
		return true
	if Resonance.matches(ev) and Wire.paid(duel, ev):
		if resonance == null:
			resonance = Resonance.new()
			add_child(resonance)
		resonance.release(ev, plan, serial)
		return true
	if GateBeast.matches(ev) and Wire.paid(duel, ev):
		if beast == null:
			beast = GateBeast.new()
			add_child(beast)
		beast.release(ev, plan, serial)
		return true
	if Tides.matches(ev) and Wire.paid(duel, ev):
		if tide == null:
			tide = Tides.new()
			add_child(tide)
		tide.release(ev, plan, serial)
		return true
	var haul := Trawl.matches(ev) and Wire.paid(duel, ev)
	if haul:
		ev.set_meta(&"trawl_cast", serial)
	var press := Palm.matches(ev) and Wire.paid(duel, ev)
	if press:
		ev.set_meta(&"palm_cast", serial)
	if Storm.matches(ev) and Wire.paid(duel, ev):
		ev.set_meta(&"storm_cast", serial)
		# The first brittle surface touched by a thunder front can only
		# use the part of the Bolt's momentum set aside before launch.
		var reserve := float(plan.momentum) * (1.0 - float(cfg.share)) if s.subject == "lightning" else 0.0
		shared["storm"] = {"cast":serial, "reserve":reserve, "budget":plan.momentum}
		plan.momentum -= reserve
	# Ice and Earth keep their own physical bodies. Glaze reserves the
	# payload fraction BEFORE the sweep, even if it never finds cover.
	var etch: bool = Reverse.matches(ev) and Wire.paid(duel, ev) and not duel.opts.get("coop", false)
	if etch:
		ev.set_meta(&"reverse_alchemy", serial)
		var reserve := float(plan.momentum) * (1.0 - float(cfg.share)) if s.subject == "ice" else 0.0
		shared["etch"] = {"cast":serial, "reserve":reserve, "power":clampf(s.power, 0.0, 1.0)}
		plan.momentum -= reserve
	var coating := Kiln.accepts(ev) and Wire.paid(duel, ev)
	var spring := Spring.matches(ev) and Wire.paid(duel, ev)
	if spring:
		ev.set_meta(&"spring_paving", serial)
	if coating or spring or frost:
		if ev.has_meta(&"ord_paving"):
			return true
		ev.set_meta(&"ord_paving", serial)
		if frost:
			ev.set_meta(&"murk_cast", serial)
		if kiln == null:
			kiln = Kiln.new()
			add_child(kiln)
	for i in maxi(1, s.copies):
		var angle := s.spread_deg * (float(i) - (maxi(1, s.copies) - 1) * 0.5)
		var axis := ev.aim_dir.rotated(Vector3.UP, deg_to_rad(angle)).normalized()
		var p := SpellPhysics.bolt({"cast": serial, "school": s.subject, "from": ev.tip, "to": ev.tip + axis,
			"size": s.size_class, "charge": s.charge, "caster": ev.caster.f, "draw": false,
			"speed": plan.speed, "J": plan.momentum, "on_contact": _impact.bind(shared)})
		if p != null:
			# The shared reaction owns elemental transfer. A composite TK
			# shot must never also earn a social aimed throw.
			p.heat = 0.0
			p.wet = 0.0
			p.charge = 0.0
			p.set_meta(&"school_trial", true)
			if s.subject == "alchemy" and preload("res://scripts/duel/pairs/alchemy_bead.gd").reverse(ev) and Wire.paid(duel, ev):
				p.set_meta(&"peel_bead", true)
			if etch:
				shared.etch["id"] = p.get_instance_id()
			elif reverse_alchemy != null and shared.rinse and Kiln.single(ev) and Wire.paid(duel, ev):
				shared["clean_id"] = p.get_instance_id()
			if shared.has("storm"):
				shared.storm["id"] = p.get_instance_id()
			if s.subject == "lightning" and s.copies == 1 and Marks._plain(s) and ev.result != null \
					and not ev.result.echo and float(plan.effects.get("lightning", 0.0)) > 0.0:
				# Do not retain the piece inside its own bound callback.
				shared["trigger_id"] = p.get_instance_id()
				p.set_meta(&"water_mark_trigger", true)
			if haul:
				shared["trawl_id"] = p.get_instance_id()
				shared["trawl_cast"] = p.cast
			elif press:
				shared["palm_id"] = p.get_instance_id()
				shared["palm_cast"] = p.cast
			elif ((trawl != null and trawl.active) or (palm != null and palm.active)) \
					and Trawl.counter(ev) and Wire.paid(duel, ev):
				shared["drop_id"] = p.get_instance_id()
			if frost:
				shared["frost"] = {"id":p.get_instance_id(), "cast":serial, "school":s.subject,
					"owner":p.caster.get_instance_id(), "power":clampf(s.power, 0.0, 1.0)}
			elif spring:
				shared["spring"] = {"id":p.get_instance_id(),"cast":serial,"axis":axis.slide(Vector3.UP).normalized(),
					"hanging":s.subject=="levitation","budget":plan.momentum,"power":clampf(s.power,0.0,1.0)}
				if s.subject=="alchemy":
					kiln.lob(p, ev.lock_point, float(plan.momentum))
			elif coating:
				shared["tile_id"] = p.get_instance_id()
				kiln.lob(p, ev.lock_point, float(plan.momentum))
			elif kiln != null and shared.rinse and Kiln.single(ev) and Wire.paid(duel, ev):
				shared["peel_id"] = p.get_instance_id()
			if plan.effects.size() == 2:
				MixedOrder.track(self, p, s.payload, ev.lock_point)
				if Wire.eligible(duel, ev):
					if wire == null:
						wire = Wire.new()
						add_child(wire)
					shared["wire_id"] = p.get_instance_id()
					wire.watch(p)
			elif wire != null and shared.has("trigger_id") and Wire.paid(duel, ev):
				shared["can_link"] = true
			last_body = p
			Art.Missile.missile(duel.court, p, s.payload)
			if friends != null:
				friends.shot(p, p.caster.slot, s.subject, s.payload)
	return true


func _clear(a: Vector3, b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, b, MASK)
	ray.hit_from_inside = true
	return duel.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _impact(p: SolidPieces.Piece, hit: Dictionary, shared: Dictionary) -> void:
	if shared.used or p.ward_hit or not hit.first or hit.get("curtain", false) or not _active() or not _live(p.caster):
		return
	shared.used = true
	var f: Fighter = hit.fighter
	if hit.body and (not _live(f) or hit.part.severed or f == p.caster):
		return
	if friends != null and not shared.effects.is_empty():
		friends.landed(p, hit.at if hit.body else hit.at + hit.normal * 0.06, hit.normal, p.school, p.school if shared.double else "")
	# Offset debris on a hard surface. On a wizard, both glyphs must
	# ignite, soak or charge the actual skin point of the paid shot.
	var at: Vector3 = hit.at if hit.body else hit.at + hit.normal * 0.06
	var axis := Vector3(hit.dir.x, 0.0, hit.dir.z).normalized()
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	if friends != null and hit.body and SpellHits.teammate(p.caster.slot, f):
		# A partner in the way is shoved, by the share his own side's spells have on him, and nothing else.
		var ids: Array = shared.effects.keys()
		if not ids.is_empty():
			Art.Impact.play(duel.court, at, ids[0], "")
			_move(f, axis * float(cfg.dv_mps) * float(shared.effects[ids[0]]) * Tuning.f("teams.friendly_damage"))
		return
	if shared.reverse:
		axis = -axis
	var impulse := Vector3.ZERO
	var names: Array = shared.effects.keys()
	if hit.body and names == ["lightning"] and shared.get("trigger_id", 0) == p.get_instance_id():
		var marks := duel.court.get_node_or_null(Marks.NAME) as Marks
		var water := marks.consume_water(p, hit) if marks != null else 0.0
		if water > 0.0:
			var charge: float = shared.effects.lightning
			Art.Impact.play(duel.court, at, "water", "lightning")
			VisionContact.play(duel.court, hit.at, hit.normal, "water", "lightning")
			_move(f, _conduct(f, hit.part, at, charge, water))
			reacted.emit("charged", at, charge)
			return
	if not names.is_empty():
		var second: String = names[1] if names.size()>1 else (names[0] if shared.double else "")
		Art.Impact.play(duel.court,at,names[0],second)
		VisionContact.play(duel.court,hit.at,hit.normal,names[0],second)
	# Neither reversed pair also gets the ordinary two-beat response.
	if shared.has("etch"):
		if shared.etch.get("id", 0) == p.get_instance_id() and p.cast == shared.etch.cast:
			if reverse_alchemy == null:
				reverse_alchemy = Reverse.new()
				add_child(reverse_alchemy)
			reverse_alchemy.land(p, hit, shared.etch)
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	if shared.get("clean_id", 0) == p.get_instance_id() and reverse_alchemy.rinse(p, hit):
		reacted.emit("alchemy", at, shared.effects.alchemy)
		return
	# Trawl consumes its one response at the swept contact. A direct
	# hit keeps the original blow and cannot also arm a floor effect.
	if shared.has("trawl_id"):
		if p.get_instance_id() == shared.trawl_id and p.cast == shared.trawl_cast:
			if trawl == null:
				trawl = Trawl.new()
				add_child(trawl)
			trawl.land(p, hit, float(shared.effects.telekinesis) + float(shared.effects.gravity))
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	if shared.has("palm_id"):
		if p.get_instance_id() == shared.palm_id and p.cast == shared.palm_cast:
			if palm == null:
				palm = Palm.new()
				add_child(palm)
			palm.land(p, hit, float(shared.effects.gravity) + float(shared.effects.telekinesis))
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	if shared.get("drop_id", 0) == p.get_instance_id():
		if trawl != null:
			trawl.dispel(p, hit)
		if palm != null:
			palm.dispel(p, hit)
	# The existing swept Bolt owns the only hit. A miss or high wall
	# never falls through to a second, full-screen Shadow reaction.
	if shared.has("frost"):
		if kiln != null and Murk.land(kiln, p, hit, shared.frost):
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	# Preserve the normal single body hit. A floor transmutation owns
	# the world contact, including a miss against a wall or low ceiling.
	if kiln != null and not hit.body:
		if shared.has("spring") and shared.spring.id==p.get_instance_id() and shared.spring.cast==p.cast:
			kiln.land(p, hit, names[1], shared.spring.power, shared.spring)
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
			return
		if shared.get("tile_id", 0) == p.get_instance_id():
			kiln.land(p, hit, names[1], float(shared.effects.alchemy) + float(shared.effects[names[1]]))
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
			return
		if shared.get("peel_id", 0) == p.get_instance_id() and kiln.peel(p, hit):
			reacted.emit("alchemy", at, shared.effects.alchemy)
			return
	# Both orders own the contact. No generic blind, wet splash or
	# second beat, even when the target escapes the specific effect.
	if shared.has("storm"):
		if p.get_instance_id() == shared.storm.id and p.cast == shared.storm.cast:
			if storm == null:
				storm = Storm.new()
				add_child(storm)
			storm.land(p, hit, shared.storm, shared.effects)
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	if wire != null and shared.has("wire_id"):
		if shared.wire_id == p.get_instance_id():
			wire.resolve(p, hit, axis, float(shared.effects.lightning) + float(shared.effects.shadow))
			for id: String in names:
				reacted.emit(id, at, shared.effects[id])
		return
	if wire != null and not hit.body and shared.get("can_link", false) and shared.trigger_id == p.get_instance_id() \
			and wire.link(p, at, axis, shared.effects.lightning):
		reacted.emit("lightning", at, shared.effects.lightning)
		return
	# Spend the mirrored single's reaction on lifting a glaze. A miss,
	# double or mixed shot still follows its usual contact rules.
	if glass != null and shared.get("rinse", false) and names == ["alchemy"] and glass.rinse(f, at, hit.floor):
		reacted.emit("alchemy", at, shared.effects.alchemy)
		return
	if friends != null and not hit.body and names == ["animation"] and friends.wake(hit.collider, p.caster.slot, at, shared.double):
		reacted.emit("animation", at, shared.effects.animation)
		return
	# Only pure, clean, terrain hits write a portal. Mixed strikes and
	# direct body hits retain the existing ordered reaction budget.
	if not hit.body and names.size() == 1:
		if names[0] == "space" and (hit.normal as Vector3).y > 0.72:
			var pair := _doors(p.caster.slot)
			pair.mark(hit.at, axis, shared.double, p.caster)
		elif names[0] == "arcane" and portals != null:
			portals.dispel(hit.at)
	if forces:
		for cancel: String in names:
			forces.dispel(at,cancel)
	var debris := {}
	var stages := []
	for id: String in shared.effects:
		var k: float = shared.effects[id]
		var school := id
		if id == "chaos":
			# Stable per cast, no recursion, no free repeats or random damage.
			school = VOLATILE[posmod(p.cast + int(duel.opts.get("seed", 0)), VOLATILE.size())]
		reacted.emit(school, at, k)
		if not shared.double:
			var motion := _reaction(school,p.caster,f,hit.part,at,axis,k,debris)
			impulse += motion
			if f != null and names.size() == 2:
				stages.append([school, motion, k])
			continue
		# A clean double owns one response instead of replaying the single
		# twice. Even Chaos shares its copies, cost and contact gate.
		match double_path(id):
			"support":
				if support==null:
					support=Support.new()
					add_child(support)
				impulse+=support.resolve(self,id,p.caster,f,hit.part,at,axis,k,shared.reverse)
			"perception" when friends != null:
				friends.vision(id, p.caster, at, true)
			"perception":
				if perception==null:
					perception=preload("res://scripts/duel/double_perception.gd").new()
					add_child(perception)
				impulse+=perception.resolve(self,id,p.caster,f,hit.part,at,axis,k,shared.reverse)
			"forces":
				if forces==null:
					forces=preload("res://scripts/duel/double_force.gd").new()
					add_child(forces)
				impulse+=forces.resolve(id,p.caster,f,hit.part,at,axis,k,shared.reverse,p.cast)
	# Elemental transfer, debris and the original phantom rules remain
	# immediate. Only a real mixed body can own the second physical beat.
	if contact != null and hit.body and stages.size() == 2 and names[0] != "illusion" and not shared.reverse:
		var a: Array = stages[0]
		var b: Array = stages[1]
		# Chaos has already rolled once. A repeated or native-only outcome
		# keeps its ordinary one-shot impulse and never rolls again.
		if Contact.Profile.mixed(a[0], b[0]):
			contact.start(f, hit.part, axis, a[0], b[0], float(a[2]) + float(b[2]), a[1], b[1])
			return
	# Aggregate both halves BEFORE claiming control. Never add an extra hit.
	if not impulse.is_zero_approx():
		_move(f if f != null else _other(p.caster, at), impulse)


func _doors(slot: int) -> Node:
	if friends != null:
		return friends.doors(slot)
	if portals == null:
		portals = load("res://scripts/duel/school_portals.gd").new()
		add_child(portals)
	return portals


## The one a spell reaches that struck no body: the lab's only adversary, else the nearest foe in the open round `at`.
func _other(caster: Fighter, at: Vector3) -> Fighter:
	return friends.nearest(caster.slot, at) if friends != null else duel.wizard(1 - caster.slot).f


func _move(f: Fighter, wish: Vector3) -> bool:
	if not _live(f) or f.state != "stand" or Knockback.guarded(f) or Knockback.rune_ward_k(f) < 1.0:
		return false
	if duel.clock < float(ready_at.get(f.slot, -1.0)):
		return false
	var dv := wish.limit_length(cfg.dv_mps)
	var v := Knockback.com_velocity(f)
	if dv.y > 0.0:
		dv.y = minf(dv.y, maxf(0.0, float(cfg.lift_mps) - v.y))
		if not _clear(f.torso.global_position, f.torso.global_position + Vector3.UP * 1.55):
			dv.y = 0.0
	if dv.length() < 0.05 or not RuneTrap.claim_control(f, float(cfg.echo_s)):
		return false
	ready_at[f.slot] = duel.clock + float(cfg.cooldown_s)
	Rules._push(f, dv)
	return true


# A wet inscription substitutes one Charged reaction for the ordinary
# Lightning reaction. Its payload controls how much of the SAME charge
# crosses the robe. A soaked arm never creates another hit or stun.
func _conduct(f: Fighter, part: VoxelPart, at: Vector3, k: float, water := 0.0) -> Vector3:
	var matter := duel.court.matter
	var marked := water > 0.0
	var wet := water if marked else float(matter.read(part).wet)
	var share := Tuning.f("combo.payload_share") if marked else 0.5
	var linked: Array[VoxelPart] = []
	if wet > 0.1:
		for limb: VoxelPart in f.parts:
			if is_instance_valid(limb) and limb != part and not limb.missing and not limb.severed and matter.read(limb).wet > 0.1:
				linked.append(limb)
	var arc := k * wet * share if not linked.is_empty() else 0.0
	matter.add_part(part, "charge", k - arc)
	ClothLayer.scorch(f, part, at, k - arc)
	for i in linked.size():
		matter.add_part(linked[i], "charge", arc / linked.size())
		if marked and i < 3:
			Support._arc(duel.court, at, linked[i].global_position)
	return Vector3.UP * float(cfg.dv_mps) * k * wet * (share if marked else 1.0)


func _reaction(id: String, caster: Fighter, f: Fighter, part: VoxelPart, at: Vector3, axis: Vector3, k: float, debris: Dictionary) -> Vector3:
	var matter := duel.court.matter
	var side := axis.cross(Vector3.UP)
	var strength := float(cfg.dv_mps) * k
	var v := Knockback.com_velocity(f) if f != null else Vector3.ZERO
	var horizontal := Vector3(v.x, 0.0, v.z)
	var moved := _debris(id, at, axis, k, debris)
	if id in ["water", "ice"] and (get_parent() as Node).slide != null:
		(get_parent() as Node).slide.land(id, "", caster, f, at, axis, k)
	if id in ["shadow", "illusion", "light"]:
		_perception(id, caster, at, side, k)
	if id in ["gravity", "sound", "beasts", "arcane", "lightning", "nature"] and f == null:
		return _nearby(id, caster, at, axis, k)
	if f == null:
		return Vector3.ZERO
	match id:
		"fire":
			var heat := HitEvent.new()
			heat.heat = k
			heat.caster_id = caster.slot
			SpellHits.element_side(heat, f, part, at)
		"water":
			matter.wet_part(part, k)
			ClothLayer.soak(f, part, at, k)
			return axis * strength
		"earth":
			return Vector3.DOWN * maxf(0.0, v.y) * k - horizontal.limit_length(strength)
		"air":
			return (side * 0.93 + Vector3.UP * 0.36) * strength
		"ice":
			matter.add_part(part, "cold", k)
			ClothLayer.frost(f, part, at, k)
		"telekinesis":
			return -axis * strength
		"blades":
			return (at - f.torso.global_position).normalized() * strength
		"lightning":
			return _conduct(f, part, at, k)
		"levitation":
			return Vector3.UP * (strength + maxf(0.0, -v.y) * k)
		"metal":
			if moved == 0:
				return -axis * strength * 0.45
		"psychic":
			# A finite hint follows the opponent's actual aim, including feints.
			_hint(f, k)
		"necromancy":
			if moved == 0:
				return Vector3.UP * strength * 0.42 - axis * strength * 0.35
		"life":
			caster.blood = minf(100.0, caster.blood + k * float(cfg.heal))
			Matter.douse_part(caster.torso)
		"blood":
			# Debt was already paid by Caster. Missing blood trades for pull.
			return -axis * strength * clampf(1.0 - caster.blood / 100.0, 0.15, 1.0)
		"arcane":
			return axis * strength * 0.85
		"time":
			# Return a fraction of travel, never teleport through cover.
			return -horizontal.limit_length(float(cfg.dv_mps)) * k
		"gravity":
			return Vector3.DOWN * strength - horizontal.limit_length(strength * 0.4)
		"space":
			return (horizontal.rotated(Vector3.UP, PI / 2.0) - horizontal + side * strength * 0.5).limit_length(strength)
		"alchemy":
			var wet := float(matter.read(part).wet)
			if wet > 0.1:
				matter.add_part(part, "wet", -k)
				matter.add_part(part, "cold", k * wet)
			else:
				matter.wet_part(part, k)
		"size":
			# Lighten a small limb more than the torso. No collider mutation.
			return Vector3.UP * strength * clampf(f.torso.mass / maxf(part.mass, 0.1) * 0.25, 0.25, 1.0)
		"sound":
			return (axis + Vector3.UP * 0.30).normalized() * strength
		"nature":
			return -horizontal.limit_length(strength) + Vector3.DOWN * strength * 0.25
		"animation":
			if moved == 0:
				return (axis + side).normalized() * strength * 0.58
		"beasts":
			return (axis - side * 0.65).normalized() * strength * 0.74
	return Vector3.ZERO


func _nearby(id: String, caster: Fighter, at: Vector3, axis: Vector3, k: float) -> Vector3:
	# The lab has exactly one adversary. Never reach through a wall.
	var other := _other(caster, at)
	if not _live(other):
		return Vector3.ZERO
	var pos := other.torso.global_position
	var delta := pos - at
	var radius := float(cfg.radius_m)
	if delta.length() >= radius or not _clear(at, pos):
		return Vector3.ZERO
	var strength := float(cfg.dv_mps) * k * (1.0 - delta.length() / radius)
	var dir := delta.normalized()
	match id:
		"lightning":
			if duel.court.matter.read(other.torso).wet > 0.1 and Knockback.rune_ward_k(other) >= 1.0:
				if GroundArc.stop(duel.court, at, pos).is_finite():
					return Vector3.ZERO
				duel.court.matter.add_part(other.torso, "charge", k)
				Art.mark(duel.court, pos, id, float(cfg.echo_s))
			return Vector3.ZERO
		"gravity": dir = -dir
		"nature": dir = -Knockback.com_velocity(other).normalized()
		"arcane": dir = axis
		"beasts":
			# Time to sidestep. The pursuit does not retarget through cover.
			Art.mark(duel.court, at, id, float(cfg.echo_s), null, delta / float(cfg.echo_s))
			if friends != null:
				friends.later(float(cfg.echo_s), _spring_at.bind(other, at, pos, dir * strength))
			else:
				_pounce(other, at, pos, dir * strength)
			return Vector3.ZERO
	return dir * strength


func _pounce(other: Fighter, from: Vector3, spot: Vector3, wish: Vector3) -> void:
	await get_tree().create_timer(float(cfg.echo_s), false, true).timeout
	_spring_at(other, from, spot, wish)


func _spring_at(other: Fighter, from: Vector3, spot: Vector3, wish: Vector3) -> void:
	if _active() and _live(other) and other.torso.global_position.distance_to(spot) < 0.8 and _clear(from, other.torso.global_position):
		_move(other, wish)


func _hint(f: Fighter, k: float) -> void:
	var duration := float(cfg.echo_s)
	for i in 3:
		if not _active() or not _live(f):
			return
		var look: Vector3 = duel.cams[f.slot].look_dir()
		var eye := f.torso.global_position
		if _clear(eye, eye + look * 1.4):
			Art.mark(duel.court, eye + look * 1.4, "psychic", duration, null, look * k)
		await get_tree().create_timer(duration, false, true).timeout


func clear_mirrors() -> void:
	mirrors.clear()
	set_physics_process(false)
	if is_instance_valid(_decoy):
		_decoy.hide()
		_decoy.queue_free()
		_decoy = null


func _physics_process(_dt: float) -> void:
	var m: Dictionary = mirrors.get(0, {})
	if m.is_empty() or not _active() or duel.clock >= float(m.end) \
			or not _live(duel.wizard(0).f) or not _live(duel.wizard(1).f):
		clear_mirrors()
	elif is_instance_valid(_decoy):
		_decoy.track(float(m.end) - duel.clock)


# Light can also land beside a visible image, far from the affected
# observer. Dispel the projection only, never its shared recovery time.
func reveal_images(at: Vector3) -> void:
	var m: Dictionary = mirrors.get(0, {})
	if m.get("id") == "illusion" and duel.clock < float(m.end) \
			and at.distance_to(m.pos) <= float(cfg.radius_m) and _clear(at, m.pos):
		clear_mirrors()
	if perception:
		perception.reveal_at(at)


func _perception(id: String, caster: Fighter, at: Vector3, side: Vector3, k: float) -> void:
	if friends != null:
		friends.vision(id, caster, at, false)
		return
	if not _active() or duel.opts.get("ranked", false) or duel.opts.players != 2 \
			or not _live(caster) or caster.slot != 0 or k <= 0.0:
		return
	if id == "light":
		reveal_images(at)
	var foe := duel.wizard(1 - caster.slot).f
	if not _live(foe) or at.distance_to(foe.torso.global_position) > float(cfg.radius_m) or not _clear(at, foe.torso.global_position):
		return
	if id == "light":
		clear_mirrors()
		if perception:
			perception.dispel()
		Art.mark(duel.court, at, id, float(cfg.max_s) * k, duel.wizard(1 - caster.slot).f.torso)
		return
	if duel.clock < trick_after:
		return
	var pivot := caster.torso.global_position
	var offset := side * 1.35 if id == "illusion" else Vector3.ZERO
	if id == "illusion":
		var eye := foe.torso.global_position
		if not _clear(pivot, pivot + offset) or not _clear(eye, pivot + offset):
			offset = -offset
		if offset.is_zero_approx() or not _clear(pivot, pivot + offset) or not _clear(eye, pivot + offset):
			return
	var span := float(cfg.max_s) * k
	trick_after = duel.clock + span + float(cfg.cooldown_s)
	mirrors[caster.slot] = {"end": duel.clock + span, "id": id, "pos": pivot + offset}
	set_physics_process(true)
	if id == "illusion":
		if not duel.headless() and DisplayServer.get_name() != "headless":
			_decoy = Mirage.new()
			add_child(_decoy)
			_decoy.place(caster, pivot + offset, span)
	else:
		Art.mark(duel.court, pivot + offset, id, span)


func perceived(human: Dictionary) -> Dictionary:
	var pairs: Node = duel.court.get_node_or_null("UniquePairs")
	if pairs != null and pairs.blinded(duel.wizard(1).f):
		return {}   # (Snowblind)
	var viewer := duel.wizard(1).f
	if viewer.has_meta(&"ord_afterspot") and human.has("pos"):
		var stain: Node = viewer.get_meta(&"ord_afterspot")
		if is_instance_valid(stain) and stain.conceals(viewer,human.pos):
			return {}
	if human.has("slot") and human.slot >= 0 and human.slot < duel.court.wizards.size():
		var bright: Wizard = duel.wizard(human.slot)
		if is_instance_valid(bright) and preload("res://scripts/duel/pairs/flare_reveal.gd").marked(bright.f):
			return human
	if perception:
		var echo:Variant=perception.perceived(human)
		if echo is Dictionary:
			return echo
	var m: Dictionary = mirrors.get(human.slot, {})
	if m.get("id","")=="illusion" and duel.wizard(1).f.has_meta(&"ord_clear_mind"):
		return human
	if m.is_empty() or duel.clock >= float(m.end):
		return human
	if m.id == "shadow":
		return {}
	if not _clear(duel.wizard(1).f.torso.global_position, m.pos):
		return human
	var fake := human.duplicate()
	for key in ["head", "arm", "pos"]:
		fake[key] += m.pos - human.pos
	fake.vel = Vector3.ZERO
	fake.orb = {}
	fake.drawing = false
	fake.colors = []
	fake.erase("pair")
	return fake


func _debris(id: String, at: Vector3, axis: Vector3, k: float, debris: Dictionary) -> int:
	if id not in ["metal", "animation", "necromancy", "sound", "levitation", "gravity", "air", "blades"]:
		return 0
	var count := 0
	for p: SolidPieces.Piece in duel.court.solid.pieces:
		if debris.size() >= int(cfg.max_props):
			break
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or debris.has(p.id) \
				or p.pos.distance_to(at) > float(cfg.radius_m) or not _clear(at, p.pos):
			continue
		if id == "metal" and p.cls not in ["metal", "edge"]:
			continue
		if id == "necromancy" and p.cls != "bone":
			continue
		var inward := p.pos.direction_to(at)
		var direction := Vector3.UP
		match id:
			"sound": direction -= inward
			"gravity", "metal": direction += inward
			"air", "animation": direction += axis
			"blades": direction += axis.cross(Vector3.UP)
			"necromancy": direction = Vector3.UP * 1.6 + inward
		debris[p.id] = true
		p.hits = maxi(p.hits, 1) # Spent props can never deal a second blow.
		p.ground = false
		p.state = SolidPieces.LOOSE
		p.vel = direction.normalized() * float(cfg.dv_mps) * k
		p.rest_t = 0.0
		count += 1
	return count
