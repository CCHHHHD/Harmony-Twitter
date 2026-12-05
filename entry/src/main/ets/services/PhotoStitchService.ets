// Harmony X+ community fork - added file.
// Licensed under Apache-2.0. See LICENSE and NOTICE.

import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { proxyImageResolver } from './ProxyImageResolver';

// Joins X/Twitter's vertical photo slices back into one wide image.
// Each attachment is a same-height strip; following the post order left to
// right reconstructs the original. Pixel data is read as BGRA_8888 and packed
// into a single buffer, then encoded to a JPEG in the app cache.
export interface PhotoStitchResult {
  path: string;
  width: number;
  height: number;
}

interface SlicePixels {
  data: Uint8Array;
  width: number;
  height: number;
}

interface SliceSize {
  width: number;
  height: number;
}

const BYTES_PER_PIXEL: number = 4;

class PhotoStitchService {
  // Hard ceiling to avoid allocating an unbounded canvas for pathological
  // inputs (20 x large slices). 16000x4000 = 64M px = 256MB BGRA.
  private static readonly MAX_TOTAL_WIDTH: number = 16000;
  private static readonly MAX_HEIGHT: number = 4000;
  private static readonly MIN_SLICES: number = 2;

  async stitch(context: common.Context, urls: string[]): Promise<PhotoStitchResult | null> {
    if (urls.length < PhotoStitchService.MIN_SLICES) {
      return null;
    }
    const loaded: image.PixelMap[] = [];
    let stitched: image.PixelMap | null = null;
    try {
      // Pass 1: load every slice and read its native size. The tallest slice
      // sets the target height so no source loses detail; mismatched strips
      // are uniformly scaled to match instead of failing the whole stitch.
      const maps: image.PixelMap[] = [];
      const nativeSizes: SliceSize[] = [];
      let tallest: number = 0;
      let ratioSum: number = 0;
      for (let i: number = 0; i < urls.length; i++) {
        const pixels: image.PixelMap | null = await proxyImageResolver.loadForViewer(urls[i], true);
        if (pixels === null) {
          return null;
        }
        loaded.push(pixels);
        const info: image.ImageInfo = pixels.getImageInfoSync();
        const width: number = info.size.width;
        const height: number = info.size.height;
        if (width <= 0 || height <= 0) {
          return null;
        }
        maps.push(pixels);
        nativeSizes.push({ width: width, height: height });
        tallest = Math.max(tallest, height);
        ratioSum += width / height;
      }
      if (tallest <= 0 || ratioSum <= 0) {
        return null;
      }
      // Clarity first: keep the tallest native height whenever the canvas
      // budget allows it. Only pathological total widths force it down.
      const targetHeight: number = Math.max(1, Math.min(tallest,
        PhotoStitchService.MAX_HEIGHT,
        Math.floor(PhotoStitchService.MAX_TOTAL_WIDTH / ratioSum)));

      // Pass 2: resize only the mismatched slices with high-quality
      // antialiasing, preserve their aspect ratio, then pack their pixels.
      const slices: SlicePixels[] = [];
      let totalWidth: number = 0;
      for (let i: number = 0; i < maps.length; i++) {
        const size: SliceSize = nativeSizes[i];
        const pixels: image.PixelMap = maps[i];
        if (size.height !== targetHeight) {
          const factor: number = targetHeight / size.height;
          const scaledWidth: number = Math.max(1, Math.round(size.width * factor));
          try {
            // SDK recommends mipmapped bilinear when zooming out and cubic
            // interpolation when zooming in; both favour retained detail.
            const level: image.AntiAliasingLevel = factor < 1 ?
              image.AntiAliasingLevel.MEDIUM : image.AntiAliasingLevel.HIGH;
            await pixels.scale(scaledWidth / size.width, factor, level);
          } catch (error) {
            return null;
          }
        }
        const slice: SlicePixels | null = this.readSlice(pixels);
        if (slice === null || slice.height !== targetHeight) {
          return null;
        }
        slices.push(slice);
        totalWidth += slice.width;
      }
      if (totalWidth <= 0 || totalWidth > PhotoStitchService.MAX_TOTAL_WIDTH + urls.length) {
        return null;
      }

      const canvas: Uint8Array = new Uint8Array(totalWidth * targetHeight * BYTES_PER_PIXEL);
      let xOffset: number = 0;
      for (let i: number = 0; i < slices.length; i++) {
        const slice: SlicePixels = slices[i];
        const rowBytes: number = slice.width * BYTES_PER_PIXEL;
        for (let row: number = 0; row < targetHeight; row++) {
          const sourceStart: number = row * rowBytes;
          const targetStart: number = (row * totalWidth + xOffset) * BYTES_PER_PIXEL;
          canvas.set(slice.data.subarray(sourceStart, sourceStart + rowBytes), targetStart);
        }
        xOffset += slice.width;
      }

      stitched = await image.createPixelMap(canvas.buffer, {
        size: { width: totalWidth, height: targetHeight },
        srcPixelFormat: image.PixelMapFormat.RGBA_8888,
        pixelFormat: image.PixelMapFormat.RGBA_8888
      });

      const path: string = context.cacheDir + '/harmonyx-stitched-' + Date.now().toString() + '.jpg';
      const packer: image.ImagePacker = image.createImagePacker();
      let file: fileIo.File | null = null;
      try {
        const bytes: ArrayBuffer = await packer.packToData(stitched, { format: 'image/jpeg', quality: 95 });
        file = fileIo.openSync(path,
          fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
        fileIo.writeSync(file.fd, bytes);
      } finally {
        if (file !== null) {
          fileIo.closeSync(file.fd);
        }
        await packer.release();
      }
      return { path: path, width: totalWidth, height: targetHeight };
    } catch (error) {
      return null;
    } finally {
      if (stitched !== null) {
        await stitched.release().catch((): void => {});
      }
      for (let i: number = 0; i < loaded.length; i++) {
        proxyImageResolver.release(loaded[i]);
      }
    }
  }

  private readSlice(pixels: image.PixelMap): SlicePixels | null {
    const info: image.ImageInfo = pixels.getImageInfoSync();
    if (info.pixelFormat !== image.PixelMapFormat.BGRA_8888 &&
      info.pixelFormat !== image.PixelMapFormat.RGBA_8888) {
      return null;
    }
    const width: number = info.size.width;
    const height: number = info.size.height;
    if (width <= 0 || height <= 0) {
      return null;
    }
    const buffer: ArrayBuffer = new ArrayBuffer(pixels.getPixelBytesNumber());
    pixels.readPixelsToBufferSync(buffer);
    const raw: Uint8Array = new Uint8Array(buffer);
    const data: Uint8Array = new Uint8Array(width * height * BYTES_PER_PIXEL);
    const stride: number = Math.max(info.stride, width * BYTES_PER_PIXEL);
    const swapRedBlue: boolean = info.pixelFormat === image.PixelMapFormat.BGRA_8888;
    for (let row: number = 0; row < height; row++) {
      const sourceStart: number = row * stride;
      const targetStart: number = row * width * BYTES_PER_PIXEL;
      for (let column: number = 0; column < width; column++) {
        const source: number = sourceStart + column * BYTES_PER_PIXEL;
        const target: number = targetStart + column * BYTES_PER_PIXEL;
        if (swapRedBlue) {
          data[target] = raw[source + 2];
          data[target + 1] = raw[source + 1];
          data[target + 2] = raw[source];
        } else {
          data[target] = raw[source];
          data[target + 1] = raw[source + 1];
          data[target + 2] = raw[source + 2];
        }
        data[target + 3] = 255;
      }
    }
    return { data: data, width: width, height: height };
  }
}

export const photoStitchService: PhotoStitchService = new PhotoStitchService();
