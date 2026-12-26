"""Add declared deployment dependencies to the Trivy source inventory."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def declared():
    images = subprocess.check_output(
        ["docker", "compose", "-f", "compose/compose.yml", "config", "--images"],
        env=dict(os.environ, DB_PASSWORD="example", DOMAIN="git.invalid"),
        text=True,
    ).splitlines()
    worker = Path("ansible/roles/runner/tasks/main.yml").read_text()
    images.extend(re.findall(r"default\('([^']+/[^']+:[^']+)'\)", worker))
    for image, version in re.findall(
        r"([a-z]+/[a-z]+):{{ \w+_version \| default\('([^']+)'\)", worker
    ):
        images.append(f"{image}:{version}")
    images.extend(re.findall(r"docker://([a-z]+:[a-z0-9.-]+)", worker))
    for image in sorted(set(images)):
        name, version = image.rsplit(":", 1)
        yield {"type": "container", "name": name, "version": version}
    lock = Path("infrastructure/environments/lab/.terraform.lock.hcl").read_text()
    for name, version in re.findall(r'provider "([^"]+)"\s*{\s*version\s*=\s*"([^"]+)"', lock):
        yield {"type": "library", "name": name, "version": version}


if __name__ == "__main__":
    path = Path(sys.argv[1])
    report = json.loads(path.read_text())
    for item in declared():
        item["bom-ref"] = f"declared:{item['name']}@{item['version']}"
        report.setdefault("components", []).append(item)
    path.write_text(json.dumps(report, indent=2) + "\n")
