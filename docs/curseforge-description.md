# RangeCheck

Stop casting into thin air. RangeCheck marks every action button whose spell can't reach your current target, right on the bar, and adds a range indicator that fills as you close in, in the style you prefer. Each spell uses its own range, so your 30-yard nuke and your melee strike light up independently.

## Button styles

- **Tint** (default): the icon turns your chosen colour
- **Border**: a coloured glow around the button, icon left untouched
- **Dim**: the icon greys out and fades
- **Range**: the icon greys out and shows the spell's max range in yards, so you know how far to close
- **Off**: buttons are left alone, if you only want the range indicator

Inside a spell's **minimum range**, like Charge in melee, the button goes grey and shows the range it needs ("8+"). Your out-of-range colour only ever means "too far".

## Range indicator

An on-screen indicator fills as you close in on your target and tells you how close you are (e.g. within 25 yd). Pick the style that suits you:

- **Arc**: a slim curved bar under your character
- **Gauge**: a vertical bar with yard marks beside it
- **Ring**: a reticle ring that closes as you approach
- **Nameplate**: chevrons that light up under your target's nameplate

In every style it's **red** when nothing on your bars can reach, **gold** when some spells can, and **green** when everything can. **Gold notches** mark the range of each spell on your action bars.

- **Choose what the bar covers:** set the distance where it's empty and where it's full, like 10 to 0 yards for melee or 40 to 0 for a caster, or leave it on automatic. Saved for each character
- Show it only when you have a target (default), only in combat, or at all times. It hides for corpses and for NPCs you can't cast on
- Target a party or raid member out in the world and it shows their exact distance
- Prefer a band like 20-25 yd? Choose it under Range Indicator > Distance as
- **Live estimate (beta, optional):** a number like ~23 yd that counts down as you move. Usually within a yard or two. Turn it on under Range Indicator > Distance as
- See it live in the options at any distance, then resize it or drag it anywhere

## Custom notches

Mark the distances that matter to you, like 20 yd for Fire Blast, 35 yd for Fireball, or 8 yd to find a Hunter's dead zone in PvP.

- Add a distance and an optional label; it appears as a cream notch on the range indicator
- Switch each notch on or off, so you can keep situational ones (like PvP) ready without cluttering the indicator
- Saved per character, up to 8 notches

## Choose your spells

Melee player? Switch the **Spells** tab to **Only spells I choose** and pick just the abilities you care about, like Charge, Throw and your main attack. Tick them in the list, or press **Pick from my bars** and click the buttons themselves. The button tinting and the range indicator then follow only those spells. Spells are matched by name, so every rank counts, and your picks are saved per character. Want your choices to steer only the range indicator? Turn on **Still mark every button**. Everyone else can leave it on **All spells**, the default.

Macros work too. RangeCheck reads which spell a macro casts, and modifier macros follow your keys: with `/cast [nomod:shift] Concussive Shot` and `/cast [mod:shift] Wing Clip` on one button, holding Shift switches the check to Wing Clip.

## Options

Everything is set up in **Esc > Options > AddOns > RangeCheck**, in three tabs (Buttons, Range Indicator, Spells). No commands to learn.

- Pictures of every style, and a live preview you can slide from far to near
- Three colour sets: standard, colour-blind friendly (orange, white and blue), or your own
- Turn RangeCheck on or off without disabling the addon

Prefer typing? `/rangecheck` opens the options, `/rangecheck tint` (or `border`, `dim`, `range`) switches the button style, and `/rangecheck arc` (or `gauge`, `ring`, `nameplate`) switches the range indicator.

## Works with your bars

RangeCheck works on Blizzard's default bars and on **Bartender4**, **Dominos** and **ElvUI**. Buttons added later (new bars, bar paging) are picked up automatically, and your bar addon's own icon colours are restored exactly when a spell comes back into range.

Tip: Bartender and ElvUI have their own out-of-range colouring. If you use RangeCheck's Border, Dim or Range style, set their out-of-range indicator to "None" so the two don't stack.

## About distances

WoW doesn't tell addons the exact distance to an enemy, only whether a spell or item would reach. RangeCheck uses the bundled LibRangeCheck-3.0 library (the same one WeakAuras and ElvUI use) to narrow it down, and tells you the closest range you're already inside. Party and raid members are the exception: outside dungeons, raids and battlegrounds, the game gives their real distance.

## Details

- Works on the default bars, Bartender4, Dominos and ElvUI, including macros that cast a spell
- Keeps the normal "not enough mana" and "unusable" colours when a spell is back in range
- Safe in dungeons: handles the game hiding target information inside instances
- No setup needed. Install it and it works

## Credits

Distance estimates by [LibRangeCheck-3.0](https://www.curseforge.com/wow/addons/librangecheck-3-0) (MIT licence), bundled.

Bugs or suggestions? Leave a comment, or open an issue on [GitHub](https://github.com/PhearsumDev/range-check). `/rangecheck debug` prints what RangeCheck sees, which helps a lot.
