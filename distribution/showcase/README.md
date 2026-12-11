# Roof to Harukiya for Windows

Build from this repository root. The base directory is the extracted **full Windows x64** release from production pair 05 (revision `bb656bbdc`), including its matching runtime, PCK, native hose extension and notices. Supply the full 1080p24 Theora/Vorbis film with the city inserts. Its SHA-256 is `ed4039707f4423798a0f342982aa829e9102581aaa292c210f7ec40c1fa500ed`.

```powershell
python distribution/showcase/build.py $baseDir $payloadDir $filmPath
ISCC "/DPayload=$payloadDir" "/DOutput=$releaseDir" distribution/showcase/windows.iss
```

Use absolute paths and an empty payload directory. To personalize the credits, edit `employment-contact.txt` in the payload before compiling the installer. Installed copies also read the file beside `Orison.exe`.
