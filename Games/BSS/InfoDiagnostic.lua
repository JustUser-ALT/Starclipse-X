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

    section("BEETYPES MODULE STRUCTURE - NO REQUIRE")
    local beeTypes = ReplicatedStorage:FindFirstChild("BeeTypes")
    if beeTypes then
        add("BeeTypes = " .. pathOf(beeTypes) .. " <" .. beeTypes.ClassName .. ">", true)
        local function listModuleTree(parent, depth, prefix)
            if depth > 3 then return end
            local ok, children = pcall(function() return parent:GetChildren() end)
            if not ok then return end
            for _, child in ipairs(children) do
                local line = prefix .. pathOf(child) .. " <" .. child.ClassName .. ">"
                local val = valueOf(child)
                if val ~= nil then line = line .. " = " .. val end
                add(line, true)
                if child:IsA("Folder") or child:IsA("Configuration") then
                    listModuleTree(child, depth + 1, prefix .. "  ")
                end
            end
        end
        listModuleTree(beeTypes, 1, "")
    else
        add("ReplicatedStorage.BeeTypes missing", true)
    end


    section("PLAYER DATA")
    if player then
        inspectTree(player, 4, function(n, c)
            return n:find("honey") or n:find("bee") or n:find("stat")
                or n:find("hive") or c:find("value")
        end, "PLAYER")
    else
        add("LocalPlayer unavailable", true)
    end

    section("REPLICATEDSTORAGE CANDIDATES")
    inspectTree(ReplicatedStorage, 5, function(n, c)
        return n:find("bee") or n:find("honey") or n:find("stat")
            or n:find("mutat") or n:find("rarity") or n:find("hive")
            or (c == "modulescript" and (n:find("data") or n:find("config")))
    end, "REPLICATEDSTORAGE")

    section("HIVE / HONEYCOMB CANDIDATES")
    inspectTree(Workspace, 5, function(n)
        return n:find("hive") or n:find("honeycomb") or n:find("cell")
            or n:find("bee") or n:find("honey")
    end, "WORKSPACE")

    section("GUI CANDIDATES")
    local gui = player and player:FindFirstChildOfClass("PlayerGui")
    if gui then
        inspectTree(gui, 5, function(n, c, obj)
            if n:find("bee") or n:find("honey") or n:find("hive")
                or n:find("mutat") or n:find("level") then return true end
            if c == "textlabel" or c == "textbutton" then
                local ok, txt = pcall(function() return obj.Text end)
                return ok and (txt:lower():find("honey") or txt:lower():find("bee"))
            end
            return false
        end, "PLAYERGUI")
    else
        add("PlayerGui unavailable", true)
    end

    section("NAMED VALUE OBJECTS")
    local roots = { player, ReplicatedStorage, Workspace }
    local total = 0
    for _, root in ipairs(roots) do
        if root then
            local ok, descendants = pcall(function() return root:GetDescendants() end)
            if ok then
                for _, obj in ipairs(descendants) do
                    if total >= MAX_VALUE_MATCHES then break end
                    local n = string.lower(obj.Name)
                    if obj:IsA("ValueBase") and (n:find("honey") or n:find("bee")
                        or n:find("level") or n:find("mutat") or n:find("rarity")) then
                        total = total + 1
                        add(pathOf(obj) .. " = " .. tostring(obj.Value) ..
                            " <" .. obj.ClassName .. ">", true)
                    end
                end
            end
        end
    end
    add("[named values listed: " .. total .. "]", true)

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
