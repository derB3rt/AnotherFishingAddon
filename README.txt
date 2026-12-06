v0.6.2 - Keybinding and character quality of life (Forever, Interface 16001)
- Click a binding, press a key / wheel / side button, then Save. Escape cancels.
- Rebinding is supported while fishing outside combat and equipment transitions.
- First character loaded after upgrading seeds account-wide preferences. Character fishing history and equipment remain separate.
- In-game testing pending. Slash commands remain available.

v0.6.1 - Release infrastructure (Forever, Interface 16001)
- Release metadata and documentation only; gameplay code and assets unchanged from v0.6.0.

v0.6.0 - Economy Update (Forever, Interface 16001)

- Optional economy HUD (enabled by default; toggle using Options).
- Vendor value, Auctionator cached AH estimate, session duration, hourly rates,
  estimated AH value per catch. Hourly rates start after 60 seconds.
- Fish Log displays selected-zone/all-zone totals and average per recorded catch,
  including existing journal data. Values are recalculated using current cached
  prices, not historical sales. Missing prices never silently count as known;
  ~ marks partial totals and priced-unit coverage is displayed. No AH scans,
  network access, actual sale tracking, costs, fees or profit calculations.
- Auctionator is optional: manually scan the AH in Auctionator to obtain prices.
  Without its data, AH estimates are unavailable. Vendor data uses item info.
- Counts offered loot, not confirmed inventory receipts, consistent with Fish Log.
- Existing bindings, equipment handling, lure logic and saved data retained.
- Leave fishing mode, close WoW, replace only the addon folder; keep WTF.
- v0.5.2 passed all 5 user-reported in-game UI tests. v0.6.0 passed all 12 user-reported in-game economy checks.

v0.5.2 - Compact Options (Forever, Interface 16001)

- Options moved to a gear icon in the top-right of the HUD, with hover highlight
  and tooltip. The same Options window opens or closes on click. /afa still works.
- Fish Log centered in the footer. Existing fishing, loot, equipment, lure and
  statistics code unchanged. Same SavedVariables, so keep WTF to retain data.
- v0.5.1 passed all 14 user-reported in-game tests; v0.5.2 visual test pending.
- Validation: Lua 5.4 syntax and ZIP integrity checked; not tested in WoW.

v0.5.1 - Lure & Options Update (Forever, Interface 16001)

- Options button next to Fish Log on the HUD; /afa still works.
- Missing lure: amber None timer and a chat warning once per missing-lure period.
  Fishing is allowed without a lure.
- Auto-apply best lure is OFF by default. Change it in Options at any time outside combat;
  the checkbox saves immediately. Changing key bindings still requires exiting fishing mode.
- With Auto-apply enabled, the next manual fishing input applies the strongest eligible
  supported consumable in the bags (highest skill bonus, not duration or gold value).
  The next separate input casts. No timer or event applies a lure or casts a line.
- Supported IDs: 6533 (+100), 6532 and 7307 (+75), 291005 (+60), 6530 and 6811 (+50),
  6529 and 268880 (+25). Unknown consumables and equipment-use effects are not used.
  If base Fishing rank cannot be read, only no-requirement lures are considered.
- A current temporary main-hand enchant is treated as an active lure; it is not overwritten.
- If application is not confirmed, the normal cast binding is restored, and automatic
  lure attempts pause until a successful manual application is observed, fishing mode is
  restarted, or Auto-apply is switched off and on. If a targeting cursor remains, press Esc.
- If no eligible lure is available, the normal cast binding remains. Existing settings and
  Fish Log data remain in AnotherFishingAddonDB (keep WTF, replace only the addon folder).
- Validation: Lua 5.4 syntax checks and mocked state-transition tests passed. Real Forever
  secure macro execution, input phase behavior, gear, warnings and visual layout not tested.
- Install: leave fishing mode, close WoW, replace AnotherFishingAddon folder, restart.

v0.5.0 - Fishing Journal (Forever, Interface 16001)

- Fish Log button beside the fishing binding; /afa log works outside fishing mode.
- Automatically records zone, item quantities and catch occurrences from fishing loot windows while AFA is active. Includes fish and other item drops.
- Use the zone arrows to browse logged zones or All zones. Use bottom arrows for pages.
- Drop rate = catches containing item / recorded catches, not quantity / total items. One catch may contain multiple items. Rates are empirical and may mix different water types, skills and pools. Failed casts are not counted.
- Observes offered loot, not confirmed bag acquisition. Unresolved item snapshots are skipped and counted separately. No historical backfill; data is saved per character through the existing SavedVariables.
- Does not activate the Find Fish minimap tracking spell.
- Existing bindings, equipment switching and HUD logic retained.
- Update: exit fishing mode, close WoW, replace the AnotherFishingAddon folder; keep WTF to preserve settings.
- Client testing of the new log is pending.

Previous documentation follows:

ANOTHER FISHING ADDON (AFA) - 0.4.2 FOREVER
Less clicking. More fishing.

INSTALL
Exit WoW completely. Remove or move the old ForeverFisher folder out of AddOns.
Keep the v0.3.1 ZIP as a rollback. Do not remove the old addon while fishing mode is active: exit it first.
Copy the AnotherFishingAddon folder into Interface/AddOns of your actual Forever installation.
Enable AFA in the character selection AddOns list. If the interface is newer, check the actual build before enabling out-of-date addons.

USAGE
F8: enable/disable fishing mode. Mouse wheel down: cast or reel in. Each action needs its own manual input.
/afa opens settings. Edit the key names and click Save, while inactive/out of combat.
/afa key F (or SPACE, MOUSEWHEELDOWN, BUTTON4, etc.) changes the fishing key.
/afa togglekey F8 changes the mode toggle. Keys must differ. Defaults restores F8 and wheel down.
The toggle key remains reserved while AFA is loaded; the fishing key is borrowed only while active.
/afa status shows current mode. /afa pole ITEMID or /afa pole auto selects a Forever rod preference.
/afa reset discards the saved equipment snapshot; use only after manually restoring equipment.

CLIENT DIFFERENCES
Forever: same gear workflow as 0.3.1, automatic rod selection and weapon restoration.
Retail: does not change weapons; use the built-in profession equipment slot and equip your rod yourself.
Retail lure timer is N/A (not implemented). Catch counts depend on the client's fishing loot event support.
The HUD is retained with new branding and dynamic key labels. Settings are per character; old HUD positions/preferences do not migrate automatically.
No external programs, no timed casts, no automated inputs. Catch rate is extrapolated from session loot events, not individual fish.

TEST STATUS
0.3.1 was tested by the user on Forever. 0.4.2 has not been run in WoW. 0.4.0 and 0.4.1 were reported incompatible on Forever.
Test the defaults first, then /afa key F; verify casting, reeling, loot, gear restoration, key restoration, settings persistence, and combat behavior.
Retail is experimental: check spell, channel detection, loot count, and binding restoration separately.
If needed: /console scriptErrors 1 and /reload. Send the exact Lua error.

CHANGELOG
0.4.2: Forever-only distribution with a single TOC interface 16001, matching the successful 0.3.1 declaration. Lua unchanged. Retail requires a separate distribution and in-game validation.
0.4.1: Use a single shared TOC with Forever and Retail interface numbers to avoid client-specific TOC selection conflicts. Lua unchanged.
0.4.0: Rename; English settings window; per-character configurable toggle and fishing key; Retail branch and TOC; dynamic HUD labels; original manual gameplay preserved.
