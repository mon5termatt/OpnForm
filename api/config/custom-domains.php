<?php

$caddyConfigured = ! empty(env('CADDY_SECRET')) && ! empty(env('CADDY_AUTHORIZED_IPS', ''));
$selfHosted = filter_var(env('APP_SELF_HOSTED', true), FILTER_VALIDATE_BOOLEAN);

// Explicit override wins. Otherwise self-hosted enables workspace/form custom domains
// without requiring Caddy on-demand TLS (bring your own reverse proxy). Cloud still
// requires Caddy env unless CUSTOM_DOMAINS_ENABLED is set.
$enabled = env('CUSTOM_DOMAINS_ENABLED') !== null
    ? filter_var(env('CUSTOM_DOMAINS_ENABLED'), FILTER_VALIDATE_BOOLEAN)
    : ($selfHosted || $caddyConfigured);

return [

    'enabled' => $enabled,
    'caddy_secret' => env('CADDY_SECRET'),
    'authorized_ips' => array_values(array_filter(array_map('trim', explode(',', env('CADDY_AUTHORIZED_IPS', ''))))),

];
