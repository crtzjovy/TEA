# CineVault Offline (iPhone)

An offline movie app. No PC, no server, no internet. Movies live on the iPhone itself.

## What it does
- Create an account on the phone (a simple lock) and sign in. Nothing goes online.
- Adds your videos, reads title / year / VJ / series (S01E02) from the file name.
- Makes a poster for each video from a frame of the video (about 15% in).
- Home shelves (Continue watching, Recently added, Movies, Series, Most watched, VJ shelves, genres), search, My List,
  resume where you stopped, series with seasons, edit details, delete to free space.

## Getting movies onto the iPhone
1. **Files app:** Account tab > Add videos from Files (copies them into the app).
2. **From a PC:** install Apple Devices (Windows 11) or iTunes, connect the iPhone, open the phone > File Sharing > CineVault,
   and drag videos in. Then open the app and tap Account > Scan for new files.
3. Or save videos in Files > On My iPhone > CineVault.

**MP4, M4V, MOV, MKV, AVI, WMV, FLV, WEBM** all play inside the app: MP4/M4V/MOV with Apple's player, the rest with the built-in
VLC engine (it also lets you pick the audio track and subtitles on MKV files). The app is about 100 MB bigger because of it.
Tip: name files like `Black Panther (2018) VJ Junior.mp4` or `Money Heist S01E03.mp4`.

## Build the app (no Mac needed)
1. Upload this folder to a private GitHub repository.
2. Make sure `.github/workflows/ios.yml` is the one in this zip (it installs the VLC engine with CocoaPods).
   Actions tab > **Build iPhone app** > Run workflow.
3. Download the artifact **CineVault-unsigned-ipa** and install CineVault.ipa with Sideloadly or AltStore (Apple ID).
   Free Apple ID apps expire after 7 days: install the new build **over** the old app. Do NOT delete the app,
   because deleting it also deletes the movies stored inside it.
