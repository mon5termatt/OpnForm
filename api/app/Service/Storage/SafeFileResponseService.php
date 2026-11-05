<?php

namespace App\Service\Storage;

use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;

class SafeFileResponseService
{
    public function serve(string $path, ?string $downloadName = null): BinaryFileResponse|StreamedResponse
    {
        abort_unless(Storage::exists($path), 404, 'File not found.');

        $downloadName = $downloadName ?? basename($path);
        $mimeType = Storage::mimeType($path) ?: 'application/octet-stream';
        $headers = [
            'Content-Type' => $mimeType,
            'Content-Security-Policy' => "default-src 'none'; script-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; sandbox",
            'X-Content-Type-Options' => 'nosniff',
            'X-Frame-Options' => 'DENY',
        ];

        $isInlineMedia = Str::startsWith($mimeType, ['image/', 'audio/']);

        // Prefer a real file response on the local disk so reverse proxies receive
        // Content-Length. Chunked streams without a length often fail as 0-byte
        // "Server problem" downloads in Chrome (common behind Zoraxy/Caddy/nginx).
        if (! $isInlineMedia && config('filesystems.default') === 'local') {
            $absolutePath = Storage::path($path);
            if (is_file($absolutePath)) {
                return response()->download($absolutePath, $downloadName, $headers);
            }
        }

        if (! $isInlineMedia) {
            $headers['Content-Disposition'] = 'attachment; filename="' . $downloadName . '"';
        }

        $stream = Storage::readStream($path);
        abort_if($stream === false, 404, 'File not found.');

        $size = Storage::size($path);
        if (is_int($size) && $size >= 0) {
            $headers['Content-Length'] = (string) $size;
        }

        return response()->stream(function () use ($stream) {
            try {
                fpassthru($stream);
            } finally {
                if (is_resource($stream)) {
                    fclose($stream);
                }
            }
        }, 200, $headers);
    }
}
