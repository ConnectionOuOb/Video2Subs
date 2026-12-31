# Video2Subs

A Flutter GUI that extracts embedded subtitles from local video or audio files. Optional transcription uses a Whisper CLI that is already installed on the machine.

## Features

- Open a local media file
- List embedded subtitle tracks with FFprobe
- Export a selected track with FFmpeg
- Transcribe locally only when the `whisper` command is already available
- English and Traditional Chinese (繁體中文)

## Requirements

- Flutter 3.x
- `ffmpeg` and `ffprobe` on `PATH`
- Optional: `whisper` on `PATH` for transcription

This app does not download Conda, Python packages, or model files.

## Setup

```bash
git clone https://github.com/ConnectionOuOb/Video2Subs.git
cd Video2Subs
flutter pub get
flutter run
```

## Build

```bash
flutter build windows
flutter build linux
flutter build macos
```

## Tests

```bash
flutter analyze
flutter test
```

## Branches

- `main`: production
- `dev`: preview

## License

This repository does not currently include a LICENSE file.

---

# Video2Subs

以 Flutter 製作的圖形介面，可從本機影片或音訊抽出內嵌字幕。轉寫功能只會使用電腦上已安裝的 Whisper 命令列工具。

## 功能

- 開啟本機影音檔
- 以 FFprobe 列出內嵌字幕軌
- 以 FFmpeg 匯出選定字幕軌
- 僅在已有 `whisper` 命令時進行本機轉寫
- 英文與繁體中文

## 需求

- Flutter 3.x
- `ffmpeg` 與 `ffprobe` 需位於 `PATH`
- 轉寫為選用功能：`whisper` 需位於 `PATH`

本程式不會下載 Conda、Python 套件或模型檔。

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
flutter analyze
flutter test
```

## 分支

- `main`：正式版
- `dev`：預覽版

## 授權

本儲存庫目前沒有 LICENSE 檔案。
