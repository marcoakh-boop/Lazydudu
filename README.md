# LazyDudu

A one-button Feral Druid rotation helper for **Turtle WoW** (1.12 vanilla client). Supports both **Bear Tank** and **Cat DPS** specs, automatically detecting your current shapeshift form.

## Features

- **Form-aware**: same keybind/macro works in Bear Form and Cat Form
- **Smart cooldown management**: tracks spell cooldowns to optimize rage/energy spending
- **Debuff tracking**: uses pfUI's `libdebuff` (nampower-backed) for accurate target debuff durations
- **Configurable thresholds**: Maul and Swipe rage thresholds adjustable via config panel
- **Minimap button**: drag-able icon for quick config access
- **Debug mode**: detailed rotation logging to chat for troubleshooting

## Requirements

- [Turtle WoW](https://turtle-wow.org/) client with **nampower.dll**
- [pfUI](https://github.com/shagu/pfUI) (provides `libdebuff` for debuff duration tracking)

## Installation

1. Download or clone this repository into your `Interface/AddOns/` folder
2. Ensure the folder is named `LazyDudu`
3. Restart the game (new addons are not detected on `/reload`)

## Usage

### Macro
```
/lazydudu
```
Create a macro with `/lazydudu` (or `/ldd`) and spam it. The addon detects your current form and runs the appropriate rotation.

### Keybinding
Open **Key Bindings** in the game menu, find the **LazyDudu** section, and bind a key to the rotation.

### Slash Commands

| Command | Description |
|---------|-------------|
| `/lazydudu` | Run rotation (same as keybind) |
| `/lazydudu config` | Open/close config panel |
| `/lazydudu debug` | Toggle debug output |
| `/ldd` | Short alias for `/lazydudu` |

## Bear Tank Rotation

Priority order:

1. **Savage Bite** (25 rage) - cast on cooldown
2. **Maul** (7 rage) - queue next-attack if not already queued (skips if already active, falls through to Swipe)
3. **Swipe** (15 rage) - fires alongside queued Maul when rage is sufficient

### Smart Rage Management
When Savage Bite's cooldown has more than 2 seconds remaining, Maul and Swipe rage thresholds are reduced by 10. This prevents wasting rage while your main ability is unavailable.

### Maul Queue Detection
The addon scans action bar slots via `IsCurrentAction()` to detect if Maul is already queued as a next-attack. If it is, Maul is skipped and execution falls through to Swipe, allowing both abilities to work together.

### Configurable Thresholds
- **Maul min rage** (default: 35) - minimum rage before Maul is queued
- **Swipe min rage** (default: 50) - minimum rage before Swipe is cast

## Cat DPS Rotation

Designed around the **Carnage 2/2** talent: Ferocious Bite has a 20% chance per combo point spent to refresh active Rake and Rip effects and grant a bonus combo point.

Priority order:

1. **Tiger's Fury** (30 energy) - keep buff up always (+50 physical damage, +energy regen, 18s)
2. **Rake** (35 energy) - apply bleed if missing on target (9s duration)
3. **Rip** (30 energy, 4+ CP) - apply bleed if missing on target (duration scales with CP)
4. **Ferocious Bite** (35 energy) - main finisher, refreshes bleeds via Carnage
   - **4+ CP** if a bleed is about to expire (< 4s) for urgent refresh
   - **5 CP** otherwise (100% Carnage refresh chance)
5. **Rake** (35 energy) - refresh if expiring (< 4s) instead of Claw (also builds CP, costs less energy)
6. **Claw** (40 energy) - filler CP builder (+10% damage per bleed on target)

### Rotation Flow
1. Open with Tiger's Fury
2. Apply Rake and build CP with Claw
3. Apply Rip at 4+ CP
4. Once both bleeds are up, Claw into Ferocious Bite - Carnage keeps bleeds rolling
5. Only manually reapply Rake/Rip if they fall off completely

## File Structure

```
LazyDudu/
  LazyDudu.toc       - Addon metadata and saved variables
  LazyDudu.xml        - Frame definitions and script loading order
  LazyDudu.lua        - Core: config, minimap button, slash commands, form dispatcher
  FeralBear.lua       - Bear Tank rotation module
  FeralCat.lua        - Cat DPS rotation module
  Localization.lua    - Spell names and UI strings (English)
  Bindings.xml        - Key binding definitions
```

## License

MIT
