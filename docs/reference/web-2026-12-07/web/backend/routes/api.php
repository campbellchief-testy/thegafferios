<?php

use App\Http\Controllers\Api\V1\Commerce\StripeWebhookController;
use App\Http\Controllers\Api\V1\EchoCommandController;
use App\Http\Controllers\Api\V1\HealthController;
use App\Http\Controllers\Api\V1\ReadinessController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function (): void {
    Route::get('/health', HealthController::class)->name('api.v1.health');
    Route::get('/readiness', ReadinessController::class)->name('api.v1.readiness');
    Route::post('/commands/echo', EchoCommandController::class)->name('api.v1.commands.echo');
    Route::post('/commerce/stripe/webhook', StripeWebhookController::class)->name('api.v1.commerce.stripe.webhook');
});
