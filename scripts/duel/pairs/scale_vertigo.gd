extends "res://scripts/duel/pairs/waxing_flight.gd"
## The carrier hits even when unseen. Only its accepted, visible contact
## can own a range correction on the receiver's next ground releases.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Glass := preload("res://scripts/duel/pairs/scale_vertigo_art.gd")
const OWNER := &"scale_vertigo"
var viewer: Fighter
var wound: HitEvent
var until_s := 0.0
var site := Vector3.INF


func start() -> void:
	super()
	court.hits.landed.connect(_later_hit)
	cue("prism_ray" if spec.form == "beam" else "snow_glint",ev.tip)


func _sweep(q: Dictionary) -> void:
	site = q.at + UP * (1.35 if spec.form == "raise" else 0.88)
	super(q)
	site = Vector3.INF


func _visible_to(f: Fighter, at: Vector3) -> bool:
	return Sight.sees(self,f,at) and not home.blinded(f) and not home.obscures(Sight.point(f),at)


func _impact(f: Fighter, p: VoxelPart, point: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or f.is_queued_for_deletion() or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter != f or p.severed or p.missing:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,point,"size"):
		return false
	var view := site
	if spec.form == "imbue":
		view = source.torso.global_position
	elif live_edge:
		view = point - d * minf(0.85,reached_m)
	var seen := _visible_to(f,view)
	var power := frac * load_k(level)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,point,d,budget * power * float(cfg.impact),"size")
	if h == null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m) * sqrt(power))
	_watch_section(h,f,p,cells,{"at":point,"d":d,"power":power,"level":level,"view":view,"seen":seen})
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		if _accepted_section(q) == null or q.f.is_queued_for_deletion() or not home.live():
			continue
		var f: Fighter = q.f
		var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps) * sqrt(q.power))
		pay_off(f,q.d,push / maxf(0.1,Tuning.f("knockback.gain_hit")),DrawGauge.pay("size"),"size")
		pops.append({"at":q.at,"k":q.level,"born":age})
		cue("prism_split",q.at)
		note("pressure",f.get_instance_id())
		note("scale_hit",q.level)
		if spec.form == "imbue":
			note("returned",f.get_instance_id())
		if not q.seen or not _visible_to(f,q.view):
			note("averted",f.get_instance_id())
			continue
		# Creatures have no ground-placement hand. Leave their natural
		# mass/guard reaction intact, without substituting a stun.
		if f is Creature or f.has_meta(OWNER) or not used.is_empty():
			continue
		var span := float(cfg.span_s) * Tuning.f("combo.payload_share")
		if spec.form == "rune":
			span = minf(span,Tuning.f("rune.control_max_s"))
		span = control(f,span)
		if span > 0.0:
			viewer = f
			wound = q.h
			until_s = age + span
			f.set_meta(OWNER,self)
			note("distorted",span)


func _active() -> bool:
	if retired or age >= until_s or not is_instance_valid(viewer) or viewer.is_queued_for_deletion():
		return false
	return viewer.has_meta(OWNER) and viewer.get_meta(OWNER) == self and home.live() and eligible(viewer) and is_instance_valid(Sight.brow(viewer))


func adjust_placement(event: CastEvent) -> void:
	if not _active() or not is_instance_valid(event.caster) or event.caster.f != viewer or event.has_meta(OWNER):
		return
	var s := event.spec
	if event.stroke == null or s.backfire or not home.room.paid(event):
		return
	# Only the ordered Gravity drops use Bolt as a ground marker.
	var drop: bool = s.subject == "gravity" and s.form == "bolt" and not home.row_of(event).is_empty()
	if not drop and s.form not in ["wall","raise","rune"]:
		return
	var start := viewer.torso.global_position
	var k := Tuning.f("combo.vertigo.range_mult")
	var mark := event.lock_point
	if not mark.is_finite():
		return
	var shift := (mark-start).slide(UP) * ((1.0/k if reverse else k)-1.0)
	var dest := ground(mark + shift)
	if dest.is_finite() and sees(event.tip,dest+UP*0.12):
		event.set_meta(OWNER,mark)
		event.lock_point = dest
		note("placement",dest)


func _later_hit(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if wound == null or h == wound or f != viewer or not is_instance_valid(p) or p.fighter != f or h.momentum() <= 0.0 or result.is_empty():
		return
	for key in ["blocked","stopped","stone","cocoon","clot"]:
		if result.get(key,false):
			return
	_clear("hit")


func _clear(reason: String) -> void:
	if is_instance_valid(viewer) and viewer.has_meta(OWNER) and viewer.get_meta(OWNER) == self:
		if not retired and is_instance_valid(viewer.head):
			pops.append({"at":viewer.head.global_position+UP*0.34,"k":0.66,"born":age})
		viewer.remove_meta(OWNER)
		note("cleared_by",reason)
	viewer = null
	wound = null


func lit_segment(_a: Vector3, _b: Vector3, _width: float, skin: Fighter) -> void:
	if skin != null and skin == viewer:
		_clear("light")


func felt(school: String, at: Vector3, r: float, energy: float, start_: Vector3) -> void:
	super(school,at,r,energy,start_)
	if school == "light" and is_instance_valid(viewer) and (at.distance_to(Sight.point(viewer)) <= r+0.26 or at.distance_to(viewer.torso.global_position) <= r+0.44):
		_clear("light")


func upkeep(_dt: float) -> void:
	if wound != null and not _active():
		_clear("expired")
	if coat <= 0.0 or age < sample_due or not is_instance_valid(source):
		return
	sample_due = age + float(cfg.read_s)
	var at := source.torso.global_position
	for f: Fighter in others():
		if eligible(f) and flat_gap(f,at) <= float(cfg.coat_m) and _visible_to(f,at):
			var p := brushes(f,at,float(cfg.coat_m))
			if is_instance_valid(p) and sees(at,p.global_position):
				level = mantle_k
				if _impact(f,p,p.global_position,p.global_position-at,0.86,false):
					coat = 0.0
					note("shed")
					break


func extra() -> bool:
	return wound != null


func stop_all() -> void:
	_clear("retired")
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_later_hit):
		court.hits.landed.disconnect(_later_hit)


func release_look() -> Dictionary:
	return Glass.release()


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return Glass.flight(lens.k,0.0 if quiet else t)


func paint(out: Array) -> void:
	Glass.show(self,out)
