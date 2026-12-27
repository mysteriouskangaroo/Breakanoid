# World parent traces

Reset 0000 goes through 17A7 and the RAM test at 2DD3. 0340 streams
0000-BFFE to the MCU. The MCU accumulates the low byte of the sum and
the low byte of the count of FF values, comparing with 03C9 and 03CA
(0B and 57). The Z80 expects 55 and zero. Later code also checks 4 KiB
page sums (05BA, 3628, 4EEF, 67DB, 9196, 97B3, 980D, 98FC and 9958)
and compares duplicate code spans. Preserve every page sum and comparison.

0038 refreshes inputs and sprite data at 15BE and services scores via 23B5.
00A9 schedules tasks using the vector table at 0330. RST 20 yields one
frame. 92EE prompts for Start after a credit. 9349 debits the requested
players. 9367 copies the DIP count to ED76 and ED7B. 93CB selects a player
and restores ED71 (lives) and ED88 (grid pointer).

965B requests stage data from the MCU. The loop at 971C copies 234 cells.
055B is level data, while task 05B5 draws the field using 5575. Each cell
occupies two tiles. Index A maps to E706 + 2 * floor(A/13) - 128 * (A%13)
at 5ACA. The Stage 1 band occupies indices 52 through 129. ED83 counts
breakable cells. 07C3 sends it to the MCU to detect completion. Task 3623
uses EF64 for enemies. 4EEA processes metal hits.

10CA moves a ball. 1318 resolves paddle collisions, 1442 checks the roof,
56C0 detects brick contacts. 5854 resolves a cell through the MCU and 5916
uses bit 1 to permit capsule generation. 599A awards points before clearing
the cell. 2785 tests for score-based lives. 0A6A detects last-ball loss,
956E subtracts a life, and 9B74 tests the continue option after game over.
