# Changelog

## v0.6.2 — Keybinding and character quality of life

- Keep the options background anchored to the full window so footer buttons remain inside the panel.

- Change fishing and toggle bindings during an active session outside combat and equipment transitions.
- Click a binding, press a keyboard key, scroll the wheel or press a supported mouse side button, then Save. Escape cancels capture.
- Clear previous overrides when switching keys; restore the old binding if rebinding fails.
- Show saving feedback and warn about existing base-game bindings.
- Share key bindings, dashboard position, economy visibility and lure preference across characters. The first character loaded after upgrading seeds shared preferences from its previous settings.
- Preserve per-character Fish Log, equipment snapshots and other character data. Existing fishing actions still require manual input.
- Forever interface 16001. In-game verification pending.

## v0.6.1 — Release infrastructure

- Prepared the first automated CurseForge beta upload through GitHub Actions.
- Updated release metadata and documentation.
- No changes to fishing behavior, UI, saved variables or economy calculations. Forever interface 16001 remains supported.

## v0.6.0 — Initial public beta / Economy Update

- Added optional economy statistics: vendor value, Auctionator cached auction-house estimates, price coverage, hourly estimates and average value per catch.
- Added session duration and zone-level loot valuation.
- Preserved the compact dashboard, customizable fishing binding, equipment switching, lure management, Fish Log, observed drop rates and saved history.
- Forever interface 16001; Auctionator is optional. Retail is not yet a tested release.
- All 12 user-reported regression checks passed on WoW Forever.

## v0.5.2 — Compact UI

- Moved options into a gear icon and centered the Fish Log button.
- All five user-reported UI checks passed.

## v0.5.1 — Lure and Options

- Added missing-lure warning and optional strongest eligible lure selection on manual input.
- Added direct access to options.

## v0.5.0 — Fishing Journal

- Added persistent zone-based loot tracking, observed drop rates and Fish Log.

## v0.4.2 — Forever compatibility

- Restored the single Forever interface declaration and verified custom bindings, equipment switching and the English dashboard.
