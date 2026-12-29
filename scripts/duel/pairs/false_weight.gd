extends "res://scripts/duel/pairs/hand_bluff.gd"
## Light and the object's actual sound give away the lie. A reveal
## changes neither the trajectory nor the owned piece.


func detail(out: Array,t: float) -> void:
	var axis := flat_aim().cross(UP)
	if not hidden_skin and stand.is_finite():
		if spec.form=="wall":
			for i: int in [-2,-1,1,2]:
				_chunk(out,stand+axis*i*0.62+UP*(0.78+0.103*sin(t*4.72+i)),flat_aim(),true,true)
		elif spec.form=="raise":
			for i: int in [-1,1]:
				for j in 9:
					var x := 0.71 if j<7 else 0.68-0.24*(j-7)
					var point := stand+axis*i*x+UP*(0.127+j*0.224)
					out.append(VoxelShape.cube(point,0.244,Hand.WICK if j%3 else Hand.LILAC,0.49))
			out.append(VoxelShape.cube(stand+UP*1.95,0.29,Hand.HOT,0.93))
	if coat>0.0 and not held_item.is_empty():
		var at := source.torso.global_position+Vector3.RIGHT.rotated(UP,t*2.91)*0.48+UP*0.178
		if hidden_skin:
			_chunk(out,at,flat_aim(),bool(held_item.heavy),false)
		else:
			for i in 8:
				var stem := at+(axis+UP)*i*0.033
				out.append(VoxelShape.cube(stem,0.051,Hand.HOT,0.92))
				out.append(VoxelShape.cube(stem+axis*0.062,0.073,Hand.LILAC,0.78))
