param([ValidateSet('originals','breakanoid')][string]$Tree='breakanoid', [switch]$SmokeTest)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$cfg=Get-Content "$root/project.json" -Raw | ConvertFrom-Json
$out="$root/src/$Tree/build"
$report=Get-Content "$out/verification.json" -Raw | ConvertFrom-Json
if($report.status -ne 'passed' -or $report.mame -ne 'smoke passed' -or
   (Get-FileHash "$out/arkanoid.zip").Hash -ne $report.archive -or
   (Get-FileHash "$root/src/$Tree/asm/program.asm").Hash -ne $report.source){
    throw 'Rebuild the local package first'
}
$play="$out/play"
New-Item -ItemType Directory -Force $play | Out-Null
Push-Location $play
try {
    $options=@('arkanoid','-noreadconfig','-rompath',$out,'-window','-mouse','-skip_gameinfo',
        '-pluginspath',(Join-Path (Split-Path $cfg.mame) 'plugins'))
    if($SmokeTest){
        $options+=@('-video','none','-sound','none','-nothrottle','-seconds_to_run','36',
            '-autoboot_delay','0','-autoboot_script',"$root/tests/smoke.lua",
            '-cfg_directory',"$out/loader-check")
        $log=& $cfg.mame @options
        if($LASTEXITCODE -or !($log -match 'PASS smoke') -or ($log -match 'LUA ERROR')){throw 'Launcher smoke failed'}
        $log
    } else {
        & $cfg.mame @options
        if($LASTEXITCODE){throw 'WolfMAME failed'}
    }
} finally { Pop-Location }
