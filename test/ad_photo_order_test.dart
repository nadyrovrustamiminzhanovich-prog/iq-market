import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqmarket/models/ad_photo_entry.dart';

void main() {
  group('AdPhotoOrderHelper', () {
    test('reorder handles left-to-right and right-to-left moves safely', () {
      final items = ['a', 'b', 'c', 'd'];

      // Flutter ReorderableListView: moving index 0 past index 2 passes newIndex = 3
      expect(AdPhotoOrderHelper.reorder(items, 0, 3), ['b', 'c', 'a', 'd']);

      // Moving index 3 to index 1
      expect(AdPhotoOrderHelper.reorder(items, 3, 1), ['a', 'd', 'b', 'c']);

      // Out-of-bounds safety
      expect(AdPhotoOrderHelper.reorder(items, -1, 2), items);
      expect(AdPhotoOrderHelper.reorder(items, 1, 99), items);
    });

    test('moveToFront promotes selected photo to index 0 (cover)', () {
      final items = ['p0', 'p1', 'p2'];
      expect(AdPhotoOrderHelper.moveToFront(items, 2), ['p2', 'p0', 'p1']);
      expect(AdPhotoOrderHelper.moveToFront(items, 0), ['p0', 'p1', 'p2']);
      expect(AdPhotoOrderHelper.moveToFront(items, 10), ['p0', 'p1', 'p2']);
    });

    test('buildOrderedSlots & mergeOrderedImages preserve interleaved new/existing order', () {
      final photos = [
        AdPhotoEntry.local(File('/tmp/new_cover.jpg')),
        const AdPhotoEntry.network('https://cdn/old_1.jpg'),
        AdPhotoEntry.local(File('/tmp/new_second.jpg')),
        const AdPhotoEntry.network('https://cdn/old_2.jpg'),
      ];

      final slots = AdPhotoOrderHelper.buildOrderedSlots(photos);
      expect(slots, [
        'new:0',
        'net:https://cdn/old_1.jpg',
        'new:1',
        'net:https://cdn/old_2.jpg',
      ]);

      final merged = AdPhotoOrderHelper.mergeOrderedImages(
        orderedSlots: slots,
        existingImages: ['https://cdn/old_1.jpg', 'https://cdn/old_2.jpg'],
        uploadedNewUrls: ['https://cdn/uploaded_0.jpg', 'https://cdn/uploaded_1.jpg'],
      );

      expect(merged, [
        'https://cdn/uploaded_0.jpg',
        'https://cdn/old_1.jpg',
        'https://cdn/uploaded_1.jpg',
        'https://cdn/old_2.jpg',
      ]);
    });

    test('mergeOrderedImages stays backwards-compatible and keeps video thumbnail', () {
      expect(
        AdPhotoOrderHelper.mergeOrderedImages(
          orderedSlots: null,
          existingImages: ['https://cdn/old.jpg'],
          uploadedNewUrls: ['https://cdn/new.jpg'],
        ),
        ['https://cdn/old.jpg', 'https://cdn/new.jpg'],
      );

      expect(
        AdPhotoOrderHelper.mergeOrderedImages(
          orderedSlots: const [],
          existingImages: null,
          uploadedNewUrls: ['https://cdn/video_thumb.jpg'],
        ),
        ['https://cdn/video_thumb.jpg'],
      );
    });
  });
}
