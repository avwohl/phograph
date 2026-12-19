import SwiftUI
import UniformTypeIdentifiers

/// Root IDE view with three-panel layout: browser | canvas | inspector.
/// Shows a welcome screen when no project is loaded.
struct IDEWorkspaceView: View {
    @ObservedObject var viewModel: IDEViewModel
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.project != nil {
                    projectView
                } else {
                    welcomeView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            viewModel.libraryManager.discoverLibraries()
        }
        .sheet(isPresented: $viewModel.showExampleBrowser) {
            ExampleBrowserView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showLibraryManager) {
            LibraryManagerView(viewModel: viewModel)
        }
        .sheet(isPresented: $viewModel.showExportSheet) {
            ExportAppSheet(viewModel: viewModel)
        }
        .fullScreenCover(item: $viewModel.keypad) { session in
            KeypadView(session: session) { viewModel.keypad = nil }
        }
        .sheet(isPresented: $viewModel.showCanvasOutput) {
            CanvasOutputView(viewModel: viewModel)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                do {
                    let json = try String(contentsOf: url)
                    viewModel.loadProject(json: json, from: url)
                } catch {
                    viewModel.consoleOutput += "Failed to read \(url.lastPathComponent): \(error.localizedDescription)\n"
                    viewModel.statusMessage = "Open failed"
                }
            }
        }
        .fileExporter(
            isPresented: $viewModel.showSavePanel,
            document: viewModel.pendingSave,
            contentType: .json,
            defaultFilename: (viewModel.project?.name ?? "Untitled") + ".phograph.json"
        ) { result in
            viewModel.finishSaveAs(result)
        }
    }

    private var projectView: some View {
        VStack(spacing: 0) {
            if viewModel.isDebugging {
                DebuggerControlsView(viewModel: viewModel.debugger, ideViewModel: viewModel)
                    .background(Color(.secondarySystemBackground))
                Divider()
            }

            HStack(spacing: 0) {
                if viewModel.showSidebar {
                    ClassBrowserView(viewModel: viewModel)
                        .frame(width: 220)
                    Divider()
                }

                GraphCanvasView(viewModel: viewModel)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if viewModel.showInspector {
                    Divider()
                    InspectorPanelView(viewModel: viewModel)
                        .frame(width: 220)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .toolbar {
            ToolbarView(viewModel: viewModel)
        }
        .overlay {
            if viewModel.showFuzzyFinder {
                FuzzyFinderPopup(
                    isPresented: $viewModel.showFuzzyFinder,
                    items: viewModel.allPrimitiveNames(),
                    onSelect: { name in
                        addNodeFromFuzzyFinder(name: name)
                    }
                )
            }
        }
    }

    private var welcomeView: some View {
        VStack(spacing: 24) {
            Spacer()

            Text("Phograph")
                .font(.system(size: 36, weight: .light))

            Text("Visual Dataflow Programming")
                .font(.title3)
                .foregroundColor(.secondary)

            VStack(spacing: 12) {
                welcomeButton("New Project", shortcut: "N") {
                    viewModel.newProject()
                }
                welcomeButton("Open Project...", shortcut: "O") {
                    openProject()
                }
                .accessibilityIdentifier("welcome.open")
                welcomeButton("Browse Examples...", shortcut: "\u{21E7}E") {
                    viewModel.showExampleBrowser = true
                }
                .accessibilityIdentifier("welcome.examples")
            }
            .padding(.top, 8)

            Spacer()

            Link("https://github.com/avwohl/phograph",
                 destination: URL(string: "https://github.com/avwohl/phograph")!)
                .font(.caption)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private func welcomeButton(_ title: String, shortcut: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .frame(width: 160, alignment: .leading)
                Text("\u{2318}\(shortcut)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .buttonStyle(.bordered)
    }

    private func openProject() {
        showFileImporter = true
    }

    private func addNodeFromFuzzyFinder(name: String) {
        guard let graph = viewModel.currentGraph else { return }

        // Detect class-derived node types by prefix/pattern
        if name.hasPrefix("new ") {
            _ = String(name.dropFirst(4))
            let node = GraphNodeModel(x: 200, y: 200, label: name, nodeType: "instance_generator")
            node.outputPins.append(PinModel(name: "out0", index: 0))
            node.height = node.computeHeight()
            node.width = max(node.width, CGFloat(name.count) * 9.5 + 40)
            graph.addNode(node)
            viewModel.showFuzzyFinder = false
            return
        }

        if name.hasPrefix("get ") {
            let node = GraphNodeModel(x: 200, y: 200, label: name, nodeType: "get")
            node.inputPins.append(PinModel(name: "in0", index: 0))
            node.outputPins.append(PinModel(name: "out0", index: 0))
            node.outputPins.append(PinModel(name: "out1", index: 1))
            node.height = node.computeHeight()
            node.width = max(node.width, CGFloat(name.count) * 9.5 + 40)
            graph.addNode(node)
            viewModel.showFuzzyFinder = false
            return
        }

        if name.hasPrefix("set ") {
            let node = GraphNodeModel(x: 200, y: 200, label: name, nodeType: "set")
            node.inputPins.append(PinModel(name: "in0", index: 0))
            node.inputPins.append(PinModel(name: "in1", index: 1))
            node.outputPins.append(PinModel(name: "out0", index: 0))
            node.height = node.computeHeight()
            node.width = max(node.width, CGFloat(name.count) * 9.5 + 40)
            graph.addNode(node)
            viewModel.showFuzzyFinder = false
            return
        }

        if name.contains("/") && !name.hasPrefix("/") {
            // ClassName/methodName format — look up method pin counts
            let parts = name.split(separator: "/", maxSplits: 1)
            let methodName = parts.count > 1 ? String(parts[1]) : name
            var numIn = 1, numOut = 1
            if let method = viewModel.project?.findMethod(methodName) {
                numIn = method.numInputs
                numOut = method.numOutputs
            }
            let node = GraphNodeModel(x: 200, y: 200, label: methodName, nodeType: "method_call")
            for i in 0..<numIn { node.inputPins.append(PinModel(name: "in\(i)", index: i)) }
            for i in 0..<numOut { node.outputPins.append(PinModel(name: "out\(i)", index: i)) }
            node.height = node.computeHeight()
            node.width = max(node.width, CGFloat(methodName.count) * 9.5 + 40)
            graph.addNode(node)
            viewModel.showFuzzyFinder = false
            return
        }

        // Default: primitive or library node
        let node = GraphNodeModel(x: 200, y: 200, label: name, nodeType: "primitive")

        // Look up correct pin counts from library primitives
        if let result = viewModel.libraryPrimitive(named: name) {
            let prim = result.primitive
            for i in 0..<prim.num_inputs {
                node.inputPins.append(PinModel(name: "in\(i)", index: i))
            }
            for i in 0..<prim.num_outputs {
                node.outputPins.append(PinModel(name: "out\(i)", index: i))
            }
            node.libraryName = result.library.manifest.name
        } else {
            // Check if it's a known universal method
            if let method = viewModel.project?.findMethod(name) {
                node.nodeType = "method_call"
                for i in 0..<method.numInputs { node.inputPins.append(PinModel(name: "in\(i)", index: i)) }
                for i in 0..<method.numOutputs { node.outputPins.append(PinModel(name: "out\(i)", index: i)) }
            } else if let counts = viewModel.bridge.pinCounts(forPrimitive: name) {
                node.inputPins = (0..<counts[0].intValue).map { PinModel(name: "in\($0)", index: $0) }
                node.outputPins = (0..<counts[1].intValue).map { PinModel(name: "out\($0)", index: $0) }
            } else {
                return
            }
        }

        node.height = node.computeHeight()
        let labelWidth = CGFloat(name.count) * 9.5 + 40
        node.width = max(node.width, labelWidth)
        graph.addNode(node)
        viewModel.showFuzzyFinder = false
    }
}

/// Minimal FileDocument wrapper for JSON project save/export.
struct ProjectDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var json: String

    init(json: String) {
        self.json = json
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let str = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        json = str
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let data = json.data(using: .utf8) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return FileWrapper(regularFileWithContents: data)
    }
}
