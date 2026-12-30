param([int]$TimeoutMs = 120000, [int]$ExpectedTests = 0)

# Windows driver for the compatibility suite. The POSIX runner discovers cases
# with `ls` and starts children through a POSIX shell; on Windows those commands
# are not available. This driver enumerates the same files with PowerShell and
# invokes each file through run.lua --child, whose default is JIT on + off.
$ErrorActionPreference = 'Stop'
$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))
$Interpreter = Join-Path $Root 'src/luajit.exe'
$Runner = Join-Path $Root 'test/run.lua'
$Cases = Join-Path $Root 'test/cases'
$LogPath = Join-Path $Root 'windows-driver.log'

if (-not (Test-Path $Interpreter)) { Write-Host "::error::missing $Interpreter"; exit 1 }
if (-not (Test-Path $Runner)) { Write-Host "::error::missing $Runner"; exit 1 }

function Quote-Argument([string]$Value) {
  return '"' + $Value.Replace('"', '\"') + '"'
}

$files = @(Get-ChildItem -LiteralPath $Cases -Recurse -File -Filter '*.lua' | Sort-Object FullName)
$total = 0; $passed = 0; $failed = 0; $skipped = 0
$failureDetails = @()
[System.IO.File]::WriteAllText($LogPath, "Windows x86-64 suite; root=$Root; files=$($files.Count)`n")

if ($files.Count -eq 0) { Write-Host '::error::no case files found'; exit 1 }

foreach ($file in $files) {
  $relative = $file.FullName.Substring($Root.Length).Replace('\', '/').TrimStart('/')
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $Interpreter
  $psi.WorkingDirectory = $Root
  $psi.UseShellExecute = $false
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.CreateNoWindow = $true
  $psi.Arguments = (Quote-Argument $Runner) + ' --child ' + (Quote-Argument $relative) + ' --verbose'
  $p = [System.Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  $finished = $p.WaitForExit($TimeoutMs)
  if (-not $finished) { $p.Kill(); $p.WaitForExit() }
  $out = $outTask.Result
  $err = $errTask.Result
  $text = $out + $err
  [System.IO.File]::AppendAllText($LogPath, "`n=== $relative ===`n$text`n")
  $failureDetails += @($text -split '\r?\n' | Where-Object { $_ -match '^not ok' -or $_ -match '^\s+#' -or $_ -match '^Bail out!' })

  $fileTests = 0; $fileFailures = 0
  foreach ($line in ($text -split '\r?\n')) {
    if ($line -match '^(not ok|ok)\s+\d+\s+-') {
      $fileTests++
      $total++
      if ($line -match '^not ok') {
        $fileFailures++; $failed++
        Write-Host $line
      } elseif ($line -match '# SKIP ') {
        $skipped++
      } else {
        $passed++
      }
    }
  }

  $exitCode = $p.ExitCode
  $problem = $null
  if (-not $finished) {
    $problem = "timeout after $TimeoutMs ms"
  } elseif ($exitCode -ne 0 -and $fileFailures -eq 0) {
    $problem = "child exited $exitCode without a failing TAP line"
  } elseif ($fileTests -eq 0) {
    $problem = 'child reported zero tests'
  } elseif ($text -notmatch '\(on\+off\)') {
    $problem = 'child did not report both JIT modes (on+off)'
  }
  if ($problem) {
    $total++; $failed++
    Write-Host "not ok - ${relative}: $problem"
  }
  $p.Dispose()
  Write-Host ("CASE {0} tests={1} failures={2} exit={3} both={4}" -f $relative, $fileTests, $fileFailures, $exitCode, ($text -match '\(on\+off\)'))
  if ($relative -eq 'test/cases/regression/19_ffi_call_abi.lua') {
    $tap = @($text -split '\r?\n' | Where-Object { $_ -match '^(not ok|ok)\s+\d+\s+-' } | ForEach-Object { $_.Replace('%', '%25') }) -join ' | '
    Write-Host ("::notice::WINDOWS_FFI_CASE tests={0} failures={1} exit={2} both={3} :: {4}" -f $fileTests, $fileFailures, $exitCode, ($text -match '\(on\+off\)'), $tap)
  }
}

if ($ExpectedTests -gt 0 -and $total -ne $ExpectedTests) {
  $observed = $total
  $total++; $failed++
  $failureDetails += "not ok - suite coverage: expected $ExpectedTests tests, observed $observed"
  Write-Host "not ok - suite coverage: expected $ExpectedTests tests, observed $observed"
}

if ($failed -ne 0 -and $failureDetails.Count -gt 0) {
  $detail = (@($failureDetails | Select-Object -First 40) -join ' | ').Replace('%', '%25')
  Write-Host ("::error::Windows suite failure details :: $detail")
}

$summary = "WINDOWS_SUITE files={0} total={1} passed={2} failed={3} skipped={4}" -f $files.Count, $total, $passed, $failed, $skipped
Write-Host $summary
[System.IO.File]::WriteAllText('windows-driver-summary.txt', $summary + "`n")
Write-Host ("::notice::{0}" -f $summary)
if ($failed -ne 0) { exit 1 }
exit 0
