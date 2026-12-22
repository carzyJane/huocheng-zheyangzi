# Live Like This

### 活成这样子

A portrait-mode, month-by-month absurdist life sim. You pick a present-day
identity, carry one initial wish for your body into everyday life, and watch
work, relationships, sleep, and chance rewrite how often you make it to the
gym each month — while your body keeps the record.

> Life is in charge of procrastination. The body is in charge of leaving
> evidence.

## Status

**This game has been taken down after platform review.** It was released and
operated on TapTap, later failed to pass platform review, and was removed from
the store. It can no longer be opened or downloaded from TapTap. This
repository is the post-takedown archive of its source code, design documents,
and assets.

| | |
|---|---|
| Development | About two weeks to a shippable version |
| Operation | About two months on TapTap, including a content and systems rework (the "2.0" update) |
| Now | Taken down; archive only |

## How it plays

One month is one turn. The game does not simulate every click in thirty days;
instead, each month surfaces the things that actually changed the character:
work or study, one piece of everyday life, one change in a relationship, one
piece of feedback from the body, and — occasionally — a choice handed to the
player.

You cannot decide what happens in life. At a few key moments, you only decide
how to respond. Absence, overtime, caregiving, and skipped training are
themselves the facts of the month. Every twelve months produces an annual
body report. School transitions, graduation, layoffs, moving house, illness,
or a change in a relationship push life into its next chapter, replacing the
events, character stages, and training conditions that follow.

It is not a fitness tutorial, a gym-management game, or a career simulator.
Careers are written broadly; people are written in detail.

## Repository layout

- [`scripts/`](scripts/) — the original UrhoX Lua game: monthly settlement,
  body simulation, career and money, relationships, locations, and UI.
  Entry point: `scripts/main.lua`.
- [`assets/`](assets/) — UI art, character art, fonts, and audio.
- [`doc/`](doc/) — design documents, organized as:
  - [`doc/READEME.md`](doc/READEME.md) — the full product design document
    (the filename is missing an "A"; kept as-is).
  - [`doc/npc/`](doc/npc/) — character writing: the cast overview
    ([`people.md`](doc/npc/people.md)) and per-character storylines for
    林稳， 露思， 阿静， 阿若， 莱维， 浩天天， 毕仪， 昆坤， 唐薄， 周开单， 周序， and
    cross-character events.
  - [`doc/systems/`](doc/systems/) — system design: major career events,
    major life-status events, rare talents (`tianfu.md`), and random/option
    events.
  - [`doc/TESTING.md`](doc/TESTING.md) — playtest record template.
  - [`doc/H5_MIGRATION_PLAN.md`](doc/H5_MIGRATION_PLAN.md) — scope of the
    browser migration.
- [`h5/`](h5/) — a browser-playable slice started after the takedown,
  covering the start screen, character creation, first-month choices, monthly
  settlement, and local saves. It is not yet connected to the original Lua
  simulation. See [`h5/README.md`](h5/README.md).

The design documents under `doc/` are written in Chinese, as authored.

## Running it

The original game depends on the TapTap Maker / UrhoX runtime and cannot be
run with a plain Lua interpreter. Engine documentation, examples, and
`urhox-libs` are provided by the development tools and are not part of this
repository's user source.

The browser slice requires Node.js 20.19+ or 22.12+:

```sh
cd h5
npm install
npm run dev
```

Saves live in the browser's `localStorage`. Clearing site data deletes the
save, and saves do not sync across browsers or devices.

## Author

Jing Luo ([@carzyJane](https://github.com/carzyJane)) —
[portfolio](https://carzyjane.github.io/jing-history/)
