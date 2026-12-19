import Foundation

/// Check the same catalog and graph models that the example browser uses.
@main
struct TestExampleModels {
    static func main() throws {
        let examples = ExampleCatalog.categories.flatMap(\.examples)
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        let expectedNames = Array(CommandLine.arguments.dropFirst(2))
        guard examples.map(\.name) == expectedNames else {
            print("The Swift catalog does not match examples/catalog.json.")
            exit(1)
        }

        for (number, example) in examples.enumerated() {
            let project = ProjectModel(name: example.name)
            try project.loadFromJSON(example.projectJSON)
            guard let entry = project.initialMethod, ["main", "/main"].contains(entry.name),
                  entry.numInputs == 0, !entry.casesRaw.isEmpty else {
                print("\(example.name) does not open at an entry method with no inputs.")
                exit(1)
            }
            for section in project.sections {
                for method in section.methods + section.classes.flatMap(\.methods) {
                    for (index, raw) in method.casesRaw.enumerated() {
                        let graph = project.graph(for: method, caseIndex: index)
                        check(graph, raw: raw, method: method, example: example.name)
                        // Exercise the save path for every case, including helpers and class methods.
                        graph.nodes.first?.x += 5
                    }
                }
            }
            let saved = try project.json()
            let snapshot = directory.appendingPathComponent("project-\(number).json")
            try saved.write(to: snapshot, atomically: true, encoding: .utf8)
            let copy = ProjectModel()
            try copy.loadFromJSON(saved)
            for section in copy.sections {
                for method in section.methods + section.classes.flatMap(\.methods) {
                    for (index, raw) in method.casesRaw.enumerated() {
                        let graph = copy.graph(for: method, caseIndex: index)
                        let nodes = raw["nodes"] as? [[String: Any]]
                        if let position = nodes?.first?["position"] as? [Double] {
                            precondition(graph.nodes.first?.x == CGFloat(position[0]))
                        } else {
                            precondition(graph.nodes.isEmpty)
                        }
                    }
                }
            }
            let reloaded = try copy.json()
            precondition(reloaded == saved, "Unstable project data for \(example.name)")
            if example.name == "Basic Arithmetic" {
                try checkEdits(project, method: entry, directory: directory)
            }
        }
        print("Swift loaded all \(examples.count) examples.")
    }

    static func checkEdits(_ project: ProjectModel, method: MethodModel, directory: URL) throws {
        let graph = project.graph(for: method, caseIndex: 0)
        let factor = graph.nodes.first { $0.constantValue == "2" }!
        project.isDirty = false
        factor.editLiteral("[")
        precondition(factor.invalidLiteral && (try? project.json()) == nil)
        factor.editLiteral("3")
        precondition(project.isDirty)
        let other = MethodModel(name: "helper")
        project.sections[0].methods.append(other)
        let helper = project.graph(for: other, caseIndex: 0)
        let node = GraphNodeModel(x: 23, y: 45, label: "0", nodeType: "constant")
        node.outputPins.append(PinModel(name: "out", index: 0))
        helper.addNode(node)
        node.editLiteral(#"["a", true, 5]"#)
        let loose = GraphWireModel(sourceNodeId: node.id, sourcePin: 0)
        loose.danglingEndpoint = CGPoint(x: 44, y: 66)
        helper.addWire(loose)
        precondition(project.graph(for: method, caseIndex: 0) === graph)
        let path = directory.appendingPathComponent("edited.json")
        try project.json().write(to: path, atomically: true, encoding: .utf8)
        let copy = ProjectModel()
        try copy.loadFromJSON(String(contentsOf: path, encoding: .utf8))
        precondition(!copy.isDirty)
        let reopened = copy.graph(for: copy.initialMethod!, caseIndex: 0)
        let edited = reopened.nodes.first { $0.engineNodeId == factor.engineNodeId }!
        precondition(edited.constantValue == "3" && edited.x == factor.x)
        let second = copy.graph(for: copy.findMethod("helper")!, caseIndex: 0)
        precondition(second.nodes.count == 3 && Set(second.nodes.map(\.engineNodeId)).count == 3)
        precondition(second.wires.first?.danglingEndpoint == loose.danglingEndpoint)
        precondition(second.nodes.first { $0.nodeType == "constant" }?.literal == #"["a",true,5]"#)
        try copy.json().write(to: directory.appendingPathComponent("reopened.json"), atomically: true, encoding: .utf8)

        let wire = reopened.wires.first { $0.sourceNodeId == edited.id }!
        let target = wire.destNodeId!
        let pin = wire.destPin!
        reopened.removeNode(id: edited.id)
        let newFactor = GraphNodeModel(x: 30, y: 60, label: "0", nodeType: "constant")
        newFactor.outputPins.append(PinModel(name: "out", index: 0))
        reopened.addNode(newFactor)
        newFactor.editLiteral("4")
        reopened.addWire(GraphWireModel(sourceNodeId: newFactor.id, sourcePin: 0, destNodeId: target, destPin: pin))
        try copy.json().write(to: directory.appendingPathComponent("rewired.json"), atomically: true, encoding: .utf8)
    }

    static func check(_ graph: GraphModel, raw: [String: Any], method: MethodModel, example: String) {
        let context = "\(example), \(method.name), case \(graph.caseIndex + 1)"
        guard let nodes = raw["nodes"] as? [[String: Any]], nodes.count == graph.nodes.count,
              let wires = raw["wires"] as? [[String: Any]], wires.count == graph.wires.count,
              graph.nodes.first(where: { $0.nodeType == "input_bar" })?.outputPins.count == method.numInputs,
              graph.nodes.first(where: { $0.nodeType == "output_bar" })?.inputPins.count == method.numOutputs else {
            print("Check the nodes, wires, and method pins in \(context).")
            exit(1)
        }
        for node in graph.nodes {
            if node.nodeType == "constant" && node.constantValue == nil {
                print("The editor cannot display constant \(node.engineNodeId) in \(context).")
                exit(1)
            }
            let source = nodes.first { $0["id"] as? Int == Int(node.engineNodeId) }
            if source?["control"] != nil && node.annotation == .none {
                print("The editor cannot display the control on node \(node.engineNodeId) in \(context).")
                exit(1)
            }
        }
    }
}
