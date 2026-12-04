# GrinPriceCharts

Local auction price history graphs for WoW Forever, using cached prices from TradeSkillMaster or Auctionator.

## Features

- Graphs alongside Blizzard and TSM auction windows, including selling listings.
- A movable, resizable standalone graph from `/gringraph [item link]` or a modified click in chat or bags. Choose your Ctrl, Shift and Alt combination under **Open from an item** in settings. Ctrl+Shift is the default. Choose **Off** to disable it.
- 24-hour, 7-day, 30-day and 90-day views; labeled axes starting at zero with 5% headroom above the highest price.
- Configurable 5, 15, 30 or 60-minute snapshots. Older observations become hourly, then daily, with bounded storage.
- Automatic source selection or explicit TSM/Auctionator selection; each point retains its source and lines stop at source changes.
- Separate observations for random-stat variants encountered in auction search results.
- Settings for coin icons or g/s/c letters, optional item icons, default range and click shortcut.

## Getting started

Install the `GrinPrices` folder in your AddOns directory. The internal folder name is retained to preserve existing saved history. Enable TSM or Auctionator with cached prices available, then reload manually.

Open **Settings → AddOns → GrinPriceCharts**, or type `/gringraph`. To open a graph, enter a full item name, for example `/gringraph Large Brilliant Shard`. The bundled English index works with an empty item cache. Names in your game language also work when WoW knows them. You can always use an item ID or type `/gringraph ` and Shift-click an item link. `/grinprice`, `/grinprices` and `/grinpricecharts` are aliases. `/gringraph interval 15` changes the interval without opening settings.

**GrinPriceCharts does not query online historical charts.** It builds its history from prices collected or cached by TSM/Auctionator. Online fetching would need an external data-delivery mechanism, such as a companion program; GrinPriceCharts requires no companion program of its own. TSM may use its existing desktop app to populate its cache.

The addon records observations while logged in; it does not download historical prices or automate AH scans, purchases or posting. One observation appears as a dot; two are needed for a line. Collection pauses in combat.

## Moving to another PC

Open `/gringraph settings` and select **Backup**. On the old PC, choose **Export history** and press Ctrl+C. Save the entire string in a plain text file. On the new PC, choose **Import from string**, press Ctrl+V to paste and click **Merge history**. Transfer strings are compatible with 0.7.6. The Backup tab is available in 0.7.8.

History merges across all saved markets, including random-stat variants. Each market stays separate. At the same item and timestamp the destination copy wins. The import keeps observations from the last 90 days and the newest 600 per item. Importing the same string twice keeps a single copy of each observation.

Use **Export settings**, then **Import from string** and **Apply settings** to transfer the price provider, collection interval, default range, price format, item icon, click shortcut and detached window size and position. Applying a settings string replaces these preferences.

For a complete migration, or if a database exceeds the in-game text limit, exit WoW normally on both PCs. Copy `World of Warcraft/_forever_/WTF/Account/<account>/SavedVariables/GrinPrices.lua` from the old PC to the corresponding account folder on the new PC. Back up any existing destination file first. This file replaces both history and settings. Use the in-game history import to merge with an existing database.

## Beta limitations

TSM and Auctionator prices may be stale. The verified price APIs do not expose comparable exact update timestamps, so Auto cannot guarantee the newest cache. Auto keeps the previous provider when it has a price; new items prefer TSM buyout data, with Auctionator fallback. TSM market value is not an Auctionator market value. Source changes are labeled rather than joined into misleading continuous lines.

The base-item catalog contains numeric item identifiers only, plus items discovered locally. Coverage depends on provider data. Random-stat variants are captured from user-requested AH results and do not receive invented TSM base-item history. Auctionator integration has offline tests but still needs broader in-game validation on Forever. Ctrl+Shift-click may also invoke other addons' shortcuts.

## Feedback

Report bugs through [GitHub Issues](https://github.com/PSArsenault/GrinPriceCharts/issues). Include addon version, game version/ruleset, price provider, steps, expected/actual behavior and a Lua error if present. Redact character names and personal information from screenshots; do not upload SavedVariables or credentials.

See [CHANGELOG.md](CHANGELOG.md) for the complete development history and [RELEASING.md](RELEASING.md) for release channels.

GrinPriceCharts is an independent addon and is not affiliated with Blizzard, TradeSkillMaster or Auctionator.

## Report a problem or request help

Use the [issue forms](https://github.com/PSArsenault/GrinPriceCharts/issues/new/choose) for bugs, feature requests and questions. See [support guidance](.github/SUPPORT.md) for details and privacy precautions. CurseForge comments are for casual feedback.

## Name and command compatibility

Formerly GrinPriceGraph. Use `/gpc` or `/grinpricecharts` for graphs, item IDs/links and subcommands. `/grinpricegraph`, `/gringraph`, `/grinprice` and `/grinprices` remain aliases. The internal `GrinPrices` folder and saved settings identifiers are retained for upgrades.

The English item-name index is adapted from [BetterBags - Forever v0.4.2 by M05final](https://www.curseforge.com/wow/addons/betterbags-forever). Its MIT license is included in `GrinPrices/ItemNames.lua`.
