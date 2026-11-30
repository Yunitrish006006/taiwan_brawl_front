"""Check Play game code and package assets in a built release AAB."""
import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
GAMES = {
    "archery": "taiwan_brawl_game_archery/archery_game_page.dart",
    "household": "taiwan_brawl_game_household/src/household_screen.dart",
    "island_3d": "island_flutter_scene/island_scene_page.dart",
    "mini_royale": "taiwan_brawl_game_mini_royale/src/mini_royale_arena_page.dart",
    "minesweeper": "taiwan_brawl_minesweeper/src/minesweeper_app.dart",
    "poker_house": "taiwan_brawl_game_poker_house/round.dart",
    "street_scrap": "taiwan_brawl_game_street_scrap/src/street_scrap_progress_entry_page.dart",
}
ASSETS = {
    "household": ["taiwan_brawl_game_household"],
    "island_3d": ["island_flutter_scene", "flutter_scene"],
    "street_scrap": ["taiwan_brawl_game_street_scrap"],
}
ANDROID = "{http://schemas.android.com/apk/res/android}"


def verify(bundle):
    manifest = ET.parse(ROOT / "android/app/src/main/AndroidManifest.xml")
    metadata = next(item for item in manifest.iter("meta-data")
                    if item.get(ANDROID + "name", "").endswith(".loadingUnitMapping"))
    mapping = dict(entry.split(":", 1) for entry in metadata.attrib[ANDROID + "value"].split(","))
    with ZipFile(bundle) as archive:
        names = set(archive.namelist())
        abis = {n.split("/")[2] for n in names if n.startswith("base/lib/") and n.endswith("/libapp.so")}
        if not abis:
            raise ValueError("Bundle is missing the base Dart library")
        for abi in sorted(abis):
            compiled = ROOT / "build/app/intermediates/flutter/release" / abi / "manifest.json"
            units = json.loads(compiled.read_text())["loadingUnits"]
            for game, library in GAMES.items():
                matches = [str(unit["id"]) for unit in units if "package:" + library in unit["libraries"]]
                if len(matches) != 1 or mapping.get(matches[0]) != game:
                    raise ValueError(f"{abi}: {library} is outside {game}")
            for unit in units:
                number = str(unit["id"])
                if number == "1":
                    continue
                owner = mapping[number] or "base"
                suffix = f"/lib/{abi}/libapp.so-{number}.part.so"
                if {n for n in names if n.endswith(suffix)} != {owner + suffix}:
                    raise ValueError(f"{abi}: unit {number} must be packaged only in {owner}")
        original = ROOT / "build/app/intermediates/flutter/release/flutter_assets/packages"
        for game, packages in ASSETS.items():
            for package in packages:
                prefix = "assets/flutter_assets/packages/" + package + "/"
                expected = {prefix + f.relative_to(original / package).as_posix()
                            for f in (original / package).rglob("*") if f.is_file() and f.name != ".gitignore"}
                actual = {n for n in names if "/" + prefix in n and not n.endswith("/")}
                if not expected or actual != {game + "/" + n for n in expected}:
                    raise ValueError(f"Assets from {package} must be packaged exclusively in {game}")
    print(f"Verified {len(GAMES)} games across {', '.join(sorted(abis))}")


if __name__ == "__main__":
    verify(Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "build/app/outputs/bundle/release/app-release.aab")
