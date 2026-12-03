--- fcd / fcdg of the PowerShell profile, inside yazi.
--- Lets you choose a folder under $mydirs, or a repository under $myrepos,
--- with fzf (the list comes from bin\pick-dir.ps1 -List) and cd's to the
--- chosen folder.
---   plugin fcd        -- like fcd: any folder
---   plugin fcd git    -- like fcdg: git repository roots only
local M = {}

local get_cwd = ya.sync(function()
	return cx.active.current.cwd
end)

function M:entry(job)
	local git = job.args[1] == "git"
	local cwd = get_cwd()

	-- fzf を先に立ち上げ, 候補の一覧は fzf に作らせる (FZF_DEFAULT_COMMAND).
	-- pwsh の起動と $mydirs / $myrepos の読み込みには 0.4 秒ほどかかるので, それを待ってから fzf を出すと,
	-- yazi の画面を隠してから fzf が出るまでのあいだ元のターミナルの画面が見えてしまう
	local list = "pwsh -NoLogo -NoProfile -Command pick-dir.ps1 -List"
	local header = "Move to Directory"
	if git then
		list = list .. " -Git"
		header = "Move to Git Repository"
	end

	local permit = ui.hide()
	-- fzf のオプションは bin\pick-dir.ps1 と同じ
	local output, err = Command("fzf")
		:arg({ "--header", header, "--no-sort" })
		:env("FZF_DEFAULT_COMMAND", list)
		:cwd(tostring(cwd))
		:stdin(Command.INHERIT)
		:stdout(Command.PIPED)
		:stderr(Command.INHERIT)
		:output()
	permit:drop()

	if not output then
		return ya.notify { title = "fcd", content = "Failed to start fzf: " .. tostring(err), timeout = 5, level = "error" }
	end

	-- 何も選ばなかった (fzf を Esc で閉じた) ときは stdout が空なので何もしない
	local path = output.stdout:match("[^\r\n]+")
	if path then
		ya.emit("cd", { Url(path), raw = true })
	end
end

return M
