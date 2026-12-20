extends RefCounted
## A dash kicks stone dust back along the line that the feet leave.


static func dust(w: Wizard, dir: Vector3) -> void:
	var d := VfxDirector.current
	if DisplayServer.get_name() == "headless" or not is_instance_valid(d) or not is_instance_valid(w.f.torso):
		return
	var p := w.f.torso.global_position - Vector3.UP * w.f.torso_y * w.f.S
	var n := int(VfxData.dict("vfx.chip_dust").amount)
	d.chip_dust(p, (Vector3.UP - dir).normalized(), n, VfxData.col("vfx.ward.color"), "")
