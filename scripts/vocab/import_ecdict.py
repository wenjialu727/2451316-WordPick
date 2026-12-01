#!/usr/bin/env python3
"""Build deterministic, source-auditable WordPick vocabulary resources."""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path

BAND_ORDER = ("cet4", "cet6", "ielts", "c2")
RESOURCE_SIZE_LIMIT = 20_000_000
BASIC_LIMIT = 2_800
SOURCE_FIELDS = ("phonetic", "definition", "translation", "pos", "tag", "frq", "exchange")
CSV_FIELDS = (
    "word", "phonetic", "definition", "translation", "pos", "collins", "oxford",
    "tag", "bnc", "frq", "exchange", "detail", "audio",
)
ASCII_LOWER = str.maketrans("ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz")
EDGE_PUNCTUATION = " \t\r\n.,!?;:\"“”()[]{}"
WORD_PATTERN = re.compile(r"[A-Za-z]+(?:[-'][A-Za-z]+)*")
SPLIT_MEANINGS = re.compile(r"\\n|\r\n|\r|\n")


class ImportFailure(Exception):
    pass


class ImportSizeFailure(ImportFailure):
    pass


def normalize_source_word(value: str) -> str:
    return value.strip().translate(ASCII_LOWER)


def normalize_word(value: str) -> str:
    return value.strip(EDGE_PUNCTUATION).translate(ASCII_LOWER)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def json_bytes(value: object) -> bytes:
    return (json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode("utf-8")


def split_meanings(value: str | None) -> list[str]:
    result: list[str] = []
    seen: set[str] = set()
    for part in SPLIT_MEANINGS.split(value or ""):
        cleaned = part.strip()
        if cleaned and cleaned not in seen:
            seen.add(cleaned)
            result.append(cleaned)
    return result


def fingerprint(row: dict[str, str]) -> bytes:
    return hashlib.sha256("\0".join(row.get(field, "") for field in SOURCE_FIELDS).encode("utf-8")).digest()


def open_csv(path: Path):
    handle = path.open("r", encoding="utf-8-sig", newline="")
    reader = csv.DictReader(handle)
    if reader.fieldnames != list(CSV_FIELDS):
        handle.close()
        raise ImportFailure(f"{path}: unexpected CSV fields {reader.fieldnames!r}")
    return handle, reader


def conflict(word: str, path: Path, first_line: int, second_line: int) -> ImportFailure:
    return ImportFailure(
        f"conflicting duplicate word {word!r} in {path.name} lines {first_line}, {second_line}"
    )


def ground_truth_words(path: Path) -> set[str]:
    document = json.loads(path.read_text(encoding="utf-8"))
    words: set[str] = set()

    def visit(value: object) -> None:
        if isinstance(value, dict):
            for key, child in value.items():
                if key == "text" and isinstance(child, str):
                    words.update(normalize_word(match.group(0)) for match in WORD_PATTERN.finditer(child))
                else:
                    visit(child)
        elif isinstance(value, list):
            for child in value:
                visit(child)

    visit(document)
    words.discard("")
    return words


def scan_selection(
    ecdict_path: Path,
    basic_limit: int,
) -> tuple[list[str], dict[str, list[str]], Counter, int]:
    basic_candidates: dict[str, tuple[int, int, bytes]] = {}
    tagged: dict[str, tuple[set[str], int, bytes]] = {}
    ignored_tags: Counter = Counter()
    source_rows = 0

    handle, reader = open_csv(ecdict_path)
    with handle:
        for row in reader:
            source_rows += 1
            word = normalize_source_word(row.get("word", ""))
            if not word:
                continue
            line = reader.line_num
            signature = fingerprint(row)
            try:
                frequency = int(row.get("frq", "") or 0)
            except ValueError as error:
                raise ImportFailure(f"invalid frq in {ecdict_path.name} line {line}") from error

            if frequency > 0 and word.isascii() and word.isalpha():
                previous = basic_candidates.get(word)
                if previous and previous[2] != signature:
                    raise conflict(word, ecdict_path, previous[1], line)
                basic_candidates.setdefault(word, (frequency, line, signature))

            tags = set((row.get("tag", "") or "").split())
            selected_tags = tags.intersection(BAND_ORDER)
            ignored_tags.update(sorted(tags.difference(BAND_ORDER)))
            if selected_tags:
                previous_tagged = tagged.get(word)
                if previous_tagged and previous_tagged[2] != signature:
                    raise conflict(word, ecdict_path, previous_tagged[1], line)
                tagged.setdefault(word, (selected_tags, line, signature))

    ranked = sorted(basic_candidates, key=lambda word: (basic_candidates[word][0], word))
    basic = ranked[:basic_limit]
    basic_set = set(basic)
    bands: dict[str, list[str]] = {band: [] for band in BAND_ORDER}
    for word in sorted(tagged):
        if word in basic_set:
            continue
        tags = tagged[word][0]
        for band in BAND_ORDER:
            if band in tags:
                bands[band].append(word)
                break
    return basic, bands, ignored_tags, source_rows


def read_lemma_mappings(path: Path) -> tuple[dict[str, tuple[str, int]], int]:
    mappings: dict[str, tuple[str, int]] = {}
    ambiguous: set[str] = set()
    with path.open("r", encoding="utf-8-sig") as handle:
        for line_number, raw_line in enumerate(handle, 1):
            line = raw_line.strip()
            if not line or line.startswith(";") or " -> " not in line:
                continue
            left, right = line.split(" -> ", 1)
            lemma = normalize_source_word(left.split("/", 1)[0])
            for raw_variant in right.split(","):
                variant = normalize_source_word(raw_variant)
                if not variant or not lemma or variant in ambiguous:
                    continue
                previous = mappings.get(variant)
                if previous and previous[0] != lemma:
                    ambiguous.add(variant)
                    del mappings[variant]
                else:
                    mappings[variant] = (lemma, line_number)
    return mappings, len(ambiguous)


def read_selected_records(
    ecdict_path: Path,
    selected: set[str],
    existing: dict[str, dict] | None = None,
) -> dict[str, dict]:
    records = {} if existing is None else existing
    signatures = {word: fingerprint(record["row"]) for word, record in records.items()}
    handle, reader = open_csv(ecdict_path)
    with handle:
        for row in reader:
            word = normalize_source_word(row.get("word", ""))
            if word not in selected:
                continue
            if word in records:
                if signatures[word] != fingerprint(row):
                    raise conflict(word, ecdict_path, records[word]["line"], reader.line_num)
                continue
            records[word] = {"row": dict(row), "line": reader.line_num}
            signatures[word] = fingerprint(row)
    return records


def exchange_base(row: dict[str, str]) -> str | None:
    for item in (row.get("exchange", "") or "").split("/"):
        kind, separator, value = item.partition(":")
        if separator and kind == "0":
            return normalize_source_word(value) or None
    return None


def dictionary_entry(word: str, record: dict, source_name: str = "ecdict.csv") -> dict:
    row = record["row"]
    return {
        "lemma": word,
        "phonetic": row.get("phonetic", "") or "",
        "partOfSpeech": row.get("pos", "") or "",
        "chineseMeanings": split_meanings(row.get("translation")),
        "englishMeanings": split_meanings(row.get("definition")),
        "source": {"file": source_name, "line": record["line"]},
    }


def build_outputs(
    ecdict_path: Path,
    lemma_path: Path,
    mini_path: Path,
    license_path: Path,
    ground_truth_path: Path,
    commit: str,
    basic_limit: int = BASIC_LIMIT,
    require_full_basic: bool = True,
) -> tuple[dict[str, bytes], dict]:
    basic, bands, ignored_tags, source_rows = scan_selection(ecdict_path, basic_limit)
    if require_full_basic and len(basic) != BASIC_LIMIT:
        raise ImportFailure(f"basic contains {len(basic)} words; expected {BASIC_LIMIT}")

    selected = set(basic)
    selected.update(word for words in bands.values() for word in words)
    selected.update(ground_truth_words(ground_truth_path))
    lemma_mappings, ambiguous_count = read_lemma_mappings(lemma_path)

    published_lemmas: dict[str, tuple[str, str, int]] = {}
    for variant, (lemma, line) in lemma_mappings.items():
        if variant in selected or lemma in selected:
            selected.add(lemma)
            published_lemmas[variant] = (lemma, "lemma.en.txt", line)

    records = read_selected_records(ecdict_path, selected)
    exchange_additions: set[str] = set()
    for word in sorted(selected):
        record = records.get(word)
        if not record:
            continue
        base = exchange_base(record["row"])
        if not base or word in published_lemmas:
            continue
        exchange_additions.add(base)
        published_lemmas[word] = (base, "ecdict.csv", record["line"])
    if exchange_additions:
        selected.update(exchange_additions)
        records = read_selected_records(ecdict_path, selected, records)

    # Never emit a lemma target that cannot be verified against a bundled dictionary record.
    lemma_output: dict[str, dict] = {}
    for variant, (lemma, source_name, line) in sorted(published_lemmas.items()):
        if variant != lemma and lemma in records:
            lemma_output[variant] = {
                "lemma": lemma,
                "source": {"file": source_name, "line": line},
            }

    # A generated band must be backed by the exact tag on its source row.
    for band, words in bands.items():
        for word in words:
            record = records.get(word)
            if not record or band not in (record["row"].get("tag", "") or "").split():
                line = record["line"] if record else "unknown"
                raise ImportFailure(f"unsupported band {band!r} for {word!r} at ecdict.csv line {line}")

    dictionary = {
        word: dictionary_entry(word, record)
        for word, record in sorted(records.items())
        if word in selected
    }
    basic_text = ("\n".join(basic) + ("\n" if basic else "")).encode("utf-8")
    outputs = {
        "basic.txt": basic_text,
        "bands.json": json_bytes(bands),
        "lemmas.json": json_bytes(lemma_output),
        "dictionary.json": json_bytes(dictionary),
        "LICENSE-ECDICT": license_path.read_bytes(),
    }

    input_paths = {
        "ecdict.csv": ecdict_path,
        "lemma.en.txt": lemma_path,
        "ecdict.mini.csv": mini_path,
        "LICENSE": license_path,
    }
    inputs = {}
    for name, path in input_paths.items():
        data = path.read_bytes()
        inputs[name] = {
            "url": f"https://raw.githubusercontent.com/skywind3000/ECDICT/{commit}/{name}",
            "commit": commit,
            "bytes": len(data),
            "sha256": sha256(data),
        }
    # Parse the mini source as a format check; it is not substituted for the full input.
    mini_handle, mini_reader = open_csv(mini_path)
    with mini_handle:
        mini_count = sum(1 for _ in mini_reader)

    counts = {
        "sourceRows": source_rows,
        "miniRows": mini_count,
        "basic": len(basic),
        "bands": {band: len(words) for band, words in bands.items()},
        "lemmas": len(lemma_output),
        "dictionary": len(dictionary),
        "ambiguousLemmaVariantsSkipped": ambiguous_count,
        "ignoredTags": dict(sorted(ignored_tags.items())),
    }
    manifest = {
        "schemaVersion": 1,
        "commit": commit,
        "basicRule": "frq > 0; ASCII letters only; frq ascending, then word ascending",
        "counts": counts,
        "inputs": inputs,
        "outputs": {
            name: {"bytes": len(data), "sha256": sha256(data)}
            for name, data in sorted(outputs.items())
        },
        "totalBytes": 0,
    }
    for _ in range(12):
        encoded = json_bytes(manifest)
        total = sum(len(data) for data in outputs.values()) + len(encoded)
        if manifest["totalBytes"] == total:
            break
        manifest["totalBytes"] = total
    else:
        raise ImportFailure("manifest size did not converge")
    outputs["manifest.json"] = json_bytes(manifest)
    return outputs, manifest


def run_import(
    ecdict_path: Path,
    lemma_path: Path,
    mini_path: Path,
    license_path: Path,
    ground_truth_path: Path,
    output_dir: Path,
    commit: str,
    basic_limit: int = BASIC_LIMIT,
    require_full_basic: bool = True,
    size_limit: int = RESOURCE_SIZE_LIMIT,
) -> dict:
    outputs, manifest = build_outputs(
        ecdict_path, lemma_path, mini_path, license_path, ground_truth_path,
        commit, basic_limit, require_full_basic,
    )
    total = sum(len(data) for data in outputs.values())
    if total != manifest["totalBytes"]:
        raise ImportFailure(f"manifest total {manifest['totalBytes']} does not match actual {total}")
    if total >= size_limit:
        raise ImportSizeFailure(f"generated resources are {total} bytes; limit is < {size_limit}")

    output_dir.mkdir(parents=True, exist_ok=True)
    for name, data in outputs.items():
        (output_dir / name).write_bytes(data)
    return manifest


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("ecdict", "lemma", "mini", "license", "ground-truth", "output"):
        parser.add_argument(f"--{name}", type=Path, required=True)
    parser.add_argument("--commit", required=True)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None, size_limit: int = RESOURCE_SIZE_LIMIT) -> int:
    args = parse_args(argv)
    try:
        manifest = run_import(
            args.ecdict, args.lemma, args.mini, args.license, args.ground_truth,
            args.output, args.commit, size_limit=size_limit,
        )
    except (ImportFailure, OSError, csv.Error, json.JSONDecodeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    print(f"commit={args.commit}")
    print(f"counts={json.dumps(manifest['counts'], ensure_ascii=False, sort_keys=True)}")
    print(f"totalBytes={manifest['totalBytes']}")
    for name, metadata in sorted(manifest["outputs"].items()):
        print(f"{name} bytes={metadata['bytes']} sha256={metadata['sha256']}")
    print(f"manifest.json bytes={(args.output / 'manifest.json').stat().st_size} sha256={sha256((args.output / 'manifest.json').read_bytes())}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
