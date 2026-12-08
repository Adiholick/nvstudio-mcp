-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_kinematics (v3)
-- Penemuan topologi rig generik (R6 / R15 / rig kustom berbasis Motor6D),
-- sumber "rest C0" yang dapat dipercaya, dan solver 2-link analitis.
--
-- Prinsip v3: modul animasi TIDAK PERNAH menulis Motor6D.C0.
-- Pose animasi = Motor6D.Transform (lihat dokumentasi resmi class Pose).
-- ══════════════════════════════════════════════════════════════════════

local Kinematics = {}
local EPSILON = 1e-6

-- Nilai C0/C1 standar rig R6 (dipakai reset_rig_pose bila tidak ada sumber lain).
-- Sumber: rig R6 bawaan Roblox (dikonfirmasi oleh run_self_tests bila Studio dapat
-- membuat rig R6 baru via Players:CreateHumanoidModelFromDescription).
Kinematics.R6_DEFAULTS = {
	["Right Shoulder"] = {
		C0 = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		C1 = CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	},
	["Left Shoulder"] = {
		C0 = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		C1 = CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	},
	["Right Hip"] = {
		C0 = CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		C1 = CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	},
	["Left Hip"] = {
		C0 = CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		C1 = CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	},
	["Neck"] = {
		C0 = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		C1 = CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	},
	["RootJoint"] = {
		C0 = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		C1 = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	},
}

-- ── 1. Rig Discovery ──────────────────────────────────────────────────────────
-- RigInfo = {
--   model, isR15, rigType ("R15"|"R6"|"Custom"), rootPart, humanoid,
--   motors      = { [motorName] = Motor6D },
--   motorList   = { Motor6D } (urutan topologis dari root),
--   motorByPart1 = { [part1Name] = Motor6D },
--   childMotors = { [partName] = { Motor6D } },
--   parts       = { [partName] = BasePart },
-- }
function Kinematics.inspectRig(model)
	if not model or not model:IsA("Model") then return nil end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local motors, parts, motorByPart1, childMotors = {}, {}, {}, {}
	local isPart1 = {}

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") and desc.Part0 and desc.Part1 then
			-- Abaikan Motor6D milik Tool/Accessory agar tidak mencemari topologi tubuh
			if not desc:FindFirstAncestorWhichIsA("Tool") and not desc:FindFirstAncestorWhichIsA("Accessory") then
				motors[desc.Name] = desc
				motorByPart1[desc.Part1.Name] = desc
				isPart1[desc.Part1] = true
				local p0 = desc.Part0.Name
				childMotors[p0] = childMotors[p0] or {}
				table.insert(childMotors[p0], desc)
			end
		elseif desc:IsA("BasePart") and not parts[desc.Name] then
			parts[desc.Name] = desc
		end
	end

	local rootPart = model:FindFirstChild("HumanoidRootPart")
	if not (rootPart and rootPart:IsA("BasePart")) then
		rootPart = nil
		for _, m in pairs(motors) do
			if not isPart1[m.Part0] then
				rootPart = m.Part0
				break
			end
		end
		rootPart = rootPart or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	end
	if not rootPart then return nil end

	local rigType = "Custom"
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 and motors["Root"] then
		rigType = "R15"
	elseif motors["RootJoint"] and motors["Left Shoulder"] then
		rigType = "R6"
	elseif motors["Root"] and motors["Waist"] then
		rigType = "R15"
	end

	-- Urutan topologis (BFS dari root) untuk FK dan pembangunan hierarki Pose
	local motorList = {}
	local visited = {}
	local queue = { rootPart.Name }
	local head = 1
	while head <= #queue do
		local partName = queue[head]
		head += 1
		for _, m in ipairs(childMotors[partName] or {}) do
			if not visited[m] then
				visited[m] = true
				table.insert(motorList, m)
				table.insert(queue, m.Part1.Name)
			end
		end
	end

	return {
		model = model,
		humanoid = humanoid,
		isR15 = rigType == "R15",
		rigType = rigType,
		rootPart = rootPart,
		motors = motors,
		motorList = motorList,
		motorByPart1 = motorByPart1,
		childMotors = childMotors,
		parts = parts,
	}
end

-- ── 2. Sumber rest C0/C1 ──────────────────────────────────────────────────────
-- Prioritas: Attribute NV_RestC0/NV_RestC1 → RigAttachment R15 → default R6 → nilai saat ini.
local function rigAttachmentPair(motor)
	local p0, p1 = motor.Part0, motor.Part1
	if not (p0 and p1) then return nil end
	local attName = motor.Name .. "RigAttachment"
	local a0 = p0:FindFirstChild(attName)
	local a1 = p1:FindFirstChild(attName)
	if a0 and a1 and a0:IsA("Attachment") and a1:IsA("Attachment") then
		return a0.CFrame, a1.CFrame
	end
	return nil
end

function Kinematics.getRestC0C1(motor, rigType)
	local attrC0 = motor:GetAttribute("NV_RestC0")
	local attrC1 = motor:GetAttribute("NV_RestC1")
	if typeof(attrC0) == "CFrame" then
		return attrC0, (typeof(attrC1) == "CFrame" and attrC1 or motor.C1), "attribute"
	end
	local c0, c1 = rigAttachmentPair(motor)
	if c0 then
		return c0, c1, "rig_attachment"
	end
	if rigType == "R6" then
		local def = Kinematics.R6_DEFAULTS[motor.Name]
		local torso = motor.Part0
		if def and torso and (torso.Name == "Torso" or torso.Name == "HumanoidRootPart") then
			return def.C0, def.C1, "r6_default"
		end
	end
	return motor.C0, motor.C1, "current"
end

-- Deteksi C0 yang tercemar (dimutasi permanen oleh versi lama / script)
function Kinematics.detectPollution(rigInfo)
	local polluted = {}
	for name, motor in pairs(rigInfo.motors) do
		local restC0, _, source = Kinematics.getRestC0C1(motor, rigInfo.rigType)
		if source ~= "current" then
			local diff = restC0:ToObjectSpace(motor.C0)
			local angle = math.acos(math.clamp((diff.XVector.X + diff.YVector.Y + diff.ZVector.Z - 1) / 2, -1, 1))
			if diff.Position.Magnitude > 0.01 or math.deg(angle) > 0.5 then
				table.insert(polluted, { motor = name, source = source, offsetStuds = diff.Position.Magnitude, offsetDeg = math.deg(angle) })
			end
		end
	end
	return polluted
end

-- ── 3. Rotasi antar dua vektor ────────────────────────────────────────────────
function Kinematics.rotationBetween(from, to)
	if from.Magnitude < EPSILON or to.Magnitude < EPSILON then
		return CFrame.identity
	end
	from = from.Unit
	to = to.Unit
	local dot = math.clamp(from:Dot(to), -1, 1)
	local cross = from:Cross(to)
	if cross.Magnitude < EPSILON then
		if dot > 0 then
			return CFrame.identity
		end
		local basis = math.abs(from.X) < 0.8 and Vector3.xAxis or Vector3.yAxis
		return CFrame.fromAxisAngle(from:Cross(basis).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(cross.Unit, math.atan2(cross.Magnitude, dot))
end

-- ── 4. Soft distance (mencegah "pop" saat lengan hampir lurus) ───────────────
local function softDistance(dist, reach, softPercent)
	if dist <= 0 or reach <= 0 then return 0 end
	local pct = math.clamp(softPercent or 97, 0, 100) / 100
	local onset = reach * pct
	if dist <= onset then return dist end
	local zone = reach - onset
	if zone <= 0 then return math.min(dist, reach) end
	local x = (dist - onset) / zone
	return math.min(dist, reach, onset + zone * (1 - math.exp(-x)))
end

-- ── 5. Solver 2-link analitis (Hukum Cosinus) ────────────────────────────────
-- Mengembalikan posisi sendi tengah, posisi ujung, sudut tekuk (radian, 0 = lurus),
-- dan jarak sisa ke goal (0 bila tercapai).
function Kinematics.solveTwoLink(rootPos, upperLen, lowerLen, goal, poleDir, softPercent)
	local delta = goal - rootPos
	local rawDist = delta.Magnitude
	local dir = rawDist > EPSILON and delta.Unit or Vector3.new(0, -1, 0)
	local reach = upperLen + lowerLen

	local dist = softDistance(rawDist, reach, softPercent)
	dist = math.clamp(dist, math.max(math.abs(upperLen - lowerLen), 1e-3), reach - 1e-4)

	local bend = poleDir - dir * poleDir:Dot(dir)
	if bend.Magnitude < EPSILON then
		local basis = math.abs(dir.X) < 0.8 and Vector3.xAxis or Vector3.zAxis
		bend = basis - dir * basis:Dot(dir)
	end
	bend = bend.Unit

	local cosA = math.clamp((upperLen * upperLen + dist * dist - lowerLen * lowerLen) / (2 * upperLen * dist), -1, 1)
	local alpha = math.acos(cosA)
	local middle = rootPos + dir * (upperLen * cosA) + bend * (upperLen * math.sin(alpha))
	local tip = rootPos + dir * dist

	local cosInterior = math.clamp((upperLen * upperLen + lowerLen * lowerLen - dist * dist) / (2 * upperLen * lowerLen), -1, 1)
	local bendAngle = math.pi - math.acos(cosInterior)

	return middle, tip, bendAngle, math.max(0, rawDist - dist)
end

return Kinematics
