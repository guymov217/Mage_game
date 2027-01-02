class_name Caster
extends Node
## The casting pipeline of one wizard (docs/DESIGN.md "מערכת ההטלה: ההנפה היא הקלט", "מהלך הטלה", "דקדוק הקסמים"):
## build steps 3 and 4 wired into the game. One per wizard, on his stroke source (CasterInput for the player; a bot will
## draw through the same signals).
##   While drawing (stroke_started .. release): every casting.live_read_s, when the pen has moved, Recognizer.live() reads
##   the part drawn since the last comma (~0.6 ms). Once the same school leads casting.live_stable_reads times in a row above
##   casting.color_confidence (or once above casting.live_sure_confidence), the trace's current part takes that school's
##   colour (data/schools.json); white-gold before.
##   The trace is in the world: the foe sees the same colour. A stop of casting.comma_pause_s blinks the line (trace.flash)
##   and starts a new part (the next glyph of a chain, or the ending after a charge): a chain reads in two colours; a part
##   that is still a straight flick keeps the previous part's colour (an ending is its glyph's own).
##   At the release (stroke_released): the whole stroke is one cast (glyph, dots, comma, second glyph, loops, charge,
##   ending, beam hold: the recognizer's stroke anatomy). Recognizer.recognize reads it, Grammar.cast composes the SpellSpec
##   (paying the ManaPool, remembering it in the CastContext), the trace's parts take their final glyphs' colours, and
##   `cast` is emitted with a CastEvent (spec, the RecognitionResult(s), the lock point, the wand's tip, the aim) for the
##   spell's execution (build step 5). Until then the release shows a placeholder: a flash at the wand's tip in the school
##   colour (CastFlash, no damage) and the spell's name above the caster in the player's language (SpellLabel, SpellNames).
##   A cancelled stroke casts nothing (CasterInput greys its trace). An Echo with nothing to repeat `fizzles`.
##   An Echo (a tap) is paid and recorded at the tap, but its repeated glyph shows in the world for casting.echo_preview_s
##   before `cast` goes out ("גם Echo מראה את הסמל שלו לפני שהוא יוצא"; CastEvent.out_time).
## Build step 7 ("מאנה, ריכוז וסיכון", "כשל הטלה", "פציעות משנות את ההטלה", "הטלה מעבר לשרביט": עמידה, ביטול):
##   MANA and FOCUS: his ManaPool steps on the physics clock (mana refills mana.regen_per_s from mana.regen_delay_s after a
##   cast; focus refills while he is not drawing and drains while he is); the release pays the SpellSpec's cost. Short of
##   mana the spell still goes out and the shortfall opens a bleeding wound on the casting forearm (blood.debt_*); at zero
##   mana a small Burst is the spark, paid in focus (Grammar). A blow drains focus by its damage (focus.hit_*), a fall
##   by focus.fall_drain; low focus shakes the line (CasterInput.tremor_frac).
##   FAILURE by the reading's confidence (Recognizer + Grammar: clean / mixture / crumble / backfire): the placeholder shows
##   it (CastFlash: a mixture in its two schools' colours, the trace too; a crumble small with falling crumbs; a backfire
##   bursting back on his wand, which loses wand.backfire_voxels; a perfect cast a white ring).
##   CANCEL: the middle button or Esc pays (1 - casting.cancel_mana_refund) of what the stroke drawn so far would have cost
##   and casting.cancel_focus_cost focus ("הקסם מתבטל ו-30% מהמאנה חוזרים", "כל ביטול עולה ריכוז"); the wand lost from the
##   hand costs nothing. `cancelled` tells what it cost.
##   STANCE at the release (CastBody.stance: standing / running / airborne) and his velocity go to the grammar.
##   INJURIES (CastBody): a cracked or broken casting arm shakes the line; a blow to the head makes the reading stricter
##   for injury.head_hit_s; bleeding slows focus; burning costs focus. A cut-off wand hand drops the wand and the other
##   hand catches it after casting.one_hand_catch_s (it casts from then on, as the off hand if it is); both hands gone:
##   `hands_lost` (the round is lost) and no stroke begins.
## DRAW-THEN-AIM (DESIGN "צייר, ואז כוון"; docs/tech/duel_core.md 4.2), behind `draw_then_aim` (off: every form leaves at the
##   release, as the trials and the phase-2 suites expect; DuelMatch turns it on):
##   the release of a FIRED form (casting.fired_forms) pays it then (the stance's power, the size, the perfect cast, the mana
##   are fixed here) and CHARGES it at the tip (`charge`, `charged`; ManaPool.charged: no refill; walk x
##   casting.walk_speed_while_charged); the glyph shrinks into the tip (WandTrace.shrink_into) and the orb hums there
##   (ChargeView, through the VFX); the camera is free and the wand arm follows the crosshair. It LEAVES at the fire click
##   (fire(): refused while his Ward is up or a hold is set) or BY ITSELF casting.charge_max_s after the release (the
##   auto-fire: it leaves under a held Ward too, Guy 20 Dec), toward the point under the crosshair THEN: the tip, the lock
##   point, its normal and the aim are re-taken at the fire, and so are the running momentum a Bolt carries and the
##   airborne downward launch (retake_motion). `cast` keeps its meaning: the spell leaves the wand. A severed wand arm or the
##   wand lost from that hand fizzles it (its mana stays paid); the round's end drops it (drop_charge). A Beam fired by hand
##   lasts while the button is held (CastEvent.held_fn) and follows the crosshair no faster than aim.beam_follow_deg_s
##   (CastEvent.aim_fn); fired by itself it streams aim.autofire_beam_s. An INSTANT form (Burst, Nova, Imbue, Orbit) leaves
##   at the release as before. `forms_allowed` (the duel: duel.forms) turns any other form into a CRUMBLE: its crumble
##   price is paid, no spell leaves (`refused`, the caption is the HUD's).
## The live game reads only the MVP's schools' symbols (data/schools.json mvp: "אסכולות: אש, מים, אדמה, אוויר, קרח,
## טלקינזיס"), so a mixture is always of two of them.
## Deterministic on the physics clock: the same strokes give the same specs (tests/test_ordan_casting.gd, test_ordan_mana.gd).

signal cast(ev: CastEvent)
signal fizzled(stroke: Stroke, lock_point: Vector3, reason: String)   ## nothing came out: "unreadable" | "no_echo" (an Echo with no spell to repeat)
signal live_read(part: int, reading: Dictionary)
signal cancelled(stroke: Stroke, info: Dictionary)   ## {reason, mana_lost, focus_cost, estimate: SpellSpec or null}
signal hands_lost(wizard: Wizard)                     ## both hands gone: he cannot cast, the round is his loss
# (duel core stub, docs/tech/duel_core.md section 4; package A owns this file: draw-then-aim). `cast` keeps its meaning for
# every listener (DuelSpells.execute, CreatureDirector._cast, tests): the spell LEAVES THE WAND. A fired form (Bolt, Beam,
# Wall, Rune, Raise, Mark, Tether: casting.fired_forms) is paid and charged at the release (`charged`) and leaves at the
# fire click or by itself after casting.charge_max_s; an instant form (Burst, Nova, Imbue, Orbit) leaves at the release.
signal charged(ev: CastEvent)                         ## released, paid, the orb at the tip (ev.charged_at): free aim begins
signal charge_ended(ev: CastEvent, how: String)       ## "fired" | "auto" | "fizzled" (wand arm or wand lost) | "dropped" (round over)
signal refused(ev: CastEvent)                         ## unpaid draft ban (banned_school), or a form paid as a crumble

var wizard: Wizard
var input: CasterInput
var recognizer: Recognizer
var ctx: CastContext
var pool: ManaPool
var show_placeholder := true        ## the flash and the name (off for silent tests)
var own_release := Callable()       ## (CastEvent) -> bool: a spell that shows its own release takes the flash's place
var language := ""                  ## the name's language ("" = the player's, Loc.code())
var last_event: CastEvent
var events: Array[CastEvent] = []   ## every cast of this wizard (tests, replays)
var clock := 0.0                    ## physics time since attached
# live reading
var part := 0                       ## the trace part being drawn (0 = the first glyph)
var part_schools: Array[String] = []   ## the school each part was coloured with ("" = not yet)
var live_reads := 0
var live_us_total := 0
var live_us_max := 0
var last_reading: Dictionary = {}
var symbols: Array = []:
	set(value):
		symbols = value
		# Build missing template LUTs when entering a room or changing
		# the spellbook rather than during the first stroke.
		if recognizer != null:
			recognizer.prepare_symbols(value)
var last_cancel: Dictionary = {}
var head_hit_until := -1.0          ## the clock until which a blow to his head makes the reading stricter
var lost_hands := false
var ink_penalty := 0.0
var leech_penalty := 0.0
var focus_hits := 0                 ## blows that cost him focus (tests)
var velocity_avg := Vector3.ZERO   ## his velocity along the floor, smoothed over his gait (casting.velocity_avg_s)
## (duel core stub) the spell charged at his wand tip, waiting for the fire click (null: none). Package A.
var charge: ChargedSpell
## (duel core stub) while drawing, what releasing now would cost (the HUD's quill preview, package C reads it):
## {"school": String, "cost": float, "debt": float, "perfect": bool}; {} when nothing is read yet. Package A fills it.
var preview: Dictionary = {}
## Cancel reasons that cost nothing (nothing was chosen): the wand lost, a rune's hold, a dash (DESIGN "זינוק באמצע ציור
## מבטל את הציור בלי עלות מאנה"), the round's end.
const FREE_CANCEL := ["wand_lost", "held", "dodge", "round"]
## Fired forms charge at the tip and wait for the fire (the duel); off, every form leaves at the release (the trials).
var draw_then_aim := false
## Seconds to aim after release. Only the wooden-target practice lane extends this.
var charge_max_s := Tuning.f("casting.charge_max_s")
## The forms that have power here (the duel: duel.forms); empty: every form. Any other crumbles (`refused`).
var forms_allowed: Array = []
## Some rooms have no handler for an ending at all. Keep such attempts
## out of the paid history, including the spell that Echo can repeat.
var unavailable_forms: Array[String] = []
var earth_spring := false
## A friends' room (scripts/duel/friends_magic.gd): asked with (form, reading), true or false for a drawing that holds an
## academy glyph, null for any other. `open_forms`: the endings that some glyph has power with only there.
var open_magic := Callable()
var open_forms: Array = []
var hearth_raise := false
## The draft limits execution only. Keep the complete alphabet in read_opts.
var schools_banned: Array = []
## The charged spell's look at the tip (ChargeView: the orb through the VFX, the reticle, the world ghosts); off in silent tests.
var show_charge_view := true
var _grace_until := -INF               ## the clock until which a press of the wand hand is consumed (casting.fire_grace_s)
var _beam: Dictionary = {}             ## the Beam streaming now: {ev, dir, dist, auto, until}
var _walls: Array = []                 ## the walls he raised that still stand by their time: {at, dir, until} (duel.max_walls)
var _arm_tremor := HandTremor.new()    ## the broken wand arm's shake on the charged reticle (and the aim it fires along)
var _was_down := false
var _catch_t := -1.0
var _lead := ""
var _lead_n := 0
var _next_read := 0.0
var _read_size := 0
var _tip_since := -1.0
var _tip_sample := -1
var _tip_ready := false
var _tip_anchor := Vector2.ZERO
var _paused := false
var _flick := -1                   # the rest at the pen now: 1 after a flick (a release is a Bolt or a Beam), 0 not, -1 not read
var _flick_t := 0.0                # when that flick ended (s into the stroke)
var _flick_wire := PackedInt32Array() # canonical positions and sample times at the last reading
var _flick_ms := 0                   # button-up clock of that reading, in wire milliseconds
var _flick_held := 0.0               # exact hold awarded by Recognizer, including a recovered slip
var _flick_extra := 0.0              # recovered rest before a slip at the end
var _flick_motion := PackedVector2Array() # samples used to decide the flick, excluding the idle tail
var _flick_stops: Array = []
var _last_stroke: Stroke              ## the stroke of his last cast that was not an Echo (what an Echo shows before it goes out)
var _last_trace_result: RecognitionResult
var read_as := ""                         ## the form the last released stroke was read as ("" not read)
var _pending: Array = []              ## Echoes shown and waiting to go out: [{ev, due, trace}]


## The seat owns the recognizer and the observer connections. Injuries,
## echoes, resources and charged gestures belong to one life only.
func reset_life(fresh: Wizard) -> void:
	if is_instance_valid(wizard) and wizard.f.hit_taken.is_connected(_on_hit):
		wizard.f.hit_taken.disconnect(_on_hit)
	wizard = fresh
	wizard.f.hit_taken.connect(_on_hit)
	pool.mana = Tuning.f("mana.max")
	pool.focus = Tuning.f("focus.max")
	pool.last_cast_time = -INF
	pool.ward_up = false
	pool.drawing = false
	pool.charged = false
	pool.bleeding = false
	ctx = CastContext.new()
	charge = null
	preview.clear()
	_beam.clear()
	_pending.clear()
	_last_stroke = null
	_last_trace_result = null
	last_event = null
	remove_meta(&"ord_previous_place")
	_was_down = false
	_catch_t = -1.0
	_grace_until = -INF
	velocity_avg = Vector3.ZERO
	head_hit_until = -1.0
	lost_hands = false
	ink_penalty = 0.0
	leech_penalty = 0.0


## A caster for `ci`'s wizard: listens to its strokes.
static func attach(ci: CasterInput) -> Caster:
	var c := Caster.new()
	c.name = "Caster_" + ci.wizard.name
	c.input = ci
	c.wizard = ci.wizard
	c.recognizer = Recognizer.new()
	c.ctx = CastContext.new()
	c.pool = ManaPool.new()
	c.symbols = mvp_symbols()
	if c.wizard.f != null:
		c.wizard.f.hit_taken.connect(c._on_hit)
	ci.stroke_started.connect(c._on_started)
	ci.stroke_released.connect(c._on_released)
	ci.stroke_cancelled.connect(c._on_cancelled)
	ci.caster = c
	c._arm_tremor.reseed(hash([ci.tremor_seed, c.wizard.slot, "reticle"]))
	ci.add_child(c)
	return c


## The symbols of the MVP's schools (data/schools.json mvp), in the schools' order.
static func mvp_symbols() -> Array:
	var out: Array = []
	var f := FileAccess.open("res://data/schools.json", FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	if d is Dictionary:
		for sc: Dictionary in d.get("schools", []):
			if bool(sc.get("mvp", false)):
				out.append(String(sc["symbol"]))
	return out


## What the recognizer is told about him now (the symbols he may draw, a ringing head).
func read_opts() -> Dictionary:
	var o := {}
	if ctx != null and ctx.ranked:
		o["ranked"] = true
	if ink_penalty > 0.0 or leech_penalty > 0.0:
		o["ink"] = ink_penalty
		o["leech"] = leech_penalty
	if not symbols.is_empty():
		o["symbols"] = symbols
	if head_hit():
		o["head_hit"] = true
	var here := forms_here()
	if not here.is_empty():
		o["forms"] = here
	return o


## The endings with power here, for the reader ([]: every one): another one is read only when it is drawn plainly
## (Recognizer: opts.forms), so a crooked Bolt is not refused as a Raise.
func forms_here() -> Array:
	if forms_allowed.is_empty() and unavailable_forms.is_empty():
		return []
	var out: Array = []
	for form: String in Grammar.ending_ids():
		if form in unavailable_forms:
			continue
		var gated := form in Grammar.DESIGNED_FORMS and has_meta(&"mark_gate")
		if (has_meta(StringName(form + "_gate")) if gated else forms_allowed.is_empty() or form in forms_allowed) \
				or ((earth_spring or hearth_raise) and form == "raise") or form in open_forms:
			out.append(form)
	return out


func head_hit() -> bool:
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_calm_hand"):
		return false
	return clock < head_hit_until


func _physics_process(dt: float) -> void:
	clock += dt
	pool.drawing = input != null and input.drawing
	pool.bleeding = CastBody.bleeding(wizard)
	pool.step(dt)
	_echo_out()
	if wizard != null and is_instance_valid(wizard):
		wizard.set_mana_glow(pool.mana / maxf(Tuning.f("mana.max"), 1e-6))   # mana reads at the wand's tip
	if wizard == null or wizard.f == null:
		return
	# a fall costs focus once, as he goes down
	var down: bool = wizard.f.state == "down"
	if down and not _was_down:
		pool.fall()
	_was_down = down
	velocity_avg = velocity_avg.lerp(CastBody.velocity(wizard), clampf(dt / maxf(Tuning.f("casting.velocity_avg_s"), 1e-3), 0.0, 1.0))
	# the hand shakes the line: low focus, and the casting arm's bones (half of it filtered: "המזהה מסנן חצי מהרעד")
	if input != null:
		var side := CastBody.side_of(input.stroke.hand) if input.drawing and input.stroke != null else wizard.wand_side()
		input.tremor_frac = (pool.tremor_amplitude() + CastBody.injury_tremor(wizard, side)) * (1.0 - Tuning.f("injury.tremor_filter"))
	_hands(dt)
	_charge_step(dt)
	_beam_step(dt)


## A cut-off wand hand: the wand fell; the hand that is left catches it after casting.one_hand_catch_s ("השרביט נופל
## והקוסם תופס אותו ביד שנשארה תוך 0.5 שניות"). Both hands gone: he cannot cast and the round is lost.
func _hands(dt: float) -> void:
	var f := wizard.f
	if f.has_meta(&"ord_pick_claim"):
		var active_side := ""
		if input!=null and input.drawing and input.stroke!=null:
			active_side = CastBody.side_of(input.stroke.hand)
		elif charge!=null:
			active_side = CastBody.side_of(charge.hand)
		elif beam_held():
			active_side = CastBody.side_of(int(_beam.hand))
		preload("res://scripts/duel/pairs/pick_claim.gd").step(wizard,dt,active_side)
	if not lost_hands and CastBody.hands_left(wizard) == 0:
		lost_hands = true
		if input != null:
			input.can_cast = false
			if input.drawing:
				input.cancel("wand_lost")
		hands_lost.emit(wizard)
		return
	if lost_hands or wizard.held_wand() != null:
		_catch_t = -1.0
		return
	var w: Weapon = wizard._wand
	if w == null or not is_instance_valid(w) or w.holder != null:
		return
	# it fell from a hand that is gone (cut off, or hanging by a strip: Fighter.hang lets go too)
	if w.last_side == "" or CastBody.hand_there(wizard, w.last_side):
		return
	var keep := ""
	for sd: String in ["R", "L"]:
		if CastBody.hand_there(wizard, sd) and not f.arm_broken(sd) and f.weapons.get(sd) == null:
			keep = sd
	if keep == "":
		return
	if _catch_t < 0.0:
		_catch_t = 0.0
	_catch_t += dt
	if _catch_t >= Tuning.f("casting.one_hand_catch_s"):
		_catch_t = -1.0
		if f.pick_up(keep, w):
			for sd: String in f.fell_with_arm.keys():
				if f.fell_with_arm[sd] == w:
					f.fell_with_arm.erase(sd)



## A blow landed on him: focus drains by how hard it was ("ריכוז ... פגיעות"); one to the head makes the reading
## stricter for injury.head_hit_s ("מכה בראש: הקו מטושטש, והמזהה פחות סולח ל-15 שניות").
func _on_hit(_f: Fighter, res: Dictionary) -> void:
	var dmg := float(res.get("dmg", 0.0))
	var removed: Array = res.get("removed", [])
	if not (dmg > 0.0) and removed.is_empty() and not res.has("cracked") and not res.has("fractured"):
		return
	var rng := Tuning.arr("focus.hit_severity")
	var sev := clampf(dmg / maxf(Tuning.f("focus.hit_ref_dmg"), 1e-6), float(rng[0]), float(rng[1]))
	pool.hit(sev)
	focus_hits += 1
	if String(res.get("part_name", "")) == "head":
		head_hit_until = clock + Tuning.f("injury.head_hit_s")


func _process(_dt: float) -> void:
	if input != null and input.drawing and input.stroke != null and input.trace != null and is_instance_valid(input.trace):
		input.trace.set_blur(1.0 if head_hit() and not (is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_beacons")) else 0.0)   # "מכה בראש: הקו מטושטש"
		_live()
		_hold()


func _on_started(_hand: int, _lock: Vector3) -> void:
	part = 0
	part_schools = [""]
	_lead = ""
	_lead_n = 0
	_next_read = 0.0
	_read_size = 0
	_tip_since = -1.0
	_tip_sample = -1
	_tip_ready = false
	last_reading = {}  # No live glyph until this stroke has been recognized.
	preview = {}
	_paused = false
	_flick = -1
	pool.begin_draw()
	var named := SpellLabel.over(wizard)
	if named != null:
		named.dimmed = true   # (the last spell's name steps back while the next stroke is drawn; the next name replaces it)


## The live reading and the comma's blink, once a frame while drawing.
func _live() -> void:
	var s := input.stroke
	var tr := input.trace
	var t := input.stroke_time()
	var last_t := s.times[s.times.size() - 1]
	_tip_tick(s,t,last_t)
	# a stop of a comma's length: the line blinks and what comes next is a new part
	# Waiting before the first movement is not an empty glyph. A phantom
	# part here shifts every colour by one when the real comma arrives.
	if t - last_t >= Tuning.f("casting.comma_pause_s") and tr.pts.size() - tr.part_starts[-1] >= 2:
		if not _paused:
			_paused = true
			if not _tip_ready:
				tr.flash()
			var np := tr.mark_part()
			if np != part:
				part = np
				part_schools.append("")
				_lead = ""
				_lead_n = 0
	else:
		_paused = false
	if t < _next_read or s.size() <= _read_size:
		# There may be only one live read between a fast glyph and release.
		# A still pen can keep that colour without another recognition. Do not
		# copy the preceding glyph or override a colour already established.
		if _lead_n == 1 and s.size() == _read_size and part_schools[part].is_empty() \
				and t - last_t >= Tuning.f("casting.live_read_s") * 0.5 \
				and last_reading.get("school","") == _lead and not _lead.is_empty():
			tr.set_part_color(part,school_color(_lead))
			part_schools[part] = _lead
		return
	# the part drawn so far (the trace's own samples, screen px): long enough to read, and is it still a straight flick?
	var from: int = tr.part_starts[mini(part, tr.part_starts.size() - 1)]
	var length := 0.0
	for k in range(from + 1, tr.pts.size()):
		length += tr.pts[k].distance_to(tr.pts[k - 1])
	if length < Tuning.f("casting.live_min_len_frac") * s.screen_height():
		return
	_next_read = t + Tuning.f("casting.live_read_s")
	_read_size = s.size()
	var chord := tr.pts[tr.pts.size() - 1].distance_to(tr.pts[from])
	var straight := chord >= Tuning.f("casting.live_tail_straightness") * length
	if straight:
		# a flick (or the first stroke of a Z, a square's side): not a glyph yet; after a comma it is its glyph's ending
		if part > 0 and part_schools[part] == "" and part_schools[part - 1] != "":
			tr.set_part_color(part, tr.part_color(part - 1))
			_preview(s)
		return
	var t0 := Time.get_ticks_usec()
	var r := recognizer.live(s, read_opts())   # the symbols he may draw: the trace never takes a school he cannot cast
	var us := Time.get_ticks_usec() - t0
	live_reads += 1
	live_us_total += us
	live_us_max = maxi(live_us_max, us)
	if not String(r.get("school","")).is_empty() and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_beacons"):
		# This is the live colour report only. Final gesture acceptance
		# still uses the ordinary release recognizer and its own score.
		r = r.duplicate(true)
		r["confidence"] = 1.0
	last_reading = r
	live_read.emit(part, r)
	var sch := String(r.get("school", ""))
	if sch != "" and float(r.get("confidence", 0.0)) >= Tuning.f("casting.color_confidence"):
		if sch == _lead:
			_lead_n += 1
		else:
			_lead = sch
			_lead_n = 1
	else:
		_lead_n = 0
	var sure := _lead_n >= 1 and float(r.get("confidence", 0.0)) >= Tuning.f("casting.live_sure_confidence")
	if (_lead_n >= Tuning.i("casting.live_stable_reads") or sure) and part_schools[part] != _lead:
		part_schools[part] = _lead
		tr.set_part_color(part, school_color(_lead))
	if part_schools[0] != "":
		_preview(s)


## A quick glyph can end after just one live read, or skip its last
## reading if the comma arrived during a slow frame. The hold check
## already reads the wire once. Use that answer for the visible ink
## without polling the recognizer again or painting a future part.
func _settled_ink(r: RecognitionResult) -> void:
	if r.echo or r.quality != RecognitionResult.Quality.CLEAN:
		return
	var tr := input.trace
	if not is_instance_valid(tr):
		return
	var n := mini(r.glyphs.size(),mini(part_schools.size(),tr.part_count()))
	for i in n:
		if tr.part_starts[i] >= tr.pts.size():
			continue
		var glyph: RecognitionResult.Glyph = r.glyphs[i]
		if glyph == null or glyph.confidence < Tuning.f("casting.color_confidence"):
			continue
		var id := Grammar.school_of(glyph)
		if id != "" and part_schools[i] != id:
			part_schools[i] = id
			tr.set_part_color(i,school_color(id))


## Read a stationary flick once. A drifting mouse can change which 64 samples
## survive on the wire even when the end of the movement seems unchanged.
## Confirm that reading at the threshold before announcing a Ray.
func _hold() -> void:
	var s := input.stroke
	var t := input.stroke_time()
	var size := s.size()
	if size < 4 or not form_allowed("beam"):
		_flick = -1
		input.set_hold(-1.0)
		return
	var look_s := Tuning.f("casting.hold_look_s")
	var near := maxf(Tuning.f("casting.hold_slip_frac"), Recognizer.SETTLE_FRAC) * s.screen_height()
	var k := size - 1
	while k > 0 and s.times[k] > t - look_s and s.points[k].distance_to(s.points[size - 1]) <= near:
		k -= 1
	if s.times[k] > t - look_s:
		_flick = -1
		input.set_hold(-1.0)
		return
	# No synthetic release on the live pen. Read exactly what a client would send.
	var wire := s.to_net()
	var ms := roundi(t * 1000.0)
	wire.rel = ms
	var need := Tuning.f("casting.beam_hold_s")
	var changed: bool = wire.q != _flick_wire
	if _flick >= 0 and not changed and ms >= _flick_ms:
		# No new reports. The last idle gap is the only number that advanced.
		# Keep the reader's own floating point comparison right on the boundary.
		var elapsed := _flick_held + float(ms - _flick_ms) / 1000.0
		if absf(elapsed - need) > 0.001:
			input.set_hold(elapsed / need if _flick == 1 else -1.0)
			return
	var sample := Stroke.from_net(wire, Recognizer.READ_H)
	var f := StrokeFeatures.new(sample)
	if f.empty or f.last_k < 0:
		_flick = -1
		input.set_hold(-1.0)
		return
	var moved := _flick < 0 or absf(f.t[f.last_k] - _flick_t) > look_s
	var slip := false
	if not f.stops.is_empty():
		var last: Dictionary = f.stops[-1]
		slip = float(last.dur) >= Tuning.f("casting.comma_pause_s") and f.p[int(last.k1)].distance_to(f.p[f.last_k]) < Recognizer.SETTLE_FRAC * f.h
	if f.final_hold < look_s and not slip:
		_flick = -1
		input.set_hold(-1.0)
		return
	var held_s := f.final_hold + (_flick_extra if slip and not moved else 0.0)
	# A compressed sample can change even on the very last mouse report.
	# Compare the moving path, ignoring extra stationary samples at the tip.
	var motion := f.p.slice(0, f.last_k + 1)
	var verify := changed and (held_s >= need or slip) and (motion != _flick_motion or f.stops != _flick_stops)
	if moved or verify or absf(held_s - need) <= 0.001:
		_flick_t = f.t[f.last_k]
		_flick_wire = wire.q
		_flick_ms = ms
		var r := recognizer.recognize(sample, read_opts())
		_settled_ink(r)
		_flick = 1 if r.ending in ["bolt", "beam"] and not r.echo else 0
		held_s = r.beam_hold_s if _flick == 1 else f.final_hold
		_flick_held = held_s
		_flick_extra = maxf(0.0, held_s - f.final_hold)
		_flick_motion = motion
		_flick_stops = f.stops
	input.set_hold(held_s / need if _flick == 1 else -1.0)


## What releasing `s` now would cost (the HUD's quill preview): read and composed, nothing paid. Once the trace has taken
## a school's colour (the quill shows the cost from then on: docs/style/hud_hub.md A4).
func _preview(s: Stroke) -> void:
	var reading := recognizer.recognize(s, read_opts())
	var est := _estimate_reading(s,reading)
	if input.human:
		_tip_since = -1.0
		_tip_ready = false
		if est!=null and not est.backfire and reading.ending in ["bolt","beam"] and form_allowed("beam") and form_allowed("bolt"):
			_tip_anchor = s.points[-1]
			_tip_since = maxf(0.0,reading.duration_s-reading.beam_hold_s)
			_tip_ready = reading.ending=="beam"
	if est == null:
		preview = {}
		return
	preview = {"school": est.subject, "cost": est.mana_cost, "debt": maxf(0.0, est.mana_cost - pool.mana), "perfect": est.perfect}
	if Grammar.extras(est).get("hound_price", false) or Grammar.extras(est).get("gift_price", false) or Grammar.extras(est).get("rebate_price", false) or Grammar.extras(est).get("spring_price", false) or Grammar.extras(est).get("sigil_price", false) or Grammar.extras(est).get("frenzy_price", false) or Grammar.extras(est).get("briar_price", false) or Grammar.extras(est).get("return_price", false) or Grammar.extras(est).get("vein_spark_price", false) or Grammar.extras(est).get("thorn_price", false) or Grammar.extras(est).get("drum_price", false) or Grammar.extras(est).get("rush_price", false) or Grammar.extras(est).get("well_price", false) or Grammar.extras(est).get("pool_price", false) or Grammar.extras(est).get("ruby_price", false) or Grammar.extras(est).get("blood_mantle", false):
		preview.debt = est.blood_debt
	if (est.has_meta(&"ord_fate") or est.has_meta(&"ord_tide") or est.has_meta(&"ord_gust") or est.has_meta(&"ord_mirror_roll") or est.has_meta(&"ord_mouth_roll") or est.has_meta(&"ord_force_roll") or est.has_meta(&"ord_vein_roll") or est.has_meta(&"ord_bloom_roll") or est.has_meta(&"ord_drop_roll") or est.has_meta(&"ord_brass_roll") or est.has_meta(&"ord_prop_draw_roll") or est.has_meta(&"ord_wheel_roll") or est.has_meta(&"ord_volta_roll") or est.has_meta(&"ord_scrap_roll") or est.has_meta(&"ord_spectrum_roll") or est.has_meta(&"ord_soil_roll") or est.has_meta(&"ord_mind_roll") or est.has_meta(&"ord_tone_roll")) and is_instance_valid(input):
		_fate_trace(input.trace,est)


static func _fate_trace(tr: WandTrace,picked: SpellSpec) -> void:
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_tone_roll"):
		var tone_trace: Variant = load("res://scripts/duel/pairs/tone_lots.gd")
		tone_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_mind_roll"):
		var mind_trace: Variant = load("res://scripts/duel/pairs/mind_lots.gd")
		mind_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_soil_roll"):
		var soil_trace: Variant = load("res://scripts/duel/pairs/soil_lots.gd")
		soil_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_spectrum_roll"):
		var spectrum_trace: Variant = load("res://scripts/duel/pairs/spectrum_lots.gd")
		spectrum_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_scrap_roll"):
		var scrap_trace: Variant = load("res://scripts/duel/pairs/iron_lottery.gd")
		scrap_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_volta_roll"):
		var volta_trace: Variant = load("res://scripts/duel/pairs/volta_lots.gd")
		volta_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_wheel_roll"):
		var wheel_trace: Variant = load("res://scripts/duel/pairs/wheel_lots.gd")
		wheel_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_prop_draw_roll"):
		var prop_draw_trace: Variant = load("res://scripts/duel/pairs/prop_draw_lots.gd")
		prop_draw_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_brass_roll"):
		var brass_trace: Variant = load("res://scripts/duel/pairs/brass_lots.gd")
		brass_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_drop_roll"):
		var drop_trace: Variant = load("res://scripts/duel/pairs/drop_lots.gd")
		drop_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_bloom_roll"):
		var bloom_trace: Variant = load("res://scripts/duel/pairs/bloom_lots.gd")
		bloom_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_vein_roll"):
		var vein_trace: Variant = load("res://scripts/duel/pairs/vein_lots.gd")
		vein_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_force_roll"):
		var force_trace: Variant = load("res://scripts/duel/pairs/force_lots.gd")
		force_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_mouth_roll"):
		var mouth_trace: Variant = load("res://scripts/duel/pairs/mouth_lots.gd")
		mouth_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_mirror_roll"):
		var mirror_trace: Variant = load("res://scripts/duel/pairs/mirror_lots.gd")
		mirror_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_gust"):
		var air_trace: Variant = load("res://scripts/duel/pairs/gust_lots.gd")
		air_trace.colour(tr,picked)
		return
	if is_instance_valid(tr) and picked!=null and picked.has_meta(&"ord_tide"):
		var wet_trace: Variant = load("res://scripts/duel/pairs/tide_lots.gd")
		wet_trace.colour(tr,picked)
		return
	if not is_instance_valid(tr) or picked==null or not picked.has_meta(&"ord_fate"):
		return
	var fixed: Dictionary = picked.get_meta(&"ord_fate")
	var tint := school_color(fixed.tickets[0].hint)
	if tr.part_count()==1:
		tr.set_part_gradient(0,school_color("time"),tint)
	else:
		for i in range(1,tr.part_count()):
			tr.set_part_color(i,tint)


## A mouse may report nothing while held. Re-read once after settling
## (also after a comma) and once at the transition, never every frame.
## Use the same quantized stroke and release time as the final reading.
func _tip_tick(s: Stroke, now: float, last_t: float) -> void:
	if not input.human or input.cam==null or input.cam.overlay==null:
		return
	var reticle := input.cam.overlay
	var limit := Tuning.f("casting.beam_hold_s")
	var pending := _tip_sample!=s.size()
	if pending and _tip_since>=0.0 and _tip_anchor.distance_to(s.points[-1])>s.screen_height()*Tuning.f("casting.twitch_max_frac")*2.5:
		_tip_since = -1.0
		_tip_ready = false
	var crossed := not _tip_ready and _tip_since>=0.0 and now-_tip_since>=limit
	if s.size()>=6 and ((pending and now-last_t>=Tuning.f("casting.live_read_s")) or crossed):
		var snapshot := Stroke.from_net(s.to_net(),s.screen_height())
		snapshot.released_at = maxf(now,snapshot.times[-1])
		_preview(snapshot)
		_tip_sample = s.size()
	reticle.pause_fraction = -1.0
	if _tip_since<0.0:
		# Mirror the lesson's ring at the actual pen. This is a comma
		# between glyphs, not a request to let go and aim.
		if part_schools[0]!="" and now-last_t>=Tuning.f("casting.live_read_s"):
			reticle.pause_fraction = clampf((now-last_t)/Tuning.f("casting.comma_pause_s"),0.0,1.0)
		reticle.tip_fraction = -1.0
		return
	reticle.tip_fraction = 1.0 if _tip_ready else clampf((now-_tip_since)/limit,0.0,0.999)


## A school's colour (data/schools.json; colour-blind safe: tools/palette_check.py).
static func school_color(id: String) -> Color:
	var c := String(Grammar.school(id).get("color", ""))
	return Color.html(c) if c != "" else Color.WHITE


## A dropped stroke: the doc's cancel (the middle button, or Esc) pays (1 - casting.cancel_mana_refund) of what the stroke
## drawn so far would have cost and casting.cancel_focus_cost focus; a wand lost from the hand, or a rune's control that takes
## his drawing ("held"), costs nothing.
func _on_cancelled(s: Stroke, _lock: Vector3) -> void:
	pool.drawing = false
	_undim()
	var reason := input.cancel_reason if input != null else "button"
	var info := {"reason": reason, "mana_lost": 0.0, "focus_cost": 0.0, "estimate": null, "time": clock}
	if not FREE_CANCEL.has(reason):   # (a lost wand, a rune's hold, a dash, the round's end drop it: nothing was chosen, no price)
		var est := estimate(s)
		var f0 := pool.focus
		info["mana_lost"] = pool.cancel(est)
		info["focus_cost"] = f0 - pool.focus
		info["estimate"] = est
	last_cancel = info
	cancelled.emit(s, info)


## What `s` would cast if it were released now (read and composed, nothing paid or remembered); null for nothing.
## A stroke that has not left the press (what the release would read as an Echo tap) is nothing yet: the cancel is a
## feint of a spell being DRAWN ("הקסם מתבטל ו-30% מהמאנה חוזרים"), so a press the player thinks better of costs no
## mana (it still costs the cancel's focus).
func estimate(s: Stroke) -> SpellSpec:
	if s == null or s.size() < 2:
		return null
	return _estimate_reading(s,recognizer.recognize(s, read_opts()))


func _estimate_reading(s: Stroke,r: RecognitionResult) -> SpellSpec:
	if r.echo:
		return null
	_fill_ctx(s, r)
	pool.sync(ctx)
	var estimate_ := Grammar.compose(r, ctx)
	_price_bone_lottery(estimate_,Vector3.INF,s)
	return estimate_


func _price_bone_lottery(spell: SpellSpec,point: Vector3,drawn: Stroke=null) -> void:
	if spell==null or spell.subject+"+"+spell.payload not in ["necromancy+chaos","chaos+necromancy","beasts+chaos","chaos+beasts","time+chaos","ice+chaos","chaos+ice","water+chaos","chaos+water","telekinesis+chaos","chaos+telekinesis","air+chaos","chaos+air"]:
		if spell==null or spell.subject+"+"+spell.payload not in ["fire+chaos","chaos+fire","earth+chaos","chaos+earth","blades+chaos","chaos+blades","chaos+illusion","illusion+chaos","chaos+space","space+chaos","arcane+chaos","chaos+arcane","blood+chaos","chaos+blood","life+chaos","chaos+life","gravity+chaos","chaos+gravity","alchemy+chaos","chaos+alchemy","animation+chaos","chaos+animation","levitation+chaos","chaos+levitation","lightning+chaos","chaos+lightning","metal+chaos","chaos+metal","light+chaos","chaos+light","nature+chaos","chaos+nature","psychic+chaos","chaos+psychic","sound+chaos","chaos+sound"]:
			return
	if spell.backfire or spell.quality!=RecognitionResult.Quality.CLEAN or not is_instance_valid(wizard) or not is_instance_valid(wizard.f):
		return
	var yard: Node = wizard.f
	while yard!=null and not yard is Courtyard:
		yard = yard.get_parent()
	if yard==null:
		return
	var manager := yard.get_node_or_null("UniquePairs")
	if not is_instance_valid(manager) or not manager.live() or not manager.room.can_cast(wizard.f):
		return
	if spell.polarity!=RecognitionResult.Polarity.NORMAL and not manager.room.any_way():
		return
	if spell.subject=="air" or spell.payload=="air":
		var gust_roll: Variant = load("res://scripts/duel/pairs/gust_lots.gd")
		gust_roll.quote(manager,spell,wizard.f,point,drawn,pool.mana)
		return
	if spell.subject=="water" or spell.payload=="water":
		var tide_roll: Variant = load("res://scripts/duel/pairs/tide_lots.gd")
		tide_roll.quote(manager,spell,drawn,pool.mana)
		return
	if spell.subject=="telekinesis" or spell.payload=="telekinesis":
		var hand_roll: Variant = load("res://scripts/duel/pairs/grip_lots.gd")
		hand_roll.quote(manager,spell,drawn,pool.mana)
		return
	if spell.subject=="ice" or spell.payload=="ice":
		var cold_roll: Variant = load("res://scripts/duel/pairs/frost_lots.gd")
		cold_roll.quote(manager,spell,drawn,pool.mana)
		return
	if spell.subject=="time":
		var fixed_roll: Variant = load("res://scripts/duel/pairs/fate_lots.gd")
		fixed_roll.quote(manager,spell,drawn,pool.mana)
		return
	if spell.subject=="gravity" or spell.payload=="gravity":
		var drop_roll: Variant = load("res://scripts/duel/pairs/drop_lots.gd")
		drop_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="alchemy" or spell.payload=="alchemy":
		var brass_roll: Variant = load("res://scripts/duel/pairs/brass_lots.gd")
		brass_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="animation" or spell.payload=="animation":
		var prop_draw_roll: Variant = load("res://scripts/duel/pairs/prop_draw_lots.gd")
		prop_draw_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="levitation" or spell.payload=="levitation":
		var wheel_roll: Variant = load("res://scripts/duel/pairs/wheel_lots.gd")
		wheel_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="lightning" or spell.payload=="lightning":
		var volta_roll: Variant = load("res://scripts/duel/pairs/volta_lots.gd")
		volta_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="metal" or spell.payload=="metal":
		var scrap_roll: Variant = load("res://scripts/duel/pairs/iron_lottery.gd")
		scrap_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="light" or spell.payload=="light":
		var spectrum_roll: Variant = load("res://scripts/duel/pairs/spectrum_lots.gd")
		spectrum_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="nature" or spell.payload=="nature":
		var soil_roll: Variant = load("res://scripts/duel/pairs/soil_lots.gd")
		soil_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="psychic" or spell.payload=="psychic":
		var mind_roll: Variant = load("res://scripts/duel/pairs/mind_lots.gd")
		mind_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="sound" or spell.payload=="sound":
		var tone_roll: Variant = load("res://scripts/duel/pairs/tone_lots.gd")
		tone_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="life" or spell.payload=="life":
		var bloom_roll: Variant = load("res://scripts/duel/pairs/bloom_lots.gd")
		bloom_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="blood" or spell.payload=="blood":
		var vein_roll: Variant = load("res://scripts/duel/pairs/vein_lots.gd")
		vein_roll.quote(manager,spell,wizard.f,point if point.is_finite() else crosshair_point(),drawn,pool.mana)
		return
	if spell.subject=="arcane" or spell.payload=="arcane":
		var force_roll: Variant = load("res://scripts/duel/pairs/force_lots.gd")
		force_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	if spell.subject=="space" or spell.payload=="space":
		var mouth_roll: Variant = load("res://scripts/duel/pairs/mouth_lots.gd")
		mouth_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	if spell.subject=="illusion" or spell.payload=="illusion":
		var mirror_roll: Variant = load("res://scripts/duel/pairs/mirror_lots.gd")
		mirror_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	if spell.subject=="blades" or spell.payload=="blades":
		var blade_roll: Variant = load("res://scripts/duel/pairs/blades_lots.gd")
		blade_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	if spell.subject=="earth" or spell.payload=="earth":
		var earth_roll: Variant = load("res://scripts/duel/pairs/earth_lots.gd")
		earth_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	if spell.subject=="fire" or spell.payload=="fire":
		var fire_roll: Variant = load("res://scripts/duel/pairs/fire_lots.gd")
		fire_roll.quote(manager,spell,wizard.f,drawn,pool.mana)
		return
	var price: Variant = load("res://scripts/duel/pairs/grave_lots.gd")
	if spell.subject=="beasts" or spell.payload=="beasts":
		price = load("res://scripts/duel/pairs/menagerie_lots.gd")
	price.quote(manager,spell,wizard.f,point if point.is_finite() else aim_at().point,pool.mana)


func _fill_ctx(s: Stroke, r: RecognitionResult) -> void:
	ctx.now = clock
	ctx.hand = s.hand
	ctx.dominant_hand = s.dominant_hand
	ctx.stance = CastBody.stance(wizard, velocity_avg)
	ctx.caster_velocity = velocity_avg if ctx.stance == CastContext.RUNNING else Vector3.ZERO
	if will_charge(r):
		ctx.caster_velocity = Vector3.ZERO   # (a charged Bolt carries his running momentum at the FIRE: retake_motion)
	ctx.burning = CastBody.burning(wizard)
	ctx.bleeding = pool.bleeding
	ctx.head_hit = head_hit()
	ctx.active_walls = walls_standing().size()


## The form `r` would cast (an Echo: the spell it repeats; "" for nothing).
func form_of(r: RecognitionResult) -> String:
	if r == null:
		return ""
	if r.echo:
		return ctx.last_result.ending if ctx.last_result != null else ""
	return r.ending


## Whether `r`'s release charges at the tip (draw-then-aim, a fired form, not an Echo, not a backfire).
func will_charge(r: RecognitionResult) -> bool:
	return draw_then_aim and r != null and not r.echo and r.quality != RecognitionResult.Quality.BACKFIRE and is_fired_form(form_of(r))


## Whether `form` has power here (forms_allowed empty: every form).
func form_allowed(form: String, r: RecognitionResult = null) -> bool:
	if form in unavailable_forms:
		return false
	if open_magic.is_valid():
		var open_: Variant = open_magic.call(form, r)
		if open_ is bool:
			return open_
	# Only a local practice court can register power for a new ending.
	if form in Grammar.DESIGNED_FORMS and has_meta(&"mark_gate"):
		var gate: Callable = get_meta(StringName(form + "_gate"), Callable())
		return gate.is_valid() and gate.call(r)
	if forms_allowed.is_empty() or forms_allowed.has(form):
		return true
	# Only the ordered hound in an explicitly selected local book.
	# Neither a single-school Raise nor a pit inherits this power.
	if hearth_raise and form=="raise" and r!=null and r.ending==form and not r.echo and r.glyphs.size()==2:
		return Grammar.school_of(r.subject())=="fire" and Grammar.school_of(r.payload())=="beasts" \
			and r.subject().polarity==RecognitionResult.Polarity.NORMAL and r.payload().polarity==RecognitionResult.Polarity.NORMAL \
			and Grammar.judge_quality(r,ctx)==RecognitionResult.Quality.CLEAN
	# Parties admit one extra drawing. Keep pits, mixtures, Echoes and
	# the other schools' Raise forms outside this exception.
	return earth_spring and form == "raise" and r != null and r.ending == form \
		and not r.echo and r.glyphs.size() == 1 and Grammar.school_of(r.subject()) == "earth" \
		and r.subject().polarity == RecognitionResult.Polarity.NORMAL \
		and Grammar.judge_quality(r, ctx) == RecognitionResult.Quality.CLEAN


## Check the finished spell as well as the drawing. A mixture can substitute
## the runner-up for the second glyph, and an Echo has no glyphs of its own.
func _banned_school(spec: SpellSpec, source: RecognitionResult) -> String:
	if schools_banned.is_empty():
		return ""
	for id: String in [spec.subject, spec.payload, Grammar.extras(spec).get("payload2", ""), Grammar.school_of(source.payload())]:
		if id in schools_banned:
			return id
	return ""


func _undim() -> void:
	var named := SpellLabel.over(wizard)
	if named != null:
		named.dimmed = false


## The release: the stroke is one cast.
func _on_released(s: Stroke, lock: Vector3) -> void:
	pool.drawing = false
	_undim()
	# A short same-hand tap can tie the second end while the line is slack.
	# Resolve it before recognition, payment and recording of an Echo.
	if has_meta(&"tether_tap"):
		var tie: Callable = get_meta(&"tether_tap")
		if tie.is_valid() and tie.call(s, lock):
			return
	var t0 := Time.get_ticks_usec()
	var r := recognizer.recognize(s, read_opts())
	read_as = r.ending
	var us := Time.get_ticks_usec() - t0
	var tip := wizard.tip()
	var aim := lock - tip
	aim = aim.normalized() if aim.length() > 0.01 else Vector3(sin(wizard.face_yaw), 0.0, cos(wizard.face_yaw))
	# A form with no power here (the duel's duel.forms) reads as a crumble: its crumble price, no spell (a backfire stays one).
	_fill_ctx(s, r)
	var unsupported := form_of(r) in unavailable_forms
	var refuse := not unsupported and not form_allowed(form_of(r), r) and form_of(r) != ""
	if refuse and not r.echo:
		r.quality = maxi(r.quality, RecognitionResult.Quality.CRUMBLE)
		r.perfect = false
	ctx.aim_dir = aim
	var repeated := ctx.last_result
	if refuse and r.echo and repeated != null and open_magic.is_valid() and is_same(open_magic.call(form_of(r), r), false):
		# An academy glyph with no power here costs nothing to repeat: it would only cost his mana again.
		if input.last_trace != null and is_instance_valid(input.last_trace):
			input.last_trace.ash(Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff), Tuning.f("trace.cancel_energy"))
		fizzled.emit(s, lock, "no_echo")
		return
	var mana0 := pool.mana
	var focus0 := pool.focus
	# Split Grammar.cast at the payment step. A draft refusal neither spends
	# mana nor replaces the last spell an Echo could repeat.
	pool.sync(ctx)
	var spec := Grammar.compose(r, ctx)
	if spec == null:
		if input.last_trace != null and is_instance_valid(input.last_trace):
			input.last_trace.ash(Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff), Tuning.f("trace.cancel_energy"))
		fizzled.emit(s, lock, "no_echo" if r.echo else "unreadable")
		return
	if not r.echo:
		_price_bone_lottery(spec,lock,s)
	elif spec.subject+"+"+spec.payload in ["air+chaos","chaos+air"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_gust"):
		spec.set_meta(&"ord_gust",_last_stroke.get_meta(&"ord_gust"))
	elif spec.subject+"+"+spec.payload in ["water+chaos","chaos+water"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_tide"):
		spec.set_meta(&"ord_tide",_last_stroke.get_meta(&"ord_tide"))
	elif spec.subject+"+"+spec.payload in ["telekinesis+chaos","chaos+telekinesis"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_grip_lots"):
		spec.set_meta(&"ord_grip_lots",_last_stroke.get_meta(&"ord_grip_lots"))
	elif spec.subject+"+"+spec.payload in ["ice+chaos","chaos+ice"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_frozen_lots"):
		spec.set_meta(&"ord_frozen_lots",_last_stroke.get_meta(&"ord_frozen_lots"))
	elif spec.subject=="time" and spec.payload=="chaos" and _last_stroke!=null and _last_stroke.has_meta(&"ord_fate"):
		spec.set_meta(&"ord_fate",_last_stroke.get_meta(&"ord_fate"))
	elif spec.subject+"+"+spec.payload in ["fire+chaos","chaos+fire"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_fire_roll"):
		spec.set_meta(&"ord_fire_roll",_last_stroke.get_meta(&"ord_fire_roll"))
	elif spec.subject+"+"+spec.payload in ["earth+chaos","chaos+earth"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_earth_roll"):
		spec.set_meta(&"ord_earth_roll",_last_stroke.get_meta(&"ord_earth_roll"))
	elif spec.subject+"+"+spec.payload in ["blades+chaos","chaos+blades"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_blades_roll"):
		spec.set_meta(&"ord_blades_roll",_last_stroke.get_meta(&"ord_blades_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+illusion","illusion+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_mirror_roll"):
		spec.set_meta(&"ord_mirror_roll",_last_stroke.get_meta(&"ord_mirror_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+space","space+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_mouth_roll"):
		spec.set_meta(&"ord_mouth_roll",_last_stroke.get_meta(&"ord_mouth_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+arcane","arcane+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_force_roll"):
		spec.set_meta(&"ord_force_roll",_last_stroke.get_meta(&"ord_force_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+blood","blood+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_vein_roll"):
		spec.set_meta(&"ord_vein_roll",_last_stroke.get_meta(&"ord_vein_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+life","life+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_bloom_roll"):
		spec.set_meta(&"ord_bloom_roll",_last_stroke.get_meta(&"ord_bloom_roll"))
	elif spec.subject+"+"+spec.payload in ["chaos+gravity","gravity+chaos"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_drop_roll"):
		spec.set_meta(&"ord_drop_roll",_last_stroke.get_meta(&"ord_drop_roll"))
	elif spec.subject+"+"+spec.payload in ["alchemy+chaos","chaos+alchemy"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_brass_roll"):
		spec.set_meta(&"ord_brass_roll",_last_stroke.get_meta(&"ord_brass_roll"))
	elif spec.subject+"+"+spec.payload in ["animation+chaos","chaos+animation"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_prop_draw_roll"):
		spec.set_meta(&"ord_prop_draw_roll",_last_stroke.get_meta(&"ord_prop_draw_roll"))
	elif spec.subject+"+"+spec.payload in ["levitation+chaos","chaos+levitation"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_wheel_roll"):
		spec.set_meta(&"ord_wheel_roll",_last_stroke.get_meta(&"ord_wheel_roll"))
	elif spec.subject+"+"+spec.payload in ["lightning+chaos","chaos+lightning"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_volta_roll"):
		spec.set_meta(&"ord_volta_roll",_last_stroke.get_meta(&"ord_volta_roll"))
	elif spec.subject+"+"+spec.payload in ["metal+chaos","chaos+metal"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_scrap_roll"):
		spec.set_meta(&"ord_scrap_roll",_last_stroke.get_meta(&"ord_scrap_roll"))
	elif spec.subject+"+"+spec.payload in ["light+chaos","chaos+light"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_spectrum_roll"):
		spec.set_meta(&"ord_spectrum_roll",_last_stroke.get_meta(&"ord_spectrum_roll"))
	elif spec.subject+"+"+spec.payload in ["nature+chaos","chaos+nature"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_soil_roll"):
		spec.set_meta(&"ord_soil_roll",_last_stroke.get_meta(&"ord_soil_roll"))
	elif spec.subject+"+"+spec.payload in ["psychic+chaos","chaos+psychic"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_mind_roll"):
		spec.set_meta(&"ord_mind_roll",_last_stroke.get_meta(&"ord_mind_roll"))
	elif spec.subject+"+"+spec.payload in ["sound+chaos","chaos+sound"] and _last_stroke!=null and _last_stroke.has_meta(&"ord_tone_roll"):
		spec.set_meta(&"ord_tone_roll",_last_stroke.get_meta(&"ord_tone_roll"))
	var banned := _banned_school(spec, repeated if r.echo else r)
	unsupported = unsupported and not spec.backfire
	if banned.is_empty() and not unsupported:
		pool.spend(spec)
		ctx.record(spec, r)
	refuse = refuse and not spec.backfire
	var ev := CastEvent.new()
	ev.caster = wizard
	ev.slot = wizard.slot
	ev.spec = spec
	ev.result = r
	ev.results = [r]
	if r.echo and repeated != null:
		ev.results.append(repeated)
	ev.stroke = s
	ev.lock_point = lock
	ev.press_point = lock
	ev.lock_normal = input.lock_normal
	ev.tip = tip
	ev.aim_dir = aim
	ev.hand = s.hand
	ev.time = clock
	ev.recognize_us = us
	ev.name_local = SpellNames.of(spec, language)
	ev.mana_before = mana0
	ev.mana_after = pool.mana
	ev.focus_before = focus0
	ev.focus_after = pool.focus
	ev.stance = ctx.stance
	ev.velocity = ctx.caster_velocity
	if unsupported or not banned.is_empty():
		if unsupported:
			ev.set_meta(&"unavailable_form", form_of(r))
		else:
			ev.set_meta("banned_school", banned)
		ev.out_time = clock
		_final_colors(r, spec)
		refused.emit(ev)
		return
	ev.blood_debt = spec.blood_debt
	if spec.blood_debt > 0.0:
		# Keep the gross quote on the event for paid-cast validation.
		# Only a real Blood release can spend a previously collected drop.
		var due := spec.blood_debt
		if not refuse and not spec.backfire and spec.subject == "blood" and not spec.has_meta(&"ord_vein_roll") and has_meta(&"paired_ledger"):
			var ledger := get_meta(&"paired_ledger") as Node
			if is_instance_valid(ledger):
				var tender := clampf(float(ledger.pay(self, ev, due)), 0.0, due)
				if tender > 0.0:
					ev.set_meta(&"paid_from_bowl", tender)
					pool.blood_debt_total = maxf(0.0, pool.blood_debt_total - tender)
					due -= tender
		if due > 0.0:
			ev.wound_bleed = _debt_wound(ev, due)
	if bool(Grammar.extras(spec).get("wand_damage", false)):
		ev.wand_voxels_lost = _chip_wand()
	_final_colors(r, spec)
	last_event = ev
	events.append(ev)
	if refuse:
		ev.out_time = clock
		if show_placeholder and wizard.get_parent() != null:
			CastFlash.spawn(wizard.get_parent(), ev.tip, spec.color, spec.size_class, ev.aim_dir, flash_look(spec))
		refused.emit(ev)
		return
	if r.echo and repeated != null:
		# an Echo shows its glyph above the wand for casting.echo_preview_s before it goes out ("גם Echo מראה את הסמל שלו
		# לפני שהוא יוצא", "מהירות בלי לאבד את הקסם"): the foe always reads what is coming. Paid and committed now.
		ev.out_time = clock + Tuning.f("casting.echo_preview_s")
		var repeated_trace := _echo_preview(lock)
		_fate_trace(repeated_trace,spec)
		_pending.append({"ev":ev,"trace":repeated_trace})
		return
	_last_stroke = s
	_last_trace_result = r
	if will_charge(r) and not spec.backfire:
		_charge(ev)
		return
	ev.out_time = clock
	ev.fired_at = clock
	_go_out(ev)


## A reversed wand still belongs to one arm. The other hand is free,
## and changing facing changes the direction of the backward shot.
func _twist_direction() -> Vector3:
	if not is_instance_valid(wizard) or not is_instance_valid(wizard.f) or not wizard.f.has_meta(&"cold_twist"):
		return Vector3.ZERO
	var lock: Dictionary = wizard.f.get_meta(&"cold_twist")
	if not lock.settled or wizard.wand_side() != lock.side or wizard.f.state != "stand":
		return Vector3.ZERO
	return Vector3(-sin(wizard.face_yaw), -float(lock.lower), -cos(wizard.face_yaw)).normalized()


## The spell leaves the wand: the placeholder (flash and name) and `cast`.
## The weakening belongs to the held rod at release. Preview, cost and
## a second visit to the same paid event never charge the price twice.
func _ivory_power(ev: CastEvent) -> void:
	if ev.has_meta(&"ivory_power") or ev.spec.backfire or ev.spec.subject=="necromancy" or not is_instance_valid(wizard):
		return
	var rod := wizard.held_wand()
	if not is_instance_valid(rod) or not rod.has_meta(&"calcified_rod"):
		return
	var chalk: Dictionary = rod.get_meta(&"calcified_rod")
	ev.set_meta(&"ivory_power",ev.spec.power)
	ev.spec.power *= clampf(float(chalk.power),0.0,1.0)


func _go_out(ev: CastEvent) -> void:
	var spec := ev.spec
	_ivory_power(ev)
	if spec.form in ["bolt", "beam", "burst"] and not spec.backfire:
		var turned := _twist_direction()
		if not turned.is_zero_approx():
			ev.aim_dir = turned
			ev.lock_point = ev.tip + turned * maxf(1.0, ev.tip.distance_to(ev.lock_point))
			ev.lock_normal = -turned
			if spec.form == "beam" and not _beam.is_empty():
				_beam.dir = turned
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"scale_vertigo"):
		var lens: Node = wizard.f.get_meta(&"scale_vertigo")
		if is_instance_valid(lens):
			lens.adjust_placement(ev)
	if not spec.backfire and spec.form in ["bolt","burst","beam"] and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_sleeve"):
		var link: Variant = wizard.f.get_meta(&"ord_sleeve")
		if is_instance_valid(link):
			var start: Vector3 = link.launch_point(wizard.f,ev.tip)
			if not start.is_equal_approx(ev.tip):
				ev.lock_point += start-ev.tip
				ev.tip = start
				ev.set_meta(&"ord_sleeve_fire",link.get_instance_id())
	if not spec.backfire and spec.form in ["bolt","beam","burst"] and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_lit_half"):
		var lamp_side: Variant = wizard.f.get_meta(&"ord_lit_half")
		if is_instance_valid(lamp_side):
			lamp_side.launch_half(wizard.f,wizard.wand_side(),ev)
			if spec.form == "beam" and not _beam.is_empty():
				_beam.dir = ev.aim_dir
	if not spec.backfire and spec.form in ["bolt","beam","burst"] and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_jelly_thread"):
		var jelly: Node = wizard.f.get_meta(&"ord_jelly_thread").get_ref()
		if is_instance_valid(jelly):
			ev.aim_dir = jelly.tilt(wizard.f,ev.aim_dir,wizard.wand_side())
			ev.lock_point = ev.tip+ev.aim_dir*ev.tip.distance_to(ev.lock_point)
	if spec.form in ["bolt","beam","burst"] and not spec.backfire and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_tic"):
		var pulse: Node = wizard.f.get_meta(&"ord_tic")
		if is_instance_valid(pulse) and pulse.twitch(ev) and spec.form=="beam" and not _beam.is_empty():
			_beam.dir = ev.aim_dir
	if spec.form == "wall":
		_raised_wall(ev)
	if show_placeholder and wizard.get_parent() != null:
		if not own_release.is_valid() or not own_release.call(ev):
			CastFlash.spawn(wizard.get_parent(), ev.tip, spec.color, spec.size_class, ev.aim_dir, flash_look(spec))
		var named := SpellLabel.over(wizard)
		var line := SpellLabel.line_for(ev, input != null and input.human)
		if named != null and named.hold and named.text == line:
			named.hold = false   # (named since it was charged)
		else:
			SpellLabel.spawn(wizard, line, spec.color, language, input)
	# Only released, paid placements may be recalled. Store a point,
	# never an old cast object, target or effect.
	if not spec.backfire and spec.power > 0.0 and (ev.mana_before > ev.mana_after or ev.blood_debt > 0.0) and ev.lock_point.is_finite():
		if spec.subject=="size" and spec.payload=="time" and spec.form=="imbue":
			if has_meta(&"ord_previous_place"):
				ev.set_meta(&"ord_previous_place",get_meta(&"ord_previous_place"))
		else:
			set_meta(&"ord_previous_place",{"point":ev.lock_point,"time":clock})
	var guiding_sigil: Node
	if not spec.backfire and spec.power>0.0 and spec.form in ["bolt","beam"] and (ev.mana_before>ev.mana_after or ev.blood_debt>0.0) and is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_sigil"):
		guiding_sigil = wizard.f.get_meta(&"ord_sigil") as Node
		if is_instance_valid(guiding_sigil):
			guiding_sigil.choose_sigil(ev,get_physics_process_delta_time())
			if spec.form=="beam" and _beam.get("ev")==ev:
				_beam.dir = ev.aim_dir
	cast.emit(ev)
	if is_instance_valid(guiding_sigil):
		guiding_sigil.after_release(ev)


## The repeated spell's glyph, redrawn in the world where he draws (the trace's place in front of the wand), in its final
## colours, held until the Echo goes out.
func _echo_preview(lock: Vector3) -> WandTrace:
	if _last_stroke == null or wizard.get_parent() == null:
		return null
	# (not WandTrace.start: nothing is being drawn, so the wand does not conduct it and no thread runs to a pen)
	var tr := WandTrace.new()
	tr.name = "EchoGlyph"
	wizard.get_parent().add_child(tr)
	tr.begin(wizard, lock, _last_stroke)
	tr.centre_px = tr.box_centre()
	tr.flash()
	if _last_trace_result != null:
		for i in tr.part_count():
			var g: RecognitionResult.Glyph = _last_trace_result.glyphs[mini(i, _last_trace_result.glyphs.size() - 1)] if not _last_trace_result.glyphs.is_empty() else null
			var sch := Grammar.school_of(g) if g != null else ""
			if sch != "":
				tr.set_part_color(i, school_color(sch))
	return tr


## Echoes whose preview is over go out (from the wand where it is now).
func _echo_out() -> void:
	while not _pending.is_empty() and clock + 1e-6 >= float((_pending[0]["ev"] as CastEvent).out_time):
		var p: Dictionary = _pending.pop_front()
		var ev: CastEvent = p["ev"]
		if wizard != null and is_instance_valid(wizard):
			ev.tip = wizard.tip()
			var aim := ev.lock_point - ev.tip
			if aim.length() > 0.01:
				ev.aim_dir = aim.normalized()
		var tr: WandTrace = p["trace"]
		if tr != null and is_instance_valid(tr):
			tr.release()
		ev.fired_at = clock
		_go_out(ev)


## (duel core stub) Whether `form` waits charged at the tip for the fire click (casting.fired_forms) or leaves at the release.
static func is_fired_form(form: String) -> bool:
	return ChargeRules.is_fired_form(form)


## Fire the charged spell by hand (the click of its hand's button: CasterInput) at the point under his crosshair (or
## `at`: {point, normal}): `cast` goes out from where the tip is now. False when nothing is charged, his Ward is up
## (DESIGN: "בזמן Ward אי אפשר לירות, צריך לשחרר את ה-Ward קודם") or a hold is set (the bow, the round's end). The auto-fire
## at casting.charge_max_s is NOT this check (Guy, 20 Dec): it leaves under a held Ward too (_charge_step).
func fire(at: Dictionary = {}) -> bool:
	if charge == null:
		return false
	if DuelWard.held(wizard) or (input != null and (input.trial_guard or not input.holds.is_empty())):
		return false
	_fire_now(false, at)
	return true


## The charged spell is gone without leaving: the round ended ("dropped"), his wand arm cut off or the wand lost from that
## hand ("fizzled"). Its mana stays paid. Nothing when none waits.
## A forcibly dropped wand interrupts its hand's unfinished stroke,
## charge or held Beam. It cannot refund or replay a paid release.
func lost_wand(hand: int) -> void:
	if input != null:
		if input.drawing and input.stroke != null and input.stroke.hand == hand:
			input.cancel("wand_lost")
		if input.fire_hand == hand:
			input.unpress(hand)
	if not _beam.is_empty() and int(_beam.get("hand", -1)) == hand:
		_beam.clear()
	if charge != null and charge.ev.hand == hand:
		drop_charge("wand_lost")


func drop_charge(how: String) -> void:
	if charge == null:
		return
	var ev := charge.ev
	_end_charge()
	var named := SpellLabel.over(wizard)
	if named != null and named.hold:
		SpellLabel.clear(wizard)   # (it never left the wand)
	charge_ended.emit(ev, how)


## Within casting.fire_grace_s after his charged spell left the wand (CasterInput consumes a press of the wand hand then).
func in_grace() -> bool:
	return clock < _grace_until and not has_meta(&"tether_tap")


## The release of a fired form, paid: it waits at the tip.
func _charge(ev: CastEvent) -> void:
	ev.charged_at = clock
	ev.out_time = -1.0
	var ch := ChargedSpell.new()
	ch.ev = ev
	ch.hand = ev.hand
	ch.form = ev.spec.form
	ch.school = ev.spec.subject
	ch.t0 = clock
	ch.duration_s = charge_max_s
	charge = ch
	pool.charged = true
	if input != null:
		input.walk_mods["charged"] = Tuning.f("casting.walk_speed_while_charged")
		var tr := input.last_trace
		if tr != null and is_instance_valid(tr):
			tr.shrink_into(wizard)   # (the glyph shrinks into the tip: DESIGN "הסמל מתכווץ אל הקצה")
	if show_placeholder and wizard.get_parent() != null:
		var named := SpellLabel.spawn(wizard, SpellLabel.line_for(ev, input != null and input.human), ev.spec.color, language, input)
		if named != null:
			named.hold = true
	if show_charge_view and show_placeholder:
		ch.view = ChargeView.open(self, ch)
	charged.emit(ev)


## Each physics step while a spell waits charged: no refill, the wand arm on the crosshair, the fizzle (the arm or the wand
## gone) and the auto-fire at casting.charge_max_s (whatever he holds, his Ward included).
func _charge_step(_dt: float) -> void:
	if charge == null:
		return
	pool.charged = true
	var side := CastBody.side_of(charge.hand)
	if not CastBody.hand_there(wizard, side) or input == null or not input.holds_wand(charge.hand):
		drop_charge("fizzled")   # ("אם זרוע השרביט נכרתת, הקסם הטעון מתפוגג")
		return
	if input.holds.has(&"frost_cocoon"):
		# Rescue holds a prepared spell at its original remaining charge.
		charge.t0 += _dt
		return
	if charge.left_s(clock) <= 1e-6:
		_fire_now(true, {})
		return
	if not input.drawing and input.cam != null and is_instance_valid(input.cam):
		wizard.aim_point = aim_at().point   # ("יד השרביט עוקבת אחרי הכוונת")


## The broken wand arm's shake on the reticle now (px on the screen; zero for a sound arm): the same tremor the line
## takes ("זרוע שבורה מרעידה את הכוונת כמו את הקו"), half of it filtered as the recognizer does.
func reticle_shake() -> Vector2:
	if charge == null or wizard == null or input == null or input.cam == null:
		return Vector2.ZERO
	var amp := CastBody.injury_tremor(wizard, CastBody.side_of(charge.hand)) * (1.0 - Tuning.f("injury.tremor_filter"))
	if amp <= 0.0:
		return Vector2.ZERO
	return _arm_tremor.offset(clock, amp * input.cam.get_viewport().get_visible_rect().size.y)


## The point he aims at now: the crosshair's ray (shaken by a broken wand arm) against the world and the bodies.
func aim_at() -> Dictionary:
	if input == null or input.cam == null or not is_instance_valid(input.cam) or not input.cam.is_inside_tree():
		var fw := Vector3(sin(wizard.face_yaw), 0.0, cos(wizard.face_yaw))
		return {"point": wizard.tip() + fw * Tuning.f("aim.max_range_m"), "normal": -fw, "collider": null}
	return input.cam.aim_hit_px(reticle_shake())


## The spell leaves the wand now: the click (auto false) or by itself. The aim, the tip and the point are taken NOW; so are
## the running momentum and the airborne launch (retake_motion); the power was fixed at the release.
func _fire_now(auto: bool, at: Dictionary) -> void:
	var ch := charge
	var ev := ch.ev
	var hit := at if at.has("point") else aim_at()
	var tip := wizard.tip()
	ev.tip = tip
	ev.lock_point = hit.point
	if not at.has("point") and hit.has("sight_dir") and is_instance_valid(hit.get("collider")):
		ev.sight_dir = hit.sight_dir
		ev.sight_surface = hit.collider.get_instance_id()
	ev.lock_normal = hit.get("normal", Vector3.UP)
	var aim: Vector3 = ev.lock_point - tip
	ev.aim_dir = aim.normalized() if aim.length() > 0.01 else Vector3(sin(wizard.face_yaw), 0.0, cos(wizard.face_yaw))
	ev.fired_at = clock
	ev.out_time = clock
	ev.auto_fired = auto
	ev.fire_stance = CastBody.stance(wizard, velocity_avg)
	ev.velocity = velocity_avg if ev.fire_stance == CastContext.RUNNING else Vector3.ZERO
	retake_motion(ev.spec, ev.fire_stance, ev.velocity, ev.aim_dir)
	ev.aim_fn = beam_aim if ev.spec.form == "beam" else crosshair_point
	ev.held_fn = beam_held
	if ev.spec.form == "beam":
		var d := ev.aim_dir
		_beam = {"ev": ev, "dir": d, "dist": maxf(tip.distance_to(ev.lock_point), 1.0), "auto": auto,
			"until": clock + (Tuning.f("aim.autofire_beam_s") if auto else ev.spec.duration_s), "hand": ch.hand,
			"drain": float(Grammar.extras(ev.spec).get("beam_mana_per_s", 0.0)),
			"blood": float(Grammar.extras(ev.spec).get("beam_blood_per_s", 0.0))}
	_end_charge(true)
	_go_out(ev)
	charge_ended.emit(ev, "auto" if auto else "fired")


func _end_charge(fired := false) -> void:
	var ch := charge
	charge = null
	pool.charged = false
	_grace_until = clock + Tuning.f("casting.fire_grace_s")
	if input != null:
		input.walk_mods.erase("charged")
		if not input.drawing:
			wizard.aim_point = null
	if ch != null and ch.view != null and is_instance_valid(ch.view):
		(ch.view as ChargeView).close(fired)
	if ch != null:
		ch.view = null


## The point under his crosshair now (CastEvent.aim_fn of a fired form that is not a Beam).
func crosshair_point(_t: float = 0.0) -> Vector3:
	return aim_at().point


## A streaming Beam's aim point now (CastEvent.aim_fn): from the tip along its direction, which follows the crosshair no
## faster than aim.beam_follow_deg_s ("הקרן עוקבת אחרי המצלמה עד 120 מעלות בשנייה. זה כיוון ידני מתמשך, לא מעקב").
func beam_aim(_t: float = 0.0) -> Vector3:
	if _beam.is_empty():
		return crosshair_point()
	if is_instance_valid(wizard) and is_instance_valid(wizard.f) and wizard.f.has_meta(&"ord_jelly_thread"):
		var jelly: Node = wizard.f.get_meta(&"ord_jelly_thread").get_ref()
		if is_instance_valid(jelly):
			var raised: Vector3 = jelly.tilt(wizard.f,_beam.dir,wizard.wand_side())
			return wizard.tip()+raised*float(_beam.dist)
	return wizard.tip() + (_beam.dir as Vector3) * float(_beam.dist)


## Whether the Beam still streams (CastEvent.held_fn): its button held since the fire, or an auto-fired Beam within
## aim.autofire_beam_s. False once it ended.
func beam_held() -> bool:
	if is_instance_valid(input) and input.holds.has(&"frost_cocoon"):
		return false
	if _beam.is_empty():
		return false
	if clock >= float(_beam.until):
		return false
	if bool(_beam.auto):
		return true
	return input != null and input.fire_held and input.fire_hand == int(_beam.hand)


func _beam_step(dt: float) -> void:
	if _beam.is_empty():
		return
	if not beam_held() or not CastBody.hand_there(wizard, CastBody.side_of(int(_beam.hand))):
		_beam = {}
		return
	if float(_beam.get("blood", 0.0)) > 0.0:
		var fore: VoxelPart = wizard.f.arm[CastBody.side_of(int(_beam.hand))].fore
		if not is_instance_valid(fore) or fore.severed or fore.missing:
			_beam = {}
			return
		if float(_beam.drain) > 0.0 and (Grammar.extras(_beam.ev.spec).get("hound_price", false) or Grammar.extras(_beam.ev.spec).get("gift_price", false) or Grammar.extras(_beam.ev.spec).get("rebate_price", false) or Grammar.extras(_beam.ev.spec).get("spring_price", false) or Grammar.extras(_beam.ev.spec).get("sigil_price", false) or Grammar.extras(_beam.ev.spec).get("frenzy_price", false) or Grammar.extras(_beam.ev.spec).get("briar_price", false) or Grammar.extras(_beam.ev.spec).get("return_price", false) or Grammar.extras(_beam.ev.spec).get("vein_spark_price", false) or Grammar.extras(_beam.ev.spec).get("thorn_price", false) or Grammar.extras(_beam.ev.spec).get("drum_price", false) or Grammar.extras(_beam.ev.spec).get("rush_price", false) or Grammar.extras(_beam.ev.spec).get("well_price", false) or Grammar.extras(_beam.ev.spec).get("pool_price", false) or Grammar.extras(_beam.ev.spec).get("ruby_price", false)):
			if pool.drain(float(_beam.drain) * dt) > 0.0:
				_beam = {}
				return
		# Deepen the existing wound without rebuilding a wound mesh each tick.
		var price := pool.drain_blood(float(_beam.blood) * dt)
		var ev: CastEvent = _beam.ev
		ev.price_cut(fore, price * Tuning.f("blood.debt_bleed_per_mana"))
	elif pool.drain(float(_beam.drain) * dt) > 0.0:
		_beam = {}
		return
	var turned := _twist_direction()
	if not turned.is_zero_approx():
		_beam.dir = turned
		return
	var hit := aim_at()
	var tip := wizard.tip()
	var want: Vector3 = hit.point - tip
	if want.length() < 0.01:
		return
	want = want.normalized()
	if _beam.ev.has_meta(&"ord_guided_beam"):
		var blood_target: Node = _beam.ev.get_meta(&"ord_guided_beam")
		if is_instance_valid(blood_target):
			want = blood_target.follow_beam(_beam.ev,tip,want,dt)
	var d: Vector3 = _beam.dir
	var ang := d.angle_to(want)
	var room := deg_to_rad(Tuning.f("aim.beam_follow_deg_s")) * dt
	_beam.dir = want if ang <= room else d.slerp(want, room / ang).normalized()
	_beam.dist = maxf(tip.distance_to(hit.point), 1.0)


## The Beam streaming now ({} for none): its event and direction (tests, the reticle).
func beam_state() -> Dictionary:
	return _beam


## What the fire re-takes of a charged spell (the running momentum, the airborne launch): ChargeRules.retake_motion.
static func retake_motion(spec: SpellSpec, stance: String, vel: Vector3, aim: Vector3) -> void:
	ChargeRules.retake_motion(spec, stance, vel, aim)


## A wall went out: it stands for its time (spell.duration_s.wall x loops), copies side by side (duel.max_walls counts).
func _raised_wall(ev: CastEvent) -> void:
	var d := Vector3(ev.aim_dir.x, 0.0, ev.aim_dir.z)
	d = d.normalized() if d.length() > 1e-3 else Vector3.FORWARD
	for i in maxi(1, ev.spec.copies):
		_walls.append({"at": Vector3(ev.lock_point.x, ev.lock_point.y, ev.lock_point.z), "dir": d, "radius": ev.spec.radius_m,
			"until": clock + ev.spec.duration_s, "ev": ev})
	var keep := Tuning.i("duel.max_walls")
	while walls_standing().size() > keep:
		_walls.pop_front()   # ("חומה שלישית מפילה את הראשונה")


## His walls standing by their time, oldest first: {at, dir, radius, until, ev} (the wall ghost marks the first to fall).
func walls_standing() -> Array:
	var i := 0
	while i < _walls.size():
		if float((_walls[i] as Dictionary).until) <= clock:
			_walls.remove_at(i)
			continue
		i += 1
	return _walls


## An Echo shown and not yet gone out (tests, the HUD).
func echo_pending() -> bool:
	return not _pending.is_empty()


## The release shows what was read: each part of the trace in its glyph's colour (a part past the last glyph, the
## ending after a charge, in the last glyph's). A mixture's line runs from its school's colour into the runner-up's.
func _final_colors(r: RecognitionResult, spec: SpellSpec = null) -> void:
	var tr := input.last_trace
	if tr == null or not is_instance_valid(tr) or r.glyphs.is_empty():
		return
	for i in tr.part_count():
		var g: RecognitionResult.Glyph = r.glyphs[mini(i, r.glyphs.size() - 1)]
		var sch := Grammar.school_of(g)
		if sch != "":
			tr.set_part_color(i, school_color(sch))
	_fate_trace(tr,spec)
	if spec != null and spec.quality == RecognitionResult.Quality.MIXTURE and spec.payload != "" and spec.payload != spec.subject:
		tr.set_part_gradient(0, school_color(spec.subject), school_color(spec.payload))
	if spec != null and spec.subject == "shadow" and spec.payload != "" and spec.payload != spec.subject:
		tr.dim = minf(tr.dim,0.60)


## How the placeholder flash shows the cast: the second school (a mixture's or a chain's payload), the quality, perfect.
static func flash_look(spec: SpellSpec) -> Dictionary:
	var look := {"quality": spec.quality, "perfect": spec.perfect}
	if spec.payload != "" and spec.payload != spec.subject:
		look["second"] = school_color(spec.payload)
	return look


## Casting in debt ("הטלה בחוב"): the shortfall opens a bleeding wound on the casting forearm, through Wrecksmith's own
## bleeding (VoxelPart.bleed; it clots and drains his blood as any wound does). Returns the bleed opened.
func _debt_wound(ev: CastEvent, debt: float) -> float:
	var side := CastBody.side_of(ev.hand)
	if wizard.f == null or not wizard.f.arm.has(side):
		return 0.0
	var fore: VoxelPart = wizard.f.arm[side].fore
	if fore == null or not is_instance_valid(fore) or fore.severed:
		return 0.0
	var b := debt * Tuning.f("blood.debt_bleed_per_mana")
	ev.price_cut(fore, b)
	# the wound on the outside of the forearm (the alive voxel farthest out along its local x)
	var lps := fore.local_positions()
	var best := Vector3.ZERO
	var bx := -INF
	for i in lps.size():
		if fore.alive[i] and lps[i].x > bx:
			bx = lps[i].x
			best = lps[i]
	fore.wound(best, Tuning.f("blood.debt_wound_m"), "blood")
	return b


## A backfire ("תקלה בקצה השרביט: ... והשרביט מאבד ווקסלים"): the wand's tip loses wand.backfire_voxels, never below
## wand.min_voxels. Returns how many came off.
func _chip_wand() -> int:
	var w := wizard.held_wand()
	if w == null:
		return 0
	var n := mini(Tuning.i("wand.backfire_voxels"), w.alive_count() - Tuning.i("wand.min_voxels"))
	var gone := 0
	for k in maxi(n, 0):
		var top := -1
		var ty := -INF
		for i in w.vox.size():
			if w.alive[i] and float(w.vox[i][1]) > ty:
				ty = float(w.vox[i][1])
				top = i
		if top < 0:
			break
		w.remove_voxels([top])
		gone += 1
	return gone
