extends RefCounted
## Secondary water is on one body. Optical light travels on the clipped
## ray. Neither is a new area spell, a second hit or a source of ground water.
const BEAM_M := 0.11


static func wet(c: Node, f: Fighter, at: Vector3) -> void:
	if c.retired or not is_instance_valid(f) or not at.is_finite():
		return
	var r := float(Tuning.value("lab.pairs").touch_m)
	for other: Node in c.home._alive():
		if other != c and not other.retired and other.has_method(&"rain_on"):
			other.rain_on(f, at, r)


static func light(c: Node, a: Vector3, b: Vector3, skin: Fighter = null) -> void:
	if c.retired or not a.is_finite() or not b.is_finite() or a.is_equal_approx(b):
		return
	for other: Node in c.home._alive():
		if other != c and not other.retired and other.has_method(&"lit_segment"):
			other.lit_segment(a, b, BEAM_M, skin)


## A ray can be turned by a dark field or by a single flying wisp.
## Only the actual intercepting wisp answers. The visual afterglow cannot.
static func intercept(c: Node, p: SolidPieces.Piece, a: Vector3, at: Vector3) -> void:
	if p == null or not p.in_flight() or not p.has_meta(&"unique_pair"):
		return
	var other: Variant = p.get_meta(&"unique_pair")
	if not is_instance_valid(other) or other == c or other.home != c.home or other.retired or other.is_queued_for_deletion():
		return
	if other.meets() and other.thrown.has(p):
		other.felt("light", at, p.radius + BEAM_M, 0.0, a)
