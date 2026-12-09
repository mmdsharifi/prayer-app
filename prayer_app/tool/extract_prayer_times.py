#!/usr/bin/env python3
"""Builds assets/prayer_times/ from the Namoodev prayer-time API.

Data source (reference only, not a design source):
alamal_islamic_knowledge_revised-7.html — its city picker (`#h-city`, with
province names) and the API it reads:
  https://namoodev.ir/api/v1/getAddedCities
  https://namoodev.ir/api/v1/getTimes/{id}   (366 records, day 1 = 1 Farvardin)

Clean-up applied to the raw API data:
  * The tables were published in 2022 with Iranian daylight saving baked in:
    days 2..185 are one hour ahead (a few cities differ by a day, or have an
    extra one-hour error). Iran dropped DST, so each day's whole-hour offset is
    detected from dhuhr and removed.
  * Isolated typos (e.g. Bukan day 123 sunrise "04:35") are replaced by the
    average of the neighbouring days.
  * Afternoon cells written in 12-hour notation ("01:00" = 13:00) are fixed.
  * Empty cells or missing days are interpolated from the neighbouring days.
  * Asr: Hanafi cities use `asr_hanafi`; any city whose `asr` is empty
    ("00:00:00") falls back to `asr_hanafi`.

Usage:
  python3 tool/extract_prayer_times.py --raw DIR [--html FILE]
DIR holds cities.json (getAddedCities) and <id>.json (getTimes) per city;
download them with curl (Python's urllib may lack CA certificates):
  curl -s https://namoodev.ir/api/v1/getAddedCities -o DIR/cities.json
  curl -s https://namoodev.ir/api/v1/getTimes/22 -o DIR/22.json   # per id
"""
import argparse
import html as htmllib
import json
import os
import re
import sys

KEYS = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
PM_KEYS = {"dhuhr", "asr", "maghrib", "isha"}
DST_DAYS = range(2, 186)  # 2 Farvardin .. 30 Shahrivar (only used for logging)
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "prayer_times")


def minutes(value):
    if not isinstance(value, str) or not value or value.startswith("00:00"):
        return None
    h, m = value.split(":")[:2]
    return int(h) * 60 + int(m)


def fmt(total):
    total %= 1440
    return f"{total // 60}:{total % 60:02d}"


def provinces_from_html(path):
    if not path or not os.path.exists(path):
        return {}
    text = open(path, encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'<option[^>]*data-id="(\d+)"[^>]*data-prov="([^"]*)"', text):
        out[int(m.group(1))] = htmllib.unescape(m.group(2))
    return out


def remove_hour_offsets(series, label, log):
    """Undo whole-hour offsets per day (the source's old daylight time).

    Solar noon moves only about +-16 min over a year, so a day whose dhuhr is
    about an hour from the city's winter median is shifted by that hour; the
    whole day's row moves with it. Normally that is days 2..185 (+1h), but some
    cities end a day early or carry an extra one-hour error.
    """
    winter = sorted(v for v in series["dhuhr"][199:360] if v is not None)
    baseline = winter[len(winter) // 2]
    for i in range(366):
        dhuhr = series["dhuhr"][i]
        if dhuhr is None:
            continue
        hours = round((dhuhr - baseline) / 60)
        expected = 1 if (i + 1) in DST_DAYS else 0
        if hours != expected:
            log.append(f"{label} day {i + 1}: off by {hours:+d}h (usual {expected:+d}h)")
        if hours == 0:
            continue
        for k in KEYS:
            if series[k][i] is not None:
                series[k][i] -= hours * 60


def fill_gaps(series, label, log):
    """Fill empty days by interpolating between the nearest known days."""
    n = len(series)
    if sum(v is None for v in series) > 10:
        raise ValueError(f"{label}: too many empty days")
    for i in range(n):
        if series[i] is not None:
            continue
        b = next(j for j in range(1, n) if series[(i - j) % n] is not None)
        a = next(j for j in range(1, n) if series[(i + j) % n] is not None)
        before, after = series[(i - b) % n], series[(i + a) % n]
        series[i] = round(before + (after - before) * b / (a + b))
        log.append(f"{label} day {i + 1}: empty -> {fmt(series[i])}")


def repair(series, label, log):
    """Fix isolated outliers in a cyclic 366-day series of minutes."""
    n = len(series)
    for i in range(n):
        prev, nxt = series[(i - 1) % n], series[(i + 1) % n]
        # Real tables move smoothly (a couple of minutes a day at most).
        if abs(prev - nxt) <= 4 and abs(series[i] - (prev + nxt) / 2) >= 3:
            fixed = round((prev + nxt) / 2)
            log.append(f"{label} day {i + 1}: {fmt(series[i])} -> {fmt(fixed)}")
            series[i] = fixed


def extract_city(city, records, log):
    by_day = {int(r["day"]): r for r in records}
    missing = [d for d in range(1, 367) if d not in by_day]
    if len(missing) > 5:
        raise ValueError(f"{city['name']}: missing days {missing[:5]}")
    for d in missing:
        log.append(f"{city['name']}({city['id']}) day {d}: no record, interpolated")
        by_day[d] = {}
    hanafi = int(city.get("is_hanafi") or 0) == 1
    series = {k: [] for k in KEYS}
    for day in range(1, 367):
        r = by_day[day]
        if not r:
            for k in KEYS:
                series[k].append(None)
            continue
        asr_std, asr_han = minutes(r.get("asr")), minutes(r.get("asr_hanafi"))
        values = {
            "fajr": minutes(r["fajr"]),
            "sunrise": minutes(r["sunrise"]),
            "dhuhr": minutes(r["dhuhr"]),
            "asr": (asr_han if hanafi else asr_std) or asr_std or asr_han,
            "maghrib": minutes(r["maghrib"]),
            "isha": minutes(r["isha"]),
        }
        for k, v in values.items():
            # Some cells use 12-hour notation ("01:00" for 13:00).
            if v is not None and k in PM_KEYS and v < 9 * 60:
                log.append(f"{city['name']}({city['id']}) {k} day {day}: {fmt(v)} read as {fmt(v + 720)}")
                v += 720
            series[k].append(v)

    label = f"{city['name']}({city['id']})"
    remove_hour_offsets(series, label, log)
    for k in KEYS:
        fill_gaps(series[k], f"{label} {k}", log)
        repair(series[k], f"{label} {k}", log)

    days = []
    for i in range(366):
        row = [series[k][i] for k in KEYS]
        if row != sorted(row):
            raise ValueError(f"{label} day {i + 1}: times out of order {[fmt(v) for v in row]}")
        days.append(" ".join(fmt(v) for v in row))
    return days


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", required=True)
    ap.add_argument("--html")
    args = ap.parse_args()

    cities = json.load(open(os.path.join(args.raw, "cities.json"), encoding="utf-8"))
    cities = cities["data"] if isinstance(cities, dict) else cities
    provinces = provinces_from_html(args.html)
    os.makedirs(OUT_DIR, exist_ok=True)

    index, log = [], []
    for c in sorted(cities, key=lambda c: c["id"]):
        raw = json.load(open(os.path.join(args.raw, f"{c['id']}.json"), encoding="utf-8"))
        records = raw["data"] if isinstance(raw, dict) else raw
        days = extract_city(c, records, log)
        with open(os.path.join(OUT_DIR, f"{c['id']}.json"), "w", encoding="utf-8") as f:
            json.dump({"id": c["id"], "keys": KEYS, "days": days}, f, ensure_ascii=False, separators=(",", ":"))
        index.append({
            "id": c["id"],
            "name": c["name"].strip(),
            "province": provinces.get(c["id"], ""),
            "lat": round(float(c["latitude"]), 6),
            "lon": round(float(c["longitude"]), 6),
            "hanafi": int(c.get("is_hanafi") or 0) == 1,
        })
    with open(os.path.join(OUT_DIR, "cities.json"), "w", encoding="utf-8") as f:
        json.dump({"source": "namoodev.ir API via alamal_islamic_knowledge_revised-7.html",
                   "default_city_id": 22, "cities": index}, f, ensure_ascii=False, indent=1)

    print(f"{len(index)} cities written to {os.path.normpath(OUT_DIR)}")
    for line in log:
        print("  repaired", line)


if __name__ == "__main__":
    sys.exit(main())
