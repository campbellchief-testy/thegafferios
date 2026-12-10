import {
  decodeLocalSnapshot, decodeBackendLocalSnapshot, decodeBackendLocalAdvice, validateBackendLocalSelection, LocalGameError,
  type CareerID, type LocalDisposition, type LocalGamePlatform,
  type LocalLibrary, type LocalOrigin, type LocalPending, type LocalSnapshot, type LocalAdvice,
} from "./localGamePlatform";
import { tacticOptions, type TeamTactics } from "../game/teamTactics";

type Bridge = { version?: 1 | 2; request(message: Record<string, unknown>): Promise<unknown> };
type ObjectValue = Record<string, unknown>;
const object = (v: unknown): v is ObjectValue => v !== null && typeof v === "object" && !Array.isArray(v);
const exact = (v: ObjectValue, keys: readonly string[]) => Object.keys(v).length === keys.length && keys.every(k => Object.hasOwn(v, k));
const text = (v: unknown, limit = 4096): v is string => typeof v === "string" && v.length > 0 && new TextEncoder().encode(v).length <= limit;
const integer = (v: unknown, min = 0): v is number => typeof v === "number" && Number.isSafeInteger(v) && v >= min && v <= 9_007_199_254_740_991;
const uuid = (v: unknown): v is CareerID => typeof v === "string" && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(v);
const option = (v: unknown): v is string => text(v, 128) && /^[A-Za-z0-9._:-]+$/.test(v);
export const validNamedSaveName = (v: string) => text(v, 160) && Array.from(v).length <= 40;
const timestamp = (v: unknown): v is string => typeof v === "string" && /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$/.test(v) && Number.isFinite(Date.parse(v)) && new Date(Date.parse(v)).toISOString() === v;
function valid(ok: unknown): asserts ok { if (!ok) throw new LocalGameError("invalidResponse", "readUnavailable"); }
const libraryCaps = ["createCareer", "loadCareer", "resumeCurrent", "finishPending", "currentSave", "namedSaveSlots", "deleteCareer"];
const pendingActions = new Set([
  "loadLocalCareer", "deleteCareer", "nativeUncertain", "legacyAdoption", "incompatibleContext",
  ...["matchPresentation", "weeklyDue", "weeklyPresentation", "requiredChoices"].map(v => `required.${v}`),
  ...["createCareer", "playFirstFriendly", "playNextFriendly", "processWeekly", "renewPlayer", "releasePlayer", "signTrialist", "retainTrialist", "releaseTrialist", "saveCareer", "reviewOffers", "acknowledgeWeekly"].map(v => `game.${v}`),
]);
/** New protocol has truthful backend pending families, independent of the historical local pending decoder. */
export function decodeBackendLocalLibrary(value: unknown, version: 1 | 2 = 1): LocalLibrary {
  valid(object(value) && exact(value, ["schemaVersion", "accountRevision", "nativeAccountEpoch", "viewEpoch", "draftScope", "credits", "careers", "currentCareerID", "pendingAction", "setup", "capabilities"]));
  valid(value.schemaVersion === version && integer(value.accountRevision, 1) && text(value.nativeAccountEpoch, 128) && text(value.viewEpoch, 128) && typeof value.draftScope === "string" && /^[0-9a-f]{64}$/.test(value.draftScope));
  valid(object(value.credits) && exact(value.credits, ["balance", "unlimited"]) && integer(value.credits.balance) && value.credits.unlimited === false);
  valid(Array.isArray(value.careers) && value.careers.length <= 1024);
  const ids = new Set<string>();
  for (const c of value.careers) {
    valid(object(c));
    const keys = ["id", "name", "clubName", "season", "displayedWeek", "careerBlobRevision", ...(version === 2 && Object.hasOwn(c, "namedSaveSlots") ? ["namedSaveSlots"] : [])];
    valid(exact(c, keys) && uuid(c.id) && !ids.has(c.id) && text(c.name, 128) && text(c.clubName) && integer(c.season, 1) && integer(c.displayedWeek, 1) && integer(c.careerBlobRevision, 1) && c.careerBlobRevision <= value.accountRevision);
    if (version === 2 && Object.hasOwn(c, "namedSaveSlots")) valid(Array.isArray(c.namedSaveSlots) && c.namedSaveSlots.length <= 5 && c.namedSaveSlots.every(slot => object(slot) && exact(slot, ["name", "savedAt"]) && text(slot.name, 160) && Array.from(slot.name as string).length <= 40 && timestamp(slot.savedAt)) && new Set(c.namedSaveSlots.map(slot => (slot as ObjectValue).name)).size === c.namedSaveSlots.length);
    ids.add(c.id);
  }
  valid(value.currentCareerID === null || (uuid(value.currentCareerID) && ids.has(value.currentCareerID)));
  const p = value.pendingAction;
  valid(backendPending(p, version));
  const caps = value.capabilities;
  valid(object(caps) && exact(caps, libraryCaps) && Object.values(caps).every(v => typeof v === "boolean") && (version === 2 || (caps.namedSaveSlots === false && caps.deleteCareer === false)) && caps.finishPending === Boolean((p as LocalPending | null)?.canFinish));
  if (version === 2 && caps.namedSaveSlots) valid(value.careers.every(c => object(c) && Object.hasOwn(c, "namedSaveSlots")));
  valid(!p || Object.entries(caps).every(([k, v]) => k === "resumeCurrent" || k === "finishPending" || v === false));
  valid(!caps.resumeCurrent || value.currentCareerID !== null);
  const setup = value.setup;
  valid(object(setup) && exact(setup, ["countryOptions", "clubOptions"]) && Array.isArray(setup.countryOptions) && setup.countryOptions.length <= 1024 && Array.isArray(setup.clubOptions) && setup.clubOptions.length <= 1024);
  const countries = new Set<string>(), clubs = new Set<string>();
  for (const c of setup.countryOptions) {
    valid(object(c) && exact(c, ["optionID", "label", "code", "playable"]) && option(c.optionID) && !countries.has(c.optionID) && text(c.label) && text(c.code, 16) && typeof c.playable === "boolean");
    countries.add(c.optionID);
  }
  for (const c of setup.clubOptions) {
    valid(object(c) && exact(c, ["optionID", "label", "division", "countryOptionID", "playable", "kind"]) && option(c.optionID) && !clubs.has(c.optionID) && text(c.label) && text(c.division) && typeof c.playable === "boolean" && ["club", "customName"].includes(String(c.kind)) && (c.kind === "customName" ? c.countryOptionID === null : typeof c.countryOptionID === "string" && countries.has(c.countryOptionID)));
    clubs.add(c.optionID);
  }
  return value as LocalLibrary;
}
function backendPending(p: unknown, version: 1 | 2): boolean {
  return p === null || (object(p) && exact(p, ["action", "compatibility", "canFinish"]) && typeof p.action === "string" && pendingActions.has(p.action) && (version === 1 || !p.action.startsWith("required.")) && ["compatible", "incompatible", "unavailable"].includes(String(p.compatibility)) && typeof p.canFinish === "boolean" && (!p.canFinish || p.compatibility === "compatible"));
}
export function backendLocalBridge(value: unknown): Bridge | null {
  return object(value) && exact(value, ["version", "request"]) && (value.version === 1 || value.version === 2) && typeof value.request === "function" ? value as unknown as Bridge : null;
}
const errorCodes: Record<LocalDisposition, readonly string[]> = {
  rejectedBeforeAcceptance: ["invalidRequest", "unsupportedSchema", "unsupportedAction", "invalidSetupOption", "invalidSelection", "invalidTerms", "unsupportedProgression", "staleRevision", "busy", "insufficientCredits", "unknownCareer", "noCurrentCareer", "pendingAction", "unsupportedSize", "domainRejected", "retainedArchive", "appleSignInCancelled", "appleSignInUnavailable"],
  outcomeUnknown: ["persistenceUnknown"],
  readUnavailable: ["protectedDataUnavailable", "claimUnavailable", "corruptStore", "uninitializedStore", "busy", "staleRevision", "noCurrentCareer", "projectionUnavailable", "incompatibleRecovery", "recoveryFailed"],
  snapshotUnavailable: ["projectionUnavailable", "protectedDataUnavailable", "staleRevision"],
  recoveryUnavailable: ["incompatibleRecovery", "recoveryFailed", "corruptStore", "protectedDataUnavailable", "claimUnavailable"],
  contextInvalid: ["contextInvalid", "nativeIdentityRequired"],
};
function wireError(value: ObjectValue): LocalGameError | null {
  if (!Object.hasOwn(value, "error")) return null;
  valid(exact(value, ["kind", "error"]) && object(value.error) && exact(value.error, ["code", "disposition"]));
  const e = value.error, d = e.disposition as LocalDisposition;
  valid(Object.hasOwn(errorCodes, d) && typeof e.code === "string" && errorCodes[d].includes(e.code));
  valid(value.kind === (d === "rejectedBeforeAcceptance" ? d : d === "outcomeUnknown" ? d : "unavailableRead"));
  return new LocalGameError(e.code, d);
}

/** Transport state is not transaction authority. Only explicit original recovery can release an unknown write. */
export function createBackendLocalGamePlatform(bridge: Bridge, onContextInvalid: () => void = () => {}): LocalGamePlatform {
  const version = bridge.version === 2 ? 2 : 1;
  let lastSnapshot: LocalSnapshot | undefined;
  let bound: { origin: LocalOrigin; draftScope: string } | undefined;
  let invalid = false, busy = false, unknownWrite = false, refreshRequired = false, revision = 0;
  const blobRevisions = new Map<string, number>();
  const reject = (code = "invalidRequest", disposition: LocalDisposition = "rejectedBeforeAcceptance"): never => { throw new LocalGameError(code, disposition); };
  const input = (ok: unknown) => { if (!ok) reject(); };
  const checkOrigin = (origin?: LocalOrigin) => {
    if (invalid) reject("contextInvalid", "contextInvalid");
    if (origin) input(exact(origin, ["expectedNativeAccountEpoch", "expectedViewEpoch"]) && text(origin.expectedNativeAccountEpoch, 128) && text(origin.expectedViewEpoch, 128));
    if (bound && (!origin || origin.expectedNativeAccountEpoch !== bound.origin.expectedNativeAccountEpoch || origin.expectedViewEpoch !== bound.origin.expectedViewEpoch)) reject("contextInvalid", "contextInvalid");
  };
  async function perform(action: string, origin: LocalOrigin | undefined, args: ObjectValue = {}): Promise<LocalLibrary | LocalSnapshot | LocalAdvice> {
    checkOrigin(origin);
    const read = action === "localLibrary" || action === "resumeLocalCareer" || action === "localTeamAdvice", finish = action === "finishLocalPendingAction";
    if (!origin && (bound || action !== "localLibrary")) reject();
    if (busy) reject("busy");
    if (!read && !finish && (unknownWrite || refreshRequired)) reject("pendingAction");
    const message = { action, ...origin, ...args };
    input(new TextEncoder().encode(JSON.stringify(message)).length <= 32768);
    busy = true;
    let receivedFixedFailure = false;
    try {
      const wire = await bridge.request(message);
      valid(object(wire));
      const failure = wireError(wire);
      if (failure) {
        receivedFixedFailure = true;
        if (failure.disposition === "outcomeUnknown") unknownWrite = true;
        if (failure.disposition === "snapshotUnavailable") {
          refreshRequired = true;
          if (finish) unknownWrite = false; // Fixed original recovery proved a commit, only its view is missing.
        }
        throw failure;
      }
      valid(exact(wire, ["kind", "value"]));
      const value = wire.kind === "library" ? decodeBackendLocalLibrary(wire.value, version) : wire.kind === "snapshot" ? (version === 2 ? decodeBackendLocalSnapshot(wire.value, p => backendPending(p, 2)) : decodeLocalSnapshot(wire.value)) : wire.kind === "advice" && version === 2 ? decodeBackendLocalAdvice(wire.value) : reject("invalidResponse", "readUnavailable");
      valid(action === "localLibrary" || action === "deleteLocalCareer" ? wire.kind === "library" : action === "localTeamAdvice" ? wire.kind === "advice" : action === "resumeLocalCareer" || action === "finishLocalPendingAction" ? wire.kind === "library" || wire.kind === "snapshot" : wire.kind === "snapshot");
      const expectedCareer = args.careerID ?? args.ownedCareerID;
      if (expectedCareer !== undefined && wire.kind === "advice") valid((value as LocalAdvice).careerID === expectedCareer);
      if (wire.kind === "snapshot") {
        const s = value as LocalSnapshot;
        if (version === 1) valid(s.continuation === "office" && s.pendingAction === null && s.presentation === null && Object.entries(s.capabilities).every(([k, v]) => k === "currentSave" || v === false));
        if (expectedCareer !== undefined) valid(s.career.id === expectedCareer);
        if (action === "loadLocalCareer") valid(s.career.id === args.ownedCareerID);
        if (action === "saveLocalCareer") valid(s.career.id === args.careerID);
      }
      if (action === "deleteLocalCareer" && wire.kind === "library") valid(!(value as LocalLibrary).careers.some(c => c.id === expectedCareer));
      const expected = bound?.origin ?? origin;
      if (expected && (value.nativeAccountEpoch !== expected.expectedNativeAccountEpoch || value.viewEpoch !== expected.expectedViewEpoch)) reject("contextInvalid", "contextInvalid");
      if (bound && value.draftScope !== bound.draftScope) reject("contextInvalid", "contextInvalid");
      valid(value.accountRevision >= revision);
      const refs = "careers" in value ? value.careers.map(c => [c.id, c.careerBlobRevision] as const) : "career" in value ? [[value.career.id, value.careerBlobRevision] as const] : [[value.careerID, value.careerBlobRevision] as const];
      for (const [id, r] of refs) valid(r >= (blobRevisions.get(id) ?? 0));
      for (const [id, r] of refs) blobRevisions.set(id, r);
      bound = { origin: { expectedNativeAccountEpoch: value.nativeAccountEpoch, expectedViewEpoch: value.viewEpoch }, draftScope: value.draftScope };
      revision = value.accountRevision;
      if (wire.kind === "snapshot") lastSnapshot = value as LocalSnapshot;
      if (read) refreshRequired = false; // A read never releases unknownWrite or substitutes for original recovery.
      if (finish) { unknownWrite = false; refreshRequired = false; }
      return value;
    } catch (e) {
      if (!read && !receivedFixedFailure) unknownWrite = true;
      if (e instanceof LocalGameError) {
        if (e.disposition === "contextInvalid") { invalid = true; onContextInvalid(); throw e; }
        if (!read && !receivedFixedFailure) throw new LocalGameError("persistenceUnknown", "outcomeUnknown");
        throw e;
      }
      throw new LocalGameError(!read ? "persistenceUnknown" : "projectionUnavailable", !read ? "outcomeUnknown" : "readUnavailable");
    } finally { busy = false; }
  }
  const snap = async (action: string, origin: LocalOrigin, args: ObjectValue) => await perform(action, origin, args) as LocalSnapshot;
  const currentArgs = (id: CareerID, r: number) => { input(uuid(id) && integer(r, 1)); return { careerID: id, expectedAccountRevision: r }; };
  const unsupported = async (): Promise<never> => reject("unsupportedProgression");
  function general(action: string, origin: LocalOrigin, id: CareerID, r: number, args: ObjectValue = {}) { if (version !== 2) return unsupported(); return snap(action, origin, { ...currentArgs(id, r), ...args }); }
  function trial(action: string, origin: LocalOrigin, id: CareerID, r: number, trialistKey: string) { input(/^[A-Za-z0-9._-]{1,50}$/.test(trialistKey)); return general(action, origin, id, r, { trialistKey }); }
  function selection(action: string, origin: LocalOrigin, id: CareerID, r: number, selectionKey: number) { input(integer(selectionKey)); return general(action, origin, id, r, { selectionKey }); }
  function shortlist(action: string, origin: LocalOrigin, id: CareerID, r: number, shortlistKey: string) {
    const player=/^player-(0|[1-9][0-9]*)$/.test(shortlistKey) && Number.isSafeInteger(Number(shortlistKey.slice(7)));
    input(player || (shortlistKey.startsWith("free-") && text(shortlistKey,4096) && shortlistKey.length>5));return general(action,origin,id,r,{shortlistKey});
  }
  function offer(action: string, origin: LocalOrigin, id: CareerID, r: number, offerKey: string) {input(/^[A-Za-z0-9._-]{1,50}$/.test(offerKey));return general(action,origin,id,r,{offerKey});}
  function employmentID(value:string){input(/^[A-Za-z0-9._-]{1,128}$/.test(value));return value;}
  const bounded = (value: number, minimum = 0) => integer(value, minimum) && value <= 1_000_000_000_000;
  const role = (value: string) => ["Key player", "First team", "Squad player", "Prospect"].includes(value);
  const position = (value: string) => ["Goalkeeper","Left back","Right back","Centre back","Left midfield","Centre midfield","Defensive midfield","Attacking midfield","Right midfield","Left wing","Right wing","Centre forward","Striker"].includes(value);
  const liveFormations=["4-4-2","4-4-2-standard","4-4-2-diamond","4-4-2-wingers","4-4-2-cf","4-4-2-dm","4-4-2-am","4-3-3","3-4-3-standard","3-4-3-diamond","3-5-2","3-5-2-cf","4-5-1","4-2-3-1","4-2-3-1-cf","4-3-2-1","4-3-2-1-cf","5-3-2","5-4-1"];
  function live(fixtureIndex:number,minute:number,formation:string,lineup:number[],tactics:TeamTactics){const keys=tacticOptions.map(item=>item.key);input(integer(fixtureIndex,-4)&&integer(minute)&&minute<=120&&liveFormations.includes(formation)&&Array.isArray(lineup)&&lineup.length===11&&new Set(lineup).size===11&&lineup.every(value=>integer(value)&&value<=(Number.MAX_SAFE_INTEGER-11)/37)&&object(tactics)&&exact(tactics,keys)&&tacticOptions.every(item=>item.options.some(([value])=>value===tactics[item.key])));return {fixtureIndex,minute,formation,lineup,tactics};}
  return {
    localLibrary: async (origin?: LocalOrigin) => await perform("localLibrary", origin) as LocalLibrary,
    resumeLocalCareer: async (origin: LocalOrigin) => await perform("resumeLocalCareer", origin) as LocalSnapshot | LocalLibrary,
    createLocalCareer: async (origin, args) => {
      input(exact(args, ["expectedAccountRevision", "careerName", "clubOptionID", "countryOptionID", ...(Object.hasOwn(args, "customClubName") ? ["customClubName"] : [])]) && integer(args.expectedAccountRevision, 1) && text(args.careerName, 128) && args.careerName.trim().length > 0 && option(args.clubOptionID) && option(args.countryOptionID) && (args.customClubName === undefined || (text(args.customClubName, 128) && args.customClubName.trim().length > 0)));
      return snap("createLocalCareer", origin, args);
    },
    loadLocalCareer: (origin, r, id) => { input(integer(r, 1) && uuid(id)); return snap("loadLocalCareer", origin, { expectedAccountRevision: r, ownedCareerID: id }); },
    saveLocalCareer: (origin, id, r) => snap("saveLocalCareer", origin, currentArgs(id, r)),
    finishLocalPendingAction: async (origin, r) => { input(integer(r, 1)); return await perform("finishLocalPendingAction", origin, { expectedAccountRevision: r }) as LocalSnapshot | LocalLibrary; },
    localTeamAdvice: async (origin, id, r, formation) => { if (version !== 2) return unsupported(); input(text(formation, 128)); return await perform("localTeamAdvice", origin, { ...currentArgs(id, r), formation }) as LocalAdvice; },
    playLocalFirstFriendly: unsupported, playLocalNextFriendly: unsupported,
    processLocalWeekly: (origin, id, r) => general("processLocalWeekly", origin, id, r),
    acknowledgeLocalWeekly: (origin, id, r) => general("acknowledgeLocalWeekly", origin, id, r),
    renewLocalExpiredPlayer: (origin, id, r, selectionKey, weeklyWageMinorUnits, years, signingFeeMinorUnits) => { input(integer(selectionKey) && integer(weeklyWageMinorUnits, 1) && integer(years, 1) && years <= 5 && integer(signingFeeMinorUnits)); return general("renewLocalExpiredPlayer", origin, id, r, { selectionKey, weeklyWageMinorUnits, years, signingFeeMinorUnits }); },
    releaseLocalExpiredPlayer: (origin, id, r, selectionKey) => { input(integer(selectionKey)); return general("releaseLocalExpiredPlayer", origin, id, r, { selectionKey }); },
    signLocalTrialist: (origin, id, r, trialistKey) => trial("signLocalTrialist", origin, id, r, trialistKey),
    retainLocalTrialist: (origin, id, r, trialistKey) => trial("retainLocalTrialist", origin, id, r, trialistKey),
    releaseLocalTrialist: (origin, id, r, trialistKey) => trial("releaseLocalTrialist", origin, id, r, trialistKey),
    keepLocalOffersOpen: (origin, id, r) => general("keepLocalOffersOpen", origin, id, r),
    nativeSignIn: unsupported, nativeSignOut: unsupported,
    ...(version === 2 ? {
      saveLocalNamedSlot: (origin: LocalOrigin, id: CareerID, r: number, slotName: string) => { input(validNamedSaveName(slotName)); return snap("saveLocalNamedSlot", origin, { ...currentArgs(id, r), slotName }); },
      deleteLocalCareer: async (origin: LocalOrigin, id: CareerID, r: number) => await perform("deleteLocalCareer", origin, currentArgs(id, r)) as LocalLibrary,
      listLocalPlayer:(origin:LocalOrigin,id:CareerID,r:number,key:number)=>selection("listLocalPlayer",origin,id,r,key),
      withdrawLocalPlayerListing:(origin:LocalOrigin,id:CareerID,r:number,key:number)=>selection("withdrawLocalPlayerListing",origin,id,r,key),
      shortlistLocalPlayer:(origin:LocalOrigin,id:CareerID,r:number,key:string)=>shortlist("shortlistLocalPlayer",origin,id,r,key),
      removeLocalShortlistPlayer:(origin:LocalOrigin,id:CareerID,r:number,key:string)=>shortlist("removeLocalShortlistPlayer",origin,id,r,key),
      acceptLocalIncomingOffer:(origin:LocalOrigin,id:CareerID,r:number,key:string)=>offer("acceptLocalIncomingOffer",origin,id,r,key),
      rejectLocalIncomingOffer:(origin:LocalOrigin,id:CareerID,r:number,key:string)=>offer("rejectLocalIncomingOffer",origin,id,r,key),
      moveLocalPlayerToReserves:(origin:LocalOrigin,id:CareerID,r:number,key:number)=>selection("moveLocalPlayerToReserves",origin,id,r,key),
      moveLocalPlayerToMainSquad:(origin:LocalOrigin,id:CareerID,r:number,key:number)=>selection("moveLocalPlayerToMainSquad",origin,id,r,key),
      submitLocalTransferBid:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number,amountMinorUnits:number)=>{input(bounded(selectionKey)&&bounded(amountMinorUnits,1));return general("submitLocalTransferBid",origin,id,r,{selectionKey,amountMinorUnits});},
      offerLocalTransferContract:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number,weeklyWageMinorUnits:number,years:number,signingFeeMinorUnits:number,agentFeeMinorUnits:number,promisedRole:string)=>{input(bounded(selectionKey)&&bounded(weeklyWageMinorUnits,1)&&bounded(years,1)&&years<=5&&bounded(signingFeeMinorUnits)&&bounded(agentFeeMinorUnits)&&role(promisedRole));return general("offerLocalTransferContract",origin,id,r,{selectionKey,weeklyWageMinorUnits,years,signingFeeMinorUnits,agentFeeMinorUnits,promisedRole});},
      reopenLocalTransferContract:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number)=>{input(bounded(selectionKey));return general("reopenLocalTransferContract",origin,id,r,{selectionKey});},
      cancelLocalTransferContract:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number)=>{input(bounded(selectionKey));return general("cancelLocalTransferContract",origin,id,r,{selectionKey});},
      negotiateLocalFreeAgent:(origin:LocalOrigin,id:CareerID,r:number,freeAgentKey:string)=>{input(text(freeAgentKey,4096));return general("negotiateLocalFreeAgent",origin,id,r,{freeAgentKey});},
      offerLocalFreeAgentContract:(origin:LocalOrigin,id:CareerID,r:number,freeAgentKey:string,weeklyWageMinorUnits:number,years:number,signingFeeMinorUnits:number,agentFeeMinorUnits:number,promisedRole:string)=>{input(text(freeAgentKey,4096)&&bounded(weeklyWageMinorUnits,1)&&bounded(years,1)&&years<=5&&bounded(signingFeeMinorUnits)&&bounded(agentFeeMinorUnits)&&role(promisedRole));return general("offerLocalFreeAgentContract",origin,id,r,{freeAgentKey,weeklyWageMinorUnits,years,signingFeeMinorUnits,agentFeeMinorUnits,promisedRole});},
      reopenLocalFreeAgentContract:(origin:LocalOrigin,id:CareerID,r:number,freeAgentKey:string)=>{input(text(freeAgentKey,4096));return general("reopenLocalFreeAgentContract",origin,id,r,{freeAgentKey});},
      cancelLocalFreeAgentContract:(origin:LocalOrigin,id:CareerID,r:number,freeAgentKey:string)=>{input(text(freeAgentKey,4096));return general("cancelLocalFreeAgentContract",origin,id,r,{freeAgentKey});},
      renewLocalPlayer:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number,weeklyWageMinorUnits:number,years:number,signingFeeMinorUnits:number)=>{input(bounded(selectionKey)&&bounded(weeklyWageMinorUnits,1)&&bounded(years,1)&&years<=5&&bounded(signingFeeMinorUnits));return general("renewLocalPlayer",origin,id,r,{selectionKey,weeklyWageMinorUnits,years,signingFeeMinorUnits});},
      releaseLocalPlayer:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number)=>{input(bounded(selectionKey));return general("releaseLocalPlayer",origin,id,r,{selectionKey});},
      reallocateLocalWageBudget:(origin:LocalOrigin,id:CareerID,r:number)=>general("reallocateLocalWageBudget",origin,id,r),
      allocateLocalBudget:(origin:LocalOrigin,id:CareerID,r:number,allocationDirection:"transfer-to-wage"|"wage-to-transfer",weeklyWageMinorUnits:number)=>{input(["transfer-to-wage","wage-to-transfer"].includes(allocationDirection)&&bounded(weeklyWageMinorUnits,1));return general("allocateLocalBudget",origin,id,r,{allocationDirection,weeklyWageMinorUnits});},
      addLocalTrialist:(origin:LocalOrigin,id:CareerID,r:number,positionValue:string,trialMatches:number)=>{input(position(positionValue)&&integer(trialMatches,1)&&trialMatches<=4);return general("addLocalTrialist",origin,id,r,{position:positionValue,trialMatches});},
      setLocalDevelopmentPlan:(origin:LocalOrigin,id:CareerID,r:number,selectionKey:number,positionValue:string,minutesGoal:number)=>{input(bounded(selectionKey)&&position(positionValue)&&integer(minutesGoal,90)&&minutesGoal<=6000);return general("setLocalDevelopmentPlan",origin,id,r,{selectionKey,position:positionValue,minutesGoal});},
      advanceLocalUnemployedWeek:(origin:LocalOrigin,id:CareerID,r:number)=>general("advanceLocalUnemployedWeek",origin,id,r),
      acknowledgeLocalAppointment:(origin:LocalOrigin,id:CareerID,r:number,appointmentID:string)=>general("acknowledgeLocalAppointment",origin,id,r,{appointmentID:employmentID(appointmentID)}),
      setLocalJobInterest:(origin:LocalOrigin,id:CareerID,r:number,consideringMoves:boolean)=>{input(typeof consideringMoves === "boolean");return general("setLocalJobInterest",origin,id,r,{consideringMoves});},
      applyLocalJob:(origin:LocalOrigin,id:CareerID,r:number,clubName:string)=>{input(text(clubName,4096)&&clubName.trim().length>0);return general("applyLocalJob",origin,id,r,{clubName});},
      respondLocalJobOffer:(origin:LocalOrigin,id:CareerID,r:number,offerID:string,accept:boolean)=>{input(typeof accept === "boolean");return general("respondLocalJobOffer",origin,id,r,{offerID:employmentID(offerID),accept});},
      respondLocalApproach:(origin:LocalOrigin,id:CareerID,r:number,approachID:string,accept:boolean)=>{input(typeof accept === "boolean");return general("respondLocalApproach",origin,id,r,{approachID:employmentID(approachID),accept});},
      requestLocalStadium:(origin:LocalOrigin,id:CareerID,r:number,capacity:number)=>{input(integer(capacity,1));return general("requestLocalStadium",origin,id,r,{capacity});},
      setLocalLiveFormation:(origin:LocalOrigin,id:CareerID,r:number,fixtureIndex:number,minute:number,formation:string,lineup:number[],tactics:TeamTactics)=>general("setLocalLiveFormation",origin,id,r,live(fixtureIndex,minute,formation,lineup,tactics)),
      makeLocalLiveSubstitution:(origin:LocalOrigin,id:CareerID,r:number,fixtureIndex:number,minute:number,formation:string,lineup:number[],tactics:TeamTactics,outgoingPlayerKey:number,incomingPlayerKey:number)=>{input(integer(outgoingPlayerKey)&&integer(incomingPlayerKey)&&outgoingPlayerKey!==incomingPlayerKey);return general("makeLocalLiveSubstitution",origin,id,r,{...live(fixtureIndex,minute,formation,lineup,tactics),outgoingPlayerKey,incomingPlayerKey});},
      playLocalMatch: (origin: LocalOrigin, id: CareerID, r: number, fixtureIndex: number, selection: import("./localGamePlatform").LocalSelection, playbackMode: string) => {
        input(integer(fixtureIndex, -4) && ["full", "key-actions", "critical-only", "instant"].includes(playbackMode));
        const source = lastSnapshot, fixture = source?.football.fixtures.find(f => f.fixture_index === fixtureIndex);
        const neutral = source?.schemaVersion === 2 && source.career.id === id && source.accountRevision === r && source.capabilities.playMatch && fixture?.watchable_final === true && fixture.playable !== false && fixture.home_goals === null && ![fixture.home_club, fixture.away_club].includes(source.career.club_name);
        try { validateBackendLocalSelection(selection, !neutral); }
        catch { reject("invalidSelection"); }
        return general("playLocalMatch", origin, id, r, { fixtureIndex, selection, playbackMode });
      },
      advanceLocalPreseasonWeek: (origin: LocalOrigin, id: CareerID, r: number) => general("advanceLocalPreseasonWeek", origin, id, r),
    } : {}),
  };
}
