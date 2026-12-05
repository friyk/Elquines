# Removes Windows' "downloaded from the internet" block from every file in
# the bot folder (the folder above this setup folder).
Get-ChildItem -Path (Join-Path $PSScriptRoot '..') -Recurse | Unblock-File
