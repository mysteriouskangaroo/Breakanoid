# Arkanoid World hardware

WolfMAME 0.256 parent arkanoid, World older, region byte 33. The local
0.158 merged template uses older labels. Bootstrap identifies all inputs
against the installed driver's manifest and retains only the required set.
MAME's separate 115 byte bootstrap is present in the original P5 dump at
0785-07F7. No additional ROM download is needed.

| Z80 address | Role |
| --- | --- |
| 0000-7FFF | IC17, 32 KiB |
| 8000-BFFF | IC16, first half of 32 KiB. Preserve the physical tail |
| C000-C7FF | 2 KiB work RAM, mirrored at C800 |
| D000/D001 | AY register and data, DIP inputs |
| D008 | Board latch, including MCU reset and screen flip |
| D00C | Start, coin and MCU status |
| D010 | Button read and watchdog write |
| D018 | 68705P5 mailbox |
| E000-E7FF | Attribute and tile pairs on a rotated 32 by 32 grid |
| E800-E83F | Sprite records, copied from C47D |
| E840-EFFF | RAM including both players' boards and scores |

Z80 6 MHz, MC68705P5 3 MHz. See the local driver manifest and
[MAME driver](https://github.com/mamedev/mame/blob/mame0256/src/mame/taito/arkanoid.cpp).
The CPU view ends at BFFF. The Ghidra import deliberately excludes the tail.
Physical PCB revision, schematic and timing review are open.
