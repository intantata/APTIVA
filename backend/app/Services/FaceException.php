<?php

namespace App\Services;

class FaceException extends \RuntimeException
{
    public function __construct(public readonly string $reason, string $message = '')
    {
        parent::__construct($message ?: $reason);
    }

    public function userMessage(): string
    {
        return match ($this->reason) {
            'multiple_faces' => 'Terdeteksi lebih dari satu wajah. Pastikan hanya wajah Anda yang terlihat.',
            'spoof'          => 'Foto terdeteksi bukan wajah asli. Gunakan kamera langsung.',
            'unavailable'    => 'Layanan pengenalan wajah sedang tidak tersedia. Coba lagi nanti.',
            default          => 'Wajah tidak terdeteksi. Lepas helm/masker dan pastikan wajah terlihat jelas.',
        };
    }
}
