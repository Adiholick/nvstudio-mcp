-- ══════════════════════════════════════════════════════════════════════
-- Skill Module: analyze_script_graph (v4)
-- Menganalisis arsitektur skrip seluruh place dalam 1 panggilan:
--   - Peta require(...) antar Script/LocalScript/ModuleScript
--   - Deteksi circular require & ModuleScript yatim (tidak pernah di-require)
--   - Peta RemoteEvent & RemoteFunction (caller vs listener + remote yatim)
-- ══════════════════════════════════════════════════════════════════════

local HttpService = game:GetService("HttpService")

local DEFAULT_SERVICES = {
	"Workspace", "ServerScriptService", "ServerStorage",
	"ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterGui",
}

return function(targetInstance, data, ctx, targetPath)
	local payload = {}
	pcall(function()
		if data and data ~= "" then
			payload = type(data) == "table" and data or HttpService:JSONDecode(tostring(data))
		end
	end)

	local roots = {}
	if targetInstance and targetInstance ~= game then
		table.insert(roots, targetInstance)
	else
		for _, svcName in ipairs(DEFAULT_SERVICES) do
			local ok, svc = pcall(function() return game:GetService(svcName) end)
			if ok and svc then table.insert(roots, svc) end
		end
	end

	local scripts = {}
	local modulesByName = {}
	local remotes = {} -- name -> { path, className, callers={}, listeners={} }

	local count = 0
	local lastYield = os.clock()
	local function maybeYield()
		local now = os.clock()
		if now - lastYield > 0.04 then
			task.wait()
			lastYield = os.clock()
		end
	end

	local function scan(root)
		for _, desc in ipairs(root:GetDescendants()) do
			count += 1
			if count % 4096 == 0 then maybeYield() end
			if desc:IsA("LuaSourceContainer") then
				table.insert(scripts, desc)
				if desc:IsA("ModuleScript") then
					modulesByName[desc.Name] = modulesByName[desc.Name] or {}
					table.insert(modulesByName[desc.Name], desc:GetFullName())
				end
			elseif desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction") or desc:IsA("UnreliableRemoteEvent") then
				remotes[desc.Name] = remotes[desc.Name] or {
					name = desc.Name,
					path = desc:GetFullName(),
					className = desc.ClassName,
					callers = {},
					listeners = {},
				}
			end
		end
	end
	for _, r in ipairs(roots) do pcall(scan, r) end

	local requireEdges = {}
	local requiredModuleNames = {}
	local adj = {}

	local function hasAnyRemoteKeyword(s)
		return string.find(s, "FireServer", 1, true)
			or string.find(s, "FireClient", 1, true)
			or string.find(s, "FireAllClients", 1, true)
			or string.find(s, "InvokeServer", 1, true)
			or string.find(s, "InvokeClient", 1, true)
			or string.find(s, "OnServerEvent", 1, true)
			or string.find(s, "OnClientEvent", 1, true)
			or string.find(s, "OnServerInvoke", 1, true)
			or string.find(s, "OnClientInvoke", 1, true)
	end

	for scrIdx, scr in ipairs(scripts) do
		if scrIdx % 25 == 0 then maybeYield() end
		local okSrc, src = pcall(function() return scr.Source end)
		if okSrc and type(src) == "string" and src ~= "" then
			local scrPath = scr:GetFullName()
			local myReqs = {}
			-- Cari pola require(...) hanya jika kata 'require' ada di source
			if string.find(src, "require", 1, true) then
				for expr in string.gmatch(src, "require%s*%(([^%)\n]+)%)") do
					local targetName = string.match(expr, '["\']([%w_]+)["\']%s*%)?$')
						or string.match(expr, "%.([%w_]+)%s*$")
						or string.match(expr, "([%w_]+)%s*$")
					if targetName and targetName ~= "" then
						requiredModuleNames[targetName] = true
						table.insert(myReqs, { raw = string.sub(expr, 1, 80), targetName = targetName })
						-- Resolusi ke full path bila unik agar skrip bernama sama di folder berbeda tidak bertabrakan
						local resolvedPaths = modulesByName[targetName]
						local targetNode = (resolvedPaths and #resolvedPaths == 1) and resolvedPaths[1] or targetName
						adj[scrPath] = adj[scrPath] or {}
						adj[scrPath][targetNode] = true
					end
				end
			end
			if #myReqs > 0 then
				table.insert(requireEdges, { script = scrPath, className = scr.ClassName, requires = myReqs })
			end

			-- Cari pemanggilan & listener RemoteEvent / RemoteFunction hanya bila skrip memakai API remote
			if next(remotes) ~= nil and hasAnyRemoteKeyword(src) then
				local lines = string.split(src, "\n")
				for rName, info in pairs(remotes) do
					if string.find(src, rName, 1, true) then
						-- Cari alias variabel lokal yang menunjuk ke remote ini
						local aliases = { [rName] = true }
						for _, ln in ipairs(lines) do
							if string.find(ln, rName, 1, true) then
								local varName = string.match(ln, "local%s+([%w_]+)%s*=")
								if varName then aliases[varName] = true end
							end
						end

						local isCaller, isListener = false, false
						for _, ln in ipairs(lines) do
							for alias in pairs(aliases) do
								if string.find(ln, alias, 1, true) then
									if string.find(ln, ":FireServer", 1, true) or string.find(ln, ":FireClient", 1, true)
										or string.find(ln, ":FireAllClients", 1, true) or string.find(ln, ":InvokeServer", 1, true)
										or string.find(ln, ":InvokeClient", 1, true) then
										isCaller = true
									end
									if string.find(ln, ".OnServerEvent", 1, true) or string.find(ln, ".OnClientEvent", 1, true)
										or string.find(ln, ".OnServerInvoke", 1, true) or string.find(ln, ".OnClientInvoke", 1, true) then
										isListener = true
									end
								end
							end
							if isCaller and isListener then break end
						end
						if isCaller then table.insert(info.callers, scrPath) end
						if isListener then table.insert(info.listeners, scrPath) end
					end
				end
			end
		end
	end

	-- Deteksi circular require (DFS pada graf nama modul)
	local cycles = {}
	local visited, stack = {}, {}
	local function dfs(node, trail)
		visited[node] = true
		stack[node] = true
		for nxt in pairs(adj[node] or {}) do
			if not visited[nxt] then
				dfs(nxt, trail .. " -> " .. nxt)
			elseif stack[nxt] then
				table.insert(cycles, trail .. " -> " .. nxt)
			end
		end
		stack[node] = false
	end
	for node in pairs(adj) do
		if not visited[node] then dfs(node, node) end
	end

	-- Module yatim (tidak ada yang require)
	local orphanModules = {}
	for mName, paths in pairs(modulesByName) do
		if not requiredModuleNames[mName] then
			for _, p in ipairs(paths) do table.insert(orphanModules, p) end
		end
	end

	-- Remote tanpa caller atau tanpa listener
	local remoteList = {}
	local remoteWarnings = {}
	for _, info in pairs(remotes) do
		table.insert(remoteList, info)
		if #info.callers > 0 and #info.listeners == 0 then
			table.insert(remoteWarnings, string.format("Remote '%s' dipanggil (%d script) tapi tidak memiliki listener!", info.name, #info.callers))
		elseif #info.listeners > 0 and #info.callers == 0 then
			table.insert(remoteWarnings, string.format("Remote '%s' punya listener (%d script) tapi tidak pernah dipanggil.", info.name, #info.listeners))
		end
	end

	return {
		status = "success",
		result = {
			totalScripts = #scripts,
			totalRemotes = #remoteList,
			requireEdgesCount = #requireEdges,
			requireEdges = requireEdges,
			circularRequires = cycles,
			orphanModules = orphanModules,
			remotes = remoteList,
			remoteWarnings = remoteWarnings,
		},
	}
end
