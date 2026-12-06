"""Entfernt Emoji-fähige Zeichen aus der cmap der gebündelten Inter-Schnitte.

Inter enthält einfarbige Glyphen für ein paar Zeichen, die auch Emojis sind
(❤ U+2764, ☀, ⚠, ▶ …). Flutter nimmt pro Zeichen die erste Schrift, die es
kennt — mit Inter als App-Schrift erscheint „❤️“ deshalb als schwarzes Herz,
auch mit Variation Selector 16. Ohne cmap-Eintrag fällt das Zeichen auf die
Emoji-Schrift zurück (Android: System, Web: Noto Color Emoji aus web/fonts).

Nur die Zeichentabelle wird geändert (Glyphen bleiben, sind nur nicht mehr
erreichbar). Idempotent; ohne Fremdpakete.

Aufruf (aus guardian_app/):  python tool/strip_font_emoji.py assets/fonts/Inter-*.ttf
"""

import struct
import sys

# Zeichen mit Emoji-Darstellung, die Inter abdeckt. ©/®/™ und die einfachen
# Pfeile ←↑→↓ bleiben — die werden fast immer als Text benutzt.
STRIP = {
    0x203C, 0x2049,                  # ‼ ⁉
    0x2194, 0x2195, 0x2196, 0x2197, 0x2198, 0x2199,  # ↔ ↕ ↖ ↗ ↘ ↙
    0x21A9, 0x21AA,                  # ↩ ↪
    0x23CF,                          # ⏏
    0x24C2,                          # Ⓜ
    0x25AA, 0x25B6, 0x25C0,          # ▪ ▶ ◀
    0x2600,                          # ☀
    0x2665,                          # ♥
    0x26A0,                          # ⚠
    0x2764,                          # ❤
    0x2B06, 0x2B1C,                  # ⬆ ⬜
}


def checksum(b):
    b = b + b'\0' * (-len(b) % 4)
    return sum(struct.unpack('>%dI' % (len(b) // 4), b)) & 0xFFFFFFFF


def read_tables(data):
    num = struct.unpack('>H', data[4:6])[0]
    out = {}
    for i in range(num):
        tag, _, off, ln = struct.unpack('>4sIII', data[12 + 16 * i:28 + 16 * i])
        out[tag] = data[off:off + ln]
    return out


def read_cmap(cmap):
    """cp -> gid aus dem Format-12-Subtable (enthält alles, auch BMP)."""
    num = struct.unpack('>H', cmap[2:4])[0]
    for i in range(num):
        pid, eid, off = struct.unpack('>HHI', cmap[4 + 8 * i:12 + 8 * i])
        if struct.unpack('>H', cmap[off:off + 2])[0] == 12:
            ng = struct.unpack('>I', cmap[off + 12:off + 16])[0]
            m = {}
            for g in range(ng):
                s, e, gid = struct.unpack(
                    '>III', cmap[off + 16 + 12 * g:off + 28 + 12 * g])
                for k in range(s, e + 1):
                    m[k] = gid + k - s
            return m
    raise SystemExit('kein Format-12-cmap')


def runs(m):
    """Fortlaufende Bereiche, in denen cp und gid gemeinsam um 1 steigen."""
    out = []
    for cp in sorted(m):
        if out and cp == out[-1][1] + 1 and m[cp] == out[-1][2] + cp - out[-1][0]:
            out[-1][1] = cp
        else:
            out.append([cp, cp, m[cp]])
    return out


def format4(m):
    bmp = {k: v for k, v in m.items() if k <= 0xFFFF}
    segs = [(s, e, (g - s) & 0xFFFF) for s, e, g in runs(bmp)]
    segs.append((0xFFFF, 0xFFFF, 1))
    n = len(segs)
    sr = 2 * (1 << (n.bit_length() - 1))
    body = struct.pack('>HHHH', 2 * n, sr, (sr // 2).bit_length() - 1, 2 * n - sr)
    body += b''.join(struct.pack('>H', e) for _, e, _ in segs) + b'\0\0'
    body += b''.join(struct.pack('>H', s) for s, _, _ in segs)
    body += b''.join(struct.pack('>H', d) for _, _, d in segs)
    body += b'\0\0' * n
    length = 6 + len(body)
    if length > 0xFFFF:
        raise SystemExit('Format 4 zu groß')
    return struct.pack('>HHH', 4, length, 0) + body


def format12(m):
    groups = runs(m)
    body = b''.join(struct.pack('>III', s, e, g) for s, e, g in groups)
    return struct.pack('>HHIII', 12, 0, 16 + len(body), 0, len(groups)) + body


def build_cmap(m):
    f4, f12 = format4(m), format12(m)
    hdr = 4 + 8 * 4
    o4, o12 = hdr, hdr + len(f4)
    recs = [(0, 3, o4), (0, 4, o12), (3, 1, o4), (3, 10, o12)]
    return (struct.pack('>HH', 0, len(recs))
            + b''.join(struct.pack('>HHI', *r) for r in recs) + f4 + f12)


def build_font(sfnt_version, tables):
    tags = sorted(tables)
    n = len(tags)
    sr = 16 * (1 << (n.bit_length() - 1))
    head = struct.pack('>IHHHH', sfnt_version, n, sr, (sr // 16).bit_length() - 1,
                       16 * n - sr)
    off = 12 + 16 * n
    dirs, blobs = b'', b''
    for t in tags:
        b = tables[t]
        if t == b'head':
            b = b[:8] + b'\0\0\0\0' + b[12:]
        dirs += struct.pack('>4sIII', t, checksum(b), off + len(blobs), len(b))
        blobs += b + b'\0' * (-len(b) % 4)
    font = bytearray(head + dirs + blobs)
    # head.checkSumAdjustment
    hoff = struct.unpack('>I', dirs[16 * tags.index(b'head') + 8:][:4])[0]
    adj = (0xB1B0AFBA - checksum(bytes(font))) & 0xFFFFFFFF
    font[hoff + 8:hoff + 12] = struct.pack('>I', adj)
    return bytes(font)


def main(paths):
    for p in paths:
        data = open(p, 'rb').read()
        tables = read_tables(data)
        m = read_cmap(tables[b'cmap'])
        hit = sorted(STRIP & m.keys())
        if not hit:
            print('unverändert', p)
            continue
        for cp in hit:
            del m[cp]
        tables[b'cmap'] = build_cmap(m)
        out = build_font(struct.unpack('>I', data[:4])[0], tables)
        assert read_cmap(read_tables(out)[b'cmap']) == m
        open(p, 'wb').write(out)
        print('entfernt', len(hit), 'Zeichen aus', p)


if __name__ == '__main__':
    main(sys.argv[1:])
