-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: lint_vfx (v2)
-- Memeriksa kualitas, validitas struktur, dan estimasi budget performa VFX.
-- ══════════════════════════════════════════════════════════════════════

local function inspectTree(root)
	local issues = {}
	local warnings = {}
	local stats = { emitters = 0, beams = 0, trails = 0, lights = 0, shadowLights = 0, sounds = 0, parts = 0 }
	local textures = {}
	local peakContinuous = 0
	local peakBurst = 0

	local function check(inst)
		if inst:IsA("ParticleEmitter") then
			stats.emitters += 1
			if inst.Texture ~= "" then textures[inst.Texture] = true end
			local p = inst.Parent
			if not (p and (p:IsA("BasePart") or p:IsA("Attachment"))) then
				table.insert(issues, string.format("ParticleEmitter '%s' berada di dalam %s (bukan BasePart/Attachment) sehingga tidak akan memancar.",
					inst:GetFullName(), p and p.ClassName or "nil"))
			end
			if inst.Enabled then
				peakContinuous += inst.Rate * inst.Lifetime.Max
			end
			local emitAttr = tonumber(inst:GetAttribute("EmitCount"))
			if emitAttr and emitAttr > 0 then
				peakBurst += emitAttr
			end
			if inst.Rate > 300 and inst.Enabled then
				table.insert(warnings, string.format("ParticleEmitter '%s' memiliki Rate tinggi (%.0f/s).", inst.Name, inst.Rate))
			end
			if inst.Brightness > 50 then
				table.insert(warnings, string.format("ParticleEmitter '%s' memiliki Brightness ekstrem (%.1f).", inst.Name, inst.Brightness))
			end
		elseif inst:IsA("Beam") then
			stats.beams += 1
			if inst.Texture ~= "" then textures[inst.Texture] = true end
			if not (inst.Attachment0 and inst.Attachment0:IsA("Attachment")) then
				table.insert(issues, string.format("Beam '%s' tidak memiliki Attachment0 yang valid.", inst:GetFullName()))
			end
			if not (inst.Attachment1 and inst.Attachment1:IsA("Attachment")) then
				table.insert(issues, string.format("Beam '%s' tidak memiliki Attachment1 yang valid.", inst:GetFullName()))
			end
			if inst.Brightness > 5000 then
				table.insert(warnings, string.format("Beam '%s' memiliki Brightness sangat tinggi (%.0f).", inst.Name, inst.Brightness))
			end
		elseif inst:IsA("Trail") then
			stats.trails += 1
			if inst.Texture ~= "" then textures[inst.Texture] = true end
			if not (inst.Attachment0 and inst.Attachment0:IsA("Attachment")) or not (inst.Attachment1 and inst.Attachment1:IsA("Attachment")) then
				table.insert(issues, string.format("Trail '%s' kekurangan Attachment0 atau Attachment1.", inst:GetFullName()))
			end
		elseif inst:IsA("Light") then
			stats.lights += 1
			if inst.Shadows then stats.shadowLights += 1 end
			if inst.Brightness > 40 then
				table.insert(warnings, string.format("Light '%s' memiliki Brightness ekstrem (%.1f).", inst.Name, inst.Brightness))
			end
		elseif inst:IsA("Sound") then
			stats.sounds += 1
			if inst.SoundId == "" then
				table.insert(warnings, string.format("Sound '%s' belum diisi SoundId.", inst.Name))
			end
		elseif inst:IsA("BasePart") then
			stats.parts += 1
			if inst.CanCollide then
				table.insert(warnings, string.format("Part VFX '%s' memiliki CanCollide=true (sebaiknya false).", inst.Name))
			end
		end
	end

	check(root)
	for _, d in ipairs(root:GetDescendants()) do check(d) end

	local uniqueTextures = 0
	for _ in pairs(textures) do uniqueTextures += 1 end
	local peakParticles = math.floor(peakContinuous + peakBurst + 0.5)

	if stats.shadowLights > 2 then
		table.insert(warnings, string.format("Terdapat %d Light dengan Shadows=true (mahal untuk GPU mobile; maksimal disarankan 1-2).", stats.shadowLights))
	end
	if peakParticles > 400 then
		table.insert(warnings, string.format("Estimasi puncak partikel aktif tinggi (%d > 400); pertimbangkan menurunkan Rate/EmitCount.", peakParticles))
	end
	if uniqueTextures > 12 then
		table.insert(warnings, string.format("Terlalu banyak tekstur unik (%d); pertimbangkan konsolidasi tekstur.", uniqueTextures))
	end

	local score = math.clamp(100 - #issues * 20 - #warnings * 6, 0, 100)
	return {
		target = root:GetFullName(),
		score = score,
		peakParticles = peakParticles,
		peakContinuous = math.floor(peakContinuous + 0.5),
		peakBurst = math.floor(peakBurst + 0.5),
		uniqueTextures = uniqueTextures,
		stats = stats,
		issues = issues,
		warnings = warnings,
	}
end

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target VFX untuk lint_vfx tidak ditemukan: " .. tostring(targetPath) }
	end
	return { status = "success", result = inspectTree(targetInstance) }
end
