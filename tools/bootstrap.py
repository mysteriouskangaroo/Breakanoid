"""One-time import of the local World parent into assembly and an asset-only template."""
from pathlib import Path
import json, subprocess, zipfile, re, hashlib, sys
cfg = json.loads(Path('project.json').read_text())
src = Path('src/originals/asm/program.asm')
support_only = sys.argv[1:] == ['--support-only']
if src.exists() and not support_only:
    raise SystemExit('Canonical assembly already exists')
labels = ([] if support_only else cfg['program']) + list(cfg['assets'])
manifest = subprocess.check_output([cfg['mame'], '-noreadconfig','-listroms','arkanoid'], text=True)
chips = {}
for name in labels:
    old = name.replace('__','-') if name!='a75__06.ic14' else 'arkanoid_68705p5.ic14'
    if name=='a75-06__bootleg_68705.ic14':
        old = 'a75-06.ic14'
    if name=='bootstrap.bin':
        # MAME 0.158 includes the 115-byte factory bootstrap in the MCU image.
        data = chips['a75__06.ic14'][0x785:0x7f8]
    else:
        result = subprocess.run([cfg['seven_zip'],'e','-so',cfg['template'],old],stdout=subprocess.PIPE)
        if result.returncode not in (0,1):
            raise ValueError(old)
        data = result.stdout
    match = re.search(re.escape(name)+r'\s+(\d+) CRC\(\w+\) SHA1\((\w+)\)',manifest)
    if not match or len(data)!=int(match[1]) or hashlib.sha1(data).hexdigest()!=match[2]:
        raise ValueError(name)
    chips[name] = data
with zipfile.ZipFile('roms/support.zip','x') as z:
    for name in cfg['assets']:
        z.writestr(name,chips[name])
if support_only:
    raise SystemExit(0)
image = b''.join(chips[name] for name in cfg['program'])
with src.open('x') as out:
    print('    org 0',file=out)
    for i in range(0,len(image),16):
        print('    db '+','.join(f'${x:02x}' for x in image[i:i+16])+f' ; {i:04x}',file=out)
    print('    assert $ == $10000',file=out)
