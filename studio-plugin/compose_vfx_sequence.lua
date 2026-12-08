-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: compose_vfx_sequence (v4)
-- Merakit koreografi VFX multi-tahap (Charge -> Anticipation -> Impact
-- Mesh/Crater/Beam -> Aftermath) sebagai pohon Instance KONKRET di
-- ReplicatedStorage.VFX.Sequences.<Name> (patuh Rule 11).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Composer = require(script.Parent:WaitForChild("nv_vfx_composer"))
local LintVfx = require(script.Parent:WaitForChild("lint_vfx"))

local function ensureFolderPath(root, names)
	local cur = root
	for _, n in ipairs(names) do
		local nxt = cur:FindFirstChild(n)
		if not nxt then
			nxt = Instance.new("Folder")
			nxt.Name = n
			nxt.Parent = cur
		end
		cur = nxt
	end
	return cur
end

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	local ok, err = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Format payload compose_vfx_sequence tidak valid: " .. tostring(err) }
	end

	local stages = payload.stages
	if type(stages) ~= "table" or #stages == 0 then
		return { status = "error", error = "Parameter 'stages' (array minimal 1 tahap) wajib diisi." }
	end

	local seqName = tostring(payload.name or "CustomVFXSequence")
	local parent = (targetInstance and targetInstance ~= game)
		and targetInstance
		or ensureFolderPath(ReplicatedStorage, { "VFX", "Sequences" })

	if payload.overwrite ~= false then
		local old = parent:FindFirstChild(seqName)
		if old then old:Destroy() end
	end

	local seqFolder = Instance.new("Folder")
	seqFolder.Name = seqName
	seqFolder:SetAttribute("NV_VFXSequence", true)
	seqFolder:SetAttribute("NV_Element", tostring(payload.element or ""))
	seqFolder.Parent = parent

	local builtStages = {}
	local totalNodes = 1
	local maxEndTime = 0

	for idx, st in ipairs(stages) do
		local tStart = math.max(0, tonumber(st.t or st.time) or 0)
		local stDur = math.max(0.1, tonumber(st.duration) or 0.45)
		local stageFolder = Instance.new("Folder")
		stageFolder.Name = string.format("Stage_%02d_%.2fs", idx, tStart)
		stageFolder:SetAttribute("NV_StageIndex", idx)
		stageFolder:SetAttribute("NV_StageTime", tStart)
		stageFolder:SetAttribute("NV_StageDuration", stDur)
		if st.flash_bloom then
			stageFolder:SetAttribute("NV_FlashBloom", tonumber(st.flash_bloom))
		end
		stageFolder.Parent = seqFolder

		local stageOrigin = (type(st.offset) == "table" and #st.offset >= 3)
			and CFrame.new(tonumber(st.offset[1]) or 0, tonumber(st.offset[2]) or 0, tonumber(st.offset[3]) or 0)
			or nil

		local compRes = Composer.compose(stageFolder, {
			archetype = st.archetype or "impact_burst",
			name = tostring(st.name or (st.archetype or "Stage") .. "_" .. idx),
			element = st.element or payload.element,
			harmony = st.harmony or payload.harmony,
			palette = st.palette or payload.palette,
			scale = (tonumber(st.scale) or 1.0) * (tonumber(payload.scale) or 1.0),
			intensity = (tonumber(st.intensity) or 1.0) * (tonumber(payload.intensity) or 1.0),
			duration = stDur,
			length = st.length,
			layers = st.layers,
			mesh_layer = st.mesh_layer,
			flipbook = st.flipbook,
			textures = st.textures,
			cframe = stageOrigin,
		})
		if compRes.status ~= "success" then
			seqFolder:Destroy()
			return { status = "error", error = "Stage #" .. idx .. " gagal: " .. tostring(compRes.error) }
		end

		totalNodes += compRes.result.createdCount + 1
		if tStart + stDur > maxEndTime then maxEndTime = tStart + stDur end

		table.insert(builtStages, {
			index = idx,
			time = tStart,
			duration = stDur,
			archetype = compRes.result.archetype,
			meshLayer = st.mesh_layer,
			path = compRes.result.path,
		})
	end

	seqFolder:SetAttribute("NV_TotalDuration", maxEndTime)
	local lint = LintVfx(seqFolder, nil, ctx, nil)

	return {
		status = "success",
		result = {
			name = seqName,
			path = seqFolder:GetFullName(),
			stageCount = #builtStages,
			totalNodes = totalNodes,
			totalDuration = math.floor(maxEndTime * 1000 + 0.5) / 1000,
			stages = builtStages,
			lint = lint and lint.result or nil,
			message = string.format("VFX Sequence '%s' (%d tahap, durasi %.2fs, lint %d/100) dibuat di '%s'.",
				seqName, #builtStages, maxEndTime, lint and lint.result.score or 100, seqFolder:GetFullName()),
		},
	}
end
