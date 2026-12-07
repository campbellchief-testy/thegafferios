// Generated from web/docs/The_Gaffer_User_Manual.md. Do not edit directly.
export type ManualTopic = {
  title: string;
  paragraphs: string[];
  bullets: string[];
};
export type ManualSection = {
  id: string;
  title: string;
  topics: ManualTopic[];
};

export const manualSections: ManualSection[] = [
  {
    id: "welcome-to-the-dugout",
    title: "Welcome to the Dugout",
    topics: [
      {
        title: "Overview",
        paragraphs: [
          "The Gaffer is a retro football management game about decisions, consequences and surviving the chairman. You select the side, shape tactics, manage transfers and contracts, control club finances and guide a career through league and cup football.",
        ],
        bullets: [],
      },
      {
        title: "The weekly rhythm",
        paragraphs: [],
        bullets: [
          "Use Continue to move to the next required decision, negotiation or fixture.",
          "Prepare the team, review fitness and confidence, then play the match.",
          "Read the newspaper and the assistant's squad report, then attend to any remaining club decisions before returning to the office.",
          "Important decisions interrupt Continue so they cannot be accidentally skipped.",
        ],
      },
      {
        title: "Controls",
        paragraphs: [],
        bullets: [
          "Use the numbered menu shortcuts or click a menu option.",
          "Press Escape to return to the save room when no match is in progress.",
          "During a match, club navigation is locked. Only the live match, tactics and substitution controls remain available.",
        ],
      },
    ],
  },
  {
    id: "starting-and-saving",
    title: "Starting and Saving",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Starting a career",
        paragraphs: [
          "Choose Quick Start for an assigned Premier League club, or select a league and club yourself. The club's reputation and status influence expectations, finances and which players are willing to join.",
        ],
        bullets: [],
      },
      {
        title: "Saved games",
        paragraphs: [
          "If a server response cannot be confirmed, use **Refresh Saved Career** before trying another instruction. This checks the saved state without charging a load credit or resubmitting the previous action. Check fixtures and contracts afterwards: the action may already have been saved.",
        ],
        bullets: [
          "Each account has its own private saved careers.",
          "Loading a saved career consumes one load game credit unless the account has unlimited career loads. Manual saves and autosaves do not consume credits.",
          "Autosaves protect normal career progress without requiring a manual-save decision.",
          "Saved careers can be loaded or deleted from the save room.",
        ],
      },
      {
        title: "Access",
        paragraphs: [
          "Registration uses an email address and password. A new registration requires administrator approval before it can enter the game.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "the-manager's-office",
    title: "The Manager's Office",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Continue",
        paragraphs: [
          "When contracts expire or academy reviews are ready, Continue opens Club Decisions. Renewals and academy choices appear together. Make each offer, release, signing or retention explicitly; there is no automatic bulk acceptance. After a match, this single review screen covers both queues before the Office or season review.",
          "Continue takes you to the next meaningful task. Pending transfer decisions, contract negotiations, trialist reviews, job offers and the next match take priority over routine navigation.",
        ],
        bullets: [],
      },
      {
        title: "Main menu",
        paragraphs: [],
        bullets: [
          "Office summarises the club and the next required action.",
          "Squad shows every player, availability and season information.",
          "Pick Team controls the starting eleven, substitutes, formation and mentality.",
          "Tables and Fixtures cover competitions and the playing calendar.",
          "Report holds the current match report.",
          "Market covers transfers, contracts and offers.",
          "Finance covers the club's money and weekly movement.",
          "Career covers the board, manager, youth and stadium.",
          "Store contains save-credit and chairman options when commerce is enabled.",
        ],
      },
    ],
  },
  {
    id: "players-and-ratings",
    title: "Players and Ratings",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Qualitative ratings",
        paragraphs: [
          "Player ability is described with words rather than exposed numbers: None, Terrible, Bad, Not bad, Good, Very good, Excellent, Superb, Supremo and Ace. Individual skill bars show the relative strengths behind that overall description.",
        ],
        bullets: [],
      },
      {
        title: "Positions and suitability",
        paragraphs: [],
        bullets: [
          "Position shorthand includes GK, RB, LB, CB, DM, CM, AM, RM, LM, RW, LW, CF and ST.",
          "A player may be Natural, Accomplished, Competent, Makeshift or Unsuitable in an assigned role.",
          "Central midfielders can cover attacking or defensive midfield, while attacking and defensive midfielders can cover central midfield. Effectiveness depends on the player.",
          "In two-forward systems, centre forwards and strikers can fill either forward position naturally.",
        ],
      },
      {
        title: "Fitness and injuries",
        paragraphs: [
          "Fitness affects performance and injury risk. Resting a healthy player restores fitness; injured players must complete their recovery time. The assistant warns when selection creates a fitness risk.",
        ],
        bullets: [],
      },
      {
        title: "Form and confidence",
        paragraphs: [
          "Form reflects recent performance. Confidence moves with results and runs of results, affecting readiness and the player's observed rating. A notable win can transform a struggling dressing room quickly. Very high confidence can become complacency, so consult the assistant's assessment rather than assuming more confidence is always better.",
          "There are qualities in a dressing room that no ratings screen can fully capture. Adding an experienced player can help a side become more consistent, steady younger team-mates and avoid complacency when a good run begins to feel too easy. Some exceptional youngsters seem composed beyond their years. Equally, an otherwise ordinary veteran with one outstanding footballing quality can sometimes make everyone around them more dependable. The headline assessment does not always tell the whole story.",
        ],
        bullets: [],
      },
      {
        title: "Age and value",
        paragraphs: [
          "Squad and contract views show each player's age and current transfer value. Age, ability, potential, status and contract situation contribute to value.",
          "Elite ability attracts a growing market premium: Excellent players and the Superb, Supremo and Ace tiers above them are increasingly scarce and therefore valued more highly.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "selecting-the-team",
    title: "Selecting the Team",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Building the eleven",
        paragraphs: [
          "You can tap a player then a shirt, or tap a shirt then an available player. The selection guide names the current choice and explains the next step; Cancel Selection clears it. When placing a player, highlighted shirts also show a written fit label. Goalkeepers cannot be placed in outfield roles. To fill a substitute slot, choose the player first.",
        ],
        bullets: [
          "Drag a player by the handle in the squad rail onto an exact shirt or substitute slot. Starting players and substitutes can also be dragged to swap or reposition them.",
          "On touch devices or when using a keyboard, select a player and then select a highlighted shirt or substitute slot. This performs the same assignment without requiring a drag gesture.",
          "Choose Details beside a player to review the full match skill profile, fitness, confidence, suitability, age and value. The profile separates goalkeeping, defending, passing, attacking, heading and set-piece skills. Penalty taking, free-kick taking and penalty stopping affect those specialist situations.",
          "A player cannot occupy both the starting eleven and the bench.",
          "Five substitute places are available; only named substitutes can enter during the match.",
        ],
      },
      {
        title: "Assistant Team Advice",
        paragraphs: [
          "Assistant Team Advice picks your starting eleven and a balanced five-player bench from the available squad. It weighs role suitability, fitness and skill. You can adjust any of the assistant's choices.",
          "Open Why the Assistant Chose This XI to see the selected players' role suitability, fitness and skill alongside the strongest alternatives. If kick-off is blocked, the team screen names the empty role, unavailable player or misplaced goalkeeper.",
        ],
        bullets: [],
      },
      {
        title: "Formations and tactics",
        paragraphs: [
          "Available shapes include standard, diamond, winger, holding-midfielder, attacking-midfielder and centre-forward versions of 4-4-2; standard and diamond versions of 3-4-3; striker and centre-forward versions of 4-2-3-1, 4-3-2-1 and 3-5-2; plus 4-3-3, 4-5-1, 5-3-2 and 5-4-1. The two back-five shapes are defensive by nature. Formation changes the balance of defence, midfield and attack.",
          "Team tactics set seven paired instructions: push forward or stay back; keep the ball or pass quickly; long or short passes; go in hard or avoid injury; defend over the full or half pitch; use the offside trap or play safe; and mark man-to-man or zonally. In the selection dossier, an individual player can inherit each team instruction or receive a personal override. Save Draft retains the formation, team tactics and individual instructions on the current device.",
          "Instructions must suit both each other and the chosen shape. They are not a list of independent bonuses. For example, a 3-4-3 that stays back, keeps the ball and uses short passes can leave its front three isolated, producing sterile possession and fewer useful chances. A lone central forward may also struggle beneath repeated long balls, while a back three can be pulled apart by man marking or left exposed when it advances without a defensive midfielder. A team that stays back works best with half-pitch coverage and playing safe; full-pitch pressure and the offside trap support a side pushing forward. Reversing either pairing reduces effectiveness. A compact 5-3-2 or 5-4-1 strengthens a low block, but pushing the back five forward weakens its natural defensive shape and attacking support. Coherent tactics do not guarantee victory, but contradictory tactics can make good players and a strong formation perform badly.",
          "The game applies these relationships deterministically when it generates the match. The exact internal modifiers remain hidden; judge the system through the shape, assistant information, match action and results rather than searching for one universally best combination.",
          "After a match, the assistant's squad report compares your instructions with evidence such as possession, chances, discipline and offsides. It highlights what appeared to work and what may need reviewing. This is an assistant's opinion, not a perfect explanation of the match: staff can misread a performance, so compare the advice with what you watched and the wider run of results before changing a successful plan.",
          "The manager's office first-team summary brings the current formation, active tactical instructions, team value and broad unit ratings together in one retro-style panel.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "matchday",
    title: "Matchday",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Match preview",
        paragraphs: [
          "The newspaper-style preview compares the teams, recent form, expectations and the mood around the club. Displayed fractional odds are an assessment, not a guarantee.",
          "Choose Full Text or Instant Result on the team screen. Full Text shows the confirmed teamsheets before Start Match opens the live viewer. Instant Result takes you straight from the preview to a saved-result summary with the newspaper open by default. You can collapse the newspaper; statistics, player ratings and the assistant report remain optional expandable details. Continue once to handle accounts and required club decisions; the assistant report remains available from Report.",
          "When a compulsory final involves two other clubs, choose to watch it or simulate it. Simulation records the result and advances directly to the next match, decision or season review. You can watch the replay until you press Continue.",
        ],
        bullets: [],
      },
      {
        title: "The match viewer",
        paragraphs: [
          "On narrow screens, the score, match minute and playback controls remain in a bar at the bottom while you scroll. When a tactical or substitution panel is open, the bar offers Return to Match.",
        ],
        bullets: [
          "Players move through a full match timeline with detailed action commentary.",
          "Use Play for normal speed, or choose 2×, 3× or Max Speed.",
          "Goals pause the action briefly and display a retro GOAL announcement.",
          "Team colours identify each side beside the score. Clubs use traditional home colours and simplified documented away and third strips where available. The visiting side changes strip when colours clash; a contrasting fallback is used if the club’s alternatives still clash or are not documented.",
          "Tactics and substitutions pause play while changes are made.",
          "The live tactics panel can change formation, all seven team instructions and each player's position in the selected shape before play resumes.",
          "The current match is resolved by the server before its replay begins, so the confirmed pre-match formation and tactics determine the authoritative result. Live changes update the displayed and saved managed-team state, but do not rewrite actions that have already been generated.",
          "A managed-player injury pauses the match and opens substitutions with the injury identified. Each team may make no more than three substitutions. If all three have been used, the manager is notified and can open tactics to reorganise the available players.",
          "A match can contain no more than three injury events in total.",
        ],
      },
      {
        title: "Substitutions",
        paragraphs: [
          "Up to three changes may be made. Position suitability, skill, fitness and match circumstances determine how well the revised shape is represented. In the current batch match lifecycle, the result has already been resolved before playback, so a live substitution does not reroll completed or future replay actions.",
        ],
        bullets: [],
      },
      {
        title: "Full time",
        paragraphs: [
          "After a routine Full Text match, the full-time summary opens with the newspaper. Expand the match statistics, ratings, assistant's report or available standings when you want more detail. Continue once to process the week's accounts and move on to the office or any required club decisions. You can revisit the assistant's report from Report and find the latest transfer updates in Finance. Cup finals and season reviews can still have a separate report sequence.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "competitions",
    title: "Competitions",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "League football",
        paragraphs: [
          "League tables default to your division. Clubs are ranked by points, then goal difference, then goals scored. Every other league fixture on a completed matchday is calculated before the updated table and board assessment are shown.",
        ],
        bullets: [],
      },
      {
        title: "Pre-season",
        paragraphs: [
          "Four friendlies are played before league competition begins. Friendly results do not update league positions or trigger other league fixtures.",
          "Between seasons, the Continue button names each summer preseason training week as it comes up. Wait for each week to finish saving before advancing. Training weeks do not use load credits.",
        ],
        bullets: [],
      },
      {
        title: "Cup football",
        paragraphs: [],
        bullets: [
          "The FA Cup and League Cup are single-match knockout competitions with extra time and penalties when required.",
          "Opening-round matches are drawn at the start of the season. Each later round is scheduled only after the current round is complete.",
          "The League Cup final is scheduled for 1 March and the FA Cup final for 15 May.",
          "Both finals are shown in the match viewer even when your club is not involved.",
        ],
      },
    ],
  },
  {
    id: "transfers-and-contracts",
    title: "Transfers and Contracts",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Main and reserve squads",
        paragraphs: [
          "Your club can hold up to 35 players in total. Up to 25 can be in the main squad; the remainder can be kept in the Reserves. Open a player dossier from the Squad screen to move that player between the two squads. Reserve players remain contracted to the club but cannot be picked, placed on the bench or included by Auto Pick until you return them to the main squad. If the main squad is already at 25 when a signing is completed, the new player goes directly into the Reserves. If you are sacked or leave the club, all reserve players return to the former club's main squad.",
        ],
        bullets: [],
      },
      {
        title: "Finding players",
        paragraphs: [
          "Spending Power shows cash, transfer budget, reserved bids and available spending together in the market, contract talks and Finance. Available spending is the smaller of cash and transfer budget after reserved bids. A renewal forecast can match cash when cash is the tighter limit; the preview identifies the basis and shows both balances after its fee.",
          "Use **Add to shortlist** in Scouting, Listed or Free Agents to save up to six targets in the career. The Shortlist tab compares their role suitability, assessed fitness, upfront fees, wages, total contract commitment and remaining budgets. Each forecast considers one player at a time and accounts for transfer fees already reserved. Cash pays every upfront fee, including any free-agent compensation; the transfer budget pays ordinary transfer fees. Available spending is limited by both remaining cash and the transfer budget, after other bids are reserved. Estimates are labelled separately from known negotiation terms; fitness can be unassessed for free agents. Remove unavailable targets to free a place.",
          "Player listings and profiles show known signing restrictions before you bid or open talks. A comfortable wage demand does not mean the player is eligible to join. Reputation concerns are shown separately: they may complicate contract talks without preventing you from opening them. Conditions are checked again when you act.",
          "The Listed and Free Agent views show the club's available transfer budget, available weekly wage budget and pending transfer commitments. The listed-player view can be filtered by broad type and exact position and is ordered by position. View Player opens a dismissible dossier over either screen, showing skills, age, position and qualitative rating without internal numbers.",
        ],
        bullets: [],
      },
      {
        title: "Bids and sales",
        paragraphs: [],
        bullets: [
          "Set a transfer bid with the offer slider before submitting it.",
          "A bid can be no more than 75% above the player's current valuation. This ceiling applies to both your offers and bids generated by other clubs.",
          "Players under 18 cannot be approached with a transfer bid, transfer-listed or made the subject of an incoming transfer offer. They become eligible for the senior transfer market on their 18th birthday.",
          "Some players will refuse to join a rival. Deep rivals always refuse, while a small number of direct competitors at the same level are more protective—especially of strong young players. Direct competition means comparable club strength or being close together in the same league table, not merely sharing a division. A refusal is final for that player and club pairing.",
          "Clubs may accept, reject or continue considering an offer.",
          "Accepted bids move to personal contract negotiations before a player can join.",
          "The weekly transfer inbox groups incoming bids. **Keep offers open & return to office** lets you continue without agreeing a sale; the offers remain available in the Offers section. After you turn down a bid, similar bids for that player are held back for several matches. A substantially better offer can still arrive sooner.",
          "When an incoming offer for your player is accepted and completed, the player leaves the squad and the fee enters club finances.",
        ],
      },
      {
        title: "Contract negotiations",
        paragraphs: [
          "Use the wage, contract length and agent-fee controls to construct an offer. The suggested squad role reflects the strength of the players already covering the position, and you can change it before submitting. Offering below the player's demand makes acceptance less likely. Players over 30 may take a larger cut for regular first-team football. Reputation and division still matter. Ace and Supremo recruits look for top-flight football, and a Superb player may want a wage premium in the lower divisions.",
          "Free-agent wages are colour-coded against your available wage budget. Contract and unsuccessful bid responses appear in a short message that can be closed immediately. Cancel Deal ends pending talks and releases reserved transfer funds. Rebid Contract reopens rejected talks with higher demands.",
          "Free agents use the same personal-negotiation stage, including club-reputation concerns and the possibility that an exceptional agent fee may persuade a reluctant player. There is also an anti-shortcut rule: a free agent under 28 will refuse talks if his ability would make him the best player in your current squad. Players aged 28 or older are not subject to that restriction, but their financial demands and reputation concerns still apply.",
        ],
        bullets: [],
      },
      {
        title: "Existing contracts",
        paragraphs: [
          "The contracts view is ordered by position and shows position shorthand, age, value, wages, games remaining and squad role. Contract time advances after every match, so a deal can expire at any point in the season. Any player can be released immediately by paying every remaining weekly wage from the transfer budget; the confirmation screen shows the settlement and the cash and budget left before you agree. The release is blocked when the funds are unavailable, and a released player becomes a free agent. When one of your players reaches zero games, Continue directs you to an expiry alert where you can offer new terms or release the player. Renewals affect the wage budget and may be refused.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "finance-and-the-board",
    title: "Finance and the Board",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Club finances",
        paragraphs: [
          "Opening funds scale with the club's division and status. Player valuations and default transfer budgets use the expanded transfer-market scale, with legacy careers receiving a one-time positive cash and budget revaluation when first loaded. Weekly reports show income, wages and other movement before presenting the new balance. The finance screen lets you move funds between the transfer and weekly wage budgets for the weeks remaining in the season. The wage allowance can never be reduced below current payroll, and committed transfer funds cannot be moved. The manager's office also keeps the available transfer fund, current club balance and overdraft limit in view.",
          "Every club has an overdraft facility linked to its reputation, with a small amount of variation between clubs. Worldwide clubs receive a facility around £15m, continental clubs around £10m, national clubs around £7m and regional clubs around £2.5m; smaller clubs taper down to about £100k. While the facility is in use, the club pays 1.5% interest at each monthly finance checkpoint.",
          "If the managed club exceeds its overdraft limit, a transfer embargo begins and the chairman intervenes. Every senior player is transfer listed and incoming offers are accepted on the club's behalf until the balance returns within the facility. Players under 18 are protected from this intervention and cannot be listed or sold through it.",
          "The chairman reviews unstable finances at intervals of four to eight weeks. A cash contribution is possible when the balance is negative, with its likelihood and size influenced by the chairman's wealth, ambition and financial caution. The contribution appears in the weekly ledger; it is support rather than a guaranteed rescue.",
        ],
        bullets: [],
      },
      {
        title: "The chairman and board",
        paragraphs: [
          "The board records the objective, league position, recent league points and support change behind its latest assessment. Scheduled reviews show their date, and a dismissal keeps that evidence in the manager career record after you change clubs. A single win may delay a review without erasing the wider performance concerns.",
          "Every club begins with a distinct named chairman. Their profile ranges from mega rich to miserly and combines the club's reputation with their patience, ambition, prudence and youth focus. The board judges results against club status, league position and its objectives. Chairman patience affects how quickly poor performance becomes a warning or dismissal. Board confidence is separate from player confidence.",
          "When performance puts your job at risk, the newspaper says which week the board will review your position. A full vote of confidence can come shortly before that review. The board considers the wider record and recent results when making its decision.",
        ],
        bullets: [],
      },
      {
        title: "Chairman options",
        paragraphs: [
          "Unlocked chairman profiles can be reused and provide their stated cash injection when applied to a career. Available profiles range from a local car dealer through to a billionaire.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "career-development",
    title: "Career Development",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Manager career",
        paragraphs: [
          "After a new appointment, your assistant offers two recovery approaches using the available squad and the board objective: Stabilise First and Take the Initiative. Each shows its formation, tactical instructions, selected core and fitness or positional concerns. Apply either as a saved team draft, then review it in Team before playing. Applying a plan clears individual instructions. The briefing remains available in Manager during the appointment season and updates for your current squad. Suggestions do not guarantee results.",
          "Results, transfers, player development and infrastructure build the manager's reputation. Every club starts with a persistent named manager whose ability reflects the level of the job, while an unemployed pool waits for vacancies. When an AI manager is dismissed, that individual joins the available pool; replacement boards appoint a manager whose ability is appropriate for the club's current reputation. Vacancies, applications and approaches can create opportunities away from the current club. While employed, unsolicited approaches appear in the Office job inbox and do not interrupt Continue. In Manager, switch off Considering Moves This Season to stop new approaches until next season. Existing messages remain available; becoming unemployed reopens recovery opportunities.",
          "In Clubs, open another playable club and choose Apply for Role. You can apply even if the club has a manager. The club will either offer you the job or say it is not interested. An offer opens a Yes/No dialog: choose Yes to accept the job or No to stay where you are. Pending offers remain available when you reopen the save.",
        ],
        bullets: [],
      },
      {
        title: "Youth and stadium",
        paragraphs: [
          "The Youth section includes prospect development plans for your players aged 23 or younger. Choose a role focus and a competitive-minutes target. Minutes count from the plan’s creation, including substitute appearances and extra time, with progress reviewed after every four competitive club matches. Friendly minutes do not count. Editing a plan during the same season preserves its progress. Completed-season plans remain visible while the player stays at the club. Plans help you choose opportunities; they do not automatically retrain positions or grant skill bonuses.",
          "Youth intakes introduce prospects over time. From the reserve squad you can invite up to ten trialists aged 14–17, choose a position and arrange a trial lasting one to four matches. Trialists do not count towards the main-squad or overall squad limits until they sign a contract. You can register up to ten contracted under-18 players and release a youth player from the contracts screen when you need to free a place. After each match and its financial report, decide whether to continue the trial, release the player or offer youth terms. Trialists and contracted youth players reveal skill bars rather than an overall or potential rating.",
          "Any match time gives an under-18 player a strong development boost. Growth is limited by that player's hidden potential and cannot carry them beyond the Very good tier before their 18th birthday. Reserve players are not selected automatically for the first team.",
          "Ability follows a career curve rather than rising forever. Younger players generally perform below their eventual ceiling and need match involvement to turn potential into current ability. Outfield players normally reach their best years in their mid-twenties, while goalkeepers tend to peak later. Players can hold that level for several seasons, then gradually decline as they move beyond their peak. Potential is a ceiling, not a promise: age, position and opportunities all affect how much of it becomes useful on the pitch.",
          "Stadium and infrastructure projects require money and time but can strengthen the club beyond the current season.",
        ],
        bullets: [],
      },
      {
        title: "Season completion",
        paragraphs: [
          "After the European Cup final, season completion runs automatically. Leagues, cups, play-offs and promotion or relegation are settled before player development, ageing and the next season's calendar are prepared. The end-of-season review includes a separate league movement screen showing every promoted and relegated club and its destination. Contracts continue on their game-based countdown rather than waiting for the season rollover.",
          "In Career → Manager, choose View Season Squad to open the end-of-season roster. The record shows players' positions, ages, skill and captured match statistics, including appearances, goals, assists and average ratings. Older records may have only roster details. Use Return to Season to go back to the season table.",
          "At the end of preseason week one, the office groups announcements from your players who are retiring at the end of the coming season. Wages and contract details identify retiring players at any club. AI clubs replace retiring players with new prospects. At your own club, plan your replacements through recruitment and youth development.",
          "Manager reputation is cumulative. League titles, promotion, cup wins and finishing above expectations improve results reputation, with higher divisions and competitions carrying more prestige. Relegation and serious underperformance can reduce it. Transfer activity, player development and completed stadium projects build their own reputation categories.",
          "Club reputation is reviewed at the end of the season. It can move one tier up or down, according to the club's division, recent league finishes and trophies. A Regional club can become National by winning the Premier League or finishing in its top three twice in three seasons.",
          "At the start of each season the board resets the transfer allocation and recalculates the wage budget from club status and the previous finish. If wages exceed the new ceiling, transfer list players promptly. A chairman who sees no action may eventually force the sale of a senior player, with the timing influenced by chairman patience.",
          "Players return for pre-season with varied fitness and confidence. Some may be ready immediately, while others can return badly short of fitness and need friendly or competitive minutes before reaching full readiness. Review the squad and assistant advice rather than assuming last season's condition carries over.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "store-and-account",
    title: "Store and Account",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Save-credit packages",
        paragraphs: [
          "Available packages are 50 load game credits, 100 load game credits and unlimited career loads. Prices and availability are shown in the store before checkout.",
        ],
        bullets: [],
      },
      {
        title: "Payments",
        paragraphs: [
          "Payments use Stripe Checkout in GBP when commerce is enabled. The store shows the current product terms before purchase. Account access and game saves remain tied to the approved login.",
        ],
        bullets: [],
      },
    ],
  },
  {
    id: "accessibility-and-help",
    title: "Accessibility and Help",
    topics: [
      {
        title: "Overview",
        paragraphs: [],
        bullets: [],
      },
      {
        title: "Reading the interface",
        paragraphs: [
          "The interface uses text labels as well as colour. Tables use semantic headings, player ratings retain their word descriptions and interactive controls provide accessible names.",
        ],
        bullets: [],
      },
      {
        title: "If something goes wrong",
        paragraphs: [],
        bullets: [
          "Reload the career when told that its saved version is stale.",
          "Retry loading when the save room is temporarily unavailable.",
          "The minimum valid XI is eleven available players. A natural goalkeeper can only be assigned to the GK slot; other positional mismatches and an empty bench produce assistant advice rather than blocking kick-off.",
          "Complete required pre-season or decision steps before attempting to skip ahead.",
        ],
      },
    ],
  },
];
