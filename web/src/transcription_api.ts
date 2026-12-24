import { apiRequest } from "@mre/auth-web";


export type CorrectionContext = {
  app: string;
  text_before_cursor: string;
  selected_text: string;
  text_after_cursor: string;
  screen_text: string;
  vocabulary: string[];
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

type Transcription = {
  transcript: string;
};

type CorrectedText = {
  text: string;
};

export async function transcribeAudio(audio: Blob, vocabulary: string[]): Promise<string> {
  const form = new FormData();
  form.append("audio", audio);

  for (const term of vocabulary) {
    form.append("vocabulary", term);
  }

  const result = await apiRequest<Transcription>("POST", "/v1/transcribe", form);
  return result.transcript;
}

export async function correctTranscripts(
  transcripts: string[],
  context: CorrectionContext,
): Promise<string> {
  const filledContext: Record<string, string | string[]> = {};

  for (const [field, value] of Object.entries(context)) {
    if (value.length > 0) {
      filledContext[field] = value;
    }
  }

  const requestBody = {
    transcripts,
    context: filledContext,
  };
  const result = await apiRequest<CorrectedText>("POST", "/v1/correct", requestBody);
  return result.text;
}

export function loadInstructions(): Promise<UserInstructions> {
  return apiRequest<UserInstructions>("GET", "/v1/instructions");
}

export function saveInstructions(instructions: string): Promise<UserInstructions> {
  return apiRequest<UserInstructions>("PUT", "/v1/instructions", { instructions });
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
