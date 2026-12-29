extends "res://tests/mouth_kit.gd"
const ID := "frozen_gate"
const ORDER := "ice+space"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_the_waist_hold_and_fall_share_one_control() -> void:
	for mode: String in ["wait", "melt", "seal"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		var hits := gravity_hits(m, f, ORDER)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			var cap: float = c.budget
			if t.check(await until(HZ, func(): return notes.has("cuffed")), "the real shard reached a grounded enemy"):
				var s: Dictionary = c.cuffs[f.get_instance_id()]
				var art := []
				c.paint(art)
				t.check(art.size() > 230 and s.legs.size() == 2 and not notes.has("passed"), "two actual raised shins and the ice rim")
				t.check(not ci.held_from("draw") and not RuneTrap.claim_control(f, 0.12), "free drawing during an exclusive hold")
				await Kit.steps(self, HZ / 6)
				if mode == "melt":
					pairs_of(m).touch("fire", "bolt", s.at)
					t.check(notes.has("melted") and notes.has("passed") and c.age < s.until, "early thaw starts the drop")
				elif mode == "seal":
					pairs_of(m).touch("arcane", "bolt", s.exit)
					t.check(notes.has("sealed") and notes.has("freed") and not notes.has("passed"), "Arcane releases to the same floor")
				else:
					t.check(not notes.has("passed") and f.has_meta(&"hip_gate_owner"), "the hold precedes the fall")
				if mode != "seal":
					t.check(await until(2 * HZ, func(): return notes.has("landing")), "a real fall after the freeze")
				await Kit.steps(self, 7)
				t.check(not f.has_meta(&"hip_gate_owner") and not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"), "no lingering lease")
				t.eq(hits.size(), 1 if mode == "seal" else 2, "one stab and at most one landing")
				if hits.size() == 2:
					t.check(hits[1].h.velocity.y < -1.0 and hits[0].h.momentum() + hits[1].h.momentum() <= cap + 0.001, "shared paid impulse")
		await Kit.close(self, m)


## The hat is a small offset cylinder, not the origin of its rigid body. The
## original horizontal shot could legally reach the moving shin before it.
## Find one real crossing line while the hat is still flying. Do not move the
## hat, change its velocity or layers, try other projectiles or replace it.
func _hat_lane(c: Node, b: Dictionary, hat: WizardHat) -> Vector3:
	for tick in range(37):
		if not is_instance_valid(c) or not c.cuffs.has(b.id) or b not in c.beads:
			break
		if is_instance_valid(hat) and hat.flown and is_instance_valid(hat.body_):
			var body := hat.body_
			var shape := body.get_child(0) as CollisionShape3D
			if shape==null or shape.disabled or not shape.shape is CylinderShape3D:
				break
			var centre := shape.global_position
			var at: Vector3 = b.at
			var gap := centre.distance_to(at)
			var state := body.get_world_3d().direct_space_state
			if tick%6==0:
				var old_ray := PhysicsRayQueryParameters3D.create(at-c.flat_aim()*0.87,at,SolidPieces.mask())
				var old_hit := state.intersect_ray(old_ray)
				print("GATE_HAT tick ",tick," centre ",centre," gap ",gap," target ",at,
					" velocity ",body.linear_velocity," old centre ray ",old_hit.get("collider"))
			# Gate bead plus stone radius is 0.255 m. Leave a clear approach
			# in front of the hat, and room behind it before the shin.
			if gap>=0.43 and gap<=0.54 and body.linear_velocity.length()>0.05 and not body.sleeping:
				var direction := (at-centre).normalized()
				var ray := PhysicsRayQueryParameters3D.create(at-direction*0.87,at,SolidPieces.mask())
				var hit := state.intersect_ray(ray)
				if hit.get("collider")==body:
					print("GATE_HAT cover tick ",tick," centre ",centre," target ",at,
						" direction ",direction," velocity ",body.linear_velocity)
					return direction
		await Kit.steps(self,1)
	print("GATE_HAT no active crossing, attached ",is_instance_valid(hat) and not hat.flown)
	return Vector3.ZERO


## Read the ordinary projectile and gate sweep at launch. Neither query
## resolves an impact. The real flight and callbacks below are mandatory.
func _crossing_order(m: DuelMatch, c: Node, b: Dictionary, p: SolidPieces.Piece, hat: WizardHat, covered: bool) -> bool:
	var space: PhysicsDirectSpaceState3D = m.wizard(1).f.torso.get_world_3d().direct_space_state
	var motion := p.vel.normalized()*0.87
	var occupied: Dictionary = m.court.solid.overlap(space,p)
	var solid: Dictionary = m.court.solid.sweep(space,p,motion)
	var gate_cut: Dictionary = c._listener.cross_piece(p,motion)
	var first := float(solid.get("safe",1.0))
	var limb := float(gate_cut.get("fraction",INF))
	var body: Object = solid.get("collider")
	print("GATE_HAT launch ",p.cast," from ",p.pos," target ",b.at," solid ",body,
		" fraction ",first," shin ",limb," overlap ",occupied.get("collider"))
	if not occupied.is_empty() or not is_finite(limb) or gate_cut.bead.p!=b.p:
		return false
	if covered:
		return is_instance_valid(hat.body_) and body==hat.body_ and first>0.0 and first<limb
	return first>limb


func test_a_real_crossing_shot_hits_the_raised_shin() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("cuffed")), "two live boots"):
			var b: Dictionary = c.beads[1]
			var hat := m.wizard(1).hat
			var d := await _hat_lane(c,b,hat)
			if not t.check(not d.is_zero_approx(),"the live hat is flying across a valid shin shot"):
				await Kit.close(self,m)
				return
			var at: Vector3 = b.at
			var p := SpellPhysics.bolt({"cast":864, "school":"earth", "caster":me,
				"from":at - d * 0.87, "to":at, "size":1, "draw":false, "speed":14.0, "J":16.0})
			# The ice blow has just thrown this wizard's hat across the
			# upper mouth. It is still a real piece of cover.
			var obstruction := []
			var covered := p
			t.check(_crossing_order(m,c,b,covered,hat,true),"swept solid hat before the raised shin, from clear air")
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, contact: Dictionary):
				if piece == covered:
					obstruction.append(contact))
			if not t.check(await until(HZ / 3, func(): return not obstruction.is_empty()), "first crossing physically intercepted"):
				await Kit.close(self, m)
				return
			var front: Dictionary = obstruction[0]
			print("GATE_HAT first ",front.collider," kind ",front.kind," point ",front.at," impulse ",front.J)
			t.check(is_instance_valid(hat) and hat.flown and is_instance_valid(hat.body_) and front.collider == hat.body_ and front.first and not front.body and front.kind == "deflect", "this wizard's flying hat deflected the first stone")
			t.check(float(front.J)>0.0 and front.at.is_finite(),"a physical impulse on the flying hat")
			t.check(covered.cast == 864 and covered.caster == me and not notes.has("leg_contact"), "cover protected the actual shin")
			# Take the same line again when the loose hat has flown on.
			# Reacquire the moving surface of the same live ice gate.
			await Kit.steps(self, HZ / 5)
			if not t.check(is_instance_valid(c) and c.cuffs.has(f.get_instance_id()) and b in c.beads and not notes.has("leg_contact"), "same gate and no delayed shin hit"):
				await Kit.close(self, m)
				return
			at = b.at
			p = SpellPhysics.bolt({"cast":865, "school":"earth", "caster":me,
				"from":at - d * 0.87, "to":at, "size":1, "draw":false, "speed":14.0, "J":16.0})
			t.check(_crossing_order(m,c,b,p,hat,false),"same line now reaches this shin before any solid")
			var recipients := []
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, contact: Dictionary):
				if piece == p and contact.first:
					print("GATE_HAT second ",contact.collider," kind ",contact.kind," point ",contact.at," impulse ",contact.J)
				if piece == p and contact.body:
					t.check(piece != covered and piece.cast == 865 and piece.caster == me and contact.first and contact.fighter == f, "second stone, original shooter and first collision on this rival")
					recipients.append(contact.part))
			t.check(await until(HZ / 3, func(): return not recipients.is_empty()), "ordinary bolt collision at the upper exit")
			t.check(notes.get("leg_contact") == b.p and recipients == [b.p] and b.p.fighter == f, "actual shin and original projectile")
	await Kit.close(self, m)


func test_flame_melts_the_shard_in_flight() -> void:
	var m := await duel()
	await lane(m, 7.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one physical shard"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(p.heat < 0.0 and is_equal_approx(p.mass_kg, 0.4), "ice mass")
		pairs_of(m).touch("fire", "bolt", p.pos)
		await Kit.steps(self, HZ)
		t.check(p.state == SolidPieces.GONE and notes.has("melted") and not notes.has("cuffed"), "no portal after melting")
	await Kit.close(self, m)


func test_releasing_a_beam_does_not_leave_the_first_cut_below_the_body() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var faces := []
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, _report: Dictionary) -> void:
		if body == f and h.kind == "stab" and h.get_meta(&"pair", "") == ORDER:
			faces.append({"gap":part.global_position.distance_to(h.point), "moved":body.has_meta(&"floor_door_cast")}))
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if windy_paid(c, ID, "beam"):
		var notes: Dictionary = c.told
		t.check(await until(HZ / 8, func(): return not c.marks.is_empty()), "the icy line is on its way")
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.check(faces.is_empty() and c.cuffs.is_empty(), "released before the first gate opens")
		if t.check(await until(HZ, func(): return notes.has("passed")), "the paid line still drops its target"):
			if t.check(faces.size() == 1, "the actual puncture landed before the passage"):
				t.check(not faces[0].moved and float(faces[0].gap) < 0.75, "the queued face was on the body")
			t.check(c._waiting_ice.is_empty(), "no outstanding first impact")
	await Kit.close(self, m)
