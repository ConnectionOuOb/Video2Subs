import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;

import '../security/media.dart';

class SubtitleStream {
  const SubtitleStream({
    required this.index,
    required this.codec,
    required this.language,
  });

  final int index;
  final String codec;
  final String language;
}

Future<String?> whichTool(String name) async {
  final command = Platform.isWindows ? 'where' : 'which';
  final lookup = Platform.isWindows && !name.endsWith('.exe') ? '$name.exe' : name;
  try {
    final result = await Process.run(command, [lookup]);
    if (result.exitCode != 0) {
      return null;
    }
    final line = result.stdout.toString().split(RegExp(r'\r?\n')).first.trim();
    if (line.isEmpty || !File(line).existsSync()) {
      return null;
    }
    return line;
  } catch (_) {
    return null;
  }
}

Future<List<SubtitleStream>> probeSubtitles(String inputPath) async {
  if (!isAllowedMediaPath(inputPath) || !File(inputPath).existsSync()) {
    return const [];
  }
  final ffprobe = await whichTool('ffprobe');
  if (ffprobe == null) {
    throw StateError('missing_ffprobe');
  }

  final result = await Process.run(ffprobe, [
    '-v',
    'error',
    '-select_streams',
    's',
    '-show_entries',
    'stream=index,codec_name:stream_tags=language',
    '-of',
    'json',
    inputPath,
  ]);
  if (result.exitCode != 0) {
    throw StateError(result.stderr.toString());
  }

  final decoded = jsonDecode(result.stdout.toString());
  if (decoded is! Map<String, dynamic>) {
    return const [];
  }
  final streams = decoded['streams'];
  if (streams is! List) {
    return const [];
  }

  return streams.whereType<Map>().map((stream) {
    final tags = stream['tags'];
    final language = tags is Map ? (tags['language'] ?? '').toString() : '';
    return SubtitleStream(
      index: int.tryParse('${stream['index']}') ?? 0,
      codec: (stream['codec_name'] ?? 'unknown').toString(),
      language: language,
    );
  }).toList();
}

Future<String> extractSubtitle({
  required String inputPath,
  required String outputDir,
  required int streamIndex,
}) async {
  if (!isAllowedMediaPath(inputPath) || !File(inputPath).existsSync()) {
    return 'invalid_input';
  }
  if (!isSafeOutputDirectory(outputDir) || !Directory(outputDir).existsSync()) {
    return 'invalid_output';
  }
  final ffmpeg = await whichTool('ffmpeg');
  if (ffmpeg == null) {
    return 'missing_ffmpeg';
  }

  final outputPath = path.join(
    outputDir,
    subtitleFileName(inputPath, suffix: 'stream$streamIndex'),
  );
  if (!path.isWithin(outputDir, outputPath)) {
    return 'invalid_output';
  }

  final result = await Process.run(ffmpeg, [
    '-y',
    '-i',
    inputPath,
    '-map',
    '0:$streamIndex',
    outputPath,
  ]);
  return result.exitCode == 0 ? '' : result.stderr.toString();
}

Future<String> transcribeWithWhisper({
  required String inputPath,
  required String outputDir,
}) async {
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

  final result = await Process.run(whisper, [
    inputPath,
    '--output_dir',
    outputDir,
    '--output_format',
    'srt',
  ]);
  return result.exitCode == 0 ? '' : result.stderr.toString();
}
