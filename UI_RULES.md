# Football Dynasty: master mobile UI/UX rules

Sudhi adopted these rules on 30 December 2026 (written with ChatGPT). They apply to every existing and future
screen, popup, menu, table, list and interactive component. Read this before touching any UI. The audit of the
game against them is in `UI_AUDIT.md`.

## How the rules apply in this project

- **Simple mode is the default** (Sudhi, 26 Dec 2026: the full game was "so much information"). Its rail has five
  destinations: Home, Team, Market, League, Inbox (+ Settings). Lesson 10's longer list (Squad, Tactics, Transfers,
  Club, Calendar...) applies to Full manager mode (Settings > Game style). Where a rule asks for more information
  on screen, Simple mode stays simple and the extra goes in Full manager mode.
- Keep the dark purple identity, Sudhi's songs and game controller support (AYN Odin 2).
- UI work never changes the match engine, financial balancing, save formats or other game mechanics.
- The UI is built in code (Godot 4.7, `scripts/ui.gd` helpers, screens in `scripts/screens`). Base canvas 1200
  wide, scaled to the screen; `UI.ts()`/`UI.fs()` scale text with Settings > Text size.

### Tools that check the rules (run before every APK)

| Rule | Check |
| --- | --- |
| 2, 21: fits every shape, long names | `dev/layout_check.sh` (14 phone and tablet shapes incl. Extra large text; CI `fit` jobs). Flags clipped text, text under 17 px (15 for capitals), boxes pushed off screen, text in the 3% edge band or under the camera. |
| 3: drag over rows scrolls, never presses | `-- --touchtest` (dev/touchtest.gd): drags starting on a row on every list screen, plus a clean tap. |
| 4, 10, 15: controller and focus | `-- --padtest` (dev/padtest.gd). |
| 25: report honestly | Nothing here runs on a real phone. Say so. |

Note: the CI `apk` job does not wait for the `fit` jobs; read the fit results before sending a link.

### Shared pieces (lesson 23), use them instead of rebuilding

- Finger scrolling: `scripts/touch_scroll.gd` (one node for the whole game). Any ScrollContainer scrolls by a
  drag that starts anywhere on it, coasts on release, shows a thin bar while it can scroll. A control with its own
  drag sets meta `own_drag`. Never fix scrolling per screen.
- Taps: `UI.tap(control, cb)`. It ignores a press that turned into a scroll (`UI.touch_dragged`).
- Scroll position: `screen.refresh()` keeps every list's place; set `keep_scroll = false` first when the content
  changes (a new tab).
- Text that must fit: `UI.fit()` (shrink a little, short form, 2-4 lines, then ellipsis); `UI.lbl_fill`.
- Buttons `UI.btn` (heights 52-60), tabs `UI.seg`, rows `SM.player_row` (simple), sheets `UI.sheet`, dialogs
  `UI.confirm`, toasts `UI.toast`, rating badge `UI.ovr`, empty states: say what is missing and what to do.

---

## The rules

These rules apply to every existing and future screen, popup, menu, table, list and interactive component.

Football Dynasty is a premium mobile football management game designed primarily for landscape touchscreen
devices. Every screen must be functional, readable, responsive, consistent and comfortable to operate using
fingers. Preserve the existing visual identity unless a change is necessary to improve usability.

### Lesson 01: Mobile first
Design every screen for a physical mobile device first. Never assume the player has a mouse, a physical keyboard,
a scroll wheel, hover, a large monitor or pixel-perfect input accuracy. Every essential interaction must work
through touch. Desktop testing alone is insufficient.

### Lesson 02: Responsive layout
Never build an entire screen using hardcoded coordinates. Use anchors, layout containers, flexible sizing, minimum
sizes, maximum sizes where appropriate, responsive proportions and safe-area calculations. Support landscape 16:9,
18:9, 19.5:9, 20:9, 21:9, 4:3 tablets and 16:10 tablets. Respect camera cutouts, rounded corners, navigation bars
and gesture areas. Never stretch individual UI elements disproportionately. When space is insufficient, reflow,
collapse or scroll content before reducing readability.

### Lesson 03: Scrolling is mandatory for overflow
Every dynamic content area must scroll whenever its content exceeds the available space (league and club selection,
squad lists, transfer market, player statistics, inbox, fixtures, league tables, financial reports, staff lists,
contract negotiations, training menus, settings, career history, popup content).

Scrolling must work when dragging directly over buttons, player names, club names, images, badges, cards, text and
empty row space. Never require the user to find a tiny empty area to start scrolling. A vertical drag must scroll
the list; a deliberate tap must select the item; a drag must never accidentally activate an item. Use a touch
movement threshold to tell tapping from dragging.

Support smooth touch scrolling, momentum, natural deceleration, visible scroll indicators when overflowing,
correct scroll boundaries, and fully accessible first and last items. Avoid nested scroll containers in the same
direction (side-by-side independent ones are fine). Never hide overflow without providing access to it.

### Lesson 04: Touch targets
Minimum 48 x 48 dp touch target (or the equivalent after the game's scaling), measured after scaling. Starting
sizes: standard button 48-56 dp high, primary button 52-60, interactive list row 48-64, icon target 48 x 48,
about 8 dp between controls. Small icons may have larger invisible touch areas. Touch areas must not overlap.
Make the entire row selectable where appropriate; never make the player tap a tiny arrow when the row could do it.

### Lesson 05: Typography
One global typography system. Starting sizes: screen title 24-28 sp, section heading 18-20, primary information
16-18, body 14-16, secondary 13-14, compact statistics 12-14 (this game's floor is 17 canvas px, about 13 sp, and 15 px for text in capitals: `UI.MIN_TEXT`, `UI.MIN_CAPS`). Validate on
real devices. At most two font families: the condensed display font for headings and important actions, a highly
readable font for body text, names, descriptions and statistics. No long paragraphs in uppercase. Never shrink
text continuously to force it into a container: use wrapping, sensible abbreviation, expandable information or
responsive layout. Long names must remain identifiable.

### Lesson 06: Visual hierarchy
Every screen answers, in order: where am I, what matters, what can I do, what should I do next. One dominant
primary action per screen; secondary actions less emphasis. Decoration never competes with information. Use size,
spacing, contrast and alignment to show importance.

### Lesson 07: Consistent design system
Global tokens for backgrounds, panels, primary, selected, success, warning, danger, text colours, font sizes,
spacing, radius, shadows, animation durations and touch target sizes. Spacing scale 4, 8, 12, 16, 24, 32; no random
margins. Reusable components instead of rebuilding the same interface differently on every screen.

### Lesson 08: Avoid excessive containers
Not every piece of information in its own rounded rectangle; no cards inside cards inside cards. Group with spacing,
subtle dividers, typography, alignment and background differences. Stronger panels only for genuinely separate
sections. Dense screens should feel organised without wasting space.

### Lesson 09: Colour and contrast
Keep the dark purple identity. Purple = interaction and selection; green = positive; red = negative and danger;
amber = warnings; gold = achievements and prestige; white = primary information; light grey = secondary. At least
4.5:1 contrast for normal text, 3:1 for large text and essential graphics. Never colour alone: add icons, labels,
checkmarks. Selected items immediately recognisable. No extremely faded secondary text.

### Lesson 10: Navigation
Predictable navigation everywhere; back button in a consistent place; consistent access to the main destinations
(here: the five simple destinations, the longer list in Full manager mode); a More menu if needed; show the active
destination clearly; preserve history. Android back dismisses the current overlay or returns logically. Never trap
the player in a menu.

### Lesson 11: Preserve screen state
When the player opens something and returns, keep scroll position, selected tab, search query, filters, sort
order, selected player or club and navigation context. Never reset a list to the top without a reason.

### Lesson 12: Football data tables
Sticky column headings, consistent column widths, clear row separation, sortable columns with visible direction,
right-aligned numbers, left-aligned names, consistent number formats. Keep identifying columns visible; freeze the
name column where practical; horizontal scroll for extra statistics. Do not squeeze 15 columns onto a phone: offer
views (Overview, Performance, Attributes, Contracts, Fitness, Development). Highlight changes without a rainbow.

### Lesson 13: Progressive disclosure
Show what the current decision needs first; reveal more through tabs, expandable sections, detail panels, player
profiles and info buttons. Squad overview example: player, position, overall, fitness, form, morale. Advanced
attributes belong in the profile or a statistics view.

### Lesson 14: Management game efficiency
Few taps for frequent actions: quick player actions, search, position filters, multi-select and bulk actions where
useful, auto-select squad, quick substitutions, shortcuts, remembered filters. No unnecessary confirmation windows.

### Lesson 15: Button states and feedback
Default, pressed, selected, disabled, loading and error states. Immediate feedback on touch. Disable repeat
submissions while processing; prevent double purchases, duplicate transfers or contract offers, multiple simulation
requests and stacked popups. Explain why an important action is unavailable.

### Lesson 16: Popups and dialogues
Every popup fits the safe area, has a maximum size relative to the viewport, scrolls its body when long, keeps
confirm and cancel reachable, can be dismissed with a visible close button or back, blocks the screen beneath while
modal. No stacked modals.

### Lesson 17: Keyboard and text input
Keep the active field visible when the keyboard opens, recalculate space, allow scrolling, keep essential actions
reachable, never cover the typed text. Suitable keyboard types (numbers for numbers). Clear validation messages.
Keep typed text when the keyboard closes or focus changes.

### Lesson 18: Animation and game feel
Subtle and quick: button press 60-100 ms, selection 100-150, panel 150-220, screen 180-250, popup 150-200. No
excessive bouncing, flashing or glowing. Animations never delay frequent actions; rapid navigation never breaks
transitions. Reduced motion where practical.

### Lesson 19: Empty, error and loading states
Handle no data, loading, failed loading, invalid data, very large datasets, missing images, portraits and crests,
and empty search results. Never an unexplained blank screen: a clear message and a recovery action ("No players
match your filters. Clear filters." / "No unread messages. You are up to date." / "Unable to load career. Try again.").

### Lesson 20: Performance
Smooth 60 FPS where practical; large lists stay responsive (virtualise, recycle or paginate when profiling says
so). Avoid rebuilding whole screens after small changes, loading every portrait at once, recalculating unchanged
layouts every frame, heavy transparency, needless real-time UI updates, expensive effects on every row, blocking
the UI during long simulations. Profile on representative phones.

### Lesson 21: Content stress testing
Test with 0, 1, 10, 100 and (where relevant) 1,000 items; very long player and club names (Borussia
Mönchengladbach, Brighton & Hove Albion, Wolverhampton Wanderers, Trent Alexander-Arnold); large fees
(£1,250,000,000) and negative money (-£45,750,000); large wages; missing images; many notifications; other
currencies; larger font settings; accented and international characters. No data may break the layout.

### Lesson 22: Godot implementation
Check Control nodes, ScrollContainer, Box/Margin/Panel/Grid containers, size flags, anchors, custom minimum sizes,
mouse filters, input propagation, touch deadzones, viewport scaling and safe areas. Scroll containers need a
bounded viewport with content that can grow beyond it. Interactive children must not wrongly consume drag
gestures; decorative controls ignore the pointer; never blindly disable input on interactive children. Look at
custom input handlers (`accept_event()`, `_input()`, `_gui_input()`) when scrolling fails. Do not let child minimum
sizes make a scroll container grow past the screen. Mouse-wheel scrolling does not prove touch scrolling works.

### Lesson 23: Shared component library
Reusable components for buttons, icon buttons, headers, navigation bar, action bar, scrollable list, player /
club / league rows, stat table, search field, dropdown, tab bar, dialog, toast, progress bar, rating badge, empty
and loading states. Fix shared problems at their source, not separately on dozens of screens.

### Lesson 24: Screen completion checklist
A screen is not complete until: all content reachable; every overflow scrolls; dragging over buttons scrolls;
scrolling never selects; the last item is fully reachable; no unintended clipping; no overlap; no unreachable
buttons; no accidental touch interception; nothing behind navigation bars; no keyboard obstruction; safe areas
correct; back works; scroll position kept where it should be; touch targets usable; text readable on a phone; long
names handled; empty, loading and error states handled; every aspect ratio works; repeated taps cannot duplicate
actions; performance acceptable; existing functionality kept.

### Lesson 25: Development and verification process
Before changing a screen: inspect it, find the real cause, check whether it is shared code, fix the root cause,
keep established functionality, test normal and extreme cases, take screenshots, test the interactions, check for
regressions, report what was and was not tested. Never claim a fix because it compiles; never claim touch works from
mouse tests alone; never solve a layout problem by making everything smaller; never remove content or features to
hide an overflow.

## Six polish steps (Sudhi, 30 Dec 2026)

Sudhi added these from a UI design reel. They sit alongside the 25 lessons. Where they meet an earlier decision,
the earlier decision wins: touch targets stay 48 dp (`UI.TOUCH`), not 44 px, and the dark purple look stays.

### Step 1: Visual hierarchy
Rank every element on a screen by how much it helps the player's main task there. The most important content gets
the most room and contrast. Secondary content moves further down or behind a tap (lesson 13). Each screen has one
clear title and one primary action (the gold or purple button). Remove anything that does not help the task.

### Step 2: Icons, not emojis
No emojis in the interface. Use one outline icon family (`UI.icon`, `assets/icons`) on a 24 px grid, 1.5 px
stroke, rounded caps, lined up with the text beside it. Icons take the colour of their text. Every icon you can
tap has a 48 dp target (lesson 4). (Emojis inside in-game social posts are content, not interface, and are
removed before display where they would break a line.)

### Step 3: Colour usage
Colours come from the theme tokens in `scripts/ui.gd` (background, card, text, muted, dim, line, accent), never
typed in by hand. Follow 60-30-10: about 60% background and neutrals, 30% cards and secondary surfaces, 10% the
accent. The accent is kept for the primary action, the selected state and key numbers. Tone down anything that
competes with the content. No decorative gradients.

### Step 4: 8-point spacing
Spacing uses the tokens 8, 16, 24, 32 and 48 canvas px (4 only inside a tight group such as an icon and its label).
One screen margin everywhere (`main.pad`). Tighter spacing inside a group, wider between groups. Fix off-grid
values when you touch a screen.

### Step 5: Type scale
Four text styles: Title, Headline, Body, Caption. One typeface family, two weights for most text (regular and
semibold; the display face stays for titles and numbers). Line height 1.2-1.5. Each step clearly different in
size. Build hierarchy with size and colour before weight. Map every label to a style; nothing goes under
`UI.MIN_TEXT` (lesson 5).

### Step 6: Floating layer ("Liquid Glass")
Only the floating layer (rail, top bar, search, filters, sheets, pop-up controls) may look like glass: a lightly
see-through panel, a thin bright edge and corner radii that follow the panel inside them. No drop shadows. The
primary action stays solid. Text contrast stays at WCAG AA (4.5:1) or better. On phones, a live blur is expensive
in Godot: use it only if it holds frame rate on a low-end phone (lesson 20); a translucent panel is the fallback.

When you change a screen, check it against these six steps as well as the 25 lessons, and note in `UI_AUDIT.md`
anything still open.
