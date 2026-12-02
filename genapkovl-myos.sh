#!/bin/sh -e
HOSTNAME="$1"
[ -n "$HOSTNAME" ] || HOSTNAME=WaterFlow
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

rc_add() {
	mkdir -p "$tmp/etc/runlevels/$2"
	ln -sf "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}

mkdir -p "$tmp/etc/apk" "$tmp/etc/local.d" "$tmp/etc/lightdm" \
	"$tmp/etc/sudoers.d" "$tmp/etc/NetworkManager" \
	"$tmp/usr/local/bin" "$tmp/etc/udev/rules.d" \
	"$tmp/etc/skel/.config/autostart" "$tmp/etc/skel/Desktop" \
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
papirus-icon-theme
libreoffice
evince
thunderbird
ristretto
alpine-conf
e2fsprogs
dosfstools
parted
sfdisk
util-linux
lsblk
syslinux
grub
grub-bios
grub-efi
efibootmgr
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
set -- $(stty size < $T 2>/dev/null)
R=${1:-25}; C=${2:-80}
/usr/local/bin/myos-sound boot &
awk -v R="$R" -v C="$C" '
function at(r,c){ return sprintf("%s[%d;%dH", ESC, r, c) }
function draw(top, col,   i,r,c,s,j){
	for(i=0;i<12;i++){
		r=top+i; if(r<1||r>R) continue
		c=cx-int(w[i]/2); s=""
		for(j=0;j<w[i];j++) s=s int(rand()*2)
		printf "%s%s[%sm%s", at(r,c), ESC, col, s
	}
}
function erase(top,   i,r,c){
	for(i=0;i<12;i++){
		r=top+i; if(r<1||r>R) continue
		c=cx-int(w[i]/2)
		printf "%s%s", at(r,c), sprintf("%*s", w[i], "")
	}
}
function ring(r0, on, col,   a,x,y){
	for(a=0;a<6.2832;a+=0.05){
		x=cx+int(r0*2.2*cos(a)); y=cy+int(r0*sin(a))
		if(x<1||x>C||y<1||y>R) continue
		if(on) printf "%s%s[%sm%d", at(y,x), ESC, col, int(rand()*2)
		else printf "%s ", at(y,x)
	}
}
function nap(){ fflush(); system("sleep 0.05") }
BEGIN{
	srand()
	split("1 3 5 9 13 17 19 21 21 19 15 9", w0, " ")
	for(i=0;i<12;i++) w[i]=w0[i+1]
	ESC=sprintf("%c",27)
	cx=int(C/2); target=int(R/2)-6; if(target<1) target=1
	cy=target+6
	rmax=int(R/2)-1; if(rmax<9) rmax=9
	printf "%s[?25l%s[2J%s[40m", ESC, ESC, ESC

	# damcı düşür
	top=-11; v=1
	while(top<target){
		erase(top); top+=int(v); v+=0.35
		if(top>target) top=target
		draw(top,"1;36"); nap()
	}
	# dalğalar
	for(k=8;k<=rmax+3;k++){
		if(k<=rmax) ring(k,1,"34")
		if(k-3>=8 && k-3<=rmax) ring(k-3,0,"")
		draw(target,(k%2)?"1;36":"1;37"); nap()
	}
	# yazı
	t="W a t e r F l o w"
	printf "%s%s[1;36m%s", at(cy+8,cx-int(length(t)/2)), ESC, t
	fflush(); system("sleep 1")
}' > $T
printf '\033[?25h\033[0m\033[2J\033[H' > $T
EOF
# --- desktop görünüşü ---
cat > "$tmp/usr/local/bin/myos-desktop" <<'EOF'
#!/bin/sh
[ -e "$HOME/.config/myos-themed" ] && exit 0
sleep 4
xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus-Dark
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
theme-name=Adwaita-dark
icon-theme-name=Papirus-Dark
EOF

# --- diskə quraşdırıcı ---
cat > "$tmp/usr/local/bin/myos-install" <<'EOF'
#!/bin/sh
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
set -e
trap 'rc=$?; [ $rc -ne 0 ] && { echo; echo "XƏTA (kod $rc). Bağlamaq üçün Enter bas."; read x; }' EXIT

echo "=== WaterFlow disk quraşdırılması ==="
ping -c1 -W3 dl-cdn.alpinelinux.org >/dev/null 2>&1 || {
	echo "İnternet yoxdur. Əvvəl Wi-Fi-a qoşul (nmtui)."; exit 1; }
echo
lsblk -d -o NAME,SIZE,MODEL | grep -v -E '^(loop|sr|zram)'
echo
printf 'Hansı diskə quraşdırılsın? (məs: sda, nvme0n1): '
read d
DISK="/dev/$d"
[ -b "$DISK" ] || { echo "Disk tapılmadı."; exit 1; }
printf '%s diskindəki BÜTÜN məlumat silinəcək. Davam üçün YES yaz: ' "$DISK"
read a
[ "$a" = "YES" ] || { echo "Ləğv edildi."; exit 1; }

case "$DISK" in
  *nvme*|*mmcblk*) P="${DISK}p" ;;
  *) P="$DISK" ;;
esac

echo ">> Disk bölünür..."
umount -R /mnt 2>/dev/null || true
swapoff -a 2>/dev/null || true
wipefs -a "$DISK"
parted -s "$DISK" mklabel gpt \
	mkpart bios 1MiB 3MiB set 1 bios_grub on \
	mkpart esp fat32 3MiB 259MiB set 2 esp on \
	mkpart root ext4 259MiB 100%
partprobe "$DISK" 2>/dev/null || true
udevadm settle 2>/dev/null || true
sleep 3
[ -b "${P}3" ] || { echo "Bölmələr yaranmadı."; exit 1; }

echo ">> Format olunur..."
mkfs.fat -F32 "${P}2"
mkfs.ext4 -F -L waterflow "${P}3"

mount "${P}3" /mnt
mkdir -p /mnt/boot/efi
mount "${P}2" /mnt/boot/efi
[ "$(df -P /mnt | awk 'NR==2{print $1}')" = "${P}3" ] || {
	echo "/mnt diskə qoşulmadı, dayandırıram (RAM-a yazmasın)."; exit 1; }

echo ">> Proqramlar diskə yüklənir (10-20 dəqiqə çəkə bilər)..."
mkdir -p /mnt/etc/apk
cp /etc/apk/repositories /mnt/etc/apk/repositories
apk add --root /mnt --initdb --no-cache \
	--keys-dir /etc/apk/keys --repositories-file /etc/apk/repositories \
	$(cat /etc/apk/world) linux-lts mkinitfs

mount --bind /dev /mnt/dev
mount -t proc proc /mnt/proc
mount -t sysfs sys /mnt/sys
cp /etc/resolv.conf /mnt/etc/resolv.conf

echo ">> WaterFlow ayarları köçürülür..."
tar -C / -cf - etc/hostname etc/sudoers.d etc/NetworkManager etc/local.d \
	etc/lightdm etc/udev/rules.d/99-myos-sound.rules etc/skel usr/local/bin \
	| tar -C /mnt -xf -

RU=$(blkid -s UUID -o value "${P}3")
EU=$(blkid -s UUID -o value "${P}2")
cat > /mnt/etc/fstab <<FSTAB
UUID=$RU / ext4 defaults,noatime 0 1
UUID=$EU /boot/efi vfat defaults 0 2
FSTAB

for s in devfs dmesg udev udev-trigger hwdrivers; do chroot /mnt rc-update add $s sysinit 2>/dev/null || true; done
for s in modules sysctl hostname bootmisc syslog root localmount; do chroot /mnt rc-update add $s boot 2>/dev/null || true; done
for s in dbus elogind networkmanager alsa local; do chroot /mnt rc-update add $s default 2>/dev/null || true; done

echo ">> Yükləyici qurulur..."
if [ -d /sys/firmware/efi ]; then
	chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable
else
	chroot /mnt grub-install --target=i386-pc "$DISK"
fi
chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg

umount -R /mnt
sync
echo
echo "Hazırdır! USB-ni çıxar və 'poweroff' yaz, sonra laptopu aç."
echo "Giriş: user / user (root / root). Şifrələri dəyiş: passwd"
EOF
cat > "$tmp/etc/skel/Desktop/install.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=MyOS-i diskə quraşdır
Exec=sudo /usr/local/bin/myos-install
Terminal=true
Icon=system-software-install
EOF

chmod +x "$tmp/usr/local/bin/myos-sound" "$tmp/usr/local/bin/myos-vol" \
	"$tmp/usr/local/bin/myos-bootanim" "$tmp/usr/local/bin/myos-desktop" \
	"$tmp/usr/local/bin/myos-install" "$tmp/etc/skel/Desktop/install.desktop"

for s in devfs dmesg udev udev-trigger hwdrivers modloop; do rc_add $s sysinit; done
for s in modules sysctl hostname bootmisc syslog; do rc_add $s boot; done
for s in dbus elogind networkmanager alsa local; do rc_add $s default; done
for s in mount-ro killprocs savecache; do rc_add $s shutdown; done

tar -c -C "$tmp" etc usr | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
