$ErrorActionPreference = 'Stop'
Set-Location 'W:/worktrees/gpui-drop-review-after-20261209'
$env:CARGO_INCREMENTAL = '0'
$env:CARGO_PROFILE_DEV_DEBUG = '0'
$env:CARGO_PROFILE_TEST_DEBUG = '0'
$env:CARGO_TARGET_DIR = 'W:/worktrees/gpui-drop-review-artifacts-20261209/target-after'
Remove-Item Env:RUSTC_WORKSPACE_WRAPPER -ErrorAction SilentlyContinue
$out = 'W:/worktrees/gpui-drop-review-artifacts-20261209'
cargo +1.100.0 clippy --locked --offline --jobs 2 -p gpui --example rejected_nested_drop -- -D warnings *> "$out/fixture-clippy.log"
$code = $LASTEXITCODE
Get-Content "$out/fixture-clippy.log" -Tail 20
if ($code -ne 0) { throw "Fixture Clippy failed: $code" }
rustfmt +1.100.0 --edition 2024 --check crates/gpui/examples/rejected_nested_drop.rs
if ($LASTEXITCODE -ne 0) { throw 'Fixture formatting failed' }
git diff --check
if ($LASTEXITCODE -ne 0) { throw 'Whitespace check failed' }
[ordered]@{ exit_code=$code; command='cargo +1.100.0 clippy --locked --offline --jobs 2 -p gpui --example rejected_nested_drop -- -D warnings'; rustfmt='pass'; whitespace='pass'; fixture_sha256=(Get-FileHash crates/gpui/examples/rejected_nested_drop.rs -Algorithm SHA256).Hash.ToLowerInvariant(); completed_utc=[DateTime]::UtcNow.ToString('o') } | ConvertTo-Json | Set-Content "$out/fixture-checks.json" -Encoding utf8NoBOM
