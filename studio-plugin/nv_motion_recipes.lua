-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_motion_recipes (v3)
-- Pustaka resep gerakan deklaratif berbasis fase (Disney Principles:
-- Anticipation, Action/Strike, Follow-through, Recover).
-- Semua sudut adalah delta XYZ lokal Motor6D.Transform (derajat) yang
-- mematuhi batas anatomis nv_joint_limits (siku +X, lutut -X).
-- ══════════════════════════════════════════════════════════════════════

local PoseLibrary = require(script.Parent:WaitForChild("nv_pose_library"))

local Recipes = {}

local function anglesDeg(x, y, z)
	return CFrame.fromEulerAnglesXYZ(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

local function scaleEuler(cf, factor)
	if factor == 1 then return cf end
	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	return CFrame.new(cf.Position * factor)
		* CFrame.fromEulerAnglesXYZ(rx * factor, ry * factor, rz * factor)
end

-- ── Resep berbasis fase (R15 sebagai sumber kebenaran, otomatis dikonversi ke R6) ──
local PHASE_RECIPES = {
	melee_slash = {
		duration = 0.75, loop = false, priority = "Action", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
			{ t = 0.28, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Waist = { -6, -32, 0 }, Neck = { 0, 28, 0 },
				RightShoulder = { 125, -30, 35 }, RightElbow = { 42, 0, 0 }, RightWrist = { -20, 0, 0 },
				LeftShoulder = { 35, 25, -20 }, LeftElbow = { 65, 0, 0 },
			} },
			{ t = 0.48, ease = "CubicV2", dir = "In", pose = "sword_ready", marker = "Hit", joints = {
				Root = { angles = { 4, 14, 0 }, pos = { 0, -0.14, -0.15 } },
				Waist = { 12, 34, 0 }, Neck = { -4, -22, 0 },
				RightShoulder = { -15, 38, -28 }, RightElbow = { 18, 0, 0 }, RightWrist = { 25, 0, 0 },
				LeftShoulder = { -22, -12, -22 }, LeftElbow = { 40, 0, 0 },
			} },
			{ t = 0.68, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Root = { angles = { 3, 18, 0 }, pos = { 0, -0.12, -0.12 } },
				Waist = { 10, 40, 0 }, Neck = { -2, -26, 0 },
				RightShoulder = { -28, 44, -32 }, RightElbow = { 28, 0, 0 }, RightWrist = { 32, 0, 0 },
				LeftShoulder = { -18, -8, -18 }, LeftElbow = { 35, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
		},
	},

	heavy_slash = {
		duration = 1.15, loop = false, priority = "Action2", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
			{ t = 0.36, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Root = { angles = { -8, -26, 0 }, pos = { 0, -0.18, 0.12 } },
				Waist = { -16, -38, -6 }, Neck = { 8, 36, 0 },
				RightShoulder = { 155, -20, 22 }, RightElbow = { 62, 0, 0 }, RightWrist = { -28, 0, 0 },
				LeftShoulder = { 130, 32, -16 }, LeftElbow = { 60, 0, 0 },
			} },
			{ t = 0.52, ease = "CubicV2", dir = "In", pose = "sword_ready", marker = "Hit", joints = {
				Root = { angles = { 14, 18, 0 }, pos = { 0, -0.28, -0.22 } },
				Waist = { 26, 36, 6 }, Neck = { -12, -24, 0 },
				RightShoulder = { -35, 32, -18 }, RightElbow = { 14, 0, 0 }, RightWrist = { 35, 0, 0 },
				LeftShoulder = { -24, -18, -24 }, LeftElbow = { 32, 0, 0 },
			} },
			{ t = 0.72, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Root = { angles = { 16, 22, 0 }, pos = { 0, -0.3, -0.22 } },
				Waist = { 28, 40, 8 }, Neck = { -14, -26, 0 },
				RightShoulder = { -45, 36, -22 }, RightElbow = { 22, 0, 0 }, RightWrist = { 40, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
		},
	},

	punch = {
		duration = 0.58, loop = false, priority = "Action", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.22, ease = "CubicV2", dir = "Out", pose = "guard", joints = {
				Waist = { 4, -24, 0 }, Neck = { -2, 22, 0 },
				RightShoulder = { -24, -14, 24 }, RightElbow = { 108, 0, 0 },
				LeftShoulder = { 62, 22, -14 }, LeftElbow = { 90, 0, 0 },
			} },
			{ t = 0.44, ease = "CubicV2", dir = "In", pose = "guard", marker = "Hit", joints = {
				Root = { angles = { 4, 12, 0 }, pos = { 0, -0.14, -0.12 } },
				Waist = { 10, 32, 0 }, Neck = { -4, -24, 0 },
				RightShoulder = { 92, 12, -6 }, RightElbow = { 8, 0, 0 }, RightWrist = { 0, 0, -15 },
				LeftShoulder = { 45, 24, -22 }, LeftElbow = { 105, 0, 0 },
			} },
			{ t = 0.68, ease = "CubicV2", dir = "Out", pose = "guard", joints = {
				Waist = { 6, 18, 0 },
				RightShoulder = { 74, 8, 4 }, RightElbow = { 34, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
		},
	},

	kick = {
		duration = 0.72, loop = false, priority = "Action", plantFeet = false,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.25, ease = "CubicV2", dir = "Out", pose = "guard", joints = {
				Root = { angles = { -8, -14, -6 }, pos = { 0, -0.12, 0 } },
				Waist = { -6, -12, -8 },
				RightHip = { 88, 0, 12 }, RightKnee = { -112, 0, 0 }, RightAnkle = { -20, 0, 0 },
				LeftHip = { 6, 0, -4 }, LeftKnee = { -12, 0, 0 },
			} },
			{ t = 0.48, ease = "CubicV2", dir = "In", pose = "guard", marker = "Hit", joints = {
				Root = { angles = { -18, -22, -10 }, pos = { 0, -0.06, -0.08 } },
				Waist = { -12, -16, -10 }, Neck = { 12, 24, 0 },
				RightHip = { 96, 0, 14 }, RightKnee = { -6, 0, 0 }, RightAnkle = { -28, 0, 0 },
				LeftHip = { 4, 0, -4 }, LeftKnee = { -8, 0, 0 },
				RightShoulder = { -20, 0, 32 }, RightElbow = { 55, 0, 0 },
			} },
			{ t = 0.72, ease = "CubicV2", dir = "Out", pose = "guard", joints = {
				Root = { angles = { -8, -12, -4 }, pos = { 0, -0.1, 0 } },
				RightHip = { 60, 0, 8 }, RightKnee = { -90, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
		},
	},

	combo_3hit = {
		duration = 1.65, loop = false, priority = "Action2", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
			-- Hit 1: kanan ke kiri
			{ t = 0.14, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Waist = { -4, -30, 0 }, RightShoulder = { 110, -28, 30 }, RightElbow = { 40, 0, 0 },
			} },
			{ t = 0.26, ease = "CubicV2", dir = "In", pose = "sword_ready", marker = "Hit1", joints = {
				Root = { angles = { 4, 12, 0 }, pos = { 0, -0.14, -0.12 } },
				Waist = { 10, 32, 0 }, RightShoulder = { -12, 36, -24 }, RightElbow = { 18, 0, 0 },
			} },
			-- Hit 2: balik kiri ke kanan
			{ t = 0.42, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Waist = { 8, 38, 0 }, RightShoulder = { 24, 48, -32 }, RightElbow = { 55, 0, 0 },
			} },
			{ t = 0.54, ease = "CubicV2", dir = "In", pose = "sword_ready", marker = "Hit2", joints = {
				Root = { angles = { 6, -16, 0 }, pos = { 0, -0.16, -0.18 } },
				Waist = { 12, -32, 0 }, RightShoulder = { 55, -35, 38 }, RightElbow = { 16, 0, 0 },
			} },
			-- Hit 3: tebasan overhead finisher
			{ t = 0.72, ease = "CubicV2", dir = "Out", pose = "sword_ready", joints = {
				Root = { angles = { -10, 0, 0 }, pos = { 0, -0.1, 0.05 } },
				Waist = { -14, -10, 0 }, RightShoulder = { 160, -10, 12 }, RightElbow = { 55, 0, 0 },
				LeftShoulder = { 140, 20, -12 }, LeftElbow = { 55, 0, 0 },
			} },
			{ t = 0.84, ease = "CubicV2", dir = "In", pose = "sword_ready", marker = "Hit3", joints = {
				Root = { angles = { 14, 14, 0 }, pos = { 0, -0.28, -0.25 } },
				Waist = { 26, 26, 0 }, RightShoulder = { -35, 22, -16 }, RightElbow = { 14, 0, 0 },
				LeftShoulder = { -22, -15, -20 }, LeftElbow = { 30, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "sword_ready" },
		},
	},

	jump = {
		duration = 0.9, loop = false, priority = "Movement", plantFeet = false,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "relaxed" },
			{ t = 0.18, ease = "CubicV2", dir = "Out", joints = {
				Root = { angles = { 12, 0, 0 }, pos = { 0, -0.45, 0 } },
				Waist = { 16, 0, 0 }, Neck = { -14, 0, 0 },
				LeftShoulder = { -35, 0, -12 }, LeftElbow = { 45, 0, 0 },
				RightShoulder = { -35, 0, 12 }, RightElbow = { 45, 0, 0 },
				LeftHip = { 48, 0, -6 }, LeftKnee = { -75, 0, 0 }, LeftAnkle = { 22, 0, 0 },
				RightHip = { 48, 0, 6 }, RightKnee = { -75, 0, 0 }, RightAnkle = { 22, 0, 0 },
			} },
			{ t = 0.42, ease = "CubicV2", dir = "Out", marker = "Takeoff", joints = {
				Root = { angles = { -6, 0, 0 }, pos = { 0, 0.35, 0 } },
				Waist = { -8, 0, 0 },
				LeftShoulder = { 115, 0, -18 }, LeftElbow = { 35, 0, 0 },
				RightShoulder = { 115, 0, 18 }, RightElbow = { 35, 0, 0 },
				LeftHip = { 42, 0, -6 }, LeftKnee = { -68, 0, 0 },
				RightHip = { 24, 0, 6 }, RightKnee = { -42, 0, 0 },
			} },
			{ t = 0.72, ease = "CubicV2", dir = "In", marker = "Land", joints = {
				Root = { angles = { 14, 0, 0 }, pos = { 0, -0.5, 0 } },
				Waist = { 18, 0, 0 }, Neck = { -16, 0, 0 },
				LeftShoulder = { 25, 0, -24 }, LeftElbow = { 55, 0, 0 },
				RightShoulder = { 25, 0, 24 }, RightElbow = { 55, 0, 0 },
				LeftHip = { 54, 0, -8 }, LeftKnee = { -82, 0, 0 }, LeftAnkle = { 24, 0, 0 },
				RightHip = { 54, 0, 8 }, RightKnee = { -82, 0, 0 }, RightAnkle = { 24, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "relaxed" },
		},
	},

	dash = {
		duration = 0.45, loop = false, priority = "Action", plantFeet = false,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.25, ease = "CubicV2", dir = "Out", marker = "Dash", joints = {
				Root = { angles = { 26, 0, 0 }, pos = { 0, -0.35, -0.25 } },
				Waist = { 22, 0, 0 }, Neck = { -32, 0, 0 },
				LeftShoulder = { -55, 0, -20 }, LeftElbow = { 32, 0, 0 },
				RightShoulder = { -55, 0, 20 }, RightElbow = { 32, 0, 0 },
				LeftHip = { 48, 0, -6 }, LeftKnee = { -65, 0, 0 },
				RightHip = { -38, 0, 6 }, RightKnee = { -45, 0, 0 },
			} },
			{ t = 0.65, ease = "CubicV2", dir = "Out", joints = {
				Root = { angles = { 18, 0, 0 }, pos = { 0, -0.24, -0.15 } },
				Waist = { 14, 0, 0 }, Neck = { -22, 0, 0 },
				LeftShoulder = { -35, 0, -16 }, LeftElbow = { 40, 0, 0 },
				RightShoulder = { -35, 0, 16 }, RightElbow = { 40, 0, 0 },
				LeftHip = { 30, 0, -6 }, LeftKnee = { -40, 0, 0 },
				RightHip = { -22, 0, 6 }, RightKnee = { -30, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
		},
	},

	dodge_roll = {
		duration = 0.68, loop = false, priority = "Action2", plantFeet = false,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.25, ease = "CubicV2", dir = "Out", pose = "crouch", joints = {
				Root = { angles = { 28, -20, -14 }, pos = { -0.25, -0.75, -0.15 } },
				Waist = { 28, -18, -12 },
			} },
			{ t = 0.55, ease = "CubicV2", dir = "InOut", pose = "crouch", joints = {
				Root = { angles = { 20, 22, 14 }, pos = { 0.2, -0.65, -0.2 } },
				Waist = { 22, 18, 12 },
				LeftShoulder = { 65, 25, -18 }, LeftElbow = { 95, 0, 0 },
				RightShoulder = { 65, -25, 18 }, RightElbow = { 95, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
		},
	},

	block = {
		duration = 0.4, loop = false, priority = "Action", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.45, ease = "CubicV2", dir = "Out", pose = "guard", marker = "Block", joints = {
				Root = { angles = { 6, -24, 0 }, pos = { 0, -0.18, 0.08 } },
				Waist = { 8, -18, 0 }, Neck = { -6, 30, 0 },
				LeftShoulder = { 78, 36, -12 }, LeftElbow = { 108, 0, 0 },
				RightShoulder = { 74, -32, 12 }, RightElbow = { 104, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard", joints = {
				Root = { angles = { 4, -22, 0 }, pos = { 0, -0.15, 0.06 } },
				Waist = { 6, -16, 0 }, Neck = { -4, 28, 0 },
				LeftShoulder = { 74, 34, -12 }, LeftElbow = { 104, 0, 0 },
				RightShoulder = { 70, -30, 12 }, RightElbow = { 100, 0, 0 },
			} },
		},
	},

	cast_spell = {
		duration = 1.3, loop = false, priority = "Action2", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "cast_ready" },
			{ t = 0.35, ease = "CubicV2", dir = "Out", pose = "cast_ready", marker = "Charge", joints = {
				Root = { angles = { -6, 0, 0 }, pos = { 0, -0.14, 0.08 } },
				Waist = { -12, 0, 0 }, Neck = { 10, 0, 0 },
				LeftShoulder = { 95, 36, -14 }, LeftElbow = { 78, 0, 0 }, LeftWrist = { 22, 0, 0 },
				RightShoulder = { 95, -36, 14 }, RightElbow = { 78, 0, 0 }, RightWrist = { 22, 0, 0 },
			} },
			{ t = 0.58, ease = "CubicV2", dir = "In", pose = "cast_ready", marker = "Cast", joints = {
				Root = { angles = { 10, 0, 0 }, pos = { 0, -0.16, -0.18 } },
				Waist = { 14, 0, 0 }, Neck = { -10, 0, 0 },
				LeftShoulder = { 96, -12, -16 }, LeftElbow = { 12, 0, 0 }, LeftWrist = { -28, 0, 0 },
				RightShoulder = { 96, 12, 16 }, RightElbow = { 12, 0, 0 }, RightWrist = { -28, 0, 0 },
			} },
			{ t = 0.78, ease = "CubicV2", dir = "Out", pose = "cast_ready", joints = {
				Root = { angles = { 8, 0, 0 }, pos = { 0, -0.14, -0.14 } },
				Waist = { 10, 0, 0 },
				LeftShoulder = { 88, -16, -22 }, LeftElbow = { 22, 0, 0 },
				RightShoulder = { 88, 16, 22 }, RightElbow = { 22, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "cast_ready" },
		},
	},

	hit_reaction = {
		duration = 0.48, loop = false, priority = "Action3", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
			{ t = 0.22, ease = "CubicV2", dir = "Out", marker = "Impact", joints = {
				Root = { angles = { -16, 12, 0 }, pos = { 0, -0.08, 0.24 } },
				Waist = { -20, 14, -6 }, Neck = { -24, -10, 8 },
				LeftShoulder = { 32, -20, -45 }, LeftElbow = { 40, 0, 0 },
				RightShoulder = { 28, 18, 45 }, RightElbow = { 42, 0, 0 },
				LeftHip = { 16, 0, -6 }, LeftKnee = { -20, 0, 0 },
				RightHip = { -12, 0, 6 }, RightKnee = { -18, 0, 0 },
			} },
			{ t = 0.58, ease = "CubicV2", dir = "InOut", pose = "guard", joints = {
				Root = { angles = { -6, 4, 0 }, pos = { 0, -0.1, 0.1 } },
				Waist = { -8, 6, 0 }, Neck = { -8, 0, 0 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "guard" },
		},
	},

	death = {
		duration = 1.35, loop = false, priority = "Action4", plantFeet = false,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "relaxed" },
			{ t = 0.30, ease = "CubicV2", dir = "Out", joints = {
				Root = { angles = { -14, 8, 6 }, pos = { 0, -0.25, 0.15 } },
				Waist = { -18, 10, 8 }, Neck = { -22, 0, 10 },
				LeftShoulder = { 18, -14, -36 }, LeftElbow = { 50, 0, 0 },
				RightShoulder = { 16, 14, 38 }, RightElbow = { 48, 0, 0 },
				LeftHip = { 34, 0, -8 }, LeftKnee = { -58, 0, 0 },
				RightHip = { 26, 0, 8 }, RightKnee = { -46, 0, 0 },
			} },
			{ t = 0.65, ease = "CubicV2", dir = "In", joints = {
				Root = { angles = { -32, 10, 12 }, pos = { 0, -0.95, 0.45 } },
				Waist = { -22, 8, 10 }, Neck = { -28, 6, 12 },
				LeftShoulder = { -18, -12, -52 }, LeftElbow = { 26, 0, 0 },
				RightShoulder = { -14, 12, 54 }, RightElbow = { 24, 0, 0 },
				LeftHip = { 52, 0, -12 }, LeftKnee = { -96, 0, 0 },
				RightHip = { 42, 0, 12 }, RightKnee = { -84, 0, 0 },
			} },
			{ t = 1.00, ease = "Bounce", dir = "Out", marker = "Collapse", joints = {
				Root = { angles = { -35, 12, 14 }, pos = { 0, -1.35, 0.75 } },
				Waist = { -26, 8, 10 }, Neck = { -30, 12, 14 },
				LeftShoulder = { -26, -10, -68 }, LeftElbow = { 16, 0, 0 },
				RightShoulder = { -22, 10, 68 }, RightElbow = { 14, 0, 0 },
				LeftHip = { 18, 0, -14 }, LeftKnee = { -24, 0, 0 },
				RightHip = { 12, 0, 14 }, RightKnee = { -18, 0, 0 },
			} },
		},
	},

	wave = {
		duration = 1.4, loop = true, priority = "Action", plantFeet = true,
		phases = {
			{ t = 0.00, ease = "CubicV2", dir = "InOut", pose = "relaxed", joints = {
				Waist = { 0, -6, -4 }, Neck = { 0, 8, 6 },
				RightShoulder = { 135, 10, 32 }, RightElbow = { 65, 0, 0 }, RightWrist = { 0, 0, -24 },
			} },
			{ t = 0.25, ease = "CubicV2", dir = "InOut", pose = "relaxed", joints = {
				Waist = { 0, -4, -2 }, Neck = { 0, 6, 2 },
				RightShoulder = { 138, 6, 48 }, RightElbow = { 48, 0, 0 }, RightWrist = { 0, 0, 24 },
			} },
			{ t = 0.50, ease = "CubicV2", dir = "InOut", pose = "relaxed", joints = {
				Waist = { 0, -6, -4 }, Neck = { 0, 8, 6 },
				RightShoulder = { 135, 10, 32 }, RightElbow = { 65, 0, 0 }, RightWrist = { 0, 0, -24 },
			} },
			{ t = 0.75, ease = "CubicV2", dir = "InOut", pose = "relaxed", joints = {
				Waist = { 0, -4, -2 }, Neck = { 0, 6, 2 },
				RightShoulder = { 138, 6, 48 }, RightElbow = { 48, 0, 0 }, RightWrist = { 0, 0, 24 },
			} },
			{ t = 1.00, ease = "CubicV2", dir = "InOut", pose = "relaxed", joints = {
				Waist = { 0, -6, -4 }, Neck = { 0, 8, 6 },
				RightShoulder = { 135, 10, 32 }, RightElbow = { 65, 0, 0 }, RightWrist = { 0, 0, -24 },
			} },
		},
	},
}

-- ── Generator siklik (walk, run, idle, crouch_idle) dalam delta Transform ─────
local function generateLocomotion(rigInfo, opts, isRun)
	local duration = tonumber(opts.duration) or (isRun and 0.65 or 1.0)
	local intensity = tonumber(opts.intensity) or 1.0
	local isR15 = rigInfo.isR15

	local legAngle   = (isRun and 46 or 28) * intensity
	local armAngle   = (isRun and 44 or 22) * intensity
	local elbowBase  = isRun and 72 or 18
	local elbowSwing = (isRun and 24 or 12) * intensity
	local kneeMax    = (isRun and 82 or 44) * intensity
	local torsoLean  = (isRun and 14 or 4) * intensity
	local torsoTwist = (isRun and 12 or 6) * intensity
	local bobAmp     = (isRun and 0.22 or 0.1) * intensity

	local steps = 8
	local keyframes = {}
	for i = 0, steps do
		local frac = i / steps
		local theta = frac * math.pi * 2
		local legPhase = math.sin(theta)
		local armPhase = -legPhase
		local bobY = -math.abs(math.cos(theta)) * bobAmp
		local poses = {}

		if isR15 then
			poses["Root"] = CFrame.new(0, bobY, 0) * anglesDeg(torsoLean * 0.5, legPhase * torsoTwist * 0.5, 0)
			poses["Waist"] = anglesDeg(torsoLean * 0.5, -legPhase * torsoTwist, 0)
			poses["Neck"] = anglesDeg(-torsoLean * 0.6, legPhase * torsoTwist * 0.4, 0)

			poses["LeftHip"]  = anglesDeg(legPhase * legAngle, 0, 0)
			poses["RightHip"] = anglesDeg(-legPhase * legAngle, 0, 0)

			-- Lutut menekuk ke belakang = sudut X NEGATIF pada rig R15 standar
			local lKnee = -math.clamp((math.cos(theta) * 0.5 + 0.5) * kneeMax * (legPhase < 0.2 and 1 or 0.35), 4, 130)
			local rKnee = -math.clamp((-math.cos(theta) * 0.5 + 0.5) * kneeMax * (legPhase > -0.2 and 1 or 0.35), 4, 130)
			poses["LeftKnee"]  = anglesDeg(lKnee, 0, 0)
			poses["RightKnee"] = anglesDeg(rKnee, 0, 0)

			poses["LeftAnkle"]  = anglesDeg(-lKnee * 0.25, 0, 0)
			poses["RightAnkle"] = anglesDeg(-rKnee * 0.25, 0, 0)

			poses["LeftShoulder"]  = anglesDeg(armPhase * armAngle, 0, -5)
			poses["RightShoulder"] = anglesDeg(-armPhase * armAngle, 0, 5)
			-- Siku menekuk ke depan = sudut X POSITIF
			poses["LeftElbow"]  = anglesDeg(math.clamp(elbowBase + math.max(0, armPhase) * elbowSwing, 4, 135), 0, 0)
			poses["RightElbow"] = anglesDeg(math.clamp(elbowBase + math.max(0, -armPhase) * elbowSwing, 4, 135), 0, 0)
		else
			-- R6: sumbu Z lokal adalah ayunan maju/mundur
			poses["RootJoint"] = CFrame.new(0, 0, bobY) * anglesDeg(torsoLean, 0, legPhase * torsoTwist)
			poses["Neck"] = anglesDeg(-torsoLean * 0.5, 0, -legPhase * torsoTwist * 0.5)
			poses["Left Hip"]       = anglesDeg(0, 0, -legPhase * legAngle)
			poses["Right Hip"]      = anglesDeg(0, 0, -legPhase * legAngle)
			poses["Left Shoulder"]  = anglesDeg(0, 0, -armPhase * armAngle)
			poses["Right Shoulder"] = anglesDeg(0, 0, -armPhase * armAngle)
		end

		local markers = nil
		if i == 2 then markers = { { name = "Footstep", value = "Left" } }
		elseif i == 6 then markers = { { name = "Footstep", value = "Right" } }
		end

		table.insert(keyframes, {
			time = frac * duration,
			poses = poses,
			ease = "CubicV2",
			dir = "InOut",
			markers = markers,
		})
	end
	return keyframes, { loop = true, priority = "Movement", plantFeet = false }
end

local function generateIdleBreath(rigInfo, opts, isCrouch)
	local duration = tonumber(opts.duration) or 2.6
	local intensity = tonumber(opts.intensity) or 1.0
	local base = PoseLibrary.get(isCrouch and "crouch" or "relaxed", rigInfo.rigType) or {}
	local steps = 8
	local keyframes = {}

	for i = 0, steps do
		local frac = i / steps
		local b = math.sin(frac * math.pi * 2) * intensity
		local poses = {}
		for k, v in pairs(base) do poses[k] = v end

		if rigInfo.isR15 then
			poses["Root"] = (poses["Root"] or CFrame.identity) * CFrame.new(0, b * 0.035, 0)
			poses["Waist"] = (poses["Waist"] or CFrame.identity) * anglesDeg(-b * 1.8, 0, 0)
			poses["Neck"] = (poses["Neck"] or CFrame.identity) * anglesDeg(b * 1.4, 0, 0)
			poses["LeftShoulder"] = (poses["LeftShoulder"] or CFrame.identity) * anglesDeg(0, 0, -b * 1.5)
			poses["RightShoulder"] = (poses["RightShoulder"] or CFrame.identity) * anglesDeg(0, 0, b * 1.5)
		else
			poses["RootJoint"] = (poses["RootJoint"] or CFrame.identity) * CFrame.new(0, 0, b * 0.035)
			poses["Neck"] = (poses["Neck"] or CFrame.identity) * anglesDeg(b * 1.4, 0, 0)
		end

		table.insert(keyframes, {
			time = frac * duration,
			poses = poses,
			ease = "CubicV2",
			dir = "InOut",
		})
	end
	return keyframes, { loop = true, priority = "Idle", plantFeet = true }
end

-- ── Alias aksi ────────────────────────────────────────────────────────────────
local ALIASES = {
	walk = "walk_cycle",
	run = "run_cycle",
	idle = "idle_breath",
	slash = "melee_slash",
	sword = "melee_slash",
	combat_punch = "punch",
	spell = "cast_spell",
	cast = "cast_spell",
	hit = "hit_reaction",
	hurt = "hit_reaction",
	roll = "dodge_roll",
	dodge = "dodge_roll",
	crouch = "crouch_idle",
}

function Recipes.resolveActionName(action)
	local a = string.lower(tostring(action or ""))
	return ALIASES[a] or a
end

function Recipes.listActions()
	local list = { "walk_cycle", "run_cycle", "idle_breath", "crouch_idle" }
	for k in pairs(PHASE_RECIPES) do table.insert(list, k) end
	table.sort(list)
	return list
end

-- ── Kompilasi resep menjadi array KeyframeData (delta Transform) ─────────────
function Recipes.generate(action, rigInfo, opts)
	local resolved = Recipes.resolveActionName(action)
	local o = opts or {}
	local speed = tonumber(o.speed) or 1.0
	if speed <= 0 then speed = 1.0 end

	if resolved == "walk_cycle" then
		local kfs, meta = generateLocomotion(rigInfo, o, false)
		if speed ~= 1 then for _, kf in ipairs(kfs) do kf.time /= speed end end
		return kfs, meta
	elseif resolved == "run_cycle" then
		local kfs, meta = generateLocomotion(rigInfo, o, true)
		if speed ~= 1 then for _, kf in ipairs(kfs) do kf.time /= speed end end
		return kfs, meta
	elseif resolved == "idle_breath" then
		local kfs, meta = generateIdleBreath(rigInfo, o, false)
		if speed ~= 1 then for _, kf in ipairs(kfs) do kf.time /= speed end end
		return kfs, meta
	elseif resolved == "crouch_idle" then
		local kfs, meta = generateIdleBreath(rigInfo, o, true)
		if speed ~= 1 then for _, kf in ipairs(kfs) do kf.time /= speed end end
		return kfs, meta
	end

	local recipe = PHASE_RECIPES[resolved]
	if not recipe then return nil, nil end

	-- Weight memodulasi durasi dan intensitas ("light" lebih cepat & ringan, "heavy" lebih lambat & mantap)
	local weight = string.lower(tostring(o.weight or "normal"))
	local durMult = (weight == "heavy" and 1.3) or (weight == "light" and 0.78) or 1.0
	local intMult = (weight == "heavy" and 1.15) or (weight == "light" and 0.88) or 1.0

	local duration = (tonumber(o.duration) or (recipe.duration * durMult)) / speed
	local intensity = (tonumber(o.intensity) or 1.0) * intMult

	local keyframes = {}
	for _, ph in ipairs(recipe.phases) do
		local poses = {}
		if ph.pose then
			local base = PoseLibrary.get(ph.pose, rigInfo.rigType)
			if base then
				for mName, cf in pairs(base) do poses[mName] = cf end
			end
		end
		if ph.joints then
			local jointSrc = (rigInfo.rigType == "R6") and PoseLibrary.r15ToR6(ph.joints) or ph.joints
			for mName, entry in pairs(jointSrc) do
				poses[mName] = scaleEuler(PoseLibrary.entryToCFrame(entry), intensity)
			end
		end

		local markers = nil
		if ph.marker then
			markers = { { name = ph.marker, value = resolved } }
		end

		table.insert(keyframes, {
			time = ph.t * duration,
			poses = poses,
			ease = o.easing or ph.ease or "CubicV2",
			dir = ph.dir or "InOut",
			markers = markers,
		})
	end

	return keyframes, {
		loop = recipe.loop,
		priority = recipe.priority,
		plantFeet = recipe.plantFeet,
	}
end

return Recipes
