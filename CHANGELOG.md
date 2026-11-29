# Changelog

## 0.1.11 - 2026-11-28 (beta)

- **Restart the game after updating** (a `/reload` is not enough): the addon now brings four font
  files of its own, and the game only sees new files after a restart.
- Combat log lines are measured in those fonts instead of the game's. Nobody sees them; they make it
  far less likely that another spell's line is as wide as an interrupt's, and a player who replaced
  the game's font files no longer changes anything. Not yet tried in game with this addon.
- The game does not always take the fonts at once: they are tried again once a second, up to thirty
  times, and the icons are built again when they are taken. If they never load, chat, a line
  under the bar and the minimap tooltip say so, and the addon goes on with the game's fonts.
- `/li log` says which fonts are in use.

## 0.1.10 - 2026-11-26 (beta)

- Fixed: after a warlock changed pets, the Spell Lock icon still waited for the old pet's line and
  never lit. Each pet now has its own place; the old pet's countdown runs out and goes.
- A player you cannot attack no longer gets places on the bar. A duel opponent gets them when the
  duel starts, without targeting again.
- Targeting a player whose class the game hides no longer builds every icon in one go: the first
  two are there at once and the rest follow over the next frames.
- Fixed: a name on an icon could run past the icon's edge when its place was used again for a
  spell with more names.
- After `/li log off` the minimap tooltip says "Combat log filter switched off: /li log on" instead
  of asking for a reload that does nothing.
- A changed filter that is not picked is put right and picked by one reload; setup waits for the
  game's filter table; a changed copy of the filter that is picked is reported by `/li log` and the
  minimap tooltip, never repaired.
- One failing use case no longer keeps an event from the others.
- The three-addon filter test is part of the check gate.

## 0.1.9 - 2026-11-26 (beta)

- When another combat log filter is picked, the addon cannot see enemy casts. It now puts that right
  by itself: at login it offers one reload that picks the "Interrupts" filter again, and `/li fix`
  does the same at any time. Nothing is changed in the middle of a session.
- LegacyInterrupts, LegacyECDC and LegacyIncomingCC share that filter and now handle it the same
  way: one dialog for all of them, none adds a second filter or undoes another's.
- A copy of the "Interrupts" filter made in the game's chat settings counts as the filter.
- The warning under the bar is two short lines that fit, with a "Fix (reloads)" button.

## 0.1.8 - 2026-11-26 (beta)

From a review of the whole code. Nothing in how an interrupt is recognised has changed.

- Fixed: "Show ready interrupts, dimmed" put eight icons of every class on the bar that could never
  light. It now dims only the interrupts of your target and focus, as it says.
- Fixed: a Lua error on every target change if the game hides the target's name.
- Fixed: `/li log off` did nothing while another combat log filter was picked, and taking the
  filter out could change which of your own filters was picked.
- The addon no longer saves anything about the players you target unless asked: `/li notes on`
  turns the width notes on. The commands for testing the addon are under `/li help dev`.
- "Creatures only" now says that creatures are not recognised yet.

## 0.1.7 - 2026-11-26 (beta)

- Fixed: an interrupt used within half a second after any enemy finished a spell with a cast time
  was not shown. That rule is for the text feed; the bar now gets every line.
- Seen in game: a rogue's Kick lit its icon with the four-font match of 0.1.6.

## 0.1.6 - 2026-11-26 (beta)

- The line an interrupt is expected to write is now built from the game's own combat log wording,
  the way the game builds it. The earlier copy was exact in one font and a pixel or two off in
  the other three, which is why four fonts lit nothing. With the game's wording an icon is
  matched in four fonts again; without it, in one as before. Not yet tried in game.
- `/li log off` leaves the combat log filter in place while LegacyECDC or LegacyIncomingCC is
  loaded: they use the same one.
- A combat log filter is judged right or wrong by one rule in LegacyInterrupts, LegacyECDC and
  LegacyIncomingCC. A filter built by a newer version of one of them is left alone; a filter whose
  line colours were changed is now put right at the next reload.

## 0.1.5 - 2026-11-26 (beta)

- An icon is lit by the line's width in one font again, the way it was last seen working. With
  four fonts an enemy's Counterspell did not light (one duel; why is not yet known). The four
  widths are still measured and saved, to find out.
- `/li check` lights your target's interrupt on the bar as a test, without needing an enemy cast.

## 0.1.4 - 2026-11-26 (beta)

- A minimap button: options, lock or unlock the bar, sample icons, and a tooltip that says whether
  the combat log filter is ready.
- A line is now matched in four fonts. With two, Execute could still light Pummel's icon and
  Shield Slam could light Shield Bash's.

## 0.1.3 - 2026-11-26 (beta)

- Fixed: an interrupt's icon could light for a different spell (Feral Charge when a druid changed
  form). A line now has to match far more exactly, and in two different fonts at once.
- Fixed: Feral Charge was looked for under the wrong name and could not be recognised.
- `/li audit` lists the spells whose names are as wide as an interrupt's.

## 0.1.2 - 2026-11-26 (beta)

- An icon that is counting down stays when you change target, until its cooldown is over.

## 0.1.1 - 2026-11-26 (beta)

- Fixed: nothing showed for players whose own combat log filters were set up differently (for
  example without brackets around names). The addon's filter now has its own fixed text settings,
  and puts them back, with one reload, if they are changed or come from an older version.
- A warlock's Spell Lock is recognised while their felhunter is in sight (it is the pet that casts).
- A missed or resisted interrupt shows too: the game writes its "cast" line either way.

## 0.1.0 - 2026-11-26 (beta)

- The bar: icons with a cooldown swipe, moved by a handle (`/li unlock`), with settings for size,
  columns, padding, grow direction, names, unused interrupts, and where it shows. `/li test` fills
  it. It does not detect interrupts yet.
- Each player who used an interrupt gets an own icon; the name shows when the same interrupt is on
  the bar twice (`/li names auto`, the default), always or never.
- Options panel under Options > AddOns > LegacyInterrupts (`/li`): every setting, which interrupts
  are on the bar, test and reset buttons.
- Choose whose interrupts get on the bar: players, creatures or both (`/li track`).
- `/li proto`: a prototype window that recognises an interrupt from a cast event whose spell the
  client keeps hidden.
- Enemy instants are listed as text under the bar, with their age, once `/li log on` is set up
  (`/li feed`, `/li feedrows`, `/li feedtime`).
- The addon adds its combat log filter for enemy spell casts by itself on the first login and
  offers the one reload it takes. `/li log off` removes it, `/li log on` brings it back.
- When your target or focus uses their interrupt, its icon appears on the bar with a countdown and
  their name, and disappears when it is ready again. Also for interrupts that hit nothing. English
  clients only; see the README for the limits.
- `/li probe` records what the Forever client reports to addons around interrupts: cast events,
  power changes of the target, damage on you, combat log lines, loss of control, auras, and which
  events the client refuses. `/li mark <note>` notes a moment.
