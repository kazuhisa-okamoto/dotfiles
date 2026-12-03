<#
.SYNOPSIS
    Set $mydirs and $myrepos (and $notedir) from user_path.ps1. Dot-source
    this file.

.DESCRIPTION
    user_path.ps1 (not in git) sits next to this file and may define
    $notedir, $mydirs and $myrepos.

    $mydirs  : where fcd / fvi / fcode look for folders and files.
               The current folder when user_path.ps1 does not set it.
    $myrepos : where fcdg looks for git repositories. When user_path.ps1
               does not set it, $mydirs from user_path.ps1; when that is not
               set either, the ghq roots (`ghq root --all`); without ghq, the
               current folder.

    Both are made full paths, with duplicates and folders inside another
    listed folder removed, so that fd does not list them twice.
    Used by the PowerShell profile and by bin\pick-dir.ps1.
#>

# 前の読み込みの値を引き継がないよう, user_path.ps1 で指定されたかどうかを $null で見分ける
$mydirs = $null
$myrepos = $null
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

if (-not $myrepos) {
    if ($mydirs) {
        $myrepos = $mydirs
    }
    elseif (Get-Command ghq -ErrorAction SilentlyContinue) {
        $myrepos = @(ghq root --all)
    }
    else {
        $myrepos = @(".")
    }
}
if (-not $mydirs) {
    $mydirs = @(".")
}

$mydirs = Get-TopLevelPaths $mydirs
$myrepos = Get-TopLevelPaths $myrepos
