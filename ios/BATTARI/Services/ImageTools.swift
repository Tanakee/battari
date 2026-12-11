import UIKit

/// アイコン画像の加工（正方形に切り抜き・縮小・JPEG化、頭文字アイコンの生成）
enum ImageTools {
    /// 正方形に切り抜いて size×size に縮小し、maxBytes 以内のJPEGにする
    static func iconJPEG(from image: UIImage, size: Int = Limits.iconSize, maxBytes: Int = Limits.iconMaxBytes) -> Data? {
        let square = squareResized(image, side: CGFloat(size))
        var quality: CGFloat = 0.85
        while quality > 0.1 {
            if let data = square.jpegData(compressionQuality: quality), data.count <= maxBytes { return data }
            quality -= 0.1
        }
        return square.jpegData(compressionQuality: 0.1)
    }

    static func squareResized(_ image: UIImage, side: CGFloat) -> UIImage {
        let w = image.size.width, h = image.size.height
        let scale = side / min(w, h)
        let drawSize = CGSize(width: w * scale, height: h * scale)
        let origin = CGPoint(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    /// 表示名の頭文字から作るアイコン（画像を選ばずに保存した場合）
    static func initialIcon(for name: String, size: Int = Limits.iconSize) -> Data {
        let side = CGFloat(size)
        let initial = name.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? "?"
        let color = Palette.color(for: name)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            color.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            // 画数の多い漢字でもつぶれないよう、ロゴ用の極太ではなく本文の一番太い書体で描く
            let font = UIFont(name: AppFont.body(.heavy), size: side * 0.48) ?? .systemFont(ofSize: side * 0.46, weight: .heavy)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
            let text = initial as NSString
            let textSize = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: (side - textSize.width) / 2, y: (side - textSize.height) / 2), withAttributes: attrs)
        }
        return image.jpegData(compressionQuality: 0.85) ?? Data()
    }

    /// 交換確認（G6）で先に見せる小さいアイコン
    static func thumbnail(_ jpeg: Data, side: Int = 96) -> Data {
        guard let image = UIImage(data: jpeg) else { return jpeg }
        return squareResized(image, side: CGFloat(side)).jpegData(compressionQuality: 0.7) ?? jpeg
    }
}

enum Palette {
    /// ステッカーらしい、はっきりした原色（グラデーションにはしない）
    private static let colors: [UInt32] = [
        0xFF4A1C, 0xFFB800, 0x1F5BFF, 0x18A957, 0xFF5FA2, 0x00A8BD,
        0x7A3CFF, 0xFF8A00, 0x151515, 0xE8322B, 0x0F7B5F, 0xD93A8C,
    ]

    /// 名前から決まる色（同じ名前なら同じ色）
    static func color(for key: String) -> UIColor {
        UIColor(hex: colors[Int(stableHash(key) % UInt64(colors.count))])
    }

    /// 実行ごとに変わらないハッシュ（FNV-1a）
    static func stableHash(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for byte in s.utf8 {
            h ^= UInt64(byte)
            h = h &* 0x100000001b3
        }
        return h
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
