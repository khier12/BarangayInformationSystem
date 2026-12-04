#!/usr/bin/env bash
set -euo pipefail

PORT="${PORT:-10000}"

# Bind Apache dynamically to Render's $PORT
sed -ri "s/Listen [0-9]+/Listen ${PORT}/" /etc/apache2/ports.conf
sed -ri "s/<VirtualHost \*:[0-9]+>/<VirtualHost *:${PORT}>/" /etc/apache2/sites-available/000-default.conf

mkdir -p \
    storage/app/private \
    storage/app/public/officials \
    storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    bootstrap/cache

# Seed bundled Barangay Officials photos into ephemeral container storage if absent
if [ -d "public/images/officials" ]; then
    cp -rn public/images/officials/. storage/app/public/officials/ 2>/dev/null || true
fi

chown -R www-data:www-data storage bootstrap/cache

php artisan package:discover --ansi || true
php artisan storage:link --force || true

php artisan config:clear || true
php artisan route:clear || true
php artisan view:clear || true
php artisan config:cache
php artisan route:cache
php artisan view:cache

if [ "${RUN_MIGRATIONS:-true}" = "true" ]; then
    echo "Running database migrations..."
    php artisan migrate --force
fi

if [ "${SEED_IF_EMPTY:-false}" = "true" ]; then
    HAS_USERS=$(php -r "require 'vendor/autoload.php'; \$app = require 'bootstrap/app.php'; \$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap(); echo \App\Models\User::query()->exists() ? '1' : '0';" 2>/dev/null || echo "1")
    if [ "${HAS_USERS}" = "0" ]; then
        echo "Database is empty — running initial seed..."
        php artisan db:seed --force
    fi
fi

exec apache2-foreground
