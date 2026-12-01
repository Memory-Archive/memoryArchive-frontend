# Photos for the app

Put your photos in this folder with exactly these file names. Until a file is
added, the app shows a grey placeholder box with the file name written in it,
so nothing crashes.

| File name | Where it shows | Suggested photo | Size |
| --- | --- | --- | --- |
| `splash_photo.jpeg` | Splash, inside the small photo card | a sunset over the sea (the designs use the Alexandria Corniche) | square, 400 × 400 |
| `onboarding_places.jpeg` | Onboarding 1, "Save the places that matter" | a place you love | portrait, 1080 × 1300 |
| `onboarding_memories.jpeg` | Onboarding 2, "Turn moments into memories" | friends or family on a trip | portrait, 1080 × 1300 |
| `onboarding_timeline.jpeg` | Onboarding 3, "Relive them, month by month" | an everyday moment | portrait, 1080 × 1300 |
| `login_polaroid_left.jpeg` | Log in, left photo card | any trip photo | square, 400 × 400 |
| `login_polaroid_center.jpeg` | Log in, middle card (caption "summer, 2023") | a beach or summer photo, no famous landmark | square, 400 × 400 |
| `login_polaroid_right.jpeg` | Log in, right photo card | any trip photo | square, 400 × 400 |
| `sample_memory_1.jpeg` | Sample memory, mock mode only | landscape | 1200 × 800 |
| `sample_memory_2.jpeg` | Sample memory, mock mode only | landscape | 1200 × 800 |
| `sample_memory_3.jpeg` | Sample memory, mock mode only | landscape | 1200 × 800 |

Memories and places don't use files from this folder. Their photos are the
ones the user picks in the app. Until the server can receive photo files,
memories without a photo show a light green box with a photo icon.

`.jpg` and `.png` both work, but the name must match. If you use `.png`, change
the extension in `lib/core/constants/asset_paths.dart` too.

After adding or renaming files, stop the app and run it again (hot reload does
not pick up new assets).
