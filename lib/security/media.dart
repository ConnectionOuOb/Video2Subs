import 'dart:io';

import 'package:path/path.dart' as path;

const allowedMediaExtensions = <String>{
  'mp4',
  'mkv',
  'avi',
  'mov',
  'webm',
  'm4a',
  'mp3',
  'wav',
  'flac',
  'aac',
  'ogg',
};

const bitmapSubtitleCodecs = <String>{
  'hdmv_pgs_subtitle',
  'dvd_subtitle',
  'dvdsub',
  'dvb_subtitle',
  'dvbsub',
  'xsub',
};

const textSubtitleCodecs = <String>{
  'subrip',
  'srt',
  'ass',
  'ssa',
  'webvtt',
  'vtt',
  'mov_text',
  'text',
  'subviewer',
  'subviewer1',
  'microdvd',
  'mpl2',
  'sami',
  'realtext',
  'stl',
  'jacosub',
  'pjs',
  'vplayer',
  'ttml',
};

bool isAllowedMediaPath(String filePath) {
  if (filePath.trim().isEmpty || filePath.contains('\x00')) {
    return false;
  }
  if (!path.isAbsolute(filePath)) {
    return false;
  }
  final normalized = path.normalize(filePath);
  if (!path.isAbsolute(normalized)) {
    return false;
  }
  final ext = path.extension(normalized).replaceFirst('.', '').toLowerCase();
  return allowedMediaExtensions.contains(ext);
}

bool isSafeOutputDirectory(String directory) {
  if (directory.trim().isEmpty || directory.contains('\x00')) {
    return false;
  }
  if (!path.isAbsolute(directory)) {
    return false;
  }
  return path.isAbsolute(path.normalize(directory));
}

bool isBitmapSubtitleCodec(String codec) {
  return bitmapSubtitleCodecs.contains(codec.trim().toLowerCase());
}

bool canExtractSubtitleToSrt(String codec) {
  final normalized = codec.trim().toLowerCase();
  if (normalized.isEmpty) {
    return false;
  }
  if (isBitmapSubtitleCodec(normalized)) {
    return false;
  }
  return true;
}

String subtitleFileName(String inputPath, {String suffix = 'subs', String ext = 'srt'}) {
  final base = path.basenameWithoutExtension(inputPath).replaceAll(RegExp(r'[^\w.\-]+'), '_');
  final safeBase = base.isEmpty ? 'media' : base;
  final safeSuffix = suffix.replaceAll(RegExp(r'[^\w.\-]+'), '_');
  final safeExt = ext.replaceAll(RegExp(r'[^\w]'), '');
  return path.basename('$safeBase.$safeSuffix.$safeExt');
}

String uniqueOutputPath(String directory, String fileName) {
  final safeName = path.basename(fileName);
  var candidate = path.join(directory, safeName);
  if (!File(candidate).existsSync()) {
    return candidate;
  }
  final stem = path.basenameWithoutExtension(safeName);
  final ext = path.extension(safeName);
  var index = 2;
  while (true) {
    candidate = path.join(directory, '$stem-$index$ext');
    if (!File(candidate).existsSync()) {
      return candidate;
    }
    index += 1;
  }
}

String languageFromTags(dynamic tags) {
  if (tags is! Map) {
    return '';
  }
  final value = tags['language'] ?? tags['LANGUAGE'] ?? tags['lang'];
  return value?.toString() ?? '';
}
