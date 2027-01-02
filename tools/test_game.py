"""Run the packaged build with fresh emulator configuration for every scenario."""
from concurrent.futures import ThreadPoolExecutor
from project import Path, check, digest, json, run

def test(case):
    name, seconds = case
    log = run(out, name, seconds)
    check(digest(package.read_bytes()) == archive, 'archive changed during test')
    return {'case':name, 'script':digest(Path('tests',name+'.lua').read_bytes()),
            'results':[s for s in log.splitlines() if s.startswith(('PASS ', 'shift', 'game over'))]}

if __name__ == '__main__':
    root = Path('src/breakanoid')
    out = root/'build'
    report = out/'game-tests.json'
    report.write_text('{"status":"incomplete"}')
    build = json.loads((out/'verification.json').read_text())
    package = out/'arkanoid.zip'
    archive = digest(package.read_bytes())
    check(build['mame']=='smoke passed' and build['archive']==archive, 'rebuild before testing')
    check(build['source']==digest((root/'asm/program.asm').read_bytes()), 'stale source')
    cases = [('smoke',36),('title',20),('menu',25),('tournament',190),('tourpair',65),('tourrace',75),('lowcorner',95),('lives',100),('roof',85),('field',300),('doubles',70),('boundary',50),
             ('march',100),('serve',55),('corner',28),('pills',100),('multi',30),('clear',35),
             ('bonus',40),('speed',36),('wide',140),('angles',32),('sweep',32),('shrink',32),('ranks',415),
             ('fade',98),('colors',90),('race',55),('speedpills',105),('carry',90),('relay',55),('times',82),('finish',70),('lap',48),('penalty',43),('bosslimit',70),('bosscost',70),('bossloss',38)]
    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(test,cases))
    report.write_text(json.dumps(dict(status='passed',archive=archive,cases=results),indent=2)+'\n')
    print('Passed',len(results),'scenarios')
