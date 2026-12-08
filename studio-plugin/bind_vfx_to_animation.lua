-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: bind_vfx_to_animation (v2)
-- Menghubungkan template VFX konkret dengan clip KeyframeSequence:
--   1. Menambahkan KeyframeMarker pada timestamp t di clip animasi
--   2. Membuat ModuleScript controller tipis di ReplicatedStorage.Modules
--      yang HANYA meng-clone template, menempelkan ke part/attachment,
--      memanggil :Emit() / Enabled, dan Debris:AddItem (patuh Rule 11).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local EditAnim = require(script.Parent:WaitForChild("edit_animation"))

local function buildControllerSource(vfxPath, markerName, attachPartName, duration)
	return string.format([[-- Auto-generated NVStudio VFX Animation Binder (patuh Rule 11: clone template konkret)
local Debris = game:GetService("Debris")

local Binder = {}

local function resolvePath(pathStr)
	local parts = string.split(pathStr, ".")
	if parts[1] == "game" then table.remove(parts, 1) end
	if #parts == 0 then return nil end
	local cur = game
	local okSvc, svc = pcall(function() return game:GetService(parts[1]) end)
	if okSvc and svc then
		cur = svc
		table.remove(parts, 1)
	end
	for _, seg in ipairs(parts) do
		cur = cur:FindFirstChild(seg)
		if not cur then return nil end
	end
	return cur
end

local function triggerOne(inst, lifetime)
	if inst:IsA("ParticleEmitter") then
		local count = tonumber(inst:GetAttribute("EmitCount"))
		local delaySec = tonumber(inst:GetAttribute("EmitDelay")) or 0
		if count and count > 0 then
			task.delay(delaySec, function()
				if inst.Parent then inst:Emit(count) end
			end)
		elseif inst.Enabled then
			task.delay(lifetime, function()
				if inst.Parent then inst.Enabled = false end
			end)
		end
	elseif inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("Light") then
		inst.Enabled = true
		local dur = tonumber(inst:GetAttribute("EmitDuration")) or lifetime
		task.delay(dur, function()
			if inst.Parent then inst.Enabled = false end
		end)
	elseif inst:IsA("Sound") and inst.SoundId ~= "" then
		inst:Play()
	end
end

local function triggerTemplate(root, lifetime)
	triggerOne(root, lifetime)
	for _, desc in ipairs(root:GetDescendants()) do
		triggerOne(desc, lifetime)
	end
end

function Binder.bind(track: AnimationTrack, character: Model)
	return track:GetMarkerReachedSignal(%q):Connect(function()
		local template = resolvePath(%q)
		local anchor = character:FindFirstChild(%q) or character.PrimaryPart
		if not (template and anchor and anchor:IsA("BasePart")) then return end

		local clone = template:Clone()
		local lifetime = tonumber(clone:GetAttribute("NV_Duration")) or %.2f
		if clone:IsA("Folder") or clone:IsA("Configuration") then
			for _, child in ipairs(clone:GetChildren()) do
				child.Parent = anchor
				triggerTemplate(child, lifetime)
				Debris:AddItem(child, lifetime + 1.5)
			end
			clone:Destroy()
			return
		end

		if clone:IsA("BasePart") then
			clone.Anchored = false
			clone.CanCollide = false
			clone.Massless = true
			clone.CFrame = anchor.CFrame
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = clone
			weld.Parent = clone
		end
		clone.Parent = anchor

		triggerTemplate(clone, lifetime)
		Debris:AddItem(clone, lifetime + 1.5)
	end)
end

return Binder
]], markerName, vfxPath, attachPartName, duration)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	local ok, err = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Payload bind_vfx_to_animation tidak valid: " .. tostring(err) }
	end

	local clipName = tostring(payload.clip or payload.clipName or "")
	local vfxPath = tostring(payload.vfx_path or "")
	local markerName = tostring(payload.marker_name or "VFX_Trigger")
	local attachPart = tostring(payload.attach_part or "HumanoidRootPart")
	local evtTime = tonumber(payload.time) or 0.0
	local duration = tonumber(payload.duration) or 0.6

	if vfxPath == "" then
		return { status = "error", error = "Parameter 'vfx_path' (path template VFX di ReplicatedStorage) wajib diisi." }
	end

	-- 1. Tambahkan KeyframeMarker ke clip animasi
	local editRes = EditAnim(targetInstance, {
		operation = "add_marker",
		clip = clipName,
		time = evtTime,
		marker_name = markerName,
		value = vfxPath,
	}, ctx, targetPath)
	if not editRes or editRes.status == "error" then
		return editRes or { status = "error", error = "Gagal menambahkan marker ke animasi." }
	end

	-- 2. Buat ModuleScript binder tipis jika create_controller ~= false
	local controllerPath = nil
	if payload.create_controller ~= false then
		local folder = ReplicatedStorage:FindFirstChild("NV_VFXBinders")
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = "NV_VFXBinders"
			folder.Parent = ReplicatedStorage
		end
		local modName = tostring(payload.controller_name or (editRes.result.clipName .. "_" .. markerName .. "_Binder"))
		local existing = folder:FindFirstChild(modName)
		if existing then existing:Destroy() end

		local mod = Instance.new("ModuleScript")
		mod.Name = modName
		mod.Source = buildControllerSource(vfxPath, markerName, attachPart, duration)
		mod.Parent = folder
		controllerPath = mod:GetFullName()
	end

	return {
		status = "success",
		result = {
			clipName = editRes.result.clipName,
			markerName = markerName,
			time = evtTime,
			vfxPath = vfxPath,
			attachPart = attachPart,
			controllerPath = controllerPath,
			message = string.format("Marker '%s' dipasang pada t=%.2fs di '%s' dan terhubung ke '%s'.",
				markerName, evtTime, editRes.result.clipName, vfxPath),
		},
	}
end
