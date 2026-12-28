-- Starclipse X | BSS | player data structure probe v4
-- Read-only. No require(), remotes, or game mutations. Clipboard <=145 lines.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ENV = (getgenv and getgenv()) or _G
local OUT, LIMIT = {}, 145

local function add(s)
    if #OUT < LIMIT then
        OUT[#OUT + 1] = tostring(s)
        pcall(print, tostring(s))
    end
end

local function full(obj)
    local ok, value = pcall(function() return obj:GetFullName() end)
    return ok and value or obj.Name
end

local function value(obj)
    local ok, v = pcall(function()
        if obj:IsA("ValueBase") then return obj.Value end
        return nil
    end)
    if not ok or v == nil then return nil end
    if typeof(v) == "Instance" then return v and full(v) or "nil" end
    return tostring(v)
end

local function attrs(obj, prefix)
    local ok, data = pcall(function() return obj:GetAttributes() end)
    if ok then
        for k, v in pairs(data) do
            add(prefix .. "ATTR " .. tostring(k) .. "=" .. tostring(v))
        end
    end
end

local function describe(obj, prefix)
    local line = prefix .. obj.Name .. " <" .. obj.ClassName .. ">"
    local v = value(obj)
    if v ~= nil then line = line .. " = " .. v end
    if obj:IsA("ObjectValue") then
        local ok, target = pcall(function() return obj.Value end)
        if ok then line = line .. " -> " .. (target and full(target) or "nil") end
    end
    add(line)
    attrs(obj, prefix .. "  ")
end

local function dumpDirect(root, label, maxChildren, recursiveValues)
    if not root then add("MISSING " .. label) return end
    add("-- " .. label .. " [" .. full(root) .. "]")
    attrs(root, "  ")
    local children = root:GetChildren()
    add("DIRECT CHILDREN=" .. tostring(#children))
    for i = 1, math.min(#children, maxChildren) do
        local child = children[i]
        describe(child, "  ")
        if recursiveValues and (child:IsA("Folder") or child:IsA("Configuration")) then
            local nested = child:GetDescendants()
            local count = 0
            for _, node in ipairs(nested) do
                if node:IsA("ValueBase") or node:IsA("Folder") or node:IsA("Configuration") then
                    describe(node, "    ")
                    count = count + 1
                    if count >= 18 then break end
                end
            end
        end
    end
end

local player = Players.LocalPlayer
add("STARCLIPSE BSS PLAYER DATA PROBE v4")
add("PlaceId=" .. tostring(game.PlaceId) .. " | Player=" .. tostring(player and player.Name))

if player then
    dumpDirect(player, "PLAYER TOP LEVEL", 45, false)
    dumpDirect(player:FindFirstChild("TradeLists"), "TRADELISTS", 35, true)
    dumpDirect(player:FindFirstChild("CoreStats"), "CORESTATS", 25, true)
    dumpDirect(player:FindFirstChild("PlayerGui"), "PLAYERGUI TOP LEVEL", 25, false)
    dumpDirect(player:FindFirstChild("Backpack"), "BACKPACK", 20, true)
    dumpDirect(player:FindFirstChild("StarterGear"), "STARTERGEAR", 20, true)
end

local hiveRef = player and player:FindFirstChild("Honeycomb")
local hive
if hiveRef and hiveRef:IsA("ObjectValue") then pcall(function() hive = hiveRef.Value end) end
dumpDirect(hive, "ASSIGNED HIVE", 30, false)
local cells = hive and hive:FindFirstChild("Cells")
local cell = cells and cells:FindFirstChild("C1,1")
dumpDirect(cell, "BASIC BEE CELL C1,1", 30, true)

add("-- REPLICATED STORAGE DATA-LIKE TOP LEVEL")
local terms = {"bee", "stat", "player", "data", "cache", "codec", "inventory", "hive"}
for _, obj in ipairs(ReplicatedStorage:GetChildren()) do
    local name = string.lower(obj.Name)
    local match = false
    for _, term in ipairs(terms) do
        if string.find(name, term, 1, true) then match = true break end
    end
    if match then
        add("RS " .. full(obj) .. " <" .. obj.ClassName ..
            "> children=" .. tostring(#obj:GetChildren()))
        for _, child in ipairs(obj:GetChildren()) do
            describe(child, "  ")
        end
    end
end

add("-- PLAYER ATTRIBUTES / END")
attrs(player, "PLAYER ")
add("END | lines=" .. tostring(#OUT))
local output = table.concat(OUT, "\n")
local copied = false
for _, fn in pairs({ENV.setclipboard, ENV.toclipboard, setclipboard, toclipboard}) do
    if type(fn) == "function" and pcall(fn, output) then copied = true break end
end
add(copied and "[Starclipse] Report copied." or "[Starclipse] Clipboard unavailable.")
