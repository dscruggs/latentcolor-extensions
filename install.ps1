[CmdletBinding()]
param(
  [string]$Version,
  [string]$InstallDir = $env:LATENTCOLOR_INSTALL_DIR,
  [switch]$NoModifyPath
)
$ErrorActionPreference = 'Stop'
$repo = 'dscruggs/latentcolor-extensions'
if ([string]::IsNullOrWhiteSpace($InstallDir)) { $InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\latentcolor' }
$modifyPath = -not $NoModifyPath -and $env:LATENTCOLOR_NO_MODIFY_PATH -in @($null, '', '0')
if (-not [Environment]::Is64BitOperatingSystem) { throw 'latentcolor publishes only 64-bit Windows executables.' }

# Add a folder to the user's PATH and report whether it changed. The registry
# API keeps entries such as %USERPROFILE%\bin unexpanded.
function Add-UserPath([string]$Directory) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
  try {
    $current = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $entries = @($current -split ';' | Where-Object { $_ })
    $known = $entries | ForEach-Object { [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') }
    if ($known -contains $Directory.TrimEnd('\')) { return $false }
    $kind = if ($key.GetValueNames() -contains 'Path') { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
    $key.SetValue('Path', ((@($Directory) + $entries) -join ';'), $kind)
  } finally { $key.Dispose() }
  # Changing any user variable tells Windows to reload them for new programs.
  $signal = 'LATENTCOLOR_' + [guid]::NewGuid().ToString('N')
  [Environment]::SetEnvironmentVariable($signal, '1', 'User')
  [Environment]::SetEnvironmentVariable($signal, $null, 'User')
  return $true
}

$arch = if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq 'Arm64') { 'arm64' } else { 'amd64' }
if ([string]::IsNullOrWhiteSpace($Version)) {
  $resolvedVersion = (Invoke-RestMethod -Uri "https://github.com/$repo/releases/latest/download/version.txt").Trim()
  if ($resolvedVersion -notmatch '^\d+\.\d+\.\d+$') { throw 'Latest release version is invalid.' }
  $tag = "v$resolvedVersion"
} else {
  $tag = if ($Version.StartsWith('v')) { $Version } else { "v$Version" }
}
$archive = "latentcolor-$tag-windows-$arch.zip"
$sums = 'checksums.txt'
$base = "https://github.com/$repo/releases/download/$tag"
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("latentcolor-install-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
  $sumPath = Join-Path $tmp 'checksums.txt'; $archivePath = Join-Path $tmp $archive
  Invoke-WebRequest -Uri "$base/$sums" -OutFile $sumPath; Invoke-WebRequest -Uri "$base/$archive" -OutFile $archivePath
  $expected = (Get-Content $sumPath | ForEach-Object { $parts = $_ -split '\s+', 2; if ($parts.Count -eq 2 -and $parts[1] -eq $archive) { $parts[0] } } | Select-Object -First 1)
  $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $archivePath).Hash.ToLowerInvariant()
  if ([string]::IsNullOrWhiteSpace($expected) -or $actual -ne $expected.ToLowerInvariant()) { throw 'Checksum verification failed.' }
  Expand-Archive -LiteralPath $archivePath -DestinationPath $tmp -Force
  $binary = Join-Path $tmp 'latentcolor.exe'; if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) { throw 'Archive has no latentcolor executable.' }
  $InstallDir = (New-Item -ItemType Directory -Path $InstallDir -Force).FullName; Copy-Item $binary (Join-Path $InstallDir 'latentcolor.exe') -Force
  Write-Output "Installed $InstallDir\latentcolor.exe"
  $onPath = ($env:Path -split ';' | ForEach-Object { $_.TrimEnd('\') }) -contains $InstallDir.TrimEnd('\')
  if (-not $modifyPath) {
    if (-not $onPath) { Write-Output "Add $InstallDir to PATH, then run: latentcolor version --json" }
  } else {
    if (Add-UserPath $InstallDir) {
      Write-Output "Added $InstallDir to your user PATH."
      Write-Output 'Restart any terminal or agent app that is already open.'
    }
    # Make the command available in this window too.
    if (-not $onPath) { $env:Path = "$InstallDir;$env:Path" }
    Write-Output 'Run: latentcolor version --json'
  }
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
