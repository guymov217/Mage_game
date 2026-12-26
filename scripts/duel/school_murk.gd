extends RefCounted
## Murk and Black Ice. Both keep the original paid, swept Bolt as
## their only hit and use the same supported floor cells as Glaze.
const Frost := preload("res://scripts/duel/school_murk_art.gd")
const FOG := "murk"
const BLACK := "black_ice"
const LAYERS := [FOG, BLACK]
const LIFE_S := 4.0
const TELL_S := 0.42
# Two-seat labs have no group sprint. Ordinary forward pace is about
# 2 m/s. Drawing or carrying a charge lowers it to about 1.4 m/s.
const SLIP_MPS := 1.72
const QUICK_STEP := 0.80
const U := Vector3.UP


static func matches(ev: CastEvent) -> bool:
	var s := ev.spec
	if s == null or s.form != "bolt" or s.subject not in ["ice","shadow"] or s.payload not in ["ice","shadow"] \
			or s.subject == s.payload or s.quality != RecognitionResult.Quality.CLEAN or s.polarity != RecognitionResult.Polarity.NORMAL \
			or s.copies != 1 or s.bounces != 0 or s.homing or s.backfire or not is_finite(s.power) or s.power <= 0.0 \
			or ev.result == null or ev.result.glyphs.size() != 2 or ev.result.echo:
		return false
	var extra := Grammar.extras(s)
	return not extra.get("echo",false) and not extra.has("payload2") \
		and is_equal_approx(float(extra.get("cost_parts",{}).get("tier",0.0)),Tuning.f("combo.tier_cost_control")) \
		and ev.result.glyphs[0].symbol == ("triangle" if s.subject == "ice" else "crescent") \
		and ev.result.glyphs[1].symbol == ("triangle" if s.payload == "ice" else "crescent") \
		and ev.result.glyphs[0].polarity == RecognitionResult.Polarity.NORMAL \
		and ev.result.glyphs[1].polarity == RecognitionResult.Polarity.NORMAL


static func land(flooring, p: SolidPieces.Piece, hit: Dictionary, ticket: Dictionary) -> bool:
	var m: DuelMatch = flooring.duel
	if not hit.first or not is_instance_valid(p.caster) or not flooring.lab._live(p.caster) \
			or p.get_instance_id() != ticket.id or p.cast != ticket.cast or p.school != ticket.school or p.contacts != 1 \
			or p.ward_hit or hit.get("curtain",false) or p.has_meta(&"space_crossed") or p.caster != m.wizard(0).f \
			or p.caster.get_instance_id() != ticket.owner or not flooring.lab._active() or m.opts.get("ranked",false) \
			or m.opts.get("coop",false) or m.opts.get("cup",false) or m.opts.players != 2:
		return false
	var material := FOG if p.school == "ice" else BLACK
	var ground := {}
	flooring.last = {"cast":p.cast,"result":"miss"}
	if hit.body:
		var f: Fighter = hit.fighter
		var part: VoxelPart = hit.part
		if f != m.wizard(1).f or not flooring.lab._live(f) or not is_instance_valid(part) or part.fighter != f \
				or part.missing or part.severed or DuelDodge.passing(f):
			return false
		# Surface rime only. No frozen_until, extra slow, hard joint
		# lock or new shatter target. The slip is this cast's control.
		var cold := float(ticket.power) * Tuning.f("combo.payload_share")
		m.court.matter.add_part(part,"cold",cold)
		ClothLayer.frost(f,part,hit.at,cold)
		if f.on_ground and not m.wizard(1).airborne():
			var base := f.torso.global_position.slide(U) + U * f.ground_level
			if flooring._inside(base) and flooring.lab._clear(f.torso.global_position, base + U * float(flooring.step)):
				ground = flooring._sample(base)
	else:
		ground = flooring._landing(p,hit)
		# No glancing off the paving for another blow beyond the patch.
		p.state = SolidPieces.GONE
		p.fade = 0.0
		if material == BLACK:
			return false
	if not ground.is_empty():
		flooring._lay(p,ground,material,ticket.power)
	return hit.body or not ground.is_empty()


static func dress(flooring, field: Dictionary) -> void:
	var m: DuelMatch = flooring.duel
	field.end = m.clock + LIFE_S
	field.warm = m.clock + TELL_S
	field["revealed"] = false
	if m.headless() or DisplayServer.get_name() == "headless":
		return
	var look := Frost.new()
	m.court.add_child(look)
	look.begin(field.point, flooring.radius, flooring.cell, field.kind == BLACK, TELL_S,
		is_instance_valid(m.court.hud) and m.court.hud.reduce_motion)
	field.art = look


static func counter(flooring, field: Dictionary, school: String, at: Vector3) -> void:
	if school == "fire":
		flooring._remove(field.cast,"melted")
		flooring._note("spell.fire.impact",at,1.14)
	elif school == "light" and not field.revealed:
		# Reveal does not remove the slick, restart it or spend a control.
		field.revealed = true
		if is_instance_valid(field.art):
			field.art.expose()
		flooring.last = {"cast":field.cast,"result":"revealed"}
		flooring._note("cast.spark",at,1.42)


static func cross(flooring, field: Dictionary, f: Fighter) -> void:
	var m: DuelMatch = flooring.duel
	# The legs and torso bob even during a careful shuffle. Require both
	# a committed stride and actual travel in its direction. Partial stick
	# motion and walking with the wand raised count as careful movement.
	var stride := f.last_move.slide(U)
	if stride.length() < QUICK_STEP:
		return
	var speed := Knockback.com_velocity(f).dot(stride.normalized())
	if speed < SLIP_MPS or f.keep_feet_t > 0.0 or f.mods.get("unstoppable",false):
		return
	var duration := float(Tuning.arr("knockback.down_s")[0]) * float(field.factor)
	if not RuneTrap.claim_control(f,duration):
		return
	var id := f.get_instance_id()
	field.spent[id] = true
	flooring.lab.ready_at[f.slot] = m.clock + float(flooring.lab.cfg.cooldown_s)
	# Fall with the runner's own momentum. Register the ordinary rise
	# guard, including the clearance check between two downed bodies.
	f.slip(duration)
	m.court.knock.downs[id] = f
	flooring.last = {"cast":field.cast,"result":"slip","slot":f.slot,"speed":speed,"duration":duration}
	flooring._note("world.column_crack",f.torso.global_position,1.44)
