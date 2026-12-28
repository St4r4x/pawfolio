// What lib/videos_web.dart does with a video before sending it. Loaded only then: most people
// never film anything.
//
// mediabunny.min.js is https://mediabunny.dev as its authors distribute it, version 1.66.8.
import {
  ALL_FORMATS,
  BlobSource,
  BufferTarget,
  CanvasSink,
  Conversion,
  Input,
  Mp4OutputFormat,
  Output,
} from './mediabunny.min.js';

const read = (blob) => new Input({ formats: ALL_FORMATS, source: new BlobSource(blob) });

// In seconds.
export async function lengthOf(address) {
  const input = read(await (await fetch(address)).blob());
  try {
    return await input.computeDuration();
  } finally {
    input.dispose();
  }
}

// The passage that starts at `from` and lasts `length`, in seconds, no larger than `side` on
// its shorter side. `onProgress` is told how much is done, from 0 to 1. Fails when this browser
// can't.
export async function shrink(address, from, length, side, bitrate, onProgress) {
  const input = read(await (await fetch(address)).blob());
  try {
    const track = await input.getPrimaryVideoTrack();
    if (!track) throw new Error('No picture in this video');
    const [width, height] = [await track.getDisplayWidth(), await track.getDisplayHeight()];
    // Encoders only take even numbers.
    const scale = Math.min(1, side / Math.min(width, height));
    const even = (pixels) => 2 * Math.round((pixels * scale) / 2);
    const output = new Output({
      // Plays from its first bytes, before the rest is there.
      format: new Mp4OutputFormat({ fastStart: 'in-memory' }),
      target: new BufferTarget(),
    });
    const conversion = await Conversion.init({
      input,
      output,
      tracks: 'primary',
      trim: { start: from, end: Math.min(from + length, await input.computeDuration()) },
      video: {
        width: even(width),
        height: even(height),
        fit: 'fill',
        frameRate: 30,
        codec: 'avc',
        bitrate,
        forceTranscode: true,
        // Some players ignore it, and would show the pet lying on its side.
        allowTransformationMetadata: false,
      },
      // The sound is kept as it is, being small already: few browsers know how to write it
      // again. It is cut where one of its pieces starts, a few hundredths of a second away.
      copy: { shiftTolerance: 0.05 },
      // Where it was filmed, among others.
      tags: {},
      showWarnings: false,
    });
    if (!conversion.isValid || !conversion.utilizedTracks.includes(track)) {
      throw new Error(`Can't convert it: ${conversion.discardedTracks.map((t) => t.reason)}`);
    }
    conversion.onProgress = (done) => onProgress(done);
    await conversion.execute();
    return output.target.buffer;
  } finally {
    input.dispose();
  }
}

// A picture of `video`, as a JPEG, `side` wide on its shorter side.
export async function pictureOf(video, side) {
  const input = read(new Blob([video]));
  try {
    const track = await input.getPrimaryVideoTrack();
    const isWide = (await track.getDisplayWidth()) > (await track.getDisplayHeight());
    const sink = new CanvasSink(track, isWide ? { height: side } : { width: side });
    // Not the very first one, often blurred or black.
    const { canvas } = await sink.getCanvas(Math.min(1, (await input.computeDuration()) / 2));
    const picture = canvas.convertToBlob
      ? await canvas.convertToBlob({ type: 'image/jpeg', quality: 0.8 })
      : await new Promise((done) => canvas.toBlob(done, 'image/jpeg', 0.8));
    return await picture.arrayBuffer();
  } finally {
    input.dispose();
  }
}
