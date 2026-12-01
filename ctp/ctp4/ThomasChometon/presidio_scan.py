"""CTP 4 - Exercise 1b: find and redact PII hidden in the free text of support tickets with Microsoft Presidio.
Run:  python presidio_scan.py            -> pii_findings.csv + support_tickets_redacted.csv
      python presidio_scan.py --db 10423 -> re-scan the tickets of one customer in PostgreSQL (erasure proof, Ex 4)
"""
import sys
from pathlib import Path
import pandas as pd
from presidio_analyzer import AnalyzerEngine, Pattern, PatternRecognizer
from presidio_analyzer.nlp_engine import NlpEngineProvider
from presidio_analyzer.predefined_recognizers import PhoneRecognizer
from presidio_anonymizer import AnonymizerEngine
from presidio_anonymizer.entities import OperatorConfig

HERE = Path(__file__).parent

# 1. Small English model (fits 8 GB laptops)
nlp = NlpEngineProvider(nlp_configuration={"nlp_engine_name": "spacy",
                                           "models": [{"lang_code": "en", "model_name": "en_core_web_sm"}]}).create_engine()
analyzer = AnalyzerEngine(nlp_engine=nlp, supported_languages=["en"])

# TODO 2: the default phone recognizer knows US, GB, DE, FR, IL, IN, CA, BR - ShopFast also sells in Belgium and Spain
analyzer.registry.add_recognizer(PhoneRecognizer(supported_regions=["BE", "ES"]))

# Tuning: postal addresses ("96, rue Maurice Poirier, 15397 Saint Emmanuelboeuf", "14 rue Paul Bert, 69003 Lyon")
# were missed or tagged as PERSON - a custom recognizer catches the whole address as one entity.
analyzer.registry.add_recognizer(PatternRecognizer(
    supported_entity="POSTAL_ADDRESS",
    patterns=[Pattern("street + postal code + town",
                      r"(\d{1,4},?\s+)?(rue|avenue|boulevard|bd|chemin|place|allée|impasse|quai|calle|straße|strasse)\s[^,.\d]+,\s*\d{4,5}\s+[A-ZÀ-Ý][\w\-' ]+",
                      0.85)],
    context=["address", "deliver", "moved"]))

# Tuning: Belgian landlines like +32681447443 are not accepted by the phone library -> simple international pattern
analyzer.registry.add_recognizer(PatternRecognizer(
    supported_entity="PHONE_NUMBER",
    patterns=[Pattern("international number", r"\+\d{2}[\s.]?\d(?:[\s.]?\d){7,10}", 0.7)]))

# Tuning: the small spaCy model misses a lone first name after "Thanks," (42 of 109 tickets) or after
# "Name on the account:" -> context patterns catch them
analyzer.registry.add_recognizer(PatternRecognizer(
    supported_entity="PERSON",
    patterns=[Pattern("signature", r"(?<=Thanks, )\w[\w\-]+", 0.8),
              Pattern("account holder", r"(?<=Name on the account: )[^.]+", 0.8)]))

# TODO 4: entities tuned per column.
#  - message: names, contacts, bank and card numbers, addresses. NO DATE_TIME: 539 hits, ~85 % were order numbers.
#  - agent_notes: only "Customer born YYYY-MM-DD" contains PII -> DATE_TIME only (here every hit is a birth date).
ENTITIES = {
    "message": ["PERSON", "EMAIL_ADDRESS", "PHONE_NUMBER", "IBAN_CODE", "CREDIT_CARD", "LOCATION", "POSTAL_ADDRESS"],
    "agent_notes": ["DATE_TIME", "PERSON"],
}
THRESHOLD = 0.4


def scan(text, column):
    return analyzer.analyze(text=text, language="en", entities=ENTITIES[column], score_threshold=THRESHOLD)


# TODO 5: redact - each finding is replaced by its type, e.g. <PHONE_NUMBER>
anonymizer = AnonymizerEngine()
OPERATORS = {"DEFAULT": OperatorConfig("replace", {"new_value": "<REDACTED>"})}


def redact(text, column):
    findings = scan(text, column)
    if not findings:
        return text
    ops = {f.entity_type: OperatorConfig("replace", {"new_value": f"<{f.entity_type}>"}) for f in findings}
    return anonymizer.anonymize(text=text, analyzer_results=findings, operators={**OPERATORS, **ops}).text


def scan_tickets(df):
    hits = []
    for _, row in df.iterrows():
        for col in ENTITIES:
            for r in scan(row[col], col):
                hits.append({"ticket_id": row["ticket_id"], "column": col, "entity": r.entity_type,
                             "text": row[col][r.start:r.end], "score": round(r.score, 2)})
    return pd.DataFrame(hits, columns=["ticket_id", "column", "entity", "text", "score"])


if __name__ == "__main__" and "--db" in sys.argv:
    # Erasure proof (Ex 4): re-scan the tickets of one customer directly in PostgreSQL
    import psycopg2
    cid = sys.argv[sys.argv.index("--db") + 1]
    con = psycopg2.connect(host="localhost", port=5432, dbname="shopfast", user="shopfast_admin", password="shopfast_admin")
    df = pd.read_sql("select ticket_id, coalesce(message,'') as message, coalesce(agent_notes,'') as agent_notes "
                     "from raw.support_tickets where customer_id = %s", con, params=(cid,))
    hits = scan_tickets(df)
    print(f"Tickets of customer {cid}: {len(df)} | PII findings: {len(hits)}")
    for _, t in df.iterrows():
        print(f"  ticket {t.ticket_id}: message={t.message!r} notes={t.agent_notes!r}")
    print("PRESIDIO RE-SCAN:", "CLEAN - no PII left" if hits.empty else hits.to_string(index=False))

elif __name__ == "__main__":
    df = pd.read_csv(HERE.parent / "shopfast-kit" / "data" / "support_tickets.csv", dtype=str).fillna("")
    hits = scan_tickets(df)
    hits.to_csv(HERE / "pii_findings.csv", index=False)
    print(hits.groupby(["column", "entity"]).size().to_string())

    red = df.copy()
    for col in ENTITIES:
        red[col] = [redact(t, col) for t in red[col]]
    red.to_csv(HERE / "support_tickets_redacted.csv", index=False)
    print(f"\nWritten: pii_findings.csv ({len(hits)} findings) and support_tickets_redacted.csv ({len(red)} tickets)")
