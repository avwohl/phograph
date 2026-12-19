"""Build ordinary Phograph projects from methods, cases, nodes, and wires."""

from dataclasses import dataclass
import json


@dataclass(frozen=True)
class Pin:
    node: int
    index: int


class Project:
    def __init__(self, name, **metadata):
        self.data = dict(name=name, sections=[], **metadata)
        self.methods = {}
        self.active = None

    def section(self, name):
        self.data["sections"].append(dict(name=name, methods=[]))

    def case(self, name, inputs="", outputs="state", title="", **matches):
        """Return the input pins. Each named match adds a value guard."""
        assert self.active is None, "Call end() before the next case"
        args, results = inputs.split(), outputs.split()
        if name not in self.methods:
            method = dict(name=name, num_inputs=len(args), num_outputs=len(results),
                          input_names=args, output_names=results, cases=[])
            self.methods[name] = method
            self.data["sections"][-1]["methods"].append(method)
        method = self.methods[name]
        assert args == method["input_names"] and results == method["output_names"], name
        self.results = results
        self.active = dict(nodes=[], wires=[], input_bar_id=1)
        if matches:
            self.active["guards"] = [dict(pin=args.index(key), kind="value", match_value=value)
                                     for key, value in matches.items()]
        if title or matches:
            self.active["name"] = title or ", ".join(f"{k} = {v}" for k, v in matches.items())
        method["cases"].append(self.active)
        return self.node("input_bar", (), len(args), output_names=args)

    def node(self, kind, args, count, **fields):
        nodes, wires = self.active["nodes"], self.active["wires"]
        pins = [arg if isinstance(arg, Pin) else self.node("constant", (), 1, value=arg)[0]
                for arg in args]
        number = len(nodes) + 1
        nodes.append(dict(id=number, type=kind, num_inputs=len(args), num_outputs=count, **fields))
        for i, pin in enumerate(pins):
            wires.append(dict(source_node=pin.node, source_pin=pin.index,
                              target_node=number, target_pin=i))
        return tuple(Pin(number, index) for index in range(count))

    def op(self, name, *args, count=1, kind="primitive"):
        pins = self.node(kind, args, count, name=name)
        return pins[0] if count == 1 else pins

    def call(self, name, *args, count=1):
        return self.op(name, *args, count=count, kind="method_call")

    def end(self, *values):
        assert len(values) == len(self.results)
        self.node("output_bar", values, 0, input_names=self.results)
        self.active["output_bar_id"] = len(self.active["nodes"])
        self.active = None

    def json(self):
        assert self.active is None
        for method in self.methods.values():
            for case in method["cases"]:
                for node in case["nodes"]:
                    if node["type"] == "method_call":
                        target = self.methods[node["name"]]
                        for field in ("num_inputs", "num_outputs"):
                            assert target[field] == node[field], (method["name"], node)
                        node["input_names"] = target["input_names"]
                        node["output_names"] = target["output_names"]
        # Keep one node or wire per line so that a change produces a small diff.
        def encode(item, depth=0):
            if isinstance(item, dict) and ("num_inputs" in item and "id" in item or "source_pin" in item):
                return json.dumps(item, ensure_ascii=False)
            if not isinstance(item, (dict, list)) or not item:
                return json.dumps(item, ensure_ascii=False)
            if isinstance(item, list):
                if not isinstance(item[0], dict):
                    return json.dumps(item, ensure_ascii=False)
                items = [encode(v, depth + 1) for v in item]
                left, right = "[", "]"
            else:
                items = [json.dumps(k) + ": " + encode(v, depth + 1) for k, v in item.items()]
                left, right = "{", "}"
            space = "\n" + "  " * depth
            return left + space + "  " + ("," + space + "  ").join(items) + space + right
        return encode(self.data) + "\n"
