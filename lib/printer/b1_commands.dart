// Packet layouts for the NIIMBOT B1 are ported from niimbluelib
// (https://github.com/MultiMote/niimbluelib), packet_generator.ts and
// B1PrintTask.ts.
//
// MIT License — Copyright (c) 2024 MultiMote
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions: The above copyright
// notice and this permission notice shall be included in all copies or
// substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS",
// WITHOUT WARRANTY OF ANY KIND.

import 'dart:typed_data';

import 'packet.dart';

List<int> _u16(int v) => [(v >> 8) & 0xFF, v & 0xFF];

/// B1 print head width in pixels (203 dpi, 48 mm).
const int b1PrintheadPixels = 384;

abstract final class B1Commands {
  /// Request command → expected response command. Commands absent from the
  /// map (0x84, 0x85) are one-way. A `null` value means "any reply".
  static const Map<int, int?> responseFor = {
    0xC1: 0xC2,
    0x21: 0x31,
    0x23: 0x33,
    0x01: 0x02,
    0x03: 0x04,
    0x13: 0x14,
    0xE3: 0xE4,
    0xA3: 0xB3,
    0xF3: 0xF4,
    0xDC: null,
  };

  static NiimbotPacket connect() => NiimbotPacket(0xC1, [1]);
  static NiimbotPacket heartbeat() => NiimbotPacket(0xDC, [1]);
  static NiimbotPacket setDensity(int v) => NiimbotPacket(0x21, [v]);
  static NiimbotPacket setLabelType(int v) => NiimbotPacket(0x23, [v]);

  /// 7-byte PrintStart: u16 total pages, 4 zero bytes, page color (0 = single).
  static NiimbotPacket printStart(int totalPages) =>
      NiimbotPacket(0x01, [..._u16(totalPages), 0, 0, 0, 0, 0]);

  static NiimbotPacket pageStart() => NiimbotPacket(0x03, [1]);

  static NiimbotPacket setPageSize(int rows, int cols, int copies) =>
      NiimbotPacket(0x13, [..._u16(rows), ..._u16(cols), ..._u16(copies)]);

  static NiimbotPacket emptyRows(int pos, int count) =>
      NiimbotPacket(0x84, [..._u16(pos), count]);

  /// 0x85 bitmap row with niimbluelib "split" pixel counts: the print head is
  /// divided into three chunks of [b1PrintheadPixels]/24 bytes and each count
  /// byte holds the number of black pixels in its chunk.
  static NiimbotPacket bitmapRow(int pos, int repeat, Uint8List data) {
    const chunk = b1PrintheadPixels ~/ 8 ~/ 3;
    final counts = [0, 0, 0];
    for (var i = 0; i < data.length; i++) {
      final idx = i ~/ chunk;
      if (idx > 2) break;
      var v = data[i];
      while (v != 0) {
        counts[idx] += v & 1;
        v >>= 1;
      }
    }
    return NiimbotPacket(0x85, [..._u16(pos), ...counts, repeat, ...data]);
  }

  static NiimbotPacket pageEnd() => NiimbotPacket(0xE3, [1]);
  static NiimbotPacket printStatus() => NiimbotPacket(0xA3, [1]);
  static NiimbotPacket printEnd() => NiimbotPacket(0xF3, [1]);
}
