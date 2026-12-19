import Foundation
import Combine

/// Swift-side representation of a Phograph project for UI binding.
class ProjectModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var name: String
    @Published var sections: [SectionModel] = []
    @Published var filePath: URL?
    @Published var isDirty: Bool = false
    private var source: [String: Any] = [:]
    @Published var libraryReferences: [LibraryReference] = []

    init(name: String = "Untitled") {
        self.name = name
    }

    enum LoadError: LocalizedError {
        case invalidJSON(String)
        case noSections

        var errorDescription: String? {
            switch self {
            case .invalidJSON(let detail): return "Invalid JSON: \(detail)"
            case .noSections: return "Project has no \"sections\" array"
            }
        }
    }

    /// Load project from JSON string
    func loadFromJSON(_ json: String) throws {
        guard let data = json.data(using: .utf8) else {
            throw LoadError.invalidJSON("string is not valid UTF-8")
        }
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw LoadError.invalidJSON(error.localizedDescription)
        }
        guard let root = parsed as? [String: Any] else {
            throw LoadError.invalidJSON("root is not a JSON object")
        }

        guard let sectionsArray = root["sections"] as? [[String: Any]] else {
            throw LoadError.noSections
        }

        var newSections: [SectionModel] = []
        for sectionDict in sectionsArray {
            let section = SectionModel(
                name: sectionDict["name"] as? String ?? "Untitled"
            )
            section.source = sectionDict
            if let methods = sectionDict["methods"] as? [[String: Any]] {
                section.methods = methods.map(MethodModel.init(source:))
            }
            if let classes = sectionDict["classes"] as? [[String: Any]] {
                for classDict in classes {
                    let classDef = ClassModel(
                        name: classDict["name"] as? String ?? "unnamed",
                        parentName: classDict["parent"] as? String
                    )
                    classDef.source = classDict
                    if let attrs = classDict["attributes"] as? [[String: Any]] {
                        classDef.attributes = attrs.map { attrDict in
                            let name = attrDict["name"] as? String ?? ""
                            let defaultStr = GraphModel.constantText(attrDict["default"]) ?? ""
                            return ClassAttributeModel(name: name, defaultValue: defaultStr, source: attrDict)
                        }
                    }
                    if let classMethods = classDict["methods"] as? [[String: Any]] {
                        classDef.methods = classMethods.map(MethodModel.init(source:))
                    }
                    section.classes.append(classDef)
                }
            }
            newSections.append(section)
        }

        source = root
        self.sections = newSections

        // Parse library references
        if let libsArray = root["libraries"] as? [[String: Any]] {
            self.libraryReferences = libsArray.compactMap { dict in
                guard let name = dict["name"] as? String,
                      let version = dict["version"] as? String else { return nil }
                return LibraryReference(name: name, version: version, source: dict["source"] as? String)
            }
        } else {
            self.libraryReferences = []
        }

        self.isDirty = false
    }

    /// Keep fields that the editor does not interpret, such as guards and local methods.
    func json() throws -> String {
        var root = source
        root["sections"] = try sections.map { section in
            var raw = section.source
            raw["name"] = section.name
            if !section.methods.isEmpty || raw["methods"] != nil {
                raw["methods"] = try section.methods.map { try $0.jsonObject() }
            }
            if !section.classes.isEmpty || raw["classes"] != nil {
                raw["classes"] = try section.classes.map { try $0.jsonObject() }
            }
            return raw
        }
        let data = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }

    func graph(for method: MethodModel, caseIndex: Int) -> GraphModel {
        let graph = method.graph(caseIndex)
        graph.onEdit = { [weak self] in self?.isDirty = true }
        return graph
    }

    var keypadDefinition: Data? {
        guard let keypad = source["keypad"] else { return nil }
        return try? JSONSerialization.data(withJSONObject: keypad, options: [.fragmentsAllowed])
    }

    /// The entry method can follow a helper method in the project file.
    var initialMethod: MethodModel? {
        for section in sections {
            if let entry = section.methods.first(where: { $0.name == "main" || $0.name == "/main" }) {
                return entry
            }
        }
        for section in sections {
            if let method = section.methods.first { return method }
            for cls in section.classes {
                if let method = cls.methods.first { return method }
            }
        }
        return nil
    }

    /// Find a method model by name (searches section methods and class methods)
    func findMethod(_ name: String) -> MethodModel? {
        for section in sections {
            if let m = section.methods.first(where: { $0.name == name }) {
                return m
            }
            for classDef in section.classes {
                if let m = classDef.methods.first(where: { $0.name == name }) {
                    return m
                }
            }
        }
        return nil
    }
}

class SectionModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var name: String
    @Published var methods: [MethodModel] = []
    @Published var classes: [ClassModel] = []
    @Published var isExpanded: Bool = true
    fileprivate var source: [String: Any] = [:]

    init(name: String) {
        self.name = name
    }
}

class MethodModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var name: String
    @Published var numInputs: Int
    @Published var numOutputs: Int
    var caseCount: Int { casesRaw.count }

    fileprivate var source: [String: Any] = [:]
    private var graphs: [Int: GraphModel] = [:]

    fileprivate func graph(_ index: Int) -> GraphModel {
        if let graph = graphs[index] { return graph }
        let graph = GraphModel.fromCaseJSON(casesRaw[index], methodName: name, caseIndex: index)
        graphs[index] = graph
        return graph
    }

    fileprivate func jsonObject() throws -> [String: Any] {
        var raw = source
        raw["name"] = name
        if numInputs != 0 || raw["num_inputs"] != nil { raw["num_inputs"] = numInputs }
        if numOutputs != 0 || raw["num_outputs"] != nil { raw["num_outputs"] = numOutputs }
        var cases = casesRaw
        for (index, graph) in graphs where graph.hasEdits {
            cases[index] = try graph.jsonObject(original: cases[index])
        }
        raw["cases"] = cases
        return raw
    }

    /// Raw JSON dicts for each case (nodes + wires)
    var casesRaw: [[String: Any]] = []

    fileprivate convenience init(source: [String: Any]) {
        self.init(name: source["name"] as? String ?? "unnamed",
                  numInputs: source["num_inputs"] as? Int ?? 0,
                  numOutputs: source["num_outputs"] as? Int ?? 0)
        self.source = source
        if let cases = source["cases"] as? [[String: Any]] { casesRaw = cases }
    }

    init(name: String, numInputs: Int = 0, numOutputs: Int = 0) {
        self.name = name
        self.numInputs = numInputs
        self.numOutputs = numOutputs
        casesRaw = [["input_bar_id": 1, "output_bar_id": 2, "nodes": [
            ["id": 1, "type": "input_bar", "num_inputs": 0, "num_outputs": numInputs],
            ["id": 2, "type": "output_bar", "num_inputs": numOutputs, "num_outputs": 0]
        ], "wires": []]]
    }
}

/// Attribute info for front panel display
struct ClassAttributeModel: Identifiable {
    let id = UUID()
    let name: String
    let defaultValue: String
    var source: [String: Any] = [:]
}

class ClassModel: ObservableObject, Identifiable {
    let id = UUID()
    @Published var name: String
    @Published var parentName: String?
    @Published var attributes: [ClassAttributeModel] = []
    @Published var methods: [MethodModel] = []
    @Published var isExpanded: Bool = true
    fileprivate var source: [String: Any] = [:]

    fileprivate func jsonObject() throws -> [String: Any] {
        var raw = source
        raw["name"] = name
        if parentName != nil { raw["parent"] = parentName }
        if !attributes.isEmpty || raw["attributes"] != nil {
            raw["attributes"] = attributes.map { attr in
                var value = attr.source
                value["name"] = attr.name
                return value
            }
        }
        if !methods.isEmpty || raw["methods"] != nil {
            raw["methods"] = try methods.map { try $0.jsonObject() }
        }
        return raw
    }

    init(name: String, parentName: String? = nil) {
        self.name = name
        self.parentName = parentName
    }
}

extension ProjectModel {
    /// All classes across all sections
    var classes: [ClassModel] {
        sections.flatMap { $0.classes }
    }
}
