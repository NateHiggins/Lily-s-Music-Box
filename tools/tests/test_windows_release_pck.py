import hashlib
from pathlib import Path
import struct
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from windows_release_pck import verify_pack


def member_record(path, contents, offset):
    encoded = path.encode("utf-8") + b"\0"
    digest = hashlib.md5(contents, usedforsecurity=False).digest()
    return struct.pack("<I", len(encoded)) + encoded + struct.pack("<QQ16sI", offset, len(contents), digest, 0)


class WindowsReleasePckTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.pack = Path(temporary.name) / "export.pck"

    def write_pack(self, payload, entries):
        base = 48
        directory = base + len(payload)
        header = struct.pack("<4sIIIIIQQ", b"GDPC", 4, 4, 7, 1, 2, base, directory)
        contents = header.ljust(base, b"\0") + payload + struct.pack("<I", len(entries)) + b"".join(entries)
        self.pack.write_bytes(contents)
        return contents

    def test_sequential_digest_includes_padding_and_directory(self):
        data = self.write_pack(b"abc\0\0defg", [
            member_record("res://file", b"defg", 5),
            member_record("file", b"abc", 0),
            member_record("another_name", b"abc", 0),
            member_record("empty", b"", 1),
        ])
        result = verify_pack(self.pack)
        self.assertEqual(result, {"sha256": hashlib.sha256(data).hexdigest(),
                                  "member_count": 4, "verified_payload_bytes": 10})

    def test_corrupt_payload_fails_even_with_a_valid_directory(self):
        self.write_pack(b"bad", [member_record("broken", b"abc", 0)])
        with self.assertRaisesRegex(ValueError, "digest differs: res://broken"):
            verify_pack(self.pack)

    def test_payload_cannot_extend_into_directory(self):
        self.write_pack(b"abc", [member_record("too_large", b"abc", 1)])
        with self.assertRaisesRegex(ValueError, "Invalid Windows PCK member"):
            verify_pack(self.pack)

    def test_partly_overlapping_member_is_rejected(self):
        self.write_pack(b"abcdef", [
            member_record("first", b"abc", 0),
            member_record("second", b"bcd", 1),
        ])
        with self.assertRaisesRegex(ValueError, "Overlapping Windows PCK member"):
            verify_pack(self.pack)
