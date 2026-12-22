extends CreatureBrain
## The Glyph Moth (docs/bestiary/glyph_moth.md, data/creatures/bestiary/glyph_moth.json) on the shared framework: a 0.18 kg swarm
## animal drawn to wand light. Spells are physical first (every push throws it; Knockback, HitChips, CreatureReact); then its rules:
##   clock    the line's age since its last comma (a stop of casting.comma_pause_s, after which the pen moved again); a dot is no
##            reset and the end-of-stroke dwell counts. It reads only time, never which glyph is drawn
##   A1 bite  line_bite: at bite_at - telegraph (the tier's bite_at_s) the nearest free moth within dart reach takes the stroke's one
##            bite token, darts at 7 m/s to the newest segment (the wand tip), lands flat, wings open, eyespots flare; at bite_at it
##            bites: the stroke ends there as if released (CasterInput.release: the recognizer judges what was drawn, a dwell's
##            charge so far). A comma or the stroke's end first drops the commit; any hit on the committed moth loses the bite
##   A2 perch orb_perch (tier): a charged orb waiting at the tip (Kit.held_orb) and no stroke: it hovers 0.4 s, lands; every
##            drain_step_s the charge falls charge_step; when the orb is fired the moth rides it and burns
##   A3       swarm_flutter (tier): min_moths at one wizard and nothing to bite: a ring over his head for 2 s, the line shakes
##            (Director.disrupt tremor), wing touches of 0.36 N s
##   wear     any hit of kill_Ns or more, 35% of its cells, the head, both forewings, thrown into a wall at wall_kill_mps, fire within
##            1.5 m for 0.3 s; one forewing gone: it spirals down and crawls; a hindwing gone: turn rate halved
##   AI       drift -> circle the wand hand at 1.35 m (a seeded 0.15 m jitter at 3 Hz) -> commit / perch / flutter; lured by light,
##            grounded by water and gravity, fled by psychic and sound

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const CHMAP := {"forewing_l": "forewing_left.h", "forewing_r": "forewing_right.h", "hindwing_l": "hindwing_left.h", "hindwing_r": "hindwing_right.h"}
const EYESPOT := Color("f8d0ae")
const TOKEN := "moth_bite"

var jitter := 0.0
var prev_v := Vector3.ZERO
var burn_t := 0.0
var perch_t := 0.0
var flap := 0.0
var master := false
var watched: ChargedSpell
var wand := ""


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/glyph_moth.gd"), difficulty, CHMAP)
	a.memory.state = "drift"
	a.memory.bites = 0
	if not bool(Kit.tv(a, "perch", false)):
		a.moves.list.erase("orb_perch")
	if not bool(Kit.tv(a, "flutter", false)):
		a.moves.list.erase("swarm_flutter")
	# (its bite fires at the tier's bite_at: commit = bite_at - the bite's tell, so the move's tell is the commit window)
	a.moves.volume = func(_c: Creature, _m: Dictionary): return [Vector3(0, -1000, 0), 0.01]
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	# The Mother's extra hunter belongs to her own group of sippers.
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="MothHall" \
			and owner.director.room==CreatureDirector.index_of("glyph_moth")
	speed = Kit.f(owner, "locomotion.flutter.speed_mps", 2.8)
	jitter = float(owner.serial) * 2.1


# ------------------------------------------------------------------------------------------------ the line's clock

## Seconds of line since the last comma (a gap of casting.comma_pause_s between samples, the pen moving again after it); 0 when no
## stroke is drawn. The trailing stop (a dwell) is not a comma: nothing was drawn after it.
static func line_clock(a: Creature) -> float:
	var d = Kit.director_of(a)
	if d == null or not d.drawing():
		return 0.0
	var ci = d.yard.caster
	var st: Stroke = ci.stroke
	if st == null:
		return 0.0
	var comma := Tuning.f("casting.comma_pause_s")
	var start := 0.0
	var ts := st.times
	for i in range(1, ts.size()):
		if ts[i] - ts[i - 1] >= comma - 0.0001:
			start = ts[i]
	return ci.stroke_time() - start


static func stroke_n(a: Creature) -> int:
	var d = Kit.director_of(a)
	return int(d.yard.caster.strokes_begun) if d != null else -1


func bite_at() -> float:
	return float(Kit.tv(c, "bite_at_s", Kit.f(c, "attacks.line_bite.bite_at_s", 1.0)))


func commit_at() -> float:
	return bite_at() - Kit.tell_for(c, "line_bite")


func _token() -> Dictionary:
	var d = Kit.director_of(c)
	var tok: Variant = d.get_meta(TOKEN, {}) if d != null else {}
	return tok if tok is Dictionary else {}


func _owns_token() -> bool:
	var tok := _token()
	return int(tok.get("stroke", -1)) == stroke_n(c) and int(tok.get("serial", -1)) == c.serial


func _take_token() -> bool:
	var d = Kit.director_of(c)
	if d == null:
		return false
	var tok := _token()
	if int(tok.get("stroke", -1)) == stroke_n(c):
		return int(tok.get("serial", -1)) == c.serial
	d.set_meta(TOKEN, {"stroke": stroke_n(c), "serial": c.serial, "committed_at": line_clock(c)})
	return true


# ------------------------------------------------------------------------------------------------ the trial's spells

func cast(_a: Creature, school: String, _form: String, _power: float, aim: Vector3, payload: String) -> void:
	if not c.alive:
		return
	if watched!=null and c.director.last_cast==watched.ev and _landed(Kit.tip(c)):
		_die("burned")
		return
	# (a light spell's glow within 6 m lures it 5 s)
	if "light" in [school, payload] and aim.distance_to(c.pos()) <= Kit.f(c, "schools_rules.lure_radius_m", 6.0):
		c.memory.lured_until = c.age + Kit.f(c, "schools_rules.lure_s", 5.0)
		c.memory.lure = aim + Vector3.UP * 0.4
		Kit.cue(c, "lured")


func hit(_a: Creature, school: String, _form: String, _power: float, _at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var pair := [school, payload]
	# (the committed moth loses its bite: the token stays used, the stroke is not bitten)
	if c.moves.busy():
		c.moves.interrupt("hit")
	var k: Dictionary = c.last_knock
	var take := maxf(float(k.get("take", 1.0)), 0.01)
	var P := float(k.get("P", 0.0)) / take
	if P >= KnockbackModel.hit_P(Kit.f(c, "body.wear.kill_Ns", 2.0), 1.0) - 0.0001:
		_die("struck")
		return
	if "fire" in pair:
		_die("burned")
		return
	if "ice" in pair:
		_die("frozen")
		return
	if "water" in pair or "gravity" in pair:
		c.memory.grounded_until = c.age + 6.0
	if "psychic" in pair or "sound" in pair:
		c.memory.flee_until = c.age + 5.0
	_wear()


func _wear() -> void:
	if not c.alive:
		return
	if c.lost_fraction() >= Kit.f(c, "body.wear.cells_lost_dead", 0.35):
		_die("worn")
	elif not c.active_part("head"):
		_die("head")
	elif not c.active_part("abdomen"):
		_die("abdomen")
	elif not c.active_part("forewing_left") and not c.active_part("forewing_right"):
		_die("wings")


func _die(why: String) -> void:
	if not c.alive:
		return
	c.memory.died = why
	Kit.cue(c, "death_" + why)
	if why == "burned":
		for i in 6:
			Kit.mote(c, c.pos(), Color("ff8a2a"), 0.03, Vector3(cos(i), 1.5, sin(i)) * 0.6, 0.6)
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


# ------------------------------------------------------------------------------------------------ the brain

func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_wear()
	if not c.alive:
		return
	_wall_check()
	if not c.alive:
		return
	flap += dt
	var w := Kit.wiz(c)
	target = w if w != null and w.alive else null
	if _fire_near(dt):
		return
	var one_wing := c.active_part("forewing_left") != c.active_part("forewing_right")
	if one_wing or c.age < float(c.memory.get("grounded_until", -1.0)):
		_ground(dt, one_wing)
		return
	c.torso.gravity_scale = 0.0
	var rx := c.rx
	if rx != null and (rx.busy() or rx.lying()):
		go("hurt")
		c.memory.state = "thrown"
		return
	if c.moves.busy():
		if master and c.moves.cur.phase!="recover":
			c.memory.chain_until = c.age+0.20
		_in_move(dt)
		return
	var hand := Kit.tip(c)
	if c.age < float(c.memory.get("flee_until", -1.0)) and target != null:
		go("approach")
		c.memory.state = "flee"
		var away := c.pos() - target.torso.global_position
		away.y = 0.0
		c.seek(c.pos() + away.normalized() * 3.0 + Vector3.UP * 0.5, speed, dt)
		return
	if c.age < float(c.memory.get("lured_until", -1.0)):
		go("approach")
		c.memory.state = "lured"
		c.seek(c.memory.lure, speed, dt)
		return
	if target == null:
		go("idle")
		c.memory.state = "drift"
		c.seek(c.home + Vector3(sin(clock * 0.7 + jitter), 0.0, cos(clock * 0.5 + jitter)) * 0.6, Kit.f(c, "locomotion.glide.speed_mps", 1.5), dt)
		return
	if master and (c.age<0.65 or c.director.challenge.lane_due() or c.director.challenge.phase=="fade" or _other_attack()):
		_circle(dt,hand)
		return
	# the bite: one token per stroke; the nearest moth in dart reach commits at bite_at - tell
	var lc := line_clock(c)
	if Kit.drawing(c) and lc >= commit_at() - 0.0001 and lc < bite_at() and c.moves.list.has("line_bite") and c.moves.ready("line_bite"):
		if c.pos().distance_to(hand) <= Kit.f(c, "attacks.line_bite.dart_reach_m", 1.75) and _nearest_free(hand) and _take_token():
			if c.moves.start("line_bite", target):
				c.memory.state = "commit_bite"
				c.memory.bite_stroke = stroke_n(c)
				go("attack")
				Kit.cue(c, "commit")
				return
	# the perch: an orb waiting and no stroke
	if not Kit.drawing(c) and c.moves.ready("orb_perch") and c.pos().distance_to(hand)<=4.0 \
			and _perched_count()==0 and _can_perch(hand):
		if c.moves.start("orb_perch", target):
			c.memory.state = "perch"
			go("attack")
			return
	# the flutter: min_moths at this wizard and nothing to bite
	if not Kit.drawing(c) and c.moves.ready("swarm_flutter") and _swarm_at(hand) >= int(Kit.f(c, "attacks.swarm_flutter.min_moths", 3)) \
			and (not master or _free_swarm()):
		if c.moves.start("swarm_flutter", target):
			c.memory.state = "flutter"
			go("attack")
			return
	_circle(dt, hand)


## Circle the wand hand at 1.35 m with a seeded jitter (moths never fly straight); a drawing wizard's light pulls them closer and up.
func _circle(dt: float, hand: Vector3) -> void:
	go("strafe")
	c.memory.state = "circle"
	var t := clock * 1.1 + jitter
	var turn := 1.0 if c.active_part("hindwing_left") and c.active_part("hindwing_right") else 0.5
	var r := 1.35
	var g := hand + Vector3(cos(t * turn) * r, 0.25 + 0.15 * sin(3.0 * TAU * clock * 0.33 + jitter), sin(t * turn) * r)
	g += Vector3(sin(clock * 3.0 * TAU / 3.0 + jitter), 0.0, cos(clock * 2.3 + jitter * 1.3)) * 0.15
	c.seek(g, speed, dt)
	c.face(hand, dt)


func _nearest_free(hand: Vector3) -> bool:
	var d = Kit.director_of(c)
	if d == null:
		return true
	var mine := c.pos().distance_to(hand)
	for o: Creature in d.active:
		if o == c or o.cid != c.cid or not o.alive:
			continue
		if o.pos().distance_to(hand) < mine - 0.0001 and o.pos().distance_to(hand) <= Kit.f(c, "attacks.line_bite.dart_reach_m", 1.75) \
				and o.brain != null and String(o.memory.get("state", "")) == "circle":
			return false
	return true


func _swarm_at(hand: Vector3) -> int:
	var d = Kit.director_of(c)
	if d == null:
		return 1
	var n := 0
	for o: Creature in d.active:
		if o.cid == c.cid and o.alive and o.pos().distance_to(hand) <= 2.5:
			n += 1
	return n


func _perched_count() -> int:
	var d = Kit.director_of(c)
	if d == null:
		return 0
	var n := 0
	for o: Creature in d.active:
		if o != c and o.cid == c.cid and o.alive and String(o.memory.get("state", "")) == "perch":
			n += 1
	return n


## One flock, one windup. A new charge cannot start a perch during a
## flutter and the wizard can break one bite without facing four more.
func _other_attack() -> bool:
	for o: Creature in c.director.active:
		if o!=c and o.cid==c.cid and o.moves.busy() and o.moves.cur.phase!="recover":
			return true
	return false


## Flutter's cooldown belongs to the whole flock.
func _free_swarm() -> bool:
	if c.director.caster.charge!=null or Kit.warded(c):
		return false
	for o: Creature in c.director.active:
		if o.cid==c.cid and o!=c and (o.moves.busy() or not o.moves.ready("swarm_flutter")):
			return false
	return true


func _in_move(dt: float) -> void:
	go("attack")
	var id := String(c.moves.cur.id)
	var hand := Kit.tip(c)
	match id:
		"line_bite":
			# a comma (the clock reset) or the stroke's end before the bite drops the commit
			if not Kit.drawing(c) or stroke_n(c) != int(c.memory.get("bite_stroke", -1)) or line_clock(c) < commit_at() - 0.05:
				c.moves.interrupt("comma" if Kit.drawing(c) else "released")
				return
			c.seek(hand + Vector3.UP * 0.04, Kit.f(c, "locomotion.dart.speed_mps", 7.0), dt)   # (the dart: wings swept back)
			c.face(hand + (hand - c.pos()), dt)
			if not Kit.drawing(c):
				return
			if c.anim != null:
				var flare := clampf((line_clock(c) - commit_at()) / maxf(bite_at() - commit_at(), 0.01), 0.0, 1.0)
				var eyes := Kit.glow_node(c, "eyespots", Kit.part_mesh(c, "ruff"), Vector3(0.05, 0.01, 0.05), EYESPOT, Vector3(0, 0.03, 0), true)
				Kit.set_glow(eyes, EYESPOT, 1.0 + 4.0 * flare)
		"orb_perch":
			if master:
				_perch(dt,hand)
				return
			var orb := Kit.held_orb(c)
			c.seek(hand + Vector3.UP * (0.12 if String(c.moves.cur.phase) == "tell" else 0.05), speed, dt)
			if orb.is_empty() and String(c.moves.cur.phase) != "tell":
				_die("burned")   # (the orb was fired with it on: it rides it and burns)
				return
			if String(c.moves.cur.phase) == "active":
				perch_t += dt
				var step := Kit.f(c, "attacks.orb_perch.drain_step_s", 0.5)
				if perch_t >= step - 0.0001:
					perch_t -= step
					_drain_orb(orb)
		"swarm_flutter":
			var w := Kit.wiz(c)
			var head: Vector3 = hand + Vector3.UP * 0.4
			if w != null and w.by_name.has("head"):
				head = (w.by_name["head"] as VoxelPart).global_position
			var t := clock * 4.0 + jitter
			c.seek(head + Vector3(cos(t) * 0.35, 0.3, sin(t) * 0.35), speed, dt)
			if String(c.moves.cur.phase) == "active":
				var d = Kit.director_of(c)
				if d != null:
					d.disrupt("tremor", 0.2, Kit.f(c, "attacks.swarm_flutter.tremor", 0.01))


func _can_perch(hand: Vector3) -> bool:
	if not master:
		return not Kit.held_orb(c).is_empty()
	return c.director.caster.charge!=null and not Kit.warded(c) and c.director.projectiles._ray(c.pos(),hand).is_empty()


func _landed(hand: Vector3) -> bool:
	return c.moves.active() and c.pos().distance_to(hand)<=0.62 and wand==Kit.wand_side(c) \
			and not Kit.warded(c) and c.director.projectiles._ray(c.pos(),hand).is_empty()


func _perch(dt: float, hand: Vector3) -> void:
	if c.moves.cur.phase=="recover":
		return
	if watched==null or c.director.caster.charge!=watched or Kit.warded(c) or wand!=Kit.wand_side(c):
		c.moves.interrupt("dislodged")
		return
	c.seek(hand+Vector3.UP*0.05,Kit.f(c,"locomotion.dart.speed_mps",7.0),dt)
	if not _landed(hand):
		perch_t = 0.0
		return
	perch_t += dt
	var step := Kit.f(c,"attacks.orb_perch.drain_step_s",0.5)
	if perch_t>=step-0.0001:
		perch_t -= step
		_sip(watched.ev.spec)


## Reduce a paid spell in place. Its price, aim window and school stay
## intact. ChargeRules reads the original momentum again on the fire click.
func _sip(spec: SpellSpec) -> void:
	var ratio := 1.0
	if spec.charge>1.0:
		var old := spec.charge
		spec.charge = maxf(1.0,old-Kit.f(c,"attacks.orb_perch.charge_step",0.25))
		ratio = spec.charge/old
		spec.power *= ratio
	elif spec.size_class>RecognitionResult.Size.SMALL:
		var size := spec.size_class
		var radius := Tuning.arr("spell.size_radius")
		var mass := Tuning.arr("spell.size_mass")
		spec.size_class -= 1
		spec.radius_m *= float(radius[size-1])/float(radius[size])
		ratio = float(mass[size-1])/float(mass[size])
	else:
		return
	spec.mass_kg *= ratio
	var ex := Grammar.extras(spec)
	for key in ["momentum","momentum0","cover_momentum"]:
		if ex.has(key):
			ex[key] = float(ex[key])*ratio
	Kit.cue(c,"perch_drain")
	for i in 4:
		Kit.mote(c,Kit.tip(c),EYESPOT,0.04,Vector3(cos(i*1.57),1.2,sin(i*1.57))*0.46,0.36)


func _drain_orb(orb: Dictionary) -> void:
	var d = Kit.director_of(c)
	if d == null or orb.is_empty():
		return
	var ch := float(orb.get("charge", 1.0)) - Kit.f(c, "attacks.orb_perch.charge_step", 0.25)
	if ch < 1.0:
		ch = 1.0
		var sizes := ["small", "medium", "great"]
		var i := sizes.find(String(orb.get("size", "medium")))
		orb.size = sizes[maxi(0, i - 1)]
	orb.charge = ch
	d.set_meta("held_orb", orb)
	Kit.cue(c, "perch_drain")


func on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["line_bite", "active"]:
			if master and (c.pos().distance_to(Kit.tip(c))>0.62 or not c.director.projectiles._ray(c.pos(),Kit.tip(c)).is_empty()):
				return
			if Kit.drawing(c) and _owns_token() and stroke_n(c) == int(c.memory.get("bite_stroke", -1)):
				c.memory.bit_at = line_clock(c)
				c.memory.bites = int(c.memory.bites) + 1
				Kit.release_stroke(c)
				Kit.cue(c, "bite")
				Kit.mote(c, Kit.tip(c), EYESPOT, 0.04, Vector3.UP * 0.5, 0.4)
		["swarm_flutter", "active"]:
			var w := Kit.wiz(c)
			if w != null and w.by_name.has("head"):
				var head: VoxelPart = w.by_name["head"]
				Kit.blow(c, head, Kit.f(c, "attacks.swarm_flutter.push.J_Ns", 0.36), "push", head.global_position, head.global_position - c.pos(), "beasts")
		["orb_perch", "tell"]:
			if master:
				watched = c.director.caster.charge
				wand = Kit.wand_side(c)
				Kit.streak(c,c.pos(),Kit.tip(c),EYESPOT,0.04,c.telegraph)
		["orb_perch", "active"]:
			perch_t = 0.0
		[_, "done"], [_, "interrupted"]:
			watched = null
			c.memory.state = "circle"
			var eyes := Kit.glow_node(c, "eyespots", Kit.part_mesh(c, "ruff"), Vector3(0.05, 0.01, 0.05), EYESPOT, Vector3(0, 0.03, 0), true)
			Kit.set_glow(eyes, EYESPOT, 1.0)


## Fire within 1.5 m draws it in; 0.3 s in the flame and it burns.
func _fire_near(dt: float) -> bool:
	var d = Kit.director_of(c)
	if d == null or d.projectiles == null:
		return false
	var r := Kit.f(c, "schools_rules.fire_draw_m", 1.5)
	for s: Dictionary in d.projectiles._shots:
		if (String(s.school) == "fire" or String(s.get("payload", "")) == "fire") and (s.pos as Vector3).distance_to(c.pos()) <= r:
			burn_t += dt
			c.memory.state = "drawn_to_fire"
			c.seek(s.pos, Kit.f(c, "locomotion.dart.speed_mps", 7.0), dt)
			if burn_t >= Kit.f(c, "schools_rules.fire_burn_s", 0.3) - 0.0001:
				_die("burned")
			return true
	burn_t = 0.0
	return false


## Thrown into a wall or a prop at wall_kill_mps or more: dead (its speed lost in one step without a spell on it).
func _wall_check() -> void:
	var v := c.torso.linear_velocity
	if prev_v.length() >= Kit.f(c, "body.poise.wall_kill_mps", 4.0) and v.length() < prev_v.length() * 0.4 and since > 0.02:
		c.memory.wall_hit_mps = prev_v.length()
		_die("wall")
	prev_v = v


## Wet, pulled down or one forewing gone: gravity on, a falling spiral, then it crawls (wings dragging).
func _ground(dt: float, spiral: bool) -> void:
	go("down")
	c.torso.gravity_scale = 1.0
	c.memory.state = "spiral" if spiral and c.pos().y > 0.2 else "grounded"
	if spiral and c.pos().y > 0.2:
		c.torso.apply_central_impulse(Vector3(cos(clock * 6.0), 0.0, sin(clock * 6.0)) * c.total_mass() * dt * 4.0)
	elif target != null:
		var to := target.torso.global_position - c.pos()
		to.y = 0.0
		c.torso.linear_velocity.x = to.normalized().x * Kit.f(c, "locomotion.crawl.speed_mps", 0.1)
		c.torso.linear_velocity.z = to.normalized().z * Kit.f(c, "locomotion.crawl.speed_mps", 0.1)


## Its visible wingbeat (a drawn layer keyed on twos, flight is a force on the ruff, not the flapping bodies): flap at 3.75 Hz, swept
## back on the dart, flat and open on the line, small at the perch.
func idle(_dt: float) -> void:
	pass
