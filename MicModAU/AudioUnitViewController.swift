import UIKit
import SwiftUI
import AudioToolbox

public class AudioUnitViewController: UIViewController, AUAudioUnitFactory {
    var audioUnit: MicModAudioUnit?

    public func createAudioUnit(with componentDescription: AudioComponentDescription) throws -> AUAudioUnit {
        let au = try MicModAudioUnit(componentDescription: componentDescription)
        self.audioUnit = au
        return au
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.05, alpha: 1)
        // Embed SwiftUI console
        let root = ConsoleView(audioUnit: audioUnit)
        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
    }
}
