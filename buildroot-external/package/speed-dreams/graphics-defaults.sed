# graphics-defaults.sed -- the graphics options the Pi 5 holds 50 FPS with
# (docs/performance.md), on by default. Applied at build time to
# /usr/share/games/speed-dreams-2/config/graph.xml and screen.xml, which the
# game copies to /data on first start; Options -> Graphics / OpenGL still
# change them.
#
# graph.xml: tyre smoke and skid marks (the game's own defaults; the data
# package ships them off).
s|<attnum name="smoke value" val="[^"]*"/>|<attnum name="smoke value" val="300"/>|
s|<attnum name="skid value" val="[^"]*"/>|<attnum name="skid value" val="20"/>|
# screen.xml: anisotropic filtering (the road stays sharp far ahead).
s|<attnum name="anisotropic filtering" val="[^"]*"/>|<attnum name="anisotropic filtering" val="2"/>|
# graph.xml: the sky dome at 20 km (a real sky with sun and clouds instead
# of a flat background): 50 FPS in the chase and in-car views since the
# fork's draw-call fixes, ~3.5 ms of GPU per frame.
s|<attnum name="sky dome distance" val="[^"]*"/>|<attnum name="sky dome distance" val="20000"/>|
