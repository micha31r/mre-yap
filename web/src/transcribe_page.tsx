import { Button, Card, Chip, Spinner } from "@heroui/react";
import { useEffect, useRef, useState } from "react";
import type { ChangeEvent } from "react";

import { ContextCard, EMPTY_CONTEXT_FORM, buildContext, readVocabulary } from "./context_card";
import { correctInBatches } from "./correct_in_batches";
import { startPieceRecorder } from "./piece_recorder";
import type { PieceListener, PieceRecorder } from "./piece_recorder";
import { ErrorAlert } from "./request_alerts";
import { transcribeAudio } from "./transcription_api";


type PieceStatus = "recording" | "transcribing" | "transcribed" | "failed" | "discarded";

type Piece = {
  number: number;
  status: PieceStatus;
  transcript: string;
  error: unknown;
  audio: Blob | null;
};

type RecordingStatus = "idle" | "starting" | "recording" | "stopping";

// Vercel accepts up to 4.5 MB in one request, and the form adds a little.
const MOST_UPLOAD_BYTES = 4 * 1024 * 1024;

const STATUS_LABELS: Record<PieceStatus, string> = {
  recording: "Recording",
  transcribing: "Transcribing",
  transcribed: "Transcribed",
  failed: "Failed",
  discarded: "Discarded",
};

const STATUS_COLORS = {
  recording: "accent",
  transcribing: "warning",
  transcribed: "success",
  failed: "danger",
  discarded: "default",
} as const;

export function TranscribePage() {
  const [contextForm, setContextForm] = useState(EMPTY_CONTEXT_FORM);
  const [pieces, setPieces] = useState<Piece[]>([]);
  const [recordingStatus, setRecordingStatus] = useState<RecordingStatus>("idle");
  const [recordingError, setRecordingError] = useState<unknown>(null);
  const [isWaitingToCorrect, setIsWaitingToCorrect] = useState(false);
  const [isCorrecting, setIsCorrecting] = useState(false);
  const [correctionProgress, setCorrectionProgress] = useState("");
  const [correctedText, setCorrectedText] = useState<string | null>(null);
  const [correctionError, setCorrectionError] = useState<unknown>(null);
  const recorderRef = useRef<PieceRecorder | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const isUnmountedRef = useRef(false);

  // Pieces finish while the person may still be editing the vocabulary.
  const latestContextForm = useRef(contextForm);

  useEffect(() => {
    latestContextForm.current = contextForm;
  }, [contextForm]);

  // Logging out unmounts this page, and the microphone must not stay on.
  useEffect(() => {
    isUnmountedRef.current = false;

    return () => {
      isUnmountedRef.current = true;
      recorderRef.current?.stop();
    };
  }, []);

  const isTranscribing = pieces.some((piece) => piece.status === "transcribing");
  const hasTranscribedPiece = pieces.some((piece) => piece.status === "transcribed");
  const isEveryPieceSettled = pieces.every(
    (piece) => piece.status === "transcribed" || piece.status === "discarded",
  );
  const isBusy = recordingStatus !== "idle" || isTranscribing || isCorrecting;
  const canCorrect = hasTranscribedPiece && isEveryPieceSettled;
  const canCorrectAgain = canCorrect && !isBusy;

  useEffect(() => {
    if (!isWaitingToCorrect || !isEveryPieceSettled) {
      return;
    }

    setIsWaitingToCorrect(false);

    if (canCorrect) {
      correctPieces();
    }
  }, [isWaitingToCorrect, isEveryPieceSettled]);

  // Leaving now would lose the recording or the text that is still on its way.
  useEffect(() => {
    if (!isBusy) {
      return;
    }

    function askBeforeLeaving(event: BeforeUnloadEvent) {
      event.preventDefault();
    }

    window.addEventListener("beforeunload", askBeforeLeaving);

    return () => {
      window.removeEventListener("beforeunload", askBeforeLeaving);
    };
  }, [isBusy]);

  function updatePiece(pieceNumber: number, changes: Partial<Piece>) {
    function replacePiece(piece: Piece): Piece {
      if (piece.number !== pieceNumber) {
        return piece;
      }

      return {
        ...piece,
        ...changes,
      };
    }

    setPieces((currentPieces) => currentPieces.map(replacePiece));
  }

  async function transcribePiece(pieceNumber: number, audio: Blob) {
    const vocabulary = readVocabulary(latestContextForm.current);
    updatePiece(pieceNumber, {
      status: "transcribing",
      audio,
      error: null,
    });

    try {
      const transcript = await transcribeAudio(audio, vocabulary);
      updatePiece(pieceNumber, {
        status: "transcribed",
        transcript,
      });
    } catch (error) {
      updatePiece(pieceNumber, {
        status: "failed",
        error,
      });
    }
  }

  function discardPiece(pieceNumber: number) {
    updatePiece(pieceNumber, {
      status: "discarded",
      error: null,
    });
  }

  function showCorrectionProgress(batchNumber: number, batchCount: number) {
    if (batchCount === 1) {
      setCorrectionProgress("Correcting");
      return;
    }

    setCorrectionProgress(`Correcting part ${batchNumber} of ${batchCount}`);
  }

  async function correctPieces() {
    const transcribedPieces = pieces.filter((piece) => piece.status === "transcribed");
    const transcripts = transcribedPieces.map((piece) => piece.transcript);
    const context = buildContext(contextForm);
    setIsCorrecting(true);
    setCorrectionProgress("");
    setCorrectionError(null);

    try {
      const text = await correctInBatches(transcripts, context, showCorrectionProgress);
      setCorrectedText(text);
    } catch (error) {
      setCorrectionError(error);
    } finally {
      setIsCorrecting(false);
    }
  }

  function clearResults() {
    setPieces([]);
    setRecordingError(null);
    setIsWaitingToCorrect(false);
    setCorrectedText(null);
    setCorrectionError(null);
  }

  async function startRecording() {
    clearResults();
    setRecordingStatus("starting");

    const listener: PieceListener = {
      onPieceStarted: (pieceNumber) => {
        const newPiece: Piece = {
          number: pieceNumber,
          status: "recording",
          transcript: "",
          error: null,
          audio: null,
        };
        setPieces((currentPieces) => [...currentPieces, newPiece]);
      },
      onPieceRecorded: (pieceNumber, audio) => {
        transcribePiece(pieceNumber, audio);
      },
      onFinished: () => {
        setRecordingStatus("idle");
        setIsWaitingToCorrect(true);
      },
    };

    try {
      const recorder = await startPieceRecorder(listener);

      // The page can close while the browser asks for the microphone.
      if (isUnmountedRef.current) {
        recorder.stop();
        return;
      }

      recorderRef.current = recorder;
      setRecordingStatus("recording");
    } catch (error) {
      setRecordingError(error);
      setRecordingStatus("idle");
    }
  }

  function stopRecording() {
    setRecordingStatus("stopping");
    recorderRef.current?.stop();
    recorderRef.current = null;
  }

  function transcribeChosenFile(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0];

    // Clearing the input lets the person choose the same file again.
    event.target.value = "";

    if (file === undefined) {
      return;
    }

    clearResults();

    if (file.size > MOST_UPLOAD_BYTES) {
      const message =
        "This file is over 4 MB, the most that one upload can be. Record in this page " +
        "instead, which sends a long recording in pieces.";
      setRecordingError(new Error(message));
      return;
    }

    const uploadedPiece: Piece = {
      number: 0,
      status: "transcribing",
      transcript: "",
      error: null,
      audio: file,
    };
    setPieces([uploadedPiece]);
    setIsWaitingToCorrect(true);
    transcribePiece(0, file);
  }

  return (
    <div className="grid gap-4 md:grid-cols-2">
      <ContextCard contextForm={contextForm} onChange={setContextForm} />
      <div className="flex flex-col gap-4">
        <Card>
          <Card.Header>
            <Card.Title>Record</Card.Title>
            <Card.Description>
              Speak, then press Stop. A long recording is sent in five-minute pieces while
              you speak.
            </Card.Description>
          </Card.Header>
          <Card.Content className="flex flex-col gap-4">
            <div className="flex flex-wrap gap-2">
              <Button
                isDisabled={isBusy}
                isPending={recordingStatus === "starting"}
                onPress={startRecording}
              >
                Start
              </Button>
              <Button
                variant="secondary"
                isDisabled={recordingStatus !== "recording"}
                onPress={stopRecording}
              >
                Stop
              </Button>
              <Button
                variant="secondary"
                isDisabled={isBusy}
                onPress={() => fileInputRef.current?.click()}
              >
                Upload an audio file
              </Button>
              <input
                ref={fileInputRef}
                type="file"
                accept="audio/*"
                hidden
                onChange={transcribeChosenFile}
              />
            </div>
            {recordingStatus === "recording" ? (
              <p>Recording. Press Stop when you are done.</p>
            ) : null}
            <ErrorAlert error={recordingError} />
          </Card.Content>
        </Card>
        <PiecesCard pieces={pieces} onRetry={transcribePiece} onDiscard={discardPiece} />
        <TextCard
          isCorrecting={isCorrecting}
          correctionProgress={correctionProgress}
          correctedText={correctedText}
          correctionError={correctionError}
          canCorrectAgain={canCorrectAgain}
          onCorrectAgain={correctPieces}
        />
      </div>
    </div>
  );
}

type PieceActions = {
  onRetry: (pieceNumber: number, audio: Blob) => void;
  onDiscard: (pieceNumber: number) => void;
};

type PiecesCardProps = PieceActions & {
  pieces: Piece[];
};

function PiecesCard({ pieces, onRetry, onDiscard }: PiecesCardProps) {
  if (pieces.length === 0) {
    return null;
  }

  return (
    <Card>
      <Card.Header>
        <Card.Title>Pieces</Card.Title>
        <Card.Description>The transcripts as Deepgram heard them, in order.</Card.Description>
      </Card.Header>
      <Card.Content className="flex flex-col gap-4">
        {pieces.map((piece) => (
          <PieceRow key={piece.number} piece={piece} onRetry={onRetry} onDiscard={onDiscard} />
        ))}
      </Card.Content>
    </Card>
  );
}

type PieceRowProps = PieceActions & {
  piece: Piece;
};

function PieceRow({ piece, onRetry, onDiscard }: PieceRowProps) {
  const audio = piece.audio;
  const isFailed = piece.status === "failed";
  let transcriptText = piece.transcript;

  if (piece.status === "transcribed" && piece.transcript === "") {
    transcriptText = "Nobody spoke in this piece.";
  }

  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-center gap-2">
        <span>Piece {piece.number + 1}</span>
        <Chip color={STATUS_COLORS[piece.status]}>{STATUS_LABELS[piece.status]}</Chip>
      </div>
      {transcriptText === "" ? null : <p className="whitespace-pre-wrap">{transcriptText}</p>}
      <ErrorAlert error={piece.error} />
      {isFailed ? (
        <div className="flex flex-wrap gap-2">
          {audio === null ? null : (
            <Button variant="secondary" onPress={() => onRetry(piece.number, audio)}>
              Try again
            </Button>
          )}
          <Button variant="secondary" onPress={() => onDiscard(piece.number)}>
            Discard
          </Button>
        </div>
      ) : null}
    </div>
  );
}

type TextCardProps = {
  isCorrecting: boolean;
  correctionProgress: string;
  correctedText: string | null;
  correctionError: unknown;
  canCorrectAgain: boolean;
  onCorrectAgain: () => void;
};

function TextCard({
  isCorrecting,
  correctionProgress,
  correctedText,
  correctionError,
  canCorrectAgain,
  onCorrectAgain,
}: TextCardProps) {
  const hasNothingToShow = !isCorrecting && correctedText === null && correctionError === null;

  if (hasNothingToShow && !canCorrectAgain) {
    return null;
  }

  let shownText = correctedText;

  if (correctedText === "") {
    shownText = "Nobody spoke, so the text is empty.";
  }

  return (
    <Card>
      <Card.Header>
        <Card.Title>Text</Card.Title>
        <Card.Description>
          Change the context or your instructions, then correct again to compare.
        </Card.Description>
      </Card.Header>
      <Card.Content className="flex flex-col gap-4">
        {isCorrecting ? (
          <div className="flex items-center gap-2">
            <Spinner />
            <span>{correctionProgress}</span>
          </div>
        ) : null}
        {shownText === null ? null : <p className="whitespace-pre-wrap">{shownText}</p>}
        <ErrorAlert error={correctionError} />
        <div className="flex flex-wrap gap-2">
          {correctedText ? <CopyButton key={correctedText} text={correctedText} /> : null}
          <Button variant="secondary" isDisabled={!canCorrectAgain} onPress={onCorrectAgain}>
            Correct again
          </Button>
        </div>
      </Card.Content>
    </Card>
  );
}

function CopyButton({ text }: { text: string }) {
  const [isCopied, setIsCopied] = useState(false);

  async function copyText() {
    await navigator.clipboard.writeText(text);
    setIsCopied(true);
  }

  return (
    <Button onPress={copyText}>
      {isCopied ? "Copied" : "Copy"}
    </Button>
  );
}
