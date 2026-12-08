# human-gamepad-defaults.sed -- player 1 drives with a game pad by default
# (the box has no mouse or keyboard in normal use). Applied at build time to
# /usr/share/games/speed-dreams-2/drivers/human/preferences.xml, which the
# game copies to /data on first start; Options -> Controls still changes it.
#
# Axis numbers are the Linux evdev order SDL uses for both Xbox-type (xpad)
# and PlayStation (hid-playstation) pads: 0 left stick X, 2 L2/LT, 5 R2/RT.
# Triggers rest at -1 and read +1 when fully pressed. Steering: the stick's
# left half drives "left steer" (power -1 = more left as the axis falls),
# the right half "right steer". Gears stay automatic. Tested on a DualShock 4.
s|<attstr name="control" in="mouse,joystick" val="mouse"/>|<attstr name="control" in="mouse,joystick" val="joystick"/>|
/<section name="1">/,/<\/section>/{
s|"steer dead zone" val="[^"]*"|"steer dead zone" val="0.08"|
s|"left steer" val="[^"]*"|"left steer" val="AXIS0-0"|
s|"left steer min" val="[^"]*"|"left steer min" val="-1"|
s|"left steer max" val="[^"]*"|"left steer max" val="0"|
s|"left steer power" val="[^"]*"|"left steer power" val="-1"|
s|"right steer" val="[^"]*"|"right steer" val="AXIS0-0"|
s|"right steer min" val="[^"]*"|"right steer min" val="0"|
s|"right steer max" val="[^"]*"|"right steer max" val="1"|
s|"right steer power" val="[^"]*"|"right steer power" val="1"|
s|"throttle" val="[^"]*"|"throttle" val="AXIS5-0"|
s|"throttle min" val="[^"]*"|"throttle min" val="-1"|
s|"throttle max" val="[^"]*"|"throttle max" val="1"|
s|"throttle power" val="[^"]*"|"throttle power" val="1"|
s|"brake" val="[^"]*"|"brake" val="AXIS2-0"|
s|"brake min" val="[^"]*"|"brake min" val="-1"|
s|"brake max" val="[^"]*"|"brake max" val="1"|
s|"brake power" val="[^"]*"|"brake power" val="1"|
}
# Force feedback (wheels): the stock strength is barely felt on a Logitech
# G25; 250 % of it (Options -> Controls -> Force feedback still changes it).
/<section name="globalEffect">/,/<\/section>/s|"multiplier" unit="" val="[^"]*"|"multiplier" unit="" val="250"|
