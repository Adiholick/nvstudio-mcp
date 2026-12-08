-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: scrub_timeline (v3)
-- Scrubbing playhead animasi (dari clip tersimpan di AnimSaves atau resep)
-- secara non-destruktif via Motor6D.Transform + pemicu burst VFX.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))
local Recipes = require(script.Parent:WaitForChild("nv_motion_recipes"))
local FK = require(script.Parent:WaitForChild("nv_fk"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target instance untuk scrub_timeline tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)

	local timePos = tonumber(payload.time) or 0.0
	local clipName = payload.clip or payload.clipName
	local action = payload.action
	local emitVfx = payload.emit_vfx == true or payload.emit == true
	local emitCount = tonumber(payload.emit_count) or 20

	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	local motorsPosed = 0
	local sourceLabel = "none"
	local endEffectors = nil

	if rigInfo then
		local keyframes = nil
		local seq = Dispatcher.findClip(rigInfo, clipName)
		if seq and (clipName or not action) then
			keyframes = Dispatcher.readKeyframeSequence(rigInfo, seq)
			sourceLabel = "clip:" .. seq.Name
		elseif action then
			keyframes = Recipes.generate(action, rigInfo, payload.parameters)
			sourceLabel = "recipe:" .. tostring(action)
		elseif seq then
			keyframes = Dispatcher.readKeyframeSequence(rigInfo, seq)
			sourceLabel = "clip:" .. seq.Name
		end

		if keyframes and #keyframes > 0 then
			local sampled = Motion.sampleAtTime(keyframes, timePos, payload.easing)
			motorsPosed = Dispatcher.applyTransforms(rigInfo, sampled)
			local fk = FK.evaluate(rigInfo, sampled, rigInfo.rootPart.CFrame)
			endEffectors = {}
			local watch = rigInfo.isR15
				and { "LeftHand", "RightHand", "LeftFoot", "RightFoot", "Head" }
				or { "Left Arm", "Right Arm", "Left Leg", "Right Leg", "Head" }
			for _, pName in ipairs(watch) do
				if fk.parts[pName] then
					local p = fk.parts[pName].Position
					endEffectors[pName] = {
						math.floor(p.X * 100 + 0.5) / 100,
						math.floor(p.Y * 100 + 0.5) / 100,
						math.floor(p.Z * 100 + 0.5) / 100,
					}
				end
			end
		end
	end

	-- Scrub & Trigger VFX Emitters
	local emittersTriggered = 0
	local beamsToggled = 0
	local function checkVfx(inst)
		if inst:IsA("ParticleEmitter") then
			if emitVfx then
				local cnt = tonumber(inst:GetAttribute("EmitCount")) or emitCount
				pcall(function()
					inst:Emit(cnt)
					emittersTriggered += 1
				end)
			end
		elseif inst:IsA("Beam") or inst:IsA("Trail") then
			if payload.enabled ~= nil then
				pcall(function()
					inst.Enabled = payload.enabled
					beamsToggled += 1
				end)
			end
		end
	end

	checkVfx(targetInstance)
	for _, desc in ipairs(targetInstance:GetDescendants()) do
		checkVfx(desc)
	end

	return {
		status = "success",
		result = {
			time = timePos,
			source = sourceLabel,
			motorsPosed = motorsPosed,
			endEffectorsWorld = endEffectors,
			emittersTriggered = emittersTriggered,
			beamsToggled = beamsToggled,
			message = string.format("Timeline di-scrub ke t=%.2fs (%s, %d joint via Transform, %d emitter burst)",
				timePos, sourceLabel, motorsPosed, emittersTriggered),
		},
	}
end
