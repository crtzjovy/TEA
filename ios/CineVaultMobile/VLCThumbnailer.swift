import Foundation
import UIKit
import MobileVLCKit

/// Makes a poster picture from an MKV / AVI file using the VLC engine (Apple's tools cannot read these).
final class VLCThumbnailer: NSObject, VLCMediaThumbnailerDelegate {
    private var continuation: CheckedContinuation<CGImage?, Never>?
    private var thumbnailer: VLCMediaThumbnailer?

    func make(url: URL) async -> CGImage? {
        await withCheckedContinuation { (c: CheckedContinuation<CGImage?, Never>) in
            continuation = c
            let media = VLCMedia(url: url)
            let t = VLCMediaThumbnailer(media: media, andDelegate: self)
            t.thumbnailWidth = 480
            t.thumbnailHeight = 270
            t.snapshotPosition = 0.15
            thumbnailer = t
            t.fetchThumbnail()
            DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in self?.finish(nil) }
        }
    }

    private func finish(_ image: CGImage?) {
        guard let c = continuation else { return }
        continuation = nil
        c.resume(returning: image)
    }

    func mediaThumbnailerDidTimeOut(_ mediaThumbnailer: VLCMediaThumbnailer!) {
        finish(nil)
    }

    func mediaThumbnailer(_ mediaThumbnailer: VLCMediaThumbnailer!, didFinishThumbnail thumbnail: CGImage!) {
        finish(thumbnail)
    }
}
