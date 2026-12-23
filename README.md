# Island for Orca

Island for Orca 是 [Orca](https://orca.dev) 的 macOS 插件。它在屏幕顶部显示一个刘海式的小岛：哪个 agent 在等你、哪个完成了、哪个失败了，一眼就能看到，并且能直接跳过去。

Windows 和 Linux 上也能安装运行：提供状态栏摘要、系统通知、跳转和会话重命名；原生小岛界面目前仅 macOS 支持。

社区插件，不是 Orca 团队制作，也未经其认可。界面目前只有中文；封面图与语言无关。

> **本项目基于 [Leo-Ni88/orca-island](https://github.com/Leo-Ni88/orca-island)（MIT）改造。** 插件 ID 跟随发布者变为 `houpe.agent-island`（和上游的 ID 不同，两者可以并存），原有功能全部保留；原作者署名保留在 LICENSE 里，在此基础上重做了外观、加了在设置面板里重命名会话和「点击条目直接跳转」开关，并修了几处同步问题。改动清单见[本分支改了什么](#本分支改了什么)，用法见[操作说明](#操作说明)。

[English](#english)

![Island for Orca: a prompt that needs you, the list, and the prompt opened in the island](media/cover.png)

![Peek, open the list, open a prompt, answer it, and the agent goes back to work](media/gifs/answer.gif)

> 界面目前只有中文；封面图和动图与语言无关。英文界面在[路线图](docs/roadmap.md)里。

## 功能

- **等你的事一眼可见**
  - Claude Code（或其他 agent）停在权限确认时，小岛变成琥珀色，并弹出问题预览。
  - 完成和失败也会提示，并播放简短的提示音（可关闭）。
  - 运行中的 agent 只更新计数。列表不会自己打开，预览会自动收起。
- **所有事情一个列表**
  - 点击小岛打开列表，可按项目或按 Bot 分组；项目页签只放终端会话，Bot 及其问题、派出的会话都在 Bot 页签；「已完成」页签列出最近一天结束的会话。
  - 列表包括：终端会话、等你决定的 Orca bot 问题、插件授权、失败的自动化，以及编排关卡。
  - 每行最前面是状态（运行中是一个转动的圆弧），副标题里已经写明它来自哪里。
  - 悬停只会让小岛变大、发光，不会打开列表。
- **打开一行，或直接跳过去**
  - 默认点击一行就直接跳到 Orca（设置「点击条目直接跳转」，默认开）；关掉它，就变成先在小岛里打开这一行，看问题、选项和来源，再点「去 Orca」。
  - 要跳到 Orca：点这一行的 **↗**、打开后的按钮、或点预览；也可以在任何地方按 **⌃⌥⇧U** 跳到下一条等你的事。
  - 终端行会直接跳到那个终端。Bot 的「需要你处理」事项会在 Orca 里直接打开那一项（需要 Orca 1.4.293 或更新）。Bot 的聊天标签页 Orca 还不能直接打开，小岛会告诉你切到哪个聊天。
- **已知限制**：来自 Orca，不是小岛本身的问题。Orca 提供相应接口后就会消失，见 [Needs Orca](docs/roadmap.md#needs-orca)。
  - **直接打开 bot 事项需要 Orca 1.4.293 或更新。**
    - 更早的 Orca 会忽略链接里的事项编号，只打开这个 bot。
  - **Bot 的问题需要在 Orca 里回答。** Orca 目前不允许插件回答：[stablyai/orca#48010](https://github.com/stablyai/orca/issues/48010)。
  - **Bot 聊天不会自动切换标签页。**
    - Orca 会停在上次打开的那个右侧标签（主页、聊天或某个插件面板），插件无法选择。
    - 小岛会告诉你切到哪个聊天。
- **在小岛里直接回答（默认关闭）**
  - 在 ⚙ 里打开并确认后，可以直接选择选项或输入回复，回答 Claude Code 的提示。
  - 输入之前，插件会先确认终端上的提示仍是你看到的那一个。
  - Bot 的问题在 Orca 里回答。
- **保持列表整洁**
  - 已结束的行点 × 就移除，除非那个 agent 有新动作，否则不会再出现。
  - 「需要你」的行点 × 会隐藏 30 分钟；问题变了会立刻回来。
  - 「清空已完成 (N)」一次清掉所有已结束的行。
  - 以上操作都可以在几秒内「撤销」。
- **一键关闭**
  - 可以关 1 小时、关到明早 8 点，或一直关到你打开为止。
  - 入口有三个：列表里的 ⏻、菜单栏图标，以及 Orca 状态栏的暂停按钮（关 1 小时）。
  - 关闭期间：没有小岛、声音、通知和快捷键，也不读写任何终端；后台仍然记录状态。
  - 状态栏会显示「Island 已关闭」，点它或在设置里打开「启用 Island」即可恢复。
  - 恢复时只显示一条安静的摘要，例如「关闭的 25 分钟里：2 个问题在等你回答…」，只算这段时间里新发生的事。
- **不打扰**
  - 锁屏时保持安静，回来后显示一条摘要，例如「你离开的 1 小时 10 分钟里：1 个任务失败…」；点它直接跳到这些新行。
  - 有刘海的 MacBook 上，小岛从刘海里展开；其他屏幕上，它是顶部居中的小药丸。也可以只显示在菜单栏。
  - 多块屏幕可以分别设置：每块屏单独选择顶部小岛、左侧或右侧边栏胶囊或隐藏；新接入的屏幕默认跟随全局设置。
  - 默认在截图和录屏中隐藏（尽力而为）。

## 操作说明

**收起时**

小岛只从刘海两侧各伸出一小段：左边是运行中的数量（一个转动的黄色圆弧加数字），右边是运行时长。鼠标移上去只会放大、发光，不会展开。

![收起状态](docs/screenshots/pill.png)

**展开列表**

点一下小岛就展开。列表按项目（或按 Bot）分组：项目名用项目色，后面跟着分支名；一个项目有多个工作区时，每个工作区单独一行小标题。切到「已完成」页签，可以看到最近一天内结束的会话（最新在上），包括已经读过、从列表里消失的那些。

![展开的列表](docs/screenshots/list.png)

| 位置 | 能做什么 |
|---|---|
| 点一行 | 直接跳到 Orca 里对应的终端（可在设置里改成先看详情）；「需要你」的行始终先打开详情，问题、选项和来源都在这里看 |
| 行右侧 ↗ | 跳到 Orca |
| 行右侧 × | 已结束的行：移除；等你的行：隐藏 30 分钟；几秒内可以「撤销」 |
| 顶部「已完成」页签 | 最近一天内结束的会话（最新在上），包括已读后从列表消失的；点一行或 ↗ 跳到 Orca，× 移除，底部「清空已完成」清空这一页 |
| 底部「清空已完成 (N)」 | 一次清掉所有已结束的行 |
| 顶部 ⏻ | 关闭 1 小时、关到明早 8 点，或一直关到你打开 |
| 顶部 ⚙ | 小岛内设置：提醒强度、声音、系统通知、完成提醒的最短时长、显示位置、空闲时是否显示小岛、截图和录屏时是否隐藏、全局快捷键、点击条目是否直接跳转、是否允许直接回答、是否显示 Orca 里等你决定的事、记录事件；下面按屏幕设置显示开关和样式；下面列出全部会话，点一条就能改名 |
| 任何地方按 ⌃⌥⇧U | 跳到下一条需要你处理的事 |

![行右侧的操作：↗ 跳到 Orca](docs/screenshots/row-actions.png)

![小岛里的 ⚙ 设置面板](docs/screenshots/settings.png)

## 本分支改了什么

| 改造前（原项目） | 现在 |
|---|---|
| ![](docs/screenshots/pill-before.png) | ![](docs/screenshots/pill.png) |

胶囊中间空着的那一段是刘海。右图是鼠标放在小岛上时的描边，静止时描边细到几乎看不见。

相对上游（`0f4bf02`）一共改了 14 个文本文件和 18 张图片、约 +1580 / −320 行，其中小岛本体 `helper/island.swift` 约 690 行。下面是完整清单。

**收起状态**

- **宽度按内容算，不再固定。** 刘海屏原来固定「刘海宽 + 220pt」（约 399pt），现在只伸出两小段翅膀：每侧最少 46pt，按内容加宽，实测约 271pt，窄了三分之一。无刘海屏原来固定 320pt，现在在 120–300pt 之间自适应，标题过长就截断。
- **去掉了那圈白框。** 静止时描边从 1.5pt、90% 不透明度降到 0.75pt、16%，几乎看不见；鼠标移上去才显示状态色描边和光晕。只有「需要你」时，静止状态带一点暖色光晕。
- **内容居中在两侧翅膀里。** 原来数字和时长被推到最外沿、中间空一大段；现在左边是状态图标加数量，右边是时长，各自在自己的翅膀里居中。
- **数字和时长换了层级。** 数量改成白色（原来用状态色），时长降到 50% 透明度；「需要你」时显示「等待 x」；旁边还有别的任务在跑时显示小转圈加数量；离开徽标改成橙色胶囊。
- **状态图标换成系统图标。** 原来用字符 `◌ ! ✗ ✓ ⊘`，现在用 SF Symbol（感叹号、叉、对勾、减号的圆标）。

**运行中的指示**

- **运行中 = 转动。** 原来的灰色静态圆环换成转动的圆弧：淡轨道加一段亮弧，1.2 秒一圈。用在收起胶囊、列表行、详情页头和预览里；系统开了「减弱动态效果」时停转。
- **颜色用 Orca 自己的黄。** 运行中从灰色改成 `#FCBD00`。
- **展开列表右上角的分组计数保持静态。** 那里转起来太花，只有行内和胶囊里转。

**展开列表**

- **项目名更大、带颜色。** 从 11.5pt 加粗改成 13pt 加粗，并按项目名固定分配 8 种颜色之一，同一个项目每次都是同一个颜色；无刘海胶囊和预览里的项目名也跟着上色。
- **项目图标用 Orca 自己的。** 直接读 Orca 里设置的图标（图片和 emoji 都支持），没有图标时才回退成文件夹；emoji 不再被裁切。
- **分支名跟在项目名后面。** 一个项目只有一个工作区时，分支名和项目名同一行；多个工作区时仍然各占一行小标题。小标题的字号、亮度和缩进都调大了（10.5pt / 50% → 11.5pt / 78%）。
- **去掉了重复的终端小图标。** 来源已经写在副标题里。
- **一行里的东西对齐到同一条基线。** 状态图标、标题、右侧状态和操作按钮都按第一行顶部对齐；右侧状态拆成「状态（状态色）+ 时长（暗色等宽）」，字号统一到 12pt；状态和时长用固定列宽，每一行的状态、时长都从同一列开始，行内的转圈缩到 11pt。
- **展开的面板四角都是圆角。** 只有贴在屏幕边缘的收起胶囊保持平顶。

**新功能**

- **列表里重命名会话。** 打开 ⚙ 设置面板，所有会话都列在「重命名会话」下面，点哪条就改哪条的标题，回车保存，Esc 取消，关掉小岛也会取消。改的是 Orca 自己的终端标签页标题，所以 Orca 的标签页、侧栏和历史里的名字一起变。
- **「点击条目直接跳转」开关（默认开）。** 开：点一行直接跳到 Orca；关：先打开详情，再点「去 Orca」。小岛 ⚙ 和 Orca 的插件设置里都能改。
- **「空闲时也显示小岛」开关（默认关）。** 开：没有任何任务时也留一个只带齿轮的小胶囊，点它打开设置；关：像原来一样完全隐藏。
- **「已完成」页签。** 列表顶部在「项目」「Bot」后面多了一个「已完成」，列出最近一天内结束的会话（完成、失败、已中断），最新的在最上面；已读后从列表消失的也还在。点一行或 ↗ 跳到 Orca，× 移除这一条，底部「清空已完成」清空这一页；超过一天自动清掉，最多保留 50 条。
- **按屏幕显示与左/右侧边栏胶囊。** ⚙ → 屏幕 里逐块显示器设置是否显示以及样式（跟随全局 / 顶部小岛 / 左侧边栏 / 右侧边栏）；贴屏幕左边缘或右边缘垂直居中的竖向胶囊，点击向屏幕内侧展开面板，展开时使用更多屏幕高度。长标题会自动换成两行，不再直接省略。新屏幕默认显示并跟随全局；全部隐藏后可用命令「Island: Reset screen display settings」恢复。
- **设置都在小岛里。** ⚙ 面板现在能直接改：提醒强度、声音、系统通知、完成提醒的最短时长、显示位置、空闲时是否显示小岛、截图和录屏时是否隐藏、全局快捷键、点击条目是否直接跳转、是否允许直接回答、是否显示 Orca 里等你决定的事、记录事件。只有「启用 Island」总开关和「Island 程序」仍留在 Orca 的插件设置里。
- **打开小岛时重新读取 Orca 的项目列表。** 在 Orca 里改了项目图标、项目名或工作区，下次打开小岛就是新的。

**修掉的问题**

- **运行中的任务会从小岛里消失。** 原来对账只认会话 id，从 `orca worktree ps` 同步来的行（只有终端 id）对不上就被删掉，查询失败时还会把该工作区运行中的行全删。现在会话 id、终端 id、面板任一对上就保留，查询失败一律保留，`worktree ps` 仍列为运行中的面板也不会被删。
- **被误删或一开始没抓到的任务不会自己回来。** 现在每次读取 Orca 目录（每 60 秒，点开小岛时也会）都重新补种，最多 1 分钟回来；长时间没动静的运行行 3 分钟就向 Orca 核实（原 20 分钟）。
- **「已完成」里的行点了乱跳，或者没反应。** 记录只存了标题，会话从列表消失后就找不到它在哪个终端。现在每条记录都留着终端、会话和工作区的位置；`worktree ps` 没给终端句柄的行用 `orca terminal list` 按面板补上；会话的终端已经关掉时，不再猜「工作区里唯一的那一个」，而是打开它所在的工作区。顺带把时长列加宽，`23h59m` 不再显示成 `23h5…`。
- **已经在跑的终端 agent 会被漏掉。** 原来没有 `mainAgent` 的终端会话不会同步进小岛，会出现「明明 3 个在跑，只显示 2 个」。
- **已读的完成项会压过运行中的项。** 原来胶囊可能显示「0」加一段不相干的时长；现在排序和计数都只把进行中的和未读的完成项排在前面。
- **重命名到一半关掉小岛，那一行下次打开会变成空白输入框。** 现在关闭、返回或打开详情时都会结束重命名。
- **展开列表的卡片整块偏右、顶边描边被切掉一半。** 行的缩进原来加在卡片外面（左 26pt、右 8pt），现在加在卡片里面，左右各 8pt；展开面板的描边下移 1pt，顶边和其余三边一样完整。「已完成」页签没有内容时的提示也改为垂直居中。
- **emoji 项目图标永远不更新。** 原来只认图片图标。
- **在 Orca 里改了项目图标，小岛不变。** 现在打开小岛即刷新。
- **设置页的下拉选项点不到。** 展开的选项原来浮在下面的卡片之上、被后面的卡片盖住，像「右侧边栏」这样的靠下选项点了没反应。现在下拉直接在当前行下方展开并把后面的内容往下推，每个选项都能点到。
- **回答完提示后，那一行还一直显示「等待」，胶囊的「等待 N」也跟着多算。** Orca 的会话在提示被回答后继续同一轮，发来的 `working` 带的是这一轮原来的开始时间（比提示早），原来被当成过期帧丢掉，行就卡在「等待」直到下一轮开始。现在结束「等待」的 `working` 不再被丢掉。顺带：Windows 胶囊有「等待」时，右侧显示等得最久的那一行的时长（和列表、macOS 一致），不再显示无关的运行中任务的时长。

**测试和文档**

- 自动化测试从 173 条加到 195 条，新增覆盖：无 `mainAgent` 的终端 agent 同步、已读完成项不压过运行中、直接跳转开关、在设置面板里重命名、关掉小岛时不会留下半改名的行、运行中指示器确实在转、⏻ 和 ⚙ 图标大小一致、空闲时是否显示小岛、运行中的行按终端 id 保留、被误删的行会重新补回来、已完成页签只列结束过的会话且 × 和「清空已完成」会移除它们、设置可以从小岛里改且非法值被拒、会话消失后的已完成行仍能跳回它的终端、终端已关闭的行不再猜错，以及 Windows/Linux 的 CLI 路径、数据目录、环境变量、链接打开和 `.cmd` 安全启动。
- README 改成中文在前、英文在后；收起状态、列表、行操作和设置面板的截图已换成新界面，封面、动图和预览/详情等截图仍是上游的旧界面；多屏按屏设置与侧边栏新增 3 条测试，`orca plugin test .` 198/198 通过；版本号 1.1.2。

## 安装

需要：
- Orca 1.4.259 或更新
- 显示小岛需要 macOS 14 或更新，以及 Xcode 命令行工具（`xcode-select --install`）。没有命令行工具时会使用只有药丸的简化版。

Windows 和 Linux 上也能安装，但功能较少，见[平台支持](#平台支持)。

在 Orca 插件目录里安装，或在命令行运行：

```sh
orca plugin install houpe/orca-island
```

也可以克隆仓库后安装本地目录：

```sh
git clone https://github.com/houpe/orca-island.git
cd orca-island
orca plugin install .
```

Orca 会列出插件需要的权限（见 [SECURITY.md](SECURITY.md)），由你确认后才会启用。

首次启动时，插件会在你的 Mac 上编译它的 Swift 小程序，约 10 秒，进度显示在 Orca 状态栏。编译结果缓存在 `~/Library/Caches/orca-island/`，不会下载任何预编译程序。

## 平台支持

**macOS 14+：全部功能。** 小岛（从刘海展开，或顶部的小药丸）、列表、预览、直接回答和快捷键。编译小程序需要 Xcode 命令行工具；没有时只有药丸（JXA）。

**Windows：小岛是 WPF 版（PowerShell 绘制，`helper/island.wpf.ps1`）。** 药丸、列表（项目 / Bot / 完成）、⚙ 设置面板（提醒强度、声音、系统通知、最短时长、空闲显示、数据开关、会话重命名）、点击跳转、忽略、暂停和 ⏻ 都有；点击小岛不会抢走键盘焦点，除了在改名框里输入的那几秒。没有的：预览（peek 画面）、详情视图、直接回答、多屏侧栏样式、全局快捷键、截图隐藏。

**Linux：没有小岛。** 插件能安装和运行，但只有：
- Orca 状态栏里的摘要；
- 「需要你」和失败时的系统通知（提醒强度不是「安静」时，完成也会通知）；
- 状态栏里的开关按钮。

Linux 还没有在实机上测试过，但代码已按平台处理：
- 默认 `orca` 命令行：macOS 用 Orca.app 自带的；Windows 用 `%LOCALAPPDATA%\Programs\Orca\resources\bin\orca.exe`；Linux 用 `orca-ide`。都可以用 `ORCA_CLI_COMMAND` 或[设置](#设置)里的「命令行工具 orca 的路径」覆盖。
- 数据目录按平台解析（`ORCA_USER_DATA_PATH` 优先），所以也能直接发现新的 bot 事项；如果和 Orca 实际目录不一致，设置这个环境变量即可。
- 跳到 bot 时，macOS 用 `open`，Linux 用 `xdg-open`，Windows 用 `cmd.exe` 的 `start` 打开 `orca://` 链接。
- 如果命令行路径是 `.cmd` 或 `.bat`，会通过 `cmd.exe` 启动，并拒绝无法安全转义的参数。

[功能](#功能)里列出的「已知限制」在所有系统上都存在。欢迎在 Windows 和 Linux 上试用后反馈或提交 PR。

## 设置

下面大部分设置直接在小岛的 ⚙ 面板里改；全部设置都在 Orca 的插件设置里找到 Island for Orca：

| 设置 | 默认 | 说明 |
|---|---|---|
| 启用 Island | 开 | 总开关，也可以用来重新打开 |
| Island 程序 | Swift | Swift、JXA（只有药丸）或关闭（只用状态栏和通知） |
| 提醒强度 | 标准 | 安静：只提醒需要你和失败；全部：短任务也提醒 |
| 显示位置 | 自动 | 刘海或药丸、仅菜单栏图标，或两者都有 |
| 屏幕显示设置 | 空 | 按显示器保存显示开关和样式（JSON，可选跟随全局 / 顶部小岛 / 左侧边栏 / 右侧边栏）；在 ⚙ → 屏幕里修改，清空恢复默认 |
| 声音 | 开 | |
| 系统通知兜底 | 开 | 小岛无法显示时改用系统通知 |
| 完成提醒的最短时长（秒） | 20 | 更短的任务完成时不提醒 |
| 全局快捷键 ⌃⌥⇧U | 开 | 跳到下一条需要你处理的事 |
| 录屏和截图时隐藏 | 开 | 尽力而为；某块屏幕上看不到小岛时关掉它，见下文 |
| 显示 Orca 的待你决定 | 开 | 通过 `orca` 命令行读取 bot 问题、插件授权、失败的自动化、编排关卡 |
| 命令行工具 orca 的路径 | 空 | 留空时依次使用 `ORCA_CLI_COMMAND` 和各系统默认路径（macOS 为 Orca.app 自带，Windows 为 Orca 安装目录下的 orca.exe，其他系统为 `orca-ide`） |
| 记录事件 | 关 | 把原始的 agent 和工作区事件存入插件存储，用于报告问题 |
| 点击条目直接跳转 | **开** | 打开时点击条目立即跳到 Orca（「需要你」的行仍先打开详情）；关闭时先打开详情，再点「去 Orca」确认 |
| 空闲时也显示小岛 | **关** | 开启后没有任务时保留一个只带齿轮的小胶囊；关闭时完全隐藏 |
| 允许在 Island 中直接回答 | **关** | 开启时还需要在小岛的 ⚙ 里确认 |

## 外接屏幕上看不到小岛

有些屏幕的画面是先捕获 Mac 的屏幕、再把画面转过去显示的，例如 BetterDisplay 的虚拟屏、DisplayLink 扩展坞和转接器、随航（Sidecar）。打开「录屏和截图时隐藏」时，小岛不会出现在这种捕获里，所以这些屏幕上看不到它。

解决办法：关闭「录屏和截图时隐藏」。这些屏幕上会重新显示小岛，但截图和录屏也会拍到它。

## 隐私

所有数据都留在你的 Mac 上：
- 不联网，不做任何统计；
- 不截屏；
- 不存储、不记录终端内容。

插件读取和存储的内容详见 [SECURITY.md](SECURITY.md)。

## 参与开发

见 [CONTRIBUTING.md](CONTRIBUTING.md)、[docs/architecture.md](docs/architecture.md) 和 [路线图](docs/roadmap.md)。可以从标记为 [good first issue](https://github.com/houpe/orca-island/labels/good%20first%20issue) 的 issue 开始。

## 许可证

[MIT](LICENSE)

---

## English

**See which agents need you, at a glance.** A notch-style island for [Orca](https://orca.dev) on macOS. It tells you which agents are waiting on you and which finished or failed, and takes you straight to them.

Windows and Linux are supported for basic use: status bar summaries, system notifications, jumps and session renaming. The native island UI is macOS-only for now.

Community plugin, not made or endorsed by the Orca team.

> **A fork of [Leo-Ni88/orca-island](https://github.com/Leo-Ni88/orca-island) (MIT).** The plugin id follows the publisher and is now `houpe.agent-island` (different from upstream's, so both can be installed side by side) and the feature set is kept, with a tighter and quieter island, renaming sessions from the settings panel, a direct-jump switch and a few sync fixes. See [What this fork changes](#what-this-fork-changes); the full how-to with pictures is in [中文说明](#readme).

[中文说明](#readme)

![Island for Orca: a prompt that needs you, the list, and the prompt opened in the island](media/cover.png)

![Peek, open the list, open a prompt, answer it, and the agent goes back to work](media/gifs/answer.gif)

> The island's interface is in Chinese for now. The cover and these docs are language-neutral or bilingual. English UI is on the [roadmap](docs/roadmap.md).

### Features

#### Needs you, at a glance

When Claude Code (or another agent) stops at a permission prompt, the island at the top of the screen turns amber and peeks the question.

Finished and failed turns show too, each with a short sound that you can turn off. Running agents only update the counts. Nothing opens by itself, and peeks close on their own.

![A prompt that needs you peeks from the top of the screen](media/screenshots/peek.png)

#### Everything in one list

Click the island to open the list. It holds every agent, grouped by project or by bot (the project tab lists terminal sessions only; a bot, its questions and the sessions it dispatched live in the bot tab); the 已完成 tab lists the sessions that finished in the last day, newest first:
- terminal sessions,
- Orca bot questions waiting for your decision,
- plugin approvals,
- failed automations,
- orchestration gates.

Each row leads with its state (a spinning arc while running), then the title and a subtitle that already says where it comes from. Hovering the island only makes it grow and glow; it does not open the list.

| By project | By bot |
|---|---|
| ![](media/screenshots/list-project.png) | ![](media/screenshots/list-bot.png) |

![Hover: the island grows and glows; in the list, the row under the pointer lights up and shows ↗](media/gifs/hover.gif)

#### Open a row, or jump straight there

- **Click a row** to jump straight to it in Orca (the 点击条目直接跳转 setting, on by default). Turn that setting off to open the row in the island first and see the question, its options and where it comes from.
- **Rename a session in place:** open the ⚙ settings panel; every session is listed under "重命名会话". Click one to edit its title, press Return to save, Esc cancels. It renames the tab in Orca itself.
- **Jump to it in Orca:**
  - click **↗** on the row, the button in the opened row, or a peek;
  - or press **⌃⌥⇧U** anywhere for the next row that needs you.

  Terminal rows take you to that terminal. A bot's "needs you" item opens that item in Orca (Orca 1.4.293 or newer). For a bot chat, Orca can't yet open one chat tab, so the island names the chat to switch to.

| A terminal prompt | A bot item with two questions | Where to look |
|---|---|---|
| ![](media/screenshots/detail-prompt.png) | ![](media/screenshots/detail-bot.png) | ![](media/readme/hint.png) |

#### Known limitations

These come from Orca, not the island. They go away once Orca adds the APIs: see [Needs Orca](docs/roadmap.md#needs-orca).

- **Bot items open directly only on Orca 1.4.293 or newer.**
  - Older Orca opens the bot but not the item, and ignores the item number in the link.
- **Bot items are answered in Orca, not in the island.** Orca doesn't yet let a plugin answer them: [stablyai/orca#48010](https://github.com/stablyai/orca/issues/48010).
- **A bot chat's tab isn't switched for you.**
  - Orca keeps whichever right-sidebar tab was open last (主页, 聊天, or a plugin panel). Plugins can't choose it.
  - The island tells you which chat to switch to.

#### Answer from the island (opt-in)

Answering is off by default. To use it, turn it on in ⚙ and confirm. You can then pick an option or type a reply to a Claude Code prompt without leaving what you are doing.

Before it types anything, the plugin checks that the prompt on screen is still the one you saw. Bot questions are answered in Orca.

![The island's ⚙ panel: alerts, display, list and answering, data, and session renaming](docs/screenshots/settings.png)

#### Keep the list tidy

- **× on a finished row** removes it. It comes back only if that agent does something new.
- **× on a row that needs you** hides it for 30 minutes. It returns sooner if the question changes.
- **清空已完成 (N)** (clear finished) clears every finished row in one click.
- Each of these offers **撤销** (undo) for a few seconds.

![Three agents finish; then 清空已完成 clears them](media/gifs/finishing.gif)

#### Off switch

Turn the island off for an hour, until 8 tomorrow morning, or until you turn it back on. You can do this from:
- **⏻** in the list,
- the menu-bar icon,
- the **pause** button in Orca's status bar (off for 1 hour).

While it is off there is no island, sound, notification or hotkey, and terminals are neither read nor typed into. It keeps track in the background, though.

When it is off, Orca's status bar reads 「Island 已关闭」. Press that, or use the 「启用 Island」 setting, to turn it back on. When it comes back you get one quiet summary of what changed meanwhile (for example 「关闭的 25 分钟里：2 个问题在等你回答…」).

![⏻ in the list: off for 1 hour, until 8 tomorrow, or until turned on](media/readme/power.png)

#### Stays out of the way

- Silent while the screen is locked. When you come back, one short summary says what changed while you were away (「你离开的 1 小时 10 分钟里：…」), and clicking it opens the list at those rows.
- On a MacBook with a notch it grows out of the notch. On other screens it is a small pill at the top center. It can also live in the menu bar.
- Each display can be set separately: top island, a vertical capsule on the left or right edge, or hidden. New displays show and inherit the global setting by default.
- Hidden from screenshots and screen recordings by default (best effort).

![What changed while you were away, as one short summary](media/readme/away.png)

### What this fork changes

| Before (upstream) | Now |
|---|---|
| ![](docs/screenshots/pill-before.png) | ![](docs/screenshots/pill.png) |

The black gap in the middle of the pill is the notch. The picture on the right shows the outline while the pointer is on the island; at rest the outline is a hairline you can barely see.

Against upstream (`0f4bf02`) this fork changes 14 text files and 18 images, about +1580 / −320 lines; roughly 690 of them are in the island itself (`helper/island.swift`). Full list below.

**Collapsed pill**

- **Width follows its content.** On a notch screen it used to be a fixed "notch + 220 pt" (about 399 pt); now it is two slim wings of at least 46 pt each, about 271 pt in practice. On a normal screen the fixed 320 pt became 120–300 pt, with a long title truncated.
- **The bright outline is gone.** At rest the stroke went from 1.5 pt at 90 % to 0.75 pt at 16 %; the state colour and glow appear on hover. Only "needs you" keeps a faint warm glow at rest.
- **Content is centred in each wing.** The count and the age used to sit at the far edges; now icon and count sit in the left wing, age in the right.
- **Count and age changed level.** The count is white (it used to take the state colour), the age is at 50 % opacity, "needs you" reads 等待 x, other running tasks show a small spinner with their count, and the away badge is an orange capsule.
- **State icons are SF Symbols.** The text glyphs `◌ ! ✗ ✓ ⊘` were replaced by filled circle symbols.

**Running indicator**

- **Running means spinning.** The static grey ring became a rotating arc (faint track plus a bright arc, 1.2 s a turn) in the collapsed pill, list rows, detail header and peek; it holds still when Reduce Motion is on.
- **Orca's own yellow.** Working is `#FCBD00` instead of grey.
- **Group counts in the list header stay static**; only rows and the pill spin.

**Expanded list**

- **Larger, colour-coded project names.** 11.5 pt → 13 pt bold, with one of eight colours chosen from the project name so a project always gets the same colour; the non-notch pill and peek follow.
- **Orca's own project icons.** The icon set in Orca is used (image or emoji, emoji no longer clipped); the folder glyph is only a fallback.
- **Branch name after the project name.** With one worktree the branch sits on the project line; several worktrees keep their own sub-heading, now larger, brighter and further indented (10.5 pt / 50 % → 11.5 pt / 78 %).
- **The redundant terminal glyph is gone**; the source is already in the subtitle.
- **One baseline per row.** Glyph, title, status and actions align to the first line; status is split into a state label in the state colour plus a dim monospaced age, both at 12 pt, in fixed columns so every row's label and age start at the same x; the row spinner is 11 pt.
- **Expanded panels have four rounded corners**; only the collapsed pill, fused to the screen edge, keeps a flat top.

**New**

- **Rename a session from the list.** The ⚙ panel lists every session under "重命名会话"; click one to turn its title into a field, Enter saves, Esc cancels, and so does closing the island. It renames Orca's own terminal tab, so the tab, sidebar and history change with it.
- **"点击条目直接跳转" switch (on by default).** On: a click jumps straight to Orca. Off: the detail opens first, then "去 Orca". Available in the island's ⚙ panel and in Orca's plugin settings.
- **Per-screen display and left/right sidebar capsules.** In ⚙ → 屏幕, set visibility and style for each display (inherit / top island / left sidebar / right sidebar). A sidebar is a vertical capsule centered on its screen edge that opens a panel inward and uses more of the screen height when expanded. Long titles wrap onto a second line instead of ending in an ellipsis. New displays are visible and inherit the global setting; if every display is hidden, run 「Island: Reset screen display settings」 to restore them.
- **"空闲时也显示小岛" switch (off by default).** On: with nothing to report a small pill with only a gear stays on screen, and clicking it opens the settings. Off: the island hides completely, as before.
- **A 已完成 tab.** Next to 项目 and Bot at the top of the list: every session that finished in the last day (done, failed, interrupted), newest first, including the ones you already read and that left the list. Click a row or ↗ to jump to Orca, × removes it, and the bottom 清空已完成 empties the tab; entries older than a day drop out, 50 at most.
- **The settings live in the island.** The ⚙ panel now changes them itself: alert level, sounds, system notifications, the minimum work time for a finished alert, where the island shows, the idle pill, hide from capture, the global shortcut, direct jump, answering, Orca's needs-you items and event recording. Only the master switch (启用 Island) and the helper kind (Island 程序) stay in Orca's plugin settings.
- **Opening the island re-reads Orca's projects**, so an icon, name or worktree changed in Orca shows up at once.

**Fixes**

- **A running task could vanish from the island.** Reconciliation only matched session ids, so rows seeded from `orca worktree ps` (which carry a terminal id) were dropped, and a failed lookup dropped every running row of the workspace. Now a row is kept when its session id, terminal id or pane matches, a failed lookup keeps everything, and a pane `worktree ps` still lists as running is never dropped.
- **A wrongly removed or never seen task did not come back.** Every directory read (every 60 s, and on opening the island) now re-seeds, so it returns within a minute; a silent running row is checked with Orca after 3 minutes instead of 20.
- **Rows of the 已完成 tab jumped to the wrong place, or nowhere.** The history kept only titles, so once a session left the list nothing could tell where it ran. Every entry now keeps its terminal, session and workspace; rows that `worktree ps` lists without a terminal handle get one from `orca terminal list` by pane; and when a session's terminal has closed, the jump no longer guesses "the only terminal in the workspace" but opens the workspace. The age column is wider too, so `23h59m` no longer shows as `23h5…`.
- **Terminal agents that were already running were missed** (no `mainAgent`), which showed "2 running" while 3 were running.
- **A read "done" row outranked running rows**, so the pill could show "0" with an unrelated age; ranking and counting now put active and unread rows first.
- **Closing the island mid-rename left that row as an empty field** next time; closing, going back or opening a detail now ends the rename.
- **The list's cards sat off-centre and the panel's top rim was cut in half.** The row indent used to be applied outside the card (26 pt left, 8 pt right); it now sits inside, so the card is 8 pt from both panel edges. The expanded panel's stroke moved down 1 pt so the top rim is as whole as the other three, and the 已完成 tab's empty message is centred.
- **Emoji project icons never updated** (only image icons were read).
- **A project icon changed in Orca did not refresh** until the island reopened.
- **Dropdown options in the settings panel could not be clicked.** The open list floated above the next card and was swallowed by it, so lower choices such as 右侧边栏 did nothing when clicked. Options now expand inline under their row and push the content below down.
- **A row stayed on 等待 after its prompt was answered, and the pill's 等待 N counted it.** An Orca chat resumes the same turn once the prompt is answered, and that `working` frame carries the turn's original start time (older than the prompt); it was dropped as a stale replay, so the row stuck until the next turn. A `working` frame that ends a needs-you is no longer dropped. Also: with rows waiting, the Windows pill now shows the oldest wait (like its rows and the macOS pill) instead of an unrelated running task's age.

**Tests and docs**

- Automated tests grew from 173 to 195: seeding a terminal agent without `mainAgent`, a read finished row not outranking working rows, the direct-jump switch, renaming from the settings panel, no half-renamed row after closing the island, a working indicator that really rotates, the idle pill switch, a running row kept by its terminal id, a removed row that is re-seeded, equal optical size of ⏻ and ⚙, settings written from the island with bad values refused, a finished row that still lands on its terminal after its session left, a closed terminal that is never guessed, and the Windows/Linux CLI path, data folder, environment, link opener and safe `.cmd` launcher.
- README is Chinese first with English after it; the pill, list, row-action and settings screenshots show the new UI, while the cover, GIFs and peek/detail screenshots are still the upstream ones; The multi-display and sidebar work adds 3 tests (198/198 with `orca plugin test .`); version 1.1.2.

![The list](docs/screenshots/list.png)

![Row actions: ↗ jumps to Orca](docs/screenshots/row-actions.png)

### Install

Requirements:
- Orca 1.4.259 or newer
- for the island: macOS 14 or newer, and the Xcode command-line tools (`xcode-select --install`). Without the tools a simpler island (the pill only) is used.

The plugin also installs on Windows and Linux, with fewer features: see [Platform support](#platform-support).

Install Island for Orca from the Orca plugin directory, or from the command line:

```sh
orca plugin install houpe/orca-island
```

Or clone and install the local folder:

```sh
git clone https://github.com/houpe/orca-island.git
cd orca-island
orca plugin install .
```

Orca shows the access the plugin asks for (see [SECURITY.md](SECURITY.md)) and asks you to approve it.

On first start the plugin compiles its small Swift helper on your Mac. This takes about 10 seconds, and progress shows in Orca's status bar. The result is cached in `~/Library/Caches/orca-island/`. Nothing prebuilt is downloaded.

#### Platform support

**macOS 14+: everything.** The island (from the notch, or a pill at the top), the list, peeks, answering and the hotkey. Building the helper needs the Xcode command-line tools; without them you get the pill only (JXA).

**Windows: the island is the WPF build (drawn by PowerShell, `helper/island.wpf.ps1`).** Pill, list (project / bot / finished), the ⚙ settings panel (alert level, sounds, system notifications, minimum work time, idle pill, data switches, session renaming), jump on click, dismiss, snooze and ⏻ are all there; clicking the island never takes keyboard focus, except for the seconds you type in the rename box. Not there: peeks, the detail view, typed answers, per-screen sidebar styles, the global hotkey and hide-from-capture.

**Linux: no island.** The plugin installs and runs, but you only get:
- the summary in Orca's status bar;
- system notifications for "needs you" and failures (and finished turns, unless 提醒强度 is 安静);
- the on/off button in the status bar.

Linux has not been tested on a real machine yet, but the code now handles it by platform:
- Default `orca` CLI: Orca.app's bundled CLI on macOS, `%LOCALAPPDATA%\Programs\Orca\resources\bin\orca.exe` on Windows, and `orca-ide` on Linux. `ORCA_CLI_COMMAND` or 命令行工具 orca 的路径 (orcaCli) in [Settings](#settings) overrides it.
- The data folder is resolved per platform (`ORCA_USER_DATA_PATH` wins), so new bot items are noticed there too; set that variable if the default differs from Orca's actual folder.
- Bot links open with `open` on macOS, `xdg-open` on Linux and `cmd.exe`'s `start` on Windows.
- A `.cmd` or `.bat` CLI path launches through `cmd.exe` and refuses arguments it cannot quote safely.

The [known limitations](#known-limitations) apply on every system. Reports and PRs from Windows and Linux are welcome.

### Settings

Most of the settings below can be changed from the island's ⚙ panel; all of them are in Orca's plugin settings, under Island for Orca:

| Setting | Default | |
|---|---|---|
| 启用 Island (enabled) | on | The off switch; also turns it back on |
| Island 程序 (helper) | Swift | Swift, JXA (pill only), or off (status bar and notifications only) |
| 提醒强度 (alert level) | 标准 | 安静: only needs-you and failures. 全部: also short turns |
| 显示位置 (where) | 自动 | Notch or pill, menu-bar icon only, or both |
| 屏幕显示设置 (screens) | empty | Per-display visibility and style as JSON (inherit / top / left or right sidebar); edit in ⚙ → 屏幕, clear to reset |
| 声音 (sounds) | on | |
| 系统通知兜底 (fallback notifications) | on | System notifications when the island cannot be shown |
| 完成提醒的最短时长 (min. turn length) | 20 s | Shorter turns finish silently |
| 全局快捷键 ⌃⌥⇧U (hotkey) | on | Jump to the next row that needs you |
| 录屏和截图时隐藏 (hide from capture) | on | Best effort. Turn off if the island is missing on a screen; see below |
| 显示 Orca 的待你决定 (Orca decisions) | on | Bot questions, plugin approvals, failed automations, gates (via the `orca` CLI) |
| 命令行工具 orca 的路径 (orcaCli) | empty | Path to the `orca` CLI; empty uses `ORCA_CLI_COMMAND`, then the platform default (Orca.app on macOS, `orca.exe` in the Orca install on Windows, `orca-ide` elsewhere) |
| 记录事件 (record) | off | Stores raw agent and workspace events in plugin storage, for bug reports |
| 点击条目直接跳转 (direct jump) | **on** | A row click jumps to Orca at once (a row that needs you still opens in the island); off opens the row first, then 「去 Orca」 |
| 空闲时也显示小岛 (idle pill) | **off** | With nothing to report a small gear-only pill stays on screen; off hides the island completely |
| 允许在 Island 中直接回答 (answering) | **off** | Also needs your confirmation in the island's ⚙ |

#### Island missing on an external screen

Some screens are drawn by capturing the Mac's screen and sending the picture on: BetterDisplay virtual screens, DisplayLink docks and adapters, and Sidecar, for example. With 录屏和截图时隐藏 (hide from capture) on, the island is left out of that capture, so it doesn't show on those screens.

To fix it, turn off 录屏和截图时隐藏. The island then shows on those screens again, but screenshots and screen recordings can also see it.

### Privacy

Everything stays on your Mac:
- no network requests and no analytics;
- no screen capture;
- terminal text is never stored or logged.

[SECURITY.md](SECURITY.md) lists exactly what the plugin reads and stores.

### Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md), [docs/architecture.md](docs/architecture.md) and the [roadmap](docs/roadmap.md). Issues labelled [good first issue](https://github.com/houpe/orca-island/labels/good%20first%20issue) are a good place to start.

### License

[MIT](LICENSE)
