"""
Phase 0 - PhatBuns Data Quality Report (read-only).
Reads the 10 CSVs in C:\\power-bi\\data, validates them, writes DATA_QUALITY_REPORT.md.
Does NOT modify any source CSV.
"""
import os
import json
import pandas as pd
import numpy as np
from datetime import datetime

DATA = r"C:\power-bi\data"
OUT = r"C:\power-bi\DATA_QUALITY_REPORT.md"

HQ_ID = "0f93abf2-51a9-432f-9a19-e696e87022ca"  # Phatbuns Head Office

FILES = [
    "stores", "profiles", "suppliers",           # dimensions
    "daily_sales", "shifts", "attendance",        # facts
    "receipts", "inventory_items",
    "logit_submissions", "compliance_completions",
]

# Foreign keys: (child_col, parent_file, parent_col)
FKS = {
    "daily_sales":            [("store_id", "stores", "id")],
    "shifts":                 [("store_id", "stores", "id"), ("user_id", "profiles", "id")],
    "attendance":             [("store_id", "stores", "id"), ("user_id", "profiles", "id"),
                               ("shift_id", "shifts", "id")],
    "receipts":               [("store_id", "stores", "id"), ("user_id", "profiles", "id"),
                               ("supplier_id", "suppliers", "id")],
    "inventory_items":        [("store_id", "stores", "id"), ("supplier_id", "suppliers", "id")],
    "suppliers":              [("store_id", "stores", "id")],
    "logit_submissions":      [("store_id", "stores", "id"), ("user_id", "profiles", "id")],
    "compliance_completions": [("store_id", "stores", "id"), ("user_id", "profiles", "id")],
}

DATE_COLS = {  # columns to treat as date/datetime for range reporting
    "stores": ["created_at", "updated_at"],
    "profiles": ["updated_at"],
    "suppliers": ["created_at"],
    "daily_sales": ["sale_date", "created_at"],
    "shifts": ["shift_date", "created_at", "updated_at", "published_at"],
    "attendance": ["clock_in", "clock_out", "created_at", "updated_at"],
    "receipts": ["date", "created_at"],
    "inventory_items": ["expiry_date", "created_at", "updated_at"],
    "logit_submissions": ["submitted_at", "created_at"],
    "compliance_completions": ["completed_at"],
}

lines = []
def w(s=""):
    lines.append(s)

# ---- load everything as strings first (raw) then a typed copy ----
raw = {}
for f in FILES:
    raw[f] = pd.read_csv(os.path.join(DATA, f + ".csv"), dtype=str, keep_default_na=False)

def blanks(series):
    """count values that are blank/empty (our CSVs use '' not NaN because keep_default_na=False)"""
    return int((series.astype(str).str.strip() == "").sum())

def to_num(series):
    return pd.to_numeric(series.replace("", np.nan), errors="coerce")

def to_dt(series):
    # format='mixed' -> parse each value independently (some rows have fractional
    # seconds, some don't; without this pandas 3.0 coerces the odd ones to NaT).
    return pd.to_datetime(series.replace("", np.nan), errors="coerce", utc=True, format="mixed")

findings = []  # (severity, table, text)  severity: CRITICAL/HIGH/MEDIUM/LOW/INFO
SEV_ORDER = {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3, "INFO": 4}
def flag(sev, table, text):
    findings.append((sev, table, text))

# ================= HEADER =================
w(f"# PhatBuns — Phase 0 Data Quality Report")
w()
w(f"*Generated {datetime.now():%Y-%m-%d %H:%M} from `{DATA}` (source CSVs unmodified).*")
w()
w("Head Office store_id = `" + HQ_ID + "` (flagged separately in fact tables).")
w()

# ================= SCHEMA-vs-BRIEF MISMATCHES (known, high value) =================
w("## 0. Schema differs from the project brief (read this first)")
w()
w("| Brief expected | Actual data | Impact |")
w("|---|---|---|")
w("| `daily_sales`: total_sales / cash_sales / card_sales / delivery_sales (wide) | `sale_date, channel, brand, amount` — **long / tall** (one row per channel) | Delivery% and Cash-vs-Card become **channel filters/measures**, not column ratios. No `total_sales` column to reconcile against. |")
w("| `attendance.status` (on_time / late / early) | **no status column**; has clock_in/clock_out/total_hours/deducted_hours | Punctuality must be **derived**: compare `clock_in` to the matching shift `start_time`. |")
w("| `inventory … cost_per_unit` | **`buy_price`** | Inventory Valuation = `quantity * buy_price`. |")
w("| `suppliers`, `logit_submissions`, `compliance_completions` not detailed | present with extra cols | fine, but compliance is tiny (see below). |")
w()
flag("HIGH", "daily_sales", "daily_sales is LONG format (channel/amount), not the wide total/cash/card/delivery the brief assumed. Revenue split measures must pivot on `channel`.")
flag("HIGH", "attendance", "No punctuality `status` column exists. On-time/late must be derived from clock_in vs shift start_time.")

# ================= PER-TABLE =================
w("## 1. Per-table profile")
w()
store_ids = set(raw["stores"]["id"])
profile_ids = set(raw["profiles"]["id"])
supplier_ids = set(raw["suppliers"]["id"])
shift_ids = set(raw["shifts"]["id"])

for f in FILES:
    df = raw[f]
    w(f"### `{f}.csv`  — {len(df):,} rows, {len(df.columns)} cols")
    w()
    # inferred types + nulls
    w("| column | inferred type | blank/null | distinct |")
    w("|---|---|---:|---:|")
    for c in df.columns:
        s = df[c]
        num = to_num(s)
        dt = to_dt(s) if c in DATE_COLS.get(f, []) else None
        if c in DATE_COLS.get(f, []):
            typ = "datetime" if "T" in (s[s.astype(str).str.strip() != ""].iloc[0] if (s.astype(str).str.strip() != "").any() else "") else "date"
        elif num.notna().sum() >= max(1, (s.astype(str).str.strip() != "").sum()) and (s.astype(str).str.strip() != "").any():
            typ = "numeric"
        elif set(s.unique()) <= {"true", "false", ""}:
            typ = "boolean"
        else:
            typ = "text"
        nb = blanks(s)
        w(f"| {c} | {typ} | {nb} | {s.nunique()} |")
    w()
    # date ranges
    dranges = []
    for c in DATE_COLS.get(f, []):
        if c in df.columns:
            dt = to_dt(df[c])
            if dt.notna().any():
                dranges.append(f"`{c}` {dt.min():%Y-%m-%d} → {dt.max():%Y-%m-%d}")
    if dranges:
        w("**Date ranges:** " + "; ".join(dranges))
        w()
    # duplicate full rows
    dup_full = int(df.duplicated().sum())
    if dup_full:
        flag("MEDIUM", f, f"{dup_full} fully-duplicated row(s).")
        w(f"**Duplicate full rows:** {dup_full}")
    # duplicate PK
    if "id" in df.columns:
        dpk = int(df["id"].duplicated().sum())
        if dpk:
            flag("HIGH", f, f"{dpk} duplicate primary key(s) in `id`.")
            w(f"**Duplicate `id` (PK):** {dpk}")
        else:
            w(f"**Duplicate `id` (PK):** 0")
    w()

# ================= REFERENTIAL INTEGRITY =================
w("## 2. Referential integrity")
w()
parents = {"stores": store_ids, "profiles": profile_ids, "suppliers": supplier_ids, "shifts": shift_ids}
w("| child table | FK column | -> parent | missing (blank) | orphans (present but not found) |")
w("|---|---|---|---:|---:|")
for f, fks in FKS.items():
    df = raw[f]
    for col, pfile, pcol in fks:
        if col not in df.columns:
            continue
        pset = parents.get(pfile, set(raw[pfile][pcol]))
        vals = df[col].astype(str).str.strip()
        missing = int((vals == "").sum())
        present = vals[vals != ""]
        orphans = int((~present.isin(pset)).sum())
        w(f"| {f} | {col} | {pfile}.{pcol} | {missing} | {orphans} |")
        if orphans:
            flag("HIGH", f, f"{orphans} orphan `{col}` value(s) not found in {pfile}.{pcol}.")
        if missing and col == "store_id":
            flag("MEDIUM", f, f"{missing} row(s) have blank store_id (can't attribute to a branch).")
        if missing and col == "supplier_id":
            flag("LOW", f, f"{missing} row(s) have blank supplier_id (supplier not linked; name may be free-text).")
w()

# ================= BRANCH COVERAGE / HEAD OFFICE =================
w("## 3. Branch coverage & Head Office rows in facts")
w()
name_by_id = dict(zip(raw["stores"]["id"], raw["stores"]["name"]))
w("| fact table | rows | distinct store_id | HQ rows | blank store_id | per-branch |")
w("|---|---:|---:|---:|---:|---|")
for f in ["daily_sales", "shifts", "attendance", "receipts", "inventory_items",
          "logit_submissions", "compliance_completions"]:
    df = raw[f]
    if "store_id" not in df.columns:
        continue
    sid = df["store_id"].astype(str).str.strip()
    vc = sid[sid != ""].value_counts()
    hq = int((sid == HQ_ID).sum())
    blank = int((sid == "").sum())
    per = ", ".join(f"{name_by_id.get(k, k[:8])}={v}" for k, v in vc.items())
    w(f"| {f} | {len(df)} | {sid[sid!=''].nunique()} | {hq} | {blank} | {per} |")
    if hq:
        flag("MEDIUM", f, f"{hq} Head Office row(s) in a fact table — exclude from branch sales analysis.")
# single-branch warning
ds_branches = raw["daily_sales"]["store_id"].astype(str).str.strip()
if ds_branches[ds_branches != ""].nunique() <= 1:
    flag("CRITICAL", "daily_sales",
         "Sales data covers only ONE store (Derby). The other 4 branches were created 2026-07-18 and have no sales — a multi-branch comparison visual will show a single bar.")
w()

# ================= LOGIC CHECKS =================
w("## 4. Logic checks")
w()

# --- attendance: clock_out before clock_in, hours sanity ---
att = raw["attendance"].copy()
ci = to_dt(att["clock_in"]); co = to_dt(att["clock_out"])
both = ci.notna() & co.notna()
neg = int((both & (co < ci)).sum())
open_shifts = int((ci.notna() & co.isna()).sum())
comp_hours = (co - ci).dt.total_seconds() / 3600
th = to_num(att["total_hours"])
mismatch = int((both & th.notna() & ((comp_hours - th).abs() > 0.5)).sum())
w(f"- **attendance clock_out < clock_in:** {neg}")
w(f"- **attendance open (clock_in, no clock_out):** {open_shifts}")
w(f"- **attendance total_hours vs computed (>0.5h diff):** {mismatch}")
w(f"- **attendance negative total_hours:** {int((th < 0).sum())}")
if neg: flag("HIGH", "attendance", f"{neg} record(s) clock_out earlier than clock_in.")
if open_shifts: flag("MEDIUM", "attendance", f"{open_shifts} open attendance record(s) (no clock_out) — will skew worked-hours.")
if mismatch: flag("LOW", "attendance", f"{mismatch} record(s) where stored total_hours disagrees with clock_out-clock_in by >0.5h (deductions?).")

# --- shifts: end before start = OVERNIGHT (normal for a late-night restaurant),
#     end == start = zero-length (real problem) ---
sh = raw["shifts"].copy()
st = pd.to_datetime(sh["start_time"], format="%H:%M:%S", errors="coerce")
en = pd.to_datetime(sh["end_time"], format="%H:%M:%S", errors="coerce")
overnight = (en < st) & st.notna() & en.notna()          # e.g. 17:00 -> 02:00
zero_len = (en == st) & st.notna() & en.notna()          # e.g. 17:00 -> 17:00
w(f"- **shifts end_time < start_time (OVERNIGHT — add 1 day for hours):** {int(overnight.sum())}")
w(f"  - end-time spread of overnight shifts: " + ", ".join(f"{k}={v}" for k, v in sh.loc[overnight, 'end_time'].value_counts().head(8).items()))
w(f"- **shifts end_time == start_time (zero-length, suspect):** {int(zero_len.sum())}")
w(f"- **shifts with blank start or end time:** {int((st.isna() | en.isna()).sum())}")
if int(overnight.sum()): flag("INFO", "shifts", f"{int(overnight.sum())} overnight shifts (end < start). NOT errors — but Scheduled Hours DAX must add 1 day when end < start, else hours go negative.")
if int(zero_len.sum()): flag("MEDIUM", "shifts", f"{int(zero_len.sum())} shift(s) with end_time == start_time (zero-length shift).")

# --- daily_sales: negatives, channels ---
ds = raw["daily_sales"].copy()
amt = to_num(ds["amount"])
w(f"- **daily_sales non-positive amount:** {int((amt <= 0).sum())}  (negatives: {int((amt < 0).sum())})")
w(f"- **daily_sales channels present:** " + ", ".join(f"{k}={v}" for k, v in ds['channel'].value_counts().items()))
w(f"- **daily_sales brands present:** " + ", ".join(f"{k}={v}" for k, v in ds['brand'].value_counts().items()))
if int((amt < 0).sum()): flag("HIGH", "daily_sales", f"{int((amt<0).sum())} negative sales amount(s).")

# --- receipts: negatives, tax > total ---
rc = raw["receipts"].copy()
tot = to_num(rc["total_amount"]); tax = to_num(rc["tax_amount"])
w(f"- **receipts negative total_amount:** {int((tot < 0).sum())}")
w(f"- **receipts tax_amount > total_amount:** {int((tax > tot).sum())}")
w(f"- **receipts is_duplicate=true:** {int((rc['is_duplicate'].str.strip()=='true').sum())}")
if int((tax > tot).sum()): flag("MEDIUM", "receipts", f"{int((tax>tot).sum())} receipt(s) with tax > total.")

# --- inventory: negative qty / price, zero-qty ---
inv = raw["inventory_items"].copy()
qty = to_num(inv["quantity"]); bp = to_num(inv["buy_price"])
w(f"- **inventory negative quantity:** {int((qty < 0).sum())}")
w(f"- **inventory buy_price = 0:** {int((bp == 0).sum())}  (valuation will be understated)")
w(f"- **inventory quantity = 0:** {int((qty == 0).sum())}")
if int((bp == 0).sum()): flag("MEDIUM", "inventory_items", f"{int((bp==0).sum())} item(s) have buy_price 0 — Inventory Valuation understated.")
w()

# ================= FINDINGS BY SEVERITY =================
w("## 5. Findings, ordered by severity")
w()
findings.sort(key=lambda x: SEV_ORDER[x[0]])
w("| severity | table | finding |")
w("|---|---|---|")
for sev, table, text in findings:
    w(f"| {sev} | {table} | {text} |")
w()

with open(OUT, "w", encoding="utf-8") as fh:
    fh.write("\n".join(lines))

print("Wrote", OUT)
print(f"{len(findings)} findings")
for sev in ["CRITICAL", "HIGH", "MEDIUM", "LOW", "INFO"]:
    n = sum(1 for s, _, _ in findings if s == sev)
    if n:
        print(f"  {sev}: {n}")
