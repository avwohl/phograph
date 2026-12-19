import Foundation
import Combine

/// A project describes its keyboard and handles each event in a graph.
struct KeypadDefinition: Decodable {
    struct Key: Decodable {
        let label: String
        let code: String
        let gold: String
        let blue: String
        let span: Int?
        let color: String?
        let preview: Bool?
        let shortcut: String?
    }

    struct Group: Decodable {
        let title: String
        let labels: [String]
    }

    let title: String
    let subtitle: String
    let handler: String
    let rows: [[Key]]
    let switches: [[String]]
    let monitor: String?
    let groups: [Group]?
}

@MainActor
final class KeypadSession: ObservableObject, Identifiable {
    let layout: KeypadDefinition
    private let bridge: PhographBridge
    @Published private(set) var display = ""
    @Published private(set) var status = ""
    @Published private(set) var switches = [false, false]
    @Published private(set) var problem: String?
    @Published private(set) var values: [String] = []
    @Published private(set) var lines: [String] = []
    @Published private(set) var cursor = 0
    @Published private(set) var revision = 0
    private var delay = 0

    init(bridge: PhographBridge, definition: Data) throws {
        self.bridge = bridge
        layout = try JSONDecoder().decode(KeypadDefinition.self, from: definition)
        guard layout.switches.count == 2, layout.switches.allSatisfy({ $0.count == 2 }),
              !layout.rows.isEmpty, layout.rows.allSatisfy({ !$0.isEmpty }) else {
            throw invalid("Check the keypad rows and switches.")
        }
        try refresh(outputs: call("main"))
    }

    private func invalid(_ message: String) -> NSError {
        NSError(domain: "Phograph.Keypad", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func call(_ method: String, _ inputs: [String] = []) throws -> [Any] {
        let arguments = String(decoding: try JSONEncoder().encode(inputs), as: UTF8.self)
        let result = try bridge.callMethod(method, inputsJSON: arguments)
        let object = try JSONSerialization.jsonObject(with: Data(result.utf8)) as? [String: Any]
        guard object?["status"] as? String == "success", let outputs = object?["outputs"] as? [Any] else {
            throw invalid(object?["error"] as? String ?? "Check the outputs of \(method).")
        }
        return outputs
    }

    private func refresh(outputs: [Any]) throws {
        guard outputs.count == 5, let text = outputs[0] as? String, let mode = outputs[1] as? String,
              let power = outputs[2] as? Bool, let run = outputs[3] as? Bool, let ms = outputs[4] as? Int else {
            throw invalid("The keypad needs display text, status text, two switch states, and a delay.")
        }
        display = text
        status = mode
        switches = [power, run]
        delay = ms <= 0 ? 0 : min(60_000, max(10, ms))
        revision &+= 1
        if let monitor = layout.monitor, power {
            let data = try call(monitor)
            let count = layout.groups?.reduce(0) { $0 + $1.labels.count } ?? 0
            guard data.count == count + 2, let position = data[count] as? Int,
                  let listing = data.last as? String else {
                throw invalid("Check the monitor values, cursor, and program listing.")
            }
            values = data.prefix(count).map { String(describing: $0) }
            cursor = position
            lines = listing.components(separatedBy: "\n")
        } else {
            values = []
            lines = []
            cursor = 0
        }
    }

    func send(_ code: String) {
        do {
            try refresh(outputs: call(layout.handler, [code]))
        } catch {
            delay = 0
            problem = error.localizedDescription
        }
    }

    /// Each timer event runs one step. A key or a closed view cancels the wait.
    func waitForTick() async {
        guard delay > 0 else { return }
        let before = revision
        do {
            try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000)
            if before == revision && !Task.isCancelled { send("tick") }
        } catch { return }
    }
}
