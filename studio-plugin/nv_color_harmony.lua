-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_color_harmony (v4)
-- Generator palet warna elemental & harmoni HSV (complementary, triadic,
-- analogous) untuk gradasi VFX 3-stop (Core -> Primary -> Edge) yang tajam.
-- ══════════════════════════════════════════════════════════════════════

local Harmony = {}

Harmony.ELEMENTS = {
	fire      = { primary = { 1.0, 0.42, 0.05 }, secondary = { 1.0, 0.94, 0.55 }, accent = { 0.65, 0.06, 0.02 } },
	ice       = { primary = { 0.25, 0.82, 1.0 }, secondary = { 0.92, 0.98, 1.0 }, accent = { 0.08, 0.28, 0.72 } },
	lightning = { primary = { 0.42, 0.85, 1.0 }, secondary = { 1.0, 1.0, 1.0 },   accent = { 0.18, 0.32, 0.95 } },
	void      = { primary = { 0.52, 0.12, 0.95 }, secondary = { 0.92, 0.75, 1.0 }, accent = { 0.12, 0.02, 0.22 } },
	holy      = { primary = { 1.0, 0.86, 0.35 }, secondary = { 1.0, 1.0, 0.92 },  accent = { 0.95, 0.58, 0.12 } },
	poison    = { primary = { 0.35, 0.95, 0.18 }, secondary = { 0.85, 1.0, 0.55 }, accent = { 0.18, 0.38, 0.05 } },
	wind      = { primary = { 0.55, 0.98, 0.82 }, secondary = { 0.95, 1.0, 0.98 }, accent = { 0.18, 0.62, 0.58 } },
	blood     = { primary = { 0.85, 0.06, 0.12 }, secondary = { 1.0, 0.45, 0.35 }, accent = { 0.25, 0.01, 0.04 } },
	cosmic    = { primary = { 0.32, 0.42, 1.0 }, secondary = { 1.0, 0.55, 0.95 }, accent = { 0.08, 0.04, 0.32 } },
}

local function toRgbArr(c3)
	return { c3.R, c3.G, c3.B }
end

local function parseColor3(c)
	if typeof(c) == "Color3" then return c end
	if type(c) == "table" and #c >= 3 then
		local r, g, b = tonumber(c[1]) or 1, tonumber(c[2]) or 1, tonumber(c[3]) or 1
		if r > 1 or g > 1 or b > 1 then return Color3.fromRGB(r, g, b) end
		return Color3.new(r, g, b)
	end
	return Color3.new(0, 0.85, 1)
end

-- Buat palet 3-stop berdasarkan nama elemen atau aturan harmoni HSV
function Harmony.resolvePalette(elementName, harmonyMode, userPalette)
	if elementName and tostring(elementName) ~= "" then
		local el = Harmony.ELEMENTS[string.lower(tostring(elementName))]
		if el then
			local out = {
				primary = el.primary,
				secondary = el.secondary,
				accent = el.accent,
			}
			if type(userPalette) == "table" then
				if userPalette.primary then out.primary = userPalette.primary end
				if userPalette.secondary then out.secondary = userPalette.secondary end
				if userPalette.accent then out.accent = userPalette.accent end
			end
			return out
		end
	end

	if harmonyMode and tostring(harmonyMode) ~= "" then
		local base = parseColor3(type(userPalette) == "table" and userPalette.primary or nil)
		local h, s, v = base:ToHSV()
		local mode = string.lower(tostring(harmonyMode))
		local shift = (mode == "complementary" and 0.5)
			or (mode == "triadic" and (1 / 3))
			or (mode == "analogous" and 0.08)
			or 0.12
		local sec = Color3.fromHSV((h + shift * 0.35) % 1, math.max(0.15, s * 0.45), math.min(1, v + 0.25))
		local acc = Color3.fromHSV((h + shift) % 1, math.min(1, s * 1.1), math.max(0.25, v * 0.55))
		return {
			primary = toRgbArr(base),
			secondary = toRgbArr(sec),
			accent = toRgbArr(acc),
		}
	end

	return type(userPalette) == "table" and userPalette or nil
end

function Harmony.listElements()
	local out = {}
	for k in pairs(Harmony.ELEMENTS) do table.insert(out, k) end
	table.sort(out)
	return out
end

return Harmony
