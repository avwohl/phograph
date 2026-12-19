"""Generate the HP-25 Phograph example. Python only assembles the graphs."""

from functools import reduce
from pathlib import Path
from graph_builder import Project


# Each key sends its physical code. The graph decodes both shift keys.
def key(code, label, gold="", blue="", **options):
    shortcuts = {"31": "return", "32": "c", "33": "e", "34": "delete", "41": "-",
                 "51": "+", "61": "*", "71": "/", "73": ".", "74": "space",
                 "23": "s", "24": "r", "13": "t"}
    if code in shortcuts or (len(label) == 1 and label in "fg0123456789"):
        options["shortcut"] = shortcuts.get(code, label)
    if code.startswith("0") or code in ("73", "74"):
        options["color"] = "ivory"
    return dict(code=code, label=label, gold=gold, blue=blue, **options)


rows = [
    [key("11", "SST", "FIX", preview=True), key("12", "BST", "SCI", preview=True),
     key("13", "GTO", "ENG"), key("14", "f", color="gold"), key("15", "g", color="blue")],
    [key("21", "x⇄y", "x̄", "%"), key("22", "R↓", "s", "1/x"), key("23", "STO"),
     key("24", "RCL"), key("25", "Σ+", "Σ−")],
    [key("31", "ENTER ↑", "PREFIX", span=2), key("32", "CHS", "PRGM", "DEG"),
     key("33", "EEX", "REG", "RAD"), key("34", "CLx", "STK", "GRD")],
    [key("41", "−", "x<y", "x<0"), key("07", "7", "ln", "eˣ"),
     key("08", "8", "log", "10ˣ"), key("09", "9", "→R", "→P")],
    [key("51", "+", "x≥y", "x≥0"), key("04", "4", "sin", "sin⁻¹"),
     key("05", "5", "cos", "cos⁻¹"), key("06", "6", "tan", "tan⁻¹")],
    [key("61", "×", "x≠y", "x≠0"), key("01", "1", "INT", "FRAC"),
     key("02", "2", "√x", "x²"), key("03", "3", "yˣ", "ABS")],
    [key("71", "÷", "x=y", "x=0"), key("00", "0", "→H.MS", "→H"),
     key("73", "•", "LAST x", "π"), key("74", "R/S", "PAUSE", "NOP")],
]
panel = dict(title="HP-25", subtitle="Programmable Scientific", rows=rows,
             switches=[["OFF", "ON"], ["PRGM", "RUN"]], handler="key",
             monitor="inspect", groups=[dict(title="Stack", labels=["T", "Z", "Y", "X", "LAST x"]),
                                        dict(title="Registers", labels=[f"R{i}" for i in range(8)])])
app = Project("HP-25", keypad=panel)
case, op, call, end = app.case, app.op, app.call, app.end
PANEL = "display status power run delay"
LIMIT = 9.999999999e99
BLANK = ["13 00"] * 49


def read(s, name):
    return op("dict-get", s, name)


def write(s, **fields):
    for name, value in fields.items():
        s = op("dict-set", s, name, value)
    return s


def cat(*parts):
    return reduce(lambda a, b: op("concat", a, b), parts)


def choose(condition, yes, no):
    return op("if-else", condition, yes, no)


def eq(a, b):
    return op("=", a, b)


def either(*args):
    return reduce(lambda a, b: op("or", a, b), args)


def both(*args):
    return reduce(lambda a, b: op("and", a, b), args)


def two(n):
    return op("suffix", cat("0", n), 2)


def parts(n, precision=10):
    return op("decimal-digits", n, precision, count=2)


def store(*args):
    return op("machine", *args, kind="persistent")


app.section("Calculator")
case("main", outputs=PANEL)
end(*call("panel", store(call("power on", True)), count=5))

event, = case("key", "event", PANEL)
s = call("current state")
updated = call("dispatch", s, event, read(s, "power"), read(s, "running"))
end(*call("panel", store(updated), count=5))

case("current state")
s = store()
end(call("start if needed", s, op("dict?", s)))

s, _ = case("start if needed", "s ready", ready=True)
end(s)
case("start if needed", "s ready")
end(call("power on", True))

run, = case("power on", "run")
s = write(op("dict-create"), power=True, run=run, running=False, paused=False,
          pc=0, program=BLANK, prefix="", preview="", error="")
s = write(s, angle="DEG", format="FIX", places=2, last=0, lift=False)
end(call("clear entry", call("clear stack", call("clear registers", s))))

s, = case("clear registers", "s")
end(write(s, **{f"{i:02}": 0 for i in range(8)}))

s, = case("clear stack", "s")
end(write(s, x=0, y=0, z=0, t=0))

s, = case("clear entry", "s")
end(write(s, mantissa="", exponent="", negative=False, inverse=False))

s, = case("panel", "s", PANEL)
run, power, running = (read(s, k) for k in ("run", "power", "running"))
prefix = read(s, "prefix")
screen = call("screen", s, power, run, prefix, read(s, "preview"))
mode = cat(read(s, "angle"), "   ", read(s, "format"), " ", read(s, "places"))
status = choose(running, cat(choose(read(s, "paused"), "PAUSE", "RUN"), "   ", two(read(s, "pc"))),
                choose(eq(prefix, ""), choose(run, mode, "PROGRAM"), call("prefix label", prefix)))
delay = choose(running, choose(read(s, "paused"), 1000, 35), 0)
end(screen, choose(power, status, ""), power, run, delay)

for code, label in [("14", "f"), ("15", "g"), ("13", "GTO"), ("23", "STO"), ("24", "RCL"),
                    ("14 11", "FIX"), ("14 12", "SCI"), ("14 13", "ENG"),
                    ("23 41", "STO −"), ("23 51", "STO +"), ("23 61", "STO ×"), ("23 71", "STO ÷")]:
    case("prefix label", "code", "label", code=code)
    end(label)
code, = case("prefix label", "code", "label")
end(cat("GTO ", op("suffix", code, 1)))

case("inspect", outputs="T Z Y X last R0 R1 R2 R3 R4 R5 R6 R7 pc listing")
s = call("current state")
values = [read(s, field) for field in ("t", "z", "y", "x", "last")]
listing = op("string-replace", op("fmt-join", read(s, "program"), "\n"), '"', "")
end(*values, *(read(s, f"{i:02}") for i in range(8)), read(s, "pc"), listing)

app.section("Keyboard")
def dispatch(**guards):
    return case("dispatch", "s event power running", **guards)[:2]


s, event = dispatch(event="switch0", power=True)
end(write(s, power=False, running=False, paused=False, preview="", prefix=""))
s, event = dispatch(event="switch0")
end(call("power on", read(s, "run")))
s, event = dispatch(event="switch1")
end(write(s, run=op("not", read(s, "run")), prefix="", running=False, paused=False, preview=""))
s, event = dispatch(power=False)
end(s)
s, event = dispatch(event="tick", running=True)
end(call("step", write(s, paused=False)))
s, event = dispatch(event="tick")
end(s)
for k in ("11", "12"):
    s, event = dispatch(event="hold" + k)
    pc = read(s, "pc")
    at = op("max", 1, pc) if k == "11" else op("max", 0, op("-", pc, 1))
    show = both(read(s, "run"), eq(read(s, "prefix"), ""), op("not", read(s, "running")))
    end(write(s, preview=choose(show, call("line", s, at), "")))
s, event = dispatch(event="release")
end(write(s, preview=""))
s, event = dispatch(running=True)
end(call("clear entry", write(s, running=False, paused=False)))
s, event = dispatch()
end(call("decode", write(s, prefix="", preview=""), read(s, "prefix"), event))

# Complete a multi-key instruction before the program editor sees it.
def decode(**guards):
    return case("decode", "s prefix k", **guards)


for shift in ("14", "15"):
    s, prefix, k = decode(k=shift)
    end(write(s, prefix=k))
s, prefix, k = decode(prefix="14", k="31")
end(s)
s, prefix, k = decode(prefix="14", k="32")
end(write(s, pc=0, program=choose(read(s, "run"), read(s, "program"), BLANK)))
for k0 in ("11", "12", "13"):
    s, prefix, k = decode(prefix="14", k=k0)
    end(write(s, prefix=cat("14 ", k)))
for k0 in ("41", "51", "61", "71"):
    s, prefix, k = decode(prefix="23", k=k0)
    end(write(s, prefix=cat("23 ", k)))
for shift, valid in [("14", "21 22 25 33 34 41 51 61 71 73 74"),
                     ("15", "21 22 32 33 34 41 51 61 71 73 74")]:
    s, prefix, k = decode(prefix=shift)
    ok = either(op("<", k, "10"), op("string-contains?", " " + valid + " ", cat(" ", k, " ")))
    end(call("accept", s, choose(ok, cat(prefix, " ", k), k)))
s, prefix, k = decode(prefix="13")
end(call("address", s, k, op("<", k, "05")))
s, k, _ = case("address", "s k valid", valid=True)
end(write(s, prefix=cat("13 ", op("suffix", k, 1))))
s, k, _ = case("address", "s k valid")
end(call("accept", s, k))
s, prefix, k = decode(prefix="")
end(call("accept", s, k))
s, prefix, k = decode()
address = eq(op("prefix", prefix, 2), "13")
display = eq(op("prefix", prefix, 2), "14")
valid = op("<", k, choose(either(display, address), "10", "08"))
code = choose(address, cat(prefix, op("suffix", k, 1)), cat(prefix, " ", k))
end(call("accept", s, choose(valid, code, k)))

for prefix in ("13", "23", "24"):
    s, k = case("accept", "s k", k=prefix)
    end(write(s, prefix=k))
s, k = case("accept", "s k")
end(call("in mode", s, k, read(s, "run")))

app.section("Program memory")
s, pc = case("line", "s pc", "display", pc=0)
end("00")
s, pc = case("line", "s pc", "display")
end(cat(two(pc), "   ", op("get-nth", read(s, "program"), pc)))

s, k, _ = case("in mode", "s k run", run=False, k="11", title="SST in PRGM")
end(write(s, pc=op("min", 49, op("+1", read(s, "pc")))))
s, k, _ = case("in mode", "s k run", k="12", title="BST")
end(write(s, pc=op("max", 0, op("-", read(s, "pc"), 1))))
s, k, _ = case("in mode", "s k run", run=False, title="Record one merged step")
pc = read(s, "pc")
next_pc = op("min", 49, op("+1", pc))
memory = op("set-nth", read(s, "program"), next_pc, k)
end(write(s, pc=next_pc, program=choose(eq(pc, 49), read(s, "program"), memory)))
s, k, _ = case("in mode", "s k run", k="11", title="SST in RUN")
end(call("step", s))
s, k, _ = case("in mode", "s k run", k="74", title="Start or resume")
end(write(s, running=True, paused=False, error=""))
s, k, _ = case("in mode", "s k run")
end(call("execute", write(s, error=""), k, False))

s, = case("step", "s")
pc = op("max", 1, read(s, "pc"))
instruction = op("get-nth", read(s, "program"), pc)
result = call("execute", write(s, pc=op("+1", pc), error=""), instruction, True)
end(call("after step", result, pc, read(result, "error"), op(">", read(result, "pc"), 49)))

s, pc, _, _ = case("after step", "s pc error past", error="", past=False)
end(s)
s, pc, _, _ = case("after step", "s pc error past", error="")
end(call("clear entry", write(s, running=False, paused=False, pc=0)))
s, pc, _, _ = case("after step", "s pc error past")
end(write(s, running=False, paused=False, pc=pc))

# Automatic execution advances the counter before each instruction.
def execute(**guards):
    return case("execute", "s code automatic", **guards)


s, code, automatic = execute(code="74", title="R/S in a program")
end(call("clear entry", write(s, running=False)))
s, code, automatic = execute(code="14 74", title="PAUSE")
end(write(s, paused=read(s, "running")))
s, code, automatic = execute(code="15 74", title="NOP")
end(s)
for shift in ("14", "15"):
    for keycode, compare in [("41", "<"), ("51", ">="), ("61", "!="), ("71", "=")]:
        operand = "y" if shift == "14" else "0"
        s, code, automatic = execute(code=shift + " " + keycode, title="x " + compare + " " + operand)
        test = op(compare, read(s, "x"), read(s, "y") if operand == "y" else 0)
        pc = read(s, "pc")
        end(write(s, pc=choose(both(automatic, op("not", test)), op("+1", pc), pc)))
s, code, automatic = execute()
end(call("instruction", s, code, op("prefix", code, 2)))

s, code, _ = case("instruction", "s code first", first="13", title="GTO")
pc = op("from-string", op("suffix", code, 2))
s = choose(eq(pc, 0), call("clear entry", s), s)
end(write(s, pc=pc, running=both(read(s, "running"), op("!=", pc, 0))))

app.section("Number entry")
for k in [f"{n:02}" for n in range(10)] + ["73", "33"]:
    s, code, _ = case("instruction", "s code first", first=k)
    end(call("enter digit", call("begin entry", s, eq(read(s, "mantissa"), "")), code))
s, code, _ = case("instruction", "s code first", first="32", title="CHS")
end(call("change sign", s, eq(read(s, "mantissa"), "")))
s, code, _ = case("instruction", "s code first")
end(call("function", call("clear entry", s), code, op("prefix", code, 2)))

s, empty = case("begin entry", "s empty", empty=True)
end(call("push", s, 0, read(s, "lift")))
s, empty = case("begin entry", "s empty")
end(s)
s, empty = case("change sign", "s empty", empty=True)
end(write(s, x=op("-", 0, read(s, "x"))))
s, empty = case("change sign", "s empty")
field = choose(eq(read(s, "exponent"), ""), "negative", "inverse")
end(call("parse entry", op("dict-set", s, field, op("not", read(s, field)))))

s, k = case("enter digit", "s k", k="73", title="Decimal point")
m = read(s, "mantissa")
skip = either(op("string-contains?", m, "."), op("!=", read(s, "exponent"), ""))
end(call("parse entry", write(s, mantissa=choose(skip, m, cat(choose(eq(m, ""), "0", m), ".")))))
s, k = case("enter digit", "s k", k="33", title="EEX")
m = read(s, "mantissa")
first = op("prefix", m, 8)
allowed = both(either(op("<=", op("length", m), 8), op("string-contains?", op("prefix", m, 9), ".")),
               op("!=", op("from-string", choose(eq(m, ""), "1", first)), 0),
               eq(read(s, "exponent"), ""))
end(call("parse entry", write(s, mantissa=choose(eq(m, ""), "1", m),
                              exponent=choose(allowed, "00", read(s, "exponent")))))
s, k = case("enter digit", "s k")
m, e = read(s, "mantissa"), read(s, "exponent")
digit = op("suffix", k, 1)
digits = op("string-replace", m, ".", "")
full = op(">=", op("length", digits), 17)
new = choose(full, m, cat(choose(eq(m, "0"), "", m), digit))
end(call("parse entry", write(s, mantissa=choose(eq(e, ""), new, m),
                              exponent=choose(eq(e, ""), "", op("suffix", cat(e, digit), 2)))))

s, = case("parse entry", "s")
e = read(s, "exponent")
text = cat(choose(read(s, "negative"), "-", ""), read(s, "mantissa"),
           choose(read(s, "inverse"), "e-", "e"), choose(eq(e, ""), "0", e))
end(write(s, x=op("from-string", text), lift=True))

app.section("Stack")
s, value, lift = case("push", "s value lift", lift=True)
end(write(s, t=read(s, "z"), z=read(s, "y"), y=read(s, "x"), x=value, lift=True))
s, value, lift = case("push", "s value lift")
end(write(s, x=value, lift=True))

s, value = case("result", "s value")
end(call("put", write(s, lift=True, last=read(s, "x")), "x", value))

s, name, value = case("put", "s name value")
# Keep the HP exponent range and retain all bits of the real value.
large = op(">", op("abs", value), LIMIT)
small = op("<", op("abs", value), 1e-99)
v = choose(small, 0, op("clamp", value, -LIMIT, LIMIT))
error = choose(eq(name, "x"), "limit", "OF")
end(op("dict-set", write(s, error=choose(large, error, read(s, "error"))), name, v))

s, = case("invalid", "s")
end(write(s, error="Error", lift=False))

def function(code, title):
    return case("function", "s code first", code=code, title=title)[0]


s = function("31", "ENTER")
end(write(call("push", s, read(s, "x"), True), lift=False))
s = function("34", "CLx")
end(write(s, x=0, lift=False))
s = function("14 34", "Clear stack")
end(write(call("clear stack", s), lift=False))
s = function("14 33", "Clear registers")
end(call("clear registers", s))
s = function("21", "Exchange X and Y")
end(write(s, x=read(s, "y"), y=read(s, "x"), lift=True))
s = function("22", "Roll down")
end(write(s, t=read(s, "x"), z=read(s, "t"), y=read(s, "z"), x=read(s, "y"), lift=True))
s = function("14 73", "LAST x")
end(call("push", s, read(s, "last"), read(s, "lift")))
s = function("15 73", "Pi")
pi = op("pi")
end(call("push", s, pi, read(s, "lift")))

app.section("Storage and statistics")
s, code, _ = case("function", "s code first", first="24", title="RCL")
end(call("push", s, read(s, op("suffix", code, 2)), read(s, "lift")))
s, code, _ = case("function", "s code first", first="23", title="STO")
end(call("store", write(s, lift=True), op("suffix", code, 2), op("middle", code, 4, 2),
         op("length", code)))
s, reg, operator, _ = case("store", "s reg operator size", size=5)
end(call("put", s, reg, read(s, "x")))
for k, operator in [("41", "-"), ("51", "+"), ("61", "*"), ("71", "/")]:
    s, reg, _, _ = case("store", "s reg operator size", operator=k, title="STO " + operator)
    x = read(s, "x")
    invalid = eq(x, 0) if operator == "/" else False
    value = op(operator, read(s, reg), choose(invalid, 1, x) if operator == "/" else x)
    end(choose(invalid, call("invalid", s), call("put", s, reg, value)))

for code, sign in [("25", 1), ("14 25", -1)]:
    s = function(code, "Σ+" if sign == 1 else "Σ−")
    end(call("accumulate", s, sign))
s, sign = case("accumulate", "s sign")
x, y = read(s, "x"), read(s, "y")
for index, term in enumerate([1, y, op("*", x, y), op("*", x, x), x], 3):
    reg = f"{index:02}"
    s = call("put", s, reg, op("+", read(s, reg), op("*", sign, term)))
end(write(s, last=x, x=read(s, "03"), lift=False))

for code, degrees in [("14 21", 0), ("14 22", 1)]:
    s = function(code, "Sample deviation" if degrees else "Mean")
    n = read(s, "03")
    end(call("statistic", s, n, read(s, "07"), degrees, op(">", n, degrees)))
s, n, total, df, _ = case("statistic", "s n total df valid", valid=False)
end(call("invalid", s))
s, n, total, df, _ = case("statistic", "s n total df valid", df=0)
end(call("put", write(s, lift=True), "x", op("/", total, n)))
s, n, total, df, _ = case("statistic", "s n total df valid")
variance = op("/", op("-", read(s, "06"), op("/", op("*", total, total), n)), op("-", n, 1))
end(call("put", write(s, lift=True), "x", op("sqrt", op("abs", variance))))

app.section("Mathematics")
for code, operator in [("41", "-"), ("51", "+"), ("61", "*"), ("71", "/"), ("14 03", "power")]:
    s = function(code, "y " + operator + " x")
    x, y = read(s, "x"), read(s, "y")
    invalid = eq(x, 0) if operator == "/" else op("<=", y, 0) if operator == "power" else False
    if operator == "/":
        x = choose(invalid, 1, x)
    if operator == "power":
        y = choose(invalid, 1, y)
    result = call("result", write(s, y=read(s, "z"), z=read(s, "t")), op(operator, y, x))
    end(choose(invalid, call("invalid", s), result) if invalid else result)

# Percent keeps the base in Y.
s = function("15 21", "Percent")
end(call("result", s, op("/", op("*", read(s, "x"), read(s, "y")), 100)))
s = function("15 02", "Square")
x = read(s, "x")
end(call("result", s, op("*", x, x)))
s = function("15 03", "Absolute value")
end(call("result", s, op("abs", read(s, "x"))))
s = function("15 22", "Reciprocal")
x = read(s, "x")
end(choose(eq(x, 0), call("invalid", s), call("result", s, op("/", 1, choose(eq(x, 0), 1, x)))))
for code, name in [("14 02", "sqrt"), ("14 07", "ln"), ("14 08", "log10")]:
    s = function(code, name)
    x = read(s, "x")
    invalid = op("<" if name == "sqrt" else "<=", x, 0)
    end(choose(invalid, call("invalid", s), call("result", s, op(name, choose(invalid, 1, x)))))
for code, base in [("15 07", 2.718281828459045), ("15 08", 10)]:
    s = function(code, "Exponential" if base != 10 else "Power of ten")
    end(call("result", s, op("power", base, read(s, "x"))))
for code in ("14 01", "15 01"):
    s = function(code, "Integer part" if code == "14 01" else "Fractional part")
    x = read(s, "x")
    rest = op("mod", x, 1)
    end(call("result", s, op("-", x, rest) if code == "14 01" else rest))

app.section("Angles and time")
for keycode, angle in [("32", "DEG"), ("33", "RAD"), ("34", "GRD")]:
    s = function("15 " + keycode, angle)
    end(write(s, angle=angle))
angle, = case("half turn", "angle", "units", angle="RAD")
end(op("pi"))
angle, = case("half turn", "angle", "units")
end(choose(eq(angle, "GRD"), 200, 180))

angle, mode = case("radians", "angle mode", "radians")
half = call("half turn", mode)
end(op("*", op("/", op("mod", angle, op("*", half, 2)), half), op("pi")))

angle, mode = case("from radians", "angle mode", "angle")
end(op("*", op("/", angle, op("pi")), call("half turn", mode)))

for k, name in [("04", "sin"), ("05", "cos"), ("06", "tan")]:
    s = function("14 " + k, name)
    a = call("radians", read(s, "x"), read(s, "angle"))
    divisor = op("/", op("pi"), 2) if name == "cos" else 0
    zero = eq(op("mod", op("abs", a), op("pi")), divisor)
    value = choose(zero, 0, op(name, a))
    if name == "tan":
        pole = eq(op("mod", op("abs", a), op("pi")), op("/", op("pi"), 2))
        value = choose(pole, choose(op("<", a, 0), -1e100, 1e100), value)
    end(call("result", s, value))
    s = function("15 " + k, "a" + name)
    x = read(s, "x")
    invalid = op(">", op("abs", x), 1) if name != "tan" else False
    angle = op("a" + name, choose(invalid, 0, x) if invalid else x)
    result = call("result", s, call("from radians", angle, read(s, "angle")))
    end(choose(invalid, call("invalid", s), result) if invalid else result)

s = function("15 09", "Rectangular to polar")
x, y = read(s, "x"), read(s, "y")
angle = call("from radians", op("atan2", y, x), read(s, "angle"))
r = op("sqrt", op("+", op("*", x, x), op("*", y, y)))
end(call("result", write(s, y=angle), r))
s = function("14 09", "Polar to rectangular")
r = read(s, "x")
a = call("radians", read(s, "y"), read(s, "angle"))
h = op("mod", op("abs", a), op("pi"))
x = choose(eq(h, op("/", op("pi"), 2)), 0, op("*", r, op("cos", a)))
y = choose(eq(h, 0), 0, op("*", r, op("sin", a)))
end(call("result", write(s, y=y), x))

for code, src, dst in [("14 00", 60, 100), ("15 00", 100, 60)]:
    s = function(code, "To H.MS" if src == 60 else "To hours")
    x = read(s, "x")
    a = op("abs", x)
    fraction = op("mod", a, 1)
    minutes = op("*", fraction, src)
    # Protect an exact minute boundary from binary subtraction error.
    nearest = op("round", minutes)
    minutes = choose(op("<", op("abs", op("-", minutes, nearest)), 1e-11), nearest, minutes)
    remainder = op("mod", minutes, 1)
    seconds = op("*", remainder, src)
    part = op("+", op("-", minutes, remainder), op("/", seconds, dst))
    magnitude = op("+", op("-", a, fraction), op("/", part, dst))
    end(call("result", s, choose(op("<", x, 0), op("-", 0, magnitude), magnitude)))

app.section("Display")
for code, fmt in [("14 11", "FIX"), ("14 12", "SCI"), ("14 13", "ENG")]:
    s, code_in, _ = case("format", "s code prefix", prefix=code, title=fmt)
    end(write(s, format=fmt, places=op("from-string", op("suffix", code_in, 1)), lift=True))
s, code_in, _ = case("function", "s code first")
end(call("format", s, code_in, op("prefix", code_in, 5)))

def screen(**matches):
    return case("screen", "s power run prefix preview", "display", **matches)


screen(power=False)
end("")
s, _, _, prefix, _ = screen(run=False)
end(choose(eq(prefix, ""), call("line", s, read(s, "pc")), prefix))
s, _, _, _, _ = screen(preview="")
end(call("show X", s, read(s, "error"), read(s, "mantissa")))
_, _, _, _, preview = screen()
end(preview)

s, _, _ = case("show X", "s error mantissa", "display", error="limit")
end(cat(choose(op("<", read(s, "x"), 0), "-", ""), "9.9999999 99"))
s, _, _ = case("show X", "s error mantissa", "display", error="", mantissa="")
x = read(s, "x")
end(cat(choose(op("<", x, 0), "-", ""), call("number", op("abs", x), read(s, "format"), read(s, "places"))))
s, _, m = case("show X", "s error mantissa", "display", error="")
e = read(s, "exponent")
sign = choose(read(s, "negative"), "-", "")
suffix = choose(eq(e, ""), "", cat(choose(read(s, "inverse"), " -", " "), e))
width = choose(eq(e, ""), 10, 8)
point_in_window = op("string-contains?", op("prefix", m, width), ".")
visible = op("prefix", m, op("+", width, choose(point_in_window, 1, 0)))
end(cat(sign, visible, choose(op("string-contains?", visible, "."), "", "."), suffix))
_, error, _ = case("show X", "s error mantissa", "display")
end(error)

# Only display methods convert a stored number to a limited set of digits.
digits, index = case("decimal point", "digits index", "text")
padded = cat(op("string-repeat", "0", op("max", 0, op("-", 1, index))), digits)
point = op("max", index, 1)
end(cat(op("prefix", padded, point), ".", op("suffix", padded, op("-", op("length", padded), point))))

x, fmt, places = case("number", "x fmt places", "text", fmt="FIX")
_, order = parts(x)
n = op("+", op("+1", order), places)
end(call("fixed", x, places, n, either(op(">=", order, 10), op("<", n, 1))))
x, fmt, places = case("number", "x fmt places", "text")
end(call("exponential", x, fmt, places))

x, places, n, _ = case("fixed", "x places n outside", "text", outside=True)
# Use scientific notation if the requested fixed display would show zero.
threshold = op("*", 0.5, op("power", 10, op("-", 0, places)))
round_up = both(eq(n, 0), op(">=", x, threshold))
end(choose(round_up, call("decimal point", "1", op("-", 1, places)),
           call("exponential", x, "SCI", 7)))
x, places, n, _ = case("fixed", "x places n outside", "text")
digits, order = parts(x, op("min", 10, n))
total = op("min", 10, op("+", op("+1", order), places))
pad = op("string-repeat", "0", op("max", 0, op("-", total, op("length", digits))))
plain = call("decimal point", cat(digits, pad), op("+1", order))
end(choose(op(">=", order, 10), call("exponential", x, "SCI", 7), plain))

x, fmt, places = case("exponential", "x fmt places", "text")
eng = eq(fmt, "ENG")
digits, order = parts(x, op("min", 10, op("+", places, choose(eng, 3, 1))))
shift = choose(eng, op("mod", op("+", order, 99), 3), 0)
exp = op("-", order, shift)
mantissa = call("decimal point", op("prefix", digits, 8), op("+1", shift))
text = cat(mantissa, choose(op("<", exp, 0), " -", " "), two(op("abs", exp)))
end(choose(op(">", order, 99), "9.9999999 99", text))

if __name__ == "__main__":
    path = Path(__file__).resolve().parents[1] / "examples" / "hp25.json"
    path.write_text(app.json(), encoding="utf-8")
