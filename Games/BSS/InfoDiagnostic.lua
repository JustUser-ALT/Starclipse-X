-- Starclipse X | BSS | hive combo + level probe v5
-- Read-only. No require(), remotes, or mutations. Clipboard report <=145 lines.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local ENV = (getgenv and getgenv()) or _G
local OUT, LIMIT = {}, 145
local function add(s)
    if #OUT < LIMIT then OUT[#OUT+1] = tostring(s); pcall(print, tostring(s)) end
end
local function full(o)
    local ok,v=pcall(function() return o:GetFullName() end)
    return ok and v or o.Name
end
local function attrs(o,prefix)
    if not o then return end
    local ok,a=pcall(function() return o:GetAttributes() end)
    if ok then for k,v in pairs(a) do add(prefix.."ATTR "..tostring(k).."="..tostring(v)) end end
end
local function describe(o,prefix)
    local line=prefix..o.Name.." <"..o.ClassName..">"
    local ok,v=pcall(function() if o:IsA("ValueBase") then return o.Value end end)
    if ok and v~=nil then
        if typeof(v)=="Instance" then line=line.." -> "..(v and full(v) or "nil")
        else line=line.." = "..tostring(v) end
    end
    add(line); attrs(o,prefix.."  ")
end
local function dump(o,label,max,deep)
    if not o then add("MISSING "..label); return end
    add("-- "..label.." ["..full(o).."]"); attrs(o,"  ")
    local kids=o:GetChildren()
    add("CHILDREN="..#kids)
    for i=1,math.min(#kids,max) do
        local c=kids[i]; describe(c,"  ")
        if deep and (c:IsA("Folder") or c:IsA("Model") or c:IsA("Configuration")) then
            local n=0
            for _,d in ipairs(c:GetDescendants()) do
                if d:IsA("ValueBase") or d:IsA("Folder") or d:IsA("Configuration") then
                    describe(d,"    "); n=n+1
                    if n>=12 then break end
                end
            end
        end
    end
end
local p=Players.LocalPlayer
add("STARCLIPSE BSS HIVE COMBO + LEVEL PROBE v5")
add("PlaceId="..tostring(game.PlaceId).." Player="..tostring(p and p.Name))
local href=p and p:FindFirstChild("Honeycomb")
local hive
if href and href:IsA("ObjectValue") then pcall(function() hive=href.Value end) end
dump(hive,"ASSIGNED HIVE",25,false)
local cells=hive and hive:FindFirstChild("Cells")
local cell=cells and cells:FindFirstChild("C1,1")
dump(cell,"BASIC BEE CELL",25,false)
if cell then
    dump(cell:FindFirstChild("LevelPart"),"CELL LEVELPART",20,true)
    for _,name in ipairs({"Backplate","Cell","Faceplate"}) do
        dump(cell:FindFirstChild(name),"CELL VISUAL "..name,12,true)
    end
end
dump(p and p:FindFirstChild("TradeConfig"),"TRADE CONFIG",30,true)
dump(p and p:FindFirstChild("PlayerScripts"),"PLAYER SCRIPTS",35,false)
add("-- PLAYER SCRIPT NAMES MATCHING DATA TERMS")
local ps=p and p:FindFirstChild("PlayerScripts")
if ps then
    local count=0
    for _,o in ipairs(ps:GetDescendants()) do
        if o:IsA("ModuleScript") or o:IsA("LocalScript") then
            local n=string.lower(o.Name)
            if n:find("bee",1,true) or n:find("hive",1,true) or n:find("stat",1,true)
                or n:find("data",1,true) or n:find("cache",1,true) then
                add("SCRIPT "..full(o).." <"..o.ClassName..">"); count=count+1
                if count>=25 then break end
            end
        end
    end
end
add("-- REPLICATED STORAGE TOP LEVEL")
for _,o in ipairs(RS:GetChildren()) do
    add("RS "..o.Name.." <"..o.ClassName.."> children="..#o:GetChildren())
end
add("-- RELEVANT REMOTE NAMES")
local remoteCount=0
for _,o in ipairs(RS:GetDescendants()) do
    if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then
        local n=string.lower(o.Name)
        if n:find("bee",1,true) or n:find("hive",1,true) or n:find("stat",1,true)
            or n:find("data",1,true) or n:find("player",1,true) then
            add("REMOTE "..full(o).." <"..o.ClassName..">"); remoteCount=remoteCount+1
            if remoteCount>=30 then break end
        end
    end
end
add("END lines="..#OUT)
local output=table.concat(OUT,"\n")
local copied=false
for _,fn in pairs({ENV.setclipboard,ENV.toclipboard,setclipboard,toclipboard}) do
    if type(fn)=="function" and pcall(fn,output) then copied=true; break end
end
add(copied and "[Starclipse] Report copied." or "[Starclipse] Clipboard unavailable.")
