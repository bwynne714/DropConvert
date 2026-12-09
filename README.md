# DropConvert

Drop in files, pick an output format, and click **Convert**. A short prompt at launch tells you where to find converted copies. They go into an `Output` folder beside each original. Everything runs offline and conversion starts on demand.

## Downloads

- Windows 10/11 x64. Double-click the EXE.
- macOS 11 or newer. Unzip the Mac download and open DropConvert.app.

Both packages are unsigned. Windows WebP decoding depends on the system WebP codec. The packages use the desktop frameworks supplied with each operating system.

Use **Dark mode** or **Light mode** in the top right to switch themes. DropConvert remembers your choice.

## Formats

| Drop in | Save as |
|---|---|
| JPG, PNG, WebP, GIF, BMP, or TIFF | JPG, PNG, BMP, TIFF, or PDF |
| PDF | JPG or PNG, one image per page |
| TXT or RTF | TXT or RTF |

For image-to-PDF conversions, each image becomes its own single-page PDF. Animated and multi-frame images use their first frame. TXT works with UTF-8 and RTF-to-TXT extracts the plain text.

Add a batch to see the output formats that work for every selected file. Use **Clear** to start over. When saving as JPG, the size limit defaults to 2 MB and can be adjusted. The app lowers JPG quality first and reduces dimensions if necessary. Successful JPGs are smaller than the selected limit. If a filename already exists, the app adds a number to the new copy's name.

## Build from source

On x86-64 Linux, install Python 3, GNU binutils with the i386pep linker target, and Clang or llvm-mc. Run:

```sh
python3 build/package.py
```

The downloads appear in `dist/`. The Windows launcher embeds the WPF code from `windows/app.ps1`. The Mac app bundles `mac/app.js` for the system JavaScript for Automation runtime.
