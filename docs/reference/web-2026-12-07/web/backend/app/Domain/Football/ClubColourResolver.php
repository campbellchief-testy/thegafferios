<?php

namespace App\Domain\Football;

final class ClubColourResolver
{
    /** @var array<string, string> */
    private const PALETTE = [
        'Red' => '#D62828',
        'White' => '#F4F1DE',
        'Yellow' => '#F6C945',
        'Blue' => '#2457C5',
        'Navy' => '#172A55',
        'Orange' => '#F28C28',
        'Black' => '#171717',
        'Green' => '#16834A',
        'Sky' => '#87CEEB',
        'Claret' => '#7A263A',
        'Amber' => '#ECAF25',
        'Purple' => '#6A318F',
    ];

    /**
     * Traditional home identities and simplified documented alternatives, checked December 2026.
     * Season-specific artwork, sponsors and trim are omitted at sprite scale.
     * Missing alternatives are generated, never labelled as researched kits.
     *
     * @var array<string, array{home: array{primary: string, secondary: string, shorts: string, pattern: string}, away: array{primary: string, secondary: string, shorts: string, pattern: string}, third?: array{primary: string, secondary: string, shorts: string, pattern: string}}>
     */
    private const CURATED = [
        // https://en.wikipedia.org/wiki/AC_Milan
        'AC Milan' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'White', 'pattern' => 'stripes'],
            'third' => ['primary' => '#3B3A3F', 'secondary' => '#3B3A3F', 'shorts' => '#3B3A3F', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_AC_Milan_season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AaB_Fodbold
        'Aalborg' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000066', 'secondary' => '#000066', 'shorts' => '#000066', 'pattern' => 'solid'],
            'third' => ['primary' => '#555555', 'secondary' => '#555555', 'shorts' => '#555555', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Aarau
        'Aarau' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#DB3E1F', 'secondary' => '#DB3E1F', 'shorts' => '#DB3E1F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AFC_Ajax
        'Ajax' => [
            'home' => ['primary' => 'White', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'panel'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#CBDEEF', 'secondary' => '#CBDEEF', 'shorts' => '#CBDEEF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/RSC_Anderlecht
        'Anderlecht' => [
            'home' => ['primary' => 'Purple', 'secondary' => 'Purple', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#F9F9EF', 'secondary' => '#F9F9EF', 'shorts' => '#5C2195', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_RSC_Anderlecht_season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Anorthosis_Famagusta_FC
        'Anorthosis' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Arsenal_F.C.
        'Arsenal' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'sleeves'],
            // Away: https://news.adidas.com/sports-performance/adidas-football-and-arsenal-reveal-2019-20-away-kit/s/080f6d19-fccc-4ecf-89c5-2ef0251d8c6c
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'third' => ['primary' => '#FAF7B4', 'secondary' => '#FAF7B4', 'shorts' => '#13223F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Aston_Villa_F.C.
        'Aston Villa' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#BBD5F2', 'secondary' => '#BBD5F2', 'shorts' => '#69091C', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AJ_Auxerre
        'Auxerre' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_AJ_Auxerre_season
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Barcelona
        'Barcelona' => [
            // Away: https://store.fcbarcelona.com/products/fc-barcelona-1991-92-retro-away-shirt
            'home' => ['primary' => 'Blue', 'secondary' => 'Claret', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => 'Orange', 'secondary' => 'Orange', 'shorts' => 'Orange', 'pattern' => 'solid'],
            'third' => ['primary' => '#88D9D3', 'secondary' => '#88D9D3', 'shorts' => '#89DAD4', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Barnsley_F.C.
        'Barnsley' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF1493', 'secondary' => '#FF1493', 'shorts' => '#FF1493', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Bayern_Munich
        'Bayern Munich' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000F5A', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_FC_Bayern_Munich_season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/S.L._Benfica
        'Benfica' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Be%C5%9Fikta%C5%9F_J.K.
        'Besiktas' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Be%C5%9Fikta%C5%9F_J.K._season
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Be%C5%9Fikta%C5%9F_J.K._season
            'third' => ['primary' => '#808080', 'secondary' => '#808080', 'shorts' => '#808080', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Birmingham_City_F.C.
        'Birmingham City' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFEF00', 'secondary' => '#FFEF00', 'shorts' => '#0000FF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Blackburn_Rovers_F.C.
        'Blackburn R' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'halves'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF0000', 'secondary' => '#FF0000', 'shorts' => '#FF0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Blackpool_F.C.
        'Blackpool' => [
            'home' => ['primary' => 'Orange', 'secondary' => 'Orange', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Blackpool_F.C._season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FF5F00', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Blackpool_F.C._season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Bolton_Wanderers_F.C.
        'Bolton W' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'away' => ['primary' => '#800000', 'secondary' => '#800000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFDE21', 'secondary' => '#FFDE21', 'shorts' => '#FFDE21', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Borussia_Dortmund
        'Bor. Dortmund' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#843DAF', 'secondary' => '#843DAF', 'shorts' => '#843DAF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Borussia_M%C3%B6nchengladbach
        'Bor. M\'gladbach' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AFC_Bournemouth
        'Bournemouth' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#800080', 'secondary' => '#800080', 'shorts' => '#800080', 'pattern' => 'solid'],
            'third' => ['primary' => '#FAF9F6', 'secondary' => '#FAF9F6', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Bradford_City_A.F.C.
        'Bradford City' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Amber', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#8B0000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000080', 'secondary' => '#000080', 'shorts' => '#000080', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Brentford_F.C.
        'Brentford' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000080', 'secondary' => '#000080', 'shorts' => '#000080', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFED29', 'secondary' => '#FFED29', 'shorts' => '#FFED29', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Brighton_%26_Hove_Albion_F.C.
        'Brighton & HA' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#00587E', 'secondary' => '#00587E', 'shorts' => '#00587E', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Bristol_City_F.C.
        'Bristol City' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Bristol_City_F.C._season
            'third' => ['primary' => '#FFF000', 'secondary' => '#FFF000', 'shorts' => '#FFF000', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Bristol_City_F.C._season
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Bristol_Rovers_F.C.
        'Bristol Rovers' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'quarters'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Bristol_Rovers_F.C._season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Br%C3%B8ndby_IF
        'Brondby' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Blue', 'pattern' => 'solid'],
            'away' => ['primary' => '#43473D', 'secondary' => '#43473D', 'shorts' => '#43473D', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Burnley_F.C.
        'Burnley' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'third' => ['primary' => '#06402B', 'secondary' => '#06402B', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Burnley_F.C._season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Bury_F.C.
        'Bury' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'away' => ['primary' => '#F2FA0F', 'secondary' => '#F2FA0F', 'shorts' => '#F2FA0F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Cambridge_United_F.C.
        'Cambridge Utd' => [
            'home' => ['primary' => 'Amber', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#ACE9FC', 'secondary' => '#ACE9FC', 'shorts' => '#ACE9FC', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Cambridge_United_F.C._season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Cardiff_City_F.C.
        'Cardiff City' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Cardiff_City_F.C._season
            'away' => ['primary' => '#A72A48', 'secondary' => '#A72A48', 'shorts' => '#A72A48', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Cardiff_City_F.C._season
            'third' => ['primary' => '#E5FDEF', 'secondary' => '#E5FDEF', 'shorts' => '#0D1A43', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Carlisle_United_F.C.
        'Carlisle Utd' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#6FB59E', 'secondary' => '#6FB59E', 'shorts' => '#272528', 'pattern' => 'solid'],
        ],
        // https://www.footballkitarchive.com/sv-casino-salzburg-1996-97-home-kit-72228/
        'Cas. Salzburg' => [
            // Away: https://www.footballkitarchive.com/sv-casino-salzburg-1996-97-away-kit-68036/
            'home' => ['primary' => 'White', 'secondary' => 'Purple', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => 'Green', 'secondary' => 'Yellow', 'shorts' => 'Green', 'pattern' => 'stripes'],
        ],
        // https://en.wikipedia.org/wiki/Celtic_F.C.
        'Celtic' => [
            // Away: https://en.wikipedia.org/wiki/2019%E2%80%9320_Celtic_F.C._season
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'hoops'],
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Green', 'pattern' => 'solid'],
            'third' => ['primary' => '#F4EEDC', 'secondary' => '#F4EEDC', 'shorts' => '#183F1F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Charlton_Athletic_F.C.
        'Charlton Ath' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Charlton_Athletic_F.C._season
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Chelsea_F.C.
        'Chelsea' => [
            // Away: https://www.chelseafc.com/en/news/article/iconic-colour-returns-in-new-chelsea-away-kit
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'solid'],
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Chelsea_F.C._season
            'third' => ['primary' => '#BDDEC3', 'secondary' => '#BDDEC3', 'shorts' => '#BDDEC3', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Chester_City_F.C.
        'Chester City' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFF00', 'secondary' => '#FFFF00', 'shorts' => '#FFFF00', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Chesterfield_F.C.
        'Chesterfield' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Club_Brugge_KV
        'Club Brugge' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Club_Brugge_KV_season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Coventry_City_F.C.
        'Coventry City' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'Sky', 'pattern' => 'solid'],
            'away' => ['primary' => '#F5F3F1', 'secondary' => '#F5F3F1', 'shorts' => '#F5F3F1', 'pattern' => 'solid'],
            'third' => ['primary' => '#E795DF', 'secondary' => '#E795DF', 'shorts' => '#E795DF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Crewe_Alexandra_F.C.
        'Crewe Alexandra' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Crusaders_F.C.
        'Crusaders' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Crystal_Palace_F.C.
        'Crystal Palace' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#0000FF', 'secondary' => '#0000FF', 'shorts' => '#0000FF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Debreceni_VSC
        'Debrecen' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Deportivo_de_A_Coru%C3%B1a
        'Dep. La Coruna' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            // Away: https://www.footyheadlines.com/2023/08/brazil-themed-deportivo-la-coruna-23-24.html
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Yellow', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Derby_County_F.C.
        'Derby County' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Derby_County_F.C._season
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Derby_County_F.C._season
            'third' => ['primary' => '#013B34', 'secondary' => '#013B34', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Derry_City_F.C.
        'Derry City' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#171A49', 'secondary' => '#171A49', 'shorts' => '#171A49', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Dinamo_Bucure%C8%99ti
        'Din. Bucharest' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#E3DED2', 'secondary' => '#E3DED2', 'shorts' => '#FF0000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Doncaster_Rovers_F.C.
        'Doncaster R' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Red', 'pattern' => 'hoops'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#FF0000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Dundalk_F.C.
        'Dundalk' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            // Away: https://d33kuhj6eu7i5b.cloudfront.net/6517/3945/0004/LOI_MEDIA_GUIDE_2025.pdf
            'away' => ['primary' => 'Black', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Dynamo_Moscow
        'Dynamo Moscow' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_FC_Dynamo_Moscow_season
            'away' => ['primary' => '#0044FF', 'secondary' => '#0044FF', 'shorts' => '#0044FF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SC_Eendracht_Aalst
        'Eendracht Aalst' => [
            'home' => ['primary' => 'White', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFF00', 'secondary' => '#FFFF00', 'shorts' => '#FFFF00', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Everton_F.C.
        'Everton' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#090040', 'pattern' => 'solid'],
            'third' => ['primary' => '#006400', 'secondary' => '#006400', 'shorts' => '#006400', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Ferencv%C3%A1rosi_TC
        'Ferencvaros' => [
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Feyenoord
        'Feyenoord' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'halves'],
            'third' => ['primary' => '#3D3F56', 'secondary' => '#3D3F56', 'shorts' => '#3D3F56', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Feyenoord_season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000040', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SC_Freiburg
        'Freiburg' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_SC_Freiburg_season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Fulham_F.C.
        'Fulham' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            'third' => ['primary' => '#ADD8E6', 'secondary' => '#ADD8E6', 'shorts' => '#ADD8E6', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Fulham_F.C._season
            'away' => ['primary' => '#F31185', 'secondary' => '#F31185', 'shorts' => '#F31185', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Grasshopper_Club_Zurich
        'Grasshoppers' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'halves'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFB3', 'secondary' => '#FFFFB3', 'shorts' => '#FFFFB3', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/CS_Grevenmacher
        'Grevenmacher' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#003399', 'secondary' => '#003399', 'shorts' => '#003399', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Grimsby_Town_F.C.
        'Grimsby Town' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'third' => ['primary' => '#2B1700', 'secondary' => 'White', 'shorts' => '#2B1700', 'pattern' => 'band'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Grimsby_Town_F.C._season
            'away' => ['primary' => '#EE0000', 'secondary' => '#EE0000', 'shorts' => '#EE0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Vit%C3%B3ria_S.C.
        'Guimaraes' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF5400', 'secondary' => '#FF5400', 'shorts' => '#FF5400', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Helsingin_Jalkapalloklubi
        'HJK Helsinki' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000066', 'secondary' => '#000066', 'shorts' => '#000066', 'pattern' => 'solid'],
            'third' => ['primary' => '#80BFFF', 'secondary' => '#80BFFF', 'shorts' => '#80BFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Hibernian_F.C.
        'Hibernian' => [
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#F0ECE5', 'secondary' => '#F0ECE5', 'shorts' => '#335649', 'pattern' => 'solid'],
            'third' => ['primary' => '#9D87BF', 'secondary' => '#9D87BF', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Hibernians_F.C.
        'Hibernians' => [
            'home' => ['primary' => 'White', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Kispest-Honv%C3%A9d_FC
        'Honved Kispest' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFF00', 'secondary' => '#FFFF00', 'shorts' => '#FFFF00', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Huddersfield_Town_A.F.C.
        'Huddersfield T' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#ED1F2D', 'secondary' => '#ED1F2D', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Huddersfield_Town_A.F.C._season
            'third' => ['primary' => '#96DFCE', 'secondary' => '#96DFCE', 'shorts' => '#96DFCE', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Hull_City_A.F.C.
        'Hull City' => [
            'home' => ['primary' => 'Amber', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#305CDE', 'secondary' => '#305CDE', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/%C3%8D%C3%BEr%C3%B3ttabandalag_Akraness
        'IA Akranes' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#8400FF', 'secondary' => '#8400FF', 'shorts' => '#8400FF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/IFK_G%C3%B6teborg
        'IFK Gothenburg' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            // Away: https://en.wikipedia.org/wiki/2023_IFK_G%C3%B6teborg_season
            'away' => ['primary' => '#FCD330', 'secondary' => '#FCD330', 'shorts' => '#FCD330', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Inter_Milan
        'Inter Milan' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#707781', 'secondary' => '#707781', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Ipswich_Town_F.C.
        'Ipswich Town' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#F7EBC8', 'secondary' => '#F7EBC8', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Jeunesse_Esch
        'Jeunesse Esch' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#81DAF5', 'secondary' => '#81DAF5', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Juventus_FC
        'Juventus' => [
            'home' => ['primary' => 'White', 'secondary' => 'Black', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFA8C6', 'secondary' => '#FFA8C6', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Juventus_FC_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/1._FC_Kaiserslautern
        'Kaiserslautern' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#003981', 'secondary' => '#003981', 'shorts' => '#003981', 'pattern' => 'solid'],
            'third' => ['primary' => '#F2F0CC', 'secondary' => '#F2F0CC', 'shorts' => '#F2F0CC', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/GKS_Katowice
        'Katowice' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Green', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#00502B', 'secondary' => '#00502B', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#C10000', 'secondary' => '#C10000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_VSS_Ko%C5%A1ice
        'Kosice' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FF6640', 'secondary' => 'Black', 'shorts' => '#000000', 'pattern' => 'stripes'],
        ],
        // https://en.wikipedia.org/wiki/SS_Lazio
        'Lazio' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#242D4E', 'pattern' => 'solid'],
            'third' => ['primary' => '#242D4E', 'secondary' => '#242D4E', 'shorts' => '#242D4E', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Leeds_United_F.C.
        'Leeds Utd' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Leeds_United_F.C._season
            'away' => ['primary' => '#10234A', 'secondary' => '#10234A', 'shorts' => '#1E224C', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Leeds_United_F.C._season
            'third' => ['primary' => '#AEA9E1', 'secondary' => '#AEA9E1', 'shorts' => '#AEA9E1', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Legia_Warsaw
        'Legia Warsaw' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Legia_Warsaw_season
            'away' => ['primary' => '#134A29', 'secondary' => '#134A29', 'shorts' => '#134A29', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Legia_Warsaw_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Leicester_City_F.C.
        'Leicester City' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#800000', 'secondary' => '#800000', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/RC_Lens
        'Lens' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Yellow', 'shorts' => 'Red', 'pattern' => 'stripes'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_RC_Lens_season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_RC_Lens_season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/PFC_Levski_Sofia
        'Levski Sofia' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'solid'],
            'away' => ['primary' => '#EFD478', 'secondary' => '#EFD478', 'shorts' => '#EFD478', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_PFC_Levski_Sofia_season
            'third' => ['primary' => '#FFEA00', 'secondary' => '#FFEA00', 'shorts' => '#FFEA00', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Leyton_Orient_F.C.
        'Leyton Orient' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Lillestr%C3%B8m_SK
        'Lillestrom' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#FF0000', 'secondary' => '#FF0000', 'shorts' => '#FF0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Liverpool_F.C.
        'Liverpool' => [
            // Away: https://www.footballkitarchive.com/liverpool-fc-2006-07-away-kit-791/
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Yellow', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Lokomotiv_Sofia
        'Lokomotiv Sofia' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#00DACA', 'secondary' => '#00DACA', 'shorts' => '#00DACA', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Lugano
        'Lugano' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'chevron'],
            'third' => ['primary' => '#FFF7EB', 'secondary' => '#FFF7EB', 'shorts' => '#FFF7EB', 'pattern' => 'solid'],
            // Away: https://www.errea.com/eu2_en/news/fc-luganos-new-away-shirt-by-errea/
            'away' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Luton_Town_F.C.
        'Luton Town' => [
            'home' => ['primary' => 'Orange', 'secondary' => 'Orange', 'shorts' => 'Navy', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Luton_Town_F.C._season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Luton_Town_F.C._season
            'third' => ['primary' => '#00051D', 'secondary' => '#00051D', 'shorts' => '#00051D', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Olympique_Lyonnais
        'Lyon' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#F35764', 'secondary' => '#F35764', 'shorts' => '#8C2B4C', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Malm%C3%B6_FF
        'Malmo' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FDE6FC', 'secondary' => '#FDE6FC', 'shorts' => '#00004F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Manchester_City_F.C.
        'Manchester City' => [
            // Away: https://live.mancity.com/features/1969-revisited/
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => 'Red', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Manchester_City_F.C._season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Manchester_United_F.C.
        'Manchester Utd' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#0000F0', 'secondary' => '#0000F0', 'shorts' => '#0000F0', 'pattern' => 'solid'],
            'third' => ['primary' => '#FAF9F6', 'secondary' => '#FAF9F6', 'shorts' => '#FAF9F6', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Mansfield_Town_F.C.
        'Mansfield T' => [
            'home' => ['primary' => 'Amber', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Middlesbrough_F.C.
        'Middlesbro' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Red', 'pattern' => 'band'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFF00', 'secondary' => '#FFFF00', 'shorts' => '#161E84', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Millwall_F.C.
        'Millwall' => [
            'home' => ['primary' => 'Navy', 'secondary' => 'Navy', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#D70926', 'secondary' => '#D70926', 'shorts' => '#D70926', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Motherwell_F.C.
        'Motherwell' => [
            'home' => ['primary' => 'Amber', 'secondary' => 'Claret', 'shorts' => 'Claret', 'pattern' => 'band'],
            'away' => ['primary' => '#9E0000', 'secondary' => '#9E0000', 'shorts' => '#9E0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Myllykosken_Pallo_%E2%88%9247
        'MyPa' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#000050', 'secondary' => '#000050', 'shorts' => '#000050', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Nantes
        'Nantes' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Green', 'shorts' => 'Yellow', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_FC_Nantes_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SSC_Napoli
        'Napoli' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FE0000', 'secondary' => '#FE0000', 'shorts' => '#FE0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Newcastle_United_F.C.
        'Newcastle Utd' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#152640', 'secondary' => '#152640', 'shorts' => '#0C192C', 'pattern' => 'solid'],
            'third' => ['primary' => '#CBC3E3', 'secondary' => '#CBC3E3', 'shorts' => '#CBC3E3', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Norwich_City_F.C.
        'Norwich City' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Green', 'shorts' => 'Green', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#000000', 'secondary' => 'White', 'shorts' => '#000000', 'pattern' => 'stripes'],
            'third' => ['primary' => '#D8BFD8', 'secondary' => '#D8BFD8', 'shorts' => '#DCD0FF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Nottingham_Forest_F.C.
        'Nottingham F' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#0A3023', 'secondary' => '#0A3023', 'shorts' => '#0A3023', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Nottingham_Forest_F.C._season
            'third' => ['primary' => '#000060', 'secondary' => '#000060', 'shorts' => '#000060', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Notts_County_F.C.
        'Notts County' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#007540', 'secondary' => '#007540', 'shorts' => '#007540', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Odense_Boldklub
        'Odense' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'third' => ['primary' => '#FFB6C1', 'secondary' => '#FFB6C1', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Away: https://www.footyheadlines.com/2020/09/odense-20-21-kit.html
            'away' => ['primary' => 'Blue', 'secondary' => 'Black', 'shorts' => 'Black', 'pattern' => 'stripes'],
        ],
        // https://en.wikipedia.org/wiki/Oldham_Athletic_A.F.C.
        'Oldham Ath' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Olympiacos_F.C.
        'Olympiakos' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFBE9', 'secondary' => '#FFFBE9', 'shorts' => '#FFFBE9', 'pattern' => 'solid'],
            'third' => ['primary' => '#000055', 'secondary' => '#000055', 'shorts' => '#000055', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AC_Omonia
        'Omonia Nicosia' => [
            'home' => ['primary' => 'Green', 'secondary' => 'Green', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#EF0000', 'secondary' => '#EF0000', 'shorts' => '#EF0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/%C3%96rebro_SK
        'Orebro' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Oxford_United_F.C.
        'Oxford Utd' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'away' => ['primary' => '#222222', 'secondary' => '#222222', 'shorts' => '#222222', 'pattern' => 'solid'],
            'third' => ['primary' => '#4BD0D9', 'secondary' => '#4BD0D9', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/PAOK_FC
        'PAOK Salonika' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_PAOK_FC_season
            'third' => ['primary' => '#FF5400', 'secondary' => '#FF5400', 'shorts' => '#FF5400', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/PSV_Eindhoven
        'PSV Eindhoven' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#00245A', 'secondary' => '#00245A', 'shorts' => '#00245A', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Panathinaikos_F.C.
        'Panathinaikos' => [
            'home' => ['primary' => 'Green', 'secondary' => 'Green', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Paris_Saint-Germain_FC
        'Paris St Germain' => [
            'home' => ['primary' => 'Navy', 'secondary' => 'Red', 'shorts' => 'Navy', 'pattern' => 'panel'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#111111', 'secondary' => '#111111', 'shorts' => '#111111', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Parma_Calcio_1913
        'Parma' => [
            'home' => ['primary' => 'White', 'secondary' => 'Black', 'shorts' => 'White', 'pattern' => 'cross'],
            'away' => ['primary' => '#FFCF00', 'secondary' => '#FFCF00', 'shorts' => '#FFCF00', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FK_Partizan
        'Part. Belgrade' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_FK_Partizan_season
            'away' => ['primary' => '#091453', 'secondary' => '#091453', 'shorts' => '#091453', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_FK_Partizan_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Peterborough_United_F.C.
        'Peterbro Utd' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFD1DC', 'secondary' => '#FFD1DC', 'shorts' => '#FFD1DC', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Plymouth_Argyle_F.C.
        'Plymouth A' => [
            'home' => ['primary' => 'Green', 'secondary' => 'Green', 'shorts' => 'White', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF9C08', 'secondary' => '#FF9C08', 'shorts' => '#FF9C08', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Plymouth_Argyle_F.C._season
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Port_Vale_F.C.
        'Port Vale' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#0033FF', 'secondary' => '#0033FF', 'shorts' => '#1B2348', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Port_Vale_F.C._season
            'third' => ['primary' => '#80BFFF', 'secondary' => '#80BFFF', 'shorts' => '#80BFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Porto
        'Porto' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#41001D', 'secondary' => '#41001D', 'shorts' => '#41001D', 'pattern' => 'solid'],
            'third' => ['primary' => '#BAE0E3', 'secondary' => '#BAE0E3', 'shorts' => '#BAE0E3', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Portsmouth_F.C.
        'Portsmouth' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Blue', 'pattern' => 'solid'],
            'third' => ['primary' => '#141414', 'secondary' => '#141414', 'shorts' => '#141414', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Preston_North_End_F.C.
        'Preston NE' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'away' => ['primary' => '#0033FF', 'secondary' => '#0033FF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF0000', 'secondary' => '#FF0000', 'shorts' => '#880000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Queens_Park_Rangers_F.C.
        'Q.P.R' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'hoops'],
            'away' => ['primary' => '#E7DDF7', 'secondary' => '#E7DDF7', 'shorts' => '#0033FF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Red_Star_Belgrade
        'R S Belgrade' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Red_Star_Belgrade_season
            'away' => ['primary' => '#0000DD', 'secondary' => '#0000DD', 'shorts' => '#0000DD', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Red_Star_Belgrade_season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Rangers_F.C.
        'Rangers' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#F4F5EF', 'secondary' => '#F4F5EF', 'shorts' => '#0000FF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Rapid_Bucure%C8%99ti
        'Rap. Bucharest' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Claret', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#843037', 'secondary' => '#843037', 'shorts' => '#843037', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SK_Rapid_Wien
        'Rapid Vienna' => [
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'Green', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FE0000', 'secondary' => '#FE0000', 'shorts' => '#FE0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Reading_F.C.
        'Reading' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'hoops'],
            'away' => ['primary' => '#0F0D29', 'secondary' => '#0F0D29', 'shorts' => '#0F0D29', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFF00', 'secondary' => '#FFFF00', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Real_Betis
        'Real Betis' => [
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#005C29', 'secondary' => '#005C29', 'shorts' => '#005C29', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Real_Betis_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Real_Madrid_CF
        'Real Madrid' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#162E32', 'secondary' => '#162E32', 'shorts' => '#162E32', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Real_Madrid_CF_season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Roda_JC_Kerkrade
        'Roda' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#203C65', 'secondary' => 'Blue', 'shorts' => '#203C65', 'pattern' => 'hoops'],
        ],
        // https://en.wikipedia.org/wiki/AS_Roma
        'Roma' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Claret', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#ECE3DA', 'secondary' => '#ECE3DA', 'shorts' => '#ECE3DA', 'pattern' => 'solid'],
            'third' => ['primary' => '#46474B', 'secondary' => '#46474B', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Rosenborg_BK
        'Rosenborg' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFB0C0', 'secondary' => '#FFB0C0', 'shorts' => '#134A29', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Rotherham_United_F.C.
        'Rotherham Utd' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#CBB48B', 'secondary' => '#CBB48B', 'shorts' => '#CBB48B', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/UC_Sampdoria
        'Sampdoria' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'band'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_UC_Sampdoria_season
            'third' => ['primary' => '#E63314', 'secondary' => '#E63314', 'shorts' => '#E63314', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Scunthorpe_United_F.C.
        'Scunthorpe Utd' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Sky', 'shorts' => 'Claret', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#FAEA0F', 'secondary' => '#FAEA0F', 'shorts' => '#050230', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Sevilla_FC
        'Sevilla' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#E20001', 'secondary' => '#E20001', 'shorts' => '#E20001', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Sheffield_United_F.C.
        'Sheffield Utd' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#D8FA0D', 'secondary' => '#D8FA0D', 'shorts' => '#D8FA0D', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Sheffield_Wednesday_F.C.
        'Sheffield Wed' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#F0D715', 'secondary' => 'Black', 'shorts' => '#F0D715', 'pattern' => 'stripes'],
            'third' => ['primary' => '#22303F', 'secondary' => '#22303F', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Shrewsbury_Town_F.C.
        'Shrewsbury Town' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Amber', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            // Away: https://v2.shrewsburytown.com/news/2026/june/30/home-away-from-home---shrewsbury-town-launch-new-away-kit
            'away' => ['primary' => 'Amber', 'secondary' => 'Amber', 'shorts' => 'Blue', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SK_Slavia_Prague
        'Slavia Prague' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'halves'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFEDB', 'secondary' => '#FFFEDB', 'shorts' => '#FFFEDB', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/%C5%A0K_Slovan_Bratislava
        'Slo. Bratislava' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#80BFFF', 'secondary' => '#80BFFF', 'shorts' => '#000060', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Southampton_F.C.
        'Southampton' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFEF00', 'secondary' => '#FFEF00', 'shorts' => '#0044FF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Southend_United_F.C.
        'Southend Utd' => [
            'home' => ['primary' => 'Navy', 'secondary' => 'Navy', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFF200', 'secondary' => '#FFF200', 'shorts' => '#FFF200', 'pattern' => 'solid'],
            'third' => ['primary' => '#603386', 'secondary' => '#603386', 'shorts' => '#603386', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/AC_Sparta_Prague
        'Sparta Prague' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Claret', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Spartak_Moscow
        'Spartak Moscow' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'band'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FF0000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Sporting_CP
        'Sporting Lisbon' => [
            'home' => ['primary' => 'Green', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'hoops'],
            'away' => ['primary' => '#D3B06C', 'secondary' => '#D3B06C', 'shorts' => '#D3B06C', 'pattern' => 'solid'],
            'third' => ['primary' => '#004F2F', 'secondary' => '#004F2F', 'shorts' => '#004F2F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Standard_Li%C3%A8ge
        'Standard Liege' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#29B9B5', 'secondary' => '#29B9B5', 'shorts' => '#29B9B5', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FCSB
        'Steau Bucharest' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF6600', 'secondary' => '#FF6600', 'shorts' => '#FF6600', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Stockport_County_F.C.
        'Stockport Co' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000036', 'secondary' => '#000036', 'shorts' => '#000036', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Stoke_City_F.C.
        'Stoke City' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#628267', 'secondary' => '#628267', 'shorts' => '#5E5E5E', 'pattern' => 'solid'],
            'third' => ['primary' => '#96C7E2', 'secondary' => '#96C7E2', 'shorts' => '#96C7E2', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SK_Sturm_Graz
        'Sturm Graz' => [
            'home' => ['primary' => 'Black', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#004300', 'secondary' => '#004300', 'shorts' => '#004300', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Sunderland_A.F.C.
        'Sunderland' => [
            'home' => ['primary' => 'Red', 'secondary' => 'White', 'shorts' => 'Black', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FF9FBF', 'secondary' => '#FF9FBF', 'shorts' => '#FF9FBF', 'pattern' => 'solid'],
            'third' => ['primary' => '#00008B', 'secondary' => '#00008B', 'shorts' => '#00008B', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Swansea_City_A.F.C.
        'Swansea City' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2023%E2%80%9324_Swansea_City_A.F.C._season
            'away' => ['primary' => '#FD6A02', 'secondary' => '#FD6A02', 'shorts' => '#0000FF', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Swansea_City_A.F.C._season
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Swindon_Town_F.C.
        'Swindon Town' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#EF0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Tampereen_Pallo-Veikot
        'Tampeeren' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/KF_Teuta
        'Teuta Durres' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            // Away: https://www.footballkitarchive.com/kf-teuta-durres-2023-24-away-kit-195698/
            'away' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/KF_Tirana
        'Tirane' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
            'third' => ['primary' => '#0042FF', 'secondary' => '#0042FF', 'shorts' => '#0042FF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Tottenham_Hotspur_F.C.
        'Tottenham H' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Navy', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#800080', 'secondary' => '#800080', 'shorts' => '#800080', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Trabzonspor
        'Trabzonspor' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Sky', 'shorts' => 'Claret', 'pattern' => 'stripes'],
            'away' => ['primary' => '#74B7E6', 'secondary' => '#74B7E6', 'shorts' => '#74B7E6', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Tranmere_Rovers_F.C.
        'Tranmere Rovers' => [
            'home' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#800020', 'secondary' => '#800020', 'shorts' => '#FF7900', 'pattern' => 'solid'],
            'third' => ['primary' => '#808080', 'secondary' => '#808080', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/FC_Twente
        'Twente' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/%C3%9Ajpest_FC
        'Ujpest' => [
            'home' => ['primary' => 'Purple', 'secondary' => 'Purple', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#440088', 'secondary' => '#440088', 'shorts' => '#440088', 'pattern' => 'solid'],
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FFFFFF', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/CS_Universitatea_Craiova
        'Uni Craiova' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'White', 'shorts' => 'Blue', 'pattern' => 'stripes'],
            'away' => ['primary' => '#0044FF', 'secondary' => '#0044FF', 'shorts' => '#0044FF', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Viking_FK
        'Viking' => [
            'home' => ['primary' => 'Navy', 'secondary' => 'Navy', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#061528', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/West_Bromwich_Albion_F.C.
        'W.B.A' => [
            'home' => ['primary' => 'Navy', 'secondary' => 'White', 'shorts' => 'White', 'pattern' => 'stripes'],
            'away' => ['primary' => '#FDEF00', 'secondary' => '#FDEF00', 'shorts' => '#00AB8D', 'pattern' => 'solid'],
            'third' => ['primary' => '#1F1F1F', 'secondary' => '#1F1F1F', 'shorts' => '#1F1F1F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Walsall_F.C.
        'Walsall' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#F5F5F0', 'secondary' => '#F5F5F0', 'shorts' => '#F5F5F0', 'pattern' => 'solid'],
            'third' => ['primary' => '#193855', 'secondary' => '#193855', 'shorts' => '#193855', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Watford_F.C.
        'Watford' => [
            'home' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
            'away' => ['primary' => '#111111', 'secondary' => '#111111', 'shorts' => '#111111', 'pattern' => 'solid'],
            'third' => ['primary' => '#533785', 'secondary' => '#533785', 'shorts' => '#533785', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/SV_Werder_Bremen
        'Werder Bremen' => [
            'home' => ['primary' => 'Green', 'secondary' => 'Green', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#004432', 'secondary' => '#004432', 'shorts' => '#004432', 'pattern' => 'solid'],
            'third' => ['primary' => '#FF7070', 'secondary' => '#FF7070', 'shorts' => '#006F6F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/West_Ham_United_F.C.
        'West Ham Utd' => [
            'home' => ['primary' => 'Claret', 'secondary' => 'Sky', 'shorts' => 'White', 'pattern' => 'sleeves'],
            'away' => ['primary' => '#EFE5DC', 'secondary' => '#EFE5DC', 'shorts' => '#282E3C', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#F4D070', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Widzew_%C5%81%C3%B3d%C5%BA
        'Widzew' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Red', 'pattern' => 'solid'],
            'away' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FF0000', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Wimbledon_F.C.
        'Wimbledon' => [
            'home' => ['primary' => 'Blue', 'secondary' => 'Blue', 'shorts' => 'Blue', 'pattern' => 'solid'],
            // Away: https://www.footballkitarchive.com/wimbledon-2001-02-away-kit-13384/
            'away' => ['primary' => 'Yellow', 'secondary' => 'Yellow', 'shorts' => 'Black', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Wolverhampton_Wanderers_F.C.
        'Wolves' => [
            'home' => ['primary' => 'Amber', 'secondary' => 'Amber', 'shorts' => 'Black', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2023%E2%80%9324_Wolverhampton_Wanderers_F.C._season
            'third' => ['primary' => '#80C0FF', 'secondary' => '#80C0FF', 'shorts' => '#80C0FF', 'pattern' => 'solid'],
            // Away: https://en.wikipedia.org/wiki/2021%E2%80%9322_Wolverhampton_Wanderers_F.C._season
            'away' => ['primary' => '#2F2F2F', 'secondary' => '#2F2F2F', 'shorts' => '#2F2F2F', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Wrexham_A.F.C.
        'Wrexham' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'White', 'pattern' => 'solid'],
            'away' => ['primary' => '#87CEFA', 'secondary' => '#87CEFA', 'shorts' => '#87CEFA', 'pattern' => 'solid'],
            'third' => ['primary' => '#FAF9F6', 'secondary' => '#FAF9F6', 'shorts' => '#FAF9F6', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Wycombe_Wanderers_F.C.
        'Wycombe Wandrs' => [
            'home' => ['primary' => 'Sky', 'secondary' => 'Navy', 'shorts' => 'Navy', 'pattern' => 'quarters'],
            'away' => ['primary' => '#FFDF00', 'secondary' => '#FFDF00', 'shorts' => '#FFDF00', 'pattern' => 'solid'],
            // Third: https://en.wikipedia.org/wiki/2021%E2%80%9322_Wycombe_Wanderers_F.C._season
            'third' => ['primary' => '#FFFFFF', 'secondary' => '#FFFFFF', 'shorts' => '#FF0000', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/York_City_F.C.
        'York City' => [
            'home' => ['primary' => 'Red', 'secondary' => 'Red', 'shorts' => 'Blue', 'pattern' => 'solid'],
            // Away: https://www.doingthe92.com/Data/Ground_books/National%20Football%20League%202023-min.pdf
            'away' => ['primary' => 'White', 'secondary' => 'White', 'shorts' => 'Red', 'pattern' => 'solid'],
        ],
        // https://en.wikipedia.org/wiki/Zag%C5%82%C4%99bie_Lubin
        'Zaglebie Lubin' => [
            'home' => ['primary' => 'Orange', 'secondary' => 'Orange', 'shorts' => 'Orange', 'pattern' => 'solid'],
            'away' => ['primary' => '#B0B0B0', 'secondary' => '#B0B0B0', 'shorts' => '#B0B0B0', 'pattern' => 'solid'],
            'third' => ['primary' => '#000000', 'secondary' => '#000000', 'shorts' => '#000000', 'pattern' => 'solid'],
        ],
    ];

    /** @return array<string, mixed> */
    public function forClub(string $sourceName): array
    {
        $curated = self::CURATED[$sourceName] ?? null;
        $hash = (int) sprintf('%u', crc32($sourceName));
        if ($curated !== null) {
            $home = $this->resolveKit($curated['home'], 'curated');
            $away = $this->resolveKit($curated['away'], 'curated');
            $third = isset($curated['third'])
                ? $this->resolveKit($curated['third'], 'curated')
                : $this->generatedMatchKit($away);
        } else {
            [$home, $away] = $this->generatedKits($hash);
            $third = $this->generatedMatchKit($away);
        }

        return [
            ...$home,
            'away_kit' => $away,
            'third_kit' => $third,
            'strips' => [
                ['legacy_code' => null, 'colour' => $home['primary']],
                ['legacy_code' => null, 'colour' => $away['primary']],
                ['legacy_code' => null, 'colour' => $third['primary']],
            ],
        ];
    }

    /**
     * Source names are supplied for matches so older career snapshots receive
     * the latest curated kits without requiring a data migration.
     *
     * @param  array<string, mixed>  $home
     * @param  array<string, mixed>  $away
     * @return array{home: array<string, mixed>, away: array<string, mixed>}
     */
    public function forMatch(array $home, array $away, ?string $homeSourceName = null, ?string $awaySourceName = null): array
    {
        if ($homeSourceName !== null) {
            $home = $this->forClub($homeSourceName);
        }
        if ($awaySourceName !== null) {
            $away = $this->forClub($awaySourceName);
        }

        $resolvedHome = $this->homeKit($home);
        $resolvedHome['strip'] = 'home';
        $resolvedAway = $this->homeKit($away);
        $resolvedAway['strip'] = 'home';

        if ($this->kitsClash($resolvedHome, $resolvedAway)) {
            $resolvedAway = $this->awayKit($away);
            $resolvedAway['strip'] = 'away';
        }

        if ($this->kitsClash($resolvedHome, $resolvedAway) && isset($away['third_kit']) && is_array($away['third_kit'])) {
            $resolvedAway = $this->homeKit($away['third_kit']);
            $resolvedAway['strip'] = 'third';
        }

        if ($this->kitsClash($resolvedHome, $resolvedAway)) {
            $resolvedAway = $this->generatedMatchKit($resolvedHome);
            $resolvedAway['strip'] = 'generated';
        }

        return ['home' => $resolvedHome, 'away' => $resolvedAway];
    }

    /**
     * @param  array{primary: string, secondary: string, shorts: string, pattern: string}  $kit
     * @return array<string, string>
     */
    private function resolveKit(array $kit, string $source): array
    {
        $primary = self::PALETTE[$kit['primary']] ?? $kit['primary'];
        $secondary = self::PALETTE[$kit['secondary']] ?? $kit['secondary'];
        $shorts = self::PALETTE[$kit['shorts']] ?? $kit['shorts'];

        return [
            'primary' => $primary,
            'secondary' => $secondary,
            'shorts' => $shorts,
            'accent' => $this->bestTextColour($primary),
            'goalkeeper' => $this->mostContrasting(array_values(array_unique([$primary, $secondary, $shorts]))),
            'pattern' => $kit['pattern'],
            'source' => $source,
        ];
    }

    /** @return array{array<string, string>, array<string, string>} */
    private function generatedKits(int $hash): array
    {
        $names = array_keys(self::PALETTE);
        $homeName = $names[$hash % count($names)];
        $shortsName = $names[($hash + 3) % count($names)];
        if ($homeName === $shortsName) {
            $shortsName = $names[($hash + 4) % count($names)];
        }
        $homePrimary = self::PALETTE[$homeName];
        $homeShorts = self::PALETTE[$shortsName];
        $awayPrimary = $this->mostContrasting([$homePrimary, $homeShorts]);
        $awayShorts = $this->mostContrasting([$awayPrimary]);

        return [
            $this->kitFromColours($homePrimary, $homePrimary, $homeShorts, 'solid', 'generated'),
            $this->kitFromColours($awayPrimary, $awayPrimary, $awayShorts, 'solid', 'generated'),
        ];
    }

    /**
     * @param  array<string, mixed>  $club
     * @return array<string, string>
     */
    private function homeKit(array $club): array
    {
        $primary = (string) ($club['primary'] ?? self::PALETTE['Blue']);
        $secondary = (string) ($club['secondary'] ?? $primary);
        $shorts = (string) ($club['shorts'] ?? $secondary);

        return $this->kitFromColours(
            $primary,
            $secondary,
            $shorts,
            (string) ($club['pattern'] ?? 'solid'),
            (string) ($club['source'] ?? 'generated'),
            (string) ($club['goalkeeper'] ?? $this->mostContrasting([$primary, $secondary, $shorts])),
        );
    }

    /**
     * @param  array<string, mixed>  $club
     * @return array<string, string>
     */
    private function awayKit(array $club): array
    {
        if (isset($club['away_kit']) && is_array($club['away_kit'])) {
            return $this->homeKit($club['away_kit']);
        }

        $legacyPrimary = (string) ($club['secondary'] ?? self::PALETTE['White']);
        $legacyShorts = (string) ($club['primary'] ?? self::PALETTE['Black']);

        return $this->kitFromColours($legacyPrimary, $legacyPrimary, $legacyShorts, 'solid', 'generated');
    }

    /** @return array<string, string> */
    private function kitFromColours(
        string $primary,
        string $secondary,
        string $shorts,
        string $pattern,
        string $source,
        ?string $goalkeeper = null,
    ): array {
        return [
            'primary' => $primary,
            'secondary' => $secondary,
            'shorts' => $shorts,
            'accent' => $this->bestTextColour($primary),
            'goalkeeper' => $goalkeeper ?? $this->mostContrasting(array_values(array_unique([$primary, $secondary, $shorts]))),
            'pattern' => $pattern,
            'source' => $source,
        ];
    }

    /**
     * @param  array<string, string>  $home
     * @return array<string, string>
     */
    private function generatedMatchKit(array $home): array
    {
        $against = array_values(array_unique([...$this->shirtColours($home), $home['shorts']]));
        $primary = $this->mostContrasting($against);
        $shorts = $this->mostContrasting([$primary]);

        return $this->kitFromColours($primary, $primary, $shorts, 'solid', 'generated');
    }

    /**
     * @param  array<string, string>  $left
     * @param  array<string, string>  $right
     */
    private function kitsClash(array $left, array $right): bool
    {
        $shirtDistance = PHP_INT_MAX;
        foreach ($this->shirtColours($left) as $leftColour) {
            foreach ($this->shirtColours($right) as $rightColour) {
                $shirtDistance = min($shirtDistance, $this->distance($leftColour, $rightColour));
            }
        }
        $shortsDistance = $this->distance($left['shorts'], $right['shorts']);

        return $shirtDistance < 180 || ($shirtDistance < 260 && $shortsDistance < 120);
    }

    /**
     * @param  array<string, string>  $kit
     * @return non-empty-list<string>
     */
    private function shirtColours(array $kit): array
    {
        if (in_array($kit['pattern'], ['solid', 'sleeves'], true) || $kit['primary'] === $kit['secondary']) {
            return [$kit['primary']];
        }

        return [$kit['primary'], $kit['secondary']];
    }

    /** @param non-empty-list<string> $against */
    private function mostContrasting(array $against): string
    {
        $best = self::PALETTE['Yellow'];
        $bestDistance = -1;
        foreach (self::PALETTE as $colour) {
            $distance = min(array_map(fn (string $other): int => $this->distance($colour, $other), $against));
            if ($distance > $bestDistance) {
                $best = $colour;
                $bestDistance = $distance;
            }
        }

        return $best;
    }

    private function bestTextColour(string $background): string
    {
        [$red, $green, $blue] = $this->rgb($background);
        $luminance = (299 * $red + 587 * $green + 114 * $blue) / 1000;

        return $luminance >= 150 ? '#171717' : '#FFFFFF';
    }

    private function distance(string $left, string $right): int
    {
        [$leftRed, $leftGreen, $leftBlue] = $this->rgb($left);
        [$rightRed, $rightGreen, $rightBlue] = $this->rgb($right);

        return abs($leftRed - $rightRed) + abs($leftGreen - $rightGreen) + abs($leftBlue - $rightBlue);
    }

    /** @return array{int, int, int} */
    private function rgb(string $colour): array
    {
        return [
            (int) hexdec(substr($colour, 1, 2)),
            (int) hexdec(substr($colour, 3, 2)),
            (int) hexdec(substr($colour, 5, 2)),
        ];
    }
}
