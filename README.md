# Tidybar

Hides menu bar icons behind one small chevron on macOS 27. No permissions, no network, no dependencies.

- Click the chevron to show or hide. Right-click it for Settings and Quit.
- The chevron always returns to the left end of the icons.
- Opening Tidybar again (Spotlight or Finder) shows Settings and brings every icon back.

```
./build.sh install   # build, install to /Applications, open
./build.sh dmg       # build a disk image for a release
./test.sh            # run the tests
```

## Install from the DMG
Needs macOS 27. Drag Tidybar to Applications and open it from there. The app isn't notarized by Apple, so macOS blocks
the first launch: go to System Settings > Privacy & Security and click Open Anyway.

## How it works
macOS 27 drops very wide status items, so the old "push icons off screen" trick no longer hides anything. Tidybar asks
macOS to show only an allowed list of apps, through the private `MenuBarClientCore` framework. macOS lifts it as soon
as Tidybar quits or crashes.

## Known limits
- A future macOS update can break the private API. Icons then stay visible and Settings says so.
- While icons are hidden macOS ignores the clock. The first click brings icons back, the second opens Notification Center.
- macOS can fail to recognise an app launched in the same moment it was installed, and hides it even when kept.
  Reopening that app fixes it; Settings offers a button. Install scripts should wait a few seconds before `open`.
