-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: list_animations (v4)
-- Mendaftar seluruh klip KeyframeSequence & CurveAnimation di AnimSaves.
-- ══════════════════════════════════════════════════════════════════════

local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end
	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig yang valid: " .. targetInstance:GetFullName() }
	end

	local animSaves = rigInfo.model:FindFirstChild("AnimSaves")
	local clips = {}

	if animSaves then
		for _, child in ipairs(animSaves:GetChildren()) do
			if child:IsA("KeyframeSequence") then
				local kfs = Dispatcher.readKeyframeSequence(rigInfo, child)
				local markers = {}
				for _, kf in ipairs(kfs) do
					if kf.markers then
						for _, m in ipairs(kf.markers) do
							table.insert(markers, { time = kf.time, name = m.name, value = m.value })
						end
					end
				end
				table.insert(clips, {
					name = child.Name,
					format = "KeyframeSequence",
					path = child:GetFullName(),
					loop = child.Loop,
					priority = child.Priority.Name,
					keyframeCount = #kfs,
					duration = #kfs > 0 and kfs[#kfs].time or 0,
					markers = markers,
				})
			elseif child:IsA("CurveAnimation") then
				local dur, markers = CurveBuilder.getCurveMetadata(child)
				table.insert(clips, {
					name = child.Name,
					format = "CurveAnimation",
					path = child:GetFullName(),
					loop = child.Loop,
					priority = child.Priority.Name,
					hasFaceControls = child:FindFirstChild("FaceControls", true) ~= nil,
					duration = math.floor(dur * 1000 + 0.5) / 1000,
					markers = markers,
				})
			end
		end
	end

	return {
		status = "success",
		result = {
			rig = rigInfo.model:GetFullName(),
			rigType = rigInfo.rigType,
			total = #clips,
			clips = clips,
		},
	}
end
