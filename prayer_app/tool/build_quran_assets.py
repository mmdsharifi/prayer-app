#!/usr/bin/env python3
"""Builds the bundled Quran assets from Tanzil sources (spec 000 Appendix A.2).

Inputs (download once into tool/sources/tanzil/, not committed):
  https://tanzil.net/res/text/quran-uthmani.xml   (Uthmani v1.1, CC BY 3.0)
  https://tanzil.net/res/text/metadata/quran-data.xml

Outputs:
  assets/quran/quran.json  {"source", "copyright", "bismillah": [str|null x114], "suras": [[ayah, ...], ...]}
                           The text is copied unmodified; the Tanzil copyright block is kept.
  assets/quran/meta.json   surah names (Arabic, Persian, transliteration), ayah counts,
                           Makki/Madani, juz / page starts and sajdas.

Run from prayer_app/:  python3 -I tool/build_quran_assets.py tool/sources/tanzil
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

# Common Persian names, in mushaf order.
FA_NAMES = (
    "فاتحه بقره آل‌عمران نساء مائده انعام اعراف انفال توبه یونس هود یوسف رعد ابراهیم حجر "
    "نحل اسراء کهف مریم طه انبیاء حج مؤمنون نور فرقان شعراء نمل قصص عنکبوت روم لقمان سجده "
    "احزاب سبأ فاطر یس صافات ص زمر غافر فصلت شوری زخرف دخان جاثیه احقاف محمد فتح حجرات ق "
    "ذاریات طور نجم قمر الرحمن واقعه حدید مجادله حشر ممتحنه صف جمعه منافقون تغابن طلاق "
    "تحریم ملک قلم حاقه معارج نوح جن مزمل مدثر قیامت انسان مرسلات نبأ نازعات عبس تکویر "
    "انفطار مطففین انشقاق بروج طارق اعلی غاشیه فجر بلد شمس لیل ضحی شرح تین علق قدر بینه "
    "زلزله عادیات قارعه تکاثر عصر همزه فیل قریش ماعون کوثر کافرون نصر مسد اخلاص فلق ناس"
).split()


def main(src: Path, out: Path) -> None:
    assert len(FA_NAMES) == 114, len(FA_NAMES)
    raw = (src / "quran-uthmani.xml").read_text(encoding="utf-8")
    copyright_block = re.search(r"<!--(.*?)-->", raw, re.S).group(1).strip()
    root = ET.fromstring(raw)

    # Each surah keeps its own bismillah attribute: 95 and 97 carry a shadda variant.
    suras, bismillah = [], []
    for s in root.iter("sura"):
        ayas = list(s.iter("aya"))
        bismillah.append(ayas[0].get("bismillah"))
        suras.append([a.get("text") for a in ayas])

    data = ET.parse(src / "quran-data.xml").getroot()
    sura_meta = []
    for s in data.find("suras"):
        i = int(s.get("index"))
        sura_meta.append({
            "n": i,
            "ar": s.get("name"),
            "fa": FA_NAMES[i - 1],
            "tr": s.get("tname"),
            "ayahs": int(s.get("ayas")),
            "type": "meccan" if s.get("type") == "Meccan" else "medinan",
            "order": int(s.get("order")),
            # Tanzil puts the bismillah inside al-Fatiha (ayah 1) and omits it in at-Tawba.
        })
    starts = lambda tag: [[int(e.get("sura")), int(e.get("aya"))] for e in data.find(tag)]
    meta = {
        "source": "Tanzil Quran Text (Uthmani, version 1.1), https://tanzil.net",
        "suras": sura_meta,
        "juz": starts("juzs"),
        "pages": starts("pages"),
        "sajdas": [[int(e.get("sura")), int(e.get("aya")), e.get("type")] for e in data.find("sajdas")],
    }

    # Sanity: the shape the app relies on (QDATA tests check the same).
    assert len(suras) == 114 and sum(map(len, suras)) == 6236
    assert [len(x) for x in suras] == [m["ayahs"] for m in sura_meta]
    assert [i + 1 for i, b in enumerate(bismillah) if b is None] == [1, 9]
    assert len(meta["juz"]) == 30 and len(meta["pages"]) == 604

    out.mkdir(parents=True, exist_ok=True)
    quran = {
        "source": meta["source"],
        "copyright": copyright_block,
        "bismillah": bismillah,
        "suras": suras,
    }
    (out / "quran.json").write_text(json.dumps(quran, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (out / "meta.json").write_text(json.dumps(meta, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    for f in ("quran.json", "meta.json"):
        print(f, (out / f).stat().st_size, "bytes")


if __name__ == "__main__":
    main(Path(sys.argv[1] if len(sys.argv) > 1 else "tool/sources/tanzil"), Path("assets/quran"))
