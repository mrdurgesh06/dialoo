import 'package:dialoo/core/media/feature_media.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('draft attachments recognize supported image and video filenames', () {
    expect(DraftAttachments.contentType('portfolio.JPEG'), 'image/jpeg');
    expect(DraftAttachments.contentType('review.webp'), 'image/webp');
    expect(DraftAttachments.contentType('evidence.mp4'), 'video/mp4');
    expect(DraftAttachments.contentType('photo.png.exe'), isNull);
  });
}
