# Phograph - Visual Dataflow Programming

A modern implementation of the [Prograph](https://en.wikipedia.org/wiki/Prograph) visual dataflow programming language for macOS.

You connect nodes with wires on a visual canvas. Data flows from top to bottom. The engine evaluates each node when its inputs are available.

## Features

- **Visual graph editor** - drag nodes, connect wires, zoom/pan canvas
- **Dataflow evaluation** - token-based firing with automatic scheduling
- **14 data types** - integer, float, boolean, string, list, dict, object, enum, data, date, error, future, method-ref, nothing
- **~400 built-in primitives** - arithmetic, string, list, dict, type, date, JSON, I/O, scene graph, animation, method refs, observables
- **Classes and OOP** - inheritance, protocols, enums, data-determined dispatch
- **Multiple cases** - pattern matching with type/value/list/dict destructuring, case guards with type/value/wildcard
- **Control flow** - execution wires, evaluation nodes, loops, spreads, broadcasts, shift registers, error clusters
- **Async** - futures, channels, managed effects
- **Observable attributes** - reactive attribute system with actor classes
- **Front panel** - runtime UI for interactive programs
- **Scene graph** - shape hierarchy with CPU rasterizer, displayed via Metal
- **Compiler** - graph-to-Swift source code generation for standalone binaries
- **Debugger** - breakpoints, step/rollback, trace values on wires
- **10 plugin libraries** - math, crypto, image, sound, MIDI, networking, file I/O, and more

## Prerequisites

A Mac with Xcode 15+ (macOS 13+ target) and CMake 3.16+ (`brew install cmake`).
The C++ engine alone builds with the Xcode Command Line Tools. The full
prerequisite list is in [docs/building_and_testing.md](docs/building_and_testing.md).

## Quick Start

Clone the repository:

    git clone https://github.com/avwohl/phograph.git
    cd phograph

### Option A: Run the macOS App (Xcode)

    open Phograph.xcodeproj

Select the **Phograph** scheme and **My Mac (Mac Catalyst)**.
Press **Cmd+R** to build and run the app.
Press **Cmd+U** to run the [Mac UI tests](docs/building_and_testing.md#mac-ui-tests).

Or build from the command line:

    xcodebuild -scheme Phograph -destination 'platform=macOS,variant=Mac Catalyst' build

1. Press **Cmd+Shift+E** to open the Example Browser.
2. Select **Getting Started > Basic Arithmetic**.
3. Click **Open**.
4. Click **Run** in the toolbar.

The console shows `14` for `(3 + 4) * 2`. **Cmd+N** creates an empty project.

### Option B: Build and Test the C++ Engine Only

    cd phograph_core
    cmake -B build
    cmake --build build
    ctest --test-dir build --output-on-failure

The Mac and Windows builds share the core, HP-25, example, and library tests.
Install Python 3 to run them. The Mac build also tests the Swift compiler and editor models.
See [Windows build instructions](https://github.com/avwohl/phographw/blob/master/docs/building.md) for the Windows app.

## Documentation

- [Learn Phograph](https://avwohl.github.io/phograph/) -- step-by-step tutorial covering dataflow basics through OOP and advanced patterns
- [IDE Guide](https://avwohl.github.io/phograph/guide.html) -- canvas navigation, keyboard shortcuts, debugger, and export
- [Language Reference](https://avwohl.github.io/phograph/reference.html) -- complete reference for all data types, primitives, and evaluation rules

The full language specification is also available at `docs/prograph_language.md` (~2650 lines).

More documentation in `docs/`:

- [docs/architecture.md](docs/architecture.md) -- source tree layout: macOS IDE, portable C++ engine, plugin libraries
- [docs/building_and_testing.md](docs/building_and_testing.md) -- prerequisites, engine and example tests, library validation, Xcode project generation, contributions

## Library System

Phograph supports plugin libraries that add new primitives to the environment.

- **Install:** Place a library folder (containing `library.json` and implementation files) in `~/Library/Application Support/Phograph/Libraries/`
- **Manage:** Use **Libraries > Manage Libraries...** to view installed libraries, check versions, and toggle availability
- **Use:** Library primitives appear in the right-click context menu and fuzzy finder (Cmd+K) alongside built-in nodes
- **Create:** A library needs a `library.json` declaring its name, version, and primitives (with input/output counts). See `docs/prograph_language.md` for the library specification.

## Examples

The [example guide](docs/examples.md) shows how to edit inputs and check results.
Start with **Dataflow Basics** for five short graphs.
Then open **Programs** for Word Frequency, Expression Calculator, Bike Traffic Dashboard, or [HP-25](docs/hp25.md).

The **HP-25** calculator also runs as a separate app.
Select the **HP25** scheme and **My Mac (Mac Catalyst)** in Xcode. Press **Cmd+R**.
The [calculator guide](docs/hp25.md) includes two short programs and a tour of the graphs.

The [catalog](examples/catalog.json) lists each project and its purpose.
The browser selects `main` or `/main` when you open an example.

- **Fibonacci** shows how a control selects the recursive case.
- **Word Count** uses a partition to discard empty strings.
- **Dictionary Phonebook** stores objects in a dictionary.
- **FileIO: Write and Read** uses execution wires to order file operations.
- **Game Simulations** run for 60 frames. The IDE shows the last frame.

The HTTP GET example contacts `https://example.com/` when you run it in the app.
The [example tests](docs/building_and_testing.md#example-tests) run offline.

## Contributing

Contributions are welcome.
See [docs/building_and_testing.md](docs/building_and_testing.md#contributing) for the steps.

## License

GPLv3 License - see [LICENSE](LICENSE)

## Privacy

See [PRIVACY.md](PRIVACY.md)

## Author

Aaron Wohl

https://github.com/avwohl/phograph
