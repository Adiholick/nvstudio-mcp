-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: preview_animation (v3)
-- Mengevaluasi clip KeyframeSequence pada timestamp t dan menerapkannya ke
-- Motor6D.Transform (non-destruktif) + melaporkan posisi end-effector 3D.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))
local FK = require(script.Parent:WaitForChild("nv_fk"))

local function r2(n) return math.floor(n * 100 + 0.5) / 100 end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end

	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig yang valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local seq = Dispatcher.findClip(rigInfo, payload.clip or payload.clipName)
	if not seq then
		return { status = "error", error = "Clip animasi tidak ditemukan di AnimSaves rig '" .. rigInfo.model.Name .. "'." }
	end

	local kfs = Dispatcher.readKeyframeSequence(rigInfo, seq)
	if #kfs == 0 then
		return { status = "error", error = "Clip '" .. seq.Name .. "' tidak memiliki keyframe." }
	end

	local dur = kfs[#kfs].time
	local t = payload.normalized_time ~= nil
		and (math.clamp(tonumber(payload.normalized_time) or 0, 0, 1) * dur)
		or math.clamp(tonumber(payload.time) or 0, 0, dur)

	local sampled = Motion.sampleAtTime(kfs, t)
	local posed = Dispatcher.applyTransforms(rigInfo, sampled)
	local fk = FK.evaluate(rigInfo, sampled, rigInfo.rootPart.CFrame)

	local watch = rigInfo.isR15
		and { "Head", "UpperTorso", "LeftHand", "RightHand", "LeftFoot", "RightFoot" }
		or { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
	local endEffectors = {}
	for _, pName in ipairs(watch) do
		if fk.parts[pName] then
			local p = fk.parts[pName].Position
			endEffectors[pName] = { r2(p.X), r2(p.Y), r2(p.Z) }
		end
	end

	return {
		status = "success",
		result = {
			clipName = seq.Name,
			time = r2(t),
			duration = r2(dur),
			motorsPosed = posed,
			endEffectorsWorld = endEffectors,
			message = string.format("Preview '%s' pada t=%.2fs/%.2fs (%d joint via Transform, C0 utuh).",
				seq.Name, t, dur, posed),
		},
	}
end
