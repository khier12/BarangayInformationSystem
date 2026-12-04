<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('certificates', function (Blueprint $table): void {
            $table->timestamp('released_at')->nullable()->after('date_issued');
            $table->foreignId('released_by')->nullable()->after('released_at')->constrained('users')->nullOnDelete();
            $table->string('claimed_by', 150)->nullable()->after('released_by');
            $table->unsignedInteger('print_count')->default(0)->after('claimed_by');
            $table->timestamp('last_printed_at')->nullable()->after('print_count');
        });
    }

    public function down(): void
    {
        Schema::table('certificates', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('released_by');
            $table->dropColumn(['released_at', 'claimed_by', 'print_count', 'last_printed_at']);
        });
    }
};
