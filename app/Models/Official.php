<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Storage;

class Official extends Model
{
    use HasFactory;

    protected $fillable = [
        'name',
        'position',
        'contact_number',
        'image_path',
        'term_start',
        'term_end',
    ];

    protected function casts(): array
    {
        return [
            'term_start' => 'date',
            'term_end' => 'date',
        ];
    }

    /**
     * Resolve a displayable URL for the official's photo, falling back to tracked
     * static assets in public/images when ephemeral container storage has not been seeded yet.
     */
    public function photoUrl(): ?string
    {
        if (empty($this->image_path)) {
            return null;
        }

        if (Storage::disk('public')->exists($this->image_path)) {
            return asset('storage/'.$this->image_path);
        }

        $bundledPath = public_path('images/'.ltrim($this->image_path, '/'));
        if (is_file($bundledPath)) {
            return asset('images/'.ltrim($this->image_path, '/'));
        }

        return null;
    }
}
