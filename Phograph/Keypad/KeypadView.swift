import SwiftUI

private let amber = Color(red: 1, green: 0.73, blue: 0.31)
private let cyan = Color(red: 0.39, green: 0.81, blue: 1)
private let graphite = Color(red: 0.105, green: 0.112, blue: 0.125)

struct KeypadView: View {
    @ObservedObject var session: KeypadSession
    var close: (() -> Void)?
    @State private var page = 0

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width >= 655 && session.layout.monitor != nil
            let scale = min(1.22, max(0, proxy.size.width - (side ? 312 : 12)) / 350,
                            max(0.6, (proxy.size.height - (close == nil ? 16 : 52)) / 644))
            ZStack {
                Color(red: 0.91, green: 0.898, blue: 0.865).ignoresSafeArea()
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        if close != nil { Color.clear.frame(height: 26) }
                        HStack(spacing: 28) {
                            face
                                .scaleEffect(scale)
                                .frame(width: 350 * scale, height: 644 * scale)
                            if side {
                                monitor.frame(width: 250, height: min(600, 610 * scale))
                            }
                        }
                        if !side && session.layout.monitor != nil {
                            monitor.frame(width: min(340, max(0, proxy.size.width - 24)), height: 530)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                if let close {
                    Button(action: close) {
                        Label("Done", systemImage: "xmark").font(.callout.weight(.medium))
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Color.white.opacity(0.72), in: Capsule())
                    }
                    .accessibilityIdentifier("keypad.close")
                    .buttonStyle(.plain)
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                if let problem = session.problem {
                    Text(problem).padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .preferredColorScheme(.light)
        .task(id: session.revision) { await session.waitForTick() }
        .onChange(of: session.switches[1]) { page = $0 ? 0 : 1 }
    }

    private var face: some View {
        VStack(spacing: 0) {
            LEDReadout(text: session.display)
                .padding(.horizontal, 16)
                .frame(height: 66)
                .background(LinearGradient(colors: [Color(red: 0.14, green: 0.025, blue: 0.027), .black],
                                           startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.18), lineWidth: 1))
            HStack {
                ForEach(0..<2, id: \.self) { i in
                    if i == 1 { Spacer() }
                    slideSwitch(i)
                }
            }
            .frame(height: 40)
            Rectangle().fill(.white.opacity(0.24)).frame(height: 1)
            ForEach(session.layout.rows.indices, id: \.self) { index in
                row(session.layout.rows[index])
            }
            Spacer(minLength: 4)
            Rectangle().fill(.white.opacity(0.24)).frame(height: 1)
            HStack {
                Text(session.layout.title).font(.system(size: 17, weight: .bold, design: .rounded))
                Spacer()
                Text(session.status).font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(amber)
                    .accessibilityIdentifier("keypad.status")
            }
            .foregroundStyle(.white)
            .frame(height: 34)
        }
        .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 6)
        .frame(width: 350, height: 644)
        .background(LinearGradient(colors: [Color(white: 0.23), graphite, Color(white: 0.07)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(Color(white: 0.38), lineWidth: 2))
        .shadow(color: .black.opacity(0.28), radius: 12, x: 2, y: 7)
    }

    private func slideSwitch(_ i: Int) -> some View {
        let right = session.switches[i]
        let labels = session.layout.switches[i]
        return Button { session.send("switch\(i)") } label: {
            HStack(spacing: 6) {
                Text(labels[0])
                Capsule().fill(.black).frame(width: 50, height: 19)
                    .overlay(alignment: right ? .trailing : .leading) {
                        RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.63))
                            .frame(width: 25, height: 16)
                            .overlay(Image(systemName: "line.3.horizontal").rotationEffect(.degrees(90))
                                .foregroundStyle(.black.opacity(0.6)))
                            .padding(2)
                    }
                Text(labels[1])
            }
            .foregroundStyle(.white)
            .font(.system(size: 10, weight: .bold))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("keypad.switch\(i)")
        .accessibilityValue(labels[right ? 1 : 0])
    }

    private func row(_ keys: [KeypadDefinition.Key]) -> some View {
        let units = keys.reduce(0) { $0 + max(1, $1.span ?? 1) }
        let unit = 322 / CGFloat(units)
        return HStack(spacing: 8) {
            ForEach(keys.indices, id: \.self) { i in
                let key = keys[i]
                Button { session.send(key.code) } label: {
                    Text(key.label)
                }
                .buttonStyle(KeyStyle(key: key, session: session))
                .frame(width: max(1, unit * CGFloat(key.span ?? 1) - 8))
                .accessibilityIdentifier("keypad.\(key.code)")
                .accessibilityLabel([key.label, key.gold, key.blue].filter { !$0.isEmpty }.joined(separator: ", "))
                .shortcut(key.shortcut)
            }
        }.frame(height: 67)
    }

    private var monitor: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(session.layout.subtitle.uppercased())
                .font(.system(size: 11, weight: .bold)).tracking(1.3)
                .foregroundStyle(.secondary)
            Picker("Inspect", selection: $page) {
                Text("Memory").tag(0)
                Text("Program").tag(1)
            }.pickerStyle(.segmented)
            if page == 0 {
                let groups = session.layout.groups ?? []
                ScrollView(showsIndicators: false) {
                    ForEach(groups.indices, id: \.self) { i in
                        let offset = groups.prefix(i).reduce(0) { $0 + $1.labels.count }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(groups[i].title).font(.headline).padding(.bottom, 6)
                            ForEach(groups[i].labels.indices, id: \.self) { j in
                                let index = offset + j
                                HStack {
                                    Text(groups[i].labels[j]).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(session.values.indices.contains(index) ? session.values[index] : "—")
                                        .lineLimit(1).minimumScaleFactor(0.66)
                                        .accessibilityIdentifier("keypad.value.\(index)")
                                }.frame(height: 28)
                                Divider()
                            }
                        }.padding(.vertical, 7)
                    }
                }
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(session.lines.indices, id: \.self) { i in
                                let selected = i + 1 == session.cursor
                                HStack {
                                    Text(String(format: "%02d", i + 1)).opacity(0.65)
                                    Spacer()
                                    Text(session.lines[i])
                                }
                                .padding(.horizontal, 10).frame(height: 28)
                                .foregroundStyle(selected ? Color.white : graphite)
                                .background(selected ? graphite : .clear, in: RoundedRectangle(cornerRadius: 5))
                                .id(i + 1)
                            }
                        }
                    }
                    .onAppear { reader.scrollTo(max(1, session.cursor), anchor: .center) }
                    .onChange(of: session.cursor) { reader.scrollTo(max(1, $0), anchor: .center) }
                }
            }
        }
        .foregroundStyle(graphite)
        .font(.system(size: 14, weight: .medium, design: .monospaced))
        .padding(14)
        .background(.white.opacity(0.54), in: RoundedRectangle(cornerRadius: 16))
    }
}

private extension View {
    @ViewBuilder func shortcut(_ shortcut: String?) -> some View {
        switch shortcut {
        case "return": keyboardShortcut(.return, modifiers: [])
        case "delete": keyboardShortcut(.delete, modifiers: [])
        case "space": keyboardShortcut(.space, modifiers: [])
        default:
            if let letter = shortcut?.first {
                keyboardShortcut(KeyEquivalent(letter), modifiers: [])
            } else {
                self
            }
        }
    }
}

private struct KeyStyle: ButtonStyle {
    let key: KeypadDefinition.Key
    let session: KeypadSession

    func makeBody(configuration: Configuration) -> some View {
        let light = key.color == "ivory"
        let cap = key.color == "gold" ? amber : key.color == "blue" ? cyan :
            light ? Color(red: 0.96, green: 0.946, blue: 0.88) : Color(white: 0.24)
        VStack(spacing: 1) {
            Text(key.gold).font(.system(size: 13, weight: .medium))
                .foregroundStyle(amber).frame(height: 18)
            VStack(spacing: 0) {
                configuration.label
                    .font(.system(size: light ? 19 : 15, weight: .bold, design: .rounded))
                    .foregroundStyle(key.color != nil ? graphite : .white)
                    .frame(maxWidth: .infinity).frame(height: 28)
                    .background(cap.gradient, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.white.opacity(0.2)))
                Text(key.blue).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(cyan).frame(height: 15)
            }
            .background(.black.opacity(0.66), in: RoundedRectangle(cornerRadius: 5))
            .shadow(color: .black.opacity(0.6), radius: 1, y: 2)
            .offset(y: configuration.isPressed ? 2 : 0)
            .opacity(configuration.isPressed ? 0.7 : 1)
        }
        .contentShape(Rectangle())
        .onChange(of: configuration.isPressed) { pressed in
            if key.preview == true { session.send(pressed ? "hold" + key.code : "release") }
        }
    }
}

private struct LEDReadout: View {
    let text: String
    // The low seven bits select the segments from the top clockwise, then the center.
    private static let masks: [Character: Int] = [
        "0": 63, "1": 6, "2": 91, "3": 79, "4": 102, "5": 109,
        "6": 125, "7": 7, "8": 127, "9": 111, "-": 64, "E": 121,
        "r": 80, "o": 92, "O": 63, "F": 113
    ]

    var body: some View {
        Canvas { context, size in
            let color = Color(red: 1, green: 0.23, blue: 0.16)
            let digits = text.filter { $0 != "." }.count
            let pitch = size.width / CGFloat(max(12, digits + 1))
            let segments = [
                (3, 0, 14, 0), (16, 2, 16, 14), (16, 18, 16, 30), (3, 32, 14, 32),
                (1, 18, 1, 30), (1, 2, 1, 14), (3, 16, 14, 16)
            ]
            context.translateBy(x: 0, y: size.height / 2 - 16)
            var x: CGFloat = text.first == "-" ? 0 : pitch
            for ch in text {
                if ch == "." {
                    context.fill(Path(ellipseIn: CGRect(x: x - 6, y: 30, width: 4, height: 4)), with: .color(color))
                    continue
                }
                let mask = Self.masks[ch, default: 0]
                for (i, line) in segments.enumerated() where mask & (1 << i) != 0 {
                    var path = Path()
                    path.move(to: CGPoint(x: x + CGFloat(line.0), y: CGFloat(line.1)))
                    path.addLine(to: CGPoint(x: x + CGFloat(line.2), y: CGFloat(line.3)))
                    context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                }
                x += pitch
            }
        }
        .shadow(color: .red.opacity(0.65), radius: 3)
        .accessibilityElement()
        .accessibilityLabel(text)
        .accessibilityIdentifier("keypad.display")
    }
}
