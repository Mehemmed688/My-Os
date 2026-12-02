#!/bin/sh -e
HOSTNAME="$1"
[ -n "$HOSTNAME" ] || HOSTNAME=myos
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

rc_add() {
	mkdir -p "$tmp/etc/runlevels/$2"
	ln -sf "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}

mkdir -p "$tmp/etc/apk" "$tmp/etc/local.d" "$tmp/etc/lightdm" \
	"$tmp/etc/sudoers.d" "$tmp/etc/NetworkManager" \
	"$tmp/usr/local/bin" "$tmp/etc/udev/rules.d" \
	"$tmp/etc/skel/.config/autostart" \
	"$tmp/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml"
echo "$HOSTNAME" > "$tmp/etc/hostname"

cat > "$tmp/etc/apk/repositories" <<EOF
https://dl-cdn.alpinelinux.org/alpine/v3.20/main
https://dl-cdn.alpinelinux.org/alpine/v3.20/community
EOF

cat > "$tmp/etc/apk/world" <<EOF
alpine-base
openrc
eudev
udev-init-scripts
dbus
elogind
polkit-elogind
xorg-server
xf86-input-libinput
mesa-dri-gallium
xfce4
xfce4-terminal
lightdm
lightdm-gtk-greeter
networkmanager
networkmanager-wifi
networkmanager-cli
networkmanager-tui
network-manager-applet
wpa_supplicant
wireless-regdb
iw
sudo
pciutils
usbutils
alsa-utils
sox
arc-theme
papirus-icon-theme
linux-firmware
font-dejavu 
evince
thunderbird
mousepad
ristretto
libreoffice
firefox-esr
EOF

cat > "$tmp/etc/sudoers.d/wheel" <<EOF
%wheel ALL=(ALL) NOPASSWD: ALL
EOF
chmod 440 "$tmp/etc/sudoers.d/wheel"

cat > "$tmp/etc/NetworkManager/NetworkManager.conf" <<EOF
[main]
dhcp=internal

[device]
wifi.backend=wpa_supplicant
EOF

cat > "$tmp/etc/local.d/user.start" <<'EOF'
#!/bin/sh
id user >/dev/null 2>&1 || {
	adduser -D -s /bin/sh user
	echo "user:user" | chpasswd
	echo "root:root" | chpasswd
	for g in wheel video input audio netdev; do addgroup user $g 2>/dev/null; done
}
rfkill unblock all 2>/dev/null || true
amixer -q sset Master 70% unmute 2>/dev/null || amixer -q sset PCM 70% unmute 2>/dev/null
/usr/local/bin/myos-bootanim
rc-service lightdm start
EOF
chmod +x "$tmp/etc/local.d/user.start"

cat > "$tmp/etc/lightdm/lightdm.conf" <<EOF
[Seat:*]
autologin-user=user
autologin-session=xfce
EOF

# --- səs effektləri ---
cat > "$tmp/usr/local/bin/myos-sound" <<'EOF'
#!/bin/sh
export AUDIODRIVER=alsa
b() { play -q -n synth "$1" sine "$2" gain -8 2>/dev/null; }
case "$1" in
  boot)     b 0.12 523; b 0.12 659; b 0.2 784 ;;
  usb-in)   b 0.08 660; b 0.1 990 ;;
  usb-out)  b 0.08 990; b 0.1 660 ;;
  vol-up)   b 0.05 1000 ;;
  vol-down) b 0.05 600 ;;
esac
exit 0
EOF

cat > "$tmp/usr/local/bin/myos-vol" <<'EOF'
#!/bin/sh
case "$1" in
  up)   a="5%+ unmute"; s=vol-up ;;
  down) a="5%- unmute"; s=vol-down ;;
  mute) a="toggle"; s=vol-down ;;
esac
amixer -q sset Master $a 2>/dev/null || amixer -q sset PCM $a 2>/dev/null
/usr/local/bin/myos-sound $s
EOF

# USB qoşulanda/çıxarılanda (açılışdakı ilk 40 san. susur)
cat > "$tmp/etc/udev/rules.d/99-myos-sound.rules" <<'EOF'
ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/myos-sound usb-in'"
ACTION=="remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/myos-sound usb-out'"
EOF

# ses düymələri
cat > "$tmp/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="custom" type="empty">
      <property name="XF86AudioRaiseVolume" type="string" value="myos-vol up"/>
      <property name="XF86AudioLowerVolume" type="string" value="myos-vol down"/>
      <property name="XF86AudioMute" type="string" value="myos-vol mute"/>
      <property name="&lt;Primary&gt;&lt;Alt&gt;Up" type="string" value="myos-vol up"/>
      <property name="&lt;Primary&gt;&lt;Alt&gt;Down" type="string" value="myos-vol down"/>
      <property name="override" type="bool" value="true"/>
    </property>
  </property>
</channel>
EOF

# --- ASCII açılış animasiyası ---
cat > "$tmp/usr/local/bin/myos-bootanim" <<'EOF'
#!/bin/sh
T=/dev/tty1
printf '\033[?25l\033[2J\033[H\033[36m' > $T
cat > $T <<'LOGO'



     __  ___        ____  _____
    /  |/  /_  __  / __ \/ ___/
   / /|_/ / / / / / / / /\__ \
  / /  / / /_/ / / /_/ /___/ /
 /_/  /_/\__, /  \____//____/
        /____/

LOGO
/usr/local/bin/myos-sound boot &
i=0
while [ $i -le 30 ]; do
	bar=$(printf '%*s' $i '' | tr ' ' '#')
	printf '\r     [%-30s] %3d%%' "$bar" $((i*100/30)) > $T
	i=$((i+1)); sleep 0.1
done
printf '\n\n     MyOS hazırdır.\n' > $T
sleep 0.5
printf '\033[?25h\033[0m\033[2J\033[H' > $T
EOF

# --- desktop görünüşü ---
cat > "$tmp/usr/local/bin/myos-desktop" <<'EOF'
#!/bin/sh
[ -e "$HOME/.config/myos-themed" ] && exit 0
sleep 4
xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Arc-Dark
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus-Dark
xfconf-query -c xfwm4 -p /general/theme -n -t string -s Arc-Dark
for b in $(xfconf-query -c xfce4-desktop -l | grep 'workspace[0-9]*/last-image$' | sed 's|/last-image$||'); do
	xfconf-query -c xfce4-desktop -p $b/image-style -n -t int -s 0
	xfconf-query -c xfce4-desktop -p $b/color-style -n -t int -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba1 -n -a -t double -s 0.04 -t double -s 0.07 -t double -s 0.18 -t double -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba2 -n -a -t double -s 0.10 -t double -s 0.45 -t double -s 0.55 -t double -s 1
done
touch "$HOME/.config/myos-themed"
EOF

cat > "$tmp/etc/skel/.config/autostart/myos-desktop.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=MyOS Desktop
Exec=/usr/local/bin/myos-desktop
EOF

cat > "$tmp/etc/lightdm/lightdm-gtk-greeter.conf" <<'EOF'
[greeter]
background=#0a1230
theme-name=Arc-Dark
icon-theme-name=Papirus-Dark
EOF

chmod +x "$tmp/usr/local/bin/myos-sound" "$tmp/usr/local/bin/myos-vol" \
	"$tmp/usr/local/bin/myos-bootanim" "$tmp/usr/local/bin/myos-desktop"

for s in devfs dmesg udev udev-trigger hwdrivers modloop; do rc_add $s sysinit; done
for s in modules sysctl hostname bootmisc syslog; do rc_add $s boot; done
for s in dbus elogind networkmanager alsa local; do rc_add $s default; done
for s in mount-ro killprocs savecache; do rc_add $s shutdown; done

tar -c -C "$tmp" etc usr | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
