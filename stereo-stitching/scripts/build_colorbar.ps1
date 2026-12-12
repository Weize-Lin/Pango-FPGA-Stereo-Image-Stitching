param(
 [string]$Reference='D:/BaiduNetdiskDownload/03 远程实验平台操作资料/03-开发资料/本地实验/29_HDMI_DDR3_OV5640_code',
 [string]$PdsShell='D:/pango/PDS_2025.2-ads/bin/pds_shell.exe'
)
$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot -Parent
$run=Join-Path ([IO.Path]::GetTempPath()) ('hdmi_colorbar_'+[guid]::NewGuid().ToString('N'))
& python (Join-Path $PSScriptRoot 'prepare_colorbar.py') --reference $Reference --out $run
if($LASTEXITCODE -ne 0){throw 'Candidate preparation failed'}
Push-Location $run
try {
 & $PdsShell -file build.tcl -project_name hdmi_colorbar -work_dir . *> build_console.log
 $code=$LASTEXITCODE
} finally {
 Pop-Location
 $saved=Join-Path $project ('build/hdmi_colorbar_'+(Get-Date -Format 'yyyyMMdd_HHmmss'))
 New-Item -ItemType Directory -Force $saved | Out-Null
 Copy-Item (Join-Path $run '*') $saved -Recurse -Force
 Copy-Item (Join-Path $run 'build_console.log') (Join-Path $project 'evidence/colorbar_build.log') -Force
 Write-Host "Candidate snapshot: $saved"
}
if($code -ne 0){throw "PDS candidate build failed: $code"}
$bit=Get-ChildItem $saved -Recurse -Filter 'hdmi_colorbar_top.sbit' | Select-Object -First 1
if(!$bit){throw 'No candidate bitstream; inspect log'}
$timing=Get-ChildItem $saved -Recurse -Filter 'hdmi_colorbar_top.rtr' | Select-Object -First 1
if(!$timing -or (Get-Content $timing.FullName -Raw) -notmatch 'Design Summary : All Constraints Met\.') {
 throw 'Candidate timing did not pass; inspect the saved report before using the bitstream'
}
$output=Join-Path $project 'output/hdmi_colorbar_100h_candidate'
New-Item -ItemType Directory -Force $output | Out-Null
Copy-Item $bit.FullName (Join-Path $output 'CANDIDATE_hdmi_colorbar_100h.sbit') -Force
foreach($name in @('candidate.fdc','candidate-pins.csv','reference-manifest.json')) {
 Copy-Item (Join-Path $saved $name) $output -Force
}
Copy-Item $timing.FullName (Join-Path $output 'timing.rtr') -Force
Copy-Item (Join-Path $project 'docs/colorbar-bringup.md') (Join-Path $output 'README.md') -Force
Get-ChildItem $output -File | Where-Object Name -ne 'SHA256SUMS.txt' | Sort-Object Name | ForEach-Object {
 $hash=Get-FileHash $_.FullName -Algorithm SHA256
 "$($hash.Hash.ToLowerInvariant())  $($_.Name)"
} | Set-Content (Join-Path $output 'SHA256SUMS.txt')
Write-Host "CANDIDATE GENERATED (board check required): $($bit.FullName)"
Write-Host "Candidate handoff folder: $output"
