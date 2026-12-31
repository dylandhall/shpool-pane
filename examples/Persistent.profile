# Konsole profile: copy to ~/.local/share/konsole/Persistent.profile, replace
# the path with yours (Konsole does not expand ~ or $HOME here), and make it
# the default profile in Settings > Manage Profiles.
#
# LocalTabTitleFormat=%w shows the title the shell sets. Without it every tab
# is named after the wrapper script.

[General]
Name=Persistent
Command=/home/YOU/.local/bin/shpool-pane
LocalTabTitleFormat=%w
Parent=FALLBACK/
