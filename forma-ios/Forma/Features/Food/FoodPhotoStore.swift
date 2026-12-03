import ImageIO
import UIKit

/// Mahlzeit-Fotos: nur im App-Container, nie hochgeladen. Der Eintrag merkt sich nur den Dateinamen.
enum FoodPhotoStore {
    static let folder = "FoodPhotos"
    /// Längste Kante in Pixeln; reicht für Karten und hält die Dateien klein.
    static let maxEdge: CGFloat = 1_200

    static func folderURL(create: Bool = true) -> URL? {
        guard let support = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                         appropriateFor: nil, create: create) else { return nil }
        let url = support.appendingPathComponent(folder, isDirectory: true)
        if create { try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
        return url
    }

    /// Speichert verkleinert als JPEG und gibt den Dateinamen zurück; `nil`, wenn das Schreiben scheitert.
    static func save(_ image: UIImage, in directory: URL? = folderURL()) -> String? {
        guard let directory, let data = scaled(image).jpegData(compressionQuality: 0.72) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do {
            try data.write(to: directory.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func load(_ file: String?, in directory: URL? = folderURL(create: false)) -> UIImage? {
        guard let file, let directory else { return nil }
        return UIImage(contentsOfFile: directory.appendingPathComponent(file).path)
    }

    /// Zwischenspeicher für Vorschaubilder; iOS leert ihn bei Speicherdruck selbst.
    nonisolated(unsafe) private static let thumbnails = NSCache<NSString, UIImage>()

    /// Vorschaubild mit längster Kante `maxPixel`: dekodiert nur diese Größe statt der ganzen Datei.
    static func thumbnail(_ file: String?, maxPixel: CGFloat = 900,
                          in directory: URL? = folderURL(create: false)) -> UIImage? {
        guard let file, let directory else { return nil }
        let key = "\(file)#\(Int(maxPixel))" as NSString
        if let cached = thumbnails.object(forKey: key) { return cached }
        let url = directory.appendingPathComponent(file)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel)
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = UIImage(cgImage: cgImage)
        thumbnails.setObject(image, forKey: key)
        return image
    }

    static func delete(_ file: String?, in directory: URL? = folderURL(create: false)) {
        guard let file, let directory else { return }
        thumbnails.removeObject(forKey: "\(file)#900" as NSString)
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(file))
    }

    private static func scaled(_ image: UIImage) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxEdge else { return image }
        let factor = maxEdge / longest
        let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }
}
