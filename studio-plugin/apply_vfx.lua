-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: apply_vfx
-- Menerapkan tabel data VFX murni (v1/v2) ke instance target di Studio.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Serializer = require(script.Parent:WaitForChild("nv_vfx_serializer"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target instance untuk apply_vfx tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	local ok, err = pcall(function()
		if type(data) == "table" then
			payload = data
		else
			payload = HttpService:JSONDecode(tostring(data))
		end
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Format payload VFX tidak valid: " .. tostring(err) }
	end

	local treeData = payload.data or payload
	if type(treeData) ~= "table" or treeData.nodes == nil then
		return { status = "error", error = "Payload tidak memiliki struktur 'nodes' yang valid untuk deserialisasi." }
	end

	local desResult = Serializer.deserialize(treeData, targetInstance, {
		scale = tonumber(payload.scale) or 1,
		enabled = payload.enabled,
		weld_parts = payload.weld_parts,
	})

	if desResult.status == "error" then
		return {
			status = "error",
			error = "Gagal merekonstruksi VFX: " .. table.concat(desResult.errors or {}, "; "),
		}
	end

	return {
		status = "success",
		result = {
			message = string.format("Berhasil menerapkan VFX '%s' (%d node, mode %s) ke '%s'",
				tostring(treeData.rootName or "VFX"), desResult.createdCount, desResult.mode, targetInstance:GetFullName()),
			mode = desResult.mode,
			createdCount = desResult.createdCount,
			rootPaths = desResult.rootPaths,
			errors = desResult.errors,
			warnings = desResult.warnings,
			hint = "Gunakan preview_vfx pada salah satu rootPaths untuk memicu efek, dan lint_vfx untuk cek performa.",
		},
	}
end
