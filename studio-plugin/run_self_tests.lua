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
local CurveBuilder = require(script.Parent:WaitForChild("nv_curve_builder"))
local SpringDynamics = require(script.Parent:WaitForChild("nv_spring_dynamics"))
local FABRIK = require(script.Parent:WaitForChild("nv_fabrik_ik"))
local BlendAnim = require(script.Parent:WaitForChild("blend_animations"))
local ComposeSeq = require(script.Parent:WaitForChild("compose_vfx_sequence"))
local InspectAnim = require(script.Parent:WaitForChild("inspect_animation"))
local SecurityScanner = require(script.Parent:WaitForChild("security_scanner"))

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

		runTest("vfx_serializer_blocks_script_class", function()
			local badClass = {
				version = 2,
				rootName = "BadClass",
				nodes = {
					{ class = "Script", name = "Injected", properties = { Name = "Injected", Source = "print(1)" } },
				},
			}
			local des = Serializer.deserialize(badClass, tempFolder, {})
			assert(des.status == "error" and des.createdCount == 0, "Class Script harus ditolak oleh deserializer VFX")
		end)

		runTest("security_scanner_detects_backdoor_and_iplogger", function()
			local scr = Instance.new("Script")
			scr.Name = "NormalName"
			scr.Source = "local x = require(12345678)\nlocal u = 'https://webhook.site/abc'"
			scr.Parent = tempFolder
			local scanRes = SecurityScanner.scanInstance(scr, true)
			assert(scanRes.riskLevel == "DANGEROUS" and scanRes.highThreats >= 2,
				"SecurityScanner harus mendeteksi BACKDOOR_REQUIRE dan IP_LOGGER")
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

		-- Test 7 (v4): CurveAnimation + FACS FaceControls round-trip
		runTest("v4_curve_animation_and_facs", function()
			local rig = makeTempR15Rig(tempFolder)
			local info = Kinematics.inspectRig(rig)
			local res = Dispatcher.createAnimation(rig, "heavy_slash", {
				clipName = "CurveSlash",
				format = "CurveAnimation",
				expression = "battle_shout",
			})
			assert(res.status == "success" and res.result.format == "CurveAnimation", "CurveAnimation gagal dibuat")
			local curveAnim = rig.AnimSaves:FindFirstChild("CurveSlash")
			assert(curveAnim and curveAnim:IsA("CurveAnimation"), "Instance bukan CurveAnimation")
			assert(curveAnim:FindFirstChild("FaceControls", true) ~= nil, "FaceControls FACS hilang")
			local dur = CurveBuilder.getCurveMetadata(curveAnim)
			assert(dur > 0.5, "Durasi CurveAnimation terlalu kecil")
			local sampled, facs = CurveBuilder.sampleCurveAtTime(info, curveAnim, dur * 0.4)
			assert(sampled["RightShoulder"] ~= nil, "Sampling RightShoulder gagal")
			assert(facs["JawDrop"] and facs["JawDrop"] > 0.1, "Sampling FACS JawDrop gagal")
			-- Regresi Bug #1: inspect_animation wajib membaca CurveAnimation (>0 keyframe)
			local insp = InspectAnim(rig, { clip = "CurveSlash" }, ctx, rig:GetFullName())
			assert(insp.status == "success" and insp.result.keyframeCount > 0 and insp.result.format == "CurveAnimation",
				"inspect_animation gagal membaca CurveAnimation")
		end)

		-- Test 8 (v4): Spring-Damper physics baker konvergen (bebas NaN / ledakan)
		runTest("v4_spring_dynamics_convergence", function()
			local stepInput = {}
			for i = 1, 60 do stepInput[i] = i < 10 and 0 or 1.0 end
			local out = SpringDynamics.simulateChannel(stepInput, 1 / 30, 3.0, 0.6, 0.5)
			assert(#out == 60, "Jumlah sampel tidak cocok")
			for i = 1, 60 do
				assert(out[i] == out[i] and math.abs(out[i]) < 5, "Spring tidak stabil pada sampel " .. i)
			end
			assert(math.abs(out[60] - 1.0) < 0.08, "Spring tidak konvergen ke target 1.0: " .. tostring(out[60]))
		end)

		-- Test 9 (v4): Multi-Bone FABRIK IK (Waist -> RightShoulder -> RightElbow)
		runTest("v4_fabrik_multibone_ik", function()
			local rig = makeTempR15Rig(tempFolder)
			local info = Kinematics.inspectRig(rig)
			local goalWorld = info.rootPart.CFrame:PointToWorldSpace(Vector3.new(1.4, 0.4, -1.3))
			local solved, fInfo = FABRIK.solveChainDelta(info, {}, { "Waist", "RightShoulder", "RightElbow" }, goalWorld, { limits_mode = "clamp" })
			assert(solved and solved["RightShoulder"] and solved["RightElbow"], "FABRIK gagal menghasilkan delta")
			assert(fInfo.residualStuds < 0.4, "Residual FABRIK terlalu besar: " .. tostring(fInfo.residualStuds))
		end)

		-- Test 10 (v4): Body-Mask Blending (run_cycle + melee_slash -> run_slash)
		runTest("v4_body_mask_blending", function()
			local rig = makeTempR15Rig(tempFolder)
			assert(Dispatcher.createAnimation(rig, "run_cycle", { clipName = "BaseRun" }).status == "success")
			assert(Dispatcher.createAnimation(rig, "melee_slash", { clipName = "OverSlash" }).status == "success")
			local blendRes = BlendAnim(rig, {
				base_clip = "BaseRun",
				overlay_clip = "OverSlash",
				mask = "upper_body",
				output_clip = "RunSlash",
			}, ctx, rig:GetFullName())
			assert(blendRes.status == "success", "blend_animations gagal: " .. tostring(blendRes.error))
			assert(rig.AnimSaves:FindFirstChild("RunSlash") ~= nil, "Clip RunSlash tidak tersimpan")
		end)

		-- Test 11 (v4): Multi-Stage VFX Choreography Sequence + Mesh Layers + Lint
		runTest("v4_vfx_sequence_and_mesh_layers", function()
			local seqRes = ComposeSeq(tempFolder, {
				name = "TestDomainSlash",
				element = "lightning",
				stages = {
					{ t = 0.0, archetype = "charge_up", duration = 0.3 },
					{ t = 0.3, archetype = "slash", duration = 0.4, mesh_layer = "crescent_arc", flash_bloom = 1.6 },
					{ t = 0.4, archetype = "shockwave_ring", duration = 0.5, mesh_layer = "ground_crater", offset = { 10, 5, 0 } },
				},
			}, ctx, tempFolder:GetFullName())
			assert(seqRes.status == "success", "compose_vfx_sequence gagal: " .. tostring(seqRes.error))
			assert(seqRes.result.stageCount == 3, "Stage count harus 3")
			assert(seqRes.result.lint and #seqRes.result.lint.issues == 0, "VFX sequence punya lint issues")
			-- Regresi Bug #2: part mesh_layer harus berada di dekat offset (10, 5, 0), bukan tertinggal di (0,0,0)
			local rock = tempFolder:FindFirstChild("CraterRock_1", true)
			assert(rock and rock:IsA("BasePart") and (rock.Position - Vector3.new(10, 5, 0)).Magnitude < 6,
				"MeshLayer CraterRock_1 tertinggal di origin dan tidak mengikuti offset stage!")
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
