#!/usr/bin/env python3
"""Clean-room scaffolding for the verified parts of the 2-0 match engine.

This deliberately does not invent football labels for unresolved state ids.
It is a testable transcription of the control structure found in 2-0.EXE,
not yet a complete playable engine.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from enum import IntEnum
from typing import Callable


def action_attribute_base(
    *, action_id: int, role_id: int, variant_id: int,
    role_action_map: bytes, pattern_values: bytes,
) -> int:
    """Exact two-stage lookup at 04:a28f-04:a2bc.

    ``pattern_values`` is the raw table including its leading value and blank
    variant row zero. Runtime variant ids are one-based (1..16).
    """
    if not 0 <= action_id < 22 or not 0 <= role_id < 14:
        raise ValueError("action_id or role_id outside the recovered tables")
    if not 1 <= variant_id <= 16:
        raise ValueError("variant_id outside one-based 1..16 range")
    slot = role_action_map[role_id * 22 + action_id]
    return pattern_values[variant_id * 22 + slot]


def effective_action_strength(
    *, base_attribute: int, ability_limit: int, contextual_factor: int,
    impaired: bool = False, live_bonus: int = 0,
    bonus_enabled_for_action: bool = False, home_boost: bool = False,
) -> int:
    """Integer transcription of 04:a2bf and 04:193b-04:198c.

    ``ability_limit`` is the already capped value calculated at 04:a263-a28c.
    The caller supplies the context factor assembled at 04:18bd-04:1919.
    """
    raw = (base_attribute * ability_limit) >> 5
    if impaired:
        raw >>= 1
    value = ((contextual_factor * raw) >> 8) + (raw >> 2)
    if bonus_enabled_for_action:
        value += live_bonus
    if home_boost:
        value += value >> 4
    return max(value, 1)


class LiveState(IntEnum):
    IDLE = 0
    PREPARE_KICK_OFF = 1
    EXECUTE_KICK_OFF = 2  # provisional football label
    EXECUTE_ORDINARY_RESTART = 3
    STATE_4_UNDISPATCHED = 4
    DEVELOP_POSSESSION = 5  # provisional football label
    RESOLVE_ATTACKING_ATTEMPT = 6
    PREPARE_CORNER = 7
    PREPARE_PENALTY = 8
    PREPARE_GOAL_KICK = 9
    PREPARE_FREE_KICK = 10
    EXECUTE_SET_PIECE = 11  # provisional football label
    STATE_12_UNDISPATCHED = 12
    RECEIVE_OR_CONTEST_BALL = 13


# Exact segment:offset targets used by 04:7197.
STATE_HANDLER_ADDRESS = {
    LiveState.PREPARE_KICK_OFF: "04:54ed",
    LiveState.EXECUTE_KICK_OFF: "04:55c1",
    LiveState.EXECUTE_ORDINARY_RESTART: "04:55fb",
    LiveState.DEVELOP_POSSESSION: "04:431a",
    LiveState.RESOLVE_ATTACKING_ATTEMPT: "04:4d77",
    LiveState.PREPARE_CORNER: "04:5aa2",
    LiveState.PREPARE_PENALTY: "04:5c8d",
    LiveState.PREPARE_GOAL_KICK: "04:5b86",
    LiveState.PREPARE_FREE_KICK: "04:5da3",
    LiveState.EXECUTE_SET_PIECE: "04:5fc5",
    LiveState.RECEIVE_OR_CONTEST_BALL: "04:44ac",
}


@dataclass
class LivePlayer:
    """Known fields in the 25-byte live record at DS:598d + index*25."""

    raw: bytearray = field(default_factory=lambda: bytearray(25))

    @property
    def state(self) -> LiveState:
        return LiveState(self.raw[0x13])

    @state.setter
    def state(self, value: LiveState) -> None:
        self.raw[0x13] = int(value)

    @property
    def persistent_player_id(self) -> int:
        return int.from_bytes(self.raw[0x0E:0x10], "little")

    @persistent_player_id.setter
    def persistent_player_id(self, value: int) -> None:
        self.raw[0x0E:0x10] = value.to_bytes(2, "little")


@dataclass
class MatchClock:
    primary: int = 91
    half_boundary: int = 45
    delay: int = 0
    progress: int = 0
    overflow: int = 0
    at_boundary: bool = False

    def install_extra_phase(self) -> None:
        """Exact assignments from 04:80b3; phase label is provisional."""
        self.primary = 31
        self.progress = 89
        self.at_boundary = False
        self.half_boundary = 15
        self.delay = 0


@dataclass
class MatchState:
    players: list[LivePlayer] = field(
        default_factory=lambda: [LivePlayer() for _ in range(22)]
    )
    score: list[int] = field(default_factory=lambda: [0, 0])
    clock: MatchClock = field(default_factory=MatchClock)
    active_player: int = 0
    other_player: int = 0
    side_selector: int = 0

    def dispatch(
        self, handlers: dict[LiveState, Callable[["MatchState", LivePlayer], None]]
    ) -> None:
        """Control shape of 04:7197, excluding unresolved common tail logic."""
        player = self.players[self.active_player]
        handler = handlers.get(player.state)
        if handler is not None:
            handler(self, player)

    def commit_goal(self, scoring_side: int) -> None:
        """The irreversible score mutation at 04:5303-530c."""
        if scoring_side not in (0, 1):
            raise ValueError("scoring_side must be 0 or 1")
        self.score[scoring_side] = (self.score[scoring_side] + 1) & 0xFF

    def rollback_disallowed_goal(self, scoring_side: int) -> None:
        """The score rollback at 04:5393-53a4."""
        if scoring_side not in (0, 1):
            raise ValueError("scoring_side must be 0 or 1")
        self.score[scoring_side] = (self.score[scoring_side] - 1) & 0xFF


def _self_test() -> None:
    state = MatchState()
    assert len(state.players) == 22
    assert all(len(player.raw) == 25 for player in state.players)
    assert (state.clock.primary, state.clock.half_boundary) == (91, 45)
    state.clock.install_extra_phase()
    assert (state.clock.primary, state.clock.progress, state.clock.half_boundary) == (
        31,
        89,
        15,
    )
    state.commit_goal(1)
    assert state.score == [0, 1]
    state.rollback_disallowed_goal(1)
    assert state.score == [0, 0]
    assert effective_action_strength(
        base_attribute=32, ability_limit=160, contextual_factor=64
    ) == 80


if __name__ == "__main__":
    _self_test()
    print("verified match-engine scaffolding: OK")
