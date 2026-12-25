/// Opens .gz files. Pure Dart, so the same code runs on a phone and in a
/// browser. RFC 1951 and 1952.
library;

import 'dart:typed_data';

Uint8List gunzip(Uint8List gz) {
  if (gz.length < 18 || gz[0] != 0x1f || gz[1] != 0x8b || gz[2] != 8) {
    throw const FormatException('Not a gzip file');
  }
  final int flags = gz[3];
  int at = 10;
  if (flags & 4 != 0) at += 2 + gz[at] + (gz[at + 1] << 8);
  for (final int bit in <int>[8, 16]) {
    if (flags & bit == 0) continue;
    while (gz[at++] != 0) {}
  }
  if (flags & 2 != 0) at += 2;
  final int e = gz.length - 4;
  final int size = gz[e] | gz[e + 1] << 8 | gz[e + 2] << 16 | gz[e + 3] << 24;
  return _Inflate(gz, at, size).run();
}

class _Huffman {
  _Huffman(List<int> lengths) : symbol = Uint16List(lengths.length) {
    for (final int l in lengths) {
      count[l]++;
    }
    count[0] = 0;
    final List<int> offs = List<int>.filled(17, 0);
    for (int i = 1; i < 16; i++) {
      offs[i + 1] = offs[i] + count[i];
    }
    for (int s = 0; s < lengths.length; s++) {
      if (lengths[s] != 0) symbol[offs[lengths[s]]++] = s;
    }
    // Codes up to nine bits are looked up in one step.
    int code = 0, index = 0;
    for (int len = 1; len <= 9; len++) {
      for (int i = 0; i < count[len]; i++, code++, index++) {
        int rev = 0;
        for (int b = 0; b < len; b++) {
          if (code & (1 << b) != 0) rev |= 1 << (len - 1 - b);
        }
        for (int k = rev; k < 512; k += 1 << len) {
          quick[k] = symbol[index] << 4 | len;
        }
      }
      code <<= 1;
    }
  }
  final Uint16List count = Uint16List(17), symbol;
  final Uint16List quick = Uint16List(512);
}

class _Inflate {
  _Inflate(this.src, this.at, int size) : out = Uint8List(size);
  final Uint8List src;
  Uint8List out;
  int at, n = 0, bits = 0, have = 0;

  static const List<int> _len = <int>[
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    13,
    15,
    17,
    19,
    23,
    27,
    31,
    35,
    43,
    51,
    59,
    67,
    83,
    99,
    115,
    131,
    163,
    195,
    227,
    258,
  ];
  static const List<int> _lenX = <int>[
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    1,
    1,
    1,
    1,
    2,
    2,
    2,
    2,
    3,
    3,
    3,
    3,
    4,
    4,
    4,
    4,
    5,
    5,
    5,
    5,
    0,
  ];
  static const List<int> _dist = <int>[
    1,
    2,
    3,
    4,
    5,
    7,
    9,
    13,
    17,
    25,
    33,
    49,
    65,
    97,
    129,
    193,
    257,
    385,
    513,
    769,
    1025,
    1537,
    2049,
    3073,
    4097,
    6145,
    8193,
    12289,
    16385,
    24577,
  ];
  static const List<int> _distX = <int>[
    0,
    0,
    0,
    0,
    1,
    1,
    2,
    2,
    3,
    3,
    4,
    4,
    5,
    5,
    6,
    6,
    7,
    7,
    8,
    8,
    9,
    9,
    10,
    10,
    11,
    11,
    12,
    12,
    13,
    13,
  ];
  static const List<int> _order = <int>[
    16,
    17,
    18,
    0,
    8,
    7,
    9,
    6,
    10,
    5,
    11,
    4,
    12,
    3,
    13,
    2,
    14,
    1,
    15,
  ];

  void _need(int k) {
    while (have < k) {
      bits |= (at < src.length ? src[at++] : 0) << have;
      have += 8;
    }
  }

  int _take(int k) {
    if (k == 0) return 0;
    _need(k);
    final int v = bits & ((1 << k) - 1);
    bits >>= k;
    have -= k;
    return v;
  }

  int _symbol(_Huffman h) {
    _need(15);
    final int q = h.quick[bits & 511];
    if (q != 0) {
      bits >>= q & 15;
      have -= q & 15;
      return q >> 4;
    }
    int code = 0, first = 0, index = 0;
    for (int len = 1; len <= 15; len++) {
      code |= (bits >> (len - 1)) & 1;
      final int c = h.count[len];
      if (code - c < first) {
        bits >>= len;
        have -= len;
        return h.symbol[index + (code - first)];
      }
      index += c;
      first = (first + c) << 1;
      code <<= 1;
    }
    throw const FormatException('Damaged file');
  }

  void _put(int b) {
    if (n == out.length) out = Uint8List(n * 2 + 1024)..setRange(0, n, out);
    out[n++] = b;
  }

  Uint8List run() {
    bool last;
    do {
      last = _take(1) == 1;
      switch (_take(2)) {
        case 0:
          bits = 0;
          // Whole bytes already read ahead go back.
          at -= have ~/ 8;
          have = 0;
          final int len = src[at] | src[at + 1] << 8;
          at += 4;
          for (int i = 0; i < len; i++) {
            _put(src[at++]);
          }
        case 1:
          _block(
            _Huffman(<int>[
              for (int i = 0; i < 288; i++)
                i < 144
                    ? 8
                    : i < 256
                    ? 9
                    : i < 280
                    ? 7
                    : 8,
            ]),
            _Huffman(List<int>.filled(30, 5)),
          );
        case 2:
          final int lit = _take(5) + 257,
              dist = _take(5) + 1,
              codes = _take(4) + 4;
          final List<int> l = List<int>.filled(19, 0);
          for (int i = 0; i < codes; i++) {
            l[_order[i]] = _take(3);
          }
          final _Huffman h = _Huffman(l);
          final List<int> all = <int>[];
          while (all.length < lit + dist) {
            final int s = _symbol(h);
            if (s < 16) {
              all.add(s);
            } else {
              final int v = s == 16 ? all.last : 0;
              for (
                int r = s == 16
                    ? 3 + _take(2)
                    : s == 17
                    ? 3 + _take(3)
                    : 11 + _take(7);
                r > 0;
                r--
              ) {
                all.add(v);
              }
            }
          }
          _block(_Huffman(all.sublist(0, lit)), _Huffman(all.sublist(lit)));
        default:
          throw const FormatException('Damaged file');
      }
    } while (!last);
    return n == out.length ? out : Uint8List.sublistView(out, 0, n);
  }

  void _block(_Huffman lit, _Huffman dist) {
    while (true) {
      final int s = _symbol(lit);
      if (s < 256) {
        _put(s);
      } else if (s == 256) {
        return;
      } else {
        final int len = _len[s - 257] + _take(_lenX[s - 257]);
        final int d = _symbol(dist);
        int from = n - _dist[d] - _take(_distX[d]);
        if (from < 0) throw const FormatException('Damaged file');
        for (int i = 0; i < len; i++) {
          _put(out[from++]);
        }
      }
    }
  }
}
