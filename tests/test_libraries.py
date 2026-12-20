#!/usr/bin/env python3
"""Check the shared library manifests, source files, and examples."""

import argparse
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "phograph_core" / "src"
COUNTS = {
    "bitmap": 21, "crypto": 17, "fileio": 23, "image": 15, "locale": 12,
    "math": 5, "midi": 13, "net": 4, "socket": 13, "sound": 13,
}


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def library_nodes(project):
    for section in project["sections"]:
        for owner in [section, *section.get("classes", [])]:
            for method in owner.get("methods", []):
                for case in method["cases"]:
                    yield from (node for node in case["nodes"] if "library" in node)


def check_catalog(libraries):
    examples = ROOT / "examples"
    categories = read_json(examples / "catalog.json")["categories"]
    if not any(c["name"] == "Libraries" and c["examples"] for c in categories):
        raise ValueError("The Libraries category has no examples.")
    for category in categories:
        for entry in category["examples"]:
            path = examples / entry["file"]
            project = read_json(path)
            imports = {ref["name"]: libraries[ref["name"]] for ref in project.get("libraries", [])}
            nodes = list(library_nodes(project))
            if category["name"] == "Libraries" and not nodes:
                raise ValueError(f"{path.name} has no library nodes.")
            for node in nodes:
                prim = imports.get(node["library"], {}).get(node["name"])
                if not prim:
                    raise ValueError(f"{path.name} has no declaration for {node['library']}/{node['name']}.")
                if any(node[k] != prim[k] for k in ("num_inputs", "num_outputs")):
                    raise ValueError(f"{path.name} has incorrect pin counts for {node['name']}.")


def check_registry(harness, libraries):
    text = subprocess.check_output([harness, "--registry"], encoding="utf-8")
    registered = {}
    for line in text.splitlines():
        name, inputs, outputs = line.split("\t")
        registered[name] = (int(inputs), int(outputs))
    errors = []
    for library, primitives in libraries.items():
        for name, descriptor in primitives.items():
            pins = (descriptor["num_inputs"], descriptor["num_outputs"])
            if registered.get(name) != pins:
                errors.append(f"{library}/{name} declares {pins}, registry has {registered.get(name)}")
    if errors:
        raise ValueError("\n".join(errors))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--harness", type=Path, help="Check pin counts against the compiled engine.")
    args = parser.parse_args()
    checks = 0

    def check(condition, message):
        nonlocal checks
        if not condition:
            raise ValueError(message)
        checks += 1

    registry = (SOURCE / "pho_prim.cc").read_text(encoding="utf-8")
    header = (SOURCE / "pho_prim.h").read_text(encoding="utf-8")
    libraries = {}
    names = []
    bad_counts = []
    for name, count in COUNTS.items():
        directory = ROOT / "libraries" / name
        check(directory.is_dir(), f"Missing directory {directory}")
        manifest = read_json(directory / "library.json")
        check(isinstance(manifest, dict), f"Invalid manifest for {name}")
        required = {"name", "version", "description", "primitives"}
        check(required <= manifest.keys(), f"Missing fields for {name} {required - manifest.keys()}")
        primitives = manifest["primitives"]
        check(len(primitives) == count, f"Expected {count} primitives in {name}, got {len(primitives)}")
        for prim in primitives:
            names.append(prim["name"])
            if any(type(prim.get(k)) is not int or prim[k] < 0 for k in ("num_inputs", "num_outputs")):
                bad_counts.append(prim["name"])
        libraries[name] = {prim["name"]: prim for prim in primitives}
        check((SOURCE / f"pho_prim_{name}.cc").is_file(), f"Missing primitive source for {name}")
        function = f"register_{name}_prims()"
        check(function in registry, f"Missing call to {function}")
        check(function in header, f"Missing declaration of {function}")

    check(len(names) == len(set(names)), "Duplicate primitive names in the library manifests")
    check(not bad_counts, f"Invalid pin counts for {bad_counts}")
    for plugin in ("SoundPlugin", "MIDIPlugin"):
        for suffix in (".h", ".cpp"):
            check((SOURCE / "plugins" / (plugin + suffix)).is_file(), f"Missing {plugin}{suffix}")
    check_catalog(libraries)
    checks += 1
    if args.harness:
        check_registry(args.harness, libraries)
        checks += 1
        print(f"All {len(names)} library entries match the engine.")
    print(f"{checks} library checks passed.")


if __name__ == "__main__":
    main()
