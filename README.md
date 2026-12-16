# CilpTweak

仓库地址：https://github.com/3zang/clip-tewak

独立的 Theos iOS Tweak，仅注入抖音（`com.ss.iphone.ugc.Aweme`），在评论顶栏按钮旁增加一个剪切板入口。插件不包含参考项目 `AWECommentAudioTweak` 的音频功能、音频框架或音频配置。

## 功能概览

- 在抖音评论顶栏原生按钮旁增加剪切板图标按钮；若同时安装参考插件，则位于其波形按钮左侧。
- **单击入口图标**：以半屏 PageSheet 打开剪切板管理页；拖动顶部横条可展开至全屏。
- **双击入口图标**：直接读取系统剪切板，并按当前模式保存或上传，同时弹出 Toast 提示。
- **本地优先**：云端功能默认关闭，默认使用本地存储；关闭云端时不会发起任何云端请求。
- **单列表管理页**：默认展示云端或本地列表，不拆分左右两栏；左上角为设置按钮和导入按钮，右上角为关闭按钮。
- **本地列表**：点击条目复制到剪切板；支持左滑删除；本地保存自动去重。
- **云端列表**：启用云端并填写服务器地址后，通过 `GET /api/list` 拉取；支持下拉刷新；云端数据中的 `#.` 前缀统一移除。
- **云端上传**：点击导入按钮或双击入口图标，将剪切板文本通过 `POST /api/add` 上传；客户端不做去重，由云端服务端处理。
- **自动关闭**：可设置复制条目后自动关闭当前浮窗。
- **复制后唤出键盘**：可设置复制条目后关闭当前页面并尝试激活底层页面输入框。
- **主题切换**：默认夜间/深色主题，可在设置中切换为浅色主题；强调色不使用蓝色。
- **GitHub 入口**：设置页底部提供 GitHub 图标，点击打开仓库地址。
- **Toast 提示**：导入、去重、上传、复制、删除和设置保存均提供提示。

## 界面与交互

管理页为单列表布局：

| 位置 | 控件 | 作用 |
| --- | --- | --- |
| 左上角 | `gearshape` 设置按钮 | 打开设置页 |
| 设置按钮右侧 | `tray.and.arrow.up` 导入按钮 | 读取当前剪切板文本并按模式保存或上传 |
| 右上角 | `xmark` 关闭按钮 | 关闭管理页 |
| 列表 | 文本条目 | 点击复制到系统剪切板 |
| 本地列表条目 | 左滑删除 | 删除该条本地记录 |
| 云端列表 | 下拉刷新 | 重新请求 `GET /api/list` |

入口按钮行为：

- 单击：以半屏方式打开管理页，拖动顶部横条可展开至全屏。
- 双击：直接导入当前剪切板文本；本地模式保存并去重，云端模式上传到云端，并显示 Toast。

## 设置项

所有配置通过 `NSUserDefaults` 持久化。云端功能默认关闭，服务器地址与 Header 默认均为空，不设置任何示例或占位地址。

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| 启用云端 | 关闭 | 关闭时使用本地存储，并折叠云端配置区域 |
| 服务器地址 | 空 | 仅在启用云端后显示和编辑，无占位符 |
| Header Key 名称 | 空 | 与 Header Key 值同时填写或同时留空 |
| Header Key 值 | 空 | 与 Header Key 名称同时填写或同时留空 |
| 自动关闭浮窗 | 关闭 | 开启后，复制条目自动关闭管理页 |
| 复制后关闭当前页面并唤出键盘 | 关闭 | 开启后，复制条目会关闭管理页并尝试唤出底层输入键盘 |
| 深色主题 | 开启 | 默认夜间模式；关闭后使用浅色主题 |

服务器地址未填写协议时会自动补齐 `https://`，并移除末尾多余的 `/`。Header Key 名称和值都非空时，列表与上传请求都会附加该请求头。

## API 约定

### 获取云端列表

```http
GET {server}/api/list
Accept: application/json
```

支持以下响应结构：

```json
["text1", "text2"]
```

或：

```json
{
  "status": 200,
  "message": "操作成功!",
  "data": ["#.text1", "text2"]
}
```

插件会读取字符串数组，并统一移除每一项开头的 `#.` 前缀；其他字段会被忽略。

### 上传文本

```http
POST {server}/api/add
Content-Type: application/json
Accept: application/json

{"text":"剪切板文本"}
```

如果配置了 Header，则会同时附加：

```http
{Header 名称}: {Header 值}
```

上传成功后，管理页处于云端模式时会自动刷新云端列表；客户端不会对云端上传内容做去重。

## 本地存储

- 数据保存在 `NSUserDefaults` 中。
- 新增文本插入到列表顶部。
- 保存时按完整文本精确去重；已存在的文本不会重复添加，并提示“本地已存在，未重复保存”。
- 本地列表支持左滑删除。
- 点击本地列表条目会复制到系统剪切板。

## 注入位置与生命周期

目标 Bundle ID：

```text
com.ss.iphone.ugc.Aweme
```

入口在 `Tweak/Tweak.x` 的 `%ctor` 中调用 `CilpSetupHeaderButton()`。按钮注入逻辑位于 `Tweak/CilpHeaderButton.m`，动态 hook 以下评论面板生命周期：

- `AWECommentPanelContainerSwiftImpl.CommentContainerInnerViewController`
  - `viewDidLayoutSubviews`
  - `viewDidAppear:`
- `AWECommentPanelContainerSwiftImpl.CommentContainerInnerViewHolder`
  - `setupViewHolder`
  - `enterFullScreen`
  - `exitFullScreen`
- `AWECommentContainerViewController`
  - `viewDidAppear:`

按钮定位优先参考评论顶栏中的 `CommentPanelCloseButton`、`CommentPanelMagnifyButton`、`CommentPanelShrinkButton`，并使用 `AWECommentSwiftBizUI.CommentInteractionBaseButton` 兜底；同时兼容参考项目的波形按钮（Tag `19529` / Accessibility ID `AWECAWaveformButton`）。剪切板按钮自身 Tag 为 `19530`，Accessibility ID 为 `CilpClipboardButton`。

## 系统要求

- iOS 15.0 或更高版本
- arm64
- 已安装 Theos，并可调用 `ldid` 签名

`Makefile` 会自动检测 `/opt/homebrew/bin/ldid` 和 `/usr/local/bin/ldid`，并将其目录加入构建时的 `PATH`。

## 构建与同步

```sh
THEOS="$HOME/theos" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make
```

构建完成后会生成：

```text
CilpTweak.dylib
```

同时通过 `Makefile` 的 `after-all` 步骤自动同步到 iCloud 抖音插件目录：

```text
~/Library/Mobile Documents/com~apple~CloudDocs/应用插件/抖音插件/CilpTweak.dylib
```

之后每次重新编译生成的 `CilpTweak.dylib` 都会自动覆盖同步到该目录。

如需打包为 deb：

```sh
THEOS="$HOME/theos" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make package
```

## 目录结构

```text
CilpTweak/
├── Makefile
├── CilpTweak.plist
├── control
├── README.md
└── Tweak/
    ├── Tweak.x
    ├── CilpHeaderButton.h / CilpHeaderButton.m
    ├── CilpManagerViewController.h / CilpManagerViewController.m
    ├── CilpSettingsViewController.h / CilpSettingsViewController.m
    ├── CilpAPIClient.h / CilpAPIClient.m
    ├── CilpLocalStore.h / CilpLocalStore.m
    ├── CilpClipboardImporter.h / CilpClipboardImporter.m
    ├── CilpConfig.h / CilpConfig.m
    ├── CilpTheme.h / CilpTheme.m
    └── CilpToast.h / CilpToast.m
```
