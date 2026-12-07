<?php

namespace App\Application\Careers;

use App\Domain\Football\ChairmanContribution;
use App\Domain\Football\ClubCountry;
use App\Domain\Football\ClubFinancialPackage;
use App\Domain\Football\ClubOverdraft;
use App\Domain\Football\ComputerTransferMarket;
use App\Domain\Football\ContractClock;
use App\Domain\Football\HumanSquad;
use App\Domain\Football\IncomingTransferInterest;
use App\Domain\Football\LeagueTableRanking;
use App\Domain\Football\LivingCareerEngine;
use App\Domain\Football\MatchEconomics;
use App\Domain\Football\NewSeasonTransferAllocation;
use App\Domain\Football\PlayerAttributes;
use App\Domain\Football\PlayerFitness;
use App\Domain\Football\PlayerScoutReport;
use App\Domain\Football\PlayerSkill;
use App\Domain\Football\PlayerSkillProfile;
use App\Domain\Football\PlayerValuation;
use App\Domain\Football\PlayerWage;
use App\Domain\Football\SeededRandom;
use App\Domain\Football\TeamTactics;
use App\Domain\Football\TransferAskingPrice;
use App\Domain\Football\TransferDestination;
use App\Models\Career;

final class EconomyService
{
    private const MAXIMUM_WAGE_BUDGET_PERCENT = 125;

    private const DEEP_RIVALRIES = [
        ['Liverpool', 'Manchester Utd'],
        ['Manchester Utd', 'Arsenal'],
        ['Arsenal', 'Chelsea'],
        ['Rangers', 'Celtic'],
    ];

    public function __construct(
        private readonly SnapshotService $snapshots,
        private readonly IncomingTransferInterest $incomingInterest,
        private readonly ComputerTransferMarket $computerTransfers,
        private readonly TransferDestination $transferDestinations,
    ) {}

    /** @return array<string, mixed> */
    public function view(Career $career): array
    {
        $state = $this->snapshots->load($career);
        $this->ensureEconomy($state['football']);

        return $this->project($state['football']);
    }

    /** @param array<string, mixed> $world
     * @return array{opening_balance: int, closing_balance: int, market_tick: int, entries: list<array<string, mixed>>, transfer_budget_minor_units: int, wage_budget_minor_units: int, weekly_payroll_minor_units: int, wage_variance_minor_units: int, chairman_warning: ?string, computer_transfers: list<array<string, mixed>>}
     */
    public function processWeeklyTick(array &$world): array
    {
        $this->ensureEconomy($world);
        $openingBalance = (int) $world['economy']['cash_minor_units'];
        $this->tick($world);
        $marketTick = (int) $world['economy']['market_tick'];

        return [
            'opening_balance' => $openingBalance,
            'closing_balance' => (int) $world['economy']['cash_minor_units'],
            'market_tick' => $marketTick,
            'entries' => array_values(array_filter(
                $world['economy']['ledger'],
                fn (array $entry): bool => (int) $entry['tick'] === $marketTick,
            )),
            'transfer_budget_minor_units' => (int) $world['economy']['transfer_budget_minor_units'],
            'wage_budget_minor_units' => (int) $world['economy']['wage_budget_minor_units'],
            'weekly_payroll_minor_units' => (int) $world['economy']['budget_review']['weekly_payroll_minor_units'],
            'wage_variance_minor_units' => (int) $world['economy']['wage_budget_minor_units']
                - (int) $world['economy']['budget_review']['weekly_payroll_minor_units'],
            'chairman_warning' => ($world['economy']['overdraft_review']['active'] ?? false)
                ? (string) $world['economy']['overdraft_review']['warning']
                : ((int) $world['economy']['budget_review']['wage_overage_minor_units'] > 0
                    ? (string) $world['economy']['budget_review']['warning']
                    : null),
            'computer_transfers' => $world['economy']['computer_transfers'],
        ];
    }

    /**
     * @param  array<string, mixed>  $command
     * @return array<string, mixed>
     */
    public function command(Career $career, array $command): array
    {
        $state = $this->snapshots->load($career);
        $world = &$state['football'];
        $this->ensureEconomy($world);
        $this->compactHistoricalMatchReports($world);
        $economy = &$world['economy'];
        $expectedVersion = (int) $command['expected_version'];
        $operation = (string) $command['operation'];

        match ($operation) {
            'bid' => $this->bid($world, (int) $command['player_key'], (int) $command['amount_minor_units']),
            'offer-transfer-contract' => $this->offerTransferContract(
                $world,
                (int) $command['player_key'],
                (int) $command['weekly_wage_minor_units'],
                (int) $command['years'],
                (int) $command['signing_fee_minor_units'],
                (int) $command['agent_fee_minor_units'],
                (string) $command['promised_role'],
            ),
            'reopen-transfer-contract' => $this->reopenTransferContract($world, (int) $command['player_key']),
            'cancel-transfer-contract' => $this->cancelTransferContract($world, (int) $command['player_key']),
            'renew' => $this->renew(
                $world,
                (int) $command['player_key'],
                (int) $command['weekly_wage_minor_units'],
                (int) $command['years'],
                (int) $command['signing_fee_minor_units'],
            ),
            'release-expired-player' => $this->releaseExpiredPlayerByKey($world, (int) $command['player_key']),
            'release-player' => $this->releasePlayer($world, (int) $command['player_key']),
            'negotiate-free-agent' => $this->negotiateFreeAgent($world, (string) $command['free_agent_key']),
            'offer-free-agent-contract' => $this->offerFreeAgentContract(
                $world,
                (string) $command['free_agent_key'],
                (int) $command['weekly_wage_minor_units'],
                (int) $command['years'],
                (int) $command['signing_fee_minor_units'],
                (int) $command['agent_fee_minor_units'],
                (string) $command['promised_role'],
            ),
            'reopen-free-agent-contract' => $this->reopenFreeAgentContract($world, (string) $command['free_agent_key']),
            'cancel-free-agent-contract' => $this->cancelFreeAgentContract($world, (string) $command['free_agent_key']),
            'list-player' => $this->listing($world, (int) $command['player_key'], true),
            'withdraw-listing' => $this->listing($world, (int) $command['player_key'], false),
            'accept-offer' => $this->offer($world, (string) $command['offer_key'], true),
            'reject-offer' => $this->offer($world, (string) $command['offer_key'], false),
            'shortlist-player' => $this->shortlist($world, (string) $command['shortlist_key'], true),
            'remove-shortlist-player' => $this->shortlist($world, (string) $command['shortlist_key'], false),
            'review-offers' => $this->reviewOffers($world, $command['offer_keys']),
            'reallocate-wage-budget' => $this->reallocateWageBudget($world),
            'allocate-budget' => $this->allocateBudget(
                $world,
                (string) $command['allocation_direction'],
                (int) $command['weekly_wage_minor_units'],
            ),
            'market-tick' => $this->tick($world),
            'move-to-reserves' => HumanSquad::move($world, (int) $command['player_key'], HumanSquad::RESERVE),
            'move-to-main-squad' => HumanSquad::move($world, (int) $command['player_key'], HumanSquad::MAIN),
            default => throw new \DomainException('Unknown economy command.'),
        };

        $this->snapshots->commit($career, $state, 'autosave', $expectedVersion, 'economy-'.($command['operation_id'] ?? uniqid()));

        return $this->project($world);
    }

    /** @param array<string, mixed> $world */
    private function compactHistoricalMatchReports(array &$world): void
    {
        if (isset($world['match_reports']) && is_array($world['match_reports'])) {
            foreach ($world['match_reports'] as &$report) {
                if (is_array($report)) {
                    unset($report['frames']);
                }
            }
            unset($report);
        }

        if (isset($world['calendar']['friendly_match_reports']) && is_array($world['calendar']['friendly_match_reports'])) {
            foreach ($world['calendar']['friendly_match_reports'] as &$report) {
                if (is_array($report)) {
                    unset($report['frames']);
                }
            }
            unset($report);
        }
    }

    /** @param array<string, mixed> $world */
    private function bid(array &$world, int $playerKey, int $amount): void
    {
        $economy = &$world['economy'];
        $playerIndex = $this->playerIndex($world, $playerKey);
        $player = &$world['players'][$playerIndex];
        $human = (int) $world['human_club_key'];
        $restriction = $this->transferRestriction($world, $player);
        if ($restriction !== null) {
            throw new \DomainException($restriction);
        }
        foreach ($economy['pending_bids'] as $bid) {
            if ((int) $bid['player_key'] === $playerKey && (int) $bid['market_tick'] === (int) $economy['market_tick'] && (int) $bid['amount_minor_units'] === $amount) {
                throw new \DomainException('That identical bid was already considered this market window.');
            }
        }
        $reserved = array_sum(array_column(array_filter($economy['pending_bids'], fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true)), 'amount_minor_units'));
        if ($amount > TransferAskingPrice::maximumOffer($player)) {
            throw new \DomainException(sprintf(
                'A transfer offer cannot exceed %d%% of the player valuation.',
                TransferAskingPrice::MAXIMUM_OFFER_PERCENT,
            ));
        }
        if ($amount <= 0 || $amount + $reserved > (int) $economy['transfer_budget_minor_units'] || $amount + $reserved > (int) $economy['cash_minor_units']) {
            throw new \DomainException('The club cannot reserve enough transfer cash for this bid.');
        }
        $threshold = TransferAskingPrice::forPlayer(
            $player,
            $world['clubs'][(int) $player['club_key']],
            ContractClock::current($world),
        );
        $accepted = $amount >= $threshold;
        $minimumWage = intdiv(PlayerWage::forPlayer($player) * 11, 10);
        $quotedAgentFee = intdiv($amount, 20);
        $reputationConcern = $this->hasReputationConcern($world, $player);
        $economy['pending_bids'][] = [
            'player_key' => $playerKey, 'player_name' => $player['name'],
            'amount_minor_units' => $amount, 'market_tick' => $economy['market_tick'],
            'status' => $accepted ? 'contract_pending' : 'rejected',
            'rejection_reason' => $accepted ? null : 'transfer_fee',
            'minimum_weekly_wage_minor_units' => $minimumWage,
            'minimum_signing_fee_minor_units' => intdiv($minimumWage * 13, 2),
            'agent_fee_minor_units' => $quotedAgentFee,
            'reputation_concern' => $reputationConcern,
            'requested_years' => 3,
            'recommended_promised_role' => $this->recommendedPromisedRole($world, $player),
        ];
        if (! $accepted) {
            return;
        }
    }

    /** @param array<string, mixed> $world */
    private function offerTransferContract(array &$world, int $playerKey, int $wage, int $years, int $signingFee, int $agentFee, string $role): void
    {
        $economy = &$world['economy'];
        $bidIndex = array_key_last(array_filter($economy['pending_bids'], fn (array $bid): bool => (int) $bid['player_key'] === $playerKey && $bid['status'] === 'contract_pending'));
        if ($bidIndex === null) {
            throw new \DomainException('There is no accepted transfer awaiting contract terms.');
        }
        $this->ensureWageCovenantAllowsSigning($world, $wage);
        $bid = &$economy['pending_bids'][$bidIndex];
        $guaranteedAcceptance = $agentFee >= (int) $bid['agent_fee_minor_units'] * 3;
        $playerIndex = $this->playerIndex($world, $playerKey);
        $player = &$world['players'][$playerIndex];
        $reputationConcern = (bool) ($bid['reputation_concern'] ?? $this->hasReputationConcern($world, $player));
        $reputationPersuaded = ! $reputationConcern || $agentFee >= (int) $bid['agent_fee_minor_units'] * 2;
        $rejection = $this->signingRejection($world, $player, $bid, $wage, $role, $reputationConcern, $guaranteedAcceptance, $reputationPersuaded);
        if ($rejection !== null || (! $guaranteedAcceptance && ($signingFee < (int) $bid['minimum_signing_fee_minor_units'] || $agentFee < (int) $bid['agent_fee_minor_units'] || $years < 1 || $years > 5))) {
            $bid['status'] = 'contract_rejected';
            $bid['rejection_reason'] = $rejection ?? 'contract_terms';

            return;
        }
        $amount = (int) $bid['amount_minor_units'];
        if ($amount > (int) $economy['transfer_budget_minor_units'] || $amount + $agentFee + $signingFee > (int) $economy['cash_minor_units']) {
            throw new \DomainException('The club cannot afford the transfer, signing-on fee and agent fee together.');
        }
        $human = (int) $world['human_club_key'];
        $fromClub = (int) $player['club_key'];
        $player['squad_status'] = HumanSquad::statusForNewSigning($world);
        $player['club_key'] = $human;
        $player['listed'] = false;
        $player['last_transfer_tick'] = $economy['market_tick'];
        $player['contract'] = ['expires_tick' => ContractClock::expiryAfterYears($world, $years), 'weekly_wage_minor_units' => $wage, 'promised_role' => $role, 'renewal_cooldown_until_tick' => null];
        $this->post($economy, 'transfer-fee', -$amount, 'Signed '.$player['name']);
        $this->post($economy, 'signing-on-fee', -$signingFee, 'Signing-on fee for '.$player['name']);
        $this->post($economy, 'agent-fee', -$agentFee, 'Agent fee for '.$player['name']);
        $economy['transfer_budget_minor_units'] -= $amount;
        $bid['status'] = 'completed';
        $bid['resolved_tick'] = (int) $economy['market_tick'];
        $this->recordTransfer($world, $playerKey, $world['clubs'][$fromClub]['name'], $world['clubs'][$human]['name'], $amount);
    }

    /** @param array<string, mixed> $world */
    private function reopenTransferContract(array &$world, int $playerKey): void
    {
        $economy = &$world['economy'];
        $bidIndex = array_key_last(array_filter($economy['pending_bids'], fn (array $bid): bool => (int) $bid['player_key'] === $playerKey && $bid['status'] === 'contract_rejected'));
        if ($bidIndex === null) {
            throw new \DomainException('There is no rejected transfer contract to renegotiate.');
        }

        $this->raiseNegotiationTerms($economy['pending_bids'][$bidIndex]);
    }

    /** @param array<string, mixed> $world */
    private function cancelTransferContract(array &$world, int $playerKey): void
    {
        $economy = &$world['economy'];
        $before = count($economy['pending_bids']);
        $economy['pending_bids'] = array_values(array_filter(
            $economy['pending_bids'],
            fn (array $bid): bool => (int) $bid['player_key'] !== $playerKey
                || ! in_array($bid['status'], ['contract_pending', 'contract_rejected'], true),
        ));
        if (count($economy['pending_bids']) === $before) {
            throw new \DomainException('There is no pending transfer deal to cancel.');
        }
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function hasReputationConcern(array $world, array $player): bool
    {
        return $this->hasReputationConcernAgainst(
            $world,
            (int) $player['ability'],
            (string) $world['clubs'][$player['club_key']]['reputation'],
        );
    }

    /** @param array<string, mixed> $world */
    private function hasReputationConcernAgainst(array $world, int $ability, string $otherReputation): bool
    {
        $humanClub = $world['clubs'][$world['human_club_key']];
        $order = ['Minnow', 'Obscure', 'Local', 'Regional', 'National', 'Continental', 'World'];
        $humanStanding = array_search($humanClub['reputation'], $order, true);
        $sellingStanding = array_search($otherReputation, $order, true);
        if (! is_int($humanStanding) || ! is_int($sellingStanding)) {
            return false;
        }
        $gap = $sellingStanding - $humanStanding;

        return $gap >= 2 && $ability >= 140
            || $gap === 1 && $ability >= 180;
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     * @param  array<string, mixed>  $terms
     */
    private function signingRejection(array $world, array $player, array $terms, int $wage, string $role, bool $reputationConcern, bool $guaranteedAcceptance, bool $reputationPersuaded): ?string
    {
        $division = (string) $world['clubs'][$world['human_club_key']]['division'];
        $skill = PlayerSkill::fromRating((int) $player['ability']);
        $elite = in_array($skill, [PlayerSkill::Ace, PlayerSkill::Supremo], true);
        if ($elite && ! in_array($division, ['Premier League', 'Euro Super League'], true)) {
            return 'league_level';
        }
        if (! $reputationPersuaded) {
            return 'club_reputation';
        }
        $demand = (int) $terms['minimum_weekly_wage_minor_units'];
        if ($skill === PlayerSkill::Superb && in_array($division, ['League One', 'League Two'], true)) {
            return $wage * 10 >= $demand * 11 ? null : 'league_wage';
        }
        if ($reputationConcern && $wage < $demand) {
            return 'club_reputation';
        }
        if (! $guaranteedAcceptance && ! $this->acceptsWage($world, $player, $demand, $wage, $role)) {
            return 'contract_wage';
        }

        return null;
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function acceptsWage(array $world, array $player, int $demand, int $offer, string $role): bool
    {
        if ($offer >= $demand) {
            return true;
        }
        $regularStarter = in_array($role, ['First team', 'Key player'], true);
        $maxDiscount = (int) $player['age'] > 30 ? ($regularStarter ? 15 : 10) : 6;
        $discount = ($demand - $offer) * 100 / $demand;
        if ($discount > $maxDiscount) {
            return false;
        }
        $roll = SeededRandom::named(
            (int) $world['base_seed'],
            'wage-flexibility-'.$world['human_club_key'].'-'.$world['calendar']['season'].'-'.($player['player_key'] ?? $player['free_agent_key']),
        )->between(1, 100);

        return $roll <= 100 - (int) round(85 * $discount / $maxDiscount);
    }

    /** @param array<string, mixed> $world */
    private function renew(array &$world, int $playerKey, int $wage, int $years, int $signingFee): void
    {
        $playerIndex = $this->playerIndex($world, $playerKey);
        $player = &$world['players'][$playerIndex];
        $economy = &$world['economy'];
        if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
            throw new \DomainException('Only your own player can be offered a renewal.');
        }
        if ((int) $player['age'] < 18) {
            throw new \DomainException('Youth contracts cannot be extended. Senior contract talks begin when the player turns 18.');
        }
        $contract = &$player['contract'];
        $attempts = (int) ($contract['renewal_attempts'] ?? 0);
        if (($contract['renewal_status'] ?? null) === 'failed' || $attempts >= 3) {
            throw new \DomainException('Contract talks have ended without agreement.');
        }
        $minimum = $this->renewalDemand($world, $player);
        $minimumSigningFee = $this->renewalSigningFee($world, $player);
        $attempts++;
        if (! $this->acceptsWage($world, $player, $minimum, $wage, (string) ($contract['promised_role'] ?? 'Squad player')) || $signingFee < $minimumSigningFee) {
            $final = $attempts >= 3;
            $expired = ContractClock::isExpired($world, $player);
            $contract['renewal_attempts'] = $attempts;
            $contract['renewal_status'] = $final ? 'failed' : 'rejected';
            $contract['renewal_minimum_wage_minor_units'] = intdiv($minimum * 21, 20);
            if ($final && ! $expired) {
                $contract['renewal_cooldown_until_tick'] = (int) $economy['market_tick'] + 4;
            }
            $economy['last_contract_outcome'] = [
                'player_key' => $playerKey, 'player_name' => $player['name'],
                'status' => $final ? 'failed' : 'rejected', 'attempts' => $attempts,
                'attempts_remaining' => 3 - $attempts,
                'minimum_weekly_wage_minor_units' => $contract['renewal_minimum_wage_minor_units'],
                'minimum_signing_fee_minor_units' => $this->renewalSigningFee($world, $player),
                'message' => $final
                    ? ($expired
                        ? 'Contract talks have broken down. The player will leave the club.'
                        : 'Contract talks have broken down. The player will not negotiate again for several weeks.')
                    : 'The player rejected the offer and has increased their demands.',
            ];
            if ($final && $expired) {
                $this->releaseExpiredPlayer($world, $playerIndex);
            }

            return;
        }
        if ($years < 1 || $years > 5) {
            throw new \DomainException('Contract length must be between one and five seasons.');
        }
        if ($signingFee > $this->availableTransferFunds($world)) {
            throw new \DomainException('The club does not have enough available transfer funds to pay the signing-on fee.');
        }
        if ($signingFee > 0) {
            $this->post($economy, 'signing-on-fee', -$signingFee, 'Renewal signing-on fee for '.$player['name']);
            $economy['transfer_budget_minor_units'] -= $signingFee;
        }
        $contract['weekly_wage_minor_units'] = $wage;
        $contract['expires_tick'] = ContractClock::expiryAfterYears($world, $years);
        $contract['renewal_cooldown_until_tick'] = null;
        $contract['renewal_attempts'] = 0;
        $contract['renewal_status'] = 'agreed';
        $contract['youth_contract'] = false;
        unset($contract['renewal_minimum_wage_minor_units']);
        $this->clearExpiredContractAlert($world, (string) $player['name']);
        $economy['last_contract_outcome'] = [
            'player_key' => $playerKey, 'player_name' => $player['name'],
            'status' => 'agreed', 'attempts' => $attempts, 'attempts_remaining' => 0,
            'minimum_weekly_wage_minor_units' => $minimum,
            'minimum_signing_fee_minor_units' => $minimumSigningFee,
            'agreed_weekly_wage_minor_units' => $wage,
            'agreed_contract_years' => $years,
            'agreed_contract_games' => ContractClock::gamesRemaining($world, $player),
            'message' => 'The player has agreed a new contract.',
        ];
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function renewalDemand(array $world, array $player): int
    {
        if (isset($player['contract']['renewal_minimum_wage_minor_units'])) {
            return (int) $player['contract']['renewal_minimum_wage_minor_units'];
        }
        $age = (int) $player['age'];
        $expiresThisSeason = ContractClock::gamesRemaining($world, $player) <= ContractClock::GAMES_PER_YEAR;
        $premium = match (true) {
            $expiresThisSeason && $age >= 24 && $age <= 29 => 140,
            $expiresThisSeason && $age >= 21 && $age <= 31 => 125,
            $expiresThisSeason => 115,
            $age >= 24 && $age <= 29 => 115,
            default => 105,
        };

        return intdiv(PlayerWage::forPlayer($player) * $premium, 100);
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function renewalSigningFee(array $world, array $player): int
    {
        if (ContractClock::gamesRemaining($world, $player) >= ContractClock::GAMES_PER_YEAR) {
            return 0;
        }

        return intdiv($this->renewalDemand($world, $player) * 13, 2);
    }

    /** @param array<string, mixed> $world */
    private function releaseExpiredPlayer(array &$world, int $playerIndex): void
    {
        $player = $world['players'][$playerIndex];
        $this->recordTransfer(
            $world,
            (int) $player['player_key'],
            $world['clubs'][$world['human_club_key']]['name'],
            'Free agent',
            0,
        );
        $player = $world['players'][$playerIndex];
        $this->clearExpiredContractAlert($world, (string) $player['name']);
        $world['economy']['free_agents'][] = [
            'free_agent_key' => 'expired-'.$world['calendar']['season'].'-'.$player['player_key'],
            ...(LivingCareerEngine::retiresThisSeason($player) ? ['retiring_this_season' => true] : []),
            'name' => $player['name'], 'country' => $player['country'] ?? 'England',
            'position' => $player['position'], 'age' => $player['age'],
            'skill' => $player['skill'], 'ability' => $player['ability'],
            'former_club_reputation' => $world['clubs'][$world['human_club_key']]['reputation'],
            'assessment_seed' => (int) ($player['assessment_seed'] ?? $player['player_key']),
            ...(isset($player['development_profile']) ? ['development_profile' => $player['development_profile']] : []),
            ...(isset($player['talent_tag']) ? ['talent_tag' => $player['talent_tag']] : []),
            'weekly_wage_minor_units' => $this->renewalDemand($world, $player),
            'compensation_minor_units' => 0,
            'transfer_history' => $this->transferHistory($player['transfer_history'] ?? null),
            'player_history' => $this->playerHistory($player['player_history'] ?? null),
        ];
        array_splice($world['players'], $playerIndex, 1);
    }

    /** @param array<string, mixed> $world */
    private function clearExpiredContractAlert(array &$world, string $playerName): void
    {
        $world['calendar']['expired_contracts'] = array_values(array_filter(
            $world['calendar']['expired_contracts'] ?? [],
            fn (string $name): bool => $name !== $playerName,
        ));
    }

    /** @param array<string, mixed> $world */
    private function releaseExpiredPlayerByKey(array &$world, int $playerKey): void
    {
        $playerIndex = $this->playerIndex($world, $playerKey);
        $player = $world['players'][$playerIndex];
        if ((int) $player['club_key'] !== (int) $world['human_club_key']
            || ! ContractClock::isExpired($world, $player)) {
            throw new \DomainException('Only an expired contract can be released this way.');
        }
        $this->releaseExpiredPlayer($world, $playerIndex);
        $world['economy']['last_contract_outcome'] = [
            'player_key' => $playerKey, 'player_name' => $player['name'],
            'status' => 'released', 'attempts' => (int) ($player['contract']['renewal_attempts'] ?? 0),
            'attempts_remaining' => 0,
            'minimum_weekly_wage_minor_units' => $this->renewalDemand($world, $player),
            'minimum_signing_fee_minor_units' => $this->renewalSigningFee($world, $player),
            'message' => 'The player has left the club at the end of their contract.',
        ];
    }

    /** @param array<string, mixed> $world */
    private function releasePlayer(array &$world, int $playerKey): void
    {
        $playerIndex = $this->playerIndex($world, $playerKey);
        $player = $world['players'][$playerIndex];
        if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
            throw new \DomainException('Only one of your own players can be released.');
        }
        $economy = &$world['economy'];
        $cost = $this->releaseCost($world, $player);
        if ($cost > $this->availableTransferFunds($world)) {
            throw new \DomainException('The club does not have enough available transfer funds to pay the player’s remaining wages.');
        }
        $this->recordTransfer(
            $world,
            $playerKey,
            (string) $world['clubs'][$world['human_club_key']]['name'],
            'Free agent',
            0,
            true,
        );
        $player = $world['players'][$playerIndex];
        if ($cost > 0) {
            $this->post($economy, 'contract-release', -$cost, 'Remaining contract paid to '.$player['name']);
            $economy['transfer_budget_minor_units'] -= $cost;
        }
        $economy['free_agents'][] = [
            'free_agent_key' => 'released-'.$world['calendar']['season'].'-'.$economy['market_tick'].'-'.$player['player_key'],
            ...(LivingCareerEngine::retiresThisSeason($player) ? ['retiring_this_season' => true] : []),
            'name' => $player['name'], 'country' => $player['country'] ?? 'England',
            'position' => $player['position'], 'age' => $player['age'],
            'skill' => $player['skill'], 'ability' => $player['ability'],
            'former_club_reputation' => $world['clubs'][$world['human_club_key']]['reputation'],
            'assessment_seed' => (int) ($player['assessment_seed'] ?? $player['player_key']),
            ...(isset($player['development_profile']) ? ['development_profile' => $player['development_profile']] : []),
            ...(isset($player['talent_tag']) ? ['talent_tag' => $player['talent_tag']] : []),
            'weekly_wage_minor_units' => (int) ($player['contract']['weekly_wage_minor_units'] ?? PlayerWage::forPlayer($player)),
            'compensation_minor_units' => 0,
            'transfer_history' => $this->transferHistory($player['transfer_history'] ?? null),
            'player_history' => $this->playerHistory($player['player_history'] ?? null),
        ];
        array_splice($world['players'], $playerIndex, 1);
        $this->clearExpiredContractAlert($world, (string) $player['name']);
        $this->pruneIncomingOffers($world);
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function releaseCost(array $world, array $player): int
    {
        return ContractClock::gamesRemaining($world, $player)
            * (int) ($player['contract']['weekly_wage_minor_units'] ?? PlayerWage::forPlayer($player));
    }

    /** @param array<string, mixed> $world */
    private function availableTransferFunds(array $world): int
    {
        $economy = $world['economy'];
        $reserved = array_reduce(
            array_filter(
                $economy['pending_bids'],
                fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true),
            ),
            fn (int $total, array $bid): int => $total + (int) $bid['amount_minor_units'],
            0,
        );

        return max(0, min(
            (int) $economy['transfer_budget_minor_units'] - $reserved,
            (int) $economy['cash_minor_units'] - $reserved,
        ));
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function transferRestriction(array $world, array $player): ?string
    {
        if ((int) $player['age'] < 18) {
            return 'Players under 18 are not eligible for transfer bids.';
        }
        if (($world['economy']['embargo'] ?? false) || (int) $player['club_key'] === (int) $world['human_club_key']) {
            return 'This bid is not permitted.';
        }
        if ($this->playerRefusesTransfer($world, $player)) {
            return 'This player will not sign for you.';
        }

        return null;
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $agent
     */
    private function freeAgentRestriction(array $world, array $agent): ?string
    {
        if ((int) $agent['age'] < 18) {
            return 'Players under 18 can only join on youth terms after a reserve-squad trial.';
        }
        $abilities = array_column(array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key']), 'ability');
        if ((int) $agent['age'] < 28 && (int) $agent['ability'] > ($abilities === [] ? 0 : max($abilities))) {
            return 'A free agent under 28 will not join as the highest-ability player in your squad.';
        }

        return null;
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     */
    private function playerRefusesTransfer(array $world, array $player): bool
    {
        $humanClub = $world['clubs'][$world['human_club_key']];
        $sellingClub = $world['clubs'][$player['club_key']];
        $humanName = (string) ($humanClub['source_name'] ?? $humanClub['name']);
        $sellingName = (string) ($sellingClub['source_name'] ?? $sellingClub['name']);
        $deepRivals = array_any(
            self::DEEP_RIVALRIES,
            fn (array $rivalry): bool => in_array($humanName, $rivalry, true)
                && in_array($sellingName, $rivalry, true),
        );
        if ($deepRivals) {
            return true;
        }
        $directCompetitor = $this->clubsAreDirectCompetitors(
            $world,
            (int) $world['human_club_key'],
            (int) $player['club_key'],
        );
        $protectedYoungPlayer = (int) $player['age'] <= 24 && (int) $player['ability'] >= 160;
        $refusalChance = match (true) {
            $directCompetitor && $protectedYoungPlayer => 55,
            $directCompetitor => 20,
            default => 0,
        };
        if ($refusalChance === 0) {
            return false;
        }
        $identity = implode('|', [
            $humanName,
            $sellingName,
            (string) ($player['source_player_id'] ?? $player['player_key']),
        ]);
        $roll = (int) (hexdec(substr(hash('sha256', $identity), 0, 8)) % 100);

        return $roll < $refusalChance;
    }

    /** @param array<string, mixed> $world */
    private function clubsAreDirectCompetitors(array $world, int $humanClubKey, int $sellingClubKey): bool
    {
        $humanClub = $world['clubs'][$humanClubKey];
        $sellingClub = $world['clubs'][$sellingClubKey];
        if ((string) $humanClub['division'] !== (string) $sellingClub['division']) {
            return false;
        }
        if (abs((int) $humanClub['strength'] - (int) $sellingClub['strength']) <= 12) {
            return true;
        }
        $humanTable = array_find(
            $world['tables'],
            fn (array $row): bool => (int) $row['club_key'] === $humanClubKey,
        );
        $sellingTable = array_find(
            $world['tables'],
            fn (array $row): bool => (int) $row['club_key'] === $sellingClubKey,
        );
        if (! is_array($humanTable) || ! is_array($sellingTable)
            || min((int) $humanTable['played'], (int) $sellingTable['played']) < 5) {
            return false;
        }
        $division = array_find(
            $world['divisions'],
            fn (array $candidate): bool => (string) $candidate['name'] === (string) $humanClub['division'],
        );
        if (! is_array($division)) {
            return false;
        }
        $orderedClubKeys = LeagueTableRanking::orderedClubKeys($division['clubs'], $world['tables']);
        $humanRank = array_search($humanClubKey, $orderedClubKeys, true);
        $sellingRank = array_search($sellingClubKey, $orderedClubKeys, true);

        return is_int($humanRank) && is_int($sellingRank) && abs($humanRank - $sellingRank) <= 3;
    }

    /** @param array<string, mixed> $world */
    private function negotiateFreeAgent(array &$world, string $key): void
    {
        $economy = &$world['economy'];
        $index = array_search($key, array_column($economy['free_agents'], 'free_agent_key'), true);
        if ($index === false) {
            throw new \DomainException('The free agent is unavailable.');
        }
        $agent = $economy['free_agents'][$index];
        $restriction = $this->freeAgentRestriction($world, $agent);
        if ($restriction !== null) {
            throw new \DomainException($restriction);
        }
        HumanSquad::statusForNewSigning($world);
        if (array_filter($economy['free_agent_negotiations'], fn (array $negotiation): bool => $negotiation['free_agent_key'] === $key && in_array($negotiation['status'], ['contract_pending', 'contract_rejected'], true))) {
            throw new \DomainException('Contract talks with this free agent are already open.');
        }

        $economy['free_agent_negotiations'][] = [
            'free_agent_key' => $key,
            'player_name' => $agent['name'],
            'status' => 'contract_pending',
            'minimum_weekly_wage_minor_units' => $agent['weekly_wage_minor_units'],
            'minimum_signing_fee_minor_units' => intdiv((int) $agent['weekly_wage_minor_units'] * 13, 2),
            'agent_fee_minor_units' => intdiv((int) $agent['weekly_wage_minor_units'] * 52, 10),
            'reputation_concern' => isset($agent['former_club_reputation']) && $this->hasReputationConcernAgainst(
                $world,
                (int) $agent['ability'],
                (string) $agent['former_club_reputation'],
            ),
            'requested_years' => 2,
            'compensation_minor_units' => $agent['compensation_minor_units'],
            'recommended_promised_role' => $this->recommendedPromisedRole($world, $agent),
        ];
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  array<string, mixed>  $candidate
     */
    private function recommendedPromisedRole(array $world, array $candidate): string
    {
        if (($candidate['skill'] ?? null) === 'Ace') {
            return 'First team';
        }

        $coverage = array_values(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key']
                && $player['position'] === $candidate['position'],
        ));
        if ($coverage === []) {
            return 'First team';
        }

        usort($coverage, fn (array $left, array $right): int => (int) $right['ability'] <=> (int) $left['ability']);
        $startingPlaces = in_array($candidate['position'], ['Centre back', 'Centre midfield', 'Striker'], true) ? 2 : 1;
        $cutoffIndex = min(count($coverage), $startingPlaces) - 1;
        $firstTeamCutoff = (int) $coverage[$cutoffIndex]['ability'];
        $ability = (int) $candidate['ability'];

        return match (true) {
            $ability >= $firstTeamCutoff => 'First team',
            $ability >= $firstTeamCutoff - 25 => 'Squad player',
            (int) ($candidate['age'] ?? 25) >= 25 => 'Squad player',
            default => 'Prospect',
        };
    }

    /** @param array<string, mixed> $world */
    private function offerFreeAgentContract(array &$world, string $key, int $wage, int $years, int $signingFee, int $agentFee, string $role): void
    {
        $economy = &$world['economy'];
        $negotiationIndex = array_key_last(array_filter($economy['free_agent_negotiations'], fn (array $negotiation): bool => $negotiation['free_agent_key'] === $key && $negotiation['status'] === 'contract_pending'));
        if ($negotiationIndex === null) {
            throw new \DomainException('There are no open contract talks with this free agent.');
        }
        $this->ensureWageCovenantAllowsSigning($world, $wage);
        $negotiation = &$economy['free_agent_negotiations'][$negotiationIndex];
        $agentIndex = array_search($key, array_column($economy['free_agents'], 'free_agent_key'), true);
        if ($agentIndex === false) {
            throw new \DomainException('The free agent is no longer available.');
        }
        $agent = $economy['free_agents'][$agentIndex];
        $guaranteedAcceptance = $agentFee >= (int) $negotiation['agent_fee_minor_units'] * 3;
        $reputationConcern = (bool) ($negotiation['reputation_concern'] ?? false);
        $reputationPersuaded = ! $reputationConcern || $agentFee >= (int) $negotiation['agent_fee_minor_units'] * 2;
        $rejection = $this->signingRejection($world, $agent, $negotiation, $wage, $role, $reputationConcern, $guaranteedAcceptance, $reputationPersuaded);
        if ($rejection !== null || (! $guaranteedAcceptance && ($signingFee < (int) $negotiation['minimum_signing_fee_minor_units'] || $agentFee < (int) $negotiation['agent_fee_minor_units'] || $years < 1 || $years > 5))) {
            $negotiation['status'] = 'contract_rejected';
            $negotiation['rejection_reason'] = $rejection ?? 'contract_terms';

            return;
        }
        $compensation = (int) $negotiation['compensation_minor_units'];
        if ($compensation + $signingFee + $agentFee > (int) $economy['cash_minor_units']) {
            throw new \DomainException('The club cannot afford the compensation, signing-on fee and agent fee together.');
        }
        $playerKeys = array_column($world['players'], 'player_key');
        $playerKey = ($playerKeys === [] ? -1 : max($playerKeys)) + 1;
        $squadStatus = HumanSquad::statusForNewSigning($world);
        $player = [
            'player_key' => $playerKey, 'club_key' => $world['human_club_key'], 'name' => $agent['name'],
            'position' => $agent['position'], 'proficiency' => 'Natural', 'preferred_foot' => 'Right',
            'age' => $agent['age'], 'ability' => $agent['ability'], 'skill' => $agent['skill'],
            ...(($agent['retiring_this_season'] ?? false) ? ['retiring_this_season' => true] : []),
            'potential' => min(255, (int) $agent['ability'] + 15), 'fitness' => 230, 'form' => 128,
            'confidence' => 128, 'registered' => true, 'squad_status' => $squadStatus,
            'assessment_seed' => (int) ($agent['assessment_seed'] ?? $playerKey % 255),
            ...(isset($agent['development_profile']) ? ['development_profile' => $agent['development_profile']] : []),
            ...(isset($agent['talent_tag']) ? ['talent_tag' => $agent['talent_tag']] : []),
            'contract' => ['expires_tick' => ContractClock::expiryAfterYears($world, $years), 'weekly_wage_minor_units' => $wage, 'promised_role' => $role, 'renewal_cooldown_until_tick' => null],
            'transfer_history' => $this->transferHistory($agent['transfer_history'] ?? null),
            'player_history' => $this->playerHistory($agent['player_history'] ?? null),
            'listed' => false, 'last_transfer_tick' => $economy['market_tick'],
        ];
        $player['skill_variant'] = (int) $player['assessment_seed'] & 15;
        $player['attributes'] = PlayerAttributes::compact($player);
        $world['players'][] = $player;
        array_splice($economy['free_agents'], $agentIndex, 1);
        if ($compensation > 0) {
            $this->post($economy, 'release-compensation', -$compensation, 'Compensation for '.$agent['name']);
        }
        $this->post($economy, 'signing-on-fee', -$signingFee, 'Signing-on fee for '.$agent['name']);
        $this->post($economy, 'agent-fee', -$agentFee, 'Agent fee for '.$agent['name']);
        $negotiation['status'] = 'completed';
        $negotiation['resolved_tick'] = (int) $economy['market_tick'];
        $this->recordTransfer($world, $playerKey, 'Free agent', $world['clubs'][$world['human_club_key']]['name'], $compensation);
    }

    /** @param array<string, mixed> $world */
    private function reopenFreeAgentContract(array &$world, string $key): void
    {
        $economy = &$world['economy'];
        $negotiationIndex = array_key_last(array_filter($economy['free_agent_negotiations'], fn (array $negotiation): bool => $negotiation['free_agent_key'] === $key && $negotiation['status'] === 'contract_rejected'));
        if ($negotiationIndex === null) {
            throw new \DomainException('There is no rejected free-agent contract to renegotiate.');
        }

        $this->raiseNegotiationTerms($economy['free_agent_negotiations'][$negotiationIndex]);
    }

    /** @param array<string, mixed> $world */
    private function cancelFreeAgentContract(array &$world, string $key): void
    {
        $economy = &$world['economy'];
        $before = count($economy['free_agent_negotiations']);
        $economy['free_agent_negotiations'] = array_values(array_filter(
            $economy['free_agent_negotiations'],
            fn (array $negotiation): bool => $negotiation['free_agent_key'] !== $key
                || ! in_array($negotiation['status'], ['contract_pending', 'contract_rejected'], true),
        ));
        if (count($economy['free_agent_negotiations']) === $before) {
            throw new \DomainException('There are no pending free-agent talks to cancel.');
        }
    }

    /** @param array<string, mixed> $negotiation */
    private function raiseNegotiationTerms(array &$negotiation): void
    {
        foreach (['minimum_weekly_wage_minor_units', 'minimum_signing_fee_minor_units', 'agent_fee_minor_units'] as $term) {
            $negotiation[$term] = intdiv((int) $negotiation[$term] * 110 + 99, 100);
        }
        $negotiation['status'] = 'contract_pending';
        $negotiation['renegotiation_count'] = (int) ($negotiation['renegotiation_count'] ?? 0) + 1;
        unset($negotiation['rejection_reason'], $negotiation['resolved_tick']);
    }

    /** @param array<string, mixed> $world */
    private function listing(array &$world, int $playerKey, bool $listed): void
    {
        $playerIndex = $this->playerIndex($world, $playerKey);
        if ((int) $world['players'][$playerIndex]['club_key'] !== (int) $world['human_club_key']) {
            throw new \DomainException('Only your players can be listed.');
        }
        if (! $listed && (int) $world['economy']['cash_minor_units'] < -(int) $world['economy']['overdraft_limit_minor_units']) {
            throw new \DomainException('The chairman will not allow players to be withdrawn from the transfer list until the club is back within its overdraft limit.');
        }
        if ($listed && (int) $world['players'][$playerIndex]['age'] < 18) {
            throw new \DomainException('Players under 18 cannot be transfer listed or receive transfer offers.');
        }
        $world['players'][$playerIndex]['listed'] = $listed;
    }

    /** @param array<string, mixed> $world */
    private function shortlist(array &$world, string $key, bool $add): void
    {
        $keys = $world['economy']['shortlist_keys'] ?? [];
        if (! $add) {
            $world['economy']['shortlist_keys'] = array_values(array_diff($keys, [$key]));

            return;
        }
        if (in_array($key, $keys, true)) {
            return;
        }
        $player = str_starts_with($key, 'player-')
            ? array_find($world['players'], fn (array $candidate): bool => 'player-'.$candidate['player_key'] === $key && (int) $candidate['club_key'] !== (int) $world['human_club_key'])
            : array_find($world['economy']['free_agents'], fn (array $candidate): bool => 'free-'.$candidate['free_agent_key'] === $key);
        if (! is_array($player) || (int) $player['age'] < 18) {
            throw new \DomainException('Only available senior transfer targets can be added to the shortlist.');
        }
        if (count($keys) >= 6) {
            throw new \DomainException('Compare up to six players. Remove a player before adding another.');
        }
        $world['economy']['shortlist_keys'] = [...$keys, $key];
    }

    /** @param array<string, mixed> $world
     * @return list<array<string, mixed>>
     */
    private function shortlistView(array $world): array
    {
        return array_map(function (string $key) use ($world): array {
            $free = str_starts_with($key, 'free-');
            $player = $free
                ? array_find($world['economy']['free_agents'], fn (array $candidate): bool => 'free-'.$candidate['free_agent_key'] === $key)
                : array_find($world['players'], fn (array $candidate): bool => 'player-'.$candidate['player_key'] === $key && (int) $candidate['club_key'] !== (int) $world['human_club_key']);
            if (! is_array($player)) {
                return ['key' => $key, 'available' => false, 'name' => 'Target no longer available'];
            }
            $deal = $free
                ? array_find($world['economy']['free_agent_negotiations'] ?? [], fn (array $deal): bool => $deal['free_agent_key'] === $player['free_agent_key'] && in_array($deal['status'], ['contract_pending', 'contract_rejected'], true))
                : array_find($world['economy']['pending_bids'], fn (array $bid): bool => (int) $bid['player_key'] === (int) $player['player_key'] && in_array($bid['status'], ['pending', 'contract_pending', 'contract_rejected'], true));
            $fee = $free ? (int) $player['compensation_minor_units'] : (int) ($deal['amount_minor_units'] ?? TransferAskingPrice::forPlayer($player, $world['clubs'][$player['club_key']], ContractClock::current($world)));
            $wage = (int) ($deal['minimum_weekly_wage_minor_units'] ?? ($free ? $player['weekly_wage_minor_units'] : intdiv(PlayerWage::forPlayer($player) * 11, 10)));

            return [
                'key' => $key, 'available' => true, 'name' => $player['name'], 'position' => $player['position'],
                'selection_key' => $free ? null : (int) $player['player_key'], 'skill' => $player['skill'],
                'condition' => isset($player['fitness']) ? PlayerFitness::label((int) $player['fitness']) : 'Not assessed',
                'fee' => $fee, 'transfer_budget_charge' => $free ? 0 : $fee, 'weekly_wage' => $wage,
                'signing_fee' => (int) ($deal['minimum_signing_fee_minor_units'] ?? intdiv($wage * 13, 2)),
                'agent_fee' => (int) ($deal['agent_fee_minor_units'] ?? ($free ? intdiv($wage * 52, 10) : intdiv($fee, 20))),
                'years' => (int) ($deal['requested_years'] ?? ($free ? 2 : 3)),
                'reserved_fee' => ! $free && in_array($deal['status'] ?? '', ['pending', 'contract_pending'], true) ? $fee : 0,
                'quoted' => $deal !== null,
                'restriction' => $free ? $this->freeAgentRestriction($world, $player) : $this->transferRestriction($world, $player),
            ];
        }, array_values($world['economy']['shortlist_keys'] ?? []));
    }

    /**
     * @param  array<string, mixed>  $world
     * @param  list<string>  $offerKeys
     */
    private function reviewOffers(array &$world, array $offerKeys): void
    {
        foreach ($offerKeys as $key) {
            $index = array_search($key, array_column($world['economy']['incoming_offers'], 'offer_key'), true);
            if ($index === false || $world['economy']['incoming_offers'][$index]['status'] !== 'pending') {
                throw new \DomainException('One of these offers is no longer available. Refresh the offers before reviewing them.');
            }
            $world['economy']['incoming_offers'][$index]['reviewed'] = true;
        }
    }

    /** @param array<string, mixed> $world */
    private function offer(array &$world, string $offerKey, bool $accept, bool $chairmanAccepted = false): void
    {
        $economy = &$world['economy'];
        $index = array_search($offerKey, array_column($economy['incoming_offers'], 'offer_key'), true);
        if ($index === false || $economy['incoming_offers'][$index]['status'] !== 'pending') {
            throw new \DomainException('That offer is no longer available.');
        }
        $offer = &$economy['incoming_offers'][$index];
        if (! $accept) {
            $key = $world['human_club_key'].'-'.$offer['player_key'];
            unset($economy['rejected_offers'][$key]);
            $economy['rejected_offers'][$key] = [
                'managed_matches_played' => (int) ($world['managed_matches_played'] ?? 0),
                'amount_minor_units' => (int) $offer['amount_minor_units'],
            ];
            $economy['rejected_offers'] = array_slice($economy['rejected_offers'], -100, null, true);
            array_splice($economy['incoming_offers'], $index, 1);

            return;
        }
        $playerIndex = $this->playerIndex($world, (int) $offer['player_key']);
        $player = &$world['players'][$playerIndex];
        if ((int) $player['club_key'] !== (int) $world['human_club_key']) {
            throw new \DomainException('The player has already left the club.');
        }
        if ((int) $player['age'] < 18) {
            throw new \DomainException('Players under 18 cannot be sold through the transfer market.');
        }
        $player['club_key'] = $offer['club_key'];
        unset($player['squad_status']);
        $player['listed'] = false;
        $player['last_transfer_tick'] = $economy['market_tick'];
        $this->post(
            $economy,
            $chairmanAccepted ? 'chairman-player-sale' : 'player-sale',
            (int) $offer['amount_minor_units'],
            ($chairmanAccepted ? 'Chairman accepted an offer for ' : 'Sold ').$player['name'],
        );
        $economy['transfer_budget_minor_units'] += (int) $offer['amount_minor_units'];
        $this->recordTransfer(
            $world,
            (int) $player['player_key'],
            $world['clubs'][$world['human_club_key']]['name'],
            $world['clubs'][$offer['club_key']]['name'],
            (int) $offer['amount_minor_units'],
            $chairmanAccepted,
        );
        array_splice($economy['incoming_offers'], $index, 1);
    }

    /** @param array<string, mixed> $world */
    private function tick(array &$world): void
    {
        $economy = &$world['economy'];
        $economy['market_tick']++;
        foreach ($world['players'] as &$player) {
            $contract = &$player['contract'];
            if (($contract['renewal_status'] ?? null) !== 'failed'
                || (int) ($contract['renewal_cooldown_until_tick'] ?? PHP_INT_MAX) > (int) $economy['market_tick']) {
                unset($contract);

                continue;
            }
            $contract['renewal_status'] = 'available';
            $contract['renewal_attempts'] = 0;
            $contract['renewal_cooldown_until_tick'] = null;
            unset($contract['renewal_minimum_wage_minor_units']);
            unset($contract);
        }
        unset($player);
        $economy['pending_bids'] = array_values(array_filter(
            $economy['pending_bids'],
            fn (array $bid): bool => $bid['status'] !== 'completed'
                || (int) $economy['market_tick'] - (int) ($bid['resolved_tick'] ?? 0) < 1,
        ));
        $economy['free_agent_negotiations'] = array_values(array_filter(
            $economy['free_agent_negotiations'],
            fn (array $negotiation): bool => $negotiation['status'] !== 'completed'
                || (int) $economy['market_tick'] - (int) ($negotiation['resolved_tick'] ?? 0) < 1,
        ));
        $this->pruneIncomingOffers($world);
        $weeklyWages = array_sum(array_map(fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0), array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === (int) $world['human_club_key'])));
        $this->enforceWageBudget($world, $weeklyWages);
        $this->post($economy, 'wages', -$weeklyWages, 'Weekly player wages');
        $club = $world['clubs'][$world['human_club_key']];
        $gate = MatchEconomics::weeklyMatchdayIncome((int) $club['stadium_capacity']);
        $this->post($economy, 'gate-and-commercial', $gate, 'Matchday and commercial income');
        $television = MatchEconomics::weeklyTelevisionIncome((string) $club['division']);
        $this->post($economy, 'television-income', $television, $club['division'].' television distribution');
        $this->post($economy, 'operating-costs', -18000000, 'Weekly operating costs');
        $this->chargeMonthlyOverdraftInterest($world);
        $contribution = ChairmanContribution::review($world);
        if ($contribution > 0) {
            $chairmanName = (string) ($world['living']['board']['chairman_profile']['chairman_name'] ?? 'The chairman');
            $this->post(
                $economy,
                'chairman-contribution',
                $contribution,
                $chairmanName.' made a contribution to stabilise the club finances',
            );
        }
        $this->enforceOverdraftLimit($world);
        $computerTransfers = $this->computerTransfers->process($world);
        foreach ($computerTransfers as $transfer) {
            $this->recordTransfer(
                $world,
                $transfer['player_key'],
                $transfer['from_club'],
                $transfer['to_club'],
                $transfer['amount_minor_units'],
                false,
                false,
            );
        }
        $economy['computer_transfers'] = array_map(
            fn (array $transfer): array => [
                'player_name' => $transfer['player_name'],
                'position' => $transfer['position'],
                'from_club' => $transfer['from_club'],
                'to_club' => $transfer['to_club'],
            ],
            $computerTransfers,
        );
        if (count($economy['incoming_offers']) < 10) {
            $offer = $this->incomingInterest->generate($world);
            if ($offer !== null) {
                $economy['incoming_offers'][] = $offer;
            }
        }
        $this->enforceOverdraftLimit($world);
    }

    /** @param array<string, mixed> $world */
    private function chargeMonthlyOverdraftInterest(array &$world): void
    {
        $economy = &$world['economy'];
        if ((int) $economy['market_tick'] % ClubOverdraft::TICKS_PER_MONTH !== 0) {
            return;
        }
        $interest = ClubOverdraft::interestCharge((int) $economy['cash_minor_units']);
        if ($interest === 0) {
            return;
        }

        $this->post(
            $economy,
            'overdraft-interest',
            -$interest,
            'Monthly overdraft interest at 1.5%',
        );
    }

    /** @param array<string, mixed> $world */
    private function enforceOverdraftLimit(array &$world): void
    {
        $economy = &$world['economy'];
        $limit = (int) $economy['overdraft_limit_minor_units'];
        if ((int) $economy['cash_minor_units'] >= -$limit) {
            $economy['embargo'] = false;
            $economy['overdraft_review'] = [
                'active' => false,
                'listed_player_count' => 0,
                'warning' => null,
            ];

            return;
        }

        $human = (int) $world['human_club_key'];
        $listedPlayerCount = 0;
        foreach ($world['players'] as &$player) {
            if ((int) $player['club_key'] !== $human || (int) $player['age'] < 18) {
                continue;
            }
            $player['listed'] = true;
            $listedPlayerCount++;
        }
        unset($player);
        $economy['embargo'] = true;
        $economy['overdraft_review'] = [
            'active' => true,
            'listed_player_count' => $listedPlayerCount,
            'warning' => 'The overdraft limit has been breached. The chairman has transfer listed every eligible senior player and will accept offers until the club is back within its facility.',
        ];

        $offerKeys = array_column(array_filter(
            $economy['incoming_offers'],
            fn (array $offer): bool => ($offer['status'] ?? 'pending') === 'pending',
        ), 'offer_key');
        foreach ($offerKeys as $offerKey) {
            if ((int) $economy['cash_minor_units'] >= -$limit) {
                break;
            }
            $this->offer($world, (string) $offerKey, true, true);
        }

        if ((int) $economy['cash_minor_units'] >= -$limit) {
            $economy['embargo'] = false;
            $economy['overdraft_review']['active'] = false;
            $economy['overdraft_review']['warning'] = null;
        }
    }

    /** @param array<string, mixed> $economy */
    private function post(array &$economy, string $category, int $amount, string $description): void
    {
        $economy['cash_minor_units'] += $amount;
        $economy['ledger'][] = ['tick' => $economy['market_tick'], 'category' => $category, 'amount_minor_units' => $amount, 'balance_minor_units' => $economy['cash_minor_units'], 'description' => $description];
        $economy['ledger'] = array_slice($economy['ledger'], -260);
    }

    /** @param array<string, mixed> $world */
    private function reallocateWageBudget(array &$world): void
    {
        $economy = &$world['economy'];
        $reallocation = $this->wageBudgetReallocation($world);
        if (! $reallocation['eligible']) {
            throw new \DomainException('The club is not currently over its wage budget.');
        }
        if (! $reallocation['within_seasonal_limit']) {
            throw new \DomainException('The wage budget cannot exceed 125% of the season\'s base wage budget.');
        }
        if (! $reallocation['affordable']) {
            throw new \DomainException('The remaining transfer budget cannot cover the wage shortfall for the rest of the season.');
        }
        $economy['transfer_budget_minor_units'] -= $reallocation['cost_minor_units'];
        $economy['wage_budget_minor_units'] += $reallocation['weekly_shortfall_minor_units'];
        $economy['budget_review'] = array_merge($economy['budget_review'], [
            'weekly_payroll_minor_units' => $economy['wage_budget_minor_units'],
            'wage_overage_minor_units' => 0,
            'over_budget_weeks' => 0,
            'board_confidence_change' => 0,
            'status' => 'within-budget',
            'warning' => null,
            'last_reallocation_minor_units' => $reallocation['cost_minor_units'],
        ]);
    }

    /** @param array<string, mixed> $world */
    private function allocateBudget(array &$world, string $direction, int $weeklyAmount): void
    {
        if ($weeklyAmount < 1) {
            throw new \DomainException('Choose a weekly wage-budget amount greater than zero.');
        }

        $economy = &$world['economy'];
        $limits = $this->budgetAllocationLimits($world);
        $transferEquivalent = $weeklyAmount * $limits['weeks_remaining'];

        if ($direction === 'transfer-to-wage') {
            if ($weeklyAmount > $limits['seasonal_wage_budget_headroom_minor_units']) {
                throw new \DomainException('The wage budget cannot exceed 125% of the season\'s base wage budget.');
            }
            if ($weeklyAmount > $limits['max_transfer_to_wage_weekly_minor_units']) {
                throw new \DomainException('The available transfer budget cannot support that wage-budget increase.');
            }
            $economy['transfer_budget_minor_units'] -= $transferEquivalent;
            $economy['wage_budget_minor_units'] += $weeklyAmount;
        } elseif ($direction === 'wage-to-transfer') {
            if ($weeklyAmount > $limits['max_wage_to_transfer_weekly_minor_units']) {
                throw new \DomainException('The wage budget cannot be reduced below the club\'s current weekly payroll.');
            }
            $economy['wage_budget_minor_units'] -= $weeklyAmount;
            $economy['transfer_budget_minor_units'] += $transferEquivalent;
        } else {
            throw new \DomainException('Unknown budget allocation direction.');
        }

        $economy['budget_allocations'][] = [
            'tick' => (int) ($economy['market_tick'] ?? 0),
            'direction' => $direction,
            'weekly_wage_amount_minor_units' => $weeklyAmount,
            'transfer_amount_minor_units' => $transferEquivalent,
        ];
        $economy['budget_allocations'] = array_slice($economy['budget_allocations'], -20);
        $this->enforceWageBudget($world, $limits['weekly_payroll_minor_units']);
    }

    /** @param array<string, mixed> $world
     * @return array{weeks_remaining: int, weekly_payroll_minor_units: int, base_wage_budget_minor_units: int, maximum_wage_budget_minor_units: int, seasonal_wage_budget_headroom_minor_units: int, max_transfer_to_wage_weekly_minor_units: int, max_wage_to_transfer_weekly_minor_units: int}
     */
    private function budgetAllocationLimits(array $world): array
    {
        $economy = $world['economy'];
        $human = (int) $world['human_club_key'];
        $weeklyPayroll = 0;
        foreach ($world['players'] as $player) {
            if ((int) $player['club_key'] === $human) {
                $weeklyPayroll += (int) ($player['contract']['weekly_wage_minor_units'] ?? 0);
            }
        }
        $weeksRemaining = max(1, 53 - (int) ($world['calendar']['week'] ?? 1));
        $reserved = 0;
        foreach ($economy['pending_bids'] as $bid) {
            if (in_array($bid['status'], ['pending', 'contract_pending'], true)) {
                $reserved += (int) $bid['amount_minor_units'];
            }
        }
        $availableTransferBudget = max(0, (int) $economy['transfer_budget_minor_units'] - $reserved);
        $baseWageBudget = max(0, (int) ($economy['base_wage_budget_minor_units'] ?? $economy['wage_budget_minor_units']));
        $maximumWageBudget = intdiv($baseWageBudget * self::MAXIMUM_WAGE_BUDGET_PERCENT, 100);
        $seasonalHeadroom = max(0, $maximumWageBudget - (int) $economy['wage_budget_minor_units']);

        return [
            'weeks_remaining' => $weeksRemaining,
            'weekly_payroll_minor_units' => $weeklyPayroll,
            'base_wage_budget_minor_units' => $baseWageBudget,
            'maximum_wage_budget_minor_units' => $maximumWageBudget,
            'seasonal_wage_budget_headroom_minor_units' => $seasonalHeadroom,
            'max_transfer_to_wage_weekly_minor_units' => min(
                $seasonalHeadroom,
                intdiv($availableTransferBudget, $weeksRemaining),
            ),
            'max_wage_to_transfer_weekly_minor_units' => max(0, (int) $economy['wage_budget_minor_units'] - $weeklyPayroll),
        ];
    }

    /** @param array<string, mixed> $world */
    private function ensureWageCovenantAllowsSigning(array $world, int $weeklyWage): void
    {
        $limits = $this->budgetAllocationLimits($world);
        $projectedPayroll = $limits['weekly_payroll_minor_units'] + $weeklyWage;
        if ($projectedPayroll > $limits['maximum_wage_budget_minor_units']) {
            throw new \DomainException(
                'The chairman has blocked this signing because it would breach the club\'s wage covenant of 125% of the season\'s base wage budget.'
            );
        }
    }

    /** @param array<string, mixed> $world
     * @return array{eligible: bool, affordable: bool, within_seasonal_limit: bool, weekly_shortfall_minor_units: int, weeks_remaining: int, cost_minor_units: int}
     */
    private function wageBudgetReallocation(array $world): array
    {
        $economy = $world['economy'];
        $human = (int) $world['human_club_key'];
        $weeklyPayroll = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $shortfall = max(0, $weeklyPayroll - (int) $economy['wage_budget_minor_units']);
        $weeksRemaining = max(1, 53 - (int) ($world['calendar']['week'] ?? 1));
        $cost = $shortfall * $weeksRemaining;
        $reserved = array_sum(array_column(array_filter(
            $economy['pending_bids'],
            fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true),
        ), 'amount_minor_units'));
        $availableTransferBudget = max(0, (int) $economy['transfer_budget_minor_units'] - $reserved);
        $baseWageBudget = max(0, (int) ($economy['base_wage_budget_minor_units'] ?? $economy['wage_budget_minor_units']));
        $maximumWageBudget = intdiv($baseWageBudget * self::MAXIMUM_WAGE_BUDGET_PERCENT, 100);

        return [
            'eligible' => $shortfall > 0,
            'affordable' => $shortfall > 0 && $cost <= $availableTransferBudget,
            'within_seasonal_limit' => (int) $economy['wage_budget_minor_units'] + $shortfall <= $maximumWageBudget,
            'weekly_shortfall_minor_units' => $shortfall,
            'weeks_remaining' => $weeksRemaining,
            'cost_minor_units' => $cost,
        ];
    }

    /** @param array<string, mixed> $world */
    private function enforceWageBudget(array &$world, int $weeklyPayroll): void
    {
        $economy = &$world['economy'];
        $review = &$economy['budget_review'];
        $overage = max(0, $weeklyPayroll - (int) $economy['wage_budget_minor_units']);
        $review['weekly_payroll_minor_units'] = $weeklyPayroll;
        $review['wage_overage_minor_units'] = $overage;
        if ($overage === 0) {
            $review['status'] = 'within-budget';
            $review['over_budget_weeks'] = 0;
            $review['board_confidence_change'] = 0;
            $review['warning'] = null;

            return;
        }
        $human = (int) $world['human_club_key'];
        $listed = array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human && ($player['listed'] ?? false));
        $review['over_budget_weeks'] = (int) ($review['over_budget_weeks'] ?? 0) + 1;
        $patience = max(0, min(100, (int) ($world['living']['board']['chairman_profile']['patience'] ?? 55)));
        $severity = min(100, intdiv($overage * 100, max(1, (int) $economy['wage_budget_minor_units'])));
        $confidenceLoss = max(1, (int) ceil((1 + intdiv($severity, 25)) * (140 - $patience) / 100));
        if ($listed !== []) {
            $confidenceLoss = max(1, intdiv($confidenceLoss + 1, 2));
        }
        $world['living']['board']['confidence'] = max(
            0,
            (int) $world['living']['board']['confidence'] - $confidenceLoss,
        );
        $review['board_confidence_change'] = -$confidenceLoss;
        if ($listed !== []) {
            $review['status'] = 'players-listed';
            $review['warning'] = 'The wage bill remains over budget. The chairman is waiting for listed players to be sold.';

            return;
        }
        $deadline = 2 + intdiv(max(0, min(100, $patience)), 25);
        if ($review['over_budget_weeks'] < $deadline) {
            $review['status'] = 'action-required';
            $review['warning'] = "The chairman has ordered wage reductions. Transfer list players within {$deadline} weeks or the board may force a sale.";

            return;
        }
        $candidates = array_values(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human && $player['position'] !== 'Goalkeeper',
        ));
        if (count($candidates) <= 10) {
            return;
        }
        usort($candidates, fn (array $left, array $right): int => [
            (int) $right['contract']['weekly_wage_minor_units'],
            (int) $right['ability'],
        ] <=> [
            (int) $left['contract']['weekly_wage_minor_units'],
            (int) $left['ability'],
        ]);
        $sold = $candidates[0];
        $playerIndex = $this->playerIndex($world, (int) $sold['player_key']);
        $buyer = 1 + (((int) $sold['player_key'] + (int) $economy['market_tick']) % max(1, count($world['clubs']) - 1));
        if ($buyer === $human) {
            $buyer = ($buyer + 1) % count($world['clubs']);
        }
        $fee = intdiv(PlayerValuation::forPlayer($sold) * 9, 10);
        $world['players'][$playerIndex]['club_key'] = $buyer;
        unset($world['players'][$playerIndex]['squad_status']);
        $world['players'][$playerIndex]['listed'] = false;
        $world['players'][$playerIndex]['last_transfer_tick'] = $economy['market_tick'];
        $this->post($economy, 'forced-player-sale', $fee, 'Chairman sold '.$sold['name'].' to reduce the wage bill');
        $economy['transfer_budget_minor_units'] += $fee;
        $this->recordTransfer(
            $world,
            (int) $sold['player_key'],
            $world['clubs'][$human]['name'],
            $world['clubs'][$buyer]['name'],
            $fee,
            true,
        );
        $review['status'] = 'forced-sale';
        $review['over_budget_weeks'] = 0;
        $review['warning'] = 'The chairman intervened and sold '.$sold['name'].' because no players were transfer listed.';
    }

    /** @param array<string, mixed> $world */
    private function ensureEconomy(array &$world): void
    {
        ContractClock::ensure($world);
        foreach ($world['players'] as &$player) {
            $player['transfer_history'] = $this->transferHistory($player['transfer_history'] ?? null);
            if ((int) $player['age'] < 18) {
                $player['contract']['weekly_wage_minor_units'] = PlayerWage::YOUTH_WEEKLY_WAGE_MINOR_UNITS;
                $player['contract']['youth_contract'] = true;
            } else {
                $player['contract']['weekly_wage_minor_units'] ??= PlayerWage::forPlayer($player);
            }
            $player['contract']['promised_role'] ??= (int) $player['player_key'] % 20 < 11 ? 'First team' : 'Squad player';
            $player['contract']['renewal_cooldown_until_tick'] ??= null;
            $player['listed'] ??= (int) $player['club_key'] !== (int) $world['human_club_key'] && (int) $player['player_key'] % 7 === 0;
            if ((int) $player['age'] < 18) {
                $player['listed'] = false;
            }
            $player['last_transfer_tick'] ??= null;
        }
        unset($player);
        if (isset($world['economy'])) {
            $this->upgradeFinancialModel($world);
            $world['economy']['base_wage_budget_minor_units'] ??= (int) $world['economy']['wage_budget_minor_units'];
            $world['economy']['budget_allocations'] ??= [];
            $world['economy']['overdraft_limit_minor_units'] = ClubOverdraft::limitForClub(
                $world,
                (int) $world['human_club_key'],
            );
            $world['economy']['overdraft_review'] ??= [
                'active' => false,
                'listed_player_count' => 0,
                'warning' => null,
            ];
            ChairmanContribution::ensure($world);
            $world['economy']['transfer_history'] = $this->transferHistory($world['economy']['transfer_history'] ?? null);
            foreach ($world['economy']['transfer_history'] as &$entry) {
                $entry += [
                    'player_key' => -1,
                    'season' => (int) $world['calendar']['season'],
                    'week' => max(1, (int) ($entry['tick'] ?? 1)),
                    'forced' => false,
                ];
            }
            unset($entry);
            $world['economy']['free_agent_negotiations'] ??= [];
            $world['economy']['last_interest_report'] ??= null;
            $world['economy']['computer_transfers'] ??= [];
            $world['economy']['budget_review'] ??= [
                'season' => (int) $world['calendar']['season'],
                'weekly_payroll_minor_units' => 0, 'wage_overage_minor_units' => 0,
                'over_budget_weeks' => 0, 'board_confidence_change' => 0,
                'status' => 'within-budget', 'warning' => null,
            ];
            $review = &$world['economy']['budget_review'];
            $isNewSeason = in_array(
                $world['calendar']['stage'] ?? null,
                ['preseason-weeks', 'pre-season'],
                true,
            ) && (int) ($review['season'] ?? 0) === (int) $world['calendar']['season'];
            if ($isNewSeason && ! array_key_exists('transfer_allocation_funded', $review)) {
                $allocationDecision = NewSeasonTransferAllocation::apply(
                    $world,
                    (int) $world['economy']['transfer_budget_minor_units'],
                );
                $review['transfer_allocation_funded'] = true;
                $review['transfer_allocation_decision'] = $allocationDecision['decision'];
                $review['proposed_transfer_budget_minor_units'] = $allocationDecision['proposed_budget_minor_units'];
                $review['chairman_cash_input_minor_units'] = $allocationDecision['chairman_cash_input_minor_units'];
            }
            unset($review);
            $this->pruneIncomingOffers($world);

            return;
        }
        $world['economy'] = [
            'financial_model_version' => 2,
            'cash_minor_units' => 5000000000, 'transfer_budget_minor_units' => 3000000000,
            'base_wage_budget_minor_units' => 50000000,
            'wage_budget_minor_units' => 50000000,
            'overdraft_limit_minor_units' => ClubOverdraft::limitForClub($world, (int) $world['human_club_key']),
            'embargo' => false,
            'overdraft_review' => [
                'active' => false,
                'listed_player_count' => 0,
                'warning' => null,
            ],
            'registration_limit' => HumanSquad::MAIN_LIMIT,
            'squad_limit' => HumanSquad::TOTAL_LIMIT, 'market_tick' => 0,
            'pending_bids' => [], 'free_agent_negotiations' => [], 'incoming_offers' => [[
                'offer_key' => 'opening-offer', 'player_key' => 19, 'club_key' => 1,
                'amount_minor_units' => 360000000, 'status' => 'pending',
            ]],
            'free_agents' => [[
                'free_agent_key' => 'fa-1', 'name' => 'Jamie Mercer', 'position' => 'Centre midfield',
                'age' => 25, 'country' => 'England', 'skill' => 'Good', 'ability' => 142,
                'former_club_reputation' => 'National',
                'weekly_wage_minor_units' => 1250000, 'compensation_minor_units' => 0,
            ]],
            'ledger' => [[
                'tick' => 0, 'category' => 'opening-balance', 'amount_minor_units' => 2500000000,
                'balance_minor_units' => 2500000000, 'description' => 'Opening club balance',
            ]],
            'transfer_history' => [],
            'computer_transfers' => [],
        ];
        ChairmanContribution::ensure($world);
    }

    /** @param array<string, mixed> $world */
    private function upgradeFinancialModel(array &$world): void
    {
        $economy = &$world['economy'];
        if ((int) ($economy['financial_model_version'] ?? 1) >= 2) {
            return;
        }

        $previousCash = (int) $economy['cash_minor_units'];
        $cashAdjustment = max(0, $previousCash);
        $economy['cash_minor_units'] += $cashAdjustment;
        $economy['transfer_budget_minor_units'] = (int) $economy['transfer_budget_minor_units'] * 2;
        if (isset($economy['incoming_offers']) && is_array($economy['incoming_offers'])) {
            foreach ($economy['incoming_offers'] as &$offer) {
                $offer['amount_minor_units'] = (int) $offer['amount_minor_units'] * 2;
            }
            unset($offer);
        }
        if (isset($economy['pending_bids']) && is_array($economy['pending_bids'])) {
            foreach ($economy['pending_bids'] as &$bid) {
                if (! in_array($bid['status'] ?? null, ['pending', 'contract_pending', 'contract_rejected'], true)) {
                    continue;
                }
                $bid['amount_minor_units'] = (int) $bid['amount_minor_units'] * 2;
                if (isset($bid['agent_fee_minor_units'])) {
                    $bid['agent_fee_minor_units'] = (int) $bid['agent_fee_minor_units'] * 2;
                }
            }
            unset($bid);
        }
        if (isset($economy['free_agents']) && is_array($economy['free_agents'])) {
            foreach ($economy['free_agents'] as &$freeAgent) {
                $freeAgent['compensation_minor_units'] = (int) ($freeAgent['compensation_minor_units'] ?? 0) * 2;
            }
            unset($freeAgent);
        }
        if ($cashAdjustment > 0) {
            $economy['ledger'][] = [
                'tick' => (int) ($economy['market_tick'] ?? 0),
                'category' => 'market-revaluation',
                'amount_minor_units' => $cashAdjustment,
                'balance_minor_units' => (int) $economy['cash_minor_units'],
                'description' => 'Club cash adjusted for the revised transfer market',
            ];
            $economy['ledger'] = array_slice($economy['ledger'], -260);
        }
        $economy['financial_model_version'] = 2;
    }

    /** @param array<string, mixed> $world
     * @return array<string, mixed>
     */
    private function project(array $world): array
    {
        $economy = $world['economy'];
        $economy['registration_limit'] = HumanSquad::MAIN_LIMIT;
        $economy['squad_limit'] = HumanSquad::TOTAL_LIMIT;
        $squadCounts = HumanSquad::counts($world);
        $economy['main_squad_count'] = $squadCounts['main'];
        $economy['reserve_squad_count'] = $squadCounts['reserve'];
        $economy['overall_squad_count'] = $squadCounts['total'];
        $reservedTransferFunds = array_sum(array_column(array_filter($economy['pending_bids'], fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true)), 'amount_minor_units'));
        $economy['reserved_transfer_funds_minor_units'] = $reservedTransferFunds;
        $economy['available_transfer_funds_minor_units'] = max(0, min(
            (int) $economy['transfer_budget_minor_units'] - $reservedTransferFunds,
            (int) $economy['cash_minor_units'] - $reservedTransferFunds,
        ));
        $human = (int) $world['human_club_key'];
        $currentWeeklyWages = array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $human),
        ));
        $economy['budget_review']['weekly_payroll_minor_units'] = $currentWeeklyWages;
        $economy['available_wage_budget_minor_units'] =
            (int) $economy['wage_budget_minor_units'] - $currentWeeklyWages;
        $economy['wage_budget_reallocation'] = $this->wageBudgetReallocation($world);
        $economy['budget_allocation'] = $this->budgetAllocationLimits($world);
        $clubs = $world['clubs'];
        $players = array_map(function (array $player) use ($clubs, $human, $world): array {
            $valuation = PlayerValuation::forPlayer($player);
            $isOwned = (int) $player['club_key'] === $human;
            $restriction = $this->transferRestriction($world, $player);

            return [
                'selection_key' => $player['player_key'], 'name' => $player['name'], 'position' => $player['position'],
                'age' => $player['age'], 'country' => $player['country'] ?? 'England', 'skill' => $player['skill'], 'club_name' => $clubs[$player['club_key']]['name'],
                'is_owned' => $isOwned, 'listed' => (bool) ($player['listed'] ?? false),
                'signing_eligibility' => [
                    'eligible' => $restriction === null,
                    'reason' => $restriction,
                    'reputation_concern' => ! $isOwned && $this->hasReputationConcern($world, $player),
                ],
                'retiring_this_season' => LivingCareerEngine::retiresThisSeason($player),
                'squad_status' => $isOwned && HumanSquad::isReserve($player) ? HumanSquad::RESERVE : HumanSquad::MAIN,
                'valuation_minor_units' => $valuation,
                'asking_price_minor_units' => TransferAskingPrice::forPlayer(
                    $player,
                    $clubs[(int) $player['club_key']],
                    ContractClock::current($world),
                ),
                'contract' => [
                    ...$player['contract'],
                    'games_remaining' => ContractClock::gamesRemaining($world, $player),
                ],
                'release_cost_minor_units' => $isOwned ? $this->releaseCost($world, $player) : 0,
                'transfer_history' => $this->transferHistory($player['transfer_history'] ?? null),
                'player_history' => $this->playerHistory($player['player_history'] ?? null),
                'renewal' => [
                    'status' => $player['contract']['renewal_status'] ?? 'available',
                    'expired' => (int) $player['age'] >= 18 && ContractClock::isExpired($world, $player),
                    'attempts' => (int) ($player['contract']['renewal_attempts'] ?? 0),
                    'attempts_remaining' => max(0, 3 - (int) ($player['contract']['renewal_attempts'] ?? 0)),
                    'minimum_weekly_wage_minor_units' => $this->renewalDemand($world, $player),
                    'minimum_signing_fee_minor_units' => $this->renewalSigningFee($world, $player),
                ],
                'projected_weekly_wage_minor_units' => intdiv(PlayerWage::forPlayer($player) * 11, 10),
                'skills' => PlayerSkillProfile::forPlayer($player),
                'scout_report' => PlayerScoutReport::forPlayer($player, ! $isOwned),
                'statistics' => $this->playerStatistics($world, $player),
            ];
        }, $world['players']);
        $offers = array_map(function (array $offer) use ($world, $clubs): array {
            $player = $world['players'][$this->playerIndex($world, (int) $offer['player_key'])];
            $gamesRemaining = ContractClock::gamesRemaining($world, $player);

            return array_merge(array_diff_key($offer, ['player_key' => true, 'club_key' => true]), [
                'selection_key' => (int) $player['player_key'],
                'player_name' => $player['name'], 'club_name' => $clubs[$offer['club_key']]['name'],
                'player_age' => (int) $player['age'], 'player_position' => $player['position'],
                'player_skill' => $player['skill'],
                'valuation_minor_units' => PlayerValuation::forPlayer($player),
                'weekly_wage_minor_units' => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
                'contract_years_remaining' => (int) ceil($gamesRemaining / ContractClock::GAMES_PER_YEAR),
                'contract_games_remaining' => $gamesRemaining,
            ]);
        }, $economy['incoming_offers']);
        $clubFinances = [];
        foreach ($clubs as $clubKey => $club) {
            $clubFinances[$club['name']] = $this->clubFinanceSummary($world, (int) $clubKey);
        }
        $clubDirectory = [];
        foreach ($clubs as $clubKey => $club) {
            $squad = array_values(array_filter(
                $world['players'],
                fn (array $player): bool => (int) $player['club_key'] === (int) $clubKey,
            ));
            $clubDirectory[] = [
                'name' => (string) $club['name'],
                'division' => (string) $club['division'],
                'country' => ClubCountry::resolve((string) ($club['country'] ?? 'England'), $squad),
                'reputation' => (string) ($club['reputation'] ?? 'National'),
                'default_formation' => (string) ($club['default_formation'] ?? '4-4-2-standard'),
                'default_tactics' => TeamTactics::normalize($club['default_tactics'] ?? []),
            ];
        }

        return [
            'finance' => array_diff_key($economy, ['free_agents' => true, 'incoming_offers' => true, 'rejected_offers' => true, 'shortlist_keys' => true]),
            'shortlist' => $this->shortlistView($world),
            'market' => array_values(array_filter($players, fn (array $player): bool => ! $player['is_owned'] && (int) $player['age'] >= 18)),
            'squad_contracts' => array_values(array_filter($players, fn (array $player): bool => $player['is_owned'])),
            'youth_players' => array_values(array_filter($players, fn (array $player): bool => ! $player['is_owned'] && (int) $player['age'] < 18)),
            'club_finances' => $clubFinances,
            'club_directory' => $clubDirectory,
            'free_agents' => array_map(fn (array $player): array => [
                'free_agent_key' => $player['free_agent_key'], 'name' => $player['name'],
                'signing_eligibility' => [
                    'eligible' => $this->freeAgentRestriction($world, $player) === null,
                    'reason' => $this->freeAgentRestriction($world, $player),
                    'reputation_concern' => isset($player['former_club_reputation']) && $this->hasReputationConcernAgainst($world, (int) $player['ability'], (string) $player['former_club_reputation']),
                ],
                'position' => $player['position'], 'age' => $player['age'], 'country' => $player['country'] ?? 'England', 'skill' => $player['skill'],
                'weekly_wage_minor_units' => $player['weekly_wage_minor_units'],
                'compensation_minor_units' => $player['compensation_minor_units'],
                'transfer_history' => $this->transferHistory($player['transfer_history'] ?? null),
                'player_history' => $this->playerHistory($player['player_history'] ?? null),
                'skills' => PlayerSkillProfile::forPlayer($player),
                'scout_report' => PlayerScoutReport::forPlayer($player, true),
            ], $economy['free_agents']), 'incoming_offers' => $offers,
        ];
    }

    /** @param array<string, mixed> $world */
    private function recordTransfer(array &$world, int $playerKey, string $fromClub, string $toClub, int $amount, bool $forced = false, bool $managerInvolved = true): void
    {
        $playerIndex = $this->playerIndex($world, $playerKey);
        $entry = [
            'player_key' => $playerKey,
            'player_name' => $world['players'][$playerIndex]['name'],
            'from_club' => $fromClub,
            'to_club' => $toClub,
            'amount_minor_units' => $amount,
            'season' => (int) $world['calendar']['season'],
            'week' => (int) $world['calendar']['week'],
            'tick' => (int) $world['economy']['market_tick'],
            'forced' => $forced,
        ];
        $world['players'][$playerIndex]['transfer_history'] = $this->transferHistory($world['players'][$playerIndex]['transfer_history'] ?? null);
        $world['players'][$playerIndex]['transfer_history'][] = $entry;
        if ($managerInvolved) {
            $world['economy']['transfer_history'] = $this->transferHistory($world['economy']['transfer_history'] ?? null);
            $world['economy']['transfer_history'][] = $entry;
        }
        if ($managerInvolved && isset($world['living']['manager']['reputation'])) {
            $world['living']['manager']['transfer_history'] = $this->transferHistory($world['living']['manager']['transfer_history'] ?? null);
            $world['living']['manager']['transfer_history'][] = $entry;
        }
    }

    /** @return list<array<string, mixed>> */
    private function transferHistory(mixed $history): array
    {
        if (! is_array($history)) {
            return [];
        }

        return array_values(array_filter($history, 'is_array'));
    }

    /** @return list<array<string, mixed>> */
    private function playerHistory(mixed $history): array
    {
        if (! is_array($history)) {
            return [];
        }

        return array_values(array_filter($history, 'is_array'));
    }

    /** @param array<string, mixed> $world */
    private function pruneIncomingOffers(array &$world): void
    {
        $human = (int) $world['human_club_key'];
        $ownedPlayerKeys = array_fill_keys(array_column(array_filter(
            $world['players'],
            fn (array $player): bool => (int) $player['club_key'] === $human
                && (int) $player['age'] >= 18,
        ), 'player_key'), true);

        $world['economy']['incoming_offers'] = array_values(array_filter(
            $world['economy']['incoming_offers'] ?? [],
            fn (array $offer): bool => ($offer['status'] ?? 'pending') === 'pending'
                && isset($ownedPlayerKeys[(int) ($offer['player_key'] ?? -1)])
                && isset($world['clubs'][(int) ($offer['club_key'] ?? -1)])
                && $this->transferDestinations->playerWillConsider(
                    $world,
                    $world['players'][$this->playerIndex($world, (int) $offer['player_key'])],
                    (int) $offer['club_key'],
                ),
        ));
    }

    /**
     * @param  array<string, mixed>  $world
     * @return array{balance_minor_units: int, transfer_budget_minor_units: int, available_transfer_funds_minor_units: int, wage_budget_minor_units: int, available_wage_budget_minor_units: int, squad_value_minor_units: int, overdraft_limit_minor_units: int}
     */
    private function clubFinanceSummary(array $world, int $clubKey): array
    {
        if ($clubKey === (int) $world['human_club_key']) {
            $reserved = (int) array_sum(array_column(array_filter(
                $world['economy']['pending_bids'],
                fn (array $bid): bool => in_array($bid['status'], ['pending', 'contract_pending'], true),
            ), 'amount_minor_units'));
            $availableTransferFunds = min(
                (int) $world['economy']['cash_minor_units'] - $reserved,
                (int) $world['economy']['transfer_budget_minor_units'] - $reserved,
            );

            return [
                'balance_minor_units' => (int) $world['economy']['cash_minor_units'],
                'transfer_budget_minor_units' => (int) $world['economy']['transfer_budget_minor_units'],
                'available_transfer_funds_minor_units' => $availableTransferFunds > 0 ? $availableTransferFunds : 0,
                'wage_budget_minor_units' => (int) $world['economy']['wage_budget_minor_units'],
                'available_wage_budget_minor_units' => (int) $world['economy']['wage_budget_minor_units']
                    - $this->clubWeeklyPayroll($world, $clubKey),
                'squad_value_minor_units' => $this->clubSquadValue($world, $clubKey),
                'overdraft_limit_minor_units' => (int) $world['economy']['overdraft_limit_minor_units'],
            ];
        }

        $package = ClubFinancialPackage::forClub($world, $clubKey);

        return [
            'balance_minor_units' => $package['balance_minor_units'],
            'transfer_budget_minor_units' => $package['transfer_budget_minor_units'],
            'available_transfer_funds_minor_units' => $package['available_transfer_funds_minor_units'],
            'wage_budget_minor_units' => $package['wage_budget_minor_units'],
            'available_wage_budget_minor_units' => $package['available_wage_budget_minor_units'],
            'squad_value_minor_units' => $this->clubSquadValue($world, $clubKey),
            'overdraft_limit_minor_units' => $package['overdraft_limit_minor_units'],
        ];
    }

    /** @param array<string, mixed> $world */
    private function clubSquadValue(array $world, int $clubKey): int
    {
        return array_sum(array_map(
            fn (array $player): int => PlayerValuation::forPlayer($player),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $clubKey),
        ));
    }

    /** @param array<string, mixed> $world */
    private function clubWeeklyPayroll(array $world, int $clubKey): int
    {
        return array_sum(array_map(
            fn (array $player): int => (int) ($player['contract']['weekly_wage_minor_units'] ?? 0),
            array_filter($world['players'], fn (array $player): bool => (int) $player['club_key'] === $clubKey),
        ));
    }

    /** @param array<string, mixed> $world
     * @param  array<string, mixed>  $player
     * @return array<string, int|list<array{fixture_index: int, rating_tenths: int}>>
     */
    private function playerStatistics(array $world, array $player): array
    {
        $playerKey = (int) $player['player_key'];
        $statistics = $world['season_statistics']['players'][$playerKey] ?? [];
        $public = [
            'appearances' => (int) ($statistics['appearances'] ?? 0),
            'substitute_appearances' => (int) ($statistics['substitute_appearances'] ?? 0),
            'goals' => (int) ($statistics['goals'] ?? 0),
            'assists' => (int) ($statistics['assists'] ?? 0),
            'yellow_cards' => (int) ($statistics['yellow_cards'] ?? 0),
            'red_cards' => (int) ($statistics['red_cards'] ?? 0),
        ];
        if ($player['position'] === 'Goalkeeper') {
            $public['goals_conceded'] = (int) ($statistics['goals_conceded'] ?? 0);
        }
        if ($public['appearances'] > 0 && isset($statistics['rating_total_tenths'])) {
            $public['average_rating_tenths'] = (int) round((int) $statistics['rating_total_tenths'] / $public['appearances']);
        }
        $public['recent_performance_ratings'] = array_values(array_map(
            fn (array $rating): array => [
                'fixture_index' => (int) $rating['fixture_index'],
                'rating_tenths' => (int) $rating['rating_tenths'],
            ],
            array_slice($statistics['performance_ratings'] ?? [], -4),
        ));

        return $public;
    }

    /** @param array<string, mixed> $world */
    private function playerIndex(array $world, int $playerKey): int
    {
        $index = array_search($playerKey, array_column($world['players'], 'player_key'), true);
        if ($index === false) {
            throw new \DomainException('The selected player no longer exists.');
        }

        return $index;
    }
}
