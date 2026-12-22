extends RefCounted
## Master Atlas Hall. Each sign uses the same stone, orbit and spot
## as its attack. Reuse the arena's single mesh between lane warnings.
const SKY := Color("96dfff")
const DUST := Color("c691ff")
const WHITE := Color("ffefcd")


static func busy(a: Creature) -> bool:
	if a.moves and a.moves.busy():
		return true
	var snake := a.brain as RuneSnakeBrain
	return snake != null and (snake.litany_left>0 or snake.until("frozen") or snake.until("stunned"))


static func cells(d: CreatureDirector) -> Array:
	var out := []
	var right := d.yard.magister.flat_right()
	for a: Creature in d.active:
		if not a.moves or not a.moves.busy():
			continue
		if a.brain is RuneSnakeBrain:
			_runes(out,a.brain,right)
		elif a.brain is StarGrainBrain:
			_star(out,a.brain,right)
	return out


static func _runes(out: Array, b: RuneSnakeBrain, right: Vector3) -> void:
	var a := b.c
	for note: Dictionary in b.score:
		var i := int(note.index)
		var part := "stone_" + String(RuneSnakeBrain.LINKS[i])
		if not a.active_part(part):
			continue
		var from := a.part_target(part)
		var at: Vector3 = note.at
		var color := Wizard.school_color(RuneSnakeBrain.LINKS[i])
		var line: PackedVector2Array = note.line
		var high := a.pos()+Vector3.UP*1.18+right*float(note.slot)*0.85
		for j in 31:
			var uv := line[roundi(j*(line.size()-1)/30.0)]-Vector2.ONE*0.5
			var point := high+(right*uv.x+Vector3.DOWN*uv.y)*0.58
			out.append(VoxelShape.cube(point,0.074,color,1.05,0))
		out.append(VoxelShape.cube(from,0.18,color,1.2,0))
		for j in range(1,13):
			out.append(VoxelShape.cube(from.lerp(at,j/13.0),0.061,color,0.83,0))


static func _star(out: Array, b: StarGrainBrain, right: Vector3) -> void:
	var a := b.c
	var move := a.moves.cur
	if move.id=="tug" and (move.phase=="tell" or b.pulling):
		var tip := b.hand()
		var t := 1.0 - a.telegraph/maxf(0.01,a.moves.telegraph_of("tug"))
		for i in range(1,1+clampi(ceili(t*28),1,28)):
			var u := i/29.0
			var p := a.pos().lerp(tip,u)+right*sin(i*2.7-a.age*8.0)*0.065
			out.append(VoxelShape.cube(p,0.072,DUST if i%4 else WHITE,1.1,0))
	elif move.id=="moon_sling" and move.phase=="tell" and b.aim_at.is_finite() and a.active_part(b.orbit_id):
		var from := a.part_target(b.orbit_id)
		var axis := b.aim_at-from
		var flight := axis.slide(Vector3.UP).length()/b.specf("attacks.moon_sling.push.speed_mps",14.0)
		var arc := 0.5*absf(SolidPieces.rf("fly.gravity"))*flight*flight
		for i in 22:
			var t := i/22.0
			var p := from+axis*t+Vector3.UP*arc*t*(1.0-t)
			out.append(VoxelShape.cube(p,0.18 if i==0 else 0.076,SKY if i%4 else WHITE,0.93,0))
