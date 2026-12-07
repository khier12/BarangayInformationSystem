<?php

namespace App\Jobs;

use App\Support\FirebaseCloudMessaging;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class SendResidentPushNotification implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    /** @param  array<string, scalar|null>  $data */
    public function __construct(
        public int $userId,
        public string $title,
        public string $body,
        public array $data = [],
        public bool $urgent = false,
    ) {}

    public function handle(FirebaseCloudMessaging $fcm): void
    {
        $fcm->sendToUser($this->userId, $this->title, $this->body, $this->data, $this->urgent);
    }
}
