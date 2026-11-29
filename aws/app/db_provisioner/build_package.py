import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path


SOURCE_DIR = Path(__file__).resolve().parent
OUTPUT_FILE = SOURCE_DIR / "function.zip"
REQUIREMENTS_FILE = SOURCE_DIR / "requirements.txt"


def main():
    with tempfile.TemporaryDirectory(prefix="db-provisioner-") as temp_dir:
        dependency_dir = Path(temp_dir)
        subprocess.run(
            [
                sys.executable,
                "-m",
                "pip",
                "install",
                "--disable-pip-version-check",
                "--only-binary=:all:",
                "--platform=manylinux2014_x86_64",
                "--implementation=cp",
                "--python-version=3.12",
                "--abi=cp312",
                "--target",
                str(dependency_dir),
                "--requirement",
                str(REQUIREMENTS_FILE),
            ],
            check=True,
        )

        with zipfile.ZipFile(
            OUTPUT_FILE, "w", compression=zipfile.ZIP_DEFLATED
        ) as package:
            for path in dependency_dir.rglob("*"):
                if path.is_file():
                    package.write(path, path.relative_to(dependency_dir))
            package.write(
                SOURCE_DIR / "handler.py",
                "handler.py",
            )

    print(
        "Created Lambda package: {} ({} bytes)".format(
            OUTPUT_FILE, OUTPUT_FILE.stat().st_size
        )
    )


if __name__ == "__main__":
    main()
