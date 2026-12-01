"""CTP 4 - Exercise 3: pseudonymisation is not anonymisation.
Part A: an UNSALTED hash of an email can be reversed by anyone who has a list of emails; a keyed HMAC cannot.
Part B: k-anonymity of a 'harmless' export (postal code + birth year + tier), then generalise and suppress.
Run:  python pseudo_kanon.py
"""
import hashlib, hmac, os, re
from pathlib import Path
import pandas as pd

HERE = Path(__file__).parent
DATA = HERE.parent / "shopfast-kit" / "data"

c = pd.read_csv(DATA / "customers.csv", dtype=str).drop_duplicates()
c["email"] = c["email"].str.strip().str.lower()
c = c[c["email"].notna()].copy()

# ---------- Part A ----------
c["email_sha256"] = c["email"].map(lambda e: hashlib.sha256(e.encode()).hexdigest())          # what a junior engineer ships

# TODO A1: keyed hash. The key comes from the environment (a secret manager in production), never from Git.
#          If it is not set, a random key is generated for this run.
SECRET = os.environ.get("SHOPFAST_HMAC_KEY", "").encode() or os.urandom(32)
c["email_hmac"] = c["email"].map(lambda e: hmac.new(SECRET, e.encode(), hashlib.sha256).hexdigest())

leaked = pd.read_csv(DATA / "marketing_campaign_export.csv", dtype=str)  # attacker has a list of emails
lookup = {hashlib.sha256(e.strip().lower().encode()).hexdigest(): e for e in leaked["email"].dropna()}
reid_plain = c["email_sha256"].map(lookup).notna().sum()
print(f"Part A - re-identified with a list of {len(lookup)} emails: plain SHA-256 = {reid_plain} of {len(c)} rows")

# TODO A2: same attack on email_hmac. The attacker hashes his 600 emails, but without SECRET he cannot
#          compute the same HMAC, so no value of his table matches.
reid_hmac = c["email_hmac"].map(lookup).notna().sum()
print(f"         same attack on HMAC-SHA256 with a secret key  = {reid_hmac} of {len(c)} rows")
print("         -> SHA-256 is public and deterministic: hash(known email) = stored hash. HMAC needs the key;")
print("            it is still PSEUDONYMISATION (whoever holds the key can re-identify), so GDPR still applies.")

# ---------- Part B ----------
c["birth_year"] = c["birth_date"].map(lambda v: int(re.search(r"(\d{4})", str(v)).group(1)) if re.search(r"(\d{4})", str(v)) else None)


def k_of(df, qi):
    """k = size of the group of identical quasi-identifier values each row belongs to (missing values = own group)."""
    s = df[qi].astype(str)
    return s.groupby(qi, dropna=False)[qi[0]].transform("size")


def report(label, df, qi):
    k = k_of(df, qi)
    print(f"{label:<46} unique (k=1): {int((k == 1).sum()):>4} of {len(df)} ({(k == 1).mean():.0%})"
          f" | k<5: {int((k < 5).sum()):>4} ({(k < 5).mean():.0%}) | median k = {int(k.median())}")
    return k


qi = ["postal_code", "birth_year", "loyalty_tier"]          # quasi-identifiers of a 'harmless' export
print()
report("Part B - postal code + birth year + tier", c, qi)

# TODO B1: postal code -> 2-digit department (leading zero restored first: '1300' -> '01300' -> '01'), year -> decade
c["department"] = c["postal_code"].str.zfill(5).str[:2]
c["birth_decade"] = (c["birth_year"] // 10 * 10).astype("Int64")
c["tier"] = c["loyalty_tier"].str.strip().str.lower().str.replace("platinium", "platinum")
report("B1 - department + decade + tier", c, ["department", "birth_decade", "tier"])

# TODO B2: generalise more - country instead of department
COUNTRY = {"FR": "FR", "FRANCE": "FR", "FRA": "FR", "DE": "DE", "GERMANY": "DE", "ALLEMAGNE": "DE", "DEU": "DE",
           "ES": "ES", "SPAIN": "ES", "ESPAGNE": "ES", "BE": "BE", "BELGIUM": "BE", "BELGIQUE": "BE", "BEL": "BE"}
c["country_code"] = c["country"].str.strip().str.upper().map(COUNTRY).fillna("unknown")
qi_final = ["country_code", "birth_decade", "tier"]
k = report("B2 - country + decade + tier", c, qi_final)

# TODO B3: suppress the rows whose group is smaller than 5
export = c.loc[k >= 5, qi_final]
lost = len(c) - len(export)
print(f"B3 - suppress k<5 -> export of {len(export)} rows, {lost} rows lost ({lost / len(c):.0%}), "
      f"min k = {int(k_of(export, qi_final).min())}")
export.to_csv(HERE / "customers_k5_export.csv", index=False)

print("\nWhen is an export anonymous enough to leave ShopFast?")
print(" 1. Only when every combination of quasi-identifiers covers at least 5 people (k>=5, 10 for sensitive data) and no direct identifier or hash is left.")
print(" 2. Hashes and IDs are pseudonymisation, not anonymisation: if a key or a lookup list can link a row back, GDPR still applies.")
print(" 3. Check it on the real file before every export (this script), accept the loss of detail, and let the DPO sign off; otherwise share aggregates only.")
