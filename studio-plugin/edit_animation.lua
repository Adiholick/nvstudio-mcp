-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: edit_animation (v3)
-- Operasi edit non-destruktif pada KeyframeSequence tersimpan:
--   retime, scale_intensity, mirror, set_loop, set_priority, set_easing,
--   add_marker, remove_marker, splice_clips (gabung jadi combo).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local Layers = require(script.Parent:WaitForChild("nv_motion_layers"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))

local function scaleDelta(cf, factor)
	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	return CFrame.new(cf.Position * factor) * CFrame.fromEulerAnglesXYZ(rx * factor, ry * factor, rz * factor)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end

	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig yang valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	local okDec, errDec = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not okDec or type(payload) ~= "table" then
		return { status = "error", error = "Payload edit_animation tidak valid: " .. tostring(errDec) }
	end

	local op = tostring(payload.operation or "")
	local clipName = tostring(payload.clip or payload.clipName or "")

	-- Operasi gabung beberapa klip menjadi satu combo
	if op == "splice_clips" then
		local clipNames = payload.clips
		if type(clipNames) ~= "table" or #clipNames < 2 then
			return { status = "error", error = "Operation 'splice_clips' membutuhkan array 'clips' minimal 2 nama clip." }
		end
		local gap = tonumber(payload.transition_time) or 0.08
		local combined = {}
		local cursor = 0
		for idx, cName in ipairs(clipNames) do
			local seq = Dispatcher.findClip(rigInfo, tostring(cName))
			if not seq then
				return { status = "error", error = "Clip tidak ditemukan untuk splice: " .. tostring(cName) }
			end
			local kfs = Dispatcher.readClip(rigInfo, seq)
			for _, kf in ipairs(kfs) do
				table.insert(combined, {
					time = cursor + kf.time,
					poses = kf.poses,
					ease = kf.ease,
					dir = kf.dir,
					markers = kf.markers,
				})
			end
			local dur = #kfs > 0 and kfs[#kfs].time or 0
			cursor += dur + (idx < #clipNames and gap or 0)
		end

		local outName = payload.output_clip or (clipNames[1] .. "_Combo")
		local animSaves = rigInfo.model:FindFirstChild("AnimSaves")
		local existing = animSaves and animSaves:FindFirstChild(outName)
		if existing then existing:Destroy() end

		local newSeq = Dispatcher.buildKeyframeSequence(rigInfo, outName, combined, {
			loop = payload.loop == true,
			priority = payload.priority or "Action2",
		})
		newSeq.Parent = animSaves
		local romV = Layers.enforceLimits(rigInfo, combined, "warn")
		return {
			status = "success",
			result = {
				clipName = outName,
				savedPath = newSeq:GetFullName(),
				keyframeCount = #combined,
				duration = combined[#combined] and combined[#combined].time or 0,
				quality = Layers.analyzeQuality(rigInfo, combined, romV, false),
			},
		}
	end

	local seq = Dispatcher.findClip(rigInfo, clipName)
	if not seq then
		return { status = "error", error = "Clip '" .. clipName .. "' tidak ditemukan di AnimSaves rig '" .. rigInfo.model.Name .. "'." }
	end

	local kfs = Dispatcher.readClip(rigInfo, seq)
	local wasCurve = seq:IsA("CurveAnimation")
	local loopFlag = seq.Loop
	local priority = seq.Priority
	local defaultEasing = nil
	local vfxEvents = nil

	if op == "retime" then
		local curDur = #kfs > 0 and kfs[#kfs].time or 0
		if curDur <= 1e-5 then
			return { status = "error", error = "Durasi clip 0, tidak bisa di-retime." }
		end
		local newDur = tonumber(payload.duration) or (curDur / (tonumber(payload.speed) or 1))
		local ratio = newDur / curDur
		for _, kf in ipairs(kfs) do kf.time *= ratio end
	elseif op == "scale_intensity" then
		local factor = tonumber(payload.intensity) or tonumber(payload.factor) or 1.0
		for _, kf in ipairs(kfs) do
			for mName, cf in pairs(kf.poses) do
				kf.poses[mName] = scaleDelta(cf, factor)
			end
		end
	elseif op == "mirror" then
		Layers.mirrorKeyframes(kfs)
	elseif op == "set_loop" then
		loopFlag = payload.loop == true
	elseif op == "set_priority" then
		priority = tostring(payload.priority or "Action")
	elseif op == "set_easing" then
		defaultEasing = tostring(payload.easing or "CubicV2")
		for _, kf in ipairs(kfs) do
			kf.ease = defaultEasing
			if payload.ease_direction then kf.dir = tostring(payload.ease_direction) end
		end
	elseif op == "add_marker" then
		local t = tonumber(payload.time) or 0
		vfxEvents = { { time = t, marker_name = payload.marker_name or "Event", value = payload.value or "" } }
	elseif op == "remove_marker" then
		local targetName = tostring(payload.marker_name or "")
		for _, kf in ipairs(kfs) do
			if kf.markers then
				local kept = {}
				for _, m in ipairs(kf.markers) do
					if m.name ~= targetName then table.insert(kept, m) end
				end
				kf.markers = #kept > 0 and kept or nil
			end
		end
	elseif op == "plant_feet" then
		Layers.applyFootPlanting(rigInfo, kfs)
	else
		return {
			status = "error",
			error = "Operation tidak dikenal: '" .. op .. "'. Pilihan: retime, scale_intensity, mirror, set_loop, set_priority, set_easing, add_marker, remove_marker, plant_feet, splice_clips.",
		}
	end

	local limitsMode = tostring(payload.limits_mode or "clamp")
	local romV = Layers.enforceLimits(rigInfo, kfs, limitsMode)

	local animSaves = seq.Parent
	local targetClipName = payload.output_clip or seq.Name
	if targetClipName == seq.Name then
		seq:Destroy()
	else
		local dup = animSaves:FindFirstChild(targetClipName)
		if dup then dup:Destroy() end
	end

	local rebuilt
	if wasCurve then
		if vfxEvents then
			for _, evt in ipairs(vfxEvents) do
				local t = tonumber(evt.time) or 0
				local best = kfs[1]
				local bestD = math.huge
				for _, kf in ipairs(kfs) do
					local d = math.abs(kf.time - t)
					if d < bestD then bestD = d; best = kf end
				end
				if best then
					best.markers = best.markers or {}
					table.insert(best.markers, { name = evt.marker_name or "Event", value = evt.value or "" })
				end
			end
		end
		rebuilt = CurveBuilder.buildCurveAnimation(rigInfo, targetClipName, kfs, {
			loop = loopFlag,
			priority = priority,
			easing = defaultEasing,
		})
	else
		rebuilt = Dispatcher.buildKeyframeSequence(rigInfo, targetClipName, kfs, {
			loop = loopFlag,
			priority = priority,
			easing = defaultEasing,
			vfx_events = vfxEvents,
		})
	end
	rebuilt.Parent = animSaves

	return {
		status = "success",
		result = {
			operation = op,
			clipName = targetClipName,
			savedPath = rebuilt:GetFullName(),
			loop = rebuilt.Loop,
			priority = rebuilt.Priority.Name,
			keyframeCount = #kfs,
			duration = #kfs > 0 and kfs[#kfs].time or 0,
			quality = Layers.analyzeQuality(rigInfo, kfs, romV, op == "plant_feet"),
		},
	}
end
