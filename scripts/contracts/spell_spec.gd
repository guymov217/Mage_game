class_name SpellSpec
extends RefCounted
## CONTRACT: a spell as a sentence (docs/DESIGN.md "דקדוק הקסמים"): subject + payload + verb (form) + adverbs (modifiers).
## Grammar.compose(RecognitionResult, CastContext) -> SpellSpec. The spell executor (scripts/spells/) builds the physical
## thing from it. Pure data: no nodes. Everything the executor needs is here, so the host can rebuild it from the stroke alone.

var subject: String = ""           ## school id: the body of the spell and how it moves
var payload: String = ""           ## school id or "": what happens on contact
var form: String = "burst"         ## ending id: burst, bolt, beam, wall, nova, rune, raise, imbue
var polarity: int = 0              ## RecognitionResult.Polarity: push vs pull, heat vs cold, rise vs sink
var name: String = ""              ## generated from the parts ("Steam Lance"); the grimoire may rename it
var combo: String = ""             ## the interaction name for subject+payload ("Steam"), or ""

# adverbs
var size_class: int = 0            ## RecognitionResult.Size
var radius_m: float = 0.5          ## area of effect / missile radius
var speed_mps: float = 0.0         ## missile speed (Bolt), 0 for static forms
var mass_kg: float = 0.0           ## missile mass: with speed it gives the momentum that sets Wrecksmith damage depth
var power: float = 1.0             ## overall multiplier after charge, copies, quality, stance, caps (<= casting.channel_power_cap x base)
var charge: float = 1.0            ## 1 .. casting.charge_power_max
var copies: int = 1                ## 1..3 (dots)
var spread_deg: float = 0.0        ## fan angle between copies
var duration_s: float = 0.0        ## how long it stays (walls, auras, runes, puddles)
var bounces: int = 0               ## extra loops on a missile = bounces
var arc: bool = false

# what it does to the world (from data/schools.json element + payload)
var damage_kind: String = "blunt"  ## cut, stab, blunt, burn, push, none (Wrecksmith damage kinds)
var heat: float = 0.0              ## -1 cold .. +1 hot
var wet: float = 0.0
var charge_e: float = 0.0          ## electric charge
var push: float = 0.0              ## knockback impulse scale

# outcome of the casting itself
var quality: int = 0               ## RecognitionResult.Quality
var perfect: bool = false
var backfire: bool = false         ## explodes at the wand tip at quality.backfire_power
var mana_cost: float = 0.0
var focus_cost: float = 0.0
var blood_debt: float = 0.0        ## mana the caster lacked: paid as a bleeding wound on the casting arm
var homing: bool = false
var hand: int = 1
var color: Color = Color.WHITE     ## the subject school's colour (the wand glows in it)


func to_dict() -> Dictionary:
	return {"subject": subject, "payload": payload, "form": form, "polarity": polarity, "name": name, "combo": combo,
		"size_class": size_class, "radius_m": snappedf(radius_m, 0.001), "speed_mps": snappedf(speed_mps, 0.001), "mass_kg": snappedf(mass_kg, 0.001),
		"power": snappedf(power, 0.001), "charge": snappedf(charge, 0.001), "copies": copies, "spread_deg": spread_deg, "duration_s": snappedf(duration_s, 0.001),
		"bounces": bounces, "arc": arc, "damage_kind": damage_kind, "heat": heat, "wet": wet, "charge_e": charge_e, "push": snappedf(push, 0.001),
		"quality": quality, "perfect": perfect, "backfire": backfire, "mana_cost": snappedf(mana_cost, 0.01), "focus_cost": snappedf(focus_cost, 0.01),
		"blood_debt": snappedf(blood_debt, 0.01), "homing": homing, "hand": hand}
