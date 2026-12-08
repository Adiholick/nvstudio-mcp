-- ══════════════════════════════════════════════════════════════════════
-- NVStudio Subsystem: nv_facs_expressions (v4)
-- Pustaka ekspresi wajah FACS resmi untuk Dynamic Head (`FaceControls`).
-- Seluruh nama properti terverifikasi dari Roblox Creator Docs (`FaceControls`).
-- Nilai berada pada rentang [0, 1].
-- ══════════════════════════════════════════════════════════════════════

local FACS = {}

FACS.PRESETS = {
	neutral = {},
	angry = {
		Corrugator = 0.85,
		LeftBrowLowerer = 0.8, RightBrowLowerer = 0.8,
		LeftNoseWrinkler = 0.45, RightNoseWrinkler = 0.45,
		LeftLipCornerDown = 0.4, RightLipCornerDown = 0.4,
		LipPresser = 0.5,
	},
	battle_shout = {
		Corrugator = 0.9,
		LeftBrowLowerer = 0.75, RightBrowLowerer = 0.75,
		JawDrop = 0.85,
		LeftUpperLipRaiser = 0.55, RightUpperLipRaiser = 0.55,
		LeftLowerLipDepressor = 0.65, RightLowerLipDepressor = 0.65,
		LeftNoseWrinkler = 0.5, RightNoseWrinkler = 0.5,
	},
	focused = {
		Corrugator = 0.45,
		LeftBrowLowerer = 0.35, RightBrowLowerer = 0.35,
		LeftCheekRaiser = 0.3, RightCheekRaiser = 0.3,
		LipPresser = 0.35,
	},
	pain = {
		LeftEyeClosed = 0.85, RightEyeClosed = 0.85,
		Corrugator = 0.8,
		LeftNoseWrinkler = 0.7, RightNoseWrinkler = 0.7,
		JawDrop = 0.4,
		LeftLipStretcher = 0.6, RightLipStretcher = 0.6,
	},
	shock = {
		LeftInnerBrowRaiser = 0.9, RightInnerBrowRaiser = 0.9,
		LeftOuterBrowRaiser = 0.85, RightOuterBrowRaiser = 0.85,
		LeftEyeUpperLidRaiser = 0.8, RightEyeUpperLidRaiser = 0.8,
		JawDrop = 0.75,
		Funneler = 0.45,
	},
	smirk = {
		RightLipCornerPuller = 0.75,
		LeftLipCornerPuller = 0.15,
		RightCheekRaiser = 0.4,
		LeftBrowLowerer = 0.2,
	},
	happy = {
		LeftLipCornerPuller = 0.85, RightLipCornerPuller = 0.85,
		LeftCheekRaiser = 0.65, RightCheekRaiser = 0.65,
		JawDrop = 0.25,
	},
	blink = {
		LeftEyeClosed = 1.0,
		RightEyeClosed = 1.0,
	},
}

-- Pemetaan default ekspresi wajah per aksi animasi (jika user tidak mengisi manual)
FACS.ACTION_DEFAULT = {
	melee_slash = "angry",
	heavy_slash = "battle_shout",
	punch = "angry",
	kick = "battle_shout",
	combo_3hit = "battle_shout",
	cast_spell = "focused",
	hit_reaction = "pain",
	death = "pain",
	wave = "happy",
	block = "focused",
	dash = "focused",
	idle_breath = "blink",
}

function FACS.getPreset(name)
	return FACS.PRESETS[string.lower(tostring(name or ""))]
end

function FACS.listNames()
	local out = {}
	for k in pairs(FACS.PRESETS) do table.insert(out, k) end
	table.sort(out)
	return out
end

function FACS.findFaceControls(model)
	if not model then return nil end
	return model:FindFirstChildWhichIsA("FaceControls", true)
end

-- Terapkan snapshot ekspresi ke FaceControls rig (skala 0..1)
function FACS.applyExpression(model, presetName, weight)
	local fc = FACS.findFaceControls(model)
	if not fc then return false end
	local preset = FACS.getPreset(presetName)
	if not preset then return false end
	local w = math.clamp(tonumber(weight) or 1, 0, 1)
	for prop, val in pairs(preset) do
		pcall(function() (fc :: any)[prop] = math.clamp(val * w, 0, 1) end)
	end
	return true
end

function FACS.resetExpression(model)
	local fc = FACS.findFaceControls(model)
	if not fc then return false end
	local allProps = {}
	for _, p in pairs(FACS.PRESETS) do
		for prop in pairs(p) do allProps[prop] = true end
	end
	for prop in pairs(allProps) do
		pcall(function() (fc :: any)[prop] = 0 end)
	end
	return true
end

-- Buat jadwal track FACS (array { time, values = { prop = float } }) sepanjang durasi animasi
function FACS.buildExpressionTrack(expressionName, duration)
	local name = string.lower(tostring(expressionName or ""))
	local preset = FACS.getPreset(name)
	if not preset or next(preset) == nil then return nil end
	local dur = math.max(0.1, tonumber(duration) or 1.0)

	if name == "blink" then
		-- Kedip singkat alami di tengah siklus idle
		local tMid = dur * 0.5
		return {
			{ time = 0, values = { LeftEyeClosed = 0, RightEyeClosed = 0 } },
			{ time = math.max(0.05, tMid - 0.08), values = { LeftEyeClosed = 0, RightEyeClosed = 0 } },
			{ time = tMid, values = { LeftEyeClosed = 1, RightEyeClosed = 1 } },
			{ time = math.min(dur - 0.05, tMid + 0.1), values = { LeftEyeClosed = 0, RightEyeClosed = 0 } },
			{ time = dur, values = { LeftEyeClosed = 0, RightEyeClosed = 0 } },
		}
	end

	local zero = {}
	for k in pairs(preset) do zero[k] = 0 end
	return {
		{ time = 0, values = zero },
		{ time = dur * 0.25, values = preset },
		{ time = dur * 0.72, values = preset },
		{ time = dur, values = zero },
	}
end

return FACS
