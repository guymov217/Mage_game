extends RefCounted
## Mother of Moths, wave 10. DESIGN "אם העש", bestiary/moth_mother.md
## §§2,5. Trade two paid stone shots for an opening before the tell, or
## time one Water Bolt through the flare shutter. One volley per shutter.
const ID := "moth_mother"
const CLOSED := 0
const CRACKED := 1
const OPEN := 2
const DOUSED := 3
# Centre of the upper glazed face on moth_mother.glb. The brass
# tracery projects 0.21 m beyond the visible pane near the top.
const FACE := Vector3(0.025, 0.13, 1.15)
const DEPTH := 1.2325
const SHUTTER_S := 0.9
const POWER := 0.6
const PEACH := Color("fccaa8")
const BRASS := Color("aa693e")
const WATER := Color("67ebf6")


## Only the original paid projectile can change the pane, never a flake
## of it. Weak references do not keep spent effects alive after a miss.
static func track(s: Dictionary, ev: CastEvent, fx: SpellFx) -> void:
	var spell := ev.spec
	if spell == null or spell.form != "bolt" or spell.subject not in ["earth", "water"] \
			or spell.copies != 1 or spell.backfire or not spell.payload.is_empty() \
			or spell.polarity != RecognitionResult.Polarity.NORMAL or spell.quality != RecognitionResult.Quality.CLEAN \
			or ev.result == null or ev.result.echo or ev.result.glyphs.size() != 1 \
			or ev.mana_before <= ev.mana_after or ev.blood_debt > 0.0:
		return
	if not s.has("lamp_shots"):
		s.lamp_shots = {}
	if s.lamp_shots.size() >= Tuning.i("spell_physics.bodies_max"):
		s.lamp_shots.erase(s.lamp_shots.keys()[0])
	s.lamp_shots[fx.id] = weakref(fx)


static func contact(a: Creature, p: SolidPieces.Piece, hit: Dictionary, now: float, flight: float) -> bool:
	var s := a.memory
	if not s.has("lamp_shots") or not s.lamp_shots.has(p.cast):
		return false
	var fx := (s.lamp_shots[p.cast] as WeakRef).get_ref() as SpellFx
	if fx != null and fx.piece != p:
		return false # an Earth chip cannot spend the main mass's receipt
	s.lamp_shots.erase(p.cast)
	if fx == null or p.form != "bolt" or p.school != fx.school \
			or not is_instance_valid(p.caster) or fx.get_meta(&"caster_fighter", null) != p.caster \
			or p.ward_hit or not hit.get("first", false) or hit.get("curtain", false) \
			or hit.get("ward", false) or float(hit.get("J", 0.0)) <= 0.0 \
			or hit.get("fighter") != a or hit.get("part") != a.torso:
		return false # A bearer, rock, hat or wing is not the lamp.
	return touch(s, p.school, now, flight)


## Only the fall of the shutter matters. A shorter wind-up at high
## difficulty never opens the pane before the actual warning.
static func opening(s: Dictionary, now: float, flight: float) -> float:
	var release := float(s.warn_until) - flight
	var start := maxf(float(s.started), release - SHUTTER_S)
	if now < start or now >= release:
		return 0.0
	return clampf((release - now) / (release - start), 0.0, 1.0)


static func touch(s: Dictionary, school: String, now: float, flight: float) -> bool:
	if s.lantern == DOUSED or (s.warn_until > 0.0 and (s.launched or now >= float(s.warn_until) - flight)):
		return false
	var old := int(s.lantern)
	if school == "water":
		if old == OPEN or opening(s, now, flight) > 0.0:
			s.lantern = DOUSED
		elif old == CLOSED and s.phase == 1:
			s.lantern = CRACKED # thermal shock on a blazing pane
	elif school == "earth":
		s.lantern = mini(OPEN, old + 1)
	return old != s.lantern


## The next shutter rotates into place even if a wall eats the shot.
static func release(s: Dictionary) -> float:
	var result := POWER if s.lantern == DOUSED else 1.0
	s.lantern = CLOSED
	return result


static func note(s: Dictionary, now: float, flight: float) -> String:
	if s.lantern == DOUSED:
		return Loc.t("Dimmed! Less push, no mana drain.")
	if s.warn_until > 0.0 and now >= float(s.warn_until) - flight:
		return Loc.t("Vortex! Ward or sidestep.")
	if s.lantern == OPEN or opening(s, now, flight) > 0.0:
		return Loc.t("Open! Hit the lamp with a Water Bolt.")
	if s.lantern == CRACKED:
		return Loc.t("Cracked! One more Earth Bolt.")
	return Loc.t("Two Earth Bolts at the lamp, then Water.")


## Two opposing shutters, in the same depth-tested batch as the shot.
## A zigzag crack splits apart along the top of the glazed face,
## revealing the peach wick, then the wick curls into pale rising steam.
static func draw(cubes: Array, a: Creature, now: float, flight: float) -> void:
	var s := a.memory
	var fraction := opening(s, now, flight)
	var wet: bool = s.lantern == DOUSED
	var open: bool = s.lantern >= OPEN or fraction > 0.0
	var frame := a.torso.global_transform
	var up := frame.basis.y
	for face: int in [-1, 1]:
		var front := frame.basis.z * face
		var right := frame.basis.x * face
		var at := frame * FACE + front * 0.19
		if face == -1:
			at += front * DEPTH * 2.0
		if s.lantern == CLOSED and fraction <= 0.0:
			# A small steady gold wick marks the aim even before the first crack.
			for k in 5:
				var scale_m := 0.105 if k % 2 else 0.15
				cubes.append(VoxelShape.cube(at + up * (k - 2) * 0.129, scale_m, PEACH, 1.2))
			continue
		for sign_: int in [-1, 1]:
			var edge := right * sign_
			var axis := (edge * 0.62 + front * 0.78) if open else -edge
			for k in 9:
				var q := at + edge * 0.39 + axis * 0.30 + up * (k - 4) * 0.108
				cubes.append(VoxelShape.cube(q, 0.109, BRASS if k % 3 else PEACH, 0.8))
			for row: int in [-1, 1]:
				for k in 3:
					var q := at + edge * 0.39 + axis * (0.10 * k) + up * (0.43 * row)
					cubes.append(VoxelShape.cube(q, 0.105, BRASS, 0.47))
		if wet:
			for k in 14:
				var age := fposmod(now * 0.72 + k / 14.0, 1.0)
				var x := sin(age * TAU + PI * (k % 2)) * (0.12 + age * 0.16)
				var q := at + up * (1.52 * age - 0.22) + right * x + front * (0.12 + 0.21 * age)
				cubes.append(VoxelShape.cube(q, 0.13 - 0.086 * age, WATER if age < 0.5 else Color.WHITE, 1.31))
		elif open:
			for k in 10:
				var axis := 0.077 * sin(now * 5.0 + k * 0.67)
				cubes.append(VoxelShape.cube(at + front * 0.12 + up * (k - 4) * 0.095 + right * axis,
					0.24 - k * 0.017, PEACH if k > 4 else Color.WHITE, 1.57))
		else:
			for k in 11:
				var q := at + up * (k - 5) * 0.079 + right * ((k % 4) - 1.5) * 0.066
				cubes.append(VoxelShape.cube(q + front * 0.066, 0.095, WATER, 1.4))
