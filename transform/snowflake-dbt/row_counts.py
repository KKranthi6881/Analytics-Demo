"""
Script flow:
1. Pick target/build_results.json or run_results.json. Prefer the most recently updated file (ie. if you 
run build-changes and then dbt run afterwards, it should prefer the run_results.json over the build_results.json)
2. Read your DB root name from ~/.dbt/profiles.yml (gitlab-snowflake target)
3. Load reference_state/manifest.json to know prod models
4. Collect successful models from the results file, only from your DB. 
5. Print SQL row-count queries to row_count_queries.sql and automatically open the file:
   - If model exists in prod → dev vs prod comparison
   - If new → dev-only count
"""

import json, yaml, sys, os, argparse
from datetime import datetime

BUILD_RESULTS = "target/build_results.json"
RUN_RESULTS = "target/run_results.json"
CUR_MANIFEST = "target/manifest.json"
REF_MANIFEST = "reference_state/manifest.json"
PROFILES_YML = os.path.expanduser("~/.dbt/profiles.yml")
PROFILE_NAME = "gitlab-snowflake"


def _gen_at(path):
    try:
        with open(path, "r") as f:
            s = json.load(f)["metadata"]["generated_at"]
        return datetime.fromisoformat(s.replace("Z", "+00:00"))
    except Exception:
        return datetime.fromtimestamp(os.path.getmtime(path))


def pick_results_path():
    candidates = []
    for p in (BUILD_RESULTS, RUN_RESULTS):
        if os.path.exists(p):
            candidates.append((p, _gen_at(p)))
    if not candidates:
        sys.exit(
            "No results file at target/build_results.json or target/run_results.json"
        )
    # newest first
    candidates.sort(key=lambda x: x[1], reverse=True)
    return candidates[0][0]


def load_user_db_root():
    with open(PROFILES_YML, "r") as f:
        profiles = yaml.safe_load(f)
    return list(profiles[PROFILE_NAME]["outputs"].values())[0]["database"]


def parse_relation(rel: str):
    p = rel.replace('"', "").split(".")
    return p if len(p) == 3 else (None, None, None)


def is_user_db(dev_db: str, root: str):
    return dev_db and dev_db.upper().startswith(root.upper() + "_")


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


def main():
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument(
        "-o", "--out", default="target/row_count_queries.sql"
    )  # use "-" for stdout
    args = ap.parse_args()

    results_path = pick_results_path()
    user_root = load_user_db_root()

    cur_nodes = {}
    if os.path.exists(CUR_MANIFEST):
        with open(CUR_MANIFEST, "r") as f:
            cur_nodes = json.load(f).get("nodes", {})

    prod_model_ids = set()
    if os.path.exists(REF_MANIFEST):
        with open(REF_MANIFEST, "r") as f:
            prod_model_ids = {
                nid for nid in json.load(f).get("nodes", {}) if nid.startswith("model.")
            }

    with open(results_path, "r") as f:
        data = json.load(f)

    with_prod, without_prod = [], []
    for r in data.get("results", []):
        if r.get("status") != "success":
            continue
        uid = r.get("unique_id", "")
        if not uid.startswith("model."):
            continue

        dev_db = schema = table = None
        rel = r.get("relation_name", "")
        if rel:
            dev_db, schema, table = parse_relation(rel)
        if not dev_db and uid in cur_nodes:
            n = cur_nodes[uid]
            dev_db, schema, table = (
                n.get("database"),
                n.get("schema"),
                (n.get("alias") or n.get("name")),
            )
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
    if with_prod:
        out.append(
            f"""-- Row Count Comparison Queries (Models in Production)
-- User DB root: {user_root}
-- {len(with_prod)} models
{"-"*60}

"""
        )
        for t in sorted(with_prod, key=lambda x: x[2]):
            out.append(sql_compare(*t))

    if without_prod:
        out.append(
            f"""-- Row Count Queries (New Models - Not in Production)
-- {len(without_prod)} models
{"-"*60}

"""
        )
        for t in sorted(without_prod, key=lambda x: x[2]):
            out.append(sql_new(*t))

    sql_text = "".join(out)
    if args.out == "-":
        sys.stdout.write(sql_text)
    else:
        os.makedirs(os.path.dirname(args.out) or ".", exist_ok=True)
        with open(args.out, "w") as f:
            f.write(sql_text)
        print(f"Wrote SQL to {args.out}")

        os.system(f"open {args.out}")


if __name__ == "__main__":
    main()
