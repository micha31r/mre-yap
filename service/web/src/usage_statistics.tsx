import { Switch } from "@heroui/react";
import { SettingsRow, SettingsSection, useStoredValue } from "mre-core/ui";


// Only saved once the person turns the statistics off.
const KEY = "share_statistics";

export function sharesStatistics(): boolean {
  return localStorage.getItem(KEY) === null;
}

export function PrivacySettings() {
  const [choice, setChoice] = useStoredValue(KEY);

  return (
    <SettingsSection title="Privacy">
      <SettingsRow
        title="Share usage statistics"
        description="How much you dictate, never what you say."
      >
        <Switch
          aria-label="Share usage statistics"
          isSelected={choice === null}
          onChange={(isOn) => setChoice(isOn ? null : "off")}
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
