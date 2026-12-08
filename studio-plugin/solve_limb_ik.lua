-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: solve_limb_ik (v3)
-- Menghitung orientasi delta Motor6D.Transform untuk 2-link LimbIK O(1)
-- tanpa merusak C0 rig, dilengkapi batas ROM dan laporan jangkauan.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))
local FK = require(script.Parent:WaitForChild("nv_fk"))
local JointLimits = require(script.Parent:WaitForChild("nv_joint_limits"))
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target karakter rig untuk solve_limb_ik tidak ditemukan: " .. tostring(targetPath) }
	end

	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model karakter rig (R6/R15) yang valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)

	local limb = tostring(payload.limb or "RightArm")
	local goalArr = payload.goal
	if not goalArr or type(goalArr) ~= "table" or #goalArr < 3 then
		return { status = "error", error = "Parameter 'goal' [X, Y, Z] wajib diisi." }
	end

	local space = string.lower(tostring(payload.space or "world"))
	local function toWorld(arr)
		local v = Vector3.new(tonumber(arr[1]) or 0, tonumber(arr[2]) or 0, tonumber(arr[3]) or 0)
		return (space == "root") and rigInfo.rootPart.CFrame:PointToWorldSpace(v) or v
	end

	local goalPos = toWorld(goalArr)
	local polePos = (payload.pole and type(payload.pole) == "table" and #payload.pole >= 3) and toWorld(payload.pole) or nil

	-- Baca Transform saat ini sebagai baseline FK
	local curTransforms = {}
	for mName, m in pairs(rigInfo.motors) do
		curTransforms[mName] = m.Transform
	end

	local solved, info = FK.solveLimbDelta(rigInfo, curTransforms, limb, goalPos, polePos, tonumber(payload.soft_percent))
	if not solved then
		return { status = "error", error = "Gagal menyelesaikan IK untuk " .. limb .. ": " .. tostring(info) }
	end

	local limitsMode = tostring(payload.limits_mode or "clamp")
	local violations = {}
	local solvedMotors = {}
	for mName, cf in pairs(solved) do
		local clamped, vs = JointLimits.enforce(mName, cf, rigInfo.rigType, limitsMode, 0)
		solved[mName] = clamped
		for _, v in ipairs(vs) do table.insert(violations, v) end
		local rx, ry, rz = clamped:ToEulerAnglesXYZ()
		solvedMotors[mName] = {
			anglesDeg = {
				math.floor(math.deg(rx) * 10 + 0.5) / 10,
				math.floor(math.deg(ry) * 10 + 0.5) / 10,
				math.floor(math.deg(rz) * 10 + 0.5) / 10,
			},
			transform = { t = "CFrame", v = { clamped:GetComponents() } },
		}
	end

	local apply = payload.apply_to_rig ~= false
	if apply then
		Dispatcher.ensureRestBackup(rigInfo)
		for mName, cf in pairs(solved) do
			local m = rigInfo.motors[mName]
			if m then pcall(function() m.Transform = cf end) end
		end
	end

	return {
		status = "success",
		result = {
			limb = limb,
			rigType = rigInfo.rigType,
			appliedVia = apply and "Motor6D.Transform (C0 utuh)" or "dry-run",
			targetGoalWorld = { goalPos.X, goalPos.Y, goalPos.Z },
			reachable = info and info.reachable,
			residualStuds = info and math.floor(info.residualStuds * 1000 + 0.5) / 1000 or 0,
			bendAngleDeg = info and math.floor(info.bendAngleDeg * 10 + 0.5) / 10 or 0,
			romViolations = violations,
			solvedMotors = solvedMotors,
		},
	}
end
