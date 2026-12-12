# Forever Arbitrage Insights

A standalone Auction House scanner, trading calculator, and portfolio journal for **World of Warcraft: Forever**. It uses WoW’s Lua UI and SavedVariables and requires no other addon, account, or external service.

## Install

1. Extract the release ZIP. It contains one folder named `ForeverArbitrageInsights`.
2. Put that folder inside `World of Warcraft/_forever_/Interface/AddOns/`. Make sure `ForeverArbitrageInsights.toc` sits directly inside the addon folder.
3. Enable **Forever Arbitrage Insights** in WoW’s AddOns list. Reload the UI if it was already installed. If WoW hasn't discovered a newly added folder, restart the client.
4. Visit an auctioneer. The Insights tabs appear on the bottom of the Auction House. Click the coin button on the minimap rim or type `/fai` to open My Bag Play anywhere. Drag the button around the rim to save a preferred position.

Updating the addon folder keeps the separate WoW SavedVariables file. WoW writes saved data on its normal reload/logout lifecycle.

Hover an item in a mob’s loot window or click an item linked in chat to see the lowest buyout per unit from your last realm scan and the NPC sell value per unit. Hover your equipped gear on the character sheet for its vendor value and scanned AH replacement price. Bind-on-pickup items and already-soulbound equipped pieces omit the AH price. The Item tooltips setting controls these lines.

## Learn the addon

The first time you open Insights Tools, it starts on the **Guide** tab. Return anytime with `/fai guide`. The [onboarding guide](GUIDE.md) covers the same material for reference outside the game.

## Local verification

Run `lua tests/engine.lua` and `lua tests/smoke.lua` from the addon directory. Smoke tests simulate WoW callbacks and do not contact the game server. Verify live scans, Buy and Sell actions, and layout in the actual client.

Client references include Blizzard's [Auction House API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua), [Item API](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua), and [native Buy search](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseSearchBar.lua).
