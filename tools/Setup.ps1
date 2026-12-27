$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$cfg=Get-Content "$root/project.json" -Raw | ConvertFrom-Json
$asm=Join-Path $root $cfg.assembler
if(!(Test-Path $asm)){
    $zip="$root/build/sjasmplus.zip"
    New-Item -ItemType Directory -Force "$root/build" | Out-Null
    Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/z00m128/sjasmplus/releases/download/v1.24.1/sjasmplus-1.24.1.win.zip' -OutFile $zip
    if((Get-FileHash $zip).Hash -ne '00e8daabdc27903229d9cfe894e3efed371190cbf0348de0553ba291fdbcc2e4'){throw 'Unexpected assembler archive'}
    Expand-Archive -LiteralPath $zip -DestinationPath "$root/build" -Force
}
if((Get-FileHash $asm).Hash -ne '8ECEE2FE6C1E3C34E59A5574D07F65670C000D43CA47072E79F2A6341C5B2A5F'){throw 'Unexpected assembler version'}
