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
    # 33 assembled packed streams against the canonical source build.
    bases = [int(s,16) for s in """
        bf15 0138 be2b 04cb 0fe0 14d4 16bd 1f42 22ca 297c 300d
        345c 410a 41f4 4e00 5042 548a 5bbf 5cc1 5dab 64f8 66a8
        6839 7403 74ed 75d8 7dae 7f98 871e 8fbe 90a8 9cf4 9ddf
    """.split()]

    for i, base in enumerate(bases):
        ptr = int.from_bytes(data[0xfe0+2*i:0xfe2+2*i], 'little')
        check(ptr and ptr < 0xc000, f'missing packed map {i+1}')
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
    """Build the prompt, menu, status indicators and the death notice and rotating pills locally."""
    # The rotated sprite hardware reads the right tile first. The native
    # READY pairs already exist and need no new graphics.
    plane = 'a75__03.ic64'
    others = ('a75__04.ic63', 'a75__05.ic62')
    font = chips[plane]
    out = bytearray(font)
    pairs = {0x38:'GE', 0x3a:'T '}
    for index, letters in pairs.items():
        offset = 16*index
        for name in (plane, *others):
            check(chips[name][offset:offset+16] == bytes(16), 'occupied title pair')
        for side, letter in enumerate(reversed(letters)):
            src = 8*ord(letter)
            dst = offset + 8*side
            check(all(not any(chips[n][src:src+8]) for n in others), 'font planes')
            out[dst:dst+8] = font[src:src+8]
    chips[plane] = bytes(out)
    # Use vacant sprite pairs for the two new capsules.
    # Pairs are stored in right-to-left column order.
    planes = (plane, *others)
    def put_pair(pair, pixels):
        start = pair * 16
        for bit, name in enumerate(planes):
            buf = bytearray(chips[name])
            blank = 255
            check(buf[start:start+16] == bytes([blank])*16, f'occupied sprite {pair:x}')
            for x in range(16):
                buf[start+15-x] = sum(((pixels[y][x] >> bit) & 1) << (7-y) for y in range(8))
            chips[name] = bytes(buf)

    # NEXT is a tile overlay, not a sprite. Match the native DrawStage
    # pattern at playfield columns 19-22, row 28. Palette index zero
    # is white in all four floor palettes, so clear only the ink bits.
    for scene, (base, period) in enumerate(((0x186,3),(0x192,4),(0x1a2,4),(0x1b2,4))):
        for i, char in enumerate("NEXT"):
            tile = base + 4*((25-19-i) % period)
            dst = 8*(0x10+4*scene+i)
            mask = font[8*ord(char):8*ord(char)+8]
            for name in planes:
                buf = bytearray(chips[name])
                check(buf[dst:dst+8] == bytes([255])*8, 'occupied NEXT tile')
                for offset, ink in enumerate(mask):
                    buf[dst+offset] = buf[8*tile+offset] & ~ink
                chips[name] = bytes(buf)

    # White native digits on floor colors. Two bricks and a downward
    # arrow show returns to the next drop. A snowflake marks frozen returns.
    def hud_tile(tile, pixels):
        for bit, name in enumerate(planes):
            buf = bytearray(chips[name])
            start = tile * 8
            check(buf[start:start+8] == bytes([255])*8, f'occupied HUD tile {tile:x}')
            for x in range(8):
                buf[start+7-x] = sum(((pixels[y][x] >> bit) & 1) << (7-y) for y in range(8))
            chips[name] = bytes(buf)

    # The credit selector alone uses these vacant tiles in the second
    # graphics bank. Each group streams top to bottom, then left to right.
    # Palette 18h has black, white, orange, cyan, green and red in
    # slots 0 and 2-6. The same pixels become greys in palette 17h.
    def menu_strip(base, rows):
        width = len(rows[0])
        check(width % 8 == len(rows) % 8 == 0 and
              all(len(row) == width for row in rows), 'menu tile alignment')
        for x in range(0, width, 8):
            for y in range(0, len(rows), 8):
                hud_tile(base, [row[x:x+8] for row in rows[y:y+8]])
                base += 1
        return base

    # Recessed vertical ends and a repeatable center, five tiles tall.
    bezel = [[0]*24 for _ in range(40)]
    for y, row in enumerate(bezel):
        for x in range(24):
            dx, dy = min(x, 23-x), min(y, 39-y)
            d = min(dx, dy, dx+dy-4)
            if d == 0:
                row[x] = 4
            if d == 1:
                row[x] = 2 if y < 3 else 1
            if d == 3 and dx < 6:
                row[x] = 3
    check(menu_strip(0x802, bezel) == 0x811, 'panel borders')

    # Wide, slanted two-tone lettering with wing bars.
    heading = [[0]*112 for _ in range(8)]
    glyphs = {
        'G': (30,33,32,39,33,33,30), 'A': (12,30,33,33,63,33,33),
        'M': (33,51,45,45,33,33,33), 'E': (63,32,32,62,32,32,63),
        'S': (31,32,32,30,1,1,62), 'L': (32,32,32,32,32,32,63),
        'C': (31,32,32,32,32,32,31), 'T': (63,12,12,12,12,12,12),
    }
    x = 13
    for ch in 'GAME SELECT':
        if ch == ' ':
            x += 5
            continue
        for y, bits in enumerate(glyphs[ch]):
            for dx in range(6):
                if bits & (32 >> dx):
                    col = x + dx + (6-y)//3
                    for w in (0,1):
                        heading[y+1][col+w] = 5
                        heading[y][col+w] = 2 if y < 4 else 4
        x += 8
    for y in (1,3,5):
        for x in range(y+1, 11):
            heading[y][x] = heading[y][111-x] = 3
    check(menu_strip(0x811, heading) == 0x81f, 'menu title')

    # Miniature playfields, including a miniature Vaus and ball.
    def scene():
        pic = [[0]*48 for _ in range(24)]
        for x, y in ((1,12), (7,18), (12,9), (32,16), (43,13), (36,3)):
            pic[y][x] = 2
        return pic

    def brick(pic, x, y, ink):
        pic[y][x:x+7] = [2] + [ink]*6
        pic[y+1][x:x+7] = [ink]*7
        pic[y+2][x:x+7] = [ink]*6 + [1]

    classic = scene()
    for row, ink in enumerate((6,3,5)):
        for column in range(6):
            if (row, column) not in ((1,3), (2,2), (2,3)):
                brick(classic, 8*column, 4*row, ink)
    for y, line in enumerate(('0220000000000000000220',
                              '6334222222222222224336',
                              '6334111111111111114336',
                              '0664222222222222224660')):
        classic[20+y][7:29] = map(int, line)
    for i in range(4):
        classic[18-i][22+i] = 4
    for i, line in enumerate(('0220','2222','2222','0220')):
        classic[11+i][26:30] = map(int,line)

    march = [[0]*48 for _ in range(24)]
    for y, ink in ((0,4), (4,4), (12,5), (16,3)):
        for x in (0,8,32,40):
            brick(march,x,y,ink)
    for x in (16,24):
        brick(march,x,0,4)
        brick(march,x,4,4)
    for top in (8,15):
        for dx in range(-6,7):
            yy = top + 4 - abs(dx)*2//3
            for x in (23+dx,24+dx):
                for y in range(3):
                    march[yy+y][x] = 2 if y == 0 else 3

    timer = [[0]*48 for _ in range(24)]
    for y, width in ((5,11),(9,17),(13,13),(17,8)):
        for x in range(20-width, 20):
            timer[y][x] = 4
            timer[y+1][x] = 2
    for y in range(24):
        for x in range(18,44):
            r = (x-30)**2 + (y-13)**2
            if r <= 109:
                timer[y][x] = 2 if r >= 93 else 3 if r >= 68 else 0
    for y in (0,1):
        timer[y][27:34] = [3]*7
    timer[2][29:32] = [2]*3
    for x,y in ((30,6),(23,13),(30,20),(37,13)):
        timer[y][x] = 2
    for i in range(6):
        timer[13-i][30] = 4
        timer[13-i][31] = 4
        timer[13-i][30+i] = 6
    timer[13][30] = 2
    for i, pic in enumerate((classic, timer, march)):
        base = 0xfca + 18*i
        check(menu_strip(base, pic) == base+18, 'mode preview')

    drop = (0xee,0xee,0x00,0x10,0x7c,0x38,0x10,0x00)
    ice = (0x24,0xa5,0x66,0x3c,0x66,0xa5,0x24,0x00)
    masks = [font[8*n:8*n+8][::-1] for n in range(ord('0'),ord('9')+1)]
    for rows in (drop, ice, (0,)*8):
        masks.append([sum(((row >> (7-x)) & 1) << (7-y) for y, row in enumerate(rows))
                      for x in range(8)])
    # Pack a 5x7 RANK into three tiles. The fourth column remains
    # actual scrolling floor, just like the gap after the meter.
    letters = ((30,17,17,30,20,18,17), (14,17,17,31,17,17,17),
               (17,25,25,21,19,19,17), (17,18,20,24,20,18,17))
    columns = []
    for letter in letters:
        for x in range(5):
            columns.append(sum(((row >> (4-x)) & 1) << (7-y) for y, row in enumerate(letter)))
        columns.append(0)
    rank = [columns[x:x+8] for x in range(0,24,8)]
    for base, label in ((0x02, 0x724), (0x1c2, 0x754)):
        for i, mask in enumerate(masks+rank):
            pixels = [[0 if mask[x] & (128 >> y) else
                       (1 if base == 0x1c2 else (3 if x%4 >= 2 else 4))
                       for x in range(8)] for y in range(8)]
            hud_tile(base+i if i < len(masks) else label+i-len(masks), pixels)

    # Solid vertical slices. Hue changes at speeds 6, 7 and 8.
    # Within a speed, change shade only where the normal interval
    # drops to three, two or one returns (ranks 13, 31 and 51).
    plain = (0x28,0x58,0x5f,0x60,0x64,0x67,0x68,0x7c)
    start = (0xa0,0xbc,0xbd,0xbe)
    tick = (0x2d,0x2c,0x85,0xc4,0xc5,0xc6,0xc7,0x5c)
    ice = (0xda,0x8c,0x8d,0x8e,0x8f,0x90,0x94,0x95)
    fast = (0x2d,0x85,0x98,0x9c,0x9e,0x9f)
    rank = (0xdb,0xdc,0xdd,0xde,0xdf)
    top = (0x84,0x86,0x87,0x88,0x96,0x97,0xc8)
    for ids in (start, tick, plain, ice, fast, rank, top):
        for i, tile in enumerate(ids, 1):
            if ids == fast and i <= 2:
                continue  # first two speed-7 widths share TickSpan
            width = round(8*i/len(ids))
            split = 3 if ids == fast else 6 if ids == top else 8 if ids in (start, tick) else 0
            pixels = [[(3 if x < split else 4) if x < width else 5
                       for x in range(8)] for _ in range(8)]
            if ids in (tick, fast, top):
                pixels[0][0] = pixels[7][0] = 1
            if ids == ice:
                # Both capsules unlock at rank 26. Keep one clear pixel
                # between the F and R on the shared eight-pixel tile.
                letter = ('11101110','10001001','11001110','10001010','10001001')
                for y, row in enumerate(letter, 1):
                    for x, bit in enumerate(row):
                        if bit=='1':
                            pixels[y][x] = 0
            hud_tile(0x700+tile, pixels)

    # One 24-pixel brick with BONUS lettering and a bright plus.
    # Keep the adjacent point value in the full-size floor font.
    letters = ('65656', '75557', '57775', '55557', '74717', '02720')
    badge = [[4]*24] + [[5]*24 for _ in range(6)] + [[4]*24]
    for i, rows in enumerate(letters):
        for y, mask in enumerate(rows, 1):
            for x in range(3):
                if int(mask) & (4 >> x):
                    badge[y][1+4*i+x] = 2 if i < 5 else 3
    for k in range(3):
        hud_tile(0x74c+k, [row[8*k:8*k+8] for row in badge])

    mask = (0x00,0x00,0x44,0x28,0x10,0x28,0x44,0x00)
    for base in (0x72c,0x75c):
        pixels = [[0 if mask[y] & (128 >> x) else
                   (1 if base == 0x75c else (3 if x%4 >= 2 else 4))
                   for x in range(8)] for y in range(8)]
        hud_tile(base+2,pixels)

    # Seven free sprite slots beside the nine native explosion pieces.
    # Narrow white letterforms fit a single line over the board at Y=176.
    glyphs = {
        '1':(2,6,2,2,2,2,7), '0':(14,17,19,21,25,17,14),
        'S':(15,16,16,14,1,1,30), 'P':(30,17,17,30,16,16,16),
        'E':(31,16,16,30,16,16,31), 'N':(17,25,25,21,19,19,17),
        'A':(14,17,17,31,17,17,17), 'L':(16,16,16,16,16,16,31),
        'T':(31,4,4,4,4,4,4), 'Y':(17,17,10,4,4,4,4),
        'F':(31,16,16,30,16,16,16), 'O':(14,17,17,17,17,17,14),
        'R':(30,17,17,30,20,18,17), 'D':(30,17,17,17,17,17,30),
        'H':(17,17,17,31,17,17,17)
    }
    notice = [[0]*112 for _ in range(8)]
    x = 0
    for ch in '10S PENALTY FOR DEATH':
        if ch == ' ':
            x += 2
            continue
        width = 3 if ch == '1' else 5
        for y,row in enumerate(glyphs[ch]):
            for dx in range(width):
                notice[y][x+dx] = (row >> (width-1-dx)) & 1
        x += width+1
    check(x == 112, 'death notice width')
    for i in range(7):
        put_pair(0x3e6+i, [row[16*i:16*i+16] for row in notice])

    # Read the plain back of the supplied L capsule. Both L and S use
    # these shell colors. Keep its silhouette, end caps and highlights
    # unchanged while the face and its shadow wrap over the cylinder.
    def pixel(pair, x, y):
        return sum(((chips[n][pair*16+15-x] >> (7-y)) & 1) << bit
                   for bit, n in enumerate(planes))
    for base, glyph in ((0x3f0, ('111110','110011','111110','110110','110011')),
                        (0x3f8, ('111111','110000','111110','110000','110000'))):
        for frame, top in enumerate((1,3,5,6,7,-4,-3,-1)):
            pixels = [[pixel(0x194, x, y) for x in range(16)] for y in range(8)]
            for offset, ink in ((1,1),(0,3)):
                for y, row in enumerate(glyph):
                    line = top+y+offset
                    if 0 <= line < 7:
                        for x, value in enumerate(row):
                            if value == '1':
                                pixels[line][5+x+offset] = ink
            put_pair(base+frame, pixels)
    return {name: digest(chips[name]) for name in (plane, *others)}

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
