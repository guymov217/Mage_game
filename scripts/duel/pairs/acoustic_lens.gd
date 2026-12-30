extends RefCounted
## Position-only filtering of world voices. Every pass starts at the real
## emitter, never yesterday's reflected location. Music and UI stay outside.
const GROUP := &"ord_audio_veil"


static func closest(q: Dictionary, at: Vector3) -> Vector3:
	if not q.has("b") or (q.b as Vector3).is_equal_approx(q.at):
		return q.at
	return Geometry3D.get_closest_point_to_segment(at, q.at, q.b)


static func live(c: Node, q: Dictionary) -> bool:
	if c.retired or c.age < float(q.get("armed",0.0)) or c.age >= float(q.end):
		return false
	if q.has("host"):
		if c.coat <= 0.0 or not is_instance_valid(q.host) or not q.host.alive or not is_instance_valid(q.host.torso):
			return false
		q.at = q.host.torso.global_position
	return true


static func mix(court: Node, from: Vector3, ear: Vector3, camera: Vector3, ev := "", who := "", listener: Fighter = null) -> Dictionary:
	var out := {"at":from, "muted":false, "mirrored":false}
	for c: Node in court.get_tree().get_nodes_in_group(GROUP):
		if c.court != court or c.retired:
			continue
		if c.has_method(&"hearing_side"):
			var pan := 0 if listener==null else int(c.hearing_side(listener))
			if pan==2:
				return {"at":from,"muted":true,"mirrored":false}
			if pan!=0 and not out.has("side"):
				out["side"] = pan
			continue
		if c.has_method(&"deafens"):
			if listener!=null and c.deafens(listener):
				return {"at":from,"muted":true,"mirrored":false}
			continue
		for q: Dictionary in c.clouds:
			if not live(c,q):
				continue
			var origin := closest(q,from)
			var heard := closest(q,ear)
			var r := float(q.r)
			var emits := origin.distance_to(from) <= r
			var receives := heard.distance_to(ear) <= r
			if q.has("host"):
				if ev not in ["world.step","voice.breath_in","voice.release_breath"] and not ev.begins_with("cast.") and not ev.begins_with("voice.mumble") and not ev.begins_with("wand."):
					continue
				if who != "" and q.label != "":
					emits = who == q.label or (ev == "world.step" and who in [q.label+"L",q.label+"R"])
				receives = false
			if q.hush:
				if emits or receives:
					return {"at":from,"muted":true,"mirrored":false}
			elif emits != receives and not out.mirrored:
				# For an outside listener the far rim is an impostor
				# source. The inside listener hears left as right.
				if receives:
					out.at = camera + (ear-from)
				else:
					var normal := ear.direction_to(origin)
					if normal.is_zero_approx():
						normal = camera.direction_to(origin)
					out.at = origin + normal*r
				out.mirrored = true
	return out


static func once(p: AudioStreamPlayer3D) -> void:
	route(p,p.global_position,p.volume_db)


static func route(p: AudioStreamPlayer3D, from: Vector3, db: float, ev := "", who := "") -> void:
	if not p.is_inside_tree():
		return
	if not p.global_position.is_equal_approx(from):
		p.global_position = from
	if not is_equal_approx(p.volume_db,db):
		p.volume_db = db
	if p.bus == &"Music" or p.get_tree().get_first_node_in_group(GROUP) == null:
		return
	var camera := p.get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	for c: Node in p.get_tree().get_nodes_in_group(GROUP):
		if c.retired or not is_instance_valid(c.court) or c.get_world_3d() != camera.get_world_3d():
			continue
		var ear := camera.global_position
		if camera is MagisterCam and is_instance_valid(camera.wizard) and is_instance_valid(camera.wizard.f) and is_instance_valid(camera.wizard.f.head):
			ear = camera.wizard.f.head.global_position
		var listener: Fighter = camera.wizard.f if camera is MagisterCam and is_instance_valid(camera.wizard) else null
		var routed := mix(c.court,from,ear,camera.global_position,ev,who,listener)
		if routed.mirrored:
			p.global_position = routed.at
		if routed.muted:
			p.volume_db = -100.0
		elif routed.has("side"):
			p.global_position = better_ear(p.global_position,camera.global_position,camera.global_basis.x,int(routed.side))
		break


# Move a world voice laterally at the same listener distance. Each voice
# starts again from its real emitter on the next mix. Music is not routed.
static func better_ear(at: Vector3,eye: Vector3,right: Vector3,side: int) -> Vector3:
	if side not in [-1,1] or right.is_zero_approx():
		return at
	return eye+right.normalized()*(maxf(at.distance_to(eye),0.01)*side)


static func label(c: Node) -> String:
	for w: Wizard in c.court.wizards:
		if is_instance_valid(w) and w.f == c.source:
			return String(w.name)
	return ""
