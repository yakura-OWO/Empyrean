# Empyrean 蒼穹

[English](README.md) | 繁體中文

從零撰寫的 Minecraft Java 版光影包（Iris 專用）。不需要材質包，就能讓地面、方塊、礦石和草地變得寫實；裝了材質包則沿用它的顏色。

![離線預覽器算出的畫面，非遊戲內截圖](docs/gallery.jpg)

<sub>圖為離線預覽器算出的畫面，使用程序產生的貼圖，不是遊戲內截圖。</sub>

## 需求

- Iris 1.7 以上（不支援 OptiFine）
- 支援 OpenGL 4.3 的顯示卡，Windows 或 Linux（macOS 只到 4.1，無法使用）
- 可搭配 Distant Horizons 顯示遠景地形（選用，建議原版渲染距離 10～16）；不支援 Voxy

## 安裝

1. 取得 `Empyrean.zip`：執行 `python tools/package.py`，檔案會在 `build/`。
2. 放進 `.minecraft/shaderpacks`。
3. 在「視訊設定 → 光影包」選取。

## 內容

### 草地與互動
- **立體草地**：草方塊長出一根根的草葉，人和動物會站在草裡
- **立體樹葉**：樹葉方塊長出真正的枝葉、針葉和櫻花，靠近時裡面看得到樹枝，近處的樹冠不再是方塊輪廓
- **會被推開**：玩家經過時花草會整株傾斜，幾秒內彈回來；動物和船也會留下痕跡
- **水面波紋**：走路、游泳會拖出 V 字形尾波，跳水濺起更大的波

![長出真正樹葉的樹、櫻花、樹冠裡的枝葉、草原](docs/plants.jpg)

### 水
- 折射、反射、焦散、岸邊浪花、水下光束
- 從水下往上看有波光、天空和雲，出水時鏡頭上會有水流下來

![湖面、游泳的尾波、從水下往上看、瀑布](docs/water.jpg)

### 材質
- **寫實材質**：石材、泥土、沙、木頭、磚、砂岩、混凝土、陶土、釉陶、大理石質感的石英、針織羊毛、海綿、蜂巢等各有自己的紋理，樓梯、半磚和牆也適用
- **立體凹凸**：磚縫、木板縫、石頭和樹皮近看有深度
- **邊緣交融**：沙與草地這類相鄰的地面會互相滲入
- **礦石**：礦物突出岩面並在暗處微微發光，寶石類半透明；材質包若替礦石加了彩色邊框（例如紅顯、透視風格的包），邊框會保留並做成凸起的一圈
- **金屬、寶石、冰與玻璃**：反射周圍方塊，畫面外也照得到；鑽石、綠寶石、紫水晶和冰看得穿
- **盔甲與武器**：保留原貼圖，加上反光
- 支援 LabPBR 材質包，雨天積水

![木頭、磚、大理石、釉陶、海綿、蜂巢、岩石與針織羊毛](docs/materials.jpg)

![水晶、礦石、鏡面與彩色玻璃的投影](docs/minerals.jpg)

### 光照與天空
- 柔和陰影、彩色玻璃投影、植物透光、螢幕空間全域光照、會擴散的彩色方塊光
- 大氣散射、體積雲與卷雲、月相、銀河、極光、彩虹
- 地獄體積霧與岩漿脈動；終界有重力透鏡黑洞與星雲

![夕陽、極光、彩虹、月光、地獄與終界黑洞](docs/sky.jpg)

### 鏡頭
- TAA、泛光、自動曝光、AgX / ACES / Filmic，可選景深與動態模糊

## 效能

設定選單有繁體中文與英文，畫質預設分低、中、高、極致、電影五檔。覺得卡的話，先調這幾項：

| 設定 | 說明 |
|---|---|
| 草地與樹葉 → 立體草地 | 最吃效能。可以縮短顯示距離、降低密度或關閉（「低」預設關閉，「中」用較低密度） |
| 草地與樹葉 → 立體樹葉 | 貼近或鑽進樹裡時較吃效能。可以縮短顯示距離或關閉 |
| 表面材質 → 立體凹凸 | 貼近磚牆、石頭時才有明顯負擔 |
| 太陽與陰影 → 生物陰影 | 生物多時很吃 CPU |

離線預覽器在 RTX 4070、1440p 量到的 GPU 時間約為：一般白天 7.5 ms、湖面 8.4 ms、站在草原上 7.7 ms。這只算光影本身，不等於遊戲 FPS。

## 開發

```
python tools/generate.py                        # 重新產生各維度入口檔與噪聲貼圖
python tools/ids.py                             # 重新產生 block.properties / item.properties
python tools/preview/render.py --check          # 編譯全部程式
python tools/preview/render.py --matrix         # 每個選項都切換編譯
python tools/preview/render.py noon night       # 離線渲染場景到 build/preview
python tools/package.py                         # 打包 zip
python tools/testmap.py                         # 產生遊戲內測試圖
```

需要 Python 3、numpy、Pillow。預覽器僅支援 Windows，使用程序產生的測試世界與貼圖，不含遊戲素材。

### 測試圖

`tools/testmap.py` 會產生 `build/EmpyreanTest.zip`，這是 Minecraft 1.21.4 的資料包，能在遊戲裡直接蓋出測試圖：各種材質牆、樓梯半磚、草地、水池、彩色玻璃、有礦石和光源的暗洞、紅石、盔甲與武器。建議在新的創造模式超平坦世界使用。

1. 把 zip 放進世界資料夾的 `datapacks`，執行 `/reload`。
2. 執行 `/function empyrean:start`，點擊按鈕開始生成。**會把你往東 112 格、往南 150 格內的東西全部換掉，無法復原。**
3. `/function empyrean:tour` 開啟傳送選單，`/function empyrean:clear` 移除測試圖。

## 參考

AgX 多項式近似來自 Benjamin Wrensch，ACES 擬合來自 Stephen Hill，環境 BRDF 近似來自 Brian Karis。
