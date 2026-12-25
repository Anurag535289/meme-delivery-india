import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []

required_files = [
    "project.godot",
    "export_presets.cfg",
    ".github/workflows/build-android.yml",
    "scenes/boot/boot.tscn",
    "scenes/main_menu/main_menu.tscn",
    "scripts/core/save_manager.gd",
    "scripts/core/game_manager.gd",
    "scripts/optimization/graphics_manager.gd",
    "scripts/meme_system/meme_dialogue_manager.gd",
    "data/dialogues/starter_roasts.json",
    "data/vehicles/starter_bikes.json",
]

for rel in required_files:
    full = os.path.join(ROOT, rel)
    if not os.path.isfile(full):
        errors.append(f"Missing required file: {rel}")

# Verify SaveManager loads before GraphicsManager & MemeDialogueManager
with open(os.path.join(ROOT, "project.godot"), "r", encoding="utf-8") as pf:
    p_text = pf.read()
if p_text.find("SaveManager=") > p_text.find("GraphicsManager="):
    errors.append("SaveManager must be listed before GraphicsManager in project.godot autoloads.")

for json_rel in ["data/dialogues/starter_roasts.json", "data/vehicles/starter_bikes.json"]:
    full = os.path.join(ROOT, json_rel)
    if os.path.isfile(full):
        try:
            with open(full, "r", encoding="utf-8") as f:
                data = json.load(f)
            if json_rel.endswith("starter_roasts.json"):
                entries = data.get("entries", [])
                if len(entries) < 6:
                    errors.append("starter_roasts.json must have at least 6 entries.")
                tiers_found = {e.get("tier") for e in entries}
                if not {0, 1, 2}.issubset(tiers_found):
                    errors.append(f"starter_roasts.json missing required humor tiers 0,1,2. Found: {tiers_found}")
        except Exception as exc:
            errors.append(f"Invalid JSON in {json_rel}: {exc}")

for scene_rel in ["scenes/boot/boot.tscn", "scenes/main_menu/main_menu.tscn"]:
    full = os.path.join(ROOT, scene_rel)
    if os.path.isfile(full):
        with open(full, "r", encoding="utf-8") as f:
            content = f.read()
        for line in content.splitlines():
            if 'path="res://' in line:
                res_path = line.split('path="res://')[1].split('"')[0]
                if not os.path.isfile(os.path.join(ROOT, res_path)):
                    errors.append(f"Broken scene reference in {scene_rel}: res://{res_path}")

if errors:
    print("VALIDATION FAILED:")
    for e in errors:
        print(" -", e)
    sys.exit(1)

print("ALL STATIC PROJECT INTEGRITY CHECKS PASSED.")
