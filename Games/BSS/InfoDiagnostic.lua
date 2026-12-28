-- Starclipse X | Bee Swarm Simulator | compact Info diagnostics
-- Clipboard receives a short summary. Full scan is saved as a TXT file when writefile is available.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LogService = game:GetService("LogService")

local ENV = (getgenv and getgenv()) or _G
local FULL, SUMMARY = {}, {}
local MAX_FULL_LINES, MAX_SUMMARY_LINES = 2400, 220
local MAX_CHILDREN = 220
local MAX_VALUE_MATCHES = 100

local function add(line, important)
    line = tostring(line)
    if #FULL < MAX_FULL_LINES then FULL[#FULL + 1] = line end
    if important and #SUMMARY < MAX_SUMMARY_LINES then
        SUMMARY[#SUMMARY + 1] = line
    end
    pcall(print, line)
end

local function pathOf(obj)
    local ok, value = pcall(function() return obj:GetFullName() end)
    return ok and value or tostring(obj)
end

local function valueOf(obj)
    local ok, value = pcall(function()
        if obj:IsA("ValueBase") then return tostring(obj.Value) end
        return nil
    end)
    return ok and value or nil
end

local function section(name)
    add("\n========== " .. name .. " ==========", true)
end

local function inspectTree(root, maxDepth, filter, label)
    if not root then add(label .. ": root missing", true) return end
    local visited, matches = 0, 0
    local function walk(node, depth)
        if visited >= MAX_CHILDREN then return end
        local ok, children = pcall(function() return node:GetChildren() end)
        if not ok then return end
        for _, child in ipairs(children) do
            if visited >= MAX_CHILDREN then break end
            visited = visited + 1
            local name, class = string.lower(child.Name), child.ClassName
            local matched = false
            local okFilter, result = pcall(function()
                return filter(name, string.lower(class), child)
            end)
            matched = okFilter and result
            if matched then
                matches = matches + 1
                local val = valueOf(child)
                add(pathOf(child) .. " <" .. class .. ">" ..
                    (val ~= nil and (" = " .. val) or ""), true)
            end
            if depth < maxDepth then walk(child, depth + 1) end
        end
    end
    walk(root, 1)
    add("[" .. label .. ": " .. matches .. " matches / " .. visited .. " nodes checked]", true)
end

local function saveFull()
    if type(ENV.writefile) == "function" then
        local ok, err = pcall(ENV.writefile, "Starclipse_BSS_Diagnostic_FULL.txt",
            table.concat(FULL, "\n"))
        if ok then return "Full report saved: Starclipse_BSS_Diagnostic_FULL.txt" end
        return "Full report save failed: " .. tostring(err)
    end
    return "writefile unavailable; only compact summary can be shared"
end

local function copySummary(status)
    local body = table.concat(SUMMARY, "\n")
    body = body .. "\n\nSTATUS: " .. tostring(status)
    body = body .. "\n" .. saveFull()
    local setters = { ENV.setclipboard, ENV.toclipboard, setclipboard, toclipboard }
    for _, fn in pairs(setters) do
        if type(fn) == "function" then
            local ok = pcall(fn, body)
            if ok then
                pcall(print, "[Starclipse BSS] COMPACT SUMMARY COPIED")
                return
            end
        end
    end
    pcall(print, "[Starclipse BSS] Clipboard unavailable. " .. saveFull())
end

local function run()
    local player = Players.LocalPlayer
    section("SESSION")
    add("PlaceId=" .. tostring(game.PlaceId) .. " | GameId=" .. tostring(game.GameId), true)
    add("Player=" .. tostring(player and player.Name) .. " | UserId=" ..
        tostring(player and player.UserId), true)
    add("Executor=" .. tostring(identifyexecutor and identifyexecutor() or "unknown"), true)

    section("PLAYER HIVE - DYNAMIC HIVE1 TO HIVE6")
    local hiveRef = player and player:FindFirstChild("Honeycomb")
    local hive = nil
    if hiveRef and hiveRef:IsA("ObjectValue") then
        local ok, value = pcall(function() return hiveRef.Value end)
        if ok then hive = value end
        add("Player.Honeycomb = " .. tostring(hive and pathOf(hive) or "nil"), true)
    else
        add("Player.Honeycomb ObjectValue missing", true)
    end

    if not hive then
        add("Assigned hive could not be resolved; scanning Workspace.Honeycombs Hive1-Hive6", true)
        local allHives = Workspace:FindFirstChild("Honeycombs")
        if allHives then
            for i = 1, 6 do
                local candidate = allHives:FindFirstChild("Hive" .. i)
                if candidate then add("Found " .. pathOf(candidate), true) end
            end
        end
    else
        local cellsFolder = hive:FindFirstChild("Cells")
        if not cellsFolder then
            add("Assigned hive has no Cells folder", true)
        else
            local cells = cellsFolder:GetChildren()
            local occupied, listed = 0, 0
            add("Hive cell count = " .. tostring(#cells), true)
            for _, cell in ipairs(cells) do
                local beeRef = cell:FindFirstChild("Bee")
                local bee = nil
                if beeRef and beeRef:IsA("ObjectValue") then
                    local ok, value = pcall(function() return beeRef.Value end)
                    if ok then bee = value end
                end
                if bee then
                    occupied = occupied + 1
                    add("OCCUPIED CELL: " .. pathOf(cell), true)
                    add("  Bee -> " .. pathOf(bee) .. " <" .. bee.ClassName .. ">", true)
                    local beequip = cell:FindFirstChild("BeequipType")
                    if beequip and beequip:IsA("ValueBase") then
                        add("  BeequipType = " .. tostring(beequip.Value), true)
                    end
                    local okDesc, descendants = pcall(function() return bee:GetDescendants() end)
                    if okDesc then
                        for _, item in ipairs(descendants) do
                            if item:IsA("ValueBase") then
                                add("  BEE DATA: " .. pathOf(item) .. " = " .. tostring(item.Value)
                                    .. " <" .. item.ClassName .. ">", true)
                            end
                        end
                    end
                    local okCell, cellDesc = pcall(function() return cell:GetDescendants() end)
                    if okCell then
                        for _, item in ipairs(cellDesc) do
                            if item:IsA("ValueBase") and item ~= beeRef then
                                add("  CELL DATA: " .. pathOf(item) .. " = " .. tostring(item.Value)
                                    .. " <" .. item.ClassName .. ">", true)
                            end
                        end
                    end
                end
                listed = listed + 1
            end
            add("Occupied cells = " .. tostring(occupied) .. " / " .. tostring(listed), true)
        end
    end

    section("HONEY SOURCE")
    local coreStats = player and player:FindFirstChild("CoreStats")
    local honeyValue = coreStats and coreStats:FindFirstChild("Honey")
    if honeyValue and honeyValue:IsA("ValueBase") then
        add("CoreStats.Honey = " .. tostring(honeyValue.Value)
            .. " <" .. honeyValue.ClassName .. ">", true)
    else
        add("CoreStats.Honey missing", true)
    end

    section("PLAYER CORE STATS INVENTORY")
    local stats = player and player:FindFirstChild("CoreStats")
    if stats then
        for _, item in ipairs(stats:GetChildren()) do
            if item:IsA("ValueBase") then
                add("CORESTAT: " .. pathOf(item) .. " = " .. tostring(item.Value)
                    .. " <" .. item.ClassName .. ">", true)
            else
                add("CORESTAT NODE: " .. pathOf(item) .. " <" .. item.ClassName .. ">", true)
            end
        end
    else
        add("CoreStats folder missing", true)
    end

    section("HIVE CELL SCHEMA")
    if hive and hive:FindFirstChild("Cells") then
        local cells = hive.Cells:GetChildren()
        local classCounts, nameCounts = {}, {}
        for _, cell in ipairs(cells) do
            for _, child in ipairs(cell:GetChildren()) do
                classCounts[child.ClassName] = (classCounts[child.ClassName] or 0) + 1
                nameCounts[child.Name] = (nameCounts[child.Name] or 0) + 1
            end
        end
        add("Cells scanned = " .. tostring(#cells), true)
        for class, count in pairs(classCounts) do
            add("CELL CHILD CLASS: " .. class .. " x" .. tostring(count), true)
        end
        for name, count in pairs(nameCounts) do
            add("CELL CHILD NAME: " .. name .. " x" .. tostring(count), true)
        end
        for index = 1, math.min(5, #cells) do
            local cell = cells[index]
            add("CELL SAMPLE: " .. pathOf(cell), true)
            for _, child in ipairs(cell:GetChildren()) do
                local val = valueOf(child)
                add("  " .. child.Name .. " <" .. child.ClassName .. ">"
                    .. (val ~= nil and (" = " .. val) or ""), true)
            end
            local okAttr, attrs = pcall(function() return cell:GetAttributes() end)
            if okAttr then
                for key, value in pairs(attrs) do
                    add("  ATTRIBUTE: " .. tostring(key) .. " = " .. tostring(value), true)
                end
            end
        end
    else
        add("Assigned hive Cells folder unavailable", true)
    end


    section("HIVE COMPARISON - HIVE1 TO HIVE6")
    local allHives = Workspace:FindFirstChild("Honeycombs")
    if allHives then
        for hiveIndex = 1, 6 do
            local model = allHives:FindFirstChild("Hive" .. hiveIndex)
            if model then
                local folder = model:FindFirstChild("Cells")
                local counts, hiveIDs, beequipCounts = {}, {}, {}
                local locked, occupied, total = 0, 0, 0
                if folder then
                    local cells = folder:GetChildren()
                    total = #cells
                    for _, cell in ipairs(cells) do
                        local cellType = cell:FindFirstChild("CellType")
                        local lockValue = cell:FindFirstChild("CellLocked")
                        local idValue = cell:FindFirstChild("HiveID")
                        local beequipValue = cell:FindFirstChild("BeequipType")
                        local beeRef = cell:FindFirstChild("Bee")
                        local typeName = cellType and tostring(cellType.Value) or "MISSING"
                        counts[typeName] = (counts[typeName] or 0) + 1
                        if lockValue and lockValue.Value == true then locked = locked + 1 end
                        if idValue then
                            local id = tostring(idValue.Value)
                            hiveIDs[id] = (hiveIDs[id] or 0) + 1
                        end
                        if beequipValue then
                            local bt = tostring(beequipValue.Value)
                            beequipCounts[bt] = (beequipCounts[bt] or 0) + 1
                        end
                        if beeRef and beeRef:IsA("ObjectValue") and beeRef.Value then
                            occupied = occupied + 1
                        end
                    end
                end
                add("HIVE" .. hiveIndex .. ": cells=" .. tostring(total)
                    .. " | occupied=" .. tostring(occupied)
                    .. " | locked=" .. tostring(locked), true)
                for name, count in pairs(counts) do
                    add("  CELLTYPE " .. name .. " x" .. tostring(count), true)
                end
                for name, count in pairs(hiveIDs) do
                    add("  HIVEID " .. name .. " x" .. tostring(count), true)
                end
                for name, count in pairs(beequipCounts) do
                    if name ~= "None" then
                        add("  BEEQUIP " .. name .. " x" .. tostring(count), true)
                    end
                end
            end
        end
    else
        add("Workspace.Honeycombs missing", true)
    end

    section("BEE / HIVE / STATS SCRIPT INDEX")
    local scriptMatches, scriptCount = 0, 0
    local keywords = {"bee", "hive", "stat", "data", "cache", "cell", "inventory", "equip"}
    local roots = {
        {name = "ReplicatedStorage", object = ReplicatedStorage},
        {name = "PlayerScripts", object = player and player:FindFirstChild("PlayerScripts")}
    }
    for _, rootInfo in ipairs(roots) do
        local root = rootInfo.object
        if root then
            local okDesc, descendants = pcall(function() return root:GetDescendants() end)
            if okDesc then
                for _, obj in ipairs(descendants) do
                    if obj:IsA("ModuleScript") or obj:IsA("LocalScript") or obj:IsA("Script") then
                        scriptCount = scriptCount + 1
                        local lowerName = string.lower(obj.Name)
                        local matched = false
                        for _, keyword in ipairs(keywords) do
                            if string.find(lowerName, keyword, 1, true) then
                                matched = true
                                break
                            end
                        end
                        if matched and scriptMatches < 100 then
                            scriptMatches = scriptMatches + 1
                            add("SCRIPT: " .. pathOf(obj) .. " <" .. obj.ClassName .. ">", true)
                        end
                    end
                end
            end
        end
    end
    add("Script instances scanned=" .. tostring(scriptCount)
        .. " | keyword matches listed=" .. tostring(scriptMatches), true)


    section("FOCUSED DATA MODULE STRUCTURE - NO REQUIRE")
    local targets = {
        "BeeStats",
        "HCCellTypes",
        "ClientStatCache",
        "PlayerStatsCodec",
        "ClientStatTools",
        "StatTools",
        "BeeAbilityDefs",
        "BeeTypes"
    }
    for _, moduleName in ipairs(targets) do
        local module = ReplicatedStorage:FindFirstChild(moduleName)
        if module then
            local children = module:GetChildren()
            add("MODULE: " .. pathOf(module) .. " <" .. module.ClassName
                .. "> | direct children=" .. tostring(#children), true)
            for _, child in ipairs(children) do
                local val = valueOf(child)
                add("  NODE: " .. child.Name .. " <" .. child.ClassName .. ">"
                    .. (val ~= nil and (" = " .. val) or ""), true)
                if child:IsA("Folder") then
                    local grandchildren = child:GetChildren()
                    add("    FOLDER CHILDREN=" .. tostring(#grandchildren), true)
                    for index = 1, math.min(12, #grandchildren) do
                        local sub = grandchildren[index]
                        local subVal = valueOf(sub)
                        add("      " .. sub.Name .. " <" .. sub.ClassName .. ">"
                            .. (subVal ~= nil and (" = " .. subVal) or ""), true)
                    end
                end
            end
        else
            add("MODULE MISSING: ReplicatedStorage." .. moduleName, true)
        end
    end

    local beeStats = ReplicatedStorage:FindFirstChild("BeeStats")
    if beeStats then
        for _, childName in ipairs({"BeeMutations", "BeeStatMods"}) do
            local child = beeStats:FindFirstChild(childName)
            if child then
                add("SUBMODULE: " .. pathOf(child) .. " <" .. child.ClassName
                    .. "> | direct children=" .. tostring(#child:GetChildren()), true)
                for _, node in ipairs(child:GetChildren()) do
                    local val = valueOf(node)
                    add("  NODE: " .. node.Name .. " <" .. node.ClassName .. ">"
                        .. (val ~= nil and (" = " .. val) or ""), true)
                end
            end
        end
    end

    section("PLAYER DATA TREE - TARGETED")
    if player then
        for _, folderName in ipairs({"CoreStats", "Data", "PlayerData", "Stats"}) do
            local folder = player:FindFirstChild(folderName)
            if folder then
                add("PLAYER NODE: " .. pathOf(folder) .. " <" .. folder.ClassName
                    .. "> | children=" .. tostring(#folder:GetChildren()), true)
                for _, child in ipairs(folder:GetChildren()) do
                    local val = valueOf(child)
                    add("  PLAYER DATA: " .. child.Name .. " <" .. child.ClassName .. ">"
                        .. (val ~= nil and (" = " .. val) or ""), true)
                end
            end
        end
    end

    section("RELEVANT REMOTE INDEX")
    local remoteCount, remoteShown = 0, 0
    local remoteRoots = {ReplicatedStorage}
    for _, root in ipairs(remoteRoots) do
        local okDesc, descendants = pcall(function() return root:GetDescendants() end)
        if okDesc then
            for _, obj in ipairs(descendants) do
                if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")
                    or obj:IsA("UnreliableRemoteEvent") then
                    remoteCount = remoteCount + 1
                    local lowerName = string.lower(obj.Name)
                    local relevant = false
                    for _, keyword in ipairs({"bee", "hive", "stat", "data", "cell", "equip"}) do
                        if string.find(lowerName, keyword, 1, true) then
                            relevant = true
                            break
                        end
                    end
                    if relevant and remoteShown < 100 then
                        remoteShown = remoteShown + 1
                        add("REMOTE: " .. pathOf(obj) .. " <" .. obj.ClassName .. ">", true)
                    end
                end
            end
        end
    end
    add("Total ReplicatedStorage remotes=" .. tostring(remoteCount)
        .. " | relevant listed=" .. tostring(remoteShown), true)

    section("BEETYPES VISUAL METADATA")
    local beeTypes = ReplicatedStorage:FindFirstChild("BeeTypes")
    if beeTypes then
        add("BeeTypes class = " .. beeTypes.ClassName, true)
        for _, item in ipairs(beeTypes:GetChildren()) do
            if item:IsA("Folder") then
                local children = item:GetChildren()
                add("VISUAL FOLDER: " .. item.Name .. " | children=" .. tostring(#children), true)
                local examples = {}
                for index = 1, math.min(4, #children) do
                    examples[#examples + 1] = children[index].Name
                end
                if #examples > 0 then
                    add("  examples: " .. table.concat(examples, ", "), true)
                end
            elseif item:IsA("ValueBase") then
                add("VISUAL VALUE: " .. item.Name .. " = " .. tostring(item.Value)
                    .. " <" .. item.ClassName .. ">", true)
            else
                add("BEETYPES NODE: " .. item.Name .. " <" .. item.ClassName .. ">", true)
            end
        end
    else
        add("ReplicatedStorage.BeeTypes missing", true)
    end

    section("END")
    add("Diagnostic finished.", true)
end

local connection
pcall(function()
    connection = LogService.MessageOut:Connect(function(message, messageType)
        local kind = tostring(messageType)
        if kind:find("Error") or kind:find("Warning") then
            add("[ENGINE " .. kind .. "] " .. tostring(message), true)
        end
    end)
end)

add("Starclipse BSS compact diagnostic started.", true)
local ok, err = xpcall(run, function(e)
    local trace = debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e)
    add("[FATAL ERROR] " .. trace, true)
    return trace
end)

if connection then pcall(function() connection:Disconnect() end) end
if not ok then add("Diagnostic failed: " .. tostring(err), true) end
copySummary(ok and "SUCCESS" or "RUNTIME ERROR")
