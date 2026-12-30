extends "res://scripts/duel/pairs/late_bloom.gd"
## The drawn hint can be wrong here. A real living body carries
## the bounded Life response, including its native ward and costs.
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
var grabber := 0
var closed := {}


func step(dt: float) -> void:
	super(dt)
	if retired or spec.form!="imbue" or not is_instance_valid(source) or not source.alive or not is_instance_valid(actor) or actor.retired:
		return
	if not is_instance_valid(source.grabbed_by) or not source.grabbed_by is Fighter:
		grabber = 0
		return
	var latcher: Fighter = source.grabbed_by
	if grabber==latcher.get_instance_id() or not latcher.alive or not preload("res://scripts/duel/pairs/sight_garden.gd").still_opposed(source,latcher):
		return
	grabber = latcher.get_instance_id()
	if coat<=0.0 or not is_instance_valid(latcher.torso) or not sees(source.torso.global_position,latcher.torso.global_position):
		return
	for p: VoxelPart in Stitch.wounds(source):
		if p.fighter!=source or p.missing or p.severed or p.has_meta(&"rime_stump") or p.has_meta(&"cocoon_dry") or closed.has(p.get_instance_id()):
			continue
		if ticket.blood and p==casting_arm():
			continue
		if Stitch.close(p):
			closed[p.get_instance_id()] = true
			note("grab_stitch",p)
			cue("palm_runes_seal",p.global_position)
			break


func _marks(out: Array) -> void:
	if spec.form=="beam" and is_instance_valid(actor) and "jet" in actor and actor.jet is Dictionary and not actor.jet.is_empty() and actor.held>=0.0:
		var filament: Dictionary = actor.jet
		var ray_start: Vector3 = filament.from
		var ray_end: Vector3 = filament.to
		var ray_segments := clampi(ceili(ray_start.distance_to(ray_end)/0.072),1,288)
		var ray_scroll := 0.0 if quiet else age*4.82
		for ray_i: int in ray_segments:
			var ray_u := (ray_i+0.5)/ray_segments
			var ray_lit := fposmod(ray_u*5.0-ray_scroll,1.0)<0.18
			out.append(VoxelShape.cube(ray_start.lerp(ray_end,ray_u),0.092+(0.017 if ray_lit else 0.0),Color("fffaf0") if ray_lit else Color("fed082"),1.37 if ray_lit else 0.96))
	if retired or ticket.is_empty():
		return
	var t := 0.0 if quiet else age
	var flights := _flight_buds()
	var spread := clampf(age/float(cfg.settle_s),0.0,1.0)
	var side := flat_aim().cross(UP)
	for i: int in ticket.tickets.size():
		var card: Dictionary = ticket.tickets[i]
		var roll_ink := Die.color(card.hint).lerp(Die.color(card.id),spread)
		if age<float(cfg.mark_s):
			var a: Vector3 = ev.tip+side*0.42*(i-0.5*(ticket.tickets.size()-1))
			_flower(out,a,roll_ink,spread,true,i*1.44)
		if card.has("patient") and age<float(cfg.mark_s):
			for f: Fighter in others():
				if is_instance_valid(f) and f.alive and f.get_instance_id()==card.patient and Stitch.friendly(self,f):
					_flower(out,f.torso.global_position+UP*0.55,roll_ink,spread,true,i*1.31)
	for p: SolidPieces.Piece in flights:
		var a := p.pos
		var d := p.vel.normalized()
		for j in 3:
			var root := a-d*0.16*j
			var n := side*cos(t*7.22+j*2.09)+UP*sin(t*7.22+j*2.09)
			Etch.line(out,root,root+n*0.17-d*0.074,0.071,Petals if j%2 else PINK,1.06)
