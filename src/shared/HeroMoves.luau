-- Every hero move as plain numbers, so a move can be tuned without touching the code that plays it
-- (src/client/HeroAnim.client.luau). Change a number, press Play in Studio, look.
--
-- A move is a list of key poses. Each key has:
--   t      the time in seconds from the press
--   ease   how it gets there from the key before: "out" (fast, then slows: strikes), "inout" (smooth),
--          "back" (overshoots a little, then settles: recoveries), "in" (slow, then fast: falls)
--   hold   true = stay in the pose of the key before (the short freeze on impact, "hit-stop")
--   and the pose itself: each joint's turn in degrees { forward/back, twist, sideways }, plus
--   Drop   how far the body crouches, in studs (the legs bend so the feet stay on the ground)
--   Push   how far the body lunges forward, in studs
--   Shift  how far the hips move sideways towards the hero's left (over the front foot), in studs
-- NoPlant = true on a clip: the feet are not pinned to the ground while it plays (spins, jumps). Every other move
-- plants the feet where they stood (HeroAnim solves the legs), so lunges and twists never slide them.
-- A joint that a key leaves out is back at rest in that key. The first key always starts from wherever the
-- hero was, so presses chain into each other instead of snapping.
--
-- Signs (R15): shoulder/hip forward-up = +x, arm out to the side = +z on the right arm and -z on the left,
-- elbow bend = +x, wrist (RWrist/LWrist) tips the held sword up = +x and towards the hero's left = +y (as seen
-- with the arm hanging), knee bend = -x, Waist/Root twist to the hero's left = +y, Root lean forward = -x.
-- Timing rules from 6A: strike contact within about 0.07 s of the press (the server hits at once),
-- hit-stop 0.055-0.12 s taken out of the recovery, recoveries overshoot and settle.

local HeroMoves = {}

-- which move each hero plays for its attack (F), second (E) and third (R) ability. A list = a combo:
-- presses within ComboWindow seconds of each other play the next one.
HeroMoves.Moves = {
	Swordmaster = { AttackReadyAt = { "slashRight", "slashLeft", "chop" }, WhirlwindReadyAt = "spin", LeapReadyAt = "leap" },
	RuneMage = { AttackReadyAt = { "cast", "castLeft" }, WhirlwindReadyAt = "raise", LeapReadyAt = "slam" },
	BeastHunter = { AttackReadyAt = { "shoot" }, WhirlwindReadyAt = "cast", LeapReadyAt = "raise" },
	Engineer = { AttackReadyAt = { "wrench", "wrenchBack" }, WhirlwindReadyAt = "raise", LeapReadyAt = "slam" },
}
HeroMoves.ComboWindow = 0.9

-- the ready stance a hero falls into after fighting (held CombatStance seconds after the last move), and how
-- strongly it shows while walking (0 = only when standing still)
HeroMoves.CombatStance = 3.5
HeroMoves.StanceWhileWalking = 0.35
HeroMoves.Stance = {
	-- (the sword held upright in front of the right shoulder, as in the target's recovery pose)
	Swordmaster = { Drop = 0.2, Root = { -4, 14, 0 }, Waist = { 0, -8, 0 }, Neck = { 0, -6, 0 },
		RShoulder = { 30, 0, 12 }, RElbow = { 60, 0, 0 }, LShoulder = { 20, 0, -16 }, LElbow = { 40, 0, 0 } },
	RuneMage = { Drop = 0.08, Waist = { 3, 0, 0 }, RShoulder = { 22, 0, 6 }, RElbow = { 20, 0, 0 },
		LShoulder = { 18, 0, -18 }, LElbow = { 45, 0, 0 } },
	BeastHunter = { Drop = 0.14, Root = { -3, 8, 0 }, RShoulder = { 10, 0, 6 }, LShoulder = { 20, 0, -8 },
		LElbow = { 20, 0, 0 } },
	Engineer = { Drop = 0.1, Waist = { 4, 0, 0 }, RShoulder = { 25, 0, 6 }, RElbow = { 40, 0, 0 },
		LShoulder = { 10, 0, -10 } },
}

-- planted feet: when a move starts from standing, the left foot steps out this far (studs forward, studs to the
-- right) into a wide fighting stance in Time seconds, lifted Lift studs at the middle of the step; then both feet
-- stay where they stand until the hero walks off (HeroAnim bends the legs to reach them)
-- MinDrop: while planted the hips stay at least this low, so the front leg always reaches its foot (with the hips at
-- full height the stepped-out foot lifted 0.25 studs in each recovery, 2026-12-13)
-- two-handed clips (TwoHand): the left hand grips this far below the right fist, towards the pommel (studs)
HeroMoves.TwoHandGap = 0.45
-- Hold: a small pose added on top of everything for heroes that carry their weapon in a
-- particular way (the mage's fist turned so the staff stands up, the hunter's bow hand).
HeroMoves.Hold = {
	RuneMage = { RWrist = { 90, 0, 0 } },
	BeastHunter = { LWrist = { 90, 0, 0 } },
}
-- BowHalf: half the bow's height in studs, where the string is tied (string visual only).
HeroMoves.BowHalf = 2.1
-- BowString: how far behind the handle the bow's tips and its string are (studs; 0.6 to 0.9 on the nine bows)
HeroMoves.BowString = 0.7

-- where a hand holds a weapon, in the hand's own space (the server welds weapons there, HeroAnim aims with it): the
-- avatar's own grip point. (Lemp 2026-12-24: "the weapons are a few millimetres below the hand": they hung on the
-- hand's lower edge, right for Roblox's old flat hand only; on a C shaped hand that is 0.4 studs under the opening.)
function HeroMoves.Grip(hand)
	local grip = hand:FindFirstChild("RightGripAttachment") or hand:FindFirstChild("LeftGripAttachment")
	return grip and grip:IsA("Attachment") and grip.Position or Vector3.new(0, -hand.Size.Y / 2, 0)
end

HeroMoves.PlantStep = { Time = 0.1, Lift = 0.22, L = { 0.5, -0.1 }, R = { -0.1, 0.05 }, MinDrop = 0.2 }

-- life that is always on (all heroes)
HeroMoves.Life = {
	LeanPerSpeed = 0.32, -- degrees of forward lean per stud/s of running speed
	LeanMax = 9,
	LeanPerAccel = 0.05, -- extra lean while speeding up (back while braking), degrees per stud/s²
	BankPerTurn = 0.05, -- sideways bank into turns, degrees per degree/s of turning
	BankMax = 7,
	ShoulderCounter = 0.35, -- shoulders turn against the stride (share of the hips' swing), capped below
	ShoulderCounterMax = 6,
	BreathDeg = 1.6, -- chest rise when standing, degrees
	BreathHz = 0.32,
	LeanSpring = { Hz = 3.2, Damping = 0.7 }, -- how lean and bank follow speed
	-- the head and the free arm trail the body a little (overlap): a spring on what the move asks of them
	Follow = { Hz = 7, Damping = 0.48, Joints = { "Neck", "LShoulder", "LElbow" } },
}

-- the knock-out fall tips the body about a line this high above the ground (studs at scale 1): half the body's
-- depth, so the back rests on the ground instead of in it
HeroMoves.FallPivot = 0.6

-- the arm shakes for a moment on impact (6A: arm shudder at 34 Hz)
HeroMoves.ShudderHz = 34

HeroMoves.Clips = {
	-- Swordmaster combo 1: a forehand cut from high over the right shoulder diagonally down across the body to
	-- the left hip (key poses matched to reviews/anim/hero_round1/target_slashRight.png). The sword's angle in
	-- the side view is about shoulder + elbow + wrist (x): 0 = pointing forward, 90 = up, 180 = back.
	-- EndsIn = a hero: the last key is that hero's ready stance, which then simply stays (no dip back to rest).
	slashRight = {
		Shudder = { From = 0.07, To = 0.13, Joint = "RShoulder", Deg = 4 },
		EndsIn = "Swordmaster",
		Keys = {
			-- wind-up: the chest coils towards the sword, the blade cocked up over the right shoulder
			{ t = 0.035, ease = "out", Drop = 0.16, Root = { -2, -16, 0 }, Waist = { 2, -40, 0 }, Neck = { 0, 24, 0 },
				RShoulder = { 160, 0, 75 }, RElbow = { 30, 0, 0 }, RWrist = { -60, 0, 0 }, LShoulder = { 35, 0, -25 },
				LElbow = { 55, 0, 0 } },
			-- contact: lunged into the cut, the blade forward and down across to the left
			{ t = 0.07, ease = "out", Drop = 0.42, Push = 0.5, Shift = 0.15, Root = { -12, 0, 0 }, Waist = { -6, 14, 0 },
				Neck = { 0, -8, 0 }, RShoulder = { 45, 0, -55 }, RElbow = { 5, 0, 0 }, RWrist = { -75, 40, 0 },
				LShoulder = { -35, 0, -25 }, LElbow = { 25, 0, 0 } },
			{ t = 0.13, hold = true },
			-- follow-through: the hilt carried on to the left hip, the chest turned through
			{ t = 0.26, ease = "out", Drop = 0.3, Push = 0.4, Root = { -8, 6, 0 }, Waist = { -4, 26, 0 },
				Neck = { 0, -14, 0 }, RShoulder = { 18, 0, -55 }, RElbow = { 12, 0, 0 }, RWrist = { -80, 50, 0 },
				LShoulder = { -25, 0, -20 } },
			{ t = 0.6, ease = "back" },
		},
	},
	-- combo 2: a backhand cut, from low left across the body to high right
	slashLeft = {
		Shudder = { From = 0.07, To = 0.13, Joint = "RShoulder", Deg = 4 },
		EndsIn = "Swordmaster",
		Keys = {
			-- wind-up: the hand across at the left hip, the blade down, the hips coiled left
			{ t = 0.035, ease = "out", Drop = 0.22, Root = { -3, 20, 0 }, Waist = { 0, 34, 0 }, Neck = { 0, -16, 0 },
				RShoulder = { 35, 0, -55 }, RElbow = { 40, 0, 0 }, RWrist = { -100, 30, 0 }, LShoulder = { -10, 0, -25 } },
			-- contact: the fist in front of the chest, the blade rising about 40 degrees as it sweeps right
			{ t = 0.07, ease = "out", Drop = 0.48, Push = 0.55, Shift = 0.22, Root = { -12, -20, 0 }, Waist = { -6, -40, 0 },
				Neck = { 0, 24, 0 }, RShoulder = { 75, 0, 45 }, RElbow = { 5, 0, 0 }, RWrist = { -40, -10, 0 },
				LShoulder = { 30, 0, -40 }, LElbow = { 30, 0, 0 } },
			{ t = 0.13, hold = true },
			-- follow-through: the arm swept out to the right, the blade up
			{ t = 0.19, ease = "out", Drop = 0.3, Push = 0.4, Root = { -8, -20, 0 }, Waist = { -4, -48, 0 },
				Neck = { 0, 26, 0 }, RShoulder = { 90, 0, 80 }, RElbow = { 8, 0, 0 }, RWrist = { -35, -20, 0 } },
			-- the elbow folds: the blade upright beside the right shoulder
			{ t = 0.34, ease = "inout", Drop = 0.24, Push = 0.25, Root = { -5, -6, 0 }, Waist = { -2, -16, 0 },
				Neck = { 0, 8, 0 }, RShoulder = { 40, 0, 30 }, RElbow = { 50, 0, 0 }, RWrist = { 0, 0, 0 } },
			{ t = 0.6, ease = "back" },
		},
	},
	-- combo 3: the finisher, an overhead chop with both hands. It may land at 0.10 s instead of 0.07 (Lemp
	-- 2026-12-13: at 0.07 the overhead wind-up got one frame and the chop stopped feeling big). TwoHand: the left
	-- hand holds the handle below the right fist (HeroAnim solves the left arm). Shift: the hips move over the
	-- front foot (studs towards the hero's left), which reads as weight without a longer step.
	chop = {
		Shudder = { From = 0.09, To = 0.19, Joint = "RShoulder", Deg = 5 },
		EndsIn = "Swordmaster",
		TwoHand = true,
		ContactBy = 0.1,
		Keys = {
			-- wind-up: up on the back foot, leaning back, the sword high over the head and pointing back
			{ t = 0.06, ease = "out", Drop = 0.02, Root = { 8, 0, 0 }, Waist = { 10, -8, 0 }, Neck = { 4, 0, 0 },
				RShoulder = { 172, 0, 10 }, RElbow = { 40, 0, 0 }, RWrist = { -90, 0, 0 } },
			-- contact: a deep lunge over the front foot, the chest pitched forward, the blade level in front
			{ t = 0.095, ease = "out", Drop = 0.5, Push = 0.6, Shift = 0.25, Root = { -20, 0, 0 }, Waist = { -14, 0, 0 },
				Neck = { 14, 0, 0 }, RShoulder = { 75, 0, -12 }, RElbow = { 0, 0, 0 }, RWrist = { -10, 0, 0 } },
			{ t = 0.2, hold = true },
			-- follow-through: the hands driven down the centre line, the blade 45 degrees below level
			{ t = 0.34, ease = "out", Drop = 0.48, Push = 0.55, Shift = 0.25, Root = { -18, 0, 0 }, Waist = { -12, 0, 0 },
				Neck = { 10, 0, 0 }, RShoulder = { 35, 0, -10 }, RElbow = { 0, 0, 0 }, RWrist = { -80, 0, 0 } },
			{ t = 0.75, ease = "inout" },
		},
	},
	-- Whirlwind: wind up the other way, then one and a quarter turns with the sword held out, then settle
	spin = {
		NoPlant = true, -- (the whole body turns: the feet turn with it)
		Keys = {
			{ t = 0.07, ease = "out", Drop = 0.32, Root = { -6, 25, 0 }, Waist = { 0, 35, 0 }, Neck = { 0, -20, 0 },
				RShoulder = { 90, 0, -45 }, RElbow = { 70, 0, 0 }, LShoulder = { 30, 0, -30 } },
			{ t = 0.42, ease = "inout", Drop = 0.26, Root = { -8, -425, 0 }, Waist = { -4, -15, 0 },
				RShoulder = { 88, 0, 75 }, RElbow = { 5, 0, 0 }, LShoulder = { 70, 0, -70 } },
			{ t = 0.52, ease = "back", Drop = 0.22, Root = { -5, -360, 0 }, Waist = { 0, 6, 0 },
				RShoulder = { 55, 0, 40 }, LShoulder = { 30, 0, -40 } },
			{ t = 0.78, ease = "back", Root = { 0, -360, 0 } },
		},
	},
	-- Leap (the client throws the hero up; it lands about 0.6 s later): tuck, sword over the head, slam
	-- down on landing and stay down for a moment so the eye catches the contact
	leap = {
		NoPlant = true, -- (in the air, then the clip's own landing pose)
		Shudder = { From = 0.6, To = 0.7, Joint = "RShoulder", Deg = 5 },
		Keys = {
			{ t = 0.06, ease = "out", Drop = 0.3, Root = { -12, 0, 0 }, RShoulder = { -35, 0, 25 },
				LShoulder = { -35, 0, -25 } },
			{ t = 0.22, ease = "out", Root = { 10, 0, 0 }, Waist = { 10, 0, 0 }, Neck = { 8, 0, 0 },
				RShoulder = { 170, 0, 12 }, RElbow = { 25, 0, 0 }, LShoulder = { 160, 0, -12 }, LElbow = { 30, 0, 0 },
				RHip = { 65, 0, 0 }, RKnee = { -90, 0, 0 }, LHip = { 35, 0, 0 }, LKnee = { -60, 0, 0 } },
			{ t = 0.5, ease = "inout", Root = { 14, 0, 0 }, Waist = { 14, 0, 0 }, Neck = { 6, 0, 0 },
				RShoulder = { 178, 0, 6 }, RElbow = { 35, 0, 0 }, LShoulder = { 170, 0, -6 }, LElbow = { 40, 0, 0 },
				RHip = { 40, 0, 0 }, RKnee = { -45, 0, 0 }, LHip = { 20, 0, 0 }, LKnee = { -35, 0, 0 } },
			{ t = 0.6, ease = "out", Drop = 0.75, Root = { -22, 0, 0 }, Waist = { -18, 0, 0 }, Neck = { 14, 0, 0 },
				RShoulder = { 28, 0, -8 }, LShoulder = { 30, 0, 8 }, RHip = { 25, 0, 0 } },
			{ t = 0.95, hold = true },
			{ t = 1.3, ease = "back" },
		},
	},

	-- Rune Mage (round 3, from Codex target poses): the staff stands upright in the right fist (Hold); a bolt is
	-- a step in with the staff swung up behind the shoulder, then thrust at the target (Aim) with the left palm beside it
	cast = {
		EndsIn = "RuneMage",
		-- the staff points where the spell goes (from the wind-up on)
		-- (the staff tips forward from upright, like a lance lowered: In 0.06; let go slowly: Out 0.2)
		Aim = { Hand = "R", From = 0, In = 0.06, To = 0.45, Out = 0.2, Reach = 0.9, Up = 0, Lift = 0.25 },
		Keys = {
			{ t = 0.035, ease = "out", Drop = 0.12, Root = { 4, 18, 0 }, Waist = { 6, 22, 0 }, Neck = { 0, -18, 0 },
				LShoulder = { 50, 0, -10 }, LElbow = { 90, 0, 0 } },
			{ t = 0.07, ease = "out", Drop = 0.36, Push = 0.45, Shift = 0.12, Root = { -10, -8, 0 }, Waist = { -6, -12, 0 },
				Neck = { 0, 10, 0 }, LShoulder = { 88, 0, -4 }, LElbow = { 6, 0, 0 }, LWrist = { -60, 0, 0 } },
			{ t = 0.15, hold = true },
			{ t = 0.5, ease = "back" },
		},
	},
	-- the second bolt: the left palm pushes the spell out to the side (round 3 tried it pointed straight ahead with the
	-- body turned: three blind A/Bs preferred this one, the hand stays clear of the body on the phone camera)
	castLeft = {
		EndsIn = "RuneMage",
		Keys = {
			{ t = 0.04, ease = "out", Drop = 0.08, Root = { 4, -6, 0 }, Waist = { 6, -15, 0 }, RShoulder = { 45, 0, 20 },
				RElbow = { 60, 0, 0 }, LShoulder = { 70, 0, -25 }, LElbow = { 70, 0, 0 } },
			{ t = 0.07, ease = "out", Drop = 0.3, Push = 0.35, Shift = 0.1, Root = { -8, 6, 0 }, Waist = { -6, 12, 0 },
				RShoulder = { 60, 0, 10 }, RElbow = { 20, 0, 0 }, LShoulder = { 98, 0, -5 }, LElbow = { 5, 0, 0 } },
			{ t = 0.15, hold = true },
			{ t = 0.45, ease = "back" },
		},
	},
	-- Nova: crouch with the staff low, then rise onto the toes with the staff high over the head, the free hand up
	["RuneMage:raise"] = {
		EndsIn = "RuneMage",
		-- the staff stays upright all through (raising the arm alone turned its head down, 2026-12-13): low in front
		-- the crouch (the staff laid low across the front), then lifted high over the head
		Aim = { Hand = "R", From = 0, In = 0.1, To = 0.75, Out = 0.15, Keys = {
			{ t = 0, Reach = 0.7, Up = 60, Lift = -1.0 },
			{ t = 0.08, Reach = 0.6, Up = -15, Lift = -1.6 },
			{ t = 0.19, Reach = 0.3, Up = 70, Lift = 2.0 },
		} },
		Keys = {
			{ t = 0.08, ease = "out", Drop = 0.5, Root = { -20, 10, 0 }, Waist = { -10, 6, 0 },
				LShoulder = { 40, 0, -40 }, LElbow = { 30, 0, 0 } },
			{ t = 0.19, ease = "out", Drop = -0.05, Root = { 6, 0, 0 }, Waist = { 10, 0, 0 }, Neck = { 16, 0, 0 },
				LShoulder = { 165, 0, -35 }, LElbow = { 10, 0, 0 } },
			{ t = 0.5, hold = true },
			{ t = 0.85, ease = "back" },
		},
	},
	-- Meteor: both hands on the staff high over the head, then the staff's foot driven into the ground in a deep
	-- bend. A big finisher: it lands at 0.22 s (the meteor itself falls later), so the wind-up reads
	["RuneMage:slam"] = {
		Shudder = { From = 0.22, To = 0.32, Joint = "RShoulder", Deg = 4 },
		EndsIn = "RuneMage",
		TwoHand = true,
		-- the staff upright the whole time: high over the head, then its foot driven down in front
		Aim = { Hand = "R", From = 0, In = 0.08, To = 0.75, Out = 0.2, Keys = {
			{ t = 0, Reach = 0.5, Up = 80, Lift = 0 },
			{ t = 0.12, Reach = 0.35, Up = 70, Lift = 1.9 },
			{ t = 0.22, Reach = 0.75, Up = 80, Lift = -1.0 },
		} },
		Keys = {
			{ t = 0.12, ease = "out", Drop = 0.05, Root = { 8, 0, 0 }, Waist = { 12, 0, 0 }, Neck = { 6, 0, 0 } },
			{ t = 0.22, ease = "out", Drop = 0.6, Push = 0.4, Shift = 0.15, Root = { -20, 0, 0 }, Waist = { -24, 0, 0 },
				Neck = { 14, 0, 0 } },
			{ t = 0.5, hold = true },
			{ t = 0.85, ease = "back" },
		},
	},
	-- both arms up and out, held for a moment (summons, buffs, big spells)
	raise = {
		Keys = {
			{ t = 0.1, ease = "out", Drop = 0.3, Root = { -8, 0, 0 }, RShoulder = { -20, 0, 20 }, LShoulder = { -20, 0, -20 } },
			{ t = 0.24, ease = "out", Drop = -0.05, Root = { 8, 0, 0 }, Waist = { 10, 0, 0 }, Neck = { 14, 0, 0 },
				RShoulder = { 150, 0, 40 }, LShoulder = { 150, 0, -40 } },
			{ t = 0.5, hold = true },
			{ t = 0.85, ease = "back" },
		},
	},
	-- both arms high, then down hard, bending at the waist
	slam = {
		Shudder = { From = 0.22, To = 0.32, Joint = "RShoulder", Deg = 4 },
		Keys = {
			{ t = 0.12, ease = "out", Drop = 0.05, Root = { 8, 0, 0 }, Waist = { 10, 0, 0 },
				RShoulder = { 172, 0, 10 }, LShoulder = { 172, 0, -10 } },
			{ t = 0.22, ease = "out", Drop = 0.55, Root = { -18, 0, 0 }, Waist = { -20, 0, 0 },
				RShoulder = { 30, 0, 0 }, LShoulder = { 30, 0, 0 } },
			{ t = 0.5, hold = true },
			{ t = 0.85, ease = "back" },
		},
	},
	-- Beast Hunter (round 3, from Codex target poses): the bow in the LEFT fist, held out at the target and upright
	-- (Aim); the right hand takes the string at the bow, pulls it to the cheek and lets go at 0.07 s (Draw). The keys
	-- turn the body side-on to the shot.
	shoot = {
		EndsIn = "BeastHunter",
		Aim = { Hand = "L", From = 0, To = 0.42, Reach = 1.0, Up = 90, Lift = 0.45 },
		Draw = { Hand = "R", From = 0, Nock = 0.02, Full = 0.06, Release = 0.07, To = 0.16, Nocked = 0.65,
			Cheek = { 0.35, -0.3, 0.15 } },
		Keys = {
			{ t = 0.04, ease = "out", Drop = 0.16, Root = { 0, -34, 0 }, Waist = { 0, -22, 0 }, Neck = { 0, 44, 0 } },
			{ t = 0.07, ease = "out", Drop = 0.2, Root = { 2, -36, 0 }, Waist = { 0, -24, 0 }, Neck = { 0, 46, 0 } },
			-- the string hand flies back past the cheek after the release
			{ t = 0.12, ease = "out", Drop = 0.18, Root = { 2, -36, 0 }, Waist = { 0, -24, 0 }, Neck = { 0, 46, 0 },
				RShoulder = { 80, 0, -10 }, RElbow = { 60, 0, 0 } },
			{ t = 0.3, hold = true },
			{ t = 0.6, ease = "back" },
		},
	},
	-- Net: the right hand swings the net back behind the head, then throws it overhand with a long step, the bow
	-- held low in the left hand. The wind-up turns the hero to its right (right shoulder back), the throw back to
	-- its left (turned the other way it showed its back, 2026-12-13)
	["BeastHunter:cast"] = {
		EndsIn = "BeastHunter",
		Keys = {
			{ t = 0.035, ease = "out", Drop = 0.12, Root = { 6, -24, 0 }, Waist = { 8, -26, 0 }, Neck = { 0, 24, 0 },
				RShoulder = { 160, 0, 60 }, RElbow = { 100, 0, 0 }, LShoulder = { 20, 0, -10 } },
			{ t = 0.07, ease = "out", Drop = 0.4, Push = 0.55, Shift = 0.15, Root = { -14, 14, 0 }, Waist = { -10, 20, 0 },
				Neck = { 0, -14, 0 }, RShoulder = { 100, 0, -5 }, RElbow = { 5, 0, 0 }, RWrist = { -30, 0, 0 },
				LShoulder = { 5, 0, -12 } },
			{ t = 0.14, hold = true },
			{ t = 0.28, ease = "out", Drop = 0.36, Push = 0.5, Shift = 0.15, Root = { -16, 18, 0 }, Waist = { -12, 24, 0 },
				Neck = { 0, -16, 0 }, RShoulder = { 50, 0, -30 }, RElbow = { 10, 0, 0 }, LShoulder = { 5, 0, -12 } },
			{ t = 0.6, ease = "back" },
		},
	},
	-- Wolf call: a crouch, then up with both arms thrown wide and high, the bow raised in the left hand
	["BeastHunter:raise"] = {
		EndsIn = "BeastHunter",
		Keys = {
			{ t = 0.1, ease = "out", Drop = 0.4, Root = { -16, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { -6, 0, 0 },
				RShoulder = { 20, 0, 20 }, RElbow = { 50, 0, 0 }, LShoulder = { 20, 0, -20 }, LElbow = { 50, 0, 0 } },
			{ t = 0.24, ease = "out", Drop = -0.05, Root = { 8, 0, 0 }, Waist = { 12, 0, 0 }, Neck = { 22, 0, 0 },
				RShoulder = { 150, 0, 45 }, RElbow = { 20, 0, 0 }, LShoulder = { 150, 0, -45 }, LElbow = { 20, 0, 0 } },
			{ t = 0.5, hold = true },
			{ t = 0.85, ease = "back" },
		},
	},
	-- Engineer: a wrench swing and a back swing
	wrench = {
		Shudder = { From = 0.07, To = 0.13, Joint = "RShoulder", Deg = 4 },
		Keys = {
			{ t = 0.03, ease = "out", Drop = 0.1, Waist = { 4, -22, 0 }, RShoulder = { 140, 0, 30 }, RElbow = { 50, 0, 0 } },
			{ t = 0.07, ease = "out", Drop = 0.26, Push = 0.4, Root = { -8, 10, 0 }, Waist = { -8, 30, 0 },
				Neck = { 0, -16, 0 }, RShoulder = { 40, 0, -30 }, RElbow = { 10, 0, 0 }, LShoulder = { -20, 0, -15 } },
			{ t = 0.13, hold = true },
			{ t = 0.46, ease = "back" },
		},
	},
	wrenchBack = {
		Shudder = { From = 0.07, To = 0.13, Joint = "RShoulder", Deg = 4 },
		Keys = {
			{ t = 0.03, ease = "out", Drop = 0.1, Waist = { 0, 28, 0 }, RShoulder = { 90, 0, -55 }, RElbow = { 60, 0, 0 } },
			{ t = 0.07, ease = "out", Drop = 0.26, Push = 0.4, Root = { -8, -12, 0 }, Waist = { -6, -34, 0 },
				Neck = { 0, 18, 0 }, RShoulder = { 65, 0, 50 }, RElbow = { 8, 0, 0 }, LShoulder = { 25, 0, -10 } },
			{ t = 0.13, hold = true },
			{ t = 0.48, ease = "back" },
		},
	},

	-- getting hit (any hero): rock back, arms flinch out, then spring back. Plays on top of whatever else runs.
	hurt = {
		Keys = {
			{ t = 0.05, ease = "out", Drop = 0.1, Root = { 9, 0, 5 }, Waist = { 12, 0, 0 }, Neck = { 18, 0, 0 },
				RShoulder = { 25, 0, 25 }, LShoulder = { 25, 0, -25 } },
			{ t = 0.33, ease = "back" },
		},
	},
	-- knocked out: knees buckle, a wobble, then over backwards onto the back (the hero comes back a few seconds
	-- later). Fall = degrees the whole body tips back (about a line under the hips, FallPivot studs up).
	death = {
		Keys = {
			{ t = 0.18, ease = "out", Drop = 0.8, Root = { -14, 0, 0 }, Waist = { -18, 0, 0 }, Neck = { -20, 0, 0 },
				RShoulder = { -10, 0, 12 }, LShoulder = { -10, 0, -12 } },
			{ t = 0.42, ease = "inout", Drop = 0.85, Root = { -10, 10, 6 }, Waist = { -14, 0, 0 }, Neck = { -24, 0, 10 },
				RShoulder = { -5, 0, 16 }, LShoulder = { -5, 0, -16 } },
			{ t = 0.82, ease = "in", Fall = 90, Root = { 0, 10, 4 }, Neck = { -10, 0, 0 },
				RShoulder = { 60, 0, 60 }, LShoulder = { 60, 0, -60 }, RHip = { 25, 0, 0 }, LHip = { 10, 0, 0 },
				RKnee = { -30, 0, 0 }, LKnee = { -12, 0, 0 } },
			{ t = 0.95, ease = "back", Fall = 86, Root = { 0, 10, 4 }, Neck = { -8, 0, 0 },
				RShoulder = { 55, 0, 64 }, LShoulder = { 55, 0, -64 }, RHip = { 22, 0, 0 }, LHip = { 8, 0, 0 },
				RKnee = { -26, 0, 0 }, LKnee = { -10, 0, 0 } },
			{ t = 30, hold = true },
		},
	},
}

-- keyframed clips (round 4, baked from scripts/hero_clips.py into HeroClips): they replace the key-pose clips of the
-- same name
for name, clip in require(script.Parent.HeroClips) do
	HeroMoves.Clips[name] = clip
end

return HeroMoves
