"""
Script flow:
1. Pick the most recent of target/build_results.json or target/run_results.json
2. Read your DB root from your dbt profile
3. Load reference_state/manifest.json to identify prod models
4. Collect successful model results in your DB
5. Write SQL row count queries to row_count_queries.sql
   - Existing models → dev vs prod comparison
   - New models → dev-only count
"""

import json, yaml, sys, os, argparse
from datetime import datetime

BUILD_RESULTS = "target/build_results.json"
RUN_RESULTS = "target/run_results.json"
REF_MANIFEST = "reference_state/manifest.json"
PROFILES_YML = os.path.expanduser("~/.dbt/profiles.yml")
PROFILE_NAME = "gitlab-snowflake"

# ---------- helpers ----------
def read_json(path):
    with open(path, "r") as f:
        return json.load(f)


def _generated_at(path):
    try:
        s = read_json(path)["metadata"]["generated_at"]
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except Exception:
        return datetime.fromtimestamp(os.path.getmtime(path))


def pick_results_path():
    candidates = [
        (p, _generated_at(p)) for p in (BUILD_RESULTS, RUN_RESULTS) if os.path.exists(p)
    ]
    if not candidates:
        sys.exit(
            "No results file at target/build_results.json or target/run_results.json"
        )
    return max(candidates, key=lambda x: x[1])[0]


def banner(title: str, subtitle: str) -> str:
    width = max(len(title), len(subtitle)) + 4
    border = "-" * width
    return f"{border}\n-- {title}\n-- {subtitle}\n{border}\n\n"


def load_user_db_root():
    profiles = yaml.safe_load(open(PROFILES_YML, "r"))
    return list(profiles[PROFILE_NAME]["outputs"].values())[0]["database"]


def parse_relation(rel: str):
    p = rel.replace('"', "").split(".")
    return p if len(p) == 3 else (None, None, None)


def is_user_db(dev_db: str, root: str):
    return bool(dev_db) and dev_db.upper().startswith(root.upper() + "_")


def derive_prod_db(dev_db: str):
    return dev_db.split("_", 1)[1]


def sql_compare(dev_db, schema, table):
    prod_db = derive_prod_db(dev_db)
    return f"""-- {table}
SELECT '{table}' AS model,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table}) AS dev_count,
       (SELECT COUNT(*) FROM "{prod_db}".{schema}.{table}) AS prod_count,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table}) - (SELECT COUNT(*) FROM "{prod_db}".{schema}.{table}) AS diff;

"""


def sql_new(dev_db, schema, table):
    return f"""-- {table}
SELECT '{table}' AS model,
       (SELECT COUNT(*) FROM "{dev_db}".{schema}.{table}) AS dev_count;

"""


# ---------- main ----------
def main():
    import argparse

    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--open", action="store_true")
    args = ap.parse_args()

    results_path = pick_results_path()
    user_root = load_user_db_root()
    prod_model_ids = (
        {nid for nid in read_json(REF_MANIFEST).get("nodes", {})}
        if os.path.exists(REF_MANIFEST)
        else set()
    )

    data = read_json(results_path)

    with_prod, without_prod = [], []
    for r in data.get("results", []):
        if r.get("status") != "success":
            continue
        uid = r.get("unique_id") or (r.get("node") or {}).get("unique_id") or ""
        if not uid.startswith("model."):
            continue

        dev_db = schema = table = None
        rel = r.get("relation_name", "")
        if rel:
            dev_db, schema, table = parse_relation(rel)

        if not (dev_db and schema and table) or not is_user_db(dev_db, user_root):
            continue

        (
            with_prod if (not prod_model_ids or uid in prod_model_ids) else without_prod
        ).append((dev_db, schema, table))

    if not with_prod and not without_prod:
        sys.exit(
            f"No successful models for your DB in {os.path.basename(results_path)}"
        )

    out = []
    sections = [
        (with_prod, "Row Count Comparison Queries (Models in Production)", sql_compare),
        (without_prod, "Row Count Queries (New Models - Not in Production)", sql_new),
    ]

    for models, title, row_fn in sections:
        if not models:
            continue
        out.append(banner(title, f"User DB: {user_root} | {len(models)} models"))
        for t in sorted(models, key=lambda x: x[2]):
            out.append(row_fn(*t))

    sql_text = "".join(out)
    out_path = "target/row_count_queries.sql"
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w") as f:
        f.write(sql_text)
    print(f"Wrote SQL to {out_path}")

    if args.open or os.environ.get("OPEN", "").lower() in ("true", "1", "yes"):
        os.system(f"open {out_path}")


if __name__ == "__main__":
    main()
