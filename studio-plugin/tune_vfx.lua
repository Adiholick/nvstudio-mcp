-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: tune_vfx (v2)
-- Mengatur ulang seluruh VFX yang sudah ada di Studio tanpa membongkar ulang:
--   hue_shift_deg, palette (primary/secondary), scale, intensity, time_scale, enabled.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")

local function toColor3(c)
	if type(c) ~= "table" then return nil end
	local r, g, b = tonumber(c[1]) or 1, tonumber(c[2]) or 1, tonumber(c[3]) or 1
	if r > 1 or g > 1 or b > 1 then return Color3.fromRGB(r, g, b) end
	return Color3.new(r, g, b)
end

local function shiftColorHue(c, degShift)
	local h, s, v = c:ToHSV()
	h = (h + (degShift / 360)) % 1
	return Color3.fromHSV(h, s, v)
end

local function scaleNumSeq(ns, factor)
	local kps = {}
	for _, kp in ipairs(ns.Keypoints) do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * factor, kp.Envelope * factor))
	end
	return NumberSequence.new(kps)
end

local function recolorSeq(cs, hueShift, palPrimary, palSecondary)
	local kps = {}
	for _, kp in ipairs(cs.Keypoints) do
		local c = kp.Value
		if palPrimary then
			local _, _, v = c:ToHSV()
			local target = palSecondary and palPrimary:Lerp(palSecondary, kp.Time) or palPrimary
			local th, ts = target:ToHSV()
			c = Color3.fromHSV(th, ts, math.clamp(v, 0.25, 1))
		end
		if hueShift and hueShift ~= 0 then
			c = shiftColorHue(c, hueShift)
		end
		table.insert(kps, ColorSequenceKeypoint.new(kp.Time, c))
	end
	return ColorSequence.new(kps)
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target VFX untuk tune_vfx tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	local ok, err = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Format payload tune_vfx tidak valid: " .. tostring(err) }
	end

	local hueShift = tonumber(payload.hue_shift_deg) or 0
	local palPrimary = type(payload.palette) == "table" and toColor3(payload.palette.primary) or nil
	local palSecondary = type(payload.palette) == "table" and toColor3(payload.palette.secondary) or nil
	local scale = tonumber(payload.scale)
	local intensity = tonumber(payload.intensity)
	local timeScale = tonumber(payload.time_scale)
	local enabled = payload.enabled

	local tunedCount = 0

	local function tune(inst)
		local touched = false
		if inst:IsA("ParticleEmitter") then
			if hueShift ~= 0 or palPrimary then
				inst.Color = recolorSeq(inst.Color, hueShift, palPrimary, palSecondary)
				touched = true
			end
			if scale and scale ~= 1 then
				inst.Size = scaleNumSeq(inst.Size, scale)
				inst.Speed = NumberRange.new(inst.Speed.Min * scale, inst.Speed.Max * scale)
				inst.Acceleration = inst.Acceleration * scale
				touched = true
			end
			if intensity and intensity ~= 1 then
				inst.Rate = inst.Rate * intensity
				inst.Brightness = inst.Brightness * intensity
				local ec = tonumber(inst:GetAttribute("EmitCount"))
				if ec then inst:SetAttribute("EmitCount", math.max(1, math.floor(ec * intensity + 0.5))) end
				touched = true
			end
			if timeScale and timeScale > 0 then
				inst.TimeScale = timeScale
				touched = true
			end
			if enabled ~= nil then inst.Enabled = enabled == true; touched = true end

		elseif inst:IsA("Beam") or inst:IsA("Trail") then
			if hueShift ~= 0 or palPrimary then
				inst.Color = recolorSeq(inst.Color, hueShift, palPrimary, palSecondary)
				touched = true
			end
			if scale and scale ~= 1 and inst:IsA("Beam") then
				inst.Width0 *= scale
				inst.Width1 *= scale
				inst.CurveSize0 *= scale
				inst.CurveSize1 *= scale
				touched = true
			end
			if intensity and intensity ~= 1 then
				inst.Brightness *= intensity
				touched = true
			end
			if enabled ~= nil then inst.Enabled = enabled == true; touched = true end

		elseif inst:IsA("Attachment") then
			if scale and scale ~= 1 then
				inst.Position = inst.Position * scale
				touched = true
			end

		elseif inst:IsA("Light") then
			if palPrimary then inst.Color = palPrimary; touched = true
			elseif hueShift ~= 0 then inst.Color = shiftColorHue(inst.Color, hueShift); touched = true end
			if scale and scale ~= 1 then inst.Range *= scale; touched = true end
			if intensity and intensity ~= 1 then inst.Brightness *= intensity; touched = true end
			if enabled ~= nil then inst.Enabled = enabled == true; touched = true end

		elseif inst:IsA("BasePart") then
			if inst.Transparency < 1 then
				if palPrimary then inst.Color = palPrimary; touched = true
				elseif hueShift ~= 0 then inst.Color = shiftColorHue(inst.Color, hueShift); touched = true end
			end
			if scale and scale ~= 1 then
				inst.Size = inst.Size * scale
				touched = true
			end
		end

		if touched then tunedCount += 1 end
	end

	tune(targetInstance)
	for _, desc in ipairs(targetInstance:GetDescendants()) do
		pcall(tune, desc)
	end

	return {
		status = "success",
		result = {
			target = targetInstance:GetFullName(),
			tunedNodes = tunedCount,
			message = string.format("Berhasil men-tune %d node VFX pada '%s'.", tunedCount, targetInstance:GetFullName()),
		},
	}
end
