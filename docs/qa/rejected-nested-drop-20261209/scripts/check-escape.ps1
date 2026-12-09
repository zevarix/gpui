param([int]$TargetProcessId)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$record = [ordered]@{ target_process_id=$TargetProcessId; started_utc=[DateTime]::UtcNow.ToString('o'); status='not-started' }
$down = $false
try {
  Add-Type -AssemblyName System.Drawing
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class ReviewNativeInput {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
  [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
  [DllImport("user32.dll")] public static extern void keybd_event(byte key, byte scan, uint flags, UIntPtr extra);
}
'@
  $process = Get-Process -Id $TargetProcessId
  $expectedPath = Join-Path $root 'gpui-drop-after.exe'
  if ($process.Path -ne $expectedPath) { throw 'Unexpected target process path' }
  $build = Get-Content (Join-Path $root 'after-build.json') -Raw | ConvertFrom-Json
  $hash = (Get-FileHash $expectedPath -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($hash -ne $build.binary_sha256) { throw 'Binary hash mismatch' }
  [uint32]$foregroundPid = 0
  [ReviewNativeInput]::GetWindowThreadProcessId([ReviewNativeInput]::GetForegroundWindow(), [ref]$foregroundPid) | Out-Null
  if ($foregroundPid -ne $TargetProcessId) { throw "Demo is not foreground: $foregroundPid" }
  [ReviewNativeInput]::SetThreadDpiAwarenessContext([IntPtr]::new(-4)) | Out-Null
  [ReviewNativeInput]::SetCursorPos(225,465) | Out-Null
  [ReviewNativeInput]::mouse_event(2,0,0,0,[UIntPtr]::Zero)
  $down = $true
  Start-Sleep -Milliseconds 100
  [ReviewNativeInput]::SetCursorPos(255,465) | Out-Null
  Start-Sleep -Milliseconds 200
  [ReviewNativeInput]::SetCursorPos(825,540) | Out-Null
  Start-Sleep -Milliseconds 250
  $bitmap = [Drawing.Bitmap]::new(1180,944)
  $graphics = [Drawing.Graphics]::FromImage($bitmap)
  try {
    $graphics.CopyFromScreen(70,121,0,0,$bitmap.Size)
    $bitmap.Save((Join-Path $root '11-after-active-drag.png'), [Drawing.Imaging.ImageFormat]::Png)
  } finally { $graphics.Dispose(); $bitmap.Dispose() }
  [ReviewNativeInput]::GetWindowThreadProcessId([ReviewNativeInput]::GetForegroundWindow(), [ref]$foregroundPid) | Out-Null
  if ($foregroundPid -ne $TargetProcessId) { throw 'Foreground changed during drag' }
  [ReviewNativeInput]::keybd_event(27,0,0,[UIntPtr]::Zero)
  [ReviewNativeInput]::keybd_event(27,0,2,[UIntPtr]::Zero)
  Start-Sleep -Milliseconds 200
  $record.status = 'escape-input-sent'
  $record.binary_sha256 = $hash
} catch {
  $record.status = 'failed'
  $record.error = $_.Exception.Message
} finally {
  if ($down) { [ReviewNativeInput]::mouse_event(4,0,0,0,[UIntPtr]::Zero) }
  $record.completed_utc = [DateTime]::UtcNow.ToString('o')
  $record | ConvertTo-Json | Set-Content (Join-Path $root 'escape-native-input.json') -Encoding utf8NoBOM
}
