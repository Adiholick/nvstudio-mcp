-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_motion_generator (v3)
-- Facade kompatibel mundur di atas nv_motion_recipes + nv_curves.
-- Semua pose yang dikembalikan adalah DELTA Motor6D.Transform (bukan C0).
-- ══════════════════════════════════════════════════════════════════════

local Curves = require(script.Parent:WaitForChild("nv_curves"))
local Recipes = require(script.Parent:WaitForChild("nv_motion_recipes"))

local MotionGenerator = {}

function MotionGenerator.generateWalkCycle(rigInfo, options)
	local kfs = Recipes.generate("walk_cycle", rigInfo, options)
	return kfs or {}
end

function MotionGenerator.generateMeleeSlash(rigInfo, options)
	local kfs = Recipes.generate("melee_slash", rigInfo, options)
	return kfs or {}
end

function MotionGenerator.generatePunch(rigInfo, options)
	local kfs = Recipes.generate("punch", rigInfo, options)
	return kfs or {}
end

function MotionGenerator.generateIdle(rigInfo, options)
	local kfs = Recipes.generate("idle_breath", rigInfo, options)
	return kfs or {}
end

function MotionGenerator.generateFromRecipe(action, rigInfo, options)
	return Recipes.generate(action, rigInfo, options)
end

function MotionGenerator.listActions()
	return Recipes.listActions()
end

-- Evaluasi pose pada timestamp t (detik) dengan SLERP + kurva easing
function MotionGenerator.sampleAtTime(keyframes, timeSec, defaultEasing)
	if #keyframes == 0 then return {} end
	table.sort(keyframes, function(a, b) return a.time < b.time end)
	local totalDur = keyframes[#keyframes].time
	local t = math.clamp(timeSec, 0, totalDur)

	local kA, kB = keyframes[1], keyframes[#keyframes]
	for i = 1, #keyframes - 1 do
		if t >= keyframes[i].time and t <= keyframes[i + 1].time then
			kA = keyframes[i]
			kB = keyframes[i + 1]
			break
		end
	end

	local segDur = kB.time - kA.time
	local rawAlpha = segDur > 1e-5 and ((t - kA.time) / segDur) or 0
	local easing = kA.ease or defaultEasing or "QuadInOut"
	if easing == "CubicV2" then easing = "CubicInOut" end
	local curvedAlpha = Curves.evaluate(easing, rawAlpha)

	local allMotors = {}
	for mName in pairs(kA.poses) do allMotors[mName] = true end
	for mName in pairs(kB.poses) do allMotors[mName] = true end

	local out = {}
	for mName in pairs(allMotors) do
		local cfA = kA.poses[mName] or CFrame.identity
		local cfB = kB.poses[mName] or CFrame.identity
		out[mName] = Curves.slerp(cfA, cfB, curvedAlpha)
	end
	return out
end

-- Dense sampler untuk scrubbing / ekspor frame-by-frame
function MotionGenerator.sampleSequence(keyframes, fps, easing)
	if #keyframes == 0 then return {} end
	table.sort(keyframes, function(a, b) return a.time < b.time end)
	local totalDuration = keyframes[#keyframes].time
	local totalFrames = math.max(1, math.floor(totalDuration * (fps or 30)))
	local sampled = {}
	for f = 0, totalFrames do
		local curTime = (f / totalFrames) * totalDuration
		sampled[f] = MotionGenerator.sampleAtTime(keyframes, curTime, easing)
	end
	return sampled
end

return MotionGenerator
