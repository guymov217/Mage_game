class_name DuelSpells
extends Node
## The duel's executor (docs/style/spell_look_audit.md section 5 step 1): every cast the Caster releases in a duel is played
## through the ONE presentation path (SpellPresenter) as the physical spell itself (draw_only off: docs/tech/spell_physics.md):
##   Bolt   SpellFx's live SolidPieces / EnergyBody piece (SpellPhysics.bolt): it meets the first thing in its way, the law
##          pushes and strikes there, and the school's impact plays at that contact. Copies fan by spec.spread_deg.
##   Burst  BurstFx's cone: what stands in it is struck by its unblocked share (SpellPhysics.blast_share); a foe in the cone
##          takes the area blow (HitQueue.push_area: Knockback.on_blast throws him from the cone's root).
##   Beam   BeamFx: its contact is SpellPhysics.beam_contact (cover stops it), every tick one window of the flux through
##          SpellPhysics.beam_window (one blow on a wizard, Breakables summed, props pushed).
##   Wall   WallFx: the curtains of fire, water, air and telekinesis are SpellPhysics media; earth and ice its Breakables.
##   Nova   NovaFx's wave from the caster's feet: the foes in its radius take the area blow when the front reaches them.
##   Rune   RuneTrap carves the mechanic (data/runes.json), RuneFx is its look (RuneTrap.attach_fx; the floor sigil is
##          vfx/rune-sigils', the mechanics combat/runes').
##   Raise / Imbue are available in trials and in the unrestricted court via the presenter.
## Attached by the duel's entry points (main.gd, AcademySession), never by Courtyard.open itself: the trials have their own
## executor (CreatureSpells), and the gate's courtyard tests cast nothing through it unless they attach it. The stage is
## any duel stage that lists its `wizards` (the Courtyard; a probe's stage, tests/spell_look_wired_film.gd); its `casting`
## (a Caster), when it has one, is connected.

const SpellMix = preload("res://scripts/spells/spell_mix.gd")
const BladeWall = preload("res://scripts/spells/blade_wall.gd")
const DuelRaise = preload("res://scripts/spells/duel_raise.gd")

## Observation only. There is one release per drawing, even for a fan of bolts.
signal released(ev: CastEvent, effects: Array)
signal contacted(ev: CastEvent, surface: String)

static var current: DuelSpells

var court: Node3D                    # the duel stage: its `wizards` (Wizard), its `casting` (Caster) if any
var _walls := {}                    # slot -> live walls, oldest first
var casts := 0                       # casts executed (tests)
var team_cast: RefCounted           # per-round authority, private pairs only


static func attach(c: Node3D) -> DuelSpells:
	var x := DuelSpells.new()
	x.name = "DuelSpells"
	x.court = c
	c.add_child(x)
	var cs: Variant = c.get("casting")
	if cs is Caster and not (cs as Caster).cast.is_connected(x.execute):
		(cs as Caster).cast.connect(x.execute)
	return x


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## Open battles replace bodies while a spell can still be active. Preserve
## ownership, not wounds or holds. Never restart a timer or rewrite the
## original cast event. A rune in its warning beat has already left the
## waiting list, so include all traps belonging to this court.
func rebind_owner(old: Wizard, fresh: Wizard) -> void:
	for node in court.get_children():
		if node.is_queued_for_deletion():
			continue
		if node is RuneTrap and node.caster == old.f:
			node.caster = fresh.f
			if is_instance_valid(node.fx):
				node.fx.set_meta("caster_fighter", fresh.f)
		elif node is DuelRaise and node.caster == old.f:
			if node.guarding:
				# A blade that orbited the old body cannot follow it home.
				node.retire()
				continue
			node.caster = fresh.f
			node.set_meta("raised_by", fresh.f.get_instance_id())
			if is_instance_valid(node.fx):
				node.fx.set_meta("caster_fighter", fresh.f)
		elif node is SolidPieces:
			for piece: SolidPieces.Piece in node.pieces:
				if piece.caster == old.f:
					piece.caster = fresh.f
		elif node is SpellPhysics:
			for front: Dictionary in node.fronts:
				if front.caster == old.f:
					front.caster = fresh.f
	for node in get_children():
		if node is SpellMix and node.source == old.f:
			node.source = fresh.f
		elif node is BladeWall and node.caster == old.f:
			node.caster = fresh.f
	for wall in _walls.get(old.slot, []):
		if is_instance_valid(wall) and not wall.done:
			wall.set_meta("caster_fighter", fresh.f)


## The wizards `w` fights (their Fighters, alive).
func foes_of(w: Wizard) -> Array:
	var out := []
	if court == null:
		return out
	var duel := court.get_parent() as DuelMatch
	var allied := duel != null and bool(duel.opts.get("coop", false))
	for o: Wizard in (court.get("wizards") as Array):
		if not allied and o != w and is_instance_valid(o) and o.f != null and is_instance_valid(o.f) and o.f.torso != null:
			out.append(o.f)
	var visitors := court.get_node_or_null("OpenCreatures")
	if visitors != null:
		for actor: Creature in visitors.active:
			if actor.alive and not (duel != null and duel.rector and w != null and actor.memory.get("summoner",-1) == w.slot):
				out.append(actor)
	return out


## The charge preview already counts the caster's oldest wall as replaced.
## Give the live cover the same lifetime, independent of the other duellist.
func _track_wall(slot: int, fx: SpellFx) -> void:
	if not is_instance_valid(fx):
		return
	var standing: Array = _walls.get(slot, [])
	standing = standing.filter(func(old):
		return is_instance_valid(old) and not old.done and (old.wall == null or old.wall.break_f < 0))
	standing.append(fx)
	while standing.size() > Tuning.i("duel.max_walls"):
		var old: SpellFx = standing.pop_front()
		if not old._wall_med.is_empty():
			old._wall_med["until"] = -INF
		if old.wall != null and old.wall.rows > 0:
			old.wall.start_break(false, Vector3.ZERO)
		else:
			SpellPresenter.drop(old)
	_walls[slot] = standing


## One cast, as it left the wand. Returns the effect played (the first copy's), or null.
func execute(ev: CastEvent) -> SpellFx:
	if team_cast != null:
		team_cast.offer(ev)
	var copies := []
	var fx := _play_cast(ev, copies)
	if fx != null and copies.is_empty():
		copies.append(fx)
	if ev != null and ev.spec != null:
		released.emit(ev, copies)
	return fx


func _play_cast(ev: CastEvent, copies: Array) -> SpellFx:
	if ev == null or ev.spec == null or court == null or not is_instance_valid(court):
		return null
	var s := ev.spec
	var d := SpellPresenter.director(court)
	if d == null:
		return null
	d.floor_y = 0.0
	casts += 1
	var me: Fighter = ev.caster.f if ev.caster != null else null
	var player := ev.slot == 0
	var base := {"caster_fighter": me, "view": "caster" if player else "", "threat": not player}
	if s.backfire:
		# (the school blows up at the wand: SpellFx's backfire variant, bible 3.3; its cost is the Caster's, CastEvent)
		base["draw_only"] = true
		var b := SpellPresenter.play(d, "bolt", SpellPresenter.opts_of(s, ev.tip, ev.tip + ev.aim_dir, base))
		if b != null:
			b.strike(ev.tip, -ev.aim_dir, "none")
		return b
	if court.has_node("UniquePairs") and court.get_node("UniquePairs").launch(ev):
		return null   # (a pair that owns its whole spell: docs/tech/unique_pairs.md)
	if s.form == "mark" and court.has_node("FriendsMagic"):
		return court.get_node("FriendsMagic").mark(ev, copies)
	if s.form == "mark" and court.has_node("SchoolMarks"):
		return court.get_node("SchoolMarks").launch(ev, copies)
	if s.form == "tether" and court.has_node("FriendsMagic"):
		return court.get_node("FriendsMagic").tether(ev, copies)
	if s.form == "tether" and court.has_node("SchoolTether"):
		return court.get_node("SchoolTether").launch(ev, copies)
	if s.form == "orbit" and court.has_node("FriendsMagic"):
		return court.get_node("FriendsMagic").orbit(ev, copies)
	if s.form == "orbit" and court.has_node("SchoolOrbit"):
		return court.get_node("SchoolOrbit").launch(ev, copies)
	if s.form == "bolt":
		var duel := court.get_parent() as DuelMatch
		# Academy counters compare the incoming body with the glyph the
		# defender saw. A fallback drawing must not change its school.
		if duel != null and not duel.networked and s.payload.is_empty() and (duel.rector or \
				(duel.opts.get("rival_lesson","")==s.subject and court.has_node("RivalLesson"))):
			base["academy_bolt"] = SpellPresenter.trial_signature(s.subject,"",0.09)
		if duel != null and duel.rector and duel.round_i == 3 and s.subject == "beasts":
			var flock := court.get_node_or_null("OpenCreatures")
			if flock != null and flock.has_method("summon_cast") and flock.summon_cast(ev):
				return null
		var friends := court.get_node_or_null("FriendsMagic")
		if friends != null and friends.launch(ev):
			return null
		var magic := court.get_node_or_null("PartyMagic")
		if magic != null and magic.experimental(ev):
			return null
	var mix: Variant = null
	var profile := SpellMix.profile(s)
	if not profile.is_empty() and s.form in SpellPresenter.FORMS_FX:
		mix = SpellMix.new()
		add_child(mix)
		mix.begin(ev, profile)
		base["mix_cast"] = mix
	match s.form:
		"bolt":
			var first: SpellFx = null
			var dist := maxf(ev.tip.distance_to(ev.lock_point), 1.0)
			for i in maxi(1, s.copies):
				var off := s.spread_deg * (float(i) - (maxi(1, s.copies) - 1) * 0.5)
				var aim := ev.aim_dir.rotated(Vector3.UP, deg_to_rad(off)).normalized()
				var fx := SpellPresenter.play(d, "bolt", SpellPresenter.opts_of(s, ev.tip, ev.tip + aim * dist, base))
				if fx != null:
					copies.append(fx)
				if first == null:
					first = fx
			return first
		"burst":
			var o := SpellPresenter.opts_of(s, ev.tip, ev.lock_point, base)
			var cs := []
			for f: Fighter in foes_of(ev.caster):
				var foe: Fighter = f
				var hit := func(_fx: SpellFx, at: Vector3, n: Vector3, J: float) -> void: _area(ev, foe, ev.tip, at, -n, J, s.radius_m, mix)
				cs.append({"at": foe.torso.global_position, "surface": "body", "on_hit": hit})
			o["contacts"] = cs
			return SpellPresenter.play(d, "burst", o)
		"beam":
			var acc := {}
			var last := {}
			var flux := float(Grammar.extras(s).get("flux", Grammar.extras(s).get("momentum", 0.0)))
			var speed := _speed(s)
			var lock := ev.lock_point
			var aim_fn := ev.aim_fn
			if not aim_fn.is_valid():
				aim_fn = func(_t: float) -> Vector3: return lock
			var contact_fn := func(origin: Vector3, dir: Vector3, max_m: float) -> Dictionary:
				var c := SpellPhysics.beam_contact(origin, origin + dir * max_m, me)
				last.clear()
				if c.is_empty():
					return {"hit": false, "point": origin + dir * max_m, "normal": -dir, "surface": "none", "collider": null}
				last.merge(c)
				return {"hit": true, "point": c.at, "normal": c.n, "surface": SpellPresenter.surface_of(c.collider), "collider": c.collider}
			var tick := func(fx: SpellFx, _at: Vector3, _n: Vector3, _J: float) -> void:
				if not last.is_empty():
					var col: Object = last.get("collider")
					if col is VoxelPart or SpellFx._breakable_of(col) != null:
						contacted.emit(ev, SpellPresenter.surface_of(col))
					SpellPhysics.beam_window(fx.id, s.subject, flux, SpellContact.t("beam_agg_s"), speed, last, acc, false, s.charge, mix, fx.cast_heat)
			var o := SpellPresenter.opts_of(s, ev.tip, ev.lock_point, base)
			o.merge({"hold_s": s.duration_s, "held_fn": ev.held_fn, "aim_fn": aim_fn, "contact_fn": contact_fn, "on_impact": tick})
			if ev.caster != null:
				o["tip"] = ev.caster.tip
			# A native Ray also follows the opening that caught this release.
			# A later cuff on the same body cannot inherit a beam already fired.
			if ev.has_meta(&"ord_sleeve_fire") and is_instance_valid(me) and is_instance_valid(ev.caster):
				# The cuff, either body and even the wand can be gone while the
				# final beam frames are still rendering. Capture identities only.
				var sleeve_id := int(ev.get_meta(&"ord_sleeve_fire"))
				var fighter_id := me.get_instance_id()
				var wand_id := ev.caster.get_instance_id()
				var initial := ev.tip
				var along := lock - initial
				var mouth := func() -> Vector3:
					var wand := instance_from_id(wand_id) as Wizard
					var hand := instance_from_id(fighter_id) as Fighter
					if not is_instance_valid(wand):
						return initial
					var tip := wand.tip()
					if is_instance_valid(hand) and hand.has_meta(&"ord_sleeve"):
						var link: Variant = hand.get_meta(&"ord_sleeve")
						if is_instance_valid(link) and link.get_instance_id() == sleeve_id:
							return link.launch_point(hand, tip)
					return tip
				var seek := ev.aim_fn
				o["tip"] = mouth
				o["aim_fn"] = func(t: float) -> Vector3:
					var at: Vector3 = mouth.call()
					var wand := instance_from_id(wand_id) as Wizard
					if not is_instance_valid(wand) or not seek.is_valid():
						return at + along
					var point: Vector3 = seek.call(t)
					return at + (point - wand.tip())
			return SpellPresenter.play(d, "beam", o)
		"wall":
			var at := Vector3(ev.lock_point.x, 0.0, ev.lock_point.z)
			var o := SpellPresenter.opts_of(s, ev.tip, at, base)
			o["meta"] = {"wall_hold_s": s.duration_s, "wall_preview": false}
			var fx := SpellPresenter.play(d, "wall", o)
			_track_wall(ev.slot, fx)
			if s.subject == "blades" and fx != null:
				var curtain := BladeWall.new()
				curtain.ev = ev
				curtain.caster = me
				curtain.fx = fx
				add_child(curtain)
			return fx
		"nova":
			var feet := Vector3(me.torso.global_position.x, 0.0, me.torso.global_position.z) if me != null else Vector3(ev.tip.x, 0.0, ev.tip.z)
			var reach := VfxData.f("vfx.play.body_radius_m")
			var tg := []
			var by := {}
			for f: Fighter in foes_of(ev.caster):
				var p := f.torso.global_position
				if Vector2(p.x - feet.x, p.z - feet.z).length() <= s.radius_m + reach:
					var nm := String(f.name)
					by[nm] = f
					tg.append({"name": nm, "pos": Vector3(p.x, 0.0, p.z), "radius": reach, "surface": "body"})
			var centre := feet
			var on_hit := func(_fx: SpellFx, tgt: Dictionary, at: Vector3, n: Vector3, J: float) -> void:
				var foe: Fighter = by.get(String(tgt.name))
				if foe != null and is_instance_valid(foe):
					_area(ev, foe, centre, at, -n, J, s.radius_m, mix)
			var o := SpellPresenter.opts_of(s, ev.tip, ev.tip + ev.aim_dir, base)
			o.merge({"origin": feet, "targets": tg, "on_hit": on_hit})
			return SpellPresenter.play(d, "nova", o)
		"raise":
			return DuelRaise.play(court, ev, d, base)
		"rune":
			var at := Vector3(ev.lock_point.x, 0.0, ev.lock_point.z)
			var o := SpellPresenter.opts_of(s, ev.tip, at, base)
			o["surface"] = "stone"
			o["meta"] = {"rune_auto": false, "rune_wait_s": s.duration_s, "rune_preview": false}
			var fx := SpellPresenter.play(d, "rune", o)
			var aim := ev.aim_dir
			aim.y = 0.0
			var trap: RuneTrap = null
			if not RuneTrap.row_of(s.subject).is_empty():   # (a school with no rune of its own in data/runes.json: the look only)
				trap = RuneTrap.carve(court, s.subject, at, s.size_class, s.power, me, aim, s.perfect)
			if trap != null and fx != null:
				if mix != null:
					trap.set_meta("mixed_cast", mix)
				trap.attach_fx(fx)
				fx.set_meta("carved", true)
			return fx
	# Imbue is available when the caster permits it outside ranked duels.
	var o := SpellPresenter.opts_of(s, ev.tip, ev.lock_point, base)
	o.merge({"wizard": ev.caster, "hold_s": s.duration_s})
	if s.form == "imbue" and is_instance_valid(ev.caster) and ev.caster.has_meta("practice_imbue"):
		o["imbue_target"] = ev.caster.get_meta("practice_imbue")
	return SpellPresenter.play(d, s.form, o)


## An area blow (Burst, Nova) on `foe` at `at`, its centre `centre`: HitQueue.push_area (Knockback.on_blast throws him from
## the centre; every part in the radius takes its share).
func _area(ev: CastEvent, foe: Fighter, centre: Vector3, at: Vector3, dir: Vector3, J: float, radius: float, mix: Variant = null) -> void:
	var hq := HitQueue.current
	if hq == null or not is_instance_valid(hq) or J <= 0.0 or not is_instance_valid(foe):
		return
	var s := ev.spec
	var ward := DuelWard.of_fighter(foe)
	if ward != null and ward.up:
		var source := ev.caster.f if ev.caster != null else null
		var share := float(SpellPhysics.blast_share(centre, foe, source).share)
		if DuelWard.area_take(foe, centre, share, s.charge, s.subject):
			# The pane pays once. Keep even a breaking blow off the body.
			contacted.emit(ev, "ward")
			Knockback.push_only(foe, J * Tuning.f("defense.ward_push"), dir, centre, s.subject, true)
			return
	var h := HitEvent.new()
	h.caster_id = ev.slot
	h.spell_name = s.name
	h.school = s.subject
	h.kind = s.damage_kind
	h.point = centre
	h.normal = -dir.normalized() if dir.length() > 1e-6 else Vector3.UP
	var v := _speed(s)
	h.velocity = (at - centre).normalized() * v if (at - centre).length() > 1e-6 else dir.normalized() * v
	h.mass_kg = J / v
	h.radius_m = maxf(radius, centre.distance_to(at) + VfxData.f("vfx.play.body_radius_m"))
	h.heat = s.heat
	h.wet = s.wet
	h.charge_e = s.charge_e
	h.time = ev.time
	if is_instance_valid(mix):
		if float(SpellPhysics.blast_share(centre, foe, ev.caster.f if ev.caster != null else null).share) <= 0.0:
			return
		mix.prepare(h, foe, foe.torso, at, dir, J)
	contacted.emit(ev, "body")
	hq.push_area(h, foe)


## The speed a blow's momentum is carried at (a medium Bolt's, the grammar's v_ref).
static func _speed(s: SpellSpec) -> float:
	return s.speed_mps if s.speed_mps > 0.0 else float(Tuning.arr("spell.bolt_speed_mps")[1])
