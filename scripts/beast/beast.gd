class_name Beast
extends Fighter
## A voxel animal or monster (beast.js): a stiff body held at its height by a spring and
## steered by setting its spin, legs on motorised hips and knees that trot, a biting head (or
## several), horns, tails and wings bolted on. Every part can be chipped and cut off. Behaviour
## by species: hunters stalk, crouch and pounce; chargers paw the ground and run you down; the
## bear hugs; the goat wanders; elephants walk their circle and stomp.

const JAW_T := 0.55
const ROLL_SPIN := 7.5   # a crocodile's death roll, rad/s (slowed by the man fighting it)
const PRY_RATE := 1.7    # how fast pulling away prises its jaws open (1 is free)
# A crocodile's roll (user: it went into its death roll whenever it wanted and took a limb every
# time): a bite on a limb starts one only now and then, and not again for a while after one; and
# pulling away prises the jaws open sooner (PRY_RATE, was 1.1), before the limb is twisted off.
const ROLL_CHANCE := 0.4     # of the bites that land on a limb, those that start a roll
const ROLL_COOL := 12.0      # (s) after one roll before the next
# And what a roll does (user: it wrecked his arms far too easily): each wrench of it is a bite,
# pulled (ROLL_WRENCH of a bite's worst on a limb), and only a limb already torn up as the jaws
# closed on it (under ROLL_TEAR of its hundred) is rolled until it is twisted off; a sound one is
# wrenched three times (it is left torn up, weak, still his) and let go.
const ROLL_WRENCH := 0.4
const ROLL_TEAR := 60.0
## A bite pulled (Combat: the most it does at once comes down with it, as a giant's blow's does).
## A crocodile's: its head stands as high as a man's hands and it is all of it he can strike, so
## his sword arm is in its jaws' way bout after bout (user: it wrecked his arms far too easily;
## a man who fought by himself had his sword arm dead in six bouts of six).
const BITE_PULL := {"crocodile": 0.7}
## What of its harm a beast deals, by species: every blow of it (its bites, its tusks, its charge, its maul), not what it is struck with (user: the boars a fifth weaker).
const HARM := {"boar": 0.8}
## A skull that is all bone under scute: a foot or a fist does this much of its harm to the head
## (user: the crocodile took real harm from kicks to the head too easily: its head is all of it a
## man can reach, so every kick landed there). A weapon's blow as it was.
const HARD_SKULL := {"crocodile": 0.6}
# The many-headed bite one head at a time, a while apart (user: the hydra's heads all bit at once
# and he was dead in half a second, there was no fighting it), and the hydra's five less hard.
const HEADS_GAP := 0.7       # (s) after any head's bite before the next head's
const HYDRA_BITE := 0.65     # of the bite its data gives

var species := "lion"
var kin := "lion"   # what its body is (data/beasts_myth.json "as"): the lists of what a kind does (FURIES, SWIPERS) are of that body's kind
var skill := 0.7   # how keen it is (training's difficulty slider): how soon it strikes again
var sp: Dictionary = {}
var legs: Array = []
var heads: Array = []
var wings: Array = []
var gait := 0.0
const LEG_MOTOR_SIGN := -1.0   # Jolt's joint motor turns the child the other way round the axis
const ARCH_LIFT_MAX := 0.33    # the most an arched leg's knee opens to lift its foot (rad): inside the joint's stop across the leg, 0.35
var gait_rate := 0.0     # how fast the stride turns over (rad/s)
var ground_y := 0.0      # the sand under the body, for where the feet go
var ground_ok := false
var ai := {}
var target: Node3D = null
## A beast with no prey (training's sparring partner told not to fight: Match gives it none) still looks at the nearest man, and a many-headed one weaves its necks about; it was a statue (user, the hydra: "it does not
## look natural at all": five necks straight up like the fingers of a hand, not stirring while it was cut at).
var watch: Node3D = null
var height := 0.8
var ride_adj := 0.0   # how far the body is let down so the feet stand on the sand
var want_y := 0.0     # where the trunk should ride (world y): the legs are driven to hold it there
var ik_legs := 0      # legs that stand on their feet (a lower part, not splayed): they carry the body
var bite_power := 45.0
var harm_k := 1.0   # (HARM)
var hug = null
var holds: Array = []                # the joints of a hold: jaws on a limb, fists on a man (freed with it)
var down_t := 0.0
var flying := false
var rng := RandomNumberGenerator.new()
var on_breath: Callable
var on_venom: Callable               # (beast, victim, part, point): poison where it struck
const VENOMOUS := {"scorpion": "sting", "manticore": "sting", "spider": "bite", "python": "bite", "basilisk": "bite"}
## A stinger's tail modelled as it is held, curled up over the back with the sting hanging over
## the head toward its foe (user: a scorpion's tail is curled in toward its foe; it was modelled
## arched away behind it and raised a radian at each joint, which stood it up like a club with the
## sting at the sky). Each joint, radians about it from how it is modelled: [held, cocked, struck].
## Held a little back of that (the joints' drive gives under the tail's own weight by as much, so
## it hangs as modelled); cocked, reared up and back a little more; struck, the root thrown forward
## and the curl opened out, so the sting comes down and forward at him.
## (The manticore's the same, user: its tail too. Cocked and struck through the very stands it
## took before, straight up and then thrown forward over its back; making ready to fling its
## spikes it rears up from the curl, where it was raised further.)
const CURLED_TAIL := {
	"scorpion": {"tail": [-0.03, -0.24, 0.73], "tail2": [-0.28, -0.22, -0.16], "tail3": [-0.3, 0.01, -0.29]},
	"manticore": {"tail": [-0.03, 0.1225, 0.723], "tail2": [-0.058, -0.391, 0.21], "tail3": [-0.12, -0.594, 0.007]},
}
var coil_cool := 0.0
var roll_chance := ROLL_CHANCE   # (a crocodile's: a test of the roll itself sets it to 1)
var on_stomp: Callable
var on_roar: Callable
var on_thump: Callable   # a fist on its own chest (the gorilla's display): the drum is heard
var on_volley: Callable  # (beast, from, at): the manticore's tail flings its spikes at `at`
var on_huff: Callable    # (beast): a dragon's smoke huffed from its nostrils (looks only)
var life_rng := RandomNumberGenerator.new()   # (the dragon's idle life: never the AI's own draws)
var huff_t := 3.0
var huff_open := 0.0
# Animation: the parts that move on their own joints (necks, heads, tails, wings, trunks,
# pincers, the coils of a snake), their rest pose against their parent and how far they bend.
var anim: Array = []                 # [{part, role, rest: Quaternion, lim, i}]
var strikes := {}                    # part -> seconds left of its strike (a bite, a sting, a swipe)
var strike_cool := {}                # part -> seconds until it may strike again
var wind := {}                       # part -> seconds of wind-up left before its strike goes
var pending := {}                    # part -> [body, impulse] given when the wind-up ends
var on_strike: Callable              # (beast, part): a strike goes (a sound for the victim)
## The wind-up before each kind of strike: the head drawn back, the paw raised, the tail cocked,
## so a man sees the blow coming and knows what hit him. By the part's role (or a leg).
const WINDUP := {"neck": 0.3, "head": 0.28, "tail": 0.32, "claw": 0.22, "arm": 0.25, "leg": 0.3}
## Thick hide, scales or shell: an edge or a point gets in only a fraction of its sharpness and
## some of its force skids off. A committed thrust (the man's weight behind the point) finds its
## way through more than a slash.
const HIDE := {"elephant": 0.55, "mammoth": 0.6, "rhino": 0.62, "crocodile": 0.7, "dragon": 0.62, "basilisk": 0.75, "scorpion": 0.68}   # (thinner by a little: user, a good cut did nothing to them)
var regrown := {}                    # hydra: part -> voxels regrown so far
var base_bite := 45.0
var jaw_t := 0.0                     # counts down from JAW_T through a bite
var breath_mark = null   # where a breath being poured is meant to land: it turns to it (Match)
var breath_t := 0.0                  # the mouth held wide while fire or venom pours out
var collapsed_now := false           # down on its belly this step (legs gone or bled out)
var breath_pitch := 0.0              # the head tipped so the jaws point at the breath mark
const NECK_DIP := 2.0
## How a many-headed beast with no prey idles (rad, rad/s): a neck swings about its base (yaw) by WEAVE_NECK.x on one beat (WEAVE_NECK_W.x) and WEAVE_NECK.y on another, and nods by WEAVE_NECK.z; a head turns on it
## by WEAVE_HEAD.x and nods by WEAVE_HEAD.y; all of them lean a little forward (WEAVE_NOD). It had a swing of 0.08 and 0.06 and stood like the fingers of a hand.
const WEAVE_NECK := Vector3(0.2, 0.09, 0.1)
const WEAVE_NECK_W := Vector3(0.5, 0.83, 0.37)
const WEAVE_HEAD := Vector2(0.18, 0.12)
const WEAVE_HEAD_W := Vector2(0.71, 0.57)
const WEAVE_NOD := 0.06
const ROLE_LIM := {"tail": 0.7, "coil": 0.9, "neck": 0.55, "head": 0.6, "wing": 1.1, "trunk": 0.8, "arm": 0.6, "claw": 0.5}
const ROLE_WN := {"tail": 16.0, "coil": 14.0, "neck": 24.0, "head": 26.0, "wing": 20.0, "trunk": 14.0, "arm": 22.0, "claw": 26.0}

static var _listed_beasts := {}   # kind|gore -> {part name -> {d, voxels, packed}}: build_beast
const LISTED_BEASTS_MAX := 40
func build_beast(species_: String, spawn: Vector3, yaw_: float, opts := {}) -> void:
	Greedy.core()   # (as Fighter.build: the core looked for before its first step)
	kind = "beast"
	species = species_
	sp = Data.beasts.get(species, Data.beasts.lion)
	kin = String(sp.get("as", species))
	display_name = opts.get("name", sp.name)
	name = display_name.replace(" ", "_")
	slot = int(opts.get("slot", 9))
	team = int(opts.get("team", 1))
	boss = bool(opts.get("boss", false))
	rng.seed = int(opts.get("seed", randi()))
	life_rng.seed = rng.seed ^ 0x5bd1e995
	var base_s: float = float(sp.scale)
	# The monsters stand bigger than they are modelled (user: bigger and more menacing), at
	# whatever size they are called up: the dragon, the hydra, the gorilla...
	S = float(opts.get("scale", base_s)) * float(sp.get("grow", 1.0))
	var k := S / base_s
	Sb = S
	MS = pow(S, 2.5)
	mods.bodyScale = S
	# A beast is harder to kill than a man: thicker bone and more of it under the skin.
	mods.toughness = float(sp.get("toughness", 1.55)) * (1.3 if boss else 1.0)
	yaw = yaw_
	height = float(sp.height) * S
	bite_power = float(sp.get("bite", 45.0)) * (HYDRA_BITE if species == "hydra" else 1.0)
	base_bite = bite_power
	harm_k = float(HARM.get(species, 1.0))
	var yaw_q := Quaternion(UP, yaw)
	# What a kind's voxels are listed as (its hide's marks, its organs, the bone in it) is the same
	# for every beast of the kind (and gore): listed once, kept, with what each part works out of
	# them (VoxelPart.setup): a third of a second of a lion's coming in (user: the frame rate
	# drops as a foe comes into a fight).
	# Built a part a frame (Match.spawn_beast_staged: a beast brought in while a fight goes on,
	# out of the world until it is whole): in one frame a lion was a stop of half a second (user:
	# the frame rate drops in a fight).
	var staged := bool(opts.get("staged", false))
	if staged:
		await get_tree().process_frame   # (not in the frame that called for it)
		if not is_inside_tree():
			return
	var plain := Anatomy.gore() == "reduced"
	var list_key := "%s|%s" % [species, str(plain)]
	if not _listed_beasts.has(list_key):
		if _listed_beasts.size() >= LISTED_BEASTS_MAX:
			_listed_beasts.clear()
		_listed_beasts[list_key] = {}
	var listed: Dictionary = _listed_beasts[list_key]
	for d in sp.parts:
		var voxels := []
		var have = listed.get(str(d.name))
		if not (have is Dictionary and is_same(have.d, d) and (have.voxels as Array).size() == (d.voxels as Array).size()):
			have = null
		else:
			voxels = have.voxels
		for v in (d.voxels if have == null else []):
			voxels.append([v[0], v[1], v[2], Color.hex(int(v[3]) << 8 | 0xff), v[4]])
		if have == null:
			# Only how it looks: fur, scales or shell, markings, bone, eyes (BeastStyle).
			voxels = BeastStyle.style_part(String(sp.get("as", species)), str(d.name), d.get("grid", [1, 1, 1]), voxels)
			if sp.has("tint"):
				BeastStyle.tinted(voxels, sp.tint)
			# The organs inside (Anatomy.dress_beasts): wet flesh, their id carried with each voxel.
			for i in voxels.size():
				var organ: int = int(d.voxels[i][5]) if d.voxels[i].size() > 5 else 0
				if organ != Anatomy.NONE:
					voxels[i][5] = 9
					if plain:
						voxels[i][3] = BeastStyle.FLESH_A
				voxels[i].append(organ)
		var p := VoxelPart.new()
		var dd: Dictionary = d.duplicate()
		dd.erase("voxels")
		# A leg weighs its share of the body (a thigh 7%, a shin 5%): legs modelled far too
		# light for the body on them gave at the joints under its weight (the ostrich's folded
		# sideways through their limits and it sat on the sand).
		var m_part := float(d.mass)
		if d.leg:
			var n_legs: int = maxi(2, sp.parts.filter(func(q): return q.get("leg", false) and not q.get("lower", false)).size())
			m_part = maxf(m_part, float(sp.parts[0].mass) * (0.14 if d.lower else 0.2) / float(n_legs))
		if have == null:
			_bone_core(str(d.name), voxels)
			if d.get("parent") == null:
				_bury_bones(voxels, 3)
			_fit_insides(species, d, voxels)
			have = {"d": d, "voxels": voxels}
			listed[str(d.name)] = have
		p.setup(self, dd, voxels, float(d.scale) * k, m_part * MS, have)
		if String(sp.get("bleeds", "")) == "fire":
			p.spurt_kind = "firespurt"   # (a body of flame: what comes out of a wound is embers, VoxelPart.POURS)
		p.linear_damp = 0.3
		p.angular_damp = 2.0
		p.collision_layer = VoxelPart.LAYER_BODY
		var no_ground: bool = d.leg and not d.lower
		p.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_DEBRIS | VoxelPart.LAYER_CORPSE | (0 if no_ground else VoxelPart.LAYER_WORLD)
		var pm := PhysicsMaterial.new()
		# A paw grips, but on four legs a mistimed step slides rather than folding the leg back
		# under; a two-legged runner (the ostrich) needs all the grip it can get.
		var bipedal: bool = sp.parts.filter(func(q): return q.get("leg", false) and q.get("lower", false)).size() <= 2
		pm.friction = (1.1 if bipedal else 0.7) if d.lower else 0.8
		p.physics_material_override = pm
		add_child(p)
		var r: Array = d.rot
		var local := Transform3D(Basis(Quaternion(r[0], r[1], r[2], r[3])), Vector3(d.pos[0], d.pos[1], d.pos[2]) * k)
		p.global_transform = Transform3D(Basis(yaw_q), spawn) * local
		parts.append(p)
		by_name[d.name] = p
		if d.parent != null and by_name.has(d.parent):
			p.parent_part = by_name[d.parent]
			p.parent_part.child_parts.append(p)
			# (How it sits at rest on the part it hangs from: its joint is drawn from there, _bend_drawing.)
			p.set_meta("rest_on", (p.parent_part.get_meta("rest_basis") as Basis).inverse() * local.basis)
		p.set_meta("rest_basis", local.basis)
		# (An upright leg stands on its foot: drawn level on the sand, _foot_drawing.)
		if d.leg and d.lower and local.basis.y.y > 0.95 and absf(float(d.get("splay", 0.0))) < 0.3:
			p.set_meta("paw", true)
		if staged and not await Physique._frame(self):
			return
	torso = by_name.beastBody
	head = by_name.beastHead
	# The colliders are laid to the flesh from the start, as they were after a part's first wound: a head drawn round stood in one box, and a spear stopped in the air at its
	# corner (user: the manticore's spear hung above its head and wounded it all the same).
	for p in parts:
		p.tight = true
		p.fit_collider()
	# And to the body its sculpt draws, whichever look: struck where it is drawn (FineBody.fit_beast).
	FineBody.fit_beast(self)
	_count_organs()
	for a in parts:
		for b in parts:
			if a != b:
				a.add_collision_exception_with(b)
	# A head on a long neck (an ostrich's, a dragon's) meets its own body: folded down, it rested
	# inside its chest. (Its neck, jointed on there, still passes.)
	for p in parts:
		if (p == head or String(p.part_name).begins_with("neck")) and p.parent_part != null and p.parent_part != torso:
			p.remove_collision_exception_with(torso)
			torso.remove_collision_exception_with(p)
	for p in parts:
		if p.parent_part:
			var at: Vector3 = p.parent_part.global_transform * p.pa
			if p.def.get("leg", false):
				# A leg swings fore and aft at the hip or the knee, a little out to the side,
				# and hardly twists: on a free ball joint the elephant's legs spun round on
				# their own length.
				_make_limited(p, [[-1.4, 1.4], [-0.12, 0.12], [-0.35, 0.35]])
			else:
				p.joint = _joint_at(p.parent_part, p, at, true)
	for p in parts:
		if p.def.get("leg", false) and not p.def.get("lower", false):
			legs.append(p)
			if lower_of(p) != null and absf(float(p.def.get("splay", 0.0))) < 0.3:
				ik_legs += 1
		if p == head or p.def.get("head", false):
			heads.append(p)
		if float(p.def.get("wing", 0)) != 0.0:
			wings.append(p)
	_setup_anim()
	for p in parts:
		if p.def.get("bite", false) and p.def.get("jaw") is Dictionary:
			p.build_jaw(p.def.jaw)
	# How it is drawn (Options: the new look rounds its voxels into a body). Drawing only.
	if Physique.current() == "human":
		if staged:
			await FineBody.dress_beast(self, true, true)
			if not is_inside_tree():
				return
		else:
			FineBody.dress_beast(self)
	ai = {"mode": "aim" if sp.ai == "charger" else "stalk", "t": 1.5 + rng.randf() * 1.5, "circle": 1.0 if rng.randf() < 0.5 else -1.0, "bite_cool": 2.5, "roar_cool": 4.0, "dodge_cool": 0.0, "breath_cool": 3.0, "fly_cool": 6.0, "alt": 0.0}

## Hide first: the blow is softened by what it has to get through (HIDE), then lands as on any body.
func apply_hit(part: VoxelPart, hit: Dictionary) -> Dictionary:
	# Coils wrapped round a man knock against him as they close: that is the hold itself, not a
	# blow that shakes the snake off him (his blows and kicks still do).
	if hug != null and hug.get("coil", false) and hit.get("bump", false):
		var keep := stagger
		var r := apply_hit_inner(part, hit)
		stagger = keep
		return r
	var res := apply_hit_inner(part, hit)
	# (When it was last struck there: a hydra's wounds close only while it is let be.)
	if float(res.get("dmg", 0.0)) > 0.0 or not (res.get("removed", []) as Array).is_empty():
		part.set_meta("struck_t", time)
	if species == "gorilla":
		_dent_nerve(float(hit.get("impulse", 0.0)), res)
	_hit_react(part, hit, res)
	return res

## Struck, a beast shows it (user: a wolf stood looking at him while he beat it, no sign it felt
## a thing): the body jolts away from the blow and twists, the head jerks back, the legs give a
## little; and one only circling, standing off or squaring up to him when it is hit close in
## turns on the man there and then, or gets out of his reach, instead of standing for more.
var react_t := -9.0
func _hit_react(part: VoxelPart, hit: Dictionary, res: Dictionary) -> void:
	var J := float(hit.get("impulse", 0.0))
	# (Not with its jaws or coils locked on him: a crocodile in its roll, a python round him, does
	# not let go to flinch; a jerk of the head pulled the teeth off the bite.)
	if not alive or res.get("blocked", false) or part.severed or J < 4.0 or hit.get("bump", false) or time - react_t < 0.12 or hug != null:
		return
	react_t = time
	var k := clampf(J / 28.0, 0.2, 1.0)
	var dir: Vector3 = hit.dir if hit.get("dir") is Vector3 else Vector3.ZERO
	dir.y = 0.0
	if dir.length_squared() > 1e-4 and not flying:
		dir = dir.normalized()
		var dv := 1.1 * k / sqrt(maxf(1.0, MS / 3.0))
		torso.apply_central_impulse((dir + Vector3.UP * 0.2) * dv * torso.mass)
		torso.apply_torque_impulse(Vector3.UP.cross(dir) * dv * 0.35 * torso.mass * S)
	if not head.severed:
		head.flinch_t = maxf(head.flinch_t, 0.12 + 0.3 * k)
	for p in parts:
		if not p.severed and p.parent_part == torso and String(p.part_name).begins_with("neck"):
			p.flinch_t = maxf(p.flinch_t, 0.1 + 0.25 * k)
	for l in legs:
		if not l.severed:
			l.flinch_t = maxf(l.flinch_t, 0.08 + 0.18 * k)
	var t = target
	if t == null or not is_instance_valid(t) or not t.get("torso"):
		return
	var d: Vector3 = t.torso.global_position - torso.global_position
	if Vector2(d.x, d.z).length() > 2.6 * S:
		return
	match String(sp.ai):
		"hunter":
			if ["stalk", "snarl", "recover", "dodge", "feint"].has(String(ai.mode)):
				if not disarmed() and (fury > 0.0 or rng.randf() < 0.65):
					ai.mode = "charge"; ai.t = 1.2; ai.bite_cool = minf(float(ai.bite_cool), 0.35)
				else:
					ai.mode = "recover"; ai.t = 0.6
		"charger":
			if ai.mode == "aim":
				ai.t = minf(float(ai.t), 0.15)   # (it goes for him now)

## The gorilla's nerve: every blow that lands on it takes some of the fight out of it (a hard one
## more), so it comes on slower, swings less often, rears and grabs less; a solid one breaks off
## the blow it is winding up and sends it back a step. It comes back slowly while it is let be.
## (One dent for all the parts a blast or a blow lands on at once.)
const NERVE_MIN := 0.3
const NERVE_DENT := 0.07     # a solid blow's (J 25); a light one dents it a third as much
const NERVE_BACK := 0.012    # per second
var nerve := 1.0

## Hurt, some beasts lose heart and some lose their heads (user). The hunters, the gorilla
## (nerve) and the crawlers grow careful: slower, longer between attacks, a feint where they
## would have pounced. The FURIES come on harder the worse they are hurt: sooner between charges
## and bites, closer, no feinting; but wilder, their charges, lunges and strikes thrown wide of
## the man by up to AIM_WILD at the last of their blood.
const FURIES := ["boar", "bull", "rhino", "bear", "mammoth", "elephant", "dragon", "cerberus", "manticore", "griffin", "phoenix", "chimera", "basilisk"]   # (not the crocodile: its roll is its fury, and a wild bite spoiled the hold)
const AIM_WILD := 0.45
var fury := 0.0   # 0..1: the injury, for a FURIES species; 0 for the rest
## A boss presses: the hydra and the hound, whose heads strike on their own, keep the body at
## the man after a lunge instead of backing off for a second (the hydra pecked and retreated:
## 89 damage in a 90 s bout); the dragon and the manticore back off less.
const PRESS := {"hydra": 0.3, "cerberus": 0.55, "dragon": 0.6, "manticore": 0.7}
## Any other boss tires (user: the Big Lion never stopped attacking): after BOSS_WIND lunges it backs off and stands BOSS_REST seconds, flanks heaving, before it comes on again: the
## man's opening.
const BOSS_WIND := 3
const BOSS_REST := 3.0

## (Neither draws on the rng without fury: a beast that is whole, or none of the FURIES, rolls
## exactly as it did, seed for seed.)
func _aim_err() -> float:
	return rng.randf_range(-1.0, 1.0) * AIM_WILD * fury if fury > 0.0 else 0.0

## Where a furious beast thinks the man is: off him by up to a third of its size.
func _wild(tp: Vector3) -> Vector3:
	return tp + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * 0.3 * S * fury if fury > 0.0 else tp

func _dent_nerve(J: float, res: Dictionary) -> void:
	if not alive or res.get("blocked", false) or J < 3.0 or time - float(ai.get("dent_at", -9.0)) < 0.25:
		return
	ai.dent_at = time
	nerve = maxf(NERVE_MIN, nerve - NERVE_DENT * clampf(J / 25.0, 0.3, 1.6))
	if hug != null or J < 8.0:
		return
	for arm in wind.keys():
		if is_instance_valid(arm) and String(arm.get_meta("ape", "")) != "":
			wind.erase(arm)
			strikes[arm] = 0.0   # (let go in _tick_strikes, never struck)
	ai.rear = 0.0
	ai.mode = "recover"
	ai.t = maxf(float(ai.t), 0.35 + 0.9 * (1.0 - nerve))

## A trunk's bones lie under its flesh, not at the skin (user: the boar hardly came apart under
## blows: the slab of bone through its middle came up to within a voxel of its back, and every
## blow from above stopped on it at once): bone less than `depth` voxels in from the surface is
## flesh.
static func _bury_bones(voxels: Array, depth: int) -> void:
	var filled := {}
	for v in voxels:
		filled[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = true
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for v in voxels:
		if not bool(v[4]):
			continue
		var c := Vector3i(int(v[0]), int(v[1]), int(v[2]))
		var shallow := false
		for dvec in dirs:
			for n in range(1, depth + 1):
				if not filled.has(c + dvec * n):
					shallow = true
					break
			if shallow:
				break
		if shallow:
			v[4] = false

## A beast's insides lie under the body it is DRAWN with (user: a great part of the boar is hollow,
## and no beast or monster may be). Its organs and its trunk's bones were laid by its box of voxels,
## and the body it is drawn with (its sculpt, FineBody.beast_data) is slimmer than that here and
## there, a boar's by a third: a third of the boar's organs lay in the drawn skin or out of the drawn
## body altogether, its ribs with them, and the first cut in its flank bared a dark hollow with a
## rib in it, and tore a lung. So, by the drawn body: an organ keeps only the voxels that have
## INSIDE_COVER voxels of drawn flesh over them on every side (one, if that would leave it under
## ORGAN_LEAST voxels: a small or a thin body), and a trunk's bone the same; what they give up is
## plain flesh, to look at and to cut. Every look and every machine has the same beast: the sculpt
## is read whichever look is drawn. A part with no sculpt is left as it is.
const INSIDE_COVER := 2
const ORGAN_LEAST := 6
static func _fit_insides(species_: String, d: Dictionary, voxels: Array) -> void:
	var fd := FineBody.beast_data(species_, str(d.name))
	var g: Array = d.get("grid", [])
	if fd.is_empty() or not fd.has("sub") or g.size() != 3:
		return
	var sub: PackedInt32Array = fd.sub
	var gx := int(g[0])
	var gy := int(g[1])
	var gz := int(g[2])
	if sub.size() != gx * gy * gz:
		return
	# How deep each voxel lies in the drawn body: 0 not of it, 1 of its surface, 2 one voxel
	# under... (the least way out along the six axes), as far as is asked about.
	var most := INSIDE_COVER + 1
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	var depth := func(v: Array) -> int:
		var c := Vector3i(int(v[0]), int(v[1]), int(v[2]))
		if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= gx or c.y >= gy or c.z >= gz or sub[(c.x * gy + c.y) * gz + c.z] == 0:
			return 0
		var out := most
		for dv: Vector3i in dirs:
			for n in range(1, out):
				var q: Vector3i = c + dv * n
				if q.x < 0 or q.y < 0 or q.z < 0 or q.x >= gx or q.y >= gy or q.z >= gz or sub[(q.x * gy + q.y) * gz + q.z] == 0:
					out = n
					break
		return out
	var flesh := func(v: Array) -> void:
		v[3] = BeastStyle.FLESH_B if (int(v[0]) + int(v[1]) * 3 + int(v[2]) * 5) % 3 == 0 else BeastStyle.FLESH_A
		v[4] = false
		v[5] = 9
		if v.size() > 6:
			v[6] = Anatomy.NONE
	# (Its skeleton: bone that is under the box's own surface. What is modelled on that surface in
	# bone, a spine, a plate, is its hide's and stays.)
	var filled := {}
	for v in voxels:
		filled[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = true
	var within := func(v: Array) -> bool:
		var c := Vector3i(int(v[0]), int(v[1]), int(v[2]))
		for dv: Vector3i in dirs:
			if not filled.has(c + dv):
				return false
		return true
	var organs := {}   # organ id -> [[its voxel, how deep], ...]
	var trunk: bool = d.get("parent") == null
	for v in voxels:
		var id: int = int(v[6]) if v.size() > 6 else Anatomy.NONE
		if id != Anatomy.NONE:
			if not organs.has(id):
				organs[id] = []
			(organs[id] as Array).append([v, depth.call(v)])
		elif trunk and (bool(v[4]) or int(v[5]) == 6) and within.call(v) and depth.call(v) < most:
			flesh.call(v)
	for id in organs:
		var all: Array = organs[id]
		var need := most
		if all.filter(func(e): return int(e[1]) >= need).size() < ORGAN_LEAST:
			need = 2
			if all.filter(func(e): return int(e[1]) >= need).is_empty():
				continue   # (nowhere under its skin to lie: as it was)
		for e in all:
			if int(e[1]) < need:
				flesh.call(e[0])

## A limb, tail or wing modelled with no bone in it (the gorilla's arms and legs) gets one: a core
## down its length, under the flesh, so it can break like any other (an arthropod's legs are shell
## and have none).
const BONELESS := ["scorpion", "spider"]
func _bone_core(part_name: String, voxels: Array) -> void:
	if BONELESS.has(species) or voxels.any(func(v): return bool(v[4])):
		return
	var n := part_name.to_lower()
	if not (n.begins_with("leg") or n.begins_with("arm") or n.begins_with("tail") or n.begins_with("wing") or n.begins_with("neck")) or n.contains("fin") or n.contains("tip"):
		return
	var filled := {}
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in voxels:
		var c := Vector3(v[0], v[1], v[2])
		filled[Vector3i(c)] = true
		lo = lo.min(c)
		hi = hi.max(c)
	var ext := hi - lo + Vector3.ONE
	var long := 0 if ext.x >= ext.y and ext.x >= ext.z else (1 if ext.y >= ext.z else 2)
	var mid := (lo + hi) * 0.5
	var thin := INF
	for a in 3:
		if a != long:
			thin = minf(thin, ext[a])
	if thin < 3.0:
		return
	var r := maxf(0.75, thin * 0.2)
	for v in voxels:
		var c := Vector3i(int(v[0]), int(v[1]), int(v[2]))
		var off := Vector3(c) - mid
		off[long] = 0.0
		if off.length() > r:
			continue
		var buried := true
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			if not filled.has(c + d):
				buried = false
				break
		if buried:
			v[4] = true

## Beasts and monsters come apart more than men under the same blow (CHUNK: the wound a blow
## cuts or craters out of them is this much bigger); the giants of myth are men, not Beasts,
## and keep their own.
const CHUNK := 1.5   # (1.25 was too hard going, user: a little easier to take apart)

## A part that is horn, ivory or shell all through: no hide over it to turn a blade (a tusk,
## a horn, a dragon's spines, a sting, a fang, a claw).
static func hard_part(part: VoxelPart) -> bool:
	var n := String(part.part_name).to_lower()
	for h in ["tusk", "horn", "spine", "sting", "fang", "claw"]:
		if n.contains(h):
			return true
	return false

func apply_hit_inner(part: VoxelPart, hit: Dictionary) -> Dictionary:
	var k: float = 1.0 if hard_part(part) else float(sp.get("hide", HIDE.get(species, 1.0)))
	var mouth: bool = species == "nemean" and (part == head or part.def.get("head", false))   # (the Nemean Lion's hide turns every blade but where it is flesh: the mouth and the throat)
	if mouth:
		k = 1.0
	var typ: String = hit.get("type", "blunt")
	hit = hit.duplicate()
	hit.chunk = CHUNK
	if species == "nemean" and typ == "blunt" and not mouth:
		hit.impulse = float(hit.get("impulse", 0.0)) * 0.6   # (a club it takes better, and not much)
	if part == head and hit.get("unarmed", false) and HARD_SKULL.has(species):
		hit.impulse = float(hit.get("impulse", 0.0)) * float(HARD_SKULL[species])
	if k < 1.0 and not part.severed and (typ == "edge" or typ == "point"):
		var th := clampf(float(hit.get("thrust", 0.0)), 0.0, 1.0)
		var kk := lerpf(k, 1.0, 0.6 * th)
		hit.sharpness = float(hit.get("sharpness", 0.0)) * kk
		hit.impulse = float(hit.get("impulse", 0.0)) * (0.55 + 0.45 * kk)
		var res := super.apply_hit(part, hit)
		res.hide = true
		_break_by_damage(part, res)
		return res
	var res2 := super.apply_hit(part, hit)
	_break_by_damage(part, res2)
	return res2

## A beast's one head, on no neck (a griffin's, a lion's), is never left hanging by a cut-thin
## root: it is held up, as weak as its wounds leave it, until it comes off (and the beast dies).
## A thunder pot at the root of a griffin's head once left it lolling on a live griffin (user).
func may_hang(part: VoxelPart) -> bool:
	return (part != head or sp.get("multiHead", false)) and not is_hard(part)

## A horn and a tusk are hard through and through (user: one that breaks is not to dangle like a
## limb, it is rigid). It does not break under its skin and bend there with its end swinging, nor
## hang by a strip of itself: it cracks, it is chipped and cut into, and broken or cut through it
## comes off as the stiff piece it is.
const HARD := ["horn", "goatHorn", "tusk"]
func is_hard(part: VoxelPart) -> bool:
	var n := String(part.part_name)
	return HARD.any(func(h): return n.begins_with(h))

## A beast's head (each head of a many-headed one) cut through across it anywhere comes off
## whole, at its joint: the back of it is its neck, there is no neck of its own to cut through.
func comes_off_whole(part: VoxelPart) -> bool:
	return part == head or part.def.get("head", false)

## Parts that carry weight or other parts: beaten past what they can take they hang broken.
const HANG_FIRST := ["neck", "goatNeck", "arm", "coil", "wing", "trunk", "abdomen"]

## A part with no hp left is broken: a leg, a neck, a wing or a tail hangs useless from then
## on. Nothing comes off by the number on it: a part falls only when its voxels no longer
## join it to the body (break_loose), cut or blasted free, the same as a man's (user).
func _break_by_damage(part: VoxelPart, res: Dictionary) -> void:
	if part == torso or part.severed or part.missing or part.hp > 0.0 or torso.freeze:
		return
	if part == head and not sp.get("multiHead", false):
		return
	var n := String(part.part_name)
	var hangs: bool = part.def.get("leg", false) or heads.has(part) or HANG_FIRST.any(func(h): return n.begins_with(h))
	if hangs and not part.hanging:
		hang(part, res)

func live_mass() -> float:
	var m := 0.0
	for p in parts:
		if not p.severed:
			m += p.mass
	return m

func heads_left() -> Array:
	return heads.filter(func(h): return not h.severed and h.hp > 0.0)

func _box_low(p: VoxelPart) -> float:
	var b := p.global_transform
	var h := p.half_ext
	return b.origin.y - absf(b.basis.x.y) * h.x - absf(b.basis.y.y) * h.y - absf(b.basis.z.y) * h.z

## How far a leg swings fore and aft at a speed (radians), wider the faster it goes.
func stride_amp(speed: float) -> float:
	return 0.42 * minf(1.0, 0.35 + speed / (2.5 * S)) + 0.2 * clampf((speed - 2.5 * S) / (4.0 * S), 0.0, 1.0)

## Hip to sole of a leg, the upper and the lower part together.
func leg_len() -> float:
	if _leg_len > 0.0:
		return _leg_len
	# (A leg arched out to its side and down to the sand steps at the pace of the leg its stride
	# was set by, `stride`: a scorpion's, its shins once two voxels folded under it.)
	if sp.has("stride"):
		_leg_len = float(sp.stride) * S
		return _leg_len
	for l in legs:
		var lo := lower_of(l)
		_leg_len = l.half_ext.y * 2.0 + (lo.half_ext.y * 2.0 if lo else 0.0)
		break
	if _leg_len <= 0.0:
		_leg_len = 0.5 * S
	return _leg_len
var _leg_len := 0.0

# ---------- Its joints drawn as one skin ----------

## A beast's joints under the smooth skin (drawing only; voxel_body.gdshader: joint_at, joint_turn,
## joint_dir. User: what was done for the gladiators on every monster and beast, their joints one
## skin). Each part's skin reaches a few fine voxels on into the part it hangs from, and that one's
## into it (tools/gen_fine_beasts.py), which hides the joint only while it is at rest: turned, a
## knee, a neck or a tail opened a step on one side and stood through on the other. What is drawn
## with a part near its joint is turned back to where it sits at rest on the part it hangs from:
## all of the way where the two skins lie over each other, less and less over a little more of the
## part. Its skin runs on out of the other's at any angle.
const JOINT_OVER := 4.0    # fine voxels (of the part it hangs from) the two skins lie over each other: the sculpt's three, and one
const JOINT_BAND := 5.0    # fine voxels (its own) the turn dies out over
var _jointed := {}

func _bend_drawing(interp := true) -> void:
	if _jointed.is_empty() and not FineSmooth.skinned():
		return
	for p: VoxelPart in parts:
		var par: VoxelPart = p.parent_part
		var on: bool = par != null and p.joint != null and p.has_meta("rest_on") and p.fine.get("smooth", false) and par.fine.get("smooth", false) \
				and not (p.severed or p.hanging or p.missing or p.fractured or par.severed or par.missing) and not _stiff(p)
		if not on:
			_joint_set(p, [])
			continue
		var tp := par.draw_turn * (par.get_global_transform_interpolated() if interp else par.global_transform)
		var tc := p.draw_turn * (p.get_global_transform_interpolated() if interp else p.global_transform)
		_joint_set(p, joint_of(tp.basis, tc.basis, p.get_meta("rest_on"), tc * p.ca + p.draw_shift, tc.origin + p.draw_shift,
				JOINT_OVER * par.vf * par.part_scale * 0.5, JOINT_BAND * p.vf * p.part_scale * 0.5))

## A part whose joints are not drawn as one skin (its sculpt's word, FineBody.beast_data): a
## scorpion's leg, hard shell in joints, each piece turning stiff on the next.
static func _stiff(p: VoxelPart) -> bool:
	var d = p.fine.get("d")
	return d is Dictionary and (d as Dictionary).get("stiff", false)

## A joint's share for the part that hangs there (voxel_body.gdshader joint_at, joint_turn,
## joint_dir): the joint as it is drawn (`pivot`, world), the way from it into the part (to its
## `middle`), how far along that the turn is whole (`over`) and how much further it dies out over
## (`band`), and the turn itself, the shorter way round: the one that sets the part (`part`, as it
## is turned now) as it sits at rest (`rest_on`) on the part it hangs from (`par`). Nothing for a
## part jointed at its own middle (a collar, a ruff: it does not swing).
static func joint_of(par: Basis, part: Basis, rest_on: Basis, pivot: Vector3, middle: Vector3, over: float, band: float) -> Array:
	var along := middle - pivot
	if along.length() < 0.02 or band <= 0.0:
		return []
	var q := (par.orthonormalized() * rest_on).get_rotation_quaternion() * part.orthonormalized().get_rotation_quaternion().inverse()
	if q.w < 0.0:
		q = -q
	var v := Vector3(q.x, q.y, q.z)
	var sl := v.length()
	var turn := v / sl * (2.0 * atan2(sl, q.w)) if sl > 1e-5 else Vector3.ZERO
	var dir := along.normalized()
	return [Vector4(pivot.x, pivot.y, pivot.z, band), Vector4(turn.x, turn.y, turn.z, 0.0), Vector4(dir.x, dir.y, dir.z, over)]

func _joint_set(p: VoxelPart, b: Array) -> void:
	var was: Array = _jointed.get(p, [])
	if b.is_empty() and was.is_empty():
		return
	var drawn: Array = p.draw_with + [p.fine.get("jaw_mi")]
	# (What is no longer drawn with the part is drawn as it is again.)
	for n in was:
		if is_instance_valid(n) and (b.is_empty() or not drawn.has(n)):
			for k in [&"joint_at", &"joint_turn", &"joint_dir"]:
				(n as GeometryInstance3D).set_instance_shader_parameter(k, Vector4.ZERO)
	if b.is_empty():
		_jointed.erase(p)
		return
	var now := []
	for n in drawn:
		if n != null and is_instance_valid(n) and n is GeometryInstance3D:
			(n as GeometryInstance3D).set_instance_shader_parameter(&"joint_at", b[0])
			(n as GeometryInstance3D).set_instance_shader_parameter(&"joint_turn", b[1])
			(n as GeometryInstance3D).set_instance_shader_parameter(&"joint_dir", b[2])
			now.append(n)
	_jointed[p] = now

## A beast's feet level on the sand (drawing only; voxel_body.gdshader: foot_at, foot_turn. User:
## the gladiators' feet on every monster and beast, its paws and hooves level on the ground). A
## paw is drawn with the leg over it, in one piece with it, at the foot of the leg's own box: a
## leg that leaned, as it does at every step and as it stands, drove the toes into the sand or
## lifted them off it and stood the paw on its edge. While the leg stands on it, what is drawn
## under its ankle (PAW_ANKLE up the leg) is turned level about the ankle and set with its sole
## where the foot of the leg's box is lowest, which is what stands on the sand. Not a foot carried
## high through the air (it goes with its leg), a leg that lies, or one cut, hanging or broken;
## nor a leg that stands out sideways (a spider's, a crocodile's).
const PAW_ANKLE := 0.3                  # the ankle, of the lower leg's own length up from its foot
const PAW_LEAN := Vector2(0.75, 1.15)   # the leg's lean (rad): level up to the one, as the leg from the other
const PAW_NEAR := Vector2(0.3, 0.65)    # its foot over the sand, of the leg's own length, likewise
var _pawed := {}

func _foot_drawing(interp := true) -> void:
	for p: VoxelPart in parts:
		if not p.has_meta("paw"):
			continue
		var b := [Vector4.ZERO, Vector4.ZERO]
		var up: VoxelPart = p.parent_part
		if alive and p.fine.has("mi") and p.fine.get("smooth", false) and not (p.severed or p.hanging or p.missing or p.fractured or up == null or up.severed or up.hanging):
			b = paw_level(p.draw_turn * (p.get_global_transform_interpolated() if interp else p.global_transform), p.draw_shift, p.half_ext, _paw_deep(p), ground_y)
		_bend_set(p, b[0], b[1], &"foot_at", &"foot_turn", _pawed)

## How far under the foot of its leg's box a paw is drawn (its sculpt's lowest fine voxels).
func _paw_deep(p: VoxelPart) -> float:
	if not p.has_meta("paw_deep"):
		var lo := 0
		var cells: PackedInt32Array = p.fine.get("cells", PackedInt32Array())
		for s in cells.size() / FineBody.CELL:
			lo = mini(lo, cells[s * FineBody.CELL + 1])
		p.set_meta("paw_deep", -lo * float(p.fine.get("fsz", 0.0)))
	return p.get_meta("paw_deep")

## A level paw's two numbers (voxel_body.gdshader foot_at, foot_turn) for a lower leg drawn at `t`,
## moved `shift`, its box `half` each way and its paw drawn `deep` under the box, on sand at
## `ground`: the ankle and the band the turn is spread over, and the turn (the shorter way from
## the leg's line to upright, less as the leg lies or its foot is off the sand) with how far the
## paw is moved for its sole to be where the box's foot is lowest. Both zero: the paw as it is.
static func paw_level(t: Transform3D, shift: Vector3, half: Vector3, deep: float, ground: float) -> Array:
	var up := t.basis.y.normalized()
	var lean := up.angle_to(Vector3.UP)
	var foot := t * Vector3(0.0, -half.y, 0.0) + shift
	var low := foot.y - absf(t.basis.x.normalized().y) * half.x - absf(t.basis.z.normalized().y) * half.z
	var len := half.y * 2.0
	var k := (1.0 - smoothstep(PAW_LEAN.x, PAW_LEAN.y, lean)) * (1.0 - smoothstep(PAW_NEAR.x * len, PAW_NEAR.y * len, low - ground))
	if k <= 0.001:
		return [Vector4.ZERO, Vector4.ZERO]
	var ank := len * PAW_ANKLE
	var ankle := foot + up * ank
	var rot := up.cross(Vector3.UP).normalized() * (lean * k) if lean > 0.002 else Vector3.ZERO
	# (Turned level about its ankle, its sole is the ankle's height and its own depth under it.)
	return [Vector4(ankle.x, ankle.y, ankle.z, ank * 0.5), Vector4(rot.x, rot.y, rot.z, (low - (ankle.y - ank - deep)) * k)]

func lower_of(leg: VoxelPart) -> VoxelPart:
	if _lower.has(leg):
		return _lower[leg]
	var lo: VoxelPart = by_name.get(leg.part_name + "Lo")
	_lower[leg] = lo
	return lo
var _lower := {}   # leg -> the part below it (looked up once: the parts are all there once built)

func leg_gone(leg: VoxelPart) -> bool:
	var lo := lower_of(leg)
	return leg.severed or leg.hanging or (lo != null and (lo.severed or lo.hanging))

func leg_power() -> float:
	if legs.is_empty():
		return 1.0
	var s := 0.0
	for l in legs:
		if not leg_gone(l):
			s += l.function()
	return s / legs.size()

func can_stand() -> bool:
	return state != "dead"

func fall(_duration: float, _force := false) -> void:
	stagger = 1.0

## The lowest segment of each leg it has left and where its sole is (Fighter.soles): what a banana
## peel or a caltrop meets (they looked for a man's shins only, and a beast walked over them as if
## they were not there: user, the caltrops did nothing to the Cerberus).
func soles() -> Array:
	var out := []
	for l in legs:
		if l.severed:
			continue
		var lo := lower_of(l)
		var sp: VoxelPart = lo if lo != null and not lo.severed else l
		out.append([sp, sp.global_transform * Vector3(0, -sp.half_ext.y * 0.9, 0)])
	return out

## Its legs go from under it (a banana peel, oil) and it goes over on its side a moment, as a man
## goes down (a beast's fall only rocks it: blows were made to fell beasts less). A serpent or a
## beast on the wing does not slip.
func slip(duration: float) -> void:
	if not alive or legs.is_empty() or flying:
		return
	stagger = 1.0
	down_t = maxf(down_t, duration)

func set_standing(_on: bool) -> void:
	pass

func on_severed(part: VoxelPart) -> void:
	# What comes off is dead flesh: the motors of its own joints (a leg cut off at the hip keeps
	# its knee) let go of it at once. Left on, the knee went on driving at its last pace and
	# strength for good, and the leg lying on the sand writhed and rolled about the arena by
	# itself (user).
	var stack := [part]
	while not stack.is_empty():
		var q: VoxelPart = stack.pop_back()
		_leg_motor_off(q)
		stack.append_array(q.child_parts)
	if part == head and not sp.get("multiHead", false):
		die("decap")

## As a man's (Fighter.vitality), with what else ends a beast: the neck a single head is carried
## on (broken, it dies on the spot). Down and spent (is_out) it is out of the fight, not dead: the
## plate shows what life is left in it, as a man's. Many-headed, the best head left counts, and no
## one brain.
func vitality() -> float:
	if not alive:
		return 0.0
	var many: bool = sp.get("multiHead", false)
	var h := part_life(head)
	if many:
		h = 0.0
		for hh in heads_left():
			h = maxf(h, part_life(hh))
	var v := minf(minf(h, part_life(torso)), blood)
	if not many:
		for p in parts:
			if String(p.part_name).begins_with("neck"):
				v = minf(v, 0.0 if p.severed or p.hanging else p.hp)
	return clampf(minf(v / 100.0, organ_vitality(not many)), 0.0, 1.0)

func die(cause := "") -> void:
	if state == "dead":
		return
	state = "dead"
	VoxelPart.to_corpse(parts)
	_release_coil()
	hug = null
	_free_holds()
	flying = false
	# Dead, a neck does not fold back in through the body it is jointed on (its bend forward,
	# opened wide for its strikes, is left as it is).
	for p in parts:
		if p.parent_part == torso and String(p.part_name).begins_with("neck") and p.joint is Generic6DOFJoint3D:
			(p.joint as Generic6DOFJoint3D).set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.5)
	# Tip it over on its side instead of leaving it standing.
	var fwd := PD.quat_of(torso) * Vector3(0, 0, 1)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	torso.apply_torque_impulse(Vector3(fwd.x, 0, fwd.z) * torso.mass * side * 0.55 * S)
	torso.angular_damp = 1.2
	topple_side = side
	dead_t = 0.0
	died.emit(self, cause)

## Dead on its feet (user: a beast that died sometimes stayed standing, the boar, the bull and the
## rhino every time, stiff-legged as a table): it is rolled over onto its side, the harder the
## longer it stands there dead, until it lies.
var dead_t := 0.0
var topple_side := 1.0
const SPRAWLERS := ["crocodile", "python", "basilisk", "spider", "scorpion"]
func _topple(dt: float) -> void:
	dead_t += dt
	if dead_t > 5.0 or torso.freeze or flying:
		return
	var b := torso.global_transform.basis
	# (Only one still up on its legs: a crawler lies on its belly as it should.)
	if b.y.normalized().y < 0.55 or torso.global_position.y < height * 0.6 or SPRAWLERS.has(species):
		return
	var fwd := Vector3(b.z.x, 0.0, b.z.z)
	if fwd.length_squared() < 1e-4:
		return
	var mass := 0.0
	for p in parts:
		if not p.severed:
			mass += p.mass
	var k := clampf(dead_t / 0.8, 0.25, 1.0)
	torso.apply_torque_impulse(fwd.normalized() * topple_side * mass * 9.8 * 0.5 * S * k * dt)

func control(dt: float, _inp: Dictionary = {}) -> void:
	time += dt
	space = get_world_3d().direct_space_state
	var bleed := 0.0
	var beat := 0.5 + 0.5 * sin(time * TAU * 1.1) if alive and blood > 5.0 and heart_t < 0.0 else 0.0
	for p in parts:
		bleed += p.bleed + p.artery
		p.bleed = maxf(0.0, p.bleed - dt * 0.1)
		p.update_drips()
		p.update_blood(dt, beat)
		if p.flinch_t > 0.0:
			p.flinch_t -= dt
	if torso.stump:
		bleed += 2.5
	blood = maxf(0.0, blood - blood_lost(bleed, dt))
	_organs_tick(dt)
	# What fire or acid ate away from under a part (a leg's hip, a jaw's hinge) lets it fall, as on
	# a man: nothing stays on a body it is not joined to (a burnt jaw hung on in the air).
	_check_joints(dt)
	keep_above_ground()
	stagger = maxf(0.0, stagger - dt * 1.5)
	# A beast rung by blows to the skull comes round as a man does: its head clears, faster lying
	# than up (it never cleared: once rung past the point a blow fells at, every blow after it,
	# however light and wherever it landed, put it down again; user: they fell too easily).
	concussion = maxf(0.0, concussion - dt * (0.16 if down_t > 0.0 or collapsed_now else 0.05))
	# Winded by a blow to the belly, it gets its breath back as a man does, as far as its lungs
	# let it (it never did: from one such blow on, every blow rocked it nearly twice as hard).
	stamina = minf(stamina + 12.0 * (0.35 + 0.65 * lungs()) * dt, maxf(stamina, breath_cap()))
	nerve = minf(1.0, nerve + NERVE_BACK * dt)
	if push_t > 0.0:
		push_t -= dt
	# Slowed (a caltrop in a foot) and netted (a bola, a weighted net) as a man is, for as long (its
	# own step never ran them down: a netted beast wore the net for good, and was not slowed by it).
	slow_timer = maxf(0.0, slow_timer - dt)
	if net_timer > 0.0:
		net_timer -= dt
		if net_timer <= 0.0:
			set_net(false)
	if alive and (blood <= 0.0 or torso.hp <= 0.0 or (heads_left().is_empty() if sp.get("multiHead", false) else head.hp <= 0.0 or head_wrecked())):
		die("wounds")
	if alive and neck_broken():
		die("neck")
	if not alive:
		# Dead, its legs are slack: the motors that walked it let go (left on, a carcass went on
		# pushing its legs at their last pace, and it crept and rolled on the sand: user).
		for l in legs:
			for p in [l, lower_of(l)]:
				if p:
					_leg_motor_off(p)
				if p and not p.severed:
					p.angular_damp = 1.5
		_topple(dt)
		return
	var pos := torso.global_position
	var lv := torso.linear_velocity
	var mass := 0.0
	for p in parts:
		if not p.severed:
			mass += p.mass
	var ray := PhysicsRayQueryParameters3D.create(pos, pos + Vector3(0, -3.0 * S, 0), VoxelPart.LAYER_WORLD)
	var hit := space.intersect_ray(ray)
	var lp := leg_power()
	var legs_left := legs.filter(func(l): return not leg_gone(l)).size()
	injury = clampf(0.6 * (1.0 - blood / 100.0) + 0.4 * (1.0 - minf(torso.function(), lp)), 0.0, 1.0)
	fury = injury if FURIES.has(kin) else 0.0
	var heavy := 1.0 - (0.3 if fury > 0.0 else 0.5) * injury
	var collapsed: bool = (legs.size() > 0 and legs_left <= legs.size() / 2.0) or (legs.size() > 0 and blood < 22.0)
	collapsed_now = collapsed
	var missing := legs.size() - legs_left
	var crouching := 0.93 if ai.mode == "crouch" else ((1.08 if float(ai.t) > 0.4 else 0.96) if ai.mode == "breathe" else 1.0)
	if strikes.has(head) and head.parent_part != torso:
		crouching = 0.8   # a long-necked beast drops its forequarters into a downward strike
		if target != null and is_instance_valid(target) and target.get("torso") and head.global_position.y > target.torso.global_position.y + 1.5 * S:
			crouching = 0.65   # the prey far below the jaws: it goes down further (a dragon over a man)
	var h_want: float = float(sp.parts[0].dims[1]) * V * S * 0.5 if collapsed else height * (0.8 if legs_left < 4 else 1.0) * crouching
	h_want *= 1.0 + 0.008 * sin(time * 1.7 / sqrt(S) + slot)   # breathing
	var dist_g: float = pos.y - hit.position.y if hit else 99.0
	ground_ok = not hit.is_empty() and dist_g < height * 2.0
	if ground_ok:
		ground_y = hit.position.y
	# The feet on the sand, never over it: the body rides lower until the legs it stands on
	# reach the ground (a species' height a little over its legs' reach held it hovering).
	# (Not while it strikes or charges: let down in mid-attack, its head came in under a man
	# and threw him high.)
	# A runner's charge is a run like any other: held up at full height it ran with its feet
	# off the sand, paddling the air.
	var attacking: bool = not strikes.is_empty() or (ai.mode == "charge" and sp.ai == "charger")
	if attacking:
		ride_adj = move_toward(ride_adj, 0.0, dt * 0.3)
	var carried: bool = ik_legs >= maxi(1, int(ceil(legs.size() * 0.5))) and not collapsed and not down_t > 0.0
	if carried and not attacking:
		# Carried on its legs the body rides as high as they hold it; nothing lets it down.
		ride_adj = move_toward(ride_adj, 0.0, dt * 0.6)
	elif hit and not flying and not collapsed and legs.size() > 0 and not attacking:
		var gap := 0.0
		var nf := 0
		for li in legs.size():
			var l: VoxelPart = legs[li]
			if leg_gone(l) or strikes.has(l):
				continue
			if gait_rate > 0.0 and fposmod(_leg_phase(li) + PI * 0.5, TAU) >= PI:
				continue   # a foot in the air, being carried forward
			var ft: VoxelPart = lower_of(l) if lower_of(l) else l
			gap += _box_low(ft) - hit.position.y
			nf += 1
		if nf > 0:
			ride_adj = clampf(ride_adj + (gap / nf) * minf(1.0, dt * 6.0), -0.04 * S, 0.35 * height)
	h_want -= ride_adj
	var grounded: bool = hit and dist_g < maxf(h_want, height) + 0.25 * S
	if hit and not grounded and not flying:
		# Reared up on legs that hold it, the body is high over the sand but the feet are on it.
		for l in legs:
			var ft: VoxelPart = lower_of(l) if lower_of(l) else l
			if not leg_gone(l) and _box_low(ft) - hit.position.y < 0.08 * S:
				grounded = true
				break
	if flying:
		var want_y: float = float(ai.alt) * (1.0 - 0.5 * injury)
		torso.apply_central_impulse(Vector3(0, mass * (gravity + 6.0 * (want_y - pos.y) - 3.0 * lv.y) * dt, 0))
	elif grounded:
		want_y = hit.position.y + h_want
		var legs_carry: bool = ik_legs >= maxi(1, int(ceil(legs.size() * 0.5))) and not collapsed and not down_t > 0.0 and not float(ai.get("rear", 0.0)) > 0.0 and not _ragging() and legs_left >= maxi(1, int(ceil(legs.size() * 0.5)))
		if legs.size() <= 2 and legs.any(func(l): return strikes.has(l)):
			legs_carry = false   # a two-legged runner kicking: the one leg under it gets help
		if legs_carry:
			# The body's whole weight rests on its legs: the leg motors drive each foot onto the
			# sand under where the hip should ride (_leg_ik), and the feet, stopped by the sand,
			# push the body up to its height. The trunk only damps the bounce of the stride, and
			# a body thrown up over its height (a charge into a man, a leg vaulting off him) is
			# pulled back down onto its legs: a ton of beast does not leap.
			var over := maxf(0.0, dist_g - h_want - 0.12 * S)
			torso.apply_central_impulse(Vector3(0, -(6.0 * lv.y + 50.0 * over) * mass * dt, 0))
		else:
			# No legs to carry it (a snake, a sprawling crocodile or spider, one collapsed or
			# down): the body is held by its own strength over the sand.
			var f := mass * (gravity + 120.0 * (h_want - dist_g) - 15.0 * lv.y)
			torso.apply_central_impulse(Vector3(0, maxf(0.0, f) * dt, 0))
	var q := PD.quat_of(torso)
	var fwd_v := q * Vector3(0, 0, 1)
	var cur := atan2(fwd_v.x, fwd_v.z)
	ai.t -= dt
	ai.bite_cool -= dt
	ai.dodge_cool -= dt
	ai.roar_cool -= dt
	ai.breath_cool -= dt
	ai.rear_cool = float(ai.get("rear_cool", 0.0)) - dt
	coil_cool -= dt
	if ai.mode == "charge" and sp.ai == "charger":
		yaw = ai.charge_yaw
	var turn := 1.2 if sp.ai == "path" else (2.5 if flying else 6.0)
	if breath_mark is Vector3:
		# Pouring fire it turns to where it pours, so the stream leaves the jaws onto the mark.
		yaw = atan2((breath_mark as Vector3).x - pos.x, (breath_mark as Vector3).z - pos.z)
	var dy := atan2(sin(yaw - cur), cos(yaw - cur))
	var yaw_rate := clampf(dy * turn, -3.0, 3.0)
	# Balance: the body rests on the legs that are left; down or collapsed it lies over.
	var roll := 0.0
	var pitch := 0.0
	var K := 7.0
	if legs.size() > 0 and (hug == null or _ragging()):
		var up := (q * UP).rotated(UP, -cur)
		var cur_pitch := atan2(up.z, up.y)
		var cur_roll := atan2(-up.x, up.y)
		if missing > 0 and not collapsed and stagger > 0.75 and not down_t > 0.0:
			down_t = 1.2 + missing * 0.6
		if down_t > 0.0:
			down_t -= dt
			roll = 1.25
			pitch = 0.1
			K = 5.0
		elif collapsed:
			roll = sin(gait * 0.8) * 0.08
			pitch = 0.12 + sin(gait * 1.6) * 0.1
			K = 4.0
		elif float(ai.get("rear", 0.0)) > 0.0:
			# Rearing: nose to the sky on the hind legs, then pitching forward onto the prey.
			pitch = -0.95 if float(ai.rear) > 0.4 else 0.35
			K = 6.0
		elif _ragging():
			# Beating a man (_rag_doll): up on its hind legs with him over its head, then thrown
			# forward over him onto the sand.
			pitch = RAG_REAR if String(hug.rag.ph) == "lift" else RAG_LEAN
			K = 9.0
		elif flying:
			var wfl := wing_fns()
			roll = -yaw_rate * 0.25 + (wfl.y - wfl.x) * 0.6   # a hurt wing drops that side
			pitch = 0.35 if ai.mode == "swoop" else -0.08
			K = 5.0
		else:
			if float(ai.get("stomp", 0.0)) > STOMP_DOWN:
				# Reared up on the hind legs, the forefeet in the air.
				pitch = -0.55 * clampf((STOMP_T - float(ai.stomp)) / 0.35, 0.0, 1.0)
				K = 5.0
			elif float(ai.get("stomp", 0.0)) > 0.0:
				pitch = 0.16   # and down, the front pitched onto the forefeet
				K = 10.0
			if stagger > 0.3:
				roll += sin(time * 9.0) * stagger * 0.2
			if Vector2(lv.x, lv.z).length() / S < 0.4:
				roll += 0.025 * sin(time * 0.7 + slot)
				pitch += 0.02 * sin(time * 0.5 + slot * 2)
		var rate_p := clampf((pitch - cur_pitch) * K, -6.0, 6.0)
		var rate_r := clampf((roll - cur_roll) * K, -6.0, 6.0)
		var right_w := Vector3(cos(cur), 0, -sin(cur))
		var fwd_w := Vector3(sin(cur), 0, cos(cur))
		torso.angular_velocity = Vector3(right_w.x * rate_p + fwd_w.x * rate_r, yaw_rate, right_w.z * rate_p + fwd_w.z * rate_r)
	else:
		torso.angular_velocity = Vector3(0, yaw_rate, 0)
	for p in parts:
		if p != torso and not p.severed and not p.def.get("leg", false) and p.angular_velocity.length() > 9.0:
			p.angular_velocity = p.angular_velocity.normalized() * 9.0
	var down := down_t > 0.0
	var want := Vector3.ZERO
	var hurt: float = 0.0 if down else heavy * (0.5 + 0.5 * torso.function()) * (0.18 if collapsed else (maxf(0.25, pow(float(legs_left) / maxf(1.0, legs.size()), 1.5)) if missing > 0 else 0.4 + 0.6 * lp))
	hurt *= (slow_factor if slow_timer > 0.0 else 1.0) * (0.25 if net_timer > 0.0 else 1.0)
	# A bite is only as strong as the best head left to bite with; with no working head the beast
	# can neither see its prey nor attack it.
	var biters := biting_heads()
	var best_head := 0.0
	for h in biters:
		best_head = maxf(best_head, h.function())
	bite_power = base_bite * best_head
	if by_name.has("stinger") or by_name.has("clawL"):
		bite_power = maxf(bite_power, base_bite * 0.8 * maxf(fn_of(["stinger"]), fn_of(["claw"])))
	if species == "python" or species == "basilisk":
		hurt *= 0.35 + 0.65 * fn_of(["coil", "tailTip", "neck"])   # a cut-up body slithers badly
	elif species == "crocodile":
		hurt *= 0.6 + 0.4 * fn_of(["tail"])                       # the tail drives it through the water and the sand
	var t := target if heads_left().size() > 0 and (sp.get("multiHead", false) or part_ok(head, 0.1)) else null
	var to := Vector3.ZERO
	var dist := INF
	if t and t.alive:
		to = t.torso.global_position - pos
		to.y = 0
		dist = to.length()
		to = to.normalized()
	var coiling: bool = hug != null and hug.get("coil", false) and is_instance_valid(hug.target)
	if coiling:
		_coil(dt)
	var rolling: bool = hug != null and hug.get("roll", false) and is_instance_valid(hug.target)
	if rolling:
		_death_roll(dt)
	match "" if coiling or rolling else String(sp.ai):
		"hunter":
			want = _hunt(dt, t, to, dist, hurt, collapsed, legs_left, grounded, h_want, dist_g, mass)
			if float(ai.get("volley", 0.0)) > 0.0:
				want = Vector3.ZERO   # (it stands to fling its spikes)
			# A python that gets close throws its coils round the man even without a bite.
			if species == "python" and t and hug == null and coil_cool <= 0.0 and dist < 1.3 * S + 0.6 and fn_of(["coil"]) > 0.3 and rng.randf() < dt * 1.5 and _touching(t):
				_start_coil(t)
		"charger":
			if t:
				# Close to him with its head ready to swing: in at him, to where the tusks or horns
				# reach (from two strides off they swung at the air, and it stood by him for seconds
				# between charges with nothing landing: user).
				var reach_c: float = torso.half_ext.z + head.half_ext.z * 2.0 + 0.5
				var press: bool = ai.mode != "charge" and dist < 2.8 * S and dist > reach_c * 0.75 and _ready_to_strike(head) and horn_fn() > 0.2 and part_ok(head)
				if ai.mode == "aim":
					if press:
						want = to * float(sp.speed) * 0.4 * hurt
					if ai.t <= 0.0:
						# Broken horns shorten the run; hurt forelegs make it slower and wobblier.
						ai.mode = "charge"; ai.t = 1.6 * (0.55 + 0.45 * horn_fn()); ai.charge_yaw = atan2(to.x, to.z) + (1.0 - front_fn()) * rng.randf_range(-0.35, 0.35) + _aim_err()
					yaw = atan2(to.x, to.z)
				elif ai.mode == "charge":
					want = Vector3(sin(ai.charge_yaw), 0, cos(ai.charge_yaw)) * float(sp.speed) * hurt * (0.3 + 0.7 * front_fn())
					if ai.t <= 0.0:
						ai.mode = "recover"; ai.t = 1.4 * (1.0 - 0.5 * fury)
						if dist < 2.4 * S:
							ai.t = 0.5   # (ended on him: a step back to swing its head, not a long retreat)
				else:
					want = to * float(sp.speed) * 0.4 * hurt if press else -to
					yaw = atan2(to.x, to.z)
					if ai.t <= 0.0:
						ai.mode = "aim"; ai.t = (0.8 + rng.randf()) * (1.0 - 0.5 * fury)
						# Still close to him: no long stare before it goes again (a boar stood by a
						# man nine seconds, backing, staring and shoving, without a blow: user).
						if dist < 2.4 * S:
							ai.t = minf(float(ai.t), 0.35 + rng.randf() * 0.3)
		"hugger":
			if hug != null:
				_squeeze(dt)
			elif t:
				yaw = atan2(to.x, to.z)
				if ai.mode == "recover":
					want = -to * 1.5
					if ai.t <= 0.0:
						ai.mode = "stalk"
				elif float(ai.get("rear", 0.0)) > 0.0:
					# Up on the hind legs, forepaws raised over the man; then down on him, both
					# paws raking as the weight comes down.
					ai.rear = float(ai.rear) - dt
					want = to * (2.6 if dist > 1.0 * S else 1.2) * hurt   # it comes on at him on its hind legs
					if ai.rear < 0.4 and not ai.get("slammed", false):
						ai.slammed = true
						for n in ["legFL", "legFR"]:
							if by_name.has(n) and not leg_gone(by_name[n]):
								_strike(by_name[n], 0.45, 0.0, [], 0.0)
								var lo := lower_of(by_name[n])
								if lo:
									lo.apply_central_impulse(((t.torso.global_position - lo.global_position).normalized() + Vector3(0, -0.6, 0)) * 26.0 * S)
						torso.apply_central_impulse((to + Vector3(0, -0.4, 0)) * mass * 2.2)
					if ai.rear <= 0.0:
						ai.mode = "stalk"
						ai.bite_cool = 1.2
				else:
					want = to * float(sp.speed) * hurt * (0.4 + 0.6 * nerve)
					if (species == "bear" or species == "gorilla") and dist < 1.4 * S and float(ai.get("rear_cool", 0.0)) <= 0.0 and hind_fn() > 0.5 and front_fn() > 0.35:
						ai.rear = 1.15
						ai.rear_cool = (4.0 + rng.randf() * 2.0) / nerve * (1.0 - 0.4 * fury)
						ai.slammed = false
						for n in ["legFL", "legFR"]:
							if by_name.has(n) and not leg_gone(by_name[n]):
								_strike(by_name[n], 0.7, 0.0, [], 0.0)
					elif dist < 1.5 * S and ai.bite_cool <= 0.0 and front_fn() > 0.35 and part_ok(head, 0.15) and not _paws_on(t, 0.05).is_empty():
						if rng.randf() > nerve:
							ai.bite_cool = 0.6   # (cowed, it does not dare take hold this time)
						else:
							hug = {"target": t, "t": 3.0, "tick": 0.3, "stagger0": stagger}   # a hand on him: the hold
							for n in ["legFLLo", "legFRLo"]:
								var fist: VoxelPart = by_name.get(n)
								if fist and not fist.severed:
									# Only a fist that is on him now takes hold (one in the air holds nothing:
									# a joint made from a fist a stride off his arm wrenched the elbow apart).
									var on: VoxelPart = Combat.current.touch_by(fist, t, 0.02) if Combat.current else null
									if on and Social.box_distance(on, fist.global_position) < maxf(fist.half_ext.x, maxf(fist.half_ext.y, fist.half_ext.z)) + 0.05:
										_hold(fist, on, fist.global_position)
										fist.set_meta("gripped", true)
		"wanderer":
			if not ai.has("goal") or ai.t <= 0.0 or Vector2(ai.goal.x - pos.x, ai.goal.z - pos.z).length() < 0.6:
				var a := rng.randf() * TAU
				var r := 2.0 + rng.randf() * 7.0
				ai.goal = Vector3(sin(a) * r, 0, cos(a) * r)
				ai.t = 3.0 + rng.randf() * 3.0
			want = Vector3(ai.goal.x - pos.x, 0, ai.goal.z - pos.z).normalized() * float(sp.speed)
			yaw = atan2(want.x, want.z)
		"path":
			var ang := atan2(pos.x, pos.z) + 0.25
			want = (Vector3(sin(ang) * 6.0, 0, cos(ang) * 6.0) - Vector3(pos.x, 0, pos.z)).normalized() * float(sp.speed) * hurt
			yaw = atan2(want.x, want.z)
			# A mammoth does not keep to its circle: it goes for whoever is in the arena with it,
			# and now and then charges, trumpeting, tusks first.
			if (species == "mammoth" or species == "elephant") and t and dist < 18.0 * S:
				ai.charge_t = float(ai.get("charge_t", 0.0)) - dt
				if float(ai.charge_t) < -3.5 * (1.0 - 0.5 * fury) and dist > 0.8 * S:
					ai.charge_t = 2.2
					ai.charge_err = _aim_err()
					ai.charge_rammed = false
					if on_roar.is_valid():
						on_roar.call(self)
				var spd := float(sp.speed) * (2.5 if float(ai.charge_t) > 0.0 else 1.5)
				want = (to.rotated(Vector3.UP, float(ai.get("charge_err", 0.0))) if float(ai.charge_t) > 0.0 else to) * spd * hurt
				yaw = atan2(to.x, to.z)
				# A charge at full tilt that meets him knocks him off his feet, once (it shoved
				# him on ahead of its head, never under it, and the feet never came down on him).
				if float(ai.charge_t) > 0.0 and not ai.get("charge_rammed", false) and Vector2(lv.x, lv.z).length() > 2.0:
					ai.ram_t = maxf(float(ai.get("ram_t", 0.0)), 0.1)
			# Close enough that the forefeet, coming down ahead of the chest, land on him.
			if t and float(ai.get("charge_t", 0.0)) <= 0.0 and dist < torso.half_ext.z * 1.5 + 0.9 * S * 0.5 and ai.bite_cool <= 0.0 and Vector3(sin(cur), 0, cos(cur)).dot(to) > 0.3 and leg_power() > 0.4:
				ai.bite_cool = 4.5 * (1.0 - 0.4 * fury)
				ai.stomp = STOMP_T   # up on the hind legs, forefeet and trunk raised: then it comes down
				ai.stomped = false
				if on_strike.is_valid():
					on_strike.call(self, head)
			if ai.get("stomp", 0.0) > 0.0:
				ai.stomp -= dt
				# It walks up on him on its hind legs, as fast as brings the forefeet (ahead of the
				# chest) over him by the time they come down: at a walk they fell yards short.
				var reach := maxf(0.0, dist - torso.half_ext.z * 1.2)
				want = to * minf(3.0 * S, reach / maxf(0.15, float(ai.stomp) - STOMP_DOWN)) * hurt if float(ai.stomp) > STOMP_DOWN else Vector3.ZERO
				if float(ai.stomp) <= STOMP_HIT and not ai.get("stomped", false):
					ai.stomped = true
					torso.apply_central_impulse(Vector3(0, -1.0, 0) * mass * 2.5)   # the whole weight brought down
					_stomp()
			_trample(dt, lv)
	# Every beast that runs can run a man down, and one that has no bite, sting or fire left
	# still has its weight: it charges and rams him with it.
	if sp.ai != "path" and legs.size() > 0 and disarmed():
		_trample(dt, lv)
	_ram(dt)
	var moving := want.length_squared() > 0.05
	if grounded and stagger < 0.5 and not down:
		var kk := ((6.5 if float(ai.get("charge_t", 0.0)) > 0.0 else 3.0) if sp.ai == "path" else 6.0) * (0.6 if legs.size() > 0 and not collapsed else 1.0)
		torso.apply_central_impulse(Vector3(want.x - lv.x, 0, want.z - lv.z) * mass * kk * dt)
	_abilities(dt, t, to, dist, cur)
	_animate(dt, moving, yaw_rate, to, dist, cur)
	if species == "hydra":
		_regrow(dt)
	_drive_legs(dt, Vector2(lv.x, lv.z).length(), collapsed, down, moving)
	# The legs step as fast as the ground goes by: each foot down covers the ground the body
	# travels in that half stride, so it stands while the body goes over it (at a fixed pace
	# per speed the long-bodied, short-legged ones dragged their feet along the sand).
	var spd := Vector2(lv.x, lv.z).length()
	var sweep := 2.0 * leg_len() * sin(stride_amp(spd))
	gait_rate = maxf(maxf(1.2, spd) * 4.6 / S, PI * spd / maxf(0.08, sweep)) if moving else 0.0
	gait += dt * gait_rate

func _hunt(dt: float, t, to: Vector3, dist: float, hurt: float, collapsed: bool, legs_left: int, grounded: bool, h_want: float, dist_g: float, mass: float) -> Vector3:
	var want := Vector3.ZERO
	if t == null:
		return want
	yaw = atan2(to.x, to.z)
	var spd: float = float(sp.speed)
	if sp.get("flies", false) and not flying:
		ai.fly_cool -= dt
		if not collapsed and legs_left == legs.size() and can_fly() and (ai.mode == "stalk" or ai.mode == "recover") and ai.fly_cool <= 0.0:
			flying = true
			ai.mode = "fly"; ai.t = 2.0; ai.alt = 2.4 * S; ai.fly_t = (4.0 + rng.randf() * 2.0) if species == "dragon" else (6.0 + rng.randf() * 3.0)   # a short flight: it is down on him again soon (the dragon's shortest: one swoop)
			return want
	if flying:
		ai.fly_t -= dt
		var wfl := wing_fns()
		if minf(wfl.x, wfl.y) < 0.35:
			# Not enough wing left to stay up: down it comes, and fights on the ground.
			flying = false
			ai.mode = "stalk"; ai.t = 1.0; ai.fly_cool = 999.0 if wings.any(func(w): return w.severed) else 12.0
			return want
		if ai.mode == "fly":
			var r := 4.5 * S
			var tangent := Vector3(-to.z, 0, to.x) * float(ai.circle)
			want = tangent * spd * 0.9 + to * (3.0 if dist > r * 1.3 else (-3.0 if dist < r * 0.8 else 0.0))
			ai.alt = 2.4 * S * minf(1.0, 0.4 + minf(wfl.x, wfl.y))
			if ai.t <= 0.0 and dist < r * 1.5:
				ai.mode = "swoop"; ai.t = 2.2
				ai.swoop_kind = "fire" if sp.breath != null and ai.breath_cool <= 0.0 and can_breathe() else "dive"
			if ai.fly_t <= 0.0:
				ai.mode = "landing"; ai.alt = 0.3; ai.t = 2.0
		elif ai.mode == "swoop":
			want = to * spd * 1.4
			ai.alt = (1.6 if ai.swoop_kind == "fire" else 0.75) * S
			if ai.swoop_kind == "fire" and dist < float(sp.breathRange) * S * 0.7:
				ai.breath_cool = 6.0
				_breathe()
				ai.mode = "fly"; ai.t = 2.0 + rng.randf() * 2.0; ai.circle = -ai.circle
			elif ai.t <= 0.0:
				ai.mode = "fly"; ai.t = 2.0 + rng.randf() * 2.0; ai.circle = -ai.circle
		elif ai.mode == "landing":
			want = -to * spd * 0.4
			if (grounded and dist_g < h_want + 0.1) or ai.t <= 0.0:
				flying = false
				ai.mode = "stalk"; ai.t = 1.0; ai.fly_cool = (20.0 + rng.randf() * 8.0) if species == "dragon" else (14.0 + rng.randf() * 6.0)
		return want
	var side := Vector3(-to.z, 0, to.x) * float(ai.circle)
	var tw = t.weapons.get("R") if t.get("weapons") else null
	var swing: float = tw.linear_velocity.length() if tw else 0.0
	if (ai.mode == "charge" or ai.mode == "crouch" or ai.mode == "feint") and stagger > 0.3:
		ai.mode = "recover"; ai.t = 0.7 + rng.randf() * 0.6; ai.circle = -ai.circle
	# A man under its chest a dragon cannot bite (no neck folds back beneath itself: a man with
	# a sword stood there and cut at it a whole bout, bitten once): it backs off a stride to
	# have him in front of its jaws, then goes for him.
	ai.room_cool = float(ai.get("room_cool", 0.0)) - dt
	if species == "dragon" and t and t.alive and by_name.has("neck") and not head.severed and not by_name.neck.severed and ["charge", "recover", "stalk", "snarl"].has(String(ai.mode)) and float(ai.room_cool) <= 0.0:
		var nb: Vector3 = torso.global_transform * by_name.neck.pa
		var flat := Vector2(t.torso.global_position.x - nb.x, t.torso.global_position.z - nb.z).length()
		if flat < 0.6 * by_name.neck.half_ext.y * 2.0:
			ai.mode = "room"; ai.t = 0.8; ai.room_cool = 2.5
	# Never a punching bag: a few seconds close in to him without going for him, it goes for him
	# (user: a beast did next to nothing a whole bout and let a man take it apart).
	if t and t.alive and dist < 2.2 * S and ["stalk", "snarl", "recover", "dodge"].has(String(ai.mode)):
		ai.near_t = float(ai.get("near_t", 0.0)) + dt
		if float(ai.near_t) > 2.5 and not disarmed():
			ai.near_t = 0.0
			ai.mode = "crouch"; ai.t = 0.3
	else:
		ai.near_t = 0.0
	match String(ai.mode):
		"stalk":
			var r: float = float(sp.stalkRadius) * S * (1.0 - 0.35 * fury)
			want = side * (3.2 if species == "tiger" else 2.2) + to * (2.0 if dist > r * 2.0 else (-1.5 if dist < r * 1.4 else 0.0))
			# Circling him it goes round the way a cat does, its body along its way and its head
			# turned to him (it faced him and slid round him sideways, its legs stepping fore and
			# aft under a body going sideways: user). Never more than two-thirds of a right angle
			# off him, so it is soon square to him again to spring. Only while it is going round or
			# in: one standing (held to the spot, or pouring its fire) keeps him square in front of
			# its jaws, and one backing off from him keeps its eyes and its teeth on him. (Its legs
			# under it, swinging fore and aft: a crocodile, a spider, a scorpion, legs spread out at
			# its sides, goes any way it likes.)
			if want.length() > 0.5 and want.dot(to) > -0.1 * want.length() and not disarmed() and not (breath_mark is Vector3) and Vector2(torso.linear_velocity.x, torso.linear_velocity.z).length() > 0.8 and _legs_under():
				var off := wrapf(atan2(want.x, want.z) - yaw, -PI, PI)
				yaw += clampf(off, -1.05, 1.05)
			ai.ambush_cool = float(ai.get("ambush_cool", 0.0)) - dt
			if disarmed():
				# Nothing to bite with: no circling at a distance, it comes straight on and
				# throws its weight at him as soon as it is close.
				want = to * spd * hurt * 0.8
				if dist < 2.5 * S and ai.t > 0.2:
					ai.t = 0.2
			if swing > 4.5 and dist < 2.8 * S and ai.dodge_cool <= 0.0:
				ai.mode = "dodge"; ai.t = 0.35; ai.dodge_cool = 1.4
			elif sp.breath != null and ai.breath_cool <= 0.0 and can_breathe() and dist < float(sp.breathRange) * S * 0.8 and dist > 1.5 * S:
				ai.mode = "breathe"; ai.t = 0.7
				if species == "dragon" and on_roar.is_valid():
					on_roar.call(self)   # the roar before the fire: the warning to run
			elif species == "dragon" and sp.breath != null and ai.breath_cool <= 0.0 and can_breathe() and dist <= 1.5 * S and dist > 0.6 * S:
				# Too close to pour fire (over a man at its feet it would fold its neck under
				# itself): it backs off a stride, head up and roaring, and pours (it hardly ever
				# breathed: close in, it only ever charged).
				ai.mode = "backstep"; ai.t = 1.2
				if on_roar.is_valid():
					on_roar.call(self)
			elif species == "tiger" and t and t.get("yaw") != null and ai.bite_cool <= 0.0 and float(ai.ambush_cool) <= 0.0 and dist < r * 1.8 and not disarmed() and hind_fn() > 0.45 and Vector3(sin(float(t.yaw)), 0, cos(float(t.yaw))).dot(-to) < -0.1:
				# Round on his blind side (behind his shoulder): it springs from there, at once.
				ai.mode = "crouch"; ai.t = 0.25; ai.ambush_cool = 3.5
			elif species == "manticore" and float(ai.get("volley_cool", 2.0)) <= 0.0 and dist < 1.6 * S and part_ok(by_name.get("stinger"), 0.2) and fn_of(["tail"]) > 0.3 and hind_fn() > 0.45:
				# Pressed close, the manticore springs back off him, wings half spread, to fling its
				# spikes (it only ever loosed them from a distance a man fighting it never gave it:
				# up close it was a lion with a tail, user).
				ai.mode = "backstep"; ai.t = 0.6
				torso.apply_central_impulse(Vector3(-to.x * mass * 3.2, mass * 1.4, -to.z * mass * 3.2))
			elif ai.t <= 0.0:
				var roll := rng.randf()
				# A dragon does not dance about: it comes on (a feint only now and then, no snarling
				# from a distance), and every charge is told by the crouch and the roar before it.
				# (A furious beast neither feints nor snarls.)
				var feint_k := (0.1 if species == "dragon" or species == "tiger" else 0.25) * (1.0 - fury)
				var snarl_k := feint_k + (0.0 if species == "dragon" else (0.05 if species == "tiger" else 0.15)) * (1.0 - fury)
				if roll < feint_k:
					ai.mode = "feint"; ai.t = 0.3
				elif roll < snarl_k:
					ai.mode = "snarl"; ai.t = 0.5
				elif disarmed():
					# Jaws broken, fire gone: all it has left is its weight, so it charges.
					ai.mode = "crouch"; ai.t = 0.45
					if on_roar.is_valid() and rng.randf() < 0.5:
						on_roar.call(self)
				elif hind_fn() < 0.45 or (injury > 0.6 and fury <= 0.0):
					ai.mode = "feint"; ai.t = 0.4   # too hurt to pounce: it rushes in on the ground
				else:
					ai.mode = "crouch"; ai.t = 0.45
		"feint":
			want = to * spd * hurt * 0.8
			if ai.t <= 0.0:
				ai.mode = "recover"; ai.t = 0.5
		"rest":
			# Winded (BOSS_WIND): it backs off to three of its lengths and stands there, going slowly round him.
			want = -to * spd * hurt * 0.5 if dist < 3.0 * S else side * 0.5
			if ai.t <= 0.0:
				ai.mode = "stalk"; ai.t = 0.8; ai.toil = 0
		"room":
			want = -to * spd * hurt * 0.9
			if ai.t <= 0.0:
				ai.mode = "charge"; ai.t = 1.5
				ai.bite_cool = minf(float(ai.bite_cool), 0.0)
		"backstep":
			want = -to * spd * hurt * 0.8
			if species == "manticore":
				if ai.t <= 0.0:
					ai.mode = "stalk"; ai.t = VOLLEY_WIND + 0.3
					_start_volley()
			elif dist > 1.6 * S or ai.t <= 0.0:
				ai.mode = "breathe"; ai.t = 0.7
		"breathe":
			# It fills its chest standing, then comes on a step with the fire, head out at the prey.
			# It fills its chest standing, then comes on a step with the fire; close in it stands
			# and pours (over a man at its feet it would only fold its neck under itself).
			want = to * spd * hurt * (0.0 if ai.t > 0.4 or dist < 2.2 * S else 0.5)
			if ai.t <= 0.0:
				ai.mode = "stalk"; ai.t = (0.5 + rng.randf() * 0.5) if species == "dragon" else (1.0 + rng.randf()); ai.breath_cool = 4.5 if species == "dragon" else 7.0
				_breathe()
		"snarl":
			if ai.t <= 0.0:
				ai.mode = "stalk"; ai.t = (0.6 + rng.randf() * 0.8) if species == "tiger" else 1.0 + rng.randf() * 1.5
		"crouch":
			if ai.t <= 0.0:
				ai.mode = "charge"; ai.t = 2.5
				if species == "dragon" and on_roar.is_valid() and rng.randf() < 0.6:
					on_roar.call(self)
		"dodge":
			want = side * spd * hurt
			if ai.t <= 0.0:
				ai.mode = "stalk"; ai.t = 0.6 + rng.randf()
		"charge":
			want = to * spd * hurt
			# A man down is let be a moment (a chance to get up); one who cannot stand at all
			# (his legs gone) is prey still: the beast goes in, else it circled a legless man
			# for ever.
			if t.state != "stand" and t.alive and (t.can_stand() if t.has_method("can_stand") else true):
				ai.mode = "stalk"; ai.t = 1.0 + rng.randf(); ai.bite_cool = maxf(ai.bite_cool, 1.2); ai.circle = -ai.circle
			elif _in_bite_reach(t, dist) and ai.bite_cool <= 0.0:
				_lunge(to, mass, collapsed)
				# A hurt hunter backs off longer; a furious one sooner; a boss that presses, less (PRESS).
				ai.mode = "recover"; ai.t = (1.1 * (1.0 + injury * 1.5) if fury <= 0.0 else 1.1 * (1.0 - 0.5 * fury)) * float(PRESS.get(species, 1.0))
			elif ai.t <= 0.0:
				ai.mode = "stalk"; ai.t = 1.0 + rng.randf() * 1.5
		_:
			want = to * spd * hurt * 0.6 if ai.t > 0.7 else to * -2.0 + side * 1.2
			if ai.t <= 0.0 and species == "dragon" and sp.breath != null and ai.breath_cool <= 0.0 and can_breathe() and dist > 0.6 * S and dist < float(sp.breathRange) * S * 0.8:
				# Its fire ready as it comes out of a lunge, the dragon pours it before anything
				# else (a bout went by between charges and flights with a single flame).
				ai.mode = "backstep" if dist <= 1.5 * S else "breathe"
				ai.t = 1.2 if ai.mode == "backstep" else 0.7
				if on_roar.is_valid():
					on_roar.call(self)
			elif ai.t <= 0.0 and int(ai.get("toil", 0)) >= BOSS_WIND:
				ai.mode = "rest"; ai.t = BOSS_REST
			elif ai.t <= 0.0:
				ai.mode = "crouch" if rng.randf() < (0.6 if species == "tiger" else 0.4) else "stalk"
				ai.t = 0.45 if ai.mode == "crouch" else ((0.6 + rng.randf() * 0.8) if species == "tiger" else 1.0 + rng.randf() * 1.5)
				ai.circle = -ai.circle
	return want

## Close enough to bite: a head on a long neck (a dragon's) is judged by where the head is,
## not the body: from the body's distance it snapped at the air two metres short of the man.
func _in_bite_reach(t, dist: float) -> bool:
	# A crocodile's jaws are most of its own length out in front of it, and more grown as it
	# stands now: judged from its body, it had run its snout into him before ever it lunged, and the
	# snap of its jaws, the snout already against him, was no blow at all. (It bit by touching him
	# instead, near forty times in half a minute: Combat.) From the jaws: a stride of sand to snap
	# across.
	if species == "crocodile" and t.get("torso") and not head.severed:
		var dm: Vector3 = t.torso.global_position - mouth_point()
		return Vector2(dm.x, dm.z).length() < 0.4 + 0.35 * S
	if by_name.has("neck") and not sp.get("multiHead", false) and t.get("torso") and not head.severed:
		# Over the ground: the head is held high and strikes down onto him.
		var d: Vector3 = t.torso.global_position - head.global_position
		return Vector2(d.x, d.z).length() < 0.7 + 0.25 * S
	return dist < 1.1 + 0.6 * S

## Whether it walks on legs under it that swing fore and aft (a cat's, a hound's, a bear's), not
## spread out at its sides (a crocodile's, a spider's) or on none.
func _legs_under() -> bool:
	if legs.is_empty():
		return false
	for l in legs:
		if absf(float(l.def.get("splay", 0.0))) >= 0.3:
			return false
	return true

func _lunge(to: Vector3, mass: float, collapsed: bool) -> void:
	if boss and not PRESS.has(species):
		ai.toil = int(ai.get("toil", 0)) + 1
	if fury > 0.0:
		to = to.rotated(Vector3.UP, _aim_err())   # thrown wide, in its fury
	var k: float = float(sp.lunge) * (0.15 if collapsed else 1.0) * (1.0 - 0.5 * injury * (1.0 - fury)) * (0.35 + 0.65 * hind_fn())
	# A head held high on a long neck bites down at him: the lunge threw it on and up with the
	# body, and every bite a dragon made at the end of a charge snapped at the air a body's
	# height over the man (24 lunges, none landed). The neck is given the time to bring it down.
	var tt = target if target != null and is_instance_valid(target) and target.get("torso") else null
	# (The dragon's alone: an ostrich's lunge keeps its hop.)
	var high: bool = species == "dragon" and tt != null and by_name.has("neck") and not head.severed and head.global_position.y > tt.torso.global_position.y + 0.6
	torso.apply_central_impulse(Vector3(to.x * mass * k, mass * (0.2 if collapsed or high else 1.2), to.z * mass * k))
	ai.lunged_at = time
	if disarmed():
		ai.ram_t = 0.8   # nothing to bite with: the body itself is the blow
	for h in biting_heads():
		if high and h == head:
			_strike(h, 0.6, 0.0, [h, (tt.torso.global_position - h.global_position).normalized() * 4.0 * h.mass], 0.0)
		else:
			_strike(h, 0.35, 0.0, [h, Vector3(to.x * 40.0 * S, 15.0 * float(sp.get("lungeUp", 1.0) if sp.get("lungeUp", 0) else 1.0), to.z * 40.0 * S)], 0.0)
	ai.bite_cool = float(sp.cooldown) * STRIKE_PACE * (1.0 + injury * (1.0 - fury)) * (1.0 - 0.35 * fury)

const RAM_FELLS := 3.0   # (of his weight: a beast this much heavier bowls him over with its ram)

## What a body weighs as the engine has it (its parts still on it).
static func _weight(c) -> float:
	var w := 0.0
	for p in c.parts:
		if not p.severed:
			w += (p as RigidBody3D).mass
	return w

## The ram: a beast with no bite left throws its weight at him; what it hits, it hits as hard as
## the contact (the impulse the engine put through him), and he goes down under a heavy one.
func _ram(dt: float) -> void:
	ai.ram_t = float(ai.get("ram_t", 0.0)) - dt
	if ai.ram_t <= 0.0 or Combat.current == null:
		return
	var t = target
	if t == null or not is_instance_valid(t) or not t.alive or not _touching(t, 0.25):
		return
	var part: VoxelPart = Combat.current.touch_part(self, t, 0.25)
	if part == null or part.severed:
		return
	ai.ram_t = 0.0
	if float(ai.get("charge_t", 0.0)) > 0.0:
		ai.charge_rammed = true
	var J := clampf(_touch_force(t) * 0.005, 8.0, 28.0) * harm_k
	var dir: Vector3 = (t.torso.global_position - torso.global_position)
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD
	var at: Vector3 = part.global_position - dir * part.half_ext.z
	var was: bool = t.alive
	var res: Dictionary = t.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": at, "dir": dir, "heavy": 0.8})
	t.last_attacker = self
	# Off his feet under a beast RAM_FELLS times his weight (a boar, a lion, a bear) or a charge at
	# full tilt; a lighter one's ram (a hyena's, a wolf's, its jaws gone) rocks him, and blow on blow
	# may yet put him down (a hyena felled him at every touch: user).
	var heavy: bool = _weight(self) >= RAM_FELLS * _weight(t) or float(ai.get("charge_t", 0.0)) > 0.0
	if t.has_method("fall") and t.state == "stand":
		if heavy:
			t.fall(1.2, true)
		elif t.get("stagger") != null:
			t.stagger = minf(1.0, float(t.stagger) + 0.3 * clampf(J / 18.0, 0.5, 1.4))
			if t.has_method("daze"):
				t.daze(0.25)
	Combat.current.hit.emit({"kind": "hit", "p": at, "dir": dir, "J": J, "type": "blunt", "char": t, "part": part, "attacker": self, "res": res, "killed": was and not t.alive, "ram": true})
	ai.bite_cool = maxf(float(ai.bite_cool), 1.0)

## A python round a man (character.js has no constrictor; this is new): its coils wrap the
## body and close on it. The squeeze is a force, the snake's weight and the pull of its muscle,
## on the chest it is wrapped round: the pressure that makes crushes ribs, stops the breath and
## pins the arms, and grows as the coils tighten. He can wrench free while he still has the
## strength (his stamina and his blows on the coils).
func _start_coil(c) -> void:
	hug = {"target": c, "t": 7.0, "tick": 0.25, "stagger0": stagger, "coil": true, "tight": 0.0}
	if c.has_method("fall") and c.state == "stand":
		c.stagger = minf(1.0, c.stagger + 0.5)

func _coil(dt: float) -> void:
	var tgt = hug.target
	hug.t -= dt
	hug.tick -= dt
	hug.tight = minf(1.0, float(hug.tight) + dt / 2.5)
	var tc: Vector3 = tgt.torso.global_position
	# The spiral sits on the sand, on a man lying in it: centred on his chest where it is, the
	# coils lifted him, the spiral rose with him, and the two climbed into the sky together.
	tc.y = minf(tc.y, ground_level + 0.55 * tgt.S)
	var r: float = tgt.torso.half_ext.x * 1.25 + 0.06 * S
	var coils: Array = parts.filter(func(p): return (String(p.part_name).begins_with("coil") or p.part_name == "tailTip" or p == torso) and not p.severed)
	var i := 0
	for p in coils:
		# Each segment is pulled onto its turn of a spiral round his chest.
		var a: float = time * 0.6 + i * 2.1
		var at: Vector3 = tc + Vector3(cos(a) * r, -0.25 * tgt.S + i * 0.16 * tgt.S, sin(a) * r)
		var err: Vector3 = at - p.global_position
		var imp: Vector3 = (err * 60.0 - p.linear_velocity * 8.0) * p.mass * dt
		imp.y = minf(imp.y, 0.0)   # the coils never heave upward: gravity and the ground hold them
		p.apply_central_impulse(imp)
		i += 1
	# The squeeze: what the coils actually bear on him, read off the physics (the impulse their
	# contacts put through him each step, the muscle pulling them tight on top of their weight),
	# over the area of chest they cover.
	var muscle := fn_of(["coil"]) * (0.4 + 0.6 * float(hug.tight))
	var force := _touch_force(tgt) * (0.6 + 1.4 * muscle)
	var area: float = 2.0 * PI * r * (0.16 * tgt.S * coils.size())
	var pressure := force / maxf(0.05, area)          # N/m^2
	# He is held: no breath, arms pinned to his sides.
	tgt.stamina = maxf(0.0, tgt.stamina - pressure * 0.004 * dt)
	# He is not nailed to the spot: with breath left he keeps his feet and can tear away (the
	# coils drag on him); only tight coils on a winded man bring him down.
	var fresh: bool = tgt.stamina >= 35.0
	tgt.stagger = minf(tgt.stagger, 0.5) if fresh else maxf(tgt.stagger, 0.6)
	if tgt.state == "stand" and float(hug.tight) > 0.5 and not fresh:
		tgt.fall(2.0, true)
	if hug.tick <= 0.0 and tgt.alive and _touching(tgt, 0.6):
		hug.tick = 0.45
		var J := clampf(pressure / 220.0, 3.0, 45.0) * harm_k
		# Where the coils bear on him hardest (the physics' contact), of the chest and the arms
		# pinned to it that they are wound round; not a part picked at random.
		var part: VoxelPart = Combat.current.touch_part(self, tgt, 0.6)
		if part == null or part.severed or not (part == tgt.torso or part == tgt.by_name.get("upperArmR") or part == tgt.by_name.get("upperArmL")):
			part = tgt.torso
		var at2: Vector3 = part.global_position + (part.global_position - tc).normalized() * part.half_ext.x
		var res: Dictionary = tgt.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 0.4, "sharpness": 0.0, "point": at2, "dir": (tc - at2).normalized(), "crush": minf(0.09, 0.02 + J * 0.0015) if J > 18.0 else 0.0})
		tgt.last_attacker = self
		if Combat.current:
			Combat.current.hit.emit({"kind": "hit", "p": at2, "dir": (tc - at2).normalized(), "J": J, "type": "blunt", "char": tgt, "part": part, "attacker": self, "res": res, "killed": not tgt.alive})
	# Wrenched free: his struggle (what breath he has left), blows that stagger the snake, or
	# coils too cut up to hold.
	var escape: float = tgt.stamina / 100.0 * float(tgt.mods.get("strength", 1.0)) * 0.04 * dt * 60.0 / maxf(0.3, muscle)
	# Running (or crawling, or just straining) away pulls the coils off him: the harder he
	# pulls away, the sooner, and the coils slacken as he does.
	var away: Vector3 = tgt.torso.global_position - torso.global_position
	away.y = 0.0
	var run_off := 0.0
	if away.length_squared() > 0.01:
		var tv: Vector3 = tgt.torso.linear_velocity - torso.linear_velocity
		var lm: Vector3 = tgt.get("last_move") if tgt.get("last_move") is Vector3 else Vector3.ZERO
		run_off = maxf(0.0, Vector3(tv.x, 0, tv.z).dot(away.normalized()) / 1.5) + maxf(0.0, lm.dot(away.normalized()))
	escape *= 1.0 + 6.0 * minf(1.5, run_off) * (0.4 + 0.6 * tgt.stamina / 100.0)
	if run_off > 0.5:
		hug.tight = maxf(0.0, float(hug.tight) - dt * 0.8 * minf(1.5, run_off))
	# (A snake just wrapped round him is not shaken off by the first knock: only after a second.)
	if hug.t <= 0.0 or not tgt.alive or (hug.t < 6.0 and stagger > float(hug.stagger0) + 0.45) or fn_of(["coil"]) < 0.25 or rng.randf() < escape * dt or (hug.t < 6.0 and not _touching(tgt, 1.0)):
		_release_coil()   # (the coils off him, he is out of them)

func _release_coil() -> void:
	if hug != null and hug.get("coil", false):
		hug = null
		_free_holds()
		coil_cool = 4.0
		ai.mode = "recover"
		ai.t = 1.2

func _squeeze(dt: float) -> void:
	hug.t -= dt
	hug.tick -= dt
	var tgt = hug.target
	if hug.has("rag"):
		_rag_doll(dt, tgt)
		return
	# Only the arms hold and crush: a paw or a fist on him (its belly against him is no squeeze).
	var paws := _paws_on(tgt, 0.5)
	var held := not paws.is_empty()
	if hug.tick <= 0.0 and tgt.alive and held:
		hug.tick = 0.5
		# The arms' force on him, read off the physics of their contacts.
		var on: VoxelPart = Combat.current.touch_by(paws[0], tgt, 0.5) if Combat.current else tgt.torso
		var J := clampf(_touch_force(tgt) * 0.004, 3.0, 20.0) * harm_k
		var p: Vector3 = on.global_position
		tgt.apply_hit(on, {"impulse": J, "type": "blunt", "hardness": 0.5, "sharpness": 0.0, "point": p, "dir": (torso.global_position - p).normalized()})
		tgt.last_attacker = self
	if not held and hug.t < 2.6:
		# He got out of its arms: nothing in them, the hold is over.
		hug = null
		_free_holds()
		ai.bite_cool = 2.0
		ai.mode = "recover"
		ai.t = 1.0
		return
	# The gorilla does not squeeze for long: a hand on an arm, a hand on a leg, and it lifts the man
	# over its head and beats him on the sand like a rag doll (_rag_doll). The hand not yet on him
	# reaches for him (the arm's pull, like a blow's, only slower) and takes hold where it lands.
	if species == "gorilla":
		_ape_reach(tgt)
		# (A moment of the hold first, in which a blow that staggers the ape breaks it: user, "the
		# gorilla is so hard I have no idea".)
		if hug.t < RAG_AT and tgt.alive and not (tgt is Beast) and float(tgt.S) <= S * RAG_SIZE and _grip_for_beating():
			hug.rag = {"n": 0, "slams": RAG_SLAMS if rng.randf() < nerve else RAG_SLAMS - 1, "ph": "lift", "t": 0.0, "side": 1.0 if rng.randf() < 0.5 else -1.0, "peak": 0.0, "hit": false, "low": 0.0, "settle": 0.0, "drop": 0.0, "lost": 0.0, "at": torso.global_position}
			hug.t = 99.0   # (the beating ends the hold, not the clock)
			return
	if hug.t <= 0.0 or not tgt.alive or stagger > hug.stagger0 + 0.35 or front_fn() < 0.3 or not part_ok(head, 0.1):
		hug = null
		_free_holds()
		ai.bite_cool = 3.0
		ai.mode = "recover"
		ai.t = 1.5

## The forepaws (a bear's paws, the ape's fists) on him within `within` seconds: the arms a
## hold is made with.
func _paws_on(tgt, within: float) -> Array:
	var out := []
	for n in ["legFLLo", "legFRLo"]:
		var paw: VoxelPart = by_name.get(n)
		if paw and not paw.severed and Combat.current and Combat.current.touch_by(paw, tgt, within) != null:
			out.append(paw)
	return out

## In the hug, each of the ape's fists not yet on him is driven at the limb it will tear (the
## right fist at his left leg, the left at his right arm, or the other way about), and holds fast
## once it touches.
func _ape_reach(tgt) -> void:
	var tv: Vector3 = torso.linear_velocity
	for n in ["legFLLo", "legFRLo"]:
		var fist: VoxelPart = by_name.get(n)
		if fist == null or fist.severed:
			continue
		var on: VoxelPart = Combat.current.touch_by(fist, tgt, 0.05) if Combat.current else null
		if on:
			if not fist.get_meta("gripped", false) and Social.box_distance(on, fist.global_position) < maxf(fist.half_ext.x, maxf(fist.half_ext.y, fist.half_ext.z)) + 0.05:
				fist.set_meta("gripped", true)
				_hold(fist, on, fist.global_position)
			continue
		var want_part = tgt.by_name.get("thighL" if n == "legFRLo" else "upperArmR")
		if want_part == null or want_part.severed:
			want_part = tgt.torso
		var dir: Vector3 = (want_part.global_position - fist.global_position).normalized()
		var dv: Vector3 = dir * 3.5 * sqrt(S) - (fist.linear_velocity - tv)
		var acc := (dv / maxf(0.02, get_physics_process_delta_time() * 4.0)).limit_length(APE_PULL * 0.6 * sqrt(S))
		fist.apply_central_force(acc * fist.mass)
		torso.apply_central_force(-acc * fist.mass * 0.5)

## The gorilla's fists that are on him now (the physics' contacts), for the tearing.
func _fists_on(tgt) -> Array:
	var out := []
	for n in ["legFLLo", "legFRLo"]:
		var fist: VoxelPart = by_name.get(n)
		if fist and not fist.severed and Combat.current and Combat.current.touch_by(fist, tgt, 0.3) != null:
			out.append(fist)
	return out

## Whether it is beating a man it holds (_rag_doll).
func _ragging() -> bool:
	return hug != null and hug.has("rag")

## The fists with a hold on him: a joint to a part of his that is still his (a limb cut off the man
## leaves the fist with the limb alone).
func _holding() -> Array:
	var out := []
	for n in ["legFLLo", "legFRLo"]:
		var fist: VoxelPart = by_name.get(n)
		if fist == null or fist.severed or not fist.get_meta("gripped", false):
			continue
		var held = fist.get_meta("held") if fist.has_meta("held") else null
		if is_instance_valid(held) and not held.severed:
			out.append(fist)
	return out

## The point of the part held, in the part's own frame, that is nearest the fist, if the fist's box has
## it (within RAG_GRIP_GAP of the ape's size): where the hand is on him, in fact. Null if it is not.
func _grip_point(fist: VoxelPart, held: VoxelPart):
	var l: Vector3 = held.global_transform.affine_inverse() * fist.global_position
	var he: Vector3 = held.half_ext
	var pl := Vector3(clampf(l.x, -he.x, he.x), clampf(l.y, -he.y, he.y), clampf(l.z, -he.z, he.z))
	return pl if _grip_off(fist, held, pl) <= RAG_GRIP_GAP * S else null

## How far a point of the held part (in its own frame) is from the fist's box (m): nought on it.
static func _grip_off(fist: VoxelPart, held: VoxelPart, pl: Vector3) -> float:
	var f: Vector3 = fist.global_transform.affine_inverse() * (held.global_transform * pl)
	var fe: Vector3 = fist.half_ext
	return Vector3(maxf(0.0, absf(f.x) - fe.x), maxf(0.0, absf(f.y) - fe.y), maxf(0.0, absf(f.z) - fe.z)).length()

## The fists that hold him in a beating with the hand on him: the one point of him the hand took hold
## of (_grip_point) is still on the hand, within RAG_GRIP_GAP of the ape's size of it, however the
## joint is drawn out in a blow (user: the hand must touch the man it beats on the sand).
func _gripping() -> Array:
	var out := []
	for fist in _holding():
		var pl = fist.get_meta("grip_at") if fist.has_meta("grip_at") else null
		if pl != null and _grip_off(fist, fist.get_meta("held"), pl) <= RAG_GRIP_GAP * S:
			out.append(fist)
	return out

## It beats him with one hand, as one swings a rag doll by a limb: of the fists that have him, the one on
## the heavier part of him keeps him and the other lets go. (Two grips, each at a place of its own on his
## body, strained one against the other in the swing and were torn off him.) The grip is taken anew at the
## very point of him the hand touches, where the two meet: a joint made at the fist's middle left the
## part a hand's breadth off the fist, and as it swung it hung there in the air beside it (user: the
## hand must touch the man it beats). False, and nothing changed, if no hand has him by a point it is
## on yet.
func _grip_for_beating() -> bool:
	var fists := _holding()
	fists.sort_custom(func(a, b): return (a.get_meta("held") as VoxelPart).mass > (b.get_meta("held") as VoxelPart).mass)
	for f in fists:
		var held: VoxelPart = f.get_meta("held")
		var pl = _grip_point(f, held)
		if pl == null:
			continue
		for o in fists:
			if o != f:
				_unclasp(o)
		_unclasp(f)
		var at: Vector3 = held.global_transform * pl
		_hold(f, held, at)
		f.set_meta("gripped", true)
		f.set_meta("grip_at", pl)
		# (On the fist's side the joint is set on the fist itself, at the nearest point of it: the
		# hand closes on him, and what gap there was between the two is drawn shut.)
		var j = f.get_meta("hold_joint") if f.has_meta("hold_joint") else null
		if j is PinJoint3D:
			var lf: Vector3 = f.global_transform.affine_inverse() * at
			var fe: Vector3 = f.half_ext
			PhysicsServer3D.pin_joint_set_local_a((j as PinJoint3D).get_rid(), Vector3(clampf(lf.x, -fe.x, fe.x), clampf(lf.y, -fe.y, fe.y), clampf(lf.z, -fe.z, fe.z)))
		return true
	return false

## A fist lets go of what it holds (the other keeps its own hold).
func _unclasp(fist: VoxelPart) -> void:
	var j = fist.get_meta("hold_joint") if fist.has_meta("hold_joint") else null
	if j != null and is_instance_valid(j):
		holds.erase(j)
		j.queue_free()
	fist.set_meta("gripped", false)
	fist.set_meta("held", null)
	fist.set_meta("hold_joint", null)
	fist.set_meta("grip_at", null)

## Where the whole of a body is going: its parts' velocities by their masses.
static func _cm_velocity(f) -> Vector3:
	var p := Vector3.ZERO
	var m := 0.0
	for part in f.parts:
		if not part.severed:
			p += part.linear_velocity * part.mass
			m += part.mass
	return p / m if m > 0.0 else Vector3.ZERO

## Whether any part of him is down by the sand: within RAG_LOW of it.
func _on_sand(f) -> bool:
	for part in f.parts:
		if not part.severed and part.global_position.y - ground_level < RAG_LOW:
			return true
	return false

## The gorilla's beating (user: in place of tearing the man in two, it takes hold of him and bangs
## him on the sand like a rag doll). It has him by an arm and a leg; it lifts him up over its head
## (RAG_LIFT), brings him down on the sand in front of it (RAG_DOWN) and holds him there a moment
## (RAG_REST), side to side, RAG_SLAMS times (one less when its nerve is gone), and throws him aside;
## a man gone limp past any more (RAG_BORED) it drops sooner. He hangs limp in its fists the whole
## time; each landing is a blunt blow on his trunk and his skull by how hard he was stopped
## (_rag_land), the way a man thrown lands (Social._throw_land). The hold breaks as it always did: a
## blow that staggers the ape, its arms ruined, its head past use, the man dead.
func _rag_doll(dt: float, tgt) -> void:
	var rg: Dictionary = hug.rag
	var fists := _holding()
	# (The hand is on him the whole time. A blow's jerk draws the joint out for a moment; off him for
	# longer than RAG_GRIP_LOST, he is out of its hand and the beating is over. And the hand on him
	# is a touch, though the physics reports none between two bodies it holds together.)
	var on := _gripping()
	rg.lost = 0.0 if not on.is_empty() else float(rg.lost) + dt
	if Combat.current:
		for fist in on:
			var held: VoxelPart = fist.get_meta("held")
			Combat.current._note_touch(fist, held, 0.0)
			Combat.current._note_touch(held, fist, 0.0)
	if not tgt.alive or fists.is_empty() or float(rg.lost) > RAG_GRIP_LOST or stagger > float(hug.stagger0) + RAG_STAGGER or front_fn() < 0.3 or not part_ok(head, 0.1):
		_rag_end(tgt, false)
		return
	rg.t = float(rg.t) + dt
	tgt.fall(0.5, true)   # (limp: he cannot stand in the air, nor fight it)
	var carried: float = float(tgt.body_mass)
	var fwd: Vector3 = PD.quat_of(torso) * Vector3(0, 0, 1)
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 1e-4 else Vector3.FORWARD
	var side := Vector3(fwd.z, 0.0, -fwd.x) * float(rg.side)
	var sq := sqrt(S)
	var ramp := clampf(float(rg.t) / RAG_RAMP, RAG_RAMP_MIN, 1.0)
	match String(rg.ph):
		"lift":
			# Up and a little behind its head.
			for fist in fists:
				var at: Vector3 = fist.parent_part.global_position + Vector3.UP * RAG_TOP * S - fwd * 0.3 * S
				_rag_pull(fist, at, RAG_RISE_V * sq, carried, true, ramp)
			if float(rg.t) >= RAG_LIFT:
				rg.ph = "down"
				rg.t = 0.0
				rg.peak = 0.0
				rg.hit = false
				rg.settle = 0.0
		"down":
			# Brought down, through the sand's own height, in front and to one side.
			for fist in fists:
				var at: Vector3 = torso.global_position + fwd * RAG_REACH * S + side * 0.45 * S
				at.y = ground_level - 0.3
				_rag_pull(fist, at, RAG_FALL_V * sq, carried, false, ramp)
			# He lands when the sand stops him: his body, with a part of it down by the sand, going at
			# not much over half of the fastest it came down. How hard he lands is how much speed it
			# took off him, read off him as he stops (a moment is let pass for the whole of it: his
			# legs, his trunk, his head come down one after the other), and a slam that never meets
			# the sand lands no blow at all.
			var cmv: Vector3 = _cm_velocity(tgt)
			var v: float = cmv.length()
			if not rg.hit:
				if cmv.y < 0.0:
					rg.peak = maxf(float(rg.peak), v)
				if float(rg.peak) > RAG_HARD and v < float(rg.peak) * RAG_STOP and _on_sand(tgt):
					rg.hit = true
					rg.low = v
					rg.settle = 0.0
			else:
				rg.low = minf(float(rg.low), v)
				rg.settle = float(rg.settle) + dt
			if rg.hit and float(rg.settle) >= RAG_SETTLE or not rg.hit and float(rg.t) >= RAG_DOWN:
				rg.drop = float(rg.peak) - float(rg.low) if rg.hit else 0.0
				if rg.hit:
					_rag_land(tgt, float(rg.drop), int(rg.n) == 0)
				rg.n = int(rg.n) + 1
				rg.ph = "rest"
				rg.t = 0.0
		"rest":
			for fist in fists:
				_rag_pull(fist, fist.global_position + Vector3.DOWN * 0.2, 2.0 * sq, carried, true, 1.0)
			if float(rg.t) >= RAG_REST:
				# (Over: the slams it has in it, or a man gone limp past anything more: it drops what
				# is no sport.)
				if int(rg.n) >= int(rg.slams) or tgt.vitality() < RAG_BORED:
					_rag_end(tgt, true)
					return
				rg.ph = "lift"
				rg.t = 0.0
				rg.side = -float(rg.side)
	# (The ape stays where it stands: what the arms push back with, its feet take up, and the trunk
	# is held to the place it took hold of him at, as a spring with no overshoot.)
	var lvh := Vector3(torso.linear_velocity.x, 0.0, torso.linear_velocity.z)
	var off: Vector3 = (rg.at as Vector3) - torso.global_position
	off.y = 0.0
	torso.apply_central_force((off * RAG_ROOT * RAG_ROOT * 0.25 - lvh * RAG_ROOT) * torso.mass)
	# (Nothing of him goes faster than the arms could carry him.)
	for p in tgt.parts:
		if not p.severed and p.linear_velocity.length() > RAG_VMAX:
			p.linear_velocity = p.linear_velocity.normalized() * RAG_VMAX

## A fist driven to `at`: the arm's pull, as a blow's, with the man it holds hung on it. `ramp`: how
## much of its pull it is let at this moment (the grip is eased into the swing, not yanked).
func _rag_pull(fist: VoxelPart, at: Vector3, speed: float, carried: float, ease_in: bool, ramp: float) -> void:
	var tv: Vector3 = torso.linear_velocity
	var to: Vector3 = at - fist.global_position
	var want: Vector3 = to.normalized() * (minf(speed, to.length() * 8.0) if ease_in else speed)
	var acc: Vector3 = ((want - (fist.linear_velocity - tv)) / maxf(0.02, get_physics_process_delta_time() * 4.0)).limit_length(RAG_PULL * sqrt(S) * ramp)
	var f: Vector3 = acc * (fist.mass + carried)
	fist.apply_central_force(f)
	torso.apply_central_force(-f * RAG_BACK)

## He lands: a blunt blow on his trunk and, less, his skull, by how much speed the sand took off him
## (`drop`, m/s): the blow is the stopping, by the one law a man thrown lands by (Social.landing_blow).
## `first`: the one the feed is told of.
func _rag_land(tgt, drop: float, first: bool) -> void:
	var J := Social.landing_blow(drop)
	var was: bool = tgt.alive
	for pk in [[tgt.torso, 1.0], [tgt.head, 0.45]]:
		var part: VoxelPart = pk[0]
		if part == null or part.severed or not tgt.alive:
			continue
		var at: Vector3 = Social.landing_point(part, Vector3.DOWN)
		var res: Dictionary = tgt.apply_hit(part, {"impulse": J * pk[1], "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": at, "dir": Vector3.DOWN})
		tgt.last_attacker = self
		if Combat.current:
			Combat.current.hit.emit({"kind": "hit", "att_part": by_name.get("legFLLo"), "p": at, "dir": Vector3.DOWN, "J": J * pk[1], "type": "blunt", "char": tgt, "part": part, "attacker": self, "res": res, "killed": was and not tgt.alive, "rag": first and part == tgt.torso, "landing": true})
	if tgt.alive:
		tgt.concussion = minf(1.0, float(tgt.concussion) + 0.25 * J / 52.0)
		tgt.stamina = maxf(0.0, tgt.stamina - J * 0.5)
	if on_thump.is_valid():
		on_thump.call(self)
	if on_strike.is_valid():
		on_strike.call(self, head)

## The beating is over (or broken): the hold is let go, and a man still alive is thrown aside.
func _rag_end(tgt, thrown: bool) -> void:
	var away: Vector3 = tgt.torso.global_position - torso.global_position if is_instance_valid(tgt) else Vector3.FORWARD
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 1e-4 else Vector3.FORWARD
	hug = null
	_free_holds()
	if thrown and is_instance_valid(tgt) and tgt.alive:
		for p in tgt.parts:
			if not p.severed:
				p.linear_velocity = away * RAG_TOSS_V + Vector3(0, RAG_TOSS_UP, 0)
		tgt.fall(2.5, true)
	ai.bite_cool = 4.0
	ai.mode = "recover"
	ai.t = 2.0

## A crocodile's jaws close on a limb and do not let go: it rolls on its length with the limb
## held, wrenching it round until it comes away. He is dragged down and held while it rolls;
## he fights it: pulling away prises the jaws open and slows the roll (the more breath he has,
## the sooner), and a knock on the crocodile, or the limb coming off, ends it.
func _death_roll(dt: float) -> void:
	var tgt = hug.target
	var part: VoxelPart = hug.part
	hug.t -= dt
	hug.tick -= dt
	var mp := mouth_point()
	# The bitten place on the limb, where the teeth are in it: it stays in the mouth.
	var bite: Vector3 = part.global_transform * (hug.bite_at as Vector3) if is_instance_valid(part) else mp
	var gap := bite.distance_to(mp)
	# His struggle: any pull (crawling, straining) counts, most of all straight away from the jaws.
	var away: Vector3 = tgt.torso.global_position - head.global_position
	away.y = 0.0
	var lm: Vector3 = tgt.get("last_move") if tgt.get("last_move") is Vector3 else Vector3.ZERO
	var pull := minf(1.0, lm.length()) * (0.5 + 0.5 * maxf(0.0, lm.normalized().dot(away.normalized()))) if lm.length_squared() > 0.01 and away.length_squared() > 0.0001 else 0.0
	var breath := clampf(tgt.stamina / 100.0, 0.0, 1.0)
	hug.pry = float(hug.get("pry", 0.0)) + dt * pull * (0.25 + 0.75 * breath) * float(tgt.mods.get("strength", 1.0)) * PRY_RATE
	tgt.stamina = maxf(0.0, tgt.stamina - dt * 12.0 * pull)
	if not is_instance_valid(part) or part.severed or not tgt.alive or hug.t <= 0.0 or stagger > float(hug.stagger0) + 0.3 or float(hug.pry) >= 1.0 or not part_ok(head, 0.15) or not head.can_bite() or gap > 0.25 * S:
		_release_roll()   # (the limb out of its jaws, the roll is over)
		return
	# Whatever the joint gives under the wrench is taken back up at once: the bitten place is
	# brought back to the teeth the way the joint would bring it (an impulse at each, as the two
	# bodies answer it at that point, PD.point_k, the head taking the other half). A spring on
	# the limb alone (60/s²) let the teeth come 0.45 m out of the bite before the hold gave.
	var err: Vector3 = mp - bite
	var rel_v: Vector3 = part.velocity_at(bite) - head.velocity_at(mp)
	var k := PD.k_add(PD.point_k(part, bite), PD.point_k(head, mp))
	if absf(k.determinant()) > 1e-9:
		var J := (k.inverse() * ((err / 0.02).limit_length(6.0 * S) - rel_v)).limit_length(12.0 * S * part.mass)
		part.apply_impulse(J, bite - part.global_position)
		head.apply_impulse(-J, mp - head.global_position)
	if tgt.state == "stand":
		tgt.fall(1.0, true)
	tgt.stagger = maxf(tgt.stagger, 0.7)
	jaw_t = minf(jaw_t, 0.1)
	var fwd := PD.quat_of(torso) * Vector3(0, 0, 1)
	# (His weight dragging against it; and a man it cannot bring round, the teeth working out
	# of the bite, slows it: the roll is only as fast as the hold is firm. A crocodile grown
	# bigger than it was modelled rolls as much slower: its jaws, further out from its length,
	# go round as fast as they did, and the man hanging from the limb in them keeps up. Rolled
	# as fast, the jaws whirled him round a wider circle than his arm could follow, and the
	# teeth came a fifth of a metre out of the bite.)
	var spin := ROLL_SPIN / float(sp.get("grow", 1.0)) * (1.0 - 0.45 * pull) * float(hug.spin) * clampf(1.0 - (gap - 0.04 * S) / (0.12 * S), 0.3, 1.0)
	torso.angular_velocity = fwd * spin
	hug.turned = float(hug.turned) + absf(spin) * dt
	# The man goes round with it: the limb is locked in the jaws, and his trunk is wrenched over
	# after it (most of the way, his own weight dragging behind), turned with it every step.
	# (Eased toward it a tenth a step, or a quarter, the sand under him held him back to a third
	# or a half of the turns of the jaws, as it happened: he lay there and was only twisted.)
	var tw: Vector3 = tgt.torso.angular_velocity
	var about := tw.dot(fwd)
	tgt.torso.angular_velocity = tw + fwd * (spin * 0.75 - about)
	if hug.tick <= 0.0 and gap < 0.12 * S:
		hug.tick = 0.45
		hug.bites = int(hug.bites) + 1
		var J := bite_power * 0.7 * harm_k
		var dir: Vector3 = (part.global_position - mp).normalized()
		var was: bool = tgt.alive
		var res: Dictionary = tgt.apply_hit(part, {"impulse": J, "type": "point", "hardness": 0.9, "sharpness": 1.0, "point": mp, "dir": dir, "axis": dir, "crush": 0.07, "wsz": S, "bite": true, "pull": ROLL_WRENCH})
		tgt.last_attacker = self
		# Three wrenches are the roll, on a limb (never the trunk or the head): a hold he never fought
		# off (a second and a half of it, while pulling away prises the jaws open in about two
		# thirds of one). A sound limb is let go then, mauled. One already torn up when the jaws
		# closed on it is rolled on until it has gone twice round, and twisted clean off.
		var over := false
		if int(hug.bites) >= 3 and part != tgt.torso and part != tgt.head and not part.severed:
			if float(hug.get("hp0", 0.0)) >= ROLL_TEAR:
				over = true
			elif float(hug.turned) >= TAU * 2.0:
				tgt.detach_limb(part, res)
				res.rolled = true
		if Combat.current:
			Combat.current.hit.emit({"kind": "hit", "att_part": head, "p": mp, "dir": dir, "J": J, "type": "point", "char": tgt, "part": part, "attacker": self, "res": res, "killed": was and not tgt.alive, "bite": true, "roll": true})
		if part.severed or over:
			_release_roll()

func _release_roll() -> void:
	if hug != null and hug.get("roll", false):
		if is_instance_valid(hug.target):
			hug.target.remove_meta("rolled_by")
		hug = null
		_free_holds()
		coil_cool = ROLL_COOL
		ai.mode = "recover"
		ai.t = 1.5
		ai.bite_cool = 2.0

## Trampled: a man under the body of a running elephant (or mammoth) is knocked flat and the part
## of him under the feet crushed, again and again while it goes over him.
func _trample(dt: float, lv: Vector3) -> void:
	ai.trample_t = float(ai.get("trample_t", 0.0)) - dt
	if Vector2(lv.x, lv.z).length() < 1.2 or Combat.current == null:
		return
	var inv := torso.global_transform.affine_inverse()
	for f in Combat.current.fighters:
		if f == self or f is Beast or not is_instance_valid(f) or not f.alive or f.get("torso") == null:
			continue
		var l: Vector3 = inv * f.torso.global_position
		if absf(l.x) > torso.half_ext.x * 1.4 or absf(l.z) > torso.half_ext.z * 1.15 or l.y > 0.0:
			continue
		if not _touching(f, 0.3):
			continue   # over him but not on him (a leap, a step past): nothing crushed
		if f.state == "stand":
			f.fall(1.5, true)
		if ai.trample_t > 0.0:
			continue
		ai.trample_t = 0.4
		# The part it is on, and the weight it bears on him, both from the physics.
		var part: VoxelPart = Combat.current.touch_part(self, f, 0.3)
		if part == null or part.severed:
			continue
		var J := clampf(_touch_force(f) * 0.006, 8.0, 30.0) * harm_k
		var at: Vector3 = part.global_position + Vector3(0, part.half_ext.y * 0.5, 0)
		var was: bool = f.alive
		var res: Dictionary = f.apply_hit(part, {"impulse": J, "type": "blunt", "hardness": 0.6, "sharpness": 0.0, "point": at, "dir": Vector3.DOWN, "crush": minf(0.1, 0.003 * J * sqrt(S)), "heavy": 0.9})
		f.last_attacker = self
		f.fall(1.5, true)
		Combat.current.hit.emit({"kind": "hit", "p": at, "dir": Vector3.DOWN, "J": J, "type": "blunt", "char": f, "part": part, "attacker": self, "res": res, "killed": was and not f.alive, "trample": true})

## Fire (or venom) in a cone in front of the head.
func _breathe() -> void:
	if on_breath.is_valid() and can_breathe():
		breath_t = 1.0
		on_breath.call(self, String(sp.breath), float(sp.breathRange) * S)

## The elephant's stomp (s): it rears for the first part, then comes down; the blow lands at
## STOMP_HIT before the end.
const STOMP_T := 1.3
const STOMP_DOWN := 0.45
const STOMP_HIT := 0.3

func _stomping() -> bool:
	return float(ai.get("stomp", 0.0)) > 0.0

static func _foreleg(leg: VoxelPart) -> bool:
	return leg.part_name == "legFL" or leg.part_name == "legFR"

func _stomp() -> void:
	if on_stomp.is_valid():
		on_stomp.call(self)

func _drive_legs(dt: float, speed: float, collapsed: bool, down: bool, moving: bool) -> void:
	var n := legs.size()
	# The legs carry the whole body: each is driven with the strength to hold its share of the
	# weight (two legs hold twice what four do).
	var max_t := 120.0 * maxf(2.0, float(sp.parts[0].mass) * 0.05) * MS * (4.0 / maxf(2.0, float(n))) + 40.0
	for i in n:
		var leg: VoxelPart = legs[i]
		if leg.severed:
			continue
		var off := _leg_phase(i) - gait
		var phase := gait + off
		var hip := 0.0
		var knee := 0.06
		var hip_v := 0.0    # how fast the stride moves each joint, followed as well as the angle
		var knee_v := 0.0
		var wn := 70.0
		var planted := false
		if flying:
			hip = 0.55; knee = 0.7; wn = 40.0
		elif down:
			wn = 25.0; hip = sin(time * 3.0 + i) * 0.3; knee = 0.4
		elif collapsed:
			hip = sin(gait * 2.2 + off) * 0.55; knee = 0.35 + cos(gait * 2.2 + off) * 0.3; wn = 45.0
		elif lower_of(leg) != null and ground_ok and absf(float(leg.def.get("splay", 0.0))) < 0.3 and not float(ai.get("rear", 0.0)) > 0.0 and not (_stomping() and _foreleg(leg)):
			# Stepping on the sand: the foot is put down ahead and stays where it is put while
			# the body goes over it, then is lifted and carried forward; the hip and knee are
			# worked out from where the foot must be (a fixed swing of the joints dragged the
			# feet along under a body held up by its spring, as if it glided).
			var a0 := _leg_ik(leg, phase, speed)
			var a1 := _leg_ik(leg, phase + gait_rate * dt, speed)
			hip = a0.x; knee = a0.y
			hip_v = (a1.x - a0.x) / dt; knee_v = (a1.y - a0.y) / dt
			if ai.mode == "crouch":
				hip += 0.08
			planted = true
		elif moving:
			var amp := stride_amp(speed)
			hip = sin(phase) * amp
			knee = 0.06 + maxf(0.0, -cos(phase)) * amp * 1.9
			hip_v = cos(phase) * amp * gait_rate
			knee_v = sin(phase) * amp * 1.9 * gait_rate if cos(phase) < 0.0 else 0.0
			planted = true
			if ai.mode == "crouch":
				# Stalking low: the legs bent, hip forward over the knee, still stepping (it
				# folded its legs back under it and slid along the sand on them).
				hip += 0.1
				knee += 0.12
		else:
			hip = 0.03 * sin(time * 1.1 + i * 1.7) + (0.1 if ai.mode == "crouch" else 0.0)
			knee = 0.06 + (0.12 if ai.mode == "crouch" else 0.0)
			planted = true
		# A hurt leg steps short; a struck one buckles for a moment; a swiping one lashes forward.
		var lf := fn_of([leg.part_name])
		hip *= 0.35 + 0.65 * lf
		hip_v *= 0.35 + 0.65 * lf
		var lo0 := lower_of(leg)
		var fl: float = maxf(leg.flinch_t, lo0.flinch_t if lo0 else 0.0)
		if fl > 0.0:
			hip += fl * 0.6; knee += fl * 0.8
		var sp_off := 0.0   # the arm swung out to the side (a hook) and back across
		if strikes.has(leg) and String(leg.get_meta("ape", "")) != "":
			# The ape's blows, each its own swing of the arm (APE_BLOWS).
			var side := -signf(leg.pa.x)
			var winding := float(wind.get(leg, 0.0)) > 0.0
			match String(leg.get_meta("ape")):
				"jab":      # the fist drawn back to the shoulder, then driven straight out
					if winding: hip = 0.5; knee = 1.1
					else: hip = -1.35; knee = 0.1
				"hook":     # the arm swung out wide, then across in front
					if winding: hip = -0.3; knee = 0.7; sp_off = side * 1.0
					else: hip = -0.9; knee = 0.35; sp_off = -side * 0.5
				"slam":     # both fists raised high over the head, then brought down together
					if winding: hip = -2.3; knee = 0.6
					else: hip = 0.5; knee = 0.25
			wn = 55.0 if winding else 70.0
			planted = false
		elif _ragging() and _foreleg(leg):
			# The beating (_rag_doll): both arms up over the head with him, then down.
			if String(hug.rag.ph) == "lift":
				hip = -2.3; knee = 0.6
			else:
				hip = 0.5; knee = 0.25
			wn = 70.0
			planted = false
		elif strikes.has(leg):
			# Drawn up and back first, then lashed forward.
			if float(wind.get(leg, 0.0)) > 0.0:
				hip = 0.75; knee = 0.9; wn = 50.0
			else:
				hip = -1.1 * (0.5 + 0.5 * lf); knee = 0.25; wn = 60.0
			planted = false
		elif float(ai.get("beat", 0.0)) > 0.0 and leg.def.get("splay", 0.0) != 0.0 and species == "gorilla":
			# The chest beat: the fists drummed on the chest, one after the other.
			var k := int(float(ai.beat) * 9.0) + i
			hip = -1.05 + (0.25 if k % 2 == 0 else -0.1); knee = 1.45; wn = 60.0
			planted = false
		elif _stomping() and _foreleg(leg):
			if float(ai.stomp) > STOMP_DOWN:
				# Both forelegs drawn up and folded at the knee, one a little higher than the other.
				hip = 1.05 + (0.15 if leg.part_name == "legFL" else 0.0); knee = 1.2; wn = 45.0
			else:
				# Driven down hard, straight, a little ahead: the forefeet come down like columns.
				hip = -0.3; knee = 0.02; wn = 95.0
			planted = false
		if fl > 0.0:
			planted = false
		var splay: float = float(leg.def.get("splay", 0.0))
		var fan: float = float(leg.def.get("fan", 0.0))   # (modelled turned fore or aft at its hip: a scorpion's legs, fanned out)
		var lo := lower_of(leg)
		# Where its shin is driven on the thigh, and how fast: bent fore and aft about the knee,
		# as a leg under the body bends. An arched leg's knee (a scorpion's, `lift`: the thigh up
		# and out to it, the shin down from it to the sand) is hinged across the leg: bent, the
		# shin swings out and up about it and the foot comes off the sand, by that much of the
		# bend (not of the little a standing leg is bent: its foot stays down), as far as the
		# knee's stop that way lets it.
		var lo_q := Quaternion.IDENTITY
		var lo_v := Vector3(knee_v, 0, 0)
		if lo != null:
			var ls: float = float(lo.def.get("splay", 0.0))
			lo_q = Quaternion.from_euler(Vector3(knee, 0, ls))
			if lo.def.has("lift"):
				var up_by: float = float(lo.def.lift) * maxf(0.0, knee - 0.06)
				lo_q = Quaternion.from_euler(Vector3(0, 0, ls - signf(ls) * minf(up_by, ARCH_LIFT_MAX)))
				lo_v = Vector3(0, 0, -signf(ls) * float(lo.def.lift) * knee_v if up_by > 0.0 and up_by < ARCH_LIFT_MAX else 0.0)
		# A leg hanging by a strip is driven no more, and its joints go slack (their motors kept
		# the last pace they were given and worked the dangling leg round and round).
		if leg.hanging:
			_leg_motor_off(leg)
			if lo:
				_leg_motor_off(lo)
			continue
		var lo_ok: bool = lo != null and not lo.severed and not lo.hanging
		if lo != null and not lo_ok:
			_leg_motor_off(lo)
		if planted:
			# Walking and standing the leg is driven stiff, angle and pace both: a soft spring on so
			# light a limb gave way to the sand's friction, the foot was dragged along under the
			# body and the beast seemed to glide with its legs paddling the air.
			_leg_motor(leg, torso, Quaternion.from_euler(Vector3(hip, fan, splay)), Vector3(hip_v, 0, 0), max_t, dt)
			if lo_ok:
				_leg_motor(lo, leg, lo_q, lo_v, max_t, dt)
			continue
		_leg_motor_off(leg)
		pd_relative(leg, torso, Quaternion.from_euler(Vector3(hip, fan, splay + sp_off)), wn, 0.9, max_t, dt, 3.0, LEG_REACT)
		if lo_ok:
			_leg_motor_off(lo)
			pd_relative(lo, leg, lo_q, wn, 0.9, max_t * 0.7, dt, 3.0, LEG_REACT)

## A leg joint steered by its relative spin: toward the angle it should have, plus the pace the
## stride moves it at (`ff`, in the parent's frame), most of the gap closed each step.
func _leg_motor(part: VoxelPart, parent: VoxelPart, rel_q: Quaternion, ff: Vector3, max_t: float, dt: float) -> void:
	var pq := PD.quat_of(parent)
	var err := PD.rot_error(pq * rel_q, PD.quat_of(part))
	var rel := part.angular_velocity - parent.angular_velocity
	# What turns at the joint is the whole limb below it, about the joint, not the one part
	# about its own centre (ten times less on a hyena's leg, so the drive never caught up).
	var at: Vector3 = parent.global_transform * part.pa
	var inert := 0.0
	for q in [part] + part.child_parts:
		if not q.severed:
			inert += PD.inertia_of(q) + q.mass * (q.global_position - at).length_squared()
	# Fore and aft by the joint's own motor, which the solver holds against the body's weight
	# (a torque worked out from here gave under it: the knees folded and the feet dragged);
	# out to the side by a torque. The joint holds the twist.
	var ax: Vector3 = pq * Vector3.RIGHT
	var v := clampf(err.dot(ax) * 40.0, -14.0, 14.0) + ff.x
	var j := part.joint as Generic6DOFJoint3D
	if j:
		j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, true)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, v * LEG_MOTOR_SIGN)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_FORCE_LIMIT, max_t)
	var az: Vector3 = pq * Vector3.BACK
	var vz := clampf(err.dot(az) * 40.0, -14.0, 14.0) + ff.z
	if j and absf(float(part.def.get("splay", 0.0))) < 0.3:
		# Sideways too by the joint's motor, which the solver holds against the body's weight
		# (a torque gave: a two-legged runner's thighs folded out sideways through their limits
		# and it sat on the sand). A splayed leg (a scorpion's, a spider's) keeps its torque.
		j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, true)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, vz * LEG_MOTOR_SIGN)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_FORCE_LIMIT, max_t)
	else:
		var tq := az * clampf((vz - rel.dot(az)) / dt * inert * 0.6, -max_t, max_t)
		part.apply_torque_impulse(tq * dt)
		parent.apply_torque_impulse(-tq * dt * LEG_REACT)

## Where leg `i` is in its stride: diagonal pairs step together.
func _leg_phase(i: int) -> float:
	var n := legs.size()
	var row := int(i / 2) if n == 8 or n == 4 else 0
	return gait + (PI if ((i % 2) + row) % 2 else 0.0)

## Hip and knee angles (relative, about the joints' fore-and-aft axis) that put this leg's foot
## where it belongs at this point of its stride: in stance on the sand, moving back under the
## body exactly as fast as the body goes forward; in the swing lifted and brought forward.
func _leg_ik(leg: VoxelPart, phase: float, speed: float) -> Vector2:
	var lo := lower_of(leg)
	var l1: float = maxf(0.02, leg.ca.y - lo.pa.y)
	var l2: float = maxf(0.02, lo.ca.y + lo.half_ext.y)
	var reach := l1 + l2
	var tf := torso.global_transform.orthonormalized()
	var hip_w: Vector3 = tf * leg.pa
	var dir := Vector3(torso.linear_velocity.x, 0, torso.linear_velocity.z)
	var off := Vector3.ZERO
	var lift := 0.0
	if gait_rate > 0.0 and dir.length() > 0.05:
		dir = dir.normalized()
		# Half a stride: what the ground covers in half a turn of the gait.
		var half := minf(reach * 0.55, PI * speed / (2.0 * gait_rate))
		var ph := fposmod(phase + PI * 0.5, TAU)
		if ph < PI:
			off = dir * half * (1.0 - 2.0 * ph / PI)
		else:
			var u := (ph - PI) / PI
			off = dir * (-half * cos(PI * u))
			lift = sin(PI * u) * reach * 0.22 * clampf(speed / (2.0 * S), 0.1, 1.0)   # a slow walk shuffles
	var target := Vector3(hip_w.x, ground_y + lift, hip_w.z) + off
	# From the hip as it should ride (want_y), not as it has sagged: a body that sinks asks
	# more extension of its legs, and the feet, stopped by the sand, push it back up.
	var hip_des := hip_w + Vector3(0, want_y - torso.global_position.y, 0) if want_y > 0.0 else hip_w
	var tl := tf.basis.inverse() * (target - hip_des)
	var d := clampf(Vector2(tl.z, tl.y).length(), absf(l1 - l2) + 0.01, reach * 0.995)
	var knee := acos(clampf((d * d - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0))
	var hip := atan2(-tl.z, -tl.y) - atan2(l2 * sin(knee), l1 + l2 * cos(knee))
	return Vector2(clampf(hip, -1.3, 1.3), clampf(knee, 0.0, 1.35))

## Lets a leg's joint go slack again when it is posed by torques instead (down, struck, flying).
func _leg_motor_off(part: VoxelPart) -> void:
	var j := part.joint as Generic6DOFJoint3D
	if j and j.get_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR):
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
		j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_FORCE_LIMIT, 0.0)
		j.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, false)
	if j and j.get_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR):
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_TARGET_VELOCITY, 0.0)
		j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_MOTOR_FORCE_LIMIT, 0.0)
		j.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_MOTOR, false)

# ---------- What still works ----------
# Behaviour follows the voxels that are left: every group of parts is judged by how well its
# parts still work (VoxelPart.function: hp, the voxels it still has, whether it hangs or is off),
# never by a single chipped voxel.

## How well the parts whose names start with one of `prefixes` work together, 0..1 (a severed
## one counts as 0). 1 when the species has no such parts.
func fn_of(prefixes: Array) -> float:
	# The parts each set of names picks out, in their order, found once (every leg asked it every
	# step, going through every part's name).
	var key = prefixes[0] if prefixes.size() == 1 else str(prefixes)
	var ps = _fn_parts.get(key)
	if ps == null:
		ps = []
		for p in parts:
			for pre in prefixes:
				if String(p.part_name).begins_with(pre):
					ps.append(p)
					break
		if not parts.is_empty():
			_fn_parts[key] = ps
	var s := 0.0
	for p in ps:
		s += 0.0 if p.severed else p.function()
	return s / ps.size() if not ps.is_empty() else 1.0
var _fn_parts := {}

func front_fn() -> float:
	return fn_of(["legFL", "legFR"])

func hind_fn() -> float:
	return fn_of(["legBL", "legBR"]) if by_name.has("legBL") else front_fn()

## A single head on a neck (an ostrich's, a dragon's): the neck broken through, or hanging by
## a few voxels, or crushed, and the beast is dead (the many-headed only lose that head).
func neck_broken() -> bool:
	if sp.get("multiHead", false):
		return false
	for p in parts:
		if String(p.part_name).begins_with("neck") and (p.severed or p.hanging or p.hp <= 0.0):
			return true
	return false

## Its one head past any use (beaten to a tenth of itself, or hanging): with no head that works a
## beast can neither find its prey nor bite it, and it dies of it as of a head struck off, as a man
## does of a ruined head (a wolf stood where it was, alive and harmless, and the bout went on
## round it: user). Frozen stiff by a sapphire is not wrecked: that thaws.
func head_wrecked() -> bool:
	if sp.get("multiHead", false) or head == null:
		return false
	if head.severed or head.hanging:
		return true
	var fn := head.function()
	if head.frozen_until > 0.0 and VoxelPart.clock() < head.frozen_until:
		fn /= 0.2
	return fn <= 0.1

func part_ok(p: VoxelPart, need := 0.25) -> bool:
	return p != null and not p.severed and not p.hanging and p.hp > 0.0 and p.function() > need

## The heads that can still bite, and how well the best of them does.
## Nothing left to fight with but its weight: no jaws that bite, no horns or tusks, no sting,
## no pincers, no fire.
func disarmed() -> bool:
	if not biting_heads().is_empty():
		return false
	if parts.any(func(p): return String(p.part_name).begins_with("horn") or String(p.part_name).begins_with("tusk")) and horn_fn() > 0.3:
		return false
	if by_name.has("stinger") and part_ok(by_name.stinger, 0.25):
		return false
	for n in ["clawL", "clawR"]:
		if by_name.has(n) and part_ok(by_name[n], 0.25):
			return false
	return sp.breath == null or not can_breathe()

func biting_heads() -> Array:
	return heads.filter(func(h): return h.def.get("bite", false) and part_ok(h, 0.15) and h.can_bite())

func horn_fn() -> float:
	return fn_of(["horn", "tusk"])

func wing_fns() -> Vector2:
	var l := 1.0
	var r := 1.0
	for w in wings:
		var f: float = 0.0 if w.severed else w.function()
		if float(w.def.wing) < 0.0:
			l = f
		else:
			r = f
	return Vector2(l, r)

func can_fly() -> bool:
	var w := wing_fns()
	return not wings.is_empty() and minf(w.x, w.y) > 0.5

## Where fire or venom comes from: the chimera breathes through its goat head.
func breath_part() -> VoxelPart:
	if by_name.has("goatHead"):
		return by_name.goatHead
	return head

## The front of the jaws, where a breath comes out, and the way the mouth points: followed every
## step, so the fire leaves the mouth however the head turns while it pours.
## With the jaws open the mouth is the gape between them: the breath leaves from the middle of
## the maw, along the line halfway between the snout and the hanging jaw, so a mouth opened
## and turned down pours its fire down.
func mouth_point() -> Vector3:
	var h := breath_part()
	if h.jaw_pivot != null:
		var hinge: Vector3 = h.jaw_pivot.position
		var along: Vector3 = Basis(Vector3.RIGHT, h.jaw_angle * 0.5) * Vector3(0, 0, 1)
		return h.global_transform * (hinge + along * (h.half_ext.z - hinge.z) * 0.7)
	return h.global_transform * Vector3(0, -0.3 * h.half_ext.y, h.half_ext.z * 1.05)

func mouth_dir() -> Vector3:
	var h := breath_part()
	var along := Vector3(0, 0, 1)
	if h.jaw_pivot != null:
		along = Basis(Vector3.RIGHT, h.jaw_angle * 0.5) * along
	return (PD.quat_of(h) * along).normalized()

## Out cold: collapsed with the head too far gone to use (and no other head), never to rise.
func is_out() -> bool:
	if not alive or not collapsed_now:
		return false
	return blood < 22.0 and heads.all(func(h): return h.severed or h.function() < 0.3)

func is_beaten() -> bool:
	return not alive or is_out()

func can_breathe() -> bool:
	var b := breath_part()
	var neck_ok := not by_name.has("neck") or part_ok(by_name.neck, 0.2)
	return part_ok(b, 0.3) and neck_ok

# ---------- Animation ----------

## With the game paused (the kill cam) a beast is drawn as its bodies are: nothing of it is seated
## on its joints or capped, as a man is (Fighter.draw_now); its joints' skin and its paws are.
func draw_now() -> void:
	_bend_drawing(false)
	_foot_drawing(false)

## The jaws, drawing only (host and guests alike): they gape on the lunge and snap shut on the
## bite, hang wide while it breathes, open a little in a snarl or a hold, and hang open dead.
func _process(dt: float) -> void:
	jaw_t = maxf(0.0, jaw_t - dt)
	breath_t = maxf(0.0, breath_t - dt)
	huff_open = maxf(0.0, huff_open - dt)
	if species == "dragon" and alive and breath_t <= 0.0:
		huff_t -= dt
		if huff_t <= 0.0:
			huff_t = life_rng.randf_range(2.5, 5.5)
			huff_open = 0.3
			if on_huff.is_valid():
				on_huff.call(self)
	var k := jaw_t / JAW_T
	var gape := 0.0
	if not alive:
		gape = 0.35
	elif breath_t > 0.0:
		# The jaws flung wide for the fire; a head pointed steeply down opens less, so the
		# hanging jaw does not swing back through its own neck.
		var snout_y: float = (PD.quat_of(breath_part()) * Vector3(0, 0, 1)).y
		gape = 1.0 * clampf((snout_y + 0.75) / 0.45, 0.45, 1.0)
	elif hug != null and hug.get("roll", false):
		gape = 0.05   # clamped on the limb
	elif hug != null:
		gape = 0.3 + 0.25 * maxf(0.0, sin(time * 6.0))
	elif jaw_t > 0.0:
		gape = 0.75 * minf(1.0, (1.0 - k) / 0.35) if k > 0.3 else 0.75 * (k / 0.3)
	elif heads.any(func(h): return float(wind.get(h, 0.0)) > 0.0):
		gape = 0.6   # the jaws open as the head draws back
	elif huff_open > 0.0:
		gape = 0.18   # a huff of smoke between the teeth
	elif ai.get("mode", "") == "snarl" or ai.get("mode", "") == "breathe" or ai.get("mode", "") == "crouch":
		gape = 0.35 if ai.mode != "breathe" else 0.6
	for p in heads:
		if not p.severed:
			p.set_gape(gape, dt)
	_chest(dt)
	if DisplayServer.get_name() != "headless":
		_bend_drawing()
		_foot_drawing()

## Its chest rises and falls, slow at rest and quick and deep when it has run (drawing only: the
## body's box, its mass and its voxels stay as they are).
var _chest_ph := 0.0
var _chest_run := 0.0
func _chest(dt: float) -> void:
	if torso == null or not is_instance_valid(torso) or torso.severed:
		return
	if not alive:
		if torso.draw_scale != Vector3.ONE:
			torso.draw_scale = Vector3.ONE
		return
	var run := clampf(torso.linear_velocity.length() / maxf(1.0, float(sp.get("speed", 6.0)) * S * 0.5), 0.0, 1.0)
	_chest_run = move_toward(_chest_run, run, dt * (0.6 if run > _chest_run else 0.1))
	_chest_ph = fmod(_chest_ph + dt * TAU * (0.3 + 0.9 * _chest_run), TAU)
	var a := (0.008 + 0.02 * _chest_run) * (0.5 + 0.5 * sin(_chest_ph))
	torso.draw_scale = Vector3(1.0 + a * 0.7, 1.0 + a, 1.0 + a * 0.2)

## Breathing fire (or venom) the neck is driven forward at the prey and the head thrust out
## level with it, the jaws wide (a short draw back as it fills its chest, then the lunge),
## not reared up and back away from what it burns.
## The fire goes where the jaws point, so the jaws are pointed at the mark: the neck is dipped,
## a little more every step, until the mouth looks straight at where the breath is to land, and
## the head tips the rest of the way.
var breath_err := 0.0
var breath_yaw := 0.0
func _breath_mark_now() -> Variant:
	if breath_mark is Vector3:
		return breath_mark
	# Filling its chest, the jaws are already turned onto the prey, so the first of the fire goes
	# where the rest will.
	if ai.get("mode", "") == "breathe" and target and is_instance_valid(target) and target.get("torso"):
		return target.torso.global_position
	return null

func _breath_track(dt: float) -> void:
	var mark = _breath_mark_now()
	if _fire_lunge() <= 0.0 or not (mark is Vector3):
		breath_pitch = 0.0
		breath_err = 0.0
		breath_yaw = 0.0
		return
	# Lofted: the globs fall as they fly, so the jaws are held a little above the mark.
	var md := mouth_dir()
	var mouth := mouth_point()
	var speed := clampf(float(sp.breathRange) * S * 1.7, 6.0, 16.0)
	var t := mouth.distance_to(mark as Vector3) / maxf(1.0, speed * 0.92)
	var want := ((mark as Vector3) + Vector3(0, 0.5 * 9.81 * t * t, 0) - mouth).normalized()
	breath_err = asin(clampf(want.y, -1.0, 1.0)) - asin(clampf(md.y, -1.0, 1.0))
	breath_pitch = clampf(breath_pitch - breath_err * dt * 6.0, -1.4, 0.9)
	var dy := atan2(want.x, want.z) - atan2(md.x, md.z)
	breath_yaw = atan2(sin(dy), cos(dy))

func _breath_aim(role: String) -> float:
	if _fire_lunge() <= 0.0 or not (_breath_mark_now() is Vector3):
		return 0.0
	if role == "neck":
		return 0.0   # the neck holds its thrust; it is the head that turns onto the mark
	return breath_pitch - clampf(breath_err * 0.8, -0.7, 0.7)   # (up to the joint's own limit)

## The jaws turned straight onto where the fire is to fall (lofted for the drop), in the world,
## whatever the neck under the head is doing: the fire goes the way the mouth points.
func _aim_jaws(p: VoxelPart, max_t: float, dt: float) -> void:
	var mark: Vector3 = _breath_mark_now()
	var mouth := mouth_point()
	var speed := clampf(float(sp.breathRange) * S * 1.7, 6.0, 16.0)
	var t := mouth.distance_to(mark) / maxf(1.0, speed * 0.92)
	var want := (mark + Vector3(0, 0.5 * 9.81 * t * t, 0) - mouth).normalized()
	var md := mouth_dir()
	var axis := md.cross(want)
	var ang := asin(clampf(axis.length(), 0.0, 1.0))
	if md.dot(want) < 0.0:
		ang = PI - ang
	var err := axis.normalized() * ang if axis.length_squared() > 1e-8 else Vector3.ZERO
	var wn := 14.0
	var inertia: float = p.mass * p.half_ext.length_squared() * 0.5
	for c in p.child_parts:
		if not c.severed:
			inertia += c.mass * (c.global_position - p.global_position).length_squared()
	var tq: Vector3 = (err * (wn * wn) - p.angular_velocity * (2.0 * 0.9 * wn)) * inertia
	tq = PD.clamp_len(tq, max_t)
	p.apply_torque_impulse(tq * dt)

func _fire_lunge() -> float:
	# From the moment it fills its chest the neck goes out at the prey, so it is already thrust
	# forward when the fire comes.
	if ai.get("mode", "") == "breathe":
		return 1.0
	return 1.0 if breath_t > 0.0 else 0.0

## The neck with the fire: thrust straight out at the prey, forward and a little down (never
## folded back over the body): the body's turn and the head's tilt do the aiming.
func _lunge_dip() -> float:
	return 0.8 * _fire_lunge()

## A bite landed (combat): the jaws snap shut on it, and what the teeth tore out hangs from
## them a while, or falls.
func bit(att: VoxelPart, vic: VoxelPart, res: Dictionary, dir: Vector3) -> void:
	jaw_t = minf(jaw_t, 0.14)
	# Teeth that met a shield, or armour that kept them out (nothing torn away): no venom in
	# him, no hold on him.
	if res.get("blocked", false) or (res.get("armor", false) and (res.get("removed", []) as Array).is_empty()):
		return
	# Venom: a scorpion's (or a manticore's) sting, a spider's or a snake's fangs.
	var kind: String = VENOMOUS.get(species, "")
	var c = vic.fighter
	if c and not vic.severed and kind != "" and ((kind == "sting" and att.part_name == "stinger") or (kind == "bite" and heads.has(att))):
		if on_venom.is_valid():
			on_venom.call(self, c, vic, vic.global_position)
	# A tiger's pounce that lands bears a man down under its weight, and its forepaws rake him
	# where he lies, one after the other (TIGER_RAKES).
	if species == "tiger" and heads.has(att) and c and c.alive and not (c is Beast) and float(c.get("S")) < 1.4 and c.state == "stand" and time - float(ai.get("lunged_at", -9.0)) < 0.7 and rng.randf() < TIGER_PIN:
		c.fall(1.3)
		ai.rakes = TIGER_RAKES
		ai.rake_t = 0.15
	# A python that has its fangs in a man throws its coils round him.
	if species == "python" and heads.has(att) and c and c.alive and hug == null and coil_cool <= 0.0 and fn_of(["coil"]) > 0.3:
		_start_coil(c)
	# A crocodile's jaws close on the limb they got and it goes into its roll.
	if species == "crocodile" and heads.has(att) and c and c.alive and not (c is Beast) and hug == null and coil_cool <= 0.0 and not vic.severed and vic != c.torso and vic != c.head and part_ok(head, 0.2) and (roll_chance >= 1.0 or rng.randf() < roll_chance):
		var mp0 := mouth_point()
		hug = {"target": c, "part": vic, "t": 3.0 * float(sp.get("grow", 1.0)), "tick": 0.45, "stagger0": stagger, "roll": true, "spin": 1.0 if rng.randf() < 0.5 else -1.0, "bites": 0,
			"bite_at": vic.to_local(mp0), "turned": 0.0, "hp0": vic.hp}
		# Clamped, not hinged: the limb is locked in the jaws, so it turns as the head turns
		# (on a pin it only swivelled in the mouth while the crocodile spun round it).
		holds.append(_joint_at(head, vic, mp0, true))
		c.set_meta("rolled_by", self)   # (for his screen: how to fight it)
		c.fall(2.5, true)
		c.last_attacker = self
		# The arm in its jaws lets go of what it holds: a blade still gripped in an arm being
		# twisted off wedged against the sand, the chain of him could not follow the roll, and
		# the teeth came half a metre out of the bite before the hold gave.
		for sd in c.arm:
			if vic == c.arm[sd].fore or vic == c.arm[sd].upper:
				if sd == c.two_off() and c.two_handed:
					c.toggle_grip()
				c.release(sd)
	var torn := []
	for r in res.get("removed", []):
		if not r.get("chunk", false) and r.part == vic:
			torn.append_array(r.voxels)
	if torn.size() < 3 or vic.severed or vic.freeze:
		return
	var hold: Node3D = att.jaw_pivot if att.jaw_pivot and rng.randf() < 0.6 else null
	var at := Vector3.ZERO
	if hold:
		var gz: int = att.grid.z
		var z0 := int(floor(gz * float(att.def.jaw.get("from", 0.6))))
		at = Vector3(0, att.vf * att.part_scale * 1.2, (gz - z0) * att.vf * att.part_scale * 0.7)
	if Chunk.spawn(vic, torn, dir, hold, at, 1.5 + rng.randf() * 2.0):
		for r in res.removed:
			if r.part == vic:
				r.chunk = true
		res.torn = torn.size()
		res.mouthful = hold != null

func status() -> Dictionary:
	var s := super.status()
	s.jaw = snappedf(maxf(jaw_t, breath_t), 0.01)
	return s

## On the wire: the man's packed status and the jaw after it.
func status_packed() -> Array:
	var a := super.status_packed()
	a.append(snappedf(maxf(jaw_t, breath_t), 0.01))
	return a

func apply_status(s) -> void:
	super.apply_status(s)
	# (On the wire the jaw rides after the fighter's own [blood, breath, state, hp, dying, grip,
	# broken bones].)
	var j := (float(s[7]) if s.size() > 7 else 0.0) if s is Array else float(s.get("jaw", 0.0))
	if j > jaw_t and j <= 1.0:
		jaw_t = minf(JAW_T, j)

func _setup_anim() -> void:
	for p in parts:
		if p == torso or p.parent_part == null or p.def.get("leg", false):
			continue
		var n: String = p.part_name
		var role := ""
		if float(p.def.get("wing", 0)) != 0.0 or n.begins_with("wing"):
			role = "wing"
		elif n.begins_with("coil") or ((species == "python" or species == "basilisk") and n == "tailTip"):
			role = "coil"
		elif n.begins_with("tail") and n != "tailFin":
			role = "tail"
		elif n.begins_with("neck") or n == "goatNeck":
			role = "neck"
		elif p == head or p.def.get("head", false):
			role = "head"
		elif n.begins_with("trunk"):
			role = "trunk"
		elif n.begins_with("arm"):
			role = "arm"
		elif n.begins_with("claw"):
			role = "claw"
		if role == "":
			continue
		var lim: float = ROLE_LIM[role]
		# Necks and heads may bend much further when they strike than when they idle; a
		# scorpion's tail curls right up over its back.
		var jlim := 1.25 if role == "neck" or role == "head" else (1.35 if role == "tail" and by_name.has("stinger") else lim)
		if p.joint is Generic6DOFJoint3D:
			var j: Generic6DOFJoint3D = p.joint
			for ax in ["x", "y", "z"]:
				j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -jlim)
				j.call("set_param_" + ax, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, jlim)
			if role == "head" and p == breath_part() and sp.breath != null:
				# The head that breathes fire is raised and tipped freely on its dipped neck, to
				# point the jaws at whatever the fire is to fall on.
				j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -NECK_DIP)
				j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, NECK_DIP)
			if role == "neck":
				# A neck bows far forward to bring the jaws down to the prey (the limit's sign is
				# the joint's own, so it is opened both ways: held to 0.3 one way, the hydra's
				# heads snapped at the air two yards over the man); it does not swing round
				# sideways into the body beside it (the cerberus's outer heads lolled in through
				# its middle one).
				j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -NECK_DIP)
				j.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, NECK_DIP)
				j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.7)
				j.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.7)
				j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -0.35)
				j.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.35)
		# Strong enough to hold up everything hanging off it (a neck carries its head).
		var carried := 0.0
		var heady := false   # a tail that ends in a head (the chimera's serpent): a neck, held up
		var stack := [p]
		while not stack.is_empty():
			var c: VoxelPart = stack.pop_back()
			carried += c.mass
			heady = heady or (c != p and c.def.get("head", false))
			stack.append_array(c.child_parts)
		var reach := maxf(p.half_ext.x, maxf(p.half_ext.y, p.half_ext.z)) * 2.0
		var mt := 60.0 * carried * reach + 20.0
		if role == "tail" and by_name.has("stinger"):
			mt *= 5.0   # it holds the whole arched tail and the sting up over the back
		var rest := PD.quat_of(p.parent_part).inverse() * PD.quat_of(p)
		# A neck modelled leaning far back over the spine is carried more upright.
		var up := rest * Vector3.UP
		var lean := maxf(0.0, atan2(-up.z, up.y) - 0.35) if role == "neck" else 0.0
		anim.append({"part": p, "role": role, "rest": rest, "i": anim.size(), "max_t": mt, "lean": lean, "heady": heady and role == "tail"})

## The dragon is a living thing between its attacks, not a machine waiting for the next one
## (user: it is too robotic): it breathes slow and deep (the neck and the folded wings rise and
## fall with it), its head never holds still (it glances off to one side, at a sound, at the
## stands, and back to its prey; less with the prey close), the neck weaves on more than one beat,
## the end of the tail curls and flicks on its own, and now and then it rouses, spreading and
## shaking out its wings. None of it while it strikes, breathes fire, flies or is down.
const ROUSE_T := 1.6
func _dragon_tick(dt: float, dist: float) -> void:
	var near := clampf((dist - 2.0 * S) / (6.0 * S), 0.15, 1.0) if dist < INF else 1.0
	ai.glance_t = float(ai.get("glance_t", 1.0)) - dt
	if float(ai.glance_t) <= 0.0:
		var g: Vector2 = ai.get("glance", Vector2.ZERO)
		if g.length() > 0.01:
			ai.glance = Vector2.ZERO
			ai.glance_t = life_rng.randf_range(1.0, 3.2)
		else:
			ai.glance = Vector2(life_rng.randf_range(-0.5, 0.5), life_rng.randf_range(-0.22, 0.12)) * near
			ai.glance_t = life_rng.randf_range(0.35, 1.0)
	var gn: Vector2 = ai.get("glance_now", Vector2.ZERO)
	ai.glance_now = gn.lerp(ai.get("glance", Vector2.ZERO), minf(1.0, dt * 8.0))   # a quick turn of the head, not a slide
	ai.rouse = maxf(0.0, float(ai.get("rouse", 0.0)) - dt)
	ai.rouse_cool = float(ai.get("rouse_cool", 5.0 + life_rng.randf() * 5.0)) - dt
	if float(ai.rouse_cool) <= 0.0:
		ai.rouse_cool = life_rng.randf_range(9.0, 16.0)
		if not flying and strikes.is_empty() and breath_t <= 0.0 and dist > 3.0 * S:
			ai.rouse = ROUSE_T

func _dragon_life(role: String, i: int, p: VoxelPart) -> Vector3:
	var calm := 0.0 if (not strikes.is_empty() or breath_t > 0.0 or breath_mark is Vector3 or flying or down_t > 0.0) else 1.0
	var ph := slot * 1.7 + i * 1.3
	var heave := sin(time * 0.9 / sqrt(S) + slot)   # the slow, deep breath
	var o := Vector3.ZERO
	match role:
		"neck":
			o.y = (sin(time * 0.43 + ph) * 0.6 + sin(time * 1.07 + ph * 2.0) * 0.4) * 0.12 * calm
			o.x = (heave * 0.06 + sin(time * 0.31 + ph) * 0.05) * calm
		"head":
			var g: Vector2 = ai.get("glance_now", Vector2.ZERO)
			o.y = g.x * calm
			o.x = (g.y + sin(time * 1.9 + ph) * 0.025) * calm
		"tail":
			o.y = (sin(time * 1.3 - i * 0.9 + ph) * 0.5 + sin(time * 2.6 - i * 1.6) * 0.5) * 0.08 * (1.0 + 0.7 * i)
			o.x = sin(time * 0.7 + ph) * 0.05 * (1.0 + 0.5 * i)
		"wing":
			var side := signf(float(p.def.get("wing", 0))) if float(p.def.get("wing", 0)) != 0.0 else signf(p.pa.x)
			var r: float = float(ai.get("rouse", 0.0))
			var rk := clampf(minf(r / 0.4, (ROUSE_T - r) / 0.3), 0.0, 1.0) * calm
			o.z = side * heave * 0.05 * calm - side * rk * (0.75 + 0.2 * sin(time * 9.0 + ph))
	return o

## A gust (Gaze "gust"): the wings go up over `wind` seconds, and then beat hard for GUST_BEAT more. Drawing only; the guests see it in the host's parts.
const GUST_BEAT := 0.7
func flare_wings(wind: float) -> void:
	ai["gust"] = wind + GUST_BEAT
	ai["gust_wind"] = wind

## Drives every animated joint: breathing, looking at the prey, tails swaying and lashing,
## snakes' bodies travelling in waves, wings beating or flaring, trunks swinging, and the
## strikes on top. Each part moves on its own surviving voxels; a part that hangs or is off
## is left to the physics, and a damaged one moves less.
func _animate(dt: float, moving: bool, yaw_rate: float, to: Vector3, dist: float, cur: float) -> void:
	var breath := sin(time * 1.7 / sqrt(S) + slot)
	var track := 0.0
	if breath_mark is Vector3:
		to = Vector3((breath_mark as Vector3).x - torso.global_position.x, 0, (breath_mark as Vector3).z - torso.global_position.z).normalized()
		dist = 1.0
	if dist < INF:
		var dy := atan2(to.x, to.z) - cur
		track = clampf(atan2(sin(dy), cos(dy)), -0.9, 0.9)
	# (No prey: a many-headed beast looks at the man by it, and weaves, as it would idling at its ease: WEAVE_*.)
	var weave: bool = target == null and sp.get("multiHead", false) and alive
	if weave and dist == INF and watch != null and is_instance_valid(watch) and watch.get("alive") and watch.get("torso") != null:
		var wv: Vector3 = (watch.torso as Node3D).global_position - torso.global_position
		wv.y = 0.0
		if wv.length() > 0.2:
			dist = wv.length()
			to = wv.normalized()
			var wdy := atan2(to.x, to.z) - cur
			track = clampf(atan2(sin(wdy), cos(wdy)), -0.9, 0.9)
	var wf := wing_fns()
	var life := species == "dragon"
	if float(ai.get("gust", 0.0)) > 0.0:
		ai.gust = maxf(0.0, float(ai.gust) - dt)
	if life:
		_dragon_tick(dt, dist)
	_breath_track(dt)
	var threat: bool = ai.mode == "crouch" or ai.mode == "snarl" or ai.mode == "breathe" or ai.mode == "aim"
	for a in anim:
		var p: VoxelPart = a.part
		if p.severed or p.hanging or p.parent_part.severed:
			continue
		var role: String = a.role
		var i: int = a.i
		var off := Vector3.ZERO
		match role:
			"tail":
				if by_name.has("stinger"):
					# Arched up over the back, the sting poised above the head, swaying (raised higher
					# still and quivering as a manticore makes ready to fling its spikes).
					var vk: float = clampf(float(ai.get("volley", 0.0)) / VOLLEY_WIND, 0.0, 1.0)
					var held: float = float(CURLED_TAIL[species].get(String(p.part_name), [0.0])[0]) if CURLED_TAIL.has(species) else 1.0
					off.x = held + 0.05 * sin(time * 1.3 + i) + vk * (0.25 + 0.06 * sin(time * 40.0 + i)) * (-0.8 if CURLED_TAIL.has(species) else 1.0)
					off.y = sin(time * 0.9 - i * 0.6) * 0.12 + track * 0.25
				else:
					var k := 0.18 + (0.22 if moving else 0.0) + (0.3 if threat or ai.mode == "charge" else 0.0)
					off.y = sin(time * (2.4 if moving else 1.1) - i * 0.8) * k - yaw_rate * 0.12
					off.x = 0.04 * breath
			"coil":
				off.y = sin(gait * 1.3 - i * 1.5) * (0.6 if moving else 0.1) + sin(time * 0.5 + i) * 0.05
			"neck":
				off.y = track * 0.45 + sin(time * 0.9 + i * 1.7) * 0.08 + yaw_rate * 0.08 + clampf(breath_yaw * 0.8, -0.6, 0.6)
				off.x = -0.04 * breath + (0.25 if ai.mode == "aim" else 0.0) + float(a.lean) + _lunge_dip() + _breath_aim("neck")
				if weave:
					# (Each neck its own slow swing, two beats that never line up with the others': swaying like grass, not in step.)
					# (The middle neck of the Cerberus sways half as far in yaw: its head hung between the other two, which weave on either side of it, and swung into them.)
					off.y += (sin(time * WEAVE_NECK_W.x + i * 2.1) * WEAVE_NECK.x + sin(time * WEAVE_NECK_W.y + i * 4.3) * WEAVE_NECK.y) * (0.5 if String(p.part_name) == "neckM" else 1.0)
					off.x += sin(time * WEAVE_NECK_W.z + i * 1.7) * WEAVE_NECK.z + WEAVE_NOD
			"head":
				off.y = track * (0.4 if p.parent_part == torso else 0.25) + sin(time * 0.7 + i * 2.1) * 0.06
				if p == breath_part():
					off.y += clampf(breath_yaw * 0.6, -0.5, 0.5)   # the jaws turned onto the mark
				off.x = 0.03 * breath + (0.35 if ai.mode == "aim" or ai.mode == "charge" and sp.ai == "charger" else 0.0)
				if sp.ai == "path" and float(ai.get("charge_t", 0.0)) > 0.0:
					off.x += 0.4   # head down, tusks levelled at him
				elif _stomping():
					off.x -= 0.35 if float(ai.stomp) > STOMP_DOWN else -0.2   # the head thrown up, then down
				off.x -= 0.45 * _lunge_dip()
				if weave:
					off.y += sin(time * WEAVE_HEAD_W.x + i * 3.1) * WEAVE_HEAD.x
					off.x += sin(time * WEAVE_HEAD_W.y + i * 2.3) * WEAVE_HEAD.y + WEAVE_NOD
				if p == breath_part():
					off.x += _breath_aim("head")   # the jaws turned onto the mark
			"wing":
				var side := signf(float(p.def.get("wing", 0))) if float(p.def.get("wing", 0)) != 0.0 else signf(p.pa.x)
				var wfn: float = wf.x if side < 0.0 else wf.y
				var gl: float = float(ai.get("gust", 0.0))
				if gl > 0.0:
					if gl > GUST_BEAT:
						# Up and quivering, the beat coming.
						off.z = -side * (0.95 * clampf(1.0 - (gl - GUST_BEAT) / maxf(0.2, float(ai.get("gust_wind", 0.9))), 0.0, 1.0) + 0.04 * sin(time * 30.0)) * wfn
					else:
						off.z = (side * sin(time * 17.0) * 0.95 - side * 0.15) * wfn
				elif flying:
					off.z = side * sin(time * 6.5) * 0.8 * wfn
				elif species == "ostrich":
					off.z = side * (sin(gait * 2.0) * 0.3 if moving else 0.05 * breath)
				elif threat:
					off.z = -side * 0.35
				else:
					off.z = side * (0.2 + 0.03 * breath)
			"trunk":
				off.x = sin(time * 0.8 + i) * 0.22
				off.y = sin(time * 0.55 + i) * 0.25
				if _stomping():
					off.x = -1.1 if float(ai.stomp) > STOMP_DOWN else 0.6   # raised high, trumpeting; then flung down
					off.y *= 0.3
				elif float(ai.get("charge_t", 0.0)) > 0.0:
					off.x = -0.8   # curled up out of the way of the tusks
					off.y *= 0.2
			"arm":
				off.y = -track * 0.3 * signf(p.pa.x)
				off.x = -0.25 if dist < 2.5 * S else 0.0
			"claw":
				off.y = signf(p.pa.x) * (0.15 + 0.15 * sin(time * 3.0 + i))
		if life:
			off += _dragon_life(role, i, p)
		var lim: float = ROLE_LIM[role]
		if role == "tail" and by_name.has("stinger"):
			lim = 1.3
		var st: float = strikes.get(p, 0.0)
		if role == "neck" or role == "head":
			# Struck with, the neck is let fall onto the prey rather than held up over it.
			var lunging := _fire_lunge() >= 1.0
			# (A neck striking down is not held up at all: a dragon's, held a quarter up, never
			# brought its jaws within two yards of a man's head.)
			_hold_up(p, a.max_t * ((0.0 if role == "neck" else 0.25) if st > 0.0 and float(wind.get(p, 0.0)) <= 0.0 else 1.0), dt)
			if lunging:
				# Fire poured out with the neck thrust down and forward over the prey, the head level.
				lim = NECK_DIP
		if a.get("heady", false):
			# A tail that carries a head is a neck: it bears its own weight and its head's (user:
			# the chimera's serpent hung limp, its head at its hocks. Driven as a tail it gave by
			# half a radian at each joint under the head's weight, down to the joints' stops).
			_hold_up(p, a.max_t, dt)
		var wn: float = ROLE_WN[role]
		if (role == "neck" or role == "head") and _fire_lunge() >= 1.0:
			wn *= 1.6   # the thrust is quick and hard, not a slow sway forward
		if st > 0.0:
			off += _strike_pose(p, role, st, track, dist)
			if role == "neck" or role == "head":
				lim = NECK_DIP if role == "neck" else 1.2
		if p.flinch_t > 0.0:
			off.x -= p.flinch_t * 0.9
		off = off.clamp(Vector3(-lim, -lim, -lim), Vector3(lim, lim, lim)) * (0.3 + 0.7 * p.function())
		if role == "tail" and by_name.has("stinger"):
			# The arched tail carries the whole chain and the sting: held like a leg, not swung.
			motor_rel(p, p.parent_part, Quaternion.from_euler(off) * a.rest, 14.0, a.max_t, dt, 0.5)
		elif p == breath_part() and _fire_lunge() >= 1.0 and _breath_mark_now() is Vector3:
			_aim_jaws(p, a.max_t, dt)   # breathing, the head is aimed in the world, not posed on the neck
		else:
			# A neck striking is driven hard: under a dragon's head it bowed a third of the way
			# down in the time of the bite.
			# (A neck drives the head it carries as well as itself, a head turns about its joint,
			# not its middle: _carried_k. Driven as if nothing hung on it, a neck under a heavy
			# head swung and bobbed with every step, a cerberus's three heads like weights on
			# springs, user: too wobbly.)
			# Only a many-headed beast's (the cerberus's three heads were the weights on springs;
			# driven so, a dragon breathed round a wall and a boar's tusks fell short), and no more
			# than a step can take: braked ten times as hard, a neck's own swing was turned round
			# within the step, and the heads buzzed, turning back every other step.
			var load_k := 1.0
			if (role == "neck" or role == "head") and sp.get("multiHead", false):
				load_k = minf(_carried_k(p), CARRIED_STEP / maxf(1e-4, 2.0 * 0.9 * wn * dt))
			pd_relative(p, p.parent_part, Quaternion.from_euler(off) * a.rest, wn, 0.9, a.max_t * (2.0 if st > 0.0 and role == "neck" else 1.0), dt, load_k, 0.5)

## How much more there is to turn at a part's joint than the part about its own middle: itself
## swung about the joint and all that hangs off it (a neck's head), against its own inertia, the
## one the drive is reckoned on (1 with nothing on it; at most CARRIED_MAX).
const CARRIED_MAX := 10.0
const CARRIED_STEP := 0.8   # the most of a joint's swing its drive's braking takes out in one step
func _carried_k(p: VoxelPart) -> float:
	if p.parent_part == null:
		return 1.0
	var jp: Vector3 = p.parent_part.global_transform * p.pa
	var own := PD.inertia_of(p)
	var all := own + p.mass * (p.global_position - jp).length_squared()
	var stack := p.child_parts.duplicate()
	while not stack.is_empty():
		var c: VoxelPart = stack.pop_back()
		if c.severed:
			continue
		all += PD.inertia_of(c) + c.mass * (c.global_position - jp).length_squared()
		stack.append_array(c.child_parts)
	return clampf(all / own, 1.0, CARRIED_MAX)

## A neck holds up its head against gravity: the drive alone only knows the neck's own weight,
## and a long neck under a heavy head sank back flat along the spine.
func _hold_up(p: VoxelPart, max_t: float, dt: float) -> void:
	var jp: Vector3 = p.parent_part.global_transform * p.pa
	var tq := Vector3.ZERO
	var stack := [p]
	while not stack.is_empty():
		var c: VoxelPart = stack.pop_back()
		if c.severed:
			continue
		tq += (c.global_position - jp).cross(Vector3(0.0, c.mass * gravity, 0.0))
		stack.append_array(c.child_parts)
	tq = PD.clamp_len(tq * (0.3 + 0.7 * p.function()), max_t)
	p.apply_torque_impulse(tq * dt)
	p.parent_part.apply_torque_impulse(-tq * dt)

func _strike_pose(p: VoxelPart, role: String, st: float, track: float, _dist: float) -> Vector3:
	# The wind-up: drawn back the opposite way to the blow that is coming.
	if float(wind.get(p, 0.0)) > 0.0:
		match role:
			"neck":
				return Vector3(-0.4, track * 0.3, 0)                                    # the neck rears up
			"head":
				if (species == "elephant" or species == "mammoth") and ai.get("gore", false):
					return Vector3(0.6, track * 0.3, 0)                                   # the head lowered, the tusks levelled at him
				if species == "elephant" or species == "mammoth":
					return Vector3(0.2, -signf(float(ai.get("sweep", 1.0))) * 0.45, 0)    # the tusks swung the other way, low
				if species == "boar":
					return Vector3(-0.15, -signf(float(ai.get("sweep", 1.0))) * 0.45, 0)   # the tusks swung the other way
				if species == "bull" or species == "goat" or species == "rhino":
					return Vector3(0.35, 0, 0)                                           # the horns lowered
				return Vector3(-0.4, track * 0.3, 0)                                    # the jaws drawn back
			"tail":
				if CURLED_TAIL.has(species):
					return Vector3(float(CURLED_TAIL[species].get(String(p.part_name), [0.0, 0.0, 0.0])[1]), track * 0.3, 0)
				return Vector3(-0.3, track * 0.3, 0)                                    # the sting cocked higher
			"claw":
				return Vector3(0, signf(p.pa.x) * 0.35, 0)                              # the pincer opened wide
			"arm":
				return Vector3(0.35, 0, 0)
		return Vector3.ZERO
	match role:
		"neck":
			# Dip the neck as far as it takes to bring the head down to the prey.
			var drop := 0.0
			if target and is_instance_valid(target):
				var hd: VoxelPart = p.child_parts[0] if not p.child_parts.is_empty() else p
				drop = clampf((hd.global_position.y - target.torso.global_position.y) / maxf(0.5, p.half_ext.y * 2.0 + 0.3), 0.0, NECK_DIP - 0.3)
			return Vector3(0.3 + drop, track * 0.3, 0)
		"head":
			if (species == "elephant" or species == "mammoth") and ai.get("gore", false):
				return Vector3(0.6 - 1.05 * clampf(1.0 - st / 0.5, 0.0, 1.0), track * 0.3, 0)   # the tusks driven up into him
			if species == "elephant" or species == "mammoth":
				return Vector3(0.4, signf(float(ai.get("sweep", 1.0))) * (0.6 - st), 0)   # a tusk sweep, low across him
			if species == "boar":
				return Vector3(0.1, signf(float(ai.get("sweep", 1.0))) * (0.6 - st), 0)   # a tusk sweep
			if species == "rhino":
				return Vector3(0.12, track * 0.3, 0)                                   # a forward horn thrust, low
			if species == "bull" or species == "goat":
				return Vector3(-0.3, 0, 0)                                              # the horn toss
			return Vector3(0.45, track * 0.3, 0)                                        # a bite
		"tail":
			if CURLED_TAIL.has(species):
				return Vector3(float(CURLED_TAIL[species].get(String(p.part_name), [0.0, 0.0, 0.0])[2]), track * 0.3, 0)
			return Vector3(0.3, track * 0.3, 0)                                        # the sting driven forward over the back
		"claw":
			return Vector3(0, -signf(p.pa.x) * 0.45, 0)                                # the pincer snaps shut
		"arm":
			return Vector3(-0.4, 0, 0)
	return Vector3.ZERO

## A strike: `wind_s` seconds of wind-up (by WINDUP when < 0; 0 when something else, a crouch
## or a rearing, already showed it coming), then `t_` seconds of the blow itself. `imp` is
## [body, impulse] given when the blow goes.
## Every beast's blows come at this pace: a bite a second bled a man white before he could
## answer one; half as long again between them is a fight.
const STRIKE_PACE := 1.45

func _strike(p: VoxelPart, t_: float, cool: float, imp: Array = [], wind_s := -1.0) -> void:
	var w: float = wind_s
	if w < 0.0:
		w = float(WINDUP.get("leg" if p.def.get("leg", false) else _role_of(p), 0.25))
	strikes[p] = t_ + w
	wind[p] = w
	p.set_meta("stung", false)
	p.set_meta("landed", false)
	p.set_meta("strike_lead", true)
	# Keener it comes again sooner (a quarter sooner at the top of the scale), slacker it waits
	# longer (half again at the bottom); as it is everywhere but training.
	strike_cool[p] = cool * STRIKE_PACE * (1.0 + (0.7 - clampf(skill, 0.0, 1.0)) * 0.85)
	if not imp.is_empty():
		pending[p] = imp
	# A head on a neck strikes with the neck: it dips and drives forward with it.
	var nk := p.parent_part
	if nk and not nk.severed and String(nk.part_name).begins_with("neck"):
		strikes[nk] = t_ + w
		wind[nk] = w
		nk.set_meta("strike_lead", false)
	if w <= 0.0:
		_strike_go(p)

## The wind-up is over: the blow goes.
func _strike_go(p: VoxelPart) -> void:
	wind.erase(p)
	if p.jaw_pivot:
		jaw_t = JAW_T
	if pending.has(p):
		var imp: Array = pending[p]
		pending.erase(p)
		if is_instance_valid(imp[0]) and not imp[0].severed:
			imp[0].apply_central_impulse(_lunge_at(imp[0]) if imp.size() > 2 and imp[2] == "aim" else imp[1])
	# A gore has the whole beast behind it: it lunges on as the tusks come up, a stride's worth
	# (the head alone drove them up short of him, user).
	if p == head and (species == "elephant" or species == "mammoth") and ai.get("gore", false) and target and is_instance_valid(target) and ground_ok:
		var to: Vector3 = target.torso.global_position - torso.global_position
		to.y = 0.0
		torso.apply_central_impulse(to.normalized() * GORE_LUNGE * live_mass())
	# A paw or a foot only hurts while it swings.
	if p.def.get("leg", false):
		var lo := lower_of(p)
		if lo:
			lo.def["bite"] = true
			lo.strike_ok = -1   # (Combat._may_strike reads it)
			lo.def["claw"] = SWIPERS.has(kin) and species != "gorilla"
			lo.def["fist"] = species == "gorilla"   # a punch, not a rake
		# The ostrich kicks with a hop: both feet off the sand for the blow.
		if species == "ostrich" and ground_ok:
			var m := live_mass()
			var to := Vector3.ZERO
			if target and is_instance_valid(target):
				to = target.torso.global_position - torso.global_position
				to.y = 0.0
				to = to.normalized()
			torso.apply_central_impulse(Vector3(0, 2.4, 0) * m + to * 1.4 * m)
	if on_strike.is_valid():
		on_strike.call(self, p)

## A head's lunge as it snaps: at the nearest of him (his head or his trunk), fast enough to
## cover the distance in the snap. (Aimed where he was a quarter second before, at one speed
## whatever the distance, a hydra's heads stopped a hand short of him: 88 strikes, 10 bites.)
func _lunge_at(h: VoxelPart) -> Vector3:
	if target == null or not is_instance_valid(target) or not target.get("torso"):
		return Vector3.ZERO
	var at: Vector3 = target.torso.global_position
	if target.get("head") and not target.head.severed and h.global_position.distance_to(target.head.global_position) < h.global_position.distance_to(at):
		at = target.head.global_position
	var to: Vector3 = at - h.global_position
	return to.normalized() * clampf(to.length() / 0.18, 3.5, 7.5) * h.mass

func _role_of(p: VoxelPart) -> String:
	for a in anim:
		if a.part == p:
			return a.role
	return "head" if p == head or p.def.get("head", false) else ""

## The sting's tip is a needle: driven home it goes in point first, as hard as the scorpion's
## strike, however glancing the contact of its little collider. Only a sting that touched him
## (the physics' contact of the stinger on one of his parts) is a blow, once per sting.
func _sting_reach() -> void:
	if not by_name.has("stinger") or not strikes.has(by_name.stinger) or target == null or not is_instance_valid(target) or not target.alive or Combat.current == null:
		return
	var stg: VoxelPart = by_name.stinger
	if stg.get_meta("stung", false) or float(wind.get(stg, 0.0)) > 0.0:
		return
	# The sting is aimed all the way in, at his trunk as it is now (the blow's push was aimed
	# when the tail cocked, and he had moved by the time it came down): the tail's muscles steer
	# the tip onto him, as fast as a scorpion strikes and no faster.
	var aim: Vector3 = target.torso.global_position + Vector3(0, 0.1, 0)
	var to_aim: Vector3 = aim - stg.global_position
	if to_aim.length() < 1.6 * maxf(S, 0.6):
		var want: Vector3 = to_aim.normalized() * 5.0 * maxf(S, 0.6)
		stg.apply_central_impulse(PD.clamp_len((want - stg.linear_velocity) * stg.mass * 0.35, 40.0 * S * stg.mass))
	var q: VoxelPart = Combat.current.touch_by(stg, target, 0.05)
	if q == null or q.severed:
		return
	stg.set_meta("stung", true)
	var tip: Vector3 = stg.global_transform * Vector3(0, -stg.half_ext.y, stg.half_ext.z)
	var dir: Vector3 = (q.global_position - tip).normalized()
	var J := bite_power * 0.8 * harm_k
	var was: bool = target.alive
	var res: Dictionary = target.apply_hit(q, {"impulse": J, "type": "point", "hardness": 0.9, "sharpness": 1.0, "point": tip, "dir": dir, "axis": dir})
	target.last_attacker = self
	Combat.current.hit.emit({"kind": "hit", "att_part": stg, "p": tip, "dir": dir, "J": J, "type": "point", "char": target, "part": q, "attacker": self, "res": res, "killed": was and not target.alive, "bite": true})
	bit(stg, q, res, dir)

func _tick_strikes(dt: float) -> void:
	_sting_reach()
	if species == "gorilla":
		_ape_drive()
	_head_drive()
	for p in strike_cool.keys():
		strike_cool[p] -= dt
	for p in strikes.keys():
		strikes[p] -= dt
		if wind.has(p) and is_instance_valid(p):
			wind[p] -= dt
			if wind[p] <= 0.0:
				if p.get_meta("strike_lead", false):
					_strike_go(p)
				else:
					wind.erase(p)   # a neck or a tail segment carried along with the strike
		if strikes[p] <= 0.0 or not is_instance_valid(p) or p.severed:
			strikes.erase(p)
			wind.erase(p)
			pending.erase(p)
			if is_instance_valid(p) and p.def.get("leg", false):
				p.set_meta("ape", "")
				var lo := lower_of(p)
				if lo:
					lo.def["bite"] = false
					lo.strike_ok = -1
					lo.def["claw"] = false
					lo.set_meta("power", 1.0)

## The ape's arms at work in a blow, the way a man's arm drives his hand: in the wind-up the
## fist is drawn back to the shoulder, then the arm drives it at the man (straight, swung round
## from the side, or brought down from above) at the blow's speed, as hard as its pull allows,
## the body taking the push back. Once the fist is on him the drive stops: the blow has landed.
func _ape_drive() -> void:
	if target == null or not is_instance_valid(target) or not target.get("torso"):
		return
	var tv: Vector3 = torso.linear_velocity
	for arm in strikes.keys():
		if not is_instance_valid(arm) or String(arm.get_meta("ape", "")) == "":
			continue
		var lo := lower_of(arm)
		if lo == null or lo.severed or lo.get_meta("landed", false):
			continue
		var kind := String(arm.get_meta("ape"))
		var b: Dictionary = APE_BLOWS[kind]
		var aim: Vector3 = target.head.global_position if target.get("head") and not target.head.severed else target.torso.global_position
		var to: Vector3 = aim - torso.global_position
		to.y = 0.0
		to = to.normalized()
		var side := Vector3(-to.z, 0, to.x) * signf(arm.pa.x)
		var want: Vector3
		if float(wind.get(arm, 0.0)) > 0.0:
			# Drawn back: the fist to the shoulder (a hook out to the side, a slam up over the head).
			var sh: Vector3 = arm.global_position
			var back := sh - to * 0.35 * S + Vector3.UP * 0.25 * S
			if kind == "hook":
				back += side * 0.4 * S
			elif kind == "slam":
				back = sh + Vector3.UP * 0.9 * S - to * 0.15 * S
			want = (back - lo.global_position) * 6.0
		else:
			var dir: Vector3 = (aim - lo.global_position).normalized()
			match kind:
				"hook":
					dir = (dir + side * 0.45).normalized()
				"slam":
					dir = (dir + Vector3(0, -0.7, 0)).normalized()
			want = dir * float(b.speed) * sqrt(S)
			if Combat.current and Combat.current.touch_by(lo, target, 0.02) != null:
				lo.set_meta("landed", true)
				continue
		var dv: Vector3 = want - (lo.linear_velocity - tv)
		var acc := dv / maxf(0.02, get_physics_process_delta_time() * 4.0)
		acc = acc.limit_length(APE_PULL * sqrt(S))
		var f := acc * lo.mass
		lo.apply_central_force(f)
		torso.apply_central_force(-f * 0.5)

## A head on a long neck (a dragon's, an ostrich's) strikes the way the ape's arm drives its
## fist: drawn back and up on the neck in the wind-up, then driven down at the man at the
## strike's speed, the body taking the push back, until the jaws are on him. A kick of an
## impulse alone was taken back by the neck's own spring before it got there.
const HEAD_SPEED := 5.5
const HEAD_PULL := 120.0
func _head_drive() -> void:
	if target == null or not is_instance_valid(target) or not target.get("torso"):
		return
	# Every head striking now, each on its own neck (a hydra's heads were left to the snap's one
	# push and stopped a hand short of him, his half metre off them: 88 strikes, 10 bites).
	for h in (heads if sp.get("multiHead", false) else [head]):
		if is_instance_valid(h) and not h.severed and h.parent_part != torso and strikes.has(h) and not h.get_meta("landed", false):
			_drive_head(h)

func _drive_head(h: VoxelPart) -> void:
	# At his head and shoulders, high, where a long neck reaches down to (its root will not let
	# it fold down to his belly).
	var aim: Vector3 = target.head.global_position if target.get("head") and not target.head.severed else target.torso.global_position
	var tv: Vector3 = torso.linear_velocity
	var want: Vector3
	if float(wind.get(h, 0.0)) > 0.0:
		var to: Vector3 = aim - torso.global_position
		to.y = 0.0
		to = to.normalized()
		want = (h.parent_part.global_position + Vector3.UP * 0.3 * S - to * 0.2 * S - h.global_position) * 5.0
	else:
		want = (aim - h.global_position).normalized() * HEAD_SPEED * sqrt(S)
		if Combat.current and Combat.current.touch_by(h, target, 0.03) != null:
			h.set_meta("landed", true)
			return
	var acc := ((want - (h.linear_velocity - tv)) / maxf(0.02, get_physics_process_delta_time() * 4.0)).limit_length(HEAD_PULL * sqrt(S))
	var f := acc * h.mass
	h.apply_central_force(f)
	# The neck goes with it, its end most, the body taking the push back.
	var nk: VoxelPart = h.parent_part
	var fn := acc * nk.mass * 0.6
	nk.apply_force(fn, h.global_position - nk.global_position)
	torso.apply_central_force(-(f + fn) * 0.5)

## How near the tips of its tusks come to `tp` (on the ground), INF without them; how near they
## start a gore (the lunge carries them on to him), and the lunge (m/s, the whole beast).
const GORE_REACH := 0.95
const GORE_LUNGE := 1.6
func _tusk_reach(tp: Vector3) -> float:
	var best := INF
	for n in ["tuskTipL", "tuskTipR"]:
		var q: VoxelPart = by_name.get(n)
		if q != null and not q.severed:
			best = minf(best, Vector2(q.global_position.x - tp.x, q.global_position.z - tp.z).length())
	return best

## Whether `p` is in a strike now: its own, or the part's it hangs from; on a tusker (TUSKERS) a
## tusk's tip or its middle too, by the head that drives the tusk (a gore's blow is the tusk's,
## not the head's).
const TUSKERS := ["elephant", "mammoth", "boar"]
func strikes_with(p: VoxelPart) -> bool:
	if strikes.has(p) or (p.parent_part != null and strikes.has(p.parent_part)):
		return true
	if TUSKERS.has(species):
		var q := p.parent_part
		while q != null and String(q.part_name).begins_with("tusk"):
			q = q.parent_part
			if q != null and strikes.has(q):
				return true
	return false

func _ready_to_strike(p: VoxelPart) -> bool:
	return strike_cool.get(p, 0.0) <= 0.0 and not strikes.has(p)

## (The dragon rakes with its foreclaws a man who has got in under its chest, where no neck
## can bring the jaws down: a man with a sword stood there a whole bout and was bitten once.)
const SWIPERS := ["lion", "tiger", "bear", "griffin", "cerberus", "chimera", "manticore", "ostrich", "gorilla", "dragon"]
const TIGER_PIN := 0.65    # how often a tiger's pounce that lands bears the man down
const TIGER_RAKES := 3     # the forepaws' blows on him then

## The attacks each body can still make, each needing the parts it is made with.
func _abilities(dt: float, t, to: Vector3, dist: float, cur: float) -> void:
	_tick_strikes(dt)
	if t == null or not t.alive or flying or hug != null or down_t > 0.0:
		return
	var facing := Vector3(sin(cur), 0, cos(cur)).dot(to)
	var reach: float = torso.half_ext.z + head.half_ext.z * 2.0 + 0.5
	var tp: Vector3 = _wild(t.torso.global_position)
	# Many heads: each snaps on its own, when it is in reach and ready, so the bites come staggered.
	if sp.get("multiHead", false):
		ai.heads_gap = maxf(0.0, float(ai.get("heads_gap", 0.0)) - dt)
		for h in heads:
			if float(ai.heads_gap) > 0.0:
				break   # (one head at a time: HEADS_GAP)
			var reach_h: float = (h.parent_part.half_ext.y * 2.0 if h.parent_part != torso else 0.0) + h.half_ext.z * 2.0 + 0.4
			if h.def.get("bite", false) and part_ok(h, 0.2) and h.can_bite() and _ready_to_strike(h) and Vector2(h.global_position.x - tp.x, h.global_position.z - tp.z).length() < reach_h:
				_strike(h, 0.5, 1.4 + rng.randf() * 1.7, [h, Vector3.ZERO, "aim"])   # (fewer snaps, now that they land: about the old bites a minute)
				ai.heads_gap = HEADS_GAP
				# The body comes on behind the striking head, so the next heads reach too (a hydra
				# backing off after its lunge snapped at the air a yard short).
				if dist > 0.8 * S and not strikes.has(torso):
					strikes[torso] = 0.5
					torso.apply_central_impulse(to * live_mass() * 1.0)
	# A head on a long neck (a dragon's, an ostrich's, a rearing snake's) strikes down at the
	# prey on its own when it is in reach of the neck, without the whole body lunging.
	if not sp.get("multiHead", false) and head.parent_part != torso and part_ok(head, 0.2) and head.can_bite() and _ready_to_strike(head):
		var nk: VoxelPart = head.parent_part
		var hp := head.global_position
		var flat := Vector2(hp.x - tp.x, hp.z - tp.z).length()
		if flat < (nk.half_ext.y * 2.0 + head.half_ext.z * 2.0) * 1.1 and part_ok(nk, 0.2):
			_strike(head, 0.6, 1.3 + rng.randf() * 0.8, [head, (tp - hp).normalized() * 3.2 * head.mass])
	# The sting: the tail arches forward over the back and the stinger drives at the prey.
	if by_name.has("stinger"):
		var stg: VoxelPart = by_name.stinger
		var chain_ok := fn_of(["tail"]) > 0.3
		if species != "manticore" and part_ok(stg, 0.2) and chain_ok and _ready_to_strike(stg) and dist < reach * 1.3 and facing > 0.3:
			_strike(stg, 0.7, 2.2 + rng.randf(), [stg, (tp + Vector3(0, 0.3, 0) - stg.global_position).normalized() * maxf(30.0 * S, 4.0 * stg.mass)])
			for n in ["tail", "tail2", "tail3"]:
				if by_name.has(n) and part_ok(by_name[n], 0.1):
					strikes[by_name[n]] = strikes[stg]
					wind[by_name[n]] = wind[stg]
					by_name[n].set_meta("strike_lead", false)
		# The manticore's tail is not long enough to sting over its back at a man before it: it
		# stings one at its side or behind it (flanking the claws), within the tail's reach.
		# (Only there, at its flank behind its middle or behind it: it struck at a man before it too,
		# as a scorpion does, and never reached him, one sting in eight bouts. Curled forward over
		# its back as its tail now is, user, the sting hangs over its shoulders and came down on a
		# man under its chest every time, twelve in eight. Before its middle a man is its jaws' and
		# its claws'; the tail stays poised.)
		elif species == "manticore" and part_ok(stg, 0.2) and chain_ok and _ready_to_strike(stg) and stg.global_position.distance_to(tp) < 1.3 * S \
				and (torso.global_transform.affine_inverse() * tp).z < -torso.half_ext.z * 0.15:
			_strike(stg, 0.7, 2.2 + rng.randf(), [stg, (tp + Vector3(0, 0.3, 0) - stg.global_position).normalized() * maxf(30.0 * S, 4.0 * stg.mass)])
	if species == "manticore":
		_volley(dt, tp, dist, facing)
	# Pincers snap at whatever is in front of them.
	for n in ["clawL", "clawR"]:
		if by_name.has(n):
			var c: VoxelPart = by_name[n]
			if part_ok(c, 0.2) and _ready_to_strike(c) and c.global_position.distance_to(tp) < 0.9 * S:
				_strike(c, 0.25, 0.9 + rng.randf() * 0.6, [c, (tp - c.global_position).normalized() * maxf(18.0 * S, 3.5 * c.mass)])
	if species == "gorilla":
		_ape_blows(dt, t, to, dist, facing)
	# A forepaw swipe (or the ostrich's kick): a working front leg lashes out.
	# The tiger's rake on a man it bore down: the forepaws in turn, quick.
	if species == "tiger" and int(ai.get("rakes", 0)) > 0:
		ai.rake_t = float(ai.get("rake_t", 0.0)) - dt
		if float(ai.rake_t) <= 0.0:
			var paw = by_name.get("legFL" if int(ai.rakes) % 2 == 1 else "legFR")
			ai.rakes = int(ai.rakes) - 1
			ai.rake_t = 0.3
			if paw and not leg_gone(paw) and dist < reach * 1.4 and not strikes.has(paw):
				var lo_r := lower_of(paw)
				_strike(paw, 0.25, 0.2, [lo_r, (tp - lo_r.global_position).normalized() * maxf(20.0 * S, 4.0 * lo_r.mass)] if lo_r else [], 0.08)
	if SWIPERS.has(kin) and species != "gorilla" and dist < reach * 1.1 and facing > 0.5:
		var best: VoxelPart = null
		var best_f := 0.35
		for n in ["legFL", "legFR"]:
			if by_name.has(n):
				var l: VoxelPart = by_name[n]
				var f := fn_of([n])
				if not leg_gone(l) and f > best_f and _ready_to_strike(l):
					best = l
					best_f = f
		if best and rng.randf() < dt * 2.0:
			var lo := lower_of(best)
			_strike(best, 0.35, 1.6 + rng.randf(), [lo, (tp - lo.global_position).normalized() * maxf(20.0 * S, 4.0 * lo.mass) * best_f] if lo else [])
	# Tusks sweep sideways, horns toss upward, both only with something left of them.
	# Close in, a charger works at him with them, blow on blow, instead of only charging home.
	var close_in := dist < reach * 0.95
	if species == "boar" and horn_fn() > 0.2 and part_ok(head) and _ready_to_strike(head) and dist < reach * 0.95 and facing > 0.4:
		ai.sweep = -1.0 if rng.randf() < 0.5 else 1.0
		_strike(head, 0.5, (1.1 if close_in else 2.0) + rng.randf() * (0.6 if close_in else 1.0))
	# An elephant or a mammoth gores, as a real one does (user): from as far as its tusks reach,
	# not its head, it lowers its head with the tusks levelled at him and drives them up and on
	# into him, the head's weight behind them (_strike_pose); with him off to one side it swings
	# them across him, low. The blow is the tusks' own (strikes_with), as heavy and as fast as
	# they come.
	if (species == "elephant" or species == "mammoth") and horn_fn() > 0.2 and part_ok(head) and _ready_to_strike(head) and facing > 0.4 and (_tusk_reach(tp) < GORE_REACH or dist < reach * 0.95):
		ai.gore = facing > 0.75 and rng.randf() < 0.75
		ai.sweep = -1.0 if rng.randf() < 0.5 else 1.0
		var flat := Vector3(to.x, 0.0, to.z).normalized()
		var drive := (flat + Vector3(0.0, 0.45, 0.0)).normalized() * maxf(30.0 * S, 2.5 * head.mass) * horn_fn()
		_strike(head, 0.5, 1.3 + rng.randf() * 0.9, [head, drive] if ai.gore else [])
	# In reach by the body's length, or by the head itself: a rhino's horn, pressed to a man's
	# chest in its charge, was still short of the body's reach and shoved him a stride along the
	# sand without once striking.
	var head_d := Vector2(head.global_position.x - tp.x, head.global_position.z - tp.z).length()
	if (species == "bull" or species == "rhino" or species == "goat") and horn_fn() > 0.2 and part_ok(head) and _ready_to_strike(head) and (dist < reach or head_d < head.half_ext.z * 2.0 + 0.6) and facing > 0.6:
		# The toss is the head's own swing (see _strike_pose); only a small lift on top of it, so a
		# man is thrown about like by a bull, not launched into the air.
		_strike(head, 0.25 if species == "rhino" else 0.35, (1.1 if close_in else 1.8) + rng.randf() * (0.6 if close_in else 1.0), [head, Vector3(0, 4.0 * S * horn_fn(), 0)] if species != "rhino" else [])

## The manticore's volley (the beast of Ctesias, its tail set with stings it shoots like
## arrows): a man out of reach of its claws, it stands, raises the tail high over its back with a
## roar (the warning: time to close in or get out of the line), and flings a spread of poisoned
## spikes at him (Match._volley). A few seconds between volleys.
const VOLLEY_WIND := 0.8
func _volley(dt: float, tp: Vector3, dist: float, facing: float) -> void:
	var stg: VoxelPart = by_name.get("stinger")
	if stg == null:
		return
	ai.volley_cool = float(ai.get("volley_cool", 2.0)) - dt
	if float(ai.get("volley", 0.0)) > 0.0:
		ai.volley = float(ai.volley) - dt
		if float(ai.volley) <= 0.0 and on_volley.is_valid() and part_ok(stg, 0.2):
			on_volley.call(self, stg.global_position, tp)
	elif float(ai.volley_cool) <= 0.0 and part_ok(stg, 0.2) and fn_of(["tail"]) > 0.3 and dist > 1.6 * S and dist < 5.0 * S and facing > 0.5:
		_start_volley()

func _start_volley() -> void:
	ai.volley = VOLLEY_WIND
	ai.volley_cool = 5.0 + rng.randf() * 2.5
	if on_roar.is_valid():
		on_roar.call(self)

## Whether any part of this body is in contact with `c` (Combat's touches): every hold, squeeze,
## roll and trample is real only while it is.
func _touching(c, within := 0.25) -> bool:
	return Combat.current != null and Combat.current.touching(self, c, within)

## The force (N) this body is bearing on `c` through its contacts, read off the physics: the
## contact impulse of the last step over the step.
func _touch_force(c) -> float:
	if Combat.current == null:
		return 0.0
	return Combat.current.touch_impulse(self, c, 0.3) / maxf(0.001, get_physics_process_delta_time())

## A hold made physical: a joint from this part to the other's at the point of contact, so the
## limb stays in the jaws and the man in the arms as long as the hold lasts (freed with it).
func _hold(a: VoxelPart, b: VoxelPart, at: Vector3) -> void:
	if a == null or b == null or a.severed or b.severed:
		return
	var j := _joint_at(a, b, at, false)
	holds.append(j)
	a.set_meta("held", b)
	a.set_meta("hold_joint", j)
	# The man held knows it (his own arm drives stand back: a hand pushed round to the front
	# against an ape's grip on it flung him into the air).
	var held = b.fighter
	if held != null and held != self and is_instance_valid(held):
		held.set_meta("beast_hold", self)
		if not hold_targets.has(held):
			hold_targets.append(held)

var hold_targets: Array = []   # the men this body has hold of (_hold), told when it lets go

func _free_holds() -> void:
	for j in holds:
		if j and is_instance_valid(j):
			j.queue_free()
	holds.clear()
	for f in hold_targets:
		if is_instance_valid(f) and f.has_meta("beast_hold") and f.get_meta("beast_hold") == self:
			f.remove_meta("beast_hold")
	hold_targets.clear()
	for n in ["legFLLo", "legFRLo"]:
		if by_name.has(n):
			by_name[n].set_meta("gripped", false)
			by_name[n].set_meta("held", null)
			by_name[n].set_meta("hold_joint", null)
			by_name[n].set_meta("grip_at", null)

## The ape's blows, each a swing of its own and each as hard as the swing (APE_BLOWS: the wind-up,
## the blow, the rest after, how fast the arm drives the fist (m/s, for an ape of scale 1), and
## how hard the fist may land for it): a jab straight from the shoulder, a hook swung wide and
## across, and both fists raised and slammed down together. Out of reach it beats its chest and
## roars. The fist is driven like a man's hand (_ape_drive): the arm's pull, not a kick from
## nowhere, so it lands only where it gets to and as hard as it is going when it does.
const APE_BLOWS := {
	"jab": {"wind": 0.2, "t": 0.3, "cool": 1.1, "speed": 7.5, "power": 0.9},
	"hook": {"wind": 0.3, "t": 0.35, "cool": 1.6, "speed": 8.0, "power": 1.3},
	"slam": {"wind": 0.5, "t": 0.4, "cool": 3.2, "speed": 9.0, "power": 1.8},
}
const APE_PULL := 160.0   # the most the arm accelerates its fist, m/s² (a man's arm is near 100)

# The ape's beating of a man it holds (_rag_doll): it starts when the hold is RAG_AT seconds from its end
# (0.45 s of it gone), on a man no bigger than RAG_SIZE of its own size, with a hand on him: the point
# of him nearest a fist that holds him within RAG_GRIP_GAP (of the ape's size) of the fist itself, and
# the beating goes on while it stays so (out of the hand for RAG_GRIP_LOST, it is over). The man is
# lifted for RAG_LIFT, brought down (RAG_DOWN at most for him to meet the sand), held on the sand
# RAG_REST, RAG_SLAMS times over. The fist goes up RAG_TOP (of the ape's size) over the shoulder, at
# RAG_RISE_V and RAG_FALL_V (m/s for an ape of scale 1), a blow's strength at most RAG_PULL.
# How hard he lands is read off him: he lands when the sand stops him (a part of him within RAG_LOW
# of it, his body, going faster than RAG_HARD, down to RAG_STOP of that speed), and RAG_SETTLE later
# the speed it took off him is the blow (Social.landing_blow, a thrown man's law).
const RAG_AT := 2.55
const RAG_SIZE := 0.8
const RAG_SLAMS := 3   # (two while its nerve is gone: a cowed ape tires of it sooner)
const RAG_BORED := 0.3   # (the man's vitality below which a landing is the last: the ape drops him)
const RAG_LIFT := 0.55
const RAG_RAMP := 0.2   # (s over which the arm's pull builds up at the start of a lift and of a blow)
const RAG_RAMP_MIN := 0.3
const RAG_DOWN := 0.9
const RAG_REST := 0.2
const RAG_TOP := 0.8
const RAG_BACK := 0.1   # (of the fists' pull, the trunk takes back)
const RAG_ROOT := 10.0   # (how hard its feet hold the trunk where it stands, 1/s)
const RAG_REACH := 0.9
const RAG_GRIP_GAP := 0.05
const RAG_GRIP_LOST := 0.1
const RAG_RISE_V := 6.0
const RAG_FALL_V := 11.0
const RAG_PULL := 120.0
const RAG_VMAX := 22.0
const RAG_STAGGER := 0.35
const RAG_LOW := 0.4
const RAG_HARD := 6.0
const RAG_STOP := 0.6
const RAG_SETTLE := 0.06
const RAG_REAR := -0.8   # (the trunk's pitch, rad: up on its hind legs for the lift, thrown forward for the blow)
const RAG_LEAN := 0.35
const RAG_TOSS_V := 5.0
const RAG_TOSS_UP := 2.5

func _ape_blows(dt: float, t, to: Vector3, dist: float, facing: float) -> void:
	if float(ai.get("beat", 0.0)) > 0.0:
		ai.beat = float(ai.beat) - dt
		# A blow of the drum each time a fist comes in (the arms swap at the same count).
		var k := int(maxf(0.0, float(ai.beat)) * 9.0)
		if k != int(ai.get("beat_k", -1)) and ai.beat > 0.0:
			ai.beat_k = k
			if on_thump.is_valid():
				on_thump.call(self)
	var arms := []
	for n in ["legFL", "legFR"]:
		if by_name.has(n) and not leg_gone(by_name[n]) and fn_of([n]) > 0.35 and _ready_to_strike(by_name[n]):
			arms.append(by_name[n])
	var reach: float = torso.half_ext.z + 1.6 * S
	if arms.is_empty() or float(ai.get("rear", 0.0)) > 0.0:
		return
	if dist > reach * 1.6:
		# Out of reach: now and then it rears a little and drums its chest.
		if float(ai.get("beat", 0.0)) <= 0.0 and float(ai.get("beat_cool", 0.0)) <= 0.0 and arms.size() == 2 and rng.randf() < dt * 0.35:
			ai.beat = 1.3
			ai.beat_cool = 7.0 + rng.randf() * 5.0
			if on_roar.is_valid():
				on_roar.call(self)
		ai.beat_cool = float(ai.get("beat_cool", 0.0)) - dt
		return
	if float(ai.get("beat", 0.0)) > 0.0:
		ai.beat = 0.0   # a man in reach ends the display
	# Cowed by the blows it has taken it swings less often and waits longer between (nerve);
	# backing off (struck, or out of a hold) it throws none.
	if dist > reach * 1.15 or facing < 0.5 or ai.mode == "recover" or rng.randf() > dt * 2.2 * (0.35 + 0.65 * nerve):
		return
	# Close in, a fist already on him and the hug ready, it grapples instead (control): the
	# blows are for the rest.
	if dist < 1.3 * S and ai.bite_cool <= 0.0 and front_fn() > 0.35 and part_ok(head, 0.15) and not _paws_on(t, 0.05).is_empty():
		return
	var kind := "jab"
	var r := rng.randf()
	if arms.size() == 2 and r < 0.25 and dist < reach:
		kind = "slam"
	elif r < 0.6:
		kind = "hook"
	var b: Dictionary = APE_BLOWS[kind]
	var swing := [arms[rng.randi() % arms.size()]] if kind != "slam" else arms
	for arm in swing:
		var lo := lower_of(arm)
		if lo == null:
			continue
		arm.set_meta("ape", kind)
		lo.set_meta("power", float(b.power))
		lo.set_meta("landed", false)
		_strike(arm, float(b.t), (float(b.cool) + rng.randf() * 0.5) * (2.0 - nerve), [], float(b.wind))
	if kind == "slam":
		# The body comes down behind the fists.
		torso.apply_central_impulse((to * 0.6 + Vector3(0, -0.3, 0)) * live_mass() * 0.8)

## The hydra's wounds close: voxels grow back, a few at a time, on necks and heads that are still
## on, next to flesh that is still there, never on burnt flesh, only on a part let be for a few
## seconds (REGROW_REST) and never more than a quarter of it. A head cut off stays off: no new
## heads. (Four every 0.6 s, up to half the part, the moment a blow had landed: the wounds closed
## faster than a man could cut, and its heads could not be destroyed at all, user. Then three
## every 0.6 s after three seconds let be; slower still, its fight a little easier, user.)
const REGROW_REST := 4.0
const REGROW_TICK := 0.8
func _regrow(dt: float) -> void:
	ai.regrow_t = float(ai.get("regrow_t", REGROW_TICK)) - dt
	if ai.regrow_t > 0.0:
		return
	ai.regrow_t = REGROW_TICK
	for p in parts:
		var n: String = p.part_name
		if p.severed or p.hanging or not (n.begins_with("neck") or n.begins_with("head") or p == head) or not p.spots.is_empty():
			continue
		if time - float(p.get_meta("struck_t", -99.0)) < REGROW_REST:
			continue
		var lost: int = p.fx.size() - p.alive_count
		var done: int = regrown.get(p, 0)
		if lost <= 0 or done >= int(p.fx.size() * 0.25):
			continue
		var live := {}
		for i in p.fx.size():
			if p.alive[i]:
				live[Vector3i(p.fx[i], p.fy[i], p.fz[i])] = true
		var back := PackedInt32Array()
		for i in p.fx.size():
			if p.alive[i]:
				continue
			var c := Vector3i(p.fx[i], p.fy[i], p.fz[i])
			for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				if live.has(c + d):
					back.append(i)
					break
			if back.size() >= 3:
				break
		if not back.is_empty():
			p.restore_voxels(back)
			regrown[p] = done + back.size()
			p.hp = minf(100.0, p.hp + 2.0)
