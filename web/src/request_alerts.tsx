import { Alert } from "@heroui/react";
import { ApiError } from "@mre/auth-web";


function describeNextStep(error: unknown): string | null {
  if (!(error instanceof ApiError)) {
    return null;
  }

  if (error.status === 429) {
    return "The Usage tab shows today's usage and limits.";
  }

  if (error.status === 502) {
    return "This is usually brief, so try again.";
  }

  return null;
}

export function ErrorAlert({ error }: { error: unknown }) {
  if (error === null) {
    return null;
  }

  let message = "Something went wrong. Try again.";

  if (error instanceof Error) {
    message = error.message;
  }

  const nextStep = describeNextStep(error);

  return (
    <Alert status="danger">
      <Alert.Indicator />
      <Alert.Content>
        <Alert.Title>{message}</Alert.Title>
        {nextStep === null ? null : <Alert.Description>{nextStep}</Alert.Description>}
      </Alert.Content>
    </Alert>
  );
}

export function SuccessAlert({ message }: { message: string | null }) {
  if (message === null) {
    return null;
  }

  return (
    <Alert status="success">
      <Alert.Indicator />
      <Alert.Content>
        <Alert.Title>{message}</Alert.Title>
      </Alert.Content>
    </Alert>
  );
}
