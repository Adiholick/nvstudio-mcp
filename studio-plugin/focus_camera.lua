-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: focus_camera (v4)
-- Mengarahkan Workspace.CurrentCamera untuk mem-frame target (rig, VFX,
-- model, atau koordinat) dari sudut sinematik agar developer langsung
-- melihat hasil kerja AI di Viewport Studio.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local activeOrbitConn = nil

local ANGLE_DIRS = {
	front         = Vector3.new(0, 0.22, -1),
	back          = Vector3.new(0, 0.22, 1),
	side          = Vector3.new(1, 0.18, 0),
	left          = Vector3.new(-1, 0.18, 0),
	three_quarter = Vector3.new(0.75, 0.32, -0.85),
	top           = Vector3.new(0, 1, -0.25),
	low_angle     = Vector3.new(0.55, -0.15, -0.9),
}

local function getFocusBounds(inst)
	if inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return cf, size
	elseif inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	elseif inst:IsA("Attachment") then
		return inst.WorldCFrame, Vector3.new(4, 4, 4)
	elseif inst:IsA("Folder") then
		local minP = Vector3.new(math.huge, math.huge, math.huge)
		local maxP = Vector3.new(-math.huge, -math.huge, -math.huge)
		local found = false
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") then
				found = true
				local half = d.Size * 0.5
				minP = minP:Min(d.Position - half)
				maxP = maxP:Max(d.Position + half)
			end
		end
		if found then
			return CFrame.new((minP + maxP) * 0.5), (maxP - minP):Max(Vector3.new(4, 4, 4))
		end
	end
	return nil, nil
end

return function(targetInstance, data, ctx, targetPath)
	local cam = workspace.CurrentCamera
	if not cam then
		return { status = "error", error = "Workspace.CurrentCamera tidak tersedia." }
	end

	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local focusCF, size = nil, Vector3.new(6, 6, 6)
	if targetInstance and targetInstance ~= game then
		focusCF, size = getFocusBounds(targetInstance)
	end
	if not focusCF and type(payload.position) == "table" and #payload.position >= 3 then
		focusCF = CFrame.new(payload.position[1], payload.position[2], payload.position[3])
	end
	if not focusCF then
		return { status = "error", error = "Tidak dapat menentukan posisi fokus dari target: " .. tostring(targetPath) }
	end

	local angleName = string.lower(tostring(payload.angle or "three_quarter"))
	local localDir = (ANGLE_DIRS[angleName] or ANGLE_DIRS.three_quarter).Unit
	local radius = math.max(size.Magnitude * 0.55, 4)
	local dist = tonumber(payload.distance) or (radius * 2.3)

	-- Jika target adalah rig/model berorientasi, arahkan relatif terhadap orientasi depan target
	local worldDir = focusCF:VectorToWorldSpace(localDir).Unit
	local camPos = focusCF.Position + worldDir * dist
	local lookCF = CFrame.lookAt(camPos, focusCF.Position)

	cam.CFrame = lookCF
	cam.Focus = CFrame.new(focusCF.Position)

	-- Hentikan orbit lama sebelum memulai kamera baru
	if activeOrbitConn then
		pcall(function() activeOrbitConn:Disconnect() end)
		activeOrbitConn = nil
	end

	-- Opsional orbit 360° singkat di viewport
	if angleName == "orbit_preview" then
		local dur = math.clamp(tonumber(payload.duration) or 2.5, 0.5, 6.0)
		local startT = os.clock()
		activeOrbitConn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - startT
			if elapsed >= dur then
				if activeOrbitConn then
					activeOrbitConn:Disconnect()
					activeOrbitConn = nil
				end
				cam.CFrame = lookCF
				return
			end
			local theta = (elapsed / dur) * math.pi * 2
			local pos = focusCF.Position + Vector3.new(math.cos(theta) * dist, dist * 0.25, math.sin(theta) * dist)
			cam.CFrame = CFrame.lookAt(pos, focusCF.Position)
		end)
	end

	return {
		status = "success",
		result = {
			target = targetInstance and targetInstance ~= game and targetInstance:GetFullName() or "Position",
			angle = angleName,
			distance = math.floor(dist * 100 + 0.5) / 100,
			cameraPosition = { math.floor(camPos.X * 100) / 100, math.floor(camPos.Y * 100) / 100, math.floor(camPos.Z * 100) / 100 },
			message = string.format("Kamera diarahkan (%s, jarak %.1f stud) ke '%s'.", angleName, dist, targetInstance and targetInstance.Name or "titik target"),
		},
	}
end
