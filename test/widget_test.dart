import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:video2subs/io/tools.dart';
import 'package:video2subs/main.dart';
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

  test('bitmap subtitle codecs cannot convert to SRT', () {
    expect(isBitmapSubtitleCodec('hdmv_pgs_subtitle'), isTrue);
    expect(isBitmapSubtitleCodec('dvd_subtitle'), isTrue);
    expect(canExtractSubtitleToSrt('hdmv_pgs_subtitle'), isFalse);
    expect(canExtractSubtitleToSrt('dvd_subtitle'), isFalse);
    expect(canExtractSubtitleToSrt('subrip'), isTrue);
    expect(canExtractSubtitleToSrt('ass'), isTrue);
  });

  test('ffprobe JSON keeps tracks with missing tags and skips missing indexes', () {
    const json = '''
{
  "streams": [
    {"index": 2, "codec_name": "subrip", "tags": {}},
    {"codec_name": "hdmv_pgs_subtitle"},
    {"index": 4, "codec_name": "dvd_subtitle", "tags": {"LANGUAGE": "eng"}}
  ]
}
''';
    final streams = parseFfprobeSubtitleJson(json);
    expect(streams.length, 2);
    expect(streams[0].index, 2);
    expect(streams[0].language, '');
    expect(streams[0].canExtractToSrt, isTrue);
    expect(streams[1].index, 4);
    expect(streams[1].language, 'eng');
    expect(streams[1].isBitmap, isTrue);
    expect(streams[1].canExtractToSrt, isFalse);
  });

  test('extract arguments request SRT and do not overwrite', () {
    final args = buildExtractArguments(
      inputPath: '/tmp/My Video.mkv',
      outputPath: '/tmp/out.srt',
      streamIndex: 3,
    );
    expect(args, containsAllInOrder(['-i', '/tmp/My Video.mkv', '-map', '0:3', '-c:s', 'srt']));
    expect(args.contains('-n'), isTrue);
    expect(args.contains('-y'), isFalse);
  });

  test('whisper arguments keep language, output dir, and a path separator', () {
    final args = buildWhisperArguments(
      inputPath: '/tmp/clip.mp4',
      outputDir: '/tmp/out',
      language: 'zh',
    );
    expect(args, containsAllInOrder(['--output_dir', '/tmp/out', '--output_format', 'srt', '--language', 'zh', '--', '/tmp/clip.mp4']));
  });

  test('unique subtitle path does not reuse an existing file', () {
    final dir = Directory.systemTemp.createTempSync('video2subs-unique');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/clip.srt').writeAsStringSync('a');
    final next = uniqueOutputPath(dir.path, 'clip.srt');
    expect(next.endsWith('clip-2.srt'), isTrue);
  });

  testWidgets('home page shows Traditional Chinese by default', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const Video2SubsApp());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('選擇影音檔'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pump();
    expect(find.text('Choose media file'), findsOneWidget);
  });
}
