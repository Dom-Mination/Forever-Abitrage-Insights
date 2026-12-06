local addon, widgets, timers, notices = {}, {}, {}, {}
local function noop() end
local now, bagCount = 100000, 10
StaticPopupDialogs = {}
CANCEL = "Cancel"
local popup, popupText
function StaticPopup_Show(key, message, _, data) popup, popupText = {key=key,data=data}, message end
function StaticPopup_Hide() popup = nil end
Enum={ItemCommodityStatus={Item=1,Commodity=2}}
local posts, receipts = 0, {}
local tradeKind=2
local methods = {}
function methods:SetText(v)
    self.text = v
    if rawget(self, "OnTextChanged") then self:OnTextChanged() end
end
function methods:GetText() return rawget(self, "text") or "" end
function methods:GetName() return rawget(self, "name") end
function methods:SetWidth(value) self.width=value end
function methods:GetWidth() return rawget(self,"width") or (self==UIParent and 1700 or 980) end
function methods:GetScale() return rawget(self,"scale") or 1 end
function methods:GetEffectiveScale() return self:GetScale() end
function methods:SetScale(value) self.scale=value end
function methods:GetHeight() return self==UIParent and 1050 or 600 end
function methods:GetStringHeight() return 20 end
function methods:SetID(id) self.id = id end
function methods:GetID() return self.id end
function methods:SetEnabled(v) self.enabled = v end
function methods:SetShown(v)
    assert(type(v)=="boolean")
    if rawget(self,"shown")==v then return end
    self.shown=v
    local f=rawget(self,v and "OnShow" or "OnHide")
    if f then f(self) end
end
function methods:IsShown() return rawget(self,"shown") end
function methods:IsVisible()
    local parent = rawget(self,"parent")
    return rawget(self,"shown") ~= false and (not parent or parent:IsVisible())
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:SetScript(k,v) self[k]=v end
function methods:HookScript(k,v)
    local original = rawget(self,k)
    self[k] = function(...) if original then original(...) end; v(...) end
end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:Click(mouse) if rawget(self,"OnClick") then return self:OnClick(mouse) end end
local mt={__index=function(_,k)
    if k=="TitleText" or k=="title" then return nil end
    return methods[k] or noop
end}
function CreateFrame(kind,name,parent,template)
    local w=setmetatable({kind=kind,name=name,parent=parent,template=template,events={}},mt)
    widgets[#widgets+1]=w
    return w
end
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
UIParent=CreateFrame("Frame","UIParent")
AuctionHouseFrame=CreateFrame("Frame","AuctionHouseFrame")
AuctionHouseFrame:Show()
AuctionHouseFrame.SetDisplayMode=function(s,m) s.mode=m end
AuctionHouseFrame.SetTitle=function(s,t) s.titleText=t end
AuctionHouseFrame.Tabs={CreateFrame("Button"),CreateFrame("Button"),CreateFrame("Button")}
PanelTemplates_TabResize,PanelTemplates_SetNumTabs=noop,noop
PanelTemplates_SetTab=function(s,i) s.selected=i end
PanelTemplates_DeselectTab=function(s) s.selected=false end
PanelTemplates_SelectTab=function(s) s.selected=true end
function hooksecurefunc(w,key,after)
    local prior=w[key]
    w[key]=function(self,...) prior(self,...); after(self,...) end
end
function strtrim(s) return s:match("^%s*(.-)%s*$") end
function GetRealmName() return "Test realm" end
function GetLocale() return "enUS" end
function UnitGUID() return "Player" end
function GetMoney() return 250000 end
function GetBuildInfo() return "1.60.1","71139" end
function time() return math.floor(now) end
date=os.date
SlashCmdList, UISpecialFrames, tinsert={}, {}, table.insert
DEFAULT_CHAT_FRAME={AddMessage=function(_,text) notices[#notices+1]=text end}
C_Timer={After=function(delay,f) timers[#timers+1]={at=now+delay,callback=f} end}
local function advance(seconds)
    local target=now+seconds
    while true do
        local index
        for i,t in ipairs(timers) do
            if t.at<=target and (not index or t.at<timers[index].at) then index=i end
        end
        if not index then break end
        local t=table.remove(timers,index)
        now=t.at
        t.callback()
    end
    now=target
end
local function event(name,...)
    for _,w in ipairs(widgets) do if w.events[name] then w:OnEvent(name,...) end end
end
local buyouts={ 200, 280, 280, 280, 1000 }
local searches, submitted, lastLink, browseResults = 0, "", nil, {}
local ready = true
AuctionHouseFrame.SearchBar = {
    SetSearchText=function(_, name) submitted=name end,
    StartSearch=function() searches=searches+1 end,
}
AuctionHouseFrame.Tabs[1]:SetScript("OnClick",function() AuctionHouseFrame:SetDisplayMode({"Buy"}) end)
function SetItemRef(payload) lastLink=payload end
local requests, fail = 0, false
C_AuctionHouse={
    ReplicateItems=function() requests=requests+1; if fail then return false end end,
    GetNumReplicateItems=function() return #buyouts end,
    GetReplicateItemInfo=function(i)
        local id=i==4 and 2840 or 2770
        return id==2840 and "Copper Bar" or "Copper Ore",nil,10,nil,nil,nil,nil,nil,nil,buyouts[i+1],nil,nil,nil,nil,nil,nil,id
    end,
    IsSellItemValid=function() return true end,
    GetItemCommodityStatus=function() return tradeKind end,
    CalculateCommodityDeposit=function(_,duration,units) return duration*units end,
    CalculateItemDeposit=function(_,duration,units) return duration*units end,
    GetAvailablePostCount=function() return bagCount end,
    PostCommodity=function(_,d,q,p) posts=posts+1; receipts[#receipts+1]={d,q,p}; return false end,
    PostItem=function(_,d,q,bid,p) assert(bid==nil); posts=posts+1; receipts[#receipts+1]={d,q,p}; return false end,
    IsThrottledMessageSystemReady=function() return ready end,
    GetBrowseResults=function() return browseResults end,
    GetReplicateItemLink=function(index)
        return index==4 and "|Hitem:2840|h[Copper Bar]|h" or "|Hitem:2770|h[Copper Ore]|h"
    end,
}
C_Container={
    GetContainerNumSlots=function(bag) return bag==0 and 1 or 0 end,
    GetContainerItemInfo=function() return {itemID=2770,hyperlink="|Hitem:2770|h[Copper Ore]|h",stackCount=bagCount} end,
}
ItemLocation={CreateFromBagAndSlot=function() return {IsValid=function() return true end} end}
for name in io.lines("ForeverArbitrageInsights.toc") do
    if name:match("%.lua$") then assert(loadfile(name))("ForeverArbitrageInsights",addon) end
end
local function named(name)
    for _,w in ipairs(widgets) do if rawget(w,"name")==name then return w end end
end
local function someText(value)
    for _,w in ipairs(widgets) do if rawget(w,"text")==value then return true end end
end
local function clickText(value)
    for _,w in ipairs(widgets) do
        if (w.kind=="Button" or w.kind=="CheckButton") and w:IsVisible() and rawget(w,"enabled")~=false and rawget(w,"text")==value and rawget(w,"OnClick") then w:Click(); return end
    end
    error("Missing button: "..value)
end

event("AUCTION_HOUSE_SHOW")
advance(1)
assert(requests==1 and #notices==1 and notices[1]:match("Scan started%.$"))
local requested=math.floor(now)
event("REPLICATE_ITEM_LIST_UPDATE")
advance(0)
assert(addon.GetSnapshot().accepted==5 and notices[2]:match("Scan completed%.$"))
addon.StartScan()
event("AUCTION_HOUSE_CLOSED")
event("AUCTION_HOUSE_SHOW")
advance(1)
assert(requests==1 and #notices==2)
advance(897)
addon.StartScan()
assert(requests==1)
advance(2)
event("AUCTION_HOUSE_CLOSED")
fail=true
event("AUCTION_HOUSE_SHOW")
advance(1)
assert(requests==2 and #notices==4 and notices[4]:match("Scan errored"))
assert(select(2,addon.ScanStatus()))
assert(addon.GetSnapshot().accepted==5)
assert(addon.ScanHistory()[1].timestamp<=requested)

for index=1,5 do
    local tab=named("ForeverArbitrageInsightsAuctionTab"..index)
    assert(tab)
    tab:Click()
    assert(tab.selected)
    if index == 2 then
        clickText("Market / qty")
        clickText("Market / qty")
    end
    advance(0)
end
local originalSlots, originalBagItem = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
local copies = {10, 1, 1}
local nextItemCount
C_Container.GetContainerNumSlots=function(bag) return bag==0 and (nextItemCount and 4 or 3) or 0 end
C_Container.GetContainerItemInfo=function(bag,slot)
    if bag==0 and slot==4 and nextItemCount then
        return {itemID=2840,hyperlink="|Hitem:2840|h[Tin Bar]|h",stackCount=nextItemCount}
    end
    if bag==0 and copies[slot] then
        return {itemID=2770,hyperlink="|Hitem:2770|h[Copper Ore]|h",stackCount=copies[slot]}
    end
end
event("BAG_UPDATE_DELAYED")
assert(someText("12 units / 3 stacks"))
local oldInfo, oldTooltip = GetItemInfo, GameTooltip
GetItemInfo=function() return "Copper Ore",nil,nil,nil,nil,nil,nil,nil,nil,nil,4 end
local tooltipValues={}
GameTooltip={SetOwner=noop, SetHyperlink=noop, Show=noop, AddLine=noop,
    AddDoubleLine=function(_,caption,value) tooltipValues[caption]=value end}
event("GET_ITEM_INFO_RECEIVED",2770)
assert(someText("Post 10: 1s 90c net  •  +1s 50c vs vendor"))
for _,w in ipairs(widgets) do
    if w.kind=="Button" and rawget(w,"item") and w:IsVisible() then w:OnEnter(); break end
end
assert(tooltipValues["Vendor proceeds"]=="40c" and tooltipValues["AH proceeds after cut"]=="1s 90c")
assert(tooltipValues["Deposit"]=="20c" and tooltipValues["Break-even chance"]=="11.8%")
assert(someText("Auction it"))
GetItemInfo=function() return "Copper Ore",nil,nil,nil,nil,nil,nil,nil,nil,nil,19 end
event("GET_ITEM_INFO_RECEIVED",2770)
assert(someText("Vendor it"))
GetItemInfo, GameTooltip = oldInfo, oldTooltip

for _,w in ipairs(widgets) do
    if w.kind=="Button" and rawget(w,"item") and w:IsVisible() then w:Click(); break end
end
copies[1]=9
clickText("Post for 8 hr")
assert(posts==0)
copies[1]=10
clickText("24 hr")
clickText("Post for 24 hr")
assert(posts==1 and receipts[1][1]==3 and receipts[1][2]==10 and receipts[1][3]==20)
assert(addon.Database().sellDuration==3)
event("AUCTION_HOUSE_AUCTION_CREATED",10)
assert(someText("Auction posted.") and posts==1)
copies[1]=nil
event("BAG_UPDATE_DELAYED")
tradeKind=1
clickText("Post for 24 hr")
assert(posts==2 and receipts[2][2]==1 and receipts[2][3]==20)
copies[2]=nil
event("BAG_UPDATE_DELAYED")
event("AUCTION_HOUSE_AUCTION_CREATED",1)
clickText("Post for 24 hr")
assert(posts==3 and receipts[3][2]==1 and receipts[3][1]==3)
copies[3]=nil
event("AUCTION_HOUSE_AUCTION_CREATED",1)
copies[1]=8
event("BAG_UPDATE_DELAYED")
for _,w in ipairs(widgets) do
    if w.kind=="Button" and rawget(w,"item") and w:IsVisible() then w:Click(); break end
end
local batchSize
for _,w in ipairs(widgets) do
    if w.kind=="EditBox" and w:IsVisible() and w:GetText()=="8" then batchSize=w; break end
end
assert(batchSize)
batchSize:SetText("3")
clickText("Post for 24 hr")
assert(posts==4 and receipts[4][2]==3)
event("AUCTION_MULTISELL_UPDATE",3,3)
copies[1]=5
event("BAG_UPDATE_DELAYED")
assert(batchSize:GetText()=="3" and posts==4)
clickText("Post for 24 hr")
assert(posts==5 and receipts[5][2]==3)
copies[1]=2
event("BAG_UPDATE_DELAYED")
event("AUCTION_MULTISELL_UPDATE",3,3)
assert(batchSize:GetText()=="2" and posts==5)
nextItemCount=4
event("BAG_UPDATE_DELAYED")
clickText("Post for 24 hr")
copies[1]=nil
event("BAG_UPDATE_DELAYED")
event("AUCTION_MULTISELL_UPDATE",2,2)
assert(batchSize:GetText()=="4" and posts==6)
clickText("Post for 24 hr")
assert(posts==7 and receipts[7][2]==4 and receipts[7][3]==100)
event("AUCTION_MULTISELL_UPDATE",4,4)
C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo = originalSlots, originalBagItem
assert(addon.OpenMarketItem(2770))
assert(someText("Copper Ore") and someText("40 units  •  4 listings"))
clickText("Watch item")
assert(addon.IsWatched(2770))
assert(someText("Asking price spread") and someText("Lowest ask per unit"))
local band=addon.RecentAsks(2770,7)[1].spread
assert(band and band.high>=band.q3 and band.q3>=band.median and band.median>=band.q1)
clickText("Depth")
assert(someText("Cumulative buyout depth by asking tier"))
clickText("Supply")
assert(someText("Observed buyout supply"))
clickText("7 days")
assert(someText("30 days"))
clickText("Watchlist")
assert(someText("1–1 of 1"))

local window
SlashCmdList.FOREVERARBITRAGEINSIGHTS()
window=named("ForeverArbitrageInsightsWindow")
assert(window and window.shown and #window.Tabs==6 and window.selected==6)
assert(addon.Database().welcomeGuideShown)
SlashCmdList.FOREVERARBITRAGEINSIGHTS()
SlashCmdList.FOREVERARBITRAGEINSIGHTS()
assert(window.shown and window.selected==5)
window.Tabs[2]:Click()
assert(someText("Bag sum · Sell as-is") and someText("Sell at AH"))
clickText("Full plan")
assert(someText("1. Sell at AH ×10"))
clickText("Done")
assert(someText("Undo"))
event("BAG_UPDATE_DELAYED")
assert(someText("Bags changed. This checklist is held steady. Refresh bags to replan."))
clickText("Back to comparisons")

window.Tabs[4]:Click()
assert(someText("Auto-scan on AH open: On"))
clickText("Auto-scan on AH open: On")
clickText("Apply")
assert(addon.Assumptions().autoScan==false)
assert(math.abs(AuctionHouseFrame:GetScale()-1.15)<0.0001)
clickText("Largest")
clickText("Apply")
assert(AuctionHouseFrame:GetScale()==1.30 and addon.Assumptions().auctionScale==130)
local screenWidth=UIParent.GetWidth
UIParent.GetWidth=function() return 1100 end
UIParent:OnSizeChanged()
assert(math.abs(AuctionHouseFrame:GetScale()-1068/1220)<0.0001)
UIParent.GetWidth=screenWidth
UIParent:OnSizeChanged()
assert(AuctionHouseFrame:GetScale()==1.30)
window.Tabs[1]:Click()
assert(addon.EstimateListingDeposit(2770, nil, 2, 10) == 20)
assert(addon.EstimateListingDeposit(2840, nil, 2, 10) == nil)
assert(someText("Modeled profit  0c"))
assert(someText("Cash break-even: 0 of 1 units (0.0%)"))
assert(someText("Cash after sales  •  Teal: break-even  •  Gold: your scenario"))
clickText("Chart: Cash recovery")
assert(someText("Profit by target sale price"))
clickText("Chart: Sale price")
assert(someText("Profit by acquisition cost"))
clickText("Chart: Buy cost")
assert(someText("Total modeled profit including unsold inventory"))
local snap = addon.GetSnapshot()
local q = addon.CraftingQuotes(snap, {quantity=10,commission=5,exactQuantity=true}, {
    {id=2657,name="Smelt Copper",inputs={[2770]=1},output=2840,yield=1},
},math.huge)[1]
assert(q.evidence.lowPrice==1000 and q.purchases[1].plan[1].price==200)
addon.AnalyzeQuote(q)
assert(someText("Deposit unknown. Enter the fee to include it in the totals.  •  Unsold stock is valued at your input."))

local selectedResult
local fullBrowse = false
C_AuctionHouse.HasFullBrowseResults = function() return fullBrowse end
AuctionHouseFrame.SelectBrowseResult = function(_, result) selectedResult = result end
clickText("Open in WoW Market")
assert(submitted == "Copper Bar" and not window.shown)
browseResults = { {itemKey={itemID=2840},minPrice=100} }
event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
assert(not selectedResult)
fullBrowse = true
event("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
assert(selectedResult.itemKey.itemID == 2840)
clickText("Back to Calculator")
selectedResult = nil
clickText("Open in WoW Market")
browseResults = { {itemKey={itemID=2840},minPrice=100}, {itemKey={itemID=2840},minPrice=199} }
event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
assert(not selectedResult)
clickText("Back to Calculator")
searches = 0
clickText("How this adds up")
assert(someText("Gross sales") and someText("Scenario math"))
clickText("Output link")
assert(lastLink=="item:2840")
clickText("Back to results")
clickText("Shopping list")
assert(someText("1 components  •  2s 00c quoted cost  •  10 output units"))
clickText("Item link")
assert(lastLink=="item:2770")
clickText("Mark checked")
assert(someText("Checked"))
clickText("Search live AH")
assert(searches==1 and submitted=="Copper Ore" and not window.shown)
browseResults = {{itemKey={itemID=2840},minPrice=1},{itemKey={itemID=2770},minPrice=23}}
event("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
assert(addon.LiveBrowseEvidence(2770).minimum==23 and addon.LiveBrowseEvidence(2840).minimum==100)
clickText("Back to Calculator")
assert(window.shown and window.selected==1 and someText("Checked"))
ready=false
clickText("Search live AH")
assert(searches==1 and submitted=="Copper Ore")
clickText("Back to Calculator")
ready=true
clickText("Save to Trade History")
local archived=addon.Database().tradePlans[1]
assert(archived.quote.evidence.lowPrice==1000 and archived.quote.purchases[1].id==2770)
window.Tabs[3]:Click()
clickText("Review")
clickText("Open in Calculator")
assert(someText("Smelt Copper  /  Copper Bar"))

local scenario={quantity=10,purchase=103,sale=152,commission=5,deposit=8,sellThrough=80,unsoldValue=100}
local outcome=addon.SimulateSale(scenario)
assert(addon.SaveTradePlan({name="Test ore",quantity=10,output=2770},152,outcome,scenario))
local plan=addon.Database().tradePlans[1]
window.Tabs[3]:Click()
assert(someText("Test ore"))
clickText("Review")
clickText("Open in Calculator")
assert(window.selected==1 and someText("Test ore"))
assert(addon.RecordTradePurchase(plan,10,1001))
assert(addon.RecordTradeEvent(plan,3,420))
assert(addon.RecordTradeEvent(plan,nil,25))
assert(not addon.RecordTradeEvent(plan,8,1000))
local remainder,basis,realized,lost=addon.TradeBalance(plan.trade)
assert(remainder==7 and basis==701 and realized==95 and lost==25)
assert(addon.RecordTradeEvent(plan,7,800))
remainder,basis,realized=addon.TradeBalance(plan.trade)
assert(remainder==0 and basis==0 and realized==194)
window.Tabs[3]:Click()
clickText("Performance chart")
assert(someText("Realized profit over time"))
event("AUCTION_HOUSE_CLOSED")
advance(902)
event("AUCTION_HOUSE_SHOW")
advance(1)
assert(requests==2)
-- Exercise the bag recommendation and receipt through the actual controls.
addon.KnownRecipes = function() return {{name="Smelt Copper",output=2840,yield=1,inputs={[2770]=1}}} end
addon.FlipPriceHistory = function()
    return {{[2840]={0,30,low=100}}, {[2840]={0,20,low=100}}}
end
addon.ShowBagPlay()
clickText("Track this play")
local plays = addon.Database().bagPlays.Player
local play = plays[1]
assert(play.quantity > 1 and addon.BagSaleThreshold(play) <= play.quantity)
assert(not addon.LogBagSale(play, play.quantity+1, 1000))
-- Locate inputs by their shared receipt panel instead of depending on other open tabs.
local recordButton
for _,w in ipairs(widgets) do if w:GetText()=="Record net proceeds" then recordButton=w end end
local fields = {}
for _,w in ipairs(widgets) do if w.kind=="EditBox" and w.parent==recordButton.parent then fields[#fields+1]=w end end
assert(#fields==4)
fields[1]:SetText("2")
fields[3]:SetText("2")
clickText("Record net proceeds")
assert(addon.TradeBalance(play.trade)==play.quantity-2 and #play.trade.events==1)
clickText("Undo last sale")
assert(addon.TradeBalance(play.trade)==play.quantity and #play.trade.events==0)
fields[1]:SetText("2")
fields[3]:SetText("2")
clickText("Record net proceeds")
clickText("Finish tracking batch")
addon.FlipPriceHistory = function() return {} end
addon.RefreshBagPlay()
assert(someText("Make 2 × Copper Bar"))
clickText("Track this play")
assert(plays[1].quantity==2 and plays[2]==play and play.closed)
clickText("Older")
assert(someText("Finished  •  Original full-batch advantage: "..addon.FormatCopper(play.gain)))
Minimap=CreateFrame("Frame",nil,UIParent)
Minimap.GetFrameLevel=function() return 1 end
Minimap.GetCenter=function() return 100,100 end
GetCursorPosition=function() return 100,150 end
event("PLAYER_LOGIN")
local minimapButton=named("ForeverArbitrageInsightsMinimapButton")
assert(minimapButton)
addon.HideTools()
minimapButton:Click()
assert(window.shown and window.selected==5)
minimapButton:Click()
assert(not window.shown)
minimapButton:OnDragStart()
minimapButton:OnUpdate()
minimapButton:OnDragStop()
assert(math.abs(addon.Database().minimapAngle-math.pi/2)<0.001 and not rawget(minimapButton,"OnUpdate"))
-- A client interruption must not strand a pending request or advance the list.
local probe=CreateFrame("Frame",nil,UIParent)
probe:Show()
local message, confirmed
local send, busy=addon.CreateSaleSubmitter(probe, {}, function()
    return {commodity=true,units=1}
end, function(text) message=text end, noop, function() confirmed=true end)
local originalPost=C_AuctionHouse.PostCommodity
C_AuctionHouse.PostCommodity=function() error("simulated interrupted client call") end
assert(not pcall(send) and busy())
advance(21)
assert(not busy() and message:find("No confirmation",1,true) and not confirmed)
local attempts=0
C_AuctionHouse.PostCommodity=function()
    attempts=attempts+1
    event("ADDON_ACTION_FORBIDDEN","ForeverArbitrageInsights","C_AuctionHouse.PostCommodity()")
end
send()
assert(message:find("WoW blocked",1,true) and not confirmed)
send()
advance(21)
assert(attempts==1 and message:find("WoW blocked",1,true))
C_AuctionHouse.PostCommodity=originalPost
assert(addon.OpenMarketItem(2770))
clickText("Liquidity")
clickText("Track price")
local watch=addon.LiquidityWatch(2770)
assert(watch.price==20 and watch.points[1].at==10 and watch.points[1].below==0)
clickText("Sold 1 at 20c")
assert(someText("You logged 1 sold at 20c"))
clickText("Undo sale")
assert(#watch.sales==0)
local n, intervals, drops, units=addon.LiquidityResult({price=100,points={
    {price=100,time=1,at=3},{price=100,time=2,at=1},{price=100,time=3,at=0},
    {price=100,time=4,at=4},{price=90,time=5,at=4},{price=100,time=6,at=1}
}},1)
assert(n==5 and intervals==2 and drops==2 and units==3)
-- Gear with two suffixes must quote and post at the matching suffix price.
local function gearLink(suffix)
    return "|Hitem:7001:0:0:0:0:0:"..suffix..":0|h[Test Helm]|h"
end
C_Item={GetItemInfoInstant=function() return 7001,nil,nil,nil,nil,4,1 end}
C_AuctionHouse.GetNumReplicateItems=function() return 2 end
C_AuctionHouse.GetReplicateItemInfo=function(i)
    return "Test Helm",nil,1,nil,nil,nil,nil,nil,nil,i==0 and 50 or 250,nil,nil,nil,nil,nil,nil,7001
end
C_AuctionHouse.GetReplicateItemLink=function(i) return gearLink(i+1) end
fail=false
advance(901)
addon.StartScan()
event("REPLICATE_ITEM_LIST_UPDATE")
advance(0)
local gear=assert(addon.GetSnapshot().items[7001])
assert(gear.variantLows[addon.AuctionVariantKey(gearLink(2))]==250)
local heldSuffix=2
C_Container.GetContainerItemInfo=function()
    return {itemID=7001,hyperlink=gearLink(heldSuffix),stackCount=1}
end
tradeKind=1
named("ForeverArbitrageInsightsAuctionTab5"):Click()
local before=posts
clickText("Post for 24 hr")
assert(posts==before+1 and receipts[posts][2]==1 and receipts[posts][3]==250)
event("AUCTION_HOUSE_AUCTION_CREATED",1)
heldSuffix=3
event("BAG_UPDATE_DELAYED")
for _, w in ipairs(widgets) do
    if rawget(w,"item") and w:IsVisible() and w.item.id==7001 then w:Click(); break end
end
assert(someText("Estimated buyout  •  No matching scan price"))
local post
for _,w in ipairs(widgets) do
    if w:IsVisible() and w:GetText()=="Post for 24 hr" then post=w; break end
end
assert(post and post.enabled)
post:Click()
assert(receipts[posts][3]==50)
event("AUCTION_HOUSE_AUCTION_CREATED",1)
C_Container.GetContainerItemInfo=function()
    return {itemID=9999,hyperlink="|Hitem:9999|h[Unknown Helm]|h",quality=3,stackCount=1}
end
C_Item.GetItemInfo=function() return nil end
event("BAG_UPDATE_DELAYED")
for _, w in ipairs(widgets) do
    if rawget(w,"item") and w:IsVisible() and w.item.id==9999 then w:Click(); break end
end
assert(post.enabled)
post:Click()
assert(receipts[posts][3]==400)
-- A lone cheap helm with two matching listings above it gets an optional higher ask.
event("AUCTION_HOUSE_AUCTION_CREATED",1)
gear.variantAsks[addon.AuctionVariantKey(gearLink(2))]={[250]=1,[350]=2}
heldSuffix=2
C_Container.GetContainerItemInfo=function()
    return {itemID=7001,hyperlink=gearLink(2),stackCount=1}
end
event("BAG_UPDATE_DELAYED")
for _,w in ipairs(widgets) do
    if rawget(w,"item") and w:IsVisible() and w.item.id==7001 then w:Click(); break end
end
clickText("Use higher")
post:Click()
assert(receipts[posts][3]==350)
assert(AuctionHouseFrame:GetWidth()==1220)
named("ForeverArbitrageInsightsAuctionTab6"):Click()
advance(0)
assert(someText("Show: AH to vendor"))
clickText("Show: AH to vendor")
assert(someText("Show: Vendor to AH"))
-- Buy discounted stacks from the vendor queue. Ignore owned, break-even and already bought IDs.
local reviews={}
AuctionHouseFrame.StartItemBuyout=function(_,id,price) reviews[#reviews+1]={id,price} end
local openBuyer=addon.BuildVendorBuyer(CreateFrame("Frame",nil,UIParent))
local api=C_AuctionHouse
api.MakeItemKey=function(id) return {itemID=id} end
api.SendSearchQuery=noop
api.GetNumItemSearchResults=function() return 4 end
local offers={{auctionID=1,quantity=2,buyoutAmount=18},{auctionID=2,quantity=1,buyoutAmount=8},
    {auctionID=3,quantity=1,buyoutAmount=10},{auctionID=4,quantity=1,buyoutAmount=1,containsOwnerItem=true}}
api.GetItemSearchResultInfo=function(_,i) return offers[i] end
local paid={}
api.PlaceBid=function() error("Vendor guide must use WoW’s buyout control") end
api.StartCommoditiesPurchase=api.PlaceBid
api.ConfirmCommoditiesPurchase=api.PlaceBid
addon.Assumptions().quantity=10
local plan={output=7002,outputName="Test",sale=10}
local itemFrame={IsVisible=function() return true end,itemKey={itemID=7002},ItemList={}}
AuctionHouseFrame.ItemBuyFrame=itemFrame
itemFrame.ItemList.SetSelectedEntryByCondition=function(_,predicate)
    for _,offer in ipairs(offers) do if predicate(offer) then paid[#paid+1]=offer.auctionID end end
end
openBuyer(plan)
event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=7002})
advance(0)
AuctionHouseFrame:StartItemBuyout(2,8)
event("ITEM_PURCHASED",7002)
assert(paid[1]==2 and paid[2]==1)
AuctionHouseFrame:StartItemBuyout(1,18)
event("ITEM_PURCHASED",7002)
assert(someText("No eligible loaded stacks. Refresh in Buy to check again."))
plan.nonStackable=true
offers[1].quantity,offers[1].buyoutAmount=1,9
openBuyer(plan)
event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=7002})
advance(0)
clickText("Review singles")
assert(#reviews==3 and reviews[3][1]==2 and reviews[3][2]==8)
advance(2)
assert(#reviews==3)
event("ITEM_PURCHASED",7002)
advance(0)
assert(#reviews==4 and reviews[4][1]==1 and reviews[4][2]==9)
event("ITEM_PURCHASED",7002)
advance(0)
advance(2)
assert(#reviews==4 and someText("Lowest buyout 10c · vendor pays 10c"))
local split=addon.AskSpread({{size=1,buyout=8,listings=1},{size=1,buyout=20,listings=1}},2)
assert(split.median==14)
itemFrame.IsVisible=function() return false end
api.GetNumCommoditySearchResults=function() return 2 end
api.GetCommoditySearchResultInfo=function(_,i) return {quantity=2,unitPrice=i+6} end
local prepared
AuctionHouseFrame.CommoditiesBuyFrame={GetItemID=function() return 7002 end,
    IsVisible=function() return true end, BuyDisplay={SetQuantitySelected=function(_,n) prepared=n end}}
openBuyer(plan)
event("COMMODITY_SEARCH_RESULTS_UPDATED",7002)
advance(0)
assert(prepared==4)
event("ADDON_ACTION_BLOCKED","ForeverArbitrageInsights","TestAction")
advance(16)
assert(someText("WoW blocked TestAction. Continue in the Buy tab."))
-- Two one-item purchases in one review run become one open lot at the actual cost.
local lot=addon.Database().tradePlans[1]
assert(lot.route=="vendor" and lot.itemID==7002 and lot.trade.quantity==2 and lot.trade.cost==17)
local buybackCount=0
GetNumBuybackItems=function() return buybackCount end
GetBuybackItemInfo=function() return "Test",nil,20,2 end
GetBuybackItemLink=function() return "|Hitem:7002|h[Test]|h" end
-- A second open lot of the same item makes automatic attribution ambiguous.
event("MERCHANT_SHOW")
buybackCount=1
event("MERCHANT_UPDATE")
event("MERCHANT_CLOSED")
assert(not lot.vendorReceipt)
assert(addon.RecordTradeEvent(lot,2,20))
lot.review="Success"
local summary=addon.LastTradeOutcome(7002,true)
assert(summary:find("2/2 sold",1,true) and summary:find("3c realized",1,true) and summary:find("Success",1,true))
SlashCmdList.FOREVERARBITRAGEINSIGHTS("guide")
assert(window:IsShown() and window.selected==6)
assert(someText("Your first session"))
local guideScroll
for _,widget in ipairs(widgets) do
    if widget.kind=="ScrollFrame" and widget:IsVisible() then guideScroll=widget; break end
end
assert(guideScroll)
local scrollOffset=0
guideScroll.GetVerticalScrollRange=function() return 100 end
guideScroll.GetVerticalScroll=function() return scrollOffset end
guideScroll.SetVerticalScroll=function(_,offset) scrollOffset=offset end
guideScroll:OnMouseWheel(-1)
assert(scrollOffset==52)
clickText("Review trades")
assert(someText("Review your trades") and scrollOffset==0)
-- A stopped unanswered scan can retry immediately, without losing the last snapshot.
advance(901)
local previousSnapshot=addon.GetSnapshot()
local previousRequests=requests
addon.StartScan()
assert(addon.ScanInProgress() and requests==previousRequests+1)
advance(10)
addon.CancelScan()
assert(select(2,addon.ScanStatus()) and addon.GetSnapshot()==previousSnapshot)
event("REPLICATE_ITEM_LIST_UPDATE")
assert(addon.GetSnapshot()==previousSnapshot)
addon.StartScan()
assert(addon.ScanInProgress() and requests==previousRequests+2)
advance(35)
assert(addon.ScanInProgress())
event("REPLICATE_ITEM_LIST_UPDATE")
advance(0)
assert(addon.GetSnapshot()~=previousSnapshot and not select(2,addon.ScanStatus()))
-- Direct singles mode crosses result pages and buys only after native receipts.
itemFrame.IsVisible=function() return true end
AuctionHouseFrame.CommoditiesBuyFrame.IsVisible=function() return false end
addon.Assumptions().quantity=100
local pageRequests, loaded=0,50
offers={}
for id=1,100 do offers[id]={auctionID=id,quantity=1,buyoutAmount=50} end
api.GetNumItemSearchResults=function() return loaded end
api.HasFullItemSearchResults=function() return loaded==100 end
api.RequestMoreItemSearchResults=function() pageRequests=pageRequests+1; return false end
plan.sale=100
local initialReviews=#reviews
openBuyer({output=7002,outputName="Stackable",sale=100},true)
event("ITEM_SEARCH_RESULTS_UPDATED",{itemID=7002})
advance(0)
assert(#reviews==initialReviews)
-- Cached native results can be ready without an initial update event.
offers[1].quantity=nil
itemFrame.ItemList.SetSelectedEntryByCondition=nil
openBuyer(plan,true)
advance(0)
for id=1,100 do
    if id==51 then
        assert(pageRequests==1 and #reviews==initialReviews+50)
        loaded=100
        event("ITEM_SEARCH_RESULTS_ADDED",{itemID=7002})
        advance(0)
    end
    assert(reviews[initialReviews+id][1]==id and #reviews==initialReviews+id)
    event("ITEM_PURCHASED",7002)
    advance(0)
end
assert(someText("Trading limit reached."))
local bulk=addon.Database().tradePlans[1].trade
assert(bulk.quantity==100 and bulk.cost==5000)
-- The native detail screen opens before its query receives rows. Only the
-- exact response key exposes this batch, even after the initial wait expires.
local clickedKey = {itemID=7002}
api.GetNumItemSearchResults=function(key) return key==clickedKey and 1 or 0 end
api.GetItemSearchResultInfo=function(key)
    assert(key==clickedKey)
    return {auctionID=801,quantity=0,buyoutAmount=50}
end
local detailVisible=false
itemFrame.IsVisible=function() return detailVisible end
api.GetItemKeyInfo=function() return {isCommodity=false} end
AuctionHouseFrame.SelectBrowseResult=function(_,result)
    assert(result.itemKey.itemID==7002)
    itemFrame.itemKey=result.itemKey
    detailVisible=true
end
local searchesBeforeDirect=searches
local beforeDelayed = #reviews
openBuyer(plan,true)
assert(detailVisible and searches==searchesBeforeDirect)
advance(8)
assert(#reviews==beforeDelayed)
event("ITEM_SEARCH_RESULTS_UPDATED",clickedKey)
advance(0)
assert(#reviews==beforeDelayed+1 and reviews[#reviews][1]==801)

-- Screenshot regression: the visible counts are copies at the price, not units bought per click.
offers={{auctionID=901,quantity=1,buyoutAmount=1075},{auctionID=902,quantity=58,buyoutAmount=750},
    {auctionID=903,quantity=26,buyoutAmount=749},{auctionID=904,quantity=14,buyoutAmount=745},
    {auctionID=905,quantity=9,buyoutAmount=744}}
api.GetNumItemSearchResults=function() return #offers end
api.GetItemSearchResultInfo=function(_,i) return offers[i] end
plan.sale=750
local beforeGroup=#reviews
openBuyer(plan,true)
advance(0)
assert(#reviews==beforeGroup+1 and reviews[#reviews][1]==905 and reviews[#reviews][2]==744)
event("ITEM_PURCHASED",7002)
advance(0)
assert(#reviews==beforeGroup+1)
local groupTrade=addon.Database().tradePlans[1].trade
assert(groupTrade.quantity==1 and groupTrade.cost==744)
offers[5]={auctionID=906,quantity=8,buyoutAmount=744}
event("ITEM_SEARCH_RESULTS_UPDATED",itemFrame.itemKey)
advance(0)
assert(#reviews==beforeGroup+2 and reviews[#reviews][1]==906)
print("Simulated AH, calculator, portfolio, bag recommendations, partial receipts and personal-sale sizing passed.")
