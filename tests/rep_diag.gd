extends "res://tests/hint_hand.gd"
func _ready() -> void:
	var d := await _open("pot_heart",6)
	_calm(d)
	await _steps(0.3)
	var f = d.wizard.f
	for p: VoxelPart in f.parts:
		if not p.fine.has("code") or not (p.fine.d as Dictionary).has("k"): continue
		FineBody._fill_maps.clear()
		var a := Time.get_ticks_usec(); FineBody._fill_map(p); a = Time.get_ticks_usec()-a
		print("REP map ",p.part_name," ",p.fx.size()," us ",a)
	var t: VoxelPart = f.torso
	for k in 5:
		var hit := PackedInt32Array()
		var at: Vector3 = t.local_positions()[[3000,300,1700,2500,900][k]]
		for i in t.voxels_within(at,0.05):
			if t.alive[i] == 1: hit.append(i)
		for i in hit: t.alive[i] = 0
		var a := Time.get_ticks_usec(); FineBody._fill(t,hit,false); a = Time.get_ticks_usec()-a
		var b := Time.get_ticks_usec(); FineBody.shown(t,hit,false); b = Time.get_ticks_usec()-b
		print("REP blow ",hit.size()," fill us ",a," all the rest of shown ",b," fill ",t.fine.fill.size())
	get_tree().quit()
