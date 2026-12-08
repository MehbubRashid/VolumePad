# VolumePad

![A MacBook trackpad with a brightness zone along its left edge and a volume zone along its right edge. A finger is sliding in the volume zone, and VolumePad's on-screen overlay shows the level.](docs/hero.png)

Slide a finger up and down the edges of your MacBook trackpad: the right edge changes the volume, and the left edge changes the brightness of the built-in display.

- **No cursor in the way:** the cursor disappears while you slide and comes back exactly where it was.
- **Haptic feedback:** the trackpad ticks every 5%, with a stronger bump at 0% and 100%. Choose light, medium or strong.
- **Built-in display only:** brightness slides never change an external display, whichever screen your cursor is on.
- **Adjustable edges:** a menu bar panel sets how much of the trackpad responds on each side, from 5% to 40% of its width, with a live diagram showing where your fingers land. Either edge can be turned off.
- **Stays out of the way:** clicks, drags, cursor moves and two-finger scrolls keep working as normal, even inside the edge region.

It also has an on-screen overlay, a launch at login option, and a switch that mutes the sound while the lid is closed. All three are optional.

## Requirements

- macOS 13 or later
- A MacBook with a built-in trackpad. Haptics need a Force Touch trackpad, which every MacBook since 2018 has.

Developed and tested on a 16-inch MacBook Pro (M1 Pro) running macOS 26. The download also includes an Intel version, but that has only been run under Rosetta, not on an Intel Mac, and older macOS versions haven't been tested.

## Install

1. Download **VolumePad-1.1.zip** from the [latest release](https://github.com/MehbubRashid/VolumePad/releases/latest) and unzip it.
2. Drag **VolumePad.app** into your **Applications** folder. Do this before opening it.
3. Open the app. macOS will block it the first time: see [If macOS blocks the app](#if-macos-blocks-the-app).
4. When prompted, allow VolumePad under **System Settings → Privacy & Security → Accessibility**. See [why it asks](#why-it-needs-accessibility-access).

A small trackpad icon appears in your menu bar. Land a finger on the right edge of the trackpad for volume, or the left edge for brightness, and slide it up or down.

## If macOS blocks the app

The first time you open VolumePad, macOS shows this message:

> **"VolumePad.app" Not Opened**
> Apple could not verify "VolumePad.app" is free of malware that may harm your Mac or compromise your privacy.

macOS shows this because VolumePad isn't notarized by Apple, which requires a paid developer account. It doesn't mean any malware was found. Only continue if you trust this download. You can read the [source code](Sources) and, if you'd rather not bypass the warning, [build the app yourself](#build-from-source) instead.

Click **Done**, not Move to Trash. Then use either option below. You only need to do this once for each version.

### Option 1: System Settings

1. Open **System Settings → Privacy & Security**.
2. Scroll down to the **Security** section. You'll see a message that VolumePad was blocked. Click **Open Anyway**. The button only stays there for about an hour after you tried to open the app, so if it's gone, open the app again first.
3. Confirm with your password or Touch ID, then choose **Open Anyway** once more.

On macOS 14 or earlier there's a shorter way: Control-click the app in Finder, choose **Open**, then click **Open** in the dialog.

### Option 2: Terminal

This also fixes the message some macOS versions show instead, saying the app **"is damaged and can't be opened"**. The app isn't really damaged. It's the same block, reported differently.

```sh
xattr -dr com.apple.quarantine /Applications/VolumePad.app
```

Then open the app as usual.

## Why it needs Accessibility access

VolumePad uses this permission for one thing: holding back the trackpad's mouse events while you slide, so your apps don't react to a finger that's changing the volume or brightness. Slides still work without it, but apps also see that movement.

VolumePad makes no network connections and collects no data.

## Using it

A slide starts only when a finger *lands* inside an edge region as the only finger on the trackpad, then moves a couple of millimetres, mostly up or down. Everything else stays with macOS:

| You do this | What happens |
| --- | --- |
| Tap or click in the region | A normal click |
| Press and drag in the region | A normal drag |
| Land in the region and move sideways | A normal cursor move |
| Land outside the region and move into it | A normal cursor move |
| Two-finger scroll, even inside the region | A normal scroll |
| Rest a palm on the region, touch it while holding ⌘, ⇧, ⌥ or ⌃, or touch it within 0.4 s of typing | Ignored |

Once a slide has begun, it follows that finger until it lifts, even if the finger drifts out of the region or another finger lands. The level changes relative to where it is now, so landing never makes it jump.

On the right edge, sliding to 0% mutes, and sliding back up unmutes.

The left edge only ever changes the built-in display, and the overlay appears there too. Sliding to 0% turns its backlight off, so the screen goes completely black. To bring it back, slide up from the left edge again. You don't need to see the screen to do this.

**Mute while lid is closed** mutes the sound when you close the lid and unmutes it when you open it. That matters when your Mac stays awake with the lid closed, such as when it's connected to a display. VolumePad only undoes its own muting: if the sound was already muted when you closed the lid, or you unmute it before opening the lid, it stays as it is. If the sound moves to another output while the lid is closed, such as when headphones disconnect, that output is muted too. Turning off the switch or VolumePad, or quitting VolumePad, unmutes straight away. It's off to begin with. Sound playing through most HDMI and DisplayPort displays can't be muted, because macOS can't change their volume.

Click the menu bar icon to:

- Turn VolumePad on or off
- Turn each edge on or off and set its width. Both start at 15%, and the diagram shows your fingers live so you can judge the setting.
- Turn haptics on or off and set their strength
- Show or hide the on-screen overlay
- Mute the sound while the lid is closed
- Launch at login
- Quit

## Update or uninstall

**To update,** quit VolumePad, replace the app in Applications with the new version, and follow the install steps again. macOS treats each version as a new app, so it blocks it and asks for Accessibility again. If VolumePad already looks switched on in the Accessibility list but the cursor still moves while sliding, remove it from the list with the **−** button and open the app again.

**To uninstall:**

1. Turn off **Launch at login** in the panel, then choose **Quit VolumePad**.
2. Delete VolumePad from Applications.
3. Remove it from the list in **System Settings → Privacy & Security → Accessibility**.
4. To remove its settings too, run `defaults delete com.rabu.VolumePad`.

## Troubleshooting

**Slides do nothing.** The finger has to land inside the edge region. Open the panel and watch the diagram as you touch the trackpad: if your finger lands outside the highlighted area, make the region wider.

**The screen went black.** The built-in display's brightness is at 0%. Land a finger on the left edge of the trackpad and slide up, or press a brightness key.

**The cursor moves while sliding.** Check that VolumePad is on under Accessibility. If it already looks on, remove it from the list and open the app again.

**You can't feel any haptics.** They need a Force Touch trackpad and a finger on it. Run the diagnostics below and check they report `Actuator open: 0x0`.

**The sound doesn't mute when you close the lid.** Check that **Mute while lid is closed** is on, and that the sound isn't playing through a display connected by HDMI or DisplayPort. The diagnostics below report `Output mute: none` when the current output can't be muted.

**The menu bar icon is missing.** On a Mac with a notch, a crowded menu bar can hide icons behind it. VolumePad still works, and you can quit it with `pkill -x VolumePad`.

These commands help find out what's going on:

```sh
APP=/Applications/VolumePad.app/Contents/MacOS/VolumePad
$APP --diagnose             # what the app can reach on this Mac
$APP --log-touches 30       # print every contact for 30 seconds: position and size

# what the running app is doing, including each haptic pulse
log stream --level debug --predicate 'subsystem == "com.rabu.VolumePad"'
```

## Build from source

You need macOS 13 or later and Swift 5.9 or later, which comes with Xcode 15. VolumePad is developed with Xcode 26.4.

```sh
git clone https://github.com/MehbubRashid/VolumePad.git
cd VolumePad
./scripts/build-app.sh
open build/VolumePad.app
```

macOS doesn't block apps you build on your own Mac, so you can skip the steps above and go straight to allowing Accessibility.

| Command | What it does |
| --- | --- |
| `./scripts/build-app.sh` | Builds `build/VolumePad.app` for your Mac |
| `./scripts/build-app.sh --install` | Also copies it to `/Applications`, the better home if you use **Launch at login** |
| `./scripts/build-app.sh --release` | Builds a universal app and zips it as `dist/VolumePad-<version>.zip` |

Without a signing identity in your keychain, the app is signed ad hoc, and macOS ties the Accessibility permission to that signature. So **each rebuild with code changes needs the permission granted again**. The build script clears the old entry and tells you when this applies. A free Apple Development certificate avoids it.

## Development

```sh
swift test                                # gesture, haptic and lid mute logic
swift run VolumePad --simulate-slide 2    # debug builds only: right edge, volume
swift run VolumePad --simulate-slide 2 0 0.04    # left edge, brightness
```

`--simulate-slide` runs the real engine with a scripted finger, so the cursor really hides and the volume or brightness really changes. It slides down first, so it never makes anything louder or brighter than it was.

- `VolumePadCore` holds the pure logic, with no system dependencies.
- `VolumePad` is the app: `TouchMonitor` → `SlideEngine` → `CursorGuard`, `VolumeController`, `BrightnessController`, `Haptics`, `LevelHUD`. Separately, `LidMonitor` → `LidMute` → `SystemOutputs` mutes while the lid is closed.
- `CPrivateAPIs` is the only code that touches private APIs.

The feel is set by a few constants: `slideGain` in `SlideEngine.swift` sets how far you travel for the full range, the thresholds at the top of `EdgeSlideRecognizer` decide what counts as a slide, and `tickScale` in `Haptics.swift` sets the pulse strengths.

## Private APIs

macOS has no public way to do most of this, so VolumePad uses private APIs:

- **MultitouchSupport.framework**, for raw finger positions and for driving the haptic actuator directly.
- **DisplayServices.framework**, to set the brightness of the built-in display by its ID.
- **`CGSSetConnectionProperty`**, to hide the cursor from a background app.

That rules out the Mac App Store and sandboxing, and any macOS update could break them. They're loaded at runtime, so a missing one degrades the app (no trackpad found, or a visible cursor) instead of stopping it from launching.
