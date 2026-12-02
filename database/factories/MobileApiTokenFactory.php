<?php

namespace Database\Factories;

use App\Models\MobileApiToken;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<MobileApiToken>
 */
class MobileApiTokenFactory extends Factory
{
    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'name' => 'kaconnect-mobile',
            'token_hash' => hash('sha256', bin2hex(random_bytes(32))),
            'last_used_at' => null,
            'expires_at' => now()->addDays(30),
        ];
    }
}
