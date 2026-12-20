# Building and Testing

This guide explains how to build Phograph, run the tests, and update the Xcode project.
Back to the [README](../README.md).

## Prerequisites

You need a Mac with the following installed:

    Tool          How to get it                      Verify with
    ----          ---------------                    -----------
    Git           Xcode Command Line Tools (below)   git --version
    Xcode 15+     Mac App Store                      xcodebuild -version
    CMake 3.16+   brew install cmake                 cmake --version

Xcode includes the Apple Clang C++17 compiler, the macOS SDK, and the Swift toolchain.
For the engine tests, install the Xcode Command Line Tools, CMake, and Python 3.
Use `-DBUILD_TESTING=OFF` to build only the library without Python.

    xcode-select --install       # installs git, clang, make, etc.
    brew install cmake           # CMake is not included with Xcode

Optional tools:

    Tool          Purpose                            Install
    ----          -------                            -------
    XcodeGen      Regenerate Xcode project           brew install xcodegen
    Homebrew      Install CMake and XcodeGen          /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

## Testing

### C++ Engine Tests

    cd phograph_core
    cmake -B build
    cmake --build build
    ctest --test-dir build --output-on-failure

CTest runs 15 shared tests and two Mac tests. Release builds keep the C++ test assertions active.

    Test                What it covers
    ----                --------------
    test_examples       Run the catalog offline and check the results
    test_libraries      Compare each library manifest with the compiled registry
    test_editor_models  Load, edit, and save examples with the Swift models on Mac
    test_hp25           Calculator keys, display, arithmetic, registers, and program execution
    test_eval           Core evaluator, JSON parser, basic graph execution
    test_phase2         String, list, dict, type, data, error primitives; multi-case dispatch; recursion
    test_phase3         OOP: classes, instance generators, get/set, inheritance
    test_bridge         C bridge API: load JSON, call methods, pixel buffer, error handling
    test_scene          Scene graph: shapes, transforms, hit testing, canvas, drawing
    test_phase6         Run loop: events, timers, input handling, easing, animation
    test_phase7         IDE rendering: fuzzy search, node layout, wire/grid rendering
    test_phase8         Debugger: breakpoints, traces, snapshots, step control
    test_phase9         Async: futures, channels, effects
    test_phase10        Compiler: Swift code generation, name mangling, topo sort
    test_e2e_compile    End-to-end: compile graph to Swift, run swiftc, verify output
    test_phase11_28     Phases 11-28: execution wires, loops, listMap, try/error, pattern matching, observables
    test_comprehensive  Full-language bridge test: all primitives, types, control flow, OOP, canvas

### Example Tests

To test all examples on macOS, run this command from the repository root.

    python3 test_examples.py

The script uses CMake to build the test harness in `test_output/`.
It also compiles the Swift models and loads each project in the catalog.
The tests move a node in each case and check that Save preserves the program data.
The harness checks Basic Arithmetic after a value change, a reload, and a wire change.

The C++ harness runs the entry method in each project.
The tests check return values, console text, frame counts, and selected pixels.
They use local HTTP responses and a silent audio device.

CTest runs the same engine checks on Mac and Windows.
Use `python3 test_examples.py --engine-only` to omit the Swift checks on Mac.
To add an example, put its JSON file in `examples/`.
Add an entry to `examples/catalog.json`.
In `test_examples.py`, add text results to `EXPECTED`. Add image checks to `CANVASES`.
Use both tables if the program returns values and draws an image.

### Library Validation

    python3 tests/test_libraries.py

The tests check all 10 manifests, primitive names and counts, and C++ registration functions.
They also compare the library nodes in the examples with their manifests.
CTest adds `--harness` to check each name and pin count against the compiled registry.

### Windows

[PhographW](https://github.com/avwohl/phographw) builds the shared CMake target in this repository.
Keep the two checkouts in the same parent directory. Update both before a review.
Run these commands in Developer PowerShell from the `phographw` directory.

    cmake -S . -B build -DBUILD_TESTING=ON
    cmake --build build --config Release
    ctest --test-dir build -C Release --output-on-failure

Windows adds `test_windows_examples` to the 15 shared tests.
It checks the packaged catalog and opens each project in the Windows editor model.
The Swift model and Swift compilation tests run only on Mac.
See the [Windows build guide](https://github.com/avwohl/phographw/blob/master/docs/building.md) for the manual checks.

### macOS App

If Xcode reports a missing Metal toolchain, install the component.

    xcodebuild -downloadComponent MetalToolchain

Build the Mac Catalyst app from the repository root.

    xcodebuild -scheme Phograph -destination 'platform=macOS,variant=Mac Catalyst' build

### Mac UI Tests

The [UI tests](../PhographUITests/PhographUITests.swift) use XCTest to control Phograph on a Mac.
The tests require macOS 14 or later. The app still targets macOS 13.

1. Save any open projects. The tests restart Phograph.
2. Open `Phograph.xcodeproj` in Xcode.
3. Select the **Phograph** scheme and **My Mac (Mac Catalyst)**.
4. Press **Cmd+U**. Leave the screen unlocked and the keyboard and pointer free until the tests finish.
5. Open the test report in Xcode to see the results and screenshots.

You can also run the tests from Terminal in the same desktop session.

    xcodebuild -scheme Phograph -destination 'platform=macOS,variant=Mac Catalyst' test

To run only the wire test, use this command.

    xcodebuild -scheme Phograph -destination 'platform=macOS,variant=Mac Catalyst' \
        -only-testing:PhographUITests/PhographUITests/testReplaceWire test

| Test | Expected result |
| --- | --- |
| Edit, save, and reopen | Basic Arithmetic returns 14. Change 2 to 3 and use **Save As**. Reopen to get 21. Change 3 to 5 and use **Save**. Reopen to get 35. |
| Change cases | Both cases of `fib` open. The `main` method returns 55. |
| Move a node | After **Zoom Out**, the node moves 50 points. The console opens without a change in scale. The result stays 14. |
| Replace a wire | A new connection to the multiplier changes the result to 21. The **Outputs** node stays above the console. |
| Run the dashboard | The canvas shows the chart. The console reports 1680, 240, and 340. |
| Run the HP-25 | The calculator adds 2 and 3. A three-step program returns 314.16. The graph menu opens the selected case. |

To test the separate [HP-25 app](hp25.md), use the **HP25** scheme.

    xcodebuild -scheme HP25 -destination 'platform=macOS,variant=Mac Catalyst' test

This test checks keyboard input, register precision, and the power switch.

The save test creates a temporary folder and removes it after the test.
Only this test writes a project file.

## Regenerating the Xcode Project

XcodeGen reads `project.yml` to create `Phograph.xcodeproj`.
If you add or remove source files, run these commands.

    brew install xcodegen   # one-time
    xcodegen generate

## Contributing

Contributions are welcome.

1. Fork the repository
2. Create a feature branch (`git checkout -b my-feature`)
3. Make your changes -- follow existing code style (SwiftUI views, C++ core)
4. Run the C++ engine tests:

       cd phograph_core && cmake -B build && cmake --build build && ctest --test-dir build --output-on-failure

5. If you changed Swift code, run the [Mac UI tests](#mac-ui-tests).

6. Open a pull request against `main`
