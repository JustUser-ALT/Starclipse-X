-- Starclipse X | BSS | stat cache + level UI probe v6
-- Read-only. Source is inspected as text only; no scripts/modules/remotes are executed.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local p=Players.LocalPlayer
local OUT,LIMIT={},145
local function add(s) if #OUT<LIMIT then OUT[#OUT+1]=tostring(s); pcall(print,tostring(s)) end end
local function full(o) local ok,v=pcall(function() return o:GetFullName() end); return ok and v or o.Name end
local function attrs(o,pre)
 local ok,a=pcall(function() return o:GetAttributes() end)
 if ok then for k,v in pairs(a) do add(pre.."ATTR "..tostring(k).."="..tostring(v)) end end
end
local function prop(o,k,pre)
 local ok,v=pcall(function() return o[k] end)
 if ok then
  if typeof(v)=="Instance" then add(pre..k.." -> "..(v and full(v) or "nil"))
  elseif typeof(v)=="string" or typeof(v)=="number" or typeof(v)=="boolean" then add(pre..k.."="..tostring(v)) end
 else add(pre..k.."=<unreadable>") end
end
local href=p and p:FindFirstChild("Honeycomb")
local hive=href and href.Value
local cells=hive and hive:FindFirstChild("Cells")
local cell=cells and cells:FindFirstChild("C1,1")
add("STARCLIPSE BSS STAT CACHE + LEVEL UI PROBE v6")
add("Player="..tostring(p and p.Name))
if hive then
 add("-- HIVE COMBO")
 attrs(hive,"")
 local combo=hive:GetAttribute("HiveCombos")
 if combo~=nil then
  add("HiveCombos raw="..tostring(combo).." length="..#tostring(combo))
  local n=0
  for part in (tostring(combo).."|"):gmatch("(.-)|") do n=n+1; add("HiveCombos segment "..n.."=["..part.."]") end
 end
end
if cell then
 add("-- CELL OBJECTVALUE")
 local b=cell:FindFirstChild("Bee")
 if b then
  prop(b,"Value","")
  attrs(b,"")
  local ok,v=pcall(function() return b.Value end)
  if ok and v then add("BeeValue class="..v.ClassName.." path="..full(v)); attrs(v,"BeeValue ")
  elseif ok then add("BeeValue is NIL") else add("BeeValue read failed") end
 end
 local gui=cell:FindFirstChild("LevelPart") and cell.LevelPart:FindFirstChildWhichIsA("SurfaceGui")
 if gui then
  add("-- LEVEL SURFACEGUI ["..full(gui).."]")
  for _,o in ipairs(gui:GetDescendants()) do
   if o:IsA("GuiObject") then
    add("GUI "..full(o).." <"..o.ClassName..">")
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
     prop(o,"Text","  "); prop(o,"Visible","  ")
    end
    attrs(o,"  ")
   elseif o:IsA("ValueBase") then
    prop(o,"Value","VALUE ")
   end
  end
 end
end
local function sourceScan(o,label)
 if not o then add("MISSING "..label); return end
 add("-- SOURCE SCAN "..label.." ["..full(o).."]")
 local ok,s=pcall(function() return o.Source end)
 if not ok or type(s)~="string" then add("SOURCE UNREADABLE"); return end
 add("SOURCE BYTES="..#s)
 local keys={"honeycomb","clientstatcache","playerstatscodec","bee","getstats","playerstats","fireServer","invokeServer","hivecombos"}
 local lines={}
 for line in (s.."\n"):gmatch("(.-)\n") do lines[#lines+1]=line end
 local hits,seen=0,{}
 for i,line in ipairs(lines) do
  local low=string.lower(line)
  local matched=false
  for _,k in ipairs(keys) do if low:find(k,1,true) then matched=true; break end end
  if matched and not seen[i] then
   for j=math.max(1,i-1),math.min(#lines,i+1) do
    if not seen[j] then add("L"..j..": "..lines[j]); seen[j]=true end
   end
   hits=hits+1
   if hits>=12 then break end
  end
 end
 if hits==0 then add("NO KEYWORD MATCHES") end
end
local ps=p and p:FindFirstChild("PlayerScripts")
sourceScan(ps and ps:FindFirstChild("ClientStatCacheInit"),"ClientStatCacheInit")
sourceScan(RS:FindFirstChild("ClientStatCache"),"ReplicatedStorage.ClientStatCache")
sourceScan(RS:FindFirstChild("PlayerStatsCodec"),"ReplicatedStorage.PlayerStatsCodec")
sourceScan(RS:FindFirstChild("HoneycombFileTools"),"ReplicatedStorage.HoneycombFileTools")
add("END lines="..#OUT)
local output=table.concat(OUT,"\n")
local env=(getgenv and getgenv()) or _G
local copied=false
for _,fn in pairs({env.setclipboard,env.toclipboard,setclipboard,toclipboard}) do
 if type(fn)=="function" and pcall(fn,output) then copied=true; break end
end
add(copied and "[Starclipse] Report copied." or "[Starclipse] Clipboard unavailable.")
