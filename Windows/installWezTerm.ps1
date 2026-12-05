#requires -Version 5.0
<#
.SYNOPSIS
    Install the Windows WezTerm config (home\.wezterm.lua.win) to where WezTerm looks for it.

.DESCRIPTION
    WezTerm searches these locations in order and uses the first one it finds:
      1. --config-file / %WEZTERM_CONFIG_FILE%
      2. <dir of wezterm.exe>\wezterm.lua                  (thumb-drive mode)
      3. ~\.config\wezterm\wezterm.lua   (or %XDG_CONFIG_HOME%\wezterm\wezterm.lua)
      4. ~\.wezterm.lua                                   <- installed here
    ~ is the user profile folder, normally %USERPROFILE%.

    Like the macOS setup (~/.wezterm.lua -> repo) the config is symlinked from
    the repo, so edits in the repo take effect right away. Creating symlinks on
    Windows needs Developer Mode (Settings > For developers) or an elevated
    shell; without either the script copies instead. -Copy always copies.

    An existing ~\.wezterm.lua that differs from the repo version is kept as
    ~\.wezterm.lua.bak.

.EXAMPLE
    PS> powershell -ExecutionPolicy Bypass -File .\Windows\installWezTerm.ps1

.EXAMPLE
    PS> .\Windows\installWezTerm.ps1 -WhatIf     # preview without changing anything
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Copy
)

$ErrorActionPreference = 'Stop'

$source = Join-Path (Split-Path $PSScriptRoot -Parent) 'home\.wezterm.lua.win'
if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "Config not found: $source"
}
$source = (Resolve-Path -LiteralPath $source).ProviderPath

# WezTerm resolves ~ via the Windows known-folder API, so use the same call here
$userProfile = [Environment]::GetFolderPath('UserProfile')
$dest = Join-Path $userProfile '.wezterm.lua'

# A config in a higher-precedence location would keep shadowing the one installed here
$xdgConfig = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $userProfile '.config' }
$shadowing = @(
    $env:WEZTERM_CONFIG_FILE
    [Environment]::GetEnvironmentVariable('WEZTERM_CONFIG_FILE', 'User')
    [Environment]::GetEnvironmentVariable('WEZTERM_CONFIG_FILE', 'Machine')
    (Join-Path $xdgConfig 'wezterm\wezterm.lua')
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique
foreach ($path in $shadowing) {
    Write-Warning "WezTerm loads '$path' in preference to '$dest'."
}

$item = Get-Item -LiteralPath $dest -Force -ErrorAction SilentlyContinue
if ($item -and $item.PSIsContainer) {
    throw "$dest is a directory."
}
$isLink = $item -and $item.LinkType -eq 'SymbolicLink'
# PS 5.1 exposes the link target as an array, PS 7 as a string
$linkTarget = if ($isLink) { @($item.Target) | Select-Object -First 1 }

if ($linkTarget -and [System.IO.Path]::GetFullPath($linkTarget) -ieq $source) {
    Write-Host "Already linked: $dest -> $source"
    return
}
# A plain file already holding the repo content
$isCurrent = $item -and -not $isLink -and ((Get-FileHash -LiteralPath $dest).Hash -eq (Get-FileHash -LiteralPath $source).Hash)
if ($isCurrent -and $Copy) {
    Write-Host "Already up to date: $dest"
    return
}

$mode = if ($Copy) { 'copy' } else { 'symlink' }
if (-not $PSCmdlet.ShouldProcess($dest, "Install WezTerm config ($mode)")) {
    return
}

# Keep a config that was edited outside the repo instead of discarding it
if ($item -and -not $isLink -and -not $isCurrent) {
    Copy-Item -LiteralPath $dest -Destination "$dest.bak" -Force
    Write-Host "Saved existing config to $dest.bak"
}
if ($item) {
    # When $dest is a symlink this removes only the link, not its target
    Remove-Item -LiteralPath $dest -Force
}

if (-not $Copy) {
    try {
        New-Item -ItemType SymbolicLink -Path $dest -Target $source -ErrorAction Stop | Out-Null
        Write-Host "Linked: $dest -> $source"
        return
    }
    catch {
        Write-Warning "Cannot create a symlink ($($_.Exception.Message)); copying instead."
    }
}

Copy-Item -LiteralPath $source -Destination $dest -Force
Write-Host "Copied: $dest"
Write-Host "A copy does not follow later edits in the repo; re-run this script after pulling."
