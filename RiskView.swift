import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

// =====================================
// MARK: - Risk Tab
// =====================================
struct RiskView: View {
    @ObservedObject var vm: ParlayViewModel

    private let columns: [GridItem] = [
        GridItem(.fixed(90)),
        GridItem(.flexible(minimum: 120))
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Total Parlays: \(vm.riskRows.count)")
                        .font(.system(size: 14, weight: .bold))
                        .padding(.vertical, 6).padding(.horizontal, 10)
                        .background(Color.secondary.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    Spacer()
                }

                if vm.riskRows.isEmpty {
                    Text("No rankings yet. Go to **Parlays** tab and generate.")
                        .font(.system(size: 11)).foregroundStyle(.secondary).padding(.top, 8)
                } else {
                    LazyVGrid(columns: columns, spacing: 10) {
                        Group {
                            Text("Risk %").font(.system(size: 11, weight: .bold))
                            Text("Combination").font(.system(size: 11, weight: .bold))
                        }
                        .padding(.vertical, 6)

                        ForEach(vm.riskRows) { r in
                            Text(r.riskPct).font(.system(size: 11))
                            Text(r.parlay).font(.system(size: 11))
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .font(.system(size: 11, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack {
                        Button {
                            #if os(iOS)
                            UIPasteboard.general.string = vm.rankedCSVText
                            #elseif os(macOS)
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(vm.rankedCSVText, forType: .string)
                            #endif
                        } label: { Label("Copy CSV", systemImage: "doc.on.doc") }
                        .font(.system(size: 11))
                        .buttonStyle(.bordered)
                        Spacer()
                    }
                }
            }
            .padding()
        }
    }
}
