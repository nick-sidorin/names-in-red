"""Check the TOC and explicit runtime asset inventory."""
from pathlib import Path
from struct import unpack_from

root = Path("NamesInRed")
toc = root / "NamesInRed.toc"
entries = [
    line.strip()
    for line in toc.read_text(encoding="utf-8").splitlines()
    if line.strip() and not line.lstrip().startswith("#")
]
assets = {
    "Art/AllianceOverview.tga": (2048, 2048, 32),
    "Art/AllianceProgressFill.tga": (2048, 128, 32),
    "Art/AllianceProgressMask.tga": (1024, 64, 32),
    "Art/BattlegroundAlterac.tga": (512, 512, 32),
    "Art/BattlegroundArathi.tga": (512, 512, 32),
    "Art/BattlegroundDarkspear.tga": (512, 512, 32),
    "Art/BattlegroundWarsongFill.tga": (2048, 128, 32),
    "Art/BattlegroundFinishingBlow.tga": (128, 128, 32),
    "Art/Battlefield.tga": (512, 512, 32),
    "Art/CrossedSwords.tga": (128, 128, 32),
    "Art/DefeatShield.tga": (128, 128, 32),
    "Art/DefeatStatIcon.tga": (128, 128, 32),
    "Art/HonorableKill.tga": (128, 128, 32),
    "Art/HordeOverview.tga": (2048, 2048, 32),
    "Art/HordeProgressFill.tga": (2048, 128, 32),
    "Art/LevelBadge.tga": (64, 64, 32),
    "Art/OverviewProgressGlint.tga": (128, 128, 32),
    "Art/TooltipSkull.tga": (64, 64, 32),
}
mip_assets = {"Art/BattlegroundWarsong.blp": 2048}
actual = {
    path.relative_to(root).as_posix()
    for path in root.rglob("*")
    if path != toc and (not path.is_dir() or path.is_symlink())
}
if (
    not entries
    or len(entries) != len(set(entries))
    or (set(entries) | set(assets) | set(mip_assets)) != actual
    or any(
        not name.endswith(".lua")
        or Path(name).name != name
        or not (root / name).is_file()
        or (root / name).is_symlink()
        for name in entries
    )
):
    raise SystemExit("Runtime inventory must match the TOC and asset list")

for name, (width, height, depth) in sorted(assets.items()):
    path = root / name
    data = path.read_bytes()
    if path.is_symlink() or path.parent.is_symlink() or (
        len(data) < 18 + width * height * (depth // 8)
        or data[:3] != bytes((0, 0, 2))
        or data[12:17] != width.to_bytes(2, "little") + height.to_bytes(2, "little") + bytes((depth,))
    ):
        raise SystemExit(f"Expected an uncompressed {width}x{height} {depth}-bit TGA in {name}")

for name, size in mip_assets.items():
    path = root / name
    data = path.read_bytes()
    if path.is_symlink() or path.parent.is_symlink() or len(data) < 148:
        raise SystemExit(f"Invalid BLP texture {name}")
    signature, storage, encoding, alpha, alpha_type, mips, width, height = unpack_from("<4sI4BII", data)
    if (signature, storage, encoding, alpha, alpha_type, mips, width, height) != (b"BLP2", 1, 3, 8, 0, 1, size, size):
        raise SystemExit(f"Expected a {size}x{size} mipmapped BGRA BLP2 in {name}")
    offsets = unpack_from("<16I", data, 20)
    lengths = unpack_from("<16I", data, 84)
    position = 148 + 1024
    for level, (offset, length) in enumerate(zip(offsets, lengths)):
        side = size >> level
        if length != 4 * side * side or offset != (position if side else 0):
            raise SystemExit(f"Invalid mip level {level} in {name}")
        position += length
    if len(data) != position:
        raise SystemExit(f"Invalid BLP texture size in {name}")
