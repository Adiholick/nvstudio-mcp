-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: play_preview (v4)
-- Real-Time Synchronized Playback Director (60fps via RunService.Heartbeat)
-- di Edit Mode Studio:
--   - Memutar KeyframeSequence atau CurveAnimation via Motor6D.Transform (C0 utuh!)
--   - Menggerakkan ekspresi FaceControls bila ada di CurveAnimation atau parameter
--   - Memicu template VFX secara sinkron tepat pada timestamp KeyframeMarker / MarkerCurve
--   - Opsional mengarahkan kamera otomatis ke karakter
--   - Otomatis mengembalikan rig ke rest pose setelah selesai (maks 10 detik)
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))
local FACS = require(script.Parent:WaitForChild("nv_facs_expressions"))
local PreviewVfx = require(script.Parent:WaitForChild("preview_vfx"))
local FocusCamera = require(script.Parent:WaitForChild("focus_camera"))

local activePlaybackConn = nil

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
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	-- Hentikan playback lama bila masih berjalan
	if activePlaybackConn then
		pcall(function() activePlaybackConn:Disconnect() end)
		activePlaybackConn = nil
	end

	local seq = Dispatcher.findClip(rigInfo, payload.clip or payload.clipName)
	if not seq then
		return { status = "error", error = "Clip animasi tidak ditemukan di AnimSaves rig '" .. rigInfo.model.Name .. "'." }
	end

	local isCurve = seq:IsA("CurveAnimation")
	local kfs = nil
	local dur = 0
	local markers = {}

	if isCurve then
		dur, markers = CurveBuilder.getCurveMetadata(seq)
	else
		kfs = Dispatcher.readKeyframeSequence(rigInfo, seq)
		dur = #kfs > 0 and kfs[#kfs].time or 0
		for _, kf in ipairs(kfs) do
			if kf.markers then
				for _, m in ipairs(kf.markers) do
					table.insert(markers, { time = kf.time, name = m.name, value = m.value })
				end
			end
		end
	end

	if dur <= 1e-4 then
		return { status = "error", error = "Durasi clip 0 detik, tidak dapat diputar." }
	end

	local speed = math.clamp(tonumber(payload.speed) or 1.0, 0.1, 4.0)
	local loops = math.clamp(tonumber(payload.loops) or (seq.Loop and 2 or 1), 1, 5)
	local maxPlaySec = math.min(10.0, (dur / speed) * loops)
	local restoreAfter = payload.restore_after ~= false

	local vfxInst = payload.vfx_target and ctx and ctx.getInstanceFromPath and ctx.getInstanceFromPath(tostring(payload.vfx_target)) or nil
	local fc = FACS.findFaceControls(rigInfo.model)

	if payload.focus_camera ~= false then
		pcall(FocusCamera, rigInfo.model, { angle = payload.camera_angle or "three_quarter" }, ctx, rigInfo.model:GetFullName())
	end

	Dispatcher.ensureRestBackup(rigInfo)
	local startClock = os.clock()
	local firedInCycle = {}
	local lastCycle = -1

	activePlaybackConn = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startClock
		if elapsed >= maxPlaySec then
			if activePlaybackConn then
				activePlaybackConn:Disconnect()
				activePlaybackConn = nil
			end
			if restoreAfter then
				Dispatcher.applyTransforms(rigInfo, {})
				if fc then FACS.resetExpression(rigInfo.model) end
			end
			return
		end

		local simTime = elapsed * speed
		local cycle = math.floor(simTime / dur)
		local tLocal = simTime - cycle * dur
		if cycle ~= lastCycle then
			lastCycle = cycle
			table.clear(firedInCycle)
		end

		if isCurve then
			local poses, facs = CurveBuilder.sampleCurveAtTime(rigInfo, seq, tLocal)
			Dispatcher.applyTransforms(rigInfo, poses)
			if fc then
				for prop, val in pairs(facs) do
					pcall(function() (fc :: any)[prop] = val end)
				end
			end
		else
			local poses = Motion.sampleAtTime(kfs, tLocal)
			Dispatcher.applyTransforms(rigInfo, poses)
		end

		-- Picu VFX pada marker yang terlewati di siklus ini
		if vfxInst then
			for idx, m in ipairs(markers) do
				if not firedInCycle[idx] and tLocal >= m.time then
					firedInCycle[idx] = true
					pcall(PreviewVfx, vfxInst, { duration = 0.5 }, ctx, vfxInst:GetFullName())
				end
			end
		end
	end)

	return {
		status = "success",
		result = {
			clipName = seq.Name,
			format = seq.ClassName,
			duration = math.floor(dur * 1000 + 0.5) / 1000,
			playbackSeconds = math.floor(maxPlaySec * 100 + 0.5) / 100,
			speed = speed,
			loops = loops,
			markerCount = #markers,
			syncedVfx = vfxInst and vfxInst:GetFullName() or nil,
			message = string.format("Memutar '%s' (%s) secara real-time selama %.2fs di Viewport Studio (C0 utuh).",
				seq.Name, seq.ClassName, maxPlaySec),
		},
	}
end
