-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: run_self_tests (v3)
-- Suite pengujian otomatis Luau di dalam Roblox Studio (tanpa runtime eksternal).
-- Menguji: sanitizeForJson, Serializer v2 round-trip & anti-korupsi,
-- FK evaluator, LimbIK solver, ROM clamp, Animation Engine v3 (Pose = delta,
-- C0 tidak tercemar, loop, easing, vfx_events), dan Composer 10 archetype + lint.
-- Seluruh instance uji dibuat di Folder sementara lalu dihapus otomatis.
-- ══════════════════════════════════════════════════════════════════════

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Kinematics = require(script.Parent:WaitForChild("nv_kinematics"))
local FK = require(script.Parent:WaitForChild("nv_fk"))
local JointLimits = require(script.Parent:WaitForChild("nv_joint_limits"))
local Dispatcher = require(script.Parent:WaitForChild("nv_anim_dispatcher"))
local Serializer = require(script.Parent:WaitForChild("nv_vfx_serializer"))
local Composer = require(script.Parent:WaitForChild("nv_vfx_composer"))
local LintVfx = require(script.Parent:WaitForChild("lint_vfx"))

-- Bangun rig R15 sintetis minimal untuk pengujian tanpa bergantung isi Workspace
local function makeTempR15Rig(parent)
	local model = Instance.new("Model")
	model.Name = "_NV_TestRig_R15"

	local function part(name, size, cf)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Anchored = (name == "HumanoidRootPart")
		p.Parent = model
		return p
	end

	local hrp = part("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0))
	local lt  = part("LowerTorso", Vector3.new(2, 0.8, 1), CFrame.new(0, 2.5, 0))
	local ut  = part("UpperTorso", Vector3.new(2, 1.4, 1), CFrame.new(0, 3.6, 0))
	local hd  = part("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.9, 0))
	local rua = part("RightUpperArm", Vector3.new(1, 1.2, 1), CFrame.new(1.5, 3.7, 0))
	local rla = part("RightLowerArm", Vector3.new(1, 1.1, 1), CFrame.new(1.5, 2.6, 0))
	local rh  = part("RightHand", Vector3.new(0.8, 0.5, 0.8), CFrame.new(1.5, 1.9, 0))
	local lua = part("LeftUpperArm", Vector3.new(1, 1.2, 1), CFrame.new(-1.5, 3.7, 0))
	local lla = part("LeftLowerArm", Vector3.new(1, 1.1, 1), CFrame.new(-1.5, 2.6, 0))
	local lh  = part("LeftHand", Vector3.new(0.8, 0.5, 0.8), CFrame.new(-1.5, 1.9, 0))
	local rul = part("RightUpperLeg", Vector3.new(1, 1.2, 1), CFrame.new(0.5, 1.5, 0))
	local rll = part("RightLowerLeg", Vector3.new(1, 1.1, 1), CFrame.new(0.5, 0.5, 0))
	local rf  = part("RightFoot", Vector3.new(1, 0.4, 1), CFrame.new(0.5, -0.1, 0))
	local lul = part("LeftUpperLeg", Vector3.new(1, 1.2, 1), CFrame.new(-0.5, 1.5, 0))
	local lll = part("LeftLowerLeg", Vector3.new(1, 1.1, 1), CFrame.new(-0.5, 0.5, 0))
	local lf  = part("LeftFoot", Vector3.new(1, 0.4, 1), CFrame.new(-0.5, -0.1, 0))

	local function motor(name, p0, p1, c0Pos, c1Pos)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = CFrame.new(c0Pos)
		m.C1 = CFrame.new(c1Pos)
		m.Parent = p1
		return m
	end

	motor("Root", hrp, lt, Vector3.new(0, -0.5, 0), Vector3.new(0, 0, 0))
	motor("Waist", lt, ut, Vector3.new(0, 0.4, 0), Vector3.new(0, -0.7, 0))
	motor("Neck", ut, hd, Vector3.new(0, 0.7, 0), Vector3.new(0, -0.6, 0))
	motor("RightShoulder", ut, rua, Vector3.new(1.5, 0.5, 0), Vector3.new(0, 0.4, 0))
	motor("RightElbow", rua, rla, Vector3.new(0, -0.6, 0), Vector3.new(0, 0.5, 0))
	motor("RightWrist", rla, rh, Vector3.new(0, -0.55, 0), Vector3.new(0, 0.2, 0))
	motor("LeftShoulder", ut, lua, Vector3.new(-1.5, 0.5, 0), Vector3.new(0, 0.4, 0))
	motor("LeftElbow", lua, lla, Vector3.new(0, -0.6, 0), Vector3.new(0, 0.5, 0))
	motor("LeftWrist", lla, lh, Vector3.new(0, -0.55, 0), Vector3.new(0, 0.2, 0))
	motor("RightHip", lt, rul, Vector3.new(0.5, -0.4, 0), Vector3.new(0, 0.6, 0))
	motor("RightKnee", rul, rll, Vector3.new(0, -0.6, 0), Vector3.new(0, 0.5, 0))
	motor("RightAnkle", rll, rf, Vector3.new(0, -0.55, 0), Vector3.new(0, 0.15, 0))
	motor("LeftHip", lt, lul, Vector3.new(-0.5, -0.4, 0), Vector3.new(0, 0.6, 0))
	motor("LeftKnee", lul, lll, Vector3.new(0, -0.6, 0), Vector3.new(0, 0.5, 0))
	motor("LeftAnkle", lll, lf, Vector3.new(0, -0.55, 0), Vector3.new(0, 0.15, 0))

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.Parent = model

	model.PrimaryPart = hrp
	model.Parent = parent
	return model
end

return function(targetInstance, data, ctx, targetPath)
	local results = {}
	local passed, failed = 0, 0

	local function runTest(name, fn)
		local ok, err = pcall(fn)
		if ok then
			passed += 1
			table.insert(results, { name = name, status = "pass" })
		else
			failed += 1
			table.insert(results, { name = name, status = "fail", error = tostring(err) })
		end
	end

	local tempFolder = Instance.new("Folder")
	tempFolder.Name = "_NVStudio_SelfTest_" .. HttpService:GenerateGUID(false):sub(1, 8)
	tempFolder.Parent = ReplicatedStorage

	local okAll, fatalErr = pcall(function()
		-- Test 1: sanitizeForJson menjaga array dan kedalaman > 5
		runTest("sanitizeForJson_deep_and_array", function()
			assert(ctx and ctx.sanitizeForJson, "ctx.sanitizeForJson tidak tersedia")
			local deep = { a = { b = { c = { d = { e = { f = { g = { 10, 20, 30 } } } } } } } }
			local s = ctx.sanitizeForJson(deep)
			local arr = s.a.b.c.d.e.f.g
			assert(type(arr) == "table" and arr[1] == 10 and arr[3] == 30, "Array di kedalaman 7 hilang atau berubah")
			local json = HttpService:JSONEncode(s)
			assert(not string.find(json, "table: 0x", 1, true), "Masih mengandung table: 0x")
		end)

		-- Test 2: Serializer v2 round-trip + scaling NumberRange + anti-korupsi
		runTest("vfx_serializer_roundtrip_and_scale", function()
			local comp = Composer.compose(tempFolder, { archetype = "slash", name = "RT_Slash", scale = 1.0 })
			assert(comp.status == "success", "Compose gagal")
			local ser1 = Serializer.serialize(comp.root)
			local val = Serializer.validate(ser1)
			assert(val.ok and not val.corrupt, "Serialize hasil tidak valid")

			local target2 = Instance.new("Folder")
			target2.Name = "RT_Out"
			target2.Parent = tempFolder
			local des = Serializer.deserialize(ser1, target2, { scale = 2.0 })
			assert(des.status == "success" and des.createdCount == ser1.nodeCount, "Deserialize count tidak cocok")

			local beamOrig = comp.root:FindFirstChild("SlashCore")
			local beamNew = target2:FindFirstChild("RT_Slash"):FindFirstChild("SlashCore")
			assert(beamNew and beamNew.Attachment0 and beamNew.Attachment0:IsA("Attachment"), "Beam Attachment0 hilang")
			assert(math.abs(beamNew.Width0 - beamOrig.Width0 * 2.0) < 0.01, "Beam Width0 tidak ikut diskalakan")

			local sparkOrig = comp.root:FindFirstChild("Center"):FindFirstChild("SlashSparks")
			local sparkNew = target2:FindFirstChild("RT_Slash"):FindFirstChild("Center"):FindFirstChild("SlashSparks")
			assert(math.abs(sparkNew.Speed.Max - sparkOrig.Speed.Max * 2.0) < 0.05, "NumberRange Speed tidak ikut diskalakan")
		end)

		runTest("vfx_serializer_rejects_corrupt", function()
			local bad = { version = 1, nodes = { ["1"] = { class = "ParticleEmitter", name = "Bad", properties = { Size = { t = "NumberSequence", v = "table: 0x1234" } } } } }
			local des = Serializer.deserialize(bad, tempFolder, {})
			assert(des.status == "error", "Data korup harus mengembalikan error, bukan success")
		end)

		-- Test 3: ROM JointLimits clamp
		runTest("joint_limits_clamp", function()
			local badElbow = CFrame.fromEulerAnglesXYZ(math.rad(-30), 0, 0)
			local clamped, vs = JointLimits.enforce("RightElbow", badElbow, "R15", "clamp", 0)
			assert(#vs > 0, "Siku negatif harus tercatat sebagai pelanggaran")
			local rx = clamped:ToEulerAnglesXYZ()
			assert(math.deg(rx) >= -0.5, "Siku negatif gagal di-clamp ke >= 0")

			local badKnee = CFrame.fromEulerAnglesXYZ(math.rad(40), 0, 0)
			local clampedK, vsK = JointLimits.enforce("RightKnee", badKnee, "R15", "clamp", 0)
			assert(#vsK > 0, "Lutut positif (hiperekstensi) harus tercatat sebagai pelanggaran")
			local kx = clampedK:ToEulerAnglesXYZ()
			assert(math.deg(kx) <= 0.5, "Lutut gagal di-clamp ke <= 0")
		end)

		-- Test 4: Animation Engine v3 (Pose = delta Transform, C0 utuh, loop, vfx_events)
		runTest("animation_engine_delta_and_c0_integrity", function()
			local rig = makeTempR15Rig(tempFolder)
			local info = Kinematics.inspectRig(rig)
			assert(info and info.isR15, "inspectRig gagal")

			local c0Before = {}
			for mName, m in pairs(info.motors) do c0Before[mName] = m.C0 end

			local res = Dispatcher.createAnimation(rig, "melee_slash", {
				clipName = "TestSlash",
				vfx_events = { { time = 0.33, marker_name = "SlashVFX", value = "Emit" } },
			})
			assert(res.status == "success", "createAnimation gagal: " .. tostring(res.error))
			assert(res.result.loop == false, "Serangan tidak boleh loop secara default")

			-- Pastikan C0 TIDAK tersentuh sama sekali
			for mName, m in pairs(info.motors) do
				assert((m.C0.Position - c0Before[mName].Position).Magnitude < 1e-5, "Motor6D.C0 tercemar pada " .. mName)
			end

			-- Pastikan Pose.CFrame berisi delta (tidak mengandung offset C0 RightShoulder = 1.5, 0.5, 0)
			local seq = rig.AnimSaves:FindFirstChild("TestSlash")
			assert(seq, "KeyframeSequence tidak ditemukan")
			local foundMarker = false
			for _, kf in ipairs(seq:GetChildren()) do
				if kf:IsA("Keyframe") then
					if kf:FindFirstChild("SlashVFX") then foundMarker = true end
					local pose = kf:FindFirstChild("RightUpperArm", true)
					if pose and pose:IsA("Pose") then
						assert(pose.CFrame.Position.Magnitude < 0.01, "Pose RightUpperArm tidak boleh membawa translasi C0!")
					end
				end
			end
			assert(foundMarker, "KeyframeMarker vfx_events pada t=0.33 gagal disisipkan!")
		end)

		-- Test 5: FK + LimbIK reachability
		runTest("fk_and_limb_ik", function()
			local rig = makeTempR15Rig(tempFolder)
			local info = Kinematics.inspectRig(rig)
			local goalWorld = info.rootPart.CFrame:PointToWorldSpace(Vector3.new(1.5, 0.2, -1.2))
			local solved, ikInfo = FK.solveLimbDelta(info, {}, "RightArm", goalWorld, nil, 99)
			assert(solved and ikInfo and ikInfo.reachable, "Target dalam jangkauan seharusnya reachable")
			local fkAfter = FK.evaluate(info, solved, info.rootPart.CFrame)
			local wristPos = fkAfter.joints["RightWrist"].Position
			local errDist = (wristPos - goalWorld).Magnitude
			assert(errDist < 0.15, string.format("Error posisi IK terlalu besar: %.3f stud", errDist))
		end)

		-- Test 6: Composer 10 archetype + lint_vfx 0 issues
		runTest("vfx_composer_all_archetypes_lint_clean", function()
			for _, arch in ipairs(Composer.ARCHETYPES) do
				local c = Composer.compose(tempFolder, { archetype = arch, name = "Test_" .. arch })
				assert(c.status == "success", "Gagal compose archetype " .. arch)
				local lint = LintVfx(c.root, nil, ctx, nil)
				assert(lint.status == "success" and #lint.result.issues == 0,
					"Archetype " .. arch .. " memiliki lint issues: " .. table.concat(lint.result.issues or {}, "; "))
			end
		end)
	end)

	pcall(function() tempFolder:Destroy() end)

	if not okAll then
		return { status = "error", error = "Fatal error di run_self_tests: " .. tostring(fatalErr) }
	end

	local errSummary = nil
	if failed > 0 then
		local parts = {}
		for _, r in ipairs(results) do
			if r.status == "fail" then
				table.insert(parts, r.name .. ": " .. tostring(r.error))
			end
		end
		errSummary = string.format("%d dari %d self-test gagal -> %s", failed, passed + failed, table.concat(parts, " | "))
	end

	return {
		status = failed == 0 and "success" or "error",
		result = {
			passed = passed,
			failed = failed,
			total = passed + failed,
			tests = results,
		},
		error = errSummary,
	}
end
