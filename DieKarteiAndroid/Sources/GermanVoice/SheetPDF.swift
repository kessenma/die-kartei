#if !SKIP_BRIDGE
import Foundation
#if SKIP
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
#endif

/// A PDF drawn page by page on Android's `PdfDocument` (transpiled Kotlin): filled and stroked
/// rectangles, lines and single lines of text, in points from the page's top-left corner. The
/// Schreibblatt's printed sheet is drawn through this by the shared `SchreibblattPrint`; on other
/// platforms every call does nothing and `finish()` returns nil.
public final class SheetPDF {
    let width: Int
    let height: Int
    var pages = 0
    #if SKIP
    let document = PdfDocument()
    var page: PdfDocument.Page? = nil
    let paint = Paint()
    #endif

    public init(width: Double, height: Double) {
        self.width = Int(width.rounded())
        self.height = Int(height.rounded())
        #if SKIP
        paint.setAntiAlias(true)
        paint.setTypeface(Typeface.SANS_SERIF)
        #endif
    }

    public func beginPage() {
        #if SKIP
        endPage()
        pages += 1
        let info = PdfDocument.PageInfo.Builder(width, height, pages).create()
        page = document.startPage(info)
        #endif
    }

    public func endPage() {
        #if SKIP
        if let open = page {
            document.finishPage(open)
            page = nil
        }
        #endif
    }

    public func fill(x: Double, y: Double, width w: Double, height h: Double, red: Int, green: Int, blue: Int) {
        #if SKIP
        guard let canvas = page?.getCanvas() else { return }
        paint.setStyle(Paint.Style.FILL)
        paint.setColor(Color.rgb(red, green, blue))
        canvas.drawRect(Float(x), Float(y), Float(x + w), Float(y + h), paint)
        #endif
    }

    public func line(x1: Double, y1: Double, x2: Double, y2: Double, lineWidth: Double, red: Int, green: Int, blue: Int) {
        #if SKIP
        guard let canvas = page?.getCanvas() else { return }
        paint.setStyle(Paint.Style.STROKE)
        paint.setStrokeWidth(Float(lineWidth))
        paint.setColor(Color.rgb(red, green, blue))
        canvas.drawLine(Float(x1), Float(y1), Float(x2), Float(y2), paint)
        #endif
    }

    public func box(x: Double, y: Double, width w: Double, height h: Double, lineWidth: Double, red: Int, green: Int, blue: Int) {
        #if SKIP
        guard let canvas = page?.getCanvas() else { return }
        paint.setStyle(Paint.Style.STROKE)
        paint.setStrokeWidth(Float(lineWidth))
        paint.setColor(Color.rgb(red, green, blue))
        canvas.drawRect(Float(x), Float(y), Float(x + w), Float(y + h), paint)
        #endif
    }

    /// One line of text with its baseline at `y`, starting at `x`.
    public func text(_ string: String, x: Double, y: Double, size: Double, red: Int, green: Int, blue: Int) {
        #if SKIP
        guard let canvas = page?.getCanvas() else { return }
        paint.setStyle(Paint.Style.FILL)
        paint.setTextSize(Float(size))
        paint.setColor(Color.rgb(red, green, blue))
        canvas.drawText(string, Float(x), Float(y), paint)
        #endif
    }

    /// How wide `string` is at `size` points.
    public func measure(_ string: String, size: Double) -> Double {
        #if SKIP
        paint.setTextSize(Float(size))
        return Double(paint.measureText(string))
        #else
        return Double(string.count) * size * 0.5
        #endif
    }

    /// The finished document's bytes; the document is closed after.
    public func finish() -> Data? {
        #if SKIP
        endPage()
        do {
            let out = java.io.ByteArrayOutputStream()
            document.writeTo(out)
            document.close()
            return Data(platformValue: out.toByteArray())
        } catch {
            document.close()
            return nil
        }
        #else
        return nil
        #endif
    }
}
#endif
