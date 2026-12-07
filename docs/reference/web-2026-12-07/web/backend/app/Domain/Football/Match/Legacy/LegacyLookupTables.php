<?php

namespace App\Domain\Football\Match\Legacy;

final readonly class LegacyLookupTables
{
    public const ACTION_COUNT = 22;

    public const ROLE_COUNT = 14;

    public const VARIANT_COUNT = 16;

    public const ROLE_ACTION_VALUE_COUNT = self::ROLE_COUNT * self::ACTION_COUNT;

    public const PATTERN_VALUE_COUNT = (self::VARIANT_COUNT + 1) * self::ACTION_COUNT + 1;

    /**
     * @param  list<int>  $roleActionMap
     * @param  list<int>  $patternValues  Raw table with its leading value and blank variant row zero.
     */
    public function __construct(
        private array $roleActionMap,
        private array $patternValues,
    ) {
        if (count($roleActionMap) !== self::ROLE_ACTION_VALUE_COUNT) {
            throw new \InvalidArgumentException('The recovered role/action table must contain exactly 308 values.');
        }
        if (count($patternValues) !== self::PATTERN_VALUE_COUNT) {
            throw new \InvalidArgumentException('The raw recovered pattern table must contain exactly 375 values.');
        }
        foreach ($roleActionMap as $slot) {
            if ($slot < 1 || $slot > self::ACTION_COUNT) {
                throw new \InvalidArgumentException('Every recovered role/action slot must be in the one-based range 1..22.');
            }
        }
        foreach ($patternValues as $value) {
            if ($value < 0 || $value > 255) {
                throw new \InvalidArgumentException('Recovered pattern values must fit in one byte.');
            }
        }
    }

    public static function fromCsv(string $roleActionPath, string $patternPath): self
    {
        return new self(self::readCsvValues($roleActionPath), self::readCsvValues($patternPath));
    }

    public function actionAttributeBase(int $actionId, int $roleId, int $variantId): int
    {
        if ($actionId < 0 || $actionId >= self::ACTION_COUNT || $roleId < 0 || $roleId >= self::ROLE_COUNT) {
            throw new \InvalidArgumentException('Action ID or role ID is outside the recovered tables.');
        }
        if ($variantId < 1 || $variantId > self::VARIANT_COUNT) {
            throw new \InvalidArgumentException('Variant ID must use the recovered one-based range 1..16.');
        }

        $slot = $this->roleActionMap[$roleId * self::ACTION_COUNT + $actionId];

        return $this->patternValues[$variantId * self::ACTION_COUNT + $slot];
    }

    /** @return list<int> */
    private static function readCsvValues(string $path): array
    {
        $handle = fopen($path, 'rb');
        if ($handle === false) {
            throw new \RuntimeException("Unable to read recovered match table [{$path}].");
        }

        $values = [];
        try {
            while (($row = fgetcsv($handle, escape: '')) !== false) {
                foreach ($row as $cell) {
                    $cell = trim((string) $cell);
                    if ($cell === '' || preg_match('/^-?\d+$/', $cell) !== 1) {
                        continue;
                    }
                    $values[] = (int) $cell;
                }
            }
        } finally {
            fclose($handle);
        }

        return $values;
    }
}
