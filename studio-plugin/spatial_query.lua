-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: spatial_query (v4)
-- Orientasi spasial 3D di Roblox Studio:
--   - raycast     : tembak ray dari origin ke direction, kembalikan hit part/pos/normal/distance
--   - bounds_check: cek bounding box target, jarak ke lantai, & objek yang bertabrakan
--   - ground_snap : geser Model/BasePart tepat menapak permukaan di bawahnya
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local function r3(n) return math.floor(n * 1000 + 0.5) / 1000 end
local function vecArr(v) return { r3(v.X), r3(v.Y), r3(v.Z) } end

local function getBounds(inst)
	if inst:IsA("Model") then
		return inst:GetBoundingBox()
	elseif inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	end
	return nil, nil
end

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local action = string.lower(tostring(payload.action or "bounds_check"))

	if action == "raycast" then
		local o = payload.origin
		local d = payload.direction
		if type(o) ~= "table" or #o < 3 or type(d) ~= "table" or #d < 3 then
			return { status = "error", error = "Action 'raycast' memerlukan 'origin' [X,Y,Z] dan 'direction' [dX,dY,dZ]." }
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local filter = {}
		if targetInstance and targetInstance ~= game and payload.ignore_target ~= false then
			table.insert(filter, targetInstance)
		end
		params.FilterDescendantsInstances = filter

		local origin = Vector3.new(tonumber(o[1]) or 0, tonumber(o[2]) or 0, tonumber(o[3]) or 0)
		local dir = Vector3.new(tonumber(d[1]) or 0, tonumber(d[2]) or -100, tonumber(d[3]) or 0)
		local hit = workspace:Raycast(origin, dir, params)
		if not hit then
			return { status = "success", result = { hit = false, origin = vecArr(origin), direction = vecArr(dir) } }
		end
		return {
			status = "success",
			result = {
				hit = true,
				instance = hit.Instance:GetFullName(),
				className = hit.Instance.ClassName,
				material = hit.Material.Name,
				position = vecArr(hit.Position),
				normal = vecArr(hit.Normal),
				distance = r3(hit.Distance),
			},
		}
	end

	if not targetInstance or targetInstance == game then
		return { status = "error", error = "Target Model/BasePart wajib diisi untuk action '" .. action .. "'." }
	end

	local cf, size = getBounds(targetInstance)
	if not cf or not size then
		return { status = "error", error = "Target bukan Model atau BasePart: " .. targetInstance:GetFullName() }
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { targetInstance }

	local bottomY = cf.Position.Y - size.Y * 0.5
	local rayOrigin = Vector3.new(cf.Position.X, cf.Position.Y, cf.Position.Z)
	local groundHit = workspace:Raycast(rayOrigin, Vector3.new(0, -(size.Y * 0.5 + 200), 0), rayParams)
	local gapToGround = groundHit and r3(bottomY - groundHit.Position.Y) or nil

	if action == "ground_snap" then
		if not groundHit then
			return { status = "error", error = "Tidak ditemukan permukaan/lantai di bawah '" .. targetInstance:GetFullName() .. "' dalam jarak 200 stud." }
		end
		local yOffset = tonumber(payload.y_offset) or 0
		local deltaY = (groundHit.Position.Y + yOffset) - bottomY
		local recId = nil
		if ctx and ctx.activeTransaction then
			table.insert(ctx.activeTransaction.commands, "spatial_query:ground_snap")
		else
			local okRec, rid = pcall(function()
				return ChangeHistoryService:TryBeginRecording("NV_ground_snap", "NVStudio AI: ground_snap")
			end)
			if okRec then recId = rid end
		end
		if targetInstance:IsA("Model") then
			targetInstance:PivotTo(targetInstance:GetPivot() + Vector3.new(0, deltaY, 0))
		else
			targetInstance.CFrame = targetInstance.CFrame + Vector3.new(0, deltaY, 0)
		end
		if recId then
			pcall(function() ChangeHistoryService:FinishRecording(recId, Enum.FinishRecordingOperation.Commit) end)
			if ctx then ctx.lastWaypoint = "NV_ground_snap" end
		end
		return {
			status = "success",
			result = {
				target = targetInstance:GetFullName(),
				groundInstance = groundHit.Instance:GetFullName(),
				groundY = r3(groundHit.Position.Y),
				shiftedY = r3(deltaY),
				message = string.format("'%s' disejajarkan ke '%s' (geser Y = %.3f stud).",
					targetInstance.Name, groundHit.Instance.Name, deltaY),
			},
		}
	end

	-- bounds_check
	local ovParams = OverlapParams.new()
	ovParams.FilterType = Enum.RaycastFilterType.Exclude
	ovParams.FilterDescendantsInstances = { targetInstance }
	local overlapping = {}
	local okOv, hits = pcall(function()
		return workspace:GetPartBoundsInBox(cf, size * 0.98, ovParams)
	end)
	if okOv and hits then
		for i = 1, math.min(20, #hits) do
			table.insert(overlapping, { path = hits[i]:GetFullName(), className = hits[i].ClassName })
		end
	end

	return {
		status = "success",
		result = {
			target = targetInstance:GetFullName(),
			center = vecArr(cf.Position),
			size = vecArr(size),
			bottomY = r3(bottomY),
			topY = r3(cf.Position.Y + size.Y * 0.5),
			ground = groundHit and {
				instance = groundHit.Instance:GetFullName(),
				groundY = r3(groundHit.Position.Y),
				gapStuds = gapToGround,
				status = math.abs(gapToGround) <= 0.05 and "grounded" or (gapToGround > 0 and "floating" or "penetrating"),
			} or nil,
			overlappingCount = #overlapping,
			overlapping = overlapping,
		},
	}
end
