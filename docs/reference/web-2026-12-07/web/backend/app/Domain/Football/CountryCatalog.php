<?php

namespace App\Domain\Football;

use ResourceBundle;

final class CountryCatalog
{
    /** @return list<array{code: string, name: string, playable: bool}> */
    public function all(): array
    {
        $bundle = ResourceBundle::create('en', 'ICUDATA-region');
        $regions = $bundle instanceof ResourceBundle ? $bundle->get('Countries') : null;
        if (! $regions instanceof ResourceBundle) {
            throw new \RuntimeException('The country catalogue is unavailable.');
        }

        $countries = [
            ['code' => 'ENG', 'name' => 'England', 'playable' => true],
            ['code' => 'EUR', 'name' => 'Europe', 'playable' => true],
            ['code' => 'SCO', 'name' => 'Scotland', 'playable' => false],
            ['code' => 'WAL', 'name' => 'Wales', 'playable' => false],
        ];
        foreach ($regions as $code => $name) {
            if (! is_string($code) || preg_match('/^[A-Z]{2}$/', $code) !== 1 || ! is_string($name)) {
                continue;
            }
            $countries[] = ['code' => $code, 'name' => $name, 'playable' => false];
        }
        usort($countries, fn (array $left, array $right): int => $left['name'] <=> $right['name']);

        return $countries;
    }

    /** @return list<string> */
    public function playableNames(): array
    {
        return array_column(array_filter($this->all(), fn (array $country): bool => $country['playable']), 'name');
    }

    /** @param list<string> $codes
     * @return list<string>
     */
    public function namesForCodes(array $codes): array
    {
        $namesByCode = [];
        foreach ($this->all() as $country) {
            $namesByCode[$country['code']] = $country['name'];
        }

        return array_values(array_filter(array_map(
            fn (string $code): ?string => $namesByCode[$code] ?? null,
            $codes,
        )));
    }
}
