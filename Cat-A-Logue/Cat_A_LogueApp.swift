//
//  Cat_A_LogueApp.swift
//  Cat-A-Logue
//
//  Created by Ekaterina Roberts on 26/04/2026.
//

import SwiftUI
import SwiftData

@main
struct Cat_A_LogueApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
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
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
