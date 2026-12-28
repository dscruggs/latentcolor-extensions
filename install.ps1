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

# Move the existing entry intact, including unexpanded registry variables.
function Get-UpdatedPath([string]$Current, [string]$Directory) {
  $first = $null
  $rest = @($Current -split ';' | Where-Object {
    if ([Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') -eq $Directory.TrimEnd('\')) {
      if ($null -eq $first) { $first = $_ }
      return $false
    }
    $_ -ne ''
  })
  if ($null -eq $first) { $first = $Directory }
  (@($first) + $rest) -join ';'
}

# Add a folder to the user's PATH and report whether it changed. The registry
# API keeps entries such as %USERPROFILE%\bin unexpanded.
function Add-UserPath([string]$Directory) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
  try {
    $current = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $updated = Get-UpdatedPath $current $Directory
    if ($current -ceq $updated) { return $false }
    $kind = if ($key.GetValueNames() -contains 'Path') { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
    $key.SetValue('Path', $updated, $kind)
  } finally { $key.Dispose() }
  # Changing any user variable tells Windows to reload them for new programs.
  $signal = 'LATENTCOLOR_' + [guid]::NewGuid().ToString('N')
  [Environment]::SetEnvironmentVariable($signal, '1', 'User')
  [Environment]::SetEnvironmentVariable($signal, $null, 'User')
  return $true
}

function Write-LatentcolorPathWarnings([string]$Installed, [string]$MachinePath) {
  # Check the command the user would run, including aliases and functions.
  $resolved = Get-Command latentcolor -ErrorAction SilentlyContinue
  if ($resolved -isnot [System.Management.Automation.ApplicationInfo] -or $resolved.Path -ne $Installed) {
    Write-Output "Use $Installed directly. The command latentcolor does not resolve to this installation."
  }

  # New sessions put the machine PATH ahead of the user PATH. Ask PowerShell
  # to resolve that prefix using the same executable search rules.
  if ([string]::IsNullOrWhiteSpace($MachinePath)) { return }
  $savedPath = $env:Path
  try {
    $env:Path = $MachinePath
    $first = Get-Command latentcolor -CommandType Application,ExternalScript -ErrorAction SilentlyContinue |
      Select-Object -First 1
  } finally { $env:Path = $savedPath }
  if ($first -and $first.Path -ne $Installed) {
    Write-Output "New terminals may find $($first.Path) on the system PATH first. Use $Installed directly or remove the older copy."
  }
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
  $InstallDir = (New-Item -ItemType Directory -Path $InstallDir -Force).FullName
  $installed = Join-Path $InstallDir 'latentcolor.exe'
  Copy-Item -LiteralPath $binary -Destination $installed -Force
  Write-Output "Installed $installed"
  & $installed version --json
  if ($LASTEXITCODE -ne 0) { throw 'The installed CLI failed its version check.' }

  if ($modifyPath -and -not $InstallDir.Contains(';')) {
    if (Add-UserPath $InstallDir) {
      Write-Output "Updated your user PATH to put $InstallDir first."
      Write-Output 'Restart any terminal or agent app that is already open.'
    }
    $env:Path = Get-UpdatedPath $env:Path $InstallDir
    Write-LatentcolorPathWarnings $installed ([Environment]::GetEnvironmentVariable('Path', 'Machine'))
  } else {
    Write-LatentcolorPathWarnings $installed
  }
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
