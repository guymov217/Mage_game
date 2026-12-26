extends CreatureBrain
## The Mana Leech (docs/bestiary/mana_leech.md, data/creatures/bestiary/mana_leech.json) on the shared framework.
##   body     0.7 kg of ringed muscle (seven hinged groups); every spell throws it (the framework's push on its mass); it dies at 40%
##            of its cells lost, a crush, a lightning or arcane hit
##   A1 leap  leap_latch: the coil (tell = the tier's telegraph_s) aims at the wand forearm where it was at the coil's start + lead_s
##            of its motion (a sidestep or a lowered arm makes it miss); the leap is ballistic at the tier's leap_mps; its sucker's
##            volume lands a stab (0.7 kg x 4.5 m/s: tooth pits, cloth first) and it PINS to the part it struck (PinJoint3D)
##   A2 drain latched: drain_per_s mana a second, the arm's accuracy x0.8 (one cap for any number), a sac lights per 5 mana; sated at
##            30 it lets go and crawls away swollen (x1.35, a visual-only scale on the sac rings) to digest 12 s
##            breaks free: a hand swap (thrown off, it flops 0.6 s and may not re-coil on that wizard's new wand arm for 3 s), the
##            Ward (the pane crushes it: dead), fire (lets go, flees 3 s), any blow of latch_break_Ns (4 N s) or more on it, a
##            telekinesis grip, psychic, sound, ice, gravity, life (sated at once)
##   A3 drop  ceiling_drop (tiers with ceiling_drops): hung from a perch (memory.perch), it swings and drips onto the spot under it;
##            a wizard within 1 m of that spot: it lets go and falls onto his head or shoulder, latches, and crawls down to the wand
##            forearm in 0.8 s
##   A4 swarm swarm_cling: a second leech takes another slot (wand upper arm, off forearm, a shin: 4 slots a wizard), coils staggered
##            0.3 s; its throat dot throws a glint on the floor in front of the victim; a leech on a leg slows his walk 10% (30% cap)
##   refund   killed while latched or within 8 s of letting go, its sacs burst and what it drank flies to the nearest wand in 6 m

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const CHMAP := {"sucker": ""}
const SAC_RINGS := ["ring_03", "ring_06", "ring_09", "ring_12", "ring_15", "ring_18"]
const MANA := Color("5b8cff")
const GLOW := Color("bbccff")
const SLOTS := ["fore", "upper", "off", "shin"]
const TAIL_FROM := 12   # (the tail groups ring_12-20 hang behind the root ring_09-11: data/creatures/joints.json, the md's parts table)

var slot := ""
var latch: PinJoint3D = null
var latched_part: VoxelPart = null
var latched_side := ""
var drunk := 0.0
var crawl_t := -1.0
var flee_until := -1.0
var no_recoil := {}          # {side, until}
var sated_until := -1.0
var let_go_at := -INF
var hang_t := 0.0
var drip_t := 0.0
var frozen_until := -1.0
var lifted_until := -1.0
var master := false


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/mana_leech.gd"), difficulty, CHMAP)
	a.memory.state = "dormant"
	a.memory.attached = false
	for id: String in ["leap_latch", "swarm_cling", "ceiling_drop"]:
		if a.moves.list.has(id):
			a.moves.list[id].hit.J_Ns = float(a.moves.list[id].hit.mass_kg) * float(a.moves.list[id].hit.speed_mps)
	a.moves.list.erase("drain")   # (not a strike: the latched state, ticked by the brain)
	if not bool(Kit.tv(a, "ceiling_drops", false)):
		a.moves.list.erase("ceiling_drop")
	a.moves.volume = func(c: Creature, _m: Dictionary): return [c.part_target("ring_00"), 0.09]
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	a.moves.landed.connect(func(id: String, f: Fighter, part: VoxelPart, J: float): (a.brain as CreatureBrain).call("on_landed", id, f, part, J))
	var d = Kit.director_of(a)
	if d != null and d.yard != null and d.yard.hits != null:
		# The yard outlives each brood. Bind to the brain so the signal
		# disconnects with it, without capturing a freed Creature node.
		d.yard.hits.landed.connect(Callable(b, &"_body_hit"))
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="InkVault"
	speed = Kit.f(owner, "locomotion.inchworm.speed_mps", 1.2)


# ------------------------------------------------------------------------------------------------ slots (four a wizard)

func _slots() -> Dictionary:
	var d = Kit.director_of(c)
	if d == null:
		return {}
	if not d.has_meta("leech_slots"):
		d.set_meta("leech_slots", {})
	return d.get_meta("leech_slots")


func _slot_part(f: Fighter, s: String) -> VoxelPart:
	var side := Kit.wand_side(c)
	var other := "L" if side == "R" else "R"
	match s:
		"fore":
			return f.arm[side].fore
		"upper":
			return f.arm[side].upper
		"off":
			return f.arm[other].fore
		"shin":
			return f.by_name.get("shin" + other, f.by_name.get("shinL"))
	return null


## The slot it goes for: the wand forearm first, then the others (a slot held by a live leech is taken); none on that wizard's
## new wand arm for no_recoil_s after it was swapped off.
func _free_slot(f: Fighter) -> String:
	var held: Dictionary = _slots().get(f.get_instance_id(), {})
	for s: String in SLOTS:
		var who: Variant = held.get(s)
		if who is Creature and is_instance_valid(who) and (who as Creature).alive and who != c:
			continue
		if s in ["fore", "upper"] and not no_recoil.is_empty() and c.age < float(no_recoil.until) and String(no_recoil.side) == Kit.wand_side(c):
			continue
		return s
	return ""


func _claim(f: Fighter, s: String) -> void:
	var all := _slots()
	var held: Dictionary = all.get(f.get_instance_id(), {})
	held[s] = c
	all[f.get_instance_id()] = held


func _free(f: Fighter) -> void:
	if f == null:
		return
	var held: Dictionary = _slots().get(f.get_instance_id(), {})
	for s: String in held.keys():
		if held[s] == c:
			held.erase(s)


# ------------------------------------------------------------------------------------------------ the trial's spells

func cast(_a: Creature, school: String, _form: String, _power: float, _aim: Vector3, payload: String) -> void:
	# Fire is born in the wand hand it clings to: the cast scorches it there before the spell leaves the tip (DESIGN).
	if bool(c.memory.attached) and "fire" in [school, payload] and slot in ["fore", "upper"]:
		_let_go("fire")
		flee_until = c.age + 3.0
		var d = Kit.director_of(c)
		if d != null:
			d.impact(c, "fire", _form, 0.5, c.pos(), (c.pos() - d.player()).normalized(), payload)


func hit(_a: Creature, school: String, _form: String, _power: float, _at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var pair := [school, payload]
	if master and c.memory.has("perch"):
		_fall()
	var on := bool(c.memory.attached)
	if "lightning" in pair:
		c.memory.died = "lightning"   # (full of mana: it bursts)
		_die()
		return
	if "arcane" in pair:
		_refund(1.0)                  # (its sacs empty back to the victim)
		drunk = 0.0
		c.memory.died = "drained"
		_die()
		return
	if "fire" in pair:
		if on:
			_let_go("fire")
		flee_until = c.age + 3.0
		if sated_until > c.age:
			_refund(1.0)              # (a sated one pops its sacs)
			drunk = 0.0
	if on and ("water" in pair or "psychic" in pair or "sound" in pair or "gravity" in pair or "telekinesis" in pair):
		_let_go(school)
	if "psychic" in pair:
		flee_until = c.age + 4.0
	if "sound" in pair:
		c.stagger = maxf(c.stagger, 1.5)
	if "ice" in pair:
		frozen_until = c.age + 4.0
		if on:
			_let_go("ice")
	if "gravity" in pair:
		c.stagger = maxf(c.stagger, 3.0)
	if "levitation" in pair:
		lifted_until = c.age + 3.0
	if "life" in pair and on:
		drunk = maxf(drunk, _sated_at())
	_wear()


## A blow on it through the game's path (HitQueue.landed): latch_break_Ns or more tears it off the arm.
func _body_hit(ev: HitEvent, f: Fighter, _p: VoxelPart, _r: Dictionary) -> void:
	if is_instance_valid(c) and c == f and c.brain == self:
		on_blow(ev)


func on_blow(ev: HitEvent) -> void:
	if bool(c.memory.attached) and ev.momentum() >= Kit.f(c, "knock.latch_break_Ns", 4.0) - 0.001:
		_let_go("torn")
	_wear()


func _wear() -> void:
	if c.alive and c.lost_fraction() >= Kit.f(c, "body.wear.cells_lost_dead", 0.4):
		c.memory.died = String(c.memory.get("died", "worn"))
		_die()
	if c.alive:
		_cut()


## Cut in two (docs/bestiary/mana_leech.md 2): a soft body cuts in one stage (react row: every ring severs at once). The piece that keeps
## the sucker and three or more groups lives on split_front_life_s at half drain; anything else writhes and dies. The rings are hinged
## bodies, so the cut ring alone would leave the far side hanging on its hinge: the far side comes away as real pieces here. A cut in the
## tail (ring_12 on) drops the tail and the front lives on; a cut ahead of it takes the sucker's side away and what is left dies (the
## front piece of a cut through the root rings is not kept alive as its own creature: it falls as pieces).
func _cut() -> void:
	var k := -1
	var stages: Dictionary = c.memory.get("sever_stage", {})
	for i in 21:
		if int(stages.get("ring_%02d" % i, 0)) >= 2:
			k = i
			break
	if k < 0:
		if not c.active_part("sucker") and int(c._stock.get("sucker", 0)) > 0:
			c.memory.died = "cut"   # (the sucker torn away: it cannot feed)
			_die()
		return
	if bool(c.memory.get("cut_done", false)):
		if c.age >= float(c.memory.get("cut_until", INF)):
			c.memory.died = "cut"
			_die()
		return
	c.memory.cut_done = true
	c.memory.cut_ring = k
	var tail := k >= TAIL_FROM
	var drop := []
	for key: Vector3i in c.visual.cells:
		var sec := c._section(key)
		var i := int(sec.substr(5)) if sec.begins_with("ring_") else (0 if sec in ["sucker", "mana_stream"] else -1)
		if i >= 0 and ((tail and i > k) or (not tail and i < k)):
			drop.append(key)
	if not drop.is_empty():
		c.erase_cells(drop, true)
	Kit.cue(c, "cut")
	if tail:
		c.memory.cut_until = c.age + Kit.f(c, "body.split_front_life_s", 12.0)
	else:
		c.memory.died = "cut"
		_die()


func _die() -> void:
	if not c.alive:
		return
	var refund := bool(c.memory.attached) or c.age - let_go_at <= Kit.f(c, "body.refund.refund_window_s", 8.0)
	if refund and drunk > 0.0:
		_refund(Kit.f(c, "body.refund.share", 1.0))
	_unpin()
	_free(Kit.wiz(c))
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


## What it drank flies back as motes to the nearest wand within refund_radius_m (the trial's one wizard).
func _refund(share: float) -> void:
	var d = Kit.director_of(c)
	if d == null or drunk <= 0.0:
		return
	if d.hand().distance_to(c.pos()) <= Kit.f(c, "body.refund.refund_radius_m", 6.0):
		var pool: ManaPool = d.caster.pool
		pool.mana = minf(Tuning.f("mana.max"), pool.mana + drunk * share)
		c.memory.refunded = drunk * share
		for i in 6:
			Kit.mote(c, c.pos(), GLOW, 0.03, (d.hand() - c.pos()) / 0.6 + Vector3(0, 0.3 * i, 0), 0.6)


# ------------------------------------------------------------------------------------------------ latch and drain

func _sated_at() -> float:
	return Kit.f(c, "attacks.drain.sated_mana", 30.0)


func _pin(part: VoxelPart, at: Vector3) -> void:
	_unpin()
	var sucker := c.body_for("ring_00")
	if sucker == null or part == null:
		return
	latch = PinJoint3D.new()
	c.add_child(latch)
	latch.global_position = at
	latch.node_a = latch.get_path_to(sucker)
	latch.node_b = latch.get_path_to(part)
	latched_part = part
	latched_side = Kit.wand_side(c)
	c.memory.attached = true
	c.memory.latch = latch
	c.memory.state = "latched"
	Kit.cue(c, "latch")


func _unpin() -> void:
	if latch != null and is_instance_valid(latch):
		latch.queue_free()
	latch = null
	c.memory.erase("latch")
	if bool(c.memory.get("attached", false)):
		var d = Kit.director_of(c)
		if d != null and not _others_latched():
			d.disrupt("leech", 0.0)
	c.memory.attached = false
	latched_part = null


func _others_latched() -> bool:
	var d = Kit.director_of(c)
	for o: Creature in d.active:
		if o != c and o.cid == c.cid and o.alive and bool(o.memory.get("attached", false)):
			return true
	return false


func _let_go(why: String) -> void:
	if not bool(c.memory.attached):
		return
	var w := Kit.wiz(c)
	_unpin()
	_free(w)
	let_go_at = c.age
	c.memory.let_go = why
	Kit.cue(c, "detach")
	if w != null:
		var away := c.pos() - w.torso.global_position
		away.y = 0.0
		c.kick((away.normalized() * 1.5 + Vector3.UP * 1.0) * c.total_mass())
	if why == "swap":
		# (thrown off by a hand swap: it flops flop_s and does not re-coil on the new wand arm for no_recoil_s)
		c.memory.state = "flop"
		c.stagger = maxf(c.stagger, Kit.f(c, "ai.after_swap.flop_s", 0.6))
		no_recoil = {"side": Kit.wand_side(c), "until": c.age + Kit.f(c, "ai.after_swap.no_recoil_s", 3.0)}
	elif why == "sated":
		c.memory.state = "sated"
		sated_until = c.age + Kit.f(c, "attacks.drain.digest_s", 12.0)
	else:
		c.memory.state = "flee" if why == "fire" else "flop"


func _drain(dt: float) -> void:
	var d = Kit.director_of(c)
	if d == null:
		return
	if latched_part == null or not is_instance_valid(latched_part) or latched_part.severed:
		_let_go("lost")
		return
	if Kit.warded(c) and slot != "shin":
		# The Ward raised by the free hand: the pane crushes it (the middle of every ring pressed out as wet pieces).
		var keys: Array = []
		var mid := float(c._grid.y) * 0.5
		for k: Vector3i in c.visual.cells:
			if absf(float(k.y) - mid) < float(c._grid.y) * 0.3:
				keys.append(k)
		c.erase_cells(keys, true, Vector3.UP, "")
		c.memory.died = "crushed"
		Kit.cue(c, "crush")
		_die()
		return
	if slot in ["fore", "upper"] and Kit.wand_side(c) != latched_side:
		_let_go("swap")
		return
	if c.rx != null and c.rx.gripped():
		_let_go("telekinesis")
		return
	var per_s := float(Kit.tv(c, "drain_per_s", 3.0)) * (Kit.f(c, "body.split_front_drain_k", 0.5) if c.memory.has("cut_until") else 1.0)
	var before: float = d.caster.pool.mana
	var got: float = d.caster.pool.drain(per_s * dt) if d.caster.pool.has_method("drain") else 0.0
	# ManaPool.drain returns the shortfall. A second mouth cannot
	# drink or later refund the same last drop.
	if master:
		drunk += maxf(0.0,before-float(d.caster.pool.mana))
	else:
		drunk += maxf(got, 0.0) if got > 0.0 else per_s * dt
	d.disrupt("leech", Kit.f(c, "attacks.drain.cling_s", 0.14), 0.2)
	if slot == "shin":
		var legs := 0
		for o: Creature in d.active:
			if o.cid == c.cid and o.alive and bool(o.memory.get("attached", false)) and o.brain != null and String(o.brain.get("slot")) == "shin":
				legs += 1
		d.disrupt("slow", 0.2, minf(0.3, 0.1 * legs))
	if crawl_t >= 0.0:
		# (dropped on the shoulder: it crawls down the arm to the wand forearm in 0.8 s, a visible second chance)
		crawl_t += dt
		if crawl_t >= Kit.f(c, "attacks.ceiling_drop.crawl_s", 0.8):
			crawl_t = -1.0
			var w := Kit.wiz(c)
			if w != null and (not master or _free_slot(w)=="fore"):
				var fore: VoxelPart = w.arm[Kit.wand_side(c)].fore
				_free(w)
				slot = "fore"
				_claim(w, slot)
				_pin(fore, fore.global_position)
	if int(Engine.get_physics_frames()) % 12 == 0:
		Kit.streak(c, Kit.tip(c), c.part_target("ring_00"), MANA, 0.012, 0.12)
	if drunk >= _sated_at():
		_let_go("sated")


# ------------------------------------------------------------------------------------------------ moves

func on_phase(id: String, ph: String) -> void:
	match [id, ph]:
		["leap_latch", "tell"], ["swarm_cling", "tell"]:
			c.memory.state = "coil"
			Kit.cue(c, "coil")
			var w := Kit.wiz(c)
			if w != null:
				# A world cue in the victim's forward view: the throat dot's glint on the floor before him.
				var ahead := w.torso.global_position + w.torso.global_basis.z * 0.8
				Kit.mark(c, Vector3(ahead.x, 0.0, ahead.z), GLOW, 0.12, 0.3, false)
		["leap_latch", "active"], ["swarm_cling", "active"]:
			c.memory.state = "leap"
			var aim: Vector3 = c.memory.get("aim", c.pos())
			var s := float(Kit.tv(c, "leap_mps", 4.5))
			var flat := Vector2(aim.x - c.pos().x, aim.z - c.pos().z).length()
			var T := clampf(flat / maxf(s, 0.1), 0.15, 0.8)
			var v := (aim - c.pos()) / T + Vector3.UP * 9.81 * T * 0.5
			c.kick(v * c.total_mass() - c.torso.linear_velocity * c.total_mass())
			Kit.cue(c, "leap")
		["ceiling_drop", "tell"]:
			c.memory.state = "hang_swing"
		["ceiling_drop", "active"]:
			c.memory.state = "drop"
			c.memory.erase("perch")
			for p: VoxelPart in c.parts:
				p.gravity_scale = 1.0
			Kit.cue(c, "drop")
		[_, "recover"]:
			if not bool(c.memory.attached):
				c.memory.state = "flop"   # (a miss: it lands, flops, rights itself)
		[_, "interrupted"]:
			c.memory.state = "latched" if bool(c.memory.attached) else "seek"


func on_landed(id: String, f: Fighter, part: VoxelPart, _J: float) -> void:
	if bool(c.memory.attached) or not c.alive:
		return
	if Kit.warded(c):
		# (it splats on the pane and drops stunned 1 s)
		c.stagger = maxf(c.stagger, 1.0)
		c.memory.state = "splat"
		Kit.cue(c, "splat")
		return
	var s := slot if slot != "" else _free_slot(f)
	if s == "":
		return
	slot = s
	_claim(f, s)
	_pin(part, c.part_target("ring_00"))
	# (CreatureMoves emits landed inside its own sweep: the move ends on the brain's next tick, never under the sweep)
	c.memory.end_move = "latched"
	if id == "ceiling_drop":
		crawl_t = 0.0


# ------------------------------------------------------------------------------------------------ the brain

func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_look(dt)
	_wear()
	if not c.alive:
		return
	if c.memory.has("end_move"):
		if c.moves.busy():
			c.moves.interrupt(String(c.memory.end_move))
		c.memory.erase("end_move")
	if bool(c.memory.attached):
		go("attack")
		_drain(dt)
		return
	if c.age < frozen_until:
		go("hurt")
		c.memory.state = "frozen"
		return
	var rx := c.rx
	if rx != null and rx.lying():
		go("down")
		c.memory.state = "stunned"
		return
	if rx != null and rx.busy():
		go("hurt")
		return
	if c.moves.busy():
		go("attack")
		if target != null and String(c.moves.cur.phase) == "tell":
			c.face(target.torso.global_position, dt)
		return
	if target == null or not is_instance_valid(target) or not target.alive:
		target = find_target()
		seen_at = clock
	if target == null:
		go("idle")
		c.memory.state = "dormant"
		return
	var tpos := target.torso.global_position
	if c.memory.has("perch"):
		_hang(dt)
		return
	if c.age < flee_until or c.age < sated_until:
		go("strafe")
		c.memory.state = "sated" if c.age < sated_until else "flee"
		var away := c.pos() - tpos
		away.y = 0.0
		c.seek(c.pos() + away.normalized() * 2.0 - Vector3.UP * c.pos().y, speed * (0.5 if c.age < sated_until else 1.5), dt)
		return
	if clock - seen_at < float(tier.get("read_delay_s", 0.35)) or c.age < lifted_until:
		go("idle")
		return
	slot = _free_slot(target)
	var flat := Vector2(tpos.x - c.pos().x, tpos.z - c.pos().z).length()
	var id := "leap_latch" if slot == "fore" else "swarm_cling"
	if slot != "" and c.moves.list.has(id) and c.moves.ready(id) and flat >= 1.2 and flat <= 3.7 and _coil_turn():
		var part := _slot_part(target, slot)
		var lead := Kit.f(c, "attacks.leap_latch.lead_s", 0.15)
		c.memory.aim = part.global_position + part.linear_velocity * lead   # (locked at the coil's start)
		if c.moves.start(id, target):
			_mark_coil()
			go("attack")
			return
	go("approach")
	c.memory.state = "seek"
	var goal := tpos + (c.pos() - tpos).normalized() * 2.4
	goal.y = 0.0
	c.seek(goal, Kit.f(c, "locomotion.lunge_crawl.speed_mps", 2.4) if flat < 5.0 else speed, dt)
	c.face(tpos, dt)


## Coils are staggered 0.3 s in a group: a single sidestep never clears them all.
func _coil_turn() -> bool:
	var d = Kit.director_of(c)
	if d == null:
		return true
	if master:
		if c.age<0.65 or d.challenge.lane_due() or d.challenge.phase=="fade":
			return false
		for other: Creature in d.active:
			if other!=c and other.moves.cur.get("phase","") in ["tell","active"]:
				return false
	return d.clock - float(d.get_meta("leech_coil_at", -INF)) >= 0.3


func _mark_coil() -> void:
	var d = Kit.director_of(c)
	if d != null:
		d.set_meta("leech_coil_at", d.clock)


## Missed the ambush or shot off the perch. Land through gravity
## without an unannounced hit volume, then rejoin the ground hunt.
func _fall() -> void:
	c.moves.interrupt("unhooked")
	c.memory.erase("perch")
	c.memory.state = "flop"
	for part: VoxelPart in c.parts:
		if is_instance_valid(part):
			part.gravity_scale = 1.0
	c.stagger = maxf(c.stagger,0.78)


## Hung from its perch: swings, drips onto the spot under it, and drops when a wizard is within 1 m of that spot.
func _hang(dt: float) -> void:
	var perch: Vector3 = c.memory.perch
	if master and c.age>=float(c.memory.get("drop_at",INF)):
		_fall()
		return
	go("idle")
	c.memory.state = "hang"
	hang_t += dt
	c.seek(perch + Vector3.RIGHT * 0.05 * sin(hang_t * 3.0), 2.0, dt)
	drip_t += dt
	var under := Vector3(perch.x, 0.0, perch.z)
	if drip_t > 0.5:
		drip_t = 0.0
		Kit.mote(c, perch + Vector3.DOWN * 0.2, GLOW, 0.025, Vector3.DOWN * 4.0, maxf(0.1, (perch.y - 0.2) / 4.0))
		Kit.mark(c, under, GLOW, 0.06, 0.3, false)
	if target == null or not c.moves.list.has("ceiling_drop") or not c.moves.ready("ceiling_drop"):
		return
	if master and not _coil_turn():
		return
	var tp := target.torso.global_position
	if Vector2(tp.x - under.x, tp.z - under.z).length() <= 1.0:
		slot = _free_slot(target)
		if slot != "" and c.moves.start("ceiling_drop", target):
			if master:
				_mark_coil()
				var foot := under+Vector3.UP*0.065
				for i in 4:
					var edge := Vector3.RIGHT.rotated(Vector3.UP,i*PI*0.5)
					Kit.streak(c,foot+edge*0.92,foot+edge*0.35,GLOW,0.066,c.telegraph)
				Kit.streak(c,foot,c.pos(),MANA,0.047,c.telegraph)
			go("attack")


## Its look: six sacs lit one per 5 mana drunk (the HUD's mana blue), the throat dot brightening over the coil, the sated swell.
func _look(_dt: float) -> void:
	var lit := int(floor(drunk / 5.0))
	for i in SAC_RINGS.size():
		var m := Kit.part_mesh(c, SAC_RINGS[i])
		var n := Kit.glow_node(c, "sac%d" % i, m, Vector3.ONE * 0.022, MANA, Vector3(0, 0.035, 0), true)
		Kit.set_glow(n, GLOW if i < lit else MANA.darkened(0.6), 3.0 if i < lit else 0.3)
		if m != null:
			var swell := 1.35 if c.age < sated_until else 1.0
			m.scale = m.scale.move_toward(Vector3.ONE * swell, 0.02)
	var coil := String(c.memory.get("state", "")) == "coil"
	var dot := Kit.glow_node(c, "throat", Kit.part_mesh(c, "sucker"), Vector3.ONE * 0.014, MANA, Vector3.ZERO, true)
	Kit.set_glow(dot, GLOW if coil else MANA, 4.0 * (1.0 - c.telegraph / maxf(0.3, Kit.tell_for(c, "leap_latch"))) + 1.0 if coil else 0.8)
