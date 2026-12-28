# Empyrean 苍穹

[English](README.md) | 简体中文 | [繁體中文](README.zh-TW.md)

从零编写的 Minecraft Java 版光影包（Iris 专用）。不需要材质包，就能让地面、方块、矿石和草地变得写实；装了材质包则沿用它的颜色。

![离线预览器算出的画面，非游戏内截图](docs/gallery.jpg)

<sub>图为离线预览器算出的画面，使用程序生成的贴图，不是游戏内截图。</sub>

## 需求

- Iris 1.7 或更高版本（不支持 OptiFine）。全部程序都用 Minecraft 26.4.1 的 Iris 1.12.5 转译器检查过，Vulkan 与 OpenGL 均可
- 支持 OpenGL 4.3 或 Vulkan 的显卡，Windows 或 Linux（macOS 只到 4.1，无法使用）
- 可搭配 Distant Horizons 显示远景地形（可选，建议原版渲染距离 10～16），Iris 有提供时会用上它的方块贴图；不支持 Voxy

## 安装

1. 从[最新版本](https://github.com/yakura-OWO/Empyrean/releases/latest)下载 `Empyrean.zip`，不用解压。
2. 放进 `.minecraft/shaderpacks`。
3. 在“视频设置 → 光影包”中选择。

更新时用新文件替换旧文件，文件名不要改，原来的设置就会保留。更新后第一次进游戏会比较久，因为显卡驱动要重新编译全部程序。

想自己打包的话，运行 `python tools/package.py`，文件会在 `build/`。

## 内容

### 草地与互动
- **立体草地**：草方块长出一根根的草叶，人和动物会站在草里
- **风梳草原**（默认关闭）：换成被风梳过的长草。每根都是会弯的细叶，阵风的方向、强弱和大小一直在变，草浪一路翻到地平线；走过去会把草往两旁压开
- **立体树叶**：树叶方块长出真正的枝叶、针叶和樱花，靠近时里面看得到树枝，近处每棵树的树冠都会收成圆形
- **会被推开**：玩家经过时花草会整株倾斜，几秒内弹回来；动物和船也会留下痕迹
- **走过的痕迹**：走过沙子、红沙、雪、沙砾、灵魂沙、泥巴和黏土会犁出一条浅沟，两侧隆起，过一阵子才消失
- **水面波纹**：走路、游泳会拖出 V 字形尾波，跳水溅起更大的波

![长出真正树叶的树、樱花、树冠里的枝叶、草原](docs/plants.jpg)

![风梳草原：白天、夕阳、近看阵风、秋天](docs/meadow.jpg)

### 四季
- 春夏秋冬跟着游戏日历走，默认每季 8 天，也可以固定在某一季
- **植物**：春天有小花和樱花瓣，夏夜有萤火虫，秋天叶子变色飘落，冬天剩下枯树
- **积雪**：冬天的自然地面、树和远景会积雪，下雨改成下雪。这只是画面效果，不会真的放雪方块，也不影响作物
- 丛林、热带草原和沙漠维持原样

![春天、夏夜、秋天与冬天](docs/seasons.jpg)

### 水
- 折射、反射、焦散、岸边浪花、水下光束
- 从水下往上看有波光、天空和云，出水时镜头上会有水流下来

![湖面、游泳的尾波、从水下往上看、瀑布](docs/water.jpg)

### 材质
- **写实材质**：石材、泥土、沙子、木头、砖、砂岩、混凝土、陶瓦、带釉陶瓦、大理石质感的石英、针织羊毛、海绵、蜜脾块等各有自己的纹理，楼梯、台阶和墙也适用
- **立体凹凸**：砖缝、木板缝、石头和树皮近看有深度
- **边缘交融**：相邻的地面会互相渗入，泥土、沙子和沙砾会散到旁边的岩石上，而且不会出现重复的图案
- **矿石**：矿物突出岩面并在暗处微微发光，宝石类半透明；材质包若给矿石加了彩色边框（例如红显、透视风格的包），边框会保留并做成凸起的一圈
- **矿石长晶体**：钻石矿石与绿宝石矿石，在贴图有矿的位置往外长出晶体
- **营火与滴水石锥**：营火改成互相倚靠的圆木、一圈石头和真正的火焰；滴水石锥变成圆形的石柱
- **Minecraft 26 的方块**：硫磺、朱砂和冰砖有自己的材质，冰柱和硫磺尖刺是圆的，冰晶长成透明的棱柱，脆冰看得到裂痕
- **做旧或抛光金属**：刷痕、氧化和铜绿会跨方块连续，也可以改成光滑如镜
- **金属、宝石、冰与玻璃**：反射周围方块，画面外也照得到；钻石、绿宝石、紫水晶和冰看得穿
- **盔甲与武器**：保留原贴图，加上反光
- **下雨**：地面会变湿、积水。屋顶下保持干燥，也不会积雪，玻璃屋顶也一样
- 支持 LabPBR 材质包

![木头、砖、大理石、带釉陶瓦、海绵、蜜脾块、岩石、针织羊毛、做旧金属与营火](docs/materials.jpg)

![水晶、矿石、镜面与彩色玻璃的投影](docs/minerals.jpg)

### 光照与天空
- 柔和阴影、彩色玻璃投影、植物透光、屏幕空间全局光照、会扩散的彩色方块光、能照亮大型室内的远处灯光（超过游戏的 15 格）
- 大气散射、体积云与卷云、月相、银河、极光、彩虹
- **烟花**：放大两倍以上，每种都对应现实的烟花：小型球状是带彩芯的菊花、大型球状是金色垂柳、星形是双层星、苦力怕状带金色瀑布、爆裂状会再次分裂，轨迹是长长的闪光尾巴，闪烁则是白色频闪

![极光、彩虹、月光与烟花](docs/sky.jpg)

### 下界、末地与传送门
- **下界**：龟裂的火山岩、随生物群系变色的体积雾，还有流动脉动的熔岩
- **末地**：布满陨石坑的浅色岩石，天上有引力透镜黑洞与星云
- **传送门看得到对面**：下界传送门、末地传送门与末地折跃门会显示对面世界的想象景色，有真实的景深；不是你实际的地形。也可以在选项里各自换回漩涡或星空
- **龙蛋**：层层相叠的黑色鳞片，缝隙透出像心跳般明灭的紫光，会照亮周围，并有碎光环绕上升

![下界、末地、两侧的传送门、末地传送门与龙蛋](docs/worlds.jpg)

### 镜头
- TAA、泛光、自动曝光、AgX / ACES / Filmic，可选景深与动态模糊

## 性能

设置菜单目前有英文与繁体中文，游戏语言是简体中文时会显示英文。画质预设分极速（Turbo）、低（Low）、中（Medium）、高（High）、极致（Ultra）、电影（Cinema）六档。极速保留“高”的所有效果，草较稀疏，并以一半的宽高计算画面。觉得卡的话，先调这几项：

| 设置 | 说明 |
|---|---|
| 镜头 → 内部分辨率<br>Camera → Internal Resolution | 以较小的尺寸计算，再用连续几帧画面拼回完整大小。任何场景都有效，细节会变软 |
| 草地与树叶 → 立体草地<br>Grass and Leaves → Lush Grass | 最吃性能。可以缩短显示距离、降低密度或关闭（“低”默认关闭，“中”用较低密度） |
| 草地与树叶 → 风梳草原<br>Grass and Leaves → Windswept Meadow | 默认关闭。每帧比默认的立体草地多约 0.5～1 毫秒，坡地上多约 2 毫秒；立体草地调到最高时两者差不多。觉得卡就先降低密度，再缩短显示距离 |
| 草地与树叶 → 立体树叶<br>Grass and Leaves → Lush Leaves | 贴近或钻进树里时较吃性能。可以缩短显示距离或关闭 |
| 表面材质 → 立体凹凸<br>Surfaces → Deep Relief | 贴近砖墙、石头时才有明显负担 |
| 太阳与阴影 → 生物阴影<br>Sun & Shadows → Entity Shadows | 生物多时很吃 CPU |

离线预览器在 RTX 4070、1440p 测得的 GPU 时间约为：一般白天 7.4 ms、夕阳湖面 7.6 ms、树前 9.8 ms、站在草原上 9.7 ms（默认选项）；草原换成风梳草原约 10.3 ms。这只算光影本身，不等于游戏 FPS。

### DLSS、FSR 与 XeSS

本光影支持 [Super Resolution](https://modrinth.com/mod/superresolution) 模组提供的 DLSS、FSR 与 XeSS。在该模组的设置里选其中一种，它就会取代本光影的 TAA 与“内部分辨率”，缩放比例也改在模组里设置。FSR 1、SGSR 与 Anime4K 已停用：它们只放大单张画面，会让本光影出现噪点。这部分目前只在离线预览器里用替代程序测试过，还没有在游戏里用真正的 DLSS、FSR 或 XeSS 测试。

## 开发

```
python tools/generate.py                        # 重新生成各维度入口文件与噪声贴图
python tools/ids.py                             # 重新生成 block、item、particle.properties
python tools/preview/render.py --check          # 编译全部程序
python tools/preview/render.py --matrix         # 每个选项都切换编译
python tools/preview/render.py noon night       # 离线渲染场景到 build/preview
python tools/package.py                         # 打包 zip
python tools/testmap.py                         # 生成游戏内测试地图
```

需要 Python 3、numpy、Pillow。预览器仅支持 Windows，使用程序生成的测试世界与贴图，不含游戏素材。

### 测试地图

`tools/testmap.py` 会生成 `build/EmpyreanTest.zip`，这是 Minecraft 26.4 的数据包，能在游戏里直接盖出测试地图：各种材质墙、楼梯台阶、草地、水池、彩色玻璃、有矿石和光源的暗洞、红石、盔甲与武器、Minecraft 26 的新方块。建议在新的创造模式超平坦世界使用。

1. 把 zip 放进世界文件夹的 `datapacks`，运行 `/reload`。
2. 运行 `/function empyrean:start`，点击按钮开始生成。**会把你往东 112 格、往南 178 格内的东西全部换掉，无法恢复。**
3. `/function empyrean:tour` 打开传送菜单，`/function empyrean:clear` 移除测试地图。
4. `/function empyrean:fireworks` 会在你面前依次施放每一种烟花，不用先盖测试地图。`/function empyrean:fireworks_stop` 可以中途停止。

## 参考

AgX 多项式近似来自 Benjamin Wrensch，ACES 拟合来自 Stephen Hill，Filmic 曲线来自 John Hable，环境 BRDF 近似来自 Brian Karis。前两者的许可条款在 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

## 许可协议

Copyright © 2026 yakura-OWO。Empyrean 采用[知识共享 署名-非商业性使用 4.0 国际](https://creativecommons.org/licenses/by-nc/4.0/deed.zh-hans)（CC BY-NC 4.0）许可协议，完整条款在 [LICENSE](LICENSE)。简单说：

- 可以修改，原版或修改版都可以再发布
- 要注明原作者、附上本项目链接，并说明改了什么
- 不可以用于商业用途

署名示例：`改自 yakura-OWO 的 Empyrean 苍穹（https://github.com/yakura-OWO/Empyrean），CC BY-NC 4.0，有修改`

[THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md) 列出的部分保留各自的许可协议。
