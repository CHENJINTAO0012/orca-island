# Island for Orca

**See which agents need you, at a glance.** A notch-style island for [Orca](https://orca.dev) on macOS. It tells you which agents are waiting on you and which finished or failed, and takes you straight to them.

Community plugin, not made or endorsed by the Orca team.

[中文说明](#中文说明)

![Island for Orca: a prompt that needs you, the list, and the prompt opened in the island](media/cover.png)

![Peek, open the list, open a prompt, answer it, and the agent goes back to work](media/gifs/answer.gif)

> The island's interface is in Chinese for now. The cover and these docs are language-neutral or bilingual. English UI is on the [roadmap](docs/roadmap.md).

## Features

### Needs you, at a glance

When Claude Code (or another agent) stops at a permission prompt, the island at the top of the screen turns amber and peeks the question.

Finished and failed turns show too, each with a short sound that you can turn off. Running agents only update the counts. Nothing opens by itself, and peeks close on their own.

![A prompt that needs you peeks from the top of the screen](media/screenshots/peek.png)

### Everything in one list

Click the island to open the list. It holds every agent, grouped by project or by bot:
- terminal sessions,
- Orca bot questions waiting for your decision,
- plugin approvals,
- failed automations,
- orchestration gates.

A small glyph shows what each row is: a terminal, a bot, or Orca itself. Hovering the island only makes it grow and glow; it does not open the list.

| By project | By bot |
|---|---|
| ![](media/screenshots/list-project.png) | ![](media/screenshots/list-bot.png) |

![Hover: the island grows and glows; in the list, the row under the pointer lights up and shows ↗](media/gifs/hover.gif)

### Open a row, or jump straight there

- **Click a row** to open it in the island: you see the question, its options and where it comes from.
- **Jump to it in Orca:**
  - click **↗** on the row, the button in the opened row, or a peek;
  - or press **⌃⌥⇧U** anywhere for the next row that needs you.

  Terminal rows take you to that terminal. A bot's "needs you" item opens that item in Orca (Orca 1.4.293 or newer). For a bot chat, Orca can't yet open one chat tab, so the island names the chat to switch to.

| A terminal prompt | A bot item with two questions | Where to look |
|---|---|---|
| ![](media/screenshots/detail-prompt.png) | ![](media/screenshots/detail-bot.png) | ![](media/readme/hint.png) |

### Known limitations

These come from Orca, not the island. They go away once Orca adds the APIs: see [Needs Orca](docs/roadmap.md#needs-orca).

- **Bot items open directly only on Orca 1.4.293 or newer.**
  - Older Orca opens the bot but not the item, and ignores the item number in the link.
- **Bot items are answered in Orca, not in the island.** Orca doesn't yet let a plugin answer them: [stablyai/orca#48010](https://github.com/stablyai/orca/issues/48010).
- **A bot chat's tab isn't switched for you.**
  - Orca keeps whichever right-sidebar tab was open last (主页, 聊天, or a plugin panel). Plugins can't choose it.
  - The island tells you which chat to switch to.

### Answer from the island (opt-in)

Answering is off by default. To use it, turn it on in ⚙ and confirm. You can then pick an option or type a reply to a Claude Code prompt without leaving what you are doing.

Before it types anything, the plugin checks that the prompt on screen is still the one you saw. Bot questions are answered in Orca.

![Settings: answering is off until you turn it on and confirm](media/screenshots/settings.png)

### Keep the list tidy

- **× on a finished row** removes it. It comes back only if that agent does something new.
- **× on a row that needs you** hides it for 30 minutes. It returns sooner if the question changes.
- **清空已完成 (N)** (clear finished) clears every finished row in one click.
- Each of these offers **撤销** (undo) for a few seconds.

![Three agents finish; then 清空已完成 clears them](media/gifs/finishing.gif)

### Off switch

Turn the island off for an hour, until 8 tomorrow morning, or until you turn it back on. You can do this from:
- **⏻** in the list,
- the menu-bar icon,
- the **pause** button in Orca's status bar (off for 1 hour).

While it is off there is no island, sound, notification or hotkey, and terminals are neither read nor typed into. It keeps track in the background, though.

When it is off, Orca's status bar reads 「Island 已关闭」. Press that, or use the 「启用 Island」 setting, to turn it back on. When it comes back you get one quiet summary of what changed meanwhile (for example 「关闭的 25 分钟里：2 个问题在等你回答…」).

![⏻ in the list: off for 1 hour, until 8 tomorrow, or until turned on](media/readme/power.png)

### Stays out of the way

- Silent while the screen is locked. When you come back, one short summary says what changed while you were away (「你离开的 1 小时 10 分钟里：…」), and clicking it opens the list at those rows.
- On a MacBook with a notch it grows out of the notch. On other screens it is a small pill at the top center. It can also live in the menu bar.
- Hidden from screenshots and screen recordings by default (best effort).

![What changed while you were away, as one short summary](media/readme/away.png)

## Install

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

### Platform support

**macOS 14+: everything.** The island (from the notch, or a pill at the top), the list, peeks, answering and the hotkey. Building the helper needs the Xcode command-line tools; without them you get the pill only (JXA).

**Windows and Linux: no island.** The plugin installs and runs, but you only get:
- the summary in Orca's status bar;
- system notifications for "needs you" and failures (and finished turns, unless 提醒强度 is 安静);
- the on/off button in the status bar.

Windows and Linux are untested. What we know from the code:
- The default path to the `orca` CLI is the macOS one. Elsewhere, Orca's `ORCA_CLI_COMMAND` is used if it is set; otherwise set 命令行工具 orca 的路径 (orcaCli) in [Settings](#settings), or bot items and other Orca events won't show.
- New bot items are noticed right away only in Orca's macOS data folder (or `ORCA_USER_DATA_PATH`, if set). Elsewhere they appear with the 60-second refresh.
- Jumping to a bot opens an `orca://` link with `xdg-open` on Linux. Windows isn't handled, so bot jumps may do nothing there.

The [known limitations](#known-limitations) apply on every system. Reports and PRs from Windows and Linux are welcome.

## Settings

In Orca's plugin settings, under Island for Orca:

| Setting | Default | |
|---|---|---|
| 启用 Island (enabled) | on | The off switch; also turns it back on |
| Island 程序 (helper) | Swift | Swift, JXA (pill only), or off (status bar and notifications only) |
| 提醒强度 (alert level) | 标准 | 安静: only needs-you and failures. 全部: also short turns |
| 显示位置 (where) | 自动 | Notch or pill, menu-bar icon only, or both |
| 声音 (sounds) | on | |
| 系统通知兜底 (fallback notifications) | on | System notifications when the island cannot be shown |
| 完成提醒的最短时长 (min. turn length) | 20 s | Shorter turns finish silently |
| 全局快捷键 ⌃⌥⇧U (hotkey) | on | Jump to the next row that needs you |
| 录屏和截图时隐藏 (hide from capture) | on | Best effort. Turn off if the island is missing on a screen; see below |
| 显示 Orca 的待你决定 (Orca decisions) | on | Bot questions, plugin approvals, failed automations, gates (via the `orca` CLI) |
| 命令行工具 orca 的路径 (orcaCli) | empty | Path to the `orca` CLI; empty uses the one inside Orca.app |
| 记录事件 (record) | off | Stores raw agent and workspace events in plugin storage, for bug reports |
| 允许在 Island 中直接回答 (answering) | **off** | Also needs your confirmation in the island's ⚙ |

### Island missing on an external screen

Some screens are drawn by capturing the Mac's screen and sending the picture on: BetterDisplay virtual screens, DisplayLink docks and adapters, and Sidecar, for example. With 录屏和截图时隐藏 (hide from capture) on, the island is left out of that capture, so it doesn't show on those screens.

To fix it, turn off 录屏和截图时隐藏. The island then shows on those screens again, but screenshots and screen recordings can also see it.

## Privacy

Everything stays on your Mac:
- no network requests and no analytics;
- no screen capture;
- terminal text is never stored or logged.

[SECURITY.md](SECURITY.md) lists exactly what the plugin reads and stores.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md), [docs/architecture.md](docs/architecture.md) and the [roadmap](docs/roadmap.md). Issues labelled [good first issue](https://github.com/houpe/orca-island/labels/good%20first%20issue) are a good place to start.

## License

[MIT](LICENSE)

---

## 中文说明

Island for Orca 是 [Orca](https://orca.dev) 的 macOS 插件。它在屏幕顶部显示一个刘海式的小岛：哪个 agent 在等你、哪个完成了、哪个失败了，一眼就能看到，并且能直接跳过去。

社区插件，不是 Orca 团队制作，也未经其认可。界面目前只有中文；封面图与语言无关。

### 功能

- **等你的事一眼可见**
  - Claude Code（或其他 agent）停在权限确认时，小岛变成琥珀色，并弹出问题预览。
  - 完成和失败也会提示，并播放简短的提示音（可关闭）。
  - 运行中的 agent 只更新计数。列表不会自己打开，预览会自动收起。
- **所有事情一个列表**
  - 点击小岛打开列表，可按项目或按 Bot 分组。
  - 列表包括：终端会话、等你决定的 Orca bot 问题、插件授权、失败的自动化，以及编排关卡。
  - 每行前有小图标，标明是终端、Bot 还是 Orca 自己的事项。
  - 悬停只会让小岛变大、发光，不会打开列表。
- **打开一行，或直接跳过去**
  - 点一行，在小岛里查看问题、选项和来源。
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
  - 默认在截图和录屏中隐藏（尽力而为）。

### 安装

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

### 平台支持

**macOS 14+：全部功能。** 小岛（从刘海展开，或顶部的小药丸）、列表、预览、直接回答和快捷键。编译小程序需要 Xcode 命令行工具；没有时只有药丸（JXA）。

**Windows 和 Linux：没有小岛。** 插件能安装和运行，但只有：
- Orca 状态栏里的摘要；
- 「需要你」和失败时的系统通知（提醒强度不是「安静」时，完成也会通知）；
- 状态栏里的开关按钮。

Windows 和 Linux 尚未测试。从代码看：
- 默认的 `orca` 命令行路径是 macOS 的。其他系统上，如果 Orca 设置了 `ORCA_CLI_COMMAND` 就用它；否则请在[设置](#设置)里填写「命令行工具 orca 的路径」，不然 bot 事项和其他 Orca 事件不会显示。
- 只有 Orca 在 macOS 上的数据目录（或设置了 `ORCA_USER_DATA_PATH` 时）能立刻发现新的 bot 事项；其他系统上要等每 60 秒一次的刷新。
- 跳到 bot 时，Linux 上用 `xdg-open` 打开 `orca://` 链接；Windows 还没有处理，跳转可能没有反应。

[功能](#功能)里列出的「已知限制」在所有系统上都存在。欢迎在 Windows 和 Linux 上试用后反馈或提交 PR。

### 设置

在 Orca 的插件设置里找到 Island for Orca：

| 设置 | 默认 | 说明 |
|---|---|---|
| 启用 Island | 开 | 总开关，也可以用来重新打开 |
| Island 程序 | Swift | Swift、JXA（只有药丸）或关闭（只用状态栏和通知） |
| 提醒强度 | 标准 | 安静：只提醒需要你和失败；全部：短任务也提醒 |
| 显示位置 | 自动 | 刘海或药丸、仅菜单栏图标，或两者都有 |
| 声音 | 开 | |
| 系统通知兜底 | 开 | 小岛无法显示时改用系统通知 |
| 完成提醒的最短时长（秒） | 20 | 更短的任务完成时不提醒 |
| 全局快捷键 ⌃⌥⇧U | 开 | 跳到下一条需要你处理的事 |
| 录屏和截图时隐藏 | 开 | 尽力而为；某块屏幕上看不到小岛时关掉它，见下文 |
| 显示 Orca 的待你决定 | 开 | 通过 `orca` 命令行读取 bot 问题、插件授权、失败的自动化、编排关卡 |
| 命令行工具 orca 的路径 | 空 | 留空时使用 Orca.app 自带的 |
| 记录事件 | 关 | 把原始的 agent 和工作区事件存入插件存储，用于报告问题 |
| 点击条目直接跳转 | **开** | 打开时点击条目立即跳到 Orca；关闭时先打开详情，再点「去 Orca」确认 |
| 允许在 Island 中直接回答 | **关** | 开启时还需要在小岛的 ⚙ 里确认 |

#### 外接屏幕上看不到小岛

有些屏幕的画面是先捕获 Mac 的屏幕、再把画面转过去显示的，例如 BetterDisplay 的虚拟屏、DisplayLink 扩展坞和转接器、随航（Sidecar）。打开「录屏和截图时隐藏」时，小岛不会出现在这种捕获里，所以这些屏幕上看不到它。

解决办法：关闭「录屏和截图时隐藏」。这些屏幕上会重新显示小岛，但截图和录屏也会拍到它。

### 隐私

所有数据都留在你的 Mac 上：
- 不联网，不做任何统计；
- 不截屏；
- 不存储、不记录终端内容。

插件读取和存储的内容详见 [SECURITY.md](SECURITY.md)。

### 参与开发

见 [CONTRIBUTING.md](CONTRIBUTING.md)、[docs/architecture.md](docs/architecture.md) 和 [路线图](docs/roadmap.md)。可以从标记为 [good first issue](https://github.com/houpe/orca-island/labels/good%20first%20issue) 的 issue 开始。

### 许可证

[MIT](LICENSE)
