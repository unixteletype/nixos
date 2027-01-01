import unittest

from display import layout, outputs


class DisplayTests(unittest.TestCase):
    def test_preferred_marker_and_active_rate(self):
        for row, expected in [
            ("60.00 + 119.88* 100.00", "119.88"),
            ("60.00*+ 120.00", "120.0"),
            ("60.00*+ 59.94", "60.0"),
        ]:
            report = f"eDP-1 connected\nHDMI-1-0 connected\n   3840x2160 {row}\n   1920x1080 144.00"
            for closed in (True, False):
                args = layout(*outputs(report), closed)
                self.assertEqual(args[args.index("--rate") + 1], expected)
                self.assertEqual("--off" in args, closed)
                self.assertEqual("--right-of" in args, not closed)

    def test_disconnect_restores_panel(self):
        args = layout(*outputs("eDP-1 connected\nHDMI-1-0 disconnected"), True)
        self.assertIn("--primary", args)
        self.assertNotIn("--off", args)


if __name__ == "__main__":
    unittest.main()
