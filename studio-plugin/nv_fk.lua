-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_fk (v3)
-- Evaluator Forward Kinematics (FK) murni tanpa memutasi rig di Studio,
-- plus solver LimbIK & LookAt berbasis delta Motor6D.Transform.
-- ══════════════════════════════════════════════════════════════════════

local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))

local FK = {}
local EPSILON = 1e-6

-- ── 1. Evaluasi FK Murni (Pure Math) ──────────────────────────────────────────
-- Menghitung CFrame world setiap part dan joint dari tabel `transforms`
-- ({ [motorName] = CFrame delta Transform }) tanpa mengubah Instance di Studio.
function FK.evaluate(rigInfo, transforms, rootWorldCF)
	local tf = transforms or {}
	local rootCF = rootWorldCF or rigInfo.rootPart.CFrame
	local partsWorld = { [rigInfo.rootPart.Name] = rootCF }
	local jointsWorld = {}

	for _, motor in ipairs(rigInfo.motorList) do
		local p0CF = partsWorld[motor.Part0.Name]
		if p0CF then
			local restC0, restC1 = Kinematics.getRestC0C1(motor, rigInfo.rigType)
			local delta = tf[motor.Name] or CFrame.identity
			local jointCF = p0CF * restC0
			local p1CF = jointCF * delta * restC1:Inverse()
			jointsWorld[motor.Name] = jointCF
			partsWorld[motor.Part1.Name] = p1CF
		end
	end

	return {
		parts = partsWorld,
		joints = jointsWorld,
	}
end

-- ── 2. Hitung posisi kaki terendah (untuk grounding & foot-sliding) ───────────
function FK.getFootContactPoints(rigInfo, fkState)
	local out = {}
	local footNames = rigInfo.isR15 and { "LeftFoot", "RightFoot" } or { "Left Leg", "Right Leg" }
	for _, name in ipairs(footNames) do
		local cf = fkState.parts[name]
		local part = rigInfo.parts[name]
		if cf and part then
			local bottom = (cf * CFrame.new(0, -part.Size.Y * 0.5, 0)).Position
			out[name] = bottom
		end
	end
	return out
end

-- ── 3. Helper: rotasi twist di sekitar sumbu agar vektor A sejajar vektor B ──
local function twistAroundAxis(axisUnit, fromVec, toVec)
	local f = fromVec - axisUnit * fromVec:Dot(axisUnit)
	local t = toVec - axisUnit * toVec:Dot(axisUnit)
	if f.Magnitude < EPSILON or t.Magnitude < EPSILON then
		return 0
	end
	f = f.Unit
	t = t.Unit
	local sinA = axisUnit:Dot(f:Cross(t))
	local cosA = math.clamp(f:Dot(t), -1, 1)
	return math.atan2(sinA, cosA)
end

-- ── 4. Analytical 2-Link LimbIK → Delta Motor6D.Transform ────────────────────
local LIMB_CHAINS_R15 = {
	LeftArm  = { upper = "LeftShoulder",  lower = "LeftElbow", endMotor = "LeftWrist",  poleLocal = Vector3.new(-0.4, -0.2, 1.5) },
	RightArm = { upper = "RightShoulder", lower = "RightElbow", endMotor = "RightWrist", poleLocal = Vector3.new(0.4, -0.2, 1.5) },
	LeftLeg  = { upper = "LeftHip",       lower = "LeftKnee",  endMotor = "LeftAnkle",  poleLocal = Vector3.new(0, 0, -2.0) },
	RightLeg = { upper = "RightHip",      lower = "RightKnee", endMotor = "RightAnkle", poleLocal = Vector3.new(0, 0, -2.0) },
}

local LIMB_CHAINS_R6 = {
	LeftArm  = { upper = "Left Shoulder",  poleLocal = Vector3.new(-0.4, 0, 1.5) },
	RightArm = { upper = "Right Shoulder", poleLocal = Vector3.new(0.4, 0, 1.5) },
	LeftLeg  = { upper = "Left Hip",       poleLocal = Vector3.new(0, 0, -2.0) },
	RightLeg = { upper = "Right Hip",      poleLocal = Vector3.new(0, 0, -2.0) },
}

function FK.solveLimbDelta(rigInfo, currentTransforms, limbName, goalWorld, poleWorld, softPercent)
	local tf = currentTransforms or {}
	local rootCF = rigInfo.rootPart.CFrame
	local fk = FK.evaluate(rigInfo, tf, rootCF)

	if rigInfo.isR15 then
		local spec = LIMB_CHAINS_R15[limbName]
		if not spec then return nil, "Limb tidak dikenal: " .. tostring(limbName) end

		local upperMotor = rigInfo.motors[spec.upper]
		local lowerMotor = rigInfo.motors[spec.lower]
		local endMotor = rigInfo.motors[spec.endMotor]
		if not upperMotor or not lowerMotor then
			return nil, "Motor R15 tidak lengkap untuk " .. limbName
		end

		local parentWorld = fk.parts[upperMotor.Part0.Name]
		if not parentWorld then return nil, "Parent part tidak ditemukan di FK" end

		local uC0, uC1 = Kinematics.getRestC0C1(upperMotor, rigInfo.rigType)
		local lC0, lC1 = Kinematics.getRestC0C1(lowerMotor, rigInfo.rigType)

		-- Evaluasi pose rest untuk rantai ini (T_upper = I, T_lower = I)
		local upperJointWorld = parentWorld * uC0
		local upperRestWorld = upperJointWorld * uC1:Inverse()
		local lowerJointRestWorld = upperRestWorld * lC0
		local lowerRestWorld = lowerJointRestWorld * lC1:Inverse()

		local tipRestWorldPos
		local tipOffsetInLower
		if endMotor then
			local eC0 = Kinematics.getRestC0C1(endMotor, rigInfo.rigType)
			tipOffsetInLower = (lC1:Inverse() * eC0).Position
			tipRestWorldPos = (lowerRestWorld * eC0).Position
		else
			local halfY = lowerMotor.Part1.Size.Y * 0.5
			tipOffsetInLower = (lC1:Inverse() * CFrame.new(0, -halfY, 0)).Position
			tipRestWorldPos = (lowerRestWorld * CFrame.new(0, -halfY, 0)).Position
		end

		local rootPos = upperJointWorld.Position
		local midRestPos = lowerJointRestWorld.Position
		local upperVecRest = midRestPos - rootPos
		local lowerVecRest = tipRestWorldPos - midRestPos
		local upperLen = upperVecRest.Magnitude
		local lowerLen = lowerVecRest.Magnitude
		if upperLen < EPSILON or lowerLen < EPSILON then
			return nil, "Panjang segmen tulang terlalu kecil"
		end

		-- Pole vector default (di ruang karakter: -Z = depan, +Z = belakang di Roblox)
		local poleDir
		if poleWorld then
			poleDir = poleWorld - rootPos
		else
			poleDir = rootCF:VectorToWorldSpace(spec.poleLocal)
		end

		local solvedMid, solvedTip, bendAngle, residual = Kinematics.solveTwoLink(
			rootPos, upperLen, lowerLen, goalWorld, poleDir, softPercent or 97
		)

		-- 1) Rotasi upperMotor agar segmen atas menunjuk ke solvedMid
		local uRestLocal = upperJointWorld:VectorToObjectSpace(upperVecRest)
		local uTargetLocal = upperJointWorld:VectorToObjectSpace(solvedMid - rootPos)
		local upperDelta = Kinematics.rotationBetween(uRestLocal, uTargetLocal)

		-- 2) Twist upperMotor agar sumbu engsel (XVector) lowerJoint tegak lurus bidang tekukan
		local upperAfterAlign = upperJointWorld * upperDelta * uC1:Inverse()
		local lowerJointAfterAlign = upperAfterAlign * lC0
		local uDirWorld = (solvedMid - rootPos).Unit
		local bendPlaneNormal = uDirWorld:Cross(poleDir)
		if bendPlaneNormal.Magnitude > EPSILON then
			bendPlaneNormal = bendPlaneNormal.Unit
			-- Pilih tanda normal yang paling dekat dengan sumbu X rest agar tidak terbalik 180°
			local refX = lowerJointRestWorld.XVector
			if bendPlaneNormal:Dot(refX) < 0 then
				bendPlaneNormal = -bendPlaneNormal
			end
			local twistRad = twistAroundAxis(uDirWorld, lowerJointAfterAlign.XVector, bendPlaneNormal)
			if math.abs(twistRad) > 1e-4 then
				local axisLocal = uTargetLocal.Unit
				upperDelta = CFrame.fromAxisAngle(axisLocal, twistRad) * upperDelta
			end
		end

		-- 3) Rotasi lowerMotor agar segmen bawah menunjuk ke solvedTip
		local upperFinalWorld = upperJointWorld * upperDelta * uC1:Inverse()
		local lowerJointWorld = upperFinalWorld * lC0
		local lTargetLocal = lowerJointWorld:VectorToObjectSpace(solvedTip - lowerJointWorld.Position)
		local lowerDelta = Kinematics.rotationBetween(tipOffsetInLower, lTargetLocal)

		return {
			[spec.upper] = upperDelta,
			[spec.lower] = lowerDelta,
		}, {
			solvedMid = solvedMid,
			solvedTip = solvedTip,
			bendAngleDeg = math.deg(bendAngle),
			residualStuds = residual,
			reachable = residual < 0.05,
		}
	else
		-- R6: 1 bone per limb
		local spec = LIMB_CHAINS_R6[limbName]
		if not spec then return nil, "Limb R6 tidak dikenal: " .. tostring(limbName) end
		local motor = rigInfo.motors[spec.upper]
		if not motor then return nil, "Motor R6 tidak ditemukan: " .. spec.upper end

		local parentWorld = fk.parts[motor.Part0.Name]
		if not parentWorld then return nil, "Parent part tidak ditemukan di FK" end

		local c0, c1 = Kinematics.getRestC0C1(motor, rigInfo.rigType)
		local jointWorld = parentWorld * c0
		local partRestWorld = jointWorld * c1:Inverse()
		local halfY = motor.Part1.Size.Y * 0.5
		local tipRestWorld = (partRestWorld * CFrame.new(0, -halfY, 0)).Position
		local restVecLocal = jointWorld:VectorToObjectSpace(tipRestWorld - jointWorld.Position)
		local targetLocal = jointWorld:VectorToObjectSpace(goalWorld - jointWorld.Position)
		local delta = Kinematics.rotationBetween(restVecLocal, targetLocal)
		local dist = (goalWorld - jointWorld.Position).Magnitude
		local reach = (tipRestWorld - jointWorld.Position).Magnitude

		return {
			[spec.upper] = delta,
		}, {
			solvedTip = jointWorld.Position + (goalWorld - jointWorld.Position).Unit * reach,
			bendAngleDeg = 0,
			residualStuds = math.max(0, dist - reach),
			reachable = dist <= reach + 0.05,
		}
	end
end

-- ── 5. Head Look-At → Delta Motor6D.Transform ────────────────────────────────
function FK.solveLookAtDelta(rigInfo, currentTransforms, targetWorld)
	local neckMotor = rigInfo.motors["Neck"]
	if not neckMotor then return nil end

	local fk = FK.evaluate(rigInfo, currentTransforms or {}, rigInfo.rootPart.CFrame)
	local parentWorld = fk.parts[neckMotor.Part0.Name]
	if not parentWorld then return nil end

	local c0, c1 = Kinematics.getRestC0C1(neckMotor, rigInfo.rigType)
	local jointWorld = parentWorld * c0
	local headRestWorld = jointWorld * c1:Inverse()
	local headPos = headRestWorld.Position
	local toTarget = targetWorld - headPos
	if toTarget.Magnitude < EPSILON then return CFrame.identity end

	-- Arah depan kepala di rest pose adalah headRestWorld.LookVector (-Z)
	local restLookLocal = jointWorld:VectorToObjectSpace(headRestWorld.LookVector)
	local targetLookLocal = jointWorld:VectorToObjectSpace(toTarget.Unit)
	return Kinematics.rotationBetween(restLookLocal, targetLookLocal)
end

return FK
