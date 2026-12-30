extends "res://scripts/duel/pairs/plate_arc.gd"
## The lightning hits now. A viewer who witnessed the entry, even its caster,
## sees the warning, then a single afterimage. No late gaze polling.
const ArcSight := preload("res://scripts/duel/pairs/arc_sight.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Optics := preload("res://scripts/duel/pairs/pair_contacts.gd")
var watched := {}
var lit := {}
var warnings := {}
var blooms := []
var shades := []


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not eligible(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.12,f.torso.global_position):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


# The caster can witness the light but remains ineligible for
# lightning damage, links, reveal marks and every other control.
func _witness(f: Fighter) -> bool:
	if f!=source:
		return eligible(f)
	return not retired and is_instance_valid(f) and f.alive and home.can_hit(f) and not DuelDodge.passing(f)


func _dimmed(a: Vector3) -> bool:
	if not a.is_finite():
		return false
	for q: Dictionary in shades:
		if float(q.end)>age and a.distance_to(q.at)<=float(q.r) and sees(a,q.at):
			return true
	return false


func shade(at: Vector3,r: float) -> void:
	if retired or not at.is_finite():
		return
	shades.append({"at":at,"r":r,"end":age+float(cfg.reveal_s)})
	for id: int in warnings.keys():
		var q: Dictionary = warnings[id]
		if _dimmed(q.at) or (is_instance_valid(q.f) and _dimmed(ArcSight.Sight.point(q.f))):
			warnings.erase(id)
			note("dimmed",id)
	for id: int in lit.keys():
		var q: Dictionary = lit[id]
		if _dimmed(q.at) or (is_instance_valid(q.f) and _dimmed(ArcSight.Sight.point(q.f))):
			Reveal.clear(self,q.f)
			lit.erase(id)
	blooms = blooms.filter(func(q):return not _dimmed(q.at))


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	var first := is_instance_valid(f) and not struck.has(f.get_instance_id())
	if not super(f,p,a,d,k,linked):
		return false
	if not first or _dimmed(a):
		return true
	blooms.append({"at":a,"born":age})
	for witness: Fighter in others()+[source]:
		if not _witness(witness) or (spec.form=="imbue" and witness!=f and witness!=source):
			continue
		var id := witness.get_instance_id()
		var from := ArcSight.Sight.point(witness)
		if not from.is_finite() or not sees(from,a) or _dimmed(from):
			continue
		if witness!=source and from.distance_to(a)<=float(cfg.reveal_m):
			Reveal.mark(self,witness)
			lit[id] = {"f":witness,"at":a,"end":age+float(cfg.reveal_s)}
			note("revealed",id)
			Optics.light(self,a,from,witness)
		if watched.has(id) or from.distance_to(a)>float(cfg.sight_m):
			continue
		var look := a
		if witness==f and not d.slide(UP).is_zero_approx():
			look = from-d.slide(UP).normalized()*0.41
		if not ArcSight.Sight.sees(self,witness,look) or DuelWard.covers(witness,a.direction_to(from)):
			continue
		watched[id] = true
		warnings[id] = {"f":witness,"at":a,"due":age+Tuning.f("combo.lt_light.delay_s")}
		note("seen",id)
	return true


func tick_images(_dt: float) -> void:
	shades = shades.filter(func(q):return age<float(q.end))
	for id: int in lit.keys():
		var q: Dictionary = lit[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f):
			Reveal.clear(self,q.f)
			lit.erase(id)
	blooms = blooms.filter(func(q):return age-float(q.born)<0.28)
	for id: int in warnings.keys():
		var q: Dictionary = warnings[id]
		if not is_instance_valid(q.f) or not _witness(q.f):
			warnings.erase(id)
			continue
		if age>=float(q.due):
			warnings.erase(id)
			if not ArcSight.close(self,q.f,float(cfg.blind_s)*Tuning.f("combo.payload_share"),q.f==source):
				note("escaped",id)


func lingering() -> bool:
	return not warnings.is_empty() or not lit.is_empty() or not blooms.is_empty()


func end_images() -> void:
	for q: Dictionary in lit.values():
		Reveal.clear(self,q.f)
	lit.clear()
	blooms.clear()
	warnings.clear()
	shades.clear()


func _exit_tree() -> void:
	end_images()
	super()


func paint(out: Array) -> void:
	if spec.form=="wall" and not retired:
		var lid_axis := flat_aim().cross(UP)
		var lid_t := 0.0 if quiet else age
		for focus_at: Vector3 in posts:
			var lens_mid := focus_at+UP*1.34
			var iris_lift := 0.205+0.035*sin(lid_t*3.6)
			for edge_sign: int in [-1,1]:
				var corner_pt := lens_mid+lid_axis*0.48*edge_sign
				Ink.line(out,corner_pt,lens_mid+UP*iris_lift,0.098,WHITE,1.05)
				Ink.line(out,corner_pt,lens_mid-UP*iris_lift,0.088,SKY,0.87)
			out.append(VoxelShape.cube(lens_mid,0.166,VIOLET,0.93))
	super(out)
	var lateral := flat_aim().cross(UP)
	for q: Dictionary in blooms:
		var a: Vector3 = q.at
		for i in 8:
			var spoke := UP.rotated(flat_aim(),TAU*i/8.0)
			Ink.line(out,a+spoke*0.13,a+spoke*(0.61 if i%2 else 0.44),0.055,WHITE if i%2 else SKY,1.12)
	for q: Dictionary in warnings.values():
		if not is_instance_valid(q.f):
			continue
		var a := ArcSight.Sight.point(q.f)
		if not a.is_finite():
			continue
		a += UP*0.39
		var u := 0.65 if quiet else clampf((float(q.due)-age)/Tuning.f("combo.lt_light.delay_s"),0.0,1.0)
		for side: int in [-1,1]:
			var tip := a+lateral*side*0.33
			Ink.line(out,tip,a+UP*u*0.16,0.04,WHITE,1.15)
			Ink.line(out,tip,a-UP*u*0.16,0.04,SKY,1.04)
		out.append(VoxelShape.cube(a,0.12,GOLD,1.04))
