"""
Script flow:
1. Pick target/build_results.json (else target/run_results.json)
2. Read your DB root name from ~/.dbt/profiles.yml (gitlab-snowflake target)
3. Load reference_state/manifest.json to know prod models
4. Collect successful models from the results file, only from your DB
5. Print SQL row-count queries:
   - If model exists in prod → dev vs prod comparison
   - If new → dev-only count
"""
import json
import yaml
import sys
import os

BUILD_RESULTS = "target/build_results.json"
RUN_RESULTS   = "target/run_results.json"
REF_MANIFEST  = "reference_state/manifest.json"
PROFILES_YML  = os.path.expanduser("~/.dbt/profiles.yml")
PROFILE_NAME  = "gitlab-snowflake"

def pick_results_path():
    if os.path.exists(BUILD_RESULTS):
        return BUILD_RESULTS
    if os.path.exists(RUN_RESULTS):
        return RUN_RESULTS
    print("Error: no results file found.", file=sys.stderr)
    sys.exit(1)

def load_user_db_root():
    with open(PROFILES_YML, "r") as f:
        profiles = yaml.safe_load(f)
    outputs = profiles[PROFILE_NAME]["outputs"]
    return list(outputs.values())[0]["database"]

def load_prod_model_ids():
    if not os.path.exists(REF_MANIFEST):
        return set()
    with open(REF_MANIFEST, "r") as f:
        manifest = json.load(f)
    return {nid for nid in manifest.get("nodes", {}) if nid.startswith("model.")}

def parse_relation(rel: str):
    parts = rel.replace('"', "").split(".")
    return parts if len(parts) == 3 else (None, None, None)

def is_user_db(dev_db: str, root: str):
    return dev_db.upper().startswith(root.upper() + "_")

def derive_prod_db(dev_db: str):
    return dev_db.split("_", 1)[1]

def print_compare(dev_db, schema, table):
    prod_db = derive_prod_db(dev_db)
    print(f"-- {table}")
    print(
f"""SELECT '{table}' AS model,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table}) AS dev_count,
       (SELECT COUNT(*) FROM "{prod_db}".{schema}.{table}) AS prod_count,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table})
     - (SELECT COUNT(*) FROM "{prod_db}".{schema}.{table}) AS diff;"""
    )
    print()

def print_new(dev_db, schema, table):
    print(f"-- {table}")
    print(
f"""SELECT '{table}' AS model,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table}) AS dev_count;"""
    )
    print()

results_path = pick_results_path()
user_root = load_user_db_root()
prod_model_ids = load_prod_model_ids()

with open(results_path, "r") as f:
    data = json.load(f)

models_with_prod, models_without_prod = [], []

for r in data.get("results", []):
    if r.get("status") != "success":
        continue
    uid = r.get("unique_id", "")
    if not uid.startswith("model."):
        continue

    dev_db, schema, table = parse_relation(r.get("relation_name", ""))
    if not dev_db or not is_user_db(dev_db, user_root):
        continue

    if not prod_model_ids or uid in prod_model_ids:
        models_with_prod.append((dev_db, schema, table))
    else:
        models_without_prod.append((dev_db, schema, table))

if not models_with_prod and not models_without_prod:
    print(f"No successful models found in {os.path.basename(results_path)}", file=sys.stderr)
    sys.exit(1)

if models_with_prod:
    print("-- Row Count Comparison Queries (Models in Production)")
    print(f"-- User DB root: {user_root}")
    print(f"-- {len(models_with_prod)} models")
    print("-" * 60)
    print()
    for tup in sorted(models_with_prod, key=lambda x: x[2]):
        print_compare(*tup)

if models_without_prod:
    print("-- Row Count Queries (New Models - Not in Production)")
    print(f"-- {len(models_without_prod)} models")
    print("-" * 60)
    print()
    for tup in sorted(models_without_prod, key=lambda x: x[2]):
        print_new(*tup)
