-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: transaction_manager (v4)
-- Membungkus beberapa pemanggilan tool mutasi ke dalam SATU waypoint
-- ChangeHistoryService (1× Ctrl+Z = batalkan seluruh fitur, atau rollback atomik).
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local action = string.lower(tostring(payload.action or "status"))

	if action == "begin" then
		if ctx.activeTransaction then
			return {
				status = "error",
				error = "Transaksi '" .. tostring(ctx.activeTransaction.name) .. "' masih aktif. Panggil end_transaction terlebih dahulu.",
			}
		end
		local txName = tostring(payload.name or "NV_Transaction")
		local display = tostring(payload.display_name or ("NVStudio AI: " .. txName))
		local ok, recId = pcall(function()
			return ChangeHistoryService:TryBeginRecording(txName, display)
		end)
		if not ok or not recId then
			return { status = "error", error = "Gagal memulai recording ChangeHistoryService (mungkin sedang Play atau recording lain aktif)." }
		end
		ctx.activeTransaction = {
			name = txName,
			display = display,
			recordingId = recId,
			commands = {},
			startedAt = os.clock(),
		}
		return {
			status = "success",
			result = {
				active = true,
				name = txName,
				recordingId = recId,
				message = string.format("Transaksi '%s' dimulai. Semua mutasi berikutnya digabung ke 1 waypoint Undo hingga end_transaction.", txName),
			},
		}
	elseif action == "commit" or action == "cancel" then
		local tx = ctx.activeTransaction
		if not tx then
			return { status = "error", error = "Tidak ada transaksi aktif untuk di-" .. action .. "." }
		end
		local op = (action == "commit")
			and Enum.FinishRecordingOperation.Commit
			or Enum.FinishRecordingOperation.Cancel
		local ok, err = pcall(function()
			ChangeHistoryService:FinishRecording(tx.recordingId, op)
		end)
		ctx.activeTransaction = nil
		if not ok then
			return { status = "error", error = "Gagal menyelesaikan transaksi: " .. tostring(err) }
		end
		if action == "commit" then
			ctx.lastWaypoint = tx.name
		end
		return {
			status = "success",
			result = {
				action = action,
				name = tx.name,
				bundledCommands = tx.commands,
				commandCount = #tx.commands,
				message = string.format("Transaksi '%s' selesai (%s, %d perintah digabung).", tx.name, action, #tx.commands),
			},
		}
	else
		return {
			status = "success",
			result = {
				active = ctx.activeTransaction ~= nil,
				transaction = ctx.activeTransaction and {
					name = ctx.activeTransaction.name,
					commandCount = #ctx.activeTransaction.commands,
					commands = ctx.activeTransaction.commands,
				} or nil,
			},
		}
	end
end
