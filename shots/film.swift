// film.swift <folder of NNNN.bmp> <out.mp4> <bitrate>: frames at their files' times, H.264 at a steady 30 (film.sh runs it).
import AVFoundation
import AppKit
let a = CommandLine.arguments
let dir = a[1], out = URL(fileURLWithPath: a[2]), rate = Int(a[3])!
let fm = FileManager.default
let fs: [(String, Double)] = try fm.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".bmp") }.sorted().map {
    var s = stat(); stat(dir + "/" + $0, &s)
    return ($0, Double(s.st_mtimespec.tv_sec) + Double(s.st_mtimespec.tv_nsec) / 1e9)
}
let t0 = fs[0].1
let start = fs[0].1, end = fs.last!.1
func load(_ n: String) -> CGImage { NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: dir + "/" + n)))!.cgImage! }
let first = load(fs[0].0), w = first.width, h = first.height
try? fm.removeItem(at: out)
let wr = try AVAssetWriter(outputURL: out, fileType: .mp4)
wr.shouldOptimizeForNetworkUse = true
let inp = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: rate, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 60]])
let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: inp, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
wr.add(inp); wr.startWriting(); wr.startSession(atSourceTime: .zero)
let n = Int((end - start) * 30)
var k = 0, held = -1, img = first
for i in 0...n {
    while k + 1 < fs.count && fs[k + 1].1 - start <= Double(i) / 30 + 0.008 { k += 1 }
    autoreleasepool {
        if held != k { img = load(fs[k].0); held = k }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
        CVPixelBufferLockBaseAddress(pb!, [])
        let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: w, height: h, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: img.colorSpace!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        CVPixelBufferUnlockBaseAddress(pb!, [])
        while !inp.isReadyForMoreMediaData { usleep(1000) }
        ad.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 30))
    }
}
inp.markAsFinished()
let s = DispatchSemaphore(value: 0); wr.finishWriting { s.signal() }; s.wait()
print(wr.status.rawValue, wr.error as Any, "\(n + 1) frames, \(fs.count) taken, \(end - start) s, \(w)x\(h)")
