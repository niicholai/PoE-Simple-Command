param(
    [Parameter(Mandatory = $true)]
    [string]$Mode,
    [string]$PidFile
)

$ErrorActionPreference = 'Stop'

function Write-Diagnostic([string]$Text) {
    [Console]::Error.WriteLine($Text)
}

if ($Mode -eq 'timeout') {
    if ($PidFile) {
        [IO.File]::WriteAllText($PidFile, [string]$PID)
    }
    $null = [Console]::In.ReadToEnd()
    Write-Diagnostic 'fixture timeout diagnostic'
    Start-Sleep -Seconds 30
    exit 0
}

$raw = [Console]::In.ReadToEnd()

if ($Mode -eq 'invalid-utf8') {
    Write-Diagnostic 'fixture invalid encoding diagnostic'
    $stdout = [Console]::OpenStandardOutput()
    $bytes = [byte[]](0x7B, 0xFF, 0xFE, 0x7D, 0x0A)
    $stdout.Write($bytes, 0, $bytes.Length)
    $stdout.Flush()
    Start-Sleep -Milliseconds 500
    exit 0
}

if ($Mode -eq 'valid' -or $Mode -eq 'mismatch') {
    $request = $raw | ConvertFrom-Json
    Write-Diagnostic 'fixture diagnostic line'
    $requestId = [string]$request.requestId
    if ($Mode -eq 'mismatch') {
        $requestId = 'different-request'
    }
    $reply = [ordered]@{
        protocolVersion = 1
        requestId = $requestId
        buildRevision = [string]$request.buildRevision
        engine = [ordered]@{ version = [string]$request.engine.version }
        gameData = [ordered]@{ version = [string]$request.gameData.version }
        skillGroup = [ordered]@{ index = [int]$request.skillGroup.index }
        scenario = [ordered]@{
            enemyPreset = [string]$request.scenario.enemyPreset
            areaLevel = [int]$request.scenario.areaLevel
        }
        metrics = [ordered]@{
            totalDps = [ordered]@{
                status = 'measured'
                unit = 'dps'
                value = 56.84375
            }
            manaCost = [ordered]@{
                status = 'measured'
                unit = 'mana'
                value = 12.0
            }
        }
    }
    [Console]::Out.WriteLine(($reply | ConvertTo-Json -Depth 10 -Compress))
    exit 0
}

if ($Mode -eq 'malformed') {
    Write-Diagnostic 'fixture malformed diagnostic'
    [Console]::Out.WriteLine('{not json')
    exit 0
}

if ($Mode -eq 'fail') {
    Write-Diagnostic 'fixture failure diagnostic'
    exit 3
}

Write-Diagnostic "unknown fixture mode: $Mode"
exit 2
