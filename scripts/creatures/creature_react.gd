class_name CreatureReact
extends RefCounted
## A creature's visible answer to every spell (docs/bestiary/REACTIONS.md 2.3, 2.5-2.9; CLAUDE.md "CREATURES REACT TO EVERY
## SPELL"). One per creature (Creature.reactor()), ticked in Creature._physics_process. CreatureKnock moves the bodies; this holds
## what follows the push and what the player reads:
##   window     react_window_s: the hits inside it are summed (their tier-point speeds) and the WINDOW's tier decides the
##              interrupt, the cry and the drawn tier scale; one cry per window, again only if its tier rises
##   interrupt  2.7: a rock during a tell delays it rock_delay_s (at most rock_delay_cap_s per tell, a falter pose); a stagger or
##              more cancels the tell and restarts the cooldown at half (tiny bodies: any window cancels); bosses at most once per
##              interrupt_cooldown_s (a knockdown once per knockdown_cooldown_s); row "interrupt": "shift" only delays (the bell),
##              "none" never cancels (the toad's overload: memory.no_interrupt). A stagger or more during an attack's active frames
##              stops it (CreatureMoves.interrupt). The push, flinch, voxels, status and cry happen on every hit regardless
##   flinch     2.5: drawn displacement max(d_bar(tier), v_local x flinch_tau) along the hit, decaying over flinch_s[tier], styled
##              by the struck matter (rigid: a shove + 18-24 Hz shudder, no squash; soft: squash 8-15% and a whip; liquid: dent and
##              ripple; vapour: blown out and two overshoots; chain: a kink wave); the idle motion damped to idle_damp for
##              idle_hold_s (CreatureAnimator reads it)
##   accent     2.9: the first frame's flash in the school's colour for flash_s (air: none: grit streaks and its loose parts
##              flutter; telekinesis: a violet rim while gripped and the 0.2 s hold before the throw)
##   motion     2.3: stagger (drive off reel_s), knockdown / fly (down_s on the floor, then righted over getup_s; guarded for
##              cc_immunity_s after), telekinesis grip then throw
##   status     2.6: Matter.read on its bodies -> a tint and glow on its matter (CreatureVisual "status"), its particles (embers,
##              frost, drips, sparks; seeded, capped), its rig (curl, sag, stiff, held: CreatureAnimator)
## Times run on its own clock (`now`), stepped by the physics tick, so a test can hold the AI and still see the answer.

const ROCK := KnockbackModel.ROCK
const STAGGER := KnockbackModel.STAGGER
const DOWN := KnockbackModel.DOWN

var c: Creature
var now := 0.0
var reel_t := 0.0
var down_t := 0.0
var getup_t := 0.0
var getup_s := 0.0
var guard_until := -1.0
var flight_t := 0.0
var _flight := {}          # what it met on this flight (CrashWounds)
var grip_state: Dictionary = {}     # {t, hold, v, tier, info, float}
var window_t := -1.0                # when the window opened (< 0: none)
var window_raw := 0.0
var window_tier := -1
var cried_tier := -1
var tell_delay := 0.0               # the rock delay given to the tell in progress
var tell_seen := 0.0                # the telegraph value when the delay was last counted (a new tell resets it)
var interrupt_ok_at := -INF
var knockdown_ok_at := -INF
var flinch: Dictionary = {}         # {t0, dir, d, dur, tier, style, section, hz}
var flash: Dictionary = {}          # {t0, color, rim}
var falter_t0 := -INF
var hit_at := -INF                  # the last hit (idle damp)
var bend_t := 0.0
var cries: Array = []               # every cry asked (tests; the bank may lack it: TrialAudio falls back to "hit")
var last_cry := ""
var interrupts: Array = []          # {kind, tier, at} (tests)
var status: Dictionary = {}         # {heat, cold, wet, charge, gripped} 0..1, read each step
var _particle_t := 0.0
var _seed := 0


func _init(owner: Creature) -> void:
	c = owner
	_seed = owner.serial


func busy() -> bool:
	return reel_t > 0.0 or down_t > 0.0 or getup_t > 0.0 or not grip_state.is_empty()


func lying() -> bool:
	return down_t > 0.0 or getup_t > 0.0


func guarded() -> bool:
	return lying() or now < guard_until or not grip_state.is_empty()


func gripped() -> bool:
	return not grip_state.is_empty()


## How much of its idle motion shows (CreatureAnimator, CreatureVisual): idle_damp for idle_hold_s after a hit, never during a tell.
func idle_k() -> float:
	if c.telegraph > 0.0:
		return 1.0
	var r: Dictionary = CreatureReactData.shared().read
	return float(r.idle_damp) if now - hit_at < float(r.idle_hold_s) else 1.0


# ------------------------------------------------------------------------------------------------ the push's motion (CreatureKnock)

func on_push(info: Dictionary) -> void:
	var tier := int(info.tier)
	if tier == STAGGER:
		reel_t = maxf(reel_t, CreatureReactData.f("reel_s"))
	elif tier >= DOWN:
		reel_t = 0.0
		down_t = maxf(down_t, _down_s())
		getup_t = 0.0
		flight_t = CreatureReactData.f("flight_s")
		for q: VoxelPart in c.parts:
			if is_instance_valid(q) and q is Creature.Core:
				(q as Creature.Core).speed_limit = maxf((q as Creature.Core).speed_limit, float(Tuning.arr("knockback.dv_soft")[2]) * 2.0)
				q.gravity_scale = 1.0   # (it drops from its hover: the drive is off)
	if String(info.get("mount", "")) == "rooted":
		bend_t = CreatureReactData.f("bend_back_s")


func _down_s() -> float:
	return float(c.cfg.get("down_s", CreatureReactData.f("down_s")))


## Telekinesis grips (2.1.6): below a knockdown it is held tk_hold_s where it is (drift and spin stopped); a knockdown or more
## lifts it at tk_float_mps for tk_grip_s; then the whole of it gets the throw at once, as one piece.
func grip(v: Vector3, tier: int, info: Dictionary) -> void:
	if not grip_state.is_empty():
		grip_state.v = (grip_state.v as Vector3) + v   # (a second grip adds to the throw, never a second hold)
		return
	var lift := tier >= DOWN
	grip_state = {"t": 0.0, "hold": CreatureReactData.f("tk_grip_s") if lift else CreatureReactData.f("tk_hold_s"), "v": v, "tier": tier,
		"info": info, "float": lift, "at": c.pos()}
	on_push(info.merged({"tier": mini(tier, STAGGER)}) if not lift else info)


func _grips(dt: float) -> void:
	if grip_state.is_empty():
		return
	if c.director != null and is_instance_valid(c.director) and "held" in c.director and c.director.held == c:
		grip_state = {}   # (its own puzzle's grip has it now: the wand holds and throws it, CreatureDirector.grip)
		return
	grip_state.t = float(grip_state.t) + dt
	var up := CreatureReactData.f("tk_float_mps") if bool(grip_state.float) else 0.0
	# (held where the grip took it: what drifted it since, a piece's knock or its own slide, is taken back this step)
	var held: Vector3 = (grip_state.at as Vector3) + Vector3.UP * up * float(grip_state.t)
	var back := (held - c.pos()) / maxf(dt, 0.001)
	back.y = back.y if bool(grip_state.float) else minf(back.y, 0.0)
	for q: VoxelPart in c.parts:
		if is_instance_valid(q) and q.alive_count > 0:
			q.linear_velocity = Vector3.UP * up + back.limit_length(2.0)
			q.angular_velocity = Vector3.ZERO
	if float(grip_state.t) >= float(grip_state.hold):
		var g := grip_state
		grip_state = {}
		var info: Dictionary = g.info
		CreatureKnock.apply_motion(c, g.v, int(g.tier), null, info.get("at", c.pos()), String(info.get("mount", "free")), (g.v as Vector3).normalized(), false, c.pos())
		guard_until = maxf(guard_until, now + CreatureReactData.f("cc_immunity_s"))


func _motion(dt: float) -> void:
	reel_t = maxf(0.0, reel_t - dt)
	flight_t = maxf(0.0, flight_t - dt)
	if flight_t <= 0.0 or not grip_state.is_empty():
		_flight.clear()
	elif is_instance_valid(Knockback.current):
		Knockback.current.crash.beast(c, _flight, dt)
	bend_t = maxf(0.0, bend_t - dt)
	if down_t > 0.0:
		down_t -= dt
		if down_t <= 0.0:
			down_t = 0.0
			getup_s = float(c.cfg.get("getup_s", CreatureReactData.f("getup_s")))
			getup_t = getup_s
	elif getup_t > 0.0:
		getup_t -= dt
		c.right_itself(maxf(getup_t, dt), getup_t <= 0.0)
		if getup_t <= 0.0:
			getup_t = 0.0
			guard_until = now + CreatureReactData.f("cc_immunity_s")
			for q: VoxelPart in c.parts:
				if is_instance_valid(q) and q is Creature.Core:
					(q as Creature.Core).speed_limit = Creature.MAX_VELOCITY
					q.gravity_scale = 0.0 if float(c.cfg.get("lift", 0.0)) > 0.0 else 1.0


# ------------------------------------------------------------------------------------------------ the answer (2.5-2.9)

## Every hit's answer, in the hit's own step (CreatureKnock.receive): the window, the interrupt, the cry, the flinch, the accent.
static func answer(c: Creature, ev: HitEvent, info: Dictionary, part: VoxelPart, at: Vector3) -> void:
	if c == null or not is_instance_valid(c) or not c.alive:
		return
	c.reactor()._answer(ev, info, part, at)


func _answer(ev: HitEvent, info: Dictionary, part: VoxelPart, at: Vector3) -> void:
	var row := c.react_row()
	var school := String(info.get("school", ""))
	var tier := int(info.tier)
	var phase := String(info.get("phase", ""))
	hit_at = now
	# The window (2.7.1): the tier of what the window's hits add up to, never less than this hit's own.
	if window_t < 0.0 or now - window_t > CreatureReactData.f("react_window_s"):
		window_t = now
		window_raw = 0.0
		window_tier = -1
		cried_tier = -1
	window_raw += float(info.get("raw", 0.0))
	var wl := CreatureReactData.ladder(row, "", window_raw, Tuning.f("knockback.tier_ref_k"), not bool(info.blast), phase)
	var wt := maxi(tier, int(wl[1]))
	if bool(info.get("held", false)):
		wt = mini(wt, STAGGER)
	var rose := wt > window_tier
	window_tier = maxi(window_tier, wt)
	_interrupt(row, wt, rose)
	if wt > cried_tier:
		_cry(row, school, wt)
		cried_tier = wt
	_flinch(row, info, part, at, wt)
	_accent(row, school, info, part, at)
	# (CreatureVisual's whole-body lean and the trial tests read memory.recoil)
	var way: Vector3 = info.dir
	var flat := Vector3(way.x, 0.0, way.z)
	var R: Dictionary = Creature._body.react
	c.memory.recoil = {"at": c.age, "dir": flat.normalized() if flat.length() > 0.001 else way, "tier": tier, "dv": float(info.dv),
		"deg": float((R.recoil_deg as Array)[tier]), "span": float(R.recoil_s), "rise": float(R.recoil_rise)}


func _interrupt(row: Dictionary, wt: int, rose: bool) -> void:
	var rule := String(row.get("interrupt", ""))
	if bool(c.memory.get("no_interrupt", false)):
		rule = "none"
	var boss := bool(row.get("boss", false)) or c.boss
	var tiny := String(row.get("class", "")) == "tiny"
	var telling := c.telegraph > 0.0
	var interval := float(c.cfg.get("interval", 2.0))
	if c.moves != null and c.moves.active():
		if wt >= STAGGER and rose and rule != "none" and (not boss or now >= interrupt_ok_at):
			c.moves.interrupt("stagger")
			interrupts.append({"kind": "active", "tier": wt, "at": now})
			if boss:
				interrupt_ok_at = now + CreatureReactData.f("interrupt_cooldown_s")
		return
	var cancel := (wt >= STAGGER or tiny) and rule not in ["none", "shift"]
	if cancel and boss:
		if wt >= DOWN and now < knockdown_ok_at:
			cancel = false
		elif now < interrupt_ok_at:
			cancel = false
	if telling and cancel and rose:
		c.telegraph = 0.0
		if c.moves != null:
			c.moves.interrupt("tell")
		c.next_attack = maxf(c.next_attack, c.age + interval * 0.5 + (_down_s() + CreatureReactData.f("getup_s") if wt >= DOWN else 0.0))
		interrupts.append({"kind": "cancel", "tier": wt, "at": now})
		if boss:
			interrupt_ok_at = now + CreatureReactData.f("interrupt_cooldown_s")
			if wt >= DOWN:
				knockdown_ok_at = now + CreatureReactData.f("knockdown_cooldown_s")
		return
	if telling:
		# A rock (or a resisted stagger) during a tell: delayed rock_delay_s, at most rock_delay_cap_s per tell, a falter pose.
		if c.telegraph > tell_seen + 0.001:
			tell_delay = 0.0   # (a new tell)
		var add := minf(CreatureReactData.f("rock_delay_s"), CreatureReactData.f("rock_delay_cap_s") - tell_delay)
		if add > 0.0 and c.telegraph > CreatureReactData.f("rock_delay_s") * 1.5:
			c.telegraph += add
			tell_delay += add
			falter_t0 = now
			interrupts.append({"kind": "delay", "tier": wt, "at": now, "s": add})
		tell_seen = c.telegraph
		return
	# No tell: the next one waits a moment (the flinch's length).
	var fl: Array = CreatureReactData.shared().read.flinch_s
	c.next_attack = maxf(c.next_attack, c.age + float(fl[clampi(wt, 0, fl.size() - 1)]))


## The tell pose's falter (2.7.3): how far it has dropped back toward neutral now (0..falter_k).
func falter() -> float:
	var s := CreatureReactData.f("falter_s")
	var since := now - falter_t0
	if since < 0.0 or since > 3.0 * s:
		return 0.0
	return CreatureReactData.f("falter_k") * (since / s if since < s else maxf(0.0, 1.0 - (since - s) / (2.0 * s)))


func _cry(row: Dictionary, school: String, wt: int) -> void:
	var cr: Dictionary = CreatureReactData.shared().cries
	var key := String(cr.heavy) if wt >= STAGGER else String(cr.light)
	if school in (row.get("cry_schools", []) as Array):
		key = String(cr.school) % school
	last_cry = key
	cries.append(key)
	if cries.size() > 16:
		cries.pop_front()
	if c.director != null and is_instance_valid(c.director) and c.director.has_method("cry"):
		c.director.cry(c, key, String(cr.fallback))


func _flinch(row: Dictionary, info: Dictionary, part: VoxelPart, at: Vector3, wt: int) -> void:
	var r: Dictionary = CreatureReactData.shared().read
	var H := float(row.get("H_m", c.extent.y))
	var bar := CreatureReactData.read_bar(H)
	var ts: Array = r.tier_scale
	var d_bar := float(bar[1]) * float(ts[clampi(wt, 0, ts.size() - 1)])
	var m_part := part.mass if part != null and is_instance_valid(part) else c.total_mass()
	var share := Tuning.f("knockback.rock_point_share") if int(info.tier) == ROCK else Tuning.f("knockback.point_share")
	var v_local := minf(float(r.part_dv_max), float(info.P) * share / maxf(0.001, m_part))
	var d := minf(float((r.caps as Array)[1]) * float(ts[clampi(wt, 0, ts.size() - 1)]), maxf(d_bar, v_local * float(r.flinch_tau)))
	var section := String(info.get("part", ""))
	if section == "torso" or section == "":
		section = c.part_at(at) if c.visual != null else ""
	var style := CreatureReactData.style_of(row, section)
	var fl: Array = r.flinch_s
	var hz: Array = r.shudder_hz
	var way: Vector3 = info.dir
	flinch = {"t0": now, "dir": way.normalized() if way.length() > 0.0001 else Vector3.BACK, "d": d, "dur": float(fl[clampi(wt, 0, fl.size() - 1)]),
		"tier": wt, "style": style, "section": section, "hz": lerpf(float(hz[0]), float(hz[1]), float(_seed % 7) / 6.0),
		"squash": float((r.squash as Array)[mini(1, wt)]) if style == "soft" or style == "liquid" else 0.0}


## The flinch's drawn displacement now (world, metres) and its squash (0..): CreatureAnimator.post_visual.
## Rises to its peak by onset (ease-out over 0.1 s, so d1 is reached by 0.1 s), decays over flinch_s; rigid adds a shudder.
func flinch_now() -> Array:
	if flinch.is_empty():
		return [Vector3.ZERO, 0.0]
	var since := now - float(flinch.t0)
	var dur := float(flinch.dur)
	if since < 0.0 or since > dur + 0.2:
		return [Vector3.ZERO, 0.0]
	var rise := 0.08
	var k := 0.0
	if since < rise:
		k = 1.0 - pow(1.0 - since / rise, 3.0)
	else:
		k = maxf(0.0, 1.0 - (since - rise) / maxf(0.01, dur - rise))
		k = k * k * (3.0 - 2.0 * k)
	var off := (flinch.dir as Vector3) * float(flinch.d) * k
	match String(flinch.style):
		"rigid":
			var sh: Dictionary = CreatureReactData.shared().read
			if since < float(sh.shudder_s):
				var amp := float(flinch.d) * 0.25 * (1.0 - since / float(sh.shudder_s))
				off += (flinch.dir as Vector3) * amp * sin(TAU * float(flinch.hz) * since)
		"vapour":
			off *= cos(since / maxf(0.01, dur) * TAU * 1.25)   # (blown out, springs back with two overshoots)
		"chain":
			off *= 0.6 + 0.4 * cos(since * TAU * 3.0)
	return [off, float(flinch.squash) * k]


func _accent(row: Dictionary, school: String, info: Dictionary, part: VoxelPart, at: Vector3) -> void:
	var cols: Dictionary = CreatureReactData.shared().flash
	var key := school
	if bool(info.get("cut", false)) or school == "blades":
		key = "cut"
	var hex := String(cols.get(key, ""))
	if school == "air":
		# Air: no flash (CLAUDE.md air vs telekinesis): grit streaks along the gust and its loose parts flutter.
		var fx = Fx.current
		if fx != null and not fx.headless:
			fx.burst("sandgrain", at, 6, (info.dir as Vector3), 1.4)
		_flutter(row, (info.dir as Vector3), float(info.dv))
		flash = {}
		return
	flash = {"t0": now, "color": Color(hex) if hex != "" else Color(1, 1, 1), "rim": school == "telekinesis"}


## Air: every loose part (wings, pages, pennant, leaves) kicked along the gust, then left to its rig.
func _flutter(row: Dictionary, way: Vector3, dv: float) -> void:
	var loose: Array = row.get("loose", [])
	for sec in loose:
		var b: VoxelPart = c.bodies.get(String(sec))
		if b != null and is_instance_valid(b) and b != c.torso and b.alive_count > 0:
			b.apply_central_impulse(way * maxf(0.5, dv) * b.mass * 0.5)


## The accent now: [colour, amount 0..1, rim 0..1] for the shader (CreatureVisual "react").
func accent_now() -> Array:
	var rim := 1.0 if gripped() else 0.0
	if flash.is_empty():
		return [Color(0.54, 0.24, 1.0), 0.0, rim]
	var s := CreatureReactData.f("flash_s")
	var since := now - float(flash.t0)
	var amt := clampf(1.0 - since / s, 0.0, 1.0) if since >= 0.0 else 0.0
	if bool(flash.rim):
		rim = maxf(rim, amt)
	return [flash.color, amt, rim]


# ------------------------------------------------------------------------------------------------ status (2.6)

func _status(dt: float) -> void:
	var m := Matter.current
	var acc := {"heat": 0.0, "cold": 0.0, "wet": 0.0, "charge": 0.0}
	if m != null and is_instance_valid(m):
		for q: VoxelPart in c.parts:
			if is_instance_valid(q) and q.alive_count > 0:
				var s := m.read(q)
				for key in acc:
					acc[key] = maxf(float(acc[key]), absf(float(s.get(key, 0.0))))
	# (the trials' own states write the same keys: a frozen drop, a burning page, a soaked sheet)
	var st := String(c.memory.get("state", ""))
	if st == "frozen":
		acc.cold = maxf(float(acc.cold), 1.0)
	if float(c.memory.get("burn_until", 0.0)) > c.age:
		acc.heat = maxf(float(acc.heat), 1.0)
	if float(c.memory.get("wet", 0.0)) > c.age:
		acc.wet = maxf(float(acc.wet), 1.0)
	acc["gripped"] = 1.0 if gripped() else 0.0
	status = acc
	# Particles of its matter's status (seeded, capped by Fx): embers, frost, drips, sparks; ~4 a second at full strength.
	_particle_t -= dt
	var fx = Fx.current
	if _particle_t > 0.0 or fx == null or fx.headless:
		return
	_particle_t = 0.25
	var sts: Dictionary = CreatureReactData.shared().statuses
	for key: String in ["heat", "cold", "wet", "charge"]:
		var amt := float(acc[key])
		if amt < 0.15:
			continue
		var kind := String((sts[key] as Dictionary).get("particles", ""))
		var map := {"embers": "embers", "frost": "frost", "drips": "drip", "sparks": "sparks"}
		if map.has(kind):
			var p := c.pos() + Vector3(0.0, c.extent.y * 0.5, 0.0)
			fx.burst(String(map[kind]), p, maxi(1, roundi(3.0 * amt)), Vector3.UP, 0.5)


## The status tint now: [colour, amount] (the strongest of heat, cold, wet, charge on its matter; CreatureVisual "status").
func status_tint() -> Array:
	var sts: Dictionary = CreatureReactData.shared().statuses
	var best := ""
	var amt := 0.0
	for key: String in ["heat", "cold", "wet", "charge"]:
		var a := float(status.get(key, 0.0))
		if a > amt:
			amt = a
			best = key
	if best == "" or amt < 0.05:
		return [Color(0, 0, 0), 0.0]
	var s: Dictionary = sts[best]
	return [Color(String(s.tint)), clampf(amt, 0.0, 1.0) * float(s.tint_k)]


## The rig's status offset for a section's joint (rad): burning paper curls, soaked paper sags, frozen joints hold.
func rig_bias(section: String) -> float:
	var sts: Dictionary = CreatureReactData.shared().statuses
	var row := c.react_row()
	var soft := CreatureReactData.style_of(row, section) == "soft"
	var b := 0.0
	if soft:
		b += float(status.get("heat", 0.0)) * float(sts.heat.get("rig_rad", 0.0))
		b -= float(status.get("wet", 0.0)) * float(sts.wet.get("rig_rad", 0.0))
	return b


## Frozen or gripped: its joints stop their secondary motion.
func rig_still() -> bool:
	return float(status.get("cold", 0.0)) >= 0.5 or gripped()


# ------------------------------------------------------------------------------------------------ the tick

func tick(dt: float) -> void:
	now += dt
	_grips(dt)
	_motion(dt)
	_status(dt)
