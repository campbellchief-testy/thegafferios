<?php

namespace App\Domain\Football;

final class PlayerCountryGenerator
{
    private const HOME_COUNTRIES = ['SCO', 'WAL', 'IE'];

    private const EUROPEAN_COUNTRIES = [
        'AL', 'AD', 'AT', 'BY', 'BE', 'BA', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE',
        'FI', 'FR', 'DE', 'GR', 'HU', 'IS', 'IT', 'LV', 'LI', 'LT', 'LU', 'MT',
        'MD', 'MC', 'ME', 'NL', 'MK', 'NO', 'PL', 'PT', 'RO', 'SM', 'RS', 'SK',
        'SI', 'ES', 'SE', 'CH', 'TR', 'UA', 'VA',
    ];

    private const SOUTH_AMERICAN_COUNTRIES = [
        'AR', 'BO', 'BR', 'CL', 'CO', 'EC', 'GY', 'PY', 'PE', 'SR', 'UY', 'VE',
    ];

    public function __construct(private readonly CountryCatalog $countries) {}

    public function generate(SeededRandom $random): string
    {
        $roll = $random->between(1, 100);
        if ($roll <= 50) {
            return 'England';
        }
        if ($roll <= 70) {
            return $this->fromPool(self::HOME_COUNTRIES, $random);
        }
        if ($roll <= 90) {
            return $this->fromPool(self::EUROPEAN_COUNTRIES, $random);
        }
        if ($roll <= 95) {
            return $this->fromPool(self::SOUTH_AMERICAN_COUNTRIES, $random);
        }

        $excluded = ['ENG', 'GB', 'EU', 'EZ', 'QO', 'UN', 'AQ', ...self::HOME_COUNTRIES, ...self::EUROPEAN_COUNTRIES, ...self::SOUTH_AMERICAN_COUNTRIES];
        $restOfWorld = array_values(array_filter(
            $this->countries->all(),
            fn (array $country): bool => ! in_array($country['code'], $excluded, true),
        ));

        return $restOfWorld[$random->between(0, count($restOfWorld) - 1)]['name'];
    }

    /** @param list<string> $codes */
    private function fromPool(array $codes, SeededRandom $random): string
    {
        $countries = $this->countries->namesForCodes($codes);

        return $countries[$random->between(0, count($countries) - 1)];
    }
}
