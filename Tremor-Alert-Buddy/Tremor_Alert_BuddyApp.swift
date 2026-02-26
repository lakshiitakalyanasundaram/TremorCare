//
//  Tremor_Alert_BuddyApp.swift
//  Tremor-Alert-Buddy
//
//  Created by lakshiita kalyanasundaram on 2/26/26.
//

import SwiftUI
import CoreData

@main
struct Tremor_Alert_BuddyApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
