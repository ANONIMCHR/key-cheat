-- NX CHEAT ENGINE v1.7 — Operation Z-Day
local KEY_URL = "https://raw.githubusercontent.com/ANONIMCHR/key-cheat/refs/heads/main/keys.json"

local P=game:GetService("Players")
local RS=game:GetService("RunService")
local UI_=game:GetService("UserInputService")
local HS=game:GetService("HttpService")
local TS_=game:GetService("TeleportService")
local LP=P.LocalPlayer
local WS=workspace

local HWID=(function()
  if gethwid then local o,i=pcall(gethwid); if o and i then return i end end
  local o,i=pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
  return o and i or "UNKNOWN"
end)()

local Logs={}
local LogRebuild
local function log(m)
  local line=string.format("[%s] %s",os.date("%H:%M:%S"),tostring(m))
  table.insert(Logs,line)
  if #Logs>250 then table.remove(Logs,1) end
  if LogRebuild then LogRebuild() end
  print("[NX] "..tostring(m))
end

local function fetchDB()
  local o,b=pcall(function() return game:HttpGet(KEY_URL) end)
  if not o or not b or #b<2 then return nil,"fetch_failed" end
  local o2,d=pcall(function() return HS:JSONDecode(b) end)
  if not o2 or type(d)~="table" then return nil,"json_failed" end
  return d
end
local function checkKey(k,db)
  if type(db)~="table" or type(db.keys)~="table" then return false,nil,"db_bad" end
  for _,e in ipairs(db.keys) do
    if e.key==k then
      if e.expires and e.expires~="never" then
        local x=tonumber(e.expires)
        if x and os.time()>x then return false,e,"expired" end
      end
      return true,e,"ok"
    end
  end
  return false,nil,"not_found"
end

local S={
  ESP=false,ZESP=true,PESP=true,Lines=false,IK=false,AD=false,Trans=false,
  Fly=false,FlySpeed=80,Speed=false,SpdVal=60,
  AntiAFK=false,Aura=false,AuraR=60,
  AdminDetect=false,AutoHop=true,HopCooldown=15,
  InfiniteAmmo=false,ACBypass=false
}
local AdminWatchlist={}
local Ses={key=nil,entry=nil}

local RecentCalls={}
local capR,capA
local MoneyCapture=nil
local UnlockCapture=nil

local function pushCall(name,args,isFunc)
  local types={}
  for _,v in ipairs(args) do types[#types+1]=typeof(v) end
  table.insert(RecentCalls,{name=name,types=table.concat(types,","),time=os.date("%H:%M:%S"),isFunc=isFunc})
  if #RecentCalls>60 then table.remove(RecentCalls,1) end
end

local function combatName(n)
  n=n:lower()
  for _,p in ipairs{"damage","hit","attack","kill","shoot","fire","strike","melee","zombie","dead"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function unlockName(n)
  n=n:lower()
  for _,p in ipairs{"unlock","purchase","equip","skin","weapon","claim","reward","buy","shop","select"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function moneyName(n)
  n=n:lower()
  for _,p in ipairs{"money","credit","cash","coin","currency","wallet","balance","gold","reward","earn","addmoney","givemoney"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function ammoName(n)
  n=n:lower()
  for _,p in ipairs{"changemagandammo","ammo","magazine","reload"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function kickBanName(n)
  n=n:lower()
  for _,p in ipairs{"kick","ban","anticheat","ac_","detect","report","flag"} do
    if n:find(p,1,true) then return true end
  end
  return false
end

local function allRemotes()
  local t={}
  for _,o in ipairs(game:GetDescendants()) do
    if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then t[#t+1]=o end
  end
  return t
end

local function fire(r,...)
  local a={...}
  local o=pcall(function()
    if r:IsA("RemoteEvent") then r:FireServer(table.unpack(a))
    else r:InvokeServer(table.unpack(a)) end
  end)
  return o
end

-- SPY
local spyOK=false
if hookfunction then
  local ok1=pcall(function()
    local p=Instance.new("RemoteEvent")
    local old
    old=hookfunction(p.FireServer,function(self,...)
      local a={...}
      pushCall(self.Name,a,false)
      if combatName(self.Name) then capR=self capA=a end
      if moneyName(self.Name) then
        MoneyCapture={remote=self,args=a,name=self.Name,time=os.date("%H:%M:%S")}
        log("MONEY REMOTE: "..self.Name.." args="..#a)
      end
      if unlockName(self.Name) then
        UnlockCapture={remote=self,args=a,name=self.Name,time=os.date("%H:%M:%S")}
      end
      return old(self,...)
    end)
    p:Destroy()
  end)
  local ok2=pcall(function()
    local p=Instance.new("RemoteFunction")
    local old
    old=hookfunction(p.InvokeServer,function(self,...)
      local a={...}
      pushCall(self.Name,a,true)
      if combatName(self.Name) then capR=self capA=a end
      if moneyName(self.Name) then
        MoneyCapture={remote=self,args=a,name=self.Name,time=os.date("%H:%M:%S")}
        log("MONEY REMOTE: "..self.Name.." args="..#a)
      end
      return old(self,...)
    end)
    p:Destroy()
  end)
  spyOK=ok1 or ok2
end

local function zombies()
  local t={}
  local function check(m)
    if m:IsA("Model") then
      local h=m:FindFirstChildOfClass("Humanoid")
      if h and h.Health>0 and m~=LP.Character and not P:GetPlayerFromCharacter(m) then
        t[#t+1]=m
      end
    end
  end
  for _,m in ipairs(WS:GetChildren()) do check(m) end
  for _,name in ipairs{"Zombies","Enemies","Mobs","NPCs","Monsters","Enemy"} do
    local f=WS:FindFirstChild(name)
    if f then for _,m in ipairs(f:GetChildren()) do check(m) end end
  end
  return t
end

-- UNLIMITED AMMO
local OldNamecall
local AmmoHookActive=false
local function installAmmoHook()
  if AmmoHookActive then return true end
  if not hookmetamethod then log("ammo: no hookmetamethod"); return false end
  local ok=pcall(function()
    OldNamecall=hookmetamethod(game,"__namecall",newcclosure(function(self,...)
      local method=getnamecallmethod()
      if method=="FireServer" or method=="InvokeServer" then
        if S.InfiniteAmmo and ammoName(tostring(self)) then
          local args={...}
          if #args>=2 and type(args[2])=="number" then
            args[2]=999999
            return OldNamecall(self,table.unpack(args))
          end
          for i=1,#args do
            if type(args[i])=="number" and args[i]<1000 then args[i]=999999 end
          end
          return OldNamecall(self,table.unpack(args))
        end
      end
      return OldNamecall(self,...)
    end))
  end)
  AmmoHookActive=ok
  log("ammo hook: "..(ok and "ACTIVE" or "FAILED"))
  return ok
end

-- AC BYPASS
local ACHookActive=false
local function installACHook()
  if ACHookActive then return true end
  if not hookmetamethod then log("ac: no hookmetamethod"); return false end
  local ok=pcall(function()
    local oldAC
    oldAC=hookmetamethod(game,"__namecall",newcclosure(function(self,...)
      local method=getnamecallmethod()
      local name=tostring(self):lower()
      if S.ACBypass then
        if method=="FireServer" or method=="InvokeServer" then
          if kickBanName(name) then
            log("AC BYPASS: blocked "..tostring(self))
            return nil
          end
        end
        if name=="kick" and self==LP then
          log("AC BYPASS: blocked self-kick")
          return nil
        end
      end
      return oldAC(self,...)
    end))
  end)
  ACHookActive=ok
  log("ac hook: "..(ok and "ACTIVE" or "FAILED"))
  return ok
end

-- STAFF
local function isStaffPlayer(pl)
  if pl==LP then return false,"self" end
  for _,a in ipairs(AdminWatchlist) do
    if pl.Name:lower()==a:lower() then return true,"watchlist:"..a end
  end
  local nm=pl.Name:lower() local dn=pl.DisplayName:lower()
  for _,pat in ipairs{"admin","owner","mod","creator","staff","dev_","_dev","zdaydev"} do
    if nm:find(pat,1,true) then return true,"name:"..pat end
    if dn:find(pat,1,true) then return true,"display:"..pat end
  end
  local ok,attrs=pcall(function() return pl:GetAttributes() end)
  if ok and type(attrs)=="table" then
    for k,v in pairs(attrs) do
      local kl=k:lower()
      if kl:find("admin") or kl:find("owner") or kl:find("rank") or kl:find("role") or kl:find("perm") then
        if type(v)=="string" and v~="" and v:lower()~="player" and v:lower()~="member" and v:lower()~="user" then
          return true,"attr:"..k.."="..tostring(v)
        elseif type(v)=="number" and v>0 then return true,"attr:"..k.."="..tostring(v)
        elseif v==true then return true,"attr:"..k.."=true" end
      end
    end
  end
  local ok2,tags=pcall(function() return pl:GetTags() end)
  if ok2 and type(tags)=="table" then
    for _,tag in ipairs(tags) do
      local tl=tostring(tag):lower()
      if tl:find("admin") or tl:find("owner") or tl:find("staff") or tl:find("moderator") then
        return true,"tag:"..tostring(tag)
      end
    end
  end
  if pl.Character then
    for _,tool in ipairs(pl.Character:GetChildren()) do
      if tool:IsA("Tool") then
        local tn=tool.Name:lower()
        if tn:find("admin") or tn:find("ban") or tn:find("kick") or tn:find("command") or tn:find("cmd") or tn:find("god") then
          return true,"tool:"..tool.Name
        end
      end
    end
  end
  return false
end

-- HOP
local lastHop=0
local hopping=false
local function hopToQuietServer()
  if hopping then return end
  if tick()-lastHop<S.HopCooldown then
    log("hop cooldown: "..math.ceil(S.HopCooldown-(tick()-lastHop)).."s")
    return
  end
  hopping=true lastHop=tick()
  log("scanning servers...")
  local placeId=game.PlaceId
  local ok,body=pcall(function()
    return game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100",placeId))
  end)
  if not ok or not body then
    log("server list failed, random hop")
    pcall(function() TS_:Teleport(placeId) end)
    hopping=false return
  end
  local ok2,data=pcall(function() return HS:JSONDecode(body) end)
  if not ok2 or type(data)~="table" or not data.data then
    log("parse failed, random hop")
    pcall(function() TS_:Teleport(placeId) end)
    hopping=false return
  end
  local best,bestCount=nil,math.huge
  for _,srv in ipairs(data.data) do
    if srv.id and srv.id~=game.JobId and srv.playing then
      if srv.playing>0 and srv.playing<bestCount then best,bestCount=srv,srv.playing end
    end
  end
  if not best then
    for _,srv in ipairs(data.data) do
      if srv.id and srv.id~=game.JobId and srv.playing then
        if srv.playing<bestCount then best,bestCount=srv,srv.playing end
      end
    end
  end
  if best then
    log("hopping to server with "..bestCount.." players")
    local ok3,err=pcall(function() TS_:TeleportToPlaceInstance(placeId,best.id,LP) end)
    if not ok3 then log("hop err: "..tostring(err)) pcall(function() TS_:Teleport(placeId) end) end
  else
    log("no other server, random hop")
    pcall(function() TS_:Teleport(placeId) end)
  end
  hopping=false
end

local admC
local function setAdminDetect(on)
  if on then
    if admC then return end
    admC=RS.Heartbeat:Connect(function()
      if not S.AdminDetect then return end
      if not setAdminDetect._last or tick()-setAdminDetect._last<2 then return end
      setAdminDetect._last=tick()
      for _,pl in ipairs(P:GetPlayers()) do
        if pl~=LP then
          local isAdm,why=isStaffPlayer(pl)
          if isAdm then
            log("STAFF DETECTED: "..pl.Name.." ("..(why or "?")..")")
            if S.AutoHop and tick()-lastHop>=S.HopCooldown then
              log("auto-hopping to quiet server")
              task.spawn(hopToQuietServer)
            end
            return
          end
        end
      end
    end)
    log("staff detect ON")
  else
    if admC then admC:Disconnect() admC=nil end
    log("staff detect OFF")
  end
end

-- ESP
local EO={}
local function clearESP()
  for _,o in pairs(EO) do
    if o.h then pcall(function() o.h:Destroy() end) end
    if o.l then pcall(function() o.l:Remove() end) end
  end
  EO={}
end
local function hi(m,c)
  local h=m:FindFirstChild("NX_H")
  if not h then h=Instance.new("Highlight") h.Name="NX_H" h.Parent=m end
  h.Adornee=m
  h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
  h.FillTransparency=1
  h.OutlineTransparency=0
  h.OutlineColor=c
  return h
end
local lastESPCount={z=0,p=0}
local function updESP()
  if not S.ESP then clearESP() return end
  local cam=WS.CurrentCamera
  if not cam then return end
  local vp=cam.ViewportSize
  local org=Vector2.new(vp.X/2,vp.Y)
  local seen={}
  local zCount=0 local pCount=0
  if S.ZESP then
    for _,m in ipairs(zombies()) do
      zCount=zCount+1
      local r=EO[m] or {}; EO[m]=r; seen[m]=true
      r.h=hi(m,Color3.fromRGB(255,60,60))
      if S.Lines and Drawing then
        if not r.l then r.l=Drawing.new("Line") r.l.Thickness=1.5 r.l.Color=Color3.fromRGB(255,80,80) r.l.Transparency=1 end
        local hr=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
        if hr then
          local p,on=cam:WorldToViewportPoint(hr.Position)
          if on then r.l.From=org r.l.To=Vector2.new(p.X,p.Y) r.l.Visible=true
          else r.l.Visible=false end
        end
      end
    end
  end
  if S.PESP then
    for _,pl in ipairs(P:GetPlayers()) do
      if pl~=LP and pl.Character then
        pCount=pCount+1
        seen[pl]=true
        local r=EO[pl] or {}; EO[pl]=r
        r.h=hi(pl.Character,Color3.fromRGB(80,180,255))
        if S.Lines and Drawing then
          local hr=pl.Character:FindFirstChild("HumanoidRootPart")
          if hr then
            if not r.l then r.l=Drawing.new("Line") r.l.Thickness=1.5 r.l.Color=Color3.fromRGB(80,180,255) r.l.Transparency=1 end
            local p,on=cam:WorldToViewportPoint(hr.Position)
            if on then r.l.From=org r.l.To=Vector2.new(p.X,p.Y) r.l.Visible=true
            else r.l.Visible=false end
          end
        end
      end
    end
  end
  lastESPCount={z=zCount,p=pCount}
  for k,r in pairs(EO) do
    if not seen[k] then
      if r.h then pcall(function() r.h:Destroy() end) end
      if r.l then pcall(function() r.l:Remove() end) end
      EO[k]=nil
    end
  end
end

-- TRANSPARENT
local TS={}
local function setTrans(on)
  if on then
    for _,o in ipairs(WS:GetDescendants()) do
      if o:IsA("BasePart") then
        if TS[o]==nil then TS[o]=o.LocalTransparencyModifier end
        o.LocalTransparencyModifier=0.65
      end
    end
  else
    for o,v in pairs(TS) do
      if o and o.Parent then pcall(function() o.LocalTransparencyModifier=v end) end
    end
    TS={}
  end
end

-- KILL
local function kill(t)
  local r,a=capR,capA
  if not r then
    for _,rr in ipairs(allRemotes()) do
      if combatName(rr.Name) then r=rr break end
    end
  end
  if not r then log("kill: no combat remote") return false end
  local na={}
  local rep=false
  if a then
    for i=1,#a do
      local v=a[i]
      if type(v)=="number" then na[i]=999999
      elseif typeof(v)=="Instance" and t and not rep then na[i]=t rep=true
      else na[i]=v end
    end
  end
  if t and not rep then na[#na+1]=t na[#na+1]=999999 end
  local ok=fire(r,table.unpack(na))
  if ok then log("kill fired: "..r.Name) end
  return ok
end
local function aura()
  if not S.Aura then return end
  local c=LP.Character
  local hr=c and c:FindFirstChild("HumanoidRootPart")
  if not hr then return end
  for _,m in ipairs(zombies()) do
    local z=m:FindFirstChild("HumanoidRootPart")
    if z and (z.Position-hr.Position).Magnitude<=S.AuraR then pcall(function() kill(m) end) end
  end
end

-- FUZZ
local function fuzzUnlock()
  local n=0
  for _,r in ipairs(allRemotes()) do
    if unlockName(r.Name) then
      for id=1,300 do
        pcall(function()
          if r:IsA("RemoteEvent") then r:FireServer(id) else r:InvokeServer(id) end
        end)
      end
      n=n+1
    end
  end
  log("unlock fuzz: "..n.." remotes")
end
local function fuzzMoney()
  local n=0
  for _,r in ipairs(allRemotes()) do
    if moneyName(r.Name) then
      for _,v in ipairs{999999,1000000,2147483647} do
        pcall(function()
          if r:IsA("RemoteEvent") then r:FireServer(v) else r:InvokeServer(v) end
        end)
      end
      n=n+1
    end
  end
  log("money fuzz: "..n.." remotes")
end

-- MONEY REPLAY
local function replayMoney(value)
  if not MoneyCapture then log("no money remote captured yet — earn money in-game first"); return false end
  local na={}
  for i=1,#MoneyCapture.args do
    local v=MoneyCapture.args[i]
    if type(v)=="number" then na[i]=value
    else na[i]=v end
  end
  if #na==0 then na={value} end
  local ok=fire(MoneyCapture.remote,table.unpack(na))
  log("money replay: "..MoneyCapture.name.." value="..tostring(value).." ok="..tostring(ok))
  return ok
end

-- MONEY SCAN
local function scanMoney()
  local found={}
  local ls=LP:FindFirstChild("leaderstats")
  if ls then
    for _,c in ipairs(ls:GetChildren()) do
      if moneyName(c.Name) and (c:IsA("IntValue") or c:IsA("NumberValue")) then
        found[#found+1]={kind="ls",obj=c,val=c.Value}
      end
    end
  end
  for k,v in pairs(LP:GetAttributes()) do
    if moneyName(k) then found[#found+1]={kind="attr",key=k,val=v} end
  end
  return found
end
local function setMoney(v)
  local f=scanMoney()
  for _,x in ipairs(f) do
    if x.kind=="ls" then pcall(function() x.obj.Value=v end)
    elseif x.kind=="attr" then pcall(function() LP:SetAttribute(x.key,v) end) end
  end
  log("setMoney: "..tostring(v).." on "..#f.." targets")
  return #f
end

-- MOVEMENT
local flyBV,flyG
local function setFly(on)
  local c=LP.Character
  local hr=c and c:FindFirstChild("HumanoidRootPart")
  local h=c and c:FindFirstChildOfClass("Humanoid")
  if not hr or not h then return end
  if on then
    h.PlatformStand=true
    flyBV=Instance.new("BodyVelocity")
    flyBV.MaxForce=Vector3.new(1e5,1e5,1e5) flyBV.Velocity=Vector3.new(0,50,0) flyBV.Parent=hr
    flyG=Instance.new("BodyGyro")
    flyG.MaxTorque=Vector3.new(1e5,1e5,1e5) flyG.P=10000 flyG.Parent=hr
    log("flight on")
  else
    h.PlatformStand=false
    if flyBV then flyBV:Destroy() flyBV=nil end
    if flyG then flyG:Destroy() flyG=nil end
    log("flight off")
  end
end
local function updFly()
  if not S.Fly or not flyBV then return end
  local cam=WS.CurrentCamera if not cam then return end
  local mv=Vector3.new()
  if UI_:IsKeyDown(Enum.KeyCode.W) then mv=mv+cam.CFrame.LookVector end
  if UI_:IsKeyDown(Enum.KeyCode.S) then mv=mv-cam.CFrame.LookVector end
  if UI_:IsKeyDown(Enum.KeyCode.A) then mv=mv-cam.CFrame.RightVector end
  if UI_:IsKeyDown(Enum.KeyCode.D) then mv=mv+cam.CFrame.RightVector end
  if UI_:IsKeyDown(Enum.KeyCode.Space) then mv=mv+Vector3.new(0,1,0) end
  if UI_:IsKeyDown(Enum.KeyCode.LeftShift) then mv=mv-Vector3.new(0,1,0) end
  flyBV.Velocity=mv*S.FlySpeed+Vector3.new(0,8,0)
  flyG.CFrame=cam.CFrame
end
local function forceSpeed()
  if not S.Speed then return end
  local c=LP.Character
  local h=c and c:FindFirstChildOfClass("Humanoid")
  if h then
    h.WalkSpeed=S.SpdVal
    if h.UseJumpPower then h.JumpPower=S.SpdVal*0.8 end
  end
end
local function tp(pos)
  local c=LP.Character
  local hr=c and c:FindFirstChild("HumanoidRootPart")
  if hr then hr.CFrame=CFrame.new(pos+Vector3.new(0,3,0)) end
end

-- ANTI-AFK
local aafkC
local function setAAFK(on)
  if on then
    if aafkC then return end
    aafkC=LP.Idled:Connect(function()
      pcall(function()
        game:GetService("VirtualUser"):CaptureController()
        game:GetService("VirtualUser"):ClickButton2(Vector2.new())
      end)
    end)
    log("anti-afk on")
  else
    if aafkC then aafkC:Disconnect() aafkC=nil end
    log("anti-afk off")
  end
end

-- AUTO-DETECT
local adC
local function setAD(on)
  if on then
    if adC then return end
    adC=RS.Heartbeat:Connect(function()
      if not S.AD then return end
      local c=LP.Character
      local hr=c and c:FindFirstChild("HumanoidRootPart")
      if not hr then return end
      local best,bd=nil,math.huge
      for _,m in ipairs(zombies()) do
        local z=m:FindFirstChild("HumanoidRootPart")
        if z then
          local d=(z.Position-hr.Position).Magnitude
          if d<bd then best,bd=m,d end
        end
      end
      if best and bd<=S.AuraR then pcall(function() kill(best) end) end
    end)
  else
    if adC then adC:Disconnect() adC=nil end
  end
end

-- UI
local function pgui()
  local o,g=pcall(function()
    if gethui then return gethui() end
    return game:GetService("CoreGui")
  end)
  if o and g and typeof(g)=="Instance" then return g end
  return LP:FindFirstChild("PlayerGui") or LP:WaitForChild("PlayerGui",5)
end
local BG=Color3.fromRGB(16,16,26)
local LN=Color3.fromRGB(255,255,255)
local AC=Color3.fromRGB(140,100,255)
local TM=Color3.fromRGB(238,238,248)
local TD=Color3.fromRGB(150,150,170)
local RED=Color3.fromRGB(255,100,100)
local GRN=Color3.fromRGB(100,255,150)
local YEL=Color3.fromRGB(255,220,100)

local function stroke(p,c,t,tr)
  local s=Instance.new("UIStroke")
  s.Color=c s.Thickness=t or 1 s.Transparency=tr or 0.6 s.Parent=p
  return s
end
local function lbl(p,t,sz,c)
  local l=Instance.new("TextLabel")
  l.BackgroundTransparency=1 l.Text=t l.TextColor3=c or TM
  l.Font=Enum.Font.Gotham l.TextSize=sz or 14
  l.TextXAlignment=Enum.TextXAlignment.Left l.TextWrapped=true
  l.Size=UDim2.new(1,0,0,sz or 14) l.Parent=p
  return l
end
local function btn(p,t,cb,h)
  local b=Instance.new("TextButton")
  b.BackgroundColor3=Color3.fromRGB(30,30,46) b.BackgroundTransparency=0.25
  b.BorderSizePixel=0 b.Text=t b.TextColor3=TM
  b.Font=Enum.Font.GothamMedium b.TextSize=14
  b.Size=UDim2.new(1,0,0,h or 34) b.AutoButtonColor=false b.Parent=p
  stroke(b,AC,1,0.7)
  b.MouseEnter:Connect(function() b.BackgroundColor3=Color3.fromRGB(45,40,70) end)
  b.MouseLeave:Connect(function() b.BackgroundColor3=Color3.fromRGB(30,30,46) end)
  b.MouseButton1Click:Connect(function()
    local o,e=pcall(cb)
    if not o then log("UI: "..tostring(e)) end
  end)
  return b
end
local function tgl(p,txt,k,cb)
  local r=Instance.new("Frame")
  r.BackgroundTransparency=1 r.Size=UDim2.new(1,0,0,34) r.Parent=p
  local l=lbl(r,txt,14) l.Size=UDim2.new(0.7,0,0,34)
  local b=Instance.new("TextButton")
  b.Size=UDim2.new(0,64,0,26) b.Position=UDim2.new(1,-64,0,4)
  b.BackgroundColor3=S[k] and AC or Color3.fromRGB(50,50,70)
  b.BackgroundTransparency=0.2 b.BorderSizePixel=0
  b.Text=S[k] and "ON" or "OFF" b.TextColor3=TM
  b.Font=Enum.Font.GothamBold b.TextSize=13 b.Parent=r
  stroke(b,AC,1,0.6)
  b.MouseButton1Click:Connect(function()
    S[k]=not S[k]
    b.Text=S[k] and "ON" or "OFF"
    b.BackgroundColor3=S[k] and AC or Color3.fromRGB(50,50,70)
    if cb then
      local o,e=pcall(cb,S[k])
      if not o then log("tgl: "..tostring(e)) end
    end
    log(txt.." -> "..tostring(S[k]))
  end)
  return r
end
local function sld(p,txt,k,mn,mx,cb)
  local r=Instance.new("Frame")
  r.BackgroundTransparency=1 r.Size=UDim2.new(1,0,0,48) r.Parent=p
  local l=lbl(r,txt..": "..tostring(S[k]),14) l.Size=UDim2.new(1,0,0,18)
  local bar=Instance.new("Frame")
  bar.Size=UDim2.new(1,0,0,12) bar.Position=UDim2.new(0,0,0,22)
  bar.BackgroundColor3=Color3.fromRGB(40,40,58) bar.BorderSizePixel=0 bar.Parent=r
  local fill=Instance.new("Frame")
  fill.Size=UDim2.new((S[k]-mn)/(mx-mn),0,1,0)
  fill.BackgroundColor3=AC fill.BorderSizePixel=0 fill.Parent=bar
  bar.InputBegan:Connect(function(io)
    if io.UserInputType==Enum.UserInputType.MouseButton1 or io.UserInputType==Enum.UserInputType.Touch then
      local cn
      cn=UI_.InputChanged:Connect(function(ic)
        if ic.UserInputType==Enum.UserInputType.MouseMovement or ic.UserInputType==Enum.UserInputType.Touch then
          local rel=math.clamp((ic.Position.X-bar.AbsolutePosition.X)/bar.AbsoluteSize.X,0,1)
          local v=math.floor(mn+(mx-mn)*rel)
          S[k]=v fill.Size=UDim2.new(rel,0,1,0)
          l.Text=txt..": "..tostring(v)
          if cb then pcall(cb,v) end
        end
      end)
      UI_.InputEnded:Connect(function(ie)
        if ie.UserInputType==Enum.UserInputType.MouseButton1 or ie.UserInputType==Enum.UserInputType.Touch then
          if cn then cn:Disconnect() end
        end
      end)
    end
  end)
end

-- TABS
local TB={}
TB.esp=function(p)
  tgl(p,"ESP Master","ESP",function(on) if on then updESP() else clearESP() end end)
  tgl(p,"Zombie ESP (red)","ZESP",function() end)
  tgl(p,"Player ESP (blue)","PESP",function() end)
  tgl(p,"ESP Snaplines","Lines",function() end)
  btn(p,"Refresh ESP",function() updESP() log("ESP refreshed") end)
  btn(p,"ESP Test / Diagnostics",function()
    local z=zombies()
    local pls={}
    for _,pl in ipairs(P:GetPlayers()) do
      if pl~=LP then
        pls[#pls+1]=pl.Name..(pl.Character and "(char)" or "(no char)")
      end
    end
    log("zombies detected: "..#z)
    log("players detected: "..#pls.." ["..table.concat(pls,", ").."]")
    log("last ESP counts: z="..lastESPCount.z.." p="..lastESPCount.p)
  end)
  if not Drawing then lbl(p,"Drawing API not available — highlights only.",11,RED) end
end
TB.combat=function(p)
  tgl(p,"Kill Aura","Aura",function() end)
  sld(p,"Kill Aura Range","AuraR",10,200)
  tgl(p,"Instant Kill (auto, 50 studs)","IK",function() end)
  btn(p,"Instant Kill Nearest",function()
    local zs=zombies() if #zs==0 then log("no zombies") return end
    local c=LP.Character local hr=c and c:FindFirstChild("HumanoidRootPart") if not hr then return end
    local best,bd=nil,math.huge
    for _,z in ipairs(zs) do
      local zh=z:FindFirstChild("HumanoidRootPart")
      if zh then local d=(zh.Position-hr.Position).Magnitude if d<bd then best,bd=z,d end end
    end
    if best then kill(best) end
  end)
  btn(p,"Kill All Zombies",function()
    for _,z in ipairs(zombies()) do pcall(function() kill(z) end) end
    log("kill-all fired")
  end)
  lbl(p,spyOK and "Remote spy: ACTIVE" or "Remote spy: NOT AVAILABLE",12,spyOK and AC or RED)
  lbl(p,"Combat remote: "..(capR and capR.Name or "none (fire in-game)"),12,capR and GRN or TD)
end
TB.detect=function(p)
  tgl(p,"Auto-Detect","AD",setAD)
  lbl(p,"Scans zombies every heartbeat, fires combat remote in range.",12,TD)
  btn(p,"Scan Remotes",function()
    local n,c,u,m,a=0,0,0,0,0
    for _,r in ipairs(allRemotes()) do
      n=n+1
      if combatName(r.Name) then c=c+1 end
      if unlockName(r.Name) then u=u+1 end
      if moneyName(r.Name) then m=m+1 end
      if ammoName(r.Name) then a=a+1 end
    end
    log(string.format("remotes: %d | combat=%d unlock=%d money=%d ammo=%d",n,c,u,m,a))
  end)
end
TB.unlocks=function(p)
  btn(p,"Unlock All (fuzz 1-300)",fuzzUnlock)
  btn(p,"Replay Captured Unlock Remote",function()
    if not UnlockCapture then log("no unlock remote captured — open shop once"); return end
    for id=1,300 do
      local na={}
      for i=1,#UnlockCapture.args do
        local v=UnlockCapture.args[i]
        if type(v)=="number" then na[i]=id else na[i]=v end
      end
      if #na==0 then na={id} end
      fire(UnlockCapture.remote,table.unpack(na))
    end
    log("replayed "..UnlockCapture.name.." with 1-300")
  end)
  lbl(p,"Unlock remote: "..(UnlockCapture and UnlockCapture.name or "none captured"),12,UnlockCapture and GRN or TD)
  lbl(p,"Open shop/armory once to capture the unlock remote.",11,TD)
end
TB.movement=function(p)
  tgl(p,"Flight","Fly",setFly)
  sld(p,"Fly Speed","FlySpeed",20,200)
  tgl(p,"Speed Boost","Speed",function(on) if on then forceSpeed() end end)
  sld(p,"WalkSpeed","SpdVal",16,300,forceSpeed)
  btn(p,"Teleport to Mouse",function()
    local ms=LP:GetMouse()
    if ms and ms.Hit then tp(ms.Hit.Position) log("tp to cursor") end
  end)
  btn(p,"Teleport to Random Zombie",function()
    local zs=zombies() if #zs==0 then log("no zombies") return end
    local z=zs[math.random(1,#zs)]
    local hr=z:FindFirstChild("HumanoidRootPart")
    if hr then tp(hr.Position) log("tp to zombie") end
  end)
end
TB.weapon=function(p)
  tgl(p,"Infinite Ammo (hook)","InfiniteAmmo",installAmmoHook)
  lbl(p,"Hooks ChangeMagAndAmmo remote — sets ammo arg to 999999.",11,TD)
  btn(p,"Manual Ammo Refill (scan tools)",function()
    local n=0
    local char=LP.Character
    local bp=LP:FindFirstChild("Backpack")
    local function scan(container)
      if not container then return end
      for _,tool in ipairs(container:GetChildren()) do
        if tool:IsA("Tool") then
          local gs=tool:FindFirstChild("GunScript_Server")
          if gs then
            local mag=gs:FindFirstChild("Mag")
            local ammo=gs:FindFirstChild("Ammo")
            if mag and mag:IsA("ValueBase") then mag.Value=999999 end
            if ammo and ammo:IsA("ValueBase") then ammo.Value=999999 end
            n=n+1
          end
        end
      end
    end
    scan(char) scan(bp)
    log("manual ammo refill: "..n.." guns")
  end)
end
TB.economy=function(p)
  lbl(p,"Money remote: "..(MoneyCapture and (MoneyCapture.name.." (captured "..MoneyCapture.time..")") or "none yet"),12,MoneyCapture and GRN or TD)
  lbl(p,"Server-authoritative games: local SetValue is visual only. Use Replay below.",11,YEL)
  btn(p,"Scan Money Values",function()
    local f=scanMoney()
    log("money scan: "..#f.." targets")
    for _,x in ipairs(f) do
      log("  "..x.kind.." "..(x.obj and x.obj.Name or x.key).." = "..tostring(x.val))
    end
  end)
  btn(p,"Set Money 999999 (LOCAL - visual only)",function()
    local n=setMoney(999999)
    if n==0 then log("no local money values found") end
  end)
  btn(p,"Replay Captured Money Remote (999999)",function()
    replayMoney(999999)
  end)
  btn(p,"Replay Money Remote x10 (999999)",function()
    for i=1,10 do
      task.wait(0.1)
      replayMoney(999999)
    end
  end)
  btn(p,"Show Captured Money Remote Args",function()
    if not MoneyCapture then log("no money remote captured"); return end
    log("remote: "..MoneyCapture.name)
    for i,v in ipairs(MoneyCapture.args) do
      log("  arg["..i.."] = "..tostring(v).." ("..typeof(v)..")")
    end
  end)
  btn(p,"Fuzz Money Remotes",fuzzMoney)
  lbl(p,"Earn money once in-game to capture the real remote, then Replay.",11,TD)
end
TB.security=function(p)
  tgl(p,"Staff/Owner Detect","AdminDetect",setAdminDetect)
  tgl(p,"Auto-Hop When Detected","AutoHop",function() end)
  sld(p,"Hop Cooldown (sec)","HopCooldown",5,60)
  tgl(p,"Anti-Cheat Bypass (block kick/ban)","ACBypass",installACHook)
  lbl(p,"AC bypass blocks kick/ban/detect remotes + self-kick.",11,TD)
  local wlBox=Instance.new("TextBox")
  wlBox.Size=UDim2.new(1,0,0,60)
  wlBox.BackgroundColor3=Color3.fromRGB(30,30,46)
  wlBox.BackgroundTransparency=0.3
  wlBox.BorderSizePixel=0
  wlBox.Text=table.concat(AdminWatchlist,", ")
  wlBox.PlaceholderText="comma-separated usernames"
  wlBox.TextColor3=TM
  wlBox.Font=Enum.Font.Code
  wlBox.TextSize=13
  wlBox.TextWrapped=true
  wlBox.TextXAlignment=Enum.TextXAlignment.Left
  wlBox.TextYAlignment=Enum.TextYAlignment.Top
  wlBox.Parent=p
  stroke(wlBox,AC,1,0.6)
  btn(p,"Save Watchlist",function()
    AdminWatchlist={}
    for name in wlBox.Text:gmatch("[^,%s]+") do AdminWatchlist[#AdminWatchlist+1]=name end
    log("watchlist saved: "..#AdminWatchlist.." entries")
  end)
  btn(p,"Scan Current Server",function()
    local found=0
    for _,pl in ipairs(P:GetPlayers()) do
      if pl~=LP then
        local isAdm,why=isStaffPlayer(pl)
        if isAdm then log("STAFF: "..pl.Name.." ("..(why or "?")..")") found=found+1 end
      end
    end
    if found==0 then log("no staff detected") end
  end)
  btn(p,"Manual Hop to Quiet Server",function() task.spawn(hopToQuietServer) end)
  btn(p,"Show Server Info",function()
    log("PlaceId: "..tostring(game.PlaceId))
    log("JobId: "..tostring(game.JobId))
    log("Players: "..#P:GetPlayers().." / "..P.MaxPlayers)
  end)
end
TB.misc=function(p)
  tgl(p,"Transparent World","Trans",setTrans)
  tgl(p,"Anti-AFK","AntiAFK",setAAFK)
  btn(p,"Fullbright",function()
    game:GetService("Lighting").Brightness=2
    game:GetService("Lighting").Ambient=Color3.fromRGB(200,200,200)
    log("fullbright applied")
  end)
  btn(p,"Clear ESP",function() clearESP() log("ESP cleared") end)
  btn(p,"Toggle All Off",function()
    S.ESP=false S.Lines=false S.IK=false S.AD=false S.Trans=false
    S.Fly=false S.Speed=false S.AntiAFK=false S.Aura=false
    S.AdminDetect=false S.InfiniteAmmo=false S.ACBypass=false
    clearESP()
    if flyBV then flyBV:Destroy() flyBV=nil end
    if flyG then flyG:Destroy() flyG=nil end
    log("all toggles off")
  end)
end
TB.audit=function(p)
  local sc=Instance.new("ScrollingFrame")
  sc.Size=UDim2.new(1,0,1,0) sc.BackgroundTransparency=1
  sc.BorderSizePixel=0 sc.ScrollBarThickness=4
  sc.CanvasSize=UDim2.new(0,0,0,0)
  sc.AutomaticCanvasSize=Enum.AutomaticSize.Y sc.Parent=p
  local lo=Instance.new("UIListLayout")
  lo.SortOrder=Enum.SortOrder.LayoutOrder lo.Padding=UDim.new(0,4) lo.Parent=sc
  LogRebuild=function()
    if not sc.Parent then return end
    for _,c in ipairs(sc:GetChildren()) do
      if c:IsA("TextLabel") then c:Destroy() end
    end
    for _,ln in ipairs(Logs) do
      local l=Instance.new("TextLabel")
      l.BackgroundTransparency=1 l.Text=ln l.TextColor3=TD
      l.Font=Enum.Font.Code l.TextSize=12 l.TextWrapped=true
      l.Size=UDim2.new(1,-8,0,16) l.TextXAlignment=Enum.TextXAlignment.Left l.Parent=sc
    end
    sc.CanvasPosition=Vector2.new(0,math.max(0,sc.AbsoluteCanvasSize.Y-sc.AbsoluteWindowSize.Y))
  end
  LogRebuild()
end
TB.debug=function(p)
  lbl(p,"Spy: "..(spyOK and "ACTIVE" or "FAILED"),13,spyOK and GRN or RED)
  lbl(p,"Ammo hook: "..(AmmoHookActive and "ACTIVE" or "OFF"),13,AmmoHookActive and GRN or TD)
  lbl(p,"AC hook: "..(ACHookActive and "ACTIVE" or "OFF"),13,ACHookActive and GRN or TD)
  lbl(p,"Captured combat: "..(capR and capR.Name or "none"),12,capR and GRN or TD)
  lbl(p,"Captured money: "..(MoneyCapture and MoneyCapture.name or "none"),12,MoneyCapture and GRN or TD)
  lbl(p,"Total remotes: "..#allRemotes(),12,TM)
  btn(p,"List All Remotes",function()
    local n=0
    for _,r in ipairs(allRemotes()) do
      log("REMOTE: "..r.Name.." ("..r.ClassName..")")
      n=n+1
      if n>=80 then log("... truncated at 80"); break end
    end
  end)
  btn(p,"Show Recent Remote Calls",function()
    if #RecentCalls==0 then log("no calls captured yet"); return end
    local start=math.max(1,#RecentCalls-20)
    for i=start,#RecentCalls do
      local c=RecentCalls[i]
      log(c.time.." "..c.name.." ["..c.types.."]")
    end
  end)
  btn(p,"Dump Character Info",function()
    local c=LP.Character
    if not c then log("no character"); return end
    local h=c:FindFirstChildOfClass("Humanoid")
    if h then
      log("WalkSpeed: "..h.WalkSpeed.." | JumpPower: "..h.JumpPower.." | PlatformStand: "..tostring(h.PlatformStand))
      log("Health: "..h.Health.."/"..h.MaxHealth)
    end
    local hrp=c:FindFirstChild("HumanoidRootPart")
    if hrp then log("Pos: "..tostring(hrp.Position)) end
  end)
  btn(p,"Clear Recent Calls",function() RecentCalls={} log("recent calls cleared") end)
  btn(p,"Replay Last Combat Call (999999)",function()
    if not capR then log("no combat remote captured"); return end
    local na={}
    if capA then
      for i=1,#capA do
        if type(capA[i])=="number" then na[i]=999999
        else na[i]=capA[i] end
      end
    end
    if #na==0 then na={999999} end
    fire(capR,table.unpack(na))
    log("replayed "..capR.Name)
  end)
end
TB.account=function(p)
  lbl(p,"Key: "..(Ses.key or "N/A"),14,AC)
  lbl(p,"Tier: "..(Ses.entry and Ses.entry.tier or "N/A"),13)
  lbl(p,"Expires: "..(Ses.entry and tostring(Ses.entry.expires) or "N/A"),13)
  lbl(p,"HWID: "..HWID,11,TD)
  btn(p,"Copy Key",function()
    if setclipboard and Ses.key then setclipboard(Ses.key) log("key copied")
    else log("no clipboard") end
  end)
  btn(p,"Reload Key DB",function()
    local db,er=fetchDB()
    if db then
      local ok,en,rs=checkKey(Ses.key,db)
      if ok then Ses.entry=en log("key valid")
      else log("key invalid: "..tostring(rs)) end
    else log("reload fail: "..tostring(er)) end
  end)
end

-- UIRefs
local UIRefs={}
local function NX_ExpandUI()
  if not UIRefs.frame then return end
  UIRefs.frame.Size=UDim2.new(0,720,0,500)
  if UIRefs.side then UIRefs.side.Visible=true end
  if UIRefs.content then UIRefs.content.Visible=true end
  if UIRefs.minBtn then UIRefs.minBtn.Text="—" end
end
local function NX_MinimizeUI()
  if not UIRefs.frame then return end
  UIRefs.frame.Size=UDim2.new(0,720,0,44)
  if UIRefs.side then UIRefs.side.Visible=false end
  if UIRefs.content then UIRefs.content.Visible=false end
  if UIRefs.minBtn then UIRefs.minBtn.Text="+" end
end
local function NX_ToggleUI()
  if not UIRefs.frame then return end
  if UIRefs.frame.Visible then
    UIRefs.frame.Visible=false
    log("UI hidden (logo to show)")
  else
    UIRefs.frame.Visible=true
    if UIRefs.frame.Size.Y.Offset<=50 then NX_ExpandUI() end
    log("UI shown")
  end
end

local function makeLogo(parentGui)
  for _,g in ipairs(parentGui:GetChildren()) do
    if g.Name=="NX_LOGO" then g:Destroy() end
  end
  local g=Instance.new("ScreenGui")
  g.Name="NX_LOGO" g.ResetOnSpawn=false
  g.DisplayOrder=1000 g.Enabled=true
  g.ZIndexBehavior=Enum.ZIndexBehavior.Sibling g.Parent=parentGui

  local logo=Instance.new("TextButton")
  logo.Name="NXLogoBtn"
  logo.Size=UDim2.new(0,64,0,64)
  logo.Position=UDim2.new(0,20,0.5,-32)
  logo.BackgroundColor3=BG
  logo.BackgroundTransparency=0.15
  logo.BorderSizePixel=0
  logo.Text="NX"
  logo.TextColor3=AC
  logo.Font=Enum.Font.GothamBlack
  logo.TextSize=22
  logo.AutoButtonColor=false
  logo.Parent=g
  stroke(logo,AC,1.5,0.3)
  if UIBlur then pcall(function() UIBlur(logo) end) end

  local dragging,dragStart,startPos,moved
  logo.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
      dragging=true moved=false
      dragStart=input.Position
      startPos=logo.Position
    end
  end)
  UI_.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
      local d=input.Position-dragStart
      if math.abs(d.X)>4 or math.abs(d.Y)>4 then moved=true end
      logo.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
    end
  end)
  UI_.InputEnded:Connect(function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch) then
      dragging=false
      if not moved then NX_ToggleUI() end
    end
  end)
  print("[NX] logo created")
  return logo
end

local function buildUI()
  local parent=pgui()
  for _,g in ipairs(parent:GetChildren()) do
    if g.Name=="NX_CHEAT_ENGINE" then g:Destroy() end
  end
  local g=Instance.new("ScreenGui")
  g.Name="NX_CHEAT_ENGINE" g.ResetOnSpawn=false
  g.DisplayOrder=999 g.Enabled=true
  g.ZIndexBehavior=Enum.ZIndexBehavior.Sibling g.Parent=parent

  local mn=Instance.new("Frame")
  mn.Name="Main"
  mn.Size=UDim2.new(0,720,0,500)
  mn.Position=UDim2.new(0.5,-360,0.5,-250)
  mn.BackgroundColor3=BG mn.BackgroundTransparency=0.22
  mn.BorderSizePixel=0 mn.Active=true mn.Visible=true mn.Parent=g
  stroke(mn,LN,1,0.75)
  if UIBlur then pcall(function() UIBlur(mn) end) end

  local dragOn,dragStart,startPos
  mn.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
      if input.Position.Y < mn.AbsolutePosition.Y+44 then
        dragOn=true dragStart=input.Position startPos=mn.Position
      end
    end
  end)
  UI_.InputChanged:Connect(function(input)
    if dragOn and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
      local d=input.Position-dragStart
      mn.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)
    end
  end)
  UI_.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
      dragOn=false
    end
  end)

  local tt=Instance.new("TextLabel")
  tt.BackgroundTransparency=1 tt.Text="NX CHEAT ENGINE" tt.TextColor3=AC
  tt.Font=Enum.Font.GothamBlack tt.TextSize=18
  tt.Size=UDim2.new(0,300,0,40) tt.Position=UDim2.new(0,18,0,8)
  tt.TextXAlignment=Enum.TextXAlignment.Left tt.Parent=mn

  local vr=Instance.new("TextLabel")
  vr.BackgroundTransparency=1 vr.Text="v1.7" vr.TextColor3=TD
  vr.Font=Enum.Font.Gotham vr.TextSize=12
  vr.Size=UDim2.new(0,60,0,20) vr.Position=UDim2.new(1,-110,0,16) vr.Parent=mn

  local closeBtn=Instance.new("TextButton")
  closeBtn.Size=UDim2.new(0,30,0,28) closeBtn.Position=UDim2.new(1,-40,0,8)
  closeBtn.BackgroundColor3=Color3.fromRGB(50,30,40) closeBtn.BackgroundTransparency=0.3
  closeBtn.BorderSizePixel=0 closeBtn.Text="×" closeBtn.TextColor3=RED
  closeBtn.Font=Enum.Font.GothamBold closeBtn.TextSize=20
  closeBtn.AutoButtonColor=false closeBtn.Parent=mn
  stroke(closeBtn,RED,1,0.6)
  closeBtn.MouseButton1Click:Connect(function()
    mn.Visible=false
    log("UI closed (logo to reopen)")
  end)

  local minBtn=Instance.new("TextButton")
  minBtn.Size=UDim2.new(0,30,0,28) minBtn.Position=UDim2.new(1,-74,0,8)
  minBtn.BackgroundColor3=Color3.fromRGB(30,30,46) minBtn.BackgroundTransparency=0.3
  minBtn.BorderSizePixel=0 minBtn.Text="—" minBtn.TextColor3=TM
  minBtn.Font=Enum.Font.GothamBold minBtn.TextSize=16
  minBtn.AutoButtonColor=false minBtn.Parent=mn
  stroke(minBtn,AC,1,0.6)

  local sd=Instance.new("Frame")
  sd.Size=UDim2.new(0,150,1,-52) sd.Position=UDim2.new(0,0,0,44)
  sd.BackgroundTransparency=1 sd.Parent=mn
  local sl=Instance.new("UIListLayout")
  sl.SortOrder=Enum.SortOrder.LayoutOrder sl.Padding=UDim.new(0,4) sl.Parent=sd

  local cf=Instance.new("Frame")
  cf.Size=UDim2.new(1,-166,1,-52) cf.Position=UDim2.new(0,158,0,44)
  cf.BackgroundTransparency=1 cf.Parent=mn
  local cl=Instance.new("UIListLayout")
  cl.SortOrder=Enum.SortOrder.LayoutOrder cl.Padding=UDim.new(0,6) cl.Parent=cf

  UIRefs.frame=mn UIRefs.side=sd UIRefs.content=cf UIRefs.minBtn=minBtn UIRefs.closeBtn=closeBtn

  minBtn.MouseButton1Click:Connect(function()
    if mn.Size.Y.Offset<=50 then NX_ExpandUI() else NX_MinimizeUI() end
  end)

  local tabs={
    {"esp","ESP"},{"combat","Combat"},{"detect","Auto-Detect"},
    {"unlocks","Unlocks"},{"weapon","Weapon"},{"movement","Movement"},
    {"economy","Economy"},{"security","Security"},{"misc","Misc"},
    {"debug","Debug"},{"audit","Audit Log"},{"account","Account"}
  }
  local tbs={}
  local function sel(id)
    for _,c in ipairs(cf:GetChildren()) do
      if c~=cl then c:Destroy() end
    end
    local b=TB[id]
    if b then
      local h=Instance.new("Frame")
      h.Size=UDim2.new(1,0,1,0) h.BackgroundTransparency=1 h.Parent=cf
      local hl=Instance.new("UIListLayout")
      hl.SortOrder=Enum.SortOrder.LayoutOrder hl.Padding=UDim.new(0,6) hl.Parent=h
      b(h)
    end
    for i,bb in pairs(tbs) do
      bb.BackgroundColor3=(i==id) and AC or Color3.fromRGB(26,26,40)
      bb.BackgroundTransparency=(i==id) and 0.35 or 0.5
    end
  end
  local ord=0
  for _,t in ipairs(tabs) do
    local id,lb=t[1],t[2]
    local b=Instance.new("TextButton")
    b.Size=UDim2.new(1,-8,0,34) b.Position=UDim2.new(0,4,0,0)
    b.BackgroundColor3=Color3.fromRGB(26,26,40) b.BackgroundTransparency=0.5
    b.BorderSizePixel=0 b.Text=lb b.TextColor3=TM
    b.Font=Enum.Font.GothamMedium b.TextSize=14 b.AutoButtonColor=false
    b.LayoutOrder=ord ord=ord+1 b.Parent=sd
    stroke(b,AC,1,0.8)
    b.MouseButton1Click:Connect(function() sel(id) end)
    tbs[id]=b
  end
  sel("esp")

  makeLogo(parent)
  print("[NX] main UI built and visible")
  log("NX CHEAT ENGINE loaded")
end

local function gate(reason)
  local parent=pgui()
  for _,g in ipairs(parent:GetChildren()) do
    if g.Name=="NX_KEY_GATE" then g:Destroy() end
  end
  local g=Instance.new("ScreenGui")
  g.Name="NX_KEY_GATE" g.ResetOnSpawn=false
  g.DisplayOrder=1001 g.Enabled=true
  g.ZIndexBehavior=Enum.ZIndexBehavior.Sibling g.Parent=parent

  local f=Instance.new("Frame")
  f.Size=UDim2.new(0,360,0,220) f.Position=UDim2.new(0.5,-180,0.5,-110)
  f.BackgroundColor3=BG f.BackgroundTransparency=0.18
  f.BorderSizePixel=0 f.Active=true f.Parent=g
  stroke(f,LN,1,0.7)
  if UIBlur then pcall(function() UIBlur(f) end) end

  local tt=Instance.new("TextLabel")
  tt.BackgroundTransparency=1 tt.Text="NX CHEAT ENGINE" tt.TextColor3=AC
  tt.Font=Enum.Font.GothamBlack tt.TextSize=20
  tt.Size=UDim2.new(1,0,0,36) tt.Position=UDim2.new(0,0,0,14) tt.Parent=f

  local sb=Instance.new("TextLabel")
  sb.BackgroundTransparency=1
  sb.Text="Enter license key"..(reason and (" ("..reason..")") or "")
  sb.TextColor3=TD sb.Font=Enum.Font.Gotham sb.TextSize=13
  sb.Size=UDim2.new(1,0,0,22) sb.Position=UDim2.new(0,0,0,48) sb.Parent=f

  local bx=Instance.new("TextBox")
  bx.Size=UDim2.new(1,-40,0,36) bx.Position=UDim2.new(0,20,0,84)
  bx.BackgroundColor3=Color3.fromRGB(30,30,46) bx.BackgroundTransparency=0.3
  bx.BorderSizePixel=0 bx.Text="" bx.PlaceholderText="NX-XXXX-XXXX"
  bx.TextColor3=TM bx.Font=Enum.Font.Code bx.TextSize=15 bx.Parent=f
  stroke(bx,AC,1,0.6)

  local st=Instance.new("TextLabel")
  st.BackgroundTransparency=1 st.Text="" st.TextColor3=RED
  st.Font=Enum.Font.Gotham st.TextSize=12
  st.Size=UDim2.new(1,0,0,18) st.Position=UDim2.new(0,0,0,126) st.Parent=f

  local sm=Instance.new("TextButton")
  sm.Size=UDim2.new(1,-40,0,38) sm.Position=UDim2.new(0,20,0,158)
  sm.BackgroundColor3=AC sm.BackgroundTransparency=0.25
  sm.BorderSizePixel=0 sm.Text="AUTHENTICATE"
  sm.TextColor3=Color3.fromRGB(255,255,255)
  sm.Font=Enum.Font.GothamBold sm.TextSize=14 sm.Parent=f
  stroke(sm,AC,1,0.5)

  sm.MouseButton1Click:Connect(function()
    local k=bx.Text:gsub("%s+","")
    if #k<4 then st.TextColor3=RED st.Text="key too short" return end
    st.TextColor3=TD st.Text="checking..."
    local db,er=fetchDB()
    if not db then st.TextColor3=RED st.Text="db fail: "..tostring(er) return end
    local ok,en,rs=checkKey(k,db)
    if ok then
      Ses.key=k Ses.entry=en
      st.TextColor3=AC st.Text="accepted"
      print("[NX] key accepted")
      task.wait(0.3)
      g:Destroy()
      buildUI()
    else
      st.TextColor3=RED st.Text="rejected: "..tostring(rs)
    end
  end)
  print("[NX] gate shown")
end

local lastESPLog
RS.RenderStepped:Connect(function()
  if not Ses.key then return end
  local ok,err=pcall(updESP)
  if not ok and (not lastESPLog or tick()-lastESPLog>2) then
    log("ESP err: "..tostring(err)); lastESPLog=tick()
  end
  pcall(updFly)
  pcall(forceSpeed)
end)
RS.Stepped:Connect(function()
  if not Ses.key then return end
  pcall(forceSpeed)
end)
RS.Heartbeat:Connect(function()
  if not Ses.key then return end
  pcall(aura)
  pcall(forceSpeed)
  if S.IK then
    pcall(function()
      local c=LP.Character
      local hr=c and c:FindFirstChild("HumanoidRootPart")
      if hr then
        for _,z in ipairs(zombies()) do
          local zh=z:FindFirstChild("HumanoidRootPart")
          if zh and (zh.Position-hr.Position).Magnitude<50 then pcall(function() kill(z) end) end
        end
      end
    end)
  end
end)

LP.CharacterAdded:Connect(function()
  task.wait(2)
  if S.AdminDetect then setAdminDetect(true) end
  if S.InfiniteAmmo then installAmmoHook() end
  if S.ACBypass then installACHook() end
end)

print("[NX] booting...")
gate()
