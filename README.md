# Another Fishing Addon (AFA)

**Less clicking. More fishing.**

A lightweight, minimalist fishing companion for World of Warcraft Forever.

## Features

- One-button fishing: cast and reel in with the same manually triggered binding.
- Automatic fishing rod selection and restoration of your previous weapons when toggling fishing mode.
- Custom key bindings, auto-loot and fishing sound focus.
- Optional best-eligible-lure selection and application on your next manual fishing input.
- Session statistics, lure countdown and a persistent zone-based Fish Log.
- Personal observed drop rates and item quantities.
- Optional economy dashboard with vendor values and Auctionator cached auction-house estimates.

## Installation

Copy the `AnotherFishingAddon` addon folder into your WoW Forever `Interface/AddOns` directory. When updating, exit fishing mode and close WoW first. Keep your `WTF` folder to preserve account-wide preferences and per-character fishing history.

## Usage

- `F8`: toggle fishing mode (default).
- Mouse wheel down: cast or reel in (default). Each action requires its own manual input.
- `/afa`: open settings, or click the gear icon in the dashboard.
- Click a key binding in Options, press your desired key, then Save; or use `/afa key F`.
- Bindings and general preferences are shared across characters. Load your preferred character first after upgrading. Fish history and equipment snapshots remain per character.
- `/afa log`: open the Fish Log.

## Economy and fishing statistics

Auctionator is optional. Its locally cached prices provide estimates, not actual sales or profits. Missing prices are marked and coverage is displayed. The Fish Log records offered fishing loot; observed drop rates use recorded catches containing each item divided by all recorded catches in the selected zone. The figures are personal observations, not official game drop tables.

## Compatibility

- WoW Forever, interface 16001 (game version 1.60.1): v0.6.2 is the first stable release, tested in-game by the developer.
- Retail: not currently supported as a tested release.

AFA does not generate input or cast, reel in, or apply lures on a timer. No external program is required.

## Project status

v0.6.2 is the first stable release of AFA for WoW Forever, published on GitHub and CurseForge on 7 December 2026 (stable promotion). Future version tags trigger regular release uploads to CurseForge project 1852076; pushes to `main` validate and package the addon without publishing.

- [Download on CurseForge](https://www.curseforge.com/wow/addons/another-fishing-addon)
- [GitHub releases](https://github.com/derB3rt/AnotherFishingAddon/releases)
- [Changelog](CHANGELOG.md)
