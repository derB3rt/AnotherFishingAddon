local ADDON, ns = ...
local E = {}; ns.Economy = E
local session = {}
local function valid(n, allowZero)
  if issecretvalue and issecretvalue(n) then return false end
  return type(n)=='number' and n==n and n<math.huge and (n>0 or (allowZero and n==0))
end
local function vendor(id)
  local fn=GetItemInfo or (C_Item and C_Item.GetItemInfo)
  if not fn then return nil end
  local ok,price=pcall(function() return select(11,fn(tonumber(id))) end)
  if ok and valid(price,true) then return price end
end
local function auction(id)
  local api=Auctionator and Auctionator.API and Auctionator.API.v1
  if not api or type(api.GetAuctionPriceByItemID)~='function' then return nil end
  local ok,price=pcall(api.GetAuctionPriceByItemID,ADDON,tonumber(id))
  if ok and valid(price,false) then return price end
end
function E.Reset() session={} end
function E.Add(items)
  for id,v in pairs(items) do
    local row=session[id] or {id=id,quantity=0}; row.quantity=row.quantity+v.quantity; session[id]=row
  end
end
function E.Value(items)
  local r={units=0,vendor=0,auction=0,vendorUnits=0,auctionUnits=0}
  for k,v in pairs(items) do
    local id=v.id or k; local q=v.quantity or 0
    r.units=r.units+q
    local p=vendor(id); if p~=nil then r.vendor=r.vendor+p*q; r.vendorUnits=r.vendorUnits+q end
    p=auction(id); if p~=nil then r.auction=r.auction+p*q; r.auctionUnits=r.auctionUnits+q end
  end
  return r
end
function E.Session() return E.Value(session) end
function E.Money(n)
  if n==nil then return '–' end
  local c=math.max(0,math.floor(n+.5)); local g=math.floor(c/10000); local s=math.floor(c/100)%100; local rem=c%100
  if g>=10000 then return string.format('%.1fk g',c/10000000) end
  if g>0 then return string.format('%d.%02d g',g,s) end
  if s>0 then return string.format('%d s %02d c',s,rem) end
  return string.format('%d c',rem)
end
function E.Display(r,source,multiplier)
  local count=r[source..'Units']; if count==0 then return r.units==0 and E.Money(0) or '–' end
  return (count<r.units and '~' or '')..E.Money(r[source]*(multiplier or 1))
end
function E.Coverage(r,source)
  return string.format('%d/%d',r[source..'Units'],r.units)
end
