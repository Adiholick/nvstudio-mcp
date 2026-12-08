-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_joint_limits (v3)
-- Penegakan batas sudut anatomis (Range of Motion / ROM) pada delta Transform
-- untuk mencegah siku/lutut hiperekstensi, leher berputar >70°, dll.
--
-- Mode:
--   "clamp" (default) : otomatis klem sudut ke rentang anatomis + catat pelanggaran
--   "warn"            : catat pelanggaran tanpa mengubah pose
--   "off"             : nonaktifkan pemeriksaan
-- ══════════════════════════════════════════════════════════════════════

local JointLimits = {}

-- Batas sudut dalam derajat (urutan XYZ lokal Motor6D.Transform).
-- Catatan: pada rig R15 standar Roblox (C0/C1 sejajar sumbu dunia, -Z = depan):
--   +X (pitch positif) memutar lengan bawah ke depan/atas (fleksi siku)
--   -X (pitch negatif) memutar tungkai bawah ke belakang (fleksi lutut)
--   Untuk lutut: sudut negatif adalah tekukan normal ke belakang; sudut positif = hiperekstensi ke depan!
local R15_LIMITS = {
	Root          = { x = { -35, 35 },  y = { -180, 180 }, z = { -25, 25 },  maxPos = 1.5 },
	Waist         = { x = { -30, 40 },  y = { -45, 45 },   z = { -20, 20 } },
	Neck          = { x = { -40, 45 },  y = { -65, 65 },   z = { -25, 25 } },

	LeftShoulder  = { x = { -150, 175 }, y = { -85, 85 },  z = { -110, 110 } },
	RightShoulder = { x = { -150, 175 }, y = { -85, 85 },  z = { -110, 110 } },
	LeftElbow     = { x = { 0, 145 },    y = { -5, 5 },    z = { -5, 5 } },
	RightElbow    = { x = { 0, 145 },    y = { -5, 5 },    z = { -5, 5 } },
	LeftWrist     = { x = { -55, 55 },   y = { -35, 35 },  z = { -40, 40 } },
	RightWrist    = { x = { -55, 55 },   y = { -35, 35 },  z = { -40, 40 } },

	LeftHip       = { x = { -105, 120 }, y = { -45, 45 },  z = { -50, 35 } },
	RightHip      = { x = { -105, 120 }, y = { -45, 45 },  z = { -35, 50 } },
	LeftKnee      = { x = { -135, 0 },   y = { -5, 5 },    z = { -5, 5 } },
	RightKnee     = { x = { -135, 0 },   y = { -5, 5 },    z = { -5, 5 } },
	LeftAnkle     = { x = { -45, 40 },   y = { -20, 20 },  z = { -25, 25 } },
	RightAnkle    = { x = { -45, 40 },   y = { -20, 20 },  z = { -25, 25 } },
}

-- R6 memiliki orientasi C0 yang berbeda (RootJoint/Neck diputar 90°, Shoulder/Hip ±90° Y).
-- Di ruang Transform R6, sumbu Z adalah ayunan maju/mundur lengan/kaki.
local R6_LIMITS = {
	RootJoint        = { x = { -35, 35 },   y = { -25, 25 },   z = { -180, 180 }, maxPos = 1.5 },
	Neck             = { x = { -40, 45 },   y = { -25, 25 },   z = { -65, 65 } },
	["Left Shoulder"]  = { x = { -110, 110 }, y = { -85, 85 }, z = { -160, 175 } },
	["Right Shoulder"] = { x = { -110, 110 }, y = { -85, 85 }, z = { -160, 175 } },
	["Left Hip"]       = { x = { -50, 50 },   y = { -45, 45 }, z = { -110, 110 } },
	["Right Hip"]      = { x = { -50, 50 },   y = { -45, 45 }, z = { -110, 110 } },
}

JointLimits.R15 = R15_LIMITS
JointLimits.R6 = R6_LIMITS

function JointLimits.getTable(rigType)
	if rigType == "R6" then return R6_LIMITS end
	return R15_LIMITS
end

-- Normalisasi sudut ke [-180, 180]
local function normDeg(d)
	d = ((d + 180) % 360) - 180
	return d
end

-- Terapkan pemeriksaan/klem ROM pada satu joint delta Transform.
-- Mengembalikan: (clampedCFrame, violationsArray)
function JointLimits.enforce(motorName, cf, rigType, mode, timestamp)
	local m = mode or "clamp"
	if m == "off" then
		return cf, {}
	end

	local limits = JointLimits.getTable(rigType)[motorName]
	if not limits then
		return cf, {}
	end

	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	local dx, dy, dz = normDeg(math.deg(rx)), normDeg(math.deg(ry)), normDeg(math.deg(rz))
	local violations = {}

	local function checkAxis(axisName, val, range)
		if not range then return val end
		local lo, hi = range[1], range[2]
		if val < lo - 0.5 or val > hi + 0.5 then
			local clamped = math.clamp(val, lo, hi)
			table.insert(violations, {
				joint = motorName,
				time = timestamp,
				axis = axisName,
				requested = math.floor(val * 10 + 0.5) / 10,
				clampedTo = clamped,
				range = { lo, hi },
			})
			return (m == "clamp") and clamped or val
		end
		return val
	end

	local cx = checkAxis("x", dx, limits.x)
	local cy = checkAxis("y", dy, limits.y)
	local cz = checkAxis("z", dz, limits.z)

	local pos = cf.Position
	if limits.maxPos and pos.Magnitude > limits.maxPos then
		table.insert(violations, {
			joint = motorName,
			time = timestamp,
			axis = "position",
			requested = math.floor(pos.Magnitude * 100 + 0.5) / 100,
			clampedTo = limits.maxPos,
		})
		if m == "clamp" then
			pos = pos.Unit * limits.maxPos
		end
	end

	if m == "clamp" and #violations > 0 then
		return CFrame.new(pos) * CFrame.fromEulerAnglesXYZ(math.rad(cx), math.rad(cy), math.rad(cz)), violations
	end

	return cf, violations
end

return JointLimits
