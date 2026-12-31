# GrinPriceCharts

Local auction price history graphs for WoW Forever, using auction results and prices from TradeSkillMaster or Auctionator.

## Features

- Graphs alongside Blizzard, TSM and Auctionator auction windows.
- Enable **Show item icon beside its name** under **Graph**. Hover over the icon for the item tooltip. With chat open, **Shift-click the icon** to insert the item link at the cursor. Press Enter when you're ready to send it. This works independently of your shortcut for opening charts.
- On Blizzard's **Sell** tab, the compact chart sits under the price list on the right, clear of **Create Auction**. **Expand** moves the chart below the auction house. The space stays reserved when you expand, detach or hide the chart. If the list already has rows before setup or another addon has changed its layout, the chart can appear below the window.
- Type `/gpc` anywhere to open a movable chart with item search. Hover over a bag item to preview saved prices on any open chart. Move away to restore the selected item or the empty search view. Turn this off under **Graph → Preview bag items on hover**.
- In Auctionator, open an item in **Shopping** or select a bag item in **Selling**. The graph fits below the item details or active price list. **Expand** moves it below the auction house and **Detach** lets you move and resize it. In split view or when space is tight, it opens below the auction house.
- A movable, resizable standalone graph from `/gringraph [item link]` or a modified click in chat or bags. Choose your Ctrl, Shift and Alt combination under **Open from an item** in settings. Ctrl+Shift is the default. Choose **Off** to disable it.
- 24-hour, 7-day, 30-day and 90-day views; labeled axes starting at zero with 5% headroom above the highest price.
- Configurable 5, 15, 30 or 60-minute snapshots. Older observations become hourly, then daily, with bounded storage.
- Live auction results take priority. Choose Auto, TSM or Auctionator for cached prices. Hover over a point to see its source and age.
- Optionally collect one other ruleset from TSM while you play. Charts always use your current ruleset.
- Separate observations for random-stat variants encountered in auction search results.
- Settings for coin icons or g/s/c letters, optional item icons, default range and click shortcut.

## Checking older buyouts after updating

The first time you load 0.9.12, GrinPriceCharts checks old local auction observations in small batches outside combat. Earlier versions sometimes divided an item’s unit buyout by the quantity available. They did not save the original quantity, so exact prices cannot be reconstructed.

The check sets aside unusually low buyouts only when other local prices for the same item and market support the correction. It preserves TSM market values, provider prices, imports, peer history and random-stat variants. Ambiguous prices can remain. If WoW hasn't identified an item's auction type yet, opening its auction results lets the check finish for that item.

Use `/gpc cleanup` to check progress and see the number set aside. For up to 90 days after the check starts, `/gpc cleanup undo` restores buyouts whose original points are still present. This leaves newer prices in place. Normal history compaction and expiration still apply.

## Getting started

Install the `GrinPrices` folder in your AddOns directory. Keep this folder name to preserve your saved history. GrinPriceCharts records prices from the auction results you view. For additional cached prices, enable TSM or Auctionator. Reload your UI after installation.

Type `/gpc` to search or use `/gpc hea tho` to start with a query. If several items match, the graph opens with your text ready to edit. Add ` ore` and press Enter for **Heavy Thorium Ore**. A unique result such as `/gpc hea tho ore` opens directly. The list shows five results at a time. Scroll and click a result, or use the arrow keys and Enter. A **+** after the result count means you can narrow the list further by typing.

Outside the auction house, click **Settings** below the time range buttons to adjust your preferences without losing your selected item. Type `/gpc settings` anywhere to open **Settings → AddOns → GrinPriceCharts** directly. The shortcuts `/gpc graph` and `/gpc options` still work.

**Smart search** starts on. Type the beginnings of English words in order, starting anywhere in the item name. Capitalization doesn't matter. Single terms of four or more letters also find text inside words, so `Mage` can find **Robe of the Archmage** farther down the list.

Missing, extra or misplaced spaces are fine. Try `mage staff`, `magestaff` or `mages taff` to find **Defias Mage Staff**, **Elemental Mage Staff** and **Dwarven Magestaff**. Matches with your spacing come first. Exact full names still open their own charts, so `Brute Hammer` and `Brutehammer` stay distinct.

Turn Smart search off on the floating chart or under **/gpc settings → Graph** to require full names, links or item IDs. Bag previews have a separate switch. Typing in the search box and hovering over bag items never request prices from other players.

The bundled English index works with an empty item cache. Full names in your game language also work when WoW knows them. You can type `/gpc Large Brilliant Shard`, use an item ID or type `/gpc ` and Shift-click an item link. All command aliases open the graph when used alone. `/gpc interval 15` changes the interval directly.

**Smart search learns missing names automatically.** When you log in, GrinPriceCharts checks the item IDs in your saved history and previously discovered items. It also picks up IDs from auction results and charts you open. If another addon runs a full scan, GrinPriceCharts can read those results while the auction house stays open. It never starts a scan.

Under **/gpc settings → Collection**, **Searchable items** shows how many tracked base items have a name available for search. Multiple markets and random-stat variants count once per base item. A name can be searchable even if its price has expired. The counter may rise as WoW or TSM supplies missing names. If a name is unavailable, you can still use an item link or ID.

Learned names stay on this account across characters using the same game language. They are separate from price records and never sent through Price Sharing. Name lookups run in small batches outside combat and stop when the queue is empty. Neither price provider offers a complete list of every item it has ever seen.

**GrinPriceCharts does not query online historical charts.** It builds history from auction results you receive in game and prices cached by TSM or Auctionator. Fetching online history would require a separate program. GrinPriceCharts needs no companion program of its own. TSM may use its existing desktop app to populate its cache.

**AH low** shows the lowest matching unit price in the loaded results. **Saved low** is the latest low on the blue line. When you browse, buy or sell, new results for the active item update that line immediately. A refresh can move the price up or down. Empty results clear the current quote and leave history intact. The addon saves listing prices, not your bids, posting inputs or transaction totals.

**Market** is TSM's separate yellow estimate. It can differ from the cheapest listing. Hover to see how long ago each price was observed or read from a cache. A recent cache read can contain old data. Check your region, ruleset and faction on the tooltip or with `/gpc status`.

The addon records observations while logged in. It never downloads online history or automates auction scans, purchases or posting. One observation appears as a dot. A line needs two points. Background collection pauses in combat.

**Faded dashes** connect readings across missing days, including long gaps. Hover over the dashes to see how many full UTC dates had no reading. The blue saved low and gold market value are checked separately. Hover over either endpoint for its recorded price. The chart never fills in missing prices or saves estimates for those days.

## Keeping another ruleset up to date

GrinPriceCharts already keeps separate histories for each market you visit. To save prices for a second ruleset while you play, enable **Save prices for other rulesets**. This account-wide setting starts off.

1. Type `/tsm` to open TradeSkillMaster. Click **Settings**, then **General Settings** at the top of the left sidebar. Under **General Options**, look to the right of **Destroy value source**, just above **Profiles**. In **AuctionDB data alternate realm**, choose another ruleset in your region for the same faction. For example, choose **Normal-Horde** while playing on **PvP-Horde**.
2. Type `/reload` to load TSM's alternate prices.
3. Open `/gpc settings` → **Collection**, select **Auto** or **TSM**, and check **Save prices for other rulesets**. Check the selected market and the last count here or with `/gpc status`.

To collect in both directions, choose **PvP-Horde** in TSM when playing on **Normal-Horde** and reload there too. You can turn off background collection for other rulesets without deleting either history.

TSM supplies one alternate cache per session. GrinPriceCharts reads the name from TSM's realm preference because its price API does not return a market name. If the selection changes, is unrecognized or has no prices, GrinPriceCharts skips those readings. Auctionator and live auctions contribute only to the active market. The timestamp is when the addon checked the cache. A shorter interval cannot make TSM refresh its data.

The chart and bag previews always show the character's current market. When you log into the other ruleset, its earlier background prices are labeled **TSM (background)**. These points are included in your private history backup and excluded from automatic sharing, party offers and share codes.

## Price Sharing (Experimental)

Price Sharing is optional. Live testing between two players is still pending.

Open `/gpc settings` and choose **Price Sharing**. Both players need the 0.9.0 beta or later and must enable **Share price data**. It starts off and applies across your account. Choose your groups before enabling it. Guild members and online WoW or Battle.net friends are preselected. Premade parties are optional. No public channels are used.

When a base-item chart opens or switches items, Price Sharing can look for missing hours in the past seven days. This includes charts opened through Auctionator or by hovering over a TSM auction row. Bag previews use saved data without requesting prices from other players. Discovery uses a market identifier and request number. Up to two matching players can receive the requested item ID through private addon messages. Replies carry timestamps, prices and provider labels. Price Sharing respects combat and messaging restrictions. It spaces out requests and limits repeat requests for the same item to once every five minutes.

Other players can see which character sent an addon message. If you use Battle.net **Appear Offline** and want to keep your presence private, leave **Share price data** off.

Peer prices appear as dimmed dots with dotted connections. Faded dashes still mark missing days between readings. Hover over a shared point to see **Price Sharing** and the reported provider. Your own and imported prices always take priority for the same hour. The separate cache holds up to 128 items across markets. **Clear peer history** removes it, and turning off **Share price data** hides it. A checksum detects damage during transmission. It cannot prove what a sender originally observed.

Automatic replies, party offers and share codes include only base-item prices that GrinPriceCharts read locally from TSM or Auctionator. Direct auction observations, imported prices, data from peers, observations with unknown origin and random-stat variants are excluded. A local reading can reflect an older price in the provider's cache.

## Share a starting history with another player

1. Both players enable GrinPriceCharts 0.8.0 or later and join the same premade party outside combat. On the character with history, type `/gpc share` or choose **Settings → Backup → Offer to party**.
2. The other player clicks **Preview history** in chat, or types `/gpc sync`. The preview lists the sender, market, dates, item count, download size and estimated time. **Import history** starts the transfer. Stay in the party until the merge finishes. Use `/gpc sync` for progress or `/gpc sync cancel` to stop.
3. Open an item graph and hover over a point. **Imported** tells you how the price reached this installation. Party offers and share codes show **TSM** or **Auctionator** as the reported source. A private history backup can also include **Auction house** observations. Imported source labels come from the sender and cannot independently prove origin. Prices saved before origin tracking show **Origin unknown**.

The default offer covers seven days. Use `/gpc share 1` for a smaller transfer or choose up to 90 days. In 0.9.0 the sender selects the last eligible local provider price per item per UTC day. Region, realm when available, ruleset and faction must match. Existing prices win at matching timestamps, so receiving the same snapshot twice adds no duplicates.

When WoW restricts party addon messages, or a large transfer would take too long in game, use `/gpc share code 7`. Copy the selected text with Ctrl+C and send it to the other player, for example in a text file. They choose **Settings → Backup → Import from string**, paste with Ctrl+V, review the preview and click **Merge history**. Both methods share price history only when requested.

## Moving to another PC

Open `/gpc settings` and select **Backup**. On the old PC, choose **Export history** and press Ctrl+C. Save the entire string in a plain text file. On the new PC, choose **Import from string**, press Ctrl+V to paste and click **Merge history**. Use release 0.9.14 or later on the destination PC for alternate ruleset prices or settings. The settings string includes the checkbox. Select the alternate market separately in TSM on the new PC.

Keep **Export history** strings private. They include your local and imported observations across all markets and random-stat variants. Peer cache entries are excluded. On import, new points are marked **Imported** and cannot be shared onward. Each market stays separate. At the same item and timestamp the destination copy wins. The import keeps observations from the last 90 days and the newest 600 per item. Importing the same string twice keeps a single copy of each observation.

Use **Export settings**, then **Import from string** and **Apply settings** to transfer the price provider, collection interval, default range, price format, item icon, bag preview and smart search settings, click shortcut and detached window size and position. Price Sharing consent and group choices stay on the destination installation. A complete SavedVariables file copy preserves all settings, cached prices and origin labels, so use that method only for your own files.

**If your history is too large to export as text**, use **Backup → File transfer guide**. The account-wide file contains every saved market and your settings. Restoring it replaces both on the new PC.

1. Exit WoW normally on both PCs so the latest data is saved.
2. On the old PC, open the World of Warcraft installation folder. Go to `_forever_/WTF/Account/`, open your WoW account folder, then open `SavedVariables`. Copy `GrinPrices.lua` to a USB drive or cloud folder.
3. On the new PC, find the same folder under the destination WoW account. Back up any existing `GrinPrices.lua` somewhere else, then paste the file from the old PC into `SavedVariables`.
4. Start WoW with GrinPriceCharts enabled. Open a graph for an item you tracked on the old PC to check the history.

## Limitations

TSM supplies no exact item update time. Auctionator can report whole scan days. **Auto** compares changes in each provider's own buyout and uses Auctionator's day information when available. If freshness is unclear, it keeps the prior choice when possible. It cannot guarantee which cache is newest. A cache check alone cannot replace an observed low. GrinPriceCharts waits for a change against an established price, and takes a fresh baseline after a reload or a provider returning. A TSM Market update can move the yellow line independently.

The base-item catalog contains numeric item identifiers only, plus items discovered locally. Coverage depends on provider data. Random-stat variants are captured from user-requested AH results and do not receive invented TSM base-item history. Auctionator integration has offline tests but still needs broader in-game validation on Forever. Ctrl+Shift-click may also invoke other addons' shortcuts.

## Feedback

Report bugs through [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues). Include addon version, game version/ruleset, price provider, steps, expected/actual behavior and a Lua error if present. Redact character names and personal information from screenshots; do not upload SavedVariables or credentials.

See [CHANGELOG.md](CHANGELOG.md) for the complete development history and [RELEASING.md](RELEASING.md) for release channels.

GrinPriceCharts is an independent addon and is not affiliated with Blizzard, TradeSkillMaster or Auctionator.

## Report a problem or request help

Use the [issue forms](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose) for bugs, feature requests and questions. See [support guidance](.github/SUPPORT.md) for details and privacy precautions. CurseForge comments are for casual feedback.

## Name and command compatibility

Formerly GrinPriceGraph. Use `/gpc` or `/grinpricecharts` for graphs, item IDs/links and subcommands. `/grinpricegraph`, `/gringraph`, `/grinprice` and `/grinprices` remain aliases. The internal `GrinPrices` folder and saved settings identifiers are retained for upgrades.

The English search index uses [BetterBags - Forever v0.4.2 by M05final](https://www.curseforge.com/wow/addons/betterbags-forever). [WoWSims Forever](https://github.com/wowsims/forever/tree/1b9f1090800a0ebe87ded927db68c4e310b0d959) supplies names for catalog IDs missing from that index. Both MIT notices are in `GrinPrices/ItemNames.lua`. These names ship with the addon and require no extra downloads in game.

To rebuild the index, run `python scripts/build_item_names.py <BetterBags_Forever folder> <WoWSims Forever checkout>` with the versions linked above.
