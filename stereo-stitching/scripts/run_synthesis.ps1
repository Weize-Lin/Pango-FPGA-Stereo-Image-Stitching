param([string]$Top='stereo_pattern_top',[string]$PdsShell='D:/pango/PDS_2025.2-ads/bin/pds_shell.exe')
$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot -Parent
$run=Join-Path ([IO.Path]::GetTempPath()) ('stereo_syn_'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $run | Out-Null
Copy-Item (Join-Path $project 'rtl') $run -Recurse
Copy-Item (Join-Path $project 'constraints') $run -Recurse
$tcl=(Get-Content (Join-Path $PSScriptRoot 'synthesize.tcl') -Raw).Replace('stereo_pattern_top',$Top)
if($Top -eq 'camera_stream' -or $Top -eq 'camera_ready_stream') { $tcl=$tcl.Replace('constraints/pixel.fdc','constraints/camera.fdc') }
if($Top -eq 'stereo_frame_slots' -or $Top -eq 'frame_pixel_packer' -or $Top -eq 'camera_frame_ingress' -or $Top -eq 'stereo_write_arbiter') { $tcl=$tcl.Replace('constraints/pixel.fdc','constraints/frame_slots.fdc') }
if($Top -eq 'stereo_capture_writer') { $tcl=$tcl.Replace('constraints/pixel.fdc','constraints/stereo_capture.fdc') }
if($Top -eq 'stereo_line_cache' -or $Top -eq 'stereo_display') { $tcl=$tcl.Replace('constraints/pixel.fdc','constraints/display.fdc') }
if($Top -eq 'stereo_video_system') { $tcl=$tcl.Replace('constraints/pixel.fdc','constraints/video_system.fdc') }
$tcl | Set-Content (Join-Path $run 'build.tcl')
Push-Location $run
try {
 & $PdsShell -file build.tcl -project_name stereo_pattern -work_dir . 2>&1 | Tee-Object build_console.log
 $code=$LASTEXITCODE
} finally {
 Pop-Location
 $saved=Join-Path $project ('build/'+$Top+'_synthesis_'+(Get-Date -Format 'yyyyMMdd_HHmmss'))
 New-Item -ItemType Directory -Force $saved | Out-Null
 Copy-Item (Join-Path $run '*') $saved -Recurse -Force
 Copy-Item (Join-Path $run 'build_console.log') (Join-Path $project ('evidence/'+$Top+'_synthesis.log')) -Force
 Write-Host "PDS snapshot: $saved"
}
if($code -ne 0){throw "PDS failed: $code"}
$report=Get-ChildItem $saved -Filter ($Top + '.snr') -Recurse | Select-Object -First 1
if(!$report){throw 'No synthesis report'}
Copy-Item $report.FullName (Join-Path $project ('evidence/'+$Top+'.snr')) -Force
