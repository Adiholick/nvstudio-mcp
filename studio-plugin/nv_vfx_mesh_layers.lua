-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_vfx_mesh_layers (v4)
-- Pembangun geometri VFX konkret (Shockwave Dome, Shockwave Ring,
-- Crescent Slash Arc, Ground Impact Crater, Pillar Beam) dengan
-- Attribute tween standar (NV_TweenStartSize, NV_TweenEndSize,
-- NV_TweenDuration, NV_SpinDegPerSec) agar 100% patuh Rule 11.
-- ══════════════════════════════════════════════════════════════════════

local TweenService = game:GetService("TweenService")

local MeshLayers = {}

MeshLayers.TYPES = {
	"shockwave_dome", "shockwave_ring", "crescent_arc", "ground_crater", "pillar_beam",
}

local function makeBase(name, parent, shape, material, color, transparency, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Material = material
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

-- Tambahkan layer mesh konkret ke `rootPart`
function MeshLayers.attach(rootPart, layerType, colorPrimary, colorSecondary, scale, duration)
	local kind = string.lower(tostring(layerType or ""))
	local s = math.max(0.1, tonumber(scale) or 1.0)
	local dur = math.max(0.1, tonumber(duration) or 0.45)
	local created = {}

	local container = Instance.new("Folder")
	container.Name = "MeshLayer_" .. kind
	container:SetAttribute("NV_MeshLayerType", kind)
	container.Parent = rootPart
	table.insert(created, container)

	if kind == "shockwave_dome" then
		local dome = makeBase("ShockwaveDome", container, Enum.PartType.Ball, Enum.Material.ForceField, colorPrimary, 0.2, Vector3.new(1, 1, 1) * s)
		dome.CFrame = rootPart.CFrame
		dome:SetAttribute("NV_TweenStartSize", Vector3.new(1, 1, 1) * s)
		dome:SetAttribute("NV_TweenEndSize", Vector3.new(12, 12, 12) * s)
		dome:SetAttribute("NV_TweenStartTrans", 0.15)
		dome:SetAttribute("NV_TweenEndTrans", 1.0)
		dome:SetAttribute("NV_TweenDuration", dur)
		table.insert(created, dome)

	elseif kind == "shockwave_ring" then
		local ring = makeBase("GroundRing", container, Enum.PartType.Cylinder, Enum.Material.Neon, colorSecondary, 0.25, Vector3.new(0.25, 1.2, 1.2) * s)
		ring.CFrame = rootPart.CFrame * CFrame.Angles(0, 0, math.rad(90))
		ring:SetAttribute("NV_TweenStartSize", Vector3.new(0.3, 1.5, 1.5) * s)
		ring:SetAttribute("NV_TweenEndSize", Vector3.new(0.08, 14, 14) * s)
		ring:SetAttribute("NV_TweenStartTrans", 0.2)
		ring:SetAttribute("NV_TweenEndTrans", 1.0)
		ring:SetAttribute("NV_TweenDuration", dur)
		table.insert(created, ring)

	elseif kind == "crescent_arc" then
		local segs = 5
		local radius = 3.2 * s
		for i = 1, segs do
			local frac = (i - 1) / (segs - 1) - 0.5
			local angle = frac * math.rad(110)
			local thickness = (1 - math.abs(frac) * 1.4) * 0.55 * s
			local blade = makeBase("CrescentSeg_" .. i, container, Enum.PartType.Block, Enum.Material.Neon,
				i == 3 and colorSecondary or colorPrimary, 0.12, Vector3.new(thickness, 0.18 * s, 1.45 * s))
			blade.CFrame = rootPart.CFrame
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, -radius)
			blade:SetAttribute("NV_TweenStartSize", blade.Size)
			blade:SetAttribute("NV_TweenEndSize", blade.Size * Vector3.new(0.3, 0.4, 1.8))
			blade:SetAttribute("NV_TweenStartTrans", 0.1)
			blade:SetAttribute("NV_TweenEndTrans", 1.0)
			blade:SetAttribute("NV_TweenDuration", dur)
			table.insert(created, blade)
		end

	elseif kind == "ground_crater" then
		local rocks = 10
		local radius = 3.6 * s
		for i = 1, rocks do
			local theta = (i / rocks) * math.pi * 2
			local sz = Vector3.new(1.1 + (i % 3) * 0.35, 0.8 + (i % 2) * 0.4, 1.2) * s
			local rock = makeBase("CraterRock_" .. i, container, Enum.PartType.Block, Enum.Material.Basalt,
				Color3.fromRGB(68, 66, 70), 0, sz)
			rock.CFrame = rootPart.CFrame
				* CFrame.Angles(0, theta, 0)
				* CFrame.new(0, -0.25 * s, -radius)
				* CFrame.Angles(math.rad(-28 - (i % 3) * 8), 0, math.rad((i % 2 == 0 and 1 or -1) * 10))
			rock:SetAttribute("NV_TweenStartSize", sz * 0.2)
			rock:SetAttribute("NV_TweenEndSize", sz)
			rock:SetAttribute("NV_TweenStartTrans", 0)
			rock:SetAttribute("NV_TweenEndTrans", 0.95)
			rock:SetAttribute("NV_TweenDuration", dur * 1.4)
			table.insert(created, rock)
		end

	elseif kind == "pillar_beam" then
		local pillar = makeBase("EnergyPillar", container, Enum.PartType.Cylinder, Enum.Material.Neon, colorPrimary, 0.18, Vector3.new(24, 2.2, 2.2) * s)
		pillar.CFrame = rootPart.CFrame * CFrame.new(0, 12 * s, 0) * CFrame.Angles(0, 0, math.rad(90))
		pillar:SetAttribute("NV_TweenStartSize", Vector3.new(24, 3.2, 3.2) * s)
		pillar:SetAttribute("NV_TweenEndSize", Vector3.new(28, 0.2, 0.2) * s)
		pillar:SetAttribute("NV_TweenStartTrans", 0.15)
		pillar:SetAttribute("NV_TweenEndTrans", 1.0)
		pillar:SetAttribute("NV_TweenDuration", dur)
		table.insert(created, pillar)
	else
		container:Destroy()
		return {}
	end

	return created
end

-- Putar animasi tween pada semua Part yang memiliki Attribute NV_Tween* lalu pulihkan state awal
function MeshLayers.previewTweens(root)
	local animated = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			local endSize = d:GetAttribute("NV_TweenEndSize")
			local endTrans = d:GetAttribute("NV_TweenEndTrans")
			local dur = tonumber(d:GetAttribute("NV_TweenDuration"))
			if dur and (typeof(endSize) == "Vector3" or type(endTrans) == "number") then
				animated += 1
				local origSize = d.Size
				local origTrans = d.Transparency
				local startSize = d:GetAttribute("NV_TweenStartSize")
				local startTrans = d:GetAttribute("NV_TweenStartTrans")
				if typeof(startSize) == "Vector3" then d.Size = startSize end
				if type(startTrans) == "number" then d.Transparency = startTrans end

				local goal = {}
				if typeof(endSize) == "Vector3" then goal.Size = endSize end
				if type(endTrans) == "number" then goal.Transparency = endTrans end

				local tw = TweenService:Create(d, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
				tw:Play()
				task.delay(dur + 0.15, function()
					if d and d.Parent then
						d.Size = origSize
						d.Transparency = origTrans
					end
				end)
			end
		end
	end
	return animated
end

return MeshLayers
