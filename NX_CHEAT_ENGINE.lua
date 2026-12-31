-- NX CHEAT ENGINE v1.2 (compact, fixed) — Operation Z-Day
local KEY_URL = "https://raw.githubusercontent.com/ANONIMCHR/key-cheat/refs/heads/main/keys.json"

local P=game:GetService("Players")
local RS=game:GetService("RunService")
local UI_=game:GetService("UserInputService")
local HS=game:GetService("HttpService")
local LP=P.LocalPlayer
local WS=workspace

-- HWID
local HWID=(function()
  if gethwid then local o,i=pcall(gethwid); if o and i then return i end end
  local o,i=pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
  return o and i or "UNKNOWN"
end)()

-- LOG
local Logs={}
local LogRebuild
local function log(m)
  table.insert(Logs,string.format("[%s] %s",os.date("%H:%M:%S"),tostring(m)))
  if #Logs>120 then table.remove(Logs,1) end
  if LogRebuild then LogRebuild() end
end

-- KEY DB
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

-- STATE
local S={ESP=false,Lines=false,IK=false,AD=false,Trans=false,Fly=false,Speed=false,SpdVal=60,AntiAFK=false,Aura=false,AuraR=60}
local Ses={key=nil,entry=nil}

-- REMOTE HELPERS
local function combatName(n)
  n=n:lower()
  for _,p in ipairs{"damage","hit","attack","kill","shoot","fire","strike","melee"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function unlockName(n)
  n=n:lower()
  for _,p in ipairs{"unlock","purchase","equip","skin","weapon","claim","reward","buy"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function moneyName(n)
  n=n:lower()
  for _,p in ipairs{"money","credit","cash","coin","currency","wallet","balance"} do
    if n:find(p,1,true) then return true end
  end
  return false
end
local function allRemotes()
  local t={}
  for _,o in ipairs(game:GetDescendants()) do
    if o:IsA("RemoteEvent") or o:IsA("RemoteFunction") then table.insert(t,o) end
  end
  return t
end

-- FIX: capture varargs before entering closure
local function fire(r,...)
  local a={...}
  local o=pcall(function()
    if r:IsA("RemoteEvent") then
      r:FireServer(table.unpack(a))
    else
      r:InvokeServer(table.unpack(a))
    end
  end)
  return o
end

-- SPY
local capR,capA
local spyOK=false
if hookfunction then
  local p=Instance.new("RemoteEvent")
  local o=pcall(function()
    local old
    old=hookfunction(p.FireServer,function(self,...)
      local a={...}
      if combatName(self.Name) then
        capR=self
        capA=a
      end
      return old(self,...)
    end)
  end)
  p:Destroy()
  spyOK=o
end

-- ENTITY
local function zombies()
  local t={}
  for _,m in ipairs(WS:GetChildren()) do
    if m:IsA("Model") then
      local h=m:FindFirstChildOfClass("Humanoid")
      if h and h.Health>0 and m~=LP.Character and not P:GetPlayerFromCharacter(m) then
        table.insert(t,m)
      end
    end
  end
  return t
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
  if not h then
    h=Instance.new("Highlight")
    h.Name="NX_H"
    h.Parent=m
  end
  h.Adornee=m
  h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
  h.FillTransparency=1
  h.OutlineTransparency=0
  h.OutlineColor=c
  return h
end
local function updESP()
  if not S.ESP then clearESP() return end
  local seen={}
  local cam=WS.CurrentCamera
  local vp=cam and cam.ViewportSize or Vector2.new(1920,1080)
  local org=Vector2.new(vp.X/2,vp.Y)
  for _,m in ipairs(zombies()) do
    local r=EO[m] or {}
    EO[m]=r
    seen[m]=true
    r.h=hi(m,Color3.fromRGB(255,60,60))
    if S.Lines and Drawing then
      if not r.l then
        r.l=Drawing.new("Line")
        r.l.Thickness=1.5
        r.l.Color=Color3.fromRGB(255,80,80)
        r.l.Transparency=1
      end
      local hr=m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
      if hr then
        local p,on=cam:WorldToViewportPoint(hr.Position)
        if on then
          r.l.From=org
          r.l.To=Vector2.new(p.X,p.Y)
          r.l.Visible=true
        else
          r.l.Visible=false
        end
      end
    end
  end
  for _,pl in ipairs(P:GetPlayers()) do
    if pl~=LP and pl.Character then
      seen[pl]=true
      local r=EO[pl] or {}
      EO[pl]=r
      r.h=hi(pl.Character,Color3.fromRGB(80,180,255))
      if S.Lines and Drawing then
        local hr=pl.Character:FindFirstChild("HumanoidRootPart")
        if hr then
          if not r.l then
            r.l=Drawing.new("Line")
            r.l.Thickness=1.5
            r.l.Color=Color3.fromRGB(80,180,255)
            r.l.Transparency=1
          end
          local p,on=cam:WorldToViewportPoint(hr.Position)
          if on then
            r.l.From=org
            r.l.To=Vector2.new(p.X,p.Y)
            r.l.Visible=true
          else
            r.l.Visible=false
          end
        end
      end
    end
  end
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
  if not r or not a then
    for _,rr in ipairs(allRemotes()) do
      if combatName(rr.Name) then
        r=rr
        a={t,999999}
        break
      end
    end
  end
  if not r then log("kill: no remote. fire once in-game first.") return false end
  local na={}
  local rep=false
  for i=1,#a do
    local v=a[i]
    if type(v)=="number" then
      na[i]=999999
    elseif typeof(v)=="Instance" and t and not rep then
      na[i]=t
      rep=true
    else
      na[i]=v
    end
  end
  if t and not rep then
    table.insert(na,t)
    table.insert(na,999999)
  end
  return fire(r,table.unpack(na))
end
local function aura()
  if not S.Aura then return end
  local c=LP.Character
  local hr=c and c:FindFirstChild("HumanoidRootPart")
  if not hr then return end
  for _,m in ipairs(zombies()) do
    local z=m:FindFirstChild("HumanoidRootPart")
    if z and (z.Position-hr.Position).Magnitude<=S.AuraR then
      pcall(function() kill(m) end)
    end
  end
end

-- FUZZ
local function fuzzUnlock()
  local n=0
  for _,r in ipairs(allRemotes()) do
    if unlockName(r.Name) then
      for id=1,300 do
        pcall(function()
          if r:IsA("RemoteEvent") then r:FireServer(id)
          else r:InvokeServer(id) end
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
          if r:IsA("RemoteEvent") then r:FireServer(v)
          else r:InvokeServer(v) end
        end)
      end
      n=n+1
    end
  end
  log("money fuzz: "..n.." remotes")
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
    flyBV.MaxForce=Vector3.new(1e5,1e5,1e5)
    flyBV.Velocity=Vector3.new(0,50,0)
    flyBV.Parent=hr
    flyG=Instance.new("BodyGyro")
    flyG.MaxTorque=Vector3.new(1e5,1e5,1e5)
    flyG.P=10000
    flyG.Parent=hr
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
  local cam=WS.CurrentCamera
  if not cam then return end
  local mv=Vector3.new()
  if UI_:IsKeyDown(Enum.KeyCode.W) then mv=mv+cam.CFrame.LookVector end
  if UI_:IsKeyDown(Enum.KeyCode.S) then mv=mv-cam.CFrame.LookVector end
  if UI_:IsKeyDown(Enum.KeyCode.A) then mv=mv-cam.CFrame.RightVector end
  if UI_:IsKeyDown(Enum.KeyCode.D) then mv=mv+cam.CFrame.RightVector end
  if UI_:IsKeyDown(Enum.KeyCode.Space) then mv=mv+Vector3.new(0,1,0) end
  if UI_:IsKeyDown(Enum.KeyCode.LeftShift) then mv=mv-Vector3.new(0,1,0) end
  flyBV.Velocity=mv*80+Vector3.new(0,8,0)
  flyG.CFrame=cam.CFrame
end
local function setSpd(on)
  local c=LP.Character
  local h=c and c:FindFirstChildOfClass("Humanoid")
  if h then h.WalkSpeed=on and S.SpdVal or 16 end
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

-- UI HELPERS
local function pgui()
  local o,g=pcall(function()
    if gethui then return gethui() end
    return game:GetService("CoreGui")
  end)
  if o and g then return g end
  return LP:WaitForChild("PlayerGui")
end
local BG=Color3.fromRGB(16,16,26)
local LN=Color3.fromRGB(255,255,255)
local AC=Color3.fromRGB(140,100,255)
local TM=Color3.fromRGB(238,238,248)
local TD=Color3.fromRGB(150,150,170)

local function stroke(p,c,t,tr)
  local s=Instance.new("UIStroke")
  s.Color=c
  s.Thickness=t or 1
  s.Transparency=tr or 0.6
  s.Parent=p
  return s
end
local function lbl(p,t,sz,c)
  local l=Instance.new("TextLabel")
  l.BackgroundTransparency=1
  l.Text=t
  l.TextColor3=c or TM
  l.Font=Enum.Font.Gotham
  l.TextSize=sz or 14
  l.TextXAlignment=Enum.TextXAlignment.Left
  l.TextWrapped=true
  l.Size=UDim2.new(1,0,0,sz or 14)
  l.Parent=p
  return l
end
local function btn(p,t,cb,h)
  local b=Instance.new("TextButton")
  b.BackgroundColor3=Color3.fromRGB(30,30,46)
  b.BackgroundTransparency=0.25
  b.BorderSizePixel=0
  b.Text=t
  b.TextColor3=TM
  b.Font=Enum.Font.GothamMedium
  b.TextSize=14
  b.Size=UDim2.new(1,0,0,h or 34)
  b.AutoButtonColor=false
  b.Parent=p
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
  r.BackgroundTransparency=1
  r.Size=UDim2.new(1,0,0,34)
  r.Parent=p
  local l=lbl(r,txt,14)
  l.Size=UDim2.new(0.7,0,0,34)
  local b=Instance.new("TextButton")
  b.Size=UDim2.new(0,64,0,26)
  b.Position=UDim2.new(1,-64,0,4)
  b.BackgroundColor3=S[k] and AC or Color3.fromRGB(50,50,70)
  b.BackgroundTransparency=0.2
  b.BorderSizePixel=0
  b.Text=S[k] and "ON" or "OFF"
  b.TextColor3=TM
  b.Font=Enum.Font.GothamBold
  b.TextSize=13
  b.Parent=r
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
  r.BackgroundTransparency=1
  r.Size=UDim2.new(1,0,0,48)
  r.Parent=p
  local l=lbl(r,txt..": "..tostring(S[k]),14)
  l.Size=UDim2.new(1,0,0,18)
  local bar=Instance.new("Frame")
  bar.Size=UDim2.new(1,0,0,12)
  bar.Position=UDim2.new(0,0,0,22)
  bar.BackgroundColor3=Color3.fromRGB(40,40,58)
  bar.BorderSizePixel=0
  bar.Parent=r
  local fill=Instance.new("Frame")
  fill.Size=UDim2.new((S[k]-mn)/(mx-mn),0,1,0)
  fill.BackgroundColor3=AC
  fill.BorderSizePixel=0
  fill.Parent=bar
  bar.InputBegan:Connect(function(io)
    if io.UserInputType==Enum.UserInputType.MouseButton1 or io.UserInputType==Enum.UserInputType.Touch then
      local cn
      cn=UI_.InputChanged:Connect(function(ic)
        if ic.UserInputType==Enum.UserInputType.MouseMovement or ic.UserInputType==Enum.UserInputType.Touch then
          local rel=math.clamp((ic.Position.X-bar.AbsolutePosition.X)/bar.AbsoluteSize.X,0,1)
          local v=math.floor(mn+(mx-mn)*rel)
          S[k]=v
          fill.Size=UDim2.new(rel,0,1,0)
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
  tgl(p,"ESP Highlights","ESP",function(on) if on then updESP() else clearESP() end end)
  tgl(p,"ESP Snaplines","Lines",function() end)
  btn(p,"Refresh ESP",function() updESP() log("ESP refreshed") end)
end
TB.combat=function(p)
  tgl(p,"Kill Aura","Aura",function() end)
  sld(p,"Kill Aura Range","AuraR",10,200)
  btn(p,"Instant Kill Nearest",function()
    local zs=zombies()
    if #zs==0 then log("no zombies") return end
    local c=LP.Character
    local hr=c and c:FindFirstChild("HumanoidRootPart")
    if not hr then return end
    local best,bd=nil,math.huge
    for _,z in ipairs(zs) do
      local zh=z:FindFirstChild("HumanoidRootPart")
      if zh then
        local d=(zh.Position-hr.Position).Magnitude
        if d<bd then best,bd=z,d end
      end
    end
    if best then kill(best) end
  end)
  btn(p,"Kill All Zombies",function()
    for _,z in ipairs(zombies()) do pcall(function() kill(z) end) end
    log("kill-all fired")
  end)
  lbl(p,spyOK and "Remote spy: ACTIVE" or "Remote spy: NOT AVAILABLE",12,spyOK and AC or Color3.fromRGB(255,120,120))
end
TB.detect=function(p)
  tgl(p,"Auto-Detect","AD",setAD)
  lbl(p,"Scans zombies every heartbeat, fires combat remote in range.",12,TD)
  btn(p,"Scan Remotes",function()
    local n,c,u,m=0,0,0,0
    for _,r in ipairs(allRemotes()) do
      n=n+1
      if combatName(r.Name) then c=c+1 end
      if unlockName(r.Name) then u=u+1 end
      if moneyName(r.Name) then m=m+1 end
    end
    log(string.format("remotes: %d | combat=%d unlock=%d money=%d",n,c,u,m))
  end)
end
TB.unlocks=function(p)
  btn(p,"Unlock All (fuzz 1-300)",fuzzUnlock)
  btn(p,"Unlock All (aggressive 1-500)",function()
    for _,r in ipairs(allRemotes()) do
      if unlockName(r.Name) then
        for id=1,500 do
          pcall(function()
            if r:IsA("RemoteEvent") then r:FireServer(id)
            else r:InvokeServer(id) end
          end)
        end
      end
    end
    log("aggressive unlock done")
  end)
  lbl(p,"Fires remotes with unlock/purchase/equip/skin/weapon/buy names.",12,TD)
end
TB.movement=function(p)
  tgl(p,"Flight","Fly",setFly)
  tgl(p,"Speed Boost","Speed",setSpd)
  sld(p,"WalkSpeed","SpdVal",16,300,function() if S.Speed then setSpd(true) end end)
  btn(p,"Teleport to Mouse",function()
    local ms=LP:GetMouse()
    if ms and ms.Hit then tp(ms.Hit.Position) log("tp to cursor") end
  end)
  btn(p,"Teleport to Random Zombie",function()
    local zs=zombies()
    if #zs==0 then log("no zombies") return end
    local z=zs[math.random(1,#zs)]
    local hr=z:FindFirstChild("HumanoidRootPart")
    if hr then tp(hr.Position) log("tp to zombie") end
  end)
end
TB.economy=function(p)
  btn(p,"Fuzz Money Remotes",fuzzMoney)
  btn(p,"Fuzz All Money Args",function()
    for _,r in ipairs(allRemotes()) do
      if moneyName(r.Name) then
        for _,v in ipairs{999999,1000000,999999999,-1} do
          pcall(function()
            if r:IsA("RemoteEvent") then r:FireServer(v)
            else r:InvokeServer(v) end
          end)
        end
      end
    end
    log("money arg fuzz done")
  end)
  lbl(p,"Targets money/credit/cash/coin/currency/wallet/balance remotes.",12,TD)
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
end
TB.audit=function(p)
  local sc=Instance.new("ScrollingFrame")
  sc.Size=UDim2.new(1,0,1,0)
  sc.BackgroundTransparency=1
  sc.BorderSizePixel=0
  sc.ScrollBarThickness=4
  sc.CanvasSize=UDim2.new(0,0,0,0)
  sc.AutomaticCanvasSize=Enum.AutomaticSize.Y
  sc.Parent=p
  local lo=Instance.new("UIListLayout")
  lo.SortOrder=Enum.SortOrder.LayoutOrder
  lo.Padding=UDim.new(0,4)
  lo.Parent=sc
  LogRebuild=function()
    if not sc.Parent then return end
    for _,c in ipairs(sc:GetChildren()) do
      if c:IsA("TextLabel") then c:Destroy() end
    end
    for _,ln in ipairs(Logs) do
      local l=Instance.new("TextLabel")
      l.BackgroundTransparency=1
      l.Text=ln
      l.TextColor3=TD
      l.Font=Enum.Font.Code
      l.TextSize=12
      l.TextWrapped=true
      l.Size=UDim2.new(1,-8,0,16)
      l.TextXAlignment=Enum.TextXAlignment.Left
      l.Parent=sc
    end
    sc.CanvasPosition=Vector2.new(0,math.max(0,sc.AbsoluteCanvasSize.Y-sc.AbsoluteWindowSize.Y))
  end
  LogRebuild()
end
TB.account=function(p)
  lbl(p,"Key: "..(Ses.key or "N/A"),14,AC)
  lbl(p,"Tier: "..(Ses.entry and Ses.entry.tier or "N/A"),13)
  lbl(p,"Expires: "..(Ses.entry and tostring(Ses.entry.expires) or "N/A"),13)
  lbl(p,"HWID: "..HWID,11,TD)
  btn(p,"Copy Key",function()
    if setclipboard and Ses.key then
      setclipboard(Ses.key)
      log("key copied")
    else
      log("no clipboard")
    end
  end)
  btn(p,"Reload Key DB",function()
    local db,er=fetchDB()
    if db then
      local ok,en,rs=checkKey(Ses.key,db)
      if ok then Ses.entry=en log("key valid")
      else log("key invalid: "..tostring(rs)) end
    else
      log("reload fail: "..tostring(er))
    end
  end)
end

-- BUILD UI
local function buildUI()
  local g=Instance.new("ScreenGui")
  g.Name="NX_CHEAT_ENGINE"
  g.ResetOnSpawn=false
  g.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
  g.Parent=pgui()

  local mn=Instance.new("Frame")
  mn.Size=UDim2.new(0,720,0,500)
  mn.Position=UDim2.new(0.5,-360,0.5,-250)
  mn.BackgroundColor3=BG
  mn.BackgroundTransparency=0.22
  mn.BorderSizePixel=0
  mn.Active=true
  mn.Draggable=true
  mn.Parent=g
  stroke(mn,LN,1,0.75)
  if UIBlur then pcall(function() UIBlur(mn) end) end

  local tt=Instance.new("TextLabel")
  tt.BackgroundTransparency=1
  tt.Text="NX CHEAT ENGINE"
  tt.TextColor3=AC
  tt.Font=Enum.Font.GothamBlack
  tt.TextSize=18
  tt.Size=UDim2.new(0,300,0,40)
  tt.Position=UDim2.new(0,18,0,8)
  tt.TextXAlignment=Enum.TextXAlignment.Left
  tt.Parent=mn

  local vr=Instance.new("TextLabel")
  vr.BackgroundTransparency=1
  vr.Text="v1.2"
  vr.TextColor3=TD
  vr.Font=Enum.Font.Gotham
  vr.TextSize=12
  vr.Size=UDim2.new(0,60,0,20)
  vr.Position=UDim2.new(1,-78,0,16)
  vr.Parent=mn

  local sd=Instance.new("Frame")
  sd.Size=UDim2.new(0,150,1,-52)
  sd.Position=UDim2.new(0,0,0,44)
  sd.BackgroundTransparency=1
  sd.Parent=mn
  local sl=Instance.new("UIListLayout")
  sl.SortOrder=Enum.SortOrder.LayoutOrder
  sl.Padding=UDim.new(0,4)
  sl.Parent=sd

  local cf=Instance.new("Frame")
  cf.Size=UDim2.new(1,-166,1,-52)
  cf.Position=UDim2.new(0,158,0,44)
  cf.BackgroundTransparency=1
  cf.Parent=mn
  local cl=Instance.new("UIListLayout")
  cl.SortOrder=Enum.SortOrder.LayoutOrder
  cl.Padding=UDim.new(0,6)
  cl.Parent=cf

  local tabs={
    {"esp","ESP"},{"combat","Combat"},{"detect","Auto-Detect"},
    {"unlocks","Unlocks"},{"movement","Movement"},{"economy","Economy"},
    {"misc","Misc"},{"audit","Audit Log"},{"account","Account"}
  }
  local tbs={}
  local function sel(id)
    for _,c in ipairs(cf:GetChildren()) do
      if c~=cl then c:Destroy() end
    end
    local b=TB[id]
    if b then
      local h=Instance.new("Frame")
      h.Size=UDim2.new(1,0,1,0)
      h.BackgroundTransparency=1
      h.Parent=cf
      local hl=Instance.new("UIListLayout")
      hl.SortOrder=Enum.SortOrder.LayoutOrder
      hl.Padding=UDim.new(0,6)
      hl.Parent=h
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
    b.Size=UDim2.new(1,-8,0,34)
    b.Position=UDim2.new(0,4,0,0)
    b.BackgroundColor3=Color3.fromRGB(26,26,40)
    b.BackgroundTransparency=0.5
    b.BorderSizePixel=0
    b.Text=lb
    b.TextColor3=TM
    b.Font=Enum.Font.GothamMedium
    b.TextSize=14
    b.AutoButtonColor=false
    b.LayoutOrder=ord
    ord=ord+1
    b.Parent=sd
    stroke(b,AC,1,0.8)
    b.MouseButton1Click:Connect(function() sel(id) end)
    tbs[id]=b
  end
  sel("esp")
  log("NX CHEAT ENGINE loaded")
end

-- KEY GATE
local function gate(reason)
  local g=Instance.new("ScreenGui")
  g.Name="NX_KEY_GATE"
  g.ResetOnSpawn=false
  g.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
  g.Parent=pgui()

  local f=Instance.new("Frame")
  f.Size=UDim2.new(0,360,0,220)
  f.Position=UDim2.new(0.5,-180,0.5,-110)
  f.BackgroundColor3=BG
  f.BackgroundTransparency=0.18
  f.BorderSizePixel=0
  f.Active=true
  f.Draggable=true
  f.Parent=g
  stroke(f,LN,1,0.7)
  if UIBlur then pcall(function() UIBlur(f) end) end

  local tt=Instance.new("TextLabel")
  tt.BackgroundTransparency=1
  tt.Text="NX CHEAT ENGINE"
  tt.TextColor3=AC
  tt.Font=Enum.Font.GothamBlack
  tt.TextSize=20
  tt.Size=UDim2.new(1,0,0,36)
  tt.Position=UDim2.new(0,0,0,14)
  tt.Parent=f

  local sb=Instance.new("TextLabel")
  sb.BackgroundTransparency=1
  sb.Text="Enter license key"..(reason and (" ("..reason..")") or "")
  sb.TextColor3=TD
  sb.Font=Enum.Font.Gotham
  sb.TextSize=13
  sb.Size=UDim2.new(1,0,0,22)
  sb.Position=UDim2.new(0,0,0,48)
  sb.Parent=f

  local bx=Instance.new("TextBox")
  bx.Size=UDim2.new(1,-40,0,36)
  bx.Position=UDim2.new(0,20,0,84)
  bx.BackgroundColor3=Color3.fromRGB(30,30,46)
  bx.BackgroundTransparency=0.3
  bx.BorderSizePixel=0
  bx.Text=""
  bx.PlaceholderText="NX-XXXX-XXXX"
  bx.TextColor3=TM
  bx.Font=Enum.Font.Code
  bx.TextSize=15
  bx.Parent=f
  stroke(bx,AC,1,0.6)

  local st=Instance.new("TextLabel")
  st.BackgroundTransparency=1
  st.Text=""
  st.TextColor3=Color3.fromRGB(255,100,100)
  st.Font=Enum.Font.Gotham
  st.TextSize=12
  st.Size=UDim2.new(1,0,0,18)
  st.Position=UDim2.new(0,0,0,126)
  st.Parent=f

  local sm=Instance.new("TextButton")
  sm.Size=UDim2.new(1,-40,0,38)
  sm.Position=UDim2.new(0,20,0,158)
  sm.BackgroundColor3=AC
  sm.BackgroundTransparency=0.25
  sm.BorderSizePixel=0
  sm.Text="AUTHENTICATE"
  sm.TextColor3=Color3.fromRGB(255,255,255)
  sm.Font=Enum.Font.GothamBold
  sm.TextSize=14
  sm.Parent=f
  stroke(sm,AC,1,0.5)

  sm.MouseButton1Click:Connect(function()
    local k=bx.Text:gsub("%s+","")
    if #k<4 then
      st.TextColor3=Color3.fromRGB(255,100,100)
      st.Text="key too short"
      return
    end
    st.TextColor3=TD
    st.Text="checking..."
    local db,er=fetchDB()
    if not db then
      st.TextColor3=Color3.fromRGB(255,100,100)
      st.Text="db fail: "..tostring(er)
      return
    end
    local ok,en,rs=checkKey(k,db)
    if ok then
      Ses.key=k
      Ses.entry=en
      st.TextColor3=AC
      st.Text="accepted"
      task.wait(0.3)
      g:Destroy()
      buildUI()
    else
      st.TextColor3=Color3.fromRGB(255,100,100)
      st.Text="rejected: "..tostring(rs)
    end
  end)
end

-- LOOPS
RS.RenderStepped:Connect(function()
  if not Ses.key then return end
  pcall(updESP)
  pcall(updFly)
end)
RS.Heartbeat:Connect(function()
  if not Ses.key then return end
  pcall(aura)
  if S.IK then
    pcall(function()
      local c=LP.Character
      local hr=c and c:FindFirstChild("HumanoidRootPart")
      if hr then
        for _,z in ipairs(zombies()) do
          local zh=z:FindFirstChild("HumanoidRootPart")
          if zh and (zh.Position-hr.Position).Magnitude<50 then
            pcall(function() kill(z) end)
          end
        end
      end
    end)
  end
end)

gate()
