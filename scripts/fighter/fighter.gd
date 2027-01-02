class_name Fighter
extends Node3D
## A voxel gladiator: ten physical body parts on ball joints, held up and moved by forces the
## way character.js does it (a support spring on the torso, an upright balance torque, legs that
## plant their feet and step with a two-bone solver, hands that follow the mouse on a pane in
## front of the body with a weapon welded in line with the forearm), wounded voxel by voxel.

const BrokenLeg := preload("res://scripts/fighter/broken_leg.gd")
const FineSmooth := preload("res://scripts/fighter/fine_smooth.gd")
const V := 0.055
const STAGE_VOXELS := 1200   # a part's voxels coloured a frame, built staged (build)
const LEG := 16 * V
const TORSO_H := 11 * V
const TORSO_Y := LEG + TORSO_H / 2.0
const HAND_POINT := Vector3(0, -3.3 * V, 0)
const UPPER_LEN := 7 * V
const FORE_LEN := 6.8 * V
const SHOULDER_R := Vector3(-5.5 * V, 0.2725, 0)
const SHOULDER_L := Vector3(5.5 * V, 0.2725, 0)
const ARM_REACH := 0.68
const HIT_SCALE := 0.8
## What a weapon's weight costs in breath (user, weight, B: "heavy should tire"): the work of moving the hand about, and the work of a stroke's tip through the air, are multiplied by
## base + per_kg * the weapon's kilograms (to eight, and to six). They were (0.7, 0.12) and (0.6, 0.25), the swinging of a 9 kg warhammer for ten seconds taking nothing off a man: the
## hand's and the tip's now cost a dagger 1.1 and 1.2 times what they did, a gladius (1.7 kg) 1.3 and 1.6 times, a warhammer (9 kg) 1.9 and 2 times. Only the breath changes: not the aim, not the speed of a stroke.
const WEIGHT_BREATH_HAND := Vector2(0.7, 0.3)
const WEIGHT_BREATH_TIP := Vector2(0.6, 0.6)
## What a man's arm carries (user, weight, C+D: "training with the trainer must really change how heavy a weapon a gladiator can lift and how fast he can swing it"). A weapon asks of the hand
## its weight times how far its centre is from the grip (kg*m: what it hangs with, the moment to be held out). An ordinary man's arm carries CARRY_MOMENT of it, with both hands on the haft
## CARRY_TWO times that, and it goes with his strength (the trainer's Vis in it). A weapon that asks no more than CARRY_FREE of what the arm carries is carried as it always was; for what it
## asks over, the share of itself the arm keeps with it falls (Fighter.carry_share: the ratio of the two to the power -CARRY_Q, from a knee at CARRY_FREE, CARRY_KNEE its sharpness), and that
## share is taken from the arm's strength (Fighter.arm_str: the handling, the clamps, the cap on the turn) and from its function (_drive_arm's af: the shoulder's torque, the hand's pace, the
## support of the weight).
const CARRY_MOMENT := 2.0
const CARRY_TWO := 1.7
const CARRY_FREE := 0.6
const CARRY_Q := 0.75
const CARRY_KNEE := 4.0
## And how far out it asks it (the owner: "a gladiator who swings a greatsword swings it so fast even when he is untrained", "he manages it in one hand, which is not logical at the start of the campaign",
## "why is swinging a hammer harder than swinging a giant sword"): the hang of a weapon alone, its weight times where its centre is from the grip, says a greatsword, whose weight is near the hilt, is as
## easy to carry as a gladius, and its far end went round at 40 m/s (a gladius' at 22). A weapon's weight times its length (kg*m: the burden of it at the end of the arm) over what a light one has (CARRY_REACH_FREE), over CARRY_REACH, over the arm's
## strength (and CARRY_TWO for two hands on the haft), is the second ratio of a weapon, and the share is taken from the larger of the two. A greatsword (4.6 kg, 1.48 m) asks as much as a war hammer
## (8.9 kg, 0.83 m); a gladius, an axe, a mace ask no more than they did.
static var swing_burden_on := true
const CARRY_REACH := 2.08
const CARRY_REACH_FREE := 1.5   # kg*m: what weight times length a weapon may have and ask nothing more (a gladius is 1.34, an axe 1.77, a longsword 3.9, a greatsword 6.8, a war hammer 7.4)
const BLEED_RATE := 0.6
const CLOT_K := 0.06
## The blood a body loses in a step to the bleeding on it (`bleed`, the wounds, arteries and stumps
## added up): a bigger body has more blood to lose and a cut flows as its own size, so a body twice
## a man's loses it half as fast from the same wound, but never none. (It went with the square of the
## size, and with the artery's own flow cut by the size on top of it: a lion boss lost 4 blood in
## 160 s of cuts and a giant next to none, and none of them could bleed to death; user.)
func blood_lost(bleed: float, dt: float) -> float:
	return bleed * BLEED_RATE * float(mods.bleed) / S * dt
## A giant (not a beast) stands on what would fell a man: legs as worked as GIANT_STAND_LEGS of their two, and his blood
## down to GIANT_STAND_BLOOD (a man's 14). He bled down to 14 in under a minute of a greatsword's cuts, 3% of his body gone,
## and went down for it, where he still had the strength to fight on until he bled out (the owner's #137: "the giants are
## hurt and fall off their legs far too easily"; and he still bleeds to death as everyone can, test_bleed_out).
const GIANT_BLEED_S := 1.2
const GIANT_STAND_LEGS := 0.2
const GIANT_STAND_BLOOD := 5.0
## How hard a cut artery bleeds (before BLEED_RATE): the throat's and the trunk's great vessels
## more than a limb's. At 6 for every one (and slow to close) a nick in a thigh bled a gladiator
## white in under half a minute, and the fight was over by it (user: one of them always bleeds
## to death fast, there is no long struggle).
const ARTERY_CORE := 5.0
const ARTERY_LIMB := 4.0
## What pours from Talos' heel once the nail is out (before BLEED_RATE and his size): enough that he is done in half a minute or so.
const PLUG_ARTERY := 14.0
const JAB_TIME := 0.32
const CRUSH_SLOW := 3.0   # a colossus's crush (bot `crush`) is a punch this many times slower: the fist has the length of him to come down
const LEG_MASS := 0.5
## How hard the body is pulled back over its planted feet (14 in the web game, whose legs are
## stiff joint motors; torque-driven legs lag their targets, so less here).
const ANCHOR_K := 4.0
const CENTER_K := 3.0
const STANCE_K := 2.5   # how hard the hips are drawn over the foot that bears the weight
const FOOT_HOLD := 900.0  # a planted foot's grip on the sand
const LEG_WN := 30.0
## How much of the leg drive pushes back on the torso (Rapier's joint motors are solved with the
## joints; a torque drive's full reaction fights the balance when the body lies on its side).
const LEG_REACT := 0.35
const GRAVITY := 9.81
const UP := Vector3.UP
const GRIP_Q := Quaternion(Vector3(1, 0, 0), PI)
## A bow is not a blade (character.js BOW_Q): its arrow direction (+x) runs along the forearm
## toward the target and the stave (+y) stands across it.
const BOW_Q := Quaternion(Vector3(1, 0, 0), PI) * Quaternion(Vector3(0, 0, 1), PI / 2.0)

static func grip_q(w) -> Quaternion:
	return BOW_Q if w and str(w.design.get("shoots", "")) == "arrow" else GRIP_Q

## A two-hander held from the left side is held in the left hand as the mirror of the right
## hand's hold: the hands change over as the mirror of the grip they had (switch_two_side), and
## held as one hand holds a blade, the forearm and the elbow would have to wring themselves half a
## turn round on it.
const MIRROR_GRIP_Q := Quaternion(Vector3(0, 0, 1), PI)
func hold_q(side: String, w) -> Quaternion:
	return MIRROR_GRIP_Q if side == "L" and two_side == "L" and w != null and not is_bow(w) else grip_q(w)

## The hand that goes on the haft below the guard hand (two_side): the other one.
func two_off() -> String:
	return "L" if two_side == "R" else "R"

static func is_bow(w) -> bool:
	return w != null and str(w.design.get("shoots", "")) == "arrow"
var behind_t := {"R": 0.0, "L": 0.0}
var wedge_t := {"R": {}, "L": {}}   # a foe's part the blade has been pressed into, and for how long
var unwedge := []                   # [weapon, part, until, at most until]: let through a moment to come free
const SKINS := [0xe0b48c, 0xc68e5e, 0x9a6440, 0x6e4529, 0xf1c9a5, 0xb98a5e, 0x4f3220, 0xd9a07c]

signal died(fighter: Fighter, cause: String)
signal hit_taken(fighter: Fighter, info: Dictionary)
signal raged(fighter: Fighter)
## Stone has begun on one of his parts (on), or a group of him is flesh again (not on): Match makes the dust and the sound and tells the guests.
signal stoned(fighter: Fighter, part: VoxelPart, on: bool)
## Parts of stone broke and crumbled (Stone.break_part): which (by their place in `parts`), where the blow was and the way it went; Match tells the guests.
signal stone_broke(fighter: Fighter, part_indices: Array, at: Vector3, dir: Vector3)
signal note(fighter: Fighter, text: String)   # a word for the player about his own fighter
signal took_up(fighter: Fighter, w: Weapon)    # a hand closed on a weapon's grip (G) and has it
signal lodged(fighter: Fighter, w: Weapon, what: String, at: Vector3)   # "in" a blow left it in him, "free" wrenched out of him

var display_name := "Gladiator"
var slot := 0
var team := 0
## A man at a stall of the yard (its menu is open: the shop, the smith, the physician, the trainer, the gate) cannot be hurt: no
## blow, blast, arrow or fall touches him (Match.set_stall; the guests are told in his grip number).
var untouchable := false
var team_color := Color(0.627, 0.125, 0.125)
var skin := Color(0.878, 0.706, 0.549)
var is_bot := false
var face_ids: Array = []          # his eyes, mouth, face paint, hair and eye colour as he chose them (Physique.FACES), drawing only
var kind := "fighter"
var mods := {"bodyScale": 1.0, "strength": 1.0, "speed": 1.0, "toughness": 1.0, "bleed": 1.0, "accel": 1.0, "unstoppable": false, "drunk": 0.0}
var foe_dmg := 1.0   # his blows land this much harder (a foe of a party's bout: Data.duel's party_dmg, read in Combat._blow)
var S := 1.0                      # his size in the world: what every length, mass and force of his body goes by
## (ORDAN, scripts/ordan/growing_wizard.gd) What a living wizard has grown by since he was built (1: as he was born). His bodies themselves are scaled by it, so
## a length in a part's own frame (pa, ca, half_ext, hand_point, a voxel, a wound) never changes and goes with Sb; the same length told in the world goes with S or is
## multiplied by `grown`.
var grown := 1.0
var Sb := 1.0                     # the size his parts were built at (S / grown)
var growing: RefCounted = null    # what makes him grow (GrowingWizard.Man), null while he is as he was born
var MS := 1.0
var build_pref := ""   # the build he chose to be drawn in (Your gladiator; Physique.build_of)
var main_id := ""      # the weapon he came in with (Physique.build_of: a heavy one, a heavy man)
var boss := false

var yaw := 0.0
var state := "stand":          # stand | down | rising | dead
	set(v):
		state = v
		alive = v != "dead"
## Whether he lives: kept with `state` as it is written (it was a function asked of `state` at every reading, and it is read some hundreds of times a step: by the
## match's loop, the bots looking for a foe, the combat for every contact).
var alive := true
var down_timer := 0.0
var rise_t := 1.0
var rise_q0 = null
## On his knees of his own will: a man who has given himself up and begs for his life (Social.yield_pose asks `kneel` of him; the owner: "when they give in they are to go down on their
## knees and beg"). It is the middle of a man's getting up, held: at KNEEL_AT of a rise his thighs are upright, his shins lie on the sand behind him and his trunk is bowed forward a
## little (his head at 1.1 m of his 1.6); at KNEEL_BOW it is bowed low (0.8 m). He goes down to it in KNEEL_DOWN_S from his feet, bows and comes up again every KNEEL_BOW_S while he begs,
## and stands up as any man does when nothing asks it of him any more. Only one asked to kneel is touched by it: a rise is otherwise as it was.
const KNEEL_AT := 0.64
const KNEEL_BOW := 0.5
const KNEEL_DOWN_S := 0.7
const KNEEL_BOW_S := 2.6
var kneeling := false
var kneel_t := 0.0
var rise_stall := 0.0   # how long the rise has been over and he is not up (held by something: RISE_STALL)
var tilt_t := 0.0
var stood_at := -99.0
## When something from outside last shook him (a blow, a shove, a blast). A man on his feet goes
## over by tipping only for such a cause: his own stoop to a low guard, the weight of what he
## holds, or a foot caught on what lies in the way never throws him (user: never, whatever lies
## in his way or however low he takes his blade). He rights himself instead.
var jolt_t := -99.0
const JOLT_GRACE := 1.2
## The most a man's trunk bends forward of its own (a stoop to a low guard, a crouch, a lunge),
## well short of where he would tip over: lower than that he bends his knees (user: reaching low
## with a sword, or a sword and a dagger, he bent right over and fell on the sand).
const LEAN_MAX := 0.75
var blood := 100.0
var stamina := 100.0
var stagger := 0.0:
	set(value):
		if value>stagger and has_meta(&"ord_steady_hum"):
			var song: Node = get_meta(&"ord_steady_hum")
			if is_instance_valid(song) and song.steadies(self):
				return
		stagger = value
var daze_t := 0.0:   # rocked by a blow (a fist on the jaw): his hands and his feet answer less for a moment
	set(value):
		if value>daze_t and has_meta(&"ord_steady_hum"):
			var song: Node = get_meta(&"ord_steady_hum")
			if is_instance_valid(song) and song.steadies(self):
				return
		daze_t = value
var concussion := 0.0
var pain := 0.0
var time := 0.0
var gait_phase := 0.0
var kick_timer := 0.0
## A push kick (user, #352: a long press of the kick's key is a hard kick to the belly, not a charged one; tests/test_push_kick.gd): the key still down as the knee comes up holds the kick there,
## the knee up and the heel drawn in, and past PUSH_ARM s of the press it goes out by itself, at its one strength; let go before that it is the plain kick. `kick_wind` 0: not held (the plain
## kick), 1: held now, 2: going out; `kick_hold` how long it has been held past the knee (s); `kick_push` 1 for a push kick, 0 a plain kick (Combat reads it).
var kick_wind := 0
var kick_hold := 0.0
var kick_push := 0.0
var kick_side := "R"   # the leg that kicks: the right standing, walking the one that is behind (_kick_leg)
var kick_e0 := 0.0   # the kick's clock (s into it) as it was let go
var kick_key := false   # the kick's key was down at the last step of a kick: the foot does not strike while the knee comes up to be held (kick_strike)
var kick_landed := false   # a push kick has landed (it is one blow: the foot pressed on the man goes on to no more, Combat)
var stomp_at = null   # where a kick begun over a man lying at his feet comes down (a stamp), or null
var punt_at = null    # where a colossus's low kick sweeps through a man standing before him (a punt), or null
const KICK_TIME := 0.42      # a kick, from the knee coming up to the foot set down (s)
var kick_wn := 1.0           # how fast the kicking leg goes to its pose this beat (of LEG_WN)
## A front kick's pose `e` seconds into it: [the thigh raised forward (rad), the knee's bend (rad),
## how fast the leg is driven to it]. The weight goes onto the other foot as the knee comes up
## (the chamber), the foot is driven out fast, drawn back in to the chamber, then set down.
static func kick_pose(e: float) -> Array:
	if e < 0.12:
		return [lerpf(0.4, 1.15, PD.smooth(0.0, 0.1, e)), 1.8, 1.0]
	if e < 0.24:
		return [1.45, 0.05, 1.25]
	if e < 0.34:
		return [1.05, 1.6, 1.2]
	return [0.35, 0.5, 0.8]
const PUSH_AT := 0.11        # the kick's clock (s into it) where a held key stops it: the knee is up, the foot not yet driven out
const PUSH_ARM := 0.30       # a key held this long (s from the press) is a long press: the push kick goes out by itself, nothing grows with the hold
const PUSH_HOLD := PUSH_ARM - PUSH_AT   # that, held past the knee coming up
const PUSH_COST := 10.0      # the breath a push kick takes over the kick's twelve
const PUSH_DRIVE := 1.4      # how much faster the leg is driven out for a full push (of a plain kick's)
const PUSH_THRUST := 0.03    # how long the knee takes to be whipped out to straight (s): all but at once, the motor does the rest (it drives a joint no faster than 16 rad/s)
const PUSH_OUT := 0.30       # the clock (s into the kick) the foot stays out to, and after it is drawn back
const PUSH_KNEE := 2.2       # how high the thigh is held in the wind-up (rad from hanging: 126 degrees, the knee up over the hip by 0.26 m)
const PUSH_FOLD := 2.4       # and how far the knee is bent in it (the heel drawn in under the knee, the foot near the hip: the foot comes out of it at his belly)
const PUSH_STRAIGHT := 0.1   # and what it is driven out to (not locked: a leg thrown out dead straight, the trunk upright, was a plank)
const PUSH_THIGH_OUT := 1.75 # the thigh comes down to this (rad: a quarter turn and a little over level) as the knee is whipped out, the foot going out at a man's belly and not up at his chest (the trunk is leaning back through it: PUSH_LEAN_OUT)
const PUSH_DROP := 0.14      # in this long (s)
const PUSH_LEAN := 0.35      # how far back the trunk leans (rad) at a full wind-up, and
const PUSH_LEAN_OUT := 0.2   # how far back it leans (rad) as the foot is driven out: the body behind the foot is a line leaning away from it, not a trunk standing upright over a leg held out (user: it looked silly)
const PUSH_HEAD := 0.7       # how much of that lean the head takes back (it was tipped back with the trunk, up at the sky), so that his eyes stay on the man he kicks
## How far his trunk leans (rad, forward positive) for a push kick: back as the knee is drawn up (the leg can be raised the higher for it, and the wind-up is seen to swing), and back
## still as the foot is driven out.
func _push_lean() -> float:
	if kick_wind == 1:
		return -PUSH_LEAN * PD.smooth(0.0, 1.0, kick_hold / (PUSH_HOLD * 0.5))
	if kick_wind == 2 and kick_push > 0.0:
		return -PUSH_LEAN_OUT * kick_push * (1.0 - PD.smooth(PUSH_OUT - 0.1, PUSH_OUT + 0.05, KICK_TIME - kick_timer))
	return 0.0
## The leg that kicks. Standing: the right, as it always was. Walking or running, the one that is behind: the foot that is ahead (or in the air, mid-step, coming down ahead) is the one that
## carries him, and the one left behind is free to come up. A body let go on over a foot left behind it sinks over it and pitches forward, the knee does not come up and the kick goes out
## low, at a man's shins (user: a push kick in a step could not be lifted: the right leg kicked whichever foot was down).
func _kick_leg() -> String:
	var v := Vector3(torso.linear_velocity.x, 0.0, torso.linear_velocity.z)
	if v.length() < KICK_MOVING:
		return "R"
	var d := v.normalized()
	var ahead := {}
	var air := {}
	for sd in ["R", "L"]:
		var ft = feet.get(sd)
		var th: VoxelPart = _legs[sd][0]
		var sh: VoxelPart = _legs[sd][1]
		if ft == null or th.severed or sh.severed or sh.hanging or leg_func(sd) < 0.3:
			ahead[sd] = INF   # (a leg that cannot kick does not)
			air[sd] = false
			continue
		air[sd] = bool(ft.swing)
		var at: Vector3 = (ft.anchor as Vector3) if not ft.swing else (sh.global_transform * Vector3(0, -4 * V * Sb, 0))
		ahead[sd] = (at - torso.global_position).dot(d)
	return kick_leg_of(float(ahead["R"]), float(ahead["L"]), bool(air["R"]), bool(air["L"]))
## The rule alone: each foot's place ahead of his trunk (m, along the way he goes; INF for a leg that cannot kick) and whether it is in the air (a step: it will come down ahead of where it is, and
## counts as KICK_STEP m farther on); the one behind kicks, the right where there is nothing between them.
static func kick_leg_of(ahead_r: float, ahead_l: float, air_r: bool, air_l: bool) -> String:
	var r := ahead_r + (KICK_STEP if air_r else 0.0)
	var l := ahead_l + (KICK_STEP if air_l else 0.0)
	return "L" if l < r else "R"
const KICK_STEP := 1.0
const KICK_MOVING := 0.6     # the pace (m/s) from which a man is walking and not standing, for _kick_leg
## How much of his walk a man has left in a push kick, from the knee held up to the foot set down: he stands on the one foot for it. (Walking on at his pace, the body ran on over the foot that
## carried it, sank and pitched forward; a run left the kick at the sand.)
const PUSH_STILL := 0.25
## A push kick is on (the knee held, or the foot going out): he stands on the one foot for it (PUSH_STILL).
func _push_planted() -> bool:
	return kick_timer > 0.0 and (kick_wind == 1 or (kick_wind == 2 and kick_push > 0.0))
## A push kick is over: the foot is set down as a step, from where it is to where he stands (his neutral), and not left to plant wherever the swing of the leg left it (half a metre behind him,
## after the kick: the leg was whipped back and the man stood on in a stagger, the foot trailing).
func _kick_end() -> void:
	var ft = feet.get(kick_side)
	var sh: VoxelPart = _legs[kick_side][1]
	if ft == null or sh.severed or _legs[kick_side][0].severed:
		return
	ft.from = sh.global_transform * Vector3(0, -4 * V * Sb, 0)
	ft.s = 0.0
	ft.swing = true
## How far a push kick's knee is drawn up to the height of his waist, `w` (0..1) of the way to the held pose: all the way by two fifths of it.
static func kick_raise(w: float) -> float:
	return PD.smooth(0.0, 0.4, w)
## The held pose of a push kick, `w` (0..1) of the way to it: the knee drawn up high, over the height of his hip, the heel in, the leg coiled to be driven out at a man's waist.
static func kick_wind_pose(w: float) -> Array:
	return [lerpf(1.15, PUSH_KNEE, kick_raise(w)), lerpf(1.8, PUSH_FOLD, PD.smooth(0.0, 1.0, w)), 1.0]
## Whether the kicking foot strikes now: on its way out and out (not as the knee comes up, nor
## drawn back in or set down; nor while a push kick is wound up and held); a stamp, once it is driven down. For the combat.
func kick_strike() -> bool:
	if kick_timer <= 0.0 or kick_wind == 1:
		return false
	if stomp_at != null or punt_at != null:
		return kick_timer <= STOMP_CHAMBER + 0.03
	var e := KICK_TIME - kick_timer
	if kick_wind == 2 and kick_push > 0.0:
		return e >= PUSH_AT and e < PUSH_OUT + 0.04 and not kick_landed
	# (Not before the knee is up while the key is down: it winds the kick up there, and a foot still drawn up that touched a man a pace off landed a plain blow before the push kick.)
	if kick_wind == 0 and kick_key and e < PUSH_AT:
		return false
	return e >= 0.1 and e < 0.3
const STOMP_BELOW := 0.25     # how far under the hip what lies before him is for a stamp (m, at S 1)
const STOMP_CHAMBER := 0.26   # a stamp's knee is up until the kick's clock is down to this (of 0.42 s)
const STOMP_LIFT := 0.45      # how high over the man the foot is drawn up (m, at S 1)
const STOMP_DRIVE := 0.45     # how far into him it is driven (m, at S 1): still going hard when it lands
## A colossus (a giant bare-handed over men a third his size: Polyphemus, mods.colossus) stamps on a man
## standing before him as on one lying, and kicks low through one, a punt: the knee comes up slowly (a
## man sees the foot rise over him, the wind-up of both runs at COLOSSUS_WIND of a man's pace) and then
## it comes down, or sweeps through, as fast as any kick.
const COLOSSUS_WIND := 0.35
const COLOSSUS_SMALL := 1.8   # a man this many times smaller than he is is stamped on standing
const PUNT_BACK := 0.45       # how far behind the hip the foot is swung back for a punt (x S)
const PUNT_DROP := 0.78       # and how far under the hip it is held there (x S: a little off the sand)
const PUNT_THROUGH := 0.4     # how far past the man's middle the foot is swept (x S)
var push_t := 0.0
var kills := 0
var last_attacker: Node = null
var injury := 0.0
var gravity := 9.81              # the Emperor may decree otherwise
# Wrestling and showing off (social.gd).
var holding = null              # {side, target (entity), part, joint, t, extra, limb}
var grabbed_by: Node = null
var pinned_arm := ""
var thrown_t := 0.0
var reel_v := Vector3.ZERO       # (ORDAN, Knockback's stagger) the way and speed his feet go with a push for reel_t, easing to nothing
var reel_t := 0.0
var reel_s := 0.0
var reel_turn := 0.0             # (and how far it turns his trunk, rad, given and taken back over reel_t: a hit on the shoulder)
var rock_roll := Vector3.ZERO    # visual roll in radians about the push, only for a standing wizard
var reel_tilt := Vector3.ZERO    # (and how far it leans his trunk back, world axis x rad, given in a fifth of reel_tilt_s and taken back)
var reel_tilt_t := 0.0
var reel_tilt_s := 0.0
var reel_tilt_rise := 0.2        # (the share of reel_tilt_s the lean takes to reach its peak: a rock's snap is quicker)
var reel_turn_t := 0.0           # (the turn's own time: front-loaded, most of it in its first reel_turn_rise s, then his balance takes it back)
var reel_turn_s := 0.0
var reel_turn_rise := 0.15
var legs_loose_t := 0.0          # (ORDAN, Knockback: thrown) his hips and knees are driven at legs_loose_k of their strength this long:
var legs_loose_k := 1.0          # (they trail and whip behind his trunk, no plank in flight)
var keep_feet_t := 0.0           # (ORDAN, Knockback: a warded push) while > 0 a blow's own stagger does not fell him (fall() unforced is refused)
var arm_slack_t := 0.0           # (ORDAN, Knockback) his arms go slack (arm_slack_k of their strength) this long, the last arm_slack_back s coming back
var arm_slack_back := 0.0
var player := false              # a man's own fighter, his or a guest's (not a bot's)
var sturdy_arms := false         # a player's arm cracks before it breaks (Match sets it, not at Extreme): see ARM_CRACK_GRACE
var grip_when_broken := false     # a broken arm keeps what its hand holds (an Ordan wizard's wand: "זרוע שבורה עדיין מטילה")
var struck_frame := -10          # the physics frame a foe's weapon last pressed on him (VoxelPart)
var beast_frame := -10           # the physics frame a beast's body last struck him, not holding him (VoxelPart)
var v_free := Vector3.ZERO       # his trunk's speed before it did
var w_free := Vector3.ZERO       # and its turn
var fell_with_arm := {}          # side -> the Weapon that fell to the sand with the arm cut off holding it
var thrown_by: Node = null
var shove_cool := 0.0
var shove_t := 0.0
var taunt_t := 0.0
var taunt_pose := 0.0
var limp := false
var played_dead := 0.0
var carrying := 0.0
var emote_t := 0.0
var emote_kind := -1
# What pots, nets and arrows do to a man (throwables.gd).
var slow_timer := 0.0
var slow_factor := 1.0
var ripple_braced := false
var net_timer := 0.0
var bee_timer := 0.0
var swarmed := 0.0       # a honey pot's bees on him (Throwables.hives): a bot swats at them
var wine_timer := 0.0
var armor_kg := 0.0      # what the armour on him weighs now (plates knocked off lighten it)
var _armor_dirty := true
var sober_drunk := 0.0   # how drunk he was before the wine (mods.drunk goes back to it)
var help_t := 0.0        # a friend is helping him up: he rises twice as fast

## Wine: full breath at once, and a little drunk for ten seconds.
func drink_wine() -> void:
	stamina = breath_cap()
	if wine_timer <= 0.0:
		sober_drunk = float(mods.get("drunk", 0.0))
	wine_timer = 10.0
	mods.drunk = maxf(sober_drunk, 0.3)

## A friend's hand (and his bandage): down, he is up in half the time.
func help_up() -> void:
	help_t = 3.0
	if state == "down":
		down_timer = minf(down_timer, 0.5) if can_stand() else down_timer
var body := {}                    # Body: old wounds, lost limbs, prosthetics, eyes (the campaign)
var fixed_hand := {"R": false, "L": false}   # a blade arm: the weapon cannot leave that hand
var eye_floor := 0.0
var stuck_load := 0.0              # the weight of the blades stuck in him               # an eye lost: the aim never quite steadies
var crawling := false
var eye_hurt := 0.0
var enraged := false   # a giant with an eye put out fights on in a blind rage to the end of the bout
const RAGE_SIZE := 1.5   # from this size up an eye put out enrages instead of stunning
## Stone (stone.gd): how many of his parts are turned to stone (0 for most men); `petrified`: all of him is, a statue, frozen
## where he stood and out of the bout till it lets go; `stone_freeze`: whether his parts are held still then (a guest's copy
## of a man is drawn from the host's snapshots and is not).
var stone_n := 0
var petrified := false
var plug_out := false   # Talos' nail is out of his heel (mods.plug; MonsterLook.plug_cells)
var stone_freeze := true
var eye_cells: Array = []   # the head's voxels around the eyes, on the face (big ones only)
var strip_clock := 0.0
var crawl_phase := 0.0
var stance_h := 0.0     # the hip height the planted leg gives (world y of the torso)
var lowered := -1.0     # a big man's hips let down to a stoop (and up out of it) at a pace the legs can hold, -1 when not stooping: see control
var hop_phase := 0.0   # on one leg he hops: 0..1 through each hop
var on_ground := true  # this step: the trunk held up by the legs over the sand (not in the air)
var cut_force := 99.0   # how hard the blow being dealt with cut (J x hardness x sharpness)
var _cut_left := 1.0   # how much of the limb is left across the blade's cut being dealt with (apply_hit, break_loose)
var throwing := {"R": false, "L": false}   # that arm winding up or letting go a throw
var thrust_amt := {"R": 0.0, "L": 0.0}   # how far that hand is driving a thrust (0 none)
var throw_pose := {"R": false, "L": false}   # a spear in the throwing hand, wound up or let go
var throw_hold := {"R": 0.0, "L": 0.0}       # how far that hand has shifted its hold on a spear to throw it: 0 its grip .. 1 its balance
var throw_fore := {"R": Vector3.ZERO, "L": Vector3.ZERO}   # the line that forearm lies on, elbow to hand, with a spear held to be thrown (the body's frame)
var throw_loose := {"R": false, "L": false}   # that fist is loose on a spear held to be thrown: the shaft turns in it (_throw_grip), the wrist holds its line (_drive_shaft)
var throw_loose_t := {"R": 0.0, "L": 0.0}     # for how long it has been loose with the throw given up
var thrust_aim := {"R": null, "L": null}   # {dir, k}: the line a thrust holds the blade on
var thrust_line := {"R": null, "L": null}   # {o, dir, t}: a thrust's line in the body's frame
var spear_true := {"R": 0.0, "L": 0.0}   # a couched spear's line turned by what it misses by aside (_spear_trued)
var thrust_ext := {"R": 0.0, "L": 0.0}   # how far along that line the hand is driven now
const THRUST_DRAW := 0.12   # s drawing the hand back along the line
const THRUST_DRIVE := 0.14   # s driving it out to the end of the arm
const THRUST_OVER := 0.3    # past the arm's reach, the body leaning in after it (0.15 left a stab from a raised guard 5 cm past where it began, user)
const THRUST_CHAMBER := 0.2   # at most this far (times the body's scale) drawn back along the line before the drive
const LUNGE_TIME := 0.3    # s of the drive the body lunges in behind the point
const LUNGE_BOOST := 0.8   # how much faster than a walk the lunge carries him
var thrust_lean := 0.0
var chop_mem := {"R": 0.0, "L": 0.0}   # a downward chop, held a moment after the hand slows   # how far into the stab the body leans now (0..1)
var throw_anim = null            # {side, phase: "wind" | "follow", t}: the throwing arm's swing
var held_item = null             # {"type", "id", "node"}: a pot readied in the free hand
var net_mesh: MeshInstance3D = null

var parts: Array = []
var by_name := {}
var torso: VoxelPart
var head: VoxelPart
var arm := {}
var weapons := {"R": null, "L": null}
var weapon_joints := {"R": null, "L": null}
var stowed := {"R": null, "L": null}   # a weapon put out of sight while that hand throws a pot (Fighter.stow)
var two_handed := false
## The hand at the guard with both on one haft: "R", the left below it at the pommel or the butt
## (as most men hold a two-hander), or "L", held from the left side: J changes the hands over, the
## left at the guard and the right below it (user: hold it in both hands from the left side too).
## The main hand's button, wheel and thrust key go to whichever hand that is.
var two_side := "R"
var net_two_side := "R"   # a guest's copy (status)
var feet := {"L": null, "R": null}
var stance := {"L": Vector2.ZERO, "R": Vector2.ZERO}   # each foot's rest off from under its hip (forward, outward; x S): a guard's lead foot forward
## How a man stands when he is still (Options > Fighting stance; one setting for the whole match, read by Match.setup: a guest only draws what the host simulates). The light stance, the one the
## owner kept of the three he tried: the foot on the shield's side set forward and the other back, a little wider, the knees bent (the head 4 cm lower), the trunk turned a little on to the foe
## and leaned in. It comes as he comes to a stop, goes as he walks (all gone at STANCE_GONE m/s) and is not there in a kick, a fall, a faint or a stone, on a giant, or on a man who holds a weapon
## in both hands: a two-hander's stand is a narrow one (with the stance on, a man with a zweihander or a warhammer was set walking, to his left, at a third of a metre a second with nobody
## touching him, and a walk once begun goes on, the stance taken away or not: tests/test_stance.gd). `lead` and `rear` foot (m, x S), `wide` (m, each foot out), `twist` (rad), `crouch` (of a
## full crouch) and `lean` (rad).
static var stance_level := 0
static var stance_default_word := "off"   # what the stance is when the player has not said: the game sets "light" (main.gd); the tests and the probes stay as men always stood
const STANCE_NAMES := ["off", "light"]   # (as the option is kept; "medium" and "strong", tried and let go, read as light)
const STANCES := [
	{"lead": 0.0, "rear": 0.0, "wide": 0.0, "twist": 0.0, "crouch": 0.0, "lean": 0.0},
	{"lead": 0.16, "rear": 0.12, "wide": 0.03, "twist": 0.35, "crouch": 0.12, "lean": 0.04},
]
const STANCE_GONE := 1.4
var stance_k := 0.0       # how much of it he has now (0..1)
var stance_live := false  # the feet's rest is off the ground floor, and must be put back to it when the stance goes
var stance_tries := {"L": 0, "R": 0}   # how often each foot has been set toward its mark since he stopped (a mark out of the leg's reach is stepped at a few times, not for ever)
const STANCE_TRIES := 3
## A player's man with nobody touching him stands where he is (user, #426 and #429: "the player drifts to the left when he stands without moving"). The gait takes a man over 0.25 m/s for
## one who walks and steps his feet on ahead of whatever speed it finds, and a walk once begun goes on with nothing asked of it: the sway of a heavy man, a shove, a landing, a hand held out to the
## side, the stance's lean were each enough to start it (a warhammer shoved hard went on at 0.40 m/s for good, a ram at 0.51, a ram with its arms out to one side at 0.45). So a man who is a human's,
## standing on the sand with no key down and nothing else walking him and no foe within IDLE_FOE m (`idle_ok`: the match says so, a bot's and an autopilot's never; a fight's own dynamics, a blow's push and
## a beast's jaws, are as they were), after IDLE_AFTER s of it and below IDLE_GAIT m/s, is told to the gait as still: his feet stay where they are (and are brought back under him if they are out), and
## what moves him on from there is a push at his feet, which still steps. A shove above that speed and a walk that is being stopped are as they were too.
const IDLE_AFTER := 0.35
const IDLE_GAIT := 0.8
const IDLE_FOE := 4.0
var idle_ok := false      # the match's word that the rule may be asked of this man now: a human's, with no foe near (Match sets it every few steps; false for everyone else)
var idle_t := 0.0         # how long he has stood with no key down (s)
## The level an option's word stands for (anything else is no stance).
static func stance_level_of(word) -> int:
	var w := str(word)
	return 1 if w == "light" or w == "medium" or w == "strong" else 0
func _stance_params() -> Dictionary:
	return STANCES[clampi(stance_level, 0, STANCES.size() - 1)]
func _stance_target() -> float:
	if stance_level == 0 or state != "stand" or not alive or petrified or kick_timer > 0.0 or S >= 1.3 or two_handed:
		return 0.0
	return clampf(1.0 - Vector2(torso.linear_velocity.x, torso.linear_velocity.z).length() / STANCE_GONE, 0.0, 1.0)
## The foot that goes forward: the one on the shield's side (the shield before him), the left otherwise.
func _stance_lead() -> String:
	var wr = weapons.get("R")
	return "R" if wr != null and wr.is_shield else "L"
## The trunk turned so that the lead side is the near one to the foe (rad about the vertical).
func _stance_twist() -> float:
	return -signf((_legs[_stance_lead()][0] as VoxelPart).pa.x) * float(_stance_params().twist) * stance_k
## His feet's rest at this step: the lead foot forward, the other back, both a little out, as far as he has the stance; and a man who has stopped sets his feet in it, one at a time, and
## does not wait for them to be a long step out.
func _stance_feet(t_pos: Vector3, yaw_q: Quaternion, standing: bool, grounded: bool, rising: bool) -> void:
	var sc := _stance_params()
	var lead := _stance_lead()
	var rear := "L" if lead == "R" else "R"
	stance[lead] = Vector2(float(sc.lead), float(sc.wide)) * stance_k
	stance[rear] = Vector2(-float(sc.rear), float(sc.wide)) * stance_k
	stance_live = stance_k > 0.0
	if stance_k < 0.3:
		stance_tries.L = 0
		stance_tries.R = 0
	elif stance_k > 0.8 and standing and grounded and not rising and kick_timer <= 0.0:
		for sd in [lead, rear]:
			var ftp = feet[sd]
			var os2 := "L" if sd == "R" else "R"
			var fo = feet[os2]
			if ftp == null or fo == null or ftp.swing or fo.swing or _legs[sd][1].severed or _legs[os2][1].severed or int(stance_tries[sd]) >= STANCE_TRIES:
				continue
			var th0: VoxelPart = _legs[sd][0]
			var nb := t_pos + yaw_q * Vector3(th0.pa.x * grown * 1.15 + signf(th0.pa.x) * (stance[sd] as Vector2).y * S, 0, (stance[sd] as Vector2).x * S)
			if Vector2(ftp.anchor.x - nb.x, ftp.anchor.z - nb.z).length() > 0.09 * S:
				stance_tries[sd] = int(stance_tries[sd]) + 1
				ftp.swing = true
				ftp.from = ftp.anchor
				ftp.s = 0.0
				ftp.half = int(floor(gait_phase / PI))
				break
var v_smooth := Vector3.ZERO
var hand_lead := {"R": null, "L": null}
var lead_vel := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var prev_target := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var target_vel := {"R": Vector3.ZERO, "L": Vector3.ZERO}
var aim_q := {"R": null, "L": null}
var aim_tw := {"R": 0.0, "L": 0.0}
var stroke_dir := {"R": null, "L": null}   # a bot's stroke: which way it is going, across the blade
var stroke_idle := {"R": 0.0, "L": 0.0}
const TWO_HAND_TWIST := 0.22   # how far the shoulders turn with a two-handed stroke, per unit of the pane across
const TWO_HAND_TRUNK := 1.8   # how much harder the trunk holds upright with both hands on a haft
## A player's trunk holds itself where it is told as a spring does, and stands off that place by what leans on it (the weight of the weapon, a haft held out to one side): the greatsword's man ran
## rolled four degrees to his left and the sword-and-shield man stood five degrees over to his right (user, #430: "the players still lean a little to the left when standing, and lean to the left when
## moving"). What the trunk has been standing off by about the way he faces, the roll, is held and asked for as well, UPRIGHT_KI of it a second, let go again at UPRIGHT_LEAK a second and never more
## than UPRIGHT_MAX rad, so that what it stands off by is a twentieth of what it was. It is one angle about the way he faces as he faces it, so it turns with him.
## Learnt only while the trunk is quiet (UPRIGHT_CALM rad/s and below, in proportion) and nearly where it is told (UPRIGHT_NEAR rad off in the roll), on its feet and going where he asks: a blow, a shove,
## a fall, a stroke, a wall or a body he walks against is not a lean to be corrected (pressed to the arena's wall for five seconds it had learnt all it was let, and the man rolled 21 degrees the other way
## when he came off it). A player's man only (`player`; a bot's and a beast's fights are as they were). The turn of the shoulders about the vertical is NOT held: the dozen degrees a haft turns them to his
## left are what the drawn guard arm bends its wrist against (`_swivel_drawing`: held square, the forearm lay along the haft in 23 of 64 poses, with the turn in 11).
const UPRIGHT_KI := 6.0
const UPRIGHT_LEAK := 0.3
const UPRIGHT_MAX := 0.2
const UPRIGHT_NEAR := 0.2
const UPRIGHT_CALM := 1.0
var upright_roll := 0.0   # (rad) the roll the trunk is asked for besides what it is told (see UPRIGHT_KI)
## And the hips, a player's: drawn over the middle of the feet as a spring is, they stand off it by what pushes them (a haft held out to his right and his other hand across to it: 8 cm to his left with
## the greatsword, the spear, the warhammer), the head with them. What they have stood off by sideways is held and asked for as well (CENTER_KI a second, let go at CENTER_LEAK, never more than
## CENTER_MAX m; learnt on the same terms as the roll's, and while the hips are within CENTER_NEAR m of the middle).
const CENTER_KI := 2.0
const CENTER_LEAK := 0.3
const CENTER_MAX := 0.15
const CENTER_NEAR := 0.15
var center_i := 0.0   # (m, to his left of the feet's middle in the yaw frame's x) what the hips are asked to stand over besides the middle
const JUMP_V := 4.3   # m/s: the push of a jump, his whole weight behind it (sound legs)
const HELD_STILL := 0.6   # the hand's mark moving slower than this (pane a second): held, not swung
const STROKE_REACH := 0.97   # of the arm's length the back hand may be asked to reach in a stroke
var twist_two := 0.0
var net_two_handed := false   # a guest's copy: the host has both his hands on one haft (status)
var arrow_pick := ""          # the special arrow picked from the bag for the bow (kit id, Throwables.ARROWS); "" plain arrows (status: a guest's copy)
var two_front = null   # both hands on one haft: where the off hand should hold it this step
var two_main = null    # and the main hand (for the tests)
var two_gap = null     # the off hand's place from the main hand, along the blade's line
var grip_wait := 0.0   # H pressed with the haft's other end behind him: the off hand reaches for it in front, and takes it once it is there
var grip_gentle := false   # (that reach after a weapon taken up by hand: the off hand closes on the haft only once it is on it)
## The off hand means to be on the main weapon's haft: a two-hander in both hands, or H pressed.
## Let go of it for a moment (dragged round behind his back in a wide stroke, a weapon taken up
## while the stroke went on) it goes after the haft and takes it again as soon as it can, for as
## long as it takes, instead of giving up after a second and a half and leaving him swinging a
## two-handed sword in one hand (user video 1026). Only H, the weapon leaving the hand, something
## put in the off hand or that arm hurt past holding ends it.
var grip_want := false
var forearms_pass := false   # the forearms let each other by: the off hand going to the haft beside the other fist, and holding it there
var haft_behind_t := 0.0    # how long the off hand on the haft has been dragged behind his back
var reach := {"R": null, "L": null}   # G: a hand on its way to a weapon's grip, or closed on it and turning it into the fist
var stoop := 0.0            # bent down to a grip low by his feet (0..1): the reach sets it every step
var grab_bend := 0.0        # bent down to a man below him, to take hold of him or land a fist on him (0..1): see _drive_arm
var grab_deep := 0.0        # bent right over to a man on the sand while the hand is still above him with the stoop at its fullest (0..1): the trunk leans farther out, see control
var grab_low := false       # a hand sent down to him this step (the bend is let go of when none is)
var arm_strain := {"R": 0.0, "L": 0.0}   # how far each hand is held off its mark (m): pulling on a weapon stuck fast
var wrench_t := {"R": 0.0, "L": 0.0}     # how long that hand has been pulling on a weapon stuck in a body
var body_mass := 70.0   # the fighter's own body (kg), from the support spring
var ground_level := 0.0   # the sand under the fighter, from the stance ray
var prev_vy := 0.0        # the torso's fall speed last step (a hard landing hurts)
var land_sag := 0.0       # how far the knees are giving under his weight just now (a landing, a footfall)
var air_time := 0.0       # how long his feet have been off the sand
var lame := ""            # (ORDAN: the side of a wizard's broken leg while he stands on the other: he limps on it, BrokenLeg.dip, he does not hop)
var air: RefCounted = null   # (ORDAN: AirBody, a wizard's: how he holds himself while something throws or lifts him, and how he lands)
var jump_t := 0.0         # a jump of his own under way: the one time his feet leave the sand standing
## Standing, a foot is always on the sand (user: never in the air unless thrown): both soles this
## far over the ground under them and the hips are brought down at once.
const FOOT_AIR := 0.015
## How fast (m/s, x the root of his size) a big man lets his hips down to a stoop and up out of it, and the
## most the hips may lag the height they are being let to (m): the legs hold the trunk within a quarter of
## a metre of it; farther off it was in the air, and fell.
const STOOP_RATE := 0.72
const STOOP_LAG := 0.2
## The gait's numbers (tuned with tests/feetlab.gd against the time both feet are off the sand):
## how far the planted leg may reach (of its length), the step's clearance (walking, more at a
## run), how far behind a foot is left before it comes off the sand, how high over its plant a
## foot counts as not yet down.
static var GAIT := {"reach": 0.94, "arc": 0.04, "arc_run": 0.03, "behind": 0.97, "down": 0.012, "touch": 0.01, "run_stride": 1.0, "walk_stride": 0.66}
var last_move := Vector3.ZERO   # where he is trying to go this step (world), for whatever holds him
var pace_now := 1.0   # his speed this step as a share of the plain walk (2.1 m/s) or run (3.8): everything in `speed` but the base

## What a guest's model of him walks by (MovePredictor): `pace_now` while he walks on his own legs, 0 when he does not (down or
## getting up, held, rolled, netted, staggering, hopping on one leg). In the air (a jump) the pace is still his: the walk is not
## steered there, and the model goes on as he was going (`in_air`).
func walk_pace() -> float:
	if state != "stand" or hop_phase > 0.0 or net_timer > 0.0 or stagger > 0.25:
		return 0.0
	if grabbed_by != null and is_instance_valid(grabbed_by):
		return 0.0
	for m in ["beast_hold", "rolled_by"]:
		if has_meta(m) and is_instance_valid(get_meta(m)):
			return 0.0
	return pace_now * (PUSH_STILL if _push_planted() else 1.0)   # (standing to a push kick he is held to a quarter of his walk, and the guest's model of him with it)

## Off the sand for long enough to be in a jump or a fall, not a stride's flight: nothing steers him there.
func in_air() -> bool:
	return not on_ground and air_time > 0.1
var aim_w := {"R": Vector3.ZERO, "L": Vector3.ZERO}     # how fast the aim is turning (rad/s)
var elbow_prev := {"R": null, "L": null}
var hand_input := {"R": {"x": 0.1, "y": 0.1}, "L": {"x": -0.35, "y": 0.1}}
var hp_prev := {"R": Vector2(0.1, 0.1), "L": Vector2(-0.35, 0.1)}   # the hand's mark last step, for the breath a swing costs
var hp_vel := {"R": Vector2.ZERO, "L": Vector2.ZERO}
var handling := {"R": 1.0, "L": 1.0}
var jab_t := {"R": 0.0, "L": 0.0}
var jab_len := {"R": JAB_TIME, "L": JAB_TIME}   # how long that hand's punch takes (a colossus's crush is a slow one: CRUSH_SLOW)
var fist_home := {"R": 0.0, "L": 0.0}   # a punch's way back to the guard, still to go (s)
var jab_twist_was := 0.0   # the trunk's turn behind a punch, as it was asked the step before (rad)
var jab_next := {"R": false, "L": false}   # a punch asked for while that hand's last was on its way home
var fist_swing := {"R": 0.0, "L": 0.0}   # how much longer the hand counts as swung by its owner (s): fist_strike
var mark_was := {"R": null, "L": null}   # the hand's mark over the body the step before
const FIST_SWING_V := 1.5   # how fast the mark has to be sent over the body to be a swing (m/s, at S 1)
const FIST_SWING_T := 0.15  # and how long after that the hand still is one (it trails its mark)
var swing_hold := {"R": 0.0, "L": 0.0}   # seconds the elbow stays set after a fast stroke
var swing_reach := {"R": 0.0, "L": 0.0}   # how far a swung weapon's hand is put out to the end of the arm (0..1)
var pane_prev := {"R": null, "L": null}  # last step's hand on the pane (what the mouse asked)
## A man's own marks come in as fast as his screen draws (his mouse is read once a frame) or a
## guest's packets arrive, not every step of the physics: at 60 a second the mark stood still one
## step and jumped two the next, and the hand, the blade and the elbow's set went with it, swung
## and held by turns (user: a stroke in both hands, the arms and the sword flicker). Each mark is
## eased onto where it is sent over MARK_EASE seconds, which spreads every jump over the steps
## between them; a bot's marks move every step and are taken as they are.
## (Kept in full: a mark held still comes through as it was sent, to the last digit.)
const MARK_EASE := 0.03
var mark_eased := {"R": null, "L": null}
func _ease_mark(side: String, hp: Dictionary, dt: float) -> Dictionary:
	if not player:
		return hp
	var tx := float(hp.get("x", 0.0))
	var ty := float(hp.get("y", 0.0))
	var was = mark_eased[side]
	if was is Array:
		var k := 1.0 - exp(-dt / MARK_EASE)
		tx = float(was[0]) + (tx - float(was[0])) * k
		ty = float(was[1]) + (ty - float(was[1])) * k
	mark_eased[side] = [tx, ty]
	var out := hp.duplicate()
	out.x = tx
	out.y = ty
	return out
var hand_on_head := {"R": false, "L": false}   # (ORDAN, HatGesture) this hand is laid on his own bare head: not kept out of it
var power_now := false                     # the swing button, this step (for the hand's target)
var low_hand := 0.0
var shoulder := {"R": SHOULDER_R, "L": SHOULDER_L}
var hand_point := HAND_POINT
var torso_y := TORSO_Y
var arm_reach := ARM_REACH
var gaze = null                 # a world point the head turns to (bots)
var off_goal = null             # a world point the free off hand reaches for: a bow's string, a crossbow's to cock
var space: PhysicsDirectSpaceState3D

# ---------- Building ----------

static var _listed := {}   # skin|colours|gore -> {part name -> {d, voxels, packed}}: build
const LISTED_MAX := 24
func build(spawn: Vector3, yaw_: float, loadout: Dictionary, opts := {}) -> void:
	Greedy.core()   # (the C++ core looked for before his first step: his drives read it where it is kept, Greedy.nc)
	display_name = opts.get("name", display_name)
	slot = int(opts.get("slot", 0))
	team = int(opts.get("team", slot))
	is_bot = bool(opts.get("bot", false))
	boss = bool(opts.get("boss", false))
	if opts.has("team_color"):
		team_color = opts.team_color
	skin = Color.hex(int(opts.get("skin", SKINS[slot % SKINS.size()])) << 8 | 0xff)
	build_pref = str(opts.get("build", ""))
	main_id = str(loadout.get("main")) if loadout.get("main") is String else ""
	for k in opts.get("mods", {}):
		mods[k] = opts.mods[k]
	S = float(mods.bodyScale)
	Sb = S
	grown = 1.0
	MS = pow(S, 2.5)
	hand_point = HAND_POINT * S
	shoulder = {"R": SHOULDER_R * S, "L": SHOULDER_L * S}
	arm_reach = ARM_REACH * S
	torso_y = TORSO_Y * S
	yaw = yaw_
	name = display_name.replace(" ", "_")
	var yaw_q := Quaternion(UP, yaw)
	var sk_lin := skin.srgb_to_linear()
	var plain_insides := Anatomy.gore() == "reduced"
	var tm_lin := team_color.srgb_to_linear()
	# Built a part a frame (Match.spawn_fighter_staged: a man brought in while a fight goes on,
	# out of the world until he is whole): in one frame, a whole man was a stop of a quarter of a
	# second, every time training brought the next foe in as one died (user: the frames dropped
	# as men bled and burnt to death).
	var staged := bool(opts.get("staged", false))
	if staged:
		await get_tree().process_frame   # (not in the frame that brought him in: a death, a round's end)
		if not is_inside_tree():
			return
	# What a body's voxels are listed as is the same for every man of the same skin and colours
	# (and gore): listed once, kept, with what each part works out of them (VoxelPart.setup):
	# a tenth of a second of every man's coming in (user: the frame rate drops as a foe comes
	# into a fight).
	var list_key := "%s|%s|%s" % [skin.to_html(), team_color.to_html(), str(plain_insides)]
	if not _listed.has(list_key):
		if _listed.size() >= LISTED_MAX:
			_listed.clear()
		_listed[list_key] = {}
	var listed: Dictionary = _listed[list_key]
	for d in Data.body_parts:
		var voxels := []
		var have = listed.get(d.name)
		if not (have is Dictionary and is_same(have.d, d) and (have.voxels as Array).size() == (d.voxels as Array).size()):
			have = null
		else:
			voxels = have.voxels
		for v in (d.voxels if have == null else []):
			if staged and voxels.size() % STAGE_VOXELS == STAGE_VOXELS - 1:
				if not await Physique._frame(self):   # (his trunk's thousands of voxels over a few frames)
					return
			var c: Color
			var kind := 2
			match int(v[3]):
				1:
					c = (sk_lin * float(v[4])).linear_to_srgb()
					kind = 0
				2:
					c = (tm_lin * float(v[4])).linear_to_srgb()
					kind = 1
				_:
					c = Color.hex(int(v[4]) << 8 | 0xff)
					kind = VoxelPart.kind_of_body_color(c)
			# Only how he looks: muscles, a nose, folds in the cloth, whites to the eyes.
			if int(v[3]) == 1 or int(v[3]) == 2:
				var lin := c.srgb_to_linear()
				var k := style_shade(d.name, int(v[0]), int(v[1]), int(v[2]), d.grid, int(v[3]))
				c = Color(lin.r * k, lin.g * k, lin.b * k).linear_to_srgb()
				c = _grain(c, d.name, int(v[0]), int(v[1]), int(v[2]), int(v[3]))
				# Sandal straps laced up the lower shin, over the skin.
				if int(v[3]) == 1 and d.name.begins_with("shin") and _strap(int(v[0]), int(v[1]), int(v[2]), d.grid):
					c = _grain(Color.hex(0x5c3b22ff), d.name, int(v[0]), int(v[1]), int(v[2]), 0)
					kind = VoxelPart.kind_of_body_color(c)
			elif d.name == "head" and int(v[4]) == 0 and int(v[2]) == int(d.grid[2]) - 1 and (int(v[0]) == 2 or int(v[0]) == 7) and int(v[1]) >= 6 and int(v[1]) <= 7:
				c = Color(0.9, 0.88, 0.82)
			elif kind == 2 and organ_of(v) == Anatomy.NONE:
				c = _grain(c, d.name, int(v[0]), int(v[1]), int(v[2]), 0)   # worn leather
			c.a = 1.0
			var organ: int = int(v[6]) if v.size() > 6 else 0
			if organ != Anatomy.NONE and not Anatomy.is_bone(organ):
				kind = 9
				if plain_insides:
					c = Color.hex(0x9e1b1bff)
			voxels.append([v[0], v[1], v[2], c, v[5], kind, organ])
		if have == null:
			have = {"d": d, "voxels": voxels}
			listed[d.name] = have
		var p := VoxelPart.new()
		var m: float = float(d.mass) * MS * (LEG_MASS if d.leg else 1.0)
		p.setup(self, d, voxels, S, m, have)
		p.linear_damp = 0.1
		p.angular_damp = 1.5 if d.name == "torso" else (3.0 if d.name == "head" else 0.6)
		p.collision_layer = VoxelPart.LAYER_BODY
		# (The legs never trip on the chips of voxel knocked off in a fight: stood on, a pebble of
		# one lifted the foot off its footing.)
		p.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | (0 if d.leg else VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS)
		add_child(p)
		var pos := Vector3(float(d.pos[0]), float(d.pos[1]), float(d.pos[2])) * S
		p.global_transform = Transform3D(Basis(yaw_q), spawn + yaw_q * pos)
		parts.append(p)
		by_name[d.name] = p
		if d.parent != null:
			p.parent_part = by_name[d.parent]
			p.parent_part.child_parts.append(p)
		if staged and not await Physique._frame(self):
			return
	torso = by_name.torso
	head = by_name.head
	_count_organs()
	arm = {"R": {"upper": by_name.upperArmR, "fore": by_name.forearmR}, "L": {"upper": by_name.upperArmL, "fore": by_name.forearmL}}
	# A body does not pass through itself: only parts joined to each other (they overlap at the
	# joint) ignore one another, and the two legs while he is up (a stride brushes one past the
	# other). The joints have a body's limits, so a joined part cannot fold into its neighbour.
	for a in parts:
		for b in parts:
			if a != b and (a.parent_part == b or b.parent_part == a or (_is_leg(a) and _is_leg(b))):
				a.add_collision_exception_with(b)
	for p in parts:
		if p.parent_part:
			_make_pin(p)
	# (A face is painted, not worn: his eyes, his mouth, paint and scars, the colour of his hair
	# and of his eyes, Physique. First: the hair he wears is the colour he chose.)
	for id in loadout.get("armor", []):
		if Physique.FACES.has(String(id)) and not face_ids.has(String(id)):
			face_ids.append(String(id))
	for p in parts:
		for id in loadout.get("armor", []):
			_add_armor(p, id)
	if opts.get("body") is Dictionary:
		apply_body(opts.body)
	if String(mods.get("look", "")) != "":
		MonsterLook.paint_face(self, String(mods.look))
		MonsterLook.paint_body(self, String(mods.look))
	if mods.get("plug") != null and by_name.has(String(mods.plug)):
		(by_name[String(mods.plug)] as VoxelPart).spurt_kind = "ichorspurt"   # (what pours from Talos' heel is molten gold, not blood)
	# How he is drawn (Options: the gladiators' look). Drawing only.
	if staged:
		await Physique.dress(self, "", true)
		if not is_inside_tree():
			return
	else:
		Physique.dress(self)
	# A giant of myth is struck where he is drawn, in any look (FineBody.fit_giant), and a man as his build is sculpted (fit_man).
	FineBody.fit_giant(self)
	FineBody.fit_man(self)
	var main = loadout.get("main")
	var off = loadout.get("off")
	# A blade arm carries its own blade; a hook carries nothing.
	for side in ["R", "L"]:
		var fore: VoxelPart = arm[side].fore
		if fore.prosthetic == "blade":
			equip(side, blade_arm(fore.pro_level))
			fixed_hand[side] = true
		if fore.prosthetic != "":
			if side == "R":
				main = null
			else:
				off = null
	if main is String:
		main = Data.preset(main)
	if off is String:
		off = Data.preset(off)
	if main is Dictionary and not main.is_empty():
		equip("R", main)
		# A two-hander takes both hands only when nothing was given for the other one: a
		# longsword with a dagger is held in one hand, the dagger in the other (H joins them).
		if main.get("twoHanded", false) and not (off is Dictionary and not off.is_empty()) and off_hand_free() and weapons.R.two_hand_off() != null:
			two_handed = true
			_guard_two_hander(weapons.R)
			_attach_off_hand(weapons.R)
	if off is Dictionary and not off.is_empty() and not two_handed and not weapons.L:
		equip("L", off)
	for w in weapons.values():
		if w and Combat.current:
			w.clear_spawn(Combat.current.fighters)

static func organ_of(v: Array) -> int:
	return int(v[6]) if v.size() > 6 else 0

## A voxel's own small difference from its neighbours, the same every time it is built (and on
## every machine): skin a touch lighter or darker here and there and now and then a little
## ruddier, cloth woven (alternate threads catch the light), leather worn unevenly.
static func _grain(c: Color, part: String, x: int, y: int, z: int, type: int) -> Color:
	var h := (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ part.hash()
	var r1 := float(h & 1023) / 1023.0 * 2.0 - 1.0
	var r2 := float((h >> 10) & 1023) / 1023.0
	var lin := c.srgb_to_linear()
	var k := 1.0
	match type:
		1:
			k = 1.0 + 0.07 * r1
			if r2 > 0.94:
				lin = Color(lin.r * 1.05, lin.g * 0.96, lin.b * 0.93)
		2:
			k = (1.045 if (x + y + z) % 2 == 0 else 0.955) * (1.0 + 0.03 * r1)
		_:
			k = 1.0 + 0.08 * r1
	return Color(lin.r * k, lin.g * k, lin.b * k).linear_to_srgb()

## Where a sandal's straps cross the shin: two bands round it above the sole and a lacing
## crossed up the front, as far as the bottom of the calf.
static func _strap(x: int, y: int, z: int, g: Array) -> bool:
	if y < 4 or y > 8:
		return false
	if y == 4 or y == 7:
		return true
	var front := z == int(g[2]) - 1
	return front and ((x + y) % 4 == 0 or (x - y + 16) % 4 == 0)

## The shading painted on a body voxel (skin type 1, cloth type 2), as a brightness factor on
## its colour: the brow, nose and chin of the face; pecs, breastbone, abs and navel on the chest,
## the spine and shoulder blades behind; limbs lighter toward the top, kneecaps; cloth in folds
## with a darker hem. Front is +z. Only the look: nothing reads it back.
static func style_shade(part: String, x: int, y: int, z: int, g: Array, type: int) -> float:
	var gx := int(g[0])
	var gy := int(g[1])
	var gz := int(g[2])
	var front := z == gz - 1
	var back := z == 0
	var side := x == 0 or x == gx - 1
	var k := 1.0
	if type == 2:
		if (front or back) and x % 4 == 0:
			k *= 0.92
		if side and y % 4 == 0:
			k *= 0.93
		if part.begins_with("thigh") and y == 10:
			k *= 0.72
		return k
	if side:
		k *= 0.93
	match part:
		"head":
			if front:
				if (x == 4 or x == 5) and y >= 4 and y <= 6:
					k *= 1.08
				elif (x == 3 or x == 6) and y == 4:
					k *= 0.86
				elif y == 8:
					k *= 0.9
				elif y <= 1:
					k *= 0.92
			elif back:
				k *= 0.92
		"torso":
			var mid := x == 7 or x == 8
			if front:
				if y == 15 and x >= 2 and x <= 13 and not mid:
					k *= 0.84
				elif (y == 17 or y == 18) and not mid and x >= 2 and x <= 13:
					k *= 1.04
				elif mid and y >= 10 and y <= 17:
					k *= 0.9
				elif (y == 10 or y == 12) and x >= 4 and x <= 11:
					k *= 0.9
				elif mid and y == 9:
					k *= 0.78
				if y == 20:
					k *= 1.05
			elif back:
				if mid and y >= 8 and y <= 20:
					k *= 0.9
				elif y >= 16 and y <= 18 and ((x >= 3 and x <= 5) or (x >= 10 and x <= 12)):
					k *= 1.05
				elif y == 15 and ((x >= 3 and x <= 5) or (x >= 10 and x <= 12)):
					k *= 0.9
		_:
			k *= 0.94 + 0.08 * float(y) / float(maxi(1, gy - 1))
			if part.begins_with("shin") and front and y >= 13 and (x == 3 or x == 4):
				k *= 1.07
	return k

## Takes up a new set of arms where he stands (bought at the smith in the yard): what is in his
## hands now is put away, the new ones are in them at once.
func rearm(main, off) -> void:
	for side in ["R", "L"]:
		var old: Weapon = weapons[side]
		if old and not fixed_hand[side]:
			release(side)
			if Combat.current:
				Combat.current.loose_weapons.erase(old)
			old.queue_free()
	if main is String:
		main = Data.preset(main)
	if off is String:
		off = Data.preset(off)
	# (A hook or a blade arm holds nothing it is given: as at the start of the bout.)
	if arm.R.fore.prosthetic != "":
		main = null
	if arm.L.fore.prosthetic != "":
		off = null
	if main is Dictionary and not main.is_empty() and not weapons.R:
		equip("R", main)
		# A two-hander takes both hands only when nothing was given for the other one: a
		# longsword with a dagger is held in one hand, the dagger in the other (H joins them).
		if main.get("twoHanded", false) and not (off is Dictionary and not off.is_empty()) and off_hand_free() and weapons.R.two_hand_off() != null:
			two_handed = true
			_guard_two_hander(weapons.R)
			_attach_off_hand(weapons.R)
	if off is Dictionary and not off.is_empty() and not two_handed and not weapons.L:
		equip("L", off)

## The blade the physician rivets to a stump: a short, broad iron blade on a socket.
const BLADE_ARM := {"name": "Blade arm", "kind": "weapon", "sharpness": 0.85, "voxels": [
	[0, 0, 0, "iron", "grip"], [0, 1, 0, "iron", "grip"], [0, 2, 0, "iron", "grip"], [-1, 3, 0, "iron", "blunt"], [0, 3, 0, "iron", "blunt"], [1, 3, 0, "iron", "blunt"],
	[0, 4, 0, "steel", "edge"], [0, 5, 0, "steel", "edge"], [0, 6, 0, "steel", "edge"], [0, 7, 0, "steel", "edge"], [0, 8, 0, "steel", "edge"], [0, 9, 0, "steel", "edge"],
	[0, 10, 0, "steel", "edge"], [0, 11, 0, "steel", "edge"], [0, 12, 0, "steel", "edge"], [0, 13, 0, "steel", "edge"], [0, 14, 0, "steel", "edge"], [0, 15, 0, "steel", "edge"],
	[0, 16, 0, "steel", "edge"], [0, 17, 0, "steel", "edge"], [0, 18, 0, "steel", "point"]]}

## The blade arm as the smith has worked it (Body.PRO_STEPS): keener at each step.
static func blade_arm(level: int) -> Dictionary:
	var d: Dictionary = BLADE_ARM.duplicate(true)
	d.sharpness = minf(1.0, float(BLADE_ARM.sharpness) + 0.05 * clampi(level, 0, 2))
	return d

## The body a campaign has left him (Body): old wounds as healed dents, lost limbs gone with
## their stumps closed, prosthetics where the physician fitted them, a lost or a glass eye.
func apply_body(b: Dictionary) -> void:
	body = Body.sanitize(b)
	for n in body.scars:
		var p: VoxelPart = by_name.get(n)
		if p:
			# The last fight's wounds are still open: dents, till the physician closes them. Every older
			# one (and each he has had stitched) has healed over into a scar: a mark on the skin at the
			# heart of it and, if it was a hard blow, a tiny dent (user: a big dent is a disadvantage to
			# the man who has it, and a big scar looked huge).
			var open := {}
			for i in body.get("fresh", {}).get(n, []):
				open[int(i)] = true
			var dents := []
			var healed := []
			for i in body.scars[n]:
				(dents if open.has(int(i)) else healed).append(int(i))
			if not dents.is_empty():
				p.scar(dents)
			if not healed.is_empty():
				p.heal_scar(healed)
	# The last fight's wounds are still open: blood round each, not yet the pink of a scar.
	for n in body.get("fresh", {}):
		var fp: VoxelPart = by_name.get(n)
		if fp and not (body.fresh[n] as Array).is_empty():
			var c := Vector3.ZERO
			for i in body.fresh[n]:
				c += fp.local_of(int(i))
			c /= float(body.fresh[n].size())
			fp.wound(c, fp.vf * fp.part_scale * (2.5 + sqrt(float(body.fresh[n].size())) * 0.6), "blood")
	for n in body.missing:
		var p: VoxelPart = by_name.get(n)
		if p and not p.missing:
			_make_missing(p)
	for n in body.prosthetics:
		var p: VoxelPart = by_name.get(n)
		if p:
			_fit_prosthetic(p, String(body.prosthetics[n]), Body.pro_level(body, n))
	for s in body.eyes:
		var ev := Body.eye_voxels(head, s)
		if body.eyes[s] == "glass":
			for i in ev:
				head.colors[i] = Color(0.86, 0.9, 0.95) if head.fy[i] % 2 == 1 else Color(0.25, 0.42, 0.6)
			head.refresh_colors(ev)
			eye_floor += 0.08
		else:
			head.scar(ev)
			eye_floor += 0.3
	# Bones broken in an earlier fight and not set since: as broken as they were.
	for k in body.get("fractures", {}):
		var lv := int(body.fractures[k])
		match String(k):
			"skull":
				skull_fracture = mini(lv, 2)   # (never open: only an arm or a leg breaks out through the skin)
				skull_cracked = true
			"ribs":
				ribs_broken = lv
			"pelvis":
				pelvis_f = 0.5
			_:
				var bp: VoxelPart = by_name.get(k)
				if bp and not bp.missing and not bp.severed and bp.prosthetic == "":
					if lv >= 3 and not can_break_open(bp):
						lv = 2
					bp.fracture = lv
					if lv >= 2:
						bp.fractured = true
						_set_broken(bp, Vector3.ZERO, lv)
						if lv == 3:
							bp.show_bone(Vector3.ZERO)
	# A brain hurt in an earlier fight and not made whole since (only the Elixir does it): as hurt as it was, a bruise that
	# does not heal, and the ringing it leaves (_brain_changed).
	var brain_was := Body.brain_hurt(body)
	if brain_was > 0.0 and get("kind") != "beast":
		organ_bruise[Anatomy.BRAIN] = minf(0.9, float(organ_bruise.get(Anatomy.BRAIN, 0.0)) + brain_was)
		_brain_changed()
	# Limbs left stone by an earlier fight and not woken since (the physician does it): as stone as they were, at once and with no dust.
	for g in body.get("stone", {}):
		Stone.petrify(self, String(g), -1, null, true)
	for p in parts:
		if p.alive_count < p.fx.size() or p.prosthetic != "":
			p.resync_later()

## A limb lost in an earlier fight: not there at all, and the stump long since healed.
func _make_missing(part: VoxelPart) -> void:
	var stack := [part]
	while not stack.is_empty():
		var p: VoxelPart = stack.pop_back()
		p.missing = true
		p.severed = true
		p.hp = 0.0
		p.visible = false
		p.freeze = true
		p.collision_layer = 0
		p.collision_mask = 0
		if p.joint:
			p.joint.queue_free()
			p.joint = null
		stack.append_array(p.child_parts)
	var par: VoxelPart = part.parent_part
	if par and not par.missing:
		var pt := par.anchor_point(part)
		var r := par.vf * par.part_scale * 2.6
		var near := []
		for i in par.voxels_within(pt, r):
			par.colors[i] = par.colors[i].lerp(VoxelPart.SCAR, 0.6)
			near.append(i)
		par.refresh_colors(near)

## A prosthetic in the part's place: the part is reshaped as the physician's work and works only
## so well (VoxelPart.function), and it does not bleed. Each piece made of what it is made of (the
## shader's kinds: leather, iron, bronze, wood), round where a limb is round, from the stump down
## to where the hand or the foot was: a blade arm a tapering iron socket, riveted, with a bronze
## ferrule the blade sits in (a thin rod stopping short of the blade left a hole in the arm, user);
## a hook a rod from an iron collar to a curved hook; a peg a turned wooden leg with an iron shoe
## in a hooped wooden cup. All in a leather cuff strapped over the stump, buckled in bronze.
func _fit_prosthetic(p: VoxelPart, kind: String, level := 0) -> void:
	p.prosthetic = kind
	p.pro_level = level
	p.missing = false
	var drop := []
	var paint := []
	for i in p.fx.size():
		var cell = prosthetic_cell(kind, p.fx[i], p.fy[i], p.fz[i], p.grid, level)
		if cell == null:
			drop.append(i)
			continue
		p.colors[i] = cell[0]
		p.kinds[i] = int(cell[1])
		paint.append(i)
	p.refresh_colors(paint)
	p.refresh_kinds(paint)
	p.remove_voxels(drop, false, false)
	p.pro_full = p.alive_count
	p.bleed = 0.0
	p.artery = 0.0

const PRO_LEATHER := Color(0.50, 0.32, 0.17)
const PRO_STRAP := Color(0.28, 0.17, 0.09)
const PRO_IRON := Color(0.40, 0.34, 0.28)
const PRO_STEEL := Color(0.50, 0.45, 0.39)
const PRO_RIVET := Color(0.70, 0.63, 0.50)
const PRO_BRONZE := Color(0.72, 0.50, 0.22)
const PRO_WOOD := Color(0.55, 0.37, 0.20)
const PRO_WOOD_DARK := Color(0.43, 0.28, 0.15)

## One cell of a prosthetic (a part's grid cell x, y, z; y 0 the hand's or the foot's end): its
## colour and kind (VoxelPart.kinds: 1 the matte leather of a cuff, 4 bronze, 5 wood, 13 forged
## iron: leather drawn as kind 2 shone the blue of the sky on every face turned up to it), or
## null where nothing of it is. Only the look and the shape; what it does is VoxelPart.function's.
static func prosthetic_cell(kind: String, gx: int, y: int, gz: int, grid: Vector3i, level := 0):
	var cell = _prosthetic_cell(kind, gx, y, gz, grid)
	if cell == null or level <= 0:
		return cell
	# The smith's work shows: refitted, its bands, rivets and buckle bronze; a master's work, the
	# iron hammered and polished bright, the buckle gilt.
	var c: Color = cell[0]
	var k: int = cell[1]
	if k == 13 and (c.is_equal_approx(PRO_RIVET) or y == int((grid.y - 1) * 0.72)):
		return [PRO_BRONZE if level == 1 else PRO_GILT, 4]
	if k == 4 and level >= 2:
		return [PRO_GILT, 4]
	if k == 13 and level >= 2:
		return [c.lerp(PRO_POLISHED, 0.55), 13]
	return cell

const PRO_GILT := Color(0.86, 0.68, 0.30)
const PRO_POLISHED := Color(0.62, 0.60, 0.56)

static func _prosthetic_cell(kind: String, gx: int, y: int, gz: int, grid: Vector3i):
	var x := float(gx) - (grid.x - 1) * 0.5
	var z := float(gz) - (grid.z - 1) * 0.5
	var r := sqrt(x * x + z * z)
	var top := grid.y - 1
	var half := minf(grid.x, grid.z) * 0.5
	var cuff_from := int(top * 0.72)
	var shade := 0.96 + 0.04 * float((gx * 7 + y * 3 + gz * 5) % 3)   # a little life in a flat colour
	if y >= cuff_from:
		# The cuff: a round cup over the stump, a band of iron at its rim, a strap round it buckled
		# in bronze at the front. An arm's is leather; a peg's a wooden bucket of staves, hooped.
		if r > half - 0.05:
			return null
		if y == top - 1:
			if gz == grid.z - 1 and absf(x) < 1.0:
				return [PRO_BRONZE, 4]
			return [PRO_STRAP * shade, 1]
		if kind == "peg":
			if y == cuff_from or y == cuff_from + 3:
				return [PRO_IRON * shade, 13]
			var stave := int(floor((atan2(z, x) + PI) / (TAU / 12.0))) % 2
			return [(PRO_WOOD if stave == 0 else PRO_WOOD_DARK) * shade, 5]
		if y == cuff_from:
			return [PRO_IRON * shade, 13]
		return [PRO_LEATHER * shade, 1]
	match kind:
		"blade":
			# A socket of iron tapering from the cuff to the end, the blade's grip in its mouth.
			var rad := 1.6 if y <= 2 else (2.2 if y <= 5 else 2.6)
			if r > rad:
				return null
			if y <= 1:
				return [PRO_BRONZE * shade, 4]
			if (y == 4 or y == cuff_from - 2) and r > rad - 0.7 and (gx + gz) % 2 == 0:
				return [PRO_RIVET, 13]
			return [PRO_IRON * shade, 13]
		"hook":
			# An iron collar, a rod down from it, and a hook curving forward and up at its end.
			if y == cuff_from - 1:
				return [PRO_IRON * shade, 13] if r <= 2.2 else null
			if absf(x) > 0.6:
				return null
			var zi := gz - int((grid.z - 1) * 0.5) + 1   # 0..: from behind the rod to the front
			var rod := y >= 4 and (zi == 0 or zi == 1)
			var bend := (y == 3 or y == 2) and (zi == 0 or zi == 1)
			var bottom := (y == 1 and zi >= 0 and zi <= 2) or (y == 0 and zi >= 1 and zi <= 3)
			var rise := zi == 4 and y >= 1 and y <= 3
			var tip := zi == 4 and y == 4
			if tip:
				return [PRO_RIVET, 13]
			if rod:
				return [PRO_IRON * shade, 13]
			if bend or bottom or rise:
				return [PRO_STEEL * shade, 13]
			return null
		"peg":
			# A turned wooden leg, thick under the cup and narrowing to an iron shoe, the grain
			# running down it; the cup a hooped wooden bucket the knee sits in.
			if y == 0:
				return [PRO_IRON * shade, 13] if r <= 1.6 else null
			var rad := 2.2 if y >= cuff_from - 3 else 1.6
			if r > rad:
				return null
			if y == cuff_from - 1:
				return [PRO_IRON * shade, 13]   # a hoop where the leg goes into the cup
			var grain := PRO_WOOD_DARK if (gx + gz) % 3 == 0 else PRO_WOOD
			return [grain * shade, 5]
	return null

static func _is_leg(p) -> bool:
	return String(p.part_name).begins_with("thigh") or String(p.part_name).begins_with("shin")

## Down or dead the legs are a ragdoll's: they knock against each other instead of passing.
func _legs_apart(on: bool) -> void:
	for a in parts:
		if not _is_leg(a) or a.severed:
			continue
		for b in parts:
			if b == a or not _is_leg(b) or b.severed or a.parent_part == b or b.parent_part == a:
				continue
			if String(a.part_name).right(1) == String(b.part_name).right(1):
				continue
			# (Each pair once: the engine's list keeps one it is given twice twice, and takes out one at a time. Told to pass while they passed
			# already, as he rises and again as he stands, his legs went on passing each other when he fell.)
			var pass_: bool = b in a.get_collision_exceptions()
			if on and pass_:
				a.remove_collision_exception_with(b)
			elif not on and not pass_:
				a.add_collision_exception_with(b)

## Joint limits, in the parent's frame at rest (everything hanging straight down), in the sense
## Godot's 6DOF joint measures them (the bend of an elbow is +x). [x, y, z] as [lo, hi].
const JOINT_LIMITS := {
	"head": [[-0.55, 0.65], [-1.25, 1.25], [-0.45, 0.45]],
	"thigh": [[-0.6, 2.2], [-0.7, 0.7], [-0.75, 0.75]],
	"shin": [[-2.5, 0.05], [-0.25, 0.25], [-0.06, 0.06]],
}

func _make_pin(p: VoxelPart) -> void:
	var n := String(p.part_name)
	if n.begins_with("forearm"):
		_make_elbow(p)
		return
	var key := "head" if n == "head" else ("thigh" if n.begins_with("thigh") else ("shin" if n.begins_with("shin") else ""))
	if key != "":
		_make_limited(p, JOINT_LIMITS[key])
		return
	var j := PinJoint3D.new()
	add_child(j)
	j.global_position = p.parent_part.global_transform * p.pa
	j.node_a = p.parent_part.get_path()
	j.node_b = p.get_path()
	p.joint = j

func _make_limited(p: VoxelPart, lim: Array) -> void:
	var j := Generic6DOFJoint3D.new()
	add_child(j)
	j.global_transform = Transform3D(p.parent_part.global_transform.basis.orthonormalized(), p.parent_part.global_transform * p.pa)
	j.node_a = p.parent_part.get_path()
	j.node_b = p.get_path()
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim[0][0])
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[0][1])
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim[1][0])
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[1][1])
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, lim[2][0])
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, lim[2][1])
	p.joint = j

## A jab's beats, as parts of JAB_TIME: the fist drawn in a little until JAB_DRAW (the load), sent
## out faster and faster until JAB_OUT, out at the end of its reach until JAB_BACK, then home to
## the guard; and how near straight the elbow has to be before it locks for the blow. One motion
## (jab_reach_at): it was drawn back, sent the whole way in one jump and held out straight for a
## tenth of a second, the trunk turning after it was out (user). A fist that lands does not
## wait out there: it starts home at once (jab_landed).
const JAB_DRAW := 0.14
const JAB_OUT := 0.3
const JAB_BACK := 0.46
const PUNCH_LOCK_BEND := 0.25
const JAB_COCK := 0.3   # how far the fist is drawn in before it goes (in the hand mark's reach units)
const JAB_FULL := 1.8   # and how far it is sent (the same units: past the end of the arm)
const JAB_REACH := 1.15  # where the fist is sent on its way out, in arm lengths
const JAB_HOME := 0.2   # how long the fist's mark takes to come back to the guard (of JAB_TIME)
const JAB_HOME_TIME := 0.3   # how long after a punch its arm is folded back into the guard (s)
const JAB_TURN := 0.5   # how far the trunk turns behind a punch, that shoulder forward (rad)
const JAB_LEAN := 0.08  # and how far it leans in behind it (rad)

## Where a punch's hand mark is `k` of the way through it (0..1 of JAB_TIME), in the mark's
## reach units: drawn in, sent out gathering speed, out, and home fast at first.
static func jab_reach_at(k: float) -> float:
	if k < JAB_DRAW:
		var u := k / JAB_DRAW
		return -JAB_COCK * u * u * (3.0 - 2.0 * u)
	if k < JAB_OUT:
		var u2 := (k - JAB_DRAW) / (JAB_OUT - JAB_DRAW)
		return -JAB_COCK + (JAB_FULL + JAB_COCK) * u2 * u2
	if k < JAB_BACK:
		return JAB_FULL
	var v := maxf(0.0, 1.0 - (k - JAB_BACK) / JAB_HOME)
	return JAB_FULL * v * v

## How far round the trunk is behind a punch `k` of the way through it (0..1; under 0, no punch):
## it goes before the fist (most of the way while the fist is still drawn in), is round by the
## time the fist is at the end of its reach, and comes back with it.
static func jab_turn_at(k: float) -> float:
	if k < 0.0:
		return 0.0
	if k < JAB_OUT:
		var u := 1.0 - k / JAB_OUT
		return 1.0 - u * u
	if k < JAB_BACK:
		return 1.0
	var v := clampf((k - JAB_BACK) / (0.92 - JAB_BACK), 0.0, 1.0)
	return 1.0 - v * v * (3.0 - 2.0 * v)

## What the fist of that hand is doing, for the combat: 2 while a punch is on its way out (the
## beats from JAB_DRAW to JAB_BACK), 1 while its owner swings the empty hand himself (its mark
## sent across by the mouse or a bot's aim), 0 otherwise: a punch being drawn in or on its way
## home, an arm knocked aside by a blow, a hand carried round by the trunk. Only the first two
## strike (any touch of a fist while its punch's clock ran was a punch, drawn in or coming home;
## and an arm flung by the blow it had just taken punched the man who dealt it).
func fist_strike(side: String) -> int:
	var t: float = jab_t.get(side, 0.0)
	if t > 0.0:
		var k := 1.0 - t / float(jab_len[side])
		return 2 if k >= JAB_DRAW and k < JAB_BACK else 0
	return 1 if float(fist_swing.get(side, 0.0)) > 0.0 else 0

## A punch of that hand has landed, and solidly (the combat's blow, as it lands; a graze on the
## way, a forearm brushed, does not stop it): the fist does not go on to the end of its reach and
## wait there as one that met nothing does, it starts home at once.
func jab_landed(side: String) -> void:
	var t: float = jab_t.get(side, 0.0)
	if t <= 0.0:
		return
	var k := 1.0 - t / float(jab_len[side])
	if k >= JAB_DRAW and k < JAB_BACK:
		jab_t[side] = float(jab_len[side]) * (1.0 - JAB_BACK - 0.5 * JAB_HOME)

## The elbow's bend now (0: straight), the forearm's line against the upper arm's.
func elbow_bend(side: String) -> float:
	return (PD.quat_of(arm[side].upper) * Vector3.DOWN).angle_to(PD.quat_of(arm[side].fore) * Vector3.DOWN)

func _lock_elbow_straight(side: String, on: bool) -> void:
	var fore: VoxelPart = arm[side].fore
	var upper: VoxelPart = arm[side].upper
	if not (fore.joint is Generic6DOFJoint3D) or fore.severed or upper.severed or fore.hanging or upper.hanging:
		return
	if bool(fore.get_meta("elbow_locked", false)) == on:
		return
	fore.set_meta("elbow_locked", on)
	var j: Generic6DOFJoint3D = fore.joint
	if on:
		# Snap it straight first, as the joint's frame is the straight arm.
		var uq := PD.quat_of(upper)
		var elbow: Vector3 = upper.global_transform * fore.pa
		fore.global_transform = Transform3D(Basis(uq), elbow - uq * fore.ca)
		fore.angular_velocity = upper.angular_velocity
		fore.linear_velocity = upper.velocity_at(elbow)
		for ax in ["x", "y", "z"]:
			j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.01)
			j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.01)
	else:
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.05)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ELBOW_BEND)
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ELBOW_TURN)
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ELBOW_TURN)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.06)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.06)

## A committed swing (the button held, the hand on its way) is made with a set elbow: its bend
## is held in a narrow window that follows the bend the aim wants only slowly, so a heavy head
## (a warhammer) swings on the whole arm from the shoulder instead of folding the elbow.
const ELBOW_SET_RATE := 0.2   # rad/s the set bend may follow the aim
const ELBOW_GUARD_RATE := 1.5   # rad/s it bends to a guard held still
## A stroke with both hands on the haft: the set follows the bend asked as fast as it
## straightens, up to a right angle and a little more (given every bend, a warhammer's head
## folded the elbow, and its diagonal strokes ran further behind the mouse).
const ELBOW_TWO_RATE := 6.0
const ELBOW_TWO_BEND := 1.6
func _hold_elbow(side: String, want_bend: float, on: bool, dt: float, rate := ELBOW_SET_RATE) -> void:
	var fore: VoxelPart = arm[side].fore
	var upper: VoxelPart = arm[side].upper
	if not (fore.joint is Generic6DOFJoint3D) or fore.severed or upper.severed or fore.hanging or upper.hanging or bool(fore.get_meta("elbow_locked", false)):
		return
	var j: Generic6DOFJoint3D = fore.joint
	if fore.has_meta(&"ord_straight"):
		on = true
		want_bend = 0.0
	var held = fore.get_meta("elbow_set") if fore.has_meta("elbow_set") else null
	if not on:
		if held != null:
			fore.remove_meta("elbow_set")
			j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.05)
			j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ELBOW_BEND)
		return
	var cur: float
	if held == null:
		cur = (PD.quat_of(upper) * Vector3.DOWN).angle_to(PD.quat_of(fore) * Vector3.DOWN)
	else:
		# Straightening into the blow is quick (a heavy weapon is struck with the arms
		# extending); giving way to more bend is slow.
		var goal := clampf(want_bend, 0.0, ELBOW_BEND)
		cur = move_toward(float(held), goal, (6.0 if goal < float(held) else rate) * dt)
	fore.set_meta("elbow_set", cur)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, maxf(-0.05, cur - 0.07))
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, minf(ELBOW_BEND, cur + 0.07))

## The elbow is a hinge, not a ball: the forearm bends forward (up to ~150 degrees) and turns
## about its own length (the wrist, +-75), but it cannot swing sideways or spin round the upper
## arm. So a swung weapon is carried by the whole arm instead of flapping on a loose joint.
## The joint frame is the upper arm's at rest (arm straight down): x is the hinge.
const ELBOW_BEND := 2.6
const ELBOW_TURN := 1.3
func _make_elbow(p: VoxelPart) -> void:
	var j := Generic6DOFJoint3D.new()
	add_child(j)
	j.global_transform = Transform3D(p.parent_part.global_transform.basis.orthonormalized(), p.parent_part.global_transform * p.pa)
	j.node_a = p.parent_part.get_path()
	j.node_b = p.get_path()
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.05)
	j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ELBOW_BEND)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -ELBOW_TURN)
	j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, ELBOW_TURN)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.06)
	j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.06)
	p.joint = j

func _add_armor(p: VoxelPart, id: String) -> void:
	var a: Dictionary = Data.armor.get(id, {})
	var cells: Array = a.get("parts", {}).get(p.part_name, [])
	if cells.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * V * Sb * 0.98
	# Each cell its own colour and stuff (ArmorStyle): strands of hair, woven straw, plates
	# with a rim and rivets, a crown's stones, a cape's folds. Only the look.
	mesh.material = VoxelPart.cape_material() if id.begins_with("cape") else VoxelPart.body_material()
	var bc := ArmorStyle.base_color(id, a, skin)
	if id.begins_with("hair_") or id.begins_with("beard_"):
		var hc = Physique.hair_choice(self)
		if hc != null:
			bc = hc
	var looks := ArmorStyle.cells(id, a, cells, bc)
	var mmesh := MultiMesh.new()
	mmesh.transform_format = MultiMesh.TRANSFORM_3D
	mmesh.use_colors = true
	mmesh.use_custom_data = true
	mmesh.mesh = mesh
	mmesh.instance_count = cells.size()
	for i in cells.size():
		var c: Array = cells[i]
		mmesh.set_instance_transform(i, Physique.plate_xf(p, c, Vector3(c[0] - (p.dims.x - 1) * 0.5, c[1] - (p.dims.y - 1) * 0.5, c[2] - (p.dims.z - 1) * 0.5) * V * Sb, id))
		mmesh.set_instance_color(i, looks[i][0])
		mmesh.set_instance_custom_data(i, VoxelPart.kind_data(int(looks[i][1])))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mmesh
	# A fixed box: plates knocked off one by one must not shrink it and cull the rest.
	var ext := (Vector3(p.dims.x, p.dims.y, p.dims.z) + Vector3.ONE * 2.0 * (Armory.DESIGN_OUT + 1)) * V * Sb * 0.5
	inst.custom_aabb = AABB(-ext, ext * 2.0)
	mmesh.custom_aabb = inst.custom_aabb
	inst.name = "Armor_" + id
	# (Drawn where the part is drawn, with a limb swinging below a broken bone: VoxelPart.draw_with.)
	inst.top_level = true
	inst.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.add_child(inst)
	inst.global_transform = p.global_transform
	p.draw_with.append(inst)
	var pts := []
	for c in cells:
		pts.append(Vector3(c[0] - (p.dims.x - 1) * 0.5, c[1] - (p.dims.y - 1) * 0.5, c[2] - (p.dims.z - 1) * 0.5) * V * Sb)
	var on := PackedByteArray()
	on.resize(cells.size())
	on.fill(1)
	var cols := []
	var ks := []
	for lk in looks:
		cols.append(lk[0])
		ks.append(int(lk[1]))
	var ad := {"id": id, "mat": a.get("mat", "iron"), "cells": cells, "pts": pts, "on": on, "alive": cells.size(), "node": inst, "cols": cols, "kinds": ks}
	p.set_meta("armor", p.get_meta("armor", []) + [ad])
	armor_changed()
	FineArmor.build(self, p, ad)
	_armor_dirty = true

## How much wear (summed blow force) knocks a plate off at last, by its stuff: leather 13, gold
## 19, bronze 26, iron 28, steel 32 (in blow force, J: a gladius cut is about 24-30, a hammer
## blow 32, a heavy hammer blow 95). A blow takes off at once a plate for each of these in its
## force, the nearest first, a blunt one PLATE_BURST times as many (it crumples and bursts them
## where an edge or a point bites through the one it meets): a cut goes through leather at once,
## takes a plate off iron at once and one off steel at the second; a hammer bursts two off steel,
## a heavy hammer eight. And where a plate gives, those round it already worn most of the way
## through (PLATE_SPREAD) give with it: the armour comes apart once it starts to. (A plate went
## at about every second or third blow and a cut dented nothing off iron at once: user, the
## armour does not feel as if it breaks.)
const PLATE_WEAR := 21.0
const PLATE_BURST := 1.8
const PLATE_SPREAD := 0.6
static func _tanned_wear(ad: Dictionary,i: int,threshold: float) -> float:
	if ad.has("plumb_cells") and ad.plumb_cells.has(i):
		return plate_wear("lead")
	# A seed tans a patch. Cells still made of iron keep their wear
	# threshold even on a blast that spans the edge of that patch.
	if ad.mat=="leather" and ad.has("tanned_cells") and not ad.tanned_cells.has(i):
		return plate_wear(String(ad.hide_base))
	return threshold


static func plate_wear(mat: String) -> float:
	return PLATE_WEAR * (0.5 + float(Data.material(mat).get("hardness", 0.6)))

## The plates one blow knocks off his helmet: his hair is laid again once for them all, when the
## last has gone (laid again for each, a blast's ten plates were twenty milliseconds of its frame).
var _tuck_hold := 0
var _tuck_due := false
func _tuck_end() -> void:
	_tuck_hold -= 1
	if _tuck_hold <= 0 and _tuck_due:
		_tuck_due = false
		_tuck_hair(head)

## A plate knocked off: gone from him, it flies off the way the blow drove it, a piece of its
## own (what is left of him is uncovered there).
func _knock_plate(part: VoxelPart, ad: Dictionary, ci: int, dir: Vector3, force: float, fly := true, into = null) -> void:
	ad.on[ci] = 0
	part.remove_meta("armor_box")
	ad.alive -= 1
	_armor_dirty = true
	var at: Vector3 = (ad.pts[ci] as Vector3) + Physique.inset(part, ad.cells[ci])
	# (What the piece's shell drew of the plate, as it lay on him: the plate that flies off.)
	var own := FineArmor.taken(ad, ci) if fly and not part.freeze else PackedFloat32Array()
	if ad.node and is_instance_valid(ad.node):
		ad.node.multimesh.set_instance_transform(ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
		FineArmor.sync(ad, ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	if part == head and wreath != null:
		_fit_wreath()
	if part == head and not _cosmetic(String(ad.id)):
		# The hair the plate covered bursts out of the hole. (Only his head's: every piece on him
		# laid again, his lorica's thousands of voxels with it, each plate off his helmet cost
		# twenty milliseconds of a frame.)
		if _tuck_hold > 0:
			_tuck_due = true
		else:
			_tuck_hair(head)
		_hair_pop = 1.0
		_hair_lagv += dir.normalized() * 0.6 if dir.length_squared() > 1e-6 else Vector3.ZERO
	if part.freeze or not part.is_inside_tree() or not fly:
		return
	# The plate as voxels of the body's own size, two to a side, in its colour and stuff.
	var c: Color = ad.cols[ci] if ad.has("cols") else Color(0.5, 0.5, 0.5)
	var kind: int = ad.kinds[ci] if ad.has("kinds") else 3
	var q := V * Sb * 0.25
	var voxels := []
	for dx in [-q, q]:
		for dy in [-q, q]:
			for dz in [-q, q]:
				voxels.append({"p": part.global_transform * (at + Vector3(dx, dy, dz)), "color": c, "kind": kind})
	# Drawn as a shell on him, it is drawn as its own voxels of that shell as it flies and lies
	# (Chunk.spawn): the very plate, curved as it lay on him, not a cube of its stuff (user: every
	# piece that falls from a character is a piece that is literally his). The piece's own body
	# where they are drawn (the shell lies on him as he is drawn, not on his box).
	if own.size() >= 20:
		var mid := Vector3.ZERO
		for k in own.size() / 20:
			mid += Vector3(own[k * 20 + 3], own[k * 20 + 7], own[k * 20 + 11])
		mid /= float(own.size() / 20)
		for v in voxels:
			v.p = (v.p as Vector3) + part.global_transform.basis * (mid - at)
			v["cells"] = PackedFloat32Array()
		voxels[0]["cells"] = own
		voxels[0]["cm"] = FineArmor.cell_mesh()
	var out := (part.global_transform.basis * at).normalized()
	var d: Vector3 = dir.normalized() if dir.length_squared() > 1e-6 else out
	# (`into`: shed with the rest of what is on the part, which falls as one piece: shed_armor.)
	if into != null:
		(into as Array).append_array(voxels)
		return
	Chunk.spawn(part, voxels, (d * 0.6 + out * 0.4 + Vector3.UP * 0.25).normalized() * clampf(force / 40.0, 0.6, 2.0))

## Armour does not hang where it was with no flesh under it (user: an anvil thrown on a helmeted man's head, and his head fell and the helmet stayed in the air where it had been; with the head's whole
## body gone it went down through the sand with it). A part a blow has left with under SHED_BELOW of its voxels loses every plate still on it at once, the lot as one piece that falls (the
## plates one by one are _knock_plate's), and he is uncovered there. On a guest's puppet (told of the voxels lost) the plates only come off.
const SHED_BELOW := 0.2
func shed_armor(part: VoxelPart, dir: Vector3) -> void:
	_shed_plates(part, dir, false)

## Nor over a hole a crushing blow left in him (user, the anvil: "when it hits him he looks hollow inside": his cuirass stood whole round a trunk with the flesh gone out of it). The plates on a part
## that have no flesh of it within HELD_BY unit cells of them (a plate stands a cell, at the most two, off what it covers) fall with the flesh that was under them, as one piece; those over what
## is left of him stay. (The host's anvil, and the guests, told it was one: `crushing`, Match.)
const HELD_BY := 2.0
func shed_unsupported(part: VoxelPart, dir: Vector3) -> void:
	if not part.missing:
		_shed_plates(part, dir, true)

func _shed_plates(part: VoxelPart, dir: Vector3, unsupported_only: bool) -> void:
	var armor: Array = part.get_meta("armor", [])
	if armor.is_empty():
		return
	var held := V * Sb * HELD_BY
	var voxels := []
	var gone := 0
	_tuck_hold += 1
	for ad in armor:
		for ci in (ad.on as PackedByteArray).size():
			if ad.on[ci] == 1 and (not unsupported_only or part.voxels_within(ad.pts[ci], held, 1).is_empty()):
				_knock_plate(part, ad, ci, dir, 40.0, true, voxels)
				gone += 1
	_tuck_end()
	if gone > 0 and not voxels.is_empty():
		var d: Vector3 = dir.normalized() if dir.length_squared() > 1e-6 else Vector3.DOWN
		Chunk.spawn(part, voxels, (d * 0.5 + Vector3.UP * 0.3).normalized())

## A crater torn, not turned (the owner, of a giant's leg under an anvil: "such a perfect, symmetrical amputation, it looks absurd", "the lower part looks like a hollow cylinder", "mostly from the anvil but not
## only"): the voxels a blow takes about a point, within `r`, were a sphere to the voxel, and a limb that one cut through was cut by a bowl turned on a lathe. Now the radius they are taken to wanders with
## the place (a smooth noise of lumps as wide as RAG_LUMP voxels at the least or of RAG_LUMP_R of the crater, three octaves, so that the rim has teeth and the floor humps), RAG_AMP of the radius in and out, and a bone
## a little less far (its stump stands out of the torn flesh, RAG_BONE). The same place of the same part, with as much of it left, is torn the same way; a crater of under RAG_MIN_VOX voxels across is not, nor is a horn's or a tusk's (is_hard: rigid through and through).
static var ragged_on := true
const RAG_AMP := 0.35
const RAG_LUMP := 2.0
const RAG_LUMP_R := 0.4
const RAG_BONE := 0.8
const RAG_NORM := 0.97   # (the volume of a radius that wanders is a tenth over a sphere's of the mean radius: taken in so as to take as much)
const RAG_MIN_VOX := 2.5
static var _rag: FastNoiseLite
## The noise the tears are made of, seeded by the part and what is left of it, its lumps `lump` metres wide (three octaves).
static func _rag_noise(part: VoxelPart, lump: float) -> FastNoiseLite:
	if _rag == null:
		_rag = FastNoiseLite.new()
		_rag.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_rag.fractal_type = FastNoiseLite.FRACTAL_FBM
		_rag.fractal_octaves = 3
		_rag.fractal_lacunarity = 2.2
		_rag.fractal_gain = 0.55
	_rag.seed = int(hash(String(part.part_name))) ^ (part.alive_count * 40503)
	_rag.frequency = 1.0 / maxf(0.001, lump)
	return _rag

static func _ragged(part: VoxelPart, c: Vector3, r: float, hard := false) -> PackedInt32Array:
	var vs := part.vf * part.part_scale
	if not ragged_on or hard or r < RAG_MIN_VOX * vs:
		return part.voxels_within(c, r)
	var noise := _rag_noise(part, maxf(RAG_LUMP * vs, RAG_LUMP_R * r))
	var lps := part.local_positions()
	var out := PackedInt32Array()
	for i in part.voxels_within(c, r * (1.0 + RAG_AMP)):
		var q := lps[i]
		var thr := r * RAG_NORM * (1.0 + RAG_AMP * clampf(noise.get_noise_3d(q.x, q.y, q.z) * 1.6, -1.0, 1.0))
		if part.bone[i]:
			thr *= RAG_BONE
		if q.distance_squared_to(c) < thr * thr:
			out.append(i)
	return out

## A limb that comes off whole at its joint left a flat disc at either end, the tissues' rings laid bare in perfect circles, and the piece was a smooth cylinder (the owner, of a giant's leg: "such a perfect,
## symmetrical amputation, it looks absurd; and the lower part looks like a hollow cylinder"): where a part is torn from the part it hung from (not cut: a blade's cut leaves its own face; not a stone limb's
## snap) the voxels of its end, and of the end it hung from, within TEAR_DEPTH voxels of the joint's plane (not more than TEAR_SHARE of the part's length), are taken as far as a noise says (more at the plane,
## none at TEAR_DEPTH: the face is ragged, strands of flesh stand out of it), a bone TEAR_BONE times less (it stands out of the torn flesh). Not a trunk's side (the socket of a shoulder or a hip is the trunk's).
static var torn_ends_on := true
const TEAR_DEPTH := 2.5
const TEAR_SHARE := 0.18
const TEAR_BONE := 2.0
static func _torn_end(p: VoxelPart, at: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	if p.alive_count <= 0 or at.length_squared() < 1e-6:
		return out
	var vs := p.vf * p.part_scale
	var ax := at.normalized()
	var length := 2.0 * absf(p.half_ext.dot(ax.abs()))
	var depth_max := minf(TEAR_DEPTH * vs, TEAR_SHARE * length)
	if depth_max < vs * 0.5:
		return out
	var noise := _rag_noise(p, 2.0 * vs)
	var lps := p.local_positions()
	for i in lps.size():
		if p.alive[i] != 1:
			continue
		var q := lps[i]
		var depth := (at - q).dot(ax)
		if depth > depth_max:
			continue
		var n01 := 0.5 + 0.5 * clampf(noise.get_noise_3d(q.x, q.y, q.z) * 1.6, -1.0, 1.0)
		var reach := maxf(0.0, depth) / depth_max
		if p.bone[i]:
			reach /= TEAR_BONE
		# (the layer at the plane goes but for the noise's lowest, the deeper the fewer)
		if n01 > reach * 0.9 + 0.05:
			out.append(i)
	return out

func _tear_one(p: VoxelPart, at: Vector3, res: Dictionary, dir: Vector3) -> void:
	var idx := _torn_end(p, at)
	if idx.is_empty():
		return
	var vox := p.remove_voxels(idx)
	var piece = Chunk.spawn(p, vox, dir) if not p.freeze and vox.size() >= 1 else null
	res.removed.append({"part": p, "indices": idx, "voxels": vox, "chunk": piece != null})

## The share of a trunk's thickness (along the blow) a crushing blow leaves on the far side of it, whole.
const CRUSH_KEEP := 0.4
## Whether a blow's crater in a beast's or a giant's limb leaves that share of the limb's thickness whole too (the gorilla: hammer blows into one place of a thigh left a ring, a window through it).
static var limb_floor_on := true
## Of the voxels `idx` a crushing blow, going `ld` (the part's own frame), would take, those that lie in the first part of the line it runs along through the part's box: not in the last CRUSH_KEEP
## of that line's length (the line through the voxel, along the blow, from where it comes into the box to where it goes out); and the spine, wherever it lies.
static func _crush_spare(part: VoxelPart, idx: PackedInt32Array, ld: Vector3) -> PackedInt32Array:
	var h := part.half_ext
	var lps := part.local_positions()
	var out := PackedInt32Array()
	# (How far it is from a point to the box's wall, going on with the blow or back against it, along each axis: (h -/+ p) over |ld|; an axis it does not run along is a wall at infinity.)
	var ix := 1.0 / maxf(absf(ld.x), 1e-4)
	var iy := 1.0 / maxf(absf(ld.y), 1e-4)
	var iz := 1.0 / maxf(absf(ld.z), 1e-4)
	var sx := 1.0 if ld.x > 0.0 else -1.0
	var sy := 1.0 if ld.y > 0.0 else -1.0
	var sz := 1.0 if ld.z > 0.0 else -1.0
	for i in idx:
		var p := lps[i]
		var ahead := minf(minf((h.x - sx * p.x) * ix, (h.y - sy * p.y) * iy), (h.z - sz * p.z) * iz)
		var behind := minf(minf((h.x + sx * p.x) * ix, (h.y + sy * p.y) * iy), (h.z + sz * p.z) * iz)
		# (The cord of his back is broken all the same, as it always was by the anvil: a groove two voxels wide in the floor, and he is down with his legs gone.)
		if behind * CRUSH_KEEP <= ahead * (1.0 - CRUSH_KEEP) or part.organ[i] == Anatomy.SPINE:
			out.append(i)
	return out

## True while a crushing blow (the anvil's `mangle`) is taking its voxels: the host tells the guests so (Match._on_voxels_lost), and the plates over the hole fall on their screens too.
var crushing := false

## The plates a piece came in without (Armory wear: {id: {part: [cell index]}}): off him from
## the start, quietly (nothing flies).
func apply_armor_wear(wear: Dictionary) -> void:
	for p in parts:
		for ad in p.get_meta("armor", []):
			var idx = wear.get(ad.id, {}).get(p.part_name) if wear.get(ad.id) is Dictionary else null
			if not (idx is Array):
				continue
			for c in idx:
				var ci := int(c)
				if ci >= 0 and ci < ad.on.size() and ad.on[ci] == 1:
					ad.on[ci] = 0
					ad.alive -= 1
					if ad.node and is_instance_valid(ad.node):
						ad.node.multimesh.set_instance_transform(ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
						FineArmor.sync(ad, ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_armor_dirty = true

## The plates off him now, piece by piece, for the save (the same shape apply_armor_wear takes).
func armor_wear() -> Dictionary:
	var out := {}
	for p in parts:
		for ad in p.get_meta("armor", []):
			if not (Armory.sold(ad.id) or Armory.custom(ad.id)):
				continue
			var idx := []
			for ci in ad.on.size():
				if ad.on[ci] == 0:
					idx.append(ci)
			if not idx.is_empty():
				var piece: Dictionary = out.get(ad.id, {})
				piece[p.part_name] = idx
				out[ad.id] = piece
	return out

## His armour drawn again on the outline of his look (Physique): each plate still on him pulled
## in onto the voxels drawn under it. Where it stops blows ("pts") stays as it was. `staged`: a
## man built while the fight goes on (build): a shell laid out for the first time, a helmet over
## a hairstyle not seen yet, worked out over a few frames (FineArmor.build).
func place_armor(staged := false) -> void:
	for p in parts:
		for ad in p.get_meta("armor", []):
			if ad.node == null or not is_instance_valid(ad.node):
				continue
			var m: MultiMesh = ad.node.multimesh
			ad.erase("xf")   # (the arm's plates against the chest: worked out again, _clip_arm_armor)
			ad.erase("box_o")
			p.remove_meta("armor_box")
			for ci in ad.cells.size():
				if ad.on[ci] == 1:
					m.set_instance_transform(ci, Physique.plate_xf(p, ad.cells[ci], ad.pts[ci] as Vector3, String(ad.id)))
			if staged:
				await FineArmor.build(self, p, ad, true)
				if not is_inside_tree():
					return
			else:
				FineArmor.build(self, p, ad)
		_tuck_hair(p)
	if wreath != null:
		_fit_wreath()

## Hair and a beard under a helmet are drawn tucked inside it: a lock with a plate of the helmet
## on it or next to it is not drawn (what hangs out below, a ponytail, braids, stays). Drawing
## only; and as the helmet's plates are knocked off, what they covered shows again.
## What of the armour on a set of his parts (by name) is still on him: {all: cells it was made of, on: cells still on}. Armour that is for show (hair, hats, a cape) is none. The bots read it to see where a man is open
## (Bot.open_regions): a plate knocked off leaves the place bare.
func armor_cells(names: Array) -> Dictionary:
	var all := 0
	var on := 0
	for n in names:
		var p: VoxelPart = by_name.get(n)
		if p == null:
			continue
		for ad in p.get_meta("armor", []):
			if _cosmetic(String(ad.id)):
				continue
			var cells: PackedByteArray = ad.on
			all += cells.size()
			for b in cells:
				on += b
	return {"all": all, "on": on}

static func _cosmetic(id: String) -> bool:
	# (The short cape as the long one: cloth hung over whatever he wears, not a shell of armour
	# laid where a cuirass lies, through which the cuirass came, user.)
	return id.begins_with("hair_") or id.begins_with("beard_") or id.begins_with("hat_") or id.begins_with("mon_") or id.begins_with("cape")

func _tuck_hair(p: VoxelPart) -> void:
	var covered := {}
	var holes := {}    # where a plate of the helmet was knocked off: the hair bursts out there
	var capped := {}   # under a cap or a hat: only the locks in its cells and just below them
	for ad in p.get_meta("armor", []):
		var hid := String(ad.id)
		if _cosmetic(hid):
			continue
		for ci in ad.cells.size():
			var c := Vector3i(int(ad.cells[ci][0]), int(ad.cells[ci][1]), int(ad.cells[ci][2]))
			if ad.on[ci] == 1:
				covered[c] = true
			else:
				holes[c] = true
	for ad in p.get_meta("armor", []):
		var hid := String(ad.id)
		if not hid.begins_with("hat_") or ad.node == null or not is_instance_valid(ad.node):
			continue
		if not covered.is_empty():
			# A hat is not worn under a helmet: while the helmet is on him the hat is not drawn
			# (when the last of its plates is knocked off, the hat shows again).
			for ci in ad.cells.size():
				ad.node.multimesh.set_instance_transform(ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
				FineArmor.sync(ad, ci, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		for ci in ad.cells.size():
			if ad.on[ci] == 1:
				var c := Vector3i(int(ad.cells[ci][0]), int(ad.cells[ci][1]), int(ad.cells[ci][2]))
				capped[c] = true
				capped[c + Vector3i.DOWN] = true
	if p == head:
		_hair = []
		# The fine head's own hair (the new look's): under the shell of a helmet's plates still on
		# him, or of a hat's (not worn under a helmet), tucked away.
		if not p.fine.is_empty() and p.fine.has("wtab"):
			var bins := {}
			for ad in p.get_meta("armor", []):
				if not _cosmetic(String(ad.id)):
					FineArmor.cover(ad, bins)
			if covered.is_empty():
				for ad in p.get_meta("armor", []):
					if String(ad.id).begins_with("hat_"):
						FineArmor.cover(ad, bins)
			FineHead.tuck(p, bins)
	for ad in p.get_meta("armor", []):
		var id := String(ad.id)
		if not (id.begins_with("hair_") or id.begins_with("beard_")) or ad.node == null or not is_instance_valid(ad.node):
			continue
		# Each lock's place at rest ("base") and how freely it swings ("sway", Fighter._sway_hair).
		var top := -INF
		for c in ad.cells:
			top = maxf(top, float(c[1]))
		var base := []
		var sway := PackedFloat32Array()
		var out := PackedByteArray()
		for ci in ad.cells.size():
			var c := Vector3i(int(ad.cells[ci][0]), int(ad.cells[ci][1]), int(ad.cells[ci][2]))
			var xf := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
			var w := 0.0
			var burst := false
			if ad.on[ci] == 1:
				xf = Physique.plate_xf(p, ad.cells[ci], ad.pts[ci] as Vector3, id)
				w = clampf(0.35 + (top - float(c.y)) / 6.0, 0.35, 1.2)
				var under := capped.has(c)
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						for dz in [-1, 0, 1]:
							if covered.has(c + Vector3i(dx, dy, dz)):
								under = true
				for d in [Vector3i.ZERO, Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
					if holes.has(c + d):
						burst = true
				if burst and not covered.has(c):
					xf = Physique.fluff_xf(p, xf)
					w += 0.6
				elif under:
					xf = Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
					w = 0.0
					burst = false
			# (A lock of a shell lying on his head stays with it: swung on its own it tore the
			# shell; one standing out of it swings.)
			if ad.has("shell") and not Physique.stands(p, ad.cells[ci], id) and not burst:
				w = 0.0
			base.append(xf)
			sway.append(w)
			out.append(1 if burst and w > 0.0 else 0)
			ad.node.multimesh.set_instance_transform(ci, xf)
			FineArmor.sync(ad, ci, xf)
		ad["base"] = base
		ad["sway"] = sway
		ad["out"] = out
		if p == head:
			_hair.append(ad)

# ---------- The crowd's favourite's laurel ----------

## The crowd's favourite of a party (PartyGlory) wears a laurel through his next bout: a wreath of
## leaves in two greens round his head (over his helmet if he wears one), open over his brow and
## tied at the back, its two red ribbons hanging behind. Drawing only, on his head, where his head
## goes; fitted again as what is on his head changes (a helmet put on, its plates knocked off).
var wreath: MultiMeshInstance3D = null
var _wreath_front := Vector3.FORWARD   # head-local: the way his face looks (his own forward at the crowning)
const WREATH_AT := 0.8      # how high round the head, from his chin (0) to his crown (1)
const WREATH_GAP := 0.42    # radians either side of the brow left open
const WREATH_GREENS := [Color(0.1, 0.22, 0.06), Color(0.2, 0.34, 0.09), Color(0.15, 0.28, 0.08)]
const WREATH_RIBBON := Color(0.6, 0.09, 0.07)

func set_wreath(on: bool) -> void:
	if wreath != null and is_instance_valid(wreath):
		if head != null and is_instance_valid(head):
			head.draw_with.erase(wreath)
		wreath.queue_free()
	wreath = null
	if not on or head == null or not is_instance_valid(head):
		return
	wreath = MultiMeshInstance3D.new()
	wreath.name = "wreath"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	box.material = mat
	mm.mesh = box
	wreath.multimesh = mm
	# (Drawn where his head is drawn, as its armour is: VoxelPart.draw_with.)
	wreath.top_level = true
	wreath.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	head.add_child(wreath)
	wreath.global_transform = head.global_transform
	head.draw_with.append(wreath)
	var fwd := head.global_transform.basis.inverse() * Vector3(sin(yaw), 0.0, cos(yaw))
	fwd.y = 0.0
	_wreath_front = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
	_fit_wreath()
	# (A helmet's shell laid out over the frames after he came in: fitted to it once it is there.)
	if is_inside_tree():
		for t in [0.3, 1.5, 4.0]:
			get_tree().create_timer(t, false).timeout.connect(_fit_wreath)

## The wreath laid round his head as it is drawn now: his face and skull (the fine head's voxels,
## not the box his head's blows are taken in), and what is on it (a helmet's shell, a hat, his
## hair), at WREATH_AT of his head's height, a little out from it.
func _fit_wreath() -> void:
	if wreath == null or not is_instance_valid(wreath) or head == null:
		return
	# (What is drawn of his head and on it: its voxels' middles, head-local, as every drawing of the
	# head lays them out where it draws the head.)
	var skin := PackedVector3Array()
	var over := PackedVector3Array()
	var own_mm = head.fine.get("mm") if head.fine is Dictionary else null
	for n in head.get_children():
		if n == wreath or n == head.mmi or not (n is MultiMeshInstance3D) or (n as MultiMeshInstance3D).multimesh == null:
			continue
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in cnt:
			var t := mm.get_instance_transform(i)
			if t.basis.x.length_squared() < 1e-8:
				continue   # (a plate knocked off, a voxel cut away)
			if mm == own_mm:
				skin.append(t.origin)
			elif (n as Node3D).visible:
				over.append(t.origin)
	if skin.is_empty():
		# (The classic look: his head is the part's own voxels.)
		var lp := head.local_positions()
		for i in lp.size():
			if head.alive[i] == 1:
				skin.append(lp[i])
	if skin.is_empty():
		wreath.multimesh.instance_count = 0
		return
	var lo := INF
	var hi := -INF
	for q in skin:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	var y := lo + (hi - lo) * WREATH_AT
	var band := maxf((hi - lo) * 0.06, head.vf * head.part_scale * 0.6)
	var x0 := INF
	var x1 := -INF
	var z0 := INF
	var z1 := -INF
	for q in skin + over:
		if absf(q.y - y) <= band:
			x0 = minf(x0, q.x)
			x1 = maxf(x1, q.x)
			z0 = minf(z0, q.z)
			z1 = maxf(z1, q.z)
	if x0 > x1 or z0 > z1:
		wreath.multimesh.instance_count = 0
		return
	var v := head.vf * head.part_scale
	var c := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	var rx := (x1 - x0) * 0.5 + v * (0.9 if not over.is_empty() else 0.6)
	var rz := (z1 - z0) * 0.5 + v * (0.9 if not over.is_empty() else 0.6)
	var xfs := []
	var cols := []
	var front := atan2(_wreath_front.z / rz, _wreath_front.x / rx)
	var n := maxi(18, int(TAU * sqrt((rx * rx + rz * rz) * 0.5) / (v * 0.62)))
	var ll := v * 1.55   # a leaf's length, width and thickness
	var lw := v * 0.6
	var lt := v * 0.24
	for i in n:
		var th := front + PI + (float(i) + 0.5) / float(n) * TAU
		var dth := wrapf(th - front, -PI, PI)
		if absf(dth) < WREATH_GAP:
			continue
		var at := c + Vector3(rx * cos(th), 0.0, rz * sin(th))
		var out := Vector3(cos(th) / rx, 0.0, sin(th) / rz).normalized()
		var along := Vector3(-rx * sin(th), 0.0, rz * cos(th)).normalized()
		var toward := along if dth < 0.0 else -along   # (the leaves lie toward the brow from the knot)
		for k in 2:
			var lift := 0.55 if k == 0 else -0.4
			var d := (toward + Vector3.UP * lift + out * 0.2).normalized()
			var wa := d.cross(out).normalized()
			var na := wa.cross(d).normalized()
			var o := at + out * (v * 0.1) + Vector3.UP * (lift * v * 0.45) + d * (ll * 0.3)
			xfs.append(Transform3D(Basis(wa * lw, d * ll, na * lt), o))
			cols.append(WREATH_GREENS[(i + k) % WREATH_GREENS.size()])
	# The knot at the back and its two ribbons.
	var back := c + Vector3(rx * cos(front + PI), 0.0, rz * sin(front + PI))
	var bout := Vector3(cos(front + PI) / rx, 0.0, sin(front + PI) / rz).normalized()
	var bside := Vector3.UP.cross(bout).normalized()
	xfs.append(Transform3D(Basis(bside * v * 0.9, Vector3.UP * v * 0.7, bout * v * 0.5), back + bout * v * 0.25))
	cols.append(WREATH_RIBBON)
	for sgn: float in [-1.0, 1.0]:
		var d := (Vector3.DOWN + bside * sgn * 0.25 + bout * 0.35).normalized()
		var wa := bside
		var na := wa.cross(d).normalized()
		xfs.append(Transform3D(Basis(wa * v * 0.45, d * v * 2.6, na * v * 0.12), back + bout * v * 0.35 + bside * sgn * v * 0.3 + d * v * 1.3))
		cols.append(WREATH_RIBBON)
	var mm := wreath.multimesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])

## The hair is alive (drawing only): each lock lags the head on a spring as he moves, swings
## and takes blows, the long locks hanging lowest the most; a tuft burst out of a broken helmet
## pops out big and settles.
var _hair: Array = []
var _hair_lag := Vector3.ZERO
var _hair_lagv := Vector3.ZERO
var _hair_prev := Vector3.ZERO
var _hair_vel := Vector3.ZERO
var _hair_pop := 0.0
var _hair_moved := false
const HAIR_K := 90.0
const HAIR_D := 9.0
const HAIR_MAX := 0.035

func _sway_hair(dt: float) -> void:
	if _hair.is_empty() or dt <= 0.0 or head == null or head.missing:
		return
	var x := head.get_global_transform_interpolated().origin
	var v := (x - _hair_prev) / dt
	_hair_prev = x
	if v.length() > 30.0:   # (a teleport, a respawn)
		v = Vector3.ZERO
		_hair_vel = Vector3.ZERO
	var acc := (v - _hair_vel) / dt
	_hair_vel = v
	_hair_lagv += (-HAIR_K * _hair_lag - HAIR_D * _hair_lagv - acc * 0.15) * dt
	_hair_lag += _hair_lagv * dt
	if _hair_lag.length() > HAIR_MAX:
		_hair_lag = _hair_lag.normalized() * HAIR_MAX
		_hair_lagv *= 0.5
	_hair_pop = maxf(0.0, _hair_pop - dt * 2.5)
	var local := head.global_transform.basis.inverse() * _hair_lag
	if local.length() < 0.0005 and _hair_pop <= 0.0:
		if not _hair_moved:
			return
		local = Vector3.ZERO
	_hair_moved = local != Vector3.ZERO or _hair_pop > 0.0
	var pop := 1.0 + 0.45 * _hair_pop * _hair_pop
	for ad in _hair:
		if not ad.has("base") or ad.node == null or not is_instance_valid(ad.node):
			continue
		var m: MultiMesh = ad.node.multimesh
		for ci in ad.base.size():
			var w: float = ad.sway[ci]
			if w <= 0.0:
				continue
			var xf: Transform3D = ad.base[ci]
			if ad.out[ci] == 1 and pop > 1.0:
				xf.basis = xf.basis.scaled(Vector3.ONE * pop)
			xf.origin += local * w
			m.set_instance_transform(ci, xf)
			if ad.has("shell"):
				FineArmor.sync(ad, ci, xf)

## All he carries, kg: his armour and the weapons in his hands (a warhammer and a tower of a
## shield tire a man as plate does).
func carried_kg() -> float:
	var kg := armor_weight()
	if has_meta(&"ord_quilt"):
		var quilt: Variant = get_meta(&"ord_quilt")
		if is_instance_valid(quilt):
			kg += float(quilt.load_of(self))
	if has_meta(&"ord_iron_coat"):
		var patch_owner: Variant = get_meta(&"ord_iron_coat")
		if is_instance_valid(patch_owner):
			kg += float(patch_owner.mail_load(self))
	if has_meta(&"ord_iron_lift_coat"):
		var coat: Node = get_meta(&"ord_iron_lift_coat")
		if is_instance_valid(coat):
			kg = maxf(0.0,kg-float(coat.iron_kg(self)))
	for w in weapons.values():
		if w and is_instance_valid(w):
			kg += w.mass
	return kg

## What he carries as his body feels it: the same armour weighs less on a stronger man (the trainer's
## Vis: the owner's #138, "make sure STRENGTH trained in the campaign lets him move more easily with
## heavier armour"; his pace, his breath and how low the weight bears him down went by the kilos alone).
func load_kg() -> float:
	return Armory.felt_kg(carried_kg(), float(mods.get("strength", 1.0)))

## The armour's weight on him, kg (Armory.kg for each piece, the plates still on it).
func plumb_response(ground_check := false) -> float:
	if has_meta(&"ord_plumb_seat"):
		var drop: Variant = get_meta(&"ord_plumb_seat")
		if is_instance_valid(drop) and drop.has_method(&"lead_multiplier"):
			return float(drop.lead_multiplier(self,ground_check))
	return 1.0


func armor_weight() -> float:
	if _armor_dirty:
		_armor_dirty = false
		var kg := 0.0
		for p in parts:
			if p.severed:
				continue
			for ad in p.get_meta("armor", []):
				if Armory.sold(String(ad.id)) or Armory.custom(String(ad.id)):
					kg += int(ad.alive) * float(Data.material(String(ad.mat)).get("mass", 0.03)) * Armory.KG_PER_CELL
					if ad.has("timber_cells"):
						var wooden_count := 0
						for wi: int in ad.timber_cells:
							if ad.on[wi]:
								wooden_count += 1
						kg += wooden_count*(float(Data.material("wood").mass)-float(Data.material(String(ad.mat)).get("mass",0.03)))*Armory.KG_PER_CELL
					if ad.has("plumb_cells") and ad.mat!="lead":
						var plumb_count := 0
						for ci: int in ad.plumb_cells:
							if ad.on[ci]:
								plumb_count += 1
						kg += plumb_count*(float(Data.material("lead").mass)-float(Data.material(String(ad.mat)).get("mass",0.03)))*Armory.KG_PER_CELL
					if ad.mat=="leather" and ad.has("tanned_cells"):
						var covered := 0
						for i: int in ad.tanned_cells:
							if ad.on[i]:
								covered += 1
						kg += maxi(0,int(ad.alive)-covered)*(float(Data.material(String(ad.hide_base)).get("mass",0.03))-float(Data.material("leather").mass))*Armory.KG_PER_CELL
		armor_kg = kg
	return armor_kg

## The armourer's pieces worn now: those not in `ids` come off, the missing ones go on (in the
## yard, bought or taken off at the smith). Cosmetic pieces are left alone.
func set_armor_pieces(ids: Array) -> void:
	for p in parts:
		var keep := []
		for ad in p.get_meta("armor", []):
			if (Armory.sold(ad.id) or Armory.custom(ad.id)) and not ids.has(ad.id):
				FineArmor.clear(ad)
				if ad.node and is_instance_valid(ad.node):
					ad.node.queue_free()
			else:
				keep.append(ad)
		p.set_meta("armor", keep)
	armor_changed()
	_armor_dirty = true
	for id in ids:
		var on := false
		for p in parts:
			if (p.get_meta("armor", []) as Array).any(func(ad): return ad.id == id):
				on = true
		if not on:
			for p in parts:
				if not p.severed:
					_add_armor(p, id)

func hand_world(side: String) -> Vector3:
	return arm[side].fore.global_transform * hand_point

func equip(side: String, design: Dictionary) -> void:
	var fore: VoxelPart = arm[side].fore
	if fore.missing:
		return
	var w := Weapon.new()
	w.setup(design, S * float(mods.get("weaponScale", 1.0)))
	get_parent().add_child(w)
	var rot: Quaternion
	if w.is_shield:
		rot = Quaternion(UP, yaw)
	else:
		rot = PD.quat_of(fore) * grip_q(w)
	var hand := hand_world(side)
	w.global_transform = Transform3D(Basis(rot) * grown, hand - rot * w.grip_main * grown)
	if not w.is_shield and _lift_off_sand(side, w):
		hand = hand_world(side)
	w.build_chain()
	_exempt(w)
	w.set_held_by(self)
	weapons[side] = w
	weapon_joints[side] = _grip_joint(fore, w, hand)
	w.welded = not w.is_shield

## The lowest a weapon reaches: the bottom of its lowest cube, where it is now (the corners of
## the box round them all reached lower than any cube of a blade held aslant).
static func lowest_of(w: Weapon) -> float:
	var xf: Transform3D = w.global_transform
	var hv: float = w.vs * 0.5
	var down: float = (absf(xf.basis.x.y) + absf(xf.basis.y.y) + absf(xf.basis.z.y)) * hv
	var lo := INF
	for i in w.vox.size():
		if w.alive[i]:
			lo = minf(lo, (xf * (Vector3(w.vox[i][0], w.vox[i][1], w.vox[i][2]) * w.vs)).y - down)
	return lo

## Put in a hand hanging low (bought at the smith, a bout begun with the hands down), a long
## blade went in through the sand and the hand held it there (user: he ran about with the new
## sword half under the floor; a zweihander's point was a third of a metre in): the forearm is
## turned up about the elbow, the weapon with it, until the weapon is clear. True if it moved.
func _lift_off_sand(side: String, w: Weapon) -> bool:
	var fore: VoxelPart = arm[side].fore
	var upper: VoxelPart = arm[side].upper
	if fore.missing or fore.severed or upper.missing or upper.severed:
		return false
	var floor_y := ground_level + 0.03 * S
	if lowest_of(w) >= floor_y:
		return false
	var el: Vector3 = upper.global_transform * fore.pa
	# About the elbow's own hinge, the way that bends it (the hand comes up in front): turned
	# about any other line, or the other way, an arm hanging straight down went up behind him,
	# bent back past what an elbow does, and the joint threw it about.
	var hinge: Vector3 = upper.global_transform.basis.x.normalized()
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var rv: Vector3 = hand_world(side) - el
	var sg := 1.0 if (Basis(hinge, 0.3) * rv).dot(fwd + Vector3.UP) >= (Basis(hinge, -0.3) * rv).dot(fwd + Vector3.UP) else -1.0
	var turn := Transform3D(Basis(hinge, 0.15 * sg), Vector3.ZERO)
	var about := Transform3D(Basis(), el) * turn * Transform3D(Basis(), -el)
	for k in 16:
		fore.global_transform = about * fore.global_transform
		for b in w.bodies():
			if b is Node3D:
				b.global_transform = about * b.global_transform
		if lowest_of(w) >= floor_y:
			break
	return true

## A weapon in hand never stays in the sand: one more than a few centimetres in is pushed up at
## its lowest point, so it drags along the top (dug in, the hand's pull held it there while he
## ran, user). Not a weapon stuck in a body, a chain's head or one held by a man down.
static var unground_on := true   # (probes: off, to see what it changes)
func _unground(side: String) -> void:
	var w: Weapon = weapons[side]
	if not unground_on or w == null or w.is_shield or w.stuck != null or w.design.get("chain") != null or state != "stand":
		return
	var xf: Transform3D = w.global_transform
	var lo := Weapon.box_low_y(xf, w.local_box())
	if ground_level - lo < 0.04:
		return
	# The box is in: is a cube of it? (Held aslant, the box's corner dips where no cube is.)
	lo = INF
	var at := Vector3.ZERO
	for i in w.vox.size():
		if w.alive[i]:
			var q: Vector3 = xf * (Vector3(w.vox[i][0], w.vox[i][1], w.vox[i][2]) * w.vs)
			if q.y < lo:
				lo = q.y
				at = q
	lo -= (absf(xf.basis.x.y) + absf(xf.basis.y.y) + absf(xf.basis.z.y)) * w.vs * 0.5
	var depth := ground_level - lo
	if depth < 0.04:
		return
	var up_v := depth * 25.0 - w.linear_velocity.y
	if up_v > 0.0:
		w.apply_impulse(Vector3.UP * up_v * w.mass * 0.5, at - w.global_position)

## A giant's feet do not meet the sand of themselves (his legs have no collision with it: the gait plants his soles, and pushes the sole's own mark up out of it, in `_leg_end`), and when he strode fast
## or stooped to strike, the heel or the toe of a shin went into it: 14 to 23 cm at a man's size, with nobody touching him, in one sample in a hundred of a bout past 12 cm and in one in thirty past 8 (a man's,
## 11 at the most, one in a hundred past 8; user, #443: "the giants' legs sometimes go through the floor in a fight"). The lowest corners of a shin's flesh are lifted out of the sand, from FOOT_SINK_OK of a man's size
## in, by all that is beyond it each step, 0.3 of a man's size at the most (a leg's own motors pull it down again, so a push left it in: a nudge of its place, as a weapon's blade is turned up out of the sand, `_lift_off_sand`).
## A giant of myth only: a man's gait is as it was.
const FOOT_SINK_OK := 0.08
static var unground_feet_on := true   # (probes: off, to see what it changes)
var _foot_pts := {}      # shin -> the lowest corners of its flesh (the shin's own frame), worked out once
var _giant_myth := -1    # -1 not asked, 0 no, 1 a giant of myth (Physique.GIANTS)
func _unground_feet() -> void:
	if not unground_feet_on or state == "dead":
		return
	if _giant_myth < 0:
		_giant_myth = 1 if Physique.giant_of(self) != "" else 0
	if _giant_myth == 0:
		return
	for side in ["L", "R"]:
		var shin: VoxelPart = by_name.get("shin" + side)
		if shin == null or shin.severed or shin.hanging or shin.missing:
			continue
		var pts: Array = _foot_pts.get(shin, [])
		if pts.is_empty():
			pts = _foot_corners(shin)
			_foot_pts[shin] = pts
		var xf: Transform3D = shin.global_transform
		var worst := 0.0
		for q: Vector3 in pts:
			worst = maxf(worst, ground_level - (xf * q).y - FOOT_SINK_OK * S)
		if worst <= 0.0:
			continue
		shin.global_position += Vector3(0.0, minf(worst, 0.3 * S) * 1.0, 0.0)
		if shin.linear_velocity.y < 0.0:
			shin.linear_velocity.y *= 0.3

## The corners of the lowest two rows of a shin's voxels (their centres, in its own frame): the toe and the heel on each side.
func _foot_corners(shin: VoxelPart) -> Array:
	var lps := shin.local_positions()
	var ylo := INF
	for i in lps.size():
		if shin.alive[i] == 1:
			ylo = minf(ylo, lps[i].y)
	var s := shin.vf * shin.part_scale
	var lo := Vector3(INF, ylo, INF)
	var hi := Vector3(-INF, ylo, -INF)
	for i in lps.size():
		if shin.alive[i] == 1 and lps[i].y < ylo + 1.5 * s:
			lo.x = minf(lo.x, lps[i].x)
			lo.z = minf(lo.z, lps[i].z)
			hi.x = maxf(hi.x, lps[i].x)
			hi.z = maxf(hi.z, lps[i].z)
	if lo.x == INF:
		return []
	return [Vector3(lo.x, ylo, lo.z), Vector3(lo.x, ylo, hi.z), Vector3(hi.x, ylo, lo.z), Vector3(hi.x, ylo, hi.z)]

## A weapon in your hands does not collide with your own body or your other weapon.
func _exempt(w: Weapon) -> void:
	for b in w.bodies():
		for p in parts:
			b.add_collision_exception_with(p)
		for o in weapons.values():
			if o and o != w:
				for ob in o.bodies():
					b.add_collision_exception_with(ob)

## The hand on a weapon: a shield hangs on a pin; a blade is held fast but for the wrist, which
## turns it about its own length (the wheel sets the edge, _drive_wrist turns it there). A
## bow, a crossbow or a chain weapon is simply held fast.
func _grip_joint(fore: VoxelPart, w: Weapon, hand: Vector3) -> Joint3D:
	if w.is_shield:
		return _joint_at(fore, w, hand, false)
	var j := Generic6DOFJoint3D.new()
	add_child(j)
	if has_wrist(w):
		var ax := PD.quat_of(w) * Vector3.UP
		var o := ax.cross(Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		j.global_transform = Transform3D(Basis(ax, o, ax.cross(o)), hand)
		j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, false)
	else:
		j.global_position = hand
	j.node_a = fore.get_path()
	j.node_b = w.get_path()
	# (Where it holds the two, in each body's own frame: _throw_hold moves the weapon's end of it.)
	var fr: Transform3D = j.global_transform
	j.set_meta("frame_a", fore.global_transform.affine_inverse() * fr)
	j.set_meta("frame_b", w.global_transform.affine_inverse() * fr)
	return j

## A long pointed shaft (spear, javelin, trident): held and thrust point first.
static func is_spear(w) -> bool:
	if w == null:
		return false
	if not w.has_meta("spear"):
		w.set_meta("spear", w.point_first() and w.design.get("chain") == null)
	return bool(w.get_meta("spear"))

static func has_wrist(w) -> bool:
	return w != null and not w.is_shield and not w.design.has("shoots") and w.design.get("chain") == null

func _joint_at(a: RigidBody3D, b: RigidBody3D, at: Vector3, fixed: bool) -> Joint3D:
	var j: Joint3D
	if fixed:
		j = Generic6DOFJoint3D.new()
	else:
		j = PinJoint3D.new()
	add_child(j)
	j.global_position = at
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	return j

## A two-hander given at a bout's start: the sword arm's forearm is first bent forward at the
## elbow (the upper arm left hanging), the weapon with it, so that the other end of the grip is in
## front of him when the off hand closes on it. (Laid as the hanging arm had it, that end was at
## his hip, behind his front: the hand closed on it there, let go of it a tenth of a second later,
## and took it again in front, twice over.) Bent about the elbow's own hinge only: turned in across
## the body as well, the forearm was set further aside than the elbow lets it go, and a longsword's
## hands ranged a tenth less far through the rest of the bout (test_arms).
func _guard_two_hander(w: Weapon) -> void:
	var fore: VoxelPart = arm.R.fore
	var upper: VoxelPart = arm.R.upper
	if fore.missing or fore.severed or upper.missing or upper.severed:
		return
	var was := fore.global_transform
	var hinge: Vector3 = upper.global_transform.basis.x.normalized()
	var ahead: Vector3 = torso.global_transform.basis * Vector3(0, 0.15, 1.0)
	ahead -= hinge * ahead.dot(hinge)
	if ahead.length_squared() < 1e-6:
		return
	var el: Vector3 = upper.global_transform * fore.pa
	var l2 := (hand_point - fore.ca).length() * grown
	_point_part(fore, fore.ca, hand_point, el, el + ahead.normalized() * l2)
	var moved: Transform3D = fore.global_transform * was.affine_inverse()
	for b in w.bodies():
		if b is Node3D:
			b.global_transform = moved * b.global_transform
	# (Brought round to the guard from a hand hanging low, its point could still be in the sand.)
	_lift_off_sand("R", w)

func _attach_off_hand(w: Weapon, move_arm := true) -> void:
	if not w or is_bow(w):
		return   # the off hand of an archer draws the string; it does not hold the stave
	# Both hands on one haft, the arms let each other by for as long as they hold it (_grip_reach
	# ends it), as they did already when the haft was taken up by hand (pick_up). The bodies hold
	# the blade in line with the guard arm's forearm, which is drawn turned off it, elbow down
	# (_swivel_drawing): the other hand's place on the haft lies in the middle of that forearm as
	# the bodies have it, and its own forearm, knocking against what is not drawn there, was
	# thrown up over it, the elbow by his head and the forearm down across his face, and lay
	# jammed there whatever drove it (user, an image). A man's arms only: a giant's guard arm is
	# drawn where it is.
	if not forearms_pass and elbow_low_on and S < 1.6:
		_forearms_pass(true)
	var o := two_off()
	var fore: VoxelPart = arm[o].fore
	var at := w.global_transform * w.grip_off
	if not move_arm:
		# (The hand got there itself: it closes on the haft where it is.)
		weapon_joints[o] = _joint_at(fore, w, hand_world(o), false)
		return
	# The whole arm reaches for the haft: the forearm put there alone stood a hand's breadth off
	# the upper arm for a third of a second (the sweep), at every bout's start with a two-hander.
	_reach_arm(o, at)
	fore.global_position += at - hand_world(o)
	weapon_joints[o] = _joint_at(fore, w, at, false)

## Lays the arm out to put its hand at `target` (world): the upper arm turned about the shoulder
## and the forearm about the elbow, each the least way (FABRIK, the shoulder held where it is).
## Out of reach, the arm points at it as far as it goes.
func _reach_arm(side: String, target: Vector3) -> void:
	var up: VoxelPart = arm[side].upper
	var fore: VoxelPart = arm[side].fore
	if up.parent_part == null:
		return
	var sh: Vector3 = up.parent_part.global_transform * up.pa
	var el: Vector3 = up.global_transform * fore.pa
	var l1 := (fore.pa - up.ca).length() * grown
	var l2 := (hand_point - fore.ca).length() * grown
	if l1 < 1e-4 or l2 < 1e-4:
		return
	for i in 8:
		el = target + (el - target).normalized() * l2
		el = sh + (el - sh).normalized() * l1
	_point_part(up, up.ca, fore.pa, sh, el)
	_point_part(fore, fore.ca, hand_point, el, el + (target - el).normalized() * l2)

## Turns a part the least way that lays its own `from`→`to` along `a`→`b` (world), with `from` at `a`.
func _point_part(p: VoxelPart, from: Vector3, to: Vector3, a: Vector3, b: Vector3) -> void:
	var bs := p.global_transform.basis
	var cur := (bs * (to - from)).normalized()
	var want := (b - a).normalized()
	if cur.dot(want) < -0.999 or want == Vector3.ZERO:
		return
	if cur.dot(want) < 0.99999:
		bs = Basis(Quaternion(cur, want)) * bs
	p.global_transform = Transform3D(bs, a - bs * from)

func release(side: String) -> Weapon:
	var w: Weapon = weapons[side]
	if not w:
		return null
	if fixed_hand[side] and not arm[side].fore.severed:
		return null
	throw_hold[side] = 0.0
	throw_loose[side] = false
	if weapon_joints[side]:
		weapon_joints[side].queue_free()
		weapon_joints[side] = null
	var off_s := two_off()
	if side == two_side and two_handed and weapon_joints[off_s]:
		weapon_joints[off_s].queue_free()
		weapon_joints[off_s] = null
	two_handed = false if side == two_side else two_handed
	if side == two_side:
		grip_want = false
		grip_wait = 0.0
		two_side = "R"   # (out of the left hand held from the left: the right is the guard hand again)
	weapons[side] = null
	if arm[side].fore.severed:
		fell_with_arm[side] = w
	# A temporary fooled edge belongs to this grip. A pickup can
	# happen before the pair's next physics callback.
	if w.has_meta(&"ord_fool_edge"):
		w.remove_meta(&"ord_fool_edge")
	w.holder = null
	w.welded = false
	for b in w.bodies():
		if b is Weapon:
			b.draw_shift = Vector3.ZERO
			b.draw_turn = Transform3D()
	# Loose: for a moment more it ignores the body that let it go, then it hits anyone.
	w.last_side = side
	w.own_by = self
	w.own_t = 0.35
	if Combat.current and not Combat.current.loose_weapons.has(w):
		Combat.current.loose_weapons.append(w)
	return w

## A pot is thrown from a free hand; with both hands full, one of them puts what it holds out of
## sight, takes the pot, throws it, and then has its own back (user). Put away, the weapon is let
## go of, hidden and touches nothing, and it stays his (not lying loose for anyone to take);
## Fighter.unstow puts it back in the hand as it was held. False if that hand has nothing it
## can put down (a blade arm keeps its blade).
func stow(side: String) -> bool:
	var w: Weapon = weapons[side]
	if w == null or stowed[side] != null or fixed_hand[side]:
		return false
	if side == two_side and two_handed:
		toggle_grip()
	if weapon_joints[side]:
		weapon_joints[side].queue_free()
		weapon_joints[side] = null
	weapons[side] = null
	stowed[side] = w
	for b in w.bodies():
		if not is_instance_valid(b):
			continue
		b.visible = false
		if b is RigidBody3D:
			b.set_meta("stow_lm", [b.collision_layer, b.collision_mask])
			b.collision_layer = 0
			b.collision_mask = 0
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
			b.freeze = true
	return true

## The weapon put away for a throw, back in the hand that held it, gripped as it was (that hand
## gone, or holding something else by now: it falls at his feet instead).
func unstow(side: String) -> void:
	var w = stowed[side]
	stowed[side] = null
	if w == null or not is_instance_valid(w):
		return
	var fore: VoxelPart = arm[side].fore
	var hand := hand_world(side)
	var back: bool = weapons[side] == null and not fore.severed and not fore.missing and state != "dead"
	var rot: Quaternion = Quaternion(UP, yaw) if w.is_shield else PD.quat_of(fore) * grip_q(w)
	var to := Transform3D(Basis(rot) * grown, hand - rot * w.grip_main * grown)
	var shift: Transform3D = to * w.global_transform.affine_inverse()
	for b in w.bodies():
		if not is_instance_valid(b):
			continue
		if b != w:
			b.global_transform = shift * b.global_transform
		b.visible = true
		if b is RigidBody3D:
			var lm = b.get_meta("stow_lm", null)
			if lm is Array:
				b.collision_layer = int(lm[0])
				b.collision_mask = int(lm[1])
			b.remove_meta("stow_lm")
			b.freeze = false
			b.linear_velocity = fore.linear_velocity
			b.angular_velocity = Vector3.ZERO
	w.global_transform = to
	w.snap_drawing()
	if back:
		weapons[side] = w
		weapon_joints[side] = _grip_joint(fore, w, hand)
		return
	w.holder = null
	w.welded = false
	w.last_side = side
	w.own_by = self
	w.own_t = 0.35
	if Combat.current and not Combat.current.loose_weapons.has(w):
		Combat.current.loose_weapons.append(w)

## H: the off hand takes hold of the main weapon's haft too, or lets go of it (character.js
## toggleGrip). Two hands: more power and better control of a heavy weapon; one: the off hand
## is free. Returns "one", "two" or null.
func toggle_grip() -> Variant:
	# A weapon in the left hand alone crosses to the right first, then both take it (held from the
	# left side, J having put it there, it stays in the left and the right takes the haft below).
	if two_side == "R" and not weapons.R and weapons.L and not weapons.L.is_shield and alive:
		swap_hands()
	var o := two_off()
	var w: Weapon = weapons[two_side]
	if not w or w.is_shield or not alive or w.design.get("chain") != null:
		return null
	if two_handed or grip_wait > 0.0 or grip_want:
		grip_wait = 0.0
		grip_want = false
		if weapon_joints[o]:
			weapon_joints[o].queue_free()
			weapon_joints[o] = null
		two_handed = false
		two_front = null
		two_gap = null
		return "one"
	if not off_hand_free() or fixed_hand.R or fixed_hand.L:
		return null
	# Room on the grip for the other fist, at its far end; on a short grip the hands crushed
	# together and the arms locked against each other in a swing.
	var off_at = w.two_hand_off()
	if off_at == null:
		return "short"
	w.grip_off = off_at
	# A shield on the off arm is let fall to the sand: the hand is wanted on the haft. A weapon
	# in it is not: H never throws a weapon away (user: H on a weapon just taken up off the sand
	# dropped it); he is told his hand is full.
	if weapons[o] and not weapons[o].is_shield:
		return "full"
	if weapons[o] and not release(o):
		return null
	# Never onto the haft behind his back (user): where that end of it is behind him, the hand
	# reaches for it in front and closes on it when the haft comes round (_grip_reach).
	grip_want = true
	if _out_front(w.global_transform * w.grip_off) != Vector3.ZERO and not is_bow(w):
		grip_wait = 1.5
		return "wait"
	two_handed = true
	_attach_off_hand(w)
	return "two"

static var off_lets_go_down := true   # (probes: false, to see a fall as it was, a before picture)

## H was pressed with the other end of the haft behind him: the off hand takes it once it is out
## in front and in reach. And with both on it, an off hand dragged round behind his back (a low
## stroke across to the far hip) lets go rather than stay there; it takes hold again in front.
func _grip_reach(dt: float) -> void:
	# (The grip over, the arms knock against each other again once they are apart: switched back
	# while one still lay through the other, they were thrown apart.)
	if forearms_pass and not grip_gentle and not two_handed and _arms_apart():
		_forearms_pass(false)
	var o := two_off()
	var w: Weapon = weapons[two_side]
	if two_handed and state == "down" and weapon_joints[o] and off_lets_go_down:
		# Knocked down, the other hand lets go of the haft to break his fall, the weapon kept in the
		# guard hand; it takes hold again once he is on his feet. (Held on, a heavy head flung over
		# drew that arm up over his head and folded it back as he sat in the sand: user, image 6.)
		_off_hand_off_haft()
		grip_want = true
		grip_wait = 0.0
		return
	if two_handed:
		grip_wait = 0.0
		grip_want = true
		if state == "stand" and w and weapon_joints[o] and _out_front(hand_world(o)).length() > 0.04 * S:
			haft_behind_t += dt
			if haft_behind_t > 0.12:
				haft_behind_t = 0.0
				_off_hand_off_haft()
				grip_want = true   # (let go for a moment only: it goes after the haft again)
				grip_wait = 1.5
		else:
			haft_behind_t = 0.0
		return
	haft_behind_t = 0.0
	# A throw is made with one hand (_drive_arm lets the other go of the haft): while it is wound
	# up and let fly the other hand keeps clear of it, and takes hold again only if the weapon is
	# still his afterwards. (It went after the haft drawn back over the shoulder, out of its reach
	# and behind him, the whole wind-up long: user, a throw from both hands, the hands shaking hard.)
	if throwing[two_side]:
		grip_wait = 0.0
		grip_gentle = false
		return
	# Meant to hold it in both hands: the reach goes on until the hand is on the haft again (it
	# gave up after a second and a half, user video 1026), for as long as the off hand is free
	# for it; it waits while that hand is busy (a pot, a weapon taken up in it ends it).
	if grip_want and grip_wait <= 0.0:
		if w == null or w.is_shield or weapons[o] or w.design.get("chain") != null or fixed_hand.R or fixed_hand.L or w.grip_off == null:
			grip_want = false
		elif held_item == null and off_hand_free() and state == "stand":
			grip_wait = 0.5
			grip_gentle = false
	if grip_wait <= 0.0:
		grip_gentle = false
		return
	grip_wait -= dt
	if w == null or w.is_shield or weapons[o] or held_item != null or not off_hand_free() or state != "stand":
		grip_wait = 0.0
		return
	var at: Vector3 = w.global_transform * w.grip_off
	if _out_front(at) == Vector3.ZERO and hand_world(o).distance_to(at) < (0.07 if grip_gentle else 0.35) * S:
		grip_wait = 0.0
		two_handed = true
		_attach_off_hand(w, not grip_gentle)
		grip_gentle = false

## J: what is in each hand changes hands (a sword to the left, a shield to the right, or the
## one weapon across to the empty hand); with both hands on one haft, the hands change over on it
## (switch_two_side). Not with an arm gone or a weapon fixed to a stump. Returns true if anything
## moved.
func swap_hands() -> bool:
	if alive and two_handed and held_item == null:
		return switch_two_side()
	if not alive or two_handed or held_item != null or (not weapons.R and not weapons.L):
		return false
	for side in ["R", "L"]:
		var fore: VoxelPart = arm[side].fore
		if fixed_hand[side] or fore.severed or fore.hanging or fore.missing or fore.prosthetic != "" or arm[side].upper.severed or arm[side].upper.hanging or arm_broken(side):
			return false
	var r := release("R")
	var l := release("L")
	for pair in [[r, "L", "R"], [l, "R", "L"]]:
		var w = pair[0]
		if w:
			w.own_t = 0.0
			if Combat.current:
				Combat.current.loose_weapons.erase(w)
			# Never let fall on the way: if the other hand cannot take it, it stays where it was.
			if not pick_up(pair[1], w) and not pick_up(pair[2], w):
				w.own_t = 0.35
	# A two-hander that crossed to the right takes the off hand back onto its haft.
	return true

## J with both hands on one haft: the hands change over and he holds it from his other side (the
## left hand at the guard and the right below it, or back again): the arms and the weapon are
## laid at once as the mirror of where they were, each hand where the other was, so the weapon
## stands at the same guard on his other side (user: hold the weapon in both hands from the left
## side too). Not in a thrust or a throw, with a hand hurt, a blade arm or the weapon stuck in a
## man: false then.
func switch_two_side() -> bool:
	var m := two_side
	var o := two_off()
	var w: Weapon = weapons[m]
	if w == null or not alive or not two_handed or w.is_shield or weapons[o] != null or held_item != null or state != "stand":
		return false
	if w.stuck != null or thrust_line[m] != null or throw_anim != null or not has_wrist(w):
		return false
	for sd in ["R", "L"]:
		if fixed_hand[sd] or not hand_works(sd) or reach[sd] != null or throwing[sd] or stowed[sd] != null:
			return false
	var jm = weapon_joints[m]
	var jo = weapon_joints[o]
	if jm == null or jo == null or not is_instance_valid(jm) or not is_instance_valid(jo):
		return false
	# The mirror: the plane down the middle of his chest.
	var n: Vector3 = torso.global_transform.basis.x.normalized()
	var c0: Vector3 = torso.global_position
	var md := func(d: Vector3) -> Vector3: return d - n * (2.0 * d.dot(n))
	var mp := func(p: Vector3) -> Vector3: return c0 + md.call(p - c0)
	var ma := func(a: Vector3) -> Vector3: return -md.call(a)   # (a turn: mirrored, it goes the other way)
	# A body laid as its mirror image: its frame reflected, and reflected back about one of its own
	# axes about which it is the same either way (an arm about its width, a weapon about its flat),
	# so it is still turned, not turned inside out.
	var mt := func(t: Transform3D, flip: int) -> Transform3D:
		var ax: Array = [md.call(t.basis.x), md.call(t.basis.y), md.call(t.basis.z)]
		ax[flip] = -(ax[flip] as Vector3)
		return Transform3D(Basis(ax[0], ax[1], ax[2]), mp.call(t.origin))
	# (The elbows let go of any bend they were set to: the arms change places.)
	for sd in ["R", "L"]:
		_hold_elbow(sd, 0.0, false, 0.0)
		_lock_elbow_straight(sd, false)
	var was := {}
	for sd in ["R", "L"]:
		var up: VoxelPart = arm[sd].upper
		var fo: VoxelPart = arm[sd].fore
		was[sd] = [up.global_transform, fo.global_transform, up.linear_velocity, up.angular_velocity, fo.linear_velocity, fo.angular_velocity]
	jm.queue_free()
	jo.queue_free()
	weapon_joints[m] = null
	weapon_joints[o] = null
	for sd in ["R", "L"]:
		var src: Array = was["L" if sd == "R" else "R"]
		var up: VoxelPart = arm[sd].upper
		var fo: VoxelPart = arm[sd].fore
		up.global_transform = mt.call(src[0], 0)
		fo.global_transform = mt.call(src[1], 0)
		up.linear_velocity = md.call(src[2])
		up.angular_velocity = ma.call(src[3])
		fo.linear_velocity = md.call(src[4])
		fo.angular_velocity = ma.call(src[5])
		up.snap_drawing()
		fo.snap_drawing()
	for b in w.bodies():
		if b is RigidBody3D:
			b.global_transform = mt.call(b.global_transform, 2)
			b.linear_velocity = md.call(b.linear_velocity)
			b.angular_velocity = ma.call(b.angular_velocity)
	w.snap_drawing()
	weapons[o] = w
	weapons[m] = null
	two_side = o
	# The guard hand's grip made where the mirror laid it (the weapon in line with the forearm, as
	# it was in the other), the other hand closing on the haft where it is.
	weapon_joints[o] = _grip_joint(arm[o].fore, w, hand_world(o))
	weapon_joints[m] = _joint_at(arm[m].fore, w, hand_world(m), false)
	# What the guard hand was doing goes over to the other, mirrored: its aim, its mark, its pace.
	var aq = aim_q[m]
	aim_q[o] = mt.call(Transform3D(Basis(aq as Quaternion), c0), 2).basis.get_rotation_quaternion() if aq is Quaternion else null
	aim_q[m] = null
	aim_tw[o] = aim_tw[m]
	aim_w[o] = ma.call(aim_w[m] as Vector3)
	aim_w[m] = Vector3.ZERO
	for d in [hand_lead, prev_target]:
		d[o] = mp.call(d[m]) if d[m] is Vector3 else d[m]
	lead_vel[o] = md.call(lead_vel[m] as Vector3)
	target_vel[o] = md.call(target_vel[m] as Vector3)
	for d in [swing_reach, swing_hold, chop_mem]:
		d[o] = d[m]
	var hi = hand_input[m]
	if hi is Dictionary:
		hand_input[o] = {"x": -float(hi.get("x", 0.0)), "y": float(hi.get("y", 0.0))}
	var em = mark_eased[m]
	var eo = mark_eased[o]
	mark_eased[o] = [-float(em[0]), float(em[1])] if em is Array else null
	mark_eased[m] = [-float(eo[0]), float(eo[1])] if eo is Array else null
	for d in [pane_prev, elbow_prev, thrust_aim]:
		d[o] = null
		d[m] = null
	two_front = null
	two_gap = null
	haft_i = Vector3.ZERO
	return true

## Slowed for `seconds` to `factor` of the pace (ice, honey, poison); a weaker slow does not
## replace a stronger one.
func slow(seconds: float, factor: float) -> void:
	if slow_timer > 0.0 and slow_factor < factor:
		slow_timer = maxf(slow_timer, seconds * 0.5)
		return
	slow_timer = seconds
	slow_factor = factor

## Caught in a net (bola, weighted net): a quarter of the pace until it is off. A thrown net hangs on him as the net it is (Items, NetSim: `box` false); the bola's tangle is the haze of rope round him.
func set_net(on: bool, seconds := 4.0, box := true) -> void:
	net_timer = seconds if on else 0.0
	if on and box and net_mesh == null and DisplayServer.get_name() != "headless":
		net_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(12, 14, 8) * V * Sb
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.54, 0.42, 0.23, 0.6)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.material = m
		net_mesh.mesh = bm
		torso.add_child(net_mesh)
	if net_mesh:
		net_mesh.visible = on

## G next to a weapon lying loose (or stuck in someone): the nearest free hand reaches for its
## grip and takes it when it gets there (_reach_tick), never before; a hand already reaching
## goes on reaching.
func grab_nearest(list: Array, only_side := "") -> Weapon:
	if not alive:
		return null
	for side in ["R", "L"]:
		if (only_side == "" or side == only_side) and reach[side] != null:
			return reach[side].w
	for side in ["R", "L"]:
		if only_side != "" and side != only_side:
			continue
		var best := takeable(list, side)
		if best and reach_for(side, best):
			return best
	# His weapon arm out and his good hand on a shield: the shield is let go of and the hand takes the
	# weapon lying by him (see swap_target).
	var sw := swap_target(list)
	if not sw.is_empty() and (only_side == "" or only_side == sw.side):
		var shield: Weapon = release(sw.side)
		if shield != null and reach_for(sw.side, sw.w):
			return sw.w
	return null

## A player whose weapon arm is out (broken, hanging, cut off) and whose good hand holds only a shield
## can do nothing but run (user: with the weapon arm gone he lived on and could not fight): G lets the
## shield go and takes the weapon lying in that hand's reach, a sword or a spear, never another
## shield. {side, w}, or {} when it does not apply (he has an arm to strike with, no good hand
## on a shield, nothing lying by him).
func swap_target(list: Array) -> Dictionary:
	if not player or not alive:
		return {}
	for side in ["R", "L"]:
		var w = weapons[side]
		if hand_works(side) and (w == null or not w.is_shield):
			return {}   # (a hand free, or striking with a weapon: nothing to swap)
	for side in ["R", "L"]:
		var sh = weapons[side]
		if sh != null and sh.is_shield and hand_works(side) and not fixed_hand[side] and reach[side] == null:
			var best := takeable(list, side, true)
			if best != null and not best.is_shield:
				return {"side": side, "w": best}
	return {}

## The weapon in `list` that `side`'s hand would go for on G (null: none in its reach, or the hand
## is not free). The HUD's "Pick up" prompt asks this too, so it shows exactly when G would work.
func takeable(list: Array, side: String, held_ok := false) -> Weapon:
	if not alive or (weapons[side] and not held_ok) or arm[side].fore.severed or arm[side].fore.hanging or (side == two_off() and two_handed) or (holding != null and holding.side == side):
		return null
	var hand := hand_world(side)
	var best: Weapon = null
	# (A man's hand's breadth, 0.75 m, in the size of whoever has the hand: the rest of the take is in his size already (CLOSE_R, the step to it). A giant's hand hangs a metre and more off
	# the line his chest goes along, so it was never within 0.75 m of a weapon he stood over: no reach began and he went over it and round it for as long as ten seconds, user's video:
	# "the giants get stuck when their weapon falls, he turns round himself".)
	var bd := 0.75 * maxf(1.0, S)
	for w in list:
		if not is_instance_valid(w) or w.holder != null or w.alive_count() == 0:
			continue
		var g: Vector3 = w.grip_world()
		# Reaching down counts for little: a weapon on the sand by your feet is in reach.
		var dx := Vector2(g.x - hand.x, g.z - hand.z).length()
		var dy := hand.y - g.y
		if dy < -0.5 or dy > 1.7 * S:
			continue
		var d := dx + maxf(0.0, dy - 0.4) * 0.15
		if d < bd:
			bd = d
			best = w
	return best

## Taking a weapon up is the hand's own doing (user: no weapon ever jumps into a hand): the hand
## goes to the grip where it lies (he stoops to one on the sand), the fingers close on it and
## draw it into the palm, and the wrist turns it into line with the forearm; only then is it
## held. One stuck in a body stays stuck in it, the hand on its grip, until it is wrenched out.
const REACH_T := 2.2      # how long a hand goes on reaching for a grip before it gives up (s)
const CLOSE_R := 0.12     # the palm this near the grip (x S): the fingers take it
const GRAB_BEND_NEAR := 0.9   # a man on the sand this near (x S, along the sand): he stoops to take hold of him
const GRAB_DEEP_RATE := 1.2   # the hand still above a man on the sand with the stoop at its fullest: bent on over at this rate (per s)
const GRAB_DEEP_LEAN := 0.3   # and the trunk leans this much farther (radians) when he is bent right over
const TURN_T := 1.2       # how long the fist may take drawing it in and turning it into line (s)

func reach_for(side: String, w: Weapon) -> bool:
	if w == null or not is_instance_valid(w) or w.holder != null or not _hand_can_take(side) or reach[side] != null:
		return false
	for o in ["R", "L"]:
		if reach[o] != null and reach[o].w == w:
			return false
	reach[side] = {"w": w, "t": REACH_T, "phase": "reach", "pin": null}
	# The reaching hand goes round the weapon to its grip, not into it (pushed by the knuckles it
	# slid off across the sand, and one stuck in a man shoved him away).
	_arm_exempt(side, w, true)
	return true

## The whole of him, not only the reaching arm: stooping for it, the other hand, the knees and the
## chest knocked it a metre off along the sand, out of reach (a trident, a mace lying slant: user).
func _arm_exempt(_side: String, w: Weapon, on: bool) -> void:
	for b in w.bodies():
		if b is PhysicsBody3D:
			for p in parts:
				if p.severed:
					continue
				if on:
					b.add_collision_exception_with(p)
				else:
					b.remove_collision_exception_with(p)

func _hand_can_take(side: String) -> bool:
	var fore: VoxelPart = arm[side].fore
	return alive and not weapons[side] and not fore.severed and not fore.hanging and not fore.missing and fore.prosthetic == "" and not arm[side].upper.severed and not arm[side].upper.hanging and not arm_broken(side) and not (side == two_off() and two_handed) and not (holding != null and holding.side == side)

func cancel_reach(side: String) -> void:
	var r = reach[side]
	reach[side] = null
	if r == null:
		return
	if r.pin and is_instance_valid(r.pin):
		r.pin.queue_free()
	if is_instance_valid(r.w) and r.w.holder == null:
		if r.phase == "reach":
			_arm_exempt(side, r.w, false)
		else:
			r.w.own_by = self
			r.w.own_t = 0.3   # (let go of: for a moment more it passes through the hand that had it)

## The weapon a hand is reaching for or turning into the fist, if any.
func reaching(side: String) -> Weapon:
	return reach[side].w if reach[side] != null else null

## A weapon in his hand that is stuck in a body (a blow left it there, or he took hold of one
## stuck in someone): which hand, or "".
func lodged_side() -> String:
	for side in ["R", "L"]:
		var w: Weapon = weapons[side]
		if w and w.stuck != null:
			return side
		var r = reach[side]
		if r != null and r.phase == "fist" and is_instance_valid(r.w) and r.w.stuck != null:
			return side
	return ""

## G with a weapon stuck fast in a body: he lets go of it (it stays where it is).
func let_go_lodged() -> bool:
	var side := lodged_side()
	if side == "":
		return false
	if weapons[side]:
		return release(side) != null
	cancel_reach(side)
	return true

## A weapon in his hand stuck in a body comes out of it when the hand pulls on it long and hard
## enough: the arm held off its mark by it (pulling back, stepping away, or the man it is in
## pulling the other way), both hands on the haft pulling harder, a strong man harder, a winded
## one weaker. Pulling on it drags the man it is in (the joint holds until then).
func _wrench(dt: float) -> void:
	for side in ["R", "L"]:
		var w: Weapon = weapons[side]
		if not (w and w.stuck != null):
			var r = reach[side]
			w = r.w if r != null and r.phase == "fist" and is_instance_valid(r.w) and r.w.stuck != null else null
		if w == null or (side == two_off() and two_handed and weapons[two_side] == w):
			wrench_t[side] = 0.0
			continue
		if not is_instance_valid(w.stuck.get("joint")) or not is_instance_valid(w.stuck.get("part")):
			w.unstick()   # (what it was in is gone: nothing holds it any more)
			continue
		var pull := clampf((float(arm_strain[side]) - 0.05 * S) / (0.22 * S), 0.0, 1.5)
		if side == two_side and two_handed:
			pull = maxf(pull, clampf((float(arm_strain[two_off()]) - 0.05 * S) / (0.22 * S), 0.0, 1.5)) * 1.5
		pull *= float(mods.strength) * (0.45 + 0.55 * minf(1.0, stamina / 60.0)) * (1.0 if state == "stand" else 0.4)
		wrench_t[side] += pull * dt
		stamina = maxf(0.0, stamina - pull * dt * 5.0)
		if wrench_t[side] >= float(w.stuck.get("need", 0.5)):
			wrench_t[side] = 0.0
			var at := w.stuck_point()
			var part = w.stuck.part
			w.unstick()
			if is_instance_valid(part) and not part.severed:
				part.bleed += 0.8
			lodged.emit(self, w, "free", at)

func _reach_tick(dt: float) -> void:
	stoop = maxf(0.0, stoop - dt * 2.5)
	if not grab_low:
		grab_bend = maxf(0.0, grab_bend - dt * 2.5)
		grab_deep = maxf(0.0, grab_deep - dt * 2.5)
	grab_low = false
	stoop = maxf(stoop, grab_bend)
	for side in ["R", "L"]:
		var r = reach[side]
		if r == null:
			continue
		if not is_instance_valid(r.w):
			# (Gone while the hand went for it: taken into a typed variable it failed the whole
			# step, every step, and the hand reached for nothing again.)
			cancel_reach(side)
			continue
		var w: Weapon = r.w
		r.t -= dt
		if not is_instance_valid(w) or w.holder != null or w.alive_count() == 0 or not _hand_can_take(side) or state == "dead" or (state != "stand" and r.phase != "fist" and r.phase != "take") or (r.t <= 0.0 and r.phase == "reach"):
			cancel_reach(side)
			continue
		var fore: VoxelPart = arm[side].fore
		var palm := hand_world(side)
		var g: Vector3 = w.grip_world()
		var d := palm.distance_to(g)
		if r.phase == "reach" and Vector2(g.x - torso.global_position.x, g.z - torso.global_position.z).length() > 1.4 * S:   # (a long haft lying slant has its grip a long arm's length off)
			cancel_reach(side)   # (gone out of reach: kicked away, taken, rolled off)
			continue
		if r.phase == "take":
			_take_tick(side, r, w, fore, palm, dt)
			continue
		# At the grip (and it lies loose): the fingers close on it there and then.
		if (r.phase == "reach" or r.phase == "draw") and d < CLOSE_R * S and w.stuck == null:
			_begin_take(r, w, fore, palm)
			continue
		if r.phase != "fist":
			# Down to it: he bends lower and lower while the hand is still above the grip, and no
			# lower than gets it there.
			r.bend = clampf(float(r.get("bend", 0.0)) + dt * (2.2 if palm.y > g.y + 0.03 * S else -0.8), 0.0, 1.0)
			stoop = maxf(stoop, r.bend)
			# Near enough to close on: the palm at it, or, the hand having got as low and as near as
			# it can a while, a hand's breadth off it (the fingers reach the rest: it stopped a few
			# fingers short of a grip on the sand and gave up, user).
			if r.phase == "reach" and (d < CLOSE_R * S or (d < 0.32 * S and r.t < REACH_T * 0.55)):
				r.phase = "draw"
				r.draw_t = 0.5
				r.hold = Quaternion(UP, yaw).inverse() * (palm - torso.global_position)
				for bd in w.bodies():
					if bd is RigidBody3D:
						bd.freeze = false
						bd.sleeping = false
				_exempt(w)
				if w.own_by and is_instance_valid(w.own_by) and w.own_by != self:
					w.forget_owner()
				w.own_by = self
				w.own_t = 1e9   # (his while it is in his hand: it hurts nobody until it is held)
			if r.phase == "draw":
				# The fingers close round it and draw the grip into the palm (one stuck fast does
				# not come: the hand is drawn to it instead), the arm taking the pull.
				r.draw_t -= dt
				_draw_in(w, fore, palm, g, dt)
				if d < 0.03 * S or (w.stuck != null and d < 0.08 * S):
					# In the palm: the fist closes on it there (one stuck fast in a body, as near
					# as the hand gets to it: it is drawn in properly once it is out). It hangs in it for now; the wrist
					# turns it into line next, and he straightens up with it.
					var j := PinJoint3D.new()
					add_child(j)
					j.global_position = palm
					j.node_a = fore.get_path()
					j.node_b = w.get_path()
					r.pin = j
					r.phase = "fist"
					r.t = TURN_T
					r.from = Quaternion(UP, yaw).inverse() * (palm - torso.global_position)
				elif r.draw_t <= 0.0:
					r.phase = "reach"   # it would not come: the hand goes on reaching for it
					r.t = maxf(r.t, 0.8)   # (and has the time to: it ran out between tries)
			continue
		# In the fist: he straightens up with it, the hand coming up to his guard (_drive_arm),
		# and the wrist turns it into line with the forearm against its weight and its swing.
		r.lift = minf(1.0, float(r.get("lift", 0.0)) + dt / 0.55)
		stoop = maxf(stoop, float(r.get("bend", 0.0)) * (1.0 - r.lift))
		var want: Quaternion = (Quaternion(UP, yaw) if w.is_shield else PD.quat_of(fore) * grip_q(w))
		var err := PD.rot_error(want, PD.quat_of(w))
		if w.stuck != null:
			r.t = TURN_T   # (stuck fast in a body: held on to until it comes out or he lets go)
			continue
		if d > 0.07 * S:
			# Out of the body now, and not yet in the palm: the fingers draw it in. (Well out of
			# it: the fist closes on it within a few fingers, and slipping a finger's width while
			# it turned sent it back and forth between the two for good.)
			if r.pin and is_instance_valid(r.pin):
				r.pin.queue_free()
			r.pin = null
			r.phase = "draw"
			r.draw_t = 0.5
			r.hold = Quaternion(UP, yaw).inverse() * (palm - torso.global_position)
			continue
		var wr := 24.0
		var rel := w.angular_velocity - fore.angular_velocity
		# (Turned about the fist, not its own middle: the weight out along the haft is turned too,
		# and held up against its sagging.)
		var lever := (w.global_transform * w.center_of_mass) - palm
		var about := minf(4.0, 1.0 + w.mass * lever.length_squared() / PD.inertia_of(w))
		var tq := PD.torque_for(w, err * wr * wr - rel * 2.0 * wr) * about - lever.cross(Vector3(0, -w.mass * gravity, 0))
		tq = PD.clamp_len(tq, 90.0 * MS * S * float(mods.strength))
		w.apply_torque_impulse(tq * dt)
		fore.apply_torque_impulse(-tq * dt * 0.5)
		# In line, or near it once the wrist has had a while (a light blade jitters a few degrees
		# about the line as he straightens up with it, and was let go out of line at the end of it).
		if err.length() < deg_to_rad(6.0) or (r.t < TURN_T * 0.5 and err.length() < deg_to_rad(9.0)) or r.t <= 0.0:
			var pin = r.pin
			reach[side] = null
			if pin and is_instance_valid(pin):
				pin.queue_free()
			w.own_t = 0.0
			# Taken, whether or not the wrist got it all the way into line (a long haft against the
			# sand): the grip settles it the rest of the way. (It was let fall: a spear came up
			# off the sand and dropped from the hand at once, user.)
			if pick_up(side, w, true):
				took_up.emit(self, w)

## The fingers close on a grip lying loose (user: the taking up smooth, all of it, and from the
## moment it is gripped he has it wholly in hand): from where it lies by the palm it is brought
## into the fist and turned into line with the forearm along one smooth curve, carried by the
## hand the whole way (not swung about on a pin by the wrist's torque, jittering into line),
## and then it is held: the further it has to turn, the longer (a fifth of a second for a blade
## near enough in line, under half a second for a spear lying across him).
func _begin_take(r: Dictionary, w: Weapon, fore: VoxelPart, palm: Vector3) -> void:
	if r.pin and is_instance_valid(r.pin):
		r.pin.queue_free()
	r.pin = null
	var fq := PD.quat_of(fore)
	r.phase = "take"
	r.take = 0.0
	r.q0 = fq.inverse() * PD.quat_of(w)
	r.off0 = fq.inverse() * (w.grip_world() - palm)
	var want: Quaternion = (fq.inverse() * Quaternion(UP, yaw)) if w.is_shield else grip_q(w)
	r.take_t = clampf(0.14 + 0.16 * (r.q0 as Quaternion).angle_to(want), 0.14, 0.42)
	r.from = Quaternion(UP, yaw).inverse() * (palm - torso.global_position)
	r.lift = 0.0
	for bd in w.bodies():
		if bd is RigidBody3D:
			bd.freeze = false
			bd.sleeping = false
	_exempt(w)
	if w.own_by and is_instance_valid(w.own_by) and w.own_by != self:
		w.forget_owner()
	w.own_by = self
	w.own_t = 1e9

func _take_tick(side: String, r: Dictionary, w: Weapon, fore: VoxelPart, palm: Vector3, dt: float) -> void:
	r.take = minf(1.0, float(r.take) + dt / float(r.take_t))
	var k: float = r.take * r.take * (3.0 - 2.0 * r.take)
	# He starts straightening up with it already.
	r.lift = minf(1.0, float(r.get("lift", 0.0)) + dt / 0.55)
	stoop = maxf(stoop, float(r.get("bend", 0.0)) * (1.0 - r.lift))
	var fq := PD.quat_of(fore)
	var want: Quaternion = (fq.inverse() * Quaternion(UP, yaw)) if w.is_shield else grip_q(w)
	var q: Quaternion = fq * (r.q0 as Quaternion).slerp(want, k)
	var gp: Vector3 = palm + fq * ((r.off0 as Vector3) * (1.0 - k))
	w.global_transform = Transform3D(Basis(q) * grown, gp - q * w.grip_main * grown)
	w.linear_velocity = fore.velocity_at(palm)
	w.angular_velocity = fore.angular_velocity
	if r.take >= 1.0:
		reach[side] = null
		w.own_t = 0.0
		if pick_up(side, w, true):
			took_up.emit(self, w)

## The fingers drawing a grip into the palm: the two points are brought together the way a
## joint would bring them (an impulse at each, as the bodies' masses and inertia answer it at
## that point), gently and no harder than a hand pulls, the arm taking it back.
func _draw_in(w: Weapon, fore: VoxelPart, palm: Vector3, g: Vector3, dt: float) -> void:
	var rel_v: Vector3 = w.velocity_at(g) - fore.velocity_at(palm)
	var v_des := ((palm - g) / 0.07).limit_length(1.6 * S)
	var k := PD.k_add(PD.point_k(w, g), PD.point_k(fore, palm))
	if absf(k.determinant()) < 1e-9:
		return
	var J := (k.inverse() * (v_des - rel_v)).limit_length(500.0 * MS * S * float(mods.strength) * dt)
	w.apply_impulse(J, g - w.global_position)
	fore.apply_impulse(-J, palm - fore.global_position)

## Takes `w` into the hand on `side`: the grip moved into the palm and welded there (`by_hand`:
## the hand has already brought it there itself, _reach_tick).
func pick_up(side: String, w: Weapon, by_hand := false) -> bool:
	if is_instance_valid(w) and w.get_meta(&"ord_pick_owner",get_instance_id())!=get_instance_id():
		return false
	# A delayed grab can still hold a reference to a weapon after
	# a Scavenger has lifted it. The recall removes this tag first.
	if is_instance_valid(w) and w.has_meta(&"ord_scavenged"):
		return false
	var fore: VoxelPart = arm[side].fore
	# A slipped wand returns to its own wizard. A new break during the
	# short slide must not lock him out of a hand that can still cast.
	var recall: bool = grip_when_broken and is_instance_valid(w) and w.get_meta(&"slip_recall", 0) == get_instance_id()
	if weapons[side] or fore.severed or fore.hanging or fore.missing or fore.prosthetic != "" or arm[side].upper.severed or arm[side].upper.hanging or (arm_broken(side) and not recall):
		return false
	if w.own_by and is_instance_valid(w.own_by) and w.own_by != self:
		w.forget_owner()
	if w.stuck != null:
		w.unstick()
	# Whatever state it lay there in is shed: a frozen one (a guest's, or one held still by the
	# host for them) moves again, a thrown one gets its damping back, and it is awake. Welded
	# to a body that could not move, the hand was pinned where it closed and nothing it did,
	# the throw included, came to anything.
	for b in w.bodies():
		if b is RigidBody3D:
			b.freeze = false
			b.sleeping = false
			b.can_sleep = false   # (one that lay loose may have been let sleep: Combat._rest_weapons)
	w.linear_damp = 0.0   # (the world's own damping again; -1 is not a value Godot 4.7 takes)
	w.angular_damp = 0.0
	var rot: Quaternion = Quaternion(UP, yaw) if w.is_shield else PD.quat_of(fore) * grip_q(w)
	var hand := hand_world(side)
	if by_hand and not recall and w.has_meta(&"ord_thorn_crown"):
		var crown: Variant = w.get_meta(&"ord_thorn_crown")
		if is_instance_valid(crown):
			crown.reached(self,side,w,hand)
	w.global_transform = Transform3D(Basis(rot) * grown, hand - rot * w.grip_main * grown)
	w.linear_velocity = fore.linear_velocity
	w.angular_velocity = Vector3.ZERO
	_exempt(w)
	# The arm starts fresh with it: no stroke, throw or set elbow carried over from before.
	swing_hold[side] = 0.0
	swing_reach[side] = 0.0
	throw_pose[side] = false
	throwing[side] = false
	behind_t[side] = 0.0
	if fore.has_meta("elbow_set"):
		_hold_elbow(side, 0.0, false, 0.0)
	w.set_held_by(self)
	w.thrown_t = 0.0
	w.thrower = null
	w.own_t = 0.0
	weapons[side] = w
	weapon_joints[side] = _grip_joint(fore, w, hand)
	w.welded = not w.is_shield
	aim_q[side] = null
	if Combat.current:
		Combat.current.loose_weapons.erase(w)
	if side == two_side and w.design.get("twoHanded", false) and not weapons[two_off()] and off_hand_free() and w.two_hand_off() != null:
		if by_hand:
			# Taken up by hand: the other hand goes to the haft too and takes it when it is there.
			w.grip_off = w.two_hand_off()
			grip_wait = 1.5
			grip_gentle = true
			grip_want = true
			_forearms_pass(true)
		else:
			two_handed = true
			_attach_off_hand(w)
	return true

## A spear thrown is held where it balances, across the hand (user: the spear held at the right
## point; and over the shoulder, as a javelin is thrown). As the arm draws back to throw, the hand
## shifts its hold along the shaft from the grip to the spear's point of balance
## (Weapon.throw_point), and the fist goes loose on it: carried, a weapon is welded down the
## forearm's line, and held at its middle that way half the shaft ran back through the arm; held
## to be thrown the shaft turns in the fist (the grip joint holds its one point, _throw_grip), the
## wrist keeping it on the line it will fly (_drive_shaft) while the forearm stands up to the hand
## from the elbow and then comes over with the throw. The throw given up, the hold goes back to
## the grip and, with the forearm down the shaft's line again, the fist closes on it as it was.
const THROW_SHIFT_T := 0.12
const THROW_HAND := Vector3(0.02, 0.33, 0.0)   # the hand wound up, from its shoulder (of S): out, up, forward; and
const THROW_HAND_BACK := -0.2                   # as far back as this at the full wind-up
const THROW_OUT := Vector3(0.05, 0.42, 0.55)   # where the throw drives it
const THROW_LOCK_ANGLE := 0.14   # rad: the forearm this near the shaft's line, the fist closes on it again
const THROW_LOCK_T := 0.7        # s: or after this long
const G6_GET_PARAM := ["get_param_x", "get_param_y", "get_param_z"]
const G6_GET_FLAG := ["get_flag_x", "get_flag_y", "get_flag_z"]
func _throw_hold(side: String, w, on: bool, dt: float) -> void:
	if w == null or not is_instance_valid(w) or weapon_joints[side] == null or not is_instance_valid(weapon_joints[side]):
		throw_hold[side] = 0.0
		throw_loose[side] = false
		return
	throw_hold[side] = move_toward(float(throw_hold[side]), 1.0 if on else 0.0, dt / THROW_SHIFT_T)

## How far that hand's hold is the throw's (0 the carry's .. 1), eased.
func _throw_over(side: String) -> float:
	var k: float = throw_hold[side]
	return k * k * (3.0 - 2.0 * k)

## The forearm's turn on the line `f_dir` (elbow to hand) from an upper arm on `u_dir`: its hinge
## across the two, no twist in the elbow.
func _fore_across(fore: VoxelPart, f_dir: Vector3, u_dir: Vector3) -> Quaternion:
	var x := f_dir.cross(u_dir)
	if x.length_squared() < 1e-4:
		x = PD.quat_of(fore) * Vector3.RIGHT
		x -= f_dir * x.dot(f_dir)
		if x.length_squared() < 1e-6:
			x = f_dir.cross(Vector3.UP if absf(f_dir.y) < 0.9 else Vector3.FORWARD)
	x = x.normalized()
	return PD.quat_from_axes(x, -f_dir, x.cross(-f_dir))

## The grip joint made again for a spear held to be thrown: its hold moved along the shaft by how
## far the throw's hold is taken (_throw_over), and `loose`, a ball there (the shaft free to turn
## in the fist every way) where it is a weld down the forearm's line.
func _throw_grip(side: String, w: Weapon, loose: bool) -> void:
	var j = weapon_joints[side]
	if not (j is Generic6DOFJoint3D) or not j.has_meta("frame_b"):
		return
	var g := j as Generic6DOFJoint3D
	var e := _throw_over(side)
	var was = g.get_meta("grip_now") if g.has_meta("grip_now") else [0.0, false]
	if is_equal_approx(float(was[0]), e) and bool(was[1]) == loose:
		return
	if e <= 0.0 and not loose:
		g.remove_meta("grip_now")
	else:
		g.set_meta("grip_now", [e, loose])
	var fb: Transform3D = g.get_meta("frame_b")
	fb.origin += (w.throw_point() - w.grip_main) * e
	var rid: RID = g.get_rid()
	PhysicsServer3D.joint_make_generic_6dof(rid, arm[side].fore.get_rid(), g.get_meta("frame_a"), w.get_rid(), fb)
	# (A joint made through the server has none of the node's settings, its locked axes and its
	# free wrist among them: they are given it again.)
	for axis in 3:
		for p in 22:
			PhysicsServer3D.generic_6dof_joint_set_param(rid, axis as Vector3.Axis, p as PhysicsServer3D.G6DOFJointAxisParam, g.call(G6_GET_PARAM[axis], p))
		for f in 6:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, axis as Vector3.Axis, f as PhysicsServer3D.G6DOFJointAxisFlag, g.call(G6_GET_FLAG[axis], f))
		if loose:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, axis as Vector3.Axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT, false)

## A spear loose in the fist to be thrown is held on its line by the wrist: turned onto the line the
## aim gives it (where it will fly) and kept there while the forearm goes round it, its own weight
## about the fist carried. The push goes into the trunk.
const SHAFT_WN := 24.0
func _drive_shaft(side: String, w: Weapon, w_aim: Quaternion, strength: float, dt: float) -> void:
	var ax := PD.quat_of(w) * Vector3.UP
	var want := w_aim * Vector3.UP
	var c := ax.cross(want)
	var err := c.normalized() * ax.angle_to(want) if c.length_squared() > 1e-10 else Vector3.ZERO
	var rel := w.angular_velocity - (aim_w[side] as Vector3)
	rel -= ax * rel.dot(ax)
	var lever := (w.global_transform * w.center_of_mass) - hand_world(side)
	var i_wpn := PD.inertia_of(w) + w.mass * lever.length_squared()
	var tq := (err * SHAFT_WN * SHAFT_WN - rel * (2.0 * SHAFT_WN)) * i_wpn + lever.cross(Vector3(0, w.mass * gravity, 0))
	tq = PD.clamp_len(tq, 160.0 * maxf(0.3, strength) * MS * S * float(mods.strength))
	w.apply_torque_impulse(tq * dt)
	torso.apply_torque_impulse(-tq * dt)

## The arm model of any throw (launchVelocity): how fast the hand can send `mass` off, and the
## elevation that lands it on `aim_at` (the lower of the two arcs), with a little scatter.
func launch_velocity(from: Vector3, aim_at: Vector3, mass_: float, power := 0.8, javelin := false, scatter := 0.0, arm_f := 1.0, speed_k := 1.0) -> Vector3:
	var m_arm := 2.5 * pow(S, 2.5)
	var tired := 0.65 + 0.35 * minf(1.0, stamina / 100.0)
	var v_hand := (31.0 if javelin else 24.0) * sqrt(S) * float(mods.strength) * (0.5 + 0.5 * arm_f) * (1.0 - 0.5 * injury) * (0.3 + 0.7 * power) * tired
	var v := minf(38.0, v_hand * speed_k * sqrt(m_arm / (m_arm + maxf(0.05, mass_))))
	var d := aim_at - from
	var dx := maxf(0.01, Vector2(d.x, d.z).length())
	var dy := d.y
	var g := gravity
	# The angle it leaves at is the one a full throw would take to the mark, however hard this
	# one is: the wind-up says how far, not which way (worked out at each throw's own speed, a
	# short flick and a long wind-up at the same crosshair left the hand at angles a world
	# apart, and no two throws looked alike: user).
	var v_aim := v / (0.3 + 0.7 * clampf(power, 0.0, 1.0))
	var disc := pow(v_aim, 4) - g * (g * dx * dx + 2.0 * dy * v_aim * v_aim)
	# Out of reach (a mark on the far wall, the sky): it goes along the line it was aimed, a
	# little above it, never off on a 45-degree lob somewhere else.
	var theta := atan2(v_aim * v_aim - sqrt(disc), g * dx) if disc >= 0.0 else atan2(dy, dx) + 0.05
	var yaw_ := atan2(d.x, d.z)
	var pitch := theta
	if scatter > 0.0:
		var a := randf() * TAU
		var r := sqrt(randf()) * scatter
		yaw_ += cos(a) * r
		pitch += sin(a) * r
	return Vector3(sin(yaw_) * cos(pitch) * v, sin(pitch) * v, cos(yaw_) * cos(pitch) * v)

## F: the weapon in `side`'s hand flies at `target` (or along `dir`): point first if it is a
## javelin, end over end if it is a throwing axe, tumbling otherwise.
const THROW_MADE_SPEED := 1.2     # a throwing weapon leaves the hand this much faster
static var throw_burden_on := true   # (the weight of a weapon against the arm's strength counts in its throw: throw_weapon)
const THROW_MADE_SCATTER := 0.4   # and strays this much less off its line
func throw_weapon(side: String, target = null, power := 0.8, dir = null) -> Weapon:
	# A hurt arm still throws (a fractured one at a tenth of its strength), only weakly: once
	# a single cracked bone was enough to make F do nothing at all.
	if not alive or arm_func(side) < 0.05:
		return null
	var w: Weapon = weapons[side]
	if not w or (side == two_off() and two_handed) or fixed_hand[side]:
		return null
	var from := w.global_transform * w.center_of_mass
	var arm_f := arm_func(side)
	# What his arm bears of its weight (carry_share, asked while it is in his hand): the heavier the weapon against the strength of the arm, the slower it leaves it (the owner: "make sure the player's strength
	# counts in the throw, and that a very heavy weapon is harder to throw than a light spear"). A weapon a man carries whole, and any a giant throws, leaves as fast as it did.
	var burden := sqrt(carry_share(w)) if throw_burden_on else 1.0
	release(side)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var aim_at: Vector3 = target if target != null else from + (dir if dir != null else fwd) * 20.0
	# Made to be thrown (the forge's Throwable): balanced to fly, it leaves the hand faster and
	# goes truer than the same weapon not made for it.
	var made := bool(w.design.get("throwable", false))
	# (A little stray, less than it was: every throw went off a different way.)
	var scatter := (0.003 + 0.01 * (1.0 - power) + 0.002 * minf(6.0, w.mass) + 0.02 * (1.0 - arm_f)) * (THROW_MADE_SCATTER if made else 1.0)
	var point_first := w.point_first() and not w.is_shield
	var vel := launch_velocity(from, aim_at, w.mass, power, point_first, scatter, arm_f, (THROW_MADE_SPEED if made else 1.0) * burden)
	w.linear_velocity = vel
	if w.is_shield:
		# A shield goes like a discus: flat, face up, spinning, rim first into the man.
		var sd0 := vel.cross(UP)
		sd0 = Vector3(1, 0, 0) if sd0.length_squared() < 1e-6 else sd0.normalized()
		var fw0 := Vector3(vel.x, 0, vel.z).normalized() if Vector2(vel.x, vel.z).length() > 0.01 else Vector3(0, 0, 1)
		var qs := PD.quat_from_axes(sd0, fw0, sd0.cross(fw0).normalized())
		w.global_transform = Transform3D(Basis(qs) * grown, from - qs * w.center_of_mass * grown)
		w.angular_damp = 0.05
		w.angular_velocity = (qs * Vector3(0, 0, 1)) * 16.0
	elif point_first:
		var q := Quaternion(UP, vel.normalized())
		w.global_transform = Transform3D(Basis(q) * grown, from - q * w.center_of_mass * grown)
		w.angular_velocity = Vector3.ZERO
	else:
		# A spear flies straight; anything else (an axe, a sword, a chair) turns end over end in
		# the plane it flies in: blade up, spinning about the side axis, a heavy one slower.
		var sd := vel.cross(UP)
		sd = Vector3(1, 0, 0) if sd.length_squared() < 1e-6 else sd.normalized()
		var fw := Vector3(vel.x, 0, vel.z).normalized()
		var q := PD.quat_from_axes(UP.cross(sd).normalized(), UP, sd)
		if (q * Vector3(1, 0, 0)).dot(fw) < 0.0:
			q = q * Quaternion(UP, PI)
		w.global_transform = Transform3D(Basis(q) * grown, from - q * w.center_of_mass * grown)
		w.angular_damp = 0.03
		var spin := 15.5 if Weapon.spins_in_flight(w.design) else clampf(5.0 + 9.0 / sqrt(maxf(0.3, w.mass)), 6.0, 15.5)
		# A thrower times the turns to the distance (axe throwing): whole turns over the flight,
		# so the blade comes round edge first at the mark. A hurried, weak throw misjudges it.
		var hs := Vector2(vel.x, vel.z).length()
		if hs > 0.5:
			# It lands when its head reaches the front of the man, not when it gets to his middle.
			var span: float = w.mm.get_aabb().size.y * 0.5 if w.mm else 0.3
			var tof := maxf(0.02, Vector2(aim_at.x - from.x, aim_at.z - from.z).length() - span - 0.12) / hs
			var turns := roundf(spin * tof / TAU)
			if turns >= 1.0:
				spin = clampf(TAU * turns / tof, 4.0, 20.0)
			elif tof > 0.05:
				spin = clampf(TAU * 0.04 / tof, 0.0, 4.0)   # too close for a turn: thrown flat, edge on
			spin *= 1.0 + randf_range(-1.0, 1.0) * (0.03 + 0.12 * (1.0 - power) + 0.1 * (1.0 - arm_f))
		w.angular_velocity = sd * -spin
	w.thrower = self
	w.thrown_t = 3.0
	stamina = maxf(0.0, stamina - (6.0 + 8.0 * power) * (0.6 + 0.15 * minf(6.0, w.mass)))
	return w

# ---------- Function of limbs ----------

var _legs := {}   # side -> [thigh, shin], looked up once
## (Asked eight times a step of every man: his walk, whether he can stand, how far gone he is. The answer for each leg is kept while none of his parts has changed
## in what it can do (fn_ver: each part counts it up as it counts its own, VoxelPart._fn_ver) and his spine and his pelvis are as they were; not while a frost
## thaws on the leg, which goes by the clock.)
var fn_ver := 0
var _legf_l := 0.0
var _legf_l_at := -1
var _legf_l_cord := 0.0
var _legf_l_pelvis := 0.0
var _legf_r := 0.0
var _legf_r_at := -1
var _legf_r_cord := 0.0
var _legf_r_pelvis := 0.0
func leg_func(side: String) -> float:
	var left := side == "L"
	if left:
		if _legf_l_at == fn_ver and _legf_l_cord == cord_legs and _legf_l_pelvis == pelvis_f:
			return _legf_l
	elif _legf_r_at == fn_ver and _legf_r_cord == cord_legs and _legf_r_pelvis == pelvis_f:
		return _legf_r
	var l = _legs.get(side)
	if l == null:
		l = [by_name["thigh" + side], by_name["shin" + side]]
		_legs[side] = l
	var t: VoxelPart = l[0]
	var s: VoxelPart = l[1]
	var v := 0.0 if t.severed or s.severed else minf(t.function(), s.function()) * cord_legs * pelvis_f
	if not (t.frozen_until > 0.0 or s.frozen_until > 0.0):
		if left:
			_legf_l = v
			_legf_l_cord = cord_legs
			_legf_l_pelvis = pelvis_f
			_legf_l_at = fn_ver
		else:
			_legf_r = v
			_legf_r_cord = cord_legs
			_legf_r_pelvis = pelvis_f
			_legf_r_at = fn_ver
	return v

## Whether that hand can do anything at all: there, not hanging, not broken, not a hook.
func hand_works(side: String) -> bool:
	var fore: VoxelPart = arm[side].fore
	var upper: VoxelPart = arm[side].upper
	return not (fore.severed or fore.hanging or fore.missing or fore.prosthetic != "" or upper.severed or upper.hanging or arm_broken(side))

## Whether both hands can work a bow: one holds the stave and the other draws the string, so with either arm
## cut off, hanging, broken or a hook it is not drawn (user: with one hand out the player can shoot no more).
func bow_hands_ok() -> bool:
	return hand_works("R") and hand_works("L")

## The hand a pot is held in and thrown from: the one it was readied in while that hand still
## works, else the free one (the left first), else whichever works. "" with no hand left. (The
## throw came from the left hand whatever happened to it: cut off by a crocodile, it left from
## the forearm lying on the sand, user.)
## The hand a throw is made with when F is let go with no pot readied (Social.throw_side, which throws it): what the right hand holds first (the left once the right holds nothing), but a
## thing of the arena's he has picked up (MapProps: an amphora, a stool, a bust) before any weapon, whichever hand holds it (the owner: "he picks up one of the things we added to the map
## and wants to throw it, and throws the weapon instead"); the other hand when `other` asks (a tap of the left button while F is held), if it holds anything. `shield` false: a shield in
## the right hand is passed over for the left (the arm drawn back while F is held: so it was drawn, and so it is).
func throw_hand(other := false, shield := true) -> String:
	var side := "R" if weapons.R and (shield or not weapons.R.is_shield) else "L"
	var r_thing: bool = weapons.R != null and weapons.R.design.get("prop") != null
	var l_thing: bool = weapons.L != null and weapons.L.design.get("prop") != null
	if l_thing and not r_thing:
		side = "L"
	elif r_thing and not l_thing:
		side = "R"
	if other:
		var o := "L" if side == "R" else "R"
		if weapons[o]:
			side = o
	return side

func item_hand() -> String:
	if held_item != null and held_item.get("side", "") != "" and hand_works(held_item.side):
		return held_item.side
	# The free hand first: not the one on the haft beside the weapon hand (a pot readied there was
	# thrown from the weapon's grip, as if from the hand holding the sword: user), and with both
	# hands full the off hand rather than the weapon's; the pot is never put in a fist round a hilt
	# while another hand could take it.
	for sd in ["L", "R"]:
		if not weapons[sd] and hand_works(sd) and not (sd == two_off() and two_handed):
			return sd
	# Both full: one that can put what it holds out of sight for the throw (Fighter.stow), the off
	# hand first.
	for sd in [two_off(), two_side]:
		if hand_works(sd) and not fixed_hand[sd]:
			return sd
	for sd in ["L", "R"]:
		if hand_works(sd):
			return sd
	return ""

## Whether the off hand (the left; the right with the haft held from the left side) can take hold
## of a haft beside the guard hand: not cut off, hanging, broken, lost or a prosthetic (a hand cut
## off by the crocodile took up a hammer with the good one).
func off_hand_free() -> bool:
	var o := two_off()
	var fore: VoxelPart = arm[o].fore
	var upper: VoxelPart = arm[o].upper
	return not (fore.severed or fore.hanging or fore.missing or fore.prosthetic != "" or upper.severed or upper.hanging or arm_broken(o))

## A bone of that arm broken: it hangs, and its hand holds nothing (user).
func arm_broken(side: String) -> bool:
	return (arm[side].upper.fractured and not arm[side].upper.has_meta(&"ord_fracture_support")) or (arm[side].fore.fractured and not arm[side].fore.has_meta(&"ord_fracture_support"))

## Whether `part` is a bone of one of his arms.
func is_arm_part(part: VoxelPart) -> bool:
	for side in arm:
		if part == arm[side].upper or part == arm[side].fore:
			return true
	return false

## An arm bone that cracks before it breaks: a player's (ARM_CRACK_GRACE).
func sturdy_arm(part: VoxelPart) -> bool:
	return sturdy_arms and is_arm_part(part)

## A giant's limb bone, as a player's arm's (user: a hammer to a giant's legs and he was down and crawling: every giant of them had both legs broken by two blows, one to each, the one blow that
## cracked a bone breaking it through as well): a giant's bones are as much thicker as he is bigger, so a blow however hard only cracks one, and it breaks through under a second, separate blow
## (`giant_crack_grace` after the crack), the blow of a blunt weapon or a fist, a foot (a blade's cut and a blast's crater break a bone as they did).
static var sturdy_giants_on := true
func sturdy_giant_limb(part: VoxelPart) -> bool:
	return sturdy_giants_on and giant_foe() and part != torso and part != head and can_break_open(part)

## A bone of that leg broken: it bears no weight and kicks nothing; he hops on the other.
func leg_broken(side: String) -> bool:
	var t: VoxelPart = by_name.get("thigh" + side)
	var s: VoxelPart = by_name.get("shin" + side)
	return (t != null and t.fractured and not t.has_meta(&"ord_fracture_support")) or (s != null and s.fractured and not s.has_meta(&"ord_fracture_support"))

## How much of its strength the arm has, 0..1: what is left of its two parts (VoxelPart.function),
## on a curve that keeps a hurt arm of use (one fair blow cost an arm three quarters of its
## strength and it was no use: user); a ruined or broken one is still none.
func arm_func(side: String) -> float:
	var a: Dictionary = arm[side]
	if a.upper.severed or a.fore.severed:
		return 0.0
	return pow(minf(a.upper.function(), a.fore.function()), 0.6) * cord_arms

## Whether the legs can hold him up: one good leg will do (he hops), two battered ones will
## not; neither will bleeding out or a head too rung to balance. Down, he crawls.
func can_stand() -> bool:
	var l := leg_func("L")
	var r := leg_func("R")
	if bool(mods.get("cyclops", false)) and (l <= 0.0 or r <= 0.0):
		return false
	# (A giant stands on legs a man would go down on: his weight on bones as thick as a man's thigh; the owner's #137.)
	var giant: bool = S > GIANT_BLEED_S and not (self is Beast)
	# (Ordan: a wizard has no crutch and no hop in him: a leg off, he goes down.)
	if bool(sever_rules.get("legs_drop", false)) and leg_off():
		return false
	return state != "dead" and (l > (0.1 if giant else 0.15) or r > (0.1 if giant else 0.15)) and (l + r) * 0.5 > (GIANT_STAND_LEGS if giant else 0.3) and blood > (GIANT_STAND_BLOOD if giant else 14.0) and (concussion < 0.85 or enraged)

## Down for good on the sand, his legs broken or cut from under him, but awake: he fights on from
## where he lies, his weapon swung from the ground (user: a man lying with his legs ruined keeps
## swinging). Not a man knocked down who will be up again, nor one out cold or playing dead.
func fights_down() -> bool:
	if state != "down" or not alive or limp:
		return false
	var l := leg_func("L")
	var r := leg_func("R")
	var legs_gone := (l <= 0.15 and r <= 0.15) or (l + r) * 0.5 <= 0.3
	return legs_gone and head.hp >= 30.0 and concussion < 0.85 and blood > 14.0

func is_active() -> bool:
	return state != "dead"

## Fall damage: the blow of the sand coming up at `speed` m/s. Standing, the shins take it (and
## he may crumple); down, the part lowest takes it. A giant falls as hard as a man per metre.
func _land_hard(speed: float) -> void:
	var J := (speed - 4.5) * 3.2 * sqrt(S)
	if cloth_weight.is_valid():
		J *= float(cloth_weight.call(self))   # (a soaked robe: he lands heavier)
	if J < 3.0:
		return
	var targets := []
	var shared := 0   # (each leg takes its own half, whether or not the other can take the rest)
	var thrown := Knockback.thrown_hard(self)
	if state == "stand" or state == "rising":
		for n in ["shinL", "shinR"]:
			var sh: VoxelPart = by_name[n]
			if not sh.severed:
				targets.append(sh)
		shared = targets.size()
		if thrown:   # (a telekinetic throw takes no leg that is bad already, and coming down from it is the throw's: PartySmash.spent)
			var sound := targets.filter(func(q: VoxelPart) -> bool: return not Knockback.PartySmash.spent(self, q))
			if sound.size() < targets.size() and sound.is_empty():
				return
			targets = sound
	if targets.is_empty():
		var low = null
		for q in parts:
			if not q.severed and (low == null or q.global_position.y < low.global_position.y):
				low = q
		if low:
			targets.append(low)
	for q in targets:
		var at: Vector3 = q.global_position - Vector3(0, q.half_ext.y * grown * 0.9, 0)
		var way := Vector3.DOWN
		var own: Array = air.sole(q) if air != null else []
		if not own.is_empty():
			at = own[0]
			way = own[1]
		# (The blow is driven down into the sand, which holds him: the hurt without a bounce.)
		var share := J / maxi(shared, targets.size())
		var blow := {"impulse": share, "type": "blunt", "hardness": 0.8, "sharpness": 0.0, "point": at, "dir": way, "heavy": 0.2, "crush": minf(0.08, 0.002 * J), "fall": true}
		var kept: Array = Knockback.PartySmash.mark(self, q, blow) if thrown else []
		var res: Dictionary = apply_hit(q, blow)
		if thrown:
			Knockback.PartySmash.spare(self, kept)
		if Combat.current:
			Combat.current.hit.emit({"kind": "hit", "p": at, "dir": Vector3.DOWN, "J": share, "type": "blunt", "char": self, "part": q, "attacker": null, "res": res, "killed": not alive, "fall": true})
	if J > 14.0 and state == "stand":
		fall(1.2, true)

## Out cold: on the sand with the head too far gone (bled white or rung senseless) to ever get
## up again. Alive, but beaten: the bout is over for him.
func is_out() -> bool:
	if not _out_cold_now():
		_out_since = -1
		return false
	var now := Engine.get_physics_frames()
	if _out_since < 0:
		_out_since = now
	return float(now - _out_since) / float(Engine.physics_ticks_per_second) >= OUT_HOLD

## Out cold only once it lasts: down, unable to stand, the head too far gone or ringing for
## OUT_HOLD seconds on end. A single hard knock that sends him down (and clears in a moment, as a
## ringing head does on the sand) no longer ends his bout on the spot; a crushing blow, a cracked
## skull or a ruined head still does.
const OUT_HOLD := 0.6
const CONC_PER_BLOW := 0.7   # the most one blow to a sound skull adds to the concussion
const FLINCH_J := 12.0       # the least blow of a weapon an arm in a stroke flinches from (apply_hit)
## An arm in the middle of its own stroke (its fist going past STRIKE_V against his chest): a blow of
## a weapon with no weight behind it does not take it out of the stroke (user: in the middle of a
## blow the arm was put out by a feeble touch of the other's, nothing behind it). An arm at rest
## gives way to a touch as it always did.
const STRIKE_V := 1.5
func _arm_striking(p) -> bool:
	for sd in ["R", "L"]:
		if arm.has(sd) and (p == arm[sd].upper or p == arm[sd].fore):
			var fore: VoxelPart = arm[sd].fore
			return (fore.linear_velocity - torso.linear_velocity).length() > STRIKE_V
	return false
var _out_since := -1   # the physics frame he was first seen out cold (-1: he is not)
func _out_cold_now() -> bool:
	if state != "down" or not alive or can_stand():
		return false
	return head.hp < 30.0 or (concussion >= 0.85 and not enraged)

## A giant (or anything his size) with an eye put out, an arrow in it or a blade through it, is
## not put down by it: he goes berserk in a blind panic and fights on the harder to the end of
## the bout, his head ringing no more than enough to spoil his aim (bot.gd: lashing out every
## way, kicking, grabbing, punching).
func enrage() -> void:
	if enraged or not alive or S < RAGE_SIZE:
		return
	enraged = true
	# He reels with a hand to his face before he goes berserk: a moment in which he does nothing, and the blow that put it out is paid for.
	stagger = 1.0
	daze(EYE_REEL)
	pain = 1.0
	raged.emit(self)

## How long a giant reels when his eye is put out, and how much of his head a point driven into the eye takes with it (the weak point of the
## Cyclops: past the eye is the brain, which the blow's own soak, the size of him, does not count against).
const EYE_REEL := 1.2
const EYE_STAB := 45.0
func _eye_stab(remove: Array, type: String, res: Dictionary) -> void:
	if type != "point" or S < RAGE_SIZE or enraged or head.severed:
		return
	var eyes := _eye_cells()
	var n := 0
	for i in remove:
		if eyes.has(i):
			n += 1
	if n < 2:
		return
	head.hp = maxf(0.0, head.hp - EYE_STAB)
	concussion = minf(1.0, concussion + 0.35)
	res["eye_stab"] = true

# ---------- Stone (stone.gd) ----------

## All of him is stone (Stone.statue): every part held still where it is, nothing in him moves till it lets go. (A guest's copy
## of a man is drawn from the host's snapshots, and is not held: stone_freeze.)
func stone_hold() -> void:
	crawling = false
	if not stone_freeze:
		return
	for p in parts:
		if is_instance_valid(p) and not p.severed:
			p.linear_velocity = Vector3.ZERO
			p.angular_velocity = Vector3.ZERO
			p.freeze = true

## The statue is flesh again (Stone.release): he comes to himself on his knees, and gets up if his legs will let him.
func stone_free() -> void:
	if stone_freeze:
		for p in parts:
			if is_instance_valid(p) and not p.severed:
				p.freeze = false
				p.sleeping = false
	if alive and state == "stand":
		fall(1.2, true)

## Stone has begun on a part of him (drawn: the grating of it, and the dust where it began).
func note_stone(p: VoxelPart) -> void:
	stoned.emit(self, p, true)

## A group of him is flesh again.
func note_stone_off(group: String) -> void:
	var ps := Stone.parts_of(self, group)
	if not ps.is_empty():
		stoned.emit(self, ps[0], false)

## The voxels of the eyes: on the front of the head, the band across it where the eyes are (a
## man's two, the Cyclops' one great eye in the middle; monster_look paints them there).
func _eye_cells() -> Array:
	if eye_cells.is_empty():
		var front := head.dims.z * int(Data.body_res) - 1
		for i in head.fx.size():
			if head.fz[i] == front and head.fx[i] >= 2 and head.fx[i] <= 7 and head.fy[i] >= 5 and head.fy[i] <= 8:
				eye_cells.append(i)
	return eye_cells

## An eye put out (some of its voxels knocked away) enrages a big one.
func _check_eye() -> void:
	if enraged or S < RAGE_SIZE or head.severed:
		return
	var gone := 0
	for i in _eye_cells():
		if head.alive[i] == 0:
			gone += 1
	if gone >= 2:
		enrage()

## A hard blow on the face at an eye knocks it out of its socket (user): it flies out on its own,
## the socket left empty, the eye lost (as Body reads it: most of its voxels gone). The harder the
## blow, the surer: a fair knock now and then, a club full on the eye always.
const EYE_POP_J := 14.0
func _pop_eyes(lp: Vector3, J: float, res: Dictionary) -> void:
	var need := EYE_POP_J * maxf(1.0, S)
	if head.severed or J < need:
		return
	var cell := head.vf * head.part_scale * float(Data.body_res)
	# The Cyclops has the one great eye in the middle of his brow, and the two a man has are closed over with skin (MonsterLook.paint_face): the eye a blow can knock out of him is that one, and
	# none flies out of the skin where a man's two are (the owner: "two eyes fell off the Cyclops when I hit not in the eye").
	var one_eye := String(mods.get("look", "")) == "cyclops"
	for side in (["C"] if one_eye else ["R", "L"]):
		if head.has_meta("eye_out_" + side):
			continue
		var ev := Body.eye_voxels(head, side)
		if ev.is_empty():
			continue
		var c := Vector3.ZERO
		var live := []
		for i in ev:
			c += head.local_of(i)
			if head.alive[i]:
				live.append(i)
		c /= float(ev.size())
		if live.is_empty() or lp.distance_to(c) > cell * (1.8 if one_eye else 1.6):
			continue
		if randf() > clampf((J - need) / need + 0.25, 0.25, 1.0):
			continue
		head.set_meta("eye_out_" + side, true)
		res.removed.append({"part": head, "indices": live, "voxels": head.remove_voxels(live)})
		res.eye_out = side
		_eyeball(head.global_transform * c, (head.global_transform.basis * Vector3.BACK).normalized(), cell * (1.8 if one_eye else 1.0))

## The eye knocked out: a white ball with its iris, flying out of the face and rolling on the sand
## (drawing, and a light thing in the world: it knocks nothing about).
func _eyeball(at: Vector3, out: Vector3, cell: float) -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	var b := RigidBody3D.new()
	b.name = "Eyeball"
	b.set_meta("eyeball", true)   # (a second one in the same place is renamed by the engine: it is told by this)
	var r := cell * 0.42
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.93, 0.9, 0.83)
	white.roughness = 0.22
	sm.material = white
	ball.mesh = sm
	b.add_child(ball)
	var iris := MeshInstance3D.new()
	var im := SphereMesh.new()
	im.radius = r * 0.5
	im.height = r * 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.22, 0.14, 0.08)
	dark.roughness = 0.1
	im.material = dark
	iris.mesh = im
	iris.position = Vector3(0, 0, -r * 0.82)
	b.add_child(iris)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	cs.shape = sh
	b.add_child(cs)
	b.mass = 0.012 * MS
	b.collision_layer = VoxelPart.LAYER_DEBRIS
	b.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS
	for p in parts:
		b.add_collision_exception_with(p)
	get_parent().add_child(b)
	b.global_position = at + out * cell * 0.6
	b.look_at(b.global_position + out, Vector3.UP if absf(out.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD)
	b.linear_velocity = head.linear_velocity + out * 2.2 + Vector3.UP * 1.4
	b.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 6.0
	b.linear_damp = 0.4
	b.angular_damp = 1.5
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.25
	pm.friction = 0.6
	b.physics_material_override = pm
	# (Gone in half a minute, as the pieces on the sand go: bound to the eye itself, so a match
	# ended first takes it and nothing is left waiting on a fighter already gone.)
	get_tree().create_timer(30.0, false).timeout.connect(b.queue_free)

## Beaten, one way or the other.
## How far gone a man is, 0..1: the blood he has lost and the worse of his trunk and his legs
## (what a bot reads to grow wary of him, or desperate; Beast.injury is the same measure).
func wound() -> float:
	return clampf(0.6 * (1.0 - blood / 100.0) + 0.4 * (1.0 - minf(torso.function(), minf(leg_func("L"), leg_func("R")))), 0.0, 1.0)

func is_beaten() -> bool:
	return not alive or petrified or is_out()

# ---------- PD drives ----------

func pd_axis(part: VoxelPart, local_axis: Vector3, des: Vector3, wn: float, zeta: float, max_t: float, dt: float, scale := 1.0, w_des := Vector3.ZERO) -> void:
	if part.severed or wn <= 0.0 or max_t <= 0.0:
		return
	var nc := Greedy.nc
	if nc:
		nc.pd_axis(part, local_axis, des, wn, zeta, max_t, dt, scale, w_des)
		return
	var kp := wn * wn
	var kd := 2.0 * zeta * wn
	var cur := PD.quat_of(part) * local_axis
	var err := PD.dir_error(cur, des.normalized())
	var alpha := err * kp - (part.angular_velocity - w_des) * kd
	var tq: Vector3
	if scale != 1.0:
		var tw := cur * alpha.dot(cur)
		tq = PD.torque_for(part, alpha - tw, scale) + PD.torque_for(part, tw, 1.0)
	else:
		tq = PD.torque_for(part, alpha, 1.0)
	part.apply_torque_impulse(PD.clamp_len(tq, max_t) * dt)

func pd_relative(part: VoxelPart, parent: VoxelPart, rel_q: Quaternion, wn: float, zeta: float, max_t: float, dt: float, boost := 1.0, react := 1.0) -> void:
	if part.severed or wn <= 0.0:
		return
	var nc := Greedy.nc
	if nc:
		nc.pd_relative(part, parent, rel_q, wn, zeta, max_t, dt, boost, react)
		return
	var ic := PD.inertia_of(part)
	var ip := PD.inertia_of(parent)
	var desired := PD.quat_of(parent) * rel_q
	var err := PD.rot_error(desired, PD.quat_of(part))
	var rel := part.angular_velocity - parent.angular_velocity
	var tq := PD.torque_for(part, err * (wn * wn) - rel * (2.0 * zeta * wn), boost * ip / (ic + ip))
	tq = PD.clamp_len(tq, max_t)
	part.apply_torque_impulse(tq * dt)
	parent.apply_torque_impulse(-tq * dt * react)

## The legs' joint drive (character.js motorRel, which used Rapier's implicit motors). A torque
## PD stepped at 120 Hz with the leg's gains chattered every frame (the knee's acceleration
## flipped sign at the step rate, so the legs shook and the feet skated). This one steers the
## joint's relative angular velocity toward a target set by the angle error and closes only part
## of the gap each step, so it can never overshoot and never chatters, however stiff.
func motor_rel(part: VoxelPart, parent: VoxelPart, rel_q: Quaternion, wn: float, max_t: float, dt: float, react := 1.0) -> void:
	if part.severed or wn <= 0.0:
		return
	var nc := Greedy.nc
	if nc:
		nc.motor_rel(part, parent, rel_q, wn, max_t, dt, react)
		return
	var desired := PD.quat_of(parent) * rel_q
	var err := PD.rot_error(desired, PD.quat_of(part))
	var rel := part.angular_velocity - parent.angular_velocity
	var v_des := PD.clamp_len(err * wn, 16.0)
	var tq := PD.torque_for(part, (v_des - rel) / dt, 1.0) * 0.6
	tq = PD.clamp_len(tq, max_t)
	part.apply_torque_impulse(tq * dt)
	parent.apply_torque_impulse(-tq * dt * react)

func pd_twist(part: VoxelPart, ref: RigidBody3D, kp: float, kd: float, max_t: float, dt: float) -> void:
	if part.severed:
		return
	var nc := Greedy.nc
	if nc:
		nc.pd_twist(part, ref, kp, kd, max_t, dt)
		return
	var q := PD.quat_of(part)
	var axis := q * Vector3(0, -1, 0)
	var rq := PD.quat_of(ref)
	var f := q * Vector3(0, 0, 1)
	f -= axis * axis.dot(f)
	var rf := rq * Vector3(0, 0, 1)
	rf -= axis * axis.dot(rf)
	if f.length_squared() < 1e-6 or rf.length_squared() < 1e-6:
		return
	f = f.normalized(); rf = rf.normalized()
	var ang := atan2(f.cross(rf).dot(axis), f.dot(rf))
	var spin := (part.angular_velocity - ref.angular_velocity).dot(axis)
	var t := clampf(kp * ang - kd * spin, -max_t, max_t)
	part.apply_torque_impulse(axis * t * dt)

## The part rolled about its own length (its -y) until its front (+z) lies along `want`
## (projected across the axis): a hinge's bend plane set to where the next bone must go.
func _twist_to(part: VoxelPart, want: Vector3, kp: float, kd: float, max_t: float, dt: float) -> void:
	if part.severed:
		return
	var q := PD.quat_of(part)
	var axis := q * Vector3(0, -1, 0)
	var f := q * Vector3(0, 0, 1)
	f -= axis * axis.dot(f)
	var rf := want - axis * axis.dot(want)
	if f.length_squared() < 1e-6 or rf.length_squared() < 1e-6:
		return
	f = f.normalized()
	rf = rf.normalized()
	var ang := atan2(f.cross(rf).dot(axis), f.dot(rf))
	var spin := part.angular_velocity.dot(axis)
	part.apply_torque_impulse(axis * clampf(kp * ang - kd * spin, -max_t, max_t) * dt)

# ---------- Control ----------

## One physics step of a fighter driven by `inp` (the same input dictionary as the web game:
## mx, mz, main{x,y}, off{x,y}, thrust, power, sprint, jump, crouch, kick, look{yaw,pitch}...).
## A blow moves a man, it does not fling him: while a foe's weapon presses on him, and for a
## moment after (a part pressed into a big weapon is pushed back out of it hard), it can add no
## more than this to his speed (a battering ram threw men five metres up, a warhammer half a
## metre; user). Thrown by a giant or blown up by a pot, he flies as before.
const STRUCK_V := 3.5        # m/s along the ground
const STRUCK_VY := 1.0       # m/s upward
const STRUCK_FRAMES := 30    # physics frames after the weapon last touched him (a quarter second)
const STRUCK_W := 4.0        # rad/s: the turn a blow can put into him (a man lying hit flipped head over heels, user video)
const STRUCK_LIMB := 10.0    # m/s: a leg's or the head's speed over the trunk's (a giant's plank sent a thigh at 26 m/s)
const STRUCK_ARM := 16.0     # m/s: an arm's (his own swing goes on through it)
const STRUCK_DOWN := 6.0     # m/s downward: driven into the sand no faster than a fall from a man's height (a giant's chop on his head took him down at 18)
## Whether `o` is a part of a man-shaped foe far bigger than `f` (a giant's body, not a beast's:
## a beast's tosses and charges are its own).
const GIANT_OVER := 1.4
static func is_giant_over(o, f) -> bool:
	return o is VoxelPart and is_instance_valid(o.fighter) and o.fighter != f and not (o.fighter is Beast) and float(o.fighter.S) > float(f.S) * GIANT_OVER

## A beast's horns, head or bulk thrown about a man: a toss, not a launch (a rhino's charge sent
## men six metres up and twenty metres a second along). Not in its hold: a crocodile's roll, a
## python's coils, an ape's arms take him where they go.
const BEAST_V := 7.0         # m/s along the ground
const BEAST_VY := 3.0        # m/s upward (half a metre off the sand)
const BEAST_W := 6.0         # rad/s of tumble
static func is_beast_on(o, f) -> bool:
	if not (o is VoxelPart) or not (o.fighter is Beast) or o.fighter == f or f is Beast:
		return false
	var b = o.fighter
	return not (b.hug != null and b.hug.get("target") == f) and not (f.has_meta("beast_hold") and f.get_meta("beast_hold") == b)

## Counts every change to which of his parts are on him (VoxelPart.severed says so as it is written) and to what a part is said to weigh (nominal_mass): what is
## worked out of those for all his parts is kept while it stands (the limbs _no_fling holds back, the mass his legs carry).
var body_ver := 0
var _limb_at := -1
var _limb_np := -1
var _limb_p: Array = []
var _limb_arm := PackedByteArray()
func _limbs_list() -> void:
	_limb_at = body_ver
	_limb_np = parts.size()
	_limb_p.clear()
	_limb_arm.clear()
	for p in parts:
		if p.severed or p == torso:
			continue
		_limb_p.append(p)
		_limb_arm.append(1 if p == arm.L.upper or p == arm.L.fore or p == arm.R.upper or p == arm.R.fore else 0)

## A return detaches a wizard's entire body before freeing it. Physics
## contacts can still contain the old parts for the rest of that step.
static func _contact_live(body: Variant) -> bool:
	return is_instance_valid(body) and body.is_inside_tree() and not body.is_queued_for_deletion()

## What each of his weapons touches, as _no_fling asked it at the head of this step's control: asked once a step (_free_wedged asks the same of the
## blade in his hand later in the same control; the answer is the physics' own of the step before, and does not change between the two).
var _touch_w := {}
var _touch_frame := -1
func _no_fling() -> void:
	# His own weapon caught on a giant (on the forearm it raises) lifts him by the hand, or a
	# giant's weapon bearing down on his drives him by it: the same.
	_touch_w.clear()
	_touch_frame = Engine.get_physics_frames()
	for w in weapons.values():
		if w and is_instance_valid(w) and w.contact_monitor:
			var touched: Array = w.get_colliding_bodies()
			_touch_w[w] = touched
			for b in touched:
				if not _contact_live(b):
					continue
				if is_giant_over(b, self) or (b is Weapon and is_instance_valid(b.holder) and b.holder != self and "S" in b.holder and float(b.holder.S) > S * GIANT_OVER):
					struck_frame = Engine.get_physics_frames()
					break
	var tv: Vector3 = torso.linear_velocity
	var now := Engine.get_physics_frames()
	var by_weapon: bool = now - struck_frame <= STRUCK_FRAMES
	var by_beast: bool = now - beast_frame <= STRUCK_FRAMES and not has_meta("beast_hold")
	# (A beast's own lunges and rolls are its own, and a man in a hold goes where he is dragged.)
	if (by_weapon or by_beast) and thrown_t <= 0.0 and not (self is Beast) and not is_instance_valid(grabbed_by):
		var h := Vector2(tv.x, tv.z)
		var h_max := maxf(STRUCK_V * sqrt(S) if by_weapon else BEAST_V, Vector2(v_free.x, v_free.z).length())
		var want := Vector3(tv.x, clampf(tv.y, minf(-STRUCK_DOWN, v_free.y), maxf(STRUCK_VY if by_weapon else BEAST_VY, v_free.y)), tv.z)
		if h.length() > h_max:
			h = h.limit_length(h_max)
			want = Vector3(h.x, want.y, h.y)
		var fix := want - tv
		if fix.length_squared() > 1e-4:
			for p in parts:
				if not p.severed:
					p.linear_velocity += fix
		# Nor set him spinning: the turn of his trunk is held to what it was, or STRUCK_W.
		var tw: Vector3 = torso.angular_velocity
		var w_max := maxf(STRUCK_W if by_weapon else BEAST_W, w_free.length())
		if tw.length() > w_max:
			var wfix := tw.limit_length(w_max) - tw
			for p in parts:
				if not p.severed:
					p.angular_velocity += wfix
		# Nor a limb whipped round on him: a leg or the head struck by a giant's plank went at
		# 26 m/s and pulled the neck open. Its speed over the trunk's is held to what a limb can
		# go (an arm's to more: his own swing goes on through it).
		var t_v: Vector3 = torso.linear_velocity
		# (His parts still on him, the trunk aside, and which of them are an arm's: a list kept while none is cut off (body_ver), not asked of every part of
		# every struck man every step; and the two limits worked out once for the ten.)
		if _limb_at != body_ver or _limb_np != parts.size():
			_limbs_list()
		var k_s := sqrt(S)
		var lim_arm: float = STRUCK_ARM * k_s
		var lim_limb: float = STRUCK_LIMB * k_s
		for i in _limb_p.size():
			var p: VoxelPart = _limb_p[i]
			var lim := lim_arm if _limb_arm[i] != 0 else lim_limb
			var rel: Vector3 = p.linear_velocity - t_v
			if rel.length() > lim:
				p.linear_velocity = t_v + rel.limit_length(lim)
		return
	v_free = tv
	w_free = torso.angular_velocity

## The arms of a man who stands about with nothing to do (#298: the yard with eight men in it cost the host more than a step had, and
## the arms are more than half of what a man costs a step, held at their guard as they are in a yard). While nothing orders a hand about
## (no button of the hands, no press, the marks of the hands where they were) and the arms lie all but still on the man, the drive of an arm
## with no weapon in its hand (a shield's, an empty one's) and the push of both arms out of the trunk and the head are seen to every other step
## with the time of both (so the same drive and the same push, at half the rate): a guard that is held, held. The weapon arm's drive is seen
## to every step: at half the rate it comes to rest a hand's breadth off, in another place. The step the hands are ordered, struck or taken
## everything is seen to every step again, at once. Only where the Match says (`arm_lod_ok`: the yard, not a fight), a man standing.
static var arm_lod_on := true     # (tests that hold two builds to the bit: off)
var arm_lod_ok := false
var arm_skips := 0                # (the steps the arms were not seen to: what a test counts)
var _arm_quiet := 0               # steps in a row the arms have been at rest
var _arm_wait_drive := {"R": 0.0, "L": 0.0}   # the time since each arm was driven
var _arm_wait_keep := {"R": 0.0, "L": 0.0}    # and since it was kept out of the body
var _arm_turn := 0                # (which of two steps this man's arms are seen to on: not all on the same)
var _arm_marks := [0.0, 0.0, 0.0, 0.0]
const ARM_QUIET_STEPS := 24       # a fifth of a second at rest before they are seen to every other step
const ARM_QUIET_V := 1.0          # (m/s)^2: how fast a forearm may move on the trunk and be at rest still (a walk's swing is a third of it)
const ARM_QUIET_W := 9.0          # (rad/s)^2: and a weapon turn on it
const ARM_ORDERS := ["power", "thrust", "offThrust", "depthOn", "jabR", "jabL", "twist", "offTwist", "grab", "throw", "throwOther", "charging", "taunt", "shove", "emote", "grip", "swap", "limp", "kick", "kickHold", "wheel", "revive", "talk", "ability"]

## Whether an input orders nothing of the hands: none of their buttons and one-shot presses, no item, no grab, no crosshair (walking
## about, looking round, a jump or a crouch are no orders to them).
static func orders_quiet(inp: Dictionary) -> bool:
	for k in ARM_ORDERS:
		var v = inp.get(k)
		if v == null:
			continue
		if v is bool:
			if v:
				return false
		elif v is float or v is int:
			if v != 0:
				return false
		else:
			return false
	if int(inp.get("useItem", -1)) >= 0 or inp.get("grabHands") != null or inp.get("aimAt") is Vector3 or inp.get("faceAt") is Vector3:
		return false
	return true

## Whether nothing orders the arms this step: the marks of the hands are where they were, nothing in the input orders them, and the man stands
## unhurt with nothing in his hands to do (no throw, thrust, punch, grab or reach, no two hands on a haft, no held pot).
func _arms_unordered(inp: Dictionary, live: bool) -> bool:
	var mk := [0.0, 0.0, 0.0, 0.0]
	var m = inp.get("main")
	var o = inp.get("off")
	if m is Dictionary:
		mk[0] = float(m.get("x", 0.0))
		mk[1] = float(m.get("y", 0.0))
	if o is Dictionary:
		mk[2] = float(o.get("x", 0.0))
		mk[3] = float(o.get("y", 0.0))
	var same := true
	for i in 4:
		if absf(float(mk[i]) - float(_arm_marks[i])) > 0.0005:
			same = false
	_arm_marks = mk
	if not same or not live or limp or state != "stand" or two_handed or held_item != null or holding != null or grabbed_by != null:
		return false
	if stagger > 0.05 or time - jolt_t < 0.6 or push_t > 0.0 or S >= 1.3 or not orders_quiet(inp) or arms_busy():
		return false
	for sd in ["R", "L"]:
		var a: Dictionary = arm[sd]
		if a.upper.severed or a.fore.severed or a.upper.hanging or a.fore.hanging:
			return false
	return true

## Whether a hand is in the middle of what it was sent to do: a throw, a thrust, a punch, a reach for a weapon or for a man.
func arms_busy() -> bool:
	for sd in ["R", "L"]:
		if throwing[sd] or throw_pose[sd] or thrust_line[sd] != null or reach[sd] != null or jab_t[sd] > 0.0 or fist_home[sd] > 0.0:
			return true
	return false

## Whether nothing of him is still running down or building up with the time, which `control` brings on a step at a time: his breath full, no wound
## bleeding or stinging, nothing burning on him, no daze, drunkenness, net, bees, shove, kick or jump left, nothing thrown, reached for, lodged or
## hanging. A man let sleep (Match._human_idle) is not seen to and keeps what he has as it is, so he is let sleep when that is what he is to keep.
func at_ease() -> bool:
	if state != "stand" or limp or dying > 0.0 or heart_t >= 0.0 or stagger > 0.0 or daze_t > 0.0 or pain > 0.001 or tilt_t > 0.0 or rise_t < 1.0:
		return false
	if push_t > 0.0 or shove_t > 0.0 or slow_timer > 0.0 or swarmed > 0.0 or net_timer > 0.0 or bee_timer > 0.0 or wine_timer > 0.0 or help_t > 0.0 or thrown_t > 0.0:
		return false
	if kick_timer > 0.0 or jump_t > 0.0 or throw_anim != null or stuck_load > 0.0 or concussion > float(mods.drunk) + 0.001 or eye_hurt > eye_floor + 0.0001:
		return false
	if stamina < breath_cap() - 0.3 or arms_busy() or lodged_side() != "":
		return false
	for p in parts:
		if p.bleed > 0.0 or p.artery > 0.0 or p.flinch_t > 0.0 or p.hanging or not p.spots.is_empty() or (p.stump and p.stump_t < 12.0):
			return false
	return true

## Whether the forearms and the weapons are all but still on the trunk (what a walk swings them by is well under it): checked the step they
## would be let go by, which is then seen to however long they have been unordered.
func _arms_still() -> bool:
	var tv := torso.linear_velocity
	var tw := torso.angular_velocity
	for sd in ["R", "L"]:
		if ((arm[sd].fore as VoxelPart).linear_velocity - tv).length_squared() > ARM_QUIET_V:
			return false
		var w = weapons[sd]
		if w != null and (w.angular_velocity - tw).length_squared() > ARM_QUIET_W:
			return false
	return true

## Whether the forearms and the weapons have come to rest on the trunk, as a man's do who has stood a while (#298): a man put to sleep (Match._human_idle) is
## held as he was caught, and his bodies are woken still: with an arm yet going back to its place (a third of a metre a second is what it still moves at half a
## second after a swing was let go) he would be woken somewhere a man awake never is, and answer the first order of his hands a step late. So he is let sleep
## once they are at rest. (A man whose arm is off, or who holds nothing, has none to wait for.)
const SLEEP_V := 0.04        # (m/s)^2: a forearm or a weapon on the trunk at 0.2 m/s or less
const SLEEP_W := 1.0         # (rad/s)^2: and a weapon turning on it at 1 rad/s or less
func arms_settled() -> bool:
	var tv := torso.linear_velocity
	var tw := torso.angular_velocity
	for sd in ["R", "L"]:
		var fo: VoxelPart = arm[sd].fore
		if not fo.severed and (fo.linear_velocity - tv).length_squared() > SLEEP_V:
			return false
		var w = weapons[sd]
		if w != null and ((w.linear_velocity - tv).length_squared() > SLEEP_V or (w.angular_velocity - tw).length_squared() > SLEEP_W):
			return false
	return true

## The ground under him and the height his hips ride at over it (control, with the sand or a body found under the trunk, `hit`): whether he stands on it (returned), the
## push that holds his weight up at that height, the give of his knees under a landing; `ground_level`, `stance_h`, `lowered` and `land_sag` are left as the step has them.
## Its own function so that the C++ core's one call for it (VoxelCore.ground_ride, in `control`) can be held to these lines, to the bit (tests/test_native.gd).
## A jump under way, for the ride: with both soles off it his hips are brought down until one is on it, and a man who kicks in the
## air, or sits on the floor or kneels on it after a fall (AirBody), was driven into the floor by that. The ride alone.
func _ride_hop() -> float:
	return maxf(jump_t, 0.01) if air != null and air.holds() else jump_t


func _ground_ride(hit: Dictionary, t_pos: Vector3, t_rot: Quaternion, rising: bool, e2: float, walk_amt: float, crouch_h: float, one_leg: bool, support: float, bob: float, lv0: Vector3,
		standing: bool, total_mass: float, dt: float) -> bool:
	var dist = t_pos.y - hit.position.y
	var ground_y: float = hit.position.y
	var hop_t := _ride_hop()
	# Stepping down off a ledge, the trunk goes out over the drop before the leading foot is
	# down: the foot still planted up on the ledge carries him till it is (by the sand under
	# the trunk he was in the air there, both legs let go, and he dropped).
	var ledge_held := false
	if state == "stand" and not rising and hop_phase <= 0.0 and hop_t <= 0.0:
		for sd in ["L", "R"]:
			var ftp = feet[sd]
			if ftp == null or ftp.swing or _legs[sd][1].severed or _legs[sd][0].severed:
				continue
			var sp: Vector3 = _legs[sd][1].global_transform * Vector3(0, -4 * V * Sb, 0)
			if sp.y - float((ftp.anchor as Vector3).y) < 0.06 * S and float((ftp.anchor as Vector3).y) > ground_y + 0.1 * S:
				ledge_held = true
	ground_level = ground_y
	var run_low := 0.06 * minf(1.0, walk_amt * 2.5 / 3.5)
	# His weight is on his legs: the knees give a little under what he carries (armour, a
	# heavy weapon), and for a moment under every footfall and landing (land_sag), more the
	# harder he came down (user: he floated, the legs carried nothing).
	var burden_k := clampf(load_kg() / 25.0, 0.0, 1.0)
	var desired := torso_y * (0.95 - run_low - 0.035 * burden_k) * (1.0 - crouch_h * 0.22 - stoop * 0.24 - (0.12 if one_leg else 0.0)) * (0.7 + 0.3 * support) * (0.55 + 0.45 * e2 if rising else 1.0) + bob
	# The weight is on the leg that is down: the hips ride as high as that leg, a little bent,
	# reaches from the foot planted on the sand to the hip (an inverted pendulum: up as the body
	# passes over the foot, down as the stride opens). Never higher than the legs reach, so
	# a planted foot always stands on the sand.
	if state == "stand" and not one_leg and hop_phase <= 0.0:
		var pend := INF
		var reach_l := 16.0 * V * S * (float(GAIT.reach) - crouch_h * 0.12 - stoop * 0.14 - run_low * 0.5)   # (a knee never locked straight: at full stretch the lag of the leg left the planted foot short of the sand)
		for sd in ["L", "R"]:
			var ftp = feet[sd]
			if ftp == null or ftp.swing or _legs[sd][1].severed:
				continue
			var hip_w: Vector3 = t_pos + t_rot * _legs[sd][0].pa * grown
			var dxz := Vector2(hip_w.x - ftp.anchor.x, hip_w.z - ftp.anchor.z).length()
			var hh := sqrt(maxf(0.0, reach_l * reach_l - dxz * dxz))
			pend = minf(pend, float((ftp.anchor as Vector3).y) + hh + (t_pos.y - hip_w.y))
		if pend < INF:
			stance_h = maxf(pend, ground_y + torso_y * (0.82 - crouch_h * 0.2 - stoop * 0.24))
		if stance_h > 0.0:
			desired = minf(desired, stance_h - ground_y) if pend < INF else desired
	desired -= land_sag   # (after the planted leg's height: walking, that is what holds him up)
	# A big man's stoop (and his rise out of it) is a lowering of the hips he holds, not a drop: the
	# height asked of them went down faster than the legs hold the trunk (a quarter of a metre
	# off it, and he was in the air), and he fell the rest of the way at more than a fall's
	# speed with the soles in the sand and the knees on it, then sprang up at the end (user: he
	# smeared on the floor instead of bending like a man). The height is let down, and up, at a
	# pace the legs keep up with.
	if S >= 1.3 and state == "stand" and not rising and hop_phase <= 0.0 and hop_t <= 0.0 and not one_leg and (stoop > 0.02 or lowered >= 0.0):
		if lowered < 0.0:
			lowered = dist
		lowered = clampf(move_toward(lowered, desired, STOOP_RATE * sqrt(S) * dt), dist - STOOP_LAG, dist + STOOP_LAG)
		if absf(lowered - desired) < 0.01 and stoop <= 0.02:
			lowered = -1.0
		else:
			desired = lowered
	else:
		lowered = -1.0
	# The feet stand on the sand, never in it and never above it: standing, the legs do not
	# meet the ground (the spring holds him), so the hips are set by where the soles are. A
	# sole sunk in lifts him by as much (a cyclops with his shins hacked away stood knee-deep
	# in the arena, user); both soles up off it let him down by as much, until one touches
	# (a man hit hard hovered with his feet clear of the sand, user). In a hop or getting up,
	# no.
	if state == "stand" and hop_phase <= 0.0 and not rising and dist < desired + 0.25:
		var sole_lo := INF
		var sole_planted := INF
		for sd in ["L", "R"]:
			var sh: VoxelPart = _legs[sd][1]
			if sh.severed or _legs[sd][0].severed:
				continue
			# Over what is under that foot, not under the trunk: on a step, the foot up on it read as
			# down while the other swung over the sand below, and he rose off both climbing it. (A
			# planted foot's plant is on what is under it already.)
			var ftp = feet[sd]
			var sp := sh.global_transform * Vector3(0, -4 * V * Sb, 0)
			var planted: bool = ftp != null and not ftp.swing
			sole_lo = minf(sole_lo, sp.y - (float((ftp.anchor as Vector3).y) if planted else _ground_under(sp, ground_y)))
			# Sunk in: under the sand under the trunk and under its plant both (a plant left high,
			# after a hop, is not a foot in the sand; one stepped down off a ledge is not either).
			if planted:
				sole_planted = minf(sole_planted, sp.y - minf(float((ftp.anchor as Vector3).y), ground_y))
		if sole_planted < -0.03 * S:
			desired = maxf(desired, dist - sole_planted - 0.01 * S)
		elif sole_lo < INF and sole_lo > FOOT_AIR * S and hop_t <= 0.0 and lowered < 0.0:
			# Both soles off the sand (a blow, a step, a stride): the hips down until one is on
			# it, and nothing more that lifts him (the spring's push and the blow's lift). (Not
			# in a stoop: the heel comes up as the shin leans on over the foot, and that was read
			# as both feet in the air, the whole body driven down at once.)
			desired = minf(desired, dist - sole_lo + 0.005 * S)
			# Brought down within a few hundredths of a second, not as slowly as the spring
			# lets the weight down (a man knocked off his feet hung there a fifth of a second).
			var vy_want := -clampf((sole_lo - 0.005 * S) / 0.06, 0.0, 2.5 * sqrt(S))
			for p in parts:
				if not p.severed:
					p.linear_velocity.y = minf(p.linear_velocity.y, vy_want)
	elif rising and dist < desired + 0.25:
		# Getting up, the same floor under the soles, up only: on hacked legs the rise is
		# low and long (little support), and the kneeling shins were pressed under the sand
		# by the trunk coming down on them.
		var sole_lo := INF
		for sd in ["L", "R"]:
			var sh: VoxelPart = _legs[sd][1]
			if not sh.severed and not _legs[sd][0].severed:
				sole_lo = minf(sole_lo, (sh.global_transform * Vector3(0, -4 * V * Sb, 0)).y - ground_y)
		if sole_lo < -0.03 * S:
			desired = maxf(desired, dist - sole_lo - 0.01 * S)
	var grounded: bool = dist < desired + 0.25 or ledge_held
	# Touching down after a jump or a flight, the knees take the fall.
	if grounded and air_time > 0.12 and standing and not rising:
		land_sag = maxf(land_sag, clampf((0.015 + 0.012 * maxf(0.0, -lv0.y)) * S, 0.025 * S, 0.07 * S))
	if grounded and support > 0.0:
		var vy := torso.linear_velocity.y
		var f = total_mass * (gravity * minf(1.0, support * 1.1) + 140.0 * (desired - dist) * support - 22.0 * vy * support)
		f = clampf(f, 0.0, total_mass * 30.0)
		torso.apply_central_impulse(Vector3(0, f * dt, 0))
	return grounded

## _ground_ride in the C++ core's one call (VoxelCore.ground_ride): the step's scalars in the order it reads them, and what it leaves of the hips' height, the stoop and
## the knees' give taken back.
var _ride_k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
func _ground_ride_native(hit: Dictionary, t_pos: Vector3, t_rot: Quaternion, rising: bool, e2: float, walk_amt: float, crouch_h: float, one_leg: bool, support: float, bob: float, lv0: Vector3,
		standing: bool, total_mass: float, dt: float) -> bool:
	var ground_y: float = hit.position.y
	ground_level = ground_y
	var leg_l: Array = _legs.L
	var leg_r: Array = _legs.R
	_ride_k[0] = S
	_ride_k[1] = V
	_ride_k[2] = dt
	_ride_k[3] = ground_y
	_ride_k[4] = 1.0 if state == "stand" else 0.0
	_ride_k[5] = 1.0 if rising else 0.0
	_ride_k[6] = hop_phase
	_ride_k[7] = _ride_hop()
	_ride_k[8] = walk_amt
	_ride_k[9] = clampf(load_kg() / 25.0, 0.0, 1.0)
	_ride_k[10] = torso_y
	_ride_k[11] = crouch_h
	_ride_k[12] = stoop
	_ride_k[13] = 1.0 if one_leg else 0.0
	_ride_k[14] = support
	_ride_k[15] = e2
	_ride_k[16] = bob
	_ride_k[17] = float(GAIT.reach)
	_ride_k[18] = stance_h
	_ride_k[19] = land_sag
	_ride_k[20] = lowered
	_ride_k[21] = STOOP_RATE
	_ride_k[22] = STOOP_LAG
	_ride_k[23] = FOOT_AIR
	_ride_k[24] = air_time
	_ride_k[25] = 1.0 if standing else 0.0
	_ride_k[26] = lv0.y
	_ride_k[27] = total_mass
	_ride_k[28] = gravity
	_ride_k[29] = 1.0 if leg_l[0].severed else 0.0
	_ride_k[30] = 1.0 if leg_l[1].severed else 0.0
	_ride_k[31] = 1.0 if leg_r[0].severed else 0.0
	_ride_k[32] = 1.0 if leg_r[1].severed else 0.0
	var r: PackedFloat64Array = Greedy.nc.ground_ride(self, torso, leg_l[0], leg_l[1], leg_r[0], leg_r[1], space, _ray_all, _ray_sand, feet.L, feet.R, parts, t_pos, t_rot, leg_l[0].pa, leg_r[0].pa, _ride_k)
	stance_h = r[1]
	lowered = r[2]
	land_sag = r[3]
	return r[0] != 0.0

## A leg's step standing on the ground (control's loop over the legs, the leg not kicking): where its foot stands or steps to (the foot's own record, `feet`), and the thigh's
## turn and the knee's bend that put the sole there, as [thigh_q, bend]. Its own function so that the C++ core's one call for all of it (VoxelCore.leg_plant, in `control`) can be
## held to these lines, to the bit (tests/test_native.gd).
func _leg_plant(side: String, thigh: VoxelPart, shin: VoxelPart, leg_f: float, leg_now: Dictionary, hip: Vector3, t_pos: Vector3, yaw_q: Quaternion, t_inv: Quaternion, ground_y: float, h_speed: float,
		step_len: float, move_dir: Vector3, hop_k: float, sprint: bool, wants_move: bool, move_amt: float, leg_avg: float, l1: float, l2: float, dt: float) -> Array:
	var neutral := t_pos + yaw_q * Vector3(thigh.pa.x * grown * 1.15 + signf(thigh.pa.x) * stance[side].y * S, 0, stance[side].x * S)
	# (_ground_under(neutral, ground_y), its own two lines with the space this step's control already holds: asked for each leg every step.)
	var gh_n := _ground_ray(space, Vector3(neutral.x, torso.global_position.y, neutral.z))
	neutral.y = float(gh_n.position.y) if gh_n else ground_y
	var ft = feet[side]
	if ft == null:
		ft = {"anchor": neutral, "from": neutral, "swing": false, "s": 0.0, "land": neutral, "half": -1, "slip": 0.0}
		feet[side] = ft
	var half := int(floor(gait_phase / PI))
	var my_swing = (half % 2 == 0) == (side == "L")
	var moving := h_speed > 0.25
	# One foot steps at a time: the other is down first (both off together, walking or
	# running, he left the sand, user). A leg gone or useless does not hold the other.
	var os := "R" if side == "L" else "L"
	var other_up := false
	if feet[os] != null and not _legs[os][1].severed and not _legs[os][0].severed and float(leg_now[os]) >= 0.1:
		# Stepping, or set down but not yet on the sand (a step ends a little above it and
		# the foot is brought down after): either way not yet a foot to stand on.
		var o_sole: Vector3 = _legs[os][1].global_transform * Vector3(0, -4 * V * Sb, 0)
		# (Both up off their plants, the one on something lying there, a sword, the other
		# rolled onto its toe: each waited on the other, neither stepped, and he stood stuck
		# leaning over them. Then either may.)
		var my_sole: Vector3 = shin.global_transform * Vector3(0, -4 * V * Sb, 0)
		var me_up: bool = not ft.swing and my_sole.y - float((ft.anchor as Vector3).y) > float(GAIT.down) * S
		other_up = feet[os].swing or (o_sole.y - float((feet[os].anchor as Vector3).y) > float(GAIT.down) * S and not me_up)
	if hop_phase > 0.0:
		# Hopping: the good foot stays under him, leaves the sand at the top of each hop
		# and lands a little ahead; the stump does not step.
		ft.swing = false
		ft.anchor = neutral + move_dir * step_len * 0.25
		if leg_f < 0.1:
			ft.anchor = (ft.anchor as Vector3) + Vector3(0, 0.25 * S, 0)
		ft.from = ft.anchor
		ft.land = ft.anchor
	elif moving and not ft.swing and not other_up and (hip - (ft.anchor as Vector3)).length() > (l1 + l2) * float(GAIT.behind):
		# Left behind farther than the leg reaches (at a run the body is past it before its
		# turn comes): the foot comes off the sand and steps, as a runner's toes do, instead
		# of hanging stretched out behind him over it.
		ft.half = half
		ft.swing = true
		ft.from = ft.anchor
		ft.s = 0.0
	elif moving and my_swing and not ft.swing and ft.half != half and not other_up:
		ft.half = half
		ft.swing = true
		ft.from = ft.anchor
		ft.s = 0.0
	if ft.swing:
		ft.land = neutral + move_dir * step_len * 0.5
		# Set down on what is where it lands (stepping off a ledge it was set down at the
		# ledge's height and hung over the sand below it, up onto one into its face).
		ft.land.y = _ground_under(ft.land, neutral.y)
		# What is in the way between (a body lying there): the foot lifted over it, as a man
		# steps over a thing, not dragged into it at a few fingers off the sand.
		var mid_at: Vector3 = ((ft.from as Vector3) + (ft.land as Vector3)) * 0.5
		var over_h := _ground_under(mid_at, mid_at.y) - mid_at.y
		ft.lift = over_h + 0.06 * S if over_h > 0.03 * S else 0.0
		var rate: float = h_speed / step_len if moving else 4.0
		if ft.get("gather", false):
			rate = maxf(rate, 2.5)
		ft.s = minf(1.0, ft.s + dt * rate)
		# On the sand again is down: past the top of its step, a foot that touches it is
		# planted there and then (it was held "stepping" on the sand till its half stride
		# ran out, and the other foot hung behind, not let go).
		var sole_td := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
		var touched: bool = ft.s > 0.55 and not shin.severed and sole_td.y - float((ft.land as Vector3).y) < float(GAIT.touch) * S
		# Its time up but still over the sand (stepping down off a ledge, the step ended a hand
		# above the sand below, the other foot already off it): it goes on down a moment more.
		var high: bool = not touched and not shin.severed and float((ft.from as Vector3).y) - float((ft.land as Vector3).y) > 0.08 * S and sole_td.y - float((ft.land as Vector3).y) > 0.03 * S and float(ft.get("late", 0.0)) < 0.25
		var turn_over: bool = moving and not my_swing and not ft.get("gather", false)
		if (ft.s >= 1.0 or turn_over) and high:
			ft.late = float(ft.get("late", 0.0)) + dt
		elif ft.s >= 1.0 or turn_over or touched:
			ft.swing = false
			ft.gather = false
			ft.late = 0.0
			land_sag = maxf(land_sag, (0.06 + 0.03 * minf(1.0, h_speed / 3.0)) * S * clampf((leg_avg - 0.6) / 0.3, 0.0, 1.0))   # the weight comes onto the foot (hacked legs, already low on them, not at all: it sank a giant's feet in the sand)
			# Walking, it stays where it actually came down (short of the mark, it used to be
			# drawn on along the sand to it, and the planted foot skated). A step taken to
			# catch his balance still goes to its mark.
			var sole_at := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
			var floor_at := _ground_under(sole_at, (ft.land as Vector3).y)
			ft.anchor = Vector3(sole_at.x, floor_at, sole_at.z) if moving and wants_move and not shin.severed and sole_at.distance_to(ft.land) < 0.35 * S else ft.land
			# Kept off its mark (a heap under him it came down on, a body in the way), it
			# stands where it came down: held to a mark it could not reach, it read as
			# slipping at once and stepped again and again, never down.
			if not (moving and wants_move) and not shin.severed and Vector2(sole_at.x - ft.land.x, sole_at.z - ft.land.z).length() > 0.12 * S:
				ft.anchor = Vector3(sole_at.x, floor_at, sole_at.z)   # (on what is under it, the sand or a heap: never where it hung in the air)
			ft.slip = 0.0
	elif ft.slip > ((0.5 if sprint else 0.3) if moving else 0.18) * S and not other_up:
		ft.swing = true
		ft.from = ft.anchor
		ft.s = 0.0
		ft.half = half
		ft.land = neutral + Vector3(v_smooth.x, 0, v_smooth.z).normalized() * 0.25 * S
	elif not moving and (ft.anchor as Vector3).distance_to(neutral) > 0.3 * S and not other_up:
		ft.swing = true
		ft.from = ft.anchor
		ft.s = 0.0
		ft.land = neutral
	elif S >= 1.3 and not other_up and Vector2(ft.anchor.x - neutral.x, ft.anchor.z - neutral.z).length() > 0.4 * S:
		# A giant brings a foot left out wide or far behind back in under him, walking or
		# not, its turn or not (stood on, the hips sank to that leg's reach and the other
		# knee folded under them: a cyclops in a split).
		ft.swing = true
		ft.gather = true
		ft.from = ft.anchor
		ft.s = 0.0
		ft.half = half
	var ease: float = ft.s * ft.s * (3.0 - 2.0 * ft.s)
	# The foot clears the sand by a few fingers, as a walking man's does (it went up a hand
	# and a half, a march), a little more at a run.
	var target: Vector3 = (ft.from as Vector3).lerp(ft.land, ease) + Vector3(0, sin(PI * ft.s) * ((float(GAIT.arc) + float(GAIT.arc_run) * move_amt) * S + float(ft.get("lift", 0.0))), 0) if ft.swing else ft.anchor
	ft.target_y = target.y
	if hop_phase > 0.0 and hop_k > 0.6:
		target.y += (hop_k - 0.6) * 0.2 * S   # the foot tucks up at the top of the hop
	var ik := _leg_aim(t_inv * (target - hip), l1, l2)
	return ik

## _leg_plant and the leg's end after it (_leg_end) in the C++ core's one call (VoxelCore.leg_plant): the step's scalars in the order it reads them. For a man who stands on
## the ground and is not getting up, a leg that is not kicking and whose foot has its record.
var _plant_k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
func _leg_plant_native(side: String, thigh: VoxelPart, shin: VoxelPart, f: float, leg_f: float, leg_now: Dictionary, t_pos: Vector3, t_rot: Quaternion, yaw_q: Quaternion, ground_y: float, h_speed: float,
		step_len: float, move_dir: Vector3, hop_k: float, sprint: bool, wants_move: bool, move_amt: float, leg_avg: float, dt: float) -> void:
	var os := "R" if side == "L" else "L"
	var o_leg: Array = _legs[os]
	_plant_k[0] = S
	_plant_k[1] = MS
	_plant_k[2] = f
	_plant_k[3] = dt
	_plant_k[4] = ground_y
	_plant_k[5] = leg_f
	_plant_k[6] = shin.nominal_mass
	_plant_k[7] = thigh.nominal_mass
	_plant_k[8] = V
	_plant_k[9] = FOOT_HOLD
	_plant_k[10] = LEG_WN
	_plant_k[11] = LEG_REACT
	_plant_k[12] = float(GAIT.down)
	_plant_k[13] = float(GAIT.touch)
	_plant_k[14] = float(GAIT.behind)
	_plant_k[15] = float(GAIT.arc)
	_plant_k[16] = float(GAIT.arc_run)
	_plant_k[17] = gait_phase
	_plant_k[18] = h_speed
	_plant_k[19] = hop_phase
	_plant_k[20] = hop_k
	_plant_k[21] = step_len
	_plant_k[22] = move_amt
	_plant_k[23] = leg_avg
	_plant_k[24] = land_sag
	_plant_k[25] = 1.0 if side == "L" else 0.0
	_plant_k[26] = 1.0 if sprint else 0.0
	_plant_k[27] = 1.0 if wants_move else 0.0
	_plant_k[28] = 1.0 if not o_leg[1].severed and not o_leg[0].severed and float(leg_now[os]) >= 0.1 else 0.0
	_plant_k[29] = 1.0 if shin.severed else 0.0
	_plant_k[30] = 1.0 if shin.hanging else 0.0
	_plant_k[31] = jump_t
	land_sag = Greedy.nc.leg_plant(self, thigh, shin, o_leg[1], torso, space, _ray_all, _ray_sand, feet[side], feet[os], t_pos, t_rot, yaw_q, move_dir, v_smooth, thigh.pa, stance[side], _plant_k)

## The end of a leg's step (control's loop over the legs): a planted foot held to its place on the sand, or a stepping foot kept no higher than its
## step; the thigh and the shin driven to the pose the step has worked out (`thigh_q`, `bend`); the sole kept out of the sand. In one call of the C++
## core where that is there (VoxelCore.leg_tail, to the bit what follows it here; tests/test_native.gd holds the two to it), but for the ground
## asked under a foot that stands higher than its plant, a ray, which is asked here.
var _leg_k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])   # the step's scalars for VoxelCore.leg_tail, in the order it reads them
func _leg_end(side: String, thigh: VoxelPart, shin: VoxelPart, thigh_q: Quaternion, bend: float, f: float, leg_f: float, kicking: bool, standing: bool, grounded: bool, rising: bool, on_hit: bool, ground_y: float, dt: float) -> void:
	var ft = feet[side]
	var nc := Greedy.nc if Greedy.leg_ok and grown == 1.0 else null
	if nc != null:
		var whole: bool = not shin.severed and not shin.hanging
		var foot_down: bool = standing and grounded and not kicking and ft and whole and not rising
		var mode := 0.0
		var goal_n := Vector3.ZERO
		if foot_down and not ft.swing:
			mode = 1.0
			goal_n = ft.anchor
		elif foot_down and ft.swing and ft.has("target_y") and jump_t <= 0.0:
			mode = 2.0
			_leg_k[5] = float(ft.target_y)
		_leg_k[0] = S
		_leg_k[1] = MS
		_leg_k[2] = f
		_leg_k[3] = dt
		_leg_k[4] = mode
		_leg_k[6] = kick_wn if kicking and (stomp_at == null or bool(mods.get("colossus", false))) else 1.0
		_leg_k[7] = 1.0 if kicking else 0.0
		_leg_k[8] = 1.0 if whole else 0.0
		_leg_k[9] = 1.0 if standing and (grounded or (rising and on_hit) or (on_hit and leg_f < 0.6)) and not shin.severed else 0.0
		_leg_k[10] = ground_y
		_leg_k[11] = leg_f
		_leg_k[12] = shin.nominal_mass
		_leg_k[13] = thigh.nominal_mass
		_leg_k[14] = V
		_leg_k[15] = FOOT_HOLD
		_leg_k[16] = LEG_WN
		_leg_k[17] = LEG_REACT
		_leg_k[18] = float(GAIT.down)
		var shin_q := Quaternion(Vector3(1, 0, 0), bend)
		if nc.leg_tail(thigh, shin, torso, thigh_q, shin_q, goal_n, _leg_k):
			# Planted on something higher than its plant (a body lying there, a dropped shield): it stands on that.
			var sole_n := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
			var under_n := _ground_under(sole_n, goal_n.y)
			if under_n > goal_n.y + 0.01 * S:
				goal_n.y = minf(under_n, sole_n.y)
				ft.anchor = goal_n
			_leg_k[4] = 3.0
			nc.leg_tail(thigh, shin, torso, thigh_q, shin_q, goal_n, _leg_k)
		return
	var snap: bool = kicking
	# A foot down holds the sand (friction): it stays where it was put while the body goes
	# over it, instead of skating along under it.
	if standing and grounded and not kicking and ft and not ft.swing and not shin.severed and not shin.hanging and not rising:
		var sole := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
		var goal: Vector3 = ft.anchor
		# Planted on something higher than its plant (a body lying there, a dropped shield): it
		# stands on that. (Held to the sand under it, it read as never down, the other foot
		# waited on it for good, and he stood leaning on into the body till he fell over it.)
		if sole.y - goal.y > float(GAIT.down) * S:
			var under := _ground_under(sole, goal.y)
			if under > goal.y + 0.01 * S:
				goal.y = minf(under, sole.y)
				ft.anchor = goal
		var sv := shin.velocity_at(sole)
		# Held and braked no harder than the sole itself answers to: pushed at the sole the
		# shin turns about it, much lighter than the leg it stands for, and braked as the
		# whole leg it overshot every step and the legs buzzed while he stood still.
		var r_s: Vector3 = sole - shin.global_position
		var m_sole := 1.0 / (1.0 / maxf(0.05, shin.mass) + r_s.length_squared() / PD.inertia_of(shin))
		var m_leg := shin.nominal_mass + thigh.nominal_mass * 0.5
		var k_hold := minf(FOOT_HOLD * m_leg, 0.25 * m_sole / (dt * dt))
		var c_hold := minf(60.0 * m_leg, 0.8 * m_sole / dt)
		var fh := Vector3((goal.x - sole.x) * k_hold - sv.x * c_hold, 0.0, (goal.z - sole.z) * k_hold - sv.z * c_hold)
		fh = PD.clamp_len(fh, 260.0 * f * MS * S)
		# Down onto the sand harder than along it: the planted foot stays on the ground while
		# the body goes over it and the knee bends (it rose two fingers off it every stride).
		# (The gap closed in three steps at the sole's own mass: a stiffness, at the leg's, was
		# a fraction of what the knee lifted it with.)
		var gap := sole.y - goal.y
		fh.y = clampf(m_sole * (-maxf(0.0, gap) / (3.0 * dt) - sv.y) / dt, -600.0 * f * MS * S, 0.0) if gap > 0.002 * S else 0.0
		shin.apply_impulse(fh * dt, sole - shin.global_position)
	elif standing and grounded and not kicking and ft and ft.swing and ft.has("target_y") and not shin.severed and not shin.hanging and not rising and jump_t <= 0.0:
		# A stepping foot no higher than its step: the shin swung back on its own and kicked
		# the heel up a hand and a half, a step meant to clear the sand by a few fingers.
		var sole2 := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
		var over := sole2.y - float(ft.target_y) - 0.02 * S
		if over > 0.0:
			var sv2 := shin.velocity_at(sole2)
			var r2: Vector3 = sole2 - shin.global_position
			var m2 := 1.0 / (1.0 / maxf(0.05, shin.mass) + r2.length_squared() / PD.inertia_of(shin))
			var fy := clampf(-over * 0.25 * m2 / (dt * dt) - maxf(0.0, sv2.y) * 0.8 * m2 / dt, -400.0 * f * MS * S, 0.0)
			shin.apply_impulse(Vector3(0, fy * dt, 0), r2)
	var wn_k: float = kick_wn if kicking and (stomp_at == null or bool(mods.get("colossus", false))) else 1.0
	motor_rel(thigh, torso, thigh_q, LEG_WN * wn_k * sqrt(f), (1400.0 if snap else 900.0) * f * MS * S, dt, LEG_REACT)
	if not shin.severed and not shin.hanging:
		motor_rel(shin, thigh, Quaternion(Vector3(1, 0, 0), bend), LEG_WN * wn_k * sqrt(f), (700.0 if snap else 600.0) * f * MS * S, dt)
	# The sand is under the sole, standing as lying: the legs pass through the ground while
	# he stands (the spring holds him), and a weak leg's step dragged its foot along under
	# the sand (a cyclops with hacked shins stood knee-deep, user). Pushed up only, never
	# along, so it does not catch. A weak leg's foot whatever the trunk's height: held up off
	# the sand by its spring, the trunk read as not on the ground, and the foot swung along
	# under the sand half a leg deep, nothing stopping it.
	if standing and (grounded or (rising and on_hit) or (on_hit and leg_f < 0.6)) and not shin.severed:
		var sole_f := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
		var pen := ground_y - sole_f.y
		if pen > 0.005 * S:
			var r_f: Vector3 = sole_f - shin.global_position
			var m_f := 1.0 / (1.0 / maxf(0.05, shin.mass) + r_f.length_squared() / PD.inertia_of(shin))
			var vy_f := shin.velocity_at(sole_f).y
			# (A weak leg's own motor holds it no better than its hurt: the sand then is what
			# stops the sole, all of its fall and half of the depth it is in each step.)
			var jy := m_f * (minf(pen, 0.2 * S) * (0.3 + 0.3 * clampf((0.8 - leg_f) / 0.5, 0.0, 1.0)) / dt - minf(0.0, vy_f) * (0.8 + 0.2 * clampf((0.8 - leg_f) / 0.5, 0.0, 1.0)))
			shin.apply_impulse(Vector3(0, maxf(0.0, jy), 0), r_f)

func control(dt: float, inp_in: Dictionary) -> void:
	time += dt
	if petrified:
		return   # a statue: nothing in him moves (Stone)
	space = Match.dss(self)
	_no_fling()
	_unground("R")
	_unground("L")
	_unground_feet()
	for p in parts:
		if p.flinch_t > 0.0:
			p.flinch_t -= dt
	if push_t > 0.0:
		push_t -= dt
	var live := state != "dead"
	shove_t = maxf(0.0, shove_t - dt)
	slow_timer = maxf(0.0, slow_timer - dt)
	swarmed = maxf(0.0, swarmed - dt)
	if throw_anim != null:
		throw_anim.t -= dt
		if throw_anim.t <= 0.0:
			throw_anim = null
	# A weapon put away for a throw comes back to its hand once the pot has gone from it and the
	# arm has finished the throw (or the pot was put back in the kit).
	for sd in ["R", "L"]:
		if stowed[sd] != null and not (held_item != null and str(held_item.get("side", "")) == sd) and not (throw_anim != null and throw_anim.side == sd):
			unstow(sd)
	if net_timer > 0.0:
		net_timer -= dt
		if net_timer <= 0.0:
			set_net(false)
	if wine_timer > 0.0:
		wine_timer -= dt
		if wine_timer <= 0.0:
			mods.drunk = sober_drunk   # back to what he was (an Emperor's drunk decree stays)
	if help_t > 0.0:
		help_t -= dt
	# Playing dead: a standing fighter goes fully limp until the key is let go.
	if limp and live:
		if state == "stand":
			set_standing(false)
			state = "down"
			down_timer = 0.4
		elif state == "down":
			down_timer = maxf(down_timer, 0.4)
	var inp: Dictionary = inp_in if live and not limp else {}
	if inp.get("grip", false) and state == "stand":
		var g = toggle_grip()
		if g == "short":
			note.emit(self, "The grip is too short for two hands")
		elif g == "full" and weapons[two_off()]:
			note.emit(self, Loc.t("Your left hand holds the %s: swap hands (J) or throw it (F) first" if two_off() == "L" else "Your right hand holds the %s: swap hands (J) or throw it (F) first") % Loc.lower(String(weapons[two_off()].design.get("name", "weapon"))))
	if inp.get("swap", false) and state == "stand":
		# The other arm broken: what is in the good hand stays there (user), and he is told why.
		if not swap_hands() and (weapons.R or weapons.L):
			for sd in ["R", "L"]:
				if arm_broken(sd):
					note.emit(self, Loc.t("Your right arm is broken: the weapon stays in your left hand" if sd == "R" else "Your left arm is broken: the weapon stays in your right hand"))
					break
	_grip_reach(dt)
	_reach_tick(dt)
	_wrench(dt)
	var t_pos: Vector3 = torso.global_position
	var t_rot: Quaternion = PD.quat_of(torso)
	var yaw_q := Quaternion(UP, yaw)
	var leg_l := leg_func("L")
	var leg_r := leg_func("R")   # (and _legs holds each leg's thigh and shin from here on: what this function reads them from, not by_name asked by a name put together each time)
	var leg_avg := (leg_l + leg_r) * 0.5
	var blood_f: float = minf(1.0, 0.35 + blood / 100.0)
	pain = maxf(0.0, pain - dt * 0.2)
	var heavy := 1.0 - 0.5 * injury
	# Out of breath he is slower and weaker, not helpless (at a third of his strength he stood
	# and waited to be killed, user).
	# (The ringing of an injury, over wine's: that is a floor of its own, and slows and weakens nobody.)
	var ringing_now := maxf(0.0, concussion - float(mods.drunk))
	var stam_f := (0.5 + 0.5 * stamina / 100.0) * (0.6 + 0.4 * heavy) * ringing_weak(ringing_now)
	var conc_f := 1.0 - concussion * 0.6

	# Bleeding, recovery.
	var bleed := 0.0
	# The heart pushes the blood out in beats while it still beats (a cut artery spurts with it).
	var beat := 0.5 + 0.5 * sin(time * TAU * (1.2 + 0.6 * pain)) if state != "dead" and blood > 5.0 and heart_t < 0.0 else 0.0
	# A wound clots at the rate the man bleeds: a player's (PLAYER_BLEED) and a hide trained
	# to bleed slow close sooner, a berserker's slower. A bad wound closes faster than a scratch
	# does, by its own share (CLOT_K): wound on wound on one limb bled on as one great wound the
	# whole bout, and the fight was over in a few cuts (user: someone always bled to death fast).
	var clot := dt * 0.08 / maxf(0.3, float(mods.bleed))
	var clot_k := dt * CLOT_K / maxf(0.3, float(mods.bleed))
	# (Each part's step of it in the part's own lines, VoxelPart.bleed_step: ten parts a man every step, most of them dry, and what a part reads of itself it
	# reads at a fifth of what another pays to ask it.)
	for i in parts.size():
		var p: VoxelPart = parts[i]
		bleed = p.bleed_step(bleed, dt, beat, clot, clot_k)
	# Internal loss stays inside the body. Resolve it before the ledger
	# measures external spills or allocates a drop to any active bowl.
	if has_meta(&"bruise_cast"):
		var bruise_cast := get_meta(&"bruise_cast") as Node
		if is_instance_valid(bruise_cast):
			blood = maxf(0.0, blood - float(bruise_cast.closed_loss(self, dt)))
	var blood_start := blood
	# Sanctuary slows external loss only. A debt, bruise or payment
	# is not a bleeding wound and cannot be discounted here.
	if bleed>0.0 and has_meta(&"hour_grip"):
		var hour := get_meta(&"hour_grip") as Node
		if is_instance_valid(hour) and is_instance_valid(hour.cast) and hour.cast.has_method(&"sheltered_bleed"):
			bleed *= float(hour.cast.sheltered_bleed(self))
	blood = maxf(0.0, blood - blood_lost(bleed, dt))
	# A real cast wound may reserve part of its own loss for a
	# pending rewind. Blood in transit cannot fund a second spell.
	if blood_start > blood and has_meta(&"ord_red_time"):
		var rebates: Dictionary = get_meta(&"ord_red_time")
		for claim: Variant in rebates.keys():
			if is_instance_valid(claim):
				blood_start -= clampf(float(claim.trace_spill(self,blood_start-blood,dt)),0.0,blood_start-blood)
	if blood_start > blood and has_meta(&"paired_ledger"):
		var ledger := get_meta(&"paired_ledger") as Node
		if is_instance_valid(ledger):
			ledger.lost(self, blood_start - blood)
	if dying > 0.0:
		# At death's door: no blood comes back, and the door shuts when the time is up.
		blood = minf(blood, 12.0)
		dying -= dt
		if dying <= 0.0:
			dying = 0.0
			die("bleed")
			inp = {}
	# Out cold on the sand with his wounds staunched, he comes round: the blood comes back up
	# to where his legs will hold him and his head clears, faster lying still than on his
	# feet. (Felled with too little blood or too rung a head to stand, and no longer bleeding,
	# a man once lay there alive for the rest of the bout.)
	if state == "down" and bleed < 0.15 and blood > 0.0 and blood < 22.0:
		blood = minf(22.0, blood + 1.2 * dt)
	_organs_tick(dt)
	_check_joints(dt)
	keep_above_ground()
	stagger = maxf(0.0, stagger - dt * 1.6)
	daze_t = maxf(0.0, daze_t - dt)
	eye_hurt = maxf(eye_floor, eye_hurt - dt * 0.01)
	_tear_strips(dt)
	concussion = maxf(maxf(float(mods.drunk), brain_floor), concussion - dt * (0.05 if state == "stand" else 0.16))
	if enraged:
		concussion = minf(concussion, 0.45)
	if live and (blood <= 0.0 or head.hp <= 0.0 or head.severed or torso.hp <= 0.0 or _head_ruined()):
		die("decap" if head.severed else ("bleed" if blood <= 0.0 else "wounds"))
		live = false
		inp = {}

	var stamina_use := 0.0
	# ----- Stance -----
	var up_w := t_rot * UP
	var tilt := acos(clampf(up_w.y, -1.0, 1.0))
	tilt_t = tilt_t + dt if tilt > 1.15 else 0.0
	var fresh := time - stood_at < 5.0
	# (A beast's hold is one too: a crocodile rolling him, an ape hugging him. Righted against the
	# roll, his limb was wrenched off the teeth.)
	var jolted := time - jolt_t < JOLT_GRACE or stagger > 0.25 or grabbed_by != null or torso.linear_velocity.length() > 5.0 or (has_meta("rolled_by") and is_instance_valid(get_meta("rolled_by"))) or (has_meta("beast_hold") and is_instance_valid(get_meta("beast_hold")))
	var tipped := tilt_t > (0.45 if fresh else 0.2) or (tilt > 1.5 and (not fresh or tilt_t > 0.25))
	if tipped and air != null and air.holds():
		tipped = air.lost_it(t_rot)
	if state == "stand" and ((tipped and (jolted or tilt_t > 2.5)) or not can_stand()):
		fall(1.8 if can_stand() else 99.0, true)
	if state == "down":
		down_timer -= dt
		# Felled for a cause (too rung, too drained, the legs gone) he lies "until further
		# notice"; the moment the cause has passed, the notice is a couple of seconds.
		if can_stand() and down_timer > 2.0 and not limp:
			down_timer = 2.0
		if down_timer <= 0.0 and can_stand():
			state = "rising"
			rise_t = 0.0
			rise_q0 = null
			_legs_touch_ground(false)
	# On his knees of his own will (he has given himself up): from his feet down into the middle of a rise, and held there while it is asked of him.
	var kneel_ask: bool = live and bool(inp.get("kneel", false))
	if kneeling and (state != "rising" or not kneel_ask):
		kneeling = false   # (struck down, or no longer asked: a rise from where he is, as any man's)
	if kneel_ask and not kneeling and state == "stand" and can_stand():
		kneeling = true
		kneel_t = 0.0
		state = "rising"
		rise_t = 1.0
		rise_q0 = null
	if state == "rising" and kneeling:
		kneel_t += dt
		rise_t = move_toward(rise_t, lerpf(KNEEL_AT, KNEEL_BOW, 0.5 - 0.5 * cos(TAU * maxf(0.0, kneel_t - KNEEL_DOWN_S) / KNEEL_BOW_S)), dt * (1.0 - KNEEL_BOW) / KNEEL_DOWN_S)
		if rise_q0 == null:
			rise_q0 = t_rot
		if not can_stand():
			fall(99.0)
	elif state == "rising":
		rise_t = minf(1.0, rise_t + dt / (1.5 * (1.0 + injury)) * (2.0 if help_t > 0.0 else 1.0))
		if rise_q0 == null:
			rise_q0 = t_rot
		if rise_t >= 1.0 and tilt < 0.5:
			set_standing(true)
			rise_stall = 0.0
		elif rise_t >= 1.0:
			# The rise is over and he is not up: held by something he cannot lift (a dead giant's leg across his shins held a man sat on the sand in "rising" for ever, user). The dead do
			# not hold a man who is getting up (a man on his feet walks over them: set_standing), and a rise that still comes to nothing is begun again.
			rise_stall += dt
			if rise_stall > RISE_KNOT:
				_limbs_pass(true)
				# (On one good leg the last of it is more than it can do, a low wall at his shoulder is enough: he is steadied and stands.)
				if air != null and (BrokenLeg.stands_up(self) or (rise_stall > air.stuck_s and torso.global_basis.y.y > 0.7)):
					set_standing(true)
					rise_stall = 0.0
			if rise_stall > RISE_STALL and rise_stall - dt <= RISE_STALL:
				_pass_the_dead()
			elif rise_stall > RISE_STALL * 3.0:
				rise_stall = 0.0
				fall(0.4)
		if not can_stand():
			fall(99.0)
	if air != null and state in ["rising", "stand"] and BrokenLeg.unsteady(self):
		BrokenLeg.steady(self)
	elif air != null and state == "rising" and not kneeling and rise_stall > air.stuck_s:
		air.work_loose(dt)
	var rising := state == "rising"
	var e1 := PD.smooth(0.0, 0.45, rise_t) if rising else 1.0
	var e2 := PD.smooth(0.35, 1.0, rise_t) if rising else 1.0
	var standing := state == "stand" or rising
	var stand_f := 0.6 + 0.4 * e1 if rising else 1.0

	# ----- Support spring -----
	var total_mass := 0.0
	# (Each part's share of it kept while the part and its mass are what they were, added in the same order: whether a part is a leg was asked of its
	# definition for every part every step.)
	var np := parts.size()
	if _share_at == body_ver and _share_np == np:
		total_mass = _share_sum   # (the sum itself, while no part has been cut off and none weighs otherwise: body_ver)
	else:
		if _share_m.size() != np:
			_share_p.resize(np)
			_share_m.resize(np)
			_share_s.resize(np)
			_share_m.fill(NAN)
		for i in np:
			var p: VoxelPart = parts[i]
			if not p.severed:
				var nm: float = p.nominal_mass
				if nm != _share_m[i] or not is_same(_share_p[i], p):
					_share_p[i] = p
					_share_m[i] = nm
					_share_s[i] = nm / (LEG_MASS if p.def.get("leg", false) else 1.0)
				total_mass += _share_s[i]
		_share_sum = total_mass
		_share_at = body_ver
		_share_np = np
	body_mass = total_mass
	for w in weapons.values():
		if w:
			total_mass += w.mass
	# The sand, or whatever lies on it under him: a man or a beast down there holds him up too
	# (read off the sand alone, standing on a body he was "in the air", no foot planted, and
	# the legs hung).
	var hit := _ground_ray(space, t_pos)
	var crouch := 1.0 - e2 if rising else (1.0 if inp.get("crouch", false) else minf(1.0, maxf(low_hand * 0.9, stoop)))
	if stance_level != 0 or stance_k > 0.0:
		stance_k = move_toward(stance_k, _stance_target(), dt * 3.0)
		if stance_k > 0.0 and not rising:
			crouch = minf(1.0, crouch + float(_stance_params().crouch) * stance_k)   # (the knees bent as he stands set: the head lower)
	# A giant over a man a third his size bends at the hips, and his knees give half what a
	# man's do to a low blow (sunk on them as deep, the cyclops sat on its heels with a leg out
	# wide: the capsule art, user). Bent down to a grip on the sand, as far as a man.
	# A wizard has no dedicated crouch binding. Include a real low
	# stance from the wand or a kneel, before applying this wave's bend.
	ripple_braced = not rising and (crouch>=0.72 or bool(inp.get("kneel",false)) or bool(inp.get("crouch",false)))
	if not rising and has_meta(&"ord_double_beat") and not has_meta(&"ord_braced_knee"):
		var ripple: Node = get_meta(&"ord_double_beat")
		if is_instance_valid(ripple):
			crouch = maxf(crouch,float(ripple.knee(self)))
	if not rising and has_meta(&"ord_root_knee") and not has_meta(&"ord_braced_knee"):
		var roots: Node = get_meta(&"ord_root_knee")
		if is_instance_valid(roots):
			crouch = maxf(crouch,roots.knee_depth(self))
	if not rising and has_meta(&"ord_braced_knee"):
		crouch = 0.0
	var crouch_h: float = minf(crouch, maxf(low_hand * 0.45, stoop)) if S >= 1.3 and not rising and not inp.get("crouch", false) else crouch
	var one_leg: bool = minf(leg_l, leg_r) < 0.1
	var leg_flinch := 1.0
	if _legs.L[0].flinch_t > 0.0 or _legs.R[0].flinch_t > 0.0 or _legs.L[1].flinch_t > 0.0 or _legs.R[1].flinch_t > 0.0:
		leg_flinch = 0.6
	var support: float = minf(1.0, leg_avg * 1.6) * (0.75 if one_leg else 1.0) * stand_f * leg_flinch if standing else 0.0
	var lv0 := torso.linear_velocity
	# A hard landing (thrown by a giant, tossed by a bull, off a crate) breaks on the legs if
	# he comes down on them, on whatever hits first if he does not: the faster, the worse.
	# (The fastest he fell since he left the ground, cashed in when the fall is over.)
	# (Not a trunk sinking as he stoops to a grip or slams a man he holds: a giant bent over the man he
	# had taken by the head came to the end of his stoop at seven metres a second and "landed hard"
	# on his own legs, and fell.)
	if lv0.y < -3.0:
		if stoop < 0.05 and holding == null:
			prev_vy = minf(prev_vy, lv0.y if air == null else air.fall_vy(lv0.y))
	elif prev_vy < -5.5 and lv0.y > -1.0:
		if live:
			_land_hard(-prev_vy)
		prev_vy = 0.0
	elif lv0.y > -1.0:
		prev_vy = 0.0
	var walk_amt: float = minf(1.0, Vector2(lv0.x, lv0.z).length() / 2.5)
	var bob := 0.035 * S * walk_amt * (0.5 - 0.5 * cos(2.0 * gait_phase)) if standing else 0.0
	# On one leg he cannot walk: he hops, a push off the good leg and a short flight, and only
	# the push moves him on. Standing on it he sways, catching his balance.
	var hop_k := 0.0
	var wants_move := Vector2(float(inp.get("mx", 0.0)), float(inp.get("mz", 0.0))).length_squared() > 0.05
	lame = BrokenLeg.lame_side(self) if one_leg and air != null and standing and not rising else ""
	var limp_dip := BrokenLeg.dip(self) if lame != "" else 0.0
	if lame != "":
		# (Ordan: a broken leg is still there to lean on for a moment. He goes at the pace he hopped at, and as short of breath.)
		hop_phase = 0.0
		bob = BrokenLeg.ride(limp_dip) * S
		if wants_move:
			stamina_use += 4.0 * dt
	elif one_leg and standing and not rising and wants_move:
		hop_phase = fmod(hop_phase + dt * 2.3 * (0.6 + 0.4 * stamina / 100.0), 1.0)
		hop_k = maxf(0.0, sin(hop_phase * TAU))
		bob = 0.22 * S * hop_k
		stamina_use += 4.0 * dt
	else:
		hop_phase = 0.0
	var grounded := false
	var ground_y := 0.0
	if hit:
		ground_y = hit.position.y
		# (Lame, with his hips already no higher than one leg holds them, his soles are off the ground because his legs are folded, not because he
		# rides high: the rule for soles in the air pushed him down after them, stepping up out of a gap in the paving, till he sat on the floor.)
		if lame != "" and t_pos.y - ground_y < torso_y * 0.836 * (0.7 + 0.3 * support) + maxf(bob, 0.0):
			hop_phase = 1e-6
		# (In one call of the C++ core where that is there: VoxelCore.ground_ride, held to _ground_ride's lines by tests/test_native.gd.)
		if Greedy.ride_ok and grown == 1.0 and Greedy.nc != null:
			grounded = _ground_ride_native(hit, t_pos, t_rot, rising, e2, walk_amt, crouch_h, one_leg, support, bob, lv0, standing, total_mass, dt)
		else:
			grounded = _ground_ride(hit, t_pos, t_rot, rising, e2, walk_amt, crouch_h, one_leg, support, bob, lv0, standing, total_mass, dt)
		if lame != "":
			hop_phase = 0.0

	air_time = 0.0 if grounded else air_time + dt
	jump_t = maxf(0.0, jump_t - dt)
	land_sag *= exp(-dt * 10.0)
	if air != null:
		air.step(dt, grounded, inp, ground_y, not hit.is_empty())
		land_sag = maxf(land_sag, air.sink())
	# Off the sand he comes down like the weight he is: a jump or a stumble off a ledge falls
	# faster than a feather (gravity alone, with the legs held up by nothing, let him hang in
	# the air and drift down: user). Only on his own feet: a man thrown, held or lying falls as
	# he falls.
	if standing and not rising and not grounded and live and not is_instance_valid(grabbed_by) and not (has_meta("beast_hold") and is_instance_valid(get_meta("beast_hold"))):
		var g_more := 0.9 if torso.linear_velocity.y < 0.0 else 0.45
		torso.apply_central_impulse(Vector3(0, -total_mass * gravity * g_more * dt, 0))

	# ----- Locomotion -----
	var lv := torso.linear_velocity
	var move_local := Vector3.ZERO if rising else Vector3(inp.get("mx", 0.0), 0, inp.get("mz", 0.0))
	# A thrust is a lunge: the feet carry him a step in after the point while the button is down
	# (held out at arm's length and no more, the point only pricked).
	var lunge := maxf(float(inp.get("thrust", 0.0)), float(inp.get("offThrust", 0.0)))
	var lunge_burst := 0.0
	if lunge > 0.3 and standing and not rising and shove_t <= 0.0 and (weapons.R or weapons.L) and holding == null:
		# The step goes the way the point goes: along the thrust's line as it lies on the ground
		# (a stab across the body steps across, one straight up or down hardly steps at all). The
		# line stays where it lay, so the step only brings the shoulder nearer along it: a stab up
		# or down from a high or a low guard, the arm already out that way, went a hand's breadth.
		var tl_m = thrust_line.R if thrust_line.R != null else thrust_line.L
		var step := Vector3(0, 0, 1)
		if tl_m != null:
			var d: Vector3 = tl_m.dir
			var t_l := float(tl_m.t)
			if inp.get("depthOn", false):
				# Driven in depth by the mouse: the feet go in after the point only once the arm is
				# nearly out, as far as it is pushed on past that (a careful probe stays where it is).
				step = Vector3(d.x, 0.0, d.z) * clampf((float(inp.get("depth", 0.0)) - 0.6) / 0.4, 0.0, 1.0) * clampf(1.0 - 1.3 * absf(d.y), 0.0, 1.0)
			elif t_l < THRUST_DRAW:
				# (Not while the hand is drawn back: the step is the drive's, the body's weight going
				# in behind the point. Stepping in from the start, the trunk went forward as the hand
				# came back and the hand never drew back at all.)
				step = Vector3.ZERO
			elif t_l < THRUST_DRAW + LUNGE_TIME:
				# The drive itself is a lunge, the back foot thrusting the body in behind the point
				# (at a walk it was a push: the arm, out at a guard's reach already, has a hand's
				# breadth to give, and the rest of a stab's weight is the body's). Any slope: the
				# line stays where it lay, so the lunge only brings the shoulder nearer along it.
				step = Vector3(d.x, 0.0, d.z)
				lunge_burst = Vector2(d.x, d.z).length()
			else:
				# The button held after it: a step in after the point, the line carried with him (a
				# stab straight up or down hardly steps at all).
				step = Vector3(d.x, 0.0, d.z) * clampf(1.0 - 1.3 * absf(d.y), 0.0, 1.0)
		step *= 0.75 * clampf(lunge, 0.0, 1.0)
		move_local.z = maxf(move_local.z, step.z)
		if absf(step.x) > absf(move_local.x):
			move_local.x = step.x
	# Reaching for a weapon a step off: he steps to it (nothing else moving him).
	var rs = reach.R if reach.R != null and reach.R.phase == "reach" else (reach.L if reach.L != null and reach.L.phase == "reach" else null)
	if rs != null and is_instance_valid(rs.w) and standing and move_local.length_squared() < 0.05:
		var to_g: Vector3 = (rs.w as Weapon).grip_world() - t_pos
		to_g.y = 0.0
		var far := to_g.length() - 0.36 * S
		if far > 0.0:
			move_local += yaw_q.inverse() * to_g.normalized() * clampf(far / (0.3 * S), 0.3, 0.6)
	if move_local.length_squared() > 1.0:
		move_local = move_local.normalized()
	var sprint: bool = inp.get("sprint", false) and stamina > 5.0 and move_local.z > 0.3 and not has_meta(&"ord_buckled_shin") and not has_meta(&"ord_tide_knee")
	if sprint and has_meta(&"ord_heavy_brow"):
		var ord_brow_cast := get_meta(&"ord_heavy_brow") as Node
		if is_instance_valid(ord_brow_cast):
			ord_brow_cast.running_brow(self)
	var load_pace := 1.0 - clampf((load_kg() - 6.0) / 100.0, 0.0, 0.3)   # (Armory.burden's pace, by its own line: the call made a dictionary of pace and breath for the one)
	var speed := (3.8 if sprint else 2.1) * (1.0 - 0.55 * minf(1.0, daze_t / 0.3)) * (1.0 - CONC_SLOW * ringing_now) * (1.0 + LUNGE_BOOST * lunge_burst) * sqrt(S) * float(mods.speed) * load_pace * (0.3 if one_leg else 0.4 + 0.6 * leg_avg) * blood_f * heavy * (1.0 - crouch * 0.45) / (1.0 + carrying * 0.9 + 0.05 * stuck_load) * (slow_factor if slow_timer > 0.0 else 1.0) * (0.25 if net_timer > 0.0 else 1.0)
	pace_now = speed / (3.8 if sprint else 2.1)
	var dir_f = (1.0 + 0.35 * move_local.z if move_local.z < 0.0 else 1.0) * (1.0 - 0.15 * abs(move_local.x))
	var move_world = yaw_q * move_local * speed * dir_f
	if lame != "":
		move_world *= BrokenLeg.pace(move_local)
	if has_meta(&"ord_rawhide_joint"):
		var shrink: Variant = get_meta(&"ord_rawhide_joint")
		if is_instance_valid(shrink):
			var now_k := slow_factor if slow_timer>0.0 else 1.0
			move_world *= minf(1.0,float(shrink.stride_factor(self))/maxf(0.01,now_k))
	if has_meta(&"ord_drag_root"):
		move_world *= Tuning.f("combo.anchored.move_mult")
	if has_meta(&"ord_bark_joint"):
		var bark_limitation: Variant = get_meta(&"ord_bark_joint")
		if is_instance_valid(bark_limitation):
			move_world *= float(bark_limitation.stride_rate(self))
	if has_meta(&"ord_sunfed"):
		move_world *= clampf(float(get_meta(&"ord_sunfed")),0.0,1.0)
	if has_meta(&"ord_brace_joint"):
		var force_limitation: Variant = get_meta(&"ord_brace_joint")
		if is_instance_valid(force_limitation):
			move_world *= float(force_limitation.stride_rate(self))
	if has_meta(&"ord_lit_half"):
		var lamp_side: Variant = get_meta(&"ord_lit_half")
		if is_instance_valid(lamp_side):
			move_world = lamp_side.walk_curve(self,move_world)
	if has_meta(&"ord_warp_weft"):
		var weave: Variant = get_meta(&"ord_warp_weft")
		if is_instance_valid(weave):
			move_world = weave.stride(self,move_world)
	if _push_planted():
		move_world *= PUSH_STILL
	last_move = yaw_q * move_local if live else Vector3.ZERO
	var planted := 0
	var anchor_v := Vector3.ZERO
	if standing and grounded:
		for side in ["L", "R"]:
			var ft = feet[side]
			var shin: VoxelPart = _legs[side][1]
			if ft == null or ft.swing or shin.severed:
				continue
			var foot := shin.global_transform * Vector3(0, -4 * V * Sb, 0)
			ft.slip = Vector2(ft.anchor.x - foot.x, ft.anchor.z - foot.z).length()
			anchor_v.x += (ft.anchor.x - foot.x) * ANCHOR_K
			anchor_v.z += (ft.anchor.z - foot.z) * ANCHOR_K
			planted += 1
		if planted > 0:
			move_world += PD.clamp_len(anchor_v / planted, 1.5)
		# The weight sits over the feet: with both planted, the hips are drawn over the point
		# between them (standing still, every way; walking, only sideways, which also keeps the
		# walk straight). Godot's joint torques, unlike Rapier's motors, let the body creep off
		# its feet and glide as if it hovered.
		# On one foot the weight goes over it: the hips swing across to stand above it.
		if planted == 1 and move_local.length_squared() > 0.01:
			for sd in ["L", "R"]:
				var fs = feet[sd]
				if fs and not fs.swing and not _legs[sd][1].severed:
					var side_w2 := yaw_q * Vector3(1, 0, 0)
					var off1 := Vector3(fs.anchor.x - t_pos.x, 0, fs.anchor.z - t_pos.z)
					move_world += PD.clamp_len(side_w2 * off1.dot(side_w2) * 0.6 * STANCE_K, 0.25)
		# As the knee comes up the weight goes over the standing foot (sideways only, and only
		# then: drawn on over it through the kick, the body went into the kick with the foot and
		# it landed half as hard again).
		var k_stand := "L" if kick_side == "R" else "R"   # (the foot that stands: the other than the kicking leg's)
		if kick_timer > KICK_TIME - 0.12 and stomp_at == null and punt_at == null and feet[k_stand] and not feet[k_stand].swing and not by_name["shin" + k_stand].severed:
			var side_k := yaw_q * Vector3(1, 0, 0)
			var off_k := Vector3(feet[k_stand].anchor.x - t_pos.x, 0, feet[k_stand].anchor.z - t_pos.z)
			move_world += PD.clamp_len(side_k * off_k.dot(side_k) * STANCE_K, 0.2)
		if planted == 2 and feet.L and feet.R:
			var mid: Vector3 = ((feet.L.anchor as Vector3) + (feet.R.anchor as Vector3)) * 0.5
			var off := Vector3(mid.x - t_pos.x, 0, mid.z - t_pos.z)
			var side_w := yaw_q * Vector3(1, 0, 0)
			if move_local.length_squared() > 0.01:
				off = side_w * off.dot(side_w)
			if player:
				# (A player's man: the sideways part of what the hips stand off the feet's middle by is held and asked for as well, see CENTER_KI.)
				var off_x := off.dot(side_w)
				var asked_c: float = move_local.length() * speed * dir_f
				if not rising and stagger < 0.05 and shove_t <= 0.0 and not is_instance_valid(grabbed_by) and absf(off_x) < CENTER_NEAR and absf(lv.dot(side_w)) < 0.1 and not (asked_c > 0.5 and Vector2(v_smooth.x, v_smooth.z).length() < 0.4 * asked_c):
					center_i = clampf((center_i + off_x * (CENTER_KI * dt)) * exp(-CENTER_LEAK * dt), -CENTER_MAX, CENTER_MAX)
				else:
					center_i *= exp(-3.0 * dt)
				off += side_w * center_i
			move_world += PD.clamp_len(off * CENTER_K, 1.0)
	on_ground = grounded
	# The trunk goes no farther than a long stride past the foremost foot: feet caught on what lies
	# in the way, it was driven on past them, leaning, till he fell over it. Held back there, the
	# feet catch up (step over) and he goes on. (A man's: a giant leans far out over a man on the
	# sand to reach him, and held back he never did.)
	if grounded and standing and not rising and S < 1.3 and wants_move and move_world.length_squared() > 0.01:
		var mdir := Vector3(move_world.x, 0, move_world.z).normalized()
		var front := -INF
		for sd in ["L", "R"]:
			var shf: VoxelPart = _legs[sd][1]
			if not shf.severed:
				front = maxf(front, (shf.global_transform * Vector3(0, -4 * V * Sb, 0) - t_pos).dot(mdir))
		if front > -INF and front < -0.45 * S:
			var hold := clampf((-front - 0.45 * S) / (0.25 * S), 0.0, 1.0)
			move_world -= mdir * move_world.dot(mdir) * hold
	var hour_rate := float(get_meta(&"hour_grip").speed(self)) if has_meta(&"hour_grip") else 1.0
	if reel_t > 0.0:
		reel_t = maxf(0.0, reel_t - dt * hour_rate)
		if standing and not rising:
			move_world = reel_v * (reel_t / maxf(reel_s, 0.001))   # (a push's stagger: his feet go with it: reel)
	move_world *= hour_rate
	reel_tilt_t = maxf(0.0, reel_tilt_t - dt)
	reel_turn_t = maxf(0.0, reel_turn_t - dt)
	keep_feet_t = maxf(0.0, keep_feet_t - dt)
	legs_loose_t = maxf(0.0, legs_loose_t - dt)
	arm_slack_t = maxf(0.0, arm_slack_t - dt)
	if grounded and standing:
		# He moves himself by pushing off the sand: with no foot down there is next to nothing to push on.
		var accel := (2.5 + 18.5 * minf(1, planted if air == null else maxi(planted, air.footing()))) * stand_f * float(mods.accel) * (0.55 + 0.45 * heavy)
		if one_leg:
			accel *= (0.2 + 2.2 * hop_k) if hop_phase > 0.0 else (1.0 if lame == "" else BrokenLeg.push(self, limp_dip))
		var ix := Vector2(move_world.x - lv.x, move_world.z - lv.z).limit_length(6.0) * accel * total_mass * dt
		torso.apply_central_impulse(Vector3(ix.x, 0, ix.y))
		if sprint:
			stamina_use += 10.0 * dt
		if inp.get("jump", false) and stamina > 15.0 and not has_meta(&"ord_braced_knee") and not has_meta(&"ord_drag_root") and plumb_response(true)<=1.0:
			# (A man's jump: at 5 it went up a metre and more and hung there; at 3.8 it barely left the
			# sand, user.)
			torso.apply_central_impulse(Vector3(0, total_mass * JUMP_V * maxf(0.3, leg_avg), 0))
			stamina -= 15.0
			jump_t = 0.9
			if air != null:
				air.jumped()
	# Down but alive: drag yourself along on your arms, slowly, slower still the worse you are.
	crawling = false
	if live and state == "down" and grounded and move_local.length_squared() > 0.05 and net_timer <= 0.0:
		var crawl_speed := 0.75 * sqrt(S) * (0.35 + 0.65 * heavy) * (0.5 + 0.5 * (arm_func("L") + arm_func("R")) * 0.5)
		var cw: Vector3 = yaw_q * move_local * crawl_speed
		var ixc := Vector2(cw.x - lv.x, cw.z - lv.z).limit_length(3.0) * 26.0 * total_mass * dt
		torso.apply_central_impulse(Vector3(ixc.x, 0, ixc.y))
		crawl_phase += dt * 4.5
		crawling = true
		stamina_use += 3.0 * dt
	# A bot lying and fighting on turns himself on the sand with his head to his man (`lieFace`, Bot.update): his arms reach from the shoulders
	# and the shoulders are at the head's end. Lying with his feet to the man (a man who fell on his back facing him), he crawled at him
	# feet first, shoved him along with his own legs and swung at the air a metre short of him: twenty seconds, not one blow (user).
	if live and state == "down" and inp.get("lieFace", false):
		_lie_to_face(t_rot, dt)
	v_smooth = v_smooth.lerp(Vector3(lv.x, 0, lv.z), minf(1.0, dt * 10.0))
	var h_speed := Vector2(v_smooth.x, v_smooth.z).length()
	# A stride no longer than the legs cover with a foot on the sand: longer, the body was past the
	# planted foot before the other came down, and both were off the sand (a runner's flight).
	# Faster then is quicker steps.
	var step_len: float = (minf(float(GAIT.run_stride), 0.3 + 0.17 * h_speed) if sprint else minf(float(GAIT.walk_stride), 0.28 + 0.12 * h_speed)) * S
	if lame != "" and wants_move and grounded:
		# (He never stops in the middle of a step on the broken leg: with next to no push off it he stood on it for good.)
		gait_phase += dt * maxf(h_speed, BrokenLeg.STEP_MPS) * PI / step_len * BrokenLeg.haste(self)
	elif h_speed > 0.25:
		gait_phase += dt * h_speed * PI / step_len * (1.0 if lame == "" else BrokenLeg.haste(self))

	# ----- Upright balance -----
	if standing:
		var balance: float = minf(1.0, (0.25 + 0.75 * minf(1.0, leg_avg * 1.3)) * (1.0 - stagger * 0.6) * sqrt(conc_f)) * stand_f
		var low_lean := low_hand * 0.42 / sqrt(maxf(1.0, S)) + thrust_lean * 0.35
		low_hand = 0.0
		thrust_lean = 0.0
		var kneel_lean := 0.75 * (1.0 - e2) if rising else 0.0
		# A punch has the trunk behind it: turned, the punching shoulder forward, and leant in. The
		# later of two punches has the trunk, the turn of the one before giving way to it as it
		# comes (added up, a left on the heels of a right held the trunk square between them, and
		# stiff); two thrown together turn it neither way, and it leans in behind both.
		var jk_r: float = 1.0 - float(jab_t.R) / float(jab_len.R) if float(jab_t.R) > 0.0 else -1.0
		var jk_l: float = 1.0 - float(jab_t.L) / float(jab_len.L) if float(jab_t.L) > 0.0 else -1.0
		var turn_r := jab_turn_at(jk_r)
		var turn_l := jab_turn_at(jk_l)
		var jab_lean := maxf(turn_r, turn_l) * JAB_LEAN
		if jk_r >= 0.0 and jk_l >= 0.0:
			if jk_r < jk_l:
				turn_l *= 1.0 - turn_r
			elif jk_l < jk_r:
				turn_r *= 1.0 - turn_l
		var jab_twist := (turn_r - turn_l) * JAB_TURN
		var lean_a := (0.2 if sprint else 0.1) * move_local.z + crouch * 0.25 / sqrt(maxf(1.0, S)) + (0.12 if one_leg else 0.0) + low_lean + stoop * 0.6 / sqrt(maxf(1.0, S)) + grab_deep * GRAB_DEEP_LEAN + (crouch - crouch_h) * 0.6 + jab_lean + _push_lean()
		if stance_k > 0.0:
			lean_a += float(_stance_params().lean) * stance_k
		if S < 1.3:
			lean_a = minf(lean_a, LEAN_MAX)   # (a giant leans far out over a man on the sand to reach him)
		var lean := Quaternion(Vector3(1, 0, 0), lean_a + kneel_lean)
		if h_speed < 0.4 and live:
			var sway := 7.0 if one_leg else 1.0
			lean = Quaternion(Vector3(0, 0, 1), 0.01 * sway * sin(time * 0.6 * sqrt(sway) + slot * 2)) * Quaternion(Vector3(1, 0, 0), 0.012 * sway * sin(time * 0.9 * sqrt(sway) + slot)) * lean
		if lame != "":
			lean = BrokenLeg.lean(self, limp_dip, h_speed) * lean
		var twist := jab_twist
		if reel_turn_t > 0.0 and reel_turn != 0.0:
			twist += reel_turn * _env(reel_turn_t, reel_turn_s, reel_turn_rise / maxf(reel_turn_s, 0.001))   # (an off-centre push turns him at once and he comes back: reel)
		if stance_k > 0.0:
			twist += _stance_twist()
		# (How fast that turn is meant to go, for the drive below: held to the turn alone, the
		# trunk came round a tenth of a second behind the fist.)
		var twist_rate := (jab_twist - jab_twist_was) / dt
		jab_twist_was = jab_twist
		# Both hands on a haft, the shoulders turn with the stroke: out to the side the arm across
		# the chest was at the end of its reach and the blade stopped short of the mouse.
		if two_handed and live:
			var hx := clampf(float(hand_input[two_side].get("x", 0.0)), -2.0, 2.0)
			var low_t := clampf(-float(hand_input[two_side].get("y", 0.0)) - 0.4, 0.0, 1.0)   # (bent over a low guard, less)
			twist_two = lerpf(twist_two, -hx * TWO_HAND_TWIST * (1.0 - 0.6 * low_t), minf(1.0, dt * 6.0))
			twist += twist_two
		else:
			twist_two = 0.0
		var desired_q := yaw_q * Quaternion(UP, twist) * lean
		if reel_tilt_t > 0.0 and not rising and reel_tilt.length() > 0.001:
			desired_q = Quaternion(reel_tilt.normalized(), reel_tilt.length() * _tilt_env()) * desired_q   # (a push leans him back and he comes upright: reel)
		if air != null and not rising:
			desired_q = air.trunk(desired_q)
		if rising and rise_q0 != null:
			desired_q = (rise_q0 as Quaternion).normalized().slerp(desired_q.normalized(), e1)
		var err := PD.rot_error(desired_q, t_rot)
		if player:
			var fwd_ax := yaw_q * Vector3(0, 0, 1)
			var e_roll := err.dot(fwd_ax)
			var asked: float = move_local.length() * speed * dir_f   # (what he asks of his feet, m/s; and he is held back if he goes at under two fifths of it)
			if not rising and grounded and stagger < 0.05 and shove_t <= 0.0 and not is_instance_valid(grabbed_by) and absf(e_roll) < UPRIGHT_NEAR and not (asked > 0.5 and h_speed < 0.4 * asked):
				var calm := clampf(1.0 - torso.angular_velocity.length() / UPRIGHT_CALM, 0.0, 1.0)
				upright_roll = clampf((upright_roll + e_roll * (UPRIGHT_KI * calm * dt)) * exp(-UPRIGHT_LEAK * dt), -UPRIGHT_MAX, UPRIGHT_MAX)
			else:
				upright_roll *= exp(-3.0 * dt)
			err += fwd_ax * upright_roll
		var I := 4.0 * MS * S * S
		# Both hands on a heavy haft, the trunk holds itself up against it harder: swung with the
		# arms alone it bent him over sideways and back like a bow.
		var hold := TWO_HAND_TRUNK if two_handed and not rising else 1.0
		# Bent or dragged far over with nothing from outside to blame (the weight of his weapon, a
		# foot caught on a body), he rights himself the harder the farther over he is (see jolt_t).
		if not rising and not jolted and tilt > LEAN_MAX * 0.8:
			hold *= 1.0 + 3.0 * clampf((tilt - LEAN_MAX * 0.8) / 0.5, 0.0, 1.0)
		var wn := (8.0 if rising else 12.0) * sqrt(balance) * sqrt(hold)
		var tq := (err * (wn * wn) - (torso.angular_velocity - UP * twist_rate) * (2.0 * wn)) * I
		torso.apply_torque_impulse(PD.clamp_len(tq, 1400.0 * balance * MS * S * hold) * dt)

	# ----- Head -----
	if not head.severed:
		var neck := (0.45 + 0.55 * conc_f if live else 0.18) * (0.22 if head.hanging else 1.0)
		var ly := 0.0
		var lp := 0.0
		if live and inp.has("look"):
			ly = float(inp.look.yaw) - yaw
			lp = float(inp.look.pitch) * 0.7
		elif live and gaze != null:
			var d: Vector3 = gaze - t_pos - Vector3(0, 0.6 * S, 0)
			ly = atan2(d.x, d.z) - yaw
			lp = atan2(d.y, Vector2(d.x, d.z).length())
		elif live:
			ly = 0.3 * sin(time * 0.37 + slot)
		ly = atan2(sin(ly), cos(ly))
		ly = clampf(ly, -1.1, 1.1)
		# (A giant looks down at the man he fights, chin to chest: held to a man's tilt, his eye
		# was on the air over the man's head.)
		lp += PUSH_HEAD * _push_lean()   # (a push kick: the trunk is leaning back, and the head stays on the man he kicks, not on the sky)
		lp = clampf(lp, -0.4 - (0.3 if S >= 1.3 else 0.0), 0.45)
		var look_q := Quaternion(UP, ly) * Quaternion(Vector3(1, 0, 0), -lp)
		if air != null:
			look_q = air.head(look_q, t_rot)
		pd_relative(head, torso, look_q, 20.0 * neck, 0.95, 90.0 * neck * MS * S, dt)

	# ----- Legs -----
	if stance_level != 0 or stance_live:
		_stance_feet(t_pos, yaw_q, standing, grounded, rising)
	# (A colossus's stamp and punt: the knee comes up slowly, the wind-up seen before it falls.)
	var kick_rate := COLOSSUS_WIND if (stomp_at != null or punt_at != null) and kick_timer > STOMP_CHAMBER and bool(mods.get("colossus", false)) else 1.0
	var kick_was := kick_timer > 0.0
	kick_timer = maxf(0.0, kick_timer - dt * kick_rate)
	if kick_was and kick_timer <= 0.0 and kick_push > 0.0:   # (the push kick's foot is set down; the plain kick and the stamp end as they did)
		_kick_end()
	# (A push kick: the key still down as the knee comes up, the kick waits there while it is held; held to PUSH_ARM s of the press it goes out by itself, one hard kick, at one strength
	# (a long press, not a charge). Let go before that, or as he falls, runs out of breath or the leg is hurt, it is the plain kick, from where the knee is. A tap of the key never comes
	# to it: the knee is not up yet; nor does one begun later in the kick (a breath got back as it goes out). The man himself is not driven by it: only the foot is.)
	if kick_wind != 2 and kick_timer > 0.0 and stomp_at == null and punt_at == null:
		kick_key = bool(inp.get("kickHold", false))
		var holding: bool = kick_key and standing and stamina >= PUSH_COST and not leg_broken("R") and not leg_broken("L")
		if kick_wind == 0 and holding and kick_timer <= KICK_TIME - PUSH_AT and kick_timer > KICK_TIME - PUSH_AT - 0.05:
			kick_wind = 1
		if kick_wind == 1:
			if holding:
				kick_timer = KICK_TIME - PUSH_AT
				kick_hold += dt
			if not holding or kick_hold >= PUSH_HOLD:
				kick_wind = 2
				if holding:
					kick_push = 1.0
					kick_e0 = KICK_TIME - kick_timer
					stamina -= PUSH_COST
	elif kick_timer <= 0.0 and (kick_wind != 0 or kick_hold > 0.0 or kick_push > 0.0):
		kick_wind = 0
		kick_hold = 0.0
		kick_push = 0.0
		kick_landed = false
	# (Not on a broken leg, nor standing on one: it is no use at all, user.) A colossus's `stamp` kicks
	# only with a man under the foot there and then, a `punt` low through the man's middle.
	var stamp_in: bool = inp.get("stamp", false) and bool(mods.get("colossus", false))
	if (inp.get("kick", false) or stamp_in) and kick_timer <= 0.0 and stamina > 12.0 and standing and not leg_broken("R") and not leg_broken("L"):
		var pn = inp.get("punt")
		var colossal_punt: bool = pn is Vector3 and bool(mods.get("colossus", false))
		var spot = null if colossal_punt else _stomp_spot(yaw_q)
		if spot != null or not stamp_in:
			kick_timer = KICK_TIME
			kick_side = "R" if spot != null or colossal_punt else _kick_leg()   # (a stamp and a colossus's punt as they were)
			kick_wind = 0
			kick_hold = 0.0
			kick_push = 0.0
			kick_landed = false
			stamina -= 12.0
			stomp_at = spot
			punt_at = pn if colossal_punt else null
	var move_amt: float = minf(1.0, h_speed / 2.5)
	var t_inv := t_rot.inverse()
	var move_dir := v_smooth.normalized() if v_smooth.length_squared() >= 0.04 else Vector3.ZERO
	# (A human's man with no key down, standing, no foe near, below IDLE_GAIT: still, to the gait. See IDLE_AFTER.)
	var plant_speed := h_speed
	if idle_ok and standing and grounded and not rising and not wants_move and move_local.length_squared() < 0.01 and kick_timer <= 0.0 and hop_phase <= 0.0 and not is_instance_valid(grabbed_by) and not (has_meta("beast_hold") and is_instance_valid(get_meta("beast_hold"))):
		idle_t += dt
		if idle_t > IDLE_AFTER and h_speed < IDLE_GAIT:
			plant_speed = 0.0
			move_dir = Vector3.ZERO
	else:
		idle_t = 0.0
	# (What each leg can do, asked once for the two of them: nothing in the loop harms a leg.)
	var leg_now := {"L": leg_func("L"), "R": leg_func("R")}
	for side in ["L", "R"]:
		var thigh: VoxelPart = _legs[side][0]
		var shin: VoxelPart = _legs[side][1]
		if thigh.severed:
			continue
		var leg_f: float = leg_now[side]
		var f := maxf(0.15, leg_f) * (0.12 + 0.88 * e1 if rising else 1.0) if standing else 0.03
		if legs_loose_t > 0.0:
			f *= legs_loose_k   # (thrown: Knockback)
		# A bone of the leg broken through: it is not driven (the muscle cannot move what the bone
		# no longer holds), only held loosely; he hops on the other.
		if leg_broken(side):
			f = 0.03
		var kicking = side == kick_side and kick_timer > 0.0
		var l1 := 8 * V * S
		var l2 := 8 * V * S
		var hip := t_pos + t_rot * (thigh.pa * grown)
		var thigh_q := Quaternion.IDENTITY
		var bend := 0.2
		var mine: Array = air.leg(side, hip, t_rot, l1, l2) if air != null and not kicking and not rising and live else []
		if not mine.is_empty():
			thigh_q = mine[0]
			bend = mine[1]
			f = maxf(f, float(mine[2]) * maxf(0.15, leg_f)) if not leg_broken(side) else f
			if feet[side]:
				feet[side].swing = true
		elif kicking:
			var chamber := kick_timer > (STOMP_CHAMBER if stomp_at != null or punt_at != null else 0.3)
			# A stamp follows the man under it while the knee is up: rolled or dragged aside, the
			# foot comes down where he is now, not where he lay when the kick began.
			if stomp_at != null and chamber:
				var again = _stomp_spot(yaw_q)
				if again != null:
					stomp_at = again
			if stomp_at != null:
				# Over a man lying at his feet the kick is a stamp (user: a man on the sand could
				# not be kicked; out at hip height the foot went over him): the knee comes up high,
				# the foot over him, then it is driven down onto him and through.
				var spot: Vector3 = stomp_at
				var colossus_leg: bool = bool(mods.get("colossus", false))
				var mark: Vector3 = spot - Vector3(0, STOMP_DRIVE * S * (1.8 if colossus_leg else 1.0), 0)   # (a colossus's foot is sent a long way through him)
				if chamber:
					mark = hip.lerp(spot, 0.6)
					# (Over a man standing, a colossus's foot is drawn up half as high: the whole length of his
					# leg out level was more than the leg could hold.)
					mark.y = spot.y + STOMP_LIFT * S * (0.5 if bool(mods.get("colossus", false)) and spot.y > ground_y + 0.7 else 1.0)
				var ik := _leg_aim(t_inv * (mark - hip), l1, l2)
				thigh_q = ik[0]
				bend = ik[1]
				kick_wn = 1.8 if colossus_leg and not chamber else 1.0
			elif punt_at != null:
				# A colossus's kick at a man standing before him (a punt): the leg swung back, the foot
				# behind him a little off the sand while the knee is held there (and laid on the man
				# as long as it is asked: the bot's `punt`), then swept through him at the height of
				# his middle and on past.
				if chamber and inp.get("punt") is Vector3:
					punt_at = inp.get("punt")
				var behind: Vector3 = hip + yaw_q * Vector3(0, 0, -PUNT_BACK * S) + Vector3(0, -PUNT_DROP * S, 0)
				var through: Vector3 = (punt_at as Vector3) + yaw_q * Vector3(0, 0, PUNT_THROUGH * S)
				var mark_p: Vector3 = behind if chamber else behind.lerp(through, PD.smooth(0.0, 1.0, 1.0 - kick_timer / STOMP_CHAMBER))
				var ik_p := _leg_aim(t_inv * (mark_p - hip), l1, l2)
				thigh_q = ik_p[0]
				bend = ik_p[1]
				kick_wn = 1.0 if chamber else 1.5
			else:
				# A front kick's beats (kick_pose): the knee drawn up, the foot driven out, drawn
				# back in, set down. (It went out and stayed out at hip height a quarter of a
				# second, then dropped straight.)
				var e_k := KICK_TIME - kick_timer
				if kick_wind == 2 and kick_push > 0.0 and e_k < PUSH_OUT:
					# A push kick let go: the knee is whipped out from where it was held (at once, the joint's own speed is what limits it: 16 rad/s), and the thigh comes down to just over level
					# under it as it goes, so the foot, wherever the man stands, goes out at his waist: from the knee up at his belly it crosses his belt, and does not go up at his chest.
					thigh_q = Quaternion(Vector3(-1, 0, 0), lerpf(lerpf(1.15, PUSH_KNEE, kick_raise(kick_hold / PUSH_HOLD)), PUSH_THIGH_OUT, PD.smooth(kick_e0, kick_e0 + PUSH_DROP, e_k)))
					bend = lerpf(lerpf(1.8, PUSH_FOLD, PD.smooth(0.0, 1.0, kick_hold / PUSH_HOLD)), PUSH_STRAIGHT, PD.smooth(kick_e0, kick_e0 + PUSH_THRUST, e_k))
					kick_wn = 1.25 * (1.0 + PUSH_DRIVE * kick_push)
				else:
					var kp := kick_wind_pose(kick_hold / PUSH_HOLD) if kick_wind == 1 else kick_pose(e_k)
					thigh_q = Quaternion(Vector3(-1, 0, 0), kp[0])
					bend = kp[1]
					kick_wn = float(kp[2]) * (1.0 + PUSH_DRIVE * kick_push) if kick_wind == 2 else float(kp[2])
			if feet[side]:
				feet[side].swing = true
		elif standing and grounded:
			var stride := step_len * float(shin.get_meta(&"ar_bigfoot_stride", thigh.get_meta(&"ar_bigfoot_stride", 1.0)))
			# (The whole of it, and the leg's end after it, in one call of the C++ core where that is there: VoxelCore.leg_plant, held to these lines by tests/test_native.gd.
			# Not a man getting up, nor a foot with no record yet: those are the script's.)
			if Greedy.plant_ok and grown == 1.0 and not rising and feet[side] != null and Greedy.nc != null:
				_leg_plant_native(side, thigh, shin, f, leg_f, leg_now, t_pos, t_rot, yaw_q, ground_y, plant_speed, stride, move_dir, hop_k, sprint, wants_move, move_amt, leg_avg, dt)
				continue
			var pose := _leg_plant(side, thigh, shin, leg_f, leg_now, hip, t_pos, yaw_q, t_inv, ground_y, plant_speed, stride, move_dir, hop_k, sprint, wants_move, move_amt, leg_avg, l1, l2, dt)
			thigh_q = pose[0]
			bend = pose[1]
		else:
			bend = 0.9 if state == "down" and live else 0.2
			if feet[side]:
				feet[side].swing = true
		if rising:
			var k := PD.smooth(0.3, 0.9, rise_t)
			thigh_q = Quaternion(Vector3(1, 0, 0), -0.75).slerp(thigh_q, k)
			bend = 1.6 * (1.0 - k) + bend * k
		if standing and shin.has_meta(&"ord_straight"):
			bend = 0.0
		_leg_end(side, thigh, shin, thigh_q, bend, f, leg_f, kicking, standing, grounded, rising, not hit.is_empty(), ground_y, dt)

	# ----- Arms and weapons -----
	var power: bool = inp.get("power", false) and stamina > 3.0
	if power:
		stamina_use += 1.5 * dt
	two_front = null
	two_gap = null
	# (The guard hand first: it sets where the other is to hold the haft this step.)
	_arm_phase_begin()
	# Arms at rest: what is seen to every other step is the drive of an arm with no weapon in its hand (a shield's, an empty one's) and the push
	# of each out of the trunk and the head (the weapon arm's drive finds another place to rest in at half the rate, a hand's breadth off: it
	# is seen to every step). Each with the time since it was last seen to.
	var rest := false
	if arm_lod_on and arm_lod_ok:
		_arm_quiet = _arm_quiet + 1 if _arms_unordered(inp, live) else 0
		_arm_turn += 1
		rest = _arm_quiet > ARM_QUIET_STEPS and (_arm_turn + (get_instance_id() & 1)) & 1 == 1 and _arms_still()
		if rest:
			arm_skips += 1
	else:
		_arm_quiet = 0
	if air != null and air.holds():
		rest = false
	for side in [two_side, two_off()]:
		var weapon_arm: bool = weapons[side] != null and not weapons[side].is_shield
		_arm_wait_drive[side] += dt
		_arm_wait_keep[side] += dt
		if not rest or weapon_arm:
			var dd: float = _arm_wait_drive[side]
			_arm_wait_drive[side] = 0.0
			_arm_kept = false
			if air == null or not live or not air.drive_arm(side, dd):
				_drive_arm(side, inp, live and not limp, power, stam_f, blood_f, t_pos, t_rot, yaw_q, dd, -1.0 if rest else float(_arm_wait_keep[side]))
		# The breath goes with the work of the swing while the button is down: how far the hand
		# is sent across the pane and how sharply it is turned, more with a heavy weapon in it.
		# Held still it costs little; whirled hard it winds him fast.
		if power and live and not limp:
			var hp_now: Dictionary = hand_input[side]
			var hpv := Vector2(float(hp_now.get("x", 0.0)) - float(hp_prev[side].x), float(hp_now.get("y", 0.0)) - float(hp_prev[side].y)) / dt
			var hpa: Vector2 = (hpv - hp_vel[side]) / dt
			hp_vel[side] = hpv
			hp_prev[side] = Vector2(float(hp_now.get("x", 0.0)), float(hp_now.get("y", 0.0)))
			var wm: float = weapons[side].mass if weapons[side] else 0.5
			# (Three hard strokes emptied him and he stood waiting to be cut down, user: the work
			# of a stroke is about half what it was.) A heavy weapon costs more breath to move
			# about than a light one (user, weight: B): WEIGHT_BREATH_HAND a kilogram, to eight.
			stamina_use += (0.5 * minf(12.0, hpv.length()) + 0.015 * minf(120.0, hpa.length())) * (WEIGHT_BREATH_HAND.x + WEIGHT_BREATH_HAND.y * minf(8.0, wm) / maxf(0.5, float(mods.get("strength", 1.0)))) * dt
		else:
			hp_vel[side] = Vector2.ZERO
			var hp_now2: Dictionary = hand_input[side]
			hp_prev[side] = Vector2(float(hp_now2.get("x", 0.0)), float(hp_now2.get("y", 0.0)))
		# Whatever the arm is doing (swinging, limp, hanging by a strip, on a corpse), it never
		# passes into its own chest or head.
		if not rest:
			var dk: float = _arm_wait_keep[side]
			_arm_wait_keep[side] = 0.0
			if _arm_kept:
				_arm_kept = false   # (kept out in the core's own call, after the drive: VoxelCore.arm_keep)
			elif not arm[side].upper.severed:
				_keep_arm_out(side, dk)
				if air == null or not air.holds():
					_keep_elbow_low(side, dk)
	_arm_phase = false

	# A blade whirled hard winds him: the swing's own speed, the weapon turning against his
	# body while he swings (the button down). Not the turn of the whole man (walking about and
	# looking round with the mouse carried the sword round with him and cost breath as if every
	# turn of the head were a cut), and not a weapon bouncing in a hand at rest.
	var sw: Weapon = weapons[two_side]
	if sw and not sw.is_shield and power:
		# Only the turn that carries the tip through the air: the blade turned about its own
		# length (the wheel setting the edge) moves the tip a finger's breadth, not its reach.
		var rel_w: Vector3 = sw.angular_velocity - torso.angular_velocity
		var haft: Vector3 = PD.quat_of(sw) * Vector3.UP
		var tip := (rel_w - haft * rel_w.dot(haft)).length() * sw.reach
		stamina_use += 0.35 * maxf(0.0, tip - 3.0) * (WEIGHT_BREATH_TIP.x + WEIGHT_BREATH_TIP.y * minf(6.0, sw.mass) / maxf(0.5, float(mods.get("strength", 1.0)))) * dt
	# Armour is carried: every exertion (sprinting, swinging, the struggle) costs more breath
	# the more he has on.
	stamina_use *= 1.0 + maxf(0.0, load_kg()) / 35.0   # (Armory.burden's breath, by its own line)
	# A giant's lungs and muscle go with his size: the same swing of a weapon scaled to him
	# costs him no more breath than a man's costs the man.
	if S > 1.2:
		stamina_use /= maxf(1.0, pow(S, 1.5) * float(mods.get("strength", 1.0)))
	var still := Vector2(v_smooth.x, v_smooth.z).length() < 0.4
	# He gets his wind back between strokes and even while he works, if more slowly.
	var regen := 7.0 if stamina_use > 0.02 * dt * 60.0 else (22.0 if still else 12.0)
	# A chest cut open or stove in: he gets his breath back slowly.
	regen *= (0.35 + 0.65 * torso.function()) * float(mods.get("wind", 1.0))   # (wind: the trainer's)
	# Torn lungs draw breath slower and fill no further than they still can.
	var lungs_now := lungs()   # (once for the breath that comes back and for the most there can be: breath_cap's own line)
	stamina = clampf(stamina - stamina_use + regen * heavy * (0.35 + 0.65 * lungs_now) * dt, 0.0,
			maxf(stamina - stamina_use, 100.0 * (0.3 + 0.7 * lungs_now) * (1.0 - 0.06 * mini(5, ribs_broken)) * float(mods.get("wind", 1.0))))

## Every joint drawn whole (drawing only): a block of the limb's own thickness and colour sits
## on the joint's pivot, hidden inside the two parts while the limb is straight, and filling
## the wedge their blocks open between them when it bends, so no arm, leg or head is seen to
## float off the body. At the shoulder it is the deltoid: turned with the arm and run on from
## the arm's top into the chest as far as the arm's line meets it (the socket sits an arm's
## width out from the chest, and a raised arm pivots there, its top a hand off the chest); the
## others turn with the part the limb hangs from.
var joint_caps := {}
## A man asleep (Match._human_idle, _stands_idle: nothing of him moves) is drawn as he lies: three frames after he lay down, so that the drawing
## has caught up with where his bodies came to rest, nothing of him is drawn again (his parts' own drawing too: VoxelPart._process) until he is awake.
## His trunk is still drawn, for the breath that Physique.live gives it.
var draw_rest := false
var draw_rest_ready := false
var _rest_frames := 0
static var process_in_headless := false   # (tests: the drawing's rest is looked at in a game with no screen)
func _process(_dt: float) -> void:
	if FpsMeter.prof_on:
		var t0 := Time.get_ticks_usec()
		_process_frame(_dt)
		FpsMeter.prof_men_us += Time.get_ticks_usec() - t0
	else:
		_process_frame(_dt)

func _process_frame(_dt: float) -> void:
	if DisplayServer.get_name() == "headless" and not process_in_headless:
		return
	if draw_rest and torso.sleeping:
		if _rest_frames >= 3:
			draw_rest_ready = true
			return
		_rest_frames += 1
	elif draw_rest_ready or _rest_frames > 0:
		draw_rest_ready = false
		_rest_frames = 0
	# (A bone broken in the step just done: the piece past the break set swinging now, before
	# the limb below it is seated on its end: VoxelPart.start_due.)
	for p in parts:
		if p._dangle_due:
			p.start_due()
	_seat_drawing(true, _dt)
	_draw_rock()
	_draw_joint_caps()
	_bend_drawing()
	_foot_drawing()
	_sway_hair(_dt)
	if air != null:
		air.draw(_dt)
	_clip_arm_armor()

## A light hit along the sightline has almost no screen travel. The hips
## are the hinge. Keep the attached upper body, both grips and clothing
## together and hand the reaction back to the simulated lean as it peaks.
## This runs only after seating the drawing. No collider or aim ray moves.
func _draw_rock() -> void:
	if rock_roll == Vector3.ZERO or reel_tilt_t <= 0.0 or state != "stand" or not alive:
		return
	if torso.severed or head.severed or head.missing or head.hanging:
		return
	var age := reel_tilt_s - reel_tilt_t
	var peak := reel_tilt_s * reel_tilt_rise
	var duration := peak + Tuning.f("knockback.rock_draw_return_s")
	if age >= duration:
		return
	var amount := _env(duration - age, duration, peak / duration)
	var roll := Basis(rock_roll.normalized(), rock_roll.length() * amount)
	var hip_l: VoxelPart = _legs.L[0]
	var hip_r: VoxelPart = _legs.R[0]
	var pivot := torso.get_global_transform_interpolated() * ((hip_l.pa + hip_r.pa) * 0.5)
	var bend := Transform3D(roll, pivot - roll * pivot)
	for p: VoxelPart in parts:
		if p == torso or _rock_attached(p, hip_l, hip_r):
			_rock_turn(p, bend)
	for side in ["L", "R"]:
		var weapon: Weapon = weapons[side]
		if weapon == null or not _rock_attached(arm[side].fore, hip_l, hip_r):
			continue
		for piece in weapon.bodies():
			if piece is Weapon:
				_rock_turn(piece, bend)


func _rock_attached(p: VoxelPart, left: VoxelPart, right: VoxelPart) -> bool:
	while p != torso:
		if p == null or p == left or p == right or p.severed or p.hanging or p.missing or p.joint == null:
			return false
		p = p.parent_part
	return true


static func _rock_turn(p: Variant, bend: Transform3D) -> void:
	p.draw_turn = bend * p.draw_turn
	p.draw_shift = bend.basis * p.draw_shift


## An arm's armour does not show through his chest's: a plate of it that has gone inside the
## chest (at the shoulder, an arm swung across him) is not drawn while it is there, when he
## wears armour on the chest too. Drawing only; the plate still stops blows.
func _clip_arm_armor() -> void:
	if torso == null or not _armored(torso):
		return
	_limbs_in_armor()
	var tinv := torso.get_global_transform_interpolated().affine_inverse()
	# The chest armour's own box (its plates stand out from the chest), kept until it changes.
	if not torso.has_meta("armor_box"):
		var lo := Vector3.ONE * INF
		var hi := -Vector3.ONE * INF
		for ad in torso.get_meta("armor", []):
			if _cosmetic(String(ad.id)) or ad.node == null or not is_instance_valid(ad.node):
				continue
			# (Where each plate of the piece is drawn: worked out once for the piece as it is laid
			# on him, place_armor. Worked out again for every plate left each time one was knocked
			# off his chest, it was milliseconds of the frame after the blow.)
			var os = ad.get("box_o")
			if not (os is PackedVector3Array) or (os as PackedVector3Array).size() != ad.cells.size():
				var fresh := PackedVector3Array()
				fresh.resize(ad.cells.size())
				for ci in ad.cells.size():
					fresh[ci] = Physique.plate_xf(torso, ad.cells[ci], ad.pts[ci] as Vector3, String(ad.id)).origin
				ad["box_o"] = fresh
				os = fresh
			for ci in ad.cells.size():
				if ad.on[ci] == 1:
					var o: Vector3 = os[ci]
					lo = lo.min(o)
					hi = hi.max(o)
		var cell: float = torso.vf * torso.part_scale * float(Data.body_res) * 0.5
		# (No wider than his chest itself: the box of a lorica's shoulder pieces, standing out over
		# the tops of his arms, took in the arms hanging at his sides, and a manica lost every
		# plate of its upper arm under one.)
		var own := AABB(-torso.half_ext - Vector3.ONE * cell, (torso.half_ext + Vector3.ONE * cell) * 2.0)
		torso.set_meta("armor_box", AABB(lo - Vector3.ONE * cell, hi - lo + Vector3.ONE * cell * 2.0).intersection(own) if lo.x < INF else AABB())
		# (And in the new look, within the box, his outline under the shell: a box round his chest
		# takes in what lies beside it, at his sides and over his shoulders, and the top of a
		# manica beside his shoulder was not drawn, his arm bare there, user: holes in the armour.)
		torso.set_meta("armor_outline", FineArmor.outline(torso))
	var box: AABB = torso.get_meta("armor_box")
	var ol: Dictionary = torso.get_meta("armor_outline", {})
	var ol_pad: float = torso.vf * torso.part_scale * 0.25
	if box.size == Vector3.ZERO:
		return
	# (The plates that lie nowhere near his chest are most of them, nearly always: the C++ core
	# names the few the script has anything to decide on, VoxelCore.clip_plates.)
	var nc := Greedy.core()
	if nc != null and not nc.has_method("clip_plates"):
		nc = null
	for n in ["upperArmL", "upperArmR"]:
		var p: VoxelPart = by_name.get(n)
		if p == null or p.severed or p.missing:
			continue
		var to_t := tinv * p.get_global_transform_interpolated()
		for ad in p.get_meta("armor", []):
			if _cosmetic(String(ad.id)) or ad.node == null or not is_instance_valid(ad.node):
				continue
			var m: MultiMesh = ad.node.multimesh
			if not ad.has("xf"):
				var xf := []
				var xo := PackedVector3Array()
				for ci in ad.cells.size():
					var t0 := m.get_instance_transform(ci)
					xf.append(t0)
					xo.append(t0.origin)
				ad["xf"] = xf
				ad["xo"] = xo   # (where each is drawn on the arm, as the core wants them)
				var fresh := PackedByteArray()
				fresh.resize(ad.cells.size())
				ad["clip"] = fresh
			var clip: PackedByteArray = ad.clip
			# (The plates whose clip is to change, named by the core as the loop below would find them: of the few it has anything to decide on, each was asked of the outline in script, thirteen thousand
			# instructions a plate: a million a frame for eight men.)
			if nc != null and Greedy.flip_ok and ad.xo.size() >= ad.on.size() and clip.size() >= ad.on.size():
				for ci in nc.clip_plates_flip(to_t, ad.xo, ad.on, clip, box, ol, ol_pad):
					var inside_now: bool = clip[ci] != 1
					clip[ci] = 1 if inside_now else 0
					var cxf_now := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO) if inside_now else p.drawn_plate(ad.xf[ci])
					m.set_instance_transform(ci, cxf_now)
					FineArmor.sync(ad, ci, cxf_now)
				ad["clip"] = clip
				continue
			var turn: PackedInt32Array = nc.clip_plates(to_t, ad.xo, ad.on, clip, box) if nc != null else PackedInt32Array(range(ad.cells.size()))
			for ci in turn:
				if ad.on[ci] == 0:
					continue
				var q: Vector3 = to_t * (ad.xf[ci] as Transform3D).origin
				var inside := box.has_point(q) and (ol.is_empty() or FineArmor.in_outline(ol, q, ol_pad))
				if inside != (clip[ci] == 1):
					clip[ci] = 1 if inside else 0
					var cxf := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO) if inside else p.drawn_plate(ad.xf[ci])
					m.set_instance_transform(ci, cxf)
					FineArmor.sync(ad, ci, cxf)
			ad["clip"] = clip   # (a packed array is a value: the changes go back in)
	_clip_shoulder_guards()

## An arm's own flesh does not come through the armour of his trunk (user: stray voxels in the
## armour, that belong to nothing). A cuirass's shell lies down his sides under his armpits and
## out over the tops of his arms, where the arms themselves are as he stands, and its voxels came
## out through an arm's skin: a grey square on a bare arm, teeth hanging under the shoulder guard's
## edge. Each shell on his trunk is told where his upper arms are drawn now (voxel_body.gdshader:
## limb_a0.., a round cone each, _limb_cone: the arm's own width, no wider, or the guard's voxels
## over the front of his shoulder, outside his arm, are hidden with it, user: holes in the
## armour) and draws none of its voxels whose middle lies in one while it does: under a raised
## arm his side is armoured whole. Drawing only: the plates are where they were and stop what
## they did.
var limbs_told: Array = []   # what his trunk's shells were last told: his left arm's two ends, his right's (world; .w how wide)
func _limbs_in_armor(interp := true) -> void:
	var cones := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var i := 0
	for n in ["upperArmL", "upperArmR"]:
		var up: VoxelPart = by_name.get(n)
		if up != null and not up.severed and not up.missing:
			var c := _limb_cone(up)
			if not c.is_empty():
				var t := up.draw_turn * (up.get_global_transform_interpolated() if interp else up.global_transform)
				t.origin += up.draw_shift
				var k := t.basis.x.length()
				var a: Vector3 = t * Vector3(0.0, float(c.top), 0.0)
				var b: Vector3 = t * Vector3(0.0, float(c.end), 0.0)
				cones[i] = Vector4(a.x, a.y, a.z, float(c.r_top) * k)
				cones[i + 1] = Vector4(b.x, b.y, b.z, float(c.r_end) * k)
		i += 2
	limbs_told = cones
	for ad in torso.get_meta("armor", []):
		var sh = ad.get("shell")
		if _cosmetic(String(ad.id)) or not (sh is Dictionary) or not is_instance_valid(sh.mi):
			continue
		var mi: GeometryInstance3D = sh.mi
		mi.set_instance_shader_parameter("limb_a0", cones[0])
		mi.set_instance_shader_parameter("limb_a1", cones[1])
		mi.set_instance_shader_parameter("limb_b0", cones[2])
		mi.set_instance_shader_parameter("limb_b1", cones[3])

## A limb as a round cone along its own length (the part's frame): {top, end: the heights of its
## two ends' middles, r_top, r_end: how far out its skin is round each}, from the fine look's
## drawing of it (FineBody), worked out once a build's part. Empty: not drawn in the fine look.
static var _limb_cones := {}
var _cone_memo := {}   # part's instance id -> [build, size of a fine cell, grid, name, its cone]: asked of both his arms in every frame he is drawn in armour
func _limb_cone(p: VoxelPart) -> Dictionary:
	var fine: Dictionary = p.fine
	if not fine.has("body"):
		return {}
	var bn := String(fine.get("build", ""))
	var fv := p.vf * p.part_scale / float(Data.body_res)
	var pid := p.get_instance_id()
	var kept = _cone_memo.get(pid)
	if kept != null and kept[0] == bn and kept[1] == fv and kept[2] == p.grid and kept[3] == p.part_name:
		return kept[4]
	var key := "%s|%s|%.5f|%s" % [bn, p.part_name, fv, str(p.grid)]
	if _limb_cones.has(key):
		_cone_memo[pid] = [bn, fv, p.grid, p.part_name, _limb_cones[key]]
		return _limb_cones[key]
	var out := {}
	var d := FineBody.part_data(bn, String(p.part_name))
	if not d.is_empty():
		out = limb_cone(d.cells, -Vector3(p.grid) * p.vf * p.part_scale * 0.5, fv)
	_limb_cones[key] = out
	_cone_memo[pid] = [bn, fv, p.grid, p.part_name, out]
	return out

## The cone of a limb drawn as fine cells `cells` (FineBody.CELL numbers each; a cell's middle at
## lo + (its place + 0.5) * fv): its skin's reach round its length row by row (the mean of how far
## it goes each way across), the widest row of its upper two fifths and of its lower two.
static func limb_cone(cells: PackedInt32Array, lo: Vector3, fv: float) -> Dictionary:
	var rows := {}   # row -> [+x, -x, +z, -z]
	var n := cells.size() / FineBody.CELL
	for i in n:
		var q := lo + (Vector3(cells[i * FineBody.CELL], cells[i * FineBody.CELL + 1], cells[i * FineBody.CELL + 2]) + Vector3.ONE * 0.5) * fv
		var r: int = cells[i * FineBody.CELL + 1]
		if not rows.has(r):
			rows[r] = [0.0, 0.0, 0.0, 0.0]
		var e: Array = rows[r]
		e[0] = maxf(e[0], q.x)
		e[1] = maxf(e[1], -q.x)
		e[2] = maxf(e[2], q.z)
		e[3] = maxf(e[3], -q.z)
	if rows.is_empty():
		return {}
	var ys := rows.keys()
	ys.sort()
	var r0: int = ys[0]
	var r1: int = ys[ys.size() - 1]
	var span := float(r1 - r0)
	var r_top := 0.0
	var r_end := 0.0
	for r in ys:
		var e: Array = rows[r]
		var reach: float = (e[0] + e[1] + e[2] + e[3]) * 0.25 + fv * 0.5
		var h := (float(r - r0) / span) if span > 0.0 else 0.5
		if h >= 0.6:
			r_top = maxf(r_top, reach)
		if h <= 0.4:
			r_end = maxf(r_end, reach)
	var y_hi := lo.y + (float(r1) + 1.0) * fv
	var y_lo := lo.y + float(r0) * fv
	return {"top": maxf(y_hi - r_top, (y_hi + y_lo) * 0.5), "end": minf(y_lo + r_end, (y_hi + y_lo) * 0.5), "r_top": r_top, "r_end": r_end}

## A shoulder's own armour is worn over the cuirass's guard on that shoulder (user: the pieces of
## armour went into one another, no-clip): where the arm's armour (a pauldron, a manica's top) is
## raised into the guard the cuirass's shell stands out over the arm with, the guard's fine voxels
## inside the arm's armour as it is drawn (_arm_reach) are not drawn while they are. Worked out
## again only when the arm has moved on the trunk. Drawing only: the plates still stop blows.
const GUARD_PAD := 0.25   # (voxels) past the arm's armour a guard's fine voxel still counts as under it
func _clip_shoulder_guards() -> void:
	var vox := torso.vf * torso.part_scale
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	var tt := _drawn_xf(torso)
	for ad in torso.get_meta("armor", []):
		if _cosmetic(String(ad.id)) or not FineArmor._over_top(ad, torso):
			continue
		var sh = ad.get("shell")
		if not (sh is Dictionary) or not is_instance_valid(sh.mi):
			continue
		var mm: MultiMesh = sh.mm
		var rel: Array = sh.rel
		var plate: PackedInt32Array = sh.plate
		if not sh.has("guard"):
			# The shell's fine voxels out over each arm (FineArmor._over_shoulder, past the trunk's
			# side), where its plates lie now, and how they hang together (_guard_links).
			var hb := Vector3(torso.grid) * vox * 0.5
			var cube := vox * float(Data.body_res)
			var ir := PackedInt32Array()
			var il := PackedInt32Array()
			var pr := PackedVector3Array()
			var pl := PackedVector3Array()
			var rest := PackedVector3Array()
			var h := 0.0
			for s in rel.size():
				var at = (sh.now as Dictionary).get(plate[s])
				if not (at is Transform3D) or (at as Transform3D).basis.x.length_squared() < 1e-10:
					continue
				var t: Transform3D = (at as Transform3D) * (rel[s] as Transform3D)
				var q := t.origin
				h = maxf(h, t.basis.x.length())
				if absf(q.x) > hb.x - cube and FineArmor._over_shoulder(q, hb, cube):
					if q.x < 0.0:
						ir.append(s)
						pr.append(q)
					else:
						il.append(s)
						pl.append(q)
				else:
					rest.append(q)
			# (Packed arrays are values: filled first, then put in.)
			var gd := {"R": ir, "L": il, "pR": pr, "pL": pl}
			for side in ["R", "L"]:
				var lk := _guard_links(gd["p" + side], rest, h)
				gd["adj" + side] = lk[0]
				gd["anc" + side] = lk[1]
				# (The same on end, for the C++ core: every voxel's neighbours, and where each one's begin.)
				var flat := PackedInt32Array()
				var at_ := PackedInt32Array([0])
				for nb in lk[0]:
					flat.append_array(nb)
					at_.append(flat.size())
				gd["adjF" + side] = flat
				gd["adjA" + side] = at_
			sh["guard"] = gd
			var vc := PackedByteArray()
			vc.resize(rel.size())
			sh["vclip"] = vc
		var vclip: PackedByteArray = sh.vclip
		for side in ["R", "L"]:
			var idx: PackedInt32Array = sh.guard[side]
			if idx.is_empty():
				continue
			var up: VoxelPart = by_name.get("upperArm" + side)
			var on := up != null and not up.severed and not up.missing and _armored(up)
			if not on and int(sh.get("n" + side, 0)) == 0:
				continue   # (nothing of it hidden, nothing over it)
			var to_arm := _drawn_xf(up).affine_inverse() * tt if on else Transform3D()
			# (Still where it was on him: nothing to work out again.)
			var last = sh.get("at" + side)
			if on and last is Transform3D and (last as Transform3D).origin.distance_to(to_arm.origin) < 0.003 and ((last as Transform3D).basis.get_rotation_quaternion().angle_to(to_arm.basis.get_rotation_quaternion())) < 0.02:
				continue
			sh["at" + side] = to_arm if on else null
			var hide := guard_hidden(sh.guard, side, _arm_reach(up), to_arm, GUARD_PAD * vox) if on else PackedByteArray()
			if not on:
				hide.resize(idx.size())
			# (Hidden as they were: nothing to draw anew. Most frames of a stroke: the arm moves, and
			# the same voxels of the guard lie under it.)
			var hid = sh.get("hid" + side)
			if hid is PackedByteArray and (hid as PackedByteArray) == hide:
				continue
			sh["hid" + side] = hide
			# (Only the voxels whose turn it is: a few a frame, of the guard's hundreds.)
			var nc := Greedy.core()
			var turned: PackedInt32Array
			if nc != null and nc.has_method("bytes_changed") and hid is PackedByteArray:
				turned = nc.bytes_changed(hid, hide)
			else:
				turned = PackedInt32Array(range(idx.size()))
			for k in turned:
				var s := idx[k]
				var under: bool = hide[k] == 1
				if under != (vclip[s] == 1):
					vclip[s] = 1 if under else 0
					var at = (sh.now as Dictionary).get(plate[s], none)
					mm.set_instance_transform(s, none if under or not (at is Transform3D) else (at as Transform3D) * (rel[s] as Transform3D))
			sh["n" + side] = hide.count(1)
		sh["vclip"] = vclip

## Which of a guard's fine voxels (`gd`: Fighter._clip_shoulder_guards' own, side `side`) are not
## drawn while the arm is where `to_arm` has it (the trunk's frame to the arm's): those within its
## armour's `reach` (_arm_reach, _in_reach) and `pad`, and those they cut off from the rest of the
## shell (_cut_off). A byte a voxel. The C++ core's work when it is loaded (VoxelCore.guard_hide):
## voxel by voxel here, the guards of four men in a fight were seven milliseconds of every frame
## (user: the frame rate drops sharply fighting three praetorians).
static func guard_hidden(gd: Dictionary, side: String, reach: Dictionary, to_arm: Transform3D, pad: float) -> PackedByteArray:
	var pts: PackedVector3Array = gd["p" + side]
	var nc := Greedy.core()
	if nc != null and not (nc.has_method("guard_reach") and gd.has("adjF" + side)):
		nc = null   # (a core built before it could)
	var under: PackedByteArray
	if nc != null:
		under = nc.guard_reach(pts, to_arm, reach.get("r", PackedFloat32Array()), int(reach.rows), REACH_NA, float(reach.get("y0", 0.0)), float(reach.get("dy", 1.0)), pad)
	else:
		var qa: PackedVector3Array = to_arm * pts
		under.resize(pts.size())
		for k in pts.size():
			if _in_reach(reach, qa[k], pad):
				under[k] = 1
	# (The same voxels under his arm as the last time: cut off by them, the same.)
	var cut = gd.get("cut" + side)
	if cut is Array and (cut[0] as PackedByteArray) == under:
		return cut[1]
	var hide: PackedByteArray
	if nc == null:
		hide = _cut_off(under.duplicate(), gd["adj" + side], gd["anc" + side])
	elif nc.has_method("guard_cut_near"):
		# (Looked for only round the voxels under his arm, from what a mask with none under it cuts off, kept: VoxelCore.guard_cut_near.)
		var base = gd.get("base" + side)
		if not (base is PackedByteArray):
			var none := PackedByteArray()
			none.resize(pts.size())
			base = nc.guard_cut(none, gd["adjF" + side], gd["adjA" + side], gd["anc" + side])
			gd["base" + side] = base
		hide = nc.guard_cut_near(under, gd["adjF" + side], gd["adjA" + side], gd["anc" + side], base)
	else:
		hide = nc.guard_cut(under, gd["adjF" + side], gd["adjA" + side], gd["anc" + side])
	gd["cut" + side] = [under, hide]
	return hide

## How a guard's fine voxels `pts` hang together: each one's neighbours among them (centres within
## 1.8 voxels of `h`), and whether it touches the rest of the shell (`rest`), that holds it on him.
static func _guard_links(pts: PackedVector3Array, rest: PackedVector3Array, h: float) -> Array:
	var r := 1.8 * h
	var adj := []
	var anc := PackedByteArray()
	anc.resize(pts.size())
	if r <= 0.0:
		adj.resize(pts.size())
		adj.fill(PackedInt32Array())
		return [adj, anc]
	var grid := {}
	for i in pts.size():
		var c := Vector3i((pts[i] / r).floor())
		if not grid.has(c):
			grid[c] = []
		(grid[c] as Array).append(i)
	var held := {}
	for q in rest:
		var c := Vector3i((q / r).floor())
		if not held.has(c):
			held[c] = []
		(held[c] as Array).append(q)
	for i in pts.size():
		var c := Vector3i((pts[i] / r).floor())
		var nb := PackedInt32Array()
		var on_rest := false
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var d := Vector3i(dx, dy, dz)
					for j in grid.get(c + d, []):
						if j != i and pts[i].distance_to(pts[j]) <= r:
							nb.append(j)
					if not on_rest:
						for q in held.get(c + d, []):
							if pts[i].distance_to(q) <= r:
								on_rest = true
								break
		adj.append(nb)
		anc[i] = 1 if on_rest else 0
	return [adj, anc]

## `hide` (by guard voxel) and every voxel of the guard the hidden ones cut off from the rest of the
## shell (_guard_links): a bit of it left on its own would hang in the air (user: no armour voxels
## in the air).
static func _cut_off(hide: PackedByteArray, adj: Array, anc: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(hide.size())
	var todo := PackedInt32Array()
	for k in hide.size():
		if hide[k] == 0 and anc[k] == 1:
			seen[k] = 1
			todo.append(k)
	var at := 0
	while at < todo.size():
		var k := todo[at]
		at += 1
		for j in (adj[k] as PackedInt32Array):
			if hide[j] == 0 and seen[j] == 0:
				seen[j] = 1
				todo.append(j)
	for k in hide.size():
		if hide[k] == 0 and seen[k] == 0:
			hide[k] = 1
	return hide

## Where a part is drawn (seated on its joint, turned with a bend or the grip: _seat_drawing).
func _drawn_xf(p: VoxelPart) -> Transform3D:
	var t := p.draw_turn * p.get_global_transform_interpolated()
	t.origin += p.draw_shift
	return t

## How far out from the line of upper arm `up` its armour is drawn (its shell, else its plates),
## by row along the arm and way round it (the arm's frame): worked out once for what it wears.
const REACH_NA := 24
func _arm_reach(up: VoxelPart) -> Dictionary:
	var ads: Array = up.get_meta("armor", [])
	var key := ""
	for ad in ads:
		if not _cosmetic(String(ad.id)) and ad.node != null and is_instance_valid(ad.node):
			key += "%s%s," % [ad.id, "+" if ad.get("shell") is Dictionary else "-"]
	var have = up.get_meta("arm_reach") if up.has_meta("arm_reach") else null
	if have is Dictionary and String(have.key) == key:
		return have
	var pts := PackedVector3Array()
	var hs := PackedFloat32Array()
	for ad in ads:
		if _cosmetic(String(ad.id)) or ad.node == null or not is_instance_valid(ad.node):
			continue
		var base: Array = up._plate_bases(ad)
		var sh = ad.get("shell")
		if sh is Dictionary:
			var rel: Array = sh.rel
			for ci in (sh.of as Dictionary):
				var b: Transform3D = base[int(ci)]
				for s in sh.of[ci]:
					var t: Transform3D = b * (rel[int(s)] as Transform3D)
					pts.append(t.origin)
					hs.append(0.5 * t.basis.x.length())
		else:
			var hv := up.vf * up.part_scale * 0.5
			for b in base:
				if (b as Transform3D).basis.x.length_squared() > 1e-10:
					pts.append((b as Transform3D).origin)
					hs.append(hv)
	var out := {"key": key, "rows": 0}
	if not pts.is_empty():
		var dy := up.vf * up.part_scale
		var y0 := INF
		var y1 := -INF
		for q in pts:
			y0 = minf(y0, q.y)
			y1 = maxf(y1, q.y)
		var rows := int(floorf((y1 - y0) / dy)) + 1
		var r := PackedFloat32Array()
		r.resize(rows * REACH_NA)
		for i in pts.size():
			var q := pts[i]
			var ri := clampi(int(floorf((q.y - y0) / dy)), 0, rows - 1)
			var ai := posmod(int(floorf((atan2(q.z, q.x) + PI) / TAU * float(REACH_NA))), REACH_NA)
			r[ri * REACH_NA + ai] = maxf(r[ri * REACH_NA + ai], Vector2(q.x, q.z).length() + hs[i])
		out = {"key": key, "rows": rows, "y0": y0, "dy": dy, "r": r}
	up.set_meta("arm_reach", out)
	return out

## Whether `q` (the arm's frame) lies within its armour's reach (_arm_reach) and `pad` more: in
## the rows the armour covers, as far out as it reaches thereabouts.
static func _in_reach(reach: Dictionary, q: Vector3, pad: float) -> bool:
	var rows: int = reach.rows
	if rows == 0:
		return false
	var fr := (q.y - float(reach.y0)) / float(reach.dy)
	if fr < -0.5 or fr > float(rows) - 0.5:
		return false
	var ri := clampi(int(floorf(fr)), 0, rows - 1)
	var ai := posmod(int(floorf((atan2(q.z, q.x) + PI) / TAU * float(REACH_NA))), REACH_NA)
	var r: PackedFloat32Array = reach.r
	var far := 0.0
	for dr in [-1, 0, 1]:
		var rr: int = ri + dr
		if rr < 0 or rr >= rows:
			continue
		for da in [-1, 0, 1]:
			far = maxf(far, r[rr * REACH_NA + posmod(ai + da, REACH_NA)])
	return far > 0.0 and Vector2(q.x, q.z).length() < far + pad

func _armored(p: VoxelPart) -> bool:
	for ad in p.get_meta("armor", []):
		if not _cosmetic(String(ad.id)):
			return true
	return false

## Drawn where the bodies are now, with the game paused (the kill cam): the joints closed and
## capped off the bodies' own transforms, not the interpolation's.
func draw_now() -> void:
	for p in parts:
		if p._dangle_due:
			p.start_due()
	_seat_drawing(false)
	_draw_joint_caps(false)
	_bend_drawing(false)
	_foot_drawing(false)
	if torso != null and _armored(torso):
		_limbs_in_armor(false)

## A knee and an elbow under the smooth skin (FineSmooth.geo; drawing only): the thigh and the
## shin, the upper arm and the forearm, are drawn as one skin bent round the joint (voxel_body.
## gdshader: bend_at, bend_turn), and with them all that is drawn with them, their wounds and
## their armour. Two stiff pieces turned on one another met in a seam, the end of the one standing
## out of the other (user: the knees and the join between the two looked wrong; a knee has to
## look like a knee). Not a limb cut, hanging or broken (that one is drawn turned at its break).
const BEND_KNEE := 0.085    # how far each way along the limb from the joint the bend is spread (m)
const BEND_ELBOW := 0.06
var _bent := {}             # part -> what was last drawn bent with it
var _bend_pairs: Array = []   # [the upper part, the lower, how far the bend is spread] for each knee and elbow (_bend_drawing)
var _bend_pairs_n := -1
func _bend_drawing(interp := true) -> void:
	if _bent.is_empty() and not FineSmooth.skinned():
		return
	# (His two knees and two elbows, listed once: the list was made anew every frame, each knee's parts asked of by_name by a name put together.)
	if _bend_pairs_n != by_name.size():
		_bend_pairs_n = by_name.size()
		_bend_pairs = []
		for side in ["R", "L"]:
			_bend_pairs.append([by_name.get("thigh" + side), by_name.get("shin" + side), BEND_KNEE])
			_bend_pairs.append([arm[side].upper, arm[side].fore, BEND_ELBOW])
	for pair in _bend_pairs:
		var up: VoxelPart = pair[0]
		var low: VoxelPart = pair[1]
		if up == null or low == null:
			continue
		var on: bool = low.parent_part == up and low.joint != null and up.fine.get("smooth", false) and low.fine.get("smooth", false) and up.fine.has("mi") and low.fine.has("mi") \
				and not (up.severed or low.severed or up.hanging or low.hanging or up.missing or low.missing or up.fractured or low.fractured)
		if not on:
			# (With nothing bent on him, _bend_set asked for no bend comes straight back: not called on then.)
			if not _bent.is_empty():
				_bend_set(up, Vector4.ZERO, Vector4.ZERO)
				_bend_set(low, Vector4.ZERO, Vector4.ZERO)
			continue
		var tu := up.draw_turn * (up.get_global_transform_interpolated() if interp else up.global_transform)
		var tl := low.draw_turn * (low.get_global_transform_interpolated() if interp else low.global_transform)
		var b := bend_of(tu.basis, tl.basis, tl * low.ca + low.draw_shift, float(pair[2]) * S)
		_bend_set(up, b[0], b[1])
		_bend_set(low, b[2], b[3])

## A bend's two shares (voxel_body.gdshader bend_at, bend_turn), the upper part's then the lower
## one's: the joint as it is drawn (`pivot`, world), how far each way along the limb the bend is
## spread (`h`: under 0 for the upper part, whose joint is at its low end), and the lower part's
## turn from the upper one's, the shorter way round (its axis and the angle; the upper part's from
## the lower's the same turn back).
static func bend_of(up: Basis, low: Basis, pivot: Vector3, h: float) -> Array:
	var q := low.orthonormalized().get_rotation_quaternion() * up.orthonormalized().get_rotation_quaternion().inverse()
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var sl := v.length()
	var axis := v / sl if sl > 1e-5 else Vector3.RIGHT
	var angle := 2.0 * atan2(sl, q.w) if sl > 1e-5 else 0.0
	return [Vector4(pivot.x, pivot.y, pivot.z, -h), Vector4(axis.x, axis.y, axis.z, angle), Vector4(pivot.x, pivot.y, pivot.z, h), Vector4(axis.x, axis.y, axis.z, -angle)]

func _bend_set(p: VoxelPart, at: Vector4, turn: Vector4, at_name := &"bend_at", turn_name := &"bend_turn", held: Dictionary = _bent) -> void:
	var was: Array = held.get(p, [])
	if at.w == 0.0 and was.is_empty():
		return
	# (What is no longer drawn with the part, a plate knocked off it, is drawn as it is again.)
	for n in was:
		if is_instance_valid(n) and (at.w == 0.0 or not p.draw_with.has(n)):
			(n as GeometryInstance3D).set_instance_shader_parameter(at_name, Vector4.ZERO)
			(n as GeometryInstance3D).set_instance_shader_parameter(turn_name, Vector4.ZERO)
	if at.w == 0.0:
		held.erase(p)
		return
	var now := []
	for n in p.draw_with:
		if is_instance_valid(n) and n is GeometryInstance3D:
			(n as GeometryInstance3D).set_instance_shader_parameter(at_name, at)
			(n as GeometryInstance3D).set_instance_shader_parameter(turn_name, turn)
			now.append(n)
	held[p] = now

## A man's foot level on the sand (drawing only; voxel_body.gdshader: foot_at, foot_turn). His foot
## is drawn with his shin, in one piece with it: a shin that leaned, as it does at every step and
## in his guard, drove the toes into the sand and lifted the heel (user: better feet). While he is
## on it, what is drawn under his ankle is turned level about the ankle, its sole at the height of
## the shin's own (the foot of the shin's part, which is what stands on the sand). Not a foot in
## the air (it goes with the shin, a kick's or a leap's), nor a shin that lies (a man down, or on
## his knees); not a leg cut, hanging or broken.
const FOOT_ANKLE := Vector3(0.0, -0.145, -0.012)   # the ankle in the shin's frame (tools/gen_fine_body.py: Man.A)
const FOOT_SOLE := 0.075                           # the sole under it
const FOOT_BAND := 0.03                            # how far each way along the shin from the ankle the turn is spread
const FOOT_LEAN := Vector2(0.75, 1.15)             # the shin's lean (rad): level up to the one, as the shin from the other
const FOOT_LIFT := Vector2(0.12, 0.3)              # the sole over the sand (m) likewise
var _footed := {}                                  # shin -> what was last drawn levelled with it
func _foot_drawing(interp := true) -> void:
	for side in ["R", "L"]:
		var sh: VoxelPart = by_name.get("shin" + side)
		if sh == null:
			continue
		var b := [Vector4.ZERO, Vector4.ZERO]
		if sh.fine.has("mi") and _fine_man(sh) and not (sh.severed or sh.hanging or sh.missing or sh.fractured):
			b = foot_level(sh.draw_turn * (sh.get_global_transform_interpolated() if interp else sh.global_transform), sh.draw_shift, S, ground_level)
		_bend_set(sh, b[0], b[1], &"foot_at", &"foot_turn", _footed)

## A level foot's two numbers (voxel_body.gdshader foot_at, foot_turn) for a shin drawn at `t`,
## moved `shift`, of a man `s` times a man's size on sand at `ground`: the ankle and the band the
## turn is spread over, and the turn (the shorter way from the shin's line to upright, less as
## the shin lies or the foot is off the sand) with how far up the foot is moved for its sole to
## be where the shin's is. Both zero: the foot as it is.
static func foot_level(t: Transform3D, shift: Vector3, s: float, ground: float) -> Array:
	var up := t.basis.y.normalized()
	var lean := up.angle_to(Vector3.UP)
	var sole := t * Vector3(0.0, -4.0 * V * s, 0.0) + shift
	var k := (1.0 - smoothstep(FOOT_LEAN.x, FOOT_LEAN.y, lean)) * (1.0 - smoothstep(FOOT_LIFT.x * s, FOOT_LIFT.y * s, sole.y - ground))
	if k <= 0.001 or lean <= 0.002:
		return [Vector4.ZERO, Vector4.ZERO]
	var ankle := t * (FOOT_ANKLE * s) + shift
	var rot := up.cross(Vector3.UP).normalized() * (lean * k)
	return [Vector4(ankle.x, ankle.y, ankle.z, FOOT_BAND * s), Vector4(rot.x, rot.y, rot.z, (sole.y - (ankle.y - FOOT_SOLE * s)) * k)]

## What the physics leaves open of a joint (a few millimetres under load, a couple of
## centimetres in a hard blow) is closed on screen: each joined part is drawn moved so that
## its anchor meets its parent's where the parent is drawn, parents before children, and the
## weapon in a hand is drawn moved with the forearm. The bodies are not touched (setting them
## back on their joints before each step, or more solver iterations, cost the arms their
## precision with a heavy head); a part cut off, hanging or gone is drawn where it is.
## A limb below a broken bone (the leg below a broken thigh, the forearm below a broken upper arm)
## is drawn with the piece past the break, swinging with it: turned with it about the break and
## set on its end (VoxelPart.bend_of), so the limb stays one, bent at the break.
func _seat_drawing(interp := true, dt := 0.0) -> void:
	for p: VoxelPart in parts:
		var par: VoxelPart = p.parent_part
		p.draw_shift = Vector3.ZERO
		p.draw_turn = Transform3D()
		if par == null or p.severed or p.hanging or p.missing or par.severed or p.joint == null:
			if p.dangle_mm and dt > 0.0:
				p.swing_now(dt)
			continue
		var tp := par.get_global_transform_interpolated() if interp else par.global_transform
		var tc := p.get_global_transform_interpolated() if interp else p.global_transform
		var bx: Transform3D = Transform3D.IDENTITY if par.dangle_mm == null else par.bend_of(p.pa)   # (bend_of's own first answer: nothing of the parent swings)
		if par.draw_turn == Transform3D() and bx == Transform3D():
			p.draw_shift = tp * p.pa + par.draw_shift - tc * p.ca
		else:
			var wp := par.draw_turn * tp
			wp.origin += par.draw_shift
			p.draw_turn = wp * bx * tp.affine_inverse()
			p.draw_shift = wp * (bx * p.pa) - (p.draw_turn * tc) * p.ca
		# (Swung now, before the limb below it is drawn on the end of it.)
		if p.dangle_mm and dt > 0.0:
			p.swing_now(dt)
	for side in ["R", "L"]:
		var w: Weapon = weapons[side]
		if w == null:
			continue
		var fore: VoxelPart = arm[side].fore if not two_handed or side == two_side else arm[two_side].fore
		for b in w.bodies():
			if b is Weapon:
				b.draw_shift = fore.draw_shift
				b.draw_turn = fore.draw_turn
	# (After the weapon: it is drawn where the hands hold it, not turned with the arm.)
	_swivel_drawing(interp, dt)
	_off_clear_drawing(interp, dt)
	_grip_drawing(interp)

## A blade in the fist is drawn held fast there. The wrist turns it about its own line to the
## edge the aim wants (_drive_wrist), where the forearm's own turn on the elbow cannot follow it
## with the elbow bent: so the hand is drawn turned with the blade, the forearm about its own
## length (its elbow and its fist where they are), as far as a forearm turns (GRIP_DRAW_TURN on
## the upper arm); past that the upper arm is drawn turned about its own length too, as the
## shoulder turns an arm (GRIP_DRAW_UPPER, the elbow where it is), and only past both does the
## rest turn in the hand (the wheel set half round). On screen the blade never turns nor shakes in
## the hand (user video: drawn as the bodies hold it, it turned a third of a turn in the fist in a
## plain stroke, and the fist whipped round on it after a chop, as the elbow straightened and let
## the forearm's turn go; with the forearm's turn alone, a chop from high still began with the
## blade a tenth of a turn round in the fist). Between them the two take any turn the shorter way
## round (half a turn), so the hand never does; where the turn the forearm needs on the upper arm
## passes half a turn (a two-handed guard arm swung far round by its drawn turn, _swivel_drawing)
## the upper arm's goes over from one side to the other, which an arm about its own length hardly
## shows. Drawing only, as the guard arm's turn is; the weapon is drawn where it is.
const GRIP_DRAW_TURN := 1.75
const GRIP_DRAW_UPPER := PI - GRIP_DRAW_TURN
static var grip_draw_on := true   # (probes: off, to see the hand as the bodies hold it)
func _grip_drawing(interp: bool) -> void:
	if not grip_draw_on:
		return
	for side in ["R", "L"]:
		var w = weapons[side]
		if w == null or not is_instance_valid(w) or not has_wrist(w) or weapon_joints[side] == null or (two_handed and side != two_side) or throwing[side]:
			continue
		var up: VoxelPart = arm[side].upper
		var fo: VoxelPart = arm[side].fore
		if fo.parent_part != up or up.severed or fo.severed or up.hanging or fo.hanging or up.missing or fo.missing or up.fractured or fo.fractured:
			continue
		var tf := fo.get_global_transform_interpolated() if interp else fo.global_transform
		var tw: Transform3D = (w as Weapon).get_global_transform_interpolated() if interp else (w as Weapon).global_transform
		var tu := up.get_global_transform_interpolated() if interp else up.global_transform
		var qf := (fo.draw_turn.basis * tf.basis).orthonormalized().get_rotation_quaternion()
		var qw := ((w as Weapon).draw_turn.basis * tw.basis).orthonormalized().get_rotation_quaternion()
		var qu := (up.draw_turn.basis * tu.basis).orthonormalized().get_rotation_quaternion()
		# The blade's turn in the fist about the forearm's length, from the grip it is held in.
		var m: Quaternion = qf.inverse() * qw * hold_q(side, w).inverse()
		var th := wrapf(2.0 * atan2(m.y, m.w), -PI, PI)
		var du: Quaternion = qu.inverse() * qf
		var t0 := wrapf(2.0 * atan2(du.y, du.w), -PI, PI)
		# The forearm's turn on the upper arm the blade needs (the shorter way round); past the
		# forearm's own, the upper arm's turn takes the rest (about the line from the shoulder to the
		# elbow as drawn).
		var need := wrapf(t0 + th, -PI, PI)
		var over := need - clampf(need, -GRIP_DRAW_TURN, GRIP_DRAW_TURN)
		var ua := clampf(over, -GRIP_DRAW_UPPER, GRIP_DRAW_UPPER)
		th = need - t0 - (over - ua)
		if absf(ua) > 0.001:
			var tud := up.draw_turn * tu
			var sd: Vector3 = tud * up.ca + up.draw_shift
			var ax: Vector3 = sd - (tud * fo.pa + up.draw_shift)
			if ax.length() > 0.01:
				var qs: Vector3 = sd - up.draw_shift
				up.draw_turn = Transform3D(Basis(), qs) * Transform3D(Basis(ax.normalized(), ua), Vector3.ZERO) * Transform3D(Basis(), -qs) * up.draw_turn
		if absf(th) < 0.001:
			continue
		# Turned about its length through the fist as drawn: the shift it was seated by kept.
		var h0: Vector3 = (fo.draw_turn * tf) * hand_point + fo.draw_shift
		var q: Vector3 = h0 - fo.draw_shift
		fo.draw_turn = Transform3D(Basis(), q) * Transform3D(Basis(qf * Vector3.UP, th), Vector3.ZERO) * Transform3D(Basis(), -q) * fo.draw_turn

## Both hands on one haft, the other hand's arm is drawn turned about the line from its shoulder to
## its fist (the fist where it is) just as far as keeps its forearm and its elbow out of his chest
## and the armour on it: pulled across him by the haft, the forearm lay in through the cuirass (user,
## image 7). The least turn that does it, the elbow kept down and off his face. Drawing only, as
## the guard arm's turn is.
# (How far clear of his trunk's box the drawn arm keeps, of S: his chest as the new look draws it,
# a lorica on it.)
const OFF_CLEAR := 0.07
const OFF_STAY := 0.05   # what a radian away from the turn it has costs another turn (m sunk)
var off_turn_a := 0.0
var _draw_k := PackedFloat64Array([1.0, 0.0, 0.0, OFF_CLEAR, OFF_STAY, ARMS_DEPTH, ARMS_ROOM, ARMS_WRIST, SWIVEL_FACE, 0.0])   # the scalars of VoxelCore.off_clear (draw_arm.cpp): S, the turn, dt, the constants, whether he has a head
func _off_clear_drawing(interp: bool, dt: float) -> void:
	var side := two_off()
	if not arm.has(side) or not swivel_on or not two_handed or torso.severed or giant_foe():
		off_turn_a = 0.0
		return
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	if up.parent_part == null or fo.parent_part != up or up.severed or fo.severed or up.hanging or fo.hanging or up.missing or fo.missing or fo.draw_turn != Transform3D() or up.draw_turn != Transform3D():
		off_turn_a = 0.0
		return
	var tu := up.get_global_transform_interpolated() if interp else up.global_transform
	var tf := fo.get_global_transform_interpolated() if interp else fo.global_transform
	var tt := torso.get_global_transform_interpolated() if interp else torso.global_transform
	tu.origin += up.draw_shift
	tf.origin += fo.draw_shift
	tt.origin += torso.draw_shift
	# (The search in one call of the C++ core, to the bit what follows here: VoxelCore.off_clear, docs/PERF_RESEARCH.md section 31.)
	var nc_d := Greedy.nc
	if nc_d != null and Greedy.draw_ok and grown == 1.0:
		var hd_ok: bool = head and not head.severed and not head.missing
		_draw_k[0] = S
		_draw_k[1] = off_turn_a
		_draw_k[2] = dt
		_draw_k[9] = 1.0 if hd_ok else 0.0
		var res: Array = nc_d.off_clear(tu, tf, tt, up.ca, fo.pa, hand_point, torso.half_ext, head.global_position if hd_ok else Vector3.ZERO, PackedVector3Array(_arm_drawn(two_side, interp)), up.draw_shift, fo.draw_shift, _draw_k)
		off_turn_a = res[0]
		if res.size() > 1:
			up.draw_turn = res[1]
			fo.draw_turn = res[2]
		return
	var s0: Vector3 = tu * up.ca
	var e0: Vector3 = tu * fo.pa
	var h0: Vector3 = tf * hand_point
	var v := h0 - s0
	var want := 0.0
	if v.length() > 0.05 * S:
		var a := v.normalized()
		var u := e0 - s0
		var tinv := tt.affine_inverse()
		var ext: Vector3 = torso.half_ext + Vector3.ONE * OFF_CLEAR * S
		var hd: Vector3 = head.global_position if head and not head.severed and not head.missing else s0 + Vector3(0, 0.3 * S, 0)
		# The guard arm as it is drawn (its own turn is worked out before this one).
		var guard: Array = _arm_drawn(two_side, interp)
		# (Up as his body has it: bent forward over a stroke across him, an elbow level in the
		# world stood up over his shoulder.)
		var up_b: Vector3 = tt.basis.y.normalized()
		# How deep the arm lies in him turned by c: the forearm, and the upper arm's lower half;
		# and how far into the guard arm (turned out of his chest it was drawn through the other
		# forearm, the two crossed before him at one height).
		var depth := func(c: float) -> float:
			var e1: Vector3 = s0 + Basis(a, c) * u
			var dsum := ARMS_DEPTH * _arms_sunk(s0, e1, h0, guard)
			for k in 5:
				var t := (float(k) + 0.5) / 5.0
				for q in [e1.lerp(h0, t), s0.lerp(e1, 0.5 + 0.5 * t)]:
					var l: Vector3 = tinv * (q as Vector3)
					var dx := ext.x - absf(l.x)
					var dy := ext.y - absf(l.y)
					var dz := ext.z - absf(l.z)
					if dx > 0.0 and dy > 0.0 and dz > 0.0:
						dsum += minf(dx, minf(dy, dz))
			# (Never up over his shoulder or across his face, whatever else it would clear.)
			if c != 0.0 and ((e1 - s0).dot(up_b) > 0.08 * S or minf(e1.distance_to(hd), ((e1 + h0) * 0.5).distance_to(hd)) < SWIVEL_FACE * S):
				dsum += 100.0
			return dsum
		# (The turn it has is kept unless another is better by more than a little: two turns near
		# even, one each side of his shoulder's height, and the drawn arm went to and fro between
		# them over the top. And no turn past one that stands the elbow up over his shoulder or
		# lays the arm across his face: the arm would be drawn going round to it that way.)
		var stay := OFF_STAY if dt > 0.0 else 0.0
		var best: float = depth.call(0.0) + stay * absf(off_turn_a)
		if best > 0.0:
			var shut := [false, false]
			var found := false
			for mag in [0.25, 0.5, 0.75, 1.0, 1.3]:
				for k in 2:
					if shut[k] or found:
						continue
					var c: float = mag if k == 0 else -mag
					var dd: float = depth.call(c)
					if dd >= 100.0:
						shut[k] = true
						continue
					dd += stay * absf(c - off_turn_a)
					if dd < best - 1e-4:
						best = dd
						want = c
						found = dd <= 0.0
		off_turn_a = want if dt <= 0.0 else lerp_angle(off_turn_a, want, minf(1.0, dt * 12.0))
		if absf(off_turn_a) < 0.001:
			return
		var turn := Basis(a, off_turn_a)
		for pt in [up, fo]:
			var q2: Vector3 = s0 - (pt as VoxelPart).draw_shift
			pt.draw_turn = Transform3D(Basis(), q2) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(), -q2) * (pt as VoxelPart).draw_turn
	else:
		off_turn_a = 0.0

## An arm as it is drawn now: [shoulder, elbow, fist], or [] with the arm cut, hanging or gone.
func _arm_drawn(side: String, interp: bool) -> Array:
	if not arm.has(side):
		return []
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	if up.parent_part == null or fo.parent_part != up or up.severed or fo.severed or up.hanging or fo.hanging or up.missing or fo.missing:
		return []
	var tu := up.draw_turn * (up.get_global_transform_interpolated() if interp else up.global_transform)
	var tf := fo.draw_turn * (fo.get_global_transform_interpolated() if interp else fo.global_transform)
	tu.origin += up.draw_shift
	tf.origin += fo.draw_shift
	return [tu * up.ca, tf * fo.ca, tf * hand_point]

## How far an arm drawn with its shoulder, elbow and fist at s, e, h lies sunk in the arm `other`
## ([shoulder, elbow, fist], or []): the two forearms and each forearm against the other's upper
## arm, as far as their middle lines are nearer than two arms' thickness lets them be (m). The
## wrists are left out: two fists on one haft lie side by side.
const ARMS_ROOM := 0.12    # of S: middle lines nearer than this, and one arm is drawn in the other
const ARMS_WRIST := 0.72   # of a forearm's length from its elbow: past this it is the wrist
const ARMS_DEPTH := 3.0    # what a metre sunk in the other arm costs the off arm's drawn turn, in metres sunk in his chest
const SWIVEL_ARMS := 30.0  # and the guard arm's, against its score (leaving it unturned costs SWIVEL_NONE)
func _arms_sunk(s: Vector3, e: Vector3, h: Vector3, other: Array) -> float:
	if other.size() < 3:
		return 0.0
	var os: Vector3 = other[0]
	var oe: Vector3 = other[1]
	var ow: Vector3 = oe.lerp(other[2], ARMS_WRIST)
	var w: Vector3 = e.lerp(h, ARMS_WRIST)
	var room := ARMS_ROOM * S
	var sunk := 0.0
	for pair in [[e, w, oe, ow], [e, w, os, oe], [s, e, oe, ow]]:
		var q := Geometry3D.get_closest_points_between_segments(pair[0], pair[1], pair[2], pair[3])
		sunk += maxf(0.0, room - (q[0] as Vector3).distance_to(q[1]))
	return sunk

## Both hands on one haft, the guard hand's arm is drawn turned about the line from its shoulder to
## its fist, as far as stands the forearm SWIVEL_BEND off the blade's line, the fist where it is
## and the elbow down and out to its own side: the wrist is seen bent, as a two-handed grip bends
## it, the grip below the fist clear of the forearm, and the other hand on the grip, not on the arm
## (user: they did not look as if they held the sword in both hands). The bodies hold the blade in
## line with the forearm (bent in the physics, the wrist shook at a guard and let the edge creep
## off the wheel's: test_arms); this is drawing only. A straight arm has nothing to turn.
const SWIVEL_BEND := 0.7   # rad: about 40 degrees, a two-handed grip's wrist
const SWIVEL_NONE := 2.0    # what leaving the arm unturned costs against a turn that is fit
const SWIVEL_FACE := 0.26   # no turned arm comes nearer his head than this (of S)
var swivel_a := 0.0        # the arm's turn about that line as drawn (eased)
var swivel_e = null        # the elbow as last drawn, from the shoulder (the turn keeps to it)
## What throwing the drawn elbow across to another turn costs, a metre of it (of S), and how fast
## the drawn turn goes round at most (rad/s): the two turns that bend the wrist were near even
## through a stroke, the drawn arm flipped from one to the other and back, half a turn and more in
## a stroke, the fist going round the grip (user video).
const SWIVEL_STICK := 2.0
const SWIVEL_RATE := 9.0
static var swivel_on := true   # (probes: off, to see the arm as the bodies hold it)
var _swivel_k := PackedFloat64Array([1.0, 0.0, 0.0, 0.0, 1.0, 0.0, SWIVEL_BEND, SWIVEL_NONE, SWIVEL_FACE, SWIVEL_ARMS, SWIVEL_STICK, SWIVEL_RATE, ARMS_ROOM, ARMS_WRIST])   # the scalars of VoxelCore.swivel (draw_arm.cpp)
func _swivel_drawing(interp: bool, dt: float) -> void:
	var side := two_side
	# (Not a giant's: his arm is long enough that the turn drew it a third of a metre off where it
	# is, and it struck a man where nothing was drawn, user. His is drawn as the bodies hold it.)
	if not arm.has(side) or not swivel_on or giant_foe():
		swivel_a = 0.0
		swivel_e = null
		return
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	var w = weapons[side]
	# (A limb cut, hanging or broken is drawn as it is: nothing turned.)
	if up.parent_part == null or fo.parent_part != up or up.severed or fo.severed or up.hanging or fo.hanging or up.missing or fo.missing or fo.draw_turn != Transform3D() or up.draw_turn != Transform3D():
		swivel_a = 0.0
		swivel_e = null
		return
	var ok: bool = two_handed and w != null and is_instance_valid(w) and not w.is_shield and not throwing[side]
	var tu := up.get_global_transform_interpolated() if interp else up.global_transform
	var tf := fo.get_global_transform_interpolated() if interp else fo.global_transform
	tu.origin += up.draw_shift
	tf.origin += fo.draw_shift
	# (The search in one call of the C++ core, to the bit what follows here: VoxelCore.swivel, docs/PERF_RESEARCH.md section 31.)
	var nc_d := Greedy.nc
	if nc_d != null and Greedy.draw_ok and grown == 1.0:
		var tw_n := Transform3D.IDENTITY
		var other_n := PackedVector3Array()
		var head_n := Vector3.ZERO
		var head_ok := false
		if ok:
			tw_n = (w as Weapon).get_global_transform_interpolated() if interp else (w as Weapon).global_transform
			other_n = PackedVector3Array(_arm_drawn(two_off(), interp))
			head_ok = head and not head.severed and not head.missing
			if head_ok:
				head_n = head.global_position
		_swivel_k[0] = S
		_swivel_k[1] = swivel_a
		_swivel_k[2] = dt
		_swivel_k[3] = 1.0 if ok else 0.0
		_swivel_k[4] = -1.0 if side == "R" else 1.0
		_swivel_k[5] = 1.0 if head_ok else 0.0
		var res: Array = nc_d.swivel(tu, tf, tw_n, torso.global_transform, up.ca, fo.pa, hand_point, torso.half_ext, head_n, other_n, up.draw_shift, fo.draw_shift, swivel_e, _swivel_k)
		swivel_a = res[0]
		swivel_e = res[1]
		if res.size() > 2:
			up.draw_turn = res[2]
			fo.draw_turn = res[3]
		return
	var s0: Vector3 = tu * up.ca
	var e0: Vector3 = tu * fo.pa
	var h0: Vector3 = tf * hand_point
	var v := h0 - s0
	var u := e0 - s0
	var want := 0.0
	if ok and v.length() > 0.05 * S:
		var a := v.normalized()
		var u_perp := u - a * u.dot(a)
		var tw: Transform3D = (w as Weapon).get_global_transform_interpolated() if interp else (w as Weapon).global_transform
		var b: Vector3 = (tw.basis * Vector3.UP).normalized()
		var l2 := (h0 - e0).length()
		# The forearm turned by p about the line: its cosine to the blade is (A - B cos p - C sin p) / l2.
		var big_a := (v - a * u.dot(a)).dot(b)
		var big_b := u_perp.dot(b)
		var big_c := a.cross(u_perp).dot(b)
		var r := sqrt(big_b * big_b + big_c * big_c)
		if u_perp.length() > 0.01 * S and r > 1e-5 and l2 > 1e-4:
			var psi := atan2(big_c, big_b)
			var k := big_a - l2 * cos(SWIVEL_BEND)
			var cands: Array = [psi]
			if k < r:
				var d := acos(clampf(k / r, -1.0, 1.0))
				cands = [psi + d, psi - d]
			# The one with the elbow lower and further out to its own side; never into the chest,
			# up over the shoulder, or across his face. When neither turn will do, none: the arm as
			# the bodies hold it (the blade swung across to his other side, the turn that bent the
			# wrist lifted the elbow in front of his face).
			var out_x: Vector3 = torso.global_transform.basis.x.normalized() * (-1.0 if side == "R" else 1.0)
			var tinv := torso.global_transform.affine_inverse()
			var hd: Vector3 = head.global_position if head and not head.severed and not head.missing else s0 + Vector3(0, 0.3 * S, 0)
			var best := -INF
			cands.append(0.0)
			# (The other arm, as the bodies hold it: its own drawn turn comes after this one.)
			var other: Array = _arm_drawn(two_off(), interp)
			for c in cands:
				var e1: Vector3 = s0 + Basis(a, float(c)) * u
				var sc: float = -e1.y + 0.5 * (e1 - s0).dot(out_x) - SWIVEL_ARMS * _arms_sunk(s0, e1, h0, other) / S
				if float(c) == 0.0:
					sc -= SWIVEL_NONE
				else:
					var le: Vector3 = tinv * e1
					if absf(le.x) < torso.half_ext.x + 0.03 * S and absf(le.y) < torso.half_ext.y and absf(le.z) < torso.half_ext.z + 0.03 * S:
						sc -= 10.0
					if (e1 - s0).dot(torso.global_transform.basis.y.normalized()) > 0.08 * S:
						sc -= 10.0
					var near_face := minf(e1.distance_to(hd), minf(((s0 + e1) * 0.5).distance_to(hd), ((e1 + h0) * 0.5).distance_to(hd)))
					if near_face < SWIVEL_FACE * S:
						sc -= 10.0
				if swivel_e is Vector3 and dt > 0.0:
					sc -= SWIVEL_STICK * (e1 - s0).distance_to(swivel_e) / S
				if sc > best:
					best = sc
					want = wrapf(float(c), -PI, PI)
	if dt <= 0.0:
		swivel_a = want
	else:
		var step := angle_difference(swivel_a, want) * minf(1.0, dt * 12.0)
		swivel_a = wrapf(swivel_a + clampf(step, -SWIVEL_RATE * dt, SWIVEL_RATE * dt), -PI, PI)
	swivel_e = Basis(v.normalized(), swivel_a) * u if v.length() > 0.05 * S else null
	if absf(swivel_a) < 0.001 or v.length() < 0.05 * S:
		return
	var turn := Basis(v.normalized(), swivel_a)
	for pt in [up, fo]:
		# Turned about the shoulder as drawn (s0): about the point its seat's shift came from, the
		# shift left as it was (a part is drawn turned, then shifted), so what seats the limb on
		# the body, and the weapon on the hand, stays as it was (test_seating).
		var q: Vector3 = s0 - (pt as VoxelPart).draw_shift
		pt.draw_turn = Transform3D(Basis(), q) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(), -q) * (pt as VoxelPart).draw_turn

## A part of a man drawn fine (one of the three builds, or his head), or of a giant's body (his
## skin a man's too: FineBody.GIANTS); not a giant's own head, nor a beast's.
static func _fine_man(p: VoxelPart) -> bool:
	if p.fine.is_empty():
		return false
	if p.fine.has("body"):
		var bn := String(p.fine.get("build", ""))
		return FineBody.is_man(bn)
	return String(p.fine.get("giant", "")) == "" or String(p.fine.get("giant", "")).begins_with("wizard_")

## Whether every part of him is a fine man's (_fine_man), kept while each part's fine record is the very one it was: such a man has no joint cap to draw,
## and _draw_joint_caps asked it of each part and its parent every frame (a part's record is made once and its build never written again: FineBody, FineHead).
var _fine_all := false
var _fine_all_of: Array = []
func _all_fine_men() -> bool:
	var n := parts.size()
	var same := _fine_all_of.size() == n
	if same:
		for i in n:
			if not is_same(_fine_all_of[i], parts[i].fine):
				same = false
				break
	if not same:
		_fine_all_of.resize(n)
		_fine_all = true
		for i in n:
			_fine_all_of[i] = parts[i].fine
			if not _fine_man(parts[i]):
				_fine_all = false
	return _fine_all

func _draw_joint_caps(interp := true) -> void:
	# (Every part a fine man's: each cap the lines below would hide is hidden, none is drawn. A part's parent is a part of his own, so both are fine.)
	if _all_fine_men():
		if not joint_caps.is_empty():
			for p: VoxelPart in parts:
				var cap_f: MeshInstance3D = joint_caps.get(p)
				if cap_f:
					cap_f.visible = false
		return
	for p: VoxelPart in parts:
		var par: VoxelPart = p.parent_part
		var cap: MeshInstance3D = joint_caps.get(p)
		var show := par != null and p.joint != null and not p.severed and not p.hanging and not p.missing and not par.severed and not par.missing and p.prosthetic == "" and p.alive_count > 0
		# (Not on a man drawn fine, FineBody and FineHead: his skin closes over the joint itself, and
		# a plain block of one colour stood out of it. User: a strange block under the chin.)
		if show and _fine_man(p) and _fine_man(par):
			show = false
		if not show:
			if cap:
				cap.visible = false
			continue
		if cap == null:
			cap = MeshInstance3D.new()
			cap.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			cap.mesh = BoxMesh.new()
			var mat := StandardMaterial3D.new()
			mat.albedo_color = _body_color(p).srgb_to_linear()   # (the voxels' colours are sRGB)
			mat.roughness = 0.9
			cap.material_override = mat
			add_child(cap)
			joint_caps[p] = cap
		cap.visible = true
		var tc := p.get_global_transform_interpolated() if interp else p.global_transform
		var tp := par.get_global_transform_interpolated() if interp else par.global_transform
		# (As they are drawn: a limb below a broken bone turned with the piece past the break.)
		tc = p.draw_turn * tc
		tp = par.draw_turn * tp * par.bend_of(p.pa)
		var pivot: Vector3 = tc * p.ca + p.draw_shift
		# Turned halfway between the two parts, a shade smaller than the limb: it fills the inner
		# part of the wedge and shows little past either block (turned with one of them, a
		# block the limb's full size stood out of the other: user screenshot).
		var hx := p.half_ext.x * 0.88
		var hz := p.half_ext.z * 0.88
		var b := Basis(tp.basis.get_rotation_quaternion().slerp(tc.basis.get_rotation_quaternion(), 0.5))
		var mid := pivot
		var hy := minf(hx, hz)
		if p == arm.R.upper or p == arm.L.upper:
			b = tc.basis.orthonormalized()
			# The deltoid: from a little inside the arm's top, on along the arm's line to just
			# inside the chest, where that line enters it. Where the line misses the chest (the
			# arm hanging, or raised up or back past the shoulder) the cap stays inside the arm.
			var tb := tp.basis.orthonormalized()
			var along: Vector3 = tb.inverse() * b.y
			var inward := -signf(p.pa.x)
			var run := 0.0
			if along.x * inward > 0.05:
				var t := (-inward * (par.half_ext.x - 0.03 * S) - p.pa.x) / along.x
				var at: Vector3 = p.pa + along * t
				if t > 0.0 and t < 0.2 * S and absf(at.y) < par.half_ext.y - 0.01 and absf(at.z) < par.half_ext.z - 0.01:
					run = t
			hx = p.half_ext.x * 0.96
			hz = p.half_ext.z * 0.96
			hy = (run + hx * 0.6) * 0.5
			mid = pivot + b.y * (run - hx * 0.6) * 0.5
		cap.global_transform = Transform3D(b.scaled_local(Vector3(hx, hy, hz)), mid)

## The colour most of a part is (its skin, or the cloth or leather over it), for its joint cap.
static func _body_color(p: VoxelPart) -> Color:
	var count := {}
	var best = null
	for i in p.colors.size():
		if i < p.alive.size() and p.alive[i] == 0:
			continue
		var k := p.colors[i].to_rgba32() & 0xF0F0F0F0
		count[k] = int(count.get(k, 0)) + 1
		if best == null or count[k] > count[best]:
			best = k
	return Color.hex(best) if best != null else Color(0.8, 0.6, 0.45)

## The per-side fields VoxelCore.arm_free and arm_armed read and write, in the order they know them (dictionaries are handed over as they are, not copied: made once,
## since none of them is ever put in another's place), and the step's scalars for it.
var _arm_refs: Array = []
var _arm_kept := false   # the arm just driven was kept out of his body as well, in the same call of the core (control asks before it does that itself)
var _arm_f := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])   # the step's scalars for VoxelCore.arm_free and arm_armed (_arm_fill; a blade's own 46 to 59, a thrust's 67 to 72, both hands' 73 to 97)
var _arm_k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])   # the step's scalars for VoxelCore.arm_plain, arm_elbow and arm_blade, in the order they read them
var _off_k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])   # the step's scalars for VoxelCore.arm_off_two
## The step's scalars for VoxelCore.arm_free and arm_armed, in the order they read them (extension/src/arm_drive.cpp), and the fields they keep.
func _arm_fill(side: String, inp: Dictionary, w: Weapon, upper: VoxelPart, fore: VoxelPart, af: float, af_now: float, power: bool, stam_f: float, blood_f: float, dt: float, on_f: bool, rec_f: Array, b_f: Array, keep_dt: float) -> void:
	if _arm_refs.is_empty():
		_arm_refs = [jab_t, jab_next, fist_home, throwing, thrust_amt, throw_pose, throw_hold, throw_loose, hand_input, swing_reach, mark_was, fist_swing, wedged, thrust_aim, thrust_ext,
			thrust_line, hand_lead, lead_vel, handling, target_vel, prev_target, mark_eased, arm_strain, swing_hold,
			aim_q, aim_w, aim_tw, chop_mem, stroke_dir, stroke_idle, spear_true, elbow_prev, pane_prev, behind_t, elbow_face]
	_arm_f[0] = S
	_arm_f[1] = MS
	_arm_f[2] = af
	_arm_f[3] = af_now
	_arm_f[4] = stam_f
	_arm_f[5] = blood_f
	_arm_f[6] = dt
	_arm_f[7] = gravity
	_arm_f[8] = body_mass
	_arm_f[9] = arm_str(w)
	_arm_f[10] = 1.0 if side == "L" else 0.0
	_arm_f[11] = 1.0 if power else 0.0
	_arm_f[12] = 1.0 if enraged else 0.0
	_arm_f[13] = 1.0 if on_ground else 0.0
	_arm_f[14] = daze_t
	_arm_f[15] = 1.0 if w else 0.0
	_arm_f[16] = w.mass if w else 0.0
	_arm_f[17] = upper.nominal_mass
	_arm_f[18] = fore.nominal_mass
	_arm_f[19] = b_f[0]
	_arm_f[20] = b_f[1]
	_arm_f[21] = b_f[2]
	_arm_f[22] = 1.0 if rec_f[1] else 0.0
	_arm_f[23] = UPPER_LEN * S
	_arm_f[24] = LIMB_PLATE
	_arm_f[25] = 1.0 if on_f else 0.0
	_arm_f[26] = 1.0 if rec_f[3] else 0.0
	_arm_f[27] = float(inp.get("thrust", 0.0) if side == two_side else inp.get("offThrust", 0.0))
	_arm_f[28] = stamina
	_arm_f[29] = concussion
	_arm_f[30] = 1.0 if player else 0.0
	_arm_f[31] = time
	_arm_f[32] = slot
	_arm_f[33] = 1.0 if inp.get("jabR" if side == "R" else "jabL", false) else 0.0
	_arm_f[34] = float(inp.get("charging", 0.0))
	_arm_f[35] = float(w.stats.get("inertia", 0.0)) if w else 0.0
	_arm_f[36] = 1.0 if w != null and weapon_joints[side] != null and is_instance_valid(weapon_joints[side]) else 0.0
	_arm_f[37] = arm_reach
	_arm_f[38] = 1.0 if fixed_hand[side] else 0.0
	_arm_f[39] = fore.pro_level
	_arm_f[40] = 1.0 if torso.severed else 0.0
	_arm_f[41] = 1.0 if head.severed else 0.0
	_arm_f[42] = 1.0 if state == "stand" else 0.0
	_arm_f[43] = 1.0 if w != null and fights_down() else 0.0
	_arm_f[44] = jab_twist_was
	_arm_f[45] = float(w.reach) if w else 0.0
	_arm_f[55] = 1.0 if elbow_low_on else 0.0
	# (A thrust along the blade's line: how the player's mouse drives it in depth, and the crosshair its line is laid on. Read only for such a step.)
	if _arm_f[27] > 0.5:
		_arm_f[67] = 1.0 if inp.get("depthOn", false) else 0.0
		_arm_f[68] = float(inp.get("depth", 0.0))
		var aim_at = inp.get("aimAt")
		if aim_at is Vector3:
			_arm_f[69] = 1.0
			_arm_f[70] = aim_at.x
			_arm_f[71] = aim_at.y
			_arm_f[72] = aim_at.z
		else:
			_arm_f[69] = 0.0
	# (The arm kept out of his body after its drive, in the same call: what _keep_hand_front and _keep_elbow_low ask of him before they push.)
	_arm_f[64] = keep_dt
	if keep_dt >= 0.0:
		var upright: bool = (state == "stand" and stagger <= 0.35) or state == "rising"
		var pinned: bool = pinned_arm == side and is_instance_valid(grabbed_by)
		_arm_f[60] = 1.0 if upright else 0.0
		_arm_f[61] = 1.0 if pinned else 0.0
		_arm_f[62] = 1.0 if upright and not pinned and _beast_has_me() else 0.0
		_arm_f[63] = 1.0 if alive and not limp else 0.0
		_arm_f[65] = 1.0 if upper.joint != null else 0.0
		_arm_f[66] = 1.0 if fore.joint != null else 0.0

## A blade's arm in a plain step (one hand on it, its joint whole and the fist firm, no throw, nothing reached for; a thrust along the blade's line is one), whole,
## in one call of the C++ core (VoxelCore.arm_armed: the hand's mark, the turn the weapon is asked, the elbow, the swing read and the elbow set for it, the
## drive from the forearm on), to the bit what _drive_arm's own lines do for such a step; what is left here is the little that is a field of his own
## (low_hand, a thrust's lean, the off hand's place, the haft's memory) and _free_wedged. False, having changed nothing, where the step is not a plain one: _drive_arm's own
## lines go on then. (What _drive_arm has seen to before it asks is where it asks; tests/test_native.gd holds the two ways to the same bits.)
func _drive_blade_plain(side: String, inp: Dictionary, w: Weapon, upper: VoxelPart, fore: VoxelPart, e_was, af: float, af_now: float, power: bool, stam_f: float, blood_f: float, t_pos: Vector3, t_rot: Quaternion, yaw_q: Quaternion, dt: float, keep_dt := -1.0) -> bool:
	var wj = weapon_joints[side]
	if wj == null or not is_instance_valid(wj) or (wj as Node).has_meta("grip_now") or float(throw_hold[side]) > 0.0 or throw_loose[side]:
		return false
	# (No bow, and a wrist to turn it by: has_wrist's own askings, the design read once.)
	var ds: Dictionary = w.design
	if w.is_shield or ds.has("shoots") or ds.get("chain") != null:
		return false
	var nc := Greedy.nc
	if nc == null:
		return false
	# (The trunk as it is drawn, where he wears armour and is on his feet: his arm is kept out of that; else out of the trunk's box.)
	var sc = _trunk_sculpt(side)
	var on: bool = sc != null
	var rec: Array = _arm_rec(side) if on else _NO_REC
	_arm_fill(side, inp, w, upper, fore, af, af_now, power, stam_f, blood_f, dt, on, rec, _plate_band_now() if on else _NO_BAND, keep_dt)
	var spear := is_spear(w)
	_arm_f[46] = 1.0 if spear else 0.0
	_arm_f[47] = 0.0
	if spear:
		var lk = inp.get("look")
		if lk is Dictionary:
			_arm_f[47] = 1.0
			_arm_f[48] = float(lk.get("pitch", 0.0))
			_arm_f[49] = float(lk.yaw)
	_arm_f[50] = ground_level
	_arm_f[51] = float(inp.get("twist" if side == two_side else "offTwist", 0.0))
	var leads: bool = is_bot and not spear and w.bites()
	_arm_f[52] = 1.0 if leads else 0.0
	_arm_f[53] = w.edge_side() if leads else 0.0
	_arm_f[54] = 1.0 if inp.get("power", false) else 0.0
	_arm_f[56] = 1.0 if e_was != null else 0.0
	_arm_f[57] = FORE_LEN * S
	_arm_f[58] = 1.0 if w.welded else 0.0
	_arm_f[59] = 1.0 if w.holder == self else 0.0
	# (Both hands on the weapon: the other hand's place and shoulder, the grip's two ends, the haft drive's memory, and the other arm's bones, for the core's own work of the front hand and the haft.)
	if two_handed and side == two_side:
		_arm_f[73] = 1.0
		_arm_f[74] = 1.0 if weapon_joints[two_off()] else 0.0
		_arm_f[75] = 1.0 if two_gap != null else 0.0
		if two_gap != null:
			_arm_f[76] = (two_gap as Vector3).x
			_arm_f[77] = (two_gap as Vector3).y
			_arm_f[78] = (two_gap as Vector3).z
		var grip_diff: Vector3 = w.grip_off - w.grip_main
		_arm_f[79] = grip_diff.x
		_arm_f[80] = grip_diff.y
		_arm_f[81] = grip_diff.z
		var sh_off: Vector3 = shoulder[two_off()]
		_arm_f[82] = sh_off.x
		_arm_f[83] = sh_off.y
		_arm_f[84] = sh_off.z
		_arm_f[89] = haft_i.x
		_arm_f[90] = haft_i.y
		_arm_f[91] = haft_i.z
		_arm_f[92] = haft_lp.x
		_arm_f[93] = haft_lp.y
		_arm_f[94] = haft_lp.z
		_arm_f[95] = haft_raw.x
		_arm_f[96] = haft_raw.y
		_arm_f[97] = haft_raw.z
		if _arm_refs.size() < 37:
			_arm_refs.resize(37)
		_arm_refs[35] = arm[two_off()].upper
		_arm_refs[36] = arm[two_off()].fore
	else:
		_arm_f[73] = 0.0
	# (hold_q and grip_q for a weapon that is no bow, which this one is not: asked above.)
	var res: Array = nc.arm_armed(upper, fore, torso, head, w, fore.joint if fore.joint is Generic6DOFJoint3D else null, inp.get("main" if side == two_side else "off", {"x": 0.1 if side == "R" else -0.35, "y": 0.1}),
			(e_was as Vector3) if e_was != null else Vector3.ZERO, MIRROR_GRIP_Q if side == "L" and two_side == "L" else GRIP_Q, GRIP_Q, t_pos, t_rot, yaw_q, shoulder[side], hand_point, torso.half_ext, head.half_ext,
			sc if on else _NO_SCULPT, rec[0], rec[2], _arm_refs, side, upper.half_ext, upper.pa, upper.ca, fore.pa, fore.ca, _arm_f)
	if res.is_empty():
		return false
	_arm_kept = keep_dt >= 0.0
	low_hand = maxf(low_hand, res[1])
	if float(res[2]) >= 0.0:   # (a thrust along the blade's line: the body leans into a level stab)
		thrust_lean = maxf(thrust_lean, res[2])
	if res.size() > 3:
		# (Both hands on the weapon: the off hand's place and the haft drive's memory, as the core has worked them out.)
		var fl: int = res[3]
		if fl & 1:
			two_main = res[5]
			two_gap = (res[6] as Vector3) if fl & 4 else null
		if fl & 2:
			two_front = res[4]
		haft_i = res[7]
		haft_lp = res[8]
		haft_raw = res[9]
	elif side == two_side:
		if two_gap != null:
			two_front = (res[0] as Vector3) + (two_gap as Vector3)
			two_front += _out_front(two_front)
		haft_i = Vector3.ZERO
		haft_lp = Vector3.ZERO
		haft_raw = Vector3.ZERO
	_free_wedged(side, w, dt)
	return true

func _drive_arm(side: String, inp: Dictionary, live: bool, power: bool, stam_f: float, blood_f: float, t_pos: Vector3, t_rot: Quaternion, yaw_q: Quaternion, dt: float, keep_dt := -1.0) -> void:
	var a: Dictionary = arm[side]
	var upper: VoxelPart = a.upper
	var fore: VoxelPart = a.fore
	var e_was = elbow_prev[side]   # last step's elbow line, only while a weapon arm drives on
	elbow_prev[side] = null
	fist_swing[side] = maxf(0.0, float(fist_swing[side]) - dt)
	if upper.severed or fore.severed or upper.hanging or fore.hanging or not live:
		if not live and fore.has_meta("elbow_set"):
			_hold_elbow(side, 0.0, false, dt)
		# A stump is held in to the side, weakly: left to itself it flapped about with every
		# turn of the body.
		if live and fore.severed and not upper.severed and not upper.hanging:
			motor_rel(upper, torso, Quaternion.IDENTITY, 5.0, 25.0 * MS * S, dt, 0.5)
		return
	# A bone of the arm broken through: nothing drives it, the muscle only holds it loosely to
	# him (the upper arm in to his side while it is whole, the forearm hanging from the elbow as
	# it will): it flops as he moves, and still knocks against him rather than through him.
	if arm_broken(side) or fore.has_meta(&"ord_tide_elbow"):
		if fore.has_meta("elbow_set"):
			_hold_elbow(side, 0.0, false, dt)
		if not upper.fractured:
			motor_rel(upper, torso, Quaternion.IDENTITY, 4.0, 30.0 * MS * S, dt, 0.5)
		else:
			motor_rel(upper, torso, Quaternion.IDENTITY, 1.5, 6.0 * MS * S, dt, 0.5)
		if not fore.fractured:
			motor_rel(fore, upper, Quaternion.IDENTITY, 2.0, 8.0 * MS * S, dt, 0.5)
		return
	var af := pow(minf(upper.function(), fore.function()), 0.6) * cord_arms   # (arm_func(side): neither part is off him here)
	# An arm that carries more than it can works as a weaker one: what the weapon asks of it over what it carries (CARRY_MOMENT) takes from its function, and from the strength it is told.
	var arm_carry := arm_burden(side)
	af *= arm_carry
	# The arm's function, again below, is the same this step (unless a frost on it is thawing:
	# that is read off the clock).
	var af_now := af if upper.frozen_until <= 0.0 and fore.frozen_until <= 0.0 else -1.0
	if fore.flinch_t > 0.0 or upper.flinch_t > 0.0:
		af *= 0.6
	if arm_slack_t > 0.0:
		af *= _slack_k()   # (pushed: the arms go slack and trail the trunk)
	# Caught by that arm: it cannot swing until it is wrenched free.
	if pinned_arm == side and is_instance_valid(grabbed_by):
		af *= 0.12
	if side == two_off() and two_handed and not (off_goal != null and is_bow(weapons[two_side])):
		# (The hand on the haft below the guard hand, in one call of the C++ core, to the bit what follows here: VoxelCore.arm_off_two, docs/PERF_RESEARCH.md section 29.)
		var nc_off := Greedy.nc
		if nc_off != null and Greedy.arm_drive_ok and grown == 1.0 and Greedy.two_ok:
			var w_o: Weapon = weapons[two_side]
			_off_k[0] = S
			_off_k[1] = MS
			_off_k[2] = af
			_off_k[3] = dt
			_off_k[4] = gravity
			_off_k[5] = 1.0 if on_ground else 0.0
			_off_k[6] = stam_f
			_off_k[7] = blood_f
			_off_k[8] = 1.0 if side == "L" else 0.0
			_off_k[9] = UPPER_LEN * S
			_off_k[10] = FORE_LEN * S
			_off_k[11] = upper.nominal_mass
			_off_k[12] = fore.nominal_mass
			_off_k[13] = 1.0 if two_front != null else 0.0
			_off_k[14] = w_o.mass if w_o else 0.0
			_off_k[15] = 1.0 if w_o else 0.0
			nc_off.arm_off_two(upper, fore, torso, hand_point, (two_front as Vector3) if two_front != null else Vector3.ZERO, t_pos, t_rot, shoulder[side], torso.half_ext, _off_k)
			return
		var hand_l := hand_world(side)
		var sh_l = t_pos + t_rot * shoulder[side]
		var sx_l := 1.0 if side == "L" else -1.0   # (its own side: the left +x)
		# The off arm bends at an elbow as the main one does, the elbow out to its own side, down
		# and a little back of the line from shoulder to hand (never up over it nor in across the
		# chest), and the upper arm is rolled so the hinge bends toward the hand: pointed straight
		# at its hand with the roll left to drift, the elbow turned up over the shoulder and
		# jammed in a slow circle with a heavy haft, a chicken wing (user; a probe of circles,
		# eights and side-to-side with the zweihander and the warhammer).
		var to_h: Vector3 = hand_l - sh_l
		var dist_h := maxf(0.05, to_h.length())
		var line: Vector3 = to_h / dist_h
		if S >= 1.6:
			# A giant's off arm keeps the old drive, pointed at its hand with the upper arm pushed
			# down. Its bot sends both hands to a mark out of reach (a blow held over a small
			# man) and the arm goes straight; the drive below, and every variant of it measured
			# (its push down faded in as the arm straightens, the bot bringing the blow lower,
			# the roll weak, strong, kneed, reacted or gated), left it locked straight on 1-3
			# seeds of 8 with the hammer's head at the man's height half a metre short, and the
			# cyclops of the giants test never landed; pointed and pushed down it lands 8 of 8.
			pd_axis(upper, Vector3(0, -1, 0), (line + Vector3(0, -0.3, 0)).normalized(), 10.0, 0.8, 50.0 * af * MS * S, dt)
			pd_axis(fore, Vector3(0, -1, 0), line, 8.0, 0.8, 30.0 * af * MS * S, dt)
		else:
			var lu_l := UPPER_LEN * S
			var lf_l := FORE_LEN * S
			var cos_a := clampf((lu_l * lu_l + dist_h * dist_h - lf_l * lf_l) / (2.0 * lu_l * dist_h), -1.0, 1.0)
			var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
			var elbow_dir_l := Vector3.ZERO
			var elbow_l := Vector3.ZERO
			# Out, down and a little back; where that elbow would sit in the chest (the hand
			# across the body, the haft held in front), down and forward instead: an elbow aimed
			# into the chest was shoved up over the shoulder by it.
			for pref_l in [Vector3(0.5 * sx_l, -0.7, -0.4), Vector3(0.25 * sx_l, -0.65, 0.75)]:
				var pref: Vector3 = t_rot * (pref_l as Vector3).normalized()
				var perp: Vector3 = pref - line * pref.dot(line)
				if perp.length_squared() < 1e-4:
					perp = t_rot * Vector3(sx_l, 0, 0)
				perp = perp.normalized()
				elbow_dir_l = _elbow_dir(side, t_rot.inverse() * (line * cos_a + perp * sin_a), lu_l, t_rot)
				elbow_l = sh_l + elbow_dir_l * lu_l
				var in_chest: Vector3 = t_rot.inverse() * (elbow_l - t_pos)
				var th_l: Vector3 = torso.half_ext * grown
				if not (absf(in_chest.x) < th_l.x + 0.06 * S and absf(in_chest.y) < th_l.y + 0.02 * S and in_chest.z < th_l.z + 0.06 * S):
					break
			# Driven as hard as the main arm's (at a fifth of it the pull on the haft folded the
			# elbow up over the shoulder), firm while the hands move slowly or hold (a guard, a
			# slow circle: where the elbow stood up), giving way in a fast stroke, where the off
			# arm has to follow the haft and a firm one pulled the blade off the mouse.
			# Driven as hard as the main arm's (at a fifth of it the pull on the haft folded the elbow
			# up over the shoulder), firm while the hands move slowly or hold (a guard, a slow circle:
			# where the elbow stood up), giving way in a fast stroke, where the off arm has to follow
			# the haft and a firm one pulled the blade off the mouse. A giant's bot, whose hands go
			# to a mark out of reach in a blow held over a small man, brings the blow lower itself
			# while the hammer's head is above him (bot.gd): with this drive alone it held the arm
			# straight and the head at the man's height half a metre short, and never landed.
			var spd_l: float = (fore.velocity_at(hand_l) - torso.linear_velocity).length() / S
			var calm := clampf(1.3 - spd_l / 3.0, 0.3, 1.0)
			# As the arm straightens the routed elbow comes onto the line to the hand and the drive
			# has nothing left to bend the arm with; the old push down on the upper arm comes in
			# then (none at a bend of 24 degrees or more, all at straight). A giant's off arm
			# stretched to a mark out of reach (a blow held over a small man) stayed locked straight
			# without it, the hammer's head at the man's height half a metre short, and the cyclops
			# of the giants test never landed; pushed down, the arm bends, the haft tilts and the
			# head comes down on him, as it did before the routing.
			var straight := clampf(1.0 - sin_a / 0.4, 0.0, 1.0)
			pd_axis(upper, Vector3(0, -1, 0), (elbow_dir_l + Vector3(0, -0.3, 0) * straight).normalized(), 12.0, 0.9, 120.0 * calm * af * MS * S, dt)
			var fore_dir_l: Vector3 = (hand_l - elbow_l).normalized()
			pd_axis(fore, Vector3(0, -1, 0), fore_dir_l, 10.0, 0.8, 50.0 * calm * af * MS * S, dt)
			# The elbow is a hinge that bends the forearm toward the upper arm's front: the upper
			# arm is rolled so that its front is the way the forearm has to bend to reach the
			# hand, else the hinge's plane is wherever the roll drifted and the elbow ends up over
			# the shoulder or in the chest however the two bones are pointed.
			_twist_to(upper, fore_dir_l, 14.0 * MS, 1.4 * MS, 90.0 * calm * MS, dt)
		# It bears its own weight and its half of the weapon's (the other arm held it all up, and a
		# raised blade sank and crept while the mouse stood still).
		var m_arm := (fore.nominal_mass + upper.nominal_mass * 0.5)
		var w_two: Weapon = weapons[two_side]
		var m_bear: float = m_arm + (w_two.mass * 0.5 if w_two and two_front != null else 0.0)
		fore.apply_impulse(Vector3(0, m_bear * gravity * minf(1.0, af * 1.2) * dt, 0), hand_l - fore.global_position)
		if not on_ground:
			torso.apply_central_impulse(Vector3(0, -m_bear * gravity * minf(1.0, af * 1.2) * dt, 0))
		# The off hand works too: it carries its end of the haft to where the swing wants it (the
		# front hand's place), as hard as an arm can, instead of hanging on as dead weight for the
		# other arm to haul round (the blade lagged a stroke behind the mouse and drifted).
		if two_front != null and w_two:
			var vel_l := fore.velocity_at(hand_l) - torso.linear_velocity
			var m_l: float = m_arm + w_two.mass * 0.5
			var wn_l := 22.0
			var J_l := PD.clamp_len((((two_front as Vector3) - hand_l) * wn_l * wn_l - vel_l * 2.0 * 0.9 * wn_l) * m_l * dt, 700.0 * af * stam_f * blood_f * MS * dt)
			fore.apply_impulse(J_l, hand_l - fore.global_position)
			torso.apply_central_impulse(-J_l * (0.5 if on_ground else 1.0))
		return
	var w: Weapon = weapons[side]
	power_now = power
	hand_on_head[side] = w == null and state == "stand" and (inp.get("main" if side == two_side else "off", {}) as Dictionary).has("on_head")
	# The normal blade drives keep the weapon ahead of the shoulders.
	# Only the caught wand takes the outside path, up to the swap or thaw.
	var cold_arm: bool = w != null and state == "stand" and has_meta(&"cold_twist") and side == get_meta(&"cold_twist").side
	# (A plain step's arm in the C++ core, to the bit what follows to this function's end, docs/PERF_RESEARCH.md section 20: a shield's or an empty
	# hand's whole, in one call (VoxelCore.arm_free); a blade's as far as it has been moved there (_drive_blade_plain). Either answers false, having
	# changed nothing, where the step is not a plain one after all (a punch, a throw, a hand caught behind the back...), and the script's own drive
	# goes on from here. With `keep_dt` given (control: the time since the arm was last kept out of his body) the core keeps it out as well, after the
	# drive, and says so in _arm_kept.)
	var weighted: bool = has_meta(&"ar_bigfoot_arm") and side == get_meta(&"ar_bigfoot_arm").side
	if Greedy.arm_drive_ok and grown == 1.0 and not weighted and not cold_arm and not crawling and held_item == null and throw_anim == null and shove_t <= 0.0 \
			and reach[side] == null and off_goal == null and grip_wait <= 0.0:
		if w != null and not w.is_shield:
			if (not two_handed or (side == two_side and Greedy.two_ok)) and _drive_blade_plain(side, inp, w, upper, fore, e_was, af, af_now, power, stam_f, blood_f, t_pos, t_rot, yaw_q, dt, keep_dt):
				return
		elif not two_handed and (w != null or state != "stand" or not ((inp.get("jabAt") is Vector3) or (inp.get("grabAt") is Vector3 and inp.get("grab", false)) \
				or hand_on_head[side])):
			var nc_f := Greedy.nc
			if nc_f != null:
				var sc_f = _trunk_sculpt(side)
				var on_f: bool = sc_f != null
				var rec_f: Array = _arm_rec(side) if on_f else _NO_REC
				_arm_fill(side, inp, w, upper, fore, af, af_now, power, stam_f, blood_f, dt, on_f, rec_f, _plate_band_now() if on_f else _NO_BAND, keep_dt)
				if nc_f.arm_free(upper, fore, torso, head, w, inp.get("main" if side == two_side else "off", {"x": 0.1 if side == "R" else -0.35, "y": 0.1}), t_pos, t_rot, yaw_q, shoulder[side], hand_point, torso.half_ext, head.half_ext,
						sc_f if on_f else _NO_SCULPT, rec_f[0], rec_f[2], _arm_refs, side, upper.half_ext, upper.pa, upper.ca, fore.pa, fore.ca, _arm_f):
					_arm_kept = keep_dt >= 0.0
					return
	# (Down with his legs gone he still fights from the ground, with less behind it: fights_down.)
	var ground := w != null and fights_down()
	var strength := af * stam_f * blood_f * (1.45 if power else 1.0) * (1.6 if two_handed else 1.0) * (1.0 if state == "stand" else (0.75 if ground else 0.3)) * (1.35 if enraged else 1.0) * (1.0 - 0.6 * minf(1.0, daze_t / 0.3))
	# A thrust is made with the whole body: the arm drives harder along the line and the body
	# lunges after the point (held out at arm's length and no more, the point only pricked).
	var mk := side == two_side   # (the main hand: the main button, the wheel, the thrust key)
	var th_in: float = float(inp.get("thrust", 0.0) if mk else inp.get("offThrust", 0.0))
	if th_in > 0.3 and state == "stand" and w and not w.is_shield and not w.design.has("shoots") and shove_t <= 0.0:
		strength *= 1.0 + 0.6 * clampf(th_in, 0.0, 1.0)
	var hp: Dictionary = _ease_mark(side, inp.get("main" if mk else "off", {"x": 0.1 if side == "R" else -0.35, "y": 0.1}), dt)
	# (Asked for again while that hand's punch is on its way home: kept, and thrown as it ends. The
	# second click of a quick pair was lost, the fist not yet back.)
	var jab_in: bool = inp.get("jabR" if side == "R" else "jabL", false)
	if jab_in and jab_t[side] > 0.0 and 1.0 - float(jab_t[side]) / float(jab_len[side]) >= JAB_BACK:
		jab_next[side] = true
	if not w and (jab_in or jab_next[side]) and jab_t[side] <= 0.0 and state == "stand" and stamina > 4.0:
		jab_len[side] = JAB_TIME * (CRUSH_SLOW if inp.get("crush", false) else 1.0)
		jab_t[side] = float(jab_len[side])
		stamina -= 5.0
		jab_next[side] = false
	elif jab_t[side] <= 0.0 or w:
		jab_next[side] = false
	jab_t[side] = maxf(0.0, jab_t[side] - dt)
	var jk: float = 1.0 - jab_t[side] / float(jab_len[side]) if jab_t[side] > 0.0 else -1.0
	if jk >= JAB_BACK:
		fist_home[side] = JAB_HOME_TIME
	elif jk >= 0.0 or w:
		fist_home[side] = 0.0
	else:
		fist_home[side] = maxf(0.0, fist_home[side] - dt)
	var jab = null
	if jk >= 0.0:
		jab = jab_reach_at(jk)
	var thrust: float = 1.0 if shove_t > 0.0 else (jab if jab != null else float(inp.get("thrust", 0.0) if mk else inp.get("offThrust", 0.0)))
	# A fist lands with the whole arm behind it (character.js lockElbowOf): the elbow locks rigid,
	# so the forearm goes where the upper arm drives it; but only once the arm is all but
	# straight (user: a real punch starts from the bent elbow, and the arm straightens as the fist
	# lands). A jab leaves the guard with the elbow bent, opens it on the way out, locks it for
	# the blow and bends it again on the way back; an empty hand with its button held stays
	# locked while it is out straight.
	var fist_on: bool = not w and state == "stand" and af > 0.25 and held_item == null and not crawling
	# (Asked only of a fist that is on: an armed arm was asked the elbow's angle every step for an answer the `and` threw away.)
	var arm_straight: bool = fist_on and (bool(arm[side].fore.get_meta("elbow_locked", false)) or elbow_bend(side) < PUNCH_LOCK_BEND)
	_lock_elbow_straight(side, fist_on and arm_straight and ((jk >= JAB_DRAW and jk < JAB_BACK) if jk >= 0.0 else power))
	if not (w and not w.is_shield and weapon_joints[side]):
		_hold_elbow(side, 0.0, false, dt)
	var down_hp = {"x": 0.4 if side == "R" else -0.4, "y": -0.5} if state != "stand" and not ground else ({"x": 0.25 if side == "R" else -0.25, "y": 0.35} if shove_t > 0.0 else null)
	if crawling:
		# The arms reach ahead and haul, one after the other.
		down_hp = {"x": 0.35 if side == "R" else -0.35, "y": 0.55 + 0.45 * sin(crawl_phase + (0.0 if side == "R" else PI))}
		thrust = 0.5
	# Throwing: drawn back high behind the shoulder while F is held (further the longer it is
	# held) or a bot winds up, then whipped forward and across in the follow-through.
	var t_side := item_hand() if held_item != null else throw_hand(bool(inp.get("throwOther", false)), false)
	var ta = throw_anim
	var charging := float(inp.get("charging", 0.0))
	var winding: bool = (ta != null and ta.side == side and ta.phase == "wind") or (ta == null and side == t_side and charging > 0.0 and (state == "stand" or state == "down"))
	var following: bool = ta != null and ta.side == side and ta.phase == "follow"
	throwing[side] = winding or following
	# Down but awake, a man still throws and shoots from where he lies: the arm comes up off the
	# sand for it (it stayed on the sand, and the pot or the arrow left from there into the
	# ground), with less behind it than on his feet.
	if state == "down" and down_hp != null and (winding or following or (side == "R" and w and w.design.has("shoots"))):
		down_hp = null
		thrust = 0.0
		strength *= 2.0
	# A throw is made with one hand: the off hand lets go of the haft as the arm draws back.
	if (winding or following) and side == two_side and two_handed and held_item == null:
		if weapon_joints[two_off()]:
			weapon_joints[two_off()].queue_free()
			weapon_joints[two_off()] = null
		two_handed = false
	# Winding up a throw and letting it go, the hand closes hard on the weapon: it is held
	# firm and drawn back with the arm instead of wobbling in the fist.
	if winding or following:
		strength *= 1.8
	thrust_amt[side] = clampf(thrust, 0.0, 1.5) if down_hp == null else 0.0
	var spear: bool = w != null and w.point_first() and held_item == null
	throw_pose[side] = spear and down_hp == null and (winding or following)
	_throw_hold(side, w, throw_pose[side], dt)
	var throw_mark = null   # (a spear held to be thrown: where its hand is, from its shoulder)
	if down_hp == null and (winding or following):
		if spear:
			# A spear is thrown as a javelin is, over the shoulder (user: not held at the shoulder
			# with the arm folded and the shaft down the forearm): the hand up by the head, over
			# and a little behind its shoulder, the spear level across it, the forearm standing
			# up to it from an elbow out and back at the shoulder's height; then driven forward
			# and up over the shoulder along the line it will fly.
			down_hp = {"x": (0.45 if side == "R" else -0.45), "y": 1.05} if winding else {"x": (-0.15 if side == "R" else 0.15), "y": 0.55}
			var wound := clampf(charging if ta == null else 1.0 - float(ta.t) / 0.45, 0.0, 1.0)
			thrust = -1.3 * maxf(0.5, wound) if winding else 1.4
			var out_x := -1.0 if side == "R" else 1.0
			if winding:
				throw_mark = Vector3(out_x * THROW_HAND.x, THROW_HAND.y, lerpf(THROW_HAND.z, THROW_HAND_BACK, wound)) * S
				throw_fore[side] = Vector3(-out_x * 0.30, 0.90, 0.32).normalized()
			else:
				throw_mark = Vector3(out_x * THROW_OUT.x, THROW_OUT.y, THROW_OUT.z) * S
				throw_fore[side] = Vector3(-out_x * 0.10, 0.75, 0.65).normalized()
		else:
			down_hp = {"x": (0.55 if side == "R" else -0.55), "y": 1.5} if winding else {"x": (-0.7 if side == "R" else 0.7), "y": -0.25}
			thrust = -1.5 * maxf(0.5, charging if ta == null else 1.0 - ta.t / 0.45) if winding else 1.3
	# The other arm keeps clear of a throw: out to the side and down as a counterweight, not
	# reaching along the haft (it looked as if both hands threw it).
	var other := "L" if side == "R" else "R"
	if down_hp == null and not weapons[side] and held_item == null and (throwing[other] or (ta != null and ta.side == other)):
		down_hp = {"x": (0.9 if side == "R" else -0.9), "y": -0.35}
		thrust = 0.0
	var hp_used: Dictionary = down_hp if down_hp != null else hp
	# A bow is held out at the shoulder, stave upright, whatever the mouse does.
	if down_hp == null and side == "R" and w and w.design.has("shoots"):
		var ap := _shoot_pitch(inp)
		hp_used = {"x": 0.3 if is_bow(w) else 0.15, "y": clampf((0.45 if is_bow(w) else 0.38) + ap * 0.9, -0.4, 1.4)}
		thrust = 0.6 if is_bow(w) else 0.3
	hand_input[side] = hp_used
	# A thrust with a blade (the button, not the little reach a stroke is given) is driven along
	# the blade's own line (see below): the hand's mark is where it was, not pushed out ahead.
	var line_on: bool = th_in > 0.5 and w != null and not w.is_shield and not w.design.has("shoots") and down_hp == null and held_item == null and shove_t <= 0.0
	# A swung weapon goes out to the end of the arm (hand_target_local): out at once as the
	# swing starts, back in after it no faster than a stroke is read. Snapped back in at once,
	# the hand's own way back was read as a fast stroke and set the swing again: held still
	# after a turn, the arm pumped out and in every 0.4 s and the blades jerked with it.
	var thr_used: float = 0.0 if line_on else thrust
	var reach_on: bool = w != null and not w.is_shield and absf(thr_used) < 0.05 and (power_now or swing_hold[side] > 0.0)
	swing_reach[side] = move_toward(float(swing_reach[side]), 1.0 if reach_on else 0.0, (12.0 if reach_on else 2.5) * dt)
	var target := hand_target_local(side, hp_used, thr_used)
	if weighted:
		target = get_meta(&"ar_bigfoot_arm").motor.call(target, shoulder[side], dt)
	# The spell moves the motor's targets, never a limb's transform.
	if cold_arm:
		var lock: Dictionary = get_meta(&"cold_twist")
		var offset: Vector3 = lock.offset
		offset.x += (-1.0 if side == "R" else 1.0) * 0.32 * sin(PI * float(lock.turn))
		target = target.lerp(shoulder[side] + offset * S, float(lock.turn))
	if throw_mark != null:
		target = shoulder[side] + (throw_mark as Vector3)
	# (ORDAN, HatGesture: the empty hand laid on his own bare head. Where it goes and which way his elbow points, from the
	# shoulder in the yaw frame; every other mark is kept out in front of the head.)
	var on_head: Array = hp_used.get("on_head", []) if hand_on_head[side] else []
	if not on_head.is_empty():
		target = shoulder[side] + (on_head[0] as Vector3)
	# Whether its owner is swinging this empty hand himself (the mouse, a bot's aim): how fast he
	# sends its mark over his body, not how fast the hand goes (an arm knocked aside by a blow
	# moves fast, and its mark not at all; nor is a mark shaken by a knock on the head, or moved
	# out of the body's way, a swing). For the combat: fist_strike.
	var m_was = mark_was[side]
	mark_was[side] = target
	# (An empty hand only: the forearm of a hand that holds a weapon or a pot is no fist, however fast
	# the weapon is swung, else two sword arms touching were punches that cracked bone: user.)
	if m_was != null and (target - (m_was as Vector3)).length() > FIST_SWING_V * S * dt and w == null and held_item == null:
		fist_swing[side] = FIST_SWING_T
	# Reaching for the haft (H pressed with its end behind him): to the grip, or to the nearest
	# place in front of the body while the grip is behind it.
	if side == two_off() and grip_wait > 0.0 and weapons[two_side] and not two_handed:
		var at_g: Vector3 = weapons[two_side].global_transform * weapons[two_side].grip_off
		target = yaw_q.inverse() * (at_g + _out_front(at_g) - t_pos)
	# Reaching for a weapon (G): to its grip, wherever it lies; with it in the fist, back up from
	# there to the guard, not in one leap.
	var rch = reach[side]
	if rch != null and is_instance_valid(rch.w):
		if rch.phase == "reach":
			target = yaw_q.inverse() * ((rch.w as Weapon).grip_world() - t_pos)
		elif rch.phase == "draw":
			# Held still while the fingers draw it in; to it, if it is stuck fast and will not come.
			target = yaw_q.inverse() * ((rch.w as Weapon).grip_world() - t_pos) if rch.w.stuck != null else rch.hold
		elif rch.get("from") is Vector3:
			var k := float(rch.get("lift", 1.0))
			target = (rch.from as Vector3).lerp(target, k * k * (3.0 - 2.0 * k))
	# A bare fist at a man far below him (a giant's, `jabAt`: the man's face): thrown, it goes down
	# at him and a little through him; and while the man is out of the arm's reach below him he
	# stoops to him, as to a man on the sand (straight out from a giant's shoulder the fist passed
	# a metre over the man's head: user, the giant whose hammer broke never landed a blow again).
	var j_at = inp.get("jabAt")
	if j_at is Vector3 and not w and held_item == null and state == "stand" and (side == ("L" if weapons.R else "R") or inp.get("jabAtAll", false)):
		var at: Vector3 = j_at
		var sh: Vector3 = shoulder[side]
		var to_at: Vector3 = yaw_q.inverse() * (at - t_pos) - sh
		var fist_reach := (UPPER_LEN + FORE_LEN) * JAB_REACH * S
		if jk >= JAB_DRAW and jk < JAB_BACK:
			target = sh + PD.clamp_len(to_at + to_at.normalized() * 0.12 * S, fist_reach)
		var near := Vector2(at.x - t_pos.x, at.z - t_pos.z).length() < GRAB_BEND_NEAR * S
		var below: bool = to_at.y < 0.0 and to_at.length() > fist_reach * 0.8
		# (The man near and the fist already on him: the stoop is held, not let go. It let go the moment the body had bent far enough for the fist to reach him, the hips rose, the fist was out of reach
		# again, and the knees straightened and folded in turn, five times in nine seconds and twenty: the owner's video, "the knees straighten and fold instead of staying bent".)
		grab_bend = clampf(grab_bend + dt * (1.6 if near and below else (0.0 if near and stoop_hold_on else -0.8)), 0.0, 1.0)
		grab_low = true
	# Taking hold of a man down on the sand (a giant's grab, `grabAt`: the spot on him): the empty
	# hand goes right down to him and he stoops to it, lower while the hand is still above him,
	# as to a weapon on the sand (upright, the hand stopped a metre over the man and closed on
	# air: user, the giant never bent down to pick a man up and throw him). Only with the man
	# under his hand: stooped while still striding up to him, he went over on his face.
	var g_at = inp.get("grabAt")
	if g_at is Vector3 and not w and inp.get("grab", false) and inp.get("grabHands") == side and state == "stand":
		var at: Vector3 = g_at
		target = yaw_q.inverse() * (at - t_pos)
		var near := Vector2(at.x - t_pos.x, at.z - t_pos.z).length() < GRAB_BEND_NEAR * S
		var above: bool = near and hand_world(side).y > at.y + 0.08 * S
		grab_bend = clampf(grab_bend + dt * (2.2 if above else -0.8), 0.0, 1.0)
		grab_deep = clampf(grab_deep + dt * (GRAB_DEEP_RATE if above and grab_bend > 0.99 else -0.8), 0.0, 1.0)
		grab_low = true
	# A hurt arm sags, more the worse it is; it does not wander. A player's blade stays where he
	# last aimed it: a hurt arm, a ringing head or wine had the hand going round in circles on
	# its own, the weapon with it, with nothing touched (user: the most important of all). Their
	# harm is in the arm's strength and speed, the stagger and the blurred eyes. A bot's ringing
	# head still has its blows go wide (the giants' were brought down onto a man by it).
	var arm_hurt := 1.0 - minf(1.0, (af_now if af_now >= 0.0 else arm_func(side) * arm_carry) / 0.85)
	target.y -= maxf(0.0, arm_hurt - 0.1) * 0.08 * S
	if concussion > 0.1 and not player:
		target.x += sin(time * 3.1 + slot) * concussion * 0.25
		target.y += cos(time * 2.3) * concussion * 0.2
	# A free hand caught behind the back (let go of the haft at the far hip, knocked round) lay
	# wedged between the back, the buttock and the thigh, which it knocks against, and stayed
	# there whatever pushed it (user: never behind the back): after a moment it passes through
	# them, straight to its mark in front, and is solid again once out in front.
	_unwedge(side, dt, yaw_q, t_pos)
	if on_head.is_empty():
		target = _clear_body(target, yaw_q, t_pos, side)
	var target_w := t_pos + yaw_q * target
	# The other fist's punch turns the trunk (jab_twist_was): an empty hand not itself thrown goes
	# round with its shoulder, held where it was on him. (Left where it was before him, the guard
	# hand's arm straightened as its shoulder went back, and reached out beside the punch.)
	# Thrown itself, it lets go of the trunk's turn as it is drawn in (its punch goes where it is
	# aimed, before him) and takes it up again on its way home: no jump at either end.
	if not w and jab_twist_was != 0.0 and held_item == null and state == "stand":
		var carry := 1.0
		if jk >= 0.0:
			carry = 1.0 - PD.smooth(0.0, JAB_DRAW, jk) if jk < JAB_BACK else PD.smooth(JAB_BACK, 1.0, jk)
		if carry > 0.0:
			target_w = t_pos + yaw_q * (Quaternion(UP, jab_twist_was * carry) * target)
	# A thrust is a straight stab along the blade, wherever it points: the line the blade is on
	# when the button goes down is kept where it lies (in the arena, not on the body: a lean or a
	# lunge only gives the arm more reach along it, where carried with the trunk the point sank
	# a hand's breadth under its line, user), the hand is drawn back along it a little and then
	# driven out along it, hard and fast, to the end of the arm. The blade stays on that line the
	# whole way: the point goes where it points.
	thrust_aim[side] = null
	thrust_ext[side] = 0.0
	if not line_on:
		thrust_line[side] = null
	else:
		var tl = thrust_line[side]
		if tl == null:
			# The line the blade really lies on, and the hand where it really is.
			var d0: Vector3 = yaw_q.inverse() * (PD.quat_of(w) * Vector3.UP)
			d0.z = maxf(d0.z, 0.2)
			d0 = d0.normalized()
			tl = {"o": yaw_q.inverse() * (hand_world(side) - t_pos), "dir": d0, "t": 0.0, "o_w": hand_world(side), "dir_w": yaw_q * d0}
			thrust_line[side] = tl
		_line_in_body(tl, t_pos, yaw_q)
		tl.t += dt
		# The thrust switched on and the blade not yet driven in: the line turns to the crosshair
		# from where the hand rests (user: how does he aim the stab somewhere else? he looks
		# there), and the stab goes in along it once he pushes.
		if inp.get("depthOn", false) and inp.get("aimAt") is Vector3 and absf(float(inp.get("depth", 0.0))) < 0.05:
			_line_to_mark(tl, inp.aimAt, t_pos, yaw_q, dt)
		elif not inp.get("depthOn", false) and inp.get("aimAt") is Vector3 and float(tl.t) < THRUST_DRAW:
			# A stab of the thrust key: laid on the crosshair while it is drawn back, then driven
			# out along that line (where he looks is where it goes).
			_line_to_mark(tl, inp.aimAt, t_pos, yaw_q, 1.0)
		# (The player's mouse driving it in depth: as deep as he has pushed it, PlayerInput.depth.)
		var dp: float = clampf(float(inp.get("depth", 0.0)), -1.0, 1.0) if inp.get("depthOn", false) else NAN
		var ext := _thrust_ext(tl, tl.o, shoulder[side], INF, dp)
		thrust_ext[side] = ext
		# The body leans into a level stab; a stab up or down is the arm's (leaning, the shoulder
		# would carry the point off its line).
		var drive_k := clampf(dp, 0.0, 1.0) if not is_nan(dp) else clampf((float(tl.t) - THRUST_DRAW) / THRUST_DRIVE, 0.0, 1.0)
		thrust_lean = maxf(thrust_lean, drive_k * clampf(1.0 - 1.5 * absf((tl.dir as Vector3).y), 0.0, 1.0))
		target_w = t_pos + yaw_q * ((tl.o as Vector3) + (tl.dir as Vector3) * ext)
		# Held on the line against the sag of its own weight: asked as far past it as it hangs off.
		var dw: Vector3 = yaw_q * (tl.dir as Vector3)
		var now := PD.quat_of(w) * Vector3.UP
		thrust_aim[side] = {"dir": (dw + (dw - now).limit_length(0.4)).normalized(), "k": 1.0}
	# The off hand at work on a bow or a crossbow: on the string, wherever that is.
	if side == "L" and off_goal != null and not w and down_hp == null:
		target_w = off_goal
	# The hand moves like an arm: limited speed and acceleration toward the mouse's mark.
	var lead = hand_lead[side]
	if lead != null and (lead as Vector3).distance_to(target_w) < 2.5 * S:
		var h: float = handling[side]
		# Winded, the arm is slow as well as weak: the hand gets to its mark at half the pace.
		var wind := 0.35 + 0.65 * minf(1.0, stamina / 60.0)
		var vmax := 15.0 * S * (long_k(w) if not line_on and thrust <= 0.3 else 1.0) * (2.0 if jab_t[side] > 0.0 else (3.0 if line_on else (2.2 if thrust > 0.3 else 1.0))) * (0.55 + 0.45 * h) * (0.5 + 0.5 * minf(1.0, (af_now if af_now >= 0.0 else arm_func(side) * arm_carry) / 0.85)) * wind
		var amax := 140.0 * S * (0.4 + 0.6 * h) * (1.3 if power else 1.0) * (4.0 if jab_t[side] > 0.0 else (6.0 if line_on else (3.0 if thrust > 0.3 else 1.0))) * (0.5 + 0.5 * wind)
		var to_t: Vector3 = target_w - lead
		var dist := to_t.length()
		var v_des := to_t * (minf(minf(vmax, sqrt(2.0 * amax * dist)), dist / dt) / dist) if dist > 1e-5 else Vector3.ZERO
		var acc := PD.clamp_len((v_des - lead_vel[side]) / dt, amax)
		lead_vel[side] += acc * dt
		lead = lead + lead_vel[side] * dt
		hand_lead[side] = lead
		target_w = lead
	else:
		hand_lead[side] = target_w
		lead_vel[side] = Vector3.ZERO
	target_vel[side] = (target_w - prev_target[side]) / dt
	if target_vel[side].length_squared() > 2500.0:
		target_vel[side] = Vector3.ZERO
	prev_target[side] = target_w

	var hand_w := hand_world(side)
	var hand_vel := fore.velocity_at(hand_w)
	var in_fist: Weapon = reach[side].w if reach[side] != null and (reach[side].phase == "fist" or reach[side].phase == "take") and is_instance_valid(reach[side].w) else null
	var m_eff := (fore.nominal_mass + upper.nominal_mass * 0.5) + (w.mass if w else (in_fist.mass if in_fist else 0.0))
	var s_arm := arm_str(w)   # (his own strength, less as the weapon asks more than his arm carries: CARRY_MOMENT)
	var load := (w.mass * 0.22 + float(w.stats.get("inertia", 0.0)) * 0.9) / (s_arm * sqrt(S) * (1.7 if two_handed else 1.0)) if w else 0.0
	var hnd := 1.0 / (1.0 + load)
	if fixed_hand[side]:
		hnd *= 0.6 + 0.1 * arm[side].fore.pro_level   # no wrist, no fingers: the blade goes where the stump drags it (the smith's refit steadies it)
	handling[side] = hnd
	var hand_goal := target_w
	var shoulder_w = t_pos + t_rot * shoulder[side]
	var dir = (target_w - shoulder_w).normalized()
	if w and not w.is_shield and weapon_joints[side]:
		var q_was = aim_q[side]
		var w_aim := weapon_aim(side, w, target_w, t_pos, yaw_q, inp, dt, cold_arm)
		# The arm is damped toward the turn the mouse asks for, not toward standing still: damped
		# to rest it trailed a fast stroke by a tenth of a second and ran out of drive near the end.
		var w_ff: Vector3 = PD.clamp_len(PD.rot_error(w_aim, q_was) / dt, 30.0) if q_was != null else Vector3.ZERO
		aim_w[side] = (aim_w[side] as Vector3).lerp(w_ff, 0.5)
		if side == two_side and two_handed and weapon_joints[two_off()] and not throw_pose[side]:
			# Both hands on one haft: the front hand is the pivot. It sits ahead of its own
			# shoulder (lower for a low guard or a blow at a man on the sand, aside with the
			# sweep), the back hand behind it down the shaft, and a thrust drives both along it.
			# So the off hand is never stretched across the body, and the head goes wherever the
			# mouse sends it, up, down or round.
			# Both hands go where the mouse sends them, as one hand does: the main hand to the
			# mark one hand is given (hand_target_local: the same reach every way), the front
			# hand ahead of it down the haft. Where an arm cannot reach its grip (the front hand
			# high across the face or far out past the other shoulder) the pair is moved in
			# toward the shoulders, the blade's line kept. (Held at a guard in front of the face
			# with only the blade turning, the hands never left the brow, the blade stood up over
			# the head and the arms looked tangled, while one hand swung wide: user video.)
			var gap: Vector3 = w_aim * (w.grip_off - w.grip_main)
			var front: Vector3 = target_w + gap
			# Where the back hand's end of the haft would be behind his back, the haft is turned
			# about the front hand to bring it round in front (and what that leaves, below, moves
			# the pair forward): the hand follows the haft, so the haft is what has to stay out.
			var turn_fix := _out_front(front)
			if turn_fix != Vector3.ZERO and gap.length() > 1e-4:
				var g2: Vector3 = (gap + turn_fix).normalized()
				if g2.dot(gap.normalized()) > -0.99:
					w_aim = (Quaternion(gap.normalized(), g2) * w_aim).normalized()
					gap = w_aim * (w.grip_off - w.grip_main)
					front = target_w + gap
			var tl2 = thrust_line[side]
			if tl2 != null:
				# A thrust drives the front hand along the blade's line, as far as that arm reaches.
				# From where the front hand really is (the guard's mark was off it, and the stab
				# began with a jump off its own line).
				if not tl2.has("f_w"):
					tl2.f_w = hand_world(two_off())
				_line_in_body(tl2, t_pos, yaw_q)
				var dp2: float = clampf(float(inp.get("depth", 0.0)), -1.0, 1.0) if inp.get("depthOn", false) else NAN
				front = t_pos + yaw_q * ((tl2.f as Vector3) + (tl2.dir as Vector3) * _thrust_ext(tl2, tl2.o, shoulder[side], (tl2.f as Vector3).z, dp2))
				target_w = front - gap
			var sh_r: Vector3 = t_pos + t_rot * shoulder[two_side]   # (the guard hand's)
			var sh_l: Vector3 = t_pos + t_rot * shoulder[two_off()]
			# (Not in a thrust: that goes out to the full reach of the arm along its line.)
			if tl2 == null:
				for _pass in 2:
					var far_l := front.distance_to(sh_l) - arm_reach * 0.9
					if far_l > 0.0:
						var pull_l: Vector3 = (sh_l - front).normalized() * far_l
						front += pull_l
						target_w += pull_l
					var far_r := target_w.distance_to(sh_r) - arm_reach * 0.9
					if far_r > 0.0:
						var pull_r: Vector3 = (sh_r - target_w).normalized() * far_r
						front += pull_r
						target_w += pull_r
			# The off hand never takes the haft behind his back (user: pressing H with the spear
			# up across to the left, the butt was behind him and the hand went round to it): the
			# pair is carried forward, the blade's line kept, until the back hand's end is out in
			# front of the chest (or, beside the body, no further back than its middle).
			var fwd_fix := _out_front(front)
			front += fwd_fix
			target_w += fwd_fix
			two_front = front
			two_main = target_w
			two_gap = front - target_w if tl2 == null else null   # (a thrust drives the front hand along its line)
		var fore_q := w_aim * hold_q(side, w).inverse()
		var fore_dir := fore_q * Vector3(0, -1, 0)
		# A spear held to be thrown lies across the hand: the forearm on its own line, not the shaft's.
		var aim_fore_q := fore_q
		var over := _throw_over(side) if (throw_fore[side] as Vector3) != Vector3.ZERO else 0.0
		# (The fist is loose on it from then till the throw, or, the throw given up, till the forearm
		# is back down the shaft's line.)
		var loose: bool = throw_loose[side]
		if over > 0.0:
			loose = true
			throw_loose_t[side] = 0.0
			fore_dir = fore_dir.slerp(yaw_q * (throw_fore[side] as Vector3), over).normalized()
		elif loose:
			throw_loose_t[side] = float(throw_loose_t[side]) + dt
			if (PD.quat_of(fore) * Vector3.DOWN).angle_to(PD.quat_of(w) * Vector3.UP) < THROW_LOCK_ANGLE or float(throw_loose_t[side]) > THROW_LOCK_T:
				loose = false
		throw_loose[side] = loose
		var lu := UPPER_LEN * S
		var lf := FORE_LEN * S
		var side_sign := -1.0 if side == "R" else 1.0
		var elbow_dir
		# (The elbow's way and the upper arm's two drives in one call of the C++ core where the arm is a plain blade's and the trunk's sculpt is
		# there, to the bit what follows here: VoxelCore.arm_elbow.)
		var nc_el := Greedy.core()
		var sc_el = _trunk_sculpt(side) if nc_el != null and Greedy.arm_drive_ok and grown == 1.0 and not cold_arm and not two_handed and not throw_pose[side] and over <= 0.0 and not loose and not (weapon_joints[side] as Node).has_meta("grip_now") else null
		var elbow_n: bool = sc_el != null
		if elbow_n:
			var rec_e: Array = _arm_rec(side)
			var b_e: Array = _plate_band_now()
			_arm_k[0] = S
			_arm_k[1] = MS
			_arm_k[2] = af
			_arm_k[6] = dt
			_arm_k[10] = 1.0 if side == "L" else 0.0
			_arm_k[16] = w.mass
			_arm_k[18] = fore.nominal_mass
			_arm_k[19] = b_e[0]
			_arm_k[20] = b_e[1]
			_arm_k[21] = b_e[2]
			_arm_k[22] = 1.0 if rec_e[1] else 0.0
			_arm_k[23] = lu
			_arm_k[24] = LIMB_PLATE
			_arm_k[25] = 1.0
			_arm_k[26] = lf
			_arm_k[33] = 1.0 if elbow_low_on else 0.0
			_arm_k[34] = 1.0 if e_was != null else 0.0
			elbow_dir = nc_el.arm_elbow(upper, torso, target_w, shoulder_w, fore_dir, t_rot, (e_was as Vector3) if e_was != null else Vector3.ZERO, sc_el, rec_e[0], elbow_face, torso.half_ext, _arm_k)
		else:
			var e_local = t_rot.inverse() * (target_w - fore_dir * lf - shoulder_w)
			if e_local.length_squared() < 1e-6:
				e_local = Vector3(side_sign * 0.3, -1, -0.3)
			e_local = e_local.normalized().lerp(Vector3(side_sign * 0.5, -0.7, -0.5).normalized(), 0.06 if two_handed else 0.18).normalized()
			# The elbow never folds in through the chest: in the body's frame it stays on its own
			# side of the shoulder (at most 0.22 S across the shoulder line) and at most 0.28 S above it.
			elbow_dir = _route_front(PD.quat_of(upper) * Vector3(0, -1, 0), _elbow_dir(side, e_local, lu, t_rot, -(t_rot.inverse() * fore_dir).y * lf), t_rot, side_sign if throw_pose[side] or cold_arm else 0.0)
			elbow_dir = _elbow_clear(side, shoulder_w, elbow_dir, lu)
		var elbow = shoulder_w + elbow_dir * lu
		hand_goal = elbow + fore_dir * lf
		if over > 0.0:
			fore_q = _fore_across(fore, fore_dir, elbow_dir)
		if loose or (weapon_joints[side] as Node).has_meta("grip_now"):
			_throw_grip(side, w, loose)
		if side == two_side and two_gap != null:
			# The off hand's place is taken off where the main arm is really driven (its elbow and
			# forearm as the blade's line has them), not off the mouse's mark: the arm cannot always
			# put its hand on the mark, and the off hand sent to the mark's end of the haft pulled
			# it the other way. The two hands fought over the haft: a longsword in both stopped at
			# 30 degrees of the 86 asked out to the side, its side stroke little more than half as
			# long as in one hand.
			two_front = hand_goal + (two_gap as Vector3)
			two_front += _out_front(two_front)
		elbow_prev[side] = elbow_dir
		if not elbow_n:   # (driven in arm_elbow otherwise)
			var m_load := (fore.nominal_mass + w.mass) * lu * lu
			var k_up := 1.0 + m_load / PD.inertia_of(upper)
			var up_ff: Vector3 = PD.clamp_len((e_was as Vector3).cross(elbow_dir) / dt, 25.0) if e_was != null else Vector3.ZERO
			pd_axis(upper, Vector3(0, -1, 0), elbow_dir, 16.0, 1.0, 260.0 * af * MS * S, dt, minf(5.0 if two_handed else 12.0, k_up), up_ff)
			# The upper arm does not roll on its own length under a swing: the elbow keeps pointing
			# down and out, the hinge where it belongs.
			pd_twist(upper, torso, 4.0 * MS, 0.6 * MS, 25.0 * MS, dt)
		# A swing locks the elbow: the whole time the swing button is held, and through any fast
		# stroke of the hand (button or not) and a moment after it, so the weight of the head
		# (a warhammer most) is carried round on the straight arm from the shoulder instead of
		# folding the elbow and stopping dead in mid-flight. Not in a thrust: the arm has to
		# straighten along the line.
		# A fast stroke with both hands on the haft is the mouse's, read off the pane: read off the
		# hand's mark, a still mouse set it going again and again and the arm pumped in and out.
		var hp_now: Dictionary = hand_input[side]
		var hp_was = pane_prev[side]
		pane_prev[side] = hp_now
		var in_spd := Vector2(float(hp_now.get("x", 0.0)) - float(hp_was.get("x", 0.0)), float(hp_now.get("y", 0.0)) - float(hp_was.get("y", 0.0))).length() / dt if hp_was is Dictionary else 0.0
		# (Two hands only: there the hand's mark goes round with the body and the other hand, and
		# the arm's own set pumping it kept the set on; one hand reads its mark as before.)
		if (in_spd > 2.4) if two_handed else (target_vel[side].length() > 1.2 * S):
			swing_hold[side] = 0.35
		else:
			swing_hold[side] = maxf(0.0, swing_hold[side] - dt)
		# A high mark held still with the button down is a high guard, and a high guard's elbows
		# bend: kept near straight, the blade could not be stood up and hung 40 degrees off the
		# mouse. (Out to the side and below the arms are near straight anyway, and the set elbow
		# is what holds a long blade out there.)
		var moving: bool = in_spd > HELD_STILL if two_handed else target_vel[side].length() > 0.3 * S
		var high_guard: bool = not moving and float(hp_now.get("y", 0.0)) > 0.6
		var swinging: bool = ((power and not high_guard) or swing_hold[side] > 0.0) and state == "stand" and thrust < 0.05 and w.design.get("chain") == null and not w.design.has("shoots") and not throw_pose[side]
		# A swing is made with the arm near straight, light weapon or heavy. Held still with the
		# button down (a guard, no blow yet) the arm takes the bend the guard needs: kept near
		# straight there as well, a short blade held level from a low hand, or a hammer held out
		# in front in both hands, wanted a bend the set elbow would not give, the drives fought
		# over the elbow and the hand swung from side to side three times a second (tremor.gd).
		# With both hands on a haft, to fifty degrees at most (the straight arms are what carry
		# the hands out to the mark: given the whole bend, they reached a tenth less far).
		# A stroke in both hands is not made near straight: the other arm on the haft has its say
		# in how far this one bends, and an elbow set for the stroke at a fifth of a radian's bend
		# stood against it. A longsword struck across to its own side ran 16 degrees under the
		# mouse's line and 30 behind it (or did not, the least thing different: three men struck
		# side by side went the one way, one alone the other).
		var guard := not moving
		var bend_need: float = elbow_dir.angle_to(fore_dir)
		var want_bend := minf(bend_need, (0.9 if two_handed else PI) if guard else (ELBOW_TWO_BEND if two_handed else 0.35))
		_hold_elbow(side, want_bend, swinging, dt, ELBOW_GUARD_RATE if guard else (ELBOW_TWO_RATE if two_handed else ELBOW_SET_RATE))
		# Held near straight (a swing), the arm lies along the line from the shoulder to the hand;
		# bent, the forearm runs from the elbow to it: the hand's goal moved out until that, as thick
		# as it is drawn, is out of the trunk as it is drawn (_outline). (With only the elbow asked
		# out, a swing across him locked the arm straight and the hand's pull took the upper arm
		# back in, a hand's breadth into the chest.)
		var sculpt = _trunk_sculpt(side)
		if sculpt != null and thrust_line[side] == null:
			var g2 := _hand_off_trunk(side, sculpt, shoulder_w, elbow, hand_goal, lu, lf, want_bend < 0.5)
			if not g2.is_equal_approx(hand_goal):
				hand_goal = g2
				if side == two_side and two_gap != null:
					two_front = hand_goal + (two_gap as Vector3)
					two_front += _out_front(two_front)
		# (From here on in one call of the C++ core where the arm is a plain blade's: one hand on it, no thrust line, the fist firm, no throw.
		# To the bit what follows here and below, VoxelCore.arm_blade; _free_wedged, which gives no push, is still this script's.)
		var nc_arm := Greedy.core()
		if nc_arm != null and Greedy.arm_drive_ok and grown == 1.0 and not cold_arm and not two_handed and thrust_line[side] == null and not loose and not throwing[side] and not throw_pose[side] and throw_anim == null and has_wrist(w):
			if side == two_side:
				haft_i = Vector3.ZERO
				haft_lp = Vector3.ZERO
				haft_raw = Vector3.ZERO
			_arm_k[0] = S
			_arm_k[1] = MS
			_arm_k[2] = af
			_arm_k[3] = strength
			_arm_k[4] = hnd
			_arm_k[5] = m_eff
			_arm_k[6] = dt
			_arm_k[7] = gravity
			_arm_k[8] = body_mass
			_arm_k[9] = s_arm
			_arm_k[11] = fist_home[side]
			_arm_k[12] = 1.0 if power else 0.0
			_arm_k[13] = 1.0 if on_ground else 0.0
			_arm_k[17] = upper.nominal_mass
			_arm_k[18] = fore.nominal_mass
			_arm_k[26] = FORE_LEN * S
			_arm_k[27] = float(w.reach)
			_arm_k[28] = 1.0 if w.welded else 0.0
			_arm_k[29] = 1.0 if w.holder == self else 0.0
			_arm_k[30] = 1.0 if torso.severed else 0.0
			_arm_k[31] = 1.0 if head.severed else 0.0
			_arm_k[32] = behind_t[side]
			nc_arm.arm_blade(upper, fore, torso, head, w, fore_q, aim_fore_q, w_aim, aim_q[side], grip_q(w), aim_w[side], hand_goal, hand_w, hand_vel, target_vel[side], t_pos, t_rot, yaw_q, behind_t, arm_strain, side, _arm_k)
			_free_wedged(side, w, dt)
			return
		_drive_forearm(side, w, fore_q, strength, dt)
		_lock_elbow(side, w, fore_q, strength, dt)
		if cold_arm:
			# The spell supplies the grip even once frost weakens the arm.
			# A capped torque follows the same sweep as the hand, with no
			# change to the joint limits, translation or caster's strength.
			pd_axis(fore, Vector3.DOWN, fore_dir, 27.0, 0.9, 44.0 * MS * S, dt, 3.0)
		if side == two_side and two_handed and weapon_joints[two_off()] and thrust_line[side] == null:
			_drive_haft(w, w_aim, strength, dt)
		elif side == two_side:
			haft_i = Vector3.ZERO
			haft_lp = Vector3.ZERO
			haft_raw = Vector3.ZERO
		if not cold_arm:
			_unjam_blade(side, w, aim_fore_q, t_pos, t_rot, dt)
		_free_wedged(side, w, dt)
		if not throwing[side] and not cold_arm:
			_keep_blade_front(side, w, yaw_q, dt)
		if thrust_line[side] != null:
			_hold_thrust_line(side, w, t_pos, yaw_q, strength, dt)
		var wmax := swing_cap(side, w) if thrust_line[side] == null else 45.0
		if w.angular_velocity.length() > wmax:
			var k := wmax / w.angular_velocity.length()
			w.angular_velocity *= k
			fore.angular_velocity *= k
		# The wrist last, after the cap: setting the blade's speed back (the cap, an unjam) throws
		# away every push made before it this step (they are in the body's live state, not yet in
		# angular_velocity), and the wrist's went with them while the blade was at the cap. A blade
		# spun round in the hand by a blow went on spinning, half a turn and more off the edge the
		# wheel set, until it slowed of itself (user: the angle I chose does not hold).
		if has_wrist(w):
			_drive_wrist(side, w, w_aim, strength, dt)
		if loose:
			_drive_shaft(side, w, w_aim, strength, dt)
	elif not w and jk >= JAB_DRAW and jk < JAB_BACK:
		# On its way out a punch drives both halves of the arm along the line to the mark: the
		# bent elbow opens as the fist goes, and is straight when it gets there. (Drawn back and
		# on the way home the arm is a guard's, below: the elbow bent.)
		pd_axis(upper, Vector3(0, -1, 0), dir, 30.0, 0.8, 320.0 * af * MS * S, dt)
		pd_axis(fore, Vector3(0, -1, 0), dir, 26.0, 0.8, 220.0 * af * MS * S, dt)
		# Locked straight (rolled about its length, the fist stays where it is), the arm is
		# turned so that its hinge folds the forearm up toward the guard on the way home: as the
		# blow left it rolled, the elbow folded down and out, or stayed jammed straight.
		if bool(fore.get_meta("elbow_locked", false)):
			_twist_to(upper, Vector3.UP, 30.0 * MS, 1.4 * MS, 90.0 * MS, dt)
		else:
			pd_twist(upper, torso, 4.0 * MS, 0.6 * MS, 30.0 * MS, dt)
	else:
		# (Its bones and the hand's pull in one call of the C++ core, to the bit what follows here and below: VoxelCore.arm_plain,
		# docs/PERF_RESEARCH.md section 20.)
		var nc_arm := Greedy.core()
		if nc_arm != null and Greedy.arm_drive_ok and grown == 1.0 and thrust_line[side] == null and on_head.is_empty():
			var sc_n = _trunk_sculpt(side)
			var on_n: bool = sc_n != null
			var rec_n: Array = _arm_rec(side) if on_n else _NO_REC
			var b_n: Array = _plate_band_now() if on_n else _NO_BAND
			_arm_k[0] = S
			_arm_k[1] = MS
			_arm_k[2] = af
			_arm_k[3] = strength
			_arm_k[4] = hnd
			_arm_k[5] = m_eff
			_arm_k[6] = dt
			_arm_k[7] = gravity
			_arm_k[8] = body_mass
			_arm_k[9] = s_arm
			_arm_k[10] = 1.0 if side == "L" else 0.0
			_arm_k[11] = fist_home[side]
			_arm_k[12] = 1.0 if power else 0.0
			_arm_k[13] = 1.0 if on_ground else 0.0
			_arm_k[14] = jab_t[side]
			_arm_k[15] = 1.0 if w else 0.0
			_arm_k[16] = w.mass if w else 0.0
			_arm_k[17] = upper.nominal_mass
			_arm_k[18] = fore.nominal_mass
			_arm_k[19] = b_n[0]
			_arm_k[20] = b_n[1]
			_arm_k[21] = b_n[2]
			_arm_k[22] = 1.0 if rec_n[1] else 0.0
			_arm_k[23] = UPPER_LEN * S
			_arm_k[24] = LIMB_PLATE
			_arm_k[25] = 1.0 if on_n else 0.0
			arm_strain[side] = nc_arm.arm_plain(upper, fore, torso, w if (w and w.is_shield) else null, target_w, shoulder_w, dir, t_pos, t_rot, yaw_q, hand_w, hand_vel, target_vel[side], sc_n if on_n else _NO_SCULPT, rec_n[0], _arm_k)
			if w and w.holder == self and not w.is_shield:
				_keep_weapon_out(w, dt)
			return
		# A shield or an empty hand: the same elbow as a weapon arm, mirrored for the left, so
		# the arm never folds in through the chest whichever hand it is.
		var lu := UPPER_LEN * S
		var e_dir := _elbow_dir(side, t_rot.inverse() * (dir + Vector3(0, -0.35, 0)).normalized(), lu, t_rot)
		# (Out of the trunk as it is drawn, as a weapon arm's is: _elbow_off_trunk.)
		var sculpt = _trunk_sculpt(side)
		if sculpt != null:
			e_dir = _elbow_off_trunk(side, sculpt, shoulder_w, e_dir, lu)
		if not on_head.is_empty():
			e_dir = yaw_q * (on_head[1] as Vector3)
		var elbow = shoulder_w + e_dir * lu
		var f_dir = (target_w - elbow).normalized() if (target_w - elbow).length_squared() > 1e-6 else dir
		# A fist on its way home from a punch is folded back into the guard as briskly as it
		# went, the elbow down: the upper arm is rolled so that its hinge bends the forearm the
		# way the guard wants it (the punch rolls the straight arm about its length, and left to
		# the guard's own pace the hand, pulled up to its mark, swung the straight arm up with it,
		# and the elbow bent the wrong way, up and out, or stayed jammed straight).
		var home := 2.5 if fist_home[side] > 0.0 or not on_head.is_empty() else 1.0
		pd_axis(upper, Vector3(0, -1, 0), e_dir, 14.0 * home, 0.8, 90.0 * home * af * MS * S, dt)
		pd_axis(fore, Vector3(0, -1, 0), f_dir, 10.0 * home, 0.8, 60.0 * home * af * MS * S, dt)
		if fist_home[side] > 0.0 or not on_head.is_empty():
			_twist_to(upper, f_dir, 30.0 * MS, 1.4 * MS, 90.0 * MS, dt)
		else:
			pd_twist(upper, torso, 1.5 * MS, 0.25 * MS, 12.0 * MS, dt)
		pd_twist(fore, upper, 1.0 * MS, 0.2 * MS, 8.0 * MS, dt)
		if w and w.is_shield:
			_orient_shield(w, target_w, t_pos, yaw_q, strength, dt)
	# Damped to the critical whatever the weapon weighs (a heavy head once got less damping and
	# the arm bounced it about like a whip): the hand settles on its mark instead of overshooting.
	# A thrust is driven hard: the hand is held tight to its line and its mark along it.
	var kp := 300.0 * (0.5 + 0.5 * hnd) * (2.5 if thrust_line[side] != null else 1.0)
	var kd := 2.1 * sqrt(kp) * (1.1 if power else 1.0)
	# The braking is no harder than stops the hand in one step: pushed at the hand, the forearm
	# answers as a much lighter mass than the arm and blade it stands for (it swings on the
	# elbow), and braked as the whole of them its hand overshot every step and the arm trembled.
	var r_h: Vector3 = hand_w - fore.global_position
	var m_pt := 1.0 / (1.0 / maxf(0.05, fore.mass) + r_h.length_squared() / PD.inertia_of(fore))
	var damp := minf(kd * m_eff, 1.6 * m_pt / dt)
	arm_strain[side] = (hand_goal - hand_w).length()
	var F = (hand_goal - hand_w) * kp * m_eff + (target_vel[side] - hand_vel) * damp
	F.y += m_eff * gravity * minf(1.0, af * 1.2)
	if fist_home[side] > 0.0:
		F *= 0.35
	F = PD.clamp_len(F, 1150.0 * (1.5 if thrust_line[side] != null else 1.0) * strength * MS * s_arm * (0.55 + 0.45 * hnd) * (1.0 + 0.35 * (1.0 - hnd)) * (2.2 if not w and jab_t[side] > 0.0 else 1.0) * (1.0 + (0.08 * minf(8.0, w.mass) if w else 0.0)))
	# The hands never press down harder than a share of the body's own weight: bearing down on
	# a man on the sand (or the sand itself) with an arm's whole drive lifted the striker off
	# his feet and flung him up.
	F.y = maxf(F.y, -0.35 * body_mass * gravity)
	# Nor pull up harder than a man can lift: a giant's weapon resting on the sand is dragged,
	# not hauled up, and the arm straining at it no longer hoists its wielder off his feet.
	F.y = minf(F.y, (fore.nominal_mass + upper.nominal_mass * 0.5) * gravity + 0.45 * body_mass * gravity * s_arm)
	fore.apply_impulse(F * dt, hand_w - fore.global_position)
	if on_ground:
		torso.apply_central_impulse(Vector3(-F.x * dt * 0.35, 0, -F.z * dt * 0.35))
	else:
		# In the air nothing under him takes the arm's push: it is his own, all of it back on the
		# trunk (a two-handed weapon held out in a jump flew him metres up and aside).
		torso.apply_central_impulse(-F * dt)
	if w and w.holder == self and not w.is_shield:
		_keep_weapon_out(w, dt)

## An arm never passes through its own chest or head (the body's parts do not collide with each
## other): the elbow, the forearm and the hand are pushed back out of the torso and the head,
## out the front, or out to the arm's own side if they are behind the middle.
const ARM_OUT_K := 900.0
const UPPER_OUT := 4.0   # the upper arm's middle pushed out of the drawn trunk this much harder
func _keep_arm_out(side: String, dt: float) -> void:
	if hand_on_head[side]:
		return
	var nc := Greedy.core()
	if nc != null and Greedy.arm_ok and grown == 1.0:
		_keep_arm_out_nc(nc, side, dt)
		return
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	var out_x := -1.0 if side == "R" else 1.0
	var sculpt = _trunk_sculpt(side)
	var up_t: Transform3D = up.global_transform
	# [the part, the point, where along the part it is (its frame's y: how thick it is there)]
	var pts := [[up, up_t * Vector3(0, -up.half_ext.y, 0), -up.half_ext.y]]
	# The middle of the upper arm too, but not with both hands on a haft: reaching across the
	# chest for the other end of it, the off arm's lies along the front of the chest, at the
	# box's corner by the shoulder, and pushed out from there all the time it twisted the haft
	# off the mouse (a longsword aimed out to the right stood 69 degrees short of it). Kept out
	# of the drawn trunk, its lower half too (the elbow's end of it went in first).
	if not two_handed:
		pts.append([up, up.global_position, 0.0])
		if sculpt != null:
			pts.append([up, up_t * Vector3(0, -0.5 * up.half_ext.y, 0), -0.5 * up.half_ext.y])
	if not fo.severed:
		pts.append_array([[fo, fo.global_position, 0.0], [fo, hand_world(side), hand_point.y]])
	# Each limb is drawn seated on its joint (_seat_drawing): by as much as the joint has given,
	# toward the socket. Where it is drawn is what is kept out of the drawn trunk.
	var seat := {up: Vector3.ZERO, fo: Vector3.ZERO}
	if sculpt != null and up.joint != null:
		seat[up] = torso.global_transform * up.pa - up_t * up.ca
		if fo.joint != null and not fo.severed:
			seat[fo] = (seat[up] as Vector3) + up_t * fo.pa - fo.global_transform * fo.ca
	for body in [torso, head]:
		if body.severed:
			continue
		var bt: Transform3D = body.global_transform
		var bi := bt.affine_inverse()
		var bq = null   # (its turn: asked only where a point is in it)
		var e: Vector3 = body.half_ext + Vector3(0.02, 0.0, 0.02) * Sb
		var drawn: bool = body == torso and sculpt != null
		for pp in pts:
			var l: Vector3 = bi * (pp[1] as Vector3)
			var push: Vector3
			if drawn:
				# Out of the trunk as it is drawn, the limb as thick as it is drawn there (_outline).
				l = bi * ((pp[1] as Vector3) + (seat[pp[0]] as Vector3))
				push = _limb_out(sculpt, l, pp[0], pp[2])
				if push == Vector3.ZERO:
					continue
			else:
				if absf(l.x) >= e.x or absf(l.y) >= e.y or absf(l.z) >= e.z:
					continue
				var front := e.z - l.z
				var aside := e.x - l.x * out_x
				push = Vector3(0, 0, front) if front < aside or l.z > 0.0 else Vector3(out_x * aside, 0, 0)
			var part: VoxelPart = pp[0]
			if bq == null:
				bq = PD.quat_of(body)
			var v_out := ((bq as Quaternion) * push.normalized()).dot(part.velocity_at(pp[1]) - body.velocity_at(pp[1]))
			var m_eff: float = (0.0 if fo.severed else fo.nominal_mass) + up.nominal_mass * 0.5 + (weapons[side].mass if weapons[side] else 0.0)
			# A soft, critically damped push (a stiff one fought a two-handed grip and set the
			# hands buzzing at the hilt). The upper arm's own middle (not with two hands on a haft)
			# harder, out of the drawn trunk: pushed there it has the whole arm and its weapon to
			# turn about the shoulder, and soft it lagged into the chest through a stroke across him.
			var k_out := ARM_OUT_K * (UPPER_OUT if drawn and part == up and float(pp[2]) > -0.75 * up.half_ext.y else 1.0)
			var acc: float = push.length() * k_out - minf(0.0, v_out) * 2.0 * sqrt(k_out)
			var jo: Vector3 = (bq as Quaternion) * push.normalized() * acc * m_eff * dt
			part.apply_impulse(jo, (pp[1] as Vector3) - part.global_position)
			body.apply_central_impulse(-jo)   # (the arm pushes off his own body, not off the air)
	_keep_hand_front(side, dt)

## _keep_arm_out in the C++ core (VoxelCore.keep_arm_out): what the script knows of him is handed over (the thickness each limb is
## drawn with, where the cuirass lies, his masses), the pushes are the same to the bit (tests/test_native.gd).
func _keep_arm_out_nc(nc, side: String, dt: float) -> void:
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	var sculpt = _trunk_sculpt(side)
	var drawn_on: bool = sculpt != null
	var b: Array = _plate_band_now() if drawn_on else _NO_BAND
	var rec: Array = _arm_rec(side) if drawn_on else _NO_REC
	nc.keep_arm_out(up, fo, torso, head, up.half_ext, torso.half_ext, head.half_ext, hand_point, -1.0 if side == "R" else 1.0, S, dt, two_handed, fo.severed, torso.severed, head.severed, up.nominal_mass, fo.nominal_mass, weapons[side].mass if weapons[side] else 0.0, ARM_OUT_K, UPPER_OUT, drawn_on, sculpt if drawn_on else _NO_SCULPT, b[0], b[1], b[2], rec[0], rec[1], rec[2], rec[3], LIMB_PLATE, up.joint != null, fo.joint != null, up.pa, up.ca, fo.pa, fo.ca)
	_keep_hand_front(side, dt)

## What of him his arms are kept out of is what is drawn of him (user: his arms went in through
## his armour and his chest as he swung; kept out of the trunk's box, a hand narrower than the
## chest is drawn at the shoulders, the limbs taken as points, an arm swung across him sank a
## hand's breadth into the chest, more in armour): the trunk as the new look sculpts his build
## (its outline by fine row and way round its line, FineBody), with a cuirass's thickness on it
## where he wears one, and each limb a ball as thick as it is drawn there, its own plates on. Read
## off the build's sculpt, not off what is drawn: the same in every look, with a screen or without,
## so the fight does not change with how he is drawn. A man of no such sculpt (a beast) keeps the
## box. The rows of the sculpt he is not in (it fills them from the nearest) are left out.
const TRUNK_PLATE := 2.0   # a cuirass's shell off the chest, fine voxels (as FineArmor lays it)
const LIMB_PLATE := 1.5    # a manica's or a vambrace's off the arm
static var _sculpts := {}  # build|part|voxel -> outline (shared: read, never changed)
var _outlines := {}        # part name -> [build, voxel, outline or null]
func _outline(p: VoxelPart):
	var key := String(p.part_name)
	var vox := p.vf * p.part_scale
	var pref = get("build_pref")
	var have = _outlines.get(key)
	if have is Array and have[0] == pref and is_equal_approx(float(have[1]), vox):
		return have[2]
	var o = null
	if Physique.applies(self, "human"):
		var bn := Physique.build_of(self)
		var ck := "%s|%s|%.6f" % [bn, key, vox]
		if _sculpts.has(ck):
			o = _sculpts[ck]
		else:
			var tpl := FineBody.for_build(bn)
			var b = tpl.get("builds", {}).get(bn)
			var pd = (b.get("parts", {}) as Dictionary).get(key) if b is Dictionary else null
			if pd is Dictionary and pd.get("prof") is Array and pd.get("cells") is Array and not (pd.prof as Array).is_empty():
				var na := int(tpl.get("na", 32))
				var margin := int(tpl.get("margin", 10))
				var fsz := vox / float(int(tpl.get("res", 2)))
				var k := vox / 0.0275   # (the sculpt is laid out for a voxel of 0.0275)
				# (The outline kept for the fight where the sculpt has one, tools/gen_fine_body.py "keep":
				# his broad forms, which a muscle drawn fuller since does not change.)
				var kept: bool = pd.get("keep") is Array and pd.get("keep_rows") is Array and not (pd.keep as Array).is_empty()
				var prof: Array = pd.keep if kept else pd.prof
				var flat := PackedFloat32Array()
				var mean := PackedFloat32Array()
				for row in prof:
					var s := 0.0
					for v in row:
						flat.append(float(v) * k)
						s += float(v) * k
					mean.append(s / float(maxi(1, (row as Array).size())))
				var lo_r := 1 << 20
				var hi_r := -(1 << 20)
				if kept:
					lo_r = int(pd.keep_rows[0])
					hi_r = int(pd.keep_rows[1])
				else:
					var cells: Array = pd.cells
					for c in range(1, cells.size(), FineBody.CELL):
						lo_r = mini(lo_r, int(cells[c]))
						hi_r = maxi(hi_r, int(cells[c]))
				if lo_r <= hi_r:
					var ylo := -float(p.grid.y) * vox * 0.5 - float(margin) * fsz
					o = {"prof": flat, "mean": mean, "na": na, "fsz": fsz, "ylo": ylo, "r0": lo_r + margin, "r1": mini(hi_r + margin, prof.size() - 1),
						"y0": ylo + float(lo_r + margin) * fsz, "y1": ylo + float(hi_r + margin + 1) * fsz}
			_sculpts[ck] = o
	_outlines[key] = [pref, vox, o]
	return o

## The trunk's drawn outline his arm `side` is kept out of (_outline), or null (the trunk's box, as
## before): in armour (a cuirass on him, or plates on that arm: there the drawn trunk and arm are a
## hand fuller than the box and the point, bare they are near it), on his feet and his own man.
## Down, flung or limp, his arms go where they fall; while a beast has him (a crocodile's jaws in
## its roll, an ape's grip) or a man holds that arm, the grip has the say over where the arm goes.
func _trunk_sculpt(side: String):
	if state != "stand" or grown != 1.0 or (pinned_arm == side and is_instance_valid(grabbed_by)):
		return null
	if _arm_phase:
		if not _sculpt_memo.has(side):
			_sculpt_memo[side] = _trunk_sculpt_kept(side)
		return _sculpt_memo[side]
	return _trunk_sculpt_worn(side)

## _trunk_sculpt_worn in an arm phase: what his armour makes of the answer (whether his trunk or that arm wears any, and the trunk's outline) is kept while his armour
## stays as it is (_worn_memo, let go with the other such memos in _arm_phase_begin: it was asked of three memos and an outline every arm every step); who has hold of
## him is asked at the moment, as there.
var _worn_memo := {}   # side -> [the trunk's outline, or null where neither his trunk nor that arm wears armour or the trunk has no outline]
func _trunk_sculpt_kept(side: String):
	var k = _worn_memo.get(side)
	if k == null:
		var kept = null
		if _armored_m(torso) or _armored_m(arm[side].upper) or _armored_m(arm[side].fore):
			var od: Dictionary = _outline_m(torso)
			if not od.is_empty():
				kept = od
		k = [kept]
		_worn_memo[side] = k
	if k[0] == null:
		return null
	for m in ["beast_hold", "rolled_by"]:
		if has_meta(m) and is_instance_valid(get_meta(m)):
			return null
	return k[0]

func _trunk_sculpt_worn(side: String):
	if not (_armored_m(torso) or _armored_m(arm[side].upper) or _armored_m(arm[side].fore)):
		return null
	for m in ["beast_hold", "rolled_by"]:
		if has_meta(m) and is_instance_valid(get_meta(m)):
			return null
	var o: Dictionary = _outline_m(torso)
	return null if o.is_empty() else o

## The arms' part of a step (control). What its many askers ask is the same all through it (the
## trunk's outline his arms are kept out of, how thick each limb is drawn, where his cuirass
## lies: nothing in it changes his armour or his build) and is worked out once for all of them:
## asked afresh each time, dozens of times an arm, it was a fifth of a step of a fight (#150).
## Outside it every asker works its answer out as before.
var _arm_phase := false
var _sculpt_memo := {}   # side -> the trunk's outline for that arm, or null
var _limb_memo := {}     # part -> {where along it -> how thick it is drawn there}
var _plate_memo = null   # [from, to, how thick]: the cuirass on the trunk (_plate_band)
var _beast_memo := -1    # whether a beast has hold of him (_beast_has_me), asked once in an arm phase (-1: not yet)
var _armor_memo := {}    # part -> _armored(part), asked once in an arm phase
var _outline_memo := {}  # part -> _outline(part) (or an empty dictionary: none), asked once in an arm phase
## (#298k) What armour makes of those memos is worked out once while his armour stays as it is, not afresh every step: which of his trunk and arms wear armour, the outline each is
## kept out of, the cuirass's band, and for each arm the four of its two limbs (_arm_rec). His build and the scale of his parts are fixed when he is made, and his armour changes only
## by a new list put on a part (_add_armor, set_armor_pieces, the forge's bench): whoever puts one on says so (armor_changed), and the memos are worked out afresh at the next step.
## (A plate knocked off changes no list: nothing of this reads which plates are on.) Three milliseconds of eight armoured men's steps (docs/PERF_RESEARCH.md).
var _armor_ver := 0
var _kc_ver := -1
var _rec_memo := {}      # side -> _arm_rec(side), asked once while his armour stays as it is
func armor_changed() -> void:
	_armor_ver += 1
## An arm phase begins (control): what holds for this step alone is cleared, and what holds while his armour stays as it is (_armor_ver) when it has changed.
func _arm_phase_begin() -> void:
	_arm_phase = true
	_sculpt_memo.clear()
	_limb_memo.clear()
	_beast_memo = -1
	if _kc_ver != _armor_ver:
		_kc_ver = _armor_ver
		_plate_memo = null
		_armor_memo.clear()
		_outline_memo.clear()
		_rec_memo.clear()
		_worn_memo.clear()
const _NO_REC := [_NO_SCULPT, false, _NO_SCULPT, false]
## The two limbs of an arm for the C++ core, as the memos have them: [the upper arm's outline ({} none), whether it wears armour, the forearm's outline, whether it wears armour].
func _arm_rec(side: String) -> Array:
	if not _arm_phase:
		var up0: VoxelPart = arm[side].upper
		var fo0: VoxelPart = arm[side].fore
		return [_outline_m(up0), _armored_m(up0), _outline_m(fo0), _armored_m(fo0)]
	var r = _rec_memo.get(side)
	if r == null:
		var up: VoxelPart = arm[side].upper
		var fo: VoxelPart = arm[side].fore
		r = [_outline_m(up), _armored_m(up), _outline_m(fo), _armored_m(fo)]
		_rec_memo[side] = r
	return r

## _armored and _outline of a part for the C++ core (an arm phase asks them once; outside one, afresh): the outline, or {} where there is none.
func _armored_m(p: VoxelPart) -> bool:
	if not _arm_phase:
		return _armored(p)
	var v = _armor_memo.get(p)
	if v == null:
		v = _armored(p)
		_armor_memo[p] = v
	return v

func _outline_m(p: VoxelPart) -> Dictionary:
	if not _arm_phase:
		var o0 = _outline(p)
		return o0 if o0 != null else _NO_SCULPT
	var v = _outline_memo.get(p)
	if v == null:
		var o = _outline(p)
		v = o if o != null else _NO_SCULPT
		_outline_memo[p] = v
	return v
const _NO_BAND := [INF, -INF, 0.0]   # (_plate_band's answer where he wears no cuirass)
const _NO_SCULPT := {}

## The sculpt's row (fractional, within the rows he is in) at `y` along the part.
static func _sculpt_row(o: Dictionary, y: float) -> float:
	return clampf((y - float(o.ylo)) / float(o.fsz) - 0.5, float(o.r0), float(o.r1))

## How far out from the part's line it is drawn at `y` along it, the way `ang` round it.
static func _sculpt_r(o: Dictionary, y: float, ang: float) -> float:
	var na: int = o.na
	var fr := _sculpt_row(o, y)
	var r0 := int(fr)
	var r1 := mini(r0 + 1, int(o.r1))
	var wr := fr - float(r0)
	var fa := (ang + PI) / TAU * float(na) - 0.5
	var a0f := floorf(fa)
	var wa := fa - a0f
	var a0 := posmod(int(a0f), na)
	var a1 := (a0 + 1) % na
	var pf: PackedFloat32Array = o.prof
	return lerpf(lerpf(pf[r0 * na + a0], pf[r0 * na + a1], wa), lerpf(pf[r1 * na + a0], pf[r1 * na + a1], wa), wr)

## How thick (a ball's radius) limb `p` is drawn at `y` along it (its frame), its plates on: the
## sculpt's own outline there, the mean of the ways round (0: no sculpt, a point as before).
func _limb_r(p: VoxelPart, y: float) -> float:
	if _arm_phase:
		var row = _limb_memo.get(p)
		if row == null:
			row = {}
			_limb_memo[p] = row
		var have = row.get(y)
		if have == null:
			have = _limb_r_now(p, y)
			row[y] = have
		return have
	return _limb_r_now(p, y)

func _limb_r_now(p: VoxelPart, y: float) -> float:
	var o = _outline(p)
	if o == null:
		return 0.0
	var fr := _sculpt_row(o, y)
	var r0 := int(fr)
	var mean: PackedFloat32Array = o.mean
	var r := lerpf(mean[r0], mean[mini(r0 + 1, int(o.r1))], fr - float(r0))
	return r + (LIMB_PLATE * float(o.fsz) if _armored(p) else 0.0)

## A cuirass's thickness on the trunk at `y` (the trunk's frame): over the rows its plates cover
## (and a fine voxel past them), none elsewhere or without one.
var _plate_span := [-1, Vector2.ZERO]   # [the trunk's pieces counted, the plates' rows (y from..to)]
func _plate_pad(y: float) -> float:
	var b := _plate_band_now()
	return 0.0 if y < float(b[0]) or y > float(b[1]) else float(b[2])

func _plate_band_now() -> Array:
	if _arm_phase:
		if _plate_memo == null:
			_plate_memo = _plate_band()
		return _plate_memo
	return _plate_band()

## The cuirass on the trunk: [from, to (along the trunk, its frame), how thick it is]; from above
## to where there is none.
func _plate_band() -> Array:
	var ads: Array = torso.get_meta("armor", [])
	if int(_plate_span[0]) != ads.size():
		var lo := INF
		var hi := -INF
		for ad in ads:
			if _cosmetic(String(ad.id)):
				continue
			for q in ad.pts:
				lo = minf(lo, (q as Vector3).y)
				hi = maxf(hi, (q as Vector3).y)
		_plate_span = [ads.size(), Vector2(lo, hi)]
	var span: Vector2 = _plate_span[1]
	var o = _outline(torso)
	if o == null or span.x > span.y:
		return [INF, -INF, 0.0]
	var vox := torso.vf * torso.part_scale
	return [span.x - vox, span.y + vox, TRUNK_PLATE * float(o.fsz)]

## How far (the trunk's frame) a ball of radius `r` round `l` (the trunk's frame) has to go to be
## out of the trunk as it is drawn (`o`, _outline): straight out from its line. ZERO when it is.
static func _out_of_trunk(o: Dictionary, l: Vector3, r: float) -> Vector3:
	if l.y < float(o.y0) - r or l.y > float(o.y1) + r:
		return Vector3.ZERO
	var d := Vector2(l.x, l.z).length()
	var pen := _sculpt_r(o, l.y, atan2(l.z, l.x)) + r - d
	if pen <= 0.0:
		return Vector3.ZERO
	return (Vector3(l.x, 0.0, l.z) / d if d > 1e-4 else Vector3(0, 0, 1)) * pen

## How far a ball as thick as limb `p` is drawn at `y` along it, its plates on, has to go from `l`
## (the trunk's frame) to be out of the trunk as it is drawn (`o`), with his cuirass on it there.
## (The C++ core's, when it is built: asked for every point of both arms every step.)
func _limb_out(o: Dictionary, l: Vector3, p: VoxelPart, y: float) -> Vector3:
	var nc := Greedy.core()
	if nc:
		var b := _plate_band_now()
		return nc.sculpt_out(o, l, _limb_r(p, y), b[0], b[1], b[2])
	return _out_of_trunk(o, l, _limb_r(p, y) + _plate_pad(l.y))

var wedged := {"R": 0.0, "L": 0.0}   # how long a free hand has been caught behind the back (s); < 0: passing through
func _unwedge(side: String, dt: float, yaw_q: Quaternion, t_pos: Vector3) -> void:
	var fo: VoxelPart = arm[side].fore
	if fo.severed:
		return
	var hl: Vector3 = yaw_q.inverse() * (hand_world(side) - t_pos)
	var te: Vector3 = torso.half_ext * grown
	var behind: bool = hl.z < -0.7 * te.z and absf(hl.x) < te.x + 0.15 * S and hl.y > -te.y - 0.12 * S and hl.y < te.y + 0.2 * S   # (from the hips up: a hand down at the thigh is no matter)
	var free_hand: bool = state == "stand" and not weapons[side] and not (side == two_off() and two_handed) and not throwing[side] and held_item == null
	if wedged[side] < 0.0:
		wedged[side] = minf(0.0, wedged[side] + dt)
		if hl.z > te.z or wedged[side] >= 0.0 or not free_hand:
			wedged[side] = 0.0
			for p in [torso, by_name["thigh" + side], by_name["thigh" + ("L" if side == "R" else "R")]]:
				if not p.severed:
					fo.remove_collision_exception_with(p)
		return
	if not (behind and free_hand):
		wedged[side] = 0.0
		return
	wedged[side] += dt
	if wedged[side] > 0.05:
		wedged[side] = -0.6
		# (The three parts it keeps its fist from catching on: built where they are used, not every step.)
		for p in [torso, by_name["thigh" + side], by_name["thigh" + ("L" if side == "R" else "R")]]:
			if not p.severed:
				fo.add_collision_exception_with(p)

## How far (world) `p` has to go forward to be out in front of the body: in front of the chest
## across its width, and beside it no further back than its middle. Zero when it is already.
func _out_front(p: Vector3) -> Vector3:
	var bt: Transform3D = torso.global_transform
	var l: Vector3 = bt.affine_inverse() * p
	var e: Vector3 = torso.half_ext
	if l.y < -e.y - 0.25 * Sb or l.y > e.y + 0.35 * Sb:
		return Vector3.ZERO
	var ax := absf(l.x)
	# In front of the chest across its width; beside it, no further back than its middle; out past
	# the flank, free. The bound slides from one to the next as the hand goes out (it stepped from
	# the chest's front to behind its middle at the flank's edge, and to nothing a hand further
	# out: a two-handed stroke across from the far side shook there, its off hand let go and took
	# hold again and again, and it fell short, user).
	var zmin := lerpf(e.z + 0.06 * Sb, -0.2 * e.z, smoothstep(e.x - 0.02 * Sb, e.x + 0.12 * Sb, ax))
	zmin = lerpf(zmin, -e.z - 0.6 * Sb, smoothstep(e.x + 0.14 * Sb, e.x + 0.3 * Sb, ax))
	if l.z >= zmin:
		return Vector3.ZERO
	return bt.basis.orthonormalized() * Vector3(0, 0, (zmin - l.z) * grown)

## Nor does a hand ever go round behind his back: an empty hand knocked or dragged there stayed
## at the small of the back as if tied (user, more than once), a hand from the hips to the
## shoulders behind the back's plane is pushed out to its own side and on round to the front.
## (Not a throw drawing back over the shoulder, which is above it, nor while something holds him.)
func _keep_hand_front(side: String, dt: float) -> void:
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	# Only while he has his body to himself, on his feet or getting up: lying, flung or torn, a
	# hand pushed round against what pins it put the energy into his flight (a man an ape tore
	# and threw went up at 21 m/s).
	# (Staggering on his feet, a hand pushed round fought the ape or giant that had him: only
	# getting up is always put right.)
	if torso.severed or not (state == "stand" or state == "rising") or (state == "stand" and stagger > 0.35) or torso.linear_velocity.length() > 3.0 or (throwing[side] and fo.global_position.y > torso.global_position.y) or (pinned_arm == side and is_instance_valid(grabbed_by)) or (has_meta("beast_hold") and is_instance_valid(get_meta("beast_hold"))):
		return
	# Not while a beast has hold of him (an ape's grip, a croc's jaws, a python's coils: they have
	# their own say over where his arms go, and the push fought them). Only then: off whenever a
	# beast was near him, it was off for a beast's whole bout, and his hands went round behind his
	# back with the sword in them and stayed there (user, against a crocodile).
	if _beast_has_me():
		return
	var nc := Greedy.core()
	if nc != null and Greedy.arm_ok and grown == 1.0:
		var haft: bool = side == two_off() and two_handed and weapon_joints[side] != null
		nc.keep_hand_front(up, fo, torso, up.half_ext, torso.half_ext, hand_point, -1.0 if side == "R" else 1.0, S, dt, fo.severed, up.nominal_mass, fo.nominal_mass, weapons[side].mass if weapons[side] else 0.0, weapons[two_side].mass * 0.5 if haft and weapons[two_side] else 0.0, ARM_OUT_K)
		return
	var out_x := -1.0 if side == "R" else 1.0
	var bt: Transform3D = torso.global_transform
	var inv := bt.affine_inverse()
	var bq := PD.quat_of(torso)
	var e: Vector3 = torso.half_ext
	var pts := [[up, up.global_transform * Vector3(0, -up.half_ext.y, 0)]]
	if not fo.severed:
		pts.append([fo, hand_world(side)])
	# The hand on the haft beside the weapon hand (two hands, across to the other side) is brought
	# round the front, not out to its own side: that way lay across the small of the back (user:
	# H with a mace held low to the right, the off hand on the haft behind the right hip).
	var on_haft: bool = side == two_off() and two_handed and weapon_joints[side] != null
	for pp in pts:
		var l: Vector3 = inv * (pp[1] as Vector3)
		if l.z > -e.z or absf(l.x) > e.x + 0.12 * Sb or l.y < -e.y - 0.1 * Sb or l.y > e.y + 0.25 * Sb:
			continue
		# Out past the hip or the flank on the side it is on, and on forward: a hand gone round
		# behind the other hip is not dragged back across the small of the back (nor pushed
		# straight on into the buttock and thigh, which it knocks against), it comes out round
		# that side.
		var sx: float = signf(l.x) if absf(l.x) > 0.3 * e.x else out_x
		var push := Vector3(sx * maxf(0.0, e.x + 0.16 * Sb - l.x * sx), 0.0, maxf(0.0, -0.3 * e.z - l.z))
		if push.length_squared() < 1e-8:
			continue
		var part: VoxelPart = pp[0]
		var dir: Vector3 = bq * push.normalized()
		var v_out := dir.dot(part.velocity_at(pp[1]) - torso.velocity_at(pp[1]))
		var m_eff: float = (0.0 if fo.severed else fo.nominal_mass) + up.nominal_mass * 0.5 + (weapons[side].mass if weapons[side] else 0.0) + (weapons[two_side].mass * 0.5 if on_haft and weapons[two_side] else 0.0)
		var acc: float = minf(push.length(), 0.3 * Sb) * ARM_OUT_K - minf(0.0, v_out) * 2.0 * sqrt(ARM_OUT_K)
		var jo: Vector3 = dir * acc * m_eff * dt
		part.apply_impulse(jo, (pp[1] as Vector3) - part.global_position)
		torso.apply_central_impulse(-jo)

## The elbow never stands up over its own shoulder with the hand hanging below it (user, an
## image: a haft in both hands, the off arm's elbow up by the head and its forearm folded down
## across the face; the arms jammed there and the strokes went stiff). The elbow lies on a circle
## round the line from the shoulder to the hand, and the arm turns freely about that line: in a
## wide stroke it went up over the top to the inner side, where it leans on the head, and nothing
## brought it back (its own weight takes it further in toward the neck, and the drives, which ask
## for an elbow down and out, push it the short way there, through the head; with every drive of
## the arm off it stayed as it was). So an elbow higher than the shoulder and the hand allow is
## turned about the line, always the one way round: up over the top to the arm's own outer side
## and on down, the harder the further over it is. The hand stays where it is (it is on the line).
## Not a hand raised (a high guard, a blow from overhead, a throw drawn back): there the elbow is
## under the hand.
const ELBOW_OVER := 0.06        # the elbow this far over the shoulder is level with it still (of S)
const ELBOW_OVER_HAND := 0.04   # or this far over the hand, where that is the higher
const ELBOW_SOFT := 0.03        # the push begins this far under that
const ELBOW_LOW_K := 900.0
static var elbow_low_on := true   # (probes: off, to see the arms as they were)
func _keep_elbow_low(side: String, dt: float) -> void:
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	if not elbow_low_on or S >= 1.6 or fo.severed or fo.hanging or up.hanging or fo.fractured or up.fractured:
		return
	# Only while he has his body to himself, on his feet (as _keep_hand_front).
	if torso.severed or not alive or limp or not (state == "stand" or state == "rising") or (state == "stand" and stagger > 0.35) or torso.linear_velocity.length() > 3.0 or throwing[side] or (pinned_arm == side and is_instance_valid(grabbed_by)) or _beast_has_me():
		return
	var nc := Greedy.core()
	if nc != null and Greedy.arm_ok and grown == 1.0:
		nc.keep_elbow_low(up, fo, torso, up.pa, fo.pa, hand_point, side == "R", S, dt, up.nominal_mass, fo.nominal_mass, ELBOW_OVER, ELBOW_OVER_HAND, ELBOW_SOFT, ELBOW_LOW_K)
		return
	var bt: Transform3D = torso.global_transform
	var up_b: Vector3 = bt.basis.y.normalized()
	var sh: Vector3 = bt * up.pa
	var el: Vector3 = up.global_transform * fo.pa
	var hd: Vector3 = hand_world(side)
	var over := (el - sh).dot(up_b) - (maxf(ELBOW_OVER * S, (hd - sh).dot(up_b) + ELBOW_OVER_HAND * S) - ELBOW_SOFT * S)
	if over <= 0.0:
		return
	var n: Vector3 = hd - sh
	if n.length_squared() < 0.0025 * S * S:
		return
	n = n.normalized()
	# The circle's top, and the way round from it: out to the arm's own side, forward where the
	# line itself runs out that way.
	var top: Vector3 = up_b - n * up_b.dot(n)
	var r: Vector3 = (el - sh) - n * (el - sh).dot(n)
	if top.length_squared() < 0.0225 or r.length_squared() < 0.0016 * S * S:
		return
	top = top.normalized()
	var way: Vector3 = n.cross(top)
	if way.dot(bt.basis * Vector3(-1.0 if side == "R" else 1.0, 0.0, 0.5)) < 0.0:
		way = -way
	var rh: Vector3 = r.normalized()
	var t: Vector3 = (way * rh.dot(top) - top * rh.dot(way)).normalized()
	var v_t := t.dot(up.velocity_at(el) - torso.velocity_at(el))
	var m_eff: float = (up.nominal_mass + fo.nominal_mass) * 0.5
	var acc: float = minf(over, 0.25 * S) * ELBOW_LOW_K - minf(0.0, v_t) * 2.0 * sqrt(ELBOW_LOW_K)
	var j: Vector3 = t * acc * m_eff * dt
	up.apply_impulse(j, el - up.global_position)
	torso.apply_central_impulse(-j)   # (the arm turns against his own body, not against the air)

## Whether a beast has hold of him now: an ape's grip, a crocodile's jaws in its roll, a python's
## coils round him.
func _beast_has_me() -> bool:
	if _arm_phase:
		if _beast_memo < 0:
			_beast_memo = 1 if _beast_has_me_now() else 0
		return _beast_memo == 1
	return _beast_has_me_now()

func _beast_has_me_now() -> bool:
	for m in ["beast_hold", "rolled_by"]:
		if has_meta(m) and is_instance_valid(get_meta(m)):
			return true
	if Combat.current != null and kind != "beast":
		for o in Combat.current.beasts():   # (the beasts of Combat.fighters, picked out once a step)
			if o != self and is_instance_valid(o) and o.alive:
				var h = o.get("hug")
				if h is Dictionary and h.get("target") == self:
					return true
	return false

## Where a bow or a crossbow points: at the player's crosshair (aimAt), a bot's target (gaze),
## or straight ahead. A bow lies with the arrow (+x) on that line and the stave upright; a
## crossbow's stock (+y) is on it. Slewed at the weapon's rate, like any held weapon.
func _shoot_point(inp: Dictionary) -> Vector3:
	if inp.get("aimAt") is Vector3:
		return inp.aimAt
	if gaze != null:
		return gaze
	return torso.global_position + Vector3(sin(yaw), 0.3, cos(yaw)) * 10.0

func _shoot_pitch(inp: Dictionary) -> float:
	var d := _shoot_point(inp) - (torso.global_position + Vector3(0, 0.3 * S, 0))
	return atan2(d.y, Vector2(d.x, d.z).length())

func _shooter_aim(side: String, w: Weapon, inp: Dictionary, yaw_q: Quaternion, dt: float) -> Quaternion:
	var from := hand_world(side)
	var dir := _shoot_point(inp) - from
	if dir.length_squared() < 1e-4:
		dir = yaw_q * Vector3(0, 0, 1)
	dir = dir.normalized()
	var side_v := dir.cross(UP)
	if side_v.length_squared() < 1e-4:
		side_v = yaw_q * Vector3(1, 0, 0)
	side_v = side_v.normalized()
	var up_v := side_v.cross(dir).normalized()
	var desired: Quaternion
	if is_bow(w):
		# x along the shot, y the stave (tipped a little, as archers cant it), z across.
		var stave := up_v.rotated(dir, -0.18)
		desired = PD.quat_from_axes(dir, stave, dir.cross(stave).normalized())
	else:
		desired = PD.quat_from_axes(side_v, dir, side_v.cross(dir).normalized())
	var prev = aim_q[side]
	if prev != null:
		var step := PD.rot_error(desired, prev)
		var wmax := 14.0 * (0.45 + 0.55 * float(handling[side]))
		var rate := step.length() / dt
		if rate > wmax:
			step *= wmax / rate
			var ang := step.length()
			desired = Quaternion(step / ang, ang) * (prev as Quaternion)
	aim_q[side] = desired
	return desired

## The elbow is never asked for inside his own trunk. The forearm's way back from the hand's mark
## put it there for a blade held up before him (in the chest, behind its front, a hand from the
## middle): no arm can get there, and the forearm lay jammed across the chest, the hand a span
## short of its mark, the arm flipping between that and reaching it, and the blades shook. Out of
## the trunk's box (with a little room) by the nearer way, aside to its own side or out in front.
var elbow_face := {"R": "", "L": ""}   # which way the elbow was last put out of the trunk (_elbow_clear)
func _elbow_clear(side: String, shoulder_w: Vector3, e_dir: Vector3, lu: float) -> Vector3:
	var sculpt = _trunk_sculpt(side)
	if sculpt != null:
		return _elbow_off_trunk(side, sculpt, shoulder_w, e_dir, lu)
	var bt: Transform3D = torso.global_transform
	var bi := bt.affine_inverse()
	var e: Vector3 = torso.half_ext + Vector3(0.05, 0.0, 0.05) * Sb
	var out_x := -1.0 if side == "R" else 1.0
	var d := e_dir
	for i in 2:
		var l: Vector3 = bi * (shoulder_w + d * lu)
		if absf(l.x) >= e.x or absf(l.z) >= e.z or absf(l.y) >= e.y:
			if i == 0:
				elbow_face[side] = ""
			break
		var front := e.z - l.z
		var aside := e.x - l.x * out_x
		# Kept to the face it was put out by till the other is clearly nearer: flipped between
		# them step to step where both were near, the arm was thrown from one to the other.
		var face: String = elbow_face[side]
		if face == "" or (face == "front" and aside < front - 0.06 * Sb) or (face == "aside" and front < aside - 0.06 * Sb):
			face = "front" if front < aside else "aside"
		elbow_face[side] = face
		if face == "front":
			l.z = e.z
		else:
			l.x = out_x * e.x
		var nd: Vector3 = (bt * l) - shoulder_w
		if nd.length_squared() < 1e-8:
			break
		d = nd.normalized()
	return d

## The elbow asked for where the upper arm, as thick as it is drawn, lies out of the trunk as it is
## drawn (_outline) from its middle down to the elbow: the elbow moved out (straight out from the
## trunk's line) as far as the deepest of it is in, the shoulder where it is. (Its half by the
## shoulder is in the shoulder's own flesh: that is where it grows out of him.) Swung across him,
## the arm's middle went a hand's breadth into the chest drawn round it.
func _elbow_off_trunk(side: String, sculpt: Dictionary, shoulder_w: Vector3, e_dir: Vector3, lu: float) -> Vector3:
	var nc0 := Greedy.core()
	if nc0 != null and Greedy.arm_ok and grown == 1.0:
		var rec0: Array = _arm_rec(side)
		var b0: Array = _plate_band_now()
		return nc0.elbow_off(torso, sculpt, rec0[0], rec0[1], shoulder_w, e_dir, lu, b0[0], b0[1], b0[2], LIMB_PLATE)
	var bt: Transform3D = torso.global_transform
	var bi := bt.affine_inverse()
	var up: VoxelPart = arm[side].upper
	var nc := Greedy.core()
	if nc:
		var b := _plate_band_now()
		return nc.sculpt_elbow(sculpt, bt, bi, shoulder_w, e_dir, lu, _limb_r(up, lu * (0.5 - 0.5)), _limb_r(up, lu * (0.5 - 0.75)), _limb_r(up, lu * (0.5 - 1.0)), b[0], b[1], b[2])
	var d := e_dir
	for i in 3:
		var move := Vector3.ZERO
		for t: float in [0.5, 0.75, 1.0]:
			var l: Vector3 = bi * (shoulder_w + d * (lu * t))
			var push: Vector3 = _out_of_trunk(sculpt, l, _limb_r(up, lu * (0.5 - t)) + _plate_pad(l.y)) / t
			if push.length_squared() > move.length_squared():
				move = push
		if move == Vector3.ZERO:
			break
		var nd: Vector3 = d * lu + bt.basis * move
		if nd.length_squared() < 1e-8:
			break
		d = nd.normalized()
	return d

## The hand's goal moved out (straight out from the trunk's line) until the arm reaching it lies
## out of the trunk as it is drawn, as thick as it is drawn: `straight`, the whole arm along the
## line from the shoulder (the upper arm from its middle, and the forearm); else the forearm along
## the line from the elbow.
func _hand_off_trunk(side: String, sculpt: Dictionary, shoulder_w: Vector3, elbow_w: Vector3, goal: Vector3, lu: float, lf: float, straight: bool) -> Vector3:
	var nc0 := Greedy.core()
	if nc0 != null and Greedy.arm_ok and grown == 1.0:
		var rec0: Array = _arm_rec(side)
		var fo0: VoxelPart = arm[side].fore
		var b0: Array = _plate_band_now()
		return nc0.hand_off(torso, sculpt, rec0[0], rec0[1], rec0[2], rec0[3], shoulder_w, elbow_w, goal, lu, lf, straight, fo0.severed, S, b0[0], b0[1], b0[2], LIMB_PLATE)
	var bt: Transform3D = torso.global_transform
	var bi := bt.affine_inverse()
	var up: VoxelPart = arm[side].upper
	var fo: VoxelPart = arm[side].fore
	if fo.severed:
		return goal
	var from := shoulder_w if straight else elbow_w
	var nc := Greedy.core()
	if nc:
		# [how far along the line, how thick the limb is drawn there] a mark, as below.
		var mk := PackedFloat64Array([lu * 0.5, _limb_r(up, 0.0), lu * 0.75, _limb_r(up, -0.25 * lu), lu, _limb_r(up, -0.5 * lu), lu + lf * 0.5, _limb_r(fo, 0.0)]) if straight else PackedFloat64Array([lf * 0.35, _limb_r(fo, 0.15 * lf), lf * 0.7, _limb_r(fo, -0.2 * lf)])
		var b := _plate_band_now()
		return nc.sculpt_hand(sculpt, bt, bi, from, goal, S, mk, b[0], b[1], b[2])
	# [how far along the line, the part, where along the part]
	var marks := [[lu * 0.5, up, 0.0], [lu * 0.75, up, -0.25 * lu], [lu, up, -0.5 * lu], [lu + lf * 0.5, fo, 0.0]] if straight else [[lf * 0.35, fo, 0.15 * lf], [lf * 0.7, fo, -0.2 * lf]]
	var g := goal
	for i in 3:
		var span := (g - from).length()
		if span < 0.05 * S:
			break
		var dirv := (g - from) / span
		var move := Vector3.ZERO
		for mk in marks:
			var dist: float = minf(float(mk[0]), span)
			var l: Vector3 = bi * (from + dirv * dist)
			var push: Vector3 = _out_of_trunk(sculpt, l, _limb_r(mk[1], float(mk[2])) + _plate_pad(l.y)) * (span / dist)
			if push.length_squared() > move.length_squared():
				move = push
		if move == Vector3.ZERO:
			break
		g += bt.basis * move
	return g

## The elbow's direction from the shoulder (a direction in the body's frame): kept on its own
## side of the body (at most 0.22 S across the shoulder line) and at most 0.28 S above the
## shoulder (high enough for an overhead blow), the same for both arms, mirrored.
## `drop`: how far under the elbow the hand is to hang (m; a hand over its elbow, negative). An
## elbow is up over its shoulder only under a hand that is up: with the hand to hang from it, it
## is level with the shoulder at most (ELBOW_LEVEL), and what the two caps take goes forward, the
## elbow out in front of the chest. (A blade aimed down across him from a hand held over at the
## other side asked the forearm, in line with it, back up toward his own shoulder's side; kept
## from crossing the chest, the elbow was sent up instead, to the height of the head in front of
## his face, the forearm hanging down across it: user, an image.)
const ELBOW_LEVEL := 0.02   # of S: how far over the shoulder an elbow goes with its hand under it
func _elbow_dir(side: String, e_local: Vector3, lu: float, t_rot: Quaternion, drop := -INF) -> Vector3:
	var flip := side == "L"
	if flip:
		e_local.x = -e_local.x
	var cx := 0.22 * S / lu
	var cy := lerpf(0.28, ELBOW_LEVEL, smoothstep(-0.06 * S, 0.02 * S, drop if elbow_low_on else -INF)) * S / lu
	e_local = _limit_dir(e_local.normalized(), 0, cx)
	e_local = _limit_dir(e_local, 1, cy)
	if e_local.x > cx + 1e-4:
		# (Both caps: what is left of it is forward.)
		e_local.x = cx
		e_local.z = sqrt(maxf(0.0, 1.0 - cx * cx - e_local.y * e_local.y)) * (-1.0 if e_local.z < -0.05 else 1.0)
	if flip:
		e_local.x = -e_local.x
	return (t_rot * e_local).normalized()

## A hand's mark (in the yaw frame, from the torso) moved out of the torso and the head to the
## front of them: neither hand is ever pulled in through its own body.
func _clear_body(target: Vector3, yaw_q: Quaternion, t_pos: Vector3, side := "R") -> Vector3:
	var nc := Greedy.core()
	if nc != null and Greedy.arm_ok and grown == 1.0:
		var fo: VoxelPart = arm[side].fore
		var sculpt = _trunk_sculpt(side)
		var on: bool = sculpt != null and not torso.severed and not fo.severed
		var b: Array = _plate_band_now() if on else _NO_BAND
		var rec: Array = _arm_rec(side) if on else _NO_REC
		return nc.clear_body(target, yaw_q, t_pos, torso, head, torso.half_ext, head.half_ext, S, torso.severed, head.severed, fo.severed, on, sculpt if on else _NO_SCULPT, b[0], b[1], b[2], rec[2], rec[3], LIMB_PLATE, hand_point.y)
	var th: Vector3 = torso.half_ext * grown
	var tz := th.z + 0.09 * S
	if target.y < th.y and target.y > -th.y * 1.1 and absf(target.x) < th.x + 0.05 * S and target.z < tz:
		target.z = tz
	# And out of the trunk as it is drawn, the hand as thick as the arm is drawn there (_outline):
	# beside the chest, by the shoulders and in a cuirass it is fuller than the box.
	var sculpt = _trunk_sculpt(side)
	if sculpt != null and not torso.severed and not arm[side].fore.severed:
		var bt: Transform3D = torso.global_transform
		var l: Vector3 = bt.affine_inverse() * (t_pos + yaw_q * target)
		var push := _limb_out(sculpt, l, arm[side].fore, hand_point.y)
		if push != Vector3.ZERO:
			target += yaw_q.inverse() * (bt.basis * push)
	if not head.severed:
		var hh: Vector3 = head.half_ext * grown
		var hl := yaw_q.inverse() * (head.global_position - t_pos)
		var hz := hl.z + hh.z + 0.09 * S
		if absf(target.x - hl.x) < hh.x + 0.05 * S and absf(target.y - hl.y) < hh.y + 0.05 * S and target.z < hz:
			target.z = hz
	return target

func arm_of(w: Weapon) -> Dictionary:
	return arm.R if weapons.R == w else arm.L

## Caps one component (0 = x, 1 = y) of a unit direction, keeping it a unit direction: the
## other components take up the rest in their own proportion.
static func _limit_dir(e: Vector3, axis: int, mx: float) -> Vector3:
	if e[axis] <= mx:
		return e
	e[axis] = mx
	var rest := sqrt(maxf(0.0, 1.0 - mx * mx))
	var o: Array = [1, 2] if axis == 0 else [0, 2]
	var l := Vector2(e[o[0]], e[o[1]]).length()
	if l < 1e-4:
		e[o[0]] = -rest * 0.8 if axis == 0 else 0.0
		e[o[1]] = -rest * (0.6 if axis == 0 else 1.0)
	else:
		e[o[0]] *= rest / l
		e[o[1]] *= rest / l
	return e

## A held blade never passes through its owner: own parts do not collide with own weapons, so
## when the hand-to-tip line comes inside the torso or head it is pushed back out.
func _keep_weapon_out(w: Weapon, dt: float) -> void:
	var q := PD.quat_of(w)
	var from := w.global_position
	var tip := from + q * Vector3(0, w.reach, 0)
	var base := from + q * Vector3(0, -0.15, 0)
	var ab := tip - base
	for part in [torso, head]:
		if part.severed:
			continue
		var c: Vector3 = part.global_position
		var k := clampf((c - base).dot(ab) / maxf(1e-6, ab.length_squared()), 0.0, 1.0)
		var p := base + ab * k
		var d := p - c
		d.y *= 0.7
		var r := (0.2 if part == head else 0.22) * S
		var dist := d.length()
		if dist >= r or dist < 1e-4:
			continue
		# Welded in the hand, the blade only moves if the forearm goes with it.
		var push: Vector3 = d / dist * ((r - dist) / r * 900.0 * (w.mass + 0.8)) * dt
		w.apply_impulse(push, p - w.global_position)
		if w.welded:
			arm_of(w).fore.apply_impulse(push * 0.6, hand_world("R" if weapons.R == w else "L") - arm_of(w).fore.global_position)
		# And as much back on the body it is pushed off: his own haft over his head could
		# otherwise push him up and up off his feet (a push with nothing pushing back).
		part.apply_central_impulse(-push * (1.6 if w.welded else 1.0))

## A big blade left behind its wielder's back, with the arm too weak to haul it round, is swung
## back over the shoulder after a moment (sooner the heavier it is).
func _unjam_blade(side: String, w: Weapon, fore_q: Quaternion, t_pos: Vector3, t_rot: Quaternion, dt: float) -> void:
	if not w.welded:
		behind_t[side] = 0.0
		return
	var inv := t_rot.inverse()
	var wrot := PD.quat_of(w)
	var tip := inv * (w.global_position + wrot * Vector3(0, w.reach * 0.85, 0) - t_pos)
	var want := (fore_q * grip_q(w)) * Vector3(0, 1, 0)
	var want_l := inv * want
	var heavy := clampf((w.mass - 2.0) / 5.0, 0.0, 1.0)
	var behind := tip.z < -(0.12 - 0.08 * heavy) * S
	behind_t[side] = behind_t[side] + dt if behind else 0.0
	var pulling := want_l.z > -0.2
	if behind_t[side] < ((0.6 - 0.35 * heavy) if pulling else (1.2 - 0.5 * heavy)):
		return
	if not pulling:
		want = t_rot * Vector3(0.15, 0.55, 1).normalized()
	var cur := wrot * Vector3(0, 1, 0)
	var axis := cur.cross(want)
	if axis.length_squared() < 1e-6:
		axis = t_rot * Vector3(0, 1, 0)
	var ang := acos(clampf(cur.dot(want), -1.0, 1.0))
	var av := axis.normalized() * minf(9.0, 5.0 * ang + 2.0) + torso.angular_velocity
	w.angular_velocity = av
	arm[side].fore.angular_velocity = av

## A blade driven into a man (a head, more often than not) could wedge there: pressed into the
## part, or the part's shape made again round it when a cut took voxels out, and the arm
## pulling at it for nothing while it stayed in (user: the sword goes into a head and sticks).
## Pressed into one part of a foe for half a second while the hand is pulling away from it, the
## blade is let through that part for a moment and slides out.
const WEDGE_T := 0.5
func _free_wedged(side: String, w: Weapon, dt: float) -> void:
	var now := time
	for k in range(unwedge.size() - 1, -1, -1):
		var u: Array = unwedge[k]
		if _contact_live(u[0]) and _contact_live(u[1]):
			if now < float(u[2]):
				continue
			# Let the blade slide clear before restoring contacts.
			if now < float(u[3]) and _blade_in((u[0] as Weapon), (u[1] as VoxelPart)):
				u[2] = now + 0.1
				continue
		# Retire either missing endpoint immediately. Valid physics RIDs
		# can forget the pair without reading either world transform.
		if is_instance_valid(u[0]) and is_instance_valid(u[1]):
			(u[0] as Weapon).remove_collision_exception_with(u[1])
		unwedge.remove_at(k)
	var held: Dictionary = wedge_t[side]
	var touched: Array = _touch_w[w] if _touch_frame == Engine.get_physics_frames() and _touch_w.has(w) else w.get_colliding_bodies()
	if touched.is_empty():
		# (Nothing touches the blade, as most steps: none is held. The lines below come to the same, the long way round.)
		if not held.is_empty():
			held.clear()
		return
	var touching := {}
	for b in touched:
		if _contact_live(b) and b is VoxelPart and is_instance_valid(b.fighter) and b.fighter != self:
			touching[b] = true
	for b in held.keys():
		if not touching.has(b):
			held.erase(b)
	if touching.is_empty():
		return
	# Pulling away: the hand's mark is off where the hand is, and away from the part.
	var hw := hand_world(side)
	var goal = hand_lead[side]
	if goal == null:
		return
	var pull: Vector3 = (goal as Vector3) - hw
	if pull.length() < 0.12 * S:
		for b in touching:
			held.erase(b)
		return
	for b in touching:
		if pull.dot((b as VoxelPart).global_position - hw) > 0.0:
			held.erase(b)
			continue
		held[b] = float(held.get(b, 0.0)) + dt
		if float(held[b]) >= WEDGE_T:
			held.erase(b)
			# Only a blade that is in a creature's flesh is wedged in it. One pressed against its skin (a spear aimed at a boar that comes on at it, the hand pushed off its mark and the mark behind
			# the hand for half a second) is merely held off, and was let through the creature's body to its hilt (user: the spear passed through the boar and the basilisk, aimed and no more).
			# A man's release is as it was (the owner's report is of creatures): the same flaw lets a weapon pressed on a man through him, and holding it off there changes how a melee of men goes (tried
			# for a man's and a giant's, #444: an axe pressed on a head ends against his arm and trunk instead of on the head, tests/test_arms; the lead axe's hand goes at 0.88 of the wooden one's where
			# 0.85 is asked, tests/test_heft): the owner's to say.
			if (b as VoxelPart).fighter is Beast and not _blade_in_flesh(w, b):
				continue
			w.add_collision_exception_with(b)
			unwedge.append([w, b, now + 0.35, now + 1.5])

## Whether the weapon is in the flesh of the part, not on it: WEDGE_IN of its points, one every WEDGE_STEP m from the grip to the tip, lie in what the part was made of (a wound's channel as well,
## VoxelPart.in_hull) with that on every side of them, WEDGE_ROUND of a voxel out. The box round the part is no answer (a big beast's stands a hand's breadth off its flesh). Measured on 18 creatures
## that came on at an aimed spear: in 20 of the 21 moments the release was about to be asked the spear was not in the part's flesh at all (it was held off at the skin); the one that was had a spear through a neck.
const WEDGE_STEP := 0.04
const WEDGE_IN := 2
const WEDGE_ROUND := 0.25
static func _blade_in_flesh(w: Weapon, b: VoxelPart) -> bool:
	var a := w.grip_world()
	var tip := w.global_position + PD.quat_of(w) * Vector3(0, w.reach, 0)
	var inv := b.global_transform.affine_inverse()
	var o := WEDGE_ROUND * b.vf * b.part_scale
	var n := maxi(2, int(ceil((tip - a).length() / WEDGE_STEP)))
	var got := 0
	for i in n + 1:
		var lp: Vector3 = inv * a.lerp(tip, float(i) / n)
		if b.drawn_at(lp) and b.in_hull(lp) and b.in_hull(lp + Vector3(o, 0, 0)) and b.in_hull(lp - Vector3(o, 0, 0)) and b.in_hull(lp + Vector3(0, o, 0)) and b.in_hull(lp - Vector3(0, o, 0)) and b.in_hull(lp + Vector3(0, 0, o)) and b.in_hull(lp - Vector3(0, 0, o)):
			got += 1
			if got >= WEDGE_IN:
				return true
	return false

## Whether the blade still runs into the part: the part's box, grown a little, crosses the line
## from the grip to the tip.
static func _blade_in(w: Weapon, b: VoxelPart) -> bool:
	var a := w.grip_world()
	var tip := w.global_position + PD.quat_of(w) * Vector3(0, w.reach, 0)
	var inv := b.global_transform.affine_inverse()
	var la := inv * a
	var lb := inv * tip
	var e: Vector3 = b.half_ext + Vector3.ONE * 0.04
	for i in 9:
		var q := la.lerp(lb, i / 8.0)
		if absf(q.x) < e.x and absf(q.y) < e.y and absf(q.z) < e.z:
			return true
	return false

## The hand moves on a flat pane in front of the body, Half Sword style.
## This fighter's own bodies, kept out of the rays he casts down for the ground.
var _rids: Array[RID] = []
func _own_rids() -> Array[RID]:
	if _rids.is_empty():
		for p: VoxelPart in parts:
			_rids.append(p.get_rid())
	return _rids

## The thigh's turn (against the trunk) and the knee's bend that put the sole at `hf` (from the
## hip, in the trunk's frame), for a leg `l1` + `l2` long: a mark out of reach is reached for.
static func _leg_aim(hf: Vector3, l1: float, l2: float) -> Array:
	var d := hf.length()
	var max_d := (l1 + l2) * 0.985
	if d > max_d:
		hf *= max_d / d
		d = max_d
	if d < 0.05:
		hf = Vector3(0, -0.05, 0)
		d = 0.05
	var dirv := hf / d
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var bend := PI - acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))
	var axis := dirv.cross(Vector3(0, 0, 1))
	axis = Vector3(-1, 0, 0) if axis.length_squared() < 1e-6 else axis.normalized()
	return [Quaternion(Vector3(0, -1, 0), dirv.rotated(axis, a)), bend]

## Where a kick comes down on a man (or a beast) down at his feet, lying, sitting or on his
## knees: the first of him a stride ahead of the kicking hip (rays straight down at a few
## distances), well under the hip; null when there is none, and the kick goes out at hip height
## as a kick. (Not a man on his feet, whose leg stepping forward is low too, unless the kicker is a
## colossus and he a man a third his size; nor a dead one.)
func _stomp_spot(yaw_q: Quaternion):
	var thigh: VoxelPart = by_name["thighR"]
	if thigh.severed:
		return null
	var space := Match.dss(torso)
	var hip: Vector3 = torso.global_position + PD.quat_of(torso) * (thigh.pa as Vector3) * grown
	var fwd: Vector3 = yaw_q * Vector3(0, 0, 1)
	var colossus: bool = bool(mods.get("colossus", false))
	var q := PhysicsRayQueryParameters3D.create(hip, hip, VoxelPart.LAYER_BODY, _own_rids())
	# (A colossus's rays are closer together: a man a third his size between two of them was missed.)
	# (And a giant's go out to each side of the leg's line too: the foot is aimed at what it finds, and a man lying a hand
	# off that one line was not stamped on at all; Polyphemus stood over a man on the sand thirty seconds and took
	# two bites of him, the owner's #137: "giants have a hard time attacking a man on the ground".)
	var side: Vector3 = Vector3.UP.cross(fwd).normalized()
	var wide: Array = STOMP_WIDE if S > STOMP_WIDE_S else [0.0]
	for k in ([0.3, 0.35, 0.4, 0.45, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 0.8] if colossus else [0.3, 0.45, 0.6, 0.75]):
		for w in wide:
			var at: Vector3 = hip + fwd * k * S + side * float(w) * S
			q.from = at
			q.to = at + Vector3(0, -2.0 * S, 0)
			var h := space.intersect_ray(q)
			if h and h.collider is VoxelPart:
				var o = (h.collider as VoxelPart).fighter
				if o != null and o != self and o is Fighter and (o as Fighter).alive and ((o as Fighter).state != "stand" or (colossus and S > float((o as Fighter).S) * COLOSSUS_SMALL)) and float(h.position.y) < hip.y - STOMP_BELOW * S:
					return h.position
	return null
const STOMP_WIDE_S := 1.4                            # (a giant: the stamp looks to each side of the leg's line as well)
const STOMP_WIDE := [0.0, -0.08, 0.08, -0.16, 0.16]  # (x S: how far to each side)

## Whether a kick begun now would come down on a man (a stamp): one lies, sits or kneels on the line of
## the kicking leg, or (for a colossus) stands there, a man a third his size.
func stomp_ready() -> bool:
	return _stomp_spot(Quaternion(UP, yaw)) != null

## The ground under a foot's spot: the sand, or a body lying on it there; `fallback` with
## nothing under it within reach.
func _ground_under(at: Vector3, fallback: float) -> float:
	var h := _ground_ray(Match.dss(torso), Vector3(at.x, torso.global_position.y, at.z))
	return float(h.position.y) if h else fallback

static var lying_ground_on := true   # (a man down and alive, lying still, is ground to a man's foot: _is_dead_ground)
const LYING_GROUND_S := 1.3   # (the rule is a man's over a man's: a giant's feet and legs have their own way with a body on the sand)
static var stoop_hold_on := true     # (the stoop to a man on the sand is held while he is near and the fist already reaches him: _drive_arm)

## The ground under `from`, 2.2 S down: the sand, or a dead man or beast, or a man down, lying still on it.
## A live one standing or charging is not ground (a beast charging under him, or biting at his legs, read as ground
## threw him into the air or sat him on its head), nor a body still on the move.
func _ground_ray(space: PhysicsDirectSpaceState3D, from: Vector3) -> Dictionary:
	var to := from + Vector3(0, -2.2 * S, 0)
	if _ray_all == null:
		_ray_all = PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE, _own_rids())
		_ray_sand = PhysicsRayQueryParameters3D.create(from, to, VoxelPart.LAYER_WORLD)
	_ray_all.from = from
	_ray_all.to = to
	var h := space.intersect_ray(_ray_all)
	if h and not _is_dead_ground(h.collider):
		_ray_sand.from = from
		_ray_sand.to = to
		h = space.intersect_ray(_ray_sand)
	return h
## Its two rays, made once (a new pair for every foot every step was much of what it cost):
## over everything but his own body, and over the sand and the props alone.
var _ray_all: PhysicsRayQueryParameters3D = null
var _ray_sand: PhysicsRayQueryParameters3D = null

func _is_dead_ground(c: Object) -> bool:
	if not (c is VoxelPart):
		return not (c is RigidBody3D)   # the sand and the props
	var p := c as VoxelPart
	if p.linear_velocity.length() > 0.5:
		return false
	var o: Node = p.fighter
	if o == null:
		return p.severed   # a piece cut off, lying there
	# A man lying still on the sand, down and alive, is ground to a man's foot as a dead one is (user, a video: the player did not get over the men lying on the sand and went over on them; only the dead were
	# ground, and a man down was a wall of bones his shins caught on). A beast down is not: it is up in a moment, and charging. Nor is it a giant's rule (a minotaur walking on over a man down was drawn down
	# to the sand at three metres a second, "both soles in the air", his legs sunk to the knee in it: the giant legs' test), nor for a giant down, nor a beast's walking.
	if lying_ground_on and S < LYING_GROUND_S and not (self is Beast) and o is Fighter and not (o is Beast) and (o as Fighter).S < LYING_GROUND_S and (o as Fighter).alive and (o as Fighter).state == "down":
		return true
	return o is Fighter and not (o as Fighter).alive   # (a Beast is a Fighter too)

func hand_target_local(side: String, hp: Dictionary, thrust: float) -> Vector3:
	var sh: Vector3 = shoulder[side]
	var x := -clampf(float(hp.get("x", 0.0)), -2.0, 2.0) * 0.5 * S
	# Both hands on the haft: out to the main hand's own side the other hand has to cross the
	# whole chest to keep its grip, so that way the mark goes only part as far.
	if two_handed and side == two_side and x * sh.x > 0.0:
		x *= 0.5
	var fist := 0.12 if not weapons[side] else 0.0
	var hy := clampf(float(hp.get("y", 0.0)), -1.6, 1.6)
	var y := (-0.08 + (hy * 0.42 if hy >= 0.0 else -0.3 * minf(0.4, -hy) - (0.6 if fist > 0.0 else 0.4) * maxf(0.0, -hy - 0.4))) * S
	var cross: float = maxf(0.0, -float(hp.get("x", 0.0))) if side == "R" else maxf(0.0, float(hp.get("x", 0.0)))
	# A low guard or a blow at a man on the sand: the body leans in and the hands go out ahead
	# of the bent chest (held in under it, they folded the elbow to keep out of it), so the arm
	# stays straight and the point goes down to the sand.
	var low := clampf((-hy - 0.5) / 0.9, 0.0, 1.0) if fist == 0.0 else 0.0
	# A short weapon (a dagger, a stick) has to be taken all the way down to a man on the sand:
	# the shorter it is, the lower the hand goes, the body stooping and the knees bending with it.
	var short := clampf((0.95 - float(weapons[side].reach)) / 0.5, 0.0, 1.0) if weapons[side] and not weapons[side].is_shield else 0.0
	y -= 0.3 * low * short * S
	# Both hands go no lower than the hips: a long blade pointed down from lower than that
	# went into the sand and could not follow the mouse.
	if two_handed and side == two_side:
		y = minf(maxf(y, -0.55 * S), 0.55 * S)
	# "tuck": a hand held in to the body (a bot clutching a wound), not out in front of it.
	var z := (0.40 + fist + thrust * 0.4 + 0.1 * minf(1.0, cross / 1.5) + 0.3 * low + 0.08 * low * short - 0.32 * clampf(float(hp.get("tuck", 0.0)), 0.0, 1.0)) * S
	var d := Vector3(x + (0.1 if side == "R" else -0.1) * S, y, z)
	# Never round behind the back (only a throw is drawn back there on purpose).
	if thrust > -0.5:
		d.z = maxf(d.z, 0.12 * S)
	# A weapon swung (the button held, or a fast stroke) goes out at the end of a straight arm:
	# held in close the elbow had to bend to reach it, and a heavy head folded it further.
	var w_side = weapons[side]
	if w_side and not w_side.is_shield and absf(thrust) < 0.05 and float(swing_reach[side]) > 0.0 and d.length() > 1e-4:
		d = d.normalized() * lerpf(d.length(), maxf(d.length(), arm_reach * 0.92), float(swing_reach[side]))
	# A fist thrown goes out to the end of the arm and a little past it on its way out: short of
	# that, the hand's pull held the elbow bent and the punch never straightened.
	var jkt: float = 1.0 - jab_t[side] / float(jab_len[side])
	d = PD.clamp_len(d, (UPPER_LEN + FORE_LEN) * (JAB_REACH if jkt >= JAB_DRAW and jkt < JAB_BACK else 0.97) * S if fist > 0.0 and jab_t[side] > 0.0 else arm_reach)
	return d + sh

## A thrust's line, kept where it lay in the arena when the stab began (o_w, dir_w, the front
## hand's f_w), as it lies from the body now (o, dir, f: the body's frame). Through the stab
## only (drawn back, driven out, the lunge in behind it): the button held after it, the line
## goes on with him as it lies then (kept in the arena, the hand was dragged off its mark and
## shook as he stepped on past where the stab began).
static func _line_in_body(tl: Dictionary, t_pos: Vector3, yaw_q: Quaternion) -> void:
	if float(tl.t) >= THRUST_DRAW + LUNGE_TIME:
		return
	var inv := yaw_q.inverse()
	if tl.has("o_w"):
		tl.o = inv * ((tl.o_w as Vector3) - t_pos)
		tl.dir = inv * (tl.dir_w as Vector3)
	if tl.has("f_w"):
		tl.f = inv * ((tl.f_w as Vector3) - t_pos)

## The line of a thrust not yet driven, turned toward `at` (the crosshair) from where the hand
## rests, quickly but not in one jump (the crosshair leaps from a man to the wall behind him);
## never back past the shoulders, and not for a mark at the hand itself.
static func _line_to_mark(tl: Dictionary, at: Vector3, t_pos: Vector3, yaw_q: Quaternion, dt: float) -> void:
	var want: Vector3 = yaw_q.inverse() * (at - t_pos) - (tl.o as Vector3)
	if want.length_squared() < 0.04:
		return
	want = want.normalized()
	want.z = maxf(want.z, 0.2)
	want = want.normalized()
	var d: Vector3 = (tl.dir as Vector3).slerp(want, minf(1.0, dt * 12.0)).normalized()
	tl.dir = d
	tl.dir_w = yaw_q * d

## Where the blade should point: elevation from the hand's height, yaw from a pivot behind the
## hand, the edge leading the stroke; slewed at the rate the weapon allows.
## How far along a thrust's line (from `o`, in the body's frame) the hand is now: drawn back
## along it (half an arm, to no nearer than just in front of the chest), then driven out fast
## past the end of the arm (reached from the shoulder `sh`), held there while the button is down.
## Two hands on the haft: `chest_z` is the nearer hand's, which the drawing back is kept off.
func _thrust_ext(tl: Dictionary, o_l: Vector3, sh: Vector3, chest_z := INF, depth := NAN) -> float:
	var d: Vector3 = tl.dir
	var o := o_l - sh
	var reach := arm_reach * 0.98
	var bq := o.dot(d)
	var disc := bq * bq - (o.length_squared() - reach * reach)
	var e_hi := 0.45 * S
	var e_lo := -0.2 * S
	if disc > 0.0:
		var rt := sqrt(disc)
		e_hi = clampf(-bq + rt, 0.0, 0.6 * S)
		e_lo = maxf(-bq - rt, e_hi - 0.5 * S)
	# Always a stab's worth of travel, whichever way the blade points (user: aimed up or down the
	# thrust hardly moved, the hand already near the end of the arm that way): drawn back along
	# the line as far as it takes, to no nearer than just in front of the chest.
	e_lo = minf(e_lo, e_hi - 0.4 * S)
	e_lo = minf(0.0, maxf(e_lo, (0.12 * S - minf(o_l.z, chest_z)) / maxf(d.z, 0.2)))
	# No further back than an arm can draw a hand in a tenth of a second: asked half a metre back,
	# to the chest, the hand got a third of the way there and the drive spent itself catching up
	# with its own mark (the point came on at a walking pace).
	e_lo = maxf(e_lo, -THRUST_CHAMBER * S)
	# Driven a hand past the arm's reach: the straight arm hauls the shoulder after it, the body
	# leaning into the stab as the feet lunge.
	e_hi += THRUST_OVER * S
	# Driven in depth by the player's mouse (the thrust key held): as far along the line as he has
	# pushed it, from where the hand was (0) out to the full lunge (1) or back to the chest (-1);
	# the arm's own pace (hand_lead) is what limits how fast it goes in.
	if not is_nan(depth):
		return e_hi * depth if depth >= 0.0 else -e_lo * depth
	var t: float = tl.t
	if t < THRUST_DRAW:
		return e_lo * smoothstep(0.0, 1.0, t / THRUST_DRAW)
	var k := minf(1.0, (t - THRUST_DRAW) / THRUST_DRIVE)
	return lerpf(e_lo, e_hi, 1.0 - (1.0 - k) * (1.0 - k))

## A limb or a blade asked to turn far at once (an arm hanging at the side, wanted high across
## the body) took the short way, across its own hips and chest, was pushed back out of them
## and stuck there. So such a turn goes round by the front of the body, and the direction
## asked is never more than AIM_AHEAD ahead of where the thing really points: the next step
## from `cur` toward `want` (unit directions, `frame` the body's facing).
## `out_x`: a throwing arm's way (-1 right, 1 left, 0 any other): drawn back past its own shoulder
## (user: the spear's wind-up never drew the arm back: every turn that far was sent round the front
## and stayed there, the hand stretched out ahead) it goes round the outside of the body, up and
## back, which is not through it.
const AIM_AHEAD := 1.6
static func _route_front(cur: Vector3, want: Vector3, frame: Quaternion, out_x := 0.0) -> Vector3:
	var ahead := cur.angle_to(want)
	var go := want
	if ahead > 0.9:
		var mid := frame.inverse() * (cur + want)
		if mid.length_squared() < 0.0025:
			mid = Vector3(0, 0, 1)
		var aside: bool = out_x != 0.0 and mid.normalized().x * out_x > 0.5
		if mid.normalized().z < 0.45 and not aside:
			mid.z = maxf(mid.z, 1.2)
			go = frame * mid.normalized()
	if ahead <= AIM_AHEAD and go == want:
		return want
	var ax := cur.cross(go)
	if ax.length_squared() < 1e-8:
		return want
	return cur.rotated(ax.normalized(), minf(AIM_AHEAD, cur.angle_to(go))).normalized()

## A couched spear lies where it is asked to (the thrust goes where the blade points, so the blade
## has to point where he aims): in two hands the back hand, on its own side of the body, swung the
## point a sixth of a right angle out to the other side (spearaim.gd). The line asked is turned by
## what the spear has lately been missing it by aside, learnt over half a second while it is held
## couched and steady (not driven in a stab, nor thrown, nor swung round fast, nor with him down).
## (Not up and down: there a held haft has two ways to lie, and set off to lift it, it flipped up
## over the head and stayed there.)
func _spear_trued(side: String, w: Weapon, axis: Vector3, dt: float) -> Vector3:
	var fix: float = spear_true[side]
	var a_yaw := atan2(axis.x, axis.z)
	var flat := Vector2(axis.x, axis.z).length()
	if thrust_line[side] == null and not throwing[side] and state == "stand" and held_item == null and flat > 0.75 and w.angular_velocity.length() < 2.5:
		var now: Vector3 = PD.quat_of(w) * Vector3.UP
		var e_yaw := wrapf(a_yaw - atan2(now.x, now.z), -PI, PI)
		if absf(e_yaw) < 0.6 and Vector2(now.x, now.z).length() > 0.7:
			fix = clampf(fix + e_yaw * 2.0 * dt, -0.45, 0.45)
			spear_true[side] = fix
	var y2 := a_yaw + fix
	return Vector3(sin(y2) * flat, axis.y, cos(y2) * flat)

## The pane a hand's mark lies on: 2 across and 1.6 up and down from its middle, and round (the
## ellipse through those four ends: PlayerInput.slide keeps a player's mark on it).
const PANE := Vector2(2.0, 1.6)

## The way a mark on the pane lays a blade, in his own frame (+x his left, +y up, +z ahead):
## tilted off straight ahead toward where the mark lies from the pane's middle, the further the
## further out it is, by a right angle at the pane's rim: straight up at its top, level out to
## the side at its sides, straight down at its foot, and every way between at the rim between
## them. So the blade's point goes the way the mouse goes, whichever way that is and wherever
## the blade stands. (Asked as a turn aside and a lift, the turn aside did nothing to a blade
## stood up or pointed down: raised over his head, it answered nothing to the mouse pulled left
## or right, and stuck there; user, a video.)
static func aim_dir(hx: float, hy: float) -> Vector3:
	var r := Vector2(hx / PANE.x, hy / PANE.y).length()
	if r < 1e-5:
		return Vector3(0, 0, 1)
	var th := minf(r, 1.0) * PI / 2.0
	var az := Vector2(hx, hy).normalized()
	return Vector3(-az.x * sin(th), az.y * sin(th), cos(th))

func weapon_aim(side: String, w: Weapon, target_w: Vector3, t_pos: Vector3, yaw_q: Quaternion, inp: Dictionary, dt: float, cold_arm := false) -> Quaternion:
	if w.design.has("shoots") and not w.design.get("chain"):
		return _shooter_aim(side, w, inp, yaw_q, dt)
	var hy := float(hand_input[side].get("y", 0.15))
	# The blade lies the way the mark lies from the pane's middle (aim_dir): the sweep and the
	# lift both come from the mouse itself, the wrists and forearms carrying the blade round, not
	# from how far the hands can get: in one hand or two, light or heavy, every blade turns as far.
	var axis_l := aim_dir(float(hand_input[side].get("x", 0.0)), hy)
	var outside := 0.0
	if cold_arm:
		var lock: Dictionary = get_meta(&"cold_twist")
		outside = -1.0 if side == "R" else 1.0
		var turn := float(lock.turn)
		# A little outside the shoulder at full bend so the arm does
		# not get wedged against the chest as it returns.
		var angle := turn * deg_to_rad(160.0) * outside
		var bent := Vector3(sin(angle), -float(lock.lower) * turn, cos(angle)).normalized()
		axis_l = axis_l.lerp(bent, minf(1.0, turn * 3.0)).normalized()
		hy = lerpf(hy, -float(lock.lower) * 1.8, turn)
	# (How far it is lifted: right up and right down at the pane's top and foot; the sand stops a
	# long blade short below.)
	var elev := asin(clampf(axis_l.y, -1.0, 1.0))
	var axis := yaw_q * axis_l
	if is_spear(w) and not throw_pose[side]:
		# A spear is held couched, its point on the line the fighter looks along; the mouse
		# moves the point about that line (up for an overhand grip, aside to cover), it does
		# not tilt the shaft up like a sword blade.
		var lk = inp.get("look")
		var base: Vector3 = yaw_q * Vector3(0, 0, 1)
		if lk is Dictionary:
			var pt := clampf(float(lk.get("pitch", 0.0)), -0.9, 0.9) * 0.8
			base = Vector3(sin(float(lk.yaw)) * cos(pt), sin(pt), cos(float(lk.yaw)) * cos(pt))
		var hx := clampf(float(hand_input[side].get("x", 0.0)), -2.0, 2.0)
		axis = base.rotated(Vector3.UP, -hx * 0.6)
		var side_ax := axis.cross(Vector3.UP).normalized()
		if side_ax.length_squared() > 1e-4:
			axis = axis.rotated(side_ax, clampf(hy, -1.6, 1.6) * 0.55).normalized()
		axis = _spear_trued(side, w, axis, dt)
	var ta = thrust_aim[side]
	if ta != null:
		axis = axis.slerp(ta.dir, ta.k).normalized()
	if not throwing[side] and not cold_arm:
		# Nor the blade: it never points back past the shoulders.
		var la_ := yaw_q.inverse() * axis
		if la_.z < -0.15:
			var flat2 := Vector2(la_.x, la_.y)
			var keep := sqrt(maxf(0.0, 1.0 - 0.15 * 0.15))
			flat2 = flat2.normalized() * keep if flat2.length() > 1e-4 else Vector2(0, keep)
			axis = yaw_q * Vector3(flat2.x, flat2.y, -0.15)
	# The line asked for is never far ahead of where the blade really is, nor on a way through
	# the body (see _route_front); kept off the sand below like any other.
	if not throwing[side] and not throw_pose[side]:
		axis = _route_front(PD.quat_of(w) * Vector3.UP, axis, yaw_q, outside)
	if not throwing[side]:
		# A low blow comes down to the sand and skims it instead of ploughing in (a sweep with the
		# tip dug in stuck fast there): the point is let down to just above the ground (a heavy
		# head sags a little below its aim). Measured from where the hand is going, the lowest it
		# gets in the stroke, not where it is on the way: from there the limit climbed as the hand
		# came down and pulled the falling blade back up, braking every chop halfway.
		# Close over the sand only in a chop, the hand coming down fast; a sideways sweep keeps
		# the point higher, as dragged along the sand a long blade stalled in it.
		var hand_low := minf(hand_world(side).y, target_w.y)
		# A chop stays a chop to its end: the hand slows as it comes down onto the man, and taken
		# for a sweep there the point was hauled back up just before it landed.
		chop_mem[side] = maxf(clampf(-target_vel[side].y / (1.5 * S), 0.0, 1.0), float(chop_mem[side]) - dt / 0.6)
		var chop: float = chop_mem[side]
		var margin := lerpf(0.13 + 0.035 * minf(4.0, w.mass), 0.025 + 0.008 * minf(4.0, w.mass), chop)
		if is_spear(w):
			# A spear's point lowered (couched low, or at a man on the sand) stops just over the
			# sand: driven into it, the long haft caught there and would not come back up.
			margin = 0.05 + 0.008 * minf(4.0, w.mass)
		var floor_gap := hand_low - (ground_level + margin * S)
		var reach_w := maxf(0.2, w.reach + 0.04 * S)
		if axis.y < 0.0 and axis.y * reach_w < -floor_gap:
			var ny := clampf(-floor_gap / reach_w, -1.0, 0.0)
			if is_spear(w):
				var hz := Vector3(axis.x, 0, axis.z)
				hz = hz.normalized() if hz.length_squared() > 1e-6 else yaw_q * Vector3(0, 0, 1)
				axis = hz * sqrt(1.0 - ny * ny) + Vector3(0, ny, 0)
			else:
				# What the point cannot go down, it goes forward: it stays as far out to the side
				# as the mouse has it, so along the sand it still goes left and right with the
				# mouse. (Kept on its heading instead, a blade asked nearly straight down swung a
				# quarter turn round for a finger's breadth of the mouse: the heading of a blade
				# that points down is whatever little it leans.)
				var la_f := yaw_q.inverse() * axis
				var level := sqrt(maxf(0.0, 1.0 - ny * ny))
				var lx := clampf(la_f.x, -level, level)
				axis = yaw_q * Vector3(lx, ny, sqrt(maxf(0.0, level * level - lx * lx)))
	if throw_pose[side]:
		# A spear being thrown points where it will go, at the mark (or ahead and a touch up).
		var at = inp.get("aimAt")
		var fly: Vector3 = ((at as Vector3) - target_w).normalized() if at is Vector3 and (at as Vector3).distance_to(target_w) > 0.5 else yaw_q * Vector3(0, 0.17, 1).normalized()
		axis = (fly + Vector3(0, 0.08, 0)).normalized()
	# (He bends to a low blow by how low the mark is on the pane, whichever way the blade lies.)
	low_hand = maxf(low_hand, maxf(0.0, -clampf(hy / PANE.y, -1.0, 1.0) * PI / 2.0 - 0.2) * (1.0 + 0.8 * clampf((0.95 - w.reach) / 0.5, 0.0, 1.0)))
	var raise_k := smoothstep(0.5, 1.2, elev)
	var ed := yaw_q * Vector3((1.0 if side == "R" else -1.0) * (1.0 - raise_k), 0, raise_k)
	ed -= axis * ed.dot(axis)
	# Where the blade lies along that edge line (swept full out to the side) the edge is taken
	# from straight ahead instead, eased over so it never jumps from one to the other.
	var fz := yaw_q * Vector3(0, 0, 1)
	fz -= axis * axis.dot(fz)
	var keep := smoothstep(0.05, 0.3, ed.length())
	ed = (fz.normalized() * (1.0 - keep) + (ed.normalized() if ed.length_squared() > 1e-8 else fz.normalized()) * keep)
	if ed.length_squared() < 1e-6:
		ed = fz
	ed = ed.normalized()
	# The edge is where the wheel set it, and stays there through every stroke: it is not rolled
	# over to lead the swing (that turned a pick's head over at each change of way, on its own).
	var tw := float(inp.get("twist" if side == two_side else "offTwist", 0.0))
	ed = ed.rotated(axis, tw)
	# A bot has no wheel: its blade (sharp on both sides) turns to lead whichever way it sweeps,
	# the nearer side forward (without it a giant's blows came down on the flat and seldom
	# reached a man on the sand).
	var led := false
	# (Sharp on one side only, an axe: that side leads, whichever way the stroke goes; swung
	# back the other way it struck with the blunt back of the head, and an axe was half a weapon
	# in a bot's hands: duel.gd.)
	var e_side: float = w.edge_side() if is_bot and not is_spear(w) and w.bites() else 0.0
	if is_bot and not is_spear(w) and w.bites():
		var tv: Vector3 = target_vel[side] - axis * target_vel[side].dot(axis)
		if tv.length() > 0.9:
			var nd := tv.normalized()
			var sd = stroke_dir[side]
			stroke_dir[side] = nd if sd == null or (sd as Vector3).dot(nd) < -0.2 else (sd as Vector3).slerp(nd, minf(1.0, dt * 10.0)).normalized()
			stroke_idle[side] = 0.0
		else:
			stroke_idle[side] = float(stroke_idle[side]) + dt
			if float(stroke_idle[side]) > 0.6:
				stroke_dir[side] = null
		if stroke_dir[side] != null:
			var lead: Vector3 = stroke_dir[side]
			lead -= axis * lead.dot(axis)
			if lead.length_squared() > 1e-4:
				var lt := lead.normalized()
				var prev_ed: Vector3 = (aim_q[side] as Quaternion) * Vector3.RIGHT if aim_q[side] != null else lt
				ed = lt * (e_side if e_side != 0.0 else (1.0 if prev_ed.dot(lt) >= 0.0 else -1.0))
				led = true
	var prev = aim_q[side]
	if prev != null:
		# Only the blade's line is held to the speed the weapon allows; turning the edge about
		# the line is the wrist's, and does not eat into the sweep (when the stroke turned back
		# and the edge rolled over to lead it, the sweep stalled while it did).
		var h: float = handling[side]
		var wmax := 34.0 * (0.45 + 0.55 * h) * long_k(w) * (1.2 if inp.get("power", false) else 1.0)
		var pa: Vector3 = (prev as Quaternion) * Vector3.UP
		var ang := pa.angle_to(axis)
		if ang > wmax * dt and ang > 1e-5:
			var rax := pa.cross(axis)
			if rax.length_squared() > 1e-10:
				axis = (pa.rotated(rax.normalized(), wmax * dt)).normalized()
				ed -= axis * ed.dot(axis)
				if ed.length_squared() < 1e-6:
					ed = ((prev as Quaternion) * Vector3.RIGHT)
					ed -= axis * ed.dot(axis)
				ed = ed.normalized()
	if prev != null and not led:
		# The edge goes round with the blade: the last aim's edge carried along the turn the blade
		# makes, so swinging never rolls it about the haft; the wheel turns it by what the wheel
		# turned, and over a second or so it settles back to the edge the body's frame gives it.
		var pa2: Vector3 = (prev as Quaternion) * Vector3.UP
		var te: Vector3 = (prev as Quaternion) * Vector3.RIGHT
		if pa2.dot(axis) > -0.95:
			te = Quaternion(pa2, axis) * te
		te -= axis * te.dot(axis)
		if te.length_squared() > 1e-6:
			te = te.normalized().rotated(axis, tw - float(aim_tw[side]))
			var off := atan2(te.cross(ed).dot(axis), te.dot(ed))
			# Not with both hands on the haft: there the edge stays where the turns and the
			# wheel left it. Settling it to the frame's asked the two arms to roll the haft up
			# to a quarter turn while holding still (a high guard: edge forward, up from edge
			# right), which two arms on one grip cannot do, so the blade tilted instead, 30
			# degrees off the mouse in two seconds at a high guard and 41 out to the side,
			# and a low guard stuck 34 off (user: holding a long weapon in two hands).
			ed = te.rotated(axis, off * minf(1.0, dt * (0.0 if two_handed else 1.5)))
	aim_tw[side] = tw
	var z := ed.cross(axis).normalized()
	var e := axis.cross(z)
	var desired := PD.quat_from_axes(e, axis, z)
	aim_q[side] = desired
	return desired

## How fast a weapon can be swung round (rad/s): a light blade whips round, a weight far out on
## a haft (a hammer's head, a lead-weighted club) turns slower, by its moment about the hand,
## though it lands with more behind it. A strong man swings a heavy one a little faster.
const SWING_I_REF := 0.25   # kg·m², a sword's
## A long weapon is not whipped round as fast as a short one, however light: the hands carry it
## and turn it slower the longer it is past a zweihander's length, so its end goes no faster than
## a sword's point (a two-metre pole with a little head on it went round at 26 m/s at the end,
## the gladius 16: user).
const LONG_REACH := 1.55   # m: a zweihander's length; longer than that, slower
func long_k(w) -> float:
	if w == null or w.is_shield:
		return 1.0
	return pow(minf(1.0, LONG_REACH * S / maxf(0.1, float(w.reach))), 1.5)

## The share of itself the arm that holds `w` keeps with it (CARRY_MOMENT): 1 while the weapon asks no more than CARRY_FREE of what the arm carries (its weight times how far its centre is from the
## grip, over what the arm carries, which goes with his strength), less as it asks more. Not a shield's, nor a giant's or a creature's (their arms are scaled to what they hold).
func carry_share(w) -> float:
	if w == null or w.is_shield or S > 1.2:
		return 1.0
	var asks: float = w.mass * (w.center_of_mass - w.grip_main).length() / (S * S * S)
	var arm_k := float(mods.get("strength", 1.0)) * (CARRY_TWO if two_handed else 1.0)
	var ratio := asks / maxf(1e-3, CARRY_MOMENT * arm_k)
	if swing_burden_on:
		ratio = maxf(ratio, maxf(0.0, float(w.mass) * float(w.reach) / pow(S, 4.0) - CARRY_REACH_FREE) / CARRY_REACH / maxf(1e-3, arm_k))
	if ratio <= CARRY_FREE:
		return 1.0
	return pow((1.0 + pow(ratio, CARRY_KNEE)) / (1.0 + pow(CARRY_FREE, CARRY_KNEE)), -CARRY_Q / CARRY_KNEE)

## The strength of the arm that holds `w`: his own (mods.strength) times its share (carry_share). Every drive of a weapon arm reads it, the script's own and the C++ core's (what the core is told),
## so that a heavy weapon is slower and harder to hold in a weak man's hand and a trained man's arm carries more.
func arm_str(w) -> float:
	return float(mods.get("strength", 1.0)) * carry_share(w)

## The share of its function the arm of `side` keeps with the weapon it holds, or, both hands on a haft, helps to hold (carry_share).
func arm_burden(side: String) -> float:
	return carry_share(weapons[two_side] if two_handed else weapons[side])

func swing_cap(side: String, w: Weapon) -> float:
	var lever := w.global_transform * w.center_of_mass - hand_world(side)
	var i_wpn := PD.inertia_of(w) + w.mass * lever.length_squared()
	var s_arm := arm_str(w)
	var k := pow(SWING_I_REF * S * S * s_arm / maxf(1e-4, i_wpn), 0.25)
	# A touch slower than it was (user: the swings feel very, very fast).
	var cap := clampf(38.0 * k, 16.0, 38.0)
	if float(w.reach) > LONG_REACH * S:
		cap = minf(cap, 12.0 * S * sqrt(s_arm) / float(w.reach))
	return cap

func _drive_forearm(side: String, w: Weapon, fore_q: Quaternion, strength: float, dt: float) -> void:
	var fore: VoxelPart = arm[side].fore
	var rot := PD.quat_of(fore)
	var err := PD.rot_error(fore_q, rot)
	# A blade in one hand held still, pointing down and out to a side: the forearm is driven on to
	# its line, and no more. Its turn about its own length is the elbow's to give (a hinge: the
	# forearm lies as the upper arm's roll and the bend leave it), and the edge is the wrist's
	# (_drive_wrist turns the blade in the hand). Driven to that turn as well, the arm stretched
	# out low pressed against the hinge, the upper arm was taken off its own line with it, and a
	# light blade lay 12 to 24 degrees off the mouse (a dagger most, driven as lightly as it
	# weighs). Not in a swing, nor while the blade is still on its way (a giant's plank driven to
	# the line alone came down on a man a third less often), nor held up: there it made no
	# difference but a degree or two the worse.
	if has_wrist(w) and not two_handed and thrust_line[side] == null:
		var moving := maxf((aim_w[side] as Vector3).length(), maxf(fore.angular_velocity.length(), w.angular_velocity.length()))
		var low := smoothstep(0.1, -0.3, ((aim_q[side] as Quaternion) * Vector3.UP).y)
		var line := PD.dir_error(rot * Vector3(0, -1, 0), fore_q * Vector3(0, -1, 0))
		err = err.lerp(line, (1.0 - smoothstep(1.0, 4.0, moving)) * low)
	# In a thrust the wrist and forearm lock the blade on its line: it is driven along it, not
	# turned off it by the push of the arm.
	var hold := 1.8 if thrust_line[side] != null else 1.0
	var wn := 16.0 * hold
	var s_arm := arm_str(w)
	var alpha := PD.clamp_len(err * (wn * wn) - (fore.angular_velocity - (aim_w[side] as Vector3)) * (2.0 * 0.8 * wn), 920.0 * hold * hold * (0.6 + 0.4 * strength) * s_arm)
	var hand_w := hand_world(side)
	var com_w := w.global_transform * w.center_of_mass
	var lever := com_w - hand_w
	var i_fore := PD.inertia_of(fore) + fore.nominal_mass * pow(FORE_LEN * S * 0.5, 2)
	# (A spear loose in the fist to be thrown is not turned by the forearm, nor its weight carried
	# by it: _drive_shaft.)
	var welded_k := 0.0 if throw_loose[side] else 1.0
	var i_wpn := (PD.inertia_of(w) + w.mass * lever.length_squared()) * welded_k
	var i_asm := i_fore + i_wpn
	var along := rot * Vector3(0, -1, 0)
	var twist_a := along * alpha.dot(along)
	var tq := PD.torque_for(fore, alpha - twist_a, i_asm / PD.inertia_of(fore)) + PD.torque_for(fore, twist_a, 1.5)
	# A fighter puts his body into a heavy weapon: the torque he can turn it with grows with how
	# hard it is to turn (a hammer head far out on its haft), so it moves with his hands under
	# control instead of trailing behind them.
	var heft := clampf(i_wpn / (MS * S * S * 0.6), 0.0, 6.0)
	tq = PD.clamp_len(tq, 90.0 * hold * strength * MS * S * s_arm * (1.0 + 0.45 * heft))
	var mg := w.mass * gravity * minf(1.0, strength * 2.0) * welded_k
	tq += Vector3(-lever.z * mg, 0, lever.x * mg)
	var f := i_fore / i_asm
	var tw := tq * (1.0 - f)
	if has_wrist(w):
		# The wrist turns freely about the blade's length (_drive_wrist sets the edge): none of
		# the arm's torque goes into that light roll, or it spins the blade in the hand.
		var bax := PD.quat_of(w) * Vector3.UP
		tw -= bax * tw.dot(bax)
	fore.apply_torque_impulse((tq - tw) * dt)
	w.apply_torque_impulse(tw * dt)

## A fighter's elbow is held, not left to flap: the forearm (and the weapon welded to it) is
## steered relative to the upper arm, its bend changing no faster than a trained arm would
## change it, the reaction going into the upper arm. So the arm swings as one lever from the
## shoulder, like real technique, and a heavy head cannot whip it about.
const ELBOW_DAMP := 45.0
const ELBOW_PULL := 40.0
func _lock_elbow(side: String, w: Weapon, fore_q: Quaternion, strength: float, dt: float) -> void:
	var fore: VoxelPart = arm[side].fore
	var upper: VoxelPart = arm[side].upper
	var ax := PD.quat_of(fore) * Vector3(0, -1, 0)
	# Only the bend: the twist about the forearm is the wrist's business (handled above).
	var err := PD.rot_error(fore_q, PD.quat_of(fore))
	err -= ax * err.dot(ax)
	var rel := fore.angular_velocity - upper.angular_velocity
	rel -= ax * rel.dot(ax)
	var hand_w := hand_world(side)
	var lever := (w.global_transform * w.center_of_mass) - hand_w
	var i_fore := PD.inertia_of(fore) + fore.nominal_mass * pow(FORE_LEN * S * 0.5, 2)
	var i_asm := i_fore + (0.0 if throw_loose[side] else PD.inertia_of(w) + w.mass * lever.length_squared())
	# The bend is between two bodies: sized on their combined (reduced) inertia, the upper arm's
	# about its own middle (a torque turns it there; sized about the shoulder, the damper
	# overdrove it and the arm buzzed at full reach).
	var i_up := PD.inertia_of(upper)
	var i_red := i_asm * i_up / (i_asm + i_up)
	# A damper on the bend, with a gentle pull toward the bend the aim wants: the elbow does
	# not flex fast unless the fighter means it, so a swing is one lever from the shoulder.
	var tq := (err * ELBOW_PULL - rel * ELBOW_DAMP) * i_red
	# About the hinge only: not about the upper arm's own length either, round which it is far
	# lighter than i_red allows for (pushed there, it buzzed every step under a two-handed grip).
	var au := PD.quat_of(upper) * Vector3(0, -1, 0)
	tq -= au * tq.dot(au)
	tq = PD.clamp_len(tq, 260.0 * maxf(0.3, strength) * MS * S * arm_str(w))
	fore.apply_torque_impulse(tq * dt)
	upper.apply_torque_impulse(-tq * dt)

## Both hands on a haft turn it as a lever, one hand pushing as the other pulls: the blade's line
## is steered onto the aim's from the pair of them, the reaction going into the body. (Each arm alone, driven to its own place on the haft, could not hold that line: the
## off arm reaching across the chest pulled it its own way and the blade stood off the mouse.)
## Not its roll, which is the wrists' (_drive_wrist).
const HAFT_WN := 12.0
const HAFT_KI := 6.0   # how hard a held error is worked off, per second of it
var haft_i := Vector3.ZERO   # the haft drive's held correction (_drive_haft)
var haft_lp := Vector3.ZERO    # its torque as eased over the last steps (a head far heavier than its own weight)
var haft_raw := Vector3.ZERO   # and what it asked last step
const HAFT_MAX := 70.0
func _drive_haft(w: Weapon, w_aim: Quaternion, strength: float, dt: float) -> void:
	var ax := PD.quat_of(w) * Vector3.UP
	var want := w_aim * Vector3.UP
	var c := ax.cross(want)
	var err := c.normalized() * ax.angle_to(want) if c.length_squared() > 1e-10 else Vector3.ZERO
	var rel := w.angular_velocity - (aim_w[two_side] as Vector3)
	rel -= ax * rel.dot(ax)
	# A steady pull off the line (the arms' own pose, a heavy head's weight) is worked off as he
	# holds it: the correction grows while the blade stays off the mouse, and lets go as it comes
	# on or as the stroke moves fast.
	var moving := (aim_w[two_side] as Vector3).length() > 3.0
	haft_i = (haft_i + err * dt) * (0.9 if moving else 1.0)
	haft_i -= ax * haft_i.dot(ax)   # (about the haft's line only, never its roll)
	haft_i = PD.clamp_len(haft_i, 0.35)
	var alpha := err * HAFT_WN * HAFT_WN + haft_i * HAFT_WN * HAFT_WN * HAFT_KI - rel * (2.0 * 0.9 * HAFT_WN)
	var mid := (hand_world("R") + hand_world("L")) * 0.5
	var lever := (w.global_transform * w.center_of_mass) - mid
	var i_wpn := PD.inertia_of(w) + w.mass * lever.length_squared()
	var heft := clampf(i_wpn / (MS * S * S * 0.6), 0.0, 6.0)
	var tq := PD.clamp_len(alpha * i_wpn, HAFT_MAX * strength * MS * S * arm_str(w) * (1.0 + 0.45 * heft))
	# A head far heavier about the hands than it is about itself (a war hammer: fifty times) is turned
	# by a torque the light arms feel as a push of a metre a second in one step: the drive then
	# overshoots and undoes it the next, at the step rate, and the hands and elbows flickered with every
	# swing (user, videos; tremor of 5 mm a step in a hammer's hands, 0.1 in a sword's). What the stroke
	# asks is smooth from step to step, so the torque is averaged over two steps, and eased on top: what
	# alternates is gone, the blade follows the mouse as closely as before (2.5 degrees off on average, as
	# 2.4 now), and the hands' flicker is an eighth of what it was. Only for such a head: a sword or a
	# spear (up to five times) or an executioner's axe (twenty-four) is driven exactly as it was.
	var calm := smoothstep(32.0, 46.0, i_wpn / PD.inertia_of(w))
	var eased := haft_lp.lerp(tq, 0.5)
	haft_lp = eased
	var avg := (eased + haft_raw) * 0.5
	haft_raw = eased
	tq = tq.lerp(avg, calm)
	w.apply_torque_impulse(tq * dt)
	# The shoulders and the trunk turn it: half the reaction is the trunk's, a quarter each upper
	# arm's (all on the trunk, a war hammer swung about leaned the whole man over with it; all on
	# the arms, the sword arm was pushed in across the chest).
	torso.apply_torque_impulse(-tq * 0.5 * dt)
	arm.R.upper.apply_torque_impulse(-tq * 0.25 * dt)
	arm.L.upper.apply_torque_impulse(-tq * 0.25 * dt)

## The wrist turns the blade about its own length to the edge the aim wants (the wheel's
## twist, the lean into the stroke), the reaction going into the forearm.
func _drive_wrist(side: String, w: Weapon, w_aim: Quaternion, strength: float, dt: float) -> void:
	var fore: VoxelPart = arm[side].fore
	var q := PD.quat_of(w)
	var ax := q * Vector3.UP
	var want := w_aim * Vector3.RIGHT
	want -= ax * want.dot(ax)
	if want.length_squared() < 1e-6:
		return
	var cur := q * Vector3.RIGHT
	var ang := atan2(cur.cross(want).dot(ax), cur.dot(want.normalized()))
	var spin := (w.angular_velocity - fore.angular_velocity).dot(ax) - ((aim_w[side] as Vector3) - fore.angular_velocity).dot(ax)
	var b := w.global_transform.basis.orthonormalized()
	var la := b.inverse() * ax
	var i_ax := maxf(1e-4, la.x * la.x * w.inertia.x + la.y * la.y * w.inertia.y + la.z * la.z * w.inertia.z)
	# Held firm at the angle the wheel set, through the swing and the knocks of a blow: a stiff
	# grip, and as strong as the head is hard to turn (an axe head off its haft's line). Every
	# fighter's, the host's guests' as well (they are all run by this code on the host).
	var wn := 52.0
	var t := (ang * wn * wn - spin * 2.0 * wn) * i_ax
	var grip_k := 3.0 if throw_pose[side] or (throw_anim != null and throw_anim.side == side) else 1.0
	# A head off the haft's line (an axe) is turned by its own weight: the grip holds against it.
	var lever := (w.global_transform * w.center_of_mass) - w.global_position
	t -= lever.cross(Vector3(0, -w.mass * gravity, 0)).dot(ax)
	var t_max := maxf(70.0 * MS * S, i_ax * wn * wn * 2.5) * grip_k * maxf(0.4, strength)
	t = clampf(t, -t_max, t_max)
	w.apply_torque_impulse(ax * t * dt)
	fore.apply_torque_impulse(-ax * t * dt)

## A thrust keeps to its line: the hand's drift off the line and the blade's turn off it are
## damped out (the push going back into the body), so the stab goes straight, point first,
## parallel to the blade, wherever along it the hand is being driven.
func _hold_thrust_line(side: String, w: Weapon, t_pos: Vector3, yaw_q: Quaternion, strength: float, dt: float) -> void:
	var tl = thrust_line[side]
	if not w.welded:
		return
	var fore: VoxelPart = arm[side].fore
	var d: Vector3 = yaw_q * (tl.dir as Vector3)
	var wn := 40.0
	var hand := hand_world(side)
	var off: Vector3 = t_pos + yaw_q * (tl.o as Vector3) - hand
	off -= d * off.dot(d)
	var v := fore.velocity_at(hand) - torso.linear_velocity
	v -= d * v.dot(d)
	var m := fore.nominal_mass + w.mass
	# The braking no harder than stops the hand in one step, as the hand's drive is (pushed at the
	# hand the forearm answers as a much lighter mass than the arm and blade it stands for): braked
	# as the whole of them its hand overshot at every step, a light blade's most, and the point
	# trembled a few centimetres for as long as the stab was held (user: the hand trembles for no
	# reason, holding a knife).
	var r_h: Vector3 = hand - fore.global_position
	var m_pt := 1.0 / (1.0 / maxf(0.05, fore.mass) + r_h.length_squared() / PD.inertia_of(fore))
	var damp := minf(2.0 * wn * m, 1.2 * m_pt / dt)
	var J := PD.clamp_len((off * wn * wn * m - v * damp) * dt, 1200.0 * maxf(0.3, strength) * MS * dt)
	fore.apply_impulse(J, hand - fore.global_position)
	torso.apply_central_impulse(-J * 0.5)
	var ax := PD.quat_of(w) * Vector3.UP
	var wv := w.angular_velocity - torso.angular_velocity
	wv -= ax * wv.dot(ax)
	var lever := (w.global_transform * w.center_of_mass) - hand
	var i_asm := PD.inertia_of(fore) + PD.inertia_of(w) + w.mass * lever.length_squared()
	var tq := PD.clamp_len((ax.cross(d) * wn * wn - wv * 2.0 * wn) * i_asm, 260.0 * maxf(0.3, strength) * MS * S)
	w.apply_torque_impulse(tq * dt)
	torso.apply_torque_impulse(-tq * dt * 0.5)

## A held blade is never swung round behind its own back: past the line of the shoulders the
## arm turns it back to the front, firmly (only a throw is drawn back there on purpose).
func _keep_blade_front(side: String, w: Weapon, yaw_q: Quaternion, dt: float) -> void:
	var fore: VoxelPart = arm[side].fore
	var ax := PD.quat_of(w) * Vector3.UP
	var la := yaw_q.inverse() * ax
	if la.z > -0.05:
		return
	var tgt := Vector3(la.x, la.y, 0.05)
	tgt = yaw_q * tgt.normalized()
	var turn := ax.cross(tgt)
	if turn.length_squared() < 1e-8:
		return
	var ang := ax.angle_to(tgt)
	var lever := (w.global_transform * w.center_of_mass) - hand_world(side)
	var i_asm := PD.inertia_of(fore) + PD.inertia_of(w) + w.mass * lever.length_squared()
	var wn := 18.0
	var spin := (w.angular_velocity).dot(turn.normalized())
	var alpha := turn.normalized() * (ang * wn * wn - minf(0.0, spin) * 2.0 * wn)
	var tq := PD.clamp_len(alpha * i_asm, 400.0 * MS * S * (1.0 + 0.6 * minf(6.0, w.mass)))
	var f := PD.inertia_of(fore) / i_asm
	fore.apply_torque_impulse(tq * dt * f)
	w.apply_torque_impulse(tq * dt * (1.0 - f))

func _orient_shield(w: Weapon, target_w: Vector3, t_pos: Vector3, yaw_q: Quaternion, strength: float, dt: float) -> void:
	var fwd := yaw_q * Vector3(0, 0, 1)
	var out := target_w - t_pos
	out.y = 0
	fwd = fwd.lerp(out.normalized(), 0.4).normalized()
	var desired := PD.quat_from_axes(UP.cross(fwd).normalized(), UP, fwd)
	var err := PD.rot_error(desired, PD.quat_of(w))
	var wn := 18.0
	var tq := PD.torque_for(w, err * (wn * wn) - w.angular_velocity * (2.0 * 0.9 * wn), 1.5)
	w.apply_torque_impulse(PD.clamp_len(tq, 70.0 * strength * MS * S * float(mods.strength)) * dt)

# ---------- Falling, standing, dying ----------

## A rise held where it is for this long (s) lets go of the dead (_pass_the_dead); held three times as long it is begun again.
const RISE_STALL := 1.0
## A rise that is over for this long (s) and has not brought him up: his own limbs are in a knot under him (a shin across the other leg, against his chest: after a hard fall he hung so
## for five seconds, fell and began again). They pass each other until he stands or lies.
const RISE_KNOT := 0.12
var _unknotted := false
var _unknot: Array = []   # [part, part]: the pairs it put aside, and no others

func _limbs_pass(on: bool) -> void:
	if on == _unknotted:
		return
	_unknotted = on
	if not on:
		for pr: Array in _unknot:
			if is_instance_valid(pr[0]) and is_instance_valid(pr[1]):
				pr[0].remove_collision_exception_with(pr[1])
		_unknot.clear()
		return
	_legs_apart(false)   # (set_standing and fall see to those)
	for a in parts:
		if not _is_leg(a):
			continue
		for b in parts:
			if b == a or _is_leg(b) or a.parent_part == b or b.parent_part == a or b in a.get_collision_exceptions():
				continue
			a.add_collision_exception_with(b)
			_unknot.append([a, b])

## What lies dead is no obstacle to him: his parts no longer meet the dead's layer (the sand and the living are as they were); lying down again (fall) he meets them as ever.
func _pass_the_dead() -> void:
	for p in parts:
		if not p.severed and p.collision_layer == VoxelPart.LAYER_BODY:
			p.collision_mask = p.collision_mask & ~VoxelPart.LAYER_CORPSE

func set_standing(on: bool) -> void:
	if on:
		state = "stand"
		stood_at = time
	_limbs_pass(false)
	_legs_touch_ground(not on)
	_legs_apart(not on)
	# Standing, he walks on over the dead (his feet on what is under them, a body's top among it):
	# caught on one, legs or trunk, he stalled against it and fell over it, or stood blocked by a
	# dead lion (user). Down, he lies on them.
	for p in parts:
		if not p.severed and p.collision_layer == VoxelPart.LAYER_BODY:
			p.collision_mask = (p.collision_mask & ~VoxelPart.LAYER_CORPSE) if on else (p.collision_mask | VoxelPart.LAYER_CORPSE)

## Standing (and getting up) the legs are held by the support spring, not the sand; lying, they
## rest on it. (A leg that had gone into the sand while it passed through it is set on top of it
## first: met by the ground from inside, it was pushed out through the bottom, and a falling giant
## went down through the floor after it.)
func _legs_touch_ground(on: bool) -> void:
	for side in ["L", "R"]:
		for n in ["thigh" + side, "shin" + side]:
			var p: VoxelPart = by_name[n]
			if not p.severed:
				if on:
					_lift_out(p, 0.0)
				p.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | ((VoxelPart.LAYER_WORLD | VoxelPart.LAYER_DEBRIS) if on else 0)

## Nothing of him under the sand (user: a giant fell into the floor and through it): a part gone
## into the ground (a giant's weight coming down on it, a leg sunk while it passed through the sand)
## is set back on top, its fall stopped. Every other step; a part well clear is passed over at once.
var _ground_n := 0
var _share_p: Array = []                    # the body's mass (control): the part each share was worked out for,
var _share_m := PackedFloat64Array()        # the mass it had then,
var _share_s := PackedFloat64Array()        # and its share
var _share_sum := 0.0
var _share_at := -1
var _share_np := -1
func keep_above_ground() -> void:
	_ground_n += 1
	if _ground_n % 2 != 0:
		return
	for q in parts:
		if not is_instance_valid(q):
			continue
		var p: VoxelPart = q   # (known for the part it is, what is asked of it below is asked at a third of the cost)
		if not p.freeze and not p.missing:
			# Only a part sunk far in: the physics pushes back out of the sand whatever only
			# presses into it (a stamping foot, a body thrown down), and a part lifted out of
			# that on its own was torn from its joint (a rhino's leg a hand's width off its
			# hip). A standing leg passes through the sand, held up by the support spring.
			# (_lift_out's own first look, here: a part well above the sand, which is nearly all of them, is not called for.)
			if p.global_position.y - p.half_ext.length() * grown > -0.25 * S:
				continue
			_lift_out(p, 0.25 * S)

func _lift_out(p: VoxelPart, allow: float) -> void:
	var c := p.global_position
	var h: Vector3 = p.half_ext * grown
	if c.y - h.length() > -allow:
		return
	var b := p.global_transform.basis.orthonormalized()
	var low := c.y - (absf(b.x.y) * h.x + absf(b.y.y) * h.y + absf(b.z.y) * h.z)
	if low >= -allow:
		return
	if p.severed:
		# A piece cut off is what is left of it, not the box of the whole part: the end it was cut
		# from is air. Lying with that end down it was "under the sand" by its box, set back on top a
		# hand's width up, fell, and was set back again, for as long as its owner lived (user video:
		# a piece on the floor hopping about for no reason).
		low = p.low_y()
		if low >= -allow:
			return
	p.global_position = c + Vector3(0.0, -low, 0.0)
	if p.linear_velocity.y < 0.0:
		p.linear_velocity = Vector3(p.linear_velocity.x, 0.0, p.linear_velocity.z)

## The turn of a man lying on the sand toward where he looks (`yaw`): his head's end brought round to it by a push on the trunk about the vertical, the legs following on
## their joints, and slower the worse his arms are (it is they that drag him round). Not one sat or kneeling up (his head is not along the sand).
const LIE_TURN_W := 5.0       # rad/s: how briskly he comes round
const LIE_TURN_MAX := 900.0   # the most turning torque it is held to (a man's trunk is held upright with up to 1400)
func _lie_to_face(t_rot: Quaternion, dt: float) -> void:
	var head_dir: Vector3 = t_rot * UP
	var flat := Vector3(head_dir.x, 0.0, head_dir.z)
	if flat.length() < 0.6:
		return
	var err := flat.normalized().signed_angle_to(Vector3(sin(yaw), 0.0, cos(yaw)), UP)
	var arms := 0.35 + 0.65 * (arm_func("L") + arm_func("R")) * 0.5
	var tq := (err * (LIE_TURN_W * LIE_TURN_W) - torso.angular_velocity.y * (2.0 * LIE_TURN_W)) * 4.0 * MS * S * S * arms
	torso.apply_torque_impulse(Vector3(0.0, clampf(tq, -LIE_TURN_MAX * MS * S, LIE_TURN_MAX * MS * S), 0.0) * dt)

## Rocked by a blow (a fist on the jaw, a kick): for `t` seconds his hands and his feet answer
## less (user: every punch must really be felt by the one who takes it).
func daze(t: float) -> void:
	daze_t = maxf(daze_t, t)

## Staggered by a push (ORDAN: Knockback's stagger tier): for `t` seconds his feet go with it, at `v` (horizontal, m/s)
## easing to nothing, instead of holding him where he stood: he steps back on his own legs (the gait steps by his speed).
## `turn` (rad, + to his left): how far an off-centre hit turns his trunk on its way, given and taken back in that time.
## `tilt` (world axis x rad): how far it leans his trunk back, reached in `rise` of `tilt_time` and taken back by its end.
## `turn_time` (> 0): the turn's own time, most of it within its first `turn_rise` s (else over `t`).
func reel(v: Vector3, t: float, turn := 0.0, tilt := Vector3.ZERO, tilt_time := 0.0, rise := 0.2, turn_time := -1.0, turn_rise := 0.15) -> void:
	rock_roll = Vector3.ZERO
	reel_v = Vector3(v.x, 0.0, v.z)
	reel_t = t
	reel_s = t
	reel_turn = turn
	reel_turn_s = turn_time if turn_time > 0.0 else t
	reel_turn_t = reel_turn_s if turn != 0.0 else 0.0
	reel_turn_rise = turn_rise if turn_time > 0.0 else 0.5 * t
	reel_tilt = tilt
	reel_tilt_t = tilt_time if tilt.length() > 0.0 else 0.0
	reel_tilt_s = tilt_time
	reel_tilt_rise = clampf(rise, 0.02, 0.9)

func _tilt_env() -> float:
	return _env(reel_tilt_t, reel_tilt_s, reel_tilt_rise)

## A give-and-take envelope: 0 -> 1 over the first `rise` share of `whole` (a quarter sine), back to 0 by its end (a half
## cosine); `left` is the time still to run.
static func _env(left: float, whole: float, rise: float) -> float:
	var u := 1.0 - left / maxf(whole, 0.001)
	if u < rise:
		return sin(0.5 * PI * u / rise)
	return 0.5 * (1.0 + cos(PI * (u - rise) / maxf(1.0 - rise, 0.001)))

## His arms go slack (pushed: ORDAN Knockback): `k` of their strength for `hold` s, back to all of it over `back` s.
var arm_slack_k := 1.0
func slack_arms(hold: float, back: float, k: float) -> void:
	arm_slack_t = maxf(arm_slack_t, hold + back)
	arm_slack_back = back
	arm_slack_k = k

func _slack_k() -> float:
	return lerpf(1.0, arm_slack_k, clampf(arm_slack_t / maxf(arm_slack_back, 0.001), 0.0, 1.0))

static var trace_falls := false   # (probes: who put him down)
var fall_stack := []
func fall(duration: float, force := false) -> void:
	if state == "dead":
		return
	if trace_falls:
		fall_stack = get_stack()
	if bool(mods.get("unstoppable", false)) and not force and blood > 40.0:
		return
	if keep_feet_t > 0.0 and not force:
		return   # (ORDAN: a push his Ward took: the blow's own stagger does not fell him, Knockback)
	state = "down"
	down_timer = duration
	set_standing(false)

## The parts he stands on and where their soles are, in the world: [[part, sole], ...] (a man's
## shins; a beast's lowest leg segments, Beast.soles). What a banana peel, a caltrop or a rolling
## cheese meets.
func soles() -> Array:
	var out := []
	for n in ["shinL", "shinR"]:
		var sp: VoxelPart = by_name.get(n)
		if sp and not sp.severed:
			out.append([sp, sp.global_transform * Vector3(0, -sp.half_ext.y * 0.9, 0)])
	return out

## His feet go from under him (a banana peel, oil): down on the sand for `duration`, whatever his
## footing.
func slip(duration: float) -> void:
	fall(duration, true)

## Moves the whole body (every part, its weapons) so the torso stands over `p`, at rest.
## Moves him (and what he holds) to `p` on the sand, at the height he is; with `feet_at_y`, up or
## down as well, so that his lowest sole stands at p.y (set down on a heap, a crate, a body: moved
## across at his own height he was pushed through whatever stood there, and stuck in it).
func teleport(p: Vector3, feet_at_y := false) -> void:
	var off := Vector3(p.x, 0.0, p.z) - Vector3(torso.global_position.x, 0.0, torso.global_position.z)
	if feet_at_y:
		var lo := INF
		for n in ["shinL", "shinR"]:
			var sh: VoxelPart = by_name[n]
			if not sh.severed:
				lo = minf(lo, (sh.global_transform * Vector3(0, -4 * V * Sb, 0)).y)
		if lo == INF:
			lo = torso.global_position.y - torso.half_ext.y * grown
		off.y = p.y - lo
	var bodies: Array = parts.duplicate()
	for side in weapons:
		if weapons[side]:
			bodies.append(weapons[side])
	for b in bodies:
		if is_instance_valid(b):
			b.global_position += off
			b.linear_velocity = Vector3.ZERO
			b.angular_velocity = Vector3.ZERO
			b.snap_drawing()   # drawn there at once, not swept across

## At death's door (a party, co-op): a man whose wounds would kill him falls instead, his
## bleeding stopped, DYING_T seconds for a friend to lift him before they do. Only when the
## match says so (a friend still stands), never a beheading, and once per fall.
static var effort_ceiling_on := true
const EFFORT_FULL := 9.0   # m/s of the hand (the weapon's own weight against the man, Combat's `hand`) at which a blow may be the most a blow can be
const EFFORT_MIN := 0.4    # and the least of that ceiling a slower hand's blow is held to
const LIMB_BLOW := 40.0  # the most one blow takes off a man's limb (a limb has 100): one fair blow
                         # left an arm no use (it was 55 and the crack on top: user)
const LIMB_BLOW_BEAST := 55.0   # a beast's or a monster's
const BITE_LIMB := 30.0  # and the most a bite or a claw does (two bites took both arms)
const BITE_BLEED := 0.4  # a bite's wound bleeds this much of a blade's
const BLEED_BLOW := 4.0  # the most bleeding one blow's wound starts
const POINT_ORGAN_BLEED := 4.0  # and the most more that what one stab tears inside him pours (a torn heart is its own matter)
const GIANT_BLOW := 0.5  # a giant's blows, pulled (Combat): still the heaviest, not death in one or two
const LAYER_ABSORB := 0.06  # what each layer of armour under the struck one adds
const LAYER_PASS := 0.75    # and of the weight that gets through the struck one, what each passes on
const GLANCE_INTO := 0.35   # a weapon coming in at less than this (cosine to the plate's normal) starts to skid off

## What of a blow gets through armour of hardness h, `layers` plates deep (the forge's bar reads
## it too). A plate stops an edge and a point outright while it holds (user: armour stops cuts and
## stabs, only a blunt blow passes, and less of it): what reaches the man under it is the blow's
## weight through the plate, a bruise, never a cut (apply_hit). A crushing blow carries through
## (only half of what the plate stops); a blade carries a share of that, the heavier the more: a
## great sword or a broad axe drives the plate into the man as a club does, a light blade rings
## on it.
static func armour_pass(type: String, h: float, weapon_mass: float, layers := 1, piercing := false) -> float:
	var absorb := minf(0.92, 0.3 + 0.55 * h + LAYER_ABSORB * (layers - 1))
	# An armour-piercing point (a bodkin) goes through the plate it was made for, most of its weight with it.
	if piercing and type == "point":
		return (1.0 - absorb * PIERCE_HELD) * pow(LAYER_PASS, layers - 1)
	# (Each plate beneath the struck one takes its share of the weight too: two layers of steel
	# soften a blow more than one, a club's as well as a blade's.)
	var through := (1.0 - absorb * 0.55) * pow(LAYER_PASS, layers - 1)
	if type == "blunt":
		return through
	var heavy_blade := clampf((weapon_mass - 1.5) / 3.0, 0.0, 1.0)
	return through * (BLADE_ON_PLATE + (1.0 - BLADE_ON_PLATE) * heavy_blade)
const BLADE_ON_PLATE := 0.45   # what of a light blade's weight a plate passes on (a heavy one's all)
const PLATE_OVER := 1.25       # a plate this near the spot (in voxels) lies over it: it stops a blade
## An armour-piercing point (`pierce_armor` on the blow: a bodkin) is the one point a plate does not stop: it punches
## out the plates over its spot (one for each layer it goes through, PIERCE_HOLES of them at most), and goes on into
## the man still a point, with all but PIERCE_HELD of what the armour would stop of a blunt blow (a plain point's share
## through steel is a quarter, a bodkin's three quarters), through PIERCE_LAYERS layers of plate; a plate beyond those
## stops it as it stops any point.
const PIERCE_HELD := 0.3
const PIERCE_HOLES := 2
const PIERCE_LAYERS := 3
const DYING_T := 20.0
const LIFT_T := 2.5
var dying := 0.0         # seconds left at death's door (0: not there)
var spared := false      # this fall was spared: the next death is for good
var lifts := 0           # how often friends lifted him this bout (less time each time)
var spare: Callable      # the match's say: may this man be spared now?

func die(cause := "") -> void:
	if state == "dead":
		return
	if not spared and spare.is_valid() and not beyond_saving(cause) and spare.call(self, cause):
		_fall_dying()
		return
	state = "dead"
	set_standing(false)
	VoxelPart.to_corpse(parts)
	for side in ["R", "L"]:
		unstow(side)
		release(side)
	died.emit(self, cause)

## The deaths no friend's hands undo: the head cut off, the brain torn through, the heart torn (a man falls to these, he is not
## beaten by them).
const UNSAVED_CAUSES := ["decap", "brain", "heart", "neck", "shattered", "bisect"]
## The trunk so far gone (this share of it left, as apply_hit counts a torso dead) that no one lifts what is left of him.
const TRUNK_RUIN := 0.4

## Hurt past any friend's saving: the head gone, the skull a ruin or the brain torn past living (_head_ruined), the heart torn
## (heart_t running, or `cause` says it was), the trunk a wreck. A man so hurt dies where he falls, as he does alone: he is not
## spared at death's door (Match._may_spare), nor lifted from it (lift). (User: when the damage is too great for a man to move or
## work at all, irreversible brain damage or a head cut off, he cannot be brought back in a party.)
func beyond_saving(cause := "") -> bool:
	if UNSAVED_CAUSES.has(cause) or head.severed or heart_t >= 0.0 or _head_ruined():
		return true
	return not torso.severed and torso.integrity < TRUNK_RUIN

func _fall_dying() -> void:
	spared = true
	dying = maxf(8.0, DYING_T - 5.0 * lifts)
	set_standing(false)
	for side in ["R", "L"]:
		unstow(side)
		release(side)
	for p in parts:
		p.bleed = 0.0
		p.artery = 0.0
		p.stump_t = 99.0
	blood = maxf(blood, 8.0)
	torso.hp = maxf(torso.hp, 6.0)
	head.hp = maxf(head.hp, 6.0)
	concussion = minf(concussion, 0.5)
	note.emit(self, Loc.t("%s is at death's door") % display_name)

## A friend's hands: up from death's door with a little blood, able to fight on.
func lift() -> void:
	if dying <= 0.0 or beyond_saving():
		return
	dying = 0.0
	spared = false
	lifts += 1
	blood = maxf(blood, 35.0)
	torso.hp = maxf(torso.hp, 25.0)
	head.hp = maxf(head.hp, 25.0)
	for p in parts:
		p.bleed = 0.0
		p.artery = 0.0
	help_up()
	note.emit(self, Loc.t("%s is lifted") % display_name)
	Achievements.unlock("lifted")

# ---------- Wounds ----------

const CRUSH_OF_LIMB := 0.6   # how wide a crater a crushing blow leaves at most, of the part's half thickness
const BONE_FIST_J := 30.0    # the blow (J) a fist or a foot must reach to break a limb's bone: a giant's, not a man's
const FIST_CRATER := 0.4     # how wide of a crater a fist's blow takes out of the flesh, against a weapon's of the same J: the size of the fist (a punch bruises and rocks, it does not dig)
static var fist_crater_on := true
const BONE_SOFT_H := 0.25    # a weapon that hits softer than this (rubber, leather, fish) breaks no bone
## A soft weapon (a rubber chicken, a fish, a goose on a stick) gives way on what it strikes: its
## blow is spread over a long touch and little of it goes in. Of the force it came in with it
## delivers soft_share(its hardness): a tenth at the very softest, all of it from BONE_SOFT_H up
## (user: the fish and the rubber chicken did far too much damage). The harm, the rocking, the
## crater and the plates knocked off all go by what it delivers. Its hardness is the weapon's as a
## thing, the blow's "weapon_h" (Combat: the harder of the stuff that touched him and the weapon's
## mean), so the leather on a sword's grip is still a sword's and hits as it always did.
const SOFT_FLOOR := 0.1
static func soft_share(hardness: float) -> float:
	var s := clampf(hardness / BONE_SOFT_H, 0.0, 1.0)
	return SOFT_FLOOR + (1.0 - SOFT_FLOOR) * s * s * s
## What a part gives to one blow is held to a ceiling, and a blow past it still takes a little more of
## it, the harder it came (user: a stronger and a faster swing destroys a bit more, by the physics of it
## alone): the volume taken goes on growing as the root of how far past the ceiling the blow's own
## force reaches (`dims`: how many dimensions the measure `x` is of, a depth 1, a radius 3), never more
## than PAST_MAX times what the ceiling gave: a blow is still no more than one blow.
const PAST_CAP := 0.5
const PAST_MAX := 1.25
static func past_cap(x: float, cap: float, dims := 1.0) -> float:
	if x <= cap or cap <= 0.0:
		return minf(x, cap)
	return cap * minf(PAST_MAX, pow(x / cap, PAST_CAP / dims))
## A blow lands on `part` (the same hit as the web game's applyHit: impulse, type, hardness,
## sharpness, point, dir, axis, edge, heavy...). Returns what it did.
## Ordan's clothes (ClothLayer.on_hit, set by the courtyard's ClothLayer; none for Wrecksmith's own): called with the
## blow's numbers as worked out here, right before hit_taken. It reads them and changes nothing of the blow.
static var cloth_hook := Callable()
## (and how much harder a fall lands on him: a soaked robe, ClothLayer.fall_k)
static var cloth_weight := Callable()
var _cloth_ctx := {}
func apply_hit(part: VoxelPart, hit: Dictionary) -> Dictionary:
	var res := {"removed": [], "severed": [], "dmg": 0.0}
	_cloth_ctx = {}
	if untouchable:
		res.blocked = true
		return res
	if part.has_meta(&"force_cuff") and hit.get("type", "") in ["point", "edge"]:
		var gauntlet: Variant = part.get_meta(&"force_cuff")
		if is_instance_valid(gauntlet) and gauntlet.turns(part, float(hit.get("hardness", 0.3))):
			res.blocked = true
			return res
	if stone_n > 0 and part.stone and not part.severed:
		# Stone takes no wound: it rings and chips, and it breaks (Stone.hit): a limb snaps off with no blood and crumbles on the sand, a statue
		# breaks to pieces like one of marble, and the man in it is dead.
		if float(hit.get("impulse", 0.0)) > 2.0:
			jolt_t = time
		return Stone.hit(self, part, hit, res)
	if float(hit.get("impulse", 0.0)) > 2.0:
		jolt_t = time   # (a blow, a bite, a blast, a fall: a cause to go over by)
	if _shield_takes(hit):
		res.blocked = true
		return res
	# (Ordan) A cut at his neck from the trunk's side of the joint is a cut across his neck: the neck's flesh is the head
	# part's lowest rows (data/wizard_body.json), so the blade goes on there, its plane kept (sever_rules).
	if not sever_rules.is_empty() and part == torso and head != null and is_instance_valid(head) and not head.severed and String(hit.get("type", "")) == "edge" and _at_neck(hit.point):
		var hn := hit.duplicate()
		hn.point = _neck_point(hit.point)
		return apply_hit(head, hn)
	organs_hit = []
	var torso_bleed0 := torso.bleed
	var detached := part.severed
	var neck_cut := false
	var keep_stagger := stagger
	var keep_conc := concussion
	var cracked_before := skull_cracked
	var type: String = hit.get("type", "blunt")
	if type=="blunt" and not hit.has("chip") and part.has_meta(&"ord_lens") and float(hit.get("impulse",0))>0.0:
		var socket_owner: Variant = part.get_meta(&"ord_lens")
		if is_instance_valid(socket_owner):
			socket_owner.bump(self,part,hit.get("point",part.global_position))
	var hardness: float = hit.get("hardness", 0.3)
	var sharpness: float = hit.get("sharpness", 0.0)
	var heavy: float = clampf(hit.get("heavy", 0.0), 0.0, 1.0)
	var J: float = float(hit.get("impulse", 0.0)) * HIT_SCALE
	if type == "blunt" and bool(hit.get("weapon", false)):
		J *= soft_share(float(hit.get("weapon_h", hardness)))
	var inv := part.global_transform.affine_inverse()
	var lp: Vector3 = inv * (hit.point as Vector3)
	# How much bigger the wound is than a man's: a beast's (Beast.CHUNK, set on the blow), a giant
	# foe's (GIANT_CHUNK); a gladiator's as it was.
	var chunk_k := float(hit.get("chunk", GIANT_CHUNK if giant_foe() else 1.0))
	var basis_inv := part.global_transform.basis.orthonormalized().inverse()
	var ld: Vector3 = (basis_inv * (hit.dir as Vector3)).normalized()
	var la: Vector3 = (basis_inv * (hit.get("axis", hit.dir) as Vector3)).normalized()
	# A part's box is the box round its voxels: on a rounded body (a boar's back, a bull's rump)
	# the blade met the box a hand's breadth off the hide, and the cut, the crater and the nick
	# all stopped in the air (user: the boar hardly lost a voxel to a blow). It goes on to the flesh.
	# (A weapon's: the teeth of a bite are where they close, already in the limb.)
	if not detached and hit.get("weapon", false):
		lp = _to_flesh(part, lp, ld, V * Sb * 1.2, V * Sb * 3.0)
	# (Ordan) A spell's blade that comes down the gash an earlier one opened goes on from its floor, as a sword's edge does in a
	# cut already made: met where it stopped last time, a steep cut through the side of the head stopped in the air, short of
	# the neck, the blades after it cutting nothing (_blade_to_flesh).
	elif not detached and not sever_rules.is_empty() and type == "edge":
		lp = _blade_to_flesh(part, lp, ld)
	# (Ordan) Severing takes two stages (DESIGN "כריתה דורשת שני שלבים", every part now): what this blow would take off
	# comes off only if the part was broken, hanging or deep-cut where this blow lands before it (_stage_one); else it is
	# held on (_hold_on). A blast is no exception: one that blows a whole limb to shreds leaves it on him, broken, for the
	# next blow to take off.
	var stage_ok := sever_rules.is_empty() or detached or _stage_one(part, lp)
	# A blast (a thunder pot, powder, Vulcan's fire) meets the armour on the whole side of him turned
	# to it, not at one spot: every plate there is worn by it as hard as it was where the plate sits,
	# and blown off worn through; right against it they all go (user: the pots did no harm to armour,
	# the thunder pot least of all).
	if hit.has("blast") and not detached:
		if not hit.get("nosever", false):   # (Ordan: a blow that may not sever leaves nothing to be torn off later either)
			part.set_meta("torn_ok", true)   # (what is left of it is torn off by the rule of _torn_off)
		_blast_plates(part, inv * (hit.blast as Vector3), float(hit.get("blast_power", J)), float(hit.get("blast_radius", 3.0)), float(hit.get("blast_r", 0.2)), res)
	# Armour takes it first, where there is armour (character.js armorNear): the blow knocks
	# off the plates nearest it, the harder the more, and a bare spot is not covered any more.
	# A leased patch affects only this part and material at the point of contact.
	var fired_material := ""
	if not detached and part.has_meta(&"kiln_skin"):
		var clay_owner: Variant = part.get_meta(&"kiln_skin")
		if is_instance_valid(clay_owner):
			fired_material = clay_owner.take_blow(part, hit)
			if fired_material == "stone" and type in ["edge", "point"]:
				res.blocked = true
				res.armor = true
				res.armor_mat = "stone"
				return res
	# A glass sleeve intercepts one light edge. An enemy's glazed plate
	# listens only to its own physical contact and breaks after the hit.
	if not detached and part.has_meta(&"ord_glass_plate"):
		var glaze: Variant = part.get_meta(&"ord_glass_plate")
		if is_instance_valid(glaze) and glaze.glass_blow(part, lp, type, J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "glass"
			return res
	if not detached and has_meta(&"ord_marble_view"):
		var stone_robe: Variant = get_meta(&"ord_marble_view")
		if is_instance_valid(stone_robe) and stone_robe.shell(part,type,J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "marble"
			return res
	if not detached and type in ["edge","point"] and part.has_meta(&"ord_bark_patch"):
		var bark_guard: Variant = part.get_meta(&"ord_bark_patch")
		if is_instance_valid(bark_guard) and bark_guard.catches_edge(part,lp,J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "wood"
			return res
	if not detached and type == "edge" and part.has_meta(&"ord_steel_stitch"):
		var stitched: Variant = part.get_meta(&"ord_steel_stitch")
		if is_instance_valid(stitched) and stitched.turn_edge(part, lp, J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "steel"
			return res
	if not detached and has_meta(&"ord_puck_skin"):
		var shell: Variant = get_meta(&"ord_puck_skin")
		if is_instance_valid(shell) and shell.stop_puck(self, part, type, J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "ice"
			return res
	# Only an accepted blow may open a seam. Untouchable bodies,
	# petrified parts and shields have already returned above.
	if not detached and hit.has(&"ord_plate_ticket"):
		var bore_event: Object = hit[&"ord_plate_ticket"]
		hit.erase(&"ord_plate_ticket")
		var bore_actor: Node = (bore_event.get_meta(&"ord_plate_bore") as WeakRef).get_ref()
		if is_instance_valid(bore_actor):
			bore_actor.bore_contact(self,part,bore_event,hit)
	if not detached and has_meta(&"ord_quilt") and not hit.get("pure_edge",false):
		var quilt: Variant = get_meta(&"ord_quilt")
		if is_instance_valid(quilt):
			J *= float(quilt.response(self,part,lp,type,J,res))
	var near := [] if detached else _armor_near(part, lp, V * Sb * 1.7)
	if not near.is_empty() and type in ["edge","point"] and has_meta(&"ord_mercury_cuff"):
		var mercury_cuff: Variant = get_meta(&"ord_mercury_cuff")
		if is_instance_valid(mercury_cuff):
			near = near.filter(func(cell: Array) -> bool: return not mercury_cuff.liquid(part,cell[0]))
	if not detached and type=="blunt" and hit.has("gold_under") and not near.is_empty():
		var gild: Variant = instance_from_id(int(hit.gold_under))
		if is_instance_valid(gild) and gild.has_method(&"outside_gold"):
			near = gild.outside_gold(self,part,near)
	if not detached and part.has_meta(&"transmute_locked"):
		var seal_gem: Variant = part.get_meta(&"transmute_locked")
		if is_instance_valid(seal_gem) and seal_gem.turn_edge(part,near,type,J):
			res.blocked = true
			res.armor = true
			res.armor_mat = "emerald"
			return res
	if not detached and type=="edge" and J>0.0 and part.has_meta(&"ord_tanned_skin"):
		var band: Variant = part.get_meta(&"ord_tanned_skin")
		if is_instance_valid(band) and band.has_method(&"slice_binding"):
			band.slice_binding(part)
	var armor_f := 1.0   # what the armour left of the blow (the cap on a blow shrinks with it)
	var stopped := false   # an edge or a point the plate took: only its weight goes on, as a blunt blow
	if not near.is_empty():
		var a0: Dictionary = near[0][0]
		var facing := String(a0.mat)
		if a0.get("ruby_cells",{}).has(near[0][1]):
			facing = "ruby"
			res["ruby_hit"] = true
		if a0.get("emerald_cells",{}).has(near[0][1]):
			facing = "emerald"
			res["emerald_hit"] = true
		if a0.has("kiln_cells") and a0.kiln_cells.has(near[0][1]) and fired_material == "clay":
			facing = "clay"
		# The wisp changes only the leased cells. Never affect replacement armour.
		if a0.has("rust_owner") and a0.get("forge_owner",0) == a0.rust_owner:
			facing = "rust"
			res["rust_hit"] = a0.rust_owner
		if a0.get("hollow_cells",{}).has(near[0][1]):
			res["hollow_hit"] = true
		if a0.get("pyrite_cells",{}).has(near[0][1]):
			facing = "pyrite"
			res["pyrite_hit"] = true
		if a0.get("charcoal_cells",{}).has(near[0][1]):
			facing = "charcoal"
			res["charcoal_hit"] = true
		if a0.get("ossified_cells",{}).has(near[0][1]):
			facing = "bone"
			res["bone_plate"] = true
		if facing=="fish" and a0.has("fish_base"):
			if a0.get("fish_cells",{}).has(near[0][1]):
				res["fish_plate"] = true
			else:
				facing = a0.fish_base
		if a0.has("swapped_cells") and a0.swapped_cells.has(near[0][1]):
			facing = String(a0.swapped_cells[near[0][1]])
			res["exchanged"] = true
		if facing=="leather" and a0.has("tanned_cells"):
			if a0.tanned_cells.has(near[0][1]):
				res["tanned_hit"] = true
			else:
				facing = String(a0.hide_base)
		if a0.has("plumb_cells") and a0.plumb_cells.has(near[0][1]):
			facing = "lead"
			res["plumb_hit"] = true
		if a0.get("iron_cells",{}).has(near[0][1]):
			facing = "iron"
			res["iron_coat"] = true
		if a0.get("leaf_gold",{}).has(near[0][1]):
			facing = "gold"
			res["gold_inlet"] = true
		if a0.get("timber_cells",{}).has(near[0][1]):
			facing = "wood"
			res["wooden_foot"] = true
		if a0.get("sapphire_cells",{}).has(near[0][1]):
			facing = "sapphire"
			res["sapphire_plate"] = true
		var h: float = Data.material(facing).get("hardness", 0.6)
		# A fold left by iron-faced stone opens only the exact cell it bent. The
		# robe already took its share in SpellHits. A blunt blow still meets steel.
		var folded := type == "edge" and a0.has("anvil") and (a0.anvil as Dictionary).has(near[0][1])
		if folded:
			res["bent_plate"] = true
		if type=="edge" and res.get("tanned_hit",false):
			folded = true
		# A weapon that meets the plate at a slant, or a blade that comes in flat, skids off it
		# (a spark, a scrape) and does little to the plate or the man under it; one that meets it
		# square bites.
		var on_plate: Vector3 = a0.pts[near[0][1]]
		var glance := _glance(part, on_plate, ld, type, basis_inv, hit) if hit.get("weapon", false) else 0.0
		if glance > 0.0:
			J *= 1.0 - 0.6 * glance
			if glance > 0.35:
				res.glance = glance
				res.glance_n = (part.global_transform.basis * _surface_normal(part, on_plate)).normalized()
		var force := J * (1.0 + 0.6 * heavy)   # a dent knocks a plate as a cut does; the blow's bite is another matter (armor_f)
		var gone := 0
		var reach := V * Sb * 1.7
		_tuck_hold += 1
		for k in near.size():
			var ad: Dictionary = near[k][0]
			var ci: int = near[k][1]
			# Every plate guards the spot it sits on until it is worn through: each blow near
			# it, from whatever side and at whatever angle, wears it (the nearest most), and
			# at plate_wear it gives and flies off. A blow carrying several plates' worth of
			# wear takes that many of the nearest at once (a hammer through a leather cap), a blunt
			# one more; once one gives, those round it worn most of the way through go with it.
			var thr := plate_wear(String(ad.swapped_cells.get(ci,ad.mat)) if ad.has("swapped_cells") else ad.mat)
			if ad.has("tanned_cells") or ad.has("plumb_cells"):
				thr = _tanned_wear(ad,ci,thr)
			if not ad.has("wear"):
				ad.wear = PackedFloat32Array()
				ad.wear.resize(ad.cells.size())
			ad.wear[ci] += force * (1.0 - float(near[k][2]) / reach)
			if k < int((PLATE_BURST if type == "blunt" else 1.0) * force / thr) or ad.wear[ci] >= thr or (gone > 0 and ad.wear[ci] >= PLATE_SPREAD * thr):
				_knock_plate(part, ad, ci, hit.dir, force)
				gone += 1
		_tuck_end()
		if gone > 0:
			res.armor_hit = gone
		# Plate on plate: armour built thicker (the bench's second and third layers under the
		# blow) takes more of it, a step for each layer beneath the one it struck.
		# (The plates stand off the body, the outer layers furthest: how far out along the
		# blow's path the armour over the spot reaches is how many layers it went through.)
		var in_most := INF
		var out_most := -INF
		for n2 in _armor_near(part, lp, V * Sb * 3.4):
			var off: Vector3 = (n2[0].pts[n2[1]] as Vector3) - lp
			var along := off.dot(ld)
			if (off - ld * along).length() < V * Sb * 1.2:   # under the blow's line
				in_most = minf(in_most, along)
				out_most = maxf(out_most, along)
		var layers := 1 + (int(round((out_most - in_most) / (V * Sb))) if out_most > in_most else 0)
		var piercing := type == "point" and bool(hit.get("pierce_armor", false)) and layers <= PIERCE_LAYERS
		# Flat force lets a cut run through ordinary armour for this blow.
		# Keep real wear, shield interception and both sever gates.
		var pure := type == "edge" and bool(hit.get("pure_edge", false)) and String(a0.mat) not in ["stone", "ice"]
		if pure:
			res["pure_through"] = true
		armor_f = 1.0 if folded or pure else armour_pass(type, h, float(hit.get("mass", 0.0)), layers, piercing)
		J *= armor_f
		res.armor = true
		res.armor_mat = facing   # (what it is made of: only metal rings, Match.hit_sounds)
		# A plate over the spot takes the edge or the point (it is worn by it, above, and flies off
		# when worn through): what goes on into the man is a blunt blow, the plate driven into him,
		# and it opens nothing. Where it has gone, the gap it left lets the next blade in (the
		# plates round the gap still take some of its weight, as before).
		if type != "blunt" and not folded and not pure and facing not in ["clay","charcoal","bone","fish"] and float(near[0][2]) < V * Sb * PLATE_OVER:
			if piercing:
				# An armour-piercing point is not taken: it goes through the plates over its spot, leaving each a hole
				# (a plate gone, as a blow's, flying off), and into the man as the point it is.
				var holes := 0
				_tuck_hold += 1
				for k in near.size():
					if holes >= mini(PIERCE_HOLES, layers) or float(near[k][2]) >= V * Sb * PLATE_OVER:
						break
					var pad: Dictionary = near[k][0]
					if pad.on[near[k][1]] == 1:
						_knock_plate(part, pad, int(near[k][1]), hit.dir, force)
						gone += 1
					holes += 1
				_tuck_end()
				if gone > 0:
					res.armor_hit = gone
				res.pierced_armor = true
			else:
				type = "blunt"
				hardness = minf(hardness, h)
				stopped = true
				res.stopped = true
	if not detached and not hit.get("pure_edge",false) and type=="edge" and has_meta(&"ord_iron_coat"):
		var patch_owner: Variant = get_meta(&"ord_iron_coat")
		if is_instance_valid(patch_owner) and patch_owner.turn_edge(self,part,lp,J):
			type = "blunt"
			stopped = true
			res.stopped = true
			res["iron_coat"] = true
	var bleed_before := part.bleed
	var artery_before_seal := part.artery
	var hp_before_seal := part.hp
	if cloth_hook.is_valid():
		_cloth_ctx = {"type": type, "lp": lp, "ld": ld, "la": la, "J": J, "hardness": hardness, "sharpness": sharpness}
	var dmg := 0.0
	# What the trainer's Ictus puts behind the blow reaches the damage a blow is held to as well (a blow
	# that was at its cap did the same at any strength of blow: the +9% of a few sessions was not felt).
	var might := clampf(float(hit.get("might", 1.0)), 1.0, 2.0)
	var remove := []
	var vfs := part.vf * part.part_scale
	# A wound is the size of what made it: a gladius opens the same cut in a giant as in a man
	# (sized to the man it was in, every blow took a slab out of a giant).
	var wsz := clampf(float(hit.get("wsz", S)), 0.5, 4.0)
	var hollow := 0.0 if detached else _hollow(part, lp, ld, V * Sb * 1.6)
	if type == "edge":
		var edge_v: Vector3 = hit.get("edge", Vector3.ZERO)
		var align := abs(ld.dot((basis_inv * edge_v).normalized())) if edge_v != Vector3.ZERO else 0.5
		var eff := hardness * sharpness * (0.12 + 0.88 * pow(align, 1.5))
		dmg = J * 2.4 * eff + (J * 0.6 if align < 0.35 else 0.0)
		if align < 0.35:
			stagger = minf(1.0, stagger + J / float(mods.get("footing", 1.0)) * 0.006)
			res.slid = true
		part.bleed += dmg * 0.05 * (2.0 if hit.get("serrated", false) else 1.0)
		var big: float = maxf(1.0, S)
		# (A foe's size counts against a blade no more than a big man's and a half: the elephant,
		# the mammoth and the dragon took no harm at all from a good cut, user.)
		var big_c: float = maxf(1.0, _bone_s())
		# A light cut only opens the skin; the depth climbs faster than the blow (a full swing
		# of a keen blade still goes through a limb in one).
		var bite := J * eff * (1.0 + 0.8 * heavy)
		var depth: float = minf(0.3 + 0.2 * heavy, 0.011 * bite * clampf(bite / 30.0, 0.3, 1.0)) * Sb / pow(big_c, 1.5) * chunk_k
		# No one blow goes through: at most a share of how thick the part is there (a light cut
		# a sixth, the hardest a little over half). Through comes from blows into the same wound,
		# each one carrying on from where the last one stopped (_wound below).
		var thick := 2.0 * (absf(ld.x) * part.half_ext.x + absf(ld.y) * part.half_ext.y + absf(ld.z) * part.half_ext.z)
		# The trunk is the hardest to cut through: ribs, spine and a body's depth of flesh (a man,
		# a beast or a monster); it takes many hard blows in one wound to halve one. The share is
		# of a body the blade's own size: a man's sword goes no deeper into a giant than into a man.
		# (A beast's head, though, cuts as a limb does: behind its skull it is jaws and muscle, and
		# the lion's, the bear's, the elephant's took a tenth of their voxels in twenty cuts, user.)
		var trunk := 0.55 if part == torso or (part == head and not (self is Beast)) else 1.0
		# (Ordan: his neck is cut as a limb is, not as a skull: across it the head comes off, as an arm does.)
		if part == head and not sever_rules.is_empty() and (_in_neck_band(lp) or _through_neck(lp, la.cross(ld))):
			trunk = 1.0
			neck_cut = true
			_neck_plane = []
		# (A blow past the 0.45 a hard one gets goes on a little deeper, the harder it came: past_cap.)
		depth = minf(depth, thick * minf(1.0, wsz / maxf(1.0, _bone_s())) * past_cap(0.1 + 0.35 * maxf(0.0, bite) / 60.0, 0.45) * trunk)
		# The rig stays stable. Convert the edge's depth in metres to the
		# actual fraction of this fitted limb, before the ordinary bone test.
		if hit.has("tailor_depth"):
			depth *= float(hit.tailor_depth)
		# A cut is the size of the blade that made it (user: a wound was a hand's breadth across
		# whatever opened it, a third of an upper arm at one hard blow): as wide as the blade is thick
		# where it landed, and as long as its own keen run reaches from there, towards its low end
		# and towards its high end (hit.blade: Weapon.blade_at). A paw's claws, which are no blade,
		# open a paw's breadth a forearm's length each way, as they did.
		var blade: Vector3 = hit.get("blade", Vector3.ZERO)
		# (Never narrower than a row of the part's own voxels: on a beast's voxels, three times a
		# man's, the blade's own breadth fell between the rows and a cut that landed took nothing,
		# from one side or another: a dragon's horn, the elephant's leg, user.)
		var width := maxf(blade.x * 0.5 if blade.x > 0.0 else V * wsz * (0.75 + 0.5 * heavy), vfs * 0.55)
		# A blow that cuts at all goes at least one layer of voxels deeper into the wound: shorter
		# than a voxel, the same light blows only ever scraped the same mouth of it.
		depth = maxf(depth, vfs * 1.1)
		if J * eff > 3.0 * big_c:
			var n := la.cross(ld)
			if n.length_squared() < 1e-4:
				n = Vector3(1, 0, 0)
			n = n.normalized()
			if neck_cut:
				_neck_plane = [lp, n, width]   # (Ordan: the plane the head comes off along: _neck_through)
			# How far along the blade the cut reaches from the place it touched: back along it and on.
			var reach_lo := (0.24 + 0.08 * heavy) * wsz
			var reach_hi := reach_lo
			if blade.x > 0.0:
				reach_lo = blade.y
				reach_hi = blade.z
			var span := (reach_lo + reach_hi) * 0.5
			var mid := (reach_hi - reach_lo) * 0.5
			# A blade landing beside an open slot slides into it (a giant's voxels are wider than
			# a man's cut: blows a hand's breadth apart on him opened a new slot each, and none
			# of them ever got through). A blade's own cut is as thin as the blade, and a slot
			# within a hand's breadth draws it in (_slot_draws), as far off as cuts ran together
			# when each was a hand's breadth wide: a limb is still chopped off by blows about one place.
			if not detached:
				if blade.x > 0.0:
					lp += n * _slot_draws(part, lp, ld, n, width, la, span, vfs, mid, V * wsz * (0.75 + 0.5 * heavy) + vfs * 1.1)
				else:
					lp += n * _slot_beside(part, lp, ld, n, width, la, span, vfs)
			# A blade follows the wound: a second blow into an open cut starts where the first
			# one stopped, so a thick limb is chopped through blow by blow instead of each one
			# only scraping the same mouth of the wound.
			var open := 0.0 if detached else _wound(part, lp, ld, n, width, la, span, depth, mid)
			# A slot already out of the far side of a limb too broad for the blade (a giant's
			# thigh under a man's sword: the cut was through, and the leg hung on by its sides
			# for good) widens instead of deepening: the blade in the slot takes the flesh
			# beside it, a layer a blow, until the limb is off.
			var slot_through := false
			if not detached and part != torso:
				var slot := _slot(part, lp, ld, n, width, la, vfs)
				if slot.y <= 0.0:
					slot_through = true
					reach_lo = maxf(reach_lo, slot.x + depth)
					reach_hi = maxf(reach_hi, slot.x + depth)
			var lps := part.local_positions()
			var back := -V * Sb
			var deep := depth + open
			var side := _tie_side(part, n)
			if not detached and part != torso:
				_limb_plane = [lp, n, width]
			if hit.get("seam_safe", false):
				# A strap cutter never carries the depth of a previous wound forward.
				deep = minf(depth, float(Tuning.arr("blades.cut_depth_cm")[0]) * 0.01)
			# (A slot through the limb is widened, not deepened: that is not held to the depth it has.)
			var sawing := false
			# (A touch: a blow under 3 * SAW_FULL * big_c, or one that a hand slower than SAW_HAND draws, whatever the weapon's weight makes of it.)
			var touch: bool = saw_limit_on and not detached and (J * eff < 3.0 * big_c * SAW_FULL or float(hit.get("hand", 99.0)) < SAW_HAND)
			if touch and not slot_through:
				# A weak blow's slot stays short of the limb's far side however often it is made: the share of the limb's thickness along the blow that the blow's strength gives (SAW_THICK for one
				# that only just cuts, more as it nears SAW_FULL times that), less the slot's depth already. (In the blade's own units, V and the weapon's size, 1.5 of them free, the slot was
				# a hand's breadth and more: through a forearm's whole thickness, and a gladius' slot at 4 m/s took six touches to leave it hanging: the owner's first video, again.)
				var wound_now := maxf(open, _mouth(part, lp, ld, n, width, la, span, depth, mid))
				var share := SAW_TOUCH if float(hit.get("hand", 99.0)) < SAW_HAND else SAW_THICK + SAW_THICK_TO * clampf((J * eff / (3.0 * big_c) - 1.0) / (SAW_FULL - 1.0), 0.0, 1.0)
				var room := thick * share - wound_now
				if room <= 0.0:
					sawing = true
				else:
					deep = minf(deep, room + open)
			for i in (PackedInt32Array() if sawing else _box_cells(part, lp, ld, la, back, deep, reach_lo, reach_hi, width)):
				var d := lps[i] - lp
				var a := d.dot(ld)
				var along := d.dot(la)
				var off := d.dot(n) * side
				# (Each span takes its near end and leaves its far one. A cut exactly as wide as three rows laid its edges on two rows
				# at once, and rounding chose none, some or both: the same blow took 12, 16 or 24 voxels and opened an artery or did not.
				# Across the limb the row it takes is the one away from the great vessel, whichever way the edge was turned: _tie_side.)
				if a > back - ROW_TIE and a < deep - ROW_TIE and off > -width - ROW_TIE and off < width - ROW_TIE and along > -reach_lo - ROW_TIE and along < reach_hi - ROW_TIE:
					remove.append(i)
			# A non-severing surface edge stops at the first bone voxel.
			# The ordinary notch test also cracks on pressure alone, so
			# it must honour the same bone protection as the cut itself.
			var surface_only := bool(hit.get("bone_safe", false)) and bool(hit.get("nosever", false))
			remove = _stop_at_bone(part, remove, lp, ld, 0.0 if surface_only else bite, res, touch)
			if surface_only and hit.has("drop_room") and remove.size() > int(hit.drop_room):
				remove.resize(int(hit.drop_room))
			if not detached:
				if not surface_only:
					_edge_on_bone(part, remove, lp, ld, J, res, n if blade.x > 0.0 else Vector3.ZERO)
				# (And how much of a limb the blade's own cut leaves across it: break_loose.)
				if blade.x > 0.0 and part != torso and not remove.is_empty():
					_cut_left = part.left_across(lp, n, width - ROW_TIE, remove)
	elif type == "point":
		var eff := hardness * sharpness * maxf(0.15, la.dot(ld))
		# Driven home in a thrust the point goes in deep, the body's weight behind it: a
		# longer, wider channel and the harm that goes with it (a prick of the tip did little).
		var th := clampf(float(hit.get("thrust", 0.0)), 0.0, 1.0)
		dmg = J * 2.8 * eff * (1.0 + 0.7 * th)
		part.bleed += dmg * 0.07
		var depth: float = minf(0.3 + 0.2 * heavy + 0.25 * th, 0.02 * J * eff * (1.0 + 0.8 * heavy) * (1.0 + 0.6 * th)) * Sb * chunk_k
		# A stab or a thrown point goes in, it rarely comes out the far side: at most a share of
		# the thickness along its line (a thrown one less, the shaft takes the blow's way off;
		# a thrust more, the whole man leaning on it). The share is of a body the blade's size, as a
		# cut's is (a beast's or a giant foe's no bigger than a big man's and a half: made easier on
		# them, the slash got further into a hide than a committed thrust did), and a beast's head
		# takes it as a limb does, as it takes a cut.
		var stab := J * eff * (1.0 + 0.8 * heavy) * (1.0 + 0.5 * th)
		# (A thrust takes more weight behind it to go as deep as it can: the stronger the man and the
		# heavier his weapon, the nearer the most; a trunk is gone through by two or three thrusts into
		# the same wound, not by one: user.)
		var stab_full := 70.0 + 30.0 * th
		var thick_p := 2.0 * (absf(la.x) * part.half_ext.x + absf(la.y) * part.half_ext.y + absf(la.z) * part.half_ext.z) * minf(1.0, wsz / maxf(1.0, _bone_s()))
		depth = minf(depth, thick_p * (0.2 + 0.4 * clampf(stab / stab_full, 0.0, 1.0) + 0.2 * th) * (0.75 if hit.get("thrown", false) else 1.0) * ((0.6 + 0.1 * th) if part == torso or (part == head and not (self is Beast)) else 1.0))
		# A bodkin goes right through a part it can: a narrow channel from where it went in to the far side
		# of it (and a little past), where a stab goes in a share of the way. What bone is in its way still
		# turns it (below), and then it did not get through. (A part thicker than the arrow is long is
		# not gone through, a giant's trunk: it goes in as a stab does.)
		var far := INF
		if hit.get("through", false) and not detached and part.chord(lp, la) <= VoxelPart.THROUGH_MAX:
			far = part.leave_box(lp, la)
			depth = far + V * Sb * 0.5
		if J * eff > 2.5:
			var r := (vfs * 1.1 * wsz) if far < INF else V * wsz * lerpf(1.2 + 0.5 * heavy, 0.7 + 0.3 * heavy, th)
			var open := 0.0 if detached else _wound(part, lp, la, Vector3.ZERO, r, Vector3.ZERO, 0.0, depth)
			# (Only the live voxels round the channel: the whole part voxel by voxel, for each nail
			# of a pot's hail, was a hitch.)
			var half := (depth + open + V * Sb) * 0.5
			var lps := part.local_positions()
			for i in part.voxels_within(lp + la * (half - V * Sb), sqrt(half * half + r * r) + vfs * 0.01):
				var d := lps[i] - lp
				var along := d.dot(la)
				if along > -V * Sb and along < depth + open and (d - la * along).length() < r:
					remove.append(i)
			# A point goes between the ribs more often than not (a chop meets them flat): the bones
			# turn it only when it comes in weakly, a thrust hardly at all.
			remove = _stop_at_bone(part, remove, lp, la, stab * (2.2 + 2.5 * th), res)
			if far < INF and not remove.is_empty():
				# Through if the channel's last voxels are at the far side: its way out (and a smear of blood
				# round it, where the point came out).
				var deepest := 0.0
				for i in remove:
					deepest = maxf(deepest, (lps[i] - lp).dot(la))
				if deepest >= far - vfs * 2.5:
					res.through = true
					part.wound(lp + la * far, r * 2.2, "blood")
					# (An armour-piercing point comes out through the plate over its way out as it went in through the one it met:
					# a hole there too.)
					if hit.get("pierce_armor", false):
						var out_pl := _armor_near(part, lp + la * far, V * Sb * PLATE_OVER)
						if not out_pl.is_empty():
							_tuck_hold += 1
							_knock_plate(part, out_pl[0][0], int(out_pl[0][1]), hit.dir, J)
							_tuck_end()
							res.armor_hit = int(res.get("armor_hit", 0)) + 1
	else:
		# A blunt blow does its harm inside: bruising, crushed flesh and broken bone. A club or a
		# hammer in earnest is as dangerous as a blade, only in a different way.
		# Hard and heavy hurts more than soft and light: a steel mace far more than a wooden stick.
		dmg = J * 1.9 * (0.55 + 0.6 * clampf(hardness, 0.0, 1.0))
		var shielded := part == head and not skull_cracked   # (as it was before this blow)
		# It rocks him more than a cut does, but one fair blow of a hammer does not floor a man
		# (user: blunt weapons knocked men down far too easily).
		# A beast or a giant is rocked and rung the less the bigger it is: a club that reels a man
		# hardly shifts a bull's weight, and its skull is as much thicker (user: monsters and
		# beasts fell too easily from blunt blows). A man's as it was.
		var heft := maxf(1.0, S)
		stagger = minf(1.0, stagger + J / float(mods.get("footing", 1.0)) * 0.0065 / sqrt(heft))
		if part == head:
			concussion = minf(1.0, concussion + J * 0.009 * (1.6 if skull_cracked else 1.0) / heft)
		if (part == torso or part == head) and not detached:
			_bruise_organs(part, lp, ld, J)
			_break_trunk_bones(part, lp, J, heavy, res)
		if part == torso and lp.y < 0.0 and J > 8.0 and not detached:
			stamina = maxf(0.0, stamina - J * 0.6)
			res.winded = true
		# A giant's bones are as much thicker as he is bigger: what breaks a man's thigh only
		# bruises his.
		var big := maxf(1.0, S)
		# Every fair blunt blow on a limb is laid up against its bone: one breaks open only after
		# many (OPEN_AFTER), see _battered.
		if not detached and part != torso and part != head and J >= BLOW_COUNTS_J * big:
			part.set_meta("blunt_blows", int(part.get_meta("blunt_blows", 0)) + 1)
		# (A cracked bone gives way to less.) A weapon made to crush (a mace, a hammer, a club of
		# hard wood) is what breaks bones: the harder its head, the less it takes and the surer it
		# is, and the worse the break (user: blunt breaks, sharp cuts). Fists and kicks as before.
		var ck := clampf(hardness, 0.0, 1.0) if hit.get("weapon", false) and not stopped else 0.0
		var cr := part.fracture == 1
		# A fist or a foot bruises, rocks and stuns a limb, it does not break its bone (a jab is felt, but
		# an arm broke at the lightest touch: user) short of a giant's; nor does a soft weapon, a rubber
		# chicken, a fish.
		var bone_safe: bool = (bool(hit.get("unarmed", false)) and J < BONE_FIST_J * big) or (bool(hit.get("weapon", false)) and hardness < BONE_SOFT_H) or bool(hit.get("bone_safe", false))   # (Ordan: a rune's blow that may not crack a bone, DESIGN rule 1)
		if not bone_safe and not detached and J > ((10.0 if cr else 16.0) - 9.0 * ck) * big and not part.fractured and part != torso and part != head and randf() < (J - ((8.0 if cr else 14.0) - 9.0 * ck) * big) * 0.06 * (1.0 + heavy) * (1.0 + 1.2 * ck) / (float(mods.toughness) * big):
			# (The hard head makes the break worse, but out through the skin only a very hard
			# blow goes, whatever struck it.)
			var jb := J * (1.0 + 0.25 * ck)
			if J < OPEN_J * big:
				jb = minf(jb, OPEN_J * big - 0.01)
			_fracture(part, lp, jb, res, -1, ld)
		# A burst (a thunder pot, powder going off) blows a crater out of the side of the part
		# turned to it, at its nearest point to where it went off (not the part's middle): as
		# wide as the blast was strong (blast_r) right against it, nothing a little way off.
		if hit.has("blast"):
			var at_b: Vector3 = inv * (hit.blast as Vector3)
			var bp: Vector3 = at_b.clamp(-part.half_ext, part.half_ext)
			var rb: float = (float(hit.blast_r) - 0.6 * at_b.distance_to(bp)) * armor_f * chunk_k
			for i in (_ragged(part, bp, rb, is_hard(part)) if rb > 0.0 else PackedInt32Array()):
				if not (shielded and part.organ[i] == Anatomy.BRAIN):
					remove.append(i)
			# (Ordan: one blast does not take a whole limb off, and a trap's never: what may not come off is not blown to
			# nothing either. Shreds of it stay on him, broken, for the next blow to tear off: _blast_spare.)
			if not sever_rules.is_empty() and not detached and part != torso and part != head and (not stage_ok or bool(hit.get("nosever", false))):
				var n0 := remove.size()
				remove = _blast_spare(part, remove, bp)
				if remove.size() < n0 and part.fracture < 2:
					_fracture(part, lp, J, res, 2, ld)   # (blown to shreds: broken through, the first stage)
			if not remove.is_empty():
				part.bleed += J * 0.02
				if not detached and not part.fractured and part != torso and part != head and remove.any(func(i): return part.bone[i]):
					_fracture(part, lp, J, res, 3 if _opens(part, J) else 2, ld)   # (blown to the bone)
		# The crater a blow leaves: from a fair knock up, as wide as it was hard.
		elif J > 9.0 + 6.0 * ck or (hollow > 0.0 and J > 6.0):
			# (Armour over the spot keeps the crater small too, else a giant's hammer took a
			# helmeted head clean off in one while the number on it said a bruise.) A crushing
			# weapon's harm goes in, to the bone: the flesh is bruised and pulped, little of it
			# knocked away (a mace took lumps out of a limb like an axe).
			# (A blow past the width a hard one is held to goes on a little wider, the harder it came: the
			# same crater up to J 28, then more, as the root of the force: past_cap.)
			var r: float = (past_cap(0.03 + maxf(0.0, J - 9.0) * 0.0028 * (1.0 + heavy), 0.09 + 0.04 * heavy, 3.0) + minf(0.03, hollow * 0.3)) * wsz * armor_f * float(hit.get("pull", 1.0)) * (1.0 - 0.45 * ck)
			if fist_crater_on and bool(hit.get("punch", false)):
				# (A jab at J 30 took 59 voxels out of a trunk, a hole of two hands' breadth: user, "the fists are far too strong, they take pieces off an opponent". A giant's fist is as big as he is: from
				# wsz 1.15 on the crater grows to what it was, at 1.4 and over. A kick's crater is as it was: it has its own tests, and the owner spoke of the fists.)
				r *= lerpf(FIST_CRATER, 1.0, clampf((wsz - 1.15) / 0.25, 0.0, 1.0))
			if ck > 0.0 and not detached:
				part.wound(lp, minf(0.14, 0.05 + J * 0.002) * Sb, "bruise")
			var at := lp + ld * hollow
			var crater := _ragged(part, at, r, is_hard(part))
			# A beast's or a giant's limb is not hollowed through by blows (the owner's third video: "the gorilla is completely hollow": four blows of a heavy hammer into one place of a thigh dug a window right through it,
			# and it hung on by its rim, a frame with the stands to be seen through it): as the anvil leaves a trunk the far CRUSH_KEEP of its thickness, a limb keeps the far CRUSH_KEEP of its own along the blow, whole.
			if limb_floor_on and not detached and part != torso and part != head and (self is Beast or giant_foe()):
				crater = _crush_spare(part, crater, ld)
			# The skull spreads a blow to the head: the brain under it is shaken (bruised, the
			# concussion above), not crushed away, until the skull has cracked.
			for i in crater:
				if shielded and part.organ[i] == Anatomy.BRAIN:
					continue
				if bone_safe and part.bone[i] and part != torso and part != head:
					continue   # (a fist's crater stops at the bone: it bruises it, it does not knock it out)
				remove.append(i)
			part.bleed += J * 0.02
			# A crater down into the bone of a limb has broken it.
			if not detached and not part.fractured and part != torso and part != head and remove.any(func(i): return part.bone[i]):
				_fracture(part, lp, J, res, -1, ld)   # (a crack, or through, as hard as it was)
	# A limb broken under the skin, beaten on again and again and then struck very hard: the
	# broken ends are driven out through the flesh (user: an open break only after many blunt
	# blows, one of them very hard, as it happens). A blade or a point cuts the broken limb, it
	# does not drive the bone out of it.
	if not detached and (type == "blunt" or type == "chariot") and part.fracture == 2 and part != torso and part != head and _opens(part, J):
		_fracture(part, lp, J, res, 3, ld)
	# Ribs give under any blow that reaches them: a blade or a point that cuts into them breaks
	# them as a club does.
	if not detached and part == torso and type != "blunt" and res.get("bone", false) and J > 14.0:
		_break_rib(lp, J, res)
	# A crushing bite (or weight) smashes a crater whatever kind of blow it is; what it breaks
	# loose falls away as pieces.
	var crush: float = float(hit.get("crush", 0.0))
	if crush > 0.0:
		# A bite is a mouthful of a limb, not the whole of it at once: the crater never wider than
		# most of the limb's thickness (a big beast's bite took an arm's whole width, the arm gone
		# at a bite however lightly it closed: user). (A falling anvil still flattens what it lands on.)
		if hit.get("bite", false) and part != torso and part != head:
			crush = minf(crush, CRUSH_OF_LIMB * minf(part.half_ext.x, part.half_ext.z))
		# (A bite pulled, a crocodile's or a wrench of its roll, takes as much smaller a mouthful.)
		if hit.get("bite", false):
			crush *= float(hit.get("pull", 1.0))
		# From the nearest point of the part (a heavy thing's middle may be outside it).
		var cp := lp.clamp(-part.half_ext, part.half_ext)
		var crushed := _ragged(part, cp, crush, is_hard(part))
		# A falling anvil flattens the front of a trunk; it does not scoop him out through to the skin of his back (user: "when the anvil
		# hits him he looks hollow inside"): the far CRUSH_KEEP of the trunk's thickness along the blow stays, a floor to the crater.
		if part == torso and not detached and hit.get("mangle", false):
			crushed = _crush_spare(part, crushed, ld)
		for i in crushed:
			remove.append(i)
		part.bleed += J * 0.03
	# The bone standing out of an open break is voxels like all the rest (user: everything breaks):
	# a blow that meets it (its own box takes it: VoxelPart._fit_bone_shape), or the torn flesh
	# round it, knocks its cubes off, the harder the more, and snaps the end off when it goes
	# through the shaft; the pieces fly.
	if not detached and not part.bo_pos.is_empty():
		var along_b := clampf((lp - part.bo_origin).dot(part.bone_dir), part.bo_skin, part.bo_top)
		var on_shaft := lp.distance_to(part.bo_origin + part.bone_dir * along_b) <= part.bo_r + vfs * 1.5
		if on_shaft or lp.distance_to(part.bone_wound) <= part.bo_r * 2.5:
			var rad := part.bo_s * clampf(1.5 + J * 0.045 * (1.0 + heavy) * (1.4 if type == "blunt" else 1.0), 1.5, 7.0)
			var bits := part.break_bone_out(lp, rad)
			if not bits.is_empty():
				res["bone_bits"] = bits.size()
				Chunk.spawn(part, bits, hit.dir as Vector3)
				bone_bits_lost.emit(self, parts.find(part), lp, rad)
	# Every cut or stab that lands takes something with it: under the threshold for a real wound
	# it still nicks a few voxels out at the point it struck, more the harder it came in.
	if remove.is_empty() and not detached and type != "blunt" and J * hardness * sharpness > 1.0:
		var rn := vfs * (0.75 + minf(1.6, J * hardness * sharpness * 0.08)) * chunk_k
		for i in part.voxels_within(lp, rn):
			if not part.bone[i]:
				remove.append(i)
	if hollow > 0.0 and not detached:
		dmg *= 1.0 + minf(0.4 if type == "blunt" else 1.0, hollow / 0.1)
	if part == torso or part == head:
		stagger = minf(1.0, stagger + J / float(mods.get("footing", 1.0)) * 0.004)
	# A blow across the face near the eyes: the view closes in from the edges (players), the
	# aim wanders (everyone). It heals a little over the fight.
	if part == head and not detached and lp.z > V * Sb * 0.5 and absf(lp.y - V * Sb * 0.6) < V * Sb * 1.6 and J > 5.0:
		eye_hurt = minf(1.0, eye_hurt + J * (0.012 if type == "blunt" else 0.025))
	# An arm flinches from a weapon's blow only if it has weight behind it: a slow touch of a blade,
	# a stroke spent, is felt but the arm swinging on goes on with its stroke (user: a weak blow
	# with nothing behind it took his arm out of his own stroke). The harder, the longer. (The
	# rest flinch from any blow, as they did, and an arm from a bite, a claw or a fist.)
	var jf: float = J - (FLINCH_J if hit.get("weapon", false) and _arm_striking(part) else 0.0)
	if jf >= 0.0 and not detached and part.parent_part and part.parent_part != torso:
		part.parent_part.flinch_t = maxf(part.parent_part.flinch_t, 0.1 + jf * 0.005)
	if not detached:
		# A wrecked trunk holds him up worse: every blow rocks him more.
		stagger = minf(1.0, stagger + J / float(mods.get("footing", 1.0)) * 0.0035 * (1.0 + injury) * (1.0 + 0.8 * (1.0 - minf(1.0, stamina / 40.0))) * (1.0 + 0.8 * (1.0 - torso.function())))
		if jf >= 0.0:
			part.flinch_t = maxf(part.flinch_t, minf(0.3, 0.08 + jf * 0.006))
		if push_t <= 0.0 and J > 4.0:
			push_t = 0.3
			# A fighter takes a blow and fights on: it rocks him, it does not bowl him over.
			var push: float = minf(60.0 if hit.get("thrown", false) else 32.0, J * (1.6 if hit.get("thrown", false) else 0.8)) * MS * S
			var dv: Vector3 = hit.dir
			torso.apply_central_impulse(Vector3(dv.x * push, 0, dv.z * push))
	if part.prosthetic != "":
		part.bleed = bleed_before
		dmg *= 0.5
	# A point (an arrow, a bolt, a thrust) goes into a giant as it goes into a man: flesh is
	# flesh, and its size soaks it only a little (thirty arrows left the titan at 88%: user).
	var soak := pow(S, 0.5 if type == "point" else 1.5) * float(mods.toughness)
	dmg *= part.mult / soak * (0.75 if part == torso or part == head else 1.0)
	if boss:
		dmg *= 0.6
	# What one blow of a held edge or crushing weapon can do at the most is the share of its ceiling that the hand's effort gives (the owner: "the moment a player takes the greatsword the campaign is too
	# easy: he swings it fast and strong, and every monster dies at once", "the fix must hold for every weapon"): the ceilings below are reached by any heavy or long weapon at 6 m/s of the hand, where a
	# gladius needs 9 to 12 (a Big Lion's head dies in 8 blows of a greatsword, a longsword or an executioner's axe from 7 m/s, in 17 of a gladius at 6 and 11 at 7). The hand's speed over EFFORT_FULL
	# (8 m/s), not under EFFORT_MIN (0.4) of it: a blow made with a slow hand, however heavy what it swings, is not a full blow's. A weapon whose blows are under the ceiling (the gladius at 6 m/s)
	# is as it was; a thrust, a bite, a thrown weapon (no hand: `hand` 99) and every blow made without a hand are not held.
	var effort := 1.0
	if effort_ceiling_on and bool(hit.get("weapon", false)) and type != "point":
		var hand_v := float(hit.get("hand", 99.0))
		if hand_v < 90.0:
			effort = clampf(hand_v / EFFORT_FULL, EFFORT_MIN, 1.0)
	if part == torso or part == head:
		# (A thrust driven home goes past the cap a blow keeps to: it is the deep wound that kills.)
		# (Armour counts against a heavy blow too: a blow past the cap is capped lower for it,
		# else a club through a steel cuirass hurt as much as through a tunic.)
		dmg = minf(dmg, (16.0 if part == head else 28.0) * effort * might * (1.0 + 0.7 * clampf(float(hit.get("thrust", 0.0)), 0.0, 1.0)) * lerpf(1.0, clampf(float(hit.get("tpower", 1.0)), 0.2, 1.3), clampf(float(hit.get("thrust", 0.0)), 0.0, 1.0)) * part.mult / float(mods.toughness) * (0.7 if boss else 1.0) * armor_f * float(hit.get("pull", 1.0)))
	elif not detached:
		# A limb too: one blow (a dragon's bite, a rhino's horn) cannot take a whole limb's
		# worth of hurt; cutting it clean off is the blade's work (the wound above), not the
		# number's.
		dmg = minf(dmg, (BITE_LIMB if hit.get("bite", false) else (LIMB_BLOW_BEAST if self is Beast else LIMB_BLOW)) * effort * might * part.mult / float(mods.toughness) * (0.7 if boss else 1.0) * armor_f * float(hit.get("pull", 1.0)))
	# One blow opens one wound: however hard it came, the bleeding it starts is bounded (a
	# dragon's bite once bled a man white in a minute from a single wound); a cut artery is
	# its own matter (part.artery), and wound on wound still adds up.
	if not detached:
		part.bleed = minf(part.bleed, bleed_before + BLEED_BLOW * (BITE_BLEED if hit.get("bite", false) else 1.0))
	if dying > 0.0 and not detached:
		dying = maxf(0.0, dying - 2.5)   # every blow on a man at death's door hurries it
	if detached:
		stagger = keep_stagger
		concussion = keep_conc
		dmg = 0.0
	# (What the same lunge has already done to this part is not done twice: Combat "prior".)
	if not detached and float(hit.get("prior", 0.0)) > 0.0:
		dmg = maxf(0.0, dmg - float(hit.prior))
	if hit.has("toll") and not detached:   # (Ordan: what is left of what one throw may cost him: PartySmash.toll)
		dmg = minf(dmg, float(hit.toll.hp))
		remove = _within_toll(part, remove, lp, int(hit.toll.vox))
	# (Ordan: a cut across his neck bleeds; it does not ring his head out: the cut that goes through ends him by the head
	# coming off, not by a knock-out first.)
	if neck_cut:
		dmg *= float(sever_rules.get("neck_hp_share", 1.0))
	# Record the actual wound after shields, stone and neck redirection.
	if dmg > 0.0 and part.hp > 0.0:
		res["injured_part"] = part.get_instance_id()
	part.hp = maxf(0.0, part.hp - dmg)
	res.dmg = dmg
	# Blood runs from every cut and stab that opened the skin (a bruise does not bleed).
	if hit.get("necrotic_cut", false) or hit.get("closed_contact", false):
		# A pulse under the skin or a water jet can still take matter.
		# Neither adds external flow to an undamaged or an older cut.
		part.bleed = bleed_before
	if not detached and type != "blunt" and part.bleed > 0.05 and not hit.get("necrotic_cut", false):
		part.add_drip(lp.clamp(-part.half_ext, part.half_ext))
	if not hit.get("necrotic_cut", false):
		pain = minf(1.0, pain + dmg / 70.0)
	var steady: bool = bool(mods.get("unstoppable", false)) and blood > 40.0
	if concussion > 0.85 and state == "stand" and not steady:
		fall(3.0)
	if stagger > 0.95 and J >= 22.0 * maxf(1.0, S * 0.8) * float(mods.get("footing", 1.0)) and state == "stand" and not steady:
		fall(1.5 / float(mods.get("footing", 1.0)))
	# (Ordan: a cut or a point that opened no skin under a wizard's robe leaves its mark on the cloth, ClothLayer, not a smear
	# of blood on it: torn cloth must never read as a wound. The bleeding it starts is as it was.)
	var clothed: bool = cloth_hook.is_valid() and type != "blunt" and part.fine.has("d") and not ((part.fine.d as Dictionary).get("cl", PackedInt32Array()) as PackedInt32Array).is_empty()
	if remove.is_empty() and not detached and J > 3.0 and not clothed and not hit.get("necrotic_cut", false):
		var bruise := type == "blunt"
		part.wound(lp, (minf(0.13, 0.05 + J * 0.003) if bruise else V * 1.6) * Sb, "bruise" if bruise else "blood")
	if not remove.is_empty():
		cut_force = J * hardness * sharpness * (1.0 + heavy)
		# (A falling anvil is let by both limits below: thirty kilos of iron pulps what it lands on, a head too: `mangle`.)
		var mangle: bool = bool(hit.get("mangle", false))
		if remove.size() > 80 * 8 * (3 if mangle else 1):
			var away := _far_from(part, lp, remove)
			remove.sort_custom(func(a: int, b: int) -> bool: return away[a] < away[b])
			remove = remove.slice(0, 80 * 8 * (3 if mangle else 1))
		# The skull and the depth of it: no one blow takes more than a quarter of the brain, so a
		# head is split blow after blow, not ended by one.
		if part == head and not detached and not mangle:
			var cap := ceili(0.25 * float(organ_total.get(Anatomy.BRAIN, 0)))
			var brain := remove.filter(func(i): return part.organ[i] == Anatomy.BRAIN)
			if brain.size() > cap:
				var deep := _far_from(part, lp, brain)
				brain.sort_custom(func(a: int, b: int) -> bool: return deep[a] < deep[b])
				var spare := {}
				for i in brain.slice(cap):
					spare[i] = true
				remove = remove.filter(func(i): return not spare.has(i))
		# Talos' heel (mods.plug, the part the nail is in): a blow that takes any of the nail takes all of it, and what it held pours out.
		var nail := []
		if not plug_out and mods.get("plug") != null and part.part_name == String(mods.plug) and not detached:
			nail = MonsterLook.plug_cells(part)
			if not nail.is_empty() and remove.any(func(i): return nail.has(i)):
				for i in nail:
					if not remove.has(i):
						remove.append(i)
				plug_out = true
				res["plug"] = true
			else:
				nail = []
		# Where the blade went in, the wound bleeds from then on: a cut artery (the throat, the
		# groin, the armpit) or a torn heart pours, spurting with every beat.
		if type != "blunt" and not detached and not hit.get("necrotic_cut", false):
			# (Teeth tear, they do not open an artery: a bite's bleeding is its own, BITE_BLEED;
			# a bite in the thigh once bled a man white in seconds.)
			var cut_artery := false
			for i in (remove if not hit.get("bite", false) and Anatomy.ARTERY_PARTS.has(String(part.part_name)) else []):
				if Anatomy.artery_at(part.part_name, part.fx[i], part.fy[i], part.fz[i]) and not part.bone[i]:
					cut_artery = true
					break
			if part == torso and not cut_artery:
				var org := part.organ
				for i in remove:
					if org[i] == Anatomy.HEART:
						cut_artery = true
						break
			if cut_artery:
				res.artery = true
			part.open_wound(lp.clamp(-part.half_ext, part.half_ext), -ld, cut_artery, ARTERY_CORE if part == head or part == torso or part.part_name == "neck" else ARTERY_LIMB, maxf(0.0, part.bleed - bleed_before))
		crushing = mangle
		var voxels := part.remove_voxels(remove)
		crushing = false
		if not nail.is_empty():
			# What the nail held pours from the heel: a great vessel's flow, that does not close in the time he has left.
			var hole := Vector3.ZERO
			for i in nail:
				hole += part.local_of(i)
			part.open_wound(hole / float(nail.size()), Vector3(0, -0.3, -1), true, PLUG_ARTERY)
		# Nothing cut away just vanishes: the slice a blade takes, the plug a point punches
		# out, the flesh a blow crushes, all fall to the sand as pieces.
		var piece = Chunk.spawn(part, voxels, hit.dir) if not part.freeze and voxels.size() >= 1 else null
		res.removed.append({"part": part, "indices": remove, "voxels": voxels, "chunk": piece != null})
		# A crushing blow bruises the flesh round the hole it made (only its colour: swollen skin
		# drawn over the hole hid it).
		if type == "blunt" and not detached and J > 6.0:
			part.wound(lp, minf(0.16, 0.06 + J * 0.002) * Sb, "bruise", false)
		# What is gone from the head takes sight with it, and stays gone: the view closes in
		# (players) and the aim wanders (everyone), more the more of the head is lost.
		if part == head and not detached:
			var lost := 1.0 - part.integrity
			eye_floor = maxf(eye_floor, minf(0.85, lost * 1.6))
			eye_hurt = maxf(eye_hurt, eye_floor)
			concussion = minf(1.0, concussion + float(remove.size()) / maxf(1.0, float(part.fx.size())) * 1.5)
			_eye_stab(remove, type, res)   # (before the eye is counted put out: he is not enraged yet)
			_check_eye()
			_pop_eyes(lp, J, res)
		# (What comes away of him after the crater, flaps and the stubs it leaves joined to nothing, is told to the guests as the crush's too: the plates it leaves unsupported fall on their screens as on the host's.)
		crushing = mangle
		# (Ordan: "nosever": the blow may break the bone but takes nothing off. A trap breaks, it never severs; one spell
		# severs at most one arm. What would have come off stays on, broken through: break_loose.)
		_nosever = {"lp": lp, "J": J} if bool(hit.get("nosever", false)) or not stage_ok else {}
		if not stage_ok and not bool(hit.get("nosever", false)):
			_nosever["stage"] = true   # (held on only for want of its first stage, not a trap's: it may hang, _hold_on)
		if not stage_ok:
			res.stage_one = true   # (the first of the two stages: what would come off is held on, broken)
		# (Ordan: what comes off him comes off by this blow, while it is worked out, and by no other time: _sever_ok.)
		_sever_ok = _nosever.is_empty()
		_blow = {"J": float(hit.get("impulse", 0.0)), "type": type, "blast": hit.has("blast")}
		break_loose(part, res, hit.dir, detached)
		_sever_ok = false
		_blow = {}
		_nosever = {}
		_limb_plane = []
		if part != torso and part.integrity < SHED_BELOW:
			shed_armor(part, hit.dir)
		elif mangle and not detached:
			shed_unsupported(part, hit.dir)
		_cut_left = 1.0
		_check_flaps(res)
		crushing = false
		if part == torso and not detached and type != "blunt":
			_check_belly(res)
		# One stab opens one wound inside as well: what it tore pours as much as POINT_ORGAN_BLEED more
		# (a thrust to the belly took 220 coils and bled a man dead in three seconds).
		if type == "point" and not hit.get("bite", false) and not organs_hit.has(Anatomy.HEART) and not res.get("spilled", false):
			torso.bleed = minf(torso.bleed, torso_bleed0 + BLEED_BLOW + POINT_ORGAN_BLEED)
		if not part.severed and part.integrity < (HEAD_DEATH if part == head else 0.4):
			part.hp = 0.0
	# (Ordan) A great cut through the slot lesser ones cut all the way across his trunk finds nothing left to take there, but
	# what they cut loose and left on him comes away now: he is cut in two (DESIGN "גוף נחתך לשניים"; _bisect_ok).
	elif part == torso and not detached and not sever_rules.is_empty() and stage_ok and not bool(hit.get("nosever", false)) and type == "edge":
		_blow = {"J": float(hit.get("impulse", 0.0)), "type": type, "blast": hit.has("blast")}
		if _bisect_ok() and not part.loose_lumps().is_empty():
			_sever_ok = true
			break_loose(part, res, hit.dir, detached)
			_sever_ok = false
		_blow = {}
	# (Ordan) A limb the first stage cut right through, held on him (_hold_on), leaves the next blow in that slot nothing to take
	# either: it comes off by that blow all the same.
	elif part != torso and not detached and not sever_rules.is_empty() and stage_ok and not bool(hit.get("nosever", false)) and type == "edge" and not (part.loose_lumps().is_empty() and _limb_through(part).is_empty()):
		_blow = {"J": float(hit.get("impulse", 0.0)), "type": type, "blast": hit.has("blast")}
		_sever_ok = true
		break_loose(part, res, hit.dir, detached)
		_sever_ok = false
		_blow = {}
	_limb_plane = []
	# One knock rings the head and may floor him, all it does at once (the blow, the crater, the
	# brain shaken) together; it takes another before the first has cleared, or a skull already
	# cracked, to leave him senseless (CONC_PER_BLOW).
	if not detached and not cracked_before:
		concussion = minf(concussion, maxf(keep_conc, keep_conc + CONC_PER_BLOW))
	if part == head and part.hp <= 0.0:
		die("ko")
	if part == torso and part.hp <= 0.0:
		die("wounds")
	if not organs_hit.is_empty():
		res.organs = organs_hit.map(func(o): return Anatomy.organ_name(o))
		if res.get("spilled", false) and not res.organs.has("guts"):
			res.organs.append("guts")
	if not detached and type=="blunt" and part.has_meta(&"ord_sapphire") and not res.get("blocked",false):
		var sapphire: Variant = part.get_meta(&"ord_sapphire")
		if is_instance_valid(sapphire):
			sapphire.struck_gem(part,J,hit.point)
	res.part_name = part.part_name
	if cloth_hook.is_valid() and not _cloth_ctx.is_empty():
		cloth_hook.call(self, part, hit, res, _cloth_ctx)
	if not detached and type in ["edge","point"] and has_meta(&"ord_life_seal") and not hit.get("ord_closed_cut",false) and (part.bleed>bleed_before or part.artery>artery_before_seal):
		var seal_owner: Variant = get_meta(&"ord_life_seal")
		if is_instance_valid(seal_owner):
			var seal_injury := minf(float(res.dmg),maxf(0.0,hp_before_seal-part.hp))
			seal_owner.fresh_cut(self,part,seal_injury,Vector2(bleed_before,artery_before_seal))
	hit_taken.emit(self, res)
	return res

## The living voxels a blade's cut can reach, in index order (apply_hit measures each): those in a ball round the box from `back` to `deep`
## along its way `ld`, `lo` and `hi` along its edge `la` either way, and `width` to each side. All of them where its edge runs nearly
## along its way: that box has no end.
static func _box_cells(part: VoxelPart, lp: Vector3, ld: Vector3, la: Vector3, back: float, deep: float, lo: float, hi: float, width: float) -> PackedInt32Array:
	var c := ld.dot(la)
	var s2 := 1.0 - c * c
	if s2 < 0.05:
		return part.voxels_within(Vector3.ZERO, part.half_ext.length() * 4.0)
	var a := (back + deep) * 0.5
	var b := (hi - lo) * 0.5
	var ha := absf(deep - back) * 0.5
	var hb := (lo + hi) * 0.5
	var mid := lp + ld * ((a - b * c) / s2) + la * ((b - a * c) / s2)
	var r2 := (ha * ha + hb * hb + 2.0 * ha * hb * absf(c)) / s2 + width * width
	return part.voxels_within(mid, sqrt(r2) * 1.001 + part.vf * part.part_scale * 0.1)

## Which way of a cut's plane counts as near, for a voxel exactly on its edge: down the part, for the artery of an arm, a thigh and a
## trunk is at their top (Anatomy.artery_at); up a head, whose throat is at its foot. +1 or -1 on `n`.
static func _tie_side(part: VoxelPart, n: Vector3) -> float:
	if absf(n.y) < 0.02:
		return 1.0 if (n.x if absf(n.x) > absf(n.z) else n.z) > 0.0 else -1.0
	return signf(n.y) * (-1.0 if part.part_name == "head" else 1.0)

## Where a blow that met a part's box at `lp`, heading `ld`, meets its flesh: where the flesh
## begins along its way across a bore `r` wide (or, a blow that skimmed the box, straight in
## through the face it touched), no further in than `reach`; `lp` itself when it is there already.
## Where most of it begins, not the one voxel standing highest: a ridge of bristle a voxel wide
## along a boar's spine took the whole of an axe's cut and left two voxels gone.
static func _to_flesh(part: VoxelPart, lp: Vector3, ld: Vector3, r: float, reach: float) -> Vector3:
	var vfs := part.vf * part.part_scale
	for way in [ld, -_surface_normal(part, lp)]:
		var w: Vector3 = way
		var u := w.cross(Vector3.UP if absf(w.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := w.cross(u)
		var first := {}   # each line through the bore -> how far along it the flesh begins
		# (Only the live voxels round the bore: the whole part voxel by voxel, for each nail of a
		# pot's hail, would be a hitch.)
		for i in part.voxels_within(lp + w * (reach - vfs) * 0.5, (reach + vfs) * 0.5 + r):
			var d := part.local_of(i) - lp
			var along := d.dot(w)
			var a := d.dot(u)
			var b := d.dot(v)
			if along <= -vfs or along > reach or a * a + b * b >= r * r:
				continue
			# (A square blow has its lines exactly half a voxel off: rounding joined two of them or not, and the same cut went in one layer or two.)
			var key := Vector2i(roundi((a + ROW_TIE) / vfs), roundi((b + ROW_TIE) / vfs))
			if along < float(first.get(key, INF)):
				first[key] = along
		if first.is_empty():
			continue
		var starts: Array = first.values()
		starts.sort()
		var best: float = starts[starts.size() / 2]
		# A face exactly one voxel in can round just past it on the trip through world space.
		# Keep the same contact there instead of advancing the blow by half a voxel (and a whole layer of flesh: ROW_TIE).
		return lp + w * (best - vfs * 0.5) if best > vfs + ROW_TIE else lp
	return lp

## The armour plates within `r` of a part-local point, nearest first: [[piece, cell index]].
## Outward from a part's surface at `lp` (its local frame): the body is rounded, so the normal
## of the ellipsoid that fills the part's box, not of the box's flat faces.
static func _surface_normal(part: VoxelPart, lp: Vector3) -> Vector3:
	var he := part.half_ext.max(Vector3.ONE * 0.005)
	var n := lp / (he * he)
	return n.normalized() if n.length_squared() > 1e-8 else Vector3.UP

## How much of a weapon's blow at the plate point `lp` skids off (0 square, 1 all of it): it
## comes in along the surface rather than into it, or (an edge) with the flat of the blade.
func _glance(part: VoxelPart, lp: Vector3, ld: Vector3, type: String, basis_inv: Basis, hit: Dictionary) -> float:
	var into := absf(ld.dot(_surface_normal(part, lp)))
	var g := clampf((GLANCE_INTO - into) / 0.25, 0.0, 1.0)
	if type == "edge":
		var ev: Vector3 = hit.get("edge", Vector3.ZERO)
		if ev != Vector3.ZERO and absf(ld.dot((basis_inv * ev).normalized())) < 0.35:
			g = maxf(g, 0.6)
	elif type == "point":
		# A point turns off a plate unless it comes in nearly square (a thrust at a breastplate
		# from the side slides round it).
		g = clampf((GLANCE_INTO + 0.15 - into) / 0.25, 0.0, 1.0)
	return g

func _armor_near(part: VoxelPart, lp: Vector3, r: float) -> Array:
	var out := []
	for ad in part.get_meta("armor", []):
		for i in ad.pts.size():
			if ad.on[i]:
				var d: float = (ad.pts[i] as Vector3).distance_to(lp)
				if d < r:
					out.append([ad, i, d])
	out.sort_custom(func(x, y): return x[2] < y[2])
	return out

## A shield in the way takes the blow: a bite, a claw, a ram, a stamp or a blade that comes at
## him through the shield he holds (on its way in, the last stretch before the spot it struck)
## lands on the shield, not on the arm behind it or the body: a knock on the shield, a jolt to
## the man, no wound.
func _shield_takes(hit: Dictionary) -> bool:
	var d: Vector3 = hit.get("dir", Vector3.ZERO)
	if d.length_squared() < 1e-6 or not (hit.get("point") is Vector3) or not alive:
		return false
	d = d.normalized()
	var p: Vector3 = hit.point
	for side in ["L", "R"]:
		var sh = weapons[side]
		if sh == null or not is_instance_valid(sh) or not sh.is_shield or sh.holder != self:
			continue
		var box: AABB = sh.local_box()
		if box.size == Vector3.ZERO:
			continue
		var inv: Transform3D = sh.global_transform.affine_inverse()
		var at = box.grow(sh.vs).intersects_segment(inv * (p - d * 0.7 * S), inv * p)
		if at == null:
			continue
		var J := float(hit.get("impulse", 0.0))
		sh.apply_impulse(d * J * 0.4, p - sh.global_position)
		# The shield pays for it as any weapon does: chipped where it was struck, split and
		# broken in the end by blows enough (Weapon.knock).
		var best := -1
		var bd := INF
		for i in sh.vox.size():
			if sh.alive[i]:
				var dd: float = (Vector3(sh.vox[i][0], sh.vox[i][1], sh.vox[i][2]) * sh.vs).distance_squared_to(at)
				if dd < bd:
					bd = dd
					best = i
		if best >= 0:
			var own_h: float = Data.material(sh.vox[best][3]).get("hardness", 0.5)
			var mult: float = Combat.current.chip_mult if Combat.current else 1.0
			var k: Dictionary = sh.knock(best, Weapon.chip_score(J * mult, own_h, float(hit.get("hardness", 0.5))))
			if not k.is_empty() and Combat.current:
				Combat.current.chip.emit({"kind": "chip", "weapon": sh, "indices": k.indices, "voxels": k.voxels, "p": p, "broke": k.broke})
		stagger = minf(1.0, stagger + J / float(mods.get("footing", 1.0)) * 0.004)
		if Combat.current:
			Combat.current.clang.emit({"p": p, "J": J, "metal": 1.0, "v": float(hit.get("speed", INF)), "key": ClashSound.for_block(String(sh.vox[best][3]) if best >= 0 else "", String(hit.get("type", "blunt")), float(hit.get("mass", 0.0)), float(hit.get("hardness", 0.5)))})
		return true
	return false

## How deep a wound already goes in from `lp` along `ld` (character.js wound): the farthest dead
## voxel inside the blade's slab (or the point's bore, when `n` is zero), counted only while the
## hole is open all the way from the surface (a cavity deeper in, from another cut, is not reached).
## (The slab: `width` to either side of the blade, and `span` along it to either side of `mid`.)
## A wound is carried deeper only by a blow the depth asks for (the owner's video: "with such weak blows he cut the enemy's arm off"): a touch that only just cuts (a blade held against an arm, a man walking
## onto it) took a layer of voxels a touch out of the wound it was in, and a forearm is three or four layers thick: it went in as many touches. A blow of 3 * SAW_FULL * big_c (9) and over carries on as it
## always did; a weaker one (J * eff) leaves a slot (the mouth of the wound, or what the cut has gone on into) of at most SAW_THICK of the limb's thickness along the blow, SAW_THICK_TO more as it nears
## that, however often it is made: down to the bone of a forearm and a notch in it, as a light cut always did (test_organs), and not so deep that the limb hangs by what is left.
static var saw_limit_on := true
const SAW_HAND := 4.5        # a held edge drawn by a hand slower than this, m/s (the weapon's own weight against the man, Combat's `hand`), is a touch whatever the weapon weighs: the greatsword's tap (the owner: "I knock gently and his hand is cut off in three") is held to a slot as a gladius' is
const SAW_FULL := 3.0        # the strength of a blow, as a multiple of the least that cuts (J * eff over 3 * big_c), at which its slot is no longer held short of the far side (and the strength under which a blow only notches a bone: SAW_NOTCH)
const CUT_ACROSS := 0.6      # of a limb's cross-section: a slanted cut has to have taken this much of one before what is beyond it comes off though it touches the joint's end (_limb_through)
const END_SPARE := 0.5      # of a hand's or a foot's voxels (_end_layers): a lump that leaves him less than this of it was the hand or the foot, however small the lump (_limb_end)
const ROW_TIE := 0.0002     # m: a voxel whose middle lies on the very edge of a cut counts by which edge it is, never by rounding (a pose drifts by less)
const SAW_THICK := 0.40     # of the limb's thickness along the blow a slot of a blow that only just cuts may reach: down to a forearm's bone (a light cut reaches it and notches it: test_organs); and
const SAW_THICK_TO := 0.08  # this much more as its strength nears SAW_FULL times that: what is left across is over a third, and the limb does not hang by it
const SAW_TOUCH := 0.36     # and of a touch by a hand slower than SAW_HAND: two layers of a forearm's five with a margin (a slot's depth is a count of whole layers: a share at the edge of a layer is a flap of the limb on one touch and not on the next)
const SAW_NOTCH := 6   # of a bone's voxels a weak touch (J * eff under 3 * SAW_BONE * big_c) takes, in all: a section of a forearm's bone is 12

## How deep the wound already is above where a blade lands in it: the dead voxels of its slab behind the place it touched (towards where it came from), from the touch back to the wound's mouth. (A blade
## that meets the floor of a wound it has cut has no depth ahead of it to carry on from: _wound is 0 there; this is how deep the floor is.)
func _mouth(part: VoxelPart, lp: Vector3, ld: Vector3, n: Vector3, width: float, la: Vector3, span: float, step: float, mid := 0.0) -> float:
	var seen := []
	var lps := part.local_positions()
	for i in part.dead_voxels():
		var d := lps[i] - lp
		var behind := -d.dot(ld)
		if behind <= 0.0:
			continue
		if absf(d.dot(n)) >= width or absf(d.dot(la) - mid) >= span:
			continue
		seen.append(behind)
	seen.sort()
	var deepest := 0.0
	var gap := maxf(step, part.vf * part.part_scale * 2.0)
	for a in seen:
		if a > deepest + gap:
			break
		deepest = a
	return deepest

func _wound(part: VoxelPart, lp: Vector3, ld: Vector3, n: Vector3, width: float, la: Vector3, span: float, step: float, mid := 0.0) -> float:
	var seen := []
	var slab := n != Vector3.ZERO
	var lps := part.local_positions()
	for i in part.dead_voxels():
		var d := lps[i] - lp
		var along := d.dot(ld)
		if along <= 0.0:
			continue
		if slab:
			if absf(d.dot(n)) >= width or absf(d.dot(la) - mid) >= span:
				continue
		elif (d - ld * along).length() >= width:
			continue
		seen.append(along)
	seen.sort()
	var deepest := 0.0
	var gap := maxf(step, part.vf * part.part_scale * 2.0)
	for a in seen:
		if a > deepest + gap:
			break
		deepest = a
	return deepest

## How far along `n` (across the blade) a blow at `lp` has to shift to land in an open slot
## beside it: the nearest dead voxel's row within a voxel of the blow's own band, when the
## band itself has no slot (0 otherwise).
func _slot_beside(part: VoxelPart, lp: Vector3, ld: Vector3, n: Vector3, width: float, la: Vector3, span: float, vfs: float) -> float:
	var best := 0.0
	var best_d := INF
	var lps := part.local_positions()
	var al := part.alive
	for i in lps.size():
		if al[i]:
			continue
		var d := lps[i] - lp
		var along := d.dot(ld)
		if along <= 0.0 or along > vfs * 2.5 or absf(d.dot(la)) >= span:
			continue
		var side := d.dot(n)
		var off := absf(side)
		if off < width:
			return 0.0   # in a slot already
		if off < width + vfs * 1.1 and off < best_d:
			best_d = off
			best = side
	return best

## A blade's cut is as thin as its blade (apply_hit "blade"), and an open slot within `pull` of where
## it lands draws it in, down the slot's own middle: how far along `n` (across the blade) the blow at
## `lp` shifts for that (0: no slot that near). The slot: the dead voxels at the mouth of the wound
## nearest the blow and those within a blade's thickness of them. (On the slot's nearest row alone,
## blows from either side of a slot two rows wide deepened a row each, and none of them the slot.)
func _slot_draws(part: VoxelPart, lp: Vector3, ld: Vector3, n: Vector3, width: float, la: Vector3, span: float, vfs: float, mid: float, pull: float) -> float:
	var sides := PackedFloat32Array()
	var near := INF
	var at := 0.0
	var lps := part.local_positions()
	for i in part.dead_voxels():
		var d := lps[i] - lp
		var along := d.dot(ld)
		if along <= 0.0 or along > vfs * 2.5 or absf(d.dot(la) - mid) >= span:
			continue
		var side := d.dot(n)
		if absf(side) >= pull + 2.0 * width:
			continue
		sides.append(side)
		if absf(side) < near:
			near = absf(side)
			at = side
	if near >= pull:
		return 0.0
	var lo := at
	var hi := at
	for s in sides:
		if absf(s - at) < 2.0 * width:
			lo = minf(lo, s)
			hi = maxf(hi, s)
	return (lo + hi) * 0.5

## The slot a blow at `lp` heading `ld` lands in: x, how far along the blade (`la`) its dead
## voxels already reach, so a blow into it can widen it from there; y, how much flesh is left
## alive on the blow's own line (0: the slot is through, whatever shape the part is there).
func _slot(part: VoxelPart, lp: Vector3, ld: Vector3, n: Vector3, width: float, la: Vector3, vfs: float) -> Vector2:
	var far := 0.0
	var left := 0.0
	var lps := part.local_positions()
	var al := part.alive
	# (Flesh on its line at once, as at nearly every blow: not through, and how far it reaches along the blade is asked only where it is.)
	for k in 4:
		for i in part.voxels_within(lp + ld * vfs * (1.0 + 2.0 * k), vfs * 1.6):
			var d := lps[i] - lp
			if d.dot(ld) > 0.0 and absf(d.dot(n)) < width - ROW_TIE and absf(d.dot(la)) < vfs * 1.1:
				return Vector2(0.0, 1.0)
	for i in lps.size():
		var d := lps[i] - lp
		if d.dot(ld) <= 0.0 or absf(d.dot(n)) >= width - ROW_TIE:   # (a row on the very edge is not in the slot: the cut leaves one of the two, ROW_TIE)
			continue
		var side := absf(d.dot(la))
		if al[i]:
			if side < vfs * 1.1:
				left += 1.0
		else:
			far = maxf(far, side)
	return Vector2(far, left)

## How deep an open hole goes under a blow at `lp` heading `ld` (0 on whole skin).
func _hollow(part: VoxelPart, lp: Vector3, ld: Vector3, width: float) -> float:
	var seen := []
	var lps := part.local_positions()
	for i in part.dead_voxels():
		var d := lps[i] - lp
		var along := d.dot(ld)
		if along <= 0.0 or (d - ld * along).length() >= width:
			continue
		seen.append(along)
	seen.sort()
	var deepest := 0.0
	var step: float = maxf(V * Sb * 2.0, part.vf * part.part_scale * 2.0)
	for a in seen:
		if a > deepest + step:
			break
		deepest = a
	return deepest

## Flaps: a lump of a part cut almost free (a piece of the scalp, a slice of a thigh, a beast's
## jowl) hangs on by the few voxels left at the cut, its own little body on a loose joint,
## swinging and flapping with every move, until a blow cuts the strip it hangs by.
var flaps: Array = []
const MAX_FLAPS := 8
const FLAP_MIN := 8

## The steps from a cell to those within two of it (all three axes told together), x then y then z.
static var _lip_near: Array[Vector3i] = []
static func _lip_offsets() -> Array[Vector3i]:
	if _lip_near.is_empty():
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				for dz in range(-2, 3):
					if absi(dx) + absi(dy) + absi(dz) <= 2:
						_lip_near.append(Vector3i(dx, dy, dz))
	return _lip_near

func _make_flaps(part: VoxelPart, res: Dictionary) -> bool:
	var cut := []
	for r in res.removed:
		if r.part == part:
			cut.append_array(r.indices)
	var made := false
	# (Nor of what is hard through and through, a horn or a tusk: no piece of it hangs and swings.)
	if part.freeze or part.severed or part.hanging or cut.is_empty() or flaps.size() >= MAX_FLAPS or not part.is_inside_tree() or is_hard(part):
		return false
	var wf: int = part.grid.x
	var hf: int = part.grid.y
	var df: int = part.grid.z
	# (Dead or alive is looked up where it counts: a map of the living built anew every blow was
	# a hitch under a nail pot's hail.)
	var cellmap := part.cell_map()
	# The lips of the cut: the flesh left within two voxels of what was just taken.
	var lip_list := _lips(part, cut)
	if lip_list.is_empty():
		return false
	var told := false   # (in the order the cut has them: wanted only for a flap's strip, _lips_in_order)
	# What would come away if the lips were gone hangs by them alone.
	for lump in part.loose_lumps(lip_list):
		# (Not the end of a limb: a lump that big is an amputation once the blade is through
		# (break_loose), not a flap; as a flap, a giant's half forearm fell off a stump that
		# never counted as cut.)
		if lump.size() < FLAP_MIN or lump.size() >= (0.6 if part == torso or part == head else 0.4) * part.alive_count or part.near_child_anchor(lump):
			continue
		# (Ordan: nor a hand or a foot, a limb's end: it hangs and comes off as the limb does, _limb_end.)
		if _limb_end(part, lump):
			continue
		# (Nor the most of a head that comes off whole once cut through (break_loose): hung on as
		# a flap, a lion's face all but cut off fell away as a piece and the head stayed on.)
		if comes_off_whole(part) and (lump.size() >= WHOLE_OFF * part.alive_count or _holds_organ(part, lump, Anatomy.BRAIN)):
			continue
		if not told:
			told = true
			lip_list = _lips_in_order(part, cut)
		var inside := {}
		for i in lump:
			inside[i] = true
		var link := PackedInt32Array()
		for i in lip_list:
			var x: int = part.fx[i]
			var y: int = part.fy[i]
			var z: int = part.fz[i]
			for nb in [[x - 1, y, z], [x + 1, y, z], [x, y - 1, z], [x, y + 1, z], [x, y, z - 1], [x, y, z + 1]]:
				if nb[0] < 0 or nb[1] < 0 or nb[2] < 0 or nb[0] >= wf or nb[1] >= hf or nb[2] >= df:
					continue
				var k := cellmap[(nb[0] * hf + nb[1]) * df + nb[2]]
				if k > 0 and inside.has(k - 1):
					link.append(i)
					break
		# Only a real strip: a few voxels, not a broad bridge of flesh.
		if link.is_empty() or link.size() > maxi(6, int(lump.size() * 0.2)):
			continue
		var idx := Array(lump)
		# Not told to the guests yet: for them it stays on the part until it drops.
		var vox := part.remove_voxels(idx, false, false)
		var ch := Chunk.spawn(part, vox, Vector3.ZERO)
		if ch == null:
			on_part_voxels_lost(part, idx, vox)
			continue
		ch.linear_velocity = part.velocity_at(ch.global_position)
		ch.angular_velocity = part.angular_velocity
		var at := Vector3.ZERO
		for i in link:
			at += part.world_of(i)
		at /= float(link.size())
		var out := ch.global_position - at
		var xa := out.normalized() if out.length() > 1e-4 else Vector3.DOWN
		var ya := xa.cross(Vector3.FORWARD if absf(xa.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var j := ConeTwistJoint3D.new()
		ch.get_parent().add_child(j)
		j.global_transform = Transform3D(Basis(xa, ya, xa.cross(ya)), at)
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(75.0))
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(35.0))
		j.node_a = part.get_path()
		j.node_b = ch.get_path()
		ch.flap_of = part
		ch.flap_joint = j
		# It swings against the flesh it hangs from rather than through it.
		ch.stop_passing(part)
		ch.collision_mask |= VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
		flaps.append({"chunk": ch, "part": part, "link": link, "idx": idx})
		res.flapped = true
		made = true
		if flaps.size() >= MAX_FLAPS:
			break
	return made

## The living voxels within two of any of `cut`, all three axes told together.
static func _lips(part: VoxelPart, cut: Array) -> PackedInt32Array:
	# (A row along z at a time, its bits: a voxel's own row two either way, the four rows beside it one, the four next but one themselves.)
	var hf: int = part.grid.y
	var df: int = part.grid.z
	if df > 58:
		return _lips_in_order(part, cut)
	var wf: int = part.grid.x
	var rows := {}
	for i in cut:
		var r: int = part.fx[i] * hf + part.fy[i]
		rows[r] = int(rows.get(r, 0)) | (1 << (part.fz[i] + 2))
	var out := {}
	for r: int in rows:
		var b: int = rows[r]
		var x := r / hf
		var y := r % hf
		var one := b | (b << 1) | (b >> 1)
		out[r] = int(out.get(r, 0)) | one | (b << 2) | (b >> 2)
		for s: Vector3i in _LIP_ROWS:
			var xx := x + s.x
			var yy := y + s.y
			if xx < 0 or yy < 0 or xx >= wf or yy >= hf:
				continue
			var rr := xx * hf + yy
			out[rr] = int(out.get(rr, 0)) | (one if s.z == 1 else b)
	var lips := PackedInt32Array()
	var cells := part.cell_map()
	var al := part.alive
	for r: int in out:
		var b: int = out[r]
		var at := r * df
		for z in df:
			if (b >> (z + 2)) & 1:
				var k := cells[at + z] - 1
				if k >= 0 and al[k]:
					lips.append(k)
	return lips
const _LIP_ROWS := [Vector3i(1, 0, 1), Vector3i(-1, 0, 1), Vector3i(0, 1, 1), Vector3i(0, -1, 1), Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 2, 0), Vector3i(0, -2, 0),
	Vector3i(1, 1, 0), Vector3i(1, -1, 0), Vector3i(-1, 1, 0), Vector3i(-1, -1, 0)]

## The same, in the order the cut's voxels have them.
static func _lips_in_order(part: VoxelPart, cut: Array) -> PackedInt32Array:
	var wf: int = part.grid.x
	var hf: int = part.grid.y
	var df: int = part.grid.z
	var cellmap := part.cell_map()
	var lips := {}
	var al := part.alive
	var near := _lip_offsets()
	var flat := PackedInt32Array()
	for st in near:
		flat.append((st.x * hf + st.y) * df + st.z)
	for i in cut:
		var x: int = part.fx[i]
		var y: int = part.fy[i]
		var z: int = part.fz[i]
		if x >= 2 and y >= 2 and z >= 2 and x < wf - 2 and y < hf - 2 and z < df - 2:
			var base := (x * hf + y) * df + z
			for o in flat:
				var k := cellmap[base + o]
				if k > 0 and al[k - 1]:
					lips[k - 1] = true
			continue
		for st in near:
			var xx: int = x + st.x
			var yy: int = y + st.y
			var zz: int = z + st.z
			if xx < 0 or yy < 0 or zz < 0 or xx >= wf or yy >= hf or zz >= df:
				continue
			var k := cellmap[(xx * hf + yy) * df + zz]
			if k > 0 and al[k - 1]:
				lips[k - 1] = true
	return PackedInt32Array(lips.keys())

## A flap whose strip has been cut through (most of the voxels it hung by gone) drops off.
func _check_flaps(res: Dictionary) -> void:
	for fl in flaps.duplicate():
		var ch = fl.chunk
		if not is_instance_valid(ch) or ch.flap_of == null:
			flaps.erase(fl)
			continue
		var p: VoxelPart = fl.part
		var left := 0
		for i in fl.link:
			if p.alive[i]:
				left += 1
		if left * 3 < (fl.link as PackedInt32Array).size():
			ch.let_go()
			ch.linear_velocity += Vector3(0, -0.5, 0)
			flaps.erase(fl)
			# The guests drop it now (it stayed on the part for them while it hung).
			on_part_voxels_lost(p, fl.idx, [])
			res.flap_off = true

## After voxels are gone: a lump cut off falls away; a limb cut clean through comes off; a limb
## left on a thin strip hangs; a head that comes off whole (comes_off_whole) cut through across
## it falls as it was, the cut in it.
var _nosever := {}   # (Ordan) set while a "nosever" blow is worked out: {lp, J} of the blow (apply_hit)
## (Ordan) True only while a blow that may sever is worked out (apply_hit: a player's blow past the first stage, not a trap's,
## not a spell's that has taken a part off already). The second stage is a blow, not a licence a part keeps: nothing comes
## off a wizard between blows - not by the joint check (_check_joints: a joint blown or burnt away), not by fire eating a
## limb to shreds (_torn_off), not by a strip tearing as it swings (_tear_off). What would come off so hangs on him until
## the next such blow takes it (DESIGN "כריתה דורשת שני שלבים"; one spell severs at most one part; traps never sever).
var _sever_ok := false
func break_loose(part: VoxelPart, res: Dictionary, dir: Vector3, detached := false) -> void:
	if not _nosever.is_empty():
		_hold_on(part, res, dir, detached)
		return
	var before := part.alive_count
	var cut_off = null
	var lumps := part.loose_lumps()
	# Cut through anywhere across it, such a head comes off at its joint, all of it: cut through
	# the face, the face fell as a piece and the back of the head stayed on (a lion's, a bear's,
	# the beast dead under half a head; user: heads come off whole). A piece of it is still a
	# piece: the end of a snout (less than WHOLE_OFF of it, no brain in it), or what a cut along
	# it took (an ear, the side of the skull: the head not cut through across, WHOLE_THIN). Nor is
	# a piece with a horn or a tusk rooted in it the head: the piece falls and the horn with it
	# (_drop_unheld), the head stays (cut off with the end of a boar's snout, all the rest of the
	# head was lost with it).
	# (Ordan) His neck cut through, at any slant: the head comes off (_neck_through), what is above the cut with it.
	if part == head and not detached and not sever_rules.is_empty():
		var nk := _neck_through(before)
		if not nk.is_empty():
			cut_off = nk
			lumps = []
			# (The ring round his neck's core on his side of the cut is no neck of his: not left on him as a slab as wide as
			# the head. His stump is the neck's core, flesh round the spine.)
			if not _neck_drop.is_empty():
				var dropped := Array(_neck_drop)
				res.removed.append({"part": part, "indices": dropped, "voxels": part.remove_voxels(dropped, false), "chunk": false})
	var whole := not detached and part != torso and not lumps.is_empty() and comes_off_whole(part)
	if whole:
		var thin := part.thin_ratio()
		for lump in lumps:
			if lump.size() >= 0.4 * before or lump.size() == before or (thin < WHOLE_THIN and (lump.size() >= WHOLE_OFF * before or _holds_organ(part, lump, Anatomy.BRAIN))):
				var all := PackedInt32Array()
				var al := part.alive
				for i in al.size():
					if al[i]:
						all.append(i)
				cut_off = all
				lumps = []
				break
	for lump in lumps:
		# The torso: a lump with limbs rooted in it (the pelvis with the legs, a shoulder with
		# its arm) comes away as a half, limbs and all; so does any big piece.
		# Only a real chop halves a man: a big lump, or one carrying a limb's root that a strong
		# blow cut free (a light nick by the shoulder once took the arm and half the chest).
		var big_lump: bool = lump.size() > 0.25 * before
		var root_cut: bool = part.near_child_anchor(lump) and lump.size() > 0.08 * before and cut_force > 14.0
		if part == torso and not detached and (big_lump or root_cut):
			# (Ordan: his trunk comes in two only under a great cut or blast: _bisect_ok. A lesser blow that cut it loose leaves
			# it on him, cut most of the way through, for such a blow to finish.)
			if not sever_rules.is_empty() and not _bisect_ok():
				continue
			_drop_half(part, lump, res, dir)
			continue
		var amputation: bool = not detached and part != torso and not whole and (part.near_child_anchor(lump) or lump.size() >= 0.4 * before or lump.size() == before or _limb_end(part, lump))
		if amputation and (cut_off == null or lump.size() > cut_off.size()):
			cut_off = lump
		elif not amputation:
			# A lump cut loose falls as a real piece (a guest's puppet only loses the voxels).
			var idx := Array(lump)
			var vox := part.remove_voxels(idx, false)
			var piece = Chunk.spawn(part, vox, dir) if not part.freeze and idx.size() > 2 else null
			res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": piece != null})
	# Cut clean through at a slant that leaves by the joint's own end: what is beyond the cut still had a few voxels of that end,
	# and hung on by them under any number of blows. The blade went on into the flesh the limb is joined to: they hold nothing.
	if cut_off == null and not detached:
		var beyond := _limb_through(part)
		if beyond.size() >= 0.4 * before or (not beyond.is_empty() and part.near_child_anchor(beyond)):
			cut_off = _alive_of(part) if comes_off_whole(part) else beyond
	if cut_off == null and not detached and part != torso and part.alive_count == 0:
		cut_off = PackedInt32Array()
	if cut_off == null and not detached and _torn_off(part):
		cut_off = _alive_of(part)
	_drop_unheld(part, res)
	if cut_off != null:
		sever(part, res, cut_off)
	elif not detached and _make_flaps(part, res):
		pass   # what was nearly off hangs on as a flap; the rest of the part is whole enough
	# (Thin by the layers of its voxels, or across the cut of a blade: a cut as thin as its blade
	# thins no whole layer of them unless it runs square across the limb, and a limb cut most of
	# the way through at a slant never hung.)
	elif not detached and part != torso and not part.hanging and minf(part.thin_ratio(), _cut_left) < float(mods.get("sever", 0.3)) and may_hang(part):
		hang(part, res)
	# A head's lower jaw cut from it falls (and it bites no more): VoxelPart.drop_jaw.
	if not detached and not part.severed and part.jaw_pivot != null:
		var jr := part.drop_jaw(dir)
		if not jr.is_empty():
			res.removed.append(jr)
			res.jaw_off = part

## What of limb or head `part` lies beyond the last blade's cut (_limb_plane), once nothing alive is left in the cut from side to
## side of it: all that the joint's end on HIS side of the cut does not reach. Empty: not through, or a cut more along the limb than
## across it, or one that only took a corner of the joint's end. (A man's neck has its own: _neck_through.)
var _limb_plane := []   # [lp, n, half width], part-local: set by apply_hit's edge while the blow is worked out
func _limb_through(part: VoxelPart) -> PackedInt32Array:
	var out := PackedInt32Array()
	if _limb_plane.size() != 3 or part == torso or part.severed or part.def.get("ca") == null or (part == head and not sever_rules.is_empty()):
		return out
	var p0: Vector3 = _limb_plane[0]
	var n: Vector3 = _limb_plane[1]
	var w: float = float(_limb_plane[2]) - ROW_TIE
	var ra: Array = part._root_axis()
	var ax: int = ra[0]
	if absf(n[ax]) < 0.5:
		return out
	var his := signf(n[ax]) * (1.0 if ra[1] else -1.0)
	var lps := part.local_positions()
	var al := part.alive
	var gone := 0
	for i in part.dead_voxels():
		if absf((lps[i] - p0).dot(n)) < w:
			gone += 1
	var dim: int = [part.grid.x, part.grid.y, part.grid.z][ax]
	if float(gone) < CUT_ACROSS * float(lps.size()) / maxf(1.0, float(dim)):
		return out
	for i in lps.size():
		if al[i] and absf((lps[i] - p0).dot(n)) < w:
			return out
	var edge: int = dim - 1 if ra[1] else 0
	var gy := part.grid.y
	var gz := part.grid.z
	var cells := part.cell_map()
	var seen := PackedByteArray()
	seen.resize(lps.size())
	var todo := PackedInt32Array()
	for i in lps.size():
		var k: int = part.fx[i] if ax == 0 else (part.fy[i] if ax == 1 else part.fz[i])
		if al[i] and absi(k - edge) <= 1 and signf((lps[i] - p0).dot(n)) == his:
			seen[i] = 1
			todo.append(i)
	var at := 0
	while at < todo.size():
		var i := todo[at]
		at += 1
		for d: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var x: int = part.fx[i] + d.x
			var y: int = part.fy[i] + d.y
			var z: int = part.fz[i] + d.z
			if x < 0 or y < 0 or z < 0 or x >= part.grid.x or y >= gy or z >= gz:
				continue
			var j := cells[(x * gy + y) * gz + z] - 1
			if j >= 0 and al[j] and seen[j] == 0:
				seen[j] = 1
				todo.append(j)
	for i in lps.size():
		if al[i] and seen[i] == 0:
			out.append(i)
	return out

## (Ordan) break_loose for a blow that must not sever: lumps that are not a limb's end still fall as pieces (a chip is not
## an arm), but what would have come off (a limb cut or beaten through, a half of the trunk, a part left joined to nothing)
## stays on, its bone broken through instead (Fighter._fracture, level 2). Res gets "sever_held" = the part.
func _hold_on(part: VoxelPart, res: Dictionary, dir: Vector3, detached: bool) -> void:
	var before := part.alive_count
	var held := false
	for lump in part.loose_lumps():
		var limb_end: bool = not detached and part != torso and (part.near_child_anchor(lump) or lump.size() >= 0.4 * before or lump.size() == before or _limb_end(part, lump))
		var half: bool = part == torso and not detached and (lump.size() > 0.25 * before or part.near_child_anchor(lump))
		if limb_end or half or (part == head and lump.size() >= WHOLE_OFF * before):
			held = true
			continue
		var idx := Array(lump)
		var vox := part.remove_voxels(idx, false)
		var piece = Chunk.spawn(part, vox, dir) if not part.freeze and idx.size() > 2 else null
		res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": piece != null})
	if not held and not detached and part != torso and part != head and (_torn_off(part) or part.alive_count == 0):
		held = true
	if not held and not detached and part == head and not sever_rules.is_empty() and not _neck_through(before).is_empty():
		held = true
	for ch in part.child_parts:
		if is_instance_valid(ch) and not ch.severed and not ch.missing and not part.holds_child(ch):
			held = true
	if held:
		res.sever_held = part
		if part != torso and part != head and not detached:
			_fracture(part, _nosever.lp, float(_nosever.J), res, 2)
	# (Ordan, the two stages with the wand a broken arm keeps: a first-stage blow - not a trap's - that leaves the limb thin
	# enough to hang hangs it, as break_loose does for a blow that takes nothing off. Hanging is a first stage (_stage_one)
	# and nothing comes off by it; an arm hanging by a strip lets its wand fall (hang), where a broken arm keeps it
	# (grip_when_broken). As integration/2026-12-19-a.)
	elif bool(_nosever.get("stage", false)) and not detached and part != torso and not part.hanging and minf(part.thin_ratio(), _cut_left) < float(mods.get("sever", 0.3)) and may_hang(part):
		hang(part, res)

## (Ordan) The rules that let every part of a wizard come off (CLAUDE.md, Guy's order: every body part, the head included,
## from any angle), set by Wizard.spawn from data/tuning.json; empty for anyone else (Wrecksmith's rules as they were):
##   stage_lost_share  deep-cut: the part has lost this share of one cross-section of its voxels before the blow (_stage_one)
##   neck_band_m       the head's rows within this of its joint are his neck (_in_neck_band): cut as a limb, not a skull
##   neck_trunk_m      a cut on the trunk this far below the head's joint, within neck_r_m of its line, is at his neck
##   neck_r_m          (_at_neck)
##   neck_hp_share     the share of a neck cut's hurt the head's hp takes (the rest is the bleeding)
##   end_min_share     a lump cut loose with a limb's far end in it, this share of the limb or more, is its end: a hand, a
##                     foot (_limb_end): it comes off as the limb does (the stump stays on him), never as a loose chip
##   legs_drop         a leg off (thigh or shin, the foot with it) and he cannot stand (can_stand)
var sever_rules := {}

## Whether `part` is past the first stage where a blow at part-local `lp` lands: broken (a crack and up), hanging, or
## deep-cut there: the part's cross-section round `lp` (stage_window layers either side of it, along the limb) has lost
## stage_lost_share of one layer's voxels. (A chip off the far end of a limb does not make a cut at its middle the second.)
func _stage_one(part: VoxelPart, lp: Vector3) -> bool:
	if part.fracture >= 1 or part.hanging:
		return true
	var ax: int = part._root_axis()[0] if part.def.get("ca") != null else 1
	var layers := maxf(1.0, float([part.grid.x, part.grid.y, part.grid.z][ax]))
	var win := (float(sever_rules.get("stage_window", 2.0)) + 0.5) * part.vf * part.part_scale
	var lps := part.local_positions()
	var at := lp[ax]
	var lost := 0
	for i in part.dead_voxels():
		if absf(lps[i][ax] - at) < win:
			lost += 1
	return float(lost) >= float(sever_rules.get("stage_lost_share", 0.0)) * float(part.fx.size()) / layers

## (Ordan) `lp` moved along the blade's way `ld` to just before the first live voxel within half a voxel of that line (a
## gash's floor), if that is more than a voxel in: else as it was.
func _blade_to_flesh(part: VoxelPart, lp: Vector3, ld: Vector3) -> Vector3:
	var vfs := part.vf * part.part_scale
	var lps := part.local_positions()
	var best := INF
	# (Step by step along the line, a voxel a step: every voxel within its bore lies within 0.8 of one from a step's point, and what a
	# later step finds lies further on than half a voxel short of it.)
	var t := 0.0
	var far := lp.length() + part.half_ext.length() * 1.1 + vfs * 2.0
	while t <= far and t - 0.5 * vfs <= best:
		for i in part.voxels_within(lp + ld * t, vfs * 0.8):
			var d: Vector3 = lps[i] - lp
			var along := d.dot(ld)
			if along < -0.5 * vfs or along >= best:
				continue
			if (d - ld * along).length_squared() <= 0.36 * vfs * vfs:
				best = along
		t += vfs
	return lp + ld * (best - vfs * 0.5) if best != INF and best > vfs + ROW_TIE else lp

## Whether head-local `lp` is in his neck: the head's rows within neck_band_m of its joint.
func _in_neck_band(lp: Vector3) -> bool:
	var ax: int = head._root_axis()[0]
	return absf(lp[ax] - head.ca[ax]) < float(sever_rules.get("neck_band_m", 0.0))

## Whether world point `w` on the trunk is at his neck (neck_trunk_m below the head's joint, within neck_r_m of its line).
func _at_neck(w: Vector3) -> bool:
	var hp: Vector3 = head.global_transform.affine_inverse() * w
	var ax: int = head._root_axis()[0]
	var below := head.ca[ax] - hp[ax]
	var off := hp - head.ca
	off[ax] = 0.0
	return below < float(sever_rules.get("neck_trunk_m", 0.0)) and off.length() < float(sever_rules.get("neck_r_m", 0.0))

## World point `w` brought up onto the head's lowest row of flesh (the neck), the rest of it kept.
func _neck_point(w: Vector3) -> Vector3:
	var hp: Vector3 = head.global_transform.affine_inverse() * w
	var ax: int = head._root_axis()[0]
	var low := -head.half_ext[ax] + head.vf * head.part_scale * 0.5
	hp[ax] = maxf(hp[ax], low)
	return head.global_transform * hp

## Whether `lump`, cut loose from limb `part`, is the limb's end (a hand off a forearm, a foot off a shin, an elbow's end of an
## upper arm whose forearm is gone): it holds the far end's layer and is end_min_share of the limb or more.
func _limb_end(part: VoxelPart, lump: PackedInt32Array) -> bool:
	if sever_rules.is_empty() or part == torso or part == head or part.parent_part == null or part.def.get("ca") == null:
		return false
	if float(lump.size()) < float(sever_rules.get("end_min_share", 1.0)) * float(part.fx.size()) and not _takes_end(part, lump):
		return false
	var ra: Array = part._root_axis()
	var ax: int = ra[0]
	var far: int = 0 if bool(ra[1]) else [part.grid.x, part.grid.y, part.grid.z][ax] - 1
	for i in lump:
		if (part.fx[i] if ax == 0 else (part.fy[i] if ax == 1 else part.fz[i])) == far:
			return true
	return false

## How far (squared) each of `voxels` lies from `lp` in `part`, by its number: for putting them in order, each measured once.
static func _far_from(part: VoxelPart, lp: Vector3, voxels: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(part.fx.size())
	var lps := part.local_positions()
	for i: int in voxels:
		out[i] = lps[i].distance_squared_to(lp)
	return out

## (Ordan) A blast's crater `remove` on limb `part` that may not come off by it (stage one, or a trap's): voxels are spared
## until blast_keep_share of the limb is left (fewer than _torn_off's TORN_LEFT, so a player's next blast tears the shreds
## off). Spared first: the limb's far end (the hand of a forearm, the foot of a shin: _end_gone's layers), so a blast that
## may not sever never leaves him a hand or a foot short - that is a sever by another name, and both hands lost end the
## round (DESIGN: a trap breaks, it never severs, and never ends a round by itself); then its bone (the broken shaft it hangs
## by); then the voxels farthest from the blast's point `bp`.
func _blast_spare(part: VoxelPart, remove: Array, bp: Vector3) -> Array:
	var keep := ceili(float(sever_rules.get("blast_keep_share", 0.0)) * float(part.fx.size()))
	var over := keep - (part.alive_count - remove.size())
	var lose_end := _end_lost(part, remove)
	if over <= 0 and not lose_end:
		return remove
	if lose_end:
		over = maxi(over, ceili(0.5 * float(keep)))   # (a hand's worth of it, not one voxel)
	var lps := part.local_positions()
	var endk := _end_layers(part)
	var rank := PackedByteArray()
	rank.resize(part.fx.size())
	var away := PackedFloat64Array()
	away.resize(part.fx.size())
	for i: int in remove:
		rank[i] = 0 if _in_end(part, i, endk) else (1 if part.bone[i] else 2)
		away[i] = (lps[i] - bp).length_squared()
	var by := remove.duplicate()
	by.sort_custom(func(x: int, y: int) -> bool:
		if rank[x] != rank[y]:
			return rank[x] > rank[y]
		return away[x] < away[y])
	# (The last `over` of `by` are spared: the end first. At least one of the end's voxels is, if the crater has them all.)
	var cut := maxi(0, by.size() - over)
	while _end_lost(part, by.slice(0, cut)) and cut > 0:
		cut -= 1
	return by.slice(0, cut)

## (Ordan) The far-end layers of limb `p` that are its hand or foot: [axis, from-root flag, layer count k] (_end_gone).
func _end_layers(p: VoxelPart) -> Array:
	if p.def.get("ca") == null:
		return []
	var ra: Array = p._root_axis()
	var ax: int = ra[0]
	var n: int = [p.grid.x, p.grid.y, p.grid.z][ax]
	return [ax, bool(ra[1]), n, maxi(1, ceili(float(sever_rules.get("end_gone_share", 0.25)) * float(n)))]

func _in_end(p: VoxelPart, i: int, e: Array) -> bool:
	if e.is_empty():
		return false
	var c: int = p.fx[i] if int(e[0]) == 0 else (p.fy[i] if int(e[0]) == 1 else p.fz[i])
	return (c < int(e[3])) if bool(e[1]) else (c >= int(e[2]) - int(e[3]))

## (Ordan) Whether taking `remove` off limb `p` leaves nothing of its far end (the hand, the foot) where some is left now.
func _end_lost(p: VoxelPart, remove: Array) -> bool:
	if p == torso or p == head:
		return false
	var e := _end_layers(p)
	if e.is_empty():
		return false
	var gone := {}
	for i in remove:
		gone[int(i)] = true
	var had := false
	var al := p.alive
	for i in al.size():
		if al[i] == 0 or not _in_end(p, i, e):
			continue
		had = true
		if not gone.has(i):
			return false
	return had

## (Ordan) Whether `lump`, cut loose, is of the hand or foot of limb `p` and leaves him less than half of it (END_SPARE). Cut
## through the palm or the heel it is a layer or two, under end_min_share: it fell as a chip, nothing was severed, and the blows
## after it found nothing to take.
func _takes_end(p: VoxelPart, lump: PackedInt32Array) -> bool:
	var e := _end_layers(p)
	if e.is_empty() or lump.size() < FLAP_MIN:
		return false
	var had := 0
	var took := 0
	var whole := 0
	var al := p.alive
	for i in al.size():
		if _in_end(p, i, e):
			whole += 1
			had += al[i]
	for i in lump:
		if _in_end(p, i, e):
			took += 1
	return float(had - took) < END_SPARE * float(whole)

## (Ordan) Whether a cut at head-local `lp` with plane normal `n` (edge x way) goes across his neck wherever it landed on
## the head: its plane passes through the neck's core (the middle of the neck band, on the neck's line) and is tilted no
## more than neck_tilt_max from square across the neck. Such a cut is cut as a limb's is (apply_hit), and it is the plane
## the head comes off along (_neck_through).
func _through_neck(lp: Vector3, n: Vector3) -> bool:
	if head == null or n.length_squared() < 1e-6:
		return false
	n = n.normalized()
	var ax: int = head._root_axis()[0]
	var A := Vector3.ZERO
	A[ax] = 1.0
	# (The limit itself is in: a slant of exactly neck_tilt_max is across the neck whichever way the blade came, its plane
	# built from the blade's line and way in floats a hair either side of it.)
	if absf(n.dot(A)) < cos(deg_to_rad(float(sever_rules.get("neck_tilt_max", 70.0)) + 0.25)):
		return false
	var band := float(sever_rules.get("neck_band_m", 0.0))
	var c: Vector3 = head.ca + A * (band * 0.5 + head.vf * head.part_scale * 0.5)
	return absf((c - lp).dot(n)) < band * 0.5

## (Ordan) The head cut through at its neck: the physics neck is as wide as the head's box (data/wizard_body.json), so the
## neck's flesh is its core, the voxels of the neck band (neck_band_m from the joint) within neck_r_m of the neck's line; the
## band's voxels round the core are the skin and the jaw's edge, and do not hold the head on. What holds it on is the core
## at the foot of the neck (the box's lowest row). Once the last neck cut (_neck_plane) has gone across the core (nothing
## of the core left within the blade's breadth of its plane), only the foot on HIS side of that plane holds: the cut
## slants out of the box's foot into his trunk's neck, as a blade's would, so the core's foot on the head's side of it
## holds nothing. Cut through so, at any slant, and the head comes off: every voxel those anchors no longer reach (the
## band's ring left out), and the ring on the head's side of the plane. The ring on his side of it (under the jaw, round the neck: no neck
## of his) is not left on him as a slab as wide as the head: _neck_drop, dropped with the cut (break_loose). Returns the
## head's voxels that come off (empty: the neck holds).
var _neck_plane := []   # [lp, n]: the last neck cut's plane (head-local), set by apply_hit
var _neck_drop := PackedInt32Array()
func _neck_through(before: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	_neck_drop = PackedInt32Array()
	if head == null or head.severed:
		return out
	var lps := head.local_positions()
	var ax: int = head._root_axis()[0]
	var band := float(sever_rules.get("neck_band_m", 0.0))
	var r := float(sever_rules.get("neck_r_m", 0.0))
	var plane := _neck_plane.size() == 3
	var p0: Vector3 = _neck_plane[0] if plane else Vector3.ZERO
	var nn: Vector3 = (_neck_plane[1] as Vector3).normalized() if plane else Vector3.ZERO
	var w: float = _neck_plane[2] if plane else 0.0
	var his := signf((head.ca - p0).dot(nn)) if plane else 0.0
	# (A cut across his neck has him on the side towards his trunk, wherever it crosses the neck's line: a steep slant crosses it
	# just under the joint as well, and by the joint's own side the head was taken for him, and never came off.)
	if plane and _through_neck(p0, nn):
		his = -signf(nn[ax])
	var al := head.alive
	var nv := lps.size()
	var lay := _neck_layout(ax, band, r)
	# Across the core yet? (Not: the whole foot holds, wherever the plane runs.)
	if plane:
		for i in (lay.core as PackedInt32Array):
			if al[i] == 1 and absf((lps[i] - p0).dot(nn)) < w - ROW_TIE:   # (a row on the very edge is not in the way: the cut leaves it, ROW_TIE)
				plane = false
				break
	var ring: PackedByteArray = lay.ring
	var left := head.alive_count   # his living voxels off the ring: those the anchors do not reach come away
	for i in (lay.ring_list as PackedInt32Array):
		left -= al[i]
	var todo := PackedInt32Array()
	for i in (lay.foot as PackedInt32Array):
		if al[i] == 1 and (not plane or his == 0.0 or signf((lps[i] - p0).dot(nn)) == his):
			todo.append(i)
	var least := 0.4 * float(before)
	var gx := head.grid.x
	var gy := head.grid.y
	var gz := head.grid.z
	# (Nearly always all of him still hangs together: then the core's lumps, all but the biggest, are too few to come away, and that is all there is to know.)
	var nc := Greedy.core()
	if nc != null and not todo.is_empty():
		head.dead_voxels()   # (the living cells are told)
		var cells := head.live_cell.duplicate()
		for i in (lay.ring_list as PackedInt32Array):
			cells[(head.fx[i] * gy + head.fy[i]) * gz + head.fz[i]] = 0
		var lumps: Array = nc.loose_lumps(cells, gx, gy, gz, -1, 0)
		var small := PackedByteArray()
		small.resize(nv)
		var n_small := 0
		for lump: PackedInt32Array in lumps:
			n_small += lump.size()
			for i in lump:
				small[i] = 1
		if float(n_small) < least:
			for i in todo:
				if small[i] == 0:
					return out   # (the biggest is held)
	# What the anchors reach, face to face, round the ring.
	var seen := PackedByteArray()
	seen.resize(nv)
	for i in todo:
		seen[i] = 1
	var cm := head.cell_map()
	var hx := head.fx
	var hy := head.fy
	var hz := head.fz
	var k := 0
	while k < todo.size():
		if float(left - todo.size()) < least:
			return out
		var i := todo[k]
		k += 1
		var x := hx[i]
		var y := hy[i]
		var z := hz[i]
		for d: Vector3i in _NB:
			var xx := x + d.x
			var yy := y + d.y
			var zz := z + d.z
			if xx < 0 or yy < 0 or zz < 0 or xx >= gx or yy >= gy or zz >= gz:
				continue
			var j := cm[(xx * gy + yy) * gz + zz] - 1
			if j < 0 or al[j] == 0 or seen[j] == 1 or ring[j] == 1:
				continue
			seen[j] = 1
			todo.append(j)
	for i in nv:
		if al[i] == 1 and ring[i] == 0 and seen[i] == 0:
			out.append(i)
	if float(out.size()) < least:
		return PackedInt32Array()
	for i in (lay.ring_list as PackedInt32Array):
		if al[i] == 0:
			continue
		if plane and his != 0.0 and signf((lps[i] - p0).dot(nn)) == his:
			_neck_drop.append(i)
		else:
			out.append(i)
	return out

## What _neck_through reads of his head as it was built, worked out once a size: the ring round his neck (its jaw, hair and collar: `ring` a byte
## a voxel, `ring_list` the same in index order), the neck's own core, and its foot, the lowest row of it.
var _neck_lay := {}
func _neck_layout(ax: int, band: float, r: float) -> Dictionary:
	var lps := head.local_positions()
	var vfs := head.vf * head.part_scale
	var of := [head.get_instance_id(), lps.size(), head.ca, ax, band, r, vfs]
	if _neck_lay.get("of") == of:
		return _neck_lay
	var foot := INF
	for p in lps:
		foot = minf(foot, p[ax] - head.ca[ax])
	var ring := PackedByteArray()
	ring.resize(lps.size())
	var ring_list := PackedInt32Array()
	var core := PackedInt32Array()
	var low := PackedInt32Array()
	for i in lps.size():
		var q: Vector3 = lps[i] - head.ca
		var h := q[ax]
		q[ax] = 0.0
		var off := q.length()
		if h < band and off <= r:
			core.append(i)
		if absf(h) < band and off > r:
			ring[i] = 1
			ring_list.append(i)
		elif h < foot + 0.5 * vfs:
			low.append(i)
	_neck_lay = {"of": of, "ring": ring, "ring_list": ring_list, "core": core, "foot": low}
	return _neck_lay

## (Ordan) His head off: the trunk's voxels at the root of his neck (its top rows within neck_stump_r_m of the head's joint
## `at`, trunk-local) drawn bared, as deep in him as they lie (FineBody.bare: the flesh, the top of the spine - drawn up the
## neck's line, FineBody.neck_spine: the trunk's own spine runs at his back - the skin's cut lips round them). What the head's box covered of his trunk was seen from inside, all one flat red lid as wide as the
## head (the inner flesh drawn on the underside of his skin), with no neck and no bone in it: it read as hollow.
func _neck_stump(tor: VoxelPart, at: Vector3) -> void:
	if tor == null or not is_instance_valid(tor) or tor.fine.is_empty() or not tor.fine.has("code"):
		return
	var r := float(sever_rules.get("neck_stump_r_m", 0.0))
	var deep := 2.0 * tor.vf * tor.part_scale
	var lps := tor.local_positions()
	var al := tor.alive
	var list := PackedInt32Array()
	for i in lps.size():
		if al[i] == 0:
			continue
		var q: Vector3 = lps[i] - at
		if q.y < -deep or Vector2(q.x, q.z).length() > r:
			continue
		list.append(i)
	# (The top of his spine runs on up the middle of it, a little behind the neck's line, as the head's own does: drawn as
	# bone in the cells round that line, FineBody.neck_spine.)
	tor.fine["neck_spine"] = [at + Vector3(0.0, 0.0, -float(sever_rules.get("neck_spine_back_m", 0.0))), float(sever_rules.get("neck_spine_r_m", 0.0)), at.y - deep]
	FineBody.bare(tor, list)

## (Ordan) Whether his hand on `side` is off: cut off at the wrist (the forearm's end: _limb_end) or with the arm above it,
## or gone to nothing at the forearm's end without being cut off (burnt away; a blast that may not sever never leaves it at
## nothing, _blast_spare, so a trap alone never ends a round by his hands).
func hand_off(side: String) -> bool:
	if not arm.has(side):
		return true
	var fo: VoxelPart = arm[side].fore
	var up: VoxelPart = arm[side].upper
	return fo.severed or up.severed or _end_gone(fo) or up.alive_count == 0

## (Ordan) Whether a leg of his is off (a thigh, a shin, or the foot with the shin's end), or gone to nothing on him.
func leg_off() -> bool:
	for n in ["thighL", "thighR", "shinL", "shinR"]:
		var p: VoxelPart = by_name.get(n)
		if p != null and (p.severed or p.alive_count == 0 or (n.begins_with("shin") and _end_gone(p))):
			return true
	return false

## (Ordan) Whether limb `p` has nothing left of its far end (end_gone_share of its layers from the far end: the hand of a
## forearm, the foot of a shin), or nothing at all.
func _end_gone(p: VoxelPart) -> bool:
	if p.alive_count == 0:
		return true
	if p.def.get("ca") == null:
		return false
	var ra: Array = p._root_axis()
	var ax: int = ra[0]
	var n: int = [p.grid.x, p.grid.y, p.grid.z][ax]
	var k := maxi(1, ceili(float(sever_rules.get("end_gone_share", 0.25)) * float(n)))
	var al := p.alive
	for i in al.size():
		if al[i] == 0:
			continue
		var c: int = p.fx[i] if ax == 0 else (p.fy[i] if ax == 1 else p.fz[i])
		if (c < k) if bool(ra[1]) else (c >= n - k):
			return false
	return true

## A limb with next to nothing of it left does not hang on by the shreds (the owner: "a thunder pot never manages to sever a limb, though it destroys every voxel of the part": it took four fifths of a
## forearm and the forearm hung there on the rest): a part a blast or the fire or the acid has been at, with TORN_LEFT of its voxels or fewer left, comes off whole (the part's "torn_ok": set where a
## blast hits it, Fighter.apply_hit, and where fire or acid eats it, Fire). Not one beaten with a club or run through: that is broken, not off (a part beaten to nothing stays on him, test_creatures; a gorilla
## beats a man whole, test_beast_attacks). Not the trunk, nor a head (they are not limbs: a head is lost by the cut that takes it, a trunk is halved), nor a part that is not his own flesh.
const TORN_LEFT := 0.3
static var torn_off_on := true
func _torn_off(part: VoxelPart) -> bool:
	if not torn_off_on or part == torso or part == head or part.severed or part.missing or part.prosthetic != "" or part.parent_part == null or not part.has_meta("torn_ok"):
		return false
	# (Ordan: two stages: shreds a blast or a fire left of a limb come off only while a blow that may sever is worked out on
	# him (_sever_ok), never by the fire eating on, nor a trap's fire: DESIGN "כריתה דורשת שני שלבים".)
	if not sever_rules.is_empty() and not _sever_ok:
		return false
	return float(part.alive_count) <= TORN_LEFT * float(part.fx.size())

func _alive_of(part: VoxelPart) -> PackedInt32Array:
	var rest := PackedInt32Array()
	var al := part.alive
	for i in al.size():
		if al[i]:
			rest.append(i)
	return rest

## Whether a part cut thin hangs by what is left of it (a beast's one head does not: see Beast).
func may_hang(_part: VoxelPart) -> bool:
	return true

## Whether a part is hard through and through (a beast's horn, its tusk: see Beast). Such a part
## does not break under its skin and bend there with the piece past the break swinging, as a
## limb's bone does, and nothing of it hangs on by a strip: it is stiff until it is off.
func is_hard(_part: VoxelPart) -> bool:
	return false

## Whether a part cut through across it anywhere comes off whole (a beast's head: see Beast); a
## man's parts come off at the cut, what is beyond it.
func comes_off_whole(_part: VoxelPart) -> bool:
	return false

const WHOLE_OFF := 0.15    # of such a part, the least a lump cut from across it is that takes it off
const WHOLE_THIN := 0.3    # how thin a cut across it has left it, at its thinnest, to have cut it through

static func _holds_organ(part: VoxelPart, lump: PackedInt32Array, organ_id: int) -> bool:
	var org := part.organ
	if org.size() != part.fx.size():
		return false
	for i in lump:
		if org[i] == organ_id:
			return true
	return false

## Every part jointed onto `part` where `part` has no flesh left falls off, with all below it:
## a forearm whose elbow end of the upper arm is gone, a head on a neck cut away, a leg whose
## hip is gone. Nothing stays on a body it is not joined to by its voxels.
func _drop_unheld(part: VoxelPart, res: Dictionary) -> void:
	if part.severed:
		return
	for ch in part.child_parts.duplicate():
		if is_instance_valid(ch) and not ch.severed and not ch.missing and not part.holds_child(ch):
			# (Ordan: a limb whose joint was blown or burnt away still hangs on him by the shreds of it, until a blow that may
			# sever (_sever_ok) - and that blow takes off one part, no more: DESIGN "כריתה דורשת שני שלבים".)
			if not sever_rules.is_empty() and (not _sever_ok or not (res.get("severed", []) as Array).is_empty()):
				continue
			var all := PackedInt32Array()
			for i in ch.fx.size():
				if ch.alive[i]:
					all.append(i)
			sever(ch, res, all)

## The same, now and then, for whatever ate away at the voxels without a blow (fire, frostbite,
## acid): the hit path checks it at once.
var _joints_t := 0.0
var _joints_seen := -1
func _check_joints(dt: float) -> void:
	_joints_t -= dt
	if _joints_t > 0.0:
		return
	_joints_t = 0.4
	if torso.freeze:
		return   # (a guest's puppet: the host says what has come off)
	# Nothing has come off any part since the last look: nothing can have come loose.
	var seen := 0
	for p in parts:
		seen += p.alive_count * 3 + (1 if p.severed else 0)
	if seen == _joints_seen:
		return
	_joints_seen = seen
	var res := {"removed": [], "severed": []}
	for p in parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			_drop_unheld(p, res)
			# (A limb that fire or acid has eaten down to shreds comes off, as one a blow left so does: break_loose.)
			if _torn_off(p):
				sever(p, res, _alive_of(p))
			# (A jaw eaten away by acid or burnt off falls as one cut off does.)
			if p.jaw_pivot != null and not p.jaw_off:
				p.drop_jaw(Vector3.DOWN)
		# (And what is worn on a part that fire or acid has eaten to almost nothing falls off it: shed_armor.)
		if is_instance_valid(p) and not p.missing and p != torso and p.integrity < SHED_BELOW:
			shed_armor(p, Vector3.DOWN)

## A half: a lump of the torso cut clean away with the limbs rooted in it. The lump becomes a
## body of its own and the limbs are jointed onto it, so a man cut through at the waist leaves
## his legs standing (for a moment) on a pelvis and goes down on his hands; cut down the middle,
## a side with its arm and leg goes one way and he the other. It is the end of him, soon.
func _drop_half(part: VoxelPart, lump: PackedInt32Array, res: Dictionary, dir: Vector3) -> void:
	var carried := []
	for ch in part.child_parts:
		if ch != head and not ch.severed and not ch.missing and part.lump_holds(lump, ch):
			carried.append(ch)
	var fraction := float(lump.size()) / maxf(1.0, part.fx.size())
	var idx := Array(lump)
	var at := {}
	for ch in carried:
		at[ch] = part.global_transform * ch.pa
	# (Ordan: his halves bleed from their own cut faces, not from where his hips were jointed on: _bisect. The faces are
	# found before the half's voxels leave him: a trunk cut clean through finds them from both sides of the slot.)
	var ord := not sever_rules.is_empty()
	var face := _half_face(part, lump) if ord else []
	var vox := part.remove_voxels(idx, false)
	res.removed.append({"part": part, "indices": idx, "voxels": vox, "chunk": true})
	var piece = Chunk.spawn(part, vox, dir) if not part.freeze else null
	if piece:
		piece.angular_velocity = Vector3.ZERO
		piece.mass = maxf(piece.mass, part.nominal_mass * fraction)
		piece.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE
		piece.angular_damp = 0.3
	var names := []
	for ch in carried:
		names.append(ch.part_name)
		detach_limb(ch, res, ord)
		if piece:
			var pieces := [ch]
			var stack := [ch]
			while not stack.is_empty():
				var c: VoxelPart = stack.pop_back()
				for cc in c.child_parts:
					pieces.append(cc)
					stack.append(cc)
			for pc in pieces:
				piece.add_collision_exception_with(pc)
			var j := PinJoint3D.new()
			add_child(j)
			j.global_position = at[ch]
			j.node_a = piece.get_path()
			j.node_b = ch.get_path()
			ch.joint = j
	# Nothing holds a half up: the whole piece, limbs and all, topples with the blow as one,
	# turning about the ground under it, and the limbs on it go slack and slide.
	if piece:
		var d := Vector3(dir.x, 0, dir.z)
		d = Vector3(1, 0, 0) if d.length_squared() < 1e-4 else d.normalized()
		var wv := UP.cross(d) * 3.5
		var bodies: Array = [piece]
		for ch in carried:
			var stack2 := [ch]
			while not stack2.is_empty():
				var c: VoxelPart = stack2.pop_back()
				bodies.append(c)
				var pm := PhysicsMaterial.new()
				pm.friction = 0.3
				c.physics_material_override = pm
				stack2.append_array(c.child_parts)
		var pivot: Vector3 = piece.global_position
		for b in bodies:
			pivot.y = minf(pivot.y, b.global_position.y - 0.2 * S)
		pivot.y = maxf(0.0, pivot.y)
		for b in bodies:
			var r: Vector3 = b.global_position - pivot
			b.linear_velocity = wv.cross(r) + d * 0.6
			b.angular_velocity = Vector3(wv.x, 0, wv.z)
	res.halved = res.get("halved", []) + names
	blood = minf(blood, 40.0)
	part.bleed += 6.0
	pain = 1.0
	stagger = 1.0
	if state == "stand":
		fall(99.0, true)
	if ord:
		res.half_piece = piece   # (the half as a body of its own: tests and probes)
		res.half_idx = lump
		_bisect(part, piece, face, res, names, float(lump.size()) / maxf(1.0, part.fx.size()))

## (Ordan) Whether the blow being worked out (_blow) may cut his trunk in two: a cut of wizard.bisect_min_J or more, or a
## blast of wizard.bisect_blast_min_J (DESIGN "גוף נחתך לשניים": a great or charged cut, a great blast; a medium bolt cuts
## into him, it does not halve him).
var _blow := {}
func _bisect_ok() -> bool:
	if _blow.is_empty():
		return false
	if bool(_blow.get("blast", false)):
		return float(_blow.J) >= float(sever_rules.get("bisect_blast_min_J", INF))
	return String(_blow.type) == "edge" and float(_blow.J) >= float(sever_rules.get("bisect_min_J", INF))

## (Ordan) The two cut faces of a trunk about to be halved: [the trunk's face (local, the middle of his voxels that touch the
## lump), the lump's face (local, the middle of its voxels that touch him), the way out of his face (local, toward the lump)].
func _half_face(part: VoxelPart, lump: PackedInt32Array) -> Array:
	var cm := part.cell_map()
	var gy := part.grid.y
	var gz := part.grid.z
	var inl := {}
	for i in lump:
		inl[i] = true
	var a := Vector3.ZERO
	var na := 0
	var b := Vector3.ZERO
	var nb := 0
	var al := part.alive
	for i in lump:
		var x: int = part.fx[i]
		var y: int = part.fy[i]
		var z: int = part.fz[i]
		var touch := false
		for d in _NB:
			var xx: int = x + d.x
			var yy: int = y + d.y
			var zz: int = z + d.z
			if xx < 0 or yy < 0 or zz < 0 or xx >= part.grid.x or yy >= gy or zz >= gz:
				continue
			var k := cm[(xx * gy + yy) * gz + zz]
			if k == 0 or not al[k - 1] or inl.has(k - 1):
				continue
			touch = true
			a += part.local_of(k - 1)
			na += 1
		if touch:
			b += part.local_of(i)
			nb += 1
	# (Cut clean through, nothing of him touches the lump any more: the faces are the two sides of the slot, the lump's
	# voxels nearest his and his nearest the lump.)
	if na == 0 or nb == 0:
		var lc := Vector3.ZERO
		for i in lump:
			lc += part.local_of(i)
		lc /= float(maxi(1, lump.size()))
		var mc := Vector3.ZERO
		var nm := 0
		for i in al.size():
			if al[i] and not inl.has(i):
				mc += part.local_of(i)
				nm += 1
		mc /= float(maxi(1, nm))
		var way := (lc - mc).normalized()
		var best_a := -INF
		var best_b := INF
		for i in al.size():
			if not al[i]:
				continue
			var t := (part.local_of(i) - mc).dot(way)
			if inl.has(i):
				best_b = minf(best_b, t)
			else:
				best_a = maxf(best_a, t)
		if best_a == -INF:
			best_a = 0.0
		if best_b == INF:
			best_b = best_a
		a = mc + way * best_a
		b = mc + way * best_b
		na = 1
		nb = 1
	a /= float(na)
	b /= float(nb)
	return [a, b, (b - a).normalized() if (b - a).length() > 1e-5 else Vector3.DOWN]

## (Ordan) His trunk cut in two (DESIGN "גוף נחתך לשניים"): both cut faces bleed - his trunk's (a stump, its stream with the
## beat, then the drip) and the half's (a stream from the piece's own face, wizard.bisect_stream_s) - his guts spill from
## the cut if it opened them (Wrecksmith's gut rope), and he is dead: "bisect" (the round ends: RoundRules) - when the half
## is his hips with both legs, or bisect_half_share of his trunk or more (`share`); a lesser lump with a limb rooted in it
## (a shoulder with its arm, a hip with its leg) bleeds as much, and he lives on it.
func _bisect(part: VoxelPart, piece: Variant, face: Array, res: Dictionary, names: Array, share: float) -> void:
	if face.is_empty():
		return
	var at: Vector3 = face[0]
	part.stump = true
	part.stump_t = 0.0
	part.set_meta("cut_face", at)
	part.add_drip(at)
	part.add_stream(at)
	part.wound(at, float(sever_rules.get("bisect_soak_m", 0.0)), "blood", false)
	if piece is Node3D and is_instance_valid(piece) and Fx.current != null and not Fx.current.headless:
		var w: Vector3 = part.global_transform * (face[1] as Vector3)
		var lp: Vector3 = (piece as Node3D).global_transform.affine_inverse() * w
		var out: Vector3 = ((piece as Node3D).global_transform.basis.orthonormalized().inverse() * (part.global_transform.basis.orthonormalized() * -(face[2] as Vector3))).normalized()
		_half_stream(piece as Node3D, lp, out, part.vf * part.part_scale * 0.9)
	_check_belly(res)
	if (names.has("thighL") and names.has("thighR")) or share >= float(sever_rules.get("bisect_half_share", 1.0)):
		res.bisected = names
		die("bisect")

## A pouring stream from the cut face of a half (a Chunk, no VoxelPart to bleed): as VoxelPart.add_stream, for
## wizard.bisect_stream_s, then it goes.
func _half_stream(piece: Node3D, lp: Vector3, out: Vector3, r: float) -> void:
	var ps: GPUParticles3D = Fx.current.emitter(String(VoxelPart.POURS["spurt"][1]), piece, 70, r)
	if ps == null:
		return
	ps.position = lp
	var axis := Vector3.UP.cross(out)
	if axis.length_squared() > 1e-6:
		ps.basis = Basis(axis.normalized(), Vector3.UP.angle_to(out))
	ps.emitting = true
	var tt := float(sever_rules.get("bisect_stream_s", 3.0))
	var pulse := func(t: float) -> void:
		var beat := pow(0.5 + 0.5 * cos(t * TAU * 1.4), 2.0)
		ps.amount_ratio = clampf(0.2 + 0.8 * beat * (1.0 - t / tt), 0.05, 1.0)
	var tw := ps.create_tween()
	tw.tween_method(pulse, 0.0, tt, tt)
	tw.tween_callback(func() -> void: ps.emitting = false)
	tw.tween_interval(1.2)
	tw.tween_callback(ps.queue_free)

## A limb left on a strip of a few voxels does not hold for long: the thinner the strip, the
## gentler the swing that tears it off (character.js tearStrips).
static var tear_strips := false
func _tear_strips(dt: float) -> void:
	strip_clock += dt
	if strip_clock < 0.15:
		return
	strip_clock = 0.0
	for p in parts:
		if not p.hanging or p.severed or p.parent_part == null or p.freeze:
			continue
		var thin: float = p.thin_ratio()
		var w: float = (p.angular_velocity - p.parent_part.angular_velocity).length()
		var lv: float = (p.linear_velocity - p.parent_part.linear_velocity).length() / sqrt(S)
		p.hang_t += 0.15
		if p.hang_t < 0.6:
			continue
		# Nothing comes off unless the blows cut it free: a limb on a strip hangs, useless, until
		# a blade takes the last of it (it used to tear the strip off itself with a swing).
		if tear_strips and ((thin < 0.06 and (w > 5.0 or lv > 2.8)) or (thin < 0.15 and (w > 9.0 or lv > 4.5)) or (thin < 0.3 and (w > 16.0 or lv > 8.0))):
			_tear_off(p)

func _tear_off(part: VoxelPart) -> void:
	var tl = part.thin_layer
	if tl == null:
		return
	# (Ordan: a limb one blow left hanging by a strip does not tear itself off swinging: the next blow takes it, two stages.)
	if not sever_rules.is_empty() and not _sever_ok:
		return
	var strip := []
	for i in part.fx.size():
		if not part.alive[i]:
			continue
		var k: int = part.fx[i] if tl[0] == 0 else (part.fy[i] if tl[0] == 1 else part.fz[i])
		if k == tl[1]:
			strip.append(i)
	if strip.is_empty():
		return
	var res := {"removed": [], "severed": [], "dmg": 0.0}
	res.removed.append({"part": part, "indices": strip, "voxels": part.remove_voxels(strip)})
	var dir := part.linear_velocity.normalized() if part.linear_velocity.length_squared() > 1e-4 else Vector3.DOWN
	cut_force = 99.0
	break_loose(part, res, dir, false)
	hit_taken.emit(self, res)

func hang(part: VoxelPart, res: Dictionary) -> void:
	if part.hanging or part.severed:
		return
	part.hanging = true
	part.bleed += 3.0
	res.hanging = part
	for side in arm:
		if (part == arm[side].fore or part == arm[side].upper) and weapons[side]:
			release(side)
	if arm.has("L") and two_handed and (part == arm[two_off()].fore or part == arm[two_off()].upper):
		_off_hand_off_haft()
	if part == head:
		concussion = minf(1.0, concussion + 0.5)
	part.angular_damp = 2.0

## Whether the two arms are clear of each other now (each forearm of the other arm's two bones).
func _arms_apart() -> bool:
	if not arm.has("L") or not arm.has("R"):
		return true
	var seg := func(sd: String) -> Array:
		var up: VoxelPart = arm[sd].upper
		var fo: VoxelPart = arm[sd].fore
		var el: Vector3 = up.global_transform * fo.pa
		return [up.global_transform * up.ca, el, hand_world(sd)]
	var l: Array = seg.call("L")
	var r: Array = seg.call("R")
	var room := 0.17 * S   # two arms' thickness, a little over
	for pair in [[l[1], l[2], r[1], r[2]], [l[1], l[2], r[0], r[1]], [l[0], l[1], r[1], r[2]]]:
		var pts := Geometry3D.get_closest_points_between_segments(pair[0], pair[1], pair[2], pair[3])
		if (pts[0] as Vector3).distance_to(pts[1]) < room:
			return false
	return true

## The forearms pass each other (on) or knock against each other again (off): the off hand
## comes in beside the main fist on the haft, where the two would otherwise jam.
func _forearms_pass(on: bool) -> void:
	forearms_pass = on
	for a in [arm.L.fore, arm.L.upper]:
		for b in [arm.R.fore, arm.R.upper]:
			if a == arm.L.upper and b == arm.R.upper:
				continue
			if on:
				a.add_collision_exception_with(b)
			else:
				a.remove_collision_exception_with(b)

## The off hand lets go of the two-handed haft: its arm is cut, hanging or broken. Still joined
## to the hammer by the hand that was gone, the stump spun round and round after it (user video,
## the forearm taken by the crocodile) and the main arm was dragged into a knot.
func _off_hand_off_haft() -> void:
	var o := two_off()
	if weapon_joints[o]:
		weapon_joints[o].queue_free()
		weapon_joints[o] = null
	two_handed = false
	two_front = null
	two_gap = null
	grip_want = false

## Cut through: the stump side stays on (removed from the falling piece, drawn on the part it
## hangs from: VoxelPart.leave_on_stump), the piece with whatever hangs from it is no longer his.
func sever(part: VoxelPart, res: Dictionary, keep: PackedInt32Array, bloodless := false) -> void:
	if part.severed:
		return
	var kept := PackedByteArray()
	kept.resize(part.fx.size())
	kept.fill(0)
	for i in keep:
		kept[i] = 1
	var stump_side := []
	var al := part.alive
	for i in kept.size():
		if al[i] and kept[i] == 0:
			stump_side.append(i)
	# What of the stump's side is not joined to him any more falls (user: a piece hung in the air
	# by his shoulder where his arm was cut off): a bit of the limb's end the blade left on its
	# far side, with nothing of the limb between it and him. Only what touches the part the limb
	# hung from stays on him as its stump.
	if not stump_side.is_empty() and stump_side.size() < part.alive_count:
		for lump in part.stump_loose(stump_side):
			var gone := {}
			for i in lump:
				gone[i] = true
			stump_side = stump_side.filter(func(i): return not gone.has(i))
			var vox := part.remove_voxels(lump, false)
			var piece = Chunk.spawn(part, vox, Vector3.DOWN * 0.3) if not part.freeze else null
			res.removed.append({"part": part, "indices": lump, "voxels": vox, "chunk": piece != null})
	if not stump_side.is_empty() and stump_side.size() < part.alive_count:
		var face = part.leave_on_stump(stump_side)
		if face != null:
			part.set_meta("cut_face", face)   # (where the stump bleeds from: detach_limb)
		part.set_meta("stump_end", true)      # (the guests draw it there too: Match._on_voxels_lost)
		res.removed.append({"part": part, "indices": stump_side, "voxels": part.remove_voxels(stump_side)})
		part.remove_meta("stump_end")
	# Torn off whole at its joint, not cut: both ends are torn (_torn_end).
	if torn_ends_on and stump_side.is_empty() and not bloodless and part.parent_part != null and is_instance_valid(part.parent_part) and part != head and not part.freeze:
		var host: VoxelPart = part.parent_part
		var away: Vector3 = (part.global_position - host.global_position).normalized() if part.is_inside_tree() and host.is_inside_tree() else Vector3.DOWN
		_tear_one(part, part.ca, res, away)
		if host != torso and host != head and not host.severed and not host.missing:
			_tear_one(host, host.anchor_point(part), res, -away)
	detach_limb(part, res, bloodless)

## How far round the base of a man's neck the loss of his head soaks it with blood (voxels): a head that goes with every voxel it has, or is pulped, leaves the neck an empty tube of clean skin.
const NECK_SOAK := 4.5

## `bloodless`: a limb of stone snapped off (Stone.hit): no stump to bleed.
func detach_limb(part: VoxelPart, res: Dictionary, bloodless := false) -> void:
	var pieces := []
	var walk := func(p: VoxelPart, f: Callable) -> void:
		pieces.append(p)
		for c in p.child_parts:
			f.call(c, f)
	walk.call(part, walk)
	for p in pieces:
		p.severed = true
		p.hp = 0.0
		p.weigh_as_left()
		# Dead flesh: lying still, it sleeps as the dead do (Match._at_rest), and whatever touches it
		# wakes it. (Kept awake, a leg off at the thigh with a body lying across its shin turned its
		# thigh to and fro on the knee for as long as it lay there, with nothing touching it.)
		p.can_sleep = true
		p.set_physics_process(true)
		p.collision_layer = VoxelPart.LAYER_DEBRIS
		p.collision_mask = VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE
	# The piece still overlaps the stump it came off: meeting its owner's body at once, the
	# solver flung it across the arena. It falls clear first, then it is a thing in the world.
	if is_inside_tree():
		_clear_of_body(pieces, 0)
	if part.joint:
		# It lets go of him at once: freed only at the frame's end, the joint held on through one
		# more step, and a limb a giant's blow struck off dragged his trunk after it at 15 m/s,
		# his head at 35.
		part.joint.node_a = NodePath()
		part.joint.node_b = NodePath()
		part.joint.queue_free()
		part.joint = null
	# (The skin the part it hung from drew on it, and the skin it drew on that part: gone with it.)
	FineBody.parted(part)
	# (Ordan: a robed wizard's leg leaves its share of his loose skirt behind, torn, not a block of robe: skirt_tears.)
	if not sever_rules.is_empty():
		for pc in pieces:
			var pn := String((pc as VoxelPart).part_name) if pc is VoxelPart else ""
			if pn.begins_with("thigh") or pn.begins_with("shin"):
				FineBody.skirt_tears(pc)
	if part.parent_part and not bloodless:
		# (It bleeds from the cut across what of the limb stays on him, if any: sever.)
		var at: Vector3 = part.get_meta("cut_face") if part.has_meta("cut_face") else part.parent_part.anchor_point(part)
		part.parent_part.stump = true
		part.parent_part.add_drip(at)
		part.parent_part.add_stream(at)
		part.parent_part.stump_t = 0.0
		# (A head that left with all it had, or pulped, leaves his neck an empty tube of clean skin; the blood from it soaks the flesh and the skin round the base of it: NECK_SOAK.)
		if part == head and get("kind") != "beast":
			part.parent_part.wound(at, NECK_SOAK * V * Sb, "blood", false)
		# (Ordan) His neck's stump on the trunk opens onto the flesh round the top of his spine, never a lid: _neck_stump.
		if part == head and not sever_rules.is_empty():
			_neck_stump(part.parent_part, part.pa)
	for side in arm:
		if pieces.has(arm[side].fore) and weapons[side]:
			release(side)
	if arm.has("L") and two_handed and pieces.has(arm[two_off()].fore):
		_off_hand_off_haft()
	res.severed.append(part)
	Physique.reshape(self, part)
	on_severed(part)

## The cut-off `pieces` pass through his body until they have fallen clear of it: each part of
## him they still overlap is checked again a little later (once a second after the first few
## seconds), and only once apart do the two knock against each other. (Made solid to him while
## still inside him, a piece was held there, caught in the trunk, and floated in his body as he
## moved: user. Made solid at last after a few seconds whether clear or not, a leg lying against
## the one he stood on was thrown out of it by the solver, and again each time his foot came
## down on it: it jumped about the arena on its own, user.)
func _clear_of_body(pieces: Array, tries: int) -> void:
	var me := weakref(self)   # (weak: he may be gone, a round over, before it runs)
	get_tree().create_timer(0.7 if tries == 0 else (0.3 if tries < 20 else 1.0), false, true).timeout.connect(func():
		var f = me.get_ref()
		if f == null:
			return
		var left := false
		for p in pieces:
			if not is_instance_valid(p):
				continue
			var pb := _world_box(p)
			for o in f.parts:
				if not is_instance_valid(o) or pieces.has(o) or not p.get_collision_exceptions().has(o):
					continue
				if not o.severed and pb.intersects(_world_box(o)):
					left = true
				else:
					p.remove_collision_exception_with(o)
		if left and f.is_inside_tree():
			f._clear_of_body(pieces, tries + 1))

## The box a part fills in the arena (its own box turned as it lies; a little inside its faces).
static func _world_box(p: VoxelPart) -> AABB:
	var t := p.global_transform
	var h: Vector3 = p.half_ext * 0.9
	var b := AABB(t.origin, Vector3.ZERO)
	for i in 8:
		b = b.expand(t * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	return b

## Every wound stops bleeding (the yard between bouts: a bout won is won, and nobody bleeds out
## there, user): no cut, artery or stump bleeds and a torn heart's count stops. The blood he lost
## stays lost, and the wounds stay for the physician.
func staunch() -> void:
	for p in parts:
		p.bleed = 0.0
		p.artery = 0.0
		if p.stump:
			p.stump_t = maxf(p.stump_t, 12.0)
	heart_t = -1.0
	dying = 0.0

## What losing a part means (a man dies without his head; a hydra has others).
func on_severed(part: VoxelPart) -> void:
	if part == head:
		die("decap")

signal voxels_lost(fighter: Fighter, part_index: int, indices: Array, voxels: Array)
## Cubes of an open break knocked off (VoxelPart.break_bone_out): where, and how far round it.
signal bone_bits_lost(fighter: Fighter, part_index: int, at: Vector3, rad: float)

func on_part_voxels_lost(part: VoxelPart, indices: Array, out: Array) -> void:
	if part == torso or part == head:
		_organ_lost(part, indices)
	voxels_lost.emit(self, parts.find(part), indices, out)

# ---------- Organs ----------
# What is inside (Anatomy): each organ as voxels of the torso or the head. What is lost of each
# decides what it does to him: a torn heart kills in seconds, the lungs take his breath, the
# liver bleeds hard, a cut spinal cord takes the legs (or the arms too, high up), the brain
# fells him. A hard blunt blow bruises what lies under it without breaking the skin.

var organ_total := {}     # organ id -> voxels it has
var organ_lost := {}      # organ id -> voxels lost
var organ_bruise := {}    # organ id -> 0..1 of harm done inside by blunt blows
var organs_hit: Array = []  # the organs the blow being dealt with reached (apply_hit's res)
var heart_t := -1.0       # seconds left to live once the heart is torn (-1: whole)
var cord_legs := 1.0      # how much the spinal cord still carries to the legs, 0..1
var cord_arms := 1.0      # and to the arms (cut above the shoulder blades)
var cord_torn := PackedInt32Array()   # the voxels of his spine torn out, in order (cord_mark)
var cord_spared := {}     # those of them that never count (cord_back)

func _count_organs() -> void:
	organ_total = {}
	# The guts' own voxels, for _check_belly (looked for there at the first wound to the trunk, a
	# dragon's ten thousand voxels were gone over in the middle of a blow).
	var guts := PackedInt32Array()
	for p in [torso, head]:
		for i in p.organ.size():
			var o: int = p.organ[i]
			if o != Anatomy.NONE:
				organ_total[o] = int(organ_total.get(o, 0)) + 1
				if o == Anatomy.GUTS and p == torso:
					guts.append(i)
	torso.set_meta("guts_idx", guts)
	_mark_beside_guts(guts)

## The trunk's voxels face to face with one of the guts' `guts` ("guts_beside", a byte a voxel): one of those gone is what bares them (_check_belly).
func _mark_beside_guts(guts: PackedInt32Array) -> void:
	var beside := PackedByteArray()
	beside.resize(torso.fx.size())
	var cm := torso.cell_map()
	var g := torso.grid
	for i in guts:
		for d: Vector3i in _NB:
			var x := torso.fx[i] + d.x
			var y := torso.fy[i] + d.y
			var z := torso.fz[i] + d.z
			if x < 0 or y < 0 or z < 0 or x >= g.x or y >= g.y or z >= g.z:
				continue
			var k := cm[(x * g.y + y) * g.z + z] - 1
			if k >= 0:
				beside[k] = 1
	torso.set_meta("guts_beside", beside)

## 0..1: how much of an organ is left whole (voxels and bruising both).
## Most of his head gone, or most of his brain: no man lives through that (he lay on the sand
## "alive" and the bout never ended). Short of it a split head rings him, blinds him, fells
## him; it does not end him: that takes blow after blow.
func _head_ruined() -> bool:
	if head.severed or get("kind") == "beast":   # a beast's heads are its own (beast.gd)
		return false
	return brain_lost() >= BRAIN_DEATH or head.integrity < HEAD_DEATH

const BRAIN_DEATH := 0.7   # the share of the brain torn away that kills
const HEAD_DEATH := 0.35   # the share of the head left that still lives
## What a hurt head costs him (user: head and brain damage must change how he works). A knock's ringing clears with the seconds; a brain torn or bruised does not: it leaves a floor under the ringing for the rest of
## the bout (BRAIN_FLOOR at the edge of death, in proportion before it). The ringing, from either, slows him (CONC_SLOW), weakens his arms (CONC_WEAK; ringing_weak), unsteadies him (balance and neck, as before) and
## makes a bot see a blow late and do less about it (Bot.see_time, Bot.dodge_chance); a player's view swims and closes in (Hud).
const BRAIN_FLOOR := 0.75
const CONC_SLOW := 0.3
const CONC_WEAK := 0.25
var brain_floor := 0.0   # the ringing that does not clear (_brain_changed)

## The ringing that is an injury, 0..1: the concussion over what wine floors it at (mods.drunk).
func ringing() -> float:
	return maxf(0.0, concussion - float(mods.drunk))

## How much of the strength of his arms a ringing head of this size leaves him, 0..1.
static func ringing_weak(ringing: float) -> float:
	return 1.0 - CONC_WEAK * ringing

## The brain torn or bruised has changed: the ringing it leaves for good, at least now (a beast's heads are its own, beast.gd).
func _brain_changed() -> void:
	if get("kind") == "beast":
		return
	brain_floor = minf(1.0, (1.0 - organ_health(Anatomy.BRAIN)) / BRAIN_DEATH) * BRAIN_FLOOR
	concussion = maxf(concussion, brain_floor)

## 0..1: how much of the brain is torn away (bruising rings him, it does not kill).
func brain_lost() -> float:
	var nb: int = organ_total.get(Anatomy.BRAIN, 0)
	return float(organ_lost.get(Anatomy.BRAIN, 0)) / float(nb) if nb > 0 else 0.0

func organ_health(id: int) -> float:
	var n: int = organ_total.get(id, 0)
	if n == 0:
		return 1.0
	return clampf(1.0 - float(organ_lost.get(id, 0)) / float(n) - float(organ_bruise.get(id, 0.0)), 0.0, 1.0)

## Both lungs together: how much breath he can still draw.
func lungs() -> float:
	# (organ_health of each lung, its own lines here: asked every step of every man.)
	var nr: int = organ_total.get(Anatomy.LUNG_R, 0)
	var nl: int = organ_total.get(Anatomy.LUNG_L, 0)
	var hr := 1.0 if nr == 0 else clampf(1.0 - float(organ_lost.get(Anatomy.LUNG_R, 0)) / float(nr) - float(organ_bruise.get(Anatomy.LUNG_R, 0.0)), 0.0, 1.0)
	var hl := 1.0 if nl == 0 else clampf(1.0 - float(organ_lost.get(Anatomy.LUNG_L, 0)) / float(nl) - float(organ_bruise.get(Anatomy.LUNG_L, 0.0)), 0.0, 1.0)
	return (hr + hl) * 0.5

## The voxels a man has of each organ that bleeds when it is torn (his lungs both together).
const MAN_ORGAN_VOXELS := {Anatomy.HEART: 27, Anatomy.LIVER: 90, Anatomy.STOMACH: 48, Anatomy.GUTS: 420}
const MAN_LUNG_VOXELS := 382

## What running out of the organs torn (`lost`: organ -> voxels) adds to the trunk's bleeding: so much
## to the voxel, as much as the same share of a man's would, however many more voxels a beast's heart
## is made of (a lion's is 150 to a man's 27, and half of it torn ran out five times the blood a man's
## did: the lion bled out in a second and a half, sooner than the man, whom a torn heart kills in
## three).
func _organ_bleed(lost: Dictionary) -> float:
	var out := 0.0
	for pair in [[Anatomy.HEART, 2.5], [Anatomy.LIVER, 0.7], [Anatomy.STOMACH, 0.3], [Anatomy.GUTS, 0.15]]:
		var o: int = pair[0]
		out += float(lost.get(o, 0)) * float(pair[1]) * minf(1.0, float(MAN_ORGAN_VOXELS[o]) / maxf(1.0, float(organ_total.get(o, 1))))
	var lungs_total: int = int(organ_total.get(Anatomy.LUNG_R, 0)) + int(organ_total.get(Anatomy.LUNG_L, 0))
	out += float(lost.get(Anatomy.LUNG_R, 0) + lost.get(Anatomy.LUNG_L, 0)) * 0.2 * minf(1.0, float(MAN_LUNG_VOXELS) / maxf(1.0, float(lungs_total)))
	return out

## (Ordan) Of the voxels a throw's blow would take, those it may: the nearest to where it struck, so many, and none of his heart or brain.
func _within_toll(part: VoxelPart, remove: Array, lp: Vector3, most: int) -> Array:
	var may := {}
	for i: int in remove:
		if part.organ.size() <= i or part.organ[i] != Anatomy.BRAIN and part.organ[i] != Anatomy.HEART:
			may[i] = true
	var out := may.keys()
	if out.size() > most:
		out.sort_custom(func(a: int, b: int) -> bool: return part.local_of(a).distance_squared_to(lp) < part.local_of(b).distance_squared_to(lp))
		out.resize(most)
	return out

func _organ_lost(part: VoxelPart, indices: Array) -> void:
	# (A many-headed beast's other heads have brains of their own: torn, they ring no bell in the
	# head it fights with, or in its body.)
	if part != head and part.def.get("head", false):
		return
	var lost := {}
	for i in indices:
		var o: int = part.organ[i]
		if o != Anatomy.NONE:
			lost[o] = int(lost.get(o, 0)) + 1
	if lost.is_empty():
		return
	for o in lost:
		organ_lost[o] = int(organ_lost.get(o, 0)) + lost[o]
		if not organs_hit.has(o):
			organs_hit.append(o)
	# What runs out of each (into the torso's bleeding), as much as was torn.
	var n_heart: int = lost.get(Anatomy.HEART, 0)
	var n_lung: int = lost.get(Anatomy.LUNG_R, 0) + lost.get(Anatomy.LUNG_L, 0)
	torso.bleed += _organ_bleed(lost)
	if n_heart > 0 and heart_t < 0.0 and organ_health(Anatomy.HEART) < 0.75:
		# A big beast's heart takes longer to stop than a man's.
		heart_t = (3.0 if organ_health(Anatomy.HEART) > 0.4 else 1.2) * clampf(torso.nominal_mass / 32.0, 1.0, 6.0)
	if n_lung > 0:
		stamina = minf(stamina, breath_cap())
	if lost.has(Anatomy.BRAIN):
		# As much as the share of it torn (by the voxel, a nick of the brain rang him senseless).
		concussion = minf(1.0, concussion + 2.0 * float(lost[Anatomy.BRAIN]) / maxf(1.0, float(organ_total.get(Anatomy.BRAIN, 1))))
		_brain_changed()
	if lost.has(Anatomy.SPINE):
		if part == torso:
			for i in indices:
				if part.organ[i] == Anatomy.SPINE:
					cord_torn.append(i)
		_read_cord()

## (Ordan) The spinal cord as it is now, for cord_back: what it carries to the legs and to the arms, and how many voxels of his
## spine are torn out.
func cord_mark() -> Vector3:
	return Vector3(cord_legs, cord_arms, cord_torn.size())

## What tore his spine since `mark` was a wound that may not take his legs (coming down from a special thing's throw, a falling
## ruin): the cord carries what it did, and the next wound in the same hole does not take them either.
func cord_back(mark: Vector3) -> void:
	# (All that is gone by now and was not told before: a strip of his back that still hangs on him is out of it, and told only as it drops.)
	var before := cord_torn.slice(0, int(mark.z))
	for i in torso.organ.size():
		if torso.organ[i] == Anatomy.SPINE and not torso.alive[i] and not before.has(i):
			cord_spared[i] = true
	cord_legs = mark.x
	cord_arms = mark.y

## Where the spinal cord is cut through: a level of the spine (its 2 x 2 voxels) with 3 of 4
## gone severs it there. Below the shoulder blades it takes the legs; above them the arms
## weaken as well. Nicked, it only weakens what is below.
func _read_cord() -> void:
	var levels := {}
	for i in torso.dead_voxels():
		if torso.organ[i] == Anatomy.SPINE and not cord_spared.has(i):
			levels[torso.fy[i]] = int(levels.get(torso.fy[i], 0)) + 1
	# (Ordan) A blade that meets the hole a spared blow left goes on from its floor, right through the spine beside it: there it
	# weakens what is below, as two voxels gone do, and never takes it (cord_back).
	var open := {}
	for i in cord_spared:
		for y in [-1, 0, 1]:
			open[torso.fy[i] + y] = true
	var legs := 1.0
	var arms := 1.0
	for y in levels:
		var gone: int = mini(levels[y], 2) if open.has(y) else levels[y]
		if gone >= 3:
			legs = 0.0
			if y >= 16:
				arms = minf(arms, 0.35)
		else:
			legs = minf(legs, 1.0 - 0.2 * gone)
	cord_legs = minf(cord_legs, legs)
	cord_arms = minf(cord_arms, arms)

## The top of his breath: torn lungs fill no further.
func breath_cap() -> float:
	return 100.0 * (0.3 + 0.7 * lungs()) * (1.0 - 0.06 * mini(5, ribs_broken)) * float(mods.get("wind", 1.0))

## A blast's shock through the trunk or the skull (Throwables.blast): every organ in it is
## bruised a little, the lungs worst (they burst), the brain rung like a bell.
func blast_shock(part: VoxelPart, J: float) -> void:
	if J < 6.0 or part.severed:
		return
	var k := minf(0.4, (J - 6.0) * 0.014) / sqrt(maxf(1.0, float(mods.toughness)))
	var seen := {}
	for i in part.organ.size():
		var o: int = part.organ[i]
		if o == Anatomy.NONE or Anatomy.is_bone(o) or seen.has(o) or not part.alive[i]:
			continue
		seen[o] = true
		var kk := k * (1.5 if o == Anatomy.LUNG_R or o == Anatomy.LUNG_L else 1.0)
		organ_bruise[o] = minf(0.9, float(organ_bruise.get(o, 0.0)) + kk)
		match o:
			Anatomy.LIVER, Anatomy.STOMACH, Anatomy.GUTS:
				torso.bleed += kk * 2.0
				pain = minf(1.0, pain + kk * 0.5)
			Anatomy.HEART:
				torso.bleed += kk * 2.0
			Anatomy.BRAIN:
				concussion = minf(1.0, concussion + kk)
				_brain_changed()
	if seen.has(Anatomy.LUNG_R) or seen.has(Anatomy.LUNG_L):
		stamina = minf(stamina, breath_cap())

## A hard blunt blow to the trunk or the head bruises the organ under it (no skin broken): a
## kicked liver bleeds inside, crushed ribs take the breath, a skull blow shakes the brain.
func _bruise_organs(part: VoxelPart, lp: Vector3, ld: Vector3, J: float) -> void:
	if J < 12.0:
		return
	var best: int = Anatomy.NONE
	var bd := INF
	var deep := lp + ld * part.half_ext.length() * 0.45
	# (Nearest first: a ball round the spot, wider while there is none in it, as far as one counts.)
	var lps := part.local_positions()
	var org := part.organ
	var most := part.half_ext.length() * 0.6
	var r := part.vf * part.part_scale * 3.0
	while best == Anatomy.NONE:
		for i in part.voxels_within(deep, minf(r, most * 1.001)):
			var o: int = org[i]
			if o == Anatomy.NONE or Anatomy.is_bone(o):
				continue
			var d := lps[i].distance_squared_to(deep)
			if d < bd:
				bd = d
				best = o
		if r > most:
			break
		r *= 2.0
	if best == Anatomy.NONE or bd > pow(part.half_ext.length() * 0.6, 2.0):
		return
	var k := minf(0.3, (J - 12.0) * 0.008) / float(mods.toughness)
	organ_bruise[best] = minf(0.9, float(organ_bruise.get(best, 0.0)) + k)
	if not organs_hit.has(best):
		organs_hit.append(best)
	match best:
		Anatomy.LIVER, Anatomy.STOMACH, Anatomy.GUTS:
			torso.bleed += k * 6.0
			pain = minf(1.0, pain + k)
		Anatomy.LUNG_R, Anatomy.LUNG_L:
			stamina = minf(stamina, breath_cap())
		Anatomy.HEART:
			torso.bleed += k * 3.0
		Anatomy.BRAIN:
			concussion = minf(1.0, concussion + k * 0.5)
			_brain_changed()

## The belly opened wide enough to let the guts out: they come out through the wound as a chain
## of their own voxels, hanging and swinging (GutRope; with gore reduced they are only lost). It
## bleeds hard, it hurts, it takes the breath. Once per body. A beast's belly the same.
signal guts_spilled(fighter: Fighter, groups: Array, at: Vector3, out: Vector3)
signal guts_pulled(fighter: Fighter, group: Array)
var guts_queue: Array = []        # the lengths still in the belly, nearest the wound first
var gut_rope: GutRope = null
const SPILL_EXPOSED := 24
var guts_out := false

const _NB := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

func _check_belly(res: Dictionary) -> void:
	if guts_out or torso.severed or not organ_total.has(Anatomy.GUTS):
		return
	var cm := torso.cell_map()
	var gx := torso.grid.x
	var gy := torso.grid.y
	var gz := torso.grid.z
	var exposed := []
	var out := Vector3.ZERO
	# (The guts' own voxels, not the whole trunk's, gone over after every blow: _count_organs.)
	if not torso.has_meta("guts_idx"):
		var gi := PackedInt32Array()
		for i in torso.organ.size():
			if torso.organ[i] == Anatomy.GUTS:
				gi.append(i)
		torso.set_meta("guts_idx", gi)
		_mark_beside_guts(gi)
	# (Too few of them bared, as after nearly every blow: seen from the voxels gone, and that is all.)
	var beside: PackedByteArray = torso.get_meta("guts_beside")
	var al := torso.alive
	var org := torso.organ
	var bared := {}
	for i in torso.dead_voxels():
		if beside[i] == 0:
			continue
		for d: Vector3i in _NB:
			var x := torso.fx[i] + d.x
			var y := torso.fy[i] + d.y
			var z := torso.fz[i] + d.z
			if x < 0 or y < 0 or z < 0 or x >= gx or y >= gy or z >= gz:
				continue
			var k := cm[(x * gy + y) * gz + z] - 1
			if k >= 0 and al[k] and org[k] == Anatomy.GUTS:
				bared[k] = true
	if bared.size() < maxi(SPILL_EXPOSED, int(organ_total.get(Anatomy.GUTS, 0) * 0.07)):
		return
	for i: int in torso.get_meta("guts_idx"):
		if not al[i]:
			continue
		var x: int = torso.fx[i]
		var y: int = torso.fy[i]
		var z: int = torso.fz[i]
		var open := false
		for d: Vector3i in _NB:
			var xx: int = x + d.x
			var yy: int = y + d.y
			var zz: int = z + d.z
			if xx < 0 or yy < 0 or zz < 0 or xx >= gx or yy >= gy or zz >= gz:
				continue
			var k := cm[(xx * gy + yy) * gz + zz]
			if k > 0 and al[k - 1] == 0:
				open = true
				out += Vector3(d)
		if open:
			exposed.append(i)
	# Bared over enough of them, and wide open (a long slash, not a deep stab's narrow hole).
	if exposed.size() < maxi(SPILL_EXPOSED, int(organ_total.get(Anatomy.GUTS, 0) * 0.07)):
		return
	var lo_c := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi_c := -lo_c
	for i in exposed:
		var c := Vector3i(torso.fx[i], torso.fy[i], torso.fz[i])
		lo_c = Vector3i(mini(lo_c.x, c.x), mini(lo_c.y, c.y), mini(lo_c.z, c.z))
		hi_c = Vector3i(maxi(hi_c.x, c.x), maxi(hi_c.y, c.y), maxi(hi_c.z, c.z))
	var span := hi_c - lo_c
	var ax := out.abs()
	var wide := maxi(span.y, span.z) if ax.x >= ax.y and ax.x >= ax.z else (maxi(span.x, span.z) if ax.y >= ax.z else maxi(span.x, span.y))
	if wide < 6:
		return
	guts_out = true
	var centre := Vector3.ZERO
	for i in exposed:
		centre += torso.local_of(i)
	centre /= float(exposed.size())
	var lout := out.normalized() if out.length_squared() > 1e-6 else Vector3(0, 0, 1)
	# The coils nearest the wound first, in links of a few voxels each.
	var guts := []
	for i: int in torso.get_meta("guts_idx"):   # (their numbers rise, as the trunk's own do)
		if al[i]:
			guts.append(i)
	var away := _far_from(torso, centre, guts)
	guts.sort_custom(func(a: int, b: int) -> bool: return away[a] < away[b])
	guts = guts.slice(0, GutRope.MAX_LINKS * GutRope.LINK_VOX)
	var groups := []
	for k in range(0, guts.size(), GutRope.LINK_VOX):
		groups.append(guts.slice(k, k + GutRope.LINK_VOX))
	# A first length comes out at once; the rest stays in until it is pulled out (pull_guts).
	guts_queue = groups.slice(GutRope.FIRST_LINKS)
	groups = groups.slice(0, GutRope.FIRST_LINKS)
	var flat := []
	for g in groups:
		flat += g
	_organ_lost(torso, flat)
	torso.bleed += 3.0
	pain = 1.0
	stamina = maxf(0.0, stamina - 30.0)
	stagger = minf(1.0, stagger + 0.5)
	res.spilled = true
	var at := torso.global_transform * (centre + lout * torso.vf * torso.part_scale * 2.0)
	var wout := (torso.global_transform.basis.orthonormalized() * lout).normalized()
	spill_guts(groups, at, wout)
	guts_spilled.emit(self, groups, at, wout)

## Takes the links out of the torso: a hanging chain with gore on, plainly gone without.
func spill_guts(groups: Array, at: Vector3, out: Vector3) -> void:
	guts_out = true
	if Anatomy.gore() == "full":
		gut_rope = GutRope.spill(self, groups, at, out)
		if gut_rope:
			return
	var flat := []
	for g in groups:
		flat += g
	torso.remove_voxels(flat, true, false)

## The chain hanging out of him pulled taut (GutRope): another length slides out of the wound.
func pull_guts() -> void:
	if guts_queue.is_empty():
		return
	var g: Array = guts_queue.pop_front()
	_organ_lost(torso, g)
	torso.bleed += 0.4
	pain = minf(1.0, pain + 0.15)
	if gut_rope and is_instance_valid(gut_rope):
		gut_rope.pull(g)
	else:
		torso.remove_voxels(g, true, false)
	guts_pulled.emit(self, g)

## Every tick (the host): the heart's last seconds, a brain too broken to go on.
func _organs_tick(dt: float) -> void:
	if state == "dead":
		return
	if heart_t >= 0.0:
		heart_t -= dt
		if heart_t <= 0.0:
			die("heart")
			return
	# (A many-headed monster lives on without one of its heads' brains.)
	var many: bool = get("sp") is Dictionary and get("sp").get("multiHead", false)
	if brain_lost() >= BRAIN_DEATH and not many:
		die("brain")

# ---------- Bones ----------
# The skeleton (the limbs' bones from body.json, the trunk's and the skull from Anatomy): a blade
# too weak to chop bone stops at it, and hard blunt blows break bones: a limb hangs loose at its
# joint (an open break shows the bone), cracked ribs take the breath, a cracked skull makes every
# blow to the head ring worse, a broken pelvis half takes the legs.

const BONE_BITE := 16.0   # a blow's bite (impulse x keenness) that chops clean through bone
var ribs_broken := 0
var skull_cracked := false
var skull_fracture := 0   # 0 whole, 1 cracked, 2 driven in (depressed); never open (only a limb breaks open)
var pelvis_f := 1.0

## Of the voxels a cut or a stab would take, bone gives way only as far as the blow is strong:
## a blow at BONE_BITE chops all the bone in its way; a weaker one a share of it (the nearest
## first, a light one barely notches it), and nothing beyond the last bone it got through.
## A giant of myth fought as a foe (the Cyclops, the Minotaur, a troll, the Titan: a man far bigger
## than a man), not a gladiator: he comes apart more under a blade than a gladiator does (user:
## the foes, the monsters and the beasts a little easier to take apart; not the gladiators).
const GIANT_CHUNK := 1.3
func giant_foe() -> bool:
	return not (self is Beast) and S >= 1.4

## How thick his bones are to a blade: a man's and a giant gladiator's as he is big (what breaks
## a man's thigh only bruises a giant's); a beast's or a giant foe's no thicker than a big man's
## and a half (user: the hydra's heads and the elephant's tusks could not be cut at all; every
## limb of a foe should come off, from any side).
func _bone_s() -> float:
	return minf(S, 1.8) if (self is Beast or giant_foe()) else S

func _stop_at_bone(part: VoxelPart, remove: Array, lp: Vector3, ld: Vector3, bite: float, res: Dictionary, weak := false) -> Array:
	var bones := []
	var lps := part.local_positions()
	var bn := part.bone
	for i in remove:
		if bn[i]:
			bones.append([(lps[i] - lp).dot(ld), i])
	if bones.is_empty():
		return remove
	res.bone = true
	var bs := _bone_s()
	var f := clampf((bite / (BONE_BITE * bs) - 0.2) / 0.8, 0.0, 1.0)
	if f >= 1.0:
		return remove
	bones.sort_custom(func(x, y): return x[0] < y[0])
	var n := maxi(1 if bite >= BONE_BITE * bs * 0.12 else 0, ceili(bones.size() * f))
	# (A weak touch notches a bone only so far, SAW_NOTCH of its voxels in all: held against an arm again and again it does not saw the bone through.)
	if weak:
		var lost := 0
		for k in part.dead_voxels():
			if bn[k]:
				lost += 1
		n = mini(n, maxi(0, SAW_NOTCH - lost))
	# How deep the blow gets: through the bones it chops, up to the first one it does not.
	var stop: float = bones[n][0] if n < bones.size() else INF
	var out := []
	for i in remove:
		var a := (lps[i] - lp).dot(ld)
		if bn[i]:
			if a < stop or (n > 0 and a <= bones[n - 1][0]):
				out.append(i)
		elif a < stop:
			out.append(i)
	return out

## Whether this part's bone can break out through the skin: an arm's or a leg's (user: open
## fractures in the legs and the arms, nowhere else). The skull, the ribs and the pelvis, a beast's
## neck, tail or wings break under the skin at worst.
func can_break_open(part: VoxelPart) -> bool:
	for side in arm:
		if part == arm[side].upper or part == arm[side].fore:
			return true
	var n := String(part.part_name)
	if n.begins_with("thigh") or n.begins_with("shin"):
		return true
	return bool(part.def.get("leg", false))

## A limb's bone gives under a blow, as badly as the blow was hard (VoxelPart.fracture): a crack
## (1: it holds, at a little over half its use, and hurts), broken through under the skin (2:
## closed) or broken through and out of it (3: open, the bone showing). Broken through, the two
## ends are held together by the muscle round them only: the limb is no use, it is not driven,
## it flops (its joint gives every way the broken bone lets it), and it is drawn bent where it
## broke. It still knocks against the rest of him: a body never passes through itself.
## `level` -1: by the blow alone (a giant's bones as much thicker as he is bigger).
func _fracture(part: VoxelPart, lp: Vector3, J: float, res: Dictionary, level := -1, ld := Vector3.ZERO) -> void:
	var big := maxf(1.0, S)
	var by_blow := level < 0
	if level < 0:
		level = 3 if _opens(part, J) else (2 if J >= BREAK_J * big or part.fracture >= 1 else 1)
	# A player's arm (and a giant's limb, by the blow alone): a sound bone only cracks, a cracked one is not broken through in the same flurry.
	if level >= 2 and (sturdy_arm(part) or (by_blow and sturdy_giant_limb(part))):
		if part.fracture == 0:
			level = 1
		elif Engine.get_physics_frames() - int(part.get_meta("crack_f", -1000000)) < int((ARM_CRACK_GRACE if sturdy_arm(part) else giant_crack_grace) * Engine.physics_ticks_per_second):
			return
		elif not sturdy_arm(part):
			# A giant's cracked bone gives way only under GIANT_BREAK_BLOWS separate blows after the crack, each a flurry of its own.
			var n := int(part.get_meta("crack_blows", 0)) + 1
			part.set_meta("crack_blows", n)
			if n < GIANT_BREAK_BLOWS:
				part.set_meta("crack_f", Engine.get_physics_frames())
				return
	# Out through the skin only in an arm or a leg (user): anywhere else broken through at worst.
	if level >= 3 and not can_break_open(part):
		level = 2
	# (And what is hard through and through only cracks: a beast's horn, its tusk. Beast.is_hard.)
	if level >= 2 and is_hard(part):
		level = 1
	if level <= part.fracture:
		return
	var was := part.fracture
	part.fracture = level
	res.bone = true
	pain = minf(1.0, pain + (0.12 if level == 1 else 0.35))
	if level == 1:
		res.cracked = part
		part.set_meta("crack_f", Engine.get_physics_frames())
		part.wound(lp, minf(0.1, 0.05 + J * 0.0015) * Sb, "bruise")
		return
	res.fractured = part
	part.fractured = true
	part.bleed += 0.5
	part.wound(lp, minf(0.16, 0.08 + J * 0.002) * Sb, "bruise")
	if was < 2:
		_set_broken(part, lp, level, ld, J)
	elif level == 3 and not part.kink.is_empty():
		# Broken already, now driven out: the very hard blow forces the broken ends further apart,
		# bent further at the same break and the same way.
		var at := Vector3.ZERO
		at[int(part.kink[0])] = float(part.kink[1])
		var bend := clampf(KINK[3] * (0.6 + 0.6 * J / (OPEN_J * maxf(1.0, S))), 0.2, 0.9)
		part.set_kink(at, maxf(float(part.kink[5]), bend), int(part.kink[4]))
	if level == 3:
		_open_break(part, lp)
	# A broken arm cannot hold on: what was in its hand falls, and an off hand on a two-handed
	# haft lets go of it.
	for side in ["L", "R"]:
		if not arm.has(side):
			continue   # (a beast's legs are not arms)
		if part == arm[side].upper or part == arm[side].fore:
			if side == two_off() and two_handed:
				_off_hand_off_haft()
			elif weapons[side] and not grip_when_broken:
				release(side)

## How much of the width of a limb's bone a thin cut across it has to take to be through it
## (_edge_on_bone).
const BLADE_THROUGH := 0.8
## An edge on a limb's bone: a notch in it cracks it (it works, less well), and a chop through much
## of it (or into one already cracked) breaks it, the limb of no use after (user). Never out
## through the skin: a blade that cuts through a bone has broken it, not driven its ends out (an
## open break takes blunt blows, _opens). A blade stopped by the bone at a hard blow cracks it all
## the same.
## `across`: the normal of the plane a blade's own cut (as thin as its blade, Fighter.apply_hit "blade")
## makes in the part: where that runs across the limb the bone is through when the cut has taken
## BLADE_THROUGH of its width there (VoxelPart.bone_across), however small a share of the whole bone
## that is, and a graze of its edge is no break; along the limb, or zero (a cut a paw's breadth wide),
## the share of the whole bone it took decides, as it always did.
func _edge_on_bone(part: VoxelPart, remove: Array, lp: Vector3, ld: Vector3, J: float, res: Dictionary, across := Vector3.ZERO) -> void:
	if part == torso or part == head or part.fractured:
		return
	var cut := 0
	var bn := part.bone
	for i in remove:
		if bn[i]:
			cut += 1
	var all := bn.size() - bn.count(0)   # (its living bone: all it was built with, less what is gone)
	for i in part.dead_voxels():
		if bn[i]:
			all -= 1
	if all == 0:
		return
	var q := float(cut) / float(all)
	if across != Vector3.ZERO:
		var width_b := part.bone_across(across)
		if width_b > 0.0:
			q = 0.3 * float(cut) / maxf(1.0, BLADE_THROUGH * width_b)   # (0.3: clean through, as the whole bone's share)
	var big := maxf(1.0, S)
	# Chopped through most of it, or a deep notch (a smaller one in a bone already cracked): broken
	# through, under the skin.
	if q >= 0.3 or (part.fracture == 1 and q >= (ARM_CRACK_CUT if sturdy_arm(part) else 0.12)):
		_fracture(part, lp, J, res, 2, ld)
	elif cut >= 2 or (res.get("bone", false) and J > 18.0 * big):   # (a notch, not a single grain of it)
		_fracture(part, lp, J, res, 1, ld)

## Blows that break bone (a man's, x his size): a blunt blow past BREAK_J breaks it through
## rather than cracking it, past OPEN_J (and after many, _opens) out through the skin.
const BREAK_J := 24.0
const OPEN_J := 60.0
## A player's arm (user: his hands broke far too easily, from one blow, and he was left with nothing
## to fight with): a sound arm bone only cracks from a single blow, however hard and by whatever it
## came (a crack: the arm works at three quarters and hurts), and it breaks through only under a
## second, separate blow: not one in the same flurry (ARM_CRACK_GRACE s after the crack), and a
## blade must cut ARM_CRACK_CUT of the cracked bone to break it (a nick no longer does). The rest
## (bots, beasts, a player at Extreme) as they were. A hairline crack mends between bouts.
const ARM_CRACK_GRACE := 2.5
const ARM_CRACK_CUT := 0.25
## A giant's limb bone (sturdy_giant_limb): how long after the crack a blow may break it through (s), the knob of how many blows a giant's legs take (alternate shins, a hammer's blow at J 55, the
## troll and the titan): 1.5 s, down at the 4th blow a second apart and at the 5th or 6th 0.6 s apart (it was the 2nd); 2.5 s, the 5th or 6th and the 7th or 8th.
static var giant_crack_grace := 1.5
## And how many such blows after the crack break it through (user: the giants still went down too easily from blows to the legs: four hammer blows, two to each leg, felled any
## of them; three now, eight blows to put him on the sand).
const GIANT_BREAK_BLOWS := 3
## An open break, as it happens (user): a bone broken out through the skin is the work of many
## blunt blows on the one limb (OPEN_AFTER of them at least, each past BLOW_COUNTS_J: the bone
## cracked, then broken under them), ended by a very hard one (OPEN_J) that drives the broken
## ends out through the flesh. One crushing blow on a sound limb breaks it under the skin; a
## broken limb beaten on with fair blows stays shut until one of them is that hard; a blade
## never breaks one open. Giants' bones are as much thicker as they are bigger.
const OPEN_AFTER := 6
const BLOW_COUNTS_J := 10.0

## A blast's work on the plates of `part` (apply_hit): `at_b` where it went off, in the part's own
## frame; `power` and `radius` the blast's own (Throwables.blast), `crater` how far it blows what
## is right against it away. A plate turned to it takes the blast's force where it sits, one turned
## away a quarter of it; worn through (plate_wear), it is blown off. (A few of them fly as pieces,
## BLAST_PLATES_FLY a part; the rest are gone in the blast: dozens of pieces at once were a stall.)
const BLAST_PLATE_WEAR := 1.4
const BLAST_PLATES_FLY := 6
func _blast_plates(part: VoxelPart, at_b: Vector3, power: float, radius: float, crater: float, res: Dictionary) -> void:
	var gone := 0
	var basis := part.global_transform.basis
	_tuck_hold += 1
	for ad in part.get_meta("armor", []):
		var thr := plate_wear(ad.mat)
		if not ad.has("wear"):
			ad.wear = PackedFloat32Array()
			ad.wear.resize(ad.cells.size())
		for i in ad.pts.size():
			if not ad.on[i]:
				continue
			var pt: Vector3 = ad.pts[i]
			var to_b: Vector3 = at_b - pt
			var d_w := (basis * to_b).length()   # (in the world's metres)
			if d_w >= radius:
				continue
			var facing := 1.0
			if pt.length_squared() > 1e-8 and to_b.length_squared() > 1e-8:
				facing = clampf(pt.normalized().dot(to_b.normalized()), 0.0, 1.0)
			var f := pow(1.0 - d_w / radius, 1.5) * (0.25 + 0.75 * facing)
			ad.wear[i] += power * f * BLAST_PLATE_WEAR
			var limit := _tanned_wear(ad,i,thr) if ad.has("tanned_cells") or ad.has("plumb_cells") else thr
			if d_w < crater or ad.wear[i] >= limit:
				_knock_plate(part, ad, i, (basis * -to_b).normalized(), power * f, gone < BLAST_PLATES_FLY)
				gone += 1
	_tuck_end()
	if gone > 0:
		res.armor_hit = int(res.get("armor_hit", 0)) + gone

## Whether a blunt blow of `J` on `part` breaks it out through the skin (see OPEN_AFTER).
func _opens(part: VoxelPart, J: float) -> bool:
	return J >= OPEN_J * maxf(1.0, S) and _battered(part)

## Whether `part` has taken the many blunt blows an open break needs (this one counted).
func _battered(part: VoxelPart) -> bool:
	return int(part.get_meta("blunt_blows", 0)) >= OPEN_AFTER
## How far a broken bone is drawn bent (radians): broken under the skin, and out through it.
const KINK := [0.0, 0.0, 0.35, 0.55]

## The bone broken through: the joint above it gives (the two ends of the bone held by muscle,
## not by each other) and the part is drawn bent at the break, its far end pushed the way the
## blow went. An elbow held straight or bent for a swing is let go first.
## Bound up and set (the endless arena's Bind your wounds, user: it healed nothing, not his
## breaks, nothing): every bone set and straight again, its joint as it was before it broke; the
## skull, the ribs and the pelvis whole; every part as sound as it was, the bleeding stopped,
## his blood and his breath back, his head clear; the fire and the poison on him put out. What
## was cut off stays off, and the scars stay.
func bind_wounds() -> void:
	blood = 100.0
	stamina = 100.0
	stagger = 0.0
	concussion = brain_floor   # (a torn brain stays torn)
	pain = 0.0
	daze_t = 0.0
	limp = false
	slow_timer = 0.0
	slow_factor = 1.0
	skull_fracture = 0
	skull_cracked = false
	ribs_broken = 0
	pelvis_f = 1.0
	for p in parts:
		p.bleed = 0.0
		p.artery = 0.0
		if p.severed or p.missing:
			continue
		p.hp = 100.0
		p.spots = []
		if p.has_meta(&"wind_cut"):
			p.remove_meta(&"wind_cut")
		p.set_flames(false)
		p.set_poison(false)
		p.frozen_until = 0.0
		if p.fracture > 0 or p.fractured:
			_unbreak(p)

## A broken bone set: straight, whole, its joint and its swing as they were before it broke.
func _unbreak(part: VoxelPart) -> void:
	part.fracture = 0
	part.remove_meta("crack_blows")
	part.fractured = false
	part.set_kink(Vector3.ZERO, 0.0, 0)
	var j = part.joint
	if j is Generic6DOFJoint3D and part.has_meta("whole_limits"):
		var lim: Array = part.get_meta("whole_limits")
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, float(lim[0]))
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, float(lim[1]))
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, float(lim[2]))
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, float(lim[3]))
		part.remove_meta("whole_limits")
	if part.has_meta("whole_damp"):
		part.angular_damp = float(part.get_meta("whole_damp"))
		part.remove_meta("whole_damp")
	part.remove_meta("blunt_blows")
	part.remove_meta("break_range")

func _set_broken(part: VoxelPart, lp: Vector3, level: int, ld := Vector3.ZERO, J := 0.0) -> void:
	for side in ["L", "R"]:
		if arm.has(side) and (part == arm[side].upper or part == arm[side].fore):
			_lock_elbow_straight(side, false)
			_hold_elbow(side, 0.0, false, 0.0)
	var j = part.joint
	if j is Generic6DOFJoint3D:
		# (As it was whole, kept for when the bone is set again: bind_wounds.)
		if not part.has_meta("whole_limits"):
			part.set_meta("whole_limits", [j.get_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT), j.get_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT), j.get_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT), j.get_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT)])
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, j.get_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT) - 0.6)
		j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, j.get_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT) + 0.6)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, j.get_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT) - 0.8)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, j.get_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT) + 0.8)
	# Rubbery, not loose as a rope: the muscle round the break damps how it swings.
	if not part.has_meta("whole_damp"):
		part.set_meta("whole_damp", part.angular_damp)
	part.angular_damp = maxf(part.angular_damp, 2.5)
	# Bent at the very spot the blow fell along the limb, the far end driven the way the blow went
	# (any way round the bone it came from), and the harder it was the further.
	var big := maxf(1.0, S)
	var bend: float = KINK[level] if J <= 0.0 else clampf(KINK[level] * (0.6 + 0.6 * J / (OPEN_J * big)), 0.2, 0.9)
	part.set_kink(lp, bend, part.kink_code(lp, ld, bend))
	# The break shows through the skin: bruised dark all round it, darkest on the outside of the
	# bend, where the broken ends press out.
	var ex := part.break_exit()
	if not ex.is_empty():
		var ax: int = part.kink[0]
		var r := maxf(part.half_ext[(ax + 1) % 3], part.half_ext[(ax + 2) % 3])
		part.wound(ex[0], r * 1.7, "bruise")
		part.wound((ex[0] as Vector3) + (ex[1] as Vector3) * r, r * 1.1, "bruise")

## The skin and flesh between the broken bone and where the blow landed burst open: the bone shows.
func _open_break(part: VoxelPart, lp: Vector3) -> void:
	# Bent through: it comes out at the break, on the outside of the bend (VoxelPart.break_exit),
	# not wherever the blow happened to land.
	var ex := part.break_exit()
	if not ex.is_empty():
		var ac := part._across()
		var outw: Vector3 = ((ex[1] as Vector3) + (ac[2] as Vector3) * 0.45).normalized()
		var tt := INF
		for k in 3:
			if absf(outw[k]) > 1e-4:
				tt = minf(tt, ((part.half_ext[k] if outw[k] > 0.0 else -part.half_ext[k]) - (ex[0] as Vector3)[k]) / outw[k])
		if tt < INF:
			lp = (ex[0] as Vector3) + outw * tt
	var b := -1
	var bd := INF
	var lps := part.local_positions()
	for i in part.fx.size():
		if part.alive[i] and part.bone[i]:
			var d := lps[i].distance_squared_to(lp)
			if d < bd:
				bd = d
				b = i
	if b < 0:
		return
	var from := part.local_of(b)
	var surf := lp.clamp(-part.half_ext, part.half_ext)
	var r := part.vf * part.part_scale * 1.3
	var gone := []
	for i in part.fx.size():
		if not part.alive[i] or part.bone[i]:
			continue
		var q := part.local_of(i)
		var seg := surf - from
		var t := clampf((q - from).dot(seg) / maxf(1e-6, seg.length_squared()), 0.0, 1.0)
		if q.distance_to(from + seg * t) < r:
			gone.append(i)
	if not gone.is_empty():
		part.remove_voxels(gone)
		part.bleed += 1.5
	# (Open whether or not the blows had already torn the flesh away over it.)
	part.set_meta("open_break", true)
	# The torn skin round it is red with blood.
	part.wound(surf, part.vf * part.part_scale * 3.0, "blood")
	part.bleed += 0.5
	if part != head:
		part.show_bone(from, surf - from)

## A rib broken (by a club, or cut into by a blade): the breath shortens; broken in, its end goes
## into the lung under it. Never out through the skin (only an arm or a leg breaks open: user).
func _break_rib(lp: Vector3, J: float, res: Dictionary) -> void:
	var tough := float(mods.toughness)
	ribs_broken += 2 if J > 32.0 else 1
	res.broke = "ribs"
	res.bone = true
	pain = minf(1.0, pain + 0.25)
	if (J > 36.0 * tough or ribs_broken >= 4) and randf() < 0.6:
		var lung := Anatomy.LUNG_R if lp.x < 0.0 else Anatomy.LUNG_L
		organ_bruise[lung] = minf(0.9, float(organ_bruise.get(lung, 0.0)) + 0.35)
		if not organs_hit.has(lung):
			organs_hit.append(lung)
		torso.bleed += 1.5
		res.broke = "ribs into the lung"
	stamina = minf(stamina, breath_cap())

## Hard blunt blows to the trunk crack ribs (high) or the pelvis (low); to the head, the skull.
func _break_trunk_bones(part: VoxelPart, lp: Vector3, J: float, heavy: float, res: Dictionary) -> void:
	var tough := float(mods.toughness)
	# (A giant's or a beast's bones are as much thicker as it is bigger, its skull and its ribs
	# as its limbs': a blow that cracks a man's skull only rings a bull's. A man's as they were.)
	var big := maxf(1.0, S)
	if part == head:
		# A crack first; a blow hard enough (or onto a skull already cracked) drives a piece of
		# it in (depressed: the brain under it struck). Never out through the scalp: only an arm
		# or a leg breaks open (user).
		if skull_fracture < 3 and J > 20.0 * big and randf() < (J - 18.0 * big) * 0.05 * (1.0 + heavy) / (tough * big) * (1.6 if skull_cracked else 1.0):
			var lv := 2 if J >= 34.0 * tough * big or skull_cracked else 1
			if lv > skull_fracture:
				skull_fracture = lv
				skull_cracked = true
				res.broke = "skull"
				res.bone = true
				concussion = minf(1.0, concussion + [0.0, 0.2, 0.4, 0.5][lv])
				pain = minf(1.0, pain + 0.2 * lv)
				if lv >= 2:
					organ_bruise[Anatomy.BRAIN] = minf(0.9, float(organ_bruise.get(Anatomy.BRAIN, 0.0)) + 0.15 * (lv - 1))
		return
	var hy := part.half_ext.y
	if lp.y > -hy * 0.05 and J > 18.0 * big and randf() < (J - 16.0 * big) * 0.05 * (1.0 + heavy) / (tough * big):
		_break_rib(lp, J / big, res)
	elif lp.y < -hy * 0.6 and pelvis_f > 0.5 and J > 24.0 * big and randf() < (J - 22.0 * big) * 0.04 * (1.0 + heavy) / (tough * big):
		pelvis_f = 0.5
		res.broke = "pelvis"
		pain = minf(1.0, pain + 0.4)

## Freezes every body: a guest only draws what the host simulates.
func make_puppet() -> void:
	for p in parts:
		p.freeze = true
		p.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	for w in weapons.values():
		if w:
			w.freeze = true
			w.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC

# ---------- Network ----------

## Positions and rotations of every part, for guests to draw.
## Every part's place, seven floats each (position, rotation): a third of the bytes the nested
## arrays took, so the host can send it more often.
func snapshot() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(parts.size() * 7)
	var i := 0
	for p in parts:
		var t: Transform3D = p.global_transform
		var q := t.basis.get_rotation_quaternion()
		out[i] = t.origin.x
		out[i + 1] = t.origin.y
		out[i + 2] = t.origin.z
		out[i + 3] = q.x
		out[i + 4] = q.y
		out[i + 5] = q.z
		out[i + 6] = q.w
		i += 7
	return out

func apply_snapshot(s) -> void:
	if s is PackedFloat32Array:
		for i in mini(s.size() / 7, parts.size()):
			var o := i * 7
			parts[i].global_transform = Transform3D(Basis(Quaternion(s[o + 3], s[o + 4], s[o + 5], s[o + 6]).normalized()), Vector3(s[o], s[o + 1], s[o + 2]))
		return
	for i in mini(s.size(), parts.size()):
		var a: Array = s[i]
		parts[i].global_transform = Transform3D(Basis(Quaternion(a[3], a[4], a[5], a[6])), Vector3(a[0], a[1], a[2]))

func status() -> Dictionary:
	return {"blood": snappedf(blood, 0.1), "stamina": snappedf(stamina, 0.1), "state": state, "hp": parts.map(func(p): return snappedf(p.hp, 0.1))}

## The same on the wire: [blood, stamina, state, hp of each part], a fraction of the bytes.
func status_packed() -> Array:
	var hp := PackedFloat32Array()
	hp.resize(parts.size())
	for i in parts.size():
		hp[i] = parts[i].hp
	# Broken bones, three bytes a part: how badly, and where and which way it is drawn bent.
	# (Nothing but a 0 while no bone is broken: most rows, most of the time.)
	var any := false
	for p in parts:
		any = any or p.fracture > 0
	if not any:
		return [snappedf(blood, 0.1), snappedf(stamina, 0.1), state, hp, snappedf(dying, 0.1), _held_bits(), 0]
	var fb := PackedByteArray()
	fb.resize(parts.size() * 3)
	for i in parts.size():
		var p: VoxelPart = parts[i]
		fb[i * 3] = p.fracture
		if not p.kink.is_empty():
			var ax: int = p.kink[0]
			fb[i * 3] = p.fracture | (clampi(roundi(float(p.kink[5]) / 1.4 * 63.0), 1, 63) << 2)
			fb[i * 3 + 1] = int(p.kink[4]) & 255
			fb[i * 3 + 2] = clampi(roundi((float(p.kink[1]) / maxf(1e-4, p.half_ext[ax]) * 0.5 + 0.5) * 255.0), 0, 255)
	return [snappedf(blood, 0.1), snappedf(stamina, 0.1), state, hp, snappedf(dying, 0.1), _held_bits(), fb]

## What he holds, in a number for the wire: bit 0 both hands on one haft, bit 1 it is the left hand's,
## the bits above the number of the special arrow picked for his bow (Throwables.ARROW_IDS).
func _held_bits() -> int:
	return (1 if two_handed else 0) + (2 if two_side == "L" else 0) + (maxi(0, Throwables.ARROW_IDS.find(arrow_pick)) << 2) + (UNTOUCHABLE_BIT if untouchable else 0)

## (The bit above the arrow's number: a man at a yard stall.)
const UNTOUCHABLE_BIT := 256

func apply_status(s) -> void:
	if s is Array:
		if s.size() < 4:
			return
		blood = maxf(0.0, float(s[0]))
		stamina = maxf(0.0, float(s[1]))
		if ["stand", "down", "dead", "rising"].has(String(s[2])):
			state = String(s[2])
		var ph = s[3]
		if ph is PackedFloat32Array:
			for i in mini(ph.size(), parts.size()):
				parts[i].hp = ph[i]
		if s.size() > 4:
			dying = maxf(0.0, float(s[4]))
		if s.size() > 5:
			net_two_handed = (int(s[5]) & 1) == 1
			net_two_side = "L" if (int(s[5]) & 2) != 0 else "R"
			arrow_pick = String(Throwables.ARROW_IDS[clampi((int(s[5]) >> 2) & 63, 0, Throwables.ARROW_IDS.size() - 1)])
			untouchable = (int(s[5]) & UNTOUCHABLE_BIT) != 0
		if s.size() > 6 and s[6] is PackedByteArray and (s[6] as PackedByteArray).size() == parts.size() * 3:
			var fb: PackedByteArray = s[6]
			for i in parts.size():
				var p: VoxelPart = parts[i]
				var lv := fb[i * 3] & 3
				var bq := fb[i * 3] >> 2
				if lv == p.fracture:
					continue
				p.fracture = lv
				p.fractured = lv >= 2
				var ax: int = p._root_axis()[0]
				var at := Vector3.ZERO
				at[ax] = (float(fb[i * 3 + 2]) / 255.0 - 0.5) * 2.0 * p.half_ext[ax]
				p.set_kink(at, (float(bq) / 63.0 * 1.4) if bq > 0 and lv >= 2 else KINK[lv], fb[i * 3 + 1])
				if lv == 3 and can_break_open(p):
					p.set_meta("open_break", true)
					p.show_bone(at)
		return
	blood = s.get("blood", blood)
	stamina = s.get("stamina", stamina)
	state = s.get("state", state)
	var hps: Array = s.get("hp", [])
	for i in mini(hps.size(), parts.size()):
		parts[i].hp = hps[i]

## How far from death he is, 0..1 (the enemy's health plate): whatever ends him soonest, of the
## head, the torso, the blood running out, the brain (BRAIN_DEATH of it torn is death) and a torn
## heart's last seconds. The plate read the head, the torso and the blood only, and a man went
## down for good with a third of it left on it (user: the bar is not accurate). Out of the fight
## (out cold, down for good) he is not dead: the plate still shows what is left of his life, and
## says he is out (it read nought, and a man on nought lay there alive taking blow after blow:
## user). Nought is dead.
func vitality() -> float:
	if not alive:
		return 0.0
	return clampf(minf(minf(minf(part_life(head), part_life(torso)), blood) / 100.0, organ_vitality()), 0.0, 1.0)

## What is left of a part's life, 0..100: its hp, and what is left of it above the share of it
## that it dies at (the torso under 40% of itself, the head under HEAD_DEATH: apply_hit sets its
## hp to nought then, and the plate showed half of a Cerberus's life up to the blow it died of,
## user: the bar is not accurate).
func part_life(p: VoxelPart) -> float:
	if p == null or p.severed:
		return 0.0
	var at := HEAD_DEATH if p == head else 0.4
	return minf(p.hp, 100.0 * clampf((p.integrity - at) / (1.0 - at), 0.0, 1.0))

## The organs' share of it: the brain torn toward BRAIN_DEATH, a torn heart's seconds running out.
func organ_vitality(brain := true) -> float:
	var v := 1.0 - brain_lost() / BRAIN_DEATH if brain else 1.0
	if heart_t >= 0.0:
		v = minf(v, 0.2 * minf(1.0, heart_t / 3.0))
	return v

func total_hp() -> float:
	var t := 0.0
	for p in parts:
		t += p.hp
	return t
