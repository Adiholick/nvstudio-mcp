-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: preview_vfx (v2)
-- Memicu pratinjau efek visual secara akurat di Viewport Studio:
--   - Menghormati Attribute EmitCount & EmitDelay pada ParticleEmitter
--   - Menyalakan Beam/Trail/Light sementara selama `duration`, lalu
--     mengembalikannya ke state semula secara otomatis.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")

return function(targetInstance, data, ctx, targetPath)
	if not targetInstance then
		return { status = "error", error = "Target VFX untuk preview_vfx tidak ditemukan: " .. tostring(targetPath) }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local defaultEmit = tonumber(payload.emit_count) or 20
	local duration = math.clamp(tonumber(payload.duration) or tonumber(targetInstance:GetAttribute("NV_Duration")) or 0.8, 0.05, 5.0)
	local restoreAfter = payload.restore_after ~= false

	local emitted = 0
	local activated = {}

	local function trigger(inst)
		if inst:IsA("ParticleEmitter") then
			local count = tonumber(inst:GetAttribute("EmitCount"))
			local delaySec = tonumber(inst:GetAttribute("EmitDelay")) or 0
			local emitDur = tonumber(inst:GetAttribute("EmitDuration"))
			if count and count > 0 then
				emitted += 1
				if delaySec > 0 then
					task.delay(delaySec, function()
						if inst.Parent then pcall(function() inst:Emit(count) end) end
					end)
				else
					pcall(function() inst:Emit(count) end)
				end
			elseif not inst.Enabled then
				if emitDur and emitDur > 0 then
					table.insert(activated, { inst = inst, prev = false, dur = emitDur })
					inst.Enabled = true
				else
					emitted += 1
					pcall(function() inst:Emit(defaultEmit) end)
				end
			end
		elseif inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("Light") then
			local prev = inst.Enabled
			local d = tonumber(inst:GetAttribute("EmitDuration")) or duration
			inst.Enabled = true
			table.insert(activated, { inst = inst, prev = prev, dur = d })
		elseif inst:IsA("Sound") and inst.SoundId ~= "" and payload.play_sound ~= false then
			pcall(function() inst:Play() end)
		end
	end

	trigger(targetInstance)
	for _, d in ipairs(targetInstance:GetDescendants()) do trigger(d) end

	if restoreAfter and #activated > 0 then
		for _, item in ipairs(activated) do
			task.delay(item.dur, function()
				if item.inst and item.inst.Parent then
					pcall(function() item.inst.Enabled = item.prev end)
				end
			end)
		end
	end

	return {
		status = "success",
		result = {
			target = targetInstance:GetFullName(),
			emittersBurst = emitted,
			timedNodesActivated = #activated,
			duration = duration,
			message = string.format("Preview VFX '%s' dipicu (%d burst emitter, %d beam/light aktif selama %.2fs).",
				targetInstance.Name, emitted, #activated, duration),
		},
	}
end
