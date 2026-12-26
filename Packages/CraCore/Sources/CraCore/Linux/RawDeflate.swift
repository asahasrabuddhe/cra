#if !canImport(Compression)
import CZlib
import Foundation

/// Raw DEFLATE (what `NSData.compressed(using: .zlib)` writes) on systems without Apple's Compression framework,
/// through zlib. `EaselShareLink` and `SharedBoost` use Compression where it exists and this where it doesn't.
enum RawDeflate {
    /// Inflates `data`, giving up as soon as the output would pass `limit` bytes, so a crafted stream can't expand
    /// without bound. Nil for an empty, corrupt, truncated or over-limit stream. `trailingBytes` is the input left
    /// after the stream's end.
    static func inflate(_ data: Data, limit: Int) -> (output: Data, trailingBytes: Int)? {
        guard !data.isEmpty, limit >= 0 else { return nil }
        var stream = z_stream()
        // -15: raw deflate with no zlib or gzip header.
        guard inflateInit2_(&stream, -15, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { return nil }
        defer { inflateEnd(&stream) }
        let chunkSize = 64 * 1024
        var scratch = [UInt8](repeating: 0, count: chunkSize)
        var output = Data()
        return data.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> (output: Data, trailingBytes: Int)? in
            guard let base = source.bindMemory(to: UInt8.self).baseAddress else { return nil }
            stream.next_in = UnsafeMutablePointer(mutating: base)
            stream.avail_in = UInt32(source.count)
            while true {
                let remaining = limit - output.count
                // One byte past the limit, so a stream of exactly `limit` bytes ends and a longer one is caught.
                let capacity = min(chunkSize, remaining + 1)
                let before = stream.avail_in
                let status: Int32 = scratch.withUnsafeMutableBufferPointer { buffer in
                    stream.next_out = buffer.baseAddress
                    stream.avail_out = UInt32(capacity)
                    return CZlib.inflate(&stream, Z_NO_FLUSH)
                }
                let produced = capacity - Int(stream.avail_out)
                if produced > remaining { return nil }
                if produced > 0 { output.append(scratch, count: produced) }
                switch status {
                case Z_STREAM_END:
                    return (output, Int(stream.avail_in))
                case Z_OK:
                    if produced == 0 && stream.avail_in == before { return nil }
                case Z_BUF_ERROR:
                    // No progress possible: the input ran out before the stream ended.
                    return nil
                default:
                    return nil
                }
            }
        }
    }
}

/// `NSData.compressed(using: .zlib)` and `decompressed(using: .zlib)`, which Foundation on Linux doesn't have: raw
/// DEFLATE through zlib, so a link made on Linux opens on a Mac and the other way round.
extension NSData {
    public enum CompressionAlgorithm { case zlib }
    public struct CompressionFailure: Error {}

    public func compressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        let input = self as Data
        var stream = z_stream()
        guard deflateInit2_(&stream, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -15, 8, Z_DEFAULT_STRATEGY, ZLIB_VERSION,
                            Int32(MemoryLayout<z_stream>.size)) == Z_OK else { throw CompressionFailure() }
        defer { deflateEnd(&stream) }
        var output = [UInt8](repeating: 0, count: Int(deflateBound(&stream, UInt(input.count))) + 16)
        let written: Int? = input.withUnsafeBytes { (source: UnsafeRawBufferPointer) -> Int? in
            stream.next_in = UnsafeMutablePointer(mutating: source.bindMemory(to: UInt8.self).baseAddress)
            stream.avail_in = UInt32(source.count)
            return output.withUnsafeMutableBufferPointer { buffer -> Int? in
                stream.next_out = buffer.baseAddress
                stream.avail_out = UInt32(buffer.count)
                guard deflate(&stream, Z_FINISH) == Z_STREAM_END else { return nil }
                return buffer.count - Int(stream.avail_out)
            }
        }
        guard let written else { throw CompressionFailure() }
        return Data(output.prefix(written)) as NSData
    }

    public func decompressed(using algorithm: CompressionAlgorithm) throws -> NSData {
        guard let inflated = RawDeflate.inflate(self as Data, limit: 1 << 30) else { throw CompressionFailure() }
        return inflated.output as NSData
    }
}
#endif
