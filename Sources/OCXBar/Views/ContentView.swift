import SwiftUI

struct ContentView: View {
    @Bindable var store: AppStore

    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $store.selectedSection) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
            .listStyle(.sidebar)
            .navigationTitle("OCX Bar")
            .frame(minWidth: 180)
        } detail: {
            Group {
                switch store.selectedSection {
                case .overview: OverviewView(store: store)
                case .providers: ProvidersView(store: store)
                case .models: ModelsView(store: store)
                case .activity: ActivityView(store: store)
                case .maintenance: MaintenanceView(store: store)
                }
            }
            .navigationTitle(store.selectedSection.title)
            .toolbar {
                ToolbarItem {
                    Button { Task { await store.refresh() } } label: {
                        Label("새로 고침", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.isBusy || store.installation == nil)
                }
            }
        }
        .task { store.startMonitoring() }
        .overlay(alignment: .bottom) {
            if let notice = store.notice {
                Text(notice)
                    .font(.callout)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .padding()
                    .shadow(radius: 4)
            }
        }
    }
}
