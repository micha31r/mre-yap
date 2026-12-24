// Pieces of five minutes stay well under the 4.5 MB that Vercel accepts in one request.
const PIECE_SECONDS = 300;

// Each piece starts this early, so that a word at the cut is whole in one of them.
const OVERLAP_SECONDS = 1.5;

// A new piece starts this often, and each one lasts PIECE_SECONDS.
const PIECE_INTERVAL_MILLISECONDS = (PIECE_SECONDS - OVERLAP_SECONDS) * 1000;

// 32 kbit/s keeps a five-minute piece near 1.2 MB, and is plenty for speech.
const AUDIO_BITS_PER_SECOND = 32_000;

const PREFERRED_AUDIO_TYPES = [
  "audio/webm;codecs=opus",
  "audio/mp4",
];

export type PieceListener = {
  onPieceStarted: (pieceNumber: number) => void;
  onPieceRecorded: (pieceNumber: number, audio: Blob) => void;
  onFinished: () => void;
};

export type PieceRecorder = {
  stop: () => void;
};

function chooseAudioType(): string | undefined {
  for (const audioType of PREFERRED_AUDIO_TYPES) {
    if (MediaRecorder.isTypeSupported(audioType)) {
      return audioType;
    }
  }

  return undefined;
}

async function openMicrophone(): Promise<MediaStream> {
  const canRecord = navigator.mediaDevices?.getUserMedia !== undefined;

  if (!canRecord || typeof MediaRecorder === "undefined") {
    throw new Error("This browser cannot record audio. Upload an audio file instead.");
  }

  try {
    return await navigator.mediaDevices.getUserMedia({ audio: true });
  } catch (error) {
    if (error instanceof DOMException && error.name === "NotAllowedError") {
      const message =
        "The microphone permission was refused. Allow it in the browser's site settings, " +
        "then start again.";
      throw new Error(message);
    }

    throw error;
  }
}

/**
 * Records in pieces, each from its own MediaRecorder so that it is a complete
 * file. Throws an Error with a message for the person when the microphone is
 * refused or the browser cannot record.
 */
export async function startPieceRecorder(listener: PieceListener): Promise<PieceRecorder> {
  const stream = await openMicrophone();
  const audioType = chooseAudioType();
  const activeRecorders = new Set<MediaRecorder>();
  let nextPieceNumber = 0;
  let isStopping = false;
  let currentRecorder: MediaRecorder;
  let nextPieceTimer: ReturnType<typeof setTimeout> | undefined;
  let overlapTimer: ReturnType<typeof setTimeout> | undefined;

  function startRecorder(): MediaRecorder {
    const pieceNumber = nextPieceNumber;
    nextPieceNumber += 1;
    const recorder = new MediaRecorder(stream, {
      mimeType: audioType,
      audioBitsPerSecond: AUDIO_BITS_PER_SECOND,
    });
    const chunks: Blob[] = [];

    recorder.ondataavailable = (event) => {
      chunks.push(event.data);
    };

    recorder.onstop = () => {
      const audio = new Blob(chunks, { type: recorder.mimeType });
      activeRecorders.delete(recorder);
      listener.onPieceRecorded(pieceNumber, audio);
      finishAfterLastPiece();
    };

    activeRecorders.add(recorder);
    recorder.start();
    listener.onPieceStarted(pieceNumber);
    return recorder;
  }

  // The tracks stop only after the last piece is complete.
  function finishAfterLastPiece() {
    if (!isStopping || activeRecorders.size > 0) {
      return;
    }

    for (const track of stream.getTracks()) {
      track.stop();
    }

    listener.onFinished();
  }

  // A recorder also stops by itself when its track ends.
  function stopRecorder(recorder: MediaRecorder) {
    if (recorder.state !== "inactive") {
      recorder.stop();
    }
  }

  function startNextPiece() {
    const previousRecorder = currentRecorder;
    currentRecorder = startRecorder();
    overlapTimer = setTimeout(() => stopRecorder(previousRecorder), OVERLAP_SECONDS * 1000);
    nextPieceTimer = setTimeout(startNextPiece, PIECE_INTERVAL_MILLISECONDS);
  }

  function stop() {
    if (isStopping) {
      return;
    }

    isStopping = true;
    clearTimeout(nextPieceTimer);
    clearTimeout(overlapTimer);

    for (const recorder of activeRecorders) {
      stopRecorder(recorder);
    }

    finishAfterLastPiece();
  }

  try {
    currentRecorder = startRecorder();
  } catch (error) {
    for (const track of stream.getTracks()) {
      track.stop();
    }

    throw error;
  }

  nextPieceTimer = setTimeout(startNextPiece, PIECE_INTERVAL_MILLISECONDS);

  // A microphone that is unplugged or switched off ends the recording.
  for (const track of stream.getTracks()) {
    track.addEventListener("ended", stop);
  }

  return { stop };
}
