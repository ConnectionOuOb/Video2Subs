# Video2Subs

A Flutter GUI that extracts embedded subtitles from local video or audio files. Optional transcription uses a Whisper CLI that is already installed on the machine.

[繁體中文](README.zh-TW.md)

## Features

- Open a local media file
- List embedded subtitle tracks with FFprobe, including tracks that have no language tag
- Export a text subtitle track to SRT with FFmpeg
- Refuse direct SRT conversion for bitmap tracks such as PGS (`hdmv_pgs_subtitle`) and VobSub (`dvd_subtitle`)
- Transcribe locally only when the `whisper` command is already available
- English and Traditional Chinese (繁體中文)

## Subtitle codecs

FFprobe reports each subtitle stream codec. Text codecs such as SubRip, ASS, and WebVTT can be converted to SRT. Bitmap codecs store pictures of subtitles, not text, so FFmpeg cannot convert them to SRT directly. Those tracks stay listed, and Extract stays unavailable until you use a separate OCR tool.

If a stream has no `tags.language` value, the app shows the language as unknown and still lists the track.

## Requirements

- Flutter 3.x
- `ffmpeg` and `ffprobe` on `PATH`
- Optional: `whisper` on `PATH` for transcription
- macOS: App Sandbox is disabled so the app can read user-selected media and run `ffmpeg`, `ffprobe`, and `whisper`

This app does not download Conda, Python packages, or model files. The `connection` branch contains an older auto-installer experiment and is not merged.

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
flutter analyze --no-fatal-infos
flutter test
```

## Branches

- `main`: production
- `dev`: preview
- `connection`: historical auto-installer experiment; not used by the current app

## License

This repository does not currently include a LICENSE file.
