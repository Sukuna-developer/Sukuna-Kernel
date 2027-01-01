#!/usr/bin/env bash
set -euo pipefail

run_json="$(gh run view "$GITHUB_RUN_ID" --json jobs)"
python3 - "$run_json" <<'PY' >> "$GITHUB_STEP_SUMMARY"
import json
import sys

jobs = json.loads(sys.argv[1]).get("jobs", [])
build_jobs = [job for job in jobs if job.get("name", "").startswith("Build ")]
vanilla_ok = any(
    "vanilla-" in job["name"] and job.get("conclusion") == "success"
    for job in build_jobs
)
manager_failures = [
    job["name"] for job in build_jobs
    if job.get("conclusion") == "failure" and "vanilla-" not in job["name"]
]
print("## Build diagnosis\n")
if vanilla_ok and manager_failures:
    print("Vanilla succeeded; failures are isolated to root-manager variant(s): "
          + ", ".join(manager_failures) + ".")
elif any(job.get("conclusion") == "failure" for job in build_jobs):
    print("One or more build variants failed. Review their setup, patch, config, and compiler logs.")
else:
    print("No failed build variants were reported.")
PY
