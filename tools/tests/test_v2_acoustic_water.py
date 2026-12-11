import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
from build_v2_acoustic_water import OUTPUT, project, read


class PhysicalLaundryWater(unittest.TestCase):
    def test_shipped_projection_matches_the_installed_washer_supply(self):
        projection, _ = project(ROOT)
        self.assertEqual(read(OUTPUT), projection)


if __name__ == '__main__':
    unittest.main()
