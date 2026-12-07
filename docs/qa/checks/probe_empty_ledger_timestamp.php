<?php
// Isolated synthetic model accessor only; no database, app bootstrap or environment load.
require rtrim($argv[1], '/').'/vendor/autoload.php';
$container = new Illuminate\Container\Container;
$container->instance('date', new Illuminate\Support\DateFactory);
Illuminate\Support\Facades\Date::setFacadeApplication($container);
$row = new App\Models\CreditLedgerEntry;
$row->setDateFormat('Y-m-d H:i:s');
foreach (['', '2026-02-30 10:00:00'] as $raw) {
    $row->setRawAttributes(['created_at' => $raw]);
    $date = $row->created_at;
    echo json_encode(['synthetic_raw' => $raw === '' ? 'empty synthetic' : $raw, 'parsed_type' => get_debug_type($date), 'nonnull' => $date !== null, 'invalid_calendar_normalized' => $raw === '' ? null : $date->format('Y-m-d H:i:s')]), PHP_EOL;
}
