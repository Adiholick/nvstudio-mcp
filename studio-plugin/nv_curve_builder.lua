-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_curve_builder (v4)
-- Pembangun & pembaca native Roblox `CurveAnimation`:
--   - Hierarki Folder mengikuti pohon Motor6D rig
--   - Vector3Curve ("Position") + EulerRotationCurve ("Rotation") dengan
--     FloatCurveKey Cubic & tangent Catmull-Rom otomatis (bebas overshoot patah)
--   - MarkerCurve ("Events") untuk sinkronisasi VFX/hit
--   - Sub-folder FaceControls (FloatCurve per saluran FACS) untuk Dynamic Head
-- ══════════════════════════════════════════════════════════════════════

local FACS = require(script.Parent:WaitForChild("nv_facs_expressions"))

local CurveBuilder = {}

-- Hitung tangent Catmull-Rom yang halus dan clamped pada array titik { { t, v }, ... }
local function buildFloatCurveKeys(points, mode)
	local interp = mode or Enum.KeyInterpolationMode.Cubic
	local n = #points
	local keys = table.create(n)

	for i = 1, n do
		local pt = points[i]
		local key = FloatCurveKey.new(pt.t, pt.v, interp)
		if interp == Enum.KeyInterpolationMode.Cubic and n >= 2 then
			local slope = 0
			if i == 1 then
				local dt = points[2].t - pt.t
				slope = dt > 1e-5 and ((points[2].v - pt.v) / dt) or 0
			elseif i == n then
				local dt = pt.t - points[n - 1].t
				slope = dt > 1e-5 and ((pt.v - points[n - 1].v) / dt) or 0
			else
				local dt = points[i + 1].t - points[i - 1].t
				slope = dt > 1e-5 and ((points[i + 1].v - points[i - 1].v) / dt) or 0
				-- Fritsch-Carlson monotonic clamp agar tidak ada overshoot liar pada ekstremum
				local dPrev = points[i].v - points[i - 1].v
				local dNext = points[i + 1].v - points[i].v
				if dPrev * dNext <= 0 then slope = 0 end
			end
			pcall(function()
				key.LeftTangent = slope
				key.RightTangent = slope
			end)
		end
		keys[i] = key
	end
	return keys
end

local function unwrapRad(prev, cur)
	if prev == nil then return cur end
	local diff = cur - prev
	while diff > math.pi do
		cur -= math.pi * 2
		diff -= math.pi * 2
	end
	while diff < -math.pi do
		cur += math.pi * 2
		diff += math.pi * 2
	end
	return cur
end

local function makeFloatCurve(name, points, parent, mode)
	local fc = Instance.new("FloatCurve")
	fc.Name = name
	fc:SetKeys(buildFloatCurveKeys(points, mode))
	fc.Parent = parent
	return fc
end

-- Bangun native CurveAnimation dari array KeyframeData (delta Transform)
function CurveBuilder.buildCurveAnimation(rigInfo, clipName, keyframes, options)
	local opts = options or {}
	local anim = Instance.new("CurveAnimation")
	anim.Name = clipName
	anim.Loop = opts.loop == true
	if typeof(opts.priority) == "EnumItem" then
		anim.Priority = opts.priority
	else
		local pMap = {
			core = Enum.AnimationPriority.Core, idle = Enum.AnimationPriority.Idle,
			movement = Enum.AnimationPriority.Movement, action = Enum.AnimationPriority.Action,
			action2 = Enum.AnimationPriority.Action2, action3 = Enum.AnimationPriority.Action3,
			action4 = Enum.AnimationPriority.Action4,
		}
		anim.Priority = pMap[string.lower(tostring(opts.priority or "action"))] or Enum.AnimationPriority.Action
	end

	table.sort(keyframes, function(a, b) return a.time < b.time end)

	-- Kumpulkan motor aktif
	local activeMotors = {}
	for _, kf in ipairs(keyframes) do
		for mName in pairs(kf.poses) do activeMotors[mName] = true end
	end

	local rootFolder = Instance.new("Folder")
	rootFolder.Name = rigInfo.rootPart.Name
	rootFolder.Parent = anim

	local folderByPart = { [rigInfo.rootPart.Name] = rootFolder }
	local function ensurePartFolder(partName)
		if folderByPart[partName] then return folderByPart[partName] end
		local motor = rigInfo.motorByPart1[partName]
		if not motor then return rootFolder end
		local parentFolder = ensurePartFolder(motor.Part0.Name)
		local f = Instance.new("Folder")
		f.Name = partName
		f.Parent = parentFolder
		folderByPart[partName] = f
		return f
	end

	local interpMode = (string.lower(tostring(opts.easing or "")) == "linear")
		and Enum.KeyInterpolationMode.Linear
		or Enum.KeyInterpolationMode.Cubic

	for _, motor in ipairs(rigInfo.motorList) do
		if activeMotors[motor.Name] then
			local folder = ensurePartFolder(motor.Part1.Name)
			local px, py, pz = {}, {}, {}
			local rx, ry, rz = {}, {}, {}
			local hasPos = false
			local prevX, prevY, prevZ = nil, nil, nil

			for _, kf in ipairs(keyframes) do
				local cf = kf.poses[motor.Name] or CFrame.identity
				local ax, ay, az = cf:ToEulerAnglesXYZ()
				ax = unwrapRad(prevX, ax)
				ay = unwrapRad(prevY, ay)
				az = unwrapRad(prevZ, az)
				prevX, prevY, prevZ = ax, ay, az
				if cf.Position.Magnitude > 1e-4 then hasPos = true end
				table.insert(px, { t = kf.time, v = cf.Position.X })
				table.insert(py, { t = kf.time, v = cf.Position.Y })
				table.insert(pz, { t = kf.time, v = cf.Position.Z })
				table.insert(rx, { t = kf.time, v = ax })
				table.insert(ry, { t = kf.time, v = ay })
				table.insert(rz, { t = kf.time, v = az })
			end

			local rotCurve = Instance.new("EulerRotationCurve")
			rotCurve.Name = "Rotation"
			rotCurve.RotationOrder = Enum.RotationOrder.XYZ
			rotCurve:X():SetKeys(buildFloatCurveKeys(rx, interpMode))
			rotCurve:Y():SetKeys(buildFloatCurveKeys(ry, interpMode))
			rotCurve:Z():SetKeys(buildFloatCurveKeys(rz, interpMode))
			rotCurve.Parent = folder

			if hasPos then
				local posCurve = Instance.new("Vector3Curve")
				posCurve.Name = "Position"
				posCurve:X():SetKeys(buildFloatCurveKeys(px, interpMode))
				posCurve:Y():SetKeys(buildFloatCurveKeys(py, interpMode))
				posCurve:Z():SetKeys(buildFloatCurveKeys(pz, interpMode))
				posCurve.Parent = folder
			end
		end
	end

	-- MarkerCurve untuk semua KeyframeMarker
	local hasMarkers = false
	for _, kf in ipairs(keyframes) do
		if kf.markers and #kf.markers > 0 then hasMarkers = true; break end
	end
	if hasMarkers then
		local mc = Instance.new("MarkerCurve")
		mc.Name = "Events"
		for _, kf in ipairs(keyframes) do
			if kf.markers then
				for _, m in ipairs(kf.markers) do
					local label = tostring(m.name or "Event")
					if m.value and tostring(m.value) ~= "" then
						label = string.sub(label .. ":" .. tostring(m.value), 1, 64)
					end
					pcall(function() mc:InsertMarkerAtTime(kf.time, label) end)
				end
			end
		end
		mc.Parent = anim
	end

	-- Saluran FACS FaceControls (jika expression diberikan)
	local dur = #keyframes > 0 and keyframes[#keyframes].time or 1.0
	if opts.expression and tostring(opts.expression) ~= "" and tostring(opts.expression) ~= "none" then
		local track = FACS.buildExpressionTrack(opts.expression, dur)
		if track then
			local headFolder = ensurePartFolder("Head")
			local fcFolder = Instance.new("Folder")
			fcFolder.Name = "FaceControls"
			fcFolder.Parent = headFolder

			local channels = {}
			for _, step in ipairs(track) do
				for prop, val in pairs(step.values) do
					channels[prop] = channels[prop] or {}
					table.insert(channels[prop], { t = step.time, v = val })
				end
			end
			for prop, pts in pairs(channels) do
				makeFloatCurve(prop, pts, fcFolder, Enum.KeyInterpolationMode.Cubic)
			end
		end
	end

	return anim
end

-- Evaluasi satu CurveAnimation pada waktu t → ({ [motorName] = CFrame delta }, { [facsProp] = float })
function CurveBuilder.sampleCurveAtTime(rigInfo, curveAnim, t)
	local poses = {}
	local facs = {}

	local function visit(inst)
		if inst:IsA("Folder") then
			if inst.Name == "FaceControls" then
				for _, fc in ipairs(inst:GetChildren()) do
					if fc:IsA("FloatCurve") then
						local v = fc:GetValueAtTime(t)
						if type(v) == "number" then facs[fc.Name] = math.clamp(v, 0, 1) end
					end
				end
				return
			end
			local motor = rigInfo.motorByPart1[inst.Name]
			if motor then
				local rotCurve = inst:FindFirstChild("Rotation")
				local posCurve = inst:FindFirstChild("Position")
				local rotCF = CFrame.identity
				local posVec = Vector3.zero
				if rotCurve and rotCurve:IsA("EulerRotationCurve") then
					rotCF = rotCurve:GetRotationAtTime(t)
				elseif rotCurve and rotCurve:IsA("RotationCurve") then
					rotCF = rotCurve:GetValueAtTime(t)
				end
				if posCurve and posCurve:IsA("Vector3Curve") then
					local v = posCurve:GetValueAtTime(t)
					if typeof(v) == "Vector3" then posVec = v
					elseif type(v) == "table" then posVec = Vector3.new(v[1] or 0, v[2] or 0, v[3] or 0) end
				end
				poses[motor.Name] = CFrame.new(posVec) * rotCF
			end
		end
		for _, ch in ipairs(inst:GetChildren()) do visit(ch) end
	end
	visit(curveAnim)
	return poses, facs
end

-- Baca durasi & daftar marker dari CurveAnimation
function CurveBuilder.getCurveMetadata(curveAnim)
	local maxTime = 0
	local markers = {}
	for _, desc in ipairs(curveAnim:GetDescendants()) do
		if desc:IsA("FloatCurve") then
			local keys = desc:GetKeys()
			if #keys > 0 and keys[#keys].Time > maxTime then
				maxTime = keys[#keys].Time
			end
		elseif desc:IsA("MarkerCurve") then
			for _, m in ipairs(desc:GetMarkers()) do
				table.insert(markers, { time = m.Time, name = m.Value, value = "" })
				if m.Time > maxTime then maxTime = m.Time end
			end
		end
	end
	return maxTime, markers
end

-- Konversi CurveAnimation → array KeyframeData (untuk kompatibilitas KeyframeSequence)
function CurveBuilder.readCurveAnimation(rigInfo, curveAnim, fps)
	local dur, markers = CurveBuilder.getCurveMetadata(curveAnim)
	local sampleFps = math.clamp(tonumber(fps) or 20, 6, 60)
	local steps = math.max(2, math.floor(dur * sampleFps))
	local kfs = {}
	for i = 0, steps do
		local t = (i / steps) * dur
		local poses = CurveBuilder.sampleCurveAtTime(rigInfo, curveAnim, t)
		table.insert(kfs, { time = t, poses = poses, ease = "CubicV2", dir = "InOut" })
	end
	for _, m in ipairs(markers) do
		local best = kfs[1]
		local bestD = math.huge
		for _, kf in ipairs(kfs) do
			local d = math.abs(kf.time - m.time)
			if d < bestD then bestD = d; best = kf end
		end
		if best then
			best.markers = best.markers or {}
			table.insert(best.markers, { name = m.name, value = m.value })
		end
	end
	return kfs
end

return CurveBuilder
