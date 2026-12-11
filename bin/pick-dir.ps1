<#
.SYNOPSIS
    Choose a folder with fzf and print its full path.

.DESCRIPTION
    Lists the folders under the given path, or under $mydirs when no path is
    given, and lets you choose one with fzf. With -Git, lists only folders
    that contain ".git" (repository roots), under $myrepos when no path is
    given. Worktrees made by `git worktree add` are included: their ".git" is
    a file naming a folder under ".git\worktrees". Submodules, whose ".git" is
    also a file, are left out. Prints nothing when nothing is chosen. $mydirs and $myrepos come
    from powershell\user_path.ps1 through powershell\mydirs.ps1, which also
    says what they fall back to.

    With -List, only prints the folders it would offer, without fzf. The yazi
    plugin yazi\plugins\fcd.yazi starts fzf itself and has fzf run
    `pwsh -NoProfile -Command pick-dir.ps1 -List`, so fzf appears before pwsh
    has started. fcd / fcdg in the PowerShell profile call it without -List.

.USAGE
    pick-dir.ps1 [<path>]
    pick-dir.ps1 -Git [<path>]
    pick-dir.ps1 -List [-Git] [<path>]
#>

param(
    [Parameter(Position = 0)][string]$Path,
    [switch]$Git,
    [switch]$List
)

# Read fd / fzf output and write the result as UTF-8. Without the profile the
# console encoding is the system code page, which breaks non-ASCII paths.
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
$OutputEncoding = [System.Text.UTF8Encoding]::new()

if ($Path) {
    $resolved = Resolve-Path $Path -ErrorAction SilentlyContinue
    if (-not $resolved) {
        Write-Error "Path not found: $Path"
        exit 1
    }
    $roots = @($resolved.Path)
}
else {
    # ~\.local\bin\pick-dir.ps1 is a link to the repository's bin\pick-dir.ps1;
    # mydirs.ps1 is in the repository's powershell folder.
    $self = Get-Item -LiteralPath $PSCommandPath
    $real = if ($self.LinkType) { @($self.Target)[0] } else { $self.FullName }
    $reporoot = Split-Path -Parent (Split-Path -Parent $real)
    . (Join-Path $reporoot "powershell\mydirs.ps1")
    $roots = if ($Git) { $myrepos } else { $mydirs }
}

# 候補の一覧. fd の出力をパイプで直接 fzf に渡す (fd が走っている途中から fzf を動かせる)
$candidates = if ($Git) {
    # .git がフォルダならリポジトリ. ファイルなら worktree かサブモジュールで,
    # 中身 "gitdir: ..." が .git\worktrees を指すもの (worktree) だけを残す
    # (プロファイルの Get-GitRepoRoot と同じ)
    {
        fd "^\.git$" $roots --hidden --type d --type f |
            Where-Object {
                (Test-Path -LiteralPath $_ -PathType Container) -or
                ((Get-Content -LiteralPath $_ -TotalCount 1) -match '^gitdir: .*[\\/]worktrees[\\/]')
            } |
            ForEach-Object { Split-Path $_ -Parent } |
            Sort-Object
    }
}
else {
    # 除外するフォルダはプロファイルの $fdExclude と同じ
    { $roots; fd . $roots --type d --hidden --absolute-path --exclude=.git/ --exclude=.hg/ }
}

if ($List) {
    & $candidates
    exit
}

# fzf のオプションは yazi\plugins\fcd.yazi\main.lua と同じ
$header = if ($Git) { "Move to Git Repository" } else { "Move to Directory" }
$selected = & $candidates | fzf --header $header --no-sort

if ($selected) {
    $selected
}
