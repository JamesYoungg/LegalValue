import SwiftUI
import SwiftData

@main
struct LegalValueApp: App {
    var sharedModelContainer: ModelContainer = {
        // [修改] 添加 AttachmentFolder.self
        let schema = Schema([
            LegalCase.self,
            FlowItem.self,
            FlowTag.self,
            CaseAttachment.self,
            Hearing.self,
            AttachmentFolder.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            AuthenticationView()
        }
        .modelContainer(sharedModelContainer)
    }
}
