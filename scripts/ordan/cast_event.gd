class_name CastEvent
extends RefCounted
## One cast as it left the wand (docs/DESIGN.md "מהלך הטלה", 4: "שחרור: הקסם יוצא"): what the Caster hands on at the
## release, for the spell's execution (build step 5, scripts/spells/) to build the physical thing from. Not a contract
## (scripts/contracts/ holds those): the SpellSpec and RecognitionResult inside it are. The host re-reads `stroke` and
## trusts only its own result ("לקוח שמשקר"); everything else here is derived from the stroke, the lock and the caster.

var caster: Wizard                 ## who cast it
var slot := 0                      ## his place in the duel (0: A, 1: B)
var spec: SpellSpec                ## the composed spell (Grammar.cast); its extras (Grammar.extras) hold what the contract has no field for
var result: RecognitionResult      ## what the recognizer read from the stroke (for an Echo: the echo reading; the repeated one is results[1])
var results: Array[RecognitionResult] = []
var stroke: Stroke                 ## the stroke as drawn (the net form goes to the host)
var lock_point := Vector3.ZERO     ## where the crosshair locked at the press (the spell's target point)
# The reticle can meet cover at a different angle than the wand tip.
# Keep the original line after release, including tremor, with no target reference.
var sight_dir := Vector3.ZERO
var sight_surface := 0
var lock_normal := Vector3.UP      ## the surface's normal there (a Rune is carved on it, a Wall stands on the floor)
var tip := Vector3.ZERO            ## the wand's tip at the release (where a Bolt leaves, a Burst opens, a backfire explodes)
var aim_dir := Vector3.FORWARD     ## from the tip toward the lock point (unit)
var hand := Stroke.Hand.RIGHT      ## the hand that cast it
var time := 0.0                    ## the caster's clock at the release (seconds, physics time)
var out_time := 0.0                ## when it leaves the wand: the release, or for an Echo casting.echo_preview_s later (its glyph shown first)
var name_local := ""               ## the name as the player reads it (SpellNames, his language); spec.name is the English key
var recognize_us := 0              ## what reading the stroke cost (profiling)
# step 7: what the cast cost him and did to him (ManaPool, CastBody)
var mana_before := 0.0             ## his mana just before the release (the price is mana_before - mana_after, short of mana)
var mana_after := 0.0
var focus_before := 0.0
var focus_after := 0.0
var blood_debt := 0.0              ## the mana he did not have ("הטלה בחוב"): it bled from the casting arm
var wound_bleed := 0.0             ## the bleed that debt opened on his casting forearm
var wand_voxels_lost := 0          ## a backfire chipped the wand's tip
var velocity := Vector3.ZERO       ## his trunk's velocity along the floor at the release (what a running cast carries)
var stance := "standing"           ## the "עמידה" channel at the release (CastContext.STANDING / RUNNING / AIRBORNE)
# draw-then-aim (docs/DESIGN.md "צייר, ואז כוון"; docs/tech/duel_core.md section 4; package A fills them). For a fired form
# lock_point / lock_normal / tip / aim_dir are re-taken AT THE FIRE (the point under the crosshair then); press_point keeps
# where the crosshair was when the stroke began.
var press_point := Vector3.ZERO    ## the crosshair's point at the press (what lock_point was before draw-then-aim)
var charged_at := -1.0             ## the caster's clock when it was charged at the tip (-1: an instant form, never charged)
var fired_at := -1.0               ## the caster's clock when it left the wand (the click, or charged_at + casting.charge_max_s)
var auto_fired := false            ## it left by itself (casting.charge_max_s ran out)
var aim_fn: Callable = Callable()  ## () -> Vector3: the point under the caster's crosshair NOW (a Beam follows it, aim.beam_follow_deg_s)
var held_fn: Callable = Callable() ## () -> bool: the fire button is still held (a Beam lasts while it is)
var fire_stance := ""              ## his stance at the fire (a charged form: the running carry and the airborne launch); "" until fired


# Life may close only the outstanding part of this cast's cut. Track
# reductions, never inherit bleeding added by another spell or attack.
var open_cut := 0.0
var _arm_bleed := 0.0


func price_cut(arm: VoxelPart, amount: float) -> void:
	sync_cut(arm)
	arm.bleed += amount
	open_cut += amount
	_arm_bleed = arm.bleed


func sync_cut(arm: VoxelPart) -> void:
	if not is_instance_valid(arm) or arm.severed or arm.missing:
		open_cut = 0.0
		return
	open_cut = maxf(0.0, open_cut - maxf(0.0, _arm_bleed - arm.bleed))
	_arm_bleed = arm.bleed


func school() -> String:
	return spec.subject if spec != null else ""


func to_dict() -> Dictionary:
	return {"slot": slot, "spec": spec.to_dict() if spec != null else {}, "result": result.to_dict() if result != null else {},
		"lock": [snappedf(lock_point.x, 0.001), snappedf(lock_point.y, 0.001), snappedf(lock_point.z, 0.001)],
		"aim": [snappedf(aim_dir.x, 0.001), snappedf(aim_dir.y, 0.001), snappedf(aim_dir.z, 0.001)],
		"hand": hand, "time": snappedf(time, 0.0001), "name_local": name_local,
		"mana": [snappedf(mana_before, 0.001), snappedf(mana_after, 0.001)], "focus": [snappedf(focus_before, 0.001), snappedf(focus_after, 0.001)],
		"debt": snappedf(blood_debt, 0.001), "wand_lost": wand_voxels_lost, "stance": stance,
		"charged_at": snappedf(charged_at, 0.0001), "fired_at": snappedf(fired_at, 0.0001), "auto": auto_fired, "fire_stance": fire_stance}
