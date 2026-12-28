-- Starclipse X | BSS | focused data locator v3
-- Read-only scan. No require(), remote calls, or game mutations.
-- Clipboard output is capped to 145 lines.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ENV = (getgenv and getgenv()) or _G

local OUT, MAX_LINES = {}, 145
local function add(s)
    if #OUT < MAX_LINES then
        OUT[#OUT + 1] = tostring(s)
        pcall(print, tostring(s))
    end
end

local function safeFullName(obj)
    local ok, result = pcall(function() return obj:GetFullName() end)
    return ok and result or obj.Name
end

local function valueText(obj)
    local ok, value = pcall(function()
        if obj:IsA("ValueBase") then return obj.Value end
        return nil
    end)
    if not ok or value == nil then return nil end
    if typeof(value) == "Instance" then
        return value and safeFullName(value) or "nil"
    end
    return tostring(value)
end

local function attrsText(obj)
    local ok, attrs = pcall(function() return obj:GetAttributes() end)
    if not ok then return end
    for key, value in pairs(attrs) do
        add("  ATTR " .. tostring(key) .. "=" .. tostring(value))
    end
end

local terms = {
    "bee", "hive", "level", "mutation", "gifted", "rarity", "type",
    "stat", "data", "inventory", "equip", "honeycomb", "pollen"
}

local function relevantName(name)
    local lower = string.lower(name)
    for _, term in ipairs(terms) do
        if string.find(lower, term, 1, true) then return true end
    end
    return false
end

local function scanRoot(root, label, budget)
    if not root then
        add("ROOT MISSING: " .. label)
        return
    end
    local ok, descendants = pcall(function() return root:GetDescendants() end)
    if not ok then
        add("ROOT SCAN FAILED: " .. label)
        return
    end
    local hits, checked = 0, 0
    for _, obj in ipairs(descendants) do
        checked = checked + 1
        local class = obj.ClassName
        local match = relevantName(obj.Name)
        if obj:IsA("ValueBase") and match then
            local val = valueText(obj)
            add("MATCH [" .. label .. "] " .. safeFullName(obj) ..
                " <" .. class .. ">" .. (val and (" = " .. val) or ""))
            attrsText(obj)
            hits = hits + 1
        elseif (obj:IsA("Folder") or obj:IsA("Model")) and match then
            add("CONTAINER [" .. label .. "] " .. safeFullName(obj) ..
                " <" .. class .. "> children=" .. tostring(#obj:GetChildren()))
            attrsText(obj)
            hits = hits + 1
        elseif obj:IsA("ObjectValue") and match then
            local val = valueText(obj)
            add("OBJECT REF [" .. label .. "] " .. safeFullName(obj) ..
                " -> " .. tostring(val))
            hits = hits + 1
        end
        if hits >= budget or #OUT >= MAX_LINES - 3 then break end
    end
    add("SCAN " .. label .. ": descendants=" .. tostring(checked) ..
        " | matches=" .. tostring(hits))
end

local player = Players.LocalPlayer
add("STARCLIPSE BSS DATA LOCATOR v3")
add("PlaceId=" .. tostring(game.PlaceId) .. " | Player=" .. tostring(player and player.Name))

local hiveRef = player and player:FindFirstChild("Honeycomb")
local hive
if hiveRef and hiveRef:IsA("ObjectValue") then
    pcall(function() hive = hiveRef.Value end)
end
add("AssignedHive=" .. (hive and safeFullName(hive) or "nil"))

local core = player and player:FindFirstChild("CoreStats")
local honey = core and core:FindFirstChild("Honey")
add("Honey=" .. (honey and tostring(honey.Value) or "missing"))

add("-- PLAYER TREE")
scanRoot(player, "PLAYER", 55)

local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
add("-- PLAYER GUI TREE")
scanRoot(playerGui, "PLAYERGUI", 25)

add("-- REPLICATED STORAGE TREE")
scanRoot(ReplicatedStorage, "REPLICATED", 45)

add("-- ASSIGNED HIVE TREE")
scanRoot(hive, "HIVE", 35)

add("-- WORKSPACE BEE / DATA TREE")
scanRoot(Workspace, "WORKSPACE", 35)

add("-- REPLICATED STORAGE TOP LEVEL")
for _, child in ipairs(ReplicatedStorage:GetChildren()) do
    add("RS CHILD " .. child.Name .. " <" .. child.ClassName ..
        "> children=" .. tostring(#child:GetChildren()))
end

add("-- END | lines=" .. tostring(#OUT))
local output = table.concat(OUT, "\n")
local copied = false
for _, fn in pairs({ENV.setclipboard, ENV.toclipboard, setclipboard, toclipboard}) do
    if type(fn) == "function" then
        if pcall(fn, output) then copied = true break end
    end
end
add(copied and "[Starclipse] Report copied." or "[Starclipse] Clipboard unavailable.")
