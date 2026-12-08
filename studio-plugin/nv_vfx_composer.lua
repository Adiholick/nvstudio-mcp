-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_vfx_composer (v2)
-- Perakitan VFX 5-layer sebagai Instance Roblox KONKRET (patuh Rule 11)
-- dari 10 archetype tingkat tinggi + palet warna + pustaka tekstur terverifikasi.
-- Setiap emitter/beam diberi Attribute standar: EmitCount, EmitDelay, EmitDuration.
-- ══════════════════════════════════════════════════════════════════════

local Harmony = require(script.Parent:WaitForChild("nv_color_harmony"))
local MeshLayers = require(script.Parent:WaitForChild("nv_vfx_mesh_layers"))

local Composer = {}

-- Tekstur terverifikasi dari katalog VFX NVStudio, dikelompokkan menurut archetype & peran
local TEXTURES = {
	slash = {
		beam = "rbxassetid://85772363699785",
		spark = "rbxassetid://16923007448",
		trail = "rbxassetid://9234319472",
	},
	impact_burst = {
		spark = "rbxassetid://68942583",
		ring = "rbxassetid://4509687978",
		beam = "rbxassetid://1261272660",
	},
	aura = {
		flame = "rbxassetid://13410359900",
		mote = "rbxassetid://1084996976",
		beam = "rbxassetid://6871305868",
	},
	projectile = {
		core = "rbxassetid://3077044894",
		spark = "rbxassetid://68942583",
		trail = "rbxassetid://5505466476",
	},
	explosion = {
		fire = "rbxassetid://16878181512",
		spark = "rbxassetid://1084996536",
		smoke = "rbxassetid://9556807995",
		beam = "rbxassetid://13622546112",
	},
	charge_up = {
		swirl = "rbxassetid://4509687978",
		mote = "rbxassetid://11372606236",
		beam = "rbxassetid://9541055154",
	},
	shockwave_ring = {
		ring = "rbxassetid://4509687978",
		debris = "rbxassetid://68942583",
		beam = "rbxassetid://1261272660",
	},
	beam_laser = {
		beam = "rbxassetid://14816445799",
		spark = "rbxassetid://14677140208",
		glow = "rbxassetid://14486340256",
	},
	heal = {
		mote = "rbxassetid://1084996976",
		ring = "rbxassetid://4509687978",
		beam = "rbxassetid://6871305868",
	},
	lightning = {
		beam = "rbxassetid://14816445799",
		spark = "rbxassetid://16923007448",
		glow = "rbxassetid://68942583",
	},
}

local ARCHETYPE_CATEGORY = {
	slash = "Slash",
	impact_burst = "Impact",
	aura = "Aura",
	projectile = "Projectile",
	explosion = "Explosion",
	charge_up = "Magic",
	shockwave_ring = "Impact",
	beam_laser = "Beam",
	heal = "Magic",
	lightning = "Magic",
}

local DEFAULT_PALETTES = {
	slash          = { primary = { 0, 0.85, 1 },    secondary = { 0.85, 1, 1 } },
	impact_burst   = { primary = { 1, 0.75, 0.25 }, secondary = { 1, 0.98, 0.85 } },
	aura           = { primary = { 0.15, 0.6, 1 },  secondary = { 0.45, 0.2, 1 } },
	projectile     = { primary = { 1, 0.45, 0.1 },  secondary = { 1, 0.92, 0.4 } },
	explosion      = { primary = { 1, 0.4, 0.05 },  secondary = { 1, 0.9, 0.45 } },
	charge_up      = { primary = { 0.55, 0.2, 1 },  secondary = { 0.4, 0.9, 1 } },
	shockwave_ring = { primary = { 0.85, 0.95, 1 }, secondary = { 0.2, 0.7, 1 } },
	beam_laser     = { primary = { 0.15, 1, 0.45 }, secondary = { 0.85, 1, 0.9 } },
	heal           = { primary = { 0.2, 1, 0.55 },  secondary = { 0.9, 1, 0.85 } },
	lightning      = { primary = { 0.45, 0.85, 1 }, secondary = { 1, 1, 1 } },
}

Composer.ARCHETYPES = {
	"slash", "impact_burst", "aura", "projectile", "explosion",
	"charge_up", "shockwave_ring", "beam_laser", "heal", "lightning",
}

local function toColor3(c, fallback)
	local src = type(c) == "table" and c or fallback or { 1, 1, 1 }
	local r, g, b = tonumber(src[1]) or 1, tonumber(src[2]) or 1, tonumber(src[3]) or 1
	if r > 1 or g > 1 or b > 1 then
		return Color3.fromRGB(r, g, b)
	end
	return Color3.new(r, g, b)
end

local function makeColorSeq(c1, c2, c3)
	if c3 then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, c1),
			ColorSequenceKeypoint.new(0.5, c2),
			ColorSequenceKeypoint.new(1, c3),
		})
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(1, c2),
	})
end

local function makeNumSeq(points)
	local kps = {}
	for _, pt in ipairs(points) do
		table.insert(kps, NumberSequenceKeypoint.new(pt[1], pt[2], pt[3] or 0))
	end
	return NumberSequence.new(kps)
end

local function ensureFolderPath(root, names)
	local cur = root
	for _, n in ipairs(names) do
		local nextInst = cur:FindFirstChild(n)
		if not nextInst then
			nextInst = Instance.new("Folder")
			nextInst.Name = n
			nextInst.Parent = cur
		end
		cur = nextInst
	end
	return cur
end

local function makeAnchorPart(name, parent, isNeonCore, coreColor, scale)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	if isNeonCore then
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.Color = coreColor
		part.Transparency = 0.25
		part.Size = Vector3.new(1.1, 1.1, 1.1) * scale
	else
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 1) * scale
	end
	part.Parent = parent
	return part
end

local function makeAtt(name, parent, pos)
	local att = Instance.new("Attachment")
	att.Name = name
	att.Position = pos
	att.Parent = parent
	return att
end

local function makeLight(parent, color, range, brightness, duration)
	local light = Instance.new("PointLight")
	light.Name = "GlowLight"
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Enabled = true
	light:SetAttribute("EmitDuration", duration)
	light.Parent = parent
	return light
end

local function makeSoundPlaceholder(parent, looped)
	local s = Instance.new("Sound")
	s.Name = "SFX"
	s.Volume = 0.8
	s.Looped = looped == true
	s.RollOffMaxDistance = 80
	s.Parent = parent
	return s
end

-- ── Bangun efek dari archetype ────────────────────────────────────────────────
function Composer.compose(targetParent, config)
	local arch = string.lower(tostring(config.archetype or "slash"))
	local category = ARCHETYPE_CATEGORY[arch]
	if not category then
		return {
			status = "error",
			error = "Archetype tidak dikenal: '" .. arch .. "'. Pilihan: " .. table.concat(Composer.ARCHETYPES, ", "),
		}
	end

	local name = tostring(config.name or (category .. "_" .. arch))
	local scale = math.max(0.1, tonumber(config.scale) or 1.0)
	local intensity = math.max(0.1, tonumber(config.intensity) or 1.0)
	local duration = math.max(0.05, tonumber(config.duration) or (arch == "aura" and 3.0 or 0.45))

	local defPal = DEFAULT_PALETTES[arch]
	local resolvedPal = Harmony.resolvePalette(config.element, config.harmony, config.palette) or {}
	local cPrimary = toColor3(resolvedPal.primary, defPal.primary)
	local cSecondary = toColor3(resolvedPal.secondary, defPal.secondary)
	local cAccent = resolvedPal.accent and toColor3(resolvedPal.accent, defPal.secondary) or cPrimary:Lerp(Color3.new(0, 0, 0), 0.35)

	local layers = type(config.layers) == "table" and config.layers or {}
	local useCore     = layers.core ~= false
	local useEmitters = layers.emitters ~= false
	local useRibbons  = layers.ribbons ~= false
	local useGlow     = layers.glow ~= false
	local useSound    = layers.sound == true

	local texOverrides = type(config.textures) == "table" and config.textures or {}
	local tex = TEXTURES[arch]
	local function pickTex(role)
		return texOverrides[role] or tex[role] or "rbxassetid://68942583"
	end

	-- Tentukan parent (default: ReplicatedStorage.VFX.<Category>)
	local parent = targetParent
	if not parent or parent == game then
		parent = ensureFolderPath(game:GetService("ReplicatedStorage"), { "VFX", category })
	end
	if config.overwrite ~= false then
		local old = parent:FindFirstChild(name)
		if old then old:Destroy() end
	end

	local isPhysicalAnchor = (arch == "projectile" or arch == "charge_up") and useCore
	local root = makeAnchorPart(name, parent, isPhysicalAnchor, cSecondary, scale)
	if typeof(config.cframe) == "CFrame" then
		root.CFrame = config.cframe
	elseif type(config.origin) == "table" and #config.origin >= 3 then
		root.CFrame = CFrame.new(tonumber(config.origin[1]) or 0, tonumber(config.origin[2]) or 0, tonumber(config.origin[3]) or 0)
	end
	root:SetAttribute("NV_Archetype", arch)
	root:SetAttribute("NV_Category", category)
	root:SetAttribute("NV_Duration", duration)

	local centerAtt = makeAtt("Center", root, Vector3.zero)
	local created = { root, centerAtt }
	local function track(inst) table.insert(created, inst); return inst end

	-- ── Resep per archetype ──────────────────────────────────────────────────
	if arch == "slash" then
		if useRibbons then
			local a0 = track(makeAtt("SlashStart", root, Vector3.new(2.4, 0.6, 0) * scale))
			local a1 = track(makeAtt("SlashEnd", root, Vector3.new(-2.4, -0.6, 0) * scale))
			local coreBeam = track(Instance.new("Beam"))
			coreBeam.Name = "SlashCore"
			coreBeam.Attachment0, coreBeam.Attachment1 = a0, a1
			coreBeam.Color = makeColorSeq(cSecondary, cPrimary)
			coreBeam.Transparency = makeNumSeq({ { 0, 0 }, { 0.85, 0.1 }, { 1, 1 } })
			coreBeam.Width0, coreBeam.Width1 = 1.6 * scale, 0.15 * scale
			coreBeam.CurveSize0, coreBeam.CurveSize1 = 1.8 * scale, -1.8 * scale
			coreBeam.LightEmission, coreBeam.LightInfluence = 1, 0
			coreBeam.Brightness = 4 * intensity
			coreBeam.Texture = pickTex("beam")
			coreBeam.TextureSpeed = 6
			coreBeam.Segments = 16
			coreBeam:SetAttribute("EmitDuration", duration)
			coreBeam.Parent = root

			local glowBeam = coreBeam:Clone()
			glowBeam.Name = "SlashGlow"
			glowBeam.Width0, glowBeam.Width1 = 2.8 * scale, 0.5 * scale
			glowBeam.Color = makeColorSeq(cPrimary, cAccent)
			glowBeam.Transparency = makeNumSeq({ { 0, 0.35 }, { 1, 1 } })
			glowBeam.Brightness = 2 * intensity
			glowBeam.Parent = root
			track(glowBeam)
		end
		if useEmitters then
			local sparks = track(Instance.new("ParticleEmitter"))
			sparks.Name = "SlashSparks"
			sparks.Enabled = false
			sparks.Texture = pickTex("spark")
			sparks.Color = makeColorSeq(cSecondary, cPrimary, cAccent)
			sparks.Size = makeNumSeq({ { 0, 0.6 * scale }, { 0.6, 0.25 * scale }, { 1, 0 } })
			sparks.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			sparks.Speed = NumberRange.new(12 * scale, 26 * scale)
			sparks.Lifetime = NumberRange.new(duration * 0.6, duration * 1.1)
			sparks.SpreadAngle = Vector2.new(45, 20)
			sparks.Drag = 4
			sparks.LightEmission, sparks.LightInfluence = 1, 0
			sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			sparks.Squash = makeNumSeq({ { 0, 0.8 }, { 1, 0.2 } })
			sparks:SetAttribute("EmitCount", math.floor(18 * intensity))
			sparks:SetAttribute("EmitDelay", 0)
			sparks.Parent = centerAtt
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 14 * scale, 3 * intensity, duration)) end

	elseif arch == "impact_burst" or arch == "shockwave_ring" then
		if useEmitters then
			local ring = track(Instance.new("ParticleEmitter"))
			ring.Name = "ShockwaveRing"
			ring.Enabled = false
			ring.Texture = pickTex("ring")
			ring.Color = makeColorSeq(cSecondary, cPrimary)
			ring.Size = makeNumSeq({ { 0, 0.4 * scale }, { 0.4, 3.8 * scale }, { 1, 6.2 * scale } })
			ring.Transparency = makeNumSeq({ { 0, 0.1 }, { 0.7, 0.45 }, { 1, 1 } })
			ring.Speed = NumberRange.new(0, 0)
			ring.Lifetime = NumberRange.new(duration * 0.8, duration)
			ring.LightEmission, ring.LightInfluence = 1, 0
			ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			ring.LockedToPart = true
			ring:SetAttribute("EmitCount", math.max(1, math.floor(2 * intensity)))
			ring:SetAttribute("EmitDelay", 0)
			ring.Parent = centerAtt

			local sparks = track(Instance.new("ParticleEmitter"))
			sparks.Name = "ImpactSparks"
			sparks.Enabled = false
			sparks.Texture = pickTex(arch == "shockwave_ring" and "debris" or "spark")
			sparks.Color = makeColorSeq(cSecondary, cPrimary, cAccent)
			sparks.Size = makeNumSeq({ { 0, 0.7 * scale }, { 1, 0 } })
			sparks.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			sparks.Speed = NumberRange.new(18 * scale, 36 * scale)
			sparks.Lifetime = NumberRange.new(0.25, 0.55)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.Drag = 6
			sparks.LightEmission, sparks.LightInfluence = 1, 0
			sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			sparks:SetAttribute("EmitCount", math.floor(26 * intensity))
			sparks:SetAttribute("EmitDelay", 0)
			sparks.Parent = centerAtt
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 18 * scale, 4.5 * intensity, duration)) end

	elseif arch == "explosion" then
		if useEmitters then
			local fire = track(Instance.new("ParticleEmitter"))
			fire.Name = "Fireball"
			fire.Enabled = false
			fire.Texture = pickTex("fire")
			fire.Color = makeColorSeq(cSecondary, cPrimary, cAccent)
			fire.Size = makeNumSeq({ { 0, 1.0 * scale }, { 0.35, 4.2 * scale }, { 1, 6.0 * scale } })
			fire.Transparency = makeNumSeq({ { 0, 0.1 }, { 0.6, 0.35 }, { 1, 1 } })
			fire.Speed = NumberRange.new(6 * scale, 16 * scale)
			fire.Lifetime = NumberRange.new(0.45, 0.85)
			fire.SpreadAngle = Vector2.new(180, 180)
			fire.RotSpeed = NumberRange.new(-90, 90)
			fire.Drag = 5
			fire.LightEmission, fire.LightInfluence = 0.85, 0
			fire:SetAttribute("EmitCount", math.floor(22 * intensity))
			fire:SetAttribute("EmitDelay", 0)
			fire.Parent = centerAtt

			local sparks = track(Instance.new("ParticleEmitter"))
			sparks.Name = "BlastSparks"
			sparks.Enabled = false
			sparks.Texture = pickTex("spark")
			sparks.Color = makeColorSeq(cSecondary, cPrimary)
			sparks.Size = makeNumSeq({ { 0, 0.55 * scale }, { 1, 0 } })
			sparks.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			sparks.Speed = NumberRange.new(25 * scale, 48 * scale)
			sparks.Lifetime = NumberRange.new(0.35, 0.7)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.Acceleration = Vector3.new(0, -28 * scale, 0)
			sparks.Drag = 3
			sparks.LightEmission, sparks.LightInfluence = 1, 0
			sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			sparks:SetAttribute("EmitCount", math.floor(32 * intensity))
			sparks:SetAttribute("EmitDelay", 0)
			sparks.Parent = centerAtt

			local smoke = track(Instance.new("ParticleEmitter"))
			smoke.Name = "AfterSmoke"
			smoke.Enabled = false
			smoke.Texture = pickTex("smoke")
			smoke.Color = makeColorSeq(Color3.fromRGB(70, 65, 65), Color3.fromRGB(30, 30, 32))
			smoke.Size = makeNumSeq({ { 0, 2.0 * scale }, { 1, 6.5 * scale } })
			smoke.Transparency = makeNumSeq({ { 0, 0.5 }, { 1, 1 } })
			smoke.Speed = NumberRange.new(4 * scale, 10 * scale)
			smoke.Lifetime = NumberRange.new(0.9, 1.5)
			smoke.SpreadAngle = Vector2.new(180, 180)
			smoke.Acceleration = Vector3.new(0, 6 * scale, 0)
			smoke.Drag = 4
			smoke.LightEmission = 0
			smoke:SetAttribute("EmitCount", math.floor(14 * intensity))
			smoke:SetAttribute("EmitDelay", 0.08)
			smoke.Parent = centerAtt
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 26 * scale, 6 * intensity, duration)) end

	elseif arch == "aura" or arch == "heal" then
		if useEmitters then
			local flame = track(Instance.new("ParticleEmitter"))
			flame.Name = arch == "heal" and "HealMotes" or "AuraFlame"
			flame.Enabled = true
			flame.Texture = pickTex(arch == "heal" and "mote" or "flame")
			flame.Rate = math.floor(28 * intensity)
			flame.Color = makeColorSeq(cSecondary, cPrimary, cAccent)
			flame.Size = makeNumSeq({ { 0, 0.4 * scale }, { 0.5, 1.8 * scale }, { 1, 0.15 * scale } })
			flame.Transparency = makeNumSeq({ { 0, 0.7 }, { 0.3, 0.15 }, { 1, 1 } })
			flame.Speed = NumberRange.new(2 * scale, 5 * scale)
			flame.Lifetime = NumberRange.new(0.8, 1.4)
			flame.EmissionDirection = Enum.NormalId.Top
			flame.SpreadAngle = Vector2.new(25, 25)
			flame.Acceleration = Vector3.new(0, 5 * scale, 0)
			flame.Drag = 2
			flame.LightEmission, flame.LightInfluence = 0.95, 0
			flame.Shape = Enum.ParticleEmitterShape.Cylinder
			flame:SetAttribute("EmitDuration", duration)
			flame.Parent = root

			local motes = track(Instance.new("ParticleEmitter"))
			motes.Name = "RisingSparks"
			motes.Enabled = true
			motes.Texture = pickTex(arch == "heal" and "ring" or "mote")
			motes.Rate = math.floor(16 * intensity)
			motes.Color = makeColorSeq(cSecondary, cPrimary)
			motes.Size = makeNumSeq({ { 0, 0.25 * scale }, { 1, 0 } })
			motes.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			motes.Speed = NumberRange.new(3 * scale, 7 * scale)
			motes.Lifetime = NumberRange.new(0.9, 1.6)
			motes.EmissionDirection = Enum.NormalId.Top
			motes.SpreadAngle = Vector2.new(35, 35)
			motes.LightEmission, motes.LightInfluence = 1, 0
			motes:SetAttribute("EmitDuration", duration)
			motes.Parent = root
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 14 * scale, 2.8 * intensity, duration)) end

	elseif arch == "charge_up" then
		if useEmitters then
			local swirl = track(Instance.new("ParticleEmitter"))
			swirl.Name = "InwardSwirl"
			swirl.Enabled = true
			swirl.Texture = pickTex("swirl")
			swirl.Rate = math.floor(32 * intensity)
			swirl.Color = makeColorSeq(cPrimary, cSecondary)
			swirl.Size = makeNumSeq({ { 0, 2.2 * scale }, { 1, 0.15 * scale } })
			swirl.Transparency = makeNumSeq({ { 0, 0.85 }, { 0.4, 0.15 }, { 1, 1 } })
			swirl.Speed = NumberRange.new(0.5 * scale, 1.5 * scale)
			swirl.Lifetime = NumberRange.new(0.35, 0.6)
			swirl.RotSpeed = NumberRange.new(360, 680)
			swirl.LightEmission, swirl.LightInfluence = 1, 0
			swirl.LockedToPart = true
			swirl:SetAttribute("EmitDuration", duration)
			swirl.Parent = centerAtt

			local pull = track(Instance.new("ParticleEmitter"))
			pull.Name = "InwardMotes"
			pull.Enabled = true
			pull.Texture = pickTex("mote")
			pull.Rate = math.floor(24 * intensity)
			pull.Color = makeColorSeq(cSecondary, cPrimary)
			pull.Size = makeNumSeq({ { 0, 0.35 * scale }, { 1, 0.05 * scale } })
			pull.Transparency = makeNumSeq({ { 0, 0.4 }, { 1, 1 } })
			pull.Shape = Enum.ParticleEmitterShape.Sphere
			pull.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			pull.Speed = NumberRange.new(6 * scale, 12 * scale)
			pull.Lifetime = NumberRange.new(0.3, 0.55)
			pull.LightEmission, pull.LightInfluence = 1, 0
			pull:SetAttribute("EmitDuration", duration)
			pull.Parent = root
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 16 * scale, 3.5 * intensity, duration)) end

	elseif arch == "projectile" then
		if useRibbons then
			local a0 = track(makeAtt("TrailTop", root, Vector3.new(0, 0.45 * scale, 0)))
			local a1 = track(makeAtt("TrailBot", root, Vector3.new(0, -0.45 * scale, 0)))
			local trail = track(Instance.new("Trail"))
			trail.Name = "ProjectileTrail"
			trail.Attachment0, trail.Attachment1 = a0, a1
			trail.Color = makeColorSeq(cSecondary, cPrimary, cAccent)
			trail.Transparency = makeNumSeq({ { 0, 0.1 }, { 1, 1 } })
			trail.WidthScale = makeNumSeq({ { 0, 1 }, { 1, 0 } })
			trail.Lifetime = 0.28
			trail.LightEmission, trail.LightInfluence = 1, 0
			trail.Texture = pickTex("trail")
			trail:SetAttribute("EmitDuration", duration)
			trail.Parent = root
		end
		if useEmitters then
			local wake = track(Instance.new("ParticleEmitter"))
			wake.Name = "ProjectileWake"
			wake.Enabled = true
			wake.Texture = pickTex("spark")
			wake.Rate = math.floor(40 * intensity)
			wake.Color = makeColorSeq(cSecondary, cPrimary)
			wake.Size = makeNumSeq({ { 0, 0.5 * scale }, { 1, 0 } })
			wake.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			wake.Speed = NumberRange.new(2 * scale, 6 * scale)
			wake.Lifetime = NumberRange.new(0.2, 0.4)
			wake.SpreadAngle = Vector2.new(30, 30)
			wake.LightEmission, wake.LightInfluence = 1, 0
			wake:SetAttribute("EmitDuration", duration)
			wake.Parent = centerAtt
		end
		if useGlow then track(makeLight(centerAtt, cPrimary, 14 * scale, 3.5 * intensity, duration)) end

	elseif arch == "beam_laser" or arch == "lightning" then
		local length = (tonumber(config.length) or 28) * scale
		local a0 = track(makeAtt("Origin", root, Vector3.zero))
		local a1 = track(makeAtt("Target", root, Vector3.new(0, 0, -length)))
		if useRibbons then
			local core = track(Instance.new("Beam"))
			core.Name = arch == "lightning" and "ArcCore" or "LaserCore"
			core.Attachment0, core.Attachment1 = a0, a1
			core.Color = makeColorSeq(cSecondary, cPrimary)
			core.Transparency = makeNumSeq({ { 0, 0 }, { 1, 0.15 } })
			core.Width0 = (arch == "lightning" and 0.9 or 1.4) * scale
			core.Width1 = (arch == "lightning" and 0.6 or 1.4) * scale
			core.CurveSize0 = arch == "lightning" and (3.2 * scale) or 0
			core.CurveSize1 = arch == "lightning" and (-3.2 * scale) or 0
			core.Segments = arch == "lightning" and 20 or 10
			core.FaceCamera = true
			core.LightEmission, core.LightInfluence = 1, 0
			core.Brightness = 5 * intensity
			core.Texture = pickTex("beam")
			core.TextureSpeed = arch == "lightning" and 14 or 8
			core:SetAttribute("EmitDuration", duration)
			core.Parent = root

			local outer = core:Clone()
			outer.Name = "OuterGlow"
			outer.Width0, outer.Width1 = core.Width0 * 2.1, core.Width1 * 2.1
			outer.Color = makeColorSeq(cPrimary, cAccent)
			outer.Transparency = makeNumSeq({ { 0, 0.45 }, { 1, 0.7 } })
			outer.Brightness = 2.5 * intensity
			outer.Parent = root
			track(outer)
		end
		if useEmitters then
			local muzzle = track(Instance.new("ParticleEmitter"))
			muzzle.Name = "MuzzleSparks"
			muzzle.Enabled = false
			muzzle.Texture = pickTex("spark")
			muzzle.Color = makeColorSeq(cSecondary, cPrimary)
			muzzle.Size = makeNumSeq({ { 0, 0.6 * scale }, { 1, 0 } })
			muzzle.Transparency = makeNumSeq({ { 0, 0 }, { 1, 1 } })
			muzzle.Speed = NumberRange.new(10 * scale, 22 * scale)
			muzzle.Lifetime = NumberRange.new(0.2, 0.45)
			muzzle.SpreadAngle = Vector2.new(60, 60)
			muzzle.LightEmission, muzzle.LightInfluence = 1, 0
			muzzle:SetAttribute("EmitCount", math.floor(20 * intensity))
			muzzle:SetAttribute("EmitDelay", 0)
			muzzle.Parent = a0
		end
		if useGlow then track(makeLight(a0, cPrimary, 16 * scale, 4 * intensity, duration)) end
	end

	if useSound then
		track(makeSoundPlaceholder(root, arch == "aura" or arch == "charge_up"))
	end

	-- v4: Animated Mesh Layer opsional (shockwave_dome, shockwave_ring, crescent_arc, ground_crater, pillar_beam)
	if config.mesh_layer and tostring(config.mesh_layer) ~= "" then
		local meshCreated = MeshLayers.attach(root, config.mesh_layer, cPrimary, cSecondary, scale, duration)
		for _, m in ipairs(meshCreated) do table.insert(created, m) end
	end

	-- v4: Flipbook & Squash opsional pada seluruh ParticleEmitter
	if type(config.flipbook) == "table" then
		local fb = config.flipbook
		for _, inst in ipairs(created) do
			if inst:IsA("ParticleEmitter") then
				if fb.layout then
					pcall(function() inst.FlipbookLayout = (Enum.ParticleFlipbookLayout :: any)[tostring(fb.layout)] end)
				end
				if fb.mode then
					pcall(function() inst.FlipbookMode = (Enum.ParticleFlipbookMode :: any)[tostring(fb.mode)] end)
				end
				if fb.framerate then
					local fr = tonumber(fb.framerate) or 24
					pcall(function() inst.FlipbookFramerate = NumberRange.new(fr, fr) end)
				end
				if fb.start_random ~= nil then
					pcall(function() inst.FlipbookStartRandom = fb.start_random == true end)
				end
			end
		end
	end

	return {
		status = "success",
		root = root,
		result = {
			name = name,
			archetype = arch,
			category = category,
			element = config.element,
			meshLayer = config.mesh_layer,
			path = root:GetFullName(),
			createdCount = #created,
			duration = duration,
		},
	}
end

return Composer
