import SwiftUI

struct MicSilhouetteView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Body
                Path { p in
                    let w = geo.size.width, h = geo.size.height
                    let cx = w / 2
                    // Capsule grille
                    let grilleW = w * 0.28
                    let grilleH = h * 0.42
                    let grilleY = h * 0.08
                    p.addRoundedRect(in: CGRect(x: cx - grilleW/2, y: grilleY,
                                                width: grilleW, height: grilleH),
                                     cornerSize: CGSize(width: grilleW/2, height: grilleW/2))
                    // Body
                    let bodyW = w * 0.36
                    let bodyH = h * 0.55
                    let bodyY = grilleY + grilleH
                    p.addRoundedRect(in: CGRect(x: cx - bodyW/2, y: bodyY,
                                                width: bodyW, height: bodyH),
                                     cornerSize: CGSize(width: 4, height: 4))
                }
                .stroke(Color.cyan.opacity(0.85), lineWidth: 1.2)
            }
        }
    }
}
