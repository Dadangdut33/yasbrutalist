# Use the release updater's file list, backups, copy order, and integrity checks.
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Destination,
    [switch]$IncludeConfig,
    [switch]$Force
)
$ErrorActionPreference = 'Stop'
& "$PSScriptRoot\..\Update-Shell.ps1" @PSBoundParameters
