<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

class CurrentDatabaseSeeder extends Seeder
{
    public function run(): void
    {
        /** @var array{tables: array<string, list<array<string, mixed>>>, files: list<array{disk: string, path: string}>} $snapshot */
        $snapshot = json_decode(
            File::get(database_path('seeders/data/current-database.json')),
            true,
            flags: JSON_THROW_ON_ERROR,
        );

        DB::transaction(function () use ($snapshot): void {
            foreach (array_keys($snapshot['tables']) as $table) {
                if (DB::table($table)->exists()) {
                    throw new RuntimeException(
                        'The database snapshot requires empty application tables. Back up existing data before using php artisan migrate:fresh --seed.',
                    );
                }
            }

            $isPostgres = DB::getDriverName() === 'pgsql';
            $booleanColumns = ['is_voter', 'keep_identity_confidential', 'is_active'];

            foreach ($snapshot['tables'] as $table => $records) {
                if ($isPostgres) {
                    $records = array_map(static function (array $row) use ($booleanColumns): array {
                        foreach ($booleanColumns as $column) {
                            if (array_key_exists($column, $row) && $row[$column] !== null) {
                                $row[$column] = (bool) $row[$column];
                            }
                        }

                        return $row;
                    }, $records);
                }

                foreach (array_chunk($records, 100) as $chunk) {
                    DB::table($table)->insert($chunk);
                }

                if ($isPostgres && ! empty($records) && array_key_exists('id', $records[0])) {
                    $sequence = DB::selectOne('SELECT pg_get_serial_sequence(?, ?) AS seq', [$table, 'id']);
                    if ($sequence?->seq) {
                        $maxId = (int) (DB::table($table)->max('id') ?? 1);
                        DB::selectOne('SELECT setval(?, ?, true)', [$sequence->seq, max(1, $maxId)]);
                    }
                }
            }

            foreach ($snapshot['files'] as $file) {
                $contents = File::get(database_path('seeders/data/files/'.$file['disk'].'/'.$file['path']));

                if (! Storage::disk($file['disk'])->put($file['path'], $contents)) {
                    throw new RuntimeException('Unable to restore snapshot file: '.$file['path']);
                }
            }
        });
    }
}
