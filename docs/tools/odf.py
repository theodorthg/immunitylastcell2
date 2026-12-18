"""Minimaler OpenDocument-Writer (nur Python-Standardbibliothek).

Erzeugt .odt (Text) und .odp (Präsentation) als ZIP mit mimetype,
manifest, styles.xml, content.xml und eingebetteten Bildern/Medien.
"""
import struct
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape

NS = (
    'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" '
    'xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" '
    'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
    'xmlns:xlink="http://www.w3.org/1999/xlink" '
    'xmlns:dc="http://purl.org/dc/elements/1.1/" '
    'xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0" '
    'xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0" '
    'xmlns:presentation="urn:oasis:names:tc:opendocument:xmlns:presentation:1.0" '
    'xmlns:smil="urn:oasis:names:tc:opendocument:xmlns:smil-compatible:1.0" '
    'xmlns:anim="urn:oasis:names:tc:opendocument:xmlns:animation:1.0" '
    'office:version="1.3"'
)


def png_size(path):
    with open(path, 'rb') as f:
        head = f.read(24)
    w, h = struct.unpack('>II', head[16:24])
    return w, h


def text_runs(s):
    """Text -> ODF-Inhalt: Leerzeichenfolgen, Tabs und Zeilenumbrüche erhalten."""
    out = []
    for li, line in enumerate(s.split('\n')):
        if li:
            out.append('<text:line-break/>')
        i = 0
        while i < len(line):
            ch = line[i]
            if ch == ' ':
                j = i
                while j < len(line) and line[j] == ' ':
                    j += 1
                n = j - i
                if i == 0:
                    out.append(f'<text:s text:c="{n}"/>')
                elif n == 1:
                    out.append(' ')
                else:
                    out.append(f' <text:s text:c="{n - 1}"/>')
                i = j
            elif ch == '\t':
                out.append('<text:tab/>')
                i += 1
            else:
                j = i
                while j < len(line) and line[j] not in ' \t':
                    j += 1
                out.append(escape(line[i:j]))
                i = j
    return ''.join(out)


def write_package(path, mimetype, styles_xml, content_xml, files, meta_title):
    """files: Liste (Name im Paket, lokaler Pfad, Media-Type)."""
    path = Path(path)
    manifest = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">',
        f' <manifest:file-entry manifest:full-path="/" manifest:version="1.3" manifest:media-type="{mimetype}"/>',
        ' <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>',
        ' <manifest:file-entry manifest:full-path="styles.xml" manifest:media-type="text/xml"/>',
        ' <manifest:file-entry manifest:full-path="meta.xml" manifest:media-type="text/xml"/>',
    ]
    for name, _, mt in files:
        manifest.append(f' <manifest:file-entry manifest:full-path="{name}" manifest:media-type="{mt}"/>')
    manifest.append('</manifest:manifest>')
    meta = (f'<?xml version="1.0" encoding="UTF-8"?><office:document-meta {NS}><office:meta>'
            f'<dc:title>{escape(meta_title)}</dc:title><meta:generator>make_docs.py</meta:generator>'
            '<dc:language>de-DE</dc:language></office:meta></office:document-meta>')
    with zipfile.ZipFile(path, 'w') as z:
        z.writestr(zipfile.ZipInfo('mimetype'), mimetype, compress_type=zipfile.ZIP_STORED)
        z.writestr('META-INF/manifest.xml', '\n'.join(manifest), compress_type=zipfile.ZIP_DEFLATED)
        z.writestr('meta.xml', meta, compress_type=zipfile.ZIP_DEFLATED)
        z.writestr('styles.xml', styles_xml, compress_type=zipfile.ZIP_DEFLATED)
        z.writestr('content.xml', content_xml, compress_type=zipfile.ZIP_DEFLATED)
        for name, local, mt in files:
            ctype = zipfile.ZIP_STORED if mt.startswith(('video', 'image/png')) else zipfile.ZIP_DEFLATED
            z.write(local, name, compress_type=ctype)
