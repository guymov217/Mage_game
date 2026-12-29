extends "res://tests/aperture_kit.gd"
const ShadeProbe := preload("res://scripts/duel/pairs/dark_plot.gd")
const CloakLamp := preload("res://scripts/duel/pairs/snuffer_lamps.gd")


func dim_hall(court: Courtyard) -> void:
	for lamp: Light3D in CloakLamp.fixtures(court):
		lamp.visible = false


func hand_lamp(court: Courtyard,at: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = "NorthStudyLantern"
	court.add_child(lamp)
	lamp.global_position = at
	lamp.omni_range = 6.2
	lamp.light_energy = 3.1
	return lamp


func cold_arm(m: DuelMatch,at: Vector3) -> VoxelPart:
	var f := m.wizard(1).f
	var p: VoxelPart = f.by_name.forearmL
	var keep := PackedInt32Array()
	for i: int in p.fx.size():
		if p.alive[i] and p.fy[i]<=3:
			keep.append(i)
	f.sever(p,{"removed":[],"severed":[]},keep,true)
	p.freeze = true
	p.global_position = at + UP*0.26
	return p
