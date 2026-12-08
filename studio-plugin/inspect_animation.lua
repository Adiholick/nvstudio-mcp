-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: inspect_animation (v3)
-- Membaca balik KeyframeSequence tersimpan sebagai JSON delta-angles +
-- markers + quality report, agar AI Agent bisa mengiterasi dan memverifikasi.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local Layers = require(script.Parent:WaitForChild("nv_motion_layers"))

local function round1(n) return math.floor(n * 10 + 0.5) / 10 end
local function round3(n) return math.floor(n * 1000 + 0.5) / 1000 end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig/clip tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local seq = nil
	local rigInfo = nil
	if targetInstance:IsA("KeyframeSequence") or targetInstance:IsA("CurveAnimation") then
		seq = targetInstance
		rigInfo = Dispatcher.getRigInfo(targetInstance.Parent and targetInstance.Parent.Parent)
	else
		rigInfo = Dispatcher.getRigInfo(targetInstance)
		if rigInfo then
			seq = Dispatcher.findClip(rigInfo, payload.clip or payload.clipName)
		end
	end

	if not rigInfo then
		return { status = "error", error = "Rig induk untuk clip tidak ditemukan." }
	end
	if not seq then
		return { status = "error", error = "KeyframeSequence tidak ditemukan di AnimSaves rig '" .. rigInfo.model.Name .. "'." }
	end

	local kfs = Dispatcher.readClip(rigInfo, seq)
	local romViolations = Layers.enforceLimits(rigInfo, kfs, "warn")
	local quality = Layers.analyzeQuality(rigInfo, kfs, romViolations, false)

	local serializedKfs = {}
	for _, kf in ipairs(kfs) do
		local poseMap = {}
		for mName, cf in pairs(kf.poses) do
			local rx, ry, rz = cf:ToEulerAnglesXYZ()
			local entry = {
				angles = { round1(math.deg(rx)), round1(math.deg(ry)), round1(math.deg(rz)) },
			}
			if cf.Position.Magnitude > 1e-4 then
				entry.pos = { round3(cf.Position.X), round3(cf.Position.Y), round3(cf.Position.Z) }
			end
			poseMap[mName] = entry
		end
		table.insert(serializedKfs, {
			time = round3(kf.time),
			ease = kf.ease,
			dir = kf.dir,
			markers = kf.markers,
			poses = poseMap,
		})
	end

	return {
		status = "success",
		result = {
			clipName = seq.Name,
			format = seq.ClassName,
			path = seq:GetFullName(),
			rigType = rigInfo.rigType,
			loop = seq.Loop,
			priority = seq.Priority.Name,
			keyframeCount = #serializedKfs,
			duration = #kfs > 0 and round3(kfs[#kfs].time) or 0,
			keyframes = serializedKfs,
			quality = quality,
		},
	}
end
