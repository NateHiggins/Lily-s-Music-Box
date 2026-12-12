# Roof to Harukiya for Windows

Build from this repository root. The base directory is the extracted **full Windows x64** release from production pair 05 (revision `bb656bbdc`), including its matching runtime, PCK, native hose extension and notices. Supply the full 1080p24 Theora/Vorbis film with the city inserts. Its SHA-256 is `811fbd4e674e1aef09317b14680cf2bc7ce4cd7e5c8307125a6e2548e56667eb`.

```powershell
python distribution/showcase/build.py $baseDir $payloadDir $filmPath --exhibits $exhibitDir
ISCC "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
```

The exhibit directory contains the full newspaper as `speaker/front.webp` and `speaker/back.webp`, the nine pages of the first comic book as `lilith_01/page_01.jpg` through `page_09.jpg`, the loading still as `presentation/curtain.jpg`, and the credits backdrop as `presentation/skyline.jpg`. The standalone daily strip already ships in the base export. Keep the supplemental artwork outside the public repository. The packer uses FFmpeg and FFprobe to verify the full film before assembly. Use absolute paths and an empty payload directory. The packer copies the approved hiring contact from `distribution/showcase/employment-contact.txt`. Installed copies read it beside `Orison.exe`. Upgrades replace the stock placeholder or an empty file and preserve a customized contact.
