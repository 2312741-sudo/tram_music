import 'package:flutter_test/flutter_test.dart';
import 'package:tram_music/services/upload_service.dart';
import 'package:tram_music/utils/format.dart';

void main() {
  test('formatBytes', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(512), '512 B');
    expect(formatBytes(150 * 1024 * 1024), '150.0 MB');
  });

  test('formatDuration', () {
    expect(formatDuration(null), '--:--');
    expect(formatDuration(const Duration(minutes: 3, seconds: 5)), '03:05');
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
  });

  test('guessTitleArtist tách "Ca sĩ - Tên bài"', () {
    expect(guessTitleArtist('Sơn Tùng - Lạc Trôi.mp3'), (
      'Lạc Trôi',
      'Sơn Tùng',
    ));
    expect(guessTitleArtist('cafe_acoustic_mix.flac'), (
      'cafe acoustic mix',
      '',
    ));
    expect(guessTitleArtist('A - B - C.m4a'), ('B - C', 'A'));
  });

  test('forEachLimited chạy hết, tối đa 3 việc cùng lúc', () async {
    var running = 0;
    var peak = 0;
    final done = <int>[];
    await forEachLimited(List.generate(7, (i) => i), 3, (i) async {
      running++;
      if (running > peak) peak = running;
      await Future<void>.delayed(Duration(milliseconds: 7 - i));
      running--;
      done.add(i);
    });
    expect(peak, 3);
    expect(done..sort(), [0, 1, 2, 3, 4, 5, 6]);
  });

  test('contentTypeFor', () {
    expect(contentTypeFor('MP3'), 'audio/mpeg');
    expect(contentTypeFor('flac'), 'audio/flac');
  });
}
