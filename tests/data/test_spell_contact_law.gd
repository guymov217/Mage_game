extends OrdanTest
## EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 3 and 10.1 "test_spell_contact_law"): the one contact law the game runs,
## SpellContact.resolve, pure. The remainder leaves along the model's mirror (light on a shiny surface: the optical mirror);
## momentum is conserved (H8) for a wizard's part, a 10 kg prop and a capped J; a graze gives at most half the head-on push;
## head-on every class gives J / p in [1.0, 1.5] (gust and wave 0.7, phantom 0); a target closing at 3 m/s takes more; a hard
## surface widens the scatter; a head-on crown sprays enough fast enough (C4); lightning's arc takes half when there is a
## conductor (C4); the smooth body normal is the capsule's (C5); and the doc's predicted table is reproduced.

const V := 18.0


func _tests() -> Dictionary:
	return SpellContact.data().tests


## A head-on contact on `surf` of `cls` at V m/s, 1 kg.
func _head(cls: String, surf := "robe", m := 1.0, u := Vector3.ZERO, M := INF, action := false) -> SpellContact.Result:
	return SpellContact.resolve(cls, surf, m, Vector3(0, 0, -V), u, Vector3(0, 0, 1), M, action)


## At `deg` off the normal (n = +z), in the x-z plane.
func _at(cls: String, deg: float, surf := "robe", m := 1.0, M := INF) -> SpellContact.Result:
	var a := deg_to_rad(deg)
	return SpellContact.resolve(cls, surf, m, Vector3(sin(a), 0, -cos(a)) * V, Vector3.ZERO, Vector3(0, 0, 1), M)


func _plain() -> Array:
	# (every class with its own numbers: borrow takes the made material's)
	return SpellContact.classes().filter(func(c: String) -> bool: return c != "borrow")


func test_the_remainder_leaves_along_the_mirror() -> void:
	var tol: float = float(_tests().mirror_deg)
	var tol_l: float = float(_tests().mirror_deg_light)
	var n := Vector3(0, 0, 1)
	for cls: String in _plain():
		for surf: String in ["robe", "stone", "wood"]:
			var r := _at(cls, 45.0, surf)
			if not r.ok or r.w_out.length() < SpellContact.t("stop_mps") or cls == "field" or cls == "phantom":
				continue
			# The model's mirror (section 3, step 6): the normal part comes back at e |w_n| and the tangent keeps |w_t| less what
			# Coulomb friction took (f (1 + e) |w_n| at most), never into the surface. The law's remainder must follow it.
			check(r.w_out.dot(n) >= -1e-4, "%s on %s: the remainder never leaves into the surface (%s)" % [cls, surf, r.w_out])
			var wt := r.w - r.w.dot(n) * n
			var model := wt.normalized() * maxf(0.0, wt.length() - minf(r.friction * (1.0 + r.e) * r.an, wt.length())) + n * (r.e * r.an)
			if model.length() > 1e-3 and cls != "light":
				var d := rad_to_deg(r.w_out.angle_to(model))
				at_most(d, tol, "%s on %s: within %.0f deg of the model's mirror (%.1f)" % [cls, surf, tol, d])
	# Light on a shiny surface: the optical mirror.
	var shiny := ""
	for s: String in ["ice", "glass", "armour_metal", "ward"]:
		if float(SpellContact.surface(s).get("shine", 0.0)) >= SpellContact.t("live_shine_min"):
			shiny = s
			break
	check(shiny != "", "a shiny surface exists for light")
	if shiny != "":
		var r := _at("light", 40.0, shiny)
		var mirror := Vector3(sin(deg_to_rad(40.0)), 0, cos(deg_to_rad(40.0)))
		eq(r.kind, "reflect", "light off %s reflects" % shiny)
		at_most(rad_to_deg(r.w_out.angle_to(mirror)), tol_l, "light off %s: the optical mirror within %.0f deg" % [shiny, tol_l])
		check(r.live, "the reflected light is a live body")


func test_momentum_is_conserved() -> void:
	var pct := float(_tests().conservation_pct) / 100.0
	for cls: String in _plain():
		for M: float in [INF, 10.0]:
			for deg: float in [0.0, 45.0, 70.0]:
				var r := _at(cls, deg, "stone", 1.2, M)
				if not r.ok or cls == "phantom":
					continue
				var lhs := r.m_eff * r.w - r.J
				var rhs := r.m_r * r.w_out + (Vector3.ZERO if M == INF else r.m_eff * r.J / M)
				at_most((lhs - rhs).length(), pct * r.p_in + 1e-4, "%s at %.0f deg, M %s: m w - J = m_r w' + m J / M (%.3f off)" % [cls, deg, M, (lhs - rhs).length()])
	# A capped J derives the remainder again (H8).
	var r2 := _head("stone", "stone", 4.0)
	var cap := r2.J.length() * 0.5
	SpellContact.cap_J(r2, cap)
	near(r2.J.length(), cap, 1e-3, "the cap holds")
	var l2 := r2.m_eff * r2.w - r2.J
	at_most((l2 - r2.m_r * r2.w_out).length(), pct * r2.p_in + 1e-4, "a capped J keeps the identity")


func test_a_graze_gives_at_most_half_the_head_on_push() -> void:
	var mx := float(_tests().graze_transfer_max)
	for cls: String in _plain():
		if cls == "field" or cls == "phantom":
			continue
		var h := _head(cls, "robe")
		var g := _at(cls, 70.0, "robe")
		if h.J.length() < 1e-6:
			continue
		at_most(g.J.length() / h.J.length(), mx, "%s: a 70 deg graze gives <= %.1f of head-on (%.2f)" % [cls, mx, g.J.length() / h.J.length()])
	var f := _at("field", 70.0)
	near(f.J.length(), _head("field").J.length(), 0.02 * f.p_in, "field grips at any angle (graze exempt)")


func test_head_on_share() -> void:
	for cls: String in _plain():
		var r := _head(cls, "robe")
		var share := r.J.length() / r.p_in
		match cls:
			"gust", "wave":
				near(share, 1.0 - SpellContact.action_share(cls), 0.02, "%s: its stream or ripple takes its share, J/p %.2f" % [cls, share])
			"phantom":
				near(share, 0.0, 1e-6, "phantom pushes nothing")
			_:
				check(share >= 1.0 - 1e-3 and share <= 1.5, "%s: head-on J/p in [1, 1.5] (%.2f)" % [cls, share])


func test_a_target_closing_takes_more() -> void:
	for cls: String in ["stone", "plasma", "liquid", "force", "electric"]:
		var still := _head(cls)
		var closing := _head(cls, "robe", 1.0, Vector3(0, 0, 3.0))
		var want := (V + 3.0) / V
		near(closing.J.length() / still.J.length(), want, 0.05 * want, "%s: closing at 3 m/s raises J by (|w| + 3) / |w|" % cls)
		var away := _head(cls, "robe", 1.0, Vector3(0, 0, -3.0))
		check(away.J.length() < still.J.length(), "%s: a target stepping away takes less" % cls)


func test_hard_surfaces_widen_the_scatter() -> void:
	var k := float(_tests().widen_ratio_min)
	for cls: String in ["brittle", "stone", "liquid"]:
		var on_stone := _at(cls, 30.0, "stone")
		var on_robe := _at(cls, 30.0, "robe")
		at_least(on_stone.cone_deg, k * on_robe.cone_deg, "%s: the cone on stone (%.0f) >= %.1f x on a robe (%.0f)" % [cls, on_stone.cone_deg, k, on_robe.cone_deg])


func test_a_crown_sprays_enough_fast_enough() -> void:
	var found := 0
	for cls: String in _plain():
		var r := _head(cls, "stone", 3.0)
		if r.kind != "crown":
			continue
		found += 1
		var sp := SpellContact.spray_of(cls)
		var want := float(sp.n) * pow(r.p_in / SpellContact.t("spray_p_ref_Ns"), SpellContact.t("spray_p_exp"))
		at_least(float(r.n_spray), floorf(want), "%s: a crown's count from the incoming momentum" % cls)
		at_least(r.spray_speed, SpellContact.t("crown_speed_k") * r.an - 1e-4, "%s: a crown's speed >= crown_speed_k x |w_n|" % cls)
	check(found >= 2, "a heavy head-on hit on stone crowns for some classes (%d)" % found)


func test_lightning_arcs_half_to_a_conductor() -> void:
	var with := _head("electric", "robe", 1.0, Vector3.ZERO, INF, true)
	var without := _head("electric", "robe", 1.0, Vector3.ZERO, INF, false)
	near(with.q, SpellContact.action_share("electric"), 1e-6, "the arc's share with a conductor")
	near(with.J.length(), (1.0 - with.q) * with.p_in, 0.02 * with.p_in, "the struck one takes the rest")
	near(without.J.length(), without.p_in, 0.02 * without.p_in, "without a conductor J = p")


func test_the_body_normal_is_smooth() -> void:
	# An upright forearm-like box: long along y; a point on its side face near the end gets the capsule's normal (horizontal
	# out of the side), a point on the box's top corner gets the rounded end's (between up and the side), never the face's.
	var xf := Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	var half := Vector3(0.05, 0.2, 0.05)
	var side := SpellContact.body_normal(xf, half, "forearmL", Vector3(0.05, 1.05, 0.03))
	var n: Vector3 = side.n
	at_most(absf(n.y), 1e-4, "on the side, the capsule's normal is horizontal")
	at_least(n.dot(Vector3(0.05, 0, 0.03).normalized()), 0.999, "pointing out from the axis, not the box face (+x)")
	var corner := SpellContact.body_normal(xf, half, "forearmL", Vector3(0.05, 1.2, 0.05))
	check((corner.n as Vector3).y > 0.3 and (corner.n as Vector3).x > 0.3, "the end is rounded (%s)" % corner.n)
	var head := SpellContact.body_normal(xf, Vector3(0.1, 0.12, 0.1), "head", Vector3(0.1, 1.1, 0))
	near((head.n as Vector3).angle_to(Vector3(0.1, 0.1, 0).normalized()), 0.0, 1e-3, "the head is a sphere")


## The doc's predicted table (2.2) from the law: a few rows' head-on J and kind, read from docs/tech/spell_physics_predicted.txt.
func test_the_predicted_table_holds() -> void:
	var txt := FileAccess.get_file_as_string("res://docs/tech/spell_physics_predicted.txt")
	check(txt != "", "the predicted table exists")
	var ex := preload("res://tests/casting/spell_examples.gd")
	var rows := 0
	for line: String in txt.split("\n"):
		var parts := line.split("|")
		if parts.size() < 6:
			continue
		var left := parts[0].split(" ", false)
		if left.size() != 5 or not left[2].is_valid_float():
			continue
		var school := left[0]
		var cls := left[1]
		if cls == "borrow":
			continue
		var head := parts[1].split(" ", false)
		if head.size() < 3 or not head[0].is_valid_float():
			continue
		var spec := Grammar.compose(ex.result([ex.glyph("M", school)], "bolt"), CastContext.new())
		var p := float(Grammar.extras(spec).get("momentum", 0.0))
		near(p, float(left[2]), 0.01 * float(left[2]) + 0.06, "%s: p as predicted" % school)
		var r := SpellContact.resolve(cls, "robe", spec.mass_kg, Vector3(0, 0, -spec.speed_mps), Vector3.ZERO, Vector3(0, 0, 1))
		near(r.J.length(), float(head[0]), 0.01 * float(head[0]) + 0.06, "%s: head-on J as predicted (%.2f vs %s)" % [school, r.J.length(), head[0]])
		eq(r.kind, head[2], "%s: the kind as predicted" % school)
		rows += 1
	at_least(float(rows), 20.0, "the table's school rows were read (%d)" % rows)
