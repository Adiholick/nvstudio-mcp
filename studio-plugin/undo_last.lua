-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: undo_last (v3)
-- Membatalkan satu langkah waypoint terakhir di Roblox Studio via
-- ChangeHistoryService:Undo().
-- ══════════════════════════════════════════════════════════════════════

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")

return function(targetInstance, data, ctx, targetPath)
	if RunService:IsRunning() then
		return { status = "error", error = "Tidak dapat menjalankan Undo saat sesi Play sedang berlangsung." }
	end

	local okCan, canUndo, waypointName = pcall(function()
		return ChangeHistoryService:GetCanUndo()
	end)
	if not okCan or not canUndo then
		return { status = "error", error = "Tidak ada langkah perubahan (waypoint) yang dapat di-undo." }
	end

	local okUndo, errUndo = pcall(function()
		ChangeHistoryService:Undo()
	end)
	if not okUndo then
		return { status = "error", error = "Gagal menjalankan Undo: " .. tostring(errUndo) }
	end

	return {
		status = "success",
		result = {
			undoneWaypoint = tostring(waypointName or "Unknown"),
			message = "Berhasil membatalkan waypoint terakhir: " .. tostring(waypointName or "Unknown"),
		},
	}
end
