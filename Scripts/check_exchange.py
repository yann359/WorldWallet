"""Optional network smoke test for the fiat catalog. Never reads a ledger or sends chosen pairs."""
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from decimal import Decimal, localcontext
import itertools
import json
from pathlib import Path
import re
from urllib.request import Request, urlopen


def public_json(url):
    with urlopen(Request(url, headers={"Accept": "application/json"}), timeout=25) as response:
        return json.load(response, parse_float=Decimal, parse_int=Decimal)


def check():
    catalog = Path(__file__).resolve().parents[1] / "WorldWallet/Core/CurrencyCatalog.swift"
    codes = set(re.findall(r'Currency\(code: "([A-Z]{3})"', catalog.read_text(encoding="utf-8")))
    assert codes and not codes.intersection({"XAU", "XAG", "XDR", "BTC", "ETH"})
    today = datetime.now(timezone.utc).date()
    start = today - timedelta(days=7)
    rows = public_json(f"https://api.frankfurter.dev/v2/rates?base=USD&from={start}&to={today}")
    tables = defaultdict(lambda: {"USD": Decimal(1)})
    for row in rows:
        assert row["base"] == "USD"
        code = row["quote"]
        if code in codes and row["rate"] > 0 and str(start) <= row["date"] <= str(today):
            tables[row["date"], "Frankfurter"][code] = row["rate"]
    for table in tables.values():
        if "VES" in table:
            table.setdefault("VED", table["VES"])  # ISO 4217 amendment 170
    backup = public_json("https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/usd.min.json")
    assert str(start) <= backup["date"] <= str(today) and backup["usd"]["usd"] == 1
    for code, rate in backup["usd"].items():
        if code.upper() in codes and code not in {"kpw", "syp"} and rate > 0:
            tables[backup["date"], "Exchange API"][code.upper()] = rate
    order = sorted(tables, reverse=True)
    if set(tables[max(key for key in tables if key[1] == "Frankfurter")]) == codes:
        order = [key for key in order if key[1] == "Frankfurter"]
    for source in ("Frankfurter", "Exchange API"):
        covered = set().union(*(table.keys() for (_, name), table in tables.items() if name == source))
        print(source, len(covered), "missing", sorted(codes - covered))
    used = Counter()
    with localcontext() as ctx:
        ctx.prec = 38
        for a, b in itertools.permutations(sorted(codes), 2):
            key = next((key for key in order if {a, b} <= tables[key].keys()), None)
            assert key, (a, b)
            values = tables[key]
            forward = values[b] / values[a]
            reverse = values[a] / values[b]
            assert forward > 0 and reverse > 0 and abs(forward * reverse - 1) < Decimal("1e-35"), (a, b)
            used[key] += 1
            if a in {"TWD", "MOP", "HKD", "TRY", "EGP", "VND"} and b == "CNY":
                print(a, b, *key, "both directions OK")
    print(len(codes), "codes,", sum(used.values()), "directed pairs", used)


if __name__ == "__main__":
    check()
