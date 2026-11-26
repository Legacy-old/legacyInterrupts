# Changelog

## 0.1.0 - unreleased

- The bar: icons with a cooldown swipe, moved by a handle (`/li unlock`), with settings for size,
  columns, padding, grow direction, names, unused interrupts, and where it shows. `/li test` fills
  it. It does not detect interrupts yet.
- `/li probe` records what the Forever client reports to addons around interrupts: cast events,
  power changes of the target, damage on you, combat log lines, loss of control, auras, and which
  events the client refuses. `/li mark <note>` notes a moment. No bar yet.
