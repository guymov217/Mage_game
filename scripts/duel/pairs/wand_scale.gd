extends "res://scripts/duel/pairs/psychic_gaze.gd"
## The gaze reserves a brow hit. Only the matching receipt can load a grip.
const Measure := preload("res://scripts/duel/pairs/measure_body.gd")
const GripScale := preload("res://scripts/duel/pairs/wand_scale_grip.gd")
const Art := preload("res://scripts/duel/pairs/wand_scale_art.gd")
var small := false
var pending := Measure.Contacts.new()
var grips := {}
var _receipt := {}


func start() -> void:
	small = ev.result.glyphs.size() > 1 and ev.result.glyphs[1].polarity == RecognitionResult.Polarity.REVERSED
	court.hits.landed.connect(_landed)
	super()


func eligible(f: Fighter) -> bool:
	return not retired and home.live() and Measure.hostile(self, f) and not f.is_queued_for_deletion() and home.can_hit(f) and court.is_ancestor_of(f)


func _strike_eye(f: Fighter) -> bool:
	return eligible(f) and super(f)


func imbue() -> void:
	# This mantle is a melee staff, not a retaliatory gaze.
	_fit(source, true)
	if not grips.is_empty():
		coat = minf(float(cfg.span_s), spec.duration_s)


func _wizard(f: Fighter) -> Wizard:
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f:
			return w
	return null


func blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, impulse: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, impulse, school, kind, heat)
	if h != null:
		var w := _wizard(f)
		_receipt = {"rod":w.held_wand() if w != null else null}
		var cells: int = f.visual.cell_count() if f is Creature and trial_id <= 0 else 0
		pending.watch(h, f, part, cells, self, _receipt)
	return h


func pay_off(_f: Fighter, way: Vector3, dv: float, look: Dictionary, school: String) -> Payoff:
	_receipt.merge({"way":way, "dv":dv, "look":look, "school":school})
	return null


func _landed(h: HitEvent, f: Fighter, part: VoxelPart, result: Dictionary) -> void:
	pending.read(h, f, part, result)


func _fit(f: Fighter, own: bool) -> void:
	if f.has_meta(&"aq_wand_scale") or f.torso.freeze:
		return
	var w := _wizard(f)
	if not f is Creature and (w == null or not is_instance_valid(w.held_wand()) or w.held_wand().holder != f):
		return
	var span := minf(float(cfg.span_s), Tuning.f("rune.control_max_s"))
	if own:
		span = minf(span, spec.duration_s)
	else:
		if home.room.yields(f) <= 0.0 or Knockback.guarded(f) or (f is Creature and f.reactor().guarded()):
			return
		span *= clampf(home.room.dazes(f), 0.0, 1.0)
		if span <= float(cfg.rise_s) or not RuneTrap.claim_control(f, span):
			return
	var grip := GripScale.new()
	grip.begin(self, f, w, span, small and not own)
	grips[f.get_instance_id()] = grip
	note("staff" if not grip.tiny else "twig", f.get_instance_id())
	cue("bubble_out" if grip.tiny else "orb_seat", f.torso.global_position)


func gazed(f: Fighter, _p: VoxelPart, _at: Vector3, first: bool) -> void:
	if not first and grips.has(f.get_instance_id()):
		grips[f.get_instance_id()].seen = age


func work(dt: float) -> void:
	if retired:
		return
	if not home.live() or not is_instance_valid(source) or not source.alive or source.is_queued_for_deletion():
		retire()
		return
	if spec.form != "imbue":
		super(dt)
	for q: Dictionary in pending.take(self):
		if not eligible(q.f) or q.p.freeze or q.p.is_queued_for_deletion() or blocked.has(q.f.get_instance_id()):
			continue
		var w := _wizard(q.f)
		if not q.f is Creature and (not is_instance_valid(q.rod) or not is_instance_valid(w) or w.held_wand() != q.rod):
			continue
		super.pay_off(q.f, q.way, q.dv, q.look, q.school)
		if eligible(q.f):
			_fit(q.f, false)
	for id: int in grips.keys():
		var g: GripScale = grips[id]
		if not g.live(self) or (g.f != source and not eligible(g.f)):
			_release(id)
		else:
			g.advance(self, dt)


func _release(id: int) -> void:
	if spec.form == "imbue":
		coat = 0.0
	grips[id].restore()
	grips.erase(id)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school not in ["size", "light"] or retired:
		return
	for id: int in grips.keys():
		var g: GripScale = grips[id]
		if g.live(self) and g.touches(at, r) and sees(at, g.anchor()):
			_release(id)
			note("restored", id)
			cue("snow_glint", at)


func busy() -> bool:
	return super() or not pending.waiting.is_empty() or not grips.is_empty()


func _clear() -> void:
	for id: int in grips.keys():
		_release(id)
	pending.waiting.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_landed):
		court.hits.landed.disconnect(_landed)


func retire() -> void:
	_clear()
	super()


func _exit_tree() -> void:
	_clear()
	super()


func core() -> Color:
	return Art.GOLD


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	Art.notches(out, Vector3.ZERO, Vector3.RIGHT, UP, 0.51, t, small)
	return out


func paint(out: Array) -> void:
	super(out)
	Art.paint(self, out)
