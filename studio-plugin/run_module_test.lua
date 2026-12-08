-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: run_module_test (v4)
-- Menjalankan fungsi pada ModuleScript milik user secara terisolasi:
--   - Clone module agar tidak mencemari cache require()
--   - Bungkus dalam ChangeHistoryService recording lalu Cancel (zero side-effects)
--   - Capture LogService output + timeout 5 detik
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance or not targetInstance:IsA("ModuleScript") then
		return { status = "error", error = "Target harus berupa ModuleScript: " .. tostring(targetPath) }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local fnName = payload.function_name
	local callArgs = type(payload.args) == "table" and payload.args or {}
	local rollbackChanges = payload.rollback ~= false

	local recId = nil
	if rollbackChanges and not (ctx and ctx.activeTransaction) then
		local okRec, rid = pcall(function()
			return ChangeHistoryService:TryBeginRecording("NV_ModuleTest", "NVStudio Isolated Module Test")
		end)
		if okRec then recId = rid end
	end

	local clone = targetInstance:Clone()
	clone.Name = "_NVTest_" .. targetInstance.Name .. "_" .. HttpService:GenerateGUID(false):sub(1, 6)
	clone.Parent = targetInstance.Parent or ReplicatedStorage

	local logs = {}
	local finished = false
	local resultVal = nil
	local runErr = nil

	local conn = LogService.MessageOut:Connect(function(msg)
		table.insert(logs, msg)
	end)

	local thread = task.spawn(function()
		local okReq, mod = pcall(require, clone)
		if not okReq then
			runErr = "Require error: " .. tostring(mod)
			finished = true
			return
		end

		if fnName and tostring(fnName) ~= "" then
			if type(mod) ~= "table" or type(mod[fnName]) ~= "function" then
				runErr = "Fungsi '" .. tostring(fnName) .. "' tidak ditemukan pada module."
				finished = true
				return
			end
			local okCall, res = pcall(mod[fnName], table.unpack(callArgs))
			if okCall then resultVal = res else runErr = "Runtime error: " .. tostring(res) end
		elseif type(mod) == "function" then
			local okCall, res = pcall(mod, table.unpack(callArgs))
			if okCall then resultVal = res else runErr = "Runtime error: " .. tostring(res) end
		else
			-- Return daftar fungsi yang diekspor module sebagai smoke check
			local exported = {}
			if type(mod) == "table" then
				for k, v in pairs(mod) do exported[tostring(k)] = typeof(v) end
			end
			resultVal = { loaded = true, exports = exported }
		end
		finished = true
	end)

	local waited = 0
	while not finished and waited < 5 do
		waited += task.wait()
	end
	pcall(function() conn:Disconnect() end)
	if not finished then
		pcall(function() task.cancel(thread) end)
		runErr = "Timeout 5 detik terlampaui saat menjalankan module test."
	end
	pcall(function() clone:Destroy() end)

	if recId then
		pcall(function()
			ChangeHistoryService:FinishRecording(recId, Enum.FinishRecordingOperation.Cancel)
		end)
	end

	if runErr then
		return { status = "error", error = runErr }
	end

	return {
		status = "success",
		result = {
			module = targetInstance:GetFullName(),
			functionName = fnName,
			rolledBack = recId ~= nil,
			output = resultVal,
			logs = logs,
		},
	}
end
