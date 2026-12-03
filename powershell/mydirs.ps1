<#
.SYNOPSIS
    Set $mydirs (and $notedir) from user_path.ps1. Dot-source this file.

.DESCRIPTION
    user_path.ps1 (not in git) sits next to this file and defines $notedir and
    $mydirs. $mydirs is then made full paths, with duplicates and folders
    inside another listed folder removed, so that fd does not list them twice.
    Used by the PowerShell profile and by bin\pick-dir.ps1.
#>

$mydirs = @(".")
$user_path_file = Join-Path $PSScriptRoot "user_path.ps1"
if (Test-Path $user_path_file) {
    . $user_path_file
}

function Get-TopLevelPaths($paths) {
    # フルパスに正規化 + 重複除去
    $normalized = $paths |
        ForEach-Object {
            try {
                (Resolve-Path $_).Path.TrimEnd('\')
            } catch {
                $null
            }
        } |
        Where-Object { $_ } |
        Sort-Object -Unique

    $result = @()

    foreach ($path in $normalized) {

        $isChild = $false

        foreach ($parent in $result) {
            if ($path.StartsWith($parent + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
                $isChild = $true
                break
            }
        }

        if (-not $isChild) {
            $result += $path
        }
    }

    return $result
}
$mydirs = Get-TopLevelPaths $mydirs
