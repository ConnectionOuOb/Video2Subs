# Video2Subs

以 Flutter 製作的圖形介面，可從本機影片或音訊抽出內嵌字幕。轉寫功能只會使用電腦上已安裝的 Whisper 命令列工具。

[English](README.md)

## 功能

- 開啟本機影音檔
- 以 FFprobe 列出內嵌字幕軌，沒有語言標籤的字幕軌也會列出
- 以 FFmpeg 將文字字幕軌匯出成 SRT
- 點陣字幕（例如 PGS 的 `hdmv_pgs_subtitle`、VobSub 的 `dvd_subtitle`）不會直接轉成 SRT
- 僅在已有 `whisper` 命令時進行本機轉寫
- 英文與繁體中文

## 字幕編碼

FFprobe 會回報每條字幕軌的編碼。SubRip、ASS、WebVTT 等文字字幕可以轉成 SRT。點陣字幕儲存的是字幕圖片而非文字，因此 FFmpeg 無法直接轉成 SRT。這類字幕軌仍會列出，但抽出按鈕會保持不可用，若需要文字請另用 OCR 工具。

若字幕軌沒有 `tags.language`，程式會顯示未知語言，但仍列出該軌。

## 需求

- Flutter 3.x
- `ffmpeg` 與 `ffprobe` 需位於 `PATH`
- 轉寫為選用功能：`whisper` 需位於 `PATH`
- macOS：關閉 App Sandbox，以便讀取使用者選擇的影音檔，並執行 `ffmpeg`、`ffprobe` 與 `whisper`

本程式不會下載 Conda、Python 套件或模型檔。`connection` 分支是舊的自動安裝實驗，目前程式不會合併該分支。

## 安裝

```bash
git clone https://github.com/ConnectionOuOb/Video2Subs.git
cd Video2Subs
flutter pub get
flutter run
```

## 建置

```bash
flutter build windows
flutter build linux
flutter build macos
```

## 測試

```bash
flutter analyze --no-fatal-infos
flutter test
```

## 分支

- `main`：正式版
- `dev`：預覽版
- `connection`：歷史自動安裝實驗，目前程式不使用

## 授權

本儲存庫目前沒有 LICENSE 檔案。
