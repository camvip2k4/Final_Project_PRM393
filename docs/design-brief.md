# HolaFood mobile design brief
Register: Product.
Scene: Students and residents finding food on Android, plus owners and moderators managing a local catalog.
Direction: Warm, practical food discovery; photo-led restaurant cards and straightforward native forms.
Color: Restrained; background oklch(0.98 0.01 75), text oklch(0.24 0.02 45), accent oklch(0.55 0.17 40). Flutter theme uses matching sRGB colors.
Type: Android system sans, clear title/body hierarchy, no downloaded fonts.
Signature: Restaurant map pins and orange category chips, tied to actual local food data.
Dials: variance 3, motion 2, density 5.

Use Material 3 tokens, 16 px page gutters, 12 px card radius, 48 px minimum interaction targets, loading/empty/error/retry states. No fabricated catalog, ratings, photos or testimonials. Native Android rendering and widget/emulator tests replace web-only render-check scripts; any unavailable visual verification is recorded honestly.
