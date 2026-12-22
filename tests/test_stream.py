import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools"))
import randomizer  # noqa: E402


class Stream(unittest.TestCase):
    def test_busy_file_does_not_stop_the_randomizer(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "s.js"
            real, calls = randomizer.os.replace, []

            def busy_twice(a, b):
                calls.append(1)
                if len(calls) < 3:
                    raise PermissionError(5, "busy")
                real(a, b)
            with mock.patch.object(randomizer.os, "replace", busy_twice):
                randomizer.write_stream(p, {"active": False})
            self.assertEqual(p.read_text(), 'window.rmState={"active":false};')
            with mock.patch.object(randomizer.os, "replace", side_effect=PermissionError(5, "busy")):
                randomizer.write_stream(p, {"active": True})      # must not raise


if __name__ == "__main__":
    unittest.main()
