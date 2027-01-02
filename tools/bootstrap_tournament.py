"""One-time read-only import of the 32 brick layouts from a local Tournament set."""
from pathlib import Path
import sys, zipfile, hashlib

def layouts(path):
    with zipfile.ZipFile(path) as z:
        # 68705 directory is big endian. The 33rd stage uses the host's DOH.
        with z.open('a75-32.ic14') as mc:
            mc.seek(0x311)
            directory = mc.read(64)
        grids = []
        for i in range(0,64,2):
            a = int.from_bytes(directory[i:i+2], 'big')
            if a+234 > 0xc000:
                raise ValueError('layout outside CPU map')
            with z.open('a75-27.ic17' if a<32768 else 'a75-28.ic16') as chip:
                chip.seek(a%32768)
                grid = chip.read(234)
            if a < 32768 < a+234:
                with z.open('a75-28.ic16') as chip:
                    grid += chip.read(a+234-32768)
            if len(grid)!=234 or any(v not in (0,3,255) and (v>30 or v%4 not in (1,2)) for v in grid):
                raise ValueError(f'bad brick grid {i//2+1}')
            grids.append(grid)
        return b''.join(grids)

if __name__ == '__main__':
    grids = layouts(sys.argv[1])
    if hashlib.sha256(grids).hexdigest() != '45b236672227a39e390491e01ab0750fc25cd2dac87f698107663f9fc650d432':
        raise ValueError('Unexpected Tournament layout set')
    with Path('roms/tournament.bin').open('xb') as out:
        out.write(grids)
    print('Validated 32 Tournament grids, 7488 cells')
