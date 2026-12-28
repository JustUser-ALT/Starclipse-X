-- Starclipse X | Bee Swarm Simulator | Info diagnostics
-- Single-file diagnostic. Captures runtime errors and copies the full report when possible.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local LogService = game:GetService("LogService")

local ENV = (getgenv and getgenv()) or _G
local REPORT = {}
local MAX_LINES = 1800
local MAX_DEPTH = 5
local MAX_CHILDREN = 250

local function push(value)
    local s = tostring(value)
    if #REPORT < MAX_LINES then
        REPORT[#REPORT + 1] = s
    end
    pcall(print, s)
end

local function safePath(obj)
    local ok, result = pcall(function() return obj:GetFullName() end)
    return ok and result or tostring(obj)
end

local function safeValue(obj)
    local ok, value = pcall(function()
        if obj:IsA("ValueBase") then return tostring(obj.Value) end
        if obj:IsA("StringValue") then return obj.Value end
        return nil
    end)
    return ok and value or nil
end

local function copyReport(reason)
    local body = table.concat(REPORT, "\n")
    body = body .. "\n\n[REPORT END] " .. tostring(reason or "finished")
    local copied, copyError = false, nil

    local setters = { ENV.setclipboard, ENV.toclipboard, setclipboard, toclipboard }
    for _, fn in ipairs(setters) do
        if type(fn) == "function" then
            local ok = pcall(fn, body)
            if ok then copied = true break end
        end
    end

    if not copied then
        copyError = "Clipboard API unavailable or rejected the report"
        pcall(function()
            if type(ENV.writefile) == "function" then
                ENV.writefile("Starclipse_BSS_Diagnostic.txt", body)
                copyError = "Saved to Starclipse_BSS_Diagnostic.txt (clipboard unavailable)"
            end
        end)
    end
    pcall(print, "[Starclipse BSS] " .. (copied and "FULL REPORT COPIED" or copyError))
    return copied
end

local function section(name)
    push("")
    push("========== " .. name .. " ==========")
end

local function inspectTree(root, maxDepth, filter)
    if not root then push("[missing root]") return end
    local count = 0
    local function walk(node, depth)
        if count >= MAX_CHILDREN then return end
        local ok, children = pcall(function() return node:GetChildren() end)
        if not ok then return end
        for _, child in ipairs(children) do
            if count >= MAX_CHILDREN then break end
            count = count + 1
            local name = child.Name
            local class = child.ClassName
            local match = not filter or filter(string.lower(name), string.lower(class), child)
            if match then
                local val = safeValue(child)
                push(string.rep("  ", depth) .. child.Name .. " <" .. class .. ">" ..
                    (val ~= nil and (" = " .. tostring(val)) or "") ..
                    " | " .. safePath(child))
            end
            if depth < maxDepth then walk(child, depth + 1) end
        end
    end
    walk(root, 1)
    push("[listed nodes: " .. tostring(count) .. "]")
end

local function runDiagnostic()
    local player = Players.LocalPlayer
    section("SESSION")
    push("PlaceId: " .. tostring(game.PlaceId))
    push("GameId: " .. tostring(game.GameId))
    push("JobId: " .. tostring(game.JobId))
    push("Player: " .. tostring(player and player.Name))
    push("UserId: " .. tostring(player and player.UserId))
    push("Executor: " .. tostring(identifyexecutor and identifyexecutor() or "unknown"))
    push("Time: " .. os.date("!%Y-%m-%d %H:%M:%S UTC"))

    section("PLAYER CHILDREN")
    if player then
        inspectTree(player, 3, function(name, class)
            return name:find("honey") or name:find("bee") or name:find("stat")
                or name:find("hive") or class:find("value")
        end)
    else
        push("LocalPlayer unavailable")
    end

    section("CHARACTER")
    if player and player.Character then
        inspectTree(player.Character, 2, function(name, class)
            return name:find("bee") or name:find("honey") or class:find("value")
        end)
    else
        push("Character unavailable")
    end

    section("REPLICATEDSTORAGE - BEE / HONEY / STAT CANDIDATES")
    inspectTree(ReplicatedStorage, 4, function(name, class, obj)
        if name:find("bee") or name:find("honey") or name:find("stat")
            or name:find("mutat") or name:find("rarity") or name:find("type") then
            return true
        end
        if class == "ModuleScript" then
            return name:find("bee") ~= nil or name:find("stat") ~= nil
                or name:find("honey") ~= nil or name:find("mutat") ~= nil
        end
        return false
    end)

    section("WORKSPACE - HIVE / HONEYCOMB CANDIDATES")
    inspectTree(Workspace, 5, function(name, class)
        return name:find("hive") or name:find("honeycomb") or name:find("cell")
            or name:find("bee") or name:find("honey")
    end)

    section("PLAYER GUI - BEE / HONEY TEXT CANDIDATES")
    local pg = player and player:FindFirstChildOfClass("PlayerGui")
    if pg then
        inspectTree(pg, 5, function(name, class, obj)
            if name:find("bee") or name:find("honey") or name:find("hive")
                or name:find("mutat") or name:find("level") then return true end
            if class == "TextLabel" or class == "TextButton" then
                local ok, text = pcall(function() return obj.Text end)
                return ok and (text:lower():find("honey") or text:lower():find("bee") ~= nil)
            end
            return false
        end)
    else
        push("PlayerGui unavailable")
    end

    section("VALUE OBJECTS - HONEY / BEE / LEVEL / MUTATION")
    local roots = { player, ReplicatedStorage, Workspace }
    for _, root in ipairs(roots) do
        if root then
            local ok, descendants = pcall(function() return root:GetDescendants() end)
            if ok then
                for _, obj in ipairs(descendants) do
                    local n = string.lower(obj.Name)
                    if obj:IsA("ValueBase") and (n:find("honey") or n:find("bee")
                        or n:find("level") or n:find("mutat") or n:find("rarity")) then
                        push(safePath(obj) .. " = " .. tostring(obj.Value) .. " <" .. obj.ClassName .. ">")
                    end
                end
            end
        end
    end

    section("END")
    push("Diagnostic completed without a fatal error.")
end

-- Capture engine/executor output errors emitted while this diagnostic is running.
local logConnection
pcall(function()
    logConnection = LogService.MessageOut:Connect(function(message, messageType)
        local kind = tostring(messageType)
        if kind:find("Error") or kind:find("Warning") then
            push("[ENGINE " .. kind .. "] " .. tostring(message))
        end
    end)
end)

push("Starclipse BSS diagnostic started.")
local ok, err = xpcall(runDiagnostic, function(e)
    local trace = debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e)
    push("[FATAL RUNTIME ERROR]\n" .. trace)
    return trace
end)

if not ok then
    push("Diagnostic terminated because of an error.")
else
    push("Diagnostic status: SUCCESS")
end

if logConnection then pcall(function() logConnection:Disconnect() end) end
copyReport(ok and "SUCCESS" or "RUNTIME ERROR")
