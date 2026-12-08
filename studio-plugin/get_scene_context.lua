-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: get_scene_context (v3)
-- Orientasi scene dalam 1 panggilan: mode Edit/Play, seleksi aktif,
-- daftar rig karakter (+ klip & status polusi C0), kontainer VFX,
-- status undo, dan statistik service utama.
-- ══════════════════════════════════════════════════════════════════════

local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local ServerScriptService = game:GetService("ServerScriptService")

local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))

return function(targetInstance, data, ctx, targetPath)
	local mode = RunService:IsRunning() and "Play" or "Edit"

	local selPaths = {}
	pcall(function()
		for _, inst in ipairs(Selection:Get()) do
			table.insert(selPaths, { path = inst:GetFullName(), className = inst.ClassName })
		end
	end)

	local rigs = {}
	local vfxContainers = {}

	local function scanModel(inst)
		if #rigs >= 30 then return end
		if inst:IsA("Model") and (inst:FindFirstChildOfClass("Humanoid") or inst:FindFirstChild("HumanoidRootPart")) then
			local info = Kinematics.inspectRig(inst)
			if info then
				local motorCount = 0
				for _ in pairs(info.motors) do motorCount += 1 end
				local clips = {}
				local animSaves = inst:FindFirstChild("AnimSaves")
				if animSaves then
					for _, c in ipairs(animSaves:GetChildren()) do
						if c:IsA("KeyframeSequence") then table.insert(clips, c.Name) end
					end
				end
				local polluted = Kinematics.detectPollution(info)
				local restBacked = false
				for _, m in pairs(info.motors) do
					if m:GetAttribute("NV_RestC0") ~= nil then restBacked = true; break end
				end
				table.insert(rigs, {
					path = inst:GetFullName(),
					rigType = info.rigType,
					motors = motorCount,
					clips = clips,
					restC0Backed = restBacked,
					pollutedMotors = #polluted,
				})
			end
		end
	end

	for _, child in ipairs(workspace:GetChildren()) do
		scanModel(child)
		if child:IsA("Folder") then
			for _, sub in ipairs(child:GetChildren()) do scanModel(sub) end
		end
	end

	local function scanVfxRoot(root)
		if not root then return end
		for _, child in ipairs(root:GetChildren()) do
			if #vfxContainers >= 30 then break end
			local emitters, beams, trails, lights = 0, 0, 0, 0
			for _, d in ipairs(child:GetDescendants()) do
				if d:IsA("ParticleEmitter") then emitters += 1
				elseif d:IsA("Beam") then beams += 1
				elseif d:IsA("Trail") then trails += 1
				elseif d:IsA("Light") then lights += 1
				end
			end
			if emitters + beams + trails + lights > 0 then
				table.insert(vfxContainers, {
					path = child:GetFullName(),
					className = child.ClassName,
					emitters = emitters,
					beams = beams,
					trails = trails,
					lights = lights,
				})
			end
		end
	end

	scanVfxRoot(ReplicatedStorage:FindFirstChild("VFX"))
	scanVfxRoot(workspace:FindFirstChild("VFX") or workspace:FindFirstChild("vfx"))

	local canUndo, undoName = false, nil
	pcall(function()
		canUndo, undoName = ChangeHistoryService:GetCanUndo()
	end)

	return {
		status = "success",
		result = {
			mode = mode,
			placeId = game.PlaceId,
			placeName = game.Name,
			selection = selPaths,
			rigs = rigs,
			vfxContainers = vfxContainers,
			undoAvailable = canUndo,
			nextUndoWaypoint = undoName,
			lastAiWaypoint = ctx and ctx.lastWaypoint or nil,
			counts = {
				workspaceChildren = #workspace:GetChildren(),
				replicatedStorageChildren = #ReplicatedStorage:GetChildren(),
				starterGuiChildren = #StarterGui:GetChildren(),
				serverScriptServiceChildren = #ServerScriptService:GetChildren(),
			},
		},
	}
end
