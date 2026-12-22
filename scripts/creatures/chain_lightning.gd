extends RefCounted
## One dry hop on a real, clean double Lightning Bolt. The ordinary trial
## executor owns both the flight and line of sight to the second creature.
const Support := preload("res://scripts/duel/double_support.gd")


static func eligible(d, ev: CastEvent) -> bool:
	if not d is CreatureDirector or not d.yard.trial_room or d.finished or d.visitors or d.mystery \
			or d.active.size() < 2 or ev == null or ev.slot != 0 or ev.caster != d.wizard \
			or ev.result == null or ev.stroke == null or ev.spec == null:
		return false
	var s := ev.spec
	var reading := ev.result
	if s.form != "bolt" or s.subject != "lightning" or s.payload != "lightning" or s.backfire \
			or s.quality != RecognitionResult.Quality.CLEAN or s.polarity != RecognitionResult.Polarity.NORMAL \
			or reading.quality != RecognitionResult.Quality.CLEAN or reading.echo or reading.ending != "bolt" \
			or reading.glyphs.size() != 2 or s.mass_kg <= 0.0 or not d.caster.events.has(ev):
		return false
	for g in reading.glyphs:
		if g.school != "lightning" or g.polarity != RecognitionResult.Polarity.NORMAL:
			return false
	return true


static func _live(a: Creature, d) -> bool:
	return is_instance_valid(a) and a.alive and not a.boss and not a.untouchable \
		and a.is_inside_tree() and not a.is_queued_for_deletion() and d.active.has(a) \
		and is_instance_valid(a.torso) and is_instance_valid(a.visual) and a.visual.visible


# Called once per cast at the first swept contact. A wall, a dead body or
# a lone target consumes the chance without diverting any of the primary.
static func choose(spells, hit: Dictionary, spec: SpellSpec, speed: float) -> Dictionary:
	var d = spells.director
	var origin := hit.get("actor") as Creature
	if not d is CreatureDirector or d.finished or not _live(origin, d) or speed <= 0.0:
		return {}
	for actor: Creature in d.active:
		if is_instance_valid(actor) and actor.boss:
			return {} # never involve a boss room, including its summoned helpers
	var cfg: Dictionary = spells._cfg.double_lightning
	var start: Vector3 = hit.position
	var ignore: Array = spells._parts(origin)
	var best := {}
	var nearest := INF
	for other: Creature in d.active:
		if other == origin or not _live(other, d):
			continue
		var distance := start.distance_to(other.pos())
		if distance > float(cfg.radius_m) or distance >= nearest:
			continue
		# Aim at a real, surviving cell. A through-hole, corpse or intervening
		# wall is resolved by the same sweep as a player bolt.
		var cell := other._nearest(start)
		if cell.x < 0:
			continue
		var to := other.cell_world(cell)
		var arc: Dictionary = spells._sweep(start, to - start, 0.0, ignore, false)
		if arc.get("actor") != other or start.distance_to(arc.position) > float(cfg.radius_m) \
				or start.is_equal_approx(arc.position):
			continue
		var part: VoxelPart = arc.collider
		if not is_instance_valid(part) or part.missing or part.severed:
			continue
		nearest = distance
		best = arc
	if not best.is_empty():
		var j := spec.mass_kg * speed
		best.share = minf(clampf(float(cfg.share), 0.0, 1.0), float(cfg.max_Ns) / j)
	return best


# Lightning's side discharge is a stagger, not a second puzzle answer.
# Dispatching another full AI.hit would kill a fresh Mana Leech on contact.
# Give the exact struck part its share of the charge and physical impulse.
# At most one surface fleck can leave a section, never its last cell.
static func discharge(spells, origin: Creature, start: Vector3, arc: Dictionary,
		spec: SpellSpec, speed: float, spell_id: int) -> void:
	var d = spells.director
	var other := arc.actor as Creature
	var part := arc.collider as VoxelPart
	if d.finished or not _live(other, d) or not is_instance_valid(part) or part.severed \
			or part.missing or not other.visual.cells.has(arc.cell):
		return
	var stop: Vector3 = arc.position
	var way := start.direction_to(stop)
	var pulse := HitEvent.new()
	pulse.school = "lightning"
	pulse.caster_id = d.wizard.slot
	pulse.spell_name = "bolt"
	pulse.kind = "push"
	pulse.time = d.clock
	pulse.point = stop
	pulse.part = arc.part
	pulse.normal = -way
	pulse.mass_kg = spec.mass_kg * float(arc.share)
	pulse.velocity = way * speed
	pulse.charge_e = spec.charge_e * float(arc.share)
	pulse.can_sever = false
	Knockback.on_hit(pulse, other, part, pulse.momentum(), stop, way)
	SpellHits.element_side(pulse, other, part, stop)
	if part.alive_count > 1 and int(other._remaining.get(arc.part, 0)) > 1:
		other.erase_cells([arc.cell], true, way, "lightning")
	if not d.yard.headless:
		Support._arc(spells, start, stop)
	spells.chained.emit(spell_id, origin, other, pulse)
