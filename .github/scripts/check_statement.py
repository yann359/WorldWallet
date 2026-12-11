"""Read the synthetic dashboard fixture exported by XCTest with independent ZIP/XML/CSV readers."""
import csv
import io
import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET
import zipfile

root = Path(sys.argv[1])
attachments = json.loads((root / "manifest.json").read_text(encoding="utf-8"))


def fixture(name):
    matches = [root / a["exportedFileName"] for test in attachments for a in test["attachments"]
               if name in a["suggestedHumanReadableName"]]
    if len(matches) != 1:
        raise ValueError(f"Missing or duplicate synthetic export: {name}")
    return matches[0].read_bytes()


expected = '=1+1,\n"测试" & <tag>'
rows = list(csv.reader(io.StringIO(fixture("ww-report-csv").decode("utf-8-sig"))))
assert len(rows) == 2 and rows[1][12] == "'" + expected and rows[1][3] == "23"
with zipfile.ZipFile(io.BytesIO(fixture("ww-report-xlsx"))) as book:
    assert book.testzip() is None
    documents = {key: ET.fromstring(book.read(key)) for key in book.namelist()}
    assert documents["_rels/.rels"][0].get("Target") == "xl/workbook.xml"
    assert documents["xl/_rels/workbook.xml.rels"][0].get("Target") == "worksheets/sheet1.xml"
    sheet = documents["xl/worksheets/sheet1.xml"]
    assert sheet.find(".//{*}f") is None
    assert sheet.find(".//{*}c[@r='M2']/{*}is/{*}t").text == expected
    assert sheet.find(".//{*}c[@r='D2']/{*}v").text == "23"
    assert len(sheet.findall(".//{*}row")) == 2
print("Verified CSV quoting, Excel package CRC, worksheet, numeric cells and formula-safe text.")
