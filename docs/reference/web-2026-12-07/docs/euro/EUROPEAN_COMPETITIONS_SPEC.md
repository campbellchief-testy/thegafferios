# Two Nil European competitions specification

Reconstructed from the supplied `2-0.EXE`, `2-0.HLP`, the Scottish 1993/94
career currently open in DOSBox, and the game’s Cup Results screens.

Confidence labels:

- **Exact:** stated by the game manual or directly visible in the application.
- **Strong:** implied by the complete bracket and the stated rules.
- **Unknown:** not established by the available evidence.

## 1. Competition identifiers

The executable’s match-type text table contains the following European labels
in this order:

```text
Euro cups
Eurpn Cup
Cup Win.
UEFA Cup
```

The Cup Results screen exposes the competitions as `UEFA`, `C.W.C` and `E.C`.
The corresponding full names used in this specification are:

```text
European Cup
Cup Winners' Cup
UEFA Cup
```

## 2. Qualification

### Domestic league system

The game manual states the following qualification rules (**Exact**):

| Qualifying achievement | Next European competition |
|---|---|
| Premier Division champion | European Cup |
| FA Cup winner | Cup Winners’ Cup |
| Premier Division runner-up | UEFA Cup |
| League Cup winner | UEFA Cup |
| Holder of a European trophy | The same European competition |

The supplied evidence does not establish how duplicate qualifiers are
reallocated—for example, when one club wins both the league and FA Cup—or how
a holder place affects the nominal 32-team field. This must remain a separate
qualification-policy function until the end-of-season rollover routine is
fully decoded.

The implemented qualification policy fills the remaining places from one
season-specific random ordering of the European non-league clubs. The pool is
shared across all three competitions, so a club cannot be allocated twice and
the same fixed groups are not assigned to the same cups every season.

### Euro Super League

Qualification from the 16-club Euro Super League is (**Exact**):

| Final position | Competition |
|---:|---|
| 1–4 | European Cup |
| 5–8 | Cup Winners’ Cup |
| 9–16 | UEFA Cup |

Reaching any European final also qualifies a club for the following season’s
Super League. Across the three tournaments this creates six finalist places.
If an otherwise domestic club qualifies, the domestic divisions gain an extra
promotion place. If a domestic club is relegated from the Super League, the
domestic system has one fewer promotion place (**Exact**, manual).

## 3. Rules shared by all three competitions

- Each first-round screen contains 16 ties: **32 entrants** (**Exact**, visible
  in the running application).
- Before the European Cup group stage and except for the Cup Winners’ Cup
  final, ties are played over two legs (**Exact**, manual).
- The aggregate winner advances (**Exact**).
- If aggregate scores are level, the club with more away goals advances
  (**Exact**).
- If aggregate and away goals are both level, the tie proceeds to extra time
  and then penalties (**Exact**).
- A two-legged tie therefore needs to retain home and away scores separately;
  storing only the aggregate is insufficient.

Recommended authoritative tie resolver:

```text
home_first_leg  = leg1.home_goals
away_first_leg  = leg1.away_goals
home_second_leg = leg2.home_goals
away_second_leg = leg2.away_goals

team_a_aggregate = home_first_leg + away_second_leg
team_b_aggregate = away_first_leg + home_second_leg

if aggregates differ:
    winner = higher aggregate
else:
    team_a_away_goals = away_second_leg
    team_b_away_goals = away_first_leg
    if away goals differ:
        winner = higher away-goals total
    else:
        resolve extra time and penalties in the deciding leg
```

The manual does not specify whether goals scored during extra time count as
away goals. Do not silently assume a rule when reproducing the original; keep
`extra_time_away_goals_count` configurable pending code confirmation.

## 4. UEFA Cup -> Europa League

The UEFA Cup is a 32-club, straight knockout competition (**Exact/Strong**).

| Stage | Clubs | Ties | Format |
|---|---:|---:|---|
| Round 1 | 32 | 16 | Two legs |
| Round 2 | 16 | 8 | Two legs |
| Quarter-final | 8 | 4 | Two legs |
| Semi-final | 4 | 2 | Two legs |
| Final | 2 | 1 | **Two legs** |

The two-legged final follows from the manual’s statement that all UEFA Cup
games are over two legs and that only the Cup Winners’ Cup final is excepted.

No seeding, country protection or redraw restriction is stated in the manual.
Those behaviours remain **Unknown**.

## 5. Cup Winners’ Cup -> Euro Conference League

The Cup Winners’ Cup is a 32-club knockout competition (**Exact/Strong**).

| Stage | Clubs | Ties | Format |
|---|---:|---:|---|
| Round 1 | 32 | 16 | Two legs |
| Round 2 | 16 | 8 | Two legs |
| Quarter-final | 8 | 4 | Two legs |
| Semi-final | 4 | 2 | Two legs |
| Final | 2 | 1 | **Single match at a neutral venue** |

If the neutral final is level after normal time, it uses extra time and
penalties. There are no replays (**Strong**, combining the European tie rule
with the game’s general no-replay cup policy).

## 6. European Cup

The European Cup uses ordinary two-leg knockout rounds until eight clubs
remain, then switches to a group phase (**Exact**).

| Stage | Clubs | Format |
|---|---:|---|
| Round 1 | 32 | 16 two-legged ties |
| Round 2 | 16 | 8 two-legged ties |
| Last-eight group phase | 8 | Two groups of four |
| Final | 2 | Single match at a neutral venue |

The eight survivors are divided into two groups of four. Within each group,
every club plays every other club on a round-robin league basis. The wording
and the rest of the game’s league model strongly indicate home-and-away play,
giving six matches per club and twelve matches per group, but the manual does
not explicitly say “home and away” in this paragraph. Treat that detail as
**Strong**, not Exact.

Only the winner of each group advances. The two group winners contest the
single-match neutral final (**Exact**).

### Group standings

The group phase should store:

```text
played, won, drawn, lost, goals_for, goals_against, points
```

The application’s league-table screen uses these columns. The exact European
group points award and tie-break order have not yet been isolated from the
table-sorting routine. For a period-appropriate completion profile use:

```text
win = 3 points
draw = 1 point
order by points, then goal difference, then goals scored
```

This paragraph is an implementation default, **not** a recovered original
rule. Qualification of only one club per group is exact.

## 7. Draw and venue model

The implemented draw is unseeded and random for every competition round. It
uses the career seed together with the season, competition and round, so a
saved career reproduces the same draw when replayed but does not repeat a
fixed bracket merely because the same clubs qualify in a later season.

Minimum implementation records:

```text
EuropeanCompetition
  type: EUROPEAN_CUP | CUP_WINNERS_CUP | UEFA_CUP
  season
  holder_team_id
  entrants[]
  stages[]

TwoLegTie
  team_a, team_b
  first_leg_home_team
  leg1_score
  leg2_score
  extra_time_score
  penalty_score
  resolved_by: AGGREGATE | AWAY_GOALS | EXTRA_TIME | PENALTIES

EuropeanGroup
  teams[4]
  fixtures[]
  table[]

NeutralFinal
  team_a, team_b
  normal_time_score
  extra_time_score
  penalty_score
```

The live Cup Results screen displays both `1st leg` and `2nd leg` beneath each
pairing. Finals and European Cup groups must use distinct record types rather
than pretending every stage is a two-leg tie.

## 8. Season progression

```text
create 32-team field
draw round 1
play first and second legs
resolve aggregate / away goals / extra time / penalties
repeat for round 2

if UEFA Cup:
    play two-leg quarter-final, semi-final and final

if Cup Winners' Cup:
    play two-leg quarter-final and semi-final
    play one neutral final

if European Cup:
    divide eight survivors into two groups of four
    play group fixtures and rank both groups
    play one neutral final between group winners

record champion as holder
apply next-season European and Super League qualification
```

## 9. Initial 1993/94 application evidence

The running Scottish career is at the start of 1993/94. Its Cup Results
screens visibly show:

- `UEFA Cup Round 1` with 16 pairings and blank first-/second-leg scores;
- `Cup Win. Round 1` with 16 pairings and blank first-/second-leg scores;
- `Eurpn Cup Round 1` with 16 pairings and blank first-/second-leg scores.

Examples confirm Scottish participation:

```text
European Cup: Rangers vs IA Akranes
Cup Winners' Cup: Teuta Durres vs Celtic
UEFA Cup: Seraing vs Dundee United
UEFA Cup: Katowice vs Hearts
```

The displayed fixture ordering also confirms that the first-listed and
second-listed clubs have separate leg-score fields; it does not by itself prove
which club hosts the first leg.

## 10. Remaining executable work

The format and qualification rules above are sufficient to implement the three
competitions. These details remain to be recovered for exact historical
compatibility:

- draw generation and any seed/country restrictions;
- first-leg home-side selection;
- exact calendar weeks for each stage;
- European Cup group points and tie-break ordering;
- whether extra-time away goals count;
- duplicate-qualifier and holder-place reallocation;
- venue identity selection for neutral finals;
- prize money and reputation effects, if any.

None of those unknowns changes the recovered high-level formats.

## 11. Evidence locations

- `2-0.HLP` byte offsets approximately `2293–3329`: qualification, holders,
  two-leg tie-breaking, European Cup groups and neutral finals.
- `2-0.HLP` byte offsets approximately `1387–1763`: European finalists and
  Super League promotion interaction.
- `2-0.EXE` initialized-data file offsets approximately `203930–204075`:
  match/competition type labels.
- Live DOSBox Cup Results screens inspected on 26 October 2026: 32-team fields
  and separate first-/second-leg score presentation.
