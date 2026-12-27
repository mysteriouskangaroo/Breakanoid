param([ValidateSet('originals','breakanoid')][string]$Tree='originals')
$root=Split-Path -Parent $PSScriptRoot
Push-Location $root
$old=$env:JAVA_TOOL_OPTIONS
try {
    $headless=Join-Path (Get-Content project.json -Raw | ConvertFrom-Json).ghidra 'support/analyzeHeadless.bat'
    $out="$root\src\$Tree\build"
    $report=Get-Content "$out\verification.json" -Raw | ConvertFrom-Json
    if($report.status -ne 'passed' -or $report.program -ne (Get-FileHash "$out\program.bin").Hash){throw 'Build first'}
    $env:JAVA_TOOL_OPTIONS="-Duser.home=$root\build"
    $anchors=@("$root\tools\anchors.txt")
    if($Tree -eq 'breakanoid'){$anchors+="$root\tools\variation.txt"}
    $log="$out\ghidra.log"
    & $headless "$root\src\$Tree\ghidra" Arkanoid -import "$out\mapped.bin" -overwrite -loader BinaryLoader -loader-baseAddr 0 -processor 'z80:LE:16:default' -scriptPath "$root\tools" -preScript SeedArkanoid.java @anchors -analysisTimeoutPerFile 150 *> $log
    if($LASTEXITCODE -or !(Select-String $log -Pattern 'Applied Arkanoid anchors [1-9]' -Quiet) -or (Select-String $log -Pattern '^ERROR|timed out|REPORT SCRIPT ERROR' -Quiet)){Get-Content $log -Tail 15; throw 'Ghidra analysis failed'}
    Get-Content $log -Tail 6
} finally {$env:JAVA_TOOL_OPTIONS=$old; Pop-Location }
