import { correctTranscripts } from "./transcription_api";
import type { CorrectionContext } from "./transcription_api";


// Vercel cuts off a forwarded request after 120 seconds. The LLM corrects about
// 15 minutes of speech, or 12,000 characters, well within that.
const MOST_CHARACTERS_IN_BATCH = 12_000;

// Each batch after the first gets the end of the text so far, so that it continues naturally.
const CHARACTERS_BEFORE_BATCH = 1_000;

export type BatchListener = (batchNumber: number, batchCount: number) => void;

function groupInBatches(transcripts: string[]): string[][] {
  const batches: string[][] = [];
  let currentBatch: string[] = [];
  let currentCharacters = 0;

  for (const transcript of transcripts) {
    const wouldBeTooLong = currentCharacters + transcript.length > MOST_CHARACTERS_IN_BATCH;

    if (currentBatch.length > 0 && wouldBeTooLong) {
      batches.push(currentBatch);
      currentBatch = [];
      currentCharacters = 0;
    }

    currentBatch.push(transcript);
    currentCharacters += transcript.length;
  }

  if (currentBatch.length > 0) {
    batches.push(currentBatch);
  }

  return batches;
}

/**
 * Corrects the transcripts in order, one batch after another, and returns the
 * corrected batches joined by a blank line. Returns empty text, without a
 * request, when every transcript is empty.
 */
export async function correctInBatches(
  transcripts: string[],
  context: CorrectionContext,
  onBatchStarted: BatchListener,
): Promise<string> {
  const spokenTranscripts = transcripts.filter((transcript) => transcript !== "");
  const batches = groupInBatches(spokenTranscripts);
  const correctedParts: string[] = [];

  for (const [batchIndex, batch] of batches.entries()) {
    let batchContext = context;

    if (batchIndex > 0) {
      const textSoFar = correctedParts.join("\n\n");
      batchContext = {
        ...context,
        // An array, so the cut never splits an emoji, which the service would refuse.
        text_before_cursor: Array.from(textSoFar).slice(-CHARACTERS_BEFORE_BATCH).join(""),
      };
    }

    onBatchStarted(batchIndex + 1, batches.length);
    const correctedText = await correctTranscripts(batch, batchContext);

    if (correctedText !== "") {
      correctedParts.push(correctedText);
    }
  }

  return correctedParts.join("\n\n");
}
