-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: generate_vfx_variants (v4)
-- Menghasilkan 3 variasi VFX berdampingan di Workspace (jarak 10 stud)
-- untuk perbandingan visual cepat (Compact / Balanced / Cinematic atau
-- 3 tema elemen), lalu mengarahkan kamera ke ketiganya.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Composer = require(script.Parent:WaitForChild("nv_vfx_composer"))
local FocusCamera = require(script.Parent:WaitForChild("focus_camera"))
local PreviewVfx = require(script.Parent:WaitForChild("preview_vfx"))

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	local ok, err = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Format payload generate_vfx_variants tidak valid: " .. tostring(err) }
	end

	local arch = tostring(payload.archetype or "slash")
	local baseName = tostring(payload.name or ("Variants_" .. arch))
	local spacing = tonumber(payload.spacing) or 10
	local originArr = type(payload.origin) == "table" and payload.origin or { 0, 5, 0 }
	local origin = Vector3.new(tonumber(originArr[1]) or 0, tonumber(originArr[2]) or 5, tonumber(originArr[3]) or 0)

	local parent = (targetInstance and targetInstance ~= game) and targetInstance or workspace
	local old = parent:FindFirstChild(baseName)
	if old then old:Destroy() end

	local folder = Instance.new("Folder")
	folder.Name = baseName
	folder.Parent = parent

	local specs
	if type(payload.elements) == "table" and #payload.elements >= 2 then
		specs = {}
		for i, el in ipairs(payload.elements) do
			table.insert(specs, {
				label = string.format("%02d_%s", i, tostring(el)),
				element = tostring(el),
				scale = tonumber(payload.scale) or 1.0,
				intensity = tonumber(payload.intensity) or 1.0,
			})
		end
	else
		local baseScale = tonumber(payload.scale) or 1.0
		local baseInt = tonumber(payload.intensity) or 1.0
		specs = {
			{ label = "01_Compact",   element = payload.element, scale = baseScale * 0.75, intensity = baseInt * 0.8 },
			{ label = "02_Balanced",  element = payload.element, scale = baseScale * 1.0,  intensity = baseInt * 1.0 },
			{ label = "03_Cinematic", element = payload.element, scale = baseScale * 1.45, intensity = baseInt * 1.35, mesh_layer = payload.mesh_layer or "shockwave_ring" },
		}
	end

	local variants = {}
	local half = (#specs - 1) * 0.5
	for i, sp in ipairs(specs) do
		local pos = origin + Vector3.new((i - 1 - half) * spacing, 0, 0)
		local comp = Composer.compose(folder, {
			archetype = arch,
			name = baseName .. "_" .. sp.label,
			element = sp.element,
			harmony = payload.harmony,
			palette = payload.palette,
			scale = sp.scale,
			intensity = sp.intensity,
			duration = payload.duration,
			mesh_layer = sp.mesh_layer or payload.mesh_layer,
			cframe = CFrame.new(pos),
		})
		if comp.status == "success" and comp.root:IsA("BasePart") then
			if payload.preview ~= false then
				pcall(PreviewVfx, comp.root, { duration = 1.2 }, ctx, comp.root:GetFullName())
			end
			table.insert(variants, {
				label = sp.label,
				path = comp.root:GetFullName(),
				position = { pos.X, pos.Y, pos.Z },
				scale = sp.scale,
				intensity = sp.intensity,
				element = sp.element,
			})
		end
	end

	if payload.focus_camera ~= false then
		pcall(FocusCamera, folder, { angle = "front", distance = math.max(18, spacing * #specs * 0.85) }, ctx, folder:GetFullName())
	end

	return {
		status = "success",
		result = {
			folder = folder:GetFullName(),
			count = #variants,
			variants = variants,
			message = string.format("Berhasil membuat %d variasi VFX '%s' berdampingan di '%s'.", #variants, arch, folder:GetFullName()),
		},
	}
end
