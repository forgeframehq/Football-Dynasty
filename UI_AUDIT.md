# UI audit against UI_RULES.md

Started 30 Dec 2026 (build 1.7.0). Severity: P0 broken or unreachable, P1 scrolling / clipping / touch, P2
readability / navigation / responsiveness, P3 polish. Verified = checked by the automated tools (fit walk on 14
shapes, `--touchtest`, `--padtest`) on a desktop Linux build. **Nothing has been verified on a real Android phone.**

## Foundation (shared code, fixed first)

| # | Where | Problem | Root cause | Sev | Fix | Status | Verified |
|---|---|---|---|---|---|---|---|
| F1 | every list (`UI.tap` rows inside `ScrollContainer`) | A finger drag that starts on a row (club, league, player, message, setting) does not scroll; lists only scroll from empty space. Sudhi's New Career report. 13 lists failed in 1.6.0 (New Career both lists, Team, Market tabs, News, Settings, Tactics, player card...) | `UI.tap(..., true)` sets `MOUSE_FILTER_STOP`, so the row eats the drag before Godot's ScrollContainer sees it; rows with PASS worked, which is why only some lists scrolled | P0 | `scripts/touch_scroll.gd`: one node watches every press; after 12 px of mostly-vertical movement the list under the finger scrolls with it, coasts after release, and the row is not pressed (`UI.touch_dragged`). Sideways drags (pagers, tactics drag) are left alone; `own_drag` meta opts out | Done | touchtest: 0 fails (13 before), tap still selects |
| F2 | every list | No sign that a list has more rows | `UI.scroll` uses `SCROLL_MODE_SHOW_NEVER` | P1 | Thin purple bar beside any list that can scroll, brighter while moving (touch_scroll `_draw`) | Done | screenshots |
| F3 | every screen | Tapping something (a club, a tab-less refresh) or coming back reset lists to the top | `screen.refresh()` rebuilt everything and restored only one container | P1 | refresh keeps every ScrollContainer's position; `keep_scroll = false` for a real content change (tab switch) | Done | manual check in shots |
| F4 | `UI.fit` two-line labels | Some wrapped labels (news titles) were drawn 1 px tall, i.e. blank | autowrap label in a row reports a 1 px minimum height | P1 | fit holds the height of its lines; honours a label's own line cap | Done | fit walk |
| F5 | touch targets (simple; full mode: M2-M4) | Buttons, tabs and rows 44-58 canvas px (about 33-44 dp on a 20:9 phone) | sizes chosen by eye | P1 | `UI.TOUCH = 64` (about 48 dp); `UI.seg(..., min_h)`; simple rows, tabs, buttons and inputs use it | Done (simple) | fit walk |
| F6 | text sizes (simple; full mode: M1) | Secondary text 15-16 px (about 11-12 sp) | sizes chosen by eye | P2 | simple screens: secondary 17-18, body 19-21, titles 24+ | Done (simple) | fit walk |
| F7 | sign / sell | A second tap while the sheet closes could repeat a signing | no guard | P1 | `_sign` returns if he is already yours | Done | code |

## Simple mode screens

| Screen | File | Problems found | Fix | Status |
|---|---|---|---|---|
| New Career | `s_new.gd` | lists did not scroll by finger (F1); no scroll hint; name field too wide; Start far from the choice; faint secondary text; club rows repeated "Expected..." on every row; league and club selections looked different; Serie B cut with no hint | New layout: header with a fixed-width name field; League (25%) / Club (45%) / club details (30%: crest, stadium, strength, budget, squad, best player, difficulty, board goal); bottom bar "Club · League" + Start career; one selection look (purple + check); details column folds into the bottom bar on narrow screens; tapping a club keeps the list where it is | Done |
| Home | `s_home.gd` | "Your team" / "Full table" buttons opened screens by internal name (rail did not highlight); 52-56 px buttons | open by public name; TOUCH heights | Done |
| Team | `s_team.gd` | side list did not scroll by finger (F1); small tabs and pick buttons | F1; TOUCH heights; names on pitch 17 px | Done |
| Market | `s_market.gd` | lists did not scroll by finger (F1); search with no result had no way back | F1; "Clear the search" button; TOUCH heights | Done |
| League | `s_league.gd` | 15 px competition text | 17 px; tabs at TOUCH | Done |
| Player card / page | `simple.gd`, `s_player.gd` | 56 px buttons | TOUCH | Done |
| News (inbox) | `inbox.gd` | did not scroll by finger (F1); blank titles (F4); three fixed-width columns pushed the page off on small 16:9 with large text (depends on the message) | F1, F4, slimmer buttons; the subject card column folds away below 1050 text-px (the message has the player and a View button) | Done |
| Settings | `settings.gd` | did not scroll by finger (F1) | F1 | Done |
| Match day / live match / intro / title | `match.gd`, `intro.gd`, `menu.gd` | shared fixes apply; not yet reviewed screen by screen against lessons 4-6 | | Open (P2) |

## Full manager mode (1.7.1)

Shared fixes F1-F4 and F7 apply to every full screen (touchtest covers Home, News, Squad, Tactics, Fixtures,
Finances, Table, Stats, Transfers, Scouting, Board, Settings, Search, Player). Then, for every screen:

| # | Where | Problem | Fix | Lesson | Status | Verified |
|---|---|---|---|---|---|---|
| M1 | all text | floor was 14 canvas px (about 10.5 sp) | `UI.MIN_TEXT = 17` (about 13 sp on 20:9): `UI.fs` never returns less and `UI.fit` never shrinks below it; capitals may go to `UI.MIN_CAPS = 15` (a 15 px capital is as tall as a 17 px lower-case letter). The fit walk fails on anything smaller | 5 | Done | fit walk |
| M2 | all buttons | compact 40-50 px buttons | `UI.btn` height at least `TOUCH - 4` (60 px) | 4 | Done | fit walk |
| M3 | all tab bars | 30-44 px tabs | `UI.seg` tabs at least `TOUCH - 8` (56 px); five or more tabs that cannot show their words go onto two rows (`UI._seg_rows`); two-word tabs may wrap | 4, 6 | Done | fit walk |
| M4 | every tappable row / chip | 30-50 px rows | `UI.tap` gives anything placed by a container at least `TOUCH - 8` | 4 | Done | fit walk, touchtest |
| M5 | Squad | 17 columns squeezed (or dropped) on a phone | Overview / Contracts / Performance / Development views, a few columns each, name column stretches | 12, 13 | Done | fit walk |
| M6 | tables (`UI.trow`) | a heading wider than its column was cut ("Age", "Games", "Programme") | the heading widens the column; rows given the same widths follow it | 5 | Done | fit walk |
| M7 | Finances wage bill | surnames cut to "Donnar" on 16:9 | age and contract-end columns go below 1400 text-px (both are on the profile) | 12 | Done | fit walk |
| M8 | Tactics | instruction names cut; link-up cards wider than the pane with large text; six tabs | narrower name column on 16:9, tabs on two rows, link-up count moves to the card's sheet with large text | 6 | Done | fit walk |
| M9 | Match day | long surnames cut in the line-up strip | chips sized by name length | 6 | Done | fit walk |
| M10 | Transfer talks | heading squeezed to nothing with large text; result tiles cut | heading on its own line; tiles 2 a row with large text | 6 | Done | fit walk |
| M11 | Staff, Staff search, Managers, Settings, Investments | long words cut ("Hands-on coach", "J. Jiménez", theme names, property names) | short forms in `UI.SHORTS`; surnames give way to their first part; narrower Heat column on 16:9 | 6 | Done | fit walk |
| M12 | New career (full) | six coaching styles and five badges squeezed to "TACTICI..." | tab bars go onto two rows | 6 | Done | fit walk |
| M13 | Rail | seven destinations + pop-up menus | kept (Full manager only; simple mode has five) | 10 | Kept | |

## Six polish steps (added 30 Dec 2026, not yet audited)

The six steps at the end of `UI_RULES.md` were added after 1.8.0. No screen has been checked against them yet. One
known item: three social posts in `scripts/social.gd` still carry an emoji in their text (step 2).

## Not testable here

- Real Android touch (momentum feel, deadzone), keyboard behaviour (lesson 17), contrast on a real screen,
  performance on a phone (lesson 20). Needs Sudhi's phone / Odin 2.
