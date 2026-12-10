import { useEffect, useRef, useState } from "react";
import MatchViewer from "./game/MatchViewer";
import { defaultTeamTactics } from "./game/teamTactics";
import type { PresentationPreferences, UpdatePresentationPreferences } from "./presentationPreferences";

type ViewerReport = Parameters<typeof MatchViewer>[0]["report"];
const reports = Object.entries(import.meta.glob<{ default: ViewerReport }>("../../../fixtures/reports/*.json"))
  .map(([path, load]) => ({ id: path.split("/").at(-1)!.replace(/\.json$/, ""), load }));
const states = ["Ready", "Loading", "Empty", "Error", "Saving", "Saved", "Stale"] as const;

export default function DevelopmentPreview({ presentationPreferences, updatePresentationPreferences }: {
  presentationPreferences: PresentationPreferences;
  updatePresentationPreferences: UpdatePresentationPreferences;
}) {
  const [view, setView] = useState<"foundation" | "match">("foundation");
  const [state, setState] = useState<(typeof states)[number]>("Ready");
  const [selectedReport, setSelectedReport] = useState(reports.find((entry) => entry.id === "seed-36896")?.id ?? reports[0]?.id ?? "");
  const { largeText, reducedMotion } = presentationPreferences;
  const [dossier, setDossier] = useState(false);
  const closeButton = useRef<HTMLButtonElement>(null);
  const dossierButton = useRef<HTMLButtonElement>(null);
  const restoreDossierFocus = useRef(false);
  const [activeReport, setActiveReport] = useState<ViewerReport | null>(null);
  const [reportError, setReportError] = useState(false);
  useEffect(() => {
    const selected = reports.find((entry) => entry.id === selectedReport);
    let cancelled = false;
    setActiveReport(null);
    setReportError(false);
    if (selected) void selected.load().then((value) => { if (!cancelled) setActiveReport(value.default); }).catch(() => { if (!cancelled) setReportError(true); });
    return () => { cancelled = true; };
  }, [selectedReport]);

  useEffect(() => {
    if (!dossier) {
      if (restoreDossierFocus.current) dossierButton.current?.focus();
      restoreDossierFocus.current = false;
      return;
    }
    restoreDossierFocus.current = true;
    closeButton.current?.focus();
    const escape = (event: KeyboardEvent) => { if (event.key === "Escape") setDossier(false); };
    window.addEventListener("keydown", escape);
    return () => window.removeEventListener("keydown", escape);
  }, [dossier]);

  return <div className={`retro-app apple-foundation ${largeText ? "foundation-large-text" : ""} ${reducedMotion ? "motion-reduced" : ""}`}>
    <main inert={dossier}>
    <header className="top-bar"><div><p>THE BEAUTIFUL GAME</p><h1>The Gaffer</h1><span>Apple development preview</span></div></header>
    <p className="status-line" role="status">Reference preview · saved careers are not changed.</p>
    <nav className="foundation-navigation" aria-label="Preview screens">
      <button type="button" aria-pressed={view === "foundation"} onClick={() => setView("foundation")}>1 Foundation</button>
      <button type="button" aria-pressed={view === "match"} onClick={() => setView("match")}>2 Match replay</button>
    </nav>
    <div className="foundation-preferences">
      <label><input type="checkbox" checked={largeText} onChange={(event) => updatePresentationPreferences({ largeText: event.target.checked })} /> Large text</label>
      <label><input type="checkbox" checked={reducedMotion} onChange={(event) => updatePresentationPreferences({ reducedMotion: event.target.checked })} /> Reduced motion</label>
    </div>
    {view === "foundation" ? <>
      <section className="window" aria-labelledby="foundation-title">
        <header className="window-title"><span>1</span><h2 id="foundation-title">Manager's Office</h2><i /></header>
        <p>Build your club. Pick your side. Survive the chairman.</p>
        <div className="foundation-grid">
          <article><h3>Next action</h3><strong>Prepare the team</strong><p>The office keeps your next decision in view.</p></article>
          <article><h3>Spending Power</h3><dl><div><dt>Club balance</dt><dd>£1,000,000</dd></div><div><dt>Transfer budget</dt><dd>£750,000</dd></div><div><dt>Reserved bids</dt><dd>£0</dd></div><div><dt>Available spending</dt><dd>£750,000</dd></div></dl><small>Illustrative layout values</small></article>
        </div>
        <div className="continue-bar"><span>THE MANAGER'S NEXT DECISION</span><button type="button" onClick={() => setView("match")}>CONTINUE → MATCH REPLAY</button></div>
      </section>
      <section className="window" aria-labelledby="squad-title"><header className="window-title"><span>2</span><h2 id="squad-title">Squad and dossier</h2><i /></header>
        <div className="foundation-table-region"><table><caption>Reference composition</caption><thead><tr><th scope="col">Position</th><th scope="col">Player</th><th scope="col">Ability</th><th scope="col">Fitness</th></tr></thead><tbody><tr><td>CM</td><td>Example player</td><td>Good</td><td>Fit</td></tr></tbody></table></div>
        <button type="button" ref={dossierButton} onClick={() => setDossier(true)}>View player</button>
      </section>
      <section className="window" aria-labelledby="state-title"><header className="window-title"><span>3</span><h2 id="state-title">Screen states</h2><i /></header>
        <label>Preview state <select value={state} onChange={(event) => setState(event.target.value as typeof state)}>{states.map((value) => <option key={value}>{value}</option>)}</select></label>
        <p className={`status-line ${state === "Error" ? "foundation-error" : ""}`} role="status">{{ Ready: "Your next decision is ready.", Loading: "Loading saved careers…", Empty: "No saved careers yet.", Error: "Saved careers could not be loaded. Try again.", Saving: "Saving your changes…", Saved: "Changes saved.", Stale: "This career has changed. Refresh the saved career before continuing." }[state]}</p>
        <button type="button" disabled={state === "Saving" || state === "Loading"}>Review selection</button>
      </section>
    </> : <section className="window" aria-labelledby="replay-title"><header className="window-title"><span>2</span><h2 id="replay-title">Match replay</h2><i /></header>
      {reports.length ? <><label>Reference match <select value={selectedReport} onChange={(event) => setSelectedReport(event.target.value)}>{reports.map(({ id }) => <option key={id} value={id}>{id}</option>)}</select></label>
        {!activeReport && <p role="status">{reportError ? "The reference match could not be loaded. Choose another match to retry." : "Loading reference match…"}</p>}
        {activeReport && <MatchViewer key={selectedReport} report={activeReport} playbackKey={`apple-spike-${selectedReport}`} presentationPreferences={presentationPreferences} updatePresentationPreferences={updatePresentationPreferences} managedClub={activeReport.home_club} substitutes={[]} squadPlayers={[]} initialFormation={activeReport.formations?.home ?? "4-4-2-standard"} initialTactics={defaultTeamTactics} liveManagement={null} replayOnly onLiveManagementChange={async () => { throw new Error("This reference replay cannot change a saved career."); }} />}</>
        : <p role="status">No reference matches are available yet.</p>}
    </section>}
    </main>
    {dossier && <div className="foundation-dialog-backdrop" onClick={(event) => { if (event.target === event.currentTarget) { setDossier(false); } }}><section className="window foundation-dialog" role="dialog" aria-modal="true" aria-labelledby="dossier-title"><header className="window-title"><span>2</span><h2 id="dossier-title">Player details</h2><i /></header><p>Example player · CM · Good</p><p>Natural in central midfield. Available for selection.</p><button ref={closeButton} type="button" onClick={() => { setDossier(false); }}>Close</button></section></div>}
  </div>;
}
