# Range Check

**Stop casting into thin air.**

**[Download Range Check on CurseForge](https://www.curseforge.com/wow/addons/range-check)**

RangeCheck is a World of Warcraft: Forever addon that marks every action button whose spell can't reach your target, and shows how far away that target is.

## Features

- **Marked buttons:** out-of-range spells are tinted, bordered, dimmed, or show their range in yards, in any colour you like
- **"Too close" looks different:** inside a minimum range, like Charge in melee, the button goes grey and shows the range it needs
- **Range indicator:** an arc, gauge, ring or nameplate marker that fills as you close in. Red when nothing reaches, gold when some spells do, green when they all do
- **A bar that fits your class:** set its max and min distance, like 10 to 0 yards for melee, or let it work them out
- **Only the spells you care about:** tick them in a list, or click them on your bars. Handy for melee
- **Macros:** RangeCheck works out what a macro casts, and follows `[mod]` lines while you hold the key
- **Custom notches:** mark your own distances, like 8 yd for a Hunter's dead zone
- **Your colours:** standard, colour-blind friendly, or your own
- **Live preview:** see every change in the options, at any distance
- **Works with your bars:** Blizzard's own, Bartender4, Dominos and ElvUI

## Installing

1. Install [Range Check from CurseForge](https://www.curseforge.com/wow/addons/range-check). The CurseForge app keeps it up to date for you. If you download the zip there instead, copy its `RangeCheck` folder into `World of Warcraft\_forever_\Interface\AddOns\`.
2. Fully restart the game. `/reload` doesn't pick up new files.

There's nothing to set up. The options are in Esc > Options > AddOns > RangeCheck.

## Commands

| Command | What it does |
| --- | --- |
| `/rangecheck` | open the options |
| `/rangecheck on`, `off` | switch RangeCheck on or off |
| `/rangecheck tint`, `border`, `dim`, `range` | how out-of-range buttons look |
| `/rangecheck arc`, `gauge`, `ring`, `nameplate` | the range indicator's style |
| `/rangecheck debug` | what RangeCheck sees right now, for bug reports |

## About distances

The game doesn't tell addons how far away an enemy is, only whether a given spell or item would reach. RangeCheck uses [LibRangeCheck-3.0](https://www.curseforge.com/wow/addons/librangecheck-3-0) to ask that question many times over, which narrows it down to "within 25 yards". An optional beta estimates a live number between those steps. Party and raid members are the exception: out in the world, the game gives their real distance, so RangeCheck shows it.

## Game versions

Built for World of Warcraft: Forever. The TOC also lists Classic Era and current retail, which get much less testing.

## Reporting a bug

Open an issue and say what went wrong and which spell it was. Target something, type `/rangecheck debug`, and include what it prints.

## The code

The addon is in `RangeCheck/`:

| File | What's in it |
| --- | --- |
| `RangeCheck.lua` | reading your bars and macros, range checks, marking buttons, and the range indicator |
| `Options.lua` | the options tabs and preview, picking spells from your bars, and moving the indicator |
| `Events.lua` | starting up, the regular check, and the commands |
| `Libs/` | LibStub and LibRangeCheck-3.0, by their own authors. LibRangeCheck has one small change so it copes with target info the game hides in dungeons |

The tests run the addon's real code against a small stand-in for the game:

```
pip install lupa
python3 test/run.py
```

[Changelog](CHANGELOG.md)
