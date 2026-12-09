param([ValidateSet('before','after')][string]$Variant)
$ErrorActionPreference = 'Stop'
$env:CARGO_INCREMENTAL = '0'
$env:CARGO_PROFILE_DEV_DEBUG = '0'
$env:CARGO_PROFILE_TEST_DEBUG = '0'
$env:CARGO_BUILD_JOBS = '2'
$env:CARGO_TARGET_DIR = "W:/worktrees/gpui-drop-review-artifacts-20261209/target-$Variant"
$worktree = "W:/worktrees/gpui-drop-review-$Variant-20261209"
$expected = if ($Variant -eq 'before') {'9dd179965060690b5947623c0c0734460a3cbed7'} else {'f77d71a5f9a3a88e06f133bb577abad4957e2a54'}
$out = 'W:/worktrees/gpui-drop-review-artifacts-20261209'
Remove-Item Env:RUSTC_WORKSPACE_WRAPPER -ErrorAction SilentlyContinue
Set-Location $worktree
if ((git rev-parse HEAD).Trim() -ne $expected) { throw 'Build head drift' }
if (git diff --name-only) { throw 'Tracked source drift before build' }
$started = [DateTime]::UtcNow.ToString('o')
cargo +1.100.0 build --locked --offline --jobs 2 -p gpui --example rejected_nested_drop *> "$out/$Variant-build.log"
$code = $LASTEXITCODE
Get-Content "$out/$Variant-build.log" -Tail 30
if ($code -ne 0) { throw "Native build failed: $code" }
$binary = "$out/gpui-drop-$Variant.exe"
Copy-Item "$env:CARGO_TARGET_DIR/debug/examples/rejected_nested_drop.exe" $binary
$receipt = [ordered]@{
 variant=$Variant; source_commit=$expected; source_tree=(git rev-parse 'HEAD^{tree}').Trim();
 fixture_path='crates/gpui/examples/rejected_nested_drop.rs';
 fixture_sha256=(Get-FileHash 'crates/gpui/examples/rejected_nested_drop.rs' -Algorithm SHA256).Hash.ToLowerInvariant();
 rustc=(rustc +1.100.0 --version); cargo=(cargo +1.100.0 --version);
 platform='x86_64-pc-windows-msvc'; command='cargo +1.100.0 build --locked --offline --jobs 2 -p gpui --example rejected_nested_drop';
 incremental='0'; dev_debug='0'; test_debug='0'; target_isolation='separate target directories per engine revision';
 started_utc=$started; completed_utc=[DateTime]::UtcNow.ToString('o'); exit_code=$code;
 binary_name=(Split-Path $binary -Leaf); binary_bytes=(Get-Item $binary).Length;
 binary_sha256=(Get-FileHash $binary -Algorithm SHA256).Hash.ToLowerInvariant();
 log_sha256=(Get-FileHash "$out/$Variant-build.log" -Algorithm SHA256).Hash.ToLowerInvariant();
 tracked_changes=@(git diff --name-only)
}
$receipt | ConvertTo-Json -Depth 5 | Set-Content "$out/$Variant-build.json" -Encoding utf8NoBOM
Get-Content "$out/$Variant-build.json"
