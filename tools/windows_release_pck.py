"""Read and verify the unencrypted packs produced by the pinned Windows export."""

import argparse
import hashlib
import json
import struct
from pathlib import Path
from typing import BinaryIO, NamedTuple


HEADER = struct.Struct("<4sIIIIIQQ")
UINT32 = struct.Struct("<I")
ENTRY = struct.Struct("<QQ16sI")
WINDOWS_FORMAT = (b"GDPC", 4, 4, 7, 1, 2)
CHUNK_SIZE = 2 * 1024 * 1024


class Member(NamedTuple):
    path: str
    offset: int
    size: int
    checksum: bytes


def read_exact(stream: BinaryIO, size: int) -> bytes:
    data = stream.read(size)
    if len(data) != size:
        raise ValueError("Truncated Windows PCK")
    return data


def read_directory(stream: BinaryIO) -> tuple[int, list[Member]]:
    """Return the pack size and every directory entry, including duplicate paths."""
    size = stream.seek(0, 2)
    stream.seek(0)
    *format_fields, base, directory = HEADER.unpack(read_exact(stream, HEADER.size))
    if tuple(format_fields) != WINDOWS_FORMAT:
        raise ValueError("Unsupported Windows PCK format")
    if not HEADER.size <= base <= directory < size:
        raise ValueError("Invalid Windows PCK directory bounds")

    stream.seek(directory)
    count, = UINT32.unpack(read_exact(stream, UINT32.size))
    if not 0 < count < 50000:
        raise ValueError("Invalid Windows PCK member count")

    members = []
    for _ in range(count):
        width, = UINT32.unpack(read_exact(stream, UINT32.size))
        if not 0 < width < 4096:
            raise ValueError("Invalid Windows PCK path length")
        relative_path = read_exact(stream, width).rstrip(b"\0").decode("utf-8").removeprefix("res://")
        offset, length, digest, flags = ENTRY.unpack(read_exact(stream, ENTRY.size))
        if not relative_path or flags or base + offset + length > directory:
            raise ValueError(f"Invalid Windows PCK member: {relative_path}")
        members.append(Member("res://" + relative_path, base + offset, length, digest))
    return size, members


def _consume(stream, count, whole_pack, checksum=None):
    while count:
        block = read_exact(stream, min(count, CHUNK_SIZE))
        whole_pack.update(block)
        if checksum is not None:
            checksum.update(block)
        count -= len(block)


def verify_pack(pack: Path) -> dict:
    """Verify stored checksums and hash the exact pack in a single payload pass."""
    with pack.open("rb") as stream:
        size, members = read_directory(stream)
        stream.seek(0)
        whole_pack = hashlib.sha256()
        last_range = None
        for member in sorted(members, key=lambda row: (row.offset, row.size)):
            position = stream.tell()
            blob_range = (member.offset, member.size, member.checksum)
            checksum = hashlib.md5(usedforsecurity=False)
            if member.size:
                if blob_range == last_range:
                    continue
                if member.offset < position:
                    raise ValueError(f"Overlapping Windows PCK member: {member.path}")
                _consume(stream, member.offset - position, whole_pack)
                _consume(stream, member.size, whole_pack, checksum)
                last_range = blob_range
            if checksum.digest() != member.checksum:
                raise ValueError(f"Windows PCK member digest differs: {member.path}")

        _consume(stream, size - stream.tell(), whole_pack)
        if stream.read(1):
            raise ValueError("Windows PCK grew during verification")
    return {"sha256": whole_pack.hexdigest(), "member_count": len(members),
            "verified_payload_bytes": sum(member.size for member in members)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    args = parser.parse_args()
    try:
        print(json.dumps(verify_pack(args.pack)))
    except (OSError, ValueError) as exc:
        parser.exit(1, f"WINDOWS PCK INTEGRITY FAIL: {exc}\n")


if __name__ == "__main__":
    main()
