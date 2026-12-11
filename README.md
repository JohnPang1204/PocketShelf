# PocketShelf

> 拖文件时晃一下鼠标，旁边就会弹出一个浮动"架子"，先把东西放上去，再从容地拖到目的地。

PocketShelf 是一个轻量的 macOS 菜单栏工具，专门解决"拖拽路程太远"的问题：从一个窗口拖到另一个窗口、跨桌面（Space）、跨全屏 app，或者需要从好几个地方收集文件再一起拖走的时候。

- 纯 Swift + AppKit，零第三方依赖
- 不需要辅助功能（Accessibility）权限
- 不联网，不收集任何数据

---

## 目录

- [功能](#功能)
- [安装](#安装)
- [使用方法](#使用方法)
- [设置](#设置)
- [常见问题](#常见问题)
- [从源码编译](#从源码编译)
- [项目结构](#项目结构)
- [实现原理](#实现原理)
- [路线图](#路线图)

---

## 功能

**打开架子**
- 🫨 **晃动**：拖着任何东西时左右快速晃两三下鼠标
- ⇧ **按住 Shift**：拖动时按住 ⇧（需在设置中开启）
- ⌨️ **快捷键**：`⌃⌥D` 在鼠标位置开一个空架子
- 📥 **拖到菜单栏图标**：把文件直接丢到托盘图标上

**放进架子**
- 文件、文件夹
- 照片 app、邮件附件等"承诺文件"（file promise）
- 图片数据（例如截图预览里拖出来的图）
- 纯文字、网址

**从架子拿出**
- 拖动堆叠图标 → 一次带走全部
- 列表模式 → 逐个拖出、双击打开、单独移除
- 拖出行为与 Finder 一致：同一磁盘为**移动**，跨磁盘为**复制**，按住 ⌥ 强制复制，拖进废纸篓即删除

**架子上的操作（⋯ 菜单）**

| 操作 | 说明 |
|---|---|
| Quick Look | 预览全部文件（也可按空格） |
| Share… | 系统分享面板（信息、邮件、备忘录等） |
| AirDrop | 直接隔空投送 |
| Copy | 复制到剪贴板 |
| Copy File Paths | 复制所有文件的完整路径 |
| Show in Finder | 在 Finder 中选中这些文件 |
| Copy to Folder… | 复制到指定文件夹 |
| Compress to ZIP | 打包成 ZIP，结果会自动放回架子 |
| Add from Clipboard | 把剪贴板内容加入架子 |
| Clear Shelf | 清空 |

可以同时开多个架子，架子之间也能互相拖。

---

## 安装

### 方式一：下载 DMG

1. 打开 `PocketShelf-x.x.dmg`，把 **PocketShelf** 拖进 **Applications**
2. 双击打开 PocketShelf。第一次会提示"无法验证开发者"，点 **完成**（不要点"移到废纸篓"）
3. 打开 **系统设置 → 隐私与安全性**，拉到最下面，点 **仍要打开**，输入密码确认
4. 之后就能正常使用了

> 如果第 3 步找不到按钮，在终端执行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/PocketShelf.app
> ```

### 方式二：从源码编译（推荐给开发者）

自己编译的 app 不会被 Gatekeeper 拦截，不需要上面的第 2、3 步。

```bash
git clone <仓库地址> PocketShelf
cd PocketShelf
./build.sh --install
```

详见 [从源码编译](#从源码编译)。

**系统要求**：macOS 13 Ventura 或更新版本，Apple Silicon 与 Intel 均可。

---

## 使用方法

PocketShelf 启动后**没有 Dock 图标**，只在屏幕右上角菜单栏显示一个托盘图标。

**基本流程**

1. 在 Finder 里拖起一个或多个文件
2. 拖着的同时左右晃两下鼠标 → 光标处弹出架子
3. 松手，文件留在架子上
4. 切换到目标位置（另一个窗口、另一个桌面、全屏 app……）
5. 从架子上把文件拖过去

**架子上的交互**

| 动作 | 效果 |
|---|---|
| 拖动堆叠图标 | 拖出全部内容 |
| 单击堆叠图标 | 展开为列表 |
| 拖动列表中的某一项 | 只拖出这一项 |
| 双击列表中的某一项 | 用默认 app 打开 |
| 拖动标题栏 | 移动架子位置 |
| 点 ✕ | 关闭架子 |

**键盘快捷键**（架子处于焦点时）

| 按键 | 作用 |
|---|---|
| `Space` | Quick Look 预览 |
| `⌘C` | 复制全部内容 |
| `⌘V` | 从剪贴板加入 |
| `⌘W` | 关闭架子 |
| `Esc` | 收起列表 |
| `⌃⌥D` | （全局）新建空架子 |

---

## 设置

全部设置都在菜单栏图标的下拉菜单里：

| 设置项 | 默认值 | 说明 |
|---|---|---|
| Shake to Open Shelf | 开 | 拖动时晃动打开架子 |
| Shake Sensitivity | Medium | Low / Medium / High，太容易误触发就调低 |
| Hold ⇧ While Dragging to Open | 关 | 拖动时按住 Shift 打开架子 |
| Remove Items After Dragging Out | 开 | 拖出后从架子上移除；架子清空后自动关闭 |
| Launch at Login | 关 | 开机自动启动（需将 app 放在"应用程序"文件夹） |

---

## 常见问题

**晃了没反应？**
- 确认菜单里 *Shake to Open Shelf* 是勾选的
- 把 *Shake Sensitivity* 调到 High 试试
- 晃动幅度要稍大一点（每次左右至少约 2 cm），速度要快

**正常拖东西时老是误触发？**
把灵敏度调到 Low，或者关掉晃动，改用 ⇧ 或快捷键。

**拖出去后原文件不见了？**
这是正常的"移动"行为，和直接从 Finder 拖一样。同一磁盘内默认移动；想保留原文件，拖出时按住 ⌥（Option）改为复制。

**Launch at Login 打不开？**
需要先把 app 放进 `/Applications` 或 `~/Applications`（`./build.sh --install` 会自动放到 `~/Applications`）。

**快捷键 ⌃⌥D 没反应？**
可能与其他 app 的快捷键冲突。目前快捷键写在 `AppDelegate.swift` 里，可以自行修改。

**架子里的文件存在哪里？**
架子只保存文件的**引用**，不会复制文件。只有图片数据、承诺文件和 ZIP 会存到系统临时目录，PocketShelf 每次启动时会清理。

---

## 从源码编译

**准备**：只需要 Command Line Tools（不需要完整的 Xcode）。

```bash
xcode-select --install
```

**编译脚本**

```bash
./build.sh             # 只编译，产物在 build/PocketShelf.app
./build.sh --run       # 编译后立即启动
./build.sh --install   # 编译、安装到 ~/Applications 并启动
./make_dmg.sh          # 编译通用版（Apple Silicon + Intel）并打包成 DMG
```

**用 Developer ID 签名 + 公证**（可选，需要付费的 Apple Developer 账号）

公证后的 DMG，别人打开时不会出现任何安全警告。

```bash
# 只需设置一次
xcrun notarytool store-credentials pocketshelf

DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="pocketshelf" \
./make_dmg.sh
```

**用 Xcode 开发调试**

```bash
open Package.swift
```

选择 `PocketShelf` scheme，直接 Run。

---

## 项目结构

```
PocketShelf/
├── Package.swift
├── build.sh                    编译并组装 .app（ad-hoc 签名）
├── make_dmg.sh                 通用二进制 + DMG（可选公证）
├── Resources/
│   └── Info.plist              LSUIElement=true（无 Dock 图标）
├── Scripts/
│   └── make_icon.swift         用代码画 app 图标并生成 .icns
└── Sources/PocketShelf/
    ├── main.swift              入口，accessory 模式
    ├── AppDelegate.swift       菜单栏图标、菜单、拖到图标、全局快捷键
    ├── DragShakeDetector.swift 晃动检测（核心）
    ├── HotKey.swift            Carbon 全局快捷键封装
    ├── ShelfManager.swift      管理所有打开的架子
    ├── ShelfController.swift   单个架子：条目、拖出、操作菜单、Quick Look
    ├── ShelfPanel.swift        不抢焦点的浮动 NSPanel
    ├── ShelfViews.swift        毛玻璃背景、标题栏、堆叠视图、列表视图
    ├── ShelfItem.swift         条目模型、剪贴板读取、缩略图、ZIP
    └── Settings.swift          UserDefaults 设置
```

---

## 实现原理

### 晃动检测：怎么知道"正在拖东西并且在晃"

macOS 没有提供"其他 app 正在拖放"的通知，PocketShelf 用三步来判断：

1. **监听按下**：`NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown)` 监听其他 app 的鼠标按下。全局监听鼠标事件不需要辅助功能权限。
2. **按住期间轮询**：用 60 Hz 定时器读取 `NSEvent.mouseLocation`，松开鼠标立即停止，平时几乎零开销。
3. **确认是真拖放**：只有当系统拖放剪贴板 `NSPasteboard(name: .drag).changeCount` 发生变化时才开始计算。移动窗口、框选文字、拖动滑块都不会改变它，所以不会误触发。

判断"晃动"时用了**带滞后的方向反转计数**：

- 鼠标在 x 方向至少走 22 pt 才算一次转向，过滤手抖
- 0.75 秒内转向次数 ≥ 阈值（High 2 / Medium 3 / Low 4）即判定为晃动
- 每次拖动最多触发一次

### 不抢焦点的浮动窗口

架子是 `NSPanel`，样式为 `.borderless + .nonactivatingPanel`：点它不会让你正在用的 app 失去焦点。`collectionBehavior` 设为 `.canJoinAllSpaces + .fullScreenAuxiliary`，切换桌面、进入全屏 app 时架子依然可见。

### 拖出

`ShelfController` 实现 `NSDraggingSource`，对外部 app 开放 `copy / move / link / generic / delete` 全部操作，由接收方（例如 Finder）按自己的规则决定是移动还是复制。拖放结束时根据实际执行的操作决定是否从架子上移除。

### 全局快捷键

使用 Carbon 的 `RegisterEventHotKey`，同样不需要辅助功能权限。

---

## 路线图

- [ ] 刘海（Notch）区域拖入开架子
- [ ] 架子命名、颜色标签
- [ ] 重启后保留架子内容
- [ ] 上传到云端（S3 / Cloudflare R2）并复制分享链接
- [ ] 自定义操作（调用快捷指令或 shell 脚本）
- [ ] 忽略晃动的 app 黑名单
- [ ] 设置窗口 + 自定义快捷键
- [ ] 图片快速操作：缩放、转格式、去除元数据

---

## 致谢

交互灵感来自 [Dropover](https://dropoverapp.com)。PocketShelf 是独立实现的学习项目，代码、名称与图标均为原创。
