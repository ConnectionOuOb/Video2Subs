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

bool isAllowedMediaPath(String filePath) {
  if (filePath.trim().isEmpty || filePath.contains('\x00')) {
    return false;
  }
  if (!path.isAbsolute(filePath)) {
    return false;
  }
  final ext = path.extension(filePath).replaceFirst('.', '').toLowerCase();
  return allowedMediaExtensions.contains(ext);
}

bool isSafeOutputDirectory(String directory) {
  return directory.trim().isNotEmpty &&
      !directory.contains('\x00') &&
      path.isAbsolute(directory);
}

String subtitleFileName(String inputPath, {String suffix = 'subs', String ext = 'srt'}) {
  final base = path.basenameWithoutExtension(inputPath).replaceAll(RegExp(r'[^\w.\-]+'), '_');
  final safeBase = base.isEmpty ? 'media' : base;
  final safeExt = ext.replaceAll(RegExp(r'[^\w]'), '');
  return path.basename('$safeBase.$suffix.$safeExt');
}
