$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot
Push-Location $project
try {
    $state = Join-Path $project '.rainlight-local'
    $tools = Join-Path $state 'tools'
    $export = Join-Path $state 'emulator-data'
    $firebase = Join-Path $tools 'node_modules/firebase-tools/lib/bin/firebase.js'
    $inbox = Join-Path $tools 'node_modules/maildev/bin/maildev'
    if (!(Test-Path $firebase) -or !(Test-Path $inbox)) {
        npm.cmd install --prefix $tools --no-audit --no-fund firebase-tools@15.39.0 maildev@2.2.1
        if ($LASTEXITCODE) { throw 'Could not install local test tools.' }
    }
    npm.cmd ci --prefix functions --no-audit --no-fund
    if ($LASTEXITCODE) { throw 'Could not install account-service dependencies.' }
    $node = (Get-Command node.exe).Source
    $mailProcess = Start-Process -FilePath $node -ArgumentList @("`"$inbox`"", '--ip', '127.0.0.1', '--web-ip', '127.0.0.1', '--smtp', '1025', '--web', '1080') -WindowStyle Hidden -PassThru
    $expiryPath = Join-Path $PSScriptRoot 'expire_local_access.mjs'
    $expiryProcess = Start-Process -FilePath $node -ArgumentList @("`"$expiryPath`"") -WindowStyle Hidden -PassThru
    try {
        $options = @('emulators:start','--project','demo-rainlight','--only','auth,firestore,functions,storage',"--export-on-exit=$export")
        if (Test-Path (Join-Path $export 'firebase-export-metadata.json')) { $options += "--import=$export" }
        Write-Host 'Rainlight local inbox: http://127.0.0.1:1080'
        & $node $firebase @options
        if ($LASTEXITCODE) { throw 'The Firebase emulators could not start. Check the ports above.' }
    } finally {
        if (!$expiryProcess.HasExited) { $expiryProcess.Kill() }
        if (!$mailProcess.HasExited) { $mailProcess.Kill() }
    }
} finally { Pop-Location }
