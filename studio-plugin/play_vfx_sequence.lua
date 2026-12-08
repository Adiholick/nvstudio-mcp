-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: play_vfx_sequence (v4)
-- Memutar koreografi VFX multi-tahap secara real-time di Viewport Studio:
--   - Menjalankan tiap stage tepat pada Attribute NV_StageTime
--   - Memicu particle burst, Beam/Trail/Light, Animated Mesh Tweens, dan
--     temporary Lighting.BloomEffect flash (otomatis dipulihkan!)
--   - Opsional sinkron dengan animasi karakter (`sync_rig` + `sync_clip`)
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local PreviewVfx = require(script.Parent:WaitForChild("preview_vfx"))
local MeshLayers = require(script.Parent:WaitForChild("nv_vfx_mesh_layers"))
local PlayPreview = require(script.Parent:WaitForChild("play_preview"))

local bloomActiveFlashes = 0
local bloomOrigIntensity = nil
local bloomTempInst = nil
local bloomTargetInst = nil

local function flashBloom(intensity, dur)
	if bloomActiveFlashes == 0 then
		local existing = Lighting:FindFirstChildOfClass("BloomEffect")
		if existing then
			bloomTargetInst = existing
			bloomOrigIntensity = existing.Intensity
			bloomTempInst = nil
		else
			local created = Instance.new("BloomEffect")
			created.Name = "_NV_PreviewBloom"
			created.Intensity = 0
			created.Parent = Lighting
			bloomTargetInst = created
			bloomOrigIntensity = 0
			bloomTempInst = created
		end
	end

	local bloom = bloomTargetInst
	if not (bloom and bloom.Parent) then return end
	bloomActiveFlashes += 1
	bloom.Intensity = math.max(bloom.Intensity, math.clamp(intensity, 0.2, 4.0))

	local targetRest = bloomOrigIntensity or 0
	local tw = TweenService:Create(bloom, TweenInfo.new(math.max(0.15, dur * 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Intensity = targetRest,
	})
	tw:Play()
	task.delay(dur + 0.12, function()
		bloomActiveFlashes = math.max(0, bloomActiveFlashes - 1)
		if bloomActiveFlashes == 0 then
			if bloomTempInst and bloomTempInst.Parent then
				bloomTempInst:Destroy()
			elseif bloomTargetInst and bloomTargetInst.Parent and bloomOrigIntensity ~= nil then
				bloomTargetInst.Intensity = bloomOrigIntensity
			end
			bloomTempInst = nil
			bloomTargetInst = nil
			bloomOrigIntensity = nil
		end
	end)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target VFX Sequence tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local stages = {}
	for _, child in ipairs(targetInstance:GetChildren()) do
		local tStart = tonumber(child:GetAttribute("NV_StageTime"))
		if tStart ~= nil then
			table.insert(stages, {
				inst = child,
				time = tStart,
				duration = tonumber(child:GetAttribute("NV_StageDuration")) or 0.5,
				flashBloom = tonumber(child:GetAttribute("NV_FlashBloom")),
			})
		end
	end
	table.sort(stages, function(a, b) return a.time < b.time end)

	if #stages == 0 then
		-- Fallback: jika target bukan multi-stage sequence, jalankan preview_vfx + mesh tween langsung
		local r = PreviewVfx(targetInstance, payload, ctx, targetPath)
		MeshLayers.previewTweens(targetInstance)
		return r
	end

	-- Sinkronisasi opsional dengan rig & animasi
	if payload.sync_rig and ctx and ctx.getInstanceFromPath then
		local rigInst = ctx.getInstanceFromPath(tostring(payload.sync_rig))
		if rigInst then
			pcall(PlayPreview, rigInst, {
				clip = payload.sync_clip,
				focus_camera = payload.focus_camera,
			}, ctx, rigInst:GetFullName())
		end
	end

	local speed = math.clamp(tonumber(payload.speed) or 1.0, 0.2, 4.0)
	for _, st in ipairs(stages) do
		local delaySec = st.time / speed
		local runStage = function()
			if not st.inst or not st.inst.Parent then return end
			pcall(PreviewVfx, st.inst, { duration = st.duration / speed }, ctx, st.inst:GetFullName())
			pcall(MeshLayers.previewTweens, st.inst)
			if st.flashBloom and st.flashBloom > 0 then
				pcall(flashBloom, st.flashBloom, st.duration / speed)
			end
		end
		if delaySec <= 0.001 then
			runStage()
		else
			task.delay(delaySec, runStage)
		end
	end

	local totalDur = tonumber(targetInstance:GetAttribute("NV_TotalDuration")) or (stages[#stages].time + stages[#stages].duration)
	return {
		status = "success",
		result = {
			sequence = targetInstance:GetFullName(),
			stagesScheduled = #stages,
			totalDuration = math.floor((totalDur / speed) * 100 + 0.5) / 100,
			message = string.format("Memutar VFX Sequence '%s' (%d tahap, durasi %.2fs).",
				targetInstance.Name, #stages, totalDur / speed),
		},
	}
end
