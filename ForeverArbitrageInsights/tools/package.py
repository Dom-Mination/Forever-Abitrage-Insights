"""Build a WoW-ready ZIP containing only the addon runtime and install guide."""
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def main():
    root = Path(__file__).resolve().parents[1]
    addon = "ForeverArbitrageInsights"
    toc = root / f"{addon}.toc"
    lines = toc.read_text(encoding="utf-8").splitlines()
    version = next(line.split(":", 1)[1].strip() for line in lines if line.startswith("## Version:"))
    runtime = [line.strip() for line in lines if line.strip().endswith(".lua")]
    files = [toc.name, "README.md", "GUIDE.md", "Media/Scales.tga", *runtime]
    output = root / "releases" / f"{addon}-{version}.zip"
    output.parent.mkdir(exist_ok=True)
    for name in files:
        if not (root / name).is_file():
            raise FileNotFoundError(name)
    with ZipFile(output, "w", ZIP_DEFLATED) as archive:
        for name in files:
            archive.write(root / name, f"{addon}/{name}")
    with ZipFile(output) as archive:
        if archive.testzip() is not None:
            raise ValueError("Archive failed integrity verification")
    print(output)


if __name__ == "__main__":
    main()
