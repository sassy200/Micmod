import SwiftUI
import AudioToolbox

struct EQGraphView: View {
    weak var audioUnit: MicModAudioUnit?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(white: 0.08)
                // Grid
                Path { p in
                    let w = geo.size.width, h = geo.size.height
                    let freqs: [Double] = [20, 50, 100, 250, 500, 1000, 2000, 5000, 10000, 20000]
                    for f in freqs {
                        let x = xPos(freq: f, width: w)
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: h))
                    }
                    let dbs: [Double] = [-12, -6, 0, 6, 12]
                    for d in dbs {
                        let y = yPos(db: d, height: h)
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: w, y: y))
                    }
                }.stroke(Color(white: 0.18), lineWidth: 0.5)

                // Response curve (approximated vector, drawn once per parameter change)
                curvePath(in: geo.size)
                    .stroke(LinearGradient(colors: [.cyan, .white],
                                           startPoint: .leading, endPoint: .trailing),
                            lineWidth: 1.5)
            }
            .overlay(
                HStack {
                    Text("20").font(.system(size: 7)).foregroundColor(.gray)
                    Spacer()
                    Text("100").font(.system(size: 7)).foregroundColor(.gray)
                    Spacer()
                    Text("1k").font(.system(size: 7)).foregroundColor(.gray)
                    Spacer()
                    Text("10k").font(.system(size: 7)).foregroundColor(.gray)
                    Spacer()
                    Text("20k").font(.system(size: 7)).foregroundColor(.gray)
                }.padding(.horizontal, 4).padding(.bottom, 2),
                alignment: .bottom
            )
        }
    }

    private func xPos(freq: Double, width: CGFloat) -> CGFloat {
        let lf = log10(freq)
        return CGFloat((lf - log10(20)) / (log10(20000) - log10(20))) * width
    }
    private func yPos(db: Double, height: CGFloat) -> CGFloat {
        return CGFloat((12 - db) / 24.0) * height
    }

    /// Approximates the composite EQ curve for the selected source+model mics.
    private func curvePath(in size: CGSize) -> Path {
        Path { p in
            let freqs = stride(from: 20.0, through: 20000.0, by: 40.0).map { $0 }
            var first = true
            for f in freqs {
                let db = estimateResponseDb(freq: f)
                let x = xPos(freq: f, width: size.width)
                let y = yPos(db: db, height: size.height)
                if first { p.move(to: CGPoint(x: x, y: y)); first = false }
                else { p.addLine(to: CGPoint(x: x, y: y)) }
            }
        }
    }

    private func estimateResponseDb(freq: Double) -> Double {
        // Read current source/model IDs and compute approximated response
        guard let tree = audioUnit?.parameterTree else { return 0 }
        let srcId = Int(tree.parameter(withAddress: ParamAddress.sourceMic.rawValue)?.value ?? 0)
        let mdlId = Int(tree.parameter(withAddress: ParamAddress.modeledMic.rawValue)?.value ?? 0)
        let srcBands = micBands(srcId, invert: true)
        let mdlBands = micBands(mdlId, invert: false)
        var db: Double = 0
        for b in srcBands + mdlBands {
            let f0 = log10(freq / b.freq)
            let q = Double(b.q)
            let g = Double(b.gainDb)
            db += g * exp(-(f0 * f0) * q * q * 4.0)
        }
        return max(-15, min(15, db))
    }
    private func micBands(_ id: Int, invert: Bool) -> [(freq: Double, q: Float, gainDb: Float)] {
        // Mirror from C++ table for display only
        let table: [Int: [(Double, Float, Float)]] = [
            1: [(3500,1.4,-2.8),(4800,1.4,-2.2),(140,0.8,2.6)],
            20: [(2500,0.9,1.4),(200,0.7,1.6),(10000,0.8,-1.2)],
            23: [(9000,1.0,3.0),(14000,0.9,2.0),(300,0.7,0.8)],
            24: [(4000,0.8,1.5),(10000,1.0,1.8),(200,0.7,1.4)],
            26: [(3500,0.9,1.2),(12000,1.0,1.8),(200,0.7,-0.8)],
            30: [(5500,0.9,3.0),(180,1.0,-2.0)],
            34: [(8000,0.7,-3.0),(220,0.6,2.0)],
            // ... etc
        ]
        let rows = table[id] ?? []
        return rows.map { (freq: $0.0, q: $0.1, gainDb: invert ? -$0.2 : $0.2) }
    }
}
