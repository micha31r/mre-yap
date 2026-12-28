import { markdown } from "@codemirror/lang-markdown";
import { HighlightStyle, syntaxHighlighting } from "@codemirror/language";
import { tags } from "@lezer/highlight";
import CodeMirror, { EditorView } from "@uiw/react-codemirror";


const colors = EditorView.theme({
  "&": { backgroundColor: "transparent", color: "var(--foreground)", fontSize: "0.8125rem" },
  "&.cm-focused": { outline: "none" },
  ".cm-content": {
    fontFamily: "var(--font-mono)",
    padding: "1.25rem 1.5rem 1.25rem 0",
  },
  ".cm-cursor": { borderLeft: "2px solid var(--foreground)", marginLeft: "-1px" },

  // As specific as the editor's own colour, which is too light for the dark theme.
  "&.cm-focused > .cm-scroller > .cm-selectionLayer .cm-selectionBackground, .cm-selectionBackground": {
    background: "color-mix(in oklab, var(--foreground) 20%, transparent)",
  },
  ".cm-gutters": {
    backgroundColor: "transparent",
    border: "none",
    color: "var(--muted)",
    paddingLeft: "0.75rem",
  },
  ".cm-line": { lineHeight: "1.6" },
});

const highlighting = HighlightStyle.define([
  { tag: tags.heading, fontWeight: "600" },
  { tag: tags.strong, fontWeight: "600" },
  { tag: tags.emphasis, fontStyle: "italic" },
  { tag: [tags.link, tags.url, tags.monospace], color: "var(--accent)" },
  { tag: tags.processingInstruction, color: "var(--muted)" },
]);

const extensions = [
  markdown(),
  colors,
  syntaxHighlighting(highlighting),
  EditorView.lineWrapping,
];

type MarkdownEditorProps = {
  label: string;
  value: string;
  onChange: (value: string) => void;
};

export default function MarkdownEditor({ label, value, onChange }: MarkdownEditorProps) {
  return (
    <CodeMirror
      autoFocus
      className="min-h-0 grow"
      height="100%"
      theme="none"
      value={value}
      extensions={[...extensions, EditorView.contentAttributes.of({ "aria-label": label })]}
      basicSetup={{
        autocompletion: false,
        foldGutter: false,
        highlightActiveLine: false,
        highlightActiveLineGutter: false,
        highlightSelectionMatches: false,
      }}
      onChange={onChange}
    />
  );
}
