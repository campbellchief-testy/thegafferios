import { createRoot } from "react-dom/client";
import NativeApp from "../src/NativeApp";
import type {
  LocalLibrary,
  LocalSnapshot,
} from "../src/platform/localGamePlatform";
import "../src/game/index.css";
import "../src/game/PlayerGame.css";
import "../src/foundation.css";

type Envelope =
  | { kind: "library" | "snapshot" | "advice"; value: Record<string, unknown> }
  | {
      kind: "outcomeUnknown";
      error: { code: "persistenceUnknown"; disposition: "outcomeUnknown" };
    };
type Capture = {
  schema_version: 1;
  cases: { id: string; reply: Envelope }[];
  semantic_requests: Record<string, Record<string, unknown>>;
};
type Controls = {
  calls: Record<string, unknown>[];
  stages: string[];
  unexpectedFetches: string[];
  release: () => void;
  error?: string;
};
const controls: Controls = {
  calls: [],
  stages: [],
  unexpectedFetches: [],
  release: () => {},
};
Object.defineProperty(window, "__localCapture", { value: controls });
const params = new URLSearchParams(location.search);
const same = (a: unknown, b: unknown): boolean => {
  if (a === b) return true;
  if (Array.isArray(a) && Array.isArray(b))
    return a.length === b.length && a.every((v, i) => same(v, b[i]));
  if (a && b && typeof a === "object" && typeof b === "object") {
    const left = a as Record<string, unknown>,
      right = b as Record<string, unknown>;
    return (
      Object.keys(left).length === Object.keys(right).length &&
      Object.keys(left).every(
        (key) => Object.hasOwn(right, key) && same(left[key], right[key]),
      )
    );
  }
  return false;
};
async function start() {
  // Test-only static asset read: avoid parsing the99MB capture as a Vite AST module.
  const response = await fetch(
    new URL("./fixtures/local-controller-public.json", import.meta.url),
  );
  if (!response.ok)
    throw new Error(
      "Actual native capture is absent. No positive fixture is available.",
    );
  const capture = (await response.json()) as Capture;
  if (capture.schema_version !== 1 || !Array.isArray(capture.cases))
    throw new Error("Unsupported native fixture.");
  const stage = (id: string) => {
    const found = capture.cases.find((item) => item.id === id);
    if (!found) throw new Error(`Unobserved native stage: ${id}`);
    return found;
  };
  const libraryID =
    params.get("libraryStage") ??
    capture.cases.find(
      (item) =>
        item.reply.kind === "library" &&
        (item.reply.value as unknown as LocalLibrary).currentCareerID !== null,
    )?.id ??
    "empty-library-and-setup";
  const initial = stage(libraryID);
  if (initial.reply.kind !== "library")
    throw new Error(
      "Bootstrap requires actual Library, never reconstructed Snapshot.",
    );
  let current = initial.reply.value,
    bootstrapped = false;
  const used = new Set<string>();
  window.fetch = async (input) => {
    controls.unexpectedFetches.push(String(input));
    throw new Error("No gameplay HTTP is available.");
  };
  const publish = async (
    item: { id: string; reply: Envelope },
    action: string,
  ) => {
    const reply = structuredClone(item.reply);
    if (
      params.get("defer") === action &&
      !(action === "localLibrary" && controls.calls.length === 1)
    )
      await new Promise<void>((resolve) => {
        controls.release = resolve;
      });
    if (
      params.get("negative") === "wrong-career" &&
      action !== "localLibrary"
    ) {
      // Deliberate negative mutation of a real envelope, never a positive saved world.
      if (reply.kind === "snapshot")
        (reply.value.career as Record<string, unknown>).id =
          "00000000-0000-0000-0000-000000000000";
      if (reply.kind === "advice")
        reply.value.careerID = "00000000-0000-0000-0000-000000000000";
    }
    if (
      action === "localLibrary" &&
      controls.calls.length > 1 &&
      reply.kind === "library"
    ) {
      // Negative echo mutation of a genuine post-bootstrap read, never a positive world.
      if (params.get("negative") === "changed-account")
        reply.value.nativeAccountEpoch = "negative-changed-native-account";
      if (params.get("negative") === "changed-view")
        reply.value.viewEpoch = "negative-changed-native-view";
    }
    controls.stages.push(item.id);
    if (item.reply.kind !== "outcomeUnknown") current = item.reply.value;
    return reply;
  };
  Object.defineProperty(window, "gafferLocal", {
    value: {
      version: 1,
      request: async (message: Record<string, unknown>) => {
        controls.calls.push(structuredClone(message));
        if (!bootstrapped) {
          if (!same(message, { action: "localLibrary" }))
            throw new Error("No caller-selected bootstrap origin.");
          bootstrapped = true;
          return publish(initial, "localLibrary");
        }
        if (
          message.expectedNativeAccountEpoch !== current.nativeAccountEpoch ||
          message.expectedViewEpoch !== current.viewEpoch
        )
          throw new Error(
            "Fixture origin does not match unchanged captured context.",
          );
        if (message.action === "localLibrary") {
          const item = capture.cases.find(
            (item) =>
              item.reply.kind === "library" &&
              item.reply.value.accountRevision === current.accountRevision &&
              item.reply.value.nativeAccountEpoch ===
                current.nativeAccountEpoch &&
              item.reply.value.viewEpoch === current.viewEpoch,
          );
          if (!item)
            throw new Error("No genuine current Library read captured.");
          return publish(item, "localLibrary");
        }
        if (message.action === "resumeLocalCareer") {
          const id = params.get("resumeStage") ?? "created-career",
            item = stage(id);
          const value = item.reply.value as unknown as LocalSnapshot;
          const library = current as unknown as LocalLibrary;
          if (item.reply.kind === "library") {
            if (
              item.reply.value.nativeAccountEpoch !==
                current.nativeAccountEpoch ||
              item.reply.value.viewEpoch !== current.viewEpoch ||
              !item.reply.value.pendingAction
            )
              throw new Error("No genuine pending Library in this context.");
            return publish(item, "resumeLocalCareer");
          }
          if (
            item.reply.kind !== "snapshot" ||
            value.nativeAccountEpoch !== current.nativeAccountEpoch ||
            value.viewEpoch !== current.viewEpoch ||
            value.career.id !== library.currentCareerID ||
            value.accountRevision < (current.accountRevision as number)
          )
            throw new Error(
              "Resume mapping is not genuine coherent current state.",
            );
          return publish(item, "resumeLocalCareer");
        }
        const entry = Object.entries(capture.semantic_requests).find(
          ([id, request]) =>
            !used.has(id) &&
            same(message, {
              ...request,
              expectedNativeAccountEpoch: current.nativeAccountEpoch,
              expectedViewEpoch: current.viewEpoch,
            }),
        );
        if (!entry)
          throw new Error(
            "No source-pinned semantic request mapping for this instruction; no simulated success.",
          );
        used.add(entry[0]);
        return publish(stage(entry[0]), String(message.action));
      },
    },
  });
  createRoot(document.getElementById("root")!).render(<NativeApp />);
}
void start().catch((error: unknown) => {
  controls.error =
    error instanceof Error ? error.message : "Native fixture unavailable";
  document.getElementById("root")!.textContent = controls.error;
});
