import Foundation
import Compression

enum ZipArchiveError: Error {
    case invalid
    case unsupported
}

struct ZipEntry {
    let name: String
    let data: Data
}

enum ZipArchive {
    static func entries(in data: Data) throws -> [ZipEntry] {
        guard let eocd = findEOCD(in: data) else { throw ZipArchiveError.invalid }
        let entryCount = Int(readUInt16(data, eocd + 10))
        var offset = Int(readUInt32(data, eocd + 16))
        var result: [ZipEntry] = []

        for _ in 0..<entryCount {
            guard offset + 46 <= data.count, readUInt32(data, offset) == 0x02014b50 else {
                throw ZipArchiveError.invalid
            }
            let method = readUInt16(data, offset + 10)
            let compressedSize = Int(readUInt32(data, offset + 20))
            let uncompressedSize = Int(readUInt32(data, offset + 24))
            let nameLength = Int(readUInt16(data, offset + 28))
            let extraLength = Int(readUInt16(data, offset + 30))
            let commentLength = Int(readUInt16(data, offset + 32))
            let localOffset = Int(readUInt32(data, offset + 42))
            let nameStart = offset + 46
            let nameEnd = nameStart + nameLength
            guard nameEnd <= data.count else { throw ZipArchiveError.invalid }
            let name = String(data: data.subdata(in: nameStart..<nameEnd), encoding: .utf8)
                ?? String(data: data.subdata(in: nameStart..<nameEnd), encoding: .isoLatin1)
                ?? ""
            offset = nameEnd + extraLength + commentLength

            if name.hasSuffix("/") { continue }
            let payload = try extract(
                data: data,
                localOffset: localOffset,
                method: method,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize
            )
            result.append(ZipEntry(name: name, data: payload))
        }
        return result
    }

    static func storedArchive(files: [(name: String, data: Data)]) -> Data {
        var local = Data()
        var central = Data()
        var offsets: [Int] = []

        for file in files {
            offsets.append(local.count)
            let nameData = Data(file.name.utf8)
            local.append(uint32: 0x04034b50)
            local.append(uint16: 20)
            local.append(uint16: 0)
            local.append(uint16: 0)
            local.append(uint16: 0)
            local.append(uint16: 0)
            local.append(uint32: 0)
            local.append(uint32: UInt32(file.data.count))
            local.append(uint32: UInt32(file.data.count))
            local.append(uint16: UInt16(nameData.count))
            local.append(uint16: 0)
            local.append(nameData)
            local.append(file.data)
        }

        let centralStart = local.count
        for (index, file) in files.enumerated() {
            let nameData = Data(file.name.utf8)
            central.append(uint32: 0x02014b50)
            central.append(uint16: 20)
            central.append(uint16: 20)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint32: 0)
            central.append(uint32: UInt32(file.data.count))
            central.append(uint32: UInt32(file.data.count))
            central.append(uint16: UInt16(nameData.count))
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint16: 0)
            central.append(uint32: 0)
            central.append(uint32: UInt32(offsets[index]))
            central.append(nameData)
        }

        var eocd = Data()
        eocd.append(uint32: 0x06054b50)
        eocd.append(uint16: 0)
        eocd.append(uint16: 0)
        eocd.append(uint16: UInt16(files.count))
        eocd.append(uint16: UInt16(files.count))
        eocd.append(uint32: UInt32(central.count))
        eocd.append(uint32: UInt32(centralStart))
        eocd.append(uint16: 0)

        var archive = Data()
        archive.append(local)
        archive.append(central)
        archive.append(eocd)
        return archive
    }

    private static func extract(
        data: Data,
        localOffset: Int,
        method: UInt16,
        compressedSize: Int,
        uncompressedSize: Int
    ) throws -> Data {
        guard localOffset + 30 <= data.count, readUInt32(data, localOffset) == 0x04034b50 else {
            throw ZipArchiveError.invalid
        }
        let nameLength = Int(readUInt16(data, localOffset + 26))
        let extraLength = Int(readUInt16(data, localOffset + 28))
        let dataStart = localOffset + 30 + nameLength + extraLength
        let dataEnd = dataStart + compressedSize
        guard dataEnd <= data.count else { throw ZipArchiveError.invalid }
        let compressed = data.subdata(in: dataStart..<dataEnd)
        switch method {
        case 0:
            return compressed
        case 8:
            return try inflate(compressed, expectedSize: uncompressedSize)
        default:
            throw ZipArchiveError.unsupported
        }
    }

    private static func inflate(_ data: Data, expectedSize: Int) throws -> Data {
        let destinationSize = max(expectedSize, 1)
        var destination = Data(count: destinationSize)
        let decoded = destination.withUnsafeMutableBytes { destPtr -> Int in
            data.withUnsafeBytes { srcPtr -> Int in
                guard let dest = destPtr.bindMemory(to: UInt8.self).baseAddress,
                      let src = srcPtr.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(dest, destinationSize, src, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard decoded > 0 else { throw ZipArchiveError.invalid }
        destination.count = decoded
        return destination
    }

    private static func findEOCD(in data: Data) -> Int? {
        let minEOCD = 22
        guard data.count >= minEOCD else { return nil }
        let start = max(0, data.count - 22 - 65535)
        var index = data.count - minEOCD
        while index >= start {
            if readUInt32(data, index) == 0x06054b50 {
                return index
            }
            index -= 1
        }
        return nil
    }

    private static func readUInt16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | UInt16(data[offset + 1]) << 8
    }

    private static func readUInt32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | UInt32(data[offset + 1]) << 8
            | UInt32(data[offset + 2]) << 16
            | UInt32(data[offset + 3]) << 24
    }
}

private extension Data {
    mutating func append(uint16 value: UInt16) {
        var next = value.littleEndian
        Swift.withUnsafeBytes(of: &next) { append(contentsOf: $0) }
    }

    mutating func append(uint32 value: UInt32) {
        var next = value.littleEndian
        Swift.withUnsafeBytes(of: &next) { append(contentsOf: $0) }
    }
}
