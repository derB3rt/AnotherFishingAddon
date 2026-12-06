local ADDON, ns = ...
local f = CreateFrame("Frame")
local keys = CreateFrame("Frame")
local toggleOwner = CreateFrame("Frame")
local active, pending, db = false, false, nil
local prefs -- account-wide preferences only; character data remains in db
local expectedPole
local _,_,_,interface = GetBuildInfo()
local retail = interface >= 100000
local supported = retail or (interface >= 16000 and interface < 17000)
local function toggleKey() return prefs and prefs.toggleKey or "F8" end
local function fishKey() return prefs and prefs.fishKey or "MOUSEWHEELDOWN" end
local function keyText(key)
  if key=="MOUSEWHEELDOWN" then return "Wheel down" end
  if key=="MOUSEWHEELUP" then return "Wheel up" end
  if key=="SPACE" then return "Space" end
  return key
end
local fishingSpell, boundAction
local refreshFishingBinding, openConfig
local lureAttempted, lureMissing, lureCandidate, lureAttemptAt = false, false, nil, nil
local settings = {autoLootDefault="1", SoftTargetInteract="3", SoftTargetInteractRange="30", SoftTargetInteractArc="2", Sound_EnableSFX="1", Sound_EnableMusic="0", Sound_EnableAmbience="0"}
local function msg(s) print("|cff59c8bdAnother Fishing Addon:|r "..s) end
local function apiCall(fn, ...) if not fn then return false end; return pcall(fn, ...) end
local function inv(slot) return GetInventoryItemLink("player",slot) end
local function itemKey(link) return link and (link:match("|H(item:[^|]+)|h") or link) end
local function same(a,b) return itemKey(a)==itemKey(b) end
local function pole(link)
  if not link then return false end
  local fn = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not fn then return false end
  local _,_,_,_,_,class,subclass=fn(link)
  return class==2 and subclass==20
end
local function bestPole()
  local best, score
  if not C_Container then return nil end
  local maxBag = NUM_BAG_SLOTS or 4
  for bag=0,maxBag do
    for slot=1,C_Container.GetContainerNumSlots(bag) do
      local info=C_Container.GetContainerItemInfo(bag,slot)
      local link=info and info.hyperlink
      if link and not info.isLocked and pole(link) then
        local fn=C_Item and C_Item.GetItemInfo or GetItemInfo
        local name,_,quality,level,minLevel=fn(link)
        if name and (minLevel or 0)<=UnitLevel("player") then
          if db.preferred and info.itemID==db.preferred then return link end
          local rank=(level or 0)*10+(quality or 0)
          if not score or rank>score then best,score=link,rank end
        end
      end
    end
  end
  return best
end
local function spellName()
  for _,id in ipairs(retail and {131474,7620} or {7620,131474,131476}) do
    local name
    if C_Spell and C_Spell.GetSpellName then name=C_Spell.GetSpellName(id)
    elseif GetSpellInfo then name=GetSpellInfo(id) end
    if name then return name end
  end
end
-- Forever lure catalogue: bonus, minimum unbuffed Fishing skill, item ID, name.
-- Ordered by bonus, then longer duration for ties. Never consume an unknown item.
local lures = {
  {100,100,6533,"Aquadynamic Fish Attractor"},
  {75,100,6532,"Bright Baubles"}, {75,100,7307,"Flesh Eating Worm"},
  {60,50,291005,"Camper's Lure"},
  {50,50,6530,"Nightcrawlers"}, {50,50,6811,"Aquadynamic Fish Lens"},
  {25,0,6529,"Shiny Bauble"}, {25,0,268880,'"Secret" Bait'},
}
local function fishingSkill()
  -- The Forever client exposes the traditional skill list. Use base rank, not bonuses.
  if GetNumSkillLines and GetSkillLineInfo then
    local name=spellName() or "Fishing"
    for i=1,GetNumSkillLines() do
      local skill,header,_,rank=GetSkillLineInfo(i)
      if not header and (skill==name or skill=="Fishing") then return tonumber(rank) or 0 end
    end
  end
  if GetProfessions and GetProfessionInfo then
    local _,_,_,fish=GetProfessions()
    if fish then local _,_,rank=GetProfessionInfo(fish); return tonumber(rank) or 0 end
  end
  return 0 -- Unknown skill: only use no-requirement lures.
end
local function bestLure()
  if retail or not C_Container then return nil end
  local rank=fishingSkill()
  local available={}
  local cooldown=C_Container.GetContainerItemCooldown or GetContainerItemCooldown
  for bag=0,(NUM_BAG_SLOTS or 4) do
    for slot=1,C_Container.GetContainerNumSlots(bag) do
      local info=C_Container.GetContainerItemInfo(bag,slot)
      if info and info.itemID and not info.isLocked then
        local ready=true
        if cooldown then
          local start,duration,enabled=cooldown(bag,slot)
          ready=enabled~=0 and enabled~=false and (not start or start==0 or not duration or duration==0 or start+duration<=GetTime())
        end
        if ready then available[info.itemID]=true end
      end
    end
  end
  for _,lure in ipairs(lures) do
    if rank>=lure[2] and available[lure[3]] then return lure end
  end
end
local function hasLure()
  if retail or not GetWeaponEnchantInfo or not pole(inv(16)) then return nil end
  local has=GetWeaponEnchantInfo()
  return has and true or false
end
local function setVar(k,v)
  local fn=C_CVar and C_CVar.SetCVar or SetCVar
  return apiCall(fn,k,v)
end
local function getVar(k)
  local fn=C_CVar and C_CVar.GetCVar or GetCVar
  local ok,value=apiCall(fn,k)
  if ok then return value end
end
local function restoreSettings()
  if not db or not db.settings then return end
  local failed={}
  for k,v in pairs(db.settings) do
    if not setVar(k,v) then failed[k]=v end
  end
  db.settings=next(failed) and failed or nil
end
local function applySettings()
  db.settings={}
  for k,v in pairs(settings) do
    local old=getVar(k)
    if old~=nil then db.settings[k]=old; setVar(k,v) end
  end
end
local function equip(link,slot)
  if not link or same(inv(slot),link) then return true end
  if InCombatLockdown() then return false end
  if GetCursorInfo and GetCursorInfo() then return false end
  local fn=C_Item and C_Item.EquipItemByName or EquipItemByName
  local ok=apiCall(fn,link,slot)
  return ok
end
local function clearKeys()
  if InCombatLockdown() then return false end
  return apiCall(ClearOverrideBindings,keys)
end
-- Display only: no game actions or bindings are triggered by the HUD.
local sessionStart, catchCount, lootSeen = nil, 0, false
local asset = "Interface\\AddOns\\AnotherFishingAddon\\Assets\\"
local hud=CreateFrame("Frame",nil,UIParent)
hud:SetSize(370,230); hud:SetPoint("TOP",UIParent,"TOP",0,-120)
hud:SetClampedToScreen(true); hud:SetMovable(true); hud:EnableMouse(true)
hud:RegisterForDrag("LeftButton")
hud:SetScript("OnDragStart",function(self) self:StartMoving() end)
hud:SetScript("OnDragStop",function(self)
  self:StopMovingOrSizing()
  local x,y=self:GetCenter(); local px,py=UIParent:GetCenter()
  if x and y and px and py then
    local dx,dy=x-px,y-py
    self:ClearAllPoints(); self:SetPoint("CENTER",UIParent,"CENTER",dx,dy)
    if prefs then prefs.hudPosition={x=dx,y=dy} end
  end
end)
local gold={.89,.77,.49}; local grey={.66,.68,.70}; local white={.97,.98,.98}
local function tex(parent,name,w,h,x,y,layer)
  local t=parent:CreateTexture(nil,layer or "ARTWORK")
  t:SetTexture(asset..name..".tga"); t:SetSize(w,h); t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); return t
end
local function label(parent,size,x,y,color,content)
  local t=parent:CreateFontString(nil,"OVERLAY")
  t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"")
  t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetTextColor(unpack(color)); t:SetText(content or ""); return t
end
local hudBackground=tex(hud,"Panel",370,230,0,0,"BACKGROUND")
local fish=tex(hud,"Fish",22,22,13,-13); fish:SetVertexColor(unpack(gold))
label(hud,13,42,-17,gold,"ANOTHER FISHING ADDON")
local pill=tex(hud,"Pill",68,23,254,-12); pill:SetVertexColor(.06,.19,.13)
local badge=hud:CreateFontString(nil,"OVERLAY"); badge:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",12,""); badge:SetPoint("CENTER",pill,"CENTER"); badge:SetTextColor(.24,.83,.44)
local line=hud:CreateTexture(nil,"ARTWORK"); line:SetColorTexture(.22,.23,.24,1); line:SetSize(344,1); line:SetPoint("TOPLEFT",hud,"TOPLEFT",13,-47)
label(hud,12,13,-61,grey,"Catches")
label(hud,12,132,-61,grey,"Catches / h")
label(hud,12,252,-61,grey,"Lure")
local countText=label(hud,26,13,-82,white,"0")
local rateText=label(hud,26,132,-82,white,"–")
local lureText=label(hud,26,252,-82,white,"–")
local status=CreateFrame("Frame",nil,hud); status:SetSize(344,78); status:SetPoint("TOPLEFT",hud,"TOPLEFT",13,-119)
tex(status,"Status",344,78,0,0,"BACKGROUND")
local wave=tex(status,"Waves",24,24,160,-8); wave:SetVertexColor(.48,.72,.88)
local text=status:CreateFontString(nil,"OVERLAY"); text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",15,""); text:SetTextColor(unpack(white)); text:SetPoint("TOP",status,"TOP",0,-35); text:SetWidth(330); text:SetJustifyH("CENTER")
local sub=status:CreateFontString(nil,"OVERLAY"); sub:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",10,""); sub:SetTextColor(unpack(grey)); sub:SetPoint("TOP",text,"BOTTOM",0,-4); sub:SetWidth(328); sub:SetJustifyH("CENTER")
local fishFooter=label(hud,11,13,-209,grey,"Wheel down: Fish")
fishFooter:SetWidth(138); fishFooter:SetJustifyH("LEFT"); fishFooter:SetWordWrap(false)
local logButton=CreateFrame("Button",nil,hud)
logButton:SetSize(61,21); logButton:SetPoint("BOTTOM",hud,"BOTTOM",0,7)
local logBg=logButton:CreateTexture(nil,"BACKGROUND"); logBg:SetAllPoints(); logBg:SetColorTexture(.16,.18,.20,1)
local logLabel=logButton:CreateFontString(nil,"OVERLAY"); logLabel:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",11,""); logLabel:SetPoint("CENTER"); logLabel:SetTextColor(unpack(gold)); logLabel:SetText("Fish Log")
logButton:SetScript("OnEnter",function() logBg:SetColorTexture(.23,.25,.27,1) end)
logButton:SetScript("OnLeave",function() logBg:SetColorTexture(.16,.18,.20,1) end)
logButton:SetScript("OnClick",function() ns.FishLog.Toggle() end)
-- Compact settings button in the header, separate from the fishing controls.
local optionsButton=CreateFrame("Button",nil,hud)
optionsButton:SetSize(26,26); optionsButton:SetPoint("TOPRIGHT",hud,"TOPRIGHT",-12,-10)
local optionsIcon=optionsButton:CreateTexture(nil,"ARTWORK")
optionsIcon:SetTexture(asset.."Gear.tga"); optionsIcon:SetSize(20,20); optionsIcon:SetPoint("CENTER")
optionsIcon:SetVertexColor(unpack(grey))
optionsButton:SetScript("OnEnter",function(self)
  optionsIcon:SetVertexColor(unpack(gold))
  if GameTooltip then
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText("Options"); GameTooltip:Show()
  end
end)
optionsButton:SetScript("OnLeave",function(self)
  optionsIcon:SetVertexColor(unpack(grey))
  if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
optionsButton:SetScript("OnHide",function(self)
  optionsIcon:SetVertexColor(unpack(grey))
  if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end)
optionsButton:SetScript("OnClick",function() if openConfig then openConfig() end end)
local footer=hud:CreateFontString(nil,"OVERLAY"); footer:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",11,""); footer:SetTextColor(unpack(grey)); footer:SetPoint("TOPRIGHT",hud,"TOPRIGHT",-13,-209); footer:SetText("F8 Exit")
local economy=CreateFrame("Frame",nil,hud)
economy:SetSize(344,99); economy:SetPoint("TOPLEFT",hud,"TOPLEFT",13,-116)
local valueFields={}
local function econField(key,caption,x,y)
  label(economy,10,x,y,grey,caption)
  local v=label(economy,15,x,y-15,gold,"–"); v:SetWidth(110); v:SetJustifyH("LEFT"); v:SetWordWrap(false); valueFields[key]=v
end
econField("vendor","Vendor value",0,0); econField("auction","AH estimate",119,0); econField("time","Session",239,0)
econField("vendorRate","Vendor / h",0,-36); econField("auctionRate","AH / h",119,-36); econField("average","AH / catch",239,-36)
local coverage=label(economy,10,0,-77,grey,"Prices: Vendor 0/0 | AH 0/0")
local economyLast=-math.huge
local function layoutEconomy()
  local on=prefs and prefs.showEconomy~=false; local dy=on and 99 or 0
  hud:SetSize(370,230+dy); hudBackground:SetSize(370,230+dy)
  status:ClearAllPoints(); status:SetPoint("TOPLEFT",hud,"TOPLEFT",13,-119-dy)
  fishFooter:ClearAllPoints(); fishFooter:SetPoint("TOPLEFT",hud,"TOPLEFT",13,-209-dy)
  footer:ClearAllPoints(); footer:SetPoint("TOPRIGHT",hud,"TOPRIGHT",-13,-209-dy)
  if on then economy:Show() else economy:Hide() end
  economyLast=-math.huge
end
economy:Hide()
local function updateStats()
  countText:SetText(tostring(catchCount))
  local elapsed=sessionStart and (GetTime()-sessionStart) or 0
  rateText:SetText(elapsed>=60 and tostring(math.floor(catchCount*3600/elapsed+.5)) or "–")
  if prefs and prefs.showEconomy~=false and GetTime()-economyLast>=2 then
    economyLast=GetTime(); local E=ns.Economy; local v=E.Session()
    valueFields.vendor:SetText(E.Display(v,"vendor")); valueFields.auction:SetText(E.Display(v,"auction"))
    valueFields.time:SetText(string.format("%02d:%02d",math.floor(elapsed/60),math.floor(elapsed)%60))
    valueFields.vendorRate:SetText(elapsed>=60 and E.Display(v,"vendor",3600/elapsed) or "–")
    valueFields.auctionRate:SetText(elapsed>=60 and E.Display(v,"auction",3600/elapsed) or "–")
    valueFields.average:SetText(catchCount>0 and E.Display(v,"auction",1/catchCount) or "–")
    coverage:SetText("Priced units: V "..E.Coverage(v,"vendor").." | AH "..E.Coverage(v,"auction").." (~ partial)")
  end
  if active and not retail and GetWeaponEnchantInfo then
    local has,ms=GetWeaponEnchantInfo()
    lureText:SetTextColor(unpack(has and white or gold))
    if has and type(ms)=="number" and ms>0 then
      local seconds=math.ceil(ms/1000); lureText:SetText(string.format("%02d:%02d",math.floor(seconds/60),seconds%60))
    elseif has then lureText:SetText("?")
    else lureText:SetText("None") end
  else lureText:SetTextColor(unpack(grey)); lureText:SetText(retail and "N/A" or "–") end
end
local function recordCatch()
  if not active or lootSeen or not IsFishingLoot or not IsFishingLoot() then return end
  if not GetNumLootItems or GetNumLootItems()<1 then return end
  lootSeen=true; catchCount=catchCount+1
  ns.FishLog.Record(); economyLast=-math.huge; updateStats()
end
local elapsedUI=0
hud:SetScript("OnUpdate",function(_,dt)
  elapsedUI=elapsedUI+dt
  if elapsedUI>=.25 then
    elapsedUI=0; updateStats()
    -- Read only. Refresh bindings on enchant transitions, never execute a game action.
    if active and not retail then
      local has=hasLure()
      if has~=nil and has==lureMissing then refreshFishingBinding(true) end
      if lureAttemptAt and GetTime()-lureAttemptAt>=7 then
        lureAttemptAt=nil
        if hasLure()==false then msg("Lure not confirmed. Fishing remains available; toggle Auto-apply to retry.") end
        refreshFishingBinding(true)
      end
    end
  end
end)
hud:Hide()
local function show(title,detail)
  text:SetText(title); sub:SetText(detail or "")
  if active then badge:SetText("Active"); badge:SetTextColor(.24,.83,.44); pill:SetVertexColor(.06,.19,.13)
  elseif pending then badge:SetText("Switching"); badge:SetTextColor(unpack(gold)); pill:SetVertexColor(.25,.21,.11)
  else badge:SetText("Paused"); badge:SetTextColor(unpack(grey)); pill:SetVertexColor(.20,.22,.24) end
  fishFooter:SetText(keyText(fishKey())..": Cast / Reel in")
  footer:SetText(keyText(toggleKey())..(active and " Exit" or " Restore"))
  updateStats(); hud:Show()
end
local function stopMode()
  active=false; pending=false; expectedPole=nil
  fishingSpell=nil; boundAction=nil
  lureAttempted=false; lureMissing=false; lureCandidate=nil; lureAttemptAt=nil
  clearKeys(); restoreSettings(); hud:Hide()
end
-- Only change the binding. Casting and interaction always need a manual wheel input.
-- Secure button applies one lure only on the user's actual fishing-key press.
local lureButton=CreateFrame("Button","AnotherFishingAddonLure",UIParent,"SecureActionButtonTemplate")
lureButton:SetSize(1,1); lureButton:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",-10,-10)
lureButton:RegisterForClicks("AnyUp","AnyDown")
lureButton:SetAttribute("type","macro")
-- WoW can dispatch either down or up depending on ActionButtonUseKeyDown.
-- The secure template selects the applicable phase; debounce the post-click bookkeeping.
lureButton:HookScript("PostClick",function(_,_,down)
  local useDown=getVar("ActionButtonUseKeyDown")=="1"
  if down~=nil and down~=useDown then return end
  if not active or boundAction~="lure" then return end
  lureAttempted=true; lureAttemptAt=GetTime()
  C_Timer.After(0,function() if active then refreshFishingBinding(true) end end)
end)
refreshFishingBinding=function(force, nonfatal)
  if not active or not fishingSpell or InCombatLockdown() then return true end
  local channel=UnitChannelInfo("player")
  if issecretvalue and issecretvalue(channel) then return true end
  local has=hasLure()
  local missing=has==false
  if missing and not lureMissing then msg("No lure active. You can still fish.") end
  if has then lureAttempted=false; lureAttemptAt=nil end
  lureMissing=missing
  local action=channel==fishingSpell and "interact" or "cast"
  local candidate
  if action=="cast" and missing and prefs.autoLure and not lureAttempted then
    candidate=bestLure()
    if candidate then action="lure" end
  end
  local changed=action~=boundAction or (candidate and candidate~=lureCandidate)
  lureCandidate=candidate
  if changed then
    local ok,result
    if action=="interact" then
      ok,result=apiCall(SetOverrideBinding,keys,true,fishKey(),"INTERACTTARGET")
    elseif action=="lure" then
      -- No replacement popup: only offer this binding if there is no active enchant.
      local attrOK=apiCall(lureButton.SetAttribute,lureButton,"macrotext","/use item:"..candidate[3].."\n/use 16")
      if attrOK then ok,result=apiCall(SetOverrideBindingClick,keys,true,fishKey(),"AnotherFishingAddonLure","LeftButton") end
      if not ok or result==false then
        lureAttempted=true; action="cast"; lureCandidate=nil
        ok,result=apiCall(SetOverrideBindingSpell,keys,true,fishKey(),fishingSpell)
      end
    else
      ok,result=apiCall(SetOverrideBindingSpell,keys,true,fishKey(),fishingSpell)
    end
    if not ok or result==false then
      if nonfatal then return false end
      stopMode(); msg("Fishing binding failed. Use /afa to check bindings and restore equipment if needed.")
      return false
    end
    boundAction=action
  end
  if changed or force then
    if action=="interact" then
      show("Waiting for a bite …",keyText(fishKey()).." when you hear the splash"..(missing and " | No lure" or ""))
    elseif action=="lure" then
      show("No lure active",keyText(fishKey())..": "..candidate[4].." (+"..candidate[1]..")")
    elseif missing and lureAttemptAt then
      show("Lure application attempted","Wait for application; then "..keyText(fishKey()).." to cast")
    elseif missing then
      show("Ready to cast", "No lure active | "..keyText(fishKey()).." to fish")
    else
      show("Ready to cast",keyText(fishKey()))
    end
  end
  return true
end
local function activate()
  if not pending or InCombatLockdown() then return end
  if not retail and (not pole(inv(16)) or not same(expectedPole,inv(16))) then return end
  local spell=spellName()
  if not spell then stopMode(); msg("Fishing spell not found. Press the toggle key again to restore equipment."); return end
  pending=false
  applySettings()
  fishingSpell=spell; active=true
  lureAttempted=false; lureMissing=false; lureAttemptAt=nil
  sessionStart=GetTime(); catchCount=0; lootSeen=false; ns.Economy.Reset(); economyLast=-math.huge
  if refreshFishingBinding() then msg("Fishing mode active.") end
end
local function verifyRestore()
  if not db.snapshot then return end
  local s=db.snapshot
  if same(inv(16),s.main) and same(inv(17),s.off) then
    db.snapshot=nil; hud:Hide(); msg("Combat equipment restored.")
  else
    show("Equipment restore pending","Toggle key to retry; equip manually if needed")
    msg("Equipment not fully restored. Press the toggle key again or equip manually.")
  end
end
local function toggle()
  if not db then return end
  if not supported then msg("Unsupported client interface: "..tostring(interface)); return end
  if InCombatLockdown() then msg("Cannot switch modes in combat. Press the toggle key again after combat."); return end
  if retail then
    if active or pending then stopMode(); msg("Fishing mode ended."); return end
    if db.settings then restoreSettings(); if db.settings then msg("Previous settings could not be restored."); return end end
    if not spellName() then msg("Fishing spell not found. Learn Fishing first."); return end
    pending=true; activate(); return
  end
  if db.snapshot then
    stopMode()
    local s=db.snapshot
    if GetCursorInfo and GetCursorInfo() then msg("Please put down the item on your cursor first."); return end
    if not equip(s.main,16) then msg("Could not equip main hand.") end
    if s.off and not equip(s.off,17) then msg("Could not equip off hand.") end
    -- Verify only; never retry an equip action from a timer.
    C_Timer.After(0.65,verifyRestore)
    return
  end
  if db.settings then restoreSettings(); if db.settings then msg("Previous settings could not be fully restored."); return end end
  local main,off=inv(16),inv(17)
  if not main or pole(main) then msg("Equip your normal weapon first so it can be saved."); return end
  if not spellName() then msg("Fishing not found. Learn the Fishing skill first."); return end
  if GetCursorInfo and GetCursorInfo() then msg("Please clear your cursor first."); return end
  local rod=bestPole()
  if not rod then msg("No suitable fishing pole found in your bags. Retry once item data has loaded."); return end
  db.snapshot={main=main,off=off}
  expectedPole=rod; pending=true
  if not equip(rod,16) then stopMode(); msg("Could not equip fishing pole. Press the toggle key to restore weapons."); return end
  show("Equipping fishing pole","Waiting for equipment change")
  activate()
  C_Timer.After(1.5,function()
    if pending then activate() end
    if pending then stopMode(); msg("Fishing pole not confirmed. Press the toggle key to restore weapons.") end
  end)
end
local button=CreateFrame("Button","AnotherFishingAddonToggle",UIParent)
button:RegisterForClicks("AnyUp")
button:SetScript("OnClick",toggle)
local function bindToggle()
  if InCombatLockdown() or not supported then return false end
  local cleared,clearResult=apiCall(ClearOverrideBindings,toggleOwner)
  if not cleared or clearResult==false then return false end
  local ok,result=apiCall(SetOverrideBindingClick,toggleOwner,true,toggleKey(),"AnotherFishingAddonToggle","LeftButton")
  return ok and result~=false
end
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("LOOT_READY")
f:RegisterEvent("LOOT_OPENED")
f:RegisterEvent("LOOT_CLOSED")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START","player")
f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP","player")
f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_UPDATE","player")
f:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED","player")
f:RegisterUnitEvent("UNIT_SPELLCAST_FAILED","player")
f:SetScript("OnEvent",function(_,event,arg)
  if event=="ADDON_LOADED" and arg==ADDON then
    AnotherFishingAddonDB=AnotherFishingAddonDB or {}; db=AnotherFishingAddonDB
    ns.FishLog.Init(db)
    -- First character loaded after upgrading seeds the shared preferences. Do not move character data.
    if type(AnotherFishingAddonSettings)~="table" then
      AnotherFishingAddonSettings={}
      for _,k in ipairs({"toggleKey","fishKey","autoLure","showEconomy","hudPosition"}) do
        AnotherFishingAddonSettings[k]=db[k]
      end
    end
    prefs=AnotherFishingAddonSettings
    prefs.toggleKey=prefs.toggleKey or "F8"; prefs.fishKey=prefs.fishKey or "MOUSEWHEELDOWN"
    if prefs.autoLure==nil then prefs.autoLure=false end
    if prefs.showEconomy==nil then prefs.showEconomy=true end
    layoutEconomy()
    if prefs.toggleKey==prefs.fishKey then prefs.toggleKey="F8"; prefs.fishKey="MOUSEWHEELDOWN" end
  elseif event=="PLAYER_LOGIN" then
    restoreSettings(); bindToggle()
    if prefs.hudPosition then
      hud:ClearAllPoints(); hud:SetPoint("CENTER",UIParent,"CENTER",prefs.hudPosition.x,prefs.hudPosition.y)
    end
    if db.snapshot then show("Equipment restore pending","Toggle key: restore saved equipment") end
  elseif event=="PLAYER_EQUIPMENT_CHANGED" then
    if pending then activate()
    elseif active and not retail and not pole(inv(16)) then stopMode(); msg("Fishing pole unequipped. Press the toggle key to restore saved equipment.") end
  elseif event=="LOOT_READY" or event=="LOOT_OPENED" then
    recordCatch()
  elseif event=="LOOT_CLOSED" then
    lootSeen=false
  elseif event=="BAG_UPDATE_DELAYED" then
    if active and prefs.autoLure and not lureAttempted then refreshFishingBinding(true) end
  elseif event:match("^UNIT_SPELLCAST_") and arg=="player" then
    if active then
      local channel=UnitChannelInfo("player")
      if event=="UNIT_SPELLCAST_CHANNEL_START" and not (issecretvalue and issecretvalue(channel)) and channel==fishingSpell then lootSeen=false end
      refreshFishingBinding()
      -- Some clients update channel information after dispatching the event.
      -- This callback only refreshes a key binding, never triggers a game action.
      C_Timer.After(0,refreshFishingBinding)
    end
  elseif event=="PLAYER_REGEN_DISABLED" then
    if active or pending then
      stopMode(); msg(retail and "Combat: fishing mode ended." or "Combat: fishing mode ended. Restore weapons after combat.")
      if not retail then show("Combat – fishing paused",keyText(toggleKey()).." after combat") end
    end
  elseif event=="PLAYER_REGEN_ENABLED" then
    if not active and not pending then clearKeys(); restoreSettings() end
    bindToggle()
    if db.snapshot then show("Equipment restore pending","Toggle key: restore saved equipment") end
  elseif event=="PLAYER_LOGOUT" then
    restoreSettings()
  end
end)
-- Configuration: changes only while inactive, outside combat. No simulated input.
local config=CreateFrame("Frame",nil,UIParent)
config:SetSize(370,364); config:SetPoint("CENTER"); config:SetFrameStrata("DIALOG")
config:SetMovable(true); config:EnableMouse(true); config:SetClampedToScreen(true)
config:RegisterForDrag("LeftButton"); config:SetScript("OnDragStart",config.StartMoving); config:SetScript("OnDragStop",config.StopMovingOrSizing)
local configBackground=tex(config,"Panel",config:GetWidth(),config:GetHeight(),0,0,"BACKGROUND")
configBackground:ClearAllPoints(); configBackground:SetAllPoints(config)
label(config,16,14,-15,gold,"ANOTHER FISHING ADDON")
label(config,11,14,-40,grey,"KEY BINDINGS  /  "..(retail and "RETAIL (BETA)" or "FOREVER"))
local function smallButton(title,w,x,y,callback)
  local b=CreateFrame("Button",nil,config,"UIPanelButtonTemplate")
  b:SetSize(w,23); b:SetPoint("TOPLEFT",config,"TOPLEFT",x,y); b:SetText(title); b:SetScript("OnClick",callback); return b
end
local toggleInput,fishInput
local draftToggle,draftFish
local startCapture
local function bindingButton(x,y,which)
  local b=CreateFrame("Button",nil,config,"UIPanelButtonTemplate")
  b:SetSize(135,25); b:SetPoint("TOPLEFT",config,"TOPLEFT",x,y)
  b:SetScript("OnClick",function() startCapture(which) end)
  return b
end
label(config,12,14,-70,white,"Toggle Fishing Mode")
label(config,12,14,-104,white,"Cast / Reel in")
toggleInput=bindingButton(218,-64,"toggle"); fishInput=bindingButton(218,-98,"fish")
local info=label(config,10,14,-134,grey,"Click a binding, press a key, then Save.")
info:SetWidth(342); info:SetJustifyH("LEFT")
local bindingHint=label(config,10,14,-161,grey,"Settings shared across characters.")
bindingHint:SetWidth(342); bindingHint:SetJustifyH("LEFT")
local function normalize(value)
  local k=value:upper():gsub("^%s+",""):gsub("%s+$","")
  if k=="WHEEL DOWN" then k="MOUSEWHEELDOWN" elseif k=="WHEEL UP" then k="MOUSEWHEELUP" end
  local rest=k
  local used={}
  while true do
    local mod,nextKey=rest:match("^(%a+)%-(.+)$")
    if not mod or (mod~="SHIFT" and mod~="CTRL" and mod~="ALT") then break end
    if used[mod] then return nil end
    used[mod]=true; rest=nextKey
  end
  local known={SPACE=true,TAB=true,ENTER=true,BACKSPACE=true,INSERT=true,DELETE=true,HOME=true,END=true,PAGEUP=true,PAGEDOWN=true,UP=true,DOWN=true,LEFT=true,RIGHT=true,MOUSEWHEELDOWN=true,MOUSEWHEELUP=true}
  local fn=tonumber(rest:match("^F(%d+)$")); local mb=tonumber(rest:match("^BUTTON(%d+)$"))
  if not (known[rest] or rest:match("^[A-Z0-9]$") or (fn and fn>=1 and fn<=12) or (mb and mb>=3 and mb<=5)) then return nil end
  -- WoW canonical modifier order.
  return (used.ALT and "ALT-" or "")..(used.CTRL and "CTRL-" or "")..(used.SHIFT and "SHIFT-" or "")..rest
end
local function setDraft(t,k)
  draftToggle,draftFish=t,k
  toggleInput:SetText(keyText(t)); fishInput:SetText(keyText(k))
end
local function conflictHint(t,k)
  local conflicts={}
  if GetBindingAction then
    for _,pair in ipairs({{t,"Toggle"},{k,"Fishing"}}) do
      local ok,a=apiCall(GetBindingAction,pair[1],false)
      if ok and type(a)=="string" and a~="" then conflicts[#conflicts+1]=pair[2]..": "..pair[1].." already bound" end
    end
  end
  bindingHint:SetText(#conflicts>0 and table.concat(conflicts," | ") or "Settings shared across characters.")
  bindingHint:SetTextColor(unpack(#conflicts>0 and gold or grey))
end
local function applyBindings(t,k)
  -- Clear both AFA owners first, so swapped keys cannot leave an old override behind.
  local ok,result=clearKeys()
  if not ok or result==false then return false end
  prefs.toggleKey,prefs.fishKey=t,k
  if not bindToggle() then return false end
  if active then
    boundAction=nil
    if not refreshFishingBinding(true,true) then return false end
  end
  return true
end
local function saveBindings(t,k)
  if not prefs then return false,"Settings not loaded." end
  if InCombatLockdown() then return false,"Change bindings after combat." end
  if pending or (db.snapshot and not active) then return false,"Finish restoring equipment first." end
  t,k=normalize(t),normalize(k)
  if not t or not k then return false,"Invalid key. Choose a supported key." end
  if t==k then return false,"Toggle and fishing keys must be different." end
  local oldT,oldK=toggleKey(),fishKey()
  if (t~=oldT or k~=oldK) and not applyBindings(t,k) then
    prefs.toggleKey,prefs.fishKey=oldT,oldK
    if not applyBindings(oldT,oldK) then
      stopMode()
      return false,"Binding restore failed. Check equipment and reload out of combat."
    end
    return false,"Could not change bindings; previous keys restored."
  end
  setDraft(t,k); conflictHint(t,k)
  return true,"Settings saved. Fishing key restored on exit."
end
local function apply(t,k)
  local ok,reason=saveBindings(t,k)
  info:SetText(reason); info:SetTextColor(unpack(ok and {.24,.83,.44} or gold)); msg(reason)
end
local capture=CreateFrame("Frame",nil,config)
capture:SetAllPoints(config); capture:SetFrameLevel(config:GetFrameLevel()+20)
capture:EnableMouse(true); capture:EnableMouseWheel(true)
local shade=capture:CreateTexture(nil,"BACKGROUND"); shade:SetAllPoints(); shade:SetColorTexture(.06,.07,.08,.98)
local capTitle=capture:CreateFontString(nil,"OVERLAY","GameFontNormalLarge"); capTitle:SetPoint("CENTER",0,28); capTitle:SetText("Press a key ...")
local capHint=capture:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); capHint:SetPoint("CENTER",0,-4); capHint:SetText("Keyboard, mouse wheel or side button")
local capCancel=capture:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); capCancel:SetPoint("CENTER",0,-28); capCancel:SetText("Esc or left click to cancel")
local capturing,pressedKey,pressedChord
local function cancelCapture()
  capturing,pressedKey,pressedChord=nil,nil,nil
  capture:EnableKeyboard(false); capture:Hide()
end
local function withModifiers(k)
  return ((IsAltKeyDown and IsAltKeyDown()) and "ALT-" or "")..
    ((IsControlKeyDown and IsControlKeyDown()) and "CTRL-" or "")..
    ((IsShiftKeyDown and IsShiftKeyDown()) and "SHIFT-" or "")..k
end
local function finishCapture(k)
  if not capturing then return end
  if InCombatLockdown() then cancelCapture(); return end
  local key=normalize(k)
  if not key then capTitle:SetText("Unsupported key. Try again."); return end
  local which=capturing; cancelCapture()
  if which=="toggle" then setDraft(key,draftFish) else setDraft(draftToggle,key) end
  if draftToggle==draftFish then
    info:SetText("Choose different keys before saving."); info:SetTextColor(unpack(gold))
  else
    info:SetText("Press Save to apply your new bindings."); info:SetTextColor(unpack(grey))
  end
  conflictHint(draftToggle,draftFish)
end
startCapture=function(which)
  if InCombatLockdown() then msg("Change bindings after combat."); return end
  if not capture.SetPropagateKeyboardInput then msg("Key capture unavailable; use /afa key or /afa togglekey."); return end
  capturing=which; pressedKey,pressedChord=nil,nil; capTitle:SetText("Press a key ...")
  capture:SetPropagateKeyboardInput(false)
  capture:Show(); capture:EnableKeyboard(true)
end
capture:SetScript("OnKeyDown",function(_,key)
  if key=="ESCAPE" then pressedKey=key; pressedChord=nil; return end
  if key:match("SHIFT$") or key:match("CTRL$") or key:match("ALT$") then return end
  if not pressedKey then pressedKey=key; pressedChord=withModifiers(key) end
end)
capture:SetScript("OnKeyUp",function(_,key)
  if key~=pressedKey then return end
  local chord=pressedChord; pressedKey,pressedChord=nil,nil
  if key=="ESCAPE" then cancelCapture() elseif chord then finishCapture(chord) end
end)
capture:SetScript("OnMouseWheel",function(_,delta)
  if delta~=0 then finishCapture(withModifiers(delta>0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end
end)
capture:SetScript("OnMouseUp",function(_,key)
  if key=="LeftButton" then cancelCapture(); return end
  local k=key=="MiddleButton" and "BUTTON3" or key:upper()
  if k=="BUTTON4" or k=="BUTTON5" or k=="BUTTON3" then finishCapture(withModifiers(k)) end
end)
capture:RegisterEvent("PLAYER_REGEN_DISABLED")
capture:SetScript("OnEvent",cancelCapture)
config:HookScript("OnHide",cancelCapture)
capture:Hide()
smallButton("Save",74,282,-327,function() apply(draftToggle,draftFish) end)
smallButton("Defaults",80,14,-327,function()
  setDraft("F8","MOUSEWHEELDOWN"); conflictHint(draftToggle,draftFish)
  info:SetText("Defaults selected. Press Save to apply."); info:SetTextColor(unpack(grey))
end)
smallButton("Close",72,100,-327,function() config:Hide() end)
label(config,10,14,-187,grey,"Toggle reserved while loaded; fishing key only while active.")
local autoLureCheck=CreateFrame("CheckButton",nil,config,"UICheckButtonTemplate")
autoLureCheck:SetSize(24,24); autoLureCheck:SetPoint("TOPLEFT",config,"TOPLEFT",14,-209)
label(config,12,43,-215,white,"Auto-apply best lure")
label(config,10,14,-241,grey,"Uses your next fishing input; no lure required to fish.")
autoLureCheck:SetScript("OnClick",function(self)
  if not db then return end
  if InCombatLockdown() then self:SetChecked(prefs.autoLure); msg("Change lure settings after combat."); return end
  prefs.autoLure=self:GetChecked() and true or false
  lureAttempted=false; lureAttemptAt=nil
  if active then refreshFishingBinding(true) end
  msg(prefs.autoLure and "Auto-apply best lure enabled." or "Auto-apply best lure disabled.")
end)
local economyCheck=CreateFrame("CheckButton",nil,config,"UICheckButtonTemplate")
economyCheck:SetSize(24,24); economyCheck:SetPoint("TOPLEFT",config,"TOPLEFT",14,-261)
label(config,12,43,-267,white,"Show economy statistics")
label(config,10,14,-293,grey,"Vendor + cached Auctionator prices (optional).")
economyCheck:SetScript("OnClick",function(self)
  if not db then return end
  prefs.showEconomy=self:GetChecked() and true or false; layoutEconomy(); updateStats()
end)
config:Hide()
openConfig=function()
  if not db then return end
  if config:IsShown() then config:Hide(); return end
  setDraft(toggleKey(),fishKey()); autoLureCheck:SetChecked(prefs.autoLure); economyCheck:SetChecked(prefs.showEconomy)
  info:SetText("Click a binding, press a key, then Save."); info:SetTextColor(unpack(grey)); conflictHint(draftToggle,draftFish); config:Show()
end

SLASH_ANOTHERFISHINGADDON1="/afa"
SlashCmdList.ANOTHERFISHINGADDON=function(input)
  local cmd,arg=input:match("^(%S*)%s*(.-)%s*$")
  if cmd=="" or cmd=="settings" then openConfig()
  elseif cmd=="log" then ns.FishLog.Toggle()
  elseif cmd=="key" then local ok,reason=saveBindings(toggleKey(),arg); msg(reason)
  elseif cmd=="togglekey" then local ok,reason=saveBindings(arg,fishKey()); msg(reason)
  elseif cmd=="pole" then
    if arg=="auto" then db.preferred=nil; msg("Automatic fishing pole selection enabled.")
    elseif tonumber(arg) then db.preferred=tonumber(arg); msg("Preferred fishing pole: item ID "..arg)
    else msg("/afa pole ITEMID or /afa pole auto") end
  elseif cmd=="reset" then
    if InCombatLockdown() then msg("Not in combat."); return end
    stopMode(); db.snapshot=nil; msg("Equipment snapshot discarded. Check your weapons manually.")
  elseif cmd=="status" then
    msg("Fishing mode: "..(active and "on" or "off").." | Saved weapons: "..(db.snapshot and "available" or "none"))
  else
    msg("/afa settings | /afa log | /afa key F | /afa togglekey F8 | /afa status | /afa pole auto")
  end
end
