param([ValidateSet('before','after')][string]$Variant)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$receipt = Get-Content -LiteralPath (Join-Path $root "$Variant-build.json") -Raw | ConvertFrom-Json
$binary = Join-Path $root "gpui-drop-$Variant.exe"
$actual = (Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $receipt.binary_sha256) { throw 'Binary does not match the build receipt.' }
$label = if ($Variant -eq 'before') { 'Before - 9dd17996' } else { 'After - f77d71a5' }
$runId = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ')
$stdout = Join-Path $root "$Variant-$runId.stdout.log"
$stderr = Join-Path $root "$Variant-$runId.stderr.log"
$process = Start-Process -FilePath $binary -ArgumentList ('"' + $label + '"') -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
$record = [ordered]@{
 variant=$Variant; label=$label; process_id=$process.Id; source_commit=$receipt.source_commit;
 binary_sha256=$actual; started_utc=[DateTime]::UtcNow.ToString('o'); stdout=(Split-Path $stdout -Leaf); stderr=(Split-Path $stderr -Leaf)
}
$path = Join-Path $root "$Variant-$runId.runtime.json"
$record | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding utf8NoBOM
$process.WaitForExit()
$record.closed_utc = [DateTime]::UtcNow.ToString('o')
$record.exit_code = $process.ExitCode
$record | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding utf8NoBOM
