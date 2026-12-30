import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

Uint8List fixture({bool fixed = false, bool encrypted = false}) {
  final archive = Archive();
  void add(String name, String value) {
    final bytes = utf8.encode(value);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('mimetype', 'application/epub+zip');
  add(
    'META-INF/container.xml',
    '<container><rootfiles><rootfile full-path="OEBPS/content.opf"/></rootfiles></container>',
  );
  add(
    'OEBPS/content.opf',
    '''<package><metadata>${fixed ? '<meta property="rendition:layout">pre-paginated</meta>' : ''}</metadata>
    <manifest><item id="two" href="two.xhtml" media-type="application/xhtml+xml"/>
    <item id="one" href="one.xhtml" media-type="application/xhtml+xml"/></manifest>
    <spine><itemref idref="one"/><itemref idref="two"/></spine></package>''',
  );
  add(
    'OEBPS/one.xhtml',
    '<html><body><h1>First</h1><p>Hello &amp; welcome.</p><script>unsafe()</script></body></html>',
  );
  add(
    'OEBPS/two.xhtml',
    '<html><body><h1>Second</h1><p>Last paragraph.</p></body></html>',
  );
  if (encrypted) {
    add('META-INF/encryption.xml', '<encryption/>');
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}
