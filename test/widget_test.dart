import 'package:flutter_test/flutter_test.dart';
import 'package:video2subs/security/media.dart';

void main() {
  test('accepts absolute media paths with allowed extensions', () {
    expect(isAllowedMediaPath('/tmp/clip.mp4'), isTrue);
    expect(isAllowedMediaPath('/tmp/clip.MP3'), isTrue);
  });

  test('rejects relative paths and unsupported files', () {
    expect(isAllowedMediaPath('clip.mp4'), isFalse);
    expect(isAllowedMediaPath('/tmp/notes.txt'), isFalse);
    expect(isAllowedMediaPath('/tmp/clip.mp4\x00.exe'), isFalse);
  });

  test('subtitle names cannot escape the output folder', () {
    final name = subtitleFileName('/tmp/My Video.mkv', suffix: 'stream2');
    expect(name.contains('/'), isFalse);
    expect(name.contains('..'), isFalse);
    expect(name.endsWith('.srt'), isTrue);
  });
}
