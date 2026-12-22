extends RefCounted
## Wave 5. A single chalk question in each half, optional for every party.
## DESIGN "המרצה שנשכח", data/creatures/bestiary/forgotten_lecturer.json
## (chalk_lesson, judge_cone_deg). Judge the release, never the pen.
const ID := "forgotten_lecturer"
const WRITE_S := 5.0
const AIM_DEG := 15.0
const POWER := 1.5
const Chalk := preload("res://scripts/creatures/lecturer_boss_art.gd")


static func subject(s: Dictionary) -> String:
	return "fire" if s.phase == 1 else "earth"


## Only a regular wind-up can become a question. A beam reply and the
## second strike of a pair keep their original warning and recovery.
static func begin(a: Creature, now: float) -> void:
	var s := a.memory
	if not s.has("quick_windup"):
		s.quick_windup = a.cfg.windup
	a.cfg.windup = s.quick_windup
	if s.get("question_phase", 0) == s.phase or s.get("reply_at", -1.0) == now or s.get("repeat", false):
		return
	s.question_phase = s.phase
	a.cfg.windup = WRITE_S


## The same clock and committed phase are in every creature snapshot.
## A five-second lesson is longer than any ordinary tell plus flight.
## The copying window ends when the chalk leaves, before floor impact.
static func remaining(s: Dictionary, now: float) -> float:
	if float(s.warn_until) - float(s.started) < WRITE_S or now < float(s.started):
		return 0.0
	return clampf(1.0 - (now - float(s.started)) / WRITE_S, 0.0, 1.0)


static func matches(ev: CastEvent, school: String, target: Vector3) -> bool:
	var spell := ev.spec
	return spell != null and spell.subject == school and spell.payload.is_empty() and spell.form == "bolt" \
		and spell.copies == 1 and not spell.backfire and spell.quality == RecognitionResult.Quality.CLEAN \
		and spell.polarity == RecognitionResult.Polarity.NORMAL and ev.result != null and not ev.result.echo \
		and ev.result.glyphs.size() == 1 and ev.mana_before > ev.mana_after and ev.blood_debt == 0.0 \
		and ev.aim_dir.normalized().dot(ev.tip.direction_to(target)) >= cos(deg_to_rad(AIM_DEG))


static func steal(a: Creature, now: float, ev: CastEvent, pool: ManaPool, id: int) -> void:
	var s := a.memory
	s.warn_until = 0.0
	s.target_slot = -1
	a.telegraph = 0.0
	a.next_attack = now + float(a.cfg.interval)
	if s.phase == 2:
		# Interrupt the board, not the follow-up. Its aim is still free.
		s.repeat = true
		a.next_attack = now + 0.25
	pool.mana = minf(Tuning.f("mana.max"), pool.mana + ev.mana_before - ev.mana_after)
	# At most two host-only receipts. Never amplify a spill, a different
	# cast by the same person, or another player's simultaneous answer.
	if not s.has("copies"):
		s.copies = {}
	s.copies[id] = ev.slot


## The bonus is wear on this boss alone, conditional on the actual Bolt
## hitting. The missile, its sweep, all other targets and damage stay real.
static func contact(a: Creature, p: SolidPieces.Piece, hit: Dictionary) -> bool:
	var s := a.memory
	if not s.has("copies") or not s.copies.has(p.cast):
		return false
	var slot := int(s.copies[p.cast])
	s.copies.erase(p.cast)
	if not is_instance_valid(p.caster) or p.caster.slot != slot or p.form != "bolt" \
			or not hit.get("first", false) or hit.get("ward", false) or hit.get("fighter") != a \
			or not is_instance_valid(hit.get("part")) or hit.part.severed or float(hit.get("J", 0.0)) <= 0.0:
		return false
	var force := clampf(sqrt(float(hit.J) / Creature.STANDARD_BLOW), 0.2, 1.7)
	s.stress += (POWER - 1.0) * force
	return true


## One pooled batch shared with the other boss shots. Use the campaign's
## recognizer path. Face the current viewer so nobody copies a mirror image.
static func write(cubes: Array, a: Creature, eye: Vector3, now: float) -> void:
	var left := remaining(a.memory, now)
	if left <= 0.0:
		return
	var at := a.pos() + Vector3.UP * (0.5 * a.extent.y + 0.98)
	var normal := (eye - at).slide(Vector3.UP).normalized()
	if normal.is_zero_approx():
		normal = Vector3.BACK
	var right := Vector3.UP.cross(normal)
	var path := Chalk._points(subject(a.memory))
	var tip := Vector3.ZERO
	for i in path.size():
		var point := path[i]
		var p := at + (right * point.x + Vector3.UP * point.y) * 1.42
		var lit := i <= (path.size() - 1) * (1.0 - left)
		cubes.append(VoxelShape.cube(p, 0.155, Chalk.SLATE, 0.19))
		cubes.append(VoxelShape.cube(p + normal * 0.095, 0.104, Chalk.CHALK if lit else Chalk.SOFT, 1.55 if lit else 0.25))
		if lit:
			tip = p + normal * 0.16
	if path.is_empty():
		return
	# The brass holder follows the white tip, shedding a short fall of dust.
	for i in 4:
		cubes.append(VoxelShape.cube(tip + (right - Vector3.UP + normal) * (i * 0.076),
			0.127, Chalk.BRASS if i > 1 else Chalk.CHALK, 1.7))
	for i in 5:
		var dt := fposmod(now + 0.073 * i, 0.35)
		var drop := tip + right * (0.07 * (i - 2)) - Vector3.UP * (4.9 * dt * dt)
		cubes.append(VoxelShape.cube(drop, 0.047 - 0.08 * dt, Chalk.SOFT, 0.86))
