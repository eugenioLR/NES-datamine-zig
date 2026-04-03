# NES datamining 
This code extracts image data from NES roms by extracting the values from the CHR ROM.

The image data doesn't have intrinsic color, so we apply a default palette.

To install the necessary dependencies run:
```
$ zig fetch --save git+https://github.com/joegm/flags
$ zig fetch --save git+https://github.com/zigimg/zigimg.git
```

Then to compile and run the program:
```
$ zig build
$ zig-out/bin/datamine_NES --rom-path [path to NES rom] --out-path tiles.png
```

Example for Super Mario Bros:

<img width="256" height="1024" alt="smb-tiles" src="https://github.com/user-attachments/assets/29a6eb3c-356a-4f3f-ad25-a81c21997b88" />
