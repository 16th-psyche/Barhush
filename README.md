<p align="center">
  <img src="docs/images/barhush-icon.png" width="112" alt="Barhush app icon: a chevron beside two dots in a menu bar">
</p>

<h1 align="center">Barhush: hide menu bar icons on macOS 27</h1>

<p align="center">
  Tuck your Mac's menu bar icons behind one small arrow. Click it when you need them.<br>
  Free, open source, and no permissions to grant.
</p>

<p align="center">
  <a href="https://github.com/16th-psyche/Barhush/releases/latest/download/Barhush.dmg"><b>Download Barhush for Mac</b></a>
  &nbsp;·&nbsp; macOS 27, Apple silicon
  &nbsp;·&nbsp; <a href="https://github.com/16th-psyche/Barhush/releases">All releases</a>
</p>

![A crowded Mac menu bar before Barhush, and the same menu bar with its icons hidden behind one arrow](docs/images/barhush-hide-menu-bar-icons-mac.png)

## Why Barhush

Every app wants a spot in your menu bar, and most of them you rarely click. Barhush hides the crowd and leaves the few
icons you chose.

- **One click.** Click the arrow and your icons appear. They tuck themselves away again after 10 seconds.
- **No permissions.** It never asks for Accessibility or Screen Recording, so it can't read your screen.
- **No tracking.** No analytics and no account. It contacts GitHub for updates and nothing else.
- **Small.** The download is under 2 MB, with no third-party libraries.

![Clicking the Barhush arrow hides the menu bar icons, and clicking it again brings them back](docs/images/barhush-demo.gif)

## What you can do

- **Keep favourites in view.** Pick any app that should always stay visible.
- **Hide Apple's icons too.** Wi-Fi, Battery, Sound, Bluetooth and others can go behind the arrow.
- **Choose the timing.** Icons hide again after 5, 10, 30 or 60 seconds, or only when you click.
- **Pick your arrow.** Chevron, triangle, circle or dot.
- **Open at login.** Your menu bar starts the day tidy.
- **Stay up to date.** Barhush updates itself. Prefer to decide yourself? Switch that off and use Check for Updates.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/barhush-settings-dark.png">
    <img src="docs/images/barhush-settings-light.png" width="440" alt="Barhush settings on macOS 27: choose which menu bar icons stay visible, when they hide, the arrow style and updates">
  </picture>
</p>

<p align="center"><sub>The apps shown in these pictures are made-up examples.</sub></p>

## Install Barhush

1. [Download Barhush.dmg](https://github.com/16th-psyche/Barhush/releases/latest/download/Barhush.dmg) and open it.
2. Drag Barhush to **Applications**, then open it from there.
3. macOS blocks the first launch, because the app isn't notarized by Apple. Go to **System Settings > Privacy &
   Security** and click **Open Anyway**. You only do this once.

Right-click the arrow for Settings. If you ever lose sight of it, open Barhush again from Spotlight or Finder: that
brings every icon back.

## Questions

### How do I hide menu bar icons on a Mac?

Install Barhush and open it. Your icons hide behind an arrow in the menu bar. Click the arrow to show them, and click
it again to hide them. To keep an icon visible, right-click the arrow, choose Settings and click that icon.

### Why did my menu bar hider stop working on macOS 27?

Many hiders worked by adding a very wide, invisible item that pushed other icons off the screen. macOS 27 drops items
that wide, so the trick no longer hides anything. Barhush doesn't use it. It asks macOS itself to show only the icons
you chose.

### Is it a free alternative to Bartender, Ice or Hidden Bar?

Yes, if what you want is to hide icons and bring them back with a click. Barhush is free, with no paid version. It
does that one job: there are no hotkeys, no search and no second bar. If you need those, a fuller menu bar manager
will suit you better.

### Does it need Screen Recording or Accessibility permission?

No. It needs no permissions at all.

### Is it safe?

The whole app is in this repository for you to read. When you quit Barhush, or if it ever crashes, macOS brings all
your icons back. Each update is checked against a signing key built into the app before it's installed.

### What does it send over the internet?

With automatic updates on, it asks GitHub once a day whether there's a new version, and downloads it if there is. As
with any web request, GitHub sees your IP address. With automatic updates off, it goes online only when you click Check
for Updates.

### Does it work on macOS 26 or Intel Macs?

No. Barhush needs macOS 27, and the download is for Apple silicon.

## Known limits

- Hiding relies on a private part of macOS, so a future macOS update could break it. Your icons would then stay
  visible, and Settings would tell you why.
- While icons are hidden, macOS ignores clicks on the clock. The first click brings your icons back, and the second
  opens Notification Center.
- macOS can fail to recognise an app that was opened the moment it was installed, and hides it even if you chose to
  keep it. Reopening that app fixes it, and Settings offers a button for that.
- It hasn't been tested on Macs with a notch or with several displays. If you have one,
  [tell us how it goes](https://github.com/16th-psyche/Barhush/issues).

## How it works

Barhush is a small native app written in Swift and SwiftUI. It gives macOS 27 a list of the icons allowed in the menu
bar, through the private `MenuBarClientCore` framework, and macOS hides the rest. The list is dropped as soon as
Barhush quits.

## Build it yourself

You need macOS 27 and Apple's Command Line Tools with Swift 6.2 or later.

```sh
git clone https://github.com/16th-psyche/Barhush.git
cd Barhush
./build.sh install   # build, copy to /Applications and open
./test.sh            # run the tests
```

`./build.sh release` makes the disk image and the signed update. Signing needs the private key, which isn't in this
repository. For your own fork, create one with `swift Support/sign-update.swift create`, then put your public key and
your own release address in `Support/Info.plist`.

## Credits and licence

Barhush is copyright © 2026 16th-psyche and licensed under the [GNU GPL v3.0](LICENSE). Its bridge to macOS follows the
approach of [Hidden Bar](https://github.com/dwarvesf/hidden) and
[MenuBarHider](https://github.com/happy666End/MenuBarHider), both under the MIT licence. Their notices are in
[CREDITS.md](CREDITS.md).

Barhush isn't affiliated with Apple, Bartender, Ice or Hidden Bar.
