import 'io/tools.dart';
import 'security/media.dart';
import 'theme/app_theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;

void main() {
  runApp(const Video2SubsApp());
}

class Video2SubsApp extends StatefulWidget {
  const Video2SubsApp({super.key});

  @override
  State<Video2SubsApp> createState() => _Video2SubsAppState();
}

class _Video2SubsAppState extends State<Video2SubsApp> {
  Locale _locale = const Locale('zh', 'TW');

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video2Subs',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      locale: _locale,
      home: HomePage(
        locale: _locale,
        onLocaleChanged: (locale) => setState(() => _locale = locale),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.locale,
    required this.onLocaleChanged,
  });

  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? mediaPath;
  String? outputDir;
  String? status;
  bool busy = false;
  bool whisperAvailable = false;
  String whisperLanguage = '';
  List<SubtitleStream> streams = [];

  bool get _zh => widget.locale.languageCode == 'zh';

  String t(String en, String zh) => _zh ? zh : en;

  @override
  void initState() {
    super.initState();
    whichTool('whisper').then((value) {
      if (mounted) {
        setState(() => whisperAvailable = value != null);
      }
    });
  }

  @override
  void dispose() {
    if (busy) {
      cancelMediaJob();
    }
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedMediaExtensions.toList(),
      allowMultiple: false,
    );
    final selected = result?.files.single.path;
    if (selected == null || !isAllowedMediaPath(selected)) {
      setState(() => status = t('Select a supported local media file.', '請選擇支援的本機影音檔。'));
      return;
    }

    setState(() {
      busy = true;
      mediaPath = selected;
      outputDir ??= path.dirname(selected);
      streams = [];
      status = t('Reading subtitle tracks...', '正在讀取字幕軌...');
    });

    try {
      final found = await probeSubtitles(selected);
      if (!mounted) return;
      setState(() {
        streams = found;
        status = found.isEmpty
            ? t(
                'No embedded subtitle track was found. You can still transcribe if Whisper is installed.',
                '找不到內嵌字幕軌。若已安裝 Whisper，仍可進行本機轉寫。',
              )
            : t('Embedded subtitle tracks found.', '已找到內嵌字幕軌。');
      });
    } catch (error) {
      if (!mounted) return;
      final missing = error.toString().contains('missing_ffprobe');
      setState(() {
        status = missing
            ? t(
                'ffprobe was not found. Install FFmpeg and keep ffprobe on PATH.',
                '找不到 ffprobe。請安裝 FFmpeg，並將 ffprobe 放在 PATH。',
              )
            : t(
                'The file could not be read. Confirm it is a supported media file and try again.',
                '無法讀取這個檔案。請確認它是支援的影音檔後再試一次。',
              );
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pickOutput() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null) {
      return;
    }
    if (!isSafeOutputDirectory(selected)) {
      setState(() => status = t(
            'Choose a local output folder with an absolute path.',
            '請選擇具有絕對路徑的本機輸出資料夾。',
          ));
      return;
    }
    setState(() => outputDir = selected);
  }

  String _extractMessage(String result) {
    switch (result) {
      case 'bitmap_subtitle':
        return t(
          'This track is a bitmap subtitle such as PGS or VobSub. It cannot be converted to SRT directly. Use OCR if you need text.',
          '此字幕軌是點陣字幕，例如 PGS 或 VobSub，無法直接轉成 SRT。若需要文字字幕，請改用 OCR。',
        );
      case 'missing_ffmpeg':
        return t(
          'ffmpeg was not found. Install FFmpeg and keep it on PATH.',
          '找不到 ffmpeg。請安裝 FFmpeg 並放在 PATH。',
        );
      case 'busy':
        return t('Another job is still running.', '另一項工作仍在進行。');
      case 'timeout':
        return t('Subtitle extraction timed out. Try again.', '字幕抽出逾時，請再試一次。');
      default:
        return t(
          'Subtitle extraction failed. Check FFmpeg and the output folder, then try again.',
          '字幕抽出失敗。請確認 FFmpeg 與輸出資料夾後再試一次。',
        );
    }
  }

  Future<void> _extract(SubtitleStream stream) async {
    if (mediaPath == null || outputDir == null) return;
    if (!stream.canExtractToSrt) {
      setState(() => status = _extractMessage('bitmap_subtitle'));
      return;
    }
    setState(() {
      busy = true;
      status = t('Extracting subtitles...', '正在抽出字幕...');
    });
    final result = await extractSubtitle(
      inputPath: mediaPath!,
      outputDir: outputDir!,
      streamIndex: stream.index,
      codec: stream.codec,
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      status = result.isEmpty ? t('Subtitle file saved.', '字幕檔已儲存。') : _extractMessage(result);
    });
  }

  String _transcribeMessage(String result) {
    switch (result) {
      case 'missing_whisper':
        return t(
          'Transcription failed. Install the Whisper CLI yourself; this app does not download tools.',
          '轉寫失敗。請自行安裝 Whisper 命令列工具；本程式不會下載工具。',
        );
      case 'missing_output':
        return t(
          'Whisper finished but no SRT file was produced. Check the Whisper install and try again.',
          'Whisper 已結束，但沒有產生 SRT。請確認 Whisper 安裝後再試一次。',
        );
      case 'timeout':
        return t('Transcription timed out. Try a shorter file.', '轉寫逾時。請改用較短的檔案。');
      case 'busy':
        return t('Another job is still running.', '另一項工作仍在進行。');
      default:
        return t(
          'Transcription failed. Install the Whisper CLI yourself; this app does not download tools.',
          '轉寫失敗。請自行安裝 Whisper 命令列工具；本程式不會下載工具。',
        );
    }
  }

  Future<void> _transcribe() async {
    if (mediaPath == null || outputDir == null) return;
    setState(() {
      busy = true;
      status = t('Transcribing with local Whisper...', '正在使用本機 Whisper 轉寫...');
    });
    final result = await transcribeWithWhisper(
      inputPath: mediaPath!,
      outputDir: outputDir!,
      language: whisperLanguage.isEmpty ? null : whisperLanguage,
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      status = result.isEmpty ? t('Transcription saved.', '轉寫結果已儲存。') : _transcribeMessage(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Video2Subs'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: () {
                widget.onLocaleChanged(
                  _zh ? const Locale('en', 'US') : const Locale('zh', 'TW'),
                );
              },
              child: Text(
                _zh ? 'English' : '繁體中文',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth > 700 ? 32.0 : 16.0;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(horizontal, 24, horizontal, 24),
                  children: [
                    Text(
                      t(
                        'Extract embedded subtitles from a local video or audio file. Transcription uses a Whisper CLI that is already installed.',
                        '從本機影片或音訊抽出內嵌字幕。轉寫只會使用已安裝的 Whisper 命令列工具。',
                      ),
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: busy ? null : _pickMedia,
                      icon: const Icon(Icons.video_file),
                      label: Text(t('Choose media file', '選擇影音檔')),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: busy ? null : _pickOutput,
                      icon: const Icon(Icons.folder_open),
                      label: Text(t('Choose output folder', '選擇輸出資料夾')),
                    ),
                    const SizedBox(height: 16),
                    if (mediaPath != null)
                      Text(
                        '${t('File', '檔案')}: $mediaPath',
                        style: textTheme.bodyMedium,
                      ),
                    if (outputDir != null)
                      Text(
                        '${t('Output', '輸出')}: $outputDir',
                        style: textTheme.bodyMedium,
                      ),
                    if (status != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(status!, style: textTheme.titleMedium),
                      ),
                    ],
                    if (busy) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          cancelMediaJob();
                          setState(() {
                            busy = false;
                            status = t('The current job was cancelled.', '已取消目前的工作。');
                          });
                        },
                        child: Text(t('Cancel', '取消')),
                      ),
                    ],
                    const SizedBox(height: 20),
                    ...streams.map(_streamCard),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: whisperLanguage,
                      decoration: InputDecoration(
                        labelText: t('Whisper language', 'Whisper 語言'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(value: '', child: Text(t('Auto detect', '自動偵測'))),
                        const DropdownMenuItem(value: 'zh', child: Text('中文')),
                        const DropdownMenuItem(value: 'en', child: Text('English')),
                      ],
                      onChanged: busy
                          ? null
                          : (value) => setState(() => whisperLanguage = value ?? ''),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: busy || mediaPath == null || !whisperAvailable ? null : _transcribe,
                      icon: const Icon(Icons.subtitles),
                      label: Text(
                        whisperAvailable
                            ? t('Transcribe with Whisper', '使用 Whisper 轉寫')
                            : t('Whisper CLI not found', '找不到 Whisper 命令列工具'),
                      ),
                    ),
                    if (!whisperAvailable) ...[
                      const SizedBox(height: 8),
                      Text(
                        t(
                          'Install the Whisper CLI yourself. This app does not download Conda, Python packages, or models.',
                          '請自行安裝 Whisper 命令列工具。本程式不會下載 Conda、Python 套件或模型。',
                        ),
                        style: textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _streamCard(SubtitleStream stream) {
    final bitmap = stream.isBitmap;
    return Card(
      child: ListTile(
        title: Text(
          '${t('Track', '字幕軌')} ${stream.index} · ${stream.codec}',
        ),
        subtitle: Text(
          [
            stream.language.isEmpty ? t('Unknown language', '未知語言') : stream.language,
            if (bitmap)
              t('Bitmap track, cannot convert to SRT', '點陣字幕，無法轉成 SRT'),
          ].join(' · '),
        ),
        trailing: FilledButton(
          onPressed: busy || !stream.canExtractToSrt ? null : () => _extract(stream),
          child: Text(bitmap ? t('Unavailable', '無法抽出') : t('Extract', '抽出')),
        ),
      ),
    );
  }
}