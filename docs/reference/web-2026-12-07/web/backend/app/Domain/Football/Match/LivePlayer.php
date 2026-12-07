<?php

namespace App\Domain\Football\Match;

final class LivePlayer
{
    public const RECORD_SIZE = 25;

    public function __construct(private string $record = "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\x05\0\0\0\0\0\0\0\0")
    {
        if (strlen($record) !== self::RECORD_SIZE) {
            throw new \InvalidArgumentException('A live player record must contain exactly 25 bytes.');
        }
    }

    public static function initialise(int $persistentPlayerId, int $liveSlot): self
    {
        $player = new self;
        $player->setPersistentPlayerId($persistentPlayerId);
        $player->setLiveSlot($liveSlot);

        return $player;
    }

    public function bytes(): string
    {
        return $this->record;
    }

    public function persistentPlayerId(): int
    {
        $unpacked = unpack('vplayer_id', substr($this->record, 0x0E, 2));
        if ($unpacked === false) {
            throw new \UnexpectedValueException('The live player ID bytes could not be decoded.');
        }

        return $unpacked['player_id'];
    }

    public function setPersistentPlayerId(int $persistentPlayerId): void
    {
        $this->assertByteRange($persistentPlayerId, 0xFFFF, 'Persistent player ID');
        $this->replace(0x0E, pack('v', $persistentPlayerId));
    }

    public function liveSlot(): int
    {
        return ord($this->record[0x07]);
    }

    public function setLiveSlot(int $liveSlot): void
    {
        $this->setByte(0x07, $liveSlot, 'Live slot');
    }

    public function actionState(): PlayerActionState
    {
        return PlayerActionState::from(ord($this->record[0x13]));
    }

    public function setActionState(PlayerActionState $state): void
    {
        $this->setByte(0x13, $state->value, 'Action state');
    }

    public function actionBonus(): int
    {
        return ord($this->record[0x12]);
    }

    public function setActionBonus(int $bonus): void
    {
        $this->setByte(0x12, $bonus, 'Action bonus');
    }

    public function impaired(): bool
    {
        return ord($this->record[0x16]) !== 0;
    }

    public function setImpairment(int $value): void
    {
        $this->setByte(0x16, $value, 'Impairment');
    }

    public function activityCounter(): int
    {
        return ord($this->record[0x17]);
    }

    public function setActivityCounter(int $value): void
    {
        $this->setByte(0x17, $value, 'Activity counter');
    }

    private function setByte(int $offset, int $value, string $field): void
    {
        $this->assertByteRange($value, 0xFF, $field);
        $this->replace($offset, chr($value));
    }

    private function replace(int $offset, string $bytes): void
    {
        $this->record = substr_replace($this->record, $bytes, $offset, strlen($bytes));
    }

    private function assertByteRange(int $value, int $maximum, string $field): void
    {
        if ($value < 0 || $value > $maximum) {
            throw new \InvalidArgumentException("{$field} is outside its recovered storage range.");
        }
    }
}
