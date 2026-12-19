# Empyrean 蒼穹

從零撰寫的 Minecraft Java 版光影包（Iris 專用）。

![離線預覽器算出的畫面，非遊戲內截圖](docs/gallery.jpg)

## 需求

- Iris 1.7 以上（不支援 OptiFine）
- 支援 OpenGL 4.3 的顯示卡，Windows 或 Linux（macOS 只到 4.1，無法使用）
- 可搭配 Distant Horizons 顯示遠景地形（選用，建議原版渲染距離 10～16）；不支援 Voxy

## 安裝

把 `build/Empyrean.zip` 放進 `.minecraft/shaderpacks`，在「視訊設定 → 光影包」選取。

## 內容

- **光照**：PCSS 柔和陰影、彩色玻璃投影、植物透光、螢幕空間全域光照、體素擴散的彩色方塊光
- **天空**：大氣散射、體積雲與卷雲、月相、銀河、極光（寒冷生態域）、彩虹（可設為雨後或白天常駐）
- **水**：折射、反射、焦散、浪花、水下光束
- **材質**：對玩家周圍方塊做世界空間光線追蹤反射（畫面外也照得到），內建金屬、寶石、冰等反射，支援 LabPBR 材質包，雨天積水
- **維度**：地獄體積霧與岩漿脈動；終界有重力透鏡黑洞與星雲
- **鏡頭**：TAA、泛光、自動曝光、AgX / ACES / Filmic，可選景深與動態模糊

設定選單有繁體中文與英文，畫質預設分低、中、高、極致、電影五檔。

## 開發

```
python tools/generate.py                        # 重新產生各維度入口檔與噪聲貼圖
python tools/ids.py                             # 重新產生 block.properties / item.properties
python tools/preview/render.py --check          # 編譯全部程式
python tools/preview/render.py --matrix         # 每個選項都切換編譯
python tools/preview/render.py noon night       # 離線渲染場景到 build/preview
python tools/package.py                         # 打包 zip
```

需要 Python 3、numpy、Pillow。預覽器僅支援 Windows，使用程序產生的測試世界與貼圖，不含遊戲素材。

## 參考

AgX 多項式近似來自 Benjamin Wrensch，ACES 擬合來自 Stephen Hill，環境 BRDF 近似來自 Brian Karis。
