// Deterministic image comparison, pixel-level frame gating, and automatic scene repair
// for the AgentField-min visual closed loop (V2 work package 5.4 / D3).
//
// Zero external dependencies: uses Node's built-in node:zlib for 8-bit RGB/RGBA PNG
// decoding/encoding so offline tests, CLI commands, and the MCP server share the exact
// same deterministic metrics (PSNR, SSIM, silhouette IoU, Sobel edge IoU, diff heatmap).
import { deflateSync, inflateSync } from "node:zlib";

const PNG_SIG = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n += 1) {
    let c = n;
    for (let k = 0; k < 8; k += 1) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
    table[n] = c >>> 0;
  }
  return table;
})();

function crc32(buffer) {
  let c = 0xffffffff;
  for (let i = 0; i < buffer.length; i += 1) c = CRC_TABLE[(c ^ buffer[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const typeBytes = Buffer.from(type, "ascii");
  const header = Buffer.alloc(8);
  header.writeUInt32BE(data.length, 0);
  typeBytes.copy(header, 4);
  const crcBuf = Buffer.alloc(4);
  crcBuf.writeUInt32BE(crc32(Buffer.concat([typeBytes, data])), 0);
  return Buffer.concat([header, data, crcBuf]);
}

function paeth(a, b, c) {
  const p = a + b - c;
  const pa = Math.abs(p - a);
  const pb = Math.abs(p - b);
  const pc = Math.abs(p - c);
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

// Decodes an 8-bit non-interlaced RGB (2) or RGBA (6) PNG into { width, height, data } (RGBA Uint8Array).
export function decodePng(buffer) {
  const bytes = Buffer.isBuffer(buffer) ? buffer : Buffer.from(buffer);
  if (bytes.length < 24 || !bytes.subarray(0, 8).equals(PNG_SIG)) {
    throw new Error("Invalid PNG signature");
  }
  let width = 0;
  let height = 0;
  let bitDepth = 0;
  let colorType = 0;
  let interlace = 0;
  const idat = [];
  let offset = 8;
  while (offset + 8 <= bytes.length) {
    const length = bytes.readUInt32BE(offset);
    const type = bytes.subarray(offset + 4, offset + 8).toString("ascii");
    const dataStart = offset + 8;
    const dataEnd = dataStart + length;
    if (dataEnd + 4 > bytes.length) throw new Error(`Truncated PNG chunk ${type}`);
    const chunk = bytes.subarray(dataStart, dataEnd);
    if (type === "IHDR") {
      width = chunk.readUInt32BE(0);
      height = chunk.readUInt32BE(4);
      bitDepth = chunk[8];
      colorType = chunk[9];
      interlace = chunk[12];
    } else if (type === "IDAT") {
      idat.push(chunk);
    } else if (type === "IEND") {
      break;
    }
    offset = dataEnd + 4;
  }
  if (!width || !height) throw new Error("PNG missing IHDR dimensions");
  if (bitDepth !== 8 || interlace !== 0 || (colorType !== 2 && colorType !== 6)) {
    throw new Error(`Unsupported PNG format: depth=${bitDepth}, colorType=${colorType}, interlace=${interlace}`);
  }
  const bpp = colorType === 6 ? 4 : 3;
  const stride = width * bpp;
  const raw = inflateSync(Buffer.concat(idat));
  if (raw.length < height * (stride + 1)) throw new Error("PNG IDAT stream shorter than image size");
  const recon = new Uint8Array(height * stride);
  for (let y = 0; y < height; y += 1) {
    const filter = raw[y * (stride + 1)];
    const srcRow = y * (stride + 1) + 1;
    const dstRow = y * stride;
    for (let x = 0; x < stride; x += 1) {
      const value = raw[srcRow + x];
      const a = x >= bpp ? recon[dstRow + x - bpp] : 0;
      const b = y > 0 ? recon[dstRow - stride + x] : 0;
      const c = x >= bpp && y > 0 ? recon[dstRow - stride + x - bpp] : 0;
      let out;
      if (filter === 0) out = value;
      else if (filter === 1) out = (value + a) & 0xff;
      else if (filter === 2) out = (value + b) & 0xff;
      else if (filter === 3) out = (value + ((a + b) >>> 1)) & 0xff;
      else if (filter === 4) out = (value + paeth(a, b, c)) & 0xff;
      else throw new Error(`Unknown PNG filter ${filter}`);
      recon[dstRow + x] = out;
    }
  }
  if (bpp === 4) return { width, height, data: recon };
  const rgba = new Uint8Array(width * height * 4);
  for (let i = 0, j = 0; i < recon.length; i += 3, j += 4) {
    rgba[j] = recon[i];
    rgba[j + 1] = recon[i + 1];
    rgba[j + 2] = recon[i + 2];
    rgba[j + 3] = 255;
  }
  return { width, height, data: rgba };
}

// Encodes { width, height, data } (RGBA Uint8Array) to an 8-bit RGBA PNG Buffer.
export function encodePng(image) {
  const { width, height, data } = image;
  const stride = width * 4;
  const raw = Buffer.alloc(height * (stride + 1));
  for (let y = 0; y < height; y += 1) {
    const rowOff = y * (stride + 1);
    raw[rowOff] = 0;
    for (let x = 0; x < stride; x += 1) raw[rowOff + 1 + x] = data[y * stride + x];
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;
  return Buffer.concat([
    PNG_SIG,
    pngChunk("IHDR", ihdr),
    pngChunk("IDAT", deflateSync(raw, { level: 6 })),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

function fnv64Hex(bytes) {
  let hash = 0xcbf29ce484222325n;
  const prime = 0x100000001b3n;
  const mask = 0xffffffffffffffffn;
  for (let i = 0; i < bytes.length; i += 1) {
    hash ^= BigInt(bytes[i]);
    hash = (hash * prime) & mask;
  }
  return hash.toString(16).padStart(16, "0");
}

function cornerBackground(image) {
  const { width, height, data } = image;
  const corners = [
    0,
    (width - 1) * 4,
    (height - 1) * width * 4,
    ((height - 1) * width + (width - 1)) * 4,
  ];
  const median = (vals) => {
    const s = [...vals].sort((a, b) => a - b);
    return Math.round((s[1] + s[2]) / 2);
  };
  return [
    median(corners.map((o) => data[o])),
    median(corners.map((o) => data[o + 1])),
    median(corners.map((o) => data[o + 2])),
  ];
}

function lumaBuffer(image) {
  const count = image.width * image.height;
  const out = new Float32Array(count);
  const d = image.data;
  for (let i = 0; i < count; i += 1) {
    const o = i * 4;
    out[i] = 0.2126 * d[o] + 0.7152 * d[o + 1] + 0.0722 * d[o + 2];
  }
  return out;
}

function blockSsim(lumaA, lumaB, width, height) {
  const c1 = (0.01 * 255) ** 2;
  const c2 = (0.03 * 255) ** 2;
  const block = 8;
  let sum = 0;
  let blocks = 0;
  for (let by = 0; by < height; by += block) {
    const bh = Math.min(block, height - by);
    for (let bx = 0; bx < width; bx += block) {
      const bw = Math.min(block, width - bx);
      const n = bw * bh;
      let meanA = 0;
      let meanB = 0;
      for (let y = 0; y < bh; y += 1) {
        const row = (by + y) * width + bx;
        for (let x = 0; x < bw; x += 1) {
          meanA += lumaA[row + x];
          meanB += lumaB[row + x];
        }
      }
      meanA /= n;
      meanB /= n;
      let varA = 0;
      let varB = 0;
      let cov = 0;
      for (let y = 0; y < bh; y += 1) {
        const row = (by + y) * width + bx;
        for (let x = 0; x < bw; x += 1) {
          const da = lumaA[row + x] - meanA;
          const db = lumaB[row + x] - meanB;
          varA += da * da;
          varB += db * db;
          cov += da * db;
        }
      }
      varA /= n;
      varB /= n;
      cov /= n;
      const num = (2 * meanA * meanB + c1) * (2 * cov + c2);
      const den = (meanA * meanA + meanB * meanB + c1) * (varA + varB + c2);
      sum += den > 0 ? num / den : 1;
      blocks += 1;
    }
  }
  return blocks ? sum / blocks : 1;
}

function edgeMask(luma, width, height, threshold, dilate = true) {
  const raw = new Uint8Array(width * height);
  for (let y = 1; y < height - 1; y += 1) {
    for (let x = 1; x < width - 1; x += 1) {
      const i = y * width + x;
      const gx = -luma[i - width - 1] + luma[i - width + 1] - 2 * luma[i - 1] + 2 * luma[i + 1] - luma[i + width - 1] + luma[i + width + 1];
      const gy = -luma[i - width - 1] - 2 * luma[i - width] - luma[i - width + 1] + luma[i + width - 1] + 2 * luma[i + width] + luma[i + width + 1];
      if (Math.hypot(gx, gy) > threshold) raw[i] = 1;
    }
  }
  if (!dilate) return raw;
  // 1-pixel dilation absorbs sub-pixel rasterisation differences across backends
  const dilated = new Uint8Array(width * height);
  for (let y = 1; y < height - 1; y += 1) {
    for (let x = 1; x < width - 1; x += 1) {
      const i = y * width + x;
      if (
        raw[i] || raw[i - 1] || raw[i + 1] ||
        raw[i - width] || raw[i + width] ||
        raw[i - width - 1] || raw[i - width + 1] ||
        raw[i + width - 1] || raw[i + width + 1]
      ) {
        dilated[i] = 1;
      }
    }
  }
  return dilated;
}

// The share of pixels the raw Sobel mask marks as edges. Unlike edgeIoU this is
// not dilated and not compared with a second image: it is the "how much detail
// is drawn" number a reference comparison reports.
export function edgeDensityOf(image, threshold = 32) {
  const luma = lumaBuffer(image);
  const mask = edgeMask(luma, image.width, image.height, threshold, false);
  let count = 0;
  for (let i = 0; i < mask.length; i += 1) count += mask[i];
  return count / mask.length;
}

// Luma histogram and the three tone numbers a reference comparison reports:
// the total-variation distance between the two normalised histograms (0..1),
// the number of occupied bins (a share of at least 0.5%), and the share of the
// dominant bin (how flat or posterised the image is).
export function toneDistribution(actual, reference, bins = 16) {
  const histogram = (image) => {
    const luma = lumaBuffer(image);
    const out = new Float64Array(bins);
    for (let i = 0; i < luma.length; i += 1) {
      const bin = Math.min(bins - 1, Math.max(0, Math.floor((luma[i] / 256) * bins)));
      out[bin] += 1;
    }
    for (let i = 0; i < bins; i += 1) out[i] /= luma.length;
    return out;
  };
  const histogramActual = histogram(actual);
  const histogramRef = histogram(reference);
  let distance = 0;
  for (let i = 0; i < bins; i += 1) distance += Math.abs(histogramActual[i] - histogramRef[i]);
  const occupied = (values) => values.reduce((count, value) => count + (value >= 0.005 ? 1 : 0), 0);
  const flatness = (values) => values.reduce((peak, value) => Math.max(peak, value), 0);
  return {
    bins,
    distance: distance / 2,
    binsActual: occupied(histogramActual),
    binsRef: occupied(histogramRef),
    flatnessActual: flatness(histogramActual),
    flatnessRef: flatness(histogramRef),
    histogramActual: Array.from(histogramActual),
    histogramRef: Array.from(histogramRef),
  };
}

// Crop a normalised rectangle [x, y, width, height] (each 0..1) out of an RGBA image.
export function cropImage(image, rect) {
  const { width, height, data } = image;
  const x0 = Math.max(0, Math.min(width - 1, Math.floor(rect[0] * width)));
  const y0 = Math.max(0, Math.min(height - 1, Math.floor(rect[1] * height)));
  const x1 = Math.max(x0 + 1, Math.min(width, Math.ceil((rect[0] + rect[2]) * width)));
  const y1 = Math.max(y0 + 1, Math.min(height, Math.ceil((rect[1] + rect[3]) * height)));
  const outWidth = x1 - x0;
  const outHeight = y1 - y0;
  const out = new Uint8Array(outWidth * outHeight * 4);
  for (let y = 0; y < outHeight; y += 1) {
    const from = ((y0 + y) * width + x0) * 4;
    out.set(data.subarray(from, from + outWidth * 4), y * outWidth * 4);
  }
  return { width: outWidth, height: outHeight, data: out };
}

// Bilinear resize of an RGBA image; used to put a reference crop and a render
// on the same grid before the pixel metrics compare them.
export function resizeImage(image, width, height) {
  if (image.width === width && image.height === height) return image;
  const out = new Uint8Array(width * height * 4);
  const sx = image.width / width;
  const sy = image.height / height;
  for (let y = 0; y < height; y += 1) {
    const fy = Math.max(0, Math.min(image.height - 1, (y + 0.5) * sy - 0.5));
    const y0 = Math.floor(fy);
    const y1 = Math.min(image.height - 1, y0 + 1);
    const wy = fy - y0;
    for (let x = 0; x < width; x += 1) {
      const fx = Math.max(0, Math.min(image.width - 1, (x + 0.5) * sx - 0.5));
      const x0 = Math.floor(fx);
      const x1 = Math.min(image.width - 1, x0 + 1);
      const wx = fx - x0;
      const at = (ix, iy) => (iy * image.width + ix) * 4;
      const p00 = at(x0, y0);
      const p10 = at(x1, y0);
      const p01 = at(x0, y1);
      const p11 = at(x1, y1);
      const o = (y * width + x) * 4;
      for (let c = 0; c < 4; c += 1) {
        const top = image.data[p00 + c] * (1 - wx) + image.data[p10 + c] * wx;
        const bottom = image.data[p01 + c] * (1 - wx) + image.data[p11 + c] * wx;
        out[o + c] = Math.round(top * (1 - wy) + bottom * wy);
      }
    }
  }
  return { width, height, data: out };
}

// Two images side by side with a dark gutter, which is what the reference sheet
// puts under every framing: the render on the left, the reference crop on the right.
export function composeSideBySide(left, right, gap = 4) {
  const height = Math.max(left.height, right.height);
  const width = left.width + gap + right.width;
  const out = new Uint8Array(width * height * 4);
  out.fill(24);
  for (let i = 3; i < out.length; i += 4) out[i] = 255;
  for (let y = 0; y < left.height; y += 1) {
    out.set(left.data.subarray(y * left.width * 4, (y + 1) * left.width * 4), y * width * 4);
  }
  for (let y = 0; y < right.height; y += 1) {
    out.set(right.data.subarray(y * right.width * 4, (y + 1) * right.width * 4), (y * width + left.width + gap) * 4);
  }
  for (let y = 0; y < height; y += 1) {
    for (let x = left.width; x < left.width + gap; x += 1) {
      const o = (y * width + x) * 4;
      out[o] = 24;
      out[o + 1] = 24;
      out[o + 2] = 24;
      out[o + 3] = 255;
    }
  }
  return { width, height, data: out };
}

export function compareImages(actual, reference, options = {}) {
  if (actual.width !== reference.width || actual.height !== reference.height) {
    throw new Error(`Image size mismatch: actual ${actual.width}x${actual.height} vs reference ${reference.width}x${reference.height}`);
  }
  const { width, height } = actual;
  const pixels = width * height;
  const bgThreshold = options.bgThreshold ?? 12;
  const edgeThreshold = options.edgeThreshold ?? 32;
  const bgA = options.background ?? cornerBackground(actual);
  const bgB = options.background ?? cornerBackground(reference);
  const a = actual.data;
  const b = reference.data;
  let absSum = 0;
  let sqSum = 0;
  let maxDiff = 0;
  let within16 = 0;
  let fgInter = 0;
  let fgUnion = 0;
  let fgActual = 0;
  let fgRef = 0;
  for (let i = 0; i < pixels; i += 1) {
    const o = i * 4;
    const dr = Math.abs(a[o] - b[o]);
    const dg = Math.abs(a[o + 1] - b[o + 1]);
    const db = Math.abs(a[o + 2] - b[o + 2]);
    absSum += dr + dg + db;
    sqSum += dr * dr + dg * dg + db * db;
    const m = Math.max(dr, dg, db);
    if (m > maxDiff) maxDiff = m;
    if (m <= 16) within16 += 1;
    const inA = Math.max(Math.abs(a[o] - bgA[0]), Math.abs(a[o + 1] - bgA[1]), Math.abs(a[o + 2] - bgA[2])) > bgThreshold;
    const inB = Math.max(Math.abs(b[o] - bgB[0]), Math.abs(b[o + 1] - bgB[1]), Math.abs(b[o + 2] - bgB[2])) > bgThreshold;
    if (inA) fgActual += 1;
    if (inB) fgRef += 1;
    if (inA && inB) fgInter += 1;
    if (inA || inB) fgUnion += 1;
  }
  const meanAbsDiff = absSum / (pixels * 3);
  const mse = sqSum / (pixels * 3);
  const rmse = Math.sqrt(mse);
  const psnr = mse === 0 ? Infinity : 20 * Math.log10(255 / rmse);
  const lumaA = lumaBuffer(actual);
  const lumaB = lumaBuffer(reference);
  const ssim = blockSsim(lumaA, lumaB, width, height);
  const edgesA = edgeMask(lumaA, width, height, edgeThreshold);
  const edgesB = edgeMask(lumaB, width, height, edgeThreshold);
  let edgeInter = 0;
  let edgeUnion = 0;
  for (let i = 0; i < pixels; i += 1) {
    if (edgesA[i] && edgesB[i]) edgeInter += 1;
    if (edgesA[i] || edgesB[i]) edgeUnion += 1;
  }
  const edgeDensityActual = edgeDensityOf(actual, edgeThreshold);
  const edgeDensityRef = edgeDensityOf(reference, edgeThreshold);
  const tone = toneDistribution(actual, reference);
  return {
    width,
    height,
    meanAbsDiff,
    rmse,
    psnr,
    maxDiff,
    within16: within16 / pixels,
    ssim,
    silhouetteIoU: fgUnion === 0 ? 1 : fgInter / fgUnion,
    edgeIoU: edgeUnion === 0 ? 1 : edgeInter / edgeUnion,
    edgeDensityActual,
    edgeDensityRef,
    edgeDensityRatio: edgeDensityRef === 0 ? (edgeDensityActual === 0 ? 1 : null) : edgeDensityActual / edgeDensityRef,
    toneDistance: tone.distance,
    toneBinsActual: tone.binsActual,
    toneBinsRef: tone.binsRef,
    toneFlatnessActual: tone.flatnessActual,
    toneFlatnessRef: tone.flatnessRef,
    toneHistogramActual: tone.histogramActual,
    toneHistogramRef: tone.histogramRef,
    foregroundActual: fgActual / pixels,
    foregroundRef: fgRef / pixels,
    digestActual: fnv64Hex(a),
    digestRef: fnv64Hex(b),
  };
}

export function gateVisual(metrics, thresholds = {}) {
  const failures = [];
  if (thresholds.maxMean !== undefined && metrics.meanAbsDiff > thresholds.maxMean) {
    failures.push(`meanAbsDiff ${metrics.meanAbsDiff.toFixed(3)} > maxMean ${thresholds.maxMean}`);
  }
  if (thresholds.maxDiff !== undefined && metrics.maxDiff > thresholds.maxDiff) {
    failures.push(`maxDiff ${metrics.maxDiff} > maxDiff ${thresholds.maxDiff}`);
  }
  if (thresholds.minWithin16 !== undefined && metrics.within16 < thresholds.minWithin16) {
    failures.push(`within16 ${(100 * metrics.within16).toFixed(2)}% < minWithin16 ${(100 * thresholds.minWithin16).toFixed(2)}%`);
  }
  if (thresholds.minSsim !== undefined && metrics.ssim < thresholds.minSsim) {
    failures.push(`ssim ${metrics.ssim.toFixed(4)} < minSsim ${thresholds.minSsim}`);
  }
  if (thresholds.minSilhouetteIoU !== undefined && metrics.silhouetteIoU < thresholds.minSilhouetteIoU) {
    failures.push(`silhouetteIoU ${metrics.silhouetteIoU.toFixed(4)} < minSilhouetteIoU ${thresholds.minSilhouetteIoU}`);
  }
  if (thresholds.minEdgeIoU !== undefined && metrics.edgeIoU < thresholds.minEdgeIoU) {
    failures.push(`edgeIoU ${metrics.edgeIoU.toFixed(4)} < minEdgeIoU ${thresholds.minEdgeIoU}`);
  }
  if (thresholds.minPsnr !== undefined && metrics.psnr < thresholds.minPsnr) {
    failures.push(`psnr ${Number.isFinite(metrics.psnr) ? metrics.psnr.toFixed(2) : "inf"} dB < minPsnr ${thresholds.minPsnr} dB`);
  }
  return { pass: failures.length === 0, thresholds, failures };
}

export function renderDiffImage(actual, reference) {
  if (actual.width !== reference.width || actual.height !== reference.height) {
    throw new Error(`Image size mismatch: ${actual.width}x${actual.height} vs ${reference.width}x${reference.height}`);
  }
  const { width, height } = actual;
  const out = new Uint8Array(width * height * 4);
  for (let i = 0; i < width * height; i += 1) {
    const o = i * 4;
    const dr = Math.abs(actual.data[o] - reference.data[o]);
    const dg = Math.abs(actual.data[o + 1] - reference.data[o + 1]);
    const db = Math.abs(actual.data[o + 2] - reference.data[o + 2]);
    const peak = Math.max(dr, dg, db);
    const luma = Math.round((actual.data[o] + actual.data[o + 1] + actual.data[o + 2]) / 12);
    if (peak === 0) {
      out[o] = luma;
      out[o + 1] = luma;
      out[o + 2] = luma;
    } else {
      const amp = Math.min(255, peak * 4);
      out[o] = Math.min(255, luma + amp);
      out[o + 1] = Math.min(255, luma + Math.max(0, amp - 128) * 2);
      out[o + 2] = Math.max(0, luma - 16);
    }
    out[o + 3] = 255;
  }
  return { width, height, data: out };
}

export function formatVisualSummary(metrics, gate) {
  const psnr = Number.isFinite(metrics.psnr) ? `${metrics.psnr.toFixed(2)} dB` : "inf dB";
  const base = `visual ${metrics.width}x${metrics.height}: mean=${metrics.meanAbsDiff.toFixed(3)}, psnr=${psnr}, ssim=${metrics.ssim.toFixed(4)}, silhouetteIoU=${metrics.silhouetteIoU.toFixed(4)}, edgeIoU=${metrics.edgeIoU.toFixed(4)}, edgeDensity=${metrics.edgeDensityActual.toFixed(4)} (ref ${metrics.edgeDensityRef.toFixed(4)}), toneDistance=${metrics.toneDistance.toFixed(4)} (bins ${metrics.toneBinsActual}/${metrics.toneBinsRef}), within16=${(100 * metrics.within16).toFixed(2)}%, maxDiff=${metrics.maxDiff}`;
  if (!gate) return base;
  return `${base} [${gate.pass ? "PASS" : `FAIL: ${gate.failures.join("; ")}`}]`;
}

// ------------------------------------------------------------------ deterministic auto-repair

function visibleWorldBounds(engine) {
  const plan = engine.renderPlan();
  const manifest = engine.installManifest();
  const meshMap = new Map((manifest.meshes ?? []).map((m) => [m.id, m]));
  const allDraws = [...(plan.draws ?? []), ...(plan.culled ?? [])];
  const ox = plan.origin?.x ?? 0;
  const oy = plan.origin?.y ?? 0;
  const oz = plan.origin?.z ?? 0;
  let minX = Infinity;
  let minY = Infinity;
  let minZ = Infinity;
  let maxX = -Infinity;
  let maxY = -Infinity;
  let maxZ = -Infinity;
  let count = 0;
  for (const draw of allDraws) {
    if (draw.opacityMode === "hidden") continue;
    let hx = 1;
    let hy = draw.shape === 3 ? 0.25 : 1;
    let hz = 1;
    if (draw.shape === 4 && meshMap.has(draw.meshId)) {
      const m = meshMap.get(draw.meshId);
      const verts = m.vertices ?? [];
      hx = 0;
      hy = 0;
      hz = 0;
      for (let i = 0; i < verts.length; i += 8) {
        hx = Math.max(hx, Math.abs(verts[i]));
        hy = Math.max(hy, Math.abs(verts[i + 1]));
        hz = Math.max(hz, Math.abs(verts[i + 2]));
      }
      if (hx === 0 && hy === 0 && hz === 0) { hx = 1; hy = 1; hz = 1; }
    }
    const model = draw.model;
    if (!model || model.length < 16) continue;
    for (const sx of [-hx, hx]) {
      for (const sy of [-hy, hy]) {
        for (const sz of [-hz, hz]) {
          const wx = ox + model[0] * sx + model[4] * sy + model[8] * sz + model[12];
          const wy = oy + model[1] * sx + model[5] * sy + model[9] * sz + model[13];
          const wz = oz + model[2] * sx + model[6] * sy + model[10] * sz + model[14];
          if (wx < minX) minX = wx;
          if (wy < minY) minY = wy;
          if (wz < minZ) minZ = wz;
          if (wx > maxX) maxX = wx;
          if (wy > maxY) maxY = wy;
          if (wz > maxZ) maxZ = wz;
        }
      }
    }
    count += 1;
  }
  if (!count) return null;
  const cx = (minX + maxX) / 2;
  const cy = (minY + maxY) / 2;
  const cz = (minZ + maxZ) / 2;
  const radius = Math.max(0.25, Math.hypot(maxX - cx, maxY - cy, maxZ - cz));
  return { center: [cx, cy, cz], min: [minX, minY, minZ], max: [maxX, maxY, maxZ], radius };
}

function scoreState(engine) {
  const lint = engine.lint();
  const physics = engine.checkPhysics();
  const lintErrors = (lint.findings ?? []).filter((f) => f.severity === "error").length;
  const lintWarnings = (lint.findings ?? []).filter((f) => f.severity !== "error").length;
  const physCount = Array.isArray(physics) ? physics.length : (physics?.findings?.length ?? 0);
  const obs = engine.observe();
  return {
    lint,
    physics: Array.isArray(physics) ? physics : (physics?.findings ?? []),
    lintErrors,
    lintWarnings,
    physicsCount: physCount,
    totalIssues: lintErrors * 10 + physCount * 5 + lintWarnings,
    stateHashHex: obs.stateHashHex,
  };
}

function round4(n) {
  return Math.round(n * 10000) / 10000;
}

function tryCandidateOps(engine, ops, baseline) {
  if (!ops.length) return null;
  if (engine.beginRevision() < 0) return null;
  for (const op of ops) {
    const res = engine[op.method](...(op.args ?? []));
    const code = res?.lastError ?? res?.code ?? 0;
    if (code < 0) {
      engine.rollbackRevision();
      return null;
    }
  }
  const after = scoreState(engine);
  if (after.totalIssues < baseline.totalIssues) {
    engine.commitRevision();
    return after;
  }
  engine.rollbackRevision();
  return null;
}

// Deterministic repair loop over lint and physics findings. Every candidate is staged
// inside a revision and committed only when the weighted issue count strictly drops.
export function autoRepairScene(engine, options = {}) {
  const maxRounds = Math.max(1, Math.min(16, options.maxRounds ?? 4));
  const initial = scoreState(engine);
  let current = initial;
  const applied = [];
  for (let round = 0; round < maxRounds && current.totalIssues > 0; round += 1) {
    let progressed = false;
    const codes = new Set((current.lint.findings ?? []).map((f) => f.code));
    const framingCodes = ["AF312", "AF313", "AF314", "AF315", "AF316"];
    if (framingCodes.some((c) => codes.has(c))) {
      const bounds = visibleWorldBounds(engine);
      if (bounds) {
        const obs = engine.observe();
        const cam = obs.camera;
        const focal = cam.focal || 1.35;
        let dx = cam.position.x - bounds.center[0];
        let dy = cam.position.y - bounds.center[1];
        let dz = cam.position.z - bounds.center[2];
        const len = Math.hypot(dx, dy, dz);
        if (len < 0.05) {
          dx = 1;
          dy = 0.65;
          dz = 1.35;
        }
        const norm = Math.hypot(dx, dy, dz);
        dx /= norm;
        dy /= norm;
        dz /= norm;
        const aspect = (obs.frameWidth || 768) / (obs.frameHeight || 480);
        const halfFovScale = Math.min(1, aspect) / focal;
        const baseDist = Math.max(bounds.radius * 1.4 / Math.max(halfFovScale, 0.25), bounds.radius + 1.5);
        for (const scale of [1.0, 1.35, 1.8, 0.75]) {
          const d = baseDist * scale;
          const pos = [
            round4(bounds.center[0] + dx * d),
            round4(bounds.center[1] + dy * d),
            round4(bounds.center[2] + dz * d),
          ];
          const target = bounds.center.map(round4);
          const ops = [{ method: "camera", args: [pos, target] }];
          const accepted = tryCandidateOps(engine, ops, current);
          if (accepted) {
            applied.push({ round: round + 1, reason: `reframe (${[...codes].filter((c) => framingCodes.includes(c)).join(",")})`, ops, before: current.totalIssues, after: accepted.totalIssues });
            current = accepted;
            progressed = true;
            break;
          }
        }
      }
    }
    if (!progressed && current.physicsCount > 0) {
      const obs = engine.observe();
      const entities = new Map((obs.entities ?? []).map((e) => [e.id, e]));
      for (const finding of current.physics) {
        const rule = finding.rule ?? finding.kind ?? finding.code ?? "";
        const depth = finding.depth ?? finding.gap ?? finding.value ?? 0;
        if (!(typeof depth === "number" && depth > 0)) continue;
        if (rule === "floating") {
          const entity = entities.get(finding.a);
          if (!entity) continue;
          const ops = [{ method: "move", args: [entity.id, [round4(entity.position.x), round4(entity.position.y - depth), round4(entity.position.z)]] }];
          const accepted = tryCandidateOps(engine, ops, current);
          if (accepted) {
            applied.push({ round: round + 1, reason: `ground floating e${entity.id} by -${depth.toFixed(3)}`, ops, before: current.totalIssues, after: accepted.totalIssues });
            current = accepted;
            progressed = true;
            break;
          }
        } else if (rule === "overlap") {
          const shift = depth + 0.02;
          for (const candidateId of [finding.b, finding.a]) {
            const entity = entities.get(candidateId);
            if (!entity) continue;
            const ops = [{ method: "move", args: [entity.id, [round4(entity.position.x), round4(entity.position.y + shift), round4(entity.position.z)]] }];
            const accepted = tryCandidateOps(engine, ops, current);
            if (accepted) {
              applied.push({ round: round + 1, reason: `separate overlap e${entity.id} by +${shift.toFixed(3)}`, ops, before: current.totalIssues, after: accepted.totalIssues });
              current = accepted;
              progressed = true;
              break;
            }
          }
          if (progressed) break;
        }
      }
    }
    if (!progressed) break;
  }
  return {
    rounds: applied.length,
    improved: current.totalIssues < initial.totalIssues,
    applied,
    before: {
      lintErrors: initial.lintErrors,
      lintWarnings: initial.lintWarnings,
      physicsCount: initial.physicsCount,
      totalIssues: initial.totalIssues,
      stateHashHex: initial.stateHashHex,
      findings: initial.lint.findings ?? [],
      physics: initial.physics,
    },
    after: {
      lintErrors: current.lintErrors,
      lintWarnings: current.lintWarnings,
      physicsCount: current.physicsCount,
      totalIssues: current.totalIssues,
      stateHashHex: current.stateHashHex,
      findings: current.lint.findings ?? [],
      physics: current.physics,
    },
  };
}
