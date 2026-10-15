# -*- coding: utf-8 -*-
"""
Full authentic translation builder for Daytalia in all 32 European and North American languages.
Merges Block 5 (Parts 1, 2, 3) and Chantier 2 translations, writing them to all 32 .arb files
with pure UTF-8 encoding (no BOM).
"""

import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from tools.data_block_5_part1 import DATA_PART1
from tools.data_block_5_part2 import DATA_PART2
from tools.data_block_5_part3 import DATA_PART3
from tools.data_chantier_2 import DATA_CHANTIER2

LANGUAGES = [
    'fr', 'en', 'es', 'de', 'it', 'pt', 'nl', 'ru', 'pl', 'uk',
    'sv', 'da', 'nb', 'fi', 'el', 'cs', 'ro', 'hu', 'tr', 'bg',
    'hr', 'sr', 'sk', 'lt', 'lv', 'et', 'sl', 'sq', 'bs', 'mk',
    'is', 'ca'
]

def main():
    merged_data = {}
    for part in (DATA_PART1, DATA_PART2, DATA_PART3, DATA_CHANTIER2):
        for key, lang_map in part.items():
            if key in merged_data:
                print(f"Warning: duplicate key {key}")
            merged_data[key] = lang_map

    print(f"Total keys to inject/update: {len(merged_data)}")

    # Verify all languages are present for all keys
    missing_errors = 0
    for key, lang_map in merged_data.items():
        for lang in LANGUAGES:
            if lang not in lang_map or not lang_map[lang]:
                print(f"Error: Missing language '{lang}' for key '{key}'")
                missing_errors += 1

    if missing_errors > 0:
        print(f"Aborting due to {missing_errors} missing translations.")
        sys.exit(1)

    print("All keys have complete translations for all 32 languages!")

    # Write merged dictionary to tools/block_5_translations.py for reference
    block_5_py_path = os.path.join(os.path.dirname(__file__), "block_5_translations.py")
    with open(block_5_py_path, "w", encoding="utf-8") as f:
        f.write("# -*- coding: utf-8 -*-\n\n")
        f.write("BLOCK_5_TRANSLATIONS = " + json.dumps(merged_data, ensure_ascii=False, indent=4) + "\n")
    print(f"Saved {block_5_py_path}")

    # Update each .arb file
    l10n_dir = os.path.join("lib", "l10n")
    for lang in LANGUAGES:
        arb_file = os.path.join(l10n_dir, f"app_{lang}.arb")
        if not os.path.exists(arb_file):
            print(f"Error: {arb_file} does not exist!")
            sys.exit(1)

        with open(arb_file, "r", encoding="utf-8") as f:
            arb_data = json.load(f)

        # Inject or overwrite with authentic translations
        updated_count = 0
        for key, lang_map in merged_data.items():
            arb_data[key] = lang_map[lang]
            updated_count += 1

        # Save back with UTF-8, no BOM
        with open(arb_file, "w", encoding="utf-8", newline="\n") as f:
            json.dump(arb_data, f, ensure_ascii=False, indent=2)
            f.write("\n")

        print(f"Updated {arb_file}: {len(arb_data)} total keys ({updated_count} updated/injected)")

    print("All 32 .arb files updated successfully.")

if __name__ == "__main__":
    main()
