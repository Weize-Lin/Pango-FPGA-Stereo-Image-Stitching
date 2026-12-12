param([ValidateSet('all','tb_stereo','tb_capture_timing','tb_fifo','tb_stream','tb_pattern','tb_frame_slots','tb_packer','tb_ingress','tb_packer_full','tb_token_reader','tb_capture_ingress','tb_frame_end','tb_write_arbiter','tb_stereo_capture','tb_colorbars','tb_stereo_capture_full','tb_line_cache','tb_display','tb_video_system','tb_video_system_full')][string]$Test='all')
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$run = Join-Path ([IO.Path]::GetTempPath()) ('stereo_sim_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
Copy-Item -LiteralPath (Join-Path $project 'rtl') -Destination $run -Recurse
Copy-Item -LiteralPath (Join-Path $project 'sim') -Destination $run -Recurse
$markers = [ordered]@{
 tb_stereo='PASS stereo:'; tb_capture_timing='PASS capture and timing:'; tb_fifo='PASS FIFO:'
 tb_stream='PASS stream:'; tb_pattern='PASS pattern:'; tb_frame_slots='PASS frame slots:'; tb_packer='PASS packer:'; tb_ingress='PASS ingress:'; tb_packer_full='PASS full packer:'; tb_token_reader='PASS token reader:'; tb_capture_ingress='PASS capture ingress:'; tb_frame_end='PASS frame end:'; tb_write_arbiter='PASS write arbiter:'; tb_stereo_capture='PASS stereo capture:'; tb_colorbars='PASS colorbars:'; tb_stereo_capture_full='PASS full stereo capture:'; tb_line_cache='PASS line cache:'; tb_display='PASS display:'; tb_video_system='PASS video system:'; tb_video_system_full='PASS full video system:'
}
if($Test -ne 'all') {
 $do = @('onerror {quit -code 1 -force}', 'onbreak {}', 'vlib work', 'vmap work work', 'vlog -sv ../rtl/*.v *.sv', "vsim work.$Test", 'onfinish stop', 'run -all', 'quit -code 0 -force')
 $do | Set-Content (Join-Path $run 'sim/run.do')
}
Push-Location (Join-Path $run 'sim')
try {
    & vsim -c -do run.do -l simulation.log
    if ($LASTEXITCODE -ne 0) { throw "ModelSim failed: $LASTEXITCODE" }
    $result = Get-Content simulation.log -Raw
    $selected = if($Test -eq 'all') { @($markers.Keys) } else { @($Test) }
    foreach($name in $selected) { if(!$result.Contains($markers[$name])) { throw "Missing completion marker: $name" } }
    if($Test -eq 'all' -or $Test -eq 'tb_pattern') { Copy-Item frame*.ppm (Join-Path $project 'evidence') -Force }
    if($Test -eq 'all' -or $Test -eq 'tb_colorbars','tb_stereo_capture_full','tb_line_cache','tb_display','tb_video_system','tb_video_system_full') { Copy-Item colorbars.ppm (Join-Path $project 'evidence') -Force }
    if($Test -eq 'all' -or $Test -eq 'tb_video_system_full') { Copy-Item system_panorama.ppm (Join-Path $project 'evidence') -Force }
    $logName = if($Test -eq 'all') { 'simulation.log' } else { "$Test.log" }
    Copy-Item simulation.log (Join-Path $project "evidence/$logName")
    Write-Host "Simulation passed; work directory: $run"
} finally { Pop-Location }
