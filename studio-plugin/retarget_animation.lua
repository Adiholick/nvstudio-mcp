-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: retarget_animation (v4)
-- Memindahkan & mengonversi clip animasi antar rig (R15 <-> R6 atau skala
-- karakter berbeda dengan kompensasi proporsi tinggi Root).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local PoseLibrary = require(script.Parent:WaitForChild("nv_pose_library"))
local Layers = require(script.Parent:WaitForChild("nv_motion_layers"))

local function r6ToR15Poses(posesR6)
	local out = {}
	for mName, cf in pairs(posesR6) do
		local rx, ry, rz = cf:ToEulerAnglesXYZ()
		local dx, dy, dz = math.deg(rx), math.deg(ry), math.deg(rz)
		local p = cf.Position
		if mName == "RootJoint" then
			out["Root"] = CFrame.new(p.X, p.Z, -p.Y) * CFrame.fromEulerAnglesXYZ(math.rad(dx), math.rad(dz), math.rad(dy))
		elseif mName == "Neck" then
			out["Neck"] = CFrame.fromEulerAnglesXYZ(math.rad(dx), math.rad(dz), math.rad(dy))
		elseif mName == "Left Shoulder" then
			out["LeftShoulder"] = CFrame.fromEulerAnglesXYZ(math.rad(-dz), math.rad(dy), math.rad(-dx))
		elseif mName == "Right Shoulder" then
			out["RightShoulder"] = CFrame.fromEulerAnglesXYZ(math.rad(dz), math.rad(dy), math.rad(dx))
		elseif mName == "Left Hip" then
			out["LeftHip"] = CFrame.fromEulerAnglesXYZ(math.rad(-dz), math.rad(dy), math.rad(-dx))
		elseif mName == "Right Hip" then
			out["RightHip"] = CFrame.fromEulerAnglesXYZ(math.rad(dz), math.rad(dy), math.rad(dx))
		end
	end
	return out
end

local function r15ToR6Poses(posesR15)
	local degTable = {}
	for mName, cf in pairs(posesR15) do
		local rx, ry, rz = cf:ToEulerAnglesXYZ()
		degTable[mName] = {
			angles = { math.deg(rx), math.deg(ry), math.deg(rz) },
			pos = cf.Position.Magnitude > 1e-4 and { cf.Position.X, cf.Position.Y, cf.Position.Z } or nil,
		}
	end
	local rawR6 = PoseLibrary.r15ToR6(degTable)
	local out = {}
	for mName, entry in pairs(rawR6) do
		out[mName] = PoseLibrary.entryToCFrame(entry)
	end
	return out
end

local function getRigHeight(model)
	local _, size = model:GetBoundingBox()
	return math.max(1, size.Y)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Source rig tidak ditemukan: " .. tostring(targetPath) }
	end
	local srcRig = Dispatcher.getRigInfo(targetInstance)
	if not srcRig then
		return { status = "error", error = "Target sumber bukan model rig valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)

	local dstInst = targetInstance
	if payload.destination_rig and tostring(payload.destination_rig) ~= "" then
		dstInst = ctx and ctx.getInstanceFromPath and ctx.getInstanceFromPath(tostring(payload.destination_rig)) or nil
		if not dstInst then
			return { status = "error", error = "Destination rig tidak ditemukan pada path: " .. tostring(payload.destination_rig) }
		end
	end
	local dstRig = Dispatcher.getRigInfo(dstInst)
	if not dstRig then
		return { status = "error", error = "Destination rig tidak valid: " .. tostring(payload.destination_rig) }
	end

	local clipName = tostring(payload.clip or payload.clipName or "")
	local srcClip = Dispatcher.findClip(srcRig, clipName)
	if not srcClip then
		return { status = "error", error = "Clip '" .. clipName .. "' tidak ditemukan di AnimSaves sumber." }
	end

	local kfs = srcClip:IsA("CurveAnimation")
		and CurveBuilder.readCurveAnimation(srcRig, srcClip, 24)
		or Dispatcher.readKeyframeSequence(srcRig, srcClip)

	local heightRatio = getRigHeight(dstRig.model) / getRigHeight(srcRig.model)
	local retargeted = {}

	for _, kf in ipairs(kfs) do
		local newPoses
		if srcRig.rigType == "R15" and dstRig.rigType == "R6" then
			newPoses = r15ToR6Poses(kf.poses)
		elseif srcRig.rigType == "R6" and dstRig.rigType == "R15" then
			newPoses = r6ToR15Poses(kf.poses)
		else
			newPoses = {}
			for mName, cf in pairs(kf.poses) do
				if dstRig.motors[mName] then newPoses[mName] = cf end
			end
		end

		-- Skalakan translasi Root sesuai rasio tinggi karakter tujuan
		for _, rootName in ipairs({ "Root", "RootJoint" }) do
			if newPoses[rootName] and math.abs(heightRatio - 1) > 0.02 then
				local cf = newPoses[rootName]
				newPoses[rootName] = CFrame.new(cf.Position * heightRatio) * cf.Rotation
			end
		end

		table.insert(retargeted, {
			time = kf.time,
			poses = newPoses,
			ease = kf.ease,
			dir = kf.dir,
			markers = kf.markers,
		})
	end

	local romV = Layers.enforceLimits(dstRig, retargeted, tostring(payload.limits_mode or "clamp"))
	local animSaves = dstRig.model:FindFirstChild("AnimSaves")
	if not animSaves then
		animSaves = Instance.new("Model")
		animSaves.Name = "AnimSaves"
		animSaves.Parent = dstRig.model
	end

	local outName = tostring(payload.output_clip or (srcClip.Name .. "_" .. dstRig.rigType))
	local old = animSaves:FindFirstChild(outName)
	if old then old:Destroy() end

	local useCurve = string.lower(tostring(payload.format or "")) == "curveanimation"
	local outInst = useCurve
		and CurveBuilder.buildCurveAnimation(dstRig, outName, retargeted, { loop = srcClip.Loop, priority = srcClip.Priority })
		or Dispatcher.buildKeyframeSequence(dstRig, outName, retargeted, { loop = srcClip.Loop, priority = srcClip.Priority })
	outInst.Parent = animSaves

	return {
		status = "success",
		result = {
			source = srcRig.model.Name .. " (" .. srcRig.rigType .. ")",
			destination = dstRig.model.Name .. " (" .. dstRig.rigType .. ")",
			heightRatio = math.floor(heightRatio * 100 + 0.5) / 100,
			outputClip = outName,
			savedPath = outInst:GetFullName(),
			quality = Layers.analyzeQuality(dstRig, retargeted, romV, false),
			message = string.format("Berhasil me-retarget '%s' (%s -> %s, rasio tinggi %.2fx) ke '%s'.",
				srcClip.Name, srcRig.rigType, dstRig.rigType, heightRatio, outInst:GetFullName()),
		},
	}
end
