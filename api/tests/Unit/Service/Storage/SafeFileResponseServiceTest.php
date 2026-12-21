<?php

use App\Service\Storage\SafeFileResponseService;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Tests\TestCase;

uses(TestCase::class);

it('serves audio assets inline', function (): void {
    $stream = fopen('php://temp', 'r+');
    fwrite($stream, 'audio content');
    rewind($stream);

    Storage::shouldReceive('readStream')
        ->once()
        ->with('forms/assets/podcast.mp3')
        ->andReturn($stream);
    Storage::shouldReceive('mimeType')
        ->once()
        ->with('forms/assets/podcast.mp3')
        ->andReturn('audio/mpeg');
    Storage::shouldReceive('size')
        ->once()
        ->with('forms/assets/podcast.mp3')
        ->andReturn(13);

    $response = app(SafeFileResponseService::class)->serve('forms/assets/podcast.mp3', 'podcast.mp3');

    expect($response->headers->get('Content-Type'))->toBe('audio/mpeg');
    expect($response->headers->get('Content-Disposition'))->toBeNull();
    expect($response->headers->get('Content-Length'))->toBe('13');

    fclose($stream);
});

it('serves local attachments as downloadable files with content length', function (): void {
    $relativePath = 'exports/temp/example.csv';
    $absolutePath = storage_path('app/'.$relativePath);
    @mkdir(dirname($absolutePath), 0777, true);
    file_put_contents($absolutePath, "id,name\n1,Ada\n");

    config()->set('filesystems.default', 'local');

    try {
        $response = app(SafeFileResponseService::class)->serve($relativePath, 'example.csv');

        expect($response)->toBeInstanceOf(BinaryFileResponse::class);
        expect($response->headers->get('Content-Disposition'))
            ->toContain('attachment')
            ->toContain('example.csv');
        expect($response->headers->get('Content-Length'))->toBe((string) filesize($absolutePath));
        expect($response->headers->get('X-Content-Type-Options'))->toBe('nosniff');
    } finally {
        @unlink($absolutePath);
    }
});

it('returns a 404 before streaming a missing file', function (): void {
    Storage::fake('local');

    expect(fn (): BinaryFileResponse|\Symfony\Component\HttpFoundation\StreamedResponse => app(SafeFileResponseService::class)->serve('missing.pdf'))
        ->toThrow(\Symfony\Component\HttpKernel\Exception\NotFoundHttpException::class, 'File not found.');
});
