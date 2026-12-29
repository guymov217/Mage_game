class_name SpellPresenter
extends RefCounted
## ONE presentation path for every cast in play (docs/style/spell_look_audit.md section 5 step 1): whoever executes a
## spell (the trials' executor, scripts/creatures/creature_spells.gd; the duel's, scripts/spells/duel_spells.gd) asks this
## for the form's look, and the scene's VfxDirector plays it: Bolt (SpellFx riding the live physical body), Burst
## (BurstFx's cone), Beam (BeamFx), Wall (WallFx: the curtains of fire, water, air, telekinesis; earth and ice are the
## executor's own Breakables), Nova (NovaFx's wave), Rune (RuneFx), with the school's impact at the physical contact
## (EVERY SPELL IS PHYSICAL: the picture follows the contact, never the other way round).
##   var d := SpellPresenter.director(scene)
##   var fx := SpellPresenter.play(d, "bolt", SpellPresenter.opts_of(spec, tip, point, {"ride": func(): return pos}))
##   fx.strike(at, n, "body", part)       # the executor's body met something: the impact there
## Two ways to play:
##   draw_only true   the executor owns the blow and the contact (the trials: creatures are traced cell by cell); the
##                    effect makes no SolidPieces body, no SpellPhysics law and no Breakable, and draws where it is told.
##   draw_only false  the effect IS the physical spell (the duel: SpellFx's SolidPieces/EnergyBody bolt, the burst's
##                    pieces and shares, the beam windows, the wall's Breakables and media; docs/tech/spell_physics.md).
## Trial Bolts with an advanced glyph use the school gallery along the live path.
## Rune and Raise keep the source pair for the carved floor and sculpted relief.
## Raise and Imbue use the same override hooks as experimental forms. Their native defaults
## stay available in the trials and the unrestricted court. DuelMatch limits competitive forms.
## Budgets are the director's: the light pool, the decal pool and the ClutterGovernor rank and cap every effect played
## here; nothing is allocated per frame by this class (it is called once per cast and once per contact).

const FORMS_FX := ["bolt", "burst", "beam", "wall", "nova", "rune"]
const UNBUILT := ["mark", "tether", "orbit"]
const CURTAIN := ["fire", "water", "air", "telekinesis", "blades"]   # (Wall: drawn by WallFx; earth and ice are Breakables)
const LOG_KEEP := 64

## form -> Callable(d: VfxDirector, o: Dictionary) -> SpellFx (or null): the forms with no FX yet plug in here.
static var form_hooks: Dictionary = {}
## The last casts presented (tests, probes): {form, school, fx_school, id, kind: "fx" | "hook" | "none", fx: SpellFx or null}.
static var played: Array = []


## The scene's VfxDirector (one per scene): found under `holder`, or attached there. In play the camera is the rig's (no
## camera kick is attached, so the aim is never moved by the picture) and the hitstop freezes the picture only
## (drive_time_scale off: the executors' physics keep their own clock).
static func director(holder: Node) -> VfxDirector:
	if holder == null:
		return null
	var d := holder.get_node_or_null("VfxDirector") as VfxDirector
	if d != null and is_instance_valid(d) and not d.is_queued_for_deletion():
		return d
	d = VfxDirector.attach(holder, false)
	d.feel.drive_time_scale = false
	return d


## The school the toolkit draws `school` with: itself (an MVP look), or its stand-in (vfx.play.stand_in: by name or physics class).
static func fx_school(school: String) -> String:
	if school in VfxData.arr("vfx.bolt_schools"):
		return school
	var si: Dictionary = VfxData.dict("vfx.play.stand_in")
	if si.has(school):
		return String(si[school])
	return String(si.get(SpellContact.class_of(school), "fire"))


## Only substitute an authored sculpture when either glyph would otherwise
## fall back to a different school. Creature-only attacks keep their own art.
static func trial_signature(first: String, second: String, radius: float) -> Dictionary:
	var colors := preload("res://scripts/ordan/vfx/school_palette.gd").PALETTE
	if first not in colors or (second != "" and second not in colors):
		return {}
	if fx_school(first)==first and (second=="" or fx_school(second)==second):
		return {}
	return {"first":first,"second":second,"tint":Color(colors[first][0]),"radius":radius,
		"model":preload("res://scripts/duel/school_missile.gd")}


## The cast's variant (bible 3.3): backfire, crumble, perfect, a mixture's second school, or "".
static func variant_of(spec: SpellSpec) -> String:
	if spec == null:
		return ""
	if spec.backfire:
		return "backfire"
	if spec.quality == RecognitionResult.Quality.CRUMBLE:
		return "crumble"
	if spec.perfect:
		return "perfect"
	var second := _mix_school(spec)
	return "mix:" + second if second != "" else ""


static func _mix_school(spec: SpellSpec) -> String:
	if spec.payload == "" or spec.payload == spec.subject:
		return ""
	var second := fx_school(spec.payload)
	return second if second != fx_school(spec.subject) else ""


## The options every form takes from a SpellSpec (school drawn, size, charge, variant, the grammar's own momentum as J),
## the wand tip `from`, the aim point `to`, and `extra` on top (ride, draw_only, threat, view, surface, contacts...).
static func opts_of(spec: SpellSpec, from: Vector3, to: Vector3, extra := {}) -> Dictionary:
	var o := {"school": fx_school(spec.subject), "size": clampi(spec.size_class, 0, 2), "charge": spec.charge, "variant": variant_of(spec),
		"from": from, "to": to, "surface": "none", "J": float(Grammar.extras(spec).get("momentum", 0.0)), "spell_school": spec.subject}
	# A reversed single glyph already has the signed heat from Grammar.
	# Unspecified effects keep their school defaults. Mixtures own their contact.
	if spec.payload.is_empty() and spec.polarity != RecognitionResult.Polarity.NORMAL:
		o["cast_heat"] = spec.heat
	if spec.form in ["rune", "raise"]:
		o["ground_payload"] = spec.payload
		if spec.form == "rune" and bool(extra.get("draw_only", false)):
			o["ground_radius"] = spec.radius_m
	if spec.form == "imbue":
		o["imbue_spec"] = spec
	if spec.form == "bolt" and spec.payload != "":
		o["mix_spec"] = spec
	# Perfect keeps its ring and pin-line without erasing a mixed Bolt's second trail.
	if spec.form == "bolt" and o.variant == "perfect":
		o["school2"] = _mix_school(spec)
	o.merge(extra, true)
	return o


## The same for a cast with no SpellSpec (a creature's attack: its school and power only).
static func opts_bare(school: String, from: Vector3, to: Vector3, extra := {}) -> Dictionary:
	var o := {"school": fx_school(school), "size": 1, "charge": 1.0, "variant": "", "from": from, "to": to, "surface": "none", "spell_school": school}
	o.merge(extra, true)
	return o


## Plays `form` through `d` with `o` (opts_of). The effect starts on its release frame (at_release, unless o.charge_too).
## Returns the effect, or null (no director, or a form with no look and no hook).
static func play(d: VfxDirector, form: String, o: Dictionary) -> SpellFx:
	if d == null or not is_instance_valid(d):
		return null
	var fx: SpellFx = null
	var kind := "fx"
	var oo := o.duplicate()
	oo["form"] = form
	match form:
		"bolt", "wall", "rune", "burst":
			fx = d.play(oo)
		"beam":
			fx = BeamFx.play(d, oo)
		"nova":
			fx = NovaFx.play(d, oo)
		_:
			kind = "hook"
			var h: Variant = form_hooks.get(form, _default_hooks().get(form))
			if h is Callable and (h as Callable).is_valid():
				fx = (h as Callable).call(d, oo)
			if fx == null:
				kind = "none"
	if fx != null:
		if is_instance_valid(oo.get("mix_cast")):
			var mc: Node = oo.mix_cast
			fx.set_meta("mixed_cast", mc)
			mc.set("cast_id", fx.id)
			if form == "wall":
				mc.set("wall_ref", fx)
		if oo.has("contacts"):
			fx.set_meta("burst_contacts", oo.contacts)   # (BurstFx reads them on its release frame)
		fx.set_meta("spell_school", String(oo.get("spell_school", oo.get("school", ""))))
		fx.set_meta("spell_form", form)
		if form == "rune":
			var payload := String(oo.get("ground_payload", oo.get("school2", fx.school2)))
			fx.set_meta("ground_payload", payload)
			fx.set_meta("ground_radius", float(oo.get("ground_radius", -1.0)))
			# The existing replica field carries a native payload even for
			# perfect and repeated runes, whose variant omits the second name.
			if payload in VfxData.arr("vfx.bolt_schools"):
				fx.school2 = payload
		var metas: Dictionary = oo.get("meta", {})
		for k in metas:
			fx.set_meta(k, metas[k])   # (wall_hold_s, rune_auto...: read by WallFx / RuneFx on their first frame)
		if not bool(oo.get("charge_too", false)):
			fx.at_release()
	played.append({"form": form, "school": String(oo.get("spell_school", "")), "fx_school": String(oo.get("school", "")), "id": fx.id if fx != null else -1,
		"kind": kind, "fx": fx})
	if played.size() > LOG_KEEP:
		played.pop_front()
	return fx


## The draw-only orb belongs to the caster. Its lifetime ends with the
## charge, even when the render and simulation clocks tick at different rates.
static func orb(d: VfxDirector, spec: SpellSpec, tip_fn: Callable, opts := {}) -> SpellFx:
	if not tip_fn.is_valid():
		return null
	var at: Vector3 = tip_fn.call()
	var o := opts_of(spec, at, at + Vector3.FORWARD, opts)
	o.merge({"tip": tip_fn, "charge_too": true, "draw_only": true}, true)
	var fx := play(d, "bolt", o)
	if fx != null:
		# A bolt schedules impact independently of release. A preview must
		# run neither event, even if held well past the nominal flight time.
		fx.orb_only = true
		# A held pure star or double star must not wear the fallback school's orb.
		if spec.subject == "necromancy" and spec.payload in ["", "necromancy"]:
			fx.held_bones = 1 if spec.payload.is_empty() else 2
	return fx


## The executor starts the live spell on the same tick. This effect must
## never release a second spell of its own.
static func fire_orb(fx: SpellFx) -> void:
	drop(fx)


## Native secondary forms. A probe can still replace them temporarily.
static func _default_hooks() -> Dictionary:
	return {"raise": RaiseFx.play, "imbue": _imbue_aura}


## The mark follows its actual carrier. Trials resolve creature contacts separately.
static func _imbue_aura(d: VfxDirector, o: Dictionary) -> SpellFx:
	return preload("res://scripts/ordan/vfx/imbue_fx.gd").play(d, o)


## A held beam's end: its button came up, the mana ran out or its field expired (BeamFx: the retract plays from now).
static func release_beam(fx: SpellFx) -> void:
	if fx is BeamFx and is_instance_valid(fx) and not fx.done:
		var b := fx as BeamFx
		if b.stop_f > b.f + 1:
			b.stop_f = b.f + 1


## Ends an effect now (the room cleared, its executor dropped the spell).
static func drop(fx: SpellFx) -> void:
	if fx != null and is_instance_valid(fx) and not fx.done:
		fx.finish_now()


## The surface name the toolkit's impact layer knows for what was struck.
static func surface_of(col: Object) -> String:
	if col is VoxelPart:
		return "body"
	if col is Breakable:
		return "wood" if (col as Breakable).kind == "wood" else "stone"
	if col is Area3D:
		return "floor"
	return "stone"


## How many effects played are still alive (tests: every one is freed when it ends).
static func alive() -> int:
	var n := 0
	for e: Dictionary in played:
		if e.fx != null and is_instance_valid(e.fx) and not (e.fx as SpellFx).done:
			n += 1
	return n
