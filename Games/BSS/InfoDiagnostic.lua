-- Starclipse X | BSS | focused hive-cell diagnostics
-- Clipboard: compact report (max ~150 lines). No require(), remotes, or game mutations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ENV = (getgenv and getgenv()) or _G

local REPORT = {}
local MAX_LINES = 150
local function add(value)
    if #REPORT < MAX_LINES then
        REPORT[#REPORT + 1] = tostring(value)
        pcall(print, tostring(value))
    end
end

local function safeValue(obj)
    local ok, value = pcall(function()
        if obj:IsA("ValueBase") then return obj.Value end
        return nil
    end)
    if ok and value ~= nil then return tostring(value) end
    return nil
end

local function addAttributes(obj, prefix)
    local ok, attrs = pcall(function() return obj:GetAttributes() end)
    if ok then
        for key, value in pairs(attrs) do
            add(prefix .. "ATTR " .. tostring(key) .. "=" .. tostring(value))
        end
    end
end

local function describeNode(obj, prefix)
    local line = prefix .. obj.Name .. " <" .. obj.ClassName .. ">"
    local value = safeValue(obj)
    if value ~= nil then line = line .. " = " .. value end
    if obj:IsA("ObjectValue") then
        local ok, target = pcall(function() return obj.Value end)
        if ok then line = line .. " -> " .. (target and target:GetFullName() or "nil") end
    end
    add(line)
    addAttributes(obj, prefix)
end

local function inspectBranch(root, prefix, maxNodes)
    if not root then return end
    local ok, descendants = pcall(function() return root:GetDescendants() end)
    if not ok then add(prefix .. "[GetDescendants failed]") return end
    local count = math.min(#descendants, maxNodes)
    for i = 1, count do
        describeNode(descendants[i], prefix)
    end
    if #descendants > count then
        add(prefix .. "... truncated " .. tostring(#descendants - count) .. " descendants")
    end
end

local function run()
    local player = Players.LocalPlayer
    add("STARCLIPSE BSS FOCUSED DIAGNOSTIC v2")
    add("PlaceId=" .. tostring(game.PlaceId) .. " | Player=" .. tostring(player and player.Name))

    local hiveRef = player and player:FindFirstChild("Honeycomb")
    local hive
    if hiveRef and hiveRef:IsA("ObjectValue") then
        local ok, value = pcall(function() return hiveRef.Value end)
        if ok then hive = value end
    end
    add("AssignedHive=" .. (hive and hive:GetFullName() or "nil"))

    local core = player and player:FindFirstChild("CoreStats")
    local honey = core and core:FindFirstChild("Honey")
    add("Honey=" .. (honey and tostring(honey.Value) or "missing"))

    if hive then
        local cellsFolder = hive:FindFirstChild("Cells")
        local cells = cellsFolder and cellsFolder:GetChildren() or {}
        local counts, occupied = {}, {}
        for _, cell in ipairs(cells) do
            local typeObj = cell:FindFirstChild("CellType")
            local cellType = typeObj and tostring(typeObj.Value) or "MISSING"
            counts[cellType] = (counts[cellType] or 0) + 1
            if cellType ~= "Empty" and cellType ~= "MISSING" then
                occupied[#occupied + 1] = cell
            end
        end

        add("HIVE_CELLS=" .. tostring(#cells) .. " | OCCUPIED_BY_CELLTYPE=" ..
            tostring(#occupied))
        for name, count in pairs(counts) do
            add("CELLTYPE " .. name .. " x" .. tostring(count))
        end

        for index, cell in ipairs(occupied) do
            add("-- OCCUPIED CELL " .. tostring(index) .. ": " .. cell:GetFullName())
            for _, child in ipairs(cell:GetChildren()) do
                describeNode(child, "  ")
            end
            addAttributes(cell, "  ")
            local beeRef = cell:FindFirstChild("Bee")
            if beeRef and beeRef:IsA("ObjectValue") then
                local ok, bee = pcall(function() return beeRef.Value end)
                if ok and bee then
                    add("  BEE_OBJECT=" .. bee:GetFullName() .. " <" .. bee.ClassName .. ">")
                    inspectBranch(bee, "    ", 35)
                else
                    add("  BEE_OBJECTVALUE is nil (CellType remains authoritative)")
                end
            end
            -- Include any nested cell data not already shown by the direct-child list.
            local ok, descendants = pcall(function() return cell:GetDescendants() end)
            if ok then
                local shown = 0
                for _, node in ipairs(descendants) do
                    if node ~= beeRef and not (beeRef and node:IsDescendantOf(beeRef)) then
                        if node:IsA("ValueBase") then
                            describeNode(node, "  NESTED ")
                            shown = shown + 1
                        end
                    end
                    if shown >= 20 then break end
                end
            end
        end
    else
        add("ERROR: Player.Honeycomb.Value unavailable")
    end

    add("-- HIVE1-HIVE6 CELLTYPE COUNTS")
    local allHives = Workspace:FindFirstChild("Honeycombs")
    if allHives then
        for i = 1, 6 do
            local model = allHives:FindFirstChild("Hive" .. i)
            local folder = model and model:FindFirstChild("Cells")
            if folder then
                local counts, occupiedCount = {}, 0
                local list = folder:GetChildren()
                for _, cell in ipairs(list) do
                    local t = cell:FindFirstChild("CellType")
                    local name = t and tostring(t.Value) or "MISSING"
                    counts[name] = (counts[name] or 0) + 1
                    if name ~= "Empty" and name ~= "MISSING" then
                        occupiedCount = occupiedCount + 1
                    end
                end
                local parts = {}
                for name, count in pairs(counts) do
                    parts[#parts + 1] = name .. "=" .. tostring(count)
                end
                add(model.Name .. ": total=" .. tostring(#list) ..
                    " occupied=" .. tostring(occupiedCount) .. " | " ..
                    table.concat(parts, ", "))
            end
        end
    end

    add("-- PLAYER CORE STATS")
    if core then
        for _, node in ipairs(core:GetChildren()) do
            describeNode(node, "  ")
        end
    end

    add("-- RELEVANT MODULE STRUCTURE (NO REQUIRE)")
    local moduleNames = {
        "BeeStats", "HCCellTypes", "ClientStatCache", "PlayerStatsCodec",
        "ClientStatTools", "StatTools", "BeeAbilityDefs", "BeeTypes"
    }
    for _, name in ipairs(moduleNames) do
        local module = ReplicatedStorage:FindFirstChild(name)
        if module then
            add("MODULE " .. module:GetFullName() .. " <" .. module.ClassName .. ">")
            for _, child in ipairs(module:GetChildren()) do
                describeNode(child, "  ")
            end
        end
    end
    local beeStats = ReplicatedStorage:FindFirstChild("BeeStats")
    if beeStats then
        for _, name in ipairs({"BeeMutations", "BeeStatMods"}) do
            local sub = beeStats:FindFirstChild(name)
            if sub then
                add("SUBMODULE " .. sub:GetFullName() .. " <" .. sub.ClassName .. ">")
                for _, child in ipairs(sub:GetChildren()) do
                    describeNode(child, "  ")
                end
            end
        end
    end

    add("END | lines=" .. tostring(#REPORT) .. " (limit " .. tostring(MAX_LINES) .. ")")
end

local ok, err = xpcall(run, function(e)
    return debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e)
end)
if not ok then add("FATAL=" .. tostring(err)) end

local output = table.concat(REPORT, "\n")
local copied = false
for _, fn in pairs({ENV.setclipboard, ENV.toclipboard, setclipboard, toclipboard}) do
    if type(fn) == "function" then
        local success = pcall(fn, output)
        if success then copied = true break end
    end
end
add(copied and "[Starclipse] Report copied to clipboard." or
    "[Starclipse] Clipboard API unavailable; see executor output.")
