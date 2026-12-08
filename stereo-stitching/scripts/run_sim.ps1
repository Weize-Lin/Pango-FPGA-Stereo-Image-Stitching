$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$run = Join-Path ([IO.Path]::GetTempPath()) ('stereo_sim_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
Copy-Item -LiteralPath (Join-Path $project 'rtl') -Destination $run -Recurse
Copy-Item -LiteralPath (Join-Path $project 'sim') -Destination $run -Recurse
Push-Location (Join-Path $run 'sim')
try {
    & vsim -c -do run.do -l simulation.log
    if ($LASTEXITCODE -ne 0) { throw "ModelSim failed: $LASTEXITCODE" }
    $result = Get-Content simulation.log -Raw
    if ($result -notmatch 'PASS stereo:' -or $result -notmatch 'PASS capture and timing:' -or $result -notmatch 'PASS FIFO:' -or $result -notmatch 'PASS stream:' -or $result -notmatch 'PASS pattern:' -or $result -notmatch 'PASS frame slots:') { throw 'Missing test completion markers' }
    Copy-Item frame*.ppm (Join-Path $project 'evidence') -Force
    Copy-Item simulation.log (Join-Path $project 'evidence/simulation.log')
    Write-Host "Simulation passed; work directory: $run"
} finally { Pop-Location }
