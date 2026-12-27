import {
  Button,
  Card,
  Description,
  Disclosure,
  Input,
  Label,
  TextArea,
  TextField,
} from "@heroui/react";

import type { CorrectionContext } from "./transcription_api";


// The fields of CorrectionContext to test with, and the vocabulary as one term per line.
export type ContextForm = Omit<CorrectionContext, "vocabulary" | "knowledge"> & {
  vocabulary: string;
};

// The service refuses more, and the vocabulary for testing needs some room.
const MOST_TERMS = 400;

export const EMPTY_CONTEXT_FORM: ContextForm = {
  app: "",
  text_before_cursor: "",
  selected_text: "",
  text_after_cursor: "",
  screen_text: "",
  vocabulary: "",
};

export function readVocabulary(contextForm: ContextForm): string[] {
  const lines = contextForm.vocabulary.split("\n");
  const terms: string[] = [];

  for (const line of lines) {
    const term = line.trim();

    if (term.length > 0) {
      terms.push(term);
    }
  }

  return terms;
}

export function buildContext(contextForm: ContextForm, knowledge: string): CorrectionContext {
  return {
    ...contextForm,
    vocabulary: readVocabulary(contextForm),
    knowledge,
  };
}

/**
 * Finds the names and terms in the custom knowledge, which are the parts of a few words.
 */
export function readTerms(knowledge: string): string[] {
  const parts = knowledge.split(/[\n,]/).map((part) => part.trim());
  const terms = parts.filter((part) => /^\S+( +\S+){0,3}$/.test(part) && part.length <= 100);
  return terms.slice(0, MOST_TERMS);
}

type ContextFieldProps = {
  label: string;
  value: string;
  onChange: (value: string) => void;
  isMultiline?: boolean;
  description?: string;
};

function ContextField({ label, value, onChange, isMultiline, description }: ContextFieldProps) {
  return (
    <TextField value={value} variant="secondary" onChange={onChange}>
      <Label>{label}</Label>
      {isMultiline ? <TextArea rows={3} /> : <Input />}
      {description === undefined ? null : <Description>{description}</Description>}
    </TextField>
  );
}

type ContextCardProps = {
  contextForm: ContextForm;
  onChange: (contextForm: ContextForm) => void;
};

export function ContextCard({ contextForm, onChange }: ContextCardProps) {
  function changeField(field: keyof ContextForm, value: string) {
    onChange({
      ...contextForm,
      [field]: value,
    });
  }

  return (
    <Card>
      <Card.Header>
        <Card.Title>Context</Card.Title>
        <Card.Description>Optional details about where you are typing.</Card.Description>
      </Card.Header>
      <Card.Content className="gap-4">
        <ContextField
          label="App"
          value={contextForm.app}
          onChange={(value) => changeField("app", value)}
          description="Such as Gmail or Slack."
        />
        <ContextField
          label="Vocabulary"
          value={contextForm.vocabulary}
          onChange={(value) => changeField("vocabulary", value)}
          isMultiline
          description="One name or term per line, most important first."
        />
        <Disclosure>
          <Disclosure.Heading>
            <Button slot="trigger" size="sm" variant="tertiary">
              Text on screen
              <Disclosure.Indicator />
            </Button>
          </Disclosure.Heading>
          <Disclosure.Content>
            <Disclosure.Body className="flex flex-col gap-4">
              <ContextField
                label="Text before the cursor"
                value={contextForm.text_before_cursor}
                onChange={(value) => changeField("text_before_cursor", value)}
                isMultiline
              />
              <ContextField
                label="Selected text"
                value={contextForm.selected_text}
                onChange={(value) => changeField("selected_text", value)}
                isMultiline
                description="The result replaces it."
              />
              <ContextField
                label="Text after the cursor"
                value={contextForm.text_after_cursor}
                onChange={(value) => changeField("text_after_cursor", value)}
                isMultiline
              />
              <ContextField
                label="Other screen text"
                value={contextForm.screen_text}
                onChange={(value) => changeField("screen_text", value)}
                isMultiline
                description="Such as a chat."
              />
            </Disclosure.Body>
          </Disclosure.Content>
        </Disclosure>
      </Card.Content>
    </Card>
  );
}
