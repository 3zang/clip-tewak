# CilpTweak

独立的 Theos iOS 插件，仅注入抖音，在评论顶栏按钮旁增加一个剪切板入口，并带 fish.audio 语音合成（语音替换逻辑参考 AWECommentAudioTweak）。

## 功能概览

- 在抖音评论顶栏原生按钮旁增加剪切板图标按钮。
- 单击入口图标：以半屏页面打开剪切板管理页，拖动顶部横条可展开至全屏。
- 双击入口图标：直接读取系统剪切板文本并保存到本地，自动去重；成功时图标动画反馈，不弹提示，失败才显示提示。
- 本地管理页：默认展示本地保存的文本列表；支持下拉刷新。
- 点击条目：复制文本到系统剪切板并轻微震动反馈；开启自动粘贴后会自动关闭浮窗、唤出键盘并粘贴到输入框，开启自动发送后粘贴完成还会自动发出评论。
- 左滑删除：在本地列表中左滑即可删除对应文本。
- 导入按钮：读取当前剪切板文本并保存到本地，自动去重。
- 自定义入口图标：可输入 SF Symbol 7 图标名称，清空后恢复默认图标。
- 隐藏操作按钮：开启后半屏时隐藏顶部按钮，拉到全屏时再显示。
- 主题切换：默认夜间模式，可在设置中关闭深色主题切换为浅色。
- 语音合成：设置界面顶部「语音」分组下的一级菜单「语音合成」进入二级配置页；「布局设置」「云端配置」同样是一级菜单进二级页，二级页修改自动保存。填 fish.audio API Key（模型默认 s2.1-pro-free，可改；反代地址可配），从服务器音色列表选音色，或上传音频文件克隆音色；评论输入框以匹配前缀正则的文本开头时（如 `/你好`）右下角发送按钮文字变「合成」，点它自动合成语音并自动录音替换发送，无需手动录音（录音完成/预览/上传前把录音文件替换成合成音频）。

## 界面与交互

管理页为单列表布局：

| 位置 | 控件 | 作用 |
| --- | --- | --- |
| 左上角 | 设置按钮 | 打开设置页 |
| 设置按钮右侧 | 导入按钮 | 读取当前剪切板文本并保存到本地 |
| 右上角 | 关闭按钮 | 关闭管理页 |
| 列表 | 文本条目 | 点击复制到系统剪切板 |
| 本地列表条目 | 左滑删除 | 删除该条本地记录 |

入口按钮行为：

- 单击：以半屏方式打开管理页，拖动顶部横条可展开至全屏。
- 双击：直接导入当前剪切板文本，本地保存并去重；成功时图标动画反馈，不弹提示，失败才显示提示。

## 设置项

所有配置通过 NSUserDefaults 持久化。

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| 自动粘贴 | 关闭 | 开启后，复制条目会自动关闭浮窗、唤出键盘并把文本粘贴到输入框光标处 |
| 自动发送 | 关闭 | 开启后，粘贴完成会自动点击发送按钮发出该评论（包含自动粘贴） |
| 发送延迟 | 0.5 秒 | 粘贴完成到自动发送的等待时间，0–8 秒，加减调节步进 0.5 秒 |
| 深色主题 | 开启 | 默认夜间模式；关闭后使用浅色主题 |
| 高斯模糊 | 0 | 0 为禁用；0–30 加减调节步进 0.1，剪切板背景（含文本列表背景色）呈毛玻璃效果，文字保持清晰，数值即模糊半径 |
| 透明度 | 0% | 0% 为不透明；0–100% 加减调节步进 1%，调大后整个面板背景越透，可与高斯模糊叠加或单独使用 |
| 隐藏操作按钮 | 关闭 | 开启后，半屏时隐藏顶部按钮，全屏时显示 |
| 触发按钮图标 | 空 | 输入 SF Symbol 7 图标名称；清空后使用默认图标 |
| 启用语音合成 | 关闭 | 开启后输入框前缀匹配才会触发合成发送 |
| fish.audio API Key | 空 | 用户自己填写，请求以 Bearer 方式发送 |
| 反代地址 | https://api.fish.audio | fish.audio 接口基础地址，可填自己的反代 |
| 模型 | s2.1-pro-free | 合成模型，放 model 请求头，可替换 |
| 输入框前缀正则 | ^/ | 输入框文本以匹配内容开头时触发合成，前缀去掉后合成剩余文字 |
| 合成后自动发送 | 开启 | 合成后默认自动录音替换；开启则录完自动点发送，关闭则停在预览等手动确认发送 |

## 本地存储

- 数据保存在 NSUserDefaults 中。
- 新增文本插入到列表顶部。
- 保存时按完整文本精确去重；已存在的文本不会重复添加，并提示已存在。
- 本地列表支持左滑删除。
- 点击本地列表条目会复制到系统剪切板。

## 注入位置

目标 Bundle ID：

```text
com.ss.iphone.ugc.Aweme
```

入口在 Tweak/Tweak.x 的 %ctor 中调用 CilpSetupHeaderButton()。按钮注入逻辑位于 Tweak/CilpHeaderButton.m，动态 hook 评论面板生命周期，在评论顶栏原生按钮旁插入剪切板按钮。

剪切板按钮自身 Tag 为 19530，Accessibility ID 为 CilpClipboardButton。

## 系统要求

- iOS 15.0 或更高版本
- arm64
- 已安装 Theos，并可调用 ldid 签名

## 构建与同步

```sh
THEOS="$HOME/theos" DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make
```

构建完成后会生成 CilpTweak.dylib，并自动同步到 iCloud 抖音插件目录。之后每次重新编译都会自动覆盖同步。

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
    ├── CilpLocalStore.h / CilpLocalStore.m
    ├── CilpClipboardImporter.h / CilpClipboardImporter.m
    ├── CilpConfig.h / CilpConfig.m
    ├── CilpTheme.h / CilpTheme.m
    └── CilpToast.h / CilpToast.m
```
