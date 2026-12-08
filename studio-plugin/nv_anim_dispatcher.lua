-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_anim_dispatcher (v3)
-- Dispatcher utama Animation Engine v3:
--   - Pose.CFrame = delta Motor6D.Transform (TIDAK menyentuh C0!)
--   - Backup C0/C1 asli ke Attribute NV_RestC0/NV_RestC1 sebelum preview
--   - Mendukung semua resep (17 aksi) + custom key_poses semantik (pose, angles, ik_goal, look_at)
--   - Pemetaan EasingStyle (CubicV2 default) & EasingDirection per keyframe
--   - Penyisipan keyframe otomatis untuk vfx_events agar marker tidak pernah hilang
--   - Penegakan batas ROM (nv_joint_limits) + Foot Planting + Overlap + Quality Report
--   - Pembacaan balik KeyframeSequence (readKeyframeSequence) untuk inspect/edit/preview
-- ══════════════════════════════════════════════════════════════════════

local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))
local FK = require(script.Parent:WaitForChild("nv_fk"))
local Motion = require(script.Parent:WaitForChild("nv_motion_generator"))
local Recipes = require(script.Parent:WaitForChild("nv_motion_recipes"))
local PoseLibrary = require(script.Parent:WaitForChild("nv_pose_library"))
local Layers = require(script.Parent:WaitForChild("nv_motion_layers"))
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local SpringDynamics = require(script.Parent:WaitForChild("nv_spring_dynamics"))
local FACS = require(script.Parent:WaitForChild("nv_facs_expressions"))

local Dispatcher = {}

-- ── 1. Helper: Temukan Rig ────────────────────────────────────────────────────
function Dispatcher.getRigInfo(targetInstance)
	if not targetInstance then return nil end
	local model = targetInstance:IsA("Model") and targetInstance or targetInstance:FindFirstAncestorOfClass("Model")
	if not model then return nil end
	return Kinematics.inspectRig(model)
end

-- ── 2. Backup C0/C1 Rest & Apply Transform (NON-DESTRUKTIF) ──────────────────
function Dispatcher.ensureRestBackup(rigInfo)
	for _, motor in pairs(rigInfo.motors) do
		if motor:GetAttribute("NV_RestC0") == nil then
			local restC0, restC1 = Kinematics.getRestC0C1(motor, rigInfo.rigType)
			pcall(function()
				motor:SetAttribute("NV_RestC0", restC0)
				motor:SetAttribute("NV_RestC1", restC1)
			end)
		end
	end
end

function Dispatcher.applyTransforms(rigInfo, transforms)
	Dispatcher.ensureRestBackup(rigInfo)
	local count = 0
	for mName, motor in pairs(rigInfo.motors) do
		local delta = transforms and transforms[mName] or CFrame.identity
		local ok = pcall(function() motor.Transform = delta end)
		if ok then count += 1 end
	end
	return count
end

-- ── 3. Pemetaan Easing & Priority Roblox ─────────────────────────────────────
local function mapEasing(easeName, dirName)
	local e = string.lower(tostring(easeName or "cubicv2"))
	local d = string.lower(tostring(dirName or ""))

	local style = Enum.PoseEasingStyle.CubicV2
	if e:find("linear") then style = Enum.PoseEasingStyle.Linear
	elseif e:find("const") or e:find("step") then style = Enum.PoseEasingStyle.Constant
	elseif e:find("elastic") then style = Enum.PoseEasingStyle.Elastic
	elseif e:find("bounce") then style = Enum.PoseEasingStyle.Bounce
	else style = Enum.PoseEasingStyle.CubicV2
	end

	local dir = Enum.PoseEasingDirection.InOut
	if d == "in" or (d == "" and e:sub(-2) == "in" and e:sub(-5) ~= "inout") then
		dir = Enum.PoseEasingDirection.In
	elseif d == "out" or (d == "" and e:sub(-3) == "out" and e:sub(-5) ~= "inout") then
		dir = Enum.PoseEasingDirection.Out
	else
		dir = Enum.PoseEasingDirection.InOut
	end
	return style, dir
end

local PRIORITY_MAP = {
	core = Enum.AnimationPriority.Core,
	idle = Enum.AnimationPriority.Idle,
	movement = Enum.AnimationPriority.Movement,
	action = Enum.AnimationPriority.Action,
	action2 = Enum.AnimationPriority.Action2,
	action3 = Enum.AnimationPriority.Action3,
	action4 = Enum.AnimationPriority.Action4,
}

local function mapPriority(p)
	if typeof(p) == "EnumItem" then return p end
	return PRIORITY_MAP[string.lower(tostring(p or "action"))] or Enum.AnimationPriority.Action
end

-- ── 4. Integrasi vfx_events (sisipkan keyframe bila belum ada di waktu t) ────
local function mergeVfxEvents(keyframes, vfxEvents, defaultEasing)
	if type(vfxEvents) ~= "table" or #vfxEvents == 0 then return keyframes end
	table.sort(keyframes, function(a, b) return a.time < b.time end)

	for _, evt in ipairs(vfxEvents) do
		local evtTime = tonumber(evt.time) or 0
		local marker = {
			name = tostring(evt.marker_name or evt.name or "VFX"),
			value = tostring(evt.value or evt.action or "Emit"),
		}

		local matched = nil
		for _, kf in ipairs(keyframes) do
			if math.abs(kf.time - evtTime) <= 0.02 then
				matched = kf
				break
			end
		end

		if matched then
			matched.markers = matched.markers or {}
			table.insert(matched.markers, marker)
		else
			-- Sisipkan keyframe terinterpolasi di waktu tepat agar marker tidak hilang
			local interpPoses = Motion.sampleAtTime(keyframes, evtTime, defaultEasing)
			table.insert(keyframes, {
				time = evtTime,
				poses = interpPoses,
				ease = defaultEasing or "CubicV2",
				dir = "InOut",
				markers = { marker },
			})
			table.sort(keyframes, function(a, b) return a.time < b.time end)
		end
	end

	return keyframes
end

-- ── 5. Bangun KeyframeSequence Resmi (generik untuk R15, R6, & Custom Rig) ───
function Dispatcher.buildKeyframeSequence(rigInfo, clipName, keyframes, options)
	local opts = options or {}
	local seq = Instance.new("KeyframeSequence")
	seq.Name = clipName
	seq.Loop = opts.loop == true
	seq.Priority = mapPriority(opts.priority)

	table.sort(keyframes, function(a, b) return a.time < b.time end)
	mergeVfxEvents(keyframes, opts.vfx_events, opts.easing)

	-- Kumpulkan motor mana saja yang muncul di seluruh klip agar semua keyframe konsisten
	local activeMotors = {}
	for _, kf in ipairs(keyframes) do
		for mName in pairs(kf.poses) do activeMotors[mName] = true end
	end

	for _, kfData in ipairs(keyframes) do
		local kf = Instance.new("Keyframe")
		kf.Time = kfData.time
		kf.Name = string.format("Frame_%.3f", kfData.time)

		local style, dir = mapEasing(kfData.ease or opts.easing, kfData.dir or opts.ease_direction)

		local rootPose = Instance.new("Pose")
		rootPose.Name = rigInfo.rootPart.Name
		rootPose.Weight = 1
		rootPose.EasingStyle = style
		rootPose.EasingDirection = dir

		-- Buat pohon Pose mengikuti hierarki Motor6D nyata di rig
		local poseByPart = { [rigInfo.rootPart.Name] = rootPose }
		local function ensurePartPose(partName)
			if poseByPart[partName] then return poseByPart[partName] end
			local motor = rigInfo.motorByPart1[partName]
			if not motor then return rootPose end
			local parentPose = ensurePartPose(motor.Part0.Name)
			local p = Instance.new("Pose")
			p.Name = partName
			p.Weight = (kfData.poses[motor.Name] ~= nil) and 1 or 0
			p.CFrame = kfData.poses[motor.Name] or CFrame.identity
			p.EasingStyle = style
			p.EasingDirection = dir
			p.Parent = parentPose
			poseByPart[partName] = p
			return p
		end

		for _, motor in ipairs(rigInfo.motorList) do
			if activeMotors[motor.Name] or kfData.poses[motor.Name] ~= nil then
				ensurePartPose(motor.Part1.Name)
			end
		end

		if type(kfData.markers) == "table" then
			for _, m in ipairs(kfData.markers) do
				local marker = Instance.new("KeyframeMarker")
				marker.Name = tostring(m.name or "Event")
				marker.Value = tostring(m.value or "")
				marker.Parent = kf
			end
		end

		rootPose.Parent = kf
		kf.Parent = seq
	end

	return seq
end

-- ── 6. Baca balik KeyframeSequence → array KeyframeData (delta Transform) ────
function Dispatcher.readKeyframeSequence(rigInfo, seq)
	local keyframes = {}
	for _, child in ipairs(seq:GetChildren()) do
		if child:IsA("Keyframe") then
			local poses = {}
			local ease, dir = "CubicV2", "InOut"
			for _, desc in ipairs(child:GetDescendants()) do
				if desc:IsA("Pose") and desc.Name ~= rigInfo.rootPart.Name then
					local motor = rigInfo.motorByPart1[desc.Name]
					if motor and (desc.Weight > 0 or desc.CFrame ~= CFrame.identity) then
						poses[motor.Name] = desc.CFrame
						ease = desc.EasingStyle.Name
						dir = desc.EasingDirection.Name
					end
				end
			end
			local markers = nil
			for _, m in ipairs(child:GetChildren()) do
				if m:IsA("KeyframeMarker") then
					markers = markers or {}
					table.insert(markers, { name = m.Name, value = m.Value })
				end
			end
			table.insert(keyframes, {
				time = child.Time,
				poses = poses,
				ease = ease,
				dir = dir,
				markers = markers,
			})
		end
	end
	table.sort(keyframes, function(a, b) return a.time < b.time end)
	return keyframes
end

-- Helper generik: membaca KeyframeSequence ATAU CurveAnimation secara transparan
function Dispatcher.readClip(rigInfo, clip, fps)
	if clip:IsA("CurveAnimation") then
		return CurveBuilder.readCurveAnimation(rigInfo, clip, fps or 24)
	end
	return Dispatcher.readKeyframeSequence(rigInfo, clip)
end

-- ── 7. Parser Custom KeyPoses (angles, CFrame, pose, ik_goal, look_at) ───────
local LIMB_END_ALIASES = {
	LeftArm = "LeftArm", LeftHand = "LeftArm",
	RightArm = "RightArm", RightHand = "RightArm",
	LeftLeg = "LeftLeg", LeftFoot = "LeftLeg",
	RightLeg = "RightLeg", RightFoot = "RightLeg",
}

local function toWorldCoord(rigInfo, vecArr, space)
	local v = Vector3.new(tonumber(vecArr[1]) or 0, tonumber(vecArr[2]) or 0, tonumber(vecArr[3]) or 0)
	if string.lower(tostring(space or "root")) == "world" then
		return v
	end
	return rigInfo.rootPart.CFrame:PointToWorldSpace(v)
end

local function parseCustomKeyPoses(rigInfo, keyPoses)
	local keyframes = {}
	local ikWarnings = {}

	for _, kp in ipairs(keyPoses) do
		local motorCfs = {}
		if kp.pose then
			local base = PoseLibrary.get(tostring(kp.pose), rigInfo.rigType)
			if base then
				for mName, cf in pairs(base) do motorCfs[mName] = cf end
			end
		end

		local ikTasks = {}
		local lookAtTask = nil

		if type(kp.poses) == "table" then
			for keyName, val in pairs(kp.poses) do
				if type(val) == "table" and val.ik_goal then
					local limb = LIMB_END_ALIASES[keyName] or keyName
					table.insert(ikTasks, { limb = limb, spec = val })
				elseif type(val) == "table" and val.look_at then
					lookAtTask = val
				elseif type(val) == "table" and val.t == "CFrame" and type(val.v) == "table" then
					motorCfs[keyName] = CFrame.new(table.unpack(val.v))
				elseif type(val) == "table" and (val.angles or val[1] ~= nil) then
					motorCfs[keyName] = PoseLibrary.entryToCFrame(val)
				end
			end
		end

		-- Selesaikan IK setelah pose torso/root terisi agar parentWorld akurat
		for _, task in ipairs(ikTasks) do
			local goalWorld = toWorldCoord(rigInfo, task.spec.ik_goal, task.spec.space)
			local poleWorld = task.spec.pole and toWorldCoord(rigInfo, task.spec.pole, task.spec.space) or nil
			local solved, info = FK.solveLimbDelta(rigInfo, motorCfs, task.limb, goalWorld, poleWorld, task.spec.soft_percent)
			if solved then
				for mName, cf in pairs(solved) do motorCfs[mName] = cf end
				if type(info) == "table" and not info.reachable then
					table.insert(ikWarnings, string.format("IK %s pada t=%.2fs di luar jangkauan (sisa %.2f stud)",
						task.limb, tonumber(kp.time) or 0, info.residualStuds))
				end
			else
				table.insert(ikWarnings, "IK " .. tostring(task.limb) .. " gagal: " .. tostring(info))
			end
		end

		if lookAtTask then
			local targetWorld = toWorldCoord(rigInfo, lookAtTask.look_at, lookAtTask.space)
			local neckDelta = FK.solveLookAtDelta(rigInfo, motorCfs, targetWorld)
			if neckDelta then motorCfs["Neck"] = neckDelta end
		end

		local markers = nil
		if type(kp.markers) == "table" then
			markers = {}
			for _, m in ipairs(kp.markers) do
				if type(m) == "string" then
					table.insert(markers, { name = m, value = "" })
				elseif type(m) == "table" then
					table.insert(markers, { name = m.name or "Event", value = m.value or "" })
				end
			end
		elseif kp.marker then
			markers = { { name = tostring(kp.marker), value = "" } }
		end

		table.insert(keyframes, {
			time = tonumber(kp.time) or 0,
			poses = motorCfs,
			ease = kp.ease or kp.easing,
			dir = kp.ease_direction or kp.dir,
			markers = markers,
			plant_feet = kp.plant_feet,
		})
	end

	return keyframes, ikWarnings
end

-- ── 8. Temukan clip di AnimSaves (KeyframeSequence atau CurveAnimation) ──────
function Dispatcher.findClip(rigInfo, clipName)
	local animSaves = rigInfo.model:FindFirstChild("AnimSaves")
	if not animSaves then return nil end
	if clipName and clipName ~= "" then
		local found = animSaves:FindFirstChild(clipName)
		if found and (found:IsA("KeyframeSequence") or found:IsA("CurveAnimation")) then return found end
		return nil
	end
	return animSaves:FindFirstChildOfClass("KeyframeSequence") or animSaves:FindFirstChildOfClass("CurveAnimation")
end

-- ── 9. Eksekusi Pembuatan Animasi ─────────────────────────────────────────────
function Dispatcher.createAnimation(targetInstance, action, parameters, keyPoses)
	local rigInfo = Dispatcher.getRigInfo(targetInstance)
	if not rigInfo then
		return { status = "error", error = "Target bukan model karakter rig (R6/R15/Motor6D) yang valid: " .. targetInstance:GetFullName() }
	end

	local params = parameters or {}
	local resolvedAction = Recipes.resolveActionName(action)
	local clipName = params.clipName or (resolvedAction .. "_" .. rigInfo.rigType)
	local keyframes, meta, ikWarnings = nil, {}, {}

	if resolvedAction == "custom" then
		if type(keyPoses) ~= "table" or #keyPoses == 0 then
			return { status = "error", error = "Action 'custom' wajib menyertakan array 'key_poses' yang tidak kosong." }
		end
		keyframes, ikWarnings = parseCustomKeyPoses(rigInfo, keyPoses)
		meta = { loop = false, priority = "Action", plantFeet = params.plant_feet == true }
	else
		keyframes, meta = Recipes.generate(resolvedAction, rigInfo, params)
		if not keyframes then
			return {
				status = "error",
				error = "Action tidak dikenal: '" .. tostring(action) .. "'. Pilihan: "
					.. table.concat(Recipes.listActions(), ", ") .. ", custom.",
			}
		end
	end

	if params.mirror == true then
		Layers.mirrorKeyframes(keyframes)
	end

	local plantFeet = (params.plant_feet ~= nil) and (params.plant_feet == true) or (meta.plantFeet == true)
	if plantFeet then
		Layers.applyFootPlanting(rigInfo, keyframes)
	end
	if params.overlap then
		Layers.applyOverlap(keyframes, tonumber(params.overlap) or 0.06)
	end
	if params.breathing then
		Layers.applyBreathing(rigInfo, keyframes, tonumber(params.breathing) or 1.0)
	end
	if params.spring then
		local springOpts = type(params.spring) == "table" and params.spring or {}
		keyframes = SpringDynamics.bakeKeyframes(keyframes, springOpts)
	end

	local limitsMode = tostring(params.limits_mode or "clamp")
	local romViolations = Layers.enforceLimits(rigInfo, keyframes, limitsMode)

	local loopFlag = (params.loop ~= nil) and (params.loop == true) or (meta.loop == true)
	local priority = params.priority or meta.priority or "Action"
	local format = string.lower(tostring(params.format or "keyframesequence"))
	local useCurve = format == "curveanimation" or format == "curve"

	local expression = params.expression
	if expression == "auto" then
		expression = FACS.ACTION_DEFAULT[resolvedAction]
	end

	-- Simpan ke AnimSaves (ganti clip bernama sama jika overwrite ~= false)
	local animSaves = rigInfo.model:FindFirstChild("AnimSaves")
	if not animSaves then
		animSaves = Instance.new("Model")
		animSaves.Name = "AnimSaves"
		animSaves.Parent = rigInfo.model
	end
	if params.overwrite ~= false then
		local existing = animSaves:FindFirstChild(clipName)
		if existing and (existing:IsA("KeyframeSequence") or existing:IsA("CurveAnimation")) then existing:Destroy() end
	end

	local clipInst
	if useCurve then
		mergeVfxEvents(keyframes, params.vfx_events, params.easing)
		clipInst = CurveBuilder.buildCurveAnimation(rigInfo, clipName, keyframes, {
			loop = loopFlag,
			priority = priority,
			easing = params.easing,
			expression = expression,
		})
	else
		clipInst = Dispatcher.buildKeyframeSequence(rigInfo, clipName, keyframes, {
			loop = loopFlag,
			priority = priority,
			easing = params.easing,
			ease_direction = params.ease_direction,
			vfx_events = params.vfx_events,
		})
	end
	clipInst.Parent = animSaves

	-- Preview non-destruktif pada frame pertama via Motor6D.Transform (C0 tidak disentuh!)
	if params.apply_preview ~= false and keyframes[1] then
		Dispatcher.applyTransforms(rigInfo, keyframes[1].poses)
		if expression and expression ~= "none" then
			FACS.applyExpression(rigInfo.model, expression, 1.0)
		end
	end

	local quality = Layers.analyzeQuality(rigInfo, keyframes, romViolations, plantFeet)
	for _, w in ipairs(ikWarnings) do table.insert(quality.warnings, w) end
	local polluted = Kinematics.detectPollution(rigInfo)
	if #polluted > 0 then
		table.insert(quality.warnings, string.format("Terdeteksi %d Motor6D.C0 tercemar; jalankan reset_rig_pose untuk memulihkan rest pose.", #polluted))
	end

	return {
		status = "success",
		result = {
			clipName = clipName,
			format = clipInst.ClassName,
			action = resolvedAction,
			rigType = rigInfo.rigType,
			loop = loopFlag,
			priority = clipInst.Priority.Name,
			expression = expression,
			springBaked = params.spring ~= nil and params.spring ~= false,
			keyframeCount = #keyframes,
			duration = keyframes[#keyframes] and keyframes[#keyframes].time or 0,
			savedPath = clipInst:GetFullName(),
			quality = quality,
			message = string.format("Animasi '%s' (%s, %d keyframe, %.2fs, loop=%s) tersimpan di '%s'",
				clipName, clipInst.ClassName, #keyframes, keyframes[#keyframes] and keyframes[#keyframes].time or 0, tostring(loopFlag), clipInst:GetFullName()),
		},
	}
end

return Dispatcher
