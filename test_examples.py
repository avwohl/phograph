#!/usr/bin/env python3
"""Run each catalog example and check its results."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
EXAMPLES = ROOT / "examples"
BUILD = ROOT / "test_output"


def logs(*values):
    return "CONSOLE: " + "\n".join(
        "[log] " + json.dumps(value, ensure_ascii=False) for value in values
    )


# Use the file name so that the browser can change the display name.
EXPECTED = {
    "hello_world": logs("Hello, World!"),
    "word_frequency": 'OUTPUTS: 8 4 ("blue = 3" "breeze = 1" "sea = 2" "sky = 2")',
    "expression_calculator": "OUTPUTS: 11",
    "hp25": 'OUTPUTS: "0.00" "DEG   FIX 2" true true 0',
    "bike_dashboard": "OUTPUTS: 1680 240 340",
    "map_list": "OUTPUTS: (11 12 13)",
    "filter_list": "OUTPUTS: (3 7) (-4 0 -1)",
    "reduce_list": "OUTPUTS: 13",
    "handle_error": 'OUTPUTS: "division by zero"',
    "method_reference": "OUTPUTS: 36",
    "basic_arithmetic": "OUTPUTS: 14",
    "fibonacci": "OUTPUTS: 55",
    "factorial": "OUTPUTS: 120",
    "quadratic_formula": "OUTPUTS: 2 1",
    "temperature_converter": 'OUTPUTS: "212°F"',
    "string_reverse": 'OUTPUTS: "olleH"\n' + logs("olleH"),
    "word_count": "OUTPUTS: 5\n" + logs(5),
    "list_operations": "OUTPUTS: 1\n" + logs(1),
    "dictionary_phonebook": logs("Alice: 555-1234", "Bob: 555-5678"),
    "todo_list": logs("[x] Buy milk", "[ ] Walk dog", "[ ] Code"),
    "counter": "OUTPUTS: 3",
    "bank_account": "OUTPUTS: 150",
    "shapes__inheritance_": 'OUTPUTS: "circle r=5"',
    "point__init_": "OUTPUTS: 25",
    "email_validator": "OUTPUTS: true\n" + logs(True),
    "password_strength": logs(9, True),
    "shopping_cart": "OUTPUTS: 35",
    "validator": "OUTPUTS: false",
    "http_get": 'OUTPUTS: "No response from example.com"',
    "json_parse": "OUTPUTS: 42\n" + logs(42),
    "math__fibonacci": logs(55),
    "math__prime_check": logs(True),
    "crypto__sha_256_hash": logs(hashlib.sha256(b"Hello, Phograph!").hexdigest()),
    "crypto__uuid_generator": re.compile(
        r'CONSOLE: \[log\] "[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"'
    ),
    "fileio__write_and_read": "OUTPUTS: true true\n" + logs("Hello from Phograph!"),
    "locale__system_info": re.compile(
        r'CONSOLE: \[log\] "[a-zA-Z]+"\n\[log\] "[A-Z0-9]*"\n\[log\] "[^"\n]+"'
    ),
    "sound__play_sine_tone": logs(44100),
    "bitmap__red_square": f"OUTPUTS: {0xffff0000} {0xffffffff}",
}

# Width, height, frame count, and RGB values at selected points in the last frame.
CANVASES = {
    "bike_dashboard": (760, 464, 1, {
        (8, 8): "0f1c2d", (77, 320): "49ddd1", (77, 260): "0f1c2d",
        (377, 230): "ffb856", (377, 175): "0f1c2d", (676, 350): "49ddd1",
    }),
    "drawing_shapes": (400, 300, 1, {(75, 75): "ff0000", (260, 140): "0000ff"}),
    "bouncing_ball": (400, 300, 1, {(118, 117): "00ff00"}),
    "pong": (400, 300, 60, {(236, 169): "ffffff", (200, 45): "7f7f7f"}),
    "breakout": (400, 300, 60, {(229, 176): "ffffff", (15, 30): "ffa400"}),
    "snake": (400, 400, 60, {(134, 219): "00ff00", (247, 187): "ff0000"}),
    "asteroid_dodge": (400, 400, 60, {(195, 30): "7f7f7f", (10, 359): "00ffff"}),
}


def load_examples():
    catalog = json.loads((EXAMPLES / "catalog.json").read_text(encoding="utf-8"))
    entries = [entry for cat in catalog["categories"] for entry in cat["examples"]]
    files = [entry["file"] for entry in entries]
    if len(set(files)) != len(files):
        raise ValueError("The catalog lists a file more than once.")
    projects = {p.name for p in EXAMPLES.glob("*.json")} - {"catalog.json"}
    expected = {name + ".json" for name in EXPECTED.keys() | CANVASES.keys()}
    if set(files) != projects or projects != expected:
        mismatch = (set(files) ^ projects) | (projects ^ expected)
        raise ValueError(f"Check the catalog, files, and expected results for {sorted(mismatch)}")
    return entries


def compile_harness():
    subprocess.run(["cmake", "-S", ROOT / "phograph_core", "-B", BUILD, "-DBUILD_TESTING=ON"], check=True)
    subprocess.run(["cmake", "--build", BUILD, "--target", "test_harness", "--config", "Release", "--parallel"], check=True)
    name = "test_harness.exe" if os.name == "nt" else "test_harness"
    return next(path for path in (BUILD / "Release" / name, BUILD / name) if path.is_file())


def check_editor_models(entries, harness):
    # Bundle.main reads the examples directory next to the Swift executable.
    models = ROOT / "Phograph" / "Model"
    with tempfile.TemporaryDirectory(prefix="phograph-models-") as directory:
        executable = Path(directory) / "check_models"
        (executable.parent / "examples").symlink_to(EXAMPLES, target_is_directory=True)
        subprocess.run([
            "swiftc", models / "ExampleCatalog.swift", models / "GraphModel.swift",
            models / "LibraryModel.swift", models / "ProjectModel.swift",
            ROOT / "tests" / "test_example_models.swift", "-o", executable,
        ], check=True)
        subprocess.run([executable, directory, *(entry["name"] for entry in entries)], check=True)
        for index, entry in enumerate(entries):
            original = json.loads((EXAMPLES / entry["file"]).read_text(encoding="utf-8"))
            saved = json.loads((Path(directory) / f"project-{index}.json").read_text(encoding="utf-8"))
            # The Swift test moves one node in each case. All other data must survive.
            for project in (original, saved):
                for section in project["sections"]:
                    for owner in [section, *section.get("classes", [])]:
                        for method in owner.get("methods", []):
                            for case in method["cases"]:
                                for node in case["nodes"]:
                                    node.pop("position", None)
            if original != saved:
                raise AssertionError(f"Unexpected change to {entry['file']} after Save")
        for name, answer in (("edited", 21), ("reopened", 21), ("rewired", 28)):
            check_run(harness, Path(directory) / f"{name}.json", directory, f"OUTPUTS: {answer}")


def check_run(harness, path, directory, expected, *args):
    result = subprocess.run(
        [harness, path, "--silent", *args],
        env={**os.environ, "TMPDIR": str(directory), "TMP": str(directory), "TEMP": str(directory)},
        capture_output=True, encoding="utf-8", timeout=10,
    )
    lines = result.stdout.splitlines()
    if result.returncode or lines[:1] != ["STATUS: success"] or lines[-1:] != ["PASS"]:
        raise AssertionError(f"Exit {result.returncode}\n{result.stdout}{result.stderr}")
    actual = "\n".join(lines[1:-1])
    if isinstance(expected, re.Pattern):
        if expected.fullmatch(actual):
            return
    elif expected == actual:
        return
    raise AssertionError(f"Expected {expected!r}, got {actual!r}")


def check_canvas(harness, path, directory, output, samples=None):
    width, height, frames, pixels = CANVASES[path.stem]
    frame = directory / "frame.bgra"
    summary = f"CANVAS: {width}x{height} frames={frames}"
    check_run(harness, path, directory, f"{output}\n{summary}" if output else summary, "--frame", frame)
    data = frame.read_bytes()
    if len(data) != width * height * 4:
        raise AssertionError(f"Unexpected frame size of {len(data)} bytes")
    for (x, y), rgb in (samples or pixels).items():
        offset = (y * width + x) * 4
        bgra = data[offset:offset + 4]
        if bgra != bytes.fromhex(rgb)[::-1] + b"\xff":
            raise AssertionError(f"Pixel ({x}, {y}) should be #{rgb}, got BGRA {bgra.hex()}")


    if path.stem == "bike_dashboard":
        # A solid rectangle and a missing title must both fail this check.
        title = [data[4 * (y * width + x):4 * (y * width + x + 1)]
                 for y in range(18, 54) for x in range(34, 287)]
        ink = sum(pixel != bytes.fromhex("2d1c0fff") for pixel in title)
        if not 300 < ink < len(title) // 2:
            raise AssertionError(f"Expected a legible title, got {ink} foreground pixels")


def check_variant(harness, path, directory, old, new, expected, samples=None):
    variant = directory / path.name
    project = json.loads(path.read_text(encoding="utf-8"))
    replace_constant(project, old, new)
    variant.write_text(json.dumps(project, ensure_ascii=False), encoding="utf-8")
    if samples:
        check_canvas(harness, variant, directory, expected, samples)
    else:
        check_run(harness, variant, directory, expected)


def replace_constant(project, old, new):
    for section in project["sections"]:
        for method in section.get("methods", []):
            if method["name"] not in {"main", "/main"}:
                continue
            for node in method["cases"][0]["nodes"]:
                if node["type"] != "constant":
                    continue
                field = node["value"] if isinstance(node["value"], dict) else node
                if field["value"] == old:
                    field["value"] = new
                    return
    raise AssertionError(f"Missing input {old!r}")


def check_example(harness, path, directory):
    if path.stem in CANVASES:
        check_canvas(harness, path, directory, EXPECTED.get(path.stem))
    else:
        check_run(harness, path, directory, EXPECTED[path.stem])
    if path.stem == "http_get":
        # The harness simulates a failed request and two successful responses.
        check_run(harness, path, directory, "OUTPUTS: true", "--http-body", "<title>Example Domain</title>")
        check_run(harness, path, directory, "OUTPUTS: false", "--http-body", "<title>Other</title>")
    if path.stem == "fileio__write_and_read" and list(directory.iterdir()):
        raise AssertionError("The example left a temporary file.")

    # These inputs distinguish a correct graph from one that only works for its sample.
    variants = {
        "map_list": ([1, 2, 3], [], "OUTPUTS: ()"),
        "filter_list": ([-4, 3, 0, 7, -1], [], "OUTPUTS: () ()"),
        "reduce_list": ([4, 7, 2], [], "OUTPUTS: 0"),
        "handle_error": (0, 3, "OUTPUTS: 4"),
        "method_reference": ("square", "double", "OUTPUTS: 12"),
        "email_validator": ("user@example.com", "no-address-here", "OUTPUTS: false\n" + logs(False)),
        "word_count": ("the quick brown fox jumps", "  one   two  ", "OUTPUTS: 2\n" + logs(2)),
        "string_reverse": ("Hello", "abc", 'OUTPUTS: "cba"\n' + logs("cba")),
    }
    if path.stem in variants:
        old, new, expected = variants[path.stem]
        check_variant(harness, path, directory, old, new, expected)

    if path.stem == "map_list":
        check_variant(harness, path, directory, 10, -1, "OUTPUTS: (0 1 2)")
    if path.stem == "filter_list":
        check_variant(harness, path, directory, [-4, 3, 0, 7, -1], [0, 2, -3], "OUTPUTS: (2) (0 -3)")
    if path.stem == "reduce_list":
        check_variant(harness, path, directory, 0, 100, "OUTPUTS: 113")

    if path.stem == "word_frequency":
        text = "Blue sky, blue sea. Sea breeze, blue sky!"
        check_variant(harness, path, directory, text, "  Wind,\nWIND\train. ",
                      'OUTPUTS: 3 2 ("rain = 1" "wind = 2")')
        check_variant(harness, path, directory, text, " ...  ", "OUTPUTS: 0 0 ()")

    if path.stem == "expression_calculator":
        for expression, answer in [
            ("2+3*4", 14), ("(2+3)*4", 20), ("12/2/3", 2), ("21-3-4", 14),
            ("-6 * (2 - (9 - 4)) + 3.5", 21.5), ("8 / -4", -2),
            ("2 / (3 - 3)", "division by zero"),
            ("(1 + 2", "Missing closing parenthesis."),
            ("2 3", "Unexpected text after the expression."),
            ("2 +", "Expected a number or a parenthesis."),
            ("nan", "Expected a number or a parenthesis."),
            ("9223372036854775807 + 1", "integer overflow"),
            ("-9223372036854775807 - 2", "integer overflow"),
            ("-5000000000 * -5000000000", "integer overflow"),
            ("(-9223372036854775807-1) / -1", "integer overflow"),
            ("1e300*1e300", "numeric overflow"),
            ("1+" * 32 + "3", "Use 64 tokens or fewer."),
        ]:
            check_variant(harness, path, directory, "2 + 3 * (8 - 2) / 2", expression,
                          f"OUTPUTS: {json.dumps(answer)}")

    if path.stem == "bike_dashboard":
        week = [180, 260, 220, 340, 290, 160, 230]
        check_variant(harness, path, directory, week, [10, 0, 0, 5, 0, 0, 0], "OUTPUTS: 15 2 10",
                      {(77, 230): "ffb856", (377, 320): "49ddd1", (377, 230): "0f1c2d"})
        check_variant(harness, path, directory, week, [0] * 7, "OUTPUTS: 0 0 0",
                      {(77, 390): "0f1c2d", (377, 230): "0f1c2d"})
        for invalid in [[1, 2], [-1] * 7, ["bad"] * 7]:
            check_variant(harness, path, directory, week, invalid,
                          "OUTPUTS: null null null\n" + logs("Enter seven whole numbers from 0 to 9999."))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--harness", type=Path, help="Path to the compiled test harness")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--engine-only", action="store_true", help="Run the shared engine tests.")
    group.add_argument("--editor-only", action="store_true", help="Run the Apple editor tests.")
    args = parser.parse_args()
    entries = load_examples()
    harness = args.harness or compile_harness()
    if args.editor_only or (sys.platform == "darwin" and not args.engine_only):
        check_editor_models(entries, harness)
        if args.editor_only:
            return 0
    failed = 0
    for entry in entries:
        try:
            with tempfile.TemporaryDirectory(prefix="phograph-") as directory:
                check_example(harness, EXAMPLES / entry["file"], Path(directory))
        except (AssertionError, OSError, subprocess.TimeoutExpired) as error:
            print(f"  FAIL  {entry['name']} - {error}")
            failed += 1
        else:
            print(f"  PASS  {entry['name']}")
    print(f"\n{len(entries) - failed} passed, {failed} failed out of {len(entries)}")
    return int(failed != 0)


if __name__ == "__main__":
    raise SystemExit(main())
