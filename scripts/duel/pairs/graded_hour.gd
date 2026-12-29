extends "res://scripts/duel/pairs/hour_field.gd"
## Only this clock has a continuous slope. Sweep crossing samples
## the nearest point, not the start position of a fast projectile.
func rate(at: Vector3,projectile := false) -> float:
	var slow := 1.0
	for z: Dictionary in zones:
		if projectile or not z.shots:
			slow = minf(slow,float(cast.clock_grade(z,at)))
	return slow


func path_rate(a: Vector3,b: Vector3,projectile: bool) -> float:
	if a.is_equal_approx(b):
		return rate(a,projectile)
	var slow := 1.0
	for z: Dictionary in zones:
		if projectile or not z.shots:
			var pt := Geometry3D.get_closest_point_to_segment(z.a,a,b)
			slow = minf(slow,float(cast.clock_grade(z,pt)))
	return slow
