# Changelog

## 0.1.0 - unreleased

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
- `/li log on` adds a combat log filter for enemy spell casts (after a `/reload`); `/li log off`
  removes it.
- `/li probe` records what the Forever client reports to addons around interrupts: cast events,
  power changes of the target, damage on you, combat log lines, loss of control, auras, and which
  events the client refuses. `/li mark <note>` notes a moment.
