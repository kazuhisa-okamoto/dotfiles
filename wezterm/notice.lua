-- キー操作の結果を、その window のタブバーの右端に数秒だけ出す
--
-- window:toast_notification (Windows の通知) は、応答不可などで画面に出ないことがあり、
-- 出なかった分も通知センターに溜まるので使わない。
-- 表示は keybinds.lua の update-right-status が M.current で取り出して札にする
local wezterm = require("wezterm")

local M = {}

-- 表示しておく秒数
local INFO_SECONDS = 3
local ERROR_SECONDS = 5

local function key(window)
  return "notice_" .. tostring(window:window_id())
end

local function show(window, text, is_error)
  wezterm.GLOBAL[key(window)] = {
    text = text,
    error = is_error,
    expires = os.time() + (is_error and ERROR_SECONDS or INFO_SECONDS),
  }
  -- 次の update-right-status (既定で1秒ごと) を待たずに出す。消すのはその定期の更新に任せる
  wezterm.emit("update-right-status", window, window:active_pane())
end

function M.info(window, text)
  show(window, text, false)
end

-- 失敗の知らせ。色を変えて、少し長く出す
function M.error(window, text)
  show(window, text, true)
end

-- 表示中の知らせ ({ text, error }) を返す。無いか期限が過ぎていれば nil
function M.current(window)
  local notice = wezterm.GLOBAL[key(window)]
  if not notice then
    return nil
  end
  if os.time() >= notice.expires then
    wezterm.GLOBAL[key(window)] = nil
    return nil
  end
  return notice
end

return M
