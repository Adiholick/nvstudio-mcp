-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: blend_animations (v4)
-- Menggabungkan dua clip (base_clip + overlay_clip) dengan body mask:
--   upper_body, lower_body, left_arm, right_arm, head, full, additive
-- Contoh: base=run_cycle + overlay=melee_slash (mask=upper_body) -> run_slash!
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))
local Curves = require(script.Parent:WaitForChild("nv_curves"))
local Layers = require(script.Parent:WaitForChild("nv_motion_layers"))

local MASKS = {
	upper_body = {
		Waist = true, Neck = true,
		LeftShoulder = true, LeftElbow = true, LeftWrist = true,
		RightShoulder = true, RightElbow = true, RightWrist = true,
		["Left Shoulder"] = true, ["Right Shoulder"] = true,
	},
	lower_body = {
		Root = true, RootJoint = true,
		LeftHip = true, LeftKnee = true, LeftAnkle = true,
		RightHip = true, RightKnee = true, RightAnkle = true,
		["Left Hip"] = true, ["Right Hip"] = true,
	},
	left_arm = { LeftShoulder = true, LeftElbow = true, LeftWrist = true, ["Left Shoulder"] = true },
	right_arm = { RightShoulder = true, RightElbow = true, RightWrist = true, ["Right Shoulder"] = true },
	head = { Neck = true },
}

local function readAnyClip(rigInfo, clip)
	if clip:IsA("CurveAnimation") then
		return CurveBuilder.readCurveAnimation(rigInfo, clip, 24)
	end
	return Dispatcher.readKeyframeSequence(rigInfo, clip)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end
	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)

	local baseClip = Dispatcher.findClip(rigInfo, tostring(payload.base_clip or ""))
	local overClip = Dispatcher.findClip(rigInfo, tostring(payload.overlay_clip or ""))
	if not baseClip then return { status = "error", error = "base_clip tidak ditemukan: " .. tostring(payload.base_clip) } end
	if not overClip then return { status = "error", error = "overlay_clip tidak ditemukan: " .. tostring(payload.overlay_clip) } end

	local baseKfs = readAnyClip(rigInfo, baseClip)
	local overKfs = readAnyClip(rigInfo, overClip)
	if #baseKfs == 0 or #overKfs == 0 then
		return { status = "error", error = "Salah satu clip tidak memiliki keyframe." }
	end

	local maskName = string.lower(tostring(payload.mask or "upper_body"))
	local maskSet = MASKS[maskName]
	local weight = math.clamp(tonumber(payload.weight) or 1.0, 0, 1)
	local isAdditive = maskName == "additive" or payload.additive == true

	local baseDur = baseKfs[#baseKfs].time
	local overDur = overKfs[#overKfs].time
	local outDur = tonumber(payload.duration) or math.max(baseDur, overDur)
	local fps = math.clamp(tonumber(payload.fps) or 20, 8, 60)
	local steps = math.max(4, math.floor(outDur * fps))

	local blended = {}
	for i = 0, steps do
		local frac = i / steps
		local tOut = frac * outDur
		local tBase = baseDur > 1e-4 and (baseClip.Loop and (tOut % baseDur) or math.min(tOut, baseDur)) or 0
		local tOver = overDur > 1e-4 and (overClip.Loop and (tOut % overDur) or math.min(tOut, overDur)) or 0

		local pBase = Motion.sampleAtTime(baseKfs, tBase)
		local pOver = Motion.sampleAtTime(overKfs, tOver)
		local poses = {}

		for mName, cf in pairs(pBase) do poses[mName] = cf end
		for mName, cfO in pairs(pOver) do
			local inMask = (maskName == "full" or isAdditive) or (maskSet and maskSet[mName])
			if inMask then
				local cfB = poses[mName] or CFrame.identity
				if isAdditive then
					local scaledO = Curves.slerp(CFrame.identity, cfO, weight)
					poses[mName] = cfB * scaledO
				else
					poses[mName] = Curves.slerp(cfB, cfO, weight)
				end
			end
		end
		table.insert(blended, { time = tOut, poses = poses, ease = "CubicV2", dir = "InOut" })
	end

	-- Salin marker dari overlay clip
	for _, kf in ipairs(overKfs) do
		if kf.markers then
			local idx = math.clamp(math.floor((kf.time / outDur) * steps + 0.5) + 1, 1, #blended)
			blended[idx].markers = blended[idx].markers or {}
			for _, m in ipairs(kf.markers) do table.insert(blended[idx].markers, m) end
		end
	end

	local romV = Layers.enforceLimits(rigInfo, blended, tostring(payload.limits_mode or "clamp"))
	local outName = tostring(payload.output_clip or (baseClip.Name .. "_x_" .. overClip.Name))
	local animSaves = rigInfo.model:FindFirstChild("AnimSaves")
	local existing = animSaves:FindFirstChild(outName)
	if existing then existing:Destroy() end

	local useCurve = string.lower(tostring(payload.format or "")) == "curveanimation"
	local outInst = useCurve
		and CurveBuilder.buildCurveAnimation(rigInfo, outName, blended, { loop = payload.loop == true, priority = payload.priority or "Action" })
		or Dispatcher.buildKeyframeSequence(rigInfo, outName, blended, { loop = payload.loop == true, priority = payload.priority or "Action" })
	outInst.Parent = animSaves

	return {
		status = "success",
		result = {
			outputClip = outName,
			format = outInst.ClassName,
			mask = maskName,
			weight = weight,
			keyframeCount = #blended,
			duration = outDur,
			savedPath = outInst:GetFullName(),
			quality = Layers.analyzeQuality(rigInfo, blended, romV, false),
			message = string.format("Berhasil menggabungkan '%s' + '%s' (mask=%s) -> '%s'.", baseClip.Name, overClip.Name, maskName, outName),
		},
	}
end
