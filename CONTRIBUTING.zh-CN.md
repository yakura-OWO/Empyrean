# 参与 Empyrean 苍穹

[English](CONTRIBUTING.md) | 简体中文 | [繁體中文](CONTRIBUTING.zh-TW.md)

欢迎反馈问题、提出功能建议、协助翻译或参与开发。

Issue 及 Pull Request 皆可使用中文或英文。

## 反馈问题

反馈前，请先确认以下两点。

- 使用最新版本的 Empyrean 仍会出现相同问题。
- 关闭光影后，问题会消失。

请至 [Issues](https://github.com/yakura-OWO/Empyrean/issues) 新建 Issue，并提供以下信息，以便重现及排查问题。

| 项目 | 内容 |
|---|---|
| 游戏环境 | Minecraft、Iris 及 Empyrean 的版本 |
| 图形 API | OpenGL 或 Vulkan |
| 硬件信息 | 显卡型号及驱动程序版本 |
| 模组与材质包 | 使用的材质包及其他可能影响渲染的模组，例如 Distant Horizons、Super Resolution |
| 光影设置 | 使用的画质预设及自行调整过的选项 |
| 重现步骤 | 如何触发该问题 |
| 问题描述 | 实际结果及预期结果，若有截图或视频可一并附上 |

若光影加载失败，请一并附上 `.minecraft/logs/latest.log`。

> [!WARNING]
> 上传前请先检查日志内容，移除用户名、个人文件夹路径、服务器地址等私人信息。

## 功能建议

请至 [Issues](https://github.com/yakura-OWO/Empyrean/issues) 说明希望新增或调整的功能。

若涉及视觉效果，可附上参考图片或视频，方便理解预期效果。

若有意自行实现且改动范围较大，建议先新建 Issue 讨论实现方向，确认后再开始开发。

## 协助翻译

光影菜单的语言文件位于 `shaders/lang/`。

新增语言时，请按照以下方式操作。

1. 复制 `en_us.lang`。
2. 按照 Minecraft 的语言代码重新命名，例如 `zh_cn.lang`。
3. 翻译各项 `=` 右侧的文字，保留左侧的识别名称。

目前光影菜单支持繁体中文及英文，尚未提供简体中文。

## 参与开发

1. Fork 本项目，并从 `main` 新建分支。
2. 完成功能实现或问题修复。
3. 运行下方的编译检查及测试。
4. 提交 Pull Request，说明修改内容、原因及测试结果。

若涉及视觉效果的调整，请附上修改前后的对比图。

每个 Pull Request 请尽量只包含一项功能或问题修复，避免将无关的改动合并提交。

### 项目结构

| 路径 | 用途 |
|---|---|
| `shaders/program/` | 各项着色器程序 |
| `shaders/lib/` | 共用函数及相关库 |
| `shaders/lib/settings.glsl` | 光影选项定义 |
| `shaders/shaders.properties` | 菜单配置、画质预设及缓冲区设置 |
| `shaders/lang/` | 语言文件 |
| `tools/` | 文件生成工具、离线预览器及打包工具 |

### 自动生成的文件

以下文件由 Python 脚本自动生成，请勿直接修改。

若需调整相关内容，请修改对应的脚本并重新运行，避免后续重新生成文件时覆盖修改内容。

| 文件或目录 | 对应脚本 |
|---|---|
| `shaders/world0/` | `tools/generate.py` |
| `shaders/world-1/` | `tools/generate.py` |
| `shaders/world1/` | `tools/generate.py` |
| `shaders/tex/` | `tools/generate.py` |
| `shaders/block.properties` | `tools/ids.py` |
| `shaders/item.properties` | `tools/ids.py` |
| `shaders/particle.properties` | `tools/ids.py` |

### 新增光影选项

新增光影选项时，请同步完成以下修改。

- 在 `shaders/lib/settings.glsl` 中定义选项。
- 在 `shaders/shaders.properties` 中将选项加入对应的菜单页面。
- 在 `shaders/lang/` 下的所有语言文件中补上对应文字。

### 开发需求

- Python 3
- NumPy
- Pillow

离线预览器目前仅支持 Windows。

### 编译与测试

```bash
# 检查所有着色器是否能正常编译
python tools/preview/render.py --check

# 逐项切换光影选项并进行编译测试
python tools/preview/render.py --matrix

# 离线渲染正午及夜晚场景
python tools/preview/render.py noon night
```

渲染结果位于 `build/preview/`。

提交前请确认所有着色器皆可正常编译。若有新增或修改光影选项，请一并运行 `--matrix` 检查。

请在游戏内进行实际测试，并于 Pull Request 中提供以下信息。

- Minecraft 版本
- Iris 版本
- 显卡型号
- 测试结果

若受限于硬件或开发环境而无法完成部分测试，请在 Pull Request 中注明未测试的项目及原因。

### 提交信息

Commit 信息请使用英文，并遵循 [Conventional Commits](https://www.conventionalcommits.org/) 格式。

示例：

```text
fix(shaders): prevent rain and snow from accumulating under glass roofs
```

## 贡献规范

### 第三方内容

请勿提交未获授权的代码、贴图或其他素材，包含来自其他光影包、材质包、模组及 Minecraft 本身的内容。

若使用许可条款兼容的第三方内容，请在 Pull Request 中注明来源，并将相关许可信息加入 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

### 性能

若新增的功能会大幅影响游戏性能，请提供可关闭该功能的选项。

大幅降低 FPS 且无法由用户自行关闭的功能，将不予合并。

### AI 工具

本项目允许使用 AI 工具参与开发。

若使用 AI 生成或修改代码，请在 Pull Request 中注明，并自行检查提交的内容，确保能够说明其用途及运作方式。

## 许可协议

提交贡献即表示你同意将所提交的内容按本项目的 [CC BY-NC 4.0](LICENSE) 许可条款发布。

你仍保有自己作品的著作权。
