<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('civic_feed_analyses', function (Blueprint $table): void {
            $table->id();
            $table->string('source_key', 120);
            $table->string('external_id', 64);
            $table->string('content_hash', 64)->index();
            $table->string('source_title', 255);
            $table->string('source_url', 500)->nullable();
            $table->string('status', 40)->default('not_applicable')->index();
            $table->boolean('applies_to_kayanlog')->default(false);
            $table->date('effective_date')->nullable();
            $table->string('levels_scope', 180)->nullable();
            $table->text('reason')->nullable();
            $table->string('ai_model', 120)->nullable();
            $table->json('raw_result')->nullable();
            $table->foreignId('barangay_advisory_id')
                ->nullable()
                ->constrained('barangay_advisories')
                ->nullOnDelete();
            $table->timestamp('analyzed_at')->nullable();
            $table->timestamps();

            $table->unique(['source_key', 'external_id']);
            $table->index('barangay_advisory_id');
        });

        Schema::table('incident_reports', function (Blueprint $table): void {
            $table->json('ai_analysis')->nullable()->after('alert_email_status');
            $table->timestamp('ai_analyzed_at')->nullable()->after('ai_analysis');
        });

        if (DB::getDriverName() === 'pgsql') {
            DB::statement('ALTER TABLE public.civic_feed_analyses ENABLE ROW LEVEL SECURITY');
        }
    }

    public function down(): void
    {
        Schema::table('incident_reports', function (Blueprint $table): void {
            $table->dropColumn(['ai_analysis', 'ai_analyzed_at']);
        });

        Schema::dropIfExists('civic_feed_analyses');
    }
};
