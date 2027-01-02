class_name SpellHits
extends RefCounted
## The only path from a spell that is not a missile (a Burst, a Beam, a Rune, a wall's touch, a falling column a spell
## brought down) to a wizard's body (phase-3 plan, "SpellHits.apply"). A spell never subtracts hit points: it hands
## Wrecksmith's Fighter.apply_hit a blow described as a weapon's (docs/DESIGN.md "מה נלקח כמו שהוא": the spell's momentum,
## mass x speed, sets the damage exactly like a weapon), built the way Throwables._hit builds one (throwables.gd:130), and
## the voxels decide: flesh, bone, organs, never hollow. Then the element's side of it, through the real systems:
##   burn (or heat > 0)  Fire.add_spot "fire" at the contact (Fire.tick, run by Matter, chars the robe, then the flesh, to bone)
##   cold (heat < 0)     VoxelPart.frozen_until + a "frost" spot + Fighter.slow (the sapphire's rule, match.gd:4546)
##   wet, heat, charge   written into Matter on the part (Matter owns what they do together: douse, steam, freeze...)
## Every blow carries a "chip" block: the voxels it takes at the point of impact, by its damage, the element's way (HitChips:
## before the blow the clothes' share, after it the chips; Guy's order "every hit takes voxels"; Fighter is not touched).
## Missiles are not hit here: they are Weapons and Combat computes their blows (task P3-2).
## Area hits (ev.radius_m > 0): ev.point is the centre; `area` gives each part its share as Throwables.blast does, and the
## blows go through HitQueue (at most one Fighter.apply_hit per fighter per physics step).

## A HitEvent's kind as Wrecksmith's blow type.
const PartySmash := preload("res://scripts/duel/party_smash.gd")
const TYPE_OF := {"stab": "point", "cut": "edge", "blunt": "blunt", "push": "blunt", "burn": "blunt"}


## Only the team referee marks a target. HitEvent ids in these rounds are
## authoritative seats, including seat zero. Unowned debris and self hits
## keep their usual rules. The older Fighter.team is used outside duels.
static func teammate(caster_id: int, target: Fighter) -> bool:
	if caster_id < 0 or not is_instance_valid(target) or not target.has_meta(&"duel_side") or caster_id == target.slot:
		return false
	var players := int(target.get_meta(&"duel_players", 4))
	return caster_id < players and int(caster_id >= (players >> 1)) == int(target.get_meta(&"duel_side"))


static func damage_scale(caster_id: int, target: Fighter) -> float:
	return Tuning.f("teams.friendly_damage") if teammate(caster_id, target) else 1.0


## How hard a school's matter strikes (data/schools.json element.hardness; spell.hardness_default when it has none).
static func hardness_of(school: String) -> float:
	var e: Dictionary = Grammar.school(school).get("element", {})
	return float(e.get("hardness", Tuning.f("spell.hardness_default")))


## How keen it is for a blow of `type` (element.sharpness, or the default point/edge keenness; a blunt blow has none).
static func sharpness_of(school: String, type: String) -> float:
	if type == "blunt":
		return 0.0
	var e: Dictionary = Grammar.school(school).get("element", {})
	var s := float(e.get("sharpness", 0.0))
	if s > 0.0:
		return s
	return Tuning.f("spell.sharpness_point") if type == "point" else Tuning.f("spell.sharpness_edge")


## The blow's direction: the way the spell was moving, else into the surface.
static func dir_of(ev: HitEvent) -> Vector3:
	if ev.velocity.length() > 0.001:
		return ev.velocity.normalized()
	return -ev.normal.normalized() if ev.normal.length() > 0.001 else Vector3.DOWN


## Wrecksmith's hit dictionary for `ev` on `part` (Fighter.apply_hit's keys). `J` is the blow in N s (< 0: ev.momentum());
## `face` the point on the part (an area hit's; else ev.point).
## `sever` false: it may not sever even if ev.can_sever (HitQueue's merge of a blow that may not with one that may).
static func hit_dict(ev: HitEvent, part: VoxelPart, J := -1.0, face: Variant = null, sever := true) -> Dictionary:
	var type := String(TYPE_OF.get(ev.kind, "blunt"))
	var at: Vector3 = face if face is Vector3 else ev.point
	var dir := dir_of(ev)
	if ev.radius_m > 0.0 and part != null:
		var away := at - ev.point
		dir = away.normalized() if away.length() > 0.001 else dir
	var hard := hardness_of(ev.school)
	var axis := dir
	var h := {}
	if type == "edge":
		# A cut is a blade's: its plane holds the edge line and the way it moves (Fighter.apply_hit's n = axis x dir), as a
		# Wrecksmith weapon hands it (Combat: axis = the blade's line, edge = the way the edge faces), so a part comes off
		# along the line the spell actually cut, at any angle. And no school's matter is too soft to cut: air's blade cuts
		# (docs/DESIGN.md "להב רוח = חתך"; CLAUDE.md: no school may forbid a part from coming off).
		axis = edge_line(ev, dir)
		hard = maxf(hard, Tuning.f("spell.cut_hardness_min"))
		h["edge"] = dir
	# One area event may reach both teams. Scale its local wound and crater
	# before cloth/armour and never alter the projectile or shared event.
	var damage := damage_scale(ev.caster_id, part.fighter as Fighter) if part != null else 1.0
	h.merge({"impulse": (ev.momentum() if J < 0.0 else J) * damage, "type": type, "hardness": hard,
		"sharpness": sharpness_of(ev.school, type), "point": at, "dir": dir, "axis": axis, "crush": 0.0, "heavy": 0.0}, false)
	if ev.radius_m > 0.0:
		var power := ev.momentum() * damage
		var crater: Array = Tuning.arr("spell.blast_crater_m")
		h["blast"] = ev.point
		h["blast_r"] = float(crater[0]) + float(crater[1]) * power
		h["blast_power"] = power
		h["blast_radius"] = ev.radius_m
	h["chip"] = {"school": ev.school, "kind": ev.kind, "area": ev.radius_m > 0.0}   # (only Ordan's blows: HitChips)
	if ev.has_meta("depth_k"):
		h["chunk"] = float(ev.get_meta("depth_k"))   # (a surface blow: how deep it bites, x Fighter.apply_hit's own depth; ice's frost)
		if ev.school == "telekinesis" and ev.kind == "blunt" and ev.get_meta(&"pair", "") == "telekinesis+size" and ev.has_meta(&"crush") and part != null and part.fighter is Creature:
			var palm: Dictionary = Tuning.value("lab.palm_press")
			# Reciprocal axial weights for the two real press depths.
			h["palm_axis_k"] = float(palm.deep_k) * float(palm.shallow_k) / maxf(0.000001, float(h.chunk) * float(h.chunk))
	# Read the old measure only when this edge actually lands. All ordinary
	# flags stay intact, including protected skin, Runes and the sever ledger.
	if ev.school == "blades" and ev.kind == "cut" and is_instance_valid(part) and part.has_meta(&"tailor_fit"):
		var fit: Dictionary = part.get_meta(&"tailor_fit")
		if fit.owner != ev.get_meta(&"tailor_owner", 0) or fit.saw:
			h["tailor_depth"] = clampf(1.0 / float(fit.k), 0.5, 2.0)
	if ev.has_meta("wsz"):
		h["wsz"] = float(ev.get_meta("wsz"))   # (how wide its point is, Fighter.apply_hit's weapon size: frost chips, not a spike)
	for k in ["heavy", "crush"]:
		if ev.has_meta(k):
			h[k] = float(ev.get_meta(k))   # (a rune's own way of taking voxels: RuneTrap._vox_style, data/runes.json "vox")
	if ev.has_meta(&"closed_contact") and type == "blunt":
		h["closed_contact"] = true
	# Pure Edge is permission on the one paid edge, never on a wearer or a plate.
	if type == "edge" and ev.school == "blades" and ev.get_meta(&"pair", "") == "blades+arcane" and ev.has_meta(&"pure_edge"):
		h["pure_edge"] = true
	# Only a marked overhead payload. Re-evaluate available tissue when
	# the queued event is drained so simultaneous cuts share no allowance.
	if (ev.get_meta(&"native_edge",ev.get_meta(&"pair", "")) in ["gravity+blades", "space+blades", "size+blades"] or (ev.get_meta(&"pair", "") == "blood+illusion" and ev.has_meta(&"poppet_relay"))) and ev.kind == "cut" and not ev.can_sever and ev.has_meta(&"drop_limit") and ev.has_meta(&"bone_safe") and is_instance_valid(part):
		h["drop_room"] = maxi(0, int(ev.get_meta(&"drop_limit")) - (part.fx.size() - part.alive_count))
		h.chip.shape = "slice"
	if ev.has_meta(&"necrotic_cut") and ev.kind == "cut":
		h["necrotic_cut"] = true
	if ev.has_meta(&"gold_under") and ev.kind=="blunt" and ev.has_meta(&"bone_safe"):
		h["gold_under"] = ev.get_meta(&"gold_under")
	if ev.has_meta("bone_safe"):
		h["bone_safe"] = true
	if ev.get_meta(&"pair","")=="chaos+blades" and ev.has_meta(&"blade_draw") and type=="edge":
		h["nosever"] = true
		h["bone_safe"] = true
		if ev.has_meta(&"blunt_lottery"):
			h.impulse = float(h.impulse)*0.47
			h["chunk"] = minf(0.16,float(h.get("chunk",1.0)))   # (it bruises the bone and stops at it, never cracks it: a rune's blow, DESIGN rule 1)
	if ev.get_meta(&"native_edge",ev.get_meta(&"pair", "")) == "arcane+blades" and ev.kind == "cut" and ev.has_meta(&"unlace") and h.has("bone_safe") and not ev.can_sever:
		h["seam_safe"] = true
		h.chip.shape = "slice"
	if not ev.can_sever or not sever:
		h["nosever"] = true   # (traps break but never sever; one spell severs at most one part: Fighter.apply_hit)
	return h


## The marked limb can close again as soon as its char cools, even if the cast is gone.
static func cauterized(p: VoxelPart) -> bool:
	return p.has_meta(&"char_until") and VoxelPart.clock() < float(p.get_meta(&"char_until"))


## A cut's edge line (world): the line of the blade that made it, which with the way it flies holds the cut's plane. Kept
## on the event object (its meta "edge", as "severed_part" and "touched" are), never a field of the HitEvent contract: the
## host works the hit out, so it need not go over the wire. ZERO (or none): across the way it flies (edge_line).
static func set_edge(ev: HitEvent, e: Vector3) -> void:
	ev.set_meta(&"edge", e)

static func edge_of(ev: HitEvent) -> Vector3:
	return ev.get_meta(&"edge", Vector3.ZERO)


## A cut's edge line (world, square to `dir`): the HitEvent's own (edge_of), else level and across the way it flies (a blade
## spun flat), else, flying straight up or down, across the world's X (the plane then holds X and the fall).
static func edge_line(ev: HitEvent, dir: Vector3) -> Vector3:
	var e0 := edge_of(ev)
	var e := e0 - dir * e0.dot(dir)
	if e.length() > 0.001:
		return e.normalized()
	e = dir.cross(Vector3.UP)
	if e.length() < 0.1:
		e = Vector3.RIGHT - dir * dir.x
	return e.normalized()


## Whether `ev` has severed a part already (DESIGN "קסם אחד כורת לכל היותר זרוע אחת", every part now): then its other
## blows, on this wizard or another, may break but not take off. Kept on the event object itself (its meta, never a field of
## the contract: "severed_part", and "touched", the parts it has struck): one Burst's event is queued for many parts and
## wizards, and goes when the spell does.
static func severed_once(ev: HitEvent) -> bool:
	return ev.has_meta(&"severed_part") or spell_state(ev).has("severed_part")


## One spell's own record across all its HitEvents: a caster's executor that lands one cast as several events over several
## steps (SolidPieces: a Bolt's chunk, then its flakes a step later, each step its own HitEvent) shares one Dictionary on
## them all (meta "cast", set_cast), so "severed_part" and "touched" hold for the whole spell, not for one event object:
## its flakes may not finish a cut its chunk began, nor take off a second part. An event with no cast has its own.
static func spell_state(ev: HitEvent) -> Dictionary:
	return ev.get_meta(&"cast", {}) if ev.has_meta(&"cast") else {}


## Ties `ev` to its spell's shared record (`state`: one Dictionary per cast, kept by the executor; spell_state).
## A clear gauntlet belongs to one living limb, never the whole wizard.
static func turned_by_ice(part: VoxelPart, kind: String, school: String) -> bool:
	if kind not in ["cut", "stab"] or not part.has_meta(&"force_cuff"):
		return false
	var cuff: Variant = part.get_meta(&"force_cuff")
	return is_instance_valid(cuff) and cuff.turns(part, hardness_of(school))


static func set_cast(ev: HitEvent, state: Dictionary) -> void:
	ev.set_meta(&"cast", state)


## A single area event can touch several limbs or several people.
static func frost_stopped(ev: HitEvent, f: Fighter) -> bool:
	if not is_instance_valid(f) or (not f.has_meta(&"frost_cocoon") and not ev.has_meta(&"frost_caught")):
		return false
	var victims: Array = ev.get_meta(&"frost_caught", [])
	if f.get_instance_id() in victims:
		return true
	if f.has_meta(&"frost_cocoon") and f.get_meta(&"frost_cocoon").absorb(ev.point):
		victims.append(f.get_instance_id())
		ev.set_meta(&"frost_caught", victims)
		return true
	return false


## Each part of `f` an area hit reaches, with its share of the blow: [{part, face, J, d}], strongest first. The share falls
## off as (1 - d/r)^1.5 from the centre to the face of the part turned to it, as Throwables.blast's (throwables.gd:166);
## a share under spell.blast_min_J is no blow.
static func area(ev: HitEvent, f: Fighter) -> Array:
	var out := []
	if f == null or not is_instance_valid(f) or ev.radius_m <= 0.0:
		return out
	var power := ev.momentum()
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing:
			continue
		var centre := part.global_position
		var to_p := ev.point - centre
		var dc := to_p.length()
		var face := centre + (to_p.normalized() if dc > 0.0001 else Vector3.UP) * minf(dc, 0.1 * f.S)
		var d := face.distance_to(ev.point)
		if d > ev.radius_m:
			continue
		var J := power * pow(1.0 - d / ev.radius_m, 1.5)
		if J < Tuning.f("spell.blast_min_J"):
			continue
		out.append({"part": part, "face": face, "J": J, "d": d})
	out.sort_custom(func(a, b): return float(a.J) > float(b.J) or (float(a.J) == float(b.J) and f.parts.find(a.part) < f.parts.find(b.part)))
	return out


## The blow lands (Fighter.apply_hit) and then the element's side of it. Returns apply_hit's result, with "side": the
## element effects that took (["burn", "cold", "wet", "heat", "charge"]).
## HitQueue passes the point hits' own momentum separately. The blast already pushed the
## whole body in push_area. A direct hit uses its full impulse.
## `way` (optional): the contact law's impulse direction (docs/tech/spell_physics.md 2.3): the push follows it (Knockback.on_hit).
static func apply(ev: HitEvent, f: Fighter, part: VoxelPart, J := -1.0, face: Variant = null, sever := true, way := Vector3.ZERO, point_J := -1.0) -> Dictionary:
	if f == null or not is_instance_valid(f) or part == null or not is_instance_valid(part):
		return {}
	if f.has_meta(&"open_match"):
		var duel: DuelMatch = f.get_meta(&"open_match")
		if f.untouchable or (duel.opts.coop and ev.caster_id != f.slot and duel.same_team(ev.caster_id, f.slot)):
			return {}
		# A lethal hit can notify RoundRules during apply_hit, before
		# HitQueue.landed. Attribute it at contact, not after death.
		if ev.school != "" and (J > 0.0 or (J < 0.0 and ev.momentum() > 0.0)):
			f.get_meta(&"open_match").credit(f.slot, ev.caster_id)
	# A Clot that takes a direct knock must do so before robe, bone or voxels.
	if frost_stopped(ev, f):
		return {"side": [], "cocoon": true}
	if turned_by_ice(part, ev.kind, ev.school):
		return {"side": [], "blocked": true, "deflected": true}
	if ev.kind == "cut" and f.has_meta(&"ord_locked_fold") and not f is Creature:
		var scales: Node = f.get_meta(&"ord_locked_fold").get_ref()
		if is_instance_valid(scales) and scales.turn_cut(f, part, ev, ev.momentum() if J < 0.0 else J):
			return {"side": [], "blocked": true, "deflected": true}
	if ev.kind == "blunt" and part.has_meta(&"clot_cuff") and not f is Creature:
		var cuff: Variant = part.get_meta(&"clot_cuff")
		if is_instance_valid(cuff) and cuff.absorb(ev, part, J):
			return {"side": [], "clot": true}
	# (One spell is one blow on each part it reaches: a Burst's several shares on one part, or its blow on a part it has already
	# struck, do not make the first stage and the second of the two (DESIGN "כריתה דורשת שני שלבים"): what it struck once it
	# may not take off.)
	# (A spell landed as several events, a Bolt's chunk and then its flakes, keeps one record for all of them: spell_state.)
	var shared := ev.has_meta(&"cast")
	var cast := spell_state(ev)
	var touched: Dictionary = cast.get("touched", {}) if shared else ev.get_meta(&"touched", {})
	var key := part.get_instance_id()
	var h := hit_dict(ev, part, J, face, sever and not severed_once(ev) and not touched.has(key))
	if f.has_meta(&"ar_bigfoot_guard") and ev.radius_m <= 0.0 and float(h.impulse) > 0.0:
		f.get_meta(&"ar_bigfoot_guard").call(ev, h)
	touched[key] = true
	ev.set_meta(&"touched", touched)
	if shared:
		cast["touched"] = touched
	# Damage scales per side, momentum still moves the whole body.
	var push_J := (ev.momentum() if J < 0.0 else J) if point_J < 0.0 else point_J
	if part.has_meta(&"ord_rubber_carom"):
		var rubber: Dictionary = part.get_meta(&"ord_rubber_carom")
		rubber.hook.call(rubber,ev,h)
	if f.has_meta(&"heartwood_guard") and float(h.impulse)>0.0:
		var growth: Variant=f.get_meta(&"heartwood_guard")
		if is_instance_valid(growth) and growth.spend_leaf(f,ev,part):
			h.impulse=maxf(0.0,float(h.impulse)-minf(float(h.impulse)*0.56,8.0))
	if ev.kind == "push" and ClothLayer.on():
		var wet_k := ClothLayer.push_k(f)
		h.impulse = float(h.impulse) * wet_k
		push_J *= wet_k
	var res: Dictionary = {}
	if float(h.impulse)>0.0 and ev.kind in ["blunt","push"] and ev.radius_m<=0.0:
		const GemSocket := preload("res://scripts/duel/pairs/emerald_socket.gd")
		if not ev.has_meta(&"school_trial"):
			GemSocket.focus(ev,f,part,h.point,null)
		if ev.get_meta(&"ord_emerald_plug",0)==part.get_instance_id():
			h.chip["emerald_plug"] = true
	if float(h.impulse) > 0.0:
		# (The whole blow pushes him, robe or not: the push is taken before the clothes' share, so a hit the robe soaks
		# still moves him. Every hit pushes him: docs/tech/knockback.md; blasts: HitQueue.push_area; the push follows the
		# contact law's way when it has one: docs/tech/spell_physics.md 2.3)
		# The local academy trial already combined and capped both movement stages.
		if not ev.has_meta(&"school_trial"):
			Knockback.on_hit(ev, f, part, push_J, h.point, way)
	# (The Bolt that has just gripped him to throw him is one move with the throw: it takes nothing off him and not his legs.)
	var gripping := PartySmash.grips(ev, f)
	if gripping:
		h["nosever"] = true
		PartySmash.light(f, part, h)
		if PartySmash.spent(f, part, true):
			h.impulse = 0.0
	# This edge forms inside the cloth. Keep the normal hit, team scale, bleed,
	# attribution and skin chips. It must stay below even the fighter's nick
	# threshold so only the single surface layer in HitChips can open.
	var lining: bool = ev.get_meta(&"pair", "") == "shadow+blades" and ev.has_meta(&"lining") \
			and ev.kind == "cut" and not ev.can_sever and h.has("bone_safe") and not f is Creature
	if lining:
		var edge := maxf(0.001, Fighter.HIT_SCALE * float(h.hardness) * float(h.sharpness))
		h.impulse = minf(float(h.impulse), 0.98 / edge)
		h["lining"] = true
		h.chip.made0 = Chunk.made
		h.chip.shape = "slice"
	else:
		HitChips.before(f, part, h)   # (the clothes' share of the blow first: HitChips)
	# A hot edge seals only its own cut. Snapshot at the actual hit, after any older queued blow.
	if ev.get_meta(&"native_edge",ev.get_meta(&"pair", "")) == "blood+blades" and ev.has_meta(&"edge_stamp") and ev.kind == "cut" and not ev.can_sever and h.has("bone_safe"):
		h.chip.shape = "slice"
		h.chip.crimson = true
	var cautery := ev.has_meta(&"char_s") and float(h.impulse) > 0.0
	if f.has_meta(&"ord_life_seal") and (cautery or ev.has_meta(&"gift_close")):
		h["ord_closed_cut"] = true
	var previous := Vector2(part.bleed, part.artery) if cautery else Vector2.ZERO
	# A queued hit must measure only its own fresh blood, even within a burst.
	if ev.kind == "cut" and (ev.has_meta(&"edge_stamp") or ev.has_meta(&"sew_owner") or part.has_meta(&"edge_flow")):
		ev.set_meta(&"edge_before", part.bleed)
		ev.set_meta(&"edge_order", int(part.get_meta(&"life_cut_order", 0)))
	var falls := false
	var kept := []
	var robed: bool = not lining and ClothLayer.whole_at(part, h)   # (his cloth whole where it lands, asked before the blow: ClothLayer.took_whole)
	if float(h.impulse) > 0.0:
		# (how the voxels it takes fall: in pieces of at most piece_max, tinted by what did it, flung out: RuneTrap._vox_style)
		var style: Dictionary = {"piece_max": int(ev.get_meta("piece_max", 0)), "tint": ev.get_meta("tint", Color(0, 0, 0, 0)), "fling_mps": float(ev.get_meta("fling_mps", 0.0))} \
			if ev.has_meta("piece_max") or ev.has_meta("tint") or ev.has_meta("fling_mps") else {}
		if not style.is_empty() and h.has("chip"):
			# (and the chips HitChips takes round the point fall the same way: the rune's own way of taking voxels, every voxel
			# its blow takes, not only the wound's first piece: integration fix round 1, fire and water runes)
			(h.chip as Dictionary)["style"] = style
		Chunk.style = style.duplicate()
		if ev.get_meta(&"pair","")=="metal+arcane" and ev.has_meta(&"ord_plate_bore"):
			h[&"ord_plate_ticket"] = ev
		falls = ev.get_meta(&"wreck", false) and not gripping and PartySmash.thrown(f)   # (what he brought down comes down on him: on the throw's bill)
		kept = PartySmash.mark(f, part, h) if falls else PartySmash.mark(f)
		res = f.apply_hit(part, h)
		if gripping or ev.get_meta(&"wreck", false) and not falls:
			PartySmash.spare(f, kept)
		if h.has(&"ord_plate_ticket"):
			h.erase(&"ord_plate_ticket")
		Chunk.style = {}
		if not (res.get("severed", []) as Array).is_empty():
			ev.set_meta(&"severed_part", String((res.severed as Array)[0].part_name))   # (one spell, one part: severed_once)
			if ev.has_meta(&"cast"):
				spell_state(ev)["severed_part"] = ev.get_meta(&"severed_part")
			# (A half of his trunk goes with the legs pinned on it, toppling as Fighter._drop_half sends it: not a limb flung.)
			if not f.sever_rules.is_empty() and not res.has("halved"):
				send_off((res.severed as Array)[0], h)
		if ev.radius_m > 0.0 and f.alive and (part == f.torso or part == f.head) and float(h.impulse) >= Tuning.f("spell.blast_shock_min_J"):
			f.blast_shock(part, float(h.impulse))   # (the shock goes through the trunk and the skull: Throwables.blast)
	var at: Vector3 = h.point
	res["side"] = element_side(ev, f, part, at)
	# A light edge can slit a robe without crossing Fighter's wound threshold.
	# Let a paid Razorleaf tooth share Crimson's skin-only limit ONLY where
	# its own slit opened cloth. A scuff, intact cloth and a stopped edge stay safe.
	var tooth: bool = ev.kind == "cut" and ev.has_meta(&"leaf_tooth") and not ev.can_sever \
			and ev.get_meta(&"pair", "") == "life+blades" and h.has("bone_safe") and not f is Creature
	if robed and h.has("chip") and (tooth or h.chip.get("crimson", false)) and not res.get("stopped", false):
		var cloth_report: Dictionary = res.get("cloth", {})
		if int(cloth_report.get("opened", 0)) > 0 and "slit" in cloth_report.get("ops", []):
			robed = false
			if tooth:
				h.chip.shape = "slice"
				h.chip.crimson = true  # HitChips caps this to chip.vox_min, one layer, no bone.
	if robed and h.has("chip") and ClothLayer.took_whole(part, h, res):
		(h.chip as Dictionary)["through"] = 0.0   # (the robe took it whole: no voxels under whole cloth, CLAUDE.md voxel loss)
	HitChips.after(f, part, h, res)   # (every hit takes voxels at the point of impact, the element's way: HitChips)
	if falls:
		PartySmash.spare(f, kept)
	if cautery and not part.severed and not part.missing:
		part.bleed = minf(part.bleed, previous.x)
		part.artery = minf(part.artery, previous.y)
		part.set_meta(&"char_until", VoxelPart.clock() + float(ev.get_meta(&"char_s")))
	# Freeze this delta before a crossing seam can add its own share in a landed callback.
	if ev.kind == "cut" and ev.has_meta(&"edge_before"):
		ev.set_meta(&"edge_delta", maxf(0.0, part.bleed - float(ev.get_meta(&"edge_before"))))
	if not lining:
		ClothLayer.after_chips(f, part, res)   # (and the cloth opens over what the chips took: never a chip under whole cloth)
	# A wearable takes effect AFTER the paid cut. The story director
	# rebuilds HitEvents, and does not emit the duel's landed signal.
	if ev.has_meta(&"tailor_owner") and ev.kind == "cut" and ev.school == "blades" and float(h.impulse) > 0.0:
		var tailor: Object = instance_from_id(int(ev.get_meta(&"tailor_owner")))
		if is_instance_valid(tailor) and tailor.has_method(&"fit_landed") and (float(res.get("dmg", 0.0)) > 0.0 or not res.get("removed", []).is_empty()):
			tailor.fit_landed(f, part, ev.get_meta(&"tailor_contact", ev))
	return res


## A part a spell has just taken off a wizard leaves along the blow's way (wizard.sever_push_mps, a little out from him and
## up) turning about the blade's edge line (wizard.sever_spin_rps), so a gap opens between it and the stump within a few
## frames and it lands clear of him, not in a heap under him (read from 12 m).
static func send_off(p: Variant, h: Dictionary) -> void:
	if not (p is VoxelPart) or not is_instance_valid(p):
		return
	var part := p as VoxelPart
	var way: Vector3 = (h.get("dir", Vector3.ZERO) as Vector3)
	way.y = maxf(way.y, 0.0)
	var out: Vector3 = part.global_position - (part.parent_part.global_position if part.parent_part != null and is_instance_valid(part.parent_part) else part.global_position)
	out.y = 0.0
	var head := part.part_name == "head"
	# (A head sits on the stump it was cut from, between his shoulders: it leaves faster and higher (wizard.sever_head_*),
	# or it rolled against his shoulders and hid the stump, and it read at 12 m as a head still on.)
	var go := way.normalized() + (out.normalized() * 0.5 if out.length() > 0.001 else Vector3.ZERO) + Vector3.UP * (Tuning.f("wizard.sever_head_up") if head else 0.35)
	part.linear_velocity += go.normalized() * Tuning.f("wizard.sever_head_push_mps" if head else "wizard.sever_push_mps")
	var ax: Vector3 = h.get("axis", Vector3.ZERO)
	if ax.length() > 0.001:
		part.angular_velocity += ax.normalized() * Tuning.f("wizard.sever_spin_rps") * TAU
	_cut_flash(part, h)


## A bright line along the blade's edge where a part came off, for a frame or two (wizard.cut_flash_s): the moment it
## goes reads at 12 m. Drawing only (none in a game with no screen).
static func _cut_flash(part: VoxelPart, h: Dictionary) -> void:
	if Fx.current == null or Fx.current.headless or not part.is_inside_tree():
		return
	var ax: Vector3 = h.get("axis", Vector3.ZERO)
	var way: Vector3 = h.get("dir", Vector3.ZERO)
	if ax.length() < 0.001 or way.length() < 0.001:
		return
	ax = ax.normalized()
	way = (way - ax * way.dot(ax)).normalized()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var ln := Tuning.f("wizard.cut_flash_m")
	bm.size = Vector3(ln, 0.006, 0.006)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.93, 0.88)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.current.add_child(mi)
	mi.global_transform = Transform3D(Basis(ax, way.cross(ax).normalized(), way), h.get("point", part.global_position))
	part.get_tree().create_timer(Tuning.f("wizard.cut_flash_s"), true, true).timeout.connect(mi.queue_free)


## The element's side of a hit on `part` at `at` (no blow): what the spell's matter does to the body it touches.
static func element_side(ev: HitEvent, f: Fighter, part: VoxelPart, at: Vector3) -> Array:
	var side := []
	if part.severed or part.missing:   # (as `area`: what is off him or gone takes no element)
		return side
	var m := Matter.current
	var heat := ev.heat
	if ev.kind == "burn" and heat == 0.0 and not ev.has_meta("no_auto_ignite"):
		heat = 1.0
	if heat > 0.0:
		heat *= damage_scale(ev.caster_id, f)
		# (The cloth burns before the skin: where his robe is whole and dry the fire takes it, ClothLayer; wet, it steams;
		# where it is gone, the flesh, as before.)
		if ClothLayer.ignite(f, part, at, heat):
			side.append("burn")
		elif not Fire.add_spot(part, "fire", Tuning.f("matter.burn_spot_s") * heat, at).is_empty():
			side.append("burn")
		if m != null:
			m.add_part(part, "heat", heat)
			side.append("heat")
	elif heat < 0.0:
		var k := -heat
		var t := Tuning.f("matter.chill_s") * k
		part.frozen_until = maxf(part.frozen_until, VoxelPart.clock() + t)
		Fire.add_spot(part, "frost", Tuning.f("matter.frost_spot_s") * k, at)
		if f != null and is_instance_valid(f):
			f.slow(t, Tuning.f("matter.chill_slow"))
		side.append("cold")
		ClothLayer.frost(f, part, at, k)
		if m != null:
			m.add_part(part, "cold", k)
	if ev.wet > 0.0 and m != null:
		m.wet_part(part, ev.wet)
		ClothLayer.soak(f, part, at, ev.wet)
		side.append("wet")
	if absf(ev.charge_e) > 0.0 and m != null:
		var charge := ev.charge_e * damage_scale(ev.caster_id, f)
		m.add_part(part, "charge", charge)
		ClothLayer.scorch(f, part, at, charge)
		side.append("charge")
	return side
