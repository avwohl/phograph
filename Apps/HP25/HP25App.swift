import SwiftUI

/// The app and the IDE run the same project with the Phograph interpreter.
@main
struct HP25App: App {
    var body: some Scene {
        WindowGroup {
            CalculatorWindow()
        }
    }
}

private struct CalculatorWindow: View {
    @State private var session: KeypadSession?
    @State private var problem = ""

    var body: some View {
        Group {
            if let session {
                KeypadView(session: session)
            } else {
                Text(problem)
            }
        }
        .task {
            guard session == nil else { return }
            do {
                guard let url = Bundle.main.url(forResource: "hp25", withExtension: "json") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                let data = try Data(contentsOf: url)
                let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                guard let layout = json?["keypad"] else { throw CocoaError(.fileReadCorruptFile) }
                let bridge = PhographBridge()
                try bridge.loadProjectJSON(String(decoding: data, as: UTF8.self))
                session = try KeypadSession(bridge: bridge, definition: JSONSerialization.data(withJSONObject: layout))
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
