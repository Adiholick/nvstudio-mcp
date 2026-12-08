-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_pose_library (v3)
-- Pustaka pose dasar bernama (R15 & R6) dalam format delta derajat [X, Y, Z]
-- (+ opsional pos = [px, py, pz] untuk Root).
-- Semua nilai mematuhi ROM anatomis di nv_joint_limits.
-- ══════════════════════════════════════════════════════════════════════

local PoseLibrary = {}

-- Pose R15 dalam delta sudut XYZ lokal Motor6D.Transform (derajat)
local POSES_R15 = {
	t_pose = {
		LeftShoulder  = { 0, 0, -90 },
		RightShoulder = { 0, 0, 90 },
	},
	a_pose = {
		LeftShoulder  = { 0, 0, -40 },
		RightShoulder = { 0, 0, 40 },
		LeftElbow     = { 8, 0, 0 },
		RightElbow    = { 8, 0, 0 },
		LeftHip       = { 0, 0, -5 },
		RightHip      = { 0, 0, 5 },
	},
	relaxed = {
		Waist         = { 2, 0, 0 },
		LeftShoulder  = { 4, 0, -6 },
		RightShoulder = { 4, 0, 6 },
		LeftElbow     = { 12, 0, 0 },
		RightElbow    = { 12, 0, 0 },
	},
	guard = {
		Root          = { angles = { 0, -18, 0 }, pos = { 0, -0.1, 0 } },
		Waist         = { 6, -12, 0 },
		Neck          = { -4, 24, 0 },
		LeftShoulder  = { 55, 20, -18 },
		LeftElbow     = { 85, 0, 0 },
		RightShoulder = { 42, -15, 22 },
		RightElbow    = { 95, 0, 0 },
		LeftHip       = { 16, 0, -6 },
		LeftKnee      = { -20, 0, 0 },
		RightHip      = { -14, 0, 6 },
		RightKnee     = { -18, 0, 0 },
	},
	sword_ready = {
		Root          = { angles = { 0, -20, 0 }, pos = { 0, -0.08, 0 } },
		Waist         = { 5, -14, 0 },
		Neck          = { -3, 28, 0 },
		RightShoulder = { 28, -12, 16 },
		RightElbow    = { 48, 0, 0 },
		RightWrist    = { -10, 0, 0 },
		LeftShoulder  = { 22, 18, -16 },
		LeftElbow     = { 55, 0, 0 },
		LeftHip       = { 14, 0, -6 },
		LeftKnee      = { -16, 0, 0 },
		RightHip      = { -12, 0, 6 },
		RightKnee     = { -14, 0, 0 },
	},
	crouch = {
		Root          = { angles = { 12, 0, 0 }, pos = { 0, -0.85, 0 } },
		Waist         = { 18, 0, 0 },
		Neck          = { -22, 0, 0 },
		LeftShoulder  = { 28, 12, -15 },
		LeftElbow     = { 60, 0, 0 },
		RightShoulder = { 28, -12, 15 },
		RightElbow    = { 60, 0, 0 },
		LeftHip       = { 65, 0, -10 },
		LeftKnee      = { -95, 0, 0 },
		LeftAnkle     = { 25, 0, 0 },
		RightHip      = { 55, 0, 10 },
		RightKnee     = { -85, 0, 0 },
		RightAnkle    = { 22, 0, 0 },
	},
	cast_ready = {
		Root          = { angles = { -4, 0, 0 }, pos = { 0, -0.06, 0 } },
		Waist         = { -6, 0, 0 },
		Neck          = { 4, 0, 0 },
		LeftShoulder  = { 72, 24, -18 },
		LeftElbow     = { 55, 0, 0 },
		RightShoulder = { 72, -24, 18 },
		RightElbow    = { 55, 0, 0 },
		LeftHip       = { 8, 0, -8 },
		LeftKnee      = { -12, 0, 0 },
		RightHip      = { -8, 0, 8 },
		RightKnee     = { -12, 0, 0 },
	},
}

-- Konversi sederhana pose R15 ke R6 (R6 mengayun lengan/kaki pada sumbu Z lokal)
local function r15ToR6Pose(p15)
	local p6 = {}
	if p15.Root then
		local a = p15.Root.angles or p15.Root
		local pos = p15.Root.pos
		-- Di RootJoint R6 (diputar -90 X), Z adalah yaw, X adalah pitch
		p6["RootJoint"] = {
			angles = { a[1] or 0, a[3] or 0, a[2] or 0 },
			pos = pos and { pos[1], -pos[3], pos[2] } or nil,
		}
	end
	if p15.Neck then
		local a = p15.Neck.angles or p15.Neck
		p6["Neck"] = { a[1] or 0, a[3] or 0, a[2] or 0 }
	end
	if p15.LeftShoulder then
		local a = p15.LeftShoulder.angles or p15.LeftShoulder
		p6["Left Shoulder"] = { -(a[3] or 0), a[2] or 0, -(a[1] or 0) }
	end
	if p15.RightShoulder then
		local a = p15.RightShoulder.angles or p15.RightShoulder
		p6["Right Shoulder"] = { a[3] or 0, a[2] or 0, a[1] or 0 }
	end
	if p15.LeftHip then
		local a = p15.LeftHip.angles or p15.LeftHip
		p6["Left Hip"] = { -(a[3] or 0), a[2] or 0, -(a[1] or 0) }
	end
	if p15.RightHip then
		local a = p15.RightHip.angles or p15.RightHip
		p6["Right Hip"] = { a[3] or 0, a[2] or 0, a[1] or 0 }
	end
	return p6
end

-- Konversi entry pose ({x,y,z} atau {angles={...}, pos={...}}) → CFrame delta
function PoseLibrary.entryToCFrame(entry)
	if typeof(entry) == "CFrame" then return entry end
	if type(entry) ~= "table" then return CFrame.identity end
	local a = entry.angles or entry
	local p = entry.pos
	local rot = CFrame.fromEulerAnglesXYZ(
		math.rad(tonumber(a[1]) or 0),
		math.rad(tonumber(a[2]) or 0),
		math.rad(tonumber(a[3]) or 0)
	)
	if type(p) == "table" then
		return CFrame.new(tonumber(p[1]) or 0, tonumber(p[2]) or 0, tonumber(p[3]) or 0) * rot
	end
	return rot
end

function PoseLibrary.get(poseName, rigType)
	local raw = POSES_R15[poseName]
	if not raw then return nil end
	local src = (rigType == "R6") and r15ToR6Pose(raw) or raw
	local out = {}
	for motorName, entry in pairs(src) do
		out[motorName] = PoseLibrary.entryToCFrame(entry)
	end
	return out
end

function PoseLibrary.r15ToR6(jointsTable)
	return r15ToR6Pose(jointsTable)
end

function PoseLibrary.listNames()
	local names = {}
	for k in pairs(POSES_R15) do table.insert(names, k) end
	table.sort(names)
	return names
end

return PoseLibrary
