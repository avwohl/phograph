import Foundation
import Combine
import CoreGraphics

/// Observable graph model for SwiftUI binding.
/// Represents a single case's graph for display in the canvas.
class GraphModel: ObservableObject {
    @Published var nodes: [GraphNodeModel] = []
    @Published var wires: [GraphWireModel] = []
    @Published var selectedNodeIds: Set<UUID> = []
    @Published var selectedWireIds: Set<UUID> = []
    @Published var methodName: String = ""
    @Published var caseIndex: Int = 0

    /// Camera state
    @Published var panOffset: CGPoint = .zero
    @Published var zoomScale: CGFloat = 1.0

    var onEdit: (() -> Void)?
    private(set) var hasEdits = false

    fileprivate func didEdit() {
        hasEdits = true
        onEdit?()
        objectWillChange.send()
    }

    func addNode(_ node: GraphNodeModel) {
        node.engineNodeId = (nodes.map(\.engineNodeId).max() ?? 0) + 1
        node.graph = self
        nodes.append(node)
        didEdit()
    }

    func removeNode(id: UUID) {
        guard let node = nodes.first(where: { $0.id == id }), !node.isBar else { return }
        let removedWireIds = Set(wires.filter { $0.sourceNodeId == id || $0.destNodeId == id }.map(\.id))
        selectedWireIds.subtract(removedWireIds)
        nodes.removeAll { $0.id == id }
        wires.removeAll { $0.sourceNodeId == id || $0.destNodeId == id }
        didEdit()
    }

    func addWire(_ wire: GraphWireModel) {
        wire.graph = self
        wires.append(wire)
        didEdit()
    }

    func removeWire(id: UUID) {
        wires.removeAll { $0.id == id }
        selectedWireIds.remove(id)
        didEdit()
    }

    func selectNode(id: UUID, exclusive: Bool = true) {
        if exclusive {
            selectedNodeIds = [id]
            selectedWireIds.removeAll()
        } else {
            selectedNodeIds.insert(id)
        }
    }

    func selectWire(id: UUID, exclusive: Bool = true) {
        if exclusive {
            selectedWireIds = [id]
            selectedNodeIds.removeAll()
        } else {
            selectedWireIds.insert(id)
        }
    }

    func deselectAll() {
        selectedNodeIds.removeAll()
        selectedWireIds.removeAll()
    }

    /// Find a wire connected to a specific input pin
    func wireToInput(nodeId: UUID, pinIndex: Int) -> GraphWireModel? {
        wires.first { !$0.isExecution && $0.destNodeId == nodeId && $0.destPin == pinIndex }
    }

    /// Reconnect a dangling wire to a destination pin
    func reconnectWire(id: UUID, destNodeId: UUID, destPin: Int) {
        guard let wire = wires.first(where: { $0.id == id }) else { return }
        wire.destNodeId = destNodeId
        wire.destPin = destPin
        wire.danglingEndpoint = nil
        didEdit()
    }

    /// Disconnect a wire's destination, making it dangling
    func disconnectWireDest(id: UUID, endpoint: CGPoint) {
        guard let wire = wires.first(where: { $0.id == id }) else { return }
        wire.destNodeId = nil
        wire.destPin = nil
        wire.danglingEndpoint = endpoint
        didEdit()
    }

    /// Find the nearest input pin to a graph point within a threshold
    func findNearestInputPin(at point: CGPoint, threshold: CGFloat = 20) -> (nodeId: UUID, pinIndex: Int, position: CGPoint)? {
        var best: (nodeId: UUID, pinIndex: Int, position: CGPoint)?
        var bestDist = threshold
        for node in nodes {
            for (i, _) in node.inputPins.enumerated() {
                let px = CGFloat(i + 1) * node.width / CGFloat(node.inputPins.count + 1)
                let pinPos = CGPoint(x: node.x + px, y: node.y)
                let d = hypot(point.x - pinPos.x, point.y - pinPos.y)
                if d < bestDist {
                    bestDist = d
                    best = (node.id, i, pinPos)
                }
            }
        }
        return best
    }

    /// Find the nearest output pin to a graph point within a threshold
    func findNearestOutputPin(at point: CGPoint, threshold: CGFloat = 20) -> (nodeId: UUID, pinIndex: Int, position: CGPoint)? {
        var best: (nodeId: UUID, pinIndex: Int, position: CGPoint)?
        var bestDist = threshold
        for node in nodes {
            for (i, _) in node.outputPins.enumerated() {
                let px = CGFloat(i + 1) * node.width / CGFloat(node.outputPins.count + 1)
                let pinPos = CGPoint(x: node.x + px, y: node.y + node.height)
                let d = hypot(point.x - pinPos.x, point.y - pinPos.y)
                if d < bestDist {
                    bestDist = d
                    best = (node.id, i, pinPos)
                }
            }
        }
        return best
    }

    func nodeAt(point: CGPoint) -> GraphNodeModel? {
        for node in nodes.reversed() {
            let rect = CGRect(x: node.x, y: node.y, width: node.width, height: node.height)
            if rect.contains(point) {
                return node
            }
        }
        return nil
    }

    /// The engine uses integer IDs. SwiftUI uses UUIDs for selection and wire endpoints.
    func jsonObject(original: [String: Any]) throws -> [String: Any] {
        var result = original
        let ids = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, Int($0.engineNodeId)) })
        result["nodes"] = try nodes.map { try $0.jsonObject() }

        var connected: [[String: Any]] = []
        var loose: [[String: Any]] = []
        for wire in wires {
            guard let source = ids[wire.sourceNodeId] else { throw CocoaError(.fileWriteUnknown) }
            var raw = wire.source
            raw["source_node"] = source
            raw["source_pin"] = wire.sourcePin
            if !wire.name.isEmpty || raw["name"] != nil { raw["name"] = wire.name }
            if wire.isExecution { raw["is_execution"] = true }
            if let id = wire.destNodeId, let target = ids[id], let pin = wire.destPin {
                raw["target_node"] = target
                raw["target_pin"] = pin
                raw.removeValue(forKey: "endpoint")
                connected.append(raw)
            } else if let point = wire.danglingEndpoint {
                raw.removeValue(forKey: "target_node")
                raw.removeValue(forKey: "target_pin")
                raw["endpoint"] = [point.x, point.y]
                loose.append(raw)
            } else {
                throw CocoaError(.fileWriteUnknown)
            }
        }
        result["wires"] = connected
        result["dangling_wires"] = loose.isEmpty ? nil : loose
        return result
    }

    /// Examples use both JSON literals and typed constants.
    static func constantText(_ raw: Any?) -> String? {
        guard let raw = raw else { return nil }
        let value = (raw as? [String: Any])?["value"] ?? raw
        if let text = value as? String { return text }
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]) else {
            return nil
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Build a GraphModel from raw JSON case data
    static func fromCaseJSON(_ caseDict: [String: Any], methodName: String, caseIndex: Int) -> GraphModel {
        let graph = GraphModel()
        graph.methodName = methodName
        graph.caseIndex = caseIndex

        // Parse nodes
        var nodeIdToUUID: [Int: UUID] = [:]

        guard let nodesArray = caseDict["nodes"] as? [[String: Any]] else {
            return graph
        }

        let inputBarId = caseDict["input_bar_id"] as? Int ?? 0
        let outputBarId = caseDict["output_bar_id"] as? Int ?? 0

        // Auto-layout: arrange nodes in columns by topological depth
        // First pass: collect nodes and compute depth
        struct RawNode {
            var source: [String: Any]
            var nodeId: Int
            var name: String
            var nodeType: String
            var numInputs: Int
            var numOutputs: Int
            var constantValue: String?
            var annotation: GraphNodeModel.NodeAnnotation
            var libraryName: String?
            var inputNames: [String]?
            var outputNames: [String]?
        }

        var rawNodes: [RawNode] = []
        for nodeDict in nodesArray {
            let nodeId = nodeDict["id"] as? Int ?? 0
            let typeStr = nodeDict["type"] as? String ?? "primitive"
            let name = nodeDict["name"] as? String ?? typeStr
            let numIn = nodeDict["num_inputs"] as? Int ?? 0
            let numOut = nodeDict["num_outputs"] as? Int ?? 0

            let constVal = typeStr == "constant" ? constantText(nodeDict["value"]) : nil
            let annotation = nodeDict["annotation"] as? String ?? nodeDict["control"] as? String ?? "none"
            let handlesErrors = nodeDict["has_try"] as? Bool ?? false

            let libName = nodeDict["library"] as? String
            let inNames = nodeDict["input_names"] as? [String]
            let outNames = nodeDict["output_names"] as? [String]

            rawNodes.append(RawNode(
                source: nodeDict,
                nodeId: nodeId, name: name, nodeType: typeStr,
                numInputs: numIn, numOutputs: numOut, constantValue: constVal,
                annotation: handlesErrors ? .handleError : GraphNodeModel.NodeAnnotation(json: annotation),
                libraryName: libName, inputNames: inNames, outputNames: outNames
            ))
        }

        // Parse wires for topological sorting
        let connected = caseDict["wires"] as? [[String: Any]] ?? []
        let loose = caseDict["dangling_wires"] as? [[String: Any]] ?? []
        let wiresRaw = connected.map { (src: $0["source_node"] as? Int ?? 0, dst: $0["target_node"] as? Int ?? 0) }

        // Compute topological depth for layout (top-to-bottom)
        // Input bar is always row 0; everything else starts at row 1+
        var depth: [Int: Int] = [:]
        for rn in rawNodes {
            depth[rn.nodeId] = (rn.nodeId == inputBarId) ? 0 : 1
        }

        for _ in 0..<rawNodes.count {
            for w in wiresRaw {
                let srcDepth = depth[w.src] ?? 0
                let dstDepth = depth[w.dst] ?? 0
                if srcDepth + 1 > dstDepth {
                    depth[w.dst] = srcDepth + 1
                }
            }
        }

        // Pull leaf nodes (no incoming wires, not input bar) to 1 row above their consumer
        let nodesWithIncoming = Set(wiresRaw.map { $0.dst })
        for rn in rawNodes {
            if rn.nodeId != inputBarId && !nodesWithIncoming.contains(rn.nodeId) {
                let consumerDepths = wiresRaw
                    .filter { $0.src == rn.nodeId }
                    .compactMap { depth[$0.dst] }
                if let minConsumer = consumerDepths.min() {
                    depth[rn.nodeId] = max(1, minConsumer - 1)
                }
            }
        }

        // Output bar is always the last row
        let maxDepth = depth.values.max() ?? 0
        depth[outputBarId] = max(maxDepth, (depth[outputBarId] ?? 0))

        // Group by depth for row layout (top-to-bottom like real Prograph)
        var rows: [Int: [RawNode]] = [:]
        for rn in rawNodes {
            let d = depth[rn.nodeId] ?? 0
            rows[d, default: []].append(rn)
        }

        let rowSpacing: CGFloat = 120
        let colSpacing: CGFloat = 215
        let startX: CGFloat = 40
        let startY: CGFloat = 40
        let maxColumns = 4
        let wrapRowOffset: CGFloat = 60

        // Compute cumulative Y for each depth, accounting for row wrapping
        let sortedDepths = rows.keys.sorted()
        var yForDepth: [Int: CGFloat] = [:]
        var currentY: CGFloat = startY
        for d in sortedDepths {
            yForDepth[d] = currentY
            let count = rows[d]?.count ?? 1
            let subRows = max(1, Int(ceil(Double(count) / Double(maxColumns))))
            currentY += rowSpacing + CGFloat(subRows - 1) * wrapRowOffset
        }

        // Create GraphNodeModels with auto-layout positions
        // depth = row (Y), nodes at same depth spread horizontally (X)
        // Wraps to sub-rows when > maxColumns at same depth
        for (row, nodesInRow) in rows.sorted(by: { $0.key < $1.key }) {
            for (index, rn) in nodesInRow.enumerated() {
                let col = index % maxColumns
                let subRow = index / maxColumns
                let x = startX + CGFloat(col) * colSpacing
                let y = (yForDepth[row] ?? startY) + CGFloat(subRow) * wrapRowOffset

                let displayName: String
                let displayType: String
                switch rn.nodeType {
                case "input_bar":
                    displayName = "Inputs"
                    displayType = "input_bar"
                case "output_bar":
                    displayName = "Outputs"
                    displayType = "output_bar"
                case "constant":
                    displayName = rn.constantValue ?? "?"
                    displayType = "constant"
                case "primitive":
                    displayName = rn.name
                    displayType = "primitive"
                case "method_call":
                    displayName = rn.name
                    displayType = "method_call"
                case "instance_generator":
                    displayName = "new \(rn.name)"
                    displayType = "instance"
                case "get":
                    displayName = "get \(rn.name)"
                    displayType = "get"
                case "set":
                    displayName = "set \(rn.name)"
                    displayType = "set"
                default:
                    displayName = rn.name
                    displayType = rn.nodeType
                }

                let node = GraphNodeModel(x: x, y: y, label: displayName, nodeType: displayType)
                node.source = rn.source
                if let position = rn.source["position"] as? [Double], position.count == 2 {
                    node.x = position[0]
                    node.y = position[1]
                }
                node.engineNodeId = UInt32(rn.nodeId)

                for i in 0..<rn.numInputs {
                    let pinName = rn.inputNames?[safe: i] ?? "in\(i)"
                    node.inputPins.append(PinModel(name: pinName, index: i))
                }
                for i in 0..<rn.numOutputs {
                    let pinName = rn.outputNames?[safe: i] ?? "out\(i)"
                    node.outputPins.append(PinModel(name: pinName, index: i))
                }
                node.constantValue = rn.constantValue
                node.libraryName = rn.libraryName
                node.annotation = rn.annotation
                node.height = node.computeHeight()
                // Widen for long labels, but cap to avoid overly wide nodes
                let labelWidth = CGFloat(displayName.count) * 9.5 + 40
                node.width = min(max(node.width, labelWidth), 200)

                nodeIdToUUID[rn.nodeId] = node.id
                node.graph = graph
                graph.nodes.append(node)
            }
        }

        // Layout changes the drawing order. Preserve file order for independent operations.
        var order: [UInt32: Int] = [:]
        for (index, raw) in rawNodes.enumerated() { order[UInt32(raw.nodeId)] = index }
        graph.nodes.sort { order[$0.engineNodeId, default: 0] < order[$1.engineNodeId, default: 0] }

        // Create wires
        for w in connected + loose {
            guard let src = w["source_node"] as? Int, let srcUUID = nodeIdToUUID[src] else { continue }
            let dstUUID = (w["target_node"] as? Int).flatMap { nodeIdToUUID[$0] }
            let wire = GraphWireModel(
                sourceNodeId: srcUUID, sourcePin: w["source_pin"] as? Int ?? 0,
                destNodeId: dstUUID, destPin: dstUUID == nil ? nil : (w["target_pin"] as? Int ?? 0)
            )
            wire.source = w
            wire.name = w["name"] as? String ?? ""
            wire.isExecution = w["is_execution"] as? Bool ?? false
            if let point = w["endpoint"] as? [Double], point.count == 2 {
                wire.danglingEndpoint = CGPoint(x: point[0], y: point[1])
            }
            wire.graph = graph
            graph.wires.append(wire)
        }

        return graph
    }
}

class GraphNodeModel: ObservableObject, Identifiable {
    let id = UUID()
    weak var graph: GraphModel?
    var source: [String: Any] = [:]
    var isBar: Bool { nodeType == "input_bar" || nodeType == "output_bar" }
    @Published var x: CGFloat { didSet { graph?.didEdit() } }
    @Published var y: CGFloat { didSet { graph?.didEdit() } }
    @Published var width: CGFloat = 160
    @Published var height: CGFloat = 80
    @Published var label: String
    @Published var nodeType: String // "primitive", "method_call", "constant", etc.
    @Published var inputPins: [PinModel] = []
    @Published var outputPins: [PinModel] = []

    /// Value for constant nodes
    @Published var constantValue: String?

    private(set) var editedLiteral: String?

    var literal: String {
        if let editedLiteral { return editedLiteral }
        guard let raw = source["value"] else { return constantValue ?? "0" }
        let value = (raw as? [String: Any])?["value"] ?? raw
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .withoutEscapingSlashes]) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    private var parsedLiteral: Any? {
        guard let value = try? JSONSerialization.jsonObject(with: Data(literal.utf8), options: [.fragmentsAllowed]) else { return nil }
        func supported(_ item: Any) -> Bool {
            if let list = item as? [Any] { return list.allSatisfy(supported) }
            return !(item is [String: Any])
        }
        return supported(value) ? value : nil
    }

    var invalidLiteral: Bool { editedLiteral != nil && parsedLiteral == nil }

    func editLiteral(_ text: String) {
        editedLiteral = text
        label = GraphModel.constantText(parsedLiteral) ?? text
        constantValue = label
        graph?.didEdit()
    }

    fileprivate func jsonObject() throws -> [String: Any] {
        var raw = source
        raw["id"] = Int(engineNodeId)
        raw["position"] = [x, y]
        if source.isEmpty {
            raw["type"] = nodeType == "instance" ? "instance_generator" : nodeType
            raw["num_inputs"] = inputPins.count
            raw["num_outputs"] = outputPins.count
            if nodeType != "constant" {
                let prefix = ["instance_generator": "new ", "instance": "new ", "get": "get ", "set": "set "][nodeType]
                raw["name"] = String(label.dropFirst(prefix?.count ?? 0))
            }
            if let libraryName { raw["library"] = libraryName }
        }
        if nodeType == "constant", editedLiteral != nil || source["value"] == nil {
            guard let value = parsedLiteral else {
                throw ProjectModel.LoadError.invalidJSON("Check the value of constant \(engineNodeId) in \(graph?.methodName ?? "the graph").")
            }
            if var wrapper = raw["value"] as? [String: Any] {
                wrapper["value"] = value
                if let number = value as? NSNumber {
                    if CFGetTypeID(number) == CFBooleanGetTypeID() { wrapper["type"] = "boolean" }
                    else { wrapper["type"] = number.doubleValue.rounded() == number.doubleValue ? "integer" : "real" }
                } else if value is String { wrapper["type"] = "string" }
                else if value is [Any] { wrapper["type"] = "list" }
                else { wrapper["type"] = "null" }
                raw["value"] = wrapper
            } else {
                raw["value"] = value
            }
        }
        return raw
    }

    /// Trace value (shown during debugging)
    @Published var traceValues: [String] = []

    /// Engine node ID (from C++ engine, used for debugger breakpoints)
    var engineNodeId: UInt32 = 0

    /// Library that owns this primitive (nil for built-in)
    @Published var libraryName: String?

    /// Prograph annotation (loop, match, control flow)
    @Published var annotation: NodeAnnotation = .none

    enum NodeAnnotation: String {
        case none
        case loop, listMap, partition, inject, handleError
        case nextCaseOnFailure, nextCaseOnSuccess
        case continueOnFailure, terminateOnSuccess, terminateOnFailure
        case finishOnSuccess, finishOnFailure, failOnSuccess, failOnFailure

        init(json: String) {
            // Control names use hyphens. The original badges use camel case.
            let parts = json.split(separator: "-")
            let name = String(parts.first ?? "") + parts.dropFirst().map { $0.capitalized }.joined()
            self = Self(rawValue: name) ?? .none
        }
    }

    init(x: CGFloat, y: CGFloat, label: String, nodeType: String = "primitive") {
        self.x = x
        self.y = y
        self.label = label
        self.nodeType = nodeType
    }

    func computeHeight() -> CGFloat {
        // Top-to-bottom Prograph layout: pin circles on top/bottom edges
        // pinRadius(6) top + header(30+padding) + pinRadius(6) bottom
        let pinSpace: CGFloat = 6
        let headerHeight: CGFloat = 34
        var h = headerHeight
        if inputPins.count > 0 { h += pinSpace }
        if outputPins.count > 0 { h += pinSpace }
        return h
    }
}

class PinModel: Identifiable {
    let id = UUID()
    let name: String
    let index: Int
    /// Phase 12: optional pin (dashed circle)
    var isOptional: Bool = false
    /// Phase 12: hot pin (default true; cold = hollow fill)
    var isHot: Bool = true

    init(name: String, index: Int, isOptional: Bool = false, isHot: Bool = true) {
        self.name = name
        self.index = index
        self.isOptional = isOptional
        self.isHot = isHot
    }
}

class GraphWireModel: ObservableObject, Identifiable {
    let id = UUID()
    let sourceNodeId: UUID
    let sourcePin: Int
    @Published var destNodeId: UUID?
    @Published var destPin: Int?
    weak var graph: GraphModel?
    fileprivate var source: [String: Any] = [:]
    @Published var name: String = "" { didSet { graph?.didEdit() } }
    @Published var danglingEndpoint: CGPoint?
    /// Phase 11: execution ordering wire (rendered as dashed gray)
    var isExecution: Bool = false

    init(sourceNodeId: UUID, sourcePin: Int, destNodeId: UUID? = nil, destPin: Int? = nil) {
        self.sourceNodeId = sourceNodeId
        self.sourcePin = sourcePin
        self.destNodeId = destNodeId
        self.destPin = destPin
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
