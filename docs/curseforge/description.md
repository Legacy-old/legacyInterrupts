# LegacyInterrupts

**See when an enemy's interrupt is on cooldown.** When the enemy player you have targeted or
focused uses Kick, Counterspell, Pummel or another interrupt, its icon appears on a small bar with
a countdown and the player's name. When the interrupt is ready again, the icon disappears.

An interrupt tracker for WoW Forever, in the spirit of OmniBar.

> **Beta.** Seen working in duels against a mage (Counterspell). The other classes are built the
> same way and need testers. English game clients only.

## What you get

- **A countdown per interrupt**, on the icon, with the caster's name underneath.
- **Interrupts that hit nothing count too.** Used on a cast, used on nobody, missed or resisted:
  the cooldown starts either way, and so does the icon.
- **The icon stays when you change target**, until its countdown is over.
- **No setup.** On first login the addon asks for one reload. After that it just works.
- **An options panel**: icon size, columns, spacing, grow up or down, names on or off, which
  interrupts to track, where the bar shows (world, battlegrounds).
- **A minimap button**: left-click for the options, right-click to lock or unlock the bar. Its
  tooltip tells you whether everything is ready.

## Interrupts tracked

| Class | Interrupt | Cooldown |
|---|---|---|
| Rogue | Kick | 10 s |
| Warrior | Pummel, Shield Bash | 10 s, 12 s |
| Mage | Counterspell | 30 s |
| Shaman | Earth Shock | 5 s |
| Druid | Feral Charge | 15 s |
| Priest | Silence | 45 s |
| Warlock | Spell Lock (felhunter) | 30 s |

Cooldowns are the untalented ones.

## Getting started

1. Install, log in, and press **Reload** in the dialog that appears. The addon adds a combat log
   filter named "Interrupts" and picks it for you.
2. Target or focus an enemy player.
3. When they use their interrupt, the icon shows on the bar.

`/li` opens the options. `/li unlock` shows a handle to drag the bar, `/li lock` hides it.
`/li test` puts sample icons on the bar so you can place and size it.

## Good to know

- **Keep the "Interrupts" filter picked** in your Combat Log chat tab. If you click another filter
  there, a yellow line under the bar tells you; click **Interrupts** to switch back. While it is
  picked, that chat tab shows enemy casts in bright colours.
- **The enemy has to be your target or focus** at the moment they use the interrupt.
- An interrupt aimed at **another player** than you is not recognised yet. Aimed at you, or at
  nothing, is.
- **Spell Lock** is cast by the felhunter, so it is recognised only while the pet is in sight when
  you target or focus the warlock.
- In a fight with many enemies casting, a running icon can be forgotten before its countdown ends.
- Very rarely another instant spell can light an interrupt's icon by mistake. If you see a wrong
  icon, please report which spell the enemy used.

## How it works

WoW Forever does not let addons read the combat log or other players' spells directly. The game's
own Combat Log chat tab still writes a line for every enemy cast, so LegacyInterrupts sets up a
filter for those lines and lets the game's own drawing recognise the one that is an interrupt. It
uses only what the game offers to addons and never works around a protected action.

## Feedback

This is a beta: reports are what it needs most. Tell me the class and interrupt, whether it was
used on you, on someone else or on nothing, and what the bar showed.
