import SwiftUI

/// Searchable popup for node creation via fuzzy matching.
struct FuzzyFinderPopup: View {
    @Binding var isPresented: Bool
    let items: [String]
    let onSelect: (String) -> Void

    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @FocusState private var isFocused: Bool

    private var filteredItems: [String] {
        PhographBridge.search(query, in: items)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search nodes...", text: $query)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
            }
            .padding(10)
            .background(Color(white: 0.2))

            Divider()

            // Results list
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(filteredItems.enumerated()), id: \.offset) { index, item in
                        HStack {
                            Text(item)
                                .font(.system(.body, design: .monospaced))
                                .foregroundColor(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(index == selectedIndex ? Color.blue.opacity(0.3) : Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelect(item)
                            isPresented = false
                        }
                    }
                }
            }
            .frame(maxHeight: 300)
        }
        .frame(width: 350)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(red: 0.15, green: 0.15, blue: 0.18))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(white: 0.3), lineWidth: 1)
        )
        .shadow(radius: 20)
        .onAppear {
            isFocused = true
            selectedIndex = 0
        }
        .onChange(of: query) { _ in
            selectedIndex = 0
        }
    }
}
