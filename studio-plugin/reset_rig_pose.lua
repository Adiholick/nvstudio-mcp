-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: reset_rig_pose (v3)
-- Mengembalikan rig ke pose rest yang bersih: mengosongkan Motor6D.Transform
-- dan (jika restore_c0=true) memulihkan Motor6D.C0/C1 yang tercemar dari
-- Attribute NV_RestC0, RigAttachment R15, atau default R6.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end

	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig karakter yang valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local restoreC0 = payload.restore_c0 ~= false
	local resetTransforms = 0
	local restoredC0 = {}
	local unrecoverable = {}

	for name, motor in pairs(rigInfo.motors) do
		pcall(function()
			motor.Transform = CFrame.identity
			resetTransforms += 1
		end)

		if restoreC0 then
			local restC0, restC1, source = Kinematics.getRestC0C1(motor, rigInfo.rigType)
			if source ~= "current" then
				local diff = restC0:ToObjectSpace(motor.C0)
				local trace = diff.XVector.X + diff.YVector.Y + diff.ZVector.Z
				local angleDeg = math.deg(math.acos(math.clamp((trace - 1) * 0.5, -1, 1)))
				if diff.Position.Magnitude > 0.005 or angleDeg > 0.2 then
					motor.C0 = restC0
					motor.C1 = restC1
					table.insert(restoredC0, { motor = name, source = source })
				end
			else
				table.insert(unrecoverable, name)
			end
		end
	end

	return {
		status = "success",
		result = {
			rigType = rigInfo.rigType,
			transformsCleared = resetTransforms,
			c0RestoredCount = #restoredC0,
			c0Restored = restoredC0,
			noBackupMotors = #unrecoverable > 0 and unrecoverable or nil,
			message = string.format("Rig '%s' (%s) di-reset: %d Transform dikosongkan, %d C0 dipulihkan.",
				rigInfo.model.Name, rigInfo.rigType, resetTransforms, #restoredC0),
		},
	}
end
