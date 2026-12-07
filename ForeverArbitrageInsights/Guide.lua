local _, addon = ...

local chapters = {
    { "Start here", "Your first session", [=[
## 1. Open the Auction House
Talk to an auctioneer in town. The Auction House is where players buy and sell items to each other. The addon adds its own tabs along the bottom. Throughout this guide, AH means Auction House.

## 2. Get prices
Open Scan and click Scan Auction House if a scan hasn't already started. A scan is a saved look at the listings currently for sale. Wait for it to finish before comparing prices. After a reply, the addon waits 15 minutes before another full scan. You can stop a request that still has no reply and try again.

## 3. Try looking up an item
Open Market Analysis and search for something you know, like Copper Ore. Select it on the left. You can see the cheapest price, the middle price, and how many units were for sale. Follow the Market charts topic to read the pictures.

## 4. Open your tools anywhere
Type /fai in chat or click the coin on your minimap. The Guide tab brings you here. You can also type /fai guide to open this guide directly.
]=] },
    { "Price words", "What the prices mean", [=[
## What sellers are asking
An ask is a seller's price. A buyout is what you pay to buy immediately. The lowest ask is the cheapest one the scan saw. The median is the middle price after sorting all listed units from cheap to expensive. A stack of 20 counts as 20 units.

## What you'll actually pay
A stack is a group of items sold together. If a stack of 20 is listed at 10 copper each, the whole stack costs 200 copper, or 2 silver. Investment means the total you must spend up front.

## What you could earn
Projected profit is an estimate based on the resale price and number sold. ROI means return on investment. If you spend 10 silver and earn 2 silver in profit, your ROI is 20%. Realized profit is what you've actually earned on the units already sold, after their share of the purchase cost and any recorded losses.

## What a scan can tell you
The list records sellers' prices. Items can disappear because someone bought them, the seller canceled, or time ran out. Your recorded sales show what you actually sold and for how much.
]=] },
    { "Market charts", "Read the market charts", [=[
## Start with the three numbers
Search for an item on the left. The top cards show the cheapest price per unit, the middle price per unit, and listed supply. Supply means how many units were offered for sale.

## Read one candle
Each candle in Asking price spread is a picture of one scan. Its thin line shows the cheapest and most expensive offers. The blue block shows where the middle half of the units were priced. The gold mark is the middle price. If one seller asks a fortune, the thin line can stretch upward while the blue block stays low.

## Read the line next to it
The line shows the cheapest offer at each scan. A single scan gives you one dot. Hover a dot or candle for its time and price. Use the range button to look back 24 hours, 7 days, or 30 days. Older scans may only have enough data for the line.

## Use the other views
Supply tracks how many units were listed over time. Depth shows how many units were offered at or below each price. Liquidity is about how readily an item sells. In Liquidity, set a price to track, then log your own sales. Watch item saves daily observations for up to 30 days. Removing the watch also removes that item's liquidity tracking.

Equipment charts may group gear with different stats under the same name. Check the exact item in WoW's Buy tab.
]=] },
    { "Sell to a shop", "Buy cheap and sell to a shop", [=[
## Run a fresh scan first
AH to vendor is the fastest-moving trade in the addon. Run a new full scan, then open Vendor Flips as soon as it finishes. A bargain can disappear in the time it takes to open the item's listings.

If the addon showed a deal but the live list no longer has a price below what the shopkeeper pays, someone may already have bought the cheap copies. The Scan tab shows what was available when it checked. Use the live buyout to decide whether the deal is still there, then move on if the bargain is gone.

## Start with AH to vendor
A vendor is an in-game shopkeeper. In Vendor Flips, AH to vendor means you buy from a player and sell to a shopkeeper. The addon's estimate uses the shopkeeper price reported by the game. If the item is unfamiliar, test one cheap purchase and make sure a shopkeeper pays the expected amount.

## Buy singles: go back and forth for each copy
1. On Vendor Flips, choose AH to vendor. Click Buy singles beside the item you want. If WoW shows search results, click the item name to open its auction listings.

2. In the listings, look for WoW's purchase confirmation. If you're still looking at the list and no confirmation is open, click Review singles in the Vendor flip bar at the top.

3. In WoW's confirmation, check the price and accept the buyout. That click buys ONE copy. For example, a row showing 9 beside 7s 44c means nine separate copies are available at that price.

4. For another copy, repeat: listings → Review singles if needed → confirm ONE purchase. If the next confirmation opens automatically, just check its price and confirm it. Stay on the item's Buy screen between purchases. To stop, cancel the open confirmation and close the Vendor flip bar.

## Buying a stack instead?
Click Buy stacks. Check both the quantity and the total price in WoW's Buy screen before confirming. Live prices can change after the scan.

## See what you actually made
Sell the items to a shopkeeper, then open Trade History in Insights Tools. Review what you paid and what the shopkeeper gave you. Vendor to AH is the reverse direction. You buy shop stock first, then need another player to buy it from you.
]=] },
    { "Buy low, sell higher", "Flipping on the Auction House", [=[
## Know who will buy it
Buying an item to resell on the Auction House is the highest-risk trade in the addon. You pay up front, and your gold stays tied up until someone buys. If the auction expires, you can lose the deposit too. A big gap between asking prices tells you what sellers want. Look for evidence that buyers will pay your price in the quantity you plan to sell.

Stick to items players have a reason to buy, such as crafting materials, potions, or novelty items with an audience. Skip obscure gray junk with no known use, even if the projected profit looks huge. If you're unsure how quickly something sells, test a small quantity before buying more.

## What a flip is
A flip means buying an item to sell it again at a higher price. Start by checking Investment and Sell qty, which tell you what you'd spend and how many items you'd need to sell. Hover a row for the item description. Details opens the calculation and shows the specific stacks in the shopping list.

## What an undercut is
An undercut is an offer below the other sellers' prices. To sell near the next higher price, you may need to buy all the cheaper units first. An expensive listing on its own tells you little about what a buyer will pay. The addon looks for recent recorded sales that cover the planned quantity at the price it uses.

## Read the other filters
Recovery bets assume the price will climb back toward an earlier level. Above unit limit shows larger opportunities that exceed your usual maximum item count. Check current prices before placing any purchase.
]=] },
    { "Crafting and bags", "Make something or sell what you have", [=[
## Load the recipes you know
Open each of your character's profession windows with the filters cleared. The Crafting tab can then compare what recipes cost to make with what their output might sell for. A reagent is a material used in a recipe.

## Compare your two choices
Bag Opportunities asks what you'd get if you sold your materials as they are, then compares that with using those materials in a recipe. Full plan shows what to buy, craft, and sell in order. A Supported label means the scans showed enough listed units disappearing more than once while the price held. That can include canceled or expired listings.

## Follow one batch
My Bag Play offers one batch, meaning one group of items to make and sell together. It shows what you still need and how much must sell to beat selling the materials as-is. Track this play saves that estimate. As you sell, record the units and the total gold you actually received.
]=] },
    { "Post items for sale", "Use the Selling tab", [=[
## Compare your two payouts
Select an item from your bags. Compare what a shopkeeper pays immediately with what you'd get if your auction sells. The AH cut is the share the Auction House keeps from a successful sale.

## Read the deposit and duration
Duration is how long the auction runs. A deposit is money paid when you post. It is normally returned after a sale and lost if the listing expires. Break-even chance tells you how often a listing at that price would have to sell to beat selling to a shopkeeper.

## Choose a price and post
Use the lowest scanned ask, type a different price, or choose Use higher when it is offered. Estimated buyout is a suggested starting price for items with no matching scan price. Use higher shows a higher price where other sellers are already listing. Choose a duration, click Post, and finish any confirmation WoW shows. After a successful post the addon prepares the next stack.
]=] },
    { "Calculator", "Work out the trade before spending", [=[
## Change the assumptions
Select Details on a deal or open Calculator in Insights Tools. Enter what you pay, what you hope to sell for, and what you think might sell. Sell-through means the share of the batch that sells. If you buy 20 and sell 10, that's 50% sell-through.

## See what it takes to recover your gold
The chart shows how many sales you need to recover what you paid. Try a lower resale price or fewer sales. Use How this adds up to inspect the math. If the deposit is missing, you can enter it using WoW's Sell preview.

## Use the shopping list
Shopping list shows which whole stacks to buy and which items can come from a shop. Search live AH opens the item's current listings. Save to Trade History keeps the estimate for later.
]=] },
    { "Review trades", "Review your trades", [=[
## Record what actually happened
Open Insights Tools and choose Trade History. A confirmed purchase through the vendor buyer can appear automatically. For other trades, save a Calculator estimate and enter the units you bought and the total amount you paid. Planned means you've saved the idea and still need to record a purchase.

## Record sales and costs
Click Review. Enter units sold and Net received, meaning the total gold you got after fees. Record lost deposits separately. If the addon can match a sale to a shopkeeper to a single open trade, it can offer the amount for you to confirm.

## Give the trade a verdict
Click the green check or red X directly on a trade row to rate it. Click the same mark again to clear it. When a merchant receipt matches, click Log on the row to record the displayed quantity and payout. Closed trades show their financial result automatically. A trade can make a little gold and still be a failure if it took too long. Show: Profitable filters for gold actually earned. Performance chart shows those results over time. Hover a new opportunity for an item to see your last matching trade.
]=] },
    { "Settings and help", "Set limits and fix common problems", [=[
## Start with a spend limit
In Insights Tools, open Settings. Spend limit controls how much gold a plan can use. Max flip units caps how many items a flip can buy. The same quantity field sets crafting batch size. Minimum profit and minimum ROI hide deals below the amounts or percentages you choose. Click Apply to save changes.

A resale discount lowers the price used for the estimate. Max share of nearby supply limits how large a flip can be compared with what other players are listing at similar prices.

## If something looks empty
Check Scan for a completed scan, clear your filters, or select a longer chart range. If the addon can't find a recipe, reopen the profession window with filters cleared. Visit a shopkeeper to collect prices for Vendor to AH. Soulbound items are tied to your character and cannot be auctioned.

## If WoW blocks a click
Check WoW's Buy screen, Auctions, bags, or mail before clicking again. Use WoW's own Buy or Sell controls if needed. Type /reload in chat to reload the interface after an update. Your saved scans and trade records live in WoW's separate addon save file.
]=] },
}

function addon.BuildGuide(page)
    local sidebar = addon.AuctionPanel(page, 18, 18, 228, 494, "Choose a topic")
    local reading = addon.AuctionPanel(page, 258, 18, 704, 494, "Guide")

    local title = reading:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", 20, -43)
    local scroll = CreateFrame("ScrollFrame", nil, reading, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -88)
    scroll:SetPoint("BOTTOMRIGHT", -37, 20)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(647, 386)
    scroll:SetScrollChild(content)
    local body = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    body:SetPoint("TOPLEFT")
    body:SetWidth(635)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetSpacing(6)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta*52)))
    end)
    local buttons = {}
    local function selectChapter(index)
        local chapter = chapters[index]
        title:SetText(chapter[2])
        local copy = chapter[3]:match("^%s*(.-)%s*$")
        copy = copy:gsub("## ([^\n]+)", "|cffffd36a%1|r")
        body:SetText(copy)
        content:SetHeight(math.max(386, math.ceil(body:GetStringHeight()) + 12))
        scroll:SetVerticalScroll(0)
        for i, button in ipairs(buttons) do button:SetEnabled(i ~= index) end
    end
    for index, chapter in ipairs(chapters) do
        local control = addon.CreateActionButton(sidebar)
        control:SetPoint("TOPLEFT", 12, -(39 + (index-1)*39))
        control:SetSize(204, 32)
        control:SetText(chapter[1])
        local font = control:GetFontString()
        if font and GameFontNormal then font:SetFontObject(GameFontNormal) end
        control:SetScript("OnClick", function() selectChapter(index) end)
        buttons[index] = control
    end
    selectChapter(1)
end
