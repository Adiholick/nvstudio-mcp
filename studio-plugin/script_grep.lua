return function(targetInstance, data, ctx, targetPath)
    if not data or data == "" or data == "nil" then
        return { status = "error", error = "Query pencarian tidak boleh kosong." }
    end
    local query = tostring(data)

    local matches = {}
    local matchCount = 0
    local MAX_MATCHES = 50

    local searchableServices = {
        game:GetService("Workspace"),
        game:GetService("ServerScriptService"),
        game:GetService("ReplicatedStorage"),
        game:GetService("StarterPlayer"),
        game:GetService("StarterGui"),
        game:GetService("ServerStorage"),
        game:GetService("Lighting")
    }

    local function searchInScript(scriptObj)
        local success, source = pcall(function() return scriptObj.Source end)
        if not success or not source then return end

        local lines = string.split(source, "\n")
        for i, line in ipairs(lines) do
            -- Coba cari dengan plain text dulu, jika gagal coba pattern
            local found = string.find(line, query, 1, true)
            if not found then
                pcall(function() found = string.find(line, query) end)
            end

            if found then
                table.insert(matches, {
                    script = scriptObj:GetFullName(),
                    line = i,
                    content = string.match(line, "^%s*(.-)%s*$") or line
                })
                matchCount = matchCount + 1
                if matchCount >= MAX_MATCHES then
                    return true
                end
            end
        end
        return false
    end

    local lastYield = os.clock()
    local function maybeYield()
        local now = os.clock()
        if now - lastYield > 0.04 then
            task.wait()
            lastYield = os.clock()
        end
    end

    if targetInstance and targetInstance ~= game then
        local descendants = {}
        pcall(function() descendants = targetInstance:GetDescendants() end)
        for i, desc in ipairs(descendants) do
            if i % 4096 == 0 then maybeYield() end
            if matchCount >= MAX_MATCHES then break end
            if desc:IsA("LuaSourceContainer") then
                if searchInScript(desc) then
                    break
                end
            end
        end
    else
        for _, service in ipairs(searchableServices) do
            local descendants = {}
            pcall(function() descendants = service:GetDescendants() end)
            for i, desc in ipairs(descendants) do
                if i % 4096 == 0 then maybeYield() end
                if matchCount >= MAX_MATCHES then break end
                if desc:IsA("LuaSourceContainer") then
                    if searchInScript(desc) then
                        break
                    end
                end
            end
            if matchCount >= MAX_MATCHES then
                break
            end
        end
    end

    return {
        status = "success",
        result = {
            matches = matches,
            count = matchCount,
            limitReached = (matchCount >= MAX_MATCHES),
        },
    }
end
