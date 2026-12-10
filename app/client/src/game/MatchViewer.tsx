import { useEffect, useMemo, useRef, useState } from "react";
import type { CSSProperties } from "react";
import {
  actionDelay,
  actionMovementProgress,
  actionPlayKind,
  activeInjuredPlayer,
  choreography,
  engineIdentityName,
  enginePlayerPosition,
  fallbackActionBallPosition,
  fallbackPlayerPosition,
  frameIdentityKey,
  isManagedInjury,
  isPenaltyAttempt,
  isScoringOutcome,
  interpolateActionFrame,
  managedFormationPosition,
  managedMatchSide,
  outcomeWaitsForMovement,
  penaltyKickResultLabel,
  penaltyShootoutBallLift,
  penaltyShootoutBallPosition,
  penaltyShootoutPlayerPosition,
  playerPitchPosition,
  startsAtFullTime,
  substitutePlaybackPlayer,
  visibleActions,
  type MatchAction,
  type MatchFrame,
  type MatchFrameIdentity,
  type PackedMatchFrame,
} from "./matchPlayback";
import "./MatchViewer.css";
import {
  matchesSquadFilter,
  orderSquad,
  squadFilters,
} from "./squadPresentation";
import { fitPlayersToFormation } from "./lineupSelection";
import { matchStageLabel } from "./fixtureSchedule";
import { formationSlots } from "./formationLayout";
import { tacticLabel, tacticOptions, type TeamTactics } from "./teamTactics";
import RetroMatchPlayer from "./RetroMatchPlayer";
import { retroFacingFromDegrees } from "./retroMatchAnimation";
import RetroStadium from "./RetroStadium";
import RetroGoalCelebration from "./RetroGoalCelebration";
import type { BackendLiveManagement } from "../platform/localGamePlatform";
import RetroPenaltyCutaway from "./RetroPenaltyCutaway";
import {
  goalCelebrationPresentation,
  selectGoalCelebrationPlayers,
} from "./goalCelebration";
import {
  resolveStadiumPresentation,
  type StadiumPresentation,
} from "./retroStadiumPresentation";
import { scoreAtPlaybackPoint } from "./matchScore";

type LineupPlayer = {
  name: string;
  engine_name?: string;
  position: string;
  assigned_role?: string;
  suitability?: string;
  selection_key?: number;
  skill?: string;
};
type ViewerReport = {
  fixture_index?: number;
  competition: string;
  competition_round: number;
  home_club: string;
  away_club: string;
  home_goals: number;
  away_goals: number;
  playback_mode?: string;
  lineups: { home: LineupPlayer[]; away: LineupPlayer[] };
  formations?: { home: string; away: string };
  timeline: MatchAction[];
  frames?: (MatchFrame | PackedMatchFrame)[];
  frame_player_identities?: MatchFrameIdentity[];
  aggregate_context?: {
    first_leg_home: number;
    first_leg_away: number;
  } | null;
  team_colours?: {
    home: ClubColours;
    away: ClubColours;
  };
  stadium?: Partial<StadiumPresentation>;
};
type ClubColours = {
  primary: string;
  secondary: string;
  shorts?: string;
  accent: string;
  goalkeeper: string;
  pattern:
    | "solid"
    | "halves"
    | "stripes"
    | "hoops"
    | "sash"
    | "sleeves"
    | "quarters"
    | "panel"
    | "band"
    | "cross"
    | "chevron";
  source: "legacy-dat" | "curated" | "generated";
};
type MatchSquadPlayer = LineupPlayer & {
  selection_key: number;
  skill: string;
};
export type LiveManagementCommand = {
  operation: "set-formation" | "substitution";
  fixture_index: number;
  minute: number;
  formation: string;
  lineup: number[];
  tactics: TeamTactics;
  outgoing_player_key?: number;
  incoming_player_key?: number;
};
export type LiveManagementUpdate = BackendLiveManagement;

const speeds = [2, 3, 16] as const;
const matchFormations = [
  "4-4-2-standard",
  "4-4-2-diamond",
  "4-4-2-wingers",
  "4-4-2-cf",
  "4-4-2-dm",
  "4-4-2-am",
  "4-2-3-1",
  "4-2-3-1-cf",
  "4-3-2-1",
  "4-3-2-1-cf",
  "4-3-3",
  "3-4-3-standard",
  "3-4-3-diamond",
  "3-5-2",
  "3-5-2-cf",
  "4-5-1",
  "5-3-2",
  "5-4-1",
] as const;
const substitutionLimit = 3;

function tone(outcome: string, enabled: boolean) {
  if (!enabled || !("AudioContext" in window)) return;
  const context = new AudioContext();
  const oscillator = context.createOscillator();
  const gain = context.createGain();
  oscillator.type = outcome === "goal" ? "square" : "triangle";
  oscillator.frequency.value = outcome === "goal" ? 520 : 180;
  gain.gain.setValueAtTime(0.045, context.currentTime);
  gain.gain.exponentialRampToValueAtTime(0.001, context.currentTime + 0.16);
  oscillator.connect(gain).connect(context.destination);
  oscillator.start();
  oscillator.stop(context.currentTime + 0.17);
  oscillator.addEventListener("ended", () => void context.close());
}

function playerSurname(name: string): string {
  return name.trim().split(/\s+/).at(-1) ?? name;
}

function crowdNoise(context: AudioContext) {
  const durationSeconds = 8;
  const frameCount = context.sampleRate * durationSeconds;
  const buffer = context.createBuffer(2, frameCount, context.sampleRate);
  for (let channel = 0; channel < buffer.numberOfChannels; channel += 1) {
    const samples = buffer.getChannelData(channel);
    let lowMovement = 0;
    let murmur = 0;
    const phase = channel * Math.PI * 0.73;
    for (let index = 0; index < frameCount; index += 1) {
      const white = Math.random() * 2 - 1;
      lowMovement = lowMovement * 0.996 + white * 0.004;
      murmur = murmur * 0.94 + white * 0.06;
      const swell =
        0.82 +
        Math.sin((index / context.sampleRate) * Math.PI * 0.34 + phase) * 0.18;
      samples[index] =
        (lowMovement * 1.8 + murmur * 0.34 + white * 0.035) * swell;
    }
  }
  return buffer;
}

function scheduleCrowdCheer(
  context: AudioContext,
  destination: AudioNode,
  noiseBuffer: AudioBuffer,
  intensity: number,
  duration: number,
) {
  if (context.state === "closed") return;
  const start = context.currentTime + 0.015;
  const noise = context.createBufferSource();
  const cheerFilter = context.createBiquadFilter();
  const cheerEnvelope = context.createGain();
  noise.buffer = noiseBuffer;
  cheerFilter.type = "bandpass";
  cheerFilter.frequency.setValueAtTime(680, start);
  cheerFilter.frequency.exponentialRampToValueAtTime(1280, start + duration);
  cheerFilter.Q.value = 0.55;
  cheerEnvelope.gain.setValueAtTime(0.0001, start);
  cheerEnvelope.gain.exponentialRampToValueAtTime(
    0.028 + intensity * 0.085,
    start + Math.min(0.16, duration * 0.2),
  );
  cheerEnvelope.gain.setValueAtTime(
    0.018 + intensity * 0.06,
    start + duration * 0.62,
  );
  cheerEnvelope.gain.exponentialRampToValueAtTime(0.0001, start + duration);
  noise.connect(cheerFilter).connect(cheerEnvelope).connect(destination);
  noise.start(
    start,
    Math.random() * Math.max(0.1, noiseBuffer.duration - duration - 0.1),
  );
  noise.stop(start + duration + 0.05);

  const voiceCount = Math.round(7 + intensity * 20);
  for (let voice = 0; voice < voiceCount; voice += 1) {
    const oscillator = context.createOscillator();
    const voiceEnvelope = context.createGain();
    const panner = context.createStereoPanner();
    const voiceStart = start + Math.random() * Math.min(0.28, duration * 0.18);
    const voiceDuration = duration * (0.55 + Math.random() * 0.42);
    const frequency = 175 + Math.random() * 430;
    oscillator.type = voice % 3 === 0 ? "sawtooth" : "triangle";
    oscillator.frequency.setValueAtTime(frequency, voiceStart);
    oscillator.frequency.exponentialRampToValueAtTime(
      frequency * (1.08 + Math.random() * 0.38),
      voiceStart + voiceDuration * 0.72,
    );
    oscillator.detune.value = (Math.random() - 0.5) * 38;
    panner.pan.value = Math.random() * 1.8 - 0.9;
    voiceEnvelope.gain.setValueAtTime(0.0001, voiceStart);
    voiceEnvelope.gain.exponentialRampToValueAtTime(
      (0.0014 + Math.random() * 0.0026) * intensity,
      voiceStart + 0.04 + Math.random() * 0.08,
    );
    voiceEnvelope.gain.exponentialRampToValueAtTime(
      0.0001,
      voiceStart + voiceDuration,
    );
    oscillator.connect(voiceEnvelope).connect(panner).connect(destination);
    oscillator.start(voiceStart);
    oscillator.stop(voiceStart + voiceDuration + 0.04);
  }
}

function crowdReaction(action: MatchAction) {
  if (isScoringOutcome(action.outcome)) {
    return { intensity: action.side === "home" ? 1 : 0.78, duration: 3.2 };
  }
  if (action.importance === "critical") {
    return { intensity: 0.72, duration: 1.75 };
  }
  if (action.importance === "major") {
    return { intensity: 0.46, duration: 1.05 };
  }
  if (action.importance === "promising") {
    return { intensity: 0.24, duration: 0.7 };
  }
  return null;
}

function useCrowdAtmosphere(
  enabled: boolean,
  revealedAction: MatchAction | undefined,
) {
  const audio = useRef<{
    context: AudioContext;
    reactionBus: GainNode;
    noiseBuffer: AudioBuffer;
  } | null>(null);

  useEffect(() => {
    if (!enabled || !("AudioContext" in window)) return;
    const context = new AudioContext();
    const source = context.createBufferSource();
    const noiseBuffer = crowdNoise(context);
    source.buffer = noiseBuffer;
    source.loop = true;

    const master = context.createGain();
    master.gain.setValueAtTime(0.0001, context.currentTime);
    master.gain.exponentialRampToValueAtTime(0.72, context.currentTime + 0.8);

    const terraceRumble = context.createBiquadFilter();
    terraceRumble.type = "bandpass";
    terraceRumble.frequency.value = 360;
    terraceRumble.Q.value = 0.45;
    const terraceGain = context.createGain();
    terraceGain.gain.value = 0.045;

    const crowdMurmur = context.createBiquadFilter();
    crowdMurmur.type = "bandpass";
    crowdMurmur.frequency.value = 920;
    crowdMurmur.Q.value = 0.72;
    const murmurGain = context.createGain();
    murmurGain.gain.value = 0.032;

    const voices = context.createBiquadFilter();
    voices.type = "bandpass";
    voices.frequency.value = 1900;
    voices.Q.value = 0.9;
    const voicesGain = context.createGain();
    voicesGain.gain.value = 0.014;

    source.connect(terraceRumble).connect(terraceGain).connect(master);
    source.connect(crowdMurmur).connect(murmurGain).connect(master);
    source.connect(voices).connect(voicesGain).connect(master);
    master.connect(context.destination);

    const reactionBus = context.createGain();
    const reactionLimiter = context.createDynamicsCompressor();
    reactionBus.gain.value = 0.82;
    reactionLimiter.threshold.value = -22;
    reactionLimiter.knee.value = 8;
    reactionLimiter.ratio.value = 5;
    reactionLimiter.attack.value = 0.01;
    reactionLimiter.release.value = 0.24;
    reactionBus.connect(reactionLimiter).connect(master);

    const swell = context.createOscillator();
    const swellDepth = context.createGain();
    swell.type = "sine";
    swell.frequency.value = 0.11;
    swellDepth.gain.value = 0.13;
    swell.connect(swellDepth).connect(master.gain);

    source.start();
    swell.start();
    audio.current = { context, reactionBus, noiseBuffer };
    const spontaneousCheers = window.setInterval(() => {
      scheduleCrowdCheer(
        context,
        reactionBus,
        noiseBuffer,
        0.1 + Math.random() * 0.1,
        0.55 + Math.random() * 0.45,
      );
    }, 6500);
    void context.resume();
    return () => {
      window.clearInterval(spontaneousCheers);
      audio.current = null;
      source.stop();
      swell.stop();
      void context.close();
    };
  }, [enabled]);

  useEffect(() => {
    if (!enabled || !revealedAction || !audio.current) return;
    const reaction = crowdReaction(revealedAction);
    if (!reaction) return;
    scheduleCrowdCheer(
      audio.current.context,
      audio.current.reactionBus,
      audio.current.noiseBuffer,
      reaction.intensity,
      reaction.duration,
    );
  }, [enabled, revealedAction]);
}

function noteFrequency(midiNote: number) {
  return 440 * 2 ** ((midiNote - 69) / 12);
}

function scheduleSynthNote(
  context: AudioContext,
  destination: AudioNode,
  midiNote: number,
  start: number,
  duration: number,
  type: OscillatorType,
  volume: number,
) {
  const oscillator = context.createOscillator();
  const envelope = context.createGain();
  oscillator.type = type;
  oscillator.frequency.setValueAtTime(noteFrequency(midiNote), start);
  envelope.gain.setValueAtTime(0.0001, start);
  envelope.gain.exponentialRampToValueAtTime(volume, start + 0.025);
  envelope.gain.exponentialRampToValueAtTime(
    0.0001,
    start + Math.max(0.04, duration),
  );
  oscillator.connect(envelope).connect(destination);
  oscillator.start(start);
  oscillator.stop(start + duration + 0.05);
}

function useRetroMusic(enabled: boolean) {
  useEffect(() => {
    if (!enabled || !("AudioContext" in window)) return;
    const context = new AudioContext();
    const musicBus = context.createGain();
    const warmth = context.createBiquadFilter();
    const master = context.createGain();
    warmth.type = "lowpass";
    warmth.frequency.value = 3400;
    warmth.Q.value = 0.45;
    master.gain.setValueAtTime(0.0001, context.currentTime);
    master.gain.exponentialRampToValueAtTime(0.52, context.currentTime + 1.2);
    musicBus.connect(warmth).connect(master).connect(context.destination);

    const echo = context.createDelay(1);
    const echoFeedback = context.createGain();
    echo.delayTime.value = 0.235;
    echoFeedback.gain.value = 0.17;
    musicBus.connect(echo).connect(echoFeedback).connect(echo);
    echo.connect(master);

    const progression = [
      [60, 64, 67, 71],
      [55, 59, 62, 64],
      [57, 60, 64, 67],
      [52, 55, 59, 62],
      [53, 57, 60, 64],
      [60, 64, 67, 71],
      [50, 53, 57, 60],
      [55, 59, 62, 64],
    ];
    const arpeggio = [0, 1, 2, 3, 2, 1, 3, 1];
    const stepDuration = 60 / 96 / 2;
    let nextStepAt = context.currentTime + 0.08;
    let step = 0;

    const schedule = () => {
      while (nextStepAt < context.currentTime + 0.45) {
        const chordIndex = Math.floor(step / 8) % progression.length;
        const chordStep = step % 8;
        const chord = progression[chordIndex];
        const melodyNote = chord[arpeggio[chordStep]] + 12;
        scheduleSynthNote(
          context,
          musicBus,
          melodyNote,
          nextStepAt,
          stepDuration * 0.78,
          "triangle",
          0.024,
        );
        if (chordStep % 2 === 0) {
          scheduleSynthNote(
            context,
            musicBus,
            melodyNote - 12,
            nextStepAt,
            stepDuration * 0.56,
            "square",
            0.005,
          );
        }
        if (chordStep === 0) {
          chord.forEach((note) =>
            scheduleSynthNote(
              context,
              musicBus,
              note - 12,
              nextStepAt,
              stepDuration * 7.5,
              "sine",
              0.012,
            ),
          );
          scheduleSynthNote(
            context,
            musicBus,
            chord[0] - 24,
            nextStepAt,
            stepDuration * 3.2,
            "triangle",
            0.034,
          );
        } else if (chordStep === 4) {
          scheduleSynthNote(
            context,
            musicBus,
            chord[2] - 24,
            nextStepAt,
            stepDuration * 2.6,
            "triangle",
            0.026,
          );
        }
        step += 1;
        nextStepAt += stepDuration;
      }
    };

    schedule();
    const scheduler = window.setInterval(schedule, 120);
    void context.resume();
    return () => {
      window.clearInterval(scheduler);
      void context.close();
    };
  }, [enabled]);
}

export default function MatchViewer({
  report,
  playbackKey,
  reducedMotion,
  managedClub,
  substitutes,
  squadPlayers,
  initialFormation,
  initialTactics,
  liveManagement,
  replayOnly,
  onFinished,
  onLiveManagementChange,
}: {
  report: ViewerReport;
  playbackKey: string;
  reducedMotion: boolean;
  managedClub: string;
  substitutes: MatchSquadPlayer[];
  squadPlayers: MatchSquadPlayer[];
  initialFormation: string;
  initialTactics: TeamTactics;
  liveManagement: BackendLiveManagement | null;
  replayOnly: boolean;
  onFinished?: () => void;
  onLiveManagementChange: (
    command: LiveManagementCommand,
  ) => Promise<LiveManagementUpdate>;
}) {
  const storageKey = `gaffer-playback-${playbackKey}`;
  const matchSide = managedMatchSide(
    report.home_club,
    report.away_club,
    managedClub,
  );
  const isManagedMatch = matchSide !== null && !replayOnly;
  const managedSide = matchSide ?? "home";
  const selectedMatchFormation = liveManagement?.formation ?? report.formations?.[managedSide] ?? initialFormation;
  const hydratedLineups=liveManagement ? {...report.lineups,[managedSide]:liveManagement.lineup}:report.lineups;
  const [current, setCurrent] = useState(() => {
    try {
      const storedProgress = sessionStorage.getItem(storageKey);
      const restored =
        storedProgress === null ? Number.NaN : Number(storedProgress);

      return Number.isInteger(restored)
        ? Math.min(restored, Math.max(0, report.timeline.length - 1))
        : 0;
    } catch {
      return 0;
    }
  });
  const [playing, setPlaying] = useState(report.timeline.length > 0);
  const [frameAnimation, setFrameAnimation] = useState({
    actionId: "",
    progress: 0,
  });
  const actionProgressRef = useRef(0);
  const frameActionRef = useRef("");
  const [playbackComplete, setPlaybackComplete] = useState(
    report.playback_mode === "instant" || startsAtFullTime(report.timeline),
  );
  const [speed, setSpeed] = useState<1 | (typeof speeds)[number]>(1);
  const [camera, setCamera] = useState<"whole" | "follow">("whole");
  const [playerStyle, setPlayerStyle] = useState<"retro" | "classic">(() =>
    localStorage.getItem("gaffer-match-player-style") === "classic"
      ? "classic"
      : "retro",
  );
  const [filter, setFilter] = useState<
    "all" | "promising" | "major" | "critical"
  >("all");
  const [textOnly, setTextOnly] = useState(false);
  const [effects, setEffects] = useState(false);
  const [crowd, setCrowd] = useState(false);
  const [music, setMusic] = useState(false);
  const [liveFormation, setLiveFormation] = useState(selectedMatchFormation);
  const [draftFormation, setDraftFormation] = useState(selectedMatchFormation);
  const [liveTactics, setLiveTactics] = useState(liveManagement?.tactics ?? initialTactics);
  const [draftTactics, setDraftTactics] = useState(liveManagement?.tactics ?? initialTactics);
  const [activePanel, setActivePanel] = useState<"tactics" | "subs" | null>(
    null,
  );
  const [liveLineups, setLiveLineups] = useState(hydratedLineups);
  const [draftManagedLineup, setDraftManagedLineup] = useState(
    hydratedLineups[managedSide],
  );
  const [availableSubs, setAvailableSubs] = useState(()=>substitutes.filter(player=>!new Set(liveManagement?.lineup.map(item=>item.selection_key) ?? []).has(player.selection_key)));
  const [outgoing, setOutgoing] = useState("");
  const [incoming, setIncoming] = useState("");
  const [substitutionLog, setSubstitutionLog] = useState<string[]>([]);
  const [nativeSubstitutionsUsed,setNativeSubstitutionsUsed]=useState(liveManagement?.substitutions_used ?? 0);
  const [savingManagement, setSavingManagement] = useState(false);
  const [managementError, setManagementError] = useState("");
  const [injuryNotice, setInjuryNotice] = useState<{
    playerName: string;
    message: string;
  } | null>(null);
  const [positionFilter, setPositionFilter] = useState("All");
  const pausedDecision = useRef("");
  const announcedOutcome = useRef("");
  const appliedTimelineSubstitutions = useRef(new Set<string>());
  const finalWhistleSent = useRef(false);
  const resumeAfterPanel = useRef(false);
  const action = report.timeline[current];
  useEffect(()=>{
    if(!liveManagement)return;
    setLiveFormation(liveManagement.formation);setDraftFormation(liveManagement.formation);setLiveTactics(liveManagement.tactics);setDraftTactics(liveManagement.tactics);setLiveLineups(current=>({...current,[managedSide]:liveManagement.lineup}));setDraftManagedLineup(liveManagement.lineup);const active=new Set(liveManagement.lineup.map(player=>player.selection_key));setAvailableSubs(substitutes.filter(player=>!active.has(player.selection_key)));setNativeSubstitutionsUsed(liveManagement.substitutions_used);
  },[liveManagement?.version,managedSide]);
  const actionId = action?.action_id ?? "";
  const actionOutcome = action?.outcome ?? "";
  const actionImportance = action?.importance ?? "routine";
  const onPitchPlayers = liveLineups[managedSide].map((player, index) => {
    const squadPlayer = squadPlayers.find(
      (candidate) => candidate.name === player.name,
    );

    return {
      ...player,
      selection_key: squadPlayer?.selection_key ?? -(index + 1),
      skill: squadPlayer?.skill ?? "None",
    };
  });
  const substitutePlayers = availableSubs.map((player, index) => ({
    ...player,
    selection_key:
      squadPlayers.find((candidate) => candidate.name === player.name)
        ?.selection_key ?? -(index + 1),
  }));
  const motion = action ? choreography(action) : null;
  const penaltyAttempt = action ? isPenaltyAttempt(action) : false;
  const openPlayPenalty = action?.chance_type === "penalty";
  const followsPenaltyKick =
    current > 0 &&
    report.timeline[current - 1]?.outcome.startsWith("penalty-kick-");
  const visualProgress =
    action && frameAnimation.actionId === action.action_id
      ? frameAnimation.progress
      : 0;
  const visualFrame =
    action && !penaltyAttempt
      ? interpolateActionFrame(
          report.frames,
          action,
          visualProgress,
          report.frame_player_identities,
        )
      : null;
  const penaltyBall = action
    ? penaltyShootoutBallPosition(action, visualProgress)
    : null;
  const penaltyBallLift = action
    ? penaltyShootoutBallLift(action, visualProgress)
    : 0;
  const fallbackBall = action
    ? fallbackActionBallPosition(action, visualProgress)
    : motion?.ball;
  const ballPoint = penaltyBall ?? visualFrame?.ball ?? fallbackBall;
  const playKind = action
    ? actionPlayKind(action, visualFrame?.ball.action)
    : "duel";
  const trajectoryStart =
    visualFrame?.ball.start_x !== undefined &&
    visualFrame.ball.start_y !== undefined
      ? { x: visualFrame.ball.start_x, y: visualFrame.ball.start_y }
      : (action?.ball_from ?? action?.actor_position);
  const ballInFlight =
    !penaltyAttempt &&
    ballPoint !== undefined &&
    trajectoryStart !== undefined &&
    (visualFrame?.ball.state === "in-flight" ||
      (!visualFrame && visualProgress > 0.04 && visualProgress < 0.98));
  const outcomeRevealed = penaltyAttempt
    ? visualProgress >= 0.68
    : !outcomeWaitsForMovement(actionOutcome) || visualProgress >= 1;
  const homeColours = report.team_colours?.home ?? {
    primary: "#2457C5",
    secondary: "#F4F1DE",
    shorts: "#F4F1DE",
    accent: "#FFFFFF",
    goalkeeper: "#F6C945",
    pattern: "stripes" as const,
    source: "generated" as const,
  };
  const awayColours = report.team_colours?.away ?? {
    primary: "#D62828",
    secondary: "#171717",
    shorts: "#171717",
    accent: "#FFFFFF",
    goalkeeper: "#F6C945",
    pattern: "hoops" as const,
    source: "generated" as const,
  };
  const stadium = resolveStadiumPresentation(report.stadium, report.home_club);
  const showsRetroGoalCelebration =
    action !== undefined &&
    playerStyle === "retro" &&
    isScoringOutcome(action.outcome) &&
    outcomeRevealed &&
    !openPlayPenalty;
  const scoringColours = action?.side === "away" ? awayColours : homeColours;
  const defendingSide = action?.side === "home" ? "away" : "home";
  const defendingColours = defendingSide === "home" ? homeColours : awayColours;
  const defendingGoalkeeper =
    liveLineups[defendingSide].find(
      (player) =>
        player.assigned_role === "GK" ||
        player.position === "GK" ||
        player.position === "Goalkeeper",
    ) ?? liveLineups[defendingSide][0];
  const celebratingPlayers =
    showsRetroGoalCelebration && action
      ? selectGoalCelebrationPlayers(
          liveLineups[action.side],
          action.player_name,
        )
      : [];
  const atLastAction = current >= report.timeline.length - 1;
  const finished = playbackComplete;
  useCrowdAtmosphere(crowd, outcomeRevealed ? action : undefined);
  useRetroMusic(music);

  useEffect(() => {
    try {
      sessionStorage.setItem(storageKey, String(current));
    } catch {
      // A replay must continue even when mobile Safari has exhausted its
      // small session-storage allowance with the compact match report.
    }
  }, [current, storageKey]);

  useEffect(() => {
    localStorage.setItem("gaffer-match-player-style", playerStyle);
  }, [playerStyle]);

  useEffect(() => {
    if (!actionId) return;
    if (frameActionRef.current !== actionId) {
      frameActionRef.current = actionId;
      actionProgressRef.current = reducedMotion ? 1 : 0;
      setFrameAnimation({
        actionId,
        progress: openPlayPenalty
          ? actionProgressRef.current
          : actionMovementProgress(actionOutcome, actionProgressRef.current),
      });
    }
    if (reducedMotion) {
      actionProgressRef.current = 1;
      setFrameAnimation({ actionId, progress: 1 });
      return;
    }
    if (!playing || finished || activePanel) return;
    const duration = openPlayPenalty
      ? reducedMotion
        ? 2000
        : 4200
      : actionDelay(actionOutcome, speed, reducedMotion, actionImportance);
    const initialProgress = actionProgressRef.current;
    const remainingDuration = Math.max(1, duration * (1 - initialProgress));
    const startedAt = performance.now();
    const mobileFrameInterval = window.matchMedia("(max-width: 720px)").matches
      ? 1000 / 30
      : 0;
    let lastRenderedAt = startedAt - mobileFrameInterval;
    let handle = 0;

    const animate = (now: number) => {
      const elapsed = (now - startedAt) / remainingDuration;
      const next = Math.min(
        1,
        initialProgress + elapsed * (1 - initialProgress),
      );
      actionProgressRef.current = next;
      if (
        next === 1 ||
        mobileFrameInterval === 0 ||
        now - lastRenderedAt >= mobileFrameInterval
      ) {
        lastRenderedAt = now;
        setFrameAnimation({
          actionId,
          progress: openPlayPenalty
            ? next
            : actionMovementProgress(actionOutcome, next),
        });
      }
      if (next < 1) handle = window.requestAnimationFrame(animate);
    };
    handle = window.requestAnimationFrame(animate);
    return () => window.cancelAnimationFrame(handle);
  }, [
    actionId,
    actionImportance,
    actionOutcome,
    activePanel,
    finished,
    openPlayPenalty,
    playing,
    reducedMotion,
    speed,
  ]);

  useEffect(() => {
    const visibility = () => {
      if (document.hidden) setPlaying(false);
    };
    document.addEventListener("visibilitychange", visibility);
    return () => document.removeEventListener("visibilitychange", visibility);
  }, []);

  useEffect(() => {
    const openRequestedPanel = (event: Event) => {
      const panel = (event as CustomEvent<"tactics" | "subs">).detail;
      if (panel !== "tactics" && panel !== "subs") return;
      resumeAfterPanel.current = playing;
      setPlaying(false);
      if (panel === "tactics") {
        setDraftFormation(liveFormation);
        setDraftTactics(liveTactics);
        setDraftManagedLineup(liveLineups[managedSide]);
      }
      setActivePanel(panel);
    };
    window.addEventListener("gaffer-match-panel", openRequestedPanel);
    return () =>
      window.removeEventListener("gaffer-match-panel", openRequestedPanel);
  }, [liveFormation, liveLineups, liveTactics, managedSide, playing]);

  useEffect(() => {
    if (!playing || finished || !action) return;
    const handle = window.setTimeout(
      () => {
        if (atLastAction) {
          setPlaying(false);
          setPlaybackComplete(true);
        } else {
          setCurrent((value) =>
            Math.min(value + 1, report.timeline.length - 1),
          );
        }
      },
      openPlayPenalty
        ? reducedMotion
          ? 2000
          : 4200
        : actionDelay(
            action?.outcome ?? "",
            speed,
            reducedMotion,
            action.importance,
          ),
    );
    return () => window.clearTimeout(handle);
  }, [
    current,
    action?.outcome,
    action,
    atLastAction,
    finished,
    playing,
    reducedMotion,
    openPlayPenalty,
    report.timeline.length,
    speed,
  ]);

  useEffect(() => {
    if (!action) return;
    if (pausedDecision.current === action.action_id) return;
    if (
      action.outcome === "substitution" &&
      action.replaced_player_name &&
      !appliedTimelineSubstitutions.current.has(action.action_id)
    ) {
      appliedTimelineSubstitutions.current.add(action.action_id);
      if (isManagedMatch && action.side === managedSide) {
        if (substitutionLog.length >= substitutionLimit) return;
        const replacement = availableSubs.find(
          (player) => player.name === action.player_name,
        );
        if (replacement) {
          // oxlint-disable-next-line react/set-state-in-effect
          setLiveLineups((currentLineups) => ({
            ...currentLineups,
            [managedSide]: currentLineups[managedSide].map((player) =>
              player.name === action.replaced_player_name
                ? replacement
                : player,
            ),
          }));
          setAvailableSubs((current) =>
            current.filter((player) => player.name !== replacement.name),
          );
          setSubstitutionLog((current) => [
            ...current,
            `${replacement.name} ON · ${action.replaced_player_name} OFF`,
          ]);
        }
      } else {
        // The initial report lineup contains the starters. Keep the AI side's
        // visible lineup in step with its authored substitution events so the
        // outgoing player is not forced onto the incoming player's frames.
        // oxlint-disable-next-line react/set-state-in-effect
        setLiveLineups((currentLineups) => {
          const outgoingPlayer = currentLineups[action.side].find(
            (player) => player.name === action.replaced_player_name,
          );
          if (!outgoingPlayer) return currentLineups;

          return {
            ...currentLineups,
            [action.side]: substitutePlaybackPlayer(
              currentLineups[action.side],
              action.replaced_player_name ?? "",
              { ...outgoingPlayer, name: action.player_name },
            ),
          };
        });
      }
      return;
    }
    if (isManagedMatch && isManagedInjury(action, managedSide)) {
      const injuredPlayer = activeInjuredPlayer(
        action,
        onPitchPlayers.map((player) => player.name),
      );
      if (!injuredPlayer) return;
      pausedDecision.current = action.action_id;
      resumeAfterPanel.current = playing;
      // oxlint-disable-next-line react/set-state-in-effect
      setPlaying(false);
      setOutgoing(injuredPlayer);
      setPositionFilter("All");
      setInjuryNotice({
        playerName: injuredPlayer,
        message: `${injuredPlayer} has been injured and may need to be replaced.`,
      });
      setActivePanel("subs");
      return;
    }
  }, [
    action,
    availableSubs,
    isManagedMatch,
    managedSide,
    onPitchPlayers,
    playing,
    substitutionLog.length,
  ]);

  useEffect(() => {
    if (
      !action ||
      !outcomeRevealed ||
      announcedOutcome.current === action.action_id
    ) {
      return;
    }
    announcedOutcome.current = action.action_id;
    tone(action.outcome, effects);
  }, [action, effects, outcomeRevealed]);

  useEffect(() => {
    if (!finished || finalWhistleSent.current) return;
    finalWhistleSent.current = true;
    try {
      sessionStorage.removeItem(storageKey);
    } catch {
      // Full time still completes if browser storage is unavailable.
    }
    onFinished?.();
  }, [finished, onFinished, storageKey]);

  const score = useMemo(() => {
    return scoreAtPlaybackPoint(report.timeline, current, outcomeRevealed);
  }, [current, outcomeRevealed, report.timeline]);
  const feed = visibleActions(
    report.timeline,
    current - (outcomeRevealed ? 0 : 1),
    filter,
  )
    .slice(-8)
    .reverse();

  function returnToMatch() {
    setActivePanel(null);
    setManagementError("");
    if (resumeAfterPanel.current && !finished) setPlaying(true);
    resumeAfterPanel.current = false;
  }

  function openTactics() {
    resumeAfterPanel.current = playing;
    setPlaying(false);
    setDraftFormation(liveFormation);
    setDraftTactics(liveTactics);
    setDraftManagedLineup(liveLineups[managedSide]);
    setManagementError("");
    setActivePanel("tactics");
  }

  function movePlayerToTacticalSlot(slotIndex: number, playerName: string) {
    setDraftManagedLineup((current) => {
      const playerIndex = current.findIndex(
        (player) => player.name === playerName,
      );
      if (playerIndex < 0 || playerIndex === slotIndex) return current;
      const next = [...current];
      [next[playerIndex], next[slotIndex]] = [
        next[slotIndex],
        next[playerIndex],
      ];
      return next;
    });
  }

  function chooseDraftFormation(formation: string) {
    const selectablePlayers = draftManagedLineup.flatMap((player) => {
      const squadPlayer = squadPlayers.find(
        (candidate) => candidate.name === player.name,
      );
      return squadPlayer
        ? [
            {
              ...player,
              selection_key: squadPlayer.selection_key,
              skill: squadPlayer.skill,
            },
          ]
        : [];
    });
    const fitted = fitPlayersToFormation(selectablePlayers, formation);
    setDraftFormation(formation);
    if (fitted.length === draftManagedLineup.length) {
      setDraftManagedLineup(fitted);
    }
  }

  function lineupSelectionKeys(lineup: LineupPlayer[]): number[] {
    return lineup.flatMap((player) => {
      const selectionKey =
        player.selection_key ??
        squadPlayers.find((candidate) => candidate.name === player.name)
          ?.selection_key;
      return selectionKey === undefined ? [] : [selectionKey];
    });
  }

  async function applyTacticalChanges() {
    const slots = formationSlots(draftFormation);
    const revisedLineup = draftManagedLineup.map((player, index) => ({
      ...player,
      assigned_role: slots[index]?.role ?? player.position,
    }));
    const lineup = lineupSelectionKeys(revisedLineup);
    if (lineup.length !== 11 || report.fixture_index === undefined) {
      setManagementError(
        "The on-pitch team could not be matched to the squad.",
      );
      return;
    }
    setSavingManagement(true);
    setManagementError("");
    try {
      const confirmed = await onLiveManagementChange({
        operation: "set-formation",
        fixture_index: report.fixture_index,
        minute: action.minute,
        formation: draftFormation,
        lineup,
        tactics: draftTactics,
      });
      setLiveFormation(confirmed.formation);
      setLiveTactics(confirmed.tactics);
      setLiveLineups((current) => ({
        ...current,
        [managedSide]: confirmed.lineup,
      }));
      setDraftManagedLineup(confirmed.lineup);
      setNativeSubstitutionsUsed(confirmed.substitutions_used);
      {const active=new Set(confirmed.lineup.map(player=>player.selection_key));setAvailableSubs(substitutes.filter(player=>!active.has(player.selection_key)));}
      returnToMatch();
    } catch (error) {
      setManagementError(
        error instanceof Error ? error.message : "The tactical change failed.",
      );
    } finally {
      setSavingManagement(false);
    }
  }

  async function makeSubstitution() {
    if (!outgoing || !incoming || nativeSubstitutionsUsed >= substitutionLimit)
      return;
    const replacement = availableSubs.find(
      (player) => player.name === incoming,
    );
    if (!replacement) return;
    const revisedLineup = substitutePlaybackPlayer(
      liveLineups[managedSide],
      outgoing,
      replacement,
    );
    const lineup = lineupSelectionKeys(revisedLineup);
    const outgoingPlayer = onPitchPlayers.find(
      (player) => player.name === outgoing,
    );
    const incomingPlayer = substitutePlayers.find(
      (player) => player.name === incoming,
    );
    if (
      lineup.length !== 11 ||
      report.fixture_index === undefined ||
      !outgoingPlayer ||
      !incomingPlayer ||
      outgoingPlayer.selection_key < 0 ||
      incomingPlayer.selection_key < 0
    ) {
      setManagementError("The substitution could not be matched to the squad.");
      return;
    }
    setSavingManagement(true);
    setManagementError("");
    try {
      const confirmed = await onLiveManagementChange({
        operation: "substitution",
        fixture_index: report.fixture_index,
        minute: action.minute,
        formation: liveFormation,
        lineup,
        tactics: liveTactics,
        outgoing_player_key: outgoingPlayer.selection_key,
        incoming_player_key: incomingPlayer.selection_key,
      });
      setLiveLineups((currentLineups) => ({
        ...currentLineups,
        [managedSide]: confirmed.lineup,
      }));
      setLiveFormation(confirmed.formation);setDraftFormation(confirmed.formation);setLiveTactics(confirmed.tactics);setDraftTactics(confirmed.tactics);setDraftManagedLineup(confirmed.lineup);setNativeSubstitutionsUsed(confirmed.substitutions_used);
      {const active=new Set(confirmed.lineup.map(player=>player.selection_key));setAvailableSubs(substitutes.filter(player=>!active.has(player.selection_key)));}
      setSubstitutionLog((current) => [
        ...current,
        `${incoming} ON · ${outgoing} OFF`,
      ]);
      if (outgoing === injuryNotice?.playerName) {
        setInjuryNotice(null);
      }
      setOutgoing("");
      setIncoming("");
    } catch (error) {
      setManagementError(
        error instanceof Error ? error.message : "The substitution failed.",
      );
    } finally {
      setSavingManagement(false);
    }
  }

  if (finished) return null;

  if (!action || !motion)
    return (
      <div className="empty-state">NO PLAYABLE ACTIONS IN THIS REPORT</div>
    );

  const aggregateScore = report.aggregate_context
    ? {
        home: report.aggregate_context.first_leg_away + score.home,
        away: report.aggregate_context.first_leg_home + score.away,
      }
    : null;

  return (
    <section className="match-centre" aria-label="Full match player">
      <aside className="mobile-match-bar" aria-label="Mobile match controls">
        <div className="mobile-match-score">
          <span>{report.home_club}</span>
          <strong>
            {score.home}–{score.away} · {action.minute}'
          </strong>
          <span>{report.away_club}</span>
        </div>
        {activePanel ? (
          <button onClick={returnToMatch}>RETURN TO MATCH ▶</button>
        ) : (
          <>
            <button
              aria-label={
                playing ? "Pause match playback" : "Resume match playback"
              }
              onClick={() => setPlaying((value) => !value)}
            >
              {playing ? "Ⅱ PAUSE" : "▶ RESUME"}
            </button>
            <label>
              Speed{" "}
              <select
                aria-label="Mobile playback speed"
                value={speed}
                onChange={(event) => {
                  const next = ([1, ...speeds] as const).find(
                    (value) => value === Number(event.target.value),
                  );
                  if (next !== undefined) {
                    setSpeed(next);
                  }
                }}
              >
                {[1, ...speeds].map((value) => (
                  <option value={value} key={value}>
                    {value === 16 ? "MAX" : `${value}×`}
                  </option>
                ))}
              </select>
            </label>
          </>
        )}
      </aside>
      <header className="match-score">
        <div className="match-competition">
          <strong>{report.competition}</strong>
          <span aria-hidden="true">◆</span>
          <strong>
            {matchStageLabel(report.competition, report.competition_round)}
          </strong>
        </div>
        <span className="score-team home-team">
          <i
            className={`score-kit kit-${homeColours.pattern}`}
            style={kitStyle(homeColours)}
            aria-hidden="true"
          />
          {report.home_club}
        </span>
        <strong
          aria-label={`Score ${report.home_club} ${score.home}, ${report.away_club} ${score.away}`}
          aria-live="polite"
          className={`match-score-value ${isScoringOutcome(action.outcome) && outcomeRevealed ? "score-updated" : ""}`}
          role="status"
        >
          {score.home}–{score.away}
        </strong>
        <span className="score-team away-team">
          {report.away_club}
          <i
            className={`score-kit kit-${awayColours.pattern}`}
            style={kitStyle(awayColours)}
            aria-hidden="true"
          />
        </span>
        <time>{action.minute}&apos;</time>
        {aggregateScore && (
          <p className="live-aggregate">
            AGGREGATE · {aggregateScore.home}–{aggregateScore.away}
          </p>
        )}
      </header>

      {activePanel && (
        <section className="match-decision-panel" aria-label="Match paused">
          <header>
            <div>
              <small>MATCH PAUSED · {action.minute}&apos;</small>
              <h2>{activePanel === "tactics" ? "TACTICS" : "SUBSTITUTIONS"}</h2>
            </div>
            <button onClick={returnToMatch}>RETURN TO MATCH ▶</button>
          </header>
          {activePanel === "tactics" ? (
            <div className="match-tactics-panel">
              {injuryNotice && nativeSubstitutionsUsed >= substitutionLimit && (
                <p className="match-injury-alert" role="alert">
                  INJURY · {injuryNotice.playerName} cannot be replaced because
                  all three substitutions have been used. Reorganise the
                  available players below.
                </p>
              )}
              <label className="match-formation-control">
                FORMATION
                <select
                  aria-label="Live formation"
                  value={draftFormation}
                  onChange={(event) => chooseDraftFormation(event.target.value)}
                >
                  {matchFormations.map((formation) => (
                    <option key={formation} value={formation}>
                      {formation.endsWith("-standard")
                        ? formation.replace("-standard", " Standard")
                        : formation}
                    </option>
                  ))}
                </select>
              </label>
              <div className="match-team-tactics" aria-label="Team tactics">
                {tacticOptions.map((tactic) => (
                  <label key={tactic.key}>
                    {tactic.label.toUpperCase()}
                    <select
                      aria-label={`Live ${tactic.label.toLowerCase()} instruction`}
                      value={draftTactics[tactic.key]}
                      onChange={(event) =>
                        setDraftTactics({
                          ...draftTactics,
                          [tactic.key]: event.target.value,
                        })
                      }
                    >
                      {tactic.options.map(([value, label]) => (
                        <option key={value} value={value}>
                          {label}
                        </option>
                      ))}
                    </select>
                  </label>
                ))}
              </div>
              <div
                className="match-formation-board"
                aria-label={`${draftFormation} tactical position assignments`}
              >
                {formationSlots(draftFormation).map((slot, index) => (
                  <label
                    key={`${slot.shortRole}-${index}`}
                    style={
                      {
                        "--slot-x": `${slot.x}%`,
                        "--slot-y": `${slot.y}%`,
                      } as CSSProperties
                    }
                  >
                    <span>{slot.shortRole}</span>
                    <select
                      aria-label={`${slot.role} player`}
                      value={draftManagedLineup[index]?.name ?? ""}
                      onChange={(event) =>
                        movePlayerToTacticalSlot(index, event.target.value)
                      }
                    >
                      {draftManagedLineup.map((player) => (
                        <option key={player.name} value={player.name}>
                          {player.position} · {player.name}
                        </option>
                      ))}
                    </select>
                  </label>
                ))}
              </div>
              <button
                className="apply-live-tactics"
                disabled={savingManagement}
                onClick={applyTacticalChanges}
              >
                {savingManagement
                  ? "APPLYING CHANGES…"
                  : "APPLY CHANGES & RETURN TO MATCH"}
              </button>
              {managementError && (
                <p className="match-management-error" role="alert">
                  {managementError}
                </p>
              )}
            </div>
          ) : (
            <div className="match-subs-panel">
              {injuryNotice && (
                <p className="match-injury-alert" role="alert">
                  INJURY · {injuryNotice.message}{" "}
                  {nativeSubstitutionsUsed >= substitutionLimit
                    ? "All three substitutions have been used. Open tactics to reorganise the players who remain."
                    : "Select their replacement below."}
                </p>
              )}
              {injuryNotice && nativeSubstitutionsUsed >= substitutionLimit && (
                <button className="injury-open-tactics" onClick={openTactics}>
                  OPEN TACTICS TO REORGANISE
                </button>
              )}
              <p>
                {Math.max(0, substitutionLimit - nativeSubstitutionsUsed)}{" "}
                substitutions remaining
              </p>
              <label>
                POSITION FILTER
                <select
                  value={positionFilter}
                  onChange={(event) => setPositionFilter(event.target.value)}
                >
                  {squadFilters.map((filter) => (
                    <option key={filter}>{filter}</option>
                  ))}
                </select>
              </label>
              <span />
              <label>
                PLAYER OFF
                <select
                  value={outgoing}
                  onChange={(event) => setOutgoing(event.target.value)}
                >
                  <option value="">Choose player</option>
                  {orderSquad(
                    onPitchPlayers.filter((player) =>
                      matchesSquadFilter(player.position, positionFilter),
                    ),
                  ).map((player) => (
                    <option key={player.name} value={player.name}>
                      {player.position} · {player.name} · {player.skill}
                      {injuryNotice?.playerName === player.name
                        ? " · INJURED — REPLACE"
                        : ""}
                    </option>
                  ))}
                </select>
              </label>
              <label>
                PLAYER ON
                <select
                  value={incoming}
                  onChange={(event) => setIncoming(event.target.value)}
                >
                  <option value="">Choose substitute</option>
                  {orderSquad(
                    substitutePlayers.filter((player) =>
                      matchesSquadFilter(player.position, positionFilter),
                    ),
                  ).map((player) => (
                    <option key={player.name} value={player.name}>
                      {player.position} · {player.name} · {player.skill}
                    </option>
                  ))}
                </select>
              </label>
              <button
                disabled={
                  !outgoing ||
                  !incoming ||
                  savingManagement ||
                  nativeSubstitutionsUsed >= substitutionLimit ||
                  availableSubs.length === 0
                }
                onClick={makeSubstitution}
              >
                {savingManagement ? "CONFIRMING…" : "CONFIRM SUBSTITUTION"}
              </button>
              {managementError && (
                <p className="match-management-error" role="alert">
                  {managementError}
                </p>
              )}
              {substitutionLog.length > 0 && (
                <ol className="substitution-log">
                  {substitutionLog.map((change) => (
                    <li key={change}>{change}</li>
                  ))}
                </ol>
              )}
            </div>
          )}
        </section>
      )}

      {!textOnly && !activePanel && (
        <div
          className={`match-stage camera-${camera} player-style-${playerStyle} stadium-${stadium.size} ${isScoringOutcome(action.outcome) && outcomeRevealed ? "goal-scored" : ""} ${reducedMotion ? "motion-reduced" : ""}`}
          style={
            {
              "--camera-x": `${ballPoint?.x ?? motion.camera.x}%`,
              "--camera-y": `${ballPoint?.y ?? motion.camera.y}%`,
            } as CSSProperties
          }
          aria-label={`Pitch view. ${action.commentary}`}
        >
          {playerStyle === "retro" && (
            <RetroStadium
              stadium={stadium}
              homeColour={homeColours.primary}
              awayColour={awayColours.primary}
              excited={
                outcomeRevealed &&
                (isScoringOutcome(action.outcome) ||
                  action.importance === "critical")
              }
            />
          )}
          <div className="pixel-pitch">
            <span className="pitch-half" />
            <span className="centre-circle" />
            <span className="penalty-box home-box" />
            <span className="penalty-box away-box" />
            <span className="goal goal-home" aria-hidden="true" />
            <span className="goal goal-away" aria-hidden="true" />
            {(["home", "away"] as const).flatMap((side) =>
              liveLineups[side].map((player, index) => {
                const engineName = engineIdentityName(player);
                const active = engineName === action.player_name;
                const playerRole = player.assigned_role ?? player.position;
                const enginePlayer = enginePlayerPosition(
                  action,
                  side,
                  engineName,
                  playerRole,
                );
                const liveSlot =
                  side === managedSide
                    ? formationSlots(liveFormation)[index]
                    : null;
                const assignedRole =
                  liveSlot?.shortRole ??
                  enginePlayer?.assigned_role ??
                  (index === 0 ? "GK" : roleAbbreviation(playerRole));
                // A valid teamsheet always reserves its first slot for the
                // goalkeeper. Keep that invariant at the presentation edge as
                // well: older reports and in-progress substitutions can have
                // incomplete role/name metadata even though the engine frame
                // still contains the keeper.
                const isGoalkeeper = index === 0 || assignedRole === "GK";
                const colours = side === "home" ? homeColours : awayColours;
                const shootoutPoint = penaltyShootoutPlayerPosition(
                  action,
                  side,
                  engineName,
                  isGoalkeeper ? "Goalkeeper" : playerRole,
                  index,
                  visualProgress,
                  followsPenaltyKick,
                );
                const sameNameOccurrence = liveLineups[side]
                  .slice(0, index)
                  .filter((candidate) => candidate.name === player.name).length;
                const replayPlayerKey = frameIdentityKey(
                  report.frame_player_identities,
                  side,
                  player.name,
                  sameNameOccurrence,
                );
                const framePlayer = visualFrame?.players.find(
                  (candidate) =>
                    (replayPlayerKey !== undefined &&
                      candidate.player_key === replayPlayerKey) ||
                    (enginePlayer?.player_key !== undefined &&
                      candidate.player_key === enginePlayer.player_key) ||
                    (candidate.side === side &&
                      (candidate.player_name === player.name ||
                        candidate.player_name === engineName ||
                        (isGoalkeeper && candidate.assigned_role === "GK"))),
                );
                const enginePoint =
                  shootoutPoint ??
                  framePlayer ??
                  playerPitchPosition(
                    side,
                    engineName,
                    isGoalkeeper ? "Goalkeeper" : playerRole,
                    index,
                    action,
                  );
                let point = enginePoint;
                if (!visualFrame && !shootoutPoint && point) {
                  point = fallbackPlayerPosition(
                    point,
                    side,
                    active,
                    isGoalkeeper,
                    index,
                    action,
                    visualProgress,
                  );
                }
                if (
                  side === managedSide &&
                  liveSlot &&
                  enginePoint &&
                  !active &&
                  !action.outcome.startsWith("penalty")
                ) {
                  const anchor = playerPitchPosition(
                    side,
                    engineName,
                    liveSlot.role,
                    index,
                    { ...action, player_positions: undefined },
                  );
                  if (anchor) {
                    point = managedFormationPosition(enginePoint, anchor);
                  }
                }
                if (!point) return null;
                const receiving = engineName === action.secondary_player_name;
                const endsSwapped = [4, 5, 6, 8].includes(action.phase ?? 1);
                const facesRight = (side === "home") !== endsSwapped;
                return playerStyle === "retro" ? (
                  <RetroMatchPlayer
                    key={`${side}-${player.name}`}
                    playerName={player.name}
                    surname={playerSurname(player.name)}
                    role={assignedRole}
                    side={side}
                    actionSide={action.side}
                    x={point.x}
                    y={point.y}
                    fallbackFacing={retroFacingFromDegrees(
                      framePlayer?.facing ?? (facesRight ? 0 : 180),
                    )}
                    moving={
                      framePlayer?.moving ??
                      (!visualFrame && active && visualProgress < 1)
                    }
                    active={active}
                    receiving={receiving}
                    goalkeeper={isGoalkeeper}
                    kitPattern={colours.pattern}
                    kitStyle={kitStyle(colours, isGoalkeeper)}
                    playKind={playKind}
                    outcome={action.outcome}
                    penaltyMissType={action.penalty_miss_type}
                    outcomeRevealed={outcomeRevealed}
                    progress={visualProgress}
                    reducedMotion={reducedMotion}
                  />
                ) : (
                  <span
                    className={`match-player ${side} ${isGoalkeeper ? "goalkeeper" : `kit-${colours.pattern}`} ${active ? "active" : ""} ${receiving ? "receiving" : ""}`}
                    key={`${side}-${player.name}`}
                    title={`${player.name}, ${assignedRole}`}
                    aria-label={`${player.name}, ${assignedRole}${active ? ", active player" : ""}`}
                    style={
                      {
                        "--x": `${point.x}%`,
                        "--y": `${point.y}%`,
                        ...kitStyle(colours, isGoalkeeper),
                      } as CSSProperties
                    }
                  >
                    <i>{assignedRole}</i>
                    <small aria-hidden="true">
                      {playerSurname(player.name)}
                    </small>
                  </span>
                );
              }),
            )}
            {ballInFlight && trajectoryStart && ballPoint && (
              <svg
                className={`ball-trajectory ${playKind}`}
                viewBox="0 0 100 100"
                preserveAspectRatio="none"
                aria-hidden="true"
              >
                <line
                  x1={trajectoryStart.x}
                  y1={trajectoryStart.y}
                  x2={ballPoint.x}
                  y2={ballPoint.y}
                />
              </svg>
            )}
            <span
              className={`match-ball ${playKind} ${ballInFlight ? "in-flight" : "controlled"}`}
              style={
                {
                  "--x": `${ballPoint?.x ?? motion.ball.x}%`,
                  "--y": `${ballPoint?.y ?? motion.ball.y}%`,
                  "--ball-lift": `${Math.max(penaltyBallLift, Math.min(11, (visualFrame?.ball.z ?? 0) / 22))}px`,
                  "--ball-scale": `${1 + Math.min(0.22, Math.max(penaltyBallLift / 60, (visualFrame?.ball.z ?? 0) / 1100))}`,
                } as CSSProperties
              }
            >
              ●
            </span>
            <span className="official referee">REF</span>
            <span className="official assistant-one">FLAG</span>
            <span className="official assistant-two">FLAG</span>
          </div>
          {playerStyle === "retro" &&
            openPlayPenalty &&
            defendingGoalkeeper && (
              <RetroPenaltyCutaway
                action={action}
                progress={visualProgress}
                outcomeRevealed={outcomeRevealed}
                takerKitPattern={scoringColours.pattern}
                takerKitStyle={kitStyle(scoringColours)}
                goalkeeperKitPattern={defendingColours.pattern}
                goalkeeperKitStyle={kitStyle(defendingColours, true)}
                goalkeeperName={defendingGoalkeeper.name}
                night={stadium.night}
                reducedMotion={reducedMotion}
              />
            )}
          {showsRetroGoalCelebration && (
            <RetroGoalCelebration
              commentary={action.commentary}
              presentation={goalCelebrationPresentation(action.action_id)}
              side={action.side}
              players={celebratingPlayers}
              kitPattern={scoringColours.pattern}
              kitStyle={kitStyle(scoringColours)}
              primary={scoringColours.primary}
              secondary={scoringColours.secondary}
              shorts={scoringColours.shorts ?? scoringColours.secondary}
              homePrimary={homeColours.primary}
              homeSecondary={homeColours.secondary}
              awayPrimary={awayColours.primary}
              awaySecondary={awayColours.secondary}
              night={stadium.night}
              reducedMotion={reducedMotion}
            />
          )}
          {isScoringOutcome(action.outcome) && outcomeRevealed && (
            <div
              className={`goal-overlay ${showsRetroGoalCelebration ? "goal-overlay-celebration" : ""}`}
              role="status"
              aria-live="assertive"
            >
              <strong>GOAL!</strong>
            </div>
          )}
          {action.outcome.startsWith("penalty-kick-") && outcomeRevealed && (
            <div
              className="penalty-overlay"
              role="status"
              aria-live="assertive"
            >
              <small>
                {action.penalty_sudden_death
                  ? "SUDDEN DEATH"
                  : `PENALTY ${action.penalty_round}`}
              </small>
              <strong>{penaltyKickResultLabel(action)}</strong>
              <span>
                {report.home_club} {action.penalties_home}–
                {action.penalties_away} {report.away_club}
              </span>
            </div>
          )}
          <div className={`action-ribbon ${action.importance}`}>
            <strong>{playKind.toUpperCase()}</strong>
            {playKind === "pass" && action.secondary_player_name
              ? ` · ${action.player_name} → ${action.secondary_player_name}`
              : playKind === "pass" && actionPlayKind(action) === "shot"
                ? ` · ${action.player_name} RECEIVES`
                : ` · ${action.player_name} · ${motion.label.toUpperCase()}`}
          </div>
        </div>
      )}

      {!activePanel && (
        <div className="playback-controls" aria-label="Playback controls">
          <button onClick={() => setPlaying((value) => !value)}>
            {playing ? "Ⅱ PAUSE" : "▶ PLAY"}
          </button>
          {speeds.map((value) => (
            <button
              aria-pressed={speed === value}
              key={value}
              onClick={() => setSpeed(value)}
            >
              {value === 16 ? "MAX SPEED" : `${value}×`}
            </button>
          ))}
        </div>
      )}

      <div className="match-lower">
        <section className="live-commentary">
          <div className="commentary-tools">
            <strong>LIVE ACTION</strong>
            <label>
              IMPORTANCE
              <select
                value={filter}
                onChange={(event) =>
                  setFilter(event.target.value as typeof filter)
                }
              >
                <option value="all">All</option>
                <option value="promising">Promising+</option>
                <option value="major">Major+</option>
                <option value="critical">Critical</option>
              </select>
            </label>
          </div>
          <ol aria-live="polite" aria-atomic="true">
            {feed.map((item) => (
              <li className={item.importance} key={item.action_id}>
                <time>{item.minute}&apos;</time> {item.commentary}
              </li>
            ))}
          </ol>
        </section>
        <aside className="match-console" id="touchline-console">
          <strong>TOUCHLINE</strong>
          <p>Formation: {liveFormation.replace("-standard", "")}</p>
          <p>
            {tacticLabel("positioning", liveTactics.positioning)} ·{" "}
            {tacticLabel("possession", liveTactics.possession)}
          </p>
          {isManagedMatch && (
            <button onClick={openTactics}>OPEN TACTICS</button>
          )}
          <hr />
          <div id="match-team">
            <strong>TEAM / SUBSTITUTIONS</strong>
            <p>
              {nativeSubstitutionsUsed} of {substitutionLimit} substitutions
              used.
            </p>
            <button
              disabled={!isManagedMatch}
              onClick={() => {
                resumeAfterPanel.current = playing;
                setPlaying(false);
                setManagementError("");
                setActivePanel("subs");
              }}
            >
              MAKE SUBSTITUTION
            </button>
          </div>
          <hr />
          <button
            onClick={() => setCamera(camera === "whole" ? "follow" : "whole")}
          >
            CAMERA: {camera.toUpperCase()}
          </button>
          <button
            aria-pressed={playerStyle === "retro"}
            onClick={() =>
              setPlayerStyle(playerStyle === "retro" ? "classic" : "retro")
            }
          >
            PLAYERS: {playerStyle === "retro" ? "PIXEL" : "CLASSIC"}
          </button>
          <button
            aria-pressed={textOnly}
            onClick={() => setTextOnly(!textOnly)}
          >
            TEXT-ONLY {textOnly ? "ON" : "OFF"}
          </button>
          <button aria-pressed={effects} onClick={() => setEffects(!effects)}>
            EFFECTS {effects ? "ON" : "OFF"}
          </button>
          <button aria-pressed={crowd} onClick={() => setCrowd(!crowd)}>
            CROWD {crowd ? "ON" : "OFF"}
          </button>
          <button aria-pressed={music} onClick={() => setMusic(!music)}>
            MUSIC {music ? "ON" : "OFF"}
          </button>
        </aside>
      </div>
      <p className="sr-only" aria-live="polite">
        {action.minute} minutes. {action.commentary}. Score {score.home} to{" "}
        {score.away}.
      </p>
    </section>
  );
}

function kitStyle(colours: ClubColours, goalkeeper = false): CSSProperties {
  return {
    "--kit-primary": goalkeeper ? colours.goalkeeper : colours.primary,
    "--kit-secondary": goalkeeper ? "#F8F3D2" : colours.secondary,
    "--kit-shorts": goalkeeper
      ? colours.goalkeeper
      : (colours.shorts ?? colours.secondary),
    "--kit-accent": goalkeeper ? "#FFFFFF" : colours.accent,
  } as CSSProperties;
}

function roleAbbreviation(role: string): string {
  const normalized = role.toLowerCase();
  if (normalized.includes("goalkeeper")) return "GK";
  if (normalized.includes("left back")) return "LB";
  if (normalized.includes("right back")) return "RB";
  if (normalized.includes("centre back")) return "CB";
  if (normalized.includes("defensive midfield")) return "DM";
  if (normalized.includes("left midfield")) return "LM";
  if (normalized.includes("right midfield")) return "RM";
  if (normalized.includes("attacking midfield")) return "AM";
  if (normalized.includes("centre midfield")) return "CM";
  if (normalized.includes("left wing")) return "LW";
  if (normalized.includes("right wing")) return "RW";
  if (normalized.includes("centre forward")) return "CF";
  if (normalized.includes("striker")) return "ST";
  return role.slice(0, 2).toUpperCase();
}
