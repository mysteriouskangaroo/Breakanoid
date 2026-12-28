"""Build a full socket image and test the isolated local package."""
from pathlib import Path
import hashlib, json, subprocess, sys, zipfile, tempfile

cfg = json.loads(Path('project.json').read_text())
def check(condition, message):
    if not condition:
        raise ValueError(message)

def digest(data):
    return hashlib.sha256(data).hexdigest()

def check_classic_maps(data, ref):
    # MCU stage directory at 03F7, including the final round. Validate the
    # actual assembled restoration table against the canonical source build.
    bases = [int(s,16) for s in """
        bf15 0138 be2b 04cb 0fe0 14d4 16bd 1f42 22ca 297c 300d
        345c 410a 41f4 4e00 5042 548a 5bbf 5cc1 5dab 64f8 66a8
        6839 7403 74ed 75d8 7dae 7f98 871e 8fbe 90a8 9cf4 9ddf
    """.split()]
    runs = data[0x5042:0x507a] + data[0x548a:0x5494]
    check(len(runs)==2*len(bases), 'Classic map directory')
    for i, base in enumerate(bases):
        start, count = runs[2*i:2*i+2]
        check(start+count<=234, f'Classic map bounds {i+1}')
        ptr = int.from_bytes(data[0xfe0+2*i:0xfe2+2*i], 'little')
        if ptr:
            grid = bytearray()
            while True:
                token = data[ptr]
                ptr += 1
                if token == 0x7f:
                    break
                if token <= 30 or token == 0xff:
                    grid.append(token)
                else:
                    distance = data[ptr]
                    ptr += 1
                    check(0x83 <= token <= 0xfe and 0 < distance <= len(grid), f'bad span {i+1}')
                    for _ in range(token & 127):
                        grid.append(grid[-distance])
                check(len(grid) <= 234, f'long map {i+1}')
            check(len(grid) == 234, f'short map {i+1}')
        else:
            grid = bytearray(data[base:base+234])
        if i in (0,12,18,25,29):  # RestoreHead clears the other blank span first.
            grid[:52] = bytes(52)
        if i==28:  # RestoreParts clears the last four rows of round 29.
            grid[182:] = bytes(52)
        grid[start:start+count] = bytes(count)
        check(grid==ref[base:base+234], f'Classic map {i+1}')
    return len(bases)

def run(out, case, seconds=36):
    work = out / case
    work.mkdir(exist_ok=True)
    log = work / 'log.txt'
    with tempfile.TemporaryDirectory(dir=work) as tmp, log.open('w') as f:
        r = subprocess.run([cfg['mame'],'arkanoid','-noreadconfig','-rompath',out.resolve(),
            '-cfg_directory',Path(tmp).resolve(),'-window','-video','none','-sound','none',
            '-nothrottle','-skip_gameinfo','-seconds_to_run',str(seconds),'-autoboot_delay','0',
            '-autoboot_script',Path('tests',case+'.lua').resolve(),
            '-pluginspath',Path(cfg['mame']).parent/'plugins'],
            stdout=f,stderr=subprocess.STDOUT,cwd=work,timeout=140)
    text = log.read_text(errors='replace')
    print('\n'.join(line for line in text.splitlines() if line.startswith('PASS ')) or text[-550:])
    check(not r.returncode and 'PASS '+case in text and 'LUA ERROR' not in text,log)
    return text

def add_prompt_sprites(chips):
    """Build the white sprite lettering and eight menu border tiles locally."""
    # The rotated sprite hardware reads the right tile first. The native
    # READY and ON pairs already exist and need no new graphics.
    plane = 'a75__03.ic64'
    others = ('a75__04.ic63', 'a75__05.ic62')
    font = chips[plane]
    out = bytearray(font)
    pairs = {0x38:'GE', 0x3a:'T ', 0x3d:' B', 0x65:'US', 0x7d:' +', 0x80:'20'}
    for index, letters in pairs.items():
        offset = 16*index
        for name in (plane, *others):
            check(chips[name][offset:offset+16] == bytes(16), 'occupied title pair')
        for side, letter in enumerate(reversed(letters)):
            src = 8*ord(letter)
            dst = offset + 8*side
            check(all(not any(chips[n][src:src+8]) for n in others), 'font planes')
            out[dst:dst+8] = font[src:src+8]
    # Left, right, top, bottom and corners in the rotated character grid.
    for tile, x, y in ((0x73,3,None), (0x9a,4,None), (0x88,None,3), (0x8e,None,4),
                       (0x76,3,3), (0x81,3,4), (0x94,4,3), (0x99,4,4)):
        start = 8*tile
        for name in (plane, *others):
            check(not any(chips[name][start:start+8]), f'occupied border tile {tile:x}')
        for col in range(8):
            for row in range(8):
                vertical = col == x and (y is None or (row >= y if y == 3 else row <= y))
                horizontal = row == y and (x is None or (col >= x if x == 3 else col <= x))
                if vertical or horizontal:
                    out[start+7-col] |= 1 << (7-row)
    chips[plane] = bytes(out)
    return {plane: digest(chips[plane])}

def build(tree, local):
    root = Path('src',tree)
    out = root/'build'
    out.mkdir(exist_ok=True)
    report = out/'verification.json'
    report.write_text('{"status":"incomplete"}')
    if (out/'game-tests.json').exists():
        (out/'game-tests.json').write_text('{"status":"retest after build"}')
    image = out/'program.bin'
    source = root/'asm/program.asm'
    def assemble(values):
        args = [f'-DSUM{k}={v}' for k,v in values.items()]
        subprocess.run([cfg['assembler'], '--raw='+str(image), '--lst='+str(out/'program.lst'),
                        '--sym='+str(out/'program.sym'), *args, source.as_posix()],check=True)
        data = image.read_bytes()
        check(len(data)==65536,'socket size')
        return data
    corrections = {}
    if tree=='breakanoid':
        original = Path('src/originals/build/program.bin')
        baseline = json.loads((root/'BASELINE.json').read_text())
        check(digest(original.read_bytes())==baseline['program'],'build canonical source first')
        check(baseline['source']==digest((original.parent.parent/'asm/program.asm').read_bytes()),
              'baseline source changed')
        ref = original.read_bytes()
        pages = range(12)
        trial = assemble(dict.fromkeys(pages,0))
        for page in pages:
            region = slice(page*4096,(page+1)*4096)
            delta = (sum(ref[region])-sum(trial[region]))%256
            corrections[page] = delta if delta!=255 else 0x01fe
        data = assemble(corrections)
        layout = json.loads(Path('tools/layout.json').read_text())
        allowed=set()
        for start,n in layout.items():
            span=set(range(int(start,16),int(start,16)+n))
            check(not allowed.intersection(span),'overlapping edits')
            allowed.update(span)
        check(all(i in allowed or a==b for i,(a,b) in enumerate(zip(ref,data))),'outside permitted spans')
    else:
        data = assemble({})
        check(digest(data)=='5871bc1c156ec177642a31b21d8f163bf2634d087a6b0c1c7c1607d6f87701b6','canonical build identity')
    sums = bytes(sum(data[i:i+4096])%256 for i in range(0,49152,4096)).hex()
    mcu = [sum(data[:0xbfff])%256,data[:0xbfff].count(255)%256]
    check(sums=='c9a8b273118b5289db7925b8',sums)
    check(mcu==[11,87],mcu)
    check(data[:8].hex()=='f3ed560000c3a717' and data[0x38:0x3b].hex()=='3210d0','reset/IRQ')
    for i,j,n in [(0x34e,0x3ec,109),(0x15be,0x1695,40),(0x683,0x76e,32),
                  (0x942a,0x9205,46),(0x94ca,0x960e,55),(0x942e,0x9b3c,25)]:
        check(data[i:i+n]==data[j:j+n],hex(i))
    chips = {name:data[i*32768:(i+1)*32768] for i,name in enumerate(cfg['program'])}
    check(b''.join(chips.values())==data,'socket split')
    (out/'mapped.bin').write_bytes(data[:0xc000])
    result = dict(tree=tree, source=digest(source.read_bytes()), pages=sums, mcu=mcu,
                  corrections=corrections, program=digest(data),
                  sockets={k:len(v) for k,v in chips.items()}, mame='untested')
    if tree=='breakanoid':
        result['classic_maps_verified'] = check_classic_maps(data,ref)
    if local:
        with zipfile.ZipFile('roms/support.zip') as z:
            chips.update({name:z.read(name) for name in cfg['assets']})
        for name,expected in cfg['assets'].items():
            check(digest(chips[name])==expected,'unexpected support member '+name)
        if tree=='breakanoid':
            result['prompt_graphics'] = add_prompt_sprites(chips)
        package = out/'arkanoid.zip'
        with zipfile.ZipFile(package,'w') as z:
            for name,content in chips.items():
                z.writestr(zipfile.ZipInfo(name),content)
        with zipfile.ZipFile(package) as z:
            check(z.namelist()==list(chips) and all(z.read(k)==v for k,v in chips.items()),'package')
        result['archive'] = digest(package.read_bytes())
        run(out,'smoke')
        check(digest(package.read_bytes())==result['archive'],'archive changed during smoke')
        result['mame'] = 'smoke passed'
    result['status'] = 'passed'
    report.write_text(json.dumps(result,indent=2)+'\n')
    print(report)

if __name__=='__main__':
    build(sys.argv[1],'--source-only' not in sys.argv)
