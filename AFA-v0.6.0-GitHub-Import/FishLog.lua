local _, ns = ...
local log = {}; ns.FishLog = log
local db, frame, selected, page = nil, nil, nil, 1
local PAGE = 10
local gold={.89,.77,.49}; local grey={.66,.68,.70}; local white={.97,.98,.98}
local function zoneName()
  local name=GetRealZoneText and GetRealZoneText()
  if not name or name=="" then name=GetZoneText and GetZoneText() end
  return name and name~="" and name or "Unknown zone"
end
local function root()
  db.fishLog=db.fishLog or {zones={},skipped=0}
  return db.fishLog
end
function log.Init(saved) db=saved; root() end
local function blocked(v) return issecretvalue and issecretvalue(v) end
local function snapshot()
  if not GetLootSlotLink or not GetLootSlotInfo then return nil end
  local items={}
  for slot=1,GetNumLootItems() do
    local kind=GetLootSlotType and GetLootSlotType(slot)
    local link=GetLootSlotLink(slot)
    if blocked(link) or blocked(kind) then return nil end
    local id=type(link)=="string" and link:match("item:(%d+)")
    if id then
      local icon,name,quantity=GetLootSlotInfo(slot)
      if blocked(icon) or blocked(name) or blocked(quantity) or type(quantity)~="number" or quantity<1 then return nil end
      local v=items[id] or {name=name or ("Item "..id),icon=icon,quantity=0}
      v.quantity=v.quantity+quantity; items[id]=v
    elseif kind==nil or kind==1 then
      -- An unresolved item slot would bias the sample. Exclude the whole catch.
      return nil
    end
  end
  return items
end
function log.Record()
  if not db then return end
  local data=root(); local ok,items=pcall(snapshot)
  if not ok or not items then data.skipped=(data.skipped or 0)+1
  else
    local name=zoneName(); local z=data.zones[name] or {samples=0,items={}}
    data.zones[name]=z; z.samples=z.samples+1
    ns.Economy.Add(items)
    for id,item in pairs(items) do
      local v=z.items[id] or {name=item.name,icon=item.icon,quantity=0,hits=0}
      v.name=item.name; v.icon=item.icon or v.icon; v.quantity=v.quantity+item.quantity; v.hits=v.hits+1; z.items[id]=v
    end
  end
  if frame and frame:IsShown() then log.Refresh() end
end
local function zones()
  local list={}; for name in pairs(root().zones) do list[#list+1]=name end
  local current=zoneName(); if not root().zones[current] then list[#list+1]=current end
  table.sort(list); table.insert(list,1,false); return list
end
local function aggregate(zone)
  local total,items=0,{}
  for name,z in pairs(root().zones) do
    if not zone or name==zone then
      total=total+z.samples
      for id,v in pairs(z.items) do
        local item=items[id] or {id=id,name=v.name,icon=v.icon,hits=0,quantity=0}
        item.hits=item.hits+v.hits; item.quantity=item.quantity+v.quantity; items[id]=item
      end
    end
  end
  local result={}; for _,v in pairs(items) do result[#result+1]=v end
  table.sort(result,function(a,b) if a.hits~=b.hits then return a.hits>b.hits end; if a.name~=b.name then return a.name<b.name end; return a.id<b.id end)
  return total,result
end
local function label(parent,size,x,y,color,value,width)
  local t=parent:CreateFontString(nil,"OVERLAY"); t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,""); t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); t:SetTextColor(unpack(color)); t:SetText(value or "")
  if width then t:SetWidth(width); t:SetJustifyH("LEFT"); t:SetWordWrap(false) end
  return t
end
local function button(parent,title,w,x,y,fn)
  local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate"); b:SetSize(w,22); b:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); b:SetText(title); b:SetScript("OnClick",fn); return b
end
local zoneText, currentText, sampleText, pageText, hintText, rows, prevZone, nextZone, prevPage, nextPage
local valueText, averageText, coverageText
local function stepZone(delta)
  local list=zones(); local idx=1
  for i,v in ipairs(list) do if v==selected then idx=i; break end end
  idx=math.max(1,math.min(#list,idx+delta)); selected=list[idx]; page=1; log.Refresh()
end
function log.Refresh()
  if not frame or not db then return end
  local total,items=aggregate(selected); local pages=math.max(1,math.ceil(#items/PAGE)); page=math.max(1,math.min(pages,page))
  currentText:SetText("Current zone: "..zoneName())
  zoneText:SetText(selected or "All zones")
  sampleText:SetText(string.format("%d recorded catches  |  %d unique items",total,#items))
  hintText:SetText((total<100 and "Small sample: rates are uncertain. " or "Observed rates, not official loot odds. ").."Skipped overall: "..(root().skipped or 0))
  pageText:SetText(string.format("Page %d / %d",page,pages))
  local E=ns.Economy; local v=E.Value(items)
  valueText:SetText("Vendor: "..E.Display(v,"vendor").."  |  AH estimate: "..E.Display(v,"auction"))
  averageText:SetText("Value / catch: Vendor "..(total>0 and E.Display(v,"vendor",1/total) or "–").."  |  AH "..(total>0 and E.Display(v,"auction",1/total) or "–"))
  coverageText:SetText("Priced units: Vendor "..E.Coverage(v,"vendor").." | AH "..E.Coverage(v,"auction").." (Auctionator)")
  prevPage:SetEnabled(page>1); nextPage:SetEnabled(page<pages)
  local list=zones(); local idx=1; for i,v in ipairs(list) do if v==selected then idx=i; break end end
  prevZone:SetEnabled(idx>1); nextZone:SetEnabled(idx<#list)
  for i,r in ipairs(rows) do
    local v=items[(page-1)*PAGE+i]
    if v then
      r.icon:SetTexture(v.icon or 134400); r.name:SetText(v.name); r.qty:SetText(tostring(v.quantity)); r.hits:SetText(tostring(v.hits)); r.rate:SetText(string.format("%.1f%%",100*v.hits/total)); r:Show()
    else r:Hide() end
  end
end
local function build()
  frame=CreateFrame("Frame",nil,UIParent); frame:SetSize(500,522); frame:SetPoint("CENTER"); frame:SetFrameStrata("DIALOG"); frame:SetClampedToScreen(true); frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton"); frame:SetScript("OnDragStart",frame.StartMoving); frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
  local bg=frame:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetTexture("Interface\\AddOns\\AnotherFishingAddon\\Assets\\Panel.tga")
  label(frame,18,16,-14,gold,"FISH LOG")
  button(frame,"Close",62,422,-12,function() frame:Hide() end)
  currentText=label(frame,11,16,-42,grey,"",468)
  prevZone=button(frame,"<",28,16,-66,function() stepZone(-1) end)
  nextZone=button(frame,">",28,456,-66,function() stepZone(1) end)
  zoneText=label(frame,15,51,-69,white,"",398); zoneText:SetJustifyH("CENTER")
  sampleText=label(frame,12,16,-99,grey,"",468)
  label(frame,11,16,-126,grey,"Item",242); label(frame,11,270,-126,grey,"Qty",58); label(frame,11,334,-126,grey,"Catches",74); label(frame,11,413,-126,grey,"Drop rate",75)
  rows={}
  for i=1,PAGE do
    local r=CreateFrame("Frame",nil,frame); r:SetSize(468,23); r:SetPoint("TOPLEFT",frame,"TOPLEFT",16,-146-(i-1)*24)
    if i%2==1 then local bg=r:CreateTexture(nil,"BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.15,.17,.19,.85) end
    r.icon=r:CreateTexture(nil,"ARTWORK"); r.icon:SetSize(17,17); r.icon:SetPoint("LEFT",r,"LEFT",3,0)
    r.name=label(r,12,25,-5,white,"",222); r.qty=label(r,12,254,-5,white,"",58); r.hits=label(r,12,318,-5,white,"",70); r.rate=label(r,12,397,-5,gold,"",70)
    rows[i]=r
  end
  prevPage=button(frame,"<",28,16,-390,function() page=page-1; log.Refresh() end)
  nextPage=button(frame,">",28,456,-390,function() page=page+1; log.Refresh() end)
  pageText=label(frame,12,52,-395,grey,"",396); pageText:SetJustifyH("CENTER")
  hintText=label(frame,10,16,-424,grey,"",468)
  valueText=label(frame,12,16,-448,gold,"",468)
  averageText=label(frame,11,16,-468,white,"",468)
  coverageText=label(frame,10,16,-489,grey,"",468)
  label(frame,10,16,-505,grey,"Current cached prices; ~ partial total; not sales or profit.",468)
  local elapsed=0; frame:SetScript("OnUpdate",function(_,dt) elapsed=elapsed+dt; if elapsed>=1 then elapsed=0; log.Refresh() end end)
  frame:Hide()
end
function log.Toggle()
  if not db then return end
  if not frame then build() end
  if frame:IsShown() then frame:Hide(); return end
  selected=zoneName(); page=1; frame:Show(); log.Refresh()
end
