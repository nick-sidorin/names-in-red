"""Check the TOC and explicit runtime asset inventory."""
from pathlib import Path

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
    "Art/BattlegroundAlterac.tga": (2048, 2048, 32),
    "Art/BattlegroundAlteracFill.tga": (2048, 128, 32),
    "Art/BattlegroundAlteracMedallionMask.tga": (512, 512, 32),
    "Art/BattlegroundArathi.tga": (2048, 2048, 32),
    "Art/BattlegroundArathiFill.tga": (2048, 128, 32),
    "Art/BattlegroundDarkspear.tga": (2048, 2048, 32),
    "Art/BattlegroundDarkspearFill.tga": (2048, 128, 32),
    "Art/BattlegroundDarkspearMedallionMask.tga": (512, 512, 32),
    "Art/BattlegroundWarsong.tga": (2048, 2048, 32),
    "Art/BattlegroundWarsongFill.tga": (2048, 128, 32),
    "Art/BattlegroundWarsongGlint.tga": (128, 128, 32),
    "Art/WarsongMedallionMask.tga": (256, 256, 32),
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
for family in ("Arathor", "DarkspearRaiders", "Defilers", "Frostwolf", "Silverwing", "Stormpike", "Theramore", "WarsongOutriders"):
    for standing in range(4, 9):
        assets[f"Art/{family}Reputation{standing}.tga"] = (512, 512, 32)

actual = {
    path.relative_to(root).as_posix()
    for path in root.rglob("*")
    if path != toc and (not path.is_dir() or path.is_symlink())
}
if (
    not entries
    or len(entries) != len(set(entries))
    or (set(entries) | set(assets)) != actual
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
