param([string]$QuartusBin = 'C:\altera\13.0sp1\quartus\bin64')
$ErrorActionPreference = 'Stop'
$trackerRoot = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $trackerRoot
try {
    python scripts/check_build.py --begin
    if ($LASTEXITCODE -ne 0) { throw 'Could not invalidate the previous build verification.' }
    python scripts/build_firmware.py
    if ($LASTEXITCODE -ne 0) { throw 'Firmware generation failed; Quartus was not started.' }
    python scripts/check_build.py --inputs
    if ($LASTEXITCODE -ne 0) { throw 'Could not record the generated build inputs.' }
    foreach ($stage in @('map','fit','sta')) {
        $trackerTool = Join-Path $QuartusBin "quartus_$stage.exe"
        & $trackerTool simple_tracker 2>&1 | Tee-Object -FilePath "${stage}_run.log"
        if ($LASTEXITCODE -ne 0) { throw "Quartus $stage failed; see ${stage}_run.log" }
    }
    python scripts/check_build.py
    if ($LASTEXITCODE -ne 0) { throw 'Fitted CPU/RAM or timing verification failed.' }
    & (Join-Path $QuartusBin 'quartus_asm.exe') simple_tracker 2>&1 | Tee-Object -FilePath 'asm_run.log'
    if ($LASTEXITCODE -ne 0) { throw 'Quartus asm failed; see asm_run.log' }
    python scripts/check_build.py --finalize
    if ($LASTEXITCODE -ne 0) { throw 'SOF verification and build manifest finalization failed.' }
    Get-Content -LiteralPath 'output_files\simple_tracker.fit.summary'
    Get-Content -LiteralPath 'output_files\simple_tracker.sta.summary'
    Write-Host 'Built: output_files\simple_tracker.sof (no board has been programmed).'
} catch {
    $trackerFailure = $_
    try { python scripts/check_build.py --fail $trackerFailure.Exception.Message } catch { }
    throw $trackerFailure
} finally { Pop-Location }
