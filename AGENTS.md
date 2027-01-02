# Breakanoid

Follow [the arcade workflow](docs/ARCADE_WORKFLOW.md). The target is the
World older Arkanoid parent in WolfMAME 0.256 with the original Z80 and MCU.

- Never download game ROMs. Keep the supplied input read-only. Keep archives,
  chips, generated artifacts and Ghidra projects local. Only bootstrap may
  import original program data. The assembler uses the independent sources.
- Read the canonical hardware map, game traces and docs/PROGRESSIVE.md.
  Keep gameplay changes in src/breakanoid/asm. Preserve Classic including
  cabinet options, physics and normal progression. The variation must remain
  bound to the recorded original in BASELINE.json.
- Preserve the original CPU map, chips, MCU and all integrity checks.
  Check the approved edit spans, low page sums, FF count, interrupt path,
  task stacks, player swap, VRAM and work RAM before growing the patch.
- Run ./build.ps1 -Tree originals for canonical changes, ./build.ps1
  -SkipDeployment for the variation, then python tools/test_game.py.
  CI uses -SkipPackaging and builds the original first. Maintain both
  Ghidra imports using tools/Initialize-Ghidra.ps1 and the anchor lists.
  Reimport replaces the database view. Keep new analysis reproducible.
- Keep local play isolated using Start-Mame.ps1. The owner has given
  standing approval to replace only the installed Breakanoid variation at
  C:\games\mame\MAME 0.158 ROMs\arkanoid.zip without a backup. After a
  successful local variation build and full game tests, copy the exact
  tested archive there without asking again and verify the installed copy.
  Keep canonical builds, source-only builds and CI isolated. Never release
  automatically. Separate scripted checks from manual verification and
  hardware clearance.
