extends "res://scripts/duel/pairs/marrow_guard.gd"
## Collision, hit points and the summon slot are real even without a
## renderer. The flower has a short crown. The Raise has a taller stem.
var height := 0.91


func _height(k: float) -> void:
	growth = k
	shape.size = Vector3(0.56,k*height,0.56)
	shell.position = UP*(shape.size.y*0.5+0.027)


func pose(out: Array,clock: float,_role: int) -> PackedVector3Array:
	var base := global_position
	var side := face.cross(UP)
	var crown := base+UP*growth*(height-0.23)+side*0.064*sin(clock*2.6)
	for s: float in [-1.0,1.0]:
		var joint := base.lerp(crown,0.48)+side*s*0.146*growth
		Anatomy.bone(out,base,joint,0.119*growth,pair.MOSS)
		Anatomy.bone(out,joint,crown,0.105*growth)
		for j in 4:
			var stem := base.lerp(joint,(j+1)*0.21)
			Anatomy.bone(out,stem,stem+growth*(side*s*0.26+UP*0.18),0.093*growth,pair.MOSS)
	pair.head(out,crown,1.14*growth,0.17+curl*0.81,pair.PETAL,true)
	return PackedVector3Array()
