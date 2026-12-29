extends RefCounted
## Contact silhouettes are drawn into SchoolImpact's existing triangle stream.
## Geometry only. The hand rises on the first pull. The cage closes after
## DoubleForce's brief wind-up and lets the target remain visible between ribs.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BONE := Color("f2ecc9")
const SHADE := Color("49756c")
const DEEP := Color("102e33")
const JADE := Color("65ffb4")


static func reduced(owner_: Node) -> bool:
	var root := owner_
	while is_instance_valid(root):
		# Rune geometry also runs outside a game tree, without the Save autoload.
		# Ask the scene for its preference without importing Courtyard here.
		if root.has_method(&"prefers_reduced_motion"):
			return bool(root.call(&"prefers_reduced_motion"))
		root = root.get_parent()
	return false


static func _bone(fx, a: Vector3, b: Vector3, w: float, shade: Color, edge: Color) -> void:
	fx._line(a, b, w, shade)
	var axis := (b - a).cross(Z).normalized()
	var ridge := axis * w * 0.15 + Z * 0.003
	fx._line(a + ridge, b + ridge, w * 0.52, edge)


static func hand(fx, t: float, ink: Color, hot: Color) -> void:
	var rise := smoothstep(0.0, 0.25, t)
	var hook := smoothstep(0.18, 0.43, t)
	var sink := smoothstep(0.61, 0.99, t)
	var wrist := Vector3(-0.07 + 0.09 * hook, 0.08 + 0.22 * rise - 0.15 * sink, 0.07)
	var palm := wrist + Y * 0.18 + Z * (0.046 - 0.14 * hook)
	for sign_: float in [-1.0, 1.0]:
		var root := X * sign_ * 0.11
		_bone(fx, root, wrist + X * sign_ * 0.057, 0.087, SHADE, BONE)
		fx._facet(wrist + X * sign_ * 0.057, Vector3(0.064, 0.055, 0.057), BONE)
		# Earth tears open along two short cracks at the contact.
		var heel := X * 0.29 * sign_ + Z * 0.075
		_bone(fx, root, heel, 0.048, DEEP, ink)
		_bone(fx, heel, X * 0.53 * sign_ - Z * 0.18, 0.026, SHADE, JADE)
	# Four articulated fingers, unequal links and an opposed thumb.
	for i in 5:
		var side := (float(i) - 1.5) * 0.135
		var length_ := 0.42 - 0.053 * absf(i - 1.0) - (0.05 if i == 3 else 0.0)
		var curl := smoothstep(0.14 + i * 0.025, 0.43 + i * 0.021, t)
		var knuckle := palm + Vector3(side, 0.061 - 0.081 * absf(side), 0.08 * side)
		var mid := knuckle + Vector3(side * 0.54 * (1.0 - curl), length_ * (0.64 - curl * 0.19), -0.17 * curl)
		var tip := mid + Vector3(side * (0.18 - 0.68 * curl), length_ * (0.41 - 0.67 * curl), -0.05 - 0.14 * curl)
		if i == 4:
			knuckle = palm + Vector3(-0.21, -0.094, 0.018)
			mid = knuckle + Vector3(-0.166 + 0.07 * curl, 0.105, -0.12 * curl)
			tip = mid + Vector3(0.03 + 0.153 * curl, 0.13 - 0.079 * curl, -0.083)
		_bone(fx, wrist, knuckle, 0.065, SHADE, BONE)
		_bone(fx, knuckle, mid, 0.069, DEEP, BONE)
		_bone(fx, mid, tip, 0.048, ink, hot)
		fx._facet(knuckle, Vector3(0.056, 0.049, 0.04), BONE)
		fx._facet(mid, Vector3(0.041, 0.044, 0.036), JADE)
		fx._blade(tip, (tip - mid).normalized() * 0.08, X * 0.026, hot)
	# The knot between the bones shrinks as the grip closes.
	fx._facet(palm + Z * 0.032, Vector3(0.061, 0.078, 0.07) * (1.0 - 0.41 * hook), JADE)


static func cage(fx, t: float, ink: Color, hot: Color) -> void:
	# 120 shared fragments + 4 spine links, 4 vertebrae, 40 rib
	# sections, 8 tapered ends and a central knot = 368 triangles.
	var lock := smoothstep(0.21, 0.43, t)
	var release := smoothstep(0.73, 1.0, t)
	var clasp := lock * (1.0 - 0.43 * release)
	var root := -Z * 0.43
	var prev := root
	for j in 4:
		var base := root + Y * (0.13 + 0.239 * j) + Z * (0.047 * sin(j * 1.71))
		var reach := 0.66 + 0.12 * sin(j * 1.25) - 0.10 * clasp
		_bone(fx, prev, base, 0.088, SHADE, BONE)
		fx._facet(base, Vector3(0.104, 0.089, 0.104), hot)
		prev = base
		for sign_: float in [-1.0, 1.0]:
			var p := base
			for i in 5:
				var u := (i + 1) / 5.0
				var a := u * (1.49 + 1.51 * clasp)
				var q := base + Vector3(sign_ * sin(a) * reach,
					0.105 * sin(a * 1.47) + (0.12 - 0.19 * clasp) * u,
					(1.0 - cos(a)) * 0.49)
				_bone(fx, p, q, 0.101 - 0.011 * i, DEEP if i < 3 else ink, BONE if i < 4 else hot)
				p = q
			fx._blade(p, Vector3(-sign_ * 0.099, -0.107, 0.016), X * 0.047, JADE)
	fx._facet(Vector3(0, 0.46, 0.37 + 0.17 * clasp), Vector3(0.067, 0.12, 0.054), JADE)
