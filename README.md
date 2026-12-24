# LiveWall

A lightweight macOS app that plays a looping video as your desktop wallpaper, behind your icons and windows, on every display.

## Features
- Plays any video (MP4 or QuickTime) as a looping desktop wallpaper on all connected displays
- Ships with a default RevTech clip; pick your own any time
- Control window with a live preview: choose a video, set it as wallpaper, pause or resume
- Menu bar menu: change wallpaper, pause, remove wallpaper, sound, launch at login
- Pauses automatically when the displays sleep and resumes on wake
- Optional sound (off by default), played from the main display only, with a volume slider
- Remembers your chosen video between launches
- Rebuilds itself when displays are added, removed or rearranged

## How it works
Each display gets a borderless window at the desktop window level, so it sits behind icons and app windows and ignores mouse clicks. An `AVQueuePlayer` with `AVPlayerLooper` plays the video in a seamless loop. Your chosen video is saved as a bookmark, and Launch at Login uses `SMAppService`.

## Build
Requires macOS 14 or later and the Xcode command line tools.

    ./build.sh
    cp -R LiveWall.app /Applications/

`build.sh` compiles `main.swift` with `swiftc`, builds the app icon, bundles the default video, and ad-hoc signs the app.

## License
Code is MIT. See [LICENSE](LICENSE).
The RevTech logo and the bundled `revtech-r-hold.mp4` are not covered by the MIT license and may not be reused.

## Support

If you find this project useful and would like to support its continued development, any contribution is greatly appreciated. Contributions help cover hardware, computing costs, development tools and future updates.

- Buy Me a Coffee: https://buymeacoffee.com/revtechdynamics
- PayPal: https://paypal.me/revtechdynamicsllc

Contributions are completely optional. Reporting bugs, suggesting features or starring the repository are just as appreciated.
