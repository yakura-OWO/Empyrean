# 參與 Empyrean 蒼穹

[English](CONTRIBUTING.md) | [简体中文](CONTRIBUTING.zh-CN.md) | 繁體中文

歡迎回報問題、提出功能建議、協助翻譯或參與開發。

Issue 及 Pull Request 皆可使用中文或英文。

## 回報問題

回報前，請先確認以下兩點。

- 使用最新版本的 Empyrean 仍會出現相同問題。
- 關閉光影後，問題會消失。

請至 [Issues](https://github.com/yakura-OWO/Empyrean/issues) 建立 Issue，並提供以下資訊，以便重現及排查問題。

| 項目 | 內容 |
|---|---|
| 遊戲環境 | Minecraft、Iris 及 Empyrean 的版本 |
| 圖形 API | OpenGL 或 Vulkan |
| 硬體資訊 | 顯示卡型號及驅動程式版本 |
| 模組與材質包 | 使用的材質包及其他可能影響渲染的模組，例如 Distant Horizons、Super Resolution |
| 光影設定 | 使用的畫質預設及自行調整過的選項 |
| 重現步驟 | 如何觸發該問題 |
| 問題描述 | 實際結果及預期結果，若有截圖或影片可一併附上 |

若光影載入失敗，請一併附上 `.minecraft/logs/latest.log`。

> [!WARNING]
> 上傳前請先檢查日誌內容，移除使用者名稱、個人資料夾路徑、伺服器位址等私人資訊。

## 功能建議

請至 [Issues](https://github.com/yakura-OWO/Empyrean/issues) 說明希望新增或調整的功能。

若涉及視覺效果，可附上參考圖片或影片，方便理解預期效果。

若有意自行實作且改動範圍較大，建議先建立 Issue 討論實作方向，確認後再開始開發。

## 協助翻譯

光影選單的語言檔位於 `shaders/lang/`。

新增語言時，請依照以下方式操作。

1. 複製 `en_us.lang`。
2. 依照 Minecraft 的語言代碼重新命名，例如 `zh_cn.lang`。
3. 翻譯各項 `=` 右側的文字，保留左側的識別名稱。

目前光影選單支援繁體中文及英文，尚未提供簡體中文。

## 參與開發

1. Fork 本專案，並從 `main` 建立新的分支。
2. 完成功能實作或問題修復。
3. 執行下方的編譯檢查及測試。
4. 提交 Pull Request，說明修改內容、原因及測試結果。

若涉及視覺效果的調整，請附上修改前後的對照圖。

每個 Pull Request 請盡量只包含一項功能或問題修復，避免將無關的改動合併提交。

### 專案結構

| 路徑 | 用途 |
|---|---|
| `shaders/program/` | 各項著色器程式 |
| `shaders/lib/` | 共用函式及相關程式庫 |
| `shaders/lib/settings.glsl` | 光影選項定義 |
| `shaders/shaders.properties` | 選單配置、畫質預設及緩衝區設定 |
| `shaders/lang/` | 語言檔 |
| `tools/` | 檔案產生工具、離線預覽器及打包工具 |

### 自動產生的檔案

以下檔案由 Python 腳本自動產生，請勿直接修改。

若需調整相關內容，請修改對應的腳本並重新執行，避免後續重新產生檔案時覆蓋修改內容。

| 檔案或目錄 | 對應腳本 |
|---|---|
| `shaders/world0/` | `tools/generate.py` |
| `shaders/world-1/` | `tools/generate.py` |
| `shaders/world1/` | `tools/generate.py` |
| `shaders/tex/` | `tools/generate.py` |
| `shaders/block.properties` | `tools/ids.py` |
| `shaders/item.properties` | `tools/ids.py` |
| `shaders/particle.properties` | `tools/ids.py` |

### 新增光影選項

新增光影選項時，請同步完成以下修改。

- 在 `shaders/lib/settings.glsl` 中定義選項。
- 在 `shaders/shaders.properties` 中將選項加入對應的選單頁面。
- 在 `shaders/lang/` 下的所有語言檔中補上對應文字。

### 開發需求

- Python 3
- NumPy
- Pillow

離線預覽器目前僅支援 Windows。

### 編譯與測試

```bash
# 檢查所有著色器是否能正常編譯
python tools/preview/render.py --check

# 逐項切換光影選項並進行編譯測試
python tools/preview/render.py --matrix

# 離線渲染正午及夜晚場景
python tools/preview/render.py noon night
```

渲染結果位於 `build/preview/`。

提交前請確認所有著色器皆可正常編譯。若有新增或修改光影選項，請一併執行 `--matrix` 檢查。

請在遊戲內進行實際測試，並於 Pull Request 中提供以下資訊。

- Minecraft 版本
- Iris 版本
- 顯示卡型號
- 測試結果

若受限於硬體或開發環境而無法完成部分測試，請在 Pull Request 中註明未測試的項目及原因。

### 提交訊息

Commit 訊息請使用英文，並遵循 [Conventional Commits](https://www.conventionalcommits.org/) 格式。

範例：

```text
fix(shaders): prevent rain and snow from accumulating under glass roofs
```

## 貢獻規範

### 第三方內容

請勿提交未獲授權的程式碼、貼圖或其他素材，包含來自其他光影包、材質包、模組及 Minecraft 本身的內容。

若使用授權條款相容的第三方內容，請在 Pull Request 中註明來源，並將相關授權資訊加入 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。

### 效能

若新增的功能會大幅影響遊戲效能，請提供可關閉該功能的選項。

大幅降低 FPS 且無法由使用者自行關閉的功能，將不予合併。

### AI 工具

本專案允許使用 AI 工具參與開發。

若使用 AI 生成或修改程式碼，請在 Pull Request 中註明，並自行檢查提交的內容，確保能夠說明其用途及運作方式。

## 授權

提交貢獻即表示你同意將所提交的內容依本專案的 [CC BY-NC 4.0](LICENSE) 授權條款發布。

你仍保有自己作品的著作權。
