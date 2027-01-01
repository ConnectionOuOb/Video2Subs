import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;

import '../security/media.dart';
import 'process_job.dart';

class SubtitleStream {
  const SubtitleStream({
    required this.index,
    required this.codec,
    required this.language,
  });

  final int index;
  final String codec;
  final String language;

  bool get isBitmap => isBitmapSubtitleCodec(codec);
  bool get canExtractToSrt => canExtractSubtitleToSrt(codec);
}

ProcessJob? _activeJob;
bool _busy = false;

bool get mediaJobInProgress => _busy;

void cancelMediaJob() {
  _activeJob?.cancel();
}

Future<String?> whichTool(String name) async {
  if (name.contains('/') || name.contains('\\') || name.contains('\x00')) {
    return null;
  }
  final command = Platform.isWindows ? 'where' : 'which';
  final lookup = Platform.isWindows && !name.endsWith('.exe') ? '$name.exe' : name;
  try {
    final result = await Process.run(command, [lookup], runInShell: false);
    if (result.exitCode != 0) {
      return null;
    }
    final line = result.stdout.toString().split(RegExp(r'\r?\n')).first.trim();
    if (line.isEmpty || !path.isAbsolute(line) || !File(line).existsSync()) {
      return null;
    }
    return line;
  } catch (_) {
    return null;
  }
}

List<SubtitleStream> parseFfprobeSubtitleJson(String stdout) {
  final trimmed = stdout.trim();
  if (trimmed.isEmpty) {
    return const [];
  }
  final start = trimmed.indexOf('{');
  if (start < 0) {
    return const [];
  }
  final decoded = jsonDecode(trimmed.substring(start));
  if (decoded is! Map) {
    return const [];
  }
  final streams = decoded['streams'];
  if (streams is! List) {
    return const [];
  }

  final parsed = <SubtitleStream>[];
  for (final stream in streams.whereType<Map>()) {
    final rawIndex = stream['index'];
    final index = rawIndex is int ? rawIndex : int.tryParse('$rawIndex');
    if (index == null || index < 0) {
      continue;
    }
    parsed.add(
      SubtitleStream(
        index: index,
        codec: (stream['codec_name'] ?? 'unknown').toString(),
        language: languageFromTags(stream['tags']),
      ),
    );
  }
  return parsed;
}

List<String> buildExtractArguments({
  required String inputPath,
  required String outputPath,
  required int streamIndex,
}) {
  return <String>[
    '-n',
    '-i',
    inputPath,
    '-map',
    '0:$streamIndex',
    '-c:s',
    'srt',
    outputPath,
  ];
}

List<String> buildWhisperArguments({
  required String inputPath,
  required String outputDir,
  String? language,
}) {
  return <String>[
    '--output_dir',
    outputDir,
    '--output_format',
    'srt',
    if (language != null && language.trim().isNotEmpty) ...[
      '--language',
      language.trim(),
    ],
    '--',
    inputPath,
  ];
}

Future<List<SubtitleStream>> probeSubtitles(String inputPath) async {
  if (!isAllowedMediaPath(inputPath) || !File(inputPath).existsSync()) {
    return const [];
  }
  final ffprobe = await whichTool('ffprobe');
  if (ffprobe == null) {
    throw StateError('missing_ffprobe');
  }

  final job = ProcessJob();
  final result = await job.run(
    ffprobe,
    [
      '-v',
      'error',
      '-select_streams',
      's',
      '-show_entries',
      'stream=index,codec_name:stream_tags=language',
      '-of',
      'json',
      inputPath,
    ],
    timeout: const Duration(seconds: 45),
  );
  if (result.exitCode != 0) {
    throw StateError(result.exitCode == -1 ? 'timeout' : 'probe_failed');
  }

  try {
    return parseFfprobeSubtitleJson(result.stdout.toString());
  } catch (_) {
    throw StateError('probe_failed');
  }
}

Future<String> extractSubtitle({
  required String inputPath,
  required String outputDir,
  required int streamIndex,
  required String codec,
}) async {
  if (_busy) {
    return 'busy';
  }
  if (!isAllowedMediaPath(inputPath) || !File(inputPath).existsSync()) {
    return 'invalid_input';
  }
  if (!isSafeOutputDirectory(outputDir) || !Directory(outputDir).existsSync()) {
    return 'invalid_output';
  }
  if (streamIndex < 0) {
    return 'invalid_stream';
  }
  if (!canExtractSubtitleToSrt(codec)) {
    return 'bitmap_subtitle';
  }
  final ffmpeg = await whichTool('ffmpeg');
  if (ffmpeg == null) {
    return 'missing_ffmpeg';
  }

  final outputPath = uniqueOutputPath(
    outputDir,
    subtitleFileName(inputPath, suffix: 'stream$streamIndex'),
  );
  if (!path.isWithin(path.normalize(outputDir), path.normalize(outputPath))) {
    return 'invalid_output';
  }

  _busy = true;
  _activeJob = ProcessJob();
  try {
    final result = await _activeJob!.run(
      ffmpeg,
      buildExtractArguments(
        inputPath: inputPath,
        outputPath: outputPath,
        streamIndex: streamIndex,
      ),
      timeout: const Duration(minutes: 5),
    );
    if (result.exitCode != 0) {
      return result.exitCode == -1 ? 'timeout' : 'extract_failed';
    }
    if (!File(outputPath).existsSync() || File(outputPath).lengthSync() == 0) {
      return 'extract_failed';
    }
    return '';
  } catch (_) {
    return 'extract_failed';
  } finally {
    _busy = false;
    _activeJob = null;
  }
}

Future<String> transcribeWithWhisper({
  required String inputPath,
  required String outputDir,
  String? language,
}) async {
  if (_busy) {
    return 'busy';
  }
  if (!isAllowedMediaPath(inputPath) || !File(inputPath).existsSync()) {
    return 'invalid_input';
  }
  if (!isSafeOutputDirectory(outputDir) || !Directory(outputDir).existsSync()) {
    return 'invalid_output';
  }
  final whisper = await whichTool('whisper');
  if (whisper == null) {
    return 'missing_whisper';
  }

  final expected = uniqueOutputPath(
    outputDir,
    subtitleFileName(inputPath, suffix: 'whisper'),
  );
  final tempDir = Directory(
    path.join(outputDir, '.video2subs-whisper-${DateTime.now().millisecondsSinceEpoch}'),
  );

  _busy = true;
  _activeJob = ProcessJob();
  try {
    await tempDir.create(recursive: true);
    final result = await _activeJob!.run(
      whisper,
      buildWhisperArguments(
        inputPath: inputPath,
        outputDir: tempDir.path,
        language: language,
      ),
      timeout: const Duration(minutes: 30),
    );
    if (result.exitCode != 0) {
      return result.exitCode == -1 ? 'timeout' : 'transcribe_failed';
    }
    final produced = File(
      path.join(tempDir.path, '${path.basenameWithoutExtension(inputPath)}.srt'),
    );
    if (!produced.existsSync() || produced.lengthSync() == 0) {
      return 'missing_output';
    }
    await produced.rename(expected);
    return '';
  } catch (_) {
    return 'transcribe_failed';
  } finally {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
    _busy = false;
    _activeJob = null;
  }
}
