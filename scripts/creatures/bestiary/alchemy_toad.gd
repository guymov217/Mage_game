extends CreatureBrain
## The Alchemy Toad (docs/bestiary/alchemy_toad.md, data/creatures/bestiary/alchemy_toad.json) on the shared framework.
##   body     31 kg of hide and flesh round a glass jar; the jar breaks at 50% of its cells (dead), the head off is death, 60% of its
##            flesh lost is death. Spells are physical first (Knockback, HitChips, CreatureReact: the framework); then its rule:
##   mouth    a spell that strikes the head while the jaw gapes (it gapes facing a wizard who draws, and 1 s after a spit) and the toad
##            is upright is SWALLOWED: a layer in the jar (time, arcane and psychic never are); one spell id counts once (a beam's
##            pulses, a burst's copies); a hit on the jar cracks it and feeds nothing
##   A1 spit  swallow_spit (tell = the tier's spit_telegraph_s): a Bolt of subject = the last school swallowed, payload = the one under
##            it in the jar (the grammar's order rule), power x power_k (cap power_cap), at the target at the tell's start + lead_s
##   A2       tongue_lash: a push of 0.4 kg x 12 m/s at the wand hand, then a tether of force_n for pull_s on the struck part (scaled by
##            the tier's tongue_pull_m); a cut while the tongue is out severs it (no more lashes, a 1 s stagger)
##   A3       belly_slam: the spot locked at the tell's start, a real hop onto it, J by the effective-mass rule on what is under it and
##            a 30 N s blast wave of 2 m on landing; every slam cracks a damaged jar a little more
##   A4       overload: overload_swallows in overload_window_s -> a 0.8 s tell that cannot be interrupted (memory.no_interrupt), then
##            the jar bursts (a 60 N s blast of 2.2 m, 12 glass shards that stab and lodge) and it dies; a time hit during the tell
##            removes the last swallow and defuses it
##   AI       sit -> hop round its target at 4-6 m (crouch, a launch of real impulses) -> face and gape at a drawing wizard -> the moves

const Kit := preload("res://scripts/creatures/bestiary/beast_kit_b.gd")
const CHMAP := {"haunch_l": "haunch_left.h", "haunch_r": "haunch_right.h", "arm_l": "arm_left.h", "arm_r": "arm_right.h",
	"head": "head.h", "jaw": "", "throat_sac": ""}
const NEVER := ["time", "arcane", "psychic"]
const AMBER := Color("ff9c13")
const MINT := Color("67ffe2")
enum Feint { SOLO, PAIRED, WATCH, SPENT }

var hop_t := 0.0
var circle := 0.0
var spot := Vector3.ZERO
var pull_left := 0.0
var pull_part: VoxelPart = null
var pull_from := Vector3.ZERO   # (his torso where the tether caught him)
var tongue_out := 0.0
var overload_t := -1.0
var landed_slam := false
var air_t := 0.0
var master := false
var caught := false
var feint := Feint.SOLO
var feint_origin := Vector3.ZERO
var feint_axis := Vector3.ZERO
var settle_until := 0.0
var chevrons := []


static func wire(a: Creature, difficulty := "trials") -> CreatureBrain:
	var b := Kit.wire(a, load("res://scripts/creatures/bestiary/alchemy_toad.gd"), difficulty, CHMAP)
	a.memory.jar = []          # [{school, at, id}] oldest first: the layers in the jar
	a.memory.swallows = []     # swallow times (the overload window)
	a.memory.counted = {}
	a.memory.gape_until = -1.0
	a.memory.state = "sit"
	var mv: Dictionary = a.moves.list
	if mv.has("belly_slam"):
		mv.belly_slam.hit.J_Ns = Kit.effective_J(Kit.f(a, "body.mass_kg", 31.0), mv.belly_slam.hit.speed_mps, Kit.f(a, "attacks.belly_slam.hit.restitution", 0.1))
	if mv.has("tongue_lash"):
		mv.tongue_lash.hit.J_Ns = float(mv.tongue_lash.hit.mass_kg) * float(mv.tongue_lash.hit.speed_mps)
	a.moves.volume = func(c: Creature, m: Dictionary): return (c.brain as CreatureBrain).call("volume", m)
	a.moves.phase.connect(func(id: String, ph: String): (a.brain as CreatureBrain).call("on_phase", id, ph))
	a.moves.landed.connect(func(id: String, f: Fighter, part: VoxelPart, J: float): (a.brain as CreatureBrain).call("on_landed", id, f, part, J))
	return b


func _init(owner: Creature, def: Dictionary, difficulty_ := "normal") -> void:
	super(owner, def, difficulty_)
	master = owner.director is CreatureDirector and owner.director.activity=="expert" and owner.director.yard.name=="MirrorHall"
	speed = Kit.f(owner, "locomotion.hop.speed_mps", 0.65)
	circle = rng.randf() * TAU


# ------------------------------------------------------------------------------------------------ the trial's spells

func cast(_a: Creature, school: String, _form: String, _power: float, _aim: Vector3, _payload: String) -> void:
	# (a release in front of it: the jaw stays open a moment for what comes)
	if school != "":
		c.memory.gape_until = maxf(float(c.memory.gape_until), c.age + 0.6)


func hit(_a: Creature, school: String, form: String, power: float, at: Vector3, _dir: Vector3, payload: String) -> void:
	if not c.alive:
		return
	var id := c.last_spell_id
	var counted: Dictionary = c.memory.counted
	var key: Variant = id if id > 0 else "%s_%s_%d" % [school, form, int(c.age * 4.0)]
	if counted.has(key):
		return
	counted[key] = true
	var part := c.last_part if c.last_part != "" else c.part_at(at)
	if school == "time":
		_rewind()
		return
	if school == "arcane" and part in ["jar", "jar_rim"]:
		c.memory.jar = []   # (the potion empties: the next spit has no payload; not a swallow)
		return
	if tongue_out > 0.0 and school in ["blades"] and not c.memory.get("no_tongue", false):
		_lose_tongue()
	if mouth_open() and part in ["head", "eye_left", "eye_right"] and not school in NEVER:
		swallow(school, power, payload)
	_wear()


func mouth_open() -> bool:
	if c.rx != null and c.rx.lying():
		return false   # (tipped on its back, the jar faces up: nothing is swallowed)
	return c.age < float(c.memory.gape_until) or bool(c.memory.get("gape", false))


func swallow(school: String, power: float, payload := "") -> void:
	var jar: Array = c.memory.jar
	jar.append({"school": school, "at": c.age, "power": power, "payload": payload})
	var sw: Array = c.memory.swallows
	sw.append(c.age)
	c.memory.last_fed = target
	Kit.cue(c, "swallow")
	c.memory.state = "swallow"
	if c.anim != null:
		c.anim.pose("tongue_lash@ant0", 0.05)
	_window()
	if sw.size() >= int(Kit.tv(c, "overload_swallows", 3)) and overload_t < 0.0:
		_overload()


func _window() -> void:
	var w := float(Kit.tv(c, "overload_window_s", 6.0))
	var sw: Array = c.memory.swallows
	while not sw.is_empty() and c.age - float(sw.front()) > w:
		sw.pop_front()


func _rewind() -> void:
	var jar: Array = c.memory.jar
	var sw: Array = c.memory.swallows
	if not jar.is_empty():
		jar.pop_back()
	if not sw.is_empty():
		sw.pop_back()
	if overload_t >= 0.0:
		overload_t = -1.0   # (defused: the time hit took the last swallow back)
		c.memory.no_interrupt = false
		c.telegraph = 0.0
		c.memory.state = "sit"
		Kit.cue(c, "defuse")


func _lose_tongue() -> void:
	c.memory.no_tongue = true
	tongue_out = 0.0
	pull_left = 0.0
	c.moves.interrupt("tongue cut")
	# Recovery still needs the configured cooldown after a late cut.
	if not master:
		c.moves.list.erase("tongue_lash")
	c.stagger = maxf(c.stagger, 1.0)


func _jar_lost() -> float:
	var stock := 0
	var left := 0
	for s: String in ["jar", "jar_rim"]:
		stock += int(c._stock.get(s, 0))
		left += int(c.part_left(s))
	return 1.0 - float(left) / maxf(1.0, float(stock))


## Its wear rule: the jar broken (50%), the head off, 60% of its flesh gone.
func _wear() -> void:
	if not c.alive:
		return
	var why := ""
	if _jar_lost() >= Kit.f(c, "body.jar.jar_lost_dead", 0.5):
		why = "jar"
	elif not c.active_part("head"):
		why = "head"
	elif c.lost_fraction() >= Kit.f(c, "body.wear.flesh_lost_dead", 0.6):
		why = "worn"
	if why != "":
		c.memory.died = why
		_die()


func _die() -> void:
	var d = Kit.director_of(c)
	if d != null and d.active.has(c):
		d.defeat(c)
	else:
		c.collapse()
		c.alive = false


# ------------------------------------------------------------------------------------------------ the brain

func pick_move() -> String:
	if target == null or (master and (c.age<0.68 or Kit.paired_busy(c))):
		return ""
	var at := target.torso.global_position
	var d := Vector2(at.x - c.pos().x, at.z - c.pos().z).length()
	var jar: Array = c.memory.jar
	for id: String in ["swallow_spit", "belly_slam", "tongue_lash"]:
		if not c.moves.list.has(id) or not c.moves.ready(id) or not c.moves.in_range(id, at):
			continue
		if id == "swallow_spit" and jar.is_empty():
			continue
		if id == "tongue_lash" and (d < 1.5 or c.memory.get("no_tongue",false)):
			continue
		if rng.randf() <= float(tier.get("aggression", 0.8)):
			return id
	return ""


func tick(dt: float) -> void:
	clock += dt
	since += dt
	if not c.alive:
		go("dead")
		return
	_window()
	_pull(dt)
	post_step()
	if master and feint == Feint.SOLO and c.director.active.size() == 2:
		feint = Feint.PAIRED
	if overload_t >= 0.0:
		_overload_tick(dt)
		return
	var rx := c.rx
	if feint == Feint.WATCH and (c.telegraph <= 0.0 or (rx != null and rx.busy())):
		_end_feint()
	if rx != null and rx.lying():
		go("down")
		c.memory.state = "tipped"
		return
	if rx != null and rx.busy():
		go("hurt")
		return
	if target == null or not is_instance_valid(target) or not target.alive:
		target = find_target()
		seen_at = clock
	if target == null:
		go("idle")
		c.memory.state = "sit"
		return
	var tpos := target.torso.global_position
	c.memory.gape = Kit.drawing(c) or (c.director.caster.charge!=null if master else not Kit.held_orb(c).is_empty())
	if c.moves.busy():
		go("attack")
		if master and (c.moves.active() or pull_left>0.0):
			c.memory.chain_until = c.age+0.28
		if String(c.moves.cur.id) != "belly_slam" or String(c.moves.cur.phase) == "tell":
			c.face(tpos, dt)
		_slam_air(dt)
		return
	if clock - seen_at < float(tier.get("read_delay_s", 0.35)):
		go("idle")
		return
	if master and _last_hop(dt, tpos):
		return
	var id := pick_move()
	if id != "" and c.moves.start(id, target):
		_begin(id)
		go("attack")
		return
	c.face(tpos, dt)
	if bool(c.memory.gape):
		go("strafe")
		c.memory.state = "face"   # (it faces the drawing wizard and gapes: the open mouth is the tell that it will swallow)
		return
	_hop(dt, tpos)


## Master 17: the survivor reads one drawing wizard even while gaping.
## Its line and escape direction are fixed at the crouch, never at release.
## CreatureReact can interrupt this tell. The jump adds no damage or armour.
func _last_hop(dt: float, tpos: Vector3) -> bool:
	if feint == Feint.SPENT:
		return c.age < settle_until
	if feint == Feint.PAIRED:
		if c.director.active.size() != 1 or not bool(c.memory.gape) or not _can_hop() or Kit.paired_busy(c):
			return false
		if c.director.challenge != null and not c.director.challenge._can_move():
			return false
		feint_origin = tpos
		feint_axis = (c.pos() - tpos).cross(Vector3.UP).normalized()
		if feint_axis.is_zero_approx():
			return false
		# Hop toward the central aisle, not toward the shelves.
		if feint_axis.z * c.pos().z > 0.0:
			feint_axis = -feint_axis
		feint = Feint.WATCH
		go("strafe")
		c.memory.state = "feint"
		c.director.warn(c, Kit.f(c, "locomotion.master_feint.tell_s"))
		if c.anim != null:
			c.anim.pose("belly_slam@ant1", 0.2)
		# Two mint chevrons above its head remain visible from first person.
		for i in 2:
			var tip := c.pos() + Vector3.UP * (c.extent.y * 0.5 + 0.28) + feint_axis * (0.25 + i * 0.33)
			for sign_y: float in [-1.0, 1.0]:
				chevrons.append(Kit.streak(c, tip - feint_axis * 0.22 + Vector3.UP * sign_y * 0.16, tip, MINT, 0.052, c.telegraph))
	elif feint == Feint.WATCH:
		c.telegraph = maxf(0.0, c.telegraph - dt)
	else:
		return false
	# Do not overlap a floor trap or a fresh lash with the player's opening.
	settle_until = c.age + c.telegraph + Kit.f(c, "locomotion.master_feint.settle_s")
	c.memory.chain_until = settle_until
	if absf((tpos - feint_origin).dot(feint_axis)) >= Kit.f(c, "locomotion.master_feint.sidestep_m"):
		c.director.flash(c.part_target("jar"), MINT, 0.45)
		_end_feint()
	elif c.telegraph <= 0.0:
		if _can_hop():
			var kick := feint_axis * Kit.f(c, "locomotion.master_feint.launch_side_mps") + Vector3.UP * Kit.f(c, "locomotion.hop.launch_up_mps")
			c.kick(kick * c.total_mass())
			Kit.cue(c, "hop")
		_end_feint()
	return true


func _can_hop() -> bool:
	return _grounded() and c.active_part("haunch_left") and c.active_part("haunch_right")


func _end_feint() -> void:
	feint = Feint.SPENT
	hop_t = 0.0
	c.telegraph = 0.0
	c.memory.state = "sit"
	for mark in chevrons:
		if is_instance_valid(mark):
			mark.visible = false
	chevrons.clear()
	if c.anim != null:
		c.anim.pose("swallow_spit@rec0", 0.25)


## Hop round its target at 4-6 m: crouch crouch_s, then a launch of real impulses (launch_up / launch_fwd), every cycle_s.
func _hop(dt: float, tpos: Vector3) -> void:
	go("approach")
	c.memory.state = "hop"
	hop_t += dt
	var cyc := Kit.f(c, "locomotion.hop.cycle_s", 1.7)
	circle += 0.6 * dt
	var want := tpos + Vector3(cos(circle), 0.0, sin(circle)) * 5.0
	if master:
		# Approach in two lanes. A toad with a full mouth hangs back
		# to spit, the other closes to the end of its tongue.
		var side := -1.0 if c.serial%2 else 1.0
		var offset := Vector3(0.87,0.0,side*0.49)
		want = tpos+offset*(2.7 if c.memory.jar.is_empty() else 4.9)
	var to := want - c.pos()
	to.y = 0.0
	if c.has_meta(&"psychic_step"):
		to = c.get_meta(&"psychic_step").drive(to)
	if hop_t >= cyc:
		hop_t = 0.0
		var up := Kit.f(c, "locomotion.hop.launch_up_mps", 2.25)
		var fwd := Kit.f(c, "locomotion.hop.launch_fwd_mps", 2.4) * clampf(to.length() / 1.1, 0.0, 1.0)
		if to.length() > 0.2 and _grounded() and not c.has_meta(&"winded_gasp"):
			c.kick((to.normalized() * fwd + Vector3.UP * up) * c.total_mass())
			Kit.cue(c, "hop")
	elif hop_t >= cyc - 0.35 and c.anim != null and c.anim.playing != "belly_slam@ant1":
		c.anim.pose("belly_slam@ant1", 0.2)   # (the crouch before the launch: the haunches fold)
	elif hop_t < 0.1 and c.anim != null:
		c.anim.pose("swallow_spit@rec%d" % 0, 0.25)


func _grounded() -> bool:
	return absf(c.torso.linear_velocity.y) < 0.4


func _begin(id: String) -> void:
	var tpos := target.torso.global_position
	match id:
		"swallow_spit":
			c.memory.state = "spit"
			var lead := Kit.f(c, "attacks.swallow_spit.lead_s", 0.2)
			c.memory.aim = tpos + target.torso.linear_velocity * lead
		"belly_slam":
			c.memory.state = "slam"
			spot = Vector3(tpos.x, c.pos().y, tpos.z)   # (locked at the tell's start)
			landed_slam = false
			air_t = 0.0
			if master:
				_splashes(spot,c.telegraph,AMBER)
			else:
				Kit.mark(c, Vector3(spot.x, 0.0, spot.z), Color(0.05, 0.04, 0.03, 0.6), 0.6, float(c.moves.telegraph_of(id)), false, 1.6)
		"tongue_lash":
			c.memory.state = "tongue"
			c.memory.aim = target.hand_world(Kit.wand_side(c)) if target.has_method("hand_world") else tpos
			caught = false
			if master:
				var mouth := c.part_target("head")
				for i in 7:
					var u := float(i)/7.0
					Kit.streak(c,mouth.lerp(c.memory.aim,u),mouth.lerp(c.memory.aim,u+0.09),Color("ff92a1"),0.049,c.telegraph)


func _splashes(at: Vector3, life: float, color: Color) -> void:
	var origin := at.slide(Vector3.UP)+Vector3.UP*0.06
	var r := Kit.f(c,"attacks.belly_slam.push_wave.radius_m",2.0)
	for i in 11:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/11.0)
		var tip := origin+ray*r
		var bend := tip-ray*(0.48+0.27*sin(i*2.7))+ray.cross(Vector3.UP)*0.19
		Kit.streak(c,origin+ray*0.23,bend,color,0.052,life)
		Kit.streak(c,bend,tip,color,0.068,life)


func on_phase(id: String, ph: String) -> void:
	if ph == "interrupted":
		tongue_out = 0.0
		c.memory.state = "sit"
		return
	match [id, ph]:
		["swallow_spit", "active"]:
			_spit()
		["belly_slam", "active"]:
			var to := spot - c.pos()
			to.y = 0.0
			var T := 0.46
			c.kick((to / T + Vector3.UP * 9.81 * T * 0.5) * c.total_mass())
			Kit.cue(c, "slam_leap")
		["tongue_lash", "active"]:
			tongue_out = float(c.moves.list[id].active_s) + float(c.moves.list[id].recover_s) * 0.5
			Kit.cue(c, "tongue")
		[_, "done"]:
			c.memory.state = "sit"


## Its hit volume per move (CreatureMoves.volume): the tongue's tip along the line to the hand, the slam's body, nothing for the spit.
func volume(m: Dictionary) -> Array:
	match String(m.id):
		"tongue_lash":
			var mouth := c.part_target("head")
			var aim: Vector3 = c.memory.get("aim", mouth)
			var out := clampf(float(c.moves.cur.get("left", 0.0)), 0.0, 1.0)
			var reach := clampf((float(m.active_s) - out) / maxf(float(m.active_s) * 0.5, 0.01), 0.0, 1.0)
			var tip := mouth.lerp(aim, reach)
			if master and (caught or _block(mouth,tip)):
				return [tip,0.0]
			Kit.streak(c, mouth, tip, Color("d77a8a"), 0.05, 0.05)
			return [tip, 0.14]
		"belly_slam":
			return [c.pos() + Vector3.DOWN * c.extent.y * 0.3, maxf(0.45, c.extent.x * 0.4)]
	return [Vector3(0, -1000, 0), 0.01]


## Only a tongue that touches the front pane pulls its owner forward.
## Stop the sweep before CreatureMoves can also deliver the hand hit.
func _block(mouth: Vector3, tip: Vector3) -> bool:
	if caught:
		return true
	var d = c.director
	if not d.projectiles._ray(mouth,tip).is_empty():
		caught = true
		return true
	if not d.warded():
		return false
	var axis: Vector3 = d.aim()
	var pane: Vector3 = d.player()+axis*0.85
	var front := (mouth-pane).dot(axis)
	var dist := (tip-pane).dot(axis)
	if front<=0.0 or dist>0.0:
		return false
	var point := mouth.lerp(tip,front/(front-dist))
	if point.distance_to(pane)>0.96:
		return false
	caught = true
	tongue_out = 0.0
	pull_left = 0.0
	d.ward_strength = maxf(0.0,d.ward_strength-12.0)
	if d.ward_strength<=0.0:
		d.broken_until = d.clock+Tuning.f("defense.ward_broken_s")
	var way := (point-c.pos()).slide(Vector3.UP).normalized()
	c.kick((way*2.8+Vector3.UP*1.36)*c.total_mass())
	Kit.streak(c,mouth,point,Color("ff92a1"),0.072,0.16)
	d.flash(point,Color("94f5ef"),0.53)
	return true


func on_landed(id: String, _f: Fighter, part: VoxelPart, _J: float) -> void:
	if id == "tongue_lash" and ((_f==target) if master else not Kit.warded(c)):
		pull_part = part
		pull_left = Kit.f(c, "attacks.tongue_lash.pull.pull_s", 0.5)
		pull_from = part.fighter.torso.global_position if part.fighter != null else part.global_position


## The tether: draws the struck wizard the tier's tongue_pull_m toward the toad over pull_s.
func _pull(dt: float) -> void:
	if tongue_out > 0.0:
		tongue_out -= dt
		var mouth := c.part_target("head")
		var tip: Vector3 = pull_part.global_position if pull_part != null and is_instance_valid(pull_part) and pull_left > 0.0 else mouth
		if tip.distance_to(mouth) > 0.05:
			Kit.streak(c, mouth, tip, Color("d77a8a"), 0.05, 0.05)
	if pull_left <= 0.0 or pull_part == null or not is_instance_valid(pull_part):
		return
	if master and not c.director.projectiles._ray(c.part_target("head"),pull_part.global_position).is_empty():
		pull_left = 0.0
		return
	pull_left -= dt
	var pull_m := float(Kit.tv(c, "tongue_pull_m", Kit.f(c, "attacks.tongue_lash.pull.pull_m", 1.4)))
	var f: Fighter = pull_part.fighter
	var way := c.pos() - pull_part.global_position
	way.y = 0.0
	if f == null or way.length() <= 0.3:
		return
	# The tether draws him in by the tier's tongue_pull_m over pull_s: the whole body comes with the part it holds, each part brought
	# to the speed that covers what is left of the pull in the time left (his stance's grip on the floor is what the tongue overcomes),
	# never past it and never faster than twice the even pace.
	var dir := way.normalized()
	var pull_s := maxf(Kit.f(c, "attacks.tongue_lash.pull.pull_s", 0.5), 0.05)
	var left_m := pull_m - (f.torso.global_position - pull_from).dot(dir)
	if left_m <= 0.0:
		pull_left = 0.0
		return
	var want := minf(left_m / maxf(pull_left, dt), 2.0 * pull_m / pull_s)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			var along := p.linear_velocity.dot(dir)
			if along < want:
				p.apply_central_impulse(dir * (want - along) * p.mass)


## The slam: the wave when it lands (its fall turns to rest after the leap), or at the end of the active frames.
func _slam_air(dt: float) -> void:
	if c.moves.cur.is_empty() or String(c.moves.cur.id) != "belly_slam" or String(c.moves.cur.phase) != "active" or landed_slam:
		return
	air_t += dt
	# Vertical speed also passes zero at the apex. Wait for the floor.
	var near_floor := (air_t>0.32 and c.pos().y<=spot.y+0.18) if master else air_t>0.2
	if (near_floor and _grounded()) or float(c.moves.cur.left) <= dt * 1.5:
		landed_slam = true
		var at := Vector3(c.pos().x, 0.0, c.pos().z)
		var w := Kit.wiz(c)
		var J := Kit.f(c, "attacks.belly_slam.push_wave.J_Ns", 30.0)
		var r := Kit.f(c, "attacks.belly_slam.push_wave.radius_m", 2.0)
		if w != null and w.torso.global_position.distance_to(at) < r + 0.5:
			Kit.blast(c, w, at, J*0.5 if master and Kit.warded(c) else J, r)
		if master:
			_splashes(at,0.32,Color("ffcc70"))
		else:
			Kit.mark(c, at, Color("c9b98a"), 0.4, 0.4, true, 5.0)
		Kit.cue(c, "slam")
		if _jar_lost() >= Kit.f(c, "body.jar.slam_crack_from", 0.25):
			var keys: Array = []
			var n := ceili(float(c._stock.get("jar", 0)) * Kit.f(c, "body.jar.slam_crack", 0.05))
			for k: Vector3i in c.visual.cells:
				if keys.size() >= n:
					break
				if c._section(k) == "jar":
					keys.append(k)
			c.erase_cells(keys, true, Vector3.UP, "earth")
			_wear()


func _spit() -> void:
	var jar: Array = c.memory.jar
	if jar.is_empty() or target == null:
		return
	var top: Dictionary = jar.pop_back()
	var subject := String(top.school)
	var payload := String((jar.back() as Dictionary).school) if not jar.is_empty() else ""
	var power := minf(float(top.power) * Kit.f(c, "attacks.swallow_spit.power_k", 1.15), Kit.f(c, "attacks.swallow_spit.power_cap", 1.5))
	var mouth := c.part_target("head") + c.torso.global_basis.z * 0.25
	var aim: Vector3 = c.memory.get("aim", target.torso.global_position)
	c.memory.last_spit = {"school": subject, "payload": payload, "power": power, "from": mouth, "at": aim}
	c.memory.gape_until = c.age + 1.0
	var d = Kit.director_of(c)
	if d != null:
		d.shoot_from(c, mouth, subject, aim, power, payload)
	Kit.cue(c, "spit")


# ------------------------------------------------------------------------------------------------ overload (its death, told)

func _overload() -> void:
	if feint == Feint.WATCH:
		_end_feint()
	overload_t = 0.0
	c.moves.interrupt("overload")
	c.memory.no_interrupt = true
	c.memory.state = "overload"
	c.telegraph = Kit.f(c, "attacks.overload_burst.telegraph_s", 0.8)
	go("attack")
	var tr: Dictionary = (c.memory.get("tracks", {}) as Dictionary).get("overload_burst", {})
	if not tr.is_empty() and c.anim.has_method("track"):
		c.anim.call("track", tr.anticipation, float(tr.T))
	Kit.cue(c, "overload")


func _overload_tick(dt: float) -> void:
	overload_t += dt
	c.telegraph = maxf(0.0, Kit.f(c, "attacks.overload_burst.telegraph_s", 0.8) - overload_t)
	if c.telegraph > 0.0:
		return
	var jar_at := c.part_target("jar")
	var w := Kit.wiz(c)
	var r := Kit.f(c, "attacks.overload_burst.push_wave.radius_m", 2.2)
	if w != null and w.alive and w.torso.global_position.distance_to(jar_at) < r + 0.6:
		var force := Kit.f(c, "attacks.overload_burst.push_wave.J_Ns", 60.0)
		Kit.blast(c, w, jar_at, force*0.5 if master and Kit.warded(c) else force, r)
		# 12 glass shards (0.02 kg at 15 m/s, stab: they pit and lodge), seeded over his parts in reach
		var g := Kit.rng(c, 12)
		var near: Array = []
		for p: VoxelPart in w.parts:
			if is_instance_valid(p) and not p.severed and p.global_position.distance_to(jar_at) < r:
				near.append(p)
		near.sort_custom(func(x, y): return String(x.part_name) < String(y.part_name))
		for i in int(Kit.f(c, "attacks.overload_burst.shards", 12)):
			if near.is_empty():
				break
			var p: VoxelPart = near[g.randi() % near.size()]
			Kit.blow(c, p, 0.02 * 15.0, "stab", p.global_position, p.global_position - jar_at, "beasts")
	var jar: Array = c.memory.jar
	var colors: Array = jar.map(func(e): return Caster.school_color(String(e.school)))
	for i in 10:
		var way := Vector3(cos(i * TAU / 10.0), 0.5, sin(i * TAU / 10.0))
		Kit.mote(c, jar_at, colors[i % colors.size()] if not colors.is_empty() else AMBER, 0.08, way * 3.0, 0.5)
	c.memory.died = "overload"
	c.memory.mixture = jar.map(func(e): return String(e.school))
	overload_t = -1.0
	Kit.cue(c, "burst")
	_die()


# ------------------------------------------------------------------------------------------------ the look

## The potion shows its layers' colours through the glass; the mouth's gape shows dark on the head (12 m read).
func idle(_dt: float) -> void:
	pass


func post_step() -> void:
	var jarm := Kit.part_mesh(c, "jar")
	var jar: Array = c.memory.get("jar", [])
	var col := AMBER.darkened(0.4) if jar.is_empty() else Caster.school_color(String((jar.back() as Dictionary).school))
	if overload_t >= 0.0:
		col = col.lerp(Color.WHITE, 0.5 + 0.5 * sin(c.age * 40.0))
	var n := Kit.glow_node(c, "potion", jarm, Vector3.ONE * 0.16, col, Vector3.ZERO, true)
	Kit.set_glow(n, col, 1.2 + 0.6 * float(jar.size()) + (4.0 if overload_t >= 0.0 else 0.0))
	var head := Kit.part_mesh(c, "head")
	var mouth := Kit.glow_node(c, "mouth", head, Vector3(0.26, 0.06, 0.04), Color("2a0d14"), Vector3(0, -0.06, 0.2))
	Kit.set_glow(mouth, Color("3a1018"), 0.3, mouth_open())
