import pathlib
import plistlib
import stat
import struct
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "Tools"))
from extract_ipa import extract


class IPAExtractionTests(unittest.TestCase):
    def stage(self, *, extra=None, executable="YouTube", version="21.47.6", cryptid=0):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            stage = root / "stage"
            stage.mkdir()
            main = struct.pack("<IiiIIIII", 0xFEEDFACF, 0x0100000C, 0, 2, 1, 24, 0, 0)
            encryption = struct.pack("<6I", 0x2C, 24, 0, 0, cryptid, 0)
            with zipfile.ZipFile(root / "test.ipa", "w") as archive:
                archive.writestr("Payload/YouTube.app/YouTube", main + encryption)
                archive.writestr("Payload/YouTube.app/Info.plist", plistlib.dumps({
                    "CFBundleIdentifier": "com.google.ios.youtube",
                    "CFBundleShortVersionString": version, "MinimumOSVersion": "17.0",
                    "CFBundleExecutable": executable,
                }))
                if extra:
                    archive.writestr(extra, b"")
            extract(root / "test.ipa", stage, "21.47.6")
            self.assertTrue((stage / "Payload/YouTube.app/YouTube").is_file())

    def test_valid(self):
        self.stage()

    def test_requires_matching_decrypted_base(self):
        for kwargs in ({"version": "21.33.6"}, {"cryptid": 1}, {"executable": "../YouTube"}):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                self.stage(**kwargs)

    def test_rejects_unsafe_members(self):
        link = zipfile.ZipInfo("Payload/YouTube.app/link")
        link.external_attr = (stat.S_IFLNK | 0o777) << 16
        for extra in (link, "Payload/../file"):
            with self.subTest(extra=extra), self.assertRaises(ValueError):
                self.stage(extra=extra)
