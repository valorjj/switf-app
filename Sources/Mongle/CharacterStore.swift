import AppKit
import CoreImage
import MongleCore
import Vision

struct LoadedCharacter {
    let id: String
    let rig: Rig
    let images: [NSImage]
}

/// 기본 캐릭터와 사용자가 불러온 캐릭터. 불러온 것은 이 Mac에만 저장된다.
enum CharacterStore {
    static let defaultID = "bori-sitting"
    /// 퇴근시간에 따라 앉은 자세와 엎드린 자세를 오가는 항목
    static let autoID = "auto"
    static let walkingID = "bori-walking"
    static func id(for pose: Pose) -> String {
        switch pose {
        case .sitting: "bori-sitting"
        case .lying: "bori-lying"
        case .sleeping: "bori-sleeping"
        }
    }
    static func choices() -> [(id: String, name: String, removable: Bool)] { [(autoID, "보리 (자동)", false)] + list().filter { $0.id != walkingID } }
    private static let builtIn = Theme.resources.appendingPathComponent("Characters")
    private static let imported = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Mongle/Characters")

    static func list() -> [(id: String, name: String, removable: Bool)] {
        [(builtIn, false), (imported, true)].flatMap { root, removable in
            let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            return dirs.compactMap { d in
                (try? Rig.load(from: d)).map { (d.lastPathComponent, $0.name, removable) }
            }.sorted { $0.1 < $1.1 }
        }
    }

    static func load(_ id: String) -> LoadedCharacter? {
        for root in [builtIn, imported] {
            let dir = root.appendingPathComponent(id)
            guard let rig = try? Rig.load(from: dir) else { continue }
            let images = rig.parts.compactMap { NSImage(contentsOf: dir.appendingPathComponent($0.image)) }
            if images.count == rig.parts.count { return LoadedCharacter(id: id, rig: rig, images: images) }
        }
        return nil
    }

    static func importItem(_ url: URL) throws -> String {
        let fm = FileManager.default
        let id = UUID().uuidString
        let dir = imported.appendingPathComponent(id)
        var isDir: ObjCBool = false
        fm.fileExists(atPath: url.path, isDirectory: &isDir)
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            if isDir.boolValue {
                let rig = try Rig.load(from: url)
                for name in Set(rig.parts.map(\.image)) {
                    let src = url.appendingPathComponent(name)
                    guard NSImage(contentsOf: src) != nil else { throw RigError.badPart(name) }
                    try fm.copyItem(at: src, to: dir.appendingPathComponent(name))
                }
                try fm.copyItem(at: url.appendingPathComponent("rig.json"), to: dir.appendingPathComponent("rig.json"))
            } else {
                guard let image = NSImage(contentsOf: url),
                      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
                else { throw RigError.badPart(url.lastPathComponent) }
                let result = hasTransparency(cg) ? cg : (removeBackground(cg) ?? cg)
                guard let png = NSBitmapImageRep(cgImage: result).representation(using: .png, properties: [:])
                else { throw RigError.badPart(url.lastPathComponent) }
                try png.write(to: dir.appendingPathComponent("image.png"))
                let rig = Rig(name: url.deletingPathExtension().lastPathComponent, parts: [Part(image: "image.png")])
                try JSONEncoder().encode(rig).write(to: dir.appendingPathComponent("rig.json"))
            }
        } catch {
            try? fm.removeItem(at: dir) // 방금 만든 폴더만 정리
            throw error
        }
        return id
    }

    static func remove(_ id: String) {
        guard UUID(uuidString: id) != nil else { return }
        try? FileManager.default.trashItem(at: imported.appendingPathComponent(id), resultingItemURL: nil)
    }

    private static func hasTransparency(_ image: CGImage) -> Bool {
        guard let c = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        c.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        guard let p = c.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        return (0..<1024).contains { p[$0 * 4 + 3] < 200 }
    }

    private static func removeBackground(_ image: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try? handler.perform([request])
        guard let r = request.results?.first, !r.allInstances.isEmpty,
              let buffer = try? r.generateMaskedImage(ofInstances: r.allInstances, from: handler, croppedToInstancesExtent: true)
        else { return nil }
        let ci = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(ci, from: ci.extent)
    }
}
