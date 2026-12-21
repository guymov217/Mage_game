class_name ChargedSpell
extends RefCounted
## A fired form waiting charged at the wand's tip (docs/DESIGN.md "צייר, ואז כוון"; docs/tech/duel_core.md, package A).
## Made by the Caster at the release of a fired form (casting.fired_forms), paid then; it leaves at the fire click
## (Caster.fire) or by itself at the end of the aiming window, toward the point under the crosshair.
## INTERFACE STUB (committed with the plan): package A owns this file and fills it in; package C's HUD and package A's
## reticle read frac_left(); package D's bot reads only what a player sees (the orb's school colour, the wand's direction).

var ev: CastEvent                  ## the cast, paid at the release (ev.charged_at set)
var hand := Stroke.Hand.RIGHT      ## the hand it waits in (its button fires it)
var form := ""                     ## spec.form ("bolt", "beam", "wall", "rune", ...): the reticle's shape
var school := ""                   ## spec.subject: the orb's colour
var t0 := 0.0                      ## the Caster's clock when it was charged
var duration_s := Tuning.f("casting.charge_max_s")  ## captured at release, shared by the ring, hum and auto-fire
var view: Object = null            ## the orb's look (package A asks the VFX for it; never drawn by the duel core itself)


## What anyone can see of it (the foe's eyes, the bot): the orb's school colour and the hand it waits in. Never `ev`.
func seen() -> Dictionary:
	return {"school": school, "hand": hand}


## Seconds left before it fires by itself, at the Caster's clock `now`.
func left_s(now: float) -> float:
	return maxf(0.0, t0 + duration_s - now)


## The fuse: 1 when charged, 0 when it fires by itself (the reticle's 12-tick ring, the orb's motes).
func frac_left(now: float) -> float:
	return clampf(left_s(now) / maxf(duration_s, 1e-6), 0.0, 1.0)
