class_name DuelWard
extends Node
## The Ward in a duel (docs/DESIGN.md "הגנה והתחמקות"; docs/tech/duel_core.md, package B): the empty hand's button holds a
## pane of light in front of the camera that takes every spell from the front. Durability defense.ward_durability 100; an
## uncharged Bolt costs defense.ward_bolt_damage 25-40, a great charged spell breaks it at once (the cost is the spell path's:
## SpellContact.ward_cost); broken: the hand recoils and there is no Ward for defense.ward_broken_s 2.5 (and the button must be
## pressed again: the recoil spent the hold); lowered it refills defense.ward_regen_per_s 20; while held: no mana refill
## (ManaPool.ward_up), walk x defense.ward_walk 0.7 (CasterInput.walk_mods["ward"]), the push through it x defense.ward_push
## 0.5 (Knockback.ward_check), no stroke begins and the wand cannot change hands (CasterInput.trial_guard: the same guard the
## academy trials hold); only counter-glyphs would draw (the deflect: not built this stage). It does not rise mid-stroke, in
## the air (a jump lowers it: "באוויר אין זינוק ואין Ward"), broken or sealed. Sealed in the final test (DuelMatch at
## duel.final_test_at_s: seal(true)).
## Cover: a spell whose way comes from within defense.ward_cover_deg of where his camera looks (flat) meets the pane; from the
## side or behind it passes ("פגיעה בזרוע מאחור או מהצד עוברת את ה-Ward"). A rune's burst from below: Knockback.rune_ward_k
## reads his view's pitch below the horizon (rune_ward_check).
## THE ONE OWNER of the Ward's durability: every spell path that meets the pane (a bolt's piece, a beam's window, a Burst or
## Nova from the front) charges it through take() (installed as Knockback.ward_take, request R8: SpellPhysics.ward_contact,
## the beam window and DuelSpells._area call it instead of keeping ward_hp; beam_take / area_take are the two helpers those
## paths call). install_hooks() sets Knockback.ward_check / rune_ward_check / ward_take (and the dash's dodge_check, R3), and
## DuelMatch calls it every round (a new court, new fighters).
## The look: WardFx (scripts/ordan/vfx/ward_fx.gd, public hit / step only; never with a screen-less run), driven from this
## node's own strikes, never from SpellPhysics.ward_log. Sound cues (R6, through the VfxDirector's SoundCues when there is one):
## ward_raise, ward_crack_1..3 as the durability crosses defense.ward_crack_frac, ward_break. Every cue asked is kept in
## `cues` (tests; a missing file plays nothing).

signal raised(w: Wizard)
signal lowered(w: Wizard)
signal struck(w: Wizard, at: Vector3, cost: float, hp_left: float)
signal broken(w: Wizard)

static var by_fighter: Dictionary = {}   ## Fighter instance id -> DuelWard

var wizard: Wizard
var input: CasterInput
var pool: ManaPool
var up := false                    ## held now (and not broken, not sealed)
var hp := 100.0
var broken_until := -1.0           ## the clock until which it cannot be raised
var sealed := false                ## the final test: no Ward for the rest of the round
var clock := 0.0
var button := false                ## the empty hand's button is down
var need_press := false            ## broken (the hand recoiled): the button must come up and go down again
var stage := 0                     ## the crack stage reached (0 whole .. defense.ward_crack_frac's size)
var strikes: Array = []            ## every take(): {t, at, cost, hp, school, broke} (tests, the replay)
var cues: Array = []               ## every sound cue asked: {cue, t}
var fx: WardFx                     ## the pane's look (null headless or when fx_on is false)
var fx_on := true                  ## draw the pane (off: headless, tests)
var _fid := 0
var bolt_grace_ticks := 0           ## Zero unless the host measures a remote defender's round trip.


## The Ward for `w` (its input's empty-hand button, its pool), under `w`'s parent. Connects the input's ward_button and
## jump_pressed (a jump lowers it) and installs the hooks (idempotent; DuelMatch calls install_hooks again every round).
static func attach(w: Wizard, ci: CasterInput, p: ManaPool) -> DuelWard:
	var d := DuelWard.new()
	d.name = "DuelWard_" + w.name
	d.wizard = w
	d.input = ci
	d.pool = p
	d.hp = Tuning.f("defense.ward_durability")
	d.fx_on = DisplayServer.get_name() != "headless"
	if w.f != null:
		d._fid = w.f.get_instance_id()
		by_fighter[d._fid] = d
	if ci != null:
		ci.ward_button.connect(d.press)
		ci.jump_pressed.connect(d._on_jump)
	w.get_parent().add_child(d)
	install_hooks()
	return d


## `w`'s Ward (null when the duel gave him none: the trials, tests).
static func of(w: Wizard) -> DuelWard:
	if w == null or not is_instance_valid(w) or w.f == null or not is_instance_valid(w.f):
		return null
	var d: Variant = by_fighter.get(w.f.get_instance_id())
	return d if d is DuelWard and is_instance_valid(d) else null


## Whether `w` holds his Ward up now (package A: no stroke begins and nothing fires while it does).
static func held(w: Wizard) -> bool:
	var d := of(w)
	return d != null and d.up


## `f`'s Ward (by his body), or null.
static func of_fighter(f: Fighter) -> DuelWard:
	if f == null or not is_instance_valid(f):
		return null
	var d: Variant = by_fighter.get(f.get_instance_id())
	return d if d is DuelWard and is_instance_valid(d) else null


## A spell met `f`'s pane at `at`: take `cost` from its durability (it breaks at 0) and return what is left (-1: no Ward up,
## the spell meets HIM). Installed as Knockback.ward_take (request R8: SpellPhysics.ward_contact, beam_take and area_take).
static func take(f: Fighter, cost: float, at: Vector3, school: String) -> float:
	var d := of_fighter(f)
	if d == null or not d.up:
		return -1.0
	return d._take(cost, at, school)


## Knockback.ward_check: whether `f`'s raised Ward takes a push (or a spell) travelling along `dir` (it comes from the front).
static func covers(f: Fighter, dir: Vector3) -> bool:
	var d := of_fighter(f)
	return d != null and d.up and d.covers_dir(dir)


## Knockback.rune_ward_check: how far below the horizon his view is pitched (degrees) while his Ward is raised, else -INF.
static func rune_pitch(f: Fighter) -> float:
	var d := of_fighter(f)
	if d == null or not d.up or d.input == null or d.input.cam == null:
		return -INF
	return -rad_to_deg(d.input.cam.pitch)


## A Beam's stream from `from` meets `f` this window (`window_s` seconds of it, its cast's charge factor `charge_k`): when his
## raised Ward covers it the pane takes defense.ward_beam_cost_per_s x window x charge and the stream stops on it (true);
## false: no Ward in its way, the stream reaches him. R8's beam window calls it.
static func beam_take(f: Fighter, from: Vector3, window_s: float, charge_k: float, at: Vector3, school: String) -> bool:
	var d := of_fighter(f)
	if d == null or not d.up or f.torso == null or not d.covers_dir(f.torso.global_position - from):
		return false
	d._take(Tuning.f("defense.ward_beam_cost_per_s") * maxf(window_s, 0.0) * maxf(charge_k, 1.0), at, school)
	return true


## A Burst or Nova centred at `centre` reaches `f` with `share` of its blast (SpellPhysics.blast_share: 1 at its centre):
## when his raised Ward faces it the pane takes defense.ward_area_cost x share x charge (true: no body voxels, the push x
## defense.ward_push through Knockback.ward_check); false: it lands on him. R8's DuelSpells._area calls it.
static func area_take(f: Fighter, centre: Vector3, share: float, charge_k: float, school: String) -> bool:
	var d := of_fighter(f)
	if d == null or not d.up or f.torso == null:
		return false
	var c := f.torso.global_position
	if not d.covers_dir(c - centre):
		return false
	var at := c + (centre - c).normalized() * Tuning.f("defense.ward_pane_front_m") if centre.distance_to(c) > 1e-3 else c
	d._take(Tuning.f("defense.ward_area_cost") * clampf(share, 0.0, 1.0) * maxf(charge_k, 1.0), at, school)
	return true


## Set Knockback.ward_check, rune_ward_check and ward_take to this file's statics (and the dash's Knockback.dodge_check to
## DuelDodge.passing, R3), and forget the Wards and dashes of bodies that are gone. Called by attach and by DuelMatch after
## each round's court is built (the statics outlive a court).
static func install_hooks() -> void:
	Knockback.ward_check = DuelWard.covers
	Knockback.rune_ward_check = DuelWard.rune_pitch
	Knockback.ward_take = DuelWard.take
	Knockback.dodge_check = DuelDodge.passing
	for dict: Dictionary in [by_fighter, DuelDodge.by_fighter]:
		for k in dict.keys():
			if not is_instance_valid(dict[k]) or not is_instance_valid(instance_from_id(k)):
				dict.erase(k)


## Take the hooks off again (a test, or a scene that is no duel after one): Knockback's Ward and dash hooks unset.
static func remove_hooks() -> void:
	Knockback.ward_check = Callable()
	Knockback.rune_ward_check = Callable()
	Knockback.ward_take = Callable()
	Knockback.dodge_check = Callable()


## What the HUD's Ward arc shows: {up, hp, max, broken_left_s, sealed}.
func state() -> Dictionary:
	return {"up": up, "hp": hp, "max": Tuning.f("defense.ward_durability"), "broken_left_s": maxf(0.0, broken_until - clock), "sealed": sealed}


## Host receives RTT samples from its own transport. No timestamp from a
## client enters this decision. Round down so a step cannot exceed the cap.
func set_host_rtt_ms(rtt_ms: float) -> void:
	var m := DuelMatch.current
	if not is_instance_valid(m) or not m.networked or not is_instance_valid(m.court) or not is_instance_valid(m.court.solid):
		return
	if not is_instance_valid(wizard) or m.wizard(wizard.slot) != wizard:
		return
	if not m.opts.get("dedicated", false) and (int(m.opts.get("local_slot", 0)) != 0 or wizard.slot != 1):
		return
	var ms := clampf(rtt_ms * 0.5, 0.0, Tuning.f("defense.rewind_ms")) if is_finite(rtt_ms) else 0.0
	bolt_grace_ticks = floori(ms * Engine.physics_ticks_per_second / 1000.0)
	# One callback for the whole court. A new sample from any connection
	# must leave every other defender's window intact.
	var active := false
	for w: Wizard in m.court.wizards:
		var ward := of(w)
		if ward != null and ward.bolt_grace_ticks > 0:
			active = true
			break
	m.court.solid.ward_window = DuelWard._bolt_window if active else Callable()


## Only a frontal first contact on the remote wizard can wait. The original
## sweep already excluded dodges. The ordinary Ward law still decides at
## resolution, including its facing, a broken pane and competing impacts.
static func _bolt_window(p: SolidPieces.Piece, part: VoxelPart) -> int:
	if part.severed or part.missing or not part.fighter is Fighter:
		return 0
	var ward := of_fighter(part.fighter)
	if ward == null or ward.bolt_grace_ticks <= 0 or ward.up or not is_instance_valid(ward.wizard):
		return 0
	var m := DuelMatch.current
	var slot := ward.wizard.slot
	if not is_instance_valid(m) or (m.phase != "fight" and (m.phase != "final_test" or m.wards_seal())) or m.wizard(slot) != ward.wizard:
		return 0
	if not is_instance_valid(p.caster) or p.caster == ward.wizard.f:
		return 0
	var shooter := m.wizard(p.caster.slot)
	if not is_instance_valid(shooter) or shooter.f != p.caster:
		return 0
	if not ward.can_raise() or not ward.covers_dir(p.vel):
		return 0
	var left := (minf(m.final_test_at_s(), m.round_s()) if m.wards_seal() else m.round_s()) - m.clock
	return mini(ward.bolt_grace_ticks, maxi(0, floori(left * Engine.physics_ticks_per_second) - 1))


## The final test seals it (DuelMatch): lowered at once and never raised again this round.
func seal(on: bool) -> void:
	sealed = on
	if on and up:
		_lower()


## The empty hand's button (CasterInput.ward_button).
## A press inside the broken time is spent (the hand recoiled): the Ward needs a press after it.
func press(down: bool) -> void:
	button = down
	if not down:
		need_press = false
	elif clock < broken_until:
		need_press = true


## Whether a spell travelling along `dir` comes at the pane: from within defense.ward_cover_deg of where his camera looks,
## flat (the side and behind pass).
func covers_dir(dir: Vector3) -> bool:
	var come := Vector3(-dir.x, 0.0, -dir.z)
	if come.length() < 1e-4:
		return false   # (straight down or up: a rune's burst is rune_pitch's)
	return come.normalized().dot(facing()) >= cos(deg_to_rad(Tuning.f("defense.ward_cover_deg")))


## Where the pane faces (flat, unit): his camera's look, else his body's.
func facing() -> Vector3:
	if input != null and input.cam != null and is_instance_valid(input.cam):
		return input.cam.flat_forward()
	var y := wizard.face_yaw if wizard != null else 0.0
	return Vector3(sin(y), 0.0, cos(y))


## Whether the Ward may be up now (the button aside).
func can_raise() -> bool:
	if sealed or need_press or clock < broken_until or hp <= 0.0:
		return false
	if wizard == null or not is_instance_valid(wizard) or wizard.f == null or not wizard.f.alive:
		return false
	if input != null and input.drawing:
		return false   # (no Ward mid-stroke: the empty hand's press while drawing is consumed)
	var loose: Dictionary = wizard.f.arm.get("L" if wizard.wand_side() == "R" else "R", {})
	for joint: String in ["fore", "upper"]:
		if is_instance_valid(loose.get(joint)) and loose[joint].has_meta(&"dead_cut_k"):
			return false
	return not wizard.airborne()


func _physics_process(dt: float) -> void:
	clock += dt
	if wizard == null or not is_instance_valid(wizard):
		return
	var want := button and can_raise()
	if want and not up:
		_raise()
	elif up and not want:
		_lower()
	if not up and clock >= broken_until:
		hp = minf(Tuning.f("defense.ward_durability"), hp + Tuning.f("defense.ward_regen_per_s") * dt)
		_restage()
	if pool != null:
		pool.ward_up = up
	if fx != null and is_instance_valid(fx):
		fx.durability = hp
		_place_fx()
		fx.step(dt)


func _raise() -> void:
	up = true
	if input != null:
		input.walk_mods["ward"] = Tuning.f("defense.ward_walk")
		input.trial_guard = true
	if fx_on and (fx == null or not is_instance_valid(fx) or fx.broken):
		if fx != null and is_instance_valid(fx):
			fx.queue_free()
		fx = WardFx.new()
		add_child(fx)
	if fx != null:
		fx.visible = true
		fx.durability = hp
		_place_fx()
	_cue("ward_raise")
	raised.emit(wizard)


func _lower() -> void:
	up = false
	if input != null:
		input.walk_mods.erase("ward")
		input.trial_guard = false
	if pool != null:
		pool.ward_up = false
	if fx != null and is_instance_valid(fx) and not fx.broken:
		fx.visible = false
	lowered.emit(wizard)


func _on_jump() -> void:
	if up:
		_lower()   # (no Ward in the air; it rises again once he lands, if the button is still down)


func _take(cost: float, at: Vector3, school: String) -> float:
	cost = maxf(cost, 0.0) if is_finite(cost) else 0.0
	hp = maxf(0.0, hp - cost)
	var broke := hp <= 0.0
	strikes.append({"t": clock, "at": at, "cost": cost, "hp": hp, "school": school, "broke": broke})
	if fx != null and is_instance_valid(fx):
		fx.hit(at, Wizard.school_color(school) if school != "" else Color(1, 1, 1), cost)
	struck.emit(wizard, at, cost, hp)
	if broke:
		_break()
	else:
		_restage(true)
	return hp


## The crack stages the durability has crossed (defense.ward_crack_frac): a cue for each new one (R6), and WardFx.crack(stage)
## when the look has it (R7). Refilling takes them back.
func _restage(cue := false) -> void:
	var fr: Array = Tuning.arr("defense.ward_crack_frac")
	var mx := Tuning.f("defense.ward_durability")
	var s := 0
	for x in fr:
		if hp < float(x) * mx:
			s += 1
	if s > stage and cue:
		for k in range(stage + 1, s + 1):
			_cue("ward_crack_%d" % k)
	if fx != null and is_instance_valid(fx):
		fx.crack(s)
	stage = s


func _break() -> void:
	up = false
	need_press = true
	broken_until = clock + Tuning.f("defense.ward_broken_s")
	if input != null:
		input.walk_mods.erase("ward")
		input.trial_guard = false
	if pool != null:
		pool.ward_up = false
	_recoil()
	_cue("ward_break")
	broken.emit(wizard)
	lowered.emit(wizard)


## "כשה-Ward נשבר, היד נרתעת לאחור": the empty hand's forearm is thrown back toward him (defense.ward_recoil_mps, a real
## impulse on the part, never a canned pose).
func _recoil() -> void:
	var f := wizard.f
	if f == null or not is_instance_valid(f):
		return
	var side := CastBody.other(wizard.wand_side())
	if not f.arm.has(side) or not CastBody.hand_there(wizard, side):
		return
	var fore: VoxelPart = f.arm[side].fore
	var back := -facing() + Vector3.UP * Tuning.f("defense.ward_recoil_up")
	fore.apply_central_impulse(back.normalized() * Tuning.f("defense.ward_recoil_mps") * fore.mass)


func _place_fx() -> void:
	var f := wizard.f
	if f == null or not is_instance_valid(f) or f.torso == null:
		return
	var fwd := facing()
	var at := f.torso.global_position + (fwd * Tuning.f("defense.ward_pane_front_m") + Vector3.UP * Tuning.f("defense.ward_pane_up_m")) * f.grown
	# (the pane's local -Z faces what comes at him: WardFx; as large as he is: GrowingWizard)
	fx.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP) * f.grown, at)


func _cue(cue: String) -> void:
	cues.append({"cue": cue, "t": clock})
	var d := VfxDirector.current
	if d != null and is_instance_valid(d) and d.cues != null and wizard != null and wizard.f != null and wizard.f.torso != null:
		d.cues.schedule(cue, d.frame, wizard.f.torso.global_position, hash([cue, _fid, strikes.size()]))


func _exit_tree() -> void:
	if by_fighter.get(_fid) == self:
		by_fighter.erase(_fid)
