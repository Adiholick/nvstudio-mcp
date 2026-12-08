-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: scan_vfx
-- Memindai efek visual (ParticleEmitter, Beam, Trail, Light, Sound, Part)
-- pada objek target dan mengubahnya menjadi tabel murni (serializer v2).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Serializer = require(script.Parent:WaitForChild("nv_vfx_serializer"))

local function detectCategory(name: string): string
	local lower = string.lower(name)
	if lower:find("slash") or lower:find("blade") or lower:find("sword") or lower:find("cut") then
		return "Slash"
	elseif lower:find("explosion") or lower:find("burst") or lower:find("blast") or lower:find("boom") or lower:find("fire") then
		return "Explosion"
	elseif lower:find("aura") or lower:find("glow") or lower:find("shield") or lower:find("barrier") then
		return "Aura"
	elseif lower:find("laser") or lower:find("beam") or lower:find("ray") then
		return "Beam"
	elseif lower:find("magic") or lower:find("spell") or lower:find("rune") or lower:find("circle") or lower:find("portal") then
		return "Magic"
	elseif lower:find("hit") or lower:find("impact") or lower:find("spark") or lower:find("clash") then
		return "Impact"
	elseif lower:find("projectile") or lower:find("bullet") or lower:find("arrow") or lower:find("missile") then
		return "Projectile"
	end
	return "Ambient"
end

return function(targetInstance: Instance?, data: any, ctx: any, targetPath: string?)
	if not targetInstance then
		return { status = "error", error = "Target instance untuk scan_vfx tidak ditemukan: " .. tostring(targetPath) }
	end

	local parsedData = {}
	if data and data ~= "" then
		pcall(function()
			if type(data) == "table" then
				parsedData = data
			else
				parsedData = HttpService:JSONDecode(tostring(data))
			end
		end)
	end

	local vfxName = parsedData.name or targetInstance.Name or "Unnamed_VFX"
	local rawCat = parsedData.category or detectCategory(vfxName)
	local category = "Ambient"
	if type(rawCat) == "string" and #rawCat > 0 then
		category = string.upper(string.sub(rawCat, 1, 1)) .. string.lower(string.sub(rawCat, 2))
	end
	local tags = parsedData.tags or { string.lower(category) }

	local ok, serialized = pcall(function()
		return Serializer.serialize(targetInstance)
	end)
	if not ok or not serialized then
		return { status = "error", error = "Gagal memindai VFX: " .. tostring(serialized) }
	end

	local s = serialized.stats
	if serialized.nodeCount == 0 or (s.emitters == 0 and s.beams == 0 and s.trails == 0 and s.lights == 0 and s.sounds == 0) then
		return {
			status = "error",
			error = "Objek '" .. targetInstance.Name .. "' tidak memiliki komponen VFX (ParticleEmitter, Beam, Trail, Light, atau Sound).",
		}
	end

	local integrity = Serializer.validate(serialized)
	if integrity.corrupt then
		return { status = "error", error = "Hasil scan tidak valid: " .. table.concat(integrity.issues, "; ") }
	end

	return {
		status = "success",
		result = {
			name = vfxName,
			category = category,
			tags = tags,
			description = parsedData.description or ("Scanned VFX from " .. targetInstance:GetFullName()),
			stats = serialized.stats,
			nodeCount = serialized.nodeCount,
			rootClass = serialized.rootClass,
			data = serialized,
		},
	}
end
