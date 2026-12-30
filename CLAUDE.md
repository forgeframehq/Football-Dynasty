# Football Dynasty (Godot 4.7.2, UI built in code)

Read `HANDOVER.md` for the code map. Sudhi does not code; he plays the APK on his phone and on an AYN Odin 2.

## UI rules (mandatory)

Every UI change follows **`UI_RULES.md`** (Sudhi's mobile UI/UX rulebook, adopted 30 Dec 2026). The audit and its
status per screen are in **`UI_AUDIT.md`**: update it when you change a screen.

- Simple mode (Home, Team, Market, League, Inbox) is the default; Full manager mode sits behind Settings > Game style.
- Keep the dark purple look, the songs and controller support. Never change the match engine, finances or saves for UI work.

## Before every APK

```bash
GODOT=/tmp/Godot_v4.7.2-stable_linux.x86_64
dev/layout_check.sh                                   # 14 shapes, nothing clipped (CI runs it too)
xvfb-run -a -s "-screen 0 1920x1080x24" $GODOT --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 -- --touchtest
xvfb-run -a -s "-screen 0 1920x1080x24" $GODOT --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 -- --padtest
```

The APK workflow is `android.yml` (workflow_dispatch on the work branch); its `apk` job does not wait for the `fit`
jobs, so read the fit results before sending the link. Say plainly that nothing was tested on a real phone.
