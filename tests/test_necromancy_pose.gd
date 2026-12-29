extends Node
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Actor := preload("res://scripts/duel/pairs/rib_walker.gd")
var t

class PrefHost extends Node3D:
	var reduced := false

	func prefers_reduced_motion() -> bool:
		return reduced


func test_necromancy_contact_follows_the_courtyard_motion_preference() -> void:
	const Relief := preload("res://scripts/duel/necro_relief.gd")
	const Impact := preload("res://scripts/duel/school_impact.gd")
	const Ground := preload("res://scripts/ordan/vfx/ground_signature.gd")
	t.check(is_same(Impact.PALETTE, Ground.COLORS), "impact and rune share a single palette")
	var parent := PrefHost.new()
	add_child(parent)
	t.check(not Relief.reduced(parent), "a court without HUD has no motion override")
	for setting: bool in [true, false]:
		parent.reduced = setting
		t.eq(Relief.reduced(parent), setting, "impact honours current HUD preference")
	parent.free()


func _bottom(voxels: Array) -> float:
	var base := INF
	for cell: Array in voxels:
		base = minf(base, cell[0].y - 0.5 * cell[1])
	return base


func test_jaw_opens_around_the_ears_without_losing_the_eyes() -> void:
	for face: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3(2, 0, -1).normalized()]:
		var shut := []
		var open := []
		Skull.draw(shut, Vector3.ZERO, face, 1.0, 1.4)
		Skull.draw(open, Vector3.ZERO, face, 1.0, 1.4, 1.0)
		var eyes := open.filter(func(c): return c[3] > 0.0)
		t.check(eyes.size() == 2 and open.size() <= 48, "two lights in a bounded skull")
		if eyes.size() == 2:
			t.check(eyes[0][0].distance_to(eyes[1][0]) > 0.16 and eyes[0][0].dot(face) > 0.21, "separate eyes face downrange")
		t.check(open.all(func(c): return c[0].is_finite() and c[1] > 0.0), "finite vertical flight")
		if face.y == 0.0:
			t.check(_bottom(open) < _bottom(shut) - 0.045, "hinged jaw drops during the warning")


func test_six_bodies_have_distinct_reaches_and_respond_to_the_real_attack() -> void:
	var actor := Actor.new()
	add_child(actor)
	actor.growth = 1.0
	actor.face = Vector3.FORWARD
	var profiles := {}
	for role in Rib.Role.values():
		var resting := []
		actor.fist = 0.0
		actor.curl = 0.0
		actor.air = role == Rib.Role.SLING
		var wrists := Rib.body(resting, actor, 0.0, role)
		var profile := Vector2i(roundi(wrists[1].x * 100.0), roundi(wrists[1].y * 100.0))
		t.check(not profiles.has(profile), "distinct front pose " + str(role))
		profiles[profile] = true
		var moving := []
		actor.curl = 1.0 if role == Rib.Role.CATCHER else 0.0
		actor.fist = 1.0 - actor.curl
		var struck := Rib.body(moving, actor, 0.0, role)
		if role == Rib.Role.CATCHER:
			t.check(struck[0].distance_to(struck[1]) < 0.46 and wrists[0].distance_to(wrists[1]) > 1.4, "closes around the incoming body")
		else:
			t.check((struck[1] - wrists[1]).dot(actor.face) > 0.46, "right fist drives towards impact " + str(role))
		t.check(maxi(resting.size(), moving.size()) < 480 and _bottom(resting) > -0.03, "bounded body stays above ground")
		t.check(moving.all(func(c): return c[0].is_finite() and c[1] > 0.0), "finite pose")
	actor.free()


func test_single_double_and_mixed_hold_their_own_preview_without_firing() -> void:
	var world := Node3D.new()
	add_child(world)
	var d := SpellPresenter.director(world)
	d.manual = true
	var counts := {}
	for payload: String in ["", "necromancy", "water"]:
		var spec := SpellSpec.new()
		spec.subject = "necromancy"
		spec.payload = payload
		spec.form = "bolt"
		spec.power = 1.0
		var fx := SpellPresenter.orb(d, spec, func(): return Vector3(0, 1.5, -2))
		if not t.check(fx != null, "a live held preview"):
			continue
		for i in 36:
			d.step(1.0 / SpellFx.FPS)
		t.check(fx.phase == "charge" and not fx.beats.has("impact") and not fx.beats.has("release"), "only a preview")
		if t.check(is_instance_valid(fx._orb), "preview has a mesh"):
			counts[payload] = fx._orb.count
			if payload == "water":
				t.eq(fx.held_bones, 0, "the ordered mixed preview is unchanged")
			else:
				t.check(fx._orb.matter_count > 0 and fx._orb.light_count >= 4, "lit on both faces")
	if t.check(counts.size() == 3, "three held forms"):
		t.check(counts[""] > 0 and counts.necromancy > counts[""] and counts.necromancy < 120, "only the double wears a crown")
	world.free()
