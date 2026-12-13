// APNG (animated PNG) encoder, written from scratch in ArkTS.
//
// The platform ImagePacker can encode a single frame as a lossless, true-color
// PNG, but its multi-frame API only emits 256-color GIF. To keep the full color
// of X's MP4 rendition while staying an "image" (not a video), we encode each
// frame to a PNG ourselves and splice the frames into an APNG container:
//   signature, IHDR, acTL, [fcTL + IDAT] (first frame),
//   [fcTL + fdAT] (remaining frames), IEND.
// No native library is required.
import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { media } from '@kit.MediaKit';
import hilog from '@ohos.hilog';

const DOMAIN: number = 0xFF00;
const TAG: string = 'HarmonyX-APNG';

const SIGNATURE: number[] = [137, 80, 78, 71, 13, 10, 26, 10];
const FRAME_INTERVAL_MS: number = 100;
const MAX_FRAMES: number = 120;
const MIN_FRAMES: number = 2;
const MAX_WIDTH: number = 1080;
const MAX_HEIGHT: number = 1920;
const DEFAULT_DURATION_MS: number = 2800;

interface SourceInfo {
  durationMs: number;
  width: number;
  height: number;
}

class FrameSize {
  width: number = 0;
  height: number = 0;

  constructor(width: number, height: number) {
    this.width = width;
    this.height = height;
  }
}

class ParsedPng {
  ihdr: Uint8Array = new Uint8Array(0);
  idat: Uint8Array[] = [];
}

// ---- CRC32 (PNG uses the standard IEEE polynomial) ----
let crcTableReady: boolean = false;
const CRC_TABLE: number[] = [];

function ensureCrcTable(): void {
  if (crcTableReady) { return; }
  for (let n: number = 0; n < 256; n++) {
    let c: number = n;
    for (let k: number = 0; k < 8; k++) {
      c = (c & 1) !== 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }
    CRC_TABLE.push(c >>> 0);
  }
  crcTableReady = true;
}

function crc32(bytes: Uint8Array): number {
  ensureCrcTable();
  let c: number = 0xFFFFFFFF;
  for (let i: number = 0; i < bytes.length; i++) {
    c = CRC_TABLE[(c ^ bytes[i]) & 0xFF] ^ (c >>> 8);
  }
  return (c ^ 0xFFFFFFFF) >>> 0;
}

// Build a complete PNG chunk: length + type + data + CRC(type+data).
function makeChunk(type: string, data: Uint8Array): Uint8Array {
  const length: number = data.length;
  const out: Uint8Array = new Uint8Array(12 + length);
  const view: DataView = new DataView(out.buffer);
  view.setUint32(0, length);
  for (let i: number = 0; i < 4; i++) { out[4 + i] = type.charCodeAt(i); }
  out.set(data, 8);
  const crcInput: Uint8Array = new Uint8Array(4 + length);
  for (let i: number = 0; i < 4; i++) { crcInput[i] = type.charCodeAt(i); }
  crcInput.set(data, 4);
  view.setUint32(8 + length, crc32(crcInput));
  return out;
}

// Pull IHDR and all IDAT payloads out of a platform-encoded PNG.
function parsePng(png: ArrayBuffer): ParsedPng {
  const view: DataView = new DataView(png);
  const bytes: Uint8Array = new Uint8Array(png);
  const result: ParsedPng = new ParsedPng();
  let offset: number = 8;
  while (offset + 12 <= bytes.length) {
    const length: number = view.getUint32(offset);
    const type: string = String.fromCharCode(bytes[offset + 4], bytes[offset + 5],
      bytes[offset + 6], bytes[offset + 7]);
    const dataStart: number = offset + 8;
    if (length > bytes.length - dataStart - 4) { break; }
    if (type === 'IHDR') {
      result.ihdr = bytes.slice(offset, dataStart + length + 4);
    } else if (type === 'IDAT') {
      result.idat.push(bytes.slice(dataStart, dataStart + length));
    }
    offset = dataStart + length + 4;
    if (type === 'IEND') { break; }
  }
  return result;
}

// fcTL: sequence, width, height, x, y, delayNum, delayDen, dispose, blend.
function makeFcTL(sequence: number, width: number, height: number, delayHundredths: number): Uint8Array {
  const data: Uint8Array = new Uint8Array(26);
  const view: DataView = new DataView(data.buffer);
  view.setUint32(0, sequence);
  view.setUint32(4, width);
  view.setUint32(8, height);
  view.setUint32(12, 0);
  view.setUint32(16, 0);
  view.setUint16(20, delayHundredths);
  view.setUint16(22, 100);
  data[24] = 0; // dispose: none
  data[25] = 0; // blend: source
  return makeChunk('fcTL', data);
}

function makeAcTL(frameCount: number): Uint8Array {
  const data: Uint8Array = new Uint8Array(8);
  const view: DataView = new DataView(data.buffer);
  view.setUint32(0, frameCount);
  view.setUint32(4, 0); // loop forever
  return makeChunk('acTL', data);
}

function makeFdAT(sequence: number, idat: Uint8Array): Uint8Array {
  const data: Uint8Array = new Uint8Array(4 + idat.length);
  new DataView(data.buffer).setUint32(0, sequence);
  data.set(idat, 4);
  return makeChunk('fdAT', data);
}

function concat(chunks: Uint8Array[]): ArrayBuffer {
  let total: number = 0;
  for (let i: number = 0; i < chunks.length; i++) { total += chunks[i].length; }
  const out: Uint8Array = new Uint8Array(total);
  let offset: number = 0;
  for (let i: number = 0; i < chunks.length; i++) {
    out.set(chunks[i], offset);
    offset += chunks[i].length;
  }
  return out.buffer;
}

export class ApngTranscoder {
  async transcode(context: common.UIAbilityContext, sourcePath: string, cacheName: string,
    durationMs: number, sourceWidth: number, sourceHeight: number): Promise<string> {
    const info: SourceInfo = await this.readSourceInfo(sourcePath, durationMs, sourceWidth, sourceHeight);
    const size: FrameSize = this.frameSize(info.width, info.height);
    const frameCount: number = this.frameCount(info.durationMs);
    const frames: image.PixelMap[] = [];
    let generator: media.AVImageGenerator | null = null;
    let sourceFile: fileIo.File | null = null;
    try {
      sourceFile = await fileIo.open(sourcePath, fileIo.OpenMode.READ_ONLY);
      generator = await media.createAVImageGenerator();
      generator.fdSrc = { fd: sourceFile.fd } as media.AVFileDescriptor;
      const params: media.PixelMapParams = { width: size.width, height: size.height };
      for (let index: number = 0; index < frameCount; index++) {
        const timeUs: number = index * FRAME_INTERVAL_MS * 1000;
        frames.push(await generator.fetchFrameByTime(timeUs,
          media.AVImageQueryOptions.AV_IMAGE_QUERY_CLOSEST, params));
      }

      const packer: image.ImagePacker = image.createImagePacker();
      const option: image.PackingOption = { format: 'image/png', quality: 100 };
      const parsedFrames: ParsedPng[] = [];
      try {
        for (let index: number = 0; index < frames.length; index++) {
          const png: ArrayBuffer = await packer.packToData(frames[index], option);
          parsedFrames.push(parsePng(png));
        }
      } finally {
        await packer.release().catch((): void => {});
      }

      const delayHundredths: number = Math.round(FRAME_INTERVAL_MS / 10);
      const chunks: Uint8Array[] = [new Uint8Array(SIGNATURE)];
      let ihdrWritten: boolean = false;
      let sequence: number = 0;
      for (let index: number = 0; index < parsedFrames.length; index++) {
        const parsed: ParsedPng = parsedFrames[index];
        if (!ihdrWritten && parsed.ihdr.length > 0) {
          chunks.push(parsed.ihdr);
          chunks.push(makeAcTL(parsedFrames.length));
          ihdrWritten = true;
        }
        chunks.push(makeFcTL(sequence, size.width, size.height, delayHundredths));
        sequence++;
        for (let idatIndex: number = 0; idatIndex < parsed.idat.length; idatIndex++) {
          if (index === 0) {
            chunks.push(makeChunk('IDAT', parsed.idat[idatIndex]));
          } else {
            chunks.push(makeFdAT(sequence, parsed.idat[idatIndex]));
            sequence++;
          }
        }
      }
      chunks.push(makeChunk('IEND', new Uint8Array(0)));

      const destination: string = context.cacheDir + '/harmonyx-apng-' + cacheName + '.png';
      const target: fileIo.File = await fileIo.open(destination,
        fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      try {
        await fileIo.write(target.fd, concat(chunks));
      } finally {
        fileIo.closeSync(target.fd);
      }
      return destination;
    } finally {
      for (let index: number = 0; index < frames.length; index++) {
        await frames[index].release().catch((): void => {});
      }
      if (generator !== null) { await generator.release().catch((): void => {}); }
      if (sourceFile !== null) { fileIo.closeSync(sourceFile.fd); }
    }
  }

  private frameSize(sourceWidth: number, sourceHeight: number): FrameSize {
    const width: number = sourceWidth > 0 ? sourceWidth : MAX_WIDTH;
    const height: number = sourceHeight > 0 ? sourceHeight : MAX_HEIGHT;
    const scale: number = Math.min(1, MAX_WIDTH / width, MAX_HEIGHT / height);
    return new FrameSize(Math.max(2, Math.round(width * scale)), Math.max(2, Math.round(height * scale)));
  }

  private frameCount(durationMs: number): number {
    const duration: number = durationMs > 0 ? durationMs : DEFAULT_DURATION_MS;
    const sampled: number = Math.ceil(duration / FRAME_INTERVAL_MS);
    return Math.min(MAX_FRAMES, Math.max(MIN_FRAMES, sampled));
  }

  private async readSourceInfo(sourcePath: string, durationMs: number, sourceWidth: number,
    sourceHeight: number): Promise<SourceInfo> {
    const known: SourceInfo = { durationMs: durationMs, width: sourceWidth, height: sourceHeight };
    if (known.durationMs > 0 && known.width > 0 && known.height > 0) { return known; }
    let file: fileIo.File | null = null;
    let extractor: media.AVMetadataExtractor | null = null;
    try {
      file = await fileIo.open(sourcePath, fileIo.OpenMode.READ_ONLY);
      extractor = await media.createAVMetadataExtractor();
      extractor.fdSrc = { fd: file.fd } as media.AVFileDescriptor;
      const metadata: media.AVMetadata = await extractor.fetchMetadata();
      return {
        durationMs: known.durationMs > 0 ? known.durationMs : Number(metadata.duration ?? '0'),
        width: known.width > 0 ? known.width : Number(metadata.videoWidth ?? '0'),
        height: known.height > 0 ? known.height : Number(metadata.videoHeight ?? '0')
      };
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'APNG source metadata unavailable');
      return known;
    } finally {
      if (extractor !== null) { await extractor.release().catch((): void => {}); }
      if (file !== null) { fileIo.closeSync(file.fd); }
    }
  }
}

export const apngTranscoder: ApngTranscoder = new ApngTranscoder();
