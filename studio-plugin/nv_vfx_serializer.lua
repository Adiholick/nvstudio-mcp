-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_vfx_serializer (v2)
-- Serializer & Deserializer efek visual Roblox menjadi tabel murni (JSON-safe).
--
-- Format v2:
--   { version = 2, rootName, rootClass, origin = <CFrame>, nodeCount, stats,
--     nodes = { { class, name, parent, properties, attributes }, ... } }
-- Kompatibel mundur: membaca v1 dan `nodes` berbentuk objek {"1": ...}
-- (bentuk yang dihasilkan bug sanitizeForJson v2.4.x).
-- ══════════════════════════════════════════════════════════════════════

local AssetService = game:GetService("AssetService")

local Serializer = {}
Serializer.VERSION = 2

-- ── 1. Property Whitelist Per ClassName ───────────────────────────────────────
local BASEPART_VISUAL = {
	"Name", "Size", "CFrame", "Color", "Material", "Transparency", "Reflectance",
	"Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "Massless",
}

local PROPERTY_WHITELISTS = {
	ParticleEmitter = {
		"Name", "Enabled", "Texture", "Color", "Size", "Transparency",
		"Acceleration", "Drag", "EmissionDirection", "Lifetime",
		"LightEmission", "LightInfluence", "Orientation", "Rate",
		"RotSpeed", "Rotation", "Shape", "ShapeInOut", "ShapePartial",
		"ShapeStyle", "Speed", "SpreadAngle", "Squash",
		"FlipbookFramerate", "FlipbookLayout", "FlipbookMode", "FlipbookStartRandom",
		"ZOffset", "Brightness", "TimeScale", "VelocityInheritance",
		"WindAffectsDrag", "LockedToPart",
	},
	Beam = {
		"Name", "Enabled", "Attachment0", "Attachment1", "Color",
		"CurveSize0", "CurveSize1", "FaceCamera", "LightEmission",
		"LightInfluence", "Segments", "Texture", "TextureLength",
		"TextureMode", "TextureSpeed", "Transparency", "Width0",
		"Width1", "ZOffset", "Brightness",
	},
	Trail = {
		"Name", "Enabled", "Attachment0", "Attachment1", "Color",
		"FaceCamera", "LightEmission", "LightInfluence", "Lifetime",
		"MaxLength", "MinLength", "Texture", "TextureLength",
		"TextureMode", "Transparency", "WidthScale", "Brightness",
	},
	Attachment = { "Name", "Visible", "CFrame" },
	PointLight = { "Name", "Enabled", "Brightness", "Color", "Range", "Shadows" },
	SpotLight = { "Name", "Enabled", "Brightness", "Color", "Range", "Shadows", "Angle", "Face" },
	SurfaceLight = { "Name", "Enabled", "Brightness", "Color", "Range", "Shadows", "Face" },
	Highlight = {
		"Name", "Enabled", "FillColor", "OutlineColor", "FillTransparency",
		"OutlineTransparency", "DepthMode",
	},
	Sound = {
		"Name", "SoundId", "Volume", "PlaybackSpeed", "Looped", "PlayOnRemove",
		"RollOffMaxDistance", "RollOffMinDistance", "RollOffMode",
	},
	Fire = { "Name", "Enabled", "Color", "SecondaryColor", "Size", "Heat", "TimeScale" },
	Smoke = { "Name", "Enabled", "Color", "Opacity", "RiseVelocity", "Size", "TimeScale" },
	Sparkles = { "Name", "Enabled", "SparkleColor", "TimeScale" },
	Part = (function()
		local list = table.clone(BASEPART_VISUAL)
		table.insert(list, "Shape")
		return list
	end)(),
	MeshPart = (function()
		local list = table.clone(BASEPART_VISUAL)
		table.insert(list, "MeshId")
		table.insert(list, "TextureID")
		return list
	end)(),
	SpecialMesh = { "Name", "MeshType", "MeshId", "TextureId", "Scale", "Offset", "VertexColor" },
	Decal = { "Name", "Texture", "Color3", "Transparency", "Face", "ZIndex" },
	Texture = {
		"Name", "Texture", "Color3", "Transparency", "Face",
		"StudsPerTileU", "StudsPerTileV", "OffsetStudsU", "OffsetStudsV",
	},
	WeldConstraint = { "Name", "Enabled", "Part0", "Part1" },
}
Serializer.PROPERTY_WHITELISTS = PROPERTY_WHITELISTS

local CONTAINER_CLASSES = { Folder = true, Model = true, Configuration = true }

local ALLOWED_PROPS_BY_CLASS = {}
for cls, propList in pairs(PROPERTY_WHITELISTS) do
	local set = {}
	for _, propName in ipairs(propList) do
		set[propName] = true
	end
	ALLOWED_PROPS_BY_CLASS[cls] = set
end
for cls in pairs(CONTAINER_CLASSES) do
	ALLOWED_PROPS_BY_CLASS[cls] = { Name = true }
end

local function isAllowedVfxClass(className)
	return type(className) == "string" and (PROPERTY_WHITELISTS[className] ~= nil or CONTAINER_CLASSES[className] == true)
end

-- Properti yang ikut diskalakan oleh opsi `scale`, per class
local SCALED_PROPS = {
	ParticleEmitter = { Size = true, Speed = true, Acceleration = true },
	Beam = { Width0 = true, Width1 = true, CurveSize0 = true, CurveSize1 = true },
	PointLight = { Range = true },
	SpotLight = { Range = true },
	SurfaceLight = { Range = true },
	Part = { Size = true },
	MeshPart = { Size = true },
	SpecialMesh = { Scale = true, Offset = true },
	Fire = { Size = true },
	Smoke = { Size = true },
	Attachment = { CFrame = true },
}

local function isCorruptString(v)
	return type(v) == "string" and string.sub(v, 1, 9) == "table: 0x"
end

-- ── 2. Encode Roblox Values ke Pure Table ─────────────────────────────────────
local function encodeValue(val, nodeIndexMap)
	local valType = typeof(val)

	if valType == "nil" or valType == "string" or valType == "number" or valType == "boolean" then
		return val
	elseif valType == "Vector3" then
		return { t = "Vector3", v = { val.X, val.Y, val.Z } }
	elseif valType == "Vector2" then
		return { t = "Vector2", v = { val.X, val.Y } }
	elseif valType == "CFrame" then
		return { t = "CFrame", v = { val:GetComponents() } }
	elseif valType == "Color3" then
		return { t = "Color3", v = { val.R, val.G, val.B } }
	elseif valType == "BrickColor" then
		return { t = "BrickColor", v = val.Name }
	elseif valType == "NumberRange" then
		return { t = "NumberRange", v = { val.Min, val.Max } }
	elseif valType == "NumberSequence" then
		local kps = {}
		for _, kp in ipairs(val.Keypoints) do
			table.insert(kps, { kp.Time, kp.Value, kp.Envelope })
		end
		return { t = "NumberSequence", v = kps }
	elseif valType == "ColorSequence" then
		local kps = {}
		for _, kp in ipairs(val.Keypoints) do
			table.insert(kps, { kp.Time, { t = "Color3", v = { kp.Value.R, kp.Value.G, kp.Value.B } } })
		end
		return { t = "ColorSequence", v = kps }
	elseif valType == "EnumItem" then
		return { t = "EnumItem", e = tostring(val.EnumType), v = val.Name }
	elseif valType == "Instance" then
		local idx = nodeIndexMap and nodeIndexMap[val]
		if idx then
			return { t = "Ref", v = idx }
		end
		return { t = "InstanceName", v = val.Name }
	end

	return { t = "Unsupported", type = valType, v = tostring(val) }
end
Serializer.encodeValue = encodeValue

-- ── 3. Decode Pure Table ke Roblox Values ─────────────────────────────────────
local function buildNumberSequence(list, s)
	local kps = {}
	for _, kp in ipairs(list) do
		if type(kp) == "table" then
			local timeVal = math.clamp(tonumber(kp[1]) or 0, 0, 1)
			local numVal = (tonumber(kp[2]) or 0) * s
			local envVal = math.abs((tonumber(kp[3]) or 0) * s)
			table.insert(kps, { timeVal, numVal, envVal })
		end
	end
	if #kps == 0 then return NumberSequence.new(0) end
	if #kps == 1 then return NumberSequence.new(kps[1][2]) end
	table.sort(kps, function(a, b) return a[1] < b[1] end)
	kps[1][1] = 0
	kps[#kps][1] = 1
	local out = {}
	local lastT = -1
	for i, kp in ipairs(kps) do
		local tval = kp[1]
		if i > 1 and i < #kps and tval <= lastT then
			tval = math.min(0.999, lastT + 0.001)
		end
		lastT = tval
		table.insert(out, NumberSequenceKeypoint.new(tval, kp[2], kp[3]))
	end
	return NumberSequence.new(out)
end

local function buildColorSequence(list)
	local kps = {}
	for _, kp in ipairs(list) do
		if type(kp) == "table" and kp[2] ~= nil then
			local timeVal = math.clamp(tonumber(kp[1]) or 0, 0, 1)
			local col = kp[2]
			local rgb = (type(col) == "table" and (col.v or col)) or { 1, 1, 1 }
			table.insert(kps, { timeVal, Color3.new(tonumber(rgb[1]) or 1, tonumber(rgb[2]) or 1, tonumber(rgb[3]) or 1) })
		end
	end
	if #kps == 0 then return ColorSequence.new(Color3.new(1, 1, 1)) end
	if #kps == 1 then return ColorSequence.new(kps[1][2]) end
	table.sort(kps, function(a, b) return a[1] < b[1] end)
	kps[1][1] = 0
	kps[#kps][1] = 1
	local out = {}
	local lastT = -1
	for i, kp in ipairs(kps) do
		local tval = kp[1]
		if i > 1 and i < #kps and tval <= lastT then
			tval = math.min(0.999, lastT + 0.001)
		end
		lastT = tval
		table.insert(out, ColorSequenceKeypoint.new(tval, kp[2]))
	end
	return ColorSequence.new(out)
end

local function decodeValue(val, createdNodes, scale)
	local s = scale or 1
	if type(val) == "number" then
		return val * s
	end
	if type(val) ~= "table" or not val.t then
		return val
	end

	local t = val.t
	local v = val.v

	if t == "Vector3" then
		return Vector3.new((v[1] or 0) * s, (v[2] or 0) * s, (v[3] or 0) * s)
	elseif t == "Vector2" then
		return Vector2.new(v[1] or 0, v[2] or 0)
	elseif t == "CFrame" then
		local c = v
		if #c < 12 then return nil end
		return CFrame.new(c[1] * s, c[2] * s, c[3] * s, c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	elseif t == "Color3" then
		return Color3.new(v[1] or 1, v[2] or 1, v[3] or 1)
	elseif t == "BrickColor" then
		return BrickColor.new(tostring(v))
	elseif t == "NumberRange" then
		local minV = (tonumber(v[1]) or 0) * s
		local maxV = (tonumber(v[2]) or (tonumber(v[1]) or 0)) * s
		return NumberRange.new(math.min(minV, maxV), math.max(minV, maxV))
	elseif t == "NumberSequence" then
		if type(v) ~= "table" then return nil end
		return buildNumberSequence(v, s)
	elseif t == "ColorSequence" then
		if type(v) ~= "table" then return nil end
		return buildColorSequence(v)
	elseif t == "EnumItem" then
		local groupName = tostring(val.e or ""):gsub("^Enum%.", "")
		local okEnum, item = pcall(function() return (Enum :: any)[groupName][v] end)
		if okEnum then return item end
		return nil
	elseif t == "Ref" then
		return createdNodes and createdNodes[v] or nil
	end

	return nil
end
Serializer.decodeValue = decodeValue
Serializer.buildNumberSequence = buildNumberSequence
Serializer.buildColorSequence = buildColorSequence

-- ── 4. Normalisasi daftar node (array atau objek {"1": ...}) ──────────────────
function Serializer.toArray(nodes)
	if type(nodes) ~= "table" then return {} end
	if #nodes > 0 then return nodes end
	local keys = {}
	for k in pairs(nodes) do
		local n = tonumber(k)
		if n then table.insert(keys, n) end
	end
	table.sort(keys)
	local out = {}
	for _, n in ipairs(keys) do
		out[n] = nodes[n] or nodes[tostring(n)]
	end
	-- Pastikan berurutan tanpa celah
	local seq = {}
	for i = 1, #keys do
		if out[i] then seq[i] = out[i] else break end
	end
	return seq
end

-- ── 5. Validasi integritas data (deteksi korupsi "table: 0x...") ──────────────
function Serializer.validate(treeData)
	local issues = {}
	local corruptCount = 0
	if type(treeData) ~= "table" then
		return { ok = false, corrupt = true, nodeCount = 0, corruptValues = 0, issues = { "treeData bukan tabel" } }
	end
	local nodes = Serializer.toArray(treeData.nodes)
	if #nodes == 0 then
		table.insert(issues, "Tidak ada node yang dapat dibaca")
	end
	local function walk(v, where)
		if isCorruptString(v) then
			corruptCount += 1
			if #issues < 10 then table.insert(issues, "Nilai korup di " .. where) end
		elseif type(v) == "table" then
			for k, sub in pairs(v) do walk(sub, where .. "." .. tostring(k)) end
		end
	end
	for i, node in ipairs(nodes) do
		if type(node) ~= "table" or type(node.class) ~= "string" then
			table.insert(issues, "Node " .. i .. " tidak memiliki class")
		else
			walk(node.properties, "node[" .. i .. "]:" .. tostring(node.name))
		end
	end
	return {
		ok = #issues == 0,
		corrupt = corruptCount > 0 or #nodes == 0,
		nodeCount = #nodes,
		corruptValues = corruptCount,
		issues = issues,
	}
end

-- ── 6. Pivot helper ───────────────────────────────────────────────────────────
local function getPivotOf(inst)
	if not inst then return CFrame.identity end
	if inst:IsA("BasePart") or inst:IsA("Model") then
		local ok, cf = pcall(function() return (inst :: any):GetPivot() end)
		if ok then return cf end
	elseif inst:IsA("Attachment") then
		return inst.WorldCFrame
	end
	local partAncestor = inst:FindFirstAncestorWhichIsA("BasePart")
	if partAncestor then return partAncestor.CFrame end
	return CFrame.identity
end
Serializer.getPivotOf = getPivotOf

-- ── 7. Serializer: Instance Hierarchy → Pure Table ───────────────────────────
function Serializer.serialize(rootInstance)
	assert(typeof(rootInstance) == "Instance", "Root instance harus berupa Roblox Instance")

	local rawNodes = {}
	local nodeIndexMap = {}

	local function collect(inst)
		if PROPERTY_WHITELISTS[inst.ClassName] or CONTAINER_CLASSES[inst.ClassName] or inst == rootInstance then
			table.insert(rawNodes, inst)
			nodeIndexMap[inst] = #rawNodes
		end
		for _, child in ipairs(inst:GetChildren()) do
			collect(child)
		end
	end
	collect(rootInstance)

	local nodes = {}
	local stats = { emitters = 0, beams = 0, trails = 0, lights = 0, sounds = 0, parts = 0 }
	local origin = getPivotOf(rootInstance)

	for i, inst in ipairs(rawNodes) do
		local className = inst.ClassName
		local parentIndex = nil
		if inst ~= rootInstance then
			local p = inst.Parent
			while p and not nodeIndexMap[p] do p = p.Parent end
			parentIndex = p and nodeIndexMap[p] or 1
		end

		local props = {}
		local whitelist = PROPERTY_WHITELISTS[className]
		if whitelist then
			for _, propName in ipairs(whitelist) do
				local ok, propVal = pcall(function() return (inst :: any)[propName] end)
				if ok and propVal ~= nil then
					if propName == "CFrame" and inst:IsA("BasePart") then
						-- Simpan relatif terhadap origin agar bisa dipasang di mana saja
						props[propName] = encodeValue(origin:ToObjectSpace(propVal), nodeIndexMap)
					else
						props[propName] = encodeValue(propVal, nodeIndexMap)
					end
				end
			end
		else
			props.Name = inst.Name
		end

		local attrs = nil
		local okAttr, attrTable = pcall(function() return inst:GetAttributes() end)
		if okAttr and next(attrTable) ~= nil then
			attrs = {}
			for k, v in pairs(attrTable) do
				attrs[k] = encodeValue(v, nil)
			end
		end

		if className == "ParticleEmitter" then stats.emitters += 1
		elseif className == "Beam" then stats.beams += 1
		elseif className == "Trail" then stats.trails += 1
		elseif string.find(className, "Light", 1, true) then stats.lights += 1
		elseif className == "Sound" then stats.sounds += 1
		elseif inst:IsA("BasePart") then stats.parts += 1
		end

		nodes[i] = {
			class = className,
			name = inst.Name,
			parent = parentIndex,
			properties = props,
			attributes = attrs,
		}
	end

	return {
		version = Serializer.VERSION,
		rootName = rootInstance.Name,
		rootClass = rootInstance.ClassName,
		origin = encodeValue(CFrame.identity, nil),
		nodeCount = #nodes,
		stats = stats,
		nodes = nodes,
	}
end

-- ── 8. Deserializer: Pure Table → Roblox Instances ───────────────────────────
-- Mode pemasangan:
--   "template": target adalah container (Folder/Model/Service) → hierarki dibuat utuh.
--   "mount":    target adalah BasePart/Attachment dan root VFX berupa container →
--               anak langsung root dipasang ke target agar emitter benar-benar aktif
--               (ParticleEmitter di dalam Folder tidak memancarkan partikel).
local NEEDS_PHYSICAL_PARENT = {
	ParticleEmitter = true, Beam = true, Trail = true, PointLight = true, SpotLight = true,
	SurfaceLight = true, Fire = true, Smoke = true, Sparkles = true, Attachment = true, Sound = true,
}

local function createInstance(className, meshId)
	if className == "MeshPart" and type(meshId) == "string" and meshId ~= "" then
		local ok, mp = pcall(function()
			return AssetService:CreateMeshPartAsync(meshId)
		end)
		if ok and mp then return mp end
	end
	return Instance.new(className)
end

function Serializer.deserialize(treeData, targetParent, options)
	assert(type(treeData) == "table", "Format data treeData tidak valid")
	assert(typeof(targetParent) == "Instance", "TargetParent harus berupa Instance")

	local opts = options or {}
	local scale = tonumber(opts.scale) or 1
	local weldParts = opts.weld_parts ~= false
	local nodes = Serializer.toArray(treeData.nodes)
	local errors = {}
	local warnings = {}

	local integrity = Serializer.validate(treeData)
	if integrity.corrupt then
		return {
			status = "error",
			createdCount = 0,
			errors = { "Data VFX korup atau kosong (" .. tostring(integrity.corruptValues) .. " nilai rusak). Scan ulang dari place sumber." },
			integrity = integrity,
		}
	end

	local targetIsPhysical = targetParent:IsA("BasePart") or targetParent:IsA("Attachment")
	local rootNode = nodes[1]
	local mountMode = targetIsPhysical and rootNode and CONTAINER_CLASSES[rootNode.class] == true
	local targetPivot = getPivotOf(targetParent)
	local physicalPart = targetParent:IsA("BasePart") and targetParent
		or (targetParent:IsA("Attachment") and targetParent.Parent and targetParent.Parent:IsA("BasePart") and targetParent.Parent)
		or nil

	local createdNodes = {}
	local createdCount = 0
	local roots = {}

	-- Pass 1: buat instance (hanya class VFX/container dalam allowlist)
	for i, node in ipairs(nodes) do
		if not (mountMode and i == 1) then
			if not isAllowedVfxClass(node.class) then
				table.insert(errors, "ClassName tidak diizinkan untuk deserialisasi VFX pada node " .. i .. ": " .. tostring(node.class))
			else
				local meshId = node.properties and node.properties.MeshId
				local ok, inst = pcall(createInstance, node.class, meshId)
				if ok and inst then
					inst.Name = node.name or ("Node_" .. tostring(i))
					createdNodes[i] = inst
					createdCount += 1
				else
					table.insert(errors, "Gagal membuat node " .. i .. " (" .. tostring(node.class) .. "): " .. tostring(inst))
				end
			end
		end
	end

	-- Pass 2: properti (Ref ditunda sampai semua node ada; dibatasi whitelist per class)
	local refDeferred = {}
	for i, node in ipairs(nodes) do
		local inst = createdNodes[i]
		if inst and type(node.properties) == "table" then
			local allowedProps = ALLOWED_PROPS_BY_CLASS[node.class] or {}
			local scaledProps = SCALED_PROPS[node.class] or {}
			for propName, propData in pairs(node.properties) do
				if not allowedProps[propName] then
					if #warnings < 20 then
						table.insert(warnings, string.format("Properti '%s' tidak ada di whitelist class '%s' (diabaikan)", tostring(propName), tostring(node.class)))
					end
					continue
				end
				if propName == "MeshId" and node.class == "MeshPart" then
					continue
				end
				if type(propData) == "table" and propData.t == "Ref" then
					table.insert(refDeferred, { inst = inst, propName = propName, refIdx = propData.v })
				elseif propName == "CFrame" and inst:IsA("BasePart") then
					local rel = decodeValue(propData, createdNodes, 1)
					if rel then
						local scaledRel = CFrame.new(rel.Position * scale) * rel.Rotation
						inst.CFrame = targetPivot * scaledRel
					end
				else
					local pScale = scaledProps[propName] and scale or 1
					local decoded = decodeValue(propData, createdNodes, pScale)
					if decoded ~= nil then
						local okSet, setErr = pcall(function()
							if propName == "Enabled" and opts.enabled ~= nil then
								(inst :: any)[propName] = opts.enabled
							else
								(inst :: any)[propName] = decoded
							end
						end)
						if not okSet and #warnings < 20 then
							table.insert(warnings, string.format("%s.%s: %s", inst.Name, propName, tostring(setErr)))
						end
					end
				end
			end
			if type(node.attributes) == "table" then
				for k, v in pairs(node.attributes) do
					pcall(function() inst:SetAttribute(k, decodeValue(v, nil, 1)) end)
				end
			end
		end
	end

	-- Pass 3: hierarki parent
	for i, node in ipairs(nodes) do
		local inst = createdNodes[i]
		if inst then
			local parentInst
			if i == 1 then
				parentInst = targetParent
			elseif mountMode and (node.parent == 1 or node.parent == nil) then
				parentInst = targetParent
				if inst:IsA("Attachment") and targetParent:IsA("Attachment") and physicalPart then
					parentInst = physicalPart
				end
				inst:SetAttribute("NV_VFX", tostring(treeData.rootName or "VFX"))
			else
				parentInst = createdNodes[node.parent or 1] or createdNodes[1] or targetParent
			end
			if mountMode and NEEDS_PHYSICAL_PARENT[node.class] and parentInst and CONTAINER_CLASSES[parentInst.ClassName] then
				table.insert(warnings, inst.Name .. " berada di dalam container non-fisik dan tidak akan aktif")
			end
			inst.Parent = parentInst
			if parentInst == targetParent or parentInst == physicalPart then
				table.insert(roots, inst)
			end
		end
	end

	-- Pass 4: Ref (Attachment0/1, WeldConstraint Part0/1)
	for _, ref in ipairs(refDeferred) do
		local targetNode = createdNodes[ref.refIdx]
		if targetNode then
			local okRef = pcall(function()
				(ref.inst :: any)[ref.propName] = targetNode
			end)
			if not okRef then
				table.insert(warnings, ref.inst.Name .. "." .. ref.propName .. " gagal dihubungkan")
			end
		end
	end

	-- Pass 5: las part ke target agar mengikuti karakter yang bergerak
	if weldParts and physicalPart then
		for i, node in ipairs(nodes) do
			local inst = createdNodes[i]
			if inst and inst:IsA("BasePart") then
				local weld = Instance.new("WeldConstraint")
				weld.Name = "NV_VFXWeld"
				weld.Part0 = physicalPart
				weld.Part1 = inst
				weld.Parent = inst
				inst.Anchored = false
				inst.CanCollide = false
				inst.Massless = true
			end
		end
	end

	local rootPaths = {}
	for _, r in ipairs(roots) do table.insert(rootPaths, r:GetFullName()) end

	return {
		status = (createdCount == 0) and "error" or (#errors == 0 and "success" or "partial"),
		mode = mountMode and "mount" or "template",
		createdCount = createdCount,
		roots = roots,
		rootPaths = rootPaths,
		errors = errors,
		warnings = warnings,
	}
end

return Serializer
