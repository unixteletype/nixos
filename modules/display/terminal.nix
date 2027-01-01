{ st, fetchurl }:

st.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [
    (fetchurl {
      url = "https://st.suckless.org/patches/alpha/st-alpha-20240814-a0274bc.diff";
      hash = "sha256-Vi9qS67euJyLbfssLxSmn5Mn+otxpQk+cCGeOXlLjUI=";
    })
  ];
  postPatch = (old.postPatch or "") + ''
    # Point sizes follow the Xft DPI selected by the display service.
    substituteInPlace config.def.h \
      --replace-fail 'Liberation Mono:pixelsize=12' 'monospace:size=13' \
      --replace-fail 'borderpx = 2;' 'borderpx = 14;' \
      --replace-fail 'float alpha = 0.8;' 'float alpha = 0.78;'
    sed -i '/static const char \*colorname\[\] = {/,/^};/c\
    static const char *colorname[] = {\
      "#101827", "#ff8f88", "#85d9ad", "#f4c78e",\
      "#8dbaff", "#c6a6f7", "#70d7ce", "#d1dfef",\
      "#8396ac", "#ffaea6", "#b3f2cc", "#ffe1ab",\
      "#bacfff", "#dac6ff", "#a5f6ea", "#f2f8ff",\
      [256] = "#70d7ce", "#101827", "#ebf3ff", "#101827",\
    };' config.def.h
    # Inherit the large desktop pointer instead of the core X11 cursor.
    substituteInPlace x.c --replace-fail 'XDefineCursor(xw.dpy, xw.win, cursor);' 'XUndefineCursor(xw.dpy, xw.win);'
  '';
})
