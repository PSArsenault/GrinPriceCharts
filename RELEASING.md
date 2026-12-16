# Release channels

Canonical source: this repository. The historical `grinprices` workspace is an archive; do not develop or publish it independently.

- `main`: validate changes, no automatic CurseForge upload.
- `alpha` / `beta`: validate, build, then upload the reviewed package to that CurseForge channel.
- `vX.Y.Z` tags on main: stable CurseForge release after review.
- GitHub beta releases use a `beta-X.Y.Z.N` tag without the stable `v` prefix.

CurseForge project: **1851438**, slug `grinpricecharts`, game version **Forever 1.60.1**. Keep the CurseForge packager disabled to avoid duplicate uploads. The publishing token belongs only in the `CF_API_TOKEN` GitHub Actions secret.

Before every upload, follow AGENTS.md and re-read the current moderation policy. Run all three tests under Lua 5.4 and Lua 5.1, build with `python release.py --ref beta`, inspect the actual ZIP and record its SHA-256 in PUBLICATION_REVIEW.json. The uploader refuses a package that does not match the review. Update the reviewed hash for other channels or later code changes. This is a review gate, not a legal or moderation guarantee.

The ZIP uses the internal folder `GrinPrices` to preserve users' SavedVariables. An allowlist admits only the TOC, runtime files and license. No caches, prices, credentials, backups or test dependencies are shipped. The initial runtime commit produces beta.1; prerelease counters are based on commits touching GrinPrices and are stable across retries.

After publishing, verify the upload status before retrying: a timeout may still have created a file. Review the project and file moderation status separately.

## Initial publication review — December 4, 2026

Reviewed CurseForge Moderation Policies, revised October 22, 2026:
https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies

Reviewed Blizzard UI Add-On Development Policy:
https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534

- Free, readable Lua code; no in-game advertising, payment requests or external gameplay automation. Data collection reads cached prices in bounded batches and pauses in combat. AH data is observed from requests made by the player; the addon does not initiate trades, posting or searches.
- English name, description and summary explain the function, supported game version and beta limitations. Auction & Economy category; issue tracker and comments available. Description clearly states that online history is not queried and history accumulates locally.
- Original 400x400 geometric chart-and-coin avatar, drawn from basic shapes; no game logo, extracted texture, third-party illustration or misleading generated gameplay screenshot. No showcase images submitted in this initial beta.
- Runtime Lua and tests were created for this project. Integration calls external addon APIs without bundling their implementation. License matches the user's GrinMail/GrinHitsplats All Rights Reserved license.
- Catalog.lua contains only numeric item identifiers selected from locally available item data. It includes no prices, names, textures, source code or market records. The original extraction script and source AppHelper dataset are not distributed. These identifiers are factual references needed for interoperability; no ownership of game identifiers is asserted.
- Blizzard interface assets are referenced by path and resolved by the client, not copied into the ZIP. No fonts, music, character art or third-party libraries are bundled. Test dependencies remain external and are not shipped.
- No personal contacts, characters, SavedVariables, account identifiers or authentication material are included. Existing history stays on the user's machine.
- Source provenance is displayed and source switches are not joined. No claim that Auto always chooses the freshest cache. Auctionator support remains explicitly beta and needs live validation; no claims of comprehensive item coverage or guaranteed account safety.
- Final artifact hash and version are recorded in PUBLICATION_REVIEW.json after archive inspection. No known unresolved publication blocker identified; this review is not a guarantee of copyright clearance or moderator approval.

## Gallery review — December 4, 2026

Six author-supplied gameplay captures show browsing, selling, the standalone graph, the expanded graph, collection settings and appearance settings. The gallery uses PNG crops at native resolution. Opaque masks cover player names in the two selling captures. Graph values, fonts and controls come from the original captures. World of Warcraft game imagery belongs to Blizzard Entertainment. These files are project media outside the addon ZIP.

Checked the [CurseForge moderation policy](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies) and the [Blizzard Legal FAQ covering gameplay screenshots](https://www.blizzard.com/en-us/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq). The images illustrate the free addon in use. The author supplied the captures for publication. No additional third-party artwork or generated UI is included. Reviewed the final PNGs for readability, accurate representation and visible names.

| Gallery file | Reviewed SHA-256 |
| --- | --- |
| 01-browsing.png | f7248c870eb02cc906b2f5c0f3dbe1d10f847c7cdfd18a121bdb1048432d582e |
| 02-selling.png | 6b7cb52cf4c55fb9f89136f46bd4bd90b51e3818875d85d0d3a9df43be299891 |
| 03-standalone.png | f93394b9a57add15d920dd28e06a7f18548900a9a99f43eaed08a1851c6ce4cb |
| 04-expanded.png | 67b808ef361a5aa23277ed0d849619cfbe8ba1015c17a48c56be14c86cca0160 |
| 05-sources-and-history.png | 0519b55359aa3911166a99b41992fefdb6755217b5a0cdc1ba829ce7d60cfae7 |
| 06-appearance-and-shortcut.png | 7af91392942f47ece49f0aac5c5b786a78f3d2eb0c3fc3e7f5a502257b530cc8 |

## Beta publication review for 0.7.10-beta.3

Reviewed on December 4, 2026. The runtime revision is `4305b04bddf8ce1cd0052980c7ff390a6b7903d6`. The reviewed archive is `GrinPriceCharts-0.7.10-beta.3.zip`, SHA-256 `d1285fe2edd2350318f3473b9580d4328632467f9eb35bb23aea1ceb6aad75df`. The target is CurseForge Beta for WoW Forever 1.60.1.

Checked the [CurseForge Moderation Policies, revised October 22, 2026](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies), the [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534), the [Blizzard EULA](https://www.blizzard.com/en-us/legal/simple/2c72a35c-bf1b-4ae6-99ec-80624e1b429c/blizzard-end-user-license-agreement) and the [Blizzard legal FAQ](https://www.blizzard.com/en-us/legal/28d5ebbf-c245-4408-8ba9-043dd5f056bf/legal-faq). Checked the English project name and description against the release scope, GitHub support links, changelog and project media. The existing original 400 × 400 avatar and author-supplied gameplay gallery are unchanged. The gallery documents the addon's functionality and includes views from the earlier UI. No new promotional media accompanies this upload.

Inspected the ZIP entries, packaged manifest, license and release notes. Both packaged Lua 5.1 and 5.4 test runs passed. The project distributes readable code for free. It includes no ads, paid features, external game controls, credentials, SavedVariables or test dependencies. No outstanding issue was identified in this review.

The import and export feature transfers data through the player's clipboard on request. Graphs read local provider prices and user-initiated auction results. The packaged tests exercised name lookup, command aliases, history, providers, settings and two-PC transfers with 10,000 items on both Lua versions.

Rebuilt the 20,534-name English index from BetterBags - Forever v0.4.2 and matched its bytes against the packaged source. The upstream addon identifies M05final as its author and includes the MIT license. The copyright notice and full MIT terms appear in `GrinPrices/ItemNames.lua`, with the license exception in `GrinPrices/LICENSE.txt`. Blizzard item names and IDs identify items for interoperability. The ZIP includes no third-party textures, game descriptions or market data. [Upstream project and license](https://www.curseforge.com/wow/addons/betterbags-forever/license)

## Beta publication review for 0.7.11-beta.4

Reviewed December 5, 2026 for WoW Forever 1.60.1. The runtime commit is `7c7ada9`. The archive is `GrinPriceCharts-0.7.11-beta.4.zip`, SHA-256 `588288347f690dcdf9e0df5e4f0af7422a250594256d1a86ceb951d4700196a2`.

Read the current [CurseForge Moderation Policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies), [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534), [Blizzard EULA](https://www.blizzard.com/en-us/legal/2c72a35c-bf1b-4ae6-99ec-80624e1b429c/blizzard-end-user-license-agreement) and [Blizzard Legal FAQ](https://www.blizzard.com/en-us/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq). The free, readable addon displays instructions for the player to copy their own save file. The change introduces no external file access, game automation, purchase, advertising or tracking. The author dashboard description accurately identifies the supported game and price sources. Its project moderation notice is still active.

Inspected the manifest and all eleven archive entries against the prior beta. Only the TOC, Settings.lua and Transfer.lua changed. The new dialog and tests are project code. The name index retains M05final's full MIT notice, matched to the installed upstream license, and the package license retains its exception. [Upstream license](https://www.curseforge.com/wow/addons/betterbags-forever/license). The archive contains no account data, bundled textures, media, test files or price history. Reviewed the existing 400 × 400 original icon, six author-supplied screenshots and their recorded provenance. This upload adds no project media.

All history, provider, UI and transfer tests passed against files extracted from this archive on Lua 5.1 and 5.4. The UI tests exercised the automatic oversized-history guide, the manual guide, and returning to text transfer. No unresolved rights or policy issue was identified for this beta.

## Beta publication review for 0.8.0-beta.5

Reviewed December 10, 2026 (Toronto) for WoW Forever 1.60.1. Runtime commit `0b2f1c4`. The tested archive is `GrinPriceCharts-0.8.0-beta.5.zip`, SHA-256 `72e0593b33c33c77d96c3df6b3243153354a07c8ca4862715f4c94292cbf126d`.

- Checked the English project listing, category, original 400 × 400 chart icon, all six author-supplied screenshots and the changelog against the current moderation policy. Each screenshot matches its previously recorded SHA-256. The screenshots show the existing graph and settings. The release notes describe the new sharing controls. [Project listing](https://www.curseforge.com/wow/addons/grinpricecharts) · [CurseForge Moderation Policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies) · [Blizzard's screenshot FAQ](https://www.blizzard.com/en-sg/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq)
- Reviewed the free, readable Lua implementation and the WoW add-on and platform rules. Party offers are user-initiated, expire, check the current market and require recipient acceptance. Payloads contain item identifiers, timestamped price observations and their sources. Sending is paced and stops in combat or when group membership changes. The addon checks chat restrictions and provides a manually copied share code. [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) · [Blizzard EULA](https://www.blizzard.com/en-us/legal/simple/2c72a35c-bf1b-4ae6-99ec-80624e1b429c/blizzard-end-user-license-agreement) · [TSM's in-game addon API](https://support.tradeskillmaster.com/en_US/api-documentation/what-is-the-tsm-addon-api-and-how-do-i-use-it)
- Inspected all 12 archive entries. The new sharing implementation is original project code. The numeric catalog and English item index match the prior release byte for byte. Verified the packaged MIT notice against the installed upstream license and the exception in the project license. The archive ships no price database, account identifiers, artwork, fonts, third-party addon binaries or chat logs. [Upstream name index license](https://www.curseforge.com/wow/addons/betterbags-forever/license)
- Ran the history, provider, UI, clipboard transfer and two-player sharing tests on the unpacked ZIP with Lua 5.1 and 5.4. Tested consent, cancelled downloads, duplicate imports, simultaneous local collection, ruleset isolation, an empty Forever realm name and the copy-code fallback. Actual chat delivery between live clients still needs player testing. No outstanding publication issue was identified.

## Beta publication review for 0.8.1-beta.6

Reviewed December 16, 2026 (Toronto) for WoW Forever 1.60.1. Runtime commit `096b7138c5d9c7759c4807ac4318ec30968a02d2`. The archive is `GrinPriceCharts-0.8.1-beta.6.zip`, SHA-256 `17517ae1156028f8d4b92226caf868f32bdc12644d52540c3b4cec422fddd28b`.

- Read the [CurseForge Moderation Policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies) and reviewed the [project listing](https://www.curseforge.com/wow/addons/grinpricecharts), category, license, support links, beta metadata and changelog. The English description covers functionality and limits. Shopping and Selling support are functional changes. No promotions, external download links or duplicate projects are involved.
- Inspected the original 400 × 400 coin and graph avatar and the six author-supplied images in the [gallery](https://www.curseforge.com/wow/addons/grinpricecharts/gallery). The PNG hashes match the gallery record above. The captures illustrate actual existing features. Cropping and obscuring names preserve the depicted UI. No misleading AI showcase content, new media, or bundled graphics. The gallery credits Blizzard. [Blizzard screenshot FAQ](https://www.blizzard.com/en-sg/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq)
- Inspected all 13 package entries against the deployed local build and previous beta. Original Lua observes Auctionator's existing panels and changes layout. Auctionator, TSM and Blizzard code, assets, fonts and libraries are not bundled. Item IDs are factual references. The unchanged English name index includes the full matching M05final notice verified against BetterBags_Forever/LICENSE and the [upstream MIT license](https://www.curseforge.com/wow/addons/betterbags-forever/license). LICENSE.txt retains the MIT exception. No personal data, credentials, generated price history or new automatic sync modules are included.
- Checked the [Blizzard UI policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) and [EULA](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement). Free readable code, no gameplay control, automatic AH searches, purchases, posting, advertising or payment requests. The existing, user-initiated party sharing code is unchanged. The adapter checks panel visibility and forbidden frames, defers layout in combat and uses the existing auction ticker.
- Ran the unpacked ZIP under Lua 5.1 and 5.4. Shopping, Selling, tab changes, variants, scroll restoration, detaching, history, collection, transfers, providers, UI and manual sharing passed offline. In-game validation at different UI scales is pending and noted in the changelog. No unresolved publication blocker identified.

## Beta publication review for 0.9.0-beta.8

Reviewed December 16, 2026 (Toronto) for WoW Forever 1.60.1. Runtime commit `09fab75f6d53bc3d180a8a6c590403243e480111`. The archive is `GrinPriceCharts-0.9.0-beta.8.zip`, SHA-256 `bea4529be62671b0105c79ba5f2b7d658896def4f5aeb83c6a3fbb5dcf4b8d63`.

- Read the [CurseForge Moderation Policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies). Checked the [listing](https://www.curseforge.com/wow/addons/grinpricecharts), English description, Auction & Economy category, license, game version, beta channel, support links and changelog. This beta adds optional Price Sharing. The notes explain consent, visibility, limitations, a two-player test and where to send feedback. No duplicate upload, promotion or external download link is needed.
- Reviewed the original 400 × 400 coin and graph avatar and all six author-supplied [screenshots](https://www.curseforge.com/wow/addons/grinpricecharts/gallery). The PNG hashes match the gallery record. The captures show actual UI, with cropping and privacy masking. Blizzard is credited. No new or AI-generated showcase media is part of this update. [Blizzard screenshot FAQ](https://www.blizzard.com/en-sg/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq)
- Inspected all 15 ZIP entries. New Lua is original. The numeric catalog is factual. Verified the English index notice against BetterBags_Forever/LICENSE and the [MIT license](https://www.curseforge.com/wow/addons/betterbags-forever/license). LICENSE.txt preserves the exception. Client graphics are referenced in place. No third-party addons, binaries, fonts, artwork, price database, credentials, personal logs or account data ship in the package.
- Checked the [Blizzard UI policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534), [EULA](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement) and [TSM addon API](https://support.tradeskillmaster.com/en_US/api-documentation/what-is-the-tsm-addon-api-and-how-do-i-use-it). Free readable code, no gameplay control, automatic auction searches, posting, advertising or payment requests. Sharing starts off. It uses restricted social discovery and private addon replies, respects combat and chat restrictions, limits traffic and skips imported, peer and unknown-origin prices. A checksum detects corruption but cannot authenticate observations.
- The extracted package passed the offline Lua 5.1 and 5.4 suites including the visible labels, opt-in and group choices, no forwarding, interruption, storage limits, manual transfers, providers and chart UI. Actual delivery between live clients and localized friend matching need player testing. No unresolved publication issue identified.

## Beta publication review for 0.9.5-beta.13

Reviewed December 16, 2026 (Toronto) for WoW Forever 1.60.1. Runtime commit `ba88e129dcbb0cf0509dcd5e954f3dd8b92698b2`. The archive is `GrinPriceCharts-0.9.5-beta.13.zip`, SHA-256 `c979cc4add06f08edecab97612a3fbd3d0c52101243f1211afa1a740c61d0a63`.

- Read the [CurseForge Moderation Policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies). Checked the [project](https://www.curseforge.com/wow/addons/grinpricecharts), English metadata, Auction & Economy category, licensing, beta channel, game version and support links against the package. The [prior beta](https://www.curseforge.com/wow/addons/grinpricecharts/files/10350015) was 0.9.0-beta.8. The new notes cover the five runtime updates, explain the new graph and settings commands, describe opt-in testing and point to comments and issues.
- Reviewed the original 400 × 400 coin and graph avatar and six author-supplied [gallery images](https://www.curseforge.com/wow/addons/grinpricecharts/gallery). The captures match the recorded hashes, show real UI with cropping and privacy masking and credit Blizzard. No new or AI-modified showcase images ship with this update. See the [Blizzard screenshot FAQ](https://www.blizzard.com/en-sg/legal/c1ae32ac-7ff9-4ac3-a03b-fc04b8697010/blizzard-legal-faq).
- Verified all 16 ZIP entries against the runtime source and tested 0.9.5-local package. Only the TOC version differs from that package. The new search code is original. The numeric catalog and English index data are unchanged. The index retains the full BetterBags_Forever notice verified against its LICENSE and [MIT terms](https://www.curseforge.com/wow/addons/betterbags-forever/license). LICENSE.txt preserves the exception. Client textures are referenced in place. No other addons, binaries, fonts, media, credentials, logs, personal data or price databases are bundled.
- Reviewed the [Blizzard UI policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534), [EULA](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement), [conduct rules](https://eu.battle.net/support/en/article/42673) and [TSM API](https://support.tradeskillmaster.com/en_US/api-documentation/what-is-the-tsm-addon-api-and-how-do-i-use-it). Code is free and readable. Name searches use a local index and AH low reads loaded listings. No automated auction searches, posting, trading, ads or payment requests. Typing and bag previews do not request peer data.
- All 13 offline test groups passed on the unpacked ZIP under Lua 5.1 and 5.4, including Smart search, spacing, hover restoration, prices, settings, providers and transfers. Price Sharing defaults off, respects consent, market and group boundaries, combat and rate limits, and shares only locally collected TSM or Auctionator base-item prices. Imported, received and unknown-origin prices stay excluded. Checksums detect corruption without authenticating the source. Live two-player testing is pending and requested in the notes. No unresolved publication issue identified.
