import SwiftUI
import PhotosUI

struct ContentView: View {
    @StateObject private var library = LibraryViewModel()

    var body: some View {
        NavigationStack {
            LibraryView()
                .environmentObject(library)
                .navigationTitle("Your library")
        }
    }
}

#Preview {
    ContentView()
}
