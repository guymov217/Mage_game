extends "res://scripts/duel/pairs/mass_front.gd"
## A fired rock has just one swept contact. Any later rolling or building
## uses the remaining stone, never the attack budget for a second strike.
const Rock := preload("res://scripts/duel/pairs/seam_stone_art.gd")
var wall_claim: SpellFx
var terrain_used := false


func wall_slot() -> bool:
	if not terrain_used:
		terrain_used = true
		wall_claim = SpellFx.new()
		wall_claim.name = "StoneCover"
		add_child(wall_claim)
		var spells := court.get_node_or_null("DuelSpells") as DuelSpells
		if is_instance_valid(spells):
			spells._track_wall(ev.slot,wall_claim)
	return is_instance_valid(wall_claim) and not wall_claim.done and not wall_claim.is_queued_for_deletion()


func _send(dir: Vector3, part: float) -> void:
	if distance_body:
		var n := thrown.size()
		super(dir,part)
		if thrown.size() > n:
			var shot: SolidPieces.Piece = thrown.back()
			shot.mat = "stone_chunk"
			shot.cls = "stone"
			shot.energy = false
		return
	var p := throw_body("earth", budget*part, _arrive, _picture.bind({"k":1.0}), ev.tip, dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.kind = "blunt"
		p.g = 0.0
		p.g_after = 0.0
		p.radius = float(cfg.radius_m)
		p.clash_r = p.radius + 0.018
		p.size_m = p.radius*2.0
		p.half = Vector3.ZERO
		note("launched",p.id)


func _size(p: SolidPieces.Piece) -> void:
	if distance_body:
		super(p)


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.state != SolidPieces.FLY or not _original_body(p) or p.pos.distance_to(at)>r+p.radius or p.has_meta(&"course_wind"):
			continue
		if not sees(p.pos,at):
			continue
		var side := 1.0 if p.vel.cross(at-p.pos).y <= 0.0 else -1.0
		p.vel = p.vel.rotated(UP,side*0.99)*0.74
		p.set_meta(&"course_wind", true)
		note("wind",p.id)


func release_look() -> Dictionary:
	var ink := Rock.palette(spec.subject=="earth")
	return {"chunks":ink,"sparks":[ink[2],ink[3]],"light":ink[2],"n":14}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return Rock.shot(lens.k,0.0 if quiet else t,not distance_body)


func flare(at: Vector3, k: float) -> void:
	if pops.size()<7:
		pops.append({"at":at,"k":k,"born":age})
	splash(at,UP,8,1.89,0.051,Rock.palette(not distance_body),0.45)
	if not told.has("snap"):
		note("snap",at)
		cue("stone_burst",at)


func paint(out: Array) -> void:
	Rock.draw(self,out)
	details(out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in marks + fields + pops:
		lights.append({"at":q.at+UP*0.33,"e":0.83,"r":1.7,"c":Rock.ROSE if not distance_body else Rock.AMBER})
		if lights.size() == 2:
			break
	return lights
