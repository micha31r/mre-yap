import { Switch } from "@heroui/react";
import { SettingsRow, SettingsSection, useStoredValue } from "@mre/auth-web";


const DEBUG_MODE_KEY = "debug_mode";

export function useDebugMode(): boolean {
  const [debugMode] = useStoredValue(DEBUG_MODE_KEY);
  return debugMode !== null;
}

export function DebugSettings() {
  const [debugMode, setDebugMode] = useStoredValue(DEBUG_MODE_KEY);

  return (
    <SettingsSection title="Advanced">
      <SettingsRow title="Debug mode" description="Upload audio and test with context.">
        <Switch
          aria-label="Debug mode"
          isSelected={debugMode !== null}
          onChange={(isOn) => setDebugMode(isOn ? "on" : null)}
        >
          <Switch.Content>
            <Switch.Control>
              <Switch.Thumb />
            </Switch.Control>
          </Switch.Content>
        </Switch>
      </SettingsRow>
    </SettingsSection>
  );
}
