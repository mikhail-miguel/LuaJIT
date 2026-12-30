param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('msvc', 'mingw')]
  [string]$Toolchain,
  [Parameter(Mandatory = $true)]
  [string]$Tag
)

$ErrorActionPreference = 'Stop'
$Root = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../..'))

if ($Tag -notmatch '^v2\.1-compat55-(?<version>[0-9]+\.[0-9]+\.[0-9]+)$') {
  throw "expected a v2.1-compat55-X.Y.Z tag, got $Tag"
}
$version = $Matches['version']
$base = "2.1-compat55-$version"
$package = "luajit-$base-windows-$Toolchain-x86_64"
$dist = Join-Path $Root 'dist'
$packageRoot = Join-Path $dist $package
$zipPath = Join-Path $dist "$package.zip"

New-Item -ItemType Directory -Force -Path $dist | Out-Null
if (Test-Path -LiteralPath $packageRoot) {
  Remove-Item -LiteralPath $packageRoot -Recurse -Force
}
if (Test-Path -LiteralPath $zipPath) {
  Remove-Item -LiteralPath $zipPath -Force
}
New-Item -ItemType Directory -Force -Path $packageRoot | Out-Null

$required = @('src/luajit.exe', 'src/lua51.dll')
if ($Toolchain -eq 'msvc') {
  $required += 'src/lua51.lib'
} else {
  $required += 'src/libluajit.a', 'src/libluajit-5.1.dll.a'
}
foreach ($relative in $required) {
  $source = Join-Path $Root $relative
  if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "missing required build output: $relative"
  }
  Copy-Item -LiteralPath $source -Destination $packageRoot -Force
}

$include = Join-Path $packageRoot 'include'
New-Item -ItemType Directory -Force -Path $include | Out-Null
$headers = @('lua.h', 'luaconf.h', 'lualib.h', 'lauxlib.h', 'luajit.h', 'lua.hpp', 'lj_arch.h')
foreach ($header in $headers) {
  $source = Join-Path $Root "src/$header"
  if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "missing public header: src/$header"
  }
  Copy-Item -LiteralPath $source -Destination $include -Force
}

Copy-Item -LiteralPath (Join-Path $Root 'README') -Destination (Join-Path $packageRoot 'README') -Force
$notes = Join-Path $Root "docs/releases/compat55-$version.md"
if (Test-Path -LiteralPath $notes -PathType Leaf) {
  Copy-Item -LiteralPath $notes -Destination (Join-Path $packageRoot 'RELEASE.md') -Force
}
@"
LuaJIT compatibility release: $Tag
Toolchain: $Toolchain
Architecture: x86-64
"@ | Set-Content -LiteralPath (Join-Path $packageRoot 'BUILD.txt') -Encoding ascii

# Keep the same top-level package directory as the Linux tarballs.
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
  Get-ChildItem -LiteralPath $packageRoot -Recurse -File | ForEach-Object {
    $relative = $_.FullName.Substring($packageRoot.Length).TrimStart('\', '/')
    $entryName = "$package/$relative".Replace('\', '/')
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
      $zip, $_.FullName, $entryName, $true) | Out-Null
  }
} finally {
  $zip.Dispose()
}

$hash = Get-FileHash -LiteralPath $zipPath -Algorithm SHA256
Write-Output "WINDOWS_PACKAGE $package.zip bytes=$((Get-Item -LiteralPath $zipPath).Length) sha256=$($hash.Hash)"
