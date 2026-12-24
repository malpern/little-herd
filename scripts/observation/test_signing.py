"""sparkle-sign with a pretend signing tool, a pretend store and RFC 8032's
published Ed25519 vector, so no real key, keychain or secret is read."""

import base64
import os
import plistlib
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "sparkle-sign"
# RFC 8032, section 7.1, test 3.
MESSAGE = bytes.fromhex("af82")
PUBLIC = base64.b64encode(bytes.fromhex("fc51cd8e6218a1a38da47ed00230f0580816ed13ba3303ac5deb911548908025")).decode()
SIGNATURE = base64.b64encode(bytes.fromhex(
    "6291d657deec24024827e69c3abe01a30ce548a284743a445e3680d7db5ac3ac"
    "18ff9b538d16f290ae67f760984dc6594a7c15e9716ed28dc027beceea1ec40a")).decode()

# Signs from the "keychain" only when told to, and from a piped key only when
# it is the right one. Complains on standard output, as Sparkle's tool does.
TOOL = """#!/bin/sh
echo "$@" >> "$FAKE/arguments"
echo "a warning" >&2
if [ "$1" = --ed-key-file ]; then
  [ "$(cat)" = secret= ] || { echo "ERROR! bad stored key"; exit 1; }
elif [ ! -e "$FAKE/keychain" ]; then
  echo "ERROR! Signing key not found"; exit 1
fi
echo 'sparkle:edSignature="%s" length="2"'
""" % SIGNATURE


@unittest.skipUnless(sys.platform == "darwin", "releases are signed on a Mac")
class Signing(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.fake = Path(folder.name)
        (self.fake / "bin").mkdir()
        self.write("tool", TOOL)
        self.write("bin/sops", '#!/bin/sh\ncat "$2"\n')
        self.store('OTHER=1\nSPARKLE_PRIVATE_KEY="secret="\n')
        self.pin(PUBLIC)
        self.archive = self.fake / "app.zip"
        self.archive.write_bytes(MESSAGE)

    def write(self, name, text):
        path = self.fake / name
        path.write_text(text)
        path.chmod(0o755)

    def store(self, text):
        (self.fake / "secrets").write_text(text)

    def pin(self, key):
        (self.fake / "Info.plist").write_bytes(plistlib.dumps({"SUPublicEDKey": key}))

    def run_script(self, *arguments):
        return subprocess.run([SCRIPT, *map(str, arguments)], capture_output=True, text=True, env={
            "HOME": str(self.fake), "TMPDIR": str(self.fake), "FAKE": str(self.fake),
            "PATH": f"{self.fake / 'bin'}:/usr/bin:/bin",
            "LITTLE_HERD_SIGN_UPDATE": self.tool if hasattr(self, "tool") else str(self.fake / "tool"),
            "LITTLE_HERD_SECRETS": str(self.fake / "secrets"),
            "LITTLE_HERD_INFO_PLIST": str(self.fake / "Info.plist"),
            **{k: v for k, v in os.environ.items() if k == "DEVELOPER_DIR"},
        })

    def test_the_keychain_is_used_when_it_has_the_key(self):
        (self.fake / "keychain").touch()
        result = self.run_script(self.archive)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, f'sparkle:edSignature="{SIGNATURE}" length="2"\n')
        self.assertNotIn("--ed-key-file", (self.fake / "arguments").read_text())

    def test_the_stored_key_signs_without_reaching_the_arguments(self):
        result = self.run_script(self.archive)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, f'sparkle:edSignature="{SIGNATURE}" length="2"\n')
        self.assertIn("the stored one signed", result.stderr)
        said = result.stderr + (self.fake / "arguments").read_text()
        self.assertNotIn("secret=", said)

    def test_no_key_anywhere_says_what_each_place_said(self):
        self.store("OTHER=1\n")
        result = self.run_script(self.archive)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        for words in ("Do not generate a new one", "Signing key not found", "bad stored key"):
            self.assertIn(words, result.stderr)

    def test_a_key_installed_copies_do_not_trust_is_refused(self):
        self.pin(base64.b64encode(bytes(range(32))).decode())
        result = self.run_script(self.archive)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("does not match the key installed copies trust", result.stderr)

    def test_verify_reads_the_archive_it_was_given(self):
        self.assertEqual(self.run_script("--verify", self.archive, SIGNATURE).returncode, 0)
        self.archive.write_bytes(b"changed")
        self.assertEqual(self.run_script("--verify", self.archive, SIGNATURE).returncode, 1)

    def test_a_missing_tool_is_its_own_answer(self):
        self.tool = ""
        self.assertEqual(self.run_script("--check").returncode, 3)

if __name__ == "__main__":
    unittest.main()
