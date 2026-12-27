import {
  ArrowRotateRight,
  ArrowUpFromLine,
  Microphone,
  StopFill,
  TrashBin,
} from "@gravity-ui/icons";
import { Button, Card, Chip, EmptyState, Spinner, Toolbar } from "@heroui/react";
import { ErrorAlert, FormDialog, PageHeader, usePageHash } from "mre-core/ui";
import { useEffect, useRef, useState } from "react";
import type { ChangeEvent } from "react";

import {
  ContextCard,
  EMPTY_CONTEXT_FORM,
  buildContext,
  readTerms,
  readVocabulary,
} from "./context_card";
import { correctInBatches } from "./correct_in_batches";
import { startPieceRecorder } from "./piece_recorder";
import type { PieceListener, PieceRecorder } from "./piece_recorder";
import { RecentTextCard, useRecentTexts } from "./recent_texts";
import { loadKnowledge, transcribeAudio } from "./transcription_api";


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

const NOTE_MILLISECONDS = 5000;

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

type TranscribePageProps = {
  // Shows the tools for testing: audio files, context and what was transcribed.
  isDebugMode: boolean;
  onUsageChanged: () => void;
};

export function TranscribePage({ isDebugMode, onUsageChanged }: TranscribePageProps) {
  const pageHash = usePageHash();
  const { recentTexts, addRecentText, clearRecentTexts } = useRecentTexts();
  const [debugContextForm, setDebugContextForm] = useState(EMPTY_CONTEXT_FORM);
  const [pieces, setPieces] = useState<Piece[]>([]);
  const [recordingStatus, setRecordingStatus] = useState<RecordingStatus>("idle");
  const [recordingError, setRecordingError] = useState<unknown>(null);
  const [wasSilent, setWasSilent] = useState(false);
  const [isWaitingToCorrect, setIsWaitingToCorrect] = useState(false);
  const [isCorrecting, setIsCorrecting] = useState(false);
  const [correctionProgress, setCorrectionProgress] = useState("");
  const [correctionError, setCorrectionError] = useState<unknown>(null);
  const recorderRef = useRef<PieceRecorder | null>(null);
  const knowledgeRef = useRef(Promise.resolve(""));
  const fileInputRef = useRef<HTMLInputElement>(null);
  const isUnmountedRef = useRef(false);
  const pageRef = useRef<HTMLDivElement>(null);

  const contextForm = isDebugMode ? debugContextForm : EMPTY_CONTEXT_FORM;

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

  useEffect(() => {
    if (!wasSilent) {
      return;
    }

    const timer = setTimeout(() => setWasSilent(false), NOTE_MILLISECONDS);

    return () => clearTimeout(timer);
  }, [wasSilent]);

  const isTranscribing = pieces.some((piece) => piece.status === "transcribing");
  const hasTranscribedPiece = pieces.some((piece) => piece.status === "transcribed");
  const isEveryPieceSettled = pieces.every(
    (piece) => piece.status === "transcribed" || piece.status === "discarded",
  );
  const isBusy = recordingStatus !== "idle" || isTranscribing || isCorrecting;
  const canCorrect = hasTranscribedPiece && isEveryPieceSettled;
  const canCorrectAgain = canCorrect && !isBusy;
  const shownPieces = isDebugMode ? pieces : pieces.filter((piece) => piece.status === "failed");
  const newestText = recentTexts.at(-1);

  useEffect(() => {
    if (!isWaitingToCorrect || !isEveryPieceSettled) {
      return;
    }

    setIsWaitingToCorrect(false);

    if (canCorrect) {
      correctPieces();
    }
  }, [isWaitingToCorrect, isEveryPieceSettled]);

  // Shows the newest text, like a chat. This does nothing while another section is open.
  // It waits until the section is shown.
  useEffect(() => {
    const frame = requestAnimationFrame(() => {
      pageRef.current?.scrollIntoView({ block: "end" });
    });

    return () => cancelAnimationFrame(frame);
  }, [pageHash, newestText?.id, shownPieces.length, correctionError, recordingError]);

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
    updatePiece(pieceNumber, {
      status: "transcribing",
      audio,
      error: null,
    });

    try {
      const terms = readTerms(await knowledgeRef.current);
      const vocabulary = [...terms, ...readVocabulary(latestContextForm.current)];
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
    const context = buildContext(contextForm, await knowledgeRef.current);
    setIsCorrecting(true);
    setCorrectionProgress("");
    setCorrectionError(null);

    try {
      const text = await correctInBatches(transcripts, context, showCorrectionProgress);

      // Logging out has deleted the history.
      if (isUnmountedRef.current) {
        return;
      }

      if (text === "") {
        setWasSilent(true);
      } else {
        addRecentText(text);
      }
    } catch (error) {
      setCorrectionError(error);
    } finally {
      setIsCorrecting(false);
      onUsageChanged();
    }
  }

  function startOver() {
    // A dictation also works without it.
    knowledgeRef.current = loadKnowledge().catch(() => "");
    setPieces([]);
    setRecordingError(null);
    setWasSilent(false);
    setIsWaitingToCorrect(false);
    setCorrectionError(null);
  }

  async function startRecording() {
    startOver();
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
        // Nothing is sent after logging out or stopping the data processing.
        if (!isUnmountedRef.current) {
          transcribePiece(pieceNumber, audio);
        }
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

    startOver();

    if (file.size > MOST_UPLOAD_BYTES) {
      const message = "This file is over 4 MB. Choose a smaller one, or record it here.";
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

  let progress: string | null = null;

  if (isTranscribing) {
    progress = "Transcribing";
  }

  if (isCorrecting) {
    progress = correctionProgress;
  }

  return (
    <div ref={pageRef} className="flex grow scroll-mb-24 flex-col">
      <div className="flex grow flex-col gap-6">
        <PageHeader title="Transcribe" />
        {isDebugMode ? (
          <ContextCard contextForm={debugContextForm} onChange={setDebugContextForm} />
        ) : null}
        {recentTexts.length === 0 ? (
          <EmptyState className="m-auto text-center">
            Your texts appear here and stay in this browser.
          </EmptyState>
        ) : (
          <ul aria-label="History" className="flex flex-col gap-3">
            {recentTexts.map((recentText) => (
              <li key={recentText.id}>
                <RecentTextCard recentText={recentText} />
              </li>
            ))}
          </ul>
        )}
        {shownPieces.length === 0 ? null : (
          <Card>
            <Card.Header>
              <Card.Title>{isDebugMode ? "Before the correction" : "Not transcribed"}</Card.Title>
            </Card.Header>
            <Card.Content className="gap-4">
              {shownPieces.map((piece) => (
                <PieceRow
                  key={piece.number}
                  piece={piece}
                  onRetry={transcribePiece}
                  onDiscard={discardPiece}
                />
              ))}
            </Card.Content>
          </Card>
        )}
        <ErrorAlert error={correctionError} />
        <ErrorAlert error={recordingError} />
      </div>
      <div className="sticky bottom-0 -mx-1 -mb-8 bg-linear-to-t from-background from-60% px-1 pt-6 pb-4 max-md:bottom-14">
        <div className="absolute inset-x-0 bottom-full -mb-4 flex justify-center" role="status">
          {wasSilent ? (
            <p className="rounded-full border border-separator bg-surface px-4 py-2 text-sm">
              No speech was heard.
            </p>
          ) : null}
        </div>
        <Toolbar
          isAttached
          aria-label="Recording"
          className="flex w-full justify-between p-2"
        >
          {progress === null ? (
            <div className="flex flex-wrap gap-2">
              <FormDialog
                trigger={
                  <Button
                    className="text-muted"
                    isDisabled={recentTexts.length === 0}
                    variant="ghost"
                  >
                    <TrashBin />
                    Clear history
                  </Button>
                }
                title="Clear history?"
                description="Your texts will be deleted from this browser."
                submitLabel="Clear"
                submitVariant="danger"
                onSubmit={async () => clearRecentTexts()}
              />
              {isDebugMode ? (
                <>
                  <Button
                    variant="tertiary"
                    isDisabled={isBusy}
                    onPress={() => fileInputRef.current?.click()}
                  >
                    <ArrowUpFromLine />
                    Upload audio
                  </Button>
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="audio/*"
                    hidden
                    onChange={transcribeChosenFile}
                  />
                </>
              ) : null}
              {isDebugMode || correctionError !== null ? (
                <Button variant="tertiary" isDisabled={!canCorrectAgain} onPress={correctPieces}>
                  <ArrowRotateRight />
                  Correct again
                </Button>
              ) : null}
            </div>
          ) : (
            <div className="flex items-center gap-2 ps-2 text-sm">
              <Spinner color="current" size="sm" />
              {progress}
            </div>
          )}
          {recordingStatus === "recording" ? (
            <Button aria-label="Stop" variant="danger" onPress={stopRecording}>
              <StopFill />
              Stop
              <RecordingTime />
            </Button>
          ) : (
            <Button
              isDisabled={isBusy && recordingStatus !== "starting"}
              isPending={recordingStatus === "starting"}
              onPress={startRecording}
            >
              <Microphone />
              Start recording
            </Button>
          )}
        </Toolbar>
      </div>
    </div>
  );
}

function RecordingTime() {
  const [seconds, setSeconds] = useState(0);

  useEffect(() => {
    const startedAt = Date.now();
    const timer = setInterval(() => {
      setSeconds(Math.floor((Date.now() - startedAt) / 1000));
    }, 250);

    return () => clearInterval(timer);
  }, []);

  const minutes = Math.floor(seconds / 60);
  return (
    <span className="tabular-nums">
      {minutes}:{String(seconds % 60).padStart(2, "0")}
    </span>
  );
}

type PieceRowProps = {
  piece: Piece;
  onRetry: (pieceNumber: number, audio: Blob) => void;
  onDiscard: (pieceNumber: number) => void;
};

function PieceRow({ piece, onRetry, onDiscard }: PieceRowProps) {
  const audio = piece.audio;
  const isFailed = piece.status === "failed";
  let transcriptText = piece.transcript;

  if (piece.status === "transcribed" && piece.transcript === "") {
    transcriptText = "No speech heard.";
  }

  return (
    <div className="flex flex-col gap-2 text-sm">
      <div className="flex items-center gap-2">
        <span className="font-medium">Piece {piece.number + 1}</span>
        <Chip size="sm" color={STATUS_COLORS[piece.status]}>
          {STATUS_LABELS[piece.status]}
        </Chip>
      </div>
      {transcriptText === "" ? null : <p className="whitespace-pre-wrap">{transcriptText}</p>}
      <ErrorAlert error={piece.error} />
      {isFailed ? (
        <div className="flex flex-wrap gap-2">
          {audio === null ? null : (
            <Button size="sm" variant="secondary" onPress={() => onRetry(piece.number, audio)}>
              Try again
            </Button>
          )}
          <Button size="sm" variant="tertiary" onPress={() => onDiscard(piece.number)}>
            Discard
          </Button>
        </div>
      ) : null}
    </div>
  );
}
