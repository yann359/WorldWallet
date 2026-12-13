import Foundation

/// A small Office Open XML workbook. Inline strings never become formulas. Exact decimals
/// beyond Excel's 15 significant digits are kept as text instead of silently rounding them.
enum Spreadsheet {
    static func book(headers: [String], count: Int, row: (Int) -> [String]) throws -> Data {
        guard count <= 1_048_575 else { throw StatementError.spreadsheetLimit }
        let sheet = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
        let types = "http://schemas.openxmlformats.org/package/2006/content-types"
        let rels = "http://schemas.openxmlformats.org/package/2006/relationships"
        let office = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        let mime = "application/vnd.openxmlformats-officedocument.spreadsheetml"
        let manifest = """
        <Types xmlns="\(types)"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/xl/workbook.xml" ContentType="\(mime).sheet.main+xml"/>
        <Override PartName="/xl/worksheets/sheet1.xml" ContentType="\(mime).worksheet+xml"/></Types>
        """
        let root = """
        <Relationships xmlns="\(rels)"><Relationship Id="rId1" Type="\(office)/officeDocument" Target="xl/workbook.xml"/></Relationships>
        """
        let book = """
        <workbook xmlns="\(sheet)" xmlns:r="\(office)"><sheets><sheet name="World Wallet" sheetId="1" r:id="rId1"/></sheets></workbook>
        """
        let relationship = """
        <Relationships xmlns="\(rels)"><Relationship Id="rId1" Type="\(office)/worksheet" Target="worksheets/sheet1.xml"/></Relationships>
        """
        var xml = Data("""
        <worksheet xmlns="\(sheet)"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>
        <cols><col min="1" max="1" width="30" customWidth="1"/><col min="2" max="22" width="21" customWidth="1"/></cols><sheetData>
        """.utf8)
        let numeric: Set<Int> = [3,7,9,10,14,15,18]
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        guard headers.count <= letters.count else { throw StatementError.spreadsheetLimit }
        for n in 0...count {
            try Task.checkCancellation()
            let fields = n == 0 ? headers : row(n - 1)
            guard fields.count == headers.count else { throw StatementError.unavailable }
            var line = "<row r=\"\(n + 1)\">"
            for (i, text) in fields.enumerated() where !text.isEmpty {
                guard text.utf16.count <= 32_767 else { throw StatementError.spreadsheetLimit }
                let cell = "\(letters[i])\(n + 1)"
                if n != 0 && numeric.contains(i) && text.filter(\.isNumber).count <= 15 &&
                    text.allSatisfy({ $0.isNumber || $0 == "." || $0 == "-" }) {
                    line += "<c r=\"\(cell)\"><v>\(text)</v></c>"
                } else {
                    line += "<c r=\"\(cell)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">\(escape(text))</t></is></c>"
                }
            }
            xml.append(contentsOf: (line + "</row>").utf8)
        }
        xml.append(contentsOf: "</sheetData><autoFilter ref=\"A1:\(letters[headers.count - 1])\(count + 1)\"/></worksheet>".utf8)
        return try archive([("[Content_Types].xml", Data(manifest.utf8)), ("_rels/.rels", Data(root.utf8)),
                            ("xl/workbook.xml", Data(book.utf8)), ("xl/_rels/workbook.xml.rels", Data(relationship.utf8)),
                            ("xl/worksheets/sheet1.xml", xml)])
    }

    private static func escape(_ text: String) -> String {
        var result = ""
        for u in text.unicodeScalars {
            switch u.value {
            case 38: result += "&amp;"
            case 60: result += "&lt;"
            case 62: result += "&gt;"
            case 13: result += "&#13;"
            case 9, 10, 32...0xd7ff, 0xe000...0xfffd, 0x10000...0x10ffff: result.unicodeScalars.append(u)
            default: result += "�"
            }
        }
        return result
    }

    private static let crcTable: [UInt32] = (0..<256).map { i in
        var n = UInt32(i)
        for _ in 0..<8 { n = (n >> 1) ^ (n & 1 == 1 ? 0xedb88320 : 0) }
        return n
    }

    // ZIP method 0. Fixed internal filenames only, never a user-supplied path.
    private static func archive(_ files: [(String, Data)]) throws -> Data {
        var output = Data(), directory = Data()
        for (name, data) in files {
            try Task.checkCancellation()
            guard data.count < Int(UInt32.max) - output.count - 1024 else { throw StatementError.spreadsheetLimit }
            let offset = output.count
            var crc = UInt32.max
            for byte in data { crc = (crc >> 8) ^ crcTable[Int((crc ^ UInt32(byte)) & 255)] }
            var common = Data()
            common.word(20); common.word(0); common.word(0); common.word(0); common.word(33)
            common.dword(Int(~crc)); common.dword(data.count); common.dword(data.count)
            common.word(name.utf8.count); common.word(0)
            output.dword(0x04034b50); output.append(common); output.append(contentsOf: name.utf8); output.append(data)
            directory.dword(0x02014b50); directory.word(20); directory.append(common)
            directory.word(0); directory.word(0); directory.word(0); directory.dword(0); directory.dword(offset)
            directory.append(contentsOf: name.utf8)
        }
        let start = output.count
        output.append(directory)
        output.dword(0x06054b50); output.word(0); output.word(0); output.word(files.count); output.word(files.count)
        output.dword(directory.count); output.dword(start); output.word(0)
        return output
    }
}

private extension Data {
    mutating func word(_ value: Int) {
        append(UInt8(truncatingIfNeeded: value)); append(UInt8(truncatingIfNeeded: value >> 8))
    }
    mutating func dword(_ value: Int) { word(value); word(value >> 16) }
}
