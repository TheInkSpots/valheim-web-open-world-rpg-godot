#!/usr/bin/env python3
"""Fetch CC-BY 3.0 SVG icons from game-icons/icons for all items in ItemDatabase.

Saves unique SVGs into assets/raw_imports/game_icons/ and writes manifest.json
(including RGB icon_color parsed from common/autoloads/item_database.gd so
tools/rasterize_open_icons.gd runs headless without autoloads).
"""
import io
import json
import os
import re
import sys
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "raw_imports", "game_icons")
ITEM_DB = os.path.join(ROOT, "common", "autoloads", "item_database.gd")
UA = "ValheimWebEditionAssetFetcher/1.0 (+https://github.com/valheim-web-open-world-rpg-godot)"

# Each item maps to ordered candidate basenames (without .svg) in game-icons/icons.
ICON_MAP = {
    # Raw materials & wood/stone
    "wood": ["wood-pile", "log", "logs"],
    "core_wood": ["logs", "wood-pile", "tree-trunk"],
    "ancient_bark": ["tree-bark", "wood-pile", "wooden-clogs"],
    "yggdrasil_wood": ["twisted-tree", "world-tree", "wood-pile"],
    "ashwood": ["charred-wood", "wood-pile", "burning-log"],
    "fine_wood": ["wood-beam", "planks", "wood-pile"],
    "stone": ["stone-block", "rock", "stone-pile"],
    "flint": ["stone-spear", "flint-spark", "mineral-heart"],
    "black_marble": ["stone-pillar", "marble-tap", "brick-pile"],
    "obsidian": ["crystals", "sharp-crystal", "rock"],
    "coal": ["coal-pile", "charcoal", "ember"],
    "resin": ["drop", "amber-mosquito", "sap"],
    "leather_scraps": ["leather-armor", "scroll-unfurled", "hide"],
    "deer_hide": ["deer-head", "pelt", "wolf-head"],
    "wolf_pelt": ["wolf-head", "wolf-howl", "fur-boot"],
    "withered_bone": ["bone-gnawer", "crossed-bones", "femur"],
    "hard_antler": ["stag-head", "deer-head", "horns"],
    "chitin": ["carapace", "crab-claw", "shell"],
    "feathers": ["feather", "feathered-wing"],
    "bronze_nails": ["nails", "spiked-collar", "nail"],
    "chain": ["chains", "chain-mail", "chained-arrow-heads"],
    "needle": ["sewing-needle", "dart", "thorn"],
    "entrails": ["intestines", "meat", "slime"],
    "ancient_seed": ["acorn", "seedling", "sprout"],
    "turnip_seeds": ["seeds", "sprout", "acorn"],
    "onion_seeds": ["seeds", "sprout", "garlic"],
    "flax": ["wheat", "plant-roots", "flax"],
    "linen_thread": ["spool", "thread", "yarn"],
    "barley": ["wheat", "barley", "corn"],
    "barley_flour": ["flour", "wheat", "powder-bag"],
    "queen_bee": ["bee", "honeycomb", "wasp-sting"],
    "lox_saddle": ["saddle", "horseshoe"],
    # Ores & metals
    "copper_ore": ["ore", "mineral-heart", "rock"],
    "tin_ore": ["ore", "stone-pile", "rock"],
    "iron_scrap": ["scrap-metal", "ore", "broken-shield"],
    "silver_ore": ["ore", "gem-pendant", "crystals"],
    "black_metal_scrap": ["scrap-metal", "ore", "broken-axe"],
    "flametal_ore": ["volcano", "ore", "lava"],
    "copper": ["metal-bar", "ingot", "brick-wall"],
    "tin": ["metal-bar", "ingot"],
    "bronze": ["metal-bar", "ingot"],
    "iron": ["metal-bar", "ingot"],
    "silver": ["metal-bar", "ingot"],
    "black_metal": ["metal-bar", "ingot"],
    "flametal": ["metal-bar", "flaming-sheet", "lava"],
    "frost_alloy": ["metal-bar", "ice-cube", "snowflake-1"],
    # Currency, gems, magic, relics
    "coins": ["two-coins", "coins", "gold-bar"],
    "amber": ["gem-pendant", "diamond-hard", "crystal-shine"],
    "amber_pearl": ["pearl-necklace", "opal", "shiny-iris"],
    "ruby": ["ruby", "gem-pendant", "cut-diamond"],
    "surtling_core": ["fire-gem", "meteor-impact", "fireball"],
    "refined_eitr": ["crystal-ball", "orb-wand", "arcane-circle"],
    "dragon_egg": ["dragon-egg", "spotted-egg", "egg-clutch"],
    "dragon_tear": ["teardrop", "crystal-bars", "drop"],
    "torn_spirit": ["ghost", "spectre", "wisps"],
    "wisplight": ["will-o-wisp", "lantern-flame", "glowing-artifact"],
    "wishbone": ["ribcage", "crossed-bones", "bone-knife"],
    "swamp_key": ["skeleton-key", "old-key", "key"],
    "sealbreaker": ["heavy-key", "key-card", "ornate-key"],
    "fuling_totem": ["totem-head", "tribal-mask", "tiki"],
    "faders_bell": ["bell", "liberty-bell", "hand-bell"],
    "jotunn_heart": ["crystal-heart", "frozen-block", "heart-beats"],
    "queen_drop": ["crown", "bug-net", "crown-coin"],
    "ashlands_relic": ["amphora", "chalice-drops", "urn"],
    "crown_of_valheim": ["crown", "laurel-crown", "king"],
    "deer_trophy": ["deer-head", "stag-head"],
    # Ammo
    "wood_arrow": ["arrow-cluster", "arrow-flights", "arrows-shield"],
    "flint_arrow": ["broadhead-arrow", "arrow-flights", "arrow-cluster"],
    "frost_arrow": ["ice-spear", "arrow-flights", "frozen-arrow"],
    "bone_bolt": ["crossbow-bolt", "dart", "arrow-flights"],
    # Food & consumables
    "raw_meat": ["meat", "steak", "ham-shank"],
    "raw_deer_meat": ["meat", "steak", "ham-shank"],
    "raw_wolf_meat": ["meat", "steak", "ham-shank"],
    "raw_lox_meat": ["meat", "steak", "ham-shank"],
    "cooked_boar_meat": ["cooked-meat", "steak", "ham-shank"],
    "cooked_deer_meat": ["steak", "meat", "ham-shank"],
    "grilled_neck_tail": ["eel", "lizard-tail"],
    "cooked_wolf_meat": ["steak", "meat", "ham-shank"],
    "cooked_lox_meat": ["steak", "meat", "ham-shank"],
    "boar_jerky": ["sausage", "hot-dog", "meat"],
    "deer_stew": ["berries-bowl", "soup"],
    "wolf_skewer": ["steak", "meat", "ham-shank"],
    "neck_tail": ["lizard-tail", "eel", "snake"],
    "raspberry": ["raspberry", "berries-bowl", "strawberry"],
    "blueberry": ["blueberry", "berries-bowl", "grapes"],
    "cloudberry": ["berries-bowl", "orange", "fruit-bowl"],
    "honey": ["honey-jar", "honeycomb", "bee"],
    "queens_jam": ["jam", "honey-jar", "potion-ball"],
    "red_mushroom": ["spotted-mushroom", "mushroom-gills", "mushroom"],
    "yellow_mushroom": ["mushroom-gills", "mushroom", "spotted-mushroom"],
    "stuffed_mushroom": ["mushroom-house", "mushroom-gills", "mushroom"],
    "carrot": ["carrot", "radish"],
    "turnip": ["turnip", "radish", "potato"],
    "onion": ["onion", "garlic", "radish"],
    "sausages": ["sausage", "hot-dog", "meat"],
    "lox_meat_pie": ["pie-slice", "meat-cleaver", "cake-slice"],
    "seeker_aspic": ["gelatin", "potion-ball", "chalice-drops"],
    "poison_resist_mead": ["round-bottom-flask", "potion-ball", "health-potion"],
    # Tools & weapons
    "hammer": ["hammer-nails", "flat-hammer", "claw-hammer"],
    "stone_axe": ["stone-axe", "battle-axe", "hatchet"],
    "bronze_axe": ["battle-axe", "wood-axe", "axe-in-stump"],
    "antler_pickaxe": ["pickaxe", "mining"],
    "club": ["wood-club", "spiked-club", "mace-head"],
    "iron_mace": ["mace-head", "flanged-mace", "warhammer"],
    "flint_spear": ["stone-spear", "spear-hook", "spear"],
    "bronze_atgeir": ["halberd", "glaive", "pike"],
    "flint_knife": ["dagger", "stone-blade", "pocket-bow"],
    "butcher_knife": ["cleaver", "kitchen-knives", "dagger"],
    "bronze_sword": ["broadsword", "gladius", "sword-brandish"],
    "silver_sword": ["runic-sword", "long-sword", "broadsword"],
    "blackmetal_sword": ["curved-blade", "scimitar", "broadsword"],
    "crude_bow": ["pocket-bow", "bow-arrow", "recurve-bow"],
    "finewood_bow": ["recurve-bow", "bow-arrow", "bowman"],
    "arbalest": ["crossbow", "heavy-arrow"],
    "staff_of_embers": ["fire-spell-cast", "wizard-staff", "flame"],
    "staff_of_frost": ["ice-bolt", "crystal-wand", "wizard-staff"],
    "staff_of_protection": ["magic-shield", "wizard-staff", "aura"],
    "dead_raiser": ["skull-staff", "death-skull", "necromancer"],
    # Shields
    "wood_shield": ["round-shield", "wooden-shield", "shield"],
    "bronze_buckler": ["buckler", "round-shield", "checked-shield"],
    "iron_buckler": ["spiked-shield", "buckler", "shield"],
    "silver_shield": ["templar-shield", "heater-shield", "shield"],
    # Armor
    "rag_tunic": ["tunic", "shirt", "robe"],
    "leather_tunic": ["leather-armor", "jerkin", "chest-armor"],
    "leather_helm": ["viking-helmet", "leather-helm", "barbute"],
    "bronze_cuirass": ["breastplate", "cuirass", "chest-armor"],
    "wolf_fur_cape": ["cloak", "cape", "mantle"],
    # Boss trophies
    "trophy_eikthyr": ["stag-head", "deer-head", "horned-skull"],
    "trophy_elder": ["ent-mouth", "treant", "tree-face"],
    "trophy_bonemass": ["skull-in-jar", "slime", "death-skull"],
    "trophy_moder": ["dragon-head", "ice-golem", "wyvern"],
    "trophy_yagluth": ["crowned-skull", "evil-skull", "skull-mask"],
    "trophy_queen": ["wasp-sting", "bee", "scarab-beetle"],
    "trophy_fader": ["horned-reptile", "fire-breath", "dragon-head"],
    "trophy_frost_sovereign": ["crowned-skull", "snowflake-1", "ice-golem"],
}


def http_get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read()


def parse_item_colors():
    txt = open(ITEM_DB, "r", encoding="utf-8").read()
    m = re.search(r"func _populate_items\(\).*?func _add_recipe", txt, re.S)
    block = m.group(0)
    colors = {}
    for line in block.splitlines():
        im = re.search(r'_(?:mat|food|weapon|shield|armor|trophy|key)\(&"([^"]+)"', line)
        cm = re.search(r"Color\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)\s*\)", line)
        if im and cm:
            colors[im.group(1)] = [float(cm.group(1)), float(cm.group(2)), float(cm.group(3))]
    return colors


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    colors = parse_item_colors()
    print(f"[ICONS] Parsed {len(colors)} items from ItemDatabase")

    missing_keys = [k for k in colors.keys() if k not in ICON_MAP]
    if missing_keys:
        print(f"[WARN] Items missing explicit ICON_MAP entries: {missing_keys}")

    print("[ICONS] Downloading game-icons/icons archive (bypasses GitHub API rate limit)...")
    zip_bytes = http_get("https://codeload.github.com/game-icons/icons/zip/refs/heads/master")
    zf = zipfile.ZipFile(io.BytesIO(zip_bytes))
    by_name = {}
    zip_members = {}
    for info in zf.infolist():
        if info.filename.endswith(".svg") and "/" in info.filename:
            # Archive paths look like: icons-master/<author>/<name>.svg
            parts = info.filename.split("/", 1)
            if len(parts) != 2 or "/" not in parts[1]:
                continue
            p = parts[1]
            base = os.path.basename(p)[:-4]
            by_name.setdefault(base, []).append(p)
            zip_members[p] = info.filename

    prefer = ("lorc/", "delapouite/", "skoll/", "caro-asercion/", "sbed/", "faithtoken/")
    def pick_path(base):
        cands = by_name.get(base, [])
        if not cands:
            return None
        for pref in prefer:
            for c in cands:
                if c.startswith(pref):
                    return c
        return cands[0]

    downloaded = {}
    item_entries = {}
    authors = set()
    missing = []

    for item_id, col in colors.items():
        cands = ICON_MAP.get(item_id, ["sack", "pouch"])
        chosen = None
        for name in cands:
            p = pick_path(name)
            if p:
                chosen = p
                break
        if not chosen:
            chosen = pick_path("sack") or pick_path("cube")
            missing.append((item_id, cands))
        if not chosen:
            print(f"[ERROR] No SVG found even for fallback on {item_id}", file=sys.stderr)
            sys.exit(1)

        author = chosen.split("/", 1)[0]
        authors.add(author)
        local_name = chosen.replace("/", "__")
        local_path = os.path.join(OUT_DIR, local_name)
        if local_name not in downloaded:
            if not os.path.exists(local_path):
                with open(local_path, "wb") as f:
                    f.write(zf.read(zip_members[chosen]))
            downloaded[local_name] = chosen

        item_entries[item_id] = {
            "svg": local_name,
            "repo_path": chosen,
            "author": author,
            "color": col,
        }

    manifest = {
        "source": "https://github.com/game-icons/icons",
        "license": "CC-BY 3.0",
        "authors": sorted(authors),
        "unique_svgs": len(downloaded),
        "items": item_entries,
    }
    manifest_path = os.path.join(OUT_DIR, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)

    print(f"[ICONS] Downloaded/cached {len(downloaded)} unique SVGs for {len(item_entries)} items.")
    print(f"[ICONS] Authors: {', '.join(sorted(authors))}")
    if missing:
        print(f"[ICONS] Used sack fallback for {len(missing)} items: {[m[0] for m in missing]}")


if __name__ == "__main__":
    main()
