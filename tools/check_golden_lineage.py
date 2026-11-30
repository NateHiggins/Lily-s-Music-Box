"""Check that the golden playthrough's stages are one campaign.

Usage: python tools/check_golden_lineage.py <root>

<root> holds one folder per stage (the SHOT_DIR each stage ran with). Each
stage writes <stage>.runtime.json (schema 2, runtime_contract). The stages
pass the game's own native save from one to the next through the real title
Continue; this checks that every stage passed, that each stage started from
exactly the save the previous one left (sha256), that the left ending started
from the finished stage's 23:57 choice checkpoint, and that every save carries
the same campaign dream seed.
"""
import json
import sys
from pathlib import Path

ORDER = ["golden_opening", "golden_middle", "golden_late", "golden_finished", "golden_left"]
# Which earlier contract field each stage's input_save_sha256 must equal.
FROM = {"golden_middle": ("golden_opening", "output_save_sha256"),
        "golden_late": ("golden_middle", "output_save_sha256"),
        "golden_finished": ("golden_late", "output_save_sha256"),
        "golden_left": ("golden_finished", "choice_checkpoint_sha256")}


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    root = Path(sys.argv[1])
    contracts, problems = {}, []
    for stage in ORDER:
        found = sorted(root.glob(f"*/{stage}.runtime.json")) or sorted(root.glob(f"{stage}.runtime.json"))
        if len(found) != 1:
            problems.append(f"{stage}: expected one contract, found {len(found)}")
            continue
        data = json.loads(found[0].read_text(encoding="utf-8"))
        contracts[stage] = data
        if data.get("schema_version") != 2 or data.get("evidence_kind") != "runtime_contract":
            problems.append(f"{stage}: not a schema-2 runtime_contract")
        if not data.get("contracts", {}).get(stage, {}).get("passed"):
            problems.append(f"{stage}: did not pass")
        if data.get("human_pacing") is not False:
            problems.append(f"{stage}: does not state that scripted input is not human pacing")
        if not data.get("output_save_sha256") and stage != "golden_left":
            problems.append(f"{stage}: kept no output save")
    for stage, (source, field) in FROM.items():
        if stage in contracts and source in contracts:
            want, got = contracts[source].get(field), contracts[stage].get("input_save_sha256")
            if not want or want != got:
                problems.append(f"{stage}: started from {got}, but {source}.{field} is {want}")
    seeds = {stage: data.get("lineage", "") for stage, data in contracts.items()}
    seeds.update({stage + ":input": data["input_lineage"] for stage, data in contracts.items() if "input_lineage" in data})
    if len(set(seeds.values())) != 1 or "" in seeds.values():
        problems.append(f"dream seeds differ or are missing: {seeds}")
    for line in problems:
        print("GOLDEN LINEAGE FAIL:", line)
    print("GOLDEN LINEAGE:", "PASS" if not problems else "FAIL",
          f"{len(contracts)} stages, seed {next(iter(set(seeds.values())), '')!s}")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main())
