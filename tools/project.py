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

def check_tournament(data, ref):
    # The independent digest covers only the 32 grids in MCU round order.
    # This also runs on a source-only build, without the Tournament archive.
    games = bytearray()
    def word(p):
        return int.from_bytes(data[p:p+2],'little')
    for i in range(32):
        p = word(0x18bf+2*i)
        grid = bytearray()
        while True:
            check(0x18ff<=p<0x1f1b or 0xb668<=p<0xb7f3, f'Tournament map pointer {i+1}')
            token = data[p]
            p += 1
            if token == 127:
                break
            if token <= 30 or token==255:
                grid.append(token)
            else:
                offset = data[p]
                p += 1
                check(131<=token<=254 and 0<offset<=len(grid), 'Tournament span')
                for _ in range(token-128):
                    grid.append(grid[-offset])
            check(len(grid)<=234,'Tournament grid overrun')
        check(len(grid)==234,'short Tournament grid')
        games.extend(grid)
    check(digest(games)=='45b236672227a39e390491e01ab0750fc25cd2dac87f698107663f9fc650d432','Tournament layouts')
    # Compare each list in the two traversal directions through both tables.
    directory=word(0xb45b)-2
    check(word(0xb468)==directory+28,'reverse art table')
    count=0
    for i in range(15):
        old=int.from_bytes(ref[0xb4a6+2*i:0xb4a8+2*i],'little')
        new=word(directory+2*i)
        while data[new]!=255:
            n=data[new]
            check(n<84,'art offset')
            c,b=data[0xb5c0+2*n:0xb5c2+2*n]
            row=bytes((0,83 if n==44 else n,b&127,c,28 if b&128 else 14))
            check(row==ref[old:old+5],f'art frame {i} at {old:04x}')
            old+=5
            new+=1
            count+=1
        check(ref[old]==255,'short art frame')
    check(count==233,'animation length')
    return dict(layouts=32, cells=len(games), animation_writes=count)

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

def add_prompt_sprites(chips, program):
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

    # The logo's 32 empty cells are hidden by MaskVariety. Read the
    # display order from the assembled strips, including both row lengths.
    word = [[0]*128 for _ in range(16)]
    glyphs = {
        'V': (17,17,17,17,10,10,4), 'A': (14,17,17,31,17,17,17),
        'R': (30,17,17,30,20,18,17), 'I': (7,2,2,2,2,2,7),
        'E': (31,16,16,30,16,16,31), 'T': (31,4,4,4,4,4,4),
        'Y': (17,17,10,4,4,4,4)
    }
    # Slanted lettering, orange outline and a narrow horizon stripe.
    ink = set()
    pos = 18
    for ch in 'VARIETY':
        width = 3 if ch == 'I' else 5
        for y in range(14):
            for x in range(width*2):
                if glyphs[ch][y//2] & (1 << (width-1-x//2)):
                    ink.add((pos+x+(13-y)//4, y+1))
        pos += width*2+4
    for x,y in ink:
        for dx,dy in ((0,-1),(-1,0),(1,0),(0,1)):
            word[y+dy][x+dx] = 7
    for x,y in ink:
        word[y][x] = {6:6,7:5,8:4,9:3}.get(y,2)
    for y,width in ((5,13),(8,10),(11,7)):
        for x in range(15-width,15):
            word[y][x] = word[y][127-x] = 7
    for row in range(2):
        offset = 0x340b+17*row
        for col,tile in enumerate(program[offset+1:offset+17]):
            for bit,name in enumerate(planes):
                buf = bytearray(chips[name])
                check(buf[8*tile:8*tile+8] == bytes(8), 'occupied subtitle tile')
                for x in range(8):
                    buf[8*tile+7-x] = sum(((word[row*8+y][8*col+x] >> bit) & 1) << (7-y) for y in range(8))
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

    # Four 12x6 panels and a 22x4 panel. Every strip is two tiles
    # high. Store only in vacant tile pairs in the upper graphics bank.
    def miniature():
        return [[0]*48 for _ in range(16)]

    def blocks(pic,rows):
        for top,ink,columns in rows:
            for col in columns:
                x = col*8
                pic[top][x:x+7] = [2]+[ink]*6
                pic[top+1][x:x+7] = [ink]*7
                pic[top+2][x:x+7] = [ink]*6+[1]

    classic = miniature()
    blocks(classic,[(0,6,range(6)),(4,3,[0,1,2,4,5]),(8,5,[0,1,5])])
    classic[13][9:29]=[6,3,3,4]+[2]*12+[4,3,3,6]
    classic[14][9:29]=[6,3,3,4]+[1]*12+[4,3,3,6]
    classic[15][10:28]=[6]*2+[2]*14+[6]*2
    for y in (8,9,10):
        classic[y][27:30]=[2]*3

    def streaks(pic):
        for y,x in ((4,7),(7,1),(10,5)):
            pic[y][x:17]=[4]*(17-x)
            pic[y+1][x+2:17]=[2]*(15-x)

    timer=miniature()
    streaks(timer)
    for y in range(16):
        for x in range(20,37):
            r=(x-28)**2+(y-8)**2
            if r<=55:
                timer[y][x]=2 if r>=42 else 3 if r>=30 else 0
    timer[0][26:31]=[3]*5
    for i in range(5):
        timer[8-i][28]=4
        timer[8-i][28+i]=6
    timer[8][28]=2

    def trophy(speed):
        pic=miniature()
        if speed:
            streaks(pic)
        x=29 if speed else 24
        for y in range(2,8):
            for dx in range(-10,10):
                if y in (2,7) or dx in (-10,9):
                    pic[y][x+dx]=3
        for y,h in enumerate((8,7,7,7,7,6,6,5,4,3,1,1,3,5,6,6)):
            pic[y][x-h:x+h]=[3]*(2*h)
            if h>2:
                pic[y][x-h+1]=2
                pic[y][x+h-1]=6
        for y in range(2,7):
            pic[y][x]=6
        pic[3][x-1]=6
        pic[6][x-1:x+2]=[6]*3
        for center,y in ((x+14,5),(x-12,11)):
            for i in range(-1,2):
                pic[y][center+i]=pic[y+i][center]=2
        return pic

    march=miniature()
    blocks(march,[(0,4,range(6)),(4,4,[0,1,4,5]),(10,3,[0,1,4,5])])
    for y in (5,10):
        for x in range(-6,7):
            t=y+4-abs(x)*2//3
            march[t][24+x]=2
            march[t+1][24+x]=3

    # Custom six-pixel capitals keep a clear baseline gap even on the
    # two-line Tournament labels. The label palette matches DrawText.
    letters={
        'A':(6,9,9,15,9,9), 'B':(14,9,14,9,9,14), 'C':(7,8,8,8,8,7),
        'D':(14,9,9,9,9,14), 'E':(15,8,14,8,8,15), 'I':(7,2,2,2,2,7),
        'K':(9,10,12,12,10,9), 'M':(17,27,21,17,17,17), 'N':(9,13,13,11,11,9),
        'O':(6,9,9,9,9,6), 'P':(14,9,9,14,8,8), 'R':(14,9,9,14,10,9),
        'S':(7,8,6,1,1,14), 'T':(31,4,4,4,4,4), 'U':(9,9,9,9,9,6),
        'G':(7,8,8,11,9,7), 'V':(17,17,17,17,10,4),
        ' ':(0,)*6,
    }
    def label(*lines):
        pic=[[0]*80 for _ in range(16)]
        for line,word in enumerate(lines):
            sizes=[max(2,max(letters[ch]).bit_length()) for ch in word]
            width=sum(sizes)+len(sizes)-1
            if width>80:
                raise ValueError(word)
            x=(80-width)//2
            y=(5 if len(lines)==1 else 1+line*9)
            for ch,w in zip(word,sizes):
                for i,bits in enumerate(letters[ch]):
                    for j in range(w):
                        pic[y+i][x+j]=(bits>>(w-1-j))&1
                x+=w+1
        return pic

    def strips(base,slots,pictures):
        for pic in pictures:
            for x in range(0,len(pic[0]),8):
                start=base+next(slots)
                check(menu_strip(start,[row[x:x+8] for row in pic])==start+2,'card column')
    strips(0xe00,iter([8,10,16,18,56,58,64,66,72,74,104,106,112,114,120,122,124,126,152,160,162,168,170,172,174,176,178,184,186,216]),
           [classic,timer,trophy(False),trophy(True),march])
    strips(0xf00,iter([16,18,24,26,32,34,40,42,72,74,80,82,88,90,92,96,98,128,130,136,138,140,142,144,152,192,194,196,200,202,204,206,208,210,212,214,216,218,220,222,224,226,228,230,232,234,236,238,240,242]),
           [label("ARKANOID"),label("SPEED ARKANOID"),label("TOURNAMENT","ARKANOID"),
            label("SPEED TOURNAMENT","ARKANOID"),label("SUPER BREAKANOID","PROGRESSIVE")])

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
        check(data[0xbfff] == 0x33, 'title requires the World credit branch')
        titles = data[0x340b:0x342d]
        ids = titles[1:17]+titles[18:]
        check(titles[0] == titles[17] == 16 and len(set(ids)) == 32 and
              all(0x76 <= i < 0x100 and (i-0x70)%6 in (0,1,5) for i in ids),
              'subtitle cells outside the logo mask')
        result['classic_maps_verified'] = check_classic_maps(data,ref)
        result['tournament'] = check_tournament(data,ref)
    if local:
        with zipfile.ZipFile('roms/support.zip') as z:
            chips.update({name:z.read(name) for name in cfg['assets']})
        for name,expected in cfg['assets'].items():
            check(digest(chips[name])==expected,'unexpected support member '+name)
        if tree=='breakanoid':
            result['prompt_graphics'] = add_prompt_sprites(chips, data)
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
