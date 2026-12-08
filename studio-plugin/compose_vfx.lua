-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: compose_vfx (v2)
-- Membangun VFX Instance konkret 5-layer dari archetype + palet warna,
-- lalu otomatis menjalankan lint_vfx untuk umpan balik performa.
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")
local Composer = require(script.Parent:WaitForChild("nv_vfx_composer"))
local LintVfx = require(script.Parent:WaitForChild("lint_vfx"))

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	local ok, err = pcall(function()
		payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
	end)
	if not ok or type(payload) ~= "table" then
		return { status = "error", error = "Format payload compose_vfx tidak valid: " .. tostring(err) }
	end

	local res = Composer.compose(targetInstance, payload)
	if res.status ~= "success" then return res end

	local lint = LintVfx(res.root, nil, ctx, nil)
	res.result.lint = lint and lint.result or nil
	res.result.message = string.format("VFX '%s' (archetype '%s', %d instance) dibuat di '%s' (lint score: %d/100).",
		res.result.name, res.result.archetype, res.result.createdCount, res.result.path,
		res.result.lint and res.result.lint.score or 100)
	return { status = "success", result = res.result }
end
