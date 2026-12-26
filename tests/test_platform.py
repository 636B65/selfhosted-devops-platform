import json
import os
import subprocess
import unittest
from pathlib import Path


class Platform(unittest.TestCase):
    def test_isolation(self):
        services = json.loads(subprocess.check_output(
            ["docker", "compose", "-f", "compose/compose.yml", "config", "--format", "json"],
            env=dict(os.environ, DB_PASSWORD="example", DOMAIN="git.invalid")
        ))["services"]
        self.assertNotIn("ports", services["db"])
        app = services["forgejo"]
        self.assertEqual(app["ports"][0]["host_ip"], "127.0.0.1")
        self.assertEqual(app["environment"]["FORGEJO__actions__ENABLED"], "false")

    def test_parity(self):
        root = Path("infrastructure/environments")
        for file in (root / "lab").glob("*.tf"):
            self.assertEqual(file.read_bytes(), (root / "production" / file.name).read_bytes())
