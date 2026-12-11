const Addon_Id = "fastcopy";
const item = GetAddonElement(Addon_Id);

Sync.FastCopy = {
	opt: {},

	// Pass the sources on FastCopy's command line (or in a UTF-16 list file when
	// they do not fit), which FastCopy runs at once. Handing them to its window
	// with WM_DROPFILES and Enter failed when the window was not up yet.
	Exec: function (strFunc, arPath, bStart, Dest) {
		const res = /^(.*?)(\/to=.*)$/i.exec(strFunc);
		let strOpt = (res ? res[1] : strFunc + " ") + (bStart ? "/balloon=FALSE " : "/no_exec ");
		const strTo = res ? res[2] : "";
		const arQuoted = [];
		for (let i = 0; i < arPath.length; ++i) {
			arQuoted.push('"' + arPath[i] + '"');
		}
		let strSrc = arQuoted.join(" ");
		if (strSrc.length > 30000) {
			const strList = BuildPath(wsh.ExpandEnvironmentStrings("%TEMP%"), "tablacus-fastcopy-" + new Date().getTime() + ".txt");
			const ts = fso.CreateTextFile(strList, true, true);
			ts.Write(arPath.join("\r\n") + "\r\n");
			ts.Close();
			strSrc = '/srcfile_w="' + strList + '"';
			setTimeout(function () {
				try {
					fso.DeleteFile(strList);
				} catch (e) { }
			}, 60000);
		}
		const strCmd = [Sync.FastCopy.opt.strCmd, strOpt + strSrc, strTo].join(" ");
		// FastCopy shows a confirmation dialog instead of running when Ctrl is
		// down as it starts (its ctrl_confirm option), and Ctrl is still down
		// right after Ctrl+V, so start it once Ctrl is released (at most 10 s).
		const t0 = new Date().getTime();
		const Run = function () {
			if ((api.GetAsyncKeyState(VK_CONTROL) & 0x8000) && new Date().getTime() - t0 < 10000) {
				setTimeout(Run, 50);
				return;
			}
			const oExec = wsh.Exec(strCmd);
			// FastCopy runs from the tray without a window, so refresh the folders
			// it changed once it exits.
			const Wait = function () {
				if (oExec.Status == 0) {
					setTimeout(Wait, 500);
					return;
				}
				const arDir = Dest ? [Dest] : [];
				const strSrcDir = GetParentFolderName(arPath[0]);
				if (strSrcDir && api.StrCmpI(strSrcDir, Dest) != 0) {
					arDir.push(strSrcDir);
				}
				// SHChangeNotify(SHCNE_UPDATEDIR) did not refresh them, so refresh
				// the views showing these folders directly.
				const cFV = te.Ctrls(CTRL_FV);
				for (let i in cFV) {
					const FV = cFV[i];
					if (!FV || !FV.FolderItem) {
						continue;
					}
					for (let j = 0; j < arDir.length; ++j) {
						if (api.StrCmpI(FV.FolderItem.Path, arDir[j]) == 0) {
							FV.Refresh();
							break;
						}
					}
				}
			};
			Wait();
		};
		Run();
	},

	FO: function (Ctrl, Items, Dest, grfKeyState, pt, pdwEffect, bOver, bDelete) {
		if (!(grfKeyState & MK_LBUTTON) || Items.Count == 0) {
			return false;
		}
		if (Dest) {
			try {
				Dest = Dest.ExtendedProperty("linktarget") || Dest.Path;
			} catch (e) {
				Dest = Dest.Path;
			}
		}
		if (bDelete || (Dest != "" && fso.FolderExists(Dest))) {
			const strTemp = GetTempPath(4);
			if (Items.Count == 1 && api.PathMatchSpec(Items.Item(0).Path, strTemp + "*.bmp")) {
				return false;
			}
			let strTemp2;
			const arPath = [];
			const wfd = api.Memory("WIN32_FIND_DATA");
			const Items2 = api.CreateObject("FolderItems");
			for (let i = 0; i < Items.Count; ++i) {
				let path1 = Items.Item(i).Path;
				const hFind = api.FindFirstFile(path1, wfd);
				if (hFind != INVALID_HANDLE_VALUE) {
					api.FindClose(hFind);
					if (!bDelete && !api.StrCmpNI(path1, strTemp, strTemp.length)) {
						if (!strTemp2) {
							if (Sync.FastCopy.opt.NoTemp) {
								return false;
							}
							strTemp2 = GetTempPath(7);
							CreateFolder(strTemp2);
						}
						path1 = strTemp2 + GetFileName(path1);
					}
				} else {
					return false;
				}
				Items2.AddItem(path1);
				arPath.push(path1);
			}
			const hDrop = strTemp2 ? Items2.hDrop : Items.hDrop;
			let strFunc;
			let bStart;
			if (bDelete) {
				strFunc = Sync.FastCopy.opt.Delete;
				bStart = Sync.FastCopy.opt.DeleteStart;
			} else {
				if (bOver) {
					const DropTarget = api.DropTarget(Dest);
					DropTarget.DragOver(Items, grfKeyState, pt, pdwEffect);
				}
				if (pdwEffect[0] & DROPEFFECT_COPY) {
					strFunc = Sync.FastCopy.opt.Copy;
					bStart = Sync.FastCopy.opt.CopyStart;
				} else if (pdwEffect[0] & DROPEFFECT_MOVE) {
					strFunc = Sync.FastCopy.opt.DiffDriveOnly && api.PathIsSameRoot(api.DragQueryFile(hDrop, 0), Dest) ? "" : Sync.FastCopy.opt.Move;
					bStart = Sync.FastCopy.opt.MoveStart;
				}
			}
			// FastCopy overwrites without asking, so when a name already exists in
			// the destination (always so for a paste into the same folder), leave it
			// to Windows, which asks and makes "- Copy" files.
			if (strFunc && !bDelete) {
				for (let i = 0; i < arPath.length; ++i) {
					const path2 = BuildPath(Dest, GetFileName(arPath[i]));
					if (fso.FileExists(path2) || fso.FolderExists(path2)) {
						strFunc = "";
						break;
					}
				}
			}
			if (strFunc) {
				if (strTemp2) {
					for (let i = 0; i < Items.Count; ++i) {
						const path1 = Items.Item(i).Path;
						const hFind = api.FindFirstFile(path1, wfd);
						if (hFind != INVALID_HANDLE_VALUE) {
							api.FindClose(hFind);
							if (!api.StrCmpNI(path1, strTemp, strTemp.length)) {
								if (wfd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
									fso.MoveFolder(path1, strTemp2);
								} else {
									fso.MoveFile(path1, strTemp2);
								}
							}
						}
					}
				}
				api.DragFinish(hDrop);
				Sync.FastCopy.Exec(strFunc.replace(/%dest%/i, Dest), arPath, bStart, Dest);
				return true;
			}
			api.DragFinish(hDrop);
		}
		return false;
	}
};

const attrs = item.attributes;
for (let i = attrs.length; i-- > 0;) {
	Sync.FastCopy.opt[attrs[i].name] = attrs[i].value;
}
Sync.FastCopy.opt.strCmd = ExtractPath(te, Sync.FastCopy.opt.Path);

if (Sync.FastCopy.opt.strCmd && fso.FileExists(Sync.FastCopy.opt.strCmd)) {
	Sync.FastCopy.opt.strCmd = PathQuoteSpaces(Sync.FastCopy.opt.strCmd);
	AddEvent("Drop", function (Ctrl, dataObj, grfKeyState, pt, pdwEffect) {
		switch (Ctrl.Type) {
			case CTRL_SB:
			case CTRL_EB:
			case CTRL_TV:
				const Dest = GetDropTargetItem(Ctrl, Ctrl.hwndList, pt);
				if (Dest && Sync.FastCopy.FO(Ctrl, dataObj, Dest, grfKeyState, pt, pdwEffect, true)) {
					return S_OK
				}
				break;
			case CTRL_DT:
				if (Sync.FastCopy.FO(null, dataObj, Ctrl.FolderItem, grfKeyState, pt, pdwEffect, true)) {
					return S_OK
				}
				break;
		}
	});

	AddEvent("Command", function (Ctrl, hwnd, msg, wParam, lParam) {
		if (Ctrl.Type == CTRL_SB || Ctrl.Type == CTRL_EB) {
			switch ((wParam & 0xfff) + 1) {
				case CommandID_PASTE:
					let Items = api.OleGetClipboard()
					if (Sync.FastCopy.FO(null, Items, Ctrl.FolderItem, MK_LBUTTON, null, Items.pdwEffect, false)) {
						return S_OK;
					}
					break;
				case CommandID_DELETE:
					Items = Ctrl.SelectedItems();
					if (Sync.FastCopy.FO(null, Items, "", MK_LBUTTON, null, Items.pdwEffect, false, true)) {
						return S_OK;
					}
					break;
			}
		}
	});

	AddEvent("InvokeCommand", function (ContextMenu, fMask, hwnd, Verb, Parameters, Directory, nShow, dwHotKey, hIcon) {
		let Items;
		switch (Verb + 1) {
			case CommandID_PASTE:
				const Target = ContextMenu.Items();
				if (Target.Count) {
					Items = api.OleGetClipboard()
					if (Sync.FastCopy.FO(null, Items, Target.Item(0), MK_LBUTTON, null, Items.pdwEffect, false)) {
						return S_OK;
					}
				}
				break;
			case CommandID_DELETE:
				Items = ContextMenu.Items();
				if (Sync.FastCopy.FO(null, Items, "", MK_LBUTTON, null, Items.pdwEffect, false, true)) {
					return S_OK;
				}
				break;
		}
	});
}
