<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('barangay_advisories', function (Blueprint $table): void {
            $table->id();
            $table->string('title', 160);
            $table->string('category', 40)->default('general');
            $table->string('severity', 20)->default('info');
            $table->text('message');
            $table->string('affected_scope', 160)->nullable();
            $table->string('source_label', 120)->nullable();
            $table->string('source_url', 500)->nullable();
            $table->boolean('is_active')->default(true);
            $table->boolean('is_auto_suggested')->default(false);
            $table->foreignId('published_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('published_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->unsignedInteger('emails_sent_count')->default(0);
            $table->timestamps();

            $table->index(['is_active', 'expires_at', 'published_at'], 'barangay_advisories_active_window_idx');
            $table->index('published_by', 'barangay_advisories_published_by_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('barangay_advisories');
    }
};
