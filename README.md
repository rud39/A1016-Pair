<p align="center"><img src="icon/icon.png" width="160" alt=""></p>

<h1 align="center">Bluetooth Keyboard A1016</h1>

A small Mac app that pairs the white **Apple Wireless Keyboard A1016** (2003) with macOS 26 Tahoe, where Bluetooth settings find the keyboard but never connect it.

No Terminal, no `sudo`, nothing to install alongside it. [Описание на русском](README.ru.md)

![The app's four main screens](docs/screens.png)

## How to use it

1. Keep another keyboard at hand, and put fresh batteries in the A1016.
2. Open the app, allow Bluetooth access and click **Start**.
3. When the zeros appear, type `000000` on the white keyboard (top number row) and press Return. The keys on screen darken one by one so you can type along without losing count. That is only a rhythm: the Mac cannot see your key presses until pairing is done.

The first attempt may fail if the keyboard has gone to sleep. The app keeps trying and tells you when to switch it off and on.

Once paired, the keyboard stays paired without the app.

## Status

| Mac | macOS | Result |
|---|---|---|
| MacBook Pro 16" 2019 (Intel) | 26.7.5 | Paired and working: the first time with a prototype of this app using the same fix, then again with this version |
| Apple silicon | – | Not tested yet |
| Other macOS versions | – | Not tested yet |

If you try it elsewhere, please open an issue with the result. After a failed run, **Copy log** puts a report on the clipboard with the device part of Bluetooth addresses hidden.

## Why macOS fails

The A1016 predates Secure Simple Pairing, so it needs an old-style PIN. On macOS 26.7.5 the system log shows:

1. The keyboard waits until you type the PIN and press Return, then asks the Mac for the same PIN.
2. `bluetoothd` logs *"Received a new pincode request"*.
3. IOBluetooth receives that request as pairing type 0, *"Just Works Pairing … Not presenting any modal sheet"*, and accepts it with an empty key.
4. The PIN is never sent, and pairing times out with error `0x1f`.

This happened with all six PIN requests the keyboard sent before it was first paired. The first five, three of them from `blueutil --pair`, failed. The sixth was answered by this app's fix and paired.

After that, the keyboard was removed from Bluetooth settings and paired again. That time macOS reported the request correctly (type 6), the fix wasn't needed, and the app paired on the first attempt. So the bug seems to affect keyboards the Mac has never paired with; why is not known. The app handles both cases.

The app replaces that one handler **inside its own process** and answers with the real PIN (type 6). It changes no system files or settings. See [`Sources/PinFix.swift`](Sources/PinFix.swift).

Many guides suggest setting `ClassicPairingEnabled`. On 26.7.5 that name appears neither in `bluetoothd` nor in the shared system libraries, so it most likely does nothing there. The app paired the keyboard with the setting absent.

## Limits

- It uses private macOS functions, so a system update can break it. The app then says the version isn't supported.
- Typing at the FileVault unlock screen after a restart may not work. Keep another keyboard available.
- Keyboards that don't look like an A1016 are never paired without asking you.

## Installing

The app isn't notarized by Apple, so macOS blocks the first launch. Open **System Settings → Privacy & Security** and click **Open Anyway**, or build it yourself:

```bash
./build.sh
```

This needs the Xcode Command Line Tools and creates `build/Bluetooth Keyboard A1016.app`.

## Credits

- [toy/blueutil](https://github.com/toy/blueutil) and its [A1016 discussion](https://github.com/toy/blueutil/issues/71)
- [Sunbelife/a1016-keyboard-macos](https://github.com/Sunbelife/a1016-keyboard-macos), a command-line tool, for the six-zero PIN

[MIT license](LICENSE). Not affiliated with Apple.
