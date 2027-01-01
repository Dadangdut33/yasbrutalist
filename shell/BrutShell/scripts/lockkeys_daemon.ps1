$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8

Add-Type -Path (Join-Path $PSScriptRoot '..\native\LockKeysDaemon.cs')

[YbLockKeyWatcher]::Run()
