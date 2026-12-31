extends RefCounted
## A short, yard-local recording at the recorder's cadence. DuelReplay does
## not record loose bone pieces, creatures or story rooms. Use only ids
## and positions so nothing on this tape keeps dead actors alive.
const Bodies := preload("res://scripts/duel/pairs/growth.gd")
const KEY := &"grave_tape"
var clock := 0.0
var due := 0.0
var step_s := 1.0 / maxf(1.0,Tuning.f("duel.replay_hz"))
var keep_s := Tuning.f("combo.tracker.lag_s")+0.21
var footprints := {}
var drops := {}


static func record(home: Node,dt: float) -> void:
	if not home.has_meta(KEY):
		for pen: Caster in home.room.hands():
			if is_instance_valid(pen) and ("star" in pen.symbols or "question" in pen.symbols or "two_bars" in pen.symbols) and "hourglass" in pen.symbols:
				home.set_meta(KEY,new())
				break
	if home.has_meta(KEY) and home.live():
		home.get_meta(KEY).sample(home,dt)


func sample(home: Node,dt: float) -> void:
	clock += dt
	if clock+0.000001<due:
		return
	due = maxf(due+step_s,clock)
	var present := {}
	var remains := {}
	var fighters := Bodies.bodies()
	var director := home.court.get_node_or_null("CreatureDirector") as CreatureDirector
	if director!=null:
		for f: Creature in director.fallen:
			if is_instance_valid(f) and f not in fighters:
				fighters.append(f)
	for f: Fighter in fighters:
		if not is_instance_valid(f) or not is_instance_valid(f.torso) or not home.court.is_ancestor_of(f.torso):
			continue
		if f.alive:
			var id := f.get_instance_id()
			present[id] = true
			var rows: Array = footprints.get(id,[])
			rows.append({"t":clock,"at":f.torso.global_position,"feet":not f.in_air() and f.state=="stand","yaw":f.yaw})
			while not rows.is_empty() and float(rows[0].t)<clock-keep_s:
				rows.pop_front()
			footprints[id] = rows
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and part.is_inside_tree() and not part.missing and (part.severed or (not f.alive and part==f.torso)):
				_fall(remains,part.get_instance_id(),part.global_position)
	for piece: SolidPieces.Piece in home.court.solid.pieces:
		if piece.cls=="bone" and piece.state!=SolidPieces.GONE:
			_fall(remains,piece.get_instance_id(),piece.pos)
	for id: int in footprints.keys():
		if not present.has(id):
			footprints.erase(id)
	for id: int in drops.keys():
		if not remains.has(id):
			drops.erase(id)


func _fall(present: Dictionary,id: int,at: Vector3) -> void:
	present[id] = true
	var points: Array = drops.get(id,[])
	# Keep the last real fall even if the piece has been at rest for ages.
	if not points.is_empty():
		var gap := at.distance_to(points[-1])
		if gap<0.009:
			return
		if gap>1.85:
			points.clear()
	points.append(at)
	if points.size()>90:
		points.pop_front()
	drops[id] = points


func behind(id: int,lag: float) -> Vector3:
	var rows: Array = footprints.get(id,[])
	var sample_at := clock-lag
	if rows.is_empty() or sample_at+0.000001<float(rows[0].t):
		return Vector3.INF
	for j in range(1,rows.size()):
		var after: Dictionary = rows[j]
		if float(after.t)<sample_at:
			continue
		var before: Dictionary = rows[j-1]
		var a: Vector3 = before.at
		var b: Vector3 = after.at
		# A warp is a discontinuity, never a shortcut through a wall.
		if a.distance_to(b)>1.42:
			return Vector3.INF
		return a.lerp(b,clampf((sample_at-float(before.t))/maxf(0.00001,float(after.t)-float(before.t)),0.0,1.0))
	return rows[-1].at


func reversal(id: int,at: Vector3) -> Array:
	var points: Array = drops.get(id,[])
	var path := [at]
	for j in range(points.size()-1,-1,-1):
		var d := at.distance_to(points[j])
		if d>1.85:
			break
		if d>0.008:
			path.append(points[j])
			at = points[j]
	return path
