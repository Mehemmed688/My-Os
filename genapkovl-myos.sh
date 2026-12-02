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
	"$tmp/etc/sudoers.d" "$tmp/etc/NetworkManager"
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
linux-firmware
font-dejavu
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
rc-service lightdm start
EOF
chmod +x "$tmp/etc/local.d/user.start"

cat > "$tmp/etc/lightdm/lightdm.conf" <<EOF
[Seat:*]
autologin-user=user
autologin-session=xfce
EOF

for s in devfs dmesg udev udev-trigger hwdrivers modloop; do rc_add $s sysinit; done
for s in modules sysctl hostname bootmisc syslog; do rc_add $s boot; done
for s in dbus elogind networkmanager local; do rc_add $s default; done
for s in mount-ro killprocs savecache; do rc_add $s shutdown; done

tar -c -C "$tmp" etc | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
