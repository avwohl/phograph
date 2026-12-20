# Architecture

Back to the [README](../README.md).

The Mac and Windows editors use the same C++ engine.

    phograph/                    macOS IDE + app
      Phograph/
        App/                     SwiftUI entry point
        Bridge/                  ObjC++ bridge to C++ engine
        Views/                   SwiftUI IDE views (canvas, browser, inspector, front panel)
          IDE/FrontPanelView.swift  Runtime front panel UI
        ViewModels/              IDE state management
        Model/                   Swift ObservableObject models
        Metal/                   MetalRenderer + shaders
        Runtime/                 Swift runtime for compiled programs

    phograph_core/               C++ engine with platform adapters
      src/
        pho_value.{h,cc}         Tagged union for 13 types
        pho_graph.{h,cc}         Graph model: Node, Wire, Method, Case, Class
        pho_eval.{h,cc}          Dataflow evaluator/scheduler
        pho_serial.{h,cc}        JSON serialization/deserialization
        pho_bridge.{h,cc}        C API for Swift/ObjC interop
        pho_prim*.cc             Primitive implementations (~25 files)
        pho_prim_date.cc         Date/time primitives
        pho_prim_methodref.cc    Method reference primitives
        pho_scene.{h,cc}         Scene graph
        pho_draw.{h,cc}          CPU rasterizer with Core Text and Windows GDI labels
        pho_codegen.{h,cc}       Graph-to-Swift compiler
        pho_debug.{h,cc}         Debugger/trace
        pho_thread.{h,cc}        Run loop, timers, event queue
        pho_platform.h           Platform abstraction (no implementation)
        plugins/                 Native audio/MIDI plugin implementations
      tests/                     Engine tests and HP-25 tests

    examples/                    Project files and the Example Browser catalog
    libraries/                   Plugin libraries (10 libraries)
      math/                      factorial, fibonacci, gcd, lcm, is-prime
      crypto/                    SHA-256, HMAC, AES, random bytes, etc.
      image/                     Load/save PNG/JPEG, resize, pixel access
      sound/                     Audio playback, sample generation
      midi/                      MIDI I/O, note on/off, control change
      fileio/                    Read/write/list files and directories
      socket/                    TCP/UDP client/server
      net/                       HTTP get/post
      bitmap/                    Pixel buffer manipulation
      locale/                    Date/time formatting, locale info

    docs/                        Language spec, design docs
    site/                        GitHub Pages tutorial site

## Shared code

[PhographW](https://github.com/avwohl/phographw) uses `add_subdirectory` to build `phograph_core`.
The Xcode targets compile the same engine sources.
Both editors use the primitive registry for node names and pin counts.
They use `pho_fuzzy.h` to rank search results.
Both apps include the projects and catalog from `examples/`.

The host implements the functions in `pho_platform.h`.
The shared primitives use native services for files, time, sockets, fonts, and locale information.
The Mac uses Core Text for labels. Windows uses GDI.
Both renderers blend the text mask into the same pixel format.

The [HP-25 project](../examples/hp25.json) defines the keys, calculator operations, and program steps.
The SwiftUI keypad sends events to the graph. The shared tests send the same events without a window.

## Mac project edits

`ProjectModel` keeps the original fields of each project, section, class, and method.
`MethodModel` keeps one `GraphModel` for each case that the user opens.
When the user edits a case, the model records node positions and converts Swift wire endpoints to integer node IDs.
The editor stores loose wires in `dangling_wires`. The interpreter reads only connected wires.

Run, Debug, and app export load the current project into the engine if the JSON has changed.
Save writes the same model to disk. Save As gives the file exporter a snapshot.
If the user makes more edits during the export, the project still has unsaved changes.

On Apple platforms and Windows, `shape-text` draws a single line of text within the shape bounds.
The `shape-set-font` primitive takes a text shape, a font name, and a size in points.
It returns the same shape with the new font.
