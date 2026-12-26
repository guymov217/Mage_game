class_name ManaPool
extends RefCounted
## The caster's two resources (docs/DESIGN.md "מאנה, ריכוז וסיכון"): MANA pays for the spell, FOCUS pays for the motion.
##   mana  mana.max, regenerates mana.regen_per_s starting mana.regen_delay_s after the last cast
##         (x duel.final_test_mana_regen in the final test; not while a Ward is held: "בזמן ההחזקה המאנה לא מתמלאת";
##         not while a spell waits charged at the tip: "בזמן שקסם טעון ... המאנה לא מתמלאת")
##   focus focus.max, regenerates focus.regen_per_s while not drawing (x focus.bleeding_regen while bleeding),
##         drains focus.drain_drawing_per_s while drawing, and on hits and falls
## Low focus adds tremor to the line (tremor(); the input layer adds it). Spending honours debt: a spell that costs more
## than the mana left still goes out and the shortfall is returned as blood debt (a bleeding wound on the casting arm).
## Tick-based and deterministic: call step(dt) from the physics tick (or a test loop).

var mana: float = 0.0
var focus: float = 0.0
var time: float = 0.0                 ## seconds since the pool was made (the host's match clock)
var last_cast_time: float = -1.0e9
var drawing: bool = false             ## the wand button is down and a stroke is being drawn
var bleeding: bool = false
var final_test: bool = false
var ward_up: bool = false
var orbit_regen := 1.0                ## only the offline Orbit executor changes this while its ring is live
var charged: bool = false             ## a spell waits charged at the tip: no refill ("בזמן שקסם טעון ... המאנה לא מתמלאת")
var blood_debt_total: float = 0.0     ## all debt taken this round (stats, tests)


func _init() -> void:
	mana = Tuning.f("mana.max")
	focus = Tuning.f("focus.max")


func step(dt: float) -> void:
	if not (dt > 0.0) or not is_finite(dt):     # also catches NaN: a broken tick never poisons the clock
		return
	var t0 := time
	time += dt
	# mana: only the part of this tick after the regen delay counts, so the timeline does not depend on the tick size
	if not ward_up and not charged:
		var start := last_cast_time + Tuning.f("mana.regen_delay_s")
		var eligible := clampf(time - maxf(start, t0), 0.0, dt)
		var rate := Tuning.f("mana.regen_per_s") * (Tuning.f("duel.final_test_mana_regen") if final_test else 1.0)
		mana = minf(Tuning.f("mana.max"), mana + rate * eligible * orbit_regen)
	# focus
	if drawing:
		focus = maxf(0.0, focus - Tuning.f("focus.drain_drawing_per_s") * dt)
	else:
		var regen := Tuning.f("focus.regen_per_s") * (Tuning.f("focus.bleeding_regen") if bleeding else 1.0)
		focus = minf(Tuning.f("focus.max"), focus + regen * dt)


func begin_draw() -> void:
	drawing = true


func end_draw() -> void:
	drawing = false


## Copy the live resources into the context the grammar reads (call at release, before Grammar.compose).
func sync(ctx: CastContext) -> CastContext:
	ctx.mana = mana
	ctx.focus = focus
	ctx.now = time
	ctx.final_test = final_test
	ctx.bleeding = bleeding
	return ctx


## A price as the pool takes it: NaN, infinite or negative reads as 0 (a broken spec never poisons the pool).
static func _price(x: float) -> float:
	return x if is_finite(x) and x > 0.0 else 0.0


## Pay for a spell that went out. Returns the blood debt: the mana that was missing (0 when it was affordable), plus the
## blood a blood-school spell pays instead of mana (Grammar extras "blood_price").
func spend(spec: SpellSpec) -> float:
	drawing = false
	var cost := _price(spec.mana_cost)
	var paid := minf(maxf(mana, 0.0), cost)
	var debt := maxf(0.0, cost - paid) + _price(float(Grammar.extras(spec).get("blood_price", 0.0)))
	mana -= paid
	focus = clampf(focus - _price(spec.focus_cost), 0.0, Tuning.f("focus.max"))
	last_cast_time = time
	blood_debt_total += debt
	return debt


## Cancel (middle button) before release: the spell is lost, casting.cancel_mana_refund of its estimated mana comes back
## (so the rest is paid, never into debt) and it costs casting.cancel_focus_cost focus. Returns the mana lost.
func cancel(spec_estimate: SpellSpec) -> float:
	drawing = false
	var est := _price(spec_estimate.mana_cost) if spec_estimate != null else 0.0
	var lost := minf(maxf(mana, 0.0), est * (1.0 - Tuning.f("casting.cancel_mana_refund")))
	mana -= lost
	focus = maxf(0.0, focus - Tuning.f("casting.cancel_focus_cost"))
	last_cast_time = time
	return lost


## A Beam held for another tick: drain `amount` mana. Returns the shortfall (> 0: the mana ran out; the executor ends it).
func drain(amount: float) -> float:
	amount = _price(amount)
	var paid := minf(maxf(mana, 0.0), amount)
	mana -= paid
	last_cast_time = time
	return amount - paid


## Blood replaces mana for this channel. Keep the release cost on the
## original spec and count ongoing payments in the round ledger only.
func drain_blood(amount: float) -> float:
	var paid := _price(amount)
	blood_debt_total += paid
	last_cast_time = time
	return paid


## A hit drains focus (severity 1 = a normal hit).
func hit(severity: float = 1.0) -> void:
	focus = maxf(0.0, focus - Tuning.f("focus.hit_drain") * _price(severity))


func fall() -> void:
	focus = maxf(0.0, focus - Tuning.f("focus.fall_drain"))


## 0 while focus >= focus.low_tremor_below, rising linearly to 1 at zero focus.
func tremor() -> float:
	var low := Tuning.f("focus.low_tremor_below")
	if low <= 0.0:
		return 0.0
	return clampf((low - focus) / low, 0.0, 1.0)


## tremor() as a jitter amplitude in screen heights (what the input layer adds to the drawn line).
func tremor_amplitude() -> float:
	return tremor() * Tuning.f("focus.tremor_amplitude_frac")
