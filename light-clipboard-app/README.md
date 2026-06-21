# 轻剪贴板 Windows 桌面版

这是一个 Windows 桌面应用原型，不是网页。

## 在 VS Code 中运行

1. 用 VS Code 打开这个文件夹：

   `C:\Users\Lenovo\Desktop\历史粘贴\light-clipboard-app`

2. 双击运行：

   `Run-LightClipboard.bat`

或者在 VS Code 终端运行：

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\LightClipboard.ps1
```

## 当前已实现

- 打开真正的 Windows 桌面窗口
- 自动监听系统剪贴板文字
- 搜索历史记录
- 复制历史内容回剪贴板
- 置顶 / 取消置顶
- 删除单条记录
- 普通记录默认保存 3 天
- 置顶记录永不过期
- 本地保存记录到用户 AppData

## 当前限制

图片剪贴板记录先做检测提示，下一步再加入缩略图保存和图片备注搜索。
