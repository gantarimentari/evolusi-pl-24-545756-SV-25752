FROM php:8.3.38-cli-alpine AS builder

RUN apk add --no-cache git unzip $PHPIZE_DEPS \
    && docker-php-ext-install pdo_mysql

COPY --from=composer:2.11.4 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www

COPY composer.json composer.lock ./

RUN composer install --no-dev --prefer-dist \
    --no-interaction --no-scripts --no-autoloader

COPY . .

RUN composer dump-autoload --no-dev --optimize


# Stage 2: Runtime
FROM php:8.3.38-cli-alpine AS runtime

WORKDIR /var/www

COPY --from=builder /usr/local/lib/php/extensions/ /usr/local/lib/php/extensions/
COPY --from=builder /usr/local/etc/php/conf.d/ /usr/local/etc/php/conf.d/

COPY --from=builder /var/www/app ./app
COPY --from=builder /var/www/bootstrap ./bootstrap
COPY --from=builder /var/www/config ./config
COPY --from=builder /var/www/database ./database
COPY --from=builder /var/www/public ./public
COPY --from=builder /var/www/resources ./resources
COPY --from=builder /var/www/routes ./routes
COPY --from=builder /var/www/vendor ./vendor
COPY --from=builder /var/www/artisan /var/www/composer.json ./

RUN mkdir -p storage/framework/cache/data \
    storage/framework/sessions \
    storage/framework/views \
    storage/logs \
    storage/app/public \
    storage/app/private \
    && touch database/database.sqlite \
    && chown -R www-data:www-data storage bootstrap/cache database \
    && chmod -R 775 storage bootstrap/cache database

EXPOSE 8000

USER www-data

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD php -r "exit(@file_get_contents('http://127.0.0.1:8000/up') === false ? 1 : 0);"

CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=8000"]