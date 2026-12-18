<?php

$caddyConfigured = ! empty(env('CADDY_SECRET')) && ! empty(env('CADDY_AUTHORIZED_IPS', ''));

// Serving custom domains still depends on the Caddy/on-demand TLS path (or an
// explicit override). Do not default this on for self-hosted: Docker ships
// NUXT_PUBLIC_APP_URL=/, and enabling the flag makes the client treat the
// instance host as a custom domain and redirect-loop.
$enabled = env('CUSTOM_DOMAINS_ENABLED') !== null
    ? filter_var(env('CUSTOM_DOMAINS_ENABLED'), FILTER_VALIDATE_BOOLEAN)
    : $caddyConfigured;

return [

    'enabled' => $enabled,
    'caddy_secret' => env('CADDY_SECRET'),
    'authorized_ips' => array_values(array_filter(array_map('trim', explode(',', env('CADDY_AUTHORIZED_IPS', ''))))),

];
