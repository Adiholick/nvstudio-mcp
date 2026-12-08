-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_motion_layers (v3)
-- Lapisan prosedural & analisis kualitas animasi:
--   - Mirror bilateral (kidal / kebalikan kiri-kanan)
--   - Foot planting (mengunci kaki tumpuan via FK + LimbIK saat Root bergerak)
--   - Overlap / follow-through (tunda sendi sekunder)
--   - Additive breathing (lapisan pernapasan halus)
--   - Quality report terukur (pelanggaran ROM, foot sliding, ground penetration,
--     root bob, kecepatan sudut maksimum, dan saran perbaikan)
-- ══════════════════════════════════════════════════════════════════════

local FK = require(script.Parent:WaitForChild("nv_fk"))
local JointLimits = require(script.Parent:WaitForChild("nv_joint_limits"))
local Curves = require(script.Parent:WaitForChild("nv_curves"))

local Layers = {}

local MIRROR_MAP = {
	LeftShoulder = "RightShoulder", RightShoulder = "LeftShoulder",
	LeftElbow    = "RightElbow",    RightElbow    = "LeftElbow",
	LeftWrist    = "RightWrist",    RightWrist    = "LeftWrist",
	LeftHip      = "RightHip",      RightHip      = "LeftHip",
	LeftKnee     = "RightKnee",     RightKnee     = "LeftKnee",
	LeftAnkle    = "RightAnkle",    RightAnkle    = "LeftAnkle",
	["Left Shoulder"]  = "Right Shoulder", ["Right Shoulder"] = "Left Shoulder",
	["Left Hip"]       = "Right Hip",      ["Right Hip"]      = "Left Hip",
}

local function mirrorDeltaCFrame(cf)
	local rx, ry, rz = cf:ToEulerAnglesXYZ()
	local p = cf.Position
	-- Cermin sepanjang bidang YZ: balik X posisi, balik Yaw (Y) dan Roll (Z)
	return CFrame.new(-p.X, p.Y, p.Z) * CFrame.fromEulerAnglesXYZ(rx, -ry, -rz)
end

-- ── 1. Mirror bilateral ───────────────────────────────────────────────────────
function Layers.mirrorKeyframes(keyframes)
	for _, kf in ipairs(keyframes) do
		local mirrored = {}
		for mName, cf in pairs(kf.poses) do
			local targetName = MIRROR_MAP[mName] or mName
			mirrored[targetName] = mirrorDeltaCFrame(cf)
		end
		kf.poses = mirrored
	end
	return keyframes
end

-- ── 2. Foot Planting (R15) ────────────────────────────────────────────────────
-- Mengunci posisi kaki pada frame 0 untuk setiap keyframe yang memiliki Root offset
-- signifikan agar kaki tumpuan tidak meluncur atau amblas ke tanah.
function Layers.applyFootPlanting(rigInfo, keyframes)
	if not rigInfo.isR15 or #keyframes == 0 then return keyframes end

	local rootCF = rigInfo.rootPart.CFrame
	local fk0 = FK.evaluate(rigInfo, keyframes[1].poses, rootCF)
	local anchorLeft = fk0.parts["LeftFoot"] and fk0.parts["LeftFoot"].Position
	local anchorRight = fk0.parts["RightFoot"] and fk0.parts["RightFoot"].Position
	if not anchorLeft or not anchorRight then return keyframes end

	local lAnkle = rigInfo.motors["LeftAnkle"]
	local rAnkle = rigInfo.motors["RightAnkle"]
	-- Hitung posisi target di titik ankle (tip solver adalah LeftAnkle/RightAnkle)
	local lGoal = lAnkle and fk0.joints["LeftAnkle"] and fk0.joints["LeftAnkle"].Position or anchorLeft
	local rGoal = rAnkle and fk0.joints["RightAnkle"] and fk0.joints["RightAnkle"].Position or anchorRight

	for i = 2, #keyframes do
		local kf = keyframes[i]
		if kf.plant_feet ~= false then
			local fkCur = FK.evaluate(rigInfo, kf.poses, rootCF)
			local curL = fkCur.joints["LeftAnkle"] and fkCur.joints["LeftAnkle"].Position
			local curR = fkCur.joints["RightAnkle"] and fkCur.joints["RightAnkle"].Position

			if curL and (curL - lGoal).Magnitude > 0.02 then
				local solvedL = FK.solveLimbDelta(rigInfo, kf.poses, "LeftLeg", lGoal, nil, 98)
				if solvedL then
					for mName, cf in pairs(solvedL) do kf.poses[mName] = cf end
				end
			end
			if curR and (curR - rGoal).Magnitude > 0.02 then
				local solvedR = FK.solveLimbDelta(rigInfo, kf.poses, "RightLeg", rGoal, nil, 98)
				if solvedR then
					for mName, cf in pairs(solvedR) do kf.poses[mName] = cf end
				end
			end
		end
	end

	return keyframes
end

-- ── 3. Overlap / Follow-through pada sendi sekunder ──────────────────────────
local SECONDARY_JOINTS = { RightWrist = true, LeftWrist = true, Neck = true }

function Layers.applyOverlap(keyframes, lagFraction)
	local lag = math.clamp(tonumber(lagFraction) or 0.06, 0, 0.25)
	if lag <= 0 or #keyframes < 3 then return keyframes end

	local totalDur = keyframes[#keyframes].time
	if totalDur <= 1e-4 then return keyframes end
	local shiftSec = totalDur * lag

	-- Snapshot pose awal sebelum digeser
	local snap = {}
	for i, kf in ipairs(keyframes) do
		local copy = {}
		for mName, cf in pairs(kf.poses) do copy[mName] = cf end
		snap[i] = { time = kf.time, poses = copy }
	end

	local function sampleJointAt(jointName, t)
		if t <= snap[1].time then return snap[1].poses[jointName] end
		if t >= snap[#snap].time then return snap[#snap].poses[jointName] end
		for i = 1, #snap - 1 do
			if t >= snap[i].time and t <= snap[i + 1].time then
				local a = snap[i].poses[jointName]
				local b = snap[i + 1].poses[jointName]
				if not a and not b then return nil end
				local dur = snap[i + 1].time - snap[i].time
				local alpha = dur > 1e-5 and (t - snap[i].time) / dur or 0
				return Curves.slerp(a or CFrame.identity, b or CFrame.identity, alpha)
			end
		end
		return nil
	end

	for i = 2, #keyframes - 1 do
		local kf = keyframes[i]
		local tLagged = math.max(0, kf.time - shiftSec)
		for jName in pairs(SECONDARY_JOINTS) do
			if kf.poses[jName] then
				local lagged = sampleJointAt(jName, tLagged)
				if lagged then kf.poses[jName] = lagged end
			end
		end
	end
	return keyframes
end

-- ── 4. Additive Breathing ─────────────────────────────────────────────────────
function Layers.applyBreathing(rigInfo, keyframes, amplitude)
	local amp = tonumber(amplitude) or 1.0
	if amp <= 0 or #keyframes < 2 then return keyframes end
	local totalDur = keyframes[#keyframes].time
	if totalDur <= 1e-4 then return keyframes end

	for _, kf in ipairs(keyframes) do
		local b = math.sin((kf.time / totalDur) * math.pi * 2) * amp
		if rigInfo.isR15 then
			kf.poses["Waist"] = (kf.poses["Waist"] or CFrame.identity)
				* CFrame.fromEulerAnglesXYZ(math.rad(-b * 1.4), 0, 0)
			kf.poses["Neck"] = (kf.poses["Neck"] or CFrame.identity)
				* CFrame.fromEulerAnglesXYZ(math.rad(b * 1.0), 0, 0)
		else
			kf.poses["Neck"] = (kf.poses["Neck"] or CFrame.identity)
				* CFrame.fromEulerAnglesXYZ(math.rad(b * 1.2), 0, 0)
		end
	end
	return keyframes
end

-- ── 5. ROM Enforcement pada seluruh keyframe ─────────────────────────────────
function Layers.enforceLimits(rigInfo, keyframes, limitsMode)
	local allViolations = {}
	for _, kf in ipairs(keyframes) do
		for mName, cf in pairs(kf.poses) do
			local clamped, violations = JointLimits.enforce(mName, cf, rigInfo.rigType, limitsMode, kf.time)
			kf.poses[mName] = clamped
			for _, v in ipairs(violations) do
				table.insert(allViolations, v)
			end
		end
	end
	return allViolations
end

-- ── 6. Quality Report Terukur ─────────────────────────────────────────────────
local function angleBetweenCFramesDeg(cfA, cfB)
	local diff = cfA.Rotation:Inverse() * cfB.Rotation
	local trace = diff.XVector.X + diff.YVector.Y + diff.ZVector.Z
	return math.deg(math.acos(math.clamp((trace - 1) * 0.5, -1, 1)))
end

function Layers.analyzeQuality(rigInfo, keyframes, romViolations, plantFeet)
	local rootCF = rigInfo.rootPart.CFrame
	local footSliding = {}
	local groundPenetration = {}
	local maxAngVel = {}
	local warnings = {}

	if #keyframes == 0 then
		return {
			romViolations = romViolations or {},
			footSliding = footSliding,
			groundPenetration = groundPenetration,
			rootBob = 0,
			maxAngularVelocityDegPerSec = maxAngVel,
			warnings = { "Tidak ada keyframe" },
		}
	end

	local fkRest = FK.evaluate(rigInfo, {}, rootCF)
	local restContacts = FK.getFootContactPoints(rigInfo, fkRest)
	local groundY = math.huge
	for _, pos in pairs(restContacts) do
		if pos.Y < groundY then groundY = pos.Y end
	end
	if groundY == math.huge then groundY = rootCF.Position.Y - 3 end

	local fk0 = FK.evaluate(rigInfo, keyframes[1].poses, rootCF)
	local startFeet = FK.getFootContactPoints(rigInfo, fk0)

	local minRootY, maxRootY = math.huge, -math.huge
	local rootMotor = rigInfo.isR15 and "Root" or "RootJoint"

	for i, kf in ipairs(keyframes) do
		local fk = FK.evaluate(rigInfo, kf.poses, rootCF)
		local rootDelta = kf.poses[rootMotor]
		local ry = rootDelta and rootDelta.Position.Y or 0
		if ry < minRootY then minRootY = ry end
		if ry > maxRootY then maxRootY = ry end

		local contacts = FK.getFootContactPoints(rigInfo, fk)
		for footName, pos in pairs(contacts) do
			if startFeet[footName] then
				local dx = pos.X - startFeet[footName].X
				local dz = pos.Z - startFeet[footName].Z
				local horiz = math.sqrt(dx * dx + dz * dz)
				footSliding[footName] = math.max(footSliding[footName] or 0, math.floor(horiz * 1000 + 0.5) / 1000)
			end
			local pen = groundY - pos.Y
			if pen > 0.08 then
				table.insert(groundPenetration, {
					foot = footName,
					time = math.floor(kf.time * 1000 + 0.5) / 1000,
					depthStuds = math.floor(pen * 1000 + 0.5) / 1000,
				})
			end
		end

		if i > 1 then
			local prev = keyframes[i - 1]
			local dt = kf.time - prev.time
			if dt > 1e-4 then
				for mName, cfB in pairs(kf.poses) do
					local cfA = prev.poses[mName] or CFrame.identity
					local vel = angleBetweenCFramesDeg(cfA, cfB) / dt
					if vel > (maxAngVel[mName] or 0) then
						maxAngVel[mName] = math.floor(vel + 0.5)
					end
				end
			end
		end
	end

	local rootBob = (minRootY < maxRootY) and (math.floor((maxRootY - minRootY) * 1000 + 0.5) / 1000) or 0

	if #(romViolations or {}) > 0 then
		table.insert(warnings, string.format("%d pelanggaran batas sendi (ROM) terdeteksi", #romViolations))
	end
	if plantFeet then
		for footName, slide in pairs(footSliding) do
			if slide > 0.12 then
				table.insert(warnings, string.format("%s bergeser %.2f stud (> 0.12); cek posisi Root/IK kaki", footName, slide))
			end
		end
	end
	if #groundPenetration > 0 then
		table.insert(warnings, string.format("Kaki menembus lantai pada %d keyframe (maks %.2f stud)", #groundPenetration, groundPenetration[1].depthStuds))
	end
	for mName, vel in pairs(maxAngVel) do
		if vel > 1400 then
			table.insert(warnings, string.format("Sendi %s bergerak sangat cepat (%d deg/s); pertimbangkan menambah durasi", mName, vel))
		end
	end

	return {
		romViolations = romViolations or {},
		footSliding = footSliding,
		groundPenetration = groundPenetration,
		rootBob = rootBob,
		maxAngularVelocityDegPerSec = maxAngVel,
		warnings = warnings,
	}
end

return Layers
