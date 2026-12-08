-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_fabrik_ik (v4)
-- Solver Multi-Bone FABRIK (Forward And Backward Reaching Inverse Kinematics)
-- untuk rantai N-tulang (misal: Waist -> RightShoulder -> RightElbow -> RightWrist,
-- atau rantai sampai ujung senjata WeaponGrip + tipOffset).
-- Menghasilkan delta Motor6D.Transform (C0 rig tetap utuh!).
-- ══════════════════════════════════════════════════════════════════════

local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))
local FK = require(script.Parent:WaitForChild("nv_fk"))
local JointLimits = require(script.Parent:WaitForChild("nv_joint_limits"))

local FABRIK = {}
local EPSILON = 1e-5

-- Rantai preset untuk Full-Body Reach & Arm/Leg
FABRIK.CHAINS_R15 = {
	RightArmFull = { "Waist", "RightShoulder", "RightElbow" },
	LeftArmFull  = { "Waist", "LeftShoulder", "LeftElbow" },
	RightArm     = { "RightShoulder", "RightElbow" },
	LeftArm      = { "LeftShoulder", "LeftElbow" },
	RightLeg     = { "RightHip", "RightKnee" },
	LeftLeg      = { "LeftHip", "LeftKnee" },
}

-- Selesaikan rantai FABRIK murni pada array titik 3D `points` (indeks 1 = root terkunci, indeks N = ujung)
function FABRIK.solvePositions(points, goal, maxIter, tolerance)
	local n = #points
	if n < 2 then return points, 0 end

	local lengths = table.create(n - 1)
	local totalLen = 0
	for i = 1, n - 1 do
		local d = (points[i + 1] - points[i]).Magnitude
		lengths[i] = d
		totalLen += d
	end

	local root = points[1]
	local solved = table.clone(points)
	local distToGoal = (goal - root).Magnitude

	if distToGoal >= totalLen - EPSILON then
		-- Target di luar jangkauan: rentangkan lurus menuju goal
		local dir = distToGoal > EPSILON and (goal - root).Unit or Vector3.new(0, -1, 0)
		for i = 1, n - 1 do
			solved[i + 1] = solved[i] + dir * lengths[i]
		end
		return solved, math.max(0, distToGoal - totalLen)
	end

	local tol = tolerance or 0.01
	local iters = maxIter or 15
	for _ = 1, iters do
		if (solved[n] - goal).Magnitude <= tol then break end

		-- Backward reaching: tarik dari ujung ke goal
		solved[n] = goal
		for i = n - 1, 1, -1 do
			local seg = solved[i] - solved[i + 1]
			local dir = seg.Magnitude > EPSILON and seg.Unit or Vector3.new(0, 1, 0)
			solved[i] = solved[i + 1] + dir * lengths[i]
		end

		-- Forward reaching: kunci kembali root ke posisi awal
		solved[1] = root
		for i = 1, n - 1 do
			local seg = solved[i + 1] - solved[i]
			local dir = seg.Magnitude > EPSILON and seg.Unit or Vector3.new(0, -1, 0)
			solved[i + 1] = solved[i] + dir * lengths[i]
		end
	end

	return solved, (solved[n] - goal).Magnitude
end

-- Selesaikan rantai Motor6D menuju `goalWorld` (opsional `tipOffsetLocal` di ruang Part1 motor terakhir, mis. ujung senjata)
function FABRIK.solveChainDelta(rigInfo, currentTransforms, motorNames, goalWorld, options)
	local opts = options or {}
	local tf = {}
	for k, v in pairs(currentTransforms or {}) do tf[k] = v end

	local motors = {}
	for _, name in ipairs(motorNames) do
		local m = rigInfo.motors[name]
		if not m then
			return nil, "Motor '" .. tostring(name) .. "' tidak ditemukan di rig."
		end
		table.insert(motors, m)
	end
	if #motors == 0 then return nil, "Daftar motor rantai kosong." end

	local rootCF = rigInfo.rootPart.CFrame
	local fkInit = FK.evaluate(rigInfo, tf, rootCF)

	-- Kumpulkan titik joint [p1, p2, ..., pN, tip]
	local points = {}
	for _, m in ipairs(motors) do
		local jCF = fkInit.joints[m.Name]
		if not jCF then return nil, "Joint FK tidak ditemukan: " .. m.Name end
		table.insert(points, jCF.Position)
	end

	-- Titik ujung (end-effector): bisa berupa child motor (Wrist/Ankle) atau offset ujung senjata
	local lastMotor = motors[#motors]
	local lastPartCF = fkInit.parts[lastMotor.Part1.Name]
	local tipOffsetLocal = opts.tip_offset_local -- Vector3 di ruang lokal Part1 motor terakhir
	local tipWorldPos
	if typeof(tipOffsetLocal) == "Vector3" then
		tipWorldPos = (lastPartCF * CFrame.new(tipOffsetLocal)).Position
	else
		local childList = rigInfo.childMotors[lastMotor.Part1.Name]
		if childList and childList[1] and fkInit.joints[childList[1].Name] then
			tipWorldPos = fkInit.joints[childList[1].Name].Position
		else
			tipWorldPos = (lastPartCF * CFrame.new(0, -lastMotor.Part1.Size.Y * 0.5, 0)).Position
		end
	end
	table.insert(points, tipWorldPos)

	-- Jalankan solver FABRIK pada posisi dunia
	local solvedPts, residual = FABRIK.solvePositions(points, goalWorld, tonumber(opts.iterations) or 16, 0.01)

	-- Konversi segmen terpecahkan kembali menjadi delta Motor6D.Transform berurutan dari pangkal ke ujung
	local limitsMode = tostring(opts.limits_mode or "clamp")
	local solvedDeltas = {}
	local violations = {}

	for i, m in ipairs(motors) do
		local fkNow = FK.evaluate(rigInfo, tf, rootCF)
		local p0CF = fkNow.parts[m.Part0.Name]
		local c0, c1 = Kinematics.getRestC0C1(m, rigInfo.rigType)
		local jointWorld = p0CF * c0
		local curDelta = tf[m.Name] or CFrame.identity

		-- Arah segmen saat ini (dalam ruang lokal joint setelah curDelta)
		local curNextPos
		if i < #motors then
			curNextPos = fkNow.joints[motors[i + 1].Name].Position
		elseif typeof(tipOffsetLocal) == "Vector3" then
			curNextPos = (fkNow.parts[m.Part1.Name] * CFrame.new(tipOffsetLocal)).Position
		else
			local childList = rigInfo.childMotors[m.Part1.Name]
			if childList and childList[1] and fkNow.joints[childList[1].Name] then
				curNextPos = fkNow.joints[childList[1].Name].Position
			else
				curNextPos = (fkNow.parts[m.Part1.Name] * CFrame.new(0, -m.Part1.Size.Y * 0.5, 0)).Position
			end
		end

		local curVecWorld = curNextPos - jointWorld.Position
		local targetVecWorld = solvedPts[i + 1] - jointWorld.Position
		if curVecWorld.Magnitude > EPSILON and targetVecWorld.Magnitude > EPSILON then
			local curLocal = jointWorld:VectorToObjectSpace(curVecWorld)
			local targetLocal = jointWorld:VectorToObjectSpace(targetVecWorld)
			local stepRot = Kinematics.rotationBetween(curLocal, targetLocal)
			local newDelta = CFrame.new(curDelta.Position) * stepRot * curDelta.Rotation
			local clamped, vs = JointLimits.enforce(m.Name, newDelta, rigInfo.rigType, limitsMode, 0)
			tf[m.Name] = clamped
			solvedDeltas[m.Name] = clamped
			for _, v in ipairs(vs) do table.insert(violations, v) end
		end
	end

	-- Hitung error aktual setelah ROM clamp
	local fkFinal = FK.evaluate(rigInfo, tf, rootCF)
	local finalTip
	if typeof(tipOffsetLocal) == "Vector3" then
		finalTip = (fkFinal.parts[lastMotor.Part1.Name] * CFrame.new(tipOffsetLocal)).Position
	else
		local childList = rigInfo.childMotors[lastMotor.Part1.Name]
		if childList and childList[1] and fkFinal.joints[childList[1].Name] then
			finalTip = fkFinal.joints[childList[1].Name].Position
		else
			finalTip = (fkFinal.parts[lastMotor.Part1.Name] * CFrame.new(0, -lastMotor.Part1.Size.Y * 0.5, 0)).Position
		end
	end
	local actualErr = (finalTip - goalWorld).Magnitude

	return solvedDeltas, {
		chain = motorNames,
		residualStuds = math.floor(actualErr * 1000 + 0.5) / 1000,
		rawFabrikResidual = math.floor(residual * 1000 + 0.5) / 1000,
		reachable = actualErr < 0.15,
		romViolations = violations,
	}
end

return FABRIK
