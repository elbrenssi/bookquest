import 'dart:typed_data';

import 'package:test/test.dart';

import '../helpers/epub_fixture.dart';

import 'package:bookquest/features/reader/models/epub_document.dart';

void main() {
  test('EPUB spine order, entities, chapter text, and progress', () {
    final doc = parseEpub(fixture());
    expect(doc.chapters.map((c) => c.title), ['First', 'Second']);
    expect(doc.chapters.first.paragraphs, ['First', 'Hello & welcome.']);
    expect(doc.total, 4);
    expect(doc.fraction(1, 0), .5);
  });
  test('corrupt, encrypted and fixed-layout EPUBs fail clearly', () {
    expect(() => parseEpub(Uint8List.fromList([1, 2, 3])), throwsA(anything));
    expect(() => parseEpub(fixture(fixed: true)), throwsFormatException);
    expect(() => parseEpub(fixture(encrypted: true)), throwsFormatException);
  });
}
