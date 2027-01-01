# Commodore 128

The Commodore 128 and 128D for TRX64U MultiCore on the C64 Ultimate and the Ultimate 64 Elite II (XC7A50T or XC7A100T).

| Core | Folder | Version |
|---|---|---|
| Commodore 128 | `cores/c128/` | 0.9.0 |

Each core is a large core: its own bitstream, its own `.cor`, its own app. State in the registry: maintained.

C128 and C128D: the 8502 with the Z80, the MMU, the VIC-II and the 80-column VDC with 64 KiB, two SIDs, both CIAs, drive A as a 1541, 1571 or 1581, a REU and the datasette port.
The picture goes to HDMI and to the A/V port.

## New in 0.9.0

- **Apps on F6**: the core's menu has the page `Apps` as soon as an application with a page of its own is installed, for example the terminal (`terminal.u2a`). You add one in the File Browser of the host with **A** (MultiCore 0.4.1).
- **A USB stick comes back** after a failed transfer. Before, one failed read or write gave the stick up until a restart ([#575](https://github.com/Jondalar/TRX64U-MultiCore/issues/575)).
- **`SD` is on the screen only while an SD card is in.**
- Built with SDK 0.13.0. The bitstreams are those of 0.8.0.

## New in 0.8.0

- **The LEDs of the case** show what you choose in the host's F8 System (`LED 1` to `LED 3`, MultiCore 0.4.1). `Drive` follows the activity of drive A.
- **Optical sound**: the 3.5 mm audio jack is also an optical S/PDIF output (a mini-TOSLINK cable). It carries the sound of the core.
- **A steadier picture for capture devices**: the sync of the picture is corrected. The pause after a change of the picture and the time of the question follow the host's `Sync pause` and `Confirm time` (MultiCore 0.4.1).
- **ROM versions**: the menu names a known dump of a ROM, and the host's ROM import (F8 System > `Cores and ROMs`, key **I**) finds such a dump under any file name. No file is refused for its checksum. The 72 KiB image `boot0.rom` has no sum.
- **For scripts on the network**: the core describes status panels (the drives, the machine, sound, input) and its own operations to clients of its web interface.
- **Bug report** in the core's F8 writes the report now. Before, it did nothing ([#563](https://github.com/Jondalar/TRX64U-MultiCore/issues/563)).
- Built with SDK 0.11.0.

## New in 0.7.0

- **For both FPGAs**: a release holds one file for a board with the XC7A50T (`c128.cor`) and one for a board with the XC7A100T (`c128_100T.cor`), with the same version. F8 System of host 0.4.0 shows the board's FPGA. On the card the name is always `c128.cor`.
- **`Reset` and `Restart Core`** are the first two rows of F1. `Reset` resets the machine. `Restart Core` starts the core completely new, as from the host's menu: the core, the ROMs and the settings. The files in the media slots stay in. This needs MultiCore 0.4.0; an older host loads the ROMs again and resets the machine. The rows `Reload ROMs, reset` and `Restart core` in F8 are gone.
- **A web page for the running core**: open the board's address in a browser and enter the PIN of the host's page. The page shows the core's menu, media and settings. The PIN and the access key for scripts are the host's, one for all cores built with this change; host 0.4.0 sets them (F8, tab Network).
- **One MultiCore folder**: the core finds the library of the network drives in the MultiCore folder of host 0.4.0, no longer only in the flash.

## 40 and 80 columns

A C128 has two video chips that run at the same time: the VIC-IIe (40 columns) and the VDC (80 columns). Three rows under F5 C128 look alike and do different
things:

| Row (F5, tab C128) | What it does |
|---|---|
| 40/80 DISPLAY key | The 40/80 DISPLAY key of the C128 keyboard. It tells the *program* which screen to use. BASIC and CP/M read it at a reset, BASIC also at RUN/STOP + RESTORE; other programs when they like. The key alone moves no picture: the next RUN/STOP + RESTORE or reset puts BASIC on the chosen screen, and the picture goes there, also with Auto switch `Off`. The row acts at once and keeps its position over a reset. F11 on a USB keyboard is the same key, and the row follows it. |
| Picture shown | The chip HDMI *shows*, like the input switch of a monitor. The row names the one that is shown now. A choice in this row is stored and is also the picture after a start and after a reset (after a changed 40/80 DISPLAY key only until BASIC is up); a change by a hotkey or by Auto switch is not stored. At READY and in the monitor the typing goes along: the core presses ESC, X for you. |
| Picture on A/V port | `Same as HDMI`, or `The other chip`: with a second monitor on the A/V port both screens are visible, as on a C128 with two monitors. The open menu is on both. |

`Auto switch` moves the shown picture when the program changes to the other chip and the one before has been quiet for the `Auto switch time`. A choice by hand
(the row, the hotkey, F12 on a USB keyboard) stays until the program changes its chip; with Auto switch `Off` it stays until the next RUN/STOP + RESTORE.

The hotkey `Picture 40 / 80` is CTRL + D. F7 Hotkeys lists it and changes it. It switches the picture and the typing together: while BASIC 7 or the monitor waits
for a key, the core has the KERNAL go to the screen you chose. ESC, then X does that part by hand. While a program runs, and in C64 and Z80 mode, only the picture changes.

## SID

Two SIDs, each a 6581 or an 8580 (F5, tab Audio). `reDIP:SID 1 digi level` and `reDIP:SID 2 digi level` make samples audible that a program plays through the volume
register `$D418`. On an 8580 they are nearly silent, as on the real chip: choose `Low`, `Medium` or `High` to hear them. `Auto` does what the chosen chip does (6581 full
level, 8580 none), `Off` is none. TRX64 Ultimate has the same setting under the same name.

## ROMs

Not in this repository and not in a `.cor`. The core reads the 72 KiB image `boot0.rom` or the ROM files under VICE's names from its ROM folder; the menu
names a missing one.

## Get it

Install from the host menu (F5 Download) once the core is in the [registry](https://github.com/trx64-mc/registry), or take the `.cor` of a
[release](https://github.com/trx64-mc/c128/releases) and copy it to `cores/` on the USB stick or the SD card. `manifest.json` and `SHA256SUMS` beside it give its SHA-256.

## Build

[BUILD.md](BUILD.md). Everything the bitstream is built from is in this repository.

## Issues and changes

Report problems with this core in the [issues of TRX64U MultiCore](https://github.com/Jondalar/TRX64U-MultiCore/issues), not in this repository. [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

GPL-3.0 ([LICENSE](LICENSE)). Files copied from elsewhere keep their own notices ([LICENSING.md](LICENSING.md), [PROVENANCE.md](PROVENANCE.md)).
