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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        status = t(
          'ffprobe was not found or the file could not be read. Install FFmpeg and keep it on PATH.',
          '找不到 ffprobe，或無法讀取檔案。請安裝 FFmpeg 並放在 PATH。',
        );
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pickOutput() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null || !isSafeOutputDirectory(selected)) {
      return;
    }
    setState(() => outputDir = selected);
  }

  Future<void> _extract(SubtitleStream stream) async {
    if (mediaPath == null || outputDir == null) return;
    setState(() {
      busy = true;
      status = t('Extracting subtitles...', '正在抽出字幕...');
    });
    final result = await extractSubtitle(
      inputPath: mediaPath!,
      outputDir: outputDir!,
      streamIndex: stream.index,
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      status = result.isEmpty
          ? t('Subtitle file saved.', '字幕檔已儲存。')
          : t('Subtitle extraction failed. Check FFmpeg and the output folder.', '字幕抽出失敗。請確認 FFmpeg 與輸出資料夾。');
    });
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
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      status = result.isEmpty
          ? t('Transcription saved.', '轉寫結果已儲存。')
          : t(
              'Transcription failed. Install the Whisper CLI yourself; this app does not download tools.',
              '轉寫失敗。請自行安裝 Whisper 命令列工具；本程式不會下載工具。',
            );
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Video2Subs'),
        actions: [
          IconButton(
            tooltip: t('Language', '語言'),
            onPressed: () {
              widget.onLocaleChanged(
                _zh ? const Locale('en', 'US') : const Locale('zh', 'TW'),
              );
            },
            icon: const Icon(Icons.language),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(24),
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
                if (mediaPath != null) Text('${t('File', '檔案')}: $mediaPath'),
                if (outputDir != null) Text('${t('Output', '輸出')}: $outputDir'),
                if (status != null) ...[
                  const SizedBox(height: 12),
                  Text(status!, style: textTheme.titleMedium),
                ],
                if (busy) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
                const SizedBox(height: 20),
                ...streams.map(
                  (stream) => Card(
                    child: ListTile(
                      title: Text(
                        '${t('Track', '字幕軌')} ${stream.index} · ${stream.codec}',
                      ),
                      subtitle: Text(
                        stream.language.isEmpty
                            ? t('Unknown language', '未知語言')
                            : stream.language,
                      ),
                      trailing: FilledButton(
                        onPressed: busy ? null : () => _extract(stream),
                        child: Text(t('Extract', '抽出')),
                      ),
                    ),
                  ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
