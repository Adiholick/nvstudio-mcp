-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_spring_dynamics (v4)
-- Second-Order Spring-Damper Physics Baker untuk gerakan sekunder organik
-- (overshoot, recoil, follow-through) pada sendi sekunder seperti Neck,
-- Waist, Wrist, atau ekor/jubah kustom.
--
-- Persamaan orde-2:
--   y + k1*y' + k2*y'' = x + k3*x'
--   k1 = damping / (pi * f)
--   k2 = 1 / ((2 * pi * f)^2)
--   k3 = response * damping / (2 * pi * f)
-- Menggunakan sub-stepping semi-implicit Euler stabil agar bebas ledakan/NaN.
-- ══════════════════════════════════════════════════════════════════════

local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))

local SpringDynamics = {}
local PI = math.pi

-- Simulasikan satu kanal skalar 1D pada sampel uniform
function SpringDynamics.simulateChannel(samples, dt, f, zeta, r)
	local freq = math.clamp(tonumber(f) or 2.8, 0.2, 20)
	local damp = math.clamp(tonumber(zeta) or 0.55, 0.1, 2.0)
	local resp = math.clamp(tonumber(r) or 0.5, -2.0, 4.0)

	local k1 = damp / (PI * freq)
	local k2 = 1 / ((2 * PI * freq) ^ 2)
	local k3 = (resp * damp) / (2 * PI * freq)

	local n = #samples
	if n == 0 then return {} end

	local out = table.create(n)
	local y = samples[1]
	local yd = 0
	local xp = samples[1]
	out[1] = y

	-- Batasi step numerik agar k2_stable selalu positif (jaminan bebas divergen/NaN)
	local maxSubDt = 0.004

	for i = 2, n do
		local x = samples[i]
		local xd = dt > 1e-6 and ((x - xp) / dt) or 0
		xp = x

		local subSteps = math.max(1, math.ceil(dt / maxSubDt))
		local h = dt / subSteps
		local k2Stable = math.max(k2, h * h * 0.5 + h * k1 * 0.5, h * k1)

		for _ = 1, subSteps do
			y += h * yd
			yd += h * (x + k3 * xd - y - k1 * yd) / k2Stable
		end

		if y ~= y then y = x; yd = 0 end -- guard NaN
		out[i] = y
	end

	return out
end

-- Bake dinamika pegas ke array KeyframeData pada sendi target
-- opts = { frequency = 2.8, damping = 0.55, response = 0.5, joints = { "Neck", "RightWrist", "LeftWrist" }, fps = 24 }
function SpringDynamics.bakeKeyframes(keyframes, opts)
	if #keyframes < 2 then return keyframes end
	table.sort(keyframes, function(a, b) return a.time < b.time end)

	local o = opts or {}
	local freq = tonumber(o.frequency) or 2.8
	local damp = tonumber(o.damping) or 0.55
	local resp = tonumber(o.response) or 0.5
	local fps = math.clamp(tonumber(o.fps) or 24, 12, 60)

	local targetJoints = {}
	if type(o.joints) == "table" and #o.joints > 0 then
		for _, j in ipairs(o.joints) do targetJoints[tostring(j)] = true end
	else
		targetJoints = { Neck = true, RightWrist = true, LeftWrist = true, Waist = true }
	end

	local totalDur = keyframes[#keyframes].time
	if totalDur <= 0.05 then return keyframes end

	local steps = math.clamp(math.floor(totalDur * fps), 4, 120)
	local dt = totalDur / steps

	-- Sampel semua sendi pada grid seragam
	local dense = {}
	local activeTarget = {}
	for s = 0, steps do
		local t = s * dt
		local sampled = Motion.sampleAtTime(keyframes, t)
		dense[s + 1] = { time = t, poses = sampled }
		for mName in pairs(sampled) do
			if targetJoints[mName] then activeTarget[mName] = true end
		end
	end

	-- Terapkan spring-damper per komponen (px, py, pz, rx, ry, rz) untuk setiap targetJoint
	for mName in pairs(activeTarget) do
		local cpx, cpy, cpz, crx, cry, crz = {}, {}, {}, {}, {}, {}
		for i = 1, #dense do
			local cf = dense[i].poses[mName] or CFrame.identity
			local rx, ry, rz = cf:ToEulerAnglesXYZ()
			cpx[i], cpy[i], cpz[i] = cf.Position.X, cf.Position.Y, cf.Position.Z
			crx[i], cry[i], crz[i] = rx, ry, rz
		end

		local opx = SpringDynamics.simulateChannel(cpx, dt, freq, damp, resp)
		local opy = SpringDynamics.simulateChannel(cpy, dt, freq, damp, resp)
		local opz = SpringDynamics.simulateChannel(cpz, dt, freq, damp, resp)
		local orx = SpringDynamics.simulateChannel(crx, dt, freq, damp, resp)
		local ory = SpringDynamics.simulateChannel(cry, dt, freq, damp, resp)
		local orz = SpringDynamics.simulateChannel(crz, dt, freq, damp, resp)

		for i = 1, #dense do
			dense[i].poses[mName] = CFrame.new(opx[i], opy[i], opz[i])
				* CFrame.fromEulerAnglesXYZ(orx[i], ory[i], orz[i])
		end
	end

	-- Pertahankan seluruh marker dari keyframe asli pada sampel terdekat
	for _, origKf in ipairs(keyframes) do
		if origKf.markers and #origKf.markers > 0 then
			local idx = math.clamp(math.floor(origKf.time / dt + 0.5) + 1, 1, #dense)
			dense[idx].markers = dense[idx].markers or {}
			for _, m in ipairs(origKf.markers) do
				table.insert(dense[idx].markers, m)
			end
		end
	end

	for _, d in ipairs(dense) do
		d.ease = "CubicV2"
		d.dir = "InOut"
	end

	return dense
end

return SpringDynamics
