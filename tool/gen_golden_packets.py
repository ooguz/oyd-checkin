#!/usr/bin/env python3
"""Generate reference NIIMBOT frames using the desktop app's framing.

``send_packet`` below is copied verbatim (minus pyserial) from
ooguz/niimbot-printer src/niimbot_printer/printer.py. Run from the repo root:

    python3 tool/gen_golden_packets.py
"""
import io
import json
import struct
from pathlib import Path


def send_packet(port, cmd: int, payload: bytes) -> None:
    packet = bytes([0x55, 0x55, cmd, len(payload)]) + payload
    cks = 0
    for b in packet[2:]:
        cks ^= b
    packet += bytes([cks, 0xAA, 0xAA])
    port.write(packet)


def frame(cmd: int, payload: bytes) -> str:
    buf = io.BytesIO()
    send_packet(buf, cmd, payload)
    return buf.getvalue().hex()


GOLDEN = {
    "density3": frame(0x21, bytes([3])),
    "labelType1": frame(0x23, bytes([1])),
    "printStart1": frame(0x01, struct.pack(">HIB", 1, 0, 0)),
    "pageSize240x384x1": frame(0x13, struct.pack(">HHH", 240, 384, 1)),
    "emptyRows10x5": frame(0x84, struct.pack(">HB", 10, 5)),
}

if __name__ == "__main__":
    out = Path(__file__).resolve().parent.parent / "test" / "fixtures" / "golden_packets.json"
    out.write_text(json.dumps(GOLDEN, indent=2) + "\n", encoding="utf-8")
    print(out.read_text())
