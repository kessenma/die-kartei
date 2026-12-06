import SwiftUI
@testable import DieKarteiCore

// Android's stand-in for iOS's SchreibblattJubelScene.swift (RealityKit), used by the shared
// finish screen (SchreibblattCelebration.swift).

/// iOS's finish scene is die Figur cheering in 3D (RealityKit); here it is the scene's own still,
/// as iOS shows it with Reduce Motion: the figure and the trophy on a light disc.
struct SchreibblattJubelScene: View {
    static let asset = "verb3d-freuen_ueber"
    var restartToken: Int = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(white: 0.96))
                .frame(width: 260, height: 260)
            if let image = SceneStills.image(named: "\(Self.asset)-neutral-dim") {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 300, height: 300)
            }
        }
    }
}
