# Changelog

## 1.13.0

**Options**

- **New options panel.** Three tabs instead of four, pictures of every style, and a live preview of the range indicator that you can slide from far to near. Your settings carry over
- **Choose what the bar covers.** Set the distance where it's empty and where it's full, like 10 to 0 yards for melee. Saved for each character, or leave it on Automatic
- **Colours:** Standard, Colour-blind (orange, white and blue) or My own, which now covers all three colours
- **Show it** always, with a target, or only in combat
- **Move it** hides the options while you drag the range indicator into place
- Buttons can be left alone with **Off**, if you only want the range indicator
- **Still mark every button** (Spells tab): your chosen spells only steer the range indicator

**In game**

- **"Too close" has its own look.** Inside a spell's minimum range, like Charge in melee, the button goes grey and shows the range it needs, like "8+". Red now only means "too far"
- **One clear distance:** "within 25 yd" instead of "20-25 yd", and "45+ yd" instead of "45-100 yd". You can switch back under Distance as
- **Real distances for your group.** Target a party or raid member out in the world and you get the exact yards. The game doesn't allow this for enemies, or in dungeons, raids and battlegrounds
- The range indicator hides for corpses, for yourself and for NPCs you can't cast on
- Far less work in the background, and almost none with nothing targeted
- `/rangecheck debug` prints what RangeCheck sees, for bug reports, and `/rangecheck off` and `on` switch it off and on

**Fixes**

- "Pick from my bars" closed itself the first time you used it
- The Spells tab ran past the bottom of the options window
- Macros didn't list a spell you'd just learned until you reloaded

This version adds new files, so restart the game after updating. `/reload` isn't enough.

## 1.11.0

- **Macros now work properly.** Buttons holding a macro (like `/cast Throw`) weren't always range-checked on Forever. RangeCheck now works out which spell a macro casts, and checks that spell's range itself when the game won't
- **Modifier macros follow your keys.** For a macro like `/cast [nomod:shift] Concussive Shot` / `/cast [mod:shift] Wing Clip`, the button tint and the range indicator switch to Wing Clip while you hold Shift
- The **Spells** tab lists every spell in your macros, so you can tick one branch of a modifier macro and not the other
- New **Pick from my bars** button on the Spells tab: click buttons on your action bars to add or remove them from your list. Press Escape or Done to finish (it also stops if combat starts)
- Weapon abilities such as Throw and Shoot are listed even when the game says they have no range requirement

## 1.10.0

- New **Spells** tab: choose which spells RangeCheck checks. Pick **All spells** (the default, as before) or **Only spells I choose**, then tick the spells you want one at a time
- Great for melee: tick Charge, Throw and your main attack, and the range indicator and button tinting follow just those
- Spells are matched by name, so every rank of a spell counts
- Saved per character

## 1.9.0

- HD range indicator: the Arc, Gauge and Ring are now drawn with smooth, high-resolution artwork instead of dots and lines
  - Recessed track with a gold rim, a glowing fill with a sheen, and a bright head marking the current distance
  - The Arc fills smoothly at any distance, and the Ring's segments fade in one at a time as you close in
  - Notches are now diamonds; ones you haven't reached yet are dimmed
  - Distance shown as a large number with a small "yd"
- New beta option: **Estimated yards**. Shows a whole number like "~23 yd" instead of a band like "20-25 yd", worked out as you move. Usually within a yard or two, and never outside the real band
  - Off by default. Turn it on in Options > AddOns > RangeCheck > Range Indicator > Display > Estimated yards (beta)
  - A one-time message on login introduces it, with a button to turn it on

## 1.7.0

- New option: **Only show with a target** (on by default). Turn it off to keep the range indicator on screen at all times; with nothing targeted it shows empty with "No target" and your custom notches
- Found in Options > AddOns > RangeCheck > Range Indicator > Display

## 1.6.0

- The range arc is now a range indicator with four styles to choose from:
  - **Arc**: curved bar under your character
  - **Gauge**: vertical bar with yard marks
  - **Ring**: reticle ring that closes as you approach
  - **Nameplate**: chevrons under your target's nameplate (uses your saved spot when nameplates are off)
- Pick a style in Options > AddOns > RangeCheck > Range Indicator, or with `/rangecheck arc`, `gauge`, `ring` or `nameplate`
- Notches, labels, colours, size and position work the same in every style

## 1.5.0

- Now works with Bartender4, Dominos and ElvUI action bars, as well as the default bars
- The range arc's colours and automatic notches now use the spells on whichever bars you use
- Out-of-range markers no longer flicker when your bar addon recolours its buttons, and each button's own colour is restored exactly when it comes back into range

## 1.4.1

- Fixed a Lua error in dungeons ("cannot be indexed with secret keys") caused by the game hiding target IDs inside instances
- The range arc now falls back to your action bar spells if the distance library ever fails, instead of showing errors

## 1.4.0

- Redesigned options panel in the standard addon style: Buttons, Range Arc and Custom Notches tabs with grouped settings
- Custom notches: add your own distances with labels (e.g. 8 yd dead zone), toggle each on or off, saved per character
- Option to hide the automatic notches from your action bars
- Notch labels shown on the arc (can be turned off)
- Distance reading moved inside the arc

## 1.3.0

- Range arc is much more precise: distance now shown in bands of a few yards (e.g. 25-28 yd) instead of large steps
- Arc fill moves smoothly with the distance to your target
- Arc now works even with no ranged spells on your bars
- Uses LibRangeCheck-3.0 (bundled) for distance estimates

## 1.2.0

- New range arc: a curved bar under your character that fills as you close in on your target
- Arc turns gold when some spells reach and green when everything on your bars does
- Notches on the arc mark the range of each spell on your bars
- Shows the distance band to your target (e.g. 20-30 yd)
- Arc can be turned off, moved, resized and reset from the options panel

## 1.1.0

- New options panel under Options > AddOns > RangeCheck, so no slash commands are needed
- Pick your own out-of-range colour (applies to Tint, Border and Range styles)
- Live preview of the selected style in the options panel
- Enable/disable toggle
- `/rangecheck` now opens the options panel
- Addon icon shown in the addon list

## 1.0.0

- Initial release
- Four out-of-range styles: tint, border, dim, range
- `/rangecheck` slash command, with the chosen style saved between sessions
- Supports all default action bars and spell macros
