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
    { "Dictionary", "Dictionary", [=[
## Acquisition cost / buy cost / actual cost
What you pay to get the items. Average unit cost is total paid divided by units bought. Maximum acquisition cost is the most you can pay and still meet the Calculator's return goal under your assumptions.

## AH / Auction House
The market where players post items for other players to buy. AH to vendor means buying here and selling to a shopkeeper. Vendor to AH means buying from a shop and finding a player to buy it.

## AH cut / commission / fee
The percentage the AH keeps when an auction sells. At a 5% cut, a 1g sale pays 95s before other costs.

## AH replacement / unit
The scanned cost of buying another copy of an equipped item. Gear with different stats can have different prices.

## Arbitrage / flip
Buying an item in one place or at one price and reselling it for more. A straight AH flip needs another player to buy your listing.

## Ask / asking price / buyout
The seller's price for an immediate purchase. A bid is an offer in the auction. Check whether a price covers one item or the whole stack.

## Auction it / Vendor it
In Selling, the addon compares the listing's payout after the AH cut with what a shop would pay for the same quantity. Auction it means the listing would pay more if it sells.

## Bag sum / sell as-is
The estimated combined payout for items already in your bags. Sell as-is values them in their current form. Craft + sell after costs estimates what you'd get by following the crafting plan.

## Batch / lot / quantity (qty)
The number of items in one plan. A unit is one individual item. A stack groups units together. Ten stacks of five contain 50 units.

## Break-even ask / unit
The lowest price per item that covers costs under the displayed assumptions. The Calculator can include lost deposits and the value you give unsold items.

## Break-even chance
On Selling, the minimum chance of a sale needed to beat the immediate vendor payout, given the deposit you lose on an expiry. This is a required threshold. Actual demand is a separate question.

## Budget / spend limit / capital
Gold available to spend on a plan. A zero spend limit uses the gold in your bags. Over budget means buying the proposed quantity would cost more than the available amount.

## Buy-through / clear the cheap units
Buy every listing below the next price you hope to sell at. The investment includes all the stacks you must buy along the way.

## Candle / body / wick
A picture of listed prices in one scan. The wick spans the cheapest to the highest ask. The body covers the middle half of listed units, and the gold mark shows the median.

## Cash break-even / cash recovery
In Flipping, Break-even sold shows the percentage and units needed at the modeled relist price after the AH cut, before lost deposits. A higher percentage leaves less room for unsold items. Click the Break-even sold column to sort highest first. Click again for lowest first. In Calculator, cash break-even shows how many units must sell to earn back the batch's purchase cost and modeled lost deposits. If it says 14 of 20, the first 14 sales cover that outlay at the chosen price.

## Cash change after sales / cash net
Sale proceeds after the AH cut, less purchase costs and deposits lost. Items still sitting in your bags contribute no cash yet.

## Cash required upfront / gold at risk
The purchase cost plus the deposit needed to post the batch. A refundable deposit still needs gold in hand.

## Commodity
An item traded in interchangeable units. Check the per-unit price and quantity to see what the order costs.

## Competing units / nearby supply / listed supply
Listed supply counts items offered for sale. Nearby supply counts the portion around a price. In straight flips, nearby competition counts units left after your buy up to 10% above the modeled target.

## Copper (c) / silver (s) / gold (g)
100 copper make 1 silver. 100 silver make 1 gold. An ask of 1s 80c is 180 copper per item.

## Craft cost / quoted cost / yield
Craft cost is the price of the materials for a recipe. Yield is how many items the craft makes. Divide the batch cost by the output quantity to compare it with a unit sale price.

## Cumulative profit
A running total of realized gains and losses from recorded trades over time.

## Daily median / reference price
The daily median is the middle listed unit price in the day's closing scan. A reference price uses earlier observations as a comparison for today's ask.

## Deposit / upfront listing deposit
Gold paid to post an auction. A successful sale normally returns it. A lost deposit is money kept by the AH when a listing expires. Manual deposit means a value you entered yourself.

## Depth / price tier
A tier groups listings at a price. Buyout depth shows how many units are available as you move up through prices. Cumulative depth counts everything at or below the selected price.

## Discount / undercut
An undercut is a listing cheaper than competing listings. Discounts highlights unusually cheap stock below a cluster of higher asks. The higher asks show what other sellers want.

## Duration / expiry / after one expiry
Duration is how long a listing runs. An expiry is a listing that times out unsold. After one expiry, then sale shows the effect of losing one deposit before eventually selling.

## Estimated buyout / estimated ask / starter price
A suggested posting price used when the scan has no matching buyout. A related gear variant or a fallback estimate can supply the starting value.

## Extra from recommended crafts / gain vs raw
How much more the crafting plan could pay than selling the ingredients as they are, after accounting for added purchases.

## Gross / gross proceeds
Total sale price before the AH takes its cut. Selling five items for 2s each brings in 10s gross.

## Holdings / open inventory at cost
Items from a recorded purchase that you still hold. At cost values the remaining units at their share of the original purchase price.

## Investment / paid total
Investment is the amount a plan requires to acquire the batch. Paid total is what you recorded spending on the actual purchase.

## Liquidity / movement
How readily buyers take an item at a price. A supply drop means fewer units appeared in a later scan. Purchases, cancellations and expiries can all cause a drop.

## Logged sales / sales evidence / unproven
Logged sales are sales recorded by the addon or player. Straight flips compare units recorded at the target or higher in the last 72 hours with units you plan to buy. Unproven means those records do not establish enough sales at that price.

## Lowest ask / scanned AH low / matching buyout
The cheapest offer seen in the saved scan. Matching buyout uses the applicable item variant. A live buyout is the price currently offered in WoW's Buy screen.

## Margin / vendor margin / vs vendor
The difference between two amounts. On a vendor flip, margin is the shop payout minus the buy cost. On Selling, vs vendor compares net auction proceeds with the shop payout.

## Max flip units / above unit limit
The largest number of units specified for a flip. Above unit limit identifies a purchase that would take more units to clear the cheap stock.

## Max share of nearby supply / participation
Limits how large the proposed purchase can be compared with units listed around the resale price. At 25%, 100 nearby units support a plan size of at most 25 under this limit.

## Median ask / middle price
Sort listed units from cheapest to most expensive and take the middle price. Each item counts once, so a stack of 20 has the weight of 20 singles.

## Merchant receipt / sale receipt
A record of units sold and money received. A matching merchant receipt lets you confirm a sale to a shopkeeper in Trade History.

## Minimum profit / minimum ROI
Filters that require a deal to clear a chosen gold gain or percentage return. A large percentage on a cheap item can still yield very little gold.

## Net proceeds / net received / stack net
The amount left from a sale after fees. Stack net applies to the whole stack. Net proceeds still have to cover what you paid before you earn a profit.

## NPC payout / vendor value / vendor proceeds
What an in-game shopkeeper pays when you sell the item. No vendor gold means the item pays zero. Vendor value unavailable means the addon lacks the price.

## Opportunity cost / raw value
What you give up by using items you already own. Ore in your bags can cost no extra gold to smelt, yet using it gives up the payout from selling the ore.

## Payout / expected payout
Money a sale would bring in. A payout can be smaller than the original purchase cost.

## Profit / projected profit / modeled profit / profit if sold
What remains after subtracting costs from proceeds under the displayed assumptions. Unit profit is the gain per item. The Calculator can also count a value you assign to leftover stock.

## Quote / scan / snapshot
A quote is an estimate built from prices and quantities. A snapshot saves the listings seen in one scan. A cached price comes from saved data and can differ from the live offer.

## Realized profit / loss
Gold earned on completed sales after their share of the purchase cost and recorded lost deposits. Unsold units keep their share of the cost in open inventory.

## Recovery bet / recovery target / target reached
A purchase made in the hope a fallen price rises again. The recovery target is the saved resale goal. Target reached means a qualifying recent scan clears the goal and cost checks. A sale still needs a buyer.

## Relist / resale price / target ask
To relist is to post an item for sale again. The resale target is the price you plan to ask per unit. In the Calculator, the target ask is the price needed for your chosen return.

## Resale discount / reduce AH resale by
A percentage taken off the reference ask when estimating a resale. A 10% discount on a 50g reference models a 45g sale.

## ROI / return on investment / target ROI
Profit as a percentage of the gold committed. Earning 2s on 10s is a 20% return. The Calculator includes the upfront deposit in the amount committed. Target ROI is the return you want.

## Sales volume / sell-through / sell chance
Volume counts units sold over a period. Sell-through is the share of a batch that sells, such as 8 of 20 units or 40%. Sell chance estimates how likely a sale is. In Calculator, you choose the sell-through assumption.

## Scenario / sensitivity
A scenario is a set of assumptions about price, cost and sales. Sensitivity charts show how the result changes when you change one of them.

## Spread / asking price spread
The distance between listed prices. A 35g low and 50g high span 15g. Listings at each price in between affect what it would cost to buy up to 50g.

## Stack price / price per unit
The stack price buys the whole group. Divide by the number of items to get the unit price. A stack of 20 priced at 2s costs 10c per unit.

## Trending Down / price recovery
Trending Down looks for a decline in daily median asks across several days. Recovery means the price later moves back toward an earlier level.

## Unsold value per unit / inventory value remaining
The value you assign to each leftover item in a scenario. Multiply by the unsold quantity to get remaining inventory value. You receive that gold only if you later sell.

## Vendor price / merchant price
Check the direction of the trade. Vendor sell value is what the shop pays you. A merchant purchase price is what you pay the shop for its stock.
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
Open Common vendor flips to find items seen below vendor in at least two scans or two separate recorded vendor-flip purchases. The same listing can appear in consecutive scans. The last price per item comes from a scan, a purchase (Paid), or loaded listings you checked this session (Live). Green shows what you could gain at that price. Red shows how much you would lose. Even red rows are worth checking for new undercuts between scans.

Use Review singles for items that do not stack or Search live for stacks. Confirm each purchase in WoW only below vendor payout. Return to Vendor flips to check the next row on the same page.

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
Discounts shows cheap units below a cluster of higher asks. Select an item to see the cost of buying the cheap listings, the next ask, and the projected profit. Sales recorded means recent recorded sales cover the quantity at the modeled resale price. Unproven means the higher ask still needs a buyer.

Trending Down follows daily median asks. Look for two successive declines across three observed days and a current median at least 10% below the earlier reference. Select a candidate after buying, enter the units and total actually paid, then click Record purchase. Your holding appears at the top and in Trade History. Target reached requires a scan within the last hour after your purchase, an ask at or above your saved target, and positive proceeds after costs. Open Selling finds the item in your bags. Record actual sales and lost deposits in Trade History.

Click Chart from a flip to open its market history. Back to Flipping returns to the same list position and selection.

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
