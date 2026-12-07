<?php

namespace App\Domain\Football;

final class ManagerProfile
{
    public const NAME_VERSION = 3;

    private const FIRST_NAMES = [
        'Alex', 'Brian', 'Chris', 'Darren', 'Eddie', 'Frank', 'Graham',
        'Hugh', 'Ian', 'John', 'Kevin', 'Les', 'Martin', 'Neil', 'Owen',
        'Paul', 'Ray', 'Steve', 'Tony', 'Walter',
    ];

    private const LAST_NAMES = [
        'Abbott', 'Agana', 'Ainsworth', 'Allon', 'Anderton', 'Archdeacon',
        'Ashby', 'Aspin', 'Atkins', 'Austin', 'Bacon', 'Balmer', 'Barber',
        'Barlow', 'Barness', 'Barrick', 'Bates', 'Bazeley', 'Beardsmore',
        'Beaumont', 'Beesley', 'Benali', 'Beresford', 'Billing', 'Bishop',
        'Blackmore', 'Blissett', 'Bogan', 'Booth', 'Borrows', 'Brabin',
        'Branagan', 'Brazil', 'Breen', 'Bridge', 'Broadfoot', 'Bruce',
        'Budge', 'Burgess', 'Burns', 'Cadette', 'Canham', 'Carrick',
        'Carsley', 'Castle', 'Chalmers', 'Charlery', 'Chenoweth', 'Childs',
        'Clayton', 'Cockerill', 'Collett', 'Conroy', 'Cooksey', 'Cottee',
        'Cowan', 'Coyne', 'Creaney', 'Crook', 'Crouch', 'Curtis', 'Dalton',
        'Darton', 'Dearden', 'Denham', 'Dewhurst', 'Dicks', 'Dixon',
        'Docherty', 'Dolby', 'Dorigo', 'Downing', 'Druce', 'Durkan',
        'Dyche', 'Eadie', 'Ebdon', 'Edmondson', 'Ehiogu', 'Ellen', 'Eyres',
        'Fawcett', 'Fenton', 'Fisher', 'Flitcroft', 'Foyle', 'French',
        'Furman', 'Gallagher', 'Gardiner', 'Garratt', 'Gathergood', 'Gibbs',
        'Gilbert', 'Gillespie', 'Gleghorn', 'Gooding', 'Gortari', 'Grainger',
        'Grayston', 'Griffith', 'Groves', 'Hadley', 'Hamill', 'Hardy',
        'Harriott', 'Hartson', 'Haylock', 'Hazel', 'Heath', 'Henbest',
        'Hendrie', 'Herring', 'Hewlett', 'Hignett', 'Hillier', 'Hodges',
        'Holden', 'Hooper', 'Horne', 'Horsepool', 'Howarth', 'Howie',
        'Hurdle', 'Hutchings', 'Huxford', 'Ireland', 'Iwelumo', 'Jeffrey',
        'Joachim', 'Johal', 'Johnston', 'Juryeff', 'Kempster', 'Kerslake',
        'Kirby', 'Knott', 'Kreet', 'Laker', 'Lampkin', 'Lavin', 'Leaburn',
        'Lennon', 'Leslie', 'Liddell', 'Linton', 'Littlejohn', 'Longdon',
        'Lucketti', 'Lyttle', 'Macauley', 'Makin', 'Manuel', 'Marriott',
        'Maskell', 'Mauge', 'McCartney', 'McDougald', 'McGleish', 'McGreen',
        'McKop', 'McManus', 'McPherson', 'Meara', 'Melville', 'Miles',
        'Milner', 'Minto', 'Mohan', 'Moody', 'Morley', 'Mortimer', 'Moyes',
        'Mundee', 'Muselwhite', 'Myall', 'Nesbitt', 'Nevin', 'Newport',
        'Nixon', 'Norbury', 'Nowicki', 'Oatway', 'Oliver', 'Osborn', 'Owens',
        'Parkhill', 'Partridge', 'Payton', 'Pemberton', 'Pennant', 'Percival',
        'Philiskirk', 'Pickering', 'Pointon', 'Pooley', 'Pressman', 'Primmer',
        'Prokas', 'Purnell', 'Ramage', 'Rashleigh', 'Rawlinson', 'Redfearn',
        'Regis', 'Rigby', 'Ripley', 'Robins', 'Rodgerson', 'Rooney',
        'Rowantree', 'Royce', 'Rushworth', 'Salako', 'Sanchez', 'Sanmartin',
        'Saunders', 'Seagraves', 'Sellars', 'Shakespear', 'Sheffield',
        'Sheppard', 'Sherwood', 'Short', 'Shutt', 'Skelly', 'Smart',
        'Southall', 'Speak', 'Squires', 'Stallard', 'Stannard', 'Starbuck',
        'Stein', 'Stephenson', 'Stockwell', 'Stowell', 'Sturgess', 'Sussex',
        'Swann', 'Tankard', 'Tempelton', 'Thornber', 'Thurkettle', 'Tillson',
        'Tinnion', 'Toshack', 'Trollope', 'Turnbull', 'Tweed', 'Varadi',
        'Vickers', 'Vinnecombe', 'Waddock', 'Warhurst', 'Watkins', 'Webber',
        'Weller', 'Wetherall', 'Whitehouse', 'Whitlow', 'Winstanley',
        'Woodthorpe', 'Woolnough', 'Wrack', 'Yates', 'Yeates', 'Zelem',
    ];

    /** @param array<string, mixed> $club
     * @return array<string, mixed>
     */
    public static function employed(array $club, int $index, int $baseSeed): array
    {
        $country = (string) ($club['country'] ?? 'England');

        return [
            ...self::identity($index, $baseSeed, (string) ($club['reputation'] ?? ClubReputation::National->value), $country),
            'club_name' => (string) $club['name'],
            'status' => 'employed',
            'confidence' => 55,
            'patience' => 35 + (($index * 17) % 46),
            'poor_run' => 0,
            'assessments' => 0,
        ];
    }

    /** @return array<string, mixed> */
    public static function unemployed(int $index, int $baseSeed, string $reputation, string $country = 'England'): array
    {
        return [
            ...self::identity($index, $baseSeed, $reputation, $country),
            'club_name' => null,
            'previous_club_name' => null,
            'status' => 'unemployed',
            'confidence' => 55,
            'patience' => 35 + (($index * 17) % 46),
            'poor_run' => 0,
            'assessments' => 0,
        ];
    }

    public static function targetAbility(string $reputation): int
    {
        return match (ClubReputation::tryFrom($reputation)) {
            ClubReputation::World => 92,
            ClubReputation::Continental => 84,
            ClubReputation::National => 75,
            ClubReputation::Regional => 64,
            ClubReputation::Local => 53,
            ClubReputation::Obscure => 41,
            ClubReputation::Minnow => 29,
            default => 64,
        };
    }

    public static function generatedName(int $index, int $baseSeed, string $country = 'England'): string
    {
        $identityIndex = abs($index + ($baseSeed % 400));
        $firstNames = self::firstNames($country);
        $lastNames = self::lastNames($country);
        $distinctSurname = self::LAST_NAMES[$identityIndex % count(self::LAST_NAMES)];
        $localSurname = str_replace(' ', '-', $lastNames[$identityIndex % count($lastNames)]);
        $surname = $country === 'England'
            ? $distinctSurname
            : $distinctSurname.'-'.$localSurname;

        return $firstNames[$identityIndex % count($firstNames)]
            .' '
            .$surname;
    }

    /** @return array{manager_id: string, name: string, name_version: int, ability: int, reputation: string, country: string} */
    private static function identity(int $index, int $baseSeed, string $reputation, string $country): array
    {
        $rng = SeededRandom::named($baseSeed, 'manager-ability-'.$index);

        return [
            'manager_id' => 'manager-'.substr(hash('sha256', $baseSeed.'|'.$index), 0, 16),
            'name' => self::generatedName($index, $baseSeed, $country),
            'name_version' => self::NAME_VERSION,
            'ability' => max(1, min(100, self::targetAbility($reputation) + $rng->between(-4, 4))),
            'reputation' => $reputation,
            'country' => $country,
        ];
    }

    /** @return list<string> */
    private static function firstNames(string $country): array
    {
        return match ($country) {
            'Scotland' => ['Alastair', 'Callum', 'Duncan', 'Euan', 'Fraser', 'Gordon', 'Hamish', 'Iain', 'Malcolm', 'Ross', 'Stewart'],
            'Republic of Ireland', 'Ireland' => ['Aidan', 'Brendan', 'Ciarán', 'Declan', 'Eamon', 'Fergal', 'Kieran', 'Liam', 'Niall', 'Ronan', 'Seamus'],
            'France' => ['Alain', 'Antoine', 'Bastien', 'Christophe', 'Didier', 'Étienne', 'François', 'Laurent', 'Olivier', 'Pascal', 'Rémi'],
            'Germany', 'Austria', 'Switzerland' => ['Andreas', 'Dieter', 'Felix', 'Franz', 'Hannes', 'Johannes', 'Klaus', 'Lukas', 'Matthias', 'Rainer', 'Stefan'],
            'Italy', 'Malta' => ['Alessandro', 'Carlo', 'Davide', 'Enzo', 'Fabio', 'Giancarlo', 'Lorenzo', 'Marco', 'Matteo', 'Roberto', 'Simone'],
            'Spain' => ['Alejandro', 'Álvaro', 'Carlos', 'Diego', 'Fernando', 'Javier', 'Jorge', 'Miguel', 'Pablo', 'Sergio'],
            'Portugal' => ['André', 'Bruno', 'Diogo', 'Eduardo', 'Fábio', 'João', 'Paulo', 'Pedro', 'Rui', 'Tiago'],
            'Netherlands', 'Belgium', 'Luxembourg' => ['Bram', 'Daan', 'Geert', 'Jeroen', 'Johan', 'Koen', 'Lars', 'Pieter', 'Ruben', 'Wim'],
            'Denmark', 'Norway', 'Sweden', 'Finland', 'Iceland' => ['Anders', 'Erik', 'Henrik', 'Johan', 'Lars', 'Magnus', 'Mikkel', 'Nils', 'Søren', 'Viktor'],
            'Poland', 'Czechoslovakia' => ['Adam', 'Jakub', 'Jan', 'Kamil', 'Krzysztof', 'Marek', 'Mateusz', 'Pavel', 'Piotr', 'Tomasz'],
            'Hungary', 'Romania', 'Russia', 'Bulgaria' => ['Aleksandr', 'Andrei', 'Bálint', 'Bogdan', 'Gábor', 'Ion', 'Mihai', 'Nikolai', 'Petar', 'Viktor'],
            'Yugoslavia', 'Albania' => ['Aleksandar', 'Bojan', 'Dejan', 'Dragan', 'Ilir', 'Ivan', 'Marko', 'Milan', 'Nikola', 'Zoran'],
            'Greece', 'Cyprus' => ['Alexandros', 'Dimitris', 'Giorgos', 'Kostas', 'Manolis', 'Nikos', 'Stavros', 'Theodoros', 'Vasilis'],
            'Turkey' => ['Ali', 'Burak', 'Cem', 'Emre', 'Hakan', 'Kerem', 'Mehmet', 'Mert', 'Ozan', 'Selim'],
            default => self::FIRST_NAMES,
        };
    }

    /** @return list<string> */
    private static function lastNames(string $country): array
    {
        return match ($country) {
            'Scotland' => ['Abercrombie', 'Bannerman', 'Calderwood', 'Dalglish', 'Drummond', 'Farquhar', 'Grierson', 'MacAskill', 'MacLeish', 'Maitland', 'Ramsay', 'Strachan', 'Urquhart', 'Wedderburn'],
            'Republic of Ireland', 'Ireland' => ['Brennan', 'Callaghan', 'Dempsey', 'Doherty', 'Donnelly', 'Flanagan', 'Kavanagh', 'Kelleher', 'Maguire', 'Moloney', 'O’Rourke', 'Sweeney', 'Tierney'],
            'France' => ['Arnaud', 'Bessette', 'Chevalier', 'Delacroix', 'Deschamps', 'Fontaine', 'Girard', 'Lemaire', 'Marchand', 'Mercier', 'Perrin', 'Renaud', 'Toussaint', 'Vasseur'],
            'Germany', 'Austria', 'Switzerland' => ['Adler', 'Baumann', 'Brandt', 'Engel', 'Falkenberg', 'Hartmann', 'Keller', 'König', 'Krüger', 'Neumann', 'Richter', 'Schuster', 'Vogel', 'Zimmermann'],
            'Italy', 'Malta' => ['Bellini', 'Caruso', 'De Luca', 'Esposito', 'Ferretti', 'Fontana', 'Greco', 'Lombardi', 'Mancini', 'Moretti', 'Parisi', 'Rinaldi', 'Sartori', 'Valentini', 'Vitale'],
            'Spain' => ['Aguirre', 'Blanco', 'Cabrera', 'Domínguez', 'Estévez', 'Gallego', 'Herrera', 'Ibáñez', 'Montalvo', 'Ortega', 'Prieto', 'Quintana', 'Salazar', 'Valdés'],
            'Portugal' => ['Azevedo', 'Barros', 'Carvalho', 'Coelho', 'Correia', 'Figueiredo', 'Machado', 'Nogueira', 'Paiva', 'Queirós', 'Ribeiro', 'Tavares', 'Varela'],
            'Netherlands', 'Belgium', 'Luxembourg' => ['Bosman', 'Dijkstra', 'Hoekstra', 'Kuipers', 'Meijer', 'Mulder', 'Prins', 'Smeets', 'Van Aken', 'Van den Berg', 'Van Loon', 'Verhoeven', 'Willems'],
            'Denmark', 'Norway', 'Sweden', 'Finland', 'Iceland' => ['Bergström', 'Eklund', 'Haldorsen', 'Isaksen', 'Järvinen', 'Kristiansen', 'Lindholm', 'Mikkelsen', 'Nyström', 'Rasmussen', 'Solberg', 'Thorsen', 'Vestergaard'],
            'Poland', 'Czechoslovakia' => ['Borkowski', 'Czerwiński', 'Dąbrowski', 'Jankowski', 'Kaczmarek', 'Kopecký', 'Kowalczyk', 'Kříž', 'Mazur', 'Pawlak', 'Procházka', 'Sikora', 'Wójcik', 'Zawadzki'],
            'Hungary', 'Romania', 'Russia', 'Bulgaria' => ['Balogh', 'Barbu', 'Dragomir', 'Georgiev', 'Horváth', 'Ionescu', 'Kovács', 'Mikhailov', 'Nagy', 'Petrescu', 'Popescu', 'Sokolov', 'Stoian', 'Varga', 'Volkov'],
            'Yugoslavia', 'Albania' => ['Đorđević', 'Hadžić', 'Hoxha', 'Jovanović', 'Kovačević', 'Marković', 'Nikolić', 'Petrović', 'Popović', 'Stojanović', 'Vuković', 'Zeqiri'],
            'Greece', 'Cyprus' => ['Anastasiou', 'Christodoulou', 'Georgiou', 'Karagiannis', 'Konstantinou', 'Nikolaidis', 'Papadakis', 'Pappas', 'Stavrou', 'Theodorou'],
            'Turkey' => ['Aksoy', 'Arslan', 'Aydın', 'Çelik', 'Demir', 'Doğan', 'Kaya', 'Öztürk', 'Şahin', 'Yalçın', 'Yıldız'],
            default => self::LAST_NAMES,
        };
    }
}
