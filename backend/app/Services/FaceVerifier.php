<?php

namespace App\Services;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Http;

/**
 * Penghubung Laravel -> layanan Python (face_service).
 */
class FaceVerifier
{
    /** Ambil embedding (vektor angka) dari satu foto wajah. */
    public function embed(UploadedFile $file): array
    {
        return $this->send($file, '/embed', [])['embedding'];
    }

    /**
     * Bandingkan foto dengan embedding pegawai yang tersimpan.
     * @return array{match: bool, distance: float, threshold: float}
     */
    public function verify(UploadedFile $file, array $embeddings): array
    {
        return $this->send($file, '/verify', ['embeddings' => json_encode($embeddings)]);
    }

    private function send(UploadedFile $file, string $path, array $fields): array
    {
        $url = rtrim(config('services.face.url'), '/') . $path;

        try {
            $res = Http::timeout(60)->acceptJson()
                ->attach('photo', file_get_contents($file->getRealPath()), 'photo.jpg')
                ->post($url, $fields);
        } catch (ConnectionException $e) {
            throw new FaceException('unavailable');
        }

        if ($res->status() === 422) {
            $detail = $res->json('detail');
            throw new FaceException(in_array($detail, ['multiple_faces', 'spoof'], true) ? $detail : 'no_face');
        }

        if ($res->failed()) {
            throw new FaceException('unavailable');
        }

        return $res->json();
    }
}
