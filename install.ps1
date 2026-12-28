# Installs the `ci-once` command on Windows (PowerShell 5.1 or newer). Rerun it to update.
#   irm https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main/install.ps1 | iex
# Uninstall: delete %USERPROFILE%\.ci-once and remove its bin folder from your user PATH.

# A function, so a cut-off download runs nothing. It throws instead of calling exit, because
# exit inside `iex` would close the user's window.
function Install-CiOnce {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'
  # Windows PowerShell 5.1 may not offer TLS 1.2 by default; GitHub requires it.
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $base = if ($env:CI_ONCE_BASE_URL) { $env:CI_ONCE_BASE_URL } else { 'https://raw.githubusercontent.com/shubhtanna/CI-ONCE/main' }
  $root = Join-Path $env:USERPROFILE '.ci-once'
  $bin = Join-Path $root 'bin'

  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'ci-once: git is required: https://git-scm.com' }
  if (-not (Get-Command node -ErrorAction SilentlyContinue)) { throw 'ci-once: Node.js 20 or newer is required: https://nodejs.org' }
  $node = (& node --version).TrimStart('v')
  if ([int]($node.Split('.')[0]) -lt 20) { throw "ci-once: Node.js 20 or newer is required (you have $node): https://nodejs.org" }

  # Download everything before replacing anything, so a failed update keeps the old version.
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('ci-once-' + [guid]::NewGuid())
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  try {
    foreach ($f in 'ci-once.mjs', 'lib.mjs', 'disk.mjs') {
      # GitHub's file server sometimes answers 503. Windows PowerShell 5.1 has no retry option.
      for ($try = 1; ; $try++) {
        try {
          Invoke-WebRequest -UseBasicParsing -Uri "$base/cli/$f" -OutFile (Join-Path $tmp $f)
          break
        } catch {
          if ($try -ge 5) { throw }
          Start-Sleep -Seconds ([Math]::Pow(2, $try - 1))
        }
      }
    }
    New-Item -ItemType Directory -Force -Path (Join-Path $root 'cli'), $bin | Out-Null
    Copy-Item -Force -Path (Join-Path $tmp '*.mjs') -Destination (Join-Path $root 'cli')
  } finally {
    Remove-Item -Recurse -Force $tmp
  }
  # A .cmd file works in PowerShell and cmd.exe, whatever the script execution policy is.
  Set-Content -Encoding ASCII -Path (Join-Path $bin 'ci-once.cmd') -Value '@node "%~dp0..\cli\ci-once.mjs" %*'

  Add-CiOncePath $bin
  Write-Host "ci-once is installed in $root"
  Write-Host 'Next, in any repository that uses Jest and GitHub Actions:'
  Write-Host '  ci-once init'
}

function Add-CiOncePath($bin) {
  # Go through the registry so entries such as %USERPROFILE%\x in PATH are not expanded for good.
  $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
  try {
    $old = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    if (($old -split ';') -notcontains $bin) {
      $new = if ($old) { "$bin;$old" } else { $bin }
      $key.SetValue('Path', $new, [Microsoft.Win32.RegistryValueKind]::ExpandString)
      # Setting any user variable this way tells Windows to reload the environment for new windows.
      [Environment]::SetEnvironmentVariable('CI_ONCE_PATH_REFRESH', '1', 'User')
      [Environment]::SetEnvironmentVariable('CI_ONCE_PATH_REFRESH', $null, 'User')
    }
  } finally {
    $key.Close()
  }
  # And this window, so the command works straight away.
  if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$bin;$env:Path" }
}

Install-CiOnce
