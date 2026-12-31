# Changelog

The early versions below were local development builds. Dates group the December 3–4, 2026 development session; no historical public releases are implied.

## 0.9.15

**Follow price trends across missing days.** Faded dashes now connect the last price before a gap to the first one after it, even on the 90-day chart. Hover over the dashes to see how many full UTC days had no readings. Hover over either end to see the recorded price.

- The blue saved low and gold market value track gaps separately. You can still see a recorded price for one when the other is missing.
- Busy charts check every saved reading before choosing which points to draw. Consecutive days can stay connected even when readings are more than 24 hours apart.
- Price Sharing keeps its dimmed markers and dotted lines. Dashes always mean missing days, including gaps between shared readings.

This update leaves your price history and settings unchanged. It never saves estimates for missing days.

[Report a problem on GitHub](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose) or [leave feedback on CurseForge](https://www.curseforge.com/wow/addons/grinpricecharts/comments). Include the item and time range. Hide player names and keep backups and saved data private.

## 0.9.14

**Changes since 0.9.12**

**Link items from the chart.** Open chat and Shift-click the item icon beside the chart title to insert a link at the cursor. You choose when to send it. This works on docked and standalone charts, independently of your shortcut for opening graphs. To show the icon, open `/gpc settings` → **Graph** → **Show item icon beside its name**. If the exact random-stat variant is unavailable, the addon leaves your draft untouched.

**Keep a second ruleset’s history up to date.** The optional **Save prices for other rulesets** setting records prices from one additional TSM cache while you play. It starts off. Charts and bag previews always show your current market.

1. Type `/tsm` and open **Settings → General Settings → General Options**. Set **AuctionDB data alternate realm** to another ruleset for the same faction.
2. Type `/reload`. In `/gpc settings` → **Collection**, select **Auto** or **TSM** and enable **Save prices for other rulesets**.
3. Check **Collection** or `/gpc status` for the alternate market and its item count. Reload after changing TSM’s selection.

If the addon cannot identify the current ruleset, it pauses collection. Live auction results and Auctionator prices stay in the active market. Private backups include alternate prices. Price Sharing, party offers and share codes exclude them. Turning off collection for other rulesets preserves their history.

**Price Sharing** remains experimental and off by default. Live two-player testing is pending.

Thanks to [BetterBags - Forever](https://www.curseforge.com/wow/addons/betterbags-forever) and [WoWSims Forever](https://github.com/wowsims/forever) for the English item names.

[Leave feedback on CurseForge](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or [report a bug on GitHub](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). Include your addon version, ruleset and steps to reproduce. Hide player names and keep saved data and exports private.

## 0.9.13 (local testing)

Introduced optional collection for one additional TSM market. The first public release with this feature is 0.9.14.

## 0.9.12

**Changes since 0.9.11**

- Fixed **AH low** and **Saved low** for grouped listings such as Wizard Oil. The chart now uses the listed unit buyout directly. Dividing it again by the quantity available made some prices appear far too low.
- On first login after the update, GrinPriceCharts checks older local auction observations in small batches outside combat. It sets aside likely affected buyouts and keeps TSM market values, provider prices, imports and shared history. Older records lack the original quantities, so some ambiguous prices may remain.
- Use `/gpc cleanup` to check progress. If an item needs auction details, opening its listings can finish the check. Use `/gpc cleanup undo` to restore surviving points for up to 90 days. Newer prices stay in place.

**Price Sharing** remains experimental and off by default. Live two-player testing is pending.

Thanks to [BetterBags - Forever](https://www.curseforge.com/wow/addons/betterbags-forever) and [WoWSims Forever](https://github.com/wowsims/forever) for the English item names.

[Leave feedback on CurseForge](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or [report a bug on GitHub](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). For price discrepancies, include the item, auction interface, displayed buyout and chart reading. Hide player names and keep logs, saved data and exports private.

## 0.9.11

**Changes since 0.9.10**

- The compact chart is back inside Blizzard's **Sell** tab, under the prices on the right. The **Create Auction** button and the scrollbar stay clear.
- GrinPriceCharts reserves space once while both Sell lists are empty. The space stays reserved when you expand, detach or hide the chart. This avoids resizing stale rows when you reopen the auction house.
- **Expand** still opens the larger chart below the window. The compact chart also appears there if GrinPriceCharts finds a modified layout or cannot safely make room.

Reading the chart works as in 0.9.10. **AH low** shows the cheapest matching unit price in loaded results. **Saved low** shows the latest recorded price. An unchanged TSM or Auctionator quote cannot replace a newer observed low.

**Price Sharing** remains experimental and off by default. Your existing settings are preserved. Live two-player testing is still pending.

Thanks to [BetterBags - Forever](https://www.curseforge.com/wow/addons/betterbags-forever) and [WoWSims Forever](https://github.com/wowsims/forever) for the English item names.

Share feedback in [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or [report a bug on GitHub](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). For layout issues, include the item type, the auction interface you used and whether you had just reopened the window. Please remove player names and keep logs and SavedVariables private.

## 0.9.10

**Changes since 0.9.7**

- The blue line now records the lowest matching unit price as auction results arrive while you browse, buy or sell. GrinPriceCharts processes broad searches in small batches and never starts a scan.
- **Auto** checks for changes in TSM and Auctionator buyouts. An unchanged cached quote can no longer overwrite a newer auction low. The yellow TSM Market estimate can update independently.
- Hover over a chart point to see the source and age of each price. A cache timestamp tells you when GrinPriceCharts read the provider's data. The underlying scan may be older.
- On Blizzard's **Sell** tab, both chart sizes now sit below the auction house. This keeps the full price list visible and avoids a missing item ID error that could occur when reopening the window.
- Hover over the icon beside the item name to see WoW's item tooltip, including random stats when available. To show the icon, open `/gpc settings` → **Graph** → **Show item icon beside its name**.

**Price Sharing (Experimental)** stays off by default and keeps your existing choice. Only locally collected TSM and Auctionator prices qualify for sharing. Direct auction observations, imports and received prices stay out of automatic replies, party offers and share codes. If you opt in, eligible players can see your character's presence and the item you request. Live two-player testing is still pending.

Thanks to [BetterBags - Forever](https://www.curseforge.com/wow/addons/betterbags-forever) and [WoWSims Forever](https://github.com/wowsims/forever) for the English item names.

Share feedback in [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or report a bug through [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). Include your version, ruleset and steps to reproduce. Please leave out player names, logs and SavedVariables.

## 0.9.7

**Changes since 0.9.5-beta.13**

- The English index now covers all 7,930 items in the bundled catalog. Try `/gpc bludg grin` or `/gpc grin dog` to find **Bludgeon of the Grinning Dog**. This fixes 443 missing names.
- Smart search learns missing item names from saved history, new auction results and items you select. Learned names stay searchable across characters using the same game language, even after the prices expire.
- Open `/gpc settings` → **Collection** to see how many tracked items you can find by name. The **Searchable items** counter counts each base item once.
- Discovery reuses existing auction results, pauses in combat and stops when idle. Typing a partial name searches the local index without contacting price providers or peers.

**Price Sharing (Experimental)** is off by default. This update keeps your existing choice. Live testing between two players is still pending. If you opt in, eligible players can see your character’s presence and the item you request. Only locally collected TSM or Auctionator prices are shared. Imported and received prices are never forwarded.

Thanks to [BetterBags - Forever](https://www.curseforge.com/wow/addons/betterbags-forever) and [WoWSims Forever](https://github.com/wowsims/forever) for the English item names.

For feedback, use [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). Include your version, ruleset and steps to reproduce. Leave out player names, logs and SavedVariables.

## 0.9.6

- Added English search names for 443 previously missing catalog items. With Smart search enabled, both `/gpc bludg grin` and `/gpc grin dog` now find **Bludgeon of the Grinning Dog**.

## 0.9.5-beta.13

**Changes since 0.9.0-beta.8**

- Type `/gpc` or `/gringraph` anywhere to open the graph. Use `/gpc settings` for settings, or click **Settings** on the graph outside the auction house. Existing item links, IDs and modified clicks still work.
- **Smart search** matches English words anywhere in the name and handles missing, extra or misplaced spaces. Try `/gpc mage staff` and `/gpc magestaff`. You should see the same three staves, with your spelling first. Exact names such as **Brute Hammer** and **Brutehammer** still open separate charts.
- Try `/gpc hea tho`. If several items match, the graph opens with your text ready to edit. Scroll through the list or use the arrow keys and Enter. Add ` ore` to narrow the results to Heavy Thorium Ore.
- Hover over a bag item with a graph open, then move away. The graph returns to your selection, including while buying or selling. Bag previews and Smart search have separate switches under **Graph**. Settings transfers include both choices.
- **AH low** shows the lowest matching unit buyout in loaded listings. **Saved low** comes from the latest chart point and can reflect an older price. Check your market with `/gpc status`. History builds locally from TSM or Auctionator data. The addon does not fetch online history.

**Price Sharing is off by default. Live two-player testing is still pending.** Typing and bag previews send no requests. When enabled, Price Sharing can reveal your character's presence and the selected item to eligible peers. Only locally collected TSM or Auctionator base-item prices can be shared. Imported or received prices are never forwarded.

To test together, use this beta in the same market and premade party. Both players can open **Price Sharing**, select only **Premade party members** and enable **Share price data**. Outside combat, open a seven-day chart where the other player has local prices for hours you lack. Look for dim dots labeled **Price Sharing**. Turn sharing off to hide them.

Report what you tried in [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). Include the beta version, ruleset, provider, item and expected result. Leave out player names, logs and SavedVariables.

## 0.9.4

- Smart search can start at any word in an English item name. Try `Mage` for **Defias Mage Ring** or `mage boot` for **Black Mageweave Boots**. Scroll through matches with the mouse wheel or use the arrow keys and Enter.
- When several items match a command like `/gpc hea tho`, the graph opens with your query and suggestions ready. Continue typing to narrow the list. A unique match still opens directly.

## 0.9.3

- Type `/gpc` or any of its aliases to open the graph with item search ready. The existing `/gpc graph` shortcut still works.
- Click **Settings** below the time range buttons outside the auction house. Your selected item stays open behind the settings page. At the auction house, the graph keeps its existing controls.
- Use `/gpc settings` or `/gpc options` anywhere to open the addon settings directly.

## 0.9.2

- Open a floating chart anywhere with `/gpc graph`. Hover over bag items to preview their saved prices. Move away to restore your selection, even outside the auction house.
- Type `Heav tho ore` to find **Heavy Thorium Ore**. Press Enter for a unique match or pick from up to five suggestions by mouse or keyboard. You can also type `/gpc graph Heav tho ore`.
- **Smart search** starts on for English item names. Turn it off on the floating chart or under **Graph** to use exact names, IDs or links. Bag previews remain separately configurable. Settings transfers include both preferences.
- If a search or preview behaves unexpectedly, include the item and what you typed in a [GitHub issue](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose).

## 0.9.1

- Bag tooltips temporarily preview saved history on an open auction chart. Moving away restores the current buy or sell item. Previews start enabled and can be turned off under **Graph → Preview bag items on hover**. They never send Price Sharing requests.
- **AH low** shows the lowest unit buyout in matching loaded auction results. **Saved low** identifies the chart value, which can come from an older provider update. Check the active market with `/gpc status` or hover over a chart point.
- Try moving across several bag slots while browsing or selling, including with a detached graph. Report unexpected behavior in [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments) or file a [GitHub issue](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose).

## 0.9.0 beta

**Price Sharing** can fill missing hours in a chart using prices from other players in your market. It starts **off**. Only prices collected locally from TSM or Auctionator are eligible for automatic replies, party offers and share codes. Imports, peer prices, records of unknown origin and random-stat variants are excluded. Checksums catch damaged transfers. Peers report the source of each price themselves.

**Try it with another tester**

1. Both players install this beta, open `/gpc settings` → **Price Sharing** and check that **Share price data** starts off on a fresh install. The choice applies across your account. Addon messages can reveal your character's presence even if you use Battle.net **Appear Offline**. For a two-player test, uncheck guild and friends, select **Premade party members**, group up and both turn on **Share price data**.
2. Outside combat, open a seven-day chart for an item such as Linen Cloth. Pick one where the other player has local prices for an hour you missed. The request tells responding players which item you opened. Look for dimmed dots and dotted lines, then hover to check **Price Sharing** and the reported provider.
3. Turn sharing off to hide peer prices, or use **Clear peer history** to remove them. Your own and imported observations should remain. Allow five minutes before requesting the same item again.

**Feedback** is welcome in [CurseForge comments](https://www.curseforge.com/wow/addons/grinpricecharts/comments). For reproducible problems, use [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose). Include the beta version, ruleset, provider, group type and what you expected and saw. Omit character names, BattleTags, private logs and SavedVariables.

## 0.8.1 beta

- Open an Auctionator Shopping item or select an item to sell to see its chart. The chart follows all three Selling price tabs and leaves the purchase controls and scrollbars accessible.
- Expand or detach the chart to restore the full list. Split views and compact layouts with insufficient space use a chart below the auction house.
- This beta targets Auctionator's ModernAH panels on WoW Forever. The layout has passed offline tests and still needs in-game testing at different UI scales.

## 0.8.0 beta

- Give a new player a starting price history. In a premade party, type `/gpc share`. The recipient clicks **Preview history**, checks the market, dates and size, then chooses **Import history**.
- Choose 1–90 days, for example `/gpc share 3`. The default is seven days. Each item and random-stat variant contributes its last recorded price per UTC day. The recipient keeps their own price at any matching timestamp.
- Use `/gpc share code` to copy a snapshot when party messaging is unavailable. The recipient pastes it under **Settings → Backup → Import from string**. Both sharing methods require the same market.
- Hover over a graph point to see its price source and whether you collected or imported it. Older observations without that information show **Origin unknown**.
- Fixed history imports for Forever markets where the client supplies an empty realm name.

## 0.7.11 beta

- When your price history is too large to copy as a string, GrinPriceCharts shows the file path and steps for moving it to another PC. The guide explains how to back up any existing history and settings before replacing them.
- You can also open the instructions directly from **Settings → Backup → File transfer guide**.

## 0.7.10 beta

- Use `/gpc Large Brilliant Shard` to open a graph by English item name, even with a fresh item cache. Previous commands still work.
- Export and import price history or settings between PCs from the Backup tab. Preview an import before applying it.
- Choose the modifier keys for the item shortcut in the new tabbed settings. Existing price history carries over from GrinPriceGraph.
- The English name index uses data from [BetterBags - Forever by M05final](https://www.curseforge.com/wow/addons/betterbags-forever) under the MIT license.

## 0.7.10 — Find items with an empty cache

- Open graphs for over 20,000 distinct English names, including `/gringraph Large Brilliant Shard`, even after a fresh login. The graph displays the typed name while WoW loads item details.

## 0.7.9 — Open graphs by item name

- Type `/gringraph Enchanted Leather` to open an item's graph by its full in-game name.

## 0.7.8 — Settings tabs

- Organize settings into Collection, Graph, Shortcuts and Backup tabs. The import dialog now shows the Ctrl+V paste shortcut.
- Import and export dialogs wrap long settings and history strings in a scrollable text field while preserving the full string for copying.

## 0.7.7 — Transfer dialogs

- Open either export in a copy dialog. One import dialog recognizes history and settings strings and shows what will change before applying them.

## 0.7.6 — PC transfers

- Export and merge account-wide price history with a compressed string. A separate settings string restores preferences and detached graph placement.

## 0.7.5 — Configurable item shortcut

- Choose any combination of Ctrl, Shift and Alt for opening an item graph from chat or bags, or turn the shortcut off. Only the exact combination opens the graph. Existing settings keep their enabled or disabled state, with Ctrl+Shift as the default.

## 0.7.4 — First public beta

- Package the current feature set for public beta testing on WoW Forever 1.60.1.
- Add GitHub issue reporting, complete development history, public release channels and publication review records.
- Correct the graph's source caption to identify Auctionator and other recorded sources instead of always saying TSM.
- Existing `GrinPrices` installation identity and saved history are preserved.

## 0.7.3 — Price appearance

- Choose coin icons or g/s/c letters for axis prices, summaries and tooltips.
- Optionally display the item icon beside its name, with adjusted heading space.
- Add Appearance controls and include them in history-preserving defaults.

## 0.7.2 — Tighter maximum

- Keep the Y-axis at zero and place its ceiling 5% above the highest displayed price instead of rounding to a distant price interval.

## 0.7.1 — Graph axes

- Add time/date labels to the X-axis, price labels and subtle horizontal gridlines to the Y-axis.
- Use fewer labels on compact graphs and reserve space beneath the plot.
- Always start prices at zero.

## 0.7.0 — Price providers

- Make TSM optional and add Auctionator's public price API.
- Add Auto, TSM and Auctionator settings with availability indicators.
- Preserve source identity per observation, retain old history, and stop connecting lines across provider changes.
- Fall back per item when a provider has no data; keep the previous provider when both have prices and freshness cannot be compared.
- Add provider failure/fallback tests and scrollable settings.

## 0.6.0 — Settings page

- Add settings for collection interval, default graph range and Ctrl+Shift-click.
- Show collection status and allow restoring preferences without deleting history.
- Open settings with `/gringraph`, `/gringraph settings` or `/gringraph options`.

## 0.5.0 — More frequent history

- Replace daily-only storage with configurable 5, 15, 30 or 60-minute snapshots; default to 30 minutes.
- Add a 24-hour graph view alongside 7/30/90-day views.
- Condense older data into hourly and daily observations with a 600-point per-item cap.
- Explain when a single saved point has no connecting line.

## 0.4.4 — Standalone item graphs

- Open linked items outside the AH in a movable, resizable standalone window.
- Hide Expand/Dock controls outside the AH and restore them on return.
- Add Ctrl+Shift-click item links in chat or inventory through standard UI hooks.
- Preserve standalone window position and dimensions.

## 0.4.3 — Selling layout

- Place the selling graph beneath the right-hand listing column, leaving Create Auction clear.
- Adapt labels to narrower panels and retain right-column alignment when expanded.

## 0.4.2 — Forbidden-frame fix

- Skip forbidden frames before checking visibility or traversing UI children.
- Guard cached docking targets and restoration when a frame becomes inaccessible.
- Add regression coverage for forbidden-frame errors.

## 0.4.1 — GrinPriceCharts name

- Rename the displayed addon and window to GrinPriceCharts while retaining `GrinPrices` saved data compatibility.
- Add `/grinpricecharts`, `/grinprice` and `/gringraph`; retain `/grinprices`.
- Widen title spacing for the new name.

## 0.4.0 — Selling and detachable graphs

- Support Blizzard selling views as well as buying views.
- Add downward expansion, detach/dock, dragging and resizing with saved window geometry.
- Restore the original auction layout when the graph closes or changes docking mode.

## 0.3.0 — Auction integration and variants

- Dock graphs inside Blizzard and TSM auction windows.
- Track observed random-stat suffix variants separately from base-item TSM estimates.
- Capture minimum per-item buyout observations from results already requested by the player.

## 0.2.0 — Background collection

- Extend collection to a numeric base-item catalog and newly discovered items.
- Read cached TSM prices in bounded batches, pause in combat and repeat collection while logged in.
- Store compact history, separate market/ruleset scopes, prune old data and cap rendered points.

## 0.1.0 — Initial GrinPrices prototype

- Plot locally observed TSM minimum-buyout and market-value prices.
- Add item selection by auction UI, item ID or link, hover details and multiple time ranges.
- Save daily observations, skip missing prices and avoid connecting long gaps.
