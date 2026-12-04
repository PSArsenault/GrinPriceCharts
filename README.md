# GrinPriceCharts

Local auction price history graphs for WoW Forever, using cached prices from TradeSkillMaster or Auctionator.

## Features

- Graphs alongside Blizzard and TSM auction windows, including selling listings.
- A movable, resizable standalone graph from `/gringraph [item link]` or Ctrl+Shift-clicking an item in chat or bags.
- 24-hour, 7-day, 30-day and 90-day views; labeled axes starting at zero with 5% headroom above the highest price.
- Configurable 5, 15, 30 or 60-minute snapshots. Older observations become hourly, then daily, with bounded storage.
- Automatic source selection or explicit TSM/Auctionator selection; each point retains its source and lines stop at source changes.
- Separate observations for random-stat variants encountered in auction search results.
- Settings for coin icons or g/s/c letters, optional item icons, default range and click shortcut.

## Getting started

Install the `GrinPrices` folder in your AddOns directory. The internal folder name is retained to preserve existing saved history. Enable TSM or Auctionator with cached prices available, then reload manually.

Open **Settings → AddOns → GrinPriceCharts**, or type `/gringraph`. To view an item, type `/gringraph ` and Shift-click its link. `/grinprice`, `/grinprices` and `/grinpricecharts` are aliases. `/gringraph interval 15` changes the interval without opening settings.

**GrinPriceCharts does not query online historical charts.** It builds its history from prices collected or cached by TSM/Auctionator. Online fetching would need an external data-delivery mechanism, such as a companion program; GrinPriceCharts requires no companion program of its own. TSM may use its existing desktop app to populate its cache.

The addon records observations while logged in; it does not download historical prices or automate AH scans, purchases or posting. One observation appears as a dot; two are needed for a line. Collection pauses in combat.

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
