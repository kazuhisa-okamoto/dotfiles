# dotfiles (Windows)

Personal Windows configuration for Neovim, PowerShell, Oh My Posh, WezTerm, VSCode, and Yazi.

## Requirements

- Windows 10/11
- VS Code (installed separately, e.g. `winget install Microsoft.VisualStudioCode`)

scoop and Git are installed by hand in step 1 below, because they are needed to clone this repository. Everything else (PowerShell 7, Neovim, WezTerm, ...) is installed by `bootstrap.ps1`.

## Install

1. Install scoop and Git from Windows PowerShell as a normal user, then clone the repository.

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
irm get.scoop.sh | iex
scoop install git
git clone https://github.com/kazuhisa-okamoto/dotfiles.git
cd dotfiles
```

2. Run `bootstrap.ps1` as a normal user (scoop refuses to run its installer as administrator). It installs the scoop buckets and apps in `packages/scoop-buckets.txt` and `packages/scoop-apps.txt`, and the packages in `packages/pipx.txt` and `packages/npm.txt`. Anything already installed is skipped. scoop and Git are installed too if they are missing (for example when the repository was downloaded as a ZIP).

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1 -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File .\bootstrap.ps1
```

3. Open a new terminal so the new PATH takes effect, then run `install.ps1` with `pwsh`. Creating symbolic links needs one of:

   - administrator rights (run the terminal as administrator), or
   - Windows Developer Mode, which lets a normal user create symbolic links. Turn it on once in Settings > System > For developers > Developer Mode (this needs an administrator to approve), then run `install.ps1` as a normal user. It must be `pwsh` (PowerShell 7): Windows PowerShell 5.1 still needs administrator rights even with Developer Mode.

   If neither applies, `install.ps1` stops with an explanation. To use links a normal user can create instead, run it with `-NoSymlink` (see "Without symbolic links" below).

```powershell
# Preview only: prints every action without touching the filesystem
pwsh -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -DryRun

# Apply
pwsh -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

## How it works

`install.ps1` creates a symbolic link at each configuration location pointing back to the corresponding file in this repository, so edits in the repo take effect immediately.

Existing files at a target path are renamed to `<name>.bak.<yyyyMMdd-HHmmss>` before the link is created. Existing symbolic links are removed without a backup and recreated, so re-running the script is safe.

### Without symbolic links

With `-NoSymlink`, `install.ps1` uses these instead of symbolic links. A normal user can create them, so this works without administrator rights or Developer Mode. It is used only when `-NoSymlink` is given.

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -NoSymlink -DryRun
pwsh -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -NoSymlink
```

| Configuration | How it is linked |
|---|---|
| `nvim`, `wezterm`, `yazi` | The whole configuration folder (`%LOCALAPPDATA%\nvim`, `~\.config\wezterm`, `%APPDATA%\yazi\config`) becomes a directory junction to the repository folder |
| `vscode\settings.json`, `vscode\keybindings.json` | Hard links (VS Code keeps other data in the same folder, so it cannot be a junction) |
| PowerShell profile | `$PROFILE` becomes a one-line loader that dot-sources the repository's profile |
| Oh My Posh theme | Not linked: the profile reads `oh_my_posh\mytheme.omp.json` from the repository |
| `bin\` | Added to the user PATH |

Notes:

- Files an app writes into a junction folder end up in the repository folder. `.gitignore` excludes the known ones (`nvim/lazy-lock.json`, the yazi `plugins` other than the repository's own `fcd.yazi`, `flavors` and `bookmark`). When the old folder is backed up, `lazy-lock.json` and the yazi `bookmark` are copied over into the repository folder.
- Hard links need the repository and the VS Code settings on the same drive.
- git replaces a file when it changes it, which cuts a hard link. Run `install.ps1` again after a `git pull` that changes `vscode\`. If the VS Code side differs from the repository by then, it is backed up first.
- Running `install.ps1` later without `-NoSymlink` (with administrator rights or Developer Mode) removes the junctions and creates the symbolic links instead.

## Configuration paths

Every source-to-target mapping is defined in the `$links` array near the top of `install.ps1`. Edit that array to add, remove, or relocate a configuration file. Without symbolic links, the `$fallback*` definitions below it are used instead.

## VS Code extensions

`install.ps1` also installs every extension listed in `vscode/extensions.txt` (one extension ID per line) that is not installed yet, using the `code` CLI. Extensions already installed are skipped, and extensions not in the list are left untouched. With `-DryRun`, it only prints the extensions it would install.

To refresh the list from the current PC:

```powershell
code --list-extensions > vscode\extensions.txt
```

## Yazi plugins

`install.ps1` runs `ya pkg install` after linking `yazi/package.toml`, which installs the plugins listed there. Edits made directly to an installed plugin are discarded. It then replaces `ya.mgr_emit`, which yazi 26.9.1 removed, with `ya.emit` in the plugins that still call it. After a `git pull` that changes `yazi/package.toml`, or after updating yazi, run `install.ps1` again.

`yazi/plugins/fcd.yazi` is this repository's own plugin; `install.ps1` links it into `%APPDATA%\yazi\config\plugins`. It brings the PowerShell profile's `fcd` / `fcdg` into yazi: `g` `f` chooses any folder under `$mydirs` with fzf and `g` `r` chooses a git repository root under `$myrepos`, then yazi moves to it. yazi's default `g` `f` (`follow`, go to where the hovered symlink points) moves to `g` `s`. Both the plugin and the profile functions use `bin\pick-dir.ps1`, which reads `$mydirs` and `$myrepos` through `powershell\mydirs.ps1`.

`powershell\user_path.ps1` (not in git) sets these folders:

| Variable | Used by | When `user_path.ps1` does not set it |
|---|---|---|
| `$mydirs` | `fcd`, `fvi`, `fcode`, yazi `g` `f` | The current folder |
| `$myrepos` | `fcdg`, yazi `g` `r` | `$mydirs`; if that is not set either, the ghq roots (`ghq root --all`); without ghq, the current folder |

## Package lists

`bootstrap.ps1` reads these lists. Blank lines and lines starting with `#` are ignored.

| File | Format |
|---|---|
| `packages/scoop-buckets.txt` | `<name> [<git url>]`; the url can be omitted for buckets scoop knows by name |
| `packages/scoop-apps.txt` | `<bucket>/<app>` |
| `packages/pipx.txt` | package name |
| `packages/npm.txt` | package name (installed with `npm install -g`) |
| `packages/tablacus-addons.txt` | Tablacus Explorer add-on ID, for add-ons not bundled with the app |

Tablacus add-ons are downloaded from https://tablacus.github.io/TablacusExplorerAddons/ into the app's `addons` folder. scoop keeps only the app's `config` folder across updates, so run `bootstrap.ps1` again after `scoop update tablacus-explorer` to put the add-ons back.

Besides the lists, `bootstrap.ps1` adds a `te64` shim for Tablacus Explorer (its scoop manifest only creates `te64.exe.exe`) and sets the user environment variable `CLAUDE_CODE_GIT_BASH_PATH` to scoop's Git Bash, so Claude Code does not depend on a Git installed under `C:\Program Files`. It also sets `YAZI_FILE_ONE` to the `file.exe` that comes with scoop's Git: yazi runs `file -bL --mime-type` to tell a file's type before opening it, and scoop's own `file` (`main/file`) does not accept `-L`, so without this yazi opens folders but not files. Both variables are left as they are when already set.

## Tablacus Explorer settings

`bootstrap.ps1` copies `addons.xml` (which add-ons are enabled), `window.xml` (general options) and `key.xml` (key bindings) from `tablacus\` into the app's `config` folder. They are copies, not links, because Tablacus rewrites these files. An existing file is kept as `<name>.bak.<yyyyMMdd-HHmmss>`. A file is copied again only after it changes in the repository, so changes made in Tablacus stay until then. Close Tablacus first; while it is running the copy is skipped with a warning.

Menus and favorites (`menus.xml`), the window layout and the history are not included, because they hold personal folder paths.

Copy and move go through FastCopy (the `fastcopy` add-on, with FastCopy from scoop), which is faster than the Windows copy for large files and for network folders. It handles left-button drag and drop and paste; right-button drag and drop stays with the `multiprocess` add-on, which is why `fastcopy` comes before it in `addons.xml` (the first add-on to take an operation handles it). Settings:

- When a name being copied or moved already exists in the destination (always so for a paste into the same folder), the operation is left to Windows, which asks before overwriting and makes `- Copy` files; FastCopy itself never asks. Otherwise copy runs `/cmd=diff`.
- Move uses FastCopy only between different drives; within one drive Windows renames, which is instant.
- Delete is left to Windows, so it still goes to the Recycle Bin (FastCopy deletes permanently).
- FastCopy starts at once from the tray, without showing its window or a notification at the end (`/balloon=FALSE`), and closes when done (`CopyStart`, `MoveStart`, `/auto_close`). When it exits, the views showing the destination and source folders are refreshed.
- `Path` assumes scoop's default folder (`%USERPROFILE%\scoop`).

`tablacus/addons/fastcopy/sync.js` replaces the add-on's own `sync.js`, and `bootstrap.ps1` puts it back after every Tablacus update. The add-on as published hands the files to FastCopy's window with `WM_DROPFILES` and an Enter key; that failed when the window was not up yet, and FastCopy showed a confirmation dialog instead of running when Ctrl was still down from Ctrl+V (its "Execute with the Ctrl key to show confirm dialog" option). The fixed version passes the files on FastCopy's command line (in a `/srcfile_w` list file when they do not fit) and starts FastCopy once Ctrl is released.

To refresh the files from the current PC:

```powershell
'addons.xml', 'window.xml', 'key.xml' | ForEach-Object { Copy-Item "$HOME\scoop\persist\tablacus-explorer\config\$_" tablacus\ }
```
