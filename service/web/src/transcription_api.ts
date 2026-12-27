import { ApiError, apiRequest } from "mre-core/auth";

import { sharesStatistics } from "./usage_statistics";


export type CorrectionContext = {
  app: string;
  text_before_cursor: string;
  selected_text: string;
  text_after_cursor: string;
  screen_text: string;
  vocabulary: string[];
  knowledge: string;
};

export type UserInstructions = {
  instructions: string;
  default_instructions: string;
};

export type DefaultInstructions = {
  instructions: string;
};

export type Usage = {
  audio_minutes: number;
  audio_minutes_limit: number;
  corrected_characters: number;
  corrected_characters_limit: number;
};

type CustomKnowledge = {
  knowledge: string;
};

type Transcription = {
  transcript: string;
};

type CorrectedText = {
  text: string;
};

/**
 * The limits reset at midnight UTC, shown in the person's own time.
 */
export function describeReset(): string {
  const reset = new Date();
  reset.setUTCHours(24, 0, 0, 0);
  const time = reset.toLocaleTimeString([], {
    hour: "numeric",
    minute: "2-digit",
  });
  return `Resets at ${time}`;
}

async function requestWithinLimit<Result>(path: string, body: unknown): Promise<Result> {
  try {
    const address = `${path}?share_statistics=${sharesStatistics()}`;
    return await apiRequest<Result>("POST", address, body);
  } catch (error) {
    if (error instanceof ApiError && error.status === 429) {
      throw new ApiError(429, `The daily limit is reached. ${describeReset()}.`);
    }

    throw error;
  }
}

export async function transcribeAudio(audio: Blob, vocabulary: string[]): Promise<string> {
  const form = new FormData();
  form.append("audio", audio);

  for (const term of vocabulary) {
    form.append("vocabulary", term);
  }

  const result = await requestWithinLimit<Transcription>("/v1/transcribe", form);
  return result.transcript;
}

export async function correctTranscripts(
  transcripts: string[],
  context: CorrectionContext,
): Promise<string> {
  const result = await requestWithinLimit<CorrectedText>("/v1/correct", { transcripts, context });
  return result.text;
}

export function loadInstructions(): Promise<UserInstructions> {
  return apiRequest<UserInstructions>("GET", "/v1/instructions");
}

export function saveInstructions(instructions: string): Promise<UserInstructions> {
  return apiRequest<UserInstructions>("PUT", "/v1/instructions", { instructions });
}

export async function loadKnowledge(): Promise<string> {
  const saved = await apiRequest<CustomKnowledge>("GET", "/v1/knowledge");
  return saved.knowledge;
}

export async function saveKnowledge(knowledge: string): Promise<string> {
  const saved = await apiRequest<CustomKnowledge>("PUT", "/v1/knowledge", { knowledge });
  return saved.knowledge;
}

export function loadDefaultInstructions(): Promise<DefaultInstructions> {
  return apiRequest<DefaultInstructions>("GET", "/v1/admin/instructions");
}

export function saveDefaultInstructions(instructions: string): Promise<DefaultInstructions> {
  return apiRequest<DefaultInstructions>("PUT", "/v1/admin/instructions", { instructions });
}

export function loadUsage(): Promise<Usage> {
  return apiRequest<Usage>("GET", "/v1/usage");
}
