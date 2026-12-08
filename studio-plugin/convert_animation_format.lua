-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: convert_animation_format (v4)
-- Mengonversi clip di AnimSaves dua arah:
--   KeyframeSequence -> CurveAnimation (dengan tangent Cubic + FACS opsional)
--   CurveAnimation   -> KeyframeSequence (dengan sampling FPS terkontrol)
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target rig tidak ditemukan: " .. tostring(targetPath) }
	end
	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model rig valid: " .. targetInstance:GetFullName() }
	end

	local payload = {}
	pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)

	local clipName = tostring(payload.clip or payload.clipName or "")
	local src = Dispatcher.findClip(rigInfo, clipName)
	if not src then
		return { status = "error", error = "Clip '" .. clipName .. "' tidak ditemukan di AnimSaves." }
	end

	local targetFormat = string.lower(tostring(payload.target_format or (src:IsA("CurveAnimation") and "keyframe" or "curve")))
	local outName = tostring(payload.output_clip or (src.Name .. (targetFormat:find("curve") and "_Curve" or "_KF")))
	local animSaves = src.Parent

	if payload.overwrite ~= false then
		local old = animSaves:FindFirstChild(outName)
		if old and old ~= src then old:Destroy() end
	end

	if targetFormat:find("curve") then
		local kfs = src:IsA("CurveAnimation")
			and CurveBuilder.readCurveAnimation(rigInfo, src, tonumber(payload.fps) or 24)
			or Dispatcher.readKeyframeSequence(rigInfo, src)
		local curveAnim = CurveBuilder.buildCurveAnimation(rigInfo, outName, kfs, {
			loop = src.Loop,
			priority = src.Priority,
			easing = payload.easing,
			expression = payload.expression,
		})
		curveAnim.Parent = animSaves
		local dur = CurveBuilder.getCurveMetadata(curveAnim)
		return {
			status = "success",
			result = {
				source = src.Name,
				outputClip = outName,
				format = "CurveAnimation",
				duration = math.floor(dur * 1000 + 0.5) / 1000,
				savedPath = curveAnim:GetFullName(),
				message = string.format("Clip '%s' berhasil dikonversi ke CurveAnimation '%s'.", src.Name, outName),
			},
		}
	else
		local kfs = src:IsA("CurveAnimation")
			and CurveBuilder.readCurveAnimation(rigInfo, src, tonumber(payload.fps) or 20)
			or Dispatcher.readKeyframeSequence(rigInfo, src)
		local kfSeq = Dispatcher.buildKeyframeSequence(rigInfo, outName, kfs, {
			loop = src.Loop,
			priority = src.Priority,
		})
		kfSeq.Parent = animSaves
		return {
			status = "success",
			result = {
				source = src.Name,
				outputClip = outName,
				format = "KeyframeSequence",
				keyframeCount = #kfs,
				duration = #kfs > 0 and kfs[#kfs].time or 0,
				savedPath = kfSeq:GetFullName(),
				message = string.format("Clip '%s' berhasil dikonversi ke KeyframeSequence '%s'.", src.Name, outName),
			},
		}
	end
end
