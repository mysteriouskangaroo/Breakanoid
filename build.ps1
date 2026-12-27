param([ValidateSet('originals','breakanoid')][string]$Tree='breakanoid',
      [switch]$SkipPackaging,[switch]$SkipDeployment)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
    $params=@('tools/project.py',$Tree)
    if ($SkipPackaging){$params+='--source-only'}
    python @params
    if ($LASTEXITCODE){throw 'Breakanoid build failed'}
} finally { Pop-Location }
