import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:html/parser.dart' as html;
import 'package:html/dom.dart' as dom;
import 'package:path/path.dart' as path;
import 'package:xml/xml.dart';

class EpubChapter {
  const EpubChapter(this.title, this.paragraphs);
  final String title;
  final List<String> paragraphs;
}

class EpubDocument {
  const EpubDocument(this.chapters);
  final List<EpubChapter> chapters;
  int get total => chapters.fold(0, (n, c) => n + c.paragraphs.length);
  double fraction(int chapter, int paragraph) {
    final before = chapters
        .take(chapter)
        .fold(0, (n, c) => n + c.paragraphs.length);
    return total == 0 ? 0 : (before + paragraph) / total;
  }
}

/// Text-only, reflowable, DRM-free EPUBs. Never extracts archive paths to disk
/// and never executes book HTML, JavaScript, or remote resources.
EpubDocument parseEpub(Uint8List bytes) {
  if (bytes.length > 30 * 1024 * 1024) {
    throw const FormatException('EPUB exceeds the 30 MB limit.');
  }
  final archive = ZipDecoder().decodeBytes(bytes, verify: false);
  if (archive.length > 3000 ||
      archive.files.fold<int>(0, (n, f) => n + f.size) > 60 * 1024 * 1024) {
    throw const FormatException('This EPUB is too large to read safely.');
  }
  final entries = {
    for (final f in archive.files) path.posix.normalize(f.name): f,
  };
  String read(String name) {
    final file = entries[name];
    if (file == null || !file.isFile) {
      throw FormatException('Missing EPUB resource: $name');
    }
    return utf8.decode(file.content as List<int>, allowMalformed: true);
  }

  if (read('mimetype').trim() != 'application/epub+zip') {
    throw const FormatException('Not a supported EPUB.');
  }
  if (entries.containsKey('META-INF/encryption.xml')) {
    throw const FormatException('Encrypted EPUBs are not supported.');
  }
  final container = XmlDocument.parse(read('META-INF/container.xml'));
  final root = container.descendants
      .whereType<XmlElement>()
      .where((e) => e.name.local == 'rootfile')
      .firstOrNull;
  final opf = root?.getAttribute('full-path');
  if (opf == null) {
    throw const FormatException('Missing EPUB package.');
  }
  final package = XmlDocument.parse(read(opf));
  if (package.descendants.whereType<XmlElement>().any(
    (e) =>
        e.getAttribute('property') == 'rendition:layout' &&
        e.innerText.trim() == 'pre-paginated',
  )) {
    throw const FormatException('Fixed-layout EPUBs are not supported.');
  }
  final items = {
    for (final e in package.descendants.whereType<XmlElement>().where(
      (e) => e.name.local == 'item',
    ))
      e.getAttribute('id'): e,
  };
  final chapters = <EpubChapter>[];
  for (final ref in package.descendants.whereType<XmlElement>().where(
    (e) => e.name.local == 'itemref' && e.getAttribute('linear') != 'no',
  )) {
    final item = items[ref.getAttribute('idref')];
    final href = item?.getAttribute('href');
    if (href == null ||
        ![
          'application/xhtml+xml',
          'text/html',
        ].contains(item?.getAttribute('media-type'))) {
      continue;
    }
    final resource = path.posix.normalize(
      path.posix.join(
        path.posix.dirname(opf),
        Uri.decodeComponent(href.split('#').first),
      ),
    );
    final doc = html.parse(read(resource));
    for (final element in doc.querySelectorAll(
      'script,style,nav,svg,iframe,object',
    )) {
      element.remove();
    }
    final paragraphs = <String>[];
    final nodes = doc.querySelectorAll('h1,h2,h3,h4,p,li,pre,blockquote');
    final blocks = nodes
        .where((node) => !_hasBlockParent(node))
        .map((e) => e.text);
    for (final raw in blocks.isEmpty ? [doc.body?.text ?? ''] : blocks) {
      var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
      while (text.length > 1400) {
        var split = text.lastIndexOf(' ', 1400);
        if (split < 500) {
          split = 1400;
        }
        paragraphs.add(text.substring(0, split));
        text = text.substring(split).trim();
      }
      if (text.isNotEmpty) {
        paragraphs.add(text);
      }
    }
    if (paragraphs.isNotEmpty) {
      final heading = doc.querySelector('h1,h2,h3')?.text.trim();
      chapters.add(
        EpubChapter(
          heading?.isNotEmpty == true
              ? heading!
              : 'Chapter ${chapters.length + 1}',
          paragraphs,
        ),
      );
    }
  }
  if (chapters.isEmpty) {
    throw const FormatException(
      'This EPUB contains no supported text chapters.',
    );
  }
  return EpubDocument(chapters);
}

bool _hasBlockParent(dom.Element element) {
  var parent = element.parent;
  while (parent != null) {
    if (['p', 'li', 'pre', 'blockquote'].contains(parent.localName)) {
      return true;
    }
    parent = parent.parent;
  }
  return false;
}
